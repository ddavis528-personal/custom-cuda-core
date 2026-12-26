#!/usr/bin/env python3
"""Block-scoped budget files (Daniel, 2026-12-25).

"Any change to the clock-gate waivers forces a rerun of all blocks ... Can we
split the global file into block-scoped files (with appropriate protection
that only that block can be effected there) that can trigger rerun only
within that block? Can we do the same with other waivers files? ... Can we
create a new sub-directory for budget files?" Layout rtl/<blk>/budget/,
budgets only (the user's picks, the same day). "I actually didn't want the
waivers to be mixed in with the budgets. Should we have another separate
sub-directory for waivers? This could include all overrides for CG, NGD,
and lint (including stage feedback)" (the user, the same day): every
override in rtl/<blk>/waivers/, the budgets alone in rtl/<blk>/budget/.

The architect's port budgets, in the budget directory of the block whose
RTL they govern, rtl/<blk>/budget/:

  <module>.ngd.json          the port budgets (check-ngd, check-cg)

Every override, in the waivers directory beside the RTL it excuses,
rtl/<blk>/waivers/:

  cg-waivers.json            {"waivers": [...]}           (check-cg)
  cg-ratchet.json            {"modules", "findings"}       (check-cg)
  array-cg-ratchet.json      {"instances"}                 (check-cg)
  size-ratchet.json          {"units"}          (check-cg, check-ngd)
  ngd-ratchet.json           {"modules", "fanout", "macro", "interim", "flow"}
  ngd-fanout-baseline.json   {"modules"}                   (check-ngd)
  macro-waivers.json         {"waivers": [...]}            (check-ngd)
  stage-ratchet.json         {"modules"}         (the lint, CCV-L29)
  declare-ratchet.json       {"entries": [...]}  (the lint, CCV-L30)
  conn-ratchet.json          {"entries": [...]}  (the lint, CCV-L23)
  v95-ratchet.json           {"entries": [...]}  (the lint, CCV-L31)
  <module>.feedback.json     CCV-L23's signed declarations (the lint)

A file names only its own block's modules (or, for size-ratchet, units of
them; a conn-ratchet entry its "parent"): problems() refuses an entry for
a module whose RTL is not under rtl/<blk>/, and a <module>.feedback.json
whose module no .sv beside the waivers directory defines, so a block's
change can reach only that block's measurement, and tools/gate-scope.py
runs check-cg and check-ngd on that block alone (cg@<blk>, ngd@<blk>), and
of those only the sections that read the file. rtl/common/, rtl/clk/ and
rtl/macro/ hold modules every block instances: their directories rerun
every block. The lint's own fixtures keep their feedback declarations in
rtl/lint/waivers/ the same way, and so does any RTL directory outside
rtl/ that the lint reads (sim/rau/rtl-wip/).

rtl/<name>.json, where each file lived before, stays as an empty index
(its "_comment" and nothing else), so the docs that name it and a branch
that still adds to it both land somewhere: problems() fails while it holds
an entry, and `ccv_budget.py --split` moves its entries, any
<module>.ngd.json outside a budget directory and any <module>.feedback.json
outside a waivers directory to where they belong.

A merge of a branch that still edits rtl/<name>.json conflicts there, the
other side holding only the index: `ccv_budget.py --resolve` takes the
full side's change since the merge base (git's stages 1 to 3), applies its
removals and changed entries to the block files and its additions through
--split, writes the index back, and stages what it wrote.

A branch made before the move that edits a <module>.ngd.json or a
<module>.feedback.json beside the RTL merges cleanly: git follows the
rename.

  python3 tools/ccv_budget.py --check      every problem, exit 1 on any
  python3 tools/ccv_budget.py --split      move entries and budgets home
  python3 tools/ccv_budget.py --resolve    settle a conflicted index file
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
WAIVERS = "waivers"
FEEDBACK = ".feedback.json"
# A file's keys: "list" entries carry "module" ("list:<field>", that field);
# "module" dicts are keyed by module; "unit" dicts by unit name
# (test/**/cg-units.json, ngd-units.json).
FILES = {
    "cg-waivers.json": {"waivers": "list"},
    "cg-ratchet.json": {"modules": "module", "findings": "module"},
    "array-cg-ratchet.json": {"instances": "module"},
    "size-ratchet.json": {"units": "unit"},
    "ngd-ratchet.json": {"modules": "module", "fanout": "module", "macro": "module",
                         "interim": "module", "flow": "module"},
    "ngd-fanout-baseline.json": {"modules": "module"},
    "macro-waivers.json": {"waivers": "list"},
    "stage-ratchet.json": {"modules": "module"},
    "declare-ratchet.json": {"entries": "list"},
    "conn-ratchet.json": {"entries": "list:parent"},
    "v95-ratchet.json": {"entries": "list"},
}
# Directories of modules every block instances: their budgets rerun all.
SHARED = ("common", "clk", "macro")
# Never a block's: generated, the lint fixtures, the generated top.
NOT_BLOCKS = ("generated", "lint", "top")


def index_path(name, root=ROOT):
    return os.path.join(root, "rtl", name)


def paths(name, root=ROOT):
    """Every rtl/<blk>/waivers/<name>, sorted."""
    return sorted(p for p in glob.glob(os.path.join(root, "rtl", "*", WAIVERS, name))
                  if os.path.relpath(p, root).replace(os.sep, "/").split("/")[1] not in NOT_BLOCKS)


def dir_block(path, root=ROOT, sub=BUDGET):
    """rtl/<blk>/<sub>/<file> -> blk, else None."""
    p = os.path.relpath(path, root).replace(os.sep, "/").split("/")
    return p[1] if len(p) == 4 and p[0] == "rtl" and p[2] == sub else None


def _is_list(kind):
    return kind.split(":")[0] == "list"


def _field(kind):
    return kind.split(":")[1] if ":" in kind else "module"


def _default(kind):
    return [] if _is_list(kind) else {}


def load(name, key, default=None, root=ROOT):
    """The merge of every block's rtl/<blk>/waivers/<name>[key]: a list's
    entries in file order, a dict's keys (a key is in its own block's file
    only, so no two files share one). The index file rtl/<name> is never read."""
    kind = FILES[name][key]
    out = _default(kind)
    for p in paths(name, root):
        v = json.load(open(p)).get(key, _default(kind))
        if _is_list(kind):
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
        if _is_list(kind):
            for i, e in enumerate(v):
                yield key, kind, (e.get(_field(kind)) if isinstance(e, dict) else None), \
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


def sv_modules(d):
    """The modules the .sv and .v files directly in directory d define."""
    out = set()
    for f in glob.glob(os.path.join(d, "*.sv")) + glob.glob(os.path.join(d, "*.v")):
        out |= set(re.findall(r"^\s*module\s+(?:automatic\s+)?(\w+)", strip(
            open(f, errors="replace").read()), re.M))
    return out


def stray_feedback(root=ROOT):
    """Every <module>.feedback.json under rtl/ not in a waivers directory."""
    return sorted(p for p in glob.glob(os.path.join(root, "rtl", "**", "*" + FEEDBACK),
                                       recursive=True)
                  if os.path.basename(os.path.dirname(p)) != WAIVERS)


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
            bad.append("rtl/%s holds %s: its entries live in rtl/<blk>/%s/%s now "
                       "(Daniel, 2026-12-25); run python3 tools/ccv_budget.py --split"
                       % (name, ", ".join(held[:6] + extra) + (" ..." if len(held) > 6 else ""),
                          WAIVERS, name))
    # Every budget file under a budget directory, and only budget files there.
    for p in sorted(glob.glob(os.path.join(root, "rtl", "**", "*.ngd.json"), recursive=True)):
        rel = os.path.relpath(p, root).replace(os.sep, "/")
        if rel.startswith("rtl/lint/"):
            continue                       # gate-scope's fixture guard refuses these
        if dir_block(p, root) is None:
            bad.append("%s: a budget lives in rtl/<blk>/%s/ (Daniel, 2026-12-25); run "
                       "python3 tools/ccv_budget.py --split" % (rel, BUDGET))
    # Every feedback declaration in the waivers directory beside its RTL.
    for p in stray_feedback(root):
        bad.append("%s: a feedback declaration lives in the %s/ directory beside its RTL "
                   "(the user, 2026-12-25); run python3 tools/ccv_budget.py --split"
                   % (os.path.relpath(p, root).replace(os.sep, "/"), WAIVERS))
    for d in sorted(glob.glob(os.path.join(root, "rtl", "*", BUDGET))):
        blk = dir_block(os.path.join(d, "x"), root)
        if blk not in blocks:
            bad.append("%s: rtl/%s/ is not a block's RTL directory" % (
                os.path.relpath(d, root), blk))
        for f in sorted(os.listdir(d)):
            rel = os.path.relpath(os.path.join(d, f), root).replace(os.sep, "/")
            if not f.endswith(".ngd.json"):
                bad.append("%s: not a budget (<module>.ngd.json): %s belongs in "
                           "rtl/%s/%s/ (the user, 2026-12-25)" % (
                               rel, "an override" if f in FILES or f.endswith(FEEDBACK)
                               else "anything else", blk, WAIVERS))
                continue
            mod = f[:-len(".ngd.json")]
            h = where(mod)
            if h != blk:
                bad.append("%s: %s's RTL is %s, not rtl/%s/: a block's budget directory "
                           "holds its own modules' budgets only" % (
                               rel, mod, "under rtl/%s/" % h if h else "nowhere", blk))
    for d in sorted(glob.glob(os.path.join(root, "rtl", "**", WAIVERS), recursive=True)):
        if not os.path.isdir(d):
            continue
        parent = os.path.dirname(d)
        prel = os.path.relpath(parent, root).replace(os.sep, "/").split("/")
        blk = prel[1] if len(prel) == 2 else None
        lint = prel[:2] == ["rtl", "lint"]
        if not lint and blk not in blocks:
            bad.append("%s: %s/ is not a block's RTL directory" % (
                os.path.relpath(d, root), "/".join(prel)))
            continue
        defined = None
        for f in sorted(os.listdir(d)):
            rel = os.path.relpath(os.path.join(d, f), root).replace(os.sep, "/")
            if f.endswith(FEEDBACK):
                if defined is None:
                    defined = sv_modules(parent)
                mod = f[:-len(FEEDBACK)]
                if mod not in defined:
                    bad.append("%s: no .sv in %s/ defines %s: a feedback declaration sits in "
                               "the waivers directory beside its own module's RTL" % (
                                   rel, "/".join(prel), mod))
                continue
            if lint or f not in FILES:
                bad.append("%s: not an override (%s, or <module>%s)%s" % (
                    rel, ", ".join(sorted(FILES)), FEEDBACK,
                    "; a budget belongs in rtl/%s/%s/" % (blk, BUDGET)
                    if f.endswith(".ngd.json") else ""))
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
    # One entry stands once in a list, across every block's file (MI-270).
    for name, keys in FILES.items():
        for key, kind in keys.items():
            if not _is_list(kind):
                continue
            seen = collections.defaultdict(list)
            for path in paths(name, root):
                try:
                    v = json.load(open(path)).get(key, [])
                except ValueError:
                    continue                   # reported above
                rel = os.path.relpath(path, root).replace(os.sep, "/")
                for i, e in enumerate(v):
                    seen[ident(name, e)].append("%s %s[%d]" % (rel, key, i))
            for k, where_ in sorted(seen.items()):
                if len(where_) > 1:
                    bad.append("%s: %s stands %d times (%s): an entry stands once; keep one "
                               "(MI-270)" % (where_[0], k, len(where_), ", ".join(where_)))
    return bad


def split(root=ROOT, say=print):
    """Move every index file's entries to its block's waivers directory,
    every stray <module>.ngd.json to its block's budget directory, and
    every stray <module>.feedback.json to the waivers directory beside it.
    Returns what it could not place."""
    units = unit_modules(root)
    where = resolver(root)
    left = []
    for name, keys in FILES.items():
        p = index_path(name, root)
        if not os.path.exists(p):
            continue
        try:
            d = json.load(open(p))
        except ValueError as e:
            left.append("rtl/%s: not JSON (%s): resolve its conflict first; left as it is"
                        % (name, e))
            continue
        per = collections.defaultdict(lambda: {})
        keep = {k: d[k] for k in d if k == "_comment"}
        for key, kind in keys.items():
            v = d.get(key, _default(kind))
            rest = _default(kind)
            items = enumerate(v) if _is_list(kind) else v.items()
            for k, e in items:
                mod = e.get(_field(kind)) if _is_list(kind) else (
                    units.get(k) if kind == "unit" else k)
                b = where(mod) if mod else None
                if b is None:
                    left.append("rtl/%s %s %s: no block for %s" % (name, key, k, mod))
                    if _is_list(kind):
                        rest.append(e)
                    else:
                        rest[k] = e
                    continue
                tgt = per[b].setdefault(key, _default(kind))
                if _is_list(kind):
                    tgt.append(e)
                else:
                    tgt[k] = e
            if rest:
                keep[key] = rest
        for b, data in sorted(per.items()):
            out = os.path.join(root, "rtl", b, WAIVERS, name)
            os.makedirs(os.path.dirname(out), exist_ok=True)
            cur = json.load(open(out)) if os.path.exists(out) else {
                "_comment": "rtl/%s's entries for rtl/%s/ (Daniel, 2026-12-25): the rules "
                            "are in rtl/%s's _comment and tools/ccv_budget.py" % (name, b, name)}
            for key, v in data.items():
                if _is_list(keys[key]):
                    cur.setdefault(key, []).extend(v)
                else:
                    cur.setdefault(key, {}).update(v)
            with open(out, "w") as fh:
                json.dump(cur, fh, indent=2)
                fh.write("\n")
            n = sum(map(len, data.values()))
            say("  %s: %d entr%s from rtl/%s" % (os.path.relpath(out, root), n,
                                                 "y" if n == 1 else "ies", name))
        with open(p, "w") as fh:
            json.dump(keep, fh, indent=2)
            fh.write("\n")
    moves = []
    for p in sorted(glob.glob(os.path.join(root, "rtl", "**", "*.ngd.json"), recursive=True)):
        rel = os.path.relpath(p, root).replace(os.sep, "/")
        if rel.startswith("rtl/lint/") or dir_block(p, root) is not None:
            continue
        mod = os.path.basename(p)[:-len(".ngd.json")]
        b = where(mod) or rel.split("/")[1]
        moves.append((p, os.path.join(root, "rtl", b, BUDGET, os.path.basename(p))))
    for p in stray_feedback(root):
        moves.append((p, os.path.join(os.path.dirname(p), WAIVERS, os.path.basename(p))))
    for p, out in moves:
        rel = os.path.relpath(p, root).replace(os.sep, "/")
        if os.path.exists(out):
            left.append("%s: %s already exists" % (rel, os.path.relpath(out, root)))
            continue
        os.makedirs(os.path.dirname(out), exist_ok=True)
        shutil.move(p, out)
        say("  %s -> %s" % (rel, os.path.relpath(out, root)))
    return left


def _key(e):
    return json.dumps(e, sort_keys=True)


# What makes two list entries the same entry: the fields their reader
# matches on (check-cg's waiver_for: module, rule, target and, when it names
# one, the enable, so two CG-3 waivers of one register's gates differ;
# check-ngd's macro waiver: module, instance); any other list's entry is all
# of it. waiver_for takes the first match, so a second copy excuses nothing,
# and it hides a merge's repeat (MI-270: a rerun --resolve added miu_rec's
# waivers three times).
IDENT = {"cg-waivers.json": ("module", "rule", "target", "enable"),
         "macro-waivers.json": ("module", "instance")}


def ident(name, e):
    f = IDENT.get(name)
    if f and isinstance(e, dict):
        return json.dumps([e.get(k) for k in f])
    return _key(e)


def resolve(name, base, full, stub, root=ROOT, say=print):
    """Apply `full`'s change since `base` (both whole rtl/<name> documents
    of the old layout) to the block files under `root`, and leave the index
    as `stub`. Returns what --split could not place."""
    keys = FILES[name]
    adds = {}
    for key, kind in keys.items():
        b = base.get(key, _default(kind))
        f = full.get(key, _default(kind))
        if _is_list(kind):
            gone = collections.Counter(map(_key, b)) - collections.Counter(map(_key, f))
            new = collections.Counter(map(_key, f)) - collections.Counter(map(_key, b))
            adds[key] = []
            for e in f:
                if new[_key(e)] > 0:
                    new[_key(e)] -= 1
                    adds[key].append(e)
        else:
            # A changed key needs no removal: --split's update overwrites
            # it, in the one block its module names.
            gone = {k: 1 for k in b if k not in f}
            adds[key] = {k: v for k, v in f.items() if k not in b or b[k] != v}
        for path in paths(name, root):
            d = json.load(open(path))
            if key not in d:
                continue
            if _is_list(kind):
                kept = []
                for e in d[key]:
                    if gone.get(_key(e), 0) > 0:
                        gone[_key(e)] -= 1
                    else:
                        kept.append(e)
                n = len(d[key]) - len(kept)
                d[key] = kept
            else:
                n = sum(1 for k in list(d[key]) if gone.get(k) and d[key].pop(k, None) is not None)
            if n:
                with open(path, "w") as fh:
                    json.dump(d, fh, indent=2)
                    fh.write("\n")
                say("  %s: %d entr%s removed or replaced" % (
                    os.path.relpath(path, root), n, "y" if n == 1 else "ies"))
    # An addition the block files already hold is not added again: a rerun
    # after a crash, or both sides adding the same entry, would repeat it
    # (MI-270). One held with other text is both sides' change: reported.
    left = []
    for key, kind in keys.items():
        if not _is_list(kind) or not adds.get(key):
            continue
        held = {}
        for path in paths(name, root):
            for e in json.load(open(path)).get(key, []):
                held.setdefault(ident(name, e), e)
        keep = []
        for e in adds[key]:
            h = held.get(ident(name, e))
            if h is None:
                keep.append(e)
                held[ident(name, e)] = e
            elif _key(h) == _key(e):
                say("  rtl/%s %s: %s already held; not added again" % (
                    name, key, ident(name, e)))
            else:
                left.append("rtl/%s %s: %s is held with other text than this side's; "
                            "both sides changed it: resolve by hand" % (
                                name, key, ident(name, e)))
        adds[key] = keep
    idx = dict(stub)
    idx.update({k: v for k, v in adds.items() if v})
    with open(index_path(name, root), "w") as fh:
        json.dump(idx, fh, indent=2)
        fh.write("\n")
    left += split(root, say)
    rest = {k: v for k, v in json.load(open(index_path(name, root))).items() if k != "_comment"}
    with open(index_path(name, root), "w") as fh:
        json.dump(dict(stub, **rest), fh, indent=2)
        fh.write("\n")
    return left


def _git(root, *a):
    import subprocess
    r = subprocess.run(["git"] + list(a), cwd=root, capture_output=True, text=True)
    return r.stdout if r.returncode == 0 else None


def resolve_merge(root=ROOT, say=print):
    """--resolve: each conflicted index file, from git's stages. Every
    conflicted file's index side is written first: resolve()'s --split reads
    every index file, and one still holding conflict markers stopped it
    (SW-25, SWEEP-22: cg-waivers.json and ngd-ratchet.json both conflicted)."""
    left = []
    done = []
    todo = []
    for name in FILES:
        rel = "rtl/" + name
        st = {n: _git(root, "show", ":%d:%s" % (n, rel)) for n in (1, 2, 3)}
        if st[2] is None and st[3] is None:
            continue
        docs = {n: json.loads(v) if v else {} for n, v in st.items()}
        stubs = [n for n in (2, 3) if set(docs[n]) <= {"_comment"} and
                 "rtl/<blk>/%s/" % WAIVERS in docs[n].get("_comment", "")]
        fulls = [n for n in (2, 3) if n not in stubs]
        if len(stubs) != 1 or len(fulls) != 1:
            left.append("%s: not one index and one full list (stages 2, 3); resolve by hand" % rel)
            continue
        todo.append((name, rel, docs, stubs[0], fulls[0]))
    for name, rel, docs, sn, _ in todo:
        with open(index_path(name, root), "w") as fh:
            json.dump(docs[sn], fh, indent=2)
            fh.write("\n")
    for name, rel, docs, sn, fn in todo:
        say("  %s: the %s side's change since the merge base, into rtl/<blk>/%s/"
            % (rel, "ours" if fn == 2 else "theirs", WAIVERS))
        left += resolve(name, docs[1], docs[fn], docs[sn], root, say)
        done.append(rel)
    if done:
        _git(root, "add", "--", *done)
        _git(root, "add", "-A", "--", "rtl")
    return done, left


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
        "rtl/aaa/waivers/cg-waivers.json": {"waivers": [{"module": "aaa_a", "rule": "CG-1"}]},
        "rtl/aaa/waivers/size-ratchet.json": {"units": {"aaa_a_u": 1}},
        "rtl/aaa/budget/aaa_a.ngd.json": {},
        "rtl/aaa/waivers/aaa_a.feedback.json": {"reads": {}},
        "rtl/aaa/waivers/conn-ratchet.json": {"entries": [{"parent": "aaa_a", "port": "x"}]},
        "rtl/bbb/waivers/ngd-ratchet.json": {"flow": {"bbb_b": [], "bbb_gone": []}},
        "rtl/bbb/waivers/stage-ratchet.json": {"modules": {"bbb_b": ["n"]}},
        "rtl/common/waivers/cg-waivers.json": {"waivers": [{"module": "ccv_common_x"}]},
        "rtl/lint/lint_m.sv": "module lint_m; endmodule\n",
        "rtl/lint/waivers/lint_m.feedback.json": {},
    })
    t = tree(good)
    expect(problems(t) == [], "a well-placed tree: %s" % problems(t))
    expect(len(load("cg-waivers.json", "waivers", root=t)) == 2, "load merges the blocks' lists")
    expect(set(load("ngd-ratchet.json", "flow", root=t)) == {"bbb_b", "bbb_gone"},
           "load merges the blocks' dicts")
    expect(load("conn-ratchet.json", "entries", root=t) == [{"parent": "aaa_a", "port": "x"}],
           "load reads a lint ratchet")
    shutil.rmtree(t)
    # Each must fail: the controls.
    for what, change in (
            ("another block's module", {"rtl/bbb/waivers/cg-waivers.json":
                                        {"waivers": [{"module": "aaa_a"}]}}),
            ("a module only a comment names", {"rtl/bbb/waivers/cg-waivers.json":
                                               {"waivers": [{"module": "aaa_c"}]}}),
            ("another block's unit", {"rtl/bbb/waivers/size-ratchet.json":
                                      {"units": {"aaa_a_u": 1}}}),
            ("an unknown unit", {"rtl/aaa/waivers/size-ratchet.json": {"units": {"nope": 1}}}),
            ("another block's .ngd.json", {"rtl/bbb/budget/aaa_a.ngd.json": {}}),
            ("a .ngd.json beside the RTL", {"rtl/aaa/aaa_a.ngd.json": {}}),
            ("a .ngd.json among the waivers", {"rtl/aaa/waivers/aaa_a.ngd.json": {}}),
            ("an override among the budgets", {"rtl/aaa/budget/cg-waivers.json": {}}),
            ("a feedback declaration among the budgets", {"rtl/aaa/budget/aaa_a.feedback.json": {}}),
            ("a feedback declaration beside the RTL", {"rtl/aaa/aaa_a.feedback.json": {}}),
            ("a lint fixture's feedback beside it", {"rtl/lint/lint_m.feedback.json": {}}),
            ("another block's feedback declaration", {"rtl/bbb/waivers/aaa_a.feedback.json": {}}),
            ("a feedback declaration for no module", {"rtl/aaa/waivers/aaa_z.feedback.json": {}}),
            ("an override among the lint fixtures", {"rtl/lint/waivers/cg-waivers.json": {}}),
            ("another block's conn-ratchet parent", {"rtl/bbb/waivers/conn-ratchet.json":
                                                     {"entries": [{"parent": "aaa_a"}]}}),
            ("another block's stage-ratchet module", {"rtl/aaa/waivers/stage-ratchet.json":
                                                      {"modules": {"bbb_b": ["n"]}}}),
            ("an entry in the index file", {"rtl/cg-waivers.json":
                                            {"_comment": "x", "waivers": [{"module": "aaa_a"}]}}),
            ("a stray file in waivers/", {"rtl/aaa/waivers/notes.json": {}}),
            ("an unknown key", {"rtl/aaa/waivers/cg-ratchet.json": {"modulez": {}}}),
            ("a budget directory outside a block", {"rtl/generated/budget/x.ngd.json": {}}),
            ("a waivers directory outside a block", {"rtl/generated/waivers/cg-waivers.json": {}}),
            # A key in two blocks' files is one block's key in another's:
            # the same-block rule refuses it, so no second check is needed.
            ("a key in two files", {"rtl/bbb/waivers/ngd-ratchet.json": {"flow": {"bbb_b": []}},
                                    "rtl/aaa/waivers/ngd-ratchet.json": {"flow": {"bbb_b": []}}}),
            # MI-270: one waiver twice, its text differing, and a lint
            # ratchet's entry twice.
            ("a CG waiver twice", {"rtl/aaa/waivers/cg-waivers.json": {"waivers": [
                {"module": "aaa_a", "rule": "CG-1", "target": "r", "why": "a"},
                {"module": "aaa_a", "rule": "CG-1", "target": "r", "why": "b"}]}}),
            ("a lint ratchet entry twice", {"rtl/aaa/waivers/conn-ratchet.json": {"entries": [
                {"parent": "aaa_a", "port": "x"}, {"parent": "aaa_a", "port": "x"}]}}),
    ):
        t = tree(dict(good, **change))
        expect(problems(t), "a tree with %s passes" % what)
        shutil.rmtree(t)
    # (control) Two CG-3 waivers of one register, told apart by the enable
    # each names (check-cg's waiver_for; WI's rau_ctx cnt_q_ca02h), pass.
    t = tree(dict(good, **{"rtl/aaa/waivers/cg-waivers.json": {"waivers": [
        {"module": "aaa_a", "rule": "CG-3", "target": "r", "enable": "g[8].en"},
        {"module": "aaa_a", "rule": "CG-3", "target": "r"}]}}))
    expect(problems(t) == [], "(control) two waivers of one register by enable: %s" % problems(t))
    shutil.rmtree(t)
    # --split puts entries, budgets and declarations home, and leaves a
    # clean tree.
    t = tree(dict(base, **{
        "rtl/cg-waivers.json": {"_comment": "index", "waivers": [
            {"module": "aaa_a"}, {"module": "bbb_b"}, {"module": "ccv_common_x"}]},
        "rtl/aaa/aaa_a.ngd.json": {"x": 1},
        "rtl/aaa/aaa_a.feedback.json": {"reads": {}},
        "rtl/aaa/waivers/cg-waivers.json": {"waivers": [{"module": "aaa_a", "rule": "old"}]},
    }))
    left = split(t, say=lambda *_: None)
    expect(left == [], "split left %s" % left)
    expect(problems(t) == [], "split leaves problems: %s" % problems(t))
    expect(len(json.load(open(os.path.join(t, "rtl/aaa/waivers/cg-waivers.json")))["waivers"]) == 2,
           "split appends to a block's file")
    expect(os.path.exists(os.path.join(t, "rtl/aaa/budget/aaa_a.ngd.json")), "split moves a budget")
    expect(os.path.exists(os.path.join(t, "rtl/aaa/waivers/aaa_a.feedback.json")),
           "split moves a feedback declaration")
    expect(json.load(open(os.path.join(t, "rtl/cg-waivers.json"))) == {"_comment": "index"},
           "split empties the index")
    shutil.rmtree(t)
    # --resolve: a branch's edit to the old global list lands in the block
    # files, its removal and its change included; the index stays empty.
    blocks = {
        "rtl/aaa/waivers/cg-waivers.json": {"waivers": [
            {"module": "aaa_a", "rule": "CG-1"}, {"module": "aaa_a", "rule": "CG-2"}]},
        "rtl/bbb/waivers/cg-waivers.json": {"waivers": [{"module": "bbb_b", "rule": "CG-1"}]},
        "rtl/bbb/waivers/ngd-ratchet.json": {"flow": {"bbb_b": [1], "bbb_x": [2]}},
    }
    t = tree(dict(base, **blocks))
    old_list = {"_comment": "old", "waivers": [
        {"module": "aaa_a", "rule": "CG-1"}, {"module": "aaa_a", "rule": "CG-2"},
        {"module": "bbb_b", "rule": "CG-1"}]}
    new_list = {"_comment": "old", "waivers": [
        {"module": "aaa_a", "rule": "CG-1"}, {"module": "bbb_b", "rule": "CG-1", "max": 3},
        {"module": "aaa_a", "rule": "CG-4"}]}
    stub = {"_comment": "index"}
    left = resolve("cg-waivers.json", old_list, new_list, stub, t, say=lambda *_: None)
    got = sorted(_key(e) for e in load("cg-waivers.json", "waivers", root=t))
    expect(left == [] and got == sorted(_key(e) for e in new_list["waivers"]),
           "resolve: the blocks hold the branch's list: %s %s" % (left, got))
    expect(json.load(open(os.path.join(t, "rtl/cg-waivers.json"))) == stub,
           "resolve leaves the index empty")
    open(os.path.join(t, "rtl/ngd-ratchet.json"), "w").write(json.dumps(stub))
    resolve("ngd-ratchet.json", {"flow": {"bbb_b": [1], "bbb_x": [2]}},
            {"flow": {"bbb_b": [0.5]}}, stub, t, say=lambda *_: None)
    expect(load("ngd-ratchet.json", "flow", root=t) == {"bbb_b": [0.5]},
           "resolve: a dict entry changed and one removed: %s"
           % load("ngd-ratchet.json", "flow", root=t))
    expect(problems(t) == [], "resolve leaves problems: %s" % problems(t))
    # MI-270: a rerun (after a crash wrote the first run's additions) adds
    # nothing again.
    resolve("cg-waivers.json", old_list, new_list, stub, t, say=lambda *_: None)
    got = sorted(_key(e) for e in load("cg-waivers.json", "waivers", root=t))
    expect(got == sorted(_key(e) for e in new_list["waivers"]) and problems(t) == [],
           "resolve run twice repeats its additions: %s" % got)
    # MI-270: an addition the blocks hold with other text (both sides
    # changed it) is reported and not added.
    both = dict(new_list, waivers=new_list["waivers"] + [
        {"module": "bbb_b", "rule": "CG-2", "why": "this side"}])
    j = os.path.join(t, "rtl/bbb/waivers/cg-waivers.json")
    d = json.load(open(j))
    d["waivers"].append({"module": "bbb_b", "rule": "CG-2", "why": "the other side"})
    open(j, "w").write(json.dumps(d))
    left = resolve("cg-waivers.json", new_list, both, stub, t, say=lambda *_: None)
    expect(len(left) == 1 and "both sides changed" in left[0] and problems(t) == [],
           "resolve: both sides' change to one waiver is not reported: %s %s"
           % (left, problems(t)))
    # An index file still holding conflict markers: split reports it and
    # goes on (MI-270 (1)).
    open(os.path.join(t, "rtl/ngd-ratchet.json"), "w").write("<<<<<<< ours\n{}\n")
    try:
        left = split(t, say=lambda *_: None)
        err = None
    except Exception as e:
        left, err = [], "%s: %s" % (type(e).__name__, e)
    expect(err is None and any("rtl/ngd-ratchet.json: not JSON" in x for x in left),
           "split on an index with conflict markers: %s" % (err or left))
    shutil.rmtree(t)
    # --resolve on a real merge with two index files conflicted (SW-25): a
    # branch edits the old lists of cg-waivers.json and ngd-ratchet.json,
    # the other moved both to the blocks; both edits land, nothing is left.
    if shutil.which("git"):
        t = tree(dict(base, **{"rtl/cg-waivers.json": old_list,
                               "rtl/ngd-ratchet.json": {"_comment": "old",
                                                        "flow": {"bbb_b": [1], "bbb_x": [2]}}}))
        g = lambda *a: _git(t, "-c", "user.name=t", "-c", "user.email=t@t", *a)
        g("init", "-q", "-b", "base")
        g("add", "-A")
        g("commit", "-qm", "base")
        g("checkout", "-qb", "edit")
        for n, d in (("cg-waivers.json", new_list),
                     ("ngd-ratchet.json", {"_comment": "old", "flow": {"bbb_b": [0.5]}})):
            open(os.path.join(t, "rtl", n), "w").write(json.dumps(d, indent=2) + "\n")
        g("commit", "-qam", "edit")
        g("checkout", "-q", "base")
        idx = {"_comment": "index: entries live in rtl/<blk>/%s/" % WAIVERS}
        for rel, d in dict(blocks, **{"rtl/cg-waivers.json": idx,
                                       "rtl/ngd-ratchet.json": idx}).items():
            os.makedirs(os.path.dirname(os.path.join(t, rel)), exist_ok=True)
            open(os.path.join(t, rel), "w").write(json.dumps(d, indent=2) + "\n")
        g("add", "-A")
        g("commit", "-qm", "layout")
        g("merge", "-q", "edit")
        both = sorted(x for x in (g("diff", "--name-only", "--diff-filter=U") or "").split())
        try:
            done, left = resolve_merge(t, say=lambda *_: None)
            err = None
        except Exception as e:
            done, left, err = [], [], "%s: %s" % (type(e).__name__, e)
        got = sorted(_key(e) for e in load("cg-waivers.json", "waivers", root=t))
        expect(both == ["rtl/cg-waivers.json", "rtl/ngd-ratchet.json"] and err is None
               and sorted(done) == both and left == []
               and got == sorted(_key(e) for e in new_list["waivers"])
               and load("ngd-ratchet.json", "flow", root=t) == {"bbb_b": [0.5]}
               and not (g("diff", "--name-only", "--diff-filter=U") or "").split(),
               "--resolve with two index files conflicted: %s"
               % (err or repr((both, done, left, got, load("ngd-ratchet.json", "flow", root=t)))))
        shutil.rmtree(t)
    for b in bad:
        sys.stderr.write("ccv_budget selftest: %s\n" % b)
    if not bad:
        print("  budget layout: a budget outside its own block's rtl/<blk>/budget/, an "
              "override or feedback declaration outside its own block's rtl/<blk>/waivers/, "
              "an index entry, a stray file, a key in two files each refused; --split "
              "puts them home; --resolve applies a branch's edit to the old list")
    return 1 if bad else 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--split", action="store_true")
    ap.add_argument("--resolve", action="store_true")
    ap.add_argument("--selftest", action="store_true")
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    if a.resolve:
        done, left = resolve_merge()
        for l in left:
            print("  not placed: " + l)
        if not done:
            print("  no conflicted rtl/<name>.json index")
        if left:
            return 1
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
        print("  budget layout: every budget in its own block's rtl/<blk>/%s/, every "
              "override in its rtl/<blk>/%s/ (2026-12-25)" % (BUDGET, WAIVERS))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
