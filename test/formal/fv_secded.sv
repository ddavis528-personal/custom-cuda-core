//===-- fv_secded.sv - the SECDED code, every word and every flip ---------===//
//
// Spec: docs/rtl-coding-style.md, "Array reliability" (DA rulings TI-474 to
//       TI-476); TI-711 (6), PI-8 (the M7 wording: every single flip
//       corrected, every double flagged, no false alarm).
// A formal harness (tools/check-formal.sh, "SECDED").
//
// The three helpers in series, as a block uses them: ccv_common_secded_enc
// writes the check bits, a stored word of K + R bits takes up to two flips at
// free positions, then ccv_common_secded_syn and ccv_common_secded_fix read
// it back. Every input is free in every frame (the data word, both flip
// positions and whether each is taken), and the helpers are combinational,
// so a proof is exhaustive over every K-bit word and every flip pattern of
// weight 0, 1 and 2, data bits and check bits alike:
//   clean      no flip: syndrome zero, q is the data, neither flag
//   single     one flip anywhere: sec, not ded, q is the data written
//   double     two distinct flips: ded, not sec
// A flip position at or past K + R, or a second flip on the first's bit,
// flips nothing, so the weight `nerr` counts only flips that land.
//
// FV_TRIPLE adds a third flip and asserts `triple`: three flagged ded. A
// Hsiao code miscorrects some triples (their odd syndrome can equal a
// column), so it must FAIL: the control that the harness can tell a code's
// limit from its guarantee.
//===----------------------------------------------------------------------===//
module fv_secded #(
  parameter int K = 64,
  localparam int R = $clog2(K + $clog2(K) + 1) + 1,
  localparam int N = K + R,
  localparam int PW = $clog2(N) + 1
) (
  input  logic [K-1:0]  data,
  input  logic [PW-1:0] p1, p2, p3,
  input  logic          t1, t2, t3
);
  logic [R-1:0] chk;
  ccv_common_secded_enc #(.K(K)) u_enc (.data(data), .chk(chk));

  // The flips that land: each in range and on a bit no earlier one took.
  logic k1, k2, k3;
  assign k1 = t1 && p1 < PW'(N);
  assign k2 = t2 && p2 < PW'(N) && !(k1 && p2 == p1);
`ifdef FV_TRIPLE
  assign k3 = t3 && p3 < PW'(N) && !(k1 && p3 == p1) && !(k2 && p3 == p2);
`else
  assign k3 = 1'b0;
`endif
  logic [N-1:0] e;
  always_comb begin
    e = '0;
    if (k1) e = e | (N'(1) << p1);
    if (k2) e = e | (N'(1) << p2);
    if (k3) e = e | (N'(1) << p3);
  end
  logic [1:0] nerr;
  assign nerr = 2'(k1) + 2'(k2) + 2'(k3);

  // The stored word as read: data in the low K bits, check bits above.
  logic [K-1:0] rd_data;
  logic [R-1:0] rd_chk;
  assign rd_data = data ^ e[K-1:0];
  assign rd_chk  = chk ^ e[N-1:K];

  logic [R-1:0] syn;
  logic [K-1:0] q;
  logic         sec, ded;
  ccv_common_secded_syn #(.K(K)) u_syn (.data(rd_data), .chk(rd_chk), .syn(syn));
  ccv_common_secded_fix #(.K(K)) u_fix (.data(rd_data), .syn(syn), .q(q), .sec(sec), .ded(ded));

  // Immediate (unclocked) assertions: the model has no state at all, so the
  // proof is one SAT query per property, not an induction.
  always_comb begin
    clean:  assert (nerr != 2'd0 || (syn == '0 && q == data && !sec && !ded));
    single: assert (nerr != 2'd1 || (q == data && sec && !ded));
    double: assert (nerr != 2'd2 || (ded && !sec));
`ifdef FV_TRIPLE
    triple: assert (nerr != 2'd3 || ded);
`endif
  end
endmodule

