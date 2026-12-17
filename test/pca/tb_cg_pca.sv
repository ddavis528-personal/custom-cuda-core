// Clock-gating scenarios for ccv_pca, the block top (tools/check-cg.py, unit
// ccv_pca; test/pca/cg-units.json). The whole block runs, but the unit
// measures only the top's own flops (the wake detector), its children
// blackboxes there. No migration lands: a valid with no matching state would
// trip pca_eng's assertions. The stimulus is what reaches the top's own
// logic: the three inbound wakes, the kill and the CSR turn.
//
//   +scenario=idle    reset, then nothing: the gate closes and stays closed
//   +scenario=medium  wakes on about 1 cycle in 40, a CSR request about 1 in
//                     60, a kill about 1 in 400
//   +scenario=high    wakes on about 1 cycle in 4, a CSR request whenever
//                     the last is answered, a kill about 1 in 80
//   +vcd=<file> +n=<cycles>
//
// The CSR requests read any of PCA's 16 words and write only the counters
// (words 9 to 12, a clear), so the block's configuration stays at reset. A
// request's payload comes the cycle after its valid, and a new one only
// after csr_credit; a kill's mask and epoch the cycle after its valid, the
// epoch one higher each kill, and a new kill only after the last one's ack.
// Inputs change just after the falling edge; the rising edge samples them.
`include "ccv_interfaces.svh"
module tb_cg_pca;
  logic core_clk = 1'b0, rst_n = 1'b0;
  logic kill_valid = 1'b0;
  logic [31:0] kill_warp_mask = '0;
  logic [1:0] kill_epoch = '0;
  logic kill_ack;
  logic [1:0] kill_ack_epoch;
  logic csr_valid = 1'b0;
  logic [38:0] csr_req = '0;
  logic [33:0] csr_rsp;
  logic csr_credit;
  logic rcu_pca_mig_valid = 1'b0;
  ccv_rcu_pca_mig_t rcu_pca_mig_payload = '0;
  logic rcu_pca_mig_credit, rcu_pca_mig_stall;
  logic rcu_pca_mig_wake = 1'b0;
  logic pca_rcu_mig_valid;
  ccv_pca_rcu_mig_t pca_rcu_mig_payload;
  logic pca_rcu_mig_credit = 1'b0, pca_rcu_mig_stall = 1'b0;
  logic pca_rcu_mig_wake;
  logic fet_pca_mig_valid = 1'b0;
  ccv_fet_pca_mig_t fet_pca_mig_payload = '0;
  logic fet_pca_mig_credit, fet_pca_mig_stall;
  logic fet_pca_mig_wake = 1'b0;
  logic pca_fet_mig_valid;
  ccv_pca_fet_mig_t pca_fet_mig_payload;
  logic pca_fet_mig_credit = 1'b0, pca_fet_mig_stall = 1'b0;
  logic pca_fet_mig_wake;
  logic pca_rau_mig_done_valid;
  ccv_pca_rau_mig_done_t pca_rau_mig_done_payload;
  logic pca_rau_mig_done_credit = 1'b0, pca_rau_mig_done_stall = 1'b0;
  logic pca_rau_mig_done_wake;
  logic rau_pca_mig_valid = 1'b0;
  ccv_rau_pca_mig_t rau_pca_mig_payload = '0;
  logic rau_pca_mig_credit, rau_pca_mig_stall;
  logic rau_pca_mig_wake = 1'b0;
  logic pca_cru_err_valid;
  ccv_pca_cru_err_t pca_cru_err_payload;
  logic pca_cru_err_credit = 1'b0, pca_cru_err_stall = 1'b0;
  logic pca_cru_err_wake;

  ccv_pca dut (.*);

  logic [31:0] rng = 32'h85ebca6b;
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
    #5 core_clk = 1'b1;
    #5 core_clk = 1'b0;
  endtask

  string scen, vcd;
  int n = 4000, wake_p, csr_p, kill_p;
  logic req_next = 1'b0, busy = 1'b0, kill_next = 1'b0, kbusy = 1'b0;
  logic [5:0] word;
  initial begin
    if (!$value$plusargs("scenario=%s", scen)) $fatal(1, "no +scenario");
    if (!$value$plusargs("vcd=%s", vcd)) $fatal(1, "no +vcd");
    void'($value$plusargs("n=%d", n));
    case (scen)
      "idle":   begin wake_p = 0;   csr_p = 0;    kill_p = 0;  end
      "medium": begin wake_p = 26;  csr_p = 17;   kill_p = 3;  end
      "high":   begin wake_p = 256; csr_p = 1023; kill_p = 13; end
      default: $fatal(1, "unknown scenario %s", scen);
    endcase
    $dumpfile(vcd);
    $dumpvars(0, tb_cg_pca);
    repeat (4) cycle();
    rst_n = 1'b1;
    repeat (8) cycle();
    for (int t = 0; t < n; t++) begin
      rcu_pca_mig_wake = wake_p != 0 && chance(wake_p);
      fet_pca_mig_wake = wake_p != 0 && chance(wake_p);
      rau_pca_mig_wake = wake_p != 0 && chance(wake_p);
      // The CSR request, its payload the cycle after its valid.
      if (csr_credit) busy = 1'b0;
      if (req_next) begin
        word = 6'(rnd() % 16);
        if (word >= 6'd9 && word <= 6'd12 && chance(256)) csr_req = {word, 32'd0, 1'b1};
        else csr_req = {word, 32'd0, 1'b0};
      end
      req_next = 1'b0;
      csr_valid = 1'b0;
      if (!busy && csr_p != 0 && chance(csr_p)) begin
        csr_valid = 1'b1;
        req_next = 1'b1;
        busy = 1'b1;
      end
      // The kill, its mask and epoch the cycle after its valid.
      if (kbusy && kill_ack && kill_ack_epoch == kill_epoch) kbusy = 1'b0;
      if (kill_next) begin
        kill_warp_mask = rnd();
        kill_epoch = kill_epoch + 2'd1;
      end
      kill_next = 1'b0;
      kill_valid = 1'b0;
      if (!kbusy && kill_p != 0 && chance(kill_p)) begin
        kill_valid = 1'b1;
        kill_next = 1'b1;
        kbusy = 1'b1;
      end
      cycle();
    end
    $finish;
  end
endmodule
