// check-ngd fixture: parameter-keyed port budgets (RI-86, TI-702), the
// child. Its own file, so a parent's read takes it -lib, a leaf whose
// instances carry their overrides, as ccv_common_cr_dst is taken. y is
// straight from a flop at F 0 (as a no_flop end's credit) and one gate after
// its flops at F 1 (as a flopped end's credit from logic).
// tools/check-ngd.py --selftest.
module ngd_fx_psrc #(parameter bit F = 1'b1) (
  input  logic       clk,
  input  logic [1:0] d,
  output logic       y
);
  logic [1:0] q;
  always_ff @(posedge clk) q <= d;
  if (F) begin : g_logic
    assign y = q[0] & q[1];
  end else begin : g_flop
    logic y_q;
    always_ff @(posedge clk) y_q <= d[0] & d[1];
    assign y = y_q;
  end
endmodule
