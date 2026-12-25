// Clock-gating scenarios for ccv_common_rpt (tools/check-cg.py): the unit
// rpt, two stages, two slots, a 16-bit payload with an 8-bit lead slice, by
// default; and every repeater the design instantiates, by its parameters
// (rtl/top/rpt-units.json, from tools/gen-top.py), each checked like any
// module (Daniel, 2026-10-18).
//
//   +scenario=idle    the link carries nothing: no valid, wake, credit or stall
//   +scenario=medium  each slot sends on about 3 cycles in 10, a new payload
//                     with each message (the lead slice with its valid, the
//                     rest a cycle later); credits return as often; a wake now
//                     and then, a stall rarely
//   +scenario=high    each slot sends every cycle with a new payload; the
//                     credit and stall lines move every few cycles
//   +vcd=<file> +n=<cycles>
//
// Inputs change just after the falling edge; the rising edge samples them.
module tb_cg_rpt #(
  parameter int STAGES = 2,
  parameter int RST_STAGES = 1,
  parameter int BOUNDARY = 0,
  parameter bit DST_END  = 1'b0,
  parameter bit COR      = 1'b0,
  parameter int S      = 2,
  parameter int W      = 16,
  parameter logic [W-1:0] LEAD = 16'h00ff
);
  logic             clk = 1'b0, rst_n = 1'b0;
  logic [S-1:0]     src_valid = '0, dst_credit = '0, dst_stall = '0;
  logic [S*W-1:0]   src_payload = '0;
  logic             src_wake = 1'b0;
  logic [S-1:0]     sent = '0;
  logic  [S-1:0]     src_credit, src_stall, dst_valid;
  logic  [S*W-1:0]   dst_payload;
  logic              dst_wake;

  ccv_common_rpt #(.STAGES(STAGES), .RST_STAGES(RST_STAGES), .BOUNDARY(BOUNDARY), .DST_END(DST_END), .CREDIT_ON_RECEIPT(COR), .SLOTS(S), .PAYLOAD_W(W), .LEAD_MASK(LEAD)) dut (.*);

  logic [31:0] rng = 32'h6d2b79f5;
  function automatic logic [31:0] next(input logic [31:0] x);
    x = x ^ (x << 13); x = x ^ (x >> 17); return x ^ (x << 5);
  endfunction
  function automatic logic chance(input int per_1024);
    rng = next(rng);
    return rng[9:0] < per_1024[9:0];
  endfunction
  // W fresh bits, 32 at a time.
  function automatic logic [W-1:0] fresh();
    logic [W-1:0] v = '0;
    for (int b = 0; b < W; b += 32) begin
      rng = next(rng);
      v = (v << 32) | W'(rng);
    end
    return v;
  endfunction

  task automatic cycle();
    #5 clk = 1'b1;
    #5 clk = 1'b0;
  endtask

  string scen, vcd;
  int n = 3000;
  initial begin
    if (!$value$plusargs("scenario=%s", scen)) $fatal(1, "no +scenario");
    if (!$value$plusargs("vcd=%s", vcd)) $fatal(1, "no +vcd");
    void'($value$plusargs("n=%d", n));
    $dumpfile(vcd);
    $dumpvars(0, tb_cg_rpt);
    repeat (4) cycle();
    rst_n = 1'b1;
    for (int t = 0; t < n; t++) begin
      for (int j = 0; j < S; j++) begin
        case (scen)
          "idle": begin
            src_valid[j] = 1'b0; dst_credit[j] = 1'b0; dst_stall[j] = 1'b0;
          end
          "medium": begin
            src_valid[j]  = chance(300);
            dst_credit[j] = chance(300);
            dst_stall[j]  = chance(10) ? ~dst_stall[j] : dst_stall[j];
          end
          "high": begin
            src_valid[j]  = 1'b1;
            dst_credit[j] = chance(700);
            dst_stall[j]  = chance(150) ? ~dst_stall[j] : dst_stall[j];
          end
          default: $fatal(1, "unknown scenario %s", scen);
        endcase
        // The lead slice travels with valid, the rest of the payload a
        // cycle behind it (docs/physical.md), each new with its message.
        if (src_valid[j])
          src_payload[j*W +: W] = (src_payload[j*W +: W] & ~LEAD) | (fresh() & LEAD);
        if (sent[j])
          src_payload[j*W +: W] = (src_payload[j*W +: W] & LEAD) | (fresh() & ~LEAD);
        sent[j] = src_valid[j];
      end
      src_wake = (scen == "medium") ? chance(50) : (scen == "high") ? chance(200) : 1'b0;
      cycle();
    end
    $finish;
  end
endmodule
