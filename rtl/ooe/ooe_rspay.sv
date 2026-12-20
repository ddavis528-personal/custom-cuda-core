//===-- ooe_rspay.sv - OOE reservation stations: one class's payload -----===//
//
// Spec: OA 669 (1), on OI-390 and OI-391 (IN-70's unit cap): ooe_rs's
//       payload block, a unit per class (RCU entries [0, NR), MIU entries
//       [NR, N)), holding what that block held and nothing else; the
//       payload (RA-39 (c); OA-643 (A)), its lead slice (RA-31) and home
//       slot; the read stays ooe_rsread's (ooe_rcupl, ooe_mempl).
//
// Each of the class's A ports stages its lead slice and home slot at its
// request lead, and its payload arrives a cycle after its request, already
// in the stage's frame. At the next edge they are written into the entry
// the port was granted at the last edge, one entry's flops at a time.
//
// The write's steering is the last edge's grant, which ooe_rs holds as
// lgp_cq02h. Its enable here must come from this module's own flops
// (CG-5), so this unit keeps its own copy of that register, built as
// ooe_rs builds it: each port's slot, a mux of the pick register by the
// class's last grant count, ANDed with the port's request. The pick
// register arrives as a kept copy of ooe_rs's (pk_cq02h, flop to flop).
// The last grant count comes from this unit's own copy of the last edge's
// requests (lgv), clocked as ooe_rs's is. Both are equal to ooe_rs's at
// every edge, so the entry written here is the entry ooe_rs allocated,
// with no cycle added.
//
// With PT, the payload's top TG bits are the entry's ROB entry, {slot,
// index} (ooe_ent_t's rob tag, OA 642). That is written here from the
// port's staged tag, a kept copy of ooe_rs's (tst_cq02h), rather than
// from the payload, which rename sends without it.
//
// The stores are payload: read only through a grant of a valid entry,
// never reset. The reset is flopped (RST-1).
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK ooe_core_clk
`define CCV_RST rst_r01h

module ooe_rspay #(
  parameter int NE = 30,                 // the class's entries
  parameter int A  = 4,                  // its allocation ports (CCV_ISSUE_WIDTH)
  parameter int PW = 1,                  // payload bits an entry holds for its issue (RA-39 (c))
  parameter int PT = 0,                  // 1: the payload's top TG bits are its ROB entry, written here
  parameter int LW = 1,                  // its lead slice's bits (RA-31; OA's rev 343, (A))
  parameter int K  = 9,                  // issue slots (CCV_ISSUE_RESOURCES: S0-S3, P0-P3, R)
  parameter int SA = 4,                  // ROB slots (CCV_TIER1_WARPS)
  parameter int D  = 36,                 // entries a slot's ROB (CCV_P_ROB_DEPTH)
  localparam int LSA = (SA > 1) ? $clog2(SA) : 1,
  localparam int LD = $clog2(D),
  localparam int TG = LSA + LD,          // a ROB entry: {slot, index}
  localparam int TS = LSA + D            // a port's staged tag: {slot, entry one-hot}
) (
  input  logic              ooe_core_clk,
  input  logic              ooe_rst_r00h,
  input  logic [A-1:0]      req_l_cq00h, // port p allocates next cycle (rename's Rename 2 valid)
  input  logic [A-1:0]      req_cq01h,   // port p allocates
  // ooe_rs's pick register, the class's rows, a kept copy: port r's slot
  // if the class's last grant count was m, at ((r * (A + 1) + m) * NE + e).
  input  logic [A*(A+1)*NE-1:0] pk_cq02h,
  // ooe_rs's staged tags, the class's ports, a kept copy (PT).
  input  logic [A*TS-1:0]   tst_cq02h,
  // The payload, a cycle after its request (OA-643 (A)), its lead slice
  // and its home slot, one-hot, with the request.
  input  logic [A*PW-1:0]   pay_cq02h,
  input  logic [A*LW-1:0]   lead_cq01h,
  input  logic [A*K-1:0]    home_cq01h,
  // For the checks: ooe_sched's grant register's lead and its grants.
  input  logic              gnt_l_cq01h,
  input  logic [NE-1:0]     gnt_cq01h,
  output logic [NE*K-1:0]   hq_cq02h,    // entry e's home slot, one-hot
  output logic [NE*LW-1:0]  lq_cq02h,    // its lead slice
  output logic [NE*PW-1:0]  pq_cq02h     // its payload
);

  // The reset, flopped before any use (RST-1).
  logic rst_r01h;
  always_ff @(posedge ooe_core_clk) rst_r01h <= ooe_rst_r00h;

  // The request leads' flops, written every cycle.
  logic [A-1:0] req_en_cq01h;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) req_en_cq01h <= '0;
    else          req_en_cq01h <= req_l_cq00h;
  end

  // The last edge's requests (ooe_rs's lgv, the class's), clocked as
  // ooe_rs's: with any request and the edge after to clear.
  logic [A-1:0] lgv_cq02h;
  logic         lg_en_cq02h;
  assign lg_en_cq02h = req_en_cq01h != '0 || req_en_cq01h != lgv_cq02h;
  // The class's last grant count m, one-hot (ooe_rs's mo).
  logic [A:0] mo_cq02h;
  always_comb
    for (int m = 0; m < A + 1; m++)
      mo_cq02h[m] = (m == 0 || lgv_cq02h[m - 1]) && (m == A || !lgv_cq02h[m]);
  // Each port's slot (ooe_rs's pk) and its grant (g).
  function automatic logic [NE-1:0] slot(input logic [A*(A+1)*NE-1:0] pk, input logic [A:0] mo, input int r);
    slot = '0;
    for (int m = 0; m < A + 1; m++) slot = slot | (pk[(r * (A + 1) + m) * NE +: NE] & {NE{mo[m]}});
  endfunction
  logic [A*NE-1:0] g_cq02h;
  always_comb
    for (int r = 0; r < A; r++)
      g_cq02h[r * NE +: NE] = slot(pk_cq02h, mo_cq02h, r) & {NE{req_cq01h[r]}};
  // The last edge's grant, the write's steering (ooe_rs's lgp).
  logic [A*NE-1:0] lgp_cq02h;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      lgv_cq02h <= '0;
      lgp_cq02h <= '0;
    end else if (lg_en_cq02h) begin
      lgv_cq02h <= req_cq01h;
      lgp_cq02h <= g_cq02h;
    end
  end

  // Each port's lead slice and home slot, staged at its request lead.
  logic [A*LW-1:0] lst_cq02h;
  logic [A*K-1:0]  hst_cq02h;
  always_ff @(posedge ooe_core_clk)
    for (int p = 0; p < A; p++)
      if (req_en_cq01h[p]) begin
        lst_cq02h[p * LW +: LW] <= lead_cq01h[p * LW +: LW];
        hst_cq02h[p * K +: K]   <= home_cq01h[p * K +: K];
      end

  // Each port's ROB entry in binary, from its staged tag (PT).
  function automatic logic [LD-1:0] enc(input logic [D-1:0] oh);
    enc = '0;
    for (int j = 0; j < D; j++) enc = enc | (oh[j] ? LD'(j) : '0);
  endfunction
  logic [A*TG-1:0] tgx_cq02h;
  always_comb
    for (int p = 0; p < A; p++)
      tgx_cq02h[p * TG +: TG] = {tst_cq02h[p * TS + D +: LSA], enc(tst_cq02h[p * TS +: D])};

  // The write: each entry's flops, at the edge after its grant.
  logic [NE-1:0] pw_en_cq02h;
  always_comb begin
    pw_en_cq02h = '0;
    for (int q = 0; q < A; q++) pw_en_cq02h = pw_en_cq02h | lgp_cq02h[q * NE +: NE];
  end
  logic [NE*PW-1:0] pd_cq02h;
  logic [NE*LW-1:0] ld_cq02h;
  logic [NE*K-1:0]  hd_cq02h;
  always_comb
    for (int i = 0; i < NE; i++) begin
      logic [TG-1:0] td;
      pd_cq02h[i * PW +: PW] = '0;
      ld_cq02h[i * LW +: LW] = '0;
      hd_cq02h[i * K +: K]   = '0;
      td = '0;
      for (int p = 0; p < A; p++)
        if (lgp_cq02h[p * NE + i]) begin
          pd_cq02h[i * PW +: PW] = pd_cq02h[i * PW +: PW] | pay_cq02h[p * PW +: PW];
          ld_cq02h[i * LW +: LW] = ld_cq02h[i * LW +: LW] | lst_cq02h[p * LW +: LW];
          hd_cq02h[i * K +: K]   = hd_cq02h[i * K +: K] | hst_cq02h[p * K +: K];
          td = td | tgx_cq02h[p * TG +: TG];
        end
      if (PT != 0) pd_cq02h[i * PW + PW - TG +: TG] = td;
    end
  always_ff @(posedge ooe_core_clk)
    for (int i = 0; i < NE; i++)
      if (pw_en_cq02h[i]) begin
        pq_cq02h[i * PW +: PW] <= pd_cq02h[i * PW +: PW];
        lq_cq02h[i * LW +: LW] <= ld_cq02h[i * LW +: LW];
        hq_cq02h[i * K +: K]   <= hd_cq02h[i * K +: K];
      end

  // -- Checks -------------------------------------------------------------
  // The issue register's lead (the grant register's, flopped).
  logic iss_en_cq02h;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) iss_en_cq02h <= 1'b0;
    else          iss_en_cq02h <= gnt_l_cq01h;
  end
  // A granted entry has one slot, and no two of the class's grants share
  // one (V-60; the classes' slots are apart).
  logic slot_ok_cq02h;
  always_comb begin
    logic [K-1:0] seen;
    slot_ok_cq02h = 1'b1;
    seen = '0;
    for (int e = 0; e < NE; e++)
      if (gnt_cq01h[e]) begin
        if (!$onehot(hq_cq02h[e * K +: K]) || (seen & hq_cq02h[e * K +: K]) != '0) slot_ok_cq02h = 1'b0;
        seen = seen | hq_cq02h[e * K +: K];
      end
  end
  `CCV_ASSERT(slot_onehot, !iss_en_cq02h || slot_ok_cq02h)
  // The grant is one entry a port, and no entry two ports'.
  logic grant_ok_cq02h;
  always_comb begin
    logic [NE-1:0] seen;
    grant_ok_cq02h = 1'b1;
    seen = '0;
    for (int r = 0; r < A; r++) begin
      if (g_cq02h[r * NE +: NE] != '0 && !$onehot(g_cq02h[r * NE +: NE])) grant_ok_cq02h = 1'b0;
      if ((seen & g_cq02h[r * NE +: NE]) != '0) grant_ok_cq02h = 1'b0;
      seen = seen | g_cq02h[r * NE +: NE];
    end
  end
  `CCV_ASSERT(pay_grant, grant_ok_cq02h)
  `CCV_ASSERT_KNOWN(req_known, req_cq01h)
  `CCV_ASSERT_KNOWN(req_l_known, req_l_cq00h)

endmodule
`undef CCV_CLK
`undef CCV_RST
