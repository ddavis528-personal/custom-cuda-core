#!/usr/bin/env python3
"""Local clock gating: form, enable depth and DCGE (Daniel, 2026-10-16).

    tools/check-cg.py              every unit, the waivers, the ratchet
    tools/check-cg.py --selftest   the negative controls (test/cg/fixtures/)
    tools/check-cg.py --unit NAME  one unit, every group listed, with its module
                                   budget and the block read (EI, re TI-913)

The rules are docs/rtl-coding-style.md, "Local clock gating":

  CG-1  form: every non-reset statement of an always_ff is `if (<enable>)`
        with no `else`, the enable a net named <name>_en[_<stage>][_n|_b]. A
        register written outside one is accepted by measurement when,
        clocked every cycle, it changes in at least CCV_DCGE_MIN_PCT of
        non-reset cycles in every scenario: a gate would save it little.
  CG-2  enable depth: every clock gate's enable cone is at most
        CCV_NGD_CG_EN NGD, and so is every explicit ICG's. A synchronous
        reset that overrides the enable is part of it, OR'd in, since a
        gated flop sees its reset only through its gate (Daniel, 2026-12-07).
  CG-3  DCGE: every clock gate changes value in at least CCV_DCGE_MIN_PCT
        of the cycles its clock is enabled, in each of the idle, medium and
        high scenarios. A scenario that never enables the gate passes.
  CG-4  coverage: every flop is in a clock gate, or changes in at least
        CCV_DCGE_MIN_PCT of counted cycles in every scenario.
  CG-5  enable sources (2026-10-18): every clock gate's and ICG's enable
        cone starts only at the module's own flops, never an input.
  RST-1 the reset (2026-10-18): the reset port reaches nothing but the D
        pins of plain flops that capture it; every use is from those.
  RST-2 the reset's balance (Daniel, 2026-11-09): reset arrives in the
        same cycle at every endpoint of a module and of an assembled block,
        a blackboxed child's at its reset port's stage plus its unit's
        latency; the shallower ones are named with the stages they lack.
        Across blocks and repeaters, reported only until Q-37's tree.
  MACRO-4 array clock gates (Daniel, 2026-11-28): every hard macro's clk is
        the gclk of a ccv_common_array_cg of its module, whose enable is held
        as an ICG's (CG-2, CG-5) and whose DCGE, its delivered edges on which
        a macro it clocks has work, to its fanout floor, 75 - 25 (k - 1) / 7
        percent for k macros up to 8, CCV_DCGE_ARRAY_MIN_PCT (50) from there
        (DA 2026-11-28, TI-615); a gate closed
        on an edge a macro needs fails. rtl/array-cg-ratchet.json, which
        only shrinks, holds the instances that stood. Each block's array
        metrics are reported (fanout, ungated load, activity), not enforced.

A clock gate is a group of at least CCV_CG_MIN_FLOPS flops that Yosys infers
one enable for; the unit's own reset does not split a group. A smaller group
gets no ICG, and its flops count as ungated (CG-4). CG-2 to CG-4 measure the
netlist, not the source, so they hold whichever way the RTL is written; CG-1
is what makes the enable deliberate.

A unit is one module at one parameterization, with a bench that runs the
three scenarios and dumps a VCD (test/**/cg-units.json), and every repeater
the design instantiates is one (rtl/top/rpt-units.json, from gen-top). The bench's port
trace is replayed into the unit's netlist, which must reproduce the bench's
outputs on every cycle, so what is measured is what the bench ran.

Exceptions, in order: the budgets, then the waivers, then the ratchet.
CG-5, RST-1 and RST-2 are structural: no budget takes them. Each module
may leave the larger of CCV_CG_BUDGET_PCT of its flops and fewer than
CCV_CG_MODULE_FLOPS flops outside the rules, smallest findings first,
findings about flops only; what the modules take counts, per instance,
against CCV_CG_BUDGET_PCT of each block with RTL, as a sum of parts
(Daniel, 2026-11-06): no block is synthesised whole; a structural read of
its hierarchy gives each instance and its parameters, and each instance's
flops and takes are those of the unit measuring its module at those
parameters (block_parts). An instance with flops and no unit at its
parameters fails. What the sum cannot see is what synthesis of the whole
would have removed across a boundary (a constant flop, an unused output's
register), so it counts those flops where a final netlist might not: the
budget is conservative there. A
repeater's control pulses (valid, wake, credit and stall at every stage, and
its flopped reset) are the channel's own, captured every cycle like any
receiver's: they go straight to the block's budget, its hardening wrapper
being the partition, and not to the repeater's own allowance, which its
lead slice still meets (Daniel, 2026-10-19). Then rtl/cg-waivers.json:
one entry per (module, rule, register), a rule of WAIVER_RULES (CG-1 to
CG-5, RST-1 and RST-2), each with a reason; a waiver that excuses nothing,
including one for what a budget already takes, is refused. A CG-5 waiver also names the
input ports it lets into the enable and states the enable's total depth,
enable_ngd: the latest port's arrival (its <module>.ngd.json, else
CCV_NGD_BUDGET - CCV_NGD_PORT) plus the mapped cone. It is refused when an
unnamed input reaches the enable, when the total is over CCV_NGD_CG_EN, or
when it states less than measured (OI-58, OI-59): CG-2 times the cone alone,
which is exact only where no input reaches it. A waiver carries its
threshold and fails again past it (Daniel; OA's response OI-66): a CG-3
waiver states floor_pct and measured_pct by scenario, the floor no higher
than the measurement, and clears a gate only while its DCGE holds at the
floor, and may name one gate of its register by its enable (enable); an allowance waiver, for CG-1's registers written every cycle or
CG-4's ungated flops, states max_flops and measured_flops, and one flop more
fails. A waiver without its threshold is refused. A waiver of flops that
hold an interface lead signal is marked lead: true, and one of flops that
capture a credit-return pulse credit: true, any rule; their flops count
against the block's 2% (Daniel's rulings on RI-15 and RI-14, 2026-11-06). Last, the ratchet,
rtl/cg-ratchet.json, holds the modules written before the rule, and the
CG-5 and RST-1 findings that stood when those were made; it only shrinks: an
entry outside its baseline is refused, and so is one with nothing left to
excuse. A waiver takes effect with no ratchet edit: a ratchet entry whose
findings a waiver now takes is reported as superseded, not failed.
"""
import argparse
import collections
import concurrent.futures
import contextlib
import fcntl
import glob
import hashlib
import importlib.util
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
import threading
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUILD = os.path.join(ROOT, "build", "cg")


def keep_unit_build():
    """CCV_KEEP_UNIT_BUILD=1 keeps every unit's work directory (debugging);
    by default each is removed once its unit is measured (DA, 2026-11-09:
    a gate's build/cg reached 13-15 GB, and the disk filled mid-gate)."""
    return os.environ.get("CCV_KEEP_UNIT_BUILD", "") not in ("", "0")


def clean_unit_build(path):
    """Remove a measured unit's work directory, unless CCV_KEEP_UNIT_BUILD.
    Only once everything later read is in memory: a unit that failed keeps
    its directory, as the run stops or reports before this. The synthesis
    cache (build/synth-cache) is never touched."""
    if not keep_unit_build():
        shutil.rmtree(path, ignore_errors=True)
# Yosys, strict (tools/shim/yosys, OI-44): run alone, as under the gate.
SHIM = os.path.join(ROOT, "tools", "shim")
if SHIM not in os.environ.get("PATH", "").split(os.pathsep):
    os.environ["PATH"] = SHIM + os.pathsep + os.environ.get("PATH", "")
GENLIB = os.path.join(ROOT, "tools", "ngd.genlib")
SCENARIOS = ("idle", "medium", "high")
# A scenario shorter than this says little about an enable's quality.
MIN_CYCLES = 1000
WAIVERS = os.path.join(ROOT, "rtl", "cg-waivers.json")
RATCHET = os.path.join(ROOT, "rtl", "cg-ratchet.json")
# The modules that existed, non-compliant, when the rule was made
# (2026-10-16), ooe_confirm and ooe_rs then on OI's branch. Never add to
# this: a module written since meets the rule or carries waivers.
RATCHET_BASELINE = {"ooe_age", "ooe_decq", "ooe_freelist", "ooe_wake",
                    "ooe_confirm", "ooe_rs"}
# CG-5 and RST-1 (2026-10-18) are ratcheted per finding, not per module, so
# a module on this list is still held to CG-1 to CG-4: the findings that
# stood when the rules were made, as "<rule> <register or port>" in the
# ratchet's "findings", ooe_rat's then on OI's branch (b9c3a44). Never add
# to this.
FINDING_RULES = ("CG-5", "RST-1", "RST-2")
FINDINGS_BASELINE = {(m, k) for m, ks in {
    "ooe_age": ["CG-5 older_cq02h"],
    "ooe_confirm": ["CG-5 rep_cq02h", "RST-1 ooe_rst_r00h"],
    "ooe_decq": ["CG-5 st_cq02h", "RST-1 ooe_rst_r00h"],
    "ooe_freelist": ["CG-5 st_cq02h", "RST-1 ooe_rst_r00h"],
    "ooe_rat": ["CG-5 ckpt_cq02h", "CG-5 crat_cq02h", "CG-5 rat_cq02h", "RST-1 ooe_rst_r00h"],
    "ooe_rs": ["CG-5 code_cq02h", "CG-5 dep2", "CG-5 hm_cq02h", "CG-5 hr_cq02h", "CG-5 valid_cq02h", "RST-1 ooe_rst_r00h"],
    "ooe_wake": ["CG-5 iss_cq02h", "CG-5 st_cq02h", "RST-1 ooe_rst_r00h"],
}.items() for k in ks}
# Where design RTL lives, and what in it is not design: generated files,
# the top level (instances and nets only), the ctech views, lint fixtures.
# rtl/macro/ is the hard macros' behavioural views (AR's register rev 344):
# library cells, as the ctech views are, with no unit of their own; a unit
# reads one -lib, under "blackbox" (macro_files()).
DESIGN_SKIP = ("rtl/include/", "rtl/generated/", "rtl/top/", "rtl/ctech/",
               "rtl/lint/", "rtl/macro/")
ICG = "ccv_common_ctech_icg"
# An array's coded clock gate (Daniel, 2026-11-28; MACRO-4): the ICG's second
# home (CCV-L27). A unit names it under "blackbox", as it does the ICG, so it
# is one cell here: its enable is held as an ICG's (CG-2, CG-5), its DCGE to
# CCV_DCGE_ARRAY_MIN_PCT over the edges its macros need, with no 8-flop
# minimum, and every hard macro's clk must be one's gclk (MACRO-4).
ARRAY_CG = "ccv_common_array_cg"
ARRAY_CG_FILE = "rtl/clk/ccv_common_array_cg.sv"
# MACRO-4's shrink-only list: macro instances on a clock no array gate makes,
# as {"instances": {module: [instance, ...]}}.
ARRAY_RATCHET = os.path.join(ROOT, "rtl", "array-cg-ratchet.json")
# Those that stood when MACRO-4 was made (2026-11-28): DCU's tag register
# files (DI's dcu_btag). Never add to this.
ARRAY_BASELINE = {("dcu_btag", "g_rf[0].u_rf"), ("dcu_btag", "g_rf[1].u_rf")}
# The DFT pins (Daniel, 2026-11-28), by exact name: a macro wrapper's scan_en
# and an array gate's test_en, tied off at the block's top wrapper
# (params/bist.json, gen-top). The one exemption from CG-5 is by these names.
DFT_PINS = frozenset(("scan_en", "test_en"))
# The array metrics (report only; Daniel, 2026-11-28, is choosing what to
# enforce). C: an ICG's clock pin load over a macro's, from the ctech
# library where it gives both; neither view's library has a macro, so 0.1
# is a PLACEHOLDER until the target library's macros are in (Q-48).
ARRAY_C = 0.1
# Two enforcements were written for Daniel to choose from, each with its
# fixtures in the selftest: (a) a DCGE floor by fanout, ON (DA 2026-11-28,
# TI-615): a gate clocking k macros keeps floor(k) = 75 - 25 (k - 1) / 7
# percent for 1 <= k <= 8, CCV_DCGE_ARRAY_MIN_PCT (50) from 8 on; off, the
# flat 50; (b) a ceiling on a block's ungated array clock load, (gates +
# ungated macros) / macros, OFF: the ratio and A stay report only.
ENFORCE_ARRAY_FANOUT_FLOOR = True
ENFORCE_ARRAY_LOAD_RATIO = False
ARRAY_LOAD_RATIO_MAX = 0.5
# A repeater's control pulses and its flopped reset, by register name
# (rtl/phys/ccv_common_rpt.sv): counted against the hardening wrapper's
# CCV_CG_BUDGET_PCT, not the repeater's own allowance (Daniel, 2026-10-19).
# Its lead slice, lead_q, is not among them, but for a boundary stage's
# (DA tab rev 108, AR rev 289): an interface flop's lead slice, bnd_lead_q,
# is the capture the block's own budget held when the end had no flop, and
# counts against the wrapper's budget, so the block's (RPT_BOUNDARY).
RPT = "ccv_common_rpt"
# A register declared (* keep *) keeps its flops through synthesis: a copy
# made to part an output's flop from the module's own paths (check-ngd's
# NGD-7) is merged back into its original otherwise, as a real flow merges
# one not marked to be preserved. Every flow here and in check-ngd reads the
# RTL this way, so all count the same flops.
# read_slang reads a register array that is reset and then enabled as a
# memory, and memory_map's flops carry none of its attributes: a (* keep *)
# array (dcu_rarb's atk_q_cc06h, its copy atkk_q_cc06h) is mapped to flops
# here, before anything can merge them, and its flops kept.
KEEP_FLOPS = ["proc", "memory_collect a:keep", "select -set ccv_ff t:$*dff*",
              "memory_map t:$mem_v2 a:keep %i", "setattr -set keep 1 t:$*dff* @ccv_ff %d",
              "setattr -set keep 1 a:keep %ci1 t:$*dff* %i"]
# Synthesis to generic gates, the measurements' own ABC mapping after it
# (check-ngd's map to ngd.genlib, check-cg's enable depths). -noabc: from
# Yosys 0.38 synth ends in a full area-oriented abc where it ran abc -fast,
# and what that pass restructures (a carry chain rippled: a 9-bit add 14.0
# NGD where 0.33's flow read 9.82) the delay mapping after it cannot undo;
# without it 0.71 reads 9.82 again, a 16-bit compare 7.86 (0.33: 8.36).
# synth's own script, in three parts, for one change in its coarse part:
# memory -nordff. memory_dff merges a register into a memory's read port
# (an address flop, or the flop a read lands in), and memory_map then
# builds a new one with the enable folded into its D as a mux whose hold
# leg reads the original flop: an ungated copy of a gated register, which
# the RTL never had (dcu_bctl's qa_q_cc04h read at qh_q_cc04h, read_slang
# reading the reset-then-enabled array as a memory). Without it the read
# stays combinational and every flop is the RTL's.
SYNTH = "; ".join([
    "synth -flatten -noabc -top %s -run :coarse",
    "proc", "check", "flatten", "opt_expr", "check", "opt_clean",
    "opt -nodffe -nosdff", "fsm", "opt", "wreduce", "peepopt", "opt_clean",
    "alumacc", "share", "opt", "memory -nomap -nordff", "opt_clean",
    "synth -noabc -run fine:"])
RPT_CONTROL = ("valid_q", "wake_q", "credit_q", "stall_q", "rst_n_q")
RPT_BOUNDARY = ("bnd_lead_q",)

_spec = importlib.util.spec_from_file_location(
    "lint_rtl", os.path.join(ROOT, "tools", "lint-rtl.py"))
lint = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(lint)
_bspec = importlib.util.spec_from_file_location(
    "ccv_budget", os.path.join(ROOT, "tools", "ccv_budget.py"))
budget = importlib.util.module_from_spec(_bspec)
_bspec.loader.exec_module(budget)
_sspec = importlib.util.spec_from_file_location(
    "ccv_slang", os.path.join(ROOT, "tools", "ccv_slang.py"))
slang = importlib.util.module_from_spec(_sspec)
_sspec.loader.exec_module(slang)
_lspec = importlib.util.spec_from_file_location(
    "ccv_links", os.path.join(ROOT, "tools", "ccv_links.py"))
links = importlib.util.module_from_spec(_lspec)
_lspec.loader.exec_module(links)


def reg_is(name, reg):
    """Whether a netlist name is register `reg`: at any scope (a generate
    block, an instance), and any element of it if it is an array."""
    base = re.sub(r"(\[\d+\])+$", "", name)
    return base == reg or base.endswith("." + reg)


def param(name):
    for p in json.load(open(os.path.join(ROOT, "params", "ccv_params.json")))["params"]:
        if p["name"] == name:
            return p["value"]
    raise KeyError(name)


NGD_MAX = float(param("CCV_NGD_CG_EN"))
# An input with no architect's budget arrives where check-ngd assumes it
# does: the stage less the default port side (OI-58).
NGD_DEFAULT_ARRIVAL = float(param("CCV_NGD_BUDGET")) - float(param("CCV_NGD_PORT"))
# The rules a waiver may name, and what a CG-5 waiver must also carry
# (OI-59): the input ports it lets into an enable, and that enable's total
# depth, the latest port's arrival plus the cone, which must be within
# CCV_NGD_CG_EN.
WAIVER_RULES = ("CG-1", "CG-2", "CG-3", "CG-4", "CG-5", "RST-1", "RST-2")
WAIVER_KEYS = ("module", "rule", "target", "why", "by", "date")
CG5_WAIVER_KEYS = ("ports", "enable_ngd")
# A waiver carries its threshold, failing again past it (Daniel's decision,
# OA's response OI-66): a CG-3 waiver a DCGE floor per scenario, an
# allowance waiver -- CG-1's written every cycle, CG-4 -- a flop count. Each
# states what was measured when it was written, so a gain can tighten it.
CG3_WAIVER_KEYS = ("floor_pct", "measured_pct")
FLOPS_WAIVER_KEYS = ("max_flops", "measured_flops")
DCGE_MIN = float(param("CCV_DCGE_MIN_PCT"))
DCGE_ARRAY_MIN = float(param("CCV_DCGE_ARRAY_MIN_PCT"))
MIN_FLOPS = int(param("CCV_CG_MIN_FLOPS"))
BUDGET_PCT = float(param("CCV_CG_BUDGET_PCT"))
MODULE_FLOPS = int(param("CCV_CG_MODULE_FLOPS"))


# A child forked from this process starts its peak (ru_maxrss) at this
# process's size: Linux carries the resident set across exec. check-cg
# grew past 2 GB with full-size ooe_rob loaded (before the ROB split,
# OA-24), and eleven light units each
# read 2179 MiB, its size, not theirs (release gate, 2026-11-02). So every
# command runs under tools/rss-run.py, a small process, which reports the
# command's own peak. Empty only in the selftest's control.
RSS_RUN = [sys.executable, "-I", "-S", os.path.join(ROOT, "tools", "rss-run.py")]


# harness(): the netlist's JSON (argv[1]) with an output port cg_obs on the
# bits that argv[2] names, written to argv[3]; run as a child, so that this
# process never holds a large unit's whole JSON (MI-201).
ADD_OBS_PORT = """
import json, sys
d = json.load(open(sys.argv[1]))
o = json.load(open(sys.argv[2]))
m = d["modules"][o["module"]]
m["ports"]["cg_obs"] = {"direction": "output", "bits": o["bits"]}
m["netnames"]["cg_obs"] = {"hide_name": 0, "bits": o["bits"], "attributes": {}}
json.dump(d, open(sys.argv[3], "w"))
"""


# A simulation's wall-clock limit, in seconds (IN, 2026-12-16): after the
# disk filled, a fixture bench blocked on a futex for 3 hours and held the
# gate. Every bench scenario and harness replay runs under it, through
# tools/rss-run.py --limit; past it, the run fails with exit 124. The
# longest measured replay is minutes (ooe_rs: 94 s), so 30 minutes ends only
# a hang.
SIM_LIMIT = float(os.environ.get("CCV_CG_SIM_LIMIT", "1800"))


# A failed command names how it ended and the disk it left (WI-84, IN,
# 2026-12-17): a scoped gate's write_verilog of miu_rec_80 failed with an
# empty message (yosys -q), and nothing said the disk had filled. Under
# LOW_DISK_GB free, the note carries DISK_LOW_TEXT, which
# tools/disk-preflight.py's report reads in a section's log as the disk's.
LOW_DISK_GB = 1.0
DISK_LOW_TEXT = "disk nearly full when it failed"


def child_note(rc, free):
    """The line run() adds to a failed command's stderr: its exit or
    signal, and free bytes on build/'s disk."""
    if rc == 124:
        why = "exit 124, past its time limit"
    elif rc in (-9, 137):
        why = "SIGKILL (the memory killer, or a limit)"
    elif rc < 0:
        why = "signal %d" % -rc
    else:
        why = "exit %d" % rc
    note = "check-cg: the command ended with %s; %.1f GB free on build/'s disk" % (why, free / 1e9)
    if free < LOW_DISK_GB * 1e9:
        note += "; " + DISK_LOW_TEXT
    return note


def disk_free(path=None):
    path = path or (BUILD if os.path.isdir(BUILD) else ROOT)
    try:
        st = os.statvfs(path)
        return st.f_bavail * st.f_frsize
    except OSError:
        return -1


def run(cmd, cwd=ROOT, limit=None, **kw):
    """The command's CompletedProcess, as subprocess.run with its output
    captured; its peak memory, with its children's, goes to the unit this
    thread is measuring (as_unit). limit: seconds, past which the command's
    whole group is killed and it exits 124 (tools/rss-run.py --limit)."""
    if isinstance(cmd, str):
        cmd = ["/bin/sh", "-c", cmd]
    # Through tools/rss-run.py, so the peak is the command's own, not this
    # process's size carried across fork and exec (RSS_RUN says why).
    rfd, wfd = os.pipe()
    try:
        lim = ["--limit", "%g" % limit] if limit and RSS_RUN else []
        p = subprocess.Popen(RSS_RUN + lim + [str(wfd)] + list(cmd) if RSS_RUN else cmd, cwd=cwd,
                             stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
                             pass_fds=(wfd,), **kw)
    finally:
        os.close(wfd)
    got = {}

    def drain(k, f):
        got[k] = f.read()
        f.close()
    ts = [threading.Thread(target=drain, args=(k, f)) for k, f in
          (("out", p.stdout), ("err", p.stderr))]
    for t in ts:
        t.start()
    for t in ts:
        t.join()
    # wait4, not wait: its rusage is the peak of this child and its own.
    _, status, ru = os.wait4(p.pid, 0)
    p.returncode = os.waitstatus_to_exitcode(status)
    with os.fdopen(rfd) as f:
        told = f.read().strip()
    note_rss((int(told) if told else ru.ru_maxrss) << 10)
    err = got["err"]
    if p.returncode:
        err = err + ("" if not err or err.endswith("\n") else "\n") + child_note(p.returncode, disk_free()) + "\n"
    return subprocess.CompletedProcess(cmd, p.returncode, got["out"], err)


# == Heavy units, one at a time (DA, 2026-11-01) ===============================
# Built for GitHub's runners (4 cores, 16 GB, CCV_JOBS every core) when
# full-size ooe_rob, since split into four ooe_rob_w (OA-24), was measured: check-cg's and check-ngd's Yosys and ABC for it (about
# 6 GB each, OI-97) ran side by side and the runner was killed, logs and all
# (runs 538, 543, 544). Under CCV_HEAVY_SERIAL=1, which CI sets, a unit
# tools/heavy-units.json names is measured holding build/heavy-unit.lock, so
# no two heavy units run at once in either check or across the two, and
# (2026-11-02) no light unit beside a heavy one; light units share the lock
# and run CCV_JOBS at a time. Kept after the split as future-proofing (DA,
# 2026-11-02). The list cannot go stale
# silently: a unit it does not name whose one command peaks over its
# light_rss_max_mib fails the check while the lock is on.
HEAVY_FILE = os.path.join(ROOT, "tools", "heavy-units.json")
HEAVY_LOCK = os.path.join(ROOT, "build", "heavy-unit.lock")
_HEAVY = json.load(open(HEAVY_FILE))
HEAVY = set(_HEAVY["units"])
LIGHT_RSS_MAX = int(_HEAVY["light_rss_max_mib"]) << 20

# The unit size cap (Daniel, 2026-12-16): a unit's netlist, flattened at its
# parameters in SYNTH's generic cells (gates, flops and macro shells alike,
# the netlist every check of the unit starts from), holds at most
# UNIT_CELLS_MAX cells, and one past UNIT_CELLS_WARN is named in the report.
# Verilator's memory for a unit's netlist harness grows with its cells,
# about 6.6 KB a gate (IN-69): miu_rec_80's 1,232,225 cells took 7.7 GB to
# verilate, over half the container's 15 GB, and no Verilator option or
# coarser netlist cut it (IN, 2026-12-16). The cap puts a unit's size on
# its owners, as a design rule, before it is the gate's memory problem. A
# unit over it is not measured: the check stops before its harness, and
# check-ngd before its mapping, so the run that fails it does not also
# exhaust the container. It has no waiver: split the unit.
#
# The size ratchet (Daniel, 2026-12-17), rtl/size-ratchet.json, holds the
# units that stood over the cap when it was made, each at its cells then:
# a listed unit is measured as before while it holds no more cells than its
# entry, and failed unmeasured past it. The list only shrinks: an entry not
# in SIZE_BASELINE, or above its baseline, is refused, and so is an entry
# for a unit now within the cap or no longer a unit (remove it). Never add
# to SIZE_BASELINE.
UNIT_CELLS_MAX = 300000
UNIT_CELLS_WARN = 240000
SIZE_RATCHET = os.path.join(ROOT, "rtl", "size-ratchet.json")
SIZE_BASELINE = {"miu_rec_80": 1232225}
_CELL_KEY = b'"type": "'


def net_cells(path, chunk=1 << 24):
    """The cells of a flattened Yosys JSON netlist, counted in its bytes, not
    parsed: a netlist past the cap is GBs of Python objects parsed. Every
    cell carries one "type" key, and write_json writes that key nowhere
    else (a string holding it would have its quotes escaped); the selftest
    holds the count to the parsed netlist's."""
    n, tail = 0, b""
    with open(path, "rb") as fh:
        while True:
            got = fh.read(chunk)
            if not got:
                return n
            buf = tail + got
            n += buf.count(_CELL_KEY)
            # A key cut at the read's end is counted whole in the next; the
            # bytes carried over are one short of a key, so none counts twice.
            tail = buf[-(len(_CELL_KEY) - 1):]


def size_ratchet(path=None):
    """rtl/size-ratchet.json's entries, {unit: cells}."""
    path = SIZE_RATCHET if path is None else path
    return dict(load(path, "units"))


def size_fail(name, cells, cap=None, ratchet=None):
    """The failure for a unit of `cells` cells over the cap, or None: a unit
    on the size ratchet passes at no more cells than its entry."""
    cap = UNIT_CELLS_MAX if cap is None else cap
    if cells <= cap:
        return None
    held = (size_ratchet() if ratchet is None else ratchet).get(name)
    if held is not None and cells <= held:
        return None
    if held is not None:
        return ("%d cells, over the unit size cap of %d and past its size ratchet entry, %d "
                "(rtl/size-ratchet.json, which only shrinks): not measured; split the unit"
                % (cells, cap, held))
    return ("%d cells, over the unit size cap of %d (Daniel, 2026-12-16): not measured; "
            "split the unit (docs/rtl-coding-style.md, Unit size)" % (cells, cap))


def size_ratchet_check(sizes, names, ratchet=None, baseline=None, cap=None):
    """The size ratchet's own claims, on a whole run: `sizes` {unit: cells}
    measured, `names` every unit. Returns (failures, report lines)."""
    ratchet = size_ratchet() if ratchet is None else ratchet
    baseline = SIZE_BASELINE if baseline is None else baseline
    cap = UNIT_CELLS_MAX if cap is None else cap
    fails, lines, rel = [], [], os.path.relpath(SIZE_RATCHET, ROOT)
    for u, held in sorted(ratchet.items()):
        if u not in baseline:
            fails.append("size ratchet: %s was not over the cap when the ratchet was made "
                         "(Daniel, 2026-12-17); the list only shrinks" % u)
        elif held > baseline[u]:
            fails.append("size ratchet: %s's entry, %d cells, is above its baseline, %d; "
                         "the list only shrinks" % (u, held, baseline[u]))
        elif u not in names:
            fails.append("size ratchet: %s is no longer a unit: remove it from %s" % (u, rel))
        elif u in sizes and sizes[u] <= cap:
            fails.append("size ratchet: %s, %d cells, is within the cap now: remove it from %s"
                         % (u, sizes[u], rel))
        elif u in sizes and sizes[u] <= held:
            lines.append("size ratchet: %s %d cells, over the cap, held at %d (Daniel, "
                         "2026-12-17); split it%s" % (u, sizes[u], held,
                                                     "; its entry may come down to %d" % sizes[u]
                                                     if sizes[u] < held else ""))
    return fails, lines


def size_lines(sizes, warn=None, cap=None):
    """The report's line on unit sizes: {unit: cells} -> lines."""
    warn = UNIT_CELLS_WARN if warn is None else warn
    cap = UNIT_CELLS_MAX if cap is None else cap
    if not sizes:
        return []
    top = max(sizes, key=sizes.get)
    near = sorted((u for u, n in sizes.items() if warn < n <= cap), key=lambda u: -sizes[u])
    over = sorted((u for u, n in sizes.items() if n > cap), key=lambda u: -sizes[u])
    out = ["unit size: at most %d cells a unit, warned past %d (Daniel, 2026-12-16); "
           "largest %s, %d" % (cap, warn, top, sizes[top])]
    if near:
        out.append("unit size WARNING: %s past %d cells, within %d: split before the cap"
                   % (", ".join("%s %d" % (u, sizes[u]) for u in near), warn, cap))
    if over:
        out.append("unit size: %s over the cap" % ", ".join("%s %d" % (u, sizes[u]) for u in over))
    return out
_TLS = threading.local()
PEAK = {}
_PEAK_MU = threading.Lock()
# Wall time per unit and time spent waiting for the heavy lock (report-only,
# 2026-11-03): where the gate's minutes go, for retuning after the ROB
# split (OA-24).
UNIT_TIME = collections.Counter()
LOCK_WAIT = collections.Counter()


def heavy_serial():
    """On by default, locally as on CI (DA, 2026-11-02); CCV_HEAVY_SERIAL=0
    turns it off for one run."""
    return os.environ.get("CCV_HEAVY_SERIAL", "1") != "0"


def note_rss(nbytes):
    unit = getattr(_TLS, "unit", None)
    if unit is not None:
        with _PEAK_MU:
            PEAK[unit] = max(PEAK.get(unit, 0), nbytes)


@contextlib.contextmanager
def as_unit(name, heavy=None, lock=None):
    """This thread's commands count toward `name`'s peak. With the lock on,
    a heavy unit runs alone: it holds the lock exclusive and every other
    unit holds it shared, so no light unit runs beside a heavy one either
    (full-size ooe_rob's Yosys and its ABC child were 10.7 GB together, which
    three light units beside would push past a 16 GB runner; trial,
    2026-11-02). A turnstile (the lock's .gate), taken before the lock and
    let go once it is held, keeps a waiting heavy unit from starving behind
    a stream of light ones. One fd per hold, taken once per thread: flock is
    per open file, so a nested hold on a second fd would wait on itself."""
    heavy = HEAVY if heavy is None else heavy
    prev, held = getattr(_TLS, "unit", None), getattr(_TLS, "held", False)
    prev_alone = getattr(_TLS, "alone", False)
    timing = not getattr(_TLS, "timing", False)
    lk = None
    excl = False
    _TLS.unit = name
    t0 = t1 = time.monotonic()
    if timing:
        _TLS.timing = True
    try:
        if heavy_serial() and not held:
            lock = lock or HEAVY_LOCK
            os.makedirs(os.path.dirname(lock), exist_ok=True)
            with open(lock + ".gate", "w") as gate:
                fcntl.flock(gate, fcntl.LOCK_EX)
                lk = open(lock, "w")
                excl = name in heavy
                fcntl.flock(lk, fcntl.LOCK_EX if excl else fcntl.LOCK_SH)
            _TLS.held = True
            _TLS.alone = excl
            t1 = time.monotonic()
            w0 = time.time()
        yield
    finally:
        if lk:
            _TLS.held = False
            _TLS.alone = prev_alone
            # A heavy unit's exclusive hold, for gate-apart's check that no
            # off_heavy section ran beside it (MI-199): written before the
            # lock goes, so a hold never ends after its section's starts.
            if excl and os.environ.get("CCV_HEAVY_SPANS"):
                with open(os.environ["CCV_HEAVY_SPANS"], "a") as f:
                    f.write("unit:%s %.6f %.6f\n" % (name, w0, time.time()))
            lk.close()
        if timing:
            _TLS.timing = False
            with _PEAK_MU:
                UNIT_TIME[name] += time.monotonic() - t1
                LOCK_WAIT[name] += t1 - t0
        _TLS.unit = prev


# g++'s memory per byte of the largest generated C++ file it compiles, with
# margin (IN, 2026-12-20): ooe_decq_pay_fill's harness, its largest file
# 9.75 MB, peaked at 4952 MiB at -j1 (about 510x); RI-10's 19 MB rcu file took
# g++ past 13.6 GB at -O0 (over 715x). At -j4 on 15 GB free, four of
# ooe_decq_pay_fill's 9 MB files were killed for memory, alone and in the gate,
# twice. clang++ built the same harness in 735 MiB, and RI-10's in 610 MiB, so
# a clang++ build stays at light_rss_max_mib a job.
GXX_BYTES_PER_SRC_BYTE = 1000


def cxx_job_mem(hd, cxx="g++"):
    """The memory one parallel C++ job of the harness in `hd` may take: the
    light limit, or for g++ GXX_BYTES_PER_SRC_BYTE times its largest .cpp,
    whichever is more."""
    if cxx != "g++":
        return LIGHT_RSS_MAX
    try:
        big = max((os.path.getsize(os.path.join(hd, f)) for f in os.listdir(hd)
                   if f.endswith(".cpp")), default=0)
    except OSError:
        big = 0
    return max(LIGHT_RSS_MAX, GXX_BYTES_PER_SRC_BYTE * big)


def build_jobs(avail=None, per_job=None):
    """Parallel C++ jobs for a replay harness's build: jobs() while this
    thread's unit holds the heavy lock exclusive, so nothing runs beside it,
    else 1, as every other unit shares the cores with jobs() - 1 more. Capped
    at one job per `per_job` of MemAvailable (cxx_job_mem: the light limit,
    the most one light unit's command may take, or more for g++ on a large
    file; IN, task 29: ooe_rs's harness, 74 files, took 227 s of g++ at -j1
    and 73 s at -j4, its tree peaking at 3242 MiB; the heavy units ran one
    core of four for most of check-cg's wall time)."""
    if not getattr(_TLS, "alone", False):
        return 1
    per_job = max(LIGHT_RSS_MAX, per_job or 0)
    if avail is None:
        try:
            avail = next(int(l.split()[1]) << 10 for l in open("/proc/meminfo")
                         if l.startswith("MemAvailable:"))
        except (OSError, StopIteration, ValueError):
            return 1
    return max(1, min(jobs(), avail // per_job))


def time_lines(top=6):
    """Report-only: the slowest units by wall time, and the time units
    spent waiting for the heavy lock."""
    if not UNIT_TIME:
        return []
    slow = ", ".join("%s %ds" % (u, t) for u, t in UNIT_TIME.most_common(top))
    wait = sum(LOCK_WAIT.values())
    most = LOCK_WAIT.most_common(1)[0] if wait >= 1 else None
    return ["unit wall time (report-only): %s; %d unit(s) in all, %ds summed" %
            (slow, len(UNIT_TIME), sum(UNIT_TIME.values())),
            "heavy-lock wait (report-only): %ds summed%s" %
            (wait, ", most %s %ds" % most if most else "")]


# Longest first (DA, 2026-11-03): each check queues its light units by the
# wall time the last clean gate took on each, slowest first, so the gate's
# tail is never one long unit started late (at c5ae668, ooe_rename's 2673 s
# in check-ngd set the critical path). Heavy units still go first. The record
# lives in $CCV_LOGDIR (outside build/, which every push clears) and only a
# clean gate writes it (CCV_CLEAN_GATE=1, from tools/verify.sh): a cached
# run's times are cache hits, not work. A unit the record lacks counts as the
# slowest, so a new unit is never the one started last. No record (CI, a
# fresh container): the units' own order.
def times_file(tool):
    d = os.environ.get("CCV_LOGDIR") or os.path.expanduser("~/ccv-logs")
    return os.path.join(d, "unit-times", tool + ".json")


def last_times(tool):
    try:
        with open(times_file(tool)) as f:
            return {str(k): float(v) for k, v in json.load(f)["units"].items()}
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        return {}


def save_times(tool):
    """This run's unit times over the last record, on a clean gate only."""
    if os.environ.get("CCV_CLEAN_GATE") != "1" or not UNIT_TIME:
        return False
    rec = last_times(tool)
    rec.update({u: round(t, 1) for u, t in UNIT_TIME.items()})
    path = times_file(tool)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = "%s.%d.tmp" % (path, os.getpid())
    with open(tmp, "w") as f:
        json.dump({"tool": tool, "units": rec}, f, indent=1, sort_keys=True)
    os.replace(tmp, path)
    return True


def longest_first(units, times):
    """units, slowest first by `times`; unknown units first, ties in order."""
    if not times:
        return list(units)
    return sorted(units, key=lambda u: -times.get(u.name, float("inf")))


def unit_task(name, fn):
    """fn, run as as_unit(name), for a pool."""
    def task(*a, **kw):
        with as_unit(name):
            return fn(*a, **kw)
    return task


def heavy_check(tool, heavy=None, limit=None, peak=None):
    """(the report line, the failures): with the lock on, every unit over
    the light limit must be on the list."""
    heavy = HEAVY if heavy is None else heavy
    limit = LIGHT_RSS_MAX if limit is None else limit
    peak = PEAK if peak is None else peak
    if not heavy_serial():
        return [], []
    light = {u: b for u, b in peak.items() if u not in heavy}
    over = sorted(u for u, b in light.items() if b > limit)
    top = max(light, key=light.get) if light else None
    line = ("heavy units one at a time (CCV_HEAVY_SERIAL): %s; every other unit's commands "
            "within %d MiB%s" % (", ".join("%s %d MiB" % (u, peak[u] >> 20) for u in sorted(heavy)
                                           if u in peak) or "none measured",
                                 limit >> 20,
                                 " (largest %s, %d MiB)" % (top, light[top] >> 20) if top else ""))
    fails = ["unit %s peaked at %d MiB, over the light limit %d MiB, and is not in "
             "tools/heavy-units.json: name it there, or it may run beside a heavy unit and "
             "exhaust a GitHub runner" % (u, light[u] >> 20, limit >> 20) for u in over]
    return [line], fails


# A Yosys netlist, once per gate: check-cg and check-ngd synthesise each
# shared unit with the same script, and a big one takes minutes. The key is
# everything the run reads -- the script, whitespace aside, the files it
# names, every file in its -I directories, the strict shim and the Yosys
# version -- so a hit is the netlist the run would write. verify.sh clears
# the cache before its sections, so the gate synthesises everything itself.
SYNTH_CACHE = os.path.join(ROOT, "build", "synth-cache")
_YOSYS_VERSION = []


# Each way a Yosys read names an include directory, for the cache key's
# selftest (20b): read_verilog's, and read_slang's four.
READ_FORMS = ["read_verilog -sv -Iinc", "read_slang -I inc",
              "read_slang --include-directory inc", "read_slang --include-directory=inc",
              "read_slang +incdir+inc"]


def synth_key(cmds, root, version, shim=None):
    """The cache key of Yosys `cmds` run in `root`: the script, Yosys's
    version, and every file it reads (named on it, or in an -I directory),
    each by its path relative to `root` and its content. Relative, so the
    same tree keys the same in any checkout, container or CI runner, and a
    cache made in one hits in the others (DI-152; TI's release cache); a
    path outside `root` keys by its absolute name."""
    h = hashlib.sha256()
    h.update(("\n".join(" ".join(c.split()) for c in cmds) + "\n" + version).encode())
    paths = set()
    if shim:
        paths.add(shim)

    def add_dir(d):
        d = os.path.join(root, d)
        if os.path.isdir(d):
            paths.update(os.path.join(d, f) for f in os.listdir(d)
                         if os.path.isfile(os.path.join(d, f)))

    for c in cmds:
        # A command string may hold several Yosys commands: ccv_slang's read
        # ends its file list at "; " before its guard, so a file token ends
        # at a semicolon too (else the read's last file was left out).
        ts = [t for t in re.split(r"[\s;]+", c) if t]
        for i, t in enumerate(ts):
            nxt = ts[i + 1] if i + 1 < len(ts) else ""
            # An include or library directory, in each spelling read_verilog
            # (-I<dir>) and read_slang (-I <dir>, --include-directory[=]<dir>,
            # +incdir+<dir>[+<dir>], -y/--libdir <dir>) take: every file in it.
            if t.startswith("-I") and len(t) > 2:
                add_dir(t[2:])
            elif t in ("-I", "--include-directory", "--isystem", "-y", "--libdir"):
                add_dir(nxt)
            elif t.startswith(("--include-directory=", "--isystem=", "--libdir=")):
                add_dir(t.split("=", 1)[1])
            elif t.startswith("+incdir+"):
                for d in t[len("+incdir+"):].split("+"):
                    if d:
                        add_dir(d)
            elif os.path.isfile(os.path.join(root, t)):
                paths.add(os.path.join(root, t))
            elif t.startswith(("--libfile=", "-v=")) and os.path.isfile(
                    os.path.join(root, t.split("=", 1)[1])):
                paths.add(os.path.join(root, t.split("=", 1)[1]))
    for f in sorted(paths):
        r = os.path.relpath(f, root)
        h.update((f if r.startswith("..") else r).encode() + b"\0")
        with open(f, "rb") as fh:
            h.update(hashlib.sha256(fh.read()).digest())
    return h.hexdigest()


def whole_json(path):
    """Whether `path` holds a whole JSON object: not empty, and starting
    with { and ending with } (DI-237: a zero-byte entry was served as a hit,
    and stamp_params died on it). Reads only its two ends."""
    try:
        with open(path, "rb") as fh:
            head = fh.read(64).lstrip()
            fh.seek(0, os.SEEK_END)
            n = fh.tell()
            fh.seek(max(0, n - 64))
            tail = fh.read().rstrip()
    except OSError:
        return False
    return head[:1] == b"{" and tail[-1:] == b"}"


def yosys_json(cmds, out):
    """Yosys `cmds`, then write_json `out`; from the cache if this script on
    these files has run before. One run per key at a time, so a second
    caller waits for the first's netlist instead of making its own. Returns
    the CompletedProcess of the run (returncode 0 for a hit)."""
    if not _YOSYS_VERSION:
        _YOSYS_VERSION.append(run(["yosys", "-V"]).stdout.strip())
    os.makedirs(SYNTH_CACHE, exist_ok=True)
    hit = os.path.join(SYNTH_CACHE, synth_key(cmds, ROOT, _YOSYS_VERSION[0],
                                              shutil.which("yosys")) + ".json")
    with open(hit + ".lock", "w") as lk:
        fcntl.flock(lk, fcntl.LOCK_EX)
        # An entry that is not a whole netlist is a miss, and goes (DI-237).
        if os.path.exists(hit) and not whole_json(hit):
            sys.stderr.write("check-cg: synthesis cache: %s is empty or cut short; "
                             "synthesising again\n" % os.path.basename(hit))
            os.remove(hit)
        if not os.path.exists(hit):
            r = run(["yosys", "-q", "-p", "; ".join(list(cmds) + ["write_json %s" % out])])
            if r.returncode:
                return r
            # Yosys's write_json does not check its writes: on a full disk it
            # exits 0 with an empty or cut-short file. Never cache one.
            if not whole_json(out):
                return subprocess.CompletedProcess(
                    r.args, 1, r.stdout, r.stderr + "\nyosys exited 0, but its netlist %s "
                    "is empty or cut short (a full disk?); not cached\n" % out)
            shutil.copyfile(out, hit + ".tmp")
            os.replace(hit + ".tmp", hit)
            return r
    shutil.copyfile(hit, out)
    # A hit is a use: tools/cache-fetch.py --prune drops the least recently
    # used entries first, by this time, not the filesystem's access time.
    try:
        os.utime(hit)
    except OSError:
        pass
    return subprocess.CompletedProcess([], 0, "", "")


def unit_read(module, files, blackbox=(), params=None, defines=()):
    """A unit's read (ccv_slang): its files whole, `blackbox` (files read for
    their ports, library cells and leaves) as shells, `module` elaborated at
    `params`, its assertions removed, its (* keep *) flops kept."""
    files = ["rtl/ccv_assert_pkg.sv"] + list(files)
    return [slang.read_cmd(files, module, params, defines, slang.shells(files, blackbox)),
            "hierarchy -top %s" % module, "chformal -remove"] + KEEP_FLOPS


def stamp_params(jf, top, files, blackbox=(), params=None, defines=()):
    """Write into netlist `jf` its top's parameter values, as read_verilog's
    netlists carried them (parameter_default_values), from a probe
    (ccv_slang.probe): unit_key and every key here read them there."""
    pj = jf + ".probe.json"
    r = yosys_json(slang.probe(top, ["rtl/ccv_assert_pkg.sv"] + list(files), params, defines,
                               blackbox), pj)
    if r.returncode:
        return r
    pv = slang.probe_params(json.load(open(pj)))
    os.remove(pj)
    d = json.load(open(jf))
    d["modules"][top]["parameter_default_values"] = pv
    with open(jf + ".tmp", "w") as f:
        json.dump(d, f)
    os.replace(jf + ".tmp", jf)
    return r


def unit_json(module, files, blackbox, params, defines, cmds, jf):
    """unit_read, then `cmds`, as netlist `jf` with its top's parameters."""
    r = yosys_json(unit_read(module, files, blackbox, params, defines) + list(cmds), jf)
    if r.returncode:
        return r
    return stamp_params(jf, module, files, blackbox, params, defines)


def jobs():
    """CCV_JOBS at a time, as the gate runs its sections; every core if unset."""
    n = os.environ.get("CCV_JOBS", "")
    return max(1, int(n)) if n.isdigit() else (os.cpu_count() or 1)


def measured(units, measure, pool=None, also=None, heavy=None, times=None):
    """Each unit measured, jobs() at a time (the work is Yosys, Verilator and
    the benches, each in the unit's own directory), handed back in order as it
    is done, so the report reads as a serial run's. A unit that raises raises
    here, in its turn. `also(pool, u)`, if given, queues more of a unit's work
    right behind its measurement, on the same pool. `times` (unit -> s, the
    last clean gate's, last_times) queues the light units slowest first."""
    own = pool is None
    pool = pool or concurrent.futures.ThreadPoolExecutor(jobs())
    try:
        units = list(units)
        fut = {}
        # Heavy units are queued first (2026-11-03): one that reaches the
        # lock while a long light unit runs waits for it, and the turnstile
        # stops every other thread behind it meanwhile; at 4e7186f that was
        # 12642 s of summed waiting in check-cg and 7009 s in check-ngd.
        # Run first, a heavy unit only ever waits for the other check's.
        heavy = HEAVY if heavy is None else heavy
        first = [u for u in units if heavy_serial() and u.name in heavy]
        rest = longest_first([u for u in units if u not in first], times)
        for u in first + rest:
            fut[id(u)] = pool.submit(unit_task(u.name, measure), u)
            if also:
                also(pool, u)
        for u in units:
            fut[id(u)].result()
            yield u
    finally:
        if own:
            pool.shutdown(cancel_futures=True)


# == CG-1: the form, from the source ==========================================

TOK_RE = re.compile(r"\s*(`?[A-Za-z_][\w$]*|\d+'[sS]?[bBoOdDhH][0-9a-fA-FxXzZ_?]+|"
                    r"'[01xXzZ]|\d[\d_]*|<=|==|!=|===|!==|&&|\|\||<<|>>|>=|"
                    r"\+:|-:|::|.)", re.S)


def tokens(text):
    out = []
    for m in TOK_RE.finditer(text):
        t = m.group(1)
        if not t.isspace():
            out.append(t)
    return out


class Parser:
    """The statement subset an always_ff body is written in: begin/end,
    if/else, for, case, assignments and macro calls. Anything it cannot read
    is an assignment-shaped statement, which CG-1 then reports: unreadable
    is never compliant."""

    def __init__(self, toks):
        self.t, self.i = toks, 0

    def peek(self, k=0):
        j = self.i + k
        return self.t[j] if j < len(self.t) else None

    def take(self):
        tok = self.peek()
        self.i += 1
        return tok

    def group(self):
        """The text of a parenthesised group starting at the current '('."""
        assert self.take() == "("
        depth, out = 1, []
        while self.peek() is not None:
            tok = self.take()
            if tok == "(":
                depth += 1
            elif tok == ")":
                depth -= 1
                if depth == 0:
                    break
            out.append(tok)
        return " ".join(out)

    def stmt(self):
        tok = self.peek()
        if tok is None:
            return ("empty",)
        if tok in ("unique", "priority", "unique0"):
            self.take()
            return self.stmt()
        if tok == "begin":
            self.take()
            if self.peek() == ":":
                self.take(); self.take()
            body = []
            while self.peek() not in (None, "end"):
                body.append(self.stmt())
            self.take()
            if self.peek() == ":":
                self.take(); self.take()
            return ("block", body)
        if tok == "if":
            self.take()
            cond = self.group() if self.peek() == "(" else ""
            then = self.stmt()
            other = None
            if self.peek() == "else":
                self.take()
                other = self.stmt()
            return ("if", cond, then, other)
        if tok == "for":
            self.take()
            if self.peek() == "(":
                self.group()
            return ("for", self.stmt())
        if tok in ("case", "casez", "casex"):
            self.take()
            depth, regs = 1, set()
            start = self.i
            while self.peek() is not None and depth:
                t = self.take()
                if t in ("case", "casez", "casex"):
                    depth += 1
                elif t == "endcase":
                    depth -= 1
            regs = assigned(self.t[start:self.i])
            return ("case", regs)
        if tok.startswith("`"):
            self.take()
            if self.peek() == "(":
                self.group()
            if self.peek() == ";":
                self.take()
            return ("macro",)
        if tok == ";":
            self.take()
            return ("empty",)
        start, depth = self.i, 0
        while self.peek() is not None:
            t = self.take()
            if t in ("(", "[", "{"):
                depth += 1
            elif t in (")", "]", "}"):
                depth -= 1
            elif t == ";" and depth <= 0:
                break
        return ("assign", assigned(self.t[start:self.i]))


def assigned(toks):
    """Registers a token run assigns with `<=`: in each statement (split at
    `;` outside brackets), the target of its first `<=` outside brackets, a
    name with any selects and fields, or every name of a `{...}` target.
    A `<=` inside an expression is a comparison, not an assignment."""
    regs, seg, depth = set(), [], 0
    ident = re.compile(r"[A-Za-z_]\w*$")
    for t in toks + [";"]:
        if t in ("(", "[", "{"):
            depth += 1
        elif t in (")", "]", "}"):
            depth -= 1
        if t == ";" and depth <= 0:
            depth = 0
            k = next((n for n, (x, d) in enumerate(seg) if x == "<=" and d == 0), None)
            if k is not None:
                j = k - 1
                while j >= 0:
                    x, d0 = seg[j]
                    if x == "]":                        # a select: skip it
                        while j >= 0 and not (seg[j][0] == "[" and seg[j][1] == d0):
                            j -= 1
                        j -= 1
                    elif x == "}":                      # a concatenation
                        e = j
                        while j >= 0 and not (seg[j][0] == "{" and seg[j][1] == d0):
                            j -= 1
                        regs |= {y for y, _ in seg[j:e] if ident.match(y)}
                        break
                    elif ident.match(x) and j >= 1 and seg[j - 1][0] == ".":
                        j -= 2                          # a field: its struct
                    else:
                        if ident.match(x):
                            regs.add(x)
                        break
            seg = []
            continue
        # A bracket's own depth is the depth outside it.
        seg.append((t, depth - (1 if t in ("(", "[", "{") else 0)))
    return regs


def regs_of(node):
    kind = node[0]
    if kind == "assign" or kind == "case":
        return set(node[1])
    if kind == "block":
        out = set()
        for s in node[1]:
            out |= regs_of(s)
        return out
    if kind == "if":
        out = regs_of(node[2])
        if node[3] is not None:
            out |= regs_of(node[3])
        return out
    if kind == "for":
        return regs_of(node[1])
    return set()


NAMED_RE = re.compile(r"^[!~]?\s*[A-Za-z_]\w*(\s*\[[^\[\]]*\])*(\s*\.\s*\w+)*$")
RESET_RE = re.compile(r"`CCV_RST|\b(rst\w*|\w*_rst(_\w*)?|reset\w*)\b")


# An enable's name: <what>_en, then a stage tag and _n or _b if it has them
# (docs/rtl-coding-style.md, "Net naming").
EN_NAME_RE = re.compile(r"^[a-z]\w*_en(_[a-z][a-z]\d{2}[lh])?(_[nb])?$")


def named(cond):
    return bool(NAMED_RE.match(cond.replace(" ", "")))


def enable_name(cond):
    return re.match(r"[A-Za-z_]\w*", cond.replace(" ", "").lstrip("!~")).group(0)


def nonreset(node, out):
    """Each statement of the non-reset part must be an enable `if`."""
    kind = node[0]
    if kind == "block":
        for s in node[1]:
            nonreset(s, out)
    elif kind == "for":
        nonreset(node[1], out)
    elif kind == "if":
        _, cond, _, other = node
        if other is not None:
            out.append(("an enable `if` has an `else`, so the register "
                        "is written on both paths", regs_of(node)))
        elif not named(cond):
            out.append(("the enable is an expression (%s), not a named signal"
                        % cond.replace(" ", ""), regs_of(node)))
        elif not EN_NAME_RE.match(enable_name(cond)):
            out.append(("the enable %s is not named <what>_en[_<stage>][_n|_b]"
                        % enable_name(cond), regs_of(node)))
    elif kind in ("assign", "case"):
        if node[1]:
            out.append(("written every cycle, under no enable", set(node[1])))


def form_findings(text, first=1):
    """(line, why, registers) for each CG-1 violation in comment-stripped
    module text that starts on line `first` of its file."""
    out = []
    for kind, _, body, line, _ in lint.always_blocks(text):
        line += first - 1
        if kind != "ff":
            continue
        toks = tokens(body)
        # Past the event control.
        i = 0
        if toks and toks[0] == "@":
            i = 1
            if i < len(toks) and toks[i] == "(":
                depth = 0
                while i < len(toks):
                    if toks[i] == "(":
                        depth += 1
                    elif toks[i] == ")":
                        depth -= 1
                        if depth == 0:
                            i += 1
                            break
                    i += 1
        p = Parser(toks[i:])
        top = p.stmt()
        items = [s for s in top[1] if s[0] not in ("macro", "empty")] \
            if top[0] == "block" else [top]
        bad = []
        if len(items) == 1 and items[0][0] == "if" and RESET_RE.search(items[0][1]):
            if items[0][3] is not None:
                nonreset(items[0][3], bad)
        else:
            for s in items:
                nonreset(s, bad)
        for why, regs in bad:
            out.append((line, why, sorted(regs)))
    return out


def module_regs(text):
    """Every register an always_ff in the module text assigns."""
    out = set()
    for kind, _, body, _, _ in lint.always_blocks(text):
        if kind == "ff":
            out |= assigned(tokens(body))
    return out


def design_modules():
    """{module: (rel path, comment-stripped text, first line)} for every design module
    with an always_ff, less what is not silicon: checkers (CCV_CHECK only)
    and ctech cells."""
    _, by_letter = lint.load_blocks()
    blocknames = {b["name"] for b in by_letter.values()}
    out = {}
    for path in sorted(glob.glob(os.path.join(ROOT, "rtl", "**", "*.sv"), recursive=True)):
        rel = os.path.relpath(path, ROOT)
        if rel.startswith(DESIGN_SKIP):
            continue
        src = lint.strip_comments(open(path).read())
        for s, e, name, first in lint.module_spans(src):
            text = src[s:e]
            if not re.search(r"\balways_ff\b", text):
                continue
            if lint.classify(name, blocknames).typ in ("chk", "ctech"):
                continue
            out[name] = (rel, text, first)
    return out


# == The netlist ===============================================================

# The flop cells this covers, each spelled out: an asynchronous reset or a
# latch matches none of them and stops the run.
FLOP_RE = re.compile(r"^\$_(?:(DFF)_([NP])()()|(DFFE)_([NP][NP])()()|(SDFF)_([NP][NP])([01])()|"
                     r"(SDFFE|SDFFCE)_([NP][NP])([01])([NP]))_$")
GATES = {
    "$_BUF_": ("A",), "$_NOT_": ("A",),
    "$_AND_": ("A", "B"), "$_NAND_": ("A", "B"), "$_OR_": ("A", "B"),
    "$_NOR_": ("A", "B"), "$_XOR_": ("A", "B"), "$_XNOR_": ("A", "B"),
    "$_ANDNOT_": ("A", "B"), "$_ORNOT_": ("A", "B"),
    "$_MUX_": ("A", "B", "S"), "$_NMUX_": ("A", "B", "S"),
    "$_AOI3_": ("A", "B", "C"), "$_OAI3_": ("A", "B", "C"),
    "$_AOI4_": ("A", "B", "C", "D"), "$_OAI4_": ("A", "B", "C", "D"),
}
FUNC = {
    "$_BUF_": lambda a: a, "$_NOT_": lambda a: 1 - a,
    "$_AND_": lambda a, b: a & b, "$_NAND_": lambda a, b: 1 - (a & b),
    "$_OR_": lambda a, b: a | b, "$_NOR_": lambda a, b: 1 - (a | b),
    "$_XOR_": lambda a, b: a ^ b, "$_XNOR_": lambda a, b: 1 - (a ^ b),
    "$_ANDNOT_": lambda a, b: a & (1 - b), "$_ORNOT_": lambda a, b: a | (1 - b),
    "$_MUX_": lambda a, b, s: b if s else a,
    "$_NMUX_": lambda a, b, s: 1 - (b if s else a),
    "$_AOI3_": lambda a, b, c: 1 - ((a & b) | c),
    "$_OAI3_": lambda a, b, c: 1 - ((a | b) & c),
    "$_AOI4_": lambda a, b, c, d: 1 - ((a & b) | (c & d)),
    "$_OAI4_": lambda a, b, c, d: 1 - ((a | b) & (c | d)),
}


class Group:
    """Flops one clock enable drives. kind: 'E' (enable), 'ER' (enable,
    or a synchronous reset that overrides it), or 'ungated'. A group is a
    clock gate only at CCV_CG_MIN_FLOPS flops or more: below that no ICG is
    built for it, and its flops are clocked every cycle."""

    @property
    def gated(self):
        return self.kind != "ungated" and len(self.q) >= MIN_FLOPS

    def __init__(self, key, kind, e, epol, r, rpol):
        self.key, self.kind = key, kind
        self.e, self.epol, self.r, self.rpol = e, epol, r, rpol
        self.q = []          # Q nets
        self.depth = 0.0
        self.best = set()    # each Q net's register name
        self.name = ""
        self.regs = set()    # full register names with bits in the group
        self.en_name = ""
        self.unit_reset = None   # (net, pol): the unit reset its gate also carries
        self.gate_en = None      # Netlist.enable_net's, once made


class Netlist:
    def __init__(self, path, top, reset=None):
        """reset: the unit's reset port as "name" or "!name", or None."""
        d = json.load(open(path))
        m = d["modules"][top]
        self.compacted = False
        # What unit_key reads of the netlist, kept so its file need not be.
        self.key_info = net_key_info(d["modules"])
        self.ports = m["ports"]
        self.params = norm_params(m.get("parameter_default_values"))
        rbit = rhigh = None
        if reset:
            rbit = self.ports[reset.lstrip("!")]["bits"][0]
            rhigh = not reset.startswith("!")
        # Only what reset_tree and sinks read later, kept for every unit until
        # the run ends: a cell's attributes (Yosys src strings) are most of a
        # netlist's JSON (DI-82: check-cg's own process at 5.5 GB).
        self.cells = {cn: {k: c[k] for k in ("type", "connections", "port_directions",
                                             "parameters") if k in c}
                      for cn, c in m["cells"].items()}
        # The module's reset: its port, and the flops that capture it
        # straight, plain flops in a chain from the port (RST-1), each net
        # with its stage. A synchronous reset on any of them, at the port's
        # polarity, is the module's reset.
        self.rbit, self.rhigh = rbit, rhigh
        self.reset_nets = {}
        if rbit is not None:
            plain = collections.defaultdict(list)
            for c in self.cells.values():
                if c["type"] == "$_DFF_P_":
                    plain[c["connections"]["D"][0]].append(c["connections"]["Q"][0])
            self.reset_nets[rbit] = 0
            frontier, k = [rbit], 0
            while frontier:
                k += 1
                frontier = [q for n in frontier for q in plain.get(n, [])
                            if q not in self.reset_nets]
                for q in frontier:
                    self.reset_nets[q] = k
        self.alias = collections.defaultdict(list)    # net -> [(name, idx)]
        for name, nn in m["netnames"].items():
            if nn["hide_name"] or "$" in name:
                continue
            for i, b in enumerate(nn["bits"]):
                if isinstance(b, int):
                    self.alias[b].append((name, i))
        self.driver = {}
        self.flops, self.icgs, self.groups = [], [], {}
        pending = []
        # A hard macro's enables (AR's register rev 344): (cell, pin, net)
        # for each pin lint.MACROS lists. Its storage is no flop here: the
        # cell is read -lib, so nothing of it is counted.
        self.macro_ens = []
        # Array gates (MACRO-4): (cell, en net, gclk net); hard macros: (cell,
        # macro, clk net, {enable pin: net}).
        self.array_gates, self.macros = [], []
        for cname, c in self.cells.items():
            t = c["type"]
            con = c["connections"]
            if t in GATES:
                self.driver[con["Y"][0]] = (t, [con[p][0] for p in GATES[t]])
                continue
            if t == ICG:
                self.icgs.append((cname, con["en"][0]))
                continue
            if cell_module(t) == ARRAY_CG:
                # Its enable is an ICG's: CG-2's depth and CG-5's sources.
                self.icgs.append((cname, con["en"][0]))
                self.array_gates.append((cname, con["en"][0], con["gclk"][0]))
                continue
            if lint.is_macro(cell_module(t)):
                for pin in lint.MACROS[cell_module(t)]:
                    self.macro_ens.append((cname, pin, con[pin][0]))
                self.macros.append((cname, cell_module(t), con["clk"][0],
                                    {p: con[p][0] for p in lint.MACROS[cell_module(t)]}))
                continue
            fm = FLOP_RE.match(t)
            if fm:
                g = [x for x in fm.groups()]
                k0 = next(n for n in range(0, 16, 4) if g[n])
                fm = g[k0:k0 + 4]
            if not fm:
                if t.startswith("$"):
                    raise SystemExit("check-cg: %s: cell %s is a %s, which the "
                                     "clock-gating rules do not cover (a latch or an "
                                     "asynchronous reset)" % (path, cname, t))
                continue
            kind, pols = fm[0], fm[1]
            # Pin polarity letters: C, then R (SDFF*) and E, as Yosys names them.
            if kind == "DFF":
                k, e, ep, r, rp = "ungated", None, None, None, None
            elif kind == "DFFE":
                k, e, ep, r, rp = "E", con["E"][0], pols[1] == "P", None, None
            elif kind == "SDFF":
                k, e, ep, r, rp = "ungated", None, None, None, None
            else:
                ep = fm[3] == "P"
                k = "ER" if kind == "SDFFE" else "E"
                e, r, rp = con["E"][0], con["R"][0], pols[1] == "P"
                if kind == "SDFFCE":
                    r, rp = None, None
            q = con["Q"][0]
            self.flops.append(q)
            pending.append((q, k, e, ep, r, rp))
        # Grouped once every gate's driver is known (a flop's enable may be
        # driven by a cell listed after it).
        self.virtual = 0
        for q, k, e, ep, r, rp in pending:
            # A synchronous reset that wins over the enable must be in the
            # clock gate's enable, or a gated flop never sees its reset
            # (Daniel, 2026-12-07): the gate's enable is en | rst. A read
            # may give that flop as a reset enable flop ($_SDFFE_, the OR
            # left to the gate) or as an enable flop whose enable is the OR
            # itself (read_slang's register arrays): both are the same gate,
            # ER here, and CG-2 times the OR either way (measure_depth).
            # Only an enable no name of the RTL carries (the read's own OR):
            # a named enable that ORs the reset in is the author's gate,
            # timed and waived as written (ooe_freelist's cand_en_cq01h).
            # Yosys 0.71's read may also give a reset enable flop whose
            # enable pin already ORs in its own reset ($_SDFFE_, R rst,
            # E rst | en): the same gate, the reset counted once.
            # An enable that is (x & a) | (x & !a) is x: Yosys 0.71's
            # memory_share merges a register array's reset write and its
            # enabled write into one port on that OR (dcu_rarb's arrays
            # under d3_en_cc06h), the same gate as x's other flops.
            if k in ("E", "ER") and not self.alias.get(e):
                e, ep = self.common_factor(e, ep) or (e, ep)
            if k in ("E", "ER") and not self.alias.get(e):
                lits = self.or_literals(e, ep)
                # Only a captured reset (RST-1): the reset port itself in an
                # enable stays in the enable's cone, for CG-5 to name.
                def captured(n, p):
                    return self.reset_nets.get(n, 0) >= 1 and p == rhigh
                if lits:
                    (a, ap), (b, bp) = lits
                    if captured(b, bp):
                        (a, ap), (b, bp) = (b, bp), (a, ap)
                    if captured(a, ap) and (k == "E" or (r, rp) == (a, ap)):
                        b, bp = self.without((b, bp), (a, ap))
                        k, e, ep, r, rp = "ER", b, bp, a, ap
            # A unit reset (its port, or a flop that captures it) acts only
            # in reset cycles, which are never counted: outside them the
            # clock runs on the enable alone, so it does not split a group,
            # and a register with that reset shares a gate with one without;
            # the gate's enable still carries it (g.unit_reset).
            unit_reset = None
            if k == "ER" and r in self.reset_nets and rp == rhigh:
                k, unit_reset, r, rp = "E", (r, rp), None, None
            if k == "ungated":
                key = ("ungated", self.best(q)[0])
            else:
                key = (k, e, ep, r, rp)
            g = self.groups.get(key)
            if g is None:
                g = self.groups[key] = Group(key, k, e, ep, r, rp)
            g.q.append(q)
            if unit_reset and not g.unit_reset:
                g.unit_reset = unit_reset
        for g in self.groups.values():
            byreg = collections.defaultdict(list)
            for q in g.q:
                n, i = self.best(q)
                byreg[n].append(i)
                g.regs |= {a[0] for a in self.alias[q]}
                g.best.add(n)
            g.name = ", ".join("%s%s" % (n, ranges(ix)) for n, ix in sorted(byreg.items()))
            if g.kind != "ungated":
                g.en_name = self.net_name(g.e, g.epol)
                if g.kind == "ER":
                    g.en_name += " | " + self.net_name(g.r, g.rpol)

    # A 2-input gate whose output, at polarity pol, is the OR of two
    # literals: {gate: [(input A's literal polarity, B's)] at pol 1, at 0}.
    OR_FORMS = {"$_OR_": ((1, 1), None), "$_ORNOT_": ((1, 0), None),
                "$_NAND_": ((0, 0), None), "$_NOR_": (None, (1, 1)),
                "$_AND_": (None, (0, 0)), "$_ANDNOT_": (None, (0, 1))}

    # And the AND of two literals, the same way.
    AND_FORMS = {"$_AND_": ((1, 1), None), "$_ANDNOT_": ((1, 0), None),
                 "$_NOR_": ((0, 0), None), "$_NAND_": (None, (1, 1)),
                 "$_OR_": (None, (0, 0)), "$_ORNOT_": (None, (0, 1))}

    def literal(self, net, pol):
        """(net, pol) through any inverters and buffers that drive it."""
        seen = set()
        while net not in seen:
            seen.add(net)
            d = self.driver.get(net)
            if not d or d[0] not in ("$_NOT_", "$_BUF_"):
                break
            net, pol = d[1][0], pol if d[0] == "$_BUF_" else not pol
        return net, pol

    def two_literals(self, forms, net, pol):
        d = self.driver.get(net)
        if not d or d[0] not in forms:
            return None
        form = forms[d[0]][0 if pol else 1]
        if form is None:
            return None
        return [self.literal(d[1][0], bool(form[0])), self.literal(d[1][1], bool(form[1]))]

    def or_literals(self, net, pol):
        """[(net, pol), (net, pol)] when `net` at `pol` is the OR of two
        literals by its driver, inverters looked through, else None."""
        return self.two_literals(self.OR_FORMS, *self.literal(net, pol))

    def common_factor(self, net, pol):
        """x, when `net` at `pol` is (x & a) | (x & !a) by its drivers,
        inverters looked through; else None."""
        parts = self.or_literals(net, pol)
        if not parts:
            return None
        ands = [self.two_literals(self.AND_FORMS, *p) for p in parts]
        if not all(ands):
            return None
        for i in (0, 1):
            for j in (0, 1):
                x, ra, rb = ands[0][i], ands[0][1 - i], ands[1][1 - j]
                if x == ands[1][j] and ra[0] == rb[0] and ra[1] != rb[1]:
                    return x
        return None

    def without(self, lit, rst):
        """`lit` with the reset literal `rst` taken out where the OR with it
        makes it redundant: rst | (!rst & x) is rst | x (an elaboration's
        own mux of the reset, Yosys 0.71's register arrays)."""
        parts = self.two_literals(self.AND_FORMS, *lit)
        if parts:
            neg = (rst[0], not rst[1])
            if parts[0] == neg:
                return parts[1]
            if parts[1] == neg:
                return parts[0]
        return lit

    def enable_net(self, g):
        """The net a clock gate's enable is, at polarity 1: the enable, or
        the enable OR'd with the reset that wins over it (a gate added here,
        on a net no cell drives, when the netlist has none)."""
        if g.gate_en is not None:
            return g.gate_en
        g.gate_en = self._enable_net(g)
        return g.gate_en

    def _enable_net(self, g):
        lits = [(g.e, g.epol)]
        if g.kind == "ER":
            lits.append((g.r, g.rpol))
        elif g.unit_reset:
            lits.append(g.unit_reset)
        if len(lits) == 1 and lits[0][1]:
            return lits[0][0]
        top = max([n for n in self.driver] + [x for c in self.cells.values()
                   for b in c["connections"].values() for x in b if isinstance(x, int)])
        def fresh(t, ins):
            self.virtual += 1
            n = top + self.virtual
            self.driver[n] = (t, ins)
            return n
        ins = [n if p else fresh("$_NOT_", [n]) for n, p in lits]
        return ins[0] if len(ins) == 1 else fresh("$_OR_", ins)

    def best(self, net):
        al = self.alias.get(net)
        if not al:
            return ("<net %s>" % net, 0)
        # The register, not a bus it feeds: the narrowest name, then the
        # shortest, and a port last.
        ports = set(self.ports)
        return sorted(al, key=lambda a: (a[0] in ports, self.width(a[0]), len(a[0]), a))[0]

    def net_name(self, net, pol):
        if isinstance(net, str):
            return net
        n, i = self.best(net)
        w = None
        for name, idx in self.alias.get(net, []):
            if name == n:
                w = idx
        txt = n if not n.startswith("<") else "<logic>"
        if not n.startswith("<") and self.width(n) > 1:
            txt += "[%d]" % w
        return txt if pol else "!" + txt

    def width(self, name):
        if not hasattr(self, "_width"):
            self._width = collections.Counter()
            for al in self.alias.values():
                for n, _ in al:
                    self._width[n] += 1
        return self._width[name]

    def inputs(self):
        return {n: p["bits"] for n, p in self.ports.items() if p["direction"] == "input"}

    def cone_inputs(self, net):
        """The input ports a net's combinational fan-in cone reaches; its
        other leaves are flops and constants."""
        if not hasattr(self, "_inbit"):
            self._inbit = {b: n for n, bits in self.inputs().items() for b in bits
                           if isinstance(b, int)}
        out, seen, stack = set(), set(), [net]
        while stack:
            x = stack.pop()
            if x in seen or not isinstance(x, int):
                continue
            seen.add(x)
            if x in self.driver:
                stack.extend(self.driver[x][1])
            elif x in self._inbit:
                out.add(self._inbit[x])
        return out

    def reset_loads(self, child_resets=None):
        """Where the reset port is used other than on the D pin of a plain
        flop that captures it, one entry per kind and register, sorted.
        child_resets: {module: its reset port} for the design modules with a
        unit of their own: a blackboxed child taking the reset on that port
        flops it itself, and its unit's RST-1 holds it to that (OI-71)."""
        child_resets = child_resets or {}
        out = collections.Counter()
        for n, p in self.ports.items():
            if p["direction"] == "output" and self.rbit in p["bits"]:
                out["output port %s" % n] += 1
        for cn, c in self.cells.items():
            dirs = c.get("port_directions", {})
            for pin, bits in c["connections"].items():
                if self.rbit not in bits or dirs.get(pin, "input") != "input":
                    continue
                if c["type"] == "$_DFF_P_" and pin == "D":
                    continue
                if c["type"] in GATES:
                    what = "logic into %s" % self.net_name(c["connections"]["Y"][0], True)
                elif FLOP_RE.match(c["type"]):
                    reg = re.sub(r"\[\d+\]$", "", self.best(c["connections"]["Q"][0])[0])
                    what = "%s pin of %s" % ({"R": "reset", "E": "enable"}.get(pin, pin), reg)
                else:
                    mm = re.match(r"^\\?\$paramod(?:\$[0-9a-f]+)?\\([^\\]+)", c["type"])
                    mod = mm.group(1) if mm else c["type"].lstrip("\\")
                    if child_resets.get(mod) == pin:
                        continue
                    what = "%s pin %s of %s" % (c["type"].lstrip("\\"), pin, cn)
                    why = getattr(child_resets, "why", {}).get(mod)
                    if why and mod not in child_resets:
                        what += " (no unit, and no pass-through: %s)" % why
                out[what] += 1
        return ["%s%s" % (k, " (%d bits)" % v if v > 1 else "") for k, v in sorted(out.items())]

    def outputs(self):
        return {n: p["bits"] for n, p in self.ports.items() if p["direction"] == "output"}

    def reset_stages(self):
        """RST-2: every net that carries the unit's reset, with its stage,
        the flops on it since the port. As reset_nets, and through
        inverters and buffers too (a reset flopped, then inverted, is still
        the reset, a stage late), so that a chain continued past one is
        followed rather than taken for an endpoint."""
        if hasattr(self, "_rst2"):
            return self._rst2
        out = {}
        if self.rbit is not None:
            through = collections.defaultdict(list)    # net -> nets carrying it, same stage
            plain = collections.defaultdict(list)      # net -> Q of plain flops on it
            for c in self.cells.values():
                con = c["connections"]
                if c["type"] in ("$_NOT_", "$_BUF_"):
                    through[con["A"][0]].append(con["Y"][0])
                elif c["type"] == "$_DFF_P_":
                    plain[con["D"][0]].append(con["Q"][0])
            frontier, k = [self.rbit], 0
            while frontier:
                nxt = []
                stack = list(frontier)
                while stack:
                    n = stack.pop()
                    if n in out:
                        continue
                    out[n] = k
                    stack += through.get(n, [])
                    nxt += plain.get(n, [])
                k += 1
                frontier = [q for q in nxt if q not in out]
        self._rst2 = out
        return out

    def reset_endpoints(self, child_resets=None):
        """RST-2 (Daniel, 2026-11-09): where the unit's reset is used, by
        stage. An endpoint is every use of a reset net (reset_stages) but
        the D pin of a plain flop continuing the chain, or an inverter or
        buffer on it: a flop's reset, set, enable or data pin, which is how
        Yosys folds a synchronous reset into $_SDFF*_ cells or into D and
        enable cones; logic, named by the registers, outputs and pins its
        fan-out cone reaches (a clock gate's enable among them); an output;
        and any other cell's pin. A blackboxed design child taking the reset
        on its own reset port (child_resets, OI-71) is not an endpoint here:
        its unit says when the reset arrives inside it. Returns ({stage:
        {endpoint name}}, {instance: (module, stage on its reset port, its
        parameters)})."""
        child_resets = child_resets or {}
        rn = self.reset_stages()
        own, kids = collections.defaultdict(set), {}
        if self.rbit is None:
            return own, kids
        logic = collections.defaultdict(set)
        for n, p in self.ports.items():
            if p["direction"] == "output":
                for b in p["bits"]:
                    if b in rn:
                        own[rn[b]].add("output %s" % n)
        for cn, c in self.cells.items():
            con, t = c["connections"], c["type"]
            if t in ("$_NOT_", "$_BUF_") and con["A"][0] in rn and con["Y"][0] in rn:
                continue
            if t in GATES:
                for pin in GATES[t]:
                    b = con[pin][0]
                    if b in rn:
                        logic[rn[b]].add(con["Y"][0])
                continue
            if t == "$_DFF_P_" and con["D"][0] in rn and con["Q"][0] in rn:
                continue
            if FLOP_RE.match(t):
                for pin, bits in con.items():
                    if pin in ("Q", "C"):
                        continue
                    for b in bits:
                        if b in rn:
                            own[rn[b]].add(self.reg_of(con["Q"][0]))
                continue
            dirs = c.get("port_directions", {})
            mod = cell_module(t)
            for pin, bits in con.items():
                if dirs.get(pin, "input") != "input":
                    continue
                st = {rn[b] for b in bits if b in rn}
                if not st:
                    continue
                if child_resets.get(mod) == pin and len(bits) == 1:
                    kids[cn] = (mod, rn[bits[0]], norm_params(c.get("parameters")))
                else:
                    for k in st:
                        own[k].add("pin %s of %s" % (pin, cn))
        for k, nets in logic.items():
            own[k] |= self.sinks(nets)
        return own, kids

    def compact(self):
        """Drop what only source_findings reads (the cells, the gate
        drivers, the fan-out index and the reset nets' stages), once it has
        run, and keep each net's names only for the nets read later: the
        flops (CG-4's names, the block budget's registers) and a macro's
        clock (MACRO-4). Every unit is held to the end of a run, so these
        were check-cg's own process at 5.4 GB on a release gate and near
        7 GB alone (SW-3, DI-82). The widths best() ranks names by are
        counted first, from every name. After this, cone_inputs,
        reset_loads, reset_stages, reset_endpoints and sinks refuse."""
        if self.compacted:
            return
        self.width("")
        keep = set(self.flops) | {clk for _, _, clk, _ in self.macros}
        self.alias = collections.defaultdict(
            list, {n: al for n, al in self.alias.items() if n in keep})
        for k in ("cells", "driver", "_fanout", "_outbit", "_inbit", "_rst2"):
            self.__dict__.pop(k, None)
        self.compacted = True

    def reg_of(self, q):
        return re.sub(r"(\[\d+\])+$", "", self.best(q)[0])

    def sinks(self, nets):
        """What the combinational fan-out of `nets` reaches: registers
        (by name), outputs and other cells' pins."""
        if not hasattr(self, "_fanout"):
            fo = collections.defaultdict(list)
            for cn, c in self.cells.items():
                dirs = c.get("port_directions", {})
                for pin, bits in c["connections"].items():
                    if c["type"] in GATES:
                        if pin == "Y":
                            continue
                    elif FLOP_RE.match(c["type"]):
                        if pin in ("Q", "C"):
                            continue
                    elif dirs.get(pin, "input") != "input":
                        continue
                    for b in bits:
                        if isinstance(b, int):
                            fo[b].append((cn, pin))
            self._fanout = fo
            self._outbit = {b: n for n, bits in self.outputs().items() for b in bits
                            if isinstance(b, int)}
        out, seen, stack = set(), set(), list(nets)
        while stack:
            x = stack.pop()
            if x in seen:
                continue
            seen.add(x)
            if x in self._outbit:
                out.add("output %s" % self._outbit[x])
            for cn, pin in self._fanout.get(x, []):
                c = self.cells[cn]
                if c["type"] in GATES:
                    stack.append(c["connections"]["Y"][0])
                elif FLOP_RE.match(c["type"]):
                    out.add(self.reg_of(c["connections"]["Q"][0]))
                else:
                    out.add("pin %s of %s" % (pin, cn))
        return out


def cell_module(t):
    """The design module a cell instantiates, from Yosys's name for it."""
    mm = re.match(r"^\\?\$paramod(?:\$[0-9a-f]+)?\\([^\\]+)", t)
    return mm.group(1) if mm else t.lstrip("\\")


def ranges(ix):
    ix = sorted(set(ix))
    if len(ix) == 1 and ix[0] == 0:
        return ""
    out, s = [], ix[0]
    for a, b in zip(ix, ix[1:] + [None]):
        if b != a + 1:
            out.append("%d" % a if a == s else "%d:%d" % (a, s))
            s = b
    return "[" + ",".join(reversed(out)) + "]"


# == CG-2: enable depth ========================================================

def cone_blif(nl, target, path):
    """The fan-in cone of one net, as a BLIF ABC can map. Returns False when
    the net is a flop, an input or a constant: depth 0."""
    if not isinstance(target, int) or target not in nl.driver:
        return False
    gates, leaves, seen, stack = [], set(), set(), [target]
    while stack:
        n = stack.pop()
        if n in seen:
            continue
        seen.add(n)
        if isinstance(n, int) and n in nl.driver:
            t, ins = nl.driver[n]
            gates.append((n, t, ins))
            stack.extend(ins)
        elif isinstance(n, int):
            leaves.add(n)

    def nm(x):
        return "n%d" % x if isinstance(x, int) else ("c1" if x == "1" else "c0")
    lines = [".model cone", ".inputs " + " ".join(nm(x) for x in sorted(leaves)) if leaves
             else ".inputs", ".outputs " + nm(target), ".names c0", ".names c1", "1"]
    for n, t, ins in gates:
        lines.append(".names " + " ".join(nm(x) for x in ins) + " " + nm(n))
        k = len(ins)
        for v in range(1 << k):
            bits = [(v >> (k - 1 - j)) & 1 for j in range(k)]
            if FUNC[t](*bits):
                lines.append("".join(str(b) for b in bits) + " 1")
    lines.append(".end")
    open(path, "w").write("\n".join(lines) + "\n")
    return True


def depths(nl, nets, work):
    """{net: NGD} for each net: one ABC run, each cone mapped in turn."""
    out, todo = {}, []
    for k, n in enumerate(sorted(set(nets), key=str)):
        f = os.path.join(work, "cone%d.blif" % k)
        if cone_blif(nl, n, f):
            todo.append((n, f))
        else:
            out[n] = 0.0
    if todo:
        script = "read_library %s; " % GENLIB + " ".join(
            "read_blif %s; strash; dch; map; print_stats;" % f for _, f in todo)
        # From a file: a module with many gates makes a script longer than
        # the command line takes (ooe_prodmap's 792).
        sf = os.path.join(work, "cones.abc")
        open(sf, "w").write(script.replace("; ", "\n") + "\n")
        r = run(["yosys-abc", "-f", sf])
        vals = re.findall(r"delay\s*=\s*([0-9.]+)", r.stdout)
        if len(vals) != len(todo):
            raise SystemExit("check-cg: ABC returned %d depths for %d cones:\n%s"
                             % (len(vals), len(todo), r.stdout[-2000:]))
        for (n, _), v in zip(todo, vals):
            out[n] = float(v)
    return out


# == CG-3: the replay ===========================================================

def read_vcd(path, scope, ports, clock):
    """Each port's value just before every rising edge of `clock`, read from
    the VCD's `scope` (matched as a suffix of the scope path)."""
    ids, want, width = {}, set(ports) | {clock}, {}
    path_stack, snaps = [], Snaps()
    cur, start = {}, {}
    with open(path) as f:
        header = True
        for line in f:
            line = line.strip()
            if not line:
                continue
            if header:
                if line.startswith("$scope"):
                    path_stack.append(line.split()[2])
                elif line.startswith("$upscope"):
                    path_stack.pop()
                elif line.startswith("$var"):
                    parts = line.split()
                    name = parts[4]
                    sp = ".".join(path_stack)
                    if (sp == scope or sp.endswith("." + scope)) and name in want:
                        ids.setdefault(parts[3], []).append(name)
                        width[name] = int(parts[2])
                elif line.startswith("$enddefinitions"):
                    header = False
                    if clock not in {n for v in ids.values() for n in v}:
                        raise SystemExit("check-cg: %s: no clock %s in scope %s"
                                         % (path, clock, scope))
                    snaps.lay(width)
                continue
            c = line[0]
            if c == "#":
                start = dict(cur)
                continue
            if c == "$":
                continue
            if c in "bB":
                val, vid = line[1:].split()
            elif c in "01xXzZ":
                val, vid = c, line[1:]
            else:
                continue
            names = ids.get(vid)
            if not names:
                continue
            v = int(re.sub(r"[xXzZ]", "0", val), 2)
            for name in names:
                if name == clock and v == 1 and cur.get(clock, 0) == 0 and start:
                    snaps.add(start)
                cur[name] = v
    missing = set(ports) - {n for v in ids.values() for n in v}
    if missing:
        raise SystemExit("check-cg: %s: ports %s not in scope %s"
                         % (path, ", ".join(sorted(missing)), scope))
    return snaps


class _Snap:
    """One clock edge's port values, read from its packed row."""
    __slots__ = ("v", "at")

    def __init__(self, v, at):
        self.v, self.at = v, at

    def get(self, name, default=0):
        ow = self.at.get(name)
        return default if ow is None else (self.v >> ow[0]) & ((1 << ow[1]) - 1)


class Snaps:
    """A trace: each edge's ports packed into one int (DI-82: a dict per edge
    held 5.5 GB in check-cg's own process across parallel units). Reads give a
    _Snap, which has the .get a dict snapshot had."""

    def __init__(self):
        self.rows, self.at = [], {}

    def lay(self, widths):
        off = 0
        for n in sorted(widths):
            self.at[n] = (off, widths[n])
            off += widths[n]

    def add(self, vals):
        v = 0
        for n, x in vals.items():
            ow = self.at.get(n)
            if ow:
                v |= (x & ((1 << ow[1]) - 1)) << ow[0]
        self.rows.append(v)

    def __len__(self):
        return len(self.rows)

    def __bool__(self):
        return bool(self.rows)

    def __iter__(self):
        at = self.at
        return (_Snap(v, at) for v in self.rows)

    def __getitem__(self, i):
        if isinstance(i, slice):
            return [_Snap(v, self.at) for v in self.rows[i]]
        return _Snap(self.rows[i], self.at)


def pack(snap, names, widths):
    v, off = 0, 0
    for n in names:
        v |= (snap.get(n, 0) & ((1 << widths[n]) - 1)) << off
        off += widths[n]
    return v


class Unit:
    def __init__(self, spec, src):
        self.spec, self.src = spec, src
        self.name, self.module = spec["name"], spec["module"]
        self.dir = os.path.join(BUILD, self.name)
        self.nl = None
        self.data = {}       # scenario -> dict(stats)
        self.errors = []     # measurement failures: the unit is not measured
        self.obs = {}        # scenario -> the replay's lines, as integers (keep_obs only)
        # A unit keeps its replay's lines only for the selftest's comparisons:
        # held for every unit to the end of a run, they took check-cg past
        # the container's memory (OI-157). What is read later is data's
        # "chg", the counted cycles' changes, by value.
        self.keep_obs = False
        self.counted = {}    # scenario -> the counted cycles (keep_obs only)
        self.cells = None    # the netlist's cells (the size cap)
        self.icg_depth = {}

    # -- synthesis ----------------------------------------------------------
    def synth(self):
        os.makedirs(self.dir, exist_ok=True)
        s = self.spec
        bb = [s["blackbox"][b] for b in sorted(s.get("blackbox", {}))]
        jf = os.path.join(self.dir, "net.json")
        r = unit_json(self.module, s["files"], bb, s.get("params"), s.get("defines", []),
                      [SYNTH % self.module], jf)
        if r.returncode:
            raise SystemExit("check-cg: unit %s: yosys failed:\n%s"
                             % (self.name, (r.stdout + r.stderr)[-2000:]))
        self.cells = net_cells(jf)
        over = size_fail(self.name, self.cells)
        if over:
            # Not parsed, not built, not run: the unit's size is the finding.
            self.errors.append(over)
            return
        self.nl = Netlist(os.path.join(self.dir, "net.json"), self.module, s.get("reset"))

    # -- CG-2 -----------------------------------------------------------------
    def measure_depth(self):
        nets, gate_en = [], {}
        for g in self.nl.groups.values():
            if g.kind != "ungated":
                # The gate's whole enable: with the reset that wins over the
                # enable OR'd in, as the gate must have it (Daniel, 2026-12-07).
                gate_en[g.key] = self.nl.enable_net(g)
                nets.append(gate_en[g.key])
        nets += [en for _, en in self.nl.icgs]
        d = depths(self.nl, nets, self.dir)
        for g in self.nl.groups.values():
            if g.kind != "ungated":
                g.depth = d[gate_en[g.key]]
        self.icg_depth = {c: d[en] for c, en in self.nl.icgs}

    # -- CG-3 -----------------------------------------------------------------
    def bench(self, scenarios=SCENARIOS, vcds=None):
        """Build the bench and run each scenario, unless VCDs are given."""
        b = self.spec["bench"]
        vcds = dict(vcds or {})
        todo = [s for s in scenarios if s not in vcds]
        if not todo:
            return vcds
        fill = {"dir": os.path.join(self.dir, "bench"), "root": ROOT}
        os.makedirs(fill["dir"], exist_ok=True)
        if b.get("build"):
            r = run(b["build"].format(**fill))
            if r.returncode:
                self.errors.append("bench build failed:\n" + (r.stdout + r.stderr)[-1500:])
                return vcds
        for sc in todo:
            vcd = os.path.join(self.dir, "%s.vcd" % sc)
            r = run(b["run"].format(scenario=sc, vcd=vcd, **fill), limit=SIM_LIMIT)
            if r.returncode or not os.path.exists(vcd):
                self.errors.append("bench scenario %s failed:\n%s"
                                   % (sc, (r.stdout + r.stderr)[-1500:]))
                continue
            vcds[sc] = vcd
        return vcds

    def replay_make(self):
        """Make variables for the harness's C++ build. A unit names
        `"replay_cxx": "clang++"` when its netlist's generated C++ is too
        large for g++ (RI-10: the 205,000-cell rcu_bank_slice, whose one
        19 MB file took g++ past 13.6 GB even at -O0; clang++ builds it in
        about 610 MiB). The selftest holds a clang++ replay to the g++ one."""
        cxx = self.spec.get("replay_cxx", "g++")
        if cxx == "g++":
            return []
        if cxx != "clang++":
            raise SystemExit("check-cg: unit %s: replay_cxx %r is neither g++ nor clang++"
                             % (self.name, cxx))
        # Verilator is configured for g++ (gnu++17 and its -fcoroutines);
        # clang++ takes --timing's coroutines from C++20, with no flag.
        # All -O0 (RI-70): the precompiled header carries __OPTIMIZE__, so
        # the three levels must agree, and at -O1 the two 16 MB files took
        # 385 s of rcu_bank_slice_k2's 650 s (a unit since retired: K is the
        # strap ksec_cr00h, RI-125) for a replay -O0 runs in 2-4 s;
        # every scenario's .obs matched -O1's byte for byte.
        return ["CXX=clang++", "CFG_CXXFLAGS_STD=-std=c++20", "CFG_CXXFLAGS_COROUTINES=",
                "OPT_FAST=-O0", "OPT_SLOW=-O0", "OPT_GLOBAL=-O0"]

    def harness(self, n):
        """The netlist with every flop's Q and every group's enable brought
        out on cg_obs, under a testbench that replays a port trace."""
        nl = self.nl
        obs, self.layout = [], {}
        for key, g in sorted(nl.groups.items(), key=lambda kv: str(kv[0])):
            lay = {}
            if g.kind != "ungated":
                lay["e"] = len(obs); obs.append(g.e)
                if g.kind == "ER":
                    lay["r"] = len(obs); obs.append(g.r)
            lay["q"] = list(range(len(obs), len(obs) + len(g.q)))
            obs.extend(g.q)
            self.layout[key] = lay
        # Array gates' enables and their macros' enable pins (MACRO-4,
        # CG-3 at CCV_DCGE_ARRAY_MIN_PCT): which edges a macro needs.
        self.alay = {}
        for c, en, _ in nl.array_gates:
            self.alay[("g", c)] = len(obs); obs.append(en)
        for c, _, _, pins in nl.macros:
            for p, net in sorted(pins.items()):
                self.alay[("m", c, p)] = len(obs); obs.append(net)
        self.qpos = {}
        for key, lay in self.layout.items():
            for q, pos in zip(nl.groups[key].q, lay["q"]):
                self.qpos[q] = pos
        # The port is added to the netlist's JSON by a child process (MI-201):
        # the whole JSON of a large unit, read here, stayed in this process
        # while its harness verilated (miu_rec_80: 393 MB of JSON, check-cg at
        # 5.7 GB beside Verilator's 7.7 GB, killed on a 16 GB runner).
        jf = os.path.join(self.dir, "obs.json")
        of = os.path.join(self.dir, "obs-bits.json")
        json.dump({"module": self.module, "bits": obs}, open(of, "w"))
        r = run([sys.executable, "-I", "-S", "-c", ADD_OBS_PORT,
                 os.path.join(self.dir, "net.json"), of, jf])
        if r.returncode:
            raise SystemExit("check-cg: unit %s: adding cg_obs failed:\n%s"
                             % (self.name, r.stderr[-1500:]))
        nv = os.path.join(self.dir, "net.v")
        r = run(["yosys", "-q", "-p", "read_json %s; write_verilog -noattr %s" % (jf, nv)])
        if r.returncode:
            raise SystemExit("check-cg: unit %s: write_verilog failed:\n%s"
                             % (self.name, r.stderr[-1500:]))
        clock = self.spec["clock"]
        self.ins = sorted(n for n in nl.inputs() if n != clock)
        self.outs = sorted(nl.outputs())
        self.widths = {n: len(b) for n, b in list(nl.inputs().items()) + list(nl.outputs().items())}
        iw = max(1, sum(self.widths[n] for n in self.ins))
        ow = max(1, sum(self.widths[n] for n in self.outs))
        conns, off = [".%s(clk)" % clock], 0
        for p in self.ins:
            conns.append(".%s(in_v[%d +: %d])" % (p, off, self.widths[p]))
            off += self.widths[p]
        off = 0
        for p in self.outs:
            conns.append(".%s(out_v[%d +: %d])" % (p, off, self.widths[p]))
            off += self.widths[p]
        conns.append(".cg_obs(obs)")
        tb = """// Generated by tools/check-cg.py: replays one port trace into the
// netlist of unit %(unit)s, checks every output against the bench's, and
// writes the observed flops and enables one line a cycle.
module cg_tb;
  logic clk = 1'b0;
  logic [%(iw)d-1:0] stim [%(n)d];
  logic [%(ow)d-1:0] want [%(n)d];
  logic [%(iw)d-1:0] in_v = '0;
  wire  [%(ow)d-1:0] out_v;
  wire  [%(bw)d-1:0] obs;
  %(mod)s dut (%(conns)s);
  int n, fd, bad = 0;
  string base;
  initial begin
    void'($value$plusargs("n=%%d", n));
    void'($value$plusargs("base=%%s", base));
    $readmemh({base, ".in"}, stim);
    $readmemh({base, ".out"}, want);
    fd = $fopen({base, ".obs"}, "w");
    for (int t = 0; t < n; t++) begin
      in_v = stim[t];
      #1;
      // From the first edge (EI-36): cycle 0 precedes every edge, where a
      // flop synthesis made a constant (its every load constant) reads its
      // constant in the netlist and 0 in the RTL bench.
      if (t > 0 && out_v != want[t]) begin
        bad++;
        if (bad <= 3) $display("CG-REPLAY cycle %%0d: outputs %%h, bench %%h", t, out_v, want[t]);
      end
      $fdisplay(fd, "%%h", obs);
      clk = 1'b1; #1; clk = 1'b0; #1;
    end
    $fclose(fd);
    $display("CG-REPLAY done %%0d %%0d", n, bad);
    $finish;
  end
endmodule
""" % {"unit": self.name, "iw": iw, "ow": ow, "bw": max(1, len(obs)), "n": max(1, n),
       "mod": self.module, "conns": ", ".join(conns)}
        tf = os.path.join(self.dir, "cg_tb.sv")
        open(tf, "w").write(tb)
        hd = os.path.join(self.dir, "harness")
        shutil.rmtree(hd, ignore_errors=True)
        # Verilate, then build, as two commands (MI-201): --binary (--main
        # --exe --build --timing) keeps verilator_bin resident through its own
        # make, so miu_rec_80's 7.7 GB of Verilator sat under four clang++
        # jobs and the memory cgroup killed it, even with the unit alone. The
        # jobs are counted after Verilator has exited, from what it left.
        r = run(["verilator", "--cc", "--exe", "--main", "--timing", "-Wno-fatal", "-Wno-lint",
                 "-Wno-style", "-Irtl/include", "-Irtl/generated",
                 "-Irtl/top/ports", "--top-module", "cg_tb"]
                # A blackboxed child may instantiate a shared cell (OI-77: ooe_freelist's
                # ccv_common_csa). A library directory resolves only modules still
                # missing, so the netlist's flattened copy never clashes.
                # A macro's view takes its scan flops from rtl/common, an array
                # gate its ICG from the sim view (Daniel, 2026-11-28).
                + [x for d in ("rtl/common", "rtl/clk", "rtl/ctech/sim")
                   if os.path.isdir(os.path.join(ROOT, d))
                   for x in ("-y", d)]
                # A blackboxed design child's assertions name the package (OI-71).
                + ["--Mdir", hd, "-o", "cg_tb", "rtl/ccv_assert_pkg.sv"]
                + self.harness_pkgs() + [tf, nv]
                + [self.spec["blackbox"][k] for k in sorted(self.spec.get("blackbox", {}))])
        if r.returncode:
            raise SystemExit("check-cg: unit %s: harness build failed:\n%s"
                             % (self.name, (r.stdout + r.stderr)[-2000:]))
        bj = build_jobs(per_job=cxx_job_mem(hd, self.spec.get("replay_cxx", "g++")))
        r = run(["make", "-C", hd, "-f", "Vcg_tb.mk", "-j", str(bj)] + self.replay_make())
        if r.returncode:
            raise SystemExit("check-cg: unit %s: harness build failed:\n%s"
                             % (self.name, (r.stdout + r.stderr)[-2000:]))
        self.harness_bin = os.path.join(hd, "cg_tb")

    def traces(self, vcds):
        """Port snapshots per scenario, from the bench's VCDs. A strap
        (Daniel, 2026-12-19) holds one value from the first reset on, as its
        tie does: a trace that moves it measures no instance."""
        out = {}
        ports = sorted(set(self.nl.inputs()) | set(self.nl.outputs()))
        held = straps(self.module, STRAPS_GIVEN) & set(self.nl.inputs())
        for sc, vcd in vcds.items():
            out[sc] = read_vcd(vcd, self.spec["bench"]["scope"], ports, self.spec["clock"])
            for p, n in strap_moves(out[sc], held, self.spec.get("reset")):
                self.errors.append("strap %s changes in scenario %s's trace (%d values): "
                                   "a strap is tied, one value a run" % (p, sc, n))
        return out

    def harness_pkgs(self):
        """The unit's own package files, in its "files" order, ahead of the
        blackboxed children that import them (MI-267: ccv_miu's children
        import miu_kind_pkg). One the blackbox map names already, or
        rtl/ccv_assert_pkg.sv, is not read twice."""
        bb = set(self.spec.get("blackbox", {}).values())
        return [f for f in self.spec.get("files", [])
                if f.endswith("_pkg.sv") and f != "rtl/ccv_assert_pkg.sv" and f not in bb]

    def replay(self, traces):
        """Run each scenario's trace through the harness; returns
        {scenario: (snaps, obs lines)} or records an error."""
        n = max([len(s) for s in traces.values()] + [1])
        self.harness(n)
        res = {}
        for sc, snaps in traces.items():
            base = os.path.join(self.dir, "replay_%s" % sc)
            with open(base + ".in", "w") as fi, open(base + ".out", "w") as fo:
                for snap in snaps:
                    fi.write("%x\n" % pack(snap, self.ins, self.widths))
                    fo.write("%x\n" % pack(snap, self.outs, self.widths))
            r = run([self.harness_bin, "+n=%d" % len(snaps), "+base=%s" % base], limit=SIM_LIMIT)
            m = re.search(r"CG-REPLAY done (\d+) (\d+)", r.stdout)
            if r.returncode or not m:
                self.errors.append("replay of %s did not finish:\n%s"
                                   % (sc, (r.stdout + r.stderr)[-1500:]))
                continue
            if int(m.group(2)):
                self.errors.append(
                    "replay of %s: the netlist's outputs differ from the bench's on %s "
                    "of %s cycles, so the trace is not what was measured\n    %s"
                    % (sc, m.group(2), m.group(1),
                       "\n    ".join(l for l in r.stdout.splitlines() if "cycle" in l)))
                continue
            obs = [int(l, 16) for l in open(base + ".obs").read().split()]
            res[sc] = (snaps, obs)
            if self.keep_obs:
                self.obs[sc] = obs
        return res

    def stats(self, replays):
        """Per scenario: counted cycles, input activity, and each group's
        enabled and changing cycles. Reset cycles, and cycles before the
        first reset, are not counted."""
        rst = self.spec.get("reset")
        neg = bool(rst) and rst.startswith("!")
        rname = rst.lstrip("!") if rst else None
        iw = max(1, sum(self.widths[n] for n in self.ins))
        # A reset flopped locally (RST-1) holds the flops behind it in reset
        # for as many cycles after the port lets go as it has stages.
        depth = max(self.nl.reset_nets.values(), default=0)
        for sc, (snaps, obs) in replays.items():
            live, seen, ons = [], not rst, []
            for snap in snaps:
                on = bool(snap.get(rname, 0)) != neg if rst else False
                seen = seen or on
                ons.append(on)
                live.append(seen and not any(ons[-1 - depth:]))
            ins = [pack(s, self.ins, self.widths) for s in snaps]
            toggles = sum(bin(ins[t] ^ ins[t - 1]).count("1")
                          for t in range(1, len(ins)) if live[t] and live[t - 1])
            counted = [t for t in range(len(obs) - 1) if live[t]]
            g_en, g_use = collections.Counter(), collections.Counter()
            masks = {}
            for key, lay in self.layout.items():
                masks[key] = sum(1 << p for p in lay["q"])
            for t in counted:
                a, b = obs[t], obs[t + 1]
                diff = a ^ b
                for key, lay in self.layout.items():
                    g = self.nl.groups[key]
                    if g.kind == "ungated":
                        en = True
                    else:
                        en = ((a >> lay["e"]) & 1) == g.epol
                        if g.kind == "ER":
                            en = en or ((a >> lay["r"]) & 1) == g.rpol
                    if en:
                        g_en[key] += 1
                        if diff & masks[key]:
                            g_use[key] += 1
            # Each counted cycle's change (obs[t] ^ obs[t + 1]), counted by
            # value, the unchanged ones left out: all a change rate needs
            # (changed()), held in place of the trace (OI-157).
            chg = collections.Counter(obs[t] ^ obs[t + 1] for t in counted)
            chg.pop(0, None)
            acg, mac = self.array_stats(obs, counted)
            if self.keep_obs:
                self.counted[sc] = counted
            self.data[sc] = {"cycles": len(counted), "chg": dict(chg),
                             "activity": toggles / float(iw * max(1, len(counted))),
                             "en": g_en, "use": g_use, "acg": acg, "mac": mac}

    def array_stats(self, obs, counted):
        """Per array gate, (enabled edges, enabled edges a macro it clocks
        needs, needed edges it closed); per macro, the edges it needs. A
        macro needs the edge that samples an access (ce; re or we) and an
        SRAM the one after a read too, which delivers its word."""
        nl, acg, mac = self.nl, {}, {}
        if not nl.macros:
            return acg, mac

        def bit(t, k):
            return (obs[t] >> self.alay[k]) & 1 if k in self.alay else 0
        drives = collections.defaultdict(list)
        for c, typ, clk, _ in nl.macros:
            drives[clk].append(c)
        for c, _, _ in nl.array_gates:
            acg[c] = [0, 0, 0]
        for c, _, _, _ in nl.macros:
            mac[c] = 0
        for t in counted:
            need = {}
            for c, typ, _, pins in nl.macros:
                # An SRAM's access is ce (we alone does nothing); a register
                # file's, re or we.
                acc = ("ce",) if typ == "ccv_common_sram_1rw" else tuple(pins)
                n = any(bit(t, ("m", c, p)) for p in acc)
                if typ == "ccv_common_sram_1rw" and t > 0 and bit(t - 1, ("m", c, "ce")) \
                        and not bit(t - 1, ("m", c, "we")):
                    n = True
                need[c] = n
                mac[c] += n
            for c, _, g in nl.array_gates:
                e, n = bit(t, ("g", c)), any(need[m] for m in drives.get(g, []))
                acg[c][0] += e
                acg[c][1] += e and n
                acg[c][2] += n and not e
        return acg, mac

    def reg_qs(self, reg):
        """The Q nets of every register named `reg`, at any scope."""
        return [q for q in self.nl.flops if any(reg_is(n, reg) for n, _ in self.nl.alias.get(q, []))]

    def reg_rate(self, reg, sc):
        """For each full register name ending in `reg`: the share of counted
        cycles in which any of its bits changes, clocked every cycle."""
        out = {}
        byname = collections.defaultdict(int)
        for q in self.nl.flops:
            for name, _ in self.nl.alias.get(q, []):
                if reg_is(name, reg):
                    byname[name] |= 1 << self.qpos[q]
        dat = self.data[sc]
        for name, mask in byname.items():
            ch = changed(dat, mask)
            out[name] = 100.0 * ch / max(1, dat["cycles"])
        return out

    def measure(self, vcds=None):
        self.synth()
        if self.errors:
            clean_unit_build(self.dir)
            return
        self.measure_depth()
        vcds = self.bench(vcds=vcds)
        if self.errors:
            return
        traces = self.traces(vcds)
        replays = self.replay(traces)
        if self.errors:
            return
        self.stats(replays)
        # Measured: everything later read (findings, block budget, RST-2,
        # coverage, the report) is in memory, unit_key's netlist parameters
        # too (Netlist.key_info). The work directory goes (DA, 2026-11-09).
        clean_unit_build(self.dir)


def changed(dat, mask):
    """How many of a scenario's counted cycles change any flop in mask."""
    return sum(n for d, n in dat["chg"].items() if d & mask)


def dcge(u, key, sc):
    e = u.data[sc]["en"][key]
    return None if e == 0 else 100.0 * u.data[sc]["use"][key] / e


# == The findings ==============================================================

class Finding:
    """budgetable: about flops that are ungated or badly gated (CG-1's
    written every cycle, CG-2, CG-3 on a gate, CG-4), which a budget may
    take. A form or name finding, or one about the scenarios, never is."""

    def __init__(self, rule, module, regs, msg, unit=None, flops=0, budgetable=False,
                 also=()):
        self.rule, self.module, self.regs, self.msg, self.unit = rule, module, set(regs), msg, unit
        # Other names of the same flops, for a waiver's target only: never
        # counted (a bus alias may span flops the finding does not hold).
        self.also = set(also) - self.regs
        self.flops, self.budgetable = flops, budgetable
        self.waiver = None
        self.status = "open"
        self.inputs, self.cone = set(), None    # CG-5: input ports and cone depth
        self.scenario, self.pct = None, None    # CG-3 on a gate: where, and its DCGE
        self.enable = None                      # CG-3 on a gate: its enable's name

    def __str__(self):
        where = "%s (unit %s)" % (self.module, self.unit) if self.unit else self.module
        return "%s %s: %s" % (self.rule, where, self.msg)


def unit_findings(u):
    """CG-2 and CG-3 for one measured unit: its clock gates, the groups of
    CCV_CG_MIN_FLOPS flops or more."""
    out = []
    for key, g in sorted(u.nl.groups.items(), key=lambda kv: kv[1].name):
        if not g.gated:
            continue
        if g.depth > NGD_MAX:
            out.append(Finding("CG-2", u.module, g.best,
                               "enable of %s is %.1f NGD deep, over %g (en: %s)"
                               % (g.name, g.depth, NGD_MAX, g.en_name), u.name, len(g.q), True))
        for sc in SCENARIOS:
            if sc not in u.data:
                continue
            v = dcge(u, key, sc)
            if v is not None and v < DCGE_MIN:
                f = Finding("CG-3", u.module, g.best,
                            "%s changes on %.0f%% of its %d enabled cycles in %s, "
                            "under %g%% (en: %s)"
                            % (g.name, v, u.data[sc]["en"][key], sc, DCGE_MIN,
                               g.en_name), u.name, len(g.q), True)
                f.scenario, f.pct, f.enable = sc, v, g.en_name
                out.append(f)
    for c, dep in sorted(u.icg_depth.items()):
        if dep > NGD_MAX:
            out.append(Finding("CG-2", u.module, {c},
                               "ICG %s's enable is %.1f NGD deep, over %g"
                               % (c, dep, NGD_MAX), u.name))
    out += array_gate_findings(u)
    return out


def array_fanout(nl):
    """{array gate: the macros its gclk clocks}."""
    by = collections.defaultdict(list)
    for c, _, clk, _ in nl.macros:
        by[clk].append(c)
    return {c: sorted(by.get(g, [])) for c, _, g in nl.array_gates}


def array_floor(fanout):
    """An array gate's DCGE floor (DA 2026-11-28, TI-615): with
    ENFORCE_ARRAY_FANOUT_FLOOR, for a gate clocking k macro clk pins,
    floor(k) = CCV_DCGE_MIN_PCT - (CCV_DCGE_MIN_PCT - CCV_DCGE_ARRAY_MIN_PCT)
    (k - 1) / 7, i.e. 75 - 25 (k - 1) / 7, for 1 <= k <= 8, and
    CCV_DCGE_ARRAY_MIN_PCT (50) from 8 on: one macro's gate saves no more
    than a flop gate does, so it is held as one; each more it clocks earns
    it slack. Without it, the flat CCV_DCGE_ARRAY_MIN_PCT."""
    if not ENFORCE_ARRAY_FANOUT_FLOOR:
        return DCGE_ARRAY_MIN
    k = min(max(int(fanout), 1), 8)
    return DCGE_MIN - (DCGE_MIN - DCGE_ARRAY_MIN) * (k - 1) / 7.0


def array_gate_findings(u, floor=None):
    """CG-3 for an array gate (Daniel, 2026-11-28): the share of its
    enabled edges on which a macro it clocks has work, at least its floor
    (array_floor) in each scenario that enables it. A gate that closes on
    an edge one of its macros needs drops an access: MACRO-4, always."""
    out = []
    fan = array_fanout(u.nl)
    for c, _, _ in sorted(u.nl.array_gates):
        fl = floor if floor is not None else array_floor(len(fan[c]))
        for sc in SCENARIOS:
            a = u.data.get(sc, {}).get("acg", {}).get(c)
            if not a:
                continue
            en, use, miss = a
            if miss:
                out.append(Finding("MACRO-4", u.module, {c}, "array gate %s is closed on %d "
                                   "edge(s) in %s that its macro(s) %s need (an access, or "
                                   "an SRAM read's data edge)" % (c, miss, sc,
                                                                  ", ".join(fan[c])), u.name))
            if en == 0:
                continue
            v = 100.0 * use / en
            if v < fl:
                f = Finding("CG-3", u.module, {c}, "array gate %s's macros (%s) have work on "
                            "%.1f%% of its %d enabled edges in %s, under its floor %.2f%%"
                            % (c, ", ".join(fan[c]) or "none", v, en, sc, fl), u.name)
                f.scenario, f.pct, f.enable = sc, v, c
                out.append(f)
    return out


def unit_arrays(u):
    """A unit's arrays for the metrics: (macros, [(gate, fanout, DCGE)],
    [(ungated macro, its use)]), each DCGE and use the worst scenario's as
    a fraction: a gate's enabled edges with work, of those it delivers (1 in
    a scenario that never enables it: no waste); an ungated macro's edges
    with work, of all counted edges."""
    nl = u.nl
    if nl is None or not nl.macros:
        return 0, [], []
    fan = array_fanout(nl)
    on_gate = {m for ms in fan.values() for m in ms}
    gates = []
    for c, _, _ in sorted(nl.array_gates):
        vals = [a[1] / float(a[0]) for sc in SCENARIOS
                for a in [u.data.get(sc, {}).get("acg", {}).get(c)] if a and a[0]]
        gates.append((c, len(fan[c]), min(vals) if vals else 1.0))
    ung = []
    for c, _, _, _ in sorted(nl.macros):
        if c in on_gate:
            continue
        vals = [u.data[sc]["mac"].get(c, 0) / float(max(1, u.data[sc]["cycles"]))
                for sc in SCENARIOS if sc in u.data and "mac" in u.data[sc]]
        ung.append((c, min(vals) if vals else 0.0))
    return len(nl.macros), gates, ung


def array_metrics(parts_of):
    """The array clock metrics of each block (Daniel, 2026-11-28; report
    only), summed over its parts as the block budget is: `parts_of` is
    {block: [(unit_arrays() of a unit, instances)]}. Per block: N arrays,
    N array gates, arrays per gate, the ungated array clock load ratio
    (gates + ungated macros) / arrays, and the activity factor
    A = (c x gates + sum_i k_i (1 - DCGE_i)) / arrays, an ungated macro a
    gate of one that is always open (its DCGE its use), c = ARRAY_C.
    Returns ({block: metrics}, lines, failures); a failure only under
    ENFORCE_ARRAY_LOAD_RATIO."""
    out, lines, fails = {}, [], []
    for blk, items in sorted(parts_of.items()):
        n = sum(a[0] * k for a, k in items)
        if not n:
            continue
        g = sum(len(a[1]) * k for a, k in items)
        un = sum(len(a[2]) * k for a, k in items)
        fans = [f for a, _ in items for _, f, _ in a[1]]
        waste = sum(k * (f * (1.0 - d)) for a, k in items for _, f, d in a[1]) + \
            sum(k * (1.0 - x) for a, k in items for _, x in a[2])
        m = {"arrays": n, "gates": g, "ungated": un,
             "fanout": (n - un) / float(g) if g else 0.0, "fanout_max": max(fans or [0]),
             "ratio": (g + un) / float(n), "A": (ARRAY_C * g + waste) / float(n)}
        out[blk] = m
        lines.append("arrays: %-6s %d array(s), %d array gate(s), %.1f per gate (max %d), "
                     "%d ungated; ungated clock load (gates + ungated) / arrays %.2f; "
                     "activity A %.3f (c %.2f, a placeholder)"
                     % (blk, n, g, m["fanout"], m["fanout_max"], un, m["ratio"], m["A"],
                        ARRAY_C))
        if ENFORCE_ARRAY_LOAD_RATIO and m["ratio"] > ARRAY_LOAD_RATIO_MAX:
            fails.append("arrays: block %s's ungated array clock load is %.2f of its %d "
                         "arrays, over %g" % (blk, m["ratio"], n, ARRAY_LOAD_RATIO_MAX))
    return out, lines, fails


def array_parts(units, parts=()):
    """{block: [(unit_arrays(u), instances)]}: a block with RTL by its
    structural read's instances (block_parts); one without a top yet by
    its units, one per module (DCU today)."""
    _, by_letter = lint.load_blocks()
    blocknames = {b["name"] for b in by_letter.values()}
    out = collections.defaultdict(list)
    done = set()
    by = {u.name: u for u in units}
    for name, top, files, bbs in parts:
        _, inst, _, _ = block_parts(name, top, files, bbs, units)
        for mod, k, _, un in inst:
            out[name].append((unit_arrays(by[un]), k))
        done.add(name)
    seen = set()
    for u in units:
        blk = lint.classify(u.module, blocknames).block
        if blk is None or blk in done or u.module in seen or u.nl is None:
            continue
        seen.add(u.module)
        out[blk].append((unit_arrays(u), 1))
    return out


def macro4_findings(u):
    """MACRO-4 (Daniel, 2026-11-28): every hard macro's clk is the gclk of a
    ccv_common_array_cg of its own module. {macro instance: why} for each
    that is not."""
    gclk = {g for _, _, g in u.nl.array_gates}
    return {c: "macro %s (%s) is clocked by %s, not by an array gate's gclk "
               "(ccv_common_array_cg)" % (c, typ, u.nl.net_name(clk, True))
            for c, typ, clk, _ in u.nl.macros if clk not in gclk}


def array_ratchet(units, ratchet, baseline=None):
    """MACRO-4 against rtl/array-cg-ratchet.json, which only shrinks: an
    instance on it is excused; one not on it fails; an entry outside the
    baseline fails, and so does one that now meets the rule (or is gone)
    in a module some unit measures. Returns (failures, lines)."""
    baseline = ARRAY_BASELINE if baseline is None else baseline
    fails, lines = [], []
    seen = collections.defaultdict(set)
    measured = set()
    for u in units:
        if u.nl is None:
            continue
        measured.add(u.module)
        for c, why in sorted(macro4_findings(u).items()):
            seen[u.module].add(c)
            if c in ratchet.get(u.module, []):
                continue
            fails.append("MACRO-4 %s (unit %s): %s" % (u.module, u.name, why))
    for mod, insts in sorted(ratchet.items()):
        for c in insts:
            if (mod, c) not in baseline:
                fails.append("array ratchet: %s %s was not on the list when MACRO-4 was "
                             "made; the list only shrinks" % (mod, c))
            elif mod in measured and c not in seen[mod]:
                fails.append("array ratchet: %s %s now meets MACRO-4: remove it from %s"
                             % (mod, c, os.path.relpath(ARRAY_RATCHET, ROOT)))
            else:
                lines.append("array ratchet: %s %s on the raw clock, excused" % (mod, c))
    return fails, lines


def child_resets(units):
    """{module: its reset port} for every unit's module (OI-71), and, asked
    for a module with no unit, the pass-through rule (SI-31): ResetPorts."""
    return ResetPorts(units)


class ResetPorts(dict):
    """{module: its reset port}, trusted by RST-1 and RST-2 on a blackboxed
    child's cell: the parent passes its reset there unflopped, and the child
    answers for it. A unit's module is trusted on its own reset port, which
    its unit's RST-1 holds it to (OI-71). A module with no unit is trusted
    only as a pass-through (SI-31: syu_bar, wiring only, between ccv_syu and
    its three units): no state of its own, and a structural read of it, its
    children shells, shows one input reaching nothing but single-bit
    connections to its children's trusted reset ports, recursively: no
    logic, no output, no other pin, no child without a trusted port. Read
    once per module, when a blackboxed cell first asks; check-cg measures
    units in threads, so under a lock."""

    def __init__(self, units):
        super().__init__({x.module: x.spec["reset"].lstrip("!")
                          for x in units if x.spec.get("reset")})
        self.units = list(units)
        self.through, self.why = {}, {}
        self._where, self._lock = None, threading.RLock()

    def get(self, mod, default=None):
        if dict.__contains__(self, mod):
            return self[mod]
        with self._lock:
            if mod not in self.through:
                self.through[mod] = None        # a cycle trusts nothing
                self.through[mod] = self._pass_through(mod)
        r = self.through[mod]
        return default if r is None else r

    def where(self):
        """{module: file}: every rtl/ module, and every unit's file and
        blackbox (the selftest's fixtures)."""
        if self._where is None:
            fs = set(os.path.relpath(p, ROOT) for p in
                     glob.glob(os.path.join(ROOT, "rtl", "**", "*.sv"), recursive=True))
            for u in self.units:
                fs |= set(u.spec.get("files", [])) | set(u.spec.get("blackbox", {}).values())
            w = {}
            for f in sorted(fs):
                if not os.path.isfile(os.path.join(ROOT, f)):
                    continue
                src = lint.strip_comments(open(os.path.join(ROOT, f)).read())
                for _, _, n, _ in lint.module_spans(src):
                    w.setdefault(n, f)
            self._where = w
        return self._where

    def _pass_through(self, mod):
        w = self.where()
        f = w.get(mod)
        parents = [u for u in self.units if mod in u.spec.get("blackbox", {})]
        if f is None or not parents:
            self.why[mod] = "no source, or no unit blackboxes it"
            return None
        text = lint.strip_comments(open(os.path.join(ROOT, f)).read())
        span = [text[a:b] for a, b, n, _ in lint.module_spans(text) if n == mod]
        if not span or SRC_STATE_RE.search(span[0]):
            self.why[mod] = "state of its own"
            return None
        # The children of every module the read takes whole (its file's).
        kids = sorted(n for n in w if n != mod and
                      re.search(r"\b%s\s*(#|[A-Za-z_]\w*\s*\()" % re.escape(n), text))
        pkgs = []
        for u in parents:
            for x in u.spec.get("files", []):
                if x not in pkgs and x != f and re.search(
                        r"^\s*package\b", open(os.path.join(ROOT, x)).read(), re.M):
                    pkgs.append(x)
        bb = sorted({w[k] for k in kids if w[k] != f})
        try:
            st = structure("rstpass_" + mod, mod, pkgs + [f], bb)
        except SystemExit as e:
            self.why[mod] = "its structural read failed: %s" % str(e).splitlines()[-1][:200]
            return None
        m = st.mods[st.top]
        if st.own_state(st.top):
            self.why[mod] = "state of its own"
            return None
        # A reset driven straight out of a port. Yosys 0.71's read keeps a
        # $buf on a port-to-port assign, which the logic test below already
        # refuses (cg_fx_wire_out); this backstops a read that aliases them.
        outs = {b for p in m.get("ports", {}).values() if p["direction"] != "input"
                for b in p["bits"]}
        ok = []
        for pn, p in sorted(m.get("ports", {}).items()):
            if p["direction"] != "input" or len(p["bits"]) != 1 or p["bits"][0] in outs:
                continue
            b, loads, good = p["bits"][0], 0, True
            for cn, c in m.get("cells", {}).items():
                dirs = c.get("port_directions", {})
                for pin, bits in c["connections"].items():
                    if b not in bits or dirs.get(pin, "input") != "input":
                        continue
                    loads += 1
                    kid = src_name(c["type"])
                    good = good and c["type"] in st.mods and len(bits) == 1 \
                        and self.get(kid) == pin
            if loads and good:
                ok.append(pn)
        if len(ok) != 1:
            self.why[mod] = ("no input reaches only its children's reset ports" if not ok
                             else "several inputs do: %s" % ", ".join(ok))
            return None
        return ok[0]


def source_findings(u, resets=None):
    """CG-5 and RST-1, from the netlist alone (Daniel, 2026-10-18).
    CG-5: every clock gate's enable cone, and every explicit ICG's, starts
    only at the module's own flops. An input there is another module's
    logic on a path to a clock gate, whose enable must settle early, and
    that module cannot know it. RST-1: the reset port reaches nothing but the
    D pins of plain flops that capture it; every use of reset is from those."""
    nl, out = u.nl, []
    tied = DFT_PINS | straps(u.module, STRAPS_GIVEN)     # straps: Daniel, 2026-12-19
    for key, g in sorted(nl.groups.items(), key=lambda kv: kv[1].name):
        if not g.gated:
            continue
        ins = nl.cone_inputs(g.e) | (nl.cone_inputs(g.r) if g.kind == "ER" else set())
        ins -= tied     # scan_en, test_en: tied off, by name alone (Daniel, 2026-11-28)
        if ins:
            f = Finding("CG-5", u.module, g.best,
                        "enable of %s comes from input %s, not only from the module's "
                        "own flops (en: %s)" % (g.name, ", ".join(sorted(ins)),
                                                g.en_name), u.name, len(g.q))
            f.inputs, f.cone = set(ins), getattr(g, "depth", None)
            out.append(f)
    for c, en in sorted(nl.icgs):
        ins = nl.cone_inputs(en) - tied
        if ins:
            f = Finding("CG-5", u.module, {c}, "ICG %s's enable comes from input %s, not "
                        "only from the module's own flops" % (c, ", ".join(sorted(ins))), u.name)
            f.inputs, f.cone = set(ins), getattr(u, "icg_depth", {}).get(c)
            out.append(f)
    # A hard macro's enables (AR's register rev 344) the same: ce and we
    # (re and we) start only at the module's own flops. The macro registers
    # them at its edge, so their depth is an ordinary path to an endpoint,
    # check-ngd's NGD-8, not an ICG's.
    for c, pin, en in sorted(nl.macro_ens, key=str):
        ins = nl.cone_inputs(en)
        if ins:
            f = Finding("CG-5", u.module, {c}, "macro %s's %s comes from input %s, not only "
                        "from the module's own flops" % (c, pin, ", ".join(sorted(ins))), u.name)
            f.inputs = set(ins)
            out.append(f)
    if nl.rbit is not None:
        loads = nl.reset_loads(resets)
        if loads:
            name = u.spec["reset"].lstrip("!")
            out.append(Finding("RST-1", u.module, {name}, "reset %s is used before it is "
                               "flopped: %s" % (name, "; ".join(loads)), u.name))
    # RST-2 (Daniel, 2026-11-09): the module's own endpoints in one cycle.
    u.rst_own, u.rst_kids = nl.reset_endpoints(resets)
    if len(u.rst_own) > 1:
        out.append(rst2_finding(u.module, u.name, u.rst_own, set(),
                                "its own registers"))
    return out


def rst2_names(names, insts, k=6):
    ns = sorted(names)
    txt = ", ".join(("instance %s" % n) if n in insts else n for n in ns[:k])
    return txt + (" and %d more" % (len(ns) - k) if len(ns) > k else "")


def rst2_finding(module, unit, arr, insts, where):
    """An RST-2 finding from arrivals by cycle, {cycle: {endpoint}}: every
    group short of the deepest, by name, with the reset stages it lacks.
    Its registers are the shallower endpoints, an instance by its path, as
    a waiver names them."""
    deep = max(arr)
    regs, parts = set(), []
    for k in sorted(arr):
        if k == deep:
            continue
        regs |= set(arr[k])
        parts.append("cycle %d at %s, needs +%d reset stage%s"
                     % (k, rst2_names(arr[k], insts), deep - k, "s" if deep - k > 1 else ""))
    return Finding("RST-2", module, regs, "reset arrives in %d different cycles in %s, the "
                   "deepest %d (%s): %s" % (len(arr), where, deep,
                                            rst2_names(arr[deep], insts, 3), "; ".join(parts)),
                   unit)


def rst2_match(units, mod, ps):
    """The units of `mod` whose netlist parameters agree with an instance's
    (its cell's, in the parent's netlist)."""
    return [x for x in units if x.module == mod and x.nl is not None
            and all(x.nl.params.get(p) == v for p, v in ps.items())]


def reset_tree(units):
    """RST-2 across blackboxed children, at module level: a unit's own
    endpoints and, for each child it blackboxes, the stage on the child's
    reset port plus the child's own latency (the unit that measures the
    child's module at its cell's parameters), recursively, all in one
    cycle. A unit's latency is its deepest arrival; a unit with no
    endpoints, or a child with none, imposes nothing. Returns the findings,
    the lines (a child whose latency is unknown) and {unit: latency}."""
    have = [u for u in units if hasattr(u, "rst_own")]
    memo, out, lines = {}, [], []

    def lat(u, stack=()):
        if u.name in memo:
            return memo[u.name]
        if u.name in stack:
            return None
        arr = collections.defaultdict(set)
        for k, ns in u.rst_own.items():
            arr[k] |= ns
        insts = set()
        for cn, (mod, k, ps) in sorted(u.rst_kids.items()):
            ls = {lat(x, stack + (u.name,)) for x in rst2_match(have, mod, ps)}
            if len(ls) != 1:
                lines.append("RST-2: %s's child %s (%s): its reset latency is %s, so not "
                             "checked here" % (u.name, cn, mod, "unknown (no unit measured "
                             "at its parameters in this run)" if not ls else
                             "ambiguous (%s)" % sorted(ls, key=str)))
                continue
            l = ls.pop()
            if l is None:
                continue
            arr[k + l].add(cn)
            insts.add(cn)
        if len(arr) > 1 and insts:
            out.append(rst2_finding(u.module, u.name, arr, insts,
                                    "its registers and blackboxed children"))
            u.rst2_tree = True
        memo[u.name] = max(arr) if arr else None
        return memo[u.name]
    for u in have:
        lat(u)
    return out, lines, memo


def scenario_findings(u):
    """The scenarios themselves: all three, long enough, and ordered by
    input activity, so idle is idle and high is high."""
    out = []
    for sc in SCENARIOS:
        if sc not in u.data:
            out.append(Finding("CG-3", u.module, set(), "no %s scenario" % sc, u.name))
        elif u.data[sc]["cycles"] < MIN_CYCLES:
            out.append(Finding("CG-3", u.module, set(),
                               "the %s scenario counts %d cycles, under %d"
                               % (sc, u.data[sc]["cycles"], MIN_CYCLES), u.name))
    if all(sc in u.data for sc in SCENARIOS):
        a = [u.data[sc]["activity"] for sc in SCENARIOS]
        if not (a[0] < a[1] < a[2]):
            out.append(Finding("CG-3", u.module, set(),
                               "input activity is not idle < medium < high "
                               "(%.3f, %.3f, %.3f toggles per input bit per cycle)"
                               % tuple(a), u.name))
    return out


def form_check(modules, units):
    """CG-1 for each module, with the measured exception."""
    by_mod = collections.defaultdict(list)
    for u in units:
        by_mod[u.module].append(u)
    out = []
    for mod, (rel, text, first) in sorted(modules.items()):
        for line, why, regs in form_findings(text, first):
            for reg in regs:
                ok, notes, flops = bool(by_mod.get(mod)), [], 0
                for u in by_mod.get(mod, []):
                    if u.errors or not all(sc in u.data for sc in SCENARIOS):
                        ok = False
                        continue
                    flops = max(flops, len(u.reg_qs(reg)))
                    seen = False
                    for sc in SCENARIOS:
                        for name, rate in sorted(u.reg_rate(reg, sc).items()):
                            seen = True
                            if rate < DCGE_MIN:
                                ok = False
                                notes.append("%s changes on %.0f%% of %s cycles"
                                             % (name, rate, sc))
                    ok = ok and seen
                every = why.startswith("written every cycle")
                if every and ok:
                    continue
                msg = "%s:%d: %s %s" % (rel, line, reg, why)
                if every and notes:
                    msg += " (%s)" % notes[0]
                out.append(Finding("CG-1", mod, {reg}, msg, flops=flops, budgetable=every))
    return out


def coverage_check(modules, units):
    """CG-4: every flop is in a clock gate of CCV_CG_MIN_FLOPS or more, or,
    clocked every cycle, changes in at least CCV_DCGE_MIN_PCT of counted
    cycles in every scenario. Registers CG-1 already reports as written
    every cycle are judged there, not again here."""
    every, regs_of_mod = collections.defaultdict(set), {}
    for mod, (rel, text, first) in modules.items():
        regs_of_mod[mod] = module_regs(text)
        for _, why, regs in form_findings(text, first):
            if why.startswith("written every cycle"):
                every[mod] |= set(regs)
    out = []
    for u in units:
        if u.errors or not all(sc in u.data for sc in SCENARIOS):
            continue
        assigned_here = regs_of_mod.get(u.module, set())

        def name_of(q):
            # The register the RTL assigns, not a wire that aliases it.
            for n, _ in sorted(u.nl.alias.get(q, []), key=lambda a: (len(a[0]), a)):
                if any(reg_is(n, r) for r in assigned_here):
                    return n
            return u.nl.best(q)[0]
        loose = collections.defaultdict(list)
        for g in u.nl.groups.values():
            if not g.gated:
                for q in g.q:
                    loose[name_of(q)].append(q)
        for reg, qs in sorted(loose.items()):
            if any(reg_is(reg, r) for r in every.get(u.module, ())):
                continue
            mask = sum(1 << u.qpos[q] for q in qs)
            worst = None
            for sc in SCENARIOS:
                dat = u.data[sc]
                ch = changed(dat, mask)
                rate = 100.0 * ch / max(1, dat["cycles"])
                if rate < DCGE_MIN and (worst is None or rate < worst[1]):
                    worst = (sc, rate)
            if worst:
                # A waiver may name it by any alias of its flops:
                # read_slang keeps an unpacked array of nets whole
                # (cn_cm14h, 12 bits) where read_verilog split it by
                # element, so the name printed may be a child's register
                # while a waiver names the parent's array. Counted by its
                # own name alone (a bus alias may span other flops).
                names = {a[0] for q in qs for a in u.nl.alias.get(q, [])}
                out.append(Finding("CG-4", u.module, {reg},
                                   "%s: %d flop(s) in no clock gate of %d or more, changing "
                                   "on %.0f%% of %s cycles" % (reg, len(qs), MIN_FLOPS,
                                                               worst[1], worst[0]),
                                   u.name, len(qs), True, also=names))
    return out


# == The budget ================================================================

_INNER = None


def inner_helpers():
    """The modules declared inner helpers: a <module>.ngd.json beside the RTL
    with "inner": true (check-ngd's NGD-4), timed as their parents' logic."""
    global _INNER
    if _INNER is None:
        _INNER = set()
        for f in glob.glob(os.path.join(ROOT, "rtl", "**", "*.ngd.json"), recursive=True):
            d = json.load(open(f))
            if d.get("inner"):
                _INNER.add(d["module"])
    return _INNER


# == Sum of parts (Daniel, 2026-11-06) ========================================
# A whole block cannot be synthesised within the gate's runtime and memory,
# so nothing above a module is: a block's numbers are the sum of its
# modules' unit measurements, each at the parameters the block instantiates
# it with, over a structural read of the hierarchy (Structure). The read is
# Yosys's front end and `hierarchy`, then `proc` and `chformal -remove`,
# which only turn processes and assertions into cells so the netlist can be
# written and a module's own flops seen. No `opt`, `synth`, `techmap` or
# `abc` runs on it, and nothing flattens a child into its parent. A file of
# leaves only -- modules that instantiate no module of the read -- is read
# -lib, its modules ports alone: elaborating a big leaf costs about as much
# as reading it (ooe_rs: 29 s to read and elaborate, 28 more at its unit's
# parameters, 30 for proc), and only its instances' parameters are needed,
# which its parent's elaboration evaluates. Modules read whole are read
# -defer, elaborated once, at their instances' parameters. The front end
# dominates: ooe_rename's hierarchy with ooe_freelist read whole and its
# leaves -lib took 311 s, of which proc about 4%; no synthesis runs.


def read_cmds(files, blackbox=(), params=None, top=None, defines=(), lib=()):
    """A read of a hierarchy whole (ccv_slang): the files, those in `lib`
    and the library cells (`blackbox`) as shells, `params` on `top`. slang
    flattens what it elaborates; cg.Structure reads a hierarchy level by
    level instead."""
    full = ["rtl/ccv_assert_pkg.sv"] + [f for f in files if f not in lib]
    return [slang.read_cmd(full, top, params, defines,
                           slang.shells(full, [f for f in files if f in lib] + list(blackbox)))]


def slang_modules(files):
    """Every module the files define."""
    return sorted({n for f in files for n in slang.modules_of(f)})


STRUCT_CMDS = ["proc", "chformal -remove"]
# A module's own storage after `proc`: its flops, latches and memories; and
# in its source, for a module read -lib.
OWN_STATE_RE = re.compile(r"^\$(?:\w*dff\w*|\w*dlatch\w*|sr|mem\w*)$")
SRC_STATE_RE = re.compile(r"\balways_ff\b|\balways_latch\b|\balways\s*@\s*\(\s*(?:pos|neg)edge\b")


def src_name(mod):
    """A module's source name from Yosys's name for one parameterisation:
    $paramod\\<module>\\..., or $paramod$<sha1>\\<module> when its
    parameter string is long (OI-69)."""
    m = re.match(r"^\$paramod(?:\$[0-9a-f]+)?\\([^\\]+)", mod)
    return m.group(1) if m else mod.lstrip("\\")


def norm_params(pv):
    """Parameter values as Yosys wrote them, comparable across reads: a bit
    string as its integer, anything else as written."""
    out = {}
    for k, v in (pv or {}).items():
        v = str(v)
        out[k] = int(v, 2) if re.fullmatch(r"[01]+", v) else v.strip()
    return out


def dependent_defaults(text, names):
    """The parameters of a module (its source `text`) whose default names
    another of its parameters (`names`), so is not one value whatever the
    others are; one whose default is not found counts as dependent."""
    out = set()
    for p in names:
        m = re.search(r"\b%s\s*=(?!=)" % re.escape(p), text)
        if not m:
            out.add(p)
            continue
        depth, k, expr = 0, m.end(), []
        while k < len(text):
            ch = text[k]
            if ch in "([{":
                depth += 1
            elif ch in ")]}":
                if depth == 0:
                    break
                depth -= 1
            elif ch in ",;" and depth == 0:
                break
            expr.append(ch)
            k += 1
        ids = set(re.findall(r"(?<!['$\w])[A-Za-z_]\w*", "".join(expr)))
        if ids & (set(names) - {p}):
            out.add(p)
    return out


class Structure:
    """A hierarchy read structurally (see above): each module as Yosys
    derives it at its parameters, its instances, and whether it holds state
    of its own. Modules read -lib are leaves whose instances carry their
    parameter overrides. `top` is the read's top, as the netlist names it."""

    def __init__(self, name, top, files, blackbox=(), params=None, defines=(), keep=(),
                 build=None, extra=()):
        """`build`: the caller's own build directory (check-ngd's, build/ngd),
        so no check writes under another's, which the gate may clear once
        that check is done; check-cg's by default."""
        self.name, self.files, self.blackbox = name, list(files), list(blackbox)
        self.params, self.defines = params, list(defines)
        texts, where = {}, {}
        for f in files:
            src = lint.strip_comments(open(os.path.join(ROOT, f)).read())
            for a, b, n, _ in lint.module_spans(src):
                texts[n], where[n] = src[a:b], f
        self.src_state = {n: bool(SRC_STATE_RE.search(t)) for n, t in texts.items()}
        self.texts = texts
        inst = {n: any(re.search(r"\b%s\s*(#|[A-Za-z_]\w*\s*\()" % re.escape(m), t)
                       for m in texts if m != n) for n, t in texts.items()}
        lib = set()
        for f in files:
            mods = [n for n, w in where.items() if w == f]
            raw = lint.strip_comments(open(os.path.join(ROOT, f)).read())
            if (mods and not any(inst[n] or n == top or n in keep for n in mods)
                    and not re.search(r"\b(package|interface)\b", raw)):
                lib.add(f)
        self.lib_files = lib
        self.where, self.keep, self.extra = where, set(keep), list(extra)
        self.bbmods = {}
        for f in self.blackbox:
            for n in slang.modules_of(f):
                self.bbmods.setdefault(n, f)
        work = os.path.join(build or BUILD, "struct_" + name)
        os.makedirs(work, exist_ok=True)
        self.work = work
        libmods = {n for n, w in where.items() if w in lib}
        t0 = time.time()
        # Level by level (ccv_slang): each module derived at its instances'
        # parameters is read alone, every other module a shell, so each
        # child is a cell carrying its every parameter's value; a child
        # read whole is then read at those. Named as Yosys's hierarchy named
        # them, $paramod\<module>\<p>=<v>..., the top by its own name.
        self.mods, self.leaf, self.lib = {}, set(), set()
        self.cmds = None
        self.top = top
        todo = [(top, None, dict(params or {}))]
        named = {}
        while todo:
            mod, mn, pv = todo.pop()
            if mn in self.mods:
                continue
            kind = "lib" if mod in self.bbmods else ("leaf" if mod in libmods else "full")
            m = self._level(mod, pv if mn is None else
                            {k: slang.sv_value(v) for k, v in pv.items()},
                            shell_self=(kind != "full"))
            if mn is None:
                # The top: its values from a probe, as a unit's (stamp_params).
                mn = top
                m["parameter_default_values"] = self._probe(top, pv)
            else:
                m["parameter_default_values"] = pv
                m.setdefault("attributes", {}).pop("top", None)
            if kind != "full":
                m.setdefault("attributes", {})["blackbox"] = "1"
                m["cells"] = {}
                (self.lib if kind == "lib" else self.leaf).add(mn)
            self.mods[mn] = m
            for cn, c in m.get("cells", {}).items():
                t = c["type"].lstrip("\\")
                if t not in texts and t not in self.bbmods:
                    continue
                cp = c.get("parameters", {})
                key = (t, tuple(sorted(cp.items())))
                if key not in named:
                    named[key] = "$paramod\\%s%s" % (t, "".join(
                        "\\%s=%s" % kv for kv in sorted(cp.items()))) if cp else t
                c["type"] = named[key]
                todo.append((t, named[key], cp))
        self.mods[top].setdefault("attributes", {})["top"] = "1"
        self.seconds = time.time() - t0
        # Read: nothing reads the files again (DA, 2026-11-09).
        clean_unit_build(work)

    def level_files(self, mod, keep=(), shell_self=False):
        """The read's files for `mod`'s level: every module a shell but `mod`
        (unless `shell_self`) and `keep` (inner helpers, timed as its logic);
        library cells too."""
        whole = set(keep) | (set() if shell_self else {mod})
        fs = [slang.shell(f, whole) for f in ["rtl/ccv_assert_pkg.sv"] + self.files]
        return fs + slang.shells(fs, self.blackbox)

    def level_cmds(self, mn, keep=()):
        """The read of level `mn` (a name in self.mods) alone, its children
        shells but `keep`, at its parameters: what check-ngd's time_level
        synthesises."""
        mod = src_name(mn)
        pv = self.mods[mn].get("parameter_default_values") or {}
        pv = dict(self.params or {}) if mn == self.top else \
            {k: slang.sv_value(v) for k, v in pv.items()}
        return [slang.read_cmd(self.level_files(mod, keep), mod, pv, self.defines),
                "hierarchy -top %s" % mod]

    def _level(self, mod, pv, shell_self=False):
        jf = os.path.join(self.work, "level_%s.json" % hashlib.sha1(
            repr((mod, sorted(pv.items()), shell_self)).encode()).hexdigest()[:16])
        cmds = [slang.read_cmd(self.level_files(mod, shell_self=shell_self), mod, pv,
                               self.defines), "hierarchy -top %s" % mod] + STRUCT_CMDS + \
            self.extra
        r = yosys_json(cmds, jf)
        if r.returncode:
            raise SystemExit("check-cg: %s: the structural read of %s failed:\n%s"
                             % (self.name, mod, (r.stdout + r.stderr)[-2000:]))
        return json.load(open(jf))["modules"][mod]

    def _probe(self, mod, pv):
        jf = os.path.join(self.work, "probe_%s.json" % mod)
        r = yosys_json(slang.probe(mod, ["rtl/ccv_assert_pkg.sv"] + self.files, pv,
                                   self.defines, self.blackbox), jf)
        if r.returncode:
            raise SystemExit("check-cg: %s: the parameters of %s failed:\n%s"
                             % (self.name, mod, (r.stdout + r.stderr)[-2000:]))
        return slang.probe_params(json.load(open(jf)))

    def cells(self, mn):
        """[(instance, module)] for each design child of `mn`, library cells
        aside."""
        return sorted((cn, c["type"]) for cn, c in self.mods[mn].get("cells", {}).items()
                      if c["type"] in self.mods and c["type"] not in self.lib)

    def own_state(self, mn):
        if mn in self.leaf:
            return self.src_state.get(src_name(mn), True)
        return any(OWN_STATE_RE.match(c["type"]) for c in self.mods[mn].get("cells", {}).values())

    def key(self, mn, cell=None):
        """What a unit must measure to stand for an instance: ("full",
        module, every parameter's value) for a module Yosys derived or read
        whole, ("ov", module, the instance's overrides) for a leaf read -lib
        and not derived, whose cell carries them. `cell` is the instance in
        its parent, (parent, name); None for the top."""
        if cell is not None and mn in self.leaf and not mn.startswith("$paramod"):
            c = self.mods[cell[0]]["cells"][cell[1]]
            return ("ov", src_name(mn), tuple(sorted(norm_params(c.get("parameters")).items())))
        return ("full", src_name(mn),
                tuple(sorted(norm_params(self.mods[mn].get("parameter_default_values")).items())))

    def matches(self, key, ukey):
        """Whether a unit (unit_key) measures an instance (key) at its
        parameters. A full key, every value equal. An override key, each
        override equal to the unit's value; a parameter the instance leaves
        at its default equal to the unit's when the unit sets it, the
        default being one value (no other parameter in it); and one both
        leave at the default equal, as a function of the others."""
        kind, mod, vals = key
        umod, ufull, uset, udefs = ukey
        if mod != umod or udefs:
            return False
        uf = dict(ufull)
        if kind == "full":
            return dict(vals) == uf
        ov = dict(vals)
        if set(ov) - set(uf):
            return False
        base = norm_params(self.mods.get(mod, {}).get("parameter_default_values"))
        dep = dependent_defaults(self.texts.get(mod, ""), list(uf))
        for p, uv in uf.items():
            if p in ov:
                if ov[p] != uv:
                    return False
            elif p in uset and (p in dep or base.get(p) != uv):
                return False
        return True

    def reachable(self, start=None):
        """Every module under `start` (the top), library cells aside."""
        out, todo = [], [start or self.top]
        while todo:
            mn = todo.pop()
            if mn in out:
                continue
            out.append(mn)
            todo += [t for _, t in self.cells(mn)]
        return out


def net_key_info(mods):
    """What unit_key reads of a netlist's modules: each module's parameter
    values, and which is the top."""
    return ({n: v.get("parameter_default_values") for n, v in mods.items()},
            next((n for n, v in mods.items() if v.get("attributes", {}).get("top")), None))


def unit_key(spec, netlist):
    """What a unit measures: its module, every parameter's value as its own
    netlist (`netlist`, the unit's synthesised JSON, or its net_key_info,
    kept once the file is cleaned away) records it, the names its params
    set, and its defines. A unit read with defines stands for no instance:
    a block is read without."""
    if isinstance(netlist, str):
        netlist = net_key_info(json.load(open(netlist))["modules"])
    pdv, top = netlist
    # As the netlist's own module when it has one by that name, else its top.
    m = pdv[spec["module"]] if spec["module"] in pdv else pdv[top]
    return (spec["module"],
            tuple(sorted(norm_params(m).items())),
            frozenset(spec.get("params") or {}), tuple(spec.get("defines", [])))


def show_key(key):
    kind, mod, ps = key[:3]
    s = "%s #(%s)" % (mod, ", ".join("%s=%s" % kv for kv in ps) or "defaults")
    if len(key) > 3 and key[3]:
        s += " with %s" % ", ".join(key[3])
    return s


def find_unit(st, key, keyed):
    """The first of `keyed`, [(unit, unit_key)], that measures an instance
    of key `key` in structure `st`."""
    return next((u for u, k in keyed if st.matches(key, k)), None)


def unit_regs(u):
    """A unit's flops per register name, from its replayed netlist: by its
    scoped name (a generate's way kept) and by its base name, as a finding
    names one or the other (OI-89)."""
    regs = collections.Counter()
    for q in u.nl.flops:
        names = set()
        for n, _ in u.nl.alias.get(q, []):
            n = re.sub(r"(\[\d+\])+$", "", n)
            names |= {n, n.split(".")[-1]}
        for n in names:
            regs[n] += 1
    return regs


def cg_keyed(units):
    # Kept per unit, for its spec as it stands (a copy read otherwise is
    # another unit): the block budget and RST-2 both look units up.
    for u in units:
        if u.nl is not None and getattr(u, "_ukey", (None,))[0] is not u.spec:
            u._ukey = (u.spec, unit_key(u.spec, u.nl.key_info))
    return [(u, u._ukey[1]) for u in units if u.nl is not None]


_STRUCTS = {}


def structure(name, top, files, blackbox):
    """A block's structural read, once per run: the block budget and RST-2
    both walk it."""
    k = (name, top, tuple(files), tuple(blackbox))
    if k not in _STRUCTS:
        _STRUCTS[k] = Structure(name, top, files, blackbox)
    return _STRUCTS[k]


def block_parts(name, top, files, blackbox, units):
    """A block's flops as the sum of its parts: the structural read of its
    hierarchy, and for each instance the unit that measures its module at
    the instance's parameters. A unit counts every flop of its netlist, the
    children it flattens included, so only the children it blackboxes (its
    "blackbox") are walked on. An instance with state of its own and no unit
    at its parameters is a failure naming both; one with none (wiring, an
    inner helper) counts nothing and its children are walked. Returns the
    total, the instances as [(module, multiplicity, flops per register,
    unit)], the failures and the structure."""
    st = structure("blk_" + name, top, files, blackbox)
    keyed = cg_keyed(units)
    mult, missing = collections.Counter(), collections.OrderedDict()

    def walk(mn, cell, path):
        key = st.key(mn, cell)
        u = find_unit(st, key, keyed)
        if u is not None:
            mult[u.name] += 1
            bb = set(u.spec.get("blackbox", {}))
            kids = [(cn, t) for cn, t in st.cells(mn) if src_name(t) in bb]
        else:
            if st.own_state(mn):
                missing.setdefault(key, []).append(path or src_name(mn))
            kids = st.cells(mn)
        for cn, t in kids:
            walk(t, (mn, cn), "%s.%s" % (path, cn) if path else cn)
    walk(st.top, None, "")
    by = {u.name: u for u in units}
    fails = []
    for key, paths in missing.items():
        others = sorted(show_key((None,) + k[:2] + (k[3],)) for _, k in keyed if k[0] == key[1])
        fails.append("block %s: %s, instantiated as %s, has flops and no clock-gating unit at "
                     "its parameters, so its flops are not counted (units measure it at: %s)"
                     % (name, show_key(key), ", ".join(paths[:3]) + (
                         " and %d more" % (len(paths) - 3) if len(paths) > 3 else ""),
                        "; ".join(others) or "none"))
    inst = [(by[n].module, k, unit_regs(by[n]), n) for n, k in mult.items()]
    total = sum(len(by[n].nl.flops) * k for n, k in mult.items())
    return total, inst, fails, st


def block_reset(name, top, files, blackbox, units):
    """RST-2 over an assembled block (Daniel, 2026-11-09), on block_parts'
    structural read and unit lookup: each instance with a unit arrives at
    its own endpoints' cycle and, for each child its unit blackboxes, at
    the stage on that child's reset port plus the child's latency, at the
    child's parameters, recursively; a level with no state of its own (a
    wrapper, wiring) hands the reset on unflopped, so each child fed
    straight from one of its inputs arrives at its own latency. Every level
    in one cycle, or a finding names the shallower instances and the reset
    stages each lacks. Returns the findings and the block's latency. When
    the latency is None, RESET_WHY[name] says where a child's reset stops
    short of the top's inputs (an interim top's test-port reset the wrapper
    leaves unconnected, ccv_ooe's today), for RST-2 global's line (Q-37)."""
    st = structure("blk_" + name, top, files, blackbox)
    cut, cutp = [], []
    keyed = cg_keyed(units)
    resets = child_resets(units)
    out = []

    def join(path, cn):
        return "%s.%s" % (path, cn) if path else cn

    def lat(mn, cell, path):
        """(latency or None, the reset ports it came in on: a frozenset, as a
        level's children may reset from more than one of its inputs, ccv_ooe's
        clock gate from rst_n and the rest from tp_ooe_rst_r00h; Q-37)"""
        u = find_unit(st, st.key(mn, cell), keyed)
        arr, insts = collections.defaultdict(set), set()
        if u is not None:
            if not hasattr(u, "rst_own"):
                return None, frozenset()
            for k, ns in u.rst_own.items():
                arr[k] |= {join(path, n) if path else n for n in ns}
            bb = set(u.spec.get("blackbox", {}))
            for cn, t in st.cells(mn):
                if src_name(t) not in bb:
                    continue
                kp = join(path, cn)
                l, _ = lat(t, (mn, cn), kp)
                kid = u.rst_kids.get(cn)
                if l is not None and kid is not None:
                    arr[kid[1] + l].add(kp)
                    insts.add(kp)
            mod, port = u.module, (u.spec.get("reset") or "").lstrip("!") or None
            port = frozenset([port] if port else [])
            done = getattr(u, "rst2_tree", False)
        else:
            m = st.mods[mn]
            inbit = {b: n for n, p in m.get("ports", {}).items() if p["direction"] == "input"
                     for b in p["bits"]}
            ports = set()
            for cn, t in st.cells(mn):
                kp = join(path, cn)
                l, rps = lat(t, (mn, cn), kp)
                if l is None:
                    continue
                # Every reset port the child's endpoints come in on must be
                # one of this level's inputs, or the child does not count, and
                # each one that is not is a cut (a port with none known is one
                # too, which no .tp.txt can list).
                bad = []
                for rp in sorted(rps) or [None]:
                    bits = m["cells"][cn]["connections"].get(rp or "", [])
                    if rp and len(bits) == 1 and bits[0] in inbit:
                        continue
                    bad.append(rp)
                    cutp.append((src_name(t), rp, "%s's %s" % (kp, rp or "reset")))
                    cut.append(("%s's %s" % (kp, rp) if rp else kp + "'s") + (
                        ", which carries its reset, is %s" % (
                            "unconnected" if not bits
                            else "tied to %s" % "".join(str(b) for b in bits)
                            if all(isinstance(b, str) for b in bits)
                            else "driven inside %s, not from its input" % src_name(mn))
                        if rp else " reset port is not known"))
                if bad:
                    continue
                arr[l].add(kp)
                insts.add(kp)
                ports |= {inbit[m["cells"][cn]["connections"][rp][0]] for rp in rps}
            mod, port, done = src_name(mn), frozenset(ports), False
        if len(arr) > 1 and insts and not done:
            out.append(rst2_finding(mod, u.name if u else None, arr, insts,
                                    "block %s at %s" % (name, path or top)))
        return (max(arr) if arr else None), port
    l, _ = lat(st.top, None, "")
    if l is None:
        RESET_WHY[name] = ("no reset path from the top's rst_n: " + "; ".join(cut[:3])
                           if cut else "no unit's reset endpoints reach the top")
        tp = [(w, tp_listed(files, m, rp)) for m, rp, w in cutp]
        if tp and all(f for _, f in tp):
            RESET_TP[name] = "; ".join(sorted({"%s, listed in %s" % x for x in tp}))
        else:
            RESET_TP.pop(name, None)
    else:
        RESET_WHY.pop(name, None)
        RESET_TP.pop(name, None)
    return out, l


RESET_WHY = {}
# AR 601: a block whose every cut reset is a test port its interim top's
# <module>.tp.txt lists: RST-2 global reports it "unmeasured: test-port
# reset", neither pass nor fail. Keyed to the .tp.txt entry, so it ends in
# the push that removes the port. block name -> the ports and their lists.
RESET_TP = {}


def tp_listed(files, mod, port):
    """The .tp.txt (relative to ROOT) beside one of `files`, named for
    module `mod`, that lists `port` on a line of its own (blank lines and
    # comments skipped, as ccv_links.interim_top reads it), or None."""
    for d in sorted({os.path.dirname(f) for f in files}):
        tp = os.path.join(d, "%s.tp.txt" % mod)
        if os.path.isfile(os.path.join(ROOT, tp)):
            with open(os.path.join(ROOT, tp)) as fh:
                if port in {l.strip() for l in fh if not l.lstrip().startswith("#")}:
                    return tp
    return None


def rst_lat():
    """CCV_RST_LAT from params, the one reset depth every RTL block top and
    every repeater kind must reach (TI-961, AR 597 (1), Q-37), or None
    while params holds none: then the global balance is report-only."""
    try:
        return int(param("CCV_RST_LAT"))
    except KeyError:
        return None


# The selftest's fixtures are no RTL tops of the design: while it runs, the
# global balance is report-only unless a control names its depth, whatever
# params' CCV_RST_LAT says (TI-975: at 2, seven passing fixtures failed).
FIXTURE_LAT = False


def policy_lat(want_lat=None):
    """The depth policy() holds RST-2 global to: want_lat when given, else
    params' CCV_RST_LAT, or None (report-only) in the selftest (TI-975)."""
    if want_lat is not None:
        return want_lat
    return None if FIXTURE_LAT else rst_lat()


def reset_global(units, blocks, want=None, tree=None, why=None, tp=None):
    """The global balance (RST-2 across blocks, Q-37): each block's latency
    and each repeater kind's, and the spread. With `want` (CCV_RST_LAT;
    TI-961, AR 598 (2), superseding AR 597 (a)), each one's own reset
    stages plus the reset tree's stages to it, from the top's rst_n, must
    equal it, a shallower one padding itself, and a block whose latency is
    not measured fails too; without, report-only. `tree` maps a line's key
    ("block <name>", "repeater <name>") to the tree's stages; none is built
    until block z exists, so every receiver's is 0 today (AR 598 (2)).
    A block whose latency is not measured is listed in either mode, with
    `why` (block_reset's RESET_WHY), so it is seen before CCV_RST_LAT fails
    it. A block in `tp` (block_reset's RESET_TP: every cut reset is a test
    port its interim top's .tp.txt lists) reads "unmeasured: test-port
    reset", neither pass nor fail, in either mode (AR 601). Returns (lines,
    failures)."""
    tree = tree or {}
    why = RESET_WHY if why is None else why
    tp = RESET_TP if tp is None else tp
    lat = {}
    for name, l in sorted(blocks.items()):
        lat["block " + name] = l
    for u in units:
        # A repeater the design instantiates (rtl/top/rpt-units.json, from
        # gen-top) is held to the depth; a bench's own repeater unit (test/cg's
        # rpt, at the module's default RST_STAGES) is no instance of the
        # design's, and its own RST-1 and RST-2 are still checked (TI-972).
        if (u.module == RPT and getattr(u, "rst_own", None)
                and getattr(u, "src", None) == RPT_UNITS_REL):
            lat["repeater %s" % u.name] = max(u.rst_own)
    def say(k, v):
        if v is not None:
            return "reset arrives at cycle %s" % v
        b = k.split(" ", 1)[1] if k.startswith("block ") else None
        if b in tp:
            return ("unmeasured: test-port reset (%s), neither pass nor fail until the port "
                    "leaves the list (AR 601)" % tp[b])
        w = why.get(b) if b else None
        return "reset depth not measured" + (" (%s)" % w if w else "")
    lines = ["RST-2 global: %-40s %s" % (k, say(k, v)) for k, v in sorted(lat.items())]
    vals = {v for v in lat.values() if v is not None}
    spread = ("%d cycle(s), %d to %d" % (max(vals) - min(vals), min(vals), max(vals))
              if vals else "unknown")
    if want is None:
        lines.append("RST-2 global: spread %s over %d block(s) and repeater(s); report-only, "
                     "not failed, until params holds CCV_RST_LAT (Q-37)" % (spread, len(lat)))
        return lines, []
    fails = []
    for k, v in sorted(lat.items()):
        if v is None and k.startswith("block ") and k.split(" ", 1)[1] in tp:
            continue
        if v is None:
            fails.append("RST-2 global: %s: its %s, so it cannot be held to CCV_RST_LAT %d "
                         "(AR 598, Q-37)" % (k, say(k, v).replace("reset depth", "reset depth is"),
                                             want))
            continue
        t = tree.get(k, 0)
        if v + t != want:
            fails.append("RST-2 global: %s: reset arrives at cycle %d (%d own + %d tree), "
                         "CCV_RST_LAT is %d: %s (every RTL top and repeater at the one depth "
                         "from the top's rst_n, a shallower one padding itself; AR 598, Q-37)"
                         % (k, v + t, v, t, want,
                            "needs +%d reset stage(s)" % (want - v - t) if v + t < want
                            else "%d reset stage(s) over" % (v + t - want)))
    lines.append("RST-2 global: spread %s over %d block(s) and repeater(s), held to "
                 "CCV_RST_LAT %d (Q-37)" % (spread, len(lat), want))
    return lines, fails


INTERIM_SUMS = os.path.join(ROOT, "tools", "interim-sums.json")


def interim_sums(path=None):
    """(entries, fails) from tools/interim-sums.json (MA 630, DI-272): the
    interim tops whose block sums an architect has ruled on, {"<block>":
    {"by": "<the ruling>", ...}}. A listed interim top joins the block sums
    and the block read; an unlisted one stays out (OA 522)."""
    path = path or INTERIM_SUMS
    if not os.path.exists(path):
        return {}, []
    try:
        d = json.load(open(path))
    except ValueError as e:
        return {}, ["%s: not JSON: %s" % (os.path.relpath(path, ROOT), e)]
    d = {k: v for k, v in d.items() if not k.startswith("_")}
    fails = ["%s: %s cites no ruling (\"by\": the architect's row that ruled its sums)"
             % (os.path.relpath(path, ROOT), b) for b, v in sorted(d.items())
             if not isinstance(v, dict) or not str(v.get("by", "")).strip()]
    return {b: v for b, v in d.items() if isinstance(v, dict) and str(v.get("by", "")).strip()}, fails


def summed(interim, listed):
    """Whether a block top joins the block sums: an assembled top always, an
    interim one only when tools/interim-sums.json lists it."""
    return not interim or listed


def interim_sums_check(sums, state):
    """(fails, lines) for the listed interim tops. state maps a block to True
    (its top is interim), False (its top is assembled: the entry is spent,
    and refused until removed) or None (no ccv_<block> in rtl/ yet)."""
    fails, lines = [], []
    for b in sorted(sums):
        st = state.get(b)
        if st is None:
            lines.append("interim sums: %s listed (%s), but rtl/ holds no ccv_%s yet"
                         % (b, sums[b]["by"], b))
        elif st:
            lines.append("interim sums: ccv_%s, an interim top, summed per module over its "
                         "children (%s)" % (b, sums[b]["by"]))
        else:
            fails.append("tools/interim-sums.json lists %s, but ccv_%s lists no test port: it "
                         "is an assembled block, summed anyway, so drop the entry" % (b, b))
    return fails, lines


def interim_state(modules=None):
    """{block: True, False or None} for every block that tools/interim-sums.json
    lists: whether its top in rtl/ is interim (see interim_sums_check)."""
    sums, _ = interim_sums()
    defined = {}
    for path in sorted(glob.glob(os.path.join(ROOT, "rtl", "**", "*.sv"), recursive=True)):
        rel = os.path.relpath(path, ROOT)
        if rel.startswith(DESIGN_SKIP):
            continue
        for _, _, n, _ in lint.module_spans(lint.strip_comments(open(path).read())):
            defined[n] = rel
    return {b: (links.interim_top(os.path.join(ROOT, os.path.dirname(defined["ccv_%s" % b])), b)
                if "ccv_%s" % b in defined else None) for b in sums}


def partitions(modules, sums=None):
    """The blocks with RTL, each as (name, top, files, blackboxes): a block
    whose top, ccv_<block>, is written by hand rather than generated as a
    stub. The partition is its hardening wrapper, the block and its
    repeaters, where one is generated. An interim top joins only when
    tools/interim-sums.json lists it (MA 630)."""
    sums = interim_sums()[0] if sums is None else sums
    blocks = json.load(open(os.path.join(ROOT, "params", "blocks.json")))
    names = [b["name"] for b in (blocks["blocks"] if isinstance(blocks, dict) else blocks)]
    files, defined = [], {}
    for path in sorted(glob.glob(os.path.join(ROOT, "rtl", "**", "*.sv"), recursive=True)):
        rel = os.path.relpath(path, ROOT)
        if rel.startswith(DESIGN_SKIP):
            continue
        files.append(rel)
        for _, _, n, _ in lint.module_spans(lint.strip_comments(open(path).read())):
            defined[n] = rel
    out = []
    for b in names:
        if "ccv_%s" % b not in defined:
            continue
        # An interim top (its ccv_<b>.tp.txt lists a test port) is no
        # assembled block yet: OA 522 keeps it out of the block sums, unless
        # an architect has ruled its sums per module over its children and
        # tools/interim-sums.json lists it (MA 630, DI-272).
        if not summed(links.interim_top(os.path.join(ROOT, os.path.dirname(defined["ccv_%s" % b])), b),
                      b in sums):
            continue
        wrap = os.path.join("rtl", "top", "wrap", "ccv_%s_w.sv" % b)
        top = "ccv_%s_w" % b if os.path.exists(os.path.join(ROOT, wrap)) else "ccv_%s" % b
        fs = files + ([wrap] if top.endswith("_w") else [])
        out.append((b, top, fs, ["rtl/ctech/sim/%s.sv" % ICG, ARRAY_CG_FILE] + macro_files()))
    return out


def macro_files():
    """The hard macros' behavioural views (rtl/macro/), as a block's or a
    unit's blackboxes: ports only, so a macro's storage is never flops."""
    return sorted(os.path.relpath(f, ROOT) for f in
                  glob.glob(os.path.join(ROOT, "rtl", "macro", "*.sv")))


def reg_base(r):
    """A register's name without its generate scope or bit select."""
    return re.sub(r"(\[[\d:,]+\])+$", "", r.split(".")[-1])


def rpt_control(f):
    """A finding about a repeater's control pulses, its flopped reset or a
    boundary stage's lead slice only: the wrapper's budget takes it
    (RPT_CONTROL, RPT_BOUNDARY)."""
    return f.module == RPT and f.budgetable and f.regs and all(
        reg_base(r) in RPT_CONTROL + RPT_BOUNDARY for r in f.regs)


def module_budget(findings, units, waivers=(), arrivals=None):
    """Each unit may leave the larger of CCV_CG_BUDGET_PCT of its flops and
    fewer than CCV_CG_MODULE_FLOPS flops outside the rules: its budgetable
    findings are taken smallest first while they fit. A finding of a module
    measured in several units is excused only if every one takes it. A
    repeater's control pulses are not its own to take: they count against
    its wrapper's budget (status "wrapper"). A finding a waiver in
    `waivers` takes (accepted_waiver) spends no module allowance: it is left
    for that waiver. A lead-, credit- or block-marked waiver's flops count
    against the block's 2% (RI-75, RA-167); an unmarked one's leave both
    (WI-125, IN-155, WA rev 264: a signed waiver wins over the allowance,
    so a register the allowance would take can be waived). Returns a line
    per unit."""
    for f in findings:
        if f.status == "open" and rpt_control(f):
            f.status = "wrapper"
    cand = [f for f in findings if f.status == "open" and f.budgetable
            and accepted_waiver(f, waivers, arrivals) is None]
    seen, taken, lines = collections.defaultdict(set), collections.defaultdict(set), []
    for u in units:
        if u.errors or u.nl is None:
            continue
        total = len(u.nl.flops)
        allow = max(total * BUDGET_PCT / 100.0, MODULE_FLOPS - 1)
        groups = {}
        for k, f in enumerate(cand):
            if f.module != u.module or (f.unit is not None and f.unit != u.name):
                continue
            seen[k].add(u.name)
            g = groups.setdefault(charge_key(f), [unit_flops(u, f), f.rule, sorted(f.regs), []])
            g[3].append(k)
        # One register's flops are taken once, with every finding on them
        # (charge_key: a CG-3 gate short in two scenarios; WI-123 (6)).
        used = count = 0
        for n, _, _, ks in sorted(groups.values()):
            if used + n > allow:
                break
            used += n
            count += len(ks)
            for k in ks:
                taken[k].add(u.name)
        wrap = sum(unit_flops(u, f) for f in findings if f.status == "wrapper"
                   and f.module == u.module and f.unit in (None, u.name))
        if groups or wrap:
            lines.append("module budget: unit %-12s %5d flops, %4.1f allowed, %d auto-waived "
                         "in %d finding(s)%s" % (u.name, total, allow, used, count,
                                                 "; %d control flops to its wrapper's budget"
                                                 % wrap if wrap else ""))
    for k, f in enumerate(cand):
        if seen[k] and seen[k] <= taken[k]:
            f.status = "module"
    return lines


def took_flops(el, f):
    """A finding's flops in a block (block_parts' `inst`): in every instance
    of its module, as the instance's unit measured them. A finding of one
    unit counts in that unit's instances only, at the flops its module
    budget took (f.flops); one of no unit (CG-1's form) by its registers'
    names in each instance's unit. A register in a generate is its own
    way's (g_slot[0].x, not every slot's x, OI-89): the longest suffix of its
    scoped name the module has, else its base name (a child instance's). A
    name with a bit range counts those bits only (RI-13)."""
    def key(r, regs):
        parts = re.sub(r"(\[[\d:,]+\])+$", "", r).split(".")
        for k in range(len(parts) - 1):
            if ".".join(parts[k:]) in regs:
                return ".".join(parts[k:])
        return parts[-1]
    def bits(r):
        """The bits a register name's trailing range selects ([hi:lo] or
        [i]), or None for the whole vector (RI-13)."""
        m = re.search(r"\[(\d+)(?::(\d+))?\]$", r)
        if not m:
            return None
        hi, lo = int(m.group(1)), int(m.group(2) if m.group(2) else m.group(1))
        return abs(hi - lo) + 1

    def count(regs):
        whole, part = set(), collections.Counter()
        for r in f.regs:
            x, n = key(r, regs), bits(r)
            if n is None:
                whole.add(x)
            else:
                part[x] += n
        # A finding on part of a vector counts only the bits it names, as the
        # replayed netlist does, never more than the vector has (RI-13).
        return (sum(regs.get(x, 0) for x in whole)
                + sum(min(n, regs.get(x, 0)) for x, n in part.items() if x not in whole))
    n = 0
    for e in el["inst"]:
        b, m, regs = e[:3]
        un = e[3] if len(e) > 3 else None
        if b != f.module or (f.unit is not None and un is not None and f.unit != un):
            continue
        n += m * (f.flops if f.unit is not None and f.unit == un else count(regs))
    return n


def charge_key(f):
    """What a budget charges a finding's flops under: a CG-3 finding on a
    gate is reported in each scenario its DCGE falls short in, but its
    flops are one register's, so findings on the same unit, register and
    enable share one charge in the module allowance and the block's 2%
    (WI-123 (6): rau_admit's 8-flop nolo_q, short in medium and high, was
    charged 16). Any other finding is its own charge."""
    if f.rule == "CG-3" and f.scenario is not None:
        return ("CG-3", f.module, f.unit, frozenset(f.regs), f.enable)
    return ("f", id(f))


def unit_flops(u, f):
    """A finding's flops as its unit's replayed netlist counts them, as the
    module budget took them."""
    return f.flops if f.unit == u.name else sum(len(u.reg_qs(r)) for r in f.regs)


def block_budget(findings, parts, units):
    """Every flop outside the rules counts against each block's
    CCV_CG_BUDGET_PCT, per instance over the block's hierarchy, its
    hardening wrapper's included: what the module budgets took, its
    repeaters' control pulses, the flops ANY waiver takes, and a ratchet's
    (Daniel, 2026-12-23: "the 2 percent number must always include all
    flops"). A block architect's module waiver is provisional and never
    takes flops out of the block's 2%; a block over it goes to Daniel. The
    marks ("lead", "credit", "block"; RI-15, RI-14, DI-238) once chose which
    waived flops counted (RI-17); now they only say why.

    As a sum of parts (Daniel, 2026-11-06; block_parts): the block's flops,
    and each take's, are its instances' units' replayed netlists', each at
    the instance's parameters, over a structural read of the hierarchy; no
    whole-block synthesis. An instance no unit measures at its parameters is
    a failure. Returns the blocks' lines and the failures."""
    took = [f for f in findings if f.status in ("module", "wrapper", "waived", "ratchet")]
    lines, fails = [], []
    for name, top, files, bbs in parts:
        total, inst, cover, st = block_parts(name, top, files, bbs, units)
        fails += cover
        el = {"total": total, "inst": inst}
        budget = el["total"] * BUDGET_PCT / 100.0
        used, ctl, wvd, rat, items, charged = 0, 0, 0, 0, [], set()
        for f in took:
            # A register's flops count once in the block too (charge_key).
            if charge_key(f) in charged:
                continue
            charged.add(charge_key(f))
            n = took_flops(el, f)
            if n:
                used += n
                ctl += n if f.status == "wrapper" else 0
                wvd += n if f.status == "waived" else 0
                rat += n if f.status == "ratchet" else 0
                items.append((n, f))
        extra = ["%d of them repeater control" % ctl] if ctl else []
        extra += ["%d of them waived in their modules" % wvd] if wvd else []
        extra += ["%d of them on the ratchet" % rat] if rat else []
        lines.append("block budget: %-8s %6d flops in %d unit(s) at their instances' "
                     "parameters (structural read %.1f s), %.1f allowed, %d outside the rules in its "
                     "modules%s" % (name, el["total"], len(inst), st.seconds, budget, used,
                                    " (%s)" % "; ".join(extra) if extra else ""))
        if used > budget:
            worst = ", ".join("%s %s (%d%s)" % (f.module, "/".join(sorted(f.regs)), n,
                                                {"waived": ", waived", "ratchet": ", ratchet"}
                                                .get(f.status, ""))
                              for n, f in sorted(items, key=lambda x: -x[0])[:3])
            fails.append("block %s: %d flops outside the rules in its modules%s, over its %g%% "
                         "of %d flops (%.1f); a waiver takes no flop out of it, and a block over "
                         "it goes to Daniel (2026-12-23); largest: %s"
                         % (name, used, " (%s)" % "; ".join(extra) if extra else "",
                            BUDGET_PCT, el["total"], budget, worst))
    return lines, fails


# "block": true, flops an architect's ruling charges to the block's 2%
# that are neither a lead nor a credit capture; it must cite that ruling
# ("ruling"; DI-238, MA rev 564: dcu_mon's valid and trigger flops).
BLOCK_CHARGED_MARKS = ("lead", "credit", "block")


def block_charged(f):
    """A finding a block-charged waiver took: "lead": true, flops holding
    an interface lead signal (Daniel's ruling on RI-15, RA rev 87), or
    "credit": true, flops capturing a credit-return pulse (on RI-14, RA rev
    88), or "block": true, flops an architect's ruling, cited in the
    waiver's "ruling", charges to the block (DI-238, MA rev 564). Waived
    in their module, their flops still count against the block's 2%."""
    w = getattr(f, "waiver", None)
    return (f.status == "waived" and w is not None
            and any(w.get(k) is True for k in BLOCK_CHARGED_MARKS))


def waiver_for(f, waivers):
    """The waiver policy() tries for finding f, or None: the first of its
    module and rule naming one of f's registers (and, if it names an
    enable, f's)."""
    for w in waivers:
        if w.get("module") != f.module or w.get("rule") != f.rule:
            continue
        if not any(reg_is(r, w.get("target", "")) for r in f.regs | f.also):
            continue
        # A CG-3 waiver may name one gate of its register by its enable
        # (OA's response OI-66): one register gated per slot, each slot's
        # gate held to its own floor.
        if w.get("enable") is not None and w["enable"] != f.enable:
            continue
        return w
    return None


def accepted_waiver(f, waivers, arrivals=None):
    """The waiver that will take finding f, or None: the waiver policy()
    tries for it, not refused. Such a finding spends no module allowance:
    the waiver takes it before the allowance does (WI-125, IN-155, WA rev
    264). A refused waiver's finding is the allowance's as before."""
    w = waiver_for(f, waivers)
    return None if w is None or waiver_refusal(w, f, arrivals) else w


def block_charged_waiver(f, waivers, arrivals=None):
    """The lead- or credit-marked waiver that will take finding f, or None:
    the waiver policy() tries for it, marked, and not refused. Such a finding
    spends no module allowance (RI-75, RA-167); an unmarked waiver's, or a
    refused one's, does as before."""
    w = waiver_for(f, waivers)
    if w is None or not any(w.get(k) is True for k in BLOCK_CHARGED_MARKS):
        return None
    return None if waiver_refusal(w, f, arrivals) else w


_ARRIVALS = {}


def arrival(module, port, arrivals=None):
    """A port's arrival in NGD: from the architect's <module>.ngd.json beside
    its RTL, else NGD_DEFAULT_ARRIVAL. `arrivals`, {(module, port): NGD},
    overrides both (the selftest's)."""
    if arrivals is not None and (module, port) in arrivals:
        return arrivals[(module, port)]
    if module not in _ARRIVALS:
        ports = {}
        for f in glob.glob(os.path.join(ROOT, "rtl", "**", module + ".ngd.json"), recursive=True):
            ports.update(json.load(open(f)).get("ports", {}))
        # A parameter-keyed budget (a list; RI-86, TI-702) at its latest
        # arrival: a waiver here is the module's, not one instance's.
        _ARRIVALS[module] = {n: max(float(x["arrival"]) for x in vs if "arrival" in x)
                             for n, v in ports.items()
                             for vs in [v if isinstance(v, list) else [v]]
                             if any("arrival" in x for x in vs)}
    return _ARRIVALS[module].get(port, NGD_DEFAULT_ARRIVAL)


_STRAPS = {}


def straps(module, given=None):
    """The module's straps (Daniel, 2026-12-19): inputs its <module>.ngd.json
    declares {"strap": true}, each tied to a constant by every parent
    (check-ngd's strap_ties). A tied constant is no other module's logic, so
    it may reach an enable (CG-5), as scan_en and test_en do. `given`
    ({module: set}) overrides the files (the selftest's)."""
    if given is not None and module in given:
        return set(given[module])
    if module not in _STRAPS:
        out = set()
        for f in glob.glob(os.path.join(ROOT, "rtl", "**", module + ".ngd.json"), recursive=True):
            for n, v in json.load(open(f)).get("ports", {}).items():
                if isinstance(v, dict) and v.get("strap") is True:
                    out.add(n)
        _STRAPS[module] = out
    return _STRAPS[module]


STRAPS_GIVEN = None     # the selftest's {module: straps}


def strap_moves(snaps, held, reset=None):
    """[(strap, values)] for each strap in `held` that takes more than one
    value in a trace's snapshots from the first reset on (all of them with
    no reset): a tied port holds one."""
    rname, neg = (reset.lstrip("!"), reset.startswith("!")) if reset else (None, False)
    first = next((k for k, x in enumerate(snaps)
                  if not rname or bool(x.get(rname, 0)) != neg), len(snaps))
    out = []
    for p in sorted(held):
        vals = {x.get(p, 0) for x in snaps[first:]}
        if len(vals) > 1:
            out.append((p, len(vals)))
    return out


def cg5_waiver_refusal(w, f, arrivals=None):
    """Why a CG-5 waiver cannot take finding f, or None (OI-59): it must name
    every input port the enable reads, and state the enable's total depth,
    the latest named port's arrival plus the cone, which must be within
    CCV_NGD_CG_EN and no less than measured."""
    if f.cone is None:
        return "its enable's cone was not timed (unit %s measures no depth)" % f.unit
    ports = set(w.get("ports") or [])
    if f.inputs - ports:
        return "it does not name input(s) %s, which reach the enable" % ", ".join(
            sorted(f.inputs - ports))
    late, at = max(((arrival(f.module, q, arrivals), q) for q in f.inputs))
    total = f.cone + late
    if total > NGD_MAX:
        return ("the enable is %.1f NGD in all (cone %.1f + %s's arrival %.1f), over %g"
                % (total, f.cone, at, late, NGD_MAX))
    try:
        stated = float(w["enable_ngd"])
    except (KeyError, TypeError, ValueError):
        return "it states no enable_ngd"
    if stated + 0.05 < total:
        return ("it states enable_ngd %.1f, under the measured %.1f (cone %.1f + %s's "
                "arrival %.1f)" % (stated, total, f.cone, at, late))
    return None


def cg3_waiver_refusal(w, f):
    """Why a CG-3 waiver cannot take gate finding f, or None (OI-66): it
    states floor_pct and measured_pct by scenario, the floor no higher than
    the measurement, and clears the gate only while its DCGE in f's scenario
    holds at the floor or above."""
    floors, meas = w.get("floor_pct"), w.get("measured_pct")
    if not isinstance(floors, dict) or not isinstance(meas, dict):
        return "it states no floor_pct and measured_pct by scenario"
    sc = f.scenario
    if sc not in floors or sc not in meas:
        return "it states no floor_pct or measured_pct for %s" % sc
    floor, at = float(floors[sc]), float(meas[sc])
    if floor > at:
        return "its %s floor %g%% is over the %g%% it was measured at" % (sc, floor, at)
    if f.pct < floor - 1e-9:
        return ("the gate changes on %.1f%% of its enabled cycles in %s, under the waiver's "
                "floor %g%%" % (f.pct, sc, floor))
    return None


def flops_waiver_refusal(w, f):
    """Why an allowance waiver cannot take finding f, a CG-1 register
    written every cycle or CG-4's flops outside any gate, or None (OI-66):
    it states max_flops and measured_flops, and one flop more is refused."""
    try:
        most, _ = int(w["max_flops"]), int(w["measured_flops"])
    except (KeyError, TypeError, ValueError):
        return "it states no max_flops and measured_flops"
    if f.flops > most:
        return "%d flop(s), over its max_flops %d" % (f.flops, most)
    return None


def waiver_refusal(w, f, arrivals=None):
    """Why waiver w cannot take finding f, by rule, or None."""
    if f.rule == "CG-5":
        return cg5_waiver_refusal(w, f, arrivals)
    if f.rule == "CG-3" and f.scenario is not None:
        return cg3_waiver_refusal(w, f)
    if f.rule in ("CG-1", "CG-4") and f.budgetable:
        return flops_waiver_refusal(w, f)
    return None


def load(path, key):
    """A budget file's entries: for rtl/<name>, each block's
    rtl/<blk>/waivers/<name> merged (tools/ccv_budget.py; Daniel,
    2026-12-25); any other path (a fixture's), that file."""
    if os.path.dirname(os.path.abspath(path)) == os.path.join(ROOT, "rtl") and \
            os.path.basename(path) in budget.FILES:
        return budget.load(os.path.basename(path), key)
    return json.load(open(path))[key] if os.path.exists(path) else ([] if key == "waivers" else {})


def policy(findings, modules, units, waivers, ratchet, baseline=RATCHET_BASELINE, parts=(),
           fratchet=None, fbaseline=FINDINGS_BASELINE, arrivals=None, reset_parts=(),
           want_lat=None):
    """Apply each module's budget, then the waivers, then the ratchets: a
    budget leaves what a waiver takes to that waiver (RI-75, RA-167 for a
    lead- or credit-marked one; WI-125, IN-155 for any), and a waiver that
    takes nothing is refused as excusing nothing,
    and a waiver takes effect with no ratchet edit, the ratchet entry it
    supersedes reported but not failed (OI-59). Then check that each block's
    budget holds what its modules' took. Returns the failures and the
    budgets' lines."""
    fails = []
    fratchet = fratchet or {}
    blats = {}
    for name, top, files, bbs in parts:
        more, blats[name] = block_reset(name, top, files, bbs, units)
        findings.extend(more)
    # An interim top (RAU's, today) is in no block sum, but its reset depth
    # is held to the global one all the same (TI-961); its own RST-2 inside
    # the block waits for it to be assembled.
    for name, top, files, bbs in reset_parts:
        _, blats[name] = block_reset(name, top, files, bbs, units)
    lines = module_budget(findings, units, waivers, arrivals)
    glines, gfails = reset_global(units, blats, policy_lat(want_lat))
    lines += glines
    fails += gfails
    for f in findings:
        if f.status != "open":
            continue
        w = waiver_for(f, waivers)
        if w is None:
            continue
        w["_used"] = True
        why = waiver_refusal(w, f, arrivals)
        if why:
            fails.append("waiver %s %s %s refused: %s" % (w["module"], w["rule"],
                                                          w["target"], why))
        else:
            f.status = "waived"
            f.waiver = w
            # A gain since the waiver was written: its floor may tighten.
            if f.rule == "CG-3" and f.scenario is not None:
                at = float(w["measured_pct"][f.scenario])
                if f.pct >= at + 1:
                    lines.append("  waiver: %s %s %s measures %.1f%% in %s, over the "
                                 "%g%% it records; its floor may tighten"
                                 % (w["module"], w["rule"], w["target"], f.pct,
                                    f.scenario, at))
    for f in findings:
        if f.status == "open" and f.module in ratchet:
            f.status = "ratchet"
    found = collections.defaultdict(set)
    waived = collections.defaultdict(set)
    for f in findings:
        if f.rule not in FINDING_RULES:
            continue
        keys = {"%s %s" % (f.rule, r) for r in f.regs}
        found[f.module] |= keys
        if f.status == "waived":
            waived[f.module] |= keys
        if f.status == "open" and keys <= set(fratchet.get(f.module, [])):
            f.status = "ratchet"
    for mod, keys in sorted(fratchet.items()):
        for k in keys:
            if k in waived.get(mod, set()):
                lines.append("  ratchet: %s %s is superseded by a waiver; the entry may go"
                             % (mod, k))
    fails += [str(f) for f in findings if f.status == "open"]
    if parts:
        more, over = block_budget(findings, parts, units)
        lines += more
        fails += over
    for w in waivers:
        for k in WAIVER_KEYS + (CG5_WAIVER_KEYS if w.get("rule") == "CG-5" else ()):
            if w.get(k) in (None, "", []):
                fails.append("waiver %s: no %s" % (w, k))
        for k in BLOCK_CHARGED_MARKS:
            if k in w and not isinstance(w[k], bool):
                fails.append("waiver %s %s %s: %s is %r, not true or false"
                             % (w.get("module"), w.get("rule"), w.get("target"), k, w[k]))
        if w.get("block") is True and not str(w.get("ruling") or "").strip():
            fails.append("waiver %s %s %s: \"block\": true charges the block's %g%% only on "
                         "an architect's ruling; name it in \"ruling\""
                         % (w.get("module"), w.get("rule"), w.get("target"), BUDGET_PCT))
        if w.get("rule") not in WAIVER_RULES:
            fails.append("waiver %s: rule %r is not one a waiver may name (%s)"
                         % (w, w.get("rule"), ", ".join(WAIVER_RULES)))
        if not w.get("_used"):
            fails.append("waiver %s %s %s excuses nothing: remove it"
                         % (w["module"], w["rule"], w["target"]))
    measured = {u.module for u in units
                if not u.errors and all(sc in u.data for sc in SCENARIOS)}
    for mod, keys in sorted(fratchet.items()):
        for k in keys:
            if (mod, k) not in fbaseline:
                fails.append("ratchet: %s %s was not on the list when its rule was made; the "
                             "list only shrinks" % (mod, k))
            elif mod in measured and k not in found.get(mod, set()):
                fails.append("ratchet: %s %s now meets the rule: remove it from %s"
                             % (mod, k, os.path.relpath(RATCHET, ROOT)))
    for mod in sorted(ratchet):
        if mod not in baseline:
            fails.append("ratchet: %s was not on the list when the rule was made; "
                         "the list only shrinks" % mod)
        elif mod not in modules:
            fails.append("ratchet: %s is not a design module with flops: remove it" % mod)
        elif mod in measured and all(f.status == "module" for f in findings if f.module == mod):
            fails.append("ratchet: %s now meets the rule: remove it from %s"
                         % (mod, os.path.relpath(RATCHET, ROOT)))
    have = {u.module for u in units}
    for mod in sorted(modules):
        if mod not in have and mod not in ratchet:
            fails.append("%s (%s) has flops and no clock-gating unit"
                         % (mod, modules[mod][0]))
    for u in units:
        if u.module not in modules:
            fails.append("unit %s measures %s, which is not a design module with flops"
                         % (u.name, u.module))
        for e in u.errors:
            if u.module not in ratchet:
                fails.append("unit %s: %s" % (u.name, e))
    return fails, lines


RPT_UNITS = os.path.join(ROOT, "rtl", "top", "rpt-units.json")
RPT_UNITS_REL = os.path.relpath(RPT_UNITS, ROOT)


def load_units(files=None):
    """Every unit: test/**/cg-units.json, and every repeater the design
    instantiates (rtl/top/rpt-units.json, tools/gen-top.py), checked like
    any module (Daniel, 2026-10-18)."""
    out, names = [], set()
    if files is None:
        files = sorted(glob.glob(os.path.join(ROOT, "test", "**", "cg-units.json"),
                                 recursive=True)) + [RPT_UNITS]
    for f in files:
        if not os.path.exists(f):
            continue
        for spec in json.load(open(f))["units"]:
            if spec["name"] in names:
                raise SystemExit("check-cg: unit %s defined twice" % spec["name"])
            names.add(spec["name"])
            b = spec.get("bench")
            if not isinstance(b, dict) or not b.get("run") or not b.get("scope"):
                # CG-3 is measured from the bench's dump in each scenario, so a
                # unit without one cannot be checked (MI-194: a KeyError).
                raise SystemExit("check-cg: %s: unit %s has no bench with a run and a scope: "
                                 "CG-3 measures each clock gate's DCGE from its dump in the "
                                 "idle, medium and high scenarios" % (os.path.relpath(f, ROOT),
                                                                      spec["name"]))
            out.append(Unit(spec, os.path.relpath(f, ROOT)))
    return out


def report(u, verbose):
    if u.nl is None:
        print("  unit %-14s %-16s %s cells" % (u.name, u.module, u.cells))
        for e in u.errors:
            print("    not measured: %s" % e.splitlines()[0])
        return
    gates = [g for g in u.nl.groups.values() if g.gated]
    small = [g for g in u.nl.groups.values() if g.kind != "ungated" and not g.gated]
    worst = max([g.depth for g in gates] + list(u.icg_depth.values()) + [0.0])
    flops = len(u.nl.flops)
    gflops = sum(len(g.q) for g in gates)
    print("  unit %-14s %-16s %4d flops, %4d in %2d clock gates (%d groups under %d), "
          "worst enable %4.1f NGD, %d cells" % (u.name, u.module, flops, gflops, len(gates),
                                                len(small), MIN_FLOPS, worst, u.cells))
    if u.errors:
        for e in u.errors:
            print("    not measured: %s" % e.splitlines()[0])
        return
    for sc in SCENARIOS:
        if sc not in u.data:
            continue
        vals = [dcge(u, k, sc) for k, g in u.nl.groups.items() if g.gated]
        vals = [v for v in vals if v is not None]
        print("    %-6s %5d cycles, activity %.3f, %2d gates enabled, lowest DCGE %s"
              % (sc, u.data[sc]["cycles"], u.data[sc]["activity"], len(vals),
                 "%.0f%%" % min(vals) if vals else "-"))
    if verbose:
        for key, g in sorted(u.nl.groups.items(), key=lambda kv: kv[1].name):
            cells = []
            for sc in SCENARIOS:
                v = dcge(u, key, sc) if sc in u.data else None
                cells.append("%5s" % ("-" if v is None else "%.0f%%" % v))
            kind = "gate" if g.gated else ("ungated" if g.kind == "ungated" else "small")
            print("    %-8s %3d flops %4.1f NGD  %s  %s  (en: %s)" % (
                kind, len(g.q), g.depth, " ".join(cells), g.name, g.en_name or "always"))
        for c, dep in sorted(u.icg_depth.items()):
            print("    ICG                %4.1f NGD  %s's enable" % (dep, c))
    fan = array_fanout(u.nl)
    for c, _, _ in sorted(u.nl.array_gates):
        cells = []
        for sc in SCENARIOS:
            a = u.data.get(sc, {}).get("acg", {}).get(c)
            cells.append("%5s" % ("-" if not a or not a[0] else "%.0f%%" % (100.0 * a[1] / a[0])))
        print("    array gate %4.1f NGD  %s  %s, clocking %s" % (
            u.icg_depth.get(c, 0.0), " ".join(cells), c, ", ".join(fan[c]) or "nothing"))


def unit_policy(findings, modules, units, waivers, ratchet, fratchet):
    """policy() over a --unit run (EI, re TI-913): the unit's module budget,
    then the waivers and ratchet entries of its module. A finding left open
    fails, as it would in the full run. What only the other units of the
    module can settle (a waiver or a ratchet entry this unit does not use)
    is a note, not a failure: the full run decides it. Returns the
    failures, the budget's lines and the notes."""
    um = {u.module for u in units}
    fails, lines = policy(findings, {m: v for m, v in modules.items() if m in um}, units,
                          [w for w in waivers if w.get("module") in um],
                          {m: v for m, v in ratchet.items() if m in um},
                          fratchet={m: v for m, v in fratchet.items() if m in um})
    hard, notes = [], []
    for f in fails:
        if f.startswith("ratchet:") or "excuses nothing" in f:
            notes.append("note (the full run decides, over every unit of the module): " + f)
        else:
            hard.append(f)
    return hard, lines, notes


def block_reads(modules, parts=None):
    """The gate's block read (partitions, Structure), as the full run makes
    it for the block budget and RST-2: every design file under rtl/, less
    DESIGN_SKIP, read together for each assembled block. A file a unit reads
    with its own list can still break it (EI, re TI-913: dec_slot imported
    ccv_ops_pkg, which lives in rtl/generated/, with no include), so a --unit
    run makes it too. Returns its lines and its failures."""
    parts = partitions(modules) if parts is None else parts
    if not parts:
        return ["block read: no block assembled yet, so none is read"], []
    lines, fails = [], []
    for name, top, files, bbs in parts:
        try:
            structure("blk_" + name, top, files, bbs)
            lines.append("block read: %s (%s, %d files) elaborates" % (name, top, len(files)))
        except SystemExit as e:
            err = [l for l in str(e).splitlines() if "ERROR" in l][:3] or str(e).splitlines()[:3]
            fails.append("block read: %s (%s) fails, as the full run's would: %s; a design file "
                         "that imports a package under rtl/generated/ includes it first "
                         "(gen-ops.py's guard)" % (name, top, " | ".join(err)))
    return lines, fails


def unmeasured(units):
    """A unit its bench could not run fails rather than being skipped: every
    scenario is checked traffic (DA, 2026-10-21), so a bench that fails one
    has found a difference, and the unit's DCGE was never measured."""
    return ["%s not measured: %s" % (u.name, u.errors[0].splitlines()[0]) for u in units if u.errors]


# == One block's units (Daniel, 2026-12-25) ===================================
# A change that can reach only some blocks' verdicts (a block's own waivers,
# ratchet entries or budgets) runs check-cg on those blocks alone:
# tools/gate-scope.py names the section cg@<block> and verify.sh passes the
# blocks in CCV_CG_BLOCKS (check-ngd: CCV_NGD_BLOCKS). The run is the full
# run's, on a selection: every unit whose module lives under rtl/<block>/ or
# anywhere in the block's structural read (its common children and its
# repeaters), closed over each selected unit's blackboxed children; the
# design modules, waivers and ratchet entries of those modules; the block's
# own partition. A superset of what the block's sums read, and it fails
# closed: block_parts fails an instance with flops and no measured unit.
BLOCKS_ENV = "CCV_CG_BLOCKS"


def block_names():
    blocks = json.load(open(os.path.join(ROOT, "params", "blocks.json")))
    return [b["name"] for b in (blocks["blocks"] if isinstance(blocks, dict) else blocks)]


def env_blocks(var):
    """The blocks a scoped run names in `var` (space or comma separated), or
    None for the whole run. An unknown name is an error, never a no-op."""
    raw = os.environ.get(var, "").replace(",", " ").split()
    if not raw:
        return None
    known = set(block_names())
    bad = sorted(set(raw) - known)
    if bad:
        raise SystemExit("%s names %s, not a block of params/blocks.json (%s)"
                         % (var, ", ".join(bad), ", ".join(sorted(known))))
    return sorted(set(raw))


def module_block(rel):
    """The block whose directory holds a design file: rtl/<block>/..."""
    parts = rel.replace(os.sep, "/").split("/")
    return parts[1] if len(parts) > 2 and parts[0] == "rtl" else None


def block_selection(blocks, modules, units, parts):
    """(units, module names, parts) a run of `blocks` alone measures."""
    want = set(blocks)
    sel_parts = [p for p in parts if p[0] in want]
    # modules: check-cg's {module: (rel, text, first)} or check-ngd's {module: rel}.
    keep = {m for m, v in modules.items()
            if module_block(v[0] if isinstance(v, tuple) else v) in want}
    for name, top, files, bbs in sel_parts:
        st = structure("blk_" + name, top, files, bbs)
        keep |= {src_name(m) for m in st.mods}
        keep |= {src_name(m) for m in getattr(st, "bbmods", ())}
    # Every design module a kept module's file names (an instance, or a
    # mention: a superset), to closure: an unassembled block's common
    # children, flattened into its units, are measured with it.
    rels = {m: (v[0] if isinstance(v, tuple) else v) for m, v in modules.items()}
    words = {}
    grown = True
    while grown:
        grown = False
        for m in sorted(keep):
            rel = rels.get(m)
            if rel is None:
                continue
            if rel not in words:
                words[rel] = set(re.findall(r"\b\w+\b", lint.strip_comments(
                    open(os.path.join(ROOT, rel)).read()))) & set(rels)
            new = words[rel] - keep
            if new:
                keep |= new
                grown = True
        for u in units:
            if u.module in keep:
                for b in u.spec.get("blackbox", {}):
                    if b not in keep:
                        keep.add(b)
                        grown = True
    return [u for u in units if u.module in keep], keep, sel_parts


def block_selection_selftest(expect):
    """A block's budget change reruns that block alone (Daniel, 2026-12-25),
    on the repo's own units: each block keeps every unit of its own
    modules; one block alone is not every unit; and every unit is some
    block's, a block's common children with it, so a budget change in any
    block reaches every unit that flattens its modules."""
    modules = design_modules()
    units = load_units()
    parts = partitions(modules)
    names = {u.name for u in units}
    blocks = sorted({module_block(v[0]) for v in modules.values()}
                    & set(block_names()))
    seen = set()
    for b in blocks:
        got = {u.name for u in block_selection([b], modules, units, parts)[0]}
        seen |= got
        own = {u.name for u in units
               if module_block(modules[u.module][0] if u.module in modules else "") == b}
        expect(own <= got, "a %s budget change misses its own unit(s): %s"
               % (b, sorted(own - got)[:4]))
        if len(blocks) > 1:
            expect(got != names, "a %s budget change reruns every unit" % b)
    expect(seen == names, "unit(s) no block's budget change reaches: %s"
           % sorted(names - seen)[:4])


def main_check(only=None, verbose=False, blocks=None):
    modules = design_modules()
    units = load_units()
    every_unit = {u.name for u in units}
    resets = child_resets(units)
    if only:
        units = [u for u in units if u.name == only]
        if not units:
            raise SystemExit("check-cg: no unit %s" % only)
        blocks = None
    ratchet = load(RATCHET, "modules")
    fratchet = load(RATCHET, "findings")
    waivers = load(WAIVERS, "waivers")
    keep = None
    if blocks:
        n0 = len(units)
        units, keep, _ = block_selection(blocks, modules, units, partitions(modules))
        modules = {m: v for m, v in modules.items() if m in keep}
        ratchet = {m: v for m, v in ratchet.items() if m in keep}
        fratchet = {m: v for m, v in fratchet.items() if m in keep}
        waivers = [w for w in waivers if w.get("module") in keep]
        print("  blocks: %s alone (%s): %d of %d unit(s), %d design module(s), %d waiver(s)"
              % (" ".join(blocks), BLOCKS_ENV, len(units), n0, len(modules), len(waivers)))
    findings = []

    def measure(u):
        # In the unit's own task: its source findings as soon as it is
        # measured, then its netlist compacted, so that units measured
        # ahead of their turn below wait without their cells (SW-3).
        u.measure()
        if u.nl is not None:
            u.src_findings = source_findings(u, resets)
            u.nl.compact()
    for u in measured(units, measure, times=last_times("check-cg")):
        report(u, verbose)
        findings += getattr(u, "src_findings", [])
        if u.errors:
            continue
        findings += unit_findings(u) + scenario_findings(u)
    findings += form_check(modules, units) + coverage_check(modules, units)
    more, rlines, rlat = reset_tree(units)
    findings += more
    for l in rlines:
        print("  " + l)
    for u in units:
        if rlat.get(u.name) is not None and only:
            off = any(f.rule == "RST-2" and f.unit == u.name for f in findings)
            print("  RST-2: %s's reset arrives at cycle %d at %s" % (
                u.name, rlat[u.name], "its deepest endpoints" if off else "every endpoint"))
    aratchet = load(ARRAY_RATCHET, "instances")
    if only:
        # What the full run holds this unit to beyond its own measures (EI,
        # re TI-913): its module's budget, waivers and ratchet entries, and
        # the block read. Both had reached the gate first on dec_slot.
        # The source findings cover every design module (form_check); a unit
        # run answers for its own.
        findings = [f for f in findings if f.module in {u.module for u in units}]
        pfails, plines, notes = unit_policy(findings, modules, units, waivers, ratchet,
                                            fratchet)
        for f in findings:
            print("    %s%s" % (str(f), "" if f.status == "open" else "  [%s]" % f.status))
        afails, alines = array_ratchet(units, {m: v for m, v in aratchet.items()
                                               if m in {u.module for u in units}})
        _, mlines, _ = array_metrics(array_parts(units))
        blines, bfails = block_reads(modules)
        for l in alines + mlines + [l.strip() for l in plines] + notes + blines:
            print("  " + l)
        shown = {str(f) for f in findings}
        for f in afails + [x for x in pfails if x not in shown] + bfails:
            print("    " + f)
        print("  unit %s: %s" % (only, "FAIL" if unmeasured(units) or afails or pfails or bfails
                                  else "passes what the full run holds it to, its block "
                                       "budget and the other units aside"))
        return 1 if unmeasured(units) or afails or pfails or bfails else 0
    parts = partitions(modules)
    have = {p[0] for p in parts}
    every = type("every", (), {"__contains__": lambda self, b: True})()
    reset_parts = [p for p in partitions(modules, every) if p[0] not in have]
    if blocks:
        parts = [p for p in parts if p[0] in blocks]
        reset_parts = [p for p in reset_parts if p[0] in blocks]
        aratchet = {m: v for m, v in aratchet.items() if m in keep}
    fails, lines = policy(findings, modules, units, waivers, ratchet, parts=parts,
                          fratchet=fratchet, reset_parts=reset_parts)
    sums, ifails = interim_sums()
    more, ilines = interim_sums_check(sums, interim_state())
    fails += ifails + more
    lines += ilines
    afails, alines = array_ratchet(units, aratchet)
    _, mlines, mfails = array_metrics(array_parts(units, parts))
    fails += afails + mfails
    lines += alines + mlines
    fails += unmeasured(units)
    lines += size_lines({u.name: u.cells for u in units if u.cells is not None})
    sfails, slines = size_ratchet_check({u.name: u.cells for u in units if u.cells is not None},
                                        every_unit, ratchet=None if not blocks else
                                        {n: c for n, c in size_ratchet().items()
                                         if n in {u.name for u in units}})
    fails += sfails
    lines += slines
    more, over = heavy_check("check-cg")
    lines += more + time_lines()
    if not blocks:
        save_times("check-cg")
    fails += over
    for l in lines:
        print("  " + l)
    if not parts and blocks:
        print("  block budget: %s has no RTL top yet (a generated stub), so none is checked"
              % ", ".join(blocks))
    elif not parts:
        print("  block budget: no block has RTL yet (every block top is a generated stub), "
              "so none is checked")
    for mod in sorted(ratchet):
        n = sum(1 for f in findings if f.module == mod and f.status == "ratchet")
        print("  ratchet: %-14s %s" % (mod, "%d finding(s) excused" % n if n else
                                       "not measured: no unit"))
    for mod in sorted(fratchet):
        n = collections.Counter(f.rule for f in findings
                                if f.module == mod and f.status == "ratchet")
        print("  ratchet: %-14s %s" % (mod, ", ".join("%d %s" % (n[r], r) for r in FINDING_RULES
                                                      if n[r]) or "nothing excused"))
    nw = sum(1 for f in findings if f.status == "waived")
    nb = sum(1 for f in findings if f.status == "module")
    print("  %d module(s), %d unit(s), %d finding(s) auto-waived by a module budget, %d "
          "waiver(s) in use, %d on the ratchet" % (len(modules), len(units), nb, nw,
                                                   len(ratchet)))
    for f in fails:
        sys.stderr.write("check-cg: %s\n" % f)
    return 1 if fails else 0


# == The negative controls =====================================================

FIXTURE_DIR = os.path.join(ROOT, "test", "cg", "fixtures")


def child_note_claims():
    """WI-84: a failed command's stderr ends with how it ended and the free
    disk, the low-disk marker under LOW_DISK_GB; a command that passed
    carries no note (the control)."""
    bad = []
    r = run(["/bin/sh", "-c", "exit 3"])
    if not (r.returncode == 3 and "ended with exit 3;" in r.stderr and "GB free on build/'s disk" in r.stderr):
        bad.append("child note: a command that exited 3 with no message said %r" % r.stderr[-200:])
    r = run(["/bin/sh", "-c", "echo fine >&2"])
    if r.returncode or r.stderr != "fine\n":
        bad.append("child note: a command that passed carries %r" % r.stderr[-200:])
    r = run(["/bin/sh", "-c", "kill -9 $$"])
    if "SIGKILL" not in r.stderr:
        bad.append("child note: a killed command was not named SIGKILL: %r" % r.stderr[-200:])
    if DISK_LOW_TEXT not in child_note(1, int(0.2e9)) or DISK_LOW_TEXT in child_note(1, int(5e9)):
        bad.append("child note: the low-disk marker is not set under %g GB only" % LOW_DISK_GB)
    if "past its time limit" not in child_note(124, int(5e9)):
        bad.append("child note: exit 124 is not named the time limit")
    return bad


def size_claims():
    """The unit size cap (Daniel, 2026-12-16): the bytes' count is the
    parsed netlist's, at any read size; a unit over the cap is a failure
    before its netlist is parsed or its bench run; one at the cap is
    measured as before (the control); the report warns past the warning
    line and names a unit over the cap."""
    bad = []
    jf = os.path.join(BUILD, "fixture", "size.json")
    r = unit_json("cg_fx_big", ["test/cg/fixtures/cg_fx_big.sv"], [], None, [],
                  [SYNTH % "cg_fx_big"], jf)
    if r.returncode:
        return ["size: cg_fx_big did not synthesise"]
    want = len(json.load(open(jf))["modules"]["cg_fx_big"]["cells"])
    for chunk in (1, 7, 8, 9, 13, 1 << 24):
        got = net_cells(jf, chunk)
        if got != want:
            bad.append("size: cells counted in %d-byte reads %d, the parsed netlist has %d"
                       % (chunk, got, want))
    ran = os.path.join(BUILD, "fixture", "size-bench-ran")
    saved = UNIT_CELLS_MAX

    def sized(cap, ratchet=None):
        if os.path.exists(ran):
            os.remove(ran)
        globals()["UNIT_CELLS_MAX"] = cap
        saved_rp = globals()["SIZE_RATCHET"]
        rp = os.path.join(BUILD, "fixture", "size-ratchet.json")
        with open(rp, "w") as fh:
            json.dump({"units": ratchet or {}}, fh)
        globals()["SIZE_RATCHET"] = rp
        try:
            u = Unit({"name": "fx_size", "module": "cg_fx_big",
                      "files": ["test/cg/fixtures/cg_fx_big.sv"], "clock": "clk", "reset": "rst",
                      "bench": {"run": "touch %s; exit 1" % ran,
                                "scope": "tb_cg_fixture.u_big"}}, "selftest")
            u.measure()
        finally:
            globals()["UNIT_CELLS_MAX"] = saved
            globals()["SIZE_RATCHET"] = saved_rp
        return u
    over = sized(want - 1)
    if not (over.nl is None and over.cells == want and not os.path.exists(ran)
            and any("over the unit size cap of %d" % (want - 1) in e for e in over.errors)
            and unmeasured([over])):
        bad.append("size: a unit of %d cells under a cap of %d was not failed before its "
                   "bench (netlist %s, bench %s, errors %r)"
                   % (want, want - 1, "parsed" if over.nl else "not parsed",
                      "ran" if os.path.exists(ran) else "did not run", over.errors[:1]))
    at = sized(want)
    if not (at.nl is not None and os.path.exists(ran)
            and not any("size cap" in e for e in at.errors)):
        bad.append("size: a unit at the cap (%d cells) was not measured as before (errors %r)"
                   % (want, at.errors[:1]))
    lines = size_lines({"fx_a": 10, "fx_b": 25, "fx_c": 31}, warn=20, cap=30)
    if not (len(lines) == 3 and "largest fx_c, 31" in lines[0]
            and "WARNING: fx_b 25 past 20" in lines[1] and "fx_c 31 over the cap" in lines[2]):
        bad.append("size: the report's lines were %r" % lines)
    # The size ratchet (Daniel, 2026-12-17): a listed unit over the cap is
    # measured at no more cells than its entry and failed past it; the
    # list's claims each fail a mutant entry, and pass a sound one (the
    # control).
    held = sized(want - 1, {"fx_size": want})
    if not (held.nl is not None and not any("size" in e for e in held.errors)):
        bad.append("size: a unit at its size ratchet entry was not measured (errors %r)"
                   % held.errors[:1])
    past = sized(want - 1, {"fx_size": want - 1})
    if not (past.nl is None and any("past its size ratchet entry" in e for e in past.errors)):
        bad.append("size: a unit past its size ratchet entry was measured")
    bl = {"fx_r": 50}
    for name, rat, sizes, units_, want_ in (
            ("a sound entry", {"fx_r": 50}, {"fx_r": 45}, {"fx_r"}, None),
            ("an entry not in the baseline", {"fx_n": 50}, {"fx_n": 45}, {"fx_n"}, "only shrinks"),
            ("an entry above its baseline", {"fx_r": 51}, {"fx_r": 45}, {"fx_r"}, "above its baseline"),
            ("an entry for a unit within the cap", {"fx_r": 50}, {"fx_r": 30}, {"fx_r"}, "within the cap"),
            ("an entry for no unit", {"fx_r": 50}, {}, set(), "no longer a unit")):
        f, _ = size_ratchet_check(sizes, units_, ratchet=rat, baseline=bl, cap=40)
        if (want_ is None) != (not f) or (want_ and not any(want_ in x for x in f)):
            bad.append("size: the size ratchet's claims on %s gave %r" % (name, f))
    if size_lines({"fx_a": 20}, warn=20, cap=30) != [
            "unit size: at most 30 cells a unit, warned past 20 (Daniel, 2026-12-16); "
            "largest fx_a, 20"]:
        bad.append("size: a unit at the warning line was warned")
    return bad


def fixture_unit(name, module, scope=None):
    u = Unit({
        "name": name, "module": module,
        "files": ["test/cg/fixtures/%s.sv" % module],
        "clock": "clk", "reset": "rst",
        "bench": {"scope": scope or "tb_cg_fixture.u_" + module.split("_")[-1]},
    }, "selftest")
    u.keep_obs = True
    return u


MEASURED_FIXTURES = ("cg_fx_good", "cg_fx_form", "cg_fx_deep", "cg_fx_dcge", "cg_fx_small",
                     "cg_fx_wide", "cg_fx_big", "cg_fx_name", "cg_fx_gen")


def common_factor_selftest(expect):
    """An enable that is (x & a) | (x & !a) is x (Yosys 0.71's memory_share,
    dcu_rarb's arrays): eight flops on it and eight on x are one gate of
    sixteen, on x. The control: (x & a) | (x & !b), b another flop, is not
    x, and stays its own gate."""
    work = os.path.join(BUILD, "fixture", "common_factor")
    os.makedirs(work, exist_ok=True)

    def netlist(form):
        # bits: 2 clk, 3 rst, 4 rst_q, 5 en_q, 12 b_q, 6 the OR, 10.. d, 20.. q
        cells = {"rq": {"type": "$_DFF_P_", "connections": {"C": [2], "D": [3], "Q": [4]}},
                 "eq": {"type": "$_DFF_P_", "connections": {"C": [2], "D": [9], "Q": [5]}},
                 "bq": {"type": "$_DFF_P_", "connections": {"C": [2], "D": [9], "Q": [12]}},
                 "n": {"type": "$_NOT_", "connections": {
                     "A": [12] if form == "other" else [4], "Y": [7]}},
                 "a0": {"type": "$_AND_", "connections": {"A": [5], "B": [7], "Y": [8]}},
                 "a1": {"type": "$_AND_", "connections": {"A": [4], "B": [5], "Y": [11]}},
                 "or": {"type": "$_OR_", "connections": {"A": [8], "B": [11], "Y": [6]}}}
        for i in range(8):
            cells["f%d" % i] = {"type": "$_SDFFCE_PN0P_", "connections": {
                "C": [2], "R": [4], "E": [6], "D": [10 + i], "Q": [20 + i]}}
            cells["g%d" % i] = {"type": "$_DFFE_PP_", "connections": {
                "C": [2], "E": [5], "D": [10 + i], "Q": [30 + i]}}
        d = {"modules": {"cf": {"attributes": {"top": "1"}, "ports": {
            "clk": {"direction": "input", "bits": [2]},
            "rst": {"direction": "input", "bits": [3]},
            "e": {"direction": "input", "bits": [9]},
            "d": {"direction": "input", "bits": list(range(10, 18))}},
            "cells": cells, "netnames": {
                "rst_q": {"hide_name": 0, "bits": [4]},
                "en_q": {"hide_name": 0, "bits": [5]},
                "b_q": {"hide_name": 0, "bits": [12]},
                "m_q": {"hide_name": 0, "bits": list(range(20, 28))},
                "v_q": {"hide_name": 0, "bits": list(range(30, 38))}}}}}
        path = os.path.join(work, form + ".json")
        json.dump(d, open(path, "w"))
        return Netlist(path, "cf", "rst")

    gs = [g for g in netlist("same").groups.values() if g.kind != "ungated"]
    expect(len(gs) == 1 and len(gs[0].q) == 16 and gs[0].e == 5 and gs[0].epol,
           "(x & a) | (x & !a) was not read as x: %s"
           % [(g.kind, g.e, len(g.q)) for g in gs])
    gs = [g for g in netlist("other").groups.values() if g.kind != "ungated"]
    expect(len(gs) == 2 and sorted(len(g.q) for g in gs) == [8, 8],
           "control: (x & a) | (x & !b) was read as x: %s"
           % [(g.kind, g.e, len(g.q)) for g in gs])


def reset_or_selftest(expect):
    """A clock gate's enable carries the reset that wins over it (Daniel,
    2026-12-07), whichever way the read gives the flops: eight reset enable
    flops ($_SDFFE_, read_verilog's), eight enable flops on an OR of the
    reset and the enable (read_slang's register arrays), and eight reset
    enable flops whose enable pin ORs that reset in too (Yosys 0.71's
    packed vectors), or on rst | (!rst & en), either reset polarity, are
    each one gate of eight, the same group, timed through the
    OR. The control: the enable alone is a flop, depth 0, so a gate timed
    without its reset would read 0. A named enable with the reset in it
    stays the author's gate, under its name."""
    work = os.path.join(BUILD, "fixture", "reset_or")
    os.makedirs(work, exist_ok=True)

    def netlist(form):
        # bits: 2 clk, 3 rst, 4 rst_q, 5 en_q, 6 the OR, 10.. d, 20.. q
        cells = {"rq": {"type": "$_DFF_P_", "connections": {"C": [2], "D": [3], "Q": [4]}},
                 "eq": {"type": "$_DFF_P_", "connections": {"C": [2], "D": [9], "Q": [5]}}}
        if form in ("or", "named", "both"):
            cells["or"] = {"type": "$_OR_", "connections": {"A": [4], "B": [5], "Y": [6]}}
        if form in ("mux", "nmux"):
            # rst | (!rst & en), an active-low reset (nmux) through inverters
            # the other way: Yosys 0.71's form for miu_pair's arrays.
            lo = form == "nmux"
            cells["n"] = {"type": "$_NOT_", "connections": {"A": [4], "Y": [7]}}
            cells["a"] = {"type": "$_AND_", "connections": {"A": [4] if lo else [7], "B": [5],
                                                           "Y": [8]}}
            cells["or"] = {"type": "$_OR_", "connections": {"A": [7] if lo else [4], "B": [8],
                                                           "Y": [6]}}
        for i in range(8):
            if form == "both":
                cells["f%d" % i] = {"type": "$_SDFFE_PP0P_", "connections": {
                    "C": [2], "R": [4], "E": [6], "D": [10 + i], "Q": [20 + i]}}
            elif form in ("or", "named", "mux", "nmux"):
                cells["f%d" % i] = {"type": "$_DFFE_PP_", "connections": {
                    "C": [2], "E": [6], "D": [10 + i], "Q": [20 + i]}}
            else:
                cells["f%d" % i] = {"type": "$_SDFFE_PP0P_", "connections": {
                    "C": [2], "R": [4], "E": [5], "D": [10 + i], "Q": [20 + i]}}
        d = {"modules": {"rx": {"attributes": {"top": "1"}, "ports": {
            "clk": {"direction": "input", "bits": [2]},
            "rst": {"direction": "input", "bits": [3]},
            "e": {"direction": "input", "bits": [9]},
            "d": {"direction": "input", "bits": list(range(10, 18))}},
            "cells": cells, "netnames": {
                "rst_q": {"hide_name": 0, "bits": [4]},
                "en_q": {"hide_name": 0, "bits": [5]},
                "v_q": {"hide_name": 0, "bits": list(range(20, 28))}}}}}
        if form == "named":
            d["modules"]["rx"]["netnames"]["x_en"] = {"hide_name": 0, "bits": [6]}
        path = os.path.join(work, form + ".json")
        json.dump(d, open(path, "w"))
        return Netlist(path, "rx", "!rst" if form == "nmux" else "rst")

    got = {}
    for form in ("sdffe", "or", "both", "mux", "nmux"):
        nl = netlist(form)
        gs = [g for g in nl.groups.values() if g.kind != "ungated"]
        expect(len(gs) == 1 and len(gs[0].q) == 8 and gs[0].gated,
               "reset OR (%s): want one gate of 8 flops, got %s"
               % (form, [(g.kind, len(g.q)) for g in gs]))
        if len(gs) != 1:
            continue
        g = gs[0]
        d = depths(nl, [g.e, nl.enable_net(g)], work)
        expect(d[g.e] == 0.0, "reset OR (%s): control: the enable alone is a flop, "
               "depth %s" % (form, d[g.e]))
        got[form] = (g.key, d[nl.enable_net(g)])
        expect(got[form][1] > 0.0, "reset OR (%s): the gate's enable was timed without "
               "its reset (depth 0)" % form)
    if len(got) == 5:
        expect(len(set(got.values())) == 1, "reset OR: the reads differ: %s" % got)
    # A named enable that ORs the reset in is the author's: kept whole, as
    # its waivers name it (ooe_freelist's cand_en_cq01h).
    nl = netlist("named")
    gs = [g for g in nl.groups.values() if g.kind != "ungated"]
    expect(len(gs) == 1 and gs[0].en_name == "x_en",
           "reset OR (named): want the gate on x_en, got %s" % [g.en_name for g in gs])


def charged_budget_selftest(expect):
    """A finding a lead- or credit-marked waiver takes spends no module
    allowance (RI-75, RA-167), each a control, in pure Python (stand-in
    units, no synthesis): rcu_kill's form, eight one-flop credit captures
    and a 3-flop finding in a 300-flop unit (7 flops allowed). With the
    captures credit-waived, the 3 flops are auto-waived and the 11 flops
    count against the block's 2%; with the waiver unmarked, or marked but
    refused, the captures spend the allowance as before and the 3 flops
    stand (the controls)."""
    class _NL:
        flops = range(300)

    class _U:
        name, module, errors, nl, data = "fx_cr", "cg_fx_cr", [], _NL(), {}

    def run(w):
        fs = [Finding("CG-4", "cg_fx_cr", ["cr_q[%d]" % i], "credit capture %d" % i,
                      "fx_cr", 1, True) for i in range(8)]
        fs.append(Finding("CG-4", "cg_fx_cr", ["kack_q"], "kack", "fx_cr", 3, True))
        ws = [dict(w)] if w else []
        fails, _ = policy(fs, {"cg_fx_cr": ("f", "", 1)}, [_U()], ws, {})
        return fails, fs, ws

    w = {"module": "cg_fx_cr", "rule": "CG-4", "target": "cr_q", "why": "control",
         "by": "TI", "date": "2026-11-29", "max_flops": 1, "measured_flops": 1}
    fails, fs, _ = run(dict(w, credit=True))
    kack, cr = fs[-1], fs[:-1]
    expect(not fails and kack.status == "module"
           and all(f.status == "waived" and block_charged(f) for f in cr),
           "credit-waived captures spent the module allowance, or were not waived as "
           "block-charged: %s; kack %s" % (fails, kack.status))
    fails, fs, _ = run(dict(w, lead=True))
    expect(not fails and fs[-1].status == "module",
           "lead-waived flops spent the module allowance: %s" % fails)
    #     Their flops still count against the block's 2%: 11 of 300 (6.0
    #     allowed) fail, naming the credit waiver; 11 of 1000 hold.
    fails, fs, _ = run(dict(w, credit=True))
    saved = globals()["block_parts"]
    try:
        for total, over in ((300, True), (1000, False)):
            globals()["block_parts"] = lambda *a, t=total: (
                t, [("cg_fx_cr", 1, {}, "fx_cr")], [], type("st", (), {"seconds": 0.0}))
            _, bf = block_budget(fs, [("fx_cr", "cg_fx_cr", [], [])], [_U()])
            expect(bool(bf) == over and (not over or any("8 of them waived in their modules" in x
                                                         and "11 flops" in x for x in bf)),
                   "a block of %d flops with 3 auto-waived and 8 credit-waived flops: %s"
                   % (total, bf))
    finally:
        globals()["block_parts"] = saved
    #     Unmarked, the waiver still takes the captures before the allowance
    #     (WI-125, IN-155, WA rev 264): all 8 waived, the 3 flops auto-waived,
    #     and all 11 still count against the block's 2% (Daniel, 2026-12-23:
    #     a waiver takes no flop out of it): 11 of 300 fail, 11 of 1000 hold.
    fails, fs, _ = run(w)
    expect(not fails and fs[-1].status == "module"
           and all(f.status == "waived" and not block_charged(f) for f in fs[:-1]),
           "an unmarked waiver's captures spent the module allowance: %s; %s"
           % (fails, [f.status for f in fs]))
    saved = globals()["block_parts"]
    try:
        for total, over in ((300, True), (1000, False)):
            globals()["block_parts"] = lambda *a, t=total: (
                t, [("cg_fx_cr", 1, {}, "fx_cr")], [], type("st", (), {"seconds": 0.0}))
            bl, bf = block_budget(fs, [("fx_cr", "cg_fx_cr", [], [])], [_U()])
            expect(bool(bf) == over
                   and any("11 outside the rules" in x and "8 of them waived in their modules" in x
                           for x in bl),
                   "a block of %d flops: an unmarked waiver's 8 flops left out of its 2%%: "
                   "%s; %s" % (total, bl, bf))
        #     Ratcheted flops count too: the 8 on the ratchet, not waived,
        #     with the 3 taken, are 11 of 300.
        for f in fs[:-1]:
            f.status = "ratchet"
        globals()["block_parts"] = lambda *a: (
            300, [("cg_fx_cr", 1, {}, "fx_cr")], [], type("st", (), {"seconds": 0.0}))
        bl, bf = block_budget(fs, [("fx_cr", "cg_fx_cr", [], [])], [_U()])
        expect(bf and any("8 of them on the ratchet" in x for x in bl),
               "a block's ratcheted flops left out of its 2%%: %s; %s" % (bl, bf))
    finally:
        globals()["block_parts"] = saved
    #     The control: marked but refused (max_flops 0), the captures spend
    #     the allowance (7 taken, the eighth open), the 3 flops stand, and the
    #     refusal is named; unmarked and refused, the same.
    for ww, what in ((dict(w, credit=True, max_flops=0), "credit"), (dict(w, max_flops=0), "unmarked")):
        fails, fs, _ = run(ww)
        expect(fs[-1].status == "open" and any("refused" in x for x in fails)
               and any("kack" in x for x in fails)
               and sum(f.status == "module" for f in fs[:-1]) == 7,
               "a refused %s waiver's captures left the module allowance: %s" % (what, fails))


def scenario_charge_selftest(expect):
    """A CG-3 gate short in two scenarios is one register's flops, charged
    once (charge_key, WI-123 (6)), in pure Python (stand-in units): an
    8-flop register short in medium and high, in a 400-flop unit (8.0
    allowed), is taken whole and counts 8 in a 400-flop block (8.0
    allowed). The controls: two different 8-flop registers, or one
    register's two gates (two enables), are two charges: one is taken and
    the other stands, and the block counts 16 when both are taken."""
    class _NL:
        flops = range(400)

    class _U:
        name, module, errors, nl, data = "fx_sc", "cg_fx_sc", [], _NL(), {}

    def cg3(reg, sc, en):
        f = Finding("CG-3", "cg_fx_sc", [reg], "%s DCGE short in %s" % (reg, sc), "fx_sc", 8, True)
        f.scenario, f.pct, f.enable = sc, 50.0, en
        return f

    def block(fs, total):
        saved = globals()["block_parts"]
        try:
            globals()["block_parts"] = lambda *a: (
                total, [("cg_fx_sc", 1, {}, "fx_sc")], [], type("st", (), {"seconds": 0.0}))
            return block_budget(fs, [("fx_sc", "cg_fx_sc", [], [])], [_U()])
        finally:
            globals()["block_parts"] = saved

    fs = [cg3("nolo_q", "medium", "nolo_en"), cg3("nolo_q", "high", "nolo_en")]
    lines = module_budget(fs, [_U()])
    expect(all(f.status == "module" for f in fs)
           and any("8 auto-waived in 2 finding(s)" in x for x in lines),
           "one 8-flop register short in two scenarios was not taken once: %s; %s"
           % ([f.status for f in fs], lines))
    bl, bf = block(fs, 400)
    expect(not bf and any("8 outside the rules" in x for x in bl),
           "one register short in two scenarios was charged twice in the block: %s; %s" % (bl, bf))
    #     The controls: two registers, or two gates of one, are two charges.
    for a, b, what in ((("nolo_q", "nolo_en"), ("rdy_q", "rdy_en"), "two registers"),
                       (("nolo_q", "nolo_en"), ("nolo_q", "nolo_b_en"), "two gates of one register")):
        fs = [cg3(a[0], "medium", a[1]), cg3(b[0], "high", b[1])]
        module_budget(fs, [_U()])
        expect(sorted(f.status for f in fs) == ["module", "open"],
               "%s, 8 flops each, both fit an 8.0 allowance: %s" % (what, [f.status for f in fs]))
        for f in fs:
            f.status = "module"
        bl, bf = block(fs, 400)
        expect(bool(bf) and any("16 flops outside the rules" in x for x in bf),
               "%s taken were not charged 16 in the block: %s; %s" % (what, bl, bf))


def reset_global_selftest(expect):
    """RST-2 across blocks against CCV_RST_LAT (TI-961, AR 598, Q-37), in
    pure Python: with the depth 2, a block at 2 and a repeater kind at 2
    pass; a block at 1 fails needing +1, one at 3 fails one over, and one
    not measured fails. The controls: with no CCV_RST_LAT the same
    latencies are report-only, and at the depth they pass. The tree term
    (AR 598 (2)): a block at 1 with one tree stage to it passes, and one at
    2 with one tree stage fails over."""
    class _R:
        module, name, rst_own, src = RPT, "rpt_x", {2: {"r_q"}}, RPT_UNITS_REL

    class _B:
        module, name, rst_own, src = RPT, "rpt_bench", {1: {"r_q"}}, "test/cg/cg-units.json"

    blocks = {"aa": 2, "bb": 1, "cc": 3, "dd": None}
    why = {"dd": "no reset path from the top's rst_n: u_blk's tp_rst, which carries its "
                 "reset, is unconnected"}
    lines, fails = reset_global([_R()], blocks, 2, why=why)
    expect(len(fails) == 3
           and any("block bb: reset arrives at cycle 1" in x and "needs +1" in x for x in fails)
           and any("block cc" in x and "1 reset stage(s) over" in x for x in fails)
           and any("block dd" in x and "not measured" in x for x in fails)
           and not any("block aa" in x or "rpt_x" in x for x in fails),
           "RST-2 global against CCV_RST_LAT 2: %s" % fails)
    expect(any("block dd" in x and "not measured" in x and "u_blk's tp_rst" in x
               for x in fails),
           "RST-2 global's failure gave no cause for the unmeasured block: %s" % fails)
    lines, fails = reset_global([_R()], blocks, None, why=why)
    expect(not fails, "RST-2 global failed with no CCV_RST_LAT: %s" % fails)
    expect(any("block dd" in x and "reset depth not measured" in x and "u_blk's tp_rst" in x
               for x in lines),
           "RST-2 global's report-only read hid the unmeasured block: %s" % lines)
    tpw = {"dd": "u_blk's tp_rst, listed in rtl/x/ccv_x.tp.txt"}
    lines, fails = reset_global([_R()], {"aa": 2, "dd": None}, 2, why=why, tp=tpw)
    expect(not fails and any("block dd" in x and "unmeasured: test-port reset" in x
                             and "ccv_x.tp.txt" in x for x in lines),
           "RST-2 global held an interim top with a listed test-port reset (AR 601): %s %s"
           % (fails, lines))
    lines, fails = reset_global([_R()], {"aa": 2, "dd": None}, None, why=why, tp=tpw)
    expect(not fails and any("block dd" in x and "unmeasured: test-port reset" in x
                             for x in lines),
           "RST-2 global's report-only read lost the test-port reset line: %s" % lines)
    _, fails = reset_global([_R()], {"aa": 2, "dd": 1}, 2, why=why, tp=tpw)
    expect(len(fails) == 1 and "block dd" in fails[0],
           "RST-2 global let a measured block off on a stale test-port entry: %s" % fails)
    _, fails = reset_global([_R()], {"aa": 2}, 2)
    expect(not fails, "RST-2 global refused a block and repeater at the depth: %s" % fails)
    # TI-972: a bench's repeater unit at the default RST_STAGES is no
    # instance of the design's and is not held; the design's at 1 still is.
    lines, fails = reset_global([_R(), _B()], {"aa": 2}, 2)
    expect(not fails and not any("rpt_bench" in x for x in lines),
           "RST-2 global held a bench's own repeater unit to CCV_RST_LAT: %s %s" % (fails, lines))
    _R1 = type("_R1", (_R,), {"rst_own": {1: {"r_q"}}})
    _, fails = reset_global([_R1(), _B()], {"aa": 2}, 2)
    expect(len(fails) == 1 and "repeater rpt_x" in fails[0] and "needs +1" in fails[0],
           "RST-2 global let a design repeater at 1 off beside a bench's: %s" % fails)
    _, fails = reset_global([_R()], {"aa": 2}, 1)
    expect(len(fails) == 2 and any("repeater rpt_x" in x for x in fails),
           "RST-2 global missed a repeater kind over the depth: %s" % fails)
    # TI-975: the selftest's own policy() calls are report-only whatever
    # params hold; a control that names the depth still gets it, and the
    # real run (FIXTURE_LAT off) still reads params.
    global rst_lat, FIXTURE_LAT
    real, was = rst_lat, FIXTURE_LAT
    try:
        rst_lat = lambda: 2
        FIXTURE_LAT = True
        expect(policy_lat() is None and policy_lat(2) == 2,
               "the selftest held its fixtures to params' CCV_RST_LAT: %s %s"
               % (policy_lat(), policy_lat(2)))
        FIXTURE_LAT = False
        expect(policy_lat() == 2, "the real run left params' CCV_RST_LAT out: %s" % policy_lat())
    finally:
        rst_lat, FIXTURE_LAT = real, was
    _, fails = reset_global([], {"aa": 1}, 2, {"block aa": 1})
    expect(not fails, "RST-2 global left out the tree's stage (1 own + 1 tree): %s" % fails)
    _, fails = reset_global([], {"aa": 2}, 2, {"block aa": 1})
    expect(len(fails) == 1 and "(2 own + 1 tree)" in fails[0] and "1 reset stage(s) over" in fails[0],
           "RST-2 global missed 2 own + 1 tree over CCV_RST_LAT 2: %s" % fails)


def bench_selftest(expect):
    """A unit without a bench is refused by name when the units are read
    (MI-194: it was a KeyError deep in the measurement); one with a bench
    loads."""
    import tempfile
    with tempfile.TemporaryDirectory() as d:
        good = {"name": "fx_bench", "module": "m", "bench": {"run": "true", "scope": "tb.u"}}
        bad = {"name": "fx_nobench", "module": "m"}
        refused = {}
        for tag, units in (("good", [good]), ("bad", [good, bad])):
            p = os.path.join(d, tag + ".json")
            json.dump({"units": units}, open(p, "w"))
            try:
                load_units([p])
                refused[tag] = ""
            except SystemExit as e:
                refused[tag] = str(e)
        expect(not refused["good"] and "unit fx_nobench has no bench" in refused["bad"],
               "a unit without a bench was not refused by name when read, or one with a "
               "bench was: %s" % refused)


def spans_aside():
    """Stop as_unit writing holds to the gate's heavy-spans: a selftest's
    fixture units are not the gate's (PI-33)."""
    os.environ.pop("CCV_HEAVY_SPANS", None)


def heavy_selftest(expect):
    """The heavy-unit lock and the light limit, each a control: two heavy
    units never overlap with the lock on and do without it; a light unit
    never runs beside a heavy one, and two light units still run together
    (shared); a nested hold
    does not wait on itself; a command's peak is its own, not check-cg's;
    a light unit over the limit fails, the same unit listed or under it
    does not."""
    import time
    lock = os.path.join(BUILD, "fixture", "heavy.lock")
    os.makedirs(os.path.dirname(lock), exist_ok=True)
    heavy = {"fx_h1", "fx_h2"}
    saved = os.environ.get("CCV_HEAVY_SERIAL")
    saved_times = (UNIT_TIME.copy(), LOCK_WAIT.copy())
    # The fixture units' holds never reach the gate's heavy-spans (PI-33: a
    # gate's selftest wrote fx_h1 and fx_h2 there, and gate-apart failed
    # miu_rtl beside them). The gate's file is set aside for the whole
    # selftest; a stand-in takes its place, and must stay empty.
    saved_spans = os.environ.get("CCV_HEAVY_SPANS")
    stand_in = os.path.join(BUILD, "fixture", "gate-heavy-spans")
    if os.path.exists(stand_in):
        os.remove(stand_in)
    os.environ["CCV_HEAVY_SPANS"] = stand_in
    spans_aside()

    def spans(on, names=("fx_h1", "fx_h2")):
        os.environ["CCV_HEAVY_SERIAL"] = "1" if on else "0"
        out = {}

        def one(name):
            with as_unit(name, heavy, lock):
                t0 = time.monotonic()
                run(["sleep", "0.4"])
                out[name] = (t0, time.monotonic())
        ts = [threading.Thread(target=one, args=(n,)) for n in names]
        for t in ts:
            t.start()
        for t in ts:
            t.join()
        (a0, a1), (b0, b1) = out[names[0]], out[names[1]]
        return a0 < b1 and b0 < a1
    try:
        expect(not spans(True), "two heavy units ran at once with CCV_HEAVY_SERIAL=1")
        expect(spans(False), "two heavy units never overlapped without the lock: the "
               "overlap control cannot see one")
        expect(not spans(True, ("fx_h1", "fx_l1")),
               "a light unit ran beside a heavy one with CCV_HEAVY_SERIAL=1")
        expect(spans(True, ("fx_l1", "fx_l2")),
               "two light units never overlapped with the lock on: light units hold it shared")
        # A heavy unit's exclusive hold is written for gate-apart's off_heavy
        # check (MI-199); a light unit's shared hold is not.
        hs = os.path.join(BUILD, "fixture", "heavy-spans")
        if os.path.exists(hs):
            os.remove(hs)
        saved_hs = os.environ.get("CCV_HEAVY_SPANS")
        os.environ["CCV_HEAVY_SPANS"], os.environ["CCV_HEAVY_SERIAL"] = hs, "1"
        try:
            with as_unit("fx_h1", heavy, lock):
                pass
            with as_unit("fx_l1", heavy, lock):
                pass
        finally:
            if saved_hs is None:
                os.environ.pop("CCV_HEAVY_SPANS", None)
            else:
                os.environ["CCV_HEAVY_SPANS"] = saved_hs
        got = open(hs).read().splitlines() if os.path.exists(hs) else []
        expect(len(got) == 1 and got[0].startswith("unit:fx_h1 "),
               "heavy-spans holds %r, want one unit:fx_h1 hold and no light one" % got)
        os.environ["CCV_HEAVY_SERIAL"] = "1"
        done = []

        def nested():
            with as_unit("fx_h1", heavy, lock):
                with as_unit("fx_h1", heavy, lock):
                    done.append(1)
        t = threading.Thread(target=nested, daemon=True)
        t.start()
        t.join(10)
        expect(done == [1], "a nested hold of the heavy lock waited on itself")
        # Only a unit running alone builds its harness on every core (task 29).
        saved_jobs = os.environ.get("CCV_JOBS")
        os.environ["CCV_JOBS"] = "3"
        try:
            got, big = {}, 64 * LIGHT_RSS_MAX
            with as_unit("fx_h1", heavy, lock):
                got["heavy"] = build_jobs(big)
                got["short"] = build_jobs(2 * LIGHT_RSS_MAX + 1)
                # A g++ job on a large file takes more than the light limit.
                got["wide"] = build_jobs(big, per_job=32 * LIGHT_RSS_MAX)
                got["huge"] = build_jobs(big, per_job=128 * LIGHT_RSS_MAX)
                got["small"] = build_jobs(big, per_job=1)
            got["after"] = build_jobs(big)
            with as_unit("fx_l1", heavy, lock):
                got["light"] = build_jobs(big)
            got["outside"] = build_jobs(big)
            os.environ["CCV_HEAVY_SERIAL"] = "0"
            with as_unit("fx_h1", heavy, lock):
                got["unlocked"] = build_jobs(big)
            os.environ["CCV_HEAVY_SERIAL"] = "1"
        finally:
            if saved_jobs is None:
                os.environ.pop("CCV_JOBS", None)
            else:
                os.environ["CCV_JOBS"] = saved_jobs
        expect(got == {"heavy": 3, "short": 2, "wide": 2, "huge": 1, "small": 3,
                       "after": 1, "light": 1, "outside": 1, "unlocked": 1},
               "harness build jobs %r: want every job for a heavy unit holding the lock "
               "alone, as memory allows, and one otherwise" % got)
        # The per-job memory follows g++'s largest .cpp, never clang++'s
        # (IN, 2026-12-20: ooe_decq_pay_fill's 9 MB files, four at once).
        with tempfile.TemporaryDirectory() as td:
            for f, n in (("a.cpp", 3 << 20), ("b.cpp", 9 << 20), ("c.h", 64 << 20)):
                with open(os.path.join(td, f), "wb") as fh:
                    fh.truncate(n)
            mem = {"gxx": cxx_job_mem(td), "clang": cxx_job_mem(td, "clang++"),
                   "none": cxx_job_mem(os.path.join(td, "missing"))}
        expect(mem == {"gxx": max(LIGHT_RSS_MAX, GXX_BYTES_PER_SRC_BYTE * (9 << 20)),
                       "clang": LIGHT_RSS_MAX, "none": LIGHT_RSS_MAX},
               "harness job memory %r: want g++'s from its largest .cpp, the light "
               "limit for clang++ and for no harness" % mem)
        expect(GXX_BYTES_PER_SRC_BYTE * (9 << 20) > 4 * LIGHT_RSS_MAX,
               "a 9 MB g++ file must count past four light jobs (ooe_decq_pay_fill)")
        saved_peak = dict(PEAK)
        with as_unit("fx_light", set(), lock):
            run([sys.executable, "-c", "b = bytearray(96 << 20); b[::4096] = b'x' * len(b[::4096])"])
        with as_unit("fx_small", set(), lock):
            run(["true"])
        # The command's own peak, not this process's: with 512 MiB held
        # here, `true` must read small, and read big without rss-run.py
        # (the control that sees what it guards; release gate, 2026-11-02).
        global RSS_RUN
        ballast = bytearray(512 << 20)
        ballast[::4096] = b"x" * len(ballast[::4096])
        with as_unit("fx_ballast", set(), lock):
            run(["true"])
        saved_rss_run, RSS_RUN = RSS_RUN, []
        try:
            with as_unit("fx_ballast_bare", set(), lock):
                run(["true"])
        finally:
            RSS_RUN = saved_rss_run
        del ballast
        peak = {u: PEAK[u] for u in ("fx_light", "fx_small", "fx_ballast", "fx_ballast_bare")}
        PEAK.clear()
        PEAK.update(saved_peak)
        expect(peak["fx_ballast"] < 64 << 20, "a command read its parent's size as its own "
               "peak: `true` under 512 MiB of check-cg read %d MiB" % (peak["fx_ballast"] >> 20))
        expect(peak["fx_ballast_bare"] >= 512 << 20, "without tools/rss-run.py, `true` read "
               "%d MiB under 512 MiB of check-cg: the control cannot see a parent's size"
               % (peak["fx_ballast_bare"] >> 20))
        # A hung simulation ends as a failure (IN, 2026-12-16): a command
        # that sleeps past its limit is killed with its whole group, exit
        # 124, named; one inside it runs to its end.
        t0 = time.time()
        with as_unit("fx_hang", set(), lock):
            # SIGTERM ignored, as a deadlocked bench may: SIGKILL follows.
            hung = run(["/bin/sh", "-c", "trap '' TERM; sleep 60 & sleep 60"], limit=1)
        took = time.time() - t0
        expect(hung.returncode == 124 and took < 20 and "still running after 1 s" in hung.stderr,
               "a command past its limit was not ended: exit %d after %.0f s, %r"
               % (hung.returncode, took, hung.stderr[-200:]))
        with as_unit("fx_hang", set(), lock):
            quick = run(["/bin/sh", "-c", "sleep 0.2; echo done"], limit=30)
        expect(quick.returncode == 0 and quick.stdout.strip() == "done",
               "a command inside its limit did not finish: exit %d" % quick.returncode)
        PEAK.pop("fx_hang", None)
        peak = {u: peak[u] for u in ("fx_light", "fx_small")}
        expect(peak["fx_light"] >= 96 << 20, "a command's peak memory was not measured: "
               "%d MiB, want 96 or more" % (peak["fx_light"] >> 20))
        # Heavy units start first, the report keeps its order; without the
        # lock, the queue is the units' own order (the control).
        class _U:
            def __init__(self, name):
                self.name = name
        for on, want in ((True, ["fx_h1", "fx_l1", "fx_l2"]), (False, ["fx_l1", "fx_l2", "fx_h1"])):
            os.environ["CCV_HEAVY_SERIAL"] = "1" if on else "0"
            started = []
            with concurrent.futures.ThreadPoolExecutor(1) as one:
                got = [u.name for u in measured([_U("fx_l1"), _U("fx_l2"), _U("fx_h1")],
                                                lambda u: started.append(u.name), one, heavy=heavy)]
            expect(started == want, "units started %s with CCV_HEAVY_SERIAL=%d, want %s"
                   % (started, on, want))
            expect(got == ["fx_l1", "fx_l2", "fx_h1"], "the report's order changed: %s" % got)
        # Longest first: heavy still first, then the lights slowest first by
        # the record, an unknown light unit before every known one; no
        # record, input order (the control).
        units3 = [_U("fx_l1"), _U("fx_l2"), _U("fx_h1"), _U("fx_l3")]
        os.environ["CCV_HEAVY_SERIAL"] = "1"
        for times, want in (({"fx_l1": 1.0, "fx_l2": 9.0, "fx_h1": 0.5},
                             ["fx_h1", "fx_l3", "fx_l2", "fx_l1"]),
                            (None, ["fx_h1", "fx_l1", "fx_l2", "fx_l3"])):
            started = []
            with concurrent.futures.ThreadPoolExecutor(1) as one:
                got = [u.name for u in measured(units3, lambda u: started.append(u.name),
                                                one, heavy=heavy, times=times)]
            expect(started == want, "units started %s with times %s, want %s"
                   % (started, times, want))
            expect(got == ["fx_l1", "fx_l2", "fx_h1", "fx_l3"],
                   "the report's order changed: %s" % got)
        # The record: written on a clean gate only, read back, merged.
        saved_env = {k: os.environ.get(k) for k in ("CCV_LOGDIR", "CCV_CLEAN_GATE")}
        rec_dir = os.path.join(BUILD, "fixture", "unit-times")
        shutil.rmtree(rec_dir, ignore_errors=True)
        try:
            os.environ["CCV_LOGDIR"] = rec_dir
            UNIT_TIME.clear()
            UNIT_TIME.update({"fx_a": 3.0})
            os.environ["CCV_CLEAN_GATE"] = "0"
            expect(not save_times("fx") and last_times("fx") == {},
                   "a run that was not a clean gate wrote the unit-time record")
            os.environ["CCV_CLEAN_GATE"] = "1"
            save_times("fx")
            UNIT_TIME.clear()
            UNIT_TIME.update({"fx_b": 5.0})
            save_times("fx")
            expect(last_times("fx") == {"fx_a": 3.0, "fx_b": 5.0},
                   "the unit-time record did not keep and merge: %s" % last_times("fx"))
        finally:
            for k, v in saved_env.items():
                if v is None:
                    os.environ.pop(k, None)
                else:
                    os.environ[k] = v
            shutil.rmtree(rec_dir, ignore_errors=True)
        _, f = heavy_check("selftest", set(), 64 << 20, peak)
        expect(len(f) == 1 and "fx_light" in f[0], "a light unit over the limit, not on the "
               "list, passed: %s" % f)
        _, f = heavy_check("selftest", {"fx_light"}, 64 << 20, peak)
        expect(not f, "a listed heavy unit failed the light limit: %s" % f)
        _, f = heavy_check("selftest", set(), 256 << 20, peak)
        expect(not f, "units under the light limit failed it: %s" % f)
        os.environ["CCV_HEAVY_SERIAL"] = "0"
        expect(heavy_check("selftest", set(), 64 << 20, peak) == ([], []),
               "the light limit was checked with the lock off")
    finally:
        for c, v in zip((UNIT_TIME, LOCK_WAIT), saved_times):
            c.clear()
            c.update(v)
        if saved is None:
            os.environ.pop("CCV_HEAVY_SERIAL", None)
        else:
            os.environ["CCV_HEAVY_SERIAL"] = saved
        leaked = open(stand_in).read().splitlines() if os.path.exists(stand_in) else []
        if saved_spans is None:
            os.environ.pop("CCV_HEAVY_SPANS", None)
        else:
            os.environ["CCV_HEAVY_SPANS"] = saved_spans
        expect(not leaked, "check-cg's selftest wrote %d fixture holds into the gate's "
               "heavy-spans (%s): gate-apart fails a section beside them (PI-33)"
               % (len(leaked), ", ".join(l.split()[0] for l in leaked[:3])))


def late_reads(u, mods):
    """Everything a run reads of a unit after source_findings, as text: the
    report, its findings but the source ones, CG-4, the registers the
    budgets count, its key, its arrays and macros, and each flop's and
    macro clock's name. Netlist.compact must leave all of it as it was."""
    import contextlib
    import io
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        report(u, True)
    nl = u.nl
    out = [buf.getvalue()]
    out += sorted(str(f) for f in unit_findings(u) + scenario_findings(u)
                  + coverage_check(mods, [u]))
    out += [sorted(unit_regs(u).items()), cg_keyed([u])[0][1],
            sorted(array_fanout(nl).items()), sorted(macro4_findings(u).items())]
    out += [(q, nl.best(q), nl.net_name(q, True)) for q in nl.flops]
    out += [nl.net_name(clk, True) for _, _, clk, _ in nl.macros]
    return [repr(x) for x in out]


def compact_selftest(expect, units, mods):
    """SW-3: a unit's netlist compacted once source_findings has run reads
    the same in everything read later, and holds no cells, drivers or other
    nets' names; source_findings on it refuses (the control: a compact that
    kept the cells would let it run)."""
    for u in units:
        if u.nl is None or u.errors:
            continue
        before = late_reads(u, mods)
        n_alias = len(u.nl.alias)
        u.nl.compact()
        after = late_reads(u, mods)
        diff = [(a, b) for a, b in zip(before, after) if a != b]
        expect(before == after, "%s reads otherwise after its netlist is compacted: %s"
               % (u.name, diff[:2] or (len(before), len(after))))
        keep = set(u.nl.flops) | {clk for _, _, clk, _ in u.nl.macros}
        expect(not hasattr(u.nl, "cells") and not hasattr(u.nl, "driver")
               and set(u.nl.alias) <= keep and len(u.nl.alias) <= n_alias,
               "%s's compacted netlist still holds its cells or other nets' names" % u.name)
        try:
            source_findings(u)
            ran = True
        except AttributeError:
            ran = False
        expect(not ran, "source_findings ran on %s's compacted netlist" % u.name)


def selftest():
    global FIXTURE_LAT
    FIXTURE_LAT = True
    try:
        return _selftest()
    finally:
        FIXTURE_LAT = False


def _selftest():
    bad = []
    os.makedirs(os.path.join(BUILD, "fixture"), exist_ok=True)
    bench = os.path.join(BUILD, "fixture", "bench")
    files = ["test/cg/fixtures/%s.sv" % m for m in MEASURED_FIXTURES]
    r = run(["verilator", "--binary", "--timing", "--trace", "-Wno-fatal", "-Wno-lint",
             "-Wno-style", "--top-module", "tb_cg_fixture", "--Mdir", bench, "-o", "tb",
             os.path.join(ROOT, "test", "cg", "tb_cg_fixture.sv")] + files)
    if r.returncode:
        sys.stderr.write(r.stdout + r.stderr)
        return 1
    vcds = {}
    for sc in SCENARIOS:
        vcds[sc] = os.path.join(BUILD, "fixture", "%s.vcd" % sc)
        r = run([os.path.join(bench, "tb"), "+scenario=" + sc, "+vcd=" + vcds[sc], "+n=1500"],
                limit=SIM_LIMIT)
        if r.returncode:
            sys.stderr.write(r.stdout + r.stderr)
            return 1
    mods = {m: (f, lint.strip_comments(open(os.path.join(ROOT, f)).read()), 1)
            for m, f in zip(MEASURED_FIXTURES, files)}
    units = {m: fixture_unit("fx_" + m.split("_")[-1], m) for m in mods}
    for u in units.values():
        u.measure(vcds=vcds)
        if u.errors:
            bad.append("fixture %s not measured: %s" % (u.module, u.errors[0]))
    if bad:
        for x in bad:
            sys.stderr.write("check-cg selftest: %s\n" % x)
        return 1
    allu = list(units.values())
    # Control: a unit whose bench fails a scenario is a failure, not a skip.
    failing = Unit({"name": "fx_fails", "module": "cg_fx_good", "files": ["test/cg/fixtures/cg_fx_good.sv"],
                    "clock": "clk", "reset": "rst",
                    "bench": {"run": "exit 1", "scope": "tb_cg_fixture.u_good"}}, "selftest")
    failing.measure()
    if not unmeasured([failing]):
        bad.append("a unit whose bench fails was not reported")
    bad += size_claims()
    bad += child_note_claims()

    def findings():
        out = []
        for u in allu:
            out += source_findings(u) + unit_findings(u) + scenario_findings(u)
        return out + form_check(mods, allu) + coverage_check(mods, allu)
    every = findings()

    def has(rule, mod, reg, fs=None):
        return [f for f in (every if fs is None else fs)
                if f.rule == rule and f.module == mod and
                (reg is None or any(reg_is(r, reg) for r in f.regs))]

    checks = 0

    def expect(cond, what):
        nonlocal checks
        checks += 1
        if not cond:
            bad.append(what)

    # 0. Each unit's work directory goes once it is measured (DA,
    #    2026-11-09), and nothing measured changes: cg_fx_good measured
    #    with CCV_KEEP_UNIT_BUILD=1 keeps its directory, without it leaves
    #    none, and the two read the same numbers, findings and unit_key. A
    #    unit that failed keeps its directory. Every control below reads
    #    the fixtures' units with their directories gone (unless kept).
    runs, was = {}, os.environ.get("CCV_KEEP_UNIT_BUILD")
    try:
        for keep in ("1", "0"):
            os.environ["CCV_KEEP_UNIT_BUILD"] = keep
            x = fixture_unit("fx_keep%s" % keep, "cg_fx_good")
            shutil.rmtree(x.dir, ignore_errors=True)
            x.measure(vcds=vcds)
            runs[keep] = x
    finally:
        if was is None:
            os.environ.pop("CCV_KEEP_UNIT_BUILD", None)
        else:
            os.environ["CCV_KEEP_UNIT_BUILD"] = was
    kept, gone = runs["1"], runs["0"]

    def as_read(u):
        return sorted(str(f).replace(u.name, "U") for f in
                      source_findings(u) + unit_findings(u) + scenario_findings(u))
    expect(os.path.isfile(os.path.join(kept.dir, "net.json")),
           "with CCV_KEEP_UNIT_BUILD=1 a measured unit's work directory was removed")
    expect(not os.path.exists(gone.dir),
           "a measured unit's work directory was left: %s" % gone.dir)
    expect(not kept.errors and not gone.errors and kept.data == gone.data
           and kept.obs == gone.obs and as_read(kept) == as_read(gone)
           and cg_keyed([kept])[0][1] == cg_keyed([gone])[0][1],
           "a unit measured with its work directory cleaned reads otherwise than one kept")
    expect(os.path.isdir(failing.dir), "a unit that failed lost its work directory")
    expect(keep_unit_build() or not any(os.path.exists(u.dir) for u in allu),
           "a fixture unit's work directory was left after it was measured")

    # 1. The compliant fixtures have nothing but their flopped reset and
    #    valid, which their allowance takes: a 20-flop gate, a 256-flop gate,
    #    and a free-running LFSR, which is ungated by measurement.
    for m in ("cg_fx_good", "cg_fx_wide"):
        other = [str(f) for f in every if f.module == m and
                 not (f.rule in ("CG-1", "CG-4") and f.regs <= {"rst_q", "v_q"})]
        expect(not other, "compliant fixture %s has findings: %s" % (m, other))
    # 1b. The module's reset does not split an enable: st_q, with it, and d_q,
    #     without, are one gate.
    gs = [g for g in units["cg_fx_good"].nl.groups.values()
          if any(reg_is(r, "st_q") for r in g.best)]
    expect(len(gs) == 1 and gs[0].gated and any(reg_is(r, "d_q") for r in gs[0].best),
           "a register with the module's reset did not share its enable's gate")
    # 2. CG-1: a register written every cycle, idle when its input is.
    expect(has("CG-1", "cg_fx_form", "d_q"), "CG-1 missed a register under no enable")
    # 3. CG-1: an enable that is an expression.
    expect(any("expression" in f.msg for f in has("CG-1", "cg_fx_form", "e_q")),
           "CG-1 missed an expression enable")
    # 4. CG-1: an enable named, but not <what>_en.
    expect(any("not named" in f.msg for f in has("CG-1", "cg_fx_form", "n_q")),
           "CG-1 missed an enable not named _en")
    # 5. CG-2: an add and a compare into the gate.
    expect(has("CG-2", "cg_fx_deep", "d_q"), "CG-2 missed a deep enable")
    expect(not has("CG-2", "cg_fx_deep", "acc_q"), "CG-2 flagged a shallow enable")
    # 6. CG-3: eight flops enabled on every valid, almost never changing.
    expect(has("CG-3", "cg_fx_dcge", "hit_q"), "CG-3 missed a low-DCGE gate")
    expect(not has("CG-3", "cg_fx_wide", None), "CG-3 flagged a good gate")
    # 7. CG-4: a 4-flop group is no clock gate, and it holds still when idle.
    expect(has("CG-4", "cg_fx_small", "c_q"), "CG-4 missed flops in a group under %d"
           % MIN_FLOPS)
    expect(not has("CG-3", "cg_fx_small", None) and not has("CG-2", "cg_fx_small", None),
           "a group under %d was judged as a clock gate" % MIN_FLOPS)
    #    A waiver may name it by any alias of its flops (read_slang keeps an
    #    unpacked array whole): c_q is out_d, and a waiver of out_d takes it;
    #    one of in_d does not (the control). Its count stays c_q's.
    c4 = [f for f in has("CG-4", "cg_fx_small", None) if "c_q" in f.regs]
    wv = lambda t: [{"module": "cg_fx_small", "rule": "CG-4", "target": t}]
    expect(len(c4) == 1 and waiver_for(c4[0], wv("out_d")) and not waiver_for(c4[0], wv("in_d"))
           and c4[0].regs == {"c_q"},
           "a CG-4 finding's waiver does not match every alias of its flops, or the alias "
           "was counted: %s" % [(sorted(f.regs), sorted(f.also)) for f in c4])
    # 8. The replay: a trace from another module is refused.
    u = fixture_unit("fx_swap", "cg_fx_good", scope="tb_cg_fixture.u_dcge")
    u.measure(vcds=vcds)
    expect(any("differ" in e for e in u.errors), "a trace of another module replayed clean")
    # 8a. EI-36: the replay compares from the first edge. An output the
    #     trace has wrong on cycle 0 alone, before any edge, replays clean;
    #     the same flip one cycle later still differs (the control).
    def flipped(name, at):
        f = fixture_unit(name, "cg_fx_good")
        orig = f.traces

        def traces(vcds):
            out = orig(vcds)
            for snaps in out.values():
                snaps.rows[at] ^= 1 << snaps.at["out_d"][0]
            return out
        f.traces = traces
        f.measure(vcds=vcds)
        return f
    f0 = flipped("fx_cyc0", 0)
    expect(not f0.errors, "an output wrong on cycle 0 alone, before the first edge, "
           "failed the replay: %s" % f0.errors[:1])
    f1 = flipped("fx_cyc1", 1)
    expect(any("differ" in e for e in f1.errors),
           "an output wrong on cycle 1, after the first edge, replayed clean")
    # 8b. A clang++ harness (replay_cxx, RI-10) replays as g++'s does: every
    #     flop and enable on every cycle alike, and it too refuses the
    #     swapped trace.
    ref = units["cg_fx_good"]
    cl = fixture_unit("fx_good_clang", "cg_fx_good")
    cl.spec["replay_cxx"] = "clang++"
    cl.measure(vcds=vcds)
    expect(not cl.errors and cl.obs and cl.obs == ref.obs,
           "a clang++ replay differs from the g++ one: %s"
           % (cl.errors[:1] or sorted(sc for sc in ref.obs if cl.obs.get(sc) != ref.obs[sc])))
    expect(cl.data == ref.data, "a clang++ replay measured otherwise than g++'s")
    # 8d. MI-267: a blackboxed child that imports a package the unit lists
    #     only in "files" builds in the harness, which compiles the unit's
    #     package files first, and replays as the unit without it does; a
    #     package the blackbox map names too is read once.
    pk = fixture_unit("fx_good_pkg", "cg_fx_good")
    pk.spec["files"] = ["test/cg/fixtures/cg_fx_pkg.sv"] + pk.spec["files"]
    pk.spec["blackbox"] = {"cg_fx_bbimp": "test/cg/fixtures/cg_fx_bbimp.sv"}
    try:
        pk.measure(vcds=vcds)
        pke = pk.errors
    except SystemExit as e:
        pke = [str(e)]
    expect(not pke and pk.obs == ref.obs,
           "a blackboxed child importing a package from the unit's files did not "
           "build or replay: %s" % (pke[:1] or "the replay differs"))
    pk2 = fixture_unit("fx_good_pkg2", "cg_fx_good")
    pk2.spec["files"] = ["test/cg/fixtures/cg_fx_pkg.sv"] + pk2.spec["files"]
    pk2.spec["blackbox"] = {"cg_fx_pkg": "test/cg/fixtures/cg_fx_pkg.sv"}
    expect(pk2.harness_pkgs() == [] and pk.harness_pkgs() == ["test/cg/fixtures/cg_fx_pkg.sv"],
           "the harness reads a package twice, or not at all: %s, %s"
           % (pk.harness_pkgs(), pk2.harness_pkgs()))
    # 8c. OI-157: a unit holds its scenarios' changes by value, not the
    #     trace. Every mask's change count from them equals the trace's, and a
    #     unit that is not the selftest's keeps no trace.
    expect(ref.obs and set(ref.counted) == set(ref.obs), "the selftest's unit kept no trace")
    for sc, obs in sorted(ref.obs.items()):
        dat, counted = ref.data[sc], ref.counted[sc]
        masks = [1 << p for p in range(max(obs, default=0).bit_length())]
        masks += [g for g in (sum(1 << p for p in lay["q"]) for lay in ref.layout.values()) if g]
        for mask in masks:
            want = sum(1 for t in counted if (obs[t] ^ obs[t + 1]) & mask)
            expect(changed(dat, mask) == want, "%s: changed() counts %d cycles for mask %x, "
                   "the trace %d" % (sc, changed(dat, mask), mask, want))
    plain = Unit(dict(ref.spec, name="fx_plain"), "selftest")
    plain.measure(vcds=vcds)
    expect(not plain.errors and not plain.obs and plain.data == ref.data,
           "a unit not the selftest's kept its trace, or measured otherwise without it")
    u = fixture_unit("fx_swap_clang", "cg_fx_good", scope="tb_cg_fixture.u_dcge")
    u.spec["replay_cxx"] = "clang++"
    u.measure(vcds=vcds)
    expect(any("differ" in e for e in u.errors),
           "a trace of another module replayed clean under clang++")
    # 9. The scenarios: swapped idle and high, and one too short.
    g = units["cg_fx_good"]
    saved = dict(g.data)
    g.data["idle"], g.data["high"] = saved["high"], saved["idle"]
    expect(any("activity" in f.msg for f in scenario_findings(g)),
           "swapped idle and high scenarios passed")
    g.data = dict(saved)
    g.data["medium"] = dict(saved["medium"], cycles=MIN_CYCLES - 1)
    expect(any("under %d" % MIN_CYCLES in f.msg for f in scenario_findings(g)),
           "a short scenario passed")
    g.data = saved

    def run_policy(mods_in, waivers=(), ratchet=None, baseline=RATCHET_BASELINE, parts=(),
                   fratchet=None, fbaseline=FINDINGS_BASELINE):
        fs = [f for f in findings() if f.module in mods_in]
        us = [x for x in allu if x.module in mods_in]
        ws = [dict(w) for w in waivers]
        fails, lines = policy(fs, {m: mods[m] for m in mods_in if m in mods}, us, ws,
                              ratchet or {}, baseline=baseline, parts=parts,
                              fratchet=fratchet, fbaseline=fbaseline)
        if parts and os.environ.get("CG_SELFTEST_VERBOSE"):
            print("\n".join("    " + x for x in lines if x.startswith("block")))
        return fails, fs

    # 10. Waivers: one that excuses a finding clears it; one that excuses
    #     nothing is refused. hit_q's DCGE by scenario, and d_q's flops,
    #     are the thresholds the waivers below state (OI-66).
    hit_dcge = {f.scenario: f.pct for f in has("CG-3", "cg_fx_dcge", "hit_q")}
    hit_floor = {"floor_pct": dict(hit_dcge), "measured_pct": dict(hit_dcge)}
    d_flops = max((f.flops for f in has("CG-1", "cg_fx_form", "d_q")), default=0)
    d_most = {"max_flops": d_flops, "measured_flops": d_flops}
    expect(hit_dcge and d_flops, "no CG-3 finding on hit_q or CG-1 on d_q to waive: %s, %s"
           % (hit_dcge, d_flops))
    w_ok = dict({"module": "cg_fx_dcge", "rule": "CG-3", "target": "hit_q", "why": "control",
                 "by": "TI", "date": "2026-10-16"}, **hit_floor)
    fails, _ = run_policy(("cg_fx_good", "cg_fx_dcge"), [w_ok])
    expect(not fails, "a waiver did not clear its finding: %s" % fails)
    w_stale = {"module": "cg_fx_good", "rule": "CG-3", "target": "d_q", "why": "control",
               "by": "TI", "date": "2026-10-16"}
    fails, _ = run_policy(("cg_fx_good",), [w_stale])
    expect(any("excuses nothing" in x for x in fails), "a stale waiver was accepted")
    # 11. The ratchet: a listed module that meets the rule must leave it; a
    #     module outside the baseline cannot join it.
    fails, _ = run_policy(tuple(mods), ratchet={"cg_fx_good": {}, "cg_fx_form": {}},
                          baseline={"cg_fx_good"})
    expect(any("cg_fx_good now meets the rule" in x for x in fails),
           "a ratcheted module that passes stayed on the list")
    expect(any("cg_fx_form was not on the list" in x for x in fails), "the ratchet grew")
    # 12. Coverage: a module with flops and no unit.
    fails, _ = policy([], mods, [x for x in allu if x.module != "cg_fx_form"], [], {})
    expect(any("cg_fx_form" in x and "no clock-gating unit" in x for x in fails),
           "a module with no unit passed")
    # 13. The module budget. Fewer than CCV_CG_MODULE_FLOPS flops are taken
    #     whatever the module's size; past that, 2% of its flops; past both,
    #     the finding stands; a name is never taken; a waiver for what a
    #     module budget took is refused.
    fails, fs = run_policy(("cg_fx_small",))
    expect(not fails and all(f.status == "module" for f in has("CG-4", "cg_fx_small", "c_q", fs)),
           "a module's 4 loose flops were not taken by its fixed allowance: %s" % fails)
    fails, fs = run_policy(("cg_fx_big",))
    expect(not fails and all(f.status == "module" for f in has("CG-1", "cg_fx_big", "idle_q", fs))
           and has("CG-1", "cg_fx_big", "idle_q", fs),
           "a 521-flop module's 9 loose flops were not taken by its 2%%: %s" % fails)
    fails, _ = run_policy(("cg_fx_form",))
    expect(any("CG-1 cg_fx_form" in x and "d_q" in x for x in fails),
           "16 loose flops in a small module were taken")
    fails, fs = run_policy(("cg_fx_name",))
    expect(any("not named" in x for x in fails)
           and all(f.status == "module" for f in has("CG-4", "cg_fx_name", "n_q", fs)),
           "a misnamed enable was auto-waived, or its flops were not: %s" % fails)
    w_small = {"module": "cg_fx_small", "rule": "CG-4", "target": "c_q", "why": "control",
               "by": "TI", "date": "2026-10-17"}
    fails, _ = run_policy(("cg_fx_small",), [w_small])
    expect(any("excuses nothing" in x for x in fails),
           "a waiver for what a module budget takes was accepted")
    # 13b. A --unit run (EI, re TI-913) holds the unit to its module's
    #     budget as the full run does: within it passes, past it fails;
    #     a waiver of the module the unit does not use is a note there, for
    #     the full run to decide over every unit of the module.
    def run_unit(mods_in, waivers=()):
        fs = [f for f in findings() if f.module in mods_in]
        return unit_policy(fs, mods, [x for x in allu if x.module in mods_in],
                           [dict(w) for w in waivers], {}, {})
    hard, _, notes = run_unit(("cg_fx_small",))
    expect(not hard, "a --unit run failed a unit within its module budget: %s" % hard)
    hard, _, _ = run_unit(("cg_fx_form",))
    expect(any("CG-1 cg_fx_form" in x and "d_q" in x for x in hard),
           "a --unit run passed a unit past its module budget")
    hard, _, notes = run_unit(("cg_fx_good",), [w_stale])
    expect(not hard and any("excuses nothing" in x for x in notes),
           "a --unit run failed, or dropped, a waiver only the full run can judge: %s, %s"
           % (hard, notes))
    #     And to the block read: every design file read together, so a file
    #     that imports a package the read does not list fails it, though
    #     the module is in no block; with the package listed it elaborates.
    imp = ["test/cg/fixtures/cg_fx_small.sv", "test/cg/fixtures/cg_fx_pkgimp.sv"]
    _, rfail = block_reads({}, [("fx_imp", "cg_fx_small", imp, [])])
    expect(any("fx_imp" in x and "cg_fx_pkg" in x for x in rfail),
           "the block read passed a file whose package it does not read: %s" % rfail)
    ok_l, rfail = block_reads({}, [("fx_imp_ok", "cg_fx_small",
                                  ["test/cg/fixtures/cg_fx_pkg.sv"] + imp, [])])
    expect(not rfail and ok_l, "the block read failed with the package listed: %s" % rfail)
    # 13c. Interim sums (MA 630, DI-272): an interim top joins the block sums
    #     only when tools/interim-sums.json lists it, with its ruling; an
    #     assembled top always does. A listed top that is no longer interim
    #     is a spent entry and fails; one not yet in rtl/ is a line.
    expect(summed(False, False) and summed(True, True) and not summed(True, False),
           "summed(): an unlisted interim top joins the sums, or a listed or assembled one "
           "does not")
    tmp = os.path.join(BUILD, "fx-interim-sums.json")
    os.makedirs(BUILD, exist_ok=True)
    with open(tmp, "w") as fh:
        json.dump({"_note": "x", "ok": {"by": "MA 630"}, "noby": {"why": "x"}}, fh)
    ent, ifl = interim_sums(tmp)
    expect(set(ent) == {"ok"} and any("noby cites no ruling" in x for x in ifl),
           "interim_sums: an entry with no ruling was taken: %s %s" % (ent, ifl))
    more, il = interim_sums_check({"a": {"by": "r"}, "b": {"by": "r"}, "c": {"by": "r"}},
                                  {"a": True, "b": False, "c": None})
    expect(len(more) == 1 and "lists b" in more[0] and len(il) == 2,
           "interim_sums_check: a spent entry passed, or a live or pending one failed: %s %s"
           % (more, il))
    #     And partitions() takes it: with every block listed, exactly the
    #     tree's interim tops (ccv_<b>.tp.txt listing a port) join the blocks
    #     an empty list gives; listed or not, an assembled top is there.
    interim = set()
    for tp in glob.glob(os.path.join(ROOT, "rtl", "**", "ccv_*.tp.txt"), recursive=True):
        b = os.path.basename(tp)[len("ccv_"):-len(".tp.txt")]
        if links.interim_top(os.path.dirname(tp), b):
            interim.add(b)
    blocks_now = json.load(open(os.path.join(ROOT, "params", "blocks.json")))
    all_listed = {b["name"]: {"by": "fx"} for b in (blocks_now["blocks"] if isinstance(blocks_now, dict)
                                               else blocks_now)}
    p0 = {x[0] for x in partitions(None, {})}
    p1 = {x[0] for x in partitions(None, all_listed)}
    expect(p1 - p0 == interim and not (p0 & interim),
           "partitions(): listing every block added %s, not the interim tops %s"
           % (sorted(p1 - p0), sorted(interim)))
    # 14. The block budget: what the modules took counts against 2% of the
    #     block's flops, per instance. 8 of 520 holds; 13 of 269 does not.
    fx = ["test/cg/fixtures/%s.sv" % m for m in ("cg_fx_wide", "cg_fx_small")]
    p_ok = ("fx_ok", "cg_fx_blk_ok", fx + ["test/cg/fixtures/cg_fx_blk_ok.sv"], [])
    p_over = ("fx_over", "cg_fx_blk_over", fx + ["test/cg/fixtures/cg_fx_blk_over.sv"], [])
    small = ("cg_fx_small", "cg_fx_wide")
    fails, _ = run_policy(small, parts=[p_ok])
    expect(not fails, "a block within its 2%% failed: %s" % fails)
    fails, _ = run_policy(small, parts=[p_over])
    expect(any("block fx_over" in x and "over its" in x for x in fails),
           "a block over its 2% with its modules' auto-waivers passed")
    #     A lead waiver ("lead": true) excuses its module on the condition
    #     that its flops fit the block's 2% (Daniel's ruling on RI-15, RA rev
    #     87; RI-17): d_q's 16 flops, waived as a lead in cg_fx_form, put a
    #     305-flop block over its 6.1. The same waiver without the mark is
    #     charged too (Daniel, 2026-12-23), and a mark that is not a boolean
    #     is refused. A credit
    #     waiver ("credit": true, Daniel on RI-14, RA rev 88) is charged the
    #     same way.
    p_wv = ("fx_wv", "cg_fx_blk_wv", ["test/cg/fixtures/%s.sv" % m for m in
                                      ("cg_fx_wide", "cg_fx_form", "cg_fx_blk_wv")], [])
    w_d = dict({"module": "cg_fx_form", "rule": "CG-1", "target": "d_q", "why": "control",
                "by": "TI", "date": "2026-11-06"}, **d_most)
    fails, fs = run_policy(("cg_fx_form", "cg_fx_wide"), [dict(w_d, lead=True)], parts=[p_wv])
    expect(any(f.status == "waived" for f in has("CG-1", "cg_fx_form", "d_q", fs))
           and any("block fx_wv" in x and "waived in their modules" in x for x in fails),
           "a block over its 2%% with a lead waiver's flops passed: %s" % fails)
    fails, _ = run_policy(("cg_fx_form", "cg_fx_wide"), [dict(w_d, credit=True)], parts=[p_wv])
    expect(any("block fx_wv" in x and "waived in their modules" in x for x in fails),
           "a block over its 2%% with a credit waiver's flops passed: %s" % fails)
    #     A block waiver ("block": true, DI-238, MA rev 564) is charged the
    #     same way, and only with the ruling it rests on.
    fails, fs = run_policy(("cg_fx_form", "cg_fx_wide"),
                           [dict(w_d, block=True, ruling="MA rev 564")], parts=[p_wv])
    expect(any(f.status == "waived" for f in has("CG-1", "cg_fx_form", "d_q", fs))
           and any("block fx_wv" in x and "waived in their modules" in x for x in fails)
           and not any("ruling" in x for x in fails),
           "a block over its 2%% with a block waiver's flops passed: %s" % fails)
    fails, _ = run_policy(("cg_fx_form",), [dict(w_d, block=True)])
    expect(any('"block": true charges' in x for x in fails),
           "a block waiver without its ruling passed")
    fails, _ = run_policy(("cg_fx_form",), [dict(w_d, block="yes", ruling="MA rev 564")])
    expect(any("block is 'yes'" in x for x in fails), "a block mark that is not a boolean passed")
    #     Unmarked, the same waiver's flops count all the same (Daniel,
    #     2026-12-23: a waiver takes no flop out of the block's 2%).
    fails, _ = run_policy(("cg_fx_form", "cg_fx_wide"), [w_d], parts=[p_wv])
    expect(any("block fx_wv" in x and "waived in their modules" in x for x in fails),
           "a block over its 2%% with an unmarked waiver's flops passed: %s" % fails)
    fails, _ = run_policy(("cg_fx_form",), [dict(w_d, lead="yes")])
    expect(any("lead is 'yes'" in x for x in fails), "a lead mark that is not a boolean passed")
    fails, _ = run_policy(("cg_fx_form",), [dict(w_d, credit=1)])
    expect(any("credit is 1" in x for x in fails), "a credit mark that is not a boolean passed")
    # 15. The block budget is a sum of parts (Daniel, 2026-11-06): no
    #     netlist of the block is synthesised, so none can disagree with the
    #     replayed ones (the old cross-check's hazard, a block netlist Yosys
    #     read differently, is gone with it). What stands in its place is
    #     that every instance is counted by a unit at its own parameters and
    #     read: cg_fx_blk_ok's 520 flops are its three instances' units'
    #     replayed counts (2 x 257 + 6); with cg_fx_small's unit read with CG_FX_MISREAD
    #     (a 3-bit counter: another design than the block's), no unit stands
    #     for u_s0, and the block fails naming it, rather than count 519.
    total, inst, cover, _ = block_parts("fx_ok", p_ok[1], p_ok[2], [], allu)
    want = 2 * len(units["cg_fx_wide"].nl.flops) + len(units["cg_fx_small"].nl.flops)
    expect(total == want == 520 and not cover,
           "a block's flops are not its instances' units' sum: %d, want %d (520): %s"
           % (total, want, cover))
    expect(keep_unit_build() or not os.path.exists(os.path.join(BUILD, "struct_blk_fx_ok")),
           "a structural read's work directory was left once read")
    mis = __import__("copy").copy(units["cg_fx_small"])
    mis.spec = dict(mis.spec, name="fx_small_misread", defines=["CG_FX_MISREAD"])
    mis.name = "fx_small_misread"
    _, _, cover, _ = block_parts("fx_ok_mis", p_ok[1], p_ok[2], [],
                                 [units["cg_fx_wide"], mis])
    expect(any("cg_fx_small #(defaults)" in x and "u_s0" in x and "CG_FX_MISREAD" in x
               for x in cover),
           "a unit of another read of a module stood for the block's instance: %s" % cover)
    #     Coverage, by parameters: a block instance whose module no unit
    #     measures at its parameters fails, naming both (below, with the
    #     repeaters: cg_fx_wrap_ok's one-stage 16-bit repeater with only
    #     the two-stage unit). And a block whose module has flops and no unit
    #     at all fails the same way.
    _, _, cover, _ = block_parts("fx_ok_nos", p_ok[1], p_ok[2], [], [units["cg_fx_wide"]])
    expect(any("cg_fx_small" in x and "no clock-gating unit at its parameters" in x
               and "none" in x for x in cover),
           "a block instance with no unit was counted as nothing: %s" % cover)
    # 15b. A register in a generate, each way on its own enable, its findings
    #      each taken by the module budget (cg_fx_gen): counted in the block
    #      by each way's own flops in the unit's netlist, not every way's
    #      (OI-89), and a finding with no unit by its registers there, as its
    #      module budget took it.
    _, fs = run_policy(("cg_fx_gen",))
    gu = units["cg_fx_gen"]
    took = [f for f in fs if f.module == "cg_fx_gen" and f.status == "module"
            and any(r.startswith("g_way[") for r in f.regs)]
    el = {"inst": [("cg_fx_gen", 1, unit_regs(gu), None)]}
    diff = [(str(f), took_flops(el, f), unit_flops(gu, f)) for f in took
            if took_flops(el, f) != unit_flops(gu, f)]
    expect(len(took) == 2 and not diff,
           "a generate's ways were counted together, or not taken apart: %s %s"
           % ([str(f) for f in took], diff))
    # 15c. Nothing of a child is synthesised in a block's read (Daniel,
    #      2026-11-06): a child with a combinational loop, which the strict
    #      Yosys refuses to synthesise (OI-44), reads structurally; the same
    #      hierarchy synthesised with its children kept fails, so the read
    #      would have failed had it synthesised the child.
    lf = ["test/ngd/fixtures/ngd_fx_loopkid.sv"]
    try:
        st = Structure("fx_loopkid", "ngd_fx_blk_loopkid", lf)
        ok_read = "ngd_fx_loop" in {src_name(t) for _, t in st.cells(st.top)}
    except SystemExit as e:
        ok_read = "read failed: %s" % e
    r = run(["yosys", "-q", "-p", "; ".join(read_cmds(lf) + [
        "hierarchy -top ngd_fx_blk_loopkid", "setattr -mod -set keep_hierarchy 1 *",
        "synth -top ngd_fx_blk_loopkid"])])
    expect(ok_read is True and r.returncode != 0,
           "a block's structural read synthesised a child, or the looped child synthesises "
           "(read: %s; synthesis exit %d)" % (ok_read, r.returncode))
    # 16. CG-5 and RST-1, from a netlist (cg_fx_src): a gate enabled
    #     straight from an input, the reset port in a gate's enable, an ICG
    #     enabled from an input; the reset port on a flop's reset pin and
    #     straight out; and a gate on the module's own flop, which passes.
    u = Unit({"name": "fx_src", "module": "cg_fx_src",
              "files": ["test/cg/fixtures/cg_fx_src.sv"], "clock": "clk", "reset": "rst",
              "blackbox": {ICG: "rtl/ctech/sim/%s.sv" % ICG}}, "selftest")
    u.synth()
    u.measure_depth()
    sf = source_findings(u)
    expect(has("CG-5", "cg_fx_src", "a_q", sf), "CG-5 missed a gate enabled from an input")
    expect(any("rst" in f.msg for f in has("CG-5", "cg_fx_src", "d_q", sf)),
           "CG-5 missed the reset port in an enable")
    expect(has("CG-5", "cg_fx_src", "u_icg", sf), "CG-5 missed an ICG enabled from an input")
    expect(not has("CG-5", "cg_fx_src", "b_q", sf), "CG-5 flagged a gate on a flop")
    #     A strap (Daniel, 2026-12-19) is a tied constant, no other module's
    #     logic: in_v declared one, a_q's gate passes; the reset still reaches
    #     d_q's. Undeclared (above) it is CG-5's. A trace that moves a strap
    #     after the first reset is refused; before it, or held, it is not.
    global STRAPS_GIVEN
    keep_s, STRAPS_GIVEN = STRAPS_GIVEN, {"cg_fx_src": {"in_v"}}
    try:
        ss = source_findings(u)
    finally:
        STRAPS_GIVEN = keep_s
    expect(not has("CG-5", "cg_fx_src", "a_q", ss) and has("CG-5", "cg_fx_src", "d_q", ss),
           "a declared strap into an enable was CG-5's, or it excused the reset: %s"
           % [str(f) for f in ss if f.rule == "CG-5"])
    tr = [{"rst": 0, "k": 2}, {"rst": 1, "k": 5}, {"rst": 0, "k": 5}, {"rst": 0, "k": 5}]
    expect(strap_moves(tr, {"k"}, "rst") == [], "a strap set before the first reset, then "
           "held, was refused: %s" % strap_moves(tr, {"k"}, "rst"))
    tr[3]["k"] = 6
    expect(strap_moves(tr, {"k"}, "rst") == [("k", 2)],
           "strap control: a strap that moved after the reset passed")
    expect(strap_moves(tr, {"k"}, "!rst") == [("k", 3)] and strap_moves(tr, {"k"}) == [("k", 3)],
           "strap control: an active-low reset or none read the trace wrong")
    r1 = has("RST-1", "cg_fx_src", None, sf)
    expect(r1 and "reset pin of c_q" in r1[0].msg and "output port rst_o" in r1[0].msg
           and "logic into d_en" in r1[0].msg,
           "RST-1 missed the reset port used before a flop: %s" % [str(f) for f in r1])
    expect(not has("RST-1", "cg_fx_good", None) and not has("CG-5", "cg_fx_good", None),
           "a flopped reset and a flopped valid were refused")
    #     A blackboxed design child with its own unit flops the reset it takes
    #     on its own reset port (OI-71): the parent passes it there, and on
    #     any other pin still refuses it; with no unit for the child, both.
    pu = Unit({"name": "fx_parent", "module": "cg_fx_parent",
               "files": ["test/cg/fixtures/cg_fx_parent.sv"], "clock": "clk", "reset": "rst",
               "blackbox": {"cg_fx_good": "test/cg/fixtures/cg_fx_good.sv"}}, "selftest")
    pu.synth()
    pu.measure_depth()
    pr = has("RST-1", "cg_fx_parent", None, source_findings(pu, {"cg_fx_good": "rst"}))
    expect(pr and "pin in_v of u_bad" in pr[0].msg and "u_ok" not in pr[0].msg,
           "RST-1 took a child's data pin, or refused its own reset port: %s" % [str(f) for f in pr])
    pr = has("RST-1", "cg_fx_parent", None, source_findings(pu))
    expect(pr and "pin rst of u_ok" in pr[0].msg,
           "RST-1 passed a reset into a child with no unit of its own: %s" % [str(f) for f in pr])
    #     A blackboxed child with no unit and no state of its own is trusted
    #     as a pass-through (SI-31): its reset reaches only its children's
    #     trusted reset ports, recursively (u_w, and u_w2 around it); the
    #     reset into logic, onto a data pin, out of a port, or a flop of the
    #     child's own, and it is refused (u_bad, u_pin, u_out, u_ff). RST-2
    #     takes the trusted ones as children, at the stage on their port.
    wf = "test/cg/fixtures/cg_fx_wire.sv"
    wu = Unit({"name": "fx_wparent", "module": "cg_fx_wparent",
               "files": ["test/cg/fixtures/cg_fx_wparent.sv"], "clock": "clk", "reset": "rst",
               "blackbox": {m: wf for m in ("cg_fx_wire", "cg_fx_wire2", "cg_fx_wire_bad",
                                            "cg_fx_wire_pin", "cg_fx_wire_out",
                                            "cg_fx_wire_ff")}}, "selftest")
    wu.synth()
    wu.measure_depth()
    gu = Unit({"name": "fx_good", "module": "cg_fx_good", "files": ["test/cg/fixtures/cg_fx_good.sv"],
               "clock": "clk", "reset": "rst"}, "selftest")
    rp = child_resets([gu, wu])
    pr = has("RST-1", "cg_fx_wparent", None, source_findings(wu, rp))
    msg = pr[0].msg if pr else ""
    refused = {x for x in ("u_w", "u_w2", "u_bad", "u_pin", "u_out", "u_ff")
               if re.search(r"pin rst of %s\b" % x, msg)}
    expect(refused == {"u_bad", "u_pin", "u_out", "u_ff"},
           "RST-1 on pass-throughs (SI-31): refused %s, want u_bad, u_pin, u_out and u_ff: %s"
           % (sorted(refused), msg))
    expect(rp.get("cg_fx_wire") == "rst" and rp.get("cg_fx_wire2") == "rst"
           and all(rp.get(m) is None for m in ("cg_fx_wire_bad", "cg_fx_wire_pin",
                                                "cg_fx_wire_out", "cg_fx_wire_ff"))
           and "state of its own" in rp.why.get("cg_fx_wire_ff", ""),
           "the pass-through rule (SI-31) misread a fixture: %s, %s"
           % ({m: rp.get(m) for m in sorted(rp.through)}, rp.why))
    expect({"u_w", "u_w2"} <= set(wu.rst_kids) and not {"u_bad", "u_ff"} & set(wu.rst_kids),
           "RST-2 took the wrong pass-throughs as children (SI-31): %s" % sorted(wu.rst_kids))
    expect(child_resets([gu]).get("cg_fx_wire") is None,
           "a module no unit blackboxes was trusted as a pass-through (SI-31)")
    # 17. CG-5 and RST-1 are ratcheted per finding: one listed is excused and
    #     the module's others are not, nor a gate only some of whose
    #     registers are listed; one that now passes, or one outside the
    #     baseline, is refused.
    a5 = [f for f in has("CG-5", "cg_fx_src", "a_q", sf) if f.regs >= {"a_q", "a2_q"}]
    fails, _ = policy(a5, {"cg_fx_src": ("f", "", 1)}, [u], [], {},
                      fratchet={"cg_fx_src": ["CG-5 a_q"]}, fbaseline={("cg_fx_src", "CG-5 a_q")})
    expect(a5 and any("a2_q" in x for x in fails),
           "a gate was excused with one of its two registers listed: %s" % fails)
    fb = {("cg_fx_form", "CG-5 e_q"), ("cg_fx_good", "CG-5 d_q")}
    fails, fs = run_policy(("cg_fx_form",), fratchet={"cg_fx_form": ["CG-5 e_q"]},
                           fbaseline=fb)
    expect(all(f.status == "ratchet" for f in has("CG-5", "cg_fx_form", "e_q", fs))
           and any("CG-5 cg_fx_form" in x and "n_q" in x for x in fails),
           "the finding ratchet excused too little or too much: %s" % fails)
    fails, _ = run_policy(("cg_fx_good",), fratchet={"cg_fx_good": ["CG-5 d_q"]}, fbaseline=fb)
    expect(any("CG-5 d_q now meets the rule" in x for x in fails),
           "a ratcheted finding that passes stayed on the list")
    fails, _ = run_policy(("cg_fx_form",), fratchet={"cg_fx_form": ["CG-5 n_q"]}, fbaseline=fb)
    expect(any("CG-5 n_q was not on the list" in x for x in fails), "the finding ratchet grew")
    # 19. The waiver path (OI-59). A waiver of each rule clears its finding
    #     with no ratchet or RTL change, and a waiver on a group clears that
    #     group only. A CG-5 waiver must name every input reaching the
    #     enable and state its total depth, the latest input's arrival plus
    #     the cone, within CCV_NGD_CG_EN: a_q's enable is in_v itself (cone
    #     0), so it passes at an arrival of 2, and is refused at the default
    #     13, unnamed, understated or with no total. Beside a ratchet entry
    #     for the same registers, a waiver passes and the entry is reported
    #     as superseded; a waiver of a rule outside WAIVER_RULES is refused.
    def wv(mod, rule, target, **kw):
        return dict({"module": mod, "rule": rule, "target": target, "why": "control",
                     "by": "TI", "date": "2026-10-20"}, **kw)

    def cleared(rule, mod, reg, mods_in, w):
        fails, fs = run_policy(mods_in, [w])
        hit = has(rule, mod, reg, fs)
        return (hit and all(f.status == "waived" for f in hit)
                and not any(rule in x and reg in x for x in fails)
                and not any("waiver" in x for x in fails))
    for rule, mod, reg, kw in (("CG-1", "cg_fx_form", "d_q", d_most),
                               ("CG-2", "cg_fx_deep", "d_q", {}),
                               ("CG-3", "cg_fx_dcge", "hit_q", hit_floor)):
        expect(cleared(rule, mod, reg, (mod,), wv(mod, rule, reg, **kw)),
               "a %s waiver did not clear %s %s on its own" % (rule, mod, reg))
    # 19a. Thresholds (Daniel's decision, OA's response OI-66). A CG-3
    #      waiver at hit_q's measured DCGE clears it; one a point above in
    #      any scenario fails, the finding standing and the refusal naming
    #      the floor; a floor over what it records, or none, is refused. An
    #      allowance waiver at d_q's flop count clears it; one flop under
    #      fails; none is refused.
    sc0 = sorted(hit_dcge)[0] if hit_dcge else "idle"
    up = {sc: v + (1 if sc == sc0 else 0) for sc, v in hit_dcge.items()}
    for what, kw, want in (
            ("a point above the measurement", {"floor_pct": up, "measured_pct": up},
             "under the waiver's floor"),
            ("over what it records", {"floor_pct": up, "measured_pct": hit_dcge},
             "is over the"),
            ("with no floor", {}, "no floor_pct")):
        fails, fs = run_policy(("cg_fx_dcge",), [wv("cg_fx_dcge", "CG-3", "hit_q", **kw)])
        expect(any(want in x for x in fails)
               and any(f.status == "open" for f in has("CG-3", "cg_fx_dcge", "hit_q", fs)),
               "a CG-3 waiver %s was accepted: %s" % (what, fails))
    for what, kw, want in (
            ("one flop under", {"max_flops": d_flops - 1, "measured_flops": d_flops},
             "over its max_flops"),
            ("with no flop count", {}, "no max_flops")):
        fails, fs = run_policy(("cg_fx_form",), [wv("cg_fx_form", "CG-1", "d_q", **kw)])
        expect(any(want in x for x in fails)
               and any(f.status == "open" for f in has("CG-1", "cg_fx_form", "d_q", fs)),
               "an allowance waiver %s was accepted: %s" % (what, fails))
    #      A CG-3 waiver may name one gate by its enable (OA's response
    #      OI-66): naming hit_q's clears it; naming another leaves it open
    #      and excuses nothing.
    hit_en = {f.enable for f in has("CG-3", "cg_fx_dcge", "hit_q")}
    expect(len(hit_en) == 1, "hit_q's CG-3 findings name enables %s, not one" % hit_en)
    en = next(iter(hit_en), "")
    fails, fs = run_policy(("cg_fx_dcge",), [wv("cg_fx_dcge", "CG-3", "hit_q", enable=en, **hit_floor)])
    expect(not fails and all(f.status == "waived" for f in has("CG-3", "cg_fx_dcge", "hit_q", fs)),
           "a CG-3 waiver naming hit_q's enable %s did not clear it: %s" % (en, fails))
    fails, fs = run_policy(("cg_fx_dcge",), [wv("cg_fx_dcge", "CG-3", "hit_q", enable=en + "_other",
                                                **hit_floor)])
    expect(any("excuses nothing" in x for x in fails)
           and all(f.status == "open" for f in has("CG-3", "cg_fx_dcge", "hit_q", fs)),
           "a CG-3 waiver naming another enable cleared hit_q: %s" % fails)
    srcmod = {"cg_fx_src": ("f", "", 1)}
    a5 = [f for f in has("CG-5", "cg_fx_src", "a_q", sf) if f.regs >= {"a_q", "a2_q"}]
    d5 = has("CG-5", "cg_fx_src", "d_q", sf)
    r1 = has("RST-1", "cg_fx_src", None, sf)
    fast = {("cg_fx_src", "in_v"): 2.0}

    def src_policy(fs, ws, **kw):
        for f in fs:
            f.status = "open"
        return policy(fs, srcmod, [u], [dict(w) for w in ws], {}, arrivals=fast, **kw)
    w_a = wv("cg_fx_src", "CG-5", "a_q", ports=["in_v"], enable_ngd=2.0)
    fails, _ = src_policy(a5 + d5, [w_a])
    expect(a5 and all(f.status == "waived" for f in a5)
           and all(f.status == "open" for f in d5) and d5
           and not any("a_q" in x for x in fails) and any("d_q" in x for x in fails),
           "a CG-5 waiver on a_q's group did not clear the whole group, or cleared another: %s"
           % fails)
    expect(a5 and a5[0].cone == 0.0 and a5[0].inputs == {"in_v"},
           "a_q's enable was not timed as in_v alone: cone %s, inputs %s"
           % (a5 and a5[0].cone, a5 and a5[0].inputs))
    fails, _ = src_policy(r1, [wv("cg_fx_src", "RST-1", "rst")])
    expect(r1 and all(f.status == "waived" for f in r1) and not fails,
           "an RST-1 waiver did not clear its finding: %s" % fails)
    for what, w, arr, want in (
            ("at the default arrival", w_a, {}, "over %g" % NGD_MAX),
            ("with in_v unnamed", dict(w_a, ports=["in_d"]), fast, "does not name input(s) in_v"),
            ("understating its total", dict(w_a, enable_ngd=1.0), fast, "under the measured"),
            ("with no total", {k: v for k, v in w_a.items() if k != "enable_ngd"}, fast,
             "no enable_ngd")):
        for f in a5:
            f.status = "open"
        fails, _ = policy(a5, srcmod, [u], [dict(w)], {}, arrivals=arr)
        expect(any(want in x for x in fails) and all(f.status == "open" for f in a5),
               "a CG-5 waiver %s was accepted: %s" % (what, fails))
    fb5 = {("cg_fx_src", "CG-5 a_q"), ("cg_fx_src", "CG-5 a2_q")}
    for f in a5:
        f.status = "open"
    fails, lines = policy(a5, srcmod, [u], [dict(w_a)], {}, arrivals=fast,
                          fratchet={"cg_fx_src": ["CG-5 a_q", "CG-5 a2_q"]}, fbaseline=fb5)
    expect(not fails and any("superseded by a waiver" in x for x in lines),
           "a waiver beside a ratchet entry for the same registers failed, or the entry was "
           "not reported as superseded: %s" % fails)
    fails, _ = run_policy(("cg_fx_form",), [wv("cg_fx_form", "CG-9", "d_q")])
    expect(any("not one a waiver may name" in x for x in fails),
           "a waiver of an unknown rule was accepted")
    # 19c. RST-2 (Daniel, 2026-11-09): reset arrives in one cycle at every
    #      endpoint. (a) cg_fx_rst2a's a_q at stage 1 and b_q at 2: caught,
    #      a_q needing +1. Across a blackboxed child (cg_fx_good, latency 1),
    #      at module level (reset_tree) and over the block's structural read
    #      (block_reset): (b) the parent at 1 handing its flopped reset to
    #      the child, which arrives at 2: caught, "needs +1"; (c) the same
    #      padded a stage: passes; (d) the child on the raw port reset
    #      beside the parent at 1: passes; a wrapper with no state feeding
    #      (c), at 2, and the child, at 1, from its port: caught at the
    #      wrapper. (e) A waiver clears (a); a stale one is refused.
    good = units["cg_fx_good"]
    gfile = "test/cg/fixtures/cg_fx_good.sv"

    def rst2_unit(mod, kid=True):
        x = Unit({"name": "fx_" + mod[6:], "module": mod,
                  "files": ["test/cg/fixtures/%s.sv" % mod], "clock": "clk", "reset": "rst",
                  "blackbox": {"cg_fx_good": gfile} if kid else {}}, "selftest")
        x.synth()
        return x
    ua = rst2_unit("cg_fx_rst2a", kid=False)
    fa = has("RST-2", "cg_fx_rst2a", None, source_findings(ua))
    expect(len(fa) == 1 and fa[0].regs == {"a_q"} and "needs +1 reset stage" in fa[0].msg
           and "b_q" in fa[0].msg,
           "RST-2 missed a module whose flops take reset at stages 1 and 2: %s"
           % [str(f) for f in fa])
    expect(not has("RST-2", "cg_fx_good", None),
           "RST-2 flagged a module whose endpoints all take reset at stage 1")
    kids = {}
    for v in "pbd":
        kids[v] = rst2_unit("cg_fx_rst2" + v)
        own = has("RST-2", kids[v].module, None, source_findings(kids[v], {"cg_fx_good": "rst"}))
        expect(not own and set(kids[v].rst_own) == {2 if v == "b" else 1}
               and set(kids[v].rst_kids) == {"u_kid"},
               "RST-2: %s's own endpoints, or its child's reset port, read wrong: %s, %s, %s"
               % (kids[v].module, dict(kids[v].rst_own), kids[v].rst_kids, own))
    for v, want in (("p", True), ("b", False), ("d", False)):
        mf, _, lats = reset_tree([kids[v], good])
        hit = has("RST-2", kids[v].module, None, mf)
        expect(bool(hit) == want and (not want or (hit[0].regs == {"p_q"}
                                                    and "needs +1 reset stage" in hit[0].msg
                                                    and "instance u_kid" in hit[0].msg))
               and lats.get(kids[v].name) == (2 if v in "pb" else 1),
               "RST-2 across a child (cg_fx_rst2%s) %s: %s, latency %s"
               % (v, "missed" if want else "refused a balanced parent", [str(f) for f in hit],
                  lats.get(kids[v].name)))
        for f in kids[v].__dict__.keys() & {"rst2_tree"}:
            delattr(kids[v], f)
        bf, blat = block_reset("fx_rst2" + v, "cg_fx_rst2" + v,
                               [gfile, "test/cg/fixtures/cg_fx_rst2%s.sv" % v], [],
                               [kids[v], good])
        hit = has("RST-2", kids[v].module, None, bf)
        expect(bool(hit) == want and (not want or ("needs +1" in hit[0].msg
                                                    and "block fx_rst2p" in hit[0].msg))
               and blat == (2 if v in "pb" else 1),
               "RST-2 over the block cg_fx_rst2%s %s: %s, latency %s"
               % (v, "missed" if want else "refused a balanced parent", [str(f) for f in bf],
                  blat))
    bf, _ = block_reset("fx_rst2w", "cg_fx_rst2w",
                        [gfile, "test/cg/fixtures/cg_fx_rst2b.sv",
                         "test/cg/fixtures/cg_fx_rst2w.sv"], [], [kids["b"], good])
    hit = has("RST-2", "cg_fx_rst2w", None, bf)
    expect(len(bf) == 1 and hit and hit[0].regs == {"u_one"}
           and "instance u_one, needs +1" in hit[0].msg,
           "RST-2 missed a wrapper feeding children of latency 2 and 1: %s" % [str(f) for f in bf])
    # Q-37: an interim top whose children's reset comes from a test port
    # the wrapper leaves unconnected (ccv_ooe's) has no depth from rst, and
    # RESET_WHY names the port; the control connects it and measures 1.
    tfile = "test/cg/fixtures/cg_fx_rst2t.sv"
    _, tlat = block_reset("fx_rst2t", "cg_fx_rst2t", [gfile, tfile], [], [good])
    tw = RESET_WHY.get("fx_rst2t", "")
    expect(tlat is None and "u_blk.u_kid's rst" not in tw and "u_blk's tp_rst" in tw
           and "unconnected" in tw,
           "RST-2 global: an interim top's unconnected test-port reset read %s (%r)" % (tlat, tw))
    # AR 601: cg_fx_rst2i.tp.txt lists tp_rst, so fx_rst2t is exempt; cg_fx_rst2j's
    # lists another port (its own only in a comment), so fx_rst2u is held, and
    # fx_rst2v, with one listed and one unlisted cut, is held too.
    tt = RESET_TP.get("fx_rst2t", "")
    expect("u_blk's tp_rst" in tt and "test/cg/fixtures/cg_fx_rst2i.tp.txt" in tt,
           "RST-2 global: a test port the interim top's .tp.txt lists was not exempt: %r" % tt)
    # Two reset ports at one level (ccv_ooe's u_cg on rst, the rest on tp_rst):
    # the unconnected one is still the cut, and the exemption still holds;
    # both wired from rst measures 1.
    _, xlat = block_reset("fx_rst2x", "cg_fx_rst2x", [gfile, tfile], [], [good])
    xw, xt = RESET_WHY.get("fx_rst2x", ""), RESET_TP.get("fx_rst2x", "")
    expect(xlat is None and "u_blk's tp_rst, which carries its reset, is unconnected" in xw
           and "cg_fx_rst2k.tp.txt" in xt,
           "RST-2 global: a level with two reset ports hid its unconnected test port: %s %r %r"
           % (xlat, xw, xt))
    _, ylat = block_reset("fx_rst2y", "cg_fx_rst2y", [gfile, tfile], [], [good])
    expect(ylat == 1 and "fx_rst2y" not in RESET_WHY,
           "RST-2 global: a level with two reset ports, both from rst, read %s (%r)"
           % (ylat, RESET_WHY.get("fx_rst2y")))
    for v in "uv":
        _, ulat = block_reset("fx_rst2" + v, "cg_fx_rst2" + v, [gfile, tfile], [], [good])
        expect(ulat is None and "fx_rst2" + v not in RESET_TP and "fx_rst2" + v in RESET_WHY,
               "RST-2 global: fx_rst2%s, an unlisted test-port reset, was exempt: %s %r"
               % (v, ulat, RESET_TP.get("fx_rst2" + v)))
    _, clat = block_reset("fx_rst2c", "cg_fx_rst2c", [gfile, tfile], [], [good])
    expect(clat == 1 and "fx_rst2c" not in RESET_WHY and "fx_rst2c" not in RESET_TP,
           "RST-2 global: a test-port reset the wrapper connects to rst read %s (%r)"
           % (clat, RESET_WHY.get("fx_rst2c")))
    amod = {"cg_fx_rst2a": ("f", "", 1)}
    fails, _ = policy(list(fa), amod, [ua], [wv("cg_fx_rst2a", "RST-2", "a_q")], {})
    expect(fa and all(f.status == "waived" for f in fa) and not fails,
           "an RST-2 waiver did not clear its finding: %s" % fails)
    fails, _ = policy([], amod, [ua], [wv("cg_fx_rst2a", "RST-2", "b_q")], {})
    expect(any("RST-2 b_q excuses nothing" in x for x in fails),
           "a stale RST-2 waiver was accepted: %s" % fails)
    # 18. Every repeater instantiation is a unit, checked like any module.
    #     Its control pulses (valid, wake, credit and stall at each stage,
    #     and the flopped reset) count against its wrapper's budget, not its
    #     own allowance (Daniel, 2026-10-19): two stages of a 16-bit slot,
    #     nine of them in 41 flops, pass. Its lead slice does not: with a
    #     16-bit lead, whose first-stage flops are written every cycle, one
    #     stage of a 64-bit slot is past its allowance; without, it passes.
    rtext = lint.strip_comments(open(os.path.join(ROOT, "rtl/phys/ccv_common_rpt.sv")).read())
    rregs = {reg_base(r) for r in module_regs(rtext)}
    expect(set(RPT_CONTROL + RPT_BOUNDARY) <= rregs and "lead_q" in rregs
           and "lead_q" not in RPT_CONTROL + RPT_BOUNDARY,
           "RPT_CONTROL or RPT_BOUNDARY names registers the repeater lacks, or a link stage's "
           "lead slice: %s, %s" % (sorted(set(RPT_CONTROL + RPT_BOUNDARY) - rregs), sorted(rregs)))
    expect(not rpt_control(Finding("CG-1", "cg_fx_small", {"valid_q"}, "", flops=1,
                                   budgetable=True))
           and not rpt_control(Finding("CG-1", RPT, {"valid_q", "g_stage[0].g_slot[0].lead_q"},
                                       "", flops=2, budgetable=True))
           and rpt_control(Finding("CG-1", RPT, {"g_stage[1].valid_q"}, "", flops=1,
                                   budgetable=True))
           and rpt_control(Finding("CG-1", RPT, {"g_stage[0].g_slot[0].g_lead.g_bnd.bnd_lead_q"},
                                   "", flops=16, budgetable=True)),
           "another module's register of a control pulse's name, or a repeater finding with "
           "its lead slice in it, went to the wrapper's budget, or a stage's valid did not")
    rus = load_units([os.path.join(FIXTURE_DIR, "rpt-units.json")])
    rmod = {RPT: ("rtl/phys/ccv_common_rpt.sv", rtext, 1)}
    rwaivers = [w for w in load(WAIVERS, "waivers") if w["module"] == RPT]
    rfails, rfs = {}, {}
    for ru in rus:
        ru.measure()
        fs = source_findings(ru) + unit_findings(ru) + scenario_findings(ru)
        fs += form_check(rmod, [ru]) + coverage_check(rmod, [ru])
        rfails[ru.name], _ = policy(fs, rmod, [ru], [dict(w) for w in rwaivers], {})
        rfs[ru.name] = fs
        if ru.errors:
            rfails[ru.name] += ru.errors
    expect(not rfails["fx_rpt_plain"], "a repeater instantiation within its allowance "
           "failed: %s" % rfails["fx_rpt_plain"])
    expect(any("lead_q" in x for x in rfails["fx_rpt_lead"]),
           "a repeater whose lead slice is past its allowance passed: %s" % rfails["fx_rpt_lead"])
    #     A boundary stage's lead slice goes to the wrapper (DA tab rev 108):
    #     with no link stage it passes; behind a link stage at a destination
    #     end, the first stage's lead is a link stage's, and still fails.
    bnd = {reg_base(r) for f in rfs["fx_rpt_bnd"] if f.status == "wrapper" and f.flops
           for r in f.regs}
    expect(not rfails["fx_rpt_bnd"] and "bnd_lead_q" in bnd,
           "a boundary stage's lead slice was held to the repeater's own allowance, or not sent "
           "to its wrapper's: %s; %s" % (rfails["fx_rpt_bnd"], sorted(bnd)))
    expect(any("lead_q" in x and "bnd_lead_q" not in x for x in rfails["fx_rpt_bnd_dst"]),
           "a link stage's lead slice at a destination end passed as a boundary's: %s"
           % rfails["fx_rpt_bnd_dst"])
    #     A finding on part of a vector counts its bits only in the kept
    #     elaboration (RI-13): 32 of a 64-flop register, the whole for a bare
    #     name, and never more than the register has.
    el = {"inst": [("m", 2, {"v": 64, "w": 8})]}
    tf = [took_flops(el, Finding("CG-3", "m", r, "")) for r in
          ({"v[31:0]"}, {"v"}, {"v[3]", "w"}, {"w[15:0]"})]
    expect(tf == [64, 128, 18, 16], "a part-vector finding's flops in the kept elaboration: "
           "%s, not [64, 128, 18, 16]" % tf)
    ctl = [f for f in rfs["fx_rpt_narrow2"] if f.status == "wrapper" and f.flops]
    expect(not rfails["fx_rpt_narrow2"] and {reg_base(r) for f in ctl for r in f.regs}
           == set(RPT_CONTROL),
           "a two-stage repeater's control pulses were held to its own allowance, or not all "
           "sent to its wrapper's: %s; %s" % (rfails["fx_rpt_narrow2"],
                                               sorted(r for f in ctl for r in f.regs)))
    #     And they count against the wrapper: with one stage beside two
    #     cg_fx_wide, 7 of 535 flops hold its 2%; with two stages beside
    #     one, 10 of 298 do not. Each repeater is counted by the unit at its
    #     instance's parameters (fx_rpt_narrow1, fx_rpt_narrow2), and the
    #     control pulses charged are that unit's.
    wide = next(x for x in allu if x.module == "cg_fx_wide")
    wmods = {"cg_fx_wide": mods["cg_fx_wide"], RPT: rmod[RPT]}
    wfiles = ["rtl/phys/ccv_common_rpt.sv", "test/cg/fixtures/cg_fx_wide.sv"]
    nars = [next(x for x in rus if x.name == n) for n in ("fx_rpt_narrow1", "fx_rpt_narrow2")]

    def wrap_policy(top, nar):
        part = (top[6:], top, wfiles + ["test/cg/fixtures/%s.sv" % top], [])
        fs = [f for f in findings() if f.module == "cg_fx_wide"]
        fs += form_check(rmod, nar) + coverage_check(rmod, nar)
        for x in nar:
            fs += unit_findings(x)
        return policy(fs, wmods, [wide] + nar, [dict(w) for w in rwaivers], {}, parts=[part])
    for top, want in (("cg_fx_wrap_ok", False), ("cg_fx_wrap_over", True)):
        fails, blines = wrap_policy(top, nars)
        if os.environ.get("CG_SELFTEST_VERBOSE"):
            print("\n".join("    " + x for x in blines))
        over = [x for x in fails if "block %s" % top[6:] in x and "over its" in x]
        expect(bool(over) == want and len(fails) == len(over),
               "a wrapper %s its 2%% with its repeater's control pulses %s: %s"
               % ((("over", "passed") if want else ("within", "failed")) + (fails,)))
    #     Coverage by parameters: with only the two-stage unit, the
    #     one-stage repeater in cg_fx_wrap_ok is measured by no unit, and
    #     the block fails naming the module and its parameters.
    fails, _ = wrap_policy("cg_fx_wrap_ok", nars[1:])
    expect(any("block wrap_ok" in x and "ccv_common_rpt #(" in x and "STAGES=1" in x
               and "PAYLOAD_W=16" in x and "u_rpt" in x and "no clock-gating unit" in x
               for x in fails),
           "a repeater instance at parameters no unit measures passed: %s" % fails)
    # 19. A register's (* keep *) copies (check-ngd's NGD-7) survive
    #     synthesis in a unit (KEEP_FLOPS), so the block's sum counts both:
    #     where unmarked copies merge into one, six flops fewer.
    kf = ["test/ngd/fixtures/ngd_fx_shared.sv"]

    def synth_flops(name, mod, files):
        x = Unit({"name": name, "module": mod, "files": files}, "selftest")
        x.synth()
        return len(x.nl.flops)
    kept = synth_flops("fx_keep", "ngd_fx_split", kf)
    bare = synth_flops("fx_bare", "ngd_fx_split_bare", kf)
    expect(kept == bare + 6, "(* keep *) copies of a 6-bit register were merged, or unmarked "
           "ones were not: %d flops kept, %d bare" % (kept, bare))
    # 19b. An inner helper is its parent's logic (OI-78): the parent's unit
    #      flattens it, so its constant bit's flop is dropped (3 flops, not
    #      4), and the block counts the parent's unit alone: the helper,
    #      with no state of its own, needs no unit and adds nothing.
    inf = ["test/cg/fixtures/cg_fx_inner.sv"]
    iu = Unit({"name": "fx_inner", "module": "cg_fx_inner", "files": inf}, "selftest")
    iu.synth()
    total, _, cover, _ = block_parts("fx_inner", "cg_fx_inner", inf, [], [iu])
    expect(len(iu.nl.flops) == 3 and total == 3 and not cover,
           "an inner helper's constant bit: %d flops in its parent's unit, %d in the block "
           "(want 3, 3): %s" % (len(iu.nl.flops), total, cover))
    # 19c. A memory read at a gated address flop keeps the RTL's flops:
    #      synth's memory_dff would merge h_q into the read port and
    #      memory_map build an ungated copy of it ($rdreg, 4 flops more:
    #      155 under plain synth).
    rf = ["test/cg/fixtures/cg_fx_rdreg.sv"]
    ru = Unit({"name": "fx_rdreg", "module": "cg_fx_rdreg", "files": rf}, "selftest")
    ru.synth()
    expect(not ru.errors and len(ru.nl.flops) == 151,
           "a memory's read port took a register the RTL never had: %s flops, want 151 %s"
           % (len(ru.nl.flops) if ru.nl else "no", ru.errors))
    # 19d. A (* keep *) register array, which read_slang reads as a memory,
    #      keeps its flops: two arrays of 2 x 4 bits written alike, and the
    #      6 flops before them, 22 (11 when the copies were merged).
    kf2 = ["test/cg/fixtures/cg_fx_keeparr.sv"]
    ku = Unit({"name": "fx_keeparr", "module": "cg_fx_keeparr", "files": kf2}, "selftest")
    ku.synth()
    expect(not ku.errors and len(ku.nl.flops) == 22,
           "a (* keep *) register array's copies were merged: %s flops, want 22 %s"
           % (len(ku.nl.flops) if ku.nl else "no", ku.errors))
    # 20. The synthesis cache: a header the script reads only through -I
    # changes, and the cache must miss, not hand back the old netlist.
    inc = os.path.join(BUILD, "fixture", "cache_inc")
    os.makedirs(inc, exist_ok=True)
    top = os.path.join(BUILD, "fixture", "cache_top.sv")
    with open(top, "w") as fh:
        fh.write('`include "cache_w.svh"\nmodule cache_top(input logic clk, input logic [W-1:0] d,'
                 ' output logic [W-1:0] q);\n  always_ff @(posedge clk) q <= d;\nendmodule\n')
    widths = []
    for w in (3, 5):
        with open(os.path.join(inc, "cache_w.svh"), "w") as fh:
            fh.write("localparam int W = %d;\n" % w)
        nj = os.path.join(BUILD, "fixture", "cache_%d.json" % w)
        r = yosys_json(["read_verilog -sv -I%s %s" % (os.path.relpath(inc, ROOT),
                                                     os.path.relpath(top, ROOT)),
                        "synth -flatten -top cache_top"], nj)
        widths.append(sum(1 for c in json.load(open(nj))["modules"]["cache_top"]["cells"].values()
                          if "DFF" in c["type"].upper()) if not r.returncode else -1)
    expect(widths == [3, 5], "the synthesis cache handed back a netlist after an -I header "
           "changed: %s flops, want [3, 5]" % widths)
    # 20a. An entry that is not a whole netlist is a miss, synthesised again
    # and cached whole (DI-237), and Yosys exiting 0 with an empty netlist
    # fails, with nothing cached.
    cmd20 = ["read_verilog -sv -I%s %s" % (os.path.relpath(inc, ROOT), os.path.relpath(top, ROOT)),
             "synth -flatten -top cache_top"]
    ent = os.path.join(SYNTH_CACHE, synth_key(cmd20, ROOT, _YOSYS_VERSION[0],
                                              shutil.which("yosys")) + ".json")
    for cut in (b"", b'{\n  "creator": "Yosys'):
        with open(ent, "wb") as fh:
            fh.write(cut)
        nj = os.path.join(BUILD, "fixture", "cache_cut.json")
        r = yosys_json(cmd20, nj)
        got = (sum(1 for c in json.load(open(nj))["modules"]["cache_top"]["cells"].values()
                   if "DFF" in c["type"].upper()) if not r.returncode else -1)
        expect(got == 5 and whole_json(ent),
               "the synthesis cache served a %s entry, or did not cache it whole again: %s flops"
               % ("zero-byte" if not cut else "cut-short", got))
    real_run = globals()["run"]

    def empty_run(cmd, cwd=ROOT, **kw):
        o = [c for c in cmd[-1].split("; ") if c.startswith("write_json ")][0].split(" ", 1)[1]
        open(o, "w").close()
        return subprocess.CompletedProcess(cmd, 0, "", "")
    globals()["run"] = empty_run
    try:
        cmd20e = cmd20 + ["# 20a empty"]
        ente = os.path.join(SYNTH_CACHE, synth_key(cmd20e, ROOT, _YOSYS_VERSION[0],
                                                   shutil.which("yosys")) + ".json")
        r = yosys_json(cmd20e, os.path.join(BUILD, "fixture", "cache_empty.json"))
    finally:
        globals()["run"] = real_run
    expect(r.returncode != 0 and not os.path.exists(ente),
           "Yosys exiting 0 with an empty netlist passed, or was cached: rc %d, cached %s"
           % (r.returncode, os.path.exists(ente)))
    # 20b. The key is the tree's, not its checkout's: the same files in two
    # roots key the same (a cache made in CI or another worktree hits here),
    # and one changed byte misses.
    import tempfile
    t = tempfile.mkdtemp()
    keys = []
    try:
        for i, w in enumerate((3, 3, 4)):
            rt = os.path.join(t, "root%d" % i)
            os.makedirs(os.path.join(rt, "inc"))
            os.makedirs(os.path.join(rt, "tools", "shim"))
            open(os.path.join(rt, "inc", "w.svh"), "w").write("localparam int W = %d;\n" % w)
            open(os.path.join(rt, "top.sv"), "w").write('`include "w.svh"\n')
            open(os.path.join(rt, "tools", "shim", "yosys"), "w").write("shim\n")
            keys.append([synth_key([r + " top.sv"], rt, "Yosys 0",
                                   os.path.join(rt, "tools", "shim", "yosys"))
                         for r in READ_FORMS])
    finally:
        shutil.rmtree(t)
    for j, r in enumerate(READ_FORMS):
        expect(keys[0][j] == keys[1][j], "the synthesis cache keys one tree differently in "
               "two checkouts (%s)" % r)
        expect(keys[0][j] != keys[2][j], "the synthesis cache key missed a changed header "
               "its include directory holds (%s)" % r)
    # 20c. The read as the flows write it, ccv_slang's, its guard after the
    # file list in the same string: a changed last file misses.
    t = tempfile.mkdtemp()
    lk = []
    try:
        for w in (3, 4):
            rt = os.path.join(t, "w%d" % w)
            os.makedirs(rt)
            open(os.path.join(rt, "a.sv"), "w").write("module a; endmodule\n")
            open(os.path.join(rt, "top.sv"), "w").write(
                "module top; localparam int W = %d; endmodule\n" % w)
            lk.append(synth_key(read_cmds(["a.sv", "top.sv"], top="top"), rt, "Yosys 0"))
    finally:
        shutil.rmtree(t)
    expect(lk[0] != lk[1], "the synthesis cache key missed a change to the last file of "
           "a ccv_slang read (its guard follows the file list)")
    heavy_selftest(expect)
    bench_selftest(expect)
    charged_budget_selftest(expect)
    scenario_charge_selftest(expect)
    reset_global_selftest(expect)
    reset_or_selftest(expect)
    common_factor_selftest(expect)
    macro_selftest(expect)
    block_selection_selftest(expect)
    # 21. Last, as it changes them: every fixture unit compacted (SW-3).
    compact_selftest(expect, allu, mods)
    for x in bad:
        sys.stderr.write("check-cg selftest: %s\n" % x)
    if not bad:
        print("  form, names, enable depth, DCGE, small groups, replay, scenarios, waivers, "
              "ratchet, coverage, module and block budgets as a sum of parts, "
              "lead and credit waivers outside the module budget, "
              "enable sources and the reset, the reset's balance (RST-2), repeater "
              "instantiations, kept copies, the "
              "synthesis cache, heavy units one at a time, hard macros, one block's "
              "units alone, compacted netlists (%d controls)" % checks)
    return 1 if bad else 0


MACRO_FX = "test/macro/sram_fx.sv"
MACRO_NUMBERS = {}


def macro_unit(name, bench=False, **params):
    """test/macro/sram_fx.sv at `params`, its macros read -lib (macro_files),
    with its bench (test/macro/tb_sram_fx.sv) when `bench`."""
    bb = {os.path.basename(f)[:-3]: f for f in macro_files() + [ARRAY_CG_FILE]}
    spec = {"name": name, "module": "sram_fx", "files": [MACRO_FX], "params": params,
            "blackbox": bb, "clock": "clk", "reset": "rst"}
    if bench:
        spec["bench"] = {
            "build": "verilator --binary --timing --trace -Wno-fatal -Wno-lint -Wno-style "
                     "-Irtl/include -y rtl/common -y rtl/ctech/sim "
                     "-GACG=%d --top-module tb_sram_fx --Mdir {dir} -o tb "
                     "rtl/ccv_assert_pkg.sv %s %s test/macro/tb_sram_fx.sv"
                     % (params.get("ACG", 1), " ".join(sorted(bb.values())), MACRO_FX),
            "run": "{dir}/tb +scenario={scenario} +vcd={vcd} +n=1500",
            "scope": "tb_sram_fx.u_fx"}
    return Unit(spec, "selftest")


def macro_selftest(expect):
    """Hard macros (AR's register rev 344, DA tab rev 123). sram_fx, a 512-word x
    128-bit one-port SRAM (64 Kibit, every other cycle) and a 64 x 128 1R1W
    register file behind flopped enables,
    measured with its bench: its flops are its own registers alone, every
    macro enable is found, and the module passes (its seven control flops
    within its allowance). Controls: each macro enable from an input (ce,
    re, we) is CG-5's; the same arrays inferred as flops, at a small size,
    count every bit of storage, as the macro's do not; and a reset gating
    ce makes the macro's pin an RST-2 endpoint, as no pin is otherwise."""
    ok = macro_unit("fx_sram", bench=True)
    ok.measure()
    if ok.errors or ok.nl is None:
        expect(False, "sram_fx not measured: %s" % (ok.errors or ["no netlist"])[0][:500])
        return
    own = source_findings(ok) + unit_findings(ok) + scenario_findings(ok)
    mods = {"sram_fx": (MACRO_FX, lint.strip_comments(open(os.path.join(ROOT, MACRO_FX)).read()),
                        1)}
    own += form_check(mods, [ok]) + coverage_check(mods, [ok])
    ok_mods = mods
    fails, _ = policy(own, mods, [ok], [], {})
    expect(not fails, "the compliant macro fixture fails: %s" % fails)
    ens = sorted((c, p) for c, p, _ in ok.nl.macro_ens)
    expect(ens == [("g_macro.u_rf", "re"), ("g_macro.u_rf", "we"),
                   ("g_macro.u_sram", "ce"), ("g_macro.u_sram", "we")],
           "sram_fx's macro enables were not all found: %s" % ens)
    nflops = len(ok.nl.flops)
    expect(nflops < 100, "sram_fx counts %d flops: a macro's storage is counted" % nflops)
    pins = [e for es in ok.rst_own.values() for e in es if "g_macro" in e]
    expect(not any(f.rule == "RST-2" for f in own) and not pins,
           "a macro with no reset is an RST-2 endpoint: %s" % pins)
    gates = [g for g in ok.nl.groups.values() if g.gated]
    MACRO_NUMBERS.update(flops=nflops, gated=sum(len(g.q) for g in gates), gates=len(gates),
                         dcge={sc: min([dcge(ok, k, sc) for k, g in ok.nl.groups.items()
                                        if g.gated and dcge(ok, k, sc) is not None] or [None])
                               for sc in SCENARIOS if sc in ok.data})
    for bit, cell, pin in ((1, "g_macro.u_sram", "ce"), (2, "g_macro.u_rf", "re"),
                           (4, "g_macro.u_sram", "we")):
        x = macro_unit("fx_sram_en%d" % bit, EN_IN=bit)
        x.synth()
        f = [f for f in source_findings(x) if f.rule == "CG-5"]
        expect(len(f) == 1 and cell in f[0].regs and "'s %s comes from input in_v" % pin
               in f[0].msg, "a macro's %s from an input passed CG-5: %s"
               % (pin, [str(y) for y in f]))
        MACRO_NUMBERS.setdefault("cg5", []).append(str(f[0]) if f else "none")
    small = dict(W=64, D=16, W2=16, D2=8)
    counts = {}
    for macro in (1, 0):
        x = macro_unit("fx_sram_small%d" % macro, MACRO=macro, **small)
        x.synth()
        counts[macro] = len(x.nl.flops)
    expect(counts[0] - counts[1] >= 64 * 16 + 16 * 8,
           "the same arrays inferred as flops count %d flops, the macros %d: storage was not "
           "counted, so the macros' absence proves nothing" % (counts[0], counts[1]))
    MACRO_NUMBERS["small"] = counts
    x = macro_unit("fx_sram_rst", RST_CE=1)
    x.synth()
    source_findings(x)
    pins = [e for es in x.rst_own.values() for e in es if "g_macro" in e]
    expect(pins == ["pin ce of g_macro.u_sram"], "a reset gating a macro's ce was not seen "
           "at its pin: %s" % pins)
    array_selftest(expect, ok)
    # Last, as it changes it: the macros' unit reads the same compacted
    # (SW-3).
    compact_selftest(expect, [ok], ok_mods)


def array_unit(name, bad=False):
    """test/common/cg-units.json's array_scan unit, or (bad) its control,
    the shadow flops clocked in mission mode (test/macro/array_scan_bad.sv)."""
    spec = json.loads(json.dumps(next(x for x in json.load(open(os.path.join(
        ROOT, "test", "common", "cg-units.json")))["units"] if x["name"] == "array_scan")))
    spec["name"] = name
    if bad:
        spec["module"] = "array_scan_bad"
        spec["files"] = ["test/macro/array_scan_bad.sv"]
        spec["bench"]["build"] = spec["bench"]["build"].replace(
            "rtl/common/ccv_common_array_scan.sv", "test/macro/array_scan_bad.sv").replace(
            "--top-module", "+define+SCAN_BAD --top-module")
    return Unit(spec, "selftest")


def array_selftest(expect, ok):
    """Array clock gates and scan around the arrays (Daniel, 2026-11-28).
    sram_fx (ACG 1) clocks both macros from one array gate, open on the
    edges they need: MACRO-4 holds, the gate's DCGE is 100%, it closes on no
    needed edge. Controls: both macros on the raw clock (ACG 0) fail
    MACRO-4, unless the ratchet lists them, which it may only if its
    baseline does, and an entry that now passes is stale; the gate always
    open (ACG 2) fails CG-3 in idle; a gate at 49% fails, at 50% passes;
    the fanout floor and the load-ratio ceiling, each off, fail what they
    would once turned on. The scan flops' unit passes with its gate never
    enabled in any scenario, its scan_en exempt from CG-5 by name only;
    its control, the shadow flops clocked in mission mode, fails."""
    import types
    fan = array_fanout(ok.nl)
    expect(list(fan.values()) == [["g_macro.u_rf", "g_macro.u_sram"]] and
           not macro4_findings(ok),
           "sram_fx's array gate does not clock both macros: %s, %s" % (fan, macro4_findings(ok)))
    acg = {sc: ok.data[sc]["acg"] for sc in SCENARIOS if sc in ok.data}
    expect(all(a[2] == 0 for d in acg.values() for a in d.values()) and
           all(a[1] == a[0] for d in acg.values() for a in d.values()) and
           any(a[0] for d in acg.values() for a in d.values()) and
           not array_gate_findings(ok),
           "sram_fx's array gate is not open on exactly the edges its macros need: %s" % acg)
    MACRO_NUMBERS["acg"] = acg
    raw = macro_unit("fx_sram_raw", ACG=0)
    raw.synth()
    m4 = macro4_findings(raw)
    expect(sorted(m4) == ["g_macro.u_rf", "g_macro.u_sram"],
           "macros on the raw clock passed MACRO-4: %s" % m4)
    MACRO_NUMBERS["macro4"] = sorted(m4.values())
    bl = {("sram_fx", "g_macro.u_rf"), ("sram_fx", "g_macro.u_sram")}
    lst = {"sram_fx": ["g_macro.u_rf", "g_macro.u_sram"]}
    f1, _ = array_ratchet([raw], {}, baseline=bl)
    f2, _ = array_ratchet([raw], lst, baseline=set())
    f3, _ = array_ratchet([raw], lst, baseline=bl)
    f4, _ = array_ratchet([ok], lst, baseline=bl)
    expect(len(f1) == 2 and all(x.startswith("MACRO-4 sram_fx") for x in f1) and
           sum("was not on the list" in x for x in f2) == 2 and not f3 and
           sum("now meets MACRO-4" in x for x in f4) == 2,
           "the array ratchet: unlisted %s; outside its baseline %s; listed %s; stale %s"
           % (f1, f2, f3, f4))
    f, _ = array_ratchet([raw], {"sram_fx": ["g_macro.u_rf"]}, baseline=bl)
    expect(len(f) == 1 and "g_macro.u_sram" in f[0], "a ratchet entry excused another "
           "instance: %s" % f)
    opn = macro_unit("fx_sram_open", bench=True, ACG=2)
    opn.measure()
    fo = [x for x in array_gate_findings(opn) if x.rule == "CG-3"]
    expect(not opn.errors and any(x.scenario == "idle" and x.pct == 0 for x in fo),
           "an array gate open on every edge passed CG-3 in idle: %s %s"
           % ([str(x) for x in fo], opn.errors[:1]))
    MACRO_NUMBERS["open"] = [str(x) for x in fo]

    # The floor at its edge, the fanout floor and the load ceiling, on
    # numbers a bench would give (one gate, of 1 or 2 macros).
    def fake(pct, nmac):
        # pct in thousandths of a percent's tenth: 1000 enabled edges.
        g = types.SimpleNamespace(
            array_gates=[("u_acg", 1, 2)],
            macros=[("u_m%d" % i, "ccv_common_rf_1r1w", 2, {}) for i in range(nmac)])
        return types.SimpleNamespace(nl=g, module="fx", name="fx", data={
            "medium": {"acg": {"u_acg": [1000, int(round(pct * 10)), 0]}, "mac": {},
                       "cycles": 1000}})
    # The fanout floor (DA 2026-11-28, TI-615), on: floor(k) = 75 - 25 (k - 1)
    # / 7 up to 8 macro clk pins, 50 from there.
    cases = ((1, 74, 1), (1, 75, 0), (4, 64, 1), (4, 64.3, 0), (8, 50, 0), (12, 50, 0),
             (12, 49, 1), (2, 71.4, 1), (2, 71.5, 0))
    got = [(k, p, len(array_gate_findings(fake(p, k)))) for k, p, _ in cases]
    expect(got == list(cases) and abs(array_floor(2) - 75 + 25 / 7.0) < 1e-9 and
           array_floor(100) == DCGE_ARRAY_MIN,
           "the fanout floor (k: pct -> findings) %s, want %s" % (got, list(cases)))
    global ENFORCE_ARRAY_FANOUT_FLOOR, ENFORCE_ARRAY_LOAD_RATIO
    ENFORCE_ARRAY_FANOUT_FLOOR = False
    try:
        off = [len(array_gate_findings(fake(p, k))) for k, p in ((1, 60), (1, 49), (12, 50))]
    finally:
        ENFORCE_ARRAY_FANOUT_FLOOR = True
    expect(off == [0, 1, 0], "the flat 50%% floor with the fanout floor off: %s" % off)
    items = {"fx": [((4, [("u_acg", 1, 1.0)], [("u_m1", 0.5), ("u_m2", 0.5), ("u_m3", 0.5)]),
                     1)]}
    m, lines, offf = array_metrics(items)
    ENFORCE_ARRAY_LOAD_RATIO = True
    try:
        _, _, onf = array_metrics(items)
        _, _, onok = array_metrics({"fx": [((4, [("u_acg", 4, 1.0)], []), 1)]})
    finally:
        ENFORCE_ARRAY_LOAD_RATIO = False
    expect(abs(m["fx"]["ratio"] - 1.0) < 1e-9 and abs(m["fx"]["A"] - (0.1 + 1.5) / 4) < 1e-9
           and not offf and len(onf) == 1 and not onok,
           "the load ratio and A: %s; off %s, on %s, a gate of 4 %s" % (m, offf, onf, onok))
    MACRO_NUMBERS["metric"] = lines

    # The scan flops (Daniel, 2026-11-28).
    sc_ok, sc_bad = array_unit("fx_array_scan"), array_unit("fx_array_scan_bad", bad=True)
    for x in (sc_ok, sc_bad):
        x.measure()
    if sc_ok.errors or sc_bad.errors:
        expect(False, "the scan units were not measured: %s" % (sc_ok.errors + sc_bad.errors)[0][:400])
        return
    src = "rtl/common/ccv_common_array_scan.sv"
    mods = {"ccv_common_array_scan": (src, lint.strip_comments(open(os.path.join(ROOT, src)).read()), 1)}
    own = source_findings(sc_ok) + unit_findings(sc_ok) + scenario_findings(sc_ok)
    own += form_check(mods, [sc_ok]) + coverage_check(mods, [sc_ok])
    fails, _ = policy(own, mods, [sc_ok], [], {})
    gates = [(k, g) for k, g in sc_ok.nl.groups.items() if g.gated]
    never = all(sc_ok.data[sc]["en"][k] == 0 for k, _ in gates for sc in SCENARIOS)
    expect(not fails and len(gates) == 1 and len(gates[0][1].q) == 28 and never and
           gates[0][1].en_name == "scan_en",
           "the scan flops are not one gate on scan_en, closed in mission mode: %s, %s"
           % (fails, [(g.name, g.en_name, [sc_ok.data[sc]["en"][k] for sc in SCENARIOS])
                      for k, g in gates]))
    global DFT_PINS
    keep, DFT_PINS = DFT_PINS, frozenset()
    try:
        c5 = [x for x in source_findings(sc_ok) if x.rule == "CG-5"]
    finally:
        DFT_PINS = keep
    expect(len(c5) == 1 and c5[0].inputs == {"scan_en"},
           "scan_en is not what the DFT exemption excuses: %s" % [str(x) for x in c5])
    bsrc = "test/macro/array_scan_bad.sv"
    bmods = {"array_scan_bad": (bsrc, lint.strip_comments(open(os.path.join(ROOT, bsrc)).read()), 1)}
    bown = source_findings(sc_bad) + unit_findings(sc_bad) + scenario_findings(sc_bad)
    bown += form_check(bmods, [sc_bad]) + coverage_check(bmods, [sc_bad])
    bfails, _ = policy(bown, bmods, [sc_bad], [], {})
    expect(any("shadow_q" in x for x in bfails),
           "shadow flops clocked in mission mode passed: %s" % bfails)
    MACRO_NUMBERS["scan_bad"] = [x for x in bfails if "shadow_q" in x][:2]
    # Last, as it changes them: an array gate's unit reads the same
    # compacted (SW-3).
    compact_selftest(expect, [sc_ok], mods)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--selftest", action="store_true")
    ap.add_argument("--selftest-macro", action="store_true",
                    help="the hard macros' controls alone, with their numbers")
    ap.add_argument("--unit")
    ap.add_argument("--blocks", help="these blocks alone (default: $%s, else every block)"
                    % BLOCKS_ENV)
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    if a.selftest_macro:
        bad = []
        macro_selftest(lambda c, what: c or bad.append(what))
        for x in bad:
            sys.stderr.write("check-cg selftest: %s\n" % x)
        n = MACRO_NUMBERS
        if "flops" in n:
            print("  sram_fx: %d flops, %d in %d clock gates, lowest DCGE %s; as flops (small) "
                  "%d against %d with the macros" % (
                      n["flops"], n["gated"], n["gates"], n["dcge"],
                      n.get("small", {}).get(0, -1), n.get("small", {}).get(1, -1)))
            for x in n.get("cg5", []):
                print("  control: " + x)
            print("  array gate: %s" % n.get("acg"))
            for x in n.get("macro4", []) + n.get("open", [])[:1] + n.get("scan_bad", []):
                print("  control: " + x)
            for x in n.get("metric", []):
                print("  " + x)
        return 1 if bad else 0
    if a.blocks:
        os.environ[BLOCKS_ENV] = a.blocks
    return main_check(a.unit, verbose=bool(a.unit), blocks=env_blocks(BLOCKS_ENV))


if __name__ == "__main__":
    sys.exit(main())
