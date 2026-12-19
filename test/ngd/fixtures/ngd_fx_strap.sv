// check-ngd fixture: straps (Daniel, 2026-12-19). ngd_fx_skid's id is a
// strap, a per-instance constant its parent ties: it picks one of 8 tags.
// tools/check-ngd.py --selftest declares it {"strap": true}.
//   ngd_fx_strap_ok   two instances tied to constants, one to the parent's
//                     own strap pid: tied, and pid launches nothing
//   ngd_fx_strap_bad  one instance's id from the parent's flops, one's low
//                     bits from a plain input: driven by logic, refused
module ngd_fx_skid (
  input  logic       clk,
  input  logic [2:0] id,
  input  logic [7:0] tag,
  output logic       hit
);
  logic [7:0] t_q;
  always_ff @(posedge clk) t_q <= tag;
  always_ff @(posedge clk) hit <= t_q[id];
endmodule

module ngd_fx_strap_ok (
  input  logic       clk,
  input  logic [2:0] pid,
  input  logic [7:0] tag,
  output logic [2:0] hit
);
  logic [7:0] tag_q;
  always_ff @(posedge clk) tag_q <= tag;
  ngd_fx_skid u0 (.clk(clk), .id(3'd1), .tag(tag_q), .hit(hit[0]));
  ngd_fx_skid u1 (.clk(clk), .id(3'd6), .tag(tag_q), .hit(hit[1]));
  ngd_fx_skid u2 (.clk(clk), .id(pid), .tag(tag_q), .hit(hit[2]));
endmodule

module ngd_fx_strap_bad (
  input  logic       clk,
  input  logic [2:0] sel,
  input  logic [7:0] tag,
  output logic [1:0] hit
);
  logic [7:0] tag_q;
  logic [2:0] s_q;
  always_ff @(posedge clk) begin
    tag_q <= tag;
    s_q   <= sel;
  end
  ngd_fx_skid u0 (.clk(clk), .id(s_q), .tag(tag_q), .hit(hit[0]));
  ngd_fx_skid u1 (.clk(clk), .id({1'b0, sel[1:0]}), .tag(tag_q), .hit(hit[1]));
endmodule
