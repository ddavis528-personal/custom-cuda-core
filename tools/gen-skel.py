#!/usr/bin/env python3
"""Generate the Stage 3 skeleton's wiring from schema/interfaces.json.

Two outputs, both derived, neither hand-maintained:

  sim/generated/ccv_skel_wiring.h      block instances, channel instances,
                                       per-field bit layout, slot map (C++)
  rtl/generated/ccv_common_chk_bank.sv   one ccv_common_chk_credit per slot of
                                       every channel instance (SV)

WHY THE CHECKER BANK IS SV, VERILATED INTO THE C++ SKELETON. Stage 3's exit
criterion includes "zero interface assertion violations", and the skeleton is
C++. The obvious move is a C++ port of the checker, and that is the wrong one:
it is a second implementation of the protocol, which drifts from the first,
and a checker that disagrees with the RTL's checker makes "zero violations" a
statement about the port. Verilating the SAME module means the skeleton and
every future RTL block are judged by identical logic, and the load-bearing
EV_CH_XFER stream comes from identical code on both sides -- which is what
makes 4d correlation compare like with like.

PAYLOAD LAYOUT IS THE SV PACKED LAYOUT. The first declared field is the most
significant, so a field's lsb is the total width of the fields AFTER it. The
C++ side must use exactly this or a swapped-in RTL block sees garbage (F-12:
packed-struct offsets are invisible at the C++ boundary, so they are
generated, never assumed).

INSTANCES. A channel whose endpoint is a multi-instance block is replicated
per instance -- LANE has 32, so rcu->lane and lane->rcu are 32 channels each.
A channel with BOTH endpoints multi-instance has no defined pairing and is a
generation error rather than a guess.

RATE > 1 is modelled as `rate` independent SLOTS, each a complete four-signal
credited channel with its own checker. That is the literal reading of "every
channel follows the common conventions", and it is an ASSUMPTION: the specs
say only "rate is per cycle at peak". It is isolated in the slot map, so the
alternative -- one valid vector with a shared credit pool -- changes this
generator and the skeleton's Channel class, nothing else.
"""
import json
import os
import re
import sys
from ccv_schema import field_width, copy_base
import ccv_links
import genout

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCHEMA = os.path.join(ROOT, "schema", "interfaces.json")
PARAMS = os.path.join(ROOT, "params", "ccv_params.json")
BLOCKS = os.path.join(ROOT, "params", "blocks.json")
OUT_H = os.path.join(ROOT, "sim", "generated", "ccv_skel_wiring.h")
OUT_SV = os.path.join(ROOT, "rtl", "generated", "ccv_common_chk_bank.sv")
# The probe is a test harness, not design: it sits beside its C++ include
# rather than in rtl/, where every module takes a design shape (OI-37).
OUT_PROBE_SV = os.path.join(ROOT, "sim", "generated", "tb_layout_probe.sv")
OUT_PROBE_INC = os.path.join(ROOT, "sim", "generated", "tb_layout_probe.inc")
OUT_SLOTS_MD = os.path.join(ROOT, "docs", "skeleton-slots.md")

BANNER_C = """// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-skel.py from schema/interfaces.json,
// params/blocks.json and params/ccv_params.json. Edit a source and
// regenerate; tools/verify.sh fails if this file is stale.
"""

IDENT = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")


PKG = {}   # parameter -> the SV package its tier puts it in (load())


# The payload rules one ccv_common_chk_credit carries (its RULE_IF lanes), the most a
# channel may declare (tools/gen-interfaces.py MAX_PAYLOAD_RULES).
CHK_RULES = 4

def resolve(expr, pv):
    names = set(IDENT.findall(str(expr)))
    unknown = sorted(n for n in names if n not in pv)
    if unknown:
        raise SystemExit("width %r names unknown parameter(s): %s"
                         % (expr, ", ".join(unknown)))
    return int(eval(str(expr), {"__builtins__": {}}, dict(pv)))


def load():
    d = json.load(open(SCHEMA))
    pl = json.load(open(PARAMS))["params"]
    pv = {x["name"]: x["value"] for x in pl}
    # The package each parameter lands in, by its tier (tools/gen-params.py).
    gp = __import__("importlib.util").util
    spec = gp.spec_from_file_location("gen_params", os.path.join(os.path.dirname(__file__), "gen-params.py"))
    gpm = gp.module_from_spec(spec); spec.loader.exec_module(gpm)
    global PKG
    PKG = {x["name"]: {"settled": "ccv_params_pkg", "prov": "ccv_prov_pkg",
                       "prelim": "ccv_prelim_pkg"}[gpm.tier(x)] for x in pl}
    b = json.load(open(BLOCKS))
    blocks = [x for x in b["blocks"] if x.get("instances", 0) > 0]
    return d, pv, blocks


def build(d, pv, blocks):
    ninst = {x["name"]: x["instances"] for x in blocks}
    ninst["EXTERNAL"] = 1

    # Block instances, in partition order; a multi-instance block's copies
    # are contiguous so an instance index is (block, n).
    binst = []
    for x in blocks:
        for n in range(x["instances"]):
            binst.append((x["name"], n))
    bidx = {bi: k for k, bi in enumerate(binst)}

    chans = []
    for cid, c in enumerate(d["channels"]):
        fields = []
        widths = [resolve(field_width(d, c, f), pv) for f in c["payload_fields"]]
        total = sum(widths)
        lsb = total
        lead = set(c.get("lead_fields", []))
        lead_mask = 0
        for f, w in zip(c["payload_fields"], widths):
            lsb -= w                  # first field is the MSB end
            fields.append((f, lsb, w))
            if f in lead:
                lead_mask |= ((1 << w) - 1) << lsb
        ms, md = ninst[c["src"]] > 1, ninst[c["dst"]] > 1
        if ms and md:
            raise SystemExit("channel %s: both endpoints are multi-instance, "
                             "so its per-instance pairing is undefined"
                             % c["name"])
        n = max(ninst[c["src"]], ninst[c["dst"]])
        dflt = d["slot_attr_defaults"]
        attrs, decided = {}, {}
        for a in ("acceptance", "slot_binding", "binding_group", "ordering",
                  "lockstep", "fixed_latency"):
            v = c.get("slot_attrs", {}).get(a)
            attrs[a] = v if v is not None else dflt[a]["default"]
            decided[a] = v is not None
        chans.append(dict(id=cid, name=c["name"], src=c["src"], dst=c["dst"],
                          rate=c["rate"], bits=total, fields=fields, ninst=n,
                          src_multi=ms, dst_multi=md, attrs=attrs,
                          decided=decided, id_classes=c["id_classes"],
                          why=c.get("slot_attrs_why", {}),
                          binding_key=c.get("slot_attrs", {}).get("binding_key"),
                          outstanding=c.get("outstanding"),
                          notice_of=c.get("notice_of"),
                          # A backpressured channel (AR's response TI-22):
                          # its receiver's owner has stated the hold.
                          held=c.get("backpressure", "").startswith("held:"),
                          # The receiver never stalls (no_stall; WA-40).
                          # A level implies it (schema level; TI-962 (b)).
                          no_stall=bool(c.get("no_stall") or c.get("level")),
                          # A level channel (schema level; WI-128, TI-962
                          # (b)): no credit either way, newest value kept.
                          level=bool(c.get("level")),
                          credits_param=c.get("credits_param"),
                          credits=pv[c["credits_param"]] if c.get("credits_param") else pv["CCV_CREDIT_DEPTH"],
                          # Its response bound (AR rev 350): the schema's
                          # timeout_param, else CCV_P_TIMEOUT_BP for a held or
                          # credits_param channel, else CCV_P_TIMEOUT_N.
                          timeout_param=c.get("timeout_param"),
                          watchdog=pv[c["timeout_param"]] if c.get("timeout_param") else pv["CCV_P_TIMEOUT_BP"],
                          latency_match=c.get("latency_match"),
                          lead=lead, lead_mask=lead_mask,
                          # fanout copies (MA 659, AR-591, TI-948): per copy,
                          # its field's name, or 'valid'.
                          copy_of={f: copy_base(c, f) for f in c["payload_fields"]
                                   if copy_base(c, f) is not None},
                          # A declared credit exemption (credit_exempt; AR
                          # 436, TI-619): (lsb, width, value) of the field
                          # whose value sends a message credit-free, or None.
                          # tools/gen-interfaces.py has validated it.
                          exempt=next(((lsb, w, c["credit_exempt"]["equals"])
                                       for f, lsb, w in fields
                                       if f == c.get("credit_exempt", {}).get("field")),
                                      None),
                          # Declared payload rules (payload_rules; MA rev
                          # 268, TI-629): (if lsb, then lsb) per rule, each
                          # field 1 bit; tools/gen-interfaces.py has
                          # validated them.
                          rules=[(next(l for f, l, _ in fields if f == r["if"]),
                                  next(l for f, l, _ in fields if f == r["then"]))
                                 for r in c.get("payload_rules", [])],
                          # A declared level hold (level_hold; AR 497, MI-141,
                          # TI-718): the fabric and the offset at the source's
                          # ports; tools/gen-interfaces.py has validated it.
                          hold=c.get("level_hold"),
                          # slot_fields (OA's response OI-93): per field, a
                          # mask of the slots it is defined on; all others.
                          slot_masks={f: sum(1 << (pv[x] if isinstance(x, str) else x)
                                             for x in sl)
                                      for f, sl in c.get("slot_fields", {}).items()}))

    # Channel instances and the slot map. Slots are numbered channel instance
    # by channel instance, so a slot index is stable for a fixed schema and
    # a checker instance name maps back to exactly one slot.
    cinst = []
    slot = 0
    pbit = 0
    for c in chans:
        for i in range(c["ninst"]):
            s_inst = i if c["src_multi"] else 0
            d_inst = i if c["dst_multi"] else 0
            cinst.append(dict(chan=c, inst=i, slot_base=slot,
                              payload_base=pbit,
                              src=None if c["src"] == "EXTERNAL"
                              else bidx[(c["src"], s_inst)],
                              dst=None if c["dst"] == "EXTERNAL"
                              else bidx[(c["dst"], d_inst)]))
            slot += c["rate"]
            pbit += c["rate"] * c["bits"]
    # Repeater stages per channel instance, from params/links.json: the total
    # (the link's latency each way) and how many sit in the source's wrapper
    # (where the checker bank watches the link).
    hops = ccv_links.load(chans, cinst, binst, ninst)
    for i, ci in enumerate(cinst):
        ci["hops"] = hops[i]
        ci["stages"] = ccv_links.total(hops[i])
        ci["src_stages"] = hops[i][0][1]
    # Whether the source's end holds its interface flop, the boundary stage
    # (params/links.json no_flop; tools/gen-top.py builds it): a stall then
    # stops the sender a cycle later, which the checker's stall rule counts
    # (SRC_BOUNDARY; AR's rev 289).
    ends = {}
    for c in chans:
        for t in (c["src"], c["dst"]):
            if t != "EXTERNAL":
                ends.setdefault(t, set()).add(c["name"][4:])
    nf = ccv_links.no_flop(sorted(ends), ends)
    for ci in cinst:
        c = ci["chan"]
        ci["src_boundary"] = int(c["src"] != "EXTERNAL"
                                 and (c["src"], c["name"][4:]) not in nf)
        # A flopped receiving end: one stage more on the way in, the
        # crossing's bnd_rx (AR's revs 300 and 301), which params' derives
        # count as CCV_LAT_HOP + link_n + bnd_rx.
        ci["bnd_rx"] = int(c["dst"] != "EXTERNAL"
                           and (c["dst"], c["name"][4:]) not in nf)
    # A credit-on-receipt end (params/links.json; AR's rev 322, RA-41): the
    # receiving end's boundary stage takes its credit from its own valid flop,
    # and the block returns none.
    cor = ccv_links.credit_on_receipt(sorted(ends), ends)
    # A zero-cycle end of the second kind (params/links.json
    # no_flop_port_budget; AR's rev 326) builds as any no-flop end: validated
    # here, with the rest of the file, and held to its port budget by
    # tools/check-ngd.py.
    ccv_links.no_flop_port_budget(sorted(ends), ends)
    for ci in cinst:
        c = ci["chan"]
        ci["cor"] = int((c["dst"], c["name"][4:]) in cor)
    # Each credited channel's sending form (params/links.json credit_form;
    # AR 428): REG_LATE built at an RTL sender adds a credit, to the
    # skeleton's depth (credits) and the checkers' DEPTH alike.
    forms = ccv_links.credit_form(sorted(ends), ends)
    for c in chans:
        c["form"], c["late"] = forms[c["name"][4:]]
        c["credits"] += c["late"]
    return binst, chans, cinst, slot, pbit


def fabrics(d, pv):
    """The common ports that run between blocks as a fabric the skeleton
    carries (schema common_ports): a broadcast, one block driving the rest,
    and a gather, each listed block driving its own copy to one end. Each
    gets slots in the hosts' fabric state: one for a broadcast, one per
    source for a gather, in the schema's order."""
    F, base = [], 0
    for cp in d["common_ports"]:
        fab = cp.get("fabric", {})
        kind = fab.get("kind")
        if kind not in ("broadcast", "gather"):
            continue
        w = cp["width"]
        w = w if isinstance(w, int) else resolve(w, pv)
        if kind == "broadcast":
            end, blks, port = fab["from"], fab["to"], cp["name"]
        else:
            end, blks, port = fab["to"], fab.get("from"), fab["port"]
            if not blks:
                raise SystemExit("gen-skel: gather %s names no sources" % cp["name"])
        if w > 64:
            raise SystemExit("gen-skel: fabric %s is %d bits, over 64" % (cp["name"], w))
        n = 1 if kind == "broadcast" else len(blks)
        # A broadcast's dedicated destinations (WA-42): the source's own
        # port <name>_<dst> for each, the same slot (tools/gen-top.py).
        ded = ["%s_%s" % (cp["name"], t) for t in fab.get("dedicated", [])]
        F.append(dict(name=cp["name"], port=port, width=w, kind=kind, end=end,
                      blks=blks, base=base, ded=ded))
        base += n
    return F, base


def holds(cinst, fabs):
    """The level holds (level_hold; AR 497, MI-141, TI-718), one per channel
    instance that declares one: (channel instance, the fabric's slot, the
    offset where the checker bank watches). The bank sees the valid at the
    source's wrapper output, its boundary flop and own stages after the
    source's port, so those add to the schema's offset."""
    F, _ = fabs
    at = {f["name"]: f for f in F}
    H = []
    for ci in cinst:
        h = ci["chan"]["hold"]
        if not h:
            continue
        f = at.get(h["fabric"])
        if f is None or f["kind"] != "broadcast":
            raise SystemExit("gen-skel: level_hold on %s names %s, not a broadcast fabric"
                             % (ci["chan"]["name"], h["fabric"]))
        H.append((ci, f["base"], h["offset"] + ci["src_boundary"] + ci["src_stages"]))
    return H


def gen_h(binst, chans, cinst, nslots, pbits, blocks, fabs=([], 0), H=()):
    L = [BANNER_C, "#ifndef CCV_SKEL_WIRING_H", "#define CCV_SKEL_WIRING_H",
         "", "#include <cstdint>", "", "namespace ccv {", "namespace skel {",
         ""]
    L.append("/// Block TYPES, in partition order. EXTERNAL is the testbench "
             "end")
    L.append("/// of an outbound external channel, not a block.")
    L.append("enum class Blk : uint8_t {")
    for x in blocks:
        L.append("  %s," % x["name"].upper())
    L.append("  EXTERNAL,")
    L.append("};")
    L.append("constexpr unsigned kNumBlockTypes = %d;" % len(blocks))
    L.append("")
    L.append("inline const char *blkName(Blk b) {")
    L.append("  switch (b) {")
    for x in blocks:
        L.append('  case Blk::%s: return "%s";' % (x["name"].upper(), x["name"]))
    L.append('  case Blk::EXTERNAL: return "EXTERNAL";')
    L.append("  }")
    L.append('  return "?";')
    L.append("}")
    L.append("")
    L.append("/// One bit field of a payload. lsb/width are positions in the")
    L.append("/// SystemVerilog PACKED struct: the first declared field is the")
    L.append("/// most significant.")
    L.append("/// `lead`: driven with valid, one cycle ahead of the rest of the")
    L.append("/// payload, in the same register (schema lead_fields).")
    L.append("/// `slots`: bit s set when the field is defined on slot s (schema")
    L.append("/// slot_fields); on any other slot it is zero.")
    L.append("/// `copy_of`: a fanout copy (schema fanout_copies; MA 659, AR-591,")
    L.append("/// TI-948): the fields[] index of the field it repeats, kCopyOfValid")
    L.append("/// for a copy of the slot's valid (1 on every message), or -1.")
    L.append("enum : int16_t { kCopyNone = -1, kCopyOfValid = -2 };")
    L.append("struct FieldDesc { const char *name; uint32_t lsb; uint32_t width; bool lead;")
    L.append("                   uint32_t slots = ~0u; int16_t copy_of = kCopyNone; };")
    L.append("")
    L.append("/// Ordering is a KEY: none; one order per binding group; or one")
    L.append("/// order per value of a payload field (e.g. warp_id).")
    L.append("enum class Order : uint8_t { kNone, kSlotGroup, kField };")
    L.append("")
    L.append("struct ChanDesc {")
    L.append("  uint16_t id; const char *name; Blk src, dst;")
    L.append("  uint16_t rate;       ///< slots: independent credited channels")
    L.append("  uint32_t bits;       ///< payload width")
    L.append("  uint16_t nfields; const FieldDesc *fields;")
    L.append("  uint16_t ninst;      ///< copies, one per instance of a multi-instance end")
    L.append("  bool atomic;         ///< acceptance: a group moves together")
    L.append("  uint8_t bind_group;  ///< 0 = free; else slots per binding group")
    L.append("  Order order;         ///< ordering key kind")
    L.append("  int16_t order_field; ///< fields[] index when order == kField")
    L.append("  bool lockstep;       ///< all instances advance together")
    L.append("  uint8_t id_classes;  ///< bit (1 << IdClass) per class it may carry")
    L.append("  int16_t bind_key;    ///< fields[] index of the binding key, or -1:")
    L.append("                       ///< it must equal slot / bind_group")
    L.append("  bool fixed_lat;      ///< receiver never stalls, credits on landing (A-47)")
    L.append("  bool held;           ///< backpressured: its receiver may hold behind a stall (TI-22)")
    L.append("  uint16_t credits;    ///< a slot's credits abutted: CCV_CREDIT_DEPTH, or the")
    L.append("                       ///< schema's credits_param (MA-5, AR rev 345)")
    L.append("  uint32_t watchdog;   ///< a held or credits_param channel's response bound:")
    L.append("                       ///< the schema's timeout_param, else CCV_P_TIMEOUT_BP")
    L.append("  /// A declared credit exemption (schema credit_exempt; AR 436, TI-619): a")
    L.append("  /// message whose payload bits [exempt_lsb +: exempt_width] equal")
    L.append("  /// exempt_value may be sent without a credit and spends none.")
    L.append("  bool has_exempt = false;")
    L.append("  uint32_t exempt_lsb = 0, exempt_width = 0;")
    L.append("  uint64_t exempt_value = 0;")
    L.append("  /// Declared payload rules (schema payload_rules; MA rev 268, TI-629):")
    L.append("  /// on every message, bit rule_if[k] set requires bit rule_then[k] set.")
    L.append("  /// The checker bank's payload_rule holds them; the exerciser keeps them.")
    L.append("  uint8_t nrules = 0;")
    L.append("  uint32_t rule_if[%d] = {}, rule_then[%d] = {};" % (CHK_RULES, CHK_RULES))
    L.append("};")
    L.append("")
    for c in chans:
        L.append("inline constexpr FieldDesc kF_%s[] = {" % c["name"])
        for f, lsb, w in c["fields"]:
            sm = c["slot_masks"].get(f)
            cb = c["copy_of"].get(f)
            co = ("" if cb is None else ", kCopyOfValid" if cb == "valid"
                  else ", %d" % [x for x, _, _ in c["fields"]].index(cb))
            if co and sm is None:
                sm = 0xffffffff
            L.append('  {"%s", %d, %d, %s%s%s},' % (f, lsb, w,
                     "true" if f in c["lead"] else "false",
                     ", 0x%xu" % sm if sm is not None else "", co))
        L.append("};")
    L.append("")
    L.append("inline constexpr ChanDesc kChans[] = {")
    for c in chans:
        cls = sum(1 << {"none": 0, "instr": 1, "txn": 2, "wrong": 3}[k]
                  for k in c["id_classes"])
        o = c["attrs"]["ordering"]
        if c["rate"] == 1 or o == "none":
            ok, of = "Order::kNone", -1
        elif o == "slot_group":
            ok, of = "Order::kSlotGroup", -1
        else:
            ok = "Order::kField"
            of = [f for f, _, _ in c["fields"]].index(o)
        bg = (c["attrs"]["binding_group"]
              if c["attrs"]["slot_binding"] == "bound" else 0)
        bk = ([f for f, _, _ in c["fields"]].index(c["binding_key"])
              if c["binding_key"] else -1)
        ex = c["exempt"]
        exs = ", true, %d, %d, %du" % ex if ex else ""
        if c["rules"]:
            # Declared payload rules (payload_rules; TI-629): the exemption's
            # place held, then the count and each rule's two bit offsets.
            pad = lambda xs: ", ".join(str(x) for x in xs + [0] * (CHK_RULES - len(xs)))
            exs = (exs or ", false, 0, 0, 0u") + ", %d, {%s}, {%s}" % (
                len(c["rules"]), pad([i for i, _ in c["rules"]]),
                pad([t for _, t in c["rules"]]))
        L.append('  {%d, "%s", Blk::%s, Blk::%s, %d, %d, %d, kF_%s, %d, %s, %d, %s, %d, %s, %d, %d, %s, %s, %d, %d%s},'
                 % (c["id"], c["name"], c["src"].upper(), c["dst"].upper(),
                    c["rate"], c["bits"], len(c["fields"]), c["name"],
                    c["ninst"],
                    "true" if c["attrs"]["acceptance"] == "atomic" else "false",
                    bg, ok, of,
                    "true" if c["attrs"]["lockstep"] else "false", cls, bk,
                    "true" if c["attrs"]["fixed_latency"] else "false",
                    "true" if c["held"] else "false", c["credits"], c["watchdog"], exs))
    L.append("};")
    L.append("constexpr unsigned kNumChans = %d;" % len(chans))
    # The COMB sending form (params/links.json credit_form; RI-104): the
    # skeleton's Sender spends a credit the cycle it arrives, as the RTL's
    # ccv_common_cr_src does in that form. Every other end is REG there.
    L.append("/// Per channel: its sending end is the COMB form (params/links.json")
    L.append("/// credit_form; RI-104), a credit spendable the cycle it arrives.")
    L.append("inline constexpr bool kChanCombSend[] = {%s};"
             % ", ".join("true" if c["form"] == "COMB" else "false" for c in chans))
    L.append("/// Per channel: its receiver promises never to stall (schema no_stall;")
    L.append("/// WA-40). The kernel check fails a run on any stall it sees there.")
    L.append("inline constexpr bool kChanNoStall[] = {%s};"
             % ", ".join("true" if c["no_stall"] else "false" for c in chans))
    L.append("/// Per channel: a level (schema level; WI-128, TI-962 (b)). Its")
    L.append("/// Sender ignores credits and counts any it sees; its Receiver keeps")
    L.append("/// the newest value it has taken and returns no credit.")
    L.append("inline constexpr bool kChanLevel[] = {%s};"
             % ", ".join("true" if c["level"] else "false" for c in chans))
    L.append("")
    L.append("/// Block INSTANCES: 45 of them. A multi-instance type's copies")
    L.append("/// are contiguous.")
    L.append("struct BlkInst { Blk type; uint16_t index; };")
    L.append("inline constexpr BlkInst kBlkInsts[] = {")
    for name, n in binst:
        L.append("  {Blk::%s, %d}," % (name.upper(), n))
    L.append("};")
    L.append("constexpr unsigned kNumBlkInsts = %d;" % len(binst))
    L.append("")
    L.append("/// Channel INSTANCES. src/dst index kBlkInsts; -1 is EXTERNAL.")
    L.append("/// slot_base and payload_base locate this instance in the")
    L.append("/// checker bank's flat valid/credit/stall and payload vectors.")
    L.append("/// stages: sequential repeater stages each way (params/links.json);")
    L.append("/// src_stages: how many of them are in the source's wrapper, which is")
    L.append("/// where the checker bank watches the link.")
    L.append("/// bnd_src, bnd_rx: whether the source's and the receiver's end hold")
    L.append("/// the boundary flop (params/links.json no_flop), built as one stage")
    L.append("/// more at that end (rtl/phys/ccv_common_rpt.sv BOUNDARY). CCV_RT_ABUT")
    L.append("/// counts the sender's; a flopped receiving end in front of a block")
    L.append("/// that registers its own inputs and credit (every DPI host) is a stage")
    L.append("/// each way, so the round trip and credit depth grow by 2 x (stages +")
    L.append("/// bnd_rx), and a crossing is CCV_LAT_HOP + stages + bnd_rx (AR's revs")
    L.append("/// 300 and 301).")
    L.append("/// cor: credit on receipt (params/links.json; AR's rev 322, RA-41): the")
    L.append("/// receiving end's boundary stage loads its credit from its own valid")
    L.append("/// flop, and the receiving block, which takes every message the cycle it")
    L.append("/// is presented, returns none.")
    L.append("struct ChanInst {")
    L.append("  uint16_t chan; uint16_t inst; int16_t src; int16_t dst;")
    L.append("  uint32_t slot_base; uint64_t payload_base;")
    L.append("  uint16_t stages; uint16_t src_stages;")
    L.append("  uint8_t bnd_src; uint8_t bnd_rx; uint8_t cor;")
    L.append("  /// Flops each way between the sender and the receiver.")
    L.append("  constexpr unsigned pipe() const { return stages + bnd_src + bnd_rx; }")
    L.append("  /// Stages each way the round trip and credit depth count. A credit-on-")
    L.append("  /// receipt end's boundary flop returns the credit itself, flop to flop,")
    L.append("  /// with no block register behind it: its loop is CCV_CREDIT_DEPTH + 2N,")
    L.append("  /// as an RTL block's flopped end is (AR's rev 322).")
    L.append("  constexpr unsigned rtStages() const { return stages + (cor ? 0 : bnd_rx); }")
    L.append("};")
    L.append("inline constexpr ChanInst kChanInsts[] = {")
    for ci in cinst:
        L.append("  {%d, %d, %d, %d, %d, %d, %d, %d, %d, %d, %d},"
                 % (ci["chan"]["id"], ci["inst"],
                    -1 if ci["src"] is None else ci["src"],
                    -1 if ci["dst"] is None else ci["dst"],
                    ci["slot_base"], ci["payload_base"],
                    ci["stages"], ci["src_stages"],
                    ci["src_boundary"], ci["bnd_rx"], ci["cor"]))
    L.append("};")
    L.append("constexpr unsigned kNumChanInsts = %d;" % len(cinst))
    L.append("constexpr unsigned kNumSlots = %d;" % nslots)
    L.append("constexpr uint64_t kPayloadBits = %d;" % pbits)
    L.append("")
    F, nfslots = fabs
    L.append("/// Fabrics between blocks, outside the credit scheme (schema")
    L.append("/// common_ports): a broadcast is driven by `end` and read by every")
    L.append("/// block in `blks`; a gather is driven by each block in `blks`, its")
    L.append("/// own copy, and read whole by `end` (its port `port`). Registered:")
    L.append("/// a block reads the value as the cycle starts and drives the next.")
    L.append("/// slot_base locates it in the hosts' fabric state: one slot for a")
    L.append("/// broadcast, one per source for a gather, in `blks` order. `ded`")
    L.append("/// names a broadcast source's ports to its dedicated destinations")
    L.append("/// (schema fabric dedicated; WA-42), each the broadcast's own slot.")
    L.append("enum class FabKind : uint8_t { BROADCAST, GATHER };")
    L.append("struct FabDesc {")
    L.append("  const char *name, *port; uint32_t width; FabKind kind; Blk end;")
    L.append("  const Blk *blks; uint8_t nblks; uint16_t slot_base;")
    L.append("  const char *const *ded; uint8_t nded;")
    L.append("};")
    for f in F:
        if f["blks"]:   # a pin no block reads (PF-66) has none: nullptr
            L.append("inline constexpr Blk kFabBlks_%s[] = {%s};" % (
                f["name"], ", ".join("Blk::%s" % b.upper() for b in f["blks"])))
    for f in F:
        if f["ded"]:
            L.append("inline constexpr const char *kFabDed_%s[] = {%s};" % (
                f["name"], ", ".join('"%s"' % x for x in f["ded"])))
    L.append("inline constexpr FabDesc kFabs[] = {")
    for f in F:
        L.append('  {"%s", "%s", %d, FabKind::%s, Blk::%s, %s, %d, %d, %s, %d},' % (
            f["name"], f["port"], f["width"], f["kind"].upper(), f["end"].upper(),
            "kFabBlks_%s" % f["name"] if f["blks"] else "nullptr",
            len(f["blks"]), f["base"],
            "kFabDed_%s" % f["name"] if f["ded"] else "nullptr", len(f["ded"])))
    L.append("};")
    L.append("constexpr unsigned kNumFabs = %d;" % len(F))
    L.append("constexpr unsigned kNumFabSlots = %d;" % nfslots)
    L.append("")
    L.append("/// Level holds (schema level_hold; AR 497, MI-141, TI-718): per hold,")
    L.append("/// the fabric slot whose bit 0 drives the checker bank's hold_lvl[i].")
    L.append("inline constexpr uint16_t kHoldFab[] = {%s};"
             % ", ".join(str(b) for _, b, _ in H) if H else
             "inline constexpr uint16_t kHoldFab[] = {0};  // none: hold_lvl[0] tied low")
    L.append("constexpr unsigned kNumHolds = %d;" % len(H))
    L.append("")
    L.append("} // namespace skel")
    L.append("} // namespace ccv")
    L.append("#endif // CCV_SKEL_WIRING_H")
    return "\n".join(L) + "\n"


def gen_sv(chans, cinst, nslots, pbits, H=()):
    L = [BANNER_C.replace("C++", "SV"), ""]
    L.append("// One ccv_common_chk_credit per slot of every channel instance --")
    L.append("// %d in all. Verilated into the C++ skeleton, which drives these"
             % nslots)
    L.append("// ports from its channels every cycle, so the skeleton is judged")
    L.append("// by the same checker the RTL will be.")
    L.append("`include \"ccv_if.svh\"")
    L.append("`include \"ccv_params_pkg.sv\"")
    L.append("")
    L.append("module ccv_common_chk_bank (")
    L.append("  input logic                 clk,")
    L.append("  input logic                 rst_n,")
    L.append("  input logic [%d:0]          valid," % (nslots - 1))
    L.append("  input logic [%d:0]          credit," % (nslots - 1))
    L.append("  input logic [%d:0]          stall," % (nslots - 1))
    L.append("  input logic [%d:0]          payload," % (pbits - 1))
    L.append("  // Test override: switches EVERY multi-slot channel's atomic")
    L.append("  // check on. It can only add checks -- a channel the schema")
    L.append("  // marks atomic is checked whatever this says.")
    L.append("  input logic                 force_atomic,")
    L.append("  // Request/response pairs with an outstanding limit. Off only for")
    L.append("  // the S0 exerciser, whose synthetic traffic sends on each channel")
    L.append("  // independently; on for the functional stubs and in the SV top.")
    L.append("  input logic                 pair_enable,")
    L.append("  // The declared credit exemptions (schema credit_exempt; AR 436,")
    L.append("  // TI-619) in force: a message matching its channel's exemption")
    L.append("  // spends no credit and is owed none. Off, every message is counted,")
    L.append("  // as a sender that still spends one on it (OOE's a3_credit_free off).")
    L.append("  input logic                 exempt_en,")
    L.append("  // Per channel instance: its _wake, and whether its receiver's clock")
    L.append("  // gate is closed -- the receiver's clk_gated observation port (Q-33).")
    L.append("  // The C++ skeleton drives both low -- no stub sleeps yet -- and the")
    L.append("  // SV top drives the real nets, so the first block that gates its")
    L.append("  // clock is held to the wake contract from its first cycle.")
    L.append("  // Per level hold (schema level_hold; AR 497, MI-141, TI-718): the")
    L.append("  // fabric's level as the channel's source reads it this cycle (one")
    L.append("  // bit, unused, when none is declared).")
    L.append("  input logic [%d:0]          hold_lvl," % (max(len(H), 1) - 1))
    L.append("  input logic [%d:0]          wake," % (len(cinst) - 1))
    L.append("  input logic [%d:0]          rx_gated" % (len(cinst) - 1))
    L.append("`ifdef CCV_TRACE")
    L.append("  ,")
    L.append("  // Trace-only message identity, 64 bits per slot. Absent")
    L.append("  // without CCV_TRACE, so synthesis never sees it.")
    L.append("  input logic [%d:0]          tid" % (64 * nslots - 1))
    L.append("`endif")
    L.append(");")
    L.append("")
    for ci in cinst:
        c = ci["chan"]
        base = c["name"][4:]
        tag = "%s_i%d" % (base, ci["inst"]) if c["ninst"] > 1 else base
        for s in range(c["rate"]):
            k = ci["slot_base"] + s
            off = ci["payload_base"] + s * c["bits"]
            lm = (", .LEAD_MASK(%d'h%x)" % (c["bits"], c["lead_mask"])
                  if c["lead_mask"] else "")
            # The fields this slot does not carry (slot_fields) are zero.
            zm = sum(((1 << w) - 1) << lsb for f, lsb, w in c["fields"]
                     if not (c["slot_masks"].get(f, ~0) >> s) & 1)
            if zm:
                lm += ", .ZERO_MASK(%d'h%x)" % (c["bits"], zm)
            if c["attrs"]["fixed_latency"]:
                lm += ", .FIXED_LAT(1)"   # no stall, credit on landing (A-47)
            if c["level"]:
                lm += ", .LEVEL(1)"       # no credit, no stall (TI-962 (b))
            elif c["no_stall"]:
                lm += ", .NO_STALL(1)"    # the receiver never stalls (WA-40)
            # A backpressured channel's response bound is the watchdog
            # CCV_P_TIMEOUT_BP, not CCV_P_TIMEOUT_N (AR's response TI-22).
            # A channel whose credits stand for a resource the receiver holds
            # through a memory access (credits_param; MA-5, AR rev 345) is
            # answered within the same watchdog.
            # Its own watchdog where the schema names one (timeout_param;
            # AR rev 350: ccv_ooe_miu_memop's credit outlives the BP rule).
            tmo = (c["timeout_param"] or "CCV_P_TIMEOUT_BP") if c["held"] or c["credits_param"] else "CCV_P_TIMEOUT_N"
            # A credit-on-receipt end's boundary flop returns the credit
            # itself, flop to flop (AR's rev 322): no stage more each way, so
            # its loop, round trip and fixed-latency prompt are exact, and a
            # register in series on that credit fails fixed_latency_prompt.
            rx = 0 if ci["cor"] else ci["bnd_rx"]
            if ci["stages"] + rx:
                # A repeated link (params/links.json): the round trip and the
                # response bound grow by 2N, and the stall rule counts the
                # stages between this point and the sender. A flopped
                # receiving end in front of a block that registers its own
                # inputs and credit, as every DPI host does, is one stage
                # more each way (bnd_rx): the crossing's cycle forward, and
                # the credit's back through the same flop.
                n = ci["stages"] + rx
                lm += (", .ROUND_TRIP(ccv_params_pkg::CCV_RT_ABUT + %d), "
                       ".TIMEOUT_N(ccv_prov_pkg::%s + %d), "
                       ".SRC_STAGES(%d)" % (2 * n, tmo, 2 * n, ci["src_stages"]))
            elif c["held"] or c["credits_param"]:
                lm += ", .TIMEOUT_N(%s::%s)" % (PKG[tmo], tmo)
            if c["credits_param"]:
                # More credits than the loop (MA-5): the depth is the
                # parameter's, plus the repeated link's 2N as the loop's.
                n = ci["stages"] + rx
                lm += ", .DEPTH(%s::%s + %d)" % (PKG[c["credits_param"]], c["credits_param"],
                                                 2 * n + c["late"])
            elif c["late"]:
                # A REG_LATE sender's one credit more (params/links.json
                # credit_form; AR 428).
                n = ci["stages"] + rx
                lm += ", .DEPTH(ccv_params_pkg::CCV_CREDIT_DEPTH + %d)" % (2 * n + 1)
            if ci["src_boundary"]:
                lm += ", .SRC_BOUNDARY(1)"   # the sender's interface flop
            if c["exempt"]:
                # A declared credit exemption (credit_exempt; AR 436, TI-619):
                # the field's bits and the value that sends credit-free.
                elsb, ew, ev = c["exempt"]
                emask = ((1 << ew) - 1) << elsb
                lm += ", .EXEMPT_MASK(%d'h%x), .EXEMPT_VALUE(%d'h%x)" % (
                    c["bits"], emask, c["bits"], ev << elsb)
            if c["rules"]:
                # Declared payload rules (payload_rules; MA rev 268, TI-629):
                # rule k's `if` bit index in lane k of RULE_IF, its `then`
                # bit's in lane k of RULE_THEN; the checker's payload_rule holds them.
                # Bit indices, 16 bits each, 16'hffff where no rule.
                idx = lambda xs: "".join("%04x" % x for x in
                                         reversed(xs + [0xffff] * (CHK_RULES - len(xs))))
                ri = idx([i for i, _ in c["rules"]])
                rt = idx([t for _, t in c["rules"]])
                rw = CHK_RULES * 16
                lm += ", .RULE_IF(%d'h%s), .RULE_THEN(%d'h%s)" % (rw, ri, rw, rt)
            L.append("  ccv_common_chk_credit #(.PAYLOAD_W(%d), .CHANNEL(%d)%s) "
                     "u_%s_s%d (" % (c["bits"], c["id"], lm, tag, s))
            L.append("    .clk(clk), .rst_n(rst_n), .ch_valid(valid[%d]), "
                     ".ch_credit(credit[%d]), .ch_stall(stall[%d]), .ch_exempt_en(exempt_en),"
                     % (k, k, k))
            L.append("    .ch_payload(payload[%d:%d])" % (off + c["bits"] - 1, off))
            L.append("`ifdef CCV_TRACE")
            L.append("    , .ch_tid(tid[%d:%d])" % (64 * k + 63, 64 * k))
            L.append("`endif")
            L.append("  );")
        if c["rate"] > 1:
            lo, hi = ci["slot_base"], ci["slot_base"] + c["rate"] - 1
            L.append("  ccv_common_chk_atomic #(.N(%d)) u_%s_atomic ("
                     % (c["rate"], tag))
            L.append("    .clk(clk), .rst_n(rst_n), .enable(1'b%d | force_atomic),"
                     % (1 if c["attrs"]["acceptance"] == "atomic" else 0))
            L.append("    .valid(valid[%d:%d]), .credit(credit[%d:%d]));"
                     % (hi, lo, hi, lo))
    for ci in cinst:
        c = ci["chan"]
        if not c["binding_key"]:
            continue
        f, klsb, kw = next(x for x in c["fields"] if x[0] == c["binding_key"])
        tag = "%s_i%d" % (c["name"][4:], ci["inst"]) if c["ninst"] > 1 else c["name"][4:]
        lo, hi = ci["slot_base"], ci["slot_base"] + c["rate"] - 1
        keys = ", ".join(
            "payload[%d:%d]" % (ci["payload_base"] + s * c["bits"] + klsb + kw - 1,
                                ci["payload_base"] + s * c["bits"] + klsb)
            for s in reversed(range(c["rate"])))
        L.append("  ccv_common_chk_binding #(.N(%d), .GROUP(%d), .W(%d)) u_%s_binding ("
                 % (c["rate"], c["attrs"]["binding_group"], kw, tag))
        L.append("    .clk(clk), .rst_n(rst_n), .valid(valid[%d:%d]),"
                 % (hi, lo))
        L.append("    .key({%s}));" % keys)
    for i, (ci, _, off) in enumerate(H):
        c = ci["chan"]
        tag = "%s_i%d" % (c["name"][4:], ci["inst"]) if c["ninst"] > 1 else c["name"][4:]
        lo, hi = ci["slot_base"], ci["slot_base"] + c["rate"] - 1
        L.append("  // level_hold: %s at %s's input in t - %d holds every slot in t;"
                 % (c["hold"]["fabric"], c["src"], c["hold"]["offset"]))
        L.append("  // + %d boundary + %d stages to the bank's watch point."
                 % (ci["src_boundary"], ci["src_stages"]))
        L.append("  ccv_common_chk_hold #(.N(%d), .OFFSET(%d)) u_%s_hold ("
                 % (c["rate"], off, tag))
        L.append("    .clk(clk), .rst_n(rst_n), .level(hold_lvl[%d]), .valid(valid[%d:%d]));"
                 % (i, hi, lo))
    L.append("  // The wake contract (Q-33): valid toward a gated receiver needs this")
    L.append("  // channel instance's wake at least CCV_WAKE_LAT cycles earlier.")
    for k, ci in enumerate(cinst):
        c = ci["chan"]
        base = c["name"][4:]
        tag = "%s_i%d" % (base, ci["inst"]) if c["ninst"] > 1 else base
        lo, hi = ci["slot_base"], ci["slot_base"] + c["rate"] - 1
        # Watched where the link leaves the source's wrapper, the valid and
        # wake reach the receiver the rest of the stages later, plus the
        # receiving end's boundary flop.
        arrive = ci["stages"] - ci["src_stages"] + ci["bnd_rx"]
        L.append("  ccv_common_chk_wake %su_%s_wake (.clk(clk), .rst_n(rst_n), "
                 ".rx_gated(rx_gated[%d]), .wake_seen(wake[%d]), .valid_seen(|valid[%d:%d]));"
                 % ("#(.ARRIVE(%d)) " % arrive if arrive else "", tag, k, k, hi, lo))
    byname = {c["name"]: c for c in chans}
    for c in chans:
        if not c["outstanding"]:
            continue
        rsp = byname[c["outstanding"]["answered_by"]]
        rq = next(ci for ci in cinst if ci["chan"] is c)["slot_base"]
        rs = next(ci for ci in cinst if ci["chan"] is rsp)["slot_base"]
        L.append("  ccv_common_chk_outstanding #(.MAX(%d)) u_%s_outstanding ("
                 % (c["outstanding"]["max"], c["name"][4:]))
        L.append("    .clk(clk), .rst_n(rst_n), .enable(pair_enable),")
        L.append("    .req_valid(valid[%d]), .rsp_valid(valid[%d]));  // %s"
                 % (rq, rs, rsp["name"]))
    # A notice and its partner, slot by slot (OA-23, AR's response TI-23):
    # the partner's valid exactly `ahead` cycles after the notice's payload,
    # its key fields equal. Instance by instance, the two run between the
    # same blocks.
    def keys(c, ci, s, names):
        at = {f: (lsb, w) for f, lsb, w in c["fields"]}
        off = ci["payload_base"] + s * c["bits"]
        return "{%s}" % ", ".join("payload[%d:%d]" % (off + at[f][0] + at[f][1] - 1,
                                                       off + at[f][0]) for f in names)
    for c in chans:
        no = c["notice_of"]
        if not no:
            continue
        m = byname[no["channel"]]
        kw = sum(w for f, _, w in c["fields"] if f in no["keys"])
        for ci in (x for x in cinst if x["chan"] is c):
            mi = next(x for x in cinst if x["chan"] is m and x["inst"] == ci["inst"])
            for s in range(c["rate"]):
                L.append("  ccv_common_chk_notice #(.AHEAD(%s::%s), .KW(%d)) "
                         "u_%s_notice_s%d (" % (PKG[no["ahead"]], no["ahead"], kw,
                                                c["name"][4:], s))
                L.append("    .clk(clk), .rst_n(rst_n), .enable(pair_enable),")
                # notice_of.unless (OA rev 413): a set bit of the notice's
                # own payload makes that message no promise.
                skip = (keys(c, ci, s, [no["unless"]]) if no.get("unless") else "1'b0")
                L.append("    .ntc_valid(valid[%d]), .ntc_keys(%s), .ntc_skip(%s),"
                         % (ci["slot_base"] + s, keys(c, ci, s, no["keys"]), skip))
                L.append("    .msg_valid(valid[%d]), .msg_keys(%s));  // %s"
                         % (mi["slot_base"] + s, keys(m, mi, s, no["keys"]), m["name"]))
    for c in chans:
        if not c["attrs"]["lockstep"]:
            continue
        first = [ci for ci in cinst if ci["chan"] is c]
        lo = first[0]["slot_base"]
        hi = lo + c["ninst"] * c["rate"] - 1
        # The instances' slots are contiguous and instance-major, because the
        # slot map is built channel instance by channel instance.
        assert all(ci["slot_base"] == lo + ci["inst"] * c["rate"] for ci in first)
        L.append("  ccv_common_chk_lockstep #(.INSTS(%d), .N(%d)) u_%s_lockstep ("
                 % (c["ninst"], c["rate"], c["name"][4:]))
        L.append("    .clk(clk), .rst_n(rst_n),")
        L.append("    .valid(valid[%d:%d]), .credit(credit[%d:%d])" % (hi, lo, hi, lo))
        L.append("`ifdef CCV_TRACE")
        L.append("    , .tid(tid[%d:%d])" % (64 * hi + 63, 64 * lo))
        L.append("`endif")
        L.append("  );")
    L.append("")
    L.append("endmodule")
    return "\n".join(L) + "\n"


def gen_probe_sv(chans):
    """Every field read back THROUGH the generated SV typedef.

    The C++ offsets above and the SV structs in ccv_interfaces.svh come from
    two generators that agree by construction -- both walk payload_fields in
    order. That is exactly the kind of agreement F-12 says not to trust at a
    swap boundary: if they ever disagree, a swapped-in RTL block reads every
    field wrong while the skeleton looks fine. So the SV side is asked
    directly, through the real struct, rather than recomputed.
    """
    L = [BANNER_C.replace("C++", "SV"), ""]
    L.append("`include \"ccv_interfaces.svh\"")
    L.append("")
    L.append("module tb_layout_probe (")
    ports = []
    for c in chans:
        ports.append("  input  logic [%d:0] c%d" % (c["bits"] - 1, c["id"]))
        for j, (f, lsb, w) in enumerate(c["fields"]):
            rng = "" if w == 1 else "[%d:0] " % (w - 1)
            ports.append("  output logic %sc%d_f%d" % (rng, c["id"], j))
    L.append(",\n".join(ports))
    L.append(");")
    for c in chans:
        L.append("  ccv_%s_t s%d;" % (c["name"][4:], c["id"]))
        L.append("  assign s%d = c%d;" % (c["id"], c["id"]))
        for j, (f, lsb, w) in enumerate(c["fields"]):
            L.append("  assign c%d_f%d = s%d.%s;" % (c["id"], j, c["id"], f))
    L.append("endmodule")
    return "\n".join(L) + "\n"


def gen_probe_inc(chans):
    L = [BANNER_C, "// Included by sim/skel/layout_probe.cpp, which supplies put/eq.", ""]
    L.append("static unsigned probeOnce(Vtb_layout_probe &p, uint64_t seed) {")
    L.append("  unsigned bad = 0;")
    for c in chans:
        L.append("  {")
        L.append("    const Bits b = randomBits(%d, seed ^ %du);" % (c["bits"], c["id"] * 7919))
        L.append("    put(p.c%d, b);" % c["id"])
        L.append("    p.eval();")
        for j, (f, lsb, w) in enumerate(c["fields"]):
            L.append('    bad += check("%s", "%s", p.c%d_f%d, b, %d, %d);'
                     % (c["name"], f, c["id"], j, lsb, w))
        L.append("  }")
    L.append("  return bad;")
    L.append("}")
    return "\n".join(L) + "\n"


def gen_slots_md(chans, cinst, nslots):
    """The slot count, derived where it can be re-derived by hand.

    A wrong rate on a times-32 channel inflates the count and STILL produces a
    clean run: every slot that exists is checked, and no checker exists for a
    slot that should have been there. So the count is the one number a clean
    run does not validate, and it is written out term by term instead of
    being inferred from a passing run. tools/check-skel.sh re-derives it
    independently of this generator every time the gate runs.
    """
    L = ["<!-- GENERATED FILE -- DO NOT EDIT. Produced by tools/gen-skel.py;",
         "     tools/verify.sh fails if it is stale. -->", "",
         "# Skeleton slot derivation", "",
         "Every credited slot the skeleton builds, derived from",
         "`schema/interfaces.json` and `params/blocks.json`: a channel type has",
         "`rate` slots per instance, and one instance per instance of a",
         "multi-instance endpoint (LANE has 32).", "",
         "## The count", "",
         "| Channel types | Rate | Instances each | Slots |", "|---|---|---|---|"]
    groups = {}
    for c in chans:
        groups.setdefault((c["rate"], c["ninst"]), []).append(c)
    total = 0
    for (r, n) in sorted(groups):
        k = len(groups[(r, n)])
        L.append("| %d | %d | %d | %d |" % (k, r, n, k * r * n))
        total += k * r * n
    L.append("| **%d** | | | **%d** |" % (len(chans), total))
    assert total == nslots
    L.append("")
    L.append("%d channel types; **%d channel instances** (%d types at one "
             "instance, plus %d at 32 each); **%d slots**, one "
             "`ccv_common_chk_credit` each."
             % (len(chans), len(cinst),
                sum(1 for c in chans if c["ninst"] == 1),
                sum(1 for c in chans if c["ninst"] > 1), nslots))
    L.append("")
    L.append("The terms that matter most are the ones multiplied by 32: a rate "
             "wrong by one on either lane channel moves the total by 32 and "
             "every run stays clean.")
    L.append("")
    L.append("## Every channel, with its slot attributes")
    L.append("")
    L.append("Slot attributes apply to rate > 1 only; lockstep to channels "
             "replicated across a multi-instance endpoint; fixed latency to any "
             "channel. *Italic* is the permissive default; **bold** is decided, "
             "with the reason.")
    L.append("")
    L.append("| # | Channel | Rate × inst | Slots | Acceptance | Binding | "
             "Ordering key | Lockstep | Fixed latency | Id classes |")
    L.append("|---|---|---|---|---|---|---|---|---|---|")
    def fmt(c, a, show=None):
        if a not in ("lockstep", "fixed_latency") and c["rate"] == 1:
            return "—"
        if a == "lockstep" and c["ninst"] == 1:
            return "—"
        v = show if show is not None else c["attrs"][a]
        return ("**%s** — %s" % (v, c["why"][a]) if c["decided"][a]
                else "*%s*" % v)
    for c in chans:
        b = c["attrs"]["slot_binding"]
        if b == "bound":
            b = "bound, groups of %d" % c["attrs"]["binding_group"]
        L.append("| %d | `%s` | %d × %d | %d | %s | %s | %s | %s | %s | %s |"
                 % (c["id"], c["name"], c["rate"], c["ninst"],
                    c["rate"] * c["ninst"], fmt(c, "acceptance"),
                    fmt(c, "slot_binding", b), fmt(c, "ordering"),
                    fmt(c, "lockstep", "true" if c["attrs"]["lockstep"] else "false"),
                    fmt(c, "fixed_latency", "true" if c["attrs"]["fixed_latency"] else "false"),
                    ", ".join(c["id_classes"])))
    return "\n".join(L) + "\n"


def main():
    check = "--check" in sys.argv
    d, pv, blocks = load()
    binst, chans, cinst, nslots, pbits = build(d, pv, blocks)
    fabs = fabrics(d, pv)
    H = holds(cinst, fabs)
    targets = [(OUT_H, gen_h(binst, chans, cinst, nslots, pbits, blocks, fabs, H)),
               (OUT_SV, gen_sv(chans, cinst, nslots, pbits, H)),
               (OUT_PROBE_SV, gen_probe_sv(chans)),
               (OUT_PROBE_INC, gen_probe_inc(chans)),
               (OUT_SLOTS_MD, gen_slots_md(chans, cinst, nslots))]
    stale = []
    for path, text in targets:
        os.makedirs(os.path.dirname(path), exist_ok=True)
        cur = open(path).read() if os.path.exists(path) else None
        if cur != text:
            stale.append(os.path.relpath(path, ROOT))
            if not check:
                open(path, "w").write(text)
    msg = ("%d block instances, %d channel instances, %d slots, %d payload bits"
           % (len(binst), len(cinst), nslots, pbits))
    # A file this generator wrote last run and no longer does (OI-40).
    stale += genout.sync("gen-skel", [p for p, _ in targets], check)
    if check:
        if stale:
            sys.stderr.write("stale: %s\n  run tools/gen-skel.py\n"
                             % ", ".join(stale))
            return 1
        print("  skeleton wiring up to date (%s)" % msg)
        return 0
    print("  generated skeleton wiring (%s)" % msg)
    return 0


if __name__ == "__main__":
    sys.exit(main())
