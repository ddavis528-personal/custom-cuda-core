# Option D timing variant of rau_ctx: every net the apply region (V and the
# event one-hots, lines A..B) defines and the decisions read becomes a flop
# (<name>_D), so the decisions, sends and outputs read flops (rows written
# through, eligibility registered). The row loads keep the unregistered V:
# that is D's write path. Timing only; the function is a cycle late.
import re, sys
src, out = sys.argv[1], sys.argv[2]
L = open(src).read().split("\n")
def find(pat):
    return next(i for i, l in enumerate(L) if pat in l)
A = find("// ======== apply(): the view V(t)")
B = find("// ======== the cycle's decisions, on V")
R0 = find("// ======== the rows load their V when an event names them")
R1 = find("// ======== held directly: the trigger")
E = max(i for i, l in enumerate(L) if l.startswith("endmodule"))
decl = {}
for i in range(A, B):
    l = L[i]
    m = re.match(r"^\s*(wire|logic)\s*(\[[^\]]*\])?\s*(.*);", l)
    if not m: continue
    pk = m.group(2) or ""
    body = m.group(3)
    body = re.sub(r"=.*$", "", body) if m.group(1) == "wire" else body
    for part in body.split(","):
        mm = re.match(r"\s*(\w+_ca02h)\s*(\[[^\]]*\])?", part)
        if mm: decl[mm.group(1)] = (pk, mm.group(2) or "")
# only those the later regions read
later = "\n".join(L[B:R0] + L[R1:E])
used = [n for n in decl if re.search(r"\b" + n + r"\b", later)]
for i in list(range(B, R0)) + list(range(R1, E)):
    if "D:now" in L[i]: continue   # a check of the rows against their own cycle's counts
    for n in used:
        L[i] = re.sub(r"\b" + n + r"\b", n.replace("_ca02h", "_D_ca02h"), L[i])
add = ["  // ---- option D probe: V and the eligibility as flops"]
for n in used:
    pk, up = decl[n]
    add.append("  logic %s %s %s;" % (pk, n.replace("_ca02h", "_D_ca02h"), up))
add.append("  always_ff @(posedge rau_core_clk) begin")
for n in used:
    up = decl[n][1]
    if up:
        add.append("    for (int k = 0; k < %s; k++) %s[k] <= %s[k];" % (up.strip("[]"), n.replace("_ca02h", "_D_ca02h"), n))
    else:
        add.append("    %s <= %s;" % (n.replace("_ca02h", "_D_ca02h"), n))
add.append("  end")
L = L[:B] + add + L[B:]
open(out, "w").write("\n".join(L))
print(len(used), "nets registered:", " ".join(sorted(used)))
