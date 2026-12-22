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

// AR 601: cg_fx_rst2j's own .tp.txt lists another port (tp_rst2 only in a
// comment), so cg_fx_rst2u, which leaves tp_rst2 unconnected, is held; and
// cg_fx_rst2v, one listed cut (u_a's tp_rst) and one unlisted (u_b's
// tp_rst2), is held too.
module cg_fx_rst2j (
  input  logic        clk,
  input  logic        tp_rst2,
  input  logic        in_v,
  input  logic [15:0] in_d,
  output logic        out_v,
  output logic [15:0] out_d
);
  cg_fx_good u_kid (.clk(clk), .rst(tp_rst2), .in_v(in_v), .in_d(in_d), .out_v(out_v),
                    .out_d(out_d));
endmodule

module cg_fx_rst2u (
  input  logic        clk,
  input  logic        rst,
  input  logic        in_v,
  input  logic [15:0] in_d,
  output logic        out_v,
  output logic [15:0] out_d
);
  cg_fx_rst2j u_blk (.clk(clk), .tp_rst2(), .in_v(in_v), .in_d(in_d), .out_v(out_v),
                     .out_d(out_d));
endmodule

module cg_fx_rst2v (
  input  logic        clk,
  input  logic        rst,
  input  logic        in_v,
  input  logic [15:0] in_d,
  output logic        out_v,
  output logic [15:0] out_d,
  output logic        out_v2,
  output logic [15:0] out_d2
);
  cg_fx_rst2i u_a (.clk(clk), .tp_rst(), .in_v(in_v), .in_d(in_d), .out_v(out_v),
                   .out_d(out_d));
  cg_fx_rst2j u_b (.clk(clk), .tp_rst2(), .in_v(in_v), .in_d(in_d), .out_v(out_v2),
                   .out_d(out_d2));
endmodule

// Q-37 (the full run's OOE): an interim top whose clock gate resets from
// its rst and every other child from tp_rst, as ccv_ooe's u_cg does. The
// level has two reset ports; cg_fx_rst2x leaves tp_rst unconnected, so
// the block is unmeasured, the cut names u_blk's tp_rst, and the
// exemption holds (cg_fx_rst2k.tp.txt lists it). cg_fx_rst2y wires both
// from rst and measures 1.
module cg_fx_rst2k (
  input  logic        clk,
  input  logic        rst,
  input  logic        tp_rst,
  input  logic        in_v,
  input  logic [15:0] in_d,
  output logic        out_v,
  output logic [15:0] out_d,
  output logic        aux_v,
  output logic [15:0] aux_d
);
  cg_fx_good u_cg  (.clk(clk), .rst(rst), .in_v(in_v), .in_d(in_d), .out_v(aux_v),
                    .out_d(aux_d));
  cg_fx_good u_kid (.clk(clk), .rst(tp_rst), .in_v(in_v), .in_d(in_d), .out_v(out_v),
                    .out_d(out_d));
endmodule

module cg_fx_rst2x (
  input  logic        clk,
  input  logic        rst,
  input  logic        in_v,
  input  logic [15:0] in_d,
  output logic        out_v,
  output logic [15:0] out_d,
  output logic        aux_v,
  output logic [15:0] aux_d
);
  cg_fx_rst2k u_blk (.clk(clk), .rst(rst), .tp_rst(), .in_v(in_v), .in_d(in_d),
                     .out_v(out_v), .out_d(out_d), .aux_v(aux_v), .aux_d(aux_d));
endmodule

module cg_fx_rst2y (
  input  logic        clk,
  input  logic        rst,
  input  logic        in_v,
  input  logic [15:0] in_d,
  output logic        out_v,
  output logic [15:0] out_d,
  output logic        aux_v,
  output logic [15:0] aux_d
);
  cg_fx_rst2k u_blk (.clk(clk), .rst(rst), .tp_rst(rst), .in_v(in_v), .in_d(in_d),
                     .out_v(out_v), .out_d(out_d), .aux_v(aux_v), .aux_d(aux_d));
endmodule
