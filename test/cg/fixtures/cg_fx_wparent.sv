// check-cg fixture: a parent whose blackboxed children have no unit of their
// own (SI-31), each fed the parent's reset on its port rst. RST-1 trusts
// u_w and u_w2, pass-throughs to cg_fx_good's own reset port, and refuses
// the rest (test/cg/fixtures/cg_fx_wire.sv). tools/check-cg.py --selftest.
module cg_fx_wparent (
  input  logic        clk,
  input  logic        rst,
  input  logic        in_v,
  input  logic [15:0] in_d,
  output logic [5:0]  out_v,
  output logic [95:0] out_d,
  output logic [1:0]  aux
);
  cg_fx_wire     u_w   (.clk(clk), .rst(rst), .in_v(in_v), .in_d(in_d), .out_v(out_v[0]),
                        .out_d(out_d[15:0]));
  cg_fx_wire2    u_w2  (.clk(clk), .rst(rst), .in_v(in_v), .in_d(in_d), .out_v(out_v[1]),
                        .out_d(out_d[31:16]));
  cg_fx_wire_bad u_bad (.clk(clk), .rst(rst), .in_v(in_v), .in_d(in_d), .out_v(out_v[2]),
                        .out_d(out_d[47:32]));
  cg_fx_wire_pin u_pin (.clk(clk), .rst(rst), .in_d(in_d), .out_v(out_v[3]),
                        .out_d(out_d[63:48]));
  cg_fx_wire_out u_out (.clk(clk), .rst(rst), .in_v(in_v), .in_d(in_d), .out_v(out_v[4]),
                        .out_d(out_d[79:64]), .rst_o(aux[0]));
  cg_fx_wire_ff  u_ff  (.clk(clk), .rst(rst), .in_v(in_v), .in_d(in_d), .out_v(out_v[5]),
                        .out_d(out_d[95:80]), .v_q(aux[1]));
endmodule
