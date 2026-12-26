#!/usr/bin/env python3
"""Which of the gate's sections a change needs (OI-95; DA, 2026-10-31).

    tools/gate-scope.py <base>       the sections for HEAD and the tree since <base>
    tools/gate-scope.py <b1>,<b2>..  the sections every base's change needs:
                                     their meet (below)
    tools/gate-scope.py --paths p..  the sections for these paths
    tools/gate-scope.py --selftest   the map's negative controls

Prints `ALL` or the section names (tools/verify.sh's jobs), one line, then
one `# <path>: <sections>` line per changed path. verify.sh --changed <base>
runs those sections and the ones they wait on; the generators, the staleness
check, the toolchain, lint and the interface checks run every time
(ALWAYS). The map is a list of path prefixes, the first match wins. A path
it does not name, and anything under schema/ or params/ or the gate's own
tools, runs the whole gate: a gap in the map costs a gate's time, never a
check. Against a base, three of the gate's tools are scoped by what changed
in them instead (the content-aware scopes, Daniel, 2026-12-25). The daily sweep's merge, every release and the nightly run the full
clean gate whatever this says.
"""
import collections
import glob
import json
import os
import re
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ALL = "ALL"
ALWAYS = ["s1a", "s1d", "iface", "vlint"]
# Every section that reads RTL, its benches or its synthesis flow.
RTL = ["s1b", "xprop", "ctech", "cg", "ngd", "clockgate", "ooe_rtl", "rcu_rtl", "miu_rtl", "dcu_rtl", "rau_rtl", "pca_rtl",
       "syu_rtl", "dec_rtl", "dec_formal",
       "rcu_ls", "top", "formal", "phys", "svh", "links"]
# The sections that read RI's RCU RTL and its benches (RI-10; rcu_rtl, RI's
# re:TI-371: test/rcu/run-rtl.sh), and, since RI's assembled ccv_rcu (RI-33)
# makes rcu an RTL top (tools/ccv_links.py rtl_tops()), those that read its
# generated wrapper rtl/top/wrap/ccv_rcu_w.sv or the no-flop rule it moves:
# the SV top, SV-hosted C++ and the links split (which regenerates the top in
# a copy of the tree and holds rcu's ends to the RTL-top rule). And rcu_ls,
# the block in lock-step with the model (RI's test/rcu/run-lockstep.sh, which
# the gate adopted for TI's rcu_blk, RI-36, RI-37), which builds ccv_rcu
# from rtl/rcu/, and its TI control tools/rcu-ls-corrupt.py.
RCU_RTL = ["cg", "ngd", "rcu_rtl", "rcu_ls", "top", "svh", "links"]
# The readers of rtl/rcu/ outside check-cg and check-ngd that RCU_RTL maps,
# each with the sections that read it; any other reader fails the selftest.
RCU_READERS = {
    "rtl/top/wrap/ccv_rcu_w.sv": ["top", "svh", "links"],
    # RCU's RTL in the SV top (CCV_RCU_RTL, RI-44): svh runs it, and links
    # runs check-sv-hosted whole on its split tree.
    "tools/check-sv-hosted.sh": ["svh", "links"],
}
# PI's PCA RTL (PI-20): check-cg and check-ngd (their rtl/** globs and
# test/pca/cg-units.json), PI's benches (pca_rtl) and proofs (pca_formal),
# and, as RCU_RTL, the sections that read the block top once ccv_pca is an
# RTL top (PI-30, TI-827): its wrapper (top, svh, links) and check-sv-hosted's
# CCV_PCA_RTL flow (svh, links). They are mapped before the top lands, so the
# push that lands it, TI's, is scoped to them. Nothing else reads rtl/pca/;
# the selftest fails when anything else does (PCA_READERS, as RCU_READERS).
PCA_RTL = ["cg", "ngd", "pca_rtl", "pca_formal", "top", "svh", "links"]
PCA_READERS = {
    "tools/check-pca-formal.sh": ["pca_formal"],
    "tools/check-pca-rtl.sh": ["pca_rtl"],
    # Its pca_formal and pca_rtl jobs' comments; a verify.sh change runs ALL.
    "tools/verify.sh": ["pca_rtl", "pca_formal"],
    "rtl/top/wrap/ccv_pca_w.sv": ["top", "svh", "links"],
    "tools/check-sv-hosted.sh": ["svh", "links"],
}
# WI's RAU RTL (WI-115), as PCA_RTL: check-cg and check-ngd (their rtl/**
# globs and test/rau/cg-units.json), WI's benches (rau_rtl), and the sections
# that read the block top once ccv_rau lands from sim/rau/rtl-wip/ as an RTL
# top: its wrapper (top, svh, links) and check-sv-hosted's CCV_RAU_RTL flow
# (svh, links), which TI adds with the top. Mapped before the top lands, so
# the landing push is scoped to them. Nothing else reads rtl/rau/; the
# selftest fails when anything else does (RAU_READERS, as PCA_READERS).
RAU_RTL = ["cg", "ngd", "rau_rtl", "top", "svh", "links"]
RAU_READERS = {
    "tools/check-rau-rtl.sh": ["rau_rtl"],
    # Its rau_rtl job's comments; a verify.sh change runs ALL.
    "tools/verify.sh": ["rau_rtl"],
    "rtl/top/wrap/ccv_rau_w.sv": ["top", "svh", "links"],
    "tools/check-sv-hosted.sh": ["svh", "links"],
}
# Readers that name rtl/rcu/ but run in every gate, scoped or not, each with
# the ALWAYS sections that run it: lint-rtl.py's signer table (DA-135; also
# run by check-docs before any section) and check-1d's signer fixtures.
ALWAYS_READERS = {
    "tools/lint-rtl.py": ["s1d"],
    "tools/check-1d.sh": ["s1d"],
    # The CCV-L30 ratchet's frozen list (declare-before-use, the 0.71 switch),
    # which lint-rtl.py alone reads.
    "tools/declare-ratchet-baseline.json": ["s1d"],
    # CCV-L31's frozen list (Daniel, 2026-12-12), which lint-rtl.py alone reads.
    "tools/v95-ratchet-baseline.json": ["s1d"],
}
# TI's generators (IN item 9). Each runs in the gate's generator phase,
# which a scoped gate runs too, with its --check (the staleness check), so a
# generator change that moves an output fails there unless the output is
# regenerated and committed, and then the output's own path is in the change
# and maps itself. What is left to map is what runs or imports a generator
# outside that phase: GEN_READERS, the sections of each script that names
# one in code, and GEN_IMPORTS, the generators that import another (whose
# readers then read it too). The selftest finds every such script and fails
# on one not listed here.
GEN_READERS = {
    "tools/gen-event-schema.py": {"tools/check-1c.sh": ["s1c"]},
    "tools/gen-interfaces.py": {},
    "tools/gen-csr.py": {},
    "tools/gen-ops.py": {},
    "tools/gen-params.py": {"tools/check-1d.sh": ["s1d"], "tools/check-links.sh": ["links"]},
    "tools/gen-payload-spec.py": {},
    # check-links regenerates a split tree; test/ooe/pl-fields.py lays out
    # the OOE bench's payload fields from gen-skel (OOE's units in check-cg
    # and check-ngd build through test/ooe/cg-build.sh, and ooe_rtl).
    "tools/gen-skel.py": {"tools/check-links.sh": ["links"],
                          "test/ooe/pl-fields.py": ["ooe_rtl", "cg", "ngd"]},
    # check-port-dump imports it; check-skel and check-kernel run that.
    "tools/gen-top.py": {"tools/check-links.sh": ["links"],
                         "tools/check-port-dump.py": ["skel", "kernel"]},
    "tools/gen-trust-report.py": {},
    "tools/gen-walkthrough.py": {},
}
GEN_IMPORTS = {   # generator -> the generators that import it
    "tools/gen-params.py": ["tools/gen-skel.py"],
    "tools/gen-skel.py": ["tools/gen-top.py"],
}
# The generator phase itself, which runs every one in every gate.
GEN_PHASE = {"tools/verify.sh", "tools/regen.sh"}
# TI's schema reader (the scope report's map gap, 2026-12-21): the checks
# that import tools/ccv_schema.py, each with its sections, and the
# generators that do (whose own readers then read it). The selftest finds
# every script that names it in code and fails on one not listed here.
SCHEMA_READERS = {
    "tools/check-if.sh": ["iface"],
    "tools/check-ngd.py": ["ngd"],
    "tools/check-top-wiring.py": ["top", "links"],
}
SCHEMA_GENS = ["tools/gen-interfaces.py", "tools/gen-payload-spec.py", "tools/gen-skel.py",
               "tools/gen-trust-report.py"]
# TI's link reader (the scope report's map gap, 2026-12-26), the same way:
# the checks and generators that import tools/ccv_links.py.
LINKS_READERS = {
    "tools/check-links.sh": ["links"],
    "tools/check-top-wiring.py": ["top", "links"],
    "tools/check-ngd.py": ["ngd"],
    "tools/check-cg.py": ["cg", "ngd"],
    "test/dcu/gen-interim-top.py": ["dcu_rtl", "cg", "ngd"],
}
LINKS_GENS = ["tools/gen-interfaces.py", "tools/gen-params.py", "tools/gen-skel.py",
              "tools/gen-top.py"]


def gen_scope(gen, seen=()):
    out = set()
    for js in GEN_READERS[gen].values():
        out |= set(js)
    for imp in GEN_IMPORTS.get(gen, []):
        if imp not in seen:
            out |= set(gen_scope(imp, seen + (gen,)))
    return sorted(out)


def gen_readers(root=ROOT):
    """{generator: set of files that run or import it in code}: a shell line
    (not a comment) naming tools/gen-X.py, or a Python string literal
    "gen-X.py" (spec_from_file_location's path). Docstrings and comments
    that only mention one are not readers."""
    import glob
    gens = sorted(os.path.relpath(f, root) for f in glob.glob(os.path.join(root, "tools", "gen-*.py")))
    out = {g: set() for g in gens}
    files = set()
    for pat in ("tools/*", "test/**/*.sh", "test/**/*.py", "sim/**/*.sh", "sim/**/*.py",
                ".github/workflows/*"):
        files |= {f for f in glob.glob(os.path.join(root, pat), recursive=True) if os.path.isfile(f)}
    for f in sorted(files):
        rel = os.path.relpath(f, root)
        if rel in GEN_PHASE:
            continue
        try:
            text = open(f, errors="replace").read()
        except OSError:
            continue
        py = rel.endswith(".py")
        for g in gens:
            if rel == g:
                continue
            name = os.path.basename(g)
            if py:
                hit = re.search(r"""["']%s["']""" % re.escape(name), text)
            else:
                hit = any(g in l and not l.lstrip().startswith("#") for l in text.splitlines())
            if hit:
                out[g].add(rel)
    return out


# First match wins: the more specific prefix comes first.

def block_dirs(root=ROOT):
    """params/blocks.json's names, the blocks check-cg and check-ngd select."""
    b = json.load(open(os.path.join(root, "params", "blocks.json")))
    return {x["name"] for x in (b["blocks"] if isinstance(b, dict) else b)}


# Block-scoped budgets (Daniel, 2026-12-25): rtl/<blk>/budget/ holds the
# block's <module>.ngd.json, its architect's port budgets, and
# rtl/<blk>/waivers/ every override (the user, the same day: "I actually
# didn't want the waivers to be mixed in with the budgets"): its share of
# every waiver and ratchet file, each entry for a module under rtl/<blk>/
# alone (tools/ccv_budget.py --check, in iface), and its modules' CCV-L23
# feedback declarations. check-cg and check-ngd read the budgets, so a
# change there reruns those two on that block (cg@<blk>, ngd@<blk>) and on
# any block whose RTL names one of its modules; the shared directories'
# (common, clk, macro, and any rtl/ directory that is not a block) rerun
# every block. A waivers file reruns only the sections that read it
# (WAIVER_SECTIONS), for the same blocks.
def budget_dirs(root=ROOT, sub="budget"):
    return ["rtl/%s/%s/" % (d, sub) for d in sorted(os.listdir(os.path.join(root, "rtl")))
            if os.path.isdir(os.path.join(root, "rtl", d))
            and d not in ("generated", "lint", "top")]


# Each override in rtl/<blk>/waivers/ and the sections that read it
# (tools/ccv_budget.py's FILES; the selftest holds the two to each other).
# The lint's (lint-rtl.py, s1d) run in every gate: they need nothing more.
WAIVER_SECTIONS = {
    "cg-waivers.json": ["cg"],
    "cg-ratchet.json": ["cg"],
    "array-cg-ratchet.json": ["cg"],
    "size-ratchet.json": ["cg", "ngd"],   # check-ngd calls check-cg's size_fail
    "ngd-ratchet.json": ["ngd"],
    "ngd-fanout-baseline.json": ["ngd"],
    "macro-waivers.json": ["ngd"],
    "stage-ratchet.json": [],
    "declare-ratchet.json": [],
    "conn-ratchet.json": [],
    "v95-ratchet.json": [],
}
# A <module>.feedback.json: the lint (s1d) reads every one; FEEDBACK_READERS
# are the other code that names one, each run by its block's section here.
FEEDBACK_READERS = {
    "test/ooe/run-rtl.sh": "ooe",
    "test/ooe/check-xloop-lag.py": "ooe",
}
FEEDBACK_SECTIONS = {"ooe": ["ooe_rtl"]}


_SV_WORDS = {}


def _sv_words(root=ROOT):
    """{rtl dir: (modules it defines, words its RTL names)}, comments out."""
    if root not in _SV_WORDS:
        out = {}
        for f in glob.glob(os.path.join(root, "rtl", "*", "**", "*.sv"), recursive=True):
            d = os.path.relpath(f, root).split(os.sep)[1]
            t = open(f, errors="replace").read()
            t = re.sub(r"//[^\n]*", "", re.sub(r"/\*.*?\*/", " ", t, flags=re.S))
            mods, words = out.setdefault(d, (set(), set()))
            mods |= set(re.findall(r"^\s*module\s+(?:automatic\s+)?(\w+)", t, re.M))
            words |= set(re.findall(r"\b\w+\b", t))
        _SV_WORDS[root] = out
    return _SV_WORDS[root]


def budget_scope(d, root=ROOT, secs=("cg", "ngd")):
    blk = d.split("/")[1]
    blocks = block_dirs(root)
    if not secs:
        return []
    if blk not in blocks:
        return list(secs)
    sv = _sv_words(root)
    mine = sv.get(blk, (set(), set()))[0]
    # The generated top instances every block top; no measurement reads it
    # with a block's budgets (block limits are sums of parts).
    users = {blk} | {b for b, (_, w) in sv.items()
                     if b not in (blk, "top", "generated", "lint") and mine & w}
    if users - set(blocks):
        return list(secs)
    return ["%s@%s" % (s, b) for s in secs for b in sorted(users)]


def waiver_map(root=ROOT):
    """MAP's entries for the waivers directories: each override file by
    name, then the directory (its feedback declarations)."""
    out = []
    for d in budget_dirs(root, "waivers"):
        blk = d.split("/")[1]
        out += [(d + f, budget_scope(d, root, secs)) for f, secs in WAIVER_SECTIONS.items()]
        out.append((d, list(FEEDBACK_SECTIONS.get(blk, []))))
    return out

MAP = [
    # The sources of truth everything is generated from, and the gate itself.
    ("schema/", ALL),
    ("params/", ALL),
    ("tools/verify.sh", ALL),
    ("tools/gate-scope.py", ALL),
    ("tools/shim/", ALL),
    ("tools/genout.py", ALL),
    # ccv_slang.py imports it, and every Yosys read goes through ccv_slang.
    ("tools/lint-rtl.py", ALL),
    ("tools/ccv_slang.py", ALL),
    # The CCV-L30 and CCV-L31 frozen lists: lint-rtl.py's checks alone read them.
    ("tools/declare-ratchet-baseline.json", ["s1d"]),
    ("tools/v95-ratchet-baseline.json", ["s1d"]),
    ("tools/check-1d.sh", ["s1d"]),
    ("tools/split-decl-init.py", ["s1d"]),   # check-1d's CCV-L31 selftest
    ("tools/check-ngd.py", ["ngd"]),
    ("tools/check-cg.py", ["cg", "ngd"]),   # check-ngd imports it
    ("tools/ccv_budget.py", ["iface", "cg", "ngd"]),   # both load through it; iface checks the layout
    ("tools/heavy-units.json", ["cg", "ngd"]),     # both read it, through check-cg
    ("tools/rss-run.py", ["cg", "ngd"]),     # check-cg runs every command under it
    ("tools/check-kernel.sh", ["kernel", "svh", "pca_stats"]),
    ("tools/check-sv-hosted.sh", ["svh"]),
    ("tools/check-skel.sh", ["skel", "kernel", "svh", "top", "pca_stats", "links"]),   # check-links runs the S0 suite
    ("tools/skel-expect.py", ["skel", "links"]),   # check-skel evals its counts
    # check-skel and check-kernel run it on ccv-skel's port dumps (RA-34);
    # check-links runs the whole of check-skel.
    ("tools/check-port-dump.py", ["skel", "kernel", "links"]),
    ("tools/build-skel.sh", ["skel", "kernel", "svh", "top", "pca_stats"]),   # check-skel's build, check-kernel's control
    ("tools/check-if.sh", ["iface"]),
    ("tools/check-ooe-unit.sh", ["ooe_unit"]),
    ("tools/check-formal.sh", ["formal"]),
    ("tools/check-pca-stats.sh", ["pca_stats"]),
    ("tools/check-phys.sh", ["phys"]),
    ("tools/check-links.sh", ["links"]),
    ("tools/check-top.sh", ["top"]),
    ("tools/check-xprop.sh", ["xprop"]),
    ("tools/check-ctech.sh", ["ctech"]),
    ("tools/check-clockgate.sh", ["clockgate"]),
    ("tools/check-rau-rtl.sh", ["rau_rtl"]),
    ("tools/check-pca-rtl.sh", ["pca_rtl"]),
    # Its own section only (SW-19's log move, e3d7b4d94, ran ALL; the
    # 2026-12-24 scope report's map gap).
    ("tools/check-pca-formal.sh", ["pca_formal"]),
    ("tools/check-syu-rtl.sh", ["syu_rtl"]),
    # The interim tops whose block sums are ruled (MA 630, DI-272): read by
    # check-cg's and check-ngd's block sums and block read alone.
    ("tools/interim-sums.json", ["cg", "ngd"]),
    ("tools/check-dec-rtl.sh", ["dec_rtl"]),
    ("tools/check-dec-formal.sh", ["dec_formal"]),
    # Map gaps the scope report found (2026-12-12), each on the catch-all:
    ("tools/check-pca-unit.sh", ["pca_unit"]),
    ("tools/check-syu-unit.sh", ["syu_unit"]),
    ("tools/check-fet-unit.sh", ["fet_unit"]),
    ("tools/check-dec-unit.sh", ["dec_unit"]),
    # TI's top wiring check: check-top.sh runs it, and check-links runs
    # check-top on its split tree. gen-top.py only names it in a comment.
    ("tools/check-top-wiring.py", ["top", "links"]),
    # Run where every gate runs them: cache-fetch's selftest in the toolchain
    # prelude, check-detach in s1a (ALWAYS).
    ("tools/cache-fetch.py", []),
    ("tools/check-detach.sh", []),
    # The compiler pin and its oracle runner: every kernel's oracle, the ISA
    # parameters and the walkthrough's fingerprint. Everything, by name.
    ("tools/compiler.lock", ALL),
    ("tools/gen-oracle.sh", ALL),
    # The RCU block lock-step's corrupt-output control (TI's; the lock-step
    # itself is RI's, test/rcu/, in RCU_RTL).
    ("tools/rcu-ls-corrupt.py", ["rcu_ls"]),
    # Not the gate's: the push, sweep and release scripts and the summary.
    ("tools/gate-combine.py", ["iface"]),         # its selftest runs there
    ("tools/gate-resume.py", ["iface"]),          # so does its
    ("tools/gate-export.sh", []),
    ("tools/gate-scratch.sh", []),
    ("tools/gate-push.sh", ["iface"]),       # check-sweep runs its push-lib there
    ("tools/gate-summary.py", []),
    ("tools/gate-times.py", ["iface"]),        # its selftest runs there
    # Every agent's gate records (Daniel, 2026-12-19): data, read by
    # gate-times.py check, which iface (ALWAYS) runs.
    ("docs/gate-times/", []),
    ("tools/bg-run.sh", []),
    ("tools/daily-sweep.sh", ["iface"]),     # and its --integrator (check-sweep)
    ("tools/sweep-merge.sh", ["iface"]),      # its selftest runs there
    ("tools/push-lib.sh", ["iface"]),
    ("tools/check-sweep.sh", ["iface"]),
    ("tools/make-release.sh", []),
    ("tools/setup-session-home.py", []),
    # Map gaps the scope report found (2026-12-16), each on the catch-all:
    # check-top.sh runs TI's no-logic check, and check-links runs check-top
    # on its split tree (as check-top-wiring.py).
    ("tools/check-top-pure.py", ["top", "links"]),
    # The heavy-section scheduler: its selftest runs in iface (ALWAYS), and
    # verify.sh's own use runs in every gate.
    ("tools/gate-apart.py", ["iface"]),
    # The disk preflight: its selftest runs in the toolchain prelude, which
    # every gate runs (Daniel, 2026-12-16).
    ("tools/disk-preflight.py", []),
    # regen.sh runs the generators, whose staleness every gate checks.
    ("tools/regen.sh", []),
    # Map gaps the scope report found (2026-12-18), each on the catch-all:
    # both run in verify.sh's prelude, which every gate runs: the strict
    # shim's fixtures (OI-44) and the ISA-sourced parameters (IS-11, TI's).
    ("tools/check-yosys-strict.sh", []),
    ("tools/check-isa-params.py", []),
    # The docs check (2026-12-25 scope report): verify.sh's prelude runs it
    # before any section, and no section reads it.
    ("tools/check-docs.sh", []),
    # The Stage 1a tool matrix: check-1a.sh (s1a, ALWAYS) checks the recorded
    # matrix against spike/cases/ and its doc, lint-rtl (vlint) and check-1d
    # (s1d) lint them, check-docs (prelude) counts its
    # probes, and the re-measure (run-spike-1a, check-matrix-drift) runs only
    # under --full and in CI's scheduled and dispatched runs.
    ("tools/check-1a.sh", []),
    ("tools/run-spike-1a.py", []),
    ("tools/check-matrix-drift.py", []),
    ("test/golden/stage1a-matrix.json", []),
    ("spike/cases/", []),
    # check-1b.sh's bench (s1b); the rest of spike/ falls to ALL.
    ("spike/tb/", ["s1b"]),
    # CI's own workflow, and the ignore list: no section reads either.
    (".github/", []),
    (".gitignore", []),
    ("tools/ccv_schema.py", sorted({j for js in SCHEMA_READERS.values() for j in js}
                                   | {j for g in SCHEMA_GENS for j in gen_scope(g)})),
    ("tools/ccv_links.py", sorted({j for js in LINKS_READERS.values() for j in js}
                                  | {j for g in LINKS_GENS for j in gen_scope(g)})),
] + [(g, gen_scope(g)) for g in sorted(GEN_READERS)] + [
    ("tools/", ALL),
    # The OOE model is the reference the OOE RTL is compared against.
    ("sim/ooe/", ["skel", "kernel", "ooe_unit", "ooe_rtl", "svh", "pca_stats", "rcu_ls"]),
    # The RCU model (RI-2): built into both hosts (blocks.list), so the
    # kernels and the SV top read it, and its own harness.
    # And the block's lock-step job, which replays the model's port dump
    # into the RTL (rcu_ls).
    ("sim/rcu/", ["skel", "kernel", "rcu_unit", "rcu_ls", "svh", "pca_stats"]),
    # The MIU and DCU models (MA-21, MA-22): built into every skeleton and the
    # SV top from blocks.list, selected by CCV_DCU_IMPL / CCV_MIU_IMPL, so the
    # kernels, the SV top, check-links' split tree and check-top's wiring
    # dump build them.
    ("sim/dcu/", ["skel", "kernel", "dcu_unit", "svh", "links", "top", "pca_stats"]),
    # rcu_ls too since MIU's model became the skeleton's default (MA-75, the
    # makeMiu flip): its loads set what the RCU's ports see.
    ("sim/miu/", ["skel", "kernel", "miu_unit", "svh", "links", "top", "pca_stats", "rcu_ls"]),
    # WI's RAU model (WI-1, task 118), the same way: selected by CCV_RAU_IMPL.
    # rcu_ls too (WA-38, WI-69): run-lockstep.sh runs the RAU model
    # (CCV_RAU_IMPL=model), and OOE's and PCA's are the skeleton's defaults, so
    # each model it runs sets what the RCU's ports see (rcu_ls_models()).
    # WI's RAU RTL in progress (WI-77): test/rau/cg-build.sh builds rau_ctx's
    # bench from sim/rau/rtl-wip/, and run-rtl.sh runs it with its mutant
    # controls, so a change there reaches rau_rtl as well as sim/rau/'s own.
    ("sim/rau/rtl-wip/", ["skel", "kernel", "rau_unit", "svh", "links", "top", "pca_stats", "rcu_ls",
                          "rau_rtl"]),
    ("sim/rau/", ["skel", "kernel", "rau_unit", "svh", "links", "top", "pca_stats", "rcu_ls"]),
    # PI's PCA model (PI-1, TI-749), the same way: selected by CCV_PCA_IMPL.
    # pca_rtl too: test/pca/run-rtl.sh builds pca-test from it (--div-trace).
    ("sim/pca/", ["skel", "kernel", "pca_unit", "svh", "links", "top", "pca_stats", "pca_rtl",
                  "rcu_ls"]),
    # SI's SYU model (SI-4, IN-81): its unit tests, and the skeleton, kernels
    # and SV-hosted run once syu_block.cpp joins blocks.list (TI-872); and
    # syu_rtl, whose bench (test/syu/run-rtl.sh) builds syu-test from here and
    # replays its traces (SI-10). The RTL itself is rtl/syu/ (the rtl/ rule),
    # and the benches and ccv_syu's staged top, test/syu/top/ until TI's swap
    # moves it to rtl/syu/, are test/syu/ (SI-31's nit).
    ("sim/syu/", ["skel", "kernel", "svh", "syu_unit", "syu_rtl"]),
    # FET's model (FA-25, FI-14): its unit tests now, and the skeleton,
    # kernels and SV-hosted run once fet_block.cpp joins blocks.list
    # (TI's makeFet hook, 376a36f14).
    ("sim/fet/", ["skel", "kernel", "svh", "fet_unit"]),
    # DEC's model (FA-25, EI-14; dec-impl.md section 6): its unit tests, and
    # the skeleton, kernels, SV-hosted run, links and top it reaches; its
    # benches under test/dec/ reach only its unit tests. rtl/dec/ joins
    # lint, cg, ngd, stage and formal with FA's RTL partition.
    # dec_rtl too: EI's RTL benches check the RTL against the model (FA-33).
    # rcu_ls too, ahead of DEC's model becoming the skeleton's default (EI-52,
    # the makeMiu-style flip; sim/miu/ the same at MA-75): rcu_ls_models()
    # then lists dec, and the WA-38 check below needs this edge.
    ("sim/dec/", ["skel", "kernel", "svh", "links", "top", "dec_unit", "dec_rtl", "rcu_ls"]),
    # LANE's and SFU's models (lane-impl.md sections 4 and 7; IN-90, RA 272):
    # the skeleton, kernels and SV-hosted run once makeLane/makeSfu take them
    # (TI-870); lane_unit joins with LI's first test commit.
    ("sim/lane/", ["skel", "kernel", "svh"]),
    ("sim/sfu/", ["skel", "kernel", "svh"]),
    # The skeleton writes rcu_ls's port dumps (sim/skel/portdump.cpp).
    # The skeleton and every model run PCA's L7 statistics runs (pca_stats,
    # PI re:IN-21): the kernels, the RAU, DCU and MIU models, a kill sweep.
    # DEC's decoder test links sim/skel/oracle.cpp and reads stub.h (EI-17),
    # so dec_unit runs too.
    ("sim/skel/", ["skel", "kernel", "rcu_ls", "svh", "top", "pca_stats", "dec_unit"]),
    ("sim/", ALL),
    ("rtl/declare-ratchet.json", ["iface"]),
    ("rtl/v95-ratchet.json", ["iface"]),
    # The budget files' old homes, rtl/<name>.json, stay as empty indexes:
    # tools/ccv_budget.py --check (iface) fails one that holds an entry, and
    # nothing reads them (Daniel, 2026-12-25). WAIVER_READERS in the
    # selftest holds each name to its readers.
    ("rtl/cg-waivers.json", ["iface"]),
    ("rtl/cg-ratchet.json", ["iface"]),
    ("rtl/array-cg-ratchet.json", ["iface"]),
    ("rtl/size-ratchet.json", ["iface"]),
    ("rtl/ngd-ratchet.json", ["iface"]),
    ("rtl/ngd-fanout-baseline.json", ["iface"]),
    ("rtl/macro-waivers.json", ["iface"]),
    ("rtl/stage-ratchet.json", ["iface"]),
    ("rtl/conn-ratchet.json", ["iface"]),
    # The lint's fixtures: the lint alone reads them (check-1d, s1d). Every
    # other walk of rtl/ skips rtl/lint/ (check-cg's DESIGN_SKIP, the lint's
    # module_index) or cannot see a fixture; LINT_FIXTURE_GUARDS in the
    # selftest holds the ones that could: no budget or test-port file, no
    # module named as a design module check-cg would find first, no
    # ccv_<block> top that ccv_links would count (Daniel, 2026-12-25).
    ("rtl/lint/", ["s1d"]),
] + [(d, budget_scope(d)) for d in budget_dirs()] + waiver_map() + [
    # RI's RCU RTL (RI-10, RA-37): check-cg and check-ngd (their rtl/**
    # globs and test/rcu/cg-units.json), RI's benches, and the sections that
    # read the generated wrapper that instantiates ccv_rcu (RI-33,
    # RCU_READERS); lint and vlint always run. The selftest fails when
    # anything else reads it.
    ("rtl/rcu/", RCU_RTL),
    # The hard macros' views: every RTL section, and check-skel's lockstep
    # of the SRAM model against them (test/vl/vl_sram_tb.cpp).
    ("rtl/macro/", RTL + ["skel"]),
    # The SECDED encoder and decoder: every RTL section, and check-skel's
    # lockstep of sim/skel/secded.h against them (test/vl/vl_secded_tb.cpp).
    ("rtl/common/ccv_common_secded_", RTL + ["skel"]),
    ("rtl/include/ccv_secded.svh", RTL + ["skel"]),
    # The way predictor's fold (MA-30, AR 405): every RTL section, and
    # check-skel's lockstep of sim/skel/wayfold.h against it.
    ("rtl/common/ccv_common_wayfold", RTL + ["skel"]),
    # The common credit ends (TI-537): every RTL section (their proofs are
    # formal's, their units cg's and ngd's), and check-skel's lockstep of
    # channel.h's Sender and Receiver against them (test/vl/vl_cr_tb.cpp).
    ("rtl/common/ccv_common_cr_", RTL + ["skel"]),
    # The scan flops every macro wrapper holds (Daniel, 2026-11-28): every
    # RTL section, and check-skel's lockstep of the macros (vl_sram_tb.cpp).
    ("rtl/common/ccv_common_array_scan", RTL + ["skel"]),
    # PI's PCA RTL (Phase 2; PI-20): PCA_RTL, the sections that read it.
    ("rtl/pca/", PCA_RTL),
    # WI's RAU RTL (WI-115): RAU_RTL, the sections that read it.
    ("rtl/rau/", RAU_RTL),
    ("rtl/", RTL),
    ("test/kernels/", ["kernel", "rcu_ls", "svh", "pca_stats"]),
    # Kernels only the RAU model admits (TI-769): check-kernel alone reads
    # them, through gen-oracle.sh.
    ("test/kernels-rau/", ["kernel"]),
    ("test/ooe/", ["ooe_rtl", "cg", "ngd"]),
    ("test/rcu/", RCU_RTL),
    # MI's and DI's RTL benches (MI-16; DI-24 (4)) and the units check-cg and
    # check-ngd measure from the same directories.
    ("test/miu/", ["miu_rtl", "cg", "ngd"]),
    # DCU's RTL in the SV top (DI-276, DI-277; MA 630, MA 635): the
    # interim ccv_dcu driving the top beside the model as its shadow, in
    # check-sv-hosted's CCV_DCU_RTL flow (svh), which links also runs whole.
    # rtl/dcu/ (RTL) and sim/dcu/ reach both already.
    ("test/dcu/ccv_dcu_svh.sv", ["svh", "links", "dcu_rtl"]),
    ("test/dcu/svh.py", ["svh", "links", "dcu_rtl"]),
    ("test/dcu/", ["dcu_rtl", "cg", "ngd"]),
    # WI's RAU RTL benches (WI-45, rau_rtl) and units, and the model's
    # harness if it keeps fixtures there.
    # EI's DEC units (FA-33), which check-cg and check-ngd measure; the rest
    # of test/dec/ is EI's model benches, RTL benches (dec_rtl) and proofs
    # (dec_formal), none of which reaches check-cg or check-ngd.
    ("test/dec/cg-units.json", ["cg", "ngd", "dec_rtl"]),
    ("test/dec/", ["dec_unit", "dec_rtl", "dec_formal"]),
    ("test/rau/", ["rau_rtl", "rau_unit", "cg", "ngd"]),
    # SI's SYU RTL bench (SI-10, syu_rtl), its units, which check-cg and
    # check-ngd measure, and the model's harness if it keeps fixtures there.
    ("test/syu/", ["syu_rtl", "syu_unit", "cg", "ngd"]),
    # PI's PCA proofs and plan, and its units once its RTL comes.
    ("test/pca/", ["pca_unit", "pca_formal", "pca_stats", "pca_rtl", "cg", "ngd"]),
    ("test/cg/", ["cg"]),
    # The common modules' units and benches (check-cg, check-ngd), and
    # ccv_common_csa's arithmetic bench (test/ooe/run-rtl.sh).
    ("test/common/", ["cg", "ngd", "ooe_rtl"]),
    # The hard macros' fixture (AR's register rev 344): both selftests'.
    ("test/macro/", ["cg", "ngd"]),
    # The SRAM model's lockstep against rtl/macro/ (check-skel).
    ("test/vl/vl_sram_", ["skel"]),
    ("test/vl/vl_secded_", ["skel"]),
    ("test/vl/vl_wayfold_", ["skel"]),
    ("test/vl/vl_cr_", ["skel"]),
    ("test/ngd/", ["ngd"]),
    ("test/neg/", ["iface"]),
    ("test/formal/", ["formal"]),
    ("test/phys/", ["phys", "cg"]),
    ("test/top/", ["top", "svh"]),
    ("test/", ALL),
    # Prose and the register's own files: no section reads them. The
    # generated docs are the staleness check's, which always runs.
    ("docs/", []),
    (".claude/", []),
    ("CLAUDE.md", []),
    ("README.md", []),
]


def jobs():
    """verify.sh's sections, from its ORDER, so the map cannot name one
    that does not exist."""
    s = open(os.path.join(ROOT, "tools", "verify.sh")).read()
    m = re.search(r'^ORDER="([^"]*)"', s, re.M)
    return m.group(1).split()


def schema_readers(root=ROOT, mod="ccv_schema"):
    """Files under tools/, test/, sim/ that name `mod` (ccv_schema, or
    ccv_links) on a line that is not a comment (an import, or a shell line
    that runs it)."""
    import glob
    out = set()
    for pat in ("tools/*", "test/**/*.sh", "test/**/*.py", "sim/**/*.sh", "sim/**/*.py"):
        for f in glob.glob(os.path.join(root, pat), recursive=True):
            rel = os.path.relpath(f, root)
            if (not os.path.isfile(f) or rel in ("tools/%s.py" % mod, "tools/gate-scope.py")
                    or rel.endswith((".json", ".md", ".txt"))):
                continue
            try:
                text = open(f, errors="replace").read()
            except OSError:
                continue
            if any(re.search(r"\b%s\b" % mod, l) and not l.lstrip().startswith("#")
                   for l in text.splitlines()):
                out.add(rel)
    return sorted(out)


# A block-qualified section (Daniel, 2026-12-25): "cg@rau" is check-cg on
# the block rau alone (verify.sh exports CCV_CG_BLOCKS), for a path that
# reaches one block's measurement only, its own budget directory. An
# unqualified section in a scope covers all of its qualified ones.
QUALIFIABLE = ("cg", "ngd")


def split_tok(t):
    sec, _, blk = t.partition("@")
    return sec, (blk or None)


def ordered(toks):
    """A scope's tokens in jobs() order, each section's qualified tokens
    folded into the unqualified one when the scope holds it."""
    whole, q = set(), collections.defaultdict(set)
    for t in toks:
        sec, blk = split_tok(t)
        if blk is None:
            whole.add(sec)
        else:
            q[sec].add(blk)
    out = []
    for j in jobs():
        if j in whole:
            out.append(j)
        elif j in q:
            out += ["%s@%s" % (j, b) for b in sorted(q[j])]
    return out


def scope_of(path):
    for pre, js in MAP:
        if path == pre or path.startswith(pre):
            return js
    return ALL


def scope(paths, base=None, base_text=None):
    """(ALL or a sorted list of sections, per-path detail). With a base, the
    gate's own tools are scoped by what changed in them (the content-aware
    scopes below), and a change to this file by the base's map as well.
    base_text stands for the base's gate-scope.py (the selftest's)."""
    mb = merge_base(base) if base else None
    if base and GATE_SCOPE in paths and not os.environ.get(NESTED):
        text = base_text if base_text is not None else (git_text(mb, GATE_SCOPE) if mb else None)
        prev = base_scope(text, paths, base) if text else ALL
        s, detail = _scope(paths, mb)
        # The base's map's answer is charged to this file, the change that
        # asks for it (gate-times reads each path's line).
        detail = [(p, union(js, prev) if p == GATE_SCOPE else js) for p, js in detail]
        return union(s, prev), detail
    return _scope(paths, mb)


def _scope(paths, mb):
    out, detail = set(ALWAYS), []
    whole = False
    for p in paths:
        r = refine(p, mb)
        js = scope_of(p) if r is None else r
        detail.append((p, js))
        if js == ALL:
            whole = True
        else:
            out |= set(js)
    if whole:
        return ALL, detail
    return ordered(out), detail


def meet(scopes):
    """The sections each of several bases' scopes needs (Daniel, 2026-12-12).

    A push is gated against its own last push and against the newest release
    source it carries: both passed a gate, its scoped one and the
    integrator's full clean one. A section whose inputs, by the map, match
    either base's is proven by that base's gate; it runs only if every
    base's change reaches it. So the meet is the intersection of the
    sections, ALL acting as the whole set; never of the paths, since a
    section that reads one path changed since the first base and another
    changed since the second sees a combination neither gate ran."""
    sets = [s for s in scopes if s != ALL]
    if not sets:
        return ALL

    def blocks(scope):
        # {section: None (every block) or the set of its blocks}
        d = {}
        for t in ordered(scope):
            sec, blk = split_tok(t)
            d[sec] = None if blk is None else (d.get(sec) or set()) | {blk}
        return d
    out = blocks(sets[0])
    for s in sets[1:]:
        b = blocks(s)
        nxt = {}
        for sec in set(out) & set(b):
            x, y = out[sec], b[sec]
            z = y if x is None else x if y is None else x & y
            if z is None or z:
                nxt[sec] = z
        out = nxt
    toks = set(ALWAYS)
    for sec, z in out.items():
        toks |= {sec} if z is None else {"%s@%s" % (sec, b) for b in z}
    return ordered(toks)


def changed(base):
    git = ["git", "-C", ROOT]
    r = subprocess.run(git + ["diff", "--name-only", "--no-renames", base + "...HEAD"],
                       capture_output=True, text=True)
    if r.returncode:
        sys.exit("gate-scope: cannot diff against %s: %s" % (base, r.stderr.strip()))
    paths = set(r.stdout.split())
    # The tree too: verify.sh checks what is on disk, not only what is committed.
    st = subprocess.run(git + ["status", "--porcelain", "--no-renames", "-uall"],
                        capture_output=True, text=True).stdout
    paths |= {l[3:] for l in st.splitlines() if len(l) > 3}
    return sorted(paths)


# == Content-aware scopes (Daniel, 2026-12-25: "tighten the scope wherever
# possible") ==============================================================
# Three of the gate's own tools are mapped to ALL by path, since a path alone
# cannot say what changed in them. Against a base, the change itself can:
# REFINE reads the file at the merge base and on disk and names the sections
# the difference reaches. With no base (--paths) the map's ALL stands, and
# anything a refiner cannot read for certain (a file new or gone, a parse
# failure, a change outside the parts it understands) is ALL too.
#
# tools/verify.sh: the prelude and the dispatch (everything outside the
# job_<name>() bodies) runs in every gate, scoped or not, so a change there
# is ALL; a change inside job_<name>()'s body reaches that section alone.
# Full-line comments are not compared. What else reads verify.sh's text does
# so in the prelude or an ALWAYS section (VERIFY_TEXT_READERS; the selftest
# fails on a file that reads it and is not listed).
#
# tools/lint-rtl.py: run as a script by check-1d (s1d) and OOE's run-rtl.sh
# (ooe_rtl), read as text by the prelude only (check-docs, the walkthrough's
# input stamp, check-yosys-strict's link), and imported by check-cg,
# check-ngd (through check-cg) and ccv_slang for a handful of functions
# (LINT_API). A change runs the script readers' sections; it runs the
# importers' sections only when it touches a top-level definition one of
# their names reaches (the closure over lint-rtl's own top-level names), and
# ALL when it changes a top-level statement that is not a definition. The
# selftest fails on an unlisted runner or importer, and on any `lint.<name>`
# use outside LINT_API's files.
#
# tools/gate-scope.py: its selftest runs in iface. A change to the map could
# narrow its own gate, so its scope is also the merge base's gate-scope.py's
# answer for the same paths (base_scope), unioned: a change is never gated
# by less than the map before it allowed.
VERIFY_TEXT_READERS = {
    # file: where it runs ("prelude", or the ALWAYS sections)
    "tools/gate-scope.py": ["iface"],          # jobs(), and this refiner
    "tools/disk-preflight.py": "prelude",      # its --selftest reads it
    "tools/gen-walkthrough.py": "prelude",     # section titles: --check-inputs
    "tools/check-yosys-strict.sh": "prelude",  # names it in its own claim
}
LINT_RUNNERS = {"tools/check-1d.sh": ["s1d"], "test/ooe/run-rtl.sh": ["ooe_rtl"]}
LINT_TEXT = {"tools/check-docs.sh": "prelude", "tools/gen-walkthrough.py": "prelude",
             "tools/check-yosys-strict.sh": "prelude", "tools/setup-toolchain.sh": "prelude",
             "tools/gate-scope.py": ["iface"]}
LINT_API = {"tools/check-cg.py": r"\blint\.(\w+)", "tools/check-ngd.py": r"\bcg\.lint\.(\w+)",
            "tools/ccv_slang.py": r"\blint\.(\w+)"}
GATE_SCOPE = "tools/gate-scope.py"
NESTED = "CCV_GATE_SCOPE_BASE"     # set while the base's map answers


def git_text(rev, path):
    r = subprocess.run(["git", "-C", ROOT, "show", "%s:%s" % (rev, path)],
                       capture_output=True, text=True)
    return r.stdout if r.returncode == 0 else None


def disk_text(path):
    try:
        with open(os.path.join(ROOT, path)) as f:
            return f.read()
    except OSError:
        return None


def merge_base(base):
    r = subprocess.run(["git", "-C", ROOT, "merge-base", base, "HEAD"],
                       capture_output=True, text=True)
    return r.stdout.strip() if r.returncode == 0 else None


def sh_split(text):
    """({job: body}, rest): verify.sh's job_<name>() bodies, and every other
    line, each without full-line comments (heredoc text kept as is)."""
    jobs_, rest, cur, end = {}, [], None, None
    for line in text.splitlines():
        if end is not None:                       # inside a heredoc
            (jobs_[cur] if cur else rest).append(line)
            if line.lstrip("\t") == end:
                end = None
            continue
        m = re.search(r"<<-?\s*['\"]?(\w+)['\"]?", line)
        if m and not line.lstrip().startswith("#"):
            end = m.group(1)
        if cur is None:
            m = re.match(r"^job_(\w+)\(\) \{\s*$", line)
            if m:
                if m.group(1) in jobs_:
                    return None
                cur = m.group(1)
                jobs_[cur] = []
                rest.append("job_%s" % cur)
                continue
            if not line.lstrip().startswith("#"):
                rest.append(line)
        else:
            if re.match(r"^\}\s*$", line):
                cur = None
                continue
            if not line.lstrip().startswith("#"):
                jobs_[cur].append(line)
    if cur is not None or end is not None:
        return None
    return jobs_, rest


def verify_scope(old, new):
    """The sections a change of verify.sh from old to new text reaches."""
    a, b = sh_split(old), sh_split(new)
    if a is None or b is None or a[1] != b[1]:
        return ALL
    order = jobs()
    hit = {j for j in set(a[0]) | set(b[0]) if a[0].get(j) != b[0].get(j)}
    if any(j not in order for j in hit):
        return ALL
    return [j for j in order if j in hit]


_PARTS = {}


def py_parts(text):
    """({top-level name: [dumps]}, {name: names it references}, [other
    statements' dumps]) of a Python module, docstrings dropped; None if it
    does not parse. Each statement is read once a run, keyed by its source."""
    import ast
    try:
        tree = ast.parse(text)
    except SyntaxError:
        return None
    lines = text.splitlines(True)
    defs, refs, other = {}, {}, []
    for st in tree.body:
        src = "".join(lines[st.lineno - 1:st.end_lineno])
        if src not in _PARTS:
            for x in ast.walk(st):
                body = getattr(x, "body", None)
                if (isinstance(x, (ast.FunctionDef, ast.AsyncFunctionDef, ast.ClassDef))
                        and body and isinstance(body[0], ast.Expr)
                        and isinstance(body[0].value, ast.Constant)
                        and isinstance(body[0].value.value, str)):
                    x.body = body[1:] or [ast.Pass()]
            names = []
            if isinstance(st, (ast.FunctionDef, ast.AsyncFunctionDef, ast.ClassDef)):
                names = [st.name]
            elif isinstance(st, ast.Assign) and all(isinstance(t, ast.Name) for t in st.targets):
                names = [t.id for t in st.targets]
            elif isinstance(st, ast.AnnAssign) and isinstance(st.target, ast.Name):
                names = [st.target.id]
            doc = (isinstance(st, ast.Expr) and isinstance(st.value, ast.Constant)
                   and isinstance(st.value.value, str) and st is tree.body[0])
            used = {x.id for x in ast.walk(st) if isinstance(x, ast.Name)} if names else set()
            _PARTS[src] = (names, None if doc else ast.dump(st), used)
        names, d, used = _PARTS[src]
        if not names:
            if d is not None:
                other.append(d)
            continue
        for n in names:
            defs.setdefault(n, []).append(d)
            refs.setdefault(n, set()).update(used)
    return defs, refs, other


def lint_api(root=ROOT):
    """{reader: the lint-rtl names it uses}, from LINT_API's patterns."""
    out = {}
    for f, pat in LINT_API.items():
        t = "\n".join(l for l in (open(os.path.join(root, f)).read().splitlines())
                      if not l.lstrip().startswith("#"))
        out[f] = set(re.findall(pat, t))
    return out


def lint_scope(old, new, api=None):
    """The sections a change of lint-rtl.py from old to new text reaches."""
    a, b = py_parts(old), py_parts(new)
    if a is None or b is None or a[2] != b[2]:
        return ALL
    hit = {n for n in set(a[0]) | set(b[0]) if a[0].get(n) != b[0].get(n)}
    out = set()
    for js in LINT_RUNNERS.values():
        out |= set(js)
    api = lint_api() if api is None else api
    for f, names in api.items():
        seen, todo = set(), [n for n in names]
        while todo:                    # the closure, over old and new alike
            n = todo.pop()
            if n in seen:
                continue
            seen.add(n)
            for p in (a, b):
                todo += [m for m in p[1].get(n, ()) if m in p[0] and m not in seen]
        if seen & hit or names - (set(a[0]) | set(b[0])):
            s = scope_of(f)
            if s == ALL:
                return ALL
            out |= set(s)
    return ordered(out)


def refine(path, mb):
    """The sections path's change since the merge base mb reaches, or None
    for the map's own answer."""
    if path not in ("tools/verify.sh", "tools/lint-rtl.py", GATE_SCOPE) or not mb:
        return None
    if path == GATE_SCOPE:
        return ["iface"]
    old, new = git_text(mb, path), disk_text(path)
    if old is None or new is None:
        return ALL
    return verify_scope(old, new) if path == "tools/verify.sh" else lint_scope(old, new)


def base_scope(text, paths, base):
    """The scope another gate-scope.py, given as its text, answers for paths:
    the merge base's, run against today's tree."""
    ns = {"__file__": os.path.join(ROOT, GATE_SCOPE), "__name__": "gate_scope_base"}
    old = os.environ.get(NESTED)
    os.environ[NESTED] = "1"
    try:
        exec(compile(text, GATE_SCOPE + "@base", "exec"), ns)
        try:
            return ns["scope"](paths, base)[0]
        except TypeError:
            return ns["scope"](paths)[0]
    except Exception:
        return ALL
    finally:
        if old is None:
            os.environ.pop(NESTED, None)
        else:
            os.environ[NESTED] = old


def union(a, b):
    if a == ALL or b == ALL:
        return ALL
    return ordered(set(a) | set(b))


def code_lines(text):
    return [l for l in text.splitlines() if not re.match(r"\s*(#|//)", l)]


def tracked(root=ROOT):
    r = subprocess.run(["git", "-C", root, "ls-files", "tools", "test", "sim", ".github", ".claude"],
                       capture_output=True, text=True)
    return [f for f in r.stdout.split() if not f.endswith((".md", ".json", ".txt"))]


def reader_problems(root=ROOT, files=None):
    """What the content-aware scopes' reader tables miss: a file that runs,
    imports or reads lint-rtl.py, or reads verify.sh's text, and is not
    listed; a listed prelude reader the prelude does not run; a runner its
    section does not run; an API reader whose pattern finds nothing."""
    bad = []
    if files is None:
        files = {}
        for f in tracked(root):
            try:
                with open(os.path.join(root, f), errors="replace") as fh:
                    files[f] = fh.read()
            except OSError:
                pass
    known = set(LINT_RUNNERS) | set(LINT_TEXT) | set(LINT_API) | {"tools/lint-rtl.py"}
    with open(os.path.join(root, "tools", "lint-rtl.py")) as fh:
        names = set(py_parts(fh.read())[0])
    for f, t in sorted(files.items()):
        code = "\n".join(code_lines(t))
        if "lint-rtl" in code and f not in known:
            bad.append("%s runs or reads tools/lint-rtl.py and is in no LINT_* table" % f)
        if f.endswith(".py") and f not in LINT_API and f not in ("tools/lint-rtl.py", GATE_SCOPE):
            used = set(re.findall(r"\blint\.(\w+)", code)) & names
            if used:
                bad.append("%s uses lint-rtl's %s and is not in LINT_API" % (f, ", ".join(sorted(used))))
        reads = (re.search(r"[\"']verify\.sh[\"']", code) if f.endswith(".py") else
                 re.search(r"\b(grep|sed|awk|cat|head|tail|diff)\b[^|;\n]*tools/verify\.sh|<\s*tools/verify\.sh", code))
        if reads and f not in VERIFY_TEXT_READERS:
            bad.append("%s reads tools/verify.sh's text and is not in VERIFY_TEXT_READERS" % f)
    v = sh_split(open(os.path.join(root, "tools", "verify.sh")).read())
    rest = "\n".join(v[1])
    for table in (LINT_TEXT, VERIFY_TEXT_READERS):
        for f, where in table.items():
            if where == "prelude" and os.path.basename(f) not in rest:
                bad.append("%s is said to run in verify.sh's prelude, which does not name it" % f)
            elif where != "prelude" and not set(where) <= set(ALWAYS):
                bad.append("%s is said to run in %s, not all ALWAYS" % (f, where))
    for f, js in LINT_RUNNERS.items():
        for j in js:
            if os.path.basename(f) not in "\n".join(v[0].get(j, [])):
                bad.append("%s is said to run in %s, whose job does not name it" % (f, j))
    for f, n in lint_api(root).items():
        if not n:
            bad.append("%s: LINT_API's pattern finds no lint-rtl name" % f)
    return bad


# WAIVER_READERS: each global waiver, ratchet and baseline file the map
# scopes narrowly, and the only tools whose code may name it. A tool that
# reads one and is not listed would run in a section the map does not gate.
WAIVER_READERS = {
    "rtl/cg-waivers.json": {"tools/check-cg.py", "tools/ccv_budget.py"},
    "rtl/cg-ratchet.json": {"tools/check-cg.py", "tools/ccv_budget.py"},
    "rtl/array-cg-ratchet.json": {"tools/check-cg.py", "tools/ccv_budget.py"},
    "rtl/size-ratchet.json": {"tools/check-cg.py", "tools/ccv_budget.py"},
    "rtl/ngd-ratchet.json": {"tools/check-ngd.py", "tools/ccv_budget.py"},
    "rtl/ngd-fanout-baseline.json": {"tools/check-ngd.py", "tools/ccv_budget.py"},
    "rtl/macro-waivers.json": {"tools/check-ngd.py", "tools/ccv_budget.py"},
    "rtl/stage-ratchet.json": {"tools/lint-rtl.py", "tools/check-1d.sh", "tools/ccv_budget.py"},
    "rtl/conn-ratchet.json": {"tools/lint-rtl.py", "tools/check-1d.sh", "tools/ccv_budget.py"},
    "rtl/declare-ratchet.json": {"tools/lint-rtl.py", "tools/check-1d.sh", "tools/ccv_budget.py",
                                 "tools/split-decl-init.py"},
    "rtl/v95-ratchet.json": {"tools/lint-rtl.py", "tools/check-1d.sh", "tools/ccv_budget.py",
                             "tools/split-decl-init.py"},
}


def waiver_reader_problems(files):
    """WAIVER_READERS: files {path: text} of the code that could read one
    (git's tools/, test/, sim/, .github/, .claude/ as tracked() lists them).
    Each file named in code outside its listed readers is a problem."""
    bad = []
    for f, readers in WAIVER_READERS.items():
        base = os.path.basename(f)
        for p, t in sorted(files.items()):
            # A patch is data another tool applies, not a reader.
            if p in readers or p == GATE_SCOPE or p.endswith((".patch", ".diff")):
                continue
            if base in "\n".join(code_lines(t)):
                bad.append("%s names %s, which the map scopes to its readers %s alone"
                           % (p, f, ", ".join(sorted(readers))))
    return bad


FEEDBACK_KNOWN = {"tools/lint-rtl.py", "tools/check-1d.sh", "tools/ccv_budget.py", GATE_SCOPE}


def feedback_reader_problems(files):
    """FEEDBACK_READERS: every code file but the lint's own that names a
    <module>.feedback.json is listed, and its block's sections run it."""
    bad = []
    for p, t in sorted(files.items()):
        if p in FEEDBACK_KNOWN or p.endswith((".patch", ".diff")):
            continue
        if ".feedback.json" in "\n".join(code_lines(t)) and p not in FEEDBACK_READERS:
            bad.append("%s names a .feedback.json: list it in FEEDBACK_READERS, with the "
                       "sections that run it in FEEDBACK_SECTIONS" % p)
    for p, blk in sorted(FEEDBACK_READERS.items()):
        secs = FEEDBACK_SECTIONS.get(blk, [])
        if not secs or not set(secs) <= set(scope_of(p)):
            bad.append("%s reads a feedback declaration, but FEEDBACK_SECTIONS[%r] = %s is "
                       "not a section its own path runs (%s)" % (p, blk, secs, scope_of(p)))
    return bad


def tracked_text(root=ROOT):
    files = {}
    for f in tracked(root):
        try:
            with open(os.path.join(root, f), errors="replace") as fh:
                files[f] = fh.read()
        except OSError:
            pass
    return files


def fixture_problems(fx, design, ends):
    """LINT_FIXTURE_GUARDS: why rtl/lint/ could reach a section other than
    s1d. fx and design are {path: text} of rtl/lint/ and of the rest of rtl/
    (.sv files), ends the schema's block types."""
    bad = []
    for p in fx:
        if p.endswith((".ngd.json", ".tp.txt")):
            bad.append("%s: check-cg and check-ngd read every rtl/** %s" % (p, p[p.index("."):]))
    first = {}
    for p in sorted(list(fx) + list(design)):
        if not p.endswith(".sv"):
            continue
        t = (fx.get(p) if p in fx else design[p]) or ""
        for n in re.findall(r"^\s*module\s+(\w+)", t, re.M):
            if n not in first:
                first[n] = p
            elif first[n].startswith("rtl/lint/") and not p.startswith("rtl/lint/"):
                bad.append("%s: module %s is %s's too, and check-cg's where() finds the fixture first"
                           % (first[n], n, p))
    for p, t in fx.items():
        for x in re.findall(r"^\s*module\s+ccv_(\w+)", t or "", re.M):
            if x in ends:
                bad.append("%s: module ccv_%s would be an RTL top to ccv_links" % (p, x))
    return bad


def fixture_tree(root=ROOT):
    fx, design = {}, {}
    for d, _, fs in os.walk(os.path.join(root, "rtl")):
        for f in fs:
            p = os.path.relpath(os.path.join(d, f), root).replace(os.sep, "/")
            if p.startswith("rtl/lint/"):
                fx[p] = open(os.path.join(d, f), errors="replace").read() if f.endswith(".sv") else ""
            elif f.endswith(".sv") and not p.startswith(("rtl/top/", "rtl/generated/")):
                design[p] = open(os.path.join(d, f), errors="replace").read()
    with open(os.path.join(root, "schema", "interfaces.json")) as fh:
        import json
        ch = json.load(fh)["channels"]
    ends = {c[k] for c in ch for k in ("src", "dst") if isinstance(c.get(k), str)}
    return fx, design, ends


def rcu_rtl_readers(root=ROOT, blk="rcu"):
    """What reads rtl/<blk>/ (rcu, or pca since PI-20) beyond check-cg and
    check-ngd: an RTL file elsewhere under rtl/ that instantiates one of its
    modules, or a tool, test script or CI file that names the directory."""
    import glob
    mods = set()
    for f in glob.glob(os.path.join(root, "rtl", blk, "**", "*.sv"), recursive=True):
        mods |= set(re.findall(r"^\s*module\s+(\w+)", open(f).read(), re.M))
    out = []
    if mods:
        inst = re.compile(r"^\s*(%s)\b\s*(#\s*\(|\w+\s*\()" % "|".join(sorted(mods)), re.M)
        for f in glob.glob(os.path.join(root, "rtl", "**", "*.sv"), recursive=True):
            rel = os.path.relpath(f, root)
            if not rel.startswith("rtl/%s/" % blk) and inst.search(open(f).read()):
                out.append(rel)
    allowed = {"tools/gate-scope.py", "tools/check-cg.py", "tools/check-ngd.py"}
    for pat in ("tools/*", "test/**/*.sh", "test/**/*.py", ".github/workflows/*"):
        for f in glob.glob(os.path.join(root, pat), recursive=True):
            rel = os.path.relpath(f, root)
            if rel.startswith("test/%s/" % blk) or rel in allowed or not os.path.isfile(f):
                continue
            try:
                if "rtl/" + blk in open(f, errors="replace").read():
                    out.append(rel)
            except OSError:
                pass
    return out


def _factory_defaults(srcs):
    """{function name: True when its fallback return builds the model} for
    every factory in `srcs` that reads a CCV_<X>_IMPL itself."""
    out = {}
    for src in srcs:
        for m in re.finditer(r'(\w+)\(int inst, Kernel &k\) \{\n((?:(?!\n}\n).)*?)'
                             r'getenv\("CCV_([A-Z]+)_IMPL"\)(.*?)\n}\n', src, re.S):
            rets = re.findall(r"return ([^;]*);", m.group(4))
            out[m.group(1)] = (m.group(3).lower(), bool(rets) and "Model" in rets[-1])
    return out


def rcu_ls_read(kernel, ooe, lockstep):
    """(models, unread) for rcu_ls (WA-38): the block models its skeleton
    runs, every model the skeleton selects by default and every one
    test/rcu/run-lockstep.sh selects by name (CCV_<X>_IMPL=model); and each
    `case Blk::X` whose default this reader cannot tell (EI-52: a flip
    through a new or changed template would otherwise drop out unseen)."""
    facts = _factory_defaults([kernel, ooe])
    out = {b for b, model in facts.values() if model}
    # makeImpl's default is its last return: the stub while it reads StubT.
    t = re.search(r"static std::unique_ptr<Block> makeImpl\(.*?\n}\n", kernel, re.S)
    impl_stub = bool(t) and re.findall(r"return ([^;]*);", t.group(0))[-1:] == [
        "std::make_unique<StubT>(inst, k)"]
    unread = []
    for b, expr in re.findall(r"case Blk::(\w+):\s*return ([^;]*);", kernel):
        if expr.startswith("std::make_unique<"):
            continue
        if expr.startswith("makeImpl<") and impl_stub:
            continue
        f = re.match(r"(\w+)\(inst, k\)$", expr)
        if f and f.group(1) in facts:
            continue
        unread.append("%s: %s" % (b, expr))
    out |= {x.lower() for x in re.findall(r"CCV_([A-Z]+)_IMPL=model", lockstep)}
    return out, unread


def rcu_ls_models(root="."):
    txt = [open(os.path.join(root, f)).read()
           for f in ("sim/skel/kernel.cpp", "sim/skel/ooe.cpp", "test/rcu/run-lockstep.sh")]
    return rcu_ls_read(*txt)[0]


def selftest():
    bad = []
    order = jobs()

    def expect(c, what):
        if not c:
            bad.append(what)
    # Block-scoped budgets (Daniel, 2026-12-25): a block's budget directory
    # reruns check-cg and check-ngd on that block; the shared directories,
    # every block; an index file, only the layout check; and a block whose
    # RTL names another's module reruns with it.
    s, _ = scope(["rtl/miu/budget/miu_rec.ngd.json"])
    expect(s == ordered(set(ALWAYS) | {"cg@miu", "ngd@miu"}), "a miu budget's scope: %s" % s)
    s, _ = scope(["rtl/common/budget/ccv_common_csa.ngd.json"])
    expect(s != ALL and {"cg", "ngd"} <= set(s), "a common budget's scope: %s" % s)
    # A waivers file (the user, 2026-12-25): its readers' sections alone, on
    # its block; the lint's and a feedback declaration, the gate's ALWAYS;
    # OOE's declarations, its RTL bench too.
    for f, want in (("rtl/miu/waivers/cg-waivers.json", {"cg@miu"}),
                    ("rtl/miu/waivers/cg-ratchet.json", {"cg@miu"}),
                    ("rtl/miu/waivers/ngd-ratchet.json", {"ngd@miu"}),
                    ("rtl/miu/waivers/macro-waivers.json", {"ngd@miu"}),
                    ("rtl/miu/waivers/size-ratchet.json", {"cg@miu", "ngd@miu"}),
                    ("rtl/miu/waivers/stage-ratchet.json", set()),
                    ("rtl/miu/waivers/conn-ratchet.json", set()),
                    ("rtl/dcu/waivers/dcu_bctl.feedback.json", set()),
                    ("rtl/ooe/waivers/ccv_ooe.feedback.json", {"ooe_rtl"}),
                    ("rtl/common/waivers/cg-waivers.json", {"cg"})):
        s, _ = scope([f])
        expect(s == ordered(set(ALWAYS) | want), "%s's scope: %s, not %s" % (
            f, s, sorted(set(ALWAYS) | want)))
    import importlib.util
    spec = importlib.util.spec_from_file_location(
        "ccv_budget", os.path.join(ROOT, "tools", "ccv_budget.py"))
    bm = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(bm)
    expect(set(WAIVER_SECTIONS) == set(bm.FILES),
           "WAIVER_SECTIONS and ccv_budget.FILES differ: %s"
           % sorted(set(WAIVER_SECTIONS) ^ set(bm.FILES)))
    expect(bm.WAIVERS == "waivers", "ccv_budget's waivers directory is not the map's")
    fsrc = tracked_text()
    for x in feedback_reader_problems(fsrc):
        bad.append("feedback readers: %s" % x)
    fsrc["test/miu/new-reader.sh"] = "cat rtl/miu/waivers/miu_x.feedback.json\n"
    expect(feedback_reader_problems(fsrc), "a planted reader of a feedback declaration passed")
    s, _ = scope(["rtl/cg-waivers.json"])
    expect(s == ordered(ALWAYS), "an index file's scope: %s" % s)
    s, _ = scope(["tools/ccv_budget.py"])
    expect(s != ALL and {"iface", "cg", "ngd"} <= set(s), "ccv_budget.py's scope: %s" % s)
    with tempfile.TemporaryDirectory() as t:
        for rel, text in (("rtl/aaa/aaa_x.sv", "module aaa_x; endmodule\n"),
                          ("rtl/bbb/bbb_y.sv", "module bbb_y; aaa_x u (); endmodule\n"),
                          ("rtl/ccc/ccc_z.sv", "module ccc_z; // aaa_x\nendmodule\n"),
                          ("rtl/top/t.sv", "module t; aaa_x u (); endmodule\n"),
                          ("params/blocks.json", json.dumps({"blocks": [
                              {"name": n} for n in ("aaa", "bbb", "ccc")]}))):
            os.makedirs(os.path.dirname(os.path.join(t, rel)), exist_ok=True)
            open(os.path.join(t, rel), "w").write(text)
        got = budget_scope("rtl/aaa/budget/", root=t)
        expect(got == ["cg@aaa", "cg@bbb", "ngd@aaa", "ngd@bbb"],
               "a budget's users: the blocks that instance its modules, not a comment "
               "or the top: %s" % got)
        got = dict(waiver_map(root=t))
        expect(got.get("rtl/aaa/waivers/cg-waivers.json") == ["cg@aaa", "cg@bbb"]
               and got.get("rtl/aaa/waivers/ngd-ratchet.json") == ["ngd@aaa", "ngd@bbb"]
               and got.get("rtl/aaa/waivers/stage-ratchet.json") == []
               and got.get("rtl/aaa/waivers/") == [],
               "a waivers file's scope: its readers on its users: %s" % got)
    # Block-qualified sections (Daniel, 2026-12-25): the unqualified one
    # covers its qualified ones; a meet keeps a block only where every base
    # needs it; the meet of two different blocks' scopes runs neither.
    expect(ordered({"cg@rau", "cg", "ngd@rau"}) == ordered({"cg", "ngd@rau"}),
           "an unqualified section does not cover its qualified ones")
    expect("cg@rau" not in ordered({"cg@rau", "cg"}), "cg@rau kept beside cg")
    expect(union(["cg@rau"], ["cg@miu"]) == ["cg@miu", "cg@rau"], "union of two blocks")
    expect(union(["cg@rau"], ["cg"]) == ["cg"], "union with the whole section")
    m = meet([["cg@rau", "ngd@rau"], ["cg", "ngd@miu"]])
    expect("cg@rau" in m and not any(t.startswith("ngd") for t in m),
           "meet of qualified scopes: %s" % m)
    expect(meet([["cg@rau"], ["cg@rau", "cg@miu"]]) == ordered(set(ALWAYS) | {"cg@rau"}),
           "meet keeps the common block")
    for pre, js in MAP:
        if js != ALL:
            for j in js:
                sec, blk = split_tok(j)
                expect(sec in order, "the map names a section verify.sh has not: %s (%s)" % (j, pre))
                expect(blk is None or (sec in QUALIFIABLE and blk in block_dirs()),
                       "the map qualifies %s by a block its check cannot select: %s (%s)"
                       % (sec, j, pre))
    for j in ALWAYS + RTL:
        expect(j in order, "ALWAYS or RTL names a section verify.sh has not: %s" % j)
    # Each a control: the map must answer ALL here, or the named sections.
    expect(scope(["schema/interfaces.json"])[0] == ALL, "a schema change was scoped")
    expect(scope(["params/ccv_params.json"])[0] == ALL, "a params change was scoped")
    expect(scope(["somewhere/new.txt"])[0] == ALL, "a path the map does not name was scoped")
    expect(scope(["tools/verify.sh"])[0] == ALL, "a change to the gate itself was scoped")
    expect(scope(["tools/new-check.py"])[0] == ALL, "a new tool was scoped")
    s = scope(["tools/check-port-dump.py"])[0]
    expect(s != ALL and {"skel", "kernel", "links"} <= set(s),
           "check-port-dump.py did not reach check-skel, check-kernel and check-links: %s" % (s,))
    expect(scope(["test/new/x.sv"])[0] == ALL, "a new test directory was scoped")
    expect(scope(["sim/src/x.cpp"])[0] == ALL, "ccv-sim's side of sim/ was scoped")
    s, _ = scope(["rtl/ooe/ooe_rob_w.sv"])
    expect(s != ALL and {"cg", "ngd", "ooe_rtl", "svh", "top"} <= set(s),
           "an OOE RTL change skips a section that reads it: %s" % s)
    s, _ = scope(["sim/ooe/ooe_core.cpp"])
    expect(s != ALL and {"kernel", "ooe_unit", "ooe_rtl", "skel", "svh"} <= set(s),
           "an OOE model change skips a section that reads it: %s" % s)
    s, _ = scope(["test/kernels-rau/widebar3/kernel.cfg"])
    expect(s != ALL and "kernel" in s,
           "a test/kernels-rau change skips check-kernel, or runs every section: %s" % s)
    s, _ = scope(["sim/rcu/rcu_core.cpp"])
    expect(s != ALL and {"kernel", "rcu_unit", "rcu_ls", "skel", "svh"} <= set(s),
           "an RCU model change skips a section that reads it: %s" % s)
    for d in ("sim/dcu/dcu_p1.cpp", "sim/miu/miu_p1.cpp", "sim/rau/rau_block.cpp"):
        s, _ = scope([d])
        expect(s != ALL and {"skel", "kernel", "svh", "links", "top"} <= set(s)
               and "ooe_rtl" not in s and "cg" not in s,
               "a MIU or DCU model change is not scoped to the sections that build it: %s" % s)
    s, _ = scope(["rtl/rcu/rcu_bank_slice.sv", "test/rcu/cg-units.json"])
    expect(s != ALL and {"cg", "ngd", "rcu_rtl", "rcu_ls", "top", "svh", "links"} <= set(s)
           and "ooe_rtl" not in s,
           "an RCU RTL change is not scoped to check-cg, check-ngd, its benches and "
           "the sections that read its wrapper: %s" % s)
    s, _ = scope(["rtl/rcu/ccv_rcu.sv"])
    for x, js in RCU_READERS.items():
        expect(s != ALL and set(js) <= set(s),
               "an RCU RTL change skips a section that reads %s: %s" % (x, s))
    s, _ = scope(["test/rcu/r_tb.cpp"])
    expect(s != ALL and "rcu_rtl" in s, "an RCU bench change skips the benches: %s" % s)
    # Every RTL file a RAU bench build names reaches rau_rtl (WI-77: a
    # rau_ctx change in sim/rau/rtl-wip/ skipped its benches and controls).
    # The RAU RTL lives in rtl/rau/ once moved (WI-104), sim/rau/rtl-wip/
    # while in progress: either, so long as the bench builds some of it.
    built = re.findall(r"\$PWD/((?:sim|rtl)/[^\s\"]+\.sv)",
                       open(os.path.join(ROOT, "test", "rau", "cg-build.sh")).read())
    expect(any(f.startswith(("rtl/rau/", "sim/rau/")) for f in built),
           "test/rau/cg-build.sh names no RAU RTL (rtl/rau/ or sim/rau/): the rau_rtl claim tests nothing: %s" % built)
    for f in ("rtl/rau/rau_ctx.sv", "sim/rau/rtl-wip/rau_x.sv"):
        s, _ = scope([f])
        expect(s != ALL and "rau_rtl" in s, "RAU RTL at %s skips rau_rtl: %s" % (f, s))
    for f in built:
        s, _ = scope([f])
        expect(s == ALL or "rau_rtl" in s, "%s, which a RAU bench builds, skips rau_rtl: %s" % (f, s))
    s, _ = scope(["sim/rau/run-tests.sh"])
    expect(s != ALL and "rau_unit" in s, "an RAU model change skips its unit job: %s" % s)
    s, _ = scope(["sim/syu/run-tests.sh"])
    expect(s != ALL and {"syu_unit", "skel", "kernel", "svh"} <= set(s),
           "an SYU model change skips its jobs: %s" % s)
    for t in ("tools/check-yosys-strict.sh", "tools/check-isa-params.py",
              "tools/check-docs.sh", "tools/check-1a.sh", "tools/run-spike-1a.py",
              "tools/check-matrix-drift.py", "test/golden/stage1a-matrix.json",
              "spike/cases/04_concurrent_overlap.sv"):
        s, _ = scope([t])
        expect(s != ALL and set(s) <= set(ALWAYS),
               "%s (prelude) is scoped past the prelude and ALWAYS: %s" % (t, s))
    s, _ = scope(["spike/tb/tb_sim.sv"])
    expect(s != ALL and "s1b" in s, "spike/tb/ (check-1b's bench) skips s1b: %s" % s)
    s, _ = scope(["tools/check-syu-unit.sh"])
    expect(s != ALL and "syu_unit" in s and not {"cg", "ngd", "kernel"} & set(s),
           "check-syu-unit.sh does not reach syu_unit alone: %s" % s)
    s, _ = scope(["sim/fet/run-tests.sh"])
    expect(s != ALL and {"fet_unit", "skel", "kernel", "svh"} <= set(s),
           "an FET model change skips its jobs: %s" % s)
    s, _ = scope(["tools/check-fet-unit.sh"])
    expect(s != ALL and "fet_unit" in s and not {"cg", "ngd", "kernel"} & set(s),
           "check-fet-unit.sh does not reach fet_unit alone: %s" % s)
    s, _ = scope(["sim/dec/run-tests.sh"])
    expect(s != ALL and {"dec_unit", "skel", "kernel", "svh", "links", "top"} <= set(s),
           "a DEC model change skips its jobs: %s" % s)
    s, _ = scope(["test/dec/bench.cpp"])
    expect(s != ALL and "dec_unit" in s and not {"cg", "ngd", "kernel"} & set(s),
           "a DEC bench does not reach dec_unit alone: %s" % s)
    for f in ("sim/skel/oracle.cpp", "sim/skel/oracle.h", "sim/skel/stub.h"):
        s, _ = scope([f])
        expect(s != ALL and "dec_unit" in s,
               "%s, which DEC's decoder test builds from, skips dec_unit: %s" % (f, s))
    for f in ("params/ops.json", "sim/generated/ccv_ops.h"):
        s, _ = scope([f])
        expect(s == ALL or "dec_unit" in s, "%s skips dec_unit: %s" % (f, s))
    s, _ = scope(["test/dec/cg-units.json"])
    expect(s != ALL and {"cg", "ngd"} <= set(s), "test/dec/cg-units.json skips check-cg or check-ngd: %s" % s)
    for p, j in (("test/dec/run-rtl.sh", "dec_rtl"), ("test/dec/run-formal.sh", "dec_formal"),
                 ("tools/check-dec-rtl.sh", "dec_rtl"), ("tools/check-dec-formal.sh", "dec_formal"),
                 ("sim/dec/dec_core.cpp", "dec_rtl"), ("tools/check-pca-formal.sh", "pca_formal")):
        s, _ = scope([p])
        expect(s != ALL and j in s, "%s skips %s: %s" % (p, j, s))
    s, _ = scope(["rtl/dec/dec_slot.sv"])
    expect(s == ALL or {"s1d", "cg", "ngd", "dec_rtl", "dec_formal"} <= set(s),
           "DEC RTL skips lint, check-cg, check-ngd or its benches and proofs: %s" % s)
    # SYU's RTL (SI-10): its bench section from rtl/syu/, test/syu/ and
    # the model it replays, and every file its bench build names.
    for p, need in (("rtl/syu/syu_ctx.sv", {"s1d", "cg", "ngd", "syu_rtl"}),
                    ("test/syu/run-rtl.sh", {"syu_rtl", "syu_unit", "cg", "ngd"}),
                    ("test/syu/cg-units.json", {"syu_rtl", "cg", "ngd"}),
                    ("test/syu/ctx_tb.cpp", {"syu_rtl"}),
                    ("sim/syu/syu_core.cpp", {"syu_unit", "syu_rtl"}),
                    ("sim/syu/rtl-wip/syu_ctx.sv", {"syu_rtl"}),
                    ("tools/check-syu-rtl.sh", {"syu_rtl"})):
        s, _ = scope([p])
        expect(s != ALL and need <= set(s), "%s skips one of %s: %s" % (p, sorted(need), s))
    # LANE's and SFU's models (IN-90): never ALL; the skeleton, kernels, svh.
    for p in ("sim/lane/lane_core.cpp", "sim/sfu/sfu_core.cpp"):
        s, _ = scope([p])
        expect(s != ALL and {"skel", "kernel", "svh"} <= set(s), "%s: %s" % (p, s))
    # DCU's RTL in the SV top (DI-277): its shadow wrapper and compare, the
    # RTL and the model each reach the sv-hosted section and links.
    for p in ("test/dcu/ccv_dcu_svh.sv", "test/dcu/svh.py", "rtl/dcu/ccv_dcu.sv",
              "sim/dcu/dcu_core.cpp"):
        s, _ = scope([p])
        expect(s != ALL and {"svh", "links"} <= set(s), "%s skips svh or links: %s" % (p, s))
    s, _ = scope(["tools/interim-sums.json"])
    expect(s != ALL and {"cg", "ngd"} <= set(s), "interim-sums.json skips check-cg or check-ngd: %s" % s)
    cgb = os.path.join(ROOT, "test", "syu", "cg-build.sh")
    if os.path.exists(cgb):
        for f in re.findall(r"\$PWD/((?:sim|rtl|test)/[^\s\"]+\.(?:sv|cpp))", open(cgb).read()):
            s, _ = scope([f])
            expect(s == ALL or "syu_rtl" in s, "%s, which the SYU bench builds, skips syu_rtl: %s" % (f, s))
    s, _ = scope(["tools/check-dec-unit.sh"])
    expect(s != ALL and "dec_unit" in s and not {"cg", "ngd", "kernel"} & set(s),
           "check-dec-unit.sh does not reach dec_unit alone: %s" % s)
    s, _ = scope(["sim/pca/pca_core.cpp"])
    expect(s != ALL and {"pca_unit", "skel", "kernel"} <= set(s), "a PCA model change skips its jobs: %s" % s)
    s, _ = scope(["test/pca/run-stats.sh"])
    expect(s != ALL and "pca_stats" in s, "a PCA stats change skips its section: %s" % s)
    s, _ = scope(["sim/dcu/dcu_model.cpp"])
    expect(s != ALL and "pca_stats" in s, "a DCU model change skips PCA's stats runs: %s" % s)
    s, _ = scope(["test/pca/run-formal.sh"])
    expect(s != ALL and "pca_formal" in s, "a PCA proof change skips check-pca-formal: %s" % s)
    s, _ = scope(["rtl/pca/pca_x.sv"])
    expect(s != ALL and "pca_formal" in s, "PCA RTL skips its proofs: %s" % s)
    # PCA's block top (PI-30, TI-827): a change to it reaches every section
    # that reads its wrapper, as RCU's does.
    s, _ = scope(["rtl/pca/ccv_pca.sv"])
    for x, js in PCA_READERS.items():
        expect(s != ALL and set(js) <= set(s),
               "a PCA RTL change skips a section that reads %s: %s" % (x, s))
    s, _ = scope(["test/rau/cg-units.json"])
    expect(s != ALL and {"rau_unit", "cg", "ngd"} <= set(s),
           "test/rau/ skips the RAU unit job or check-cg/check-ngd: %s" % s)
    for blk in ("miu", "dcu", "rau"):
        for p in ("rtl/%s/%s_cap.sv" % (blk, blk), "test/%s/cap_tb.cpp" % blk,
                  "test/%s/cg-units.json" % blk):
            s, _ = scope([p])
            expect(s != ALL and {blk + "_rtl", "cg", "ngd"} <= set(s),
                   "%s skips the %s RTL benches or check-cg/check-ngd: %s" % (p, blk.upper(), s))
        s, _ = scope(["test/%s/run-rtl.sh" % blk])
        expect(s != ALL and "ooe_rtl" not in s and "rcu_rtl" not in s,
               "a %s bench change runs other blocks' benches: %s" % (blk.upper(), s))
    # The block's lock-step job (RI's, adopted for rcu_blk; RI-36, RI-37):
    # the RTL, the model, the skeleton that dumps its ports, the kernels it
    # runs, the port list and packages it reads, its scripts and TI's control
    # each reach it.
    for p in ("rtl/rcu/ccv_rcu.sv", "rtl/rcu/rcu_dec_pkg.sv", "sim/rcu/rcu_block.cpp",
              "sim/skel/portdump.cpp", "sim/skel/channel.h", "test/kernels/vadd/kernel.cfg",
              "rtl/top/ports/ccv_rcu_ports.svh", "rtl/generated/ccv_params_pkg.sv",
              "test/rcu/run-lockstep.sh", "test/rcu/lockstep.py", "tools/rcu-ls-corrupt.py"):
        s, _ = scope([p])
        expect(s != ALL and "rcu_ls" in s, "%s skips the RCU block lock-step job: %s" % (p, s))
    # Every block model rcu_ls's skeleton runs reaches it (WA-38): one the
    # scope left out let three scoped gates pass a RAU model change that
    # moved the RCU's restore timing (WI-69).
    ms = rcu_ls_models()
    txt = [open(f).read() for f in ("sim/skel/kernel.cpp", "sim/skel/ooe.cpp",
                                    "test/rcu/run-lockstep.sh")]
    _, unread = rcu_ls_read(*txt)
    expect(not unread, "rcu_ls_read() cannot tell these blocks' default (stub or model), "
                       "so rcu_ls may miss a model: %s" % unread)
    # Controls (EI-52): a flip through a template it does not know, and
    # makeImpl's default turned to the model, are both unread.
    k2 = txt[0].replace("return makeImpl<Dec>(", "return makeImplModel<Dec>(")
    expect(k2 != txt[0] and any(u.startswith("DEC:") for u in rcu_ls_read(k2, *txt[1:])[1]),
           "(control) a DEC flip through an unknown template is not reported unread")
    k3 = txt[0].replace("  return std::make_unique<StubT>(inst, k);\n}", "  return model(inst, k);\n}")
    expect(k3 != txt[0] and len(rcu_ls_read(k3, *txt[1:])[1]) >= 2,
           "(control) makeImpl defaulting to the model leaves its blocks read as stubs")
    k4 = re.sub(r'(static std::unique_ptr<Block> makeMiu\(int inst, Kernel &k\) \{\n)',
                r'\1  (void)0;\n', txt[0])
    expect("miu" in rcu_ls_read(k4, *txt[1:])[0],
           "(control) a factory with a line before its getenv is not read")
    expect({"ooe", "rcu", "pca", "rau", "miu"} <= ms and not ms & {"dcu"},
           "rcu_ls_models() misreads the defaults or run-lockstep.sh: %s" % sorted(ms))
    for b in sorted(ms):
        s, _ = scope(["sim/%s/%s_block.cpp" % (b, b)])
        expect(s != ALL and "rcu_ls" in s,
               "sim/%s/ skips rcu_ls, whose skeleton runs that model: %s" % (b, s))
    # RCU_RTL holds only while nothing else reads rtl/rcu/: no RTL outside it
    # instantiates its modules but the readers RCU_READERS maps, each within
    # RCU_RTL, and no script but the two names it.
    for x, js in RCU_READERS.items():
        expect(set(js) <= set(RCU_RTL),
               "RCU_READERS maps %s to sections outside RCU_RTL: %s" % (x, js))
    for x, js in ALWAYS_READERS.items():
        expect(set(js) <= set(ALWAYS),
               "ALWAYS_READERS maps %s to sections outside ALWAYS: %s" % (x, js))
    for x in rcu_rtl_readers():
        if x not in RCU_READERS and x not in ALWAYS_READERS:
            bad.append("rtl/rcu/ is read by %s, outside RCU_RTL's sections: map it there" % x)
    # The map gaps the scope report found (2026-12-12): each reaches its
    # section, and the compiler pin stays everything.
    s, _ = scope(["tools/check-pca-unit.sh"])
    expect(s != ALL and "pca_unit" in s, "check-pca-unit.sh skips pca_unit: %s" % s)
    s, _ = scope(["tools/check-top-wiring.py"])
    expect(s != ALL and {"top", "links"} <= set(s), "check-top-wiring.py skips top or links: %s" % s)
    for p in ("tools/compiler.lock", "tools/gen-oracle.sh"):
        expect(scope([p])[0] == ALL, "the compiler pin was scoped: %s" % p)
    # tools/ccv_schema.py (2026-12-21): every script that names it in code
    # is a listed reader or generator, and its change reaches each reader's
    # sections and each generator's.
    found = set(schema_readers())
    expect(found == set(SCHEMA_READERS) | set(SCHEMA_GENS),
           "ccv_schema.py is read by %s; SCHEMA_READERS/SCHEMA_GENS list %s: map the difference"
           % (sorted(found), sorted(set(SCHEMA_READERS) | set(SCHEMA_GENS))))
    s, _ = scope(["tools/ccv_schema.py"])
    expect(s != ALL, "ccv_schema.py fell to the catch-all")
    for x in SCHEMA_READERS:
        expect(s != ALL and set(scope_of(x)) <= set(s),
               "a ccv_schema.py change skips a section that runs %s: %s" % (x, s))
    for g in SCHEMA_GENS:
        expect(s != ALL and set(gen_scope(g)) <= set(s),
               "a ccv_schema.py change skips a section that reads %s: %s" % (g, s))
    # tools/ccv_links.py (2026-12-26), the same way.
    found = set(schema_readers(mod="ccv_links"))
    expect(found == set(LINKS_READERS) | set(LINKS_GENS),
           "ccv_links.py is read by %s; LINKS_READERS/LINKS_GENS list %s: map the difference"
           % (sorted(found), sorted(set(LINKS_READERS) | set(LINKS_GENS))))
    s, _ = scope(["tools/ccv_links.py"])
    expect(s != ALL, "ccv_links.py fell to the catch-all")
    for x in LINKS_READERS:
        expect(s != ALL and set(scope_of(x)) <= set(s),
               "a ccv_links.py change skips a section that runs %s: %s" % (x, s))
    for g in LINKS_GENS:
        expect(s != ALL and set(gen_scope(g)) <= set(s),
               "a ccv_links.py change skips a section that reads %s: %s" % (g, s))
    # The same for rtl/pca/ (PI-20): PCA_RTL holds while nothing else reads it.
    for x, js in PCA_READERS.items():
        expect(set(js) <= set(PCA_RTL),
               "PCA_READERS maps %s to sections outside PCA_RTL: %s" % (x, js))
    for x in rcu_rtl_readers(blk="pca"):
        if x not in PCA_READERS and x not in ALWAYS_READERS:
            bad.append("rtl/pca/ is read by %s, outside PCA_RTL's sections: map it there" % x)
    # The same for rtl/rau/ (WI-115): RAU_RTL holds while nothing else reads it.
    for x, js in RAU_READERS.items():
        expect(set(js) <= set(RAU_RTL),
               "RAU_READERS maps %s to sections outside RAU_RTL: %s" % (x, js))
    for x in rcu_rtl_readers(blk="rau"):
        if x not in RAU_READERS and x not in ALWAYS_READERS:
            bad.append("rtl/rau/ is read by %s, outside RAU_RTL's sections: map it there" % x)
    for f in ("rtl/rau/rau_kill.sv", "rtl/rau/ccv_rau.sv"):
        s, _ = scope([f])
        expect(s != ALL and set(RAU_RTL) <= set(s) and "ooe_rtl" not in s
               and "rcu_rtl" not in s and "pca_rtl" not in s,
               "RAU RTL at %s is not scoped to check-cg, check-ngd, its benches and the "
               "sections that read its wrapper: %s" % (f, s))
        for x, js in RAU_READERS.items():
            expect(set(js) <= set(s), "a RAU RTL change skips a section that reads %s: %s" % (x, s))
    s, _ = scope(["rtl/pca/pca_div.sv"])
    expect(s != ALL and {"cg", "ngd", "pca_rtl", "pca_formal", "top", "svh", "links"} <= set(s)
           and "ooe_rtl" not in s and "rcu_rtl" not in s,
           "PCA RTL is not scoped to check-cg, check-ngd, its benches and proofs and "
           "the sections that read its wrapper: %s" % s)
    for p in ("test/pca/run-rtl.sh", "test/pca/div_tb.cpp", "sim/pca/pca_test.cpp",
              "tools/check-pca-rtl.sh", "rtl/common/ccv_common_x.sv"):
        s, _ = scope([p])
        expect(s == ALL or "pca_rtl" in s, "%s skips the PCA RTL benches: %s" % (p, s))
    # Its control: a tree where the top instantiates an RCU module and a
    # script names the directory must show both.
    with tempfile.TemporaryDirectory() as t:
        for rel, text in (("rtl/rcu/rcu_x.sv", "module rcu_x (input logic a);\nendmodule\n"),
                          ("rtl/top/top.sv", "module top;\n  rcu_x u_x (.a(1'b0));\nendmodule\n"),
                          ("tools/check-x.sh", "verilator rtl/rcu/rcu_x.sv\n"),
                          ("tools/check-cg.py", "glob('rtl/rcu')\n")):
            os.makedirs(os.path.dirname(os.path.join(t, rel)), exist_ok=True)
            open(os.path.join(t, rel), "w").write(text)
        got = sorted(rcu_rtl_readers(t))
        expect(got == ["rtl/top/top.sv", "tools/check-x.sh"],
               "a reader of rtl/rcu/ outside check-cg and check-ngd went unseen: %s" % got)
    # And for rtl/pca/: the scan is per block.
    with tempfile.TemporaryDirectory() as t:
        for rel, text in (("rtl/pca/pca_x.sv", "module pca_x (input logic a);\nendmodule\n"),
                          ("rtl/top/top.sv", "module top;\n  pca_x u_x (.a(1'b0));\nendmodule\n"),
                          ("tools/check-x.sh", "verilator rtl/pca/pca_x.sv\n"),
                          ("test/pca/run-x.sh", "verilator rtl/pca/pca_x.sv\n")):
            os.makedirs(os.path.dirname(os.path.join(t, rel)), exist_ok=True)
            open(os.path.join(t, rel), "w").write(text)
        got = sorted(rcu_rtl_readers(t, blk="pca"))
        expect(got == ["rtl/top/top.sv", "tools/check-x.sh"],
               "a reader of rtl/pca/ outside its own tests went unseen: %s" % got)
    # Generators: every reader the code holds is listed, nothing stale, and
    # a generator's scope reaches its importers' readers.
    found = gen_readers()
    expect(set(found) == set(GEN_READERS),
           "generators listed %s, on disk %s" % (sorted(GEN_READERS), sorted(found)))
    for g, rs in found.items():
        lst = set(GEN_READERS.get(g, {})) | set(GEN_IMPORTS.get(g, []))
        for r in sorted(rs - lst):
            bad.append("%s is run or imported by %s, which GEN_READERS does not map" % (g, r))
        for r in sorted(lst - rs):
            bad.append("GEN_READERS/GEN_IMPORTS list %s as reading %s, which does not" % (r, g))
    s, _ = scope(["tools/gen-payload-spec.py"])
    expect(s == [j for j in order if j in ALWAYS], "a doc generator ran more than ALWAYS: %s" % s)
    s, _ = scope(["tools/gen-params.py"])
    expect(s != ALL and {"links", "skel", "kernel", "ooe_rtl", "cg", "ngd"} <= set(s),
           "gen-params misses its importers' readers: %s" % s)
    s, _ = scope(["tools/gen-params.py", "sim/generated/ccv_params.h"])
    expect(s == ALL, "a generator's moved output lost its own scope: %s" % s)
    # Its control: a script that runs a generator, and one that imports it,
    # must be seen; a comment and a docstring must not.
    with tempfile.TemporaryDirectory() as t:
        for rel, text in (("tools/gen-x.py", "print(1)\n"),
                          ("tools/check-x.sh", "python3 tools/gen-x.py --check\n"),
                          ("tools/check-y.sh", "# python3 tools/gen-x.py\n"),
                          ("test/z/use.py", 'p = os.path.join(R, "tools", "gen-x.py")\n'),
                          ("tools/doc.py", '"""Laid out as tools/gen-x.py does."""\n')):
            os.makedirs(os.path.dirname(os.path.join(t, rel)), exist_ok=True)
            open(os.path.join(t, rel), "w").write(text)
        got = sorted(gen_readers(t).get("tools/gen-x.py", ()))
        expect(got == ["test/z/use.py", "tools/check-x.sh"],
               "a generator's reader went unseen, or a mention counted: %s" % got)
    s, _ = scope(["docs/roadmap.md"])
    expect(s == [j for j in order if j in ALWAYS], "a prose change ran more than ALWAYS: %s" % s)
    s, _ = scope(["docs/roadmap.md", "params/links.json"])
    expect(s == ALL, "ALL lost to a scoped path beside it")
    # The meet of two bases (Daniel, 2026-12-12): the own last push and the
    # release source. Each a control.
    own_tip = scope(["rtl/ooe/ooe_rob_w.sv", "sim/pca/pca_core.cpp"])[0]  # own + merged
    rel_src = scope(["rtl/ooe/ooe_rob_w.sv"])[0]                         # own only
    s = meet([own_tip, rel_src])
    expect(s != ALL and "ooe_rtl" in s and "cg" in s,
           "the meet dropped a section the agent's own change needs: %s" % s)
    expect(s != ALL and "pca_unit" not in s,
           "the meet kept a section only the merged release's change reaches: %s" % s)
    # The other way round: the agent's own last push changed the PCA model,
    # gated then, and the release source it merged lacks it; that merge
    # brought an OOE RTL change the release gated. Neither base alone.
    s = meet([scope(["rtl/ooe/ooe_rob_w.sv"])[0], scope(["sim/pca/pca_core.cpp"])[0]])
    expect(s != ALL and "pca_unit" not in s and "cg" not in s,
           "the meet kept a section only one base's change reaches: %s" % s)
    s = meet([scope(["tools/verify.sh", "rtl/ooe/ooe_rob_w.sv"])[0], rel_src])
    expect(s != ALL and "ooe_rtl" in s,
           "a gate change the release carried still ran every section: %s" % s)
    s = meet([scope(["sim/ooe/ooe_core.cpp"])[0], scope([])[0]])
    expect(s == [j for j in order if j in ALWAYS],
           "a branch at the release source ran more than ALWAYS: %s" % s)
    s = meet([ALL, scope(["schema/interfaces.json"])[0]])
    expect(s == ALL, "an own schema change lost ALL in the meet: %s" % s)
    # Mixed: a section reading a path changed since one base and another
    # changed since the other sees a combination neither gate ran. A meet of
    # paths, not sections, would drop it.
    s = meet([scope(["rtl/ooe/ooe_rob_w.sv"])[0], scope(["sim/ooe/ooe_core.cpp"])[0]])
    expect(s != ALL and "ooe_rtl" in s,
           "a section reading paths changed since different bases was dropped: %s" % s)
    # == The content-aware scopes (Daniel, 2026-12-25), each a control. ==
    vtext = open(os.path.join(ROOT, "tools", "verify.sh")).read()
    vl = vtext.splitlines()
    first = next(i for i, l in enumerate(vl) if l.startswith("job_"))
    ngd = next(i for i, l in enumerate(vl) if l.startswith("job_ngd() {"))

    def vedit(i, line, keep=True):
        return "\n".join(vl[:i] + [line] + vl[i + (0 if keep else 1):]) + "\n"
    expect(verify_scope(vtext, vtext) == [], "verify.sh unchanged reached a section")
    s = verify_scope(vtext, vedit(ngd + 1, '  run "planted" true'))
    expect(s == ["ngd"], "a change inside job_ngd reached other than ngd: %s" % (s,))
    expect(verify_scope(vtext, vedit(first - 1, "PLANTED=1")) == ALL,
           "a change in verify.sh's prelude was scoped")
    expect(verify_scope(vtext, vedit(first - 1, "# a planted comment")) == [],
           "a comment in verify.sh's prelude reached a section")
    oi = next(i for i, l in enumerate(vl) if l.startswith("ORDER="))
    expect(verify_scope(vtext, vedit(oi, vl[oi].replace("s1a ", ""), False)) == ALL,
           "a change to verify.sh's ORDER was scoped")
    expect(verify_scope(vtext, vedit(first, "job_planted() {\n  true\n}")) == ALL,
           "a job verify.sh's ORDER does not run was scoped")
    expect(verify_scope(vtext, vtext + "job_open() {\n  true\n") == ALL,
           "an unclosed job was scoped")
    hd = "x\ncat <<'EOF'\n# inside\nEOF\n"
    expect(verify_scope(hd + vtext, hd.replace("# inside", "# changed") + vtext) == ALL,
           "a '#' line inside a heredoc read as a comment")
    ltext = open(os.path.join(ROOT, "tools", "lint-rtl.py")).read()

    def ledit(name, extra):
        m = re.search(r"^def %s\(.*\n" % name, ltext, re.M)
        return ltext[:m.end()] + extra + ltext[m.end():]
    run_only = [j for j in order if j in {"s1d", "ooe_rtl"}]
    expect(lint_scope(ltext, ltext) == run_only, "lint-rtl.py unchanged: %s" % (lint_scope(ltext, ltext),))
    s = lint_scope(ltext, ledit("verify_xloop", "    _planted = 1\n"))
    expect(s == run_only, "a change to a function no importer reaches ran more than "
           "the lint's runners: %s" % (s,))
    s = lint_scope(ltext, ledit("always_blocks", "    _planted = 1\n"))
    expect(s != ALL and {"cg", "ngd"} <= set(s), "a change to check-cg's always_blocks "
           "skipped check-cg's sections: %s" % (s,))
    expect(lint_scope(ltext, ledit("line_of", "    _planted = 1\n")) == ALL,
           "a change to line_of, which ccv_slang's module_spans reaches, was scoped")
    expect(lint_scope(ltext, ledit("verify_xloop", '    """planted"""\n')) == run_only,
           "a docstring alone reached an importer's sections")
    expect(lint_scope(ltext, "import planted\n" + ltext) == ALL,
           "a top-level statement that is no definition was scoped")
    expect(lint_scope(ltext, ltext + "\ndef strip_comments(t):\n    return t\n") == ALL,
           "a redefinition of an imported name was scoped")
    expect(lint_scope(ltext, ltext, {"tools/check-cg.py": {"planted_gone"}}) not in (run_only,),
           "an importer's name lint-rtl does not define was not treated as reached")
    # The self-union: the base's map answers too, so a narrowed map gates the
    # change that narrows it with the map before it.
    me = open(os.path.join(ROOT, GATE_SCOPE)).read()
    s = scope([GATE_SCOPE], "HEAD", me)[0]
    expect(s == [j for j in order if j in ALWAYS], "a gate-scope.py change under its own "
           "map ran more than ALWAYS: %s" % (s,))
    old = me.replace("    if path == GATE_SCOPE:\n        return [\"iface\"]\n", "")
    expect(old != me and scope([GATE_SCOPE], "HEAD", old)[0] == ALL,
           "a base map that ran ALL for gate-scope.py did not hold the change to ALL")
    expect(scope([GATE_SCOPE], "HEAD", "def scope(:\n")[0] == ALL,
           "a base map that does not load did not hold the change to ALL")
    expect(scope(["tools/lint-rtl.py"])[0] == ALL and scope([GATE_SCOPE])[0] == ALL,
           "a gate tool was scoped with no base to compare")
    # The reader tables: the tree passes, and a planted reader of each kind fails.
    for x in reader_problems():
        bad.append("reader tables: %s" % x)
    plants = {
        "tools/planted-run.sh": "python3 tools/lint-rtl.py rtl/\n",
        "tools/planted-api.py": "x = lint.module_spans(t)\n",
        "tools/planted-read.py": "t = open(os.path.join(ROOT, 'tools', 'verify.sh')).read()\n",
        "tools/planted-grep.sh": "grep -c job_ tools/verify.sh\n",
    }
    for f, t in plants.items():
        expect(reader_problems(files={f: t}), "a planted reader went unnoticed: %s" % f)
    expect(not reader_problems(files={"tools/planted-note.sh": "# lint-rtl.py and tools/verify.sh\n"}),
           "a comment naming the tools read as a reader")
    # LINT_FIXTURE_GUARDS: the tree passes, and each planted fixture fails.
    fx, design, ends = fixture_tree()
    for x in fixture_problems(fx, design, ends):
        bad.append("rtl/lint/: %s" % x)
    some = sorted(design)[-1]
    name = re.findall(r"^\s*module\s+(\w+)", design[some], re.M)
    for pfx, why in (({"rtl/lint/x.ngd.json": ""}, "a budget file"),
                     ({"rtl/lint/x.tp.txt": ""}, "a test-port file"),
                     ({"rtl/lint/x.sv": "module ccv_%s;\nendmodule\n" % sorted(ends)[0]}, "a block top"),
                     ({"rtl/lint/x.sv": "module %s;\nendmodule\n" % (name[0] if name else "none")},
                      "a module shadowing %s's" % some)):
        f2 = dict(fx)
        f2.update(pfx)
        expect(fixture_problems(f2, design, ends), "a planted rtl/lint/ fixture passed: %s" % why)
    # WAIVER_READERS: each global waiver file reaches its readers' sections
    # alone, the tree names none outside them, and a planted reader fails.
    for f, readers in WAIVER_READERS.items():
        s, _ = scope([f])
        expect(s != ALL and "s1b" not in s and "top" not in s,
               "%s gates more than its readers' sections: %s" % (f, s))
    src = tracked_text()
    for x in waiver_reader_problems(src):
        bad.append("waiver readers: %s" % x)
    src2 = dict(src)
    src2["tools/new-reader.py"] = "W = os.path.join(ROOT, 'rtl', 'cg-waivers.json')\n"
    expect(waiver_reader_problems(src2), "a planted reader of rtl/cg-waivers.json passed")
    src2 = dict(src)
    src2["tools/new-reader.py"] = "# rtl/cg-waivers.json, in a comment only\n"
    expect(waiver_reader_problems(src2) == waiver_reader_problems(src),
           "a comment naming rtl/cg-waivers.json counted as a reader")
    for x in bad:
        sys.stderr.write("gate-scope selftest: %s\n" % x)
    if not bad:
        print("  gate scope: every section named exists; schema, params, the gate, "
              "unmapped paths run all; RTL and model changes reach their sections; "
              "each generator its readers'; the meet of two bases keeps a section "
              "either base's change alone needs, and drops one only the other's reaches")
    return 1 if bad else 0


def main():
    a = sys.argv[1:]
    if a == ["--selftest"]:
        return selftest()
    base = None
    if a[:1] == ["--paths"]:
        paths = a[1:]
    elif len(a) == 1:
        bases = [b for b in a[0].split(",") if b]
        if len(bases) > 1:
            each = [(b,) + scope(changed(b), b) for b in bases]
            s = meet([x[1] for x in each])
            print(ALL if s == ALL else " ".join(s))
            for b, sb, detail in each:
                print("# since %s: %s" % (b, sb if sb == ALL else " ".join(sb)))
                for p, js in detail:
                    print("#   %s: %s" % (p, js if js == ALL else " ".join(js) or "(none)"))
            return 0
        base = bases[0]
        paths = changed(base)
    else:
        sys.exit(__doc__)
    s, detail = scope(paths, base)
    print(ALL if s == ALL else " ".join(s))
    for p, js in detail:
        print("# %s: %s" % (p, js if js == ALL else " ".join(js) or "(none)"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
