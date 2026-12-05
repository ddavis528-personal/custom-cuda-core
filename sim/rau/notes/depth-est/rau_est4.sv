// The grid payload read with its grid one-hot flopped a cycle ahead (the
// launching context's CTA slot is known at the pick), one copy of the select
// per 64-bit field (* keep * in RTL).
module est_grid_read_oh #(parameter int W = 64 * 6)
  (input logic [8*W-1:0] pay, input logic [8*(W/64)-1:0] sel_oh, output logic [W-1:0] out);
  always_comb for (int b = 0; b < W; b++) begin
    out[b] = 1'b0;
    for (int g = 0; g < 8; g++) out[b] |= sel_oh[(b/64)*8 + g] & pay[g*W + b];
  end
endmodule
