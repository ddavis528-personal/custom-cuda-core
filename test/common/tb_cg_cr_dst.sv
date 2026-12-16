// Clock-gating scenarios for ccv_common_cr_dst (tools/check-cg.py), at a
// unit's parameters (test/common/cg-units.json). A sender of DEPTH credits
// lands a message only with a credit; at PULSE 0 each lands released
// (land_rel) or held, and held messages are released later, up to REL_MAX a
// cycle (rel_n); the credits returned go back to the sender.
//
//   +scenario=idle    nothing lands
//   +scenario=medium  a landing about 3 cycles in 10, releases now and then
//   +scenario=high    a landing every cycle it has a credit, releases often;
//                     at PULSE 0 with REL_MAX 0, every other cycle (RI-75):
//                     every landing is then released at once, so a landing
//                     every cycle holds land_rel high and the inputs still,
//                     below medium's activity (a CG-3 finding)
//   +vcd=<file> +n=<cycles>
module tb_cg_cr_dst #(
  parameter bit FLOPPED = 1'b1,
  parameter bit PULSE   = 1'b0,
  parameter int DEPTH   = 4,
  parameter int WIDTH   = 1,
  parameter int REL_MAX = 0,
  parameter int RET_MAX = 1,
  localparam int RLW = (REL_MAX < 1) ? 1 : $clog2(REL_MAX + 1),
  localparam int CNW = (RET_MAX < 1) ? 1 : $clog2(RET_MAX + 1)
);
  logic             clk = 1'b0, rst_n = 1'b0;
  logic [WIDTH-1:0] valid_in = '0;
  logic             land_rel = 1'b0, land_hold = 1'b0;
  logic [RLW-1:0]   rel_n = '0;
  logic  [WIDTH-1:0] credit_o;
  logic  [CNW-1:0]   credit_n;
  int               cr = DEPTH, held = 0, k;

  ccv_common_cr_dst #(.FLOPPED(FLOPPED), .PULSE(PULSE), .DEPTH(DEPTH), .WIDTH(WIDTH),
                      .REL_MAX(REL_MAX), .RET_MAX(RET_MAX)) dut (
    .clk(clk), .rst_n(rst_n), .valid_in(valid_in), .land_rel(land_rel), .land_hold(land_hold),
    .rel_n(rel_n), .credit_o(credit_o), .credit_n(credit_n)
  );

  logic [31:0] rng = 32'h85ebca6b;
  function automatic logic [31:0] next(input logic [31:0] x);
    x = x ^ (x << 13); x = x ^ (x >> 17); return x ^ (x << 5);
  endfunction
  function automatic logic chance(input int per_1024);
    rng = next(rng);
    return rng[9:0] < per_1024[9:0];
  endfunction

  string scen, vcd;
  int n = 3000;
  logic land;
  initial begin
    if (!$value$plusargs("scenario=%s", scen)) $fatal(1, "no +scenario");
    if (!$value$plusargs("vcd=%s", vcd)) $fatal(1, "no +vcd");
    void'($value$plusargs("n=%d", n));
    $dumpfile(vcd);
    $dumpvars(0, tb_cg_cr_dst);
    repeat (4) begin #5 clk = 1'b1; #5 clk = 1'b0; end
    rst_n = 1'b1;
    for (int t = 0; t < n; t++) begin
      case (scen)
        "idle":   land = 1'b0;
        "medium": land = chance(300);
        "high":   land = (PULSE || REL_MAX > 0) ? 1'b1 : 1'(t % 2 == 0);
        default:  $fatal(1, "unknown scenario %s", scen);
      endcase
      if (PULSE) begin
        for (int i = 0; i < WIDTH; i++) valid_in[i] = land && chance(scen == "high" ? 800 : 600);
      end else begin
        land = land && cr > 0;
        cr -= int'(land);
        land_rel  = land && (REL_MAX == 0 || chance(400));
        land_hold = land && !land_rel;
        k = 0;
        if (held > 0 && chance(scen == "high" ? 700 : 300)) begin
          rng = next(rng);
          k = 1 + int'(rng[3:0]) % (REL_MAX < 1 ? 1 : REL_MAX);
          if (k > held) k = held;
          if (k > REL_MAX) k = REL_MAX;
        end
        rel_n = RLW'(k);
        held += int'(land_hold) - k;
      end
      #1;
      if (!PULSE && FLOPPED) cr += (RET_MAX > 1) ? int'(credit_n) : int'(credit_o[0]);
      #4 clk = 1'b1;
      #1;
      if (!PULSE && !FLOPPED) cr += (RET_MAX > 1) ? int'(credit_n) : int'(credit_o[0]);
      #4 clk = 1'b0;
    end
    $finish;
  end
endmodule
