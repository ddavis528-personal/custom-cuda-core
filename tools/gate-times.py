#!/usr/bin/env python3
"""Where the gate's time goes (Daniel, 2026-12-19; folds in IN-15).

Reads the verify logs a gate leaves in $CCV_LOGDIR (verify-<commit>-<when>.log)
and reports, never gates:

  report [LOG...]      per section: runs, seconds, share of all section
                       time; per gate: its section seconds and kind; per
                       changed path: the section time it pulled in.
  regated --repo DIR --session ID [--own BRANCH] [LOG...]
                       how much of each scoped gate's section time re-gates
                       work already gated on a peer's branch: a section
                       counts as re-gated when every file that pulled it in
                       changed only in commits another agent's branch
                       already carries (each agent pushes only gated tips).
  --selftest           the parser and both measures on a fixture log, with
                       controls that must fail.

Every section's time is the "[name: Ns]" line verify.sh prints when the
section ends. Sections run side by side, so section seconds add up to more
than the gate's wall time; the report gives both.

A section's time is charged to the files that pulled it in, in equal shares,
read from the scope block's per-file lines under the first base (the branch's
last push: the change this push brings). The meet of the bases (gate-scope.py)
decides what ran; the first base says why.
"""
import collections
import glob
import json
import os
import re
import subprocess
import sys

SECT = re.compile(r"^\s*\[([a-z0-9_]+): (\d+)s\]\s*$")
NAME = re.compile(r"verify-([0-9a-f]{7,40})-(\d{8}-\d{4})\.log$")
RESULT = re.compile(r"^\s+((?:RESUMED )?(?:SCOPED )?PASS|FAIL)\b(.*)")
SINCE = re.compile(r"^  # since ([0-9a-f]{7,40}): (.*)$")
FILE = re.compile(r"^  #   (\S.*?): (.*)$")


def parse(path, text=None):
    """One gate's record, or None when the log has no result yet."""
    if text is None:
        with open(path, errors="replace") as f:
            text = f.read()
    m = NAME.search(os.path.basename(path))
    rec = {"log": path, "commit": m.group(1) if m else "?",
           "when": m.group(2) if m else "?", "sections": {}, "scope": None,
           "bases": [], "files": {}, "result": None}
    lines = text.splitlines()
    in_scope = False
    base_i = -1
    for i, ln in enumerate(lines):
        s = SECT.match(ln)
        if s:
            # A resumed gate prints a section once per attempt: the last wins.
            rec["sections"][s.group(1)] = int(s.group(2))
            continue
        if ln.startswith("== scope"):
            in_scope = True
            if i + 1 < len(lines):
                body = lines[i + 1].strip()
                rec["scope"] = "ALL" if body == "ALL" else body.split()
            continue
        if in_scope:
            if ln.startswith("== "):
                in_scope = False
            else:
                b = SINCE.match(ln)
                if b:
                    base_i += 1
                    rec["bases"].append(b.group(1))
                    continue
                f = FILE.match(ln)
                if f and base_i == 0:
                    v = f.group(2).strip()
                    rec["files"][f.group(1)] = ("ALL" if v == "ALL" else
                                                [] if v == "(none)" else v.split())
            continue
        if ln.startswith("== result =="):
            for nx in lines[i + 1:i + 4]:
                r = RESULT.match(nx)
                if r:
                    rec["result"] = r.group(1)
                    break
    if rec["result"] is None:
        return None
    return rec


def kind(rec):
    if rec["scope"] is None:
        return "full"
    return "scoped-ALL" if rec["scope"] == "ALL" else "scoped"


def charges(rec):
    """section -> the first base's files that pulled it in."""
    out = {}
    for sec in rec["sections"]:
        who = [f for f, v in rec["files"].items() if v == "ALL" or sec in v]
        out[sec] = who
    return out


def wall(rec):
    try:
        import datetime
        t0 = datetime.datetime.strptime(rec["when"], "%Y%m%d-%H%M").timestamp()
        return max(0, int(os.path.getmtime(rec["log"]) - t0))
    except (ValueError, OSError):
        return None


def records(logs):
    out = []
    for p in logs:
        r = parse(p)
        if r:
            out.append(r)
    out.sort(key=lambda r: r["when"])
    return out


def report(recs, top=15):
    tot = collections.Counter()
    runs = collections.Counter()
    by_path = collections.Counter()
    for r in recs:
        for s, t in r["sections"].items():
            tot[s] += t
            runs[s] += 1
        for s, who in charges(r).items():
            t = r["sections"][s]
            if who:
                for f in who:
                    by_path[f] += t / len(who)
            elif kind(r) == "full":
                by_path["(full gate)"] += t
            elif not r["bases"]:
                by_path["(log older than the per-file scope lines)"] += t
            else:
                by_path["(every gate: generators, lint, toolchain)"] += t
    allt = sum(tot.values()) or 1
    print("gate-times: %d gates with a result" % len(recs))
    kinds = collections.Counter(kind(r) for r in recs)
    print("  kinds: " + ", ".join("%s %d" % kv for kv in sorted(kinds.items())))
    print("\n  section          runs   seconds   share   mean")
    for s, t in tot.most_common():
        print("  %-15s %5d %9d  %5.1f%% %6d" % (s, runs[s], t, 100.0 * t / allt,
                                                t // runs[s]))
    print("  %-15s %5s %9d" % ("(all)", "", allt))
    print("\n  gate                       kind        result               section-s   wall-s")
    for r in recs:
        w = wall(r)
        print("  %-10s %s  %-11s %-20s %9d %8s" % (
            r["commit"][:9], r["when"], kind(r), r["result"],
            sum(r["sections"].values()), "-" if w is None else w))
    print("\n  changed path (section seconds it pulled in, shared equally)")
    for f, t in by_path.most_common(top):
        print("  %9d  %5.1f%%  %s" % (t, 100.0 * t / allt, f))


def _git(repo, *a):
    return subprocess.run(["git", "-C", repo] + list(a), capture_output=True,
                          text=True).stdout


def peer_gated(repo, commit, own, mine, cache):
    """True when the commit is another agent's and its branch carries it.

    Another agent's: its Claude-Session trailer names a session that is not
    this agent's (one with no trailer counts as this agent's own: the
    conservative side). Its branch carries it: an origin branch other than
    this agent's, release and gate-scratch, and the owner pushes only gated
    tips. Where a commit is now says nothing alone: peers merge this agent's
    commits too."""
    if commit in cache:
        return cache[commit]
    sess = _git(repo, "log", "-1", "--format=%(trailers:key=Claude-Session,valueonly)",
                commit).strip()
    ok = False
    if sess and not any(m in sess for m in mine):
        heads = _git(repo, "branch", "-r", "--contains", commit).split()
        ok = any(h.startswith("origin/") and h not in own
                 and not h.startswith("origin/gate-scratch/")
                 and h not in ("origin/release", "origin/HEAD", "->")
                 for h in heads)
    cache[commit] = ok
    return ok


def regated(recs, repo, own, mine, out=sys.stdout):
    cache = {}
    tot_scoped = tot_re = 0
    for r in recs:
        if kind(r) == "full" or not r["bases"]:
            continue
        base = r["bases"][0]
        peer_file = {}
        for f in r["files"]:
            cs = _git(repo, "log", "--format=%H", "--no-merges",
                      "%s..%s" % (base, r["commit"]), "--", f).split()
            peer_file[f] = bool(cs) and all(peer_gated(repo, c, own, mine, cache)
                                            for c in cs)
        st = sum(r["sections"].values())
        re_s = sum(r["sections"][s] for s, who in charges(r).items()
                   if who and all(peer_file.get(f) for f in who))
        tot_scoped += st
        tot_re += re_s
        print("  %-10s %s  %9d s  re-gated %8d s (%4.1f%%)" % (
            r["commit"][:9], r["when"], st, re_s, 100.0 * re_s / (st or 1)),
            file=out)
    print("  scoped gates: %d s of section time, %d s (%.1f%%) re-gating "
          "peers' gated work" % (tot_scoped, tot_re,
                                 100.0 * tot_re / (tot_scoped or 1)), file=out)
    return tot_scoped, tot_re


FIXTURE = """\
== toolchain ==
  [s1a: 10s]
== scope -- the sections the change since aaaaaaa,bbbbbbb needs ==
  cg ngd s1d
  # since aaaaaaa: cg ngd s1d
  #   rtl/x/a.sv: cg ngd
  #   tools/check-1d.sh: s1d
  #   docs/n.md: (none)
  # since bbbbbbb: ALL
  #   rtl/x/a.sv: cg ngd
  #   tools/zzz.py: ALL
== Stage 1d ==
  [s1d: 30s]
  [cg: 100s]
  [ngd: 60s]
  [ngd: 40s]
== result ==
  SCOPED PASS -- 4 of 4 sections
"""


def selftest():
    bad = []

    def expect(c, msg):
        if not c:
            bad.append(msg)
    p = "/x/verify-1234567-20261219-0500.log"
    r = parse(p, FIXTURE)
    expect(r is not None, "a log with a result parses")
    expect(r["commit"] == "1234567" and r["when"] == "20261219-0500", "name")
    expect(r["result"] == "SCOPED PASS", "result: %s" % r["result"])
    expect(r["scope"] == ["cg", "ngd", "s1d"], "scope: %s" % r["scope"])
    expect(r["sections"] == {"s1a": 10, "s1d": 30, "cg": 100, "ngd": 40},
           "sections (last attempt wins): %s" % r["sections"])
    expect(r["bases"] == ["aaaaaaa", "bbbbbbb"], "bases")
    expect(set(r["files"]) == {"rtl/x/a.sv", "tools/check-1d.sh", "docs/n.md"},
           "files come from the first base only: %s" % sorted(r["files"]))
    c = charges(r)
    expect(c["cg"] == ["rtl/x/a.sv"] and c["s1a"] == [], "charges: %s" % c)
    expect(kind(r) == "scoped", "kind")
    r4 = parse(p, FIXTURE.replace("  #   docs/n.md: (none)", "  #   tools/y.py: ALL", 1))
    expect(charges(r4)["s1a"] == ["tools/y.py"] and "tools/y.py" in charges(r4)["cg"],
           "a file whose own scope is ALL is charged every section: %s" % charges(r4))
    # Controls: each must fail.
    expect(parse(p, FIXTURE.replace("== result ==", "== nope ==")) is None,
           "control: no result, no record")
    r2 = parse(p, FIXTURE.replace("  cg ngd s1d\n", "  ALL\n", 1))
    expect(kind(r2) == "scoped-ALL", "control: an ALL scope reads as ALL")
    r3 = parse(p, FIXTURE.replace("== scope", "== nothing", 1))
    expect(kind(r3) == "full", "control: no scope block is a full gate")
    import io
    buf = io.StringIO()
    old = sys.stdout
    sys.stdout = buf
    try:
        report([r])
    finally:
        sys.stdout = old
    o = buf.getvalue()
    expect("rtl/x/a.sv" in o and " 140 " in o.replace("  ", " "),
           "report charges cg+ngd (140 s) to rtl/x/a.sv:\n" + o)
    if bad:
        print("gate-times selftest: FAIL")
        for b in bad:
            print("  " + b)
        return 1
    print("gate-times selftest: ok (13 cases, 3 controls)")
    return 0


def main(argv):
    if argv[:1] == ["--selftest"]:
        return selftest()
    cmd = argv[0] if argv else "report"
    rest = argv[1:]
    repo = None
    own = set()
    mine = []
    while rest and rest[0].startswith("--"):
        if rest[0] == "--repo":
            repo, rest = rest[1], rest[2:]
        elif rest[0] == "--session":
            mine.append(rest[1])
            rest = rest[2:]
        elif rest[0] == "--own":
            own.add("origin/" + rest[1])
            rest = rest[2:]
        else:
            print("gate-times: unknown option %s" % rest[0], file=sys.stderr)
            return 2
    logdir = os.environ.get("CCV_LOGDIR", os.path.expanduser("~/ccv-logs"))
    logs = rest or sorted(glob.glob(os.path.join(logdir, "verify-*.log")))
    recs = records(logs)
    if cmd == "report":
        report(recs)
    elif cmd == "regated":
        if not repo:
            print("gate-times: regated needs --repo DIR", file=sys.stderr)
            return 2
        if not own:
            own.add("origin/" + os.environ.get("CCV_PUSH_BRANCHES", "").split(",")[0])
        if not mine:
            print("gate-times: regated needs --session ID (this agent's own;"
                  " repeat it for an earlier session)", file=sys.stderr)
            return 2
        regated(recs, repo, own, mine)
    elif cmd == "json":
        json.dump(recs, sys.stdout, indent=1)
    else:
        print(__doc__)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
