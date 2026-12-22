// Clock-gating scenarios for ccv_common_csr_hdr at RAU's parameters
// (tools/check-cg.py, unit rau_hdr; test/cg/tb_cg_csr_hdr.sv is TI's at
// BLK_TYPE 7, INST 38, and this follows PCA's test/pca/tb_cg_pca_hdr.sv):
// BLK_TYPE CSR_TYPE_RAU, INST 0, CG_LIVE and OWN set, as ccv_rau's u_hdr
// (sim/rau/rtl-wip/ccv_rau.sv until it moves to rtl/rau/), so check-ngd's
// block check times it at the instance's parameters. The block's own words
// (rau_kill's) are answered by this bench two to five cycles after own_v.
//
//   +scenario=idle    reset, then no CSR request
//   +scenario=medium  a CSR request about one cycle in 60
//   +scenario=high    a request whenever the last is answered, about one
//                     in 4
//   +vcd=<file> +n=<cycles>
//
// Inputs change just after the falling edge; the rising edge samples them.
// The requests read and write every header word and own words in turn;
// idle toggles at random.
module tb_cg_rau_hdr;
  localparam int AW = ccv_prelim_pkg::CCV_L_W_CSR_WORD;
  logic           clk = 1'b0, rst_n = 1'b0;
  logic           csr_valid = 1'b0;
  logic [AW+32:0] csr_req = '0;   // {word, data, we}
  logic [33:0]    csr_rsp;
  logic           csr_credit;
  logic           own_v;
  logic [AW+32:0] own_req;
  logic           own_done = 1'b0;
  logic [31:0]    own_rdata = '0;
  logic           own_err = 1'b0;
  logic           idle = 1'b0;
  logic           cg_override;
  logic [5:0]     hyst_quiesce, hyst_stall;

  ccv_common_csr_hdr #(.BLK_TYPE(ccv_csr_pkg::CSR_TYPE_RAU), .INST(0), .CG_LIVE(1'b1), .OWN(1'b1)) dut (.*);

  logic [31:0] rng = 32'h3c6ef372;
  function automatic logic [31:0] next(input logic [31:0] x);
    x = x ^ (x << 13); x = x ^ (x >> 17); return x ^ (x << 5);
  endfunction
  function automatic logic chance(input int per_1024);
    rng = next(rng);
    return rng[9:0] < per_1024[9:0];
  endfunction
  function automatic logic [31:0] rnd();
    rng = next(rng);
    return rng;
  endfunction

  task automatic cycle();
    #5 clk = 1'b1;
    #5 clk = 1'b0;
  endtask

  string scen, vcd;
  int n = 3000, csr_p, w = 0, own_lat = -1;
  logic req_next = 1'b0, busy = 1'b0;
  initial begin
    if (!$value$plusargs("scenario=%s", scen)) $fatal(1, "no +scenario");
    if (!$value$plusargs("vcd=%s", vcd)) $fatal(1, "no +vcd");
    void'($value$plusargs("n=%d", n));
    case (scen)
      "idle":   csr_p = 0;
      "medium": csr_p = 17;
      "high":   csr_p = 256;
      default: $fatal(1, "unknown scenario %s", scen);
    endcase
    $dumpfile(vcd);
    $dumpvars(0, tb_cg_rau_hdr);
    repeat (4) cycle();
    rst_n = 1'b1;
    for (int t = 0; t < n; t++) begin
      if (csr_p != 0 && chance(64)) idle = !idle;
      // The block's own words: answered a few cycles after own_v.
      // The block drives its data and err only in its answer's cycle.
      own_done = 1'b0;
      if (own_v) own_lat = 2 + int'(rnd() % 4);
      else if (own_lat > 0) begin
        own_lat--;
        if (own_lat == 0) begin
          own_done = 1'b1;
          own_rdata = rnd();
          own_err = chance(100);
          own_lat = -1;
        end
      end
      if (csr_credit) busy = 1'b0;
      // The CSR request: its payload the cycle after csr_valid.
      // The request's payload only in its landing cycle (held after).
      if (req_next) begin
        csr_req = {AW'(w), 32'(rnd()), rnd()[0]};
        w = (w + 1) % 8;
      end
      req_next = 1'b0;
      csr_valid = 1'b0;
      if (!busy && csr_p != 0 && chance(csr_p)) begin
        csr_valid = 1'b1;
        req_next = 1'b1;
        busy = 1'b1;
      end
      cycle();
    end
    $finish;
  end
endmodule
