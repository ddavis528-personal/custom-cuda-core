#!/usr/bin/env python3
"""Move each module-level declaration up to just before its first use
(CCV-L30: declare before use), after tools/split-decl-init.py has made every
declaration a bare `logic` (CCV-L31). The netlist does not change: only
declarations move, never a statement.

    python3 hoist.py in.sv out.sv

A declaration is a line at the module's own indent (two spaces) that starts,
after an optional (* ... *) attribute, with `logic` and carries no `=`. It
moves before the top-level item (an assign, an always block, an instance)
that first names one of its nets, in the same `ifdef branch as itself, and
never above a localparam or net its own dimensions name.
"""
import re
import sys

ID = re.compile(r"[A-Za-z_]\w*")
DECL = re.compile(r"^  (?:\(\*[^*]*\*\)\s*)?logic\b")
LPARAM = re.compile(r"^  localparam\b")
KEYWORDS = {"logic", "signed", "unsigned", "localparam", "int", "bit"}


def code(line):
    return line.split("//", 1)[0]


def names_declared(line):
    """The names a line's declarations introduce (several may share a line)."""
    out = []
    for part in code(line).split(";"):
        if part.strip():
            out += names_one(part)
    return out


def names_one(c):
    c = re.sub(r"\(\*[^*]*\*\)", " ", c)
    c = c.strip().rstrip(";")
    c = re.sub(r"^(localparam\s+)?(logic|int|bit)?\s*(signed|unsigned)?\s*", "", c)
    if c.startswith("localparam"):
        c = c[len("localparam"):]
    c = re.sub(r"\[[^\]]*\]", " ", c)    # packed and unpacked dims
    if "=" in c:                          # a localparam: its name precedes '='
        c = c.split("=", 1)[0]
        toks = ID.findall(c)
        return toks[-1:] if toks else []
    return [t for t in (x.strip() for x in c.split(",")) if ID.fullmatch(t)]


def dims_names(line):
    c = code(line)
    return set(ID.findall(" ".join(re.findall(r"\[([^\]]*)\]", c)))) - KEYWORDS


def ifdef_stacks(lines):
    st, out = [], []
    for i, l in enumerate(lines):
        s = l.strip()
        if s.startswith("`ifdef") or s.startswith("`ifndef"):
            out.append(tuple(st))
            st.append((i, 0))
            continue
        if s.startswith("`else") or s.startswith("`elsif"):
            st[-1] = (st[-1][0], st[-1][1] + 1)
            out.append(tuple(st))
            continue
        if s.startswith("`endif"):
            st.pop()
            out.append(tuple(st))
            continue
        out.append(tuple(st))
    return out


def item_start(lines, i):
    """The first line of the top-level item that holds line i."""
    while i > 0:
        l = lines[i]
        if l.startswith("  ") and not l.startswith("   ") and l.strip() and not l.lstrip().startswith("`"):
            s = code(l).strip()
            if not re.match(r"^(end\b|endcase\b|endfunction\b|endgenerate\b|else\b|\)|\.|\{|\}|[|&^+\-?:]|`)", s):
                return i
        i -= 1
    return i


def hoist_module(lines):
    """lines: a module's body (after its port list, before endmodule)."""
    changed = True
    passes = 0
    while changed and passes < 100000:
        changed = False
        passes += 1
        stacks = ifdef_stacks(lines)
        decl_at = {}
        for i, l in enumerate(lines):
            if (DECL.match(l) and "=" not in code(l)) or LPARAM.match(l):
                for n in names_declared(l):
                    decl_at.setdefault(n, i)
        toks = [set() if (DECL.match(l) and "=" not in code(l)) else set(ID.findall(code(l)))
                for l in lines]           # a declaration is no use (an `ifdef pair)

        def sibling(a, b):
            """a and b sit in different branches of one `ifdef."""
            da = dict(a)
            return any(k in da and da[k] != v for k, v in b)
        for i, l in enumerate(lines):
            if not (DECL.match(l) and "=" not in code(l)):
                continue
            ns = set(names_declared(l))
            uses = [k for k in range(i) if toks[k] & ns and not sibling(stacks[i], stacks[k])][:1]
            if not uses:
                continue
            j = item_start(lines, min(uses))
            while j > 0 and stacks[j] != stacks[i]:
                j = item_start(lines, j - 1)
            floor = max([decl_at[d] for d in dims_names(l) if d in decl_at] + [-1])
            if j <= floor:
                j = floor + 1
            if j >= i:
                continue
            left = stacks[j] != stacks[i]
            moved = lines.pop(i)
            lines.insert(j, moved)
            if left:   # out of its `ifdef: a sibling branch's like declaration goes
                key = re.sub(r"\s+", " ", code(moved)).strip()
                lines[:] = [x for k, x in enumerate(lines) if k == j or not (
                    DECL.match(x) and re.sub(r"\s+", " ", code(x)).strip() == key)]
            changed = True
            break
    if changed:
        sys.exit("hoist.py: no fixed point")
    return lines


def main():
    src, dst = sys.argv[1:3]
    lines = open(src).read().split("\n")
    out, i = [], 0
    while i < len(lines):
        out.append(lines[i])
        if lines[i].startswith("module "):
            i += 1
            while not lines[i - 1].rstrip().endswith(");"):
                out.append(lines[i])
                i += 1
            j = i
            while not lines[j].startswith("endmodule"):
                j += 1
            out.extend(hoist_module(lines[i:j]))
            i = j
            continue
        i += 1
    open(dst, "w").write("\n".join(out))


if __name__ == "__main__":
    main()
