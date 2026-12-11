# add a 1-bit output dbg_<n> = |<n> for each named net (OR-reduced: ~+3 NGD on vectors)
import sys, re
src, out, nets = sys.argv[1], sys.argv[2], sys.argv[3].split(",")
s = open(src).read()
m = re.search(r"\n\) \(\n", s)
ports = "".join("  output logic dbg_%s,\n" % n for n in nets)
s = s[:m.end()] + ports + s[m.end():]
i = s.rfind("endmodule")
s = s[:i] + "".join("  assign dbg_%s = |%s_ca02h;\n" % (n, n) for n in nets) + s[i:]
open(out, "w").write(s)
