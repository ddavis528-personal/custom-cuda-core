//===-- ooe_rs.sv - OOE reservation stations: valid, allocation, matrix -===//
//
// Spec: the design doc's Reservation stations and dependency matrix
//       (A-62, A-73: a cell per ordered pair, its dependency bit and its
//       2-bit wake-line select), the RS classes (30 RCU, 15 MIU), the reset
//       line (OI-36 (6): valid bits reset; the cells are payload guarded by
//       their row's valid, every one written at allocation) and DA's
//       response OI-39 (the RS keeps same-edge reuse unless its RTL
//       measures over the stage).
//
// The RS valid bits and the dependency matrix. Each class, RCU entries
// [0, NR) and MIU entries [NR, N), has A allocation ports, used in order.
// Port k takes the free entry with exactly k free entries below it in its
// class: first fit, as the model's rsAlloc. An entry freed this cycle (a
// confirmation or a squash) counts as free: the RS keeps same-edge reuse.
// The free count below each entry saturates at A and is kept as a
// thermometer, so two counts add as an AND-OR with no carry; the counts
// come from a Sklansky prefix tree, log2 of the class size deep.
//
// An allocation writes the entry's whole row: its dependency bits and line
// selects for entries already in the RS, and for entries granted this
// cycle to another port (an older producer renamed in the same group, in
// either class), named by port. A free clears the entry's column in every
// row, the rows allocated now included (rename looked their producers up a
// stage before), so a dependant never waits on, nor confirms behind, the
// entry's next occupant.
//
// The reference is the model's rsAlloc, rsFree and dependency cells, which
// log each cycle's allocations in order and its frees (Core::wakeLog:
// ralloc, rfree). test/ooe/rs_tb.cpp drives this module from them and
// compares, after each edge, the registered grants, the valid bits and
// every valid row's dependency bits and line selects. Every row it
// allocates also names every entry freed in its cycle, which the model's
// rows never do: the mask must clear them (without it, an assertion here
// stops the run).
//
// hcol_cq02h is a flag per column, set from the edge a row naming the entry
// is written until the entry is freed: a superset of the entries any row
// waits on, so ooe_confirm can tell a miss that may start a hop from one
// with no dependant, with one AND a column.
//
// Local clock gating (OA's responses OI-58, OI-61; V-75): each class's
// state is clocked on an allocation in it, a free in it, or a free of a
// column one of its rows names (kept as the class's column flags, whose OR
// is hcol_cq02h), each led from this module's own flops:
//   - an allocation by the flop of rename's Rename 2 valid per port
//     (req_l, L2), exact;
//   - a free by confirmation by a lead flop per entry (cf_en, L3), set when
//     the entry may confirm next cycle: its row empty after this edge
//     (every producer left in it freed now, the free input as data), and
//     then, for a producer, final at the next edge: its full-latency line
//     rises at it (ooe_wake's wtl, line 3), it is final, or a completion
//     arrives for it (an L1 hit or a restart raises it by event: the
//     completion channel's valid, flopped, cva, with the payload's RS
//     indices as they arrive, and a lead so set held a cycle more for a
//     restart, cvb); for an entry writing nothing (its prod bit, taken at
//     allocation), issued after the next edge (ooe_wake's issued and
//     ooe_sched's grant). A superset only by a late cancel and a hit's
//     held cycle;
//   - a free by squash by the flop of the registered squash's lead (sq_en),
//     both classes, and a free by the squash's decode by its own lead
//     (sqd_en, below).
//
// The squash's decode (top piece (g); OA 631, OA 632): each entry keeps its
// ROB entry, {slot, index}, from rename's per-port tag ({slot, rank among
// the slot's lanes this group}) and the slot's allocation base, one-hot,
// from its ooe_rob_w (alo; OA 633 (A): no adder on either side of the
// port's flop), written with its row. A mispredict's squash arrives as
// each slot's mask of squashed ROB indices (sqm, ooe_rob_w's sqmo),
// captured on that slot's squash register enable (sq_e, a cycle ahead) into
// sqmr; the next cycle every valid entry whose ROB index the mask takes is
// freed (sqd), clocked by sqe_en and sqd_en, its own flops. The model's
// rule (a valid entry of the slot with its index in the squash range is
// what the squash frees) is exact over every kernel (CCV_OOE_SQC).
// rs_tb drives it from the model's ROB log, and checks the decoded frees
// against the model's and sqf_o_cq02h, ooe_wake's squash frees (the decoded
// ones and the others' sqf_cq01h), registered with their lead sqf_l_cq01h.
// Each entry's timer kind and latency class (ooe_wake's, OA re:OI-104) are
// written with its row and clocked with its class. The outputs' grant
// register is clocked on the request leads; the valid copy with its class. The reset is flopped (RST-1).
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`include "ooe_conf.svh"
`define CCV_CLK ooe_core_clk
`define CCV_RST rst_r01h
module ooe_rs #(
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
  localparam int LD = $clog2(D),
  localparam int DP = 1 << LD,           // a slot's mask row, padded to a power of two
  localparam int LR = (A > 1) ? $clog2(A) : 1,   // a port's rank among its slot's allocations
  localparam int TW = LSA + LR,          // a port's tag from rename: {slot, rank}
  localparam int TG = LSA + LD,          // a ROB entry: {slot, index}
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

  // The reset, flopped before any use (RST-1).
  logic rst_r01h;
  always_ff @(posedge ooe_core_clk) begin
    rst_r01h <= ooe_rst_r00h;
  end

  `CCV_ASSERT_KNOWN(req_known, req_cq01h)
  `CCV_ASSERT_KNOWN(sqf_known, sqf_cq01h)
  `CCV_ASSERT_KNOWN(msd_known, msd_cq01h)
  `CCV_ASSERT_KNOWN(cfin_known, cfin_cq01h)
  `CCV_ASSERT_KNOWN(req_l_known, req_l_cq00h)
  `CCV_ASSERT_KNOWN(sq_l_known, sq_l_cq00h)
  `CCV_ASSERT_KNOWN(sq_e_known, sq_e_cq00h)

  // A free count saturating at A, as a thermometer: bit k set when the count
  // exceeds k. Two counts add as an AND-OR, with no carry chain.
  function automatic logic [A-1:0] tadd(input logic [A-1:0] a, input logic [A-1:0] b);
    logic [A-1:0] c;
    for (int k = 0; k < A; k++) begin
      c[k] = a[k] || b[k];
      for (int i = 0; i < k; i++) c[k] = c[k] || (a[i] && b[k - 1 - i]);
    end
    tadd = c;
  endfunction

  // Each entry's free count below it, within its class [lo, lo + M): an
  // inclusive prefix by a Kogge-Stone tree, log2(M) levels of tadd, then
  // shifted by one entry. Kogge-Stone, not Sklansky: each node feeds two
  // of the next level, where a Sklansky node feeds 2^l, and the fanout
  // past 4 counts as depth (RA-33; OI, ooe_rs 32.3 NGD at L1).
  function automatic logic [N*A-1:0] below(input logic [N-1:0] av);
    logic [N*A-1:0] pf, nx, bl;
    int             lo, m, pos, src;
    pf = '0;
    for (int e = 0; e < N; e++) pf[e * A] = av[e];
    for (int l = 0; (1 << l) < N; l++) begin
      nx = pf;
      for (int e = 0; e < N; e++) begin
        lo  = (e < NR) ? 0 : NR;
        m   = (e < NR) ? NR : N - NR;
        pos = e - lo;
        src = pos - (1 << l);
        if (src >= 0 && (1 << l) < m)
          nx[e * A +: A] = tadd(pf[(lo + src) * A +: A], pf[e * A +: A]);
      end
      pf = nx;
    end
    bl = '0;
    for (int e = 0; e < N; e++)
      if (e != 0 && e != NR) bl[e * A +: A] = pf[(e - 1) * A +: A];
    below = bl;
  endfunction

  // below() at twice the width (OA 657): each entry's free count below it
  // in its class, saturating at 2A, for the split pick.
  function automatic logic [2*A-1:0] tadd2(input logic [2*A-1:0] a, input logic [2*A-1:0] b);
    logic [2*A-1:0] c;
    for (int k = 0; k < 2 * A; k++) begin
      c[k] = a[k] || b[k];
      for (int i = 0; i < k; i++) c[k] = c[k] || (a[i] && b[k - 1 - i]);
    end
    tadd2 = c;
  endfunction
  function automatic logic [N*2*A-1:0] below2(input logic [N-1:0] av);
    logic [N*2*A-1:0] pf, nx, bl;
    int               lo, m, pos, src;
    pf = '0;
    for (int e = 0; e < N; e++) pf[e * 2 * A] = av[e];
    for (int l = 0; (1 << l) < N; l++) begin
      nx = pf;
      for (int e = 0; e < N; e++) begin
        lo  = (e < NR) ? 0 : NR;
        m   = (e < NR) ? NR : N - NR;
        pos = e - lo;
        src = pos - (1 << l);
        if (src >= 0 && (1 << l) < m)
          nx[e * 2 * A +: 2 * A] = tadd2(pf[(lo + src) * 2 * A +: 2 * A], pf[e * 2 * A +: 2 * A]);
      end
      pf = nx;
    end
    bl = '0;
    for (int e = 0; e < N; e++)
      if (e != 0 && e != NR) bl[e * 2 * A +: 2 * A] = pf[(e - 1) * 2 * A +: 2 * A];
    below2 = bl;
  endfunction

  // The split pick's next state (OA 657), from the valid bits now (vl) and
  // at the last edge (vp): {psm, gsm}, as the registers below describe.
  function automatic logic [(P+1)*(A+1)*N-1:0] pick_nx(input logic [N-1:0] vl, input logic [N-1:0] vp);
    logic [N*2*A-1:0]     bf;
    logic [N*A-1:0]       bg;
    logic [P*(A+1)*N-1:0] gsm;
    logic [(A+1)*N-1:0]   psm;
    logic                 feq, gm, av;
    bf  = below2(~vl);
    bg  = below(~(vl | vp));
    gsm = '0;
    psm = '0;
    for (int e = 0; e < N; e++)
      for (int m = 0; m < A + 1; m++) begin
        // not taken by the last edge's grants: those were free at both
        // edges, with fewer than m such below
        av = !vl[e] && !(m > 0 && !vp[e] && !bg[e * A + (m > 0 ? m - 1 : 0)]);
        for (int r = 0; r < A; r++) begin
          feq = 1'b0;
          for (int j = 0; j < m + 1; j++) begin
            // min(m, G) == j, and F == r + j
            if (j < m) gm = (j == 0) ? !bg[e * A] : (bg[e * A + j - 1] && !bg[e * A + j]);
            else       gm = (m == 0) ? 1'b1 : bg[e * A + m - 1];
            feq = feq || (gm && ((r + j == 0) ? !bf[e * 2 * A]
                                              : (bf[e * 2 * A + r + j - 1] && !bf[e * 2 * A + r + j])));
          end
          gsm[((((e < NR) ? 0 : A) + r) * (A + 1) + m) * N + e] = av && feq;
        end
        // the class's slots: F - min(m, G) < A, from the thermometers
        // directly rather than the A equalities
        feq = 1'b0;
        for (int j = 0; j < m + 1; j++) begin
          if (j < m) gm = (j == 0) ? !bg[e * A] : (bg[e * A + j - 1] && !bg[e * A + j]);
          else       gm = (m == 0) ? 1'b1 : bg[e * A + m - 1];
          feq = feq || (gm && !bf[e * 2 * A + A + j - 1]);
        end
        psm[m * N + e] = av && feq;
      end
    pick_nx = {psm, gsm};
  endfunction

  // Port p's grant, one-hot over the entries: in its class, free, with as
  // many free below it as the port's number within the class.
  function automatic logic [P*N-1:0] grants(input logic [N-1:0] vl, input logic [P-1:0] req);
    logic [N-1:0]   av;
    logic [N*A-1:0] bl;
    logic [P*N-1:0] g;
    logic           k_ok;
    // Read through the pick register (OA 650): an entry freed in a cycle
    // is allocatable from the cycle after next.
    for (int e = 0; e < N; e++) av[e] = !vl[e];
    bl = below(av);
    for (int p = 0; p < P; p++)
      for (int e = 0; e < N; e++) begin
        // Exactly p % A free below: the thermometer is set to p % A and no further.
        k_ok = (p % A == 0 || bl[e * A + ((p % A == 0) ? 0 : p % A - 1)]) && !bl[e * A + p % A];
        g[p * N + e] = req[p] && av[e] && ((p < A) == (e < NR)) && k_ok;
      end
    grants = g;
  endfunction

  // The entries some port's grant would take, asked for or not: a free
  // entry with fewer than A free below it in its class, the OR over the
  // class's A ports of grants(vl, all), written as one comparison so the
  // row clears (ga1-ga3) read the prefix's top bit, not four port terms.
  function automatic logic [N-1:0] slots(input logic [N-1:0] vl);
    logic [N*A-1:0] bl;
    bl = below(~vl);
    for (int e = 0; e < N; e++) slots[e] = !vl[e] && !bl[e * A + A - 1];
  endfunction

  // Each port's row as it is written: its bits for entries already in the
  // RS, and for each port it names, that port's grant, one-hot over the
  // entries, with the line select it gave; likewise each port of the group
  // ahead it names (prv_dep), through the last edge's grant. An entry is in
  // one port's grant at most, so each cell takes its select through a
  // one-hot AND-OR, and a row's own code only where kept (keep: valid and
  // not the group ahead's, so neither grant's entry). Computed once per
  // port, then written into whichever entry the port takes.
  function automatic logic [3*P*N-1:0] rows_of(input logic [P*N-1:0] g, input logic [P*N-1:0] rd,
                                               input logic [2*P*N-1:0] rc, input logic [P*P-1:0] gd,
                                               input logic [2*P*P-1:0] gc, input logic [P*N-1:0] lg,
                                               input logic [P*P-1:0] vd, input logic [2*P*P-1:0] vc,
                                               input logic [N-1:0] keep);
    logic [P*N-1:0]   d;
    logic [2*P*N-1:0] cd;
    logic [2*P-1:0]   td, tc0, tc1;   // each cell's terms, one per port it names: OR-reduced, a tree not a chain
    for (int p = 0; p < P; p++)
      for (int j = 0; j < N; j++) begin
        for (int q = 0; q < P; q++) begin
          td[q]      = q != p && gd[p * P + q] && g[q * N + j];
          td[P + q]  = vd[p * P + q] && lg[q * N + j];
          tc0[q]     = td[q] & gc[(p * P + q) * 2];
          tc1[q]     = td[q] & gc[(p * P + q) * 2 + 1];
          tc0[P + q] = td[P + q] & vc[(p * P + q) * 2];
          tc1[P + q] = td[P + q] & vc[(p * P + q) * 2 + 1];
        end
        d[p * N + j]            = rd[p * N + j] | (|td);
        cd[(p * N + j) * 2]     = (rc[(p * N + j) * 2] & keep[j]) | (|tc0);
        cd[(p * N + j) * 2 + 1] = (rc[(p * N + j) * 2 + 1] & keep[j]) | (|tc1);
      end
    rows_of = {cd, d};
  endfunction

  (* keep *) logic [N-1:0] valid_cq02h;  // the valid bits, for allocation and the rows
  // The registered pick (OA 650; rs_free_lag 1, OI-45 reversed): each
  // port's slot (pk) and the class's slots the row clears read (ps1-ps3,
  // three copies, (* keep *), one per row group), formed from this edge's
  // valid bits and this cycle's grants. An entry freed in a cycle is
  // allocatable from the cycle after next (free+2), and allocation's grant
  // broadcast to the 3N-bit row write starts at a register. g1-g3 are pk's
  // grants, one per row group, (* keep *): g1 the dep rows, g2 and g3 the
  // code rows' halves, and g the rest (hit, prod, the column flags).
  // The split pick (OA 657): for each port and each count m (0 to A) of
  // its class's grants at the last edge, the slot it takes (gsm), and for
  // each m the class's slots (psm), all formed from registered state with
  // no request term: this edge's valid bits and the last edge's (vp). The
  // allocate cycle takes m from the last edge's request (lgv), an A-wide
  // one-hot, and muxes; the request then only ANDs.
  logic [P*(A+1)*N-1:0] gsm_cq02h;
  logic [(A+1)*N-1:0]   psm_cq02h;
  logic [N-1:0]         vp_cq02h;     // the valid bits at the last edge's start
  logic [P*N-1:0]       pk_cq02h;     // each port's slot, muxed (pk's old name)
  logic rcu_en_cq01h, miu_en_cq01h;    // the classes' enables (below)
  (* keep *) logic [N-1:0] ps1_cq02h, ps2_cq02h, ps3_cq02h;   // three muxes of psm, one per row group
  (* keep *) logic [P*N-1:0] g1_cq02h, g2_cq02h, g3_cq02h;
  (* keep *) logic [N-1:0] prod_cq02h;   // payload: read only while its entry is valid
  // The prod bits' copy for ooe_sched (NGD-7: the register starts paths
  // inside deeper than the output's budget allows).
  (* keep *) logic [N-1:0] prod_oc_cq02h;
  assign prod_o_cq02h = prod_oc_cq02h;
  // Each entry's timer kind and latency class, {class, kind}, written with
  // its row at allocation (OA, re:OI-104) for ooe_wake's timers, which read
  // them at a grant; payload, read only while the entry is valid. Read
  // here only by its own next state, so the outputs come from it directly.
  logic [5*N-1:0] kc_cq02h;
  always_comb
    for (int i = 0; i < N; i++) begin
      kind_o_cq02h[i * 2 +: 2] = kc_cq02h[i * 5 +: 2];
      cls_o_cq02h[i * 3 +: 3]  = kc_cq02h[i * 5 + 2 +: 3];
    end
  logic [N-1:0]     cf_en_cq03h;          // the confirmation leads' flops
  logic [NC-1:0]    cva_cq01h;            // the completion channel's valid, flopped: its payload is here
  logic             cvb_cq02h;            // a payload arrived at the last edge
  logic             sq_en_cq01h;          // the registered squash's lead's flop
  logic             sqe_en_cq01h;         // the squash register's lead's flop: sqm arrives now
  logic             sqd_en_cq02h;         // and the next: the decode reads the mask
  logic             sqdr_en_cq02h;        // and the next: its register frees (OA 633 (A))
  logic [N-1:0]     sqdn_cq02h;           // the entries the squash's decode finds
  (* keep *) logic [N-1:0] sqd_cq02h;     // the same, registered: the entries the squash frees
  (* keep *) logic [N-1:0] sqdo_cq02h;    // its twin for valid_out (NGD-7), each (* keep *)
  logic [N-1:0]     hr_cq02h, hm_cq02h;   // the column flags, from RCU rows and MIU rows
  logic [P*N-1:0]   g_cq02h;
  logic [P*N-1:0]   gs_cq02h;   // each port's slot: the entry it takes if it asks (g, less the request)
  logic [P-1:0]     gv_cq02h;
  logic [P*W-1:0]   gi_cq02h;
  logic [P*N-1:0]   d_cq02h;
  logic [2*P*N-1:0] cd_cq02h;
  logic [P*N-1:0]   dz_cq02h;    // the rows' named terms alone, no row bits: the free enters named's root
  logic [2*P*N-1:0] cdz_cq02h;
  // -- Confirmation, here (OI-45, OI-50 and its co-grant arm, OI-133; V-65) ----
  // This module's issued register: set at a grant (select's, issued from
  // the next edge), cleared by its own replays and frees, so it is
  // ooe_wake's issued flags (FISS) every cycle. The cancel's level rule and
  // confirmation are ooe_confirm's, run here on this register and the
  // matrix, with wake's held misses and final bits as data. A row's
  // emptiness is a register of its own (emp, set from the row's next
  // value): reducing the 45-bit row in front of confirmation put the
  // matrix flops 18.3 NGD from the next state, over the 12 the dep output
  // holds them to (NGD-7). Confirmed entries are freed, and so are the
  // ones the registered squash frees.
  // The last edge's grant (ng), confirmation's co-grant term (OI-133): an
  // entry and a producer it waits on, both granted at that edge, mean the
  // producer was cancelled and granted again as the entry was granted on
  // the ready bit its first issue woke; the entry returns.
  logic [N-1:0] iss_cq02h, ng_cq02h, emp_cq02h, gone_cq02h, rep_cq02h, conf_cq02h, free_cq02h;
  (* keep *) logic [N-NR-1:0] emx_cq02h;   // the MIU rows' emptiness, inverted: emp_o's copy
  always_comb begin
    gone_cq02h = ~iss_cq02h | msd_cq01h;
    for (int i = 0; i < N; i++) begin
      rep_cq02h[i]  = iss_cq02h[i] && (|(dep_cq02h[i * N +: N] & gone_cq02h) ||
                                       (ng_cq02h[i] && |(dep_cq02h[i * N +: N] & ng_cq02h)));
      conf_cq02h[i] = ooe_conf(iss_cq02h[i], emp_cq02h[i], cfin_cq01h[i], prod_cq02h[i]);
    end
  end
  assign free_cq02h = conf_cq02h | sqf_cq01h | sqd_cq02h;
  logic [N-1:0] iss_nx_cq02h;
  assign iss_nx_cq02h = (iss_cq02h & ~rep_cq02h & ~free_cq02h) | gnt_cq01h;
  // Outside any gate, within the module's allowance: a grant has no lead
  // here (select's grant register is ooe_sched's), nor has a replay.
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      iss_cq02h <= '0;
      ng_cq02h  <= '0;
    end else begin
      iss_cq02h <= iss_nx_cq02h;
      ng_cq02h  <= gnt_cq01h;
    end
  end
  // The last edge's grant, one-hot, registered beside the grant itself
  // (lg_cq02h and its union lga_cq02h): the group ahead's entries, which
  // prv_dep names by port (rename knew them only by port), and whose old
  // occupants' names a row may still hold (ooe_prodmap writes an entry's
  // names an edge after its grant). Kept apart from gnt_idx_cq03h, which
  // leaves as an output (NGD-7), and needing no decode. Clocked as the
  // grant is, with any request and the edge after to clear.
  logic [P*N-1:0] lg_cq02h;
  (* keep *) logic [P-1:0] lgv_cq02h;    // its ports: gnt_v_cq03h's copy for this module (NGD-7)
  logic [N-1:0]   lga_cq02h, ga_cq02h;
  always_comb begin
    ga_cq02h = '0;
    for (int q = 0; q < P; q++) ga_cq02h = ga_cq02h | g_cq02h[q * N +: N];
  end
  // A row bit counts only on an entry valid now, not freed now and not the
  // group ahead's: rename's lookup ran a stage earlier, on names that may
  // since have left their entries (ooe_rename, slice 2).
  logic [N-1:0] rmask_cq02h;
  logic [N-1:0] hcq_cq02h, hc_cq02h, hh_cq02h;   // C9's hit-confirm hold (below)
  logic [N-1:0] clr_cq02h;                       // the columns cleared at this edge: the frees and the held
  logic [1:0]   hhv_cq02h;                       // some entry held (hh) that a class's state reads: its enable's term, a flop each
  logic [1:0]   lhv_cq02h;                       // some entry late-held (L1, lf): the same
  localparam logic [N-1:0] RCLS = {{(N - NR){1'b0}}, {NR{1'b1}}};   // the RCU class's entries
  logic [N-1:0] lf_cq02h;                        // this cycle's frees that are not confirmations (L1)
  assign rmask_cq02h = valid_cq02h & ~(conf_cq02h & ~hc_cq02h | sqf_cq01h | sqd_cq02h) & ~lga_cq02h;
  always_comb begin
    // A row names a port of its group only when that port asks
    // (grp_named_req), so the rows take the slots, gs, and the request
    // stays off their paths; g is gs where its port asks.
`ifdef CCV_CHECK_RS
    // rs_tb's control free1: the pick from this edge's valid bits alone, so
    // an entry freed in the last cycle is taken at free+1 (free2 fires).
    gs_cq02h = ctl_free1 ? grants(valid_cq02h, {P{1'b1}}) : pk_cq02h;
`else
    gs_cq02h = pk_cq02h;
`endif
    for (int p = 0; p < P; p++) begin
      g_cq02h[p * N +: N]  = gs_cq02h[p * N +: N] & {N{req_cq01h[p]}};
      g1_cq02h[p * N +: N] = gs_cq02h[p * N +: N] & {N{req_cq01h[p]}};
      g2_cq02h[p * N +: N] = gs_cq02h[p * N +: N] & {N{req_cq01h[p]}};
      g3_cq02h[p * N +: N] = gs_cq02h[p * N +: N] & {N{req_cq01h[p]}};
    end
    {cd_cq02h, d_cq02h} = rows_of(gs_cq02h, row_dep_cq01h & {P{rmask_cq02h}}, row_code_cq01h, grp_dep_cq01h,
                                  grp_code_cq01h, lg_cq02h, prv_dep_cq01h, prv_code_cq01h,
                                  valid_cq02h & ~lga_cq02h);
    {cdz_cq02h, dz_cq02h} = rows_of(gs_cq02h, '0, row_code_cq01h, grp_dep_cq01h,
                                    grp_code_cq01h, lg_cq02h, prv_dep_cq01h, prv_code_cq01h,
                                    valid_cq02h & ~lga_cq02h);
    for (int p = 0; p < P; p++) begin
      gv_cq02h[p]           = |g_cq02h[p * N +: N];
      // g is one-hot, so each index bit is an OR over the entries with that
      // bit set: a tree, not a priority chain over N (OA 657).
      gi_cq02h[p * W +: W] = '0;
      for (int e = 0; e < N; e++) gi_cq02h[p * W +: W] = gi_cq02h[p * W +: W] | ({W{g_cq02h[p * N + e]}} & W'(e));
    end
  end

  // The outputs leave from registers of their own (OA's stage-boundary map,
  // item 3; TI-20): the grant, registered at the edge it is made, and a
  // copy of the valid bits, so that the valid bits allocation reads serve
  // no output. The grant register is clocked on the request leads and one
  // edge more to clear; the valid copy with its class.
  (* keep *) logic [N-1:0] valid_o_cq02h;
  logic [P-1:0] req_en_cq01h;            // the request leads' flops
  // The valid bits are clocked when they change: every port that asks is
  // granted, so they become the request leads' flops (exact, from this
  // module's own flops); a steady stream of grants on the same ports
  // clocks nothing. The indices, payload read through them, with any
  // request.
  logic         gnt_en_cq01h, gnt_v_en_cq03h;
  assign gnt_en_cq01h   = req_en_cq01h != '0;
  assign gnt_v_en_cq03h = req_en_cq01h != gnt_v_cq03h;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h)      gnt_v_cq03h <= '0;
    else if (gnt_v_en_cq03h) gnt_v_cq03h <= gv_cq02h;
  end
  always_ff @(posedge ooe_core_clk) begin
    if (gnt_en_cq01h) gnt_idx_cq03h <= gi_cq02h;   // payload, read through gnt_v
  end
  // Its enable as gnt_v's, from its own copy lgv (equal to gnt_v: the same
  // data and enable), so it reads no stage past its own.
  logic lg_en_cq02h;
  assign lg_en_cq02h = gnt_en_cq01h || req_en_cq01h != lgv_cq02h;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      lg_cq02h  <= '0;
      lgv_cq02h <= '0;
      lga_cq02h <= '0;
    end else if (lg_en_cq02h) begin
      lg_cq02h  <= g_cq02h;
      lgv_cq02h <= req_cq01h;
      lga_cq02h <= ga_cq02h;
    end
  end
  assign valid_out_cq02h = valid_o_cq02h & ~sqdo_cq02h;
  // lgv is gnt_v's copy: lg's enable reads it in gnt_v's place.
  `CCV_ASSERT(lgv_copy, lgv_cq02h == gnt_v_cq03h)

  // The pick registers (OA 650, split by OA 657). The last edge's grants
  // were its class's first m candidates not freed the cycle before (the
  // pick a cycle earlier excluded those frees), so among this edge's free
  // entries an entry e is taken if it was free at both edges (nf) with
  // fewer than m such below it (G). Of the rest, port r takes the one with
  // r below it: F - min(m, G) = r, F the free count below e. F saturates
  // at 2A, G at A. Clocked when their terms move: an edge after either
  // class's enable, or two (vp follows valid by one), pk_en, one flop.
  logic vl_en_cq02h, pk_en_cq02h;
  // Led by the class enables, flops. vl_en resets clear: vp and valid both
  // reset to none, so the first edge after reset has nothing to copy (CG-3:
  // set, it clocked vp and the pick once more in idle, on 0% and 50%).
  logic [P*(A+1)*N-1:0]  gsm_nx_cq02h;
  logic [(A+1)*N-1:0]    psm_nx_cq02h;
  assign {psm_nx_cq02h, gsm_nx_cq02h} = pick_nx(valid_cq02h, vp_cq02h);
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      vl_en_cq02h <= 1'b0;
      pk_en_cq02h <= 1'b1;
      gsm_cq02h   <= '0;
      psm_cq02h   <= '0;
      vp_cq02h    <= '0;
    end else begin
      vl_en_cq02h <= rcu_en_cq01h || miu_en_cq01h;
      pk_en_cq02h <= rcu_en_cq01h || miu_en_cq01h || vl_en_cq02h;
      if (vl_en_cq02h) vp_cq02h <= valid_cq02h;
      if (pk_en_cq02h) begin
        gsm_cq02h <= gsm_nx_cq02h;
        psm_cq02h <= psm_nx_cq02h;
      end
    end
  end
  // The allocate cycle: each class's last grant count m, one-hot, from the
  // last edge's request (lgv; a class's requests are its low ports), then
  // each port's slot and the slots, muxed.
  logic [2*(A+1)-1:0] mo_cq02h;
  always_comb begin
    for (int c = 0; c < 2; c++)
      for (int m = 0; m < A + 1; m++)
        mo_cq02h[c * (A + 1) + m] = (m == 0 || lgv_cq02h[c * A + m - 1]) && (m == A || !lgv_cq02h[c * A + m]);
`ifdef CCV_CHECK_RS
    if (ctl_rank) mo_cq02h = {2{(A + 1)'(1)}};
`endif
    pk_cq02h  = '0;
    ps1_cq02h = '0;
    ps2_cq02h = '0;
    ps3_cq02h = '0;
    for (int p = 0; p < P; p++)
      for (int m = 0; m < A + 1; m++)
        pk_cq02h[p * N +: N] = pk_cq02h[p * N +: N] |
                               (gsm_cq02h[(p * (A + 1) + m) * N +: N] & {N{mo_cq02h[(p < A ? 0 : A + 1) + m]}});
    for (int e = 0; e < N; e++)
      for (int m = 0; m < A + 1; m++) begin
        ps1_cq02h[e] = ps1_cq02h[e] | (psm_cq02h[m * N + e] & mo_cq02h[(e < NR ? 0 : A + 1) + m]);
        ps2_cq02h[e] = ps2_cq02h[e] | (psm_cq02h[m * N + e] & mo_cq02h[(e < NR ? 0 : A + 1) + m]);
        ps3_cq02h[e] = ps3_cq02h[e] | (psm_cq02h[m * N + e] & mo_cq02h[(e < NR ? 0 : A + 1) + m]);
      end
  end
  // A class's requests are its low ports (rename allocates in order), so m
  // is their count.
  `CCV_ASSERT(req_low, (lgv_cq02h[A-1:0] & (lgv_cq02h[A-1:0] + A'(1))) == '0 &&
                       (lgv_cq02h[P-1:A] & (lgv_cq02h[P-1:A] + A'(1))) == '0)
`ifdef CCV_CHECK_RS
  // No entry is allocated before free+2 (OA 650): none valid at the last
  // edge's start or granted then (rs_tb control free1).
  logic [N-1:0] vpv_cq02h;
  always_ff @(posedge ooe_core_clk) vpv_cq02h <= rst_r01h ? '0 : valid_cq02h;
  `CCV_ASSERT(free2, (ga_cq02h & (vpv_cq02h | lga_cq02h)) == '0)
  // The split pick is the combinational one on the same state (OA 657): the
  // last edge's valid bits and grants, wherever it is read: a requesting
  // port's slot, and the slots when any port asks (rs_tb control rank).
  logic [P*N-1:0] rqm_cq01h;
  always_comb for (int p = 0; p < P; p++) rqm_cq01h[p * N +: N] = {N{req_cq01h[p]}};
  `CCV_ASSERT(pick_split, ctl_free1 || req_cq01h == '0 ||
                          ((pk_cq02h & rqm_cq01h) == (grants(vpv_cq02h | lga_cq02h, {P{1'b1}}) & rqm_cq01h) &&
                           ps1_cq02h == slots(vpv_cq02h | lga_cq02h)))
`endif

  // Rename checks the RS for room first, so every port that asks is granted.
  `CCV_ASSERT(alloc_granted, (req_cq01h & ~gv_cq02h) == '0)
  // A free names a valid entry.
  `CCV_ASSERT(free_valid, (free_cq02h & ~valid_cq02h) == '0)
  // What ooe_wake and ooe_sched report, and a completion's payload, name
  // only entries valid here (their benches drive them so; the assembled
  // block holds them to it).
  logic [N-1:0] cpv_cq02h;
  always_comb begin
    cpv_cq02h = '0;
    for (int k = 0; k < NC; k++)
      if (cva_cq01h[k]) cpv_cq02h[cmpl_idx_cq00h[k * W +: W]] = 1'b1;
  end
  `CCV_ASSERT(wake_names_valid, ((gnt_cq01h | fin_cq00h | wtl3_cq00h | cpv_cq02h | msd_cq01h) & ~valid_cq02h) == '0)
  // A valid row's emptiness register is its row's (payload elsewhere).
  logic [N-1:0] emp_ok_cq02h;
  always_comb
    for (int i = 0; i < N; i++) emp_ok_cq02h[i] = !valid_cq02h[i] || emp_cq02h[i] == (dep_cq02h[i * N +: N] == '0);
  `CCV_ASSERT(row_empty_kept, emp_ok_cq02h == '1)
  // A squash frees valid entries, none of them confirming now.
  `CCV_ASSERT(squash_free_valid, (sqf_cq01h & ~valid_cq02h) == '0)
  // Every request and every free was led.
  `CCV_ASSERT(req_led, (req_cq01h & ~req_en_cq01h) == '0)
  // A row names a port of its own group only when that port asks (rename's
  // group dependencies are its allocating uops'): the rows read gs.
  logic [P-1:0] gnr_bad_cq01h;
  always_comb
    for (int p = 0; p < P; p++) gnr_bad_cq01h[p] = req_cq01h[p] && (grp_dep_cq01h[p * P +: P] & ~req_cq01h) != '0;
  `CCV_ASSERT(grp_named_req, gnr_bad_cq01h == '0)
  `CCV_ASSERT(free_led, sq_en_cq01h || sqdr_en_cq02h || (free_cq02h & ~cf_en_cq03h) == '0)
  // The decode frees only in the cycle its lead clocks.
  `CCV_ASSERT(squash_decode_led, sqdr_en_cq02h || sqd_cq02h == '0)

  // The next state. An entry a port takes gets the port's row; every other
  // row keeps its bits, less the columns freed this cycle, and its line
  // selects where its bits were set (a select is read only there, and
  // taking the bit from its flop keeps the free off the select's write). Per class, a
  // column is flagged from the edge a row of the class naming it is written
  // until the entry is freed, unless a row written at that same edge names
  // its next occupant; a set bit in a class's row is always flagged there.
  logic [N-1:0]     valid_nx_cq02h, prod_nx_cq01h, emp_nx_cq02h;
  logic [5*N-1:0]   kc_nx_cq01h;
  logic             emp_g_cq02h;
  logic [P-1:0]     emp_new_cq02h;
  logic [N*N-1:0]   dep_nx_cq02h;
  logic [2*N*N-1:0] code_nx_cq02h;
  logic [N-1:0]     hr_nx_cq02h, hm_nx_cq02h, named_r_cq02h, named_m_cq02h;
  logic [2*N*N-1:0] dep2_cq02h;    // each cell's bit, twice, as the line selects lie
  logic             hit_cq02h, ga1_cq02h, ga2_cq02h, ga3_cq02h;
  logic [N-1:0]     sl1_cq02h, sl2_cq02h, sl3_cq02h;   // the pick's slots (ps1-ps3): the row clears
`ifdef CCV_CHECK_RS
  assign sl1_cq02h = ctl_free1 ? slots(valid_cq02h) : ps1_cq02h;
  assign sl2_cq02h = ctl_free1 ? slots(valid_cq02h) : ps2_cq02h;
  assign sl3_cq02h = ctl_free1 ? slots(valid_cq02h) : ps3_cq02h;
`else
  assign sl1_cq02h = ps1_cq02h;
  assign sl2_cq02h = ps2_cq02h;
  assign sl3_cq02h = ps3_cq02h;
`endif
  logic [A-1:0]     nt_r_cq01h, nt_m_cq01h, ny_r_cq02h, ny_m_cq02h;
  always_comb begin
    for (int c = 0; c < N * N; c++) dep2_cq02h[c * 2 +: 2] = {2{dep_cq02h[c]}};
    named_r_cq02h = '0;
    named_m_cq02h = '0;
    for (int i = 0; i < N; i++) begin
      // One-hot AND-OR (an entry is granted to one port at most): the kept
      // row where no port takes it, else the taking port's row; each group
      // of the row through its own grant copy. The kept row clears on a
      // slot (ga1-ga3, from gs1-gs3), asked for or not: a slot is a free
      // entry, whose row only the column leads read, so the request
      // reaches the row only through the taking port's grant.
      hit_cq02h = 1'b0;
      ga1_cq02h = 1'b0; ga2_cq02h = 1'b0; ga3_cq02h = 1'b0;
      for (int p = 0; p < P; p++) hit_cq02h = hit_cq02h | g_cq02h[p * N + i];
      ga1_cq02h = sl1_cq02h[i];
      ga2_cq02h = sl2_cq02h[i];
      ga3_cq02h = sl3_cq02h[i];
      dep_nx_cq02h[i * N +: N]           = dep_cq02h[i * N +: N] & ~clr_cq02h & {N{!ga1_cq02h}};
      code_nx_cq02h[i * 2 * N +: N]      = code_cq02h[i * 2 * N +: N] & dep2_cq02h[i * 2 * N +: N] & {N{!ga2_cq02h}};
      code_nx_cq02h[i * 2 * N + N +: N]  = code_cq02h[i * 2 * N + N +: N] & dep2_cq02h[i * 2 * N + N +: N] & {N{!ga3_cq02h}};
      for (int p = 0; p < P; p++) begin
        dep_nx_cq02h[i * N +: N]          = dep_nx_cq02h[i * N +: N] | (d_cq02h[p * N +: N] & {N{g1_cq02h[p * N + i]}});
        code_nx_cq02h[i * 2 * N +: N]     = code_nx_cq02h[i * 2 * N +: N] | (cd_cq02h[p * 2 * N +: N] & {N{g2_cq02h[p * N + i]}});
        code_nx_cq02h[i * 2 * N + N +: N] = code_nx_cq02h[i * 2 * N + N +: N] | (cd_cq02h[p * 2 * N + N +: N] & {N{g3_cq02h[p * N + i]}});
      end
      valid_nx_cq02h[i] = hit_cq02h || (valid_cq02h[i] && !free_cq02h[i]);
      // Its prod bit, from its port; cleared with its valid bit (read only
      // while valid), so it shares its class's enable.
      prod_nx_cq01h[i]  = prod_cq02h[i] && !free_cq02h[i];
      // Its kind and class likewise, cleared with it: the class's enable
      // clocks them, never one of the entry's own.
      kc_nx_cq01h[i * 5 +: 5] = kc_cq02h[i * 5 +: 5] & {5{!free_cq02h[i]}};
      for (int p = 0; p < P; p++)
        if (g_cq02h[p * N + i]) begin
          prod_nx_cq01h[i] = row_prod_cq01h[p];
          kc_nx_cq01h[i * 5 +: 5] = {acls_cq01h[p * 3 +: 3], akind_cq01h[p * 2 +: 2]};
        end
    end
    // Each column's flag from the ports that write a row naming it: an
    // OR-reduce over the class's ports, a tree not a chain.
    for (int j = 0; j < N; j++) begin
      // The free enters at the root: a port's row names column j through
      // its own input (masked, rmask) or through a grant it names (dz, the
      // row less its input), so (rmask & X) | Y, X free of the free.
      // A port writes a row when it asks: every request is granted
      // (alloc_granted), so its request stands for its grant's OR (gv),
      // and the column flags wait on no grant but the rows' own (dz).
      for (int p = 0; p < A; p++) begin
        nt_r_cq01h[p] = req_cq01h[p] & row_dep_cq01h[p * N + j];
        nt_m_cq01h[p] = req_cq01h[A + p] & row_dep_cq01h[(A + p) * N + j];
        ny_r_cq02h[p] = req_cq01h[p] & dz_cq02h[p * N + j];
        ny_m_cq02h[p] = req_cq01h[A + p] & dz_cq02h[(A + p) * N + j];
      end
      named_r_cq02h[j] = (rmask_cq02h[j] & (|nt_r_cq01h)) | (|ny_r_cq02h);
      named_m_cq02h[j] = (rmask_cq02h[j] & (|nt_m_cq01h)) | (|ny_m_cq02h);
    end
    // Emptiness in parallel with the rows: a kept row's from its flops less
    // the frees; a new one's from its port's inputs, before any grant (a
    // row naming a port of its group names a granted entry: every port that
    // asks is granted), then steered with the row.
    for (int p = 0; p < P; p++)
      emp_new_cq02h[p] = (row_dep_cq01h[p * N +: N] & rmask_cq02h) == '0 &&
                   (grp_dep_cq01h[p * P +: P] & req_cq01h & ~(P'(1) << p)) == '0 &&
                   (prv_dep_cq01h[p * P +: P] & lgv_cq02h) == '0;
    for (int i = 0; i < N; i++) begin
      // An entry is granted to one port at most: its new row's flag through
      // a one-hot select, not an override in port order (NGD-7: dep).
      emp_g_cq02h = 1'b0;
      for (int p = 0; p < P; p++) emp_g_cq02h = emp_g_cq02h | (g_cq02h[p * N + i] & emp_new_cq02h[p]);
      emp_nx_cq02h[i] = ga_cq02h[i] ? emp_g_cq02h : (dep_cq02h[i * N +: N] & ~clr_cq02h) == '0;
    end
    hr_nx_cq02h = (hr_cq02h & ~clr_cq02h) | named_r_cq02h;
    hm_nx_cq02h = (hm_cq02h & ~clr_cq02h) | named_m_cq02h;
  end
  assign hcol_cq02h = hr_cq02h | hm_cq02h;

  // -- Leads -------------------------------------------------------------------
  // Each entry's confirmation lead (see the header). Its row is empty
  // after this edge exactly when every producer left in it is freed now;
  // then a producer confirms once final, which it is at the next edge if
  // its full-latency line rises at it (wtl3), it is already, or a
  // completion for it arrives now (cmn: an L1 hit), or arrived at the last
  // edge (a restart: the lead it set, held a cycle by cvb); and an entry
  // writing nothing confirms once issued. An entry freed now, or free,
  // needs none.
  logic [N-1:0] cmn_cq01h, cf_d_cq02h;
  always_comb begin
    cmn_cq01h = '0;
    for (int k = 0; k < NC; k++)
      for (int i = 0; i < N; i++)
        if (cva_cq01h[k] && cmpl_idx_cq00h[k * W +: W] == W'(i)) cmn_cq01h[i] = 1'b1;
    for (int i = 0; i < N; i++)
      cf_d_cq02h[i] = valid_cq02h[i] && !free_cq02h[i] && (dep_cq02h[i * N +: N] & ~clr_cq02h) == '0 &&
                (prod_cq02h[i] ? wtl3_cq00h[i] || fin_cq00h[i] || cmn_cq01h[i] || (cf_en_cq03h[i] && cvb_cq02h)
                               : iss_cq02h[i] || gnt_cq01h[i]);
  end
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      req_en_cq01h <= '0;
      cf_en_cq03h  <= '0;
      cva_cq01h    <= '0;
      cvb_cq02h    <= 1'b0;
      sq_en_cq01h  <= 1'b0;
    end else begin
      req_en_cq01h <= req_l_cq00h;
      cf_en_cq03h  <= cf_d_cq02h;
      cva_cq01h    <= cmpl_l_cq00h;
      cvb_cq02h    <= cva_cq01h != '0;
      sq_en_cq01h  <= sq_l_cq00h;
    end
  end

  // C9 (OA rev 372; the model's cmpl_split 8): a confirmation an L1 hit
  // makes, in its cycle or the next (hc: the hit's bypass from the raw
  // completion, cmn, and its register, hq), frees its entry but stays off
  // rename's row mask, and the entry stays held from allocation (hh) and
  // rename's room through the next cycle. A row written at the free's edge
  // may name it (the mask cannot see it): its column is cleared at the
  // next, the hold's, as a free's is (clr; the class enables take hh on a
  // column their flags name: on hhv, any entry held, one flop of the same
  // term, as hh & hr would put the enable over CG-2's 8).
  assign hc_cq02h = cmn_cq01h | hcq_cq02h;
  assign clr_cq02h = free_cq02h | hh_cq02h;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      hcq_cq02h <= '0;
      hh_cq02h <= '0;
      hhv_cq02h <= '0;
    end else begin
      hcq_cq02h <= cmn_cq01h;
      hh_cq02h <= conf_cq02h & hc_cq02h;
      // By class (CG-3): its own entries, the columns its flags name, or
      // any, when the class allocates at this edge (a row written at the
      // free's edge may name the held column, and its flag is not set yet).
      hhv_cq02h[0] <= (conf_cq02h & hc_cq02h & (RCLS | hr_cq02h)) != '0
                      || (|req_en_cq01h[A-1:0] && (conf_cq02h & hc_cq02h) != '0);
      hhv_cq02h[1] <= (conf_cq02h & hc_cq02h & (~RCLS | hm_cq02h)) != '0
                      || (|req_en_cq01h[P-1:A] && (conf_cq02h & hc_cq02h) != '0);
    end
  end

  // -- Payload and issue (RA-39 (c); OOE microarchitecture, Payload read) ---
  // Each port's slot and lead are staged at its allocation, on its
  // request lead, and written into the entry at the next edge through the
  // last edge's grant (lg), one entry's flops at a time: both enables are
  // this module's own flops (CG-5). The payload arrives a cycle after its
  // request (OA-643 (A)), already in the stage's frame, and is written by
  // the same grant at the same edge. The entry is first read the cycle
  // after its first grant registers, which is no sooner than that write
  // (pay_landed). The free leaves them as they are: payload, read only
  // through a grant of a valid entry.
  logic [P*LW-1:0] lst_cq02h;
  logic [P*K-1:0]  hst_cq02h;
  // Each port's ROB entry, one-hot: its slot's base rotated by its rank (a
  // mux of A rotations, wiring each), so no adder before the flop. tg
  // leaves rename's stage register (arrival 0.0, its required).
  logic [P*TS-1:0] tst_cq02h;
  logic [P*TS-1:0] tgi_cq01h;
  always_comb
    for (int p = 0; p < P; p++) begin
      logic [LSA-1:0] sl;
      logic [D-1:0]   b, e;
      sl = tg_cq01h[p * TW + LR +: LSA];
      b  = alo_cq01h[sl * D +: D];
      e  = b;
      for (int k = 1; k < A; k++)
        if (tg_cq01h[p * TW +: LR] == LR'(k))
          for (int j = 0; j < D; j++) e[j] = b[(j - k + D) % D];
      tgi_cq01h[p * TS +: TS] = {sl, e};
    end
  // After the flop: the binary entry the store keeps (its write alone),
  // and the port's decode, the one-hot against its slot's mask row.
  function automatic logic [LD-1:0] enc(input logic [D-1:0] oh);
    enc = '0;
    for (int j = 0; j < D; j++) enc = enc | (oh[j] ? LD'(j) : '0);
  endfunction
  logic [SA*D-1:0] sqmr_cq02h;   // the squash's mask register (below)
  logic [P*TG-1:0] tgx_cq02h;
  logic [P-1:0]    tk_cq02h;
  always_comb
    for (int p = 0; p < P; p++) begin
      logic [LSA-1:0] sl;
      logic [D-1:0]   row;
      sl = tst_cq02h[p * TS + D +: LSA];
      tgx_cq02h[p * TG +: TG] = {sl, enc(tst_cq02h[p * TS +: D])};
      row = '0;
      for (int q = 0; q < SA; q++)
        if (sl == LSA'(q)) row = sqmr_cq02h[q * D +: D];
      tk_cq02h[p] = |(row & tst_cq02h[p * TS +: D]);
    end
  always_ff @(posedge ooe_core_clk)
    for (int p = 0; p < P; p++)
      if (req_en_cq01h[p]) begin
        lst_cq02h[p * LW +: LW] <= lead_cq01h[p * LW +: LW];
        hst_cq02h[p * K +: K]   <= home_cq01h[p * K +: K];
        tst_cq02h[p * TS +: TS] <= tgi_cq01h[p * TS +: TS];
      end
  // The payload's own flopped reset (RST-1): rst_r01h's loads are the
  // module's widest net, on its worst path.
  (* keep *) logic p_rst_r01h;
  always_ff @(posedge ooe_core_clk) p_rst_r01h <= ooe_rst_r00h;
  // The last edge's grant again, for the write alone (NGD-7: lg's own
  // loads are the rows' path), clocked as lg is.
  (* keep *) logic [P*N-1:0] lgp_cq02h;
  always_ff @(posedge ooe_core_clk) begin
    if (p_rst_r01h)         lgp_cq02h <= '0;
    else if (lg_en_cq02h) lgp_cq02h <= g_cq02h;
  end
  logic [N-1:0] pw_en_cq02h;
  always_comb begin
    pw_en_cq02h = '0;
    for (int q = 0; q < P; q++) pw_en_cq02h = pw_en_cq02h | lgp_cq02h[q * N +: N];
  end
  logic [N*PW-1:0] pd_cq02h;
  logic [N*LW-1:0] ld_cq02h;
  logic [N*K-1:0]  hd_cq02h;
  logic [N*TG-1:0] td_cq02h;
  always_comb
    for (int i = 0; i < N; i++) begin
      pd_cq02h[i * PW +: PW] = '0;
      ld_cq02h[i * LW +: LW] = '0;
      hd_cq02h[i * K +: K]   = '0;
      td_cq02h[i * TG +: TG] = '0;
      for (int p = 0; p < P; p++)
        if (lgp_cq02h[p * N + i]) begin
          pd_cq02h[i * PW +: PW] = pd_cq02h[i * PW +: PW] | pay_cq02h[p * PW +: PW];
          ld_cq02h[i * LW +: LW] = ld_cq02h[i * LW +: LW] | lst_cq02h[p * LW +: LW];
          hd_cq02h[i * K +: K]   = hd_cq02h[i * K +: K] | hst_cq02h[p * K +: K];
          td_cq02h[i * TG +: TG] = td_cq02h[i * TG +: TG] | tgx_cq02h[p * TG +: TG];
        end
      // ooe_ent_t's rob tag is the entry's ROB entry, {slot, index}, which
      // rename does not know (it names the slot and rank, tg): written
      // here from the store's own (piece (a), OA 642).
      if (PT != 0) pd_cq02h[i * PW + PW - TG +: TG] = td_cq02h[i * TG +: TG];
    end
  // Each entry's ROB entry, written with its payload; payload, read only
  // while the entry is valid.
  logic [N*TG-1:0] tq_cq02h;
  always_ff @(posedge ooe_core_clk)
    for (int i = 0; i < N; i++)
      if (pw_en_cq02h[i]) begin
        pq_cq02h[i * PW +: PW] <= pd_cq02h[i * PW +: PW];
        lq_cq02h[i * LW +: LW] <= ld_cq02h[i * LW +: LW];
        hq_cq02h[i * K +: K]   <= hd_cq02h[i * K +: K];
        tq_cq02h[i * TG +: TG] <= td_cq02h[i * TG +: TG];
      end

  // -- The squash's decode (piece (g), OA 631/632) -----------------------------
  // The squash's register, a cycle behind ooe_rob_w's (sqm_o, clocked on
  // its lead rd_e there), clocked on that lead's flop, so it holds every
  // ROB entry the squash takes in the cycle after ooe_rob_w's. A valid
  // entry whose ROB entry it holds is freed: its tag from its store, or,
  // allocated at the last edge, from its port's stage (the store's write,
  // td, at this edge), as the payload's.
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      sqe_en_cq01h  <= 1'b0;
      sqd_en_cq02h  <= 1'b0;
      sqdr_en_cq02h <= 1'b0;
    end else begin
      sqe_en_cq01h  <= sq_e_cq00h != '0;
      sqd_en_cq02h  <= sqe_en_cq01h;
      sqdr_en_cq02h <= sqd_en_cq02h;
    end
  end
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h)          sqmr_cq02h <= '0;
    else if (sqe_en_cq01h) sqmr_cq02h <= sqm_cq01h;
  end
  function automatic logic taken(input logic [SA*D-1:0] m, input logic [TG-1:0] t);
    logic [DP-1:0] row;
    row = '0;
    for (int s = 0; s < SA; s++)
      if (t[LD +: LSA] == LSA'(s)) row[D-1:0] = m[s * D +: D];
    taken = row[t[LD-1:0]];
  endfunction
  // An entry written at the last edge takes its port's decode (tk).
  logic [N-1:0] tkd_cq02h;
  always_comb
    for (int i = 0; i < N; i++) begin
      tkd_cq02h[i] = 1'b0;
      for (int p = 0; p < P; p++) tkd_cq02h[i] = tkd_cq02h[i] | (lgp_cq02h[p * N + i] & tk_cq02h[p]);
    end
  always_comb
    for (int i = 0; i < N; i++)
      sqdn_cq02h[i] = valid_cq02h[i] && (pw_en_cq02h[i] ? tkd_cq02h[i] : taken(sqmr_cq02h, tq_cq02h[i * TG +: TG]));
  // The decode, registered (OA 633 (A)): its free is the next cycle's, so
  // the decode's depth never meets the free path's. An entry another free
  // takes in the decode's cycle is left out, since it may be allocated
  // again at the next. sqdo is the outputs' copy: in the free's cycle the
  // scheduler must not see the entry valid (squash_no_grant below).
  // Written at the decode (sqd_en) and cleared at the edge after only when
  // it holds an entry (CG-3: a clear of a zero register toggles nothing).
  logic sqdw_en_cq02h;
  assign sqdw_en_cq02h = sqd_en_cq02h | sqdr_en_cq02h & (|sqd_cq02h);
  // sqc: the classes the register's frees reach, registered with it (CG-2:
  // decoded at the free, the class enables were 8.3 deep). A class is
  // reached through its own entries or a column its flags name; a flag
  // set at the decode's edge comes only from an allocation of that class,
  // so its allocating then reaches it too. Nonzero only beside a nonzero
  // sqd, so the free's edge clears it with sqd.
  logic [N-1:0] sqn_cq02h;
  logic [1:0]   sqc_cq02h;
  assign sqn_cq02h = sqdn_cq02h & ~(conf_cq02h | sqf_cq01h) & {N{sqd_en_cq02h}};
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      sqd_cq02h  <= '0;
      sqdo_cq02h <= '0;
      sqc_cq02h  <= '0;
    end else if (sqdw_en_cq02h) begin
      sqd_cq02h  <= sqn_cq02h;
      sqdo_cq02h <= sqn_cq02h;
      sqc_cq02h[0] <= (sqn_cq02h & (RCLS | hr_cq02h)) != '0 || (|req_en_cq01h[A-1:0] && sqn_cq02h != '0);
      sqc_cq02h[1] <= (sqn_cq02h & (~RCLS | hm_cq02h)) != '0 || (|req_en_cq01h[P-1:A] && sqn_cq02h != '0);
    end
  end
  `CCV_ASSERT(squash_class_led, sqdr_en_cq02h || sqc_cq02h == '0)
  // No grant lands on an entry the decode finds (OA 633 (A)): select skips
  // an entry its squash takes, so the issue register never names one.
  `CCV_ASSERT(squash_no_grant, !sqd_en_cq02h || (gnt_cq01h & sqdn_cq02h) == '0)
  // ooe_wake's: every entry a squash freed, registered on the frees' leads
  // (sq_en's and the decode's, the cycle before, as one flop, sqfl) and
  // cleared at the edge after (sqfc).
  (* keep *) logic sqfl_cq01h;
  // sq_e two edges on, for sqfl: the decode's free is its register's, a
  // cycle after sqd_en.
  logic sqea_cq00h, sqeb_cq00h;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      sqea_cq00h <= 1'b0;
      sqeb_cq00h <= 1'b0;
    end else begin
      sqea_cq00h <= sq_e_cq00h != '0;
      sqeb_cq00h <= sqea_cq00h;
    end
  end
  logic            sqfc_cq02h;
  (* keep *) logic [N-1:0] sqfo_cq02h;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      sqfl_cq01h <= 1'b0;
      sqfc_cq02h <= 1'b0;
    end else begin
      sqfl_cq01h <= sq_l_cq00h | sqeb_cq00h;
      sqfc_cq02h <= sqfl_cq01h;
    end
  end
  logic sqfo_en_cq02h;
  assign sqfo_en_cq02h = sqfl_cq01h | sqfc_cq02h;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h)           sqfo_cq02h <= '0;
    else if (sqfo_en_cq02h) sqfo_cq02h <= (sqf_cq01h | sqd_cq02h) & {N{sqfl_cq01h}};
  end
  assign sqf_o_cq02h = sqfo_cq02h;
  assign sqf_l_cq01h = sqfl_cq01h;
  // The read (OA's rev 343, (A)) is ooe_rcupl's and ooe_mempl's, through
  // ooe_rsread beside their registers (OA 435 (2)(3)); these are the
  // entries it reads. Its issue register's lead (the grant register's,
  // flopped), for the checks below.
  logic iss_en_cq02h;
  always_ff @(posedge ooe_core_clk) begin
    if (p_rst_r01h) iss_en_cq02h <= 1'b0;
    else          iss_en_cq02h <= gnt_l_cq01h;
  end
  // A grant the issue register takes never reads an entry whose payload
  // has not landed, a cycle after its allocation (the design's timing:
  // select reads an entry no sooner than the edge after its allocation,
  // ooe_sched's request register; trio_tb holds it, rs_tb's control
  // first-cycle-issue breaks it).
  `CCV_ASSERT(pay_landed, !iss_en_cq02h || (gnt_cq01h & lga_cq02h) == '0)
  // A granted entry has one slot, and no two grants share one (V-60).
  logic slot_ok_cq02h;
  always_comb begin
    logic [K-1:0] seen;
    slot_ok_cq02h = 1'b1;
    seen = '0;
    for (int e = 0; e < N; e++)
      if (gnt_cq01h[e]) begin
        if (!$onehot(hq_cq02h[e * K +: K]) || (seen & hq_cq02h[e * K +: K]) != '0) slot_ok_cq02h = 1'b0;
        seen = seen | hq_cq02h[e * K +: K];
      end
  end
  `CCV_ASSERT(slot_onehot, !iss_en_cq02h || slot_ok_cq02h)

  // Local clock gating (docs/rtl-coding-style.md). A class's state, its
  // valid bits, rows, line selects, prod bits and column flags, changes
  // only on an allocation in the class, a free in it, or a free of a column
  // its flags name, and is clocked on those leads alone. An idle RS clocks
  // none of it.
  logic [N-1:0] fl_cq01h;                    // a free may come: led by confirmation, or a squash
  assign fl_cq01h = cf_en_cq03h | {N{sq_en_cq01h}};
  // The squash's decode frees in sqd_en's own cycle, both classes, and
  // any column a row names.
  // The squash register's frees reach a class through its own entries or
  // the columns its flags name (sqc, registered with it above; CG-3: both
  // classes on every one, MIU's state changed on 74% of its enabled cycles).
  assign rcu_en_cq01h = |req_en_cq01h[A-1:0] || |fl_cq01h[NR-1:0] || |(fl_cq01h & hr_cq02h) || hhv_cq02h[0] || lhv_cq02h[0] || sqc_cq02h[0];
  assign miu_en_cq01h = |req_en_cq01h[P-1:A] || |fl_cq01h[N-1:NR] || |(fl_cq01h & hm_cq02h) || hhv_cq02h[1] || lhv_cq02h[1] || sqc_cq02h[1];

  always_ff @(posedge ooe_core_clk) begin
    // The reset state: every entry free, no column with a dependant. The
    // rows and line selects are payload.
    if (rst_r01h) begin
      valid_cq02h   <= '0;
      valid_o_cq02h <= '0;
      hr_cq02h      <= '0;
      hm_cq02h      <= '0;
    end else begin
      if (rcu_en_cq01h) begin
        valid_cq02h[NR-1:0]   <= valid_nx_cq02h[NR-1:0];
        valid_o_cq02h[NR-1:0] <= valid_nx_cq02h[NR-1:0];
        hr_cq02h              <= hr_nx_cq02h;
      end
      if (miu_en_cq01h) begin
        valid_cq02h[N-1:NR]   <= valid_nx_cq02h[N-1:NR];
        valid_o_cq02h[N-1:NR] <= valid_nx_cq02h[N-1:NR];
        hm_cq02h              <= hm_nx_cq02h;
      end
    end
  end
  always_ff @(posedge ooe_core_clk) begin
    if (rcu_en_cq01h) begin
      dep_cq02h[NR*N-1:0]    <= dep_nx_cq02h[NR*N-1:0];
      code_cq02h[2*NR*N-1:0] <= code_nx_cq02h[2*NR*N-1:0];
      prod_cq02h[NR-1:0]     <= prod_nx_cq01h[NR-1:0];
      prod_oc_cq02h[NR-1:0]  <= prod_nx_cq01h[NR-1:0];
      emp_cq02h[NR-1:0]      <= emp_nx_cq02h[NR-1:0];
      kc_cq02h[5*NR-1:0]     <= kc_nx_cq01h[5*NR-1:0];
    end
    if (miu_en_cq01h) begin
      dep_cq02h[N*N-1:NR*N]    <= dep_nx_cq02h[N*N-1:NR*N];
      code_cq02h[2*N*N-1:2*NR*N] <= code_nx_cq02h[2*N*N-1:2*NR*N];
      prod_cq02h[N-1:NR]     <= prod_nx_cq01h[N-1:NR];
      prod_oc_cq02h[N-1:NR]  <= prod_nx_cq01h[N-1:NR];
      emp_cq02h[N-1:NR]      <= emp_nx_cq02h[N-1:NR];
      emx_cq02h              <= ~emp_nx_cq02h[N-1:NR];
      kc_cq02h[5*N-1:5*NR]   <= kc_nx_cq01h[5*N-1:5*NR];
    end
  end

  // -- ooe_sched's select terms (piece (b)) -------------------------------
  // A row's payload is written at the edge after its valid rises (pw_en),
  // and the row is eligible two edges after that: from the third cycle
  // after its allocation's, the model's eligible_at (rename's stages, 3).
  // An entry's el clears the edge after it leaves, before its next valid.
  // wr2 and el under enables of their own (CG-2): wr2v is |wr2, a flop, so
  // neither enable reduces two N-wide vectors in series.
  logic [N-1:0] wr2_cq02h, el_cq02h;
  logic         wr2v_cq02h, wr2_en_cq02h, el_en_cq02h;
  assign wr2_en_cq02h = (|pw_en_cq02h) | wr2v_cq02h;
  assign el_en_cq02h  = wr2v_cq02h | (|(el_cq02h & ~valid_o_cq02h));
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      wr2_cq02h  <= '0;
      wr2v_cq02h <= 1'b0;
    end else if (wr2_en_cq02h) begin
      wr2_cq02h  <= pw_en_cq02h;
      wr2v_cq02h <= |pw_en_cq02h;
    end
  end
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      el_cq02h <= '0;
    end else if (el_en_cq02h) begin
      el_cq02h <= (el_cq02h | wr2_cq02h) & valid_o_cq02h;
    end
  end
  assign vel_o_cq02h = valid_out_cq02h & el_cq02h;
  // The MIU rows' emptiness, a copy for the output (inverted, so synthesis
  // keeps it apart from emp, whose paths are the confirmation's).
  assign emp_o_cq02h = {~emx_cq02h, {NR{1'b1}}};
  `CCV_ASSERT(emp_copy, ((~emx_cq02h ^ emp_cq02h[N-1:NR]) & valid_cq02h[N-1:NR]) == '0)   // on valid rows: neither has a reset
  // Each entry's ROB slot: the payload's tag where it carries one (PT),
  // else the squash's store.
  for (genvar i = 0; i < N; i++) begin : g_slot
    if (PT != 0) begin : g_pt
      assign slot_o_cq02h[i * LSA +: LSA] = pq_cq02h[i * PW + PW - TG + LD +: LSA];
    end else begin : g_tq
      // The output's own copy of the store's slot (NGD-7: tq_cq02h also
      // starts the squash decode, 14.4 NGD past the output's 12), held
      // inverted so synthesis keeps it apart from tq_cq02h.
      (* keep *) logic [LSA-1:0] tso_n_cq02h;
      always_ff @(posedge ooe_core_clk)
        if (pw_en_cq02h[i]) tso_n_cq02h <= ~td_cq02h[i * TG + LD +: LSA];
      assign slot_o_cq02h[i * LSA +: LSA] = ~tso_n_cq02h;
    end
  end
  assign alloc_o_cq01h = |req_en_cq01h;

  // -- Rename's RS credits (TI-19; OA-644 (A)) ---------------------------
  // ce_oc is issued & empty, a register of its own (the issued and empty
  // registers' paths stay off the outputs' budget), set from their next
  // values every cycle: empty's next value is its register's whenever its
  // class's enable is off on an issued entry (no allocation, free or column
  // clear in the class; emp_exact), so it needs no enable here. With
  // prod_oc it gives cn and cy, which rename completes with ooe_wake's fin
  // through ooe_conf, the function this module's own confirmation calls.
  // Outside any gate, as issued is, within the module's allowance.
  // An entry allocated in the cycle is not issued in it (ce_alloc_apart),
  // so ce_oc takes the held row's empty term alone, off the allocation's
  // grant and group rows.
  logic [N-1:0] ce_oc_cq02h, emo_nx_cq02h;
  always_comb
    for (int i = 0; i < N; i++) emo_nx_cq02h[i] = (dep_cq02h[i * N +: N] & ~clr_cq02h) == '0;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) ce_oc_cq02h <= '0;
    else          ce_oc_cq02h <= iss_nx_cq02h & emo_nx_cq02h;
  end
  `CCV_ASSERT(ce_alloc_apart, (iss_nx_cq02h & ga_cq02h) == '0)
  assign cn_o_cq02h = ce_oc_cq02h & ~prod_oc_cq02h;
  assign cy_o_cq02h = ce_oc_cq02h & prod_oc_cq02h;
  `CCV_ASSERT(ce_exact, ce_oc_cq02h == (iss_cq02h & emp_cq02h))
  logic [N-1:0] cnf_chk_cq02h;   // rename's form of the confirmation, for the assertion
  always_comb
    for (int i = 0; i < N; i++)
      cnf_chk_cq02h[i] = ooe_conf(cn_o_cq02h[i] | cy_o_cq02h[i], 1'b1, cfin_cq01h[i], cy_o_cq02h[i]);
  `CCV_ASSERT(prompt_is_conf, cnf_chk_cq02h == conf_cq02h)
  // Each class's frees past the prompt count (OA-645 L1): the frees that
  // are not confirmations (lf), and the confirmations past F, which rename
  // did not count, as pcnt(free) - min(pcnt(conf), F) is. Counted in two
  // registered stages, each group's two counts (GL, GC entries), then their
  // sum, so rename takes a late free two edges after it. An lf entry is
  // held from allocation through the cycle between (tk_nx, lhv); a
  // confirmation past F is released on time, which only under-counts
  // rename's room. Stage 1 is clocked on a confirmation's or a squash's
  // lead and an edge after to clear, stage 2 on stage 1's nonzero.
  function automatic int unsigned pcnt(input logic [N-1:0] v, input int lo, input int hi);
    int unsigned n;
    n = 0;
    for (int i = lo; i < hi; i++) n = n + 32'(v[i]);
    pcnt = n;
  endfunction
  localparam int unsigned F = 4;          // TI-19's cap (rename's F)
  // The late frees count in groups of 4 entries (sqf's path into stage 1
  // within its stage), the confirmations in groups of 8 (stage 2's sum).
  localparam int GL = 4, GC = 8;
  localparam int LCW = $clog2(GL + 1), CW = $clog2(GC + 1);
  localparam int LGR = (NR + GL - 1) / GL, LGM = (N - NR + GL - 1) / GL;   // late groups, RCU [0, NR) and MIU [NR, N)
  localparam int GR = (NR + GC - 1) / GC, GM = (N - NR + GC - 1) / GC;   // confirmation groups
  logic [LGR*LCW-1:0] plr_nx_cq02h, plr_cq02h;
  logic [LGM*LCW-1:0] plm_nx_cq02h, plm_cq02h;
  logic [GR*CW-1:0] pcr_nx_cq02h, pcr_cq02h;
  logic [GM*CW-1:0] pcm_nx_cq02h, pcm_cq02h;
  logic            psv_cq02h, ps_en_cq02h, lt_en_cq02h;
  assign lf_cq02h = free_cq02h & ~conf_cq02h;
  always_comb begin
    for (int g = 0; g < LGR; g++)
      plr_nx_cq02h[g * LCW +: LCW] = LCW'(pcnt(lf_cq02h, g * GL, (g * GL + GL < NR) ? g * GL + GL : NR));
    for (int g = 0; g < LGM; g++)
      plm_nx_cq02h[g * LCW +: LCW] = LCW'(pcnt(lf_cq02h, NR + g * GL, (NR + g * GL + GL < N) ? NR + g * GL + GL : N));
    for (int g = 0; g < GR; g++)
      pcr_nx_cq02h[g * CW +: CW] = CW'(pcnt(conf_cq02h, g * GC, (g * GC + GC < NR) ? g * GC + GC : NR));
    for (int g = 0; g < GM; g++)
      pcm_nx_cq02h[g * CW +: CW] = CW'(pcnt(conf_cq02h, NR + g * GC, (NR + g * GC + GC < N) ? NR + g * GC + GC : N));
  end
  assign ps_en_cq02h = (|ce_oc_cq02h) | sq_en_cq01h | sqdr_en_cq02h | psv_cq02h;
  `CCV_ASSERT(late_led, ps_en_cq02h || (lf_cq02h == '0 && conf_cq02h == '0))
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      plr_cq02h <= '0; pcr_cq02h <= '0; plm_cq02h <= '0; pcm_cq02h <= '0;
      psv_cq02h <= 1'b0;
      lhv_cq02h <= '0;
    end else if (ps_en_cq02h) begin
      plr_cq02h <= plr_nx_cq02h; pcr_cq02h <= pcr_nx_cq02h;
      plm_cq02h <= plm_nx_cq02h; pcm_cq02h <= pcm_nx_cq02h;
      psv_cq02h <= (lf_cq02h | conf_cq02h) != '0;
      lhv_cq02h[0] <= (lf_cq02h & (RCLS | hr_cq02h)) != '0 || (|req_en_cq01h[A-1:0] && lf_cq02h != '0);
      lhv_cq02h[1] <= (lf_cq02h & (~RCLS | hm_cq02h)) != '0 || (|req_en_cq01h[P-1:A] && lf_cq02h != '0);
    end
  end
  logic [LRF-1:0] flr_nx_cq02h;
  logic [LMF-1:0] flm_nx_cq02h;
  // Stage 2's sums as balanced trees of narrow adds, not a 32-bit chain.
  function automatic logic [7:0] tsum(input logic [16*8-1:0] v);
    logic [16*8-1:0] a;
    a = v;
    for (int w = 16; w > 1; w = w / 2)
      for (int i = 0; i < w / 2; i++) a[i * 8 +: 8] = a[2 * i * 8 +: 8] + a[(2 * i + 1) * 8 +: 8];
    tsum = a[7:0];
  endfunction
  function automatic logic [16*8-1:0] spread(input logic [63:0] v, input int n, input int w);
    spread = '0;
    for (int i = 0; i < 16; i++)
      if (i < n) for (int b = 0; b < 4; b++) if (b < w) spread[i * 8 + b] = v[i * w + b];
  endfunction
  // late + max(conf - F, 0) as (conf > F) ? (late + conf) - F : late: the
  // three sums side by side, then one constant subtract and a select.
  always_comb begin
    logic [7:0] ar, cr, tr, am, cm, tm;
    ar = tsum(spread(64'(plr_cq02h), LGR, LCW));
    cr = tsum(spread(64'(pcr_cq02h), GR, CW));
    tr = tsum(spread(64'(plr_cq02h), LGR, LCW) | (spread(64'(pcr_cq02h), GR, CW) << (LGR * 8)));
    am = tsum(spread(64'(plm_cq02h), LGM, LCW));
    cm = tsum(spread(64'(pcm_cq02h), GM, CW));
    tm = tsum(spread(64'(plm_cq02h), LGM, LCW) | (spread(64'(pcm_cq02h), GM, CW) << (LGM * 8)));
    flr_nx_cq02h = LRF'((cr > 8'(F)) ? tr - 8'(F) : ar);
    flm_nx_cq02h = LMF'((cm > 8'(F)) ? tm - 8'(F) : am);
  end
  assign lt_en_cq02h = psv_cq02h | (|flr_o_cq02h) | (|flm_o_cq02h);
  `CCV_ASSERT(late_sum_led, lt_en_cq02h || (flr_nx_cq02h == '0 && flm_nx_cq02h == '0))
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      flr_o_cq02h <= '0;
      flm_o_cq02h <= '0;
    end else if (lt_en_cq02h) begin
      flr_o_cq02h <= flr_nx_cq02h;
      flm_o_cq02h <= flm_nx_cq02h;
    end
  end
  // The counters' lead: an entry freed in the next cycle is valid now or
  // allocated by this cycle's request; one freed late in the next was
  // freed now, so is valid now; one counted two edges on (L1) was freed
  // in the last cycle (lhv), and a confirmation past F with it (psv).
  assign rsf_l_cq02h = (|valid_o_cq02h) | (|req_en_cq01h) | psv_cq02h;
  // Checked against the true need an edge on (OA-644 (4)): a free, or a
  // late count, where the lead was low.
  `CCV_ASSERT_T(rsf_lead, `CCV_PAST(rsf_l_cq02h) || (free_cq02h == '0 && flr_o_cq02h == '0 && flm_o_cq02h == '0))

endmodule
`undef CCV_CLK
`undef CCV_RST
