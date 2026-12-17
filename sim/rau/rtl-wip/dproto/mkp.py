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
# ---- step 21: class 1, the kill-end counts in two stages (WA rev 144: kend
# no earlier than kv + 3, rau_kill's kend_min_gap). The killed rows hold from
# kv + 1, so per-group pc8 sums of the rows two cycles before ekev, added a
# cycle later, are the counts at ekev's cycle.
rep("""  function automatic logic [1:0] sat1(""",
"""  function automatic logic [3:0] pc8(input logic [7:0] v);
    logic [1:0] a [4]; logic [2:0] b [2];
    for (int i = 0; i < 4; i++) a[i] = 2'(v[2*i]) + 2'(v[2*i+1]);
    for (int i = 0; i < 2; i++) b[i] = 3'(a[2*i]) + 3'(a[2*i+1]);
    pc8 = 4'(b[0]) + 4'(b[1]);
  endfunction
  function automatic logic [5:0] add4x4(input logic [15:0] g);
    add4x4 = (6'(g[3:0]) + 6'(g[7:4])) + (6'(g[11:8]) + 6'(g[15:12]));
  endfunction
  function automatic logic [1:0] sat1(""")
rep("""  always_ff @(posedge rau_core_clk) begin
    nkpl_q_ca02h  <= pc32(kmq_ca02h & ((qspk_ca02h & ~cbp_q_ca02h) | qspd_ca02h | qsr_ca02h));
    nkprs_q_ca02h <= pc32(kmq_ca02h & (qsd_ca02h | qsdx_ca02h | (qspk_ca02h & cbp_q_ca02h)));
    nkmg_q_ca02h  <= pc32(kmq_ca02h & (qsd_ca02h | qsdx_ca02h | qspk_ca02h | qsr_ca02h));
    nend_q_ca02h  <= pc32(kmq_ca02h);
  end""",
"""  wire [NW-1:0] kvpl_ca02h = kmq_ca02h & ((qspk_ca02h & ~cbp_q_ca02h) | qspd_ca02h | qsr_ca02h);
  wire [NW-1:0] kvrs_ca02h = kmq_ca02h & (qsd_ca02h | qsdx_ca02h | (qspk_ca02h & cbp_q_ca02h));
  wire [NW-1:0] kvmg_ca02h = kmq_ca02h & (qsd_ca02h | qsdx_ca02h | qspk_ca02h | qsr_ca02h);
  logic [15:0] gkpl_q_ca02h, gkrs_q_ca02h, gkmg_q_ca02h, gend_q_ca02h;   // stage 1: a pc8 per group of 8
  always_ff @(posedge rau_core_clk) begin
    for (int g = 0; g < 4; g++) begin
      gkpl_q_ca02h[4*g +: 4] <= pc8(kvpl_ca02h[8*g +: 8]);
      gkrs_q_ca02h[4*g +: 4] <= pc8(kvrs_ca02h[8*g +: 8]);
      gkmg_q_ca02h[4*g +: 4] <= pc8(kvmg_ca02h[8*g +: 8]);
      gend_q_ca02h[4*g +: 4] <= pc8(kmq_ca02h[8*g +: 8]);
    end
  end
  always_ff @(posedge rau_core_clk) begin                                 // stage 2: the groups added
    nkpl_q_ca02h  <= add4x4(gkpl_q_ca02h);
    nkprs_q_ca02h <= add4x4(gkrs_q_ca02h);
    nkmg_q_ca02h  <= add4x4(gkmg_q_ca02h);
    nend_q_ca02h  <= add4x4(gend_q_ca02h);
  end""")

# ---- step 22: class 2, hd0 per bit. bw1 and d0w1 are one-hot, so a killed
# lowest candidate is kin at its own bit: hd0 = !d1v & mig3 & ~kin &
# (bfnd ? bw1 : d0w1), exact, with no OR of kin and no fanout of mgb.
rep("""    hd0_q_ca02h <= {NW{mg_w_ca02h & !d1v_ca02h}} & mgsel_ca02h;""",
"""    hd0_q_ca02h <= {NW{!d1v_ca02h & mig3_ca02h}} & ~kin_ca02h & (bfnd_ca02h ? bw1_ca02h : d0w1_ca02h);""")

# ---- step 23: class 3, the fallback count's reset. The head of the order is
# one-hot (ordm is a total order), so the waiter stays iff its own bit is in
# the order with nothing in the order ahead of it; its decode and its ordm row
# come from flops. fq is |ord. fwn (the new waiter, data only) keeps enc32.
rep("""  wire          fq_ca02h   = |hdo_ca02h;
  wire [WW-1:0] fwn_ca02h  = enc32(hdo_ca02h);
  wire          fchg_ca02h = (fq_ca02h != fbwv_q_ca02h) | (fq_ca02h & (fwn_ca02h != fbw_q_ca02h));""",
"""  logic [NW-1:0] fbwoh_ca02h, fbwm_ca02h;   // the waiter, decoded; its row of ordm (flops only)
  always_comb begin
    fbwm_ca02h = '0;
    for (int c = 0; c < NW; c++) begin
      fbwoh_ca02h[c] = fbw_q_ca02h == WW'(c);
      fbwm_ca02h = fbwm_ca02h | ({NW{fbwoh_ca02h[c]}} & ordm_q_ca02h[c]);
    end
  end
  wire          fq_ca02h   = |ord_ca02h;
  wire [WW-1:0] fwn_ca02h  = enc32(hdo_ca02h);
  wire          fsame_ca02h = (|(fbwoh_ca02h & ord_ca02h)) & !(|(fbwm_ca02h & ord_ca02h));
  wire          fchg_ca02h = (fq_ca02h != fbwv_q_ca02h) | (fq_ca02h & !fsame_ca02h);""")

# ---- step 24: class 4, the apply's counters as two candidates each, picked by
# the one late term, the OR over the free rows: mig with x = a parked free or
# activate, unx with a free. The compares that read them (capx, rok's cap,
# occ) are made per candidate and picked the same way. Exact.
rep("""    begin
      logic signed [5:0] ma, md, mb;
      ma = (nkmg > 6'd15) ? -6'sd16 : $signed(6'(mig_q_ca02h)) - $signed(6'(nkmg));
      md = $signed(6'(edmv_q_ca02h)) + $signed(6'(d1v_q_ca02h)) - $signed(6'((|hfrk_ca02h) | (|hac_q_ca02h))) - $signed(6'(drf_ca02h));
      mb = ma + md;
      mig_v_ca02h = mb[5] ? '0 : 3'(mb);
    end
    unx_v_ca02h = unx_q_ca02h - (WW+1)'(|hfrf_ca02h) - (WW+1)'(nend) +
            (aev_q_ca02h ? (WW+1)'(adm_w_ca01h) : '0);""",
"""    begin
      logic signed [5:0] ma, mb0, mb1;
      ma  = (nkmg > 6'd15) ? -6'sd16 : $signed(6'(mig_q_ca02h)) - $signed(6'(nkmg));
      mb0 = ma + $signed(6'(edmv_q_ca02h)) + $signed(6'(d1v_q_ca02h)) - $signed(6'(drf_ca02h));
      mb1 = mb0 - 6'sd1;
      mgc0_ca02h = mb0[5] ? '0 : 3'(mb0);
      mgc1_ca02h = mb1[5] ? '0 : 3'(mb1);
      mig_v_ca02h = migx_ca02h ? mgc1_ca02h : mgc0_ca02h;
    end
    unxc0_ca02h = unx_q_ca02h - (WW+1)'(nend) + (aev_q_ca02h ? (WW+1)'(adm_w_ca01h) : '0);
    unx_v_ca02h = (|hfrf_ca02h) ? unxc0_ca02h - (WW+1)'(1) : unxc0_ca02h;""")
rep("""  logic [WW:0]    unx_v_ca02h;
  always_comb begin""",
"""  logic [WW:0]    unx_v_ca02h, unxc0_ca02h;
  logic [2:0]     mgc0_ca02h, mgc1_ca02h;   // mig if no parked free or activate, and if one
  wire            migx_ca02h = (|hfrk_ca02h) | (|hac_q_ca02h);
  always_comb begin""")
rep("""  wire          capx_ca02h  = CONC ? (mig_v_ca02h >= 3'(MIG_MAX)) : (mig_v_ca02h != 3'd0);
  wire          occ_ca02h   = unx_v_ca02h > (WW+1)'(NT);""",
"""  wire          capx0_ca02h = CONC ? (mgc0_ca02h >= 3'(MIG_MAX)) : (mgc0_ca02h != 3'd0);
  wire          capx1_ca02h = CONC ? (mgc1_ca02h >= 3'(MIG_MAX)) : (mgc1_ca02h != 3'd0);
  wire          capx_ca02h  = migx_ca02h ? capx1_ca02h : capx0_ca02h;
  wire          occ_ca02h   = (|hfrf_ca02h) ? (unxc0_ca02h > (WW+1)'(NT + 1)) : (unxc0_ca02h > (WW+1)'(NT));""")
rep("""  wire [2:0]    infl_ca02h = mig_v_ca02h;
`else
  wire [2:0]    infl_ca02h = mig_v_ca02h + 3'(edmv_q_ca02h) + 3'(tgv_q_ca02h | fbpot_ca02h);
`endif""",
"""  wire [2:0]    infl0_ca02h = mgc0_ca02h, infl1_ca02h = mgc1_ca02h;
`else
  wire [2:0]    infl0_ca02h = mgc0_ca02h + 3'(edmv_q_ca02h) + 3'(tgv_q_ca02h | fbpot_ca02h);
  wire [2:0]    infl1_ca02h = mgc1_ca02h + 3'(edmv_q_ca02h) + 3'(tgv_q_ca02h | fbpot_ca02h);
`endif
  wire          icap0_ca02h = CONC ? (infl0_ca02h >= 3'(MIG_MAX)) : (infl0_ca02h != 3'd0);
  wire          icap1_ca02h = CONC ? (infl1_ca02h >= 3'(MIG_MAX)) : (infl1_ca02h != 3'd0);
  wire          icap_ca02h  = migx_ca02h ? icap1_ca02h : icap0_ca02h;""")
rep("""                             !(CONC ? (infl_ca02h >= 3'(MIG_MAX)) : (infl_ca02h != 3'd0));""",
"""                             !icap_ca02h;""")


# ---- step 25: the free pick per bit. fpk1 is one-hot, so
# {NW{|(fpk1 & ~kin)}} & fpk1 == fpk1 & ~kin (exact).
rep("""  wire [NW-1:0] fr1_ca02h  = {NW{afr_ca02h}} & fpk1_ca02h;""",
"""  wire [NW-1:0] fr1_ca02h  = {NW{aocr_q_ca02h[0]}} & fpk1_ca02h & ~kin_ca02h;   // one-hot: per bit""")

# ---- step 26: the kill-end counts' stage 1 is the pair sums (2 bits per
# pair); stage 2 adds the 16 pairs. Same two cycles (kend >= kv + 3).
rep("""  function automatic logic [5:0] add4x4(input logic [15:0] g);""",
"""  function automatic logic [31:0] pr16(input logic [31:0] v);
    for (int i = 0; i < 16; i++) pr16[2*i +: 2] = 2'(v[2*i]) + 2'(v[2*i+1]);
  endfunction
  function automatic logic [5:0] add16x2(input logic [31:0] g);
    logic [2:0] a [8]; logic [3:0] b [4]; logic [4:0] c [2];
    for (int i = 0; i < 8; i++) a[i] = 3'(g[4*i +: 2]) + 3'(g[4*i+2 +: 2]);
    for (int i = 0; i < 4; i++) b[i] = 4'(a[2*i]) + 4'(a[2*i+1]);
    for (int i = 0; i < 2; i++) c[i] = 5'(b[2*i]) + 5'(b[2*i+1]);
    add16x2 = 6'(c[0]) + 6'(c[1]);
  endfunction
  function automatic logic [5:0] add4x4(input logic [15:0] g);""")
import re
a = s.index("  logic [15:0] gkpl_q_ca02h, gkrs_q_ca02h, gkmg_q_ca02h, gend_q_ca02h;")
b = s.index("    nend_q_ca02h  <= add4x4(gend_q_ca02h);\n  end\n", a) + len("    nend_q_ca02h  <= add4x4(gend_q_ca02h);\n  end\n")
s = s[:a] + """  logic [31:0] gkpl_q_ca02h, gkrs_q_ca02h, gkmg_q_ca02h, gend_q_ca02h;   // stage 1: the pair sums
  always_ff @(posedge rau_core_clk) begin
    gkpl_q_ca02h <= pr16(kvpl_ca02h);
    gkrs_q_ca02h <= pr16(kvrs_ca02h);
    gkmg_q_ca02h <= pr16(kvmg_ca02h);
    gend_q_ca02h <= pr16(kmq_ca02h);
  end
  always_ff @(posedge rau_core_clk) begin                                 // stage 2: the pairs added
    nkpl_q_ca02h  <= add16x2(gkpl_q_ca02h);
    nkprs_q_ca02h <= add16x2(gkrs_q_ca02h);
    nkmg_q_ca02h  <= add16x2(gkmg_q_ca02h);
    nend_q_ca02h  <= add16x2(gend_q_ca02h);
  end
""" + s[b:]

# ---- step 27: fet_launch's send a cycle after fnv (WA rev 144: fl pay_d and
# fsel to the send). At fnv the launch's warp, grid one-hot, cta slot and wic
# are registered from the pick's one-hot (hpk_q); the send (fnv2) reads only
# those flops; fsel comes straight from its flop. Two launches can be in
# flight (fnv, fnv2): the fl credit check takes three thresholds.
rep("""  wire fl_w_ca02h = fnv_ca02h;""", """  logic fnv2_q_ca02h;
  always_ff @(posedge rau_core_clk) fnv2_q_ca02h <= fnv_q_ca02h;
  wire fl_w_ca02h = fnv2_q_ca02h;""")
rep("""  wire          lcr_ca02h  = fnv_ca02h ? flcr_q_ca02h[1] : flcr_q_ca02h[0];""",
"""  wire          lcr_ca02h  = (fnv_ca02h & fnv2_q_ca02h) ? flthr_ca02h[2] : (fnv_ca02h | fnv2_q_ca02h) ? flthr_ca02h[1] : flthr_ca02h[0];""")
rep("""  wire  [NG-1:0]  fseln_ca02h = NG'(1) << sgr_q_ca02h[oscta_ca02h];
  wire  [NG-1:0]  fsel_v_ca02h      = fnv_ca02h ? fseln_ca02h : fsel_q_ca02h;""",
"""  logic [NG-1:0]  fseln_ca02h; logic [WSL-1:0] fctn_ca02h; logic [4:0] fwin_ca02h;
  always_comb begin
    fseln_ca02h = '0; fctn_ca02h = '0; fwin_ca02h = '0;
    for (int c = 0; c < NW; c++) begin
      fseln_ca02h = fseln_ca02h | ({NG{hpk_q_ca02h[c]}} & (NG'(1) << cgr_q_ca02h[c]));
      fctn_ca02h  = fctn_ca02h  | ({WSL{hpk_q_ca02h[c]}} & ccta_q_ca02h[c]);
      fwin_ca02h  = fwin_ca02h  | ({5{hpk_q_ca02h[c]}} & cwic_q_ca02h[c]);
    end
  end
  logic [WSL-1:0] fct_q_ca02h; logic [4:0] fwi_q_ca02h;
  wire  [NG-1:0]  fsel_v_ca02h      = fsel_q_ca02h;""")
rep("""    if (fl_en_ca02h) begin flw_q_ca02h <= eaow_s_ca02h; flt_q_ca02h <= eaot_s_ca02h; end""",
"""    if (fl_en_ca02h) begin flw_q_ca02h <= eaow_s_ca02h; flt_q_ca02h <= eaot_s_ca02h; fct_q_ca02h <= fctn_ca02h; fwi_q_ca02h <= fwin_ca02h; end""")
rep("""    fth_ca02h = gth_ca01h[sgr_q_ca02h[ccta_q_ca02h[flw_q_ca02h]] * WTH +: WTH];
    nl_ca02h  = fth_ca02h - {cwic_q_ca02h[flw_q_ca02h], 5'd0};""",
"""    fth_ca02h = '0;
    for (int g = 0; g < NG; g++) fth_ca02h = fth_ca02h | ({WTH{fsel_q_ca02h[g]}} & gth_ca01h[g * WTH +: WTH]);
    nl_ca02h  = fth_ca02h - {fwi_q_ca02h, 5'd0};""")
rep("""    .pay_d({fl_pay_m_ca02h, ccta_q_ca02h[flw_q_ca02h], asid_ca01h,""",
"""    .pay_d({fl_pay_m_ca02h, fct_q_ca02h, asid_ca01h,""")
rep("""  logic [1:0] aothr_ca02h, dmthr_ca02h, sythr_ca02h, mcthr_ca02h, flthr_ca02h, rmthr_ca02h, fmthr_ca02h, pmthr_ca02h;""",
"""  logic [1:0] aothr_ca02h, dmthr_ca02h, sythr_ca02h, mcthr_ca02h, rmthr_ca02h, fmthr_ca02h, pmthr_ca02h;
  logic [2:0] flthr_ca02h;
  localparam logic [47:0] TH321 = {16'd3, 16'd2, 16'd1};""")
rep("""  assign flcr_q_ca02h = flthr_ca02h;""", """  assign flcr_q_ca02h = flthr_ca02h[1:0];""")
rep("""    .PAY_W(WW + WT1 + 64 + 96 + WAS + WSL + NW), .NTHR(2), .THRESH(TH21)) u_fl (""",
"""    .PAY_W(WW + WT1 + 64 + 96 + WAS + WSL + NW), .NTHR(3), .THRESH(TH321)) u_fl (""")

# ---- step 28: bu (CSR 0x24, from rau_kill's bu_q) registered at the input;
# a write takes effect a cycle later (re:WI-65 (9)).
a = s.index("  wire          trig_ca02h  =")
s = s[:a] + """  logic [1:0] bu_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) bu_q_ca02h <= '0;
    else bu_q_ca02h <= bu_ca01h;
  end
""" + s[a:]
head, body = s[:s.index("  logic [1:0] bu_q_ca02h;")], s[s.index("  logic [1:0] bu_q_ca02h;"):]
body = body.replace("<= bu_ca01h;", "<= bu_IN;").replace("bu_ca01h[", "bu_q_ca02h[").replace("<= bu_IN;", "<= bu_ca01h;")
s = head + body

# ---- step 29: class 6, the counters. +1 and +2 from a log-depth prefix AND
# (Kogge-Stone) of the flops, the saturation flags straight from the flops
# (&a for +1, &a[31:1] for +2), then the select (exact: a+2 >= 2^32 is '1, a
# saturated +1 holds).
a = s.index("  function automatic logic [32:0] inc2(")
b = s.index("  endfunction\n", a) + len("  endfunction\n")
s = s[:a] + """  function automatic logic [31:0] pfx(input logic [31:0] x);   // pfx[k] = &x[k-1:0], pfx[0] = 1
    logic [31:0] p;
    p = x;
    for (int d = 1; d < 32; d = d * 2)
      for (int k = 31; k >= 0; k--) if (k >= d) p[k] = p[k] & p[k - d];
    pfx = {p[30:0], 1'b1};
  endfunction
  function automatic logic [31:0] inc2(input logic [31:0] a, input logic [1:0] i);
    logic [31:0] a1, a2, t; logic s1, s2;
    a1 = a ^ pfx(a);
    t  = pfx({1'b1, a[31:1]});
    a2 = {a[31:1] ^ t[30:0], a[0]};
    s1 = &a; s2 = &a[31:1];
    inc2 = (i == 2'd1) ? (s1 ? a : a1) : (i == 2'd2) ? (s2 ? '1 : a2) : a;
  endfunction
""" + s[b:]
rep("""    wire [32:0] sum_ca02h = inc2(cnt_q_ca02h[i], cinc_ca02h[i]);""",
"""    wire [31:0] sum_ca02h = inc2(cnt_q_ca02h[i], cinc_ca02h[i]);""")
rep("""      else if (cn_en_ca02h) cnt_q_ca02h[i] <= cclr_ca02h[i] ? 32'(cinc_ca02h[i]) : (sum_ca02h[32] ? '1 : sum_ca02h[31:0]);""",
"""      else if (cn_en_ca02h) cnt_q_ca02h[i] <= cclr_ca02h[i] ? 32'(cinc_ca02h[i]) : sum_ca02h;""")

# ---- step 30: class 5, sy's want without the grant chain. act and mcw carry
# !dmd & !wsf, so dmd | syfr | act | mcw == dmd | wsf | (wac & !wfr0) |
# (mcw's own terms & !wac) (exact).
rep("""  wire          sy_w_ca02h  = dmd_ca02h | syfr_ca02h | act_ca02h | mcw_ca02h;""",
"""  wire          sy_w_ca02h  = dmd_ca02h | wsf_ca02h | (wac_ca02h & !wfr0_ca02h) |
                            ((adm_v_ca01h | apq_q_ca02h) & syl_ca02h & mccr_q_ca02h[0] & !wac_ca02h);   // dmd/wsf NOTs drop (exact)""")

# ---- step 31: ooe_demote's warp without the grant: the trigger's and the
# fallback's encodes in parallel, picked by dmdt; held only for the send
# (cr_src takes pay_d under valid; ewdm and sy_wp read it under dmd). Exact
# whenever dmd.
rep("""  wire [WW-1:0] dm_wp_ca02h = enc32(dmx_ca02h);""",
"""  wire [WW-1:0] dm_wp_ca02h = dmdt_ca02h ? enc32(tgs_ca02h) : enc32(fbvc_ca02h);   // exact under dmd""")
rep("""    if (dm_en_ca02h) edmw_q_ca02h <= ({$bits(edmw_q_ca02h){dmd_ca02h}} & $bits(edmw_q_ca02h)'(dm_wp_ca02h)) | ({$bits(edmw_q_ca02h){!dmd_ca02h}} & edmw_q_ca02h);""",
"""    if (dm_en_ca02h) edmw_q_ca02h <= dm_wp_ca02h;   // read only with edmv""")

# ---- step 32: res distributed over its two kinds: rok and lcr select
# per-kind ORs of the reserved warp's membership, computed in parallel (exact).
rep("""  wire           res_ca02h  = fbr_q_ca02h & !t1v_v_ca02h[fbrt_q_ca02h] & (|(fbrs_ca02h & (({NW{lcr_ca02h}} & xq_ca02h) | ({NW{rok_ca02h}} & xp_ca02h))));""",
"""  wire           rsq_ca02h  = |(fbrs_ca02h & xq_ca02h), rsp_ca02h = |(fbrs_ca02h & xp_ca02h);
  wire           res_ca02h  = fbr_q_ca02h & !t1v_v_ca02h[fbrt_q_ca02h] & ((lcr_ca02h & rsq_ca02h) | (rok_ca02h & rsp_ca02h));""")

# ---- step 33: the place count as two candidates by eac (exact).
rep("""    pfc_v_ca02h = pfc_q_ca02h + WPL'(eac_ca02h) - WPL'(ebdv_q_ca02h) + WPL'(nkpl);""",
"""    begin
      logic [WPL-1:0] pc0;
      pc0 = pfc_q_ca02h - WPL'(ebdv_q_ca02h) + WPL'(nkpl);
      pfc_v_ca02h = eac_ca02h ? pc0 + WPL'(1) : pc0;
    end""")

# ---- step 34: the pick as one AND-OR of scalar selects: the kind and order
# selects (lcr, rok, hx, res, tfnd, pkon) fold into a select per candidate
# vector, computed beside the mins (exact for each SLOT_ORD).
rep("""  wire [NW-1:0]  pick_ca02h = {NW{pkon_ca02h}} &
                              (res_ca02h ? fbrs_ca02h :
                               {NW{tfnd_ca02h}} & (hx_ca02h ? mx_ca02h : ({NW{ho_ca02h}} & mo_ca02h)));""",
"""  wire           sb_ca02h  = pkon_ca02h & !res_ca02h & tfnd_ca02h;
  wire           sxu_ca02h = (SLOT_ORD == 2) & lcr_ca02h & rok_ca02h;
  wire           sxq_ca02h = (SLOT_ORD == 2) ? (lcr_ca02h & !rok_ca02h)
                           : (SLOT_ORD == 1) ? (!(rok_ca02h & (|xp_ca02h)) & lcr_ca02h) : (lcr_ca02h & (|xq_ca02h));
  wire           sxp_ca02h = (SLOT_ORD == 2) ? (!lcr_ca02h & rok_ca02h)
                           : (SLOT_ORD == 1) ? (rok_ca02h & (|xp_ca02h)) : (!(lcr_ca02h & (|xq_ca02h)) & rok_ca02h);
  wire           su_ca02h  = sb_ca02h & hx_ca02h & sxu_ca02h;
  wire           sq_ca02h  = sb_ca02h & hx_ca02h & sxq_ca02h;
  wire           sp_ca02h  = sb_ca02h & hx_ca02h & sxp_ca02h;
  wire           so_ca02h  = sb_ca02h & !hx_ca02h & ho_ca02h;
  wire           sr_ca02h  = pkon_ca02h & res_ca02h;
  wire [NW-1:0]  pick_ca02h = ({NW{sr_ca02h}} & fbrs_ca02h) | ({NW{su_ca02h}} & mu_ca02h) | ({NW{sq_ca02h}} & mq_ca02h) |
                              ({NW{sp_ca02h}} & mp_ca02h) | ({NW{so_ca02h}} & mo_ca02h);   // one AND-OR (exact)""")

# ---- step 35: the launch/restore flags from the same selects: under hx a
# queue-only or restore-only order select is its kind; only the union's min
# reads its membership (exact for each SLOT_ORD).
rep("""  wire           pkl_ca02h = pkon_ca02h & (res_ca02h ? fbq_ca02h : tfnd_ca02h & hx_ca02h & lx_ca02h);
  wire           pkr_ca02h = pkon_ca02h & (res_ca02h ? !fbq_ca02h : tfnd_ca02h & (hx_ca02h ? rx_ca02h : ho_ca02h));""",
"""  wire           pkl_ca02h = (sr_ca02h & fbq_ca02h) | (su_ca02h & lxu_ca02h) | sq_ca02h;
  wire           pkr_ca02h = (sr_ca02h & !fbq_ca02h) | (su_ca02h & rxu_ca02h) | sp_ca02h | so_ca02h;""")

# ---- step 36: ho reads its candidate set, not the min: the min of a
# nonempty set is nonempty, so |mo == |(eob & ~ifm) (exact).
rep("""  wire           ho_ca02h   = PROV & RESTORE & !bu_q_ca02h[1] & rok_ca02h & (|mo_ca02h) & !anyq_ca02h;""",
"""  wire           ho_ca02h   = PROV & RESTORE & !bu_q_ca02h[1] & rok_ca02h & (|(eob_ca02h & ~ifm_q_ca02h)) & !anyq_ca02h;""")

# ---- step 37: the pick's vector selects drop hx. When hx is 0 the vector an
# order select names is empty (its set is), so the term is 0 either way; only
# so (the provisional) needs !hx, and the flags keep hx (exact for each SLOT_ORD).
rep("""  wire [NW-1:0]  pick_ca02h = ({NW{sr_ca02h}} & fbrs_ca02h) | ({NW{su_ca02h}} & mu_ca02h) | ({NW{sq_ca02h}} & mq_ca02h) |
                              ({NW{sp_ca02h}} & mp_ca02h) | ({NW{so_ca02h}} & mo_ca02h);   // one AND-OR (exact)""",
"""  wire           vu_ca02h  = sb_ca02h & sxu_ca02h, vq_ca02h = sb_ca02h & sxq_ca02h, vp_ca02h = sb_ca02h & sxp_ca02h;
  wire [NW-1:0]  pick_ca02h = ({NW{sr_ca02h}} & fbrs_ca02h) | ({NW{vu_ca02h}} & mu_ca02h) | ({NW{vq_ca02h}} & mq_ca02h) |
                              ({NW{vp_ca02h}} & mp_ca02h) | ({NW{so_ca02h}} & mo_ca02h);   // one AND-OR; hx only for so (exact)""")

# ---- step 38: ooe_alloc's valid as a scalar flop. Each event one-hot is
# nonempty exactly when its decision's scalar is set (|fr1 = afr, |act1 = act,
# |pick = hpkd), so eaov_q <= afr | act | hpkd equals |(hfr | hac | hpk) (exact),
# and the credit select (aocr) leaves the 96-bit OR.
rep("""    hpk_q_ca02h <= pick_ca02h;""", """    hpk_q_ca02h <= pick_ca02h;
    eaov_q_ca02h <= afr_ca02h | act_ca02h | hpkd_ca02h;   // == |(fr1 | act1 | pick)""")
rep("""  logic            eaov_s_ca02h, eapv_s_ca02h;""", """  logic            eaov_s_ca02h, eapv_s_ca02h, eaov_q_ca02h;""")
rep("""    eaov_s_ca02h = |ao1h_ca02h;""", """    eaov_s_ca02h = eaov_q_ca02h;""")

# ---- step 39: the scalar reductions off the mins' xq/xp nets. rsq/rsp index
# the reserved warp's bit in each event flop (a mux per flop vector, not through
# ifm); |xq and |xp read (* keep *) copies, so the mins' 32-way fanout of xq
# is not on them (exact).
rep("""  wire           rsq_ca02h  = |(fbrs_ca02h & xq_ca02h), rsp_ca02h = |(fbrs_ca02h & xp_ca02h);""",
"""  wire           rfin_ca02h = hdm_q_ca02h[fbrw_q_ca02h] | hfr_q_ca02h[fbrw_q_ca02h] | hac_q_ca02h[fbrw_q_ca02h] |
                              hpk_q_ca02h[fbrw_q_ca02h] | hbd_q_ca02h[fbrw_q_ca02h] | hd0_q_ca02h[fbrw_q_ca02h];
  wire           rsq_ca02h  = eqb_ca02h[fbrw_q_ca02h] & !rfin_ca02h, rsp_ca02h = epb_ca02h[fbrw_q_ca02h] & !rfin_ca02h;
  (* keep *) wire [NW-1:0] xqr_ca02h = eqb_ca02h & ~ifm_q_ca02h;
  (* keep *) wire [NW-1:0] xpr_ca02h = epb_ca02h & ~ifm_q_ca02h;""")
rep("""  wire           hx_ca02h   = (lcr_ca02h & (|xq_ca02h)) | (rok_ca02h & (|xp_ca02h));""",
"""  wire           hx_ca02h   = (lcr_ca02h & (|xqr_ca02h)) | (rok_ca02h & (|xpr_ca02h));""")
rep("""  wire           anq_ca02h = |xq_ca02h, anp_ca02h = |xp_ca02h;""",
"""  wire           anq_ca02h = |xqr_ca02h, anp_ca02h = |xpr_ca02h;""")

# ---- step 40: the union min from the per-kind row terms. aq[c] = |(xq & m[c])
# and ap[c] = |(xp & m[c]) are the queue and park mins' own terms; mu =
# (xq | xp) & ~(aq | ap); lxu = |(xq & ~aq & ~ap), rxu = |(xp & ~aq & ~ap)
# (exact; no xu net).
rep("""  wire [NW-1:0] mq_ca02h = mmin(xq_ca02h, ordf_ca02h);
  wire [NW-1:0] mp_ca02h = mmin(xp_ca02h, ordf_ca02h);
  wire [NW-1:0] mu_ca02h = mmin(xq_ca02h | xp_ca02h, ordf_ca02h);""",
"""  logic [NW-1:0] aq_ca02h, ap_ca02h;
  always_comb for (int c = 0; c < NW; c++) begin
    aq_ca02h[c] = |(xq_ca02h & ordf_ca02h[c*NW +: NW]);
    ap_ca02h[c] = |(xp_ca02h & ordf_ca02h[c*NW +: NW]);
  end
  wire [NW-1:0] mq_ca02h = xq_ca02h & ~aq_ca02h;
  wire [NW-1:0] mp_ca02h = xp_ca02h & ~ap_ca02h;
  wire [NW-1:0] mu_ca02h = (xq_ca02h & ~aq_ca02h & ~ap_ca02h) | (xp_ca02h & ~aq_ca02h & ~ap_ca02h);""")
rep("""  wire           lxu_ca02h = |(mu_ca02h & xq_ca02h), rxu_ca02h = |(mu_ca02h & xp_ca02h);""",
"""  wire           lxu_ca02h = |(mq_ca02h & ~ap_ca02h), rxu_ca02h = |(mp_ca02h & ~aq_ca02h);   // xq, xp disjoint""")

# ---- step 41: pkon's ORs as named nets (step 42 registers them; keep alone did
# not stop ABC building |cfp from low32's prefix chain) (exact).
rep("""  wire          afr0_ca02h = aocr_q_ca02h[0] & (|cfp_v_ca02h);""",
"""  wire          afr0_ca02h = aocr_q_ca02h[0] & cfpa_ca02h;""")
rep("""  wire          act0_ca02h = aocr_q_ca02h[0] & syl_ca02h & (|cap_v_ca02h);""",
"""  wire          act0_ca02h = aocr_q_ca02h[0] & syl_ca02h & capa_ca02h;""")
rep("""  wire          wfr0_ca02h = aocr_q_ca02h[0] & (|cfp_v_ca02h);""",
"""  wire          wfr0_ca02h = aocr_q_ca02h[0] & cfpa_ca02h;""")

# ---- step 42: pkon's ORs registered with the rows (mkd.py registers the
# apply's nets): cfpa_D = |cfp_v_D, capa_D = |cap_v_D (exact).
rep("""  // ======== the cycle's decisions, on V""", """  wire cfpa_ca02h = |cfp_v_ca02h;   // registered by mkd.py: |cfp_v_D
  wire capa_ca02h = |cap_v_ca02h;
  // ======== the cycle's decisions, on V""")

# ---- step 43: the launch flag from the pick register. The pick is one-hot
# and the queue set is disjoint from the park and provisional sets (and a
# reserved pick is a launch exactly when it is queued), so pkl == |(pick & xq):
# fnv = |(hpk_q & xqk_q), xqk_q the queue set registered with the pick (exact).
rep("""  wire fnv_ca02h = fnv_q_ca02h;""", """  logic [NW-1:0] xqk_q_ca02h;
  wire fnv_ca02h = |(hpk_q_ca02h & xqk_q_ca02h);   // == the last cycle's pkl""")
rep("""  always_ff @(posedge rau_core_clk) fnv2_q_ca02h <= fnv_q_ca02h;""", """  always_ff @(posedge rau_core_clk) fnv2_q_ca02h <= fnv_ca02h;""")
rep("""  always_ff @(posedge rau_core_clk) begin fnv_q_ca02h <= pkl_ca02h; d1v_q_ca02h <= pkr_ca02h; end""",
"""  always_ff @(posedge rau_core_clk) begin xqk_q_ca02h <= xq_ca02h; d1v_q_ca02h <= pkr_ca02h; end""")
# ---- step 45: the lowest free and alloc candidates registered with the rows
# (mkd.py registers the apply's nets): fpk1_D = low32(cfp_v_D), apk1_D =
# low32(cap_v_D), so afr, wac and act start from a flop, not the prefix (exact).
rep("""  wire [NW-1:0] fpk1_ca02h = low32(cfp_v_ca02h);\n""", "")
rep("""  wire [NW-1:0] apk1_ca02h = low32(apk_ca02h);            // AC's candidate, before its grant\n""", "")
rep("""  wire capa_ca02h = |cap_v_ca02h;\n""", """  wire capa_ca02h = |cap_v_ca02h;
  wire [NW-1:0] fpk1_ca02h = low32(cfp_v_ca02h);   // registered by mkd.py: low32(cfp_v_D)
  wire [NW-1:0] apk1_ca02h = low32(cap_v_ca02h);   // AC's candidate, before its grant\n""")
# ---- step 49: the two-cycle pick (WA rev 145, accepted rev 147). Stage 1
# registers each kind's oldest candidate, the fallback's waiter and the lowest
# free tier-1 slot from state alone, holding out last cycle's; stage 2 applies
# this cycle's credits, cap and order and drops a winner gone stale (the model's
# CCV_RAU_PICK_STAGES=2; the single-stage fallback pick goes, P3).
i = s.index("  // the free-slot order from flops (ordm_q): the minimum of a set has no")
j = s.index("  always_ff @(posedge rau_core_clk) begin xqk_q_ca02h <= xq_ca02h; d1v_q_ca02h <= pkr_ca02h; end")
j = s.index("\n", j) + 1
s = s[:i] + """  // the two-cycle pick (WA rev 145, rev 147). Stage 1 registers each kind's
  // oldest candidate on the free-slot order (ordm_q), the fallback's waiter and
  // the lowest free tier-1 slot, from state alone, never last cycle's
  // candidates or slots; stage 2 applies this cycle's credits, cap and order to
  // them, and a winner gone stale loses the cycle (the AND with its state now;
  // assertion pick_fresh holds it unreachable).
  function automatic logic [NW-1:0] mmin(input logic [NW-1:0] x, input logic [NW*NW-1:0] m);
    for (int c = 0; c < NW; c++) mmin[c] = x[c] & !(|(x & m[c*NW +: NW]));
  endfunction
  logic [NW*NW-1:0] ordf_ca02h;
  always_comb for (int c = 0; c < NW; c++) ordf_ca02h[c*NW +: NW] = ordm_q_ca02h[c];
  logic [NW-1:0]  c1q_q_ca02h, c1p_q_ca02h, c1o_q_ca02h;
  logic [NT-1:0]  c1s_q_ca02h;
  logic           c1r_q_ca02h, c1rq_q_ca02h, c1pbq_q_ca02h, fbrd_q_ca02h;
  logic [WW-1:0]  c1rw_q_ca02h;
  logic [WT1-1:0] c1rt_q_ca02h;
  wire [NW-1:0]  rws_ca02h  = NW'(1) << c1rw_q_ca02h;
  wire [NT-1:0]  rts_ca02h  = NT'(1) << c1rt_q_ca02h;
  wire [NW-1:0]  fbrs_ca02h = NW'(1) << fbrw_q_ca02h;
  wire [NT-1:0]  fbts_ca02h = NT'(1) << fbrt_q_ca02h;
  wire [NT-1:0]  t1occ_ca02h  = t1v_v_ca02h | ({NT{|hpk_q_ca02h}} & tsoh_q_ca02h);   // occupied now
`ifdef CCV_MUT_PICK_NO_HOLD   // run-rtl.sh's mutant: stage 1 forgets last cycle's candidates
  wire [NW-1:0]  c1h_ca02h  = '0;
  wire [NT-1:0]  c1hs_ca02h = '0;
`else
  wire [NW-1:0]  c1h_ca02h  = c1q_q_ca02h | c1p_q_ca02h | c1o_q_ca02h | ({NW{c1r_q_ca02h}} & rws_ca02h);
  wire [NT-1:0]  c1hs_ca02h = c1s_q_ca02h | ({NT{c1r_q_ca02h}} & rts_ca02h);
`endif
  wire [NW-1:0]  sq_ca02h = eqb_ca02h & ~ifm_q_ca02h;   // each kind's state now
  wire [NW-1:0]  sp_ca02h = epb_ca02h & ~ifm_q_ca02h;
  wire [NW-1:0]  so_ca02h = eob_ca02h & ~ifm_q_ca02h;
  // stage 1
  wire [NW-1:0]  xq_ca02h = sq_ca02h & ~c1h_ca02h;
  wire [NW-1:0]  xp_ca02h = sp_ca02h & ~c1h_ca02h;
  wire [NW-1:0]  mq_ca02h = mmin(xq_ca02h, ordf_ca02h);
  wire [NW-1:0]  mp_ca02h = mmin(xp_ca02h, ordf_ca02h);
  wire [NW-1:0]  mo_ca02h = PROV ? mmin(so_ca02h & ~c1h_ca02h, ordf_ca02h) : '0;
  logic          pbq_ca02h;   // the park candidate ahead of the queue candidate
  always_comb begin
    pbq_ca02h = 1'b0;
    for (int c = 0; c < NW; c++) pbq_ca02h = pbq_ca02h | (mq_ca02h[c] & (|(ordf_ca02h[c*NW +: NW] & mp_ca02h)));
  end
  wire [NT-1:0]  f1_ca02h  = ~t1occ_ca02h & ~({NT{fbr_q_ca02h}} & fbts_ca02h) & ~c1hs_ca02h;
  wire           r1_ca02h  = fbr_q_ca02h & fbrd_q_ca02h & !(|(fbts_ca02h & (t1occ_ca02h | c1hs_ca02h))) &
                             !(|(fbrs_ca02h & c1h_ca02h)) & (|(fbrs_ca02h & (sq_ca02h | sp_ca02h)));
  wire           s1on_ca02h = !killing_ca01h & !dead_ca01h;
  always_ff @(posedge rau_core_clk) begin
    fbrd_q_ca02h <= fbr_q_ca02h;
    if (rst_r02h | !s1on_ca02h) begin
      c1q_q_ca02h <= '0; c1p_q_ca02h <= '0; c1o_q_ca02h <= '0; c1s_q_ca02h <= '0;
      c1r_q_ca02h <= 1'b0; c1rq_q_ca02h <= 1'b0; c1pbq_q_ca02h <= 1'b0;
    end else begin
      c1q_q_ca02h <= mq_ca02h; c1p_q_ca02h <= mp_ca02h; c1o_q_ca02h <= mo_ca02h;
      c1s_q_ca02h <= NT'(low32(32'(f1_ca02h)));
      c1r_q_ca02h <= r1_ca02h; c1rq_q_ca02h <= |(fbrs_ca02h & sq_ca02h); c1pbq_q_ca02h <= pbq_ca02h;
    end
    c1rw_q_ca02h <= fbrw_q_ca02h; c1rt_q_ca02h <= fbrt_q_ca02h;
  end
  // stage 2
  wire           anyq2_ca02h = |(isq_ca02h & ~ifm_q_ca02h);
  wire           c2r_ca02h = c1r_q_ca02h & (c1rq_q_ca02h ? lcr_ca02h : rok_ca02h);
  wire           bq2_ca02h = (|c1q_q_ca02h) & lcr_ca02h;
  wire           bp2_ca02h = (|c1p_q_ca02h) & rok_ca02h;
  logic          selq_ca02h, selp_ca02h;
  always_comb begin
    if (SLOT_ORD == 2)      begin selp_ca02h = bp2_ca02h & (!bq2_ca02h | c1pbq_q_ca02h); selq_ca02h = bq2_ca02h & !selp_ca02h; end
    else if (SLOT_ORD == 1) begin selp_ca02h = bp2_ca02h; selq_ca02h = bq2_ca02h & !bp2_ca02h; end
    else                    begin selq_ca02h = bq2_ca02h; selp_ca02h = bp2_ca02h & !bq2_ca02h; end
  end
  wire           selo_ca02h = PROV & rok_ca02h & !bq2_ca02h & !bp2_ca02h & (|c1o_q_ca02h) & !anyq2_ca02h;
  wire           wr_ca02h   = pkon_ca02h & c2r_ca02h;
  wire           wn_ca02h   = pkon_ca02h & !c2r_ca02h & (|c1s_q_ca02h) & (selq_ca02h | selp_ca02h | selo_ca02h);
  wire [NW-1:0]  cand_ca02h = wr_ca02h ? rws_ca02h : selq_ca02h ? c1q_q_ca02h : selp_ca02h ? c1p_q_ca02h : c1o_q_ca02h;
  wire [NT-1:0]  s2oh_ca02h = wr_ca02h ? rts_ca02h : c1s_q_ca02h;
  wire           fst_ca02h  = (!wr_ca02h & selo_ca02h) ? (|(cand_ca02h & so_ca02h)) : (|(cand_ca02h & (sq_ca02h | sp_ca02h)));
  wire           frs_ca02h  = wr_ca02h ? (fbr_q_ca02h & (fbrw_q_ca02h == c1rw_q_ca02h) & (fbrt_q_ca02h == c1rt_q_ca02h))
                                       : !(fbr_q_ca02h & (|(s2oh_ca02h & fbts_ca02h)));
  wire           fresh_ca02h = fst_ca02h & !(|(s2oh_ca02h & t1occ_ca02h)) & frs_ca02h;
  wire           stale_ca02h = (wr_ca02h | wn_ca02h) & !fresh_ca02h;
  wire           hpkd_ca02h = (wr_ca02h | wn_ca02h) & fresh_ca02h;
  wire           res_ca02h  = wr_ca02h;   // with hpkd: the reserved waiter took its slot
  wire           launch_ca02h = hpkd_ca02h & (wr_ca02h ? c1rq_q_ca02h : selq_ca02h);
  wire           prov_ca02h = hpkd_ca02h & !wr_ca02h & selo_ca02h;
  wire [NW-1:0]  pick_ca02h = {NW{hpkd_ca02h}} & cand_ca02h;
  wire [WT1-1:0] slot_ca02h = WT1'(enc32(32'(s2oh_ca02h)));
  wire           pkl_ca02h  = launch_ca02h;
  wire           pkr_ca02h  = hpkd_ca02h & !launch_ca02h;
  wire [WW-1:0]  pkw_ca02h  = enc32(pick_ca02h);
  always_ff @(posedge rau_core_clk) begin
    xqk_q_ca02h <= c1q_q_ca02h | ({NW{c1r_q_ca02h & c1rq_q_ca02h}} & rws_ca02h);   // the launch-kind candidates
    d1v_q_ca02h <= pkr_ca02h;
  end
""" + s[j:]
rep("""  always_ff @(posedge rau_core_clk) tsoh_q_ca02h <= res_ca02h ? (NT'(1) << fbrt_q_ca02h) : NT'(tsl1_ca02h);""",
"""  always_ff @(posedge rau_core_clk) tsoh_q_ca02h <= s2oh_ca02h;""")
rep("""        else if (res_ca02h & hpkd_ca02h) fbr_q_ca02h <= 1'b0;""", """        else if (res_ca02h & hpkd_ca02h) fbr_q_ca02h <= 1'b0;   // the reserved waiter took its slot""")
rep("""  `CCV_ASSERT(one_effect,""", """  `CCV_ASSERT(pick_fresh, !stale_ca02h)   // WA rev 147: the hold keeps stage 2's winner fresh
  `CCV_ASSERT(one_effect,""")
# ---- step 50: a block's declarations before its statements (Verilator).
rep("""    sy_op_ca02h = dmd_ca02h ? 2'd2 : syfr_ca02h ? 2'd0 : act_ca02h ? 2'd3 : 2'd1;
    logic [WSL-1:0] s_dm, s_ac;
""", """    logic [WSL-1:0] s_dm, s_ac;
    sy_op_ca02h = dmd_ca02h ? 2'd2 : syfr_ca02h ? 2'd0 : act_ca02h ? 2'd3 : 2'd1;
""")
# ---- step 51: each lowest-pending pick steps past the last cycle's choice
# (option D: V(t-1) still holds it): free, activate, syu free, bind, dir-0
# retry and the bind's place, each from its V term less its event flop (exact).
rep("""  wire cfpa_ca02h = |cfp_v_ca02h;   // registered by mkd.py: |cfp_v_D
  wire capa_ca02h = |cap_v_ca02h;
  wire [NW-1:0] fpk1_ca02h = low32(cfp_v_ca02h);   // registered by mkd.py: low32(cfp_v_D)
  wire [NW-1:0] apk1_ca02h = low32(cap_v_ca02h);   // AC's candidate, before its grant
""", "")
rep("""  // ======== the cycle's decisions, on V ======================================
""", """  // ======== the cycle's decisions, on V ======================================
  // option D: each lowest-pending pick steps past the last cycle's choice,
  // which V(t-1) still holds (its event flop)
  logic [NS-1:0] sfq_q_ca02h;
  logic [NP-1:0] lpl_q_ca02h;
  wire [NW-1:0] cfpx_ca02h = cfp_v_ca02h & ~hfr_q_ca02h;
  wire [NW-1:0] capx2_ca02h = cap_v_ca02h & ~hac_q_ca02h;
  wire          cfpa_ca02h = |cfpx_ca02h;
  wire          capa_ca02h = |capx2_ca02h;
  wire [NW-1:0] fpk1_ca02h = low32(cfpx_ca02h);
  wire [NW-1:0] apk1_ca02h = low32(capx2_ca02h);   // AC's candidate, before its grant
""")
rep("""  wire          wsf_ca02h  = syl_ca02h & (|sfc_ca02h);""",
"""  wire [NS-1:0] sfx_ca02h  = sfc_ca02h & ~sfq_q_ca02h;
  wire [NS-1:0] sfs1x_ca02h = NS'(low32(32'(sfx_ca02h)));
  wire          wsf_ca02h  = syl_ca02h & (|sfx_ca02h);""")
s = s  # placeholder
rep("""                  ({WSL{syfr_ca02h}} & WSL'(enc32(32'(sfs1_ca02h)))) |""", """                  ({WSL{syfr_ca02h}} & WSL'(enc32(32'(sfs1x_ca02h)))) |""")
rep("""      essf_q_ca02h <= WSL'(enc32(32'(sfs1_ca02h)));""", """      essf_q_ca02h <= WSL'(enc32(32'(sfs1x_ca02h)));""")
rep("""  wire [NP-1:0]  bplr1_ca02h = NP'(low32(32'(pf_q_ca02h)));""", """  wire [NP-1:0]  bplr1_ca02h = NP'(low32(32'(pf_q_ca02h & ~lpl_q_ca02h)));""")
rep("""  wire           bfnd_ca02h = |cbp_v_ca02h;
  wire [NW-1:0]  bw1_ca02h  = low32(cbp_v_ca02h);
  wire [NW-1:0]  d0w1_ca02h = low32(cd0_v_ca02h);""",
"""  wire [NW-1:0]  cbpx_ca02h = cbp_v_ca02h & ~hbd_q_ca02h;
  wire           bfnd_ca02h = |cbpx_ca02h;
  wire [NW-1:0]  bw1_ca02h  = low32(cbpx_ca02h);
  wire [NW-1:0]  d0w1_ca02h = low32(cd0_v_ca02h & ~hd0_q_ca02h);
  always_ff @(posedge rau_core_clk) begin
    sfq_q_ca02h <= {NS{syfr_ca02h}} & sfs1x_ca02h;
    lpl_q_ca02h <= {NP{bfnd_ca02h}} & bplr1_ca02h;
  end""")
# ---- step 52: option D's send stage: a want from the event registers (t+1)
# goes a cycle later, so each channel's payload is registered with its want
# (enabled by it) and given to the credit source the cycle after (FLOPPED 0:
# pay_d the cycle after go). Exact.
import re as _re
_pd = []
def _sub(m):
    inst, want, pay = m.group(1), m.group(2), m.group(4)
    _pd.append((inst, want, pay))
    return m.group(0).replace(".pay_d(" + pay + ")", ".pay_d(pdq_%s_ca02h)" % inst)
s = _re.sub(r"\) (u_\w+) \(\s*\n\s*\.clk\(rau_core_clk\), \.rst_n\(rsto_cr02h_n\), \.want\((\w+)\),(.|\n)*?\.pay_d\((\{[^}]*\}|\w+)\)", _sub, s)
assert len(_pd) == 8, len(_pd)
blk = ["  // option D: each channel's payload, registered with its want (the send stage)"]
for inst, want, pay in _pd:
    blk.append("  logic [$bits(%s)-1:0] pdq_%s_ca02h;" % (pay, inst))
blk.append("  always_ff @(posedge rau_core_clk) begin")
for inst, want, pay in _pd:
    blk.append("    if (%s) pdq_%s_ca02h <= %s;" % (want, inst, pay))
blk.append("  end")
i = s.index("  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CR_DEPTH), .AVAIL(CR_AVAIL),\n    .PAY_W(2 + WW + WT1")
s = s[:i] + "\n".join(blk) + "\n" + s[i:]
# ---- step 53: fet_launch's pc and code come from rau_intake's capture of
# fsel (a flop there), so they arrive the cycle the credit source takes pay_d:
# they go to it straight, not through the send-stage register. Exact.
_o = "fl_pay_m_ca02h, fct_q_ca02h, asid_ca01h, fchi_ca01h, fclo_ca01h, fpc_ca01h,\n            flt_q_ca02h, flw_q_ca02h"
assert s.count(_o) == 2, s.count(_o)
s = s.replace("logic [$bits({" + _o + "})-1:0] pdq_u_fl_ca02h;",
    "logic [$bits({fl_pay_m_ca02h, fct_q_ca02h, asid_ca01h})-1:0] pdq_u_fla_ca02h;\n  logic [$bits({flt_q_ca02h, flw_q_ca02h})-1:0] pdq_u_flb_ca02h;")
s = s.replace("if (fl_w_ca02h) pdq_u_fl_ca02h <= {" + _o + "};",
    "if (fl_w_ca02h) pdq_u_fla_ca02h <= {fl_pay_m_ca02h, fct_q_ca02h, asid_ca01h};\n    if (fl_w_ca02h) pdq_u_flb_ca02h <= {flt_q_ca02h, flw_q_ca02h};")
assert s.count(".pay_d(pdq_u_fl_ca02h)") == 1
s = s.replace(".pay_d(pdq_u_fl_ca02h)", ".pay_d({pdq_u_fla_ca02h, fchi_ca01h, fclo_ca01h, fpc_ca01h, pdq_u_flb_ca02h})")
# ---- step 54: the trigger's warp terms index the rows by the trigger's
# CURRENT warp (tgw_q, the event register): under D the per-warp V vectors
# are registered and indexed here, in the decisions, not registered after the
# index (which read the last trigger's warp). Exact.
_m = "  // ======== the cycle's decisions, on V"
_j = s.index(_m); _j = s.index("\n", _j) + 1
_h, _t = s[:_j], s[_j:]
for a, b in [("tgs_ca02h", "tgsd_ca02h"), ("ta_ca02h", "tad_ca02h"), ("tc1_ca02h", "tc1d_ca02h"), ("tnw_ca02h", "tnwd_ca02h")]:
    _t = _re.sub(r"\b" + a + r"\b", b, _t)
_blk = """  wire [NW-1:0] tgsd_ca02h   = NW'(1) << tgw_q_ca02h;
  wire          tad_ca02h    = |(tgsd_ca02h & isa_ca02h & ~ifm_q_ca02h);   // a warp decided last cycle is not ACTIVE now
  wire          tcrstd_ca02h = |(tgsd_ca02h & crst_v_ca02h);
  wire          tprvd_ca02h  = |(tgsd_ca02h & cprv_v_ca02h);
  wire          tc1d_ca02h   = (tgl_q_ca02h | (DEMOTE == 1)) & tcrstd_ca02h & !tprvd_ca02h & (pt_ca01h != '0) & (tgr_q_ca02h < pt_ca01h);
  wire          tnwd_ca02h   = (SWAP | tprvd_ca02h) & !wanted_ca02h;
"""
s = _h + _blk + _t
# ---- step 55: the row-count checks compare the rows with the counts of the
# same cycle (mkd leaves a line marked D:now on the rows' own nets).
for _n in ("nmig_rows_ca02h", "nrsv_rows_ca02h", "nbnd_rows_ca02h"):
    _k = s.index("  wire [5:0] " + _n); _e = s.index("\n", _k)
    s = s[:_e] + "   // D:now" + s[_e:]
# ---- step 56: a dir-0 command's tier-1 field is its row's t1 (the model's
# c[w].t1), as HEAD's mg_t; it was dropped with the event-register payloads.
_o = "    for (int c = 0; c < NW; c++) emgp_s_ca02h = emgp_s_ca02h | ({WPL{hd0_q_ca02h[c] & !mgb_q_ca02h}} & cpl_q_ca02h[c]);\n"
assert s.count(_o) == 1
s = s.replace(_o, _o + "    for (int c = 0; c < NW; c++) emgt_s_ca02h = emgt_s_ca02h | ({WT1{hd0_q_ca02h[c]}} & ct1_q_ca02h[c]);\n")
# ---- step 57: the restores counter counts the activation as it applies
# (eac, the event's own cycle), a cycle after the decision like the rest.
_o = "    cinc_ca02h[8] = {1'b0, eac_ca02h};"
assert s.count(_o) == 1
s = s.replace(_o, _o + "   // D:now")
# ---- step 58: the fallback's victim, if decided on last cycle (in flight),
# waits a cycle for the view to show it (no demote, no count). Exact.
_o = "fbge_q_ca02h & !killing_ca01h & !dead_ca01h & (|fbe_ca02h);"
assert s.count(_o) == 1, s.count(_o)
s = s.replace(_o, "fbge_q_ca02h & !killing_ca01h & !dead_ca01h & (|fbe_ca02h) &\n                              !(|(fbvc_ca02h & ifm_q_ca02h));")
# ---- step 59: fallbackCount counts on the cycle's own tier-1 occupancy (the
# model's t1v at the cycle's start), not the view's.
_k = s.index("  wire          fcnt_ca02h = "); _e = s.index("\n", _k)
s = s[:_e] + "   // D:now" + s[_e:]
# ---- step 60: fallbackCount's order is the cycle's own (the model's ord at
# the cycle's start), not the view's.
_k = s.index("      ord_ca02h[c] = rdy_v_ca02h[c]"); _e = s.index("\n", _k)
s = s[:_e] + "   // D:now" + s[_e:]
# ---- step 61: rf's kill part is the kill end's own event (hke, with the
# free's event register), as HEAD.
_k = s.index("  assign rf_ca02h    = "); _e = s.index("\n", _k)
s = s[:_e] + "   // D:now" + s[_e:]
# ---- step 62: the kill's end is in flight the cycle it applies (hke): the
# view still shows its warps, so the pickers hold them out. Exact.
_o = "  wire  [NW-1:0] ifm_q_ca02h = hdm_q_ca02h | hfr_q_ca02h | hac_q_ca02h | hpk_q_ca02h | hbd_q_ca02h | hd0_q_ca02h;"
assert s.count(_o) == 1
s = s.replace(_o, "  wire  [NW-1:0] ifm_q_ca02h = hdm_q_ca02h | hfr_q_ca02h | hac_q_ca02h | hpk_q_ca02h | hbd_q_ca02h | hd0_q_ca02h |\n                               hke_ca02h;")
# ---- step 63: fbc >= dt as of the cycle: the counter resets on a new waiter
# and holds when not counting, so register both compares and what the
# counter did, and select (flops only, two levels). Exact.
_o = "  always_ff @(posedge rau_core_clk) fbge_q_ca02h <= (fbc_q_ca02h + WDT'(1)) >= dt_ca01h;"
assert s.count(_o) == 1
s = s.replace(_o, """  logic fgc_q_ca02h, fgi_q_ca02h, fg1_q_ca02h, fg0_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    fgc_q_ca02h <= rst_r02h | (fb_en_ca02h & fchg_ca02h);
    fgi_q_ca02h <= fb_en_ca02h & fcnt_ca02h;
    fg1_q_ca02h <= (fbc_q_ca02h + WDT'(1)) >= dt_ca01h;
    fg0_q_ca02h <= fbc_q_ca02h >= dt_ca01h;
  end
  assign fbge_q_ca02h = !fgc_q_ca02h & (fgi_q_ca02h ? fg1_q_ca02h : fg0_q_ca02h);""")
# ---- step 64: every warp picker holds out the whole in-flight set (what the
# last cycle decided on any warp, and the kill's end), not only its own last
# choice: a free must not follow a demote of the same warp. Exact.
for _a, _b in [("cfp_v_ca02h & ~hfr_q_ca02h", "cfp_v_ca02h & ~ifm_q_ca02h"), ("cap_v_ca02h & ~hac_q_ca02h", "cap_v_ca02h & ~ifm_q_ca02h"),
               ("cbp_v_ca02h & ~hbd_q_ca02h", "cbp_v_ca02h & ~ifm_q_ca02h"), ("cd0_v_ca02h & ~hd0_q_ca02h", "cd0_v_ca02h & ~ifm_q_ca02h")]:
    assert s.count(_a) == 1, _a
    s = s.replace(_a, _b)
# ---- step 65: an exit disables a demotion at once (the model demotes only an
# ACTIVE warp with no free pending, on its current state): the trigger and the
# fallback read the cycle's own free-pending bits (cfp_v, not the view's); a
# fallback victim that exited waits a cycle, as an in-flight one. Exact.
_o = "  wire          tad_ca02h    = |(tgsd_ca02h & isa_ca02h & ~ifm_q_ca02h);"
assert s.count(_o) == 1
s = s.replace(_o, "  wire [NW-1:0] fpn_ca02h    = cfp_v_ca02h;   // D:now\n  wire          tad_ca02h    = |(tgsd_ca02h & isa_ca02h & ~ifm_q_ca02h & ~fpn_ca02h);")
_o = "                              !(|(fbvc_ca02h & ifm_q_ca02h));"
assert s.count(_o) == 1
s = s.replace(_o, "                              !(|(fbvc_ca02h & (ifm_q_ca02h | fpn_ca02h)));")
# ---- step 66: the hold keeps a winner's state and slot fresh, but the
# reservation is fallbackCount's and goes with its waiter: a new first waiter
# in the free-slot order withdraws it between the stages (no pick). The
# assertion excludes that case alone.
_o = "`CCV_ASSERT(pick_fresh, !stale_ca02h)"
assert s.count(_o) == 1
s = s.replace(_o, "`CCV_ASSERT(pick_fresh, !stale_ca02h || (wr_ca02h && !frs_ca02h))")
# ---- step 67: the migration channels' credit, one send in flight less, at
# two levels: a restore with its trio needs two, so they keep three
# thresholds, as fet_launch (a thermometer of two less one cannot say two).
_o = "  logic [1:0] aothr_ca02h, dmthr_ca02h, sythr_ca02h, mcthr_ca02h, rmthr_ca02h, fmthr_ca02h, pmthr_ca02h;"
assert s.count(_o) == 1
s = s.replace(_o, "  logic [1:0] aothr_ca02h, dmthr_ca02h, sythr_ca02h, mcthr_ca02h;\n  logic [2:0] rmthr_ca02h, fmthr_ca02h, pmthr_ca02h;")
for _c in ("rm", "fm", "pm"):
    _a = ".NTHR(2), .THRESH(TH21)) u_%s (" % _c
    assert s.count(_a) == 1, _a
    s = s.replace(_a, ".NTHR(3), .THRESH(TH321)) u_%s (" % _c)
    _a = "  assign %scr_q_ca02h = emgv_q_ca02h ? {1'b0, %sthr_ca02h[1]} : %sthr_ca02h;" % (_c, _c, _c)
    assert s.count(_a) == 1, _a
    s = s.replace(_a, "  assign %scr_q_ca02h = emgv_q_ca02h ? %sthr_ca02h[2:1] : %sthr_ca02h[1:0];" % (_c, _c, _c))
# TH321 is declared after its first use now: move it beside TH21
_t = "  localparam logic [47:0] TH321 = {16'd3, 16'd2, 16'd1};\n"
assert s.count(_t) == 1
s = s.replace(_t, "")
_u = "  localparam logic [31:0] TH21 = {16'd2, 16'd1};\n"
assert s.count(_u) == 1
s = s.replace(_u, _u + _t)
# ---- step 68: the warp_in_cta popcount left for rau_admit (step 14), so the
# mutant that miscounted it becomes one that takes the context's index instead
_o = "  always_comb for (int c = 0; c < NW; c++) wk_ca01h[c] = adm_wk_ca01h[c*5 +: 5];\n"
assert s.count(_o) == 1
s = s.replace(_o, """  always_comb
`ifdef CCV_MUT_CWIC_INDEX   // run-rtl.sh's mutant: warp_in_cta taken as the context's index, not rau_admit's field
    for (int c = 0; c < NW; c++) wk_ca01h[c] = 5'(c);
`else
    for (int c = 0; c < NW; c++) wk_ca01h[c] = adm_wk_ca01h[c*5 +: 5];
`endif
""")
# ---- step 69: the view's migrating count lags last cycle's demote (edmv_q) and
# restore pick (d1v_q); both caps count them (conc0: two demotes on consecutive
# cycles, a restore beside last cycle's)
_o = "  wire          trig_ca02h  = tgv_q_ca02h & (DEMOTE != 2) & !bu_q_ca02h[0];\n"
assert s.count(_o) == 1
s = s.replace(_o, """  // the decisions' migrating count: the view's, with last cycle's demote and restore
  wire [2:0]    mgn0_ca02h  = mgc0_ca02h + 3'(edmv_q_ca02h) + 3'(d1v_q_ca02h);
  wire [2:0]    mgn1_ca02h  = mgc1_ca02h + 3'(edmv_q_ca02h) + 3'(d1v_q_ca02h);
  wire          capn_ca02h  = migx_ca02h ? (CONC ? (mgn1_ca02h >= 3'(MIG_MAX)) : (mgn1_ca02h != 3'd0))
                                         : (CONC ? (mgn0_ca02h >= 3'(MIG_MAX)) : (mgn0_ca02h != 3'd0));
""" + _o)
for k in ("dct", "dcf"):
    _o = "      else if (capx_ca02h)  %s_ca02h[4] = 2'd1;\n" % k
    assert s.count(_o) == 1
    s = s.replace(_o, "      else if (capn_ca02h)  %s_ca02h[4] = 2'd1;\n" % k)
for k in ("0", "1"):
    _o = "  wire [2:0]    infl%s_ca02h = mgc%s_ca02h + 3'(edmv_q_ca02h) + 3'(tgv_q_ca02h | fbpot_ca02h);\n" % (k, k)
    assert s.count(_o) == 1
    s = s.replace(_o, "  wire [2:0]    infl%s_ca02h = mgn%s_ca02h + 3'(tgv_q_ca02h | fbpot_ca02h);\n" % (k, k))
_o = """  wire          capx0_ca02h = CONC ? (mgc0_ca02h >= 3'(MIG_MAX)) : (mgc0_ca02h != 3'd0);
  wire          capx1_ca02h = CONC ? (mgc1_ca02h >= 3'(MIG_MAX)) : (mgc1_ca02h != 3'd0);
  wire          capx_ca02h  = migx_ca02h ? capx1_ca02h : capx0_ca02h;
"""
assert s.count(_o) == 1
s = s.replace(_o, "")
# ---- step 70: the fallback's victim is the oldest ACTIVE rank whatever its
# exit; an exiting one makes the fallback wait (step 65's fpn), as the model
# at pick_stages >= 2: fbe leaves cfp_v's cone
_o = "      fbe_ca02h[u] = t1v_v_ca02h[u] & t1k_v_ca02h[u] & (|(t1oh_ca02h[u] & isa_ca02h & ~cfp_v_ca02h));\n"
assert s.count(_o) == 1
s = s.replace(_o, "      fbe_ca02h[u] = t1v_v_ca02h[u] & t1k_v_ca02h[u] & (|(t1oh_ca02h[u] & isa_ca02h));\n")
# ---- step 71 (WA re:WI-65 (14) (1)): the in-flight mask is one registered
# vector, its next the OR of each in-flight flop's next and the kill end's
# (kend with the kill mask; a free row is in no picker's set, so the end's
# !qsf drops), in three (* keep *) copies by picker group: 0 deep at each
_o = """  wire  [NW-1:0] ifm_q_ca02h = hdm_q_ca02h | hfr_q_ca02h | hac_q_ca02h | hpk_q_ca02h | hbd_q_ca02h | hd0_q_ca02h |
                               hke_ca02h;   // in flight: the events
"""
assert s.count(_o) == 1
s = s.replace(_o, """  // in flight: the events, registered (step 71); a copy per picker group
  (* keep *) logic [NW-1:0] ifm_q_ca02h, ifmb_q_ca02h, ifmc_q_ca02h;
""")
_o = "  wire km_en_ca02h = kvq_q_ca02h;\n"
assert s.count(_o) == 1
s = s.replace(_o, _o + """  wire [NW-1:0] kmn_ca02h  = km_en_ca02h ? kmask_c_ca01h : km_q_ca02h;
  wire [NW-1:0] ifmn_ca02h = ({NW{dmd_ca02h}} & dmx_ca02h) | fr1_ca02h | act1_ca02h | pick_ca02h |
                             ({NW{bfnd_ca02h}} & bw1_ca02h) |
                             ({NW{!d1v_ca02h & mig3_ca02h}} & ~kin_ca02h & (bfnd_ca02h ? bw1_ca02h : d0w1_ca02h)) |
                             ({NW{kendl_ca01h}} & kmn_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin ifm_q_ca02h <= '0; ifmb_q_ca02h <= '0; ifmc_q_ca02h <= '0; end
    else begin ifm_q_ca02h <= ifmn_ca02h; ifmb_q_ca02h <= ifmn_ca02h; ifmc_q_ca02h <= ifmn_ca02h; end
  end
""")
for a, b in (("wire [NW-1:0]  sq_ca02h = eqb_ca02h & ~ifm_q_ca02h;", "wire [NW-1:0]  sq_ca02h = eqb_ca02h & ~ifmb_q_ca02h;"),
             ("wire [NW-1:0]  sp_ca02h = epb_ca02h & ~ifm_q_ca02h;", "wire [NW-1:0]  sp_ca02h = epb_ca02h & ~ifmb_q_ca02h;"),
             ("wire [NW-1:0]  so_ca02h = eob_ca02h & ~ifm_q_ca02h;", "wire [NW-1:0]  so_ca02h = eob_ca02h & ~ifmb_q_ca02h;"),
             ("anyq2_ca02h = |(isq_ca02h & ~ifm_q_ca02h);", "anyq2_ca02h = |(isq_ca02h & ~ifmb_q_ca02h);"),
             ("cbpx_ca02h = cbp_v_ca02h & ~ifm_q_ca02h;", "cbpx_ca02h = cbp_v_ca02h & ~ifmc_q_ca02h;"),
             ("low32(cd0_v_ca02h & ~ifm_q_ca02h);", "low32(cd0_v_ca02h & ~ifmc_q_ca02h);")):
    assert s.count(a) == 1, a
    s = s.replace(a, b)
# ---- step 72 (WA re:WI-65 (14), timing (2)): each candidate's freshness in
# parallel, apart from pkon and the credits; only the final select follows them
_o = """  wire           fst_ca02h  = (!wr_ca02h & selo_ca02h) ? (|(cand_ca02h & so_ca02h)) : (|(cand_ca02h & (sq_ca02h | sp_ca02h)));
  wire           frs_ca02h  = wr_ca02h ? (fbr_q_ca02h & (fbrw_q_ca02h == c1rw_q_ca02h) & (fbrt_q_ca02h == c1rt_q_ca02h))
                                       : !(fbr_q_ca02h & (|(s2oh_ca02h & fbts_ca02h)));
  wire           fresh_ca02h = fst_ca02h & !(|(s2oh_ca02h & t1occ_ca02h)) & frs_ca02h;
"""
assert s.count(_o) == 1
s = s.replace(_o, """  // each candidate's freshness, apart from the select (step 72)
  wire           frr_ca02h  = fbr_q_ca02h & (fbrw_q_ca02h == c1rw_q_ca02h) & (fbrt_q_ca02h == c1rt_q_ca02h);
  wire           frn_ca02h  = !(fbr_q_ca02h & (|(c1s_q_ca02h & fbts_ca02h)));
  wire           fsr_ca02h  = !(|(rts_ca02h & t1occ_ca02h));
  wire           fsn_ca02h  = !(|(c1s_q_ca02h & t1occ_ca02h)) & frn_ca02h;
  wire           fwr_ca02h  = |(rws_ca02h & (sq_ca02h | sp_ca02h));
  wire           fwq_ca02h  = |(c1q_q_ca02h & (sq_ca02h | sp_ca02h));
  wire           fwp_ca02h  = |(c1p_q_ca02h & (sq_ca02h | sp_ca02h));
  wire           fwo_ca02h  = |(c1o_q_ca02h & so_ca02h);
  wire           frs_ca02h  = wr_ca02h ? frr_ca02h : frn_ca02h;
  wire           fresh_ca02h = wr_ca02h ? (fwr_ca02h & fsr_ca02h & frr_ca02h)
                                        : (fsn_ca02h & (selq_ca02h ? fwq_ca02h : selp_ca02h ? fwp_ca02h : fwo_ca02h));
""")
# ---- step 73 (WA re:WI-65 (14), timing (3)): the fallback's victim from the
# flops, after them: each tier-1 slot's ACTIVE bit from its occupant's ACTIVE
# flop (isa, registered by mkd.py) and the slot's occupant, rank and kill-mark
# flops (t1h_q, t1o_q, t1k_q), never the view's deep next state
_o = """  logic [NT-1:0] fbe_ca02h, fbv1_ca02h;
  always_comb begin
    for (int u = 0; u < NT; u++)
      fbe_ca02h[u] = t1v_v_ca02h[u] & t1k_v_ca02h[u] & (|(t1oh_ca02h[u] & isa_ca02h));
    for (int u = 0; u < NT; u++) begin
      fbv1_ca02h[u] = fbe_ca02h[u];
      for (int v = 0; v < NT; v++)
        if (v != u && fbe_ca02h[v] && t1o_v_ca02h[u][v]) fbv1_ca02h[u] = 1'b0;
    end
  end
  logic [NW-1:0]  fbvc_ca02h;              // the victim's context, one-hot
  logic [WT1-1:0] fbvu_ca02h;              // and its tier-1 slot
  always_comb begin
    fbvc_ca02h = '0; fbvu_ca02h = '0;
    for (int u = 0; u < NT; u++) begin
      fbvc_ca02h = fbvc_ca02h | ({NW{fbv1_ca02h[u]}} & t1oh_ca02h[u]);
      if (fbv1_ca02h[u]) fbvu_ca02h = fbvu_ca02h | WT1'(u);
    end
  end
"""
assert s.count(_o) == 1
s = s.replace(_o, "")
_o = "  // ======== the cycle's decisions, on V"
assert s.count(_o) == 1
_j = s.index("\n", s.index(_o)) + 1
s = s[:_j] + """  // the fallback's victim, after the flops (step 73): a tier-1 slot's ACTIVE
  // bit is its occupant's ACTIVE flop
  logic [NT-1:0] t1a_ca02h, fbe_ca02h, fbv1_ca02h;
  always_comb begin
    for (int u = 0; u < NT; u++) begin
      t1a_ca02h[u] = |(t1h_q_ca02h[u] & isa_ca02h);
      fbe_ca02h[u] = t1v_v_ca02h[u] & t1k_q_ca02h[u] & t1a_ca02h[u];
    end
    for (int u = 0; u < NT; u++) begin
      fbv1_ca02h[u] = fbe_ca02h[u];
      for (int v = 0; v < NT; v++)
        if (v != u && fbe_ca02h[v] && t1o_q_ca02h[u][v]) fbv1_ca02h[u] = 1'b0;
    end
  end
  logic [NW-1:0]  fbvc_ca02h;              // the victim's context, one-hot
  logic [WT1-1:0] fbvu_ca02h;              // and its tier-1 slot
  always_comb begin
    fbvc_ca02h = '0; fbvu_ca02h = '0;
    for (int u = 0; u < NT; u++) begin
      fbvc_ca02h = fbvc_ca02h | ({NW{fbv1_ca02h[u]}} & t1h_q_ca02h[u]);
      if (fbv1_ca02h[u]) fbvu_ca02h = fbvu_ca02h | WT1'(u);
    end
  end

""" + s[_j:]
# ---- step 74 (WA re:WI-65 (14) (2)): the fallback's liveness. A wanted
# fallback (a waiter counted to its threshold, no kill, demotes on) waits on its
# victim (none ACTIVE, or exiting or in flight) at most FB_LIVE cycles, the
# unit's bound from its free and migration lengths (0: not checked); a decline
# (cap, place, credit) is not a victim wait. The mutant waits on an exiting
# victim for good.
_o = "  parameter bit FALLBACK = 1'b1,\n"
assert s.count(_o) == 1
s = s.replace(_o, _o + "  parameter int FB_LIVE  = 0,          // assertion fb_live's bound in cycles (0: unchecked)\n")
_o = """                              fbge_q_ca02h & !killing_ca01h & !dead_ca01h & (|fbe_ca02h) &
                              !(|(fbvc_ca02h & (ifm_q_ca02h | fpn_ca02h)));
"""
assert s.count(_o) == 1
s = s.replace(_o, """                              fbge_q_ca02h & !killing_ca01h & !dead_ca01h & fbvok_ca02h;
""")
_o = "  wire          fbon_ca02h  = "
assert s.count(_o) == 1
s = s.replace(_o, """  // the victim can go: one ACTIVE, neither exiting nor in flight
`ifdef CCV_MUT_FB_EXIT_FOREVER   // run-rtl.sh's mutant: once its victim is seen exiting, the fallback waits on it for good
  logic fbxf_q_ca02h;
  always_ff @(posedge rau_core_clk)
    if (rst_r02h | !fbwv_q_ca02h | fbf_q_ca02h) fbxf_q_ca02h <= 1'b0;
    else if (|(fbvc_ca02h & fpn_ca02h)) fbxf_q_ca02h <= 1'b1;
  wire          fbvok_ca02h = (|fbe_ca02h) & !(|(fbvc_ca02h & (ifm_q_ca02h | fpn_ca02h))) & !fbxf_q_ca02h;
`else
  wire          fbvok_ca02h = (|fbe_ca02h) & !(|(fbvc_ca02h & (ifm_q_ca02h | fpn_ca02h)));
`endif
""" + _o)
_o = "  `CCV_ASSERT(one_effect,"
assert s.count(_o) == 1
s = s.replace(_o, """`ifndef SYNTHESIS
  // the fallback's liveness (WA re:WI-65 (14) (2)): cycles a wanted fallback has
  // waited on its victim (one exists: an ACTIVE tier-1 rank exiting or in flight)
  wire fbwt_ca02h = fbpot_ca02h & !bu_q_ca02h[0] & (dt_ca01h != '0) & fbge_q_ca02h &
                    !killing_ca01h & !dead_ca01h & !dmdt_ca02h & (|fbe_ca02h) & !fbvok_ca02h;
  logic [15:0] fbl_q_ca02h;
  always_ff @(posedge rau_core_clk)
    if (rst_r02h | !fbwt_ca02h) fbl_q_ca02h <= '0;
    else if (fbl_q_ca02h != '1) fbl_q_ca02h <= fbl_q_ca02h + 16'd1;
`endif
  `CCV_ASSERT(fb_live, FB_LIVE == 0 || fbl_q_ca02h <= 16'(FB_LIVE))
""" + _o)
# ---- step 75 (WA re:WI-65 (16)): batch join order. The seniors are the
# waiters that stood when the batch began; the head is the oldest senior on the
# slot order, so it changes only when served or no longer waiting.
_o = """      hdo_ca02h[c] = ord_ca02h[c] & !(|(ordm_q_ca02h[c] & ord_ca02h));
    end
"""
assert s.count(_o) == 1
s = s.replace(_o, """    end
  // the batch: senior flops (32), the next batch only when no senior is left
  logic [NW-1:0] sen_q_ca02h, sen_v_ca02h;
`ifdef CCV_MUT_BATCH_REBUILD   // run-rtl.sh's mutant: every cycle a new batch (head_stable)
  assign sen_v_ca02h = ord_ca02h;
`else
  assign sen_v_ca02h = (|(sen_q_ca02h & ord_ca02h)) ? sen_q_ca02h & ord_ca02h : ord_ca02h;
`endif
  wire sen_en_ca02h = fb_en_ca02h | (|sen_q_ca02h);
  always_ff @(posedge rau_core_clk)
    if (rst_r02h) sen_q_ca02h <= '0;
    else if (sen_en_ca02h) sen_q_ca02h <= sen_v_ca02h;
  always_comb
    for (int c = 0; c < NW; c++) begin
`ifdef CCV_MUT_JOIN_YOUNGEST   // run-rtl.sh's mutant: the newest senior (the bench's join order)
      hdo_ca02h[c] = 1'b0;
      for (int d = 0; d < NW; d++) if (d != c) hdo_ca02h[c] = hdo_ca02h[c] | (ordm_q_ca02h[d][c] & sen_v_ca02h[d]);
      hdo_ca02h[c] = sen_v_ca02h[c] & !hdo_ca02h[c];
`else
      hdo_ca02h[c] = sen_v_ca02h[c] & !(|(ordm_q_ca02h[c] & sen_v_ca02h));
`endif
    end
""")
_o = "  wire          fsame_ca02h = (|(fbwoh_ca02h & ord_ca02h)) & !(|(fbwm_ca02h & ord_ca02h));"
assert s.count(_o) == 1
s = s.replace(_o, """`ifdef CCV_MUT_JOIN_YOUNGEST
  logic [NW-1:0] fbwy_ca02h;   // the waiter's column of ordm: those younger
  always_comb for (int d = 0; d < NW; d++) fbwy_ca02h[d] = |(fbwoh_ca02h & ordm_q_ca02h[d]);
  wire          fsame_ca02h = (|(fbwoh_ca02h & sen_v_ca02h)) & !(|(fbwy_ca02h & sen_v_ca02h));
`else
  wire          fsame_ca02h = (|(fbwoh_ca02h & sen_v_ca02h)) & !(|(fbwm_ca02h & sen_v_ca02h));
`endif""")
_o = "  `CCV_ASSERT(pick_fresh, !stale_ca02h || (wr_ca02h && !frs_ca02h))"
assert s.count(_o) == 1
_e = s.index("\n", s.index(_o))
s = s[:s.index(_o)] + """`ifndef SYNTHESIS
  logic srv_q_ca02h;   // the reserved waiter took its slot last cycle
  always_ff @(posedge rau_core_clk) srv_q_ca02h <= !rst_r02h & res_ca02h & hpkd_ca02h;
`endif
  // re:WI-65 (16): a stale reserved pick only when its head was served or left the order
  `CCV_ASSERT(pick_fresh, !stale_ca02h || (wr_ca02h && !frs_ca02h && (srv_q_ca02h || !ord_ca02h[c1rw_q_ca02h])))
  // the head changes only when served, no longer waiting, or a kill ended its wait
  `CCV_ASSERT(head_stable, !(fb_en_ca02h && fbwv_q_ca02h && fchg_ca02h && (|(fbwoh_ca02h & ord_ca02h))) ||
                           killing_ca01h || dead_ca01h)""" + s[_e:]
# ---- step 76: no bind for a context in the kill (rau_core decideMig; the
# bench's bind). The lowest drained binder in the kill takes no place and no
# send this cycle; seed 5 under batch order met it on a kv cycle.
_o = """  wire           bfnd_ca02h = |cbpx_ca02h;
  wire [NW-1:0]  bw1_ca02h  = low32(cbpx_ca02h);
"""
assert s.count(_o) == 1
s = s.replace(_o, """  wire [NW-1:0]  bw1_ca02h  = low32(cbpx_ca02h);
`ifdef CCV_MUT_BIND_IN_KILL
  wire           bfnd_ca02h = |cbpx_ca02h;   // a control: the bind takes its place though the binder is in the kill
`else
  wire           bfnd_ca02h = (|cbpx_ca02h) & !(|(bw1_ca02h & kin_ca02h));   // none in the kill
`endif
""")
_o = "  wire           mgb_ca02h  = bfnd_ca02h & !d1v_ca02h & mig3_ca02h & !(|(bw1_ca02h & kin_ca02h));"
assert s.count(_o) == 1
s = s.replace(_o, "  wire           mgb_ca02h  = bfnd_ca02h & !d1v_ca02h & mig3_ca02h;")
# ---- step 78 (timing; no change of function): the head's two mins in
# parallel, the senior one and the order one, selected at the end; and the
# same-head test as ord[fbw], since the head is always a senior (assertion
# head_in_batch) and the oldest of them.
_o = """`else
      hdo_ca02h[c] = sen_v_ca02h[c] & !(|(ordm_q_ca02h[c] & sen_v_ca02h));
`endif
    end
"""
assert s.count(_o) == 1
s = s.replace(_o, """`else
      hdo_ca02h[c] = sen_v_ca02h[c] & !(|(ordm_q_ca02h[c] & sen_v_ca02h));
`endif
    end
  // the same head, apart: the oldest senior still in the order, else the
  // oldest in the order (a new batch), each over flops and ord
  logic [NW-1:0] sno_ca02h, hds_ca02h, hdn_ca02h;
  always_comb
    for (int c = 0; c < NW; c++) begin
      sno_ca02h[c] = sen_q_ca02h[c] & ord_ca02h[c];
      hds_ca02h[c] = sno_ca02h[c] & !(|(ordm_q_ca02h[c] & sno_ca02h));
      hdn_ca02h[c] = ord_ca02h[c] & !(|(ordm_q_ca02h[c] & ord_ca02h));
    end
  wire          sany_ca02h = |sno_ca02h;
""")
_o = "  wire [WW-1:0] fwn_ca02h  = enc32(hdo_ca02h);"
assert s.count(_o) == 1
s = s.replace(_o, """`ifdef CCV_MUT_JOIN_YOUNGEST
  wire [WW-1:0] fwn_ca02h  = enc32(hdo_ca02h);
`elsif CCV_MUT_BATCH_REBUILD
  wire [WW-1:0] fwn_ca02h  = enc32(hdo_ca02h);
`else
  wire [WW-1:0] fwn_ca02h  = sany_ca02h ? enc32(hds_ca02h) : enc32(hdn_ca02h);
`endif""")
_o = """`else
  wire          fsame_ca02h = (|(fbwoh_ca02h & sen_v_ca02h)) & !(|(fbwm_ca02h & sen_v_ca02h));
`endif"""
assert s.count(_o) == 1
s = s.replace(_o, """`elsif CCV_MUT_BATCH_REBUILD
  wire          fsame_ca02h = (|(fbwoh_ca02h & sen_v_ca02h)) & !(|(fbwm_ca02h & sen_v_ca02h));
`else
  wire          fsame_ca02h = |(fbwoh_ca02h & ord_ca02h);   // the head is the oldest senior: in ord, it stays
`endif""")
_o = "  // the head changes only when served, no longer waiting, or a kill ended its wait"
assert s.count(_o) == 1
s = s.replace(_o, """  // the head is a senior, the batch's oldest (what the same-head test relies on)
  `CCV_ASSERT(head_in_batch, !fbwv_q_ca02h || (|(fbwoh_ca02h & sen_q_ca02h)))
""" + _o)
# ---- step 77: fallbackCount's order is the view's (option D), as every other
# decision: ord reads rdy_v and isq as registered. Step 60's exception put
# rdy_v's apply (~23 NGD) under the head, the batch and fchg. The model and the
# bench read the last cycle's masks.
_o = "      ord_ca02h[c] = rdy_v_ca02h[c] & ((RESTORE & !bu_q_ca02h[1]) | isq_ca02h[c]);   // D:now"
assert s.count(_o) == 1
s = s.replace(_o, "      ord_ca02h[c] = rdy_v_ca02h[c] & ((RESTORE & !bu_q_ca02h[1]) | isq_ca02h[c]);")
# ---- step 77b (WA re:WI-65 (19)): the view's order less those in flight
# (ifm_q: a head served last cycle, or a kill's end), flops 0 deep at the
# picker, so a served head leaves the order with the served cycle's count.
_o = "      ord_ca02h[c] = rdy_v_ca02h[c] & ((RESTORE & !bu_q_ca02h[1]) | isq_ca02h[c]);"
assert s.count(_o) == 1
s = s.replace(_o, """`ifdef CCV_MUT_FB_VIEW77
      ord_ca02h[c] = rdy_v_ca02h[c] & ((RESTORE & !bu_q_ca02h[1]) | isq_ca02h[c]);
`else
      ord_ca02h[c] = rdy_v_ca02h[c] & ((RESTORE & !bu_q_ca02h[1]) | isq_ca02h[c]) & !ifm_q_ca02h[c];
`endif""")
# ---- step 79 (TI-784; WA re:PI-19): the cap is CCV_RAU_MIG_MAX, its own
# param (derived = CCV_TIER1_WARPS), not the tier-1 size
_o = "  parameter int MIG_MAX  = ccv_params_pkg::CCV_TIER1_WARPS,"
assert s.count(_o) == 1
s = s.replace(_o, "  parameter int MIG_MAX  = ccv_params_pkg::CCV_RAU_MIG_MAX,")
# ---- step 80 (timing; no change of function): the demote's decision and
# CTA without the trigger's decision in series with the fallback's, and the
# victim's checks per tier-1 slot (OR distributes over the one-hot select).
# dmd = dmdt | (!dmdt & X) = dmdt | X.
_o = """  wire          dmd_ca02h = dmdt_ca02h | dmdf_ca02h;"""
assert s.count(_o) == 1
s = s.replace(_o, """  wire          dmdk_ca02h = !kpf_ca01h & !capn_ca02h & plokr_ca02h & cr5_ca02h;   // dcf's priority, passed
  wire          dmd_ca02h = dmdt_ca02h | (fbon2_ca02h & dmdk_ca02h);""")
_o = """  wire          fbon_ca02h  = !dmdt_ca02h & fbpot_ca02h & !bu_q_ca02h[0] & (dt_ca01h != '0) &
                              fbge_q_ca02h & !killing_ca01h & !dead_ca01h & fbvok_ca02h;"""
assert s.count(_o) == 1
s = s.replace(_o, """  wire          fbon2_ca02h = fbpot_ca02h & !bu_q_ca02h[0] & (dt_ca01h != '0) &
                              fbge_q_ca02h & !killing_ca01h & !dead_ca01h & fbvok_ca02h;
  wire          fbon_ca02h  = !dmdt_ca02h & fbon2_ca02h;""")
for _o, _n in [("  wire          fbvok_ca02h = (|fbe_ca02h) & !(|(fbvc_ca02h & (ifm_q_ca02h | fpn_ca02h))) & !fbxf_q_ca02h;",
                "  wire          fbvok_ca02h = (|fbe_ca02h) & !(|(fbv1_ca02h & fbbad_ca02h)) & !fbxf_q_ca02h;"),
               ("  wire          fbvok_ca02h = (|fbe_ca02h) & !(|(fbvc_ca02h & (ifm_q_ca02h | fpn_ca02h)));",
                "  wire          fbvok_ca02h = (|fbe_ca02h) & !(|(fbv1_ca02h & fbbad_ca02h));")]:
    assert s.count(_o) == 1; s = s.replace(_o, _n)
_o = "`ifdef CCV_MUT_FB_EXIT_FOREVER   // run-rtl.sh's mutant: once its victim is seen exiting, the fallback waits on it for good"
assert s.count(_o) == 1
s = s.replace(_o, """  // per tier-1 slot: its context in flight or exiting, and its CTA slot
  logic [NT-1:0]  fbbad_ca02h;
  logic [WSL-1:0] ctu_ca02h [NT];
  always_comb begin
    for (int u = 0; u < NT; u++) begin
      fbbad_ca02h[u] = |(t1h_q_ca02h[u] & (ifm_q_ca02h | fpn_ca02h));
      ctu_ca02h[u] = '0;
      for (int c = 0; c < NW; c++) if (t1h_q_ca02h[u][c]) ctu_ca02h[u] = ctu_ca02h[u] | ccta_q_ca02h[c];
    end
  end
""" + _o)
# the demote's CTA slot: the trigger's warp, else the victim's slot (read only with dmd)
_o = """      if (dmx_ca02h[c]) sdm_ca02h = sdm_ca02h | ccta_q_ca02h[c];
      if (apk1_ca02h[c]) sac_ca02h = sac_ca02h | ccta_q_ca02h[c];
    end
  end"""
assert s.count(_o) == 1
s = s.replace(_o, """      if (apk1_ca02h[c]) sac_ca02h = sac_ca02h | ccta_q_ca02h[c];
    end
    if (dmdt_ca02h) sdm_ca02h = ccta_q_ca02h[tgw_q_ca02h];
    else for (int u = 0; u < NT; u++) if (fbv1_ca02h[u]) sdm_ca02h = sdm_ca02h | ctu_ca02h[u];
  end""")
_o = """    for (int c = 0; c < NW; c++) begin
      if (dmx_ca02h[c]) s_dm = s_dm | ccta_q_ca02h[c];
      if (apk1_ca02h[c]) s_ac = s_ac | ccta_q_ca02h[c];
    end"""
assert s.count(_o) == 1
s = s.replace(_o, """    for (int c = 0; c < NW; c++) begin
      if (apk1_ca02h[c]) s_ac = s_ac | ccta_q_ca02h[c];
    end
    s_dm = sdm_ca02h;""")
# ---- step 81 (timing; no change of function): the activate's mask per bit
# (apk1 is one-hot, so |(apk1 & ~kin) & apk1[c] = apk1[c] & ~kin[c]), and the
# park-ahead flag from one oldest of both candidate sets: the park candidate is
# ahead of the queue candidate exactly when the oldest of the two sets is a
# park candidate that is no queue candidate (ordm a strict order; an
# assertion holds it to the two-min form).
_o = "  wire [NW-1:0] act1_ca02h = {NW{act_ca02h}} & apk1_ca02h;"
assert s.count(_o) == 1
s = s.replace(_o, """  wire          actk_ca02h = aocr_q_ca02h[0] & syl_ca02h & !wfr0_ca02h & !dmd_ca02h & !wsf_ca02h;
  wire [NW-1:0] act1_ca02h = {NW{actk_ca02h}} & apk1_ca02h & ~kin_ca02h;""")
_o = """  logic          pbq_ca02h;   // the park candidate ahead of the queue candidate
  always_comb begin
    pbq_ca02h = 1'b0;
    for (int c = 0; c < NW; c++) pbq_ca02h = pbq_ca02h | (mq_ca02h[c] & (|(ordf_ca02h[c*NW +: NW] & mp_ca02h)));
  end"""
assert s.count(_o) == 1
s = s.replace(_o, """  // the park candidate ahead of the queue candidate: the oldest of both is park only
  wire [NW-1:0]  mu_ca02h  = mmin(xq_ca02h | xp_ca02h, ordf_ca02h);
  wire           pbq_ca02h = (|xq_ca02h) & (|(mu_ca02h & xp_ca02h & ~xq_ca02h));
`ifndef SYNTHESIS
  logic          pbq2_ca02h;   // the two-min form
  always_comb begin
    pbq2_ca02h = 1'b0;
    for (int c = 0; c < NW; c++) pbq2_ca02h = pbq2_ca02h | (mq_ca02h[c] & (|(ordf_ca02h[c*NW +: NW] & mp_ca02h)));
  end
`endif
  `CCV_ASSERT(pbq_one_min, pbq_ca02h == pbq2_ca02h)""")
# ---- step 84 (WA re:WI-67 (c); timing, no change of function): the
# in-flight mask as this cycle's decisions carried encoded, a valid flop and
# the context's 5-bit id per kind (each valid driven by its decision alone,
# the id from the kind's encoder beside it), and the kill's end held as a mask.
# The pickers decode it; the trigger and the victim's check compare ids.
# The assertion ifm_same holds the decode to the old registered ifmn.
_o = """  // in flight: the events, registered (step 71); a copy per picker group
  (* keep *) logic [NW-1:0] ifm_q_ca02h, ifmb_q_ca02h, ifmc_q_ca02h;"""
assert s.count(_o) == 1
s = s.replace(_o, """  // in flight (step 84, WA re:WI-67 (c)): last cycle's decisions by kind,
  // valid and context id (0 demote, 1 free, 2 activate, 3 pick, 4 bind,
  // 5 dir-0 retry), and the kill's end as a mask; a decode per picker group
  logic [5:0]    ifv_q_ca02h;
  logic [WW-1:0] ifi_q_ca02h [6];
  logic [NW-1:0] ifk_q_ca02h;
  function automatic logic [NW-1:0] ifdec(input logic [5:0] v, input logic [WW-1:0] id [6], input logic [NW-1:0] k);
    ifdec = k;
    for (int j = 0; j < 6; j++) ifdec = ifdec | ({NW{v[j]}} & (NW'(1) << id[j]));
  endfunction
  function automatic logic ifhas(input logic [5:0] v, input logic [WW-1:0] id [6], input logic [WW-1:0] w);
    ifhas = 1'b0;
    for (int j = 0; j < 6; j++) ifhas = ifhas | (v[j] & (id[j] == w));
  endfunction
  (* keep *) wire [NW-1:0] ifm_q_ca02h  = ifdec(ifv_q_ca02h, ifi_q_ca02h, ifk_q_ca02h);
  (* keep *) wire [NW-1:0] ifmb_q_ca02h = ifdec(ifv_q_ca02h, ifi_q_ca02h, ifk_q_ca02h);
  (* keep *) wire [NW-1:0] ifmc_q_ca02h = ifdec(ifv_q_ca02h, ifi_q_ca02h, ifk_q_ca02h);
  // each tier-1 slot's context id
  logic [WW-1:0] cid_ca02h [NT];
  always_comb for (int u = 0; u < NT; u++) cid_ca02h[u] = enc32(32'(t1h_q_ca02h[u]));""")
# the trigger's warp: one id compare per kind, not a 32-wide mask
_o = "  wire          tad_ca02h    = |(tgsd_ca02h & isa_ca02h & ~ifm_q_ca02h & ~fpn_ca02h);   // a warp decided last cycle is not ACTIVE now"
assert s.count(_o) == 1
s = s.replace(_o, """  wire          tgif_ca02h   = ifk_q_ca02h[tgw_q_ca02h] | ifhas(ifv_q_ca02h, ifi_q_ca02h, tgw_q_ca02h);
  wire          tad_ca02h    = isa_ca02h[tgw_q_ca02h] & !tgif_ca02h & !fpn_ca02h[tgw_q_ca02h];   // a warp decided last cycle is not ACTIVE now""")
_o = "      fbbad_ca02h[u] = |(t1h_q_ca02h[u] & (ifm_q_ca02h | fpn_ca02h));"
assert s.count(_o) == 1
s = s.replace(_o, """      fbbad_ca02h[u] = (|(t1h_q_ca02h[u] & (ifk_q_ca02h | fpn_ca02h))) |
                       ((|t1h_q_ca02h[u]) & ifhas(ifv_q_ca02h, ifi_q_ca02h, cid_ca02h[u]));""")
_o = """  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin ifm_q_ca02h <= '0; ifmb_q_ca02h <= '0; ifmc_q_ca02h <= '0; end
    else begin ifm_q_ca02h <= ifmn_ca02h; ifmb_q_ca02h <= ifmn_ca02h; ifmc_q_ca02h <= ifmn_ca02h; end
  end"""
assert s.count(_o) == 1
s = s.replace(_o, """  // the demote's context: the trigger's warp, else the victim's slot's context
  logic [WW-1:0] idfb_ca02h;
  always_comb begin
    idfb_ca02h = '0;
    for (int u = 0; u < NT; u++) idfb_ca02h = idfb_ca02h | ({WW{fbv1_ca02h[u]}} & cid_ca02h[u]);
  end
  wire [WW-1:0] idpk_ca02h = wr_ca02h ? c1rw_q_ca02h : selq_ca02h ? enc32(32'(c1q_q_ca02h)) :
                             selp_ca02h ? enc32(32'(c1p_q_ca02h)) : enc32(32'(c1o_q_ca02h));
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin ifv_q_ca02h <= '0; ifk_q_ca02h <= '0; end
    else begin
      ifv_q_ca02h <= {mgr_ca02h, bfnd_ca02h, hpkd_ca02h, act_ca02h, afr_ca02h, dmd_ca02h};
      ifk_q_ca02h <= {NW{kendl_ca01h}} & kmn_ca02h;
    end
    ifi_q_ca02h[0] <= dmdt_ca02h ? tgw_q_ca02h : idfb_ca02h;
    ifi_q_ca02h[1] <= enc32(32'(fpk1_ca02h));
    ifi_q_ca02h[2] <= enc32(32'(apk1_ca02h));
    ifi_q_ca02h[3] <= idpk_ca02h;
    ifi_q_ca02h[4] <= enc32(32'(bw1_ca02h));
    ifi_q_ca02h[5] <= enc32(32'(d0w1_ca02h));
  end
`ifndef SYNTHESIS
  logic [NW-1:0] ifmo_q_ca02h;   // the old registered mask
  always_ff @(posedge rau_core_clk) ifmo_q_ca02h <= rst_r02h ? '0 : ifmn_ca02h;
`endif
  `CCV_ASSERT(ifm_same, ifm_q_ca02h == ifmo_q_ca02h)
  `CCV_ASSERT(t1h_onehot, $countones(t1h_q_ca02h[0]) <= 1 && $countones(t1h_q_ca02h[1]) <= 1 &&
                          $countones(t1h_q_ca02h[2]) <= 1 && $countones(t1h_q_ca02h[3]) <= 1)""")
# ---- step 85 (WA re:WI-67 (c), refined; timing, no change of function): each
# reader decodes only the kinds its state can hold, by the overlap census
# (rau_ctx and conc0, 4 seeds each): free-pending meets only a free, the
# activate set only an activate, the pick sets only a pick, the bind set only
# a bind, the dir-0 set only a dir-0 retry, the trigger's ACTIVE warp only a
# demote or a free; the kill's end applies to all. An assertion per reader
# holds its pruned mask to the full decode on its set.
_o = '  (* keep *) wire [NW-1:0] ifm_q_ca02h  = ifdec(ifv_q_ca02h, ifi_q_ca02h, ifk_q_ca02h);\n  (* keep *) wire [NW-1:0] ifmb_q_ca02h = ifdec(ifv_q_ca02h, ifi_q_ca02h, ifk_q_ca02h);\n  (* keep *) wire [NW-1:0] ifmc_q_ca02h = ifdec(ifv_q_ca02h, ifi_q_ca02h, ifk_q_ca02h);'
assert s.count(_o) == 1
s = s.replace(_o, "  wire [NW-1:0] ifm_q_ca02h = ifdec(ifv_q_ca02h, ifi_q_ca02h, ifk_q_ca02h);   // the full mask, for the checks\n  // a reader's mask: the kill's end, and the one kind its set can meet\n  wire [NW-1:0] imfr_ca02h = ifk_q_ca02h | ({NW{ifv_q_ca02h[1]}} & (NW'(1) << ifi_q_ca02h[1]));\n  wire [NW-1:0] imac_ca02h = ifk_q_ca02h | ({NW{ifv_q_ca02h[2]}} & (NW'(1) << ifi_q_ca02h[2]));\n  wire [NW-1:0] impk_ca02h = ifk_q_ca02h | ({NW{ifv_q_ca02h[3]}} & (NW'(1) << ifi_q_ca02h[3]));\n  wire [NW-1:0] imbd_ca02h = ifk_q_ca02h | ({NW{ifv_q_ca02h[4]}} & (NW'(1) << ifi_q_ca02h[4]));\n  wire [NW-1:0] imd0_ca02h = ifk_q_ca02h | ({NW{ifv_q_ca02h[5]}} & (NW'(1) << ifi_q_ca02h[5]));")
_o = '  wire          tgif_ca02h   = ifk_q_ca02h[tgw_q_ca02h] | ifhas(ifv_q_ca02h, ifi_q_ca02h, tgw_q_ca02h);'
assert s.count(_o) == 1
s = s.replace(_o, '  wire          tgif_ca02h   = ifk_q_ca02h[tgw_q_ca02h] | (ifv_q_ca02h[0] & (ifi_q_ca02h[0] == tgw_q_ca02h)) |\n                             (ifv_q_ca02h[1] & (ifi_q_ca02h[1] == tgw_q_ca02h));\n  `CCV_ASSERT(ifp_isa, !isa_ca02h[tgw_q_ca02h] || tgif_ca02h == ifm_q_ca02h[tgw_q_ca02h])')
_o = '  wire [NW-1:0] cfpx_ca02h = cfp_v_ca02h & ~ifm_q_ca02h;'
assert s.count(_o) == 1
s = s.replace(_o, '  wire [NW-1:0] cfpx_ca02h = cfp_v_ca02h & ~imfr_ca02h;\n  `CCV_ASSERT(ifp_cfp, (cfp_v_ca02h & imfr_ca02h) == (cfp_v_ca02h & ifm_q_ca02h))')
_o = '  wire [NW-1:0] capx2_ca02h = cap_v_ca02h & ~ifm_q_ca02h;'
assert s.count(_o) == 1
s = s.replace(_o, '  wire [NW-1:0] capx2_ca02h = cap_v_ca02h & ~imac_ca02h;\n  `CCV_ASSERT(ifp_cap, (cap_v_ca02h & imac_ca02h) == (cap_v_ca02h & ifm_q_ca02h))')
_o = "  wire [NW-1:0]  sq_ca02h = eqb_ca02h & ~ifmb_q_ca02h;   // each kind's state now\n  wire [NW-1:0]  sp_ca02h = epb_ca02h & ~ifmb_q_ca02h;\n  wire [NW-1:0]  so_ca02h = eob_ca02h & ~ifmb_q_ca02h;"
assert s.count(_o) == 1
s = s.replace(_o, "  wire [NW-1:0]  sq_ca02h = eqb_ca02h & ~impk_ca02h;   // each kind's state now\n  wire [NW-1:0]  sp_ca02h = epb_ca02h & ~impk_ca02h;\n  wire [NW-1:0]  so_ca02h = eob_ca02h & ~impk_ca02h;\n  `CCV_ASSERT(ifp_pkset, ((eqb_ca02h | epb_ca02h | eob_ca02h) & impk_ca02h) == ((eqb_ca02h | epb_ca02h | eob_ca02h) & ifm_q_ca02h))")
_o = '  wire           anyq2_ca02h = |(isq_ca02h & ~ifmb_q_ca02h);'
assert s.count(_o) == 1
s = s.replace(_o, '  wire           anyq2_ca02h = |(isq_ca02h & ~impk_ca02h);\n  `CCV_ASSERT(ifp_isq, (isq_ca02h & impk_ca02h) == (isq_ca02h & ifm_q_ca02h))')
_o = '  wire [NW-1:0]  cbpx_ca02h = cbp_v_ca02h & ~ifmc_q_ca02h;'
assert s.count(_o) == 1
s = s.replace(_o, '  wire [NW-1:0]  cbpx_ca02h = cbp_v_ca02h & ~imbd_ca02h;\n  `CCV_ASSERT(ifp_cbp, (cbp_v_ca02h & imbd_ca02h) == (cbp_v_ca02h & ifm_q_ca02h))')
_o = '  wire [NW-1:0]  d0w1_ca02h = low32(cd0_v_ca02h & ~ifmc_q_ca02h);'
assert s.count(_o) == 1
s = s.replace(_o, '  wire [NW-1:0]  d0w1_ca02h = low32(cd0_v_ca02h & ~imd0_ca02h);\n  `CCV_ASSERT(ifp_cd0, (cd0_v_ca02h & imd0_ca02h) == (cd0_v_ca02h & ifm_q_ca02h))')
_o = '      ord_ca02h[c] = rdy_v_ca02h[c] & ((RESTORE & !bu_q_ca02h[1]) | isq_ca02h[c]) & !ifm_q_ca02h[c];'
assert s.count(_o) == 1
s = s.replace(_o, '      ord_ca02h[c] = rdy_v_ca02h[c] & ((RESTORE & !bu_q_ca02h[1]) | isq_ca02h[c]) & !impk_ca02h[c];')
_o = '  `CCV_ASSERT(ifm_same, ifm_q_ca02h == ifmo_q_ca02h)'
assert s.count(_o) == 1
s = s.replace(_o, '  `CCV_ASSERT(ifm_same, ifm_q_ca02h == ifmo_q_ca02h)\n  `CCV_ASSERT(ifp_rdy, (rdy_v_ca02h & impk_ca02h) == (rdy_v_ca02h & ifm_q_ca02h))')
# ---- step 86 (WA re:WI-67 (2)): the pruning's control. Under
# CCV_MUT_AC_ON_FREE the activate reader's set also holds the free-pending
# contexts, so it meets a free in flight; ifp_cap must catch it.
_o = """  wire [NW-1:0] capx2_ca02h = cap_v_ca02h & ~imac_ca02h;
  `CCV_ASSERT(ifp_cap, (cap_v_ca02h & imac_ca02h) == (cap_v_ca02h & ifm_q_ca02h))"""
assert s.count(_o) == 1
s = s.replace(_o, """`ifdef CCV_MUT_AC_ON_FREE   // run-rtl.sh's mutant (re:WI-67 (2)): the activate set takes the free-pending too
  wire [NW-1:0] acs_ca02h = cap_v_ca02h | cfp_v_ca02h;
`else
  wire [NW-1:0] acs_ca02h = cap_v_ca02h;
`endif
  wire [NW-1:0] capx2_ca02h = acs_ca02h & ~imac_ca02h;
  `CCV_ASSERT(ifp_cap, (acs_ca02h & imac_ca02h) == (acs_ca02h & ifm_q_ca02h))""")
# ---- step 87 (WA re:WI-67 (2)): each pruned reader's exclusivity argued beside it.
_o = "  // a reader's mask: the kill's end, and the one kind its set can meet\n"
assert s.count(_o) == 1
s = s.replace(_o, "  // a reader's mask: the kill's end, and the one kind its set can meet\n  // (WA re:WI-67 (2)). Why each set meets only its kind: a decision at t reads\n  // V of t-1 and this cycle's 'now' terms; the mask at t+1 holds it; a reader\n  // at t+1 reads V of t. A context decided at t by kind j sat in j's source set\n  // at t-1 and had no event of its own at t, so only a take, a kill or an\n  // admission at t can move it, and only under these input contracts:\n  //   C1 a drained only for a context with its demote sent, once (RCU, RI)\n  //   (no C2: the RTL takes an exit only in ACTIVE or DEMOTING)\n  //   C3 one migration done per command, of its direction (the migration path, PI)\n  //   C4 an admission only into a free context (rau_admit, WI)\n  // Flag states (the model's): free-pending in ACTIVE or PARKING (never with\n  // activate-, bind- or dir-0-pending), activate-pending in RESTORING only,\n  // bind- and dir-0-pending in PARKING only.\n")
_o = '  wire          tgif_ca02h   ='
assert s.count(_o) == 1
s = s.replace(_o, "  // the trigger's ACTIVE warp meets a demote or a free only: ACTIVE is entered\n  // by an activate or a pick (their own events, a cycle later) or a refused\n  // drained from DEMOTING (C1); no activate, pick, bind or dir-0 source is\n  // ACTIVE or DEMOTING\n  wire          tgif_ca02h   =")
_o = '  wire [NW-1:0] cfpx_ca02h ='
assert s.count(_o) == 1
s = s.replace(_o, '  // free-pending meets a free only: the demote checks fpn now (tad, fbbad);\n  // free-pending is set by an exit in ACTIVE, a refused drained in DEMOTED-\n  // EXITED, a dir-0 done in PARKING with no bind- or dir-0-pending (C1, C3),\n  // none of which an activate (RESTORING), pick (QUEUED, PARKED), bind or dir-0\n  // source (PARKING with bind- or dir-0-pending) can take\n  wire [NW-1:0] cfpx_ca02h =')
_o = '`ifdef CCV_MUT_AC_ON_FREE'
assert s.count(_o) == 1
s = s.replace(_o, "  // activate-pending meets an activate only: set only by a dir-1 done in\n  // RESTORING (C3), and no other kind's source is RESTORING\n`ifdef CCV_MUT_AC_ON_FREE")
_o = '  wire [NW-1:0]  sq_ca02h = eqb_ca02h'
assert s.count(_o) == 1
s = s.replace(_o, "  // the pick sets (QUEUED, PARKED, ready) meet a pick only: QUEUED is entered\n  // only by an admission into a free context (C4), PARKED only by the free of a\n  // parked context (its own event), a join only from those; no other kind's\n  // source is QUEUED or PARKED\n  wire [NW-1:0]  sq_ca02h = eqb_ca02h")
_o = '  wire [NW-1:0]  cbpx_ca02h ='
assert s.count(_o) == 1
s = s.replace(_o, "  // bind-pending meets a bind only: set only by a drained in DEMOTING (C1);\n  // a demote's context is ACTIVE until its own event, and no other source is\n  // DEMOTING\n  wire [NW-1:0]  cbpx_ca02h =")
_o = '  wire [NW-1:0]  d0w1_ca02h = low32(cd0_v_ca02h & ~imd0_ca02h);'
assert s.count(_o) == 1
s = s.replace(_o, "  // dir-0-pending meets a dir-0 retry only: set only by the bind's own event,\n  // from bind-pending, which no free (free-pending excludes it), activate, pick\n  // or demote source holds\n  wire [NW-1:0]  d0w1_ca02h = low32(cd0_v_ca02h & ~imd0_ca02h);")
# ---- step 88 (WA re:WI-68 (b)): rau_ctx's input contracts, held at its ports.
# A checker of the ports alone (its own trackers of rau_ctx's sends, never
# rau_ctx's state): asserted in every bench and the SV-hosted run, assumed in
# the formal harness (RAU_CTX_FV). The takes the RTL applies unguarded are the
# ones contracted: a drained (C1), a migration done (C3), an admission (C4).
_o = """`endif
endmodule

`undef CCV_CLK"""
assert s.count(_o) == 1
s = s.replace(_o, """`endif
`ifndef SYNTHESIS
  rau_ctx_in_chk #(.NW(NW), .WW(WW)) u_in_chk (
    .clk(rau_core_clk), .rst_n(rst_n),
    .dmv_ca02h(dmv_ca02h), .dmw_ca03h(dmw_ca03h),
    .rmv_ca02h(rmv_ca02h), .rmd_ca03h(rmd_ca03h), .rmw_ca03h(rmw_ca03h),
    .drv_ca00h(drv_ca00h), .drw_ca01h(drw_ca01h),
    .mdv_ca00h(mdv_ca00h), .mdw_ca01h(mdw_ca01h), .mdd_ca01h(mdd_ca01h),
    .adm_v_ca01h(adm_v_ca01h), .adm_m_ca01h(adm_m_ca01h), .cfree_ca02h(cfree_ca02h));
`endif
endmodule

`undef CCV_CLK""")
s = s.rstrip("\n") + "\n" + """
`ifndef SYNTHESIS
`ifdef RAU_CTX_FV
  `define RAU_CTX_IN assume   // the formal harness: the senders' guarantees are givens
`else
  `define RAU_CTX_IN assert   // every bench and the SV-hosted run: a sender that breaks one fails
`endif
// rau_ctx's input contracts (WA re:WI-67 (2), re:WI-68 (b)), from its ports
// alone. Owners of the sending side: the drained RCU (RI), the migration done
// the migration path (PI), the admission rau_admit (WI).
//   in_drained_owed  C1: a drained only for a context whose demote rau_ctx sent
//                    and no drained has answered yet
//   in_migdone_owed  C3: a migration done only for a context with an rcu_mig
//                    command outstanding, in that command's direction
//   in_admit_free    C4: an admission only into contexts cfree shows free, less
//                    last cycle's admission (cfree lags it a cycle)
module rau_ctx_in_chk #(parameter int NW = 32, parameter int WW = 5) (
  input logic          clk,
  input logic          rst_n,
  input logic          dmv_ca02h,
  input logic [WW-1:0] dmw_ca03h,
  input logic          rmv_ca02h,
  input logic          rmd_ca03h,
  input logic [WW-1:0] rmw_ca03h,
  input logic          drv_ca00h,
  input logic [WW-1:0] drw_ca01h,
  input logic          mdv_ca00h,
  input logic [WW-1:0] mdw_ca01h,
  input logic          mdd_ca01h,
  input logic          adm_v_ca01h,
  input logic [NW-1:0] adm_m_ca01h,
  input logic [NW-1:0] cfree_ca02h
);
  logic          rst_q, dmv_q, rmv_q, drv_q, mdv_q;
  logic [NW-1:0] dmo_q, mdo_q, mdir_q, admm_q;
  always_ff @(posedge clk) begin
    rst_q <= !rst_n;
    if (rst_q) begin
      dmv_q <= 1'b0; rmv_q <= 1'b0; drv_q <= 1'b0; mdv_q <= 1'b0;
      dmo_q <= '0; mdo_q <= '0; mdir_q <= '0; admm_q <= '0;
    end else begin
      dmv_q <= dmv_ca02h; rmv_q <= rmv_ca02h; drv_q <= drv_ca00h; mdv_q <= mdv_ca00h;
      admm_q <= adm_v_ca01h ? adm_m_ca01h : '0;
      for (int c = 0; c < NW; c++) begin
        if (drv_q && drw_ca01h == WW'(c)) dmo_q[c] <= 1'b0;
        if (dmv_q && dmw_ca03h == WW'(c)) dmo_q[c] <= 1'b1;
        if (mdv_q && mdw_ca01h == WW'(c)) mdo_q[c] <= 1'b0;
        if (rmv_q && rmw_ca03h == WW'(c)) begin mdo_q[c] <= 1'b1; mdir_q[c] <= rmd_ca03h; end
      end
    end
  end
  // off from rst_n itself as well: a reset cuts a lead's payload (the sender
  // is reset with rau_ctx), and rau_ctx's own state is cleared after it
  wire chk_off = rst_q || !rst_n;
  `CCV_CONTRACT_AT(clk, chk_off, `RAU_CTX_IN, in_drained_owed, !drv_q || dmo_q[drw_ca01h])
  `CCV_CONTRACT_AT(clk, chk_off, `RAU_CTX_IN, in_migdone_owed, !mdv_q || (mdo_q[mdw_ca01h] && mdir_q[mdw_ca01h] == mdd_ca01h))
  `CCV_CONTRACT_AT(clk, chk_off, `RAU_CTX_IN, in_admit_free, !adm_v_ca01h || ((adm_m_ca01h & ~(cfree_ca02h & ~admm_q)) == '0))
endmodule
`undef RAU_CTX_IN
`endif
"""
# ---- step 89: the formal harness (WA re:WI-68 (a), (e)), under RAU_CTX_FV
# only, and the demote's context as a named net (dmid; the same logic).
# (A) the decision lemmas: asserted under RAU_CTX_FV_A, where every flop is
# cut free (a proof in one frame). (B) each ifp_* at one context,
# RAU_CTX_FV_J, with the decision nets cut free and constrained only by the
# lemmas' slices at that context (one-hotness names only the cut nets), so
# a run's cone holds that context's state and not the others'.
_o = "    ifi_q_ca02h[0] <= dmdt_ca02h ? tgw_q_ca02h : idfb_ca02h;"
assert s.count(_o) == 1
s = s.replace(_o, "    ifi_q_ca02h[0] <= dmid_ca02h;")
_o = "  wire [WW-1:0] idpk_ca02h = "
assert s.count(_o) == 1
s = s.replace(_o, "  wire [WW-1:0] dmid_ca02h = dmdt_ca02h ? tgw_q_ca02h : idfb_ca02h;   // the demote's context (a net the harness cuts)\n" + _o)
_o = """`endif
`ifndef SYNTHESIS
  rau_ctx_in_chk #(.NW(NW), .WW(WW)) u_in_chk ("""
assert s.count(_o) == 1
s = s.replace(_o, """`endif
`ifdef RAU_CTX_FV
`ifndef RAU_CTX_FV_J
  `define RAU_CTX_FV_J 0
`endif
  localparam int FVJ = `RAU_CTX_FV_J;
  // The harness's reset, as the benches': rst_n low for its first 4 cycles,
  // then high (a later reset is the start again); every other flop starts
  // free, as in silicon. Every sender is reset with rau_ctx (RST-2), so
  // nothing arrives until rau_ctx is out of reset (its 2 stages after rst_n).
  initial begin rst_cr01h_n = 1'b0; rsts_cr02h_n = 1'b0; rsto_cr02h_n = 1'b0; end
  logic [2:0] fv_n;
  initial fv_n = 3'd0;
  always_ff @(posedge rau_core_clk) if (fv_n != 3'd6) fv_n <= fv_n + 3'd1;
  `CCV_CONTRACT_AT(rau_core_clk, 1'b0, assume, fv_rst, rst_n == (fv_n >= 3'd4))
  wire fv_any = stv_ca00h | drv_ca00h | mdv_ca00h | syv_ca00h | mrv_ca00h | adm_v_ca01h | kv_ca01h | kwait_ca01h |
                kend_ca01h | cclr_v_ca01h | aocr_ca01h | dmcr_ca01h | sycr_ca01h | mccr_ca01h | flcr_ca01h |
                rmcr_ca01h | fmcr_ca01h | pmcr_ca01h;
  `CCV_CONTRACT_AT(rau_core_clk, 1'b0, assume, fv_start_quiet, fv_n == 3'd6 || !fv_any)
  function automatic logic fv_oh0(input logic [NW-1:0] x);
    fv_oh0 = (x & (x - NW'(1))) == '0;
  endfunction
  wire [NW-1:0] fv_pks = (eqb_D_ca02h | epb_D_ca02h | eob_D_ca02h) & ~impk_ca02h;   // pk's sources, less pk in flight
  wire          fv_dmok = isa_D_ca02h[dmid_ca02h] && !fpn_ca02h[dmid_ca02h] && !ifk_q_ca02h[dmid_ca02h] &&
                          !(ifv_q_ca02h[0] && ifi_q_ca02h[0] == dmid_ca02h) && !(ifv_q_ca02h[1] && ifi_q_ca02h[1] == dmid_ca02h);
`ifdef RAU_CTX_FV_A
  // (A): each pick one-hot or none, within its source less its own kind in
  // flight; facts of the logic, so held in every state, reset or not
  `CCV_CONTRACT_AT(rau_core_clk, 1'b0, assert, fva_fr, fv_oh0(fpk1_ca02h) && (fpk1_ca02h & ~cfpx_ca02h) == '0)
  `CCV_CONTRACT_AT(rau_core_clk, 1'b0, assert, fva_ac, fv_oh0(apk1_ca02h) && (apk1_ca02h & ~capx2_ca02h) == '0)
  `CCV_CONTRACT_AT(rau_core_clk, 1'b0, assert, fva_bd, fv_oh0(bw1_ca02h) && (bw1_ca02h & ~cbpx_ca02h) == '0 && (!bfnd_ca02h || bw1_ca02h != '0))
  `CCV_CONTRACT_AT(rau_core_clk, 1'b0, assert, fva_d0, fv_oh0(d0w1_ca02h) && (d0w1_ca02h & ~(cd0_v_D_ca02h & ~imd0_ca02h)) == '0)
  `CCV_CONTRACT_AT(rau_core_clk, 1'b0, assert, fva_dm, dmd_ca02h ? (dmx_ca02h == (NW'(1) << dmid_ca02h) && dm_wp_ca02h == dmid_ca02h && dm_en_ca02h && fv_dmok) : dmx_ca02h == '0)
  `CCV_CONTRACT_AT(rau_core_clk, 1'b0, assert, fva_pk, hpkd_ca02h ? (pick_ca02h == (NW'(1) << idpk_ca02h) && fv_pks[idpk_ca02h]) : pick_ca02h == '0)
`else
  // (B)'s givens: the lemmas above at context FVJ
  `CCV_CONTRACT_AT(rau_core_clk, 1'b0, assume, fvl_fr, fv_oh0(fpk1_ca02h) && (!fpk1_ca02h[FVJ] || cfpx_ca02h[FVJ]))
  `CCV_CONTRACT_AT(rau_core_clk, 1'b0, assume, fvl_ac, fv_oh0(apk1_ca02h) && (!apk1_ca02h[FVJ] || capx2_ca02h[FVJ]))
  `CCV_CONTRACT_AT(rau_core_clk, 1'b0, assume, fvl_bd, fv_oh0(bw1_ca02h) && (!bw1_ca02h[FVJ] || cbpx_ca02h[FVJ]) && (!bfnd_ca02h || bw1_ca02h != '0))
  `CCV_CONTRACT_AT(rau_core_clk, 1'b0, assume, fvl_d0, fv_oh0(d0w1_ca02h) && (!d0w1_ca02h[FVJ] || (cd0_v_D_ca02h[FVJ] && !imd0_ca02h[FVJ])))
  `CCV_CONTRACT_AT(rau_core_clk, 1'b0, assume, fvl_dm, dmd_ca02h ? (dmx_ca02h == (NW'(1) << dmid_ca02h) && dm_wp_ca02h == dmid_ca02h && dm_en_ca02h && (dmid_ca02h != WW'(FVJ) || fv_dmok)) : dmx_ca02h == '0)
  `CCV_CONTRACT_AT(rau_core_clk, 1'b0, assume, fvl_pk, hpkd_ca02h ? (pick_ca02h == (NW'(1) << idpk_ca02h) && (idpk_ca02h != WW'(FVJ) || fv_pks[FVJ])) : pick_ca02h == '0)
`endif
  // (B): the readers' exclusivity at context FVJ
  `CCV_ASSERT(fvb_cfp, !(cfp_v_D_ca02h[FVJ] && ifm_q_ca02h[FVJ]) || imfr_ca02h[FVJ])
  `CCV_ASSERT(fvb_cap, !(acs_ca02h[FVJ] && ifm_q_ca02h[FVJ]) || imac_ca02h[FVJ])
  `CCV_ASSERT(fvb_cbp, !(cbp_v_D_ca02h[FVJ] && ifm_q_ca02h[FVJ]) || imbd_ca02h[FVJ])
  `CCV_ASSERT(fvb_cd0, !(cd0_v_D_ca02h[FVJ] && ifm_q_ca02h[FVJ]) || imd0_ca02h[FVJ])
  `CCV_ASSERT(fvb_isq, !(isq_D_ca02h[FVJ] && ifm_q_ca02h[FVJ]) || impk_ca02h[FVJ])
  `CCV_ASSERT(fvb_rdy, !(rdy_v_D_ca02h[FVJ] && ifm_q_ca02h[FVJ]) || impk_ca02h[FVJ])
  `CCV_ASSERT(fvb_pkset, !((eqb_D_ca02h[FVJ] | epb_D_ca02h[FVJ] | eob_D_ca02h[FVJ]) && ifm_q_ca02h[FVJ]) || impk_ca02h[FVJ])
  `CCV_ASSERT(fvb_isa, !(isa_D_ca02h[FVJ] && tgw_q_ca02h == WW'(FVJ)) || tgif_ca02h == ifm_q_ca02h[FVJ])
`endif
`ifndef SYNTHESIS
  rau_ctx_in_chk #(.NW(NW), .WW(WW)) u_in_chk (""")
# the input contracts at context FVJ under the harness (their full forms in every bench)
_o = """  `CCV_CONTRACT_AT(clk, chk_off, `RAU_CTX_IN, in_drained_owed, !drv_q || dmo_q[drw_ca01h])
  `CCV_CONTRACT_AT(clk, chk_off, `RAU_CTX_IN, in_migdone_owed, !mdv_q || (mdo_q[mdw_ca01h] && mdir_q[mdw_ca01h] == mdd_ca01h))
  `CCV_CONTRACT_AT(clk, chk_off, `RAU_CTX_IN, in_admit_free, !adm_v_ca01h || ((adm_m_ca01h & ~(cfree_ca02h & ~admm_q)) == '0))"""
assert s.count(_o) == 1
s = s.replace(_o, """`ifdef RAU_CTX_FV
  localparam int J = `RAU_CTX_FV_J;
  initial rst_q = 1'b1;
  `CCV_CONTRACT_AT(clk, chk_off, `RAU_CTX_IN, in_drained_owed, !drv_q || drw_ca01h != WW'(J) || dmo_q[J])
  `CCV_CONTRACT_AT(clk, chk_off, `RAU_CTX_IN, in_migdone_owed, !mdv_q || mdw_ca01h != WW'(J) || (mdo_q[J] && mdir_q[J] == mdd_ca01h))
  `CCV_CONTRACT_AT(clk, chk_off, `RAU_CTX_IN, in_admit_free, !adm_v_ca01h || !adm_m_ca01h[J] || (cfree_ca02h[J] && !admm_q[J]))
`else
""" + _o + "\n`endif")

# step 90: C4b, the admission mask holds the cycle after adm_v (rau_ctx
# captures it there, at admc); found by the (B) harness, which the bench's
# held payload had hidden
def _r(a, b):
    global s
    assert s.count(a) == 1, a
    s = s.replace(a, b)
_r("""//                    last cycle's admission (cfree lags it a cycle)
""", """//                    last cycle's admission (cfree lags it a cycle)
//   in_admit_held    C4b: the mask holds in the cycle after adm_v, where
//                    rau_ctx captures it
""")
_r("logic          rst_q, dmv_q, rmv_q, drv_q, mdv_q;", "logic          rst_q, dmv_q, rmv_q, drv_q, mdv_q, adv_q;")
_r("dmv_q <= 1'b0; rmv_q <= 1'b0; drv_q <= 1'b0; mdv_q <= 1'b0;", "dmv_q <= 1'b0; rmv_q <= 1'b0; drv_q <= 1'b0; mdv_q <= 1'b0; adv_q <= 1'b0;")
_r("      admm_q <= adm_v_ca01h ? adm_m_ca01h : '0;\n", "      admm_q <= adm_v_ca01h ? adm_m_ca01h : '0;\n      adv_q <= adm_v_ca01h;\n")
_r("""(cfree_ca02h[J] && !admm_q[J]))
""", """(cfree_ca02h[J] && !admm_q[J]))
  `CCV_CONTRACT_AT(clk, chk_off, `RAU_CTX_IN, in_admit_held, !adv_q || adm_m_ca01h[J] == admm_q[J])
""")
_r("""(adm_m_ca01h & ~(cfree_ca02h & ~admm_q)) == '0))
`endif""", """(adm_m_ca01h & ~(cfree_ca02h & ~admm_q)) == '0))
  `CCV_CONTRACT_AT(clk, chk_off, `RAU_CTX_IN, in_admit_held, !adv_q || adm_m_ca01h == admm_q)
`endif""")

# step 91: C5, rau_kill's kill protocol at rau_ctx's ports (its flops:
# kwait follows kv or holds until kend, kend only as a wait ends, never
# within two cycles of kv, dead sticky until reset); found by the (B)
# harness, whose free kill inputs let killing fall during a kill's start
def _r(a, b):
    global s
    assert s.count(a) == 1, a
    s = s.replace(a, b)
_r("""//   in_admit_held    C4b: the mask holds in the cycle after adm_v, where
//                    rau_ctx captures it
""", """//   in_admit_held    C4b: the mask holds in the cycle after adm_v, where
//                    rau_ctx captures it
//   in_kill_wait     C5 (rau_kill, WI): kwait is high exactly in the cycle
//                    after a kv and while a wait holds until its kend
//   in_kill_end      C5: kend only in the cycle a wait ends, not after a kv
//   in_kend_gap      C5: no kend within two cycles of a kv (kend_min_gap)
//   in_dead_sticky   C5: dead stays until reset
""")
_r("""  input logic [NW-1:0] cfree_ca02h
);""", """  input logic [NW-1:0] cfree_ca02h,
  input logic          kv_ca01h,
  input logic          kwait_ca01h,
  input logic          kend_ca01h,
  input logic          dead_ca01h
);""")
_r("logic          rst_q, dmv_q, rmv_q, drv_q, mdv_q, adv_q;", "logic          rst_q, dmv_q, rmv_q, drv_q, mdv_q, adv_q, kv_q, kv2_q, kwt_q, dd_q;")
_r("mdv_q <= 1'b0; adv_q <= 1'b0;", "mdv_q <= 1'b0; adv_q <= 1'b0;\n      kv_q <= 1'b0; kv2_q <= 1'b0; kwt_q <= 1'b0; dd_q <= 1'b0;")
_r("      adv_q <= adm_v_ca01h;\n", "      adv_q <= adm_v_ca01h;\n      kv_q <= kv_ca01h; kv2_q <= kv_q; kwt_q <= kwait_ca01h; dd_q <= dead_ca01h;\n")
_k = """  `CCV_CONTRACT_AT(clk, chk_off, `RAU_CTX_IN, in_kill_wait, kwait_ca01h == (kv_q || (kwt_q && !kend_ca01h)))
  `CCV_CONTRACT_AT(clk, chk_off, `RAU_CTX_IN, in_kill_end, !kend_ca01h || (kwt_q && !kv_q))
  `CCV_CONTRACT_AT(clk, chk_off, `RAU_CTX_IN, in_kend_gap, !kend_ca01h || !(kv_q || kv2_q))
  `CCV_CONTRACT_AT(clk, chk_off, `RAU_CTX_IN, in_dead_sticky, !dd_q || dead_ca01h)
"""
_r("""(cfree_ca02h[J] && !admm_q[J]))
""", """(cfree_ca02h[J] && !admm_q[J]))
""" + _k)
_r("""  `CCV_CONTRACT_AT(clk, chk_off, `RAU_CTX_IN, in_admit_held, !adv_q || adm_m_ca01h == admm_q)
""", """  `CCV_CONTRACT_AT(clk, chk_off, `RAU_CTX_IN, in_admit_held, !adv_q || adm_m_ca01h == admm_q)
""" + _k)
_r(".adm_m_ca01h(adm_m_ca01h), .cfree_ca02h(cfree_ca02h));", ".adm_m_ca01h(adm_m_ca01h), .cfree_ca02h(cfree_ca02h),\n    .kv_ca01h(kv_ca01h), .kwait_ca01h(kwait_ca01h), .kend_ca01h(kend_ca01h), .dead_ca01h(dead_ca01h));")

# step 92: a kill's end clears what C1 and C3 owe the contexts in its mask
# (the senders drop a killed context's answers); found by the (B) harness
def _r(a, b):
    global s
    assert s.count(a) == 1, a
    s = s.replace(a, b)
_r("""//   in_drained_owed  C1: a drained only for a context whose demote rau_ctx sent
//                    and no drained has answered yet
""", """//   in_drained_owed  C1: a drained only for a context whose demote rau_ctx sent
//                    and no drained has answered yet, nor a kill ended on it
""")
_r("""//                    command outstanding, in that command's direction
""", """//                    command outstanding, in that command's direction, not
//                    since ended by a kill
""")
_r("""  input logic          dead_ca01h
);""", """  input logic          dead_ca01h,
  input logic [NW-1:0] kmask_c_ca01h
);""")
_r("""        if (drv_q && drw_ca01h == WW'(c)) dmo_q[c] <= 1'b0;
""", """        if (drv_q && drw_ca01h == WW'(c)) dmo_q[c] <= 1'b0;
        if (kend_ca01h && kmask_c_ca01h[c]) begin dmo_q[c] <= 1'b0; mdo_q[c] <= 1'b0; end
""")
_r(".kend_ca01h(kend_ca01h), .dead_ca01h(dead_ca01h));", ".kend_ca01h(kend_ca01h), .dead_ca01h(dead_ca01h),\n    .kmask_c_ca01h(kmask_c_ca01h));")

# step 93: the pick lemma names its kind: a launch picks a queued context, a
# restore a parked one (the (B) harness's d1v without d1oh, a rcu_mig to 0)
_a = "  wire [NW-1:0] fv_pks = (eqb_D_ca02h | epb_D_ca02h | eob_D_ca02h) & ~impk_ca02h;   // pk's sources, less pk in flight"
assert s.count(_a) == 1
s = s.replace(_a, "  wire [NW-1:0] fv_pks = (launch_ca02h ? eqb_D_ca02h : (epb_D_ca02h | eob_D_ca02h)) & ~impk_ca02h;   // pk's sources by kind, less pk in flight")

# step 94: kend_after_kill retires, with its flop kq_q; C5's in_kill_end,
# from the ports alone, is stronger (kwait, not kv, in the cycle before)
# and has its own control
for _a, _b in (("  `CCV_ASSERT(kend_after_kill, !kend_ca01h || kq_q_ca02h)\n",
                "  // kend after a wait: in_kill_end (C5, rau_ctx_in_chk), which replaced kend_after_kill\n"),
               ("kvq_q_ca02h, kq_q_ca02h, ccc_q_ca02h", "kvq_q_ca02h, ccc_q_ca02h"),
               ("      kq_q_ca02h   <= 1'b0;\n", ""),
               ("      kq_q_ca02h   <= kv_ca01h | kwait_ca01h;\n", "")):
    assert s.count(_a) == 1, _a
    s = s.replace(_a, _b)

# step 95: the (B) pick lemma holds for every pick, as fva_pk proves it: a
# non-launch pick of another context out of the queue left d1oh empty, and
# enc32 sent the rcu_mig to context 0
_a = "(idpk_ca02h != WW'(FVJ) || fv_pks[FVJ])"
assert s.count(_a) == 1, _a
s = s.replace(_a, "fv_pks[idpk_ca02h]")

# step 96: C5 in_kmask_held: rau_kill writes the mask on kv's edge only, so
# through a wait and its end it equals last cycle's but in the cycle after kv
# (the (B) harness's mask drifted under a wait, and kin with it)
for _a, _b in (
    ("  logic [NW-1:0] dmo_q, mdo_q, mdir_q, admm_q;\n",
     "  logic [NW-1:0] dmo_q, mdo_q, mdir_q, admm_q, kmq_q;\n"),
    ("      dmo_q <= '0; mdo_q <= '0; mdir_q <= '0; admm_q <= '0;\n",
     "      dmo_q <= '0; mdo_q <= '0; mdir_q <= '0; admm_q <= '0; kmq_q <= '0;\n"),
    ("kwt_q <= kwait_ca01h; dd_q <= dead_ca01h;\n",
     "kwt_q <= kwait_ca01h; dd_q <= dead_ca01h;\n      kmq_q <= kmask_c_ca01h;\n"),
    ("//   in_dead_sticky   C5: dead stays until reset\n",
     "//   in_dead_sticky   C5: dead stays until reset\n"
     "//   in_kmask_held    C5: the mask holds through a wait and its kend, but in\n"
     "//                    the cycle after kv (rau_kill writes it on kv's edge)\n"),
    ("  `CCV_CONTRACT_AT(clk, chk_off, `RAU_CTX_IN, in_admit_held, !adv_q || adm_m_ca01h[J] == admm_q[J])\n",
     "  `CCV_CONTRACT_AT(clk, chk_off, `RAU_CTX_IN, in_admit_held, !adv_q || adm_m_ca01h[J] == admm_q[J])\n"
     "  `CCV_CONTRACT_AT(clk, chk_off, `RAU_CTX_IN, in_kmask_held, !((kwait_ca01h || kend_ca01h) && !kv_q) || kmask_c_ca01h == kmq_q)\n"),
    ("  `CCV_CONTRACT_AT(clk, chk_off, `RAU_CTX_IN, in_dead_sticky, !dd_q || dead_ca01h)\n`endif\n",
     "  `CCV_CONTRACT_AT(clk, chk_off, `RAU_CTX_IN, in_dead_sticky, !dd_q || dead_ca01h)\n"
     "  `CCV_CONTRACT_AT(clk, chk_off, `RAU_CTX_IN, in_kmask_held, !((kwait_ca01h || kend_ca01h) && !kv_q) || kmask_c_ca01h == kmq_q)\n`endif\n")):
    assert s.count(_a) == 1, _a
    s = s.replace(_a, _b)


# ---- step 97: the trio's wake level and its lead (re:PI-24)
for _a, _b in (
    ("  wire          rok_ca02h  = RESTORE & !bu_q_ca02h[1] & !dir0_ca02h & rcr_ca02h &\n                             !icap_ca02h;\n",
     "  // re:PI-24 (WA rev 174; RAU tab rev 184): the trio's wake, one level from\n"
     "  // the view: a PARKED context with both readies latched, or the cycle of\n"
     "  // the direction-1 send it leads. It may lapse (a kill or P takes the\n"
     "  // warp). A restore-allocate waits until it is CCV_WAKE_LAT - 1 cycles old,\n"
     "  // so the trio's valid a cycle later trails the rise by CCV_WAKE_LAT.\n"
     "  logic       wk_q_ca02h;    // the trio's wake level, last cycle\n"
     "  logic [1:0] wag_q_ca02h;   // its age then, saturating at CCV_WAKE_LAT - 1\n"
     "  wire          wpnd_ca02h  = d1v_ca02h | (RESTORE & !bu_q_ca02h[1] & (|(rdl_ca02h & qspd_ca02h)));   // D:now: the latched readies, the state at the cycle's start\n"
     "  wire    [1:0] wage_ca02h  = (wpnd_ca02h & wk_q_ca02h) ? ((wag_q_ca02h == 2'd3) ? 2'd3 : wag_q_ca02h + 2'd1) : 2'd0;\n"
     "`ifdef CCV_MUT_WAKE_NOLEAD   // run-rtl.sh's mutant: the restore-allocate does not wait for the wake's lead\n"
     "  wire          wlead_ca02h = 1'b1;\n"
     "`else\n"
     "  wire          wlead_ca02h = wpnd_ca02h & (wage_ca02h >= 2'(ccv_params_pkg::CCV_WAKE_LAT - 1));\n"
     "`endif\n"
     "  wire          wk_en_ca02h = wpnd_ca02h | wk_q_ca02h;\n"
     "  always_ff @(posedge rau_core_clk) begin\n"
     "    if (rst_r02h) begin\n"
     "      wk_q_ca02h <= 1'b0; wag_q_ca02h <= 2'd0;\n"
     "    end else if (wk_en_ca02h) begin\n"
     "      wk_q_ca02h <= wpnd_ca02h; wag_q_ca02h <= wage_ca02h;\n"
     "    end\n"
     "  end\n"
     "  wire          rok_ca02h  = RESTORE & !bu_q_ca02h[1] & !dir0_ca02h & rcr_ca02h &\n                             !icap_ca02h & wlead_ca02h;\n"),
    ):
    assert s.count(_a) == 1, _a
    s = s.replace(_a, _b)


# ---- step 98: the trigger's free-pending bit from the rows (task #23). tad
# read fpn = cfp_v, the view (~15 NGD from the rows), then tgw's bit. tad only
# counts when the trigger is ACTIVE in the D view with nothing in flight on it
# (isa_D & !tgif, which ifp_isa ties to ifm): then no decision's event (a
# demote, free, activate, pick, bind) names it this cycle, its row is the
# view's, ACTIVE, and only the takes can change its free-pending bit: an exit
# sets it unless a demote's park take moved it to PARKED first, a migrate take
# sets it when not dirty, a kill's start or end or an admission clears it.
# Those are flops, so fps is shallow and tgw picks once. tfp_rows holds it to
# the view's bit whenever tad reads it.
for _a, _b in (
    ("  wire          tad_ca02h    = isa_ca02h[tgw_q_ca02h] & !tgif_ca02h & !fpn_ca02h[tgw_q_ca02h];   // a warp decided last cycle is not ACTIVE now\n",
     "  wire [NW-1:0] fps_ca02h    = (cfp_q_ca02h | (hts_ca02h & ~(htd_ca02h & {NW{!etdr_q_ca02h}})) | (htm_ca02h & {NW{!etmd_q_ca02h}})) &   // D:now\n"
     "                               ~(hkd_ca02h | hke_ca02h | had_ca02h);   // D:now: an ACTIVE context's cfp_v, none of its decisions in flight\n"
     "  `CCV_ASSERT(tfp_rows, !(isa_ca02h[tgw_q_ca02h] && !tgif_ca02h) || fps_ca02h[tgw_q_ca02h] == fpn_ca02h[tgw_q_ca02h])\n"
     "  wire          tad_ca02h    = isa_ca02h[tgw_q_ca02h] & !tgif_ca02h & !fps_ca02h[tgw_q_ca02h];   // a warp decided last cycle is not ACTIVE now\n"),
    ):
    assert s.count(_a) == 1, _a
    s = s.replace(_a, _b)


# ---- step 100: the fallback victim's free-pending bit from the rows too
# (task #23). fbbad read fpn = cfp_v. It counts only where fbe holds, so the
# holder is ACTIVE in the D view (t1a), and any decision in flight on it
# (ifk, or ifhas over the six kinds, which ifm decodes) makes fbbad 1 by its
# own terms; otherwise step 98's argument gives fps == fpn. fps_rows holds it
# for every ACTIVE context with nothing in flight.
for _a, _b in (
    ("fbbad_ca02h[u] = (|(t1h_q_ca02h[u] & (ifk_q_ca02h | fpn_ca02h))) |",
     "fbbad_ca02h[u] = (|(t1h_q_ca02h[u] & (ifk_q_ca02h | fps_ca02h))) |"),
    ("  `CCV_ASSERT(tfp_rows, ",
     "  `CCV_ASSERT(fps_rows, ((fps_ca02h ^ fpn_ca02h) & isa_ca02h & ~ifm_q_ca02h) == '0)\n  `CCV_ASSERT(tfp_rows, "),
    ):
    assert s.count(_a) == 1, _a
    s = s.replace(_a, _b)


# ---- step 102: the batch waiter held one-hot (task #23). fbw_q took
# enc32 of the oldest senior, and its only readers decode it (fbwoh) or copy
# it to fbrw. Held one-hot, the encoder moves behind the flop into fbrw's
# load. Every reader of fbwoh is gated by fbwv (head_in_batch, head_stable)
# or by fq through fchg, so an empty waiter's all-zero row (it was bit 0)
# changes nothing. fwh_oh holds the loaded row to one bit at most.
for _a, _b, _n in (
    ("  wire [WW-1:0] fwn_ca02h  = enc32(hdo_ca02h);",
     "  wire [NW-1:0] fwh_ca02h  = hdo_ca02h;", 2),
    ("  wire [WW-1:0] fwn_ca02h  = sany_ca02h ? enc32(hds_ca02h) : enc32(hdn_ca02h);",
     "  wire [NW-1:0] fwh_ca02h  = sany_ca02h ? hds_ca02h : hdn_ca02h;\n"
     "  `CCV_ASSERT(fwh_oh, (fwh_ca02h & (fwh_ca02h - NW'(1))) == '0)", 1),
    ("  logic [WW-1:0]   fbw_q_ca02h, fbrw_q_ca02h;",
     "  logic [NW-1:0]   fbwh_q_ca02h;   // the batch waiter, one-hot\n  logic [WW-1:0]   fbrw_q_ca02h;", 1),
    ("fbwoh_ca02h[c] = fbw_q_ca02h == WW'(c);", "fbwoh_ca02h[c] = fbwh_q_ca02h[c];", 1),
    ("fbw_q_ca02h <= '0;", "fbwh_q_ca02h <= '0;", 1),
    ("fbw_q_ca02h <= fwn_ca02h;", "fbwh_q_ca02h <= fwh_ca02h;", 1),
    ("fbrw_q_ca02h <= fbw_q_ca02h;", "fbrw_q_ca02h <= enc32(fbwh_q_ca02h);", 1),
    ):
    assert s.count(_a) == _n, _a
    s = s.replace(_a, _b)
assert "fbw_q_ca02h" not in s and "fwn_ca02h" not in s


# ---- step 103: the trigger's decision with tad last (task #23). tad (the
# trigger's warp ACTIVE, nothing in flight, no free pending: fps through
# tgw's 32:1) entered at tk_ok, the root of the reason chain, and ABC kept it
# there, under dmdt, fbon and dmdf. The chain is the same; each outcome is
# its reason, before tad, ANDed with tad at the end.
for _a, _b in (
    ("""  wire          tk_ok_ca02h = trig_ca02h & !killing_ca01h & !dead_ca01h & tad_ca02h;
  logic [1:0]   dct_ca02h [6];
  logic         dmdt_ca02h;
  always_comb begin
    for (int i = 0; i < 6; i++) dct_ca02h[i] = 2'd0;
    dmdt_ca02h = 1'b0;
    if (trig_ca02h && (killing_ca01h || dead_ca01h)) dct_ca02h[5] = 2'd1;
    else if (tk_ok_ca02h) begin
      if (kpf_ca01h)        dct_ca02h[5] = 2'd1;
      else if (capn_ca02h)  dct_ca02h[4] = 2'd1;
      else if (!plokr_ca02h) dct_ca02h[3] = 2'd1;
      else if (tc0r_ca02h)   dct_ca02h[0] = 2'd1;
      else if (tc1d_ca02h)   dct_ca02h[1] = 2'd1;
      else if (tnwd_ca02h)   ;   // only when a warp waits: no send, no count
      else if (!cr5_ca02h)  dct_ca02h[2] = 2'd1;
      else                  dmdt_ca02h = 1'b1;
    end
  end
""",
     """  wire          tkp_ca02h   = trig_ca02h & !killing_ca01h & !dead_ca01h;   // tk_ok less tad
  wire          tk_ok_ca02h = tkp_ca02h & tad_ca02h;
  logic [5:0]   dtp_ca02h;   // the reason a trigger takes, before tad
  logic         dmdp_ca02h;  // the demote, before tad
  always_comb begin
    dtp_ca02h = '0;
    dmdp_ca02h = 1'b0;
    if (kpf_ca01h)        dtp_ca02h[5] = 1'b1;
    else if (capn_ca02h)  dtp_ca02h[4] = 1'b1;
    else if (!plokr_ca02h) dtp_ca02h[3] = 1'b1;
    else if (tc0r_ca02h)   dtp_ca02h[0] = 1'b1;
    else if (tc1d_ca02h)   dtp_ca02h[1] = 1'b1;
    else if (tnwd_ca02h)   ;   // only when a warp waits: no send, no count
    else if (!cr5_ca02h)  dtp_ca02h[2] = 1'b1;
    else                  dmdp_ca02h = 1'b1;
  end
  logic [1:0]   dct_ca02h [6];
  logic         dmdt_ca02h;
  always_comb begin
    for (int i = 0; i < 6; i++) dct_ca02h[i] = {1'b0, tad_ca02h & (tkp_ca02h & dtp_ca02h[i])};
    if (trig_ca02h && (killing_ca01h || dead_ca01h)) dct_ca02h[5] = 2'd1;
  end
  assign dmdt_ca02h = tad_ca02h & (tkp_ca02h & dmdp_ca02h);
"""),
    ):
    assert s.count(_a) == 1, _a
    s = s.replace(_a, _b)


# ---- step 104: the reason counts' sums in one packed net (task #23), so
# build.sh can Shannon-expand them on tad: dct takes tad at its end, and dcf
# takes it through dmdt and fbon, so the sum met tad twice.
for _a, _b in (
    ("  wire          dmdk_ca02h = !kpf_ca01h & !capn_ca02h & plokr_ca02h & cr5_ca02h;   // dcf's priority, passed\n",
     "  wire          dmdk_ca02h = !kpf_ca01h & !capn_ca02h & plokr_ca02h & cr5_ca02h;   // dcf's priority, passed\n"
     "  wire [11:0]   dcsp_ca02h = {2'(dct_ca02h[5] + dcf_ca02h[5]), 2'(dct_ca02h[4] + dcf_ca02h[4]), 2'(dct_ca02h[3] + dcf_ca02h[3]),\n"
     "                              2'(dct_ca02h[2] + dcf_ca02h[2]), 2'(dct_ca02h[1] + dcf_ca02h[1]), 2'(dct_ca02h[0] + dcf_ca02h[0])};   // the counts' sums, packed\n"),
    ("dcq_q_ca02h[i] <= dct_ca02h[i] + dcf_ca02h[i];", "dcq_q_ca02h[i] <= dcsp_ca02h[2*i +: 2];"),
    ):
    assert s.count(_a) == 1, _a
    s = s.replace(_a, _b)


# ---- step 105: the sy grant as one net (task #23), so build.sh can
# Shannon-expand it on tad: dmd, syfr and act all read dmdt.
for _a, _b in (
    ("  logic [3:0]     esk_q_ca02h;   // the sy grant: demote, free, activate, admission\n",
     "  logic [3:0]     esk_q_ca02h;   // the sy grant: demote, free, activate, admission\n"
     "  wire [3:0]      eskn_ca02h = {dmd_ca02h, syfr_ca02h, act_ca02h, mcw_ca02h};   // its next\n"),
    ("esk_q_ca02h  <= {dmd_ca02h, syfr_ca02h, act_ca02h, mcw_ca02h};", "esk_q_ca02h  <= eskn_ca02h;"),
    ):
    assert s.count(_a) == 1, _a
    s = s.replace(_a, _b)


# ---- step 108: the restore's migration cap with this cycle's take (tgv |
# fbpot) as a late select: m + 1 reaches the cap iff m != 7 and m >= MIG_MAX - 1
# (3-bit wrap kept), and with no take it is capn
_o = """`else
  wire [2:0]    infl0_ca02h = mgn0_ca02h + 3'(tgv_q_ca02h | fbpot_ca02h);
  wire [2:0]    infl1_ca02h = mgn1_ca02h + 3'(tgv_q_ca02h | fbpot_ca02h);
`endif
  wire          icap0_ca02h = CONC ? (infl0_ca02h >= 3'(MIG_MAX)) : (infl0_ca02h != 3'd0);
  wire          icap1_ca02h = CONC ? (infl1_ca02h >= 3'(MIG_MAX)) : (infl1_ca02h != 3'd0);
  wire          icap_ca02h  = migx_ca02h ? icap1_ca02h : icap0_ca02h;
"""
assert s.count(_o) == 1, _o
s = s.replace(_o, """  wire          icap0_ca02h = CONC ? (infl0_ca02h >= 3'(MIG_MAX)) : (infl0_ca02h != 3'd0);
  wire          icap1_ca02h = CONC ? (infl1_ca02h >= 3'(MIG_MAX)) : (infl1_ca02h != 3'd0);
  wire          icap_ca02h  = migx_ca02h ? icap1_ca02h : icap0_ca02h;
`else
  wire [2:0]    mgs_ca02h   = migx_ca02h ? mgn1_ca02h : mgn0_ca02h;
  wire          icpt_ca02h  = (mgs_ca02h != 3'd7) & (CONC ? (mgs_ca02h >= 3'(MIG_MAX - 1)) : 1'b1);
  wire          icap_ca02h  = (tgv_q_ca02h | fbpot_ca02h) ? icpt_ca02h : capn_ca02h;
`endif
""")


# ---- step 110: the trigger's row as an AND-OR on the one-hot tgsd, the
# in-flight compare kept by id (tgif)
_o = "  wire          tad_ca02h    = isa_ca02h[tgw_q_ca02h] & !tgif_ca02h & !fps_ca02h[tgw_q_ca02h];"
assert s.count(_o) == 1, _o
s = s.replace(_o, "  wire          tad_ca02h    = (|(tgsd_ca02h & isa_ca02h & ~fps_ca02h)) & !tgif_ca02h;")


# ---- step 112: the bind's find as one AND-OR (bw1 is cbpx's lowest bit,
# one-hot or zero)
_o = "(|cbpx_ca02h) & !(|(bw1_ca02h & kin_ca02h))"
assert s.count(_o) == 1, _o
s = s.replace(_o, "|(bw1_ca02h & ~kin_ca02h)")


# ---- step 113: fps reduced through a one-hot row select (t1h_q[u], tgsd)
# with its one-bit event flops applied after the reduce, not broadcast to
# every row first: fps = P & ~K, P = cfp | hts & ~htd | etdr & hts |
# !etmd & htm, K = ekdv & km | ekev & km & ~qsf | aev & am; with a one-hot
# (or zero) select h, |(h & fps) = |(h & P) & !|(h & K)
_o = "      fbbad_ca02h[u] = (|(t1h_q_ca02h[u] & (ifk_q_ca02h | fps_ca02h))) |\n"
assert s.count(_o) == 1, _o
s = s.replace(_o, """      fbbad_ca02h[u] = (|(t1h_q_ca02h[u] & ifk_q_ca02h)) |
                       (((|(t1h_q_ca02h[u] & (cfp_q_ca02h | (hts_ca02h & ~htd_ca02h)))) |   // D:now
                         (etdr_q_ca02h & (|(t1h_q_ca02h[u] & hts_ca02h))) |   // D:now
                         (!etmd_q_ca02h & (|(t1h_q_ca02h[u] & htm_ca02h)))) &   // D:now
                        !((ekdv_q_ca02h & (|(t1h_q_ca02h[u] & km_q_ca02h))) |
                          (ekev_q_ca02h & (|(t1h_q_ca02h[u] & km_q_ca02h & ~qsf_ca02h))) |   // D:now
                          (aev_q_ca02h & (|(t1h_q_ca02h[u] & am_q_ca02h))))) |
""")
_o = "  wire          tad_ca02h    = (|(tgsd_ca02h & isa_ca02h & ~fps_ca02h)) & !tgif_ca02h;"
assert s.count(_o) == 1, _o
s = s.replace(_o, _o + """
  wire [NT-1:0] t1hok_ca02h;
  wire [NT-1:0] fbbo_ca02h;
  for (genvar u = 0; u < NT; u++) begin : g_t1hok
    assign t1hok_ca02h[u] = (t1h_q_ca02h[u] & (t1h_q_ca02h[u] - NW'(1))) == '0;
    assign fbbo_ca02h[u] = (|(t1h_q_ca02h[u] & (ifk_q_ca02h | fps_ca02h))) |
                           ((|t1h_q_ca02h[u]) & ifhas(ifv_q_ca02h, ifi_q_ca02h, cid_ca02h[u]));
  end
  `CCV_ASSERT(t1h_oh, &t1hok_ca02h)
  `CCV_ASSERT(fbbad_fps, fbbad_ca02h == fbbo_ca02h)""")


# step 115: ifv_q[2] holds act without its late dmd term; the reader takes
# act = ifv_q[2] & !ifv_q[0] (ifv_q[0] is dmd), so fbbad -> dmd stops at the
# flop's dmd bit instead of running on through act.
s = s.replace("ifv_q_ca02h", "ifv_ca02h")
_o = "  logic [5:0]    ifv_ca02h;"
assert s.count(_o) == 1
s = s.replace(_o, "  logic [5:0]    ifv_q_ca02h;   // [2] is act less dmd: read through ifv_ca02h\n  wire  [5:0]    ifv_ca02h = {ifv_q_ca02h[5:3], ifv_q_ca02h[2] & !ifv_q_ca02h[0], ifv_q_ca02h[1:0]};")
_o = "    if (rst_r02h) begin ifv_ca02h <= '0; ifk_q_ca02h <= '0; end"
assert s.count(_o) == 1
s = s.replace(_o, "    if (rst_r02h) begin ifv_q_ca02h <= '0; ifk_q_ca02h <= '0; end")
_o = "      ifv_ca02h <= {mgr_ca02h, bfnd_ca02h, hpkd_ca02h, act_ca02h, afr_ca02h, dmd_ca02h};"
assert s.count(_o) == 1
s = s.replace(_o, "      ifv_q_ca02h <= {mgr_ca02h, bfnd_ca02h, hpkd_ca02h, actx_ca02h, afr_ca02h, dmd_ca02h};")
_o = "  wire          act_ca02h  = wac_ca02h & !wfr0_ca02h & !dmd_ca02h & !wsf_ca02h;"
assert s.count(_o) == 1
s = s.replace(_o, _o + "\n  wire          actx_ca02h = wac_ca02h & !wfr0_ca02h & !wsf_ca02h;   // act less dmd, for ifv_q[2]")


# step 116: hac_q (act1) the same way: it holds act1 less dmd, with dmd in
# its own flop beside it, and every reader takes hacm = hac_q & ~dmd.
s = s.replace("hac_q_ca02h", "hacm_ca02h")
_o = "  logic [NW-1:0] hdm_q_ca02h, hfr_q_ca02h, hacm_ca02h, hpk_q_ca02h,"
assert s.count(_o) == 1
i = s.index(_o); j = s.index("\n", i)
s = s[:i] + s[i:j].replace("hacm_ca02h", "hac_q_ca02h") + "\n  logic          hacd_q_ca02h;   // dmd, beside hac_q\n  wire  [NW-1:0] hacm_ca02h = hac_q_ca02h & ~{NW{hacd_q_ca02h}};   // act1: hac_q holds it less dmd" + s[j:]
_o = "    hacm_ca02h <= act1_ca02h;"
assert s.count(_o) == 1
s = s.replace(_o, "    hac_q_ca02h <= actx1_ca02h;\n    hacd_q_ca02h <= dmd_ca02h;")
_o = "  wire [NW-1:0] act1_ca02h = {NW{actk_ca02h}} & apk1_ca02h & ~kin_ca02h;"
assert s.count(_o) == 1
s = s.replace(_o, _o + "\n  wire [NW-1:0] actx1_ca02h = {NW{aocr_q_ca02h[0] & syl_ca02h & !wfr0_ca02h & !wsf_ca02h}} & apk1_ca02h & ~kin_ca02h;   // act1 less dmd, for hac_q")



# step 121: PF-63/64 (WA re:TI-808, rev 179; RAU tab rev 182, 189). CRU's
# timed and DCU's monitored wake set the event ready, the bit SYU's ready sets,
# under SYU's rules (hty, the apply's okr); a wake that lands with its warp's
# WAIT trigger latches into the trigger (tgwk) and sets ready_syu at the
# demote (hdmw). The WAIT trigger (status stalled with waiting, not mlc;
# kind 4): no occmo3; no competitor in the ready order declines it, with no
# count (wait_no_competitor); P applies as for MLC, counted as decline_P.
# rau_dcu_clr: one beat in the free's send cycle (the ooe_alloc free's
# context, a kill end's, all ones at a machine check's end), from flops.
def rep(o, n, cnt=1):
    global s
    assert s.count(o) == cnt, (s.count(o), o)
    s = s.replace(o, n)
rep("  input  logic [WMO-1:0]       mo_ca01h,       // memops_out\n",
    "  input  logic [WMO-1:0]       mo_ca01h,       // memops_out\n"
    "  input  logic                 wt_ca01h,       // waiting (PF-63/64)\n")
rep("  input  logic [WW-1:0]        mrw_ca01h,\n",
    "  input  logic [WW-1:0]        mrw_ca01h,\n"
    "  // ccv_cru_rau_twake, ccv_dcu_rau_mwake (PF-63/64)\n"
    "  input  logic                 twv_ca00h,\n"
    "  input  logic [WW-1:0]        tww_ca01h,\n"
    "  input  logic                 mwv_ca00h,\n"
    "  input  logic [WW-1:0]        mww_ca01h,\n")
rep("  output logic [NW-1:0]        cfree_ca02h,\n",
    "  output logic [NW-1:0]        dclr_ca02h,     // rau_dcu_clr (PF-63/64)\n"
    "  output logic [NW-1:0]        cfree_ca02h,\n")
rep("  logic stc_ca01h, drc_ca01h, mdc_ca01h, syc_ca01h, mrc_ca01h;",
    "  logic stc_ca01h, drc_ca01h, mdc_ca01h, syc_ca01h, mrc_ca01h, twc_ca01h, mwc_ca01h;")
rep("      mrc_ca01h    <= 1'b0;\n",
    "      mrc_ca01h    <= 1'b0;\n      twc_ca01h    <= 1'b0;\n      mwc_ca01h    <= 1'b0;\n")
rep("      mrc_ca01h    <= mrv_ca00h;\n",
    "      mrc_ca01h    <= mrv_ca00h;\n"
    "`ifdef CCV_MUT_WAKE_OR_DROP   // run-rtl.sh's mutant (control wake-or-drop): CRU's wake not ORed\n"
    "      twc_ca01h    <= 1'b0;\n"
    "`else\n"
    "      twc_ca01h    <= twv_ca00h;\n"
    "`endif\n"
    "      mwc_ca01h    <= mwv_ca00h;\n")
_o = "  wire          tmr_ca02h = mrc_ca01h & !dead_ca01h & !kin_ca02h[mrw_ca01h];\n"
rep(_o, _o + """  // PF-63/64: the wakes, one-hot each, outside a kill (SYU's rules)
  wire [NW-1:0] twh0_ca02h = {NW{twc_ca01h}} & (NW'(1) << tww_ca01h);   // the kill and dead at hty_q, per bit
  wire [NW-1:0] mwh0_ca02h = {NW{mwc_ca01h}} & (NW'(1) << mww_ca01h);
  // a wake with its warp's WAIT trigger: the ids compared (tgn, which loads
  // it, holds the kill and dead terms), not the hits indexed by stw
  wire          tgwk_ca02h = wt_ca01h & ((twc_ca01h & (tww_ca01h == stw_ca01h)) | (mwc_ca01h & (mww_ca01h == stw_ca01h)));
""")
rep("    for (int c = 0; c < NW; c++) hty_q_ca02h[c] <= tsy_ca02h & (syw_ca01h == WW'(c));",
    "    for (int c = 0; c < NW; c++) hty_q_ca02h[c] <= ((syc_ca01h & (syw_ca01h == WW'(c))) | twh0_ca02h[c] | mwh0_ca02h[c]) & !dead_ca01h & !kin_ca02h[c];   // tsy's kill per bit")
rep("      etyv_q_ca02h <= tsy_ca02h;", "      etyv_q_ca02h <= syc_ca01h | twc_ca01h | mwc_ca01h;   // an enable: a lead loads the ready rows, changed or not")
rep("  logic          hacd_q_ca02h;   // dmd, beside hac_q\n",
    "  logic          hacd_q_ca02h;   // dmd, beside hac_q\n"
    "  logic          hdmw_q_ca02h;   // the demote's WAIT trigger was woken: ready_syu set (PF-63/64)\n")
rep("    hacd_q_ca02h <= dmd_ca02h;\n",
    "    hacd_q_ca02h <= dmd_ca02h;\n"
    "`ifdef CCV_MUT_WOKEN_LOST   // run-rtl.sh's mutant: a wake with its WAIT trigger is lost at the demote\n"
    "    hdmw_q_ca02h <= 1'b0;\n"
    "`else\n"
    "    hdmw_q_ca02h <= dmdt_ca02h & tk4_ca02h & tgwk_q_ca02h;\n"
    "`endif\n")
rep("        st = 8'(1) << SD; crm_v_ca02h[c] = 1'b0; crs_v_ca02h[c] = 1'b0; cprv_v_ca02h[c] = 1'b0;",
    "        st = 8'(1) << SD; crm_v_ca02h[c] = 1'b0; crs_v_ca02h[c] = hdmw_q_ca02h; cprv_v_ca02h[c] = 1'b0;")
rep("  logic            tgv_q_ca02h, tgl_q_ca02h;\n",
    "  logic            tgv_q_ca02h, tgl_q_ca02h;\n"
    "  logic            tgwk_q_ca02h;   // a wake that landed with the trigger's take\n"
    "  logic            tk4_q_ca02h, tpk_q_ca02h;     // the trigger's kind decoded at its take: WAIT (kind 4); P applies (kind 0 or 4)\n")
_o = "      tgl_q_ca02h <= ({$bits(tgl_q_ca02h){tgn_ca02h}} & $bits(tgl_q_ca02h)'(mlc_ca01h)) | ({$bits(tgl_q_ca02h){!tgn_ca02h}} & tgl_q_ca02h);\n"
rep(_o, _o + "      // read only under a valid trigger (tgv_q), so loaded at every status take\n"
             "      tk4_q_ca02h <= wt_ca01h & !mlc_ca01h & (DEMOTE != 1);\n"
             "`ifdef CCV_MUT_P_ON_WAIT_OFF   // run-rtl.sh's mutant (control P-on-wait-off): P not applied to WAIT\n"
             "      tpk_q_ca02h <= mlc_ca01h | (DEMOTE == 1);\n"
             "`else\n"
             "      tpk_q_ca02h <= mlc_ca01h | wt_ca01h | (DEMOTE == 1);\n"
             "`endif\n"
             "      tgwk_q_ca02h <= tgwk_ca02h;\n")
_o = "  wire          tc1d_ca02h   = (tgl_q_ca02h | (DEMOTE == 1)) & tcrstd_ca02h & !tprvd_ca02h & (pt_ca01h != '0) & (tgr_q_ca02h < pt_ca01h);\n"
rep(_o, """  // the WAIT trigger (kind 4): stalled with waiting, not mlc; the fallback mode's trigger is kind 0
  wire          tk4_ca02h    = tk4_q_ca02h;
  wire          twnc_ca02h   = tk4_q_ca02h & !wanted_ca02h;   // no competitor: declined, not counted
  wire          tc1d_ca02h   = tpk_q_ca02h & tcrstd_ca02h & !tprvd_ca02h & (pt_ca01h != '0) & (tgr_q_ca02h < pt_ca01h);
""")
rep("    else if (tc0r_ca02h)   dtp_ca02h[0] = 1'b1;\n",
    "    else if (tc0r_ca02h)   dtp_ca02h[0] = 1'b1;\n"
    "`ifndef CCV_MUT_WAIT_NO_COMP   // run-rtl.sh's mutant (control wait-no-competitor-demotes)\n"
    "    else if (twnc_ca02h)   ;   // WAIT with no warp in the ready order: no send, no count\n"
    "`endif\n")
_o = "  assign rf_ca02h    = (eaov_s_ca02h & (eaop_s_ca02h == 2'd0)) | (|hke_ca02h);   // D:now\n"
rep(_o, _o + """  // rau_dcu_clr (PF-63/64): one beat in the free's send cycle, from flops:
  // the ooe_alloc free's context going FREE (hfrf: not a PARKING warp's
  // free), a kill end's (hke: its mask's live contexts), all ones at a
  // machine check's end
  logic [NW-1:0] dclr_n_ca02h;
`ifdef CCV_MUT_DCU_CLR_SKIP_KILL   // run-rtl.sh's mutant (control dcu-clr-skip-kill)
  assign dclr_n_ca02h = {NW{ekev_q_ca02h & ekem_q_ca02h}} | hfrf_ca02h;   // D:now
`else
  assign dclr_n_ca02h = {NW{ekev_q_ca02h & ekem_q_ca02h}} | hfrf_ca02h | hke_ca02h;   // D:now
`endif
  // registered with the sends' valids (their send stage); the enable is
  // the flops it loads from, and its own
  logic [NW-1:0] dclr_q_ca02h;
  wire dclr_en_ca02h = (|dclr_q_ca02h) | (|hfr_q_ca02h) | ekev_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (o_rst_r02h) dclr_q_ca02h <= '0;
    else if (dclr_en_ca02h) dclr_q_ca02h <= dclr_n_ca02h;
  end
`ifdef CCV_MUT_DCU_CLR_LATE   // run-rtl.sh's mutant (control dcu-clr-late): the beat a cycle late
  logic [NW-1:0] dclr_l_q_ca02h;
  always_ff @(posedge rau_core_clk) dclr_l_q_ca02h <= dclr_q_ca02h;
  assign dclr_ca02h = dclr_l_q_ca02h;
`else
  assign dclr_ca02h = dclr_q_ca02h;
`endif
""")
rep("  wire fv_any = stv_ca00h | drv_ca00h | mdv_ca00h | syv_ca00h | mrv_ca00h | adm_v_ca01h",
    "  wire fv_any = stv_ca00h | drv_ca00h | mdv_ca00h | syv_ca00h | mrv_ca00h | twv_ca00h | mwv_ca00h | adm_v_ca01h")

# mrw's ready the same way (re:WI-74's mrw budget): the kill per bit, no kin[mrw] mux
rep("    for (int c = 0; c < NW; c++) htr_q_ca02h[c] <= tmr_ca02h & (mrw_ca01h == WW'(c));",
    "    for (int c = 0; c < NW; c++) htr_q_ca02h[c] <= mrc_ca01h & (mrw_ca01h == WW'(c)) & !dead_ca01h & !kin_ca02h[c];   // tmr's kill per bit")
rep("      etrv_q_ca02h <= tmr_ca02h;", "      etrv_q_ca02h <= mrc_ca01h;   // an enable, as etyv: the lead")
rep("    for (int c = 0; c < NW; c++) htm_q_ca02h[c] <= tmd_ca02h & (mdw_ca01h == WW'(c));",
    "    for (int c = 0; c < NW; c++) htm_q_ca02h[c] <= mdc_ca01h & !ue_ca01h & (mdw_ca01h == WW'(c)) & !dead_ca01h & !kin_ca02h[c];   // tmd's kill per bit")
rep("      etmv_q_ca02h <= tmd_ca02h;", "      etmv_q_ca02h <= mdc_ca01h & !ue_ca01h;   // an enable only (sy_en): the lead")


# step 122: the trigger's warp one-hot, a flop beside tgw_q (the decision read 1<<tgw_q, a decode on its deepest path)
rep("  logic            tk4_q_ca02h, tpk_q_ca02h;",
    "  logic [NW-1:0]   tgo_q_ca02h;   // 1 << tgw_q, loaded with it\n  logic            tk4_q_ca02h, tpk_q_ca02h;")
_o = "      tgwk_q_ca02h <= tgwk_ca02h;\n"
rep(_o, _o + "      tgo_q_ca02h <= ({NW{tgn_ca02h}} & (NW'(1) << stw_ca01h)) | ({NW{!tgn_ca02h}} & tgo_q_ca02h);   // and-or: the gate is tf_en\n")
assert s.count("NW'(1) << tgw_q_ca02h;") == 2, s.count("NW'(1) << tgw_q_ca02h;")
s = s.replace("NW'(1) << tgw_q_ca02h;", "tgo_q_ca02h;")
_o = "  wire [NW-1:0] tgsd_ca02h   = tgo_q_ca02h;\n"
rep(_o, _o + "  `CCV_ASSERT(tgo_onehot, !tgv_q_ca02h || tgo_q_ca02h == (NW'(1) << tgw_q_ca02h))\n")
# step 123 (the move, CCV-L23): the kpf reason carries tkp, which every reader ANDs with it
rep("    if (kpf_ca01h)        dtp_ca02h[5] = 1'b1;", "    if (kpf_ca01h)        dtp_ca02h[5] = tkp_ca02h;   // readers AND tkp: tkp here only tags the stage")
# step 124 (CG): the rows' enable as one vector, so the decision view's row
# copies (mkd.py, g_dvr) load under the same enable as their rows
rep("    wire row_en_ca02h = ", "    assign row_en_ca02h[c] = ")
rep("  for (genvar c = 0; c < NW; c++) begin : g_ctx\n", "  logic [NW-1:0] row_en_ca02h;   // context c's row loads its V\n  for (genvar c = 0; c < NW; c++) begin : g_ctx\n")
rep("      end else if (row_en_ca02h) begin", "      end else if (row_en_ca02h[c]) begin")
rep("    always_ff @(posedge rau_core_clk) begin   // read only while live\n      if (row_en_ca02h) begin",
    "    always_ff @(posedge rau_core_clk) begin   // read only while live\n      if (row_en_ca02h[c]) begin")
# step 124 (CG): a register written every cycle gets an enable. A pulse
# vector from a captured valid loads on that valid or to clear itself
# (input-free, CG-5); one from the cycle's decisions loads when it changes.
# step 125: the decisions' pulses too load on an own-flop valid that every
# set bit needs, or to clear (the kill and threshold inputs only in the data).
def G(stmt, en, expr):
    global s
    k = s.find("\n    " + stmt)
    assert k >= 0 and s.count("\n    " + stmt) == 1, stmt
    s = s[:k] + "\n    if (%s) " % en + s[k + 5:]
    a = s.rfind("\n  always_ff", 0, k)
    s = s[:a] + "\n  logic %s;\n  assign %s = %s;" % (en, en, expr) + s[a:]
X = lambda q, d: "|((%s) ^ %s)" % (d, q)
G("hdm_q_ca02h <= ", "hdm_en_ca02h", "trig_ca02h | fbpot_ca02h | (|hdm_q_ca02h)")
G("hfr_q_ca02h <= ", "hfr_en_ca02h", "aocr_q_ca02h[0] | (|hfr_q_ca02h)")
G("hac_q_ca02h <= ", "hac_en_ca02h", "aocr_q_ca02h[0] | (|hac_q_ca02h)")
G("hpk_q_ca02h <= ", "hpk_en_ca02h", "aocr_q_ca02h[0] | (|hpk_q_ca02h)")
G("hbd_q_ca02h <= ", "hbd_en_ca02h", "(|bw1_ca02h) | (|hbd_q_ca02h)")
G("hd0_q_ca02h <= ", "hd0_en_ca02h", "mig3_ca02h | (|hd0_q_ca02h)")
G("for (int c = 0; c < NW; c++) htd_q_ca02h[c] <= ", "htd_en_ca02h", "drc_ca01h | (|htd_q_ca02h)")
G("for (int c = 0; c < NW; c++) hts_q_ca02h[c] <= ", "hts_en_ca02h", "stc_ca01h | (|hts_q_ca02h)")
G("for (int c = 0; c < NW; c++) htm_q_ca02h[c] <= ", "htm_en_ca02h", "mdc_ca01h | (|htm_q_ca02h)")
G("for (int c = 0; c < NW; c++) hty_q_ca02h[c] <= ", "hty_en_ca02h", "syc_ca01h | twc_ca01h | mwc_ca01h | (|hty_q_ca02h)")
G("for (int c = 0; c < NW; c++) htr_q_ca02h[c] <= ", "htr_en_ca02h", "mrc_ca01h | (|htr_q_ca02h)")
G("d1oh_q_ca02h <= ", "d1oh_en_ca02h", "(|hpk_q_ca02h) | (|d1oh_q_ca02h)")
# the kill counts' prefix sums read km_q and the rows: they change only after
# a row in the mask, or the mask, loaded (or reset), so they load then, and
# the pairs added a cycle after
rep("""  always_ff @(posedge rau_core_clk) begin
    gkpl_q_ca02h <= pr16(kvpl_ca02h);
    gkrs_q_ca02h <= pr16(kvrs_ca02h);
    gkmg_q_ca02h <= pr16(kvmg_ca02h);
    gend_q_ca02h <= pr16(kmq_ca02h);
  end
  always_ff @(posedge rau_core_clk) begin                                 // stage 2: the pairs added
    nkpl_q_ca02h  <= add16x2(gkpl_q_ca02h);
    nkprs_q_ca02h <= add16x2(gkrs_q_ca02h);
    nkmg_q_ca02h  <= add16x2(gkmg_q_ca02h);
    nend_q_ca02h  <= add16x2(gend_q_ca02h);
  end""", """  logic kchg_q_ca02h, gkc_q_ca02h;   // a masked row or the mask loaded; the sums did
  always_ff @(posedge rau_core_clk) begin
    kchg_q_ca02h <= km_en_ca02h | (|(row_en_ca02h & km_q_ca02h));   // step 125: the sums reset to their value
    gkc_q_ca02h  <= kchg_q_ca02h;
  end
  logic gk_en_ca02h, nk_en_ca02h;
  assign gk_en_ca02h = kchg_q_ca02h;
  assign nk_en_ca02h = gkc_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      gkpl_q_ca02h <= '0; gkrs_q_ca02h <= '0; gkmg_q_ca02h <= '0; gend_q_ca02h <= '0;
    end else if (gk_en_ca02h) begin
      gkpl_q_ca02h <= pr16(kvpl_ca02h);
      gkrs_q_ca02h <= pr16(kvrs_ca02h);
      gkmg_q_ca02h <= pr16(kvmg_ca02h);
      gend_q_ca02h <= pr16(kmq_ca02h);
    end
  end
  always_ff @(posedge rau_core_clk) begin                                 // stage 2: the pairs added
    if (rst_r02h) begin
      nkpl_q_ca02h <= '0; nkprs_q_ca02h <= '0; nkmg_q_ca02h <= '0; nend_q_ca02h <= '0;
    end else if (nk_en_ca02h) begin
      nkpl_q_ca02h  <= add16x2(gkpl_q_ca02h);
      nkprs_q_ca02h <= add16x2(gkrs_q_ca02h);
      nkmg_q_ca02h  <= add16x2(gkmg_q_ca02h);
      nend_q_ca02h  <= add16x2(gend_q_ca02h);
    end
  end""")
# ifk_q is kendl & kmn a cycle on: ekev_q & km_q, with the same reset
rep("  logic [NW-1:0] ifk_q_ca02h;\n", "  logic [NW-1:0] ifk_q_ca02h;   // kendl & kmn a cycle on, which is ekev_q & km_q\n  assign ifk_q_ca02h = {NW{ekev_q_ca02h}} & km_q_ca02h;\n")
rep("    if (rst_r02h) begin ifv_q_ca02h <= '0; ifk_q_ca02h <= '0; end", "    if (rst_r02h) begin ifv_q_ca02h <= '0; end")
rep("      ifk_q_ca02h <= {NW{kendl_ca01h}} & kmn_ca02h;\n", "")
# the stage-1 candidate masks: load while either side is nonzero
rep("      c1q_q_ca02h <= '0; c1p_q_ca02h <= '0; c1o_q_ca02h <= '0; c1s_q_ca02h <= '0;",
    "      c1s_q_ca02h <= '0;")
rep("      c1q_q_ca02h <= mq_ca02h; c1p_q_ca02h <= mp_ca02h; c1o_q_ca02h <= mo_ca02h;\n", "")
rep("""    c1rw_q_ca02h <= fbrw_q_ca02h; c1rt_q_ca02h <= fbrt_q_ca02h;
  end
""", """    c1rw_q_ca02h <= fbrw_q_ca02h; c1rt_q_ca02h <= fbrt_q_ca02h;
  end
  logic c1m_en_ca02h;   // either side nonzero: a zero mask stays zero
  assign c1m_en_ca02h = (|mq_ca02h) | (|mp_ca02h) | (|mo_ca02h) | (|c1q_q_ca02h) | (|c1p_q_ca02h) | (|c1o_q_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      c1q_q_ca02h <= '0; c1p_q_ca02h <= '0; c1o_q_ca02h <= '0;
    end else if (c1m_en_ca02h) begin
      c1q_q_ca02h <= s1on_ca02h ? mq_ca02h : '0;
      c1p_q_ca02h <= s1on_ca02h ? mp_ca02h : '0;
      c1o_q_ca02h <= s1on_ca02h ? mo_ca02h : '0;
    end
  end
""")
G("xqk_q_ca02h <= ", "xqk_en_ca02h", "(|c1q_q_ca02h) | (c1r_q_ca02h & c1rq_q_ca02h) | (|xqk_q_ca02h)")
G("sfq_q_ca02h <= ", "sfq_en_ca02h", "syl_ca02h | (|sfq_q_ca02h)")
G("lpl_q_ca02h <= ", "lpl_en_ca02h", "(|bw1_ca02h) | (|lpl_q_ca02h)")
# the counters as rau_admit's: a clear of a zero counter changes nothing
# (CG-3), so each keeps a nonzero bit; kept, so the enable stays whole
rep("  logic [31:0] cnt_q_ca02h [NCN];", "  (* keep *) logic [31:0] cnt_q_ca02h [NCN];\n  logic [NCN-1:0] cnz_q_ca02h;   // each counter is nonzero")
rep("""    wire        cn_en_ca02h = cclr_ca02h[i] | (cinc_ca02h[i] != '0);
    always_ff @(posedge rau_core_clk) begin
      if (o_rst_r02h) cnt_q_ca02h[i] <= '0;
      else if (cn_en_ca02h) cnt_q_ca02h[i] <= cclr_ca02h[i] ? 32'(cinc_ca02h[i]) : sum_ca02h;
    end
""", """    wire        cn_en_ca02h = (cclr_ca02h[i] & cnz_q_ca02h[i]) | (cinc_ca02h[i] != '0);
    always_ff @(posedge rau_core_clk) begin
      if (o_rst_r02h) cnt_q_ca02h[i] <= '0;
      else if (cn_en_ca02h) cnt_q_ca02h[i] <= cclr_ca02h[i] ? 32'(cinc_ca02h[i]) : sum_ca02h;
    end
    // and-or, not a hold mux (CG-4)
    assign cnz_d_ca02h[i] = (cnz_q_ca02h[i] & !cclr_ca02h[i]) | (cinc_ca02h[i] != '0);
""")
rep("""  for (genvar i = 0; i < NCN; i++) begin : g_cnt
""", """  logic [NCN-1:0] cnz_d_ca02h;
  logic cz_en_ca02h;   // an increment, or a clear of a nonzero counter
  always_comb begin
    cz_en_ca02h = 1'b0;
    for (int i = 0; i < NCN; i++) cz_en_ca02h |= (cinc_ca02h[i] != '0) | (cclr_ca02h[i] & cnz_q_ca02h[i]);
  end
  always_ff @(posedge rau_core_clk) begin
    if (o_rst_r02h) cnz_q_ca02h <= '0;
    else if (cz_en_ca02h) cnz_q_ca02h <= cnz_d_ca02h;
  end
  for (genvar i = 0; i < NCN; i++) begin : g_cnt
""")
# the admission's rows: and-or, not hold muxes, so the gate is ad_en alone
# (a hold mux folds to a gate of its own, enabled by the input adm_m: CG-5)
_AO = lambda sel, w, new, old: "({%s{%s}} & %s) | ({%s{!(%s)}} & %s)" % (w, sel, new, w, sel, old)
rep("        ccta_q_ca02h[c] <= adm_m_ca01h[c] ? adm_s_ca01h  : ccta_q_ca02h[c];",
    "        ccta_q_ca02h[c] <= " + _AO("adm_m_ca01h[c]", "WSL", "adm_s_ca01h", "ccta_q_ca02h[c]") + ";")
rep("        cwic_q_ca02h[c] <= adm_m_ca01h[c] ? wk_ca01h[c]  : cwic_q_ca02h[c];",
    "        cwic_q_ca02h[c] <= " + _AO("adm_m_ca01h[c]", "5", "wk_ca01h[c]", "cwic_q_ca02h[c]") + ";")
rep("        cgr_q_ca02h[c]  <= adm_m_ca01h[c] ? adm_g_ca01h  : cgr_q_ca02h[c];",
    "        cgr_q_ca02h[c]  <= " + _AO("adm_m_ca01h[c]", "WGE", "adm_g_ca01h", "cgr_q_ca02h[c]") + ";")
rep("        sgr_q_ca02h[s] <= (adm_s_ca01h == WSL'(s)) ? adm_g_ca01h  : sgr_q_ca02h[s];",
    "        sgr_q_ca02h[s] <= " + _AO("adm_s_ca01h == WSL'(s)", "WGE", "adm_g_ca01h", "sgr_q_ca02h[s]") + ";")
rep("        sbb_q_ca02h[s] <= (adm_s_ca01h == WSL'(s)) ? adm_bb_ca01h : sbb_q_ca02h[s];",
    "        sbb_q_ca02h[s] <= " + _AO("adm_s_ca01h == WSL'(s)", "WBB", "adm_bb_ca01h", "sbb_q_ca02h[s]") + ";")
rep("        sbc_q_ca02h[s] <= (adm_s_ca01h == WSL'(s)) ? adm_bc_ca01h : sbc_q_ca02h[s];",
    "        sbc_q_ca02h[s] <= " + _AO("adm_s_ca01h == WSL'(s)", "WBC", "adm_bc_ca01h", "sbc_q_ca02h[s]") + ";")
rep("""          if (adm_m_ca01h[c]) ordm_q_ca02h[c][j] <= adm_m_ca01h[j] ? (j < c) : syg_ca01h[32'(ccta_q_ca02h[j]) * NS + 32'(adm_s_ca01h)];
          else if (adm_m_ca01h[j]) ordm_q_ca02h[c][j] <= syg_ca01h[32'(adm_s_ca01h) * NS + 32'(ccta_q_ca02h[c])];""",
"""          ordm_q_ca02h[c][j] <= (adm_m_ca01h[c] & (adm_m_ca01h[j] ? (j < c) : syg_ca01h[32'(ccta_q_ca02h[j]) * NS + 32'(adm_s_ca01h)])) |
                                (!adm_m_ca01h[c] & adm_m_ca01h[j] & syg_ca01h[32'(adm_s_ca01h) * NS + 32'(ccta_q_ca02h[c])]) |
                                (!adm_m_ca01h[c] & !adm_m_ca01h[j] & ordm_q_ca02h[c][j]);""")
# the fallback count: an add, not a hold mux, so its gate is fb_en alone (the
# kill inputs in fcnt stay data: CG-5)
rep("        if (fcnt_ca02h) fbc_q_ca02h <= fbc_q_ca02h + WDT'(1);", "        fbc_q_ca02h <= fbc_q_ca02h + WDT'(fcnt_ca02h);")
# the batch's seniors and the DCU clear beat: load when they change (DCGE)
rep("  wire sen_en_ca02h = fb_en_ca02h | (|sen_q_ca02h);", "  wire sen_en_ca02h = |(sen_v_ca02h ^ sen_q_ca02h);")
rep("  wire dclr_en_ca02h = (|dclr_q_ca02h) | (|hfr_q_ca02h) | ekev_q_ca02h;", "  wire dclr_en_ca02h = |(dclr_n_ca02h ^ dclr_q_ca02h);")
# the send stage's payload registers: each want under an enable's name (CG-1)
import re as _re
_wants = {"eaov_s_ca02h": "pdao_en_ca02h", "edmv_q_ca02h": "pddm_en_ca02h", "esyv_q_ca02h": "pdsy_en_ca02h",
          "mcv_q_ca02h": "pdmc_en_ca02h", "fl_w_ca02h": "pdfl_en_ca02h", "emgv_q_ca02h": "pdmg_en_ca02h"}
_k = s.find("    if (eaov_s_ca02h) pdq_u_ao_ca02h <= ")
assert _k > 0
_a = s.rfind("\n  always_ff", 0, _k)
_e = s.find("\n  end\n", _k)
_blk = s[_a:_e]
for w, en in _wants.items():
    assert ("if (%s) pdq_" % w) in _blk, w
    _blk = _blk.replace("if (%s) pdq_" % w, "if (%s) pdq_" % en)
_decl = "".join("\n  logic %s;\n  assign %s = %s;" % (en, en, w) for w, en in _wants.items())
s = s[:_a] + _decl + _blk + s[_e:]
# CG-1's form: a reset if/else only, each enable a named net
rep("""    if (rst_r02h | !fbwv_q_ca02h | fbf_q_ca02h) fbxf_q_ca02h <= 1'b0;
    else if (|(fbvc_ca02h & fpn_ca02h)) fbxf_q_ca02h <= 1'b1;""",
"""    if (rst_r02h) fbxf_q_ca02h <= 1'b0;
    else if (fbxf_en_ca02h) fbxf_q_ca02h <= fbwv_q_ca02h & !fbf_q_ca02h;""")
rep("  logic fbxf_q_ca02h;\n", "  logic fbxf_q_ca02h;\n  logic fbxf_en_ca02h;\n  assign fbxf_en_ca02h = !fbwv_q_ca02h | fbf_q_ca02h | (|(fbvc_ca02h & fpn_ca02h));\n")
rep("""    if (rst_r02h | !s1on_ca02h) begin
      c1s_q_ca02h <= '0;
      c1r_q_ca02h <= 1'b0; c1rq_q_ca02h <= 1'b0; c1pbq_q_ca02h <= 1'b0;
    end else begin
      c1s_q_ca02h <= NT'(low32(32'(f1_ca02h)));
      c1r_q_ca02h <= r1_ca02h; c1rq_q_ca02h <= |(fbrs_ca02h & sq_ca02h); c1pbq_q_ca02h <= pbq_ca02h;
    end""",
"""    if (rst_r02h) begin
      c1s_q_ca02h <= '0;
      c1r_q_ca02h <= 1'b0; c1rq_q_ca02h <= 1'b0; c1pbq_q_ca02h <= 1'b0;
    end else begin
      c1s_q_ca02h <= {NT{s1on_ca02h}} & NT'(low32(32'(f1_ca02h)));
      c1r_q_ca02h <= s1on_ca02h & r1_ca02h; c1rq_q_ca02h <= s1on_ca02h & (|(fbrs_ca02h & sq_ca02h));
      c1pbq_q_ca02h <= s1on_ca02h & pbq_ca02h;
    end""")
rep("""      ifv_q_ca02h <= {mgr_ca02h, bfnd_ca02h, hpkd_ca02h, actx_ca02h, afr_ca02h, dmd_ca02h};
    end
    ifi_q_ca02h[0] <= dmid_ca02h;""", """      ifv_q_ca02h <= {mgr_ca02h, bfnd_ca02h, hpkd_ca02h, actx_ca02h, afr_ca02h, dmd_ca02h};
    end
  end
  always_ff @(posedge rau_core_clk) begin
    ifi_q_ca02h[0] <= dmid_ca02h;""")
rep("  always_ff @(posedge rau_core_clk) dclr_l_q_ca02h <= dclr_q_ca02h;",
    "  logic dclrl_en_ca02h;\n  assign dclrl_en_ca02h = |(dclr_q_ca02h ^ dclr_l_q_ca02h);\n  always_ff @(posedge rau_core_clk) if (dclrl_en_ca02h) dclr_l_q_ca02h <= dclr_q_ca02h;")
open(out, "w").write(s)
