// check-cg fixtures: modules with no state of their own between a parent and
// a child that has a unit (SI-31). RST-1 and RST-2 trust such a module's
// reset port only as a pass-through: its reset reaches nothing but its
// children's trusted reset ports, recursively. cg_fx_wire and cg_fx_wire2
// (cg_fx_wire nested) are pass-throughs; the rest are not: the reset into
// logic (cg_fx_wire_bad), onto a child's data pin (cg_fx_wire_pin), out of a
// port (cg_fx_wire_out), or a flop of its own (cg_fx_wire_ff).
// tools/check-cg.py --selftest.
module cg_fx_wire (
  input  logic        clk,
  input  logic        rst,
  input  logic        in_v,
  input  logic [15:0] in_d,
  output logic        out_v,
  output logic [15:0] out_d
);
  cg_fx_good u_g (.clk(clk), .rst(rst), .in_v(in_v), .in_d(in_d), .out_v(out_v), .out_d(out_d));
endmodule

module cg_fx_wire2 (
  input  logic        clk,
  input  logic        rst,
  input  logic        in_v,
  input  logic [15:0] in_d,
  output logic        out_v,
  output logic [15:0] out_d
);
  cg_fx_wire u_w (.clk(clk), .rst(rst), .in_v(in_v), .in_d(in_d), .out_v(out_v), .out_d(out_d));
endmodule

module cg_fx_wire_bad (
  input  logic        clk,
  input  logic        rst,
  input  logic        in_v,
  input  logic [15:0] in_d,
  output logic        out_v,
  output logic [15:0] out_d
);
  cg_fx_good u_g (.clk(clk), .rst(rst), .in_v(in_v & ~rst), .in_d(in_d), .out_v(out_v),
                  .out_d(out_d));
endmodule

module cg_fx_wire_pin (
  input  logic        clk,
  input  logic        rst,
  input  logic [15:0] in_d,
  output logic        out_v,
  output logic [15:0] out_d
);
  cg_fx_good u_g (.clk(clk), .rst(rst), .in_v(rst), .in_d(in_d), .out_v(out_v), .out_d(out_d));
endmodule

module cg_fx_wire_out (
  input  logic        clk,
  input  logic        rst,
  input  logic        in_v,
  input  logic [15:0] in_d,
  output logic        out_v,
  output logic [15:0] out_d,
  output logic        rst_o
);
  assign rst_o = rst;
  cg_fx_good u_g (.clk(clk), .rst(rst), .in_v(in_v), .in_d(in_d), .out_v(out_v), .out_d(out_d));
endmodule

module cg_fx_wire_ff (
  input  logic        clk,
  input  logic        rst,
  input  logic        in_v,
  input  logic [15:0] in_d,
  output logic        out_v,
  output logic [15:0] out_d,
  output logic        v_q
);
  always_ff @(posedge clk) v_q <= in_v;
  cg_fx_good u_g (.clk(clk), .rst(rst), .in_v(in_v), .in_d(in_d), .out_v(out_v), .out_d(out_d));
endmodule
