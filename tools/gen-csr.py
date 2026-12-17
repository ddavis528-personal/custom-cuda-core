#!/usr/bin/env python3
"""Generate the CSR map, C++ and SystemVerilog, from params/csr_map.json
(Q-59; AR 519-521, TI-800, TI-801, TI-804, TI-805).

    tools/gen-csr.py             write rtl/generated/ccv_csr_pkg.sv and
                                 sim/generated/ccv_csr.h
    tools/gen-csr.py --check     fail if either is stale; write nothing
    tools/gen-csr.py --selftest  the source's negative controls: each
                                 mutation (an overlapping or unaligned word,
                                 a field past bit 31 or over another, a reset
                                 that does not fit, an unknown access, block
                                 or parameter, a window word in the header's
                                 range) must be refused, and the source as
                                 it stands accepted

A CSR address is [15:8] the instance, in rtl/top's order (params/blocks.json,
each block's instances in turn), and [7:2] the word: a 256-byte window of 64
words per instance. Every window holds the common header; `windows` adds a
block's own words. The map is the source both the RTL decodes and the C++
host read, so a word's offset, fields, access and reset exist once.
"""
import copy
import json
import os
import sys

import genout

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "params", "csr_map.json")
PARAMS = os.path.join(ROOT, "params", "ccv_params.json")
BLOCKS = os.path.join(ROOT, "params", "blocks.json")
OUT_H = os.path.join(ROOT, "sim", "generated", "ccv_csr.h")
OUT_SV = os.path.join(ROOT, "rtl", "generated", "ccv_csr_pkg.sv")

ACCESS = ["ro", "rw", "rw_idle", "w1c", "wo", "wc"]
HEADER_END = 0x10          # window words start here
WINDOW_BYTES = 0x100
TOP = {"doc", "revision", "access", "header", "windows"}
WORD_KEYS = {"offset", "name", "access", "reset", "fields", "doc", "cites"}
FIELD_KEYS = {"name", "bits", "access", "reset", "doc"}

BANNER = """GENERATED FILE -- DO NOT EDIT.

Produced by tools/gen-csr.py from params/csr_map.json (Q-59).
Edit the source and regenerate; tools/verify.sh fails if this file is stale."""


class Refused(Exception):
    pass


def instances():
    """Every instance in rtl/top's order: (block, instance number, index)."""
    with open(BLOCKS) as f:
        b = json.load(f)
    out = []
    for blk in b["blocks"]:
        for i in range(blk["instances"]):
            out.append((blk["name"], i, len(out)))
    return out, [blk["name"] for blk in b["blocks"]]


def param_values():
    with open(PARAMS) as f:
        p = json.load(f)
    return {e["name"]: e["value"] for e in p["params"] if isinstance(e.get("value"), int)}


def bits_of(s, where):
    try:
        if ":" in s:
            hi, lo = (int(x) for x in s.split(":"))
        else:
            hi = lo = int(s)
    except (ValueError, TypeError):
        raise Refused("%s: bits %r is not 'hi:lo' or 'n'" % (where, s))
    if not 0 <= lo <= hi <= 31:
        raise Refused("%s: bits %r outside a 32-bit word" % (where, s))
    return hi, lo


def resolve(v, P, where):
    if isinstance(v, bool):
        raise Refused("%s: reset %r is not an integer or a parameter" % (where, v))
    if isinstance(v, int):
        return v
    if isinstance(v, str) and v in P:
        return P[v]
    raise Refused("%s: reset %r is not an integer or a known parameter" % (where, v))


def word(w, P, where, in_header):
    unknown = set(w) - WORD_KEYS
    if unknown:
        raise Refused("%s: unknown key(s) %s" % (where, sorted(unknown)))
    for k in ("offset", "name", "access", "reset", "doc"):
        if k not in w:
            raise Refused("%s: no %r" % (where, k))
    name = w["name"]
    where = "%s %s" % (where, name)
    if not name.isidentifier() or name.upper() != name:
        raise Refused("%s: a word's name is an upper-case identifier" % where)
    try:
        off = int(w["offset"], 16)
    except (ValueError, TypeError):
        raise Refused("%s: offset %r is not hex" % (where, w["offset"]))
    if off % 4:
        raise Refused("%s: offset 0x%X is not word-aligned" % (where, off))
    if in_header and off >= HEADER_END:
        raise Refused("%s: a header word lies in 0x00-0x%02X" % (where, HEADER_END - 4))
    if not in_header and not HEADER_END <= off < WINDOW_BYTES:
        raise Refused("%s: offset 0x%X is outside the window's own words (0x%02X-0x%02X)"
                      % (where, off, HEADER_END, WINDOW_BYTES - 4))
    if w["access"] not in ACCESS:
        raise Refused("%s: access %r is not one of %s" % (where, w["access"], ACCESS))
    const = w["reset"] == "const"
    if const and not (in_header and name == "BLK_ID"):
        raise Refused("%s: reset 'const' is BLK_ID's alone" % where)
    fields = w.get("fields") or [{"name": name.lower(), "bits": "31:0"}]
    out, used = [], 0
    for fl in fields:
        unk = set(fl) - FIELD_KEYS
        if unk:
            raise Refused("%s: field %s: unknown key(s) %s" % (where, fl.get("name"), sorted(unk)))
        fn = fl.get("name")
        if not isinstance(fn, str) or not fn.isidentifier() or fn.lower() != fn:
            raise Refused("%s: a field's name is a lower-case identifier: %r" % (where, fn))
        hi, lo = bits_of(fl.get("bits"), "%s.%s" % (where, fn))
        mask = ((1 << (hi - lo + 1)) - 1) << lo
        if used & mask:
            raise Refused("%s: field %s overlaps another" % (where, fn))
        used |= mask
        acc = fl.get("access", w["access"])
        if acc not in ACCESS:
            raise Refused("%s.%s: access %r is not one of %s" % (where, fn, acc, ACCESS))
        if const:
            rst = 0
        elif "reset" in fl:
            rst = resolve(fl["reset"], P, "%s.%s" % (where, fn))
        else:
            rst = (resolve(w["reset"], P, where) & mask) >> lo
        if not 0 <= rst < (1 << (hi - lo + 1)):
            raise Refused("%s.%s: reset %d does not fit %d bits" % (where, fn, rst, hi - lo + 1))
        out.append({"name": fn, "hi": hi, "lo": lo, "access": acc, "reset": rst})
    if not const and "fields" not in w:
        pass
    elif not const and not any("reset" in fl for fl in fields):
        r = resolve(w["reset"], P, where)
        if r & ~used:
            raise Refused("%s: reset 0x%X sets bits no field holds" % (where, r))
    reset = 0
    for fl in out:
        reset |= fl["reset"] << fl["lo"]
    return {"off": off, "name": name, "access": w["access"], "fields": out,
            "reset": reset, "const": const}


def build(d):
    unknown = set(d) - TOP
    if unknown:
        raise Refused("csr_map.json: unknown key(s) %s" % sorted(unknown))
    if not isinstance(d.get("revision"), int) or not 1 <= d["revision"] < (1 << 16):
        raise Refused("csr_map.json: revision is an integer, 1 to 65535 (BLK_ID[31:16])")
    if sorted(d.get("access", {})) != sorted(ACCESS):
        raise Refused("csr_map.json: access lists exactly %s" % ACCESS)
    P = param_values()
    if (P.get("CCV_L_W_CSR_ADDR"), P.get("CCV_L_W_CSR_WORD")) != (16, 6):
        raise Refused("CCV_L_W_CSR_ADDR and CCV_L_W_CSR_WORD must be 16 and 6:"
                      " the map is [15:8] instance, [7:2] word (TI-801 (2))")
    inst, blocks = instances()
    if len(inst) > 256:
        raise Refused("more than 256 instances: [15:8] cannot name them")
    hdr = [word(w, P, "header", True) for w in d["header"]]
    names = [w["name"] for w in hdr]
    if [w["name"] for w in hdr][:1] != ["BLK_ID"] or hdr[0]["off"] != 0:
        raise Refused("header: BLK_ID is the first word, at 0x00")
    wins = {}
    for blk, words in d["windows"].items():
        if blk not in blocks or not any(b == blk for b, _, _ in inst):
            raise Refused("windows: %r is not a block gen-top instantiates" % blk)
        wins[blk] = [word(w, P, "window %s" % blk, False) for w in words]
    for scope, ws in [("header", hdr)] + [("window %s" % b, hdr + v) for b, v in wins.items()]:
        offs, nm = [w["off"] for w in ws], [w["name"] for w in ws]
        if offs != sorted(offs) or len(set(offs)) != len(offs):
            raise Refused("%s: offsets must ascend with no two words at one" % scope)
        if len(set(nm)) != len(nm):
            raise Refused("%s: a word's name is used twice" % scope)
    return d["revision"], inst, blocks, hdr, wins


def sv_name(s):
    return s.upper()


def gen_sv(rev, inst, blocks, hdr, wins):
    L = ["// " + l if l else "//" for l in BANNER.split("\n")]
    # Guarded like ccv_ops_pkg: a module includes it above itself, and two
    # such modules in one compilation unit must not redeclare it (WI-70).
    L += ["", "`ifndef CCV_CSR_PKG_SV", "`define CCV_CSR_PKG_SV", "",
          "// Every user takes a few of these; the rest are unused by design.",
          "/* verilator lint_off UNUSEDPARAM */",
          "package ccv_csr_pkg;", "",
          "  localparam int CSR_MAP_REVISION = %d;" % rev,
          "  localparam int CSR_INSTANCES = %d;" % len(inst),
          "  localparam int CSR_WORD_W = 6;   // [7:2], a slot's csr_req address (CCV_L_W_CSR_WORD)",
          "  localparam int CSR_HOST_ADDR_W = 16;   // [15:8] instance, [7:2] word (CCV_L_W_CSR_ADDR)", "",
          "  // Access types (params/csr_map.json's access).",
          "  typedef enum logic [2:0] { %s } csr_access_e;" % ", ".join(
              "CSR_%s = 3'd%d" % (a.upper(), i) for i, a in enumerate(ACCESS)), "",
          "  // Each block's type (its position in params/blocks.json) and first instance."]
    first = {}
    for b, i, x in inst:
        first.setdefault(b, x)
    for t, b in enumerate(blocks):
        if b in first:
            L.append("  localparam int CSR_TYPE_%s = %d, CSR_INST_%s = %d;" % (sv_name(b), t, sv_name(b), first[b]))
    L.append("")

    def words(prefix, ws):
        for w in ws:
            n = "%s_%s" % (prefix, w["name"])
            L.append("  localparam logic [5:0] %s = 6'd%d;   // 0x%02X, %s" % (n, w["off"] >> 2, w["off"], w["access"]))
            if not w["const"]:
                L.append("  localparam logic [31:0] %s_RESET = 32'h%08X;" % (n, w["reset"]))
            for fl in w["fields"]:
                fn = "%s_%s" % (n, fl["name"].upper())
                L.append("  localparam int %s_LSB = %d, %s_W = %d;" % (fn, fl["lo"], fn, fl["hi"] - fl["lo"] + 1))
        L.append("")
    L.append("  // The common header, in every window.")
    words("CSR_HDR", hdr)
    for b, ws in wins.items():
        L.append("  // %s's own words." % b.upper())
        words("CSR_%s" % sv_name(b), ws)
    L.append("  // BLK_ID's value for an instance (block type, instance, revision).")
    L.append("  function automatic logic [31:0] csr_blk_id(input int block_type, input int inst);")
    # Arithmetic, not size casts: Yosys's own parser reads this package too.
    L.append("    csr_blk_id = (CSR_MAP_REVISION % 65536) * 65536 + (inst % 256) * 256 + block_type % 256;")
    L.append("  endfunction")
    L += ["", "endpackage", "/* verilator lint_on UNUSEDPARAM */", "",
          "`endif  // CCV_CSR_PKG_SV", ""]
    return "\n".join(L)


def gen_h(rev, inst, blocks, hdr, wins):
    L = ["// " + l if l else "//" for l in BANNER.split("\n")]
    L += ["#pragma once", "#include <cstdint>", "", "namespace ccv_csr {", "",
          "enum Access : uint8_t { %s };" % ", ".join("k%s = %d" % (a.title().replace("_", ""), i)
                                                      for i, a in enumerate(ACCESS)),
          "struct Field { const char *name; uint8_t hi, lo; Access access; uint32_t reset; };",
          "struct Word { const char *name; uint8_t offset; Access access; uint32_t reset;",
          "              const Field *fields; uint8_t nfields; bool constant; };", "",
          "constexpr unsigned kMapRevision = %d;" % rev,
          "constexpr unsigned kInstances = %d;" % len(inst), ""]
    first = {}
    for b, i, x in inst:
        first.setdefault(b, x)
    for t, b in enumerate(blocks):
        if b in first:
            L.append("constexpr unsigned kType_%s = %d, kInst_%s = %d;" % (b, t, b, first[b]))
    L.append("")

    def acc(a):
        return "k" + a.title().replace("_", "")

    def table(prefix, ws):
        for w in ws:
            L.append("constexpr Field %s_%s_f[] = {%s};" % (prefix, w["name"], ", ".join(
                '{"%s", %d, %d, %s, 0x%Xu}' % (f["name"], f["hi"], f["lo"], acc(f["access"]), f["reset"])
                for f in w["fields"])))
        L.append("constexpr Word %s[] = {" % prefix)
        for w in ws:
            L.append('  {"%s", 0x%02X, %s, 0x%08Xu, %s_%s_f, %d, %s},' % (
                w["name"], w["off"], acc(w["access"]), w["reset"], prefix, w["name"],
                len(w["fields"]), "true" if w["const"] else "false"))
        L.append("};")
        L.append("")
    table("kHeader", hdr)
    for b, ws in wins.items():
        table("kWindow_%s" % b, ws)
    L += ["}  // namespace ccv_csr", ""]
    return "\n".join(L)


def selftest(d):
    """Each mutation must be refused; the source as it stands accepted."""
    build(copy.deepcopy(d))
    win = next(iter(d["windows"]))

    def m(fn):
        x = copy.deepcopy(d)
        fn(x)
        return x
    W = lambda x: x["windows"][win]
    muts = {
        "overlapping word": lambda x: W(x)[1].__setitem__("offset", W(x)[0]["offset"]),
        "unaligned word": lambda x: W(x)[0].__setitem__("offset", "0x11"),
        "window word in the header": lambda x: W(x)[0].__setitem__("offset", "0x0C"),
        "word past the window": lambda x: W(x)[-1].__setitem__("offset", "0x100"),
        "unknown access": lambda x: W(x)[0].__setitem__("access", "rwx"),
        "unknown block": lambda x: x["windows"].__setitem__("gpu", []),
        "unknown parameter reset": lambda x: x["header"][1]["fields"][1].__setitem__("reset", "CCV_NO_SUCH"),
        "field past bit 31": lambda x: x["header"][0]["fields"][2].__setitem__("bits", "32:16"),
        "fields overlap": lambda x: x["header"][0]["fields"][1].__setitem__("bits", "16:8"),
        "reset too wide": lambda x: x["header"][1]["fields"][0].__setitem__("reset", 2),
        "duplicate name": lambda x: W(x)[1].__setitem__("name", W(x)[0]["name"]),
        "unknown key": lambda x: W(x)[0].__setitem__("colour", 1),
        "BLK_ID moved": lambda x: x["header"].reverse(),
        "revision zero": lambda x: x.__setitem__("revision", 0),
    }
    missed = []
    for what, fn in muts.items():
        try:
            build(m(fn))
            missed.append("%s was accepted" % what)
        except Refused:
            pass
    if missed:
        sys.stderr.write("".join("gen-csr selftest: %s\n" % s for s in missed))
        return 1
    print("  csr map refuses each of %d mutations" % len(muts))
    return 0


def main():
    check = "--check" in sys.argv
    with open(SRC) as f:
        d = json.load(f)
    try:
        if "--selftest" in sys.argv:
            return selftest(d)
        built = build(d)
    except Refused as e:
        sys.stderr.write("%s\n" % e)
        return 1
    targets = [(OUT_H, gen_h(*built)), (OUT_SV, gen_sv(*built))]
    stale = []
    for path, text in targets:
        os.makedirs(os.path.dirname(path), exist_ok=True)
        cur = open(path).read() if os.path.exists(path) else None
        if cur != text:
            stale.append(os.path.relpath(path, ROOT))
            if not check:
                with open(path, "w") as f:
                    f.write(text)
    stale += genout.sync("gen-csr", [p for p, _ in targets], check)
    n = len(built[3]) + sum(len(v) for v in built[4].values())
    if check:
        if stale:
            sys.stderr.write("generated CSR map files are stale: %s\n"
                             "  run tools/gen-csr.py\n" % ", ".join(stale))
            return 1
        print("  csr map up to date (%d words)" % n)
        return 0
    print("  generated the CSR map from params/csr_map.json (%d words)" % n)
    return 0


if __name__ == "__main__":
    sys.exit(main())
