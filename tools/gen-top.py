#!/usr/bin/env python3
"""Generate the SystemVerilog top level, block port lists, stubs and a
testbench from schema/interfaces.json and params/blocks.json.

  rtl/top/ccv_top.sv            45 block instances, 103 channel instances
  rtl/top/ports/ccv_<blk>_ports.svh  each block type's port list, generated
  rtl/top/ports/ccv_<blk>_bist_ports.svh  its BIST and repair ports, for a
                                     block params/bist.json gives any; the
                                     wrapper ties each off
  rtl/top/stubs/ccv_<blk>.sv         a stub per block type
  test/top/tb_top.sv            clock, reset and tie-offs
  rtl/top/wrap/ccv_<blk>_w.sv        hardening wrappers: block + repeaters
                                     (params/links.json), the physical
                                     hierarchy; ccv_<inst>_w for one with
                                     feedthroughs
  rtl/top/dpi/ccv_<blk>.sv           the C++ skeleton's block, over DPI-C
  test/top/tb_ext.sv                 ...and its testbench end of EXTERNAL
  test/top/tb_sv_hosted.sv           the top built from those, run to the end
  sim/generated/ccv_dpi_ports.h      each shim's sample order, for the host

TRACKED, unlike rtl/generated/, so the top level can be read in the repo; the
gate regenerates and fails if anything moved, which is what stops it being
edited by hand. The lint layer skips rtl/top/ for the same reason it skips
generated/: its port names cannot carry stage tags until 4a numbers the
stages (see docs/skeleton.md, "The SV top").

THE PORT LIST IS INCLUDED, NEVER RESTATED. A block's module header is

    module ccv_fet (
      `include "ccv_fet_ports.svh"
    );

in the stub and in the real 4c RTL alike, so the two cannot disagree on a
port. Swapping a stub for real RTL is then a file-list change -- the SV
analogue of the C++ skeleton's block swap.

PORT NAMING: one group of ports per slot, the payload typed. Every channel
signal is named

    <chan>[_c<NN>][_s<K>]_<sig>     sig: valid payload credit stall tid
    <chan>[_c<NN>]_wake             one per channel instance

where <chan> is the channel name without `ccv_`, `_c<NN>` the copy (two
digits) and `_s<K>` the slot. Each suffix is present only when that dimension
exists: `_s<K>` only on a channel of rate > 1, and `_c<NN>` only on a
replicated channel, and only where the name refers to ONE of its copies -- a
block that owns every copy (RCU, for the 32 lanes) and the top's nets carry
it; a block that IS one copy (a lane) does not. A slot's four signals share
one prefix, so a reader finds the group by name. `_payload` is typed
ccv_<chan>_t, from ccv_interfaces.svh.

Why per slot rather than an array of structs: Yosys 0.33 accepts a packed
struct port, but a packed array of packed structs as a port it mis-elaborates
SILENTLY -- it sizes the port by the array bound alone, declares the fields
as implicit 1-bit nets, and warns (measured 2026-09-26). Both simulators get
it right, so only synthesis and formal would see a different circuit.
tools/check-top-wiring.py refuses those warnings, and CCV-L26 refuses the
construct.

CHECKERS. Under CCV_CHECK the top instantiates the SAME generated checker bank
the C++ skeleton Verilates -- ccv_common_chk_bank -- fed by concatenating the
channel nets in slot order. Without CCV_CHECK there are no checkers at all,
which is the synthesis exclusion open item B-1 asked for. The trace sideband
(`_tid`) exists only under CCV_TRACE, as the identity decision requires.
"""
import importlib.util
import textwrap
import ccv_links
import json
import os
import sys
import genout
import hashlib


def lead_tag(lead):
    """A repeater unit's lead mask in its name: in hex up to 64 bits, past
    that a 10-digit hash of it, since the name is a directory under build/
    and a 1,114-bit mask in hex is longer than a file name may be."""
    if lead.bit_length() <= 64:
        return "%x" % lead
    return "h" + hashlib.sha1(("%x" % lead).encode()).hexdigest()[:10]

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOPDIR = os.path.join(ROOT, "rtl", "top")
TBDIR = os.path.join(ROOT, "test", "top")

spec = importlib.util.spec_from_file_location(
    "gen_skel", os.path.join(ROOT, "tools", "gen-skel.py"))
gs = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gs)

BANNER = """// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-top.py from schema/interfaces.json and
// params/blocks.json. Edit a source and regenerate; tools/verify.sh fails if
// this file is stale.
"""


def inst_name(btype, idx, ninst):
    """Block instance name. The C++ skeleton's --dump-wiring uses the same
    rule, implemented separately, and the gate compares the two."""
    return "u_%s" % btype if ninst == 1 else "u_%s_%02d" % (btype, idx)


# The DFT ports (Daniel, 2026-11-28), by exact name, one bit each: every
# macro wrapper's scan_en (its scan flops' clock gate and its rdata's
# injection mux) and every array clock gate's test_en (ccv_common_array_cg),
# ported up and tied off with the BIST pins until scan insertion.
DFT_PORTS = ("scan_en", "test_en")


def bist_ports(blocks):
    """{block: [(name, width)]}: each block's BIST, repair and DFT ports
    (params/bist.json; DA rulings TI-474 to TI-476, Daniel 2026-11-28),
    ported up from its macros and array gates to its top module and tied
    off in its wrapper until BIST and scan insertion. A name is bist_*,
    rep_* or one of DFT_PORTS; a block is one of blocks.json's."""
    cfg = json.load(open(os.path.join(ROOT, "params", "bist.json")))
    names = {b["name"] for b in blocks}
    out = {}
    for blk, ps in sorted(cfg.get("blocks", {}).items()):
        if blk not in names:
            raise SystemExit("gen-top: params/bist.json names block %s, which "
                             "params/blocks.json does not" % blk)
        seen = set()
        for p in ps:
            n, w = p.get("name", ""), p.get("width")
            dft = n in DFT_PORTS
            if not (dft or n.startswith(("bist_", "rep_"))) or not n.replace("_", "").isalnum():
                raise SystemExit("gen-top: params/bist.json %s port %r: a BIST port is "
                                 "bist_*, a repair port rep_*, a DFT port one of %s"
                                 % (blk, n, ", ".join(DFT_PORTS)))
            if dft and w != 1:
                raise SystemExit("gen-top: params/bist.json %s port %s: a DFT port is "
                                 "one bit" % (blk, n))
            if not isinstance(w, int) or w < 1 or n in seen:
                raise SystemExit("gen-top: params/bist.json %s port %s: a width of 1 or "
                                 "more, once" % (blk, n))
            seen.add(n)
            out.setdefault(blk, []).append((n, w))
    return out


def gen_bist_ports(btype, bp):
    L = [BANNER]
    L.append("// BIST and repair ports of ccv_%s (params/bist.json; DA rulings" % btype)
    L.append("// TI-474 to TI-476): its macros' BIST and repair pins, ported up. Included")
    L.append("// after ccv_%s_ports.svh in the module header, in the stub, the DPI" % btype)
    L.append("// shim and the real RTL alike. Its wrapper ties each to zero until BIST")
    L.append("// insertion: none reaches the pin ring.")
    for n, w in bp:
        L.append("  , input  logic %s%s" % ("[%d:0] " % (w - 1) if w > 1 else "", n))
    return "\n".join(L) + "\n"


BIST = {}       # {block: [(name, width)]}, from params/bist.json (main)


def bist_include(btype):
    return (["  `include \"ccv_%s_bist_ports.svh\"" % btype] if BIST.get(btype) else [])


def dedicated(fab):
    """A broadcast's destinations that read a net of their own (fabric
    `dedicated`; WA-42, AR 596 (2a)): the source drives each through a port
    of its own, <name>_<dst>, and the top wires that destination's input to
    it alone, so the shared net's fanout is not in that destination's path.
    Refused: a destination the broadcast does not reach, and the source."""
    ds = fab.get("dedicated", [])
    if ds and fab.get("kind") != "broadcast":
        raise SystemExit("gen-top: dedicated on a %s fabric, not a broadcast" % fab.get("kind"))
    for t in ds:
        if t == fab.get("from") or t not in fab.get("to", []):
            raise SystemExit("gen-top: dedicated names %s, not a destination of the broadcast" % t)
    if len(set(ds)) != len(ds):
        raise SystemExit("gen-top: dedicated names a destination twice")
    return ds


def ded_port(name, t):
    return "%s_%s" % (name, t)


def load():
    d, pv, blocks = gs.load()
    binst, chans, cinst, nslots, pbits = gs.build(d, pv, blocks)
    # The fabrics the skeleton carries (gen-skel's kFabs), by every port name
    # a block sees them under: a broadcast's and a gather source's own name,
    # and a gather's end's vector port.
    for k, f in enumerate(gs.fabrics(d, pv)[0]):
        FAB[f["name"]] = k
        FAB[f["port"]] = k
        cpf = next(cp.get("fabric", {}) for cp in d["common_ports"] if cp["name"] == f["name"])
        for t in dedicated(cpf):          # the source's own port for each
            FAB[ded_port(f["name"], t)] = k
    ninst = {b["name"]: b["instances"] for b in blocks}
    common = []
    for cp in d["common_ports"]:
        w = cp["width"]
        fab = dict(cp.get("fabric", {}))
        if "host_width" in fab:           # a star owner's own port (TI-801 (2))
            hw = fab["host_width"]
            fab["host_width"] = hw if isinstance(hw, int) else gs.resolve(hw, pv)
        common.append((cp["name"], cp["dir"],
                       w if isinstance(w, int) else gs.resolve(w, pv), fab))
    return d, blocks, binst, chans, cinst, ninst, common


def copies_seen(c, btype, ninst):
    """How many copies of channel c a block of type btype sees."""
    if ninst.get(btype, 1) > 1:
        return 1                      # it IS one copy
    return c["ninst"]                 # it owns every copy


def rng(w):
    return "" if w == 1 else "[%d:0] " % (w - 1)


def flip(dr):
    return "output" if dr == "input" else "input"


def block_ports(btype, chans, ninst, common, nb):
    """[(dir, width, name, guard, doc, type, meta)] for one block type.
    `guard` is False, or the macro the port exists under: CCV_TRACE for the
    trace sideband, CCV_CHECK for an observation port.

    Common ports follow their `fabric` (schema common_ports):
      broadcast  driven by one block (`from`), an input everywhere else
      gather     an output everywhere but `to`, which takes all of them as
                 one vector (`port`), a bit per block instance
      star       as declared on every block; the `owner` also drives every
                 OTHER block's copy through a vector port (`port`) -- its own
                 declared ports are the host side, and its own instance has no
                 slot in the vector, so nothing at the top is tied off; the
                 owner's own port is `host_width` wide where the fabric gives
                 one (csr_req: the host address, a slot's word alone)
      observe    CCV_CHECK only, an output read by the checker bank alone
      (none)     as declared: core_clk and rst_n, straight from the top's
                 own ports
    """
    P = []
    for name, dr, w, fab in common:
        dr = "input" if dr == "in" else "output"
        kind = fab.get("kind")
        if kind == "broadcast":
            if btype == fab["from"]:
                P.append(("output", w, name, False, None, None, None))
                for t in dedicated(fab):
                    P.append(("output", w, ded_port(name, t), False,
                              "%s to %s alone, a net of its own (fabric dedicated)"
                              % (name, t), None, None))
            elif btype in fab.get("to", [btype]):
                P.append(("input", w, name, False, None, None, None))
        elif kind == "gather":
            srcs = fab.get("from")
            if btype == fab["to"]:
                P.append(("input", (len(srcs) if srcs else
                                    nb - ninst.get(btype, 1)) * w, fab["port"],
                          False,
                          "%s of %s, in that order" % (name, ", ".join(srcs))
                          if srcs else
                          "every other block instance's %s, by instance index,"
                          " %s's own omitted" % (name, btype),
                          None, None))
            elif srcs is None or btype in srcs:
                P.append((dr, w, name, False, None, None, None))
        elif kind == "star":
            # The owner's own port is the host side: host_width if the
            # fabric gives one, else the slots' width.
            P.append((dr, fab.get("host_width", w) if btype == fab["owner"] else w,
                      name, False, None, None, None))
            if btype == fab["owner"]:
                P.append((flip(dr), (nb - ninst.get(btype, 1)) * w, fab["port"],
                          False,
                          "%s of every other block instance, by instance index,"
                          " %s's own omitted" % (name, btype),
                          None, None))
        elif kind == "observe":
            P.append((dr, w, name, "CCV_CHECK", None, None, None))
        else:
            P.append((dr, w, name, False, None, None, None))
    for c in chans:
        for side in ("src", "dst"):
            if c[side] != btype:
                continue
            fwd = "output" if side == "src" else "input"
            cp = chan_ports(c, fwd, owns_copies(c, btype, ninst))
            if side == "dst" and (btype, c["name"][4:]) in cor_ends():
                # Credit on receipt: the wrapper returns this end's credit
                # from its boundary flop, and the block has no credit port.
                cp = [p for p in cp if not (p[6] and p[6][3] == "credit")]
            P += cp
    return P


_COR = []


def cor_ends():
    """The credit-on-receipt ends (params/links.json "credit_on_receipt",
    read by tools/ccv_links.py; AR's rev 322, RA-41), as (block type, channel
    without ccv_): flopped destination ends whose boundary stage loads its
    credit from its own valid flop, the block taking every message the
    cycle it is presented. Such a block has no credit port on that end; its
    wrapper has, driven by the repeater."""
    if not _COR:
        ends, _ = ccv_links.schema_ends(ROOT)
        _COR.append(ccv_links.credit_on_receipt(sorted(ends), ends))
    return _COR[0]


def copy_sfx(c, copy):
    return "_c%02d" % copy if c["ninst"] > 1 and copy is not None else ""


def slot_sfx(c, s):
    return "_s%d" % s if c["rate"] > 1 else ""


def owns_copies(c, btype, ninst):
    """The copies a block of this type names in its ports: every one if it
    owns a replicated channel's copies, else [None] (one, unnamed)."""
    if ninst.get(btype, 1) > 1 or c["ninst"] == 1:
        return [None]
    return list(range(c["ninst"]))


def chan_ports(c, fwd, copies):
    """Port tuples for one side of a channel: per copy, per slot, the four
    signals together, then the copy's wake; trace ids last, per slot."""
    back = flip(fwd)
    base = c["name"][4:]
    typ = "ccv_%s_t" % base
    P = []
    for cp in copies:
        for s in range(c["rate"]):
            pre = base + copy_sfx(c, cp) + slot_sfx(c, s)
            doc = "%s -> %s%s%s" % (c["src"], c["dst"],
                                    ", copy %d" % cp if cp is not None and c["ninst"] > 1 else "",
                                    ", slot %d of %d" % (s, c["rate"]) if c["rate"] > 1 else "")
            meta = lambda sig: (c, cp, s, sig)
            P.append((fwd, 1, pre + "_valid", False, doc, None, meta("valid")))
            P.append((fwd, c["bits"], pre + "_payload", False, None, typ, meta("payload")))
            P.append((back, 1, pre + "_credit", False, None, None, meta("credit")))
            P.append((back, 1, pre + "_stall", False, None, None, meta("stall")))
        P.append((fwd, 1, base + copy_sfx(c, cp) + "_wake", False, None, None,
                  (c, cp, None, "wake")))
    for cp in copies:
        for s in range(c["rate"]):
            P.append((fwd, 64, base + copy_sfx(c, cp) + slot_sfx(c, s) + "_tid",
                      "CCV_TRACE", None, None, (c, cp, s, "tid")))
    return P


def decl(w, typ):
    return typ + " " if typ else "logic " + rng(w)


GUARDS = ("CCV_CHECK", "CCV_TRACE")


def guarded(items, fmt, lead=", "):
    """Lines for guarded items, one `ifdef block per guard, in GUARDS order.
    `items` are (guard, payload); `fmt` renders a payload."""
    L = []
    for g in GUARDS:
        sel = [x for gg, x in items if gg == g]
        if sel:
            L.append("`ifdef %s" % g)
            L += ["  %s%s" % (lead, fmt(x)) for x in sel]
            L.append("`endif")
    return L


def net_name(c, copy, slot, sig):
    """The top's net for one channel signal: the copy always named on a
    replicated channel, the slot on a multi-slot one."""
    base = c["name"][4:] + copy_sfx(c, copy)
    if sig == "wake":
        return base + "_wake"
    return base + slot_sfx(c, slot) + "_" + sig


def gen_ports(btype, P):
    L = [BANNER]
    L.append("// Port list of ccv_%s. Included between the parentheses of the" % btype)
    L.append("// module header, in the stub and in the real RTL alike.")
    L.append("//")
    L.append("// Channel ports are named by channel, not stage-tagged: stage")
    L.append("// numbers are assigned at 4a, and the tag belongs on the internal")
    L.append("// flop that drives the port. One group per slot:")
    L.append("//   <chan>[_c<NN>][_s<K>]_{valid,payload,credit,stall}, and")
    L.append("//   <chan>[_c<NN>]_wake per channel instance; `_c` only where a")
    L.append("// block names one of several copies, `_s` only at rate > 1.")
    L.append("// `_payload` is typed ccv_<chan>_t. `_tid` is trace-only (CCV_TRACE);")
    L.append("// `clk_gated` is an observation for the checker bank (CCV_CHECK).")
    L.append("//")
    L.append("// One clock, core_clk, UNGATED: the block gates it as its first act,")
    L.append("// inside the block. The top holds only block instances and nets.")
    plain = [p for p in P if not p[3]]
    for k, (dr, w, name, _, doc, typ, _m) in enumerate(plain):
        if doc:
            L.append("  // %s" % doc)
        sep = "," if k != len(plain) - 1 else ""
        L.append("  %-6s %s%s%s" % (dr, decl(w, typ), name, sep))
    L += guarded([(p[3], p) for p in P if p[3]],
                 lambda p: "%-6s %s%s" % (p[0], decl(p[1], p[5]), p[2]), lead=", ")
    return "\n".join(L) + "\n"


def gate_lines(quiesced, why):
    """The block's clock gate (rtl/clk/ccv_common_clk.sv), tied never to close.
    Every block has one from the start, so the hierarchy a real block fills
    in is already the one the top was checked with; `gclk` is what a real
    block clocks on (CCV-L22)."""
    return [
        "  // The block's clock gate: ctech ICG, sleep policy, wake path. Tied",
        "  // never to close -- cg_override -- until the block has idle logic;",
        "  // then these ties become its quiesced, stalled and wake. quiesced:",
        "  // %s." % why,
        "  // The thresholds and the override are CSRs (Q-47): tied to their",
        "  // reset values until the block decodes its own.",
        "  localparam int CG_HW = ccv_prov_pkg::CCV_CG_HYST_W;",
        "  logic gclk, cg_gated;",
        "  ccv_common_clk u_cg (",
        "    .clk         (core_clk),",
        "    .rst_n       (rst_n),",
        "    .quiesced    (%s)," % quiesced,
        "    .stalled     (1'b0),",
        "    .hyst_quiesce(CG_HW'(ccv_prov_pkg::CCV_CG_HYST_QUIESCE)),",
        "    .hyst_stall  (CG_HW'(ccv_prov_pkg::CCV_CG_HYST_STALL)),",
        "    .wake        (1'b0),",
        "    .cg_override (1'b1),",
        "    .te          (1'b0),",
        "    .gclk        (gclk),",
        "    .gated       (cg_gated)",
        "  );",
        "`ifdef CCV_CHECK",
        "  assign clk_gated = cg_gated;",
        "`endif",
    ]


def hdr_lines(btype):
    """The block's CSR header (rtl/common/ccv_common_csr_hdr.sv): words 0-3
    of its slot (BLK_ID, CG_CTRL, STATUS, reserved), every other word an
    err, since a stub decodes none of its own (OWN = 0). BLK_ID's instance
    field is 0; CRU fills it on the read (AR 526). CRU, the star's owner,
    has none: it answers its own words (TI-822). The CG_CTRL outputs are
    unused while the gate is tied open; RCU's reads 0 (RA-26)."""
    T = btype.upper()
    return [
        "  // The CSR header: words 0-3 of the slot, the rest an err (OWN = 0).",
        "  localparam int HDR_HW = ccv_csr_pkg::CSR_HDR_CG_CTRL_HYST_QUIESCE_W;",
        "  logic hdr_own_v, hdr_cg_override;",
        "  logic [ccv_prelim_pkg::CCV_L_W_CSR_WORD+ccv_params_pkg::CCV_W_CSR:0] hdr_own_req;",
        "  logic [HDR_HW-1:0] hdr_hyst_quiesce, hdr_hyst_stall;",
        "  ccv_common_csr_hdr #(",
        "    .BLK_TYPE(ccv_csr_pkg::CSR_TYPE_%s)," % T,
        "    .INST    (0),",
        "    .CG_LIVE (1'b%d)," % (0 if btype == "rcu" else 1),
        "    .OWN     (1'b0)",
        "  ) u_csr_hdr (",
        "    .clk         (gclk),",
        "    .rst_n       (rst_n),",
        "    .csr_valid   (csr_valid),",
        "    .csr_req     (csr_req),",
        "    .csr_rsp     (csr_rsp),",
        "    .csr_credit  (csr_credit),",
        "    .own_v       (hdr_own_v),",
        "    .own_req     (hdr_own_req),",
        "    .own_done    (1'b0),",
        "    .own_rdata   ('0),",
        "    .own_err     (1'b0),",
        "    .idle        (1'b1),",
        "    .cg_override (hdr_cg_override),",
        "    .hyst_quiesce(hdr_hyst_quiesce),",
        "    .hyst_stall  (hdr_hyst_stall)",
        "  );",
    ]


def gen_stub(btype, P):
    L = [BANNER]
    L.append("// STUB for ccv_%s: never sends, never consumes, never stalls." % btype)
    L.append("// That is protocol-legal on every channel -- no valid means no")
    L.append("// credit is owed -- so the top elaborates and simulates with every")
    L.append("// checker quiet. Common-port handshakes (kill, CSR) have no")
    L.append("// specified semantics yet, so outputs sit at their inactive value;")
    L.append("// the CSR slot alone is answered, by the common header (TI-823).")
    L.append("// It has its clock gate all the same, tied open, and clk_gated is")
    L.append("// that gate's own report (docs/clock-gate.md).")
    L.append("//")
    L.append("// Replaced at 4c by real RTL with the SAME module name, including")
    L.append("// the same generated port list; the swap is a file-list change.")
    L.append("`include \"ccv_interfaces.svh\"")
    if btype != "cru":
        L.append("`include \"ccv_csr_pkg.sv\"")
    L.append("")
    L.append("// A stub reads none of its inputs, by definition.")
    L.append("/* verilator lint_off UNUSEDSIGNAL */")
    L.append("module ccv_%s (" % btype)
    L.append("  `include \"ccv_%s_ports.svh\"" % btype)
    L += bist_include(btype)
    L.append(");")
    L += gate_lines("1'b1", "a stub holds nothing, so it is always quiesced")
    hdr = btype != "cru"
    if hdr:
        L += hdr_lines(btype)
    for dr, w, name, tr, _, _t, _m in P:
        if dr != "output" or name == "clk_gated":
            continue
        if hdr and name in ("csr_rsp", "csr_credit"):
            continue
        if tr:
            L.append("`ifdef %s" % tr)
        if w > 8192:
            # Verilator flags any replication over 8k bits as "probably
            # wrong". Real where it happens: a wide common-port vector.
            L.append("  /* verilator lint_off WIDTHCONCAT */")
            L.append("  assign %s = '0;  // %d bits, intended" % (name, w))
            L.append("  /* verilator lint_on WIDTHCONCAT */")
        else:
            L.append("  assign %s = '0;" % name)
        if tr:
            L.append("`endif")
    L.append("endmodule")
    L.append("/* verilator lint_on UNUSEDSIGNAL */")
    return "\n".join(L) + "\n"


# -- hardening wrappers and repeated links -------------------------------------
#
# Every block instance sits in a hardening wrapper of the same instance name:
# the physical hierarchy, stable whatever the floorplan decides. A wrapper is
# the block plus a sequential repeater (rtl/phys/ccv_common_rpt.sv) for each
# channel end the block owns whose link params/links.json gives stages
# there; an end with none is connected straight to the wrapper's port, never
# through a repeater of no stages, which would be a feedthrough module
# (NGD-5; Daniel, 2026-10-18). A parameterised wrapper takes its ends' stage
# counts from the top and chooses with a generate-if. A FEEDTHROUGH, a channel
# the floorplan routes across this wrapper, gives it ports and a repeater, of
# no stages where the distance does not need one: the one feedthrough
# allowed, here, in generated wrappers only. A feedthrough changes that one
# wrapper's ports, and it gets a module of its own (ccv_<type>_w_<NN>, after
# the instance) instead of its type's shared one (ccv_<type>_w). Every
# wrapper's name starts ccv_<type>_w, which is what lets the RTL lint read
# its block from the name (OI-37).
#
# A channel instance whose route crosses feedthroughs runs in SEGMENTS
# between wrappers; segment j leaves hop j. The top names them
# <chan>[_c<NN>]_h<j>[_s<K>]_<sig> -- and a channel with no feedthrough is
# one segment with its plain name, so an unrepeated top reads as before. The
# checker bank watches segment 0, where the link leaves the source's wrapper.


def cinst_index(cinst, c, copy):
    return next(k for k, x in enumerate(cinst) if x["chan"] is c and x["inst"] == copy)


def nsegs(ci):
    return len(ci["hops"]) - 1


def seg_net(ci, slot, sig, j):
    """The top's net for signal `sig` of `slot` on segment j of a channel
    instance. The segment at EXTERNAL is the top's own port, so it keeps the
    plain name, as does the only segment of an unrouted channel."""
    c, copy, n = ci["chan"], ci["inst"], nsegs(ci)
    if (n == 1 or (c["src"] == "EXTERNAL" and j == 0) or
            (c["dst"] == "EXTERNAL" and j == n - 1)):
        return net_name(c, copy, slot, sig)
    base = c["name"][4:] + copy_sfx(c, copy) + "_h%d" % j
    return base + ("_wake" if sig == "wake" else slot_sfx(c, slot) + "_" + sig)


def seg_is_port(ci, j):
    c, n = ci["chan"], nsegs(ci)
    return ((c["src"] == "EXTERNAL" and j == 0) or
            (c["dst"] == "EXTERNAL" and j == n - 1))


def block_ends(t, i, P, cinst):
    """Block instance (type t, index i)'s channel ends: [(cinst index,
    'src'|'dst', copy as the ports name it)], in port-list order."""
    out, seen = [], set()
    for p in P:
        if p[6] is None:
            continue
        c, cp = p[6][0], p[6][1]
        if (c["id"], cp) in seen:
            continue
        seen.add((c["id"], cp))
        copy = cp if cp is not None else (i if c["ninst"] > 1 else 0)
        assert c["src"] != c["dst"], "a channel from a block to itself"
        out.append((cinst_index(cinst, c, copy), "src" if c["src"] == t else "dst", cp))
    return out


def rpt_param(c, cp):
    return "RPT_" + (c["name"][4:] + copy_sfx(c, cp)).upper()


# The ends built without a boundary flop (params/links.json "no_flop", read by
# tools/ccv_links.py), as (block type, channel without ccv_); set by main().
NO_FLOP = set()


def bnd(t, c):
    """The boundary flops block type t's end of channel c holds in its
    wrapper's repeater: 1 by default, the block's own boundary register built
    there (Daniel, 2026-11-05; AR's revs 285 and 287); 0 for a no-flop end."""
    return 0 if (t, c["name"][4:]) in NO_FLOP else 1


def ft_param(ci, o):
    """Feedthrough ordinal o's stage count: by ordinal, not copy, so two
    wrappers carrying different copies across themselves can be one template."""
    return "FT%d_%s" % (o, ci["chan"]["name"][4:].upper())


def ft_side(o, side):
    return "ft%d%s_" % (o, side)


def feedthroughs(binst, cinst):
    """Block-instance index -> [(cinst index, hop j)] routed across it."""
    ft = {}
    for x, ci in enumerate(cinst):
        for j in range(1, len(ci["hops"]) - 1):
            ft.setdefault(ci["hops"][j][0], []).append((x, j))
    return ft


def wrapper_plan(binst, cinst, ports, names, ft, reuse):
    """Instance k -> (module, {parameter: stages}, baked).

    HARD REUSE (params/links.json "hard_reuse"): a type listed there gets the
    MINIMAL set of templates -- one per distinct thing a wrapper can hold
    (its ends' stages, its feedthroughs' channels and stages) -- each with its
    stages baked in as localparams, so instances that hold the same are one
    module with no parameters at all: one hard macro, reused. The template
    most instances use is ccv_<type>_w; the others ccv_<type>_w_v1, _v2...
    Any other type: one module per type with the stages as parameters the
    top sets, and a module of its own for an instance with feedthroughs."""
    sig, vals = {}, {}
    for k, (t, i) in enumerate(binst):
        v = {}
        for x, side, cp in block_ends(t, i, ports[t], cinst):
            v[rpt_param(cinst[x]["chan"], cp)] = cinst[x]["hops"][0 if side == "src" else -1][1]
        for o, (x, j) in enumerate(ft.get(k, [])):
            v[ft_param(cinst[x], o)] = cinst[x]["hops"][j][1]
        vals[k] = v
        sig[k] = tuple(sorted(v.items()))
    plan = {}
    for t in sorted({t for t, _ in binst}):
        ks = [k for k, (bt, _) in enumerate(binst) if bt == t]
        if t in reuse:
            groups = {}
            for k in ks:
                groups.setdefault(sig[k], []).append(k)
            order = sorted(groups.values(), key=lambda g: (-len(g), g[0]))
            for n, g in enumerate(order):
                mod = "ccv_%s_w" % t if n == 0 else "ccv_%s_w_v%d" % (t, n)
                for k in g:
                    plan[k] = (mod, vals[k], True)
        else:
            for k in ks:
                own = ft.get(k) and names[k][2:] != t
                mod = "ccv_%s_w_%s" % (t, names[k][3 + len(t):]) if own else "ccv_%s_w" % t
                plan[k] = (mod, vals[k], False)
    return plan


# A repeater's reset stages (ccv_common_rpt RST_STAGES): CCV_RST_LAT less the
# reset tree's, which are none until block z exists (AR 598 (2)). In SV the
# package constant, so the wrapper cannot drift from params; in the unit
# list (rtl/top/rpt-units.json) its value, read from the same source.
RST_TREE_STAGES = 0
RPT_RST_SV = ("ccv_params_pkg::CCV_RST_LAT" if not RST_TREE_STAGES else
              "ccv_params_pkg::CCV_RST_LAT - %d" % RST_TREE_STAGES)


def rpt_rst_stages():
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..",
                           "params", "ccv_params.json")) as f:
        ps = {q["name"]: q for q in json.load(f)["params"]}
    if "CCV_RST_LAT" not in ps:
        sys.exit("gen-top: params/ccv_params.json has no CCV_RST_LAT, which every "
                 "repeater's reset depth comes from")
    n = ps["CCV_RST_LAT"]["value"] - RST_TREE_STAGES
    if n < 1:
        sys.exit("gen-top: CCV_RST_LAT less the reset tree's stages is %d; RST-1 needs 1" % n)
    return n


def rpt_inst(L, name, stages, c, src, dst, boundary=0, dst_end=False, cor=False):
    """One ccv_common_rpt for a channel instance. `src` and `dst` map a signal to
    its per-slot net names (a function of slot and sig); `boundary` is the
    end's boundary flops (bnd), 0 on a feedthrough; `dst_end` a destination
    end's, whose boundary stage is its last (DST_END: which lead slice is the
    block's to budget); `cor` a credit-on-receipt end's, whose boundary
    stage returns the credit from its own valid flop, the block having no
    credit port there (CREDIT_ON_RECEIPT; AR's rev 322)."""
    r = c["rate"]
    lead = (", .LEAD_MASK(%d'h%x)" % (c["bits"], c["lead_mask"])
            if c["lead_mask"] else "")
    if boundary and dst_end and (c["lead_mask"] or cor):
        lead += ", .DST_END(1'b1)"
    if cor:
        lead += ", .CREDIT_ON_RECEIPT(1'b1)"
    cat = lambda f, sig: "{%s}" % ", ".join(f(sl, sig) for sl in reversed(range(r)))
    dcat = (lambda f, sig: "'0" if sig == "credit" else cat(f, sig)) if cor else cat
    # The reset's stages: CCV_RST_LAT less the reset tree's (AR 598 (a),
    # AR 600), so every repeater leaves reset the cycle the blocks do.
    L.append("  ccv_common_rpt #(.STAGES(%s), .BOUNDARY(%d), .RST_STAGES(%s), .SLOTS(%d), "
             ".PAYLOAD_W(%d)%s) %s ("
             % (stages, boundary, RPT_RST_SV, r, c["bits"], lead, name))
    L.append("    .clk(core_clk), .rst_n(rst_n),")
    L.append("    .src_valid(%s), .src_payload(%s)," % (cat(src, "valid"), cat(src, "payload")))
    L.append("    .src_wake(%s), .src_credit(%s), .src_stall(%s),"
             % (src(None, "wake"), cat(src, "credit"), cat(src, "stall")))
    L.append("    .dst_valid(%s), .dst_payload(%s)," % (cat(dst, "valid"), cat(dst, "payload")))
    L.append("    .dst_wake(%s), .dst_credit(%s), .dst_stall(%s)"
             % (dst(None, "wake"), dcat(dst, "credit"), cat(dst, "stall")))
    L.append("`ifdef CCV_TRACE")
    L.append("    , .src_tid(%s), .dst_tid(%s)" % (cat(src, "tid"), cat(dst, "tid")))
    L.append("`endif")
    L.append("  );")


def wire_inst(L, c, src, dst, ind="  "):
    """A channel end with no repeater: the block's port straight to the
    wrapper's, forward signals one way and credit and stall the other."""
    r = c["rate"]
    cat = lambda f, sig: "{%s}" % ", ".join(f(sl, sig) for sl in reversed(range(r)))
    for sig in ("valid", "payload"):
        L.append("%sassign %s = %s;" % (ind, cat(dst, sig), cat(src, sig)))
    L.append("%sassign %s = %s;" % (ind, dst(None, "wake"), src(None, "wake")))
    for sig in ("credit", "stall"):
        L.append("%sassign %s = %s;" % (ind, cat(src, sig), cat(dst, sig)))
    L.append("`ifdef CCV_TRACE")
    L.append("%sassign %s = %s;" % (ind, cat(dst, "tid"), cat(src, "tid")))
    L.append("`endif")


def port_nm(c, cp, slot, sig):
    """A block port's name for one signal of the end (c, cp)."""
    base = c["name"][4:] + copy_sfx(c, cp)
    return base + ("_wake" if sig == "wake" else slot_sfx(c, slot) + "_" + sig)


def gen_wrapper(t, mod, P, ends, fts, cinst, ninst, baked=None, users=None):
    L = [BANNER]
    L.append("// HARDENING WRAPPER %s: ccv_%s and the sequential repeaters of its"
             % (mod, t))
    L.append("// channel ends -- the physical hierarchy (docs/physical.md, \"Wrappers")
    L.append("// and links\"). Nothing but instances and nets, like the top. Each end's")
    L.append("// repeater holds the block's boundary flop (BOUNDARY 1) and its link's")
    L.append("// stages; a no-flop end (params/links.json no_flop) whose link has no")
    L.append("// stages here is connected straight through.")
    if baked is not None:
        L.append("//")
        L.append("// A HARD-REUSE TEMPLATE (params/links.json hard_reuse): its stages")
        L.append("// are fixed here, so every instance that holds the same is this one")
        L.append("// module with no parameters -- one hard macro. Used by:")
        L += ["//   " + x for x in textwrap.wrap(", ".join(users), 66)]
    else:
        L.append("// Each end's stages are a parameter the top sets from params/links.json;")
        L.append("// at 0 a no-flop end is wired straight through, with no repeater.")
    if fts:
        L.append("//")
        L.append("// FEEDTHROUGHS: channels routed across this wrapper, by ordinal,")
        L.append("// ports ft<k>i_* (toward the source) and ft<k>o_* (toward the")
        L.append("// destination); which copy each carries is the top's connection:")
        for o, (x, j) in enumerate(fts):
            L.append("//   ft%d  %s" % (o, cinst[x]["chan"]["name"]))
    L.append("`include \"ccv_interfaces.svh\"")
    L.append("")
    params = [rpt_param(cinst[x]["chan"], cp) for x, _, cp in ends]
    params += [ft_param(cinst[x], o) for o, (x, _) in enumerate(fts)]
    if baked is None:
        L.append("module %s #(" % mod)
        L.append(",\n".join("  parameter int %s = 0" % p for p in params))
        L.append(") (")
    else:
        L.append("module %s (" % mod)
    L.append("  `include \"ccv_%s_ports.svh\"" % t)
    fps = []
    for o, (x, _) in enumerate(fts):
        ci = cinst[x]
        for side, fwd in (("i", "input"), ("o", "output")):
            for dr, w, name, tr, _d, typ, _m in chan_ports(ci["chan"], fwd, [None]):
                fps.append((tr, "%-6s %s%s%s" % (dr, decl(w, typ), ft_side(o, side), name)))
    L += ["  , " + x for tr, x in fps if not tr]
    # A credit-on-receipt end's credit: the wrapper's port, the repeater's
    # output; the block has none (cor_ends).
    for x, side, cp in ends:
        c = cinst[x]["chan"]
        if side == "dst" and (t, c["name"][4:]) in cor_ends():
            L += ["  , output logic %s" % port_nm(c, cp, sl, "credit")
                  for sl in range(c["rate"])]
    L += guarded([x for x in fps if x[0]], lambda x: x)
    L.append(");")
    L.append("")
    if baked is not None:
        # An end wired straight through has a count that is no one's.
        flopped = {rpt_param(cinst[x]["chan"], cp) for x, _, cp in ends
                   if bnd(t, cinst[x]["chan"])}
        used = [p for p in params if baked[p] or p.startswith("FT") or p in flopped]
        if used:
            L.append("  // This template's stages, fixed.")
            for p in used:
                L.append("  localparam int %s = %d;" % (p, baked[p]))
            L.append("")
    L.append("  // Between the block and its repeaters: b_<port>, one net per port.")
    for dr, w, name, tr, _d, typ, m in P:
        if m is None or tr:
            continue
        L.append("  %sb_%s;" % (decl(w, typ), name))
    L += guarded([(tr, "%sb_%s;" % (decl(w, typ), name))
                  for dr, w, name, tr, _d, typ, m in P if m is not None and tr],
                 lambda x: x, lead="")
    L.append("")
    conns, gconns = [], []
    for dr, w, name, tr, _d, typ, m in P:
        ex = name if m is None else "b_" + name
        (gconns.append((tr, ".%s(%s)" % (name, ex))) if tr
         else conns.append(".%s(%s)" % (name, ex)))
    # Its BIST and repair ports, tied off until BIST insertion (params/
    # bist.json): never the wrapper's own, so never the pin ring's.
    conns += [".%s('0)" % n for n, _ in BIST.get(t, [])]
    L.append("  ccv_%s u_blk (" % t)
    L.append("    " + ",\n    ".join(conns))
    L += guarded(gconns, lambda x: x, lead="  , ")
    L.append("  );")
    L.append("")
    for x, side, cp in ends:
        c = cinst[x]["chan"]
        blk = lambda sl, sig, c=c, cp=cp: "b_" + port_nm(c, cp, sl, sig)
        out = lambda sl, sig, c=c, cp=cp: port_nm(c, cp, sl, sig)
        src, dst = (blk, out) if side == "src" else (out, blk)
        nm = c["name"][4:] + copy_sfx(c, cp)
        prm = rpt_param(c, cp)
        b = bnd(t, c)
        cor = side == "dst" and (t, c["name"][4:]) in cor_ends()
        L.append("  // %s, %s end%s" % (c["name"], "source" if side == "src" else "destination",
                                       ", credit on receipt (params/links.json credit_on_receipt)"
                                       if cor else
                                       "" if b else ", no-flop (params/links.json no_flop)"))
        if baked is not None and baked[prm] + b == 0:
            wire_inst(L, c, src, dst)
        elif baked is not None or b:
            rpt_inst(L, "u_rpt_" + nm, prm, c, src, dst, b, side == "dst", cor)
        else:
            L.append("  if (%s > 0) begin : g_rpt_%s" % (prm, nm))
            sub = []
            rpt_inst(sub, "u_rpt_" + nm, prm, c, src, dst)
            L += ["  " + x if not x.startswith("`") else x for x in sub]
            L.append("  end else begin : g_wire_%s" % nm)
            wire_inst(L, c, src, dst, ind="    ")
            L.append("  end")
    for o, (x, j) in enumerate(fts):
        ci = cinst[x]
        c = ci["chan"]
        L.append("  // feedthrough %d: %s, routed across this wrapper" % (o, c["name"]))
        rpt_inst(L, "u_ft%d_%s" % (o, c["name"][4:]), ft_param(ci, o), c,
                 lambda sl, sig, c=c, o=o: ft_side(o, "i") + port_nm(c, None, sl, sig),
                 lambda sl, sig, c=c, o=o: ft_side(o, "o") + port_nm(c, None, sl, sig))
    L.append("endmodule")
    return "\n".join(L) + "\n"


def gen_top(d, binst, chans, cinst, ninst, common, ports, reuse=()):
    NB = len(binst)
    names = [inst_name(t, i, ninst[t]) for t, i in binst]
    cw = {n: w for n, _, w, _ in common}
    hw = {n: f.get("host_width", w) for n, _, w, f in common}   # the top's own ports
    fab = {n: f for n, _, _, f in common}
    ded_ports = {ded_port(n, t) for n, f in fab.items() for t in dedicated(f)}
    owner_idx = lambda t: [k for k, (bt, _) in enumerate(binst) if bt == t]
    # A per-block vector (star, gather by instance) has no slot for its owner:
    # instance k sits at k less the owner instances before it.
    slot_of = lambda k, owner: k - sum(1 for j in owner_idx(owner) if j < k)
    L = [BANNER]
    L.append("// The CCV core: %d block instances, %d channel instances."
             % (NB, len(cinst)))
    L.append("//")
    L.append("// THE RULE: this module holds block instances and the nets between")
    L.append("// them, and nothing else -- no gate, no flop, no constant, no clock")
    L.append("// gate (rtl-coding-style.md, \"The top level\"). Everything can then be")
    L.append("// validated here, and the floorplan can abut the blocks. Each block")
    L.append("// gates core_clk inside itself. tools/check-top-pure.py enforces it on")
    L.append("// the elaborated netlist. The one exception is the checker bank under")
    L.append("// CCV_CHECK, which observes and is absent from every synthesis view.")
    L.append("//")
    L.append("// Channel nets are flat, instance-major then slot -- the same order")
    L.append("// as the C++ skeleton's slot map, so the checker bank is fed by")
    L.append("// concatenation. tools/check-top.sh extracts this netlist's")
    L.append("// connectivity from Yosys and compares it, bit for bit, with the")
    L.append("// wiring the C++ skeleton reports.")
    L.append("//")
    L.append("// COMMON PORTS, by fabric (schema common_ports):")
    L.append("//   kill_valid / _warp_mask /    broadcast from RAU, the one true")
    L.append("//   _epoch                       broadcast, to the eight blocks that")
    L.append("//                                own warp state; kill_ack and its")
    L.append("//                                epoch gathered back at RAU")
    L.append("//   wake                         not a common port: each channel")
    L.append("//                                carries <name>_wake, sender to")
    L.append("//                                receiver")
    L.append("//   core_clk                     UNGATED, to every block; each gates")
    L.append("//                                it inside itself (CCV-L22)")
    L.append("//   clk_gated                    CCV_CHECK only: each block's gate")
    L.append("//                                state, to the checker bank alone")
    L.append("//   csr_*                        a star from CRU, which owns the")
    L.append("//                                CSR fabric; CRU's own csr ports")
    L.append("//                                are the host side, at this")
    L.append("//                                boundary, and CRU has no slot in")
    L.append("//                                its own vectors")
    L.append("// rst_n fans out directly; the reset tree (block letter z) is not")
    L.append("// modelled yet (Q-37).")
    L.append("//")
    L.append("// Block instance index (the per-block common-port vectors are in this")
    L.append("// order, less the vector's owner):")
    for k, n in enumerate(names):
        L.append("//   %2d  %s" % (k, n))
    L.append("`include \"ccv_interfaces.svh\"")
    L.append("")
    ext = [c for c in chans if "EXTERNAL" in (c["src"], c["dst"])]
    csr = [n for n, f in fab.items() if f.get("kind") == "star"]
    L.append("module ccv_top (")
    P = ["  input  logic core_clk",
         "  input  logic rst_n"]
    for n in csr:                        # the CSR owner's host side
        dr = next(dr for nm, dr, _, _ in common if nm == n)
        P.append("  %-6s logic %s%s" % ("input" if dr == "in" else "output",
                                          rng(hw[n]), n))
    for n, f in fab.items():             # a pin of the core alone (PF-66)
        if f.get("kind") == "broadcast" and f.get("pin"):
            P.append("  output logic %s%s" % (rng(cw[n]), n))
    tp = []
    for c in ext:
        out = c["src"] != "EXTERNAL"      # the core drives it
        for dr, w, name, tr, _, typ, _m in chan_ports(c, "output" if out else "input", [None]):
            if tr:
                tp.append((tr, "%-6s %s%s" % (dr, decl(w, typ), name)))
            else:
                P.append("  %-6s %s%s" % (dr, decl(w, typ), name))
    L.append(",\n".join(P))
    L += guarded(tp, lambda x: x)
    L.append(");")
    L.append("")
    # common-port fabrics
    L.append("  // Common-port fabrics.")
    for n, f in fab.items():
        k = f.get("kind")
        if k == "broadcast" and f.get("pin"):
            L.append("  // %s: from %s, the top's own output" % (n, f["from"]))
        elif k == "broadcast":
            L.append("  logic %s%s;   // from %s" % (rng(cw[n]), n, f["from"]))
            for t in dedicated(f):
                L.append("  logic %s%s;   // from %s, to %s alone (dedicated)"
                         % (rng(cw[n]), ded_port(n, t), f["from"], t))
        elif k == "gather":
            srcs = f.get("from")
            if srcs:
                assert all(ninst[b] == 1 for b in srcs), "gather from a multi-instance block"
                L.append("  logic %s%s;   // gathered at %s from %s"
                         % (rng(len(srcs) * cw[n]), n, f["to"], ", ".join(srcs)))
            else:
                nv = NB - len(owner_idx(f["to"]))
                L.append("  logic %s%s;   // gathered at %s, its own omitted"
                         % (rng(nv * cw[n]), n, f["to"]))
        elif k == "star":
            nv = NB - len(owner_idx(f["owner"]))
            L.append("  logic %s%s;   // %s, star from %s, its own omitted"
                     % (rng(nv * cw[n]), f["port"], n, f["owner"]))
        elif k == "observe":
            L.append("`ifdef CCV_CHECK")
            L.append("  // %s of every block instance, to the checker bank alone." % n)
            for nm in names:
                L.append("  logic %s_%s;" % (nm[2:], n))
            L.append("`endif")
    L.append("")
    # nets: every segment of every channel instance, but those that are the
    # top's own ports
    ft = feedthroughs(binst, cinst)
    plan = wrapper_plan(binst, cinst, ports, names, ft, reuse)
    for c in chans:
        cis = [ci for ci in cinst if ci["chan"] is c]
        segs = [(ci, j) for ci in cis for j in range(nsegs(ci)) if not seg_is_port(ci, j)]
        if not segs:
            continue
        L.append("  // %s: %s -> %s, %d cop%s x %d slot%s" % (
            c["name"], c["src"], c["dst"], c["ninst"],
            "y" if c["ninst"] == 1 else "ies", c["rate"],
            "" if c["rate"] == 1 else "s"))
        tr = []
        for ci, j in segs:
            for sl in range(c["rate"]):
                for sig in ("valid", "payload", "credit", "stall"):
                    w = c["bits"] if sig == "payload" else 1
                    typ = "ccv_%s_t" % c["name"][4:] if sig == "payload" else None
                    d = "  %s%s;" % (decl(w, typ), seg_net(ci, sl, sig, j))
                    if (sig == "stall" and (c.get("no_stall") or c.get("level"))) or \
                       (sig == "credit" and c.get("level")):
                        # No sender reads a no-stall channel's stall (AR 586):
                        # only the checker bank, under CCV_CHECK.
                        d = ("  /* verilator lint_off UNUSEDSIGNAL */\n" + d +
                             "\n  /* verilator lint_on UNUSEDSIGNAL */")
                    L.append(d)
            L.append("  logic %s;" % seg_net(ci, None, "wake", j))
            tr += [("CCV_TRACE", "logic [63:0] %s;" % seg_net(ci, sl, "tid", j))
                   for sl in range(c["rate"])]
        L += guarded(tr, lambda x: x, lead="")
    L.append("")
    for k, (t, i) in enumerate(binst):
        n = names[k]
        conns = []
        trconns = []
        mod, vals, baked = plan[k]
        pov = [] if baked else [".%s(%d)" % (p, v) for p, v in vals.items() if v]
        for dr, w, pname, tr, _, _typ, meta in ports[t]:
            f = fab.get(pname, {})
            kind = f.get("kind")
            gathers = {ff["port"]: nm for nm, ff in fab.items()
                       if ff.get("kind") == "gather"}
            stars = {ff["port"]: nm for nm, ff in fab.items()
                     if ff.get("kind") == "star"}
            if pname == "core_clk":
                ex = "core_clk"              # ungated: the block gates it
            elif pname == "rst_n":
                ex = "rst_n"
            elif kind == "broadcast":
                ex = ded_port(pname, t) if t in dedicated(f) else pname
            elif pname in ded_ports:
                ex = pname
            elif kind == "gather":
                srcs = f.get("from")
                if srcs:
                    j = srcs.index(t)
                    ex = ("%s[%d]" % (pname, j) if cw[pname] == 1
                          else "%s[%d +: %d]" % (pname, j * cw[pname], cw[pname]))
                else:
                    ex = "%s[%d]" % (pname, slot_of(k, f["to"]))
            elif pname in gathers:
                ex = gathers[pname]
            elif kind == "observe":
                ex = "%s_%s" % (n[2:], pname)
            elif kind == "star":
                j = slot_of(k, f["owner"])
                if t == f["owner"]:
                    ex = pname                        # host side
                elif cw[pname] == 1:
                    ex = "%s[%d]" % (f["port"], j)
                else:
                    ex = "%s[%d +: %d]" % (f["port"], j * cw[pname], cw[pname])
            elif pname in stars:
                ex = pname
            else:
                # A channel port: the segment leaving this wrapper, if it is
                # the source, or arriving at it. A block that IS one copy
                # leaves the copy out of its ports; the top's nets carry it.
                c, cp, sl, sig = meta
                copy = cp if cp is not None else (i if c["ninst"] > 1 else 0)
                ci = cinst[cinst_index(cinst, c, copy)]
                ex = seg_net(ci, sl, sig, 0 if c["src"] == t else nsegs(ci) - 1)
                if sig == "stall" and c["src"] == t and c.get("no_stall"):
                    # A no-stall channel's sender sees no stall (WA-40,
                    # re:TI-943): its stall input is tied low here. The
                    # receiver's stall still drives the net, which the
                    # checker bank reads (its no_stall contract); check-top
                    # refuses an untied one.
                    ex = "1'b0"
                if sig in ("stall", "credit") and c["src"] == t and c.get("level"):
                    # A level's sender sees neither (schema level; WI-128,
                    # TI-962 (b)): both inputs are tied low here. The
                    # receiver's credit and stall still drive the nets,
                    # which the checker bank reads (level_no_credit,
                    # level_no_stall); check-top refuses an untied one.
                    ex = "1'b0"
            if tr:
                trconns.append((tr, ".%s(%s)" % (pname, ex)))
            else:
                conns.append(".%s(%s)" % (pname, ex))
        # A credit-on-receipt end's credit: the wrapper's own port (cor_ends).
        for x, side, cp in block_ends(t, i, ports[t], cinst):
            ci = cinst[x]
            if side == "dst" and (t, ci["chan"]["name"][4:]) in cor_ends():
                for sl in range(ci["chan"]["rate"]):
                    conns.append(".%s(%s)" % (port_nm(ci["chan"], cp, sl, "credit"),
                                              seg_net(ci, sl, "credit", nsegs(ci) - 1)))
        for o, (x, j) in enumerate(ft.get(k, [])):
            ci = cinst[x]
            for side, jj in (("i", j - 1), ("o", j)):
                pre = ft_side(o, side)
                for sl in range(ci["chan"]["rate"]):
                    for sig in ("valid", "payload", "credit", "stall"):
                        conns.append(".%s%s(%s)" % (pre, port_nm(ci["chan"], None, sl, sig),
                                                    seg_net(ci, sl, sig, jj)))
                    trconns.append(("CCV_TRACE", ".%s%s(%s)" % (
                        pre, port_nm(ci["chan"], None, sl, "tid"), seg_net(ci, sl, "tid", jj))))
                conns.append(".%s%s(%s)" % (pre, port_nm(ci["chan"], None, None, "wake"),
                                            seg_net(ci, None, "wake", jj)))
        L.append("  %s %s%s (" % (mod, "#(%s) " % ", ".join(pov) if pov else "", n))
        L.append("    " + ",\n    ".join(conns))
        L += guarded(trconns, lambda x: x, lead="  , ")
        L.append("  );")
        L.append("")
    # the checker bank
    # The bank's vectors are in slot-map order -- channel instance by channel
    # instance, then slot -- with slot 0 at the LSB, so {last, ..., first}.
    # Segment 0 of each: where the link leaves the source's wrapper.
    def cat(sig):
        nets = [seg_net(ci, s, sig, 0)
                for ci in cinst for s in range(ci["chan"]["rate"])]
        return "{%s}" % ", ".join(reversed(nets))
    def cat_wake():
        nets = [seg_net(ci, None, "wake", 0) for ci in cinst]
        return "{%s}" % ", ".join(reversed(nets))
    L.append("`ifdef CCV_CHECK")
    L.append("  // The SAME checker bank the C++ skeleton Verilates, on the real")
    L.append("  // nets: the one thing here that is not a block. It only observes,")
    L.append("  // and it is absent unless CCV_CHECK is defined, so synthesis and")
    L.append("  // the floorplan never see it.")
    L.append("  ccv_common_chk_bank u_checkers (")
    L.append("    .clk(core_clk), .rst_n(rst_n), .force_atomic(1'b0), .pair_enable(1'b1),")
    L.append("    // The declared credit exemptions (schema credit_exempt; AR 436,")
    L.append("    // TI-619) are not in force here yet: the DPI host refuses a run")
    L.append("    // whose blocks take them (CCV_CREDIT_EXEMPT, a3_credit_free).")
    L.append("    .exempt_en(1'b0),")
    L.append("    .valid(%s)," % cat("valid"))
    L.append("    .credit(%s)," % cat("credit"))
    L.append("    .stall(%s)," % cat("stall"))
    L.append("    .payload(%s)," % cat("payload"))
    # Each level hold's fabric (schema level_hold; AR 497, MI-141, TI-718),
    # the broadcast net as the channel's source reads it, in gen-skel's
    # holds() order (channel instance order); none, one bit tied low.
    hl = [ci["chan"]["hold"]["fabric"] for ci in cinst if ci["chan"]["hold"]]
    L.append("    .hold_lvl(%s)," % ("{%s}" % ", ".join(reversed(hl)) if hl else "1'b0"))
    L.append("    .wake(%s)," % cat_wake())
    # Each channel instance's receiver's gate state, in the bank's channel
    # instance order; the testbench end of EXTERNAL never sleeps.
    rxg = ["1'b0" if ci["dst"] is None else "%s_clk_gated" % names[ci["dst"]][2:]
           for ci in reversed(cinst)]
    L.append("    .rx_gated({%s})" % ", ".join(rxg))
    L.append("`ifdef CCV_TRACE")
    L.append("    , .tid(%s)" % cat("tid"))
    L.append("`endif")
    L.append("  );")
    L.append("`endif")
    L.append("")
    L.append("endmodule")
    return "\n".join(L) + "\n"


def pins(common):
    """The core's own pins: a broadcast no block reads, marked pin (PF-66)."""
    return [n for n, _, _, f in common if f.get("kind") == "broadcast" and f.get("pin")]


def gen_tb(d, binst, chans, common):
    NB = len(binst)
    cw = {n: w for n, _, w, _ in common}
    hw = {n: f.get("host_width", w) for n, _, w, f in common}   # the top's own ports
    ext = [c for c in chans if "EXTERNAL" in (c["src"], c["dst"])]
    L = [BANNER.replace("// Produced", "// Produced"), "`timescale 1ns/1ps"]
    L.append("// Clock, reset and tie-offs for ccv_top. With stub blocks nothing")
    L.append("// moves; what this proves is that the whole top elaborates and runs")
    L.append("// in each simulator, with the checker bank attached under CCV_CHECK.")
    L.append("// The machine's real testbench is the C++ skeleton (sim/skel/).")
    L.append("module tb;")
    L.append("  logic core_clk = 1'b0, rst_n = 1'b0;")
    L.append("  // The CSR owner's host side, idle.")
    L.append("  logic %scsr_rsp;" % rng(cw["csr_rsp"]))
    L.append("  logic csr_credit;")
    conns = [".core_clk(core_clk)", ".rst_n(rst_n)", ".csr_valid(1'b0)", ".csr_req('0)",
             ".csr_rsp(csr_rsp)", ".csr_credit(csr_credit)"]
    for n in pins(common):              # the core's own pins (PF-66), read by nothing
        L.append("  logic %s%s;" % (rng(cw[n]), n))
        conns.append(".%s(%s)" % (n, n))
    tr = []
    phantom = None
    for c in ext:
        base = c["name"][4:]
        out = c["src"] != "EXTERNAL"
        r = c["rate"]
        if out:
            L.append("  logic %s%s_valid;" % (rng(r), base))
            L.append("  logic %s%s_payload;" % (rng(r * c["bits"]), base))
            L.append("  logic %s%s_credit = '0;" % (rng(r), base))
            L.append("  logic %s_wake;" % base)
            conns += [".%s_valid(%s_valid)" % (base, base),
                      ".%s_payload(%s_payload)" % (base, base),
                      ".%s_credit(%s_credit)" % (base, base),
                      ".%s_stall('0)" % base,
                      ".%s_wake(%s_wake)" % (base, base)]
            phantom = base
            L.append("`ifdef CCV_TRACE")
            L.append("  logic %s%s_tid;" % (rng(r * 64), base))
            L.append("`endif")
            tr.append(".%s_tid(%s_tid)" % (base, base))
        else:
            L.append("  logic %s%s_credit, %s_stall;" % (rng(r), base, base))
            conns += [".%s_valid('0)" % base, ".%s_payload('0)" % base,
                      ".%s_credit(%s_credit)" % (base, base),
                      ".%s_stall(%s_stall)" % (base, base),
                      ".%s_wake(1'b0)" % base]
            tr.append(".%s_tid('0)" % base)
    L.append("")
    L.append("  ccv_top u_top (")
    L.append("    " + ",\n    ".join(conns))
    L.append("`ifdef CCV_TRACE")
    L.append("    , " + ",\n      ".join(tr))
    L.append("`endif")
    L.append("  );")
    L.append("")
    L.append("  always #5 core_clk = ~core_clk;")
    L.append("  initial begin")
    L.append("    repeat (3) @(posedge core_clk);")
    L.append("    rst_n = 1'b1;")
    L.append("    // +phantom: a credit returned to the core for nothing it sent.")
    L.append("    // The negative control for the checker bank INSIDE the SV top --")
    L.append("    // with stub blocks, a quiet run looks the same whether the bank")
    L.append("    // is connected or not.")
    L.append("    if ($test$plusargs(\"phantom\")) begin")
    L.append("      repeat (4) @(posedge core_clk);")
    L.append("      #1 %s_credit = '1;" % phantom)
    L.append("      @(posedge core_clk);")
    L.append("      #1 %s_credit = '0;" % phantom)
    L.append("    end")
    L.append("    repeat (50) @(posedge core_clk);")
    L.append("    if (%s_valid !== '0) $display(\"TOP_UNEXPECTED_TRAFFIC\");"
             % [c for c in ext if c["src"] != "EXTERNAL"][0]["name"][4:])
    L.append("    $display(\"TOP_OK\");")
    L.append("    $finish;")
    L.append("  end")
    L.append("endmodule")
    return "\n".join(L) + "\n"


# -- SV-hosted C++ blocks ------------------------------------------------------
#
# The C++ skeleton's blocks, hosted INSIDE the SV top: a shim per block type
# with the same module name and the same included port list as the stub, so
# swapping a stub, a shim or real RTL is one file-list change, in any mix.
# The shim samples every channel signal it can see at its clock edge -- its
# inputs AND its own registered outputs, since a sender reads back its valid
# and a held payload -- hands them to sim/skel/dpi_host.cpp, which runs the
# C++ block for that cycle, and registers what the block drove. What crosses
# a block boundary is then an SV net, never a C++ object: the top-level
# Verilog does the stitching.
#
# The sample and drive vectors are concatenations in port-list order, the
# first port at the LSB; sim/generated/ccv_dpi_ports.h describes the same
# order to the host, from the same port list, so the two cannot disagree.
# `_wake` is not sampled: no C++ block sleeps or wakes yet (Q-33), so a shim
# drives it low, as a stub does.

SIGS = ("valid", "payload", "credit", "stall", "tid")
FAB = {}   # fabric port name -> its index in gen-skel's kFabs (load())


def dpi_ports(P):
    """The ports a shim samples, in order: every channel port but wake, and
    the fabric ports (kill's broadcast and gather), which a C++ block drives
    and reads through the host's fabric state."""
    return [p for p in P if (p[6] is not None and p[6][3] != "wake") or
            (p[6] is None and p[2] in FAB)]


def ext_ports(chans):
    """The testbench's end of every EXTERNAL channel, as port tuples."""
    P = [("input", 1, "core_clk", False, None, None, None),
         ("input", 1, "rst_n", False, None, None, None)]
    for c in chans:
        if c["src"] == "EXTERNAL":
            P += chan_ports(c, "output", [None])
        elif c["dst"] == "EXTERNAL":
            P += chan_ports(c, "input", [None])
    return P


def gen_shim(btype, P, own_ports=False, shadow=False):
    """A block type whose behaviour is the C++ skeleton's, over DPI-C.
    shadow: module <btype>_dpi, the model shadowing the block's RTL
    inside a wrapper that takes the block's name (RCU's, RI-42/44:
    test/rcu/ccv_rcu_svh.sv). It registers as its parent's path, since the
    host binds a shim to its block by the path's last name."""
    S = dpi_ports(P)
    O = [p for p in S if p[0] == "output"]
    sw = sum(p[1] for p in S)
    ow = sum(p[1] for p in O)
    ext = btype == "ext"
    # EXTERNAL is testbench, not a block, so its shim is named as one
    # (tb_ext, in test/top/) rather than in the design's namespace (OI-37).
    mod = "tb_ext" if ext else ("%s_dpi" % btype if shadow else "ccv_%s" % btype)
    L = [BANNER]
    L.append("// SV-HOSTED C++ for %s: the C++ skeleton's %s, run through DPI-C" % (
        mod, "testbench end of EXTERNAL" if ext else "functional stub"))
    L.append("// by sim/skel/dpi_host.cpp. Same module name and port list as the")
    L.append("// stub in rtl/top/stubs/ and the real RTL to come, so any mix of the")
    L.append("// three is a file-list change; tools/check-sv-hosted.sh builds the top")
    L.append("// from these alone and requires the run the C++ skeleton produces.")
    L.append("//")
    L.append("// At each edge of its clock: sample every channel signal (%d bits," % sw)
    L.append("// first port at the LSB), let the C++ block run its cycle, register")
    L.append("// what it drove (%d bits). Common-port outputs sit inactive, as in" % ow)
    L.append("// the stub. Simulation only, and only with the trace sideband: the")
    L.append("// C++ blocks carry trace identity on every message.")
    L.append("`include \"ccv_interfaces.svh\"")
    L.append("")
    L.append("/* verilator lint_off UNUSEDSIGNAL */")
    if own_ports:
        L.append("module %s (" % mod)
        plain = [p for p in P if not p[3]]
        trace = [p for p in P if p[3]]
        for k, (dr, w, name, _, doc, typ, _m) in enumerate(plain):
            sep = "," if k != len(plain) - 1 else ""
            L.append("  %-6s %s%s%s" % (dr, decl(w, typ), name, sep))
        L += guarded([(p[3], p) for p in trace],
                     lambda p: "%-6s %s%s" % (p[0], decl(p[1], p[5]), p[2]))
        L.append(");")
    else:
        L.append("module %s (" % ("%s_dpi" % btype if shadow else "ccv_%s" % btype))
        L.append("  `include \"ccv_%s_ports.svh\"" % btype)
        L += bist_include(btype)
        L.append(");")
    if not ext:
        L += gate_lines("1'b0", "a C++ block's idleness is not visible here")
    L.append("`ifndef CCV_TRACE")
    L.append("  // Refused at elaboration: without _tid there is no identity to carry.")
    L.append("  ccv_sv_hosted_needs_CCV_TRACE u_needs_trace ();")
    L.append("`else")
    L.append("  import \"DPI-C\" context function int ccv_dpi_register(input string path);")
    L.append("  import \"DPI-C\" function bit ccv_dpi_skew(input int h);")
    L.append("  import \"DPI-C\" context function void ccv_dpi_cycle_%s(" % btype)
    L.append("    input int h, input longint cyc, input bit rst,")
    L.append("    input bit [%d:0] sample, output bit [%d:0] drive);" % (sw - 1, ow - 1))
    L.append("")
    L.append("  int h;")
    if shadow:
        L.append("  // The wrapper's path: this instance's, its last name dropped.")
        L.append("  function automatic string parent_path(input string p);")
        L.append("    for (int i = p.len() - 1; i >= 0; i--) if (p[i] == \".\") return p.substr(0, i - 1);")
        L.append("    return p;")
        L.append("  endfunction")
    L.append("  bit skew;              // negative control: one extra register")
    # The count starts in the initial block, not in its declaration: a
    # declared value that a process also assigns is PROCASSINIT under
    # Verilator 5.052 -Wall.
    L.append("  longint cyc;")
    L.append("  bit [%d:0] drv, q, q2;" % (ow - 1))
    L.append("  initial begin")
    L.append("    cyc = 0;")
    L.append("    h = ccv_dpi_register(%s);" % (
        "parent_path($sformatf(\"%m\"))" if shadow else "$sformatf(\"%m\")"))
    L.append("    skew = ccv_dpi_skew(h);")
    L.append("  end")
    if ext:
        L.append("  // The testbench, not a block: no gate, and it never sleeps.")
        L.append("  always @(posedge core_clk) begin")
    else:
        L.append("  // On the gate's clock, as a real block runs. No C++ block sleeps")
        L.append("  // yet (Q-33), so the gate is tied open and gclk is core_clk's")
        L.append("  // edges through the ctech ICG.")
        L.append("  always @(posedge gclk) begin")
    L.append("    ccv_dpi_cycle_%s(h, cyc, !rst_n, {" % btype)
    names = [p[2] for p in reversed(S)]
    for k in range(0, len(names), 3):
        chunk = ", ".join(names[k:k + 3])
        L.append("      %s%s" % (chunk, "," if k + 3 < len(names) else ""))
    L.append("    }, drv);")
    L.append("    q <= drv;")
    L.append("    q2 <= q;")
    L.append("    cyc <= cyc + 1;")
    L.append("  end")
    L.append("  assign {")
    names = [p[2] for p in reversed(O)]
    for k in range(0, len(names), 3):
        chunk = ", ".join(names[k:k + 3])
        L.append("    %s%s" % (chunk, "," if k + 3 < len(names) else ""))
    L.append("  } = skew ? q2 : q;")
    L.append("`endif")
    for dr, w, name, tr, _, _t, m in P:
        if dr != "output" or (m is not None and m[3] != "wake") or (m is None and name in FAB):
            continue
        if name == "clk_gated" and not ext:
            continue            # the gate's own report
        if tr:
            L.append("`ifdef %s" % tr)
        if w > 8192:
            L.append("  /* verilator lint_off WIDTHCONCAT */")
            L.append("  assign %s = '0;  // %d bits, intended" % (name, w))
            L.append("  /* verilator lint_on WIDTHCONCAT */")
        else:
            L.append("  assign %s = '0;" % name)
        if tr:
            L.append("`endif")
    L.append("endmodule")
    L.append("/* verilator lint_on UNUSEDSIGNAL */")
    return "\n".join(L) + "\n"


def gen_dpi_header(types):
    """sim/generated/ccv_dpi_ports.h: each shim's sample order, for the host.
    `types` is [(name, P)], EXTERNAL's end last as `ext`."""
    L = ["// GENERATED FILE -- DO NOT EDIT. From tools/gen-top.py, with the",
         "// SV-hosted shims in rtl/top/dpi/: each shim's sample vector, in order,",
         "// first entry at the LSB. `copy` -1 is the instance's own copy (a block",
         "// that IS one copy of a replicated channel); `out` is from the block's side.",
         "#ifndef CCV_DPI_PORTS_H",
         "#define CCV_DPI_PORTS_H",
         "#include <cstdint>",
         "",
         "namespace ccv {",
         "namespace skel {",
         "",
         "// FABRIC: `chan` is the fabric's index in kFabs; at a gather's end the",
         "// port is the whole vector, a source's copy per width, in kFabs order.",
         "enum class DpiSig : uint8_t { VALID, PAYLOAD, CREDIT, STALL, TID, FABRIC };",
         "struct DpiPort { uint16_t chan; int16_t copy; uint8_t slot; DpiSig sig;",
         "                 uint32_t width; bool out; };",
         "struct DpiType { const char *name; const DpiPort *ports; unsigned nports;",
         "                 uint32_t sample_bits, drive_bits; };",
         ""]
    for t, P in types:
        S = dpi_ports(P)
        L.append("inline constexpr DpiPort kDpiPorts_%s[] = {" % t)
        for dr, w, name, _tr, _d, _ty, m in S:
            if m is None:
                L.append("  {%d, -1, 0, DpiSig::FABRIC, %d, %s},  // %s" % (
                    FAB[name], w, "true" if dr == "output" else "false", name))
                continue
            c, cp, sl, sig = m
            L.append("  {%d, %d, %d, DpiSig::%s, %d, %s},  // %s" % (
                c["id"], -1 if cp is None else cp, sl, sig.upper(), w,
                "true" if dr == "output" else "false", name))
        L.append("};")
    L.append("")
    L.append("inline constexpr DpiType kDpiTypes[] = {")
    for t, P in types:
        S = dpi_ports(P)
        L.append("  {\"%s\", kDpiPorts_%s, %d, %d, %d}," % (
            t, t, len(S), sum(p[1] for p in S),
            sum(p[1] for p in S if p[0] == "output")))
    L.append("};")
    L.append("constexpr unsigned kNumDpiTypes = %d;" % len(types))
    L.append("")
    L.append("/// X(type, index into kDpiTypes): one ccv_dpi_cycle_<type> per shim.")
    L.append("#define CCV_DPI_TYPES(X) \\")
    L.append(" \\\n".join("  X(%s, %d)" % (t, k) for k, (t, _) in enumerate(types)))
    L.append("")
    L.append("} // namespace skel")
    L.append("} // namespace ccv")
    L.append("#endif")
    return "\n".join(L) + "\n"


def gen_tb_hosted(chans, common):
    """The testbench for the SV-hosted run: clock, reset, the top, and the
    EXTERNAL end as one more shim. It asks the host each cycle whether the
    kernel is finished, by the same rule the C++ skeleton's loop applies."""
    cw = {n: w for n, _, w, _ in common}
    hw = {n: f.get("host_width", w) for n, _, w, f in common}   # the top's own ports
    ext = [c for c in chans if "EXTERNAL" in (c["src"], c["dst"])]
    L = [BANNER, "`timescale 1ns/1ps"]
    L.append("// The SV-hosted run: ccv_top built from rtl/top/dpi/ shims, so")
    L.append("// every block is the C++ skeleton's and every connection between them")
    L.append("// is this top's Verilog. The kernel, trace and negative controls come")
    L.append("// in as plusargs the host reads (+ccv_oracle= +ccv_trace= +ccv_break=")
    L.append("// +ccv_shim_delay=<instance> +ccv_cycles=). Reset is low for the first")
    L.append("// two edges, as in the C++ skeleton's loop.")
    L.append("`include \"ccv_interfaces.svh\"")
    L.append("module tb;")
    L.append("  logic core_clk = 1'b0, rst_n = 1'b0;")
    L.append("  // The CSR owner's host side: idle, and nothing here reads it.")
    L.append("  /* verilator lint_off UNUSEDSIGNAL */")
    L.append("  logic %scsr_rsp;" % rng(cw["csr_rsp"]))
    L.append("  logic csr_credit;")
    for n in pins(common):              # the core's own pins (PF-66)
        L.append("  logic %s%s;" % (rng(cw[n]), n))
    L.append("  /* verilator lint_on UNUSEDSIGNAL */")
    conns = [".core_clk(core_clk)", ".rst_n(rst_n)", ".csr_valid(1'b0)", ".csr_req('0)",
             ".csr_rsp(csr_rsp)", ".csr_credit(csr_credit)"]
    conns += [".%s(%s)" % (n, n) for n in pins(common)]
    ncommon = len(conns)                 # tb_ext takes the channels after these
    econns = [".core_clk(core_clk)", ".rst_n(rst_n)"]
    tr, etr = [], []
    for c in ext:
        for dr, w, name, t, _, typ, _m in chan_ports(c, "output", [None]):
            if t:
                L.append("`ifdef CCV_TRACE")
                L.append("  %s%s;" % (decl(w, typ), name))
                L.append("`endif")
                tr.append(".%s(%s)" % (name, name))
            else:
                L.append("  %s%s;" % (decl(w, typ), name))
                conns.append(".%s(%s)" % (name, name))
    L.append("")
    L.append("  ccv_top u_top (")
    L.append("    " + ",\n    ".join(conns))
    L.append("`ifdef CCV_TRACE")
    L.append("    , " + ",\n      ".join(tr))
    L.append("`endif")
    L.append("  );")
    L.append("  tb_ext u_ext (")
    L.append("    " + ",\n    ".join(econns + conns[ncommon:]))
    L.append("`ifdef CCV_TRACE")
    L.append("    , " + ",\n      ".join(tr))
    L.append("`endif")
    L.append("  );")
    L.append("")
    L.append("  import \"DPI-C\" context function bit ccv_dpi_done(input longint cyc);")
    L.append("  import \"DPI-C\" context function void ccv_dpi_report();")
    L.append("  initial forever #5 core_clk = ~core_clk;")
    L.append("  // Off the edge, so no block samples it mid-change.")
    L.append("  initial begin")
    L.append("    repeat (2) @(posedge core_clk);")
    L.append("    #1 rst_n = 1'b1;")
    L.append("  end")
    L.append("  // Between edges every block has run the cycle: ask whether it is over.")
    # As the shims' cycle count: initialised in a process (PROCASSINIT).
    L.append("  longint c;")
    L.append("  initial c = 0;")
    L.append("  always @(negedge core_clk) begin")
    L.append("    if (ccv_dpi_done(c)) begin")
    L.append("      ccv_dpi_report();")
    L.append("      $finish;")
    L.append("    end")
    L.append("    c <= c + 1;")
    L.append("  end")
    L.append("endmodule")
    return "\n".join(L) + "\n"


def rpt_units(binst, cinst, names, ports, ft, plan):
    """Every repeater the design instantiates, one timing and clock-gating
    unit per distinct parameterisation, checked like any module (Daniel,
    2026-10-18: the 2% or fewer-than-8 ungated allowance, and enables only
    from its own flops), as tools/check-cg.py and check-ngd.py read them. A
    feedthrough of no stages is wires and has nothing to check."""
    seen = {}
    for k, (t, i) in enumerate(binst):
        _, vals, _ = plan[k]
        where = [(x, cp, rpt_param(cinst[x]["chan"], cp), bnd(t, cinst[x]["chan"]),
                  side == "dst",
                  side == "dst" and (t, cinst[x]["chan"]["name"][4:]) in cor_ends())
                 for x, side, cp in block_ends(t, i, ports[t], cinst)]
        where += [(x, None, ft_param(cinst[x], o), 0, False, False)
                  for o, (x, _) in enumerate(ft.get(k, []))]
        for x, cp, prm, b, dend, cor in where:
            st = vals[prm]
            if not st + b:
                continue
            c = cinst[x]["chan"]
            # DST_END matters only where it moves the boundary's lead slice:
            # a flopped destination end with link stages and a lead; and at
            # a credit-on-receipt end, whose boundary stage it names.
            co = int(bool(b and dend and cor))
            de = int(bool(b and dend and (c["lead_mask"] or co)))
            key = (st, b, de, co, c["rate"], c["bits"], c["lead_mask"])
            seen.setdefault(key, []).append("%s %s" % (names[k][2:], prm))
    units = []
    for (st, b, de, co, r, w, lead), users in sorted(seen.items()):
        lit = "%d'h%x" % (w, lead)
        extra = dict(({"DST_END": 1} if de else {}), **({"CREDIT_ON_RECEIPT": 1} if co else {}))
        units.append({
            "name": "rpt_s%d%s%s%s_n%d_w%d_l%s" % (st, "_b%d" % b if b else "",
                                                  "_dst" if de else "", "_cor" if co else "",
                                                  r, w, lead_tag(lead)),
            "module": "ccv_common_rpt",
            "files": ["rtl/phys/ccv_common_rpt.sv"],
            "params": dict({"STAGES": st, "BOUNDARY": b, "RST_STAGES": rpt_rst_stages(),
                            "SLOTS": r, "PAYLOAD_W": w, "LEAD_MASK": lit}, **extra),
            "clock": "clk",
            "reset": "!rst_n",
            "instances": users,
            "bench": {
                # The payload ports are S x W bits wide, past Verilator's
                # default trace width on the widest channels, and check-cg
                # reads them from the VCD.
                "build": ("verilator --binary --timing --trace --trace-max-width %d "
                          "-Wno-fatal -Wno-lint -Wno-style "
                          "-Irtl/include -Irtl/generated --top-module tb_cg_rpt -GSTAGES=%d -GRST_STAGES=%d "
                          "-GBOUNDARY=%d -GDST_END=%d%s -GS=%d -GW=%d \"-GLEAD=%s\" --Mdir {dir} -o tb "
                          "rtl/ccv_assert_pkg.sv rtl/phys/ccv_common_rpt.sv test/cg/tb_cg_rpt.sv"
                          % (max(4096, r * w), st, rpt_rst_stages(), b, de, " -GCOR=1" if co else "", r, w, lit)),
                "run": "{dir}/tb +scenario={scenario} +vcd={vcd}",
                "scope": "tb_cg_rpt.dut"}})
    return json.dumps({
        "_comment": "Generated by tools/gen-top.py from params/links.json and the schema: one "
                    "unit per distinct repeater the design instantiates (stages, slots, payload "
                    "width, lead mask), each checked like any module by tools/check-cg.py and "
                    "tools/check-ngd.py. Do not edit.",
        "units": units}, indent=2) + "\n"


def gen_cr(btype, chans, cinst):
    """Each channel end of a block type as localparams for the common credit
    ends (rtl/common/ccv_common_cr_*; TI-537, AR 415 and 428): included in
    the block's body, `include "ccv_<blk>_cr.svh". Per end, from
    params/links.json and the schema, the same entries the checkers and the
    skeleton read:
      CR_<CH>_FLOPPED  1 where the end's wrapper holds its boundary flop,
                       0 at a no_flop end, where the block's own register is it
      CR_<CH>_DEPTH    the slot's credits: the schema's credits_param, else
                       CCV_CREDIT_DEPTH, plus 2(N + bnd_rx), plus 1 for a
                       REG_LATE sender built in RTL (credit_form)
      CR_<CH>_AVAIL    the sending end's form, "COMB", "REG" or "REG_LATE"
    A replicated channel whose copies differ in depth names each copy,
    CR_<CH>_C<NN>_DEPTH."""
    L = [BANNER]
    L.append("// The channel ends of ccv_%s, for the common credit ends" % btype)
    L.append("// (rtl/common/ccv_common_cr_*): FLOPPED, DEPTH and, at a sending end,")
    L.append("// AVAIL, from params/links.json and the schema. Included in the block's")
    L.append("// body; the checkers and the C++ skeleton read the same entries.")
    for c in chans:
        side = "src" if c["src"] == btype else "dst" if c["dst"] == btype else None
        if side is None:
            continue
        ch = c["name"][4:]
        up = ch.upper()
        base = ("%s::%s" % (gs.PKG[c["credits_param"]], c["credits_param"])
                if c["credits_param"] else "ccv_params_pkg::CCV_CREDIT_DEPTH")
        depths = []
        for ci in cinst:
            if ci["chan"] is not c:
                continue
            rx = 0 if ci["cor"] else ci["bnd_rx"]
            depths.append((ci["inst"], 2 * (ci["stages"] + rx) + c["late"]))
        L.append("  // %s, %s end (%s -> %s)" % (c["name"], "sending" if side == "src" else
                                                 "receiving", c["src"], c["dst"]))
        L.append("  localparam bit CR_%s_FLOPPED = 1'b%d;"
                 % (up, 0 if (btype, ch) in NO_FLOP else 1))
        if len({x for _, x in depths}) <= 1:
            L.append("  localparam int CR_%s_DEPTH = %s + %d;" % (up, base, depths[0][1]))
        else:
            for i, x in depths:
                L.append("  localparam int CR_%s_C%02d_DEPTH = %s + %d;" % (up, i, base, x))
        if side == "src":
            L.append("  localparam CR_%s_AVAIL = \"%s\";" % (up, c["form"]))
    return "\n".join(L) + "\n"


def main():
    check = "--check" in sys.argv
    d, blocks, binst, chans, cinst, ninst, common = load()
    BIST.update(bist_ports(blocks))
    ports = {b["name"]: block_ports(b["name"], chans, ninst, common, len(binst))
             for b in blocks}
    reuse = ccv_links.hard_reuse([b["name"] for b in blocks])
    ends = {}
    for t, i in binst:
        for x, _, _ in block_ends(t, i, ports[t], cinst):
            ends.setdefault(t, set()).add(cinst[x]["chan"]["name"][4:])
    NO_FLOP.update(ccv_links.no_flop([b["name"] for b in blocks], ends))
    targets = [(os.path.join(TOPDIR, "ccv_top.sv"),
                gen_top(d, binst, chans, cinst, ninst, common, ports, reuse)),
               (os.path.join(TBDIR, "tb_top.sv"),
                gen_tb(d, binst, chans, common))]
    for b in blocks:
        t = b["name"]
        targets.append((os.path.join(TOPDIR, "ports", "ccv_%s_ports.svh" % t),
                        gen_ports(t, ports[t])))
        if BIST.get(t):
            targets.append((os.path.join(TOPDIR, "ports", "ccv_%s_bist_ports.svh" % t),
                            gen_bist_ports(t, BIST[t])))
        targets.append((os.path.join(TOPDIR, "ports", "ccv_%s_cr.svh" % t),
                        gen_cr(t, chans, cinst)))
        targets.append((os.path.join(TOPDIR, "stubs", "ccv_%s.sv" % t),
                        gen_stub(t, ports[t])))
        targets.append((os.path.join(TOPDIR, "dpi", "ccv_%s.sv" % t),
                        gen_shim(t, ports[t])))
    # RCU's model as the shadow of its RTL in the SV top (CCV_RCU_RTL,
    # RI-44): outside dpi/, which the plain SV-hosted build globs.
    # Named as RCU's sub-block (rcu_<name>, CCV-L28): after ccv_rcu only a
    # wrapper's _w may follow.
    targets.append((os.path.join(TOPDIR, "dpi-shadow", "rcu_dpi.sv"),
                    gen_shim("rcu", ports["rcu"], shadow=True)))
    # PCA's the same (CCV_PCA_RTL, PI-34 (2)): test/pca/ccv_pca_svh.sv.
    targets.append((os.path.join(TOPDIR, "dpi-shadow", "pca_dpi.sv"),
                    gen_shim("pca", ports["pca"], shadow=True)))
    # DCU's the same (CCV_DCU_RTL, DI-276; MA 630, 635): the interim
    # ccv_dcu drives the top in test/dcu/ccv_dcu_svh.sv, the model shadows.
    targets.append((os.path.join(TOPDIR, "dpi-shadow", "dcu_dpi.sv"),
                    gen_shim("dcu", ports["dcu"], shadow=True)))
    names = [inst_name(t, i, ninst[t]) for t, i in binst]
    ft = feedthroughs(binst, cinst)
    plan = wrapper_plan(binst, cinst, ports, names, ft, reuse)
    made = set()
    for k, (t, i) in enumerate(binst):
        mod, vals, baked = plan[k]
        if mod in made:
            continue
        made.add(mod)
        users = [names[j][2:] for j in range(len(binst)) if plan[j][0] == mod]
        targets.append((os.path.join(TOPDIR, "wrap", "%s.sv" % mod),
                        gen_wrapper(t, mod, ports[t], block_ends(t, i, ports[t], cinst),
                                    ft.get(k, []), cinst, ninst,
                                    vals if baked else None, users)))
    targets.append((os.path.join(TOPDIR, "rpt-units.json"),
                    rpt_units(binst, cinst, names, ports, ft, plan)))
    eports = ext_ports(chans)
    targets.append((os.path.join(TBDIR, "tb_ext.sv"),
                    gen_shim("ext", eports, own_ports=True)))
    targets.append((os.path.join(TBDIR, "tb_sv_hosted.sv"),
                    gen_tb_hosted(chans, common)))
    # A build product, like the rest of sim/generated/: written, not tracked.
    hdr = os.path.join(ROOT, "sim", "generated", "ccv_dpi_ports.h")
    htext = gen_dpi_header([(b["name"], ports[b["name"]]) for b in blocks] +
                           [("ext", eports)])
    os.makedirs(os.path.dirname(hdr), exist_ok=True)
    if not os.path.exists(hdr) or open(hdr).read() != htext:
        open(hdr, "w").write(htext)
    stale = []
    for path, text in targets:
        os.makedirs(os.path.dirname(path), exist_ok=True)
        cur = open(path).read() if os.path.exists(path) else None
        if cur != text:
            stale.append(os.path.relpath(path, ROOT))
            if not check:
                open(path, "w").write(text)
    # A wrapper module that no longer exists (a feedthrough removed from
    # params/links.json) must not linger: it would still compile, unused.
    wdir = os.path.join(TOPDIR, "wrap")
    want = {os.path.basename(p) for p, _ in targets if os.path.dirname(p) == wdir}
    for f in sorted(os.listdir(wdir)):
        if f.endswith(".sv") and f not in want:
            stale.append(os.path.relpath(os.path.join(wdir, f), ROOT))
            if not check:
                os.remove(os.path.join(wdir, f))
    # A file this generator wrote last run and no longer does (OI-40).
    stale += genout.sync("gen-top", [p for p, _ in targets] + [hdr], check)
    msg = ("%d files: top, %d port lists, %d stubs, %d DPI shims, %d wrappers, "
           "2 testbenches" % (len(targets), len(blocks), len(blocks),
                              len(blocks) + 1, len(want)))
    if check:
        if stale:
            sys.stderr.write("stale: %s\n  run tools/gen-top.py\n"
                             % ", ".join(stale[:5]))
            return 1
        print("  SV top up to date (%s)" % msg)
        return 0
    print("  generated SV top (%s)" % msg)
    return 0


if __name__ == "__main__":
    sys.exit(main())
