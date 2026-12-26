//===-- ccv_dec.sv - DEC's block top: the gate, the kill and its children ---===//
//
// Spec: CCV per-block architecture specs, DEC tab, D13 (1), (4), (9) and
// item 11 step 5, as DEC rev 92 (FA rev 178, on EI-44) and DEC rev 96 (FA
// rev 181, on EI-47, (P)) rule them.
//
// An INTERIM top (rtl/dec/ccv_dec.tp.txt lists its test port, tp_ctl): it
// is not yet ccv_links.rtl_tops' DEC, so both hosts keep DEC's DPI shell
// and params/links.json's no_flop entry for dec stands until the swap.
//
// CONTENTS. Four dec_slots (one per tier-1 slot, two fet_dec slots each),
// dec_emit and dec_ctl, wired (D13 (1): the parent only wires), and on the
// ungated clock (CCV-L22), the block's own flops:
//   - u_cg, the block's gate (ccv_common_clk), waking on fet_dec_instr_wake
//     and kill_valid; quiesced from dec_ctl; the thresholds and the
//     override from the CSR header (CG_LIVE).
//   - the CSR header (ccv_common_csr_hdr, CSR_TYPE_DEC, CG_LIVE 1, OWN 0),
//     its STATUS.idle dec_ctl's quiesced.
//   - the kill detector (DEC rev 92 (2)): kill_valid's flop (kvq, t+1,
//     written every cycle), and under it, held to the next kill, the warp
//     mask, a kept copy per child that reads it (each dec_slot, dec_emit:
//     kmq, t+2), and the epoch (kep, the ack's port copy).
//   - the ack (DEC rev 96 (P)): the counter ka, loaded at kvq with LAT + 2
//     and counted down (its kept copy kac for dec_ctl's quiesced, read
//     there as data); the ack level, set as ka reaches 2 and dropped by
//     kill_valid in its D (an ungated flop's data, not an enable: CG-5),
//     so it is low from kill_valid + 1 and high from kill_valid + 3 + LAT,
//     the model's ack_at (sim/dec/dec_core.cpp), with its port copy.
//     Each dec_slot's own ka, counted from its own flop of kvq (kc, t+2),
//     equals this one but in kc's cycle (the bench's dec_ctl_ka_copy).
//   - the inbound wake's flop (wkq), dec_ctl's.
//
// Clock gating (ccv_dec's own flops). The five masks and the epoch are one
// gate, under kvq; ka, kac and the ack's epoch another, enabled by the
// reset, kvq or a running count (ka != 0, its own flop): LAT + 3 cycles a
// kill. The reset's two flops, kvq, wkq and the
// ack's two flops, 6, are written every cycle, within the module's
// allowance of fewer than 8; nothing more goes there without FA (DEC rev
// 96).
//
// The bench's controls (test/dec/dec_tbtop.sv, test/dec/dec_tb.cpp) need
// logic between the children, so they are built only under
// CCV_DEC_BENCH_CTL, where tp_ctl selects them; without it tp_ctl is read
// by nothing and the children are wired straight. CCV_MUT_DEC_NO_KILL_WAKE
// (the gated-kill control, DEC rev 92 (2)) drops kill_valid from the wake:
// dec_kill_wake must fail. CCV_MUT_DEC_QUIESCE_HELD (dec_ctl; the
// gated-occupancy control, DEC rev 98) lets quiesced ignore what the slots
// hold: dec_gated_empty must fail.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`include "ccv_interfaces.svh"
`include "ccv_csr_pkg.sv"
`include "dec_types.svh"
`include "dec_sel.svh"            // DEC_NT, DEC_NO and the widths
`define CCV_CLK core_clk
`define CCV_RST rst_r02h
module ccv_dec (
  `include "ccv_dec_ports.svh"
  ,input  logic [5:0] tp_ctl
);
  localparam int NT  = DEC_NT;
  localparam int NO  = DEC_NO;
  localparam int NH  = DEC_NHS;
  localparam int NI  = 2 * NT;
  localparam int NW  = 32;
  localparam int WE  = $bits(dec_entry_t);
  localparam int WU  = $bits(ccv_dec_ooe_uop_t);
  localparam int WW  = ccv_params_pkg::CCV_W_WARP_ID;
  localparam int WKE = ccv_prov_pkg::CCV_P_W_KILL_EPOCH;
  localparam int LAT = ccv_params_pkg::CCV_LAT_HOP;   // FET's sends in flight after the clear
  localparam int KAW = $clog2(LAT + 3);
  localparam int NWAKE = 2;                            // fet_dec_instr, kill
  localparam int CG_HW = ccv_prov_pkg::CCV_CG_HYST_W;
  if (LAT < 1) begin : g_lat
    $error("ccv_dec: the ack is set a cycle ahead (ka at 2), so LAT is at least 1");
  end

  // ---- The block's clock gate ---------------------------------------------
  logic dec_core_clk, cg_gated_cd01h, qsc_cd04h;
  logic cg_ovr_cd01h;
  logic [CG_HW-1:0] hyst_q_cd01h, hyst_s_cd01h;
  logic [NWAKE-1:0] wake_cd00h;
`ifdef CCV_MUT_DEC_NO_KILL_WAKE
  assign wake_cd00h = {1'b0, fet_dec_instr_wake};
`else
  assign wake_cd00h = {kill_valid, fet_dec_instr_wake};
`endif
  // The reset's first stage (below, with the detector) feeds the gate and
  // the CSR header, which flop it once more: they leave reset in the same
  // cycle as every other flop here (RST-2).
  logic kill_detect_rst_cd01h_n;
  ccv_common_clk #(.NWAKE(NWAKE)) u_cg (
    .clk         (core_clk),
    .rst_n       (kill_detect_rst_cd01h_n),
    .quiesced    (qsc_cd04h),
    .stalled     (1'b0),
    .hyst_quiesce(hyst_q_cd01h),
    .hyst_stall  (hyst_s_cd01h),
    .wake        (wake_cd00h),
    .cg_override (cg_ovr_cd01h),
    .te          (1'b0),
    .gclk        (dec_core_clk),
    .gated       (cg_gated_cd01h)
  );
`ifdef CCV_CHECK
  assign clk_gated = cg_gated_cd01h;
`endif

  // ---- The CSR slot: the header alone (OWN 0), on the ungated clock --------
  // DEC has no CSRs of its own: words 0-3 are the header's, CG_CTRL live,
  // every word past 3 an err. STATUS.idle is dec_ctl's quiesced.
  localparam int HDR_HW = ccv_csr_pkg::CSR_HDR_CG_CTRL_HYST_QUIESCE_W;
  logic hdr_own_v_cd02h;
  logic [ccv_prelim_pkg::CCV_L_W_CSR_WORD+ccv_params_pkg::CCV_W_CSR:0] hdr_own_req_cd02h;
  /* verilator lint_off PINCONNECTEMPTY */
  ccv_common_csr_hdr #(
    .BLK_TYPE(ccv_csr_pkg::CSR_TYPE_DEC),
    .INST    (0),
    .CG_LIVE (1'b1),
    .OWN     (1'b0)
  ) u_csr_hdr (
    .clk         (core_clk),
    .rst_n       (kill_detect_rst_cd01h_n),
    .csr_valid   (csr_valid),
    .csr_req     (csr_req),
    .csr_rsp     (csr_rsp),
    .csr_credit  (csr_credit),
    .own_v       (hdr_own_v_cd02h),
    .own_req     (hdr_own_req_cd02h),
    .own_done    (1'b0),
    .own_rdata   ('0),
    .own_err     (1'b0),
    .idle        (qsc_cd04h),
    .cg_override (cg_ovr_cd01h),
    .hyst_quiesce(hyst_q_cd01h),
    .hyst_stall  (hyst_s_cd01h)
  );
  /* verilator lint_on PINCONNECTEMPTY */

  // ---- The kill detector, the ack and the inbound wake (core_clk) ----------
  // The reset's two stages (RST-1) sit with the detector's valid: every
  // flop here resets from the second, the same cycle as the children's
  // (kill_detect_rst_cd01h_n is declared above u_cg, which reads it).
  (* keep *) logic kill_detect_rstd_cd02h_n;
  logic rst_r02h;
  assign rst_r02h = !kill_detect_rstd_cd02h_n;
  logic kill_detect_v_cd01h, wake_detect_fw_cd01h;
  always_ff @(posedge core_clk) begin
    kill_detect_rst_cd01h_n  <= rst_n;
    kill_detect_rstd_cd02h_n <= kill_detect_rst_cd01h_n;
    kill_detect_v_cd01h      <= kill_valid;
    wake_detect_fw_cd01h     <= fet_dec_instr_wake;
  end
  // Two gates. The masks and the epoch, under kvq (RCU's form, AR 338):
  // no reset, since every reader resets what it enables, held to the next
  // kill. The counter, its copy and the ack's epoch, under the reset, kvq
  // or a running count, the epoch taken from the mask gate's at every
  // enabled edge: kvq's edge takes the old one, the next the kill's, two
  // cycles ahead of the ack (DEC rev 96 (P)). The masks cannot join the
  // counter's gate: a hold inside it is a feedback mux (CCV-L25), whose
  // enable is kvq's all the same.
  logic kill_detect_km_en_cd01h;
  assign kill_detect_km_en_cd01h = kill_detect_v_cd01h;
  logic [WKE-1:0] kill_detect_ep_cd02h;                  // the kill's epoch, held
  (* keep *) logic [NW-1:0] kill_detect_km_cd02h [NT + 1]; // a kept copy per reader: dec_slot k, dec_emit (NT)
  always_ff @(posedge core_clk) begin
    if (kill_detect_km_en_cd01h) begin
      kill_detect_ep_cd02h <= kill_epoch;
      for (int k = 0; k <= NT; k++) kill_detect_km_cd02h[k] <= kill_warp_mask;
    end
  end
  (* keep *) logic [KAW-1:0] kill_detect_ka_cd02h;       // and kac: each copy kept, or synthesis merges them
  (* keep *) logic [KAW-1:0] kill_detect_kac_cd02h;      // dec_ctl's kept copy
  (* keep *) logic [WKE-1:0] kill_detect_kep_cd03h;      // the ack's epoch, the port's
  logic kill_detect_ka_en_cd02h;
  assign kill_detect_ka_en_cd02h = rst_r02h | kill_detect_v_cd01h | (kill_detect_ka_cd02h != '0);
  // The count's load: LAT + 2 (the kax control, CCV_DEC_BENCH_CTL
  // tp_ctl[4]: one more, so it differs from each dec_slot's).
  logic [KAW-1:0] kal_cd00h;
`ifdef CCV_DEC_BENCH_CTL
  assign kal_cd00h = KAW'(LAT + 2) + KAW'(tp_ctl[4]);
`else
  assign kal_cd00h = KAW'(LAT + 2);
`endif
  logic [KAW-1:0] kan_cd02h;
  assign kan_cd02h = rst_r02h ? '0 : kill_detect_v_cd01h ? kal_cd00h : kill_detect_ka_cd02h - KAW'(1);
  always_ff @(posedge core_clk) begin
    if (kill_detect_ka_en_cd02h) begin
      kill_detect_ka_cd02h  <= kan_cd02h;
      kill_detect_kac_cd02h <= kan_cd02h;
      kill_detect_kep_cd03h <= rst_r02h ? '0 : kill_detect_ep_cd02h;
    end
  end
  // The ack: set as the count reaches 2 (no new kill behind it), held,
  // dropped by kill_valid itself; and its port copy.
  logic aset_cd02h;
  assign aset_cd02h = !kill_detect_v_cd01h && kill_detect_ka_cd02h == KAW'(2);
  (* keep *) logic kill_detect_ack_cd03h;     // the held level, read here
  (* keep *) logic kill_detect_ackp_cd03h;    // its port copy (NGD-7)
  logic acn_cd02h;
  assign acn_cd02h = !rst_r02h && !kill_valid && (kill_detect_ack_cd03h || aset_cd02h);
  always_ff @(posedge core_clk) begin
    kill_detect_ack_cd03h  <= acn_cd02h;
    kill_detect_ackp_cd03h <= acn_cd02h;
  end
  assign kill_ack = kill_detect_ackp_cd03h;
  assign kill_ack_epoch = kill_detect_kep_cd03h;
  `CCV_ASSERT(dec_ack_copy, kill_detect_ack_cd03h == kill_detect_ackp_cd03h &&
                            kill_detect_ka_cd02h == kill_detect_kac_cd02h)
`ifdef CCV_CHECK
  // The gated kill (DEC rev 92 (2)): every edge from the one that ends
  // kvq's cycle through the ack's count reaches the children, whose own
  // flops of kvq clear, hold the mask and count (kill_valid's wake holds
  // the gate open through T + WAKE_LAT + 2; ka is 0 from T + LAT + 4).
  `CCV_ASSERT(dec_kill_wake, !(kill_detect_v_cd01h || kill_detect_ka_cd02h != '0) || !cg_gated_cd01h)
`endif

  // ---- The fet_dec slots, flat ---------------------------------------------
  logic [NI-1:0] fv_cd00h;
  ccv_fet_dec_instr_t fp_cd00h [NI];
  logic [NI-1:0] fcr_cd01h;
  assign fv_cd00h = {fet_dec_instr_s7_valid, fet_dec_instr_s6_valid, fet_dec_instr_s5_valid,
                     fet_dec_instr_s4_valid, fet_dec_instr_s3_valid, fet_dec_instr_s2_valid,
                     fet_dec_instr_s1_valid, fet_dec_instr_s0_valid};
  assign fp_cd00h[0] = fet_dec_instr_s0_payload;
  assign fp_cd00h[1] = fet_dec_instr_s1_payload;
  assign fp_cd00h[2] = fet_dec_instr_s2_payload;
  assign fp_cd00h[3] = fet_dec_instr_s3_payload;
  assign fp_cd00h[4] = fet_dec_instr_s4_payload;
  assign fp_cd00h[5] = fet_dec_instr_s5_payload;
  assign fp_cd00h[6] = fet_dec_instr_s6_payload;
  assign fp_cd00h[7] = fet_dec_instr_s7_payload;

  // ---- The children ----------------------------------------------------------
  logic [1:0] sl_ptr_cd02h;
  logic [NO-1:0] sl_cc_cd01h;
  logic [NT-1:0] sl_flag_cd02h;
  logic [NT*NT-1:0] sl_older_cd02h;
  logic [NT-1:0] kx_cd02h;
  logic [NT*DEC_W_QS-1:0] qs_cd02h;
  logic [NT*DEC_W_XN-1:0] xn_cd01h;
  logic [NT*4*DEC_W_SM-1:0] sm_cd02h;
  logic [NT*DEC_NSN-1:0] smn_cd02h;
  logic [NT-1:0] bz_cd02h, ne_cd02h;
  logic [NT*NH*WE-1:0] hd_cd02h;
  logic [NT*NH*WW-1:0] hw_cd02h;
  logic [4*NT-1:0] hcnt_cd02h;
  // The controls' perturbations (CCV_DEC_BENCH_CTL): copy (tp_ctl[0],
  // slot 2's copy of the credit view), killx ([1], kvq hidden from
  // dec_emit), hdgate ([2], a bit of each head dec_emit takes), lstx ([3],
  // list entry 0's low bit of each), quietx ([5], dec_emit's busy hidden
  // from dec_ctl).
  logic [NT*NO-1:0] cr_cd01h;
  logic kve_cd01h;
  logic [NT*NH*WE-1:0] hde_cd02h;
  logic ebz_cd03h, ebq_cd03h;
`ifdef CCV_DEC_BENCH_CTL
  dec_entry_t lx_cd00h;
  always_comb begin
    lx_cd00h = '0;
    lx_cd00h.lst = 64'(tp_ctl[3]);
  end
  for (genvar k = 0; k < NT; k++) begin : g_cr
    assign cr_cd01h[k*NO +: NO] = (k == 2) ? (sl_cc_cd01h ^ NO'(tp_ctl[0])) : sl_cc_cd01h;
  end
  assign kve_cd01h = kill_detect_v_cd01h && !tp_ctl[1];
  assign hde_cd02h = hd_cd02h ^ {NT*NH{{(WE-1){1'b0}}, tp_ctl[2]}} ^ {NT*NH{lx_cd00h}};
  assign ebq_cd03h = ebz_cd03h && !tp_ctl[5];
`else
  assign cr_cd01h = {NT{sl_cc_cd01h}};
  assign kve_cd01h = kill_detect_v_cd01h;
  assign hde_cd02h = hd_cd02h;
  assign ebq_cd03h = ebz_cd03h;
`endif
  for (genvar k = 0; k < NT; k++) begin : g_s
    dec_slot #(.S(k)) u_slot (
      .dec_core_clk, .rst_n, .kvq(kill_detect_v_cd01h), .kill_warp_mask, .kmq(kill_detect_km_cd02h[k]),
      .fv(fv_cd00h[2*k +: 2]), .fp0(fp_cd00h[2*k]), .fp1(fp_cd00h[2*k + 1]),
      .sl_ptr_cd02h, .sl_cc_cd01h(cr_cd01h[k*NO +: NO]), .sl_flag_cd02h,
      .sl_older_cd02h, .sl_sm_cd02h(sm_cd02h), .sl_smn_cd02h(smn_cd02h), .sl_bz_cd02h(bz_cd02h),
      .fcr(fcr_cd01h[2*k +: 2]),
      .sm_cd02h(sm_cd02h[k*4*DEC_W_SM +: 4*DEC_W_SM]), .smn_cd02h(smn_cd02h[k*DEC_NSN +: DEC_NSN]),
      .bz_cd02h(bz_cd02h[k]), .kx_cd02h(kx_cd02h[k]), .qs_cd02h(qs_cd02h[k*DEC_W_QS +: DEC_W_QS]),
      .xn_cd01h(xn_cd01h[k*DEC_W_XN +: DEC_W_XN]),
      .hd_cd02h(hd_cd02h[k*NH*WE +: NH*WE]),
      .hw_cd02h(hw_cd02h[k*NH*WW +: NH*WW]),
      .hcnt_cd02h(hcnt_cd02h[4*k +: 4]), .ne_cd02h(ne_cd02h[k])
    );
  end
  logic [NO-1:0] uv_cd03h, ucr_cd00h, ust_cd00h;
  logic [NO*WU-1:0] up_cd03h;
  assign ucr_cd00h = {dec_ooe_uop_s5_credit, dec_ooe_uop_s4_credit, dec_ooe_uop_s3_credit,
                      dec_ooe_uop_s2_credit, dec_ooe_uop_s1_credit, dec_ooe_uop_s0_credit};
  assign ust_cd00h = {dec_ooe_uop_s5_stall, dec_ooe_uop_s4_stall, dec_ooe_uop_s3_stall,
                      dec_ooe_uop_s2_stall, dec_ooe_uop_s1_stall, dec_ooe_uop_s0_stall};
  dec_emit u_emit (
    .dec_core_clk, .rst_n,
    .kvq(kve_cd01h), .kmq(kill_detect_km_cd02h[NT]), .kill_warp_mask,
    .sm_cd02h, .smn_cd02h, .kx_cd02h, .qs_cd02h, .xn_cd01h, .hd_cd02h(hde_cd02h),
    .hw_cd02h, .ne_cd02h, .sl_ptr_cd02h, .sl_cc_cd01h, .sl_flag_cd02h, .sl_older_cd02h,
    .ebz_cd03h,
    .uop_valid(uv_cd03h), .uop_payload(up_cd03h), .uop_credit(ucr_cd00h), .uop_stall(ust_cd00h)
  );
  logic uwk_cd03h;
  dec_ctl #(.NT(NT), .KAW(KAW)) u_ctl (
    .dec_core_clk, .rst_n, .kvq_cd01h(kill_detect_v_cd01h), .kac_cd02h(kill_detect_kac_cd02h),
    .wkq_cd01h(wake_detect_fw_cd01h), .fv_cd00h, .ne_cd02h, .bz_cd02h, .ebz_cd03h(ebq_cd03h),
    .uop_wake_cd03h(uwk_cd03h), .quiesced_cd04h(qsc_cd04h)
  );

  // ---- The block's outputs: every one from a child's flop, or a constant -----
  assign fet_dec_instr_s0_credit = fcr_cd01h[0];
  assign fet_dec_instr_s1_credit = fcr_cd01h[1];
  assign fet_dec_instr_s2_credit = fcr_cd01h[2];
  assign fet_dec_instr_s3_credit = fcr_cd01h[3];
  assign fet_dec_instr_s4_credit = fcr_cd01h[4];
  assign fet_dec_instr_s5_credit = fcr_cd01h[5];
  assign fet_dec_instr_s6_credit = fcr_cd01h[6];
  assign fet_dec_instr_s7_credit = fcr_cd01h[7];
  // DEC never stalls an inbound slot: its credits are the flow control.
  assign fet_dec_instr_s0_stall = 1'b0;
  assign fet_dec_instr_s1_stall = 1'b0;
  assign fet_dec_instr_s2_stall = 1'b0;
  assign fet_dec_instr_s3_stall = 1'b0;
  assign fet_dec_instr_s4_stall = 1'b0;
  assign fet_dec_instr_s5_stall = 1'b0;
  assign fet_dec_instr_s6_stall = 1'b0;
  assign fet_dec_instr_s7_stall = 1'b0;
  assign dec_ooe_uop_s0_valid = uv_cd03h[0];
  assign dec_ooe_uop_s1_valid = uv_cd03h[1];
  assign dec_ooe_uop_s2_valid = uv_cd03h[2];
  assign dec_ooe_uop_s3_valid = uv_cd03h[3];
  assign dec_ooe_uop_s4_valid = uv_cd03h[4];
  assign dec_ooe_uop_s5_valid = uv_cd03h[5];
  assign dec_ooe_uop_s0_payload = up_cd03h[0*WU +: WU];
  assign dec_ooe_uop_s1_payload = up_cd03h[1*WU +: WU];
  assign dec_ooe_uop_s2_payload = up_cd03h[2*WU +: WU];
  assign dec_ooe_uop_s3_payload = up_cd03h[3*WU +: WU];
  assign dec_ooe_uop_s4_payload = up_cd03h[4*WU +: WU];
  assign dec_ooe_uop_s5_payload = up_cd03h[5*WU +: WU];
  assign dec_ooe_uop_wake = uwk_cd03h;
  // Trace ids (CCV_TRACE) are not carried: every _tid output is 0.
`ifdef CCV_TRACE
  assign dec_ooe_uop_s0_tid = '0;
  assign dec_ooe_uop_s1_tid = '0;
  assign dec_ooe_uop_s2_tid = '0;
  assign dec_ooe_uop_s3_tid = '0;
  assign dec_ooe_uop_s4_tid = '0;
  assign dec_ooe_uop_s5_tid = '0;
`endif
`ifdef CCV_CHECK
  // The pointer under the gate (DEC rev 98): it steps only on a cycle some
  // tier-1 slot holds an entry, so it is the model's through a sleep only
  // if no slot holds one on a gated cycle.
  `CCV_ASSERT(dec_gated_empty, !cg_gated_cd01h || ne_cd02h == '0)
`endif

endmodule
`undef CCV_CLK
`undef CCV_RST
