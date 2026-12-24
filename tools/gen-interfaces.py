#!/usr/bin/env python3
"""Generate the channel topology into SystemVerilog and C++ from
schema/interfaces.json.

Every channel is one port on each of two blocks, so the channel list IS the
design's connectivity. The per-block port lists below are DERIVED from it
rather than maintained separately -- the source spec kept both and they
disagreed on 7 of 14 blocks, which is the failure this removes.

What is generated: the channel enum, the per-block port index, and the
common-port list. What is NOT: payload structs, because field widths mostly
firm up in the per-block session that owns the interface. Inventing them here
would put a number in a generated typedef that nobody decided, and generated
numbers are believed.
"""
import json
import os
import re
import sys
from ccv_schema import field_width, copy_base
import genout

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "schema", "interfaces.json")
BLOCKS = os.path.join(ROOT, "params", "blocks.json")
PARAMS = os.path.join(ROOT, "params", "ccv_params.json")

BANNER = """// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-interfaces.py from schema/interfaces.json.
// Edit the source and regenerate; tools/verify.sh fails if this file is stale.
"""


def block_names():
    with open(BLOCKS) as f:
        d = json.load(f)
    return {b["name"]: b for b in d["blocks"] if b.get("instances", 0) > 0}


def ports_per_block(d, blocks):
    """Derived, never stated. src and dst each gain one port per channel."""
    out = {b: {"in": [], "out": []} for b in blocks}
    for c in d["channels"]:
        if c["src"] in out:
            out[c["src"]]["out"].append(c["name"])
        if c["dst"] in out:
            out[c["dst"]]["in"].append(c["name"])
        elif c["dst"] == "EXTERNAL" and c["src"] in out:
            pass          # already counted as an out on the bridge
    return out


def sized(d, c):
    """Fields with a decided width, or None if any is missing."""
    ws = [(f, field_width(d, c, f)) for f in c["payload_fields"]]
    return None if any(w is None for _, w in ws) else ws


def unresolved(d):
    """Every field still without a width, and which channels want it. This is
    the ask to the per-block sessions, kept as a list rather than guessed."""
    out = {}
    for c in d["channels"]:
        for f in c["payload_fields"]:
            if field_width(d, c, f) is None:
                out.setdefault(f, []).append(c["name"])
    return out


# SystemVerilog reserved words that are plausible as a payload field name. A
# struct member called `class` or `type` elaborates nowhere, and the error
# points at the generated file rather than at the schema that caused it --
# which is a bad half hour for whoever hits it. Checked at generation instead.
SV_RESERVED = {
    "class", "type", "input", "output", "inout", "ref", "const", "static",
    "automatic", "signed", "unsigned", "byte", "shortint", "int", "longint",
    "integer", "time", "real", "logic", "bit", "reg", "wire", "wor", "wand",
    "event", "string", "chandle", "void", "null", "this", "super", "extends",
    "virtual", "pure", "local", "protected", "package", "import", "export",
    "interface", "modport", "program", "property", "sequence", "assert",
    "assume", "cover", "expect", "bind", "alias", "before", "randomize",
    "rand", "randc", "constraint", "solve", "dist", "inside", "with", "new",
    "extern", "context", "forkjoin", "priority", "unique", "unique0", "tagged",
    "union", "struct", "enum", "typedef", "parameter", "localparam", "genvar",
    "generate", "endgenerate", "begin", "end", "if", "else", "case", "casex",
    "casez", "default", "for", "while", "do", "repeat", "forever", "break",
    "continue", "return", "function", "task", "always", "initial", "final",
    "assign", "force", "release", "disable", "wait", "fork", "join", "posedge",
    "negedge", "edge", "or", "and", "not", "nand", "nor", "xor", "xnor", "buf",
    "cell", "config", "design", "instance", "liblist", "library", "use",
    "specify", "specparam", "table", "primitive", "defparam", "macromodule",
    "module", "endmodule", "cross", "coverpoint", "bins", "ignore_bins",
    "illegal_bins", "matches", "throughout", "intersect", "within", "first_match",
    "triggered", "let", "checker", "clocking", "global", "implements",
    "interconnect", "nettype", "soft", "untyped", "restrict",
}

# Identifier-aware, so every name in a width expression is resolved against
# the real parameter list. The previous version string-replaced on the
# CCV_W_ / CCV_P_ prefixes, which silently left anything else -- CCV_SPM_BANKS,
# every preliminary CCV_L_* -- unqualified. That fails at elaboration with a
# "size must be constant" error naming the struct member, not the parameter,
# so the cause is several steps from the symptom.
_IDENT = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")
_PKG_OF = {}


def load_param_packages():
    """name -> the package that declares it. Mirrors tools/gen-params.py."""
    with open(PARAMS) as f:
        pd = json.load(f)
    out = {}
    for x in pd["params"]:
        st = x["status"]
        if st == "preliminary":
            out[x["name"]] = "ccv_prelim_pkg"
        elif st in ("provisional", "tunable"):
            out[x["name"]] = "ccv_prov_pkg"
        else:
            out[x["name"]] = "ccv_params_pkg"
    return out


def qualify(expr):
    def sub(m):
        n = m.group(0)
        pkg = _PKG_OF.get(n)
        return "%s::%s" % (pkg, n) if pkg else n
    return _IDENT.sub(sub, str(expr))


def unknown_names(expr):
    return [n for n in _IDENT.findall(str(expr)) if n not in _PKG_OF]


def gen_sv(d, blocks, pp):
    L = [BANNER, "`ifndef CCV_INTERFACES_SVH", "`define CCV_INTERFACES_SVH", "",
         "// The payload structs below are sized from both parameter",
         "// packages, so this header pulls them in rather than relying on a",
         "// consumer having included them first.",
         '`include "ccv_params_pkg.sv"', "",
         "/* verilator lint_off UNUSEDPARAM */", ""]
    L.append("// Every channel carries the same signals:")
    for s in d["channel_signals"]:
        L.append("//   <name>%-9s %s" % (s["suffix"], s["doc"].split(".")[0] + "."))
    L.append("//")
    L.append("// Common ports, on every block (fabric: how the top connects them):")
    for p in d["common_ports"]:
        f = p.get("fabric", {}).get("kind", "fan-in")
        L.append("//   %-16s %-4s %-9s %s" % (p["name"], p["dir"], f,
                                           p["doc"].split(".")[0] + "."))
    L.append("")
    L.append("localparam int CCV_NUM_CHANNELS = %d;" % len(d["channels"]))
    L.append("")
    for i, c in enumerate(d["channels"]):
        L.append("// %s -> %s, %s/cycle" % (c["src"], c["dst"], c["rate"]))
        L.append("localparam int CCV_CH_%s = %d;" % (c["name"][4:].upper(), i))
    L.append("")
    L.append("// Payload structs, for channels whose every field has a")
    L.append("// decided width. A channel missing one generates no struct --")
    L.append("// see the list at the end of this file.")
    L.append("")
    for c in d["channels"]:
        f = sized(d, c)
        if not f:
            continue
        nm = c["name"][4:]
        lead = set(c.get("lead_fields", []))
        if lead:
            L.append("// LEAD fields are driven with valid, one cycle ahead of the")
            L.append("// rest of the payload (schema lead_fields).")
        L.append("typedef struct packed {")
        for fld, w in f:
            ww = "logic" if w == "1" else "logic [%s-1:0]" % qualify(w)
            L.append(("  %-46s %s;%s" % (ww, fld, "  // LEAD" if fld in lead
                                         else "")).rstrip())
        L.append("} ccv_%s_t;" % nm)
        for ov in c.get("overlays", []):
            # An overlay is a named slice of one field, valid only under its
            # selector: declared beside the struct, never a struct member,
            # since the bits belong to the field.
            L.append("// OVERLAY %s: %s[%d +: %s], valid only when %s."
                     % (ov["name"], ov["field"], ov["lsb"], ov["width"], ov["when"]))
            L.append("localparam int CCV_%s_%s_LSB = %d;"
                     % (nm.upper(), ov["name"].upper(), ov["lsb"]))
            L.append("localparam int CCV_%s_%s_W = %s;"
                     % (nm.upper(), ov["name"].upper(), qualify(ov["width"])))
        L.append("")
    L.append("// Ports per block, derived from the channel list.")
    for b in sorted(pp):
        n = len(pp[b]["in"]) + len(pp[b]["out"])
        L.append("localparam int CCV_PORTS_%s = %d;  // %d in, %d out"
                 % (b.upper(), n, len(pp[b]["in"]), len(pp[b]["out"])))
    L.append("")
    ur = unresolved(d)
    if ur:
        L.append("// ---------------------------------------------------------")
        L.append("// %d payload field(s) still have no decided width, across"
                 % len(ur))
        L.append("// %d channel(s). Those channels generate no struct. Each is"
                 % sum(1 for c in d["channels"] if not sized(d, c)))
        L.append("// a per-block-session decision; guessing here would put a")
        L.append("// number nobody chose into a generated typedef.")
        for f, chs in sorted(ur.items()):
            L.append("//   %-24s wanted by %s" % (f, ", ".join(c[4:] for c in chs)))
        L.append("// ---------------------------------------------------------")
        L.append("")
    L.append("/* verilator lint_on UNUSEDPARAM */")
    L.append("")
    L.append("`endif // CCV_INTERFACES_SVH")
    return "\n".join(L) + "\n"


def gen_cpp(d, blocks, pp):
    L = [BANNER, "#ifndef CCV_INTERFACES_H", "#define CCV_INTERFACES_H", "",
         "#include <cstdint>", "", "namespace ccv {", ""]
    L.append("/// Channel topology. The skeleton wires blocks from this, so a")
    L.append("/// connection that exists in the model and not in the RTL is a")
    L.append("/// generation error rather than a wiring mistake.")
    L.append("enum Channel : uint16_t {")
    for i, c in enumerate(d["channels"]):
        L.append("  /// %s -> %s, %s/cycle" % (c["src"], c["dst"], c["rate"]))
        L.append("  CH_%s = %d," % (c["name"][4:].upper(), i))
    L.append("  kChannelCount = %d," % len(d["channels"]))
    L.append("};")
    L.append("")
    L.append("struct ChannelInfo {")
    L.append("  const char *name;")
    L.append("  const char *src;")
    L.append("  const char *dst;")
    L.append("  unsigned    rate;")
    L.append("};")
    L.append("")
    L.append("inline const ChannelInfo &channelInfo(Channel c) {")
    L.append("  static const ChannelInfo kInfo[] = {")
    for c in d["channels"]:
        L.append('      {"%s", "%s", "%s", %s},'
                 % (c["name"], c["src"], c["dst"], c["rate"]))
    L.append("  };")
    L.append("  return kInfo[static_cast<unsigned>(c)];")
    L.append("}")
    L.append("")
    for b in sorted(pp):
        n = len(pp[b]["in"]) + len(pp[b]["out"])
        L.append("static constexpr unsigned kPorts%s = %d;  // %d in, %d out"
                 % (b.capitalize(), n, len(pp[b]["in"]), len(pp[b]["out"])))
    L.append("")
    L.append("} // namespace ccv")
    L.append("#endif // CCV_INTERFACES_H")
    return "\n".join(L) + "\n"


def rate_drift(d, pv):
    """Every channel whose rate a parameter derives (rate_param): the literal
    is what every tool reads, so it must equal the parameter, or a new pipe or
    resource grows the parameter while the channel keeps its old width."""
    errs = []
    for c in d["channels"]:
        rp = c.get("rate_param")
        if rp is None:
            continue
        if rp not in pv:
            errs.append("channel %s: rate_param %s is not in params/ccv_params.json"
                        % (c["name"], rp))
        elif pv[rp] != c["rate"]:
            errs.append("channel %s: rate %d, but %s is %d -- update the rate"
                        % (c["name"], c["rate"], rp, pv[rp]))
    return errs


def exempt_errors(d, pv):
    """Every declared credit exemption (credit_exempt; AR 436, TI-619): a
    message whose payload field `field` equals `equals` is sent without
    spending a credit, and its receiver returns none for it. Machine-read by
    tools/gen-skel.py into the skeleton's Sender and the checker bank, so a
    malformed one is refused here: exactly the keys field, equals and why; a
    payload field that is not a lead field (the checker reads it a cycle
    after valid, with the rest of the payload); a value that fits it; a
    reason in words; and a receiver that returns credits itself, not at
    landing (fixed_latency) or from its boundary flop (credit_on_receipt),
    where no block could withhold the credit."""
    errs = []
    num = lambda e: eval(re.sub(r"\bCCV_\w+", lambda m: str(pv[m.group(0)]), str(e)),
                         {"__builtins__": {}})
    for c in d["channels"]:
        ce = c.get("credit_exempt")
        if ce is None:
            continue
        e = lambda m: errs.append("channel %s: credit_exempt %s" % (c["name"], m))
        if not isinstance(ce, dict) or set(ce) != {"field", "equals", "why"}:
            e("must be {field, equals, why}, exactly"); continue
        f, v, why = ce["field"], ce["equals"], ce["why"]
        if f not in c["payload_fields"]:
            e("field %r is not a payload field" % (f,)); continue
        if f in c.get("lead_fields", []):
            e("field %s is a lead field; the checker reads the exemption with the "
              "rest of the payload" % f)
        if not isinstance(v, int) or isinstance(v, bool) or v < 0:
            e("equals %r is not a non-negative integer" % (v,))
        elif v >= 1 << num(field_width(d, c, f)):
            e("equals %d does not fit %s" % (v, f))
        if not (isinstance(why, str) and why.strip()):
            e("has no reason recorded")
        if c.get("slot_attrs", {}).get("fixed_latency") or c.get("credit_on_receipt"):
            e("on a channel whose credit returns at landing: no block withholds it")
        if c["dst"] == "EXTERNAL":
            e("at EXTERNAL: no block withholds the credit")
    return errs


# The most payload_rules one channel may declare: the checker carries them as
# that many bit-index pairs (rtl/if/ccv_common_chk_credit.sv RULE_IF/RULE_THEN).
MAX_PAYLOAD_RULES = 4


def rule_errors(d):
    """Every declared payload rule (payload_rules; MA rev 268, TI-629): on
    each message of the channel, a set `if` field requires its `then` field
    set too, so {if=1, then=0} is illegal. Machine-read by tools/gen-skel.py
    into the checker bank's ccv_common_chk_credit (payload_rule), which the
    skeleton Verilates and the SV top instantiates, so a malformed one is
    refused here: a list of at most MAX_PAYLOAD_RULES objects of exactly
    if, then and why; two different 1-bit payload fields of the channel,
    neither a lead field (the checker reads them when the payload lands)
    nor a slot field (defined on some slots only); and a reason in words."""
    errs = []
    for c in d["channels"]:
        rules = c.get("payload_rules")
        if rules is None:
            continue
        e = lambda m: errs.append("channel %s: payload_rules %s" % (c["name"], m))
        if not isinstance(rules, list) or not rules:
            e("must be a non-empty list"); continue
        if len(rules) > MAX_PAYLOAD_RULES:
            e("has %d rules; the checker carries at most %d"
              % (len(rules), MAX_PAYLOAD_RULES)); continue
        seen = set()
        for r in rules:
            if not isinstance(r, dict) or set(r) != {"if", "then", "why"}:
                e("each rule must be {if, then, why}, exactly"); continue
            for k in ("if", "then"):
                f = r[k]
                if not isinstance(f, str) or f not in c["payload_fields"]:
                    e("%s %r is not a payload field" % (k, f)); continue
                if str(field_width(d, c, f)) != "1":
                    e("%s %s is not a 1-bit field" % (k, f))
                if f in c.get("lead_fields", []):
                    e("%s %s is a lead field; the checker reads the rule with "
                      "the rest of the payload" % (k, f))
                if f in c.get("slot_fields", {}):
                    e("%s %s is a slot field, absent from some slots" % (k, f))
            if r["if"] == r["then"]:
                e("if and then are both %s: the rule says nothing" % (r["if"],))
            if not (isinstance(r["why"], str) and r["why"].strip()):
                e("has no reason recorded")
            key = (r["if"], r["then"]) if all(isinstance(r[k], str) for k in ("if", "then")) else None
            if key in seen:
                e("repeats %s -> %s" % key)
            seen.add(key)
    return errs


def timeout_errors(d, pv):
    """timeout_param (AR rev 350): a channel whose response bound is its own
    watchdog, not CCV_P_TIMEOUT_BP or CCV_P_TIMEOUT_N. It must exist and be at
    least CCV_P_TIMEOUT_N. Above CCV_P_TIMEOUT_BP it extends the watchdog a
    held channel gets (ccv_ooe_miu_memop, ccv_dec_ooe_uop). Under it, it is a
    tighter one, only on a held channel whose owner stated the hold, its bound
    derived and required within the parameter in params (AR 499 (6):
    ccv_mlc_dcu_probe on CCV_P_TIMEOUT_MEM)."""
    out = []
    for c in d["channels"]:
        tp = c.get("timeout_param")
        if tp is None:
            continue
        if tp not in pv:
            out.append("channel %s: timeout_param %s is not in params/ccv_params.json"
                       % (c["name"], tp))
        elif pv[tp] < pv["CCV_P_TIMEOUT_N"]:
            out.append("channel %s: %s = %d is under CCV_P_TIMEOUT_N = %d"
                       % (c["name"], tp, pv[tp], pv["CCV_P_TIMEOUT_N"]))
        elif (pv[tp] < pv["CCV_P_TIMEOUT_BP"]
              and not c.get("backpressure", "").startswith("held:")):
            out.append("channel %s: %s = %d is under CCV_P_TIMEOUT_BP = %d on a "
                       "channel whose hold is not stated (backpressure 'held:')"
                       % (c["name"], tp, pv[tp], pv["CCV_P_TIMEOUT_BP"]))
    return out


def link_stages():
    """Channel (with ccv_) -> most repeater stages on any copy, read straight
    from params/links.json, as tools/gen-params.py's link_n."""
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    import ccv_links
    with open(ccv_links.path()) as f:
        entries = json.load(f).get("links", [])
    out = {}
    for e in entries:
        n = sum(int(m.group(2)) for m in
                (ccv_links.HOP.match(h) for h in e.get("route", "").split(">"))
                if m)
        ch = "ccv_" + e.get("channel", "")
        out[ch] = max(out.get(ch, 0), n)
    return out


# The longest level_hold offset the checker bank's history carries.
MAX_HOLD_OFFSET = 8


def hold_errors(d, stages):
    """level_hold (AR 497, MI-141, TI-718): a 1-bit common-port level that
    runs into the channel's SOURCE holds it back: with the level at the
    source's input in cycle t - offset, nothing leaves on any slot in cycle t.
    Machine-read by tools/gen-skel.py into the checker bank's
    ccv_common_chk_hold, which the skeleton Verilates and the SV top
    instantiates, so a malformed one is refused here: exactly fabric, offset,
    staged_with and why; the fabric a 1-bit broadcast whose readers include
    the channel's source; an offset from 1 to MAX_HOLD_OFFSET (one cycle at
    least: the source flops the level before it gates anything, CG-5);
    staged_with a channel that runs beside the level, from the level's driver
    to the channel's source, and with no repeater stages, since the level's
    wire has none: a staged one would put the level behind its own lambda
    (CCV_LAT_SLOT_GUAR counts link_n of that channel); and a reason."""
    errs = []
    ports = {p["name"]: p for p in d["common_ports"]}
    chans = {c["name"]: c for c in d["channels"]}
    for c in d["channels"]:
        h = c.get("level_hold")
        if h is None:
            continue
        e = lambda m: errs.append("channel %s: level_hold %s" % (c["name"], m))
        if not isinstance(h, dict) or set(h) != {"fabric", "offset", "staged_with", "why"}:
            e("must be {fabric, offset, staged_with, why}, exactly"); continue
        p = ports.get(h["fabric"]) if isinstance(h["fabric"], str) else None
        fab = (p or {}).get("fabric", {})
        if p is None:
            e("fabric %r is not a common port" % (h["fabric"],)); continue
        if fab.get("kind") != "broadcast":
            e("fabric %s is not a broadcast" % h["fabric"])
        elif c["src"] not in fab.get("to", []):
            e("fabric %s does not reach %s, the channel's source" % (h["fabric"], c["src"]))
        if p.get("width") != 1:
            e("fabric %s is not 1 bit" % h["fabric"])
        off = h["offset"]
        if not isinstance(off, int) or isinstance(off, bool) or not 1 <= off <= MAX_HOLD_OFFSET:
            e("offset %r is not 1 to %d" % (off, MAX_HOLD_OFFSET))
        sw = chans.get(h["staged_with"]) if isinstance(h["staged_with"], str) else None
        if sw is None:
            e("staged_with %r is not a channel" % (h["staged_with"],))
        else:
            if (sw["src"], sw["dst"]) != (fab.get("from"), c["src"]):
                e("staged_with %s does not run beside the level, %s to %s"
                  % (sw["name"], fab.get("from"), c["src"]))
            if stages.get(sw["name"], 0):
                e("staged_with %s has %d repeater stages in params/links.json, but "
                  "the level %s is an unstaged wire: stage the level with it first"
                  % (sw["name"], stages[sw["name"]], h["fabric"]))
        if not (isinstance(h["why"], str) and h["why"].strip()):
            e("has no reason recorded")
    return errs


MAX_FANOUT_COPIES = 8


# What a level channel cannot also be (schema level; WI-128, TI-962 (b)):
# each names credit or stall at one end, and a level has neither.
LEVEL_EXCLUDES = ("credit_on_receipt", "credit_exempt", "credits_param", "no_stall",
                  "timeout_param", "outstanding", "level_hold")


def level_errors(d):
    """Level channels (schema level; WI-128, MA 688, AR 597 (2), TI-962 (b)):
    the sender sends its value whenever it changes, from a flop, and the
    receiver keeps the newest it has taken and reads it as a level. No credit
    flows either way and the receiver never stalls (so no_stall is implied,
    never stated): the hosts' Sender ignores credits and counts any it sees,
    the Receiver keeps only the newest and returns none, gen-top ties the
    sender's credit and stall inputs low, and the checker bank (LEVEL) holds
    the wires to it. `level` is the promise, in words. One slot, one copy:
    a level is one value."""
    errs = []
    for c in d["channels"]:
        if "level" not in c:
            continue
        lv = c["level"]
        e = lambda m: errs.append("channel %s: level %s" % (c["name"], m))
        if not (isinstance(lv, str) and lv.strip()):
            e("is the two ends' promise, in words")
        if c.get("slot_attrs", {}).get("fixed_latency"):
            e("on a fixed_latency channel, whose receiver still returns a credit at landing")
        for k in LEVEL_EXCLUDES:
            if k in c:
                e("with %s, which a level has no credit or stall for" % k)
        if c.get("backpressure", "").startswith("held:"):
            e("on a held channel: a level's receiver never holds it")
        if "EXTERNAL" in (c["src"], c["dst"]):
            e("at EXTERNAL: no block of ours holds the promise at that end")
        if c["rate"] != 1 or c.get("rate_param"):
            e("on %s slots: a level is one value" % c["rate"])
    return errs


def copy_errors(d):
    """Fanout copies (schema fanout_copies; MA 659, AR-591, TI-947/948): a
    sender's extra copies of a field, each its own flop, so that each bank
    of receivers loads one copy. `fanout_copies` maps a payload field, or
    'valid' for the slot's valid, to n in 1..MAX_FANOUT_COPIES, and the
    payload carries `<field>_k1`..`<field>_k<n>`: a field's copies right
    after it, in order, with its lead-ness; valid's as lead fields (each 1
    on every message, zero when valid is clear, like any lead field). The
    skeleton's send fills every copy and its take refuses one that
    differs (stub.h withCopies, checkCopies)."""
    errs = []
    for c in d["channels"]:
        pf = c["payload_fields"]
        e = lambda m: errs.append("channel %s: fanout_copies %s" % (c["name"], m))
        fc = c.get("fanout_copies")
        stray = [f for f in pf if re.fullmatch(r".+_k[1-9][0-9]*", f) and copy_base(c, f) is None]
        if stray:
            e("leaves %s named as copies of nothing it declares" % ", ".join(stray))
        if fc is None:
            continue
        if not isinstance(fc, dict) or not fc:
            e("is not a non-empty object"); continue
        why = c.get("fanout_copies_why")
        if not (isinstance(why, str) and why.strip()):
            e("is set with no reason recorded (fanout_copies_why)")
        lead = set(c.get("lead_fields", []))
        slotf = set(c.get("slot_fields", {}))
        for base, n in fc.items():
            if not (isinstance(n, int) and not isinstance(n, bool)
                    and 1 <= n <= MAX_FANOUT_COPIES):
                e("%s: %r copies, not 1..%d" % (base, n, MAX_FANOUT_COPIES)); continue
            if base != "valid" and (base not in pf or copy_base(c, base) is not None):
                e("%s is neither valid nor a payload field" % base); continue
            names = ["%s_k%d" % (base, j) for j in range(1, n + 1)]
            missing = [x for x in names if x not in pf]
            if missing:
                e("%s: the payload lacks %s" % (base, ", ".join(missing))); continue
            if base == "valid":
                if any(x not in lead for x in names):
                    e("valid's copies must be lead fields, as valid is")
            else:
                at = pf.index(base)
                if pf[at + 1:at + 1 + n] != names:
                    e("%s: its copies must follow it in order" % base)
                if any((x in lead) != (base in lead) for x in names):
                    e("%s: a copy must be a lead field exactly when its field is" % base)
            if base in slotf or any(x in slotf for x in names):
                e("%s: a copied field may not be a slot field" % base)
        for k in ("payload_rules",):
            for r in c.get(k, []):
                if isinstance(r, dict) and any(copy_base(c, r.get(x, "")) for x in ("if", "then")):
                    e("a copy is in a payload rule; its field is")
        ce = c.get("credit_exempt")
        if isinstance(ce, dict) and copy_base(c, ce.get("field", "")):
            e("a copy is the credit exemption's field; its field is")
    return errs


def selftest(d, pv):
    """Each tied rate, one off: the generator must refuse it by name."""
    tied = [c for c in d["channels"] if "rate_param" in c]
    if not tied or rate_drift(d, pv):
        sys.stderr.write("selftest: no tied rate, or the schema already drifts\n")
        return 1
    for c in tied:
        was = c["rate"]
        c["rate"] = was + 1
        caught = any(c["name"] in e for e in rate_drift(d, pv))
        c["rate"] = was
        if not caught:
            sys.stderr.write("selftest: %s's rate one off went unrefused\n" % c["name"])
            return 1
    print("  channel rates refuse drift from their parameters (%d tied: %s)"
          % (len(tied), ", ".join(c["name"] for c in tied)))
    # Credit exemptions (TI-619): the schema's own must pass, and each
    # malformed variant of it be refused by name.
    ex = [c for c in d["channels"] if "credit_exempt" in c]
    if not ex or exempt_errors(d, pv):
        sys.stderr.write("selftest: no credit_exempt, or the schema's is refused: %s\n"
                         % "; ".join(exempt_errors(d, pv)))
        return 1
    c = ex[0]
    good = dict(c["credit_exempt"])
    lead = c.get("lead_fields")
    bad_ones = [("no why", dict(good, why="")),
                ("an unknown key", dict(good, mask=1)),
                ("a missing key", {k: v for k, v in good.items() if k != "equals"}),
                ("not a field", dict(good, field="no_such_field")),
                ("a value too wide", dict(good, equals=1 << 40)),
                ("a negative value", dict(good, equals=-1)),
                ("a string value", dict(good, equals="3")),
                ("not an object", 3),
                ("a lead field", "lead")]
    for what, v in bad_ones:
        if v == "lead":
            v = good
            c["lead_fields"] = [good["field"]]
        c["credit_exempt"] = v
        caught = any(c["name"] in m for m in exempt_errors(d, pv))
        c["credit_exempt"] = good
        if lead is None:
            c.pop("lead_fields", None)
        else:
            c["lead_fields"] = lead
        if not caught:
            sys.stderr.write("selftest: credit_exempt with %s went unrefused\n" % what)
            return 1
    print("  credit exemptions refuse a malformed declaration (%d kinds; %s)"
          % (len(bad_ones), ", ".join(x["name"] for x in ex)))
    # Payload rules (TI-629): the schema's own must pass, and each malformed
    # variant of it be refused by name.
    pr = [c for c in d["channels"] if "payload_rules" in c]
    if not pr or rule_errors(d):
        sys.stderr.write("selftest: no payload_rules, or the schema's is refused: %s\n"
                         % "; ".join(rule_errors(d)))
        return 1
    c = pr[0]
    good = [dict(r) for r in c["payload_rules"]]
    g = good[0]
    wide = next(f for f in c["payload_fields"] if str(field_width(d, c, f)) != "1")
    bad_rules = [("no why", [dict(g, why="")]),
                 ("an unknown key", [dict(g, mask=1)]),
                 ("a missing key", [{k: v for k, v in g.items() if k != "then"}]),
                 ("an unknown if field", [dict(g, **{"if": "no_such_field"})]),
                 ("an unknown then field", [dict(g, then="no_such_field")]),
                 ("a field not 1 bit", [dict(g, then=wide)]),
                 ("a self-reference", [dict(g, then=g["if"])]),
                 ("a repeated rule", [g, dict(g)]),
                 ("too many rules", [g] * (MAX_PAYLOAD_RULES + 1)),
                 ("an empty list", []),
                 ("not a list", g),
                 ("a rule not an object", ["safe"]),
                 ("a lead field", "lead"),
                 ("a slot field", "slot")]
    for what, v in bad_rules:
        saved = {k: c.get(k) for k in ("lead_fields", "slot_fields")}
        if v == "lead":
            v = good
            c["lead_fields"] = [g["if"]]
        elif v == "slot":
            v = good
            c["slot_fields"] = {g["then"]: [0]}
        c["payload_rules"] = v
        caught = any(c["name"] in m for m in rule_errors(d))
        c["payload_rules"] = good
        for k, x in saved.items():
            if x is None:
                c.pop(k, None)
            else:
                c[k] = x
        if not caught:
            sys.stderr.write("selftest: payload_rules with %s went unrefused\n" % what)
            return 1
    print("  payload rules refuse a malformed declaration (%d kinds; %s)"
          % (len(bad_rules), ", ".join(x["name"] for x in pr)))
    # Timeouts (AR rev 350, AR 499 (6)): the schema's pass; a tighter one on
    # a channel with no stated hold, one under CCV_P_TIMEOUT_N and an unknown
    # name are each refused by name.
    tc = [c for c in d["channels"] if c.get("timeout_param")
          and pv.get(c["timeout_param"], 0) < pv["CCV_P_TIMEOUT_BP"]]
    if not tc or timeout_errors(d, pv):
        sys.stderr.write("selftest: no tighter timeout_param, or the schema's is refused: %s\n"
                         % "; ".join(timeout_errors(d, pv)))
        return 1
    c = tc[0]
    saved = (c["timeout_param"], c["backpressure"])
    for what, tp, bp in (("no stated hold", saved[0], "pending: x"),
                         ("a bound under CCV_P_TIMEOUT_N", "CCV_LAT_HOP", saved[1]),
                         ("an unknown name", "CCV_NO_SUCH_TIMEOUT", saved[1])):
        c["timeout_param"], c["backpressure"] = tp, bp
        caught = any(c["name"] in e for e in timeout_errors(d, pv))
        c["timeout_param"], c["backpressure"] = saved
        if not caught:
            sys.stderr.write("selftest: timeout_param with %s went unrefused\n" % what)
            return 1
    print("  timeouts refuse a tighter watchdog with no stated hold (3 kinds; %s)"
          % ", ".join(x["name"] for x in tc))
    # Level holds (TI-718): the schema's pass; each malformed variant, and
    # the channel staged_with given repeater stages, is refused by name.
    st = link_stages()
    lh = [c for c in d["channels"] if "level_hold" in c]
    if not lh or hold_errors(d, st):
        sys.stderr.write("selftest: no level_hold, or the schema's is refused: %s\n"
                         % "; ".join(hold_errors(d, st)))
        return 1
    c = lh[0]
    good = dict(c["level_hold"])
    other = next(x["name"] for x in d["channels"] if x["name"] != good["staged_with"])
    wide = next(p["name"] for p in d["common_ports"]
                if p.get("fabric", {}).get("kind") == "broadcast" and p["width"] != 1)
    gather = next(p["name"] for p in d["common_ports"]
                  if p.get("fabric", {}).get("kind") == "gather")
    bad_holds = [("no why", dict(good, why="")),
                 ("an unknown key", dict(good, mask=1)),
                 ("a missing key", {k: v for k, v in good.items() if k != "offset"}),
                 ("not a common port", dict(good, fabric="no_such_port")),
                 ("a fabric not a broadcast", dict(good, fabric=gather)),
                 ("a fabric not 1 bit", dict(good, fabric=wide)),
                 ("a fabric that misses the source", dict(good, fabric="kill_valid")),
                 ("an offset of 0", dict(good, offset=0)),
                 ("an offset past the history", dict(good, offset=MAX_HOLD_OFFSET + 1)),
                 ("an offset not a number", dict(good, offset="2")),
                 ("staged_with not a channel", dict(good, staged_with="ccv_no_such")),
                 ("staged_with not beside the level", dict(good, staged_with=other)),
                 ("not an object", 2),
                 ("staged_with repeated", "staged")]
    for what, v in bad_holds:
        s2 = st
        if v == "staged":
            v = good
            s2 = dict(st, **{good["staged_with"]: 1})
        c["level_hold"] = v
        caught = any(c["name"] in m for m in hold_errors(d, s2))
        c["level_hold"] = good
        if not caught:
            sys.stderr.write("selftest: level_hold with %s went unrefused\n" % what)
            return 1
    print("  level holds refuse a malformed declaration or a staged level (%d kinds; %s)"
          % (len(bad_holds), ", ".join(x["name"] for x in lh)))
    # Fanout copies (MA 659, TI-948): the schema's own must pass, and each
    # malformed variant be refused by name.
    fcs = [c for c in d["channels"] if "fanout_copies" in c]
    if not fcs or copy_errors(d):
        sys.stderr.write("selftest: no fanout_copies, or the schema's is refused: %s\n"
                         % "; ".join(copy_errors(d)))
        return 1
    c = fcs[0]
    keys = ("fanout_copies", "fanout_copies_why", "payload_fields", "lead_fields", "slot_fields")
    saved = {k: json.loads(json.dumps(c[k])) for k in keys if k in c}
    fc = saved["fanout_copies"]
    base = next(b for b in fc if b != "valid")
    pf, ld = saved["payload_fields"], saved.get("lead_fields", [])
    nonlead = next(f for f in pf if f not in ld and copy_base(c, f) is None and f not in fc)
    def swap(lst, a, b):
        l = list(lst); i, j = l.index(a), l.index(b); l[i], l[j] = l[j], l[i]; return l
    bad_copies = [
        ("no why", {"fanout_copies_why": ""}),
        ("zero copies", {"fanout_copies": dict(fc, **{base: 0})}),
        ("too many copies", {"fanout_copies": dict(fc, **{base: MAX_FANOUT_COPIES + 1})}),
        ("a count not a number", {"fanout_copies": dict(fc, **{base: "2"})}),
        ("not a field", {"fanout_copies": dict(fc, no_such_field=1)}),
        ("an empty object", {"fanout_copies": {}}),
        ("a missing copy", {"fanout_copies": dict(fc, **{base: fc[base] + 1})}),
        ("a stray copy", {"payload_fields": pf + [nonlead + "_k1"]}),
        ("copies out of order", {"payload_fields": swap(pf, base + "_k1", base + "_k2")
                                 if fc[base] > 1 else [f for f in pf if f != base + "_k1"] + [base + "_k1"]}),
        ("a valid copy not lead", {"lead_fields": [f for f in ld if f != "valid_k1"]}),
        ("a copy's lead-ness unlike its field's",
         {"lead_fields": ([f for f in ld if f != base + "_k1"] if base + "_k1" in ld
                          else ld + [base + "_k1"])}),
        ("a copied slot field", {"slot_fields": dict(saved.get("slot_fields", {}), **{base: [0]})}),
    ]
    for what, ch in bad_copies:
        c.update(json.loads(json.dumps(ch)))
        caught = any(c["name"] in m for m in copy_errors(d))
        for k in keys:
            if k in saved:
                c[k] = json.loads(json.dumps(saved[k]))
            else:
                c.pop(k, None)
        if not caught:
            sys.stderr.write("selftest: fanout_copies with %s went unrefused\n" % what)
            return 1
    print("  fanout copies refuse a malformed declaration (%d kinds; %s)"
          % (len(bad_copies), ", ".join(x["name"] for x in fcs)))
    # Level channels (WI-128, TI-962 (b)): the schema's own must pass, and
    # each variant that gives a level a credit, a stall or a second slot be
    # refused by name.
    lvs = [c for c in d["channels"] if "level" in c]
    if not lvs or level_errors(d):
        sys.stderr.write("selftest: no level channel, or the schema's is refused: %s\n"
                         % "; ".join(level_errors(d)))
        return 1
    c = lvs[0]
    saved = json.loads(json.dumps(c))
    bad_levels = [("no why", {"level": ""}),
                  ("not words", {"level": True}),
                  ("fixed_latency", {"slot_attrs": dict(c.get("slot_attrs", {}), fixed_latency=True)}),
                  ("a held backpressure", {"backpressure": "held: x"}),
                  ("two slots", {"rate": 2}),
                  ("an EXTERNAL end", {"dst": "EXTERNAL"})]
    bad_levels += [("with " + k, {k: "x"}) for k in LEVEL_EXCLUDES]
    for what, ch in bad_levels:
        c.update(ch)
        caught = any(c["name"] in m for m in level_errors(d))
        c.clear()
        c.update(json.loads(json.dumps(saved)))
        if not caught:
            sys.stderr.write("selftest: level with %s went unrefused\n" % what)
            return 1
    print("  level channels refuse a credit, a stall or a second slot (%d kinds; %s)"
          % (len(bad_levels), ", ".join(x["name"] for x in lvs)))
    return 0


def main():
    check = "--check" in sys.argv
    with open(SRC) as f:
        d = json.load(f)
    blocks = block_names()
    if "--selftest" in sys.argv:
        with open(PARAMS) as f:
            return selftest(d, {p["name"]: p["value"] for p in json.load(f)["params"]})

    names = [c["name"] for c in d["channels"]]
    if len(set(names)) != len(names):
        sys.stderr.write("duplicate channel names\n")
        return 1
    for c in d["channels"]:
        for end in ("src", "dst"):
            if c[end] not in blocks and c[end] != "EXTERNAL":
                sys.stderr.write("channel %s has %s %r, which is not a block "
                                 "in params/blocks.json\n"
                                 % (c["name"], end, c[end]))
                return 1
        # The channel name must agree with its endpoints, or the topology and
        # the name drift and the name is what everyone reads. EXTERNAL is
        # spelled `ext` in a name. It used to be exempt from this check, which
        # was harmless while the only external channel pointed outward; now
        # the port is a pair, both directions are checked.
        nm = lambda b: "ext" if b == "EXTERNAL" else b
        want = "ccv_%s_%s_" % (nm(c["src"]), nm(c["dst"]))
        if not c["name"].startswith(want):
            sys.stderr.write("channel %s does not match its endpoints "
                             "(expected %s...)\n" % (c["name"], want))
            return 1

        # Slot attributes. Each rule rejects a specification that could not
        # mean anything, because a meaningless attribute is read as a
        # decision by whoever writes the receiver.
        sa = c.get("slot_attrs", {})
        why = c.get("slot_attrs_why", {})
        known = ("acceptance", "slot_binding", "binding_group", "ordering",
                 "lockstep", "binding_key", "fixed_latency")
        multi_inst = max(blocks[c["src"]]["instances"] if c["src"] in blocks else 1,
                         blocks[c["dst"]]["instances"] if c["dst"] in blocks else 1) > 1

        def err(msg):
            sys.stderr.write("channel %s: %s\n" % (c["name"], msg))

        for a in sa:
            if a not in known:
                err("unknown slot attribute %r" % a); return 1
            if a not in why:
                err("slot attribute %s is set with no reason recorded -- a "
                    "decided value without one reads as a default" % a)
                return 1
        # lockstep describes the copies, fixed_latency the receiver: neither
        # is about how slots relate, so both mean something at rate 1.
        per_slot = [a for a in sa if a not in ("lockstep", "fixed_latency")]
        if c["rate"] == 1 and per_slot:
            err("slot attribute(s) %s on a rate-1 channel describe nothing"
                % ", ".join(per_slot)); return 1
        if sa.get("acceptance", "partial") not in ("partial", "atomic"):
            err("acceptance must be partial or atomic"); return 1
        bnd = sa.get("slot_binding", "free")
        if bnd not in ("free", "bound"):
            err("slot_binding must be free or bound"); return 1
        grp = sa.get("binding_group", 1)
        if "binding_group" in sa and bnd != "bound":
            err("binding_group without slot_binding: bound"); return 1
        if not isinstance(grp, int) or grp < 1 or c["rate"] % grp:
            err("binding_group %r must divide the rate %d" % (grp, c["rate"]))
            return 1
        ordk = sa.get("ordering", "none")
        if ordk == "slot_group":
            if bnd != "bound":
                err("ordering slot_group needs slot_binding: bound -- there "
                    "is no group to be ordered within"); return 1
        elif ordk != "none" and ordk not in c["payload_fields"]:
            err("ordering key %r is neither none, slot_group, nor a field of "
                "this channel's payload %s" % (ordk, c["payload_fields"]))
            return 1
        bkey = sa.get("binding_key")
        if bkey is not None:
            if bnd != "bound":
                err("binding_key without slot_binding: bound -- there is no "
                    "group for the key to name"); return 1
            if bkey not in c["payload_fields"]:
                err("binding_key %r is not a payload field" % bkey); return 1
        if sa.get("lockstep", False) not in (False, True):
            err("lockstep must be true or false"); return 1
        if sa.get("fixed_latency", False) not in (False, True):
            err("fixed_latency must be true or false"); return 1
        if sa.get("lockstep") and not multi_inst:
            err("lockstep on a channel with one instance: there is nothing "
                "to advance together with"); return 1
        # Cross-hop fields are owned by the schema (Q-34): one width on every
        # channel. Only a declared per-hop field may be overridden per channel.
        for f in c.get("field_widths", {}):
            if f not in d.get("per_hop_fields", []):
                err("field_widths overrides %r, which is not a per-hop field: a "
                    "field that crosses hops has one width, owned by the schema "
                    "(Q-34)" % f); return 1
        # Lead fields: driven with valid, one cycle ahead of the rest of the
        # payload, in the same packed register. The mask that gates a lane is
        # the case: it has to be there before the operands it gates.
        lead = c.get("lead_fields")
        if lead is not None:
            if not lead or any(f not in c["payload_fields"] for f in lead):
                err("lead_fields must be a non-empty subset of the payload "
                    "fields"); return 1
            if len(lead) == len(c["payload_fields"]):
                err("every field is a lead field: that is the valid cycle "
                    "carrying the whole payload, not a lead"); return 1
            if "lead_why" not in c:
                err("lead_fields are set with no reason recorded"); return 1
        # Credit on receipt (AR's rev 322, RA-41): the receiving block's
        # promise, in words, that it takes every message the cycle it is
        # presented from its boundary flop, kill, flush and reset included,
        # with no skid of its own. params/links.json lists the end; this
        # text is what lets it (tools/ccv_links.py).
        cor = c.get("credit_on_receipt")
        if cor is not None:
            if not (isinstance(cor, str) and cor.strip()):
                err("credit_on_receipt is the receiving block's promise, in words"); return 1
            if c["dst"] == "EXTERNAL":
                err("credit_on_receipt at EXTERNAL: no wrapper returns the credit"); return 1
        # No stall (WA-40): the receiving block's promise, in words, that it
        # never asserts stall on this channel; its credits stay the only
        # backpressure. The checker bank holds it (NO_STALL), and so does the
        # skeleton's kernel check. A fixed_latency channel says it already.
        ns = c.get("no_stall")
        if ns is not None:
            if not (isinstance(ns, str) and ns.strip()):
                err("no_stall is the receiving block's promise, in words"); return 1
            if c.get("slot_attrs", {}).get("fixed_latency"):
                err("no_stall on a fixed_latency channel, which never stalls already"); return 1
            if c["dst"] == "EXTERNAL":
                err("no_stall at EXTERNAL: no block of ours makes the promise"); return 1
        # Slot fields (OA's response OI-93): a field defined on the named
        # slots alone, each a slot index or a parameter naming one, and zero
        # on every other, which the skeleton's send and the SV checker bank
        # hold. A link may then drop it from the other slots.
        sf = c.get("slot_fields")
        if sf is not None:
            if c["rate"] < 2 or c["rate"] > 32:
                err("slot_fields needs a channel of 2 to 32 slots"); return 1
            pvals = {x["name"]: x["value"] for x in json.load(open(PARAMS))["params"]}
            for f, sl in sf.items():
                if f not in c["payload_fields"]:
                    err("slot_fields names %s, not a payload field" % f); return 1
                if not sl:
                    err("slot_fields gives %s no slot" % f); return 1
                for x in sl:
                    v = pvals.get(x) if isinstance(x, str) else x
                    if not isinstance(v, int) or not 0 <= v < c["rate"]:
                        err("slot_fields: %s's slot %r is not a slot of %d" % (f, x, c["rate"])); return 1
            if len(sf) == len(c["payload_fields"]):
                err("every field is a slot field: some field must ride every slot"); return 1
            if "slot_fields_why" not in c:
                err("slot_fields are set with no reason recorded"); return 1
        # A request whose responses come back on another channel, with at
        # most `max` outstanding. Stated instead of a correlation tag, and
        # checked across the pair by ccv_common_chk_outstanding.
        out = c.get("outstanding")
        if out is not None:
            names = {x["name"]: x for x in d["channels"]}
            rsp = names.get(out.get("answered_by"))
            if rsp is None:
                err("outstanding.answered_by %r is not a channel"
                    % out.get("answered_by")); return 1
            if (rsp["src"], rsp["dst"]) != (c["dst"], c["src"]):
                err("outstanding.answered_by %s does not run back from %s to %s"
                    % (rsp["name"], c["dst"], c["src"])); return 1
            if c["rate"] != 1 or rsp["rate"] != 1 or multi_inst:
                err("outstanding is defined for a rate-1, single-instance pair"); return 1
            if not isinstance(out.get("max"), int) or out["max"] < 1:
                err("outstanding.max must be a positive integer"); return 1
            if "outstanding_why" not in c:
                err("outstanding is set with no reason recorded"); return 1
        # A latency-matched pair (A-58): two channels between the same blocks
        # whose relative arrival order must equal their send order, so their
        # repeater stages are held equal (tools/ccv_links.py) and both
        # receivers apply on landing (fixed_latency on both).
        lm = c.get("latency_match")
        if lm is not None:
            names = {x["name"]: x for x in d["channels"]}
            other = names.get(lm)
            if other is None or other is c:
                err("latency_match %r is not another channel" % lm); return 1
            if (other["src"], other["dst"]) != (c["src"], c["dst"]):
                err("latency_match %s does not run from %s to %s as this one does"
                    % (lm, c["src"], c["dst"])); return 1
            if not (c.get("slot_attrs", {}).get("fixed_latency") and
                    other.get("slot_attrs", {}).get("fixed_latency")):
                err("latency_match: both %s and %s must be fixed_latency, or a "
                    "stalled receiver reorders them" % (c["name"], lm)); return 1
            if "latency_match_why" not in c:
                err("latency_match is set with no reason recorded"); return 1
        # A notice (OA-23, AR's response TI-23): a message promising that its
        # partner channel's valid follows on the same slot exactly `ahead`
        # cycles after the notice's payload lands, its key fields equal. Both
        # run between the same blocks at the same rate, their repeater stages
        # are held equal (tools/ccv_links.py) so the lead is the same at every
        # node, and the notice is fixed_latency so the count starts on landing.
        no = c.get("notice_of")
        if no is not None:
            names = {x["name"]: x for x in d["channels"]}
            other = names.get(no.get("channel"))
            if not {"channel", "ahead", "keys"} <= set(no) <= {"channel", "ahead", "keys", "unless"}:
                err("notice_of needs exactly channel, ahead, keys, and optionally unless"); return 1
            # unless (OA rev 413): a 1-bit field of the notice's own that,
            # set, makes the message no promise (the hint's no_hit).
            if "unless" in no and (no["unless"] not in c["payload_fields"] or
                                   str(d["field_widths"].get(no["unless"])) != "1"):
                err("notice_of unless must be a 1-bit field of %s" % c["name"]); return 1
            if other is None or other is c or "notice_of" in other:
                err("notice_of %r is not another, non-notice channel" % no["channel"]); return 1
            if (other["src"], other["dst"], other["rate"]) != (c["src"], c["dst"], c["rate"]):
                err("notice_of %s does not run from %s to %s at rate %d as this one does"
                    % (no["channel"], c["src"], c["dst"], c["rate"])); return 1
            if not c.get("slot_attrs", {}).get("fixed_latency"):
                err("notice_of: a notice must be fixed_latency, or its lead "
                    "counts from a cycle the receiver chose"); return 1
            if not no["keys"] or any(k not in c["payload_fields"] or
                                     k not in other["payload_fields"] for k in no["keys"]):
                err("notice_of keys must be fields of both %s and %s"
                    % (c["name"], no["channel"])); return 1
            if not str(no["ahead"]).startswith("CCV_LAT_"):
                err("notice_of ahead must name a CCV_LAT_ parameter"); return 1
            if "notice_of_why" not in c:
                err("notice_of is set with no reason recorded"); return 1
        # Overlays: a named sub-field of one payload field, meaningful only
        # when another field holds one value (A-41's discard_tail on disp).
        # Declared, so a reader of the bits never has to guess which meaning
        # applies; checked here for everything but the width's fit, which
        # needs the parameter values (main(), below).
        for ov in c.get("overlays", []):
            if set(ov) - {"name", "field", "lsb", "width", "when", "doc"} or \
               not all(k in ov for k in ("name", "field", "lsb", "width", "when", "doc")):
                err("an overlay needs exactly name, field, lsb, width, when, doc"); return 1
            if ov["field"] not in c["payload_fields"]:
                err("overlay %s is on %r, not a payload field" % (ov["name"], ov["field"])); return 1
            if ov["name"] in c["payload_fields"]:
                err("overlay %s shadows a payload field" % ov["name"]); return 1
            m = re.match(r"^\s*([a-z_][a-z0-9_]*)\s*==\s*(0x[0-9a-fA-F]+|\d+)\s*$", ov["when"])
            if not m or m.group(1) not in c["payload_fields"] or m.group(1) == ov["field"]:
                err("overlay %s: when must be '<another payload field> == <integer>'"
                    % ov["name"]); return 1
            if not isinstance(ov["lsb"], int) or ov["lsb"] < 0:
                err("overlay %s: lsb must be a non-negative integer" % ov["name"]); return 1
        cls = c.get("id_classes")
        if not cls or any(k not in ("instr", "txn", "none", "wrong") for k in cls):
            sys.stderr.write("channel %s: id_classes must be a non-empty set "
                             "drawn from instr, txn, none, wrong\n" % c["name"])
            return 1

    # Resolve the parameter->package map once, then validate every field name
    # and width expression against it BEFORE generating anything. Both classes
    # of error below elaborate into a message that points at the generated
    # file, several steps from the schema line that caused it.
    _PKG_OF.update(load_param_packages())
    bad = 0
    for c in d["channels"]:
        for fld in c["payload_fields"]:
            if fld in SV_RESERVED:
                sys.stderr.write("channel %s: payload field %r is a "
                                 "SystemVerilog reserved word and cannot be a "
                                 "struct member -- rename it in the schema\n"
                                 % (c["name"], fld))
                bad = 1
        for fld in c["payload_fields"]:
            w = field_width(d, c, fld)
            if w is None:
                continue
            unk = unknown_names(w)
            if unk:
                sys.stderr.write("channel %s field %s: width %r names %s, "
                                 "which is not in params/ccv_params.json\n"
                                 % (c["name"], fld, w, ", ".join(unk)))
                bad = 1
    # An overlay must fit inside its field, and its selecting value inside
    # its selector: both need the numbers, so they are checked here.
    with open(PARAMS) as f:
        pv = {p["name"]: p["value"] for p in json.load(f)["params"]}
    num = lambda e: eval(re.sub(r"\bCCV_\w+", lambda m: str(pv[m.group(0)]), str(e)),
                         {"__builtins__": {}})
    for e in rate_drift(d, pv) + exempt_errors(d, pv) + rule_errors(d) + copy_errors(d) + level_errors(d) + hold_errors(d, link_stages()):
        sys.stderr.write(e + "\n")
        bad = 1
    # credits_param (MA-5, AR rev 345): a channel whose slots hold more
    # credits than the loop names the parameter; it must exist and be at
    # least the loop, or the slot could not run at full rate.
    # timeout_param: see timeout_errors.
    for e in timeout_errors(d, pv):
        sys.stderr.write(e + "\n")
        bad = 1
    for c in d["channels"]:
        cp = c.get("credits_param")
        if cp is None:
            continue
        if cp not in pv:
            sys.stderr.write("channel %s: credits_param %s is not in params/ccv_params.json\n"
                             % (c["name"], cp))
            bad = 1
        elif pv[cp] < pv["CCV_CREDIT_DEPTH"]:
            sys.stderr.write("channel %s: %s = %d is under the credit loop, CCV_CREDIT_DEPTH = %d\n"
                             % (c["name"], cp, pv[cp], pv["CCV_CREDIT_DEPTH"]))
            bad = 1
    for c in d["channels"]:
        for ov in c.get("overlays", []):
            fw = num(field_width(d, c, ov["field"]))
            ow = num(ov["width"])
            sel, val = [x.strip() for x in ov["when"].split("==")]
            if ov["lsb"] + ow > fw:
                sys.stderr.write("channel %s: overlay %s [%d +: %d] does not fit "
                                 "%s, %d bits\n" % (c["name"], ov["name"], ov["lsb"],
                                                    ow, ov["field"], fw))
                bad = 1
            if int(val, 0) >= 1 << num(field_width(d, c, sel)):
                sys.stderr.write("channel %s: overlay %s selects %s == %s, which "
                                 "does not fit %s\n" % (c["name"], ov["name"], sel,
                                                         val, sel))
                bad = 1
    if bad:
        return 1

    pp = ports_per_block(d, blocks)
    targets = [
        (os.path.join(ROOT, "rtl", "generated", "ccv_interfaces.svh"),
         gen_sv(d, blocks, pp)),
        (os.path.join(ROOT, "sim", "generated", "ccv_interfaces.h"),
         gen_cpp(d, blocks, pp)),
    ]
    stale = []
    for path, text in targets:
        os.makedirs(os.path.dirname(path), exist_ok=True)
        cur = open(path).read() if os.path.exists(path) else None
        if cur != text:
            stale.append(os.path.relpath(path, ROOT))
            if not check:
                with open(path, "w") as f:
                    f.write(text)
    # A file this generator wrote last run and no longer does (OI-40).
    stale += genout.sync("gen-interfaces", [p for p, _ in targets], check)
    if check:
        if stale:
            sys.stderr.write("generated interface files are stale: %s\n"
                             "  run tools/gen-interfaces.py\n" % ", ".join(stale))
            return 1
        print("  interface topology up to date (%d channels, %d blocks)"
              % (len(d["channels"]), len(pp)))
        return 0
    print("  generated interface topology from schema/interfaces.json "
          "(%d channels, %d blocks)" % (len(d["channels"]), len(pp)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
