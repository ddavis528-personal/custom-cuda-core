//===-- reference_lgblkt.sv - an outside leg's block of another port type ---===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 across a connection, the outside
//       leg (MA 707 on MI-262; IN-180, IN-181)
//
// reference_lgblk.sv with its request port typed as the response: the
// channel is not the parent's (bad_conn15.sv).
//===----------------------------------------------------------------------===//

`define CCV_CLK reference_core_clk
`define CCV_RST ref_rst_r00h

module reference_lgblkt (
  input  logic reference_core_clk,
  input  logic ref_rst_r00h,
  input  reference_lgb_t lq_payload,
  output reference_lgb_t lb_payload
);
  logic [3:0] id_cy01h;
  logic [7:0] d_cy01h;
  always_ff @(posedge reference_core_clk) begin
    id_cy01h <= lq_payload.id;
    d_cy01h  <= lq_payload.data;
  end
  assign lb_payload = {id_cy01h, d_cy01h};
endmodule

`undef CCV_CLK
`undef CCV_RST
