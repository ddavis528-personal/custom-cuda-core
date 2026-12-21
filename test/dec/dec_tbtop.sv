//===-- dec_tbtop.sv - DEC's datapath bench top: four dec_slots, dec_emit ---===//
//
// Wraps rtl/dec/dec_slot.sv (one per tier-1 slot) and rtl/dec/dec_emit.sv,
// wired as ccv_dec will wire them (D13 (1): the parent only wires), for
// test/dec/dec_tb.cpp, which holds the ports to the DEC model, cycle by
// cycle. Not a unit; the units are its children.
//
// The selection copies' checker (D13 (6), (10); D14 (4)): every cycle
// each dec_slot's pop, its own flag and its copy of the credit view ((c1): the tables
// its candidates and its composition read) equal dec_emit's. Each
// receiver's copies of the other slots' pops and flags, and the maps it
// selects with them, are held to theirs below (dec_rx_copy, DEC rev 77
// (i)). Its negative control, ctl[0], perturbs slot 2's copy of the
// credit view (bit 0), which the checker must catch. ctl[1] hides the kill
// (kvq) from dec_emit (control killx), which then marks no head killed and sends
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
  input  logic [ccv_prov_pkg::CCV_P_W_FETCH_EPOCH-1:0] kill_epoch,
  input  logic                             fwake,
  output logic                             kill_ack,
  output logic [ccv_prov_pkg::CCV_P_W_FETCH_EPOCH-1:0] kill_ack_epoch,
  output logic                             uop_wake,
  output logic                             quiesced,
  input  logic [2*NT-1:0]                  fv,
  input  ccv_fet_dec_instr_t [2*NT-1:0]    fp,
  output logic [2*NT-1:0]                  fcr,
  output logic [NO-1:0]                    uop_valid,
  output logic [NO*WU-1:0]                 uop_payload,
  input  logic [NO-1:0]                    uop_credit,
  input  logic [5:0]                       ctl,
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
  output logic                             kmark,
  // The receivers' candidate bins (DEC rev 77 (i)): a receiver selected
  // candidate c of a slot offering head 0 (any receiver, any slot).
  output logic [3:0]                       rxc
);
  `include "dec_fn.svh"
  logic [1:0] sl_ptr;
  logic [NO-1:0] sl_cc;
  logic [NT-1:0] sl_flag;
  logic [NT*NT-1:0] sl_older;
  logic [NT-1:0] kx;
  logic [NT*DEC_W_QS-1:0] qs;
  logic [NT*DEC_W_XN-1:0] xn;
  logic [NT*4*DEC_W_SM-1:0] sm;
  logic [NT*DEC_NSN-1:0] smn;
  logic [NT-1:0] bzs;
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
  // ccv_dec's kill detector (DEC rev 92 (2)): kill_valid's flop (kvq,
  // written every cycle) and the mask flopped under it (kmq, t+2, held to
  // the next kill). Each child takes kvq, the wire's mask and kmq.
  // And the inbound wake's flop (wkq) and the epoch under kvq (keq).
  logic kvq, wkq;
  logic [31:0] kmq;
  logic [ccv_prov_pkg::CCV_P_W_FETCH_EPOCH-1:0] keq;
  always_ff @(posedge dec_core_clk) begin
    kvq <= kill_valid;
    wkq <= fwake;
    if (kvq) begin
      kmq <= kill_warp_mask;
      keq <= kill_epoch;
    end
  end
  for (genvar k = 0; k < NT; k++) begin : g_s
    logic [NO-1:0] cr;
    assign cr = (k == 2) ? (sl_cc ^ NO'(ctl[0])) : sl_cc;
    dec_slot #(.S(k)) u_slot (
      .dec_core_clk, .rst_n, .kvq, .kill_warp_mask, .kmq,
      .fv(fv[2*k +: 2]), .fp0(fp[2*k]), .fp1(fp[2*k + 1]),
      .sl_ptr_cd02h(sl_ptr), .sl_cc_cd01h(cr), .sl_flag_cd02h(sl_flag),
      .sl_older_cd02h(sl_older), .sl_sm_cd02h(sm), .sl_smn_cd02h(smn), .sl_bz_cd02h(bzs),
      .fcr(fcr[2*k +: 2]),
      .sm_cd02h(sm[k*4*DEC_W_SM +: 4*DEC_W_SM]), .smn_cd02h(smn[k*DEC_NSN +: DEC_NSN]), .bz_cd02h(bzs[k]), .kx_cd02h(kx[k]), .qs_cd02h(qs[k*DEC_W_QS +: DEC_W_QS]), .xn_cd01h(xn[k*DEC_W_XN +: DEC_W_XN]),
      .hd_cd02h(hd[k*NH*WE +: NH*WE]),
      .hw_cd02h(hw[k*NH*ccv_params_pkg::CCV_W_WARP_ID +: NH*ccv_params_pkg::CCV_W_WARP_ID]),
      .hcnt_cd02h(hcnt[4*k +: 4]), .ne_cd02h(ne[k])
    );
  end
  logic ebz, kvd;
  dec_emit u_emit (
    .dec_core_clk, .rst_n,
    .kvq(kvq && !ctl[1]), .kmq, .kill_warp_mask,
    .sm_cd02h(sm), .smn_cd02h(smn), .kx_cd02h(kx), .qs_cd02h(qs), .xn_cd01h(xn), .hd_cd02h(hd ^ hdf ^ hlf),
    .hw_cd02h(hw), .sl_ptr_cd02h(sl_ptr), .sl_cc_cd01h(sl_cc), .sl_flag_cd02h(sl_flag),
    .sl_older_cd02h(sl_older),
    .ebz_cd03h(ebz),
    .uop_valid, .uop_payload, .uop_credit, .uop_stall('0)
  );
  // dec_ctl (D13 step 4). Control kax (ctl[4]): its kvq a cycle late, so
  // its counter differs from the dec_slots' copies (dec_ctl_ka_copy).
  // Control quietx (ctl[5]): dec_emit's busy hidden from it, so it
  // reports quiesced with work or credits out (the bench's quiesced check).
  always_ff @(posedge dec_core_clk) kvd <= kvq;
  dec_ctl u_ctl (
    .dec_core_clk, .rst_n, .kvq(ctl[4] ? kvd : kvq), .keq, .wkq, .fv, .ne, .bz(bzs),
    .ebz(ebz && !ctl[5]), .kill_ack, .kill_ack_epoch, .uop_wake, .quiesced
  );
  for (genvar k = 0; k < NT; k++) begin : g_ka
    always_ff @(posedge dec_core_clk)
      if (u_emit.rstd_cr02h_n)
        assert (u_ctl.ka_cd00h == g_s[k].u_slot.ka_cd00h)
          else $error("dec_ctl_ka_copy: dec_ctl's ack counter differs from dec_slot %0d's", k);
  end
  assign cv = u_emit.cv_cd04h;
  assign cc = u_emit.cc_cd01h;
  assign ptr = sl_ptr;

  // The copies' checker (D13 (6), (10)).
  logic [NT-1:0] same;
  for (genvar k = 0; k < NT; k++) begin : g_cmp
    // A slot's tables load under its maps' gate (ct_en): they are
    // dec_emit's the cycle after it.
    logic ctg;
    always_ff @(posedge dec_core_clk) ctg <= g_s[k].u_slot.ct_en_cd01h;
    assign same[k] = g_s[k].u_slot.po_cd02h == u_emit.sel_cd02h.pop[k*3 +: 3] &&
                     (!ctg || g_s[k].u_slot.ctq_cd02h == u_emit.ct_cd02h) &&
                     g_s[k].u_slot.fss_cd02h == u_emit.fl_cd02h[k] &&
                     g_s[k].u_slot.g_cn[0].fsg_cd02h == u_emit.fl_cd02h[k];
  end
  always @(posedge dec_core_clk) begin
    if (u_emit.rstd_cr02h_n)
      assert (same == '1) else $error("dec_sel_copy: a dec_slot's pop, credit view or flag differs from dec_emit's (%b)", same);
  end

  // The receivers' copies (DEC rev 77 (i), EI-33): every cycle each
  // receiver's copy of slot k's pop and flag (one-hot over the candidates,
  // a copy per group of the map's bits) equals its source, slot k's pop
  // (pso) and dec_emit's flag, and the map it selects equals the one slot
  // k selects for itself. Its control, CCV_CTL_DEC_COPYX (a build), swaps
  // candidates 0 and 1 in slot 2's copy of slot 1's (group 0).
  localparam int NRG = DEC_NRG;
  logic [3:0] cqe [NT];
  for (genvar k = 0; k < NT; k++) begin : g_cqe
    assign cqe[k] = {g_s[k].u_slot.pso_cd02h[2], g_s[k].u_slot.pso_cd02h[1],
                     g_s[k].u_slot.pso_cd02h[0] && u_emit.fl_cd02h[k],
                     g_s[k].u_slot.pso_cd02h[0] && !u_emit.fl_cd02h[k]};
  end
  logic [NT-1:0] rxs [NT + 1];          // receiver r (NT: dec_emit), slot k
  logic [3:0] rxb [NT];
  for (genvar k = 0; k < NT; k++) begin : g_rxk
    for (genvar r = 0; r < NT; r++) begin : g_rxr
      if (r == k) begin : g_o
        assign rxs[r][k] = 1'b1;
      end else begin : g_x
        logic [NRG-1:0] eq;
        for (genvar g = 0; g < NRG; g++) begin : g_g
          assign eq[g] = g_s[r].u_slot.g_rs[k].g_oth.g_gr[g].cqx_cd02h == cqe[k];
        end
        assign rxs[r][k] = eq == '1 && g_s[r].u_slot.smr_cd02h[k] == g_s[k].u_slot.smi_cd02h;
      end
    end
    logic [NRG-1:0] eqe;
    for (genvar g = 0; g < NRG; g++) begin : g_ge
      assign eqe[g] = u_emit.g_rx[k].g_gr[g].cn_cd02h == cqe[k];
    end
    assign rxs[NT][k] = eqe == '1 && u_emit.smv_cd02h[k*DEC_W_SM +: DEC_W_SM] == g_s[k].u_slot.smi_cd02h;
    // The bin: dec_emit's selection of slot k's candidate, the slot offering head 0.
    assign rxb[k] = u_emit.g_rx[k].g_gr[0].cn_cd02h & {4{g_s[k].u_slot.smi_cd02h.v0}};
  end
  always_comb begin
    rxc = '0;
    for (int k = 0; k < NT; k++) rxc = rxc | rxb[k];
  end
  always @(posedge dec_core_clk) begin
    if (u_emit.rstd_cr02h_n)
      for (int r = 0; r <= NT; r++)
        assert (rxs[r] == '1) else $error("dec_rx_copy: receiver %0d's copy of a slot's pop or flag, or the map it selects, differs from its source (%b)", r, rxs[r]);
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
  // sends no warp the held mask names (dec_slot 0's: kmq in the clear's
  // cycle, then hm; every dec_slot holds the same).
  localparam int WEP = ccv_prov_pkg::CCV_P_W_FETCH_EPOCH;
  localparam int WW = ccv_params_pkg::CCV_W_WARP_ID;
  localparam int WL = WW + WEP;
  logic [31:0] hmk;
  assign hmk = g_s[0].u_slot.kc_cd00h ? kmq : g_s[0].u_slot.hm_cd00h;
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
      kl_ld[h] <= u_emit.kvq && (u_emit.pf_cd03h[h / NH] || u_emit.ar_cd03h[h / NH]);
  always_comb begin
    kmark = 1'b0;
    for (int s = 0; s < NO; s++)
      kmark = kmark | ((u_emit.oh_cd03h[s] & u_emit.kd_cd03h & kl_ld) != '0);
  end
endmodule
