# n = 2 variant (WA rev 142 (1), stacked per rev 143 (d)): the eligibility the
# decisions read is computed from the rows (V(t-1)), not from V, and then
# registered by mkd: the apply leaves the eligibility path.
import re, sys
s = open(sys.argv[1]).read()
a = s.index("  // ---- decodes of V\n"); b = s.index("  // ======== the cycle's decisions, on V")
seg = s[a:b]
rows = "cst crm crs crst cprv cow cfp cap cbp cd0 ct1 cpl rdy t1v t1k t1c t1h t1o srt ssf scp scs pf pfc prs mig unx".split()
for r in rows:
    seg = re.sub(r"\b%s_v_ca02h\b" % r, "%s_q_ca02h" % r, seg)
seg = re.sub(r"so_v_ca02h\[c\]\[(\w+)\]", r"(cst_q_ca02h[c] == 3'(\1))", seg)
assert "_v_ca02h" not in seg, re.findall(r"\w+_v_ca02h", seg)
s = s[:a] + seg + s[b:]
open(sys.argv[2], "w").write(s)
