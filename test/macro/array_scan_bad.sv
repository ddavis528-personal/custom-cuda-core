// check-cg's control for ccv_common_array_scan (Daniel, 2026-11-28): the
// same scan flops, but the shadow flops clocked in mission mode, sampling
// the array's inputs every cycle whatever scan_en says. check-cg must fail
// it (tb_cg_array_scan.sv, built with +define+SCAN_BAD): written every
// cycle (CG-1), and in idle they change on no cycle (CG-4).
module array_scan_bad #(
  parameter int IW = 1,
  parameter int OW = 1
) (
  input  logic          clk,
  input  logic          scan_en,
  input  logic [IW-1:0] in_d,
  input  logic [OW-1:0] rd,
  output logic [OW-1:0] inj_q
);
  (* keep *) logic [IW-1:0] shadow_q;
  (* keep *) logic [OW-1:0] inj_r;

  always_ff @(posedge clk) begin
    shadow_q <= in_d;
  end

  always_ff @(posedge clk) begin
    if (scan_en) inj_r <= rd;
  end

  assign inj_q = inj_r;
endmodule
