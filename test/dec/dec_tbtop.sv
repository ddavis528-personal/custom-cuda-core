//===-- dec_tbtop.sv - DEC's bench top: ccv_dec, its ports flat, the checks -===//
//
// Wraps rtl/dec/ccv_dec.sv (four dec_slots, dec_emit, dec_ctl, the gate,
// the CSR header and the kill; built with CCV_DEC_BENCH_CTL, so tp_ctl
// selects the controls below, and CCV_CHECK) for test/dec/dec_tb.cpp,
// which holds the ports to the DEC model, cycle by cycle. Its ports flat;
// the checks below read ccv_dec's children by hierarchy. Not a unit.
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
  input  logic                             dec_core_clk,   // ccv_dec's core_clk, ungated
  input  logic                             rst_n,
  input  logic                             kill_valid,
  input  logic [31:0]                      kill_warp_mask,
  input  logic [ccv_prov_pkg::CCV_P_W_KILL_EPOCH-1:0] kill_epoch,
  input  logic                             fwake,
  output logic                             kill_ack,
  output logic [ccv_prov_pkg::CCV_P_W_KILL_EPOCH-1:0] kill_ack_epoch,
  output logic                             uop_wake,
  output logic                             quiesced,
  input  logic [2*NT-1:0]                  fv,
  input  ccv_fet_dec_instr_t [2*NT-1:0]    fp,
  output logic [2*NT-1:0]                  fcr,
  output logic [NO-1:0]                    uop_valid,
  output logic [NO*WU-1:0]                 uop_payload,
  input  logic [NO-1:0]                    uop_credit,
  input  logic [5:0]                       ctl,
  input  logic                             cg_hold,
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
  output logic [3:0]                       rxc,
  // The gate: shut for the coming edge, and the bin, a kill_valid that
  // finds it shut (DEC rev 92 (2)).
  output logic                             gated,
  output logic                             gkill
);
  `include "dec_fn.svh"
  localparam int LAT = ccv_params_pkg::CCV_LAT_HOP;
  logic [1:0] sl_ptr;
  logic [NT*NH*WE-1:0] hd;
  logic [NT-1:0] bzs;
  logic clk_gated;
  ccv_dec u_dec (
    .core_clk(dec_core_clk), .rst_n,
    .kill_valid, .kill_warp_mask, .kill_epoch, .kill_ack, .kill_ack_epoch,
    .csr_valid(1'b0), .csr_req('0), .csr_rsp(), .csr_credit(),
    .fet_dec_instr_s0_valid(fv[0]), .fet_dec_instr_s0_payload(fp[0]), .fet_dec_instr_s0_credit(fcr[0]), .fet_dec_instr_s0_stall(),
    .fet_dec_instr_s1_valid(fv[1]), .fet_dec_instr_s1_payload(fp[1]), .fet_dec_instr_s1_credit(fcr[1]), .fet_dec_instr_s1_stall(),
    .fet_dec_instr_s2_valid(fv[2]), .fet_dec_instr_s2_payload(fp[2]), .fet_dec_instr_s2_credit(fcr[2]), .fet_dec_instr_s2_stall(),
    .fet_dec_instr_s3_valid(fv[3]), .fet_dec_instr_s3_payload(fp[3]), .fet_dec_instr_s3_credit(fcr[3]), .fet_dec_instr_s3_stall(),
    .fet_dec_instr_s4_valid(fv[4]), .fet_dec_instr_s4_payload(fp[4]), .fet_dec_instr_s4_credit(fcr[4]), .fet_dec_instr_s4_stall(),
    .fet_dec_instr_s5_valid(fv[5]), .fet_dec_instr_s5_payload(fp[5]), .fet_dec_instr_s5_credit(fcr[5]), .fet_dec_instr_s5_stall(),
    .fet_dec_instr_s6_valid(fv[6]), .fet_dec_instr_s6_payload(fp[6]), .fet_dec_instr_s6_credit(fcr[6]), .fet_dec_instr_s6_stall(),
    .fet_dec_instr_s7_valid(fv[7]), .fet_dec_instr_s7_payload(fp[7]), .fet_dec_instr_s7_credit(fcr[7]), .fet_dec_instr_s7_stall(),
    .fet_dec_instr_wake(fwake),
    .dec_ooe_uop_s0_valid(uop_valid[0]), .dec_ooe_uop_s0_payload(uop_payload[0*WU +: WU]), .dec_ooe_uop_s0_credit(uop_credit[0]), .dec_ooe_uop_s0_stall(1'b0),
    .dec_ooe_uop_s1_valid(uop_valid[1]), .dec_ooe_uop_s1_payload(uop_payload[1*WU +: WU]), .dec_ooe_uop_s1_credit(uop_credit[1]), .dec_ooe_uop_s1_stall(1'b0),
    .dec_ooe_uop_s2_valid(uop_valid[2]), .dec_ooe_uop_s2_payload(uop_payload[2*WU +: WU]), .dec_ooe_uop_s2_credit(uop_credit[2]), .dec_ooe_uop_s2_stall(1'b0),
    .dec_ooe_uop_s3_valid(uop_valid[3]), .dec_ooe_uop_s3_payload(uop_payload[3*WU +: WU]), .dec_ooe_uop_s3_credit(uop_credit[3]), .dec_ooe_uop_s3_stall(1'b0),
    .dec_ooe_uop_s4_valid(uop_valid[4]), .dec_ooe_uop_s4_payload(uop_payload[4*WU +: WU]), .dec_ooe_uop_s4_credit(uop_credit[4]), .dec_ooe_uop_s4_stall(1'b0),
    .dec_ooe_uop_s5_valid(uop_valid[5]), .dec_ooe_uop_s5_payload(uop_payload[5*WU +: WU]), .dec_ooe_uop_s5_credit(uop_credit[5]), .dec_ooe_uop_s5_stall(1'b0),
    .dec_ooe_uop_wake(uop_wake),
    .clk_gated,
    .tp_ctl(ctl)
  );
  assign quiesced = u_dec.qsc_cd04h;
  assign sl_ptr = u_dec.sl_ptr_cd02h;
  assign hd = u_dec.hd_cd02h;
  assign bzs = u_dec.bz_cd02h;
  assign hcnt = u_dec.hcnt_cd02h;
  assign ne = u_dec.ne_cd02h;
  assign gated = clk_gated;
  assign gkill = kill_valid && clk_gated;
  // The controls' flips of the heads dec_emit takes, as ccv_dec makes
  // them (hdgate's bit 0, lstx's list entry 0), for the ungated shadow.
  logic [NT*NH*WE-1:0] hlf;
  dec_entry_t lx;
  always_comb begin
    lx = '0;
    lx.lst = 64'(ctl[3]);
  end
  assign hlf = {NT*NH{lx}};
  // dec_ctl_ka_copy (DEC rev 96 (P)): ccv_dec's ack counter, loaded at kvq
  // with LAT + 2, equals each dec_slot's, loaded a cycle later at its own
  // flop of kvq (kc) with LAT + 1, in every cycle but kc's, where it is
  // LAT + 2. Control kax (ctl[4]): ccv_dec loads one more.
  for (genvar k = 0; k < NT; k++) begin : g_ka
    always_ff @(posedge dec_core_clk)
      if (u_dec.u_emit.rstd_cr02h_n)
        assert (u_dec.kill_detect_ka_cd02h == (u_dec.g_s[k].u_slot.kc_cd00h ? 3'(LAT + 2)
                                                : 3'(u_dec.g_s[k].u_slot.ka_cd00h)))
          else $error("dec_ctl_ka_copy: ccv_dec's ack counter differs from dec_slot %0d's", k);
  end
  // --cg mode (cg_hold): ccv_common_clk's override holds the gate open, so
  // each child's scenarios see every edge (idle above all, where the gate
  // would sleep), as RCU's children's own benches do. ccv_dec's own flops
  // are on core_clk either way.
  always @(cg_hold)
    if (cg_hold) force u_dec.u_cg.cg_override = 1'b1;
    else release u_dec.u_cg.cg_override;
  assign cv = u_dec.u_emit.cv_cd04h;
  assign cc = u_dec.u_emit.cc_cd01h;
  assign ptr = sl_ptr;

  // The copies' checker (D13 (6), (10)).
  logic [NT-1:0] same;
  for (genvar k = 0; k < NT; k++) begin : g_cmp
    // A slot's tables load under its maps' gate (ct_en): they are
    // dec_emit's the cycle after it.
    logic ctg;
    always_ff @(posedge dec_core_clk) ctg <= u_dec.g_s[k].u_slot.ct_en_cd01h;
    assign same[k] = u_dec.g_s[k].u_slot.po_cd02h == u_dec.u_emit.sel_cd02h.pop[k*3 +: 3] &&
                     (!ctg || u_dec.g_s[k].u_slot.ctq_cd02h == u_dec.u_emit.ct_cd02h) &&
                     u_dec.g_s[k].u_slot.fss_cd02h == u_dec.u_emit.fl_cd02h[k] &&
                     u_dec.g_s[k].u_slot.g_cn[0].fsg_cd02h == u_dec.u_emit.fl_cd02h[k];
  end
  always @(posedge dec_core_clk) begin
    if (u_dec.u_emit.rstd_cr02h_n)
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
    assign cqe[k] = {u_dec.g_s[k].u_slot.pso_cd02h[2], u_dec.g_s[k].u_slot.pso_cd02h[1],
                     u_dec.g_s[k].u_slot.pso_cd02h[0] && u_dec.u_emit.fl_cd02h[k],
                     u_dec.g_s[k].u_slot.pso_cd02h[0] && !u_dec.u_emit.fl_cd02h[k]};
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
          assign eq[g] = u_dec.g_s[r].u_slot.g_rs[k].g_oth.g_gr[g].cqx_cd02h == cqe[k];
        end
        assign rxs[r][k] = eq == '1 && u_dec.g_s[r].u_slot.smr_cd02h[k] == u_dec.g_s[k].u_slot.smi_cd02h;
      end
    end
    logic [NRG-1:0] eqe;
    for (genvar g = 0; g < NRG; g++) begin : g_ge
      assign eqe[g] = u_dec.u_emit.g_rx[k].g_gr[g].cn_cd02h == cqe[k];
    end
    assign rxs[NT][k] = eqe == '1 && u_dec.u_emit.smv_cd02h[k*DEC_W_SM +: DEC_W_SM] == u_dec.g_s[k].u_slot.smi_cd02h;
    // The bin: dec_emit's selection of slot k's candidate, the slot offering head 0.
    assign rxb[k] = u_dec.u_emit.g_rx[k].g_gr[0].cn_cd02h & {4{u_dec.g_s[k].u_slot.smi_cd02h.v0}};
  end
  always_comb begin
    rxc = '0;
    for (int k = 0; k < NT; k++) rxc = rxc | rxb[k];
  end
  always @(posedge dec_core_clk) begin
    if (u_dec.u_emit.rstd_cr02h_n)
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
        if (u_dec.u_emit.rstd_cr02h_n && u_dec.u_emit.oh_cd03h[s][h])
          assert (u_dec.u_emit.hd_cd03h[h*WE +: WE] == hs[h*WE +: WE])
            else $error("dec_emit_hd: output slot %0d picks head %0d, whose gated entry is not X2's", s, h);
    end
  end
  // dec_emit_lst (D15 (2)): each head E picks carries its mask's list.
  for (genvar s = 0; s < NO; s++) begin : g_lst
    always @(posedge dec_core_clk) begin
      for (int h = 0; h < NT*NH; h++)
        if (u_dec.u_emit.rstd_cr02h_n && u_dec.u_emit.oh_cd03h[s][h])
          assert (dec_lst_ok(u_dec.u_emit.hd_cd03h[h*WE +: WE]))
            else $error("dec_emit_lst: output slot %0d picks head %0d, whose index list is not its mask's", s, h);
    end
  end

  // dec_emit_kill_held (D15 (3)): from the clear (t+2) through the ack, E
  // sends no warp the held mask names (dec_slot 0's: kmq in the clear's
  // cycle, then hm; every dec_slot holds the same).
  localparam int WEP = ccv_prov_pkg::CCV_P_W_FETCH_EPOCH;   // the uop's lead epoch
  localparam int WW = ccv_params_pkg::CCV_W_WARP_ID;
  localparam int WL = WW + WEP;
  logic [31:0] hmk;
  assign hmk = u_dec.g_s[0].u_slot.kc_cd00h ? u_dec.kill_detect_km_cd02h[0] : u_dec.g_s[0].u_slot.hm_cd00h;
  always_comb begin
    kheld = 1'b0;
    for (int s = 0; s < NO; s++)
      kheld = kheld | (u_dec.u_emit.rstd_cr02h_n && u_dec.u_emit.want_cd03h[s] &&
                       hmk[u_dec.u_emit.ld_cd03h[s*WL + WEP +: WW]]);
  end
  // The bin: E picks a head marked killed that arrived at t+1's edge (its
  // slot's heads changed then: pf or ar), the cycle the mask landed.
  logic [NT*NH-1:0] kl_ld;
  always_ff @(posedge dec_core_clk)
    for (int h = 0; h < NT*NH; h++)
      kl_ld[h] <= u_dec.u_emit.kvq && (u_dec.u_emit.pf_cd03h[h / NH] || u_dec.u_emit.ar_cd03h[h / NH]);
  always_comb begin
    kmark = 1'b0;
    for (int s = 0; s < NO; s++)
      kmark = kmark | ((u_dec.u_emit.oh_cd03h[s] & u_dec.u_emit.kd_cd03h & kl_ld) != '0);
  end
endmodule
