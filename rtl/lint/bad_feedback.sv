//===-- bad_feedback.sv - lint fixture for declared feedback ------------===//
//
// Spec: docs/rtl-coding-style.md, CCV-L23 (declared feedback)
//
// Every violation is intentional. tools/check-1d.sh fails if any stops
// firing here. DO NOT FIX THE VIOLATIONS IN THIS FILE.
//
// reference_nofb declares req_cy02h's read of stat_cy03h as feedback, but
// stat_cy03h's next value does not depend on req_cy02h: there is no loop,
// so the declaration is refused and the stage skip it hides is reported.
// It also lists a declaration by OI, not an architect, and one for a read
// its reader does not make. reference_noloop is reference_loop.sv's loop
// with no declaration: the arithmetic refuses the back edge's read.
// reference_badhop has two three-register loops: q's is declared with a hop
// that does not exist (q1 -> q3, where q3's next value reads q2), and p's
// without its registers, so only a two-register loop is looked for and none
// is found. Both are refused.
// reference_misalign has two real two-register loops: m's is declared two
// stages ahead where its tags give one (DA, 2026-10-23: the declaration
// states the alignment, and the tags must match it), and n's gives no
// alignment at all. Both are refused, and their stage skips reported.
//===----------------------------------------------------------------------===//

module reference_nofb (
  input  logic reference_core_clk,
  input  logic ref_rst_r00h,
  input  logic req_in_cy01h,
  output logic out_cy03h
);
  logic x_cy02h, stat_cy03h, req_cy02h, own_cy02h;
  always_ff @(posedge reference_core_clk) begin
    x_cy02h    <= req_in_cy01h;
    stat_cy03h <= x_cy02h;
  end
  always_ff @(posedge reference_core_clk) begin
    if (ref_rst_r00h) req_cy02h <= 1'b0;
    else              req_cy02h <= req_in_cy01h & ~stat_cy03h;
  end
  always_ff @(posedge reference_core_clk) begin
    own_cy02h <= req_in_cy01h;
  end
  assign out_cy03h = stat_cy03h & req_cy02h & own_cy02h;
endmodule

module reference_noloop (
  input  logic reference_core_clk,
  input  logic ref_rst_r00h,
  input  logic req_in_cy01h,
  output logic gnt_out_cy03h
);
  logic rqn_cy02h, gnn_cy03h;
  always_ff @(posedge reference_core_clk) begin
    if (ref_rst_r00h) rqn_cy02h <= 1'b0;
    else              rqn_cy02h <= req_in_cy01h & ~gnn_cy03h;
  end
  always_ff @(posedge reference_core_clk) begin
    if (ref_rst_r00h) gnn_cy03h <= 1'b0;
    else              gnn_cy03h <= rqn_cy02h;
  end
  assign gnt_out_cy03h = gnn_cy03h;
endmodule

module reference_badhop (
  input  logic reference_core_clk,
  input  logic req_in_cy01h,
  output logic out_cy04h
);
  logic q1_cy02h, q2_cy03h, q3_cy04h, p1_cy02h, p2_cy03h, p3_cy04h;
  always_ff @(posedge reference_core_clk) begin
    q1_cy02h <= req_in_cy01h & ~q3_cy04h;
    q2_cy03h <= q1_cy02h;
    q3_cy04h <= q2_cy03h;
    p1_cy02h <= req_in_cy01h & ~p3_cy04h;
    p2_cy03h <= p1_cy02h;
    p3_cy04h <= p2_cy03h;
  end
  assign out_cy04h = q3_cy04h & p3_cy04h;
endmodule

module reference_misalign (
  input  logic reference_core_clk,
  input  logic req_in_cy01h,
  output logic out_cy03h
);
  logic m1_cy02h, m2_cy03h, n1_cy02h, n2_cy03h;
  always_ff @(posedge reference_core_clk) begin
    m1_cy02h <= req_in_cy01h & ~m2_cy03h;
    m2_cy03h <= m1_cy02h;
    n1_cy02h <= req_in_cy01h & ~n2_cy03h;
    n2_cy03h <= n1_cy02h;
  end
  assign out_cy03h = m2_cy03h & n2_cy03h;
endmodule

// CCV-L23's bypass and condition reads (DA, 2026-10-23; OI's rev 188):
// offp_cy02h declares a bypass of o2_cy03h, which is loaded from another
// pipeline (block z), not from its own stage's register; wofs_cy02h's is
// declared two stages ahead where the tags give one; and cnd_cy02h, which
// declares nothing, is assigned under an if that reads a stage-03 register.
// offt_cy02h declares a bypass of otab_cy04h, a table its stage writes from
// z4_cz04h: counted in stages (DI-208) the walk still stays in the reader's
// pipeline, and z's line is not y's.
module reference_bypass (
  input  logic reference_core_clk,
  input  logic req_in_cy01h,
  input  logic oth_in_cz01h,
  output logic out_cy02h,
  output logic offt_out_cy02h
);
  logic z2_cz02h, z3_cz03h, z4_cz04h, offt_cy02h;
  logic otab_cy04h [2];
  always_ff @(posedge reference_core_clk) begin
    z2_cz02h      <= oth_in_cz01h;
    z3_cz03h      <= z2_cz02h;
    z4_cz04h      <= z3_cz03h;
    otab_cy04h[0] <= z4_cz04h;
  end
  logic o1_cz02h, o2_cy03h, w1_cy02h, w2_cy03h, offp_cy02h, wofs_cy02h, cnd_cy02h;
  always_ff @(posedge reference_core_clk) begin
    o1_cz02h <= oth_in_cz01h;
    o2_cy03h <= o1_cz02h;
    w1_cy02h <= req_in_cy01h;
    w2_cy03h <= w1_cy02h;
  end
  always_comb begin
    offp_cy02h = w1_cy02h | o2_cy03h;
    wofs_cy02h = w1_cy02h | w2_cy03h;
    cnd_cy02h  = 1'b0;
    if (w2_cy03h) cnd_cy02h = w1_cy02h;
  end
  assign out_cy02h = offp_cy02h & wofs_cy02h & cnd_cy02h;
  assign offt_cy02h = w1_cy02h | otab_cy04h[0];
  assign offt_out_cy02h = offt_cy02h;
endmodule

// reference_lanebad is reference_lane.sv's loop with cb_cy06h left out of
// its declaration: on a net of two lanes, cnt_cy05h reaches the read on lane
// 1, but lane 0's write comes from cb_cy06h (OA 771 (3)). Refused.
module reference_lanebad (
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
