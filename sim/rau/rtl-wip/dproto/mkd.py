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
# Clock gating (step 124, CG-1..CG-4): each copy loads only when its value
# can change. ROW: a function of context c's row V alone, which equals the
# row while row_en[c] is low, so it loads with the row (and through reset).
# EN: a copy of a register's V, loaded with that register's enable. XOR: a
# registered function of flops, loaded when it differs. The rest (FREE) are
# a few flops, clocked every cycle.
ROW = ["crst_v_ca02h", "cprv_v_ca02h", "cfp_v_ca02h", "cap_v_ca02h", "cbp_v_ca02h", "cd0_v_ca02h",
       "ct1_v_ca02h", "cpl_v_ca02h", "isf_ca02h", "isq_ca02h", "isa_ca02h", "live_ca02h",
       "epb_ca02h", "eob_ca02h", "rdy_v_ca02h"]   # rdy_v: step 127, rdy_q loads with the row
EN = {"t1v_v_ca02h": "t1_en_ca02h", "srt_v_ca02h": "slr_en_ca02h",
      "ssf_v_ca02h": "slr_en_ca02h",   # sag_v: its register keeps sat1(V), so XOR
      # step 125 (CG-5: adm_s): sfc is of the slot rows' V alone; eqb also of a
      # row's V and of ccta_q, which aev_q (admc a cycle on) marks as loaded
      "sfc_ca02h": "sl_en_ca02h", "eqb_ca02h": "(|row_en_ca02h) | sl_en_ca02h | aev_q_ca02h"}
XOR = ["qsf_ca02h", "qspk_ca02h", "qspd_ca02h", "qsr_ca02h", "qsd_ca02h", "qsdx_ca02h",
       "htd_ca02h", "hts_ca02h", "htm_ca02h", "hkd_ca02h", "hke_ca02h", "had_ca02h", "hfrf_ca02h",
       "rdl_ca02h", "sag_v_ca02h"]
import os
_off = os.environ.get("CGOFF", "").split(",")
if "ROW" in _off: ROW = []
if "EN" in _off: EN = {}
for _k in os.environ.get("ENOFF", "").split(","): EN.pop(_k, None)
if "XOR" in _off: XOR = []
D = lambda n: n.replace("_ca02h", "_D_ca02h")
def ld(n, idx=""):
    up = decl[n][1]
    if up and not idx:
        return "for (int k = 0; k < %s; k++) %s[k] <= %s[k];" % (up.strip("[]"), D(n), n)
    return "%s%s <= %s%s;" % (D(n), idx, n, idx)
rows = [n for n in used if n in ROW]
add.append("  logic [NW-1:0] dvr_en_ca02h;   // a row's copies: with the row, and through reset")
add.append("  assign dvr_en_ca02h = {NW{rst_r02h}} | row_en_ca02h;")
add.append("  for (genvar c = 0; c < NW; c++) begin : g_dvr")
add.append("    always_ff @(posedge rau_core_clk) begin")
add.append("      if (dvr_en_ca02h[c]) begin")
for n in rows:
    add.append("        " + ld(n, "[c]"))
add.append("      end")
add.append("    end")
add.append("  end")
for n in used:
    if n in ROW: continue
    if n in EN:
        en = n[:-len("_ca02h")].replace("_", "") + "dv_en_ca02h"
        add.append("  logic %s;   // with its register, and through reset" % en)
        add.append("  assign %s = rst_r02h | %s;" % (en, EN[n]))
        add.append("  always_ff @(posedge rau_core_clk) begin")
        add.append("    if (%s) %s" % (en, ld(n)))
        add.append("  end")
    elif n in XOR:
        b = n[:-len("_ca02h")]
        en = b + "dv_en_ca02h"
        if decl[n][1]:
            add.append("  logic %s;" % en)
            add.append("  always_comb begin")
            add.append("    %s = 1'b0;" % en)
            add.append("    for (int k = 0; k < %s; k++) %s |= %s[k] != %s[k];" % (decl[n][1].strip("[]"), en, n, D(n)))
            add.append("  end")
        else:
            add.append("  logic %s;" % en)
            add.append("  assign %s = |(%s ^ %s);" % (en, n, D(n)))
        add.append("  always_ff @(posedge rau_core_clk) begin")
        add.append("    if (%s) %s" % (en, ld(n)))
        add.append("  end")
    else:
        add.append("  always_ff @(posedge rau_core_clk) " + ld(n))
L = L[:B] + add + L[B:]
open(out, "w").write("\n".join(L))
print(len(used), "nets registered:", " ".join(sorted(used)))
