//===-- ccv_common_cr_dst_ref.sv - RI's draft stand-in, NOT TI's module ----===//
//
// Scratch only (branch ri-crmod): the FLOPPED=0 path of ccv_common_cr_dst
// as TI-595 (port list v3) states it, so RCU's migration builds and runs
// before TI's module lands. Deleted when rtl/common/ccv_common_cr_dst.sv
// exists; never merged.
//===----------------------------------------------------------------------===//
module ccv_common_cr_dst #(
  parameter int FLOPPED = 0,
  parameter int DEPTH   = 4,
  parameter int WIDTH   = 1,
  parameter int REL_MAX = 0,
  parameter int RET_MAX = 1,
  localparam int WR = REL_MAX < 1 ? 1 : $clog2(REL_MAX + 1)
) (
  input  logic             clk,
  input  logic             rst,
  input  logic             valid_in,
  input  logic             land_rel,
  input  logic             land_hold,
  input  logic [WR-1:0]    rel_n,
  output logic [WIDTH-1:0] credit_o
);
  if (FLOPPED != 0) begin : g_bad
    $error("ccv_common_cr_dst_ref: only FLOPPED=0 is drafted");
  end
  always_ff @(posedge clk) begin
    if (rst) credit_o <= '0;
    else     credit_o <= {WIDTH{valid_in}};
  end
endmodule
