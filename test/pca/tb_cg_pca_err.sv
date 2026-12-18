// Clock-gating scenarios for ccv_common_err at PCA's parameters
// (tools/check-cg.py, unit pca_err; test/cg/tb_cg_err.sv is TI's at BASE 0):
// 16 arrays, 9-bit rows and syndromes, 16-bit counters, CE_COUNT at word 4,
// as ccv_pca's u_err, so check-ngd's block check times it at the instance's
// parameters. The CSR requests' words are TI's bench's moved up by BASE.
//
//   +scenario=idle    reset, then no event and no CSR request
//   +scenario=medium  an event lead about one cycle in 30 (one to three
//                     arrays), a CSR request about one in 60
//   +scenario=high    a lead about one cycle in 3 (often several arrays),
//                     a CSR request whenever the last is answered, about
//                     one in 8
//   +vcd=<file> +n=<cycles>
//
// Inputs change just after the falling edge; the rising edge samples them.
// A payload (ev_v and its fields) follows its lead by a cycle; the CSR
// requests read every word in turn, clear the log and write ERR_CTRL (a
// threshold, an injection now and then).
module tb_cg_pca_err;
  localparam int N = 16, ROW_W = 9, SYN_W = 9, BASE = 4;
  logic               clk = 1'b0, rst_n = 1'b0;
  logic [N-1:0]       ev_lead = '0, ev_v = '0, ev_ue = '0, ev_hit = '0;
  logic [N*ROW_W-1:0] ev_row = '0;
  logic [N*SYN_W-1:0] ev_syn = '0;
  logic               csr_v = 1'b0;
  logic [ccv_prelim_pkg::CCV_L_W_CSR_WORD+32:0] csr_req = '0;   // {word, data, we}
  logic  [33:0]        csr_rsp;
  logic                csr_credit, ce_alert, inj_two;
  logic  [N-1:0]       inj_go;

  ccv_common_err #(.N(N), .ROW_W(ROW_W), .SYN_W(SYN_W), .BASE(BASE)) dut (.*);

  logic [31:0] rng = 32'h2545f491;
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
  int n = 3000, busy = 0, lead_p, csr_p, dens, rd_w = 0;
  logic [N-1:0] nxt;
  logic req_next = 1'b0;
  initial begin
    if (!$value$plusargs("scenario=%s", scen)) $fatal(1, "no +scenario");
    if (!$value$plusargs("vcd=%s", vcd)) $fatal(1, "no +vcd");
    void'($value$plusargs("n=%d", n));
    case (scen)
      "idle":   begin lead_p = 0;   csr_p = 0;   dens = 0;   end
      "medium": begin lead_p = 34;  csr_p = 17;  dens = 100; end
      "high":   begin lead_p = 340; csr_p = 128; dens = 200; end
      default: $fatal(1, "unknown scenario %s", scen);
    endcase
    $dumpfile(vcd);
    $dumpvars(0, tb_cg_pca_err);
    repeat (4) cycle();
    rst_n = 1'b1;
    nxt = '0;
    for (int t = 0; t < n; t++) begin
      // The payload of last cycle's lead.
      ev_v = nxt;
      ev_ue = rnd()[N-1:0] & {N{chance(300)}};
      ev_hit = rnd()[N-1:0];
      for (int k = 0; k < N; k++) begin
        ev_row[k*ROW_W +: ROW_W] = rnd()[ROW_W-1:0];
        ev_syn[k*SYN_W +: SYN_W] = rnd()[SYN_W-1:0];
      end
      nxt = '0;
      if (lead_p != 0 && chance(lead_p)) begin
        for (int k = 0; k < N; k++) nxt[k] = chance(dens);
        if (nxt == '0) nxt[rnd() % N] = 1'b1;
      end
      ev_lead = nxt;
      // The CSR request: its payload the cycle after csr_v.
      if (req_next) begin
        case (rnd() % 8)
          0, 1, 2, 3: begin csr_req = {6'(BASE + rd_w), 32'(rnd()), 1'b0}; rd_w = (rd_w + 1) % 5; end
          4: csr_req = {16'(BASE + 2), 32'd0, 1'b1};
          5: csr_req = {16'(BASE + 4), 32'(rnd() % 400) | (chance(300) ? 32'h1_0000 : 32'h0) |
                        (32'(rnd() % 16) << 20) | (32'(rnd() % 2) << 17), 1'b1};
          default: csr_req = {6'(BASE + rnd() % 2), 32'd0, 1'b1};
        endcase
      end
      req_next = 1'b0;
      csr_v = 1'b0;
      if (busy > 0) busy--;
      else if (csr_p != 0 && chance(csr_p)) begin
        csr_v = 1'b1;
        req_next = 1'b1;
        busy = 4;
      end
      cycle();
    end
    $finish;
  end
endmodule
