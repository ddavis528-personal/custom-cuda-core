// Clock-gating scenarios for ccv_common_array_scan (tools/check-cg.py), the
// scan flops every macro wrapper holds (Daniel, 2026-11-28): mission mode,
// scan_en tied to 0 as the block's top wrapper ties it, the array's inputs
// and read data moving at each scenario's rate. Its one clock gate, enabled
// by scan_en, is never enabled: their clock never toggles in mission mode.
//
//   +scenario=idle    nothing moves
//   +scenario=medium  the inputs and the read data change on about 3 cycles in 10
//   +scenario=high    they change every cycle
//   +vcd=<file> +n=<cycles>
module tb_cg_array_scan #(
  parameter int IW = 12,
  parameter int OW = 16
);
  logic          clk = 1'b0;
  logic          scan_en = 1'b0;
  logic [IW-1:0] in_d = '0;
  logic [OW-1:0] rd = '0;
  logic  [OW-1:0] inj_q;

`ifdef SCAN_BAD
  array_scan_bad #(.IW(IW), .OW(OW)) dut (.clk, .scan_en, .in_d, .rd, .inj_q);  // check-cg's control
`else
  ccv_common_array_scan #(.IW(IW), .OW(OW)) dut (.clk, .scan_en, .in_d, .rd, .inj_q);
`endif

  logic [31:0] rng = 32'h6b43a9b5;
  function automatic logic [31:0] next(input logic [31:0] x);
    x = x ^ (x << 13); x = x ^ (x >> 17); return x ^ (x << 5);
  endfunction

  string scen, vcd;
  int n = 3000;
  logic mv;
  initial begin
    if (!$value$plusargs("scenario=%s", scen)) $fatal(1, "no +scenario");
    if (!$value$plusargs("vcd=%s", vcd)) $fatal(1, "no +vcd");
    void'($value$plusargs("n=%d", n));
    $dumpfile(vcd);
    $dumpvars(0, tb_cg_array_scan);
    for (int t = 0; t < n; t++) begin
      rng = next(rng);
      case (scen)
        "idle":   mv = 1'b0;
        "medium": mv = rng[9:0] < 10'd300;
        "high":   mv = 1'b1;
        default:  $fatal(1, "unknown scenario %s", scen);
      endcase
      if (mv) begin
        in_d = IW'(next(rng));
        rd = OW'(rng >> 7);
      end
      #5 clk = 1'b1;
      #5 clk = 1'b0;
    end
    $finish;
  end
endmodule
