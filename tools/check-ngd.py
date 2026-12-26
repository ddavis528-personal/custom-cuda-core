#!/usr/bin/env python3
"""check-ngd: logic depth against the stage and its port budgets.

Daniel, 2026-10-17 (docs/rtl-coding-style.md, "Logic depth"):

  STAGE  CCV_NGD_BUDGET = 25 NGD of combinational logic between two flops.
         The flop itself is outside it: every depth here is measured with
         the flops cut out.
  PORTS  A module is measured alone, so a path that leaves it is cut at the
         port. Each side of a port has a budget, by default CCV_NGD_PORT =
         12 NGD: an output is required within 12 of its module's flops, and
         an input arrives at 25 - 12 = 13 and must reach its module's flops
         within the rest. Two defaults meet within the stage, so nobody need
         plan a port that fits them. A port over 12 needs explicit budgets
         from the architect, kept beside the module's RTL in
         <module>.ngd.json, one consistent format for every module.
  THRU   No module has a path from an input port to an output port, not
         even a wire (Daniel, 2026-10-18): a wire is connected directly
         instead, and logic is grouped with one sequential side. So every
         flop-to-flop path between modules crosses exactly one port, two
         segments, and budgets are pairwise. In a parent, a path that
         touches none of its own flops carries no logic either: wired child
         to child is the parent's connection. An inner helper (a
         combinational module timed only inside its parent, declared in its
         budget file) is exempt, and its logic counts as its parent's; while
         no module instantiates it, it is held alone to CCV_NGD_INNER =
         floor(2 * 25 / 3) = 16 NGD input to output, not the whole stage, as
         its parent's logic will share the stage with it (Daniel,
         2026-10-19); a
         checker-only observation port is exempt; a channel the
         generated hardening wrappers carry across themselves, the one
         feedthrough allowed (rtl/top/, never a unit here); and, named
         (Daniel, AR 415 (5) option A), a flopped sending end's credit and
         stall reaching the same channel's valid and lead through
         ccv_common_cr_go and the block's want (AR 434 (2)), and its
         receiving twin (AR 434 (1)): the same channel's boundary valid
         reaching a credit wired from ccv_common_cr_dst through the block's
         release decision; found structurally (cr_go_paths) and timed as
         the pair of port budgets, credit, stall and valid arriving at 0.
  SHARED A register that drives an output is held, on every path it starts,
         to the flops inside as to any output, within that output's
         required time (Daniel, 2026-10-19): a flop on a critical path out
         and on one in is pulled two ways at placement. The remedy is a copy,
         one for the output and one for the rest, each declared (* keep *)
         so synthesis keeps both, here as in a real flow.
  BLOCK  Once a block top is RTL, the assembled block is checked as a sum
         of parts from module-level runs (Daniel, 2026-11-06): a final
         synthesis of a whole block is infeasible within the gate's runtime
         and memory, so nothing above a module is synthesised, and no child
         with its parent. Its hierarchy is read structurally (Yosys's front
         end, hierarchy and proc; leaves' files read -lib), and (block_check):
         every instance is measured by a unit at the instance's parameters
         (coverage), so each module's own paths are held to the stage and
         its ports to its budgets; each level of the hierarchy is timed
         alone, its children black boxes at their budgets, so every
         connection, and any glue between children, must converge (a
         driver's required time no later than its receiver's arrival, glue
         included), which with THRU bounds every flop-to-flop path across
         modules; and its boundary is registered on both sides with nothing
         between: every output straight from a flop, every input straight
         into one, by its parts -- at each level a boundary port meets the
         level's own flop with no logic between or reaches a child's pin by
         a wire only, and that pin is held the same way, down to a leaf,
         whose unit's measurement at the instance's parameters must show it
         straight from or into a flop (the measurement, not the leaf's
         budget, which is a bound the architect may set above 0); a
         one-cell capture, the flop's own flopped reset or own-flop enable
         and nothing more, is straight in (AR's rev 326). A
         crossing carries no logic (AR's rev 285 (5)): the boundary flops are
         the interface module's, built in the block's hardening wrapper
         (rtl/phys/ccv_common_rpt.sv BOUNDARY; Daniel, 2026-11-05), so the
         block's paths run from them within the stage; a no-flop end
         (params/links.json no_flop) is the block's own register at 0 NGD,
         which this holds at the wrapper. At a flopped end, a block port
         taken whole straight from or into the block's own flops is a
         hidden stage, a second register beside the wrapper's (AR's rev
         310). The 12-a-side port budget stays only between modules inside
         a block.
         What the parts cannot see, which the flattened pass did: synthesis
         across a boundary (a constant, an unused output, a register
         duplicated or merged, two halves of a function mapping shallower
         together), which leaves the parts conservative; and one net's
         loads as a whole. Each level times its wires with the fanout term
         for the pins on the parent's net, a child's unit for its loads
         inside the child, so a net split across the two is two trees where
         the whole would be one: short of it by one INV stage at most.

Each module is measured at the parameters of its units (test/**/cg-units.json,
and test/**/ngd-units.json for modules with no flops): Yosys synthesises it
flattened, every clock-gated flop becomes a plain flop on its next value (its
enable is timed apart, to its ICG, by check-cg's CG-2), and ABC maps it onto
tools/ngd.genlib, as test/ooe/depth.sh does. A timing pass over the mapped
netlist then splits the depth by where a path starts and ends: input or flop,
output or flop, each gate at the delay of the pin the path enters by (the XOR
family's pins differ). Its longest path must equal ABC's own, or the run stops.

The rules, as findings:
  NGD-1  flop to flop over the stage
  NGD-2  an output reached later than its required time (from flops, or from
         an input at its arrival)
  NGD-3  an input that, from its arrival, reaches a flop over the stage
  NGD-4  a budget file that is malformed, or names a port its module lacks
  NGD-5  a path straight through a module, wire or logic, or, in a parent,
         logic on a path that touches none of its own flops
  NGD-6  an inner helper that no module instantiates yet, input to output
         over CCV_NGD_INNER
  NGD-7  a register that drives an output, on any path it starts, to a flop
         or to any output, over that output's required time (the strictest
         of those it drives)
  NGD-8  a hard macro's pin (AR's register rev 344): its every input pin is
         an endpoint and its read data a start point, never a path through,
         and each dearer than a flop's (Daniel, 2026-11-17). An address pin
         (ce, we and re with it: they qualify the word lines) sets up a
         one-hot decode of its D words plus CCV_NGD_<SRAM|RF>_ADDR_MARGIN
         before the edge; write data and mask, CCV_NGD_<SRAM|RF>_DATA_SETUP;
         read data launches at a static D:1 read mux W bits wide over
         CCV_NGD_MACRO_READ_DYN_PCT / 100 (a dynamic mux), plus
         CCV_NGD_<SRAM|RF>_READ_GUARD, plus the wrapper's scan injection
         mux (a 2:1 mux's data input to its output; Daniel, 2026-11-28),
         which every read path passes. The decode and the muxes are measured,
         synthesised and timed as a unit is, the fanout term included
         (macro_ref()). So a path from a flop, an input at its arrival or
         a macro's output at its launch to a macro's input pin is held to
         the stage less that pin's setup, and one from a macro's output, at
         its launch, to a flop to the stage, to an output to its required
         time. The macro is a unit's "blackbox" (lint.MACROS), never
         measured inside. The read address is sampled a cycle before its
         data leaves (the 1RW SRAM's, two cycles: DA tab rev 123, MA-16),
         so it is an endpoint as the write address is; the parent's flop
         that takes rdata is the one its read-valid reaches (a lockstep's
         matter, not a depth's; check-skel.sh). A macro's BIST and repair
         pins (DA rulings TI-474 to TI-476; class "bist") and its scan_en
         (class "dft") are tied off in mission mode and timed by no one
         here: BIST and scan insertion time them.
  MACRO-3 a BIST broadcast group (DA rulings TI-474 to TI-476): the macro
         instances of a block with the same BIST_GROUP above 0 share one
         BIST broadcast connection, and hold at most
         CCV_MACRO_BIST_GROUP_MAX_BYTES (32 KiB) of data together, counted
         as MACRO-1 counts (DATA_W x D / 8, before ECC and the spares);
         BIST_GROUP 0, the default, is a group of its own. Checked per
         unit and per block (its every instance path).

Modules that broke a default when the rule was made sit on
rtl/ngd-ratchet.json, awaiting budgets or a redesign; the list only
shrinks.

  tools/check-ngd.py              every unit, the ratchet and the blocks
  tools/check-ngd.py --unit NAME  one unit, with its ports, and the block read
                                  (check-cg.py block_reads; EI, re TI-913)
  tools/check-ngd.py --selftest   the negative controls
"""
import argparse
import collections
import copy
import fnmatch
import glob
import importlib.util
import itertools
import json
import math
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BUILD = os.path.join(ROOT, "build", "ngd")
FIX = "test/ngd/fixtures"

_spec = importlib.util.spec_from_file_location("check_cg",
                                              os.path.join(ROOT, "tools", "check-cg.py"))
cg = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cg)          # puts the strict Yosys on PATH (OI-44)

STAGE = float(cg.param("CCV_NGD_BUDGET"))
PORT = float(cg.param("CCV_NGD_PORT"))
INNER = float(cg.param("CCV_NGD_INNER"))
GENLIB = cg.GENLIB
BUDGET_GLOB = os.path.join(ROOT, "rtl", "**", "*.ngd.json")
RATCHET = os.path.join(ROOT, "rtl", "ngd-ratchet.json")
# The findings that stood when each rule was made: NGD-1 to NGD-4 on
# 2026-10-17, NGD-5 on 2026-10-18 (its through paths had been NGD-2's),
# ooe_rat's then on OI's branch (b9c3a44); NGD-6 on 2026-10-19, ooe_select's
# on OI's branch (d8ffd4c: declared inner, no parent yet); NGD-7 on
# 2026-10-19, at 7ae697c; trimmed to the ratchet as modules pass (last at
# OI's 68d2738, 2026-10-20). Never add to this:
# a module written since meets the rules, or has the architect's budgets, or
# is redesigned.
RATCHET_BASELINE = {(m, k) for m, ks in {
    "ooe_decq": [
        "NGD-2 head_pay_cq02h", "NGD-2 used_cq02h", "NGD-7 st_cq02h",
    ],
    "ooe_rat": [
        "NGD-7 rat_cq02h",
    ],
    "ooe_rs": [
        "NGD-3 free_cq01h",
    ],
}.items() for k in ks}
# The fanout term's ratchet (RA-33; DA, 2026-11-04, OI rev 265): enforcing
# the term put paths that met the stage before over it. Each stood, keyed as
# its finding is and capped at its value, in this baseline, seeded once from
# the pushed tip; rtl/ngd-ratchet.json's "fanout" holds each module's caps,
# which may only fall: an entry not in the baseline, one capped above it, a
# finding over its cap, and an entry that now meets the rule all fail. Never
# add to the baseline: a path written since meets the rule with the term.
FANOUT_BASELINE = os.path.join(ROOT, "rtl", "ngd-fanout-baseline.json")
# Macro read paths the scan wrappers put over the stage (Daniel, DA
# 2026-11-29, TI-628): the scan ruling's injection mux on every macro's rdata
# (+2.2 NGD, TI-614) pushed dcu_btag's tag compare from 24.2 to 26.4, and
# Daniel took it now, to flush such design issues while the
# microarchitecture is still flexible. Each stands here, keyed as its NGD-8
# finding is and capped at its value; rtl/ngd-ratchet.json's "macro" holds
# the caps, which may only fall, and an entry that meets the rule must go.
# DI owns the retime. Never add to this without a DA ruling.
MACRO_BASELINE = {
    "dcu_btag": {
        "NGD-8 g_rf[0].u_rf.rdata": 26.4,
        "NGD-8 g_rf[1].u_rf.rdata": 26.4,
    },
}

# pf55's resize (DA rev 139's light point: ROB 36, RS/sched 62 rows, 32
# memops) put OOE paths over the stage, and Daniel took them as interim caps
# (DA, OI chat 2026-12-02, recorded as OI-318): each stands here, keyed as its
# finding is and capped at its pf55 depth (the depth printed plus 0.05, its
# rounding), until the ratchet work after the ccv_ooe top (#51-54) brings it
# to 25. rtl/ngd-ratchet.json's "interim" holds the caps, which may only
# fall, and an entry that meets the rule must go. One takes precedence over
# a fanout cap on the same key. Never add to this without a DA ruling.
# OA-660 (Daniel, 2026-12-13, approving OA-656 and OA-659): ooe_go's
# in-place coding and ooe_sched's SC 2 raise block, busy and wake and add
# ooe_go's unmet_p, as interim caps at the depths OA-660 names, each only
# falling from here; ooe_go's take and unmet_g are in FLOW_BASELINE.
# DA via OA 774 (Daniel, 2026-12-22: "Yes I approve the increased interim
# cap"): ooe_sched's block_cq03h rises from 27.4 to 27.95, the same 14 cells
# and 22.5 NGD of cells as its 27.2 build, the rest the input's fanout (14
# to 18 loads, ABC's NAND2 copies; OI-487, OA 771 (1)), revisited with the
# other ratchet items.
# DA via OI-509 (Daniel, 2026-12-26, asked by IN: "Approve all five"): for
# the netlist ooe_sched's memop-only mgl_cq03h output produces (OA 780 (m)),
# sslot_cq03h 28.25 -> 28.85, busy_cq03h 25.85 -> 26.85 (measured 26.8) and
# older_m_cq03h 25.45 -> 25.55 (measured 25.5) here, and in FLOW_BASELINE
# cidx_cq03h 27.75 -> 28.1 and siss_cq03h 27.85 -> 29.1; each only falls
# from here, with the other ratchet items.
# DA rev 158 (Daniel allows a ratchet NGD entry for dec_slot's sl_sm/sl_flag
# path), AR 589 (capped at 25.1), FA rev 181 (DEC rev 96, outcome 1: written
# once check-ngd reports it over on the landed source), EI-50 (it does: sl_sm
# at 25.0 printed, over the 25 stage, on EI's landing ae6d80bfb): dec_slot's
# sl_sm_cd02h at 25.15, AR's 25.1 plus the 0.05 rounding, never higher; never
# xhl_cd01h or the X1 decode. sl_smn (24.5) and sl_flag meet the rule today,
# so they have no key: one that later goes over needs its own ruling.
INTERIM_BASELINE = {
    "dec_slot": {"NGD-3 sl_sm_cd02h": 25.15},
    "ooe_go": {"NGD-3 unmet_p_cq01h": 25.9},
    "ooe_mempl": {"NGD-3 gnt_cq01h": 25.65, "NGD-3 hq_cq02h": 25.65},
    "ooe_rendep": {"NGD-3 gsn_cq01h": 28.65},
    "ooe_rob_w": {"NGD-1": 31.75, "NGD-3 cm_tag_cq02h": 27.85, "NGD-3 fl_m_cq02h": 29.35,
                  "NGD-7 rsv_cq02h": 20.55},
    "ooe_rs": {"NGD-1": 27.55, "NGD-3 grp_dep_cq01h": 25.55, "NGD-7 dep2_cq02h": 13.15},
    "ooe_sched": {"NGD-3 block_cq03h": 27.95, "NGD-3 busy_cq03h": 26.85,
                  "NGD-3 cidx_cq03h": 26.75, "NGD-3 older_m_cq03h": 25.55,
                  "NGD-3 sdep_cq03h": 25.85, "NGD-3 siss_cq03h": 27.05,
                  "NGD-3 sslot_cq03h": 28.85, "NGD-3 wake_cq02h": 26.55},
}


def capped_ratchet(name, caps, base, found, value, where):
    """The bookkeeping of a capped ratchet (the fanout term's, the macro
    paths'): `caps` {module: {key: cap}} as rtl/ngd-ratchet.json holds them,
    `base` their baseline, `found` {module: set(keys)} as measured, `value`
    {(module, key): depth}. Returns the failures: an entry not in the
    baseline, one capped above it, a finding over its cap, an entry that now
    meets the rule."""
    fails = []
    for mod, ks in sorted(caps.items()):
        for k, cap in sorted(ks.items()):
            b = base.get(mod, {}).get(k)
            if b is None:
                fails.append("%s ratchet: %s %s is not in its baseline; the list only shrinks"
                             % (name, mod, k))
            elif cap > b + EPS:
                fails.append("%s ratchet: %s %s capped at %g, above its baseline %g; a cap only "
                             "falls" % (name, mod, k, cap, b))
            elif mod in found and k not in found[mod]:
                fails.append("%s ratchet: %s %s now meets the rule: remove it from %s"
                             % (name, mod, k, where))
            elif (mod, k) in value and (value[(mod, k)] is None
                                        or value[(mod, k)] > cap + EPS):
                fails.append("%s ratchet: %s %s at %s NGD, over its cap %g: a capped path may "
                             "only get shorter" % (name, mod, k, value[(mod, k)], cap))
    return fails
EPS = 0.005
# Wake taps (AR's register rev 336, on RI-25 (4), option (b)): a block input
# that is not a credited channel's _wake but that the block ORs into its
# clock gate's wake vector, as RCU's kill_valid (the kill fabric's level) is
# into ccv_common_clk's `wake`. That tap is a wake source by the spec, so it
# is held as a *_wake input is, at most PORT (12) NGD from the block input to
# the wake flop: every level's wiring, glue and fanout term on the way plus
# the clock gate's own depth into its flop (its unit's). Only the path into
# that child port is excused from "straight into a flop": the input's every
# other load still goes straight into one.
#
# Keyed per block since AR 594 (4) (re:SI-33, TI-958 (2b)): "*" for every
# block, a block's own entries over it, input by input. Each input lists
# its tap's endpoints, each held to PORT on its own:
#   ("port", child module, child port)  the path into that child's port,
#       the child's own depth into its flop by its unit (as before);
#   ("flop", module, register glob)     the path into that level's own
#       flops whose register name matches, at a level timed alone.
# SYU (AR 594 (4)): cru_twake_valid and dcu_mwake_valid are wake taps as
# kill_valid is, and the three go into ccv_common_clk's wake and into SYU's
# outbound wake keep flops (wake_*_cb04h, which send its wakes CCV_WAKE_LAT
# ahead of a release). A wake is a clock-enable source, not data: a late
# one costs a cycle of wake, never a wrong value.
_CLK_WAKE = ("port", "ccv_common_clk", "wake")
WAKE_TAPS = {
    "*": {"kill_valid": (_CLK_WAKE,)},
    "syu": {i: (_CLK_WAKE, ("flop", "ccv_syu", "wake_*_cb04h"))
            for i in ("kill_valid", "cru_twake_valid", "dcu_mwake_valid")},
}


# Budgeted broadcast inputs (AR 594 (3)): a block input that is no channel's
# end, a broadcast such as RAU's kill_warp_mask to SYU, held not straight
# into a flop but to STAGE less the arrival the block's own
# <block>.ngd.json declares for it, every load through the block, fanout
# term included. Listed here per block, each citing the ruling that grants
# it: an arrival in the block's file alone excuses nothing, and a listed
# input with none declared is refused. {block: {input: ruling}}.
BUDGETED_INPUTS = {
    # RAU's kill broadcast: SA grants the in-side cone (up to 15.0) under
    # Daniel's rule that a block's architect grants budgets inside its block
    # (SA-34); AR confirms the 9 left outside on its three conditions: RAU's
    # own keep copy flop for SYU, SYU within 9 NGD of it with no repeater
    # (Q-42), option (b) the fallback (AR 596 (2)). AR 596 (2a) stands on
    # WA-42 (TI's dedicated SYU net and WI's keep copy); if TI declines
    # WA-42, this entry leaves in the push that takes AR 596 (2c), the
    # flopped input with KILL_ACK_BOUND 8 to 9 (AR 599).
    "syu": {"kill_warp_mask": "SA-34, AR 596, WA-42 (AR 599)"},
}


def wake_taps(name, table=None):
    """Block `name`'s wake taps: {input: endpoints}, table["*"] under the
    block's own entries."""
    table = WAKE_TAPS if table is None else table
    return {**table.get("*", {}), **table.get(name, {})}
NEG = float("-inf")
# Per-field lead budgets at a zero-cycle end (DA tab rev 116, re:RI-26 and
# re:AR-334, 2026-11-09): a lead field of a second-kind end's payload may
# take its own budget, split across the crossing, keyed
# "<channel>[_c<n>][_s<n>]_payload.<lead field>", channel without ccv_ (no
# _s<n>: every slot). On the receiving block's own module it is an arrival,
# held by block_check (e) on the field's bits; on the sending block's, a
# required time. A module port inside a block that carries one names it in
# "carries" beside its own arrival or required. lead_cross() holds both
# sides: required(sender) + (STAGE - arrival(receiver)) <= STAGE.
LEAD_KEY = re.compile(r"^(?P<port>(?P<ch>.+?)(?:_c\d+)?(?:_s(?P<slot>\d+))?_payload)"
                      r"\.(?P<field>\w+)$")


def lead_layout(root=ROOT):
    """{channel without ccv_: {lead field: (lsb, width)}} from the schema,
    the payload packed first field at the MSB end (tools/gen-skel.py)."""
    sys.path.insert(0, os.path.join(root, "tools"))
    from ccv_schema import field_width
    d = json.load(open(os.path.join(root, "schema", "interfaces.json")))
    pv = {x["name"]: x["value"] for x in
          json.load(open(os.path.join(root, "params", "ccv_params.json")))["params"]}
    out = {}
    for c in d["channels"]:
        lead = set(c.get("lead_fields", []))
        if not lead:
            continue
        ws = [int(eval(str(field_width(d, c, f)), {"__builtins__": {}}, dict(pv)))
              for f in c["payload_fields"]]
        lsb, fl = sum(ws), {}
        for f, w in zip(c["payload_fields"], ws):
            lsb -= w
            if f in lead:
                fl[f] = (lsb, w)
        out[c["name"][4:] if c["name"].startswith("ccv_") else c["name"]] = fl
    return out


def lead_key(key, leads):
    """(channel, slot or None, field, the payload port) for a per-field key
    naming a lead field of a channel in `leads`; else a reason it does not."""
    m = LEAD_KEY.match(key) if isinstance(key, str) else None
    if not m:
        return "a per-field budget is '<channel>[_c<n>][_s<n>]_payload.<lead field>'"
    port, f = m.group("port"), m.group("field")
    for ch in sorted(leads, key=len, reverse=True):
        mm = re.match(r"^%s(?:_c\d+)?(?:_s(\d+))?_payload$" % re.escape(ch), port)
        if mm:
            if f not in leads[ch]:
                return "%s is not a lead field of %s (schema lead_fields)" % (f, ch)
            return ch, (int(mm.group(1)) if mm.group(1) else None), f, port
    return "%s names no channel with lead fields" % port


def run(cmd):
    return cg.run(cmd)


# ABC's mapping, cached beside the Yosys netlists (OI-95): keyed by the
# netlist it reads, the genlib, the whole ABC script and yosys-abc's
# version, so a hit is the mapped netlist and the report the run would
# write. verify.sh clears build/synth-cache for a clean gate, as it does the
# netlists; a scoped or --cached run keeps both.
_ABC_VERSION = []


def abc_cached(script, blif, out, genlib=None, cache=None):
    """yosys-abc `script` (reading `blif`, writing `out`), from the cache if
    the same netlist, genlib and script have run before. Returns the
    CompletedProcess, its stdout ABC's report either way."""
    import hashlib, fcntl, shutil, subprocess
    if not _ABC_VERSION:
        # Its `version` prints no version: the binary itself is the key.
        with open(shutil.which("yosys-abc"), "rb") as fh:
            _ABC_VERSION.append(hashlib.sha256(fh.read()).hexdigest())
    h = hashlib.sha256()
    h.update(" ".join(script.replace(blif, "<in>").replace(out, "<out>").split()).encode())
    h.update(b"\0" + _ABC_VERSION[0].encode())
    for f in (blif, genlib or GENLIB):
        with open(f, "rb") as fh:
            h.update(b"\0" + hashlib.sha256(fh.read()).digest())
    cache = cache or cg.SYNTH_CACHE
    os.makedirs(cache, exist_ok=True)
    hit = os.path.join(cache, "abc-" + h.hexdigest())
    with open(hit + ".lock", "w") as lk:
        fcntl.flock(lk, fcntl.LOCK_EX)
        if not os.path.exists(hit + ".blif"):
            r = run(["yosys-abc", "-c", script])
            if r.returncode or not os.path.exists(out):
                return r
            shutil.copyfile(out, hit + ".tmp")
            with open(hit + ".log.tmp", "w") as fh:
                fh.write(r.stdout)
            os.replace(hit + ".log.tmp", hit + ".log")
            os.replace(hit + ".tmp", hit + ".blif")
            return r
    shutil.copyfile(hit + ".blif", out)
    for x in (".blif", ".log"):    # a use (cache-fetch.py --prune)
        try:
            os.utime(hit + x)
        except OSError:
            pass
    return subprocess.CompletedProcess([], 0, open(hit + ".log").read(), "")



def abc_failure(work, r):
    """The message for an ABC run that gave no timing (TI-882). A kill by
    SIGKILL (-9, or 137 through a shell) is the memory killer or a limit,
    almost always memory on a big unit: it says so, and that the unit has no
    depth result, rather than read as a depth failure."""
    tail = (r.stdout + r.stderr)[-2000:]
    if r.returncode in (-9, 137):
        return ("check-ngd: %s: ABC was killed (SIGKILL: out of memory, most likely), "
                "so this unit has no logic-depth result; it is not a depth failure. "
                "Rerun it with nothing else resident, or report its peak to IN:\n%s"
                % (work, tail))
    return "check-ngd: %s: ABC failed:\n%s" % (work, tail)

# == The mapped netlist ========================================================

def genlib(path=GENLIB):
    """{gate: {pin: delay}}, as ABC's mapper costs each pin: the slower of its
    rise and fall. A gate whose pins share one line (PIN *) has the key "*".
    A gate's PIN lines may follow it on lines of their own."""
    out, gate = {}, None
    for line in open(path):
        m = re.match(r"GATE\s+(\S+)\s+\S+\s+[^;]*;(.*)", line)
        if m:
            gate, rest = m.group(1), m.group(2)
            out[gate] = {}
        elif gate and line.strip().startswith("PIN"):
            rest = line
        else:
            continue
        for pin, a, b in re.findall(r"PIN\s+(\S+)\s+\S+\s+\S+\s+\S+\s+([\d.]+)\s+\S+\s+([\d.]+)",
                                    rest):
            out[gate][pin] = max(float(a), float(b))
    return out


def delay(lib, gate, pin):
    """A gate's delay from one of its input pins."""
    d = lib[gate]
    return d[pin] if pin in d else d["*"]


LIB = dict(genlib(), WIRE={"*": 0.0}, ZERO={"*": 0.0})

# Every flop kind synthesis can leave, to the plain flop that stands for it:
# an enable is dropped (the flop is clocked through an ICG and takes its next
# value directly), a synchronous reset stays, for dfflegalize to put on D.
UNGATE = [(re.compile(r"^\$_DFFE_([NP])[NP]_$"), r"$_DFF_\1_"),
          (re.compile(r"^\$_SDFFC?E_([NP][NP][01])[NP]_$"), r"$_SDFF_\1_"),
          (re.compile(r"^\$_(S?DFF)_([NP]|[NP][NP][01])_$"), None)]


# A gate's output as a function of its inputs, for the reset's cofactor
# under its flop's enable (under_enable).
GATE_FN = {
    "$_BUF_": lambda a: a, "$_NOT_": lambda a: 1 - a,
    "$_AND_": lambda a, b: a & b, "$_OR_": lambda a, b: a | b,
    "$_NAND_": lambda a, b: 1 - (a & b), "$_NOR_": lambda a, b: 1 - (a | b),
    "$_XOR_": lambda a, b: a ^ b, "$_XNOR_": lambda a, b: 1 - (a ^ b),
    "$_ANDNOT_": lambda a, b: a & (1 - b), "$_ORNOT_": lambda a, b: a | (1 - b),
    "$_MUX_": lambda a, b, s: b if s else a,
}
# Each gate's input pins in GATE_FN's argument order (two, A and B, if not
# named): memory_map's write muxes are $_MUX_s on an enable's terms.
GATE_PINS = {"$_BUF_": ["A"], "$_NOT_": ["A"], "$_MUX_": ["A", "B", "S"]}
COFACTOR_DEPTH = 8


def under_enable(m, drv, cell, fresh, pin, cache):
    """An enabled flop's `pin` as the flop sees it while enabled, the only
    time it takes D (and, in a $_SDFFCE_, the only time its reset acts).
    Yosys 0.71 maps a reset, then enabled, register array (read_slang reads
    it as a memory, Daniel 2026-12-07) to flops whose R, or whose D (a
    (* keep *) array, its reset and data write ports mapped apart), repeats
    the enable's own terms: R = X & rst_q, or D = X & !rst_q & d, with E = X
    & (...). Once the enable is dropped for its clock gate, those terms
    would be timed into the flop's D as if they were data. So the pin's
    cone, to COFACTOR_DEPTH, takes the value of every literal E implies,
    constants folded and a gate rebuilt only where an input changed
    (`fresh` gives new bit numbers; `cache` holds each enable's work, shared
    by its flops). Returns the pin's new bit, or a constant "0"/"1"."""
    def gate(b):
        c = drv.get(b)
        if c is None or c["type"] not in GATE_FN:
            return None
        return c["type"], [c["connections"][q][0] for q in GATE_PINS.get(c["type"], ["A", "B"])]

    def implied(b, v, depth, memo):
        """{bit: value} that bit b holding v implies, to `depth` gates."""
        key = (b, v)
        if key in memo:
            return memo[key]
        out = {b: v}
        g = gate(b) if depth and not isinstance(b, str) else None
        if g:
            t, ins = g
            # The input values that give v: forced ones are common to all.
            per = []
            for xs in itertools.product((0, 1), repeat=len(ins)):
                if GATE_FN[t](*xs) != v:
                    continue
                a = {}
                for x, w0 in zip(ins, xs):
                    for k, w in implied(x, w0, depth - 1, memo).items():
                        if a.get(k, w) != w:
                            a = None
                            break
                        a[k] = w
                    if a is None:
                        break
                if a is not None:
                    per.append(a)
            if per:
                common = dict(per[0])
                for a in per[1:]:
                    common = {k: w for k, w in common.items() if a.get(k) == w}
                out.update(common)
        memo[key] = out
        return out

    e = cell["connections"]["E"][0]
    epol = 1 if cell["type"][-2] == "P" else 0
    if (e, epol) not in cache:
        cache[(e, epol)] = (implied(e, epol, COFACTOR_DEPTH, {}), {})
    known, memo = cache[(e, epol)]

    def add(t, ins):
        r = fresh()
        pins = GATE_PINS.get(t, ["A", "B"])
        c = {"type": t, "parameters": {}, "attributes": {},
             "port_directions": dict({q: "input" for q in pins}, Y="output"),
             "connections": dict({q: [x] for q, x in zip(pins, ins)}, Y=[r])}
        m["cells"]["$ngd_cof_%d" % r] = c
        drv[r] = c
        return r

    def simp(b, depth):
        if isinstance(b, str):
            return b
        if b in known:
            return str(known[b])
        if (b, depth) in memo:
            return memo[(b, depth)]
        g = gate(b) if depth else None
        if not g:
            return b
        t, ins = g
        new = [simp(x, depth - 1) for x in ins]
        if new == ins:
            r = b
        else:
            # The gate's function of its inputs still unknown: a constant,
            # one of them or its inverse, or the gate rebuilt on them.
            free = [i for i, x in enumerate(new) if not isinstance(x, str)]
            def f(vals):
                xs = list(new)
                for i, v in zip(free, vals):
                    xs[i] = v
                return GATE_FN[t](*[int(x) for x in xs])
            tab = [f(vals) for vals in itertools.product((0, 1), repeat=len(free))]
            if len(set(tab)) == 1:
                r = str(tab[0])
            elif len(free) == 1:
                o = new[free[0]]
                r = o if tab == [0, 1] else add("$_NOT_", [o])
            else:
                r = add(t, new)
        memo[(b, depth)] = r
        return r

    return simp(cell["connections"][pin][0], COFACTOR_DEPTH)


def ungate(d, blackbox):
    """A Yosys JSON netlist, in place: enables dropped; a cell of a type in
    `blackbox` (the ICG, or a child module timed by its budgets) cut out, its
    inputs made outputs and its outputs inputs, under names no port has.
    Returns {cut name: (cell, cell type, pin, the pin's direction)}."""
    cut = {}
    for m in d["modules"].values():
        ports = m["ports"]
        drop = []
        drv, top = {}, [1]
        for c in m.get("cells", {}).values():
            for pin, bits in c["connections"].items():
                if c["port_directions"].get(pin) == "output":
                    for b in bits:
                        drv[b] = c
                for b in bits:
                    if not isinstance(b, str):
                        top[0] = max(top[0], b)
        for w in m.get("netnames", {}).values():
            top[0] = max([top[0]] + [b for b in w["bits"] if not isinstance(b, str)])
        for p in ports.values():
            top[0] = max([top[0]] + [b for b in p["bits"] if not isinstance(b, str)])

        def fresh():
            top[0] += 1
            return top[0]
        cof = {}
        for cn, c in list(m.get("cells", {}).items()):
            t = c["type"]
            if re.match(r"^\$_(DFFE_[NP][NP]|SDFFC?E_[NP][NP][01][NP])_$", t):
                # D is taken only while enabled: time it as it is taken.
                dn = under_enable(m, drv, c, fresh, "D", cof)
                if dn != c["connections"]["D"][0]:
                    c["connections"]["D"] = [dn]
            if re.match(r"^\$_SDFFCE_[NP][NP][01][NP]_$", t):
                # The reset acts only while enabled: time it as it acts.
                r = under_enable(m, drv, c, fresh, "R", cof)
                inactive = "1" if t[-4] == "N" else "0"
                if r == inactive:
                    c["type"] = "$_DFFE_%s%s_" % (t[-5], t[-2])
                    c["connections"].pop("R")
                    c["port_directions"].pop("R")
                    t = c["type"]
                elif not isinstance(r, str):
                    c["connections"]["R"] = [r]
            if t in blackbox:
                for pin, bits in c["connections"].items():
                    nm = "bb_%s_%s" % (re.sub(r"\W", "_", cn), pin)
                    out = c["port_directions"][pin] == "input"
                    ports[nm] = {"direction": "output" if out else "input", "bits": bits}
                    cut[nm] = (cn, t, pin, c["port_directions"][pin])
                drop.append(cn)
                continue
            if not t.startswith("$_") or "DFF" not in t and "LATCH" not in t:
                continue
            for rx, to in UNGATE:
                if rx.match(t):
                    if to:
                        c["type"] = rx.sub(to, t)
                        for k in ("connections", "port_directions"):
                            c.get(k, {}).pop("E", None)
                    break
            else:
                raise SystemExit("check-ngd: %s: no timing model for a %s cell" % (cn, t))
        for cn in drop:
            del m["cells"][cn]
    return cut


def parse_blif(path):
    text = open(path).read().replace("\\\n", " ")
    lines = [ln.split() for ln in text.splitlines()]
    ins, outs, latches, gates = [], [], [], []
    for k, t in enumerate(lines):
        if not t:
            continue
        if t[0] == ".inputs":
            ins += t[1:]
        elif t[0] == ".outputs":
            outs += t[1:]
        elif t[0] == ".latch":
            latches.append((t[1], t[2]))
        elif t[0] == ".gate":
            pins = dict(x.split("=", 1) for x in t[2:])
            gates.append((t[1], [(k2, v) for k2, v in pins.items() if k2 != "Y"], pins["Y"]))
        elif t[0] == ".names" and len(t) == 3 and k + 1 < len(lines) and lines[k + 1] == ["1", "1"]:
            # A net wired straight to another, a port to a port: no delay.
            gates.append(("WIRE", [("A", t[1])], t[2]))
        elif t[0] == ".names" and len(t) == 2:
            gates.append(("ZERO", [], t[1]))        # a constant: no path through it
        elif t[0] in (".names", ".subckt"):
            raise SystemExit("check-ngd: %s: unexpected %s" % (path, " ".join(t)))
    return ins, outs, latches, gates


def base(net):
    return re.sub(r"\[\d+\]$", "", net)


def bitno(net):
    """A port bit's index: its [n], or 0 for a one-bit port."""
    m = re.search(r"\[(\d+)\]$", net)
    return int(m.group(1)) if m else 0


class Timing:
    """Longest paths of a mapped netlist, by where they start (an input
    port, or a flop) and end (an output port, or a flop):
      rr                     flop to flop
      ir[in]                 input to flop
      ro[out]                flop to output
      io[(in, out)]          input to output
    each with the fanout term (below); p_rr, p_ro, p_ir and p_io without it.
    A BUF counts nothing here: ABC puts one only where a port is wired to a
    port, and fanout and wire are costed outside the logic (the genlib's
    note). `abc` is ABC's own longest path, BUFs at their genlib delay;
    the timing pass's, taken the same way, must equal it."""

    def __init__(self, blif, abc, lib=LIB, widen=None):
        ins, outs, latches, gates = parse_blif(blif)
        self.abc = abc
        driver = {o: (g, a) for g, a, o in gates}
        # The fanout term (RA-33; DA, 2026-11-02): the genlib's delays are
        # at fanout 4, so a net with more loads is timed as if a buffer tree
        # of inverters at fanout 4 drove them, ceil(log4(loads / 4)) stages,
        # each an INV's delay. Enforced since DA, 2026-11-04 (OI rev 265):
        # rr, ro, ir and io, every rule's depth, block levels' included, are
        # timed with it; the p_ fields are the same depths without it,
        # report-only. ABC's own check (abc_like) stays without it.
        loads = collections.Counter(x for _, a, _ in gates for _, x in a)
        loads.update(d for d, _ in latches)
        loads.update(outs)
        if widen:
            # A k-bit slice of a W-bit mux (macro_ref()): `widen` is (the
            # input port whose logic every bit shares, W / k). A net that
            # depends on that port alone is shared by the W bits, so each of
            # its loads that is not itself shared is one of W / k copies.
            port, w = widen
            shared = {i for i in ins if base(i) == port}
            changed = True
            while changed:
                changed = False
                for g, a, o in gates:
                    if o not in shared and a and all(x in shared for _, x in a):
                        shared.add(o)
                        changed = True
            per_bit = collections.Counter(x for _, a, o in gates if o not in shared
                                          for _, x in a)
            per_bit.update(o for o in outs)
            for n in shared:
                loads[n] += int(math.ceil((w - 1) * per_bit.get(n, 0)))
        inv = delay(lib, "INV", "A")

        def fo(n):
            k, c = 0, 4
            while c < loads.get(n, 0):
                c, k = c * 4, k + 1
            return k * inv
        self.fanout_max = max(loads.values(), default=0)
        self.loads, self.fo = loads, fo
        order, seen = [], set()
        for n0 in driver:
            stack = [(n0, False)]
            while stack:
                x, done = stack.pop()
                if done:
                    order.append(x)
                    continue
                if x in seen or x not in driver:
                    continue
                seen.add(x)
                stack.append((x, True))
                stack.extend((a, False) for _, a in driver[x][1] if a not in seen)

        def prop(start, buf=0.0, fan=False):
            arr = {x: fo(x) if fan else 0.0 for x in start}
            for n in order:
                g, a = driver[n]
                if g in ("ZERO", "ONE"):
                    continue
                t = max((arr[x] + (buf if g == "BUF" else delay(lib, g, pin))
                         for pin, x in a if x in arr), default=NEG)
                if t > NEG:
                    arr[n] = t + (fo(n) if fan else 0.0)
            return arr

        ports_in = collections.defaultdict(list)
        for i in ins:
            ports_in[base(i)].append(i)
        ports_out = collections.defaultdict(list)
        for o in outs:
            ports_out[base(o)].append(o)
        d_nets = [d for d, _ in latches]
        every = prop(list(ins) + [q for _, q in latches], buf=delay(lib, "BUF", "A"))
        self.abc_like = max([every.get(n, NEG) for n in d_nets + list(outs)] + [0.0])
        r = prop([q for _, q in latches])
        self.p_rr = max((r.get(d, NEG) for d in d_nets), default=NEG)
        self.p_ro = {p: max(r.get(o, NEG) for o in bits) for p, bits in ports_out.items()}
        pa = prop([i for i in ins if not i.startswith("bb_")])
        self.p_ir = max((pa.get(d, NEG) for d in d_nets), default=NEG)
        rf = prop([q for _, q in latches], fan=True)
        self.rr = max((rf.get(d, NEG) for d in d_nets), default=NEG)
        self.ro = {p: max(rf.get(o, NEG) for o in bits) for p, bits in ports_out.items()}
        self.ir, self.io, self.p_io = {}, {}, {}
        for p, bits in ports_in.items():
            a = prop(bits, fan=True)
            z = prop(bits)
            self.ir[p] = max((a.get(d, NEG) for d in d_nets), default=NEG)
            for q, obits in ports_out.items():
                t = max(a.get(o, NEG) for o in obits)
                if t > NEG:
                    self.io[(p, q)] = t
                    self.p_io[(p, q)] = max(z.get(o, NEG) for o in obits)
        # A port's own net, its pins in this netlist: {port: (most loads on
        # one of its bits, that bit's fanout term)}.
        self.port_fan = {p: max((loads.get(b, 0), fo(b)) for b in bits)
                         for p, bits in ports_in.items()}
        self.ins, self.outs = sorted(ports_in), sorted(ports_out)
        # Kept for slice_in() on a block's levels (map_and_time(keep=True));
        # dropped on a unit's, whose netlist would only hold memory.
        self._prop, self._d_nets, self._pin, self._pout = prop, d_nets, ports_in, ports_out
        self._latches = latches
        self._r = None
        self.gates = collections.Counter(g for g, _, _ in gates)
        self.nflops = len(latches)
        # Backward from the endpoints (NGD-7): each flop's longest path to
        # any flop, and to each output port it reaches.
        qs = {q for _, q in latches}

        def back(ends):
            dep = dict.fromkeys(ends, 0.0)
            for n in reversed(order):
                if n not in dep or driver[n][0] in ("ZERO", "ONE"):
                    continue
                g, a = driver[n]
                for pin, x in a:
                    w = dep[n] + (0.0 if g == "BUF" else delay(lib, g, pin))
                    if dep.get(x, NEG) < w:
                        dep[x] = w
            return dep
        self.q_flop = {q: v for q, v in back(d_nets).items() if q in qs}
        self.q_out = collections.defaultdict(dict)
        for p, bits in ports_out.items():
            for q, v in back(bits).items():
                if q in qs:
                    self.q_out[q][p] = v


    def bits(self, port):
        """The bit indices of an input port, on a kept level."""
        return {bitno(b) for b in self._pin.get(port, ())}

    def slice_in(self, port, idx):
        """An input port's bits `idx` alone, on a kept level (DA tab rev 116:
        a lead field's own budget): (ir, {output: (io, the output bits it
        reaches)}), with the fanout term, ir from the better of the two maps
        as self.ir is."""
        def one(t):
            a = t._prop([b for b in t._pin.get(port, ()) if bitno(b) in idx], fan=True)
            return max((a.get(d, NEG) for d in t._d_nets), default=NEG), a
        ir, a = one(self)
        if self._r is not None and port in self._r._pin:
            ir_r = one(self._r)[0]
            if ir_r > NEG:
                ir = min(ir, ir_r)
        io = {}
        for q, obits in self._pout.items():
            hit = {bitno(o): a[o] for o in obits if a.get(o, NEG) > NEG}
            if hit:
                io[q] = (max(hit.values()), set(hit))
        return ir, io

    def ir_split(self, port, pick):
        """An input's depth into its flops on a kept level, split by
        register (AR 594 (4): a wake tap's own flops): (into the flops
        whose register name pick() takes, into the others), each with the
        fanout term and from the better of the two maps, as self.ir is.
        Names are this map's (regname): both maps read the same netlist."""
        names = getattr(self, "regname", {})

        def one(t):
            a = t._prop(t._pin.get(port, []), fan=True)
            hit = rest = NEG
            for d, q in t._latches:
                v = a.get(d, NEG)
                if pick(base(names.get(q, q))):
                    hit = max(hit, v)
                else:
                    rest = max(rest, v)
            return hit, rest
        hit, rest = one(self)
        if self._r is not None and port in self._r._pin:
            h2, r2 = one(self._r)
            hit = min(hit, h2) if h2 > NEG else hit
            rest = min(rest, r2) if r2 > NEG else rest
        return hit, rest

    def flops_named(self, pick):
        names = getattr(self, "regname", {})
        return sorted({base(names.get(q, q)) for _, q in self._latches
                       if pick(base(names.get(q, q)))})


def reg_names(d):
    """{a net bit as write_blif spells it: its register's name in the RTL}.
    A flop's net is often named for the port it drives; another name for
    the same bit, not a port's, is the register's."""
    mods = list(d["modules"].values())
    top = next((m for m in mods if m.get("attributes", {}).get("top")), mods[0])
    ports = set(top["ports"])
    names = collections.defaultdict(set)
    for nn, v in top["netnames"].items():
        if not v.get("hide_name"):
            for b in v["bits"]:
                if isinstance(b, int):
                    names[b].add(nn)
    out = {}
    for nn, v in top["netnames"].items():
        if v.get("hide_name"):
            continue
        w, off = len(v["bits"]), v.get("offset", 0)
        for i, b in enumerate(v["bits"]):
            alts = [n for n in names.get(b, ()) if n not in ports] if isinstance(b, int) else []
            if alts:
                k = off + (w - 1 - i if v.get("upto") else i)
                out[nn if w == 1 else "%s[%d]" % (nn, k)] = min(
                    alts, key=lambda n: (not n.endswith("_q"), len(n), n))
    return out


# A netlist this size or more maps in series: ABC's peak grows with it.
# Full-size ooe_rob's, the unit it was set for, needed most of the
# container alone; the ROB split (OA-24) replaced it with ooe_rob_w.
PARALLEL_BLIF_MAX = 4 << 20
PARALLEL_FREE_MIN = 8 << 30


def two_maps_fit(blif):
    try:
        if os.path.getsize(blif) >= PARALLEL_BLIF_MAX:
            return False
        with open("/proc/meminfo") as fh:
            free = {l.split(":")[0]: int(l.split()[1]) * 1024 for l in fh if ":" in l}
        return free.get("MemAvailable", 0) >= PARALLEL_FREE_MIN
    except OSError:
        return False


def captures(d, blackbox=(), reset=None):
    """The input ports a one-cell capture takes straight (AR's rev 326, re:
    RI-22 (3)): every bit reaches nothing but the D pins of flops whose
    synchronous reset, if any, is the module's flopped reset (RST-1: a plain
    flop in a chain from the reset port, at the port's polarity) and whose
    enable, if any, starts only at the module's own flops (CG-5). Such a
    flop's reset AND or enable mux is the flop's own, not logic before it:
    the boundary rule takes the port as straight into the flop, at 0 NGD
    plus its own net's fanout term for the pins it drives before mapping
    (a mapped reset AND may be shared, its tree behind it). A bit with any
    other load (a gate, an output port, a flop's E or R pin) is not. Loads on a `blackbox` cell (a
    cut child) are the level's wires, judged there. `reset` is the reset
    port as "name" or "!name"; without one, an input named rst_n, active
    low. Read before ungate(), which drops the enables. Returns {port: the
    most pins one of its bits drives}."""
    mods = list(d["modules"].values())
    m = next((m for m in mods if m.get("attributes", {}).get("top")), mods[0])
    ports, cells = m["ports"], m.get("cells", {})
    if reset is None and ports.get("rst_n", {}).get("direction") == "input":
        reset = "!rst_n"
    loads, driver, plain = collections.defaultdict(list), {}, collections.defaultdict(list)
    for cn, c in cells.items():
        dirs = c.get("port_directions", {})
        for pin, bits in c["connections"].items():
            for b in bits:
                if isinstance(b, int):
                    if dirs.get(pin) == "output":
                        driver[b] = cn
                    else:
                        loads[b].append((cn, pin))
        if c["type"] == "$_DFF_P_":
            plain[c["connections"]["D"][0]].append(c["connections"]["Q"][0])
    rnets, rhigh = set(), None
    if reset and reset.lstrip("!") in ports:
        rhigh = not reset.startswith("!")
        frontier = [ports[reset.lstrip("!")]["bits"][0]]
        while frontier:
            frontier = [q for n in frontier for q in plain.get(n, []) if q not in rnets]
            rnets.update(frontier)
    ins = {b for p in ports.values() if p["direction"] == "input" for b in p["bits"]}
    outs = {b for p in ports.values() if p["direction"] != "input" for b in p["bits"]}
    own = {}

    def is_own(n):
        """Whether net n's cone starts only at the module's flops (and
        constants): CG-5's own-flop enable."""
        stack = [n]
        while stack:
            x = stack[-1]
            if x in own:
                stack.pop()
                continue
            if not isinstance(x, int):
                own[x] = True
                stack.pop()
                continue
            c = cells.get(driver.get(x))
            if x in ins or c is None:
                own[x] = False
                stack.pop()
                continue
            if cg.FLOP_RE.match(c["type"]):
                own[x] = True
                stack.pop()
                continue
            pins = cg.GATES.get(c["type"])
            if pins is None:
                own[x] = False
                stack.pop()
                continue
            kids = [c["connections"][p][0] for p in pins]
            todo = [k for k in kids if k not in own]
            if todo:
                stack += todo
                continue
            own[x] = all(own[k] for k in kids)
            stack.pop()
        return own[n]

    def taken(cn, pin):
        c = cells[cn]
        if c["type"] in blackbox:
            return True
        fm = cg.FLOP_RE.match(c["type"])
        if not fm or pin != "D":
            return False
        g = fm.groups()
        k0 = next(n for n in range(0, 16, 4) if g[n])
        kind, pols = g[k0], g[k0 + 1]
        con = c["connections"]
        if kind in ("SDFF", "SDFFE", "SDFFCE"):
            if con["R"][0] not in rnets or (pols[1] == "P") != rhigh:
                return False
        if kind in ("DFFE", "SDFFE", "SDFFCE") and not is_own(con["E"][0]):
            return False
        return True
    out = {}
    for p, v in ports.items():
        if v["direction"] != "input":
            continue
        bits = [b for b in v["bits"] if isinstance(b, int)]
        if bits and all(b not in outs and loads.get(b) and all(taken(cn, pin)
                                                               for cn, pin in loads[b])
                        for b in bits):
            out[p] = max(len(loads[b]) for b in bits)
    return out


def take_map_r(rr_map, rr_r):
    """Whether map -r's output and register times stand for the unit's
    (OI-45, OI-68): its netlist must meet the flop-to-flop rule as well as
    map's does, so that one netlist meets NGD-1, NGD-2 and NGD-7 together:
    no worse than map's flop to flop, or within the stage itself. The second
    arm is Yosys 0.71's (2026-12-11): there rcu_mig's map -r reads 21.9 flop
    to flop against map's 21.3, both within 25, and map's area recovery
    stretches r2row_cr02h to 13.6 NGD against map -r's 10.8."""
    return rr_r <= max(rr_map, STAGE) + EPS


def map_and_time(work, jsonfile, blackbox=(), lib=LIB, reset=None, keep=False, widen=None):
    """Ungate a Yosys JSON netlist, map it with ABC and time it; `keep`, a
    block's level, keeps the netlist for Timing.slice_in()."""
    d = json.load(open(jsonfile))
    # What cg.unit_key reads of the netlist, kept so its file need not be.
    key_info = cg.net_key_info(d["modules"])
    capture = captures(d, set(blackbox), reset)
    macros = macro_cells(d)
    groups = macro_groups(d)
    cut = ungate(d, set(blackbox))
    ug = os.path.join(work, "ug.json")
    json.dump(d, open(ug, "w"))
    blif, mapped = os.path.join(work, "net.blif"), os.path.join(work, "map.blif")
    r = run(["yosys", "-q", "-p", "read_json %s; dfflegalize -cell $_DFF_P_ x; "
             "opt_clean; write_blif %s" % (ug, blif)])
    if r.returncode:
        raise SystemExit("check-ngd: %s: yosys failed:\n%s" % (work, (r.stdout + r.stderr)[-2000:]))
    def mapped_timing(how, out):
        r = abc_cached("read_blif %s; read_library %s; strash; dch; %s; "
                       "print_stats; write_blif %s" % (blif, GENLIB, how, out), blif, out)
        d = abc_delay_text(r.stdout)
        if r.returncode or d is None:
            raise SystemExit(abc_failure(work, r))
        t = Timing(out, d, lib, widen)
        if abs(t.abc_like - t.abc) > EPS:
            raise SystemExit("check-ngd: %s: the timing pass's longest path, %.2f NGD, is not "
                             "ABC's, %.2f (%s)" % (work, t.abc_like, t.abc, how))
        return t
    # map and map -r read the same netlist and nothing of each other's, so
    # they may run side by side (OI-95) -- but not on a big unit: full-size
    # ooe_rob's ABC peaked near 6.5 GB each (before the split, OA-24), and two were killed in a
    # 15 GB container at CCV_JOBS=1 (OI-97). Side by side only for a small
    # netlist with the memory for both; in series otherwise.
    if two_maps_fit(blif):
        import concurrent.futures
        with concurrent.futures.ThreadPoolExecutor(2) as ex:
            f_map = ex.submit(mapped_timing, "map", mapped)
            f_r = ex.submit(mapped_timing, "map -r", os.path.join(work, "map_r.blif"))
            t, tr = f_map.result(), f_r.result()
    else:
        t = mapped_timing("map", mapped)
        tr = mapped_timing("map -r", os.path.join(work, "map_r.blif"))
    # Input to flop (NGD-3), each input from the better of two maps (OI-64):
    # map's area recovery lets every path with slack grow to the module's
    # longest, so an input's cone can read the worst path whatever its own
    # logic, and NGD-3 then adds the port's arrival on top. map -r, without
    # area recovery, restores it; but it is a different mapping, not a
    # uniformly shallower one, and some inputs read deeper there. Each is a
    # legal implementation, and timing-driven synthesis takes the better for
    # a critical input. ABC drops BLIF input arrivals, so the inputs cannot
    # be costed in either map.
    t.ir_area, t.ir_r = t.ir, tr.ir
    t.ir = {p: min(v, tr.ir.get(p, v)) for p, v in t.ir.items()}
    # NGD-7's paths from each register, to the flops and to each output,
    # likewise from the better of the two maps (OI-45: ooe_rs's dep reads
    # 14.96 on map, 11.74 on map -r), but only where map -r's netlist itself
    # meets NGD-1 as well as map's does, or within the stage (take_map_r):
    # then one netlist meets NGD-1 and NGD-7 together, and only area
    # recovery stretched the register's off-critical paths.
    t.q_flop_area, t.q_out_area, t.rr_r = t.q_flop, t.q_out, tr.rr
    t.q_flop_r, t.q_out_r = tr.q_flop, tr.q_out
    # NGD-2's output ready times the same, on the same condition (OI-68:
    # ooe_go's wb reads 18.7 on map, 11.2 on map -r, flop to flop 21.6
    # against 21.1).
    t.ro_area, t.ro_r = t.ro, tr.ro
    rbetter = take_map_r(t.rr, tr.rr)
    # NGD-1's flop to flop from the better of the two maps too (OI-385:
    # ooe_rs's registered pick reads 29.0 on map, whose area recovery grows
    # it toward the module's 22.6 before the fanout term, and map -r's whole
    # netlist reads 24.02). Wherever map -r's is the lower, take_map_r holds
    # (it is no worse than map's), so its netlist also stands for NGD-2 and
    # NGD-7: one netlist meets all three. The no-fanout figure, report-only,
    # follows the netlist taken.
    t.rr_area = t.rr
    if tr.rr < t.rr:
        t.rr, t.p_rr = tr.rr, tr.p_rr
    if rbetter:
        t.ro = {p: min(v, tr.ro.get(p, v)) for p, v in t.ro.items()}
        t.p_ro = {p: min(v, tr.p_ro.get(p, v)) for p, v in t.p_ro.items()}
        t.q_flop = {q: min(v, tr.q_flop.get(q, v)) for q, v in t.q_flop.items()}
        q_out = collections.defaultdict(dict)
        for q, outs in t.q_out.items():
            for p, v in outs.items():
                q_out[q][p] = min(v, tr.q_out.get(q, {}).get(p, v))
        t.q_out = q_out
    t.cut, t.regname, t.capture, t.macros = cut, reg_names(d), capture, macros
    t.groups = groups
    t.key_info = key_info
    if keep:
        t._r = tr
    else:
        t._prop = t._d_nets = t._pin = t._pout = t._latches = None
    return t


def synth(name, top, files, blackbox=(), params=None, defines=()):
    """A module at its parameters, flattened, as a Yosys JSON netlist with
    its parameter values (cg.unit_json): the same read and script as
    check-cg's unit, so one netlist serves both."""
    work = os.path.join(BUILD, name)
    os.makedirs(work, exist_ok=True)
    jf = os.path.join(work, "net.json")
    # A register declared (* keep *) keeps its flops (NGD-7's copies), as
    # in check-cg's flows (cg.KEEP_FLOPS, in cg.unit_read).
    r = cg.unit_json(top, files, blackbox, params, defines, [cg.SYNTH % top], jf)
    if r.returncode:
        raise SystemExit("check-ngd: %s: yosys failed:\n%s" % (name, (r.stdout + r.stderr)[-2000:]))
    return work, jf


# == Units and budgets =========================================================

def children(module, files, modules):
    """The design modules `module` instantiates, from its source."""
    out = set()
    for f in files:
        src = cg.lint.strip_comments(open(os.path.join(ROOT, f)).read())
        for s, e, name, _ in cg.lint.module_spans(src):
            if name == module:
                out |= {m for m in modules if m != module and re.search(
                    r"\b%s\s*(#|[A-Za-z_]\w*\s*\()" % re.escape(m), src[s:e])}
    return out


# The named exceptions to NGD-5 (docs/rtl-coding-style.md, "Nothing straight
# through"). Sending (Daniel, AR 415 (5) option A): at a flopped sending end,
# credit and stall reach the same channel's valid, and its lead (cr_src's
# lead_o = lead_d & go at FLOPPED 1; AR 434 (2)), through ccv_common_cr_go
# and the block's want. Pins by the kind each starts: credit and stall
# arrive at 0 (the boundary flop's), want and lead_d at their ports'
# arrivals. Receiving (AR 434 (1), AR's ruling extending Daniel's AR 415 (5)
# A): at a flopped receiving end the block's release decision (land_rel,
# land_hold, rel_n) reaches ccv_common_cr_dst's credit_o / credit_n in the
# cycle; an output wired from those is a credit return, which the same
# channel's boundary valid may reach through the block's logic, arriving at
# 0, and no other input.
CR_GO = "ccv_common_cr_go"
CR_SRC = "ccv_common_cr_src"
CR_DST = "ccv_common_cr_dst"
CR_GO_PINS = (("credit_in", "credit"), ("stall", "stall"), ("want", "want"))
CR_SRC_LEAD = CR_GO_PINS + (("lead_d", "lead"),)
CR_DST_PINS = ("land_rel", "land_hold", "rel_n")
CR_DST_OUTS = ("credit_o", "credit_n")
CR_ZERO = ("credit", "stall", "valid")


def cr_channel(port, sig):
    """The channel prefix of a block port named <prefix><sig>[_n], or None:
    a_credit -> a_, foo_s1_valid -> foo_s1_ (tools/gen-top.py's naming)."""
    m = re.match(r"^(.*?)%s(?:_n)?$" % re.escape(sig), port)
    return m.group(1) if m else None


def cr_go_paths(name, top, files, params=None, defines=(), bbfiles=()):
    """The named exceptions' structure in `top` at its parameters, as
    ({(input port, output port): kind}, {output ports that return a
    credit}): an input wired, every bit and by wire alone, to a cr_go
    instance's credit_in, stall or want pin, or to a cr_src's credit_in,
    stall, want or lead_d, and an output wired the same way from that
    instance's go (or cr_src's valid_o, lead_o); an input wired to a cr_dst's
    land_rel, land_hold or rel_n and an output wired from its credit_o or
    credit_n, the latter also a credit return. Through any depth of
    children, each holding it the same way. Read structurally (Yosys's
    hierarchy and proc, nothing flattened), so a path that leaves the
    instance's output through logic, or enters it other than at those pins,
    is not one: it stays NGD-5. Empty unless the unit's files hold one of
    the three modules. `bbfiles`: the unit's blackbox (its hard macros), read
    as leaves as synth reads them (PI-29: pca_eng's SRAMs beside its cr_dst
    and cr_go failed the read as unknown modules)."""
    texts = [open(os.path.join(ROOT, f)).read() for f in files]
    if not any(re.search(r"\bmodule\s+(%s|%s|%s)\b" % (CR_GO, CR_SRC, CR_DST), t)
               for t in texts):
        return {}, set()
    # Structurally, level by level (cg.Structure), every module read whole
    # (keep: none is a leaf read for its ports), with opt_clean so a port
    # wired to a pin is the pin's own bits.
    st = cg.Structure("crgo_" + name, top, files, bbfiles, params, defines,
                      keep=cg.slang_modules(files), build=BUILD, extra=["opt_clean"])
    mods = st.mods
    memo = {}

    def through(mn):
        """([(input port, output port, kind)], {credit-return outputs}) of mn."""
        if mn in memo:
            return memo[mn]
        memo[mn] = ([], set())
        m = mods[mn]
        ins = {p: v["bits"] for p, v in m["ports"].items() if v["direction"] == "input"}
        outs = {p: v["bits"] for p, v in m["ports"].items() if v["direction"] == "output"}
        res, ret = set(), set()
        own = cg.src_name(mn)
        if own == CR_SRC:
            res |= {(pin, "lead_o", kind) for pin, kind in CR_SRC_LEAD
                    if pin in ins and "lead_o" in outs}
        if own == CR_DST:
            res |= {(pin, o, "release") for pin in CR_DST_PINS for o in CR_DST_OUTS
                    if pin in ins and o in outs}
            ret |= {o for o in CR_DST_OUTS if o in outs}
        for c in m.get("cells", {}).values():
            t = c["type"]
            kret = set()
            if cg.src_name(t) == CR_GO:
                pairs = [(pin, "go", kind) for pin, kind in CR_GO_PINS]
            elif t in mods:
                pairs, kret = through(t)
            else:
                continue
            conn = c["connections"]
            for po in kret:
                ob = conn.get(po)
                ret |= {q for q, qb in outs.items() if ob and qb == ob}
            for pi, po, kind in pairs:
                ib, ob = conn.get(pi), conn.get(po)
                if not ib or not ob or any(isinstance(x, str) for x in ib):
                    continue
                for p, bits in ins.items():
                    if bits != ib:
                        continue
                    for q, qb in outs.items():
                        if qb == ob:
                            res.add((p, q, kind))
        memo[mn] = (sorted(res), ret)
        return memo[mn]

    tn = next(n for n, v in mods.items() if v.get("attributes", {}).get("top"))
    pairs, ret = through(tn)
    return {(i, o): k for i, o, k in pairs}, ret


class Unit:
    def __init__(self, spec, src):
        self.spec, self.src = spec, src
        self.name, self.module = spec["name"], spec["module"]
        self.t, self.h, self.cr, self.cr_ret = None, [], {}, set()
        self.cells = None

    def measure(self, lib=LIB, budgets=None, modules=None):
        """Flattened, the module's ports; and, if it instantiates a design
        module that is not an inner helper, its own level with its children
        cut out (converge), as findings in self.h."""
        s = self.spec
        bbs = s.get("blackbox", {})
        bbfiles = [bbs[b] for b in sorted(bbs)]
        work, jf = synth("u_" + self.name, self.module, s["files"],
                         bbfiles, s.get("params"), s.get("defines", []))
        self.jf = jf
        # The unit size cap (Daniel, 2026-12-16; cg.UNIT_CELLS_MAX), on the
        # netlist check-cg's unit reads too, before the mapping, whose ABC
        # took a unit over it to 10 GB: check-cg names the unit unmeasured,
        # and this check stops at it.
        self.cells = cg.net_cells(jf)
        over = cg.size_fail(self.name, self.cells)
        if over:
            cg.clean_unit_build(work)
            raise SystemExit("check-ngd: unit %s: %s" % (self.name, over))
        self.t = map_and_time(work, jf, bbs.keys(), lib, s.get("reset"))
        self.cr, self.cr_ret = cr_go_paths("u_" + self.name, self.module, s["files"],
                                           s.get("params"), s.get("defines", []), bbfiles)
        if budgets is not None and children(self.module, s["files"], modules or {}) - set(
                budgets.inner):
            self.h = converge("u_" + self.name, self.module, s["files"], bbfiles, budgets, lib,
                              s.get("params"), s.get("defines", []), unit=self.name)
        # Measured: the findings, the block checks and cg.unit_key (by
        # self.t.key_info) read only what is in memory. Its work directory
        # and its levels' go, unless CCV_KEEP_UNIT_BUILD (DA, 2026-11-09).
        cg.clean_unit_build(work)
        cg.clean_unit_build(os.path.join(BUILD, "h_u_" + self.name))
        return self.t


def load_units():
    out, names = [], set()
    files = [f for pat in ("cg-units.json", "ngd-units.json")
             for f in sorted(glob.glob(os.path.join(ROOT, "test", "**", pat), recursive=True))]
    for f in files + [cg.RPT_UNITS]:
        if os.path.exists(f):
            for spec in json.load(open(f))["units"]:
                if spec["name"] in names:
                    raise SystemExit("check-ngd: unit %s defined twice" % spec["name"])
                names.add(spec["name"])
                out.append(Unit(spec, os.path.relpath(f, ROOT)))
    return out


def design_modules():
    """{module: rel path} for every design module, with flops or without,
    less checkers and ctech cells."""
    _, by_letter = cg.lint.load_blocks()
    blocknames = {b["name"] for b in by_letter.values()}
    out = {}
    for path in sorted(glob.glob(os.path.join(ROOT, "rtl", "**", "*.sv"), recursive=True)):
        rel = os.path.relpath(path, ROOT)
        if rel.startswith(cg.DESIGN_SKIP):
            continue
        src = cg.lint.strip_comments(open(path).read())
        for _, _, name, _ in cg.lint.module_spans(src):
            if cg.lint.classify(name, blocknames).typ not in ("chk", "ctech"):
                out[name] = rel
    return out


class Budgets:
    """Each module's non-default port budgets, from <module>.ngd.json beside
    its RTL:

      {"module": "ooe_rs",
       "ports": {"free_cq01h":    {"arrival": 3.0,   "by": ..., "date": ..., "why": ...},
                 "gnt_idx_cq02h": {"required": 20.0, "by": ..., "date": ..., "why": ...},
                 "dbg_cq02h":     {"observation": true, "by": ..., "date": ..., "why": ...}}}

    An input's arrival or an output's required time, in NGD from the flop
    that launches it; or an output read only by checkers, which sample it
    at the edge as a flop would, exempt from the port rules. A port the file
    does not name takes the default: an output required at CCV_NGD_PORT, an
    input arriving at CCV_NGD_BUDGET - CCV_NGD_PORT. A combinational helper
    timed only inside its parent says so instead, and has no ports:

      {"module": "ooe_pick", "inner": true, "by": ..., "date": ..., "why": ...}

    A port's budget may differ by the module's parameters (RI-86, TI-702):
    its entry is then a list of entries, each with an optional "when":
    {"PARAM": value, ...}, matched against the parameters of the unit
    measuring the module, or of the instance a parent cuts out at it:

      "credit_o": [{"when": {"FLOPPED": 0}, "required": 0.0, "by": ..., ...},
                   {"required": 20.0, "by": ..., ...}]

    The first entry whose "when" every parameter matches wins; the one
    without "when", last, is the fallback. A list read at parameters no
    entry matches, with no fallback, or whose "when" names a parameter the
    module lacks, is refused (NGD-4). A per-field entry ("<port>.<field>",
    or one that "carries" a field) is never a list.

    A strap (Daniel, 2026-12-19) is an input that every instance's parent
    ties to a constant, a per-instance ID, bank or section that would
    otherwise be a parameter with a unit per value:

      "bank_i": {"strap": true, "by": ..., "date": ..., "why": ...}

    A tied constant launches nothing, so a strap is no start point: no
    NGD-3, NGD-5 or NGD-8 from it, and no parent's convergence into or out
    of it; the logic it feeds is timed from the module's other start points
    as ever. strap_ties() proves the tie at every instance, a constant or
    the parent's own strap, wire only, and strap_cover() fails a strap that
    no assembled block ties at any instance (the unit alone cannot see its
    driver). Never parameter-keyed, never a lead field's, and on an input
    only."""

    def __init__(self, files=(), extra=None, inner=None):
        self.e, self.files, self.inner, self.bad = {}, {}, {}, []
        for f in files:
            rel = os.path.relpath(f, ROOT)
            try:
                d = json.load(open(f))
            except ValueError as e:
                self.bad.append("NGD-4 %s: not JSON: %s" % (rel, e))
                continue
            mod = d.get("module")
            if os.path.basename(f) != "%s.ngd.json" % mod:
                self.bad.append("NGD-4 %s: names module %s, not its file name's" % (rel, mod))
                continue
            self.files[mod] = rel
            if d.get("inner"):
                self.inner[mod] = d
            for port, b in d.get("ports", {}).items():
                self.e[(mod, port)] = b
        for (mod, port), b in (extra or {}).items():
            self.e[(mod, port)] = b
        self.inner.update(inner or {})
        self.lead = collections.defaultdict(dict)   # (mod, payload port) -> {field: entry}
        for (mod, port), b in self.e.items():
            if "." in port and not isinstance(b, list):
                pp, _, f = port.partition(".")
                self.lead[(mod, pp)][f] = b

    def lead_entries(self, mod, port):
        """A payload port's per-field budgets (DA tab rev 116): {field:
        entry}, the slot's own key over the channel-wide one."""
        m = re.match(r"^(.*?)((?:_c\d+)?)((?:_s\d+)?)_payload$", port)
        if not m:
            return {}
        out = {}
        for cand in ("%s_payload" % m.group(1), "%s%s_payload" % m.group(1, 2), port):
            out.update(self.lead.get((mod, cand), {}))
        return out

    @classmethod
    def load(cls):
        return cls(sorted(glob.glob(BUDGET_GLOB, recursive=True)))

    def is_inner(self, mod):
        return mod in self.inner

    def bound(self, mod, params):
        """This file's budgets with `mod`'s parameter-keyed entries read at
        `params` (a unit's, or the instance's)."""
        return BoundBudgets(self, mod, params)

    def entry(self, mod, port, params=None):
        """A port's entry, a parameter-keyed one (a list; RI-86, TI-702)
        read at `params`: the first whose "when" matches, else the fallback;
        refused (SystemExit, NGD-4) with neither, or a "when" naming a
        parameter `params` lacks."""
        b = self.e.get((mod, port))
        if not isinstance(b, list):
            return b
        where = "%s.%s (%s)" % (mod, port, self.files.get(mod, "selftest"))
        if params is None:
            raise SystemExit("check-ngd: NGD-4 %s: a parameter-keyed budget read where the "
                             "module's parameters are not known" % where)
        have = {k: param_value(v) for k, v in params.items()}
        for x in b:
            w = x.get("when") if isinstance(x, dict) else None
            if not w:
                return x
            unknown = sorted(set(w) - set(have))
            if unknown:
                raise SystemExit("check-ngd: NGD-4 %s: \"when\" names %s, not a parameter of "
                                 "%s (it has %s)" % (where, ", ".join(unknown), mod,
                                                     ", ".join(sorted(have)) or "none"))
            if all(have[k] == param_value(v) for k, v in w.items()):
                return x
        raise SystemExit("check-ngd: NGD-4 %s: no entry matches %s's parameters (%s) and "
                         "none is the fallback (an entry without \"when\")"
                         % (where, mod, ", ".join("%s=%s" % kv for kv in sorted(have.items()))))

    def observation(self, mod, port, params=None):
        b = self.entry(mod, port, params)
        return bool(b and b.get("observation"))

    def required(self, mod, port, params=None):
        b = self.entry(mod, port, params)
        if b and b.get("observation"):
            return STAGE
        return float(b["required"]) if b and "required" in b else PORT

    def arrival(self, mod, port, params=None):
        b = self.entry(mod, port, params)
        return float(b["arrival"]) if b and "arrival" in b else STAGE - PORT

    def strap(self, mod, port):
        """Whether `port` is one of `mod`'s straps (Daniel, 2026-12-19): a
        whole input's entry, never a list, with "strap": true."""
        b = self.e.get((mod, port))
        return isinstance(b, dict) and b.get("strap") is True

    def straps(self, mod):
        return {p for (m, p) in self.e if m == mod and self.strap(m, p)}

    def check(self, units, modules, leads=None):
        """NGD-4: each file for a design module, an inner helper's with no
        ports, each entry well formed and on a port its module has, of the
        right direction; a per-field entry, or one that "carries" a field,
        on a lead field of the channel its key names (DA tab rev 116)."""
        fails = list(self.bad)
        if leads is None and any("." in p or "carries" in b for (_, p), b in self.e.items()):
            leads = lead_layout()
        ports = {}
        for u in units:
            if u.t is not None:
                ports.setdefault(u.module, (set(u.t.ins), set(u.t.outs)))
        for mod, rel in sorted(self.files.items()):
            if mod not in modules:
                fails.append("NGD-4 %s: %s is not a design module" % (rel, mod))
        for mod, d in sorted(self.inner.items()):
            where = "%s (%s)" % (mod, self.files.get(mod, "selftest"))
            for k in ("by", "date", "why"):
                if not d.get(k):
                    fails.append("NGD-4 %s: an inner helper with no %s" % (where, k))
            if any(m == mod for m, _ in self.e):
                fails.append("NGD-4 %s: an inner helper has no port budgets; its parent's "
                             "ports carry them" % where)
            if any(u.module == mod and u.t is not None and u.t.nflops for u in units):
                fails.append("NGD-4 %s: an inner helper has flops; only a combinational "
                             "module is timed inside its parent" % where)
        pnames = {}
        for u in units:
            if u.t is not None:
                pnames.setdefault(u.module, set()).update(unit_params(u))
        flat = []
        for (mod, port), raw in sorted(self.e.items(), key=lambda kv: kv[0]):
            where = "%s.%s (%s)" % (mod, port, self.files.get(mod, "selftest"))
            if not isinstance(raw, list):
                flat.append((mod, port, raw, where))
                continue
            # Parameter-keyed (RI-86, TI-702): entries with "when", then at
            # most one fallback, last; each "when" on the module's own
            # parameters; every unit of the module matched.
            if "." in port or not raw or not all(isinstance(x, dict) for x in raw) or any(
                    "carries" in x for x in raw):
                fails.append("NGD-4 %s: a parameter-keyed budget is a non-empty list of "
                             "entries, on a whole port (never a lead field's)" % where)
                continue
            if any("strap" in x for x in raw):
                fails.append("NGD-4 %s: a strap is never parameter-keyed: the port is a "
                             "tied constant at every instance or it is not" % where)
                continue
            falls = [i for i, x in enumerate(raw) if not x.get("when")]
            if len(falls) > 1 or falls and falls[0] != len(raw) - 1:
                fails.append("NGD-4 %s: one fallback at most (an entry without \"when\"), "
                             "and it is the last" % where)
            for i, x in enumerate(raw):
                w = x.get("when")
                if "when" in x and not (isinstance(w, dict) and w):
                    fails.append("NGD-4 %s, entry %d: \"when\" is a non-empty object of "
                                 "parameter values" % (where, i))
                    continue
                bad = sorted(set(w or {}) - pnames[mod]) if mod in pnames else []
                if bad:
                    fails.append("NGD-4 %s, entry %d: \"when\" names %s, not a parameter of %s"
                                 % (where, i, ", ".join(bad), mod))
                flat.append((mod, port, {k: v for k, v in x.items() if k != "when"},
                             "%s, entry %d" % (where, i)))
            for u in units:
                if u.module == mod and u.t is not None:
                    try:
                        self.entry(mod, port, unit_params(u))
                    except SystemExit as e:
                        fails.append("%s (unit %s)" % (str(e).replace("check-ngd: ", ""),
                                                       u.name))
        for mod, port, b, where in flat:
            for k in ("by", "date", "why"):
                if not b.get(k):
                    fails.append("NGD-4 %s: no %s" % (where, k))
            kind = [k for k in ("arrival", "required", "observation", "strap") if k in b]
            if len(kind) != 1:
                fails.append("NGD-4 %s: names not exactly one of arrival, required, "
                             "observation and strap" % where)
                continue
            if kind[0] in ("observation", "strap"):
                if b[kind[0]] is not True:
                    fails.append("NGD-4 %s: %s is true or absent" % (where, kind[0]))
            else:
                v = float(b[kind[0]])
                if not 0 <= v <= STAGE:
                    fails.append("NGD-4 %s: %s %g is outside 0..%g" % (where, kind[0], v, STAGE))
            pname = port
            if "." in port or "carries" in b:
                k = lead_key(port if "." in port else b["carries"], leads)
                if isinstance(k, str):
                    fails.append("NGD-4 %s: %s" % (where, k))
                    continue
                if kind[0] in ("observation", "strap"):
                    fails.append("NGD-4 %s: a lead field's budget is an arrival or a required "
                                 "time" % where)
                    continue
                if "." in port:
                    pname = k[3]
            if mod in ports:
                inp = kind[0] in ("arrival", "strap")
                if pname not in (ports[mod][0] if inp else ports[mod][1]):
                    fails.append("NGD-4 %s: %s has no %s port %s"
                                 % (where, mod, "input" if inp else "output", pname))
        return fails


class BoundBudgets:
    """A Budgets with one module's parameter-keyed entries read at a
    unit's or an instance's parameters (RI-86, TI-702); any other module's
    are read at what a call passes."""

    def __init__(self, base, mod, params):
        self.base, self.mod, self.params = base, mod, params

    def __getattr__(self, k):
        return getattr(self.base, k)

    def bound(self, mod, params):
        return BoundBudgets(self.base, mod, params)

    def _at(self, mod, params):
        return params if params is not None or mod != self.mod else self.params

    def entry(self, mod, port, params=None):
        return self.base.entry(mod, port, self._at(mod, params))

    def observation(self, mod, port, params=None):
        return self.base.observation(mod, port, self._at(mod, params))

    def required(self, mod, port, params=None):
        return self.base.required(mod, port, self._at(mod, params))

    def arrival(self, mod, port, params=None):
        return self.base.arrival(mod, port, self._at(mod, params))

    def strap(self, mod, port):
        return self.base.strap(mod, port)

    def straps(self, mod):
        return self.base.straps(mod)


def param_value(v):
    """A parameter's value, comparable whether Yosys wrote it (a bit string
    made an integer by cg.norm_params) or a budget file or a unit did."""
    if isinstance(v, bool):
        return int(v)
    if isinstance(v, int):
        return v
    t = str(v).strip()
    try:
        return int(t, 0)
    except ValueError:
        return t


def unit_params(u):
    """Every parameter of the module a unit measures, at the unit's values:
    as its netlist records them once measured, else its spec's."""
    ki = getattr(getattr(u, "t", None), "key_info", None)
    out = dict(cg.unit_key(u.spec, ki)[1]) if ki else {}
    for k, v in (u.spec.get("params") or {}).items():
        out.setdefault(k, v)
    return out


def inst_params(st, parent, cell, typ):
    """An instance's parameters in a structural read: its module's values as
    Yosys derived them, a leaf read -lib's overrides over its defaults."""
    out = cg.norm_params(st.mods.get(typ, {}).get("parameter_default_values"))
    if typ in st.leaf and not typ.startswith("$paramod"):
        c = st.mods.get(parent, {}).get("cells", {}).get(cell)
        if c is not None:
            out.update(cg.norm_params(c.get("parameters")))
    return out


def parented(units, modules):
    """The design modules some unit's module instantiates. An inner helper
    among them is timed inside that parent; one that is not is held alone to
    CCV_NGD_INNER (NGD-6)."""
    out = set()
    for u in units:
        out |= children(u.module, u.spec["files"], modules)
    return out


def findings(u, budgets, parents=frozenset()):
    """The unit's findings, as (key, message): key is what the ratchet lists.
    An inner helper is held only to the stage: its ports are its parent's
    logic. Until a module instantiates it (`parents`), it is held alone to
    CCV_NGD_INNER input to output: the parent's logic will share its stage."""
    budgets = budgets.bound(u.module, unit_params(u))
    t, mod, out = u.t, u.module, []
    if t.rr > STAGE + EPS:
        out.append(("NGD-1", "NGD-1 %s (unit %s): flop to flop %.1f NGD, over the %g stage"
                    % (mod, u.name, t.rr, STAGE)))
    out += macro_findings(u, budgets)
    if budgets.is_inner(mod):
        if mod not in parents:
            for (i, o), d in sorted(t.io.items()):
                if i in t.cut or o in t.cut or is_clock(i) or d <= INNER + EPS:
                    continue
                out.append(("NGD-6 %s>%s" % (i, o), "NGD-6 %s (unit %s): an inner helper no "
                            "module instantiates yet, %.1f NGD from input %s to output %s, over "
                            "the %g it is held to alone (CCV_NGD_INNER)"
                            % (mod, u.name, d, i, o, INNER)))
        return out
    out += u.h
    for o in t.outs:
        if o in t.cut or budgets.observation(mod, o):
            continue
        req = budgets.required(mod, o)
        if t.ro[o] > req + EPS:
            out.append(("NGD-2 %s" % o, "NGD-2 %s (unit %s): output %s ready %.1f NGD after its "
                        "flops, required at %g" % (mod, u.name, o, t.ro[o], req)))
    for i in t.ins:
        if i in t.cut or t.ir[i] == NEG or budgets.strap(mod, i):
            continue        # a strap is a tied constant: no start point (Daniel, 2026-12-19)
        arr = budgets.arrival(mod, i)
        if arr + t.ir[i] > STAGE + EPS:
            out.append(("NGD-3 %s" % i, "NGD-3 %s (unit %s): input %s, arriving at %g, reaches "
                        "a flop %.1f later, %.1f in all, over the %g stage"
                        % (mod, u.name, i, arr, t.ir[i], arr + t.ir[i], STAGE)))
    out += shared_flops(u, budgets)
    for (i, o), d in sorted(t.io.items()):
        if i in t.cut or o in t.cut or is_clock(i) or budgets.observation(mod, o) or \
                budgets.strap(mod, i):
            continue
        kind = getattr(u, "cr", {}).get((i, o))
        if kind is None and o in getattr(u, "cr_ret", ()) and \
                cr_channel(i, "valid") is not None and \
                cr_channel(i, "valid") == cr_channel(o, "credit"):
            kind = "valid"      # the same channel's boundary valid (AR 434 (1))
        if kind is not None:
            # A named exception (AR 415 (5) option A; AR 434): timed as the
            # pair of port budgets, credit, stall and valid at 0.
            arr = 0.0 if kind in CR_ZERO else budgets.arrival(mod, i)
            req = budgets.required(mod, o)
            if arr + d > req + EPS:
                out.append(("NGD-5 %s>%s" % (i, o), "NGD-5 %s (unit %s): %s %s reaches %s "
                            "through a credit end %.1f NGD after its arrival %g, %.1f in "
                            "all, past the output's required %g (the named exception's pair "
                            "of port budgets)" % (mod, u.name, kind, i, o, d, arr, arr + d, req)))
            continue
        what = ("%.1f NGD of logic" % d) if d > EPS else "a wire"
        out.append(("NGD-5 %s>%s" % (i, o), "NGD-5 %s (unit %s): %s straight through, input "
                    "%s to output %s: connect a wire directly, group logic with a "
                    "sequential side" % (mod, u.name, what, i, o)))
    return out


def macro_pins(t):
    """A unit's hard-macro pins (lint.MACROS), cut out of its netlist as a
    blackbox: ({cut name: "cell.pin"} for its input pins, the same for its
    outputs), clocks aside."""
    ins, outs = {}, {}
    for nm, (cell, typ, pin, d) in t.cut.items():
        if not cg.lint.is_macro(src_name(typ)) or is_clock(pin):
            continue
        if MACRO_PIN_CLASS.get(src_name(typ), {}).get(pin) in UNTIMED:
            continue      # BIST, repair, DFT: tied off in mission mode, timed by no one here
        (ins if d == "input" else outs)[nm] = "%s.%s" % (cell.lstrip("\\"), pin)
    return ins, outs


# A hard macro's pin timing (Daniel, 2026-11-17): its pins are endpoints and
# start points, never a path through, but dearer than a flop's. Each input
# pin is of a class, by macro: an address (the word lines' decode: ce, we
# and re qualify them, so they are timed as the address), or write data.
#   address setup  decode(D) + CCV_NGD_<SRAM|RF>_ADDR_MARGIN
#   data setup     CCV_NGD_<SRAM|RF>_DATA_SETUP
#   rdata launch   mux(W, D) * 100 / CCV_NGD_MACRO_READ_DYN_PCT
#                  + CCV_NGD_<SRAM|RF>_READ_GUARD
# decode(D) and mux(W, D) are measured, not assumed: macro_ref() synthesises
# a static one-hot decode and a static AND-OR read mux and times them as any
# unit is, the fanout term included. The read address is sampled a cycle
# before its data leaves (the 1RW SRAM's two), so it is an endpoint like
# the write address, with the same setup.
# Only the _be register file has a byte mask (Daniel, 2026-11-17), timed
# as write data.
# BIST and repair pins (DA rulings TI-474 to TI-476): BIST's override of
# every functional input (bist_en, a bist_ twin of each) and the spare row's
# mux (rep_row_en, rep_row), on an SRAM the spare column's too (rep_col_en,
# rep_col). They are class "bist": tied off at the block's top wrapper until
# BIST insertion, static in mission mode, and not timed here (macro_contract
# holds every macro to the full set). scan_en (Daniel, 2026-11-28) is class
# "dft", untimed the same way: tied off with them, static in mission mode.
# The rdata launch pays the 2:1 mux it selects (scan injection), measured:
#   rdata launch   ... + scanmux, a 2:1 mux's data input to its output
MACRO_PIN_CLASS = {
    "ccv_common_sram_1rw": {"addr": "addr", "ce": "addr", "we": "addr", "wdata": "data",
                            "bist_en": "bist", "bist_ce": "bist", "bist_we": "bist",
                            "bist_addr": "bist", "bist_wdata": "bist", "rep_row_en": "bist",
                            "rep_row": "bist", "rep_col_en": "bist", "rep_col": "bist",
                            "scan_en": "dft"},
    "ccv_common_rf_1r1w": {"raddr": "addr", "re": "addr", "waddr": "addr", "we": "addr",
                           "wdata": "data",
                           "bist_en": "bist", "bist_re": "bist", "bist_raddr": "bist",
                           "bist_we": "bist", "bist_waddr": "bist", "bist_wdata": "bist",
                           "rep_row_en": "bist", "rep_row": "bist", "scan_en": "dft"},
    "ccv_common_rf_1r1w_be": {"raddr": "addr", "re": "addr", "waddr": "addr", "we": "addr",
                              "wdata": "data", "wmask": "data",
                              "bist_en": "bist", "bist_re": "bist", "bist_raddr": "bist",
                              "bist_we": "bist", "bist_waddr": "bist", "bist_wdata": "bist",
                              "bist_wmask": "bist", "rep_row_en": "bist", "rep_row": "bist",
                              "scan_en": "dft"},
}
# The untimed classes: "bist" (BIST and repair) and "dft" (scan_en, the
# wrapper's scan flops' gate and its rdata injection mux; Daniel,
# 2026-11-28), both tied off at the block's top wrapper (params/bist.json).
UNTIMED = ("bist", "dft")
MACRO_DFT_PINS = ("scan_en",)
MACRO_REPAIR_PINS = ("rep_row_en", "rep_row")
MACRO_COL_REPAIR_PINS = ("rep_col_en", "rep_col")
MACRO_KIND = {"ccv_common_sram_1rw": "SRAM", "ccv_common_rf_1r1w": "RF",
              "ccv_common_rf_1r1w_be": "RF"}


# The selftest's knob controls set a knob here, in place of its parameter.
MACRO_KNOB_SET = {}


def macro_knob(kind, what):
    n = "CCV_NGD_%s_%s" % (kind, what) if kind else "CCV_NGD_%s" % what
    return float(MACRO_KNOB_SET.get(n, cg.param(n)))


def macro_dyn():
    """The static read mux's depth over the dynamic one's."""
    return macro_knob(None, "MACRO_READ_DYN_PCT") / 100.0
MACRO_REF_SV = """
module ngd_ref_dec #(parameter int D = 2, localparam int AW = $clog2(D))
  (input logic [AW-1:0] a, output logic [D-1:0] y);
  always_comb for (int i = 0; i < D; i++) y[i] = a == AW'(i);
endmodule
module ngd_ref_mux2 (input logic a, input logic b, input logic s, output logic y);
  assign y = s ? b : a;
endmodule
module ngd_ref_muxw #(parameter int W = 1, parameter int D = 2, localparam int AW = $clog2(D))
  (input logic [W*D-1:0] d, input logic [AW-1:0] s, output logic [W-1:0] y);
  always_comb begin
    y = '0;
    for (int i = 0; i < D; i++) y |= d[i*W +: W] & {W{s == AW'(i)}};
  end
endmodule
"""
_macro_ref = {}
MACRO_SLICE = 8


def macro_param(c, typ, name):
    """A macro instance's integer parameter `name`, or the macro's default
    where the instance leaves it (None if the macro has no such parameter,
    or its default is another parameter's name, returned as that name)."""
    v = c.get("parameters", {}).get(name)
    if v is not None:
        return int(v, 2) if isinstance(v, str) else int(v)
    src = open(os.path.join(ROOT, "rtl", "macro", typ + ".sv")).read()
    m = re.search(r"parameter\s+int\s+%s\s*=\s*(\w+)" % name, src)
    if not m:
        return None
    return int(m.group(1)) if m.group(1).isdigit() else m.group(1)


def secded_bits(k):
    """SECDED check bits for k data bits (ccv_common_secded_enc's R)."""
    return clog2(k + clog2(k) + 1) + 1


def clog2(v):
    r = 0
    while (1 << r) < v:
        r += 1
    return r


def macro_cells(d):
    """{cell: (macro, W, D, DW, K)} for every hard macro a Yosys JSON
    netlist instantiates: W is its rdata's width, D its parameter, or the
    macro's default where the instance leaves it; DW the logical (data)
    bits of a word and K the data bits of each SECDED code word, an SRAM's
    DATA_W and ECC_K (DA rulings TI-474 to TI-476), a register file's W and
    None (no ECC)."""
    out = {}
    for m in d["modules"].values():
        for cn, c in m.get("cells", {}).items():
            typ = src_name(c["type"])
            if not cg.lint.is_macro(typ):
                continue
            if typ not in MACRO_PIN_CLASS:
                raise SystemExit("check-ngd: hard macro %s has no pin timing (MACRO_PIN_CLASS)"
                                 % typ)
            dp = c.get("parameters", {}).get("D")
            if dp is None:
                src = open(os.path.join(ROOT, "rtl", "macro", typ + ".sv")).read()
                dp = re.search(r"parameter\s+int\s+D\s*=\s*(\d+)", src).group(1)
                depth = int(dp)
            else:
                depth = int(dp, 2) if isinstance(dp, str) else int(dp)
            w = len(c["connections"]["rdata"])
            dw, k = macro_param(c, typ, "DATA_W"), macro_param(c, typ, "ECC_K")
            if dw is None:
                dw, k = w, None
            elif k == "DATA_W":
                k = dw
            out[cn] = (typ, w, depth, dw, k)
    return out


def macro_groups(d):
    """{cell: its BIST_GROUP} for every hard macro a Yosys JSON netlist
    instantiates (MACRO-3; 0, the default, a group of its own)."""
    out = {}
    for m in d["modules"].values():
        for cn, c in m.get("cells", {}).items():
            typ = src_name(c["type"])
            if cg.lint.is_macro(typ):
                g = macro_param(c, typ, "BIST_GROUP")
                out[cn] = g if isinstance(g, int) else 0
    return out


def bist_group_check(where, arrays, limit=None):
    """MACRO-3 (DA rulings TI-474 to TI-476): the macro instances that share
    a BIST broadcast group (BIST_GROUP n > 0) hold at most
    CCV_MACRO_BIST_GROUP_MAX_BYTES of data together, counted on their data
    bits (DATA_W x D / 8, before ECC and the spares). `arrays` is
    [(macro_cells' tuple, group)], one per instance path. Returns
    (groups, failures)."""
    limit = int(cg.param("CCV_MACRO_BIST_GROUP_MAX_BYTES")) if limit is None else limit
    size, n, fails = collections.defaultdict(float), collections.Counter(), []
    for m, g in arrays:
        if g < 0 or g >= 1 << 31:
            fails.append("MACRO-3 %s: a %s with BIST_GROUP %d: a group is 0 (its own) or a "
                         "number above it" % (where, m[0], g))
            continue
        if g == 0:
            continue
        _, dw, d = macro_logical([m])[0]
        size[g] += dw * d / 8.0
        n[g] += 1
    for g in sorted(size):
        if size[g] > limit:
            fails.append("MACRO-3 %s: BIST broadcast group %d, %d instance(s), holds %g bytes "
                         "of data, over the %d one group may (32 KiB logical; DA rulings "
                         "TI-474 to TI-476): split it into groups, which run in parallel"
                         % (where, g, n[g], size[g], limit))
    return len(size), fails


def unit_groups(u):
    """[(macro tuple, group)] for a unit's own macro instances."""
    t = u.t
    return [(m, getattr(t, "groups", {}).get(c, 0))
            for c, m in (getattr(t, "macros", None) or {}).items()]


MACRO_WAIVERS = os.path.join(ROOT, "rtl", "macro-waivers.json")
WAIVER_FIELDS = ("module", "instance", "macro", "W", "D", "why", "by", "date")


def macro_size_limits(kind):
    """(least, most) bytes one instance of a `kind` ("RF" or "SRAM") macro
    may hold, each bound allowed."""
    return (int(cg.param("CCV_MACRO_%s_MIN_BYTES" % kind)),
            int(cg.param("CCV_MACRO_%s_MAX_BYTES" % kind)))


def macro_shape_limits(kind):
    """(widest W, most words D) one instance of a `kind` macro may be, each
    bound allowed (MACRO-1, Daniel, 2026-11-17, set by layout): an SRAM's W
    is CCV_MACRO_SRAM_MAX_DATA_W and its SECDED check bits
    (CCV_MACRO_SRAM_MAX_W), a register file's CCV_MACRO_RF_MAX_W."""
    return (int(cg.param("CCV_MACRO_%s_MAX_W" % kind)),
            int(cg.param("CCV_MACRO_%s_MAX_WORDS" % kind)))


def macro_cost(typ, w, d):
    """(penalty, weight) of one instance (Daniel, 2026-11-17): penalty is
    its power and area per bit over the most efficient instance of its
    type, in percent: 0 at the type's largest legal size,
    CCV_MACRO_SIZE_PENALTY_PCT at its smallest, linear in bytes between,
    continued below the smallest and 0 above the largest. weight is its
    area in SRAM bits at the largest size: W x D x the type's weight
    (CCV_MACRO_AREA_RF_PCT, times CCV_MACRO_AREA_BYTE_EN_PCT with byte
    enables) x (1 + penalty)."""
    lo, hi = macro_size_limits(MACRO_KIND[typ])
    nb = w * d / 8.0
    pen = float(cg.param("CCV_MACRO_SIZE_PENALTY_PCT")) * max(0.0, hi - nb) / (hi - lo)
    k = 1.0
    if MACRO_KIND[typ] == "RF":
        k = float(cg.param("CCV_MACRO_AREA_RF_PCT")) / 100.0
        if typ.endswith("_be"):
            k *= float(cg.param("CCV_MACRO_AREA_BYTE_EN_PCT")) / 100.0
    return pen, w * d * k * (1.0 + pen / 100.0)


def macro_logical(macros):
    """(macro, W, D) per instance, W its logical (data) bits (DA ruling
    TI-476 (2)), from macro_cells' (macro, W, D, DW, K) or a plain
    (macro, W, D)."""
    return [(x[0], x[3] if len(x) > 3 else x[1], x[2]) for x in macros]


def macro_efficiency(macros):
    """The array efficiency of a block (Daniel, 2026-11-17): one number for
    all its hard macros, register files and SRAMs together, the bits they
    hold over what they cost in SRAM bits at the largest legal SRAM
    (macro_cost's weight): 1.0 for arrays all of 32 KiB SRAMs, less for
    smaller ones (0.83 at the smallest SRAM) and for register files (0.33
    at the largest, 0.22 with byte enables). `macros` is [(macro, W, D)],
    one per instance, W its logical bits (macro_logical). Returns
    (instances, bits, efficiency or None)."""
    macros = macro_logical(macros)
    bits = sum(w * d for _, w, d in macros)
    cost = sum(macro_cost(typ, w, d)[1] for typ, w, d in macros)
    return len(macros), bits, (bits / cost if cost else None)


def macro_efficiency_text(macros):
    n, bits, e = macro_efficiency(macros)
    if not n:
        return "arrays: none"
    return "arrays: %d macro(s), %d KiB, efficiency %.3f (a 32 KiB SRAM is 1.0)" % (
        n, bits // 8192, e)


def macro_size(insts, waivers):
    """MACRO-1 (Daniel, 2026-11-17): one register-file instance holds from
    CCV_MACRO_RF_MIN_BYTES to CCV_MACRO_RF_MAX_BYTES (512 B to 8 KiB), one
    SRAM from CCV_MACRO_SRAM_MIN_BYTES to CCV_MACRO_SRAM_MAX_BYTES (4 KiB
    to 32 KiB), W x D / 8 bytes at the parameters a unit gives it, and is
    no wider and no deeper than its kind's shape (macro_shape_limits: an
    SRAM 128 data bits and their SECDED bits, 4096 words; a register file
    256 bits, 1024 words; Daniel, 2026-11-17). Outside
    that, a waiver in rtl/macro-waivers.json names the instance at exactly
    that macro, W and D, with its justification (why) and its author (by,
    the block's architect): a change of size fails again. Daniel approves
    each before the block is complete (approved); one without it is listed
    as awaiting it (Daniel, 2026-11-17). `insts` is [(module, instance, macro, W,
    D)]. Returns (lines, failures): a waiver that excuses nothing, or lacks
    a field, is refused."""
    lines, fails, used = [], [], set()
    for i, x in enumerate(waivers):
        miss = [f for f in WAIVER_FIELDS if not str(x.get(f, "")).strip()]
        if miss:
            fails.append("MACRO-1 waiver %d (%s.%s) lacks %s" % (
                i, x.get("module"), x.get("instance"), ", ".join(miss)))
            used.add(i)
    for x in sorted(set(insts)):
        mod, inst, typ, w, d = x[:5]
        dw, k = (x[5], x[6]) if len(x) > 5 else (w, None)
        kind = MACRO_KIND[typ]
        lo, hi = macro_size_limits(kind)
        mw, md = macro_shape_limits(kind)
        nb = dw * d / 8.0
        why = []
        if len(x) > 5 and kind == "SRAM":
            ok = isinstance(k, int) and k >= 3 and dw % k == 0
            want = dw + (dw // k) * secded_bits(k) if ok else None
            if want != w:
                fails.append(
                    "MACRO-1 %s %s.%s: a %d-bit word is not %d data bits (DATA_W) with "
                    "the SECDED check bits of %s-bit code words (ECC_K)%s: every SRAM holds "
                    "SECDED ECC (DA ruling TI-474 (6)), its check bits in its word" % (
                        typ, mod, inst, w, dw, k,
                        ", %d bits" % want if want else ", which do not divide it"))
                continue
        if not lo <= nb <= hi:
            why.append("%s the %d to %d bytes one %s instance may hold"
                       % ("under" if nb < lo else "over", lo, hi, kind))
        if w > mw:
            why.append("wider than the %d bits one %s word may be" % (mw, kind))
        if d > md:
            why.append("deeper than the %d words one %s instance may hold" % (md, kind))
        if not why:
            continue
        what = "%s %s.%s, %d x %d bits (%g bytes%s), %s" % (
            typ, mod, inst, d, w, nb, ", %d data bits a word" % dw if dw != w else "",
            "; ".join(why))
        hit = [i for i, x in enumerate(waivers)
               if (x.get("module"), x.get("instance"), x.get("macro"), x.get("W"), x.get("D"))
               == (mod, inst, typ, w, d)]
        used |= set(hit)
        good = [i for i in hit if all(str(waivers[i].get(f, "")).strip() for f in WAIVER_FIELDS)]
        if good:
            x = waivers[good[0]]
            lines.append("MACRO-1 waived: %s (by %s; %s)" % (
                what, x["by"], "approved %s" % x["approved"] if str(x.get("approved", "")).strip()
                else "awaiting Daniel's approval, due before the block is complete"))
        else:
            fails.append("MACRO-1 %s: refactor, or waive it with its justification in "
                         "rtl/macro-waivers.json" % what)
    for i, x in enumerate(waivers):
        if i not in used:
            fails.append("MACRO-1 waiver %d (%s.%s, %s %s x %s) excuses nothing: no unit "
                         "instantiates it at that size outside the limits" % (
                             i, x.get("module"), x.get("instance"), x.get("macro"),
                             x.get("D"), x.get("W")))
    return lines, fails


def macro_insts(units):
    """[(module, instance, macro, W, D, DW, K)] for every hard macro the
    units' netlists instantiate, at their parameters (macro_cells)."""
    return [(u.module, cell.lstrip("\\")) + tuple(m) for u in units
            for cell, m in (getattr(u.t, "macros", None) or {}).items()]


def macro_size_selftest(expect, ok, small):
    """MACRO-1's controls: the compliant fixture (an 8 KiB SRAM, a 1 KiB
    register file) passes; the fixture shrunk (a 2 KiB SRAM, a 256-byte
    register file) fails both, and a waiver of each excuses it; the bounds
    themselves pass and one byte past each fails; a waiver of another size,
    one without its why, and one that excuses nothing are refused; each
    shape bound (width, words) passes and one past it fails, alone."""
    lines, fails = macro_size(macro_insts([ok]), [])
    expect(not fails and not lines, "MACRO-1: the compliant fixture failed: %s" % fails)
    si = macro_insts([small])
    _, fails = macro_size(si, [])
    expect(len(fails) == 2 and any("u_sram" in f and "under" in f for f in fails)
           and any("u_rf" in f and "under" in f for f in fails),
           "MACRO-1: a 2 KiB SRAM and a 256-byte register file passed: %s" % fails)
    wv = [{"module": m, "instance": i, "macro": t, "W": w, "D": d, "why": "selftest",
           "by": "TI", "date": "2026-11-17"} for m, i, t, w, d, *_ in sorted(set(si))]
    lines, fails = macro_size(si, wv)
    expect(not fails and len(lines) == 2 and all("awaiting" in l for l in lines),
           "MACRO-1: waivers of the small fixture did not excuse it, or were not listed as "
           "awaiting approval: %s %s" % (lines, fails))
    lines, _ = macro_size(si, [dict(x, approved="DA, 2026-11-17") for x in wv])
    expect(len(lines) == 2 and not any("awaiting" in l for l in lines),
           "MACRO-1: approved waivers still listed as awaiting approval: %s" % lines)
    _, fails = macro_size(si, [dict(wv[0], D=wv[0]["D"] * 2), wv[1]])
    expect(len(fails) == 2, "MACRO-1: a waiver of another size excused an instance: %s" % fails)
    _, fails = macro_size(si, [dict(wv[0], why=" "), wv[1]])
    expect(len(fails) == 2 and any("lacks why" in f for f in fails),
           "MACRO-1: a waiver without its justification was taken: %s" % fails)
    _, fails = macro_size(macro_insts([ok]), wv)
    expect(len(fails) == 2 and all("excuses nothing" in f for f in fails),
           "MACRO-1: waivers that excuse nothing were not refused: %s" % fails)
    # SECDED in every SRAM (DA rulings TI-474 to TI-476): the fixture's
    # SRAM is 120 data bits and 8 check bits; a word that is not DATA_W and
    # its code words' check bits fails, with or without a size waiver; a
    # code word that does not divide DATA_W fails; two (72,64) code words
    # pass. The size counts data bits: a 2048 x 137 SRAM (128 data bits a
    # word) is 32 KiB and passes, the same counted on its 137 bits is over.
    sram = "ccv_common_sram_1rw"
    got = [x for x in macro_insts([ok]) if x[2] == sram]
    expect(len(got) == 1 and got[0][3:] == (128, 512, 120, 120),
           "MACRO-1: the fixture's SRAM is not 512 x 128 bits, 120 of them data in one "
           "code word: %s" % got)
    bad = [("m", "e", sram, 128, 512, 128, 128), ("m", "k", sram, 137, 512, 128, 48),
           ("m", "f", sram, 136, 512, 128, 128)]
    _, fails = macro_size(bad, [])
    expect(len(fails) == 3 and all("SECDED" in f for f in fails),
           "MACRO-1: an SRAM word without its check bits, one whose code words do not "
           "divide its data, and one a check bit short were not all refused: %s" % fails)
    _, fails = macro_size(bad[:1], [{"module": "m", "instance": "e", "macro": sram, "W": 128,
                                     "D": 512, "why": "selftest", "by": "TI",
                                     "date": "2026-11-18"}])
    expect(any("SECDED" in f for f in fails),
           "MACRO-1: a size waiver excused an SRAM without its check bits: %s" % fails)
    good = [("m", "one", sram, 137, 512, 128, 128), ("m", "s64", sram, 72, 4096, 64, 64),
            ("m", "big", sram, 137, 2048, 128, 128)]
    lines, fails = macro_size(good, [])
    expect(not fails and not lines,
           "MACRO-1: SRAMs of one (137,128) code word, (72,64) at 4096 words, and 2048 x "
           "137 (32 KiB of data) failed: %s" % fails)
    _, fails = macro_size([good[2][:5]], [])
    expect(len(fails) == 1 and "over" in fails[0],
           "MACRO-1: 2048 x 137 counted on all its bits did not go over 32 KiB: %s" % fails)
    _, fails = macro_size([("m", "p", sram, 144, 512, 128, 64)], [])
    expect(len(fails) == 1 and "wider" in fails[0] and "SECDED" not in fails[0],
           "MACRO-1: two (72,64) code words, 144 bits, were not held to the 137-bit shape "
           "alone: %s" % fails)
    # The efficiency line (Daniel, 2026-11-17): 0 at the largest, the full
    # penalty at the smallest, half way at the middle, more below, none above.
    full = float(cg.param("CCV_MACRO_SIZE_PENALTY_PCT"))
    for typ in ("ccv_common_sram_1rw", "ccv_common_rf_1r1w"):
        lo, hi = macro_size_limits(MACRO_KIND[typ])
        got = [macro_cost(typ, 8, n)[0] for n in (hi, lo, (lo + hi) // 2, lo // 2, hi * 2)]
        expect(abs(got[0]) < 1e-9 and abs(got[1] - full) < 1e-9 and abs(got[2] - full / 2) < 1e-6
               and got[3] > full and abs(got[4]) < 1e-9,
               "MACRO-1: %s's efficiency penalty at its largest, smallest, middle, half the "
               "smallest and twice the largest: %s" % (typ, got))
    # The types' weights hold at each one's largest size (Daniel, 2026-11-17):
    # an 8 KiB register file is exactly 3 times its bits, 4.5 with byte enables.
    for typ, k in (("ccv_common_rf_1r1w", 3.0), ("ccv_common_rf_1r1w_be", 4.5)):
        n = macro_size_limits("RF")[1] * 8 // 64
        expect(abs(macro_cost(typ, 64, n)[1] - 64 * n * k) < 1e-6,
               "MACRO-1: %s at its largest size weighs %g SRAM bits, not %g times its bits"
               % (typ, macro_cost(typ, 64, n)[1], k))
    # The block metric (Daniel, 2026-11-17): a 32 KiB SRAM is 1.0, an 8 KiB
    # register file 1/3, the smallest SRAM 1/1.2; a mix is bits over cost.
    big, rf8 = ("ccv_common_sram_1rw", 512, 512), ("ccv_common_rf_1r1w", 64, 1024)
    small = ("ccv_common_sram_1rw", 512, 64)
    e = [macro_efficiency(x)[2] for x in ([big, big], [rf8], [small], [big, rf8])]
    want = [1.0, 1 / 3.0, 1 / 1.2, (512 * 512 + 64 * 1024) / (512 * 512 + 3.0 * 64 * 1024)]
    expect(all(abs(x - y) < 1e-9 for x, y in zip(e, want)) and macro_efficiency([])[2] is None,
           "MACRO-1: block array efficiency %s, not %s" % (e, want))
    p_sram, w_sram = macro_cost("ccv_common_sram_1rw", 512, 512)
    p_be, w_be = macro_cost("ccv_common_rf_1r1w_be", 512, 128)
    expect(abs(w_sram - 512 * 512) < 1e-6 and
           abs(w_be - 512 * 128 * 4.5 * (1 + p_be / 100.0)) < 1e-6,
           "MACRO-1: the weights of a largest SRAM (%g) and an 8 KiB _be RF (%g)" % (w_sram, w_be))
    for typ in ("ccv_common_sram_1rw", "ccv_common_rf_1r1w", "ccv_common_rf_1r1w_be"):
        lo, hi = macro_size_limits(MACRO_KIND[typ])
        at = [("m", "u", typ, 64, lo * 8 // 64), ("m", "v", typ, 64, hi * 8 // 64)]
        past = [("m", "u", typ, 8, lo - 1), ("m", "v", typ, 64, hi * 8 // 64 + 1)]
        expect(not macro_size(at, [])[1] and len(macro_size(past, [])[1]) == 2,
               "MACRO-1: %s's bounds (%d, %d bytes) not held exactly: %s %s"
               % (typ, lo, hi, macro_size(at, [])[1], macro_size(past, [])[1]))
    # The shape (Daniel, 2026-11-17, set by layout): an SRAM's word is 128
    # data bits and their SECDED bits, 137, a register file's 256; an SRAM
    # holds at most 4096 words, a register file 1024. Each bound passes,
    # one past it fails, each within the size limits so only the shape
    # speaks; a waiver at exactly that W and D excuses it.
    expect(macro_shape_limits("SRAM") == (137, 4096) and
           macro_shape_limits("RF") == (256, 1024),
           "MACRO-1: the shape limits are %s and %s, not Daniel's (137, 4096) and (256, 1024)"
           % (macro_shape_limits("SRAM"), macro_shape_limits("RF")))
    for typ in ("ccv_common_sram_1rw", "ccv_common_rf_1r1w", "ccv_common_rf_1r1w_be"):
        mw, md = macro_shape_limits(MACRO_KIND[typ])
        lo, hi = macro_size_limits(MACRO_KIND[typ])
        dw = -(-lo * 8 // mw)           # words that make the widest word legal in bytes
        wd = -(-lo * 8 // md)           # bits that make the deepest array legal
        at = [("m", "w", typ, mw, dw), ("m", "d", typ, wd, md)]
        past = [("m", "w", typ, mw + 1, dw), ("m", "d", typ, wd, md + 1)]
        okb = all(lo <= w * d / 8.0 <= hi for _, _, _, w, d in at + past)
        _, fa = macro_size(at, [])
        _, fp = macro_size(past, [])
        expect(okb and not fa and len(fp) == 2 and
               any(".w," in f and "wider" in f and "under" not in f and "over" not in f
                   for f in fp) and
               any(".d," in f and "deeper" in f and "under" not in f and "over" not in f
                   for f in fp),
               "MACRO-1: %s's shape bounds (%d bits, %d words) not held exactly: %s %s"
               % (typ, mw, md, fa, fp))
        wv = [{"module": m, "instance": i, "macro": t, "W": w, "D": d, "why": "selftest",
               "by": "TI", "date": "2026-11-17"} for m, i, t, w, d in past]
        lines, fails = macro_size(past, wv)
        expect(not fails and len(lines) == 2,
               "MACRO-1: waivers of %s's shape did not excuse it: %s %s" % (typ, lines, fails))


def macro_ref(what, w, d):
    """The depth of a static reference circuit, as the gate times a unit:
    "dec", a one-hot decode of $clog2(d) bits to d lines; "mux", a d:1
    AND-OR read mux w bits wide, its select decoded. The mux is synthesised
    MACRO_SLICE bits wide and timed as w bits (Timing's `widen`): its
    select logic is shared by the w bits, so each of its nets drives
    w / MACRO_SLICE copies of every per-bit load. A slice of one bit would
    not do: ABC shares a decoded select only across bits it can see, and
    one bit's mux read 2.5 NGD over the whole 64 x 128 mux, a slice of 4
    or more exactly it (64 x 32, 64 x 128, 128 x 128). The depth is input
    to output, the better of ABC's two maps, as a critical input's is
    (map_and_time); "muxw", the mux synthesised whole, is the selftest's
    check on the slice."""
    if what == "scanmux":
        # The wrapper's scan injection mux (Daniel, 2026-11-28): rdata's
        # data input to its output through one 2:1 mux, the select static
        # (scan_en, tied off), so a bit's own path, whatever W.
        key = ("scanmux", 1, 2)
        if key not in _macro_ref:
            name = "macro_ref/scanmux"
            work = os.path.join(BUILD, name)
            os.makedirs(work, exist_ok=True)
            sv = os.path.join(work, "ref.sv")
            open(sv, "w").write(MACRO_REF_SV)
            work, jf = synth(name, "ngd_ref_mux2", [os.path.relpath(sv, ROOT)])
            t = map_and_time(work, jf, keep=True)
            _macro_ref[key] = min(max(v for (i, o), v in x.io.items() if base(i) == "a")
                                  for x in (t, t._r))
        return _macro_ref[key]
    key = (what, 1 if what == "dec" else w, d)
    if key not in _macro_ref:
        name = "macro_ref/%s_w%d_d%d" % key
        work = os.path.join(BUILD, name)
        os.makedirs(work, exist_ok=True)
        sv = os.path.join(work, "ref.sv")
        open(sv, "w").write(MACRO_REF_SV)
        k = min(w, MACRO_SLICE) if what == "mux" else w
        params = {"D": d} if what == "dec" else {"D": d, "W": k}
        top = "ngd_ref_dec" if what == "dec" else "ngd_ref_muxw"
        work, jf = synth(name, top, [os.path.relpath(sv, ROOT)], params=params)
        t = map_and_time(work, jf, keep=True,
                         widen=("s", w / k) if what == "mux" and w > k else None)
        _macro_ref[key] = min(max(x.io.values()) for x in (t, t._r))
    return _macro_ref[key]


def macro_timing(typ, w, d):
    """A macro's pin times: ({pin class: its setup}, its rdata's launch)."""
    k = MACRO_KIND[typ]
    return ({"addr": macro_ref("dec", 1, d) + macro_knob(k, "ADDR_MARGIN"),
             "data": macro_knob(k, "DATA_SETUP")},
            macro_ref("mux", w, d) / macro_dyn() + macro_knob(k, "READ_GUARD")
            + macro_ref("scanmux", 1, 2))


def macro_pin_times(t):
    """{cut name: (its setup, or its launch for an output pin; how it was
    set)} for a unit's macro pins (Daniel, 2026-11-17)."""
    out = {}
    for nm, (cell, typ, pin, dr) in t.cut.items():
        if cell not in t.macros or is_clock(pin):
            continue
        mac, w, d = t.macros[cell][:3]
        setup, launch = macro_timing(mac, w, d)
        k = MACRO_KIND[mac]
        if dr != "input":
            out[nm] = (launch, "launches at %.1f NGD (a %d-word %d-bit read mux, %.1f static, / %g + %g "
                       "guard + %.1f scan mux)" % (launch, d, w, macro_ref("mux", w, d), macro_dyn(),
                          macro_knob(k, "READ_GUARD"), macro_ref("scanmux", 1, 2)))
            continue
        cls = MACRO_PIN_CLASS[mac].get(pin)
        if cls is None:
            raise SystemExit("check-ngd: %s pin %s has no timing class (MACRO_PIN_CLASS)"
                             % (mac, pin))
        if cls in UNTIMED:
            continue      # tied off in mission mode; BIST or scan insertion times it
        why = ("one-hot decode of %d words %.1f + %g margin" % (d, macro_ref("dec", 1, d),
                                                                macro_knob(k, "ADDR_MARGIN"))
               if cls == "addr" else "%s data setup" % k)
        out[nm] = (setup[cls], "sets up %.1f NGD before the edge (%s)" % (setup[cls], why))
    return out


def macro_findings(u, budgets):
    """NGD-8: a hard macro's pins are endpoints and start points, never a
    path through (AR's register rev 344), and dearer than a flop's (Daniel,
    2026-11-17): an input pin must arrive its setup before the edge, at
    CCV_NGD_BUDGET less it, and read data launches late, at its clock to
    out (macro_pin_times()). Cut out, an input pin is an output of the
    netlist and an output pin an input, so the depths are those Timing
    already has: flops to the pin (ro), an input to it (io, at the input's
    arrival), a macro output to it (io, from that macro's launch); from a
    macro output, at its launch, to the flops (ir) and to an output (io,
    against its required time). Keyed by the macro pin."""
    budgets = budgets.bound(u.module, unit_params(u))
    t, mod, out = u.t, u.module, []
    pins_in, pins_out = macro_pins(t)
    if not pins_in and not pins_out:
        return out
    times = macro_pin_times(t)
    where = "%s (unit %s)" % (mod, u.name)
    for p, nm in sorted(pins_in.items()):
        if p not in times:
            continue      # a BIST or repair pin (class "bist"), untimed
        setup, how = times[p]
        worst = (t.ro.get(p, NEG), "its flops")
        for (i, o), d in t.io.items():
            if o != p or is_clock(i) or (i in t.cut and i not in pins_out) or \
                    budgets.strap(mod, i):
                continue
            a = times[i][0] if i in pins_out else budgets.arrival(mod, i)
            what = ("macro output %s, launched at %.1f," % (pins_out[i], a)) if i in pins_out \
                else "input %s, arriving at %g," % (i, a)
            worst = max(worst, (a + d, what))
        if worst[0] > STAGE - setup + EPS:
            out.append(("NGD-8 %s" % nm, "NGD-8 %s: macro input %s, an endpoint that %s, is "
                        "reached from %s at %.1f NGD, over the %.1f the stage leaves it"
                        % (where, nm, how, worst[1], worst[0], STAGE - setup)))
    for q, nm in sorted(pins_out.items()):
        launch, how = times[q]
        if launch + t.ir.get(q, NEG) > STAGE + EPS:
            out.append(("NGD-8 %s" % nm, "NGD-8 %s: macro output %s, which %s, reaches a flop "
                        "at %.1f NGD, over the %g stage" % (where, nm, how,
                                                            launch + t.ir[q], STAGE)))
        for (i, o), d in sorted(t.io.items()):
            if i != q or o in t.cut or budgets.observation(mod, o):
                continue
            req = budgets.required(mod, o)
            if launch + d > req + EPS:
                out.append(("NGD-8 %s>%s" % (nm, o), "NGD-8 %s: macro output %s, which %s, "
                            "reaches output %s at %.1f NGD, required at %g"
                            % (where, nm, how, o, launch + d, req)))
    return out


def finding_value(u, budgets, key):
    """The depth a finding reads, for the fanout ratchet's caps: NGD-1's flop
    to flop, NGD-2's output ready time, NGD-3's arrival plus logic, NGD-6's
    input to output, NGD-7's reach from the register; None for NGD-5, which
    has no depth to cap (a path straight through is refused at any depth)."""
    budgets = budgets.bound(u.module, unit_params(u))
    t, kind, _, rest = u.t, key[:5], key[5:6], key[6:]
    if kind == "NGD-1":
        return t.rr
    if kind == "NGD-2":
        return t.ro.get(rest)
    if kind == "NGD-3":
        return budgets.arrival(u.module, rest) + t.ir[rest] if rest in t.ir else None
    if kind == "NGD-6":
        i, o = rest.split(">", 1)
        return t.io.get((i, o))
    if kind == "NGD-8":
        # A macro output to a flop: its launch plus the logic to the flop. A
        # pin to a pin or an output has no capped form (None).
        if ">" in rest:
            return None
        pins_in, pins_out = macro_pins(t)
        times = macro_pin_times(t)
        for q, nm in pins_out.items():
            if nm == rest and q in t.ir and q in times:
                return times[q][0] + t.ir[q]
        return None
    if kind == "NGD-7":
        w = shared_worst(u, budgets).get(rest)
        return w[4] if w else None
    return None


def shared_flops(u, budgets):
    """NGD-7 (Daniel, 2026-10-19): a register that drives an output is held,
    on every path it starts, to that output's required time: to the module's
    own flops as to any output. A flop on a critical path out and on one in
    is pulled two ways at placement. Where a register drives several
    outputs, the strictest holds; a path to an output over that output's own
    required time is NGD-2's. The remedy is a copy of the register, one
    for the output and one for the paths inside, each declared (* keep *).
    Keyed by register."""
    return [("NGD-7 %s" % reg, "NGD-7 %s (unit %s): register %s drives output %s, required at "
             "%g, and reaches %s %.1f NGD away: copy the register, one copy for the output and "
             "one for the rest, each (* keep *)" % (u.module, u.name, reg, port, lim, what, d))
            for reg, (_, q, port, lim, d, what) in sorted(shared_worst(u, budgets).items())]


def shared_worst(u, budgets):
    """NGD-7's worst path per register: {register: (excess, q, port, required,
    depth, what)}."""
    budgets = budgets.bound(u.module, unit_params(u))
    t, mod, worst = u.t, u.module, {}
    for q, outs in t.q_out.items():
        defs = {p: budgets.required(mod, p) for p in outs
                if p not in t.cut and not budgets.observation(mod, p)}
        if not defs:
            continue
        port = min(defs, key=lambda p: (defs[p], p))
        # An output over its own required time is NGD-2's, not counted here.
        ends = [(t.q_flop.get(q, NEG), "a flop")] + [
            (d, "output %s" % p) for p, d in outs.items()
            if p in t.cut or p in defs and d <= defs[p] + EPS]
        d, what = max(ends)
        reg = t.regname.get(q, base(q))
        if d > defs[port] + EPS and d - defs[port] > worst.get(reg, (NEG,))[0]:
            worst[reg] = (d - defs[port], q, port, defs[port], d, what)
    return worst


def report(u, verbose=False):
    t = u.t
    ro = max([v for k, v in t.ro.items() if k not in t.cut] + [0.0])
    ir = max([v for k, v in t.ir.items() if k not in t.cut] + [0.0])
    io = max([v for (i, o), v in t.io.items() if i not in t.cut and o not in t.cut] + [0.0])
    print("  unit %-16s %-14s flop-flop %5.1f  in-flop %5.1f  flop-out %5.1f  in-out %5.1f"
          % (u.name, u.module, max(t.rr, 0.0), ir, ro, io))
    # The depths above carry the fanout term (RA-33, enforced since DA,
    # 2026-11-04); report-only, what the same paths read without it.
    p_ro = max([v for k, v in t.p_ro.items() if k not in t.cut] + [0.0])
    if max(t.rr, ir, ro, 0.0) > max(t.p_rr, t.p_ir, p_ro, 0.0) + EPS:
        print("    without the fanout term flop-flop %5.1f  in-flop %5.1f  flop-out %5.1f;"
              " widest net %d loads" % (max(t.p_rr, 0.0), max(t.p_ir, 0.0), p_ro, t.fanout_max))
    if verbose:
        for o in t.outs:
            if o not in t.cut:
                print("    out %-28s from flops %5.1f" % (o, max(t.ro[o], 0.0)))
        for i in t.ins:
            if i not in t.cut:
                print("    in  %-28s to flops   %5.1f" % (i, max(t.ir[i], 0.0)))
        for (i, o), v in sorted(t.io.items()):
            if i not in t.cut and o not in t.cut:
                print("    thru %s -> %s %5.1f" % (i, o, v))


# == The policy ================================================================

def load(path, key, default):
    """check-cg's load: rtl/<name> is every block's waivers/<name> merged."""
    if os.path.dirname(os.path.abspath(path)) == os.path.join(ROOT, "rtl") and \
            os.path.basename(path) in cg.budget.FILES:
        return cg.budget.load(os.path.basename(path), key, default)
    return json.load(open(path)).get(key, default) if os.path.exists(path) else default


# Daniel, 2026-11-24 (DA tab rev 134): until block-level assembly gives
# bottom-up budgets, an OOE path already on the ratchet may rise up to 30
# NGD where needed to move forward; new paths and non-OOE paths keep 25, and
# every cap falls again once assembly rebalances them. So an OOE module's
# fanout cap may sit above its baseline, up to OOE_RISE_CAP, never past it.
OOE_RISE_CAP = 30.0


# The Yosys 0.71 / read_slang switch (Daniel, 2026-12-07, in session: the
# caps and budgets re-baselined to the new flow, a one-time exception to
# "only falls"): its mapping put paths that met the stage, or their caps,
# under Yosys 0.33's read_verilog over them by up to about one NGD. Each
# stands here, keyed as its finding is and capped at its 0.71 depth (the
# depth printed plus 0.05, its rounding); rtl/ngd-ratchet.json's "flow"
# holds the caps, which may only fall, and an entry that meets the rule must
# go. One takes precedence over an interim or a fanout cap on the same key,
# which the switch removed from those lists. Never add to this without a DA
# ruling.
FLOW_BASELINE = {
    "ccv_common_cr_dst": {"NGD-3 rel_n": 25.15},
    "ccv_common_err": {"NGD-1": 25.75},
    "dcu_bctl": {"NGD-1": 26.81, "NGD-7 sv_q_cc04h": 20.15},
    "dcu_bstd": {"NGD-3 fi_cc04h": 25.95},
    "dcu_fix": {"NGD-3 fxg_cc04h": 25.25, "NGD-3 sa_cc04h": 25.45},
    "dcu_rarb": {"NGD-3 aage_cc05h": 25.35, "NGD-3 alate_cc05h": 25.65, "NGD-3 aslot_cc05h": 25.65, "NGD-3 av_cc05h": 25.95},
    "miu_a2": {"NGD-3 fmb_cm06h": 25.05, "NGD-3 l6_cm06h": 25.55, "NGD-3 ppa_cm06h": 25.35},
    "miu_agu8": {"NGD-3 sh1_cm05h": 25.15, "NGD-3 sh2_cm05h": 25.15},
    "miu_out": {"NGD-3 rd_cm13h": 25.95},
    "miu_pair": {"NGD-3 mqa_cm02h": 25.75},
    "ooe_decq": {"NGD-3 deq_t_cq01h": 25.65},
    "ooe_freelist": {"NGD-3 free_sec_cq01h": 25.85},
    "ooe_go": {"NGD-2 take_cq02h": 21.3, "NGD-2 wb_cq02h": 25.65, "NGD-3 pl_cq02h": 27.75, "NGD-3 ret_cq01h": 25.25, "NGD-3 run_cq01h": 25.25, "NGD-3 unmet_g_cq01h": 25.6},  # take, unmet_g: OA-660
    "ooe_rendep": {"NGD-3 psn_cq01h": 29.15},
    "ooe_rob_w": {"NGD-3 al_n_cq02h": 26.65, "NGD-7 br_cq02h": 22.15, "NGD-7 cmp_q_cq02h": 22.15, "NGD-7 rsv_cq02h": 22.85},
    "ooe_rs": {"NGD-3 grp_dep_cq01h": 25.85, "NGD-7 dep2_cq02h": 13.55},
    "ooe_sched": {"NGD-1": 27.15, "NGD-3 cidx_cq03h": 28.1, "NGD-3 res_cq03h": 30.65, "NGD-3 siss_cq03h": 29.1, "NGD-3 vel_cq03h": 28.75},  # cidx, siss: DA 2026-12-26 (OI-509)
    "rau_admit": {"NGD-3 dead_ca01h": 27.65},
}

def ooe_module(mod):
    return mod.startswith("ooe_") or mod == "ccv_ooe"


def policy(units, budgets, ratchet, modules, baseline=RATCHET_BASELINE, fan=None,
           fan_base=None, may_rise=ooe_module, macro=None, macro_base=None,
           interim=None, interim_base=None, flow=None, flow_base=None, all_modules=None):
    """Findings excused by the ratchet; a ratchet entry that is no longer a
    finding, or was never in the baseline, refused; a design module no unit
    measures, refused. `fan` ({module: {key: cap}}, the ratchet's "fanout")
    excuses a finding the fanout term made, up to its cap, which must be in
    `fan_base` and no higher than it. Returns the failures."""
    fan, fan_base = fan or {}, fan_base or {}
    macro = macro or {}
    macro_base = MACRO_BASELINE if macro_base is None else macro_base
    macro_val = {}
    interim = interim or {}
    interim_base = INTERIM_BASELINE if interim_base is None else interim_base
    interim_val = {}
    flow = flow or {}
    flow_base = FLOW_BASELINE if flow_base is None else flow_base
    flow_val = {}
    # NGD-4's "a design module" reads every one: a block-filtered run's
    # modules are its own block's, and every budget file stays checked.
    fails = list(budgets.check(units, modules if all_modules is None else all_modules))
    found = collections.defaultdict(set)
    parents = parented(units, modules)
    for u in units:
        for key, msg in findings(u, budgets, parents):
            found[u.module].add(key)
            if key in ratchet.get(u.module, []):
                continue
            if key in flow.get(u.module, {}):
                # The worst over the module's units, as an interim cap's.
                v = finding_value(u, budgets, key)
                w = flow_val.get((u.module, key), 0.0)
                flow_val[(u.module, key)] = None if v is None or w is None else max(v, w)
                continue      # held to its cap by capped_ratchet below
            if key in interim.get(u.module, {}):
                # The worst over the module's units (ooe_rob_w has four).
                v = finding_value(u, budgets, key)
                w = interim_val.get((u.module, key), 0.0)
                interim_val[(u.module, key)] = None if v is None or w is None else max(v, w)
                continue      # held to its cap by capped_ratchet below
            if key in macro.get(u.module, {}):
                macro_val[(u.module, key)] = finding_value(u, budgets, key)
                continue      # held to its cap by capped_ratchet below
            cap = fan.get(u.module, {}).get(key)
            v = finding_value(u, budgets, key)
            if cap is None:
                fails.append(msg)
            elif v is None or v > cap + EPS:
                fails.append("%s; its fanout ratchet cap is %g (RA-33): a capped path may only "
                             "get shorter" % (msg, cap))
    for mod, caps in sorted(fan.items()):
        for k, cap in sorted(caps.items()):
            b = fan_base.get(mod, {}).get(k)
            if b is None:
                fails.append("fanout ratchet: %s %s was not over the stage when the fanout term "
                             "was enforced (%s); the list only shrinks"
                             % (mod, k, os.path.relpath(FANOUT_BASELINE, ROOT)))
            elif cap > b + EPS and not (may_rise(mod) and cap <= OOE_RISE_CAP + EPS):
                fails.append("fanout ratchet: %s %s capped at %g, above its baseline %g; a cap "
                             "only falls%s" % (mod, k, cap, b,
                                               " (an OOE path may rise to %g until block "
                                               "assembly, DA rev 134)" % OOE_RISE_CAP
                                               if may_rise(mod) else ""))
            elif k not in found.get(mod, set()) and any(u.module == mod for u in units):
                fails.append("fanout ratchet: %s %s now meets the rule: remove it from %s"
                             % (mod, k, os.path.relpath(RATCHET, ROOT)))
    measured = {m: found.get(m, set()) for m in macro if any(u.module == m for u in units)}
    fails += capped_ratchet("macro", macro, macro_base, measured, macro_val,
                            os.path.relpath(RATCHET, ROOT))
    measured = {m: found.get(m, set()) for m in interim if any(u.module == m for u in units)}
    fails += capped_ratchet("interim", interim, interim_base, measured, interim_val,
                            os.path.relpath(RATCHET, ROOT))
    measured = {m: found.get(m, set()) for m in flow if any(u.module == m for u in units)}
    fails += capped_ratchet("flow", flow, flow_base, measured, flow_val,
                            os.path.relpath(RATCHET, ROOT))
    for mod, keys in sorted(ratchet.items()):
        for k in keys:
            if (mod, k) not in baseline:
                fails.append("ratchet: %s %s was not on the list when the rule was made; the "
                             "list only shrinks" % (mod, k))
            elif k not in found.get(mod, set()) and any(u.module == mod for u in units):
                fails.append("ratchet: %s %s now meets the rule: remove it from %s"
                             % (mod, k, os.path.relpath(RATCHET, ROOT)))
    have = {u.module for u in units}
    for mod in sorted(modules):
        if mod not in have:
            fails.append("%s (%s) has no timing unit (test/**/cg-units.json or ngd-units.json)"
                         % (mod, modules[mod]))
    return fails


def is_clock(pin):
    """A clock pin by its name (CCV-L20): its net is the clock tree's, not
    logic's."""
    return pin == "clk" or pin.endswith("_clk") or pin == "gclk"


src_name = cg.src_name


def time_level(tag, st, mn, kids, lib=LIB):
    """One level of a structural read (cg.Structure) mapped and timed alone:
    its children `kids` black boxes (those read whole made so with Yosys's
    `blackbox` before synthesis; leaves read -lib are already), its inner
    helpers flattened into it as its own logic. Nothing of a child is
    synthesised (Daniel, 2026-11-06)."""
    # Its inner helpers (and theirs) read whole, flattened into it; every
    # other child a shell (cg.Structure.level_cmds).
    inner, todo = set(), [t for _, t in st.cells(mn) if t not in kids]
    while todo:
        t = todo.pop()
        if src_name(t) not in inner:
            inner.add(src_name(t))
            todo += [u for _, u in st.cells(t)]
    cmds = st.level_cmds(mn, inner) + ["chformal -remove"] + cg.KEEP_FLOPS + [
        cg.SYNTH % src_name(mn)]
    sub = os.path.join(BUILD, "h_" + tag, re.sub(r"\W", "_", mn)[:80] + "_" +
                       cg.hashlib.sha1(mn.encode()).hexdigest()[:8])
    os.makedirs(sub, exist_ok=True)
    jf = os.path.join(sub, "one.json")
    r = cg.yosys_json(cmds, jf)
    if r.returncode:
        raise SystemExit("check-ngd: %s, level %s: yosys failed:\n%s"
                         % (tag, src_name(mn), (r.stdout + r.stderr)[-2000:]))
    # Its children's cells by the structure's names for them ($paramod\...),
    # as the read named each instance's derived module.
    d = json.load(open(jf))
    own = st.mods[mn].get("cells", {})
    for cn, c in d["modules"][src_name(mn)].get("cells", {}).items():
        sc = own.get(cn)
        if sc is not None and src_name(sc["type"]) == c["type"].lstrip("\\"):
            c["type"] = sc["type"]
    with open(jf, "w") as f:
        json.dump(d, f)
    TIMED_ALONE.append(mn)
    t = map_and_time(sub, jf, set(kids) | st.lib, lib, keep=True)
    # Timed: the Timing holds all that is read of it (DA, 2026-11-09).
    cg.clean_unit_build(sub)
    return t


# Every level time_level() synthesised, in order: the selftest's record that
# a child is never one of them.
TIMED_ALONE = []


def level_kids(st, mn, budgets):
    """A level's children that are cut out: every design child but an inner
    helper, which is its parent's logic."""
    return {t for _, t in st.cells(mn) if not budgets.is_inner(src_name(t))}


def converge(name, top, files, bbs, budgets, lib=LIB, params=None, defines=(), unit=None,
             st=None, start=None, timings=None):
    """A hierarchy from its budget files, as a sum of parts (Daniel,
    2026-11-06): the hierarchy is read structurally (cg.Structure: front end,
    hierarchy and proc, nothing synthesised), and each module in it that
    instantiates others (the hardening wrapper aside, which is nets and
    repeaters) is mapped alone, its children black boxes, never synthesised
    (time_level), its inner helpers flattened into it. A child's output
    starts at its required time, a child's input must be reached by its
    arrival; the module's own ports take its budgets, or, for a block top,
    the boundary's: inputs arriving at 0, straight from the interface
    module's flop in its wrapper (AR's rev 285 (5)); its outputs, straight
    from a flop, and its inputs, straight into one, are block_check's
    boundary rule. So every connection must converge, and a path that
    touches none of the module's own flops must be a wire (NGD-5: glue
    between children is a third segment on a flop-to-flop path).

    The level's nets carry the fanout term (RA-33) for the pins on the
    parent's net only: each cut child input, output port, own gate input and
    own flop D on it. A child's unit counts the loads inside the child on its
    port's net, its output port as one; the level does not count those, and
    the child does not count the parent's pins, so no load counts twice. A
    wire (no logic, p_io 0) from a child's output, an own input or an own
    flop converges only when its start plus that term (io) is within each
    receiver's arrival; a path through the level's logic to a flop or from
    one (ir, ro) carries the term on every net it crosses.

    For a block, every level from `start` (default the read's top) in `st`
    (default a read of `top`), the block's own top level timed even with no
    children, and findings are messages; each level's timing lands in
    `timings`. For a unit (`unit`, its name), the top level only, its
    children's connections alone (its own ports are its flattened findings'),
    as (key, message) for the ratchet. A path from a port of the module's to
    a port of its own is its unit's NGD-5, or a wire, which carries its
    driver's time to its receiver."""
    if st is None:
        st = cg.Structure("h_" + name, top, files, bbs, params, defines,
                          keep=sorted(budgets.inner), build=BUILD)
    start = start or st.top
    out = []
    for mn in st.reachable(start):
        if mn in st.leaf or src_name(mn).endswith("_w") or budgets.is_inner(src_name(mn)):
            continue
        if unit and mn != start:
            continue
        kids = level_kids(st, mn, budgets)
        edge = mn == start and not unit
        if not kids and not edge:
            continue
        own = src_name(mn)
        ownp = dict(st.key(mn)[2])
        t = time_level(name, st, mn, kids, lib)
        if timings is not None:
            timings[mn] = t

        def pin(p):
            """(module, pin, name) of a cut child's pin; None for the ICG's
            or a clock's."""
            cell, typ, pn, _ = t.cut[p]
            if typ in st.lib or is_clock(pn):
                return None
            # The child's budgets at the instance's parameters (RI-86, TI-702).
            return src_name(typ), pn, "%s.%s" % (cell, pn), inst_params(st, mn, cell, typ)

        def start_(p):
            if p in t.cut:
                c = pin(p)
                return (budgets.required(c[0], c[1], c[3]), c[2], True) if c else \
                    (None, None, True)
            if is_clock(p) or budgets.strap(own, p):
                return None, None, False      # a strap launches nothing (Daniel, 2026-12-19)
            return (0.0 if edge else budgets.arrival(own, p, ownp)), p, False

        def end(p):
            if p in t.cut:
                c = pin(p)
                if c and budgets.strap(c[0], c[1]):
                    return None, None, True   # a child's strap: tied, strap_ties() holds it
                return (budgets.arrival(c[0], c[1], c[3]), c[2], True) if c else \
                    (None, None, True)
            if edge:
                return None, p, False      # the boundary rule: straight from a flop
            return budgets.required(own, p, ownp), p, False

        if unit:
            where = "%s (unit %s)" % (own, unit)
        else:
            where = "block %s, in %s" % (name, own)
        if t.rr > STAGE + EPS and not unit:
            out.append(("NGD-1", "%s: flop to flop %.1f NGD, over the %g stage"
                        % (where, t.rr, STAGE)))
        for p in t.ins:
            a, nm, kid = start_(p)
            if (kid or not unit) and a is not None and t.ir[p] > NEG and a + t.ir[p] > STAGE + EPS:
                out.append(("budgets %s>flops" % nm, "%s: %s, starting at %g, reaches a flop at "
                            "%.1f, over the %g stage" % (where, nm, a, a + t.ir[p], STAGE)))
        for p in t.outs:
            r, nm, kid = end(p)
            if (kid or not unit) and r is not None and t.ro[p] > r + EPS:
                out.append(("budgets flops>%s" % nm, "%s: %s, required at %g, is reached from "
                            "a flop at %.1f" % (where, nm, r, t.ro[p])))
        out += [(k, "%s: %s" % (where, m)) for k, m in strap_ties(st, mn, budgets)]
        for (p, q), dl in sorted(t.io.items()):
            (a, na, ka), (r, nr, kr) = start_(p), end(q)
            if not (ka or kr) or na is None or (kr and nr is None) or is_clock(p):
                continue
            lg = t.p_io[(p, q)]
            if lg > EPS:
                out.append(("NGD-5 %s>%s" % (na, nr), "NGD-5 %s: %.1f NGD of logic from %s to %s, "
                            "a path that touches none of its flops" % (where, lg, na, nr)))
            elif a is not None and r is not None and a + dl > r + EPS:
                n, _ = t.port_fan.get(p, (0, 0.0))
                fan = (", plus %.1f NGD of fanout term for the %d loads on the parent's net"
                       % (dl, n)) if dl > EPS else ""
                out.append(("budgets %s>%s" % (na, nr), "%s: budgets do not converge: %s, "
                            "starting at %g%s, reaches %s, required at %g"
                            % (where, na, a, fan, nr, r)))
    return out


def strap_ties(st, mn, budgets):
    """Each strap of each child of level `mn` (Daniel, 2026-12-19) tied by a
    wire to a constant, or to a strap of `mn`'s own: no logic, no flop and
    no other port, so it launches nothing and one unit stands for every
    value. [(key, message)]."""
    m = st.mods[mn]
    own = src_name(mn)
    mine = set()
    for p in budgets.straps(own):
        mine.update(b for b in m.get("ports", {}).get(p, {}).get("bits", ())
                    if isinstance(b, int))
    # A named wire (assign w = 3'd5; assign w = pid;) reads as a $buf: a
    # wire, followed back to its source. Nothing else is: any other cell is
    # logic, and is refused.
    wire = {}
    for c in m.get("cells", {}).values():
        if c["type"] == "$buf":
            wire.update(zip(c["connections"]["Y"], c["connections"]["A"]))

    def source(b):
        hop = set()
        while isinstance(b, int) and b in wire and b not in hop:
            hop.add(b)
            b = wire[b]
        return b
    out = []
    for cn, c in sorted(m.get("cells", {}).items()):
        typ = c["type"]
        if typ not in st.mods or typ in st.lib:
            continue
        kid, inst = src_name(typ), cn.lstrip("\\")
        for sp in sorted(budgets.straps(kid)):
            if STRAP_SEEN is not None:
                STRAP_SEEN.add((kid, sp))
            bits = c.get("connections", {}).get(sp)
            if not bits:
                out.append(("strap %s.%s" % (inst, sp), "strap %s of instance %s (%s) is not "
                            "connected: tie it to a constant" % (sp, inst, kid)))
                continue
            bits = [source(b) for b in bits]
            bad = [i for i, b in enumerate(bits)
                   if not (b in ("0", "1") or isinstance(b, int) and b in mine)]
            if bad:
                out.append(("strap %s.%s" % (inst, sp), "strap %s of instance %s (%s) is "
                            "driven by logic, not tied (bit%s %s): a strap is a constant or "
                            "its parent's own strap, by a wire" % (
                                sp, inst, kid, "s" if len(bad) > 1 else "",
                                ",".join(map(str, bad[:8])))))
    return out


# The straps strap_ties() has checked at an instance, as (module, port), while
# main_check reads the assembled blocks; None when nothing records.
STRAP_SEEN = None


def strap_cover(budgets, modules, assembled, seen, block_of=None):
    """Every declared strap proved tied in an assembled block (Daniel,
    2026-12-19: "it isn't obvious from inside the module that an input will
    be tied. We need to validate that once top level construction is
    done"). A module's unit sees only its own side of the port, so its
    declaration is a claim until a block read (block_check, its converge
    and strap_ties) has checked an instance of it. `seen` is what the block
    reads checked; `assembled` the blocks main_check read. A strap no
    assembled block checked fails once its block is assembled (a common
    module's, once every block is); before, it is listed as pending.
    (lines, failures)."""
    if block_of is None:
        _, by_letter = cg.lint.load_blocks()
        names = {b["name"] for b in by_letter.values()}
        block_of = lambda m: cg.lint.classify(m, names).block
        every = names
    else:
        every = None
    proven, pending, fails = 0, [], []
    for m, p in sorted(k for k in budgets.e if budgets.strap(*k)):
        if m not in modules:
            continue
        if (m, p) in seen:
            proven += 1
            continue
        b = block_of(m)
        if b is None and (every is None or not set(every) <= set(assembled)):
            pending.append("%s.%s (a common module, until every block is assembled)" % (m, p))
        elif b is not None and b not in assembled:
            pending.append("%s.%s (until ccv_%s is assembled)" % (m, p, b))
        else:
            fails.append(
                "NGD-4 strap %s.%s: %s, and no instance in it ties this strap. A module's "
                "unit cannot see who drives its input: a strap is held a constant only "
                "where an assembled block proves the tie (strap_ties); instantiate %s "
                "with the strap tied, or keep it a parameter" % (
                    m, p, "block ccv_%s is assembled" % b if b else "every block is assembled",
                    m))
    lines = ["straps (Daniel, 2026-12-19): %d proven tied in an assembled block, %d pending "
             "their block's assembly%s" % (proven, len(pending),
                                            ": " + ", ".join(pending) if pending else "")]
    return lines, fails


def block_straps(name, want, budgets):
    """A block's own ports are rtl/top's to tie, and rtl/top ties none: a
    strap declared on one has nothing to prove its tie (block_check (g))."""
    return ["block %s: %s.%s is declared a strap, but a block's own port is tied by "
            "rtl/top, which ties none: a strap is a port of a module inside the block"
            % (name, want, p) for p in sorted(budgets.straps(want))]


def ngd_keyed(units):
    """[(unit, cg.unit_key)] for every measured timing unit."""
    return [(u, cg.unit_key(u.spec, u.t.key_info)) for u in units
            if u.t is not None and getattr(u, "jf", None)]


def rtl_ends(name, root=ROOT):
    """Block type `name`'s channel ends as (channel without ccv_, role, flopped):
    role "src" for a sending end, "dst" for a receiving one; flopped when
    params/links.json does not name the end no_flop, so the wrapper's
    repeater holds its boundary flop."""
    spec = importlib.util.spec_from_file_location(
        "ccv_links", os.path.join(root, "tools", "ccv_links.py"))
    lk = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(lk)
    ends, sd = lk.schema_ends(root)
    nf = lk.no_flop(sorted(ends), ends, None, root)
    out = []
    for ch in sorted(ends.get(name, ())):
        s, d = sd[ch]
        for role, b in (("src", s), ("dst", d)):
            if b == name:
                out.append((ch, role, (name, ch) not in nf))
    return out


def into_flop(t, port):
    """An input's depth into its flops for the boundary rule: its timed
    depth, or, where a one-cell capture takes every bit (captures(): the
    flop's own reset AND with the flopped reset, or its enable mux under an
    own-flop enable; AR's rev 326, re:RI-22 (3)), only its own net's fanout
    term for the pins it drives. Any other gate on a bit is logic, held as
    such."""
    v = t.ir.get(port, NEG)
    n = getattr(t, "capture", {}).get(port)
    if n is None:
        return v
    k, c = 0, 4
    while c < n:
        c, k = c * 4, k + 1
    return min(v, k * delay(LIB, "INV", "A"))


def rtl_port_budget(name, root=ROOT):
    """Block type `name`'s zero-cycle receiving ends of the second kind
    (params/links.json no_flop_port_budget; AR's rev 326): channel names
    without ccv_, held to the block's input budget, not straight in."""
    spec = importlib.util.spec_from_file_location(
        "ccv_links", os.path.join(root, "tools", "ccv_links.py"))
    lk = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(lk)
    ends, _ = lk.schema_ends(root)
    return {c for b, c in lk.no_flop_port_budget(sorted(ends), ends, None, root) if b == name}


def rtl_credit_budget(name, root=ROOT):
    """Block type `name`'s no-flop sending ends whose credit input alone is
    held to the block's input budget for it, not straight into a flop
    (params/links.json no_flop_port_budget, "port": "credit"; AR 442 (1),
    AR 487): channel names without ccv_."""
    spec = importlib.util.spec_from_file_location(
        "ccv_links", os.path.join(root, "tools", "ccv_links.py"))
    lk = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(lk)
    ends, _ = lk.schema_ends(root)
    return {c for b, c in lk.no_flop_credit_budget(sorted(ends), ends, None, root) if b == name}


def rtl_send_budget(name, root=ROOT):
    """Block type `name`'s no-flop sending ends of a second-kind link that
    carry a budget (AR 630, amending AR's rev 326; params/links.json
    no_flop_port_budget, "port": "out", "budget": <NGD>; TI-1006): {channel
    without ccv_: budget}, read by tools/ccv_links.py no_flop_send_budget,
    which refuses an entry anywhere else or a pair over 24. Each slot's
    valid and payload there is held from the block's flops to the wrapper's
    port to that budget; every other sending end stays straight from a
    flop. Empty while ccv_links.py has no such reader."""
    spec = importlib.util.spec_from_file_location(
        "ccv_links", os.path.join(root, "tools", "ccv_links.py"))
    lk = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(lk)
    read = getattr(lk, "no_flop_send_budget", None)
    if read is None:
        return {}
    ends, _ = lk.schema_ends(root)
    return {c: float(v) for (b, c), v in read(sorted(ends), ends, None, root).items()
            if b == name}


def lead_cross(budgets, ends=None, leads=None, rtl=None, root=ROOT):
    """Both sides of a zero-cycle end held per lead field (DA tab rev 116,
    re:RI-26 and re:AR-334: "RCU in-side 13 on the four lead fields; OOE's
    out-side on them declared required 0 in its ngd.json so check-ngd holds
    both sides (0 + 13 <= 25)"). Every per-field budget ("<port>.<field>",
    or a port's "carries"; LEAD_KEY) is collected by channel and field, an
    arrival as the receiver's, a required time as the sender's, and each
    pair on the same slot (or every slot) must fit the stage:
    required + (STAGE - arrival) <= STAGE. A side that declares none takes
    its default (PORT required, STAGE - PORT arriving) for the sum; it fails
    as not yet declared only once both blocks' tops are RTL (ccv_links
    .rtl_tops), and is a pending line until then. `ends` is {channel:
    (sending block, receiving block)} for the second-kind ends, from
    params/links.json when not given. Returns (lines, failures)."""
    if ends is None or rtl is None:
        spec = importlib.util.spec_from_file_location(
            "ccv_links", os.path.join(root, "tools", "ccv_links.py"))
        lk = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(lk)
        if ends is None:
            e, sd = lk.schema_ends(root)
            ends = {c: sd[c] for _, c in lk.no_flop_port_budget(sorted(e), e, None, root)}
        if rtl is None:
            rtl = lk.rtl_tops(root)
    decl = collections.defaultdict(lambda: {"src": [], "dst": []})
    lines, fails = [], []
    for (mod, port), b in sorted(budgets.e.items()):
        if isinstance(b, list):
            continue                     # NGD-4's: a lead field's budget is never a list
        key = port if "." in port else b.get("carries")
        if key is None:
            continue
        if leads is None:
            leads = lead_layout(root)
        k = lead_key(key, leads)
        if isinstance(k, str):
            continue                     # NGD-4's (Budgets.check)
        ch, slot, f, _ = k
        where = "%s.%s" % (mod, port) + ("" if "." in port else " (carries %s)" % key)
        if ch not in ends:
            fails.append("lead budget %s: %s is not a zero-cycle end of the second kind "
                         "(params/links.json no_flop_port_budget); a per-field budget splits "
                         "only such a crossing (DA tab rev 116)" % (where, ch))
            continue
        if "arrival" in b:
            decl[(ch, f)]["dst"].append((slot, float(b["arrival"]), where))
        elif "required" in b:
            decl[(ch, f)]["src"].append((slot, float(b["required"]), where))
    for (ch, f), d in sorted(decl.items()):
        src, dst = ends[ch]
        for side, blk in (("src", src), ("dst", dst)):
            if d[side]:
                continue
            msg = ("lead field %s of %s: ccv_%s's %s side declares no budget for it, so its "
                   "default (%s %g) stands; DA tab rev 116 has both sides declared"
                   % (f, ch, blk, "sending" if side == "src" else "receiving",
                      "required" if side == "src" else "arriving",
                      PORT if side == "src" else STAGE - PORT))
            if src in rtl and dst in rtl:
                fails.append(msg + ", and both blocks' tops are RTL")
            else:
                lines.append("pending: " + msg + " (not both tops RTL yet)")
        snd = d["src"] or [(None, PORT, "ccv_%s's default" % src)]
        rcv = d["dst"] or [(None, STAGE - PORT, "ccv_%s's default" % dst)]
        worst = NEG
        for ss, r, ws in snd:
            for sr, a, wr in rcv:
                if ss is not None and sr is not None and ss != sr:
                    continue
                worst = max(worst, r + STAGE - a)
                if r + STAGE - a > STAGE + EPS:
                    fails.append("lead field %s of %s%s: the sender's required %g (%s) + the "
                                 "receiver's %g in (%s arriving at %g) = %g > %g: the two sides "
                                 "of the zero-cycle crossing do not fit the stage (DA tab rev "
                                 "116)" % (f, ch, "" if ss is None and sr is None else
                                           ", slot %s" % (ss if ss is not None else sr),
                                           r, ws, STAGE - a, wr, a, r + STAGE - a, STAGE))
        lines.append("lead budgets: %s.%s across the zero-cycle end, %d sending and %d receiving "
                     "declaration(s), worst required + in %g of %g"
                     % (ch, f, len(d["src"]), len(d["dst"]), worst, STAGE))
    return lines, fails


def hidden_stages(name, t, ends, straight):
    """AR's rev 310 (TI rev 351's proposal, amended): at a FLOPPED end the
    wrapper's repeater holds the boundary flop, so the block's own port must
    not be a register of its own in series with it, a stage no derive
    counts. A port is a slot's valid and payload together (its lead fields
    ride the payload): refused when EVERY bit is straight from a flop (a
    sending end) or straight into one (a receiving end); a bit with logic on
    it is the block's own, timed to its port budget, so held tags straight
    from flops beside it are fine. The fix is to drop the block's register,
    or to name the end no_flop, where the block's flop is the boundary and
    the straight-from-flop rule holds instead. Wake and the credit returns
    are not the data port and are not held here; latency stays a dynamic
    check (V-35). `straight(port, out)` is block_check's: [] when straight."""
    fails = []
    for ch, role, flopped in ends:
        if not flopped:
            continue
        out = role == "src"
        pat = re.compile(r"^(%s(?:_c\d+)?(?:_s\d+)?)_(valid|payload)$" % re.escape(ch))
        groups = collections.OrderedDict()
        for p in (t.outs if out else t.ins):
            m = pat.match(base(p))
            if m:
                groups.setdefault(m.group(1), []).append(p)
        for g, ports in groups.items():
            if all(not straight(p, out) for p in ports):
                fails.append(
                    "block %s: %s is taken whole %s flops at a flopped %s end: with the "
                    "wrapper's boundary flop that is a second register in series, a hidden "
                    "stage (AR's rev 310); drop the block's register, or name the end "
                    "no_flop in params/links.json"
                    % (name, g, "straight from" if out else "straight into",
                       "sending" if out else "receiving"))
    return fails


def block_check(name, top, files, bbs, budgets, units, block=None, lib=LIB, params=None,
                ends=None, budgeted=None, taps=None, layout=None, credit_budgeted=None,
                send_budgeted=None, inputs=None):
    """A block assembled, as a sum of parts (Daniel, 2026-11-06): no
    whole-block synthesis, no child synthesised with its parent. The
    hierarchy of `top` (the partition: the block's hardening wrapper, or the
    block) is read structurally, and:

      (a) coverage: every instance below the block's own top level (the
          wrapper's repeaters too) is measured by a timing unit at the
          instance's parameters, so its own paths are held to the stage and
          its ports to its budgets (NGD-1 to NGD-3, NGD-5, NGD-7, by policy());
      (b) convergence: each level from the block's own module (`block`)
          down is timed alone, children cut at their budgets (converge), so
          every flop-to-flop path across modules, two port segments at most
          (THRU), is within the stage;
      (c) the boundary: every output of the partition is straight from a
          flop and every input straight into one, by its parts. At each
          level a boundary port must meet its own flop with no logic
          between, or reach a child's pin by a wire only (no glue), and
          that child's port is then held the same way: a level's by its own
          timing alone, a leaf's by its unit's measurement at the
          instance's parameters (ro and ir 0 NGD, nothing straight
          through). The measurement, not the budget: a leaf's port budget
          is a bound, 0 only by the architect's choice, where the unit
          measures the netlist the block instantiates;
      (d) no hidden stage (AR's rev 310): inside a wrapper, a port of the
          block's at a flopped end is not taken whole straight from or into
          the block's own flops (hidden_stages). `ends` is the block's
          channel ends, rtl_ends(name) when not given;
      (e) a zero-cycle end of the second kind (params/links.json
          no_flop_port_budget; AR's rev 326): a no-flop receiving end that
          is zero-cycle for performance, not because a register takes it at
          0 NGD. Its data ports (each slot's valid and payload) are held,
          from the wrapper's port at 0, to the receiving block's input budget
          for the port (its ngd.json, by default 25 - 12 arriving, so 12),
          over every path through the hierarchy into a flop, instead of
          straight into one. `budgeted` is the block's such channels,
          rtl_port_budget(name) when not given. Every other no-flop end is
          held straight in, as (c). A payload port whose block budget file
          gives a lead field its own arrival ("<port>.<field>", or
          "<channel>_payload.<field>" for every slot; DA tab rev 116) has
          that field's bits held to STAGE less it, and the payload's other
          bits to the port's budget. `layout` is {channel: {lead field:
          (lsb, width)}}, lead_layout() when not given. A no-flop sending
          end's credit input listed there with "port": "credit" (AR 442 (1);
          AR 487, RI-86 (d)) is held the same way, from the wrapper's port
          at 0 to the block's input budget for it, its valid, payload and
          lead staying straight from flops: `credit_budgeted`, the block's
          such channels, rtl_credit_budget(name) when not given. The
          sending end of a second-kind link (AR 630, amending AR's rev 326:
          its sender is no longer held at 0) is held the same way the other
          way round: where params/links.json gives the end a budget
          ("port": "out"; TI-1006), each slot's valid and payload is held,
          from the block's flops through the hierarchy to the wrapper's
          port, to that budget, and nothing reaches it from an input.
          `send_budgeted` is the block's such ends, {channel: budget},
          rtl_send_budget(name) when not given. Every other output is held
          straight from a flop, whatever its budget file says.
      (f) wake (AR's rev 336, RI-25 (4) (b)): a *_wake input, and a listed
          tap's path into each of its endpoints (`taps`, wake_taps(name)
          when not given: a child's port, the block clock's wake, or a
          level's own flops by register name, SYU's outbound wake keep
          flops; AR 594 (4)), is a wake source, not a data port: held to
          PORT (12) NGD into a flop, wiring, glue and fanout term included,
          not straight in. A tap's other loads are held straight in, as
          (c), and a flop endpoint that names no flop is refused.
      (h) budgeted broadcast inputs (AR 594 (3); `inputs`,
          BUDGETED_INPUTS[name] when not given): a listed input is held to
          STAGE less the arrival the block's own module declares for it,
          every load, not straight in; listed with none, it is refused.
      (g) straps (Daniel, 2026-12-19): every child's strap is tied, by a
          wire, to a constant or to its parent's own strap (strap_ties, in
          each level's converge), and the block's own ports are none.

    The fanout term at the boundary: an input wired to more than 4 pins on
    a level's net is a buffer tree before its flops, so it is not straight
    into one (the level's ir and io carry the term; glue is judged on p_io,
    without it). An output is held by its shape, straight from a flop
    (p_ro, without the term): the load past the crossing is the receiving
    block's input net, timed there.

    What this cannot see that the flattened pass could: synthesis across a
    boundary (a constant, an unused output or a duplicated register that
    only the whole would simplify, or a path one module's logic and its
    neighbour's would merge into a shallower tree) -- conservative, as each
    part is timed without that help; and one net's loads as a whole: a
    child's output net is timed in two parts, its loads inside the child by
    the unit and the parent's pins by the level, each its own fanout tree,
    where the whole would take one tree over both: short of it by one INV
    stage at most (ceil(log4(2n/4)) <= ceil(log4(n/4)) + 1). `units` are the measured timing units. Returns (line,
    failures)."""
    inner = sorted(budgets.inner)
    st = cg.Structure("b_" + name, top, files, bbs, params, keep=inner, build=BUILD)
    want = block or src_name(top)
    start = next((mn for mn in st.reachable() if src_name(mn) == want), st.top)
    timings = {}
    fails = [msg for _, msg in converge(name, top, files, bbs, budgets, lib, st=st,
                                        start=start, timings=timings)]
    # (g) straps (Daniel, 2026-12-19): each child's tied in its parent
    # (converge, strap_ties). The block's own ports are rtl/top's, which no
    # schema channel ties: a strap there has nothing to prove its tie.
    fails += block_straps(name, want, budgets)
    budgets = budgets.bound(want, dict(st.key(start)[2]))
    if st.top != start:
        timings[st.top] = time_level(name, st, st.top, level_kids(st, st.top, budgets), lib)
    keyed = ngd_keyed(units)
    found, missing, n = {}, collections.OrderedDict(), [0]
    arrays = []     # (macro, W, D) per macro instance, every path counted
    grouped = []    # (that, its BIST_GROUP), for MACRO-3

    def walk(mn, cell, path):
        if mn not in (st.top, start) and not src_name(mn).endswith("_w") \
                and not budgets.is_inner(src_name(mn)):
            n[0] += 1
            key = st.key(mn, cell)
            u = cg.find_unit(st, key, keyed)
            if u is None:
                missing.setdefault(key, []).append(path)
            else:
                found[(mn, cell)] = u
                arrays.extend((getattr(u.t, "macros", None) or {}).values())
                grouped.extend(unit_groups(u))
        elif mn == start and start != st.top:
            # The block's own module: its macros from its own unit, if any.
            own = [u for u in units if u.module == src_name(start)]
            if own:
                arrays.extend((getattr(own[0].t, "macros", None) or {}).values())
                grouped.extend(unit_groups(own[0]))
        for cn, t in st.cells(mn):
            walk(t, (mn, cn), "%s.%s" % (path, cn) if path else cn)
    walk(st.top, None, "")
    fails += bist_group_check("block %s" % name, grouped)[1]
    for key, paths in missing.items():
        others = sorted(cg.show_key((None,) + k[:2] + (k[3],)) for _, k in keyed
                        if k[0] == key[1])
        fails.append("block %s: %s, instantiated as %s, has no timing unit at its parameters, "
                     "so its paths and ports are timed nowhere (units time it at: %s)"
                     % (name, cg.show_key(key), ", ".join(paths[:3]) + (
                         " and %d more" % (len(paths) - 3) if len(paths) > 3 else ""),
                        "; ".join(others) or "none"))

    taps = wake_taps(name) if taps is None else taps
    inputs = BUDGETED_INPUTS.get(name, {}) if inputs is None else inputs

    def is_tap(tap, typ, pn):
        """Is (child module, port) one of `tap`'s port endpoints?"""
        return tap is not None and any(k == "port" and src_name(typ) == m and pn == x
                                       for k, m, x in tap)

    def tap_pick(tap, mn):
        """At level `mn`, the register names `tap`'s flop endpoints take
        there, or None where it names none of this level's."""
        globs = [g for k, m, g in (tap or ()) if k == "flop" and src_name(mn) == m]
        return (lambda r: any(fnmatch.fnmatchcase(r, g) for g in globs)) if globs else None

    def level_into(t, mn, port, tap):
        """An input's depth into level mn's own flops for the boundary
        rule (into_flop), less a tap's own flops there."""
        pick = tap_pick(tap, mn)
        if pick is None:
            return into_flop(t, port)
        v = t.ir_split(port, pick)[1]
        n = getattr(t, "capture", {}).get(port)
        if n is None:
            return v
        return min(v, into_flop(t, port))

    def straight(mn, cell, port, out, path, tap=None):
        """Why `port` of instance (mn, cell) is not straight from (out) or
        into a flop: [] when it is, or when no unit times it (coverage says
        so). An input's path into `tap`, (child module, port), is not held
        here but by tap_depth (f)."""
        where = "%s%s" % (path + "." if path else "", port)
        if mn in timings:
            t, why = timings[mn], []
            own = t.p_ro.get(port, NEG) if out else level_into(t, mn, port, tap)
            if own > EPS:
                why.append("%s is %.1f NGD %s a flop" % (where, own, "after" if out else
                                                         "before"))
            for (p, q), dl in sorted(t.io.items()):
                if (q if out else p) != port:
                    continue
                o = p if out else q
                if is_clock(p) and not out:
                    continue
                if o not in t.cut:
                    if not is_clock(o):
                        why.append("%s is wired straight %s %s" % (
                            where, "from input" if out else "to output", o))
                    continue
                c, typ, pn, _ = t.cut[o]
                if typ in st.lib or is_clock(pn) or not out and is_tap(tap, typ, pn):
                    continue
                lg = t.p_io[(p, q)]
                if lg > EPS:
                    why.append("%s is %.1f NGD of glue %s %s.%s" % (
                        where, lg, "after" if out else "before", c, pn))
                elif not out and dl > EPS:
                    why.append("%s is fanned out to %d loads on its net, %.1f NGD of fanout "
                               "term before %s.%s" % (where, t.port_fan[p][0], dl, c, pn))
                else:
                    why += straight(typ, (mn, c), pn, out,
                                    "%s.%s" % (path, c) if path else c, tap)
            return why
        u = found.get((mn, cell))
        if u is None:
            return []
        if out:
            v = u.t.p_ro.get(port, NEG)
            thru = any(q == port for (_, q) in u.t.io)
        else:
            v = into_flop(u.t, port)
            thru = any(p == port for (p, _) in u.t.io)
        why = []
        if v > EPS:
            why.append("%s is %.1f NGD %s a flop in %s (unit %s)" % (
                where, v, "after" if out else "before", src_name(mn), u.name))
        if thru:
            why.append("%s is reached %s a port of %s's (unit %s)" % (
                where, "from" if out else "to", src_name(mn), u.name))
        return why
    def reach_out(mn, cell, port, path, thru):
        """(e), the sending end (AR 630): the longest timed path from a
        flop to output `port` of instance (mn, cell), through wires,
        glue and children, a level's own as p_ro and a child's net's
        fanout term in its parent's io, a leaf's by its unit. A path from
        an input is named in `thru`. NEG where none."""
        where = "%s%s" % (path + "." if path else "", port)
        if mn in timings:
            t = timings[mn]
            d = t.p_ro.get(port, NEG)
            for (p, q), dl in sorted(t.io.items()):
                if q != port or is_clock(p):
                    continue
                if p not in t.cut:
                    thru.append("%s is reached from input %s" % (where, p))
                    continue
                c, typ, pn, _ = t.cut[p]
                if typ in st.lib or is_clock(pn):
                    continue
                d = max(d, dl + reach_out(typ, (mn, c), pn,
                                          "%s.%s" % (path, c) if path else c, thru))
            return d
        u = found.get((mn, cell))
        if u is None:
            return NEG
        if any(q == port for (_, q) in u.t.io):
            thru.append("%s is reached from a port of %s's (unit %s)"
                        % (where, src_name(mn), u.name))
        return u.t.p_ro.get(port, NEG)

    sbud = rtl_send_budget(name) if send_budgeted is None else send_budgeted
    spat = re.compile(r"^(%s)(?:_c\d+)?(?:_s\d+)?_(?:valid|payload)$"
                      % "|".join(re.escape(c) for c in sorted(sbud))) if sbud else None
    t = timings[st.top]
    for o in [o for o in t.outs if o not in t.cut]:
        m = spat.match(o) if spat and start != st.top else None
        if m:
            req, thru = sbud[m.group(1)], []
            d = reach_out(st.top, None, o, "", thru)
            if thru:
                fails.append("block %s: output %s, a second-kind link's sending end held to its "
                             "port budget (AR 630), runs straight through from an input: %s"
                             % (name, o, "; ".join(thru)))
            if d > req + EPS:
                fails.append("block %s: output %s, a second-kind link's sending end held to its "
                             "port budget (params/links.json no_flop_port_budget, \"port\": "
                             "\"out\"; AR 630), is %.1f NGD after a flop, over its %g"
                             % (name, o, d, req))
            continue
        # Straight from a flop is the netlist's shape: timed without the
        # fanout term, which a flop with more than 4 loads would add.
        why = straight(st.top, None, o, True, "")
        if why:
            fails.append("block %s: output %s is not straight from a flop: %s"
                         % (name, o, "; ".join(why)))
    def reach(mn, cell, port):
        """(e): the longest timed path from `port` of instance (mn, cell)
        into a flop, through wires and children, each level's fanout term
        and glue included, a leaf's by its unit. NEG where none (or no unit:
        coverage says so)."""
        if mn in timings:
            t = timings[mn]
            d = t.ir.get(port, NEG)
            for (p, q), dl in t.io.items():
                if p != port or q not in t.cut:
                    continue
                c, typ, pn, _ = t.cut[q]
                if typ in st.lib or is_clock(pn):
                    continue
                d = max(d, dl + reach(typ, (mn, c), pn))
            return d
        u = found.get((mn, cell))
        return NEG if u is None else u.t.ir.get(port, NEG)

    def reach_bits(mn, cell, port, idx):
        """(e) per field: reach() from bits `idx` of `port` alone, followed
        bit by bit through each level (Timing.slice_in); a leaf's by its
        unit's whole port."""
        if mn in timings:
            t = timings[mn]
            d, io = t.slice_in(port, idx)
            for q, (dl, oidx) in io.items():
                if q not in t.cut:
                    continue
                c, typ, pn, _ = t.cut[q]
                if typ in st.lib or is_clock(pn):
                    continue
                d = max(d, dl + reach_bits(typ, (mn, c), pn, oidx))
            return d
        u = found.get((mn, cell))
        return NEG if u is None else u.t.ir.get(port, NEG)

    def tap_depth(mn, cell, port, tap):
        """(f): the longest timed path from `port` of level (mn, cell) into
        one endpoint `tap` (a 1-tuple of one of WAKE_TAPS' forms), through
        wires, glue and levels, each level's fanout term included: a port
        endpoint's child by its unit (reach), a flop endpoint's flops by
        their own level (ir_split). NEG where the input reaches none."""
        if mn not in timings:
            return NEG
        t, d = timings[mn], NEG
        pick = tap_pick(tap, mn)
        if pick is not None:
            d = t.ir_split(port, pick)[0]
        for (p, q), dl in t.io.items():
            if p != port or q not in t.cut:
                continue
            c, typ, pn, _ = t.cut[q]
            if typ in st.lib or is_clock(pn):
                continue
            sub = reach(typ, (mn, c), pn) if is_tap(tap, typ, pn) else \
                tap_depth(typ, (mn, c), pn, tap)
            d = max(d, dl + sub)
        return d
    bud = rtl_port_budget(name) if budgeted is None else budgeted
    bpat = re.compile(r"^(%s)(?:_c\d+)?(?:_s\d+)?_(?:valid|payload)$"
                      % "|".join(re.escape(c) for c in sorted(bud))) if bud else None
    cbud = rtl_credit_budget(name) if credit_budgeted is None else credit_budgeted
    cpat = re.compile(r"^(%s)(?:_c\d+)?(?:_s\d+)?_credit$"
                      % "|".join(re.escape(c) for c in sorted(cbud))) if cbud else None
    for i in t.ins:
        # Wake and the reset are not data ports (RI-22 (3), AR 327). A *_wake
        # input, skipped here outright until AR's rev 336, is now held as a
        # tap is ("checked as *_wake ports are, at most 12 NGD"; f): every
        # load into a flop within PORT, normally the one into the block
        # clock's wake OR. No assembled block in the repo had one then.
        if is_clock(i) or i in t.cut or i == "rst_n":
            continue
        if i.endswith("_wake"):
            d = reach(st.top, None, i)
            if d > PORT + EPS:
                fails.append("block %s: input %s, a wake, reaches a flop %.1f NGD in, over the "
                             "%g a wake is held to (AR's rev 336)" % (name, i, d, PORT))
            continue
        tap = taps.get(i)
        for end in tap or ():
            kind, m, x = end
            if kind == "flop":
                lv = [mn for mn in timings if src_name(mn) == m]
                if not any(timings[mn].flops_named(tap_pick((end,), mn)) for mn in lv):
                    fails.append("block %s: input %s's wake tap names flops %s of %s, but %s "
                                 % (name, i, x, m, "no level of the block is %s" % m if not lv
                                    else "%s has no such flop" % m)
                                 + "(WAKE_TAPS, AR 594 (4)): a stale entry excuses nothing")
                    continue
            d = tap_depth(st.top, None, i, (end,))
            if d > PORT + EPS:
                into = "%s.%s" % (m, x) if kind == "port" else "%s's flops %s" % (m, x)
                fails.append("block %s: input %s's tap into %s, a wake source (AR's rev 336, "
                             "RI-25 (4) (b); AR 594 (4)), reaches the wake flop %.1f NGD in, "
                             "over the %g a wake is held to" % (name, i, into, d, PORT))
        if i in inputs:
            e = budgets.entry(want, i)
            if not e or "arrival" not in e:
                fails.append("block %s: input %s is a budgeted broadcast input (%s; AR 594 (3)), "
                             "but %s.ngd.json declares no arrival for it" % (name, i, inputs[i],
                                                                           want))
                continue
            arr, d = float(e["arrival"]), reach(st.top, None, i)
            if d > STAGE - arr + EPS:
                fails.append("block %s: input %s, a budgeted broadcast input (%s; AR 594 (3)), "
                             "reaches a flop %.1f NGD in, over the %g its budget leaves (%s "
                             "arriving at %g)" % (name, i, inputs[i], d, STAGE - arr, want, arr))
            continue
        bm = bpat.match(i) if bpat else None
        per = budgets.lead_entries(want, i) if bm and start != st.top else {}
        if per:
            # DA tab rev 116: each lead field with its own arrival, the rest
            # of the payload at the port's.
            if layout is None:
                layout = lead_layout()
            lay, arr = layout.get(bm.group(1), {}), budgets.arrival(want, i)
            every = t.bits(i)
            rest = set(every)
            for fld, b in sorted(per.items()):
                if fld not in lay:
                    fails.append("block %s: %s.%s's budget names no lead field of %s (schema "
                                 "lead_fields)" % (name, i, fld, bm.group(1)))
                    continue
                lsb, w = lay[fld]
                idx = set(range(lsb, lsb + w)) & every
                rest -= idx
                if "arrival" not in b:
                    continue
                fa = float(b["arrival"])
                d = reach_bits(st.top, None, i, idx)
                if d > STAGE - fa + EPS:
                    fails.append("block %s: input %s, lead field %s (bits [%d:%d]), a zero-cycle "
                                 "end held to its per-field budget (DA tab rev 116), reaches a "
                                 "flop %.1f NGD in, over the %g its budget leaves (%s arriving "
                                 "at %g)" % (name, i, fld, lsb + w - 1, lsb, d, STAGE - fa, want,
                                             fa))
            d = reach_bits(st.top, None, i, rest) if rest else NEG
            if d > STAGE - arr + EPS:
                fails.append("block %s: input %s, its bits outside the lead fields budgeted "
                             "alone (%s), a zero-cycle end held to its port budget (params/"
                             "links.json no_flop_port_budget; AR's rev 326), reach a flop %.1f "
                             "NGD in, over the %g its budget leaves (%s arriving at %g)"
                             % (name, i, ", ".join(sorted(per)), d, STAGE - arr, want, arr))
            continue
        if cpat and cpat.match(i) and start != st.top:
            d, arr = reach(st.top, None, i), budgets.arrival(want, i)
            if d > STAGE - arr + EPS:
                fails.append("block %s: input %s, a no-flop sending end's credit held to its "
                             "port budget (params/links.json no_flop_port_budget, \"port\": "
                             "\"credit\"; AR 442 (1)), reaches a flop %.1f NGD in, over the %g "
                             "its budget leaves (%s arriving at %g)"
                             % (name, i, d, STAGE - arr, want, arr))
            continue
        if bm and start != st.top:
            d, arr = reach(st.top, None, i), budgets.arrival(want, i)
            if d > STAGE - arr + EPS:
                fails.append("block %s: input %s, a zero-cycle end held to its port budget "
                             "(params/links.json no_flop_port_budget; AR's rev 326), reaches a "
                             "flop %.1f NGD in, over the %g its budget leaves (%s arriving at "
                             "%g)" % (name, i, d, STAGE - arr, want, arr))
            continue
        why = straight(st.top, None, i, False, "", tap)
        if why:
            fails.append("block %s: input %s does not go straight into a flop: a crossing "
                         "carries no logic, so it goes straight into a flop, the interface "
                         "module's or, at a no-flop end, the block's own (AR's rev 285 (5)): %s"
                         % (name, i, "; ".join(why)))
    if start != st.top and start in timings:
        fails += hidden_stages(name, timings[start], rtl_ends(name) if ends is None else ends,
                               lambda p, out: straight(start, None, p, out, ""))
    line = ("block %-8s sum of parts: %d level(s) timed alone for convergence, %d of %d "
            "instance(s) on units at their parameters, the boundary held by its parts "
            "(structural read %.1f s); %s" % (name, len(timings), n[0] - sum(
                len(p) for p in missing.values()), n[0], st.seconds,
                macro_efficiency_text(arrays)))
    return line, fails


def fanout_caps(units, budgets, ratchet, parents):
    """The seed's caps: {module: {key: cap}} for every finding the plain
    ratchet does not list, each at its depth rounded up to 0.1. A module
    timed by several units (ooe_freelist's gpr and gsec) is capped at its
    worst unit's depth, since policy() holds every unit to the one cap."""
    caps = collections.defaultdict(dict)
    for u in units:
        for key, _ in findings(u, budgets, parents):
            if key in ratchet.get(u.module, []):
                continue
            v = finding_value(u, budgets, key)
            if v is None:
                raise SystemExit("check-ngd: %s %s has no depth to cap; fix it before seeding"
                                 % (u.module, key))
            c = math.ceil(v * 10 - EPS) / 10
            caps[u.module][key] = max(c, caps[u.module].get(key, c))
    return {m: dict(sorted(k.items())) for m, k in sorted(caps.items())}


def seed_fanout(units, budgets, ratchet, modules):
    """--seed-fanout: write the fanout baseline and the ratchet's "fanout"
    from this run's findings that the plain ratchet does not list, each
    capped at its depth rounded up to 0.1. Run once, on the pushed tip, when
    the term was enforced (DA, 2026-11-04); never again."""
    if os.path.exists(FANOUT_BASELINE):
        raise SystemExit("check-ngd: %s exists; the fanout baseline is seeded once"
                         % os.path.relpath(FANOUT_BASELINE, ROOT))
    caps = fanout_caps(units, budgets, ratchet, parented(units, modules))
    git = subprocess.run(["git", "rev-parse", "--short", "HEAD"], cwd=ROOT,
                         capture_output=True, text=True).stdout.strip()
    with open(FANOUT_BASELINE, "w") as f:
        json.dump({"_comment": "The paths over the stage when the fanout term (RA-33) was "
                   "enforced (DA, 2026-11-04), seeded by check-ngd --seed-fanout at %s, each "
                   "capped at its depth. Never edited: rtl/ngd-ratchet.json's \"fanout\" "
                   "holds the caps, which only fall." % git, "modules": caps}, f, indent=2)
        f.write("\n")
    r = json.load(open(RATCHET))
    r["fanout"] = caps
    with open(RATCHET, "w") as f:
        json.dump(r, f, indent=2)
        f.write("\n")
    print("  fanout ratchet seeded: %d path(s) in %d module(s)"
          % (sum(len(v) for v in caps.values()), len(caps)))


BLOCKS_ENV = "CCV_NGD_BLOCKS"


def main_check(only=None, seed=False, blocks=None):
    units = load_units()
    modules = design_modules()
    all_modules = modules
    parents = parented(units, modules)
    if only:
        units = [u for u in units if u.name == only]
        if not units:
            raise SystemExit("check-ngd: no unit %s" % only)
        blocks = None
    # One block's units alone (check-cg's block_selection, Daniel,
    # 2026-12-25): the units, modules, ratchet entries and macro waivers of
    # the selection, the selected blocks' reads; lead_cross and the macro
    # contract, budget arithmetic alone, still run over every budget.
    keep = None
    if blocks:
        n0 = len(units)
        units, keep, _ = cg.block_selection(blocks, modules, units, cg.partitions(cg.design_modules()))
        modules = {m: v for m, v in modules.items() if m in keep}
        print("  blocks: %s alone (%s): %d of %d unit(s), %d design module(s)"
              % (" ".join(blocks), BLOCKS_ENV, len(units), n0, len(modules)))
    sel = (lambda d: d) if not blocks else (lambda d: {m: v for m, v in d.items() if m in keep})
    budgets = Budgets.load()
    for u in cg.measured(units, lambda u: u.measure(budgets=budgets, modules=modules),
                         times=cg.last_times("check-ngd")):
        report(u, verbose=bool(only))
    for l in cg.size_lines({u.name: u.cells for u in units if u.cells is not None}):
        print("  " + l)
    if only:
        for _, msg in findings(units[0], budgets, parents):
            print("    " + msg)
        # The block read the full run makes (EI, re TI-913): every design
        # file read together for each assembled block, which a unit's own
        # file list can pass while one of its files breaks it.
        blines, bfails = cg.block_reads(cg.design_modules())
        for l in blines:
            print("  " + l)
        for f in bfails:
            print("    " + f)
        return 1 if bfails else 0
    ratchet = sel(load(RATCHET, "modules", {}))
    fan = sel(load(RATCHET, "fanout", {}))
    fails = policy(units, budgets, ratchet, modules, fan=fan,
                   fan_base=load(FANOUT_BASELINE, "modules", {}),
                   macro=sel(load(RATCHET, "macro", {})),
                   interim=sel(load(RATCHET, "interim", {})),
                   flow=sel(load(RATCHET, "flow", {})), all_modules=all_modules)
    # The macros' own contract (Daniel, 2026-11-17): every pin timed, and
    # byte enables on the _be register file alone.
    fails += ["NGD-8 macro contract: " + x for x in macro_contract()]
    # Each macro instance's size (Daniel, 2026-11-17), a waiver outside it.
    mwaivers = load(MACRO_WAIVERS, "waivers", [])
    if blocks:
        mwaivers = [w for w in mwaivers if w.get("module") in keep]
    lines, more = macro_size(macro_insts(units), mwaivers)
    for l in lines:
        print("  " + l)
    for mod, inst, typ, w, d, dw, k in sorted(set(macro_insts(units))):
        pen, wt = macro_cost(typ, dw, d)
        print("  macro %s.%s: %s %d x %d bits%s, %g bytes, %.1f%% over its type's best per bit, "
              "%.0f SRAM-bit equivalents" % (
                  mod, inst, typ, d, w, " (%d data, SECDED per %d)" % (dw, k) if k else "",
                  dw * d / 8.0, pen, wt))
    print("  macro sizes (MACRO-1): %d instance(s) at their units' parameters; RF %d to %d "
          "bytes, SRAM %d to %d" % ((len(set(macro_insts(units))),) + macro_size_limits("RF")
                                    + macro_size_limits("SRAM")))
    fails += more
    # BIST broadcast groups (MACRO-3), each unit's own; block_check sums a
    # block's every instance path.
    ng = 0
    for u in units:
        k, f = bist_group_check("%s (unit %s)" % (u.module, u.name), unit_groups(u))
        ng, fails = ng + k, fails + f
    print("  BIST broadcast groups (MACRO-3): %d shared group(s) in the units, at most %d "
          "bytes of data each" % (ng, int(cg.param("CCV_MACRO_BIST_GROUP_MAX_BYTES"))))
    if seed and not blocks:
        seed_fanout(units, budgets, ratchet, modules)
    for mod in sorted(fan):
        print("  fanout ratchet: %-14s %2d path(s) over the stage with the fanout term, "
              "capped: %s" % (mod, len(fan[mod]), ", ".join(
                  "%s %g" % (k, v) for k, v in sorted(fan[mod].items()))))
    for mod in sorted(ratchet):
        n5 = sum(k.startswith("NGD-5") for k in ratchet[mod])
        n6 = sum(k.startswith("NGD-6") for k in ratchet[mod])
        n7 = sum(k.startswith("NGD-7") for k in ratchet[mod])
        print("  ratchet: %-14s %2d port finding(s) awaiting budgets, %2d path(s) straight "
              "through awaiting a redesign%s%s" % (
                  mod, len(ratchet[mod]) - n5 - n6 - n7, n5,
                  ", %d helper path(s) awaiting a parent" % n6 if n6 else "",
                  ", %d register(s) shared by an output awaiting a copy" % n7 if n7 else ""))
    inner = sorted(m for m in budgets.inner if any(u.module == m for u in units))
    if inner:
        print("  inner helpers: %s" % ", ".join(
            "%s inside its parent" % m if m in parents else
            "%s alone, within %g (no module instantiates it yet)" % (m, INNER) for m in inner))
    parts = cg.partitions(cg.design_modules())
    if blocks:
        parts = [p for p in parts if p[0] in blocks]
    global STRAP_SEEN
    STRAP_SEEN = set()   # the block reads alone: a unit's own read proves no tie
    try:
        for name, top, files, bbs in parts:
            line, more = block_check(name, top, files, bbs, budgets, units, block="ccv_%s" % name)
            print("  " + line)
            fails += more
        seen = STRAP_SEEN
    finally:
        STRAP_SEEN = None
    lines, more = strap_cover(budgets, modules, {p[0] for p in parts}, seen)
    for l in lines:
        print("  " + l)
    fails += more
    if not parts:
        print("  blocks: none assembled yet (every block top is a generated stub)")
    lines, more = lead_cross(budgets)
    for l in lines or ["lead budgets across zero-cycle ends (DA tab rev 116): none declared yet"]:
        print("  " + l)
    fails += more
    more, over = cg.heavy_check("check-ngd")
    for l in more + cg.time_lines():
        print("  " + l)
    if not blocks:
        cg.save_times("check-ngd")
    fails += over
    print("  %d unit(s), %d port budget(s) in %d module file(s), stage %g NGD, ports %g by "
          "default" % (len(units), len(budgets.e), len(budgets.files), STAGE, PORT))
    for f in fails:
        sys.stderr.write("check-ngd: %s\n" % f)
    return 1 if fails else 0


# == The negative controls =====================================================

def fixture(name, module, files=None):
    return Unit({"name": name, "module": module,
                 "files": files or ["%s/%s.sv" % (FIX, module)]}, "selftest")


# ABC's print_stats delay. A netlist with no gates (a top of wires only, OI-248)
# prints ABC's no-path sentinel, -1e9: that one is a delay of 0. Any other
# negative, or no delay at all, is a failure.
ABC_NO_PATH = -1e8


def abc_delay_text(text):
    m = re.search(r"delay\s*=\s*(-?[\d.]+)", text)
    if not m:
        return None
    d = float(m.group(1))
    if d < 0:
        return 0.0 if d <= ABC_NO_PATH else None
    return d


def selftest():
    bad, checks = [], 0

    def expect(cond, what):
        nonlocal checks
        checks += 1
        if not cond:
            bad.append(what)

    # Which map's output times stand (take_map_r): map -r's when it is no
    # worse flop to flop, or within the stage; never when it is over both.
    # Controls: over the stage and over map's; and over map's while map is
    # itself over the stage.
    # TI-882: an ABC killed by SIGKILL is named as one, never as a depth
    # failure; an ABC that exited 1 stays "ABC failed" (the control).
    for rc in (-9, 137):
        m = abc_failure("w", subprocess.CompletedProcess([], rc, "", "x"))
        expect("ABC was killed" in m and "not a depth failure" in m,
               "abc_failure: a SIGKILL (%d) not named as a kill: %r" % (rc, m[:120]))
    m = abc_failure("w", subprocess.CompletedProcess([], 1, "", "x"))
    expect(m.startswith("check-ngd: w: ABC failed:") and "killed" not in m,
           "abc_failure control: an exit 1 named as a kill: %r" % m[:120])

    expect(take_map_r(21.3, 21.9), "take_map_r: map -r within the stage, a little over map's")
    expect(take_map_r(26.0, 25.9), "take_map_r: map -r over the stage but under map's")
    expect(not take_map_r(21.3, STAGE + 0.5), "take_map_r control: map -r over the stage taken")
    expect(not take_map_r(26.0, 26.5), "take_map_r control: map -r over map's, both over the stage, taken")

    # The reset of a reset-only-when-enabled flop, timed as it acts (Yosys
    # 0.71's register arrays): R = X & rq under E = X & y is rq; R = X under
    # E = X is no reset at all (the flop becomes a plain gated one); R = z & rq
    # under an E that implies nothing of z keeps its gate. The enable term
    # stays out of D either way (the control: without the cofactor it is in).
    def cof_net(r_of, e_of, extra):
        gate = lambda t, a, b, y: {"type": t, "parameters": {}, "attributes": {},
                                   "port_directions": {"A": "input", "B": "input",
                                                       "Y": "output"},
                                   "connections": {"A": [a], "B": [b], "Y": [y]}}
        cells = dict(extra)
        cells["ff"] = {"type": "$_SDFFCE_PN0P_", "parameters": {}, "attributes": {},
                       "port_directions": {"C": "input", "D": "input", "E": "input",
                                           "R": "input", "Q": "output"},
                       "connections": {"C": [2], "D": [3], "E": [e_of], "R": [r_of],
                                       "Q": [9]}}
        cells["gx"] = gate("$_AND_", 4, 5, 10)        # X = a & b
        return {"modules": {"t": {"ports": {n: {"direction": "input", "bits": [b]}
                                            for n, b in (("c", 2), ("d", 3), ("a", 4),
                                                         ("b", 5), ("y", 6), ("rq", 7),
                                                         ("z", 8))},
                                  "cells": cells, "netnames": {}}}}, gate
    _, g = cof_net(0, 0, {})
    d, _ = cof_net(11, 12, {"gr": g("$_AND_", 10, 7, 11), "ge": g("$_AND_", 10, 6, 12)})
    ungate(d, set())
    ff = d["modules"]["t"]["cells"]["ff"]
    expect(ff["type"] == "$_SDFF_PN0_" and ff["connections"]["R"] == [7],
           "a reset only while enabled kept its enable's terms: %s %s"
           % (ff["type"], ff["connections"].get("R")))
    d, _ = cof_net(10, 10, {})
    ungate(d, set())
    ff = d["modules"]["t"]["cells"]["ff"]
    expect(ff["type"] == "$_DFF_P_" and "R" not in ff["connections"],
           "a reset the enable rules out was kept: %s" % ff["type"])
    d, _ = cof_net(11, 10, {"gr": g("$_AND_", 8, 7, 11)})
    ungate(d, set())
    ff = d["modules"]["t"]["cells"]["ff"]
    expect(ff["type"] == "$_SDFF_PN0_" and ff["connections"]["R"] == [11],
           "cofactor control: a reset the enable implies nothing of was changed: %s"
           % ff["connections"].get("R"))
    d, _ = cof_net(11, 12, {"gr": g("$_OR_", 10, 7, 11), "ge": g("$_AND_", 10, 6, 12)})
    ungate(d, set())
    ff = d["modules"]["t"]["cells"]["ff"]
    expect(ff["type"] == "$_DFF_P_",
           "a reset forced inactive by the enable (X | rq with X) was kept: %s" % ff["type"])
    # D, too, is taken only while enabled: a (* keep *) array's flop, its
    # reset and data ports mapped apart, has D = X & d under E = X (D is d,
    # the enable's terms out of its cone); the control, D = z & d, stays.
    for dg, want in ((g("$_AND_", 10, 3, 11), 3), (g("$_AND_", 8, 3, 11), 11)):
        d, _ = cof_net(0, 10, {"gd": dg})
        ff = d["modules"]["t"]["cells"]["ff"]
        ff["type"], ff["connections"]["D"] = "$_DFFE_PP_", [11]
        for k in ("connections", "port_directions"):
            ff[k].pop("R")
        ungate(d, set())
        expect(ff["type"] == "$_DFF_P_" and ff["connections"]["D"] == [want],
               "D under its enable: %s, want D %s (%s)"
               % (ff["connections"]["D"], want, "control" if want == 11 else "X & d is d"))
    # And through memory_map's write mux: D = (X & rq) ? z : d, under E = X,
    # is rq ? z : d, a mux on rq (the enable's X out of its cone); the
    # control, a select of y & rq, keeps its mux.
    for sel_a, cof in ((10, True), (6, False)):
        mux = {"type": "$_MUX_", "parameters": {}, "attributes": {},
               "port_directions": {"A": "input", "B": "input", "S": "input", "Y": "output"},
               "connections": {"A": [3], "B": [8], "S": [12], "Y": [11]}}
        d, _ = cof_net(0, 10, {"gs": g("$_AND_", sel_a, 7, 12), "gm": mux})
        ff = d["modules"]["t"]["cells"]["ff"]
        ff["type"], ff["connections"]["D"] = "$_DFFE_PP_", [11]
        for k in ("connections", "port_directions"):
            ff[k].pop("R")
        ungate(d, set())
        dc = d["modules"]["t"]["cells"]
        dd = [c for c in dc.values() if c["connections"].get("Y") == ff["connections"]["D"]]
        got = (dd[0]["type"], dd[0]["connections"]["S"]) if dd else None
        expect(got == ("$_MUX_", [7]) if cof else ff["connections"]["D"] == [11],
               "D under its enable through a mux: %s %s (%s)"
               % (ff["connections"]["D"], got, "X & rq ? z : d is rq ? z : d" if cof
                  else "control: y & rq is kept"))
    # OI-248: ABC's no-path sentinel reads as 0; another negative or none fails.
    expect(abc_delay_text("i/o = 3/2 lat = 0 and = 0 delay =-1000000000.00") == 0.0, "abc_delay: no-path sentinel")
    expect(abc_delay_text("delay = 12.40") == 12.4, "abc_delay: plain")
    expect(abc_delay_text("delay = -3.00") is None, "abc_delay control: a small negative must fail")
    expect(abc_delay_text("no stats") is None, "abc_delay control: no delay must fail")
    # The capped macro ratchet (DA 2026-11-29, TI-628): within its cap passes;
    # over its cap, above its baseline, outside it, or met all fail.
    mb = {"m": {"NGD-8 r": 26.4}}
    expect(not capped_ratchet("macro", {"m": {"NGD-8 r": 26.4}}, mb, {"m": {"NGD-8 r"}},
                              {("m", "NGD-8 r"): 26.4}, "x"), "macro ratchet: at its cap")
    expect(capped_ratchet("macro", {"m": {"NGD-8 r": 26.4}}, mb, {"m": {"NGD-8 r"}},
                          {("m", "NGD-8 r"): 26.6}, "x"), "macro ratchet control: over its cap")
    expect(capped_ratchet("macro", {"m": {"NGD-8 r": 27.0}}, mb, {"m": {"NGD-8 r"}},
                          {("m", "NGD-8 r"): 26.4}, "x"), "macro ratchet control: cap raised")
    expect(capped_ratchet("macro", {"n": {"NGD-8 r": 26.4}}, mb, {"n": {"NGD-8 r"}},
                          {("n", "NGD-8 r"): 26.4}, "x"), "macro ratchet control: not in baseline")
    expect(capped_ratchet("macro", {"m": {"NGD-8 r": 26.4}}, mb, {"m": set()}, {}, "x"),
           "macro ratchet control: met, so stale")
    fx = {m: fixture("fx_" + m[7:], m) for m in
          ("ngd_fx_ok", "ngd_fx_out", "ngd_fx_in", "ngd_fx_thru", "ngd_fx_stage",
           "ngd_fx_wire", "ngd_fx_relax")}
    for u in fx.values():
        u.measure()
    none = Budgets()

    def keys(u, b=none):
        return {k for k, _ in findings(u, b)}

    # 1. The timing pass agrees with ABC on every fixture (map_and_time
    #    stops otherwise), and a wrong delay table is caught.
    wrong = dict(LIB, NAND2={p: d * 2 for p, d in LIB["NAND2"].items()})
    try:
        u = fixture("fx_wrong", "ngd_fx_stage")
        u.measure(lib=wrong)
        expect(False, "a timing pass with a wrong NAND2 delay agreed with ABC")
    except SystemExit as e:
        expect("is not ABC's" in str(e), "a wrong delay table stopped the run otherwise: %s" % e)
    # 1c. The timing pass is per pin: ngd_fx_xor3's tree maps onto XOR3, whose
    #     last select C is fast, and agrees with ABC; timed again with every
    #     gate at its slowest pin, it must not.
    x3 = fixture("fx_xor3", "ngd_fx_xor3")
    x3.measure()
    expect(x3.t.gates.get("XOR3", 0) + x3.t.gates.get("XNOR3", 0) > 0,
           "ngd_fx_xor3 maps onto no XOR3 or XNOR3, so 1c tests nothing: %s" % dict(x3.t.gates))
    slow = {g: {"*": max(d.values())} if d else d for g, d in LIB.items()}
    try:
        fixture("fx_xor3_slow", "ngd_fx_xor3").measure(lib=slow)
        expect(False, "ngd_fx_xor3 timed at each gate's slowest pin agreed with ABC")
    except SystemExit as e:
        expect("is not ABC's" in str(e), "the slowest-pin table stopped the run otherwise: %s" % e)
    # 1d. The fanout term (RA-33; DA, 2026-11-02): ngd_fx_fanout's select
    #     flop drives 1,024 loads, so its paths gain ceil(log4(1024/4)) = 4
    #     inverter stages; a fixture with no net past fanout 4 gains nothing.
    ff = fixture("fx_fanout", "ngd_fx_fanout")
    ff.measure()
    inv = delay(LIB, "INV", "A")
    expect(ff.t.fanout_max >= 1024, "ngd_fx_fanout's widest net has %d loads, not 1,024: 1d "
           "tests nothing" % ff.t.fanout_max)
    expect(ff.t.rr >= ff.t.p_rr + 4 * inv - EPS,
           "1,024 loads cost %.2f NGD flop to flop with the fanout term, against %.2f without: "
           "want 4 inverter stages (%.2f) more" % (ff.t.rr, ff.t.p_rr, 4 * inv))
    ok = fx["ngd_fx_ok"].t
    expect(ok.fanout_max > 4 or abs(ok.rr - ok.p_rr) < EPS,
           "ngd_fx_ok has no net past fanout 4, yet the fanout term moved it (%.2f, %.2f)"
           % (ok.rr, ok.p_rr))
    # 1b. NGD-3 takes each input from the better of two maps (OI-64): area
    #     recovery relaxes ngd_fx_relax's 8-bit add toward its multiplier, so
    #     the area map alone would put input i over the stage at the default
    #     arrival; map -r keeps it within. And NGD-3 is the shorter of the two,
    #     for every input of every fixture.
    rx = fx["ngd_fx_relax"].t
    expect(rx.ir_area["i"] + (STAGE - PORT) > STAGE + EPS
           and rx.ir["i"] + (STAGE - PORT) <= STAGE + EPS,
           "ngd_fx_relax no longer shows area recovery's relaxed input (area %.1f, -r %.1f)"
           % (rx.ir_area["i"], rx.ir_r.get("i", NEG)))
    expect("NGD-3 i" not in keys(fx["ngd_fx_relax"]),
           "NGD-3 took input i from the area-recovered map: %s"
           % findings(fx["ngd_fx_relax"], none))
    expect(all(u.t.ir[p] == min(u.t.ir_area[p], u.t.ir_r.get(p, u.t.ir_area[p]))
               for u in fx.values() for p in u.t.ir),
           "an input's NGD-3 depth is not the shorter of its two maps")
    #     NGD-7 the same, per register, wherever take_map_r takes map -r; and
    #     the area map's alone wherever it does not.
    wrong = []
    for u in fx.values():
        t = u.t
        rbetter = take_map_r(t.rr_area, t.rr_r)
        for q, v in t.q_flop.items():
            a, r = t.q_flop_area[q], t.q_flop_r.get(q, t.q_flop_area[q])
            if v != (min(a, r) if rbetter else a):
                wrong.append("%s %s: %.2f (area %.2f, -r %.2f%s)" % (
                    u.name, q, v, a, r, "" if rbetter else ", -r over both map's flop to flop and the stage"))
    expect(not wrong, "a register's NGD-7 depth is not the rule's: %s" % "; ".join(wrong[:3]))
    #     NGD-2 the same, per output (OI-68).
    wrong = []
    for u in fx.values():
        t = u.t
        rbetter = take_map_r(t.rr_area, t.rr_r)
        for o, v in t.ro.items():
            a, r = t.ro_area[o], t.ro_r.get(o, t.ro_area[o])
            if v != (min(a, r) if rbetter else a):
                wrong.append("%s %s: %.2f (area %.2f, -r %.2f%s)" % (
                    u.name, o, v, a, r, "" if rbetter else ", -r over both map's flop to flop and the stage"))
    expect(not wrong, "an output's NGD-2 ready time is not the rule's: %s" % "; ".join(wrong[:3]))
    #     NGD-1 the same, the unit's flop to flop (OI-385): the lower map's,
    #     and wherever that is map -r's, take_map_r takes map -r for NGD-2
    #     and NGD-7 too, so one netlist meets all three.
    wrong = [u.name for u in fx.values()
             if u.t.rr != min(u.t.rr_area, u.t.rr_r)
             or (u.t.rr_r < u.t.rr_area and not take_map_r(u.t.rr_area, u.t.rr_r))]
    expect(not wrong, "a unit's NGD-1 flop to flop is not the lower map's: %s" % wrong[:3])
    #     (Every fixture here reads map's flop to flop no higher than map -r's;
    #     macro_selftest's flop array is the one that tests the choice.)
    # 2. Within every default: nothing. An input wired straight to an
    #    output, timed as a wire, is still NGD-5 (Daniel, 2026-10-18).
    ok = fx["ngd_fx_ok"]
    expect(not keys(ok), "the compliant fixture has findings: %s" % findings(ok, none))
    wire = fx["ngd_fx_wire"]
    expect(wire.t.io.get(("w", "z"), NEG) == 0.0,
           "a wire straight through was not timed as a wire: %s" % wire.t.io.get(("w", "z")))
    expect(keys(wire) == {"NGD-5 w>z"}, "a wire straight through passed, or more was found: "
           "%s" % findings(wire, none))
    # 3. An output its flops reach too late (NGD-2), an input that reaches
    #    a flop too late (NGD-3), flop to flop over the stage (NGD-1).
    expect("NGD-2 y" in keys(fx["ngd_fx_out"]), "a deep output passed: %.1f"
           % fx["ngd_fx_out"].t.ro.get("y", NEG))
    expect(not any(k.startswith("NGD-7") for k in keys(fx["ngd_fx_out"])),
           "a deep output was NGD-7's too: %s" % findings(fx["ngd_fx_out"], none))
    expect("NGD-3 a" in keys(fx["ngd_fx_in"]), "a deep input passed: %.1f"
           % fx["ngd_fx_in"].t.ir.get("a", NEG))
    expect("NGD-1" in keys(fx["ngd_fx_stage"]), "a path over the stage passed: %.1f"
           % fx["ngd_fx_stage"].t.rr)
    # 4. Logic straight through a module (NGD-5), refused on defaults and
    #    with budgets that would converge over it (ngd_fx_thru.ngd.json: a
    #    at 6, y by 18); exempt when the module is an inner helper, or the
    #    output an observation port.
    thru = fx["ngd_fx_thru"]
    expect({"NGD-5 a>y", "NGD-5 b>y"} <= keys(thru), "a path straight through passed: %s"
           % findings(thru, none))
    tf = os.path.join(ROOT, FIX, "ngd_fx_thru.ngd.json")
    b = Budgets([tf])
    thru_mods = {"ngd_fx_thru": "f"}
    expect("NGD-5 a>y" in keys(thru, b) and not b.check([thru], thru_mods),
           "port budgets cleared a path straight through: %s %s"
           % (findings(thru, b), b.check([thru], thru_mods)))
    # 4b. The named exception (Daniel, AR 415 (5) option A): credit and stall
    #     reach their own channel's valid through cr_go, timed as the pair of
    #     port budgets with credit and stall at 0 (ngd_fx_crgo); refused for
    #     another channel's valid (ngd_fx_crgo_other) and for a path around
    #     cr_go (ngd_fx_crgo_bypass), and past the pair (a_valid required
    #     before the path's depth).
    crf = ["rtl/common/ccv_common_cr_go.sv"]
    cr = {m: fixture("fx_" + m[7:], m, crf + ["%s/%s.sv" % (FIX, m)])
          for m in ("ngd_fx_crgo", "ngd_fx_crgo_other", "ngd_fx_crgo_bypass")}
    for u in cr.values():
        u.measure()
    cok = cr["ngd_fx_crgo"]
    expect(cok.cr.get(("a_credit", "a_valid")) == "credit"
           and cok.cr.get(("b_stall", "b_valid")) == "stall"
           and not any(k.startswith("NGD-5") for k in keys(cok)),
           "credit or stall through cr_go to its own valid was refused, or not seen: %s %s"
           % (cok.cr, findings(cok, none)))
    k5 = {k for k in keys(cr["ngd_fx_crgo_other"]) if k.startswith("NGD-5")}
    expect("NGD-5 a_credit>b_valid" in k5,
           "a credit reaching another channel's valid through cr_go passed: %s" % k5)
    k5 = {k for k in keys(cr["ngd_fx_crgo_bypass"]) if k.startswith("NGD-5")}
    expect("NGD-5 a_credit>a_valid" in k5,
           "a credit reaching its valid around cr_go passed: %s" % k5)
    # A cr_go beside hard macros (PI-29): the read is given the unit's
    # blackbox, so it finds the credit path; without it the read fails.
    mfx = Unit({"name": "fx_crgo_macro", "module": "ngd_fx_crgo_macro",
                "files": crf + ["%s/ngd_fx_crgo_macro.sv" % FIX, MACRO_FX], "reset": "rst",
                "blackbox": {os.path.basename(f)[:-3]: f
                             for f in cg.macro_files() + [cg.ARRAY_CG_FILE]}}, "selftest")
    try:
        mfx.measure()
        got = mfx.cr.get(("a_credit", "a_valid"))
    except (SystemExit, Exception) as e:
        got = "failed: %s" % str(e)[-300:]
    expect(got == "credit",
           "a cr_go beside hard macros: the credit path was not read (%s)" % got)
    # The unit size cap (Daniel, 2026-12-16): a unit over it stops the
    # check, named, before its mapping; one at it is mapped (the control).
    real_map, mapped = globals()["map_and_time"], []

    def counting_map(*a, **k):
        mapped.append(1)
        return real_map(*a, **k)
    globals()["map_and_time"] = counting_map
    saved_cap = cg.UNIT_CELLS_MAX
    try:
        size = fixture("fx_size", "ngd_fx_xor3")
        size.measure()
        n = size.cells
        expect(isinstance(n, int) and n > 0 and mapped,
               "the size cap's fixture was not measured (%r cells)" % n)
        del mapped[:]
        cg.UNIT_CELLS_MAX = n - 1
        try:
            fixture("fx_size", "ngd_fx_xor3").measure()
            got = "measured"
        except SystemExit as e:
            got = str(e)
        expect("over the unit size cap of %d" % (n - 1) in got and not mapped,
               "a unit of %d cells under a cap of %d was not stopped before its mapping "
               "(%s; mapped %d times)" % (n, n - 1, got[-200:], len(mapped)))
        cg.UNIT_CELLS_MAX = n
        fixture("fx_size", "ngd_fx_xor3").measure()
        expect(mapped, "a unit at the size cap was not mapped")
    finally:
        cg.UNIT_CELLS_MAX = saved_cap
        globals()["map_and_time"] = real_map
    sig5 = {"by": "selftest", "date": "2026-11-28", "why": "control"}
    b = Budgets(extra={("ngd_fx_crgo", "a_valid"): dict(sig5, required=0.5)})
    expect("NGD-5 a_credit>a_valid" in keys(cok, b),
           "a path through cr_go past its pair of port budgets passed: %s" % findings(cok, b))
    # 4c. The receiving twin (AR 434 (1)): a channel's boundary valid reaches
    #     its own credit through the block's release decision and cr_dst,
    #     timed as the pair at 0 (ngd_fx_crdst); another channel's valid in
    #     the decision (ngd_fx_crdst_other) and a credit reached around
    #     cr_dst (ngd_fx_crdst_bypass) stay NGD-5. And the sending exception
    #     over a channel's lead (AR 434 (2)), lead_o = lead_d & go: credit and
    #     stall reach their own lead (ngd_fx_crlead); another channel's lead
    #     into lead_d (ngd_fx_crlead_other) and a lead around cr_src
    #     (ngd_fx_crlead_bypass) stay NGD-5.
    dsf = ["rtl/common/ccv_common_cr_dst.sv"]
    srf = ["rtl/common/ccv_common_cr_nxt.sv", "rtl/common/ccv_common_cr_go.sv",
           "rtl/common/ccv_common_cr_src.sv"]
    tw = {m: fixture("fx_" + m[7:], m, (dsf if "crdst" in m else srf) + ["%s/%s.sv" % (FIX, m)])
          for m in ("ngd_fx_crdst", "ngd_fx_crdst_other", "ngd_fx_crdst_bypass",
                    "ngd_fx_crlead", "ngd_fx_crlead_other", "ngd_fx_crlead_bypass")}
    for u in tw.values():
        u.measure()

    def k5(m):
        return {k for k in keys(tw[m]) if k.startswith("NGD-5")}
    dok = tw["ngd_fx_crdst"]
    expect({"a_credit", "b_credit"} <= dok.cr_ret and not k5("ngd_fx_crdst"),
           "a valid through its release decision and cr_dst to its own credit was refused, "
           "or the credit not seen: %s %s" % (dok.cr_ret, findings(dok, none)))
    expect("NGD-5 a_valid>b_credit" in k5("ngd_fx_crdst_other"),
           "another channel's valid reaching a credit through cr_dst passed: %s"
           % k5("ngd_fx_crdst_other"))
    expect("NGD-5 a_valid>a_credit" in k5("ngd_fx_crdst_bypass"),
           "a valid reaching its credit around cr_dst passed: %s" % k5("ngd_fx_crdst_bypass"))
    b = Budgets(extra={("ngd_fx_crdst", "a_credit"): dict(sig5, required=0.5)})
    expect("NGD-5 a_valid>a_credit" in keys(dok, b),
           "a valid through cr_dst past its pair of port budgets passed: %s" % findings(dok, b))
    lok = tw["ngd_fx_crlead"]
    expect(lok.cr.get(("a_credit", "a_lead")) == "credit" and not k5("ngd_fx_crlead"),
           "credit or stall through cr_src to its own lead was refused, or not seen: %s %s"
           % (lok.cr, findings(lok, none)))
    expect("NGD-5 b_lead_in>a_lead" in k5("ngd_fx_crlead_other"),
           "another channel's lead reaching a lead through cr_src passed: %s"
           % k5("ngd_fx_crlead_other"))
    expect("NGD-5 a_credit>a_lead" in k5("ngd_fx_crlead_bypass"),
           "a credit reaching its lead around cr_src passed: %s" % k5("ngd_fx_crlead_bypass"))
    sig = {"by": "selftest", "date": "2026-10-18", "why": "control"}
    b = Budgets(inner={"ngd_fx_thru": dict(sig)})
    expect(not keys(thru, b) and not b.check([thru], thru_mods),
           "an inner helper was held to its ports: %s %s"
           % (findings(thru, b), b.check([thru], thru_mods)))
    b = Budgets(extra={("ngd_fx_thru", "y"): dict(sig, observation=True)})
    expect(not keys(thru, b) and not b.check([thru], thru_mods),
           "a path to an observation port was refused: %s %s"
           % (findings(thru, b), b.check([thru], thru_mods)))
    #    An inner helper no module instantiates is held alone to
    #    CCV_NGD_INNER, not the stage (NGD-6): a 6 by 6 multiply, between
    #    the two, is refused alone, through the policy too, and passes once a
    #    parent puts it between two of its flops. (The one-gate helper above
    #    passed alone.)
    hf = ["%s/ngd_fx_helper.sv" % FIX]
    hlp, par = fixture("fx_helper", "ngd_fx_helper", hf), fixture("fx_hpar",
                                                                 "ngd_fx_helper_par", hf)
    hb = Budgets(inner={"ngd_fx_helper": dict(sig)})
    hmods = {"ngd_fx_helper": "f", "ngd_fx_helper_par": "f"}
    hlp.measure()
    par.measure(budgets=hb, modules=hmods)
    d = max(hlp.t.io.values())
    expect(INNER + EPS < d < STAGE and par.t.rr < STAGE,
           "the helper fixture is not between CCV_NGD_INNER and the stage: %.1f, %.1f in its "
           "parent" % (d, par.t.rr))
    k = keys(hlp, hb)
    expect(k and all(x.startswith("NGD-6") for x in k),
           "an inner helper over CCV_NGD_INNER, which no module instantiates, passed: %s" % k)
    hp = parented([hlp, par], hmods)
    expect(hp == {"ngd_fx_helper"}, "the helper's parent was not found: %s" % hp)
    expect(not {x for x, _ in findings(hlp, hb, hp)} and not keys(par, hb),
           "an inner helper inside its parent's stage was refused: %s %s"
           % (findings(hlp, hb, hp), findings(par, hb)))
    f = policy([hlp], hb, {}, {"ngd_fx_helper": "f"}, set())
    expect(any(x.startswith("NGD-6 ngd_fx_helper") for x in f),
           "the policy passed an inner helper over CCV_NGD_INNER alone: %s" % f)
    f = policy([hlp, par], hb, {}, hmods, set())
    expect(not f, "the policy held an inner helper inside its parent to CCV_NGD_INNER: %s" % f)
    #    A register that drives an output is held, on every path it starts,
    #    to that output's required time (NGD-7, Daniel, 2026-10-19). a_q
    #    drives y and w and, 15.9 NGD away, the flop p_q: refused, by its RTL
    #    name; passing with y and w required at 18, not with y alone (w's 12
    #    holds); passing with both observation ports. Split into two copies
    #    each (* keep *), it passes; split bare, synthesis merges them and it
    #    is refused. A flop whose only long path is to an output over its own
    #    budget is NGD-2's alone (ngd_fx_out, above).
    sf = ["%s/ngd_fx_shared.sv" % FIX]
    sh, sp, sb = (fixture("fx_" + m[7:], m, sf) for m in
                  ("ngd_fx_shared", "ngd_fx_split", "ngd_fx_split_bare"))
    for x in (sh, sp, sb):
        x.measure()
    expect(keys(sh) == {"NGD-7 a_q"}, "a register driving an output and a flop 15.9 NGD away "
           "passed, or was not named for its register: %s" % findings(sh, none))
    v7 = finding_value(sh, none, "NGD-7 a_q")
    expect(v7 is not None and v7 > PORT, "NGD-7 a_q has no depth for the fanout ratchet to cap: "
           "%s" % v7)
    req = dict(sig, required=18)
    late = {("ngd_fx_shared", p): dict(req) for p in ("y", "w")}
    expect("NGD-7 a_q" not in keys(sh, Budgets(extra=late)),
           "a register was held under its outputs' required times: %s"
           % findings(sh, Budgets(extra=late)))
    one = Budgets(extra={("ngd_fx_shared", "y"): dict(req)})
    expect("NGD-7 a_q" in keys(sh, one),
           "a register driving two outputs was held to the looser one: %s" % findings(sh, one))
    obs = Budgets(extra={("ngd_fx_shared", p): dict(sig, observation=True) for p in ("y", "w")})
    expect("NGD-7 a_q" not in keys(sh, obs),
           "a register driving only observation ports was held to them: %s" % findings(sh, obs))
    expect(not keys(sp) and sp.t.nflops > sh.t.nflops,
           "a register split into two (* keep *) copies was refused, or merged: %s, %d flops"
           % (findings(sp, none), sp.t.nflops))
    expect(keys(sb) == {"NGD-7 a_q"} and sb.t.nflops == sh.t.nflops,
           "copies not marked (* keep *) were not merged back and refused: %s, %d flops"
           % (findings(sb, none), sb.t.nflops))
    # 5. Budget files refused: one whose module is not its file name's, one
    #    for a module that is not a design module, an entry on a port the
    #    module lacks, an entry naming both an arrival and a required time,
    #    an entry with no why.
    work = os.path.join(BUILD, "fx_budgets")
    os.makedirs(work, exist_ok=True)

    def bfile(fname, d):
        path = os.path.join(work, fname)
        json.dump(d, open(path, "w"))
        return Budgets([path]).check([thru], thru_mods)

    good = json.load(open(tf))
    expect(any("not its file name" in x for x in bfile("ngd_fx_other.ngd.json", good)),
           "a budget file named for another module was accepted")
    expect(any("not a design module" in x for x in
               bfile("ngd_fx_gone.ngd.json", dict(good, module="ngd_fx_gone"))),
           "a budget file for a module that does not exist was accepted")
    entry = dict(good["ports"]["a"])
    expect(any("has no input port" in x for x in
               bfile("ngd_fx_thru.ngd.json", dict(good, ports={"nope": entry}))),
           "a budget for a port the module lacks was accepted")
    expect(any("not exactly one of" in x for x in
               bfile("ngd_fx_thru.ngd.json", dict(good, ports={"a": dict(entry, required=9)}))),
           "a budget naming both an arrival and a required time was accepted")
    entry_nowhy = {k: v for k, v in entry.items() if k != "why"}
    expect(any("no why" in x for x in
               bfile("ngd_fx_thru.ngd.json", dict(good, ports={"a": entry_nowhy}))),
           "a budget with no why was accepted")
    expect(any("observation is true" in x for x in
               bfile("ngd_fx_thru.ngd.json", dict(good, ports={"y": dict(sig, observation=1)}))),
           "an observation entry not true was accepted")
    #    And inner helpers refused: one with port budgets, one with flops,
    #    one with no why.
    expect(any("has no port budgets" in x for x in
               bfile("ngd_fx_thru.ngd.json", dict(good, inner=True, **sig))),
           "an inner helper with port budgets was accepted")
    f = Budgets(inner={"ngd_fx_ok": dict(sig)}).check([ok], {"ngd_fx_ok": "f"})
    expect(any("has flops" in x for x in f), "an inner helper with flops was accepted: %s" % f)
    f = Budgets(inner={"ngd_fx_thru": {"by": "selftest", "date": "2026-10-18"}}).check(
        [thru], thru_mods)
    expect(any("with no why" in x for x in f), "an inner helper with no why was accepted")
    # 6. The ratchet: a listed finding excused; one that now passes, or one
    #    outside the baseline, refused; a module with no unit, refused.
    us = [fx["ngd_fx_out"], fx["ngd_fx_ok"]]
    mods = {"ngd_fx_out": "f", "ngd_fx_ok": "f"}
    base = {("ngd_fx_out", "NGD-2 y"), ("ngd_fx_ok", "NGD-2 y")}
    fails = policy(us, none, {"ngd_fx_out": ["NGD-2 y"]}, mods, base)
    expect(not fails, "a ratcheted finding was not excused: %s" % fails)
    fails = policy(us, none, {"ngd_fx_ok": ["NGD-2 y"]}, mods, base)
    expect(any("now meets the rule" in x for x in fails),
           "a ratchet entry that passes stayed on the list")
    fails = policy(us, none, {"ngd_fx_out": ["NGD-2 y"]}, mods, set())
    expect(any("only shrinks" in x for x in fails), "the ratchet grew")
    fails = policy(us, none, {}, dict(mods, ngd_fx_lost="f"), base)
    expect(any("ngd_fx_lost" in x and "no timing unit" in x for x in fails),
           "a module with no unit passed")
    # 6b. The fanout ratchet (RA-33; DA, 2026-11-04): a finding at or under
    #     its cap excused; one over it refused; a cap above its baseline, one
    #     not in the baseline, or one on a path that now meets the rule,
    #     refused.
    y = finding_value(fx["ngd_fx_out"], none, "NGD-2 y")
    expect(y is not None and y > PORT, "ngd_fx_out's NGD-2 y has no depth to cap: %s" % y)
    fb = {"ngd_fx_out": {"NGD-2 y": y + 1}, "ngd_fx_ok": {"NGD-2 y": y}}
    fails = policy(us, none, {}, mods, base, {"ngd_fx_out": {"NGD-2 y": y}}, fb)
    expect(not fails, "a finding at its fanout cap was not excused: %s" % fails)
    fails = policy(us, none, {}, mods, base, {"ngd_fx_out": {"NGD-2 y": y - 0.5}}, fb)
    expect(any("fanout ratchet cap" in x for x in fails),
           "a finding over its fanout cap was excused")
    fails = policy(us, none, {}, mods, base, {"ngd_fx_out": {"NGD-2 y": y + 2}}, fb)
    expect(any("above its baseline" in x for x in fails), "a fanout cap rose past its baseline")
    #     DA rev 134: an OOE path's cap may rise past its baseline up to 30
    #     NGD, never past it; any other module's cap still only falls.
    ooe = lambda m: True
    fails = policy(us, none, {}, mods, base, {"ngd_fx_out": {"NGD-2 y": y + 2}}, fb, ooe)
    expect(not fails, "an OOE cap risen within 30 was refused: %s" % fails)
    fails = policy(us, none, {}, mods, base, {"ngd_fx_out": {"NGD-2 y": OOE_RISE_CAP + 0.5}},
                   fb, ooe)
    expect(any("above its baseline" in x for x in fails), "an OOE cap rose past 30")
    expect(ooe_module("ooe_go") and ooe_module("ccv_ooe") and not ooe_module("miu_a2"),
           "ooe_module names the wrong modules")
    fails = policy(us, none, {}, mods, base, {"ngd_fx_out": {"NGD-2 y": y}}, {})
    expect(any("the list only shrinks" in x for x in fails), "the fanout ratchet grew")
    fails = policy(us, none, {}, mods, base, {"ngd_fx_out": {"NGD-2 y": y},
                                              "ngd_fx_ok": {"NGD-2 y": y}}, fb)
    expect(any("ngd_fx_ok" in x and "now meets the rule" in x for x in fails),
           "a fanout ratchet entry that passes stayed on the list")
    #     A module timed by two units is seeded at the deeper one's depth,
    #     whichever unit comes first, and that cap excuses both.
    deep = copy.copy(fx["ngd_fx_out"])
    deep.t = copy.copy(deep.t)
    deep.t.ro = dict(deep.t.ro, y=y + 3)
    pair = [deep, fx["ngd_fx_out"]]
    for order in (pair, pair[::-1]):
        c = fanout_caps(order, none, {}, {}).get("ngd_fx_out", {}).get("NGD-2 y")
        expect(c is not None and c >= y + 3 - EPS,
               "a module with two units was seeded at the shallower one's depth: %s" % c)
    c = fanout_caps(pair, none, {}, {})
    fails = policy(pair + [u for u in us if u.module != "ngd_fx_out"], none, {}, mods, base,
                   c, c)
    expect(not any("fanout ratchet cap" in x for x in fails),
           "a two-unit module's seed did not excuse both units: %s" % fails)
    # 6c. The interim caps (pf55, DA 2026-12-02, OI-318): a finding within
    #     its cap excused, over a fanout cap on the same key too; the worst of
    #     a module's units held to it; over it, above its baseline, outside
    #     it, or met, refused.
    ib = {"ngd_fx_out": {"NGD-2 y": y + 3}}
    rest = [u for u in us if u.module != "ngd_fx_out"]
    fails = policy(us, none, {}, mods, base, interim={"ngd_fx_out": {"NGD-2 y": y}},
                   interim_base=ib)
    expect(not fails, "a finding at its interim cap was not excused: %s" % fails)
    fails = policy(us, none, {}, mods, base, {"ngd_fx_out": {"NGD-2 y": y - 0.5}}, fb,
                   interim={"ngd_fx_out": {"NGD-2 y": y}}, interim_base=ib)
    expect(not any("ngd_fx_out" in x and "cap" in x and "over" in x for x in fails),
           "an interim cap did not take precedence over a fanout cap: %s" % fails)
    fails = policy(pair + rest, none, {}, mods, base, interim={"ngd_fx_out": {"NGD-2 y": y + 1}},
                   interim_base=ib)
    expect(any("interim ratchet" in x and "over its cap" in x for x in fails),
           "interim control: the deeper of two units was not held to its cap")
    fails = policy(us, none, {}, mods, base, interim={"ngd_fx_out": {"NGD-2 y": y - 0.5}},
                   interim_base=ib)
    expect(any("interim ratchet" in x and "over its cap" in x for x in fails),
           "interim control: a finding over its cap was excused")
    fails = policy(us, none, {}, mods, base, interim={"ngd_fx_out": {"NGD-2 y": y + 4}},
                   interim_base=ib)
    expect(any("interim ratchet" in x and "above its baseline" in x for x in fails),
           "interim control: a cap rose past its baseline")
    fails = policy(us, none, {}, mods, base, interim={"ngd_fx_out": {"NGD-2 y": y}},
                   interim_base={})
    expect(any("interim ratchet" in x and "not in its baseline" in x for x in fails),
           "interim control: a cap outside its baseline")
    fails = policy(us, none, {}, mods, base, interim={"ngd_fx_out": {"NGD-2 y": y},
                                                      "ngd_fx_ok": {"NGD-2 y": y}},
                   interim_base=dict(ib, ngd_fx_ok={"NGD-2 y": y}))
    expect(any("interim ratchet" in x and "ngd_fx_ok" in x and "now meets the rule" in x
               for x in fails), "interim control: a met entry stayed on the list")
    # 6d. The flow caps (Yosys 0.71 / read_slang, Daniel 2026-12-07): as the
    #     interim's, and over an interim cap on the same key too.
    fails = policy(us, none, {}, mods, base, flow={"ngd_fx_out": {"NGD-2 y": y}},
                   flow_base=ib)
    expect(not fails, "a finding at its flow cap was not excused: %s" % fails)
    fails = policy(us, none, {}, mods, base, interim={"ngd_fx_out": {"NGD-2 y": y - 0.5}},
                   interim_base=ib, flow={"ngd_fx_out": {"NGD-2 y": y}}, flow_base=ib)
    expect(not any("over its cap" in x for x in fails),
           "a flow cap did not take precedence over an interim cap: %s" % fails)
    fails = policy(pair + rest, none, {}, mods, base, flow={"ngd_fx_out": {"NGD-2 y": y + 1}},
                   flow_base=ib)
    expect(any("flow ratchet" in x and "over its cap" in x for x in fails),
           "flow control: the deeper of two units was not held to its cap")
    fails = policy(us, none, {}, mods, base, flow={"ngd_fx_out": {"NGD-2 y": y - 0.5}},
                   flow_base=ib)
    expect(any("flow ratchet" in x and "over its cap" in x for x in fails),
           "flow control: a finding over its cap was excused")
    fails = policy(us, none, {}, mods, base, flow={"ngd_fx_out": {"NGD-2 y": y + 4}},
                   flow_base=ib)
    expect(any("flow ratchet" in x and "above its baseline" in x for x in fails),
           "flow control: a cap rose past its baseline")
    fails = policy(us, none, {}, mods, base, flow={"ngd_fx_out": {"NGD-2 y": y}},
                   flow_base={})
    expect(any("flow ratchet" in x and "not in its baseline" in x for x in fails),
           "flow control: a cap outside its baseline")
    fails = policy(us, none, {}, mods, base, flow={"ngd_fx_out": {"NGD-2 y": y},
                                                   "ngd_fx_ok": {"NGD-2 y": y}},
                   flow_base=dict(ib, ngd_fx_ok={"NGD-2 y": y}))
    expect(any("flow ratchet" in x and "ngd_fx_ok" in x and "now meets the rule" in x
               for x in fails), "flow control: a met entry stayed on the list")
    # 7. The assembled block from its budget files, level by level: a
    #    driver required at 14 straight into a receiver arriving at 15
    #    converges; with the driver's budget moved to 16 it does not. Logic
    #    between the two children, touching no flop of the parent's, is
    #    refused (NGD-5), the parent's own or an inner helper's; an inner
    #    helper before the parent's flop is the parent's logic, and passes,
    #    where cut out at its default ports it would not.
    files = ["%s/ngd_fx_blk.sv" % FIX]
    bfiles = [os.path.join(ROOT, FIX, "ngd_fx_%s.ngd.json" % m) for m in ("bsrc", "bdst")]
    fb = Budgets(bfiles)
    fi = Budgets(bfiles + [os.path.join(ROOT, FIX, "ngd_fx_inner.ngd.json")])

    def msgs(f):
        return [m for _, m in f]
    f = msgs(converge("fx_asm_ok", "ngd_fx_asm_ok", files, [], fb))
    expect(not f, "budgets that converge were refused: %s" % f)
    late = Budgets(extra={("ngd_fx_bsrc", "y"): dict(fb.e[("ngd_fx_bsrc", "y")], required=16),
                          ("ngd_fx_bdst", "a"): fb.e[("ngd_fx_bdst", "a")]})
    f = msgs(converge("fx_asm_late", "ngd_fx_asm_ok", files, [], late))
    expect(any("do not converge" in x for x in f),
           "a driver required after its receiver's arrival passed: %s" % f)
    #    The parent's wire carries the fanout term on its own net's pins
    #    (RA-33): budgets that meet exactly, a driver required at 15 into
    #    receivers arriving at 15, converge with 4 receivers on the net and
    #    not with 8, one INV stage past FO4.
    exact = Budgets(extra={("ngd_fx_bsrc", "y"): dict(fb.e[("ngd_fx_bsrc", "y")], required=15),
                           ("ngd_fx_bdst", "a"): dict(fb.e[("ngd_fx_bdst", "a")], arrival=15)})
    f = msgs(converge("fx_asm_fan4", "ngd_fx_asm_fan", files, [], exact, params={"N": 4}))
    expect(not f, "a wire to 4 receivers, budgets meeting exactly, was refused: %s" % f)
    f = msgs(converge("fx_asm_fan8", "ngd_fx_asm_fan", files, [], exact, params={"N": 8}))
    expect(any("do not converge" in x and "fanout term for the 8 loads" in x for x in f)
           and not any(x.startswith("NGD-5") for x in f),
           "a child's output fanned out to 8 receivers on the parent's net, its budgets "
           "meeting exactly, converged, or was called glue: %s" % f)
    f = msgs(converge("fx_asm_gap", "ngd_fx_asm_gap", files, [], fb))
    expect(any(x.startswith("NGD-5") and "u_src.y to u_dst.a" in x for x in f),
           "glue between two children passed: %s" % f)
    f = msgs(converge("fx_asm_igap", "ngd_fx_asm_inner_gap", files, [], fi))
    expect(any(x.startswith("NGD-5") and "u_src.y to u_dst.a" in x for x in f),
           "an inner helper between two children passed: %s" % f)
    f = msgs(converge("fx_asm_inner", "ngd_fx_asm_inner", files, [], fi))
    expect(not f, "an inner helper before its parent's flop was refused: %s" % f)
    # A parameterised helper's copy carries a hashed name, $paramod$<sha1>
    # \<module>, when its parameter string is long (OI-69): flattened too.
    fp = Budgets(bfiles + [os.path.join(ROOT, FIX, "ngd_fx_pinner.ngd.json")])
    f = msgs(converge("fx_asm_pinner", "ngd_fx_asm_pinner", files, [], fp))
    expect(not f, "a parameterised inner helper was cut out at its ports: %s" % f)
    f = msgs(converge("fx_asm_cut", "ngd_fx_asm_inner", files, [], fb))
    expect(any("do not converge" in x and "u_inn.a" in x for x in f),
           "a helper not declared inner was not cut out at its ports: %s" % f)
    #    Straps (Daniel, 2026-12-19): a tied constant is no start point.
    #    Declared a strap, ngd_fx_in's deep a is no NGD-3 and ngd_fx_thru's a
    #    no NGD-5, where b, undeclared, still is; each undeclared (sections 3
    #    and 4) is found. A strap is a whole input's entry alone: on an
    #    output, beside an arrival, parameter-keyed or not true, refused.
    ssig = {"by": "selftest", "date": "2026-12-19", "why": "the strap control"}
    sk = dict(ssig, strap=True)
    expect("NGD-3 a" not in keys(fx["ngd_fx_in"], Budgets(extra={("ngd_fx_in", "a"): sk})),
           "a strap was a start point for NGD-3")
    ks = keys(thru, Budgets(extra={("ngd_fx_thru", "a"): sk}))
    expect("NGD-5 a>y" not in ks and "NGD-5 b>y" in ks,
           "a strap straight through was NGD-5's, or it excused another input: %s" % ks)
    sb = Budgets(extra={("ngd_fx_thru", "a"): sk})
    expect(not sb.check([thru], thru_mods), "a strap on an input was refused: %s"
           % sb.check([thru], thru_mods))
    for ent, why in ((("y", sk), "has no input port y"),
                     (("a", dict(sk, arrival=0.0)), "not exactly one of"),
                     (("a", [dict(sk, when={"N": 1})]), "never parameter-keyed"),
                     (("a", dict(ssig, strap="yes")), "strap is true or absent")):
        got = Budgets(extra={("ngd_fx_thru", ent[0]): ent[1]}).check([thru], thru_mods)
        expect(any(why in x for x in got), "strap control (%s): %s" % (why, got))
    expect(block_straps("b", "ngd_fx_thru", sb) and not block_straps("b", "ngd_fx_thru", none),
           "strap control: a strap on a block's own port passed, or a port that is none failed")
    #    The tie (strap_ties, in each level's converge): constants and the
    #    parent's own strap pass, and pid launches nothing; a strap from the
    #    parent's flops, or from a plain input, is refused per instance.
    #    Undeclared, the same parents raise nothing (the declaration is what
    #    is proved).
    sfiles = ["%s/ngd_fx_strap.sv" % FIX]
    st2 = Budgets(extra={("ngd_fx_skid", "id"): sk, ("ngd_fx_strap_ok", "pid"): sk})
    f = msgs(converge("fx_strap_ok", "ngd_fx_strap_ok", sfiles, [], st2))
    expect(not f, "straps tied to constants and to the parent's own strap were refused: %s" % f)
    f = msgs(converge("fx_strap_bad", "ngd_fx_strap_bad", sfiles, [], st2))
    expect(any("strap id of instance u0" in x and "driven by logic" in x for x in f) and
           any("strap id of instance u1" in x and "bits 0,1" in x for x in f),
           "strap control: a strap driven by the parent's flops or input passed: %s" % f)
    #    Through named wires and a level that hands its own strap on
    #    (ngd_fx_strap_wire): a constant by a wire, and a level's strap by a
    #    wire to its child, pass; logic before the tie (an xor with 0), and
    #    a live input handed down a level, are refused.
    st3 = Budgets(extra={("ngd_fx_skid", "id"): sk, ("ngd_fx_strap_mid", "mid"): sk})
    f = msgs(converge("fx_strap_wire", "ngd_fx_strap_wire", sfiles, [], st3))
    expect(not any("instance w0 " in x or "instance w1 " in x for x in f) and
           any("instance w2 " in x and "driven by logic" in x for x in f) and
           any("instance w3 " in x and "driven by logic" in x for x in f),
           "strap control: a tie by a wire or a level was refused, or logic before a tie, "
           "or a live input down a level, passed: %s" % f)
    f = msgs(converge("fx_strap_none", "ngd_fx_strap_bad", sfiles, [], none))
    expect(not any("strap" in x for x in f), "an undeclared port was held as a strap: %s" % f)
    #    The cover (strap_cover, Daniel's "validate once top level
    #    construction is done"): a block read records each strap it checked
    #    at an instance; the parent's own pid is no instance's, so it is
    #    unproven: pending while its block is unassembled, a failure once it
    #    is, proven once seen.
    global STRAP_SEEN
    STRAP_SEEN = set()
    try:
        converge("fx_strap_cov", "ngd_fx_strap_ok", sfiles, [], st2)
        seen = STRAP_SEEN
    finally:
        STRAP_SEEN = None
    expect(seen == {("ngd_fx_skid", "id")}, "strap cover: the instances checked were %s" % seen)
    smods = {"ngd_fx_skid": "x", "ngd_fx_strap_ok": "x"}
    bo = lambda m: "fx"
    l, f = strap_cover(st2, smods, {"fx"}, seen, block_of=bo)
    expect(len(f) == 1 and "ngd_fx_strap_ok.pid" in f[0] and "no instance" in f[0]
           and "1 proven" in l[0],
           "strap control: a strap no assembled block ties passed: %s %s" % (l, f))
    l, f = strap_cover(st2, smods, set(), seen, block_of=bo)
    expect(not f and "1 pending" in l[0] and "until ccv_fx is assembled" in l[0],
           "strap cover: a strap of an unassembled block was not pending: %s %s" % (l, f))
    l, f = strap_cover(st2, smods, {"fx"}, seen | {("ngd_fx_strap_ok", "pid")}, block_of=bo)
    expect(not f and "2 proven" in l[0], "strap cover: proven straps failed: %s %s" % (l, f))
    #    Parameter-keyed budgets (RI-86, TI-702): a port's entry a list,
    #    the first whose "when" matches the instance's (or the unit's)
    #    parameters, else the fallback. ngd_fx_psrc's y at F 0 is a flop,
    #    required 0; the fallback 20 (a flopped end's credit from logic).
    #    In a parent, the F 0 instance's y starts at 0 and converges through
    #    a 16-bit add; held to the old single 20 it must not (the control);
    #    the default F 1 instance, wired straight in, takes the fallback.
    #    A list with no fallback that nothing matches, and a "when" on a
    #    parameter the module lacks, are refused.
    wfiles = ["%s/ngd_fx_psrc.sv" % FIX, "%s/ngd_fx_when.sv" % FIX]
    wsig = {"by": "selftest", "date": "2026-12-01", "why": "the parameter-keyed control"}
    w0 = dict(wsig, when={"F": 0}, required=0.0)
    wfall = dict(wsig, required=20.0)

    def wb(entry):
        return Budgets(extra={("ngd_fx_psrc", "y"): entry})
    f = msgs(converge("fx_when_deep", "ngd_fx_when_deep", wfiles, [], wb([w0, wfall])))
    expect(not f, "a child's flop output keyed to required 0 by its parameters did not "
           "converge: %s" % f)
    f = msgs(converge("fx_when_old", "ngd_fx_when_deep", wfiles, [], wb(wfall)))
    expect(any("do not converge" in x or "reaches a flop" in x for x in f),
           "a FLOPPED 0 style child held to the old single required 20 converged (the "
           "control): %s" % f)
    f = msgs(converge("fx_when_wire", "ngd_fx_when_wire", wfiles, [], wb([w0, wfall])))
    expect(not f, "the fallback entry was not taken at the default parameter: %s" % f)
    for tag, entry, what, why in (
            ("nomatch", [w0], "no entry matches", "a list with no fallback that no entry "
             "matches"),
            ("unknown", [dict(w0, when={"G": 0}), wfall], "not a parameter of",
             "a \"when\" naming a parameter the module lacks")):
        try:
            converge("fx_when_" + tag, "ngd_fx_when_wire", wfiles, [], wb(entry))
            got = None
        except SystemExit as e:
            got = str(e)
        expect(got is not None and what in got, "%s was not refused: %s" % (why, got))
    #    The same at a unit alone, and Budgets.check (NGD-4) on the list.
    wu = {}
    for fv in (0, 1):
        wu[fv] = fixture("fx_when_u%d" % fv, "ngd_fx_psrc", ["%s/ngd_fx_psrc.sv" % FIX])
        wu[fv].spec["params"] = {"F": fv}
        wu[fv].measure()
    wmod = {"ngd_fx_psrc": "f"}

    def wkeys(u, entry):
        return [k for k, _ in findings(u, wb(entry))]
    expect(wkeys(wu[0], [w0, wfall]) == [] and wkeys(wu[1], [w0, wfall]) == [],
           "a unit's parameter-keyed budgets refused a compliant unit: %s %s"
           % (wkeys(wu[0], [w0, wfall]), wkeys(wu[1], [w0, wfall])))
    expect("NGD-2 y" in wkeys(wu[1], [dict(w0, when={"F": 1}), wfall]),
           "an entry matched by a unit's parameters (F 1, y one gate after its flops, "
           "required 0) was not applied: %s" % wkeys(wu[1], [dict(w0, when={"F": 1}), wfall]))
    expect(not wb([w0, wfall]).check([wu[0], wu[1]], wmod),
           "a well-formed parameter-keyed budget was refused: %s"
           % wb([w0, wfall]).check([wu[0], wu[1]], wmod))
    for entry, what, why in (
            ([w0], "no entry matches", "a list no unit's parameters match, with no fallback"),
            ([dict(w0, when={"G": 0}), wfall], "not a parameter of",
             "a \"when\" on a parameter the module lacks"),
            ([wfall, w0], "it is the last", "a fallback before another entry"),
            ([dict(w0, carries="x")], "never a lead field", "a list carrying a lead field")):
        f = wb(entry).check([wu[0], wu[1]], wmod)
        expect(any(what in x for x in f), "Budgets.check: %s was accepted: %s" % (why, f))
    #    The design's own: ccv_common_cr_dst's credit at FLOPPED 0 a flop
    #    (required 0), FLOPPED 1 as before (required 20).
    cb = Budgets.load()
    for port in ("credit_o", "credit_n"):
        expect(cb.required("ccv_common_cr_dst", port, {"FLOPPED": 0, "PULSE": 0}) == 0.0
               and cb.required("ccv_common_cr_dst", port, {"FLOPPED": 1, "PULSE": 0}) == 20.0,
               "ccv_common_cr_dst.%s: not required 0 at FLOPPED 0 and 20 at FLOPPED 1" % port)
    #    A unit's own level is checked the same way, for the ratchet: glue
    #    in a module with children is its finding, keyed by the pins.
    blk = {m: "f" for m in ("ngd_fx_bsrc", "ngd_fx_bdst", "ngd_fx_inner", "ngd_fx_asm_gap",
                            "ngd_fx_asm_inner")}
    u = fixture("fx_ugap", "ngd_fx_asm_gap", files)
    u.measure(budgets=fb, modules=blk)
    expect("NGD-5 u_src.y>u_dst.a" in keys(u, fb), "a unit's glue passed: %s" % u.h)
    #    Each unit's work directory and its levels' go once it is measured
    #    (DA, 2026-11-09), and nothing measured changes: the same unit with
    #    CCV_KEEP_UNIT_BUILD=1 keeps both, without it leaves neither, and
    #    the two read the same findings, depths and cg.unit_key.
    runs, was = {}, os.environ.get("CCV_KEEP_UNIT_BUILD")
    try:
        for keep in ("1", "0"):
            os.environ["CCV_KEEP_UNIT_BUILD"] = keep
            x = fixture("fx_ugap_keep%s" % keep, "ngd_fx_asm_gap", files)
            for d in ("u_", "h_u_"):
                shutil.rmtree(os.path.join(BUILD, d + x.name), ignore_errors=True)
            x.measure(budgets=fb, modules=blk)
            runs[keep] = x
    finally:
        if was is None:
            os.environ.pop("CCV_KEEP_UNIT_BUILD", None)
        else:
            os.environ["CCV_KEEP_UNIT_BUILD"] = was
    kept, gone = runs["1"], runs["0"]

    def as_read(x):
        return (sorted(str(f).replace(x.name, "U") for f in findings(x, fb)),
                x.t.rr, x.t.ir, x.t.ro, x.t.io, cg.unit_key(x.spec, x.t.key_info))
    expect(os.path.isfile(kept.jf) and glob.glob(os.path.join(BUILD, "h_u_" + kept.name, "*",
                                                               "one.json")),
           "with CCV_KEEP_UNIT_BUILD=1 a measured unit's work or level directory was removed")
    expect(not os.path.exists(os.path.dirname(gone.jf))
           and not os.path.exists(os.path.join(BUILD, "h_u_" + gone.name)),
           "a measured unit's work or level directory was left: %s" % gone.jf)
    expect(as_read(kept) == as_read(gone),
           "a unit measured with its work directory cleaned reads otherwise than one kept")
    u = fixture("fx_uinner", "ngd_fx_asm_inner", files)
    u.measure(budgets=fi, modules=blk)
    expect(not keys(u, fi), "a unit with only an inner helper inside had findings: %s"
           % findings(u, fi))
    # 8. The assembled block as a sum of parts (Daniel, 2026-11-06): no
    #    whole-block pass, so each control the flattened pass held is held
    #    by the parts. Each child is measured by a unit at the parameters
    #    the block gives it.
    def funit(n, mod, params):
        x = fixture(n, mod, files)
        x.spec["params"] = params
        x.measure()
        return x
    src2, dst2 = funit("fx_src2", "ngd_fx_src", {"W": 2}), funit("fx_dst2", "ngd_fx_dst", {"W": 2})
    src8, dst8 = funit("fx_src8", "ngd_fx_src", {"W": 8}), funit("fx_dst8", "ngd_fx_dst", {"W": 8})
    _, f = block_check("fx_ok", "ngd_fx_blk_ok", files, [], none, [src2, dst2])
    expect(not f, "a compliant assembled block failed: %s" % f)
    #    Flop to flop over the stage across two modules (two 8-bit
    #    multiplies in series): the flattened pass timed it whole; by parts,
    #    each unit is over its default port (NGD-2 on y, NGD-3 on a), and
    #    with budgets that let each unit pass alone, the block's budgets do
    #    not converge. Either way it fails.
    expect("NGD-2 y" in keys(src8) and "NGD-3 a" in keys(dst8),
           "8-bit multiplies at default ports passed their units: %s, %s"
           % (keys(src8), keys(dst8)))
    ro_y, ir_a = src8.t.ro["y"], dst8.t.ir["a"]
    why = {"by": "selftest", "date": "2026-11-06", "why": "control"}
    loose = Budgets(extra={("ngd_fx_src", "y"): dict(why, required=math.ceil(ro_y * 10) / 10),
                           ("ngd_fx_dst", "a"): dict(why, arrival=math.floor(
                               (STAGE - ir_a) * 10) / 10)})
    _, f = block_check("fx_long", "ngd_fx_blk_long", files, [], loose, [src8, dst8])
    expect(not {"NGD-2 y", "NGD-3 a"} & (keys(src8, loose) | keys(dst8, loose))
           and any("block fx_long" in x and "do not converge" in x and "u_src.y" in x
                   for x in f),
           "a path over the stage across two modules, %.1f + %.1f NGD, passed with budgets "
           "each unit meets: %s" % (ro_y, ir_a, f))
    _, f = block_check("fx_comb", "ngd_fx_blk_comb", files, [], none, [])
    expect(any("output o is not straight from a flop" in x for x in f),
           "a block output driven through logic passed: %s" % f)
    _, f = block_check("fx_deep_in", "ngd_fx_blk_deepin", files, [], none, [])
    expect(any("input i" in x and "carries no logic" in x for x in f),
           "a block input deep before its flop passed: %s" % f)
    _, f = block_check("fx_one_in", "ngd_fx_blk_onein", files, [], none, [])
    expect(any("input i" in x and "carries no logic" in x for x in f),
           "a block input one gate before its flop passed (within the old 12-NGD port "
           "budget, not within a crossing): %s" % f)
    #    The boundary through a child: an output wired from a child's pin
    #    that is logic after the child's flops fails, by the child's unit;
    #    so does an input wired into a child's pin that is logic before its
    #    flop. (fx_ok's output, wired from u_dst.q, a flop, passes.)
    _, f = block_check("fx_kidout", "ngd_fx_blk_kidout", files, [], none, [src2])
    expect(any("output o is not straight from a flop" in x and "u_src.y" in x
               and "unit fx_src2" in x for x in f),
           "a block output wired from a child's pin after logic passed: %s" % f)
    _, f = block_check("fx_kidin", "ngd_fx_blk_kidin", files, [], none, [dst2])
    expect(any("input i" in x and "u_dst.a" in x and "unit fx_dst2" in x for x in f),
           "a block input wired into a child's pin before logic passed: %s" % f)
    #    The fanout term holds at the boundary too: an input wired straight
    #    into 8 children's flops is a buffer tree before them, not straight
    #    into one; into 4 it passes.
    reg = funit("fx_reg", "ngd_fx_reg", {})
    _, f = block_check("fx_fanin4", "ngd_fx_blk_fanin", files, [], none, [reg], params={"N": 4})
    expect(not f, "an input wired straight into 4 children's flops was refused: %s" % f)
    _, f = block_check("fx_fanin8", "ngd_fx_blk_fanin", files, [], none, [reg], params={"N": 8})
    expect(any("input i" in x and "fanned out to 8 loads" in x for x in f),
           "an input fanned out to 8 children's flops on the parent's net passed as "
           "straight into a flop: %s" % f)
    #    Coverage: an instance no unit times at its parameters fails, naming
    #    the module and the parameters (here, units at W=8 only).
    _, f = block_check("fx_ok_nou", "ngd_fx_blk_ok", files, [], none, [src8, dst8])
    expect(any("ngd_fx_src #(W=2)" in x and "no timing unit at its parameters" in x
               and "W=8" in x for x in f)
           and any("ngd_fx_dst #(W=2)" in x for x in f),
           "a block instance at parameters no unit times passed: %s" % f)
    #    The hidden stage at a flopped end (AR's rev 310): inside a
    #    wrapper, a block port taken whole straight from (c, sending) or
    #    into (r, receiving) the block's own flops is a second register
    #    beside the wrapper's boundary flop. At no-flop ends it passes, and
    #    a port with logic on one bit passes (per port, not per bit).
    hid = [("c", "src", True), ("r", "dst", True)]
    _, f = block_check("fx_hid", "ngd_fx_hwrp_reg", files, [], none, [],
                       block="ngd_fx_hblk_reg", ends=hid)
    expect(len(f) == 2 and any("c is taken whole straight from flops at a flopped sending"
                               in x for x in f)
           and any("r is taken whole straight into flops at a flopped receiving" in x
                   for x in f),
           "a block port taken whole straight from or into its flops at a flopped end "
           "passed: %s" % f)
    _, f = block_check("fx_hid_nf", "ngd_fx_hwrp_reg", files, [], none, [],
                       block="ngd_fx_hblk_reg", ends=[(c, r, False) for c, r, _ in hid])
    expect(not f, "a block's registered ports at no-flop ends were refused: %s" % f)
    _, f = block_check("fx_hid_mix", "ngd_fx_hwrp_mix", files, [], none, [],
                       block="ngd_fx_hblk_mix", ends=hid)
    expect(not f, "ports with logic on one bit at flopped ends were refused as hidden "
           "stages: %s" % f)
    #    A slotted channel's ports carry _c<n> (605f39e): the same registers
    #    on c_c0 and r_c0 are refused the same way.
    _, f = block_check("fx_hid_c0", "ngd_fx_hwrp_c0", files, [], none, [],
                       block="ngd_fx_hblk_c0", ends=hid)
    expect(len(f) == 2 and any("c_c0 is taken whole straight from flops at a flopped "
                               "sending" in x for x in f)
           and any("r_c0 is taken whole straight into flops at a flopped receiving" in x
                   for x in f),
           "a _c<n> block port taken whole straight from or into its flops at a "
           "flopped end passed: %s" % f)
    #    The one-cell capture (AR's rev 326, re:RI-22 (3)): an input taken
    #    by a flop under its own synchronous reset, the flopped reset (MODE
    #    0), and an enable from the child's own flops too (1), is straight
    #    in, though its timed depth is the reset AND's; one gate more (2),
    #    the reset port itself (3, RST-1) or an enable from an input (4,
    #    CG-5) is logic, and refused.
    for mode, straight_in in ((0, True), (1, True), (2, False), (3, False), (4, False)):
        cu = funit("fx_cap%d" % mode, "ngd_fx_cap", {"MODE": mode})
        _, f = block_check("fx_cap%d" % mode, "ngd_fx_blk_cap", files, [], none, [cu],
                           params={"MODE": mode})
        if straight_in:
            expect(not f and cu.t.ir.get("a", NEG) > EPS and "a" in cu.t.capture,
                   "a one-cell capture (MODE %d, %.1f NGD timed) was refused at the "
                   "boundary, or tests nothing: %s" % (mode, cu.t.ir.get("a", NEG), f))
        else:
            expect(any("input i does not go straight into a flop" in x for x in f)
                   and "a" not in cu.t.capture,
                   "a capture with more than its flop's own reset or own-flop enable "
                   "(MODE %d) passed as straight into a flop: %s" % (mode, f))
    #    A zero-cycle end of the second kind (AR's rev 326): listed, its
    #    payload is held to the receiving block's input budget, 12 by
    #    default: a 2-bit multiply before the flop passes, an 8-bit one does
    #    not, and does once the block's budget file gives the port that
    #    much; unlisted, the same end is held straight in, and refused.
    zarr = math.floor((STAGE - dst8.t.ir["a"]) * 10) / 10
    zb = Budgets(extra={("ngd_fx_zblk", "r_payload"): dict(why, arrival=zarr)})
    for tag, w, bud, b, want in (("z2", 2, {"r"}, none, None),
                                 ("z2_nf", 2, set(), none, "does not go straight into a flop"),
                                 ("z8", 8, {"r"}, none, "held to its port budget"),
                                 ("z8_wide", 8, {"r"}, zb, None)):
        _, f = block_check("fx_" + tag, "ngd_fx_zwrp", files, [], b, [dst2, dst8],
                           block="ngd_fx_zblk", params={"W": w}, ends=[], budgeted=bud)
        if want is None:
            expect(not f, "a second-kind end within its port budget (%s) was refused: %s"
                   % (tag, f))
        else:
            expect(any("input r_payload" in x and want in x for x in f),
                   "a second-kind end's logic (%s) passed, or failed otherwise: %s" % (tag, f))
    #    A no-flop sending end's credit input budgeted alone (AR 442 (1),
    #    AR 487): listed, held to the block's input budget for it, as the
    #    second kind's data; unlisted, straight in, and refused.
    zcb = Budgets(extra={("ngd_fx_cblk", "r_credit"): dict(why, arrival=zarr)})
    for tag, w, cbud, b, want in (("c2", 2, {"r"}, none, None),
                                  ("c2_nf", 2, set(), none, "does not go straight into a flop"),
                                  ("c8", 8, {"r"}, none, "credit held to its port budget"),
                                  ("c8_wide", 8, {"r"}, zcb, None)):
        _, f = block_check("fx_" + tag, "ngd_fx_cwrp", files, [], b, [dst2, dst8],
                           block="ngd_fx_cblk", params={"W": w}, ends=[], budgeted=set(),
                           credit_budgeted=cbud)
        if want is None:
            expect(not f, "a budgeted credit input within its port budget (%s) was refused: %s"
                   % (tag, f))
        else:
            expect(any("input r_credit" in x and want in x for x in f),
                   "a credit input's logic (%s) passed, or failed otherwise: %s" % (tag, f))
    #    A second-kind link's sending end (AR 630, amending AR's rev 326):
    #    listed and given a "required" in its block's budget file, each
    #    slot's port is held from the block's flops to the wrapper's port to
    #    it: a 2-bit multiply after the flop passes within it, an 8-bit one
    #    does not. Listed with no budget, it stays straight from a flop; a
    #    budget on an ordinary no-flop sending end (unlisted) excuses
    #    nothing; and an input running straight through to a budgeted port
    #    is refused whatever its depth.
    #    A second-kind link's sending end (AR 630, amending AR's rev 326;
    #    TI-1006): given a budget in params/links.json, each slot's port is
    #    held from the block's flops to the wrapper's port to it: a 2-bit
    #    multiply after the flop passes within it, an 8-bit one does not, nor
    #    does the 2-bit one at a budget of 0. Unlisted, it stays straight
    #    from a flop, and a "required" in the block's budget file excuses
    #    nothing; an input running straight through to a budgeted port is
    #    refused whatever its depth.
    sreq = math.ceil(src2.t.p_ro["y"] * 10 - EPS) / 10
    sreqf = Budgets(extra={("ngd_fx_sblk", "s_payload"): dict(why, required=float(PORT))})
    for tag, w, thr, sbud, b, want in (
            ("s2", 2, 0, {"s": sreq}, none, None),
            ("s2_zero", 2, 0, {"s": 0.0}, none, "NGD after a flop, over its 0"),
            ("s2_off", 2, 0, {}, sreqf, "not straight from a flop"),
            ("s8", 8, 0, {"s": sreq}, none, "NGD after a flop"),
            ("s2_thru", 2, 1, {"s": float(PORT)}, none, "runs straight through from an input")):
        _, f = block_check("fx_" + tag, "ngd_fx_swrp", files, [], b, [src2, src8],
                           block="ngd_fx_sblk", params={"W": w, "T": thr}, ends=[],
                           budgeted=set(), credit_budgeted=set(), send_budgeted=sbud)
        if want is None:
            expect(not f and sreq > EPS,
                   "a second-kind sending end within its budget (%s, %.1f NGD) was refused, "
                   "or tests nothing: %s" % (tag, sreq, f))
        else:
            expect(any("output s_payload" in x and want in x for x in f),
                   "a second-kind sending end's logic (%s) passed, or failed otherwise: %s"
                   % (tag, f))
    #    The repo's own: RCU receives lane_rcu_res and sends none of it;
    #    once links.json budgets LANE's end (TI-1006), it is LANE's at 4.
    rs, ls = rtl_send_budget("rcu"), rtl_send_budget("lane")
    expect("lane_rcu_res" not in rs and ls in ({}, {"lane_rcu_res": 4.0}),
           "rtl_send_budget names the wrong ends: lane %s, rcu %s" % (ls, rs))
    #    Per-field lead budgets at a zero-cycle end (DA tab rev 116: "RCU
    #    in-side 13 on the four lead fields; OOE's out-side on them declared
    #    required 0 ... (0 + 13 <= 25)"). ngd_fx_lblk's lead_f takes a 4-bit
    #    multiply ORed with its input shifted (ngd_fx_dsto: 13.0 NGD on Yosys
    #    0.71, where the multiply alone maps to 12.0): over the port's
    #    default 12 with no field
    #    entry; within the 13 its own arrival 12.0 leaves; over it at 13.7
    #    with one INV stage of fanout (F), the failure naming the field. The
    #    port's budget still holds the payload's other bits: a 4-bit
    #    multiply on them (V 4) fails as those bits, not as lead_f.
    dst4 = funit("fx_dst4", "ngd_fx_dsto", {"W": 4})
    dst2o = funit("fx_dst2o", "ngd_fx_dsto", {"W": 2})
    lf12 = {("ngd_fx_lblk", "r_payload.lead_f"): dict(why, arrival=12.0)}
    for tag, v, fan, b, want in (("l_port", 2, 0, none, "a zero-cycle end held to its port"),
                                 ("l_ok", 2, 0, Budgets(extra=lf12), None),
                                 ("l_fan", 2, 1, Budgets(extra=lf12), "lead field lead_f"),
                                 ("l_rest", 4, 0, Budgets(extra=lf12), "outside the lead")):
        lay = {"r": {"lead_f": (2 * v, 8)}}
        _, f = block_check("fx_" + tag, "ngd_fx_lwrp", files, [], b, [dst2o, dst4],
                           block="ngd_fx_lblk", params={"W": 4, "V": v, "F": fan}, ends=[],
                           budgeted={"r"}, layout=lay)
        if want is None:
            expect(not f and 12 < dst4.t.ir["a"] <= 13,
                   "a lead field within its own budget (%.2f NGD in, arriving at 12) was "
                   "refused, or tests nothing: %s" % (dst4.t.ir["a"], f))
        else:
            expect(len(f) == 1 and "input r_payload" in f[0] and want in f[0]
                   and (tag != "l_fan" or "13.7 NGD in, over the 13" in f[0]),
                   "a lead field over its budget, or the payload's other bits over the "
                   "port's (%s), passed, or failed otherwise: %s" % (tag, f))
    #    The keys: a channel-wide entry covers every slot, a slot's own wins;
    #    a key on no lead field, or an observation, is refused (NGD-4).
    e0, e1 = dict(why, arrival=12.0), dict(why, arrival=11.0)
    lb = Budgets(extra={("m", "r_payload.lead_f"): e0, ("m", "r_s3_payload.lead_f"): e1})
    expect(lb.lead_entries("m", "r_s2_payload") == {"lead_f": e0}
           and lb.lead_entries("m", "r_s3_payload") == {"lead_f": e1}
           and lb.lead_entries("m", "r_s3_valid") == {},
           "per-field keys resolved wrongly by slot: %s, %s"
           % (lb.lead_entries("m", "r_s2_payload"), lb.lead_entries("m", "r_s3_payload")))
    lay = {"r": {"lead_f": (4, 8)}}
    lm = {"ngd_fx_lblk": "f", "m": "f"}
    f = Budgets(extra={**lf12, ("m", "y"): dict(why, required=0.0,
                                                carries="r_s1_payload.lead_f")}).check([], lm, lay)
    expect(not f, "well-formed per-field budgets were refused: %s" % f)
    for ent, want in (({("ngd_fx_lblk", "r_payload.rest"): dict(why, arrival=12.0)},
                       "not a lead field of r"),
                      ({("m", "y"): dict(why, required=0.0, carries="q_payload.lead_f")},
                       "names no channel"),
                      ({("ngd_fx_lblk", "r_payload.lead_f"): dict(why, observation=True)},
                       "an arrival or a required")):
        f = Budgets(extra=ent).check([], lm, lay)
        expect(any(want in x for x in f), "a malformed per-field budget was accepted: %s" % f)
    #    Both sides held (lead_cross): the sender's required 0 against the
    #    receiver's arrival 12 fits (0 + 13 <= 25); required 1 against
    #    arrival 0 does not (1 + 25 > 25); a side not yet declared is a
    #    pending line until both tops are RTL, a failure after; a per-field
    #    budget on a channel that is no second-kind end is refused.
    snd0 = {("m", "y"): dict(why, required=0.0, carries="r_payload.lead_f")}
    rends = {"r": ("snd", "rcv")}
    for tag, ent, rtl, ends_, want in (
            ("ok", {**lf12, **snd0}, set(), rends, None),
            ("sum", {("ngd_fx_lblk", "r_payload.lead_f"): dict(why, arrival=0.0),
                     ("m", "y"): dict(why, required=1.0, carries="r_payload.lead_f")},
             set(), rends, "= 26 > 25"),
            ("half", dict(lf12), set(), rends, None),
            ("half_rtl", dict(lf12), {"snd", "rcv"}, rends, "ccv_snd's sending side declares "
                                                           "no budget"),
            ("off", {**lf12, **snd0}, set(), {}, "not a zero-cycle end of the second kind")):
        ln, f = lead_cross(Budgets(extra=ent), ends=ends_, leads=lay, rtl=rtl)
        if want is None:
            expect(not f and (tag != "half" or any(l.startswith("pending:") for l in ln)),
                   "lead budgets that hold both sides (%s) were refused, or a half not yet "
                   "declared said nothing: %s %s" % (tag, f, ln))
        else:
            expect(f and all(want in x for x in f),
                   "lead budgets that do not hold both sides (%s) passed, or failed otherwise: "
                   "%s" % (tag, f))
    #    Wake (AR's rev 336, RI-25 (4) (b)): kill_valid, on the tap list,
    #    goes into the block clock's wake (ngd_fx_wclk standing for
    #    ccv_common_clk) and straight into kv_q. Its tap, and the x_wake
    #    beside it, are held to 12 into the wake flop: 11.7 passes (N 64, G
    #    32), where the tap off the list is refused as any input into logic;
    #    a step over 12, 12.9 (N 32, G 48), fails both (Yosys 0.71's sizes;
    #    0.33's were N 4, G 8 and N 80, G 5).
    #    The tap excuses only the wake path: glue on kill_valid's data load
    #    (DG) is refused, as is another input, oth, ORed into the wake (OI).
    ktap = {"kill_valid": (("port", "ngd_fx_wclk", "wake"),)}
    for tag, n, g, dg, oi in (("kv", 64, 32, 0, 0), ("kv_13", 32, 48, 0, 0),
                              ("kv_dg", 64, 32, 1, 0), ("kv_oi", 64, 32, 0, 1)):
        wu = funit("fx_wclk_%d_%d" % (n, g), "ngd_fx_wclk", {"N": n, "G": g})
        kp = {"N": n, "G": g, "DG": dg, "OI": oi}
        _, f = block_check("fx_" + tag, "ngd_fx_blk_kv", files, [], none, [wu], params=kp,
                           taps=ktap)
        tapf = [x for x in f if "kill_valid's tap into ngd_fx_wclk.wake" in x]
        kvf = [x for x in f if "input kill_valid does not go straight" in x]
        if tag == "kv":
            expect(not f and 11 < wu.t.ir["wake"] <= PORT,
                   "a wake tap within 12 (%.1f NGD) was refused, or tests nothing: %s"
                   % (wu.t.ir["wake"], f))
            _, f = block_check("fx_kv_off", "ngd_fx_blk_kv", files, [], none, [wu],
                               params=kp, taps={})
            expect(any("input kill_valid does not go straight" in x and "u_clk.wake" in x
                       for x in f),
                   "kill_valid into the wake, off the tap list, passed as straight into a "
                   "flop: %s" % f)
        elif tag == "kv_13":
            expect(len(tapf) == 1 and "12.9 NGD in, over the 12" in tapf[0] and not kvf
                   and any("input x_wake, a wake, reaches a flop 12.9" in x for x in f),
                   "a wake tap, or a *_wake, at 12.9 NGD passed, or failed otherwise: %s" % f)
        elif tag == "kv_dg":
            expect(kvf and not tapf and "u_clk" not in kvf[0],
                   "glue on a tapped input's data load passed, or failed otherwise: %s" % f)
        else:
            expect(any("input oth does not go straight" in x and "u_clk.wake" in x for x in f)
                   and not tapf and not kvf,
                   "an input off the tap list ORed into the wake passed: %s" % f)
    #    A flop endpoint (AR 594 (4): SYU's outbound wake keep flops): with
    #    WK, kill_valid also goes through a wake cone into the block's own
    #    wk_q, WN 64 and WG 32 (11.6 at the block's level) or WN 128 and WG
    #    64 (12.9; ABC's depth is not monotonic in the two: 32 and 48 read
    #    11.1). Listed beside the wake port, 11.6 passes and 12.9 fails as
    #    the tap into wk_q alone; off the list, wk_q's load is an input into
    #    logic before a flop of the block's; glue on the data load (DG) is
    #    still refused beside the endpoint; a flop endpoint naming no flop
    #    of the level is refused, not ignored; and the table keys per block
    #    over "*".
    kwt = {"kill_valid": (("port", "ngd_fx_wclk", "wake"), ("flop", "ngd_fx_blk_kv", "*wk_q"))}
    wu = funit("fx_wclk_64_32", "ngd_fx_wclk", {"N": 64, "G": 32})
    for tag, wn, wg, dg, tp, want in (
            ("kvw", 64, 32, 0, kwt, None),
            ("kvw_13", 128, 64, 0, kwt, "kill_valid's tap into ngd_fx_blk_kv's flops *wk_q, a "
                                        "wake source"),
            ("kvw_off", 64, 32, 0, ktap, "input kill_valid does not go straight"),
            ("kvw_dg", 64, 32, 1, kwt, None),
            ("kvw_none", 64, 32, 0, {"kill_valid": kwt["kill_valid"][:1] + (
                ("flop", "ngd_fx_blk_kv", "nope_*"),)}, "has no such flop")):
        kp = {"N": 64, "G": 32, "DG": dg, "OI": 0, "WK": 1, "WN": wn, "WG": wg}
        _, f = block_check("fx_" + tag, "ngd_fx_blk_kv", files, [], none, [wu], params=kp,
                           taps=tp)
        if tag == "kvw":
            expect(not f, "a wake tap into the block's own wake flop within 12 was refused: %s"
                   % f)
        elif tag == "kvw_dg":
            expect(any("input kill_valid does not go straight" in x and "NGD before a flop" in x
                       for x in f),
                   "glue on a tapped input's data load passed beside a flop endpoint: %s" % f)
        elif tag == "kvw_none":
            expect(any(want in x for x in f),
                   "a wake tap's flop endpoint naming no flop was ignored: %s" % f)
        else:
            expect(f and all(want in x for x in f) and (tag != "kvw_13" or "12.9 NGD in" in f[0]),
                   "a wake tap into the block's own flop (%s) passed, or failed otherwise: %s"
                   % (tag, f))
    #    A budgeted broadcast input (AR 594 (3)): kill_valid, off the tap
    #    list, into wk_q 12.9 deep (WN 128, WG 64). Listed, with arrival 12
    #    (13 left) it passes and with 13 (12 left) fails; listed with no
    #    arrival it is refused; an arrival alone, not listed, excuses
    #    nothing (held straight in).
    wkp = {"N": 64, "G": 32, "DG": 0, "OI": 0, "WK": 1, "WN": 128, "WG": 64}
    bsig = {"by": "selftest", "date": "2026-12-21", "why": "control"}
    for tag, arr, lst, want in (("bi", 12.0, True, None),
                                ("bi_13", 13.0, True, "reaches a flop 12.9 NGD in, over the 12"),
                                ("bi_none", None, True, "declares no arrival"),
                                ("bi_off", 12.0, False, "does not go straight")):
        bb = Budgets(extra={} if arr is None else
                     {("ngd_fx_blk_kv", "kill_valid"): dict(bsig, arrival=arr)})
        _, f = block_check("fx_" + tag, "ngd_fx_blk_kv", files, [], bb, [wu], params=wkp,
                           taps={}, inputs={"kill_valid": "control"} if lst else {})
        if want is None:
            expect(not f, "a budgeted broadcast input within its budget was refused: %s" % f)
        else:
            expect(f and all("kill_valid" in x for x in f) and any(want in x for x in f),
                   "a budgeted broadcast input (%s) passed, or failed otherwise: %s" % (tag, f))
    expect(wake_taps("syu")["cru_twake_valid"][1] == ("flop", "ccv_syu", "wake_*_cb04h")
           and wake_taps("rcu") == {"kill_valid": (("port", "ccv_common_clk", "wake"),)}
           and wake_taps("fx", {"*": {"a": 1}, "fx": {"a": 2, "b": 3}}) == {"a": 2, "b": 3},
           "WAKE_TAPS is not keyed per block over \"*\": %s" % wake_taps("syu"))
    #    No child is synthesised: a child with a combinational loop, which
    #    the strict Yosys refuses to synthesise (OI-44), under a parent timed
    #    alone; the same hierarchy synthesised with its children kept, as
    #    converge did before, fails.
    lf = ["%s/ngd_fx_loopkid.sv" % FIX]
    del TIMED_ALONE[:]
    try:
        f = msgs(converge("fx_loopkid", "ngd_fx_blk_loopkid", lf, [], none))
        timed = [src_name(m) for m in TIMED_ALONE]
    except SystemExit as e:
        f, timed = ["converge failed: %s" % str(e)[-300:]], None
    r = run(["yosys", "-q", "-p", "; ".join(cg.read_cmds(lf) + [
        "hierarchy -top ngd_fx_blk_loopkid", "setattr -mod -set keep_hierarchy 1 *",
        "synth -top ngd_fx_blk_loopkid"])])
    expect(not f and timed == ["ngd_fx_blk_loopkid"] and r.returncode != 0,
           "a level's child was synthesised, or the looped child synthesises: converge %s, "
           "levels synthesised %s, whole synthesis exit %d" % (f, timed, r.returncode))
    # 9. ABC's cache (OI-95) misses on every input it reads: the netlist,
    #    the genlib's contents behind the same path, and the script; and a
    #    hit hands back the report and netlist the run wrote.
    #    Against a cache of its own, empty at the start: the gate's may keep
    #    these entries from an earlier run (OI-97).
    cdir = os.path.join(BUILD, "fixture", "abc_cache")
    ccache = os.path.join(cdir, "cache")
    __import__("shutil").rmtree(ccache, ignore_errors=True)
    os.makedirs(cdir, exist_ok=True)
    nb, lib2 = os.path.join(cdir, "t.blif"), os.path.join(cdir, "lib.genlib")
    def blif_of(body):
        with open(nb, "w") as fh:
            fh.write(".model t\n.inputs a b c\n.outputs y\n%s.end\n" % body)
    def abc_delay(how, lib):
        o = os.path.join(cdir, "o.blif")
        if os.path.exists(o):
            os.remove(o)
        r = abc_cached("read_blif %s; read_library %s; strash; %s; print_stats; write_blif %s"
                       % (nb, lib, how, o), nb, o, genlib=lib, cache=ccache)
        m = re.search(r"delay\s*=\s*([\d.]+)", r.stdout)
        return (float(m.group(1)) if m else None), os.path.exists(o)
    shutil_ = __import__("shutil")
    shutil_.copyfile(GENLIB, lib2)
    blif_of(".names a b x\n11 1\n.names x c y\n11 1\n")
    d1, o1 = abc_delay("map", lib2)
    d1b, o1b = abc_delay("map", lib2)
    expect(d1 is not None and o1 and (d1b, o1b) == (d1, o1),
           "an ABC cache hit did not hand back the run's report and netlist (%s, %s)" % (d1, d1b))
    blif_of(".names a b y\n11 1\n")
    d2, _ = abc_delay("map", lib2)
    expect(d2 is not None and d2 < d1, "the ABC cache handed back a map after its netlist "
           "changed (%s then %s)" % (d1, d2))
    blif_of(".names a b x\n11 1\n.names x c y\n11 1\n")
    txt = open(lib2).read()
    with open(lib2, "w") as fh:
        fh.write(re.sub(r"(PIN\s+\S+\s+\S+\s+\S+\s+\S+\s+)([\d.]+)(\s+\S+\s+)([\d.]+)",
                        lambda m: "%s%g%s%g" % (m.group(1), float(m.group(2)) * 3, m.group(3),
                                                float(m.group(4)) * 3), txt))
    d3, _ = abc_delay("map", lib2)
    expect(d3 is not None and d3 > d1, "the ABC cache handed back a map after the genlib "
           "behind its path changed (%s then %s)" % (d1, d3))
    n0 = len(glob.glob(os.path.join(ccache, "abc-*.blif")))
    abc_delay("map -r", lib2)
    expect(len(glob.glob(os.path.join(ccache, "abc-*.blif"))) == n0 + 1,
           "the ABC cache keyed map -r as map")
    macro_selftest(expect)
    for x in bad:
        sys.stderr.write("check-ngd selftest: %s\n" % x)
    if not bad:
        print("  timing pass against ABC, outputs, inputs, the stage, paths straight through, "
              "inner helpers alone and inside a parent, registers shared by an output and the "
              "rest, observation ports, budget files, ratchet, coverage, glue, the assembled "
              "block as a sum of parts, ABC's cache, the fanout term, one-cell captures, "
              "second-kind no-flop ends, per-field lead budgets on both sides, wake taps, "
              "hard macros' pins (%d controls)"
              % checks)
    return 1 if bad else 0


MACRO_FX = "test/macro/sram_fx.sv"
MACRO_FX_BLK = "test/macro/sram_fx_blk.sv"
# The compliant fixture's SRAM, W x D (sram_fx's defaults): 8 KiB, 128 bits
# wide, within an SRAM's shape (MACRO-1; Daniel, 2026-11-17).
FX_SRAM_W, FX_SRAM_D = 128, 512


def macro_unit(name, **params):
    """test/macro/sram_fx.sv at `params`, its macros read -lib as a unit
    names them (cg.macro_files())."""
    return Unit({"name": name, "module": "sram_fx", "files": [MACRO_FX], "params": params,
                 "reset": "rst",
                 "blackbox": {os.path.basename(f)[:-3]: f
                              for f in cg.macro_files() + [cg.ARRAY_CG_FILE]}},
                "selftest")


def macro_selftest(expect):
    """NGD-8 (AR's register rev 344): sram_fx, a 512-word x 128-bit one-port SRAM
    (64 Kibit, every other cycle, whole words) and a 64 x 128 1R1W register
    file with byte enables, passes with its index through
    an adder and its read data into a flop through one XOR (the SRAM's) or
    an XOR tree (the register file's); each pin is
    found, its depths counted. Its controls: the index through a multiply
    (an input pin is an endpoint), the read data through one (what follows
    rdata counts), the pins' own times (macro_pin_selftest), and the same
    arrays inferred as flops, which test NGD-1's choice of the lower map
    (OI-385): map's area recovery puts their read mux over the stage, and
    map -r's netlist meets it, so NGD-1 reads map -r's. In the design an
    array is a macro, a black box to every synthesis; the flop array exists
    only here. A macro has no unit: it is no design module."""
    none = Budgets()
    ok = macro_unit("fx_sram")
    ok.measure()
    pin_in, pin_out = macro_pins(ok.t)
    expect(sorted(pin_out.values()) == ["g_macro.u_rf.rdata", "g_macro.u_sram.rdata"]
           and len(pin_in) == 10,
           "sram_fx's macro pins were not all found: in %s, out %s"
           % (sorted(pin_in.values()), sorted(pin_out.values())))
    k = {x for x, _ in findings(ok, none)}
    expect(not k, "the compliant macro fixture has findings: %s" % findings(ok, none))
    addr = next((p for p, n in pin_in.items() if n == "g_macro.u_sram.addr"), None)
    rd = next((p for p, n in pin_out.items() if n == "g_macro.u_sram.rdata"), None)
    # The SRAM's read data takes one XOR into acc_q (its launch leaves
    # little more; Daniel, 2026-11-17): timed, not deep.
    expect(addr is not None and ok.t.ro.get(addr, NEG) > 4.0 and
           rd is not None and ok.t.ir.get(rd, NEG) > 1.0,
           "sram_fx's index logic to addr, or its rdata to acc_q, was not timed: %s, %s"
           % (ok.t.ro.get(addr), ok.t.ir.get(rd)))
    MACRO_NUMBERS.update(ok=ok.t, addr=ok.t.ro.get(addr), rdata=ok.t.ir.get(rd))
    deep = macro_unit("fx_sram_idx", DEEP_IDX=1)
    deep.measure()
    k = {x for x, _ in findings(deep, none)}
    expect("NGD-8 g_macro.u_sram.addr" in k, "an index over the stage into a macro's addr "
           "passed: %s" % findings(deep, none))
    rdeep = macro_unit("fx_sram_rd", DEEP_RD=1)
    rdeep.measure()
    k = {x for x, _ in findings(rdeep, none)}
    expect("NGD-8 g_macro.u_sram.rdata" in k, "read data over the stage from a macro's rdata "
           "passed: %s" % findings(rdeep, none))
    # The flop array keeps the wide shape (512 bits x 128 words, the same
    # 64 Kibit): the shape limits are a macro's (MACRO-1), and its index
    # fanout over 512 columns is what takes map's netlist over the stage.
    flops = macro_unit("fx_sram_flops", MACRO=0, W=512, D=128)
    flops.measure()
    k = {x for x, _ in findings(flops, none)}
    # Measured (OI-385): map 27.01, map -r 24.10; 128 Kibit reads 30.08 and
    # 24.36, so under the lower map no practical flop array fails the stage,
    # and this fixture no longer shows that one does.
    expect(flops.t.nflops >= 512 * 128 + 64 * 128 and flops.t.rr_area > STAGE + EPS
           and flops.t.rr_r < STAGE - EPS and abs(flops.t.rr - flops.t.rr_r) < EPS
           and "NGD-1" not in k,
           "the macros' arrays inferred as %d flops do not test NGD-1's choice of the "
           "lower map (map %.2f, map -r %.2f, NGD-1 reads %.2f): %s"
           % (flops.t.nflops, flops.t.rr_area, flops.t.rr_r, flops.t.rr,
              findings(flops, none)))
    MACRO_NUMBERS.update(flops=flops.t, deep_idx=deep.t.ro.get(addr),
                         deep_rd=rdeep.t.ir.get(rd))
    # The block's array efficiency (Daniel, 2026-11-17): a block of two
    # sram_fx counts each instance's macros, four in all.
    line, _ = block_check("fx_mac", "ngd_fx_blk_mac", [MACRO_FX, MACRO_FX_BLK],
                          cg.macro_files() + [cg.ARRAY_CG_FILE], none, [ok])
    want = macro_efficiency_text(list(ok.t.macros.values()) * 2)
    expect(want in line and "4 macro(s)" in want, "the block line does not give its array "
           "efficiency, %r: %s" % (want, line))
    MACRO_NUMBERS.update(block=want)
    macro_contract_selftest(expect)
    bist_group_selftest(expect, ok)
    small = macro_unit("fx_sram_small", D=128, W2=128, D2=16)
    small.measure()
    macro_size_selftest(expect, ok, small)
    macro_pin_selftest(expect, ok, none)


def macro_ports(typ):
    """A macro's input pins, clk aside, from its behavioural view."""
    src = cg.lint.strip_comments(open(os.path.join(ROOT, "rtl", "macro", typ + ".sv")).read())
    return {m.group(1) for m in re.finditer(r"\binput\s+logic\s*(?:\[[^\]]*\])?\s*(\w+)", src)
            } - {"clk"}


def macro_contract(ports_of=None, col_bytes=None, scan_src=None):
    """Failures of the macro contract: every macro lint lists has its pins'
    timing (MACRO_PIN_CLASS), every input pin of its view a class; and only
    a register file has a byte mask, the _be one (Daniel, 2026-11-17): an
    SRAM writes whole words. `ports_of` stands in for macro_ports()."""
    ports_of = ports_of or macro_ports
    out = []
    if not set(MACRO_PIN_CLASS) == set(cg.lint.MACROS) == set(MACRO_KIND):
        out.append("the macros lint lists (%s) are not those check-ngd times (%s)"
                   % (sorted(cg.lint.MACROS), sorted(MACRO_PIN_CLASS)))
    for typ in sorted(cg.lint.MACROS):
        if not os.path.exists(os.path.join(ROOT, "rtl", "macro", typ + ".sv")):
            out.append("macro %s has no view in rtl/macro/" % typ)
            continue
        ports = ports_of(typ)
        if ports != set(MACRO_PIN_CLASS.get(typ, {})):
            out.append("%s's input pins %s are not the ones check-ngd times %s"
                       % (typ, sorted(ports), sorted(MACRO_PIN_CLASS.get(typ, {}))))
        masked = "wmask" in ports
        if masked != (typ.startswith("ccv_common_rf_") and typ.endswith("_be")):
            out.append("%s %s a byte mask: only a register file's _be macro has byte "
                       "enables (Daniel, 2026-11-17)" % (typ, "has" if masked else "lacks"))
        # BIST and repair (DA rulings TI-474 to TI-476): the override of the
        # whole interface, a bist_ twin of every functional input; the
        # spare row's mux; an SRAM's spare column's (column repair over
        # CCV_MACRO_COL_REPAIR_BYTES; no register file is that large).
        func = {p for p in ports if not p.startswith(("bist_", "rep_"))
                and p not in MACRO_DFT_PINS}
        want = {"bist_en"} | {"bist_" + p for p in func} | set(MACRO_REPAIR_PINS) | (
            set(MACRO_COL_REPAIR_PINS) if MACRO_KIND.get(typ) == "SRAM" else set())
        lack = want - ports
        if lack:
            out.append("%s lacks BIST or repair pin(s) %s: BIST's enable overrides its whole "
                       "interface, and it has its spare row%s (DA rulings TI-474 to TI-476)"
                       % (typ, ", ".join(sorted(lack)), " and column" if
                          MACRO_KIND.get(typ) == "SRAM" else ""))
        # Scan around the array (Daniel, 2026-11-28): scan_en, the shadow and
        # injection flops (ccv_common_array_scan), and rdata muxed from them.
        body = scan_src(typ) if scan_src else cg.lint.strip_comments(
            open(os.path.join(ROOT, "rtl", "macro", typ + ".sv")).read())
        if "scan_en" not in ports:
            out.append("%s lacks its scan_en: a macro wrapper keeps scan coverage around its "
                       "array (Daniel, 2026-11-28)" % typ)
        if not re.search(r"\bccv_common_array_scan\b", body) or \
                not re.search(r"assign\s+rdata\s*=\s*scan_en\s*\?\s*inj_q\s*:", body):
            out.append("%s has no scan flops, or its rdata is not muxed from them under "
                       "scan_en (ccv_common_array_scan; Daniel, 2026-11-28)" % typ)
        if MACRO_KIND.get(typ) == "SRAM":
            src = open(os.path.join(ROOT, "rtl", "macro", typ + ".sv")).read()
            m = re.search(r"COL_REPAIR_BYTES\s*=\s*(\d+)", src)
            have = col_bytes if col_bytes is not None else (int(m.group(1)) if m else None)
            if have != int(cg.param("CCV_MACRO_COL_REPAIR_BYTES")):
                out.append("%s's COL_REPAIR_BYTES (%s) is not CCV_MACRO_COL_REPAIR_BYTES (%d)"
                           % (typ, have, int(cg.param("CCV_MACRO_COL_REPAIR_BYTES"))))
    return out


def bist_group_selftest(expect, ok):
    """MACRO-3's controls: the fixture's two macros, alone (group 0) or
    sharing a group, pass (7.5 KiB of SRAM data, a 1 KiB register file);
    a 512 x 512 SRAM of (72,64) code words, 32 KiB of data, alone in a group
    passes, and with a 1 KiB register file beside it, 33 KiB, fails; and a
    fixture unit built with both its macros in group 1 reads that group
    from the netlist and passes, and fails at a bound below its 8.5 KiB."""
    sram, rf = "ccv_common_sram_1rw", "ccv_common_rf_1r1w"
    base = unit_groups(ok)
    expect(len(base) == 2 and all(g == 0 for _, g in base) and
           not bist_group_check("fx", base)[1] and
           not bist_group_check("fx", [(m, 1) for m, _ in base])[1],
           "MACRO-3: the fixture's macros, alone or in one group, failed: %s"
           % (bist_group_check("fx", [(m, 1) for m, _ in base]),))
    big = (sram, 576, 512, 512, 64)        # 512 x 512 data bits, (72,64): 32 KiB
    k1 = (rf, 64, 128, 64, None)           # 1 KiB
    n, f = bist_group_check("m", [(big, 1)])
    expect(n == 1 and not f, "MACRO-3: a 32 KiB group failed: %s" % f)
    n, f = bist_group_check("m", [(big, 1), (k1, 1)])
    expect(len(f) == 1 and "group 1" in f[0] and "33792 bytes" in f[0],
           "MACRO-3: a 33 KiB group passed: %s" % f)
    n, f = bist_group_check("m", [(big, 1), (k1, 2), (big, 0)])
    expect(n == 2 and not f, "MACRO-3: groups of their own counted together: %s" % f)
    grp = macro_unit("fx_sram_grp", GROUP=1)
    grp.measure()
    gs = unit_groups(grp)
    expect(sorted(g for _, g in gs) == [1, 1] and not bist_group_check("fx", gs)[1] and
           bist_group_check("fx", gs, limit=8192)[1],
           "MACRO-3: sram_fx with both macros in group 1 did not read as one 8.5 KiB group: %s"
           % gs)


def macro_contract_selftest(expect):
    """The contract holds of the views as they are; an SRAM view that gains
    a byte mask, and a _be one that loses it, each fail it."""
    f = macro_contract()
    expect(not f, "the macro contract fails: %s" % f)
    gain = macro_contract(lambda t: macro_ports(t) | ({"wmask"} if "sram" in t else set()))
    expect(any("ccv_common_sram_1rw has a byte mask" in x for x in gain),
           "an SRAM with a byte mask passed the macro contract: %s" % gain)
    lose = macro_contract(lambda t: macro_ports(t) - ({"wmask"} if t.endswith("_be") else set()))
    expect(any("_be lacks a byte mask" in x for x in lose),
           "a _be register file without its byte mask passed the macro contract: %s" % lose)
    # BIST and repair (DA rulings TI-474 to TI-476): a view whose override
    # misses a port, one without its spare row's mux, an SRAM without its
    # spare column's, and a copy of the column-repair bound that drifts.
    for typ, pin in (("ccv_common_sram_1rw", "bist_wdata"), ("ccv_common_rf_1r1w_be",
                                                             "bist_wmask"),
                     ("ccv_common_rf_1r1w", "rep_row"), ("ccv_common_sram_1rw", "rep_col_en")):
        f = macro_contract(lambda t, typ=typ, pin=pin: macro_ports(t) - ({pin} if t == typ
                                                                         else set()))
        expect(any(x.startswith(typ + " lacks BIST or repair pin(s) " + pin) for x in f),
               "%s without %s passed the macro contract: %s" % (typ, pin, f))
    # Scan around the array (Daniel, 2026-11-28): a view without scan_en, and
    # one whose rdata skips the injection mux, each fail.
    f = macro_contract(lambda t: macro_ports(t) - {"scan_en"})
    expect(sum("lacks its scan_en" in x for x in f) == 3,
           "a macro view without scan_en passed the macro contract: %s" % f)
    f = macro_contract(scan_src=lambda t: cg.lint.strip_comments(open(os.path.join(
        ROOT, "rtl", "macro", t + ".sv")).read()).replace("scan_en ? inj_q : rdata_q", "rdata_q"))
    expect(sum("has no scan flops, or its rdata is not muxed" in x for x in f) == 3,
           "a macro view whose rdata skips the scan injection mux passed: %s" % f)
    f = macro_contract(col_bytes=4096)
    expect(any("is not CCV_MACRO_COL_REPAIR_BYTES" in x for x in f),
           "an SRAM view's column-repair bound off the parameter passed: %s" % f)


def macro_pin_selftest(expect, ok, none):
    """A macro's pins are dearer than a flop's (Daniel, 2026-11-17): each
    setup and the read data's launch are what the knobs and the measured
    references make them, per macro; read data folded through 12 NGD, fine
    after a flop, fails after rdata (FOLD_RD); each knob moves its own
    macro's pins and no other's; and the reference mux's slice, timed w
    bits wide, reads as the mux synthesised w bits wide does."""
    pin_in, pin_out = macro_pins(ok.t)
    times = macro_pin_times(ok.t)
    by = {n: times[p][0] for p, n in list(pin_in.items()) + list(pin_out.items())}
    want = {}
    for cell, kind, w, d in (("g_macro.u_sram", "SRAM", FX_SRAM_W, FX_SRAM_D), ("g_macro.u_rf", "RF", 64, 128)):
        a = macro_ref("dec", 1, d) + macro_knob(kind, "ADDR_MARGIN")
        for pin, cls in MACRO_PIN_CLASS[{"SRAM": "ccv_common_sram_1rw",
                                         "RF": "ccv_common_rf_1r1w_be"}[kind]].items():
            if cls not in UNTIMED:     # tied off (the fixture leaves them off), untimed
                want["%s.%s" % (cell, pin)] = a if cls == "addr" else macro_knob(kind,
                                                                                  "DATA_SETUP")
        want[cell + ".rdata"] = (macro_ref("mux", w, d) / macro_dyn() +
                                 macro_knob(kind, "READ_GUARD") + macro_ref("scanmux", 1, 2))
    expect(set(by) == set(want) and all(abs(by[n] - want[n]) < EPS for n in want),
           "sram_fx's macro pin times are not the knobs' and references': %s, want %s"
           % (sorted(by.items()), sorted(want.items())))
    # Each address setup less its own decode (the SRAM is deeper than the
    # register file, so their decodes differ) leaves its margin: 6 and 4.
    expect(abs((by["g_macro.u_sram.addr"] - macro_ref("dec", 1, FX_SRAM_D)) -
               (by["g_macro.u_rf.raddr"] - macro_ref("dec", 1, 128)) - 2.0) < EPS and
           by["g_macro.u_sram.wdata"] == 8.0 and by["g_macro.u_rf.wdata"] == 6.0,
           "the SRAM's and the register file's knobs are not their own (DA, 2026-11-17: "
           "margins 6 and 4, data setups 8 and 6): %s" % sorted(by.items()))
    dec, mux = macro_ref("dec", 1, 128), macro_ref("mux", 512, 128)
    expect(2.0 < dec < 12.0 and 8.0 < mux < 40.0 and macro_ref("mux", 512, 128) >
           macro_ref("mux", 8, 128) + 2.0,
           "the references are not a decode and a read mux, nor the mux's select fanout "
           "counted w wide: decode %.1f, mux %.1f, its 8-bit slice alone %.1f"
           % (dec, mux, macro_ref("mux", 8, 128)))
    one, full = macro_ref("mux", 64, 128), macro_ref("muxw", 64, 128)
    expect(abs(one - full) <= 0.5, "the reference mux's %d-bit slice timed 64 wide reads %.2f "
           "NGD, the mux synthesised 64 wide %.2f: the slice is not the mux"
           % (MACRO_SLICE, one, full))
    MACRO_NUMBERS.update(times=by, dec=dec, mux=mux, slice=(one, full))
    # FOLD_RD: the fold from a flop would fit; from rdata, launched late, not.
    fold = macro_unit("fx_sram_fold", FOLD_RD=1)
    fold.measure()
    rd = next(p for p, n in macro_pins(fold.t)[1].items() if n == "g_macro.u_sram.rdata")
    k = {x for x, _ in findings(fold, none)}
    expect(fold.t.ir.get(rd, NEG) <= STAGE and "NGD-8 g_macro.u_sram.rdata" in k,
           "read data folded through %.1f NGD after rdata, launched at %.1f, passed (or "
           "would fail from a flop too, proving nothing): %s"
           % (fold.t.ir.get(rd, NEG), by["g_macro.u_sram.rdata"], findings(fold, none)))
    MACRO_NUMBERS.update(fold=fold.t.ir.get(rd))
    # Each knob, set just past the fixture's slack on its pin, fails that
    # pin and no pin of the other macro.
    depth = {n: ok.t.ro.get(p, NEG) for p, n in pin_in.items()}
    depth.update({n: ok.t.ir.get(p, NEG) for p, n in pin_out.items()})
    for knob, pin in (("CCV_NGD_SRAM_ADDR_MARGIN", "g_macro.u_sram.addr"),
                      ("CCV_NGD_RF_ADDR_MARGIN", "g_macro.u_rf.waddr"),
                      ("CCV_NGD_SRAM_DATA_SETUP", "g_macro.u_sram.wdata"),
                      ("CCV_NGD_RF_DATA_SETUP", "g_macro.u_rf.wdata"),
                      ("CCV_NGD_SRAM_READ_GUARD", "g_macro.u_sram.rdata"),
                      ("CCV_NGD_RF_READ_GUARD", "g_macro.u_rf.rdata"),
                      ("CCV_NGD_MACRO_READ_DYN_PCT", "g_macro.u_sram.rdata")):
        # An input pin's setup, or an output's launch, plus its depth: the
        # stage less that is the knob's slack on this pin.
        slack = STAGE - by[pin] - depth[pin]
        if knob.endswith("DYN_PCT"):
            # The dynamic mux's speed-up cut until this pin's launch is past
            # its slack: both macros' read data launch later, so only this
            # pin's own failure is asked.
            mux = macro_ref("mux", FX_SRAM_W, FX_SRAM_D)
            MACRO_KNOB_SET[knob] = mux * 100.0 / (mux / macro_dyn() + slack + 0.5)
        else:
            MACRO_KNOB_SET[knob] = float(cg.param(knob)) + slack + 0.5
        try:
            k = {x for x, _ in findings(ok, none)}
        finally:
            MACRO_KNOB_SET.clear()
        other = "g_macro.u_rf" if "u_sram" in pin else "g_macro.u_sram"
        expect("NGD-8 " + pin in k and (knob.endswith("DYN_PCT") or
                                        not any(other in x for x in k)),
               "%s, past %s's slack, did not fail it alone: %s" % (knob, pin, sorted(k)))
    dm = design_modules()
    expect(not any(cg.lint.is_macro(m) for m in dm) and not
           any(m.startswith(("ccv_common_sram", "ccv_common_rf")) for m in dm),
           "a hard macro is a design module, so would need a unit: %s"
           % sorted(m for m in dm if m.startswith(("ccv_common_sram", "ccv_common_rf"))))


MACRO_NUMBERS = {}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--selftest", action="store_true")
    ap.add_argument("--selftest-macro", action="store_true",
                    help="the hard macros' controls alone (NGD-8), with their numbers")
    ap.add_argument("--unit")
    ap.add_argument("--seed-fanout", action="store_true",
                    help="write the fanout baseline and ratchet from this run (once)")
    ap.add_argument("--blocks", help="these blocks alone (default: $%s, else every block)"
                    % BLOCKS_ENV)
    a = ap.parse_args()
    if a.blocks:
        os.environ[BLOCKS_ENV] = a.blocks
    os.makedirs(BUILD, exist_ok=True)
    if a.selftest:
        return selftest()
    if a.selftest_macro:
        bad = []
        macro_selftest(lambda c, what: c or bad.append(what))
        for x in bad:
            sys.stderr.write("check-ngd selftest: %s\n" % x)
        n = MACRO_NUMBERS
        if "ok" in n:
            print("  sram_fx: flop to flop %.1f, index to addr %.1f, rdata to a flop %.1f NGD; "
                  "controls: index %.1f, rdata %.1f, as %d flops %.1f flop to flop"
                  % (n["ok"].rr, n["addr"], n["rdata"], n.get("deep_idx") or NEG,
                     n.get("deep_rd") or NEG, n["flops"].nflops if "flops" in n else 0,
                     n["flops"].rr if "flops" in n else NEG))
        if "times" in n:
            tm = n["times"]
            print("  pin times (Daniel, 2026-11-17): SRAM 128x512 addr setup %.1f (decode %.1f), "
                  "data %.1f, rdata launch %.1f (mux %.1f); RF 128x64 addr %.1f, data %.1f, "
                  "rdata %.1f; the mux's slice at 64x128 %.1f vs synthesised %.1f; the fold from "
                  "rdata %.1f" % (tm["g_macro.u_sram.addr"], n["dec"], tm["g_macro.u_sram.wdata"],
                                  tm["g_macro.u_sram.rdata"], n["mux"], tm["g_macro.u_rf.raddr"],
                                  tm["g_macro.u_rf.wdata"], tm["g_macro.u_rf.rdata"],
                                  n["slice"][0], n["slice"][1], n.get("fold") or NEG))
        if "block" in n:
            print("  block of two sram_fx (Daniel, 2026-11-17): %s" % n["block"])
        return 1 if bad else 0
    return main_check(a.unit, a.seed_fanout, blocks=cg.env_blocks(BLOCKS_ENV))


if __name__ == "__main__":
    sys.exit(main())
