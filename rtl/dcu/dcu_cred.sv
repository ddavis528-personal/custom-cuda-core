//===-- dcu_cred.sv - DCU's entry-credit returns to MIU, ccv_dcu_miu_cred -===//
//
// Spec: docs/design-snapshots/dcu-spec.md (live: CCV per-block architecture
//       specs, DCU tab, "MA's Phase 2"); MA-25 (the returns, one bit a bank
//       of each kind) and MA 636 (2) (this child: DI-278 (2)).
//
// One instance. Each bank's dcu_bctl returns an entry credit (ent_ret) and
// each bank's dcu_bstd a store-data credit (std_ret), each a flop's pulse.
// ccv_dcu_miu_cred carries the 16 bits with one valid, the OR of them. The
// OR may not sit in the parent between its children (nothing straight
// through, NGD-5, no exception: MA 636 (2)), so it sits here, in front of
// this module's flops: 16 return flops and the valid's, 17. The channel's
// valid leads its payload by a cycle (the lead, then the landing), so the
// valid is driven from its flop and the payload from a second stage of 16,
// loaded the cycle the valid leads. The valid reaches MIU a cycle after
// its sources' flops and the payload two; both kinds are hard reservations
// (MA-25), so the cycles cost only the credit pool's round trip, and the
// model takes the same two (sim/dcu/dcu_block.cpp, cred_dly_, cred_snd_).
//
// The first stage is written every cycle: a return's arrival is an input,
// so no enable from this module's own flops can name it (CG-5). Those 17
// capture credit-return pulses, waived with "credit": true and charged to
// the block's 2% (Daniel's ruling on RI-14), as dcu_rarb's crf_q. The
// second stage's enable is the valid's flop, pl_en_cc05h (CG-1).
//
// The reference is the DCU model's send of ccv_dcu_miu_cred, and
// test/dcu/cred_tb.cpp holds this module to a value model of it.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK dcu_core_clk
`define CCV_RST rst_r01h
module dcu_cred #(
  parameter  int NB = ccv_params_pkg::CCV_DCU_BANKS                   // banks, 8
) (
  input  logic             dcu_core_clk,
  input  logic             rst_n,
  // The sources' return pulses, each from its module's flop.
  input  logic [NB-1:0]    er_cc04h,       // dcu_bctl[b].ent_ret_cc04h
  input  logic [NB-1:0]    sr_cc04h,       // dcu_bstd[b].ret_cc05h (its frame)
  // ccv_dcu_miu_cred: the valid and the payload {ent_ret, std_ret}.
  output logic             cv_cc05h,       // dcu_miu_cred_valid (the lead)
  output logic [NB-1:0]    ent_cc06h,      // payload.ent_ret (the landing)
  output logic [NB-1:0]    std_cc06h       // payload.std_ret
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge dcu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- The returns and their valid, captured every cycle (CG-5) ----------
  logic          cv_q_cc05h;
  logic [NB-1:0] ent_q_cc05h, std_q_cc05h;
  logic          cv_d_cc04h;
`ifdef CCV_CTL_CRED_ENT_ONLY   // the control: the valid sees only the entry returns
  assign cv_d_cc04h = |er_cc04h;
`else
  assign cv_d_cc04h = |er_cc04h || |sr_cc04h;
`endif
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      cv_q_cc05h  <= 1'b0;
      ent_q_cc05h <= '0;
      std_q_cc05h <= '0;
    end else begin
      cv_q_cc05h  <= cv_d_cc04h;
      ent_q_cc05h <= er_cc04h;
      std_q_cc05h <= sr_cc04h;
    end
  end
  assign cv_cc05h = cv_q_cc05h;

  // ---- The payload, landing the cycle after the valid --------------------
  logic          pl_en_cc05h;
  logic [NB-1:0] ent_q_cc06h, std_q_cc06h;
  assign pl_en_cc05h = cv_q_cc05h;
  always_ff @(posedge dcu_core_clk) begin
    if (pl_en_cc05h) begin
      ent_q_cc06h <= ent_q_cc05h;
      std_q_cc06h <= std_q_cc05h;
    end
  end
  assign ent_cc06h = ent_q_cc06h;
  assign std_cc06h = std_q_cc06h;

  // The valid names a return, and every return has its valid.
  `CCV_ASSERT(cred_valid_is_or, cv_q_cc05h == (|ent_q_cc05h || |std_q_cc05h))

endmodule
`undef CCV_CLK
`undef CCV_RST
