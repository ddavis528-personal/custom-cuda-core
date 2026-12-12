# Option D prototype of rau_ctx (timing): V-only decision terms move into the
# apply region (mkd.py then registers them), the free-slot pick runs on a
# context age matrix in free-slot order (ordm_q, replacing the ready order's
# old_q) from flop vectors, launch/restore/union minima in parallel, and an
# in-flight mask (ifm_q: last cycle's one-hot decisions) masks the candidates.
import sys, re
src, out = sys.argv[1], sys.argv[2]
L = open(src).read().split("\n")
def idx(s, start=0):
    for i in range(start, len(L)):
        if s in L[i]: return i
    raise SystemExit("not found: " + s)
def eq(s, start):
    for i in range(start, len(L)):
        if L[i] == s: return i
    raise SystemExit("not found: " + s)
def cut(a, b):          # remove [a, b] inclusive, return the lines
    global L
    seg = L[a:b + 1]; L = L[:a] + L[b + 1:]; return seg
moved = []
B = idx("// ======== the cycle's decisions, on V")
# decodes of V
a = idx("// ---- decodes of V", B); b = idx("wire [NW-1:0] live_ca02h = ~isf_ca02h;", a)
moved += cut(a, b)
# demotion V-only terms
for s in ["wire [NW-1:0] tgs_ca02h", "wire          ta_ca02h", "wire          tcrst_ca02h",
          "wire          tprv_ca02h", "wire          capx_ca02h", "wire          occ_ca02h",
          "wire          cnt_ca02h", "wire          plok_ca02h", "wire          wanted_ca02h",
          "wire          tlm_ca02h", "wire          tc0_ca02h", "wire          tc1_ca02h",
          "wire          tnw_ca02h"]:
    i = idx(s, B); moved += cut(i, i)
# the fallback's victim
a = idx("logic [NT-1:0] fbe_ca02h, fbv1_ca02h;", B); b = eq("  end", a)
moved += cut(a, b)
a = idx("logic [NW-1:0]  fbvc_ca02h;", B); b = eq("  end", a)
moved += cut(a, b)
for s in ["wire [NS-1:0] sfc_ca02h", "wire [NS-1:0] sfs1_ca02h", "wire          dir0_ca02h",
          "wire [NW-1:0] eqb_ca02h", "wire [NW-1:0] epb_ca02h", "wire [NW-1:0] eob_ca02h",
          "wire          anyq_ca02h", "wire [NT-1:0]  tfr_ca02h", "wire [NT-1:0]  tsl1_ca02h",
          "wire           tfnd_ca02h", "wire [NP-1:0]  bpl1_ca02h", "wire [WPL-1:0] bpl_ca02h"]:
    i = idx(s, B); moved += cut(i, i)
# the slot-order minimum goes: memqf/oslf, minord, the candidate block
a = idx("logic [NS*NW-1:0] memqf_ca02h;", B); b = idx("wire [NW-1:0]  fbrs_ca02h", a) - 1
cut(a, b)
pick = """  // the free-slot order from flops (ordm_q): the minimum of a set has no
  // member ahead of it; launch, restore and their union in parallel, the
  // credits and rok select (option D)
  function automatic logic [NW-1:0] mmin(input logic [NW-1:0] x, input logic [NW*NW-1:0] m);
    for (int c = 0; c < NW; c++) mmin[c] = x[c] & !(|(x & m[c*NW +: NW]));
  endfunction
  logic [NW*NW-1:0] ordf_ca02h;
  always_comb for (int c = 0; c < NW; c++) ordf_ca02h[c*NW +: NW] = ordm_q_ca02h[c];
  wire [NW-1:0] xq_ca02h = eqb_ca02h & ~ifm_q_ca02h;
  wire [NW-1:0] xp_ca02h = epb_ca02h & ~ifm_q_ca02h;
  wire [NW-1:0] mq_ca02h = mmin(xq_ca02h, ordf_ca02h);
  wire [NW-1:0] mp_ca02h = mmin(xp_ca02h, ordf_ca02h);
  wire [NW-1:0] mu_ca02h = mmin(xq_ca02h | xp_ca02h, ordf_ca02h);
  logic [NW-1:0] mx_ca02h, mo_ca02h;
  always_comb begin
    if (SLOT_ORD == 2)      mx_ca02h = (lcr_ca02h & rok_ca02h) ? mu_ca02h : lcr_ca02h ? mq_ca02h : rok_ca02h ? mp_ca02h : '0;
    else if (SLOT_ORD == 1) mx_ca02h = (rok_ca02h & (|xp_ca02h)) ? mp_ca02h : lcr_ca02h ? mq_ca02h : '0;
    else                    mx_ca02h = (lcr_ca02h & (|xq_ca02h)) ? mq_ca02h : rok_ca02h ? mp_ca02h : '0;
    mo_ca02h = PROV ? mmin(eob_ca02h & ~ifm_q_ca02h, ordf_ca02h) : '0;
  end"""
i = idx("wire [NW-1:0]  fbrs_ca02h", B); L[i:i] = pick.split("\n")
i = idx("wire           res_ca02h", B)
L[i] = "  wire           res_ca02h  = fbr_q_ca02h & !t1v_v_ca02h[fbrt_q_ca02h] & (|(fbrs_ca02h & (({NW{lcr_ca02h}} & xq_ca02h) | ({NW{rok_ca02h}} & xp_ca02h))));"
# put the moved terms in the apply region, before the decisions
B = idx("// ======== the cycle's decisions, on V")
L[B:B] = ["  // ---- option D: the decisions' V-only terms, registered by mkd.py"] + moved + [""]
# the ready order becomes the free-slot order matrix
i = idx("logic [NW-1:0]   old_q_ca02h  [NW];")
L[i] = "  logic [NW-1:0]   ordm_q_ca02h [NW];     // ordm[c][j]: j is ahead of c in the free-slot order\n  logic [NW-1:0]   ifm_q_ca02h;           // option D: last cycle's one-hot decisions"
a = idx("logic [NW-1:0] old_v_ca02h [NW];"); cut(a, a + 4)
a = idx("// the ready order's row: a joiner loads"); cut(a, a + 4)
# fallback head by the free-slot order
i = idx("hdo_ca02h[c] = ord_ca02h[c] & !(|(old_v_ca02h[c] & ord_ca02h));")
L[i] = "      hdo_ca02h[c] = ord_ca02h[c] & !(|(ordm_q_ca02h[c] & ord_ca02h));"
# the matrix loads at the admission; the in-flight mask every cycle
i = idx("        sya_q_ca02h[s] <= syg_ca01h[s * NS +: NS];")
i = eq("  end", i) + 1
L[i:i] = """  always_ff @(posedge rau_core_clk)
    if (ad_en_ca02h)
      for (int c = 0; c < NW; c++)
        for (int j = 0; j < NW; j++)
          if (adm_m_ca01h[c]) ordm_q_ca02h[c][j] <= adm_m_ca01h[j] ? (j < c) : syg_ca01h[32'(ccta_q_ca02h[j]) * NS + 32'(adm_s_ca01h)];
          else if (adm_m_ca01h[j]) ordm_q_ca02h[c][j] <= syg_ca01h[32'(adm_s_ca01h) * NS + 32'(ccta_q_ca02h[c])];
  always_ff @(posedge rau_core_clk)
    ifm_q_ca02h <= dmx_ca02h | fr1_ca02h | act1_ca02h | pick_ca02h | ({NW{bfnd_ca02h}} & bw1_ca02h) | d0s_ca02h;""".split("\n")
# ---- step 2: one-hot event flops, a per-context grid flop, rok from early wants
s = "\n".join(L)
def rep(a, b, n=1):
    global s
    if s.count(a) != n: raise SystemExit("count %d != %d: %s" % (s.count(a), n, a))
    s = s.replace(a, b)
oh = {"hdm": "{NW{dmd_ca02h}} & dmx_ca02h", "hfr": "fr1_ca02h", "hac": "act1_ca02h",
      "hpk": "pick_ca02h", "hbd": "{NW{bfnd_ca02h}} & bw1_ca02h",
      "hd0": "{NW{mg_w_ca02h & !d1v_ca02h}} & mgsel_ca02h"}
tk = {"htd": ("tdr_ca02h", "drw_ca01h"), "hts": ("tst_ca02h & ex_ca01h", "stw_ca01h"),
      "htm": ("tmd_ca02h", "mdw_ca01h"), "hty": ("tsy_ca02h", "syw_ca01h"), "htr": ("tmr_ca02h", "mrw_ca01h")}
for h in list(oh) + list(tk):
    s = re.sub(r"      %s_ca02h\[c\] = .*;\n" % h, "      %s_ca02h[c] = %s_q_ca02h[c];\n" % (h, h), s, count=1)
decl = "  logic [NW-1:0] " + ", ".join(h + "_q_ca02h" for h in list(oh) + list(tk)) + ";\n"
ff = "  always_ff @(posedge rau_core_clk) begin\n"
for h, e in oh.items(): ff += "    %s_q_ca02h <= %s;\n" % (h, e)
for h, (v, w) in tk.items(): ff += "    for (int c = 0; c < NW; c++) %s_q_ca02h[c] <= %s & (%s == WW'(c));\n" % (h, v, w)
ff += "  end\n"
rep("  // ======== apply(): the view V(t), the model's M(t) =========================\n",
    "  // option D: the events one-hot, as flops\n" + decl + ff +
    "  // ======== apply(): the view V(t), the model's M(t) =========================\n")
# the kill's mask from a per-context grid flop
rep("  logic [WW-1:0]   tgw_q_ca02h;\n", "  logic [WW-1:0]   tgw_q_ca02h;\n  logic [WGE-1:0]  cgr_q_ca02h [NW];      // option D: each context's grid, at its admission\n")
rep("(live_ca02h[c] & ((kkind_ca01h != 3'b000) | shit_ca02h[ccta_q_ca02h[c]]))",
    "(live_ca02h[c] & ((kkind_ca01h != 3'b000) | kph_ca01h[cgr_q_ca02h[c]]))")
rep("        cwic_q_ca02h[c] <= adm_m_ca01h[c] ? wk_ca01h[c]  : cwic_q_ca02h[c];\n",
    "        cwic_q_ca02h[c] <= adm_m_ca01h[c] ? wk_ca01h[c]  : cwic_q_ca02h[c];\n        cgr_q_ca02h[c]  <= adm_m_ca01h[c] ? adm_g_ca01h  : cgr_q_ca02h[c];\n")
# rok: the view's count, last cycle's demote (in flight) and this cycle's potential one
rep("  wire [2:0]    infl_ca02h = mig_v_ca02h + 3'(dmd_ca02h);",
    "  wire [2:0]    infl_ca02h = mig_v_ca02h + 3'(edmv_q_ca02h) + 3'(tgv_q_ca02h | fbpot_ca02h);")

# ---- step 3: wants from the event registers, credits count the in-flight send,
# the fallback compare as a flag, prefix incrementers, kill-end counts a cycle late
for a, b in [(".want(ao_w_ca02h)", ".want(eaov_q_ca02h)"), (".want(dm_w_ca02h)", ".want(edmv_q_ca02h)"),
             (".want(sy_w_ca02h)", ".want(esyv_q_ca02h)"), (".want(mcw_ca02h)", ".want(mcv_q_ca02h)")]:
    rep(a, b)
rep(".want(mg_w_ca02h)", ".want(emgv_q_ca02h)", 3)
rep("  assign aocr_q_ca02h = aothr_ca02h; assign dmcr_q_ca02h = dmthr_ca02h; assign sycr_q_ca02h = sythr_ca02h; assign mccr_q_ca02h = mcthr_ca02h;",
    "  logic mcv_q_ca02h;\n  always_ff @(posedge rau_core_clk) mcv_q_ca02h <= mcw_ca02h;\n"
    "  assign aocr_q_ca02h = eaov_q_ca02h ? {1'b0, aothr_ca02h[1]} : aothr_ca02h;\n"
    "  assign dmcr_q_ca02h = edmv_q_ca02h ? {1'b0, dmthr_ca02h[1]} : dmthr_ca02h;\n"
    "  assign sycr_q_ca02h = esyv_q_ca02h ? {1'b0, sythr_ca02h[1]} : sythr_ca02h;\n"
    "  assign mccr_q_ca02h = mcv_q_ca02h ? {1'b0, mcthr_ca02h[1]} : mcthr_ca02h;")
rep("  assign flcr_q_ca02h = flthr_ca02h; assign rmcr_q_ca02h = rmthr_ca02h; assign fmcr_q_ca02h = fmthr_ca02h; assign pmcr_q_ca02h = pmthr_ca02h;",
    "  assign flcr_q_ca02h = flthr_ca02h;\n"
    "  assign rmcr_q_ca02h = emgv_q_ca02h ? {1'b0, rmthr_ca02h[1]} : rmthr_ca02h;\n"
    "  assign fmcr_q_ca02h = emgv_q_ca02h ? {1'b0, fmthr_ca02h[1]} : fmthr_ca02h;\n"
    "  assign pmcr_q_ca02h = emgv_q_ca02h ? {1'b0, pmthr_ca02h[1]} : pmthr_ca02h;")
rep("(fbc_q_ca02h >= dt_ca01h)", "fbge_q_ca02h")
rep("  logic [WDT-1:0]  fbc_q_ca02h;\n", "  logic [WDT-1:0]  fbc_q_ca02h;\n  logic            fbge_q_ca02h;          // option D: fbc >= dt, as a flag\n")
rep("  always_ff @(posedge rau_core_clk)\n    ifm_q_ca02h <=", "  always_ff @(posedge rau_core_clk) fbge_q_ca02h <= (fbc_q_ca02h + WDT'(1)) >= dt_ca01h;\n  always_ff @(posedge rau_core_clk)\n    ifm_q_ca02h <=")
rep("    nkpl  = pc32(kpl_ca02h);\n    nkprs = pc32(kprs_ca02h);\n    nkmg  = pc32(kmg_ca02h);\n    nend  = pc32(hke_ca02h);\n",
    "    nkpl  = nkpl_q_ca02h; nkprs = nkprs_q_ca02h; nkmg = nkmg_q_ca02h; nend = nend_q_ca02h;\n")
rep("  logic [NP-1:0]  pf_v_ca02h;\n", "  logic [5:0] nkpl_q_ca02h, nkprs_q_ca02h, nkmg_q_ca02h, nend_q_ca02h;   // option D: the kill's end counted a cycle late\n"
    "  always_ff @(posedge rau_core_clk) begin\n    nkpl_q_ca02h <= pc32(kpl_ca02h); nkprs_q_ca02h <= pc32(kprs_ca02h);\n"
    "    nkmg_q_ca02h <= pc32(kmg_ca02h); nend_q_ca02h <= pc32(hke_ca02h);\n  end\n  logic [NP-1:0]  pf_v_ca02h;\n")
# counters: a prefix incrementer (inc 0, 1 or 2), saturating
rep("    wire [32:0] sum_ca02h = 33'(cnt_q_ca02h[i]) + 33'(cinc_ca02h[i]);",
    "    wire [32:0] sum_ca02h = inc2(cnt_q_ca02h[i], cinc_ca02h[i]);")
rep("  // ---- Counters (ocnt 0, 7-15)",
    """  function automatic logic [32:0] inc2(input logic [31:0] a, input logic [1:0] i);
    logic [32:0] r, b; logic p;
    b = {1'b0, a};
    r = b;
    for (int k = 1; k < 33; k++) begin
      p = (i == 2'd1) ? &(b | ~((33'(1) << k) - 33'(1)))
        : (i == 2'd2) ? ((k == 1) | &(b | ~(((33'(1) << k) - 33'(1)) & ~33'(1)))) : 1'b0;
      r[k] = b[k] ^ p;
    end
    r[0] = b[0] ^ (i == 2'd1);
    inc2 = r;
  endfunction
  // ---- Counters (ocnt 0, 7-15)""")

# ---- step 4: ooe_alloc's send from the one-hot event flops (encode in the send stage)
a0 = s.index("  // ooe_alloc: a free, an activate, a pick")
a1 = s.index("  // syu_alloc's warp and slot")
s = s[:a0] + s[a1:]
rep("      eaov_q_ca02h <= ao_w_ca02h;\n", "")
rep(" eaov_q_ca02h <= 1'b0;", "")
for n in ["eaov", "eaop", "eaow", "eaot", "eapv"]:
    s = re.sub(r"\b%s_q_ca02h\b" % n, "%s_s_ca02h" % n, s)
# the declarations are now the send stage's wires
rep("  logic            eaov_s_ca02h, eapv_s_ca02h;            // ooe_alloc; the pick provisional\n  logic [1:0]      eaop_s_ca02h;\n  logic [WW-1:0]   eaow_s_ca02h;\n  logic [WT1-1:0]  eaot_s_ca02h;\n",
    "  // option D: ooe_alloc's send, from the one-hot events (defined after them)\n  logic            eaov_s_ca02h, eapv_s_ca02h;\n  logic [1:0]      eaop_s_ca02h;\n  logic [WW-1:0]   eaow_s_ca02h;\n  logic [WT1-1:0]  eaot_s_ca02h;\n  logic [WT1-1:0]  tslq_q_ca02h;\n  logic            prov_q_ca02h;\n")
rep("  // ======== apply(): the view V(t), the model's M(t) =========================\n",
    """  wire [NW-1:0] ao1h_ca02h = hfr_q_ca02h | hac_q_ca02h | hpk_q_ca02h;
  always_comb begin
    eaov_s_ca02h = |ao1h_ca02h;
    eaop_s_ca02h = (|hfr_q_ca02h) ? 2'd0 : (|hac_q_ca02h) ? 2'd3 : (|(hpk_q_ca02h & qsq0_ca02h)) ? 2'd1 : 2'd2;
    eaow_s_ca02h = enc32(ao1h_ca02h);
    eaot_s_ca02h = tslq_q_ca02h;
    for (int c = 0; c < NW; c++) if (hfr_q_ca02h[c] | hac_q_ca02h[c]) eaot_s_ca02h = ct1_q_ca02h[c];
    eapv_s_ca02h = prov_q_ca02h;
  end
  logic [NW-1:0] qsq0_ca02h;
  always_comb for (int c = 0; c < NW; c++) qsq0_ca02h[c] = cst_q_ca02h[c] == SQ;
  always_ff @(posedge rau_core_clk) begin tslq_q_ca02h <= slot_ca02h; prov_q_ca02h <= prov_ca02h; end
  // ======== apply(): the view V(t), the model's M(t) =========================
""")
# hx from flops, early: a candidate under its credit
rep("  wire           hx_ca02h   = |mx_ca02h;", "  wire           hx_ca02h   = (lcr_ca02h & (|xq_ca02h)) | (rok_ca02h & (|xp_ca02h));")

# ---- step 4b: one-hot selects, not a binary index or a priority chain
rep("    eaop_s_ca02h = (|hfr_q_ca02h) ? 2'd0 : (|hac_q_ca02h) ? 2'd3 : (|(hpk_q_ca02h & qsq0_ca02h)) ? 2'd1 : 2'd2;\n",
    "    eaop_s_ca02h = {(|hac_q_ca02h) | (|(hpk_q_ca02h & ~qsq0_ca02h)), (|hac_q_ca02h) | (|(hpk_q_ca02h & qsq0_ca02h))};\n")
rep("    eaot_s_ca02h = tslq_q_ca02h;\n    for (int c = 0; c < NW; c++) if (hfr_q_ca02h[c] | hac_q_ca02h[c]) eaot_s_ca02h = ct1_q_ca02h[c];\n",
    "    eaot_s_ca02h = {WT1{|hpk_q_ca02h}} & tslq_q_ca02h;\n    for (int c = 0; c < NW; c++) eaot_s_ca02h = eaot_s_ca02h | ({WT1{hfr_q_ca02h[c] | hac_q_ca02h[c]}} & ct1_q_ca02h[c]);\n")
rep("  logic [NW-1:0] qsq0_ca02h;\n",
    """  logic [NW-1:0] qsq0_ca02h;
  logic [WT1-1:0] osct1_ca02h; logic [WPL-1:0] oscpl_ca02h; logic [WSL-1:0] oscta_ca02h;
  logic [4:0] oswic_ca02h; logic [1:0] oscxa_ca02h;
  always_comb begin
    osct1_ca02h = '0; oscpl_ca02h = '0; oscta_ca02h = '0; oswic_ca02h = '0; oscxa_ca02h = '0;
    for (int c = 0; c < NW; c++) begin
      osct1_ca02h = osct1_ca02h | ({WT1{ao1h_ca02h[c]}} & ct1_q_ca02h[c]);
      oscpl_ca02h = oscpl_ca02h | ({WPL{ao1h_ca02h[c]}} & cpl_q_ca02h[c]);
      oscta_ca02h = oscta_ca02h | ({WSL{ao1h_ca02h[c]}} & ccta_q_ca02h[c]);
      oswic_ca02h = oswic_ca02h | ({5{ao1h_ca02h[c]}} & cwic_q_ca02h[c]);
      oscxa_ca02h = oscxa_ca02h | ({2{ao1h_ca02h[c]}} & cxa_q_ca02h[c]);
    end
  end
""")
for a, b in [("ct1_q_ca02h[eaow_s_ca02h]", "osct1_ca02h"), ("cxa_q_ca02h[eaow_s_ca02h]", "oscxa_ca02h"),
             ("cpl_q_ca02h[eaow_s_ca02h]", "oscpl_ca02h"), ("ccta_q_ca02h[eaow_s_ca02h]", "oscta_ca02h"),
             ("cwic_q_ca02h[eaow_s_ca02h]", "oswic_ca02h"), ("qspk_ca02h[eaow_s_ca02h]", "(|(ao1h_ca02h & qspk_ca02h))")]:
    assert a in s, a
    s = s.replace(a, b)

# ---- step 5: the migration trio's payload from the one-hot events at its send
rep("  logic [WPL-1:0]  ebdp_q_ca02h;\n", """  logic [WPL-1:0]  ebdp_q_ca02h;
  logic [NW-1:0]   d1oh_q_ca02h;
  logic            mgb_q_ca02h;
  logic [WT1-1:0]  d1t_q_ca02h;
  logic [WPL-1:0]  d1p_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    d1oh_q_ca02h <= hpk_q_ca02h & ~qsq0_ca02h;
    mgb_q_ca02h  <= mgb_ca02h;
    d1t_q_ca02h  <= eaot_s_ca02h;
    d1p_q_ca02h  <= oscpl_ca02h;
  end
  logic [WW-1:0]   emgw_s_ca02h;
  logic [WT1-1:0]  emgt_s_ca02h;
  logic [WPL-1:0]  emgp_s_ca02h;
  logic            emgd_s_ca02h;
  always_comb begin
    emgd_s_ca02h = |d1oh_q_ca02h;
    emgw_s_ca02h = WW'(enc32(32'(d1oh_q_ca02h | hd0_q_ca02h)));
    emgt_s_ca02h = {WT1{emgd_s_ca02h}} & d1t_q_ca02h;
    emgp_s_ca02h = ({WPL{emgd_s_ca02h}} & d1p_q_ca02h) | ({WPL{mgb_q_ca02h}} & ebdp_q_ca02h);
    for (int c = 0; c < NW; c++) emgp_s_ca02h = emgp_s_ca02h | ({WPL{hd0_q_ca02h[c] & !mgb_q_ca02h}} & cpl_q_ca02h[c]);
  end
""")
s = s.replace(".pay_d({emgd_q_ca02h, emgw_q_ca02h})", ".pay_d({emgd_s_ca02h, emgw_s_ca02h})")
s = s.replace(".pay_d({emgd_q_ca02h, emgt_q_ca02h, emgw_q_ca02h})", ".pay_d({emgd_s_ca02h, emgt_s_ca02h, emgw_s_ca02h})")
rep(".pay_d({emgp_q_ca02h, emgd_q_ca02h, emgw_q_ca02h})", ".pay_d({emgp_s_ca02h, emgd_s_ca02h, emgw_s_ca02h})")
for n in ["emgw", "emgt", "emgd", "emgp"]:
    s = re.sub(r"\n      %s_q_ca02h <= \(\{.*\n" % n, "\n", s)

# ---- step 6: the launch and restore flags of the event as flops (from the pick)
rep("  wire fnv_ca02h = eaov_s_ca02h & (eaop_s_ca02h == 2'd1);", "  logic fnv_q_ca02h, d1v_q_ca02h;\n  wire fnv_ca02h = fnv_q_ca02h;")
rep("  wire d1v_ca02h = eaov_s_ca02h & (eaop_s_ca02h == 2'd2);", "  wire d1v_ca02h = d1v_q_ca02h;")
rep("  wire [WW-1:0]  pkw_ca02h  = enc32(pick_ca02h);\n",
    "  wire [WW-1:0]  pkw_ca02h  = enc32(pick_ca02h);\n  always_ff @(posedge rau_core_clk) begin fnv_q_ca02h <= |(pick_ca02h & isq_ca02h); d1v_q_ca02h <= |(pick_ca02h & ~isq_ca02h); end\n")

# ---- step 7: the apply's state one-hot (no encoded compare chain)
a0 = s.index("  logic [2:0]      cst_v_ca02h  [NW];")
a1 = s.index("      cst_v_ca02h[c] = st;") + len("      cst_v_ca02h[c] = st;")
blk = s[a0:a1]
blk = blk.replace("  logic [2:0]      cst_v_ca02h  [NW];", "  logic [2:0]      cst_v_ca02h  [NW];\n  logic [7:0]      so_v_ca02h   [NW];")
blk = blk.replace("      logic [2:0] st;", "      logic [7:0] st;")
blk = blk.replace("st = cst_q_ca02h[c];", "st = 8'(1) << cst_q_ca02h[c];")
blk = blk.replace("st = (eaop_s_ca02h == 2'd1) ? SA : SR;", "st = qsq0_ca02h[c] ? (8'(1) << SA) : (8'(1) << SR);")
blk = re.sub(r"\bst = (S[A-Z]+);", r"st = 8'(1) << \1;", blk)
blk = re.sub(r"\bst == (S[A-Z]+)\b", r"st[\1]", blk)
blk = blk.replace("      cst_v_ca02h[c] = st;", "      so_v_ca02h[c] = st;\n      cst_v_ca02h[c] = {st[4] | st[5] | st[6] | st[7], st[2] | st[3] | st[6] | st[7], st[1] | st[3] | st[5] | st[7]};")
assert "st ==" not in blk, blk[blk.index("st =="):][:80]
s = s[:a0] + blk + s[a1:]
for st in ["SF", "SQ", "SA", "SD", "SDX", "SPK", "SPD"]:
    s = re.sub(r"(\w+_ca02h\[c\]) *= cst_v_ca02h\[c\] == %s;" % st, r"\1 = so_v_ca02h[c][%s];" % st, s)

# ---- step 8: tier-1 context rows one-hot (no encode then decode)
rep("  logic [WW-1:0]   t1c_q_ca02h  [NT];\n", "  logic [WW-1:0]   t1c_q_ca02h  [NT];\n  logic [NW-1:0]   t1h_q_ca02h  [NT];\n  logic [NW-1:0]   t1h_v_ca02h  [NT];\n")
rep("rel_ca02h[u] = t1v_q_ca02h[u] & relm_ca02h[t1c_q_ca02h[u]];", "rel_ca02h[u] = t1v_q_ca02h[u] & (|(relm_ca02h & t1h_q_ca02h[u]));")
rep("      t1c_v_ca02h[u] = t1c_q_ca02h[u];\n", "      t1c_v_ca02h[u] = t1c_q_ca02h[u];\n      t1h_v_ca02h[u] = t1h_q_ca02h[u];\n")
rep("t1v_v_ca02h[u] = 1'b1; t1c_v_ca02h[u] = eaow_s_ca02h;", "t1v_v_ca02h[u] = 1'b1; t1c_v_ca02h[u] = eaow_s_ca02h; t1h_v_ca02h[u] = hpk_q_ca02h;")
rep("t1oh_ca02h[u][c] = t1v_v_ca02h[u] & (t1c_v_ca02h[u] == WW'(c));", "t1oh_ca02h[u][c] = t1v_v_ca02h[u] & t1h_v_ca02h[u][c];")
rep("begin t1c_q_ca02h[u] <= t1c_v_ca02h[u];", "begin t1c_q_ca02h[u] <= t1c_v_ca02h[u]; t1h_q_ca02h[u] <= t1h_v_ca02h[u];")

# ---- step 9: tier-1 age as an order matrix (no rank arithmetic, no compares)
rep("  logic [WT1-1:0]  t1r_q_ca02h  [NT];\n", "  logic [WT1-1:0]  t1r_q_ca02h  [NT];\n  logic [NT-1:0]   t1o_q_ca02h  [NT];   // t1o[u][v]: v ranks ahead of u\n  logic [NT-1:0]   t1o_v_ca02h  [NT];\n  logic [NT-1:0]   t1n_ca02h;\n")
rep("  always_comb begin\n    for (int u = 0; u < NT; u++) rel_ca02h[u]",
    """  always_comb begin
    for (int u = 0; u < NT; u++)
      t1n_ca02h[u] = ((|hac_q_ca02h) & act_u_ca02h == WT1'(u)) | ((|(hpk_q_ca02h & qsq0_ca02h)) & eaot_s_ca02h == WT1'(u));
    for (int u = 0; u < NT; u++) t1o_v_ca02h[u] = t1n_ca02h[u] ? (t1vk_ca02h & ~(NT'(1) << u)) : (t1o_q_ca02h[u] & ~t1n_ca02h);
  end
  always_comb begin
    for (int u = 0; u < NT; u++) rel_ca02h[u]""")
rep("if (v != u && fbe_ca02h[v] && t1r_v_ca02h[v] < t1r_v_ca02h[u]) fbv1_ca02h[u] = 1'b0;", "if (v != u && fbe_ca02h[v] && t1o_v_ca02h[u][v]) fbv1_ca02h[u] = 1'b0;")
rep("t1r_q_ca02h[u] <= t1r_v_ca02h[u];", "t1o_q_ca02h[u] <= t1o_v_ca02h[u];")

# ---- step 10: a popcount tree; the pick's slot one-hot; the counts floored once
rep("""    n = '0;
    for (int i = 0; i < 32; i++) n = n + 6'(v[i]);
    pc32 = n;""", """    logic [1:0] a [16]; logic [2:0] b [8]; logic [3:0] d [4]; logic [4:0] e [2];
    for (int i = 0; i < 16; i++) a[i] = 2'(v[2*i]) + 2'(v[2*i+1]);
    for (int i = 0; i < 8; i++)  b[i] = 3'(a[2*i]) + 3'(a[2*i+1]);
    for (int i = 0; i < 4; i++)  d[i] = 4'(b[2*i]) + 4'(b[2*i+1]);
    for (int i = 0; i < 2; i++)  e[i] = 5'(d[2*i]) + 5'(d[2*i+1]);
    n = 6'(e[0]) + 6'(e[1]);
    pc32 = n;""")
rep("  always_ff @(posedge rau_core_clk) begin tslq_q_ca02h <= slot_ca02h;",
    "  logic [NT-1:0] tsoh_q_ca02h;\n  always_ff @(posedge rau_core_clk) tsoh_q_ca02h <= res_ca02h ? (NT'(1) << fbrt_q_ca02h) : NT'(tsl1_ca02h);\n  always_ff @(posedge rau_core_clk) begin tslq_q_ca02h <= slot_ca02h;")
rep("((|(hpk_q_ca02h & qsq0_ca02h)) & eaot_s_ca02h == WT1'(u))", "((|(hpk_q_ca02h & qsq0_ca02h)) & tsoh_q_ca02h[u])")
rep("if (eaov_s_ca02h && (eaop_s_ca02h[0] ^ eaop_s_ca02h[1]) && eaot_s_ca02h == WT1'(u)) begin", "if ((|hpk_q_ca02h) && tsoh_q_ca02h[u]) begin")
# counts: one floor at the end (an underflow is an assertion, not a floor)
rep("""    p2 = (ebdv_q_ca02h && p1 != '0) ? p1 - (WPL+1)'(1) : p1;
    p3 = (drf_ca02h && p2 != '0) ? p2 - (WPL+1)'(1) : p2;
    prs_v_ca02h = (p3 > (WPL+1)'(nkprs)) ? WPL'(p3 - (WPL+1)'(nkprs)) : '0;""",
"""    begin
      logic signed [WPL+2:0] pa, pb;
      pa = $signed({2'b00, p1}) - $signed((WPL+3)'(nkprs));
      pb = pa - $signed((WPL+3)'(ebdv_q_ca02h)) - $signed((WPL+3)'(drf_ca02h));
      prs_v_ca02h = pb[WPL+2] ? '0 : WPL'(pb);
    end""")
rep("""    m1 = 4'(mig_q_ca02h) + 4'(edmv_q_ca02h);
    m2 = ((|hfrk_ca02h) | eac_ca02h) && m1 != '0 ? m1 - 4'd1 : m1;
    m3 = m2 + 4'(eaov_s_ca02h & (eaop_s_ca02h == 2'd2));
    m4 = (drf_ca02h && m3 != '0) ? m3 - 4'd1 : m3;
    mig_v_ca02h = (m4 > 4'(nkmg)) ? 3'(m4 - 4'(nkmg)) : '0;""",
"""    begin
      logic signed [7:0] ma, md, mb;
      ma = $signed(8'(mig_q_ca02h)) - $signed(8'(nkmg));
      md = $signed(8'(edmv_q_ca02h)) + $signed(8'(|(hpk_q_ca02h & ~qsq0_ca02h))) - $signed(8'((|hfrk_ca02h) | (|hac_q_ca02h))) - $signed(8'(drf_ca02h));
      mb = ma + md;
      mig_v_ca02h = mb[7] ? '0 : 3'(mb);
    end""")

# ---- step 11: pkon without kin (pkon is off while killing, and kin is 0 otherwise)
rep("  wire          pkon_ca02h = !afr_ca02h & !act_ca02h & aocr_q_ca02h[0] & !killing_ca01h & !dead_ca01h;",
    """  wire          afr0_ca02h = aocr_q_ca02h[0] & (|cfp_v_ca02h);
  wire          act0_ca02h = !afr0_ca02h & aocr_q_ca02h[0] & !dmd_ca02h & !syfr_ca02h & syl_ca02h & (|cap_v_ca02h);
  wire          pkon_ca02h = !afr0_ca02h & !act0_ca02h & aocr_q_ca02h[0] & !killing_ca01h & !dead_ca01h;""")

# ---- step 12: terms cheaper from the rows than registered from V (rows hold V(t-1))
dm = s.index("  // ======== the cycle's decisions, on V")
dm = s.index("\n", s.index("credit counts at the cycle's start", dm)) + 1
s = s[:dm] + """  // option D: from the rows (they hold V(t-1)), not registered from V
  wire [NP-1:0]  bplr1_ca02h = NP'(low32(32'(pf_q_ca02h)));
  wire [WPL-1:0] bplr_ca02h  = WPL'(enc32(32'(bplr1_ca02h)));
  wire           plokr_ca02h = pfc_q_ca02h > prs_q_ca02h;
  wire           tc0r_ca02h  = (tgl_q_ca02h | (DEMOTE == 1)) & !EVICT & (DEMOTE != 1) & !(unx_q_ca02h > (WW+1)'(NT)) & !(tgm_q_ca02h >= WMO'(MOT));
""" + s[dm:]
tail = s[dm:]
tail = re.sub(r"\bbpl_ca02h\b", "bplr_ca02h", tail)
tail = re.sub(r"\bplok_ca02h\b", "plokr_ca02h", tail)
tail = re.sub(r"\btc0_ca02h\b", "tc0r_ca02h", tail)
s = s[:dm] + tail
# mig: narrow, the restore flag from its flop
rep("""      logic signed [7:0] ma, md, mb;
      ma = $signed(8'(mig_q_ca02h)) - $signed(8'(nkmg));
      md = $signed(8'(edmv_q_ca02h)) + $signed(8'(|(hpk_q_ca02h & ~qsq0_ca02h))) - $signed(8'((|hfrk_ca02h) | (|hac_q_ca02h))) - $signed(8'(drf_ca02h));
      mb = ma + md;
      mig_v_ca02h = mb[7] ? '0 : 3'(mb);""",
"""      logic signed [5:0] ma, md, mb;
      ma = (nkmg > 6'd15) ? -6'sd16 : $signed(6'(mig_q_ca02h)) - $signed(6'(nkmg));
      md = $signed(6'(edmv_q_ca02h)) + $signed(6'(d1v_q_ca02h)) - $signed(6'((|hfrk_ca02h) | (|hac_q_ca02h))) - $signed(6'(drf_ca02h));
      mb = ma + md;
      mig_v_ca02h = mb[5] ? '0 : 3'(mb);""")

# ---- step 13: WA rev 143 (ii): one-level static-priority grants over wants
# (rank K, FN, DT, FB; ooe_alloc FR > AC > PK; syu_alloc DT/FB > SF > AC > AD)
rep("""  wire          syl_ca02h  = dmd_ca02h ? sycr_q_ca02h[1] : sycr_q_ca02h[0];   // a syu_alloc credit left
  wire          syfr_ca02h = !dmd_ca02h & syl_ca02h & (|sfc_ca02h);""",
"""  wire          syl_ca02h  = sycr_q_ca02h[0];                     // (ii): a want reads its own credits
  wire          wsf_ca02h  = syl_ca02h & (|sfc_ca02h);
  wire          syfr_ca02h = wsf_ca02h & !dmd_ca02h;""")
rep("""  wire          act_ca02h  = !afr_ca02h & aocr_q_ca02h[0] & !dmd_ca02h & !syfr_ca02h & syl_ca02h & (|apk_ca02h);""",
"""  wire          wac_ca02h  = aocr_q_ca02h[0] & syl_ca02h & (|apk_ca02h);
  wire          act_ca02h  = wac_ca02h & !afr_ca02h & !dmd_ca02h & !wsf_ca02h;""")
rep("""  wire          mcw_ca02h  = (adm_v_ca01h | apq_q_ca02h) & !dmd_ca02h & !syfr_ca02h & !act_ca02h &
                             syl_ca02h & mccr_q_ca02h[0];""",
"""  wire          mcw_ca02h  = (adm_v_ca01h | apq_q_ca02h) & syl_ca02h & mccr_q_ca02h[0] &
                             !dmd_ca02h & !wsf_ca02h & !wac_ca02h;""")
rep("""  wire          act0_ca02h = !afr0_ca02h & aocr_q_ca02h[0] & !dmd_ca02h & !syfr_ca02h & syl_ca02h & (|cap_v_ca02h);""",
"""  wire          act0_ca02h = aocr_q_ca02h[0] & syl_ca02h & (|cap_v_ca02h);   // AC's want (kin-free: pkon is off while killing)""")

# ---- step 14: WA rev 142 (2): warp_in_cta from rau_admit as a field (no
# prefix popcount at rau_ctx's input); rev 142 (3): the in-flight mask is the
# event one-hots (no second register)
rep("  input  logic [NW-1:0]        adm_m_ca01h,\n", "  input  logic [NW-1:0]        adm_m_ca01h,\n  input  logic [NW*5-1:0]      adm_wk_ca01h,   // rau_admit: each admitted context's warp_in_cta\n")
a0 = s.index("  always_comb\n`ifdef CCV_MUT_CWIC_POPCNT")
a1 = s.index("`endif\n", a0) + len("`endif\n")
s = s[:a0] + "  always_comb for (int c = 0; c < NW; c++) wk_ca01h[c] = adm_wk_ca01h[c*5 +: 5];\n" + s[a1:]
rep("  logic [NW-1:0]   ifm_q_ca02h;           // option D: last cycle's one-hot decisions\n",
    "")
i = s.index("  logic [NW-1:0] hdm_q_ca02h, hfr_q_ca02h,")
i = s.index("\n", i) + 1
s = s[:i] + "  wire  [NW-1:0] ifm_q_ca02h = hdm_q_ca02h | hfr_q_ca02h | hac_q_ca02h | hpk_q_ca02h | hbd_q_ca02h | hd0_q_ca02h;   // in flight: the events\n" + s[i:]
s = re.sub(r"\n *always_ff @\(posedge rau_core_clk\)\n *ifm_q_ca02h <= [^\n]*\n", "\n", s)

# ---- step 15: (ii) makes the grants exclusive, so each kind's slot and warp
# are formed from its own candidates, and the grants pick them with an AND-OR
rep("""    sy_wp_ca02h = dmd_ca02h ? dm_wp_ca02h : act_ca02h ? enc32(act1_ca02h) : '0;
    sy_s_ca02h  = '0;
    if (dmd_ca02h | act_ca02h) begin
      for (int c = 0; c < NW; c++)
        if ((dmd_ca02h ? dmx_ca02h[c] : act1_ca02h[c])) sy_s_ca02h = sy_s_ca02h | ccta_q_ca02h[c];
    end else if (syfr_ca02h) sy_s_ca02h = WSL'(enc32(32'(sfs1_ca02h)));
    else sy_s_ca02h = adm_s_ca01h;""",
"""    logic [WSL-1:0] s_dm, s_ac;
    s_dm = '0;
    s_ac = '0;
    for (int c = 0; c < NW; c++) begin
      if (dmx_ca02h[c]) s_dm = s_dm | ccta_q_ca02h[c];
      if (apk1_ca02h[c]) s_ac = s_ac | ccta_q_ca02h[c];
    end
    sy_wp_ca02h = ({WW{dmd_ca02h}} & dm_wp_ca02h) | ({WW{act_ca02h}} & enc32(apk1_ca02h));
    sy_s_ca02h  = ({WSL{dmd_ca02h}} & s_dm) | ({WSL{act_ca02h}} & s_ac) |
                  ({WSL{syfr_ca02h}} & WSL'(enc32(32'(sfs1_ca02h)))) |
                  ({WSL{!(dmd_ca02h | syfr_ca02h | act_ca02h)}} & adm_s_ca01h);""")
rep("""  wire [NW-1:0] act1_ca02h = {NW{act_ca02h}} & low32(apk_ca02h);""",
"""  wire [NW-1:0] apk1_ca02h = low32(apk_ca02h);            // AC's candidate, before its grant
  wire [NW-1:0] act1_ca02h = {NW{act_ca02h}} & apk1_ca02h;""")

# ---- step 16: rev 142 (4): the kill-end counts from km_q a cycle ahead. The
# killed contexts' rows hold from the cycle after kv (every take is gated by
# kin), so the counts over km_q and the rows at kend's cycle are those at
# ekev's; they apply in ekev's cycle (the model's), not a cycle late.
rep("""  always_ff @(posedge rau_core_clk) begin
    nkpl_q_ca02h <= pc32(kpl_ca02h); nkprs_q_ca02h <= pc32(kprs_ca02h);
    nkmg_q_ca02h <= pc32(kmg_ca02h); nend_q_ca02h <= pc32(hke_ca02h);
  end""",
"""  wire [NW-1:0] kmq_ca02h  = km_q_ca02h & ~qsf_ca02h;
  always_ff @(posedge rau_core_clk) begin
    nkpl_q_ca02h  <= pc32(kmq_ca02h & ((qspk_ca02h & ~cbp_q_ca02h) | qspd_ca02h | qsr_ca02h));
    nkprs_q_ca02h <= pc32(kmq_ca02h & (qsd_ca02h | qsdx_ca02h | (qspk_ca02h & cbp_q_ca02h)));
    nkmg_q_ca02h  <= pc32(kmq_ca02h & (qsd_ca02h | qsdx_ca02h | qspk_ca02h | qsr_ca02h));
    nend_q_ca02h  <= pc32(kmq_ca02h);
  end""")
rep("""    nkpl  = nkpl_q_ca02h; nkprs = nkprs_q_ca02h; nkmg = nkmg_q_ca02h; nend = nend_q_ca02h;""",
"""    nkpl  = ekev_q_ca02h ? nkpl_q_ca02h : '0;  nkprs = ekev_q_ca02h ? nkprs_q_ca02h : '0;
    nkmg  = ekev_q_ca02h ? nkmg_q_ca02h : '0;  nend  = ekev_q_ca02h ? nend_q_ca02h : '0;""")

# ---- step 17: kin is the last AND (WA rev 143): each priority find runs over
# the kin-free candidates; a kind whose lowest candidate is in the kill loses
# the cycle (latency only, during a host kill; listed in (e))
rep("""  wire [NW-1:0] fpk_ca02h  = cfp_v_ca02h & ~kin_ca02h;
  wire          afr_ca02h  = aocr_q_ca02h[0] & (|fpk_ca02h);
  wire [NW-1:0] fr1_ca02h  = {NW{afr_ca02h}} & low32(fpk_ca02h);""",
"""  wire [NW-1:0] fpk1_ca02h = low32(cfp_v_ca02h);
  wire          afr_ca02h  = aocr_q_ca02h[0] & (|(fpk1_ca02h & ~kin_ca02h));
  wire [NW-1:0] fr1_ca02h  = {NW{afr_ca02h}} & fpk1_ca02h;""")
rep("""  wire [NW-1:0] apk_ca02h  = cap_v_ca02h & ~kin_ca02h;
  wire          wac_ca02h  = aocr_q_ca02h[0] & syl_ca02h & (|apk_ca02h);""",
"""  wire [NW-1:0] apk_ca02h  = cap_v_ca02h;
  wire          wac_ca02h  = aocr_q_ca02h[0] & syl_ca02h & (|(apk1_ca02h & ~kin_ca02h));""")
# apk1 must be declared before wac now
rep("""  wire [NW-1:0] apk1_ca02h = low32(apk_ca02h);            // AC's candidate, before its grant
""", "")
rep("""  wire [NW-1:0] apk_ca02h  = cap_v_ca02h;
""", """  wire [NW-1:0] apk_ca02h  = cap_v_ca02h;
  wire [NW-1:0] apk1_ca02h = low32(apk_ca02h);            // AC's candidate, before its grant
""")
rep("""  wire [NW-1:0]  bk_ca02h   = cbp_v_ca02h & ~kin_ca02h;
  wire           bfnd_ca02h = |bk_ca02h;
  wire [NW-1:0]  bw1_ca02h  = low32(bk_ca02h);
  wire [NW-1:0]  d0k_ca02h  = cd0_v_ca02h & ~kin_ca02h;
  wire           mgb_ca02h  = bfnd_ca02h & !d1v_ca02h & mig3_ca02h;                  // the bind's dir-0 trio
  wire           mgr_ca02h  = !bfnd_ca02h & !d1v_ca02h & mig3_ca02h & (|d0k_ca02h);  // a dir-0 retry
  wire [NW-1:0]  d0s_ca02h  = {NW{mgr_ca02h}} & low32(d0k_ca02h);""",
"""  wire           bfnd_ca02h = |cbp_v_ca02h;
  wire [NW-1:0]  bw1_ca02h  = low32(cbp_v_ca02h);
  wire [NW-1:0]  d0w1_ca02h = low32(cd0_v_ca02h);
  wire           mgb_ca02h  = bfnd_ca02h & !d1v_ca02h & mig3_ca02h & !(|(bw1_ca02h & kin_ca02h));    // the bind's dir-0 trio
  wire           mgr_ca02h  = !bfnd_ca02h & !d1v_ca02h & mig3_ca02h & (|(d0w1_ca02h & ~kin_ca02h)); // a dir-0 retry
  wire [NW-1:0]  d0s_ca02h  = {NW{mgr_ca02h}} & d0w1_ca02h;""")

# ---- step 18: a lower kind's NOT terms read the higher kind's kin-free want
# (the model's w_fr reads free_pend alone: a kill drops the masked contexts'
# pending free at its start); during a kill's first cycle AC may lose a cycle
rep("""  wire          act_ca02h  = wac_ca02h & !afr_ca02h & !dmd_ca02h & !wsf_ca02h;""",
"""  wire          wfr0_ca02h = aocr_q_ca02h[0] & (|cfp_v_ca02h);   // FR's want, kin-free
  wire          act_ca02h  = wac_ca02h & !wfr0_ca02h & !dmd_ca02h & !wsf_ca02h;""")

# ---- step 19: the sy payload select moves to the send. The event registers
# hold each kind's slot and warp (loaded with its candidate) and the grants as
# one-hots; the send's slot and warp are an AND-OR of them (exclusive grants)
rep("""  always_ff @(posedge rau_core_clk) begin
    if (sy_en_ca02h) begin
      esyw_q_ca02h <= ({$bits(esyw_q_ca02h){sy_w_ca02h}} & $bits(esyw_q_ca02h)'(sy_wp_ca02h)) | ({$bits(esyw_q_ca02h){!sy_w_ca02h}} & esyw_q_ca02h);
      esys_q_ca02h <= ({$bits(esys_q_ca02h){sy_w_ca02h}} & $bits(esys_q_ca02h)'(sy_s_ca02h)) | ({$bits(esys_q_ca02h){!sy_w_ca02h}} & esys_q_ca02h);
    end
  end""",
"""  logic [WSL-1:0] sdm_ca02h, sac_ca02h;
  always_comb begin
    sdm_ca02h = '0;
    sac_ca02h = '0;
    for (int c = 0; c < NW; c++) begin
      if (dmx_ca02h[c]) sdm_ca02h = sdm_ca02h | ccta_q_ca02h[c];
      if (apk1_ca02h[c]) sac_ca02h = sac_ca02h | ccta_q_ca02h[c];
    end
  end
  logic [WSL-1:0] esdm_q_ca02h, esac_q_ca02h, essf_q_ca02h, esad_q_ca02h;
  logic [WW-1:0]  ewdm_q_ca02h, ewac_q_ca02h;
  logic [3:0]     esk_q_ca02h;   // the sy grant: demote, free, activate, admission
  always_ff @(posedge rau_core_clk) begin
    if (sy_en_ca02h) begin
      esdm_q_ca02h <= sdm_ca02h;
      esac_q_ca02h <= sac_ca02h;
      essf_q_ca02h <= WSL'(enc32(32'(sfs1_ca02h)));
      esad_q_ca02h <= adm_s_ca01h;
      ewdm_q_ca02h <= dm_wp_ca02h;
      ewac_q_ca02h <= enc32(apk1_ca02h);
      esk_q_ca02h  <= {dmd_ca02h, syfr_ca02h, act_ca02h, mcw_ca02h};
    end
  end
  assign esys_q_ca02h = ({WSL{esk_q_ca02h[3]}} & esdm_q_ca02h) | ({WSL{esk_q_ca02h[2]}} & essf_q_ca02h) |
                        ({WSL{esk_q_ca02h[1]}} & esac_q_ca02h) | ({WSL{esk_q_ca02h[0]}} & esad_q_ca02h);
  assign esyw_q_ca02h = ({WW{esk_q_ca02h[3]}} & ewdm_q_ca02h) | ({WW{esk_q_ca02h[1]}} & ewac_q_ca02h);""")

# ---- step 20: the pick's launch/restore flags beside the pick, not an OR of
# it: mq and the launch half of mu are launch candidates, mp, mo and the rest
# restores (xq is within isq, xp and eob within ispd)
rep("""  wire           launch_ca02h = |(pick_ca02h & isq_ca02h);""",
"""  wire           lxu_ca02h = |(mu_ca02h & xq_ca02h), rxu_ca02h = |(mu_ca02h & xp_ca02h);
  wire           anq_ca02h = |xq_ca02h, anp_ca02h = |xp_ca02h;
  wire           lx_ca02h  = (SLOT_ORD == 2) ? ((lcr_ca02h & rok_ca02h) ? lxu_ca02h : lcr_ca02h & anq_ca02h)
                           : (SLOT_ORD == 1) ? (!(rok_ca02h & anp_ca02h) & lcr_ca02h & anq_ca02h)
                           :                   (lcr_ca02h & anq_ca02h);
  wire           rx_ca02h  = (SLOT_ORD == 2) ? ((lcr_ca02h & rok_ca02h) ? rxu_ca02h : !lcr_ca02h & rok_ca02h & anp_ca02h)
                           : (SLOT_ORD == 1) ? (rok_ca02h & anp_ca02h)
                           :                   (!(lcr_ca02h & anq_ca02h) & rok_ca02h & anp_ca02h);
  wire           fbq_ca02h = |(fbrs_ca02h & isq_ca02h);
  wire           pkl_ca02h = pkon_ca02h & (res_ca02h ? fbq_ca02h : tfnd_ca02h & hx_ca02h & lx_ca02h);
  wire           pkr_ca02h = pkon_ca02h & (res_ca02h ? !fbq_ca02h : tfnd_ca02h & (hx_ca02h ? rx_ca02h : ho_ca02h));
  wire           launch_ca02h = pkl_ca02h;""")
rep("""  always_ff @(posedge rau_core_clk) begin fnv_q_ca02h <= |(pick_ca02h & isq_ca02h); d1v_q_ca02h <= |(pick_ca02h & ~isq_ca02h); end""",
"""  always_ff @(posedge rau_core_clk) begin fnv_q_ca02h <= pkl_ca02h; d1v_q_ca02h <= pkr_ca02h; end""")
open(out, "w").write(s)
