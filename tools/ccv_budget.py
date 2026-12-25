#!/usr/bin/env python3
"""Block-scoped budget files (Daniel, 2026-12-25).

"Any change to the clock-gate waivers forces a rerun of all blocks ... Can we
split the global file into block-scoped files (with appropriate protection
that only that block can be effected there) that can trigger rerun only
within that block? Can we do the same with other waivers files? ... Can we
create a new sub-directory for budget files?" Layout rtl/<blk>/budget/,
budgets only (the user's picks, the same day).

Every budget lives in the budget directory of the block whose RTL it
governs, rtl/<blk>/budget/:

  <module>.ngd.json          the architect's port budgets (check-ngd, check-cg)
  cg-waivers.json            {"waivers": [...]}           (check-cg)
  cg-ratchet.json            {"modules", "findings"}       (check-cg)
  array-cg-ratchet.json      {"instances"}                 (check-cg)
  size-ratchet.json          {"units"}          (check-cg, check-ngd)
  ngd-ratchet.json           {"modules", "fanout", "macro", "interim", "flow"}
  ngd-fanout-baseline.json   {"modules"}                   (check-ngd)
  macro-waivers.json         {"waivers": [...]}            (check-ngd)

A file names only its own block's modules (or, for size-ratchet, units of
them): problems() refuses an entry for a module whose RTL is not under
rtl/<blk>/, so a block's budget change can reach only that block's
measurement, and tools/gate-scope.py runs check-cg and check-ngd on that
block alone (cg@<blk>, ngd@<blk>). rtl/common/, rtl/clk/ and rtl/macro/
hold modules every block instances: their budget directories rerun every
block.

rtl/<name>.json, where each file lived before, stays as an empty index
(its "_comment" and nothing else), so the docs that name it and a branch
that still adds to it both land somewhere: problems() fails while it holds
an entry, and `ccv_budget.py --split` moves its entries, and any
<module>.ngd.json outside a budget directory, to where they belong.

  python3 tools/ccv_budget.py --check      every problem, exit 1 on any
  python3 tools/ccv_budget.py --split      move entries and budgets home
  python3 tools/ccv_budget.py --selftest   the controls
"""
import argparse
import collections
import glob
import json
import os
import re
import shutil
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUDGET = "budget"
# A file's keys: "list" entries carry "module"; "module" dicts are keyed by
# module; "unit" dicts by unit name (test/**/cg-units.json, ngd-units.json).
FILES = {
    "cg-waivers.json": {"waivers": "list"},
    "cg-ratchet.json": {"modules": "module", "findings": "module"},
    "array-cg-ratchet.json": {"instances": "module"},
    "size-ratchet.json": {"units": "unit"},
    "ngd-ratchet.json": {"modules": "module", "fanout": "module", "macro": "module",
                         "interim": "module", "flow": "module"},
    "ngd-fanout-baseline.json": {"modules": "module"},
    "macro-waivers.json": {"waivers": "list"},
}
# Directories of modules every block instances: their budgets rerun all.
SHARED = ("common", "clk", "macro")
# Never a block's: generated, the lint fixtures, the generated top.
NOT_BLOCKS = ("generated", "lint", "top")


def index_path(name, root=ROOT):
    return os.path.join(root, "rtl", name)


def paths(name, root=ROOT):
    """Every rtl/<blk>/budget/<name>, sorted."""
    return sorted(glob.glob(os.path.join(root, "rtl", "*", BUDGET, name)))


def dir_block(path, root=ROOT):
    """rtl/<blk>/budget/... -> blk, else None."""
    p = os.path.relpath(path, root).replace(os.sep, "/").split("/")
    return p[1] if len(p) >= 4 and p[0] == "rtl" and p[2] == BUDGET else None


def _default(kind):
    return [] if kind == "list" else {}


def load(name, key, default=None, root=ROOT):
    """The merge of every block's rtl/<blk>/budget/<name>[key]: a list's
    entries in file order, a dict's keys (a key is in its own block's file
    only, so no two files share one). The index file rtl/<name> is never read."""
    kind = FILES[name][key]
    out = _default(kind)
    for p in paths(name, root):
        v = json.load(open(p)).get(key, _default(kind))
        if kind == "list":
            out += v
        else:
            out.update(v)
    if default is not None and not out:
        return default
    return out


def design_modules(root=ROOT):
    """{module: {block dir, ...}} for every module defined under rtl/<dir>/
    (comments stripped), less the generated, lint and top trees."""
    out = collections.defaultdict(set)
    for p in glob.glob(os.path.join(root, "rtl", "**", "*.sv"), recursive=True):
        rel = os.path.relpath(p, root).replace(os.sep, "/").split("/")
        if len(rel) < 3 or rel[1] in NOT_BLOCKS:
            continue
        t = strip(open(p, errors="replace").read())
        for m in re.findall(r"^\s*module\s+(?:automatic\s+)?(\w+)", t, re.M):
            out[m].add(rel[1])
    return out


def strip(text):
    text = re.sub(r"/\*.*?\*/", " ", text, flags=re.S)
    return re.sub(r"//[^\n]*", "", text)


def unit_modules(root=ROOT):
    """{unit: module} from test/**/cg-units.json and ngd-units.json."""
    out = {}
    for f in sorted(glob.glob(os.path.join(root, "test", "**", "*-units.json"), recursive=True)):
        try:
            d = json.load(open(f))
        except ValueError:
            continue
        for u in (d.get("units", []) if isinstance(d, dict) else d):
            if isinstance(u, dict) and "name" in u and "module" in u:
                out.setdefault(u["name"], u["module"])
    return out


def entries(name, data):
    """(key, kind, module-or-unit, entry id) for each entry of a file."""
    for key, kind in FILES[name].items():
        v = data.get(key, _default(kind))
        if kind == "list":
            for i, e in enumerate(v):
                yield key, kind, (e.get("module") if isinstance(e, dict) else None), \
                    "%s[%d]" % (key, i)
        else:
            for k in v:
                yield key, kind, k, "%s.%s" % (key, k)


def blocks_with_rtl(root=ROOT):
    """rtl/'s directories that hold a block's (or the shared) RTL."""
    return sorted(d for d in os.listdir(os.path.join(root, "rtl"))
                  if os.path.isdir(os.path.join(root, "rtl", d)) and d not in NOT_BLOCKS)


def resolver(root=ROOT):
    """mod -> the rtl/ directory its budgets belong in, or None: where its
    RTL is; for a module defined nowhere (a removed module's historical
    entry), the block its name starts with."""
    mods = design_modules(root)
    blocks = sorted(blocks_with_rtl(root), key=len, reverse=True)

    def where(mod):
        d = mods.get(mod)
        if d:
            return sorted(d)[0] if len(d) == 1 else None
        for b in blocks:
            if mod and mod.startswith(b + "_"):
                return b
        return None
    return where


def problems(root=ROOT):
    """Every way the tree breaks the layout, as strings."""
    bad = []
    units = unit_modules(root)
    blocks = set(blocks_with_rtl(root))
    where = resolver(root)
    # The index files: a comment, nothing else.
    for name in FILES:
        p = index_path(name, root)
        if not os.path.exists(p):
            continue
        d = json.load(open(p))
        held = [eid for _, _, _, eid in entries(name, d)]
        extra = sorted(set(d) - {"_comment"} - set(FILES[name]))
        if held or extra:
            bad.append("rtl/%s holds %s: its entries live in rtl/<blk>/budget/%s now "
                       "(Daniel, 2026-12-25); run python3 tools/ccv_budget.py --split"
                       % (name, ", ".join(held[:6] + extra) + (" ..." if len(held) > 6 else ""),
                          name))
    # Every budget file under a budget directory, and only budget files there.
    for p in sorted(glob.glob(os.path.join(root, "rtl", "**", "*.ngd.json"), recursive=True)):
        rel = os.path.relpath(p, root).replace(os.sep, "/")
        if rel.startswith("rtl/lint/"):
            continue                       # gate-scope's fixture guard refuses these
        if dir_block(p, root) is None:
            bad.append("%s: a budget lives in rtl/<blk>/%s/ (Daniel, 2026-12-25); run "
                       "python3 tools/ccv_budget.py --split" % (rel, BUDGET))
    for d in sorted(glob.glob(os.path.join(root, "rtl", "*", BUDGET))):
        blk = dir_block(os.path.join(d, "x"), root)
        if blk not in blocks:
            bad.append("%s: rtl/%s/ is not a block's RTL directory" % (
                os.path.relpath(d, root), blk))
        for f in sorted(os.listdir(d)):
            rel = os.path.relpath(os.path.join(d, f), root).replace(os.sep, "/")
            if f.endswith(".ngd.json"):
                mod = f[:-len(".ngd.json")]
                h = where(mod)
                if h != blk:
                    bad.append("%s: %s's RTL is %s, not rtl/%s/: a block's budget directory "
                               "holds its own modules' budgets only" % (
                                   rel, mod, "under rtl/%s/" % h if h else "nowhere", blk))
                continue
            if f not in FILES:
                bad.append("%s: not a budget file (%s, or <module>.ngd.json)"
                           % (rel, ", ".join(sorted(FILES))))
                continue
            try:
                data = json.load(open(os.path.join(d, f)))
            except ValueError as e:
                bad.append("%s: not JSON (%s)" % (rel, e))
                continue
            extra = sorted(set(data) - {"_comment"} - set(FILES[f]))
            if extra:
                bad.append("%s: unknown key(s) %s" % (rel, ", ".join(extra)))
            for key, kind, k, eid in entries(f, data):
                mod = units.get(k) if kind == "unit" else k
                if kind == "unit" and mod is None:
                    bad.append("%s %s: no unit %s in test/**/*-units.json" % (rel, eid, k))
                    continue
                h = where(mod)
                if h != blk:
                    bad.append("%s %s: %s's RTL is %s, not rtl/%s/: an entry may excuse "
                               "only its own block's modules (Daniel, 2026-12-25)" % (
                                   rel, eid, mod, "under rtl/%s/" % h if h else "nowhere", blk))
    return bad


def split(root=ROOT, say=print):
    """Move every index file's entries, and every stray <module>.ngd.json,
    to its block's budget directory. Returns what it could not place."""
    units = unit_modules(root)
    where = resolver(root)
    left = []
    for name, keys in FILES.items():
        p = index_path(name, root)
        if not os.path.exists(p):
            continue
        d = json.load(open(p))
        per = collections.defaultdict(lambda: {})
        keep = {k: d[k] for k in d if k == "_comment"}
        for key, kind in keys.items():
            v = d.get(key, _default(kind))
            rest = _default(kind)
            items = enumerate(v) if kind == "list" else v.items()
            for k, e in items:
                mod = e.get("module") if kind == "list" else (
                    units.get(k) if kind == "unit" else k)
                b = where(mod) if mod else None
                if b is None:
                    left.append("rtl/%s %s %s: no block for %s" % (name, key, k, mod))
                    if kind == "list":
                        rest.append(e)
                    else:
                        rest[k] = e
                    continue
                tgt = per[b].setdefault(key, _default(kind))
                if kind == "list":
                    tgt.append(e)
                else:
                    tgt[k] = e
            if rest:
                keep[key] = rest
        for b, data in sorted(per.items()):
            out = os.path.join(root, "rtl", b, BUDGET, name)
            os.makedirs(os.path.dirname(out), exist_ok=True)
            cur = json.load(open(out)) if os.path.exists(out) else {
                "_comment": "rtl/%s's entries for rtl/%s/ (Daniel, 2026-12-25): the rules "
                            "are in rtl/%s's _comment and tools/ccv_budget.py" % (name, b, name)}
            for key, v in data.items():
                kind = keys[key]
                if kind == "list":
                    cur.setdefault(key, []).extend(v)
                else:
                    cur.setdefault(key, {}).update(v)
            with open(out, "w") as fh:
                json.dump(cur, fh, indent=2)
                fh.write("\n")
            say("  %s: %d entr%s from rtl/%s" % (os.path.relpath(out, root), sum(map(len, data.values())),
                                                 "y" if sum(map(len, data.values())) == 1 else "ies", name))
        with open(p, "w") as fh:
            json.dump(keep, fh, indent=2)
            fh.write("\n")
    for p in sorted(glob.glob(os.path.join(root, "rtl", "**", "*.ngd.json"), recursive=True)):
        rel = os.path.relpath(p, root).replace(os.sep, "/")
        if rel.startswith("rtl/lint/") or dir_block(p, root) is not None:
            continue
        mod = os.path.basename(p)[:-len(".ngd.json")]
        b = where(mod) or rel.split("/")[1]
        out = os.path.join(root, "rtl", b, BUDGET, os.path.basename(p))
        if os.path.exists(out):
            left.append("%s: %s already exists" % (rel, os.path.relpath(out, root)))
            continue
        os.makedirs(os.path.dirname(out), exist_ok=True)
        shutil.move(p, out)
        say("  %s -> %s" % (rel, os.path.relpath(out, root)))
    return left


def selftest():
    bad = []

    def expect(c, what):
        if not c:
            bad.append(what)

    def tree(files):
        t = tempfile.mkdtemp(prefix="ccv-budget-")
        for rel, body in files.items():
            p = os.path.join(t, rel)
            os.makedirs(os.path.dirname(p), exist_ok=True)
            with open(p, "w") as fh:
                fh.write(body if isinstance(body, str) else json.dumps(body))
        return t
    base = {
        "rtl/aaa/aaa_a.sv": "module aaa_a; endmodule\n",
        "rtl/bbb/bbb_b.sv": "// module aaa_c; a comment\nmodule bbb_b; endmodule\n",
        "rtl/common/ccv_common_x.sv": "module ccv_common_x; endmodule\n",
        "test/aaa/cg-units.json": {"units": [{"name": "aaa_a_u", "module": "aaa_a"}]},
        "rtl/cg-waivers.json": {"_comment": "index"},
    }
    good = dict(base, **{
        "rtl/aaa/budget/cg-waivers.json": {"waivers": [{"module": "aaa_a", "rule": "CG-1"}]},
        "rtl/aaa/budget/size-ratchet.json": {"units": {"aaa_a_u": 1}},
        "rtl/aaa/budget/aaa_a.ngd.json": {},
        "rtl/bbb/budget/ngd-ratchet.json": {"flow": {"bbb_b": [], "bbb_gone": []}},
        "rtl/common/budget/cg-waivers.json": {"waivers": [{"module": "ccv_common_x"}]},
    })
    t = tree(good)
    expect(problems(t) == [], "a well-placed tree: %s" % problems(t))
    expect(len(load("cg-waivers.json", "waivers", root=t)) == 2, "load merges the blocks' lists")
    expect(set(load("ngd-ratchet.json", "flow", root=t)) == {"bbb_b", "bbb_gone"},
           "load merges the blocks' dicts")
    shutil.rmtree(t)
    # Each must fail: the controls.
    for what, change in (
            ("another block's module", {"rtl/bbb/budget/cg-waivers.json":
                                        {"waivers": [{"module": "aaa_a"}]}}),
            ("a module only a comment names", {"rtl/bbb/budget/cg-waivers.json":
                                               {"waivers": [{"module": "aaa_c"}]}}),
            ("another block's unit", {"rtl/bbb/budget/size-ratchet.json":
                                      {"units": {"aaa_a_u": 1}}}),
            ("an unknown unit", {"rtl/aaa/budget/size-ratchet.json": {"units": {"nope": 1}}}),
            ("another block's .ngd.json", {"rtl/bbb/budget/aaa_a.ngd.json": {}}),
            ("a .ngd.json beside the RTL", {"rtl/aaa/aaa_a.ngd.json": {}}),
            ("an entry in the index file", {"rtl/cg-waivers.json":
                                            {"_comment": "x", "waivers": [{"module": "aaa_a"}]}}),
            ("a stray file in budget/", {"rtl/aaa/budget/notes.json": {}}),
            ("an unknown key", {"rtl/aaa/budget/cg-ratchet.json": {"modulez": {}}}),
            ("a budget directory outside a block", {"rtl/generated/budget/cg-waivers.json": {}}),
            # A key in two blocks' files is one block's key in another's:
            # the same-block rule refuses it, so no second check is needed.
            ("a key in two files", {"rtl/bbb/budget/ngd-ratchet.json": {"flow": {"bbb_b": []}},
                                    "rtl/aaa/budget/ngd-ratchet.json": {"flow": {"bbb_b": []}}}),
    ):
        t = tree(dict(good, **change))
        expect(problems(t), "a tree with %s passes" % what)
        shutil.rmtree(t)
    # --split puts entries and budgets home, and leaves a clean tree.
    t = tree(dict(base, **{
        "rtl/cg-waivers.json": {"_comment": "index", "waivers": [
            {"module": "aaa_a"}, {"module": "bbb_b"}, {"module": "ccv_common_x"}]},
        "rtl/aaa/aaa_a.ngd.json": {"x": 1},
        "rtl/aaa/budget/cg-waivers.json": {"waivers": [{"module": "aaa_a", "rule": "old"}]},
    }))
    left = split(t, say=lambda *_: None)
    expect(left == [], "split left %s" % left)
    expect(problems(t) == [], "split leaves problems: %s" % problems(t))
    expect(len(json.load(open(os.path.join(t, "rtl/aaa/budget/cg-waivers.json")))["waivers"]) == 2,
           "split appends to a block's file")
    expect(os.path.exists(os.path.join(t, "rtl/aaa/budget/aaa_a.ngd.json")), "split moves a budget")
    expect(json.load(open(os.path.join(t, "rtl/cg-waivers.json"))) == {"_comment": "index"},
           "split empties the index")
    shutil.rmtree(t)
    for b in bad:
        sys.stderr.write("ccv_budget selftest: %s\n" % b)
    if not bad:
        print("  budget layout: an entry or budget outside its own block's rtl/<blk>/budget/, "
              "an index entry, a stray file, a key in two files each refused; --split "
              "puts them home")
    return 1 if bad else 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--split", action="store_true")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    if a.split:
        left = split()
        for l in left:
            print("  not placed: " + l)
        if left:
            return 1
    bad = problems()
    for b in bad:
        print("  " + b)
    if not bad:
        print("  budget layout: every budget in its own block's rtl/<blk>/%s/ "
              "(Daniel, 2026-12-25)" % BUDGET)
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
