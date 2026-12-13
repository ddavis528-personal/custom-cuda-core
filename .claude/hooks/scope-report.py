#!/usr/bin/env python3
"""Each agent's pushes, as the scoped gate saw them (Daniel, 2026-12-12):
for every branch that moved since the last report, the sections the old
scope ran (the change since the branch's previous tip) against the new
one (gate-push's meet with the newest release source it carries), and
what someone should stop and look at. Reads git only; IN's daily report.

    .claude/hooks/scope-report.py [--state FILE] [--write]
    .claude/hooks/scope-report.py --selftest

Run after `git fetch origin`. --state (default
/home/user/in-scope-report.json) holds each branch's tip at the last
report; --write updates it. A branch the state does not know is measured
from its newest merge of a release source, so the first report shows what
the last SWEEP merge cost.

Flags, each a reason to stop and debug:
  map-gap <path>   a path only the map's catch-all reaches ran every
                   section: IN maps it (tools/gate-scope.py)
  all-by <path>    a path the map sends everywhere (schema, params, the
                   gate) ran every section: expected, named so it is seen
  stale-release    the branch carries an older release than the newest:
                   merging SWEEP-n's source narrows its next gate
  no-release       it carries neither of the last two: gate-push refuses it
"""
import importlib.util
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
LAG = int(os.environ.get("CCV_RELEASE_LAG", "2"))


def load_scope(root=ROOT):
    sp = importlib.util.spec_from_file_location("gate_scope", os.path.join(root, "tools", "gate-scope.py"))
    m = importlib.util.module_from_spec(sp)
    sp.loader.exec_module(m)
    return m


def git(repo, *a):
    return subprocess.run(["git", "-C", repo, *a], capture_output=True, text=True)


def anc(repo, a, b):
    return git(repo, "merge-base", "--is-ancestor", a, b).returncode == 0


def release_sources(repo):
    msgs = git(repo, "log", "-%d" % LAG, "--format=%B", "refs/remotes/origin/release").stdout
    out = []
    import re
    for s in re.findall(r"the source tree at ([0-9a-f]{40})", msgs):
        if git(repo, "cat-file", "-e", s + "^{commit}").returncode == 0 and s not in out:
            out.append(s)
    return out


def first_base(repo, tip, srcs):
    """The parent before the newest first-parent merge that brought a
    release source in."""
    for c in git(repo, "rev-list", "--first-parent", "--merges", "-200", tip).stdout.split():
        p1 = c + "^1"
        if any(anc(repo, s, c) and not anc(repo, s, p1) for s in srcs):
            return git(repo, "rev-parse", p1).stdout.strip()
    return None


def paths(repo, base, tip):
    return git(repo, "diff", "--name-only", "--no-renames", base + "..." + tip).stdout.split()


def why_all(gs, ps):
    """(map-gap paths, explicit-ALL paths) among those that put ALL."""
    gap, all_by = [], []
    for p in ps:
        hit = next(((pre, js) for pre, js in gs.MAP if p == pre or p.startswith(pre)), None)
        if hit is None or (hit[1] == gs.ALL and hit[0] == "tools/"):
            gap.append(p)
        elif hit[1] == gs.ALL:
            all_by.append(p)
    return gap, all_by


def prefix_of(repo, tip, sessions):
    log = git(repo, "log", "--first-parent", "-50", "--format=%B", tip).stdout
    import re
    for sid in re.findall(r"Claude-Session: \S*?(session_\w+)", log):
        if sid in sessions:
            return sessions[sid]
    return "?"


def measure(repo, gs, base, tip, srcs):
    p1 = paths(repo, base, tip)
    old = gs.scope(p1)[0]
    src = next((s for s in srcs if anc(repo, s, tip)), None)
    flags = []
    if src is None:
        flags.append("no-release")
        new, own = old, p1
    else:
        if src != srcs[0]:
            flags.append("stale-release")
        own = paths(repo, src, tip)
        new = gs.meet([old, gs.scope(own)[0]])
    if new == gs.ALL:
        # The branch's own change against the release keeps it ALL: name it
        # there (the change since its previous tip was ALL too).
        gap, all_by = why_all(gs, sorted(own))
        flags += ["map-gap " + p for p in gap[:3]] + ["all-by " + p for p in all_by[:3]]
    return old, new, flags


def count(gs, s):
    return len(gs.jobs()) if s == gs.ALL else len(s)


def report(repo, state_file, write):
    gs = load_scope()
    srcs = release_sources(repo)
    roster = json.loads(git(repo, "show", "refs/remotes/origin/release:docs/register/roster.json").stdout
                        or open(os.path.join(ROOT, "docs/register/roster.json")).read())["agents"]
    sessions = {v["session"]: k for k, v in roster.items() if v.get("session")}
    state = json.load(open(state_file)) if os.path.exists(state_file) else {}
    n = len(gs.jobs())
    print("scoped gates since the last report (of %d sections; newest release source %s)"
          % (n, srcs[0][:9] if srcs else "none"))
    print("%-4s %-36s %-9s %5s %5s  flags" % ("who", "branch", "tip", "old", "new"))
    seen = {}
    for ref in git(repo, "for-each-ref", "--format=%(refname:short)", "refs/remotes/origin").stdout.split():
        b = ref[len("origin/"):]
        if b in ("HEAD", "release", "origin") or b.startswith("gate-scratch/"):
            continue
        tip = git(repo, "rev-parse", ref).stdout.strip()
        seen[b] = tip
        base = state.get(b)
        if base == tip:
            continue
        if not base or not anc(repo, base, tip):
            base = first_base(repo, tip, srcs)
        if not base:
            continue
        old, new, flags = measure(repo, gs, base, tip, srcs)
        print("%-4s %-36s %-9s %5d %5d  %s" % (prefix_of(repo, tip, sessions), b[:36], tip[:9],
                                              count(gs, old), count(gs, new), ", ".join(flags) or "-"))
    if write:
        json.dump(seen, open(state_file, "w"), indent=1, sort_keys=True)
    return 0


def selftest():
    """A throwaway repo: a release source S changes OOE RTL; a branch's own
    commit, gated at its push, changes the PCA model, then merges S. The new
    scope drops a section only either change reaches, and keeps PCA's
    against the base before both; an unmapped path is a map gap; a branch
    carrying no release is flagged. Each a control."""
    import tempfile
    gs = load_scope()
    bad = []
    with tempfile.TemporaryDirectory() as t:
        def run(*a):
            r = git(t, *a)
            if r.returncode:
                raise SystemExit("scope-report selftest: git %s: %s" % (" ".join(a), r.stderr))
            return r.stdout.strip()

        def commit(path, msg):
            full = os.path.join(t, path)
            os.makedirs(os.path.dirname(full), exist_ok=True)
            open(full, "a").write(msg + "\n")
            run("add", "-A")
            run("commit", "-qm", msg)
            return run("rev-parse", "HEAD")
        run("init", "-q")
        run("config", "user.email", "t@t")
        run("config", "user.name", "t")
        base = commit("docs/x.md", "base")
        run("checkout", "-qb", "src")
        src = commit("rtl/ooe/ooe_rob_w.sv", "merged work")
        run("checkout", "-qb", "own", base)
        tip0 = commit("sim/pca/pca_core.cpp", "own work, gated at its push")
        run("merge", "-q", "--no-edit", src)
        tip = run("rev-parse", "HEAD")
        srcs = [src]
        old, new, flags = measure(t, gs, tip0, tip, srcs)
        if old == gs.ALL or "ooe_rtl" not in old:
            bad.append("the old scope lost the merged OOE change: %s" % old)
        if new == gs.ALL or "ooe_rtl" in new:
            bad.append("the new scope kept a section only the release's change reaches: %s" % new)
        if new == gs.ALL or "pca_unit" in new:
            bad.append("the new scope kept a section only the branch's own gated push reaches: %s" % new)
        old, new, flags = measure(t, gs, base, tip, srcs)
        if new == gs.ALL or "pca_unit" not in new:
            bad.append("the new scope dropped the branch's own PCA change: %s" % new)
        run("checkout", "-qb", "peer", base)
        peer = commit("docs/peer.md", "a peer's branch")
        run("checkout", "-q", "own")
        run("merge", "-q", "--no-edit", peer)
        if first_base(t, run("rev-parse", "HEAD"), srcs) != tip0:
            bad.append("the first report's base is not the parent before the release merge")
        tip = run("rev-parse", "HEAD")
        gap = commit("weird/new.txt", "unmapped")
        old, new, flags = measure(t, gs, tip, gap, srcs)
        if not any(f == "map-gap weird/new.txt" for f in flags):
            bad.append("an unmapped path that ran every section was not flagged: %s" % flags)
        tl = commit("tools/new-check.py", "a new tool")
        old, new, flags = measure(t, gs, gap, tl, srcs)
        if "map-gap tools/new-check.py" not in flags:
            bad.append("a new tool on the tools/ catch-all was not a map gap: %s" % flags)
        sch = commit("schema/interfaces.json", "schema")
        old, new, flags = measure(t, gs, tl, sch, srcs)
        if "all-by schema/interfaces.json" not in flags or "map-gap schema/interfaces.json" in flags:
            bad.append("an explicit ALL path was not named, or called a gap: %s" % flags)
        old, new, flags = measure(t, gs, base, tip0, srcs)
        if "no-release" not in flags:
            bad.append("a branch carrying no release was not flagged: %s" % flags)
        run("checkout", "-qb", "later", src)
        later = commit("docs/y.md", "a newer release source the branch lacks")
        old, new, flags = measure(t, gs, tip0, tip, [later, src])
        if "stale-release" not in flags:
            bad.append("a branch behind the newest release was not flagged: %s" % flags)
    for x in bad:
        sys.stderr.write("scope-report selftest: %s\n" % x)
    if not bad:
        print("  scope report: old scope keeps the merged change, new drops it and keeps "
              "the own one; map gaps, explicit ALL, no and stale release flagged")
    return 1 if bad else 0


def main():
    a = sys.argv[1:]
    if a == ["--selftest"]:
        return selftest()
    state = "/home/user/in-scope-report.json"
    if "--state" in a:
        state = a[a.index("--state") + 1]
    return report(ROOT, state, "--write" in a)


if __name__ == "__main__":
    sys.exit(main())
