//===-- reference_lgblk.sv - the other block of an outside leg ---===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 across a connection, the outside
//       leg (MA 707 on MI-262; IN-180, IN-181)
//
// The block an outside leg closes through, MIU's DCU in small: the id the
// request carries comes back, a register later, on the response. Its two
// channel types are here (the generated interfaces header's, in a fixture).
// tools/check-1d.sh fails if ANY finding is reported here.
//===----------------------------------------------------------------------===//

`define CCV_CLK reference_core_clk
`define CCV_RST ref_rst_r00h

typedef struct packed {
  logic [3:0] id;
  logic [7:0] addr;
} reference_lgq_t;

typedef struct packed {
  logic [3:0] id;
  logic [7:0] data;
} reference_lgb_t;

module reference_lgblk (
  input  logic reference_core_clk,
  input  logic ref_rst_r00h,
  input  reference_lgq_t lq_payload,
  output reference_lgb_t lb_payload
);
  logic [3:0] id_cy01h;
  logic [7:0] d_cy01h;
  always_ff @(posedge reference_core_clk) begin
    id_cy01h <= lq_payload.id;
    d_cy01h  <= lq_payload.addr;
  end
  assign lb_payload = {id_cy01h, d_cy01h};
endmodule

`undef CCV_CLK
`undef CCV_RST
