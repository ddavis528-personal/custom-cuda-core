#!/usr/bin/env python3
"""Generate matching C++ and SystemVerilog parameter definitions from
params/ccv_params.json.

§9's Stage 1d mechanism decision, verbatim: "ROB depth exists as a swept knob
in the model (Stage 4b) AND as an RTL parameter. Nothing currently prevents
them from drifting, and drift would mean a correlation run silently comparing
two differently-sized machines -- a failure that looks like a timing bug.
Generate both from one shared definition rather than maintaining two."

Run with --check to fail when the generated files are stale, which is how
tools/verify.sh keeps the two from drifting between edits.

--settle rewrites derived values from their inputs and saves the source: for
the scratch tree tools/check-links.sh builds with another links.json, never for
the design's own file.
"""
import json
import os
import sys
import genout

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "params", "ccv_params.json")

BANNER = """// GENERATED FILE -- DO NOT EDIT.
//
// Produced by tools/gen-params.py from params/ccv_params.json.
// Edit the source and regenerate; tools/verify.sh fails if this file is stale.
"""

# A parameter's status travels with it into both languages. A sweep that
# varies an `isa` parameter is varying something the compiler already depends
# on, and the generated comment is where that gets noticed.
STATUS_NOTE = {
    "isa": "settled by the ISA -- not a knob",
    "isa_provisional": "ISA-level, still provisional",
    "arch": "decided at the block-level grill-me",
    "tunable": "provisional -- expected to move once the timing model runs",
    "provisional": "PLACEHOLDER -- sized at Stage 4a, swept at 4b",
    "preliminary": "PRELIMINARY -- the ENCODING is undecided, not just the size",
    "target": "physical target, not a structure size",
}


def gen_cpp(d):
    L = [BANNER, "#ifndef CCV_PARAMS_H", "#define CCV_PARAMS_H", "",
         "#include <cstdint>", "", "namespace ccv {", "",
         "/// Values that follow from decisions already made.", ""]
    for p in d["params"]:
        if tier(p) != "settled":
            continue
        L.append("/// %s" % p["doc"])
        note = STATUS_NOTE.get(p["status"], p["status"])
        if p.get("source"):
            L.append("/// %s (%s)" % (note, p["source"]))
        elif p.get("decided_at"):
            L.append("/// %s" % note)
        else:
            L.append("/// %s" % note)
        L.append("static constexpr uint32_t k%s = %d;"
                 % (camel(p["name"]), p["value"]))
        L.append("")
    L.append("/// PLACEHOLDERS awaiting a per-block session. Code referencing")
    L.append("/// ccv::prov is KNOWN UNFINISHED; the nested namespace is what")
    L.append("/// keeps that visible at the use site.")
    L.append("namespace prov {")
    L.append("")
    for p in d["params"]:
        if tier(p) != "prov":
            continue
        L.append("/// %s" % p["doc"])
        L.append("/// PROVISIONAL -- decided by: %s"
                 % p.get("decided_at", "unstated"))
        L.append("static constexpr uint32_t k%s = %d;"
                 % (camel(p["name"].replace("CCV_P_", "")), p["value"]))
        L.append("")
    L.append("} // namespace prov")
    L.append("")
    L.append("/// PRELIMINARY -- the field's ENCODING is undecided, not merely")
    L.append("/// its size. Code referencing ccv::prelim that pattern-matches on")
    L.append("/// a value, rather than just carrying it, is code that will be")
    L.append("/// rewritten. The churn rating on each says how much.")
    L.append("namespace prelim {")
    L.append("")
    for p in d["params"]:
        if tier(p) != "prelim":
            continue
        L.append("/// %s" % p["doc"])
        L.append("/// PRELIMINARY -- churn: %s" % p.get("churn", "unrated").upper())
        L.append("static constexpr uint32_t k%s = %d;"
                 % (camel(p["name"].replace("CCV_L_", "")), p["value"]))
        L.append("")
    L.append("} // namespace prelim")
    L.append("")
    L.append("} // namespace ccv")
    L.append("#endif // CCV_PARAMS_H")
    return "\n".join(L) + "\n"


def camel(name):
    """CCV_ROB_ENTRIES -> RobEntries.

    §9 requires naming to be mechanically consistent across the two languages.
    Mechanically consistent is not the same as identical: each language keeps
    its own idiom, and the MAPPING is what has to be total and reversible. It
    is applied here rather than left to whoever writes the next block.
    """
    parts = name.split("_")
    if parts and parts[0] == "CCV":
        parts = parts[1:]
    return "".join(p.capitalize() for p in parts)


# Which package a parameter lands in. THREE tiers, and the package name is
# visible at every use site -- that is the whole mechanism. A reader of any
# struct definition can tell how much trust the number deserves without
# looking anything up.
#
#   ccv_params_pkg   follows from a settled decision      does not move
#   ccv_prov_pkg     a sizing placeholder                 the NUMBER moves
#   ccv_prelim_pkg   no decided ENCODING at all           the FIELD may move
#
# The third tier is what lets skeleton coding proceed without pretending the
# encodings are known. A preliminary width says the field is real and roughly
# this big; it says nothing about the encoding, the field count or the
# semantics. Conflating it with `provisional` would lose exactly that
# distinction -- "we will pick a number" versus "we do not yet know what this
# field IS".
PROV = {"provisional", "tunable"}
PRELIM = {"preliminary"}


def tier(p):
    if p["status"] in PRELIM:
        return "prelim"
    if p["status"] in PROV:
        return "prov"
    return "settled"


def gen_sv(d):
    L = [BANNER, "`ifndef CCV_PARAMS_PKG_SV", "`define CCV_PARAMS_PKG_SV", ""]
    L.append("// A parameter package is a CATALOGUE: it declares every machine")
    L.append("// parameter, and no single module uses all of them. That is the")
    L.append("// intended shape, not an oversight, so the unused-parameter")
    L.append("// warning is turned off for this file only -- narrowly, and here")
    L.append("// rather than at the instantiation site, so a genuinely unused")
    L.append("// parameter on a hand-written module still gets caught.")
    L.append("/* verilator lint_off UNUSEDPARAM */")
    L.append("")
    L.append("// Values that follow from decisions already made. Nothing here")
    L.append("// is expected to move.")
    L.append("package ccv_params_pkg;")
    L.append("")
    for p in d["params"]:
        if tier(p) != "settled":
            continue
        L.append("  // %s" % p["doc"])
        note = STATUS_NOTE.get(p["status"], p["status"])
        L.append("  // %s%s" % (note,
                                (" (%s)" % p["source"]) if p.get("source") else ""))
        L.append("  localparam int %s = %d;" % (p["name"], p["value"]))
        L.append("")
    L.append("endpackage")
    L.append("")
    L.append("// PLACEHOLDERS awaiting a per-block session. A module that")
    L.append("// references this package is KNOWN UNFINISHED -- that is the")
    L.append("// whole reason it is a separate package rather than a comment.")
    L.append("// Everything here is expected to move, and a change should be a")
    L.append("// one-line edit propagating through the generated typedefs, the")
    L.append("// checkers and the C++ model together.")
    L.append("package ccv_prov_pkg;")
    L.append("")
    for p in d["params"]:
        if tier(p) != "prov":
            continue
        L.append("  // %s" % p["doc"])
        L.append("  // PROVISIONAL -- decided by: %s"
                 % p.get("decided_at", "unstated"))
        L.append("  localparam int %s = %d;" % (p["name"], p["value"]))
        L.append("")
    L.append("endpackage")
    L.append("")
    L.append("// PRELIMINARY -- a width good enough to WIRE, for a field whose")
    L.append("// encoding is not decided at all. Referencing this package says")
    L.append("// more than that a number will move: the field's SHAPE may move,")
    L.append("// so code that pattern-matches on its contents is code that will")
    L.append("// be rewritten. The churn rating on each says how much.")
    L.append("//")
    L.append("// This tier exists so the skeleton can be wired end to end")
    L.append("// without anyone having to pretend the encodings are known.")
    L.append("package ccv_prelim_pkg;")
    L.append("")
    for p in d["params"]:
        if tier(p) != "prelim":
            continue
        L.append("  // %s" % p["doc"])
        L.append("  // PRELIMINARY -- churn: %s%s"
                 % (p.get("churn", "unrated").upper(),
                    "  (the FIELD may change shape, not just this number)"
                    if p.get("churn") == "high" else ""))
        L.append("  localparam int %s = %d;" % (p["name"], p["value"]))
        L.append("")
    L.append("endpackage")
    L.append("")
    L.append("/* verilator lint_on UNUSEDPARAM */")
    L.append("`endif // CCV_PARAMS_PKG_SV")
    return "\n".join(L) + "\n"


# A parameter that follows from others says so: `derive` is the expression it
# must equal, `require` a condition it must meet. The value stays written out,
# because every tool reads `value`; what this adds is that a value which no
# longer follows from its inputs is refused here, by name and with the number
# it should be, instead of shipping. Grammar: parameter names, integers,
# + - * // **, comparisons, cdiv(a, b), clog2(x), max(a, b), and
# link_n('channel'): the repeater stages params/links.json puts on that
# channel (without ccv_), the most over its copies, so a latency built on the
# links follows them. link_n is the STAGES only: a whole crossing is
# CCV_LAT_HOP + link_n(...), and a latency over paths with different numbers
# of crossings (a max) has to say so, since no base can absorb the difference.
# bnd_rx('channel'): 1 when that channel's receiving end holds the boundary
# flop (params/links.json no_flop; AR's revs 300 and 301), else 0. A whole
# crossing is CCV_LAT_HOP + link_n(...) + bnd_rx(...), and a block's own
# base never holds it.
# done_slots() and gpr_write_ports() read the pipe list, the file's `pipes`
# (RA-16 (a); AR's rev 265, TI's rev 284): each pipe names its done class and
# its GPR write pipe. done_slots() is the sum over the done classes of the
# most issues a cycle any pipe of the class makes (pipes of one class share
# sections, and select gives a section one op a cycle); gpr_write_ports() is
# the number of distinct GPR write pipes, so two pipes that share one share
# its port. A pipe with no done class completes elsewhere; one with no write
# pipe writes no GPR.
# A derived parameter is never more settled than its inputs: a settled width
# that follows a provisional count would move without its tier saying so.
PIPE_FUNCS = ("done_slots", "gpr_write_ports")
FUNCS = {"cdiv": lambda a, b: -(-a // b),
         "clog2": lambda x: max(0, (x - 1).bit_length()),
         "max": lambda a, b: max(a, b)}
TIER_RANK = {"settled": 0, "prov": 1, "prelim": 2}


def link_stages(path=None):
    """Channel (without ccv_) -> most repeater stages on any copy, read
    straight from params/links.json. Validity is tools/ccv_links.py's job,
    run by every generator that builds the machine; this only sums routes."""
    import re
    sys.path.insert(0, os.path.join(ROOT, "tools"))
    import ccv_links
    with open(path or ccv_links.path()) as f:
        entries = json.load(f).get("links", [])
    out = {}
    for e in entries:
        n = sum(int(m.group(2)) for m in
                (ccv_links.HOP.match(h) for h in e.get("route", "").split(">"))
                if m)
        out[e.get("channel")] = max(out.get(e.get("channel"), 0), n)
    # bnd_rx('ch') lives beside them, keyed "bnd_rx:<ch>".
    for ch, b in ccv_links.bnd_rx(path).items():
        out["bnd_rx:" + ch] = b
    return out


def schema_channels():
    with open(os.path.join(ROOT, "schema", "interfaces.json")) as f:
        return {c["name"][4:] for c in json.load(f)["channels"]}


def names_in(expr, pipes=None):
    """The parameters an expression reads, those of the pipe list's issue
    rates included when it calls done_slots()."""
    import ast
    tree = ast.parse(expr, mode="eval")
    out = {n.id for n in ast.walk(tree)
           if isinstance(n, ast.Name) and n.id not in FUNCS and n.id not in PIPE_FUNCS}
    if any(isinstance(n, ast.Call) and isinstance(n.func, ast.Name)
           and n.func.id == "done_slots" for n in ast.walk(tree)):
        for q in (pipes or {}).get("list", []):
            if q.get("done_class") is not None:
                out |= names_in(str(q.get("issues", "0")))
    return out


def pipe_counts(pipes, values, links):
    """(done slots, GPR write ports) from the pipe list, or ValueError."""
    lst = (pipes or {}).get("list")
    if not lst:
        raise ValueError("no pipe list (params/ccv_params.json's pipes.list)")
    names, classes, writes = set(), {}, set()
    for q in lst:
        nm = q.get("name")
        if not nm or nm in names:
            raise ValueError("pipe %r: a pipe needs a name of its own" % nm)
        names.add(nm)
        for k in ("done_class", "gpr_write"):
            if k not in q:
                raise ValueError("pipe %s says nothing of %s (null if none)" % (nm, k))
        if q["done_class"] is not None:
            if "issues" not in q:
                raise ValueError("pipe %s has done class %s but no issues a cycle"
                                 % (nm, q["done_class"]))
            n = evaluate(str(q["issues"]), values, links)
            if n < 1:
                raise ValueError("pipe %s issues %d a cycle" % (nm, n))
            classes[q["done_class"]] = max(classes.get(q["done_class"], 0), n)
        if q["gpr_write"] is not None:
            writes.add(q["gpr_write"])
    return sum(classes.values()), len(writes)


def evaluate(expr, values, links=None, pipes=None):
    import ast
    ops = {ast.Add: lambda a, b: a + b, ast.Sub: lambda a, b: a - b,
           ast.Mult: lambda a, b: a * b, ast.FloorDiv: lambda a, b: a // b,
           ast.Pow: lambda a, b: a ** b}
    cmps = {ast.Gt: lambda a, b: a > b, ast.GtE: lambda a, b: a >= b,
            ast.Lt: lambda a, b: a < b, ast.LtE: lambda a, b: a <= b,
            ast.Eq: lambda a, b: a == b}

    def ev(n):
        if isinstance(n, ast.Expression):
            return ev(n.body)
        if isinstance(n, ast.Constant) and isinstance(n.value, int):
            return n.value
        if (isinstance(n, ast.Call) and isinstance(n.func, ast.Name)
                and n.func.id == "bnd_rx" and len(n.args) == 1
                and isinstance(n.args[0], ast.Constant)
                and isinstance(n.args[0].value, str)):
            if n.args[0].value not in schema_channels():
                raise ValueError("bnd_rx names no channel: %r (names are "
                                 "without ccv_)" % n.args[0].value)
            return (links if links is not None else {}).get("bnd_rx:" + n.args[0].value, 0)
        if (isinstance(n, ast.Call) and isinstance(n.func, ast.Name)
                and n.func.id == "link_n" and len(n.args) == 1
                and isinstance(n.args[0], ast.Constant)
                and isinstance(n.args[0].value, str)):
            if n.args[0].value not in schema_channels():
                raise ValueError("link_n names no channel: %r (names are "
                                 "without ccv_)" % n.args[0].value)
            return (links if links is not None else {}).get(n.args[0].value, 0)
        if (isinstance(n, ast.Call) and isinstance(n.func, ast.Name)
                and n.func.id in PIPE_FUNCS and not n.args and not n.keywords):
            ds, wp = pipe_counts(pipes, values, links)
            return ds if n.func.id == "done_slots" else wp
        if isinstance(n, ast.Name):
            if n.id not in values:
                raise ValueError("unknown parameter %s" % n.id)
            return values[n.id]
        if isinstance(n, ast.BinOp) and type(n.op) in ops:
            return ops[type(n.op)](ev(n.left), ev(n.right))
        if (isinstance(n, ast.Compare) and len(n.ops) == 1
                and type(n.ops[0]) in cmps):
            return cmps[type(n.ops[0])](ev(n.left), ev(n.comparators[0]))
        if (isinstance(n, ast.Call) and isinstance(n.func, ast.Name)
                and n.func.id in FUNCS and not n.keywords):
            return FUNCS[n.func.id](*[ev(a) for a in n.args])
        raise ValueError("not allowed in a derivation: %s" % ast.dump(n))
    return ev(ast.parse(expr, mode="eval"))


def check_derived(d, links=None):
    """Every `derive` equals its value and every `require` holds, and no
    derived parameter is more settled than what it derives from."""
    values = {p["name"]: p["value"] for p in d["params"]}
    tiers = {p["name"]: tier(p) for p in d["params"]}
    pipes = d.get("pipes")
    if links is None:
        links = link_stages()
    bad = []
    for p in d["params"]:
        try:
            if "derive" in p:
                looser = [x for x in sorted(names_in(p["derive"], pipes))
                          if TIER_RANK[tiers.get(x, "settled")] > TIER_RANK[tiers[p["name"]]]]
                if looser:
                    bad.append("%s is %s but derives from %s: a derived value is "
                               "never more settled than its inputs"
                               % (p["name"], tiers[p["name"]],
                                  ", ".join("%s (%s)" % (x, tiers[x]) for x in looser)))
                want = evaluate(p["derive"], values, links, pipes)
                if want != p["value"]:
                    bad.append("%s = %d, but %s gives %d: set it to %d"
                               % (p["name"], p["value"], p["derive"], want, want))
            if "require" in p and not evaluate(p["require"], values, links, pipes):
                bad.append("%s = %d breaks its requirement %s"
                           % (p["name"], p["value"], p["require"]))
        except (ValueError, SyntaxError, TypeError) as e:
            bad.append("%s: %s" % (p["name"], e))
    return bad


def selftest(d):
    """The negative control: each derivation and requirement must refuse a
    value that no longer follows from its inputs. Run in memory, on copies."""
    import copy
    links = link_stages()
    cases = [("CCV_PREDS", "value", 8, "CCV_W_PRED_STATE"),
             ("CCV_W_PRED_STATE", "value", 2048, "CCV_MIGRATION_CYCLES"),
             ("CCV_MIGRATION_CYCLES", "value", 33, "CCV_W_MIG_ROW"),
             ("CCV_PARKED_WARPS", "value", 60, "CCV_WARP_CONTEXTS"),
             ("CCV_PCA_PLACES", "value", 28, "CCV_PCA_PLACES"),
             ("CCV_P_PRED_REGS", "value", 16, "CCV_P_PRED_REGS"),
             ("CCV_P_PHYS_REGS", "value", 64, "CCV_P_PHYS_REGS"),
             ("CCV_P_PHYS_REGS", "value", 256, "CCV_P_REN_FLOOR"),
             ("CCV_P_REN_SLACK", "value", 0, "CCV_P_REN_CEIL"),
             ("CCV_P_PRED_REN_SLACK", "value", 30, "CCV_P_PRED_REN_CEIL"),
             ("CCV_P_ROB_DEPTH", "value", 128, "CCV_P_W_ROB_IDX"),
             ("CCV_P_BR_CKPT_IDS", "value", 16, "CCV_P_W_CKPT_ID"),
             # FA-47: the id count must exceed the storage count.
             ("CCV_P_BR_CKPTS", "value", 8, "CCV_P_BR_CKPT_IDS"),
             ("CCV_P_W_CKPT_ID", "status", "arch", "CCV_P_W_CKPT_ID"),
             ("link_n('rcu_lane_ops')", "links", 2, "CCV_LAT_LANE"),
             ("link_n('dcu_miu_rsp')", "links", 1, "CCV_LAT_L1_HIT"),
             ("link_n('rcu_miu_addr')", "links", 1, "CCV_LAT_L1_WAKE"),
             ("link_n('ooe_miu_memop')", "links", 9, "CCV_LAT_L1_WAKE"),
             ("link_n('miu_ooe_cmpl')", "links", 1, "CCV_LAT_L1_CMPL"),
             ("link_n('ooe_syu_bar')", "links", 3, "CCV_LAT_SYU_SLOT_SLACK"),
             ("link_n('miu_rau_drain')", "links", 2, "CCV_LAT_DRAIN_SLACK"),
             # WA rev 62 re TI-698: drain_wait's width follows the slack, and
             # a slow slot release at FET breaks the launch's (WA-21 (16)).
             ("CCV_LAT_DRAIN_SLACK", "value", 4, "CCV_P_W_DRAIN_WAIT"),
             ("link_n('ooe_fet_ckpt_free')", "links", 3, "CCV_LAT_FET_SLOT_SLACK"),
             # OA 778 (3): two stages on the prediction's link reach the
             # instruction's path to rename, and the require refuses it.
             ("link_n('fet_ooe_ptgt')", "links", 2, "CCV_LAT_PTGT_SLACK"),
             # FA-40 (FET F18 (6)): a sixth table's 128-bit history passes the
             # 64-bit global history; a 24-byte block is no power of 2; the
             # predictor flag is a flag.
             ("CCV_FET_TAGE_TABLES", "value", 6, "CCV_FET_GHIST_BITS"),
             ("CCV_FET_BLOCK_BYTES", "value", 24, "CCV_FET_BLOCK_BYTES"),
             ("CCV_FET_PRED_F18", "value", 2, "CCV_FET_PRED_F18"),
             ("CCV_MIU_MEMOPS_INFLIGHT", "value", 10, "CCV_MIU_REC_QUARTER"),
             # MA-62: the kill's completions bound follows the records, and
             # MIU's quiesce and RAU's kill limit follow it; RCU's kill drain
             # is in the limit's maximum (OA 598 (c), WA rev 62 (b)).
             ("CCV_MIU_MEMOPS_INFLIGHT", "value", 9, "CCV_MIU_KILL_CMPL_BOUND"),
             ("CCV_MIU_KILL_CMPL_BOUND", "value", 26, "CCV_MIU_KILL_QUIESCE"),
             ("CCV_LAT_RCU_KILL_DRAIN", "value", 5000, "CCV_RAU_KILL_LIMIT"),
             # MA rev 374: the ready's crossing sets the gap, which RAU's
             # search must cover (TI-703: a search no longer than it refused);
             # MIU's owed count follows WA's bound (MA-63).
             ("link_n('miu_rau_ready')", "links", 1, "CCV_LAT_READY_ACK_GAP"),
             ("CCV_P_RAU_SEARCH_LEN", "value", 1, "CCV_P_RAU_SEARCH_LEN"),
             ("CCV_P_RAU_UNREADY_DEMOTES", "value", 4, "CCV_MIU_READY_OWED_W"),
             ("link_n('cru_rau_cfg')", "links", 1, "CCV_LAT_CFG_GRID_SKEW"),
             ("link_n('rau_fet_mig')", "links", 4, "CCV_LAT_FET_MIG_SLACK"),
             ("link_n('pca_rcu_mig')", "links", 1, "CCV_LAT_PCA_ROW_STAGES"),
             # OI-13: a slower data path makes a miss's dependant wait.
             ("link_n('miu_rcu_data')", "links", 3, "CCV_LAT_L1_MISS_WAKE"),
             # AR 395 (2), OA-458: a credit crossing two stages faster than
             # the redirect's needs OOE's delay to cover it.
             ("link_n('ooe_fet_redirect')", "links", 2, "CCV_LAT_DECQ_CREDIT_DELAY"),
             ("CCV_P_RS_WARP_CAP", "value", 63, "CCV_P_RS_WARP_CAP"),
             # One past the queue's depth, whatever it is (OI-111).
             ("CCV_P_DECQ_WARP_MAX", "value",
              next(p["value"] for p in d["params"] if p["name"] == "CCV_P_DECQ") + 1,
              "CCV_P_DECQ_WARP_MAX"),
             # OI-16: sched_attr's width follows its two code counts.
             ("CCV_P_LAT_CLASSES", "value", 16, "CCV_P_W_SCHED_ATTR"),
             ("CCV_P_BYP_GROUPS", "value", 9, "CCV_P_W_SCHED_ATTR"),
             ("CCV_LAT_RCU_ADDR_BASE", "value", 2, "CCV_LAT_RCU_ADDR"),
             # Sectioned lanes: pipes must match sections for the memop
             # read budget to hold at every width, a footprint minimum
             # cannot exceed the sections, and the resource count follows.
             ("CCV_MIU_PIPES", "value", 2, "CCV_PRF_MEMOP_READ_BITS"),
             # RA-16 (d): R's own read budget, three rows.
             ("CCV_PRF_RCU_READ_BITS", "value", 2048, "CCV_PRF_RCU_READ_BITS"),
             ("CCV_P_FOOT_MIN_SFU", "value", 5, "CCV_P_FOOT_MIN_SFU"),
             ("CCV_ISSUE_RESOURCES", "value", 8, "CCV_ISSUE_RESOURCES"),
             # OA's response TI-9: the done pool is the sum over the pipes.
             ("CCV_DONE_SLOTS", "value", 5, "CCV_DONE_SLOTS"),
             # RA-16 (a): the pipe list. A hand-set count that disagrees
             # with it is refused; FP in a done class of its own adds its
             # sections' worth of slots; collectives in RCU-only's class
             # would take one slot for two classes; a write pipe of their
             # own is a fifth port; a pipe that drops its write pipe a third.
             ("CCV_DONE_SLOTS", "value", 8, "CCV_DONE_SLOTS"),
             ("CCV_PRF_GPR_WRITE_PORTS", "value", 3, "CCV_PRF_GPR_WRITE_PORTS"),
             ("pipe:lane_fp:done_class", "pipe", "fp", "CCV_DONE_SLOTS"),
             ("pipe:r_collective:done_class", "pipe", "rcu", "CCV_DONE_SLOTS"),
             ("pipe:r_collective:gpr_write", "pipe", "collective", "CCV_PRF_GPR_WRITE_PORTS"),
             ("pipe:load:gpr_write", "pipe", None, "CCV_PRF_GPR_WRITE_PORTS"),
             ("pipe:sfu:issues", "pipe", "CCV_SECTIONS // CCV_P_FOOT_MIN_ADDR", "CCV_DONE_SLOTS"),
             # TI-1: imm carries predicate logic's two renamed sources.
             ("CCV_P_W_IMM", "value", 12, "CCV_P_W_IMM"),
             ("CCV_RT_ABUT", "value", 4, "CCV_LAT_HOP"),
             # AR 362 (1): a way must fit in a page, or ccv_miu_dcu_req's
             # set-index lead is no longer page offset: more sets, or a
             # smaller page, is refused; the lead's width follows the sets.
             ("CCV_DCU_SETS", "value", 1024, "CCV_DCU_SETS"),
             ("CCV_L_PAGE_SHIFT", "value", 15, "CCV_DCU_SETS"),
             ("CCV_DCU_SETS", "value", 256, "CCV_W_DCU_SET"),
             # AR 364: the banks are the set index's low bits, so no more
             # banks than sets, and both powers of two.
             ("CCV_DCU_BANKS", "value", 1024, "CCV_DCU_BANKS"),
             ("CCV_DCU_BANKS", "value", 6, "CCV_DCU_BANKS"),
             ("CCV_DCU_SETS", "value", 384, "CCV_DCU_BANKS"),
             ("CCV_P_PHYS_ZERO", "value", 191, "CCV_P_PHYS_ZERO"),
             ("CCV_P_PRED_REGS", "value", 64, "CCV_P_W_PHYS_PRED"),
             # A-70: an epoch that can wrap within one flight is refused,
             # and more checkpoints widen it.
             ("CCV_P_W_FETCH_EPOCH", "value", 2, "CCV_P_W_FETCH_EPOCH"),
             ("CCV_P_BR_CKPTS", "value", 7, "CCV_P_W_FETCH_EPOCH"),
             # TI-8: a bypass no faster than the register file is refused,
             # and the bypass select's age field follows CCV_LAT_LANE.
             # Equal to CCV_LAT_LANE, whatever it is (7 since RA's rev 95; 8 from the interface
             # flops' bases, AR's rev 287).
             ("CCV_LAT_LANE_BYP", "value",
              next(p["value"] for p in d["params"] if p["name"] == "CCV_LAT_LANE"),
              "CCV_LAT_LANE_BYP"),
             ("CCV_P_W_LANE_BYP_AGE", "value", 1, "CCV_P_W_LANE_BYP_AGE"),
             ("CCV_LAT_LANE", "derive",
              "CCV_LAT_LANE_BASE + link_n('rcu_lane_opz')", "CCV_LAT_LANE")]
    # A boundary flop's cycle is a crossing's (bnd_rx; AR's revs 300, 301).
    cases += [("bnd_rx:lane_rcu_res", "bnd", 1, "CCV_LAT_LANE"),
              ("bnd_rx:lane_rcu_res", "bnd", 1, "CCV_LAT_SFU"),
              ("bnd_rx:rcu_lane_ops", "bnd", 1, "CCV_LAT_LANE"),
              # Zero-cycle since RA-43 (AR's rev 329): its flop put back is
              # a cycle on the crossing (RA-41's control was the reverse).
              ("bnd_rx:ooe_rcu_issue", "bnd", 1, "CCV_LAT_L1_CMPL"),
              ("bnd_rx:ooe_rcu_issue", "bnd", 1, "CCV_LAT_RCU_KILL_DRAIN"),
              ("bnd_rx:miu_rcu_data", "bnd", 0, "CCV_LAT_L1_WAKE"),
              ("bnd_rx:dcu_miu_rsp", "bnd", 1, "CCV_LAT_L1_HIT"),
              ("bnd_rx:miu_ooe_cmpl", "bnd", 1, "CCV_LAT_L1_CMPL"),
              # AR 353: the no-hit's crossing is in its latency, and a no-hit
              # that lands with the wake is refused by its require.
              ("bnd_rx:miu_ooe_cmpl_hint", "bnd", 1, "CCV_LAT_L1_NOHIT"),
              ("CCV_LAT_MIU_NOHIT_A2", "value", 6, "CCV_LAT_L1_NOHIT"),
              # Counted in the parameter as well, the issue flop is taken
              # twice (AR's rev 301): refused. Since RA-43 the end is
              # zero-cycle, so the flop is put back for the case first
              # (extra), or the control would have nothing to count.
              ("CCV_LAT_RCU_ADDR", "derive",
               "CCV_LAT_RCU_ADDR_BASE + bnd_rx('ooe_rcu_issue')", "CCV_LAT_RCU_ADDR",
               {"bnd_rx:ooe_rcu_issue": 1})]
    # MA-67's late-answer bounds (AR 499-501, MA rev 423): a set's parked
    # answers within its ways, the fill answer's credit inside
    # CCV_P_TIMEOUT_N, the probe read inside CCV_P_TIMEOUT_MEM, and a stage
    # on the level's link moving every bound (AR 499 (2a)).
    cases += [("CCV_DCU_READ_TO_SLOT", "value", 13, "CCV_DCU_PARK_INFLIGHT"),
              ("CCV_DCU_PARK_INFLIGHT", "value", 6, "CCV_DCU_PARK_INFLIGHT"),
              ("CCV_DCU_PARK_W_FILL", "value", 9, "CCV_DCU_PARK_W_FILL"),
              ("CCV_P_TIMEOUT_N", "value", 28, "CCV_DCU_FILL_ANSWER_BOUND"),
              ("CCV_P_TIMEOUT_MEM", "value", 270, "CCV_LAT_MLC_WBACK"),
              ("link_n('dcu_miu_rsp')", "links", 1, "CCV_LAT_SLOT_GUAR")]
    missed = []
    for name, key, v, who, *extra in cases:
        m, lk = copy.deepcopy(d), dict(links)
        for e in extra:
            lk.update(e)
        if key == "links":
            lk[name[len("link_n('"):-2]] = v
        if key == "bnd":
            lk[name] = v
        if key == "pipe":
            _, pn, attr = name.split(":")
            hit = [q for q in m["pipes"]["list"] if q["name"] == pn]
            if not hit:
                missed.append("%s: no pipe %s to mutate" % (name, pn))
            for q in hit:
                q[attr] = v
        for p in m["params"]:
            if p["name"] == name:
                p[key] = v
        if not any(b.split()[0].rstrip(":") == who for b in check_derived(m, lk)):
            missed.append("%s %s = %s not caught at %s" % (name, key, v, who))
    # AR's rev 301 (2): with the issue flop counted once, on the crossing,
    # the L1 latencies are 17 and 19 at the defaults and 13 and 15 under
    # PF-47 (CCV_LAT_RCU_ADDR_BASE 1); counted twice, 18 and 20.
    def l1(base=None, addr_derive=None, lk=links):
        m = copy.deepcopy(d)
        for p in m["params"]:
            if base is not None and p["name"] == "CCV_LAT_RCU_ADDR_BASE":
                p["value"] = base
            if addr_derive and p["name"] == "CCV_LAT_RCU_ADDR":
                p["derive"] = addr_derive
        for _ in range(len(m["params"])):
            vals = {p["name"]: p["value"] for p in m["params"]}
            moved = False
            for p in m["params"]:
                if "derive" in p:
                    w = evaluate(p["derive"], vals, lk, m.get("pipes"))
                    if w != p["value"]:
                        p["value"] = vals[p["name"]] = w
                        moved = True
            if not moved:
                break
        l1.nohit = vals["CCV_LAT_L1_NOHIT"]
        return vals["CCV_LAT_L1_WAKE"], vals["CCV_LAT_L1_CMPL"]
    # RA-43 (AR's rev 329): with the issue's end at RCU zero-cycle, 17 and
    # 18 at base 5 (13 and 14 at PF-47's base 1, the default since AR 352). AR's rev 301's three still hold with that end
    # flopped, which is how they are run now.
    flop = dict(links, **{"bnd_rx:ooe_rcu_issue": 1})
    # AR 368 (OA 426): the completion lands CCV_LAT_L1_ECC after the data,
    # so each pinned completion below moves by it, and only by it.
    ecc = next(p["value"] for p in d["params"] if p["name"] == "CCV_LAT_L1_ECC")
    # DA rev 128 (MA-26): the pinned figures were taken at an L1 hit base of
    # 7; the wake and the completion each move by the base's change, and
    # only by it (8 with way prediction, 9 without).
    dh = next(p["value"] for p in d["params"] if p["name"] == "CCV_LAT_L1_HIT_BASE") - 7
    if links.get("bnd_rx:ooe_rcu_issue") == 0 and not any(
            v for k, v in links.items() if not k.startswith("bnd_rx:")):
        for got, want, what in (
                (l1(base=5), (17 + dh, 18 + dh + ecc), "base 5, the issue's end zero-cycle (RA-43)"),
                (l1(base=5, lk=flop), (17 + dh, 19 + dh + ecc), "base 5, the issue's end flopped"),
                (l1(base=1), (13 + dh, 14 + dh + ecc), "PF-47 (CCV_LAT_RCU_ADDR_BASE 1), zero-cycle"),
                (l1(base=1, lk=flop), (13 + dh, 15 + dh + ecc), "PF-47 (CCV_LAT_RCU_ADDR_BASE 1), flopped"),
                (l1(base=5, addr_derive="CCV_LAT_RCU_ADDR_BASE + bnd_rx('ooe_rcu_issue')", lk=flop),
                 (18 + dh, 20 + dh + ecc), "base 5, the issue flop counted twice (the control)")):
            if got != want:
                missed.append("L1_WAKE/L1_CMPL at %s: %s, want %s (AR's revs 301, 329; AR 368; MA-26)"
                              % (what, got, want))
        # AR 353: the no-hit moves with the address, OA 410's I+13 at base 5
        # and 9 at PF-47's base 1, and it never lands with the wake.
        for base, want in ((5, 13), (1, 9)):
            l1(base=base)
            if l1.nohit != want:
                missed.append("L1_NOHIT at base %d: %s, want %s (AR 353)" % (base, l1.nohit, want))
    if missed:
        sys.stderr.write("".join("%s\n" % x for x in missed))
        return 1
    print("  derived parameters: %d mutation(s), each refused by name"
          % len(cases))
    return 0


def settle(d):
    """Rewrite every derived value from its inputs, to a fixed point, and save
    the source. Only for a scratch copy of the tree that runs a different
    params/links.json (tools/check-links.sh): the design's own file is never
    settled by a tool, so a floorplan change reaches it as a reviewed diff."""
    links = link_stages()
    for _ in range(len(d["params"])):
        values = {p["name"]: p["value"] for p in d["params"]}
        changed = []
        for p in d["params"]:
            if "derive" in p:
                want = evaluate(p["derive"], values, links, d.get("pipes"))
                if want != p["value"]:
                    changed.append("%s %d -> %d" % (p["name"], p["value"], want))
                    p["value"] = values[p["name"]] = want
        if not changed:
            break
        for c in changed:
            print("  settled %s" % c)
    with open(SRC, "w") as f:
        json.dump(d, f, indent=2)
        f.write("\n")
    return 0


def main():
    check = "--check" in sys.argv
    with open(SRC) as f:
        d = json.load(f)
    if "--selftest" in sys.argv:
        return selftest(d)
    if "--settle" in sys.argv:
        return settle(d)

    names = [p["name"] for p in d["params"]]
    if len(set(names)) != len(names):
        sys.stderr.write("duplicate parameter names\n")
        return 1
    for p in d["params"]:
        if not p["name"].startswith("CCV_"):
            sys.stderr.write("%s: parameter names must start with CCV_\n"
                             % p["name"])
            return 1
        if p["status"] not in STATUS_NOTE:
            sys.stderr.write("%s: unknown status %r\n" % (p["name"], p["status"]))
            return 1
        if p["status"] in ("provisional", "tunable") and not p.get("decided_at"):
            sys.stderr.write("%s: provisional parameters must say which stage "
                             "decides them\n" % p["name"])
            return 1
        # The churn rating is what a skeleton author reads to decide whether
        # it is safe to pattern-match on a field or only to carry it. An
        # unrated preliminary parameter is the one that gets treated as
        # settled, so it is rejected rather than defaulted.
        if p["status"] == "preliminary":
            if p.get("churn") not in ("low", "med", "high"):
                sys.stderr.write("%s: preliminary parameters need churn "
                                 "low|med|high\n" % p["name"])
                return 1
            if not p.get("decided_at"):
                sys.stderr.write("%s: preliminary parameters must say who "
                                 "decides the encoding\n" % p["name"])
                return 1

    bad = check_derived(d)
    if bad:
        sys.stderr.write("".join("%s\n" % b for b in bad))
        return 1
    for p in d["params"]:  # the relation travels into both languages
        for k, what in (("derive", "Derived: = "), ("require", "Requires: ")):
            if k in p:
                p["doc"] = "%s  %s%s." % (p["doc"], what, p[k])

    targets = [
        (os.path.join(ROOT, "sim", "generated", "ccv_params.h"), gen_cpp(d)),
        (os.path.join(ROOT, "rtl", "generated", "ccv_params_pkg.sv"), gen_sv(d)),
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
    stale += genout.sync("gen-params", [p for p, _ in targets], check)
    if check:
        if stale:
            sys.stderr.write("generated parameter files are stale: %s\n"
                             "  run tools/gen-params.py\n" % ", ".join(stale))
            return 1
        print("  parameter definitions up to date (%d parameters)"
              % len(d["params"]))
        return 0
    print("  generated parameter definitions from params/ccv_params.json "
          "(%d parameters)" % len(d["params"]))
    return 0


if __name__ == "__main__":
    sys.exit(main())
