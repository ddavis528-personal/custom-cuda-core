#!/usr/bin/env python3
"""Generate the opcode table, C++ and SystemVerilog, from params/ops.json
(RI-21 (4)).

    tools/gen-ops.py               write sim/generated/ccv_ops.h and
                                   rtl/generated/ccv_ops_pkg.sv
    tools/gen-ops.py --check       fail if either is stale; write nothing
    tools/gen-ops.py --selftest    the source's negative controls: each
                                   mutation (a duplicated key, a row inserted,
                                   removed or swapped, an unknown field ...)
                                   must be refused, and an append accepted
    tools/gen-ops.py --crosscheck  compile a C++ probe against the generated
                                   table (through sim/skel/stub.h) and a
                                   Verilator probe against ccv_op_attr, and
                                   compare every opcode's attributes field by
                                   field, so the two languages cannot drift

The skeleton's kOps[] was a hand table in sim/skel/stub.h, and an RTL decode
would have been a second hand copy of it. Both are generated here from one
source, whose rows are append-only: an opcode is its row's position + 1, so a
row inserted or removed would renumber every opcode after it. `pinned` in the
source holds every row's key in order, and a row whose key is not at its
position there is refused.

stub.h keeps struct OpInfo, its enums and the helpers (schedAttrOf,
immKindOf); ccv_ops.h is included where the table stood. ccv_op_attr()
encodes what an RTL decode reads per opcode, sched_attr and imm_kind among
them, computed here as stub.h computes them; --crosscheck holds the two to
each other through the compiled C++ and the elaborated SV.

Encodings (TI-855): a row stands for the TableGen record of its name, or the
records its `isa` lists, in the pinned compiler's CCV.json. From each record
this derives the size, the format (its Format* class), the fixed bits as a
mask and value, and each operand field as the mask of the word bits that hold
it (its bits in ascending order, so a parallel extract gives the field). An
srd row adds its selector to the fixed bits. Two rows whose patterns can match
one word are refused. ccv_ops.h's kOpEnc[] and ccv_ops_pkg's ccv_op_enc() and
ccv_op_of() carry them; the DEC stub decodes every word ccv-sim ran with them.
"""
import copy
import json
import os
import re
import shutil
import subprocess
import sys
import textwrap
import genout

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "params", "ops.json")
PARAMS = os.path.join(ROOT, "params", "ccv_params.json")
STUB = os.path.join(ROOT, "sim", "skel", "stub.h")
OUT_H = os.path.join(ROOT, "sim", "generated", "ccv_ops.h")
OUT_SV = os.path.join(ROOT, "rtl", "generated", "ccv_ops_pkg.sv")

# struct OpInfo's fields, in declaration order (sim/skel/stub.h): the ones
# with no default, then the defaulted ones with their defaults.
REQUIRED = ["name", "cls", "nsrc", "gdst", "pread", "pwrite", "guard", "pdata",
            "base_src", "index_src", "data_src", "disp_imm", "scale_imm",
            "alu_imm", "imm_slot"]
DEFAULTS = [("srd_sel", -1), ("or_lane", False), ("cross", False), ("byp", -1),
            ("slot_imm", -1), ("pxfer", False), ("local", False),
            ("old_dst_use", False), ("unread_fields", False), ("chw", 0),
            ("ret", False), ("shared", False), ("release", False),
            ("slots", "kSlotsOne"), ("fet_kind", "kFetNone")]
FIELDS = REQUIRED + [f for f, _ in DEFAULTS]
DEFAULT = dict(DEFAULTS)
BOOLS = {"gdst", "pread", "pwrite", "guard", "pdata", "or_lane", "cross",
         "pxfer", "local", "old_dst_use", "unread_fields", "ret", "shared", "release"}
INT8 = {"base_src", "index_src", "data_src", "disp_imm", "scale_imm",
        "alu_imm", "imm_slot", "srd_sel", "slot_imm"}
ROW_EXTRA = {"note", "isa", "operand_ranges"}
TOP = {"doc", "pinned", "ops"}
# The pinned compiler's TableGen records (tools/compiler.lock): each row's
# encoding is derived from them (TI-855), never typed in.
CCV_JSON = os.path.join("build", "generated", "CCV.json")
W_INSN = 48  # the longest instruction, in bits (format F48)

BANNER = """GENERATED FILE -- DO NOT EDIT.

Produced by tools/gen-ops.py from params/ops.json (RI-21 (4)).
Edit the source and regenerate; tools/verify.sh fails if this file is stale."""

# ccv_op_attr()'s struct, MSB first: (field, width or the width's name).
ATTR = [("cls", "W_CLS"), ("nsrc", 3), ("gdst", 1), ("pread", 1), ("pwrite", 1),
        ("guard", 1), ("pdata", 1), ("cross_lane", 1), ("pxfer", 1), ("ret", 1),
        ("chw", 2), ("shared", 1), ("slots", 2), ("fet_kind", 3),
        ("sched_attr", "W_SCHED_ATTR"),
        ("imm_kind", "W_IMM_KIND")]


class Refused(Exception):
    pass


# ---- what the source is read against -----------------------------------------

def stub_enums():
    """Every enumerator stub.h gives a value or an order, by name: UopClass's
    in order, and each `kName = N` of its anonymous enums."""
    text = open(STUB).read()
    m = re.search(r"enum UopClass : uint8_t \{([^}]*)\}", text)
    if not m:
        raise Refused("sim/skel/stub.h: no enum UopClass")
    classes = [c.strip() for c in m.group(1).split(",") if c.strip()]
    vals = {c: i for i, c in enumerate(classes)}
    for k, v in re.findall(r"\b(k[A-Z]\w*) = (\d+)\b", text):
        vals.setdefault(k, int(v))
    return classes, vals


def params():
    d = json.load(open(PARAMS))
    return {p["name"]: p["value"] for p in d["params"]}


def key(r):
    """A row's key: its name, and an srd selector's number (SRD is four
    opcodes, one per selector)."""
    sel = r.get("srd_sel", -1)
    return r["name"] + ("_SEL%d" % sel if isinstance(sel, int) and sel >= 0 else "")


def validate(d, classes, E, P):
    """Refuse a source that breaks a rule; return the rows, defaults filled."""
    for k in d:
        if k not in TOP:
            raise Refused("params/ops.json: unknown top-level key %r" % k)
    for k in TOP:
        if k not in d:
            raise Refused("params/ops.json: no %r" % k)
    rows = []
    for i, r in enumerate(d["ops"]):
        where = "params/ops.json row %d (opcode %d, %s)" % (i, i + 1, r.get("name"))
        for f in r:
            if f not in FIELDS and f not in ROW_EXTRA:
                raise Refused("%s: unknown field %r" % (where, f))
        for f in REQUIRED:
            if f not in r:
                raise Refused("%s: no %r, which struct OpInfo does not default" % (where, f))
        for f, dv in DEFAULTS:
            if f in r and r[f] == dv and type(r[f]) is type(dv):
                raise Refused("%s: %s spells out its default (%r): omit it" % (where, f, dv))
        x = dict(DEFAULT, **r)
        if not isinstance(x["name"], str) or not re.fullmatch(r"[A-Z][A-Z0-9_]*", x["name"]):
            raise Refused("%s: name must be upper-case letters, digits and _" % where)
        if x["cls"] not in classes:
            raise Refused("%s: cls %r is not a UopClass" % (where, x["cls"]))
        for f in BOOLS:
            if not isinstance(x[f], bool):
                raise Refused("%s: %s must be true or false" % (where, f))
        for f in INT8:
            if isinstance(x[f], bool) or not isinstance(x[f], int) or not -1 <= x[f] <= 127:
                raise Refused("%s: %s must be an integer, -1 for none" % (where, f))
        if isinstance(x["nsrc"], bool) or x["nsrc"] not in range(5):
            raise Refused("%s: nsrc must be 0 to 4" % where)
        if isinstance(x["chw"], bool) or x["chw"] not in (0, 1, 2):
            raise Refused("%s: chw must be 0, 1 or 2" % where)
        b = x["byp"]
        if isinstance(b, str):
            if not b.startswith("kByp") or b not in E:
                raise Refused("%s: byp %r is not a bypass group" % (where, b))
        elif isinstance(b, bool) or not isinstance(b, int) or b != -1:
            raise Refused("%s: byp must be a kByp* name" % where)
        # slots and fet_kind (FA-5, TI-836): enumerators of stub.h's kSlots*
        # and kFet*. MASK_POP needs a mask (chwidth.multi's, a predicate
        # transfer's); TWO_IF_GUARDED only on a guarded barrier arrive (TI-839).
        for f, pre in (("slots", "kSlots"), ("fet_kind", "kFet")):
            if not isinstance(x[f], str) or not x[f].startswith(pre) or x[f] not in E:
                raise Refused("%s: %s %r is not a %s* name" % (where, f, x[f], pre))
        if x["slots"] == "kSlotsMaskPop" and not (x["chw"] == 2 or x["pxfer"]):
            raise Refused("%s: slots MASK_POP needs a mask; %s has none" % (where, x["name"]))
        if x["slots"] == "kSlotsTwoIfGuarded" and not (x["cls"] == "kBarArrive" and x["guard"]):
            raise Refused("%s: slots TWO_IF_GUARDED is a guarded arrive's; %s is not one"
                          % (where, x["name"]))
        # A release fence rides only on a barrier arrive (AR-505, MA-68).
        if x["release"] and x["cls"] != "kBarArrive":
            raise Refused("%s: release is a barrier arrive's fence; %s is not one" % (where, x["cls"]))
        rows.append(x)
    keys = [key(x) for x in rows]
    seen = {}
    for i, k in enumerate(keys):
        if k in seen:
            raise Refused("params/ops.json: rows %d and %d share the key %s"
                          % (seen[k], i, k))
        seen[k] = i
    pinned = d["pinned"]
    if len(set(pinned)) != len(pinned):
        raise Refused("params/ops.json: pinned repeats a key")
    for i in range(max(len(keys), len(pinned))):
        k = keys[i] if i < len(keys) else None
        p = pinned[i] if i < len(pinned) else None
        if k == p:
            continue
        if k is None:
            raise Refused("params/ops.json: %s (opcode %d) is pinned but has no row: "
                          "a row is never removed" % (p, i + 1))
        if p is None:
            raise Refused("params/ops.json: row %d (%s) is not pinned: append its key "
                          "to pinned with it" % (i, k))
        if p not in keys:
            raise Refused("params/ops.json: pinned %s (opcode %d) has no row: a row "
                          "is never removed" % (p, i + 1))
        # Inserted: this row's key is new, or the next row is the one pinned
        # here and this one is not pinned next (that is a swap).
        if k not in pinned or (i + 1 < len(keys) and keys[i + 1] == p and
                               (i + 1 >= len(pinned) or pinned[i + 1] != k)):
            raise Refused("params/ops.json: row %d (%s) is inserted before pinned %s "
                          "(opcode %d): rows are appended, never inserted" % (i, k, p, i + 1))
        raise Refused("params/ops.json: row %d is %s, pinned %s (opcode %d): rows "
                      "never move" % (i, k, p, i + 1))
    if len(rows) + 1 >= P["CCV_OP_PRF_COPY"]:
        raise Refused("params/ops.json: %d opcodes reach CCV_OP_PRF_COPY" % len(rows))
    for x in rows:
        if sched_attr(x, E) >> P["CCV_P_W_SCHED_ATTR"]:
            raise Refused("%s: sched_attr overflows CCV_P_W_SCHED_ATTR" % key(x))
    return rows


# ---- encodings, from the pinned compiler's TableGen records (TI-855) ---------

def snapshot_dir():
    out = subprocess.run([os.path.join(ROOT, "tools", "fetch-compiler.sh")],
                         capture_output=True, text=True)
    if out.returncode != 0:
        raise Refused("gen-ops: " + (out.stderr.strip() or "fetch-compiler failed"))
    return os.path.join(ROOT, out.stdout.strip())


def isa_db():
    path = os.path.join(snapshot_dir(), CCV_JSON)
    if not os.path.exists(path):
        raise Refused("gen-ops: the compiler snapshot has no %s" % CCV_JSON)
    return json.load(open(path))


def record_enc(db, rec, where, opnds=True):
    v = db.get(rec)
    if not isinstance(v, dict) or "CCVInst" not in v.get("!superclasses", []):
        raise Refused("%s: isa %s is not an instruction record in the pinned "
                      "compiler's CCV.json" % (where, rec))
    if v.get("isPseudo"):
        raise Refused("%s: isa %s is a pseudo-instruction, which has no encoding" % (where, rec))
    bits, size = v["Inst"], v["Size"]
    if len(bits) != 8 * size or len(bits) > W_INSN:
        raise Refused("%s: isa %s has %d bits for Size %d" % (where, rec, len(bits), size))
    fmt = [c for c in v["!superclasses"] if c.startswith("Format")]
    if len(fmt) != 1:
        raise Refused("%s: isa %s has formats %s, not one" % (where, rec, fmt or "none"))
    mask = value = 0
    fields, order = {}, []
    for pos, b in enumerate(bits):
        if b in (0, 1):
            mask |= 1 << pos
            value |= b << pos
        elif isinstance(b, dict) and b.get("kind") == "varbit":
            var = b["var"]
            if var not in fields:
                fields[var] = []
                order.append(var)
            fields[var].append((pos, b["index"]))
        else:
            raise Refused("%s: isa %s bit %d is %r, neither fixed nor a field bit"
                          % (where, rec, pos, b))
    fm = []
    for var in order:
        idx = [i for _, i in fields[var]]
        if idx != list(range(len(idx))):
            raise Refused("%s: isa %s's field %s is not bits 0 up in ascending "
                          "position (%s)" % (where, rec, var, idx))
        fm.append((var, sum(1 << p for p, _ in fields[var])))
    return {"rec": rec, "bytes": size, "format": fmt[0], "mask": mask, "value": value,
            "fields": fm, "opnds": operands(v, rec, where, [x for x, _ in fm]) if opnds else []}


# An operand's kind, by its TableGen operand type (EI-10 (1)): the C++ names
# kOpnd*, in this order. Signed: simm*, brtarget* and calltarget*.
OPND_KINDS = ["Gpr", "Pred", "Pqual", "Psrc", "Pmask4", "Imm", "BrTarget", "CallTarget", "SrdSel"]


def opnd_kind(t):
    for pat, k, sign in ((r"GPR(16)?$", "Gpr", False), (r"PR$", "Pred", False),
                         (r"pqual$", "Pqual", False), (r"psrc$", "Psrc", False),
                         (r"pmask4$", "Pmask4", False), (r"simm\d+$", "Imm", True),
                         (r"uimm\d+$", "Imm", False), (r"brtarget\d+$", "BrTarget", True),
                         (r"calltarget\d+$", "CallTarget", True), (r"srdsel$", "SrdSel", False)):
        if re.match(pat, t):
            return k, sign
    return None, None


def operands(v, rec, where, fields):
    """A record's operands in its operand order, outs then ins (EI-10 (1)):
    name, the encoding field that holds it (a tied input's is its tie's,
    "$rd = $rd_in"), kind, written or read, and signed."""
    ties = {}
    for c in (v.get("Constraints") or "").split(","):
        m = re.match(r"\s*\$(\w+)\s*=\s*\$(\w+)\s*$", c)
        if m:
            ties[m.group(2)] = m.group(1)
        elif c.strip() and not c.strip().startswith("@earlyclobber"):
            raise Refused("%s: isa %s has a constraint %r gen-ops does not read" % (where, rec, c))
    out = []
    for lst, w in (("OutOperandList", True), ("InOperandList", False)):
        for t, n in v[lst]["args"]:
            k, sign = opnd_kind(t["def"])
            if k is None:
                raise Refused("%s: isa %s's operand %s is a %s, a type gen-ops has no kind for"
                              % (where, rec, n, t["def"]))
            f = ties.get(n, n)
            if f not in fields:
                raise Refused("%s: isa %s's operand %s sits in no encoding field" % (where, rec, n))
            out.append({"name": n, "field": f, "kind": k, "out": w, "sign": sign, "tied": n in ties})
    return out


def pext(word, mask):
    out, k = 0, 0
    for p in range(W_INSN):
        if mask >> p & 1:
            out |= (word >> p & 1) << k
            k += 1
    return out


def pdep(val, mask):
    out, k = 0, 0
    for p in range(W_INSN):
        if mask >> p & 1:
            out |= (val >> k & 1) << p
            k += 1
    return out


# FET's predecode reads a word's opcode as the fixed bits a row has within
# bits [10:0], every 4- and 6-byte format's opcode field (a 2-byte form's
# fixed bits all lie there): its slot count is the matched row's, whatever
# the word's other fixed bits (FA rev 96, EI-16; DEC D11 (9), FET F15 (23)).
# Rows whose predecode patterns can match one word must agree on slots, or
# the count is not FET's alone, and are refused.
PREDECODE_BITS = 0x7ff


def encodings(rows, db):
    """A row's encodings, one per record it stands for, in row order; refuse
    two whose patterns can match one word."""
    encs = []
    for i, x in enumerate(rows):
        where = "params/ops.json row %d (opcode %d, %s)" % (i, i + 1, key(x))
        recs = x.get("isa", [x["name"]])
        if (not isinstance(recs, list) or not recs or
                not all(isinstance(r, str) for r in recs) or len(set(recs)) != len(recs)):
            raise Refused("%s: isa must be a list of distinct TableGen record names" % where)
        if recs == [x["name"]] and "isa" in x:
            raise Refused("%s: isa spells out its default ([name]): omit it" % where)
        for rec in recs:
            e = dict(record_enc(db, rec, where), opcode=i + 1, key=key(x),
                     slots=x.get("slots", "kSlotsOne"), fet_kind=x.get("fet_kind", "kFetNone"))
            if x["srd_sel"] >= 0:
                sel = [m for v, m in e["fields"] if v == "sel"]
                if len(sel) != 1:
                    raise Refused("%s: an srd row's record %s has no sel field" % (where, rec))
                e["mask"] |= sel[0]
                e["value"] |= pdep(x["srd_sel"], sel[0])
            e["ranges"] = ranges(x, e, where)
            # The field a kSlotsMaskPop row's count is the popcount of, as
            # slotsOfWord reads it: chwidth's regmask, else its pmask4 operand.
            pop = 0
            if e["slots"] == "kSlotsMaskPop":
                if x.get("chw") == 2:
                    pop = sum(m for v, m in e["fields"] if v == "regmask")
                else:
                    pf = [o["field"] for o in e["opnds"] if o["kind"] == "Pmask4"]
                    pop = sum(m for v, m in e["fields"] if v in pf)
                if not pop:
                    raise Refused("%s: a kSlotsMaskPop row's record %s has no mask field to "
                                  "count (regmask or a pmask4 operand)" % (where, rec))
            e["pop"] = pop
            encs.append(e)
    for a in range(len(encs)):
        for b in range(a + 1, len(encs)):
            p, q = encs[a], encs[b]
            if overlap(p, q):
                raise Refused("params/ops.json: %s (%s) and %s (%s) encode alike: one word "
                              "matches both" % (p["key"], p["rec"], q["key"], q["rec"]))
            c = p["mask"] & q["mask"] & PREDECODE_BITS
            pre = lambda e: (e["slots"], e["fet_kind"], e["pop"])
            if pre(p) != pre(q) and (p["value"] & c) == (q["value"] & c):
                raise Refused("params/ops.json: %s (%s; slots, fet_kind, popcount field %s) and "
                              "%s (%s; %s) share a predecode opcode (bits [10:0]) but not what "
                              "FET's predecode reads: it would depend on bits it does not read "
                              "(EI-16; FET F15 (24), DEC D12 (21))"
                              % (p["key"], p["rec"], pre(p), q["key"], q["rec"], pre(q)))
    return encs


def ranges(x, e, where):
    """A row's operand_ranges (TI-861; EI's draft, D12 (4)) against one of its
    records: {"<field>" or "<field>[hi:lo]": {"allocated": [[lo, hi], ...],
    "cite": {doc, quote, value} or a list of them}}. The field is one of the
    record's, the slice inside it, the intervals ascending, disjoint and
    inside the slice's width, and an srd row's selector inside them.
    tools/check-isa-params.py holds each cite to the ISA (ISA-4)."""
    out = []
    rr = x.get("operand_ranges", {})
    if not isinstance(rr, dict) or (not rr and "operand_ranges" in x):
        raise Refused("%s: operand_ranges must be a non-empty object" % where)
    widths = {v: bin(m).count("1") for v, m in e["fields"]}
    for k in sorted(rr):
        m = re.fullmatch(r"([a-z][a-z0-9_]*)(?:\[(\d+):(\d+)\])?", k)
        if not m or m.group(1) not in widths:
            raise Refused("%s: operand_ranges key %r names no field of %s (%s)"
                          % (where, k, e["rec"], ", ".join(widths)))
        f, w = m.group(1), widths[m.group(1)]
        hi, lo = (int(m.group(2)), int(m.group(3))) if m.group(2) else (w - 1, 0)
        if not w > hi >= lo:
            raise Refused("%s: operand_ranges %s is outside %s's %d bits" % (where, k, f, w))
        ent = rr[k]
        if not isinstance(ent, dict) or set(ent) != {"allocated", "cite"}:
            raise Refused("%s: operand_ranges %s needs exactly allocated and cite" % (where, k))
        cites = ent["cite"] if isinstance(ent["cite"], list) else [ent["cite"]]
        if not cites or not all(isinstance(c, dict) and {"doc", "quote"} <= set(c) <= {"doc", "quote", "value"}
                                for c in cites) or not any("value" in c for c in cites):
            raise Refused("%s: operand_ranges %s: cite is {doc, quote, value} or a list of "
                          "{doc, quote[, value]}, one at least with a value" % (where, k))
        al, top = ent["allocated"], -1
        if not isinstance(al, list) or not al:
            raise Refused("%s: operand_ranges %s: allocated is a list of [lo, hi]" % (where, k))
        for iv in al:
            if (not isinstance(iv, list) or len(iv) != 2 or not all(type(b) is int for b in iv)
                    or not top < iv[0] <= iv[1] < 1 << (hi - lo + 1)):
                raise Refused("%s: operand_ranges %s: %r is not an ascending, disjoint [lo, hi] "
                              "inside %d bits" % (where, k, iv, hi - lo + 1))
            top = iv[1]
        if f == "sel" and x["srd_sel"] >= 0 and not any(a <= x["srd_sel"] >> lo & ((1 << (hi - lo + 1)) - 1) <= b
                                                         for a, b in al):
            raise Refused("%s: srd_sel %d is outside its own operand_ranges %s" % (where, x["srd_sel"], k))
        out.append((f, hi, lo, al))
    return out


def overlap(p, q):
    low = (1 << (8 * min(p["bytes"], q["bytes"]))) - 1
    both = p["mask"] & q["mask"] & low
    return (p["value"] ^ q["value"]) & both == 0


def unclaimed(db, encs):
    """The pinned compiler's instruction records no row stands for (FA
    re:TI-858, D12 (10)): what DEC must read as no row of the table, so a word
    that matches one is told from noise, and none an oracle records may match
    one. A record that encodes alike a row's (an assembler alias such as
    ADD_W16, whose width is register state, not encoding) is the row's word,
    not unclaimed, and is left out: (unclaimed, aliases), each sorted."""
    claimed = {e["rec"] for e in encs}
    un, alias = [], []
    for rec in sorted(db):
        v = db[rec]
        if (not isinstance(v, dict) or "CCVInst" not in v.get("!superclasses", []) or
                v.get("isPseudo") or rec in claimed):
            continue
        u = record_enc(db, rec, "CCV.json's unclaimed record %s" % rec, opnds=False)
        (alias if any(overlap(u, e) for e in encs) else un).append(u)
    return un, alias


# ---- stub.h's derivations, mirrored (--crosscheck holds them equal) ----------

def byp_group(x, E):
    if x["byp"] != -1:
        return E[x["byp"]]
    if x["cross"]:
        return E["kBypCollective"]
    if x["cls"] in ("kLoad", "kStore", "kAtomic"):
        return E["kBypAddr"]
    if x["cls"] == "kPredLogic":
        return E["kBypPred"]
    return E["kBypInt"]


def exec_rcu(x):
    return x["cls"] in ("kPredLogic", "kBranch", "kImm", "kTimedWait", "kMonWait") or x["cross"]


def sched_attr(x, E):
    """schedAttrOf() in sim/skel/stub.h."""
    c = x["cls"]
    # An arrive that is also a CTA-scope release fence (AR-505, MA-68
    # option A): rs_miu, mem_kind fence, not the control class, completion.
    # stub.h's CCV_BAR_RELEASE=0 drops it; this table is the default's.
    rel = x["release"]
    mem = c in ("kLoad", "kStore", "kFence", "kAtomic") or rel
    memk = (E["kMemKStore"] if c == "kStore" else E["kMemKFence"] if c == "kFence" or rel
            else E["kMemKAtomic"] if c == "kAtomic" else E["kMemKLoad"])
    ctl = c in ("kExit", "kBarArrive", "kBarWait") and not rel
    ser = (E["kSerExit"] if c == "kExit" else E["kSerBarrier"] if c == "kBarWait"
           else E["kSerArrive"] if c == "kBarArrive" else E["kSerNop"] if c == "kNop"
           else E["kSerTimedWait"] if c == "kTimedWait" else E["kSerMonWait"] if c == "kMonWait"
           else E["kSerChwidth"] if x["chw"] else E["kSerNone"])
    lat = (E["kLatRcu"] if c == "kNop" else E["kLatL1"] if c == "kLoad"
           else E["kLatCompletion"] if c in ("kStore", "kFence", "kAtomic") or rel
           else E["kLatCollective"] if x["cross"]
           else E["kLatRcu"] if exec_rcu(x) or ctl
           else E["kLatSfu"] if byp_group(x, E) == E["kBypSfu"] and x["byp"] != -1
           else E["kLatLane"])
    return (int(x["ret"]) << E["kAttrRetBit"] | byp_group(x, E) << 14 |
            int(mem) << 13 | int(exec_rcu(x) or ctl) << 12 | int(x["cross"]) << 11 |
            int(x["gdst"]) << 10 | int(x["pwrite"]) << 9 | (memk if mem else 0) << 7 |
            int(c == "kBranch") << 6 | (ser & 7) << 3 |
            (ser >> 3) << E["kAttrSerialHiBit"] | lat)


def imm_kind(x, E):
    """immKindOf() in sim/skel/stub.h."""
    if x["cls"] == "kPredLogic" or (x["cross"] and x["nsrc"] == 0):
        return E["kImmPredSrcs"]
    if x["cls"] == "kBranch" and x["gdst"]:
        return E["kImmCallLink"]
    return {0: E["kImmWarpBase"], 1: E["kImmCtaid"], 2: E["kImmLaneCtx"],
            3: E["kImmPrivOff"]}.get(x["srd_sel"], E["kImmLiteral"])


def attrs(x, classes, E):
    a = {f: int(x[f]) for f, _ in ATTR if f in x and f not in ("cls", "slots", "fet_kind")}
    a["cls"] = classes.index(x["cls"])
    a["cross_lane"] = int(x["cross"])  # `cross` is an SV keyword
    a["sched_attr"] = sched_attr(x, E)
    a["imm_kind"] = imm_kind(x, E)
    a["slots"] = E[x["slots"]]
    a["fet_kind"] = E[x["fet_kind"]]
    return a


# ---- the outputs --------------------------------------------------------------

def comment(prefix, text, width=78):
    return [prefix + l for l in textwrap.wrap(text, width - len(prefix))]


def enc_name(e, encs):
    """An encoding's SV name: ENC_<KEY>, and __<RECORD> after a row's first."""
    first = next(x for x in encs if x["opcode"] == e["opcode"])
    return "ENC_" + e["key"] + ("" if e is first else "__" + e["rec"])


def formats(encs):
    return sorted({e["format"] for e in encs})


def gen_h_enc(encs):
    nf = max(len(e["fields"]) for e in encs)
    no = max(len(e["opnds"]) for e in encs)
    L = ["",
         "// kOpEnc[]: each opcode's encoding (TI-855), derived by tools/gen-ops.py",
         "// from the pinned compiler's TableGen records (CCV.json): one entry per",
         "// record a row stands for (its name, or its isa list). mask and value are",
         "// the fixed bits, an srd row's selector among them; a field's mask is the",
         "// word bits that hold it, its bit 0 lowest. No two entries match one word.",
         "struct OpEncField { const char *var; uint64_t mask; };",
         "inline constexpr unsigned kOpEncFieldsMax = %d;" % nf,
         "// An operand's role (EI-10 (1)), from the record's operand lists, outs",
         "// then ins: its name, the field that holds it (a tied input's is its",
         "// tie's: $rd = $rd_in), kind, written or read, signed, tied.",
         "enum OpndKind : uint8_t { %s };" % ", ".join("kOpnd%s" % k for k in OPND_KINDS),
         "struct OpEncOpnd { const char *name, *field; OpndKind kind; bool out, sign, tied; };",
         "inline constexpr unsigned kOpEncOpndsMax = %d;" % no,
         "struct OpEnc {",
         "  unsigned opcode; const char *rec, *format; unsigned bytes;",
         "  uint64_t mask, value; unsigned nfields; OpEncField fields[kOpEncFieldsMax];",
         "  unsigned nopnds; OpEncOpnd opnds[kOpEncOpndsMax];",
         "};",
         "inline constexpr OpEnc kOpEnc[] = {"]
    for e in encs:
        f = ", ".join('{"%s", 0x%012xull}' % (v, m) for v, m in e["fields"])
        o = ", ".join('{"%s", "%s", kOpnd%s, %s, %s, %s}'
                      % (x["name"], x["field"], x["kind"], str(x["out"]).lower(),
                         str(x["sign"]).lower(), str(x["tied"]).lower()) for x in e["opnds"])
        L.append('  {%d, "%s", "%s", %d, 0x%012xull, 0x%012xull, %d, {%s}, %d, {%s}},'
                 % (e["opcode"], e["rec"], e["format"], e["bytes"], e["mask"], e["value"],
                    len(e["fields"]), f, len(e["opnds"]), o))
    L += ["};",
          "/// The entry whose fixed bits a fetched word (its first byte lowest)",
          "/// matches, or nullptr; bits past the instruction's length are ignored.",
          "inline const OpEnc *encOfWord(uint64_t w) {",
          "  for (const OpEnc &e : kOpEnc) if ((w & e.mask) == e.value) return &e;",
          "  return nullptr;",
          "}",
          "/// The entry FET's predecode finds for a word: the first whose fixed bits",
          "/// within kPredecodeBits, its opcode, the word matches (EI-16, FA rev 96);",
          "/// its other fixed bits unread. The slot count is that entry's row's;",
          "/// gen-ops refuses rows that could both match with different slot rules.",
          "inline constexpr uint64_t kPredecodeBits = 0x%x;" % PREDECODE_BITS,
          "inline const OpEnc *predecodeOfWord(uint64_t w) {",
          "  for (const OpEnc &e : kOpEnc)",
          "    if ((w & e.mask & kPredecodeBits) == (e.value & kPredecodeBits)) return &e;",
          "  return nullptr;",
          "}",
          "/// A field's value: the word's bits under its mask, packed from bit 0.",
          "inline uint64_t encField(const OpEnc &e, const char *var, uint64_t w, bool *ok = nullptr) {",
          "  for (unsigned i = 0; i != e.nfields; ++i) {",
          "    if (std::string_view(e.fields[i].var) != var) continue;",
          "    uint64_t out = 0; unsigned k = 0;",
          "    for (unsigned p = 0; p != %d; ++p)" % W_INSN,
          "      if (e.fields[i].mask >> p & 1) out |= (w >> p & 1) << k++;",
          "    if (ok) *ok = true;",
          "    return out;",
          "  }",
          "  if (ok) *ok = false;",
          "  return 0;",
          "}"]
    L += ["",
          "// kOpRanges[]: each row's allocated operand values (operand_ranges; TI-861,",
          "// EI's draft), one interval an entry: a field, or its [hi:lo] slice, of",
          "// that opcode's records. A value in none of its key's intervals is",
          "// reserved (F-ILLEGAL, ISA v1.9 section 12), which opRangeBad() names.",
          "struct OpRange { unsigned opcode; const char *field; unsigned hi, lo; uint32_t min, max; };",
          "inline constexpr OpRange kOpRanges[] = {"]
    seen = set()
    for e in encs:
        for f, hi, lo, al in e["ranges"]:
            if (e["opcode"], f, hi, lo) in seen:
                continue
            seen.add((e["opcode"], f, hi, lo))
            for a, b in al:
                L.append('  {%d, "%s", %d, %d, %du, %du},' % (e["opcode"], f, hi, lo, a, b))
    if not seen:
        L.append('  {0, "", 0, 0, 0u, 0u},   // none: opcode 0 matches no entry')
    L += ["};",
          "/// The first range of a decoded word's opcode its value lies outside, or",
          "/// nullptr when every one holds.",
          "inline const OpRange *opRangeBad(const OpEnc &e, uint64_t w) {",
          "  for (const OpRange &r : kOpRanges) {",
          "    if (r.opcode != e.opcode) continue;",
          "    const uint64_t v = encField(e, r.field, w) >> r.lo & ((uint64_t(2) << (r.hi - r.lo)) - 1);",
          "    bool in = false;",
          "    for (const OpRange &q : kOpRanges)",
          "      if (q.opcode == r.opcode && q.hi == r.hi && q.lo == r.lo &&",
          "          std::string_view(q.field) == r.field && v >= q.min && v <= q.max) in = true;",
          "    if (!in) return &r;",
          "  }",
          "  return nullptr;",
          "}"]
    un, alias = UNCLAIMED
    L += ["",
          "// kOpUnclaimed[]: the pinned compiler's instruction records no row stands",
          "// for (FA re:TI-858, D12 (10)), %d of them; the %d that encode alike a row's"
          % (len(un), len(alias)),
          "// (assembler aliases) are the row's words and are left out. DEC reads a",
          "// word that matches one as no row (F-ILLEGAL); an oracle's never does.",
          "struct OpUnclaimed { const char *rec, *format; unsigned bytes; uint64_t mask, value; };",
          "inline constexpr OpUnclaimed kOpUnclaimed[] = {"]
    for u in un:
        L.append('  {"%s", "%s", %d, 0x%012xull, 0x%012xull},'
                 % (u["rec"], u["format"], u["bytes"], u["mask"], u["value"]))
    L += ["};",
          "/// The unclaimed record a word matches, or nullptr (never one a row matches).",
          "inline const OpUnclaimed *unclaimedOfWord(uint64_t w) {",
          "  for (const OpUnclaimed &u : kOpUnclaimed) if ((w & u.mask) == u.value) return &u;",
          "  return nullptr;",
          "}"]
    return L


def gen_h(rows, encs):
    L = ["//===-- ccv_ops.h - the skeleton's opcode table ------------*- C++ -*-===//",
         "//"] + ["// " + l if l else "//" for l in BANNER.splitlines()] + [
         "//",
         "// kOps[]: an opcode is its row's position + 1. Included by",
         "// sim/skel/stub.h where the table stood, inside namespace ccv::skel,",
         "// after struct OpInfo, UopClass and the bypass groups: not a header",
         "// of its own.",
         "//===----------------------------------------------------------------------===//",
         "#ifndef CCV_OPS_H", "#define CCV_OPS_H", "",
         "inline constexpr OpInfo kOps[] = {"]
    for i, x in enumerate(rows):
        if x.get("note"):
            L += comment("  // ", x["note"])
        last = max([FIELDS.index(f) for f, dv in DEFAULTS if x[f] != dv] or [len(REQUIRED) - 1])
        vals = []
        for f in FIELDS[:last + 1]:
            v = x[f]
            if f == "name":
                vals.append(('"%s",' % v).ljust(18))
            elif f == "cls":
                vals.append(v + ",")
                continue
            elif isinstance(v, bool):
                vals.append("true" if v else "false")
            elif f in ("slots", "fet_kind"):
                vals.append(v)
            else:
                vals.append(str(v))
        L.append("  {%s %s %s},  // %d" % (vals[0], vals[1].ljust(12), ", ".join(vals[2:]), i + 1))
    L += ["};"] + gen_h_enc(encs) + ["", "#endif  // CCV_OPS_H", ""]
    return "\n".join(L)


def sv_name(c):
    return re.sub(r"(?<!^)(?=[A-Z])", "_", c[1:]).upper()


def widths(classes, P):
    return {"W_CLS": max(1, (len(classes) - 1).bit_length()),
            "W_SCHED_ATTR": P["CCV_P_W_SCHED_ATTR"], "W_IMM_KIND": 3}


def gen_sv_enc(encs, wop):
    F = formats(encs)
    wf = max(1, (len(F) - 1).bit_length())
    L = ["", "  // Encodings (TI-855), from the pinned compiler's TableGen records: a word",
         "  // is the instruction's bytes, its first byte lowest. ENC_<KEY>_MASK and",
         "  // _VALUE are the fixed bits; ENC_<KEY>_F_<FIELD> the bits a field sits in,",
         "  // its bit 0 lowest (ccv_pext extracts it). A row's second and later records",
         "  // are ENC_<KEY>__<RECORD>. No two match one word.",
         "  localparam int W_INSN = %d;" % W_INSN,
         "  localparam int W_FMT = %d;" % wf]
    for i, f in enumerate(F):
        L.append("  localparam logic [W_FMT-1:0] FMT_%s = %d'd%d;" % (f[len("Format"):].upper(), wf, i))
    for e in encs:
        n = enc_name(e, encs)
        L.append("  // %s: %s, %s, %d bytes" % (n[4:], e["rec"], e["format"], e["bytes"]))
        L.append("  localparam logic [W_INSN-1:0] %s_MASK = %d'h%012x;" % (n, W_INSN, e["mask"]))
        L.append("  localparam logic [W_INSN-1:0] %s_VALUE = %d'h%012x;" % (n, W_INSN, e["value"]))
        for v, m in e["fields"]:
            L.append("  localparam logic [W_INSN-1:0] %s_F_%s = %d'h%012x;" % (n, v.upper(), W_INSN, m))
    L += ["", "  typedef struct packed {",
          "    logic [2:0] bytes;", "    logic [W_FMT-1:0] format;",
          "    logic [W_INSN-1:0] mask;", "    logic [W_INSN-1:0] value;",
          "  } ccv_op_enc_t;", "",
          "  // An opcode's encoding (its row's first record); zeros outside the table.",
          "  function automatic ccv_op_enc_t ccv_op_enc(input logic [W_OPCODE-1:0] opc);",
          "    ccv_op_enc_t e;", "    e = '0;", "    case (opc)"]
    for e in encs:
        n = enc_name(e, encs)
        if n.count("__"):
            continue
        L.append("      OP_%s: e = {3'd%d, FMT_%s, %s_MASK, %s_VALUE};"
                 % (e["key"], e["bytes"], e["format"][len("Format"):].upper(), n, n))
    L += ["      default: e = '0;", "    endcase", "    ccv_op_enc = e;", "  endfunction", "",
          "  // The opcode whose fixed bits a fetched word matches; 0 for none.",
          "  function automatic logic [W_OPCODE-1:0] ccv_op_of(input logic [W_INSN-1:0] w);",
          "    logic [W_OPCODE-1:0] o;", "    o = '0;"]
    for e in encs:
        n = enc_name(e, encs)
        L.append("    if ((w & %s_MASK) == %s_VALUE) o = OP_%s;" % (n, n, e["key"]))
    un, alias = UNCLAIMED
    L += ["    ccv_op_of = o;", "  endfunction", "",
          "  // 1 when a word matches one of the pinned compiler's %d instruction" % len(un),
          "  // records no row stands for (D12 (10)); aliases of a row are left out.",
          "  function automatic logic ccv_op_unclaimed(input logic [W_INSN-1:0] w);",
          "    logic u;", "    u = 1'b0;"]
    for x in un:
        L.append("    if ((w & %d'h%012x) == %d'h%012x) u = 1'b1;  // %s"
                 % (W_INSN, x["mask"], W_INSN, x["value"], x["rec"]))
    L += ["    ccv_op_unclaimed = u;", "  endfunction", "",
          "  // A field's value: w's bits under m, packed from bit 0.",
          "  function automatic logic [W_INSN-1:0] ccv_pext(input logic [W_INSN-1:0] w,",
          "                                                  input logic [W_INSN-1:0] m);",
          "    logic [W_INSN-1:0] o;", "    int k;", "    o = '0;", "    k = 0;",
          "    for (int p = 0; p < W_INSN; p++)",
          "      if (m[p]) begin", "        o[k[5:0]] = w[p];", "        k = k + 1;", "      end",
          "    ccv_pext = o;", "  endfunction"]
    return L


def gen_sv(rows, classes, E, P, encs):
    W = widths(classes, P)
    wop = P["CCV_L_W_OPCODE"]
    L = ["// " + l if l else "//" for l in BANNER.splitlines()] + [
         "",
         "`ifndef CCV_OPS_PKG_SV", "`define CCV_OPS_PKG_SV", "",
         "`include \"ccv_params_pkg.sv\"", "",
         "// The opcode table's codes and the attributes an RTL module's own decode",
         "// reads per opcode (RI-21 (4)). The table is a catalogue: no module uses",
         "// every code, so the unused-parameter warning is off for this file only.",
         "/* verilator lint_off UNUSEDPARAM */",
         "package ccv_ops_pkg;", "",
         "  // Widths as values, not ccv_prelim_pkg:: references, which Yosys does not",
         "  // resolve inside a package; this file is regenerated when they change.",
         "  localparam int W_OPCODE = %d;  // ccv_prelim_pkg::CCV_L_W_OPCODE" % wop,
         "  localparam int N_OPS = %d;" % len(rows), ""]
    L.append("  // Opcodes: a row's position in params/ops.json + 1; 0 is reserved and")
    L.append("  // ccv_prelim_pkg::CCV_OP_PRF_COPY, the all-ones code, is the copy-only op.")
    for i, x in enumerate(rows):
        L.append("  localparam logic [W_OPCODE-1:0] OP_%s = %d'd%d;" % (key(x), wop, i + 1))
    L += ["", "  // uop class (UopClass in sim/skel/stub.h)."]
    L.append("  localparam int W_CLS = %d;" % W["W_CLS"])
    for i, c in enumerate(classes):
        L.append("  localparam logic [W_CLS-1:0] CLS_%s = %d'd%d;" % (sv_name(c), W["W_CLS"], i))
    L += ["", "  // imm_kind (ccv_dec_ooe_uop; immKindOf in sim/skel/stub.h)."]
    L.append("  localparam int W_IMM_KIND = %d;" % W["W_IMM_KIND"])
    for k in sorted((k for k in E if k.startswith("kImm") and k != "kImm"), key=E.get):
        L.append("  localparam logic [W_IMM_KIND-1:0] IMM_%s = %d'd%d;"
                 % (sv_name("k" + k[4:]), W["W_IMM_KIND"], E[k]))
    for title, pre, svp, w in (("slots (FA-5, TI-836; kSlots* in sim/skel/stub.h)", "kSlots", "SLOTS_", 2),
                               ("fet_kind (FA-5, TI-836; kFet* in sim/skel/stub.h)", "kFet", "FETK_", 3)):
        L += ["", "  // %s." % title]
        for k in sorted((k for k in E if k.startswith(pre)), key=E.get):
            L.append("  localparam logic [%d:0] %s%s = %d'd%d;"
                     % (w - 1, svp, sv_name("k" + k[len(pre):]), w, E[k]))
    L += ["", "  localparam int W_SCHED_ATTR = %d;  // ccv_prelim_pkg::CCV_P_W_SCHED_ATTR"
          % W["W_SCHED_ATTR"], "",
          "  // An opcode's attributes, MSB first. sched_attr is schedAttrOf()'s",
          "  // value (its pair and commit_width bits, which DEC sets per slot, are",
          "  // 0); imm_kind is immKindOf()'s. The rest are OpInfo's fields, cross",
          "  // as cross_lane (cross is a keyword).",
          "  typedef struct packed {"]
    for f, w in ATTR:
        w = W[w] if isinstance(w, str) else w
        L.append("    logic %s%s;" % ("[%d:0] " % (w - 1) if w > 1 else "", f))
    L += ["  } ccv_op_attr_t;", "",
          "  // Pure combinational; an opcode outside the table gives zeros. Each function\n  // assigns its name, not return, so Yosys reads it as Verilator does.",
          "  function automatic ccv_op_attr_t ccv_op_attr(input logic [W_OPCODE-1:0] opc);",
          "    ccv_op_attr_t a;",
          "    a = '0;",
          "    case (opc)"]
    for x in rows:
        a = attrs(x, classes, E)
        parts = []
        for f, w in ATTR:
            w = W[w] if isinstance(w, str) else w
            parts.append("%d'h%05x" % (w, a[f]) if w > 4 else
                         "%d'd%d" % (w, a[f]) if w > 1 else "1'b%d" % a[f])
        L.append("      OP_%s: a = {%s};" % (key(x), ", ".join(parts)))
    L += ["      default: a = '0;", "    endcase", "    ccv_op_attr = a;", "  endfunction"]
    L += gen_sv_enc(encs, wop)
    L += ["",
          "endpackage", "/* verilator lint_on UNUSEDPARAM */", "", "`endif  // CCV_OPS_PKG_SV", ""]
    return "\n".join(L)


UNCLAIMED = ([], [])   # (unclaimed, aliases) of the last build()


def build(d):
    global UNCLAIMED
    classes, E = stub_enums()
    P = params()
    rows = validate(d, classes, E, P)
    db = isa_db()
    encs = encodings(rows, db)
    UNCLAIMED = unclaimed(db, encs)
    return rows, classes, E, P, encs


# ---- negative controls ----------------------------------------------------------

def selftest(d):
    classes, E = stub_enums()
    P = params()

    def new_row(name):
        return {"name": name, "cls": "kAlu", "nsrc": 2, "gdst": True, "pread": False,
                "pwrite": False, "guard": False, "pdata": False, "base_src": -1,
                "index_src": -1, "data_src": -1, "disp_imm": -1, "scale_imm": -1,
                "alu_imm": -1, "imm_slot": -1}

    def dup(m):
        m["ops"].append(copy.deepcopy(m["ops"][0]))
        m["pinned"].append(key(m["ops"][0]))

    def insert(m):
        m["ops"].insert(5, new_row("NEW_OP"))
        m["pinned"].append("NEW_OP")

    def remove(m):
        del m["ops"][10]

    def swap(m):
        m["ops"][3], m["ops"][4] = m["ops"][4], m["ops"][3]

    def unpinned(m):
        m["ops"].append(new_row("NEW_OP"))

    def unknown(m):
        m["ops"][7]["latency"] = 3

    def spelled(m):
        m["ops"][0]["cross"] = False

    def badcls(m):
        m["ops"][0]["cls"] = "kVector"

    def badbyp(m):
        m["ops"][0]["byp"] = "kBypVector"

    def missing(m):
        del m["ops"][0]["nsrc"]

    def topkey(m):
        m["opcodes"] = []

    def repin(m):
        m["pinned"][3], m["pinned"][4] = m["pinned"][4], m["pinned"][3]

    def relwait(m):
        for r in m["ops"]:
            if r["name"] == "C_BAR_WAIT":
                r["release"] = True

    def badslots(m):
        m["ops"][0]["slots"] = "kSlotsThree"

    def badfet(m):
        m["ops"][0]["fet_kind"] = "kSlotsTwo"

    def maskless(m):
        m["ops"][0]["slots"] = "kSlotsMaskPop"

    def unguarded(m):
        for r in m["ops"]:
            if r["name"] == "C_BAR_ARRIVE":
                r["slots"] = "kSlotsTwoIfGuarded"

    cases = [("a duplicated key", dup, "share the key"),
             ("a row inserted, its key appended", insert, "inserted"),
             ("a row removed", remove, "never removed"),
             ("two rows swapped", swap, "never move"),
             ("a row appended unpinned", unpinned, "not pinned"),
             ("an unknown field", unknown, "unknown field"),
             ("a default spelled out", spelled, "spells out its default"),
             ("an unknown class", badcls, "not a UopClass"),
             ("an unknown bypass group", badbyp, "not a bypass group"),
             ("a required field missing", missing, "does not default"),
             ("an unknown top-level key", topkey, "unknown top-level key"),
             ("pinned reordered", repin, "never move"),
             ("release on a barrier wait", relwait, "not one"),
             ("an unknown slots kind", badslots, "not a kSlots* name"),
             ("a slots name as fet_kind", badfet, "not a kFet* name"),
             ("MASK_POP on a maskless row", maskless, "needs a mask"),
             ("TWO_IF_GUARDED on an unguarded arrive", unguarded, "guarded arrive's")]
    # The encodings' (TI-855): a record that is not one, a pseudo, the
    # default spelled out, and two rows that one word matches.
    def isa_unknown(m):
        m["ops"][0]["isa"] = ["NO_SUCH_INST"]

    def isa_pseudo(m):
        m["ops"][0]["isa"] = [PSEUDO]

    def isa_default(m):
        m["ops"][0]["isa"] = [m["ops"][0]["name"]]

    def isa_twice(m):
        m["ops"][0]["isa"] = [m["ops"][0]["name"], m["ops"][1]["name"]]

    def isa_alike(m):
        m["ops"].append(dict(new_row("NEW_OP"), isa=[m["ops"][5]["name"]]))
        m["pinned"].append("NEW_OP")

    # operand_ranges (TI-861): a key that is no field, a slice past the
    # field, an interval past the slice, and an srd row's own selector outside.
    def row(m, name):
        return next(r for r in m["ops"] if r["name"] == name)

    def rng_field(m):
        r = row(m, "C_FENCE")
        r["operand_ranges"]["scope"] = r["operand_ranges"].pop("payload[2:0]")

    def rng_slice(m):
        r = row(m, "C_FENCE")
        r["operand_ranges"]["payload[8:0]"] = r["operand_ranges"].pop("payload[2:0]")

    def rng_wide(m):
        row(m, "C_FENCE")["operand_ranges"]["payload[2:0]"]["allocated"] = [[0, 8]]

    def rng_srd(m):
        row(m, "SRD")["operand_ranges"]["sel"]["allocated"] = [[1, 7]]

    # The predecode opcode (EI-16; FET F15 (24), DEC D12 (21)): the SRD rows
    # share their fixed bits within [10:0] and differ in sel above them, so
    # one with another slot rule or fet_kind makes FET's count depend on
    # bits its predecode does not read.
    def srd_rows(m):
        return [r for r in m["ops"] if r["name"] == "SRD"]

    def pre_slots(m):
        srd_rows(m)[-1]["slots"] = "kSlotsTwo"

    def pre_fet(m):
        srd_rows(m)[-1]["fet_kind"] = "kFetExit"

    db = isa_db()
    PSEUDO = next(k for k, v in sorted(db.items()) if isinstance(v, dict) and
                  "CCVInst" in v.get("!superclasses", []) and v.get("isPseudo"))
    cases += [("an isa that is no record", isa_unknown, "not an instruction record"),
              ("an isa that is a pseudo", isa_pseudo, "pseudo-instruction"),
              ("an isa that spells out the default", isa_default, "spells out its default"),
              ("a record two rows stand for", isa_twice, "encode alike"),
              ("an appended row encoded as an old one", isa_alike, "encode alike"),
              ("an operand range on no field", rng_field, "names no field"),
              ("an operand range's slice past its field", rng_slice, "outside payload's"),
              ("an allocated interval past its slice", rng_wide, "inside 3 bits"),
              ("an srd row's selector outside its range", rng_srd, "outside its own"),
              ("a shared predecode opcode, another slot rule", pre_slots, "share a predecode opcode"),
              ("a shared predecode opcode, another fet_kind", pre_fet, "share a predecode opcode")]
    missed = []
    for what, mut, want in cases:
        m = copy.deepcopy(d)
        mut(m)
        try:
            encodings(validate(m, classes, E, P), db)
            missed.append("%s was accepted" % what)
        except Refused as e:
            if want not in str(e):
                missed.append("%s was refused for the wrong reason: %s" % (what, e))
    # The positive control: an append with its key pinned is accepted, and
    # moves no opcode.
    m = copy.deepcopy(d)
    used = {r["name"] for r in d["ops"]}
    spare = next(k for k, v in sorted(db.items()) if isinstance(v, dict) and k not in used and
                 "CCVInst" in v.get("!superclasses", []) and not v.get("isPseudo"))
    m["ops"].append(dict(new_row("NEW_OP"), isa=[spare]))
    m["pinned"].append("NEW_OP")
    try:
        rows = validate(m, classes, E, P)
        encodings(rows, db)
        if [key(x) for x in rows[:-1]] != d["pinned"]:
            missed.append("an append moved an opcode")
    except Refused as e:
        missed.append("an append was refused: %s" % e)
    # The derivations mirror stub.h: a mutated class must move sched_attr.
    x = dict(DEFAULT, **d["ops"][0])
    y = dict(x, cls="kLoad")
    if sched_attr(x, E) == sched_attr(y, E):
        missed.append("sched_attr does not see the class")
    # ...and the SFU bypass group must move lat_class to 4, and only it.
    z = dict(DEFAULT, **[r for r in d["ops"] if r.get("byp") == "kBypSfu"][0])
    if sched_attr(z, E) & 7 != E["kLatSfu"]:
        missed.append("an SFU op is not lat_class 4")
    if sched_attr(dict(z, byp="kBypFp"), E) & 7 != E["kLatLane"]:
        missed.append("lat_class 4 reaches an op outside the SFU group")
    if missed:
        sys.stderr.write("".join("gen-ops selftest: %s\n" % s for s in missed))
        return 1
    print("  opcode table: %d mutation(s), each refused by name; an append accepted"
          % len(cases))
    return 0


# ---- C++ against SV ------------------------------------------------------------

PROBE_CPP = r"""
#include "stub.h"
#include <cstdio>
using namespace ccv::skel;
int main() {
  for (const OpInfo &o : kOps)
    std::printf("%u %s %u %u %u %u %u %u %u %u %u %u %u %u %u %u %u %u\n", opcodeOf(&o), o.name,
                unsigned(o.cls), unsigned(o.nsrc), o.gdst, o.pread, o.pwrite, o.guard,
                o.pdata, o.cross, o.pxfer, o.ret, unsigned(o.chw), o.shared,
                unsigned(o.slots), unsigned(o.fet_kind), schedAttrOf(&o), immKindOf(&o));
  std::printf("N %u\n", kNumOps);
}
"""
ENC_PROBE_CPP = r"""
  for (const OpEnc &e : kOpEnc) {
    std::printf("E %u %s %s %u %llu %llu %u", e.opcode, e.rec, e.format, e.bytes,
                (unsigned long long)e.mask, (unsigned long long)e.value, e.nfields);
    for (unsigned i = 0; i != e.nfields; ++i)
      std::printf(" %s %llu", e.fields[i].var, (unsigned long long)e.fields[i].mask);
    for (unsigned i = 0; i != e.nopnds; ++i)
      std::printf(" %s %s %u %d %d %d", e.opnds[i].name, e.opnds[i].field, unsigned(e.opnds[i].kind),
                  int(e.opnds[i].out), int(e.opnds[i].sign), int(e.opnds[i].tied));
    std::printf("\n");
  }
"""
CPP_FIELDS = ["cls", "nsrc", "gdst", "pread", "pwrite", "guard", "pdata", "cross_lane",
              "pxfer", "ret", "chw", "shared", "slots", "fet_kind", "sched_attr", "imm_kind"]


def crosscheck(d):
    rows, classes, E, P, encs = build(d)
    for path in (OUT_H, OUT_SV):
        if not os.path.exists(path):
            sys.stderr.write("%s is missing: run tools/gen-ops.py\n" % os.path.relpath(path, ROOT))
            return 1
    b = os.path.join(ROOT, "build", "gen-ops")
    shutil.rmtree(b, ignore_errors=True)
    os.makedirs(b)
    # C++: the table through stub.h's own schedAttrOf and immKindOf.
    # The encodings' probe words (TI-855): each entry's fixed bits alone and
    # with every other bit set, and for each field a pattern deposited in it.
    probes = []
    full = (1 << W_INSN) - 1
    for j, e in enumerate(encs):
        probes.append(("W", j, e["value"], e["opcode"]))
        probes.append(("W", j, e["value"] | (full & ~e["mask"]), e["opcode"]))
        for v, m in e["fields"]:
            pat = 0x5a5a5a5a5a5a & ((1 << bin(m).count("1")) - 1)
            probes.append(("F", j, (e["value"] & ~m) | pdep(pat, m), (v, m, pat)))
    for u in UNCLAIMED[0]:
        probes.append(("U", 0, u["value"], 1))
    for e in encs:
        probes.append(("U", 0, e["value"], 0))
    cpp_words = "\n".join(
        '  std::printf("W %d %%u\\n", (unsigned)(encOfWord(0x%xull) ? encOfWord(0x%xull)->opcode : 0));'
        % (j, w, w) if t == "W" else
        '  std::printf("U 0 %%u\\n", (unsigned)(unclaimedOfWord(0x%xull) != nullptr && !encOfWord(0x%xull)));'
        % (w, w) if t == "U" else
        '  std::printf("F %d %s %%llu\\n", (unsigned long long)encField(kOpEnc[%d], "%s", 0x%xull));'
        % (j, x[0], j, x[0], w)
        for t, j, w, x in probes)
    probe_cpp = PROBE_CPP.replace("  std::printf(\"N %u\\n\", kNumOps);",
                                  "  std::printf(\"N %u\\n\", kNumOps);\n" + ENC_PROBE_CPP + cpp_words)
    open(os.path.join(b, "probe.cpp"), "w").write(probe_cpp)
    inc = ["-I" + os.path.join(ROOT, p) for p in ("sim/include", "sim/generated", "sim/skel")]
    r = subprocess.run(["g++", "-std=c++17", "-O0", "-w"] + inc +
                       [os.path.join(b, "probe.cpp"), "-o", os.path.join(b, "probe")],
                       capture_output=True, text=True)
    if r.returncode:
        sys.stderr.write("gen-ops crosscheck: the C++ probe did not build:\n%s" % r.stderr[-3000:])
        return 1
    out = subprocess.run([os.path.join(b, "probe")], capture_output=True, text=True,
                         check=True).stdout.split("\n")
    cpp = {}
    cpp_enc, cpp_w = [], []
    for l in out:
        t = l.split()
        if t and t[0] == "E":
            cpp_enc.append(t[1:])
            continue
        if t and t[0] in ("W", "F", "U"):
            cpp_w.append(int(t[-1]))
            continue
        if len(t) == 2 and t[0] == "N":
            ncpp = int(t[1])
        elif t:
            cpp[int(t[0])] = (t[1], [int(v) for v in t[2:]])
    # SV: ccv_op_attr elaborated by Verilator, every code 0 to 2^W - 1.
    names = " ".join("$display(\"O %d %%0d\", ccv_ops_pkg::OP_%s);" % (i + 1, key(x))
                     for i, x in enumerate(rows))
    tb = ["module probe;", "  initial begin",
          "    for (int c = 0; c < (1 << ccv_ops_pkg::W_OPCODE); c++) begin",
          "      ccv_ops_pkg::ccv_op_attr_t a;",
          "      a = ccv_ops_pkg::ccv_op_attr(c[ccv_ops_pkg::W_OPCODE-1:0]);",
          "      $display(\"A %%0d %s\", c, %s);" % (" ".join(["%0d"] * len(CPP_FIELDS)),
                                                   ", ".join("a.%s" % f for f in CPP_FIELDS)),
          "    end",
          "    " + names,
          "    " + " ".join(
              "$display(\"V %d %%0d %%0d %%0d %%0d\", ccv_ops_pkg::ccv_op_enc(%d).bytes, "
              "ccv_ops_pkg::ccv_op_enc(%d).format, ccv_ops_pkg::ccv_op_enc(%d).mask, "
              "ccv_ops_pkg::ccv_op_enc(%d).value);" % ((i + 1,) + (i + 1,) * 4)
              for i in range(len(rows))),
          "    " + " ".join(
              "$display(\"W %d %%0d\", ccv_ops_pkg::ccv_op_of(48'h%x));" % (j, w)
              if t == "W" else
              "$display(\"U 0 %%0d\", ccv_ops_pkg::ccv_op_unclaimed(48'h%x) && "
              "ccv_ops_pkg::ccv_op_of(48'h%x) == 0);" % (w, w)
              if t == "U" else
              "$display(\"F %d %s %%0d\", ccv_ops_pkg::ccv_pext(48'h%x, 48'h%x));"
              % (j, x[0], w, x[1])
              for t, j, w, x in probes),
          "    $finish;", "  end", "endmodule", ""]
    open(os.path.join(b, "probe.sv"), "w").write("\n".join(tb))
    r = subprocess.run(["verilator", "--binary", "-Wno-fatal", "-Wno-WIDTHTRUNC",
                        "-I" + os.path.join(ROOT, "rtl", "generated"),
                        "--Mdir", os.path.join(b, "obj"), "--top-module", "probe",
                        OUT_SV, os.path.join(b, "probe.sv")],
                       capture_output=True, text=True)
    if r.returncode:
        sys.stderr.write("gen-ops crosscheck: the SV probe did not build:\n%s" % r.stderr[-3000:])
        return 1
    sv = subprocess.run([os.path.join(b, "obj", "Vprobe")], capture_output=True, text=True,
                        check=True).stdout.split("\n")
    attr, codes, sv_enc, sv_w = {}, {}, {}, []
    for l in sv:
        t = l.split()
        if t and t[0] == "V":
            sv_enc[int(t[1])] = [int(v) for v in t[2:]]
            continue
        if t and t[0] in "WFU" and len(t[0]) == 1:
            sv_w.append(int(t[-1]))
            continue
        if t and t[0] == "A":
            attr[int(t[1])] = [int(v) for v in t[2:]]
        elif t and t[0] == "O":
            codes[int(t[1])] = int(t[2])
    bad = []
    if ncpp != len(rows) or len(cpp) != len(rows):
        bad.append("C++ has %d opcodes, params/ops.json %d" % (ncpp, len(rows)))
    for i, x in enumerate(rows):
        c = i + 1
        if c not in cpp:
            bad.append("opcode %d (%s): not in the C++ table" % (c, key(x)))
            continue
        name, vals = cpp[c]
        if name != x["name"]:
            bad.append("opcode %d: C++ %s, params/ops.json %s" % (c, name, x["name"]))
        if codes.get(c) != c:
            bad.append("opcode %d: OP_%s is %s in SV" % (c, key(x), codes.get(c)))
        for f, cv, sv_v in zip(CPP_FIELDS, vals, attr.get(c, [None] * len(CPP_FIELDS))):
            if cv != sv_v:
                bad.append("opcode %d (%s): %s is %s in C++, %s in SV" % (c, key(x), f, cv, sv_v))
    # Encodings: C++'s table and SV's ccv_op_enc against this generator's,
    # and both decoders and extractors on every probe word.
    F = formats(encs)
    if len(cpp_enc) != len(encs):
        bad.append("C++ has %d encodings, the source %d" % (len(cpp_enc), len(encs)))
    for e, t in zip(encs, cpp_enc):
        want = [str(e["opcode"]), e["rec"], e["format"], str(e["bytes"]), str(e["mask"]),
                str(e["value"]), str(len(e["fields"]))]
        for v, m in e["fields"]:
            want += [v, str(m)]
        for x in e["opnds"]:
            want += [x["name"], x["field"], str(OPND_KINDS.index(x["kind"])), str(int(x["out"])),
                     str(int(x["sign"])), str(int(x["tied"]))]
        if t != want:
            bad.append("encoding %s (%s): C++ %s, the source %s" % (e["key"], e["rec"], t, want))
    for e in encs:
        if enc_name(e, encs).count("__"):
            continue
        want = [e["bytes"], F.index(e["format"]), e["mask"], e["value"]]
        if sv_enc.get(e["opcode"]) != want:
            bad.append("encoding %s: SV ccv_op_enc %s, the source %s"
                       % (e["key"], sv_enc.get(e["opcode"]), want))
    want_w = [x if t in "WU" else x[2] for t, j, w, x in probes]
    for lang, got in (("C++", cpp_w), ("SV", sv_w)):
        if len(got) != len(want_w):
            bad.append("%s answered %d probe words of %d" % (lang, len(got), len(want_w)))
        for (t, j, w, x), g, wv in zip(probes, got, want_w):
            if g != wv:
                bad.append("%s: %s of %012x for %s is %d, not %d"
                           % (lang, {"W": "the opcode", "U": "unclaimed"}.get(t, "field " + x[0]
                                                                              if t == "F" else ""),
                              w, encs[j]["key"] if t != "U" else "-", g, wv))
    for c, v in attr.items():
        if not 1 <= c <= len(rows) and any(v):
            bad.append("SV code %d is outside the table but its attributes are not zero" % c)
    if len(attr) != 1 << P["CCV_L_W_OPCODE"]:
        bad.append("the SV probe ran %d codes, not %d" % (len(attr), 1 << P["CCV_L_W_OPCODE"]))
    if bad:
        sys.stderr.write("".join("gen-ops crosscheck: %s\n" % s for s in bad[:40]))
        return 1
    print("  opcode table: C++ (stub.h's schedAttrOf, immKindOf) and SV (ccv_op_attr) "
          "agree on %d opcodes, %d fields each; the other %d codes are zero"
          % (len(rows), len(CPP_FIELDS), len(attr) - len(rows)))
    print("  encodings: C++ (kOpEnc, encOfWord, encField) and SV (ccv_op_enc, ccv_op_of, "
          "ccv_pext, ccv_op_unclaimed) agree with CCV.json's records on %d entries, %d "
          "unclaimed records (%d aliases left out) and %d probe words"
          % (len(encs), len(UNCLAIMED[0]), len(UNCLAIMED[1]), len(probes)))
    return 0


def main():
    check = "--check" in sys.argv
    with open(SRC) as f:
        d = json.load(f)
    try:
        if "--selftest" in sys.argv:
            return selftest(d)
        if "--crosscheck" in sys.argv:
            return crosscheck(d)
        rows, classes, E, P, encs = build(d)
    except Refused as e:
        sys.stderr.write("%s\n" % e)
        return 1
    targets = [(OUT_H, gen_h(rows, encs)), (OUT_SV, gen_sv(rows, classes, E, P, encs))]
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
    stale += genout.sync("gen-ops", [p for p, _ in targets], check)
    if check:
        if stale:
            sys.stderr.write("generated opcode files are stale: %s\n"
                             "  run tools/gen-ops.py\n" % ", ".join(stale))
            return 1
        print("  opcode table up to date (%d opcodes)" % len(rows))
        return 0
    print("  generated the opcode table from params/ops.json (%d opcodes)" % len(rows))
    return 0


if __name__ == "__main__":
    sys.exit(main())
