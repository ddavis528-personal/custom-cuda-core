#!/usr/bin/env python3
"""Join a gate split across containers (OI-101; DA, 2026-11-01).

    tools/gate-combine.py [--clean] [--commit SHA] [--cache-into DIR]
                          <local build/verify> <imported build/verify>...
    tools/gate-combine.py --selftest

Each directory holds a run's manifest.json (tools/verify.sh writes one every
run) and its section logs. The joined gate passes only if:
  - every run is of the same commit and tree, with no uncommitted change;
  - every section the local run's scope needs (all but those outside its
    --changed scope) passed in exactly one run: in the local run, or in one
    imported run with the local run marking it `elsewhere`;
  - each imported section's log is the one its manifest hashed, and reads
    no FAILED line.
With --clean (CI's split release gate, SW-21): every run is also the clean
gate's own half: no --cached, no --changed base, no section left out of
scope, so the joined gate is the full clean gate, every netlist built in its
own job from nothing.
--commit SHA: every run is of SHA (CI: the commit its jobs checked out, which
names the cache tools/cache-publish.sh uploads). --cache-into DIR: once the
join passes, the union of the synth-cache beside each run's build/verify
(entries are keyed by content, so the same key is the same netlist) goes
into DIR, for that publish; a run that ran a synthesising section (cg or
ngd) with no synth-cache beside it is refused, and one that ran neither (CI's
`rest` half, SW-21) may have none.
Prints `SPLIT PASS -- ...` (or `SPLIT SCOPED PASS` beside --changed) and
exits 0, or names every refusal and exits 1. Never a plain PASS.
"""
import hashlib
import json
import os
import re
import shutil
import sys

CACHE_ENTRY = re.compile(r"(abc-)?[0-9a-f]{64}\.(json|blif|log)$")
# The sections whose tools write build/synth-cache (check-cg, check-ngd).
SYNTH_SECTIONS = ("cg", "ngd")


def load(d):
    with open(os.path.join(d, "manifest.json")) as fh:
        return json.load(fh)


def combine(local_dir, imported_dirs, clean=False, commit=None):
    bad = []
    loc = load(local_dir)
    imps = [(d, load(d)) for d in imported_dirs]
    if commit and loc["commit"] != commit:
        bad.append("%s ran %s, not %s" % (local_dir, loc["commit"][:7], commit[:7]))
    for d, m in [(local_dir, loc)] + imps:
        if clean:
            if m.get("cached", True):
                bad.append("%s reused netlists (--cached or --changed): not a clean gate's half" % d)
            if m.get("base"):
                bad.append("%s was scoped to the change since %s: not a clean gate's half" % (d, m["base"][:7]))
            sc = sorted(j for j, v in m["sections"].items() if v["outcome"] == "scope")
            if sc:
                bad.append("%s left %s out of its scope: not a clean gate's half" % (d, " ".join(sc)))
        if m["commit"] != loc["commit"] or m["tree"] != loc["tree"]:
            bad.append("%s ran %s (tree %s), not %s (tree %s)"
                       % (d, m["commit"][:7], m["tree"][:7], loc["commit"][:7], loc["tree"][:7]))
        if m.get("dirty"):
            bad.append("%s ran on a tree with uncommitted changes" % d)
    covered = {}
    for d, m in imps:
        for j, v in m["sections"].items():
            if v["outcome"] not in ("pass", "fail"):
                continue
            if v["outcome"] == "fail":
                bad.append("%s: section %s failed there" % (d, j))
                continue
            log = os.path.join(d, j + ".log")
            try:
                body = open(log, "rb").read()
            except OSError:
                bad.append("%s: section %s has no log" % (d, j))
                continue
            if hashlib.sha256(body).hexdigest() != v["log"]:
                bad.append("%s: section %s's log is not the one its manifest hashed" % (d, j))
            if re.search(rb"^\s*-> .* FAILED$", body, re.M):
                bad.append("%s: section %s's log reads a FAILED line" % (d, j))
            covered.setdefault(j, []).append(d)
    need, here, there = [], [], []
    for j, v in loc["sections"].items():
        o = v["outcome"]
        if o == "scope":
            continue
        need.append(j)
        n = len(covered.get(j, []))
        if o == "pass":
            here.append(j)
            if n:
                bad.append("section %s ran here and in %s: covered twice" % (j, ", ".join(covered[j])))
        elif o == "elsewhere":
            there.append(j)
            if n != 1:
                bad.append("section %s is left to another run, and %s" %
                           (j, "no imported run passed it" if n == 0 else
                            "%d imported runs did (%s)" % (n, ", ".join(covered[j]))))
        else:
            bad.append("section %s failed here" % j)
    if bad:
        return False, bad
    kind = ("SPLIT CLEAN PASS" if clean else
            "SPLIT SCOPED PASS" if loc.get("base") else "SPLIT PASS")
    return True, ["%s -- %d of %d sections: here %s; imported %s; commit %s"
                  % (kind, len(need), len(loc["sections"]), " ".join(here) or "-",
                     " ".join("%s(%s)" % (j, covered[j][0]) for j in there) or "-",
                     loc["commit"][:7])]


def merge_caches(dirs, into):
    """The union of the synth-cache beside each run directory, into `into`.
    Returns (entries copied, [refusals])."""
    srcs, bad = [], []
    for d in dirs:
        src = os.path.join(os.path.dirname(os.path.abspath(d)), "synth-cache")
        if os.path.isdir(src):
            srcs.append(src)
        else:
            ran = [j for j in SYNTH_SECTIONS
                   if load(d)["sections"].get(j, {}).get("outcome") == "pass"]
            if ran:
                bad.append("%s ran %s but has no synth-cache beside it" % (d, " and ".join(ran)))
    if bad:
        return 0, bad
    os.makedirs(into, exist_ok=True)
    n = 0
    for src in srcs:
        for f in sorted(os.listdir(src)):
            if CACHE_ENTRY.match(f) and not os.path.exists(os.path.join(into, f)):
                shutil.copyfile(os.path.join(src, f), os.path.join(into, f))
                n += 1
    return n, []


def selftest():
    import tempfile
    bad = []
    root = tempfile.mkdtemp(prefix="gate-combine-")

    def run(name, commit="c1", tree="t1", dirty=False, base="", secs=None, logs=None, cached=True):
        d = os.path.join(root, name, "verify")
        os.makedirs(d)
        s = {}
        for j, o in (secs or {}).items():
            body = (logs or {}).get(j, "== %s ==\n  ok PASS\n" % j).encode()
            with open(os.path.join(d, j + ".log"), "wb") as fh:
                fh.write(body)
            s[j] = {"outcome": o, "log": hashlib.sha256(body).hexdigest()}
        with open(os.path.join(d, "manifest.json"), "w") as fh:
            json.dump({"commit": commit, "tree": tree, "dirty": dirty, "base": base,
                       "cached": cached, "sections": s}, fh)
        return d

    def expect(ok, want, what):
        if ok != want:
            bad.append(what)
    L = run("L", secs={"a": "pass", "ngd": "pass", "cg": "elsewhere", "x": "scope"})
    R = run("R", secs={"a": "elsewhere", "ngd": "elsewhere", "cg": "pass", "x": "scope"})
    expect(combine(L, [R])[0], True, "a clean split was refused: %s" % combine(L, [R])[1])
    R2 = run("R2", commit="c2", secs={"cg": "pass"})
    expect(combine(L, [R2])[0], False, "another commit's section was accepted")
    R3 = run("R3", tree="t2", secs={"cg": "pass"})
    expect(combine(L, [R3])[0], False, "another tree's section was accepted")
    R4 = run("R4", dirty=True, secs={"cg": "pass"})
    expect(combine(L, [R4])[0], False, "a dirty tree's section was accepted")
    expect(combine(L, [])[0], False, "a section left elsewhere and never run was accepted")
    expect(combine(L, [R, run("R5", secs={"cg": "pass"})])[0], False,
           "a section two imports ran was accepted")
    R6 = run("R6", secs={"cg": "pass", "ngd": "pass"})
    expect(combine(L, [R6])[0], False, "a section run here and imported was accepted")
    R7 = run("R7", secs={"cg": "fail"})
    expect(combine(L, [R7])[0], False, "an imported failure was accepted")
    R8 = run("R8", secs={"cg": "pass"}, logs={"cg": "== cg ==\n  -> local clock gating FAILED\n"})
    expect(combine(L, [R8])[0], False, "an imported log with a FAILED line was accepted")
    R9 = run("R9", secs={"cg": "pass"})
    with open(os.path.join(R9, "cg.log"), "a") as fh:
        fh.write("edited\n")
    expect(combine(L, [R9])[0], False, "an imported log edited after its manifest was accepted")
    L2 = run("L2", secs={"a": "pass", "cg": "fail"})
    expect(combine(L2, [])[0], False, "a local failure was accepted")
    # --clean (CI's split release gate, SW-21): both halves the clean gate's.
    CL = run("CL", cached=False, secs={"a": "pass", "ngd": "pass", "cg": "elsewhere"})
    CR = run("CR", cached=False, secs={"a": "elsewhere", "ngd": "elsewhere", "cg": "pass"})
    ok, why = combine(CL, [CR], clean=True)
    expect(ok and why[0].startswith("SPLIT CLEAN PASS"), True, "a clean split was refused by --clean: %s" % why)
    expect(combine(CL, [run("CR2", secs={"a": "elsewhere", "ngd": "elsewhere", "cg": "pass"})],
                   clean=True)[0], False, "--clean accepted a half that reused netlists")
    expect(combine(run("CL3", cached=False, base="b1", secs={"a": "pass", "ngd": "pass", "cg": "elsewhere"}),
                   [CR], clean=True)[0], False, "--clean accepted a scoped half")
    expect(combine(run("CL4", cached=False, secs={"a": "scope", "ngd": "pass", "cg": "elsewhere"}),
                   [CR], clean=True)[0], False, "--clean accepted a half with a section out of scope")
    expect(combine(L, [R], clean=True)[0], False, "--clean accepted two cached halves")
    expect(combine(CL, [CR], clean=True, commit="c1")[0], True, "--commit refused its own commit")
    expect(combine(CL, [CR], clean=True, commit="c9")[0], False, "--commit accepted another commit's run")
    # --cache-into: the union of both halves' caches, entries only.
    k1, k2, k3 = "1" * 64, "2" * 64, "3" * 64
    for side, names in (("CL", [k1 + ".json", "abc-" + k2 + ".blif", k1 + ".json.lock", ".gate"]),
                        ("CR", [k1 + ".json", k3 + ".json"])):
        sc = os.path.join(root, side, "synth-cache")
        os.makedirs(sc)
        for f in names:
            with open(os.path.join(sc, f), "w") as fh:
                fh.write(side)
    into = os.path.join(root, "union")
    n, why = merge_caches([CL, CR], into)
    got = sorted(os.listdir(into)) if os.path.isdir(into) else []
    expect((n, why, got), (3, [], sorted(["abc-" + k2 + ".blif", k1 + ".json", k3 + ".json"])),
           "--cache-into's union is not both halves' entries alone: %s" % ((n, why, got),))
    n, why = merge_caches([CL, R], os.path.join(root, "union2"))
    expect(bool(why), True, "--cache-into accepted a half that ran cg with no synth-cache")
    # SW-21's run 51840097468: the rest half runs neither cg nor ngd, so has no cache.
    RS = run("RS", cached=False, secs={"a": "pass", "ngd": "elsewhere", "cg": "elsewhere"})
    into3 = os.path.join(root, "union3")
    n, why = merge_caches([RS, CL, CR], into3)
    got = sorted(os.listdir(into3)) if os.path.isdir(into3) else []
    expect((n, why, got), (3, [], sorted(["abc-" + k2 + ".blif", k1 + ".json", k3 + ".json"])),
           "--cache-into refused or changed the union for a half that synthesised nothing: %s"
           % ((n, why, got),))
    RN = run("RN", cached=False, secs={"a": "elsewhere", "ngd": "pass", "cg": "elsewhere"})
    n, why = merge_caches([RN, CR], os.path.join(root, "union4"))
    expect(bool(why), True, "--cache-into accepted a half that ran ngd with no synth-cache")
    for x in bad:
        sys.stderr.write("gate-combine selftest: %s\n" % x)
    if not bad:
        print("  split gate: another commit, tree or dirty run, a gap, a double, an imported "
              "failure or edited log are each refused; --clean refuses a cached, scoped or "
              "part-scoped half, --commit another commit, --cache-into a half with no "
              "cache after cg or ngd but takes one that synthesised nothing, and its union "
              "is the halves' entries alone (21 controls)")
    return 1 if bad else 0


def main():
    a = sys.argv[1:]
    if a == ["--selftest"]:
        return selftest()
    clean, commit, into = False, None, None
    while a and a[0].startswith("--"):
        if a[0] == "--clean":
            clean, a = True, a[1:]
        elif a[0] in ("--commit", "--cache-into") and len(a) >= 2:
            if a[0] == "--commit":
                commit = a[1]
            else:
                into = a[1]
            a = a[2:]
        else:
            sys.exit(__doc__)
    if len(a) < 1:
        sys.exit(__doc__)
    ok, lines = combine(a[0], a[1:], clean=clean, commit=commit)
    if ok and into:
        n, why = merge_caches(a, into)
        if why:
            ok, lines = False, why
        else:
            lines.append("synth-cache: %d entries from %d runs into %s" % (n, len(a), into))
    for l in lines:
        print(("  " if ok else "  refused: ") + l)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
