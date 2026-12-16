// Clock-gating scenarios for ccv_common_cr_cnt (tools/check-cg.py), at a
// unit's parameters (test/common/cg-units.json): a multi-spend sender that
// spends up to what it holds and SMAX a cycle, each credit returned, one a
// cycle, 3 cycles or more after its spend.
//
//   +scenario=idle    nothing spent, nothing returned
//   +scenario=medium  a spend about 3 cycles in 10, of 1 .. SMAX
//   +scenario=high    a spend of 1 .. SMAX every cycle it can
//   +vcd=<file> +n=<cycles>
// At LATE_COUNT 1 (REG_LATE) the sender sends on ok_q, and spend_n is its
// flop of last cycle's sends, as the counter's header says.
module tb_cg_cr_cnt #(
  parameter int DEPTH   = 16,
  parameter int SPEND_W = 3,
  parameter int NTHR    = 2,
  parameter logic [NTHR*16-1:0] THRESH = 32'h0008_0004,
  parameter bit LATE_COUNT = 1'b0,
  localparam int CW = $clog2(DEPTH + 1),
  localparam int SMAX = (1 << SPEND_W) - 1 > 4 ? 4 : (1 << SPEND_W) - 1
);
  logic               clk = 1'b0, rst_n = 1'b0;
  logic [SPEND_W-1:0] spend_n = '0;
  logic               credit_in = 1'b0;
  logic  [CW-1:0]      count_q;
  logic  [NTHR-1:0]    thr_q;
  logic                ok_q;
  int                 owed = 0, d1 = 0, d2 = 0;   // spent, not yet returned
  int                 late = 0;                   // LATE_COUNT: sent last cycle

  ccv_common_cr_cnt #(.DEPTH(DEPTH), .SPEND_W(SPEND_W), .NTHR(NTHR), .THRESH(THRESH),
                      .LATE_COUNT(LATE_COUNT)) dut (
    .clk(clk), .rst_n(rst_n), .spend_n(spend_n), .credit_in(credit_in), .refund_n(1'b0),
    .count_q(count_q), .thr_q(thr_q), .ok_q(ok_q)
  );

  logic [31:0] rng = 32'h1b873593;
  function automatic logic [31:0] next(input logic [31:0] x);
    x = x ^ (x << 13); x = x ^ (x >> 17); return x ^ (x << 5);
  endfunction
  function automatic logic chance(input int per_1024);
    rng = next(rng);
    return rng[9:0] < per_1024[9:0];
  endfunction

  string scen, vcd;
  int n = 3000, k;
  initial begin
    if (!$value$plusargs("scenario=%s", scen)) $fatal(1, "no +scenario");
    if (!$value$plusargs("vcd=%s", vcd)) $fatal(1, "no +vcd");
    void'($value$plusargs("n=%d", n));
    $dumpfile(vcd);
    $dumpvars(0, tb_cg_cr_cnt);
    repeat (4) begin #5 clk = 1'b1; #5 clk = 1'b0; end
    rst_n = 1'b1;
    for (int t = 0; t < n; t++) begin
      rng = next(rng);
      case (scen)
        "idle":   k = 0;
        "medium": k = chance(300) ? 1 + int'(rng[13:12]) : 0;
        "high":   k = chance(700) ? 1 + int'(rng[14:12]) % SMAX : 0;
        default:  $fatal(1, "unknown scenario %s", scen);
      endcase
      if (k > SMAX) k = SMAX;
      if (LATE_COUNT) begin
        k = (k > 0 && ok_q) ? 1 : 0;
        spend_n = SPEND_W'(late);       // last cycle's send, flopped
        late = k;
        k = int'(spend_n);
      end else begin
        if (k > int'(count_q)) k = int'(count_q);
        spend_n = SPEND_W'(k);
      end
      credit_in = owed > 0;            // one returned a cycle, oldest first
      owed = owed - int'(credit_in) + d2;
      d2 = d1; d1 = k;
      #5 clk = 1'b1;
      #5 clk = 1'b0;
    end
    $finish;
  end
endmodule
