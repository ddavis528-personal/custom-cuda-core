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
  record LOG --wall S [--branch B] [--out FILE]
                       one gate's record, a JSON line, appended to the
                       pending file in the git common dir (gate-push, after
                       every gate it runs, green or red).
  flush                move pending records into docs/gate-times/<PREFIX>.jsonl
                       and print the files it wrote; gate-push commits them
                       with its next push. clear: empty the pending file.
  check [DIR]          every docs/gate-times line is a record, and in its
                       own agent's file (the gate's iface job).
  --records DIR        (report, regated) read DIR's records, every agent's,
                       instead of this container's logs; regated then takes
                       each record's own session and branch.
  --selftest           the parser and both measures on a fixture log, with
                       controls that must fail.

Every agent's gate-push records its gates (Daniel, 2026-12-19): one file per
agent, appended only by that agent, so merges never conflict. A gate's record
reaches the repo with the agent's next push, since a pushed commit is always
the gated one.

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


def weights(rec, sec):
    """section -> {name: files}: charges(), plus a record's capped files,
    each group of them one name weighing its count."""
    w = {f: 1 for f in charges(rec)[sec]}
    for key, n in rec.get("files_more", {}).items():
        if key == "ALL" or sec in key.split():
            w["(%d more files pulling in: %s)" % (n, key)] = n
    return w


def wall(rec):
    if "wall" in rec:
        return rec["wall"]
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
        for s in r["sections"]:
            t = r["sections"][s]
            who = weights(r, s)
            if who:
                n = sum(who.values())
                for f, k in who.items():
                    by_path[f] += t * k / n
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
    agents = collections.defaultdict(lambda: [0, 0, 0])
    for r in recs:
        a = agents[r.get("prefix") or "(this container)"]
        a[0] += 1
        a[1] += sum(r["sections"].values())
        a[2] += wall(r) or 0
    if len(agents) > 1 or "(this container)" not in agents:
        print("\n  agent              gates  section-s     wall-s")
        for p, (n, st, w) in sorted(agents.items(), key=lambda kv: -kv[1][1]):
            print("  %-18s %5d %10d %10d" % (p, n, st, w))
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


_SESS = {}    # commit -> its Claude-Session trailer
_HEADS = {}   # commit -> the remote branches that carry it


def _commit_facts(repo, commit):
    """A commit's session trailer and the remote branches that carry it,
    each asked of git once per run: the per-agent caches below share them
    (the report took over 30 minutes asking them again per record)."""
    if commit not in _SESS:
        _SESS[commit] = _git(repo, "log", "-1",
                             "--format=%(trailers:key=Claude-Session,valueonly)",
                             commit).strip()
    return _SESS[commit]


def _heads(repo, commit):
    if commit not in _HEADS:
        _HEADS[commit] = _git(repo, "branch", "-r", "--contains", commit).split()
    return _HEADS[commit]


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
    sess = _commit_facts(repo, commit)
    ok = False
    if sess and not any(m in sess for m in mine):
        ok = any(h.startswith("origin/") and h not in own
                 and not h.startswith("origin/gate-scratch/")
                 and h not in ("origin/release", "origin/HEAD", "->")
                 for h in _heads(repo, commit))
    cache[commit] = ok
    return ok


def range_files(repo, base, commit):
    """{file: [non-merge commits in base..commit that touch it]}, from one
    git log (was one per file). --no-renames: a rename touches both names,
    as a path-limited log of either name sees it."""
    out = {}
    cur = None
    for line in _git(repo, "log", "--no-merges", "--no-renames",
                     "--format=@%H", "--name-only",
                     "%s..%s" % (base, commit)).splitlines():
        if line.startswith("@"):
            cur = line[1:]
        elif line and cur:
            out.setdefault(line, []).append(cur)
    return out


def regated(recs, repo, own, mine, out=sys.stdout):
    caches = {}
    tot_scoped = tot_re = 0
    for r in recs:
        if kind(r) == "full" or not r["bases"]:
            continue
        # A record names its own agent: its session and branch.
        r_mine = [r["session"]] if r.get("session") else mine
        r_own = {"origin/" + r["branch"]} if r.get("branch") else own
        cache = caches.setdefault((tuple(r_mine), tuple(sorted(r_own))), {})
        base = r["bases"][0]
        touched = range_files(repo, base, r["commit"])
        peer_file = {}
        for f in r["files"]:
            cs = touched.get(f, [])
            peer_file[f] = bool(cs) and all(peer_gated(repo, c, r_own, r_mine, cache)
                                            for c in cs)
        st = sum(r["sections"].values())
        # A capped group's files were not kept: never counted as re-gated.
        re_s = sum(r["sections"][s] for s in r["sections"]
                   for who in [weights(r, s)]
                   if who and all(peer_file.get(f) for f in who))
        tot_scoped += st
        tot_re += re_s
        print("  %-4s %-10s %s  %9d s  re-gated %8d s (%4.1f%%)" % (
            r.get("prefix") or "", r["commit"][:9], r["when"], st, re_s,
            100.0 * re_s / (st or 1)),
            file=out)
    print("  scoped gates: %d s of section time, %d s (%.1f%%) re-gating "
          "peers' gated work" % (tot_scoped, tot_re,
                                 100.0 * tot_re / (tot_scoped or 1)), file=out)
    return tot_scoped, tot_re


# --- Every agent's records (Daniel, 2026-12-19) ---------------------------

RECDIR = "docs/gate-times"
FILES_CAP = 200          # a merge can bring thousands of files: keep 200
KEYS = ("v", "prefix", "session", "branch", "commit", "when", "result",
        "kind", "wall", "scope", "bases", "sections", "files")
STEM = re.compile(r"^(?:[A-Z]{2,4}|s-[A-Za-z0-9]{8})$")


def _session():
    sid = os.environ.get("CLAUDE_CODE_REMOTE_SESSION_ID", "")
    # A cloud session's id reads cse_X in its own environment (handoff.sh).
    return "session_" + sid.split("_", 1)[1] if "_" in sid else sid


def prefix_of(session, roster="docs/register/roster.json"):
    p = os.environ.get("CCV_PREFIX")
    if p:
        return p
    try:
        with open(roster) as f:
            agents = json.load(f)["agents"]
    except (OSError, ValueError, KeyError):
        return None
    return next((k for k, a in agents.items()
                 if session and a.get("session") == session), None)


def stem(rec):
    """The file a record belongs in: its agent's prefix, else its session's
    last 8 characters (an agent with no roster line yet)."""
    if rec.get("prefix"):
        return rec["prefix"]
    return "s-" + (rec.get("session") or "unknown0")[-8:]


def to_record(rec, wall_s, session, prefix, branch, commit=None):
    files, more = {}, collections.Counter()
    for f in sorted(rec["files"]):
        v = rec["files"][f]
        if len(files) < FILES_CAP:
            files[f] = v
        else:
            more["ALL" if v == "ALL" else " ".join(v)] += 1
    out = {"v": 1, "prefix": prefix, "session": session or None,
           "branch": branch or None, "commit": commit or rec["commit"],
           "when": rec["when"], "result": rec["result"], "kind": kind(rec),
           "wall": wall_s, "scope": rec["scope"], "bases": rec["bases"],
           "sections": rec["sections"], "files": files}
    if more:
        out["files_more"] = dict(more)
    return out


def pending_path(repo="."):
    d = subprocess.run(["git", "-C", repo, "rev-parse", "--git-common-dir"],
                       capture_output=True, text=True).stdout.strip()
    if not d:
        return None
    if not os.path.isabs(d):
        d = os.path.join(repo, d)
    return os.path.join(d, "ccv-gate-times.jsonl")


def load_records(d):
    out = []
    for p in sorted(glob.glob(os.path.join(d, "*.jsonl"))):
        with open(p) as f:
            for ln in f:
                if ln.strip():
                    out.append(json.loads(ln))
    out.sort(key=lambda r: r["when"])
    return out


def check(d, out=sys.stdout):
    """Every line a record, in its own agent's file. Returns the faults."""
    bad = []
    for p in sorted(glob.glob(os.path.join(d, "*"))):
        name = os.path.basename(p)
        if name == "README.md":
            continue
        if not name.endswith(".jsonl") or not STEM.match(name[:-6]):
            bad.append("%s: not <PREFIX>.jsonl" % name)
            continue
        with open(p) as f:
            for i, ln in enumerate(f, 1):
                try:
                    r = json.loads(ln)
                except ValueError:
                    bad.append("%s:%d: not JSON" % (name, i))
                    continue
                miss = [k for k in KEYS if k not in r]
                if miss or r.get("v") != 1:
                    bad.append("%s:%d: not a v1 record (missing %s)"
                               % (name, i, ",".join(miss) or "v=1"))
                elif stem(r) != name[:-6]:
                    bad.append("%s:%d: %s's record in another agent's file"
                               % (name, i, stem(r)))
    for b in bad:
        print("gate-times check: " + b, file=out)
    return bad


def flush(pending, recdir, out=sys.stdout):
    """Append pending records to their agents' files, once each (a record
    already there is skipped, so a flush whose commit failed can rerun).
    Prints each file written; the pending file is left for clear."""
    if not pending or not os.path.exists(pending):
        return []
    with open(pending) as f:
        recs = [json.loads(ln) for ln in f if ln.strip()]
    wrote = []
    for r in recs:
        p = os.path.join(recdir, stem(r) + ".jsonl")
        have = set()
        if os.path.exists(p):
            with open(p) as f:
                have = {(x["commit"], x["when"])
                        for x in (json.loads(ln) for ln in f if ln.strip())}
        if (r["commit"], r["when"]) in have:
            continue
        os.makedirs(recdir, exist_ok=True)
        with open(p, "a") as f:
            f.write(json.dumps(r, sort_keys=True, separators=(",", ":")) + "\n")
        if p not in wrote:
            wrote.append(p)
    for p in wrote:
        print(p, file=out)
    return wrote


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
    # Records (Daniel, 2026-12-19): a record reports as its log does.
    import tempfile
    rec = json.loads(json.dumps(to_record(r, 99, "session_0123456789abcdef", "IN",
                                          "ccr-x")))
    buf = io.StringIO()
    sys.stdout = buf
    try:
        report([rec])
    finally:
        sys.stdout = old
    o2 = buf.getvalue()
    expect("rtl/x/a.sv" in o2 and " 140 " in o2.replace("  ", " ")
           and "IN " in o2 and " 99" in o2,
           "a record reports its charges, its agent and its wall:\n" + o2)
    big = dict(r, files={"f%04d" % i: ["cg"] for i in range(FILES_CAP + 5)})
    bigr = to_record(big, 1, "s", "IN", "b")
    expect(len(bigr["files"]) == FILES_CAP and bigr["files_more"] == {"cg": 5}
           and sum(weights(bigr, "cg").values()) == FILES_CAP + 5,
           "capped files keep their count: %s" % bigr.get("files_more"))
    buf = io.StringIO()
    sys.stdout = buf
    try:
        report([bigr], top=300)
    finally:
        sys.stdout = old
    expect("(5 more files pulling in: cg)" in buf.getvalue(),
           "the report charges a capped group its share")
    with tempfile.TemporaryDirectory() as td:
        pend = os.path.join(td, "pending.jsonl")
        rd = os.path.join(td, "gt")
        anon = dict(rec, prefix=None, when="20261219-0600")
        with open(pend, "w") as f:
            for x in (rec, anon):
                f.write(json.dumps(x) + "\n")
        w1 = flush(pend, rd, out=io.StringIO())
        w2 = flush(pend, rd, out=io.StringIO())
        names = sorted(os.listdir(rd))
        expect(names == ["IN.jsonl", "s-89abcdef.jsonl"] and len(w1) == 2,
               "flush writes each agent's own file: %s" % names)
        expect(w2 == [] and sum(1 for _ in open(os.path.join(rd, "IN.jsonl"))) == 1,
               "a second flush adds nothing")
        expect(check(rd, out=io.StringIO()) == [], "check passes flush's files")
        # Controls: each must fail check.
        with open(os.path.join(rd, "OA.jsonl"), "w") as f:
            f.write(json.dumps(rec) + "\n")
        expect(len(check(rd, out=io.StringIO())) == 1,
               "control: an agent's record in another's file")
        os.remove(os.path.join(rd, "OA.jsonl"))
        with open(os.path.join(rd, "IN.jsonl"), "a") as f:
            f.write("{not json\n" + json.dumps({"v": 1, "prefix": "IN"}) + "\n")
        expect(len(check(rd, out=io.StringIO())) == 2,
               "control: a broken line and a short record")
    os.environ["CCV_PREFIX"] = "ZZ"
    try:
        expect(prefix_of("x", "/nonexistent") == "ZZ", "CCV_PREFIX names the agent")
    finally:
        del os.environ["CCV_PREFIX"]
    with tempfile.TemporaryDirectory() as td:
        ro = os.path.join(td, "roster.json")
        with open(ro, "w") as f:
            json.dump({"agents": {"IN": {"session": "session_A"},
                                  "TI": {"session": "session_B"}}}, f)
        expect(prefix_of("session_B", ro) == "TI" and prefix_of("session_C", ro) is None,
               "the roster names the agent by its session")
    if bad:
        print("gate-times selftest: FAIL")
        for b in bad:
            print("  " + b)
        return 1
    print("gate-times selftest: ok (23 cases, 5 controls)")
    return 0


def main(argv):
    if argv[:1] == ["--selftest"]:
        return selftest()
    cmd = argv[0] if argv else "report"
    rest = argv[1:]
    repo = None
    own = set()
    mine = []
    recdir = None
    wall_s = None
    branch = os.environ.get("CCV_PUSH_BRANCHES", "").split(",")[0] or None
    out = None
    args, rest = rest, []
    while args:
        if not args[0].startswith("--"):
            rest.append(args.pop(0))
            continue
        opt, val = args[0], args[1] if len(args) > 1 else None
        if val is None:
            print("gate-times: %s needs a value" % opt, file=sys.stderr)
            return 2
        if opt == "--repo":
            repo = val
        elif opt == "--session":
            mine.append(val)
        elif opt == "--own":
            own.add("origin/" + val)
        elif opt == "--records":
            recdir = val
        elif opt == "--wall":
            wall_s = int(val)
        elif opt == "--branch":
            branch = val
        elif opt == "--out":
            out = val
        else:
            print("gate-times: unknown option %s" % opt, file=sys.stderr)
            return 2
        args = args[2:]
    if cmd == "record":
        # Never fails the gate it records: gate-push ignores its status too.
        if len(rest) != 1:
            print("gate-times: record LOG --wall S", file=sys.stderr)
            return 2
        r = parse(rest[0])
        if r is None:
            print("gate-times: %s has no result: nothing recorded" % rest[0])
            return 0
        sha = subprocess.run(["git", "rev-parse", "-q", "--verify",
                              r["commit"] + "^{commit}"], capture_output=True,
                             text=True).stdout.strip() or None
        sess = _session()
        rec = to_record(r, wall_s if wall_s is not None else wall(r), sess,
                        prefix_of(sess), branch, sha)
        rec["log"] = os.path.basename(rest[0])
        dest = out or pending_path()
        if not dest:
            print("gate-times: not in a git checkout: nothing recorded")
            return 0
        with open(dest, "a") as f:
            f.write(json.dumps(rec, sort_keys=True, separators=(",", ":")) + "\n")
        print("gate-times: recorded %s %s (%s) for %s" % (
            rec["commit"][:9], rec["result"], rec["kind"], stem(rec)))
        return 0
    if cmd == "flush":
        flush(out or pending_path(), recdir or RECDIR)
        return 0
    if cmd == "clear":
        p = out or pending_path()
        if p and os.path.exists(p):
            os.remove(p)
        return 0
    if cmd == "check":
        return 1 if check(rest[0] if rest else RECDIR) else 0
    if recdir:
        recs = load_records(recdir)
    else:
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
        if not mine and not recdir:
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
