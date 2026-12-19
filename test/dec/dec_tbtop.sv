//===-- dec_tbtop.sv - DEC's datapath bench top: four dec_slots, dec_emit ---===//
//
// Wraps rtl/dec/dec_slot.sv (one per tier-1 slot) and rtl/dec/dec_emit.sv,
// wired as ccv_dec will wire them (D13 (1): the parent only wires), for
// test/dec/dec_tb.cpp, which holds the ports to the DEC model, cycle by
// cycle. Not a unit; the units are its children.
//
// The selection copies' checker (D13 (6), (10); D14 (4)): every cycle
// each dec_slot's pop, its own flag and its copy of the credit view ((c1): the tables
// its candidates and its composition read) equal dec_emit's, and each
// dec_slot's own selected map (the one its copy reads) equals the one it
// sends the others (the candidates are not compared, only the map
// selected). Its negative control, ctl[0], perturbs slot 2's copy of the
// credit view (bit 0), which the checker must catch. ctl[1] hides kill_valid
// from dec_emit (control killx), which then marks no head killed and sends
// a killed slot's picks: dec_emit_kill_held must catch it, and the
// marking bin (kmark) stays empty.
// dec_emit's gated heads (D15 (1)) are held to an ungated shadow of the
// heads offered (dec_emit_hd); ctl[2] flips a bit of every head dec_emit
// takes, which that check must catch.
// The index list (D15 (2)): every head E picks carries the sorted indices
// of its mask's set bits (dec_emit_lst; dec_slot_lst checks them where X2
// makes them). ctl[3] flips list entry 0's low bit of every head dec_emit
// takes (control lstx), in the shadow too, so only that check catches it.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`include "ccv_interfaces.svh"
`include "dec_types.svh"
`include "ccv_ops_pkg.sv"
`include "dec_sel.svh"
module dec_tbtop
  import ccv_ops_pkg::*;
#(
  localparam int NT = DEC_NT,
  localparam int NO = DEC_NO,
  localparam int NH = DEC_NHS,
  localparam int WE = $bits(dec_entry_t),
  localparam int WU = $bits(ccv_dec_ooe_uop_t)
) (
  input  logic                             dec_core_clk,
  input  logic                             rst_n,
  input  logic                             kill_valid,
  input  logic [31:0]                      kill_warp_mask,
  input  logic [2*NT-1:0]                  fv,
  input  ccv_fet_dec_instr_t [2*NT-1:0]    fp,
  output logic [2*NT-1:0]                  fcr,
  output logic [NO-1:0]                    uop_valid,
  output logic [NO*WU-1:0]                 uop_payload,
  input  logic [NO-1:0]                    uop_credit,
  input  logic [3:0]                       ctl,
  // Observed: the credit views (plain: E holds a credit next cycle; cc,
  // (c1)'s conservative one for the selection a cycle after next), the
  // pointer, each slot's count.
  output logic [NO-1:0]                    cv,
  output logic [NO-1:0]                    cc,
  output logic [1:0]                       ptr,
  output logic [4*NT-1:0]                  hcnt,
  output logic [NT-1:0]                    ne,
  // dec_emit's kill (D15 (3)): a send of a warp in the held mask (the
  // check), and a pick of a head marked as it arrived at t+1 (the bin).
  output logic                             kheld,
  output logic                             kmark
);
  `include "dec_fn.svh"
  logic [1:0] sl_ptr;
  logic [NO-1:0] sl_cc;
  logic [NT-1:0] sl_flag;
  logic [NT*NT-1:0] sl_older;
  logic [NT-1:0] kx;
  logic [NT*DEC_W_QS-1:0] qs;
  logic [NT*DEC_W_XN-1:0] xn;
  logic [NT*DEC_W_SM-1:0] sm;
  logic [NT*NH*WE-1:0] hd;
  // The controls' flips of the heads dec_emit takes: hdgate's bit 0, and
  // lstx's list entry 0 (bit 0 of lst).
  logic [NT*NH*WE-1:0] hdf, hlf;
  dec_entry_t lx;
  always_comb begin
    lx = '0;
    lx.lst = 64'(ctl[3]);
  end
  assign hdf = {NT*NH{{(WE-1){1'b0}}, ctl[2]}};
  assign hlf = {NT*NH{lx}};
  logic [NT*NH*ccv_params_pkg::CCV_W_WARP_ID-1:0] hw;
  for (genvar k = 0; k < NT; k++) begin : g_s
    logic [NO-1:0] cr;
    assign cr = (k == 2) ? (sl_cc ^ NO'(ctl[0])) : sl_cc;
    dec_slot #(.S(k)) u_slot (
      .dec_core_clk, .rst_n, .kill_valid, .kill_warp_mask,
      .fv(fv[2*k +: 2]), .fp0(fp[2*k]), .fp1(fp[2*k + 1]),
      .sl_ptr_cd02h(sl_ptr), .sl_cc_cd01h(cr), .sl_flag_cd02h(sl_flag),
      .sl_older_cd02h(sl_older), .sl_sm_cd02h(sm),
      .fcr(fcr[2*k +: 2]),
      .sm_cd02h(sm[k*DEC_W_SM +: DEC_W_SM]), .kx_cd02h(kx[k]), .qs_cd02h(qs[k*DEC_W_QS +: DEC_W_QS]), .xn_cd01h(xn[k*DEC_W_XN +: DEC_W_XN]),
      .hd_cd02h(hd[k*NH*WE +: NH*WE]),
      .hw_cd02h(hw[k*NH*ccv_params_pkg::CCV_W_WARP_ID +: NH*ccv_params_pkg::CCV_W_WARP_ID]),
      .hcnt_cd02h(hcnt[4*k +: 4]), .ne_cd02h(ne[k])
    );
  end
  dec_emit u_emit (
    .dec_core_clk, .rst_n,
    .kill_valid(kill_valid && !ctl[1]), .kill_warp_mask,
    .sm_cd02h(sm), .kx_cd02h(kx), .qs_cd02h(qs), .xn_cd01h(xn), .hd_cd02h(hd ^ hdf ^ hlf),
    .hw_cd02h(hw), .sl_ptr_cd02h(sl_ptr), .sl_cc_cd01h(sl_cc), .sl_flag_cd02h(sl_flag),
    .sl_older_cd02h(sl_older),
    .uop_valid, .uop_payload, .uop_credit, .uop_stall('0)
  );
  assign cv = u_emit.cv_cd04h;
  assign cc = u_emit.cc_cd01h;
  assign ptr = sl_ptr;

  // The copies' checker (D13 (6), (10)).
  logic [NT-1:0] same;
  for (genvar k = 0; k < NT; k++) begin : g_cmp
    // A slot's tables load under its maps' gate (cm_en): they are
    // dec_emit's the cycle after it.
    logic ctg;
    always_ff @(posedge dec_core_clk) ctg <= g_s[k].u_slot.cm_en_cd01h;
    assign same[k] = g_s[k].u_slot.po_cd02h == u_emit.sel_cd02h.pop[k*3 +: 3] &&
                     (!ctg || g_s[k].u_slot.ctq_cd02h == u_emit.ct_cd02h) &&
                     g_s[k].u_slot.smi_cd02h == g_s[k].u_slot.smp_cd02h &&
                     g_s[k].u_slot.fss_cd02h == u_emit.fl_cd02h[k] &&
                     g_s[k].u_slot.g_cn[0].fsg_cd02h == u_emit.fl_cd02h[k] &&
                     g_s[k].u_slot.g_cnp[0].fqg_cd02h == u_emit.fl_cd02h[k];
  end
  always @(posedge dec_core_clk) begin
    if (u_emit.rstd_cr02h_n)
      assert (same == '1) else $error("dec_sel_copy: a dec_slot's pop, credit view or flag differs from dec_emit's, or its map's copies differ (%b)", same);
  end

  // dec_emit's gated heads (D15 (1)): each head E picks holds the entry its
  // dec_slot offered at X2, an ungated shadow's. Control hdgate (ctl[2])
  // flips a bit of every head dec_emit takes.
  logic [NT*NH*WE-1:0] hs;
  always_ff @(posedge dec_core_clk) hs <= hd ^ hlf;
  for (genvar s = 0; s < NO; s++) begin : g_hdc
    always @(posedge dec_core_clk) begin
      for (int h = 0; h < NT*NH; h++)
        if (u_emit.rstd_cr02h_n && u_emit.oh_cd03h[s][h])
          assert (u_emit.hd_cd03h[h*WE +: WE] == hs[h*WE +: WE])
            else $error("dec_emit_hd: output slot %0d picks head %0d, whose gated entry is not X2's", s, h);
    end
  end
  // dec_emit_lst (D15 (2)): each head E picks carries its mask's list.
  for (genvar s = 0; s < NO; s++) begin : g_lst
    always @(posedge dec_core_clk) begin
      for (int h = 0; h < NT*NH; h++)
        if (u_emit.rstd_cr02h_n && u_emit.oh_cd03h[s][h])
          assert (dec_lst_ok(u_emit.hd_cd03h[h*WE +: WE]))
            else $error("dec_emit_lst: output slot %0d picks head %0d, whose index list is not its mask's", s, h);
    end
  end

  // dec_emit_kill_held (D15 (3)): from the clear (t+2) through the ack, E
  // sends no warp the held mask names (dec_slot 0's: km in the clear's
  // cycle, then hm; every dec_slot holds the same).
  localparam int WEP = ccv_prov_pkg::CCV_P_W_FETCH_EPOCH;
  localparam int WW = ccv_params_pkg::CCV_W_WARP_ID;
  localparam int WL = WW + WEP;
  logic [31:0] hmk;
  assign hmk = g_s[0].u_slot.kc_cd00h ? g_s[0].u_slot.km_cd00h : g_s[0].u_slot.hm_cd00h;
  always_comb begin
    kheld = 1'b0;
    for (int s = 0; s < NO; s++)
      kheld = kheld | (u_emit.rstd_cr02h_n && u_emit.want_cd03h[s] &&
                       hmk[u_emit.ld_cd03h[s*WL + WEP +: WW]]);
  end
  // The bin: E picks a head marked killed that arrived at t+1's edge (its
  // slot's heads changed then: pf or ar), the cycle the mask landed.
  logic [NT*NH-1:0] kl_ld;
  always_ff @(posedge dec_core_clk)
    for (int h = 0; h < NT*NH; h++)
      kl_ld[h] <= u_emit.kl_cd00h && (u_emit.pf_cd03h[h / NH] || u_emit.ar_cd03h[h / NH]);
  always_comb begin
    kmark = 1'b0;
    for (int s = 0; s < NO; s++)
      kmark = kmark | ((u_emit.oh_cd03h[s] & u_emit.kd_cd03h & kl_ld) != '0);
  end
endmodule
