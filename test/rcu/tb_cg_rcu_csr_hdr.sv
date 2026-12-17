// Clock-gating scenarios for ccv_common_csr_hdr at RCU's parameters
// (tools/check-cg.py, unit csr_hdr_rcu): BLK_TYPE CSR_TYPE_RCU (3), INST 0,
// CG_LIVE and OWN clear (RA-26: RCU has no CSRs of its own; TI-826). Adapted
// from TI's test/cg/tb_cg_csr_hdr.sv; with OWN clear no own word is ever
// asked, so this bench never answers one.
//
//   +scenario=idle    reset, then no CSR request
//   +scenario=medium  a CSR request about one cycle in 60
//   +scenario=high    a request whenever the last is answered, about one
//                     in 4
//   +vcd=<file> +n=<cycles>
//
// Inputs change just after the falling edge; the rising edge samples them.
// The requests read and write words 0 to 3 in turn, the four RCU has (BLK_ID,
// CG_CTRL, STATUS and the reserved word, which errs: the error path, as any
// word past 3 does with OWN clear); idle toggles at random. TI's bench cycles
// through eight words, four of them the block's own; here a word past 3 only
// repeats word 3's answer (data 0, err), which no software of RCU's asks.
module tb_cg_rcu_csr_hdr;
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

  ccv_common_csr_hdr #(.BLK_TYPE(ccv_csr_pkg::CSR_TYPE_RCU), .INST(0), .CG_LIVE(1'b0), .OWN(1'b0)) dut (.*);

  // At CG_LIVE 0 the CG_CTRL flops never load after reset (cg_en is 0), so
  // synthesis makes them their reset constants and the netlist drives
  // cg_override and the hysteresis outputs at those values from cycle 0. The
  // RTL's flops start at 0 until the flopped reset reaches them, so start
  // them at their reset values, as the netlist is: the replay then matches on
  // cycle 0 (check-cg replays the netlist against this bench's ports).
  initial begin
    dut.cg_ovr_q = dut.OVR_RST; dut.cgo_ovr_q = dut.OVR_RST;
    dut.cg_hq_q  = dut.HQ_RST;  dut.cgo_hq_q  = dut.HQ_RST;
    dut.cg_hs_q  = dut.HS_RST;  dut.cgo_hs_q  = dut.HS_RST;
  end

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
  int n = 3000, csr_p, w = 0;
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
    $dumpvars(0, tb_cg_rcu_csr_hdr);
    repeat (4) cycle();
    rst_n = 1'b1;
    for (int t = 0; t < n; t++) begin
      if (csr_p != 0 && chance(64)) idle = !idle;
      if (csr_credit) busy = 1'b0;
      // The CSR request: its payload the cycle after csr_valid.
      // The request's payload only in its landing cycle (held after).
      if (req_next) begin
        csr_req = {AW'(w), 32'(rnd()), rnd()[0]};
        w = (w + 1) % 4;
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
