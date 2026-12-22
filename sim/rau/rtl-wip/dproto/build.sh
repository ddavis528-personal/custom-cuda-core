#!/bin/bash
# rau_ctx.sv from base.sv: mkp.py's steps, mkd.py's D view, then CCV-L31's
# form (tools/split-decl-init.py: bare declarations, values as assigns) and
# CCV-L30's (hoist.py: each declaration before its first use). Run from
# anywhere; writes rtl/rau/rau_ctx.sv.
set -euo pipefail
# RETIRED at 258d870b8 (WA re:WI-108): from 197327bbf (WA rev 244) on,
# rtl/rau/rau_ctx.sv and its split-out checks are edited by hand, and this
# pipeline no longer reproduces them. Running it would drop those edits.
# CCV_DPROTO_FORCE=1 runs it anyway, for history only.
if [ "${CCV_DPROTO_FORCE:-}" != 1 ]; then
  echo "dproto/build.sh: retired; rtl/rau/rau_ctx.sv is edited by hand (see ../README.md)" >&2; exit 2
fi
cd "$(dirname "$0")"
t=$(mktemp -d)
python3 mkp.py base.sv "$t/p.sv" >/dev/null
python3 mkd.py "$t/p.sv" "$t/d.sv" >/dev/null
python3 ../../../../tools/split-decl-init.py "$t/d.sv" >/dev/null
python3 shannon.py "$t/d.sv" pkon_ca02h pick_ca02h wage_ca02h
python3 shannon.py "$t/d.sv" wpnd_ca02h pick_w1_ca02h wage_ca02h
python3 shannon.py "$t/d.sv" pkon_ca02h hpkd_ca02h wage_ca02h
python3 shannon.py "$t/d.sv" wpnd_ca02h hpkd_w1_ca02h wage_ca02h
python3 shannon.py "$t/d.sv" tad_ca02h dcsp_ca02h tkp_ca02h act1_ca02h tkp_ca02h eskn_ca02h tkp_ca02h
SHANNON_TAG=d python3 shannon.py "$t/d.sv" dead_ca01h dcsp_ca02h tkp_ca02h   # step 121: dead meets the decline counts at their flop
SHANNON_TAG=v python3 shannon.py "$t/d.sv" fbvok_ca02h mcw_ca02h fbon2_ca02h
python3 hoist.py "$t/d.sv" ../../../../rtl/rau/rau_ctx.sv
# CCV-L19: mkd.py's decision-view copies, x_D_caNNh, named x_dv_caNNh in the RTL
sed -i 's/_D_ca02h/_dv_ca02h/g' ../../../../rtl/rau/rau_ctx.sv
# CCV-L23: nets over stage-01 inputs only carry stage 01
for n in cci_en s1on twh0 mwh0 tgwk tk_en tf_en fw_en; do sed -i "s/\\b${n}_ca02h\\b/${n}_ca01h/g" ../../../../rtl/rau/rau_ctx.sv; done
python3 split.py ../../../../rtl/rau/rau_ctx.sv ../../../../test/rau/rau_ctx_fv.svh ../../../../test/rau/rau_ctx_in_chk.sv
# checks only (sim and the formal harness), never the measured design: the
# synthesis reads define FORMAL and leave SYNTHESIS undefined (tools/ccv_slang.py)
python3 - ../../../../rtl/rau/rau_ctx.sv <<'PY'
import sys
p = sys.argv[1]; s = open(p).read()
s = s.replace("`ifndef SYNTHESIS", "`ifdef RAU_CTX_CHK")
a = "`define CCV_RST rst_r02h\n"
assert s.count(a) == 1
s = s.replace(a, a + "`ifdef VERILATOR\n`define RAU_CTX_CHK\n`elsif RAU_CTX_FV\n`define RAU_CTX_CHK\n`endif\n")
s = s.replace("\n`undef CCV_CLK\n", "\n`undef RAU_CTX_CHK\n`undef CCV_CLK\n")
# each check that reads a checks-only net goes inside its guard
import re
for name in ("pbq_one_min", "ifm_same", "pick_fresh", "fb_live"):
    m = re.search(r"\n`endif\n((?:  //[^\n]*\n)*  `CCV_ASSERT\(%s,[^\n]*\n)" % name, s)
    assert m, name
    s = s[:m.start()] + "\n" + m.group(1) + "`endif\n" + s[m.end():]
# step 125 (CG-1's form): the c1 slot captures in a reset-or-write block of
# their own, the copies beside them in another; fb_live's count under a named enable
a = """  always_ff @(posedge rau_core_clk) begin
    fbrd_q_ca02h <= fbr_q_ca02h;
    if (rst_r02h) begin"""
assert s.count(a) == 1
s = s.replace(a, """  always_ff @(posedge rau_core_clk) begin
    fbrd_q_ca02h <= fbr_q_ca02h;
    c1rw_q_ca02h <= fbrw_q_ca02h; c1rt_q_ca02h <= fbrt_q_ca02h;
  end
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin""")
a = """      c1pbq_q_ca02h <= s1on_ca01h & pbq_ca02h;
    end
    c1rw_q_ca02h <= fbrw_q_ca02h; c1rt_q_ca02h <= fbrt_q_ca02h;
  end"""
assert s.count(a) == 1
s = s.replace(a, """      c1pbq_q_ca02h <= s1on_ca01h & pbq_ca02h;
    end
  end""")
a = """    if (rst_r02h | !fbwt_ca02h) fbl_q_ca02h <= '0;
    else if (fbl_q_ca02h != '1) fbl_q_ca02h <= fbl_q_ca02h + 16'd1;"""
assert s.count(a) == 1
s = s.replace(a, """    if (rst_r02h) fbl_q_ca02h <= '0;
    else if (fbl_en_ca02h) fbl_q_ca02h <= {16{fbwt_ca02h}} & (fbl_q_ca02h + 16'd1);""")
a = "  logic [15:0] fbl_q_ca02h;\n"
assert s.count(a) == 1
s = s.replace(a, a + "  logic fbl_en_ca02h;   // counting, or to clear\n  assign fbl_en_ca02h = !fbwt_ca02h | (fbl_q_ca02h != '1);\n")
# step 127 (CG-2, CG-3): a ready bit changes only with its context's row
# (lv and jn are set under the row's events alone), so rdy_q[c] loads with
# row_en[c] in the row's clock gate; rdy_in_row checks it every cycle
a = """  assign rdy_en_ca02h = (eaov_s_ca02h & ((eaop_s_ca02h[0] ^ eaop_s_ca02h[1]) |
                                       ((eaop_s_ca02h == 2'd0) & (|(ao1h_ca02h & qspk_ca02h))))) |
                      ekev_q_ca02h | etyv_q_ca02h | etrv_q_ca02h | aev_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) rdy_q_ca02h <= '0;
    else if (rdy_en_ca02h) rdy_q_ca02h <= rdy_v_ca02h;
  end
"""
assert s.count(a) == 1
s = s.replace(a, """  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) rdy_q_ca02h <= '0;
    else for (int c = 0; c < NW; c++) if (row_en_ca02h[c]) rdy_q_ca02h[c] <= rdy_v_ca02h[c];
  end
`ifdef RAU_CTX_CHK
  `CCV_ASSERT(rdy_in_row, rst_r02h || ((rdy_v_ca02h ^ rdy_q_ca02h) & ~row_en_ca02h) == '0)
`endif
""")
a = "  logic rdy_en_ca02h;\n"
assert s.count(a) == 1
s = s.replace(a, "")
# step 128 (CG-4): ct1 and cpl, read only while live, join their row's
# main gate (a reset of 0 is harmless; it makes the enables one)
a = """    always_ff @(posedge rau_core_clk) begin   // read only while live
      if (row_en_ca02h[c]) begin
        ct1_q_ca02h[c] <= ct1_v_ca02h[c];
        cpl_q_ca02h[c] <= cpl_v_ca02h[c];
      end
    end
"""
assert s.count(a) == 1
s = s.replace(a, "")
a = "        cd0_q_ca02h[c]  <= 1'b0;\n"
assert s.count(a) == 1
s = s.replace(a, a + "        ct1_q_ca02h[c]  <= '0;\n        cpl_q_ca02h[c]  <= '0;\n")
a = "        cd0_q_ca02h[c]  <= cd0_v_ca02h[c];\n"
assert s.count(a) == 1
s = s.replace(a, a + "        ct1_q_ca02h[c]  <= ct1_v_ca02h[c];   // read only while live\n        cpl_q_ca02h[c]  <= cpl_v_ca02h[c];\n")
# step 128 (CG-1, CG-4): the picks' ids load while any context is live: a
# pick names a live context, so none happens with none live (ifi_in_live)
a = """  always_ff @(posedge rau_core_clk) begin
    ifi_q_ca02h[0] <= dmid_ca02h;
    ifi_q_ca02h[1] <= enc32(32'(fpk1_ca02h));
    ifi_q_ca02h[2] <= enc32(32'(apk1_ca02h));
    ifi_q_ca02h[3] <= idpk_ca02h;
    ifi_q_ca02h[4] <= enc32(32'(bw1_ca02h));
    ifi_q_ca02h[5] <= enc32(32'(d0w1_ca02h));
  end
"""
assert s.count(a) == 1
s = s.replace(a, """  logic ifi_en_ca02h;   // any context live: a pick names a live one
  assign ifi_en_ca02h = |live_dv_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (ifi_en_ca02h) begin
      ifi_q_ca02h[0] <= dmid_ca02h;
      ifi_q_ca02h[1] <= enc32(32'(fpk1_ca02h));
      ifi_q_ca02h[2] <= enc32(32'(apk1_ca02h));
      ifi_q_ca02h[3] <= idpk_ca02h;
      ifi_q_ca02h[4] <= enc32(32'(bw1_ca02h));
      ifi_q_ca02h[5] <= enc32(32'(d0w1_ca02h));
    end
  end
`ifdef RAU_CTX_CHK
  `CCV_ASSERT(ifi_in_live, rst_r02h || ifi_en_ca02h ||
              !(|{mgr_ca02h, bfnd_ca02h, hpkd_ca02h, actx_ca02h, afr_ca02h, dmd_ca02h}))
`endif
""")
# step 130 (CG-4): the d1 trio's slot and place, read only under emgd_s
# (|d1oh_q), load under d1oh's gate: they load in the cycle d1oh does.
a = """    if (d1oh_en_ca02h) d1oh_q_ca02h <= hpk_q_ca02h & ~qsq0_ca02h;
    mgb_q_ca02h  <= mgb_ca02h;
    d1t_q_ca02h  <= eaot_s_ca02h;
    d1p_q_ca02h  <= oscpl_ca02h;
"""
assert s.count(a) == 1
s = s.replace(a, """    if (d1oh_en_ca02h) begin
      d1oh_q_ca02h <= hpk_q_ca02h & ~qsq0_ca02h;
      d1t_q_ca02h  <= eaot_s_ca02h;
      d1p_q_ca02h  <= oscpl_ca02h;
    end
    mgb_q_ca02h  <= mgb_ca02h;
""")
# step 130 (CG-4): the fallback read's stage-1 copies change only when
# what they copy does: an exact enable, from the module's own flops.
a = """  always_ff @(posedge rau_core_clk) begin
    fbrd_q_ca02h <= fbr_q_ca02h;
    c1rw_q_ca02h <= fbrw_q_ca02h; c1rt_q_ca02h <= fbrt_q_ca02h;
  end
"""
assert s.count(a) == 1
s = s.replace(a, """  logic c1rc_en_ca02h;   // a copy differs from its source
  assign c1rc_en_ca02h = (fbrd_q_ca02h ^ fbr_q_ca02h) | (c1rw_q_ca02h != fbrw_q_ca02h) |
                         (c1rt_q_ca02h != fbrt_q_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (c1rc_en_ca02h) begin
      fbrd_q_ca02h <= fbr_q_ca02h;
      c1rw_q_ca02h <= fbrw_q_ca02h; c1rt_q_ca02h <= fbrt_q_ca02h;
    end
  end
""")
# step 131 (NGD-7): a register that drives an output and reaches a flop
# deeper than 25 less the output's budget gets a copy for the output, each
# (* keep *): clive (live_dv), fsel, cslot (ccta).
def rp(a, b):
    global s
    assert s.count(a) == 1, a
    s = s.replace(a, b)
rp("  logic [NW-1:0] live_dv_ca02h ;\n",
   "  (* keep *) logic [NW-1:0] live_dv_ca02h ;\n  (* keep *) logic [NW-1:0] clive_q_ca02h;   // clive's copy (NGD-7)\n")
rp("        live_dv_ca02h[c] <= live_ca02h[c];\n",
   "        live_dv_ca02h[c] <= live_ca02h[c];\n        clive_q_ca02h[c] <= live_ca02h[c];\n")
rp("  assign clive_ca02h = live_dv_ca02h;", "  assign clive_ca02h = clive_q_ca02h;")
rp("  logic [NG-1:0]  fsel_q_ca02h;\n",
   "  (* keep *) logic [NG-1:0]  fsel_q_ca02h;\n  (* keep *) logic [NG-1:0]  fselo_q_ca02h;   // fsel's copy (NGD-7)\n")
rp("""    if (rst_r02h) fsel_q_ca02h <= '0;
    else if (fl_en_ca02h) fsel_q_ca02h <= fseln_ca02h;
""", """    if (rst_r02h) begin fsel_q_ca02h <= '0; fselo_q_ca02h <= '0; end
    else if (fl_en_ca02h) begin fsel_q_ca02h <= fseln_ca02h; fselo_q_ca02h <= fseln_ca02h; end
""")
rp("  assign fsel_ca02h  = fsel_v_ca02h;", "  assign fsel_ca02h  = fselo_q_ca02h;")
rp("  logic [WSL-1:0]  ccta_q_ca02h [NW];",
   "  (* keep *) logic [WSL-1:0]  ccta_q_ca02h [NW];\n  (* keep *) logic [WSL-1:0]  ccto_q_ca02h [NW];   // cslot's copy (NGD-7)\n ")
rp("""        ccta_q_ca02h[c] <= ({WSL{adm_m_ca01h[c]}} & adm_s_ca01h) | ({WSL{!(adm_m_ca01h[c])}} & ccta_q_ca02h[c]);
""", """        ccta_q_ca02h[c] <= ({WSL{adm_m_ca01h[c]}} & adm_s_ca01h) | ({WSL{!(adm_m_ca01h[c])}} & ccta_q_ca02h[c]);
        ccto_q_ca02h[c] <= ({WSL{adm_m_ca01h[c]}} & adm_s_ca01h) | ({WSL{!(adm_m_ca01h[c])}} & ccto_q_ca02h[c]);
""")
rp("      cslot_ca02h[c * WSL +: WSL] = ccta_q_ca02h[c];", "      cslot_ca02h[c * WSL +: WSL] = ccto_q_ca02h[c];")
rp("\n`undef RAU_CTX_IN_CHK\nendmodule\n", """
`ifdef RAU_CTX_CHK
  // each output's copy holds its register's value (NGD-7)
  for (genvar c = 0; c < NW; c++) begin : g_cpy
    `CCV_ASSERT(cslot_copy, rst_r02h || ccto_q_ca02h[c] == ccta_q_ca02h[c])
  end
  `CCV_ASSERT(clive_copy, rst_r02h || clive_q_ca02h == live_dv_ca02h)
  `CCV_ASSERT(fsel_copy, rst_r02h || fselo_q_ca02h == fsel_q_ca02h)
`endif
`undef RAU_CTX_IN_CHK
endmodule
""")
# step 132 (NGD-7): sfv and sfs each from a kept register. sfv's copy loads
# beside esyv and esyo; sfs is read only with sfv (rau_admit's sfsc), when
# the grant is the free's (esk[2]), so it is essf's kept copy.
rp("  logic [1:0]      esyo_q_ca02h;\n",
   "  (* keep *) logic [1:0]      esyo_q_ca02h;\n  (* keep *) logic            sfvo_q_ca02h;   // sfv's copy (NGD-7)\n")
rp("    esyo_q_ca02h <= sy_op_ca02h;\n",
   "    esyo_q_ca02h <= sy_op_ca02h;\n    sfvo_q_ca02h <= !rst_r02h & sy_w_ca02h & (sy_op_ca02h == 2'd0);\n")
rp("  logic [WSL-1:0] esdm_q_ca02h, esac_q_ca02h, essf_q_ca02h, esad_q_ca02h;\n",
   "  logic [WSL-1:0] esdm_q_ca02h, esac_q_ca02h, esad_q_ca02h;\n  (* keep *) logic [WSL-1:0] essf_q_ca02h;\n  (* keep *) logic [WSL-1:0] essfo_q_ca02h;   // sfs's copy (NGD-7)\n")
rp("      essf_q_ca02h <= WSL'(enc32(32'(sfs1x_ca02h)));\n",
   "      essf_q_ca02h <= WSL'(enc32(32'(sfs1x_ca02h)));\n      essfo_q_ca02h <= WSL'(enc32(32'(sfs1x_ca02h)));\n")
rp("  assign sfv_ca02h   = esyv_q_ca02h & (esyo_q_ca02h == 2'd0);", "  assign sfv_ca02h   = sfvo_q_ca02h;")
rp("  assign sfs_ca02h   = esys_q_ca02h;", "  assign sfs_ca02h   = essfo_q_ca02h;   // read only with sfv")
rp("  `CCV_ASSERT(fsel_copy, rst_r02h || fselo_q_ca02h == fsel_q_ca02h)\n",
   "  `CCV_ASSERT(fsel_copy, rst_r02h || fselo_q_ca02h == fsel_q_ca02h)\n"
   "  `CCV_ASSERT(sfv_copy, rst_r02h || sfvo_q_ca02h == (esyv_q_ca02h & (esyo_q_ca02h == 2'd0)))\n"
   "  `CCV_ASSERT(sfs_copy, rst_r02h || !sfvo_q_ca02h || (esk_q_ca02h == 4'b0100 && essfo_q_ca02h == esys_q_ca02h))\n")
# step 133 (NGD-7; WA re:WI-81 (a)): rf from one kept flop, its next value
# from its sources' next values under their enables: a free alone (eaov
# with no act nor pick next cycle), or the kill's end naming a live row.
# rf_copy holds it to rf's own expression every cycle; the mutant
# CCV_MUT_RF_COPY (a free alone, less the next pick) must fail it. The kill
# term's live rows never bind in the bench: frees and activates skip a row
# in the kill (~kin), so a row in the mask is live at the end.
rp("  assign rf_ca02h    = (eaov_s_ca02h & (eaop_s_ca02h == 2'd0)) | (|hke_ca02h);   // D:now",
   """  logic rf_x_ca02h;   // rf's own expression, which rfo_q copies
  assign rf_x_ca02h  = (eaov_s_ca02h & (eaop_s_ca02h == 2'd0)) | (|hke_ca02h);
  // Each next value is reduced to "any bit" before the enable's choice, so
  // rf's copy shares no mux with hac_q, hpk_q or km_q: a shared mux hides
  // their enables from synthesis (CG-4, 96 flops at step 133's measure).
  logic [NW-1:0] rflv_n_ca02h;   // live rows' next value
  logic rfhac_a_ca02h, rfhpk_a_ca02h, rfkm_a_ca02h;   // any bit of each next value
  assign rflv_n_ca02h  = (dvr_en_ca02h & live_ca02h) | (~dvr_en_ca02h & live_dv_ca02h);
  assign rfhac_a_ca02h = !dmd_ca02h & (hac_en_ca02h ? (|actx1_ca02h) : (|hac_q_ca02h));
`ifdef CCV_MUT_RF_COPY   // run-rtl.sh's mutant: a free alone, less the next pick
  assign rfhpk_a_ca02h = 1'b0;
`else
  assign rfhpk_a_ca02h = hpk_en_ca02h ? (|pick_ca02h) : (|hpk_q_ca02h);
`endif
  assign rfkm_a_ca02h  = km_en_ca02h ? (|(kmask_c_ca01h & rflv_n_ca02h)) : (|(km_q_ca02h & rflv_n_ca02h));
  (* keep *) logic rfo_q_ca02h;   // rf's copy (NGD-7)
  always_ff @(posedge rau_core_clk) begin
    rfo_q_ca02h <= !rst_r02h & (((afr_ca02h | act_ca02h | hpkd_ca02h) & !rfhac_a_ca02h & !rfhpk_a_ca02h) |
                                (kendl_ca01h & rfkm_a_ca02h));
  end
  assign rf_ca02h    = rfo_q_ca02h;   // D:now""")
rp("  `CCV_ASSERT(fsel_copy, rst_r02h || fselo_q_ca02h == fsel_q_ca02h)\n",
   "  `CCV_ASSERT(fsel_copy, rst_r02h || fselo_q_ca02h == fsel_q_ca02h)\n"
   "  `CCV_ASSERT(rf_copy, rst_r02h || rfo_q_ca02h == rf_x_ca02h)\n")
# step 135: ct1 and cpl as load-or-keep terms under row_en. Read through
# ct1_v/cpl_v's mux chain, whose leaf is the register itself, synthesis drew
# each its own exact enable: per row a gate of 2 (ct1) and of 5 (cpl), 224
# flops outside a gate of 8 at step 134's unit measure (CG-4). The and-or
# leaves row_en the only enable; tcp_form holds the terms to ct1_v/cpl_v.
rp("  // ======== the rows load their V when an event names them ===================\n",
   """  // ======== the rows load their V when an event names them ===================
  // ct1 and cpl load or keep as and-or terms, so they stay under row_en (CG-4)
  logic [NW-1:0] t1ld_ca02h, t1kp_ca02h, plld_ca02h, plkp_ca02h;
`ifdef CCV_MUT_TCP_FORM   // run-rtl.sh's mutant: ct1 never loads
  assign t1ld_ca02h = '0;
`else
  assign t1ld_ca02h = hpk_ca02h & ~(hke_ca02h | had_ca02h);
`endif
  assign t1kp_ca02h = ~(hfrf_ca02h | hpk_ca02h | hke_ca02h | had_ca02h);
  assign plld_ca02h = hbd_ca02h & ~(hke_ca02h | had_ca02h);
  assign plkp_ca02h = ~(hfrf_ca02h | hbd_ca02h | hke_ca02h | had_ca02h);
""")
rp("        ct1_q_ca02h[c]  <= ct1_v_ca02h[c];   // read only while live\n        cpl_q_ca02h[c]  <= cpl_v_ca02h[c];\n",
   "        ct1_q_ca02h[c]  <= ({WT1{t1ld_ca02h[c]}} & eaot_s_ca02h) | ({WT1{t1kp_ca02h[c]}} & ct1_q_ca02h[c]);   // read only while live\n"
   "        cpl_q_ca02h[c]  <= ({WPL{plld_ca02h[c]}} & ebdp_q_ca02h) | ({WPL{plkp_ca02h[c]}} & cpl_q_ca02h[c]);\n")
rp("  `CCV_ASSERT(rf_copy, rst_r02h || rfo_q_ca02h == rf_x_ca02h)\n",
   "  `CCV_ASSERT(rf_copy, rst_r02h || rfo_q_ca02h == rf_x_ca02h)\n"
   "  for (genvar c = 0; c < NW; c++) begin : g_tcp\n"
   "    `CCV_ASSERT(tcp_form, rst_r02h || !row_en_ca02h[c] ||\n"
   "      (((({WT1{t1ld_ca02h[c]}} & eaot_s_ca02h) | ({WT1{t1kp_ca02h[c]}} & ct1_q_ca02h[c])) == ct1_v_ca02h[c]) &&\n"
   "       ((({WPL{plld_ca02h[c]}} & ebdp_q_ca02h) | ({WPL{plkp_ca02h[c]}} & cpl_q_ca02h[c])) == cpl_v_ca02h[c])))\n"
   "  end\n")
# step 136 (CG-2): shallow enables. Each enable below is widened to a superset
# read from flops only, a cone within 8 NGD: a register loads its unchanged
# value when the superset holds and the exact condition does not.
#  - c1q/c1p/c1o: |mmin(x) is within |x, x within the pick sets' _dv flops
#  - hbd, lpl: |low32(cbpx) is within |cbp_v_dv
#  - dclr: dclr_n is zero unless a kill end or a free (hfrf within hfr_q)
#  - the slot rows, sag, sfc, eqb copies: a free event (eaop_s 0) is within
#    eaov_q with no pick (eaop_s's hacm OR was the deep term)
#  - pl, counter 8, cnz: eaov_q in place of eaop_s's decode
rp("  assign c1m_en_ca02h = (|mq_ca02h) | (|mp_ca02h) | (|mo_ca02h) | (|c1q_q_ca02h) | (|c1p_q_ca02h) | (|c1o_q_ca02h);\n",
   "  assign c1m_en_ca02h = (|eqb_dv_ca02h) | (|epb_dv_ca02h) | (PROV & (|eob_dv_ca02h)) |\n"
   "                        (|c1q_q_ca02h) | (|c1p_q_ca02h) | (|c1o_q_ca02h);   // step 136: within 8 NGD\n")
rp("  assign hbd_en_ca02h = (|bw1_ca02h) | (|hbd_q_ca02h);\n", "")
rp("  logic [NW-1:0] cbp_v_dv_ca02h ;\n",
   "  logic [NW-1:0] cbp_v_dv_ca02h ;\n"
   "  assign hbd_en_ca02h = (|cbp_v_dv_ca02h) | (|hbd_q_ca02h);   // step 136\n")
rp("  assign lpl_en_ca02h = (|bw1_ca02h) | (|lpl_q_ca02h);\n",
   "  assign lpl_en_ca02h = (|cbp_v_dv_ca02h) | (|lpl_q_ca02h);   // step 136\n")
rp("  assign dclr_en_ca02h = |(dclr_n_ca02h ^ dclr_q_ca02h);\n",
   "  assign dclr_en_ca02h = ekev_q_ca02h | (|hfr_q_ca02h) | (|dclr_q_ca02h);   // step 136\n")
rp("  assign sl_en_ca02h = (eaov_s_ca02h & (eaop_s_ca02h == 2'd0)) | ekev_q_ca02h |",
   "  assign sl_en_ca02h = eafr_ca02h | ekev_q_ca02h |")
rp("  assign slr_en_ca02h = (eaov_s_ca02h & (eaop_s_ca02h == 2'd0)) | ekev_q_ca02h |",
   "  assign slr_en_ca02h = eafr_ca02h | ekev_q_ca02h |")
rp("  assign sa_en_ca02h = (|sgn_ca02h) | (eaov_s_ca02h & (eaop_s_ca02h == 2'd0)) | ekev_q_ca02h;\n",
   "  assign sa_en_ca02h = (|sgn_ca02h) | eafr_ca02h | ekev_q_ca02h;\n")
rp("  assign pl_en_ca02h = edmv_q_ca02h | (eaov_s_ca02h & (eaop_s_ca02h != 2'd1)) | ebdv_q_ca02h | drf_ca02h |",
   "  assign pl_en_ca02h = edmv_q_ca02h | eaov_q_ca02h | ebdv_q_ca02h | drf_ca02h |")
rp("  logic [NW-1:0] ao1h_ca02h;\n",
   "  logic eafr_ca02h;   // step 136: within a free event (eaop_s 0), from flops\n"
   "  assign eafr_ca02h = eaov_q_ca02h & !(|hpk_q_ca02h);\n"
   "  `CCV_ASSERT(eafr_cover, rst_r02h || !(eaov_s_ca02h && eaop_s_ca02h == 2'd0) || eafr_ca02h)\n"
   "  logic [NW-1:0] ao1h_ca02h;\n")
rp("    for (int i = 0; i < NCN; i++) cz_en_ca02h |= (cinc_ca02h[i] != '0) | (cclr_ca02h[i] & cnz_q_ca02h[i]);\n",
   "    for (int i = 0; i < NCN; i++) cz_en_ca02h |= ((i == 8) ? eaov_q_ca02h : (cinc_ca02h[i] != '0)) | (cclr_ca02h[i] & cnz_q_ca02h[i]);   // step 136\n")
rp("    assign cn_en_ca02h = (cclr_ca02h[i] & cnz_q_ca02h[i]) | (cinc_ca02h[i] != '0);\n",
   "    assign cn_en_ca02h = (cclr_ca02h[i] & cnz_q_ca02h[i]) | ((i == 8) ? eaov_q_ca02h : (cinc_ca02h[i] != '0));   // step 136\n")
# step 137 (CG-2, CG-3): more flop-only enables.
#  - dclr: a kill end clears only with ekem or a nonzero mask (step 136's
#    wider ekev_q cost CG-3)
#  - the eqb copy: |row_en is within the h* flops' and the event valids' OR
#  - sag_v_dv: sag_v is sag_q unless a free or kill end retires a slot
#    (sagv_cover), so it loads on those or when sag_q differs from the copy
#  - the exit ages: cxs is within hts_q
rp("  assign dclr_en_ca02h = ekev_q_ca02h | (|hfr_q_ca02h) | (|dclr_q_ca02h);   // step 136\n",
   "  assign dclr_en_ca02h = (ekev_q_ca02h & (ekem_q_ca02h | (|km_q_ca02h))) | (|hfr_q_ca02h) | (|dclr_q_ca02h);   // step 137\n")
rp("  assign eqbdv_en_ca02h = rst_r02h | (|row_en_ca02h) | sl_en_ca02h | aev_q_ca02h;\n",
   "  logic rowany_ca02h;   // step 137: within |row_en, from flops\n"
   "  assign rowany_ca02h = (|hdm_q_ca02h) | (|hfr_q_ca02h) | (|hac_q_ca02h) | (|hpk_q_ca02h) | (|hbd_q_ca02h) |\n"
   "                        (|hd0_q_ca02h) | (|htd_q_ca02h) | (|hts_q_ca02h) | (|htm_q_ca02h) | (|hty_q_ca02h) |\n"
   "                        (|htr_q_ca02h) | ekdv_q_ca02h | ekev_q_ca02h | aev_q_ca02h;\n"
   "  `CCV_ASSERT(rowany_cover, rst_r02h || !(|row_en_ca02h) || rowany_ca02h)\n"
   "  assign eqbdv_en_ca02h = rst_r02h | rowany_ca02h | sl_en_ca02h;\n")
rp("    for (int k = 0; k < NS; k++) sag_vdv_en_ca02h |= sag_v_ca02h[k] != sag_v_dv_ca02h[k];\n",
   "    sag_vdv_en_ca02h = eafr_ca02h | ekev_q_ca02h;   // step 137\n"
   "    for (int k = 0; k < NS; k++) sag_vdv_en_ca02h |= sag_q_ca02h[k] != sag_v_dv_ca02h[k];\n")
rp("    if (sag_vdv_en_ca02h) for (int k = 0; k < NS; k++) sag_v_dv_ca02h[k] <= sag_v_ca02h[k];\n  end\n",
   "    if (sag_vdv_en_ca02h) for (int k = 0; k < NS; k++) sag_v_dv_ca02h[k] <= sag_v_ca02h[k];\n  end\n"
   "  `CCV_ASSERT(sagv_cover, rst_r02h || !((|rtf_ca02h) || (|rtk_ca02h)) || eafr_ca02h || ekev_q_ca02h)\n")
rp("      for (int i = 0; i < 4; i++) xn_ca02h[i] = cxs_ca02h[4 * g + i] | (cxa_q_ca02h[4 * g + i] != 2'(DRR));\n",
   "      for (int i = 0; i < 4; i++) xn_ca02h[i] = hts_q_ca02h[4 * g + i] | (cxa_q_ca02h[4 * g + i] != 2'(DRR));   // step 137: cxs within hts_q\n")
# step 138 (CG-3): the h* pulse registers' enables held a credit bit that is
# up nearly every cycle (aocr, mig3, syl), so each gate opened ~100% of
# cycles, idle included. Each now opens only when its source set is
# nonempty, read from flops (CG-2): free-pending, activate-pending, the
# stage-1 candidates, bind or dir-0 pending, the sync-free slots; *_cover
# holds each to its exact load.
rp("  assign hfr_en_ca02h = aocr_q_ca02h[0] | (|hfr_q_ca02h);\n", "")
rp("  assign hac_en_ca02h = aocr_q_ca02h[0] | (|hac_q_ca02h);\n", "")
rp("  assign hpk_en_ca02h = aocr_q_ca02h[0] | (|hpk_q_ca02h);\n", "")
rp("  assign hd0_en_ca02h = mig3_ca02h | (|hd0_q_ca02h);\n", "")
rp("  assign sfq_en_ca02h = syl_ca02h | (|sfq_q_ca02h);\n",
   "  // step 138: the h* and sfq enables, each from its source set's flops\n"
   "  assign hfr_en_ca02h = (aocr_q_ca02h[0] & (|cfp_v_dv_ca02h)) | (|hfr_q_ca02h);\n"
   "  assign hac_en_ca02h = (aocr_q_ca02h[0] & (|cap_v_dv_ca02h)) | (|hac_q_ca02h);\n"
   "  assign hpk_en_ca02h = (|c1q_q_ca02h) | (|c1p_q_ca02h) | (|c1o_q_ca02h) | c1r_q_ca02h | (|hpk_q_ca02h);\n"
   "  assign hd0_en_ca02h = (mig3_ca02h & ((|cbp_v_dv_ca02h) | (|cd0_v_dv_ca02h))) | (|hd0_q_ca02h);\n"
   "  assign sfq_en_ca02h = (syl_ca02h & (|sfc_dv_ca02h)) | (|sfq_q_ca02h);\n"
   "  `CCV_ASSERT(hfr_cover, rst_r02h || hfr_en_ca02h || fr1_ca02h == hfr_q_ca02h)\n"
   "  `CCV_ASSERT(hac_cover, rst_r02h || hac_en_ca02h || actx1_ca02h == hac_q_ca02h)\n"
   "  `CCV_ASSERT(hpk_cover, rst_r02h || hpk_en_ca02h || pick_ca02h == hpk_q_ca02h)\n"
   "  `CCV_ASSERT(sfq_cover, rst_r02h || sfq_en_ca02h || ({NS{syfr_ca02h}} & sfs1x_ca02h) == sfq_q_ca02h)\n")
# step 139 (CG-2): eqb_dv's enable was 8.5 NGD, its rowany term an OR over
# eleven 32-bit h* vectors. Each h* register holds its last load (the
# *_cover assertions), so three of them have a one-bit flop already:
# eaov_q (== |(fr1 | act1 | pick)) stands for hfr and hpk, and hacd_q
# (== dmd) for hdm. rowany stays a superset of every row's load
# (rowany_cover).
rp("  assign rowany_ca02h = (|hdm_q_ca02h) | (|hfr_q_ca02h) | (|hac_q_ca02h) | (|hpk_q_ca02h) | (|hbd_q_ca02h) |\n",
   "  assign rowany_ca02h = hacd_q_ca02h | eaov_q_ca02h | (|hac_q_ca02h) | (|hbd_q_ca02h) |   // step 139\n")
# and eafr's |hpk_q (32 bits) becomes hpka_q, one flop in hpk's gate
# loaded with hpkd (pick == {NW{hpkd}} & cand); hpka_exact holds it to
# |hpk_q.
rp("    if (hpk_en_ca02h) hpk_q_ca02h <= pick_ca02h;\n",
   "    if (hpk_en_ca02h) hpk_q_ca02h <= pick_ca02h;\n"
   "    if (hpk_en_ca02h) hpka_q_ca02h <= hpkd_ca02h;   // step 139\n")
rp("  assign eafr_ca02h = eaov_q_ca02h & !(|hpk_q_ca02h);\n",
   "  assign eafr_ca02h = eaov_q_ca02h & !hpka_q_ca02h;   // step 139\n"
   "  `CCV_ASSERT(hpka_exact, rst_r02h || hpka_q_ca02h == (|hpk_q_ca02h))\n")
rp("  logic [NW-1:0]  pick_ca02h;\n",
   "  logic [NW-1:0]  pick_ca02h;\n"
   "  logic           hpka_q_ca02h;   // step 139: |hpk_q, one flop\n")
# The OR was still 8.1 NGD: rowany's ~260 inputs. Each h* vector but hty
# gets a one-bit flop in its own gate, loaded with a scalar that is a
# superset of its next value's OR (a one-hot decode or a vector masked by
# one condition), so rowany reads 44 inputs and stays a superset
# (rowany_cover).
blk = "  // step 139: the h* vectors' one-bit supersets, each in its vector's gate\n  always_ff @(posedge rau_core_clk) begin\n"
for (v, sc) in [("hac", "aocr_q_ca02h[0] & syl_ca02h & !wfr0_ca02h & !wsf_ca02h"),
                ("hbd", "bfnd_ca02h"),
                ("hd0", "!d1v_ca02h & mig3_ca02h"),
                ("htd", "tdr_ca02h"),
                ("hts", "tst_ca02h & ex_ca01h"),
                ("htm", "mdc_ca01h & !ue_ca01h & !dead_ca01h"),
                ("htr", "mrc_ca01h & !dead_ca01h")]:
    blk += "    if (%s_en_ca02h) %sa_q_ca02h <= %s;\n" % (v, v, sc)
    rp("  logic           hpka_q_ca02h;   // step 139: |hpk_q, one flop\n",
       "  logic           hpka_q_ca02h;   // step 139: |hpk_q, one flop\n"
       "  logic           %sa_q_ca02h;   // step 139: a superset of |%s_q\n" % (v, v))
blk += "  end\n"
a = "  assign actx1_ca02h = {NW{aocr_q_ca02h[0] & syl_ca02h & !wfr0_ca02h & !wsf_ca02h}} & apk1_ca02h & ~kin_ca02h;\n"
rp(a, a + blk)
rp("  assign rowany_ca02h = hacd_q_ca02h | eaov_q_ca02h | (|hac_q_ca02h) | (|hbd_q_ca02h) |   // step 139\n"
   "                        (|hd0_q_ca02h) | (|htd_q_ca02h) | (|hts_q_ca02h) | (|htm_q_ca02h) | (|hty_q_ca02h) |\n"
   "                        (|htr_q_ca02h) | ekdv_q_ca02h | ekev_q_ca02h | aev_q_ca02h;\n",
   "  assign rowany_ca02h = hacd_q_ca02h | eaov_q_ca02h | haca_q_ca02h | hbda_q_ca02h | hd0a_q_ca02h |   // step 139\n"
   "                        htda_q_ca02h | htsa_q_ca02h | htma_q_ca02h | htra_q_ca02h | (|hty_q_ca02h) |\n"
   "                        ekdv_q_ca02h | ekev_q_ca02h | aev_q_ca02h;\n")
# step 140 (CG-2): sen's enable was |(sen_v ^ sen_q), 16.1 NGD (ord's cone).
# sen settles a cycle after ord stops moving, and ord moves only when a
# flop it reads changed at the last edge: a row's rdy or isq copy, ifk
# (ekev_q with km_q), the in-flight pick (ifv_q[3], ifi_q[3]) or bu_q[1].
# sench_q records that edge; the enable is sench_q or the terms that
# matter while they are up. sen_cover holds it to the exact load.
rp("  assign sen_en_ca02h = |(sen_v_ca02h ^ sen_q_ca02h);\n",
   "  logic sench_q_ca02h;   // step 140: a flop ord reads was loaded at the last edge\n"
   "  always_ff @(posedge rau_core_clk)\n"
   "    sench_q_ca02h <= rst_r02h | (|(dvr_en_ca02h & ((rdy_v_ca02h ^ rdy_v_dv_ca02h) | (isq_ca02h ^ isq_dv_ca02h)))) | ekev_q_ca02h | ifv_q_ca02h[3] | (bu_ca01h[1] ^ bu_q_ca02h[1]);\n"
   "  assign sen_en_ca02h = sench_q_ca02h | ekev_q_ca02h | ifv_q_ca02h[3];\n"
   "  `CCV_ASSERT(sen_cover, rst_r02h || sen_en_ca02h || sen_v_ca02h == sen_q_ca02h)\n")
# step 141 (CG-2): fbwv and fbwh loaded only on fchg inside fb_en, and
# Yosys took fb_en & fchg as their gate (12.5 NGD: fchg reads ord). Under
# fb_en, fbwv's next is fq either way (fchg is 0 only with fq == fbwv), so
# it loads fq; fbwh keeps its hold in the data path (its old value where
# fchg is 0), so its gate is fb_en, from flops.
rp("        fbwv_q_ca02h <= fq_ca02h; fbwh_q_ca02h <= fwh_ca02h; fbc_q_ca02h <= '0;\n",
   "        fbc_q_ca02h <= '0;\n")
rp("    end else if (fb_en_ca02h) begin\n      if (fchg_ca02h) begin\n",
   "    end else if (fb_en_ca02h) begin\n"
   "      fbwv_q_ca02h <= fq_ca02h;   // step 141\n"
   "      fbwh_q_ca02h <= fbwh_q_ca02h ^ ({NW{fchg_ca02h}} & (fwh_ca02h ^ fbwh_q_ca02h));\n"
   "      if (fchg_ca02h) begin\n")
# step 142 (CG-2): counter 8's increment, eac, is decided this cycle
# (D:now); inc2 returns the counter itself at 0, so Yosys took eac into
# its gate (10.5 NGD). Counter 8 adds eac with the hold in the data path
# (a ^ (eac & !sat) & (a ^ (a + 1))); its gate stays eaov_q | clear.
rp("    assign sum_ca02h = inc2(cnt_q_ca02h[i], cinc_ca02h[i]);\n",
   "    if (i == 8) begin : g_c8   // step 142\n"
   "      logic [31:0] a1_ca02h;\n"
   "      assign a1_ca02h = cnt_q_ca02h[i] ^ pfx(cnt_q_ca02h[i]);\n"
   "      assign sum_ca02h = cnt_q_ca02h[i] ^ ({32{cinc_ca02h[i][0] & !(&cnt_q_ca02h[i])}} & (cnt_q_ca02h[i] ^ a1_ca02h));\n"
   "    end else begin : g_cx\n"
   "      assign sum_ca02h = inc2(cnt_q_ca02h[i], cinc_ca02h[i]);\n"
   "    end\n")
# step 143 (NGD-3, WA re:WI-89 (b)): stw_ca01h arrived at 9 and reached a
# flop 16.5 later through tst's kin[stw] select (a 32:1 mux) and then the
# slot decodes. The slot is now decoded first and ANDed with ~kin per bit
# (tsb); tst is the OR of tsb, and the per-slot loads (hts, tgo) take tsb
# with a short qualifier, so no slot decode follows the select.
rp("  logic          tst_ca02h;\n",
   "  logic          tst_ca02h;\n"
   "  logic [NW-1:0] tsb_ca02h;   // step 143: the start's slot, decoded, not killed\n"
   "  logic          tsq_ca01h, tgb_ca01h;\n")
rp("  assign tst_ca02h = stc_ca01h & !dead_ca01h & !ft_ca01h & !kin_ca02h[stw_ca01h];\n",
   "  assign tsb_ca02h = (NW'(1) << stw_ca01h) & ~kin_ca02h;\n"
   "  assign tsq_ca01h = stc_ca01h & !dead_ca01h & !ft_ca01h;\n"
   "  assign tst_ca02h = tsq_ca01h & (|tsb_ca02h);\n"
   "  assign tgb_ca01h = tsq_ca01h & !ex_ca01h & stl_ca01h;\n")
rp("hts_q_ca02h[c] <= tst_ca02h & ex_ca01h & (stw_ca01h == WW'(c));",
   "hts_q_ca02h[c] <= tsq_ca01h & ex_ca01h & tsb_ca02h[c];   // step 143")
rp("      tgo_q_ca02h <= ({NW{tgn_ca02h}} & (NW'(1) << stw_ca01h)) | ({NW{!tgn_ca02h}} & tgo_q_ca02h);",
   "      tgo_q_ca02h <= ({NW{tgb_ca01h}} & tsb_ca02h) | ({NW{!tgn_ca02h}} & tgo_q_ca02h);   // step 143")
# step 144 (CG-3, WA re:WI-89 (4)): counter 8 counted on eac, eaop == 3
# under eaov_q, whose bits read qsq0 (10.5 NGD), so its gate was eaov_q
# alone, open on every free as well. Now eaov_q & ((haca & !hacd) | hpka):
# eaop is nonzero only with hacm or hpk_q nonzero, and haca, hpka are their
# one-bit superset flops; c8_cover asserts it misses no count.
rp("    assign cn_en_ca02h = (cclr_ca02h[i] & cnz_q_ca02h[i]) | ((i == 8) ? eaov_q_ca02h : (cinc_ca02h[i] != '0));   // step 136\n",
   "    assign cn_en_ca02h = (cclr_ca02h[i] & cnz_q_ca02h[i]) |\n"
   "                         ((i == 8) ? (eaov_q_ca02h & ((haca_q_ca02h & !hacd_q_ca02h) | hpka_q_ca02h)) : (cinc_ca02h[i] != '0));   // step 144\n"
   "    if (i == 8) begin : g_c8c\n"
   "      `CCV_ASSERT(c8_cover, rst_r02h || !cinc_ca02h[i][0] || cn_en_ca02h)\n"
   "    end\n")
# step 145 (CG-3, WA re:WI-89 (5)): cnz was enabled on any increment or a
# clear of a nonzero counter (3%: it moves only when a counter leaves or
# reaches zero). Now only those: an increment of a zero counter, or a
# clear of a nonzero one; counter 8's increment by step 144's superset.
rp("    for (int i = 0; i < NCN; i++) cz_en_ca02h |= ((i == 8) ? eaov_q_ca02h : (cinc_ca02h[i] != '0)) | (cclr_ca02h[i] & cnz_q_ca02h[i]);   // step 136\n",
   "    for (int i = 0; i < NCN; i++)   // step 145\n"
   "      cz_en_ca02h |= (!cnz_q_ca02h[i] & ((i == 8) ? (eaov_q_ca02h & ((haca_q_ca02h & !hacd_q_ca02h) | hpka_q_ca02h)) : (cinc_ca02h[i] != '0))) |\n"
   "                     (cclr_ca02h[i] & cnz_q_ca02h[i]);\n")
rp("  always_ff @(posedge rau_core_clk) begin\n    if (o_rst_r02h) cnz_q_ca02h <= '0;\n",
   "  `CCV_ASSERT(cz_cover, o_rst_r02h || cz_en_ca02h || cnz_d_ca02h == cnz_q_ca02h)\n"
   "  always_ff @(posedge rau_core_clk) begin\n    if (o_rst_r02h) cnz_q_ca02h <= '0;\n")
# step 146 (CG-3, WA re:WI-89 (9)): the sync group split by source. The
# activate's fields (esac, ewac; 8 flops) are read only under the activate
# grant (esk[1]), which needs an activate pick (apk1 = cap_v_dv & ~imac),
# and cap_v_dv is cap_q (both load cap_v on row_en): so they load under
# sycr & |acs, the flopped set apk1 is drawn from (cap_v_dv, which is
# cap_q; with the free-pending too under CCV_MUT_AC_ON_FREE): 91-96% of
# those cycles change them in the cg scenarios. A pick outside acs cannot
# be made, so no assertion is needed.
rp("      esac_q_ca02h <= sac_ca02h;\n", "")
rp("      ewac_q_ca02h <= enc32(apk1_ca02h);\n", "")
rp("  assign esys_q_ca02h = ",
   "  logic syac_en_ca02h;   // step 146\n"
   "  assign syac_en_ca02h = sycr_q_ca02h[0] & (|acs_ca02h);\n"
   "  always_ff @(posedge rau_core_clk) begin\n"
   "    if (syac_en_ca02h) begin\n"
   "      esac_q_ca02h <= sac_ca02h;\n"
   "      ewac_q_ca02h <= enc32(apk1_ca02h);\n"
   "    end\n"
   "  end\n"
   "  assign esys_q_ca02h = ")
# step 147 (CG-3, WA re:WI-90: the dv rows first): a row's decision-view
# copies loaded under rst | row_en[c], so check-cg read them as their own
# 13-flop gate per row (46-75%), apart from the row's (reset, then
# row_en[c]). They now reset like the row, to the values V holds in reset
# (0, isf all ones; dvr_rst asserts it), and load on row_en[c]: one gate
# with the row, and copies equal to a row register merge with it.
import re as _re
_b = s.index("  for (genvar c = 0; c < NW; c++) begin : g_dvr\n")
_e = s.index("      end\n    end\n  end\n", _b)
_blk = s[_b:_e]
_ld = _re.findall(r"^\s+(\w+)\[c\] <= (\w+)\[c\];$", _blk, _re.M)
assert len(_ld) >= 14, _ld
_rst = "".join("        %s[c] <= %s;\n" % (d, "1'b1" if d == "isf_dv_ca02h" else "'0") for d, v in _ld)
_chk = " && ".join("%s[c] == %s" % (v, "1'b1" if d == "isf_dv_ca02h" else "'0") for d, v in _ld if not d.startswith("clive"))
_blk2 = _blk.replace("      if (dvr_en_ca02h[c]) begin\n",
                     "      if (rst_r02h) begin   // step 147: V's reset values\n" + _rst +
                     "      end else if (row_en_ca02h[c]) begin\n")
assert _blk2 != _blk
s = s[:_b] + _blk2 + s[_e:]
rp("  for (genvar c = 0; c < NW; c++) begin : g_dvr\n",
   "  for (genvar c = 0; c < NW; c++) begin : g_dvr\n"
   "    `CCV_ASSERT(dvr_rst, !rst_r02h || (" + _chk + "))\n")
# step 148 (CG-2/CG-3, WA re:WI-90 (13)(16)(17)): the slot rows, their
# dv copies and sag load on the per-slot retire condition from flops
# (rtfc: a slot's live members are all freeing this cycle, hfr_q in place
# of hfrf, so a superset of rtf), not on every free event (eafr).
rp("  logic [NS-1:0] hd0s_ca02h, hd1s_ca02h, hd2s_ca02h, rtf_ca02h, rtk_ca02h;\n",
   "  logic [NS-1:0] hd0s_ca02h, hd1s_ca02h, hd2s_ca02h, rtf_ca02h, rtk_ca02h;\n"
   "  logic [NS-1:0] rtfc_ca02h;   // step 148: rtf's superset, from flops\n"
   "  logic          rtfa_ca02h;\n")
rp("      rtf_ca02h[s]  = hd0s_ca02h[s] & !hd1s_ca02h[s];\n",
   "      rtf_ca02h[s]  = hd0s_ca02h[s] & !hd1s_ca02h[s];\n"
   "      rtfc_ca02h[s] = hd0s_ca02h[s] & !(|(memq_ca02h[s] & liveq_ca02h & ~hfr_q_ca02h));\n")
rp("  // ---- places and counts\n",
   "  assign rtfa_ca02h = |rtfc_ca02h;\n"
   "  `CCV_ASSERT(rtfc_cover, rst_r02h || (rtf_ca02h & ~rtfc_ca02h) == '0)\n"
   "  // ---- places and counts\n")
rp("    sag_vdv_en_ca02h = eafr_ca02h | ekev_q_ca02h;   // step 137\n",
   "    sag_vdv_en_ca02h = rtfa_ca02h | ekev_q_ca02h;   // step 148\n")
rp("  `CCV_ASSERT(sagv_cover, rst_r02h || !((|rtf_ca02h) || (|rtk_ca02h)) || eafr_ca02h || ekev_q_ca02h)\n",
   "  `CCV_ASSERT(sagv_cover, rst_r02h || !((|rtf_ca02h) || (|rtk_ca02h)) || rtfa_ca02h || ekev_q_ca02h)\n")
rp("  assign sl_en_ca02h = eafr_ca02h | ekev_q_ca02h |\n",
   "  assign sl_en_ca02h = rtfa_ca02h | ekev_q_ca02h |\n")
rp("  assign slr_en_ca02h = eafr_ca02h | ekev_q_ca02h |\n",
   "  assign slr_en_ca02h = rtfa_ca02h | ekev_q_ca02h |\n")
rp("  assign sa_en_ca02h = (|sgn_ca02h) | eafr_ca02h | ekev_q_ca02h;\n",
   "  assign sa_en_ca02h = (|sgn_ca02h) | rtfa_ca02h | ekev_q_ca02h;\n")
# step 149 (CG-2, WA re:WI-90 (13)(16)(17), the flopped flag): rtfc from
# flops is 13.3 NGD (a probe's synthesis), over CG-2's 8. hfr_q loads fr1,
# so the retire is known a cycle early: the slot of fr1 holds no other
# context that stays live (not freeing, killed or fr1 at this edge; a
# context leaves live only by hfrf or hke). rtfp_q, loaded with hfr_q
# under hfr_en, is then a superset of rtf a cycle on, and the slot rows'
# enable is that one flop.
rp("  logic          rtfa_ca02h;\n",
   "  logic          rtfa_ca02h;\n"
   "  logic [NS-1:0] rfs_ca02h, roth_ca02h;   // step 149: fr1's slot, a member staying live\n"
   "  logic          rtfp_v_ca02h, rtfp_q_ca02h;\n")
rp("  assign rtfa_ca02h = |rtfc_ca02h;\n",
   "  always_comb\n"
   "    for (int s = 0; s < NS; s++) begin\n"
   "      rfs_ca02h[s]  = |(memq_ca02h[s] & fr1_ca02h);\n"
   "      roth_ca02h[s] = |(memq_ca02h[s] & liveq_ca02h & ~hfrf_ca02h & ~hke_ca02h & ~fr1_ca02h);\n"
   "    end\n"
   "  assign rtfp_v_ca02h = |(rfs_ca02h & ~roth_ca02h);\n"
   "  always_ff @(posedge rau_core_clk) begin\n"
   "    if (hfr_en_ca02h) rtfp_q_ca02h <= rtfp_v_ca02h;\n"
   "  end\n"
   "`ifdef CCV_MUT_RTFP_LATE   // control: the flag a cycle late fires rtfp_cover\n"
   "  logic rtfp_l_ca02h;\n"
   "  always_ff @(posedge rau_core_clk) rtfp_l_ca02h <= rtfp_q_ca02h;\n"
   "  assign rtfa_ca02h = rtfp_l_ca02h;\n"
   "`else\n"
   "  assign rtfa_ca02h = rtfp_q_ca02h;\n"
   "`endif\n"
   "  `CCV_ASSERT(rtfp_cover, rst_r02h || !(|rtf_ca02h) || rtfa_ca02h)\n")
# step 150 (NGD-7): counter 8's register reaches its own flop 12.1 NGD
# away and drives ocnt (required at 12), so ocnt[8] reads a (* keep *)
# copy loaded with the same value under the same enable.
rp("    always_ff @(posedge rau_core_clk) begin\n"
   "      if (o_rst_r02h) cnt_q_ca02h[i] <= '0;\n"
   "      else if (cn_en_ca02h) cnt_q_ca02h[i] <= cclr_ca02h[i] ? 32'(cinc_ca02h[i]) : sum_ca02h;\n"
   "    end\n",
   "    always_ff @(posedge rau_core_clk) begin\n"
   "      if (o_rst_r02h) cnt_q_ca02h[i] <= '0;\n"
   "      else if (cn_en_ca02h) cnt_q_ca02h[i] <= cclr_ca02h[i] ? 32'(cinc_ca02h[i]) : sum_ca02h;\n"
   "    end\n"
   "    if (i == 8) begin : g_c8o   // step 150: ocnt's copy (NGD-7)\n"
   "      (* keep *) logic [31:0] cno_q_ca02h;\n"
   "      always_ff @(posedge rau_core_clk) begin\n"
   "        if (o_rst_r02h) cno_q_ca02h <= '0;\n"
   "        else if (cn_en_ca02h) cno_q_ca02h <= cclr_ca02h[i] ? 32'(cinc_ca02h[i]) : sum_ca02h;\n"
   "      end\n"
   "      `CCV_ASSERT(c8o_copy, cno_q_ca02h == cnt_q_ca02h[i])\n"
   "      assign ocnt_ca02h[i * 32 +: 32] = cno_q_ca02h;\n"
   "    end else begin : g_cxo\n"
   "      assign ocnt_ca02h[i * 32 +: 32] = cnt_q_ca02h[i];\n"
   "    end\n")
rp("    assign cnz_d_ca02h[i] = (cnz_q_ca02h[i] & !cclr_ca02h[i]) | (cinc_ca02h[i] != '0);\n"
   "    assign ocnt_ca02h[i * 32 +: 32] = cnt_q_ca02h[i];\n",
   "    assign cnz_d_ca02h[i] = (cnz_q_ca02h[i] & !cclr_ca02h[i]) | (cinc_ca02h[i] != '0);\n")
# step 151 (NGD-1): step 149's flag read fr1 (the find-first over cfpx,
# then the kill's ~kin), 25.6 NGD flop to flop and kend 25.5. It reads
# fr1's candidates instead: a slot holding a free candidate (cfpx, under
# aocr) and no member staying live that is not one. fr1 is within cfpx,
# so the flag stays a superset; a slot with two candidates loads on each.
rp("      rfs_ca02h[s]  = |(memq_ca02h[s] & fr1_ca02h);\n"
   "      roth_ca02h[s] = |(memq_ca02h[s] & liveq_ca02h & ~hfrf_ca02h & ~hke_ca02h & ~fr1_ca02h);\n",
   "      rfs_ca02h[s]  = aocr_q_ca02h[0] & (|(memq_ca02h[s] & cfpx_ca02h));   // step 151\n"
   "      roth_ca02h[s] = |(memq_ca02h[s] & liveq_ca02h & ~hfrf_ca02h & ~hke_ca02h & ~cfpx_ca02h);\n")
_b = s.index("  always_comb\n    for (int s = 0; s < NS; s++) begin\n      rfs_ca02h[s]")
_e = s.index("  `CCV_ASSERT(rtfp_cover,", _b); _e = s.index("\n", _e) + 1
_blk = s[_b:_e]; s = s[:_b] + s[_e:]
rp("  assign cfpx_ca02h = cfp_v_dv_ca02h & ~imfr_ca02h;\n",
   "  assign cfpx_ca02h = cfp_v_dv_ca02h & ~imfr_ca02h;\n" + _blk)
# step 152 (NGD-1): roth's ~hke put every context's kill term (ekev_q &
# km_q) under all eight slots, and the demote path from ekev_q measured
# 25.6. A kill instead sets the flag outright (still a superset: a member
# leaves live only by a free or a kill), and roth drops hke.
rp("      roth_ca02h[s] = |(memq_ca02h[s] & liveq_ca02h & ~hfrf_ca02h & ~hke_ca02h & ~cfpx_ca02h);\n",
   "      roth_ca02h[s] = |(memq_ca02h[s] & liveq_ca02h & ~hfrf_ca02h & ~cfpx_ca02h);   // step 152\n")
rp("  assign rtfp_v_ca02h = |(rfs_ca02h & ~roth_ca02h);\n",
   "  assign rtfp_v_ca02h = (|(rfs_ca02h & ~roth_ca02h)) | ekev_q_ca02h;\n")
# step 153 (NGD-1 margin): dmx is within dmd by construction (dmdt and
# dmdf = !dmdt & fbon2 & dmdk are dmd's terms), so hdm_q and ifmn take dmx
# alone and dmd sheds 64 loads (dmx_in_dmd asserts it).
rp("    if (hdm_en_ca02h) hdm_q_ca02h <= {NW{dmd_ca02h}} & dmx_ca02h;\n",
   "    if (hdm_en_ca02h) hdm_q_ca02h <= dmx_ca02h;   // step 153\n")
rp("  assign ifmn_ca02h = ({NW{dmd_ca02h}} & dmx_ca02h) | fr1_ca02h",
   "  assign ifmn_ca02h = dmx_ca02h | fr1_ca02h")
rp("  assign dmx_ca02h = ({NW{dmdt_ca02h}} & tgsd_ca02h) | ({NW{dmdf_ca02h}} & fbvc_ca02h);\n",
   "  assign dmx_ca02h = ({NW{dmdt_ca02h}} & tgsd_ca02h) | ({NW{dmdf_ca02h}} & fbvc_ca02h);\n"
   "  `CCV_ASSERT(dmx_in_dmd, dmd_ca02h || dmx_ca02h == '0)\n")
# step 154 (WA re:WI-91): rtfp_q may load the slot rows with no retire;
# then each holds its value. rtfp_hold: with the flag up and none of the
# rows' other events (rtf, rtk, the kill, the sync free or done, the
# admission, a non-DRR age), every slot row and its dv copy keeps its value.
rp("    else if (sa_en_ca02h) for (int s = 0; s < NS; s++) sag_q_ca02h[s] <= sat1(sag_v_ca02h[s]);\n  end\n",
   "    else if (sa_en_ca02h) for (int s = 0; s < NS; s++) sag_q_ca02h[s] <= sat1(sag_v_ca02h[s]);\n  end\n"
   "  logic rtfo_ca02h, rtfh_ca02h;   // step 154: the flag alone, and the rows held\n"
   "  assign rtfo_ca02h = rtfa_ca02h & !(|rtf_ca02h) & !(|rtk_ca02h) & !ekev_q_ca02h & !aev_q_ca02h &\n"
   "                      !(esyv_q_ca02h & ((esyo_q_ca02h == 2'd0) | esyd_q_ca02h)) & !(|sgn_ca02h);\n"
   "  always_comb begin\n"
   "    rtfh_ca02h = (srt_v_ca02h == srt_q_ca02h) && (ssf_v_ca02h == ssf_q_ca02h) &&\n"
   "                 (srt_v_ca02h == srt_v_dv_ca02h) && (ssf_v_ca02h == ssf_v_dv_ca02h) && (sfc_ca02h == sfc_dv_ca02h);\n"
   "    for (int s = 0; s < NS; s++)\n"
   "      rtfh_ca02h &= (sat1(sag_v_ca02h[s]) == sag_q_ca02h[s]) && (sag_v_ca02h[s] == sag_v_dv_ca02h[s]);\n"
   "  end\n"
   "  `CCV_ASSERT(rtfp_hold, rst_r02h || !rtfo_ca02h || rtfh_ca02h)\n")
# step 155: crst_v_dv is crst_q (same D, enable and reset since step 147);
# synthesis merged the pair and drew the 32 flops out of the row gate
# (CG-4). The decision view reads crst_q; the copy goes.
rp("  logic [NW-1:0] crst_v_dv_ca02h ;\n", "")
rp("        crst_v_dv_ca02h[c] <= '0;\n", "")
rp("        crst_v_dv_ca02h[c] <= crst_v_ca02h[c];\n", "")
rp("  assign tcrstd_ca02h = |(tgsd_ca02h & crst_v_dv_ca02h);\n", "  assign tcrstd_ca02h = |(tgsd_ca02h & crst_q_ca02h);   // step 155: crst_q is the dv copy\n")
# step 156 (CG-4): crst as load-or-keep terms under row_en, as step 135 did
# for ct1 and cpl. Read through crst_v's mux chain, whose leaf is the
# register itself, synthesis drew each row's crst its own exact enable: 32
# one-flop gates outside a gate of 8 at step 154's unit measure. crst_form
# holds the terms to crst_v.
rp("  assign plkp_ca02h = ~(hfrf_ca02h | hbd_ca02h | hke_ca02h | had_ca02h);\n",
   "  assign plkp_ca02h = ~(hfrf_ca02h | hbd_ca02h | hke_ca02h | had_ca02h);\n"
   "  logic [NW-1:0] rsld_ca02h, rskp_ca02h;   // step 156: crst sets on an activate, keeps unless freed or killed\n"
   "  assign rsld_ca02h = hac_ca02h & ~(hke_ca02h | had_ca02h);\n"
   "  assign rskp_ca02h = ~(hfrf_ca02h | hke_ca02h | had_ca02h);\n")
rp("        crst_q_ca02h[c] <= crst_v_ca02h[c];\n",
   "        crst_q_ca02h[c] <= rsld_ca02h[c] | (rskp_ca02h[c] & crst_q_ca02h[c]);\n")
rp("  for (genvar c = 0; c < NW; c++) begin : g_tcp\n",
   "  for (genvar c = 0; c < NW; c++) begin : g_tcp\n"
   "    `CCV_ASSERT(crst_form, rst_r02h || !row_en_ca02h[c] ||\n"
   "      ((rsld_ca02h[c] | (rskp_ca02h[c] & crst_q_ca02h[c])) == crst_v_ca02h[c]))\n")
# step 157 (CG-1): tsoh, tslq and prov, the pick's slot and provisional flag,
# are read only under |hpk_q (eaot_s, t1n, t1occ; eapv_s under hpk[c]), so
# they load under hpk_en, a superset of the pick (tsl_cover): one gate of
# 10 flops in place of three registers written every cycle.
rp("  always_ff @(posedge rau_core_clk) tsoh_q_ca02h <= s2oh_ca02h;\n",
   "  always_ff @(posedge rau_core_clk) if (hpk_en_ca02h) tsoh_q_ca02h <= s2oh_ca02h;   // step 157\n")
rp("  always_ff @(posedge rau_core_clk) begin tslq_q_ca02h <= slot_ca02h; prov_q_ca02h <= prov_ca02h; end\n",
   "  always_ff @(posedge rau_core_clk) if (hpk_en_ca02h) begin tslq_q_ca02h <= slot_ca02h; prov_q_ca02h <= prov_ca02h; end\n")
rp("  `CCV_ASSERT(hpk_cover, rst_r02h || hpk_en_ca02h || pick_ca02h == hpk_q_ca02h)\n",
   "  `CCV_ASSERT(hpk_cover, rst_r02h || hpk_en_ca02h || pick_ca02h == hpk_q_ca02h)\n"
   "  `CCV_ASSERT(tsl_cover, rst_r02h || hpk_en_ca02h || !hpkd_ca02h)   // step 157\n")
# step 158 (CG-4): the fallback read's flag pair and slot (fbf, fbr, fbrt,
# fbrw; 9 flops) load as and-or terms under fb_en. Written as muxes whose
# leaf is the register itself, synthesis drew each an exact enable of its
# own (16.5-17.1 NGD; groups of 1, 1 and 7 outside a gate of 8). fbl_form
# holds the terms to the muxes they replace.
rp("        fbf_q_ca02h <= 1'b0; fbr_q_ca02h <= 1'b0;\n      end else begin\n",
   "      end else begin\n")
rp("        if (dmdf_ca02h) begin fbf_q_ca02h <= 1'b1; fbr_q_ca02h <= 1'b1; end\n"
   "        else if (res_ca02h & hpkd_ca02h) fbr_q_ca02h <= 1'b0;   // the reserved waiter took its slot\n",
   "")
rp("      if (dmdf_ca02h) begin fbrt_q_ca02h <= fbvu_ca02h; fbrw_q_ca02h <= enc32(fbwh_q_ca02h); end\n",
   "      fbf_q_ca02h  <= fbfn_ca02h;   // step 158: and-or terms, so they stay under fb_en\n"
   "      fbr_q_ca02h  <= fbrn_ca02h;\n"
   "      fbrt_q_ca02h <= ({2{dmdf_ca02h}} & fbvu_ca02h) | ({2{!dmdf_ca02h}} & fbrt_q_ca02h);\n"
   "      fbrw_q_ca02h <= ({5{dmdf_ca02h}} & enc32(fbwh_q_ca02h)) | ({5{!dmdf_ca02h}} & fbrw_q_ca02h);\n")
rp("  assign fb_en_ca02h = (|rdy_q_ca02h)",
   "  logic fbfn_ca02h, fbrn_ca02h;   // step 158\n"
   "  assign fbfn_ca02h = !fchg_ca02h & (dmdf_ca02h | fbf_q_ca02h);\n"
   "  assign fbrn_ca02h = !fchg_ca02h & (dmdf_ca02h | (fbr_q_ca02h & !(res_ca02h & hpkd_ca02h)));   // the reserved waiter took its slot\n"
   "  `CCV_ASSERT(fbl_form, rst_r02h || (fbfn_ca02h == (fchg_ca02h ? 1'b0 : (dmdf_ca02h ? 1'b1 : fbf_q_ca02h)) &&\n"
   "    fbrn_ca02h == (fchg_ca02h ? 1'b0 : (dmdf_ca02h ? 1'b1 : ((res_ca02h & hpkd_ca02h) ? 1'b0 : fbr_q_ca02h)))))\n"
   "  assign fb_en_ca02h = (|rdy_q_ca02h)")
# step 159 (CG-2, CG-4): the clear's counter index flops one-hot (cco, 10
# flops under cci_en, as cci's 4 were, a group under 8), decoded at its D,
# so cz_en's clear term and cclr read a bit, not a 4-bit compare (cz_en
# read 8.2 NGD at step 156).
rp("  localparam logic [NCN*4-1:0] CIDX = {4'd15, 4'd14, 4'd13, 4'd12, 4'd11, 4'd10, 4'd9, 4'd8, 4'd7, 4'd0};\n", "")
rp("  logic [3:0] cci_q_ca02h;\n",
   "  // each counter's index in rau_kill's snapshot, 4 bits apiece, the first lowest\n"
   "  localparam logic [NCN*4-1:0] CIDX = {4'd15, 4'd14, 4'd13, 4'd12, 4'd11, 4'd10, 4'd9, 4'd8, 4'd7, 4'd0};\n"
   "  logic [NCN-1:0] cco_q_ca02h;   // step 159: the clear's counter, one-hot\n"
   "  logic [NCN-1:0] ccod_ca01h;\n")
rp("    if (cci_en_ca01h) cci_q_ca02h <= cclr_i_ca01h;\n",
   "    if (cci_en_ca01h) cco_q_ca02h <= ccod_ca01h;\n")
rp("  assign cci_en_ca01h = cclr_v_ca01h;\n",
   "  assign cci_en_ca01h = cclr_v_ca01h;\n"
   "  always_comb for (int i = 0; i < NCN; i++) ccod_ca01h[i] = cclr_i_ca01h == CIDX[i * 4 +: 4];\n")
rp("    for (int i = 0; i < NCN; i++) cclr_ca02h[i] = ccc_q_ca02h & (cci_q_ca02h == CIDX[i * 4 +: 4]);\n",
   "    for (int i = 0; i < NCN; i++) cclr_ca02h[i] = ccc_q_ca02h & cco_q_ca02h[i];   // step 159\n")
# step 160 (CG-4/CG-1): the demote's send, edmw (5), with its valid edmv, the
# row's hacd and the WAIT wake hdmw, as one gate of 8 under dmg_en: dm_en
# (a superset of dmd, dm_cover), hacd (set whenever edmv or hdmw is: each is
# dmd or within it, a cycle late) or the reset.
rp("    hacd_q_ca02h <= dmd_ca02h;\n"
   "`ifdef CCV_MUT_WOKEN_LOST   // run-rtl.sh's mutant: a wake with its WAIT trigger is lost at the demote\n"
   "    hdmw_q_ca02h <= 1'b0;\n"
   "`else\n"
   "    hdmw_q_ca02h <= dmdt_ca02h & tk4_ca02h & tgwk_q_ca02h;\n"
   "`endif\n", "")
rp("      edmv_q_ca02h <= 1'b0; esyv_q_ca02h <= 1'b0;", "      esyv_q_ca02h <= 1'b0;")
rp("      edmv_q_ca02h <= dmd_ca02h;\n", "")
rp("  always_ff @(posedge rau_core_clk) begin\n"
   "    if (dm_en_ca02h) edmw_q_ca02h <= dm_wp_ca02h;   // read only with edmv\n"
   "  end\n",
   "  logic dmg_en_ca02h;   // step 160\n"
   "  assign dmg_en_ca02h = dm_en_ca02h | hacd_q_ca02h | rst_r02h;   // hacd covers edmv and hdmw (both within dmd)\n"
   "  always_ff @(posedge rau_core_clk) begin\n"
   "    if (dmg_en_ca02h) begin\n"
   "      edmw_q_ca02h <= dm_wp_ca02h;   // read only with edmv\n"
   "      edmv_q_ca02h <= !rst_r02h & dmd_ca02h;\n"
   "      hacd_q_ca02h <= dmd_ca02h;\n"
   "`ifdef CCV_MUT_WOKEN_LOST   // run-rtl.sh's mutant: a wake with its WAIT trigger is lost at the demote\n"
   "      hdmw_q_ca02h <= 1'b0;\n"
   "`else\n"
   "      hdmw_q_ca02h <= dmdt_ca02h & tk4_ca02h & tgwk_q_ca02h;\n"
   "`endif\n"
   "    end\n"
   "  end\n"
   "  `CCV_ASSERT(dm_cover, rst_r02h || dm_en_ca02h || !dmd_ca02h)   // step 160\n")
# step 161 (CG-4/CG-1): the bind's place ebdp (5), its valid ebdv and the
# dir-0 trio's mgb join hbd's gate (hbd_en, with the reset for ebdv), which
# covers bfnd (bd_cover) and so clears ebdv and mgb a cycle after: ebdv is
# hbda with a reset, and mgb is within bfnd. ebdw, read by nothing, goes.
rp("  assign hbd_en_ca02h = (|cbp_v_dv_ca02h) | (|hbd_q_ca02h);   // step 136\n",
   "  assign hbd_en_ca02h = (|cbp_v_dv_ca02h) | (|hbd_q_ca02h) | rst_r02h;   // step 136, 161\n")
rp("    mgb_q_ca02h  <= mgb_ca02h;\n", "")
rp("      ebdv_q_ca02h <= 1'b0;\n", "")
rp("      ebdv_q_ca02h <= bfnd_ca02h;\n", "")
rp("    if (hbd_en_ca02h) hbda_q_ca02h <= bfnd_ca02h;\n",
   "    if (hbd_en_ca02h) begin\n"
   "      hbda_q_ca02h <= bfnd_ca02h;\n"
   "      ebdv_q_ca02h <= !rst_r02h & bfnd_ca02h;   // step 161\n"
   "      mgb_q_ca02h  <= mgb_ca02h;\n"
   "      ebdp_q_ca02h <= ({$bits(ebdp_q_ca02h){bfnd_ca02h}} & $bits(ebdp_q_ca02h)'(bplr_ca02h)) | ({$bits(ebdp_q_ca02h){!bfnd_ca02h}} & ebdp_q_ca02h);\n"
   "    end\n")
rp("  logic bd_en_ca02h;\n"
   "  assign bd_en_ca02h = (|cbp_q_ca02h) | etdv_q_ca02h;\n"
   "  always_ff @(posedge rau_core_clk) begin\n"
   "    if (bd_en_ca02h) begin\n"
   "      ebdw_q_ca02h <= ({$bits(ebdw_q_ca02h){bfnd_ca02h}} & $bits(ebdw_q_ca02h)'(enc32(bw1_ca02h))) | ({$bits(ebdw_q_ca02h){!bfnd_ca02h}} & ebdw_q_ca02h);\n"
   "      ebdp_q_ca02h <= ({$bits(ebdp_q_ca02h){bfnd_ca02h}} & $bits(ebdp_q_ca02h)'(bplr_ca02h)) | ({$bits(ebdp_q_ca02h){!bfnd_ca02h}} & ebdp_q_ca02h);\n"
   "    end\n"
   "  end\n",
   "  `CCV_ASSERT(bd_cover, rst_r02h || hbd_en_ca02h || !bfnd_ca02h)   // step 161\n")
rp("  logic [WW-1:0]   ebdw_q_ca02h;\n", "")
# step 162 (CG-3): the demote's gate is hdm's: one enable, hdm_en, now with
# hacd (which clears edmv, hacd and hdmw) and the reset. dmg_en (dm_en | hacd)
# was on for the same cycles as hdm_en and measured a CG-3 of its own; dmd is
# within trig | fbpot (dm_cover).
rp("  assign hdm_en_ca02h = trig_ca02h | fbpot_ca02h | (|hdm_q_ca02h);\n",
   "  assign hdm_en_ca02h = trig_ca02h | fbpot_ca02h | (|hdm_q_ca02h) | hacd_q_ca02h | rst_r02h;   // step 162: the demote's gate too\n")
rp("  logic dmg_en_ca02h;   // step 160\n"
   "  assign dmg_en_ca02h = dm_en_ca02h | hacd_q_ca02h | rst_r02h;   // hacd covers edmv and hdmw (both within dmd)\n", "")
rp("    if (dmg_en_ca02h) begin\n", "    if (hdm_en_ca02h) begin   // step 162: hdm's gate; hacd clears edmv and hdmw (both within dmd)\n")
rp("  `CCV_ASSERT(dm_cover, rst_r02h || dm_en_ca02h || !dmd_ca02h)   // step 160\n",
   "  `CCV_ASSERT(dm_cover, rst_r02h || hdm_en_ca02h || !dmd_ca02h)   // step 160, 162\n")
# step 163 (CG-4): dm's send-stage payload pdq_u_dm (5) joins the demote's
# gate (dmg_en covers edmv through hacd), loading edmw with edmv, AND-OR.
rp("    if (pddm_en_ca02h) pdq_u_dm_ca02h <= edmw_q_ca02h;\n", "")
rp("  logic [$bits(edmw_q_ca02h)-1:0] pdq_u_dm_ca02h;\n", "")
rp("  logic [WW-1:0]   edmw_q_ca02h;\n",
   "  logic [WW-1:0]   edmw_q_ca02h;\n"
   "  logic [WW-1:0]   pdq_u_dm_ca02h;   // step 163: in the demote's gate\n")
rp("      edmw_q_ca02h <= dm_wp_ca02h;   // read only with edmv\n",
   "      edmw_q_ca02h <= dm_wp_ca02h;   // read only with edmv\n"
   "      pdq_u_dm_ca02h <= ({WW{edmv_q_ca02h}} & edmw_q_ca02h) | ({WW{!edmv_q_ca02h}} & pdq_u_dm_ca02h);   // step 163\n")
# step 164 (CG-1): ifv_q, last cycle's in-flight valids, by kind, written
# every cycle, splits into the gates of the vectors each bit summarises:
# [0] dmd is edmv and [4] bfnd is ebdv (each already a flop of that value
# with the reset); [1] afr (|fr1) loads in hfr's gate, [3] hpkd (|pick) in
# hpk's and [5] mgr in hd0's, each enable with the reset. Each enable covers
# its bit (hfr_cover, tsl_cover, mgr_cover), and the bit's vector is nonzero
# while it is set, so each clears a cycle after. [2] actx stays ungated.
rp("  logic [5:0]    ifv_q_ca02h;   // [2] is act less dmd: read through ifv_ca02h\n",
   "  logic [5:0]    ifv_q_ca02h;   // [2] is act less dmd: read through ifv_ca02h\n"
   "  logic          ifv1_q_ca02h, ifv2_q_ca02h, ifv3_q_ca02h, ifv5_q_ca02h;   // step 164\n"
   "  assign ifv_q_ca02h = {ifv5_q_ca02h, ebdv_q_ca02h, ifv3_q_ca02h, ifv2_q_ca02h, ifv1_q_ca02h, edmv_q_ca02h};\n")
rp("    if (rst_r02h) begin ifv_q_ca02h <= '0; end\n"
   "    else begin\n"
   "      ifv_q_ca02h <= {mgr_ca02h, bfnd_ca02h, hpkd_ca02h, actx_ca02h, afr_ca02h, dmd_ca02h};\n"
   "    end\n",
   "    ifv2_q_ca02h <= !rst_r02h & actx_ca02h;\n"
   "    if (hfr_en_ca02h) ifv1_q_ca02h <= !rst_r02h & afr_ca02h;   // step 164\n"
   "    if (hpk_en_ca02h) ifv3_q_ca02h <= !rst_r02h & hpkd_ca02h;\n"
   "    if (hd0_en_ca02h) ifv5_q_ca02h <= !rst_r02h & mgr_ca02h;\n")
rp("  assign hfr_en_ca02h = (aocr_q_ca02h[0] & (|cfp_v_dv_ca02h)) | (|hfr_q_ca02h);\n",
   "  assign hfr_en_ca02h = (aocr_q_ca02h[0] & (|cfp_v_dv_ca02h)) | (|hfr_q_ca02h) | rst_r02h;   // step 164: the reset\n")
rp("  assign hpk_en_ca02h = (|c1q_q_ca02h) | (|c1p_q_ca02h) | (|c1o_q_ca02h) | c1r_q_ca02h | (|hpk_q_ca02h);\n",
   "  assign hpk_en_ca02h = (|c1q_q_ca02h) | (|c1p_q_ca02h) | (|c1o_q_ca02h) | c1r_q_ca02h | (|hpk_q_ca02h) | rst_r02h;   // step 164\n")
rp("  assign hd0_en_ca02h = (mig3_ca02h & ((|cbp_v_dv_ca02h) | (|cd0_v_dv_ca02h))) | (|hd0_q_ca02h);\n",
   "  assign hd0_en_ca02h = (mig3_ca02h & ((|cbp_v_dv_ca02h) | (|cd0_v_dv_ca02h))) | (|hd0_q_ca02h) | rst_r02h;   // step 164\n")
rp("  assign mgr_ca02h = !bfnd_ca02h & !d1v_ca02h & mig3_ca02h & (|(d0w1_ca02h & ~kin_ca02h));\n",
   "  assign mgr_ca02h = !bfnd_ca02h & !d1v_ca02h & mig3_ca02h & (|(d0w1_ca02h & ~kin_ca02h));\n"
   "  `CCV_ASSERT(mgr_cover, rst_r02h || hd0_en_ca02h || !mgr_ca02h)   // step 164\n")
# step 165 (CG-4): t1v_v_dv, the slot valids' copy, loads as t1v_q does
# (cleared by the reset, else t1v_v under t1_en), so it sits in t1's gate in
# place of a gate of 4 under rst | t1_en. After the reset the two forms hold
# the same value: t1v_v is t1v_q less releases, and t1v_q is clear.
rp("  logic t1vvdv_en_ca02h;   // with its register, and through reset\n", "")
rp("  assign t1vvdv_en_ca02h = rst_r02h | t1_en_ca02h;\n"
   "  always_ff @(posedge rau_core_clk) begin\n"
   "    if (t1vvdv_en_ca02h) t1v_v_dv_ca02h <= t1v_v_ca02h;\n"
   "  end\n",
   "  always_ff @(posedge rau_core_clk) begin   // step 165: as t1v_q, in t1's gate\n"
   "    if (rst_r02h) t1v_v_dv_ca02h <= '0;\n"
   "    else if (t1_en_ca02h) t1v_v_dv_ca02h <= t1v_v_ca02h;\n"
   "  end\n")
# step 166 (TI-914, TI-916): THR_OUT 1 on the six cr_src whose thr_q feeds
# the send decision (dm, sy, fl, rm, fm, pm): thr_q leaves a kept flop of
# its own at 0 NGD, in place of cr_q's threshold bits through the counter.
for u, tail in (("dm", ".NTHR(2), .THRESH(TH21)) u_dm (\n"),
                ("sy", ".NTHR(2), .THRESH(TH21)) u_sy (\n"),
                ("fl", ".NTHR(3), .THRESH(TH321)) u_fl (\n"),
                ("rm", ".NTHR(3), .THRESH(TH321)) u_rm (\n"),
                ("fm", ".NTHR(3), .THRESH(TH321)) u_fm (\n"),
                ("pm", ".NTHR(3), .THRESH(TH321)) u_pm (\n")):
    rp(tail, tail.replace(")) u_", "), .THR_OUT(1'b1)) u_"))
# step 168 (NGD-1): the kill event (ekev_q) meets the victim check (fbvok)
# at its end. fbbad's ekev term sits under three levels and two wide ORs,
# so fbvok reached ~21.8 from ekev's flop. fbbad_k1/k0 are fbbad with ekev
# tied to 1 and 0, ifk_q (ekev & km) with it (assertion fbbad_k), and fbvok
# is ekev ? (k1's) : (k0's).
i0 = s.index("      fbbad_ca02h[u] = ")
i1 = s.index("      ctu_ca02h[u] = '0;", i0)
fbx = s[i0:i1]
assert fbx.count("ekev_q_ca02h") == 1 and fbx.count("ifk_q_ca02h") == 1
# ifk_q is {NW{ekev_q}} & km_q: tied with it
k1 = fbx.replace("fbbad_ca02h[u]", "fbbad_k1_ca02h[u]").replace("ekev_q_ca02h", "1'b1").replace("ifk_q_ca02h", "km_q_ca02h")
k0 = fbx.replace("fbbad_ca02h[u]", "fbbad_k0_ca02h[u]").replace("ekev_q_ca02h", "1'b0").replace("ifk_q_ca02h", "{NW{1'b0}}")
a = "`ifdef CCV_MUT_FB_EXIT_FOREVER   // run-rtl.sh's mutant"
assert s.count(a) == 1
s = s.replace(a,
   "  logic [NT-1:0] fbbad_k1_ca02h, fbbad_k0_ca02h;   // step 168: fbbad with ekev tied\n"
   "  always_comb\n"
   "    for (int u = 0; u < NT; u++) begin\n" + k1 + k0 +
   "    end\n"
   "  `CCV_ASSERT(fbbad_k, fbbad_ca02h == (ekev_q_ca02h ? fbbad_k1_ca02h : fbbad_k0_ca02h))\n" + a)
rp("  assign fbvok_ca02h = (|fbe_ca02h) & !(|(fbv1_ca02h & fbbad_ca02h));\n",
   "  assign fbvok_ca02h = ekev_q_ca02h ? ((|fbe_ca02h) & !(|(fbv1_ca02h & fbbad_k1_ca02h))) :   // step 168\n"
   "                                      ((|fbe_ca02h) & !(|(fbv1_ca02h & fbbad_k0_ca02h)));\n")
# step 172 (WA re:WI-98, (a) at N=1): the reservation one cycle late. The
# decision (dmdf, less fchg) is registered with its victim's slot, one-hot,
# as fbgs_q; fbr_q, fbrt_q and fbrw_q load from it a cycle later, off
# dmdf's path. In the gap cycle fbgs_q itself masks the slot from the
# allocating pickers (tfr, f1): flops only, so the slot is held at once as
# before. fb_gap_held checks it; CCV_MUT_FB_GAP_OPEN drops the mask.
rp("  logic [WT1-1:0]  fbrt_q_ca02h;\n",
   "  logic [WT1-1:0]  fbrt_q_ca02h;\n"
   "  logic [NT-1:0]   fbgs_q_ca02h;   // step 172: the reservation's gap cycle, the victim's slot one-hot\n"
   "  logic [NT-1:0]   fbgm_ca02h;     // its mask on the allocating pickers\n"
   "`ifdef CCV_MUT_FB_GAP_OPEN   // run-rtl.sh's mutant: the gap cycle leaves the victim's slot open\n"
   "  assign fbgm_ca02h = '0;\n"
   "`else\n"
   "  assign fbgm_ca02h = fbgs_q_ca02h;\n"
   "`endif\n"
   "  logic            fbg_ca02h;\n"
   "  assign fbg_ca02h = |fbgs_q_ca02h;\n"
   "  logic [WT1-1:0]  fbgu_ca02h;     // fbgs_q encoded\n"
   "  always_comb begin\n"
   "    fbgu_ca02h = '0;\n"
   "    for (int u = 0; u < NT; u++) if (fbgs_q_ca02h[u]) fbgu_ca02h = fbgu_ca02h | WT1'(u);\n"
   "  end\n"
   "  `CCV_ASSERT(fbgs_oh, (fbgs_q_ca02h & (fbgs_q_ca02h - NT'(1))) == '0)\n")
rp("  assign tfr_ca02h = ~t1v_v_ca02h & ~({NT{fbr_q_ca02h}} & (NT'(1) << fbrt_q_ca02h));\n",
   "  assign tfr_ca02h = ~t1v_v_ca02h & ~({NT{fbr_q_ca02h}} & (NT'(1) << fbrt_q_ca02h)) & ~fbgm_ca02h;   // step 172\n")
rp("  assign f1_ca02h = ~t1occ_ca02h & ~({NT{fbr_q_ca02h}} & fbts_ca02h) & ~c1hs_ca02h;\n",
   "  assign f1_ca02h = ~t1occ_ca02h & ~({NT{fbr_q_ca02h}} & fbts_ca02h) & ~c1hs_ca02h & ~fbgm_ca02h;   // step 172\n"
   "  `CCV_ASSERT(fb_gap_held, rst_r02h || (!(|(fbgs_q_ca02h & f1_ca02h)) && !(|(fbgs_q_ca02h & tfr_ca02h))))\n")
rp("  assign fbrn_ca02h = !fchg_ca02h & (dmdf_ca02h | (fbr_q_ca02h & !(res_ca02h & hpkd_ca02h)));",
   "  assign fbrn_ca02h = !fchg_ca02h & (fbg_ca02h | (fbr_q_ca02h & !(res_ca02h & hpkd_ca02h)));   // step 172")
rp("    fbrn_ca02h == (fchg_ca02h ? 1'b0 : (dmdf_ca02h ? 1'b1 :",
   "    fbrn_ca02h == (fchg_ca02h ? 1'b0 : (fbg_ca02h ? 1'b1 :")
rp("                              fbwv_q_ca02h | fbr_q_ca02h;\n",
   "                              fbwv_q_ca02h | fbr_q_ca02h | fbg_ca02h;   // step 172\n")
rp("      fbwh_q_ca02h <= '0; fbrw_q_ca02h <= '0; fbrt_q_ca02h <= '0;\n",
   "      fbwh_q_ca02h <= '0; fbrw_q_ca02h <= '0; fbrt_q_ca02h <= '0; fbgs_q_ca02h <= '0;\n")
rp("      fbrt_q_ca02h <= ({2{dmdf_ca02h}} & fbvu_ca02h) | ({2{!dmdf_ca02h}} & fbrt_q_ca02h);\n"
   "      fbrw_q_ca02h <= ({5{dmdf_ca02h}} & enc32(fbwh_q_ca02h)) | ({5{!dmdf_ca02h}} & fbrw_q_ca02h);\n",
   "      fbgs_q_ca02h <= {NT{dmdf_ca02h & !fchg_ca02h}} & fbv1_ca02h;   // step 172\n"
   "      fbrt_q_ca02h <= ({2{fbg_ca02h}} & fbgu_ca02h) | ({2{!fbg_ca02h}} & fbrt_q_ca02h);\n"
   "      fbrw_q_ca02h <= ({5{fbg_ca02h}} & enc32(fbwh_q_ca02h)) | ({5{!fbg_ca02h}} & fbrw_q_ca02h);   // fbwh holds: no fchg at the decision\n")
# step 173 (WA re:WI-99). (B) the gap mask is dead logic: dropped, and
# fb_gap_occ asserts the victim's slot occupied in the gap (sim, and formal
# #25 by induction); CCV_MUT_FB_KILLING drops !killing from fbon2, its
# control. (P2) the fallback's decline cause leaves dcq's path: registered
# as dcfq_q beside dcq_q and summed at the counters' increment, so it is
# counted in the same cycle as before. (P1) fbr's clear from a registered
# res & hpkd (fbrc_q): the reservation drops a cycle later; set wins.
import re
rp("  logic [NT-1:0]   fbgm_ca02h;     // its mask on the allocating pickers\n"
   "`ifdef CCV_MUT_FB_GAP_OPEN   // run-rtl.sh's mutant: the gap cycle leaves the victim's slot open\n"
   "  assign fbgm_ca02h = '0;\n"
   "`else\n"
   "  assign fbgm_ca02h = fbgs_q_ca02h;\n"
   "`endif\n",
   "  logic            fbrc_q_ca02h;   // step 173: the reserved waiter took its slot, a cycle ago\n"
   "  logic [3:0]      dcfq_q_ca02h;   // step 173: the fallback's decline cause (credit, place, cap, kill), registered\n"
   )
rp("  logic          fbon2_ca02h;\n",
   "  logic          fbon2_ca02h;\n"
   "  logic            fbkg_ca01h;     // the fallback's kill guard\n"
   "`ifdef CCV_MUT_FB_KILLING   // formal #25's control: a fallback decided during a kill\n"
   "  assign fbkg_ca01h = 1'b1;\n"
   "`else\n"
   "  assign fbkg_ca01h = !killing_ca01h;\n"
   "`endif\n")
rp("  assign tfr_ca02h = ~t1v_v_ca02h & ~({NT{fbr_q_ca02h}} & (NT'(1) << fbrt_q_ca02h)) & ~fbgm_ca02h;   // step 172\n",
   "  assign tfr_ca02h = ~t1v_v_ca02h & ~({NT{fbr_q_ca02h}} & (NT'(1) << fbrt_q_ca02h));\n")
rp("  assign f1_ca02h = ~t1occ_ca02h & ~({NT{fbr_q_ca02h}} & fbts_ca02h) & ~c1hs_ca02h & ~fbgm_ca02h;   // step 172\n"
   "  `CCV_ASSERT(fb_gap_held, rst_r02h || (!(|(fbgs_q_ca02h & f1_ca02h)) && !(|(fbgs_q_ca02h & tfr_ca02h))))\n",
   "  assign f1_ca02h = ~t1occ_ca02h & ~({NT{fbr_q_ca02h}} & fbts_ca02h) & ~c1hs_ca02h;\n"
   "  // step 173 (WA re:WI-99 (B)): the victim's slot is occupied through the gap, so no picker can take it\n"
   "  `CCV_ASSERT(fb_gap_occ, rst_r02h || (fbgs_q_ca02h & ~(t1occ_ca02h & t1v_v_ca02h)) == '0)\n")
n = s.count("fbge_q_ca02h & !killing_ca01h &"); assert n == 5, n
s = s.replace("fbge_q_ca02h & !killing_ca01h &", "fbge_q_ca02h & fbkg_ca01h &")
s, n = re.subn(r"2'\((dct_\w*ca02h\[[0-5]\]) \+ dcf_\w*ca02h\[[0-5]\]\)", r"2'(\1)", s); assert n == 36, n
rp("  assign fbrn_ca02h = !fchg_ca02h & (fbg_ca02h | (fbr_q_ca02h & !(res_ca02h & hpkd_ca02h)));   // step 172",
   "  assign fbrn_ca02h = !fchg_ca02h & (fbg_ca02h | (fbr_q_ca02h & !fbrc_q_ca02h));   // step 173: set wins")
rp("((res_ca02h & hpkd_ca02h) ? 1'b0 : fbr_q_ca02h)", "(fbrc_q_ca02h ? 1'b0 : fbr_q_ca02h)")
rp("fbrt_q_ca02h <= '0; fbgs_q_ca02h <= '0;\n", "fbrt_q_ca02h <= '0; fbgs_q_ca02h <= '0; fbrc_q_ca02h <= 1'b0;\n")
rp("      fbgs_q_ca02h <= {NT{dmdf_ca02h & !fchg_ca02h}} & fbv1_ca02h;   // step 172\n",
   "      fbgs_q_ca02h <= {NT{dmdf_ca02h & !fchg_ca02h}} & fbv1_ca02h;   // step 172\n"
   "      fbrc_q_ca02h <= fbr_q_ca02h & res_ca02h & hpkd_ca02h;   // step 173\n")
rp("  assign dc_en_ca02h = dm_en_ca02h | dcq_nz_ca02h;\n",
   "  assign dc_en_ca02h = dm_en_ca02h | dcq_nz_ca02h | (|dcfq_q_ca02h);   // step 173\n")
rp("      edmf_q_ca02h <= 1'b0;\n    end else if (dc_en_ca02h) begin\n",
   "      edmf_q_ca02h <= 1'b0; dcfq_q_ca02h <= '0;\n    end else if (dc_en_ca02h) begin\n"
   "      for (int i = 0; i < 4; i++) dcfq_q_ca02h[i] <= dcf_ca02h[2 + i][0];   // step 173\n")
rp("    for (int i = 0; i < 6; i++) cinc_ca02h[2 + i] = dcq_q_ca02h[i];\n",
   "    for (int i = 0; i < 6; i++) cinc_ca02h[2 + i] = dcq_q_ca02h[i] + ((i >= 2) ? {1'b0, dcfq_q_ca02h[(i >= 2) ? i - 2 : 0]} : 2'd0);   // step 173\n")
open(p, "w").write(s)
PY
rm -rf "$t"
python3 wake.py ../../../../rtl/rau/rau_ctx.sv   # WA re:WI-108: the channel ends
