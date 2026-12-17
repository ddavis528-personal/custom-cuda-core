#!/usr/bin/env python3
"""Shannon expansion of a late select on one deep net (step 99).

    shannon.py <sv> <var> <out> <first> [<out> <first> ...]

For each <out>, the combinational units between the line that first names
<first> and <out>'s own assign are scanned: every unit whose value depends
on <var> (directly or through another such unit) and lies in <out>'s cone
is copied twice, with <var> tied to 1'b1 and 1'b0 and each defined name
given a _w1/_w0 infix (SHANNON_TAG=v makes it _v1/_v0). <out>'s assign becomes `<var> ? <out>_w1 : <out>_w0`,
so <var>'s depth meets the cone one mux before the flop instead of at its
root. Logic-equivalent by construction; run before hoist.py, which places
the new declarations.
"""
import os
import re
import sys

TAG = os.environ.get("SHANNON_TAG", "w")   # the copies' infix: _<TAG>1/_<TAG>0

ID = re.compile(r"\b[A-Za-z_][A-Za-z0-9_$]*\b")


def units(lines, a, b):
    """The statements in lines[a:b] as (first, last, names defined, text)."""
    out, i = [], a
    while i < b:
        ln = lines[i]
        s = ln.strip()
        if s.startswith("`ifdef") or s.startswith("`ifndef"):
            j, depth = i, 0
            while True:
                t = lines[j].strip()
                if t.startswith("`ifdef") or t.startswith("`ifndef"):
                    depth += 1
                elif t.startswith("`endif"):
                    depth -= 1
                    if depth == 0:
                        break
                j += 1
            body = lines[i:j + 1]
            names = set()
            for t in body:
                m = re.match(r"\s*assign\s+(\w+)", t)
                if m:
                    names.add(m.group(1))
            out.append((i, j, names, body))
            i = j + 1
        elif s.startswith("assign "):
            j = i
            while not re.search(r";\s*(//.*)?$", lines[j]):
                j += 1
            m = re.match(r"\s*assign\s+(\w+)", ln)
            out.append((i, j, {m.group(1)}, lines[i:j + 1]))
            i = j + 1
        elif s.startswith("always_comb"):
            j = i
            if re.search(r"\bbegin\b", s):
                depth = 0
                while True:
                    t = re.sub(r"//.*", "", lines[j])
                    depth += len(re.findall(r"\bbegin\b", t)) - len(re.findall(r"\bend\b", t))
                    if depth == 0:
                        break
                    j += 1
            body = lines[i:j + 1]
            names = set()
            for t in body:
                for m in re.finditer(r"(\w+)(\s*\[[^\]]*\])*\s*=(?!=)", re.sub(r"//.*", "", t)):
                    if m.group(1) not in ("int", "c", "u", "i"):
                        names.add(m.group(1))
            out.append((i, j, names, body))
            i = j + 1
        else:
            i += 1
    return out


def decl_dims(text, name):
    for m in re.finditer(r"^\s*logic\s*((?:\[[^\]]*\]\s*)*)([^;=]*?)\b" + re.escape(name) +
                         r"\b\s*((?:\[[^\]]*\]\s*)*)[^;]*;", text, re.M):
        before = m.group(2)
        if re.search(r"\(|\b(assign|always)\b", before):
            continue
        return m.group(1).strip(), m.group(3).strip()
    sys.exit(f"shannon: no declaration for {name}")


def main():
    sv, var = sys.argv[1], sys.argv[2]
    pairs = list(zip(sys.argv[3::2], sys.argv[4::2]))
    text = open(sv).read()
    for out, first in pairs:
        lines = text.split("\n")
        a = next(k for k, l in enumerate(lines) if re.search(r"\b" + first + r"\b", l))
        b = next(k for k, l in enumerate(lines) if re.match(r"\s*assign\s+" + out + r"\b", l))
        us = units(lines, a, b + 1)
        defs = {}
        for u in us:
            for n in u[2]:
                defs[n] = u
        dep = set()
        changed = True
        while changed:
            changed = False
            for u in us:
                if u[2] <= dep:
                    continue
                ids = set(ID.findall(re.sub(r"//.*", "", "\n".join(u[3]))))
                if var in ids or (ids - u[2]) & dep:
                    dep |= u[2]
                    changed = True
        if out not in dep:
            sys.exit(f"shannon: {out} does not depend on {var}")
        cone, todo = set(), [out]
        while todo:
            n = todo.pop()
            if n in cone or n not in dep:
                continue
            cone.add(n)
            u = defs[n]
            todo += list(ID.findall(re.sub(r"//.*", "", "\n".join(u[3]))))
        cu = [u for u in us if u[2] & cone]
        names = set().union(*[u[2] for u in cu])
        inner = {n for u in cu for t in u[3] for n in names
                 if re.match(r"\s*logic\b.*\b" + n + r"\b", t)}
        emit = [f"  // {out} Shannon-expanded on {var} (shannon.py)"]
        for v in (1, 0):
            ren = {n: re.sub(r"_ca02h$", f"_{TAG}{v}_ca02h", n) for n in names}
            # a copy an earlier output on the same var already made is reused
            have = {n for n in names if re.search(r"\b" + ren[n] + r"\b", text)}
            for n in sorted(names - inner - have):
                pk, up = decl_dims(text, n)
                emit.append(f"  logic {pk} {ren[n]}{(' ' + up) if up else ''};".replace("logic  ", "logic "))
            for u in cu:
                if u[2] <= have:
                    continue
                assert not (u[2] & have), u[2]
                for t in u[3]:
                    t = re.sub(r"//.*", "", t).rstrip()
                    if not t:
                        continue
                    t = ID.sub(lambda m: f"1'b{v}" if m.group(0) == var else ren.get(m.group(0), m.group(0)), t)
                    emit.append(t)
        j = b
        while not re.search(r";\s*(//.*)?$", lines[j]):
            j += 1
        lines[b] = f"  assign {out} = {var} ? {ren[out].replace(f'_{TAG}0_', f'_{TAG}1_')} : {ren[out]};"
        del lines[b + 1:j + 1]
        lines[b:b] = emit
        text = "\n".join(lines)
    open(sv, "w").write(text)


if __name__ == "__main__":
    main()
