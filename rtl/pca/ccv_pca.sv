//===-- ccv_pca.sv - the PCA block: its modules, wired ----------------------===//
//
// Spec: docs/design-snapshots/pca-spec.md (live: the per-block specs, PCA
//       tab), its Sidebands (CSR, Wake, Clock) and Clock gating;
//       docs/pca-rtl-partition.md, section 1 (the parent wires its
//       children); docs/rtl-coding-style.md, CCV-L22 (a block runs on its
//       own gated clock; the wake detector).
//
// The block's top: the generated port list (rtl/top/ports/ccv_pca_ports.svh,
// the stub's, so the swap is a file-list change), its clock gate and its
// modules. No logic sits here between children: every net is a wire, a
// concatenation, a replication or a constant, but the one wake detector
// CCV-L22 allows (ce_alert's change, below).
//
// CHILDREN.
//   u_cg   ccv_common_clk: gates core_clk once; pca_eng runs on its gclk
//          (pca_core_clk). quiesced is pca_csr's qsc_cp06h (a flop: nothing
//          in flight in pca_eng or pca_csr and no input landing); stalled 0 (PCA never waits on
//          a stall alone). The hysteresis and the override from the
//          header's CG_CTRL (Q-47).
//   u_hdr  ccv_common_csr_hdr: the CSR slot's one responder (TI-801 (d)),
//          on core_clk: BLK_ID, CG_CTRL and STATUS (idle = qsc_cp06h), and
//          every word from 4 on handed to u_err (own_v, own_req); the
//          answer (own_done, own_rdata, own_err) comes from u_pcsr.
//   u_err  ccv_common_err (N = 16, ROW_W = AW = 9, SYN_W = R = 9; BASE 4,
//          the window's first own word, 0x10): on core_clk, so its counters
//          and log answer the host while pca_eng sleeps. Instance i = b*NSL
//          + s (bank b, slice s): its lead is bank b's ecl, its flag ecv[i],
//          its ue slice s's ecu, its row the read's SRAM address eca (one
//          read a cycle for both banks: R9), its syndrome slice s's.
//          ce_alert goes to pca_eng's cru_err sender.
//   u_eng  pca_eng: everything else (pca-rtl-partition.md section 2).
//   u_pcsr pca_csr, on pca_core_clk (CCV-L22): PCA's own counters (words 9
//          to 12: CNT_SAVES, CNT_RESTORES, CNT_CE, CNT_UE; params/csr_map.json
//          rev 2), counted from pca_eng's done and ECC events; the answer
//          to the header for every own word, u_err's but for its own four;
//          and the block's quiesced flop: pca_eng's flop-sourced part
//          (its qsc flop, with its kept copies of kme and as), the inputs pca_eng's
//          quiesced reads (from the ports, not through pca_eng) and its
//          own work. u_err's done comes three cycles after own_v, and
//          u_pcsr answers two cycles on, inside the wake's hold (through
//          own_v + 6), with its quiesced low from the cycle after it takes
//          u_err's done.
//
// WAKES (pca-spec, Wake and Clock gating): the three inbound channel wakes
// (rcu_pca_mig, fet_pca_mig, rau_pca_mig), a CSR request to u_err (for its
// injection, above), kill_valid in its own cycle
// (RAU's broadcast carries no wake: pca_eng takes a kill whose edge was
// gated a cycle late, from its epoch, PI-26), and a change of ce_alert.
// ce_alert is a level from u_err's flop that a host's CSR write can move
// while pca_eng sleeps (ERR_CTRL's threshold, a CE_COUNT clear), so its
// change is an edge this top detects on core_clk: wake_detect_alert holds
// the level, wake_detect_chg the change a cycle on. The gate opens the edge
// after next, and pca_eng holds its quiesced level low while cea differs
// from the level it last sent (qbz), so a change is sent late, never lost.
// Every other wake is a wire.
//
// The ECC events reach u_err from pca_eng's flops on the gated clock: the
// lead is a pulse, and pca_eng's quiesced level is low through the read
// pipe (qrd: v1..v4), so the gate never closes on a lead held high.
//
// RESET (AR-598, CCV_RST_LAT = 2; PCA tab, Reset depth; RST-1, RST-2): rst_n
// is flopped once here, on core_clk, in two plain (* keep *) copies, one per
// child clock: core_rst_r01h_n for the core_clk children (u_cg, u_hdr, u_err)
// and pca_rst_r01h_n for the pca_core_clk ones (u_eng, u_pcsr), each a wire to
// its children's rst_n. Each child flops it once more, so every endpoint of
// the block takes reset two cycles after the top's rst_n. Two copies, not one
// per child: the five ungated copies took the block over its 2% (check-cg's
// block budget, 244 of 242.6); two leave it at 241.
//
// OPEN (PI-30): PCA as an RTL top (the links' no_flop, the SV-hosted flow,
// the gate's scope; TI-827).
//
// INJECTION (pca-spec, CSR: ERR_CTRL's INJECT): u_err's inj_go, a one-cycle
// pulse on core_clk naming instance k, three cycles after its CSR request
// is handed over (own_v), and inj_two, a level held past it, go to pca_eng,
// which flips data bit 0 (and 1 with two) of instance k's next write. The
// handover is a wake, so the gate opens pca_eng's edges through the pulse
// and the level's read a cycle on (ccv_common_clk holds a wake six edges).
//===----------------------------------------------------------------------===//
`include "ccv_interfaces.svh"

module ccv_pca (
  `include "ccv_pca_ports.svh"
);
  localparam int K     = 128;                             // a code word's data bits
  localparam int R     = $clog2(K + $clog2(K) + 1) + 1;   // its check bits, 9
  localparam int NSL   = ccv_params_pkg::CCV_W_DATA / K;  // slices, 8 a bank
  localparam int NB    = 2;                               // banks
  localparam int NI    = NB * NSL;                        // SRAM instances, 16
  localparam int AW    = 9;                               // a bank's address (264 words)
  localparam int NWAKE = 6;
  localparam int CG_HW = ccv_prov_pkg::CCV_CG_HYST_W;

  // ---- The reset's first stage (AR-598): a kept copy per child -------------
  (* keep *) logic core_rst_r01h_n, pca_rst_r01h_n;
  always_ff @(posedge core_clk) begin
    core_rst_r01h_n <= rst_n;
    pca_rst_r01h_n  <= rst_n;
  end

  // ---- The clock gate ------------------------------------------------------
  logic pca_core_clk, cg_gated_cp03h, qsc_cp06h, wake_detect_chg_cp03h;
  logic cg_ovr_cp03h;
  logic [CG_HW-1:0] hyst_q_cp03h, hyst_s_cp03h;
  logic own_v_cp01h;   // u_hdr's handover to u_err: a wake (INJECTION)
  logic [NWAKE-1:0] wake_cp03h;
  // The mutants (test/pca/run-formal.sh, fv_top's controls) rewire it.
`ifdef CCV_MUT_PCA_NO_FET_WAKE
  assign wake_cp03h = {own_v_cp01h, wake_detect_chg_cp03h, kill_valid, rau_pca_mig_wake, 1'b0, rcu_pca_mig_wake};
`elsif CCV_MUT_PCA_NO_OWN_WAKE
  assign wake_cp03h = {1'b0, wake_detect_chg_cp03h, kill_valid, rau_pca_mig_wake, fet_pca_mig_wake, rcu_pca_mig_wake};
`elsif CCV_MUT_PCA_ALERT_MISWIRED
  assign wake_cp03h = {own_v_cp01h, cg_ovr_cp03h, kill_valid, rau_pca_mig_wake, fet_pca_mig_wake, rcu_pca_mig_wake};
`else
  assign wake_cp03h = {own_v_cp01h, wake_detect_chg_cp03h, kill_valid, rau_pca_mig_wake, fet_pca_mig_wake, rcu_pca_mig_wake};
`endif
  ccv_common_clk #(.NWAKE(NWAKE)) u_cg (
    .clk         (core_clk),
    .rst_n       (core_rst_r01h_n),
    .quiesced    (qsc_cp06h),
    .stalled     (1'b0),
    .hyst_quiesce(hyst_q_cp03h),
    .hyst_stall  (hyst_s_cp03h),
    .wake        (wake_cp03h),
    .cg_override (cg_ovr_cp03h),
    .te          (1'b0),
    .gclk        (pca_core_clk),
    .gated       (cg_gated_cp03h)
  );
`ifdef CCV_CHECK
  assign clk_gated = cg_gated_cp03h;
`endif

  // ---- The wake detector (CCV-L22): ce_alert's change, on core_clk -----------
  // Both written every cycle, in the module's allowance (2 flops); no reset:
  // u_err's alert is 0 out of its reset, and a change it reads from the
  // uninitialised level is one spare wake.
  logic ce_alert_cp01h, wake_detect_alert_cp02h;
  always_ff @(posedge core_clk) begin
    wake_detect_alert_cp02h <= ce_alert_cp01h;
    wake_detect_chg_cp03h  <= ce_alert_cp01h ^ wake_detect_alert_cp02h;
  end

  // ---- The CSR slot: the header, and ccv_common_err as its own words ---------
  localparam int CAW = ccv_prelim_pkg::CCV_L_W_CSR_WORD;
  localparam int CDW = ccv_params_pkg::CCV_W_CSR;
  logic           own_done_cp05h, own_err_cp05h;
  logic [CAW+CDW:0] own_req_cp02h;
  logic [CDW-1:0] own_rdata_cp07h;
  logic [CDW+1:0] err_rsp_cp02h;
  ccv_common_csr_hdr #(.BLK_TYPE(ccv_csr_pkg::CSR_TYPE_PCA), .INST(0), .CG_LIVE(1'b1), .OWN(1'b1)) u_hdr (
    .clk         (core_clk),
    .rst_n       (core_rst_r01h_n),
    .csr_valid   (csr_valid),
    .csr_req     (csr_req),
    .csr_rsp     (csr_rsp),
    .csr_credit  (csr_credit),
    .own_v       (own_v_cp01h),
    .own_req     (own_req_cp02h),
    .own_done    (own_done_cp05h),
    .own_rdata   (own_rdata_cp07h),
    .own_err     (own_err_cp05h),
    .idle        (qsc_cp06h),
    .cg_override (cg_ovr_cp03h),
    .hyst_quiesce(hyst_q_cp03h),
    .hyst_stall  (hyst_s_cp03h)
  );

  // ---- The ECC events: pca_eng's flops, fanned out per instance --------------
  logic [NB-1:0]      ecl_cp03h;
  logic [NI-1:0]      ecv_cp03h;
  logic [NSL-1:0]     ecu_cp03h;
  logic [AW-1:0]      eca_cp03h;
  logic [NSL*R-1:0]   ecs_cp03h;
  logic [NI-1:0]      ev_lead_cp03h, ev_ue_cp03h;
  logic [NI*AW-1:0]   ev_row_cp03h;
  logic [NI*R-1:0]    ev_syn_cp03h;
  logic [NI-1:0]      igo_cp01h;   // u_err's inj_go and inj_two, to pca_eng
  logic               ito_cp01h;
  assign ev_lead_cp03h = {{NSL{ecl_cp03h[1]}}, {NSL{ecl_cp03h[0]}}};
  assign ev_ue_cp03h   = {NB{ecu_cp03h}};
  assign ev_row_cp03h  = {NI{eca_cp03h}};
  assign ev_syn_cp03h  = {NB{ecs_cp03h}};
  /* verilator lint_off PINCONNECTEMPTY */
  ccv_common_err #(.N(NI), .ROW_W(AW), .SYN_W(R), .BASE(4)) u_err (
    .clk       (core_clk),
    .rst_n     (core_rst_r01h_n),
    .ev_lead   (ev_lead_cp03h),
    .ev_v      (ecv_cp03h),
    .ev_ue     (ev_ue_cp03h),
    .ev_hit    ({NI{1'b0}}),
    .ev_row    (ev_row_cp03h),
    .ev_syn    (ev_syn_cp03h),
    .csr_v     (own_v_cp01h),
    .csr_req   (own_req_cp02h),
    .csr_rsp   (err_rsp_cp02h),
    .csr_credit(),
    .ce_alert  (ce_alert_cp01h),
    .inj_go    (igo_cp01h),
    .inj_two   (ito_cp01h)
  );
  /* verilator lint_on PINCONNECTEMPTY */

  // ---- pca_eng ---------------------------------------------------------------
  logic eowk_cp03h, qse_cp03h, aso_cp02h;
  logic [1:0] kmo_cp02h;
  logic [1:0] keo_cp01h;              // pca_eng's kill_epoch entry flop, kept copy
  logic       fvo_cp01h;              // pca_eng's fet_pca_mig_valid entry flop, kept copy
  assign pca_cru_err_wake = eowk_cp03h;
  /* verilator lint_off PINCONNECTEMPTY */
  pca_eng u_eng (
    .pca_core_clk        (pca_core_clk),
    .rst_n               (pca_rst_r01h_n),
    .rv_cp00h            (rcu_pca_mig_valid),
    .rp_cp01h            (rcu_pca_mig_payload),
    .rcr_cp03h           (rcu_pca_mig_credit),
    .cv_cp00h            (rau_pca_mig_valid),
    .cp_cp01h            (rau_pca_mig_payload),
    .cw_cp00h            (rau_pca_mig_wake),
    .ccr_cp01h           (rau_pca_mig_credit),
    .fdp_cp01h           (fet_pca_mig_payload),
    .fdcr_cp02h          (fet_pca_mig_credit),
    .mov_cp03h           (pca_rcu_mig_valid),
    .mop_cp03h           (pca_rcu_mig_payload),
    .mocr_cp01h          (pca_rcu_mig_credit),
    .fov_cp03h           (pca_fet_mig_valid),
    .fop_cp03h           (pca_fet_mig_payload),
    .focr_cp01h          (pca_fet_mig_credit),
    .mowk_cp03h          (pca_rcu_mig_wake),
    .fowk_cp03h          (pca_fet_mig_wake),
    .dowk_cp03h          (pca_rau_mig_done_wake),
    .eowk_cp03h          (eowk_cp03h),
    .ecl_cp03h           (ecl_cp03h),
    .ecv_cp03h           (ecv_cp03h),
    .ecu_cp03h           (ecu_cp03h),
    .eca_cp03h           (eca_cp03h),
    .ecs_cp03h           (ecs_cp03h),
    .dov_cp03h           (pca_rau_mig_done_valid),
    .dop_cp03h           (pca_rau_mig_done_payload),
    .docr_cp01h          (pca_rau_mig_done_credit),
    .eov_cp03h           (pca_cru_err_valid),
    .eop_cp03h           (pca_cru_err_payload),
    .eocr_cp01h          (pca_cru_err_credit),
    .cea_cp01h           (ce_alert_cp01h),
    .kv_cp00h            (kill_valid),
    .km_cp00h            (kill_warp_mask),
    .ke_cp00h            (kill_epoch),
    .kill_ack_cp03h      (kill_ack),
    .kill_ack_epoch_cp03h(kill_ack_epoch),
    .fv_cp00h            (fet_pca_mig_valid),
    .qsc_cp03h           (qse_cp03h),
    .kmo_cp02h           (kmo_cp02h),
    .aso_cp02h           (aso_cp02h),
    .keo_cp01h           (keo_cp01h),
    .fvo_cp01h           (fvo_cp01h),
    .igo_cp01h           (igo_cp01h),
    .ito_cp01h           (ito_cp01h)
  );
  /* verilator lint_on PINCONNECTEMPTY */

  // ---- pca_csr: the own counters, the own words' answer, and quiesced -------
  // After u_err: it takes u_err's answer and own_req, and answers the
  // header for every own word (words 9 to 12 its counters', the rest
  // u_err's as given). Its quiesced flop is the block's.
  pca_csr #(.N(NI)) u_pcsr (
    .pca_core_clk(pca_core_clk),
    .rst_n       (pca_rst_r01h_n),
    .oq_cp03h    (own_req_cp02h),
    .ers_cp03h   (err_rsp_cp02h),
    .od_cp05h    (own_done_cp05h),
    .ord_cp07h   (own_rdata_cp07h),
    .oer_cp05h   (own_err_cp05h),
    .dv_cp03h    (pca_rau_mig_done_valid),
    .dd_cp03h    (pca_rau_mig_done_payload[1]),
    .el_cp03h    (ev_lead_cp03h),
    .evv_cp03h   (ecv_cp03h),
    .evu_cp03h   (ev_ue_cp03h),
    .qs_cp03h    (qse_cp03h),
    .kmo_cp02h   (kmo_cp02h),
    .aso_cp02h   (aso_cp02h),
    .rv_cp00h    (rcu_pca_mig_valid),
    .cv_cp00h    (rau_pca_mig_valid),
    .cw_cp00h    (rau_pca_mig_wake),
    .kv_cp00h    (kill_valid),
    .fvc_cp01h   (fvo_cp01h),
    .kec_cp01h   (keo_cp01h),
    .cea_cp01h   (ce_alert_cp01h),
    .qsc_cp06h   (qsc_cp06h)
  );

  // ---- The block's other outputs: constants ----------------------------------
  // PCA stalls no sender (every inbound channel is credited) and reads no
  // stall (its senders wait on credits alone).
  assign rcu_pca_mig_stall = 1'b0;
  assign fet_pca_mig_stall = 1'b0;
  assign rau_pca_mig_stall = 1'b0;
`ifdef CCV_TRACE
  assign pca_rcu_mig_tid = '0;
  assign pca_fet_mig_tid = '0;
  assign pca_rau_mig_done_tid = '0;
  assign pca_cru_err_tid = '0;
`endif
endmodule
