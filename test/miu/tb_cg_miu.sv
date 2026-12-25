// Clock-gating scenarios for ccv_miu, the block top (tools/check-cg.py, unit
// ccv_miu; test/miu/cg-units.json; IN-168 (3), DCU's tb_cg_dcu form, DI-316).
// The whole block runs, but the unit measures only the top's own flops, the
// block's reset stage (AR 598: seven kept copies of rst_n), its children
// blackboxes there. The stimulus is what reaches the top's own logic and the
// open clock gate: the reset, the ten inbound wakes and CSR reads. Every
// other input, the test ports tp_* among them, is left unconnected (zero).
//
//   +scenario=idle    reset, then nothing
//   +scenario=medium  wakes on about 1 cycle in 40, a CSR read about 1 in 60
//   +scenario=high    wakes on about 1 cycle in 4, a CSR read whenever the
//                     last is answered
//   +vcd=<file> +n=<cycles>
//
// Only the bench and the top's own nets are dumped (the unit's scope is the
// top; its children are blackboxes). The CSR requests only read (bit 0
// clear). A request's payload comes the cycle after its valid, and a new one
// only after csr_credit. Inputs change just after the falling edge; the
// rising edge samples them. The loop's first cycle changes nothing: under
// --timing its inputs landed on the rising edge (the bench's DUT saw a CSR
// valid there that the port trace sampled as 0, so the netlist's replay
// missed one read).
`include "ccv_interfaces.svh"
module tb_cg_miu;
  logic core_clk = 1'b0, rst_n = 1'b0;
  logic csr_valid = 1'b0;
  logic [38:0] csr_req = '0;
  logic [33:0] csr_rsp;
  logic csr_credit;
  logic cru_miu_inval_wake = 1'b0, dcu_miu_cred_wake = 1'b0, dcu_miu_fill_ntc_wake = 1'b0, dcu_miu_rsp_wake = 1'b0, fet_miu_itlb_req_wake = 1'b0, ooe_miu_memop_wake = 1'b0, ooe_miu_retire_wake = 1'b0, rau_miu_cta_wake = 1'b0, rcu_miu_addr_wake = 1'b0, spm_miu_rsp_wake = 1'b0;

  ccv_miu dut (.core_clk, .rst_n, .csr_valid, .csr_req, .csr_rsp, .csr_credit, .cru_miu_inval_wake, .dcu_miu_cred_wake, .dcu_miu_fill_ntc_wake, .dcu_miu_rsp_wake, .fet_miu_itlb_req_wake, .ooe_miu_memop_wake, .ooe_miu_retire_wake, .rau_miu_cta_wake, .rcu_miu_addr_wake, .spm_miu_rsp_wake);

  logic [31:0] rng = 32'h27d4eb2f;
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
  int n = 4000, wake_p, csr_p;
  logic req_next = 1'b0, busy = 1'b0;
  initial begin
    if (!$value$plusargs("scenario=%s", scen)) $fatal(1, "no +scenario");
    if (!$value$plusargs("vcd=%s", vcd)) $fatal(1, "no +vcd");
    void'($value$plusargs("n=%d", n));
    case (scen)
      "idle":   begin wake_p = 0;   csr_p = 0;    end
      "medium": begin wake_p = 26;  csr_p = 17;   end
      "high":   begin wake_p = 256; csr_p = 1023; end
      default: $fatal(1, "unknown scenario %s", scen);
    endcase
    $dumpfile(vcd);
    $dumpvars(1, tb_cg_miu);
    $dumpvars(1, tb_cg_miu.dut);
    repeat (4) cycle();
    rst_n = 1'b1;
    repeat (8) cycle();
    for (int t = 0; t < n; t++) begin
      cru_miu_inval_wake = t > 0 && wake_p != 0 && chance(wake_p);
      dcu_miu_cred_wake = t > 0 && wake_p != 0 && chance(wake_p);
      dcu_miu_fill_ntc_wake = t > 0 && wake_p != 0 && chance(wake_p);
      dcu_miu_rsp_wake = t > 0 && wake_p != 0 && chance(wake_p);
      fet_miu_itlb_req_wake = t > 0 && wake_p != 0 && chance(wake_p);
      ooe_miu_memop_wake = t > 0 && wake_p != 0 && chance(wake_p);
      ooe_miu_retire_wake = t > 0 && wake_p != 0 && chance(wake_p);
      rau_miu_cta_wake = t > 0 && wake_p != 0 && chance(wake_p);
      rcu_miu_addr_wake = t > 0 && wake_p != 0 && chance(wake_p);
      spm_miu_rsp_wake = t > 0 && wake_p != 0 && chance(wake_p);
      if (csr_credit) busy = 1'b0;
      if (req_next) csr_req = {6'(rnd() % 16), 32'd0, 1'b0};
      req_next = 1'b0;
      csr_valid = 1'b0;
      if (t > 0 && !busy && csr_p != 0 && chance(csr_p)) begin
        csr_valid = 1'b1;
        req_next = 1'b1;
        busy = 1'b1;
      end
      cycle();
    end
    $finish;
  end
endmodule
