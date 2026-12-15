#!/usr/bin/env python3
"""Rewrite RTL to CCV-L31's form (Daniel, 2026-12-12): no Verilog-95 type,
and in design RTL no declaration carrying a value.

    wire [W-1:0] a = x & y, b;     ->   logic [W-1:0] a, b;
                                         assign a = x & y;
    output reg q                   ->   output logic q
    logic s = e;   (design module) ->   logic s;
                                         assign s = e;

`reg x = v;` keeps its value as `logic x = v;`: on a variable it is an
initial value either way, and an `assign` would change what it means. A
declaration inside a macro body (a line ending in a backslash) is left
alone and reported: rewrite it by hand. The netlist does not change; the
gate's check-cg and check-ngd say so.

    tools/split-decl-init.py FILE...      rewrite in place, list what changed
    tools/split-decl-init.py --check FILE...   exit 1 if any would change
    tools/split-decl-init.py --selftest

Afterwards drop the file's entries from rtl/v95-ratchet.json (the lint
names any it no longer finds) and lint it: a net the lint can now read
may show a stage tag that was wrong all along (CCV-L23).
"""
import os
import re
import sys

V95 = ("wire", "reg", "tri", "tri0", "tri1", "triand", "trior", "trireg",
       "wand", "wor", "uwire", "supply0", "supply1")
V95_RE = re.compile(r"(?<![\w.$`'])(%s)\b(?!\s*')" % "|".join(V95))
INIT_RE = re.compile(r"(?m)^[ \t]*(?:(?:const|var|static|automatic)\s+)*"
                     r"(logic|bit|byte|shortint|int|longint|integer|[a-z]\w*_t)\b(?!\s*')")
OTHER_TYPE = re.compile(r"\s*(?:logic|bit|byte|shortint|int|longint|integer|"
                        r"signed|unsigned|[a-z]\w*_t)\b")


def blank(text):
    """Comments and string literals as spaces, every position kept."""
    out, i, n = list(text), 0, len(text)
    while i < n:
        if text.startswith("//", i):
            j = text.find("\n", i)
            j = n if j < 0 else j
        elif text.startswith("/*", i):
            j = text.find("*/", i + 2)
            j = n if j < 0 else j + 2
        elif text[i] == '"':
            j = i + 1
            while j < n and text[j] not in '"\n':
                j += 2 if text[j] == "\\" else 1
            j = min(j + 1, n)
        else:
            i += 1
            continue
        for k in range(i, j):
            if out[k] != "\n":
                out[k] = " "
        i = j
    return "".join(out)


def module_spans(b):
    return [(m.start(), m.end()) for m in
            re.finditer(r"\bmodule\b.*?\bendmodule\b", b, re.S)]


def proc_ranges(b):
    """Spans of always/initial/final bodies, functions and tasks, where a
    declaration is procedural and an `assign` would be wrong."""
    out = []
    for m in re.finditer(r"\b(function|task)\b.*?\bend(?:function|task)\b", b, re.S):
        out.append((m.start(), m.end()))
    for m in re.finditer(r"\b(?:always_ff|always_comb|always_latch|always|initial|final)\b", b):
        i = m.end()
        bm = re.compile(r"\bbegin\b|;").search(b, i)
        if not bm:
            continue
        if bm.group(0) == ";":
            out.append((m.start(), bm.end()))
            continue
        depth, j = 0, bm.start()
        for t in re.finditer(r"\b(begin|end)\b", b[j:]):
            depth += 1 if t.group(1) == "begin" else -1
            if depth == 0:
                out.append((m.start(), j + t.end()))
                break
    return out


def stmt_end(b, p):
    depth = 0
    for i in range(p, len(b)):
        c = b[i]
        if c in "([{":
            depth += 1
        elif c in ")]}":
            if depth == 0:
                return None
            depth -= 1
        elif c == ";" and depth == 0:
            return i
    return None


def parts(b, a, z):
    """(start, end, eq) for each depth-0 comma part of b[a:z]; eq is the
    position of its value's `=`, or None."""
    out, depth, s, eq = [], 0, a, None
    for i in range(a, z):
        c = b[i]
        if c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
        elif depth == 0 and c == "," :
            out.append((s, i, eq))
            s, eq = i + 1, None
        elif depth == 0 and c == "=" and eq is None and b[i - 1] not in "=<>!" \
                and b[i + 1:i + 2] != "=":
            eq = i
    out.append((s, z, eq))
    return out


def in_port_list(b, p):
    """Whether the keyword at p sits in an ANSI port list, after a direction."""
    depth, i = 0, p - 1
    while i >= 0:
        c = b[i]
        if c in ")]}":
            depth += 1
        elif c in "([{":
            if depth == 0:
                break
            depth -= 1
        elif c == ";" and depth == 0:
            return False
        i -= 1
    seg = b[max(i, 0):p]
    last = seg.split(",")[-1]
    return bool(re.search(r"\b(?:input|output|inout|ref)\b", last)) or \
        (i >= 0 and re.search(r"\b(?:input|output|inout|ref)\b", seg) is not None)


def line_start(t, p):
    return t.rfind("\n", 0, p) + 1


def rewrite(text, design=True):
    """(new text, [notes]) for one file."""
    b = blank(text)
    edits, notes = [], []          # (start, end, replacement)
    mods = module_spans(b)
    procs = proc_ranges(b)
    in_mod = lambda p: any(a <= p < z for a, z in mods)
    in_proc = lambda p: any(a <= p < z for a, z in procs)
    taken = set()

    def macro_line(p):
        ls = line_start(b, p)
        le = text.find("\n", p)
        le = len(text) if le < 0 else le
        return text[ls:le].rstrip().endswith("\\")

    def split_decl(kw_s, kw_e, newkw, split_values, what):
        semi = stmt_end(b, kw_e)
        if semi is None:
            notes.append((kw_s, "no `;` after the %s declaration: left alone" % what))
            return
        if macro_line(kw_s) or "\\\n" in text[kw_s:semi]:
            notes.append((kw_s, "%s declaration in a macro body: rewrite it by hand" % what))
            return
        ps = parts(b, kw_e, semi)
        assigns = []
        if split_values:
            for s, z, eq in ps:
                if eq is None:
                    continue
                names = re.findall(r"\b([A-Za-z_]\w*)\b", re.sub(r"\[[^\]]*\]", " ", b[s:eq]))
                names = [n for n in names if n not in ("signed", "unsigned")]
                if not names:
                    continue
                expr = text[eq + 1:z].strip()
                assigns.append((names[-1], expr))
                # drop ` = expr`, and the space before it
                a = eq
                while a > s and text[a - 1] in " \t":
                    a -= 1
                edits.append((a, z, ""))
        if newkw is not None:
            edits.append((kw_s, kw_e, newkw))
        if assigns:
            ls = line_start(text, kw_s)
            indent = re.match(r"[ \t]*", text[ls:]).group(0)
            le = text.find("\n", semi)
            le = len(text) if le < 0 else le
            add = "".join("\n%sassign %s = %s;" % (indent, n, e) for n, e in assigns)
            edits.append((le, le, add))

    for m in V95_RE.finditer(b):
        kw_s, kw_e = m.start(), m.end()
        what = m.group(1)
        if in_port_list(b, kw_s):
            nxt = OTHER_TYPE.match(b, kw_e)
            if nxt:   # `wire logic` -> `logic`
                edits.append((kw_s, kw_e + len(nxt.group(0)) - len(nxt.group(0).lstrip()), ""))
            else:
                edits.append((kw_s, kw_e, "logic"))
            continue
        nxt = OTHER_TYPE.match(b, kw_e)
        if nxt and not nxt.group(0).strip() in ("signed", "unsigned"):
            newkw = ""     # `wire logic [3:0] x` -> `logic [3:0] x`
            end = kw_e
            while end < len(text) and text[end] in " \t":
                end += 1
            if what == "reg":
                edits.append((kw_s, end, ""))
                continue
            split_decl(kw_s, end, None, True, what)
            edits.append((kw_s, end, ""))
            continue
        if what == "reg":
            edits.append((kw_s, kw_e, "logic"))   # a value on a variable stays
            continue
        split_decl(kw_s, kw_e, "logic", True, what)
        taken.add(kw_s)
    if design:
        for m in INIT_RE.finditer(b):
            p = m.start(1)
            if not in_mod(p) or in_proc(p) or p in taken:
                continue
            ls = line_start(b, p)
            if re.search(r"\b(?:parameter|localparam|typedef|input|output|inout)\b", b[ls:p]):
                continue
            semi = stmt_end(b, m.end())
            if semi is None or not any(eq for _, _, eq in parts(b, m.end(), semi)):
                continue
            split_decl(p, m.end(), None, True, m.group(1))
    edits.sort(key=lambda e: (e[0], e[1]))
    out, last = [], 0
    for s, z, r in edits:
        if s < last:
            continue   # overlapping: the first wins
        out.append(text[last:s])
        out.append(r)
        last = z
    out.append(text[last:])
    return "".join(out), notes


def is_design(path):
    rel = os.path.relpath(os.path.abspath(path), os.path.join(os.path.dirname(__file__), ".."))
    return not rel.startswith(("test/", "spike/"))


SELFTEST = [
    ("wire [3:0] a = x & y;\n",
     "logic [3:0] a;\nassign a = x & y;\n", True),
    ("  wire a = p, b, c = {q, r};  // why\n",
     "  logic a, b, c;  // why\n  assign a = p;\n  assign c = {q, r};\n", True),
    ("  (* keep *) wire [W-1:0] k_q = f(a, b == c);\n",
     "  (* keep *) logic [W-1:0] k_q;\n  assign k_q = f(a, b == c);\n", True),
    ("module m (input wire a, output reg q, input wire logic [1:0] s);\n",
     "module m (input logic a, output logic q, input logic [1:0] s);\n", True),
    ("  wire signed [7:0] d = a -\n      b;\n",
     "  logic signed [7:0] d;\n  assign d = a -\n      b;\n", True),
    ("  wire w;\n  reg r = 1'b0;\n", "  logic w;\n  logic r = 1'b0;\n", True),
    ("  logic s = e;\n  localparam logic P = 1'b1;\n  always_comb begin\n    t = u;\n  end\n",
     "  logic s;\n  assign s = e;\n  localparam logic P = 1'b1;\n  always_comb begin\n    t = u;\n  end\n", True),
    ("  logic s = e;\n", "  logic s = e;\n", False),     # a testbench keeps its value
    ("  // wire c = d;\n  $display(\"wire\");\n", "  // wire c = d;\n  $display(\"wire\");\n", True),
    ("  wire [1:0] q = sel ? a : b, r = (x <= y);\n",
     "  logic [1:0] q, r;\n  assign q = sel ? a : b;\n  assign r = (x <= y);\n", True),
    ("`define M(N) \\\n  wire N``_ok = 1'b1\n", "`define M(N) \\\n  wire N``_ok = 1'b1\n", True),
]


def selftest():
    bad = 0
    for src, want, design in SELFTEST:
        body = src if src.startswith(("module", "`define")) else "module t;\n" + src + "endmodule\n"
        w = want if src.startswith(("module", "`define")) else "module t;\n" + want + "endmodule\n"
        got, _ = rewrite(body, design)
        if got != w:
            bad += 1
            print("selftest: FAIL\n--- input\n%s--- want\n%s--- got\n%s" % (body, w, got))
    print("split-decl-init selftest: %d case(s), %d failed" % (len(SELFTEST), bad))
    return 1 if bad else 0


def main(argv):
    if "--selftest" in argv:
        return selftest()
    check = "--check" in argv
    files = [a for a in argv if not a.startswith("--")]
    changed = 0
    for f in files:
        text = open(f).read()
        new, notes = rewrite(text, is_design(f))
        for p, msg in notes:
            print("%s:%d: %s" % (f, text.count("\n", 0, p) + 1, msg))
        if new != text:
            changed += 1
            if check:
                print("%s: would change" % f)
            else:
                open(f, "w").write(new)
                print("%s: rewritten" % f)
    return 1 if (check and changed) else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
