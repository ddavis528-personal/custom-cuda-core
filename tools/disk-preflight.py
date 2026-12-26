#!/usr/bin/env python3
"""Is there room for this run? The gate's disk preflight (Daniel, 2026-12-16).

    tools/disk-preflight.py check --mode M [--reclaim]
    tools/disk-preflight.py mode (--base B | --branches a,b)
    tools/disk-preflight.py watch --parent PID --out FILE
    tools/disk-preflight.py record --mode M --watch FILE --result R
    tools/disk-preflight.py report --watch FILE [--logs DIR]
    tools/disk-preflight.py --selftest

Gates ran out of disk partway through, again and again, and each failure
read as whichever section hit it first. Nothing asked before a run whether
the disk held what it would write: cache-fetch.py skips a fetch it has no
room for, and ccache_size() keeps headroom when it raises ccache's limit,
but each protects only itself.

check: free space (statvfs's f_bavail, what df calls Avail: in a cloud
container the session's remaining allowance, whatever Used says) against
what a run of this mode needs: the most any of the last runs of the mode
used (record, below) times 1.1, plus CCV_DISK_MARGIN_GB (default 2), and
the mode's default until a run has been recorded (full 25 GB, DA,
2026-11-09: a full gate's build/ peaked near 25 GB; else 16: AR 575, IN-99,
scoped runs seeded from CI's cache used 8.9 to 14.2 GB and synth ones 11.4
and 15.1 GB; it was 20, and refused a seeded scoped gate at 18.5 GB free).
--extra-gb X adds X to the need: gate-push's, for the cache seed it is
about to fetch (tools/cache-fetch.py --plan), so a seed that would leave
too little room is refused before it is fetched, not after. CCV_DISK_NEED_GB
sets the need outright, the seed's room included. Short, it exits 1 naming the shortfall and the
build/ directories of this repository's other worktrees that could go,
each with its size, idle or in use (a process's cwd in it). It deletes
nothing unless --reclaim (CCV_RECLAIM=1): then the idle ones' build/
goes, all but the compiler snapshot (compiler, compiler.git), and the
check runs again. A worktree in use is never touched. In CI (CI or
GITHUB_ACTIONS set) it reports and passes: the runner's disk is CI's.

need: prints the need in whole GB, rounded up, for push-lib's ccache_size:
ccache's limit keeps that much of the disk free (AR 575, IN-99).

mode (WI-84, IN, 2026-12-17): a scoped run's mode by what it builds.
"synth" when its scope (tools/gate-scope.py against B, or against the
merge-base of origin/<each branch>) is ALL or holds cg or ngd, else
"scoped"; no base, "full". A scoped gate through check-cg's netlists used
14.2 GB against a need of 12.9 GB taken from light scoped runs, and ran out
of disk: the two kinds now keep separate records.

watch: samples free space every 2 s (it was 10, and missed a short peak:
WI-84) until PID exits, writing the start and the low point to FILE.
record: appends to $CCV_LOGDIR/disk-use.jsonl what the run used (start
minus low point), the mode and the result; the next check reads it.
report: verify.sh's result section's "disk:" line, and "OUT OF DISK" when
the low point fell under 0.5 GB or a section's log says "No space left on
device" or check-cg's "disk nearly full when it failed" (its note on a
failed command under 1 GB free); "LOW" when a failed run's low point fell
under 2 GB; tools/gate-summary.py shows it first.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

GB = 1_000_000_000
DEFAULT_NEED = {"full": 25.0, "scoped": 16.0, "synth": 16.0, "cached": 16.0, "partial": 16.0}
KEEP_IN_BUILD = {"compiler", "compiler.git"}
RECENT = 10
OUT_OF_DISK_GB = 0.5
LOW_GB = 2.0
ENOSPC_TEXT = "No space left on device"
# The error as the OS prints it: after a colon (perror, a shell, Yosys) or
# after "[Errno 28]" (Python). A quoted mention, such as a selftest claim
# that names the text, is not one (3e6041b9b's gate read OUT OF DISK with
# 30.7 GB free from a claim name).
ENOSPC_RE = re.compile(r"(?::|\[Errno 28\])\s*" + re.escape(ENOSPC_TEXT))
# check-cg's note on a command that failed under 1 GB free (its DISK_LOW_TEXT).
DISK_LOW_TEXT = "disk nearly full when it failed"
SYNTH_SECTIONS = {"cg", "ngd"}


def scope_mode(scope_line):
    """A scoped run's mode from tools/gate-scope.py's first line."""
    secs = {t.partition("@")[0] for t in scope_line.split()}   # cg@rau is cg
    return "synth" if "ALL" in secs or secs & SYNTH_SECTIONS else "scoped"


def mode_for(base=None, branches=None, repo="."):
    if not base and branches:
        refs = []
        for b in branches.split(","):
            b = b.strip()
            if b and subprocess.run(["git", "-C", repo, "rev-parse", "-q", "--verify", f"origin/{b}"],
                                    capture_output=True).returncode == 0:
                refs.append(f"origin/{b}")
        if refs:
            r = subprocess.run(["git", "-C", repo, "merge-base", "--octopus"] + refs,
                               capture_output=True, text=True)
            base = r.stdout.strip() if r.returncode == 0 else None
    if not base:
        return "full"
    r = subprocess.run([sys.executable, str(Path(__file__).resolve().parent / "gate-scope.py"), base],
                       capture_output=True, text=True, cwd=repo)
    if r.returncode or not r.stdout.strip():
        return "synth"    # no scope: assume the heavier kind
    return scope_mode(r.stdout.splitlines()[0])


def logdir():
    return Path(os.environ.get("CCV_LOGDIR") or Path.home() / "ccv-logs")


def free_bytes(path="."):
    st = os.statvfs(path)
    return st.f_bavail * st.f_frsize


def records(path):
    out = []
    try:
        for line in path.read_text().splitlines():
            try:
                out.append(json.loads(line))
            except ValueError:
                pass
    except OSError:
        pass
    return out


def need_gb(mode, recs, env=os.environ):
    """What a run of this mode needs, in GB, and where the figure came from."""
    if env.get("CCV_DISK_NEED_GB"):
        return float(env["CCV_DISK_NEED_GB"]), "CCV_DISK_NEED_GB"
    margin = float(env.get("CCV_DISK_MARGIN_GB", "2"))
    # A failed run's figure is no measure of the next (FI-35): one that ran
    # out of disk reads as every free byte, other writers' included.
    used = [r["used_gb"] for r in recs if r.get("mode") == mode and "used_gb" in r
            and str(r.get("result", "")).lower() != "fail"][-RECENT:]
    if not used:
        return DEFAULT_NEED.get(mode, 16.0) + margin, f"the {mode} default, no run recorded yet, + {margin:g} GB margin"
    peak = max(used)
    # Never under half the default: one small scoped run must not set the bar.
    base = max(peak * 1.1, DEFAULT_NEED.get(mode, 16.0) / 2)
    return base + margin, (f"the most of the last {len(used)} {mode} runs used, {peak:.1f} GB, "
                           f"x 1.1, + {margin:g} GB margin")


def du_bytes(path):
    r = subprocess.run(["du", "-sb", str(path)], capture_output=True, text=True)
    try:
        return int(r.stdout.split()[0])
    except (IndexError, ValueError):
        return 0


def worktrees(repo):
    r = subprocess.run(["git", "-C", str(repo), "worktree", "list", "--porcelain"],
                       capture_output=True, text=True)
    return [Path(l[9:]) for l in r.stdout.splitlines() if l.startswith("worktree ")]


def busy_paths(proc=Path("/proc")):
    """Every live process's cwd."""
    out = set()
    for p in proc.iterdir() if proc.is_dir() else []:
        if not p.name.isdigit():
            continue
        try:
            out.add(Path(os.readlink(p / "cwd")))
        except OSError:
            pass
    return out


def in_use(tree, cwds):
    tree = tree.resolve()
    return any(c == tree or tree in c.parents for c in cwds)


def candidates(here, trees, cwds, size=du_bytes):
    """Other worktrees' build/: (path, bytes, idle)."""
    out = []
    for t in trees:
        if t.resolve() == here.resolve():
            continue
        b = t / "build"
        if not b.is_dir():
            continue
        n = sum(size(c) for c in b.iterdir() if c.name not in KEEP_IN_BUILD)
        if n:
            out.append((b, n, not in_use(t, cwds)))
    return sorted(out, key=lambda c: -c[1])


def reclaim(cands):
    freed = 0
    for b, n, idle in cands:
        if not idle:
            continue
        for c in b.iterdir():
            if c.name in KEEP_IN_BUILD:
                continue
            if c.is_dir() and not c.is_symlink():
                shutil.rmtree(c, ignore_errors=True)
            else:
                try:
                    c.unlink()
                except OSError:
                    pass
        freed += n
    return freed


def check(mode, do_reclaim, here=Path("."), env=os.environ, free=free_bytes,
          trees=None, cwds=None, size=du_bytes, out=print, extra=0.0):
    need, why = need_gb(mode, records(logdir() / "disk-use.jsonl"), env)
    if extra > 0 and not env.get("CCV_DISK_NEED_GB"):
        need += extra
        why += f", + {extra:.1f} GB for the cache seed"
    have = free(str(here)) / GB
    if have >= need:
        out(f"disk: {have:.1f} GB free, a {mode} run needs {need:.1f} GB ({why})")
        return 0
    trees = worktrees(here) if trees is None else trees
    cwds = busy_paths() if cwds is None else cwds
    cands = candidates(here, trees, cwds, size)
    if do_reclaim and any(i for _, _, i in cands):
        got = reclaim(cands)
        out(f"disk: reclaimed {got / GB:.1f} GB from idle worktrees' build/ (CCV_RECLAIM)")
        have = free(str(here)) / GB
        if have >= need:
            out(f"disk: {have:.1f} GB free, a {mode} run needs {need:.1f} GB ({why})")
            return 0
        cands = candidates(here, trees, cwds, size)
    ci = env.get("CI") or env.get("GITHUB_ACTIONS")
    out(f"disk: {'WARNING' if ci else 'REFUSED'}: {have:.1f} GB free, a {mode} run needs "
        f"{need:.1f} GB ({why}); {need - have:.1f} GB short")
    if cands:
        out("disk: other worktrees' build/ (all but the compiler snapshot):")
        for b, n, idle in cands:
            out(f"disk:   {n / GB:6.1f} GB  {b}  {'idle' if idle else 'IN USE, never cleared'}")
        if any(i for _, _, i in cands):
            out("disk: rerun with CCV_RECLAIM=1 to clear the idle ones")
    else:
        out("disk: no other worktree's build/ to clear; free space by hand (ccache -s, $CCV_LOGDIR)")
    return 0 if ci else 1


def alive(pid):
    """Running, not a zombie waiting for its parent to reap it."""
    try:
        os.kill(pid, 0)
    except OSError:
        return False
    try:
        stat = Path(f"/proc/{pid}/stat").read_text()
        return stat[stat.rindex(")") + 2] != "Z"
    except (OSError, ValueError, IndexError):
        return True


def watch(parent, out_file, interval=2.0):
    start = low = free_bytes()
    t0 = time.time()

    def write():
        tmp = Path(str(out_file) + ".tmp")
        tmp.write_text(json.dumps({"start": start, "low": low, "t0": t0, "t": time.time()}))
        tmp.replace(out_file)

    write()
    while True:
        if not alive(parent):
            break
        f = free_bytes()
        if f < low:
            low = f
            write()
        time.sleep(interval)
    write()


def summary(w, logs=None, failed=False):
    used = max(0, w["start"] - w["low"]) / GB
    hit = []
    if logs and Path(logs).is_dir():
        for p in sorted(Path(logs).glob("*.log")):
            try:
                t = p.read_text(errors="replace")
            except OSError:
                continue
            if ENOSPC_RE.search(t) or DISK_LOW_TEXT in t:
                hit.append(p.stem)
    out = w["low"] / GB < OUT_OF_DISK_GB or bool(hit)
    low = not out and failed and w["low"] / GB < LOW_GB
    tag = "OUT OF DISK: " if out else "LOW: " if low else ""
    line = (f"disk: {tag}used {used:.1f} GB at peak, "
            f"{w['low'] / GB:.1f} GB free at the low point")
    if hit:
        line += f"; '{ENOSPC_TEXT}' or '{DISK_LOW_TEXT}' in: {', '.join(hit)}"
    if low:
        line += (f"; the run failed with under {LOW_GB:g} GB free, and the watcher samples "
                 "every 2 s: a failure with no message of its own may be the disk's")
    return line, used, out


def main(argv):
    if argv[:1] == ["--selftest"]:
        return selftest()
    if not argv:
        print(__doc__.strip().splitlines()[2], file=sys.stderr)
        return 2
    cmd, args = argv[0], argv[1:]
    opt = {}
    i = 0
    while i < len(args):
        a = args[i]
        if a == "--reclaim":
            opt["reclaim"] = True
        elif a.startswith("--") and i + 1 < len(args):
            opt[a[2:]] = args[i + 1]
            i += 1
        else:
            print(f"disk-preflight: unknown argument {a}", file=sys.stderr)
            return 2
        i += 1
    if cmd == "check":
        try:
            extra = float(opt.get("extra-gb", "0") or 0)
        except ValueError:
            extra = 0.0
        return check(opt.get("mode", "full"),
                     opt.get("reclaim") or os.environ.get("CCV_RECLAIM") == "1", extra=extra)
    if cmd == "need":
        import math
        print(math.ceil(need_gb(opt.get("mode", "full"), records(logdir() / "disk-use.jsonl"))[0]))
        return 0
    if cmd == "mode":
        print(mode_for(opt.get("base"), opt.get("branches")))
        return 0
    if cmd == "watch":
        watch(int(opt["parent"]), Path(opt["out"]))
        return 0
    w = None
    try:
        w = json.loads(Path(opt["watch"]).read_text())
    except (OSError, ValueError, KeyError):
        pass
    if cmd == "report":
        print("  " + (summary(w, opt.get("logs"), opt.get("result") == "fail")[0] if w else "disk: no sample (the watcher did not run)"))
        return 0
    if cmd == "record":
        if not w:
            return 0
        _, used, out = summary(w)
        d = logdir()
        d.mkdir(parents=True, exist_ok=True)
        with open(d / "disk-use.jsonl", "a") as f:
            f.write(json.dumps({"when": int(time.time()), "mode": opt.get("mode", "full"),
                                "used_gb": round(used, 2), "low_gb": round(w["low"] / GB, 2),
                                "result": opt.get("result", "")}) + "\n")
        return 0
    print(f"disk-preflight: unknown command {cmd}", file=sys.stderr)
    return 2


def selftest():
    import tempfile
    bad = []
    n = 0

    def claim(name, ok):
        nonlocal n
        n += 1
        print(f"  {'PASS' if ok else 'FAIL'}  {name}")
        if not ok:
            bad.append(name)

    env0 = {"CCV_DISK_MARGIN_GB": "2"}
    quiet = lambda *_: None
    with tempfile.TemporaryDirectory() as td:
        td = Path(td)
        os.environ["CCV_LOGDIR"] = str(td / "logs")
        here = td / "here"
        here.mkdir()
        # Two other worktrees: one idle, one a process stands in.
        idle, busy = td / "idle", td / "busy"
        for t in (idle, busy):
            (t / "build" / "ngd").mkdir(parents=True)
            (t / "build" / "ngd" / "x").write_bytes(b"0" * 1000)
            (t / "build" / "compiler").mkdir()
            (t / "build" / "compiler" / "keep").write_text("snapshot")
        size = lambda p: 3 * GB
        trees = [here, idle, busy]
        cwds = {busy / "build"}
        free = lambda _p: 10 * GB

        claim("10 GB free, a full run needing 27 GB: refused",
              check("full", False, here, env0, free, trees, cwds, size, quiet) == 1)
        claim("30 GB free: passes",
              check("full", False, here, env0, lambda _p: 30 * GB, trees, cwds, size, quiet) == 0)
        claim("CCV_DISK_NEED_GB=5 with 10 GB free: passes",
              check("full", False, here, {"CCV_DISK_NEED_GB": "5"}, free, trees, cwds, size, quiet) == 0)
        claim("in CI, short: reported, not refused",
              check("full", False, here, dict(env0, CI="1"), free, trees, cwds, size, quiet) == 0)
        lines = []
        check("full", False, here, env0, free, trees, cwds, size, lines.append)
        txt = "\n".join(lines)
        claim("a refusal names the shortfall and both worktrees, the busy one IN USE",
              "17.0 GB short" in txt and str(idle / "build") in txt
              and f"{busy / 'build'}  IN USE" in txt and "CCV_RECLAIM=1" in txt)
        claim("this worktree's own build/ is never a candidate",
              all(str(here / "build") not in l for l in lines))

        # The need follows the records: 30 GB used raises it above the default.
        lf = td / "logs" / "disk-use.jsonl"
        lf.parent.mkdir(parents=True)
        lf.write_text(json.dumps({"mode": "full", "used_gb": 30.0}) + "\n")
        nd, _ = need_gb("full", records(lf), env0)
        claim("a recorded 30 GB full run sets the need to 35 GB", abs(nd - 35.0) < 1e-6)
        claim("35 GB needed, 30 free: refused",
              check("full", False, here, env0, lambda _p: 30 * GB, trees, cwds, size, quiet) == 1)
        lf.write_text(json.dumps({"mode": "scoped", "used_gb": 9.0}) + "\n"
                      + json.dumps({"mode": "scoped", "used_gb": 40.4, "result": "fail"}) + "\n")
        claim("a failed run's figure sets no need (FI-35): 9 GB passed, 40.4 GB failed",
              abs(need_gb("scoped", records(lf), env0)[0] - (9.0 * 1.1 + 2)) < 1e-6)
        lf.write_text(json.dumps({"mode": "scoped", "used_gb": 1.0}) + "\n")
        nd, _ = need_gb("scoped", records(lf), env0)
        claim("one 1 GB scoped run never sets the bar under half the default (10 GB)",
              abs(nd - 10.0) < 1e-6)
        lf.unlink()

        # Reclaim: the idle tree's build/ goes but its compiler; the busy one stays.
        frees = iter([10 * GB, 40 * GB])
        rc = check("full", True, here, env0, lambda _p: next(frees), trees, cwds, size, quiet)
        claim("--reclaim clears the idle tree and then passes", rc == 0)
        claim("...the idle tree's build/ products are gone", not (idle / "build" / "ngd").exists())
        claim("...its compiler snapshot stays", (idle / "build" / "compiler" / "keep").is_file())
        claim("...the busy tree is untouched", (busy / "build" / "ngd" / "x").is_file())
        (idle / "build" / "ngd").mkdir()
        (idle / "build" / "ngd" / "x").write_bytes(b"0")
        claim("without --reclaim nothing is deleted",
              check("full", False, here, env0, free, trees, cwds, size, quiet) == 1
              and (idle / "build" / "ngd" / "x").is_file())

        # The run's report.
        logs = td / "verify"
        logs.mkdir()
        (logs / "cg.log").write_text("ok\n")
        w = {"start": 30 * GB, "low": 12 * GB}
        line, used, out = summary(w, logs)
        claim("a run that kept 12 GB is not out of disk, used 18 GB",
              not out and abs(used - 18.0) < 1e-6 and "OUT OF DISK" not in line)
        (logs / "ngd.log").write_text(f"write failed: {ENOSPC_TEXT}\n")
        line, _, out = summary(w, logs)
        claim("a section that logged ENOSPC: OUT OF DISK, naming it", out and "ngd" in line)
        (logs / "ngd.log").write_text("  PASS  gate-summary: '" + ENOSPC_TEXT + "' in a log is OUT OF DISK\n")
        line, _, out = summary(w, logs)
        claim("(control) a section log that only quotes the ENOSPC text: not out of disk", not out)
        line, _, out = summary({"start": 30 * GB, "low": int(0.2 * GB)})
        claim("a low point of 0.2 GB: OUT OF DISK", out and "OUT OF DISK" in line)
        # WI-84: check-cg's note, a failed run's low point, the scoped modes.
        (logs / "ngd.log").write_text("ok\n")
        line, _, out = summary(w, logs)
        claim("(control) the logs clean again: not out of disk", not out)
        (logs / "cg.log").write_text(f"write_verilog failed:\ncheck-cg: the command ended with exit 1; "
                                     f"0.3 GB free on build/'s disk; {DISK_LOW_TEXT}\n")
        line, _, out = summary(w, logs)
        claim("check-cg's low-disk note in a section's log: OUT OF DISK, naming it",
              out and "OUT OF DISK" in line and "cg" in line.split(" in: ")[-1])
        (logs / "cg.log").write_text("ok\n")
        w2 = {"start": 16 * GB, "low": int(1.5 * GB)}
        line, _, out = summary(w2, logs, failed=True)
        claim("a failed run that fell to 1.5 GB: LOW, not OUT OF DISK",
              not out and line.startswith("disk: LOW: "))
        claim("(control) a passed run that fell to 1.5 GB: no LOW",
              not summary(w2, logs, failed=False)[0].startswith("disk: LOW"))
        claim("(control) a failed run that kept 5 GB: no LOW",
              not summary({"start": 16 * GB, "low": 5 * GB}, logs, failed=True)[0].startswith("disk: LOW"))
        claim("a scope with cg or ngd, or ALL, is synth; one without is scoped (the control)",
              scope_mode("s1a cg iface") == "synth" and scope_mode("ngd") == "synth"
              and scope_mode("ALL") == "synth" and scope_mode("s1a s1d iface vlint") == "scoped")
        claim("no base: the full mode", mode_for(None, None) == "full")
        lf.write_text(json.dumps({"mode": "synth", "used_gb": 14.2}) + "\n"
                      + json.dumps({"mode": "scoped", "used_gb": 9.9}) + "\n")
        nd_s, _ = need_gb("scoped", records(lf), env0)
        nd_y, _ = need_gb("synth", records(lf), env0)
        claim("a 14.2 GB synth run sets synth's need (17.6 GB) and not scoped's (12.9 GB)",
              abs(nd_y - 17.62) < 1e-6 and abs(nd_s - 12.89) < 1e-6)
        lf.unlink()
        nd, _ = need_gb("synth", [], env0)
        claim("synth's default with nothing recorded: 18 GB (AR 575)", abs(nd - 18.0) < 1e-6)
        # AR 575: the seed's room, before it is fetched.
        claim("18.5 GB free, a synth run's 18 GB: passes",
              check("synth", False, here, env0, lambda _p: 18.5 * GB, trees, cwds, size, quiet) == 0)
        claim("(control) the same with a 4.7 GB seed to come: refused",
              check("synth", False, here, env0, lambda _p: 18.5 * GB, trees, cwds, size, quiet,
                    extra=4.7) == 1)
        lines = []
        check("synth", False, here, env0, lambda _p: 18.5 * GB, trees, cwds, size, lines.append, extra=4.7)
        claim("...and the refusal names the seed", "for the cache seed" in "\n".join(lines))
        claim("CCV_DISK_NEED_GB sets the need outright, the seed's room included",
              check("synth", False, here, {"CCV_DISK_NEED_GB": "18"}, lambda _p: 18.5 * GB,
                    trees, cwds, size, quiet, extra=4.7) == 0)
        import inspect
        claim("the watcher samples every 2 s or faster",
              inspect.signature(watch).parameters["interval"].default <= 2.0)

        # record and the watcher, end to end on this disk.
        wf = td / "w.json"
        p = subprocess.Popen(["sleep", "0.3"])
        watch(p.pid, wf, interval=0.1)
        p.wait()
        wj = json.loads(wf.read_text())
        claim("watch writes the start and the low point, and ends with its parent",
              wj["low"] <= wj["start"])
        rc = main(["record", "--mode", "scoped", "--watch", str(wf), "--result", "PASS"])
        rec = records(logdir() / "disk-use.jsonl")
        claim("record appends the run, its mode and result",
              rc == 0 and rec and rec[-1]["mode"] == "scoped" and rec[-1]["result"] == "PASS")
        # gate-summary reads the disk first.
        gsum = Path(__file__).resolve().parent / "gate-summary.py"
        vlog = td / "verify-x.log"
        vlog.write_text("== s ==\n  ngd: write failed FAIL\n\n== result ==\n  FAIL\n"
                        "  disk: OUT OF DISK: used 29.0 GB at peak, 0.1 GB free at the low point\n")
        r = subprocess.run([sys.executable, str(gsum), str(vlog)], capture_output=True, text=True)
        claim("gate-summary: a run that ran out says OUT OF DISK before its failures",
              r.returncode == 1 and r.stdout.splitlines()[1:2] == [
                  "  disk: OUT OF DISK: used 29.0 GB at peak, 0.1 GB free at the low point"]
              and "the disk ran out" in r.stdout)
        vlog.write_text("tools/verify.sh: line 9: printf: write error: No space left on device\n"
                        "== s ==\n  lint: compliant code is silent FAIL\n\n== result ==\n  FAIL\n"
                        "  disk: used 40.4 GB at peak, 2.3 GB free at the low point\n")
        r = subprocess.run([sys.executable, str(gsum), str(vlog)], capture_output=True, text=True)
        claim("gate-summary: an ENOSPC error in the gate's own log is OUT OF DISK (FI-35)",
              r.stdout.splitlines()[1:2] == [
                  "  disk: OUT OF DISK: an ENOSPC error 1 time in this log"]
              and "the disk ran out" in r.stdout)
        # A passed gate whose log only names the text (a selftest claim) is
        # not out of disk.
        vlog.write_text("== s ==\n  PASS  x: '" + ENOSPC_TEXT + "' in a log is OUT OF DISK\n"
                        "\n== result ==\n  SCOPED PASS\n"
                        "  disk: used 5.5 GB at peak, 30.7 GB free at the low point\n")
        r = subprocess.run([sys.executable, str(gsum), str(vlog)], capture_output=True, text=True)
        claim("(control) gate-summary: a log that only quotes the ENOSPC text is not OUT OF DISK",
              "OUT OF DISK" not in "\n".join(r.stdout.splitlines()[1:]))
        vlog.write_text("== s ==\n  x: [Errno 28] " + ENOSPC_TEXT + ": 'build/x'\nFAIL\n")
        r = subprocess.run([sys.executable, str(gsum), str(vlog)], capture_output=True, text=True)
        claim("gate-summary: Python's [Errno 28] form is OUT OF DISK",
              "  disk: OUT OF DISK: an ENOSPC error 1 time in this log" in r.stdout)
        vlog.write_text("== result ==\n  FAIL\n  disk: LOW: used 15.0 GB at peak, 1.5 GB free at the low point; x\n")
        r = subprocess.run([sys.executable, str(gsum), str(vlog)], capture_output=True, text=True)
        claim("gate-summary: a failed run's LOW line shows first",
              r.stdout.splitlines()[1:2] == ["  disk: LOW: used 15.0 GB at peak, 1.5 GB free at the low point; x"])
        vlog.write_text("disk: REFUSED: 3.0 GB free, a full run needs 27.0 GB (x); 24.0 GB short\n")
        r = subprocess.run([sys.executable, str(gsum), str(vlog)], capture_output=True, text=True)
        claim("gate-summary: a refused run names the refusal, no result",
              r.returncode == 2 and r.stdout.splitlines()[1:2] == [
                  "  disk: REFUSED: 3.0 GB free, a full run needs 27.0 GB (x); 24.0 GB short"])

    # Every long entry point asks before it detaches.
    tools = Path(__file__).resolve().parent
    for name in ("verify.sh", "gate-push.sh", "daily-sweep.sh", "make-release.sh"):
        try:
            text = (tools / name).read_text()
        except OSError:
            text = ""
        c, d = text.find("tools/disk-preflight.py check --mode"), text.find('ccv_detach "$0"')
        claim(f"{name} runs the preflight before it detaches", 0 <= c < d)
    vtext = (tools / "verify.sh").read_text()
    claim("verify.sh and gate-push.sh take a scoped run's mode from its scope",
          "disk-preflight.py mode --base" in vtext
          and "disk-preflight.py mode --branches" in (tools / "gate-push.sh").read_text())
    gptext = (tools / "gate-push.sh").read_text()
    claim("gate-push keeps a red gate's logs by a move and names them only once kept (FI-35)",
          re.search(r'elif mv build/verify "\$KEPT".*\n\s*say "job logs kept in \$KEPT"', gptext)
          is not None)
    claim("verify.sh's report is told the result (the LOW line)",
          re.search(r'disk-preflight\.py report --watch "\$DISKW" --logs "\$LOGS" \\\n\s*--result', vtext)
          is not None)
    cgtext = (tools / "check-cg.py").read_text()
    claim("check-cg writes the low-disk note this report reads",
          f'DISK_LOW_TEXT = "{DISK_LOW_TEXT}"' in cgtext)
    claim("verify.sh watches, reports and records the run's disk",
          all(k in vtext for k in ("disk-preflight.py watch", "disk-preflight.py report",
                                   "disk-preflight.py record")))
    print(f"disk-preflight selftest: {n - len(bad)} of {n} claims hold")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
