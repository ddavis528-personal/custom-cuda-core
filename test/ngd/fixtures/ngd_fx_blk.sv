// check-ngd fixtures: blocks assembled, for the block checks. A source
// whose output is a multiply after its flops and a sink whose input is a
// multiply before its flop, 2 bits (shallow) or 8 (deep). Two multiplies in
// series do not merge into one shallower tree, as two parities would when
// flattened; four tops:
//   ngd_fx_blk_ok      shallow into shallow, ports registered: passes
//   ngd_fx_blk_long    deep into deep: flop to flop over the stage
//   ngd_fx_blk_comb    an output driven through a gate after its flops
//   ngd_fx_blk_deepin  an input through 64-bit parity before its flop
// tools/check-ngd.py --selftest.
module ngd_fx_src #(parameter int W = 2) (
  input  logic           clk,
  input  logic [2*W-1:0] d,
  output logic [2*W-1:0] y
);
  logic [2*W-1:0] q;
  always_ff @(posedge clk) q <= d;
  assign y = q[W-1:0] * q[2*W-1:W];
endmodule

module ngd_fx_dst #(parameter int W = 2) (
  input  logic           clk,
  input  logic [2*W-1:0] a,
  output logic [2*W-1:0] q
);
  always_ff @(posedge clk) q <= a[W-1:0] * a[2*W-1:W];
endmodule
// ngd_fx_dst's multiply ORed with its input shifted: a 4-bit multiply alone
// maps to 12.0 NGD on Yosys 0.71 (12.96 on 0.33), within the default port
// budget; this to 13.0, the lead-field controls' "over 12, within 13".
module ngd_fx_dsto #(parameter int W = 2) (
  input  logic           clk,
  input  logic [2*W-1:0] a,
  output logic [2*W-1:0] q
);
  always_ff @(posedge clk) q <= (a[W-1:0] * a[2*W-1:W]) | (a >> 1);
endmodule

module ngd_fx_blk_ok (
  input  logic       clk,
  input  logic [3:0] i,
  output logic [3:0] o
);
  logic [3:0] i_q, y;
  always_ff @(posedge clk) i_q <= i;
  ngd_fx_src #(.W(2)) u_src (.clk(clk), .d(i_q), .y(y));
  ngd_fx_dst #(.W(2)) u_dst (.clk(clk), .a(y), .q(o));
endmodule

module ngd_fx_blk_long (
  input  logic        clk,
  input  logic [15:0] i,
  output logic [15:0] o
);
  logic [15:0] i_q, y;
  always_ff @(posedge clk) i_q <= i;
  ngd_fx_src #(.W(8)) u_src (.clk(clk), .d(i_q), .y(y));
  ngd_fx_dst #(.W(8)) u_dst (.clk(clk), .a(y), .q(o));
endmodule

module ngd_fx_blk_comb (
  input  logic       clk,
  input  logic [1:0] i,
  output logic       o
);
  logic [1:0] q;
  always_ff @(posedge clk) q <= i;
  assign o = q[0] & q[1];
endmodule

// One gate between an input and its flop: inside the old 12-NGD port budget,
// but a crossing carries no logic (AR's rev 285 (5)), so the block fails.
module ngd_fx_blk_onein (
  input  logic       clk,
  input  logic [1:0] i,
  output logic       o
);
  always_ff @(posedge clk) o <= i[0] & i[1];
endmodule

module ngd_fx_blk_deepin (
  input  logic        clk,
  input  logic [63:0] i,
  output logic        o
);
  always_ff @(posedge clk) o <= ^i;
endmodule

// The budget files' convergence pass (tools/check-ngd.py converge()): a
// source whose output is one gate after its flops and a sink whose input is
// one gate before its flop, each with a budget file beside it
// (ngd_fx_bsrc.ngd.json: y required at 14; ngd_fx_bdst.ngd.json: a arriving
// at 15), and an inner helper, an XOR (ngd_fx_inner.ngd.json). Four tops:
//   ngd_fx_asm_ok         y straight into a: 14 by 15, converges
//   ngd_fx_asm_gap        y through an XOR into a: logic on a path that
//                         touches none of the parent's flops (NGD-5)
//   ngd_fx_asm_inner      y through the inner helper into the parent's flop:
//                         the helper's XOR is the parent's, 14 plus it within
//                         the stage; cut out at its default ports instead,
//                         14 would miss its input's 13
//   ngd_fx_asm_inner_gap  y through the inner helper into a: glue (NGD-5)
module ngd_fx_bsrc (
  input  logic       clk,
  input  logic [3:0] d,
  output logic       y
);
  logic [3:0] q;
  always_ff @(posedge clk) q <= d;
  assign y = q[0] & q[1];
endmodule

module ngd_fx_bdst (
  input  logic clk,
  input  logic a,
  input  logic b,
  output logic q
);
  always_ff @(posedge clk) q <= a ^ b;
endmodule

module ngd_fx_asm_ok (
  input  logic       clk,
  input  logic [3:0] i,
  output logic       o
);
  logic [3:0] i_q;
  logic       y;
  always_ff @(posedge clk) i_q <= i;
  ngd_fx_bsrc u_src (.clk(clk), .d(i_q), .y(y));
  ngd_fx_bdst u_dst (.clk(clk), .a(y), .b(i_q[3]), .q(o));
endmodule

// The parent's wire, fanned out (RA-33 on the parent's net; 2026-11-06):
// u_src.y straight into N receivers' a. The selftest's budgets meet
// exactly, y required at 15 and a arriving at 15, so the connection
// converges only while its N pins on the parent's net cost no fanout term:
// N = 4 passes, N = 8 is one INV stage past FO4 and does not converge.
module ngd_fx_asm_fan #(parameter int N = 8) (
  input  logic         clk,
  input  logic [3:0]   i,
  output logic [N-1:0] o
);
  logic [3:0] i_q;
  logic       y;
  always_ff @(posedge clk) i_q <= i;
  ngd_fx_bsrc u_src (.clk(clk), .d(i_q), .y(y));
  for (genvar k = 0; k < N; k++) begin : g_dst
    ngd_fx_bdst u_dst (.clk(clk), .a(y), .b(i_q[3]), .q(o[k]));
  end
endmodule

module ngd_fx_asm_gap (
  input  logic       clk,
  input  logic [3:0] i,
  output logic       o
);
  logic [3:0] i_q;
  logic       y, g;
  always_ff @(posedge clk) i_q <= i;
  ngd_fx_bsrc u_src (.clk(clk), .d(i_q), .y(y));
  assign g = y ^ (i_q[2] & i_q[3]);
  ngd_fx_bdst u_dst (.clk(clk), .a(g), .b(i_q[3]), .q(o));
endmodule

module ngd_fx_inner (
  input  logic a,
  input  logic b,
  output logic y
);
  assign y = a ^ b;
endmodule

module ngd_fx_asm_inner (
  input  logic       clk,
  input  logic [3:0] i,
  output logic       o
);
  logic [3:0] i_q;
  logic       y, g;
  always_ff @(posedge clk) i_q <= i;
  ngd_fx_bsrc  u_src (.clk(clk), .d(i_q), .y(y));
  ngd_fx_inner u_inn (.a(y), .b(i_q[2]), .y(g));
  always_ff @(posedge clk) o <= g;
endmodule

// A parameterised inner helper (OI-69): Yosys names its derived copy
// $paramod$<sha1>\ngd_fx_pinner, its 64-bit parameter string being long, and
// check-ngd must flatten that form into its parent as well.
module ngd_fx_pinner #(
  parameter logic [63:0] K = 64'h0
) (
  input  logic a,
  input  logic b,
  output logic y
);
  assign y = a ^ b ^ K[0];
endmodule

module ngd_fx_asm_pinner (
  input  logic       clk,
  input  logic [3:0] i,
  output logic       o
);
  logic [3:0] i_q;
  logic       y, g;
  always_ff @(posedge clk) i_q <= i;
  ngd_fx_bsrc  u_src (.clk(clk), .d(i_q), .y(y));
  ngd_fx_pinner #(.K(64'hdeadbeef_deadbeef)) u_inn (.a(y), .b(i_q[2]), .y(g));
  always_ff @(posedge clk) o <= g;
endmodule

module ngd_fx_asm_inner_gap (
  input  logic       clk,
  input  logic [3:0] i,
  output logic       o
);
  logic [3:0] i_q;
  logic       y, g;
  always_ff @(posedge clk) i_q <= i;
  ngd_fx_bsrc  u_src (.clk(clk), .d(i_q), .y(y));
  ngd_fx_inner u_inn (.a(y), .b(i_q[2]), .y(g));
  ngd_fx_bdst  u_dst (.clk(clk), .a(g), .b(i_q[3]), .q(o));
endmodule

// The boundary rule as a sum of parts (Daniel, 2026-11-06): a block port
// wired straight to a child's pin is held to that pin's own measurement, at
// the child's parameters. Two tops:
//   ngd_fx_blk_kidout  an output wired from ngd_fx_src's y, a multiply after
//                      its flops: not straight from a flop, through the child
//   ngd_fx_blk_kidin   an input wired into ngd_fx_dst's a, a multiply before
//                      its flop: not straight into one, through the child
module ngd_fx_blk_kidout (
  input  logic       clk,
  input  logic [3:0] i,
  output logic [3:0] o
);
  logic [3:0] i_q;
  always_ff @(posedge clk) i_q <= i;
  ngd_fx_src #(.W(2)) u_src (.clk(clk), .d(i_q), .y(o));
endmodule

module ngd_fx_blk_kidin (
  input  logic       clk,
  input  logic [3:0] i,
  output logic [3:0] o
);
  ngd_fx_dst #(.W(2)) u_dst (.clk(clk), .a(i), .q(o));
endmodule

// The boundary with the fanout term (2026-11-06): an input wired straight
// into N children's flops. Its net carries N pins in the parent, so past 4
// it is a buffer tree before those flops, not straight into one: N = 4
// passes, N = 8 does not.
module ngd_fx_reg (
  input  logic clk,
  input  logic a,
  output logic q
);
  always_ff @(posedge clk) q <= a;
endmodule

module ngd_fx_blk_fanin #(parameter int N = 8) (
  input  logic         clk,
  input  logic         i,
  output logic [N-1:0] o
);
  for (genvar k = 0; k < N; k++) begin : g_reg
    ngd_fx_reg u_reg (.clk(clk), .a(i), .q(o[k]));
  end
endmodule

// The hidden stage at a flopped end (AR's rev 310): a block inside a wrapper
// whose own flops stand for the repeaters' boundary flops. Channel c is the
// block's sending end, r its receiving end, each a valid and a 4-bit payload.
//   ngd_fx_hwrp_reg  the block takes r whole straight into its flops and
//                    drives c whole straight from them: at flopped ends, two
//                    registers in series each way; at no-flop ends, fine
//   ngd_fx_hwrp_mix  one payload bit of each through a gate: the port is the
//                    block's logic, timed to its budget, so it passes even
//                    with its other bits straight (held tags)
//   ngd_fx_hwrp_c0   ngd_fx_hwrp_reg's registers on per-slot ports, c_c0 and
//                    r_c0 (a slotted channel's _c<n>): refused the same way
module ngd_fx_hblk_reg (
  input  logic       clk,
  input  logic       r_valid,
  input  logic [3:0] r_payload,
  output logic       c_valid,
  output logic [3:0] c_payload
);
  always_ff @(posedge clk) begin
    c_valid   <= r_valid;
    c_payload <= r_payload;
  end
endmodule

module ngd_fx_hblk_mix (
  input  logic       clk,
  input  logic       r_valid,
  input  logic [3:0] r_payload,
  output logic       c_valid,
  output logic [3:0] c_payload
);
  logic [3:0] p;
  always_ff @(posedge clk) begin
    c_valid <= r_valid;
    p       <= {r_payload[3:1], r_payload[0] ^ r_payload[1]};
  end
  assign c_payload = {p[3:1], p[0] & p[1]};
endmodule

module ngd_fx_hwrp_reg (
  input  logic       clk,
  input  logic       r_valid,
  input  logic [3:0] r_payload,
  output logic       c_valid,
  output logic [3:0] c_payload
);
  logic       rv, cv;
  logic [3:0] rp, cp;
  always_ff @(posedge clk) begin
    rv <= r_valid;  rp <= r_payload;
    c_valid <= cv;  c_payload <= cp;
  end
  ngd_fx_hblk_reg u_blk (.clk(clk), .r_valid(rv), .r_payload(rp), .c_valid(cv), .c_payload(cp));
endmodule

module ngd_fx_hwrp_mix (
  input  logic       clk,
  input  logic       r_valid,
  input  logic [3:0] r_payload,
  output logic       c_valid,
  output logic [3:0] c_payload
);
  logic       rv, cv;
  logic [3:0] rp, cp;
  always_ff @(posedge clk) begin
    rv <= r_valid;  rp <= r_payload;
    c_valid <= cv;  c_payload <= cp;
  end
  ngd_fx_hblk_mix u_blk (.clk(clk), .r_valid(rv), .r_payload(rp), .c_valid(cv), .c_payload(cp));
endmodule

module ngd_fx_hblk_c0 (
  input  logic       clk,
  input  logic       r_c0_valid,
  input  logic [3:0] r_c0_payload,
  output logic       c_c0_valid,
  output logic [3:0] c_c0_payload
);
  always_ff @(posedge clk) begin
    c_c0_valid   <= r_c0_valid;
    c_c0_payload <= r_c0_payload;
  end
endmodule

module ngd_fx_hwrp_c0 (
  input  logic       clk,
  input  logic       r_c0_valid,
  input  logic [3:0] r_c0_payload,
  output logic       c_c0_valid,
  output logic [3:0] c_c0_payload
);
  logic       rv, cv;
  logic [3:0] rp, cp;
  always_ff @(posedge clk) begin
    rv <= r_c0_valid;  rp <= r_c0_payload;
    c_c0_valid <= cv;  c_c0_payload <= cp;
  end
  ngd_fx_hblk_c0 u_blk (.clk(clk), .r_c0_valid(rv), .r_c0_payload(rp),
                        .c_c0_valid(cv), .c_c0_payload(cp));
endmodule

// The one-cell capture (AR's rev 326, re:RI-22 (3)): a block input wired to a
// child whose flop takes it under the flop's own synchronous reset (an AND
// with the flopped reset, RST-1) or its own enable from the child's flops
// (CG-5) is straight into that flop. One gate more is logic.
//   MODE 0  reset: if (!rst_q) q <= 0; else q <= a                 straight
//   MODE 1  reset and an own-flop enable                            straight
//   MODE 2  reset, and a & k_q: one gate more                       refused
//   MODE 3  the reset port itself, not flopped (RST-1)              refused
//   MODE 4  an enable from input b, not the child's flops (CG-5)    refused
module ngd_fx_cap #(parameter int MODE = 0) (
  input  logic clk,
  input  logic rst_n,
  input  logic a,
  input  logic b,
  output logic q,
  output logic k
);
  logic rst_q, en_q;
  always_ff @(posedge clk) rst_q <= rst_n;
  always_ff @(posedge clk) begin
    if (!rst_q) begin
      en_q <= 1'b0;
      k    <= 1'b0;
    end else begin
      en_q <= ~en_q;
      k    <= b;
    end
  end
  if (MODE == 0) begin : g_rst
    always_ff @(posedge clk) if (!rst_q) q <= 1'b0; else q <= a;
  end else if (MODE == 1) begin : g_en
    always_ff @(posedge clk) if (!rst_q) q <= 1'b0; else if (en_q) q <= a;
  end else if (MODE == 2) begin : g_gate
    always_ff @(posedge clk) if (!rst_q) q <= 1'b0; else q <= a & k;
  end else if (MODE == 3) begin : g_raw
    always_ff @(posedge clk) if (!rst_n) q <= 1'b0; else q <= a;
  end else begin : g_inen
    always_ff @(posedge clk) if (!rst_q) q <= 1'b0; else if (b) q <= a;
  end
endmodule

module ngd_fx_blk_cap #(parameter int MODE = 0) (
  input  logic clk,
  input  logic rst_n,
  input  logic i,
  input  logic j,
  output logic o,
  output logic p
);
  ngd_fx_cap #(.MODE(MODE)) u_cap (.clk(clk), .rst_n(rst_n), .a(i), .b(j), .q(o), .k(p));
endmodule

// A zero-cycle end of the second kind (params/links.json no_flop_port_budget;
// AR's rev 326): the wrapper wires r_payload straight to the block, whose
// child takes it through logic (a W-bit multiply) before its flop. Held to
// the block's input budget for the port, 12 by default, instead of straight
// in: W = 2 within it, W = 8 over it; unlisted, held straight in.
module ngd_fx_zblk #(parameter int W = 2) (
  input  logic           clk,
  input  logic [2*W-1:0] r_payload,
  output logic [2*W-1:0] q
);
  ngd_fx_dst #(.W(W)) u_dst (.clk(clk), .a(r_payload), .q(q));
endmodule

module ngd_fx_zwrp #(parameter int W = 2) (
  input  logic           clk,
  input  logic [2*W-1:0] r_payload,
  output logic [2*W-1:0] q
);
  ngd_fx_zblk #(.W(W)) u_blk (.clk(clk), .r_payload(r_payload), .q(q));
endmodule

// A no-flop sending end's credit input budgeted alone (AR 442 (1), AR 487):
// r_credit into the multiply before u_dst's flop, as ngd_fx_zblk's payload.
module ngd_fx_cblk #(parameter int W = 2) (
  input  logic           clk,
  input  logic [2*W-1:0] r_credit,
  output logic [2*W-1:0] q
);
  ngd_fx_dst #(.W(W)) u_dst (.clk(clk), .a(r_credit), .q(q));
endmodule

module ngd_fx_cwrp #(parameter int W = 2) (
  input  logic           clk,
  input  logic [2*W-1:0] r_credit,
  output logic [2*W-1:0] q
);
  ngd_fx_cblk #(.W(W)) u_blk (.clk(clk), .r_credit(r_credit), .q(q));
endmodule

// A second-kind link's sending end (AR 630): s_payload is ngd_fx_src's
// multiply after its flop, W wide. T = 1 also XORs the input d into it at
// the block's own level: an input running straight through to the port.
module ngd_fx_sblk #(parameter int W = 2, parameter int T = 0) (
  input  logic           clk,
  input  logic [2*W-1:0] d,
  output logic [2*W-1:0] s_payload
);
  logic [2*W-1:0] y;
  ngd_fx_src #(.W(W)) u_src (.clk(clk), .d(d), .y(y));
  assign s_payload = T ? (y ^ d) : y;
endmodule

module ngd_fx_swrp #(parameter int W = 2, parameter int T = 0) (
  input  logic           clk,
  input  logic [2*W-1:0] d,
  output logic [2*W-1:0] s_payload
);
  ngd_fx_sblk #(.W(W), .T(T)) u_blk (.clk(clk), .d(d), .s_payload(s_payload));
endmodule

// Per-field lead budgets at a zero-cycle end (DA tab rev 116): r_payload is
// {lead_f, the rest}, lead_f's 2*W bits into one multiply (u_ld), the rest's
// 2*V into another (u_rs). F = 1 also takes lead_f into four flops of the
// block's own, five pins on each bit's net: one INV stage of fanout term.
module ngd_fx_lblk #(parameter int W = 4, parameter int V = 2, parameter int F = 0) (
  input  logic               clk,
  input  logic [2*W+2*V-1:0] r_payload,
  output logic [2*W-1:0]     q,
  output logic [2*V-1:0]     p,
  output logic [8*W-1:0]     fq
);
  ngd_fx_dsto #(.W(W)) u_ld (.clk(clk), .a(r_payload[2*W+2*V-1:2*V]), .q(q));
  ngd_fx_dsto #(.W(V)) u_rs (.clk(clk), .a(r_payload[2*V-1:0]), .q(p));
  if (F) begin : g_fan
    // Four copies, each (* keep *), or synthesis merges them into one.
    (* keep *) logic [2*W-1:0] f0_q, f1_q, f2_q, f3_q;
    always_ff @(posedge clk) begin
      f0_q <= r_payload[2*W+2*V-1:2*V];
      f1_q <= r_payload[2*W+2*V-1:2*V];
      f2_q <= r_payload[2*W+2*V-1:2*V];
      f3_q <= r_payload[2*W+2*V-1:2*V];
    end
    assign fq = {f3_q, f2_q, f1_q, f0_q};
  end else begin : g_nofan
    assign fq = '0;
  end
endmodule

module ngd_fx_lwrp #(parameter int W = 4, parameter int V = 2, parameter int F = 0) (
  input  logic               clk,
  input  logic [2*W+2*V-1:0] r_payload,
  output logic [2*W-1:0]     q,
  output logic [2*V-1:0]     p,
  output logic [8*W-1:0]     fq
);
  ngd_fx_lblk #(.W(W), .V(V), .F(F)) u_blk (.clk(clk), .r_payload(r_payload), .q(q), .p(p),
                                            .fq(fq));
endmodule

// A wake tap (AR's rev 336, RI-25 (4) (b)): kill_valid, a block input that is
// no channel's _wake, is taken by a flop of the block's own (kv_q, its data
// load) and tapped into the block clock's wake vector beside a channel's
// x_wake and the block's own wake sources (r_q). ngd_fx_wclk stands for
// ccv_common_clk: its wake OR-reduced into its wake flop, N bits wide, then
// G XOR stages with its own flops, the depth a wake source is held to.
//   DG  glue on kill_valid's data load before kv_q (refused: the tap
//       excuses only the wake path)
//   OI  1: another input, oth, ORed into the wake beside kill_valid
//       (not on the tap list: refused, as any input into logic)
//   WK  1: an outbound wake keep flop of the block's own, wk_q (AR 594 (4):
//       SYU's wake_*_cb04h), takes kill_valid through ngd_fx_wclk's cone
//       inline, WN bits wide and WG XOR stages deep: a flop endpoint of
//       the tap, held to 12 as the wake port is
module ngd_fx_wclk #(parameter int N = 4, parameter int G = 0) (
  input  logic         clk,
  input  logic [N-1:0] wake,
  output logic         q
);
  logic [G:0] s_q;
  logic w;
  always_comb begin
    w = |wake;
    for (int k = 0; k < G; k++) w = w ^ s_q[k];
  end
  always_ff @(posedge clk) begin
    s_q <= (s_q << 1) | (G+1)'(q);
    q   <= w;
  end
endmodule

module ngd_fx_blk_kv #(parameter int N = 4, parameter int G = 0, parameter int DG = 0,
                       parameter int OI = 0, parameter int WK = 0, parameter int WN = 4,
                       parameter int WG = 0) (
  input  logic clk,
  input  logic kill_valid,
  input  logic x_wake,
  input  logic oth,
  output logic kv_o,
  output logic w_o,
  output logic wk_o
);
  if (WK) begin : g_wk
    logic [WN-2:0] wr_q;
    logic [WG:0]   ws_q;
    (* keep *) logic wk_q;
    logic wv;
    always_comb begin
      wv = |{wr_q, kill_valid};
      for (int k = 0; k < WG; k++) wv = wv ^ ws_q[k];
    end
    always_ff @(posedge clk) begin
      wr_q <= {wr_q[WN-3:0], wk_q};
      ws_q <= (ws_q << 1) | (WG+1)'(wk_q);
      wk_q <= wv;
    end
    assign wk_o = wk_q;
  end else begin : g_nwk
    assign wk_o = 1'b0;
  end
  logic [N-1:0] r_q;
  logic kv_q, o_q;
  always_ff @(posedge clk) begin
    kv_q <= DG ? kill_valid ^ r_q[0] : kill_valid;
    o_q  <= oth;
    r_q  <= {r_q[N-2:0], kv_q ^ o_q};
  end
  assign kv_o = kv_q;
  ngd_fx_wclk #(.N(N), .G(G)) u_clk (.clk(clk),
    .wake({r_q[N-1:2], OI ? (oth | r_q[1]) : r_q[1], x_wake, kill_valid}), .q(w_o));
endmodule
