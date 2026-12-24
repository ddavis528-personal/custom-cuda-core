//===-- reference_lane.sv - a loop over a net of two lanes, compliant --===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 (declared feedback)
//
// As ooe_sched's credit loop before OA 771 (2)'s split: ca_cy06h's lane 0
// comes from cb_cy06h, a register whose next value reads cnt_cy05h, and its
// lane 1 from cnt_cy05h itself. The loop declared for ok_nx_cy02h's read
// names cb_cy06h, so every lane's write comes from a listed register.
// bad_feedback.sv's reference_lanebad leaves cb_cy06h out, which the lint
// refuses (OA 771 (3)). tools/check-1d.sh fails if ANY finding is reported here.
//===----------------------------------------------------------------------===//

module reference_lane (
  input  logic       reference_core_clk,
  input  logic [1:0] req_in_cy02h,
  input  logic       en_in_cy05h,
  output logic [1:0] out_cy06h
);
  logic [1:0] ok_cy03h, okd_cy04h, cnt_cy05h;
  logic       cb_cy06h, v_cy06h;
  logic       ca_cy06h [2];
  logic       ok_nx_cy02h [2];
  always_comb begin
    for (int s = 0; s < 2; s++) ok_nx_cy02h[s] = req_in_cy02h[s] & ~ca_cy06h[s];
  end
  always_ff @(posedge reference_core_clk) begin
    for (int s = 0; s < 2; s++) ok_cy03h[s] <= ok_nx_cy02h[s];
    okd_cy04h <= ok_cy03h;
    cnt_cy05h <= okd_cy04h;
    cb_cy06h  <= cnt_cy05h[0];
    v_cy06h   <= en_in_cy05h;
  end
  // Lane 0 reads cb_cy06h, a register past cnt_cy05h; lane 1 reads
  // cnt_cy05h itself (with v_cy06h, a register off the loop).
  always_comb begin
    ca_cy06h[0] = cb_cy06h;
    ca_cy06h[1] = cnt_cy05h[1] & v_cy06h;
  end
  assign out_cy06h = {ca_cy06h[1], ca_cy06h[0]};
endmodule
