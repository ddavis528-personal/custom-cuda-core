// check-cg fixture: RST-2 global over an interim top whose children take
// their reset from a test port (ccv_ooe's tp_ooe_rst_r00h, Q-37). Inside
// cg_fx_rst2i, u_kid (cg_fx_good) takes tp_rst. cg_fx_rst2t, the wrapper,
// leaves tp_rst unconnected: no reset path from its rst, so the block's
// depth is not measured and RESET_WHY names u_blk's tp_rst. cg_fx_rst2c,
// the control, connects it and measures 1. tools/check-cg.py --selftest.
module cg_fx_rst2i (
  input  logic        clk,
  input  logic        tp_rst,
  input  logic        in_v,
  input  logic [15:0] in_d,
  output logic        out_v,
  output logic [15:0] out_d
);
  cg_fx_good u_kid (.clk(clk), .rst(tp_rst), .in_v(in_v), .in_d(in_d), .out_v(out_v),
                    .out_d(out_d));
endmodule

module cg_fx_rst2t (
  input  logic        clk,
  input  logic        rst,
  input  logic        in_v,
  input  logic [15:0] in_d,
  output logic        out_v,
  output logic [15:0] out_d
);
  cg_fx_rst2i u_blk (.clk(clk), .tp_rst(), .in_v(in_v), .in_d(in_d), .out_v(out_v),
                     .out_d(out_d));
endmodule

module cg_fx_rst2c (
  input  logic        clk,
  input  logic        rst,
  input  logic        in_v,
  input  logic [15:0] in_d,
  output logic        out_v,
  output logic [15:0] out_d
);
  cg_fx_rst2i u_blk (.clk(clk), .tp_rst(rst), .in_v(in_v), .in_d(in_d), .out_v(out_v),
                     .out_d(out_d));
endmodule
