// Clock-gating scenarios for ccv_dcu, the block top (tools/check-cg.py, unit
// ccv_dcu; test/dcu/cg-units.json; IN-168 (3)). The whole block runs, but
// the unit measures only the top's own flops, the block's reset stage (AR
// 598: six kept copies of rst_n), its children blackboxes there. The
// stimulus is what reaches the top's own logic and the open clock gate: the
// reset, the four inbound wakes and CSR reads. Every other input is left
// unconnected (zero): no lookup, fill or probe lands, so no child's
// assertion sees a valid with no state behind it.
//
//   +scenario=idle    reset, then nothing
//   +scenario=medium  wakes on about 1 cycle in 40, a CSR read about 1 in 60
//   +scenario=high    wakes on about 1 cycle in 4, a CSR read whenever the
//                     last is answered
//   +vcd=<file> +n=<cycles>
//
// The CSR requests only read (bit 0 clear), so the block's configuration
// stays at reset. A request's payload comes the cycle after its valid, and a
// new one only after csr_credit. Inputs change just after the falling edge;
// the rising edge samples them.
`include "ccv_interfaces.svh"
module tb_cg_dcu;
  logic core_clk = 1'b0, rst_n = 1'b0;
  logic csr_valid = 1'b0;
  logic [38:0] csr_req = '0;
  logic [33:0] csr_rsp;
  logic csr_credit;
  logic miu_dcu_req_wake = 1'b0, mlc_dcu_rsp_wake = 1'b0;
  logic mlc_dcu_probe_wake = 1'b0, cru_dcu_cfg_wake = 1'b0;

  ccv_dcu dut (.core_clk, .rst_n, .csr_valid, .csr_req, .csr_rsp, .csr_credit,
               .miu_dcu_req_wake, .mlc_dcu_rsp_wake, .mlc_dcu_probe_wake,
               .cru_dcu_cfg_wake);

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
    $dumpvars(0, tb_cg_dcu);
    repeat (4) cycle();
    rst_n = 1'b1;
    repeat (8) cycle();
    for (int t = 0; t < n; t++) begin
      miu_dcu_req_wake = wake_p != 0 && chance(wake_p);
      mlc_dcu_rsp_wake = wake_p != 0 && chance(wake_p);
      mlc_dcu_probe_wake = wake_p != 0 && chance(wake_p);
      cru_dcu_cfg_wake = wake_p != 0 && chance(wake_p);
      if (csr_credit) busy = 1'b0;
      if (req_next) csr_req = {6'(rnd() % 16), 32'd0, 1'b0};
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
