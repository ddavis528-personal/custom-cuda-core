//===-- ccv_common_cr_dst_ref.sv - RI's draft stand-in, NOT TI's module ----===//
//
// Scratch only (branch ri-crmod): the FLOPPED=0 paths of ccv_common_cr_dst
// as TI-595 (port list v3) and TI-598 (PULSE) state them, so RCU's migration builds and runs
// before TI's module lands. Deleted when rtl/common/ccv_common_cr_dst.sv
// exists; never merged.
//===----------------------------------------------------------------------===//
module ccv_common_cr_dst #(
  parameter int FLOPPED = 0,
  parameter int DEPTH   = 4,
  parameter int WIDTH   = 1,
  parameter int REL_MAX = 0,
  parameter int RET_MAX = 1,
  parameter int PULSE   = 0,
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
  if (FLOPPED != 0 || RET_MAX != 1) begin : g_bad
    $error("ccv_common_cr_dst_ref: only FLOPPED=0, RET_MAX=1 is drafted");
  end
  if (PULSE != 0) begin : g_pulse
    // A flop of the wire's valid, nothing else (TI-598).
    always_ff @(posedge clk) begin
      if (rst) credit_o <= '0;
      else     credit_o <= {WIDTH{valid_in}};
    end
  end else begin : g_owed
    // owed_q holds releases past RET_MAX for a cycle; the credit flop takes
    // owed_q != 0 | land_rel | rel_n != 0 (TI-598, FLOPPED=0).
    localparam int WO = $clog2(REL_MAX + 3);
    logic [WO-1:0] owed_q;
    wire  [WO:0]   tot = (WO+1)'(owed_q) + (WO+1)'(land_rel) + (WO+1)'(rel_n);
    always_ff @(posedge clk) begin
      if (rst) begin
        owed_q   <= '0;
        credit_o <= '0;
      end else begin
        owed_q   <= WO'(tot - (WO+1)'(tot != '0));
        credit_o <= {WIDTH{tot != '0}};
      end
    end
  end
endmodule
