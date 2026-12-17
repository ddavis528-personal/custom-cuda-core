// check-ngd fixture: a cr_go beside hard macros (PI-29). The unit names
// the macros as its blackbox; cr_go_paths' structural read must be given
// them too, or it fails on the macro modules it cannot find, as pca_eng
// (16 SRAMs, a cr_dst and cr_go) did. tools/check-ngd.py --selftest.
module ngd_fx_crgo_macro (
  input  logic        clk,
  input  logic        rst,
  input  logic        a_credit,
  input  logic        a_stall,
  input  logic        in_v,
  input  logic [15:0] in_d,
  output logic        a_valid,
  output logic        out_v,
  output logic [15:0] out_d
);
  logic       aw_q, x_q;
  logic [2:0] ac_q;
  logic       a_go;
  always_ff @(posedge clk) begin
    aw_q <= ~aw_q ^ x_q;
    x_q  <= aw_q;
    ac_q <= ac_q + {2'b0, a_credit} - {2'b0, a_go};
  end
  ccv_common_cr_go #(.AVAIL("COMB"), .CW(3)) u_a (
    .want(aw_q), .stall(a_stall), .count_q(ac_q), .credit_in(a_credit), .ok_q(1'b0), .go(a_go));
  assign a_valid = a_go;
  sram_fx u_m (.clk(clk), .rst(rst), .in_v(in_v), .in_d(in_d), .out_v(out_v), .out_d(out_d));
endmodule
