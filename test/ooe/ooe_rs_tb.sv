//===-- ooe_rs_tb.sv - ooe_rs and its payload units, as ccv_ooe wires them =//
//
// The bench top for test/ooe/rs_tb.cpp: ooe_rs and an ooe_rspay per class
// (OA 669 (1)), behind ooe_rs's ports as they were before the split, so the
// bench drives and reads them unchanged. The clock-gating units' scopes are
// u_rs, u_rspr (RCU) and u_rspm (MIU).
//===----------------------------------------------------------------------===//
module ooe_rs_tb #(
  parameter int N  = 62,                 // RS entries (CCV_P_RS_RCU + CCV_P_RS_MIU)
  parameter int NR = 30,                 // RCU-class entries, [0, NR)
  parameter int A  = 4,                  // allocation ports per class (CCV_ISSUE_WIDTH)
  parameter int NC = 4,                  // completions a cycle (ccv_miu_ooe_cmpl's rate)
  parameter int PW = 1,                  // payload bits an entry holds for its issue (RA-39 (c))
  parameter int PT = 0,                  // 1: the payload's top bits are its ROB tag (ooe_ent_t's), this module's to write
  parameter int LW = 1,                  // its lead slice's bits (RA-31; OA's rev 343, (A))
  parameter int K  = 9,                  // issue slots (CCV_ISSUE_RESOURCES: S0-S3, P0-P3, R)
  parameter int SA = 4,                  // ROB slots (CCV_TIER1_WARPS), one ooe_rob_w each
  parameter int D  = 36,                 // entries a slot's ROB (CCV_P_ROB_DEPTH)
  localparam int P  = 2 * A,             // ports: RCU's 0..A-1, then MIU's
  localparam int W  = $clog2(N),
  localparam int LSA = (SA > 1) ? $clog2(SA) : 1,
  localparam int LR = (A > 1) ? $clog2(A) : 1,   // a port's rank among its slot's allocations
  localparam int TW = LSA + LR,          // a port's tag from rename: {slot, rank}
  localparam int TS = LSA + D,           // a port's staged tag: {slot, entry one-hot}
  localparam int LRF = $clog2(NR + 1),   // a class's late free count (TI-19)
  localparam int LMF = $clog2(N - NR + 1)
) (
  input  logic             ooe_core_clk,
  input  logic             ooe_rst_r00h,
  input  logic [P-1:0]     req_l_cq00h,  // port p allocates next cycle (rename's Rename 2 valid)
  input  logic [P-1:0]     req_cq01h,    // port p allocates
  input  logic [P-1:0]     row_prod_cq01h, // port p's entry writes a register some entry may wake on
  input  logic [2*P-1:0]   akind_cq01h,  // port p's entry's timer kind (ooe_wake's, OA re:OI-104)
  input  logic [3*P-1:0]   acls_cq01h,   // and its latency class
  input  logic [P*N-1:0]   row_dep_cq01h,  // port p's row: entries already in the RS
  input  logic [2*P*N-1:0] row_code_cq01h, // and each one's line select
  input  logic [P*P-1:0]   grp_dep_cq01h,  // port p's row: port q's entry, granted this cycle
  input  logic [2*P*P-1:0] grp_code_cq01h, // and its line select
  input  logic [P*P-1:0]   prv_dep_cq01h,  // port p's row: port q's entry, granted at the last edge
  input  logic [2*P*P-1:0] prv_code_cq01h, // and its line select
  input  logic [N-1:0]     sqf_cq01h,    // entries the registered squash frees this cycle
  input  logic [N-1:0]     msd_cq01h,    // ooe_wake's held misses (FMISS), as confirmation reads them now
  input  logic [N-1:0]     cfin_cq01h,   // ooe_wake's final bits, likewise
  // The confirmation leads' terms, as they stand now (ooe_wake's, ooe_sched's).
  input  logic [N-1:0]     wtl3_cq00h,   // the full-latency line rises at the next edge
  input  logic [N-1:0]     fin_cq00h,    // final
  input  logic [N-1:0]     gnt_cq01h,    // granted: issued from the next edge
  input  logic [NC-1:0]    cmpl_l_cq00h, // the completion channel's valid: a payload next cycle
  input  logic [NC*W-1:0]  cmpl_idx_cq00h, // each completion's RS entry (its payload)
  input  logic             sq_l_cq00h,   // the registered squash frees next cycle
  // The squash's decode (piece (g), OA 631/632). Each port's ROB entry,
  // {slot, rank among the slot's allocations}, rename's with its request,
  // and each slot's allocation base, one-hot, ooe_rob_w's (alo): the entry
  // is the base rotated by the rank, mod D, kept per entry in binary. Each slot's squash, every
  // ROB entry it takes (ooe_rob_w's sqm_o), and its register's lead
  // (ooe_rob_w's rd_e, a superset of its changes, the squash's and its
  // clearing's): a valid entry whose ROB entry the squash takes is freed,
  // as sqf's are (the registered squash's other frees).
  input  logic [P*TW-1:0] tg_cq01h,
  input  logic [SA*D-1:0]  alo_cq01h,
  input  logic [SA-1:0]    sq_e_cq00h,
  input  logic [SA*D-1:0]  sqm_cq01h,
  // The payload (RA-39 (c)): each port's, a cycle after its request
  // (OA-643 (A)), and its issue slot with the request, one-hot (the
  // footprint's lowest resource: an RCU entry's S0-S3 or R, an MIU
  // entry's P0-P3).
  input  logic [P*PW-1:0]  pay_cq02h,
  input  logic [P*LW-1:0]  lead_cq01h,   // and its lead slice (RA-31's static fields)
  input  logic [P*K-1:0]   home_cq01h,
  input  logic             gnt_l_cq01h,  // ooe_sched's grant register may change at the next edge
  // The entries ooe_rcupl and ooe_mempl read (OA 435 (2)(3)), from this
  // module's flops: each one's home slot, lead slice and payload. They read
  // them through ooe_sched's grant register and their own late copy of it
  // (ooe_rsread), beside their registers.
  output logic [N*K-1:0]   hq_cq02h,     // entry e's home slot, one-hot
  output logic [N*LW-1:0]  lq_cq02h,     // its lead slice
  output logic [N*PW-1:0]  pq_cq02h,     // its payload
  output logic [P-1:0]     gnt_v_cq03h,  // port p was granted, at the last edge
  output logic [P*W-1:0]   gnt_idx_cq03h, // port p's entry
  output logic [N-1:0]     valid_out_cq02h, // the valid bits (a copy for the outputs)
  output logic [N*N-1:0]   dep_cq02h,    // row i, column j: i waits on j
  output logic [2*N*N-1:0] code_cq02h,   // the cell's wake-line select
  output logic [N-1:0]     prod_o_cq02h,  // each entry writes a register some entry may wake on (ooe_sched's
                                         // confirmation, OI-45)
  output logic [N-1:0]     hcol_cq02h,   // a row has named the entry since it was allocated
  output logic [2*N-1:0]   kind_o_cq02h, // each entry's timer kind, as allocated (ooe_wake's grant)
  output logic [3*N-1:0]   cls_o_cq02h,  // and its latency class
  // Every entry a squash freed, sqf's and the decode's, for ooe_wake, a
  // cycle after the free, its own register, and its lead.
  output logic [N-1:0]     sqf_o_cq02h,
  output logic             sqf_l_cq01h,
  // Rename's RS credit counters (TI-19, ren_credit 2; OA-644 (A)): the
  // entries that confirm in this cycle whatever wake says (cn) and those
  // that confirm if their result is final (cy, with ooe_wake's fin), each
  // from a register of this module, which rename counts against its cap
  // through ooe_conf as this module frees; last cycle's frees past that
  // count, per class (flr, flm), registered; and the counters' lead, some
  // entry free in this cycle or the next (rsf_l).
  output logic [N-1:0]     cn_o_cq02h,
  output logic [N-1:0]     cy_o_cq02h,
  output logic [LRF-1:0]   flr_o_cq02h,
  output logic [LMF-1:0]   flm_o_cq02h,
  output logic             rsf_l_cq02h,
  // ooe_sched's select terms and its lead (piece (b)): valid and past
  // rename's stages, the MIU rows' emptiness (select reads no RCU row's:
  // those read as empty), each entry's ROB slot, and a row written at
  // this edge (the request leads' flops).
  output logic [N-1:0]     vel_o_cq02h,
  output logic [N-1:0]     emp_o_cq02h,
  output logic [N*LSA-1:0] slot_o_cq02h,
  output logic             alloc_o_cq01h
`ifdef CCV_CHECK_RS
  // rs_tb's control free1 (OA 650): allocation from this edge's valid bits,
  // not the registered pick, so a free is taken at free+1 and free2 must fire.
  ,
  input  logic             ctl_free1,
  // rs_tb's control rank (OA 657): the allocate cycle reads every class's
  // last grant count as 0, so a candidate the last edge took is offered
  // again; the pick assertion must fire.
  input  logic             ctl_rank
`endif
);

  // ooe_rs, and ooe_rspay a unit per class (OA 669 (1)), as ccv_ooe wires them.
  logic [A*(A+1)*NR-1:0]     pkr_cq02h;
  logic [A*(A+1)*(N - NR)-1:0] pkm_cq02h;
  logic [A*TS-1:0]           tsr_cq02h, tsm_cq02h;
  ooe_rs #(.N(N), .NR(NR), .A(A), .NC(NC), .PT(PT), .SA(SA), .D(D)) u_rs (
    .*,
    .pkr_o_cq02h(pkr_cq02h), .pkm_o_cq02h(pkm_cq02h), .tsr_o_cq02h(tsr_cq02h), .tsm_o_cq02h(tsm_cq02h));
  ooe_rspay #(.NE(NR), .A(A), .PW(PW), .PT(PT), .LW(LW), .K(K), .SA(SA), .D(D)) u_rspr (
    .ooe_core_clk, .ooe_rst_r00h,
    .req_l_cq00h(req_l_cq00h[0 +: A]), .req_cq01h(req_cq01h[0 +: A]),
    .pk_cq02h(pkr_cq02h), .tst_cq02h(tsr_cq02h),
    .pay_cq02h(pay_cq02h[0 +: A * PW]), .lead_cq01h(lead_cq01h[0 +: A * LW]), .home_cq01h(home_cq01h[0 +: A * K]),
    .gnt_l_cq01h, .gnt_cq01h(gnt_cq01h[0 +: NR]),
    .hq_cq02h(hq_cq02h[0 +: NR * K]), .lq_cq02h(lq_cq02h[0 +: NR * LW]), .pq_cq02h(pq_cq02h[0 +: NR * PW]));
  ooe_rspay #(.NE(N - NR), .A(A), .PW(PW), .PT(PT), .LW(LW), .K(K), .SA(SA), .D(D)) u_rspm (
    .ooe_core_clk, .ooe_rst_r00h,
    .req_l_cq00h(req_l_cq00h[A +: A]), .req_cq01h(req_cq01h[A +: A]),
    .pk_cq02h(pkm_cq02h), .tst_cq02h(tsm_cq02h),
    .pay_cq02h(pay_cq02h[A * PW +: A * PW]), .lead_cq01h(lead_cq01h[A * LW +: A * LW]), .home_cq01h(home_cq01h[A * K +: A * K]),
    .gnt_l_cq01h, .gnt_cq01h(gnt_cq01h[NR +: N - NR]),
    .hq_cq02h(hq_cq02h[NR * K +: (N - NR) * K]), .lq_cq02h(lq_cq02h[NR * LW +: (N - NR) * LW]), .pq_cq02h(pq_cq02h[NR * PW +: (N - NR) * PW]));
endmodule
