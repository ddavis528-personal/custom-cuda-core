// Clock-gating scenarios for ccv_common_cr_src (tools/check-cg.py), at a
// unit's parameters (test/common/cg-units.json). A receiver returns each
// send's credit 3 cycles after it, so the count stays within 0 .. DEPTH.
//
//   +scenario=idle    nothing wanted, no credit, no stall
//   +scenario=medium  a send wanted about 3 cycles in 10, a stall now and then
//   +scenario=high    a send wanted on most cycles, a stall now and then
//   +vcd=<file> +n=<cycles>
//
// Inputs change just after the falling edge; the rising edge samples them.
module tb_cg_cr_src #(
  parameter bit FLOPPED = 1'b1,
  parameter int DEPTH   = 4,
  parameter     AVAIL   = "REG_LATE",
  parameter int PAY_W   = 1,
  parameter int LEAD_W  = 0,
  localparam int CW = $clog2(DEPTH + 1),
  localparam int LW = (LEAD_W < 1) ? 1 : LEAD_W
);
  logic             clk = 1'b0, rst_n = 1'b0;
  logic             want = 1'b0, stall = 1'b0, credit_in = 1'b0;
  logic [LW-1:0]    lead_d = '0;
  logic [PAY_W-1:0] pay_d = '0;
  logic              go, valid_o;
  logic  [LW-1:0]    lead_o;
  logic  [PAY_W-1:0] pay_o;
  logic  [CW-1:0]    count_q;
  logic [2:0]       ret = '0;          // sends, credited 3 cycles on

  ccv_common_cr_src #(.FLOPPED(FLOPPED), .DEPTH(DEPTH), .AVAIL(AVAIL), .PAY_W(PAY_W),
                      .LEAD_W(LEAD_W)) dut (
    .clk(clk), .rst_n(rst_n), .want(want), .stall(stall), .credit_in(credit_in),
    .refund_n(1'b0), .lead_d(lead_d), .pay_d(pay_d), .go(go), .valid_o(valid_o),
    .lead_o(lead_o), .pay_o(pay_o), .count_q(count_q), .thr_q()
  );

  logic [31:0] rng = 32'h6d2b79f5;
  function automatic logic [31:0] next(input logic [31:0] x);
    x = x ^ (x << 13); x = x ^ (x >> 17); return x ^ (x << 5);
  endfunction
  function automatic logic chance(input int per_1024);
    rng = next(rng);
    return rng[9:0] < per_1024[9:0];
  endfunction
  function automatic logic [PAY_W-1:0] fresh();
    logic [PAY_W-1:0] v = '0;
    for (int b = 0; b < PAY_W; b += 32) begin
      rng = next(rng);
      v = (v << 32) | PAY_W'(rng);
    end
    return v;
  endfunction

  string scen, vcd;
  int n = 3000;
  logic sent = 1'b0;
  initial begin
    if (!$value$plusargs("scenario=%s", scen)) $fatal(1, "no +scenario");
    if (!$value$plusargs("vcd=%s", vcd)) $fatal(1, "no +vcd");
    void'($value$plusargs("n=%d", n));
    $dumpfile(vcd);
    $dumpvars(0, tb_cg_cr_src);
    repeat (4) begin #5 clk = 1'b1; #5 clk = 1'b0; end
    rst_n = 1'b1;
    for (int t = 0; t < n; t++) begin
      case (scen)
        "idle":   begin want = 1'b0; stall = 1'b0; end
        "medium": begin want = chance(300); stall = chance(30) ? ~stall : stall; end
        "high":   begin want = chance(850); stall = chance(60) ? ~stall : stall; end
        default:  $fatal(1, "unknown scenario %s", scen);
      endcase
      credit_in = ret[2];
      if (want) lead_d = LW'(fresh());   // the lead, with its send
      if (sent) pay_d = fresh();       // the payload, the cycle after go
      #1;
      sent = go;
      ret = {ret[1:0], go};
      #4 clk = 1'b1;
      #5 clk = 1'b0;
    end
    $finish;
  end
endmodule
