//===-- rcu_mig.sv - RCU migration: pairing, demotion and restore engines -===//
//
// Spec: docs/design-snapshots/rcu-arch-migration.md (live: CCV RCU
//       Architecture, Migration tab: Pairing, Demotion engine, Restore
//       engine, Kill, Flops and checks); docs/design-snapshots/
//       rcu-arch-partition.md (rcu_mig's rows).
//
// Migration moves one warp's 16 GPR rows and its predicate row (row 16)
// between RCU and PCA, a 1,024-bit row a message. It owns no PRF port: a
// demotion reads GPR rows on R2 in A+1 of a cycle whose R op does not read
// R2, and the predicate row on D0-D3; a restore writes GPR rows on RW in
// A+2 of a cycle whose R op writes no GPR, and the predicate row on
// PG0-PG3.
//
// Local stages: cr00h a channel's valid on the wire (A-2 for the R slot);
// cr01h the payload lands, the R slot's lead valid (A-1); cr02h A, the
// decision cycle; cr03h A+1, the read; cr04h A+2, the write / payload.
//
// Port boundary (no logic in a parent between children, CLAUDE.md): every
// request this module makes of a shared port comes from its own flops. The
// R2 and RW ports' select between the R op and migration is the bank
// slices' (rcu_bank_slice takes this module's request beside the R op's):
//   R2: r2v_cr01h, a lead from dm_busy (the slices' select flops load it);
//       r2row_cr02h, the next row's map entry; the slices select it in A
//       unless the R op reads R2 (rr2, from its class), when this
//       module also holds back (dm_want's ~r2_busy term).
//   RW: rwv_cr02h, the lead of a possible GPR restore write (flops only);
//       rwsel_cr03h, the decision (rs_v_a1, not row 16); rwrow_cr03h, its
//       row (loaded in A); rwdat_cr04h, the row's data in the write cycle.
//   D0-D3 (rcu_pred's demotion reads) and PG0-PG3 (four of rcu_pred's merge
//       write ports, m and mm all ones, no merge) are migration's alone.
// Row data is lane-major, lane l (or predicate p) at [32l+31:32l], as the
// model packs it (sim/rcu/rcu_block.cpp) and the slices' R2 read returns.
//
// Pairing (A-45): a map and a command pair by (warp, direction), in either
// order, in queues of CCV_TIER1_WARPS entries. Each lands in its payload
// cycle into the entry the flopped free one-hot names, under the flopped
// valid. The picks (the lowest map entry with a matching command, per
// direction) are flopped; a launch clears both entries and returns both
// credits, one per channel a cycle, from a pending count that a kill's
// drops add to (RI-6 (a)).
//
// Demotion: the stall-safe sender pattern (Migration tab): dm_want from
// this module's flops and the slot-8 decode, dm_v_q written every cycle
// with D = dm_want & ~stall (the stall flopped first, so at most one row
// follows it: RI-22 (7)), and every state change enabled by dm_v_q a
// cycle on. Wake leads by CCV_WAKE_LAT. Rows 0..16 in order, read live.
//
// Restore: a FIFO of CCV_CREDIT_DEPTH rows, landed at the tail. A restore
// launches only for the warp at the head; each row is decided in A,
// written in A+2, popped and its credit set at A+2's edge (TI-13: a credit
// means written). Row 16 closes the transfer. A dead row (a killed warp's)
// pops without a write, one a cycle, never beside a write's pop (RI-6 (c)).
//
// Kill: kill_valid in K-1, the mask in K, both flopped; from K+1 the
// killed warps' pairing entries drop (credits returned), a demotion stops
// at a row boundary, a restore stops and its FIFO rows go dead. quiet
// feeds rcu_kill's ack-ready.
//
// The reference is the RCU model's migration (sim/rcu/rcu_core.cpp,
// migrate(), kill(), killQuiet()); test/rcu/mig_tb.cpp holds this module to
// a value model of the Migration tab, cycle by cycle.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK rcu_core_clk
`define CCV_RST rst_r01h
module rcu_mig #(
  parameter int CD = ccv_params_pkg::CCV_CREDIT_DEPTH,    // rcu_pca_mig's credits (a unit or bench may set it)
  parameter bit KQ_CR = 1'b1,   // quiet waits on the pairing credits (RA 183 (10)); 0 only in mig_tb's control build
  parameter bit LATE_DROP = 1'b1,   // RA 185 (2): drop a killed warp's late map or command; 0 only in mig_tb's control build
  parameter bit KQ_DM = 1'b1,   // RA 185 (3): a killed demotion's credits hold the ack; 0 only in mig_tb's control build
  parameter bit BUSY_DC = 1'b1,   // RA 202 (1): busy while a demotion credit is out; 0 only in mig_tb's control build
  parameter bit DIR1_DROP = 1'b1,   // RA 198: drop a killed warp's restore command whenever it lands; 0 only in mig_tb's control build
  localparam int Q = ccv_params_pkg::CCV_TIER1_WARPS,     // pairing entries, 4
  localparam int F = ccv_params_pkg::CCV_CREDIT_DEPTH,    // restore FIFO, 4
  localparam int NG = ccv_params_pkg::CCV_GPRS,           // GPR rows, 16
  localparam int NP = ccv_params_pkg::CCV_PREDS,          // predicates, 4
  localparam int NR = NG + 1,                             // rows a migration, 17
  localparam int WW = ccv_params_pkg::CCV_W_WARP_ID,      // 5
  localparam int NWP = ccv_params_pkg::CCV_TIER1_WARPS + ccv_params_pkg::CCV_PARKED_WARPS, // 32
  localparam int WMR = ccv_params_pkg::CCV_W_MIG_ROW,     // 5
  localparam int WR = ccv_prov_pkg::CCV_P_W_PHYS_REG,     // 8
  localparam int WP = ccv_prov_pkg::CCV_P_W_PHYS_PRED,    // 6
  localparam int WD = ccv_params_pkg::CCV_W_DATA,         // 1024
  localparam int WL = ccv_params_pkg::CCV_WAKE_LAT       // 4
) (
  input  logic               rcu_core_clk,
  input  logic               rst_n,
  // ccv_ooe_rcu_map: valid on the wire, then the payload (gpr_pos and
  // gpr_width dropped: OOE keeps them).
  input  logic               mv_cr00h,
  input  logic [WW-1:0]      mw_cr01h,      // warp_id
  input  logic               md_cr01h,      // direction: 0 demote, 1 restore
  input  logic [NG*WR-1:0]   mg_cr01h,      // gpr_map, R_a at [8a+7:8a]
  input  logic [NP*WP-1:0]   mp_cr01h,      // pred_map, P_q at [6q+5:6q]
  output logic               mcr_cr02h,     // its credit
  // ccv_rau_rcu_mig.
  input  logic               cv_cr00h,
  input  logic [WW-1:0]      cw_cr01h,
  input  logic               cd_cr01h,
  output logic               ccr_cr02h,
  // ccv_pca_rcu_mig: restore rows.
  input  logic               pv_cr00h,
  input  logic [WW-1:0]      pw_cr01h,
  input  logic [WMR-1:0]     prow_cr01h,    // mig_row
  input  logic [WD-1:0]      pdat_cr01h,    // row_data
  output logic               pcr_cr04h,     // its credit: the row is written
  // ccv_rcu_pca_mig: demotion rows.
  input  logic               ost_cr02h,     // the channel's stall
  input  logic               ocr_cr01h,     // a credit returned
  output logic               ov_cr03h,      // valid (dm_v_q)
  output logic [WW-1:0]      ow_cr04h,      // payload: warp_id
  output logic [WMR-1:0]     orow_cr04h,    //   mig_row
  output logic [WD-1:0]      odat_cr04h,    //   row_data
  output logic               owk_cr03h,     // rcu_pca_mig_wake
  // Kill: valid in K-1, the warp mask in K.
  input  logic               kv_cr01h,      // kill_v_q, ccv_rcu's kill detector flop (K)
  input  logic [NWP-1:0]     kmn_cr02h,     // kill_warp_mask of K, ccv_rcu's kill detector flop (K+1)
  input  logic               kpd_cr02h,     // rcu_kill's kill pending: K+1 to the ack (RA 185 (2))
  output logic               quiet_cr02h,   // to rcu_kill: nothing of a killed warp held
  output logic               busy_cr02h,    // to rcu_kill's idle
  // The R slot: its lead valid, then the payload's decode.
  input  logic               riv_cr01h,     // R issues next cycle
  input  logic [rcu_dec_pkg::CLS_W-1:0] rcls_cr02h, // the R op's class (rcu_isd's flops from the lead)
  input  logic [rcu_dec_pkg::OPC_W-1:0] rlop_cr01h, // the R op's lead: lead_opcode,
  input  logic [1:0]         rldrw_cr01h,   //   lead_done_row,
  input  logic               rlpwe_cr01h,   //   lead_pred_we,
  input  logic [WR-1:0]      rldst_cr01h,   //   lead_phys_dst,
  input  logic               rlmrg_cr01h,   //   lead_merge_used
  // R2 (the slices) and D0-D3 (rcu_pred): requests, then the rows read.
  output logic               r2v_cr01h,     // R2 lead
  output logic [WR-1:0]      r2row_cr02h,   // R2 row
  input  logic [WD-1:0]      rd2_cr03h,     // R2's 32 lanes, lane l at [32l+31:32l]
  output logic [NP-1:0]      dv_cr01h,      // D0-D3 leads
  output logic [NP*WP-1:0]   drow_cr02h,    // D0-D3 rows
  input  logic [NP*32-1:0]   dq_cr03h,      // D_p's 32 lanes at [32p+31:32p]
  // RW (the slices) and PG0-PG3 (rcu_pred): restore writes.
  output logic               rwv_cr02h,     // RW lead: a GPR restore row may be decided
  output logic               rwsel_cr03h,   // RW: the restore writes (else the R op's)
  output logic [WR-1:0]      rwrow_cr03h,   // RW row
  output logic [WD-1:0]      rwdat_cr04h,   // RW data, all 32 lanes
  output logic               gv_cr02h,      // PG lead: the predicate row is decided
  output logic [NP*WP-1:0]   grow_cr03h,    // PG rows
  output logic [NP*32-1:0]   gdat_cr04h     // PG data: P_p = row_data[32p+31:32p]
);

  localparam logic [WR-1:0] ZROW = WR'(ccv_prov_pkg::CCV_P_PHYS_ZERO);
  localparam int WC = $clog2(CD + 1);    // dm_cred, 0..CD
  localparam int WN = $clog2(2 * Q + 1); // pending credits

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge rcu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  function automatic logic [Q-1:0] lowest(input logic [Q-1:0] v);
    logic seen;
    seen = 1'b0;
    for (int i = 0; i < Q; i++) begin
      lowest[i] = v[i] & ~seen;
      seen = seen | v[i];
    end
  endfunction
  function automatic logic [F-1:0] rot(input logic [F-1:0] p);   // the next FIFO place
    rot = {p[F-2:0], p[F-1]};
  endfunction

  // ---- Inbound valids and the R slot's lead, flopped ---------------------
  logic mrxv_cr01h, crxv_cr01h, prxv_cr01h, prxv2_cr02h, rivq_cr02h;
  // The channel's stall, straight into a flop (RI-22 (7); AR 326, AR 328,
  // RA rev 110): the end has no boundary flop, so the stall acts a cycle
  // after it rises and at most one row follows it, which the receiver's
  // CCV_RESCUE_DEPTH holds.
  logic ostq_cr03h;
  // Whether the R op reads R2 (it merges into a GPR), decoded from its lead
  // a cycle ahead, as rcu_isd decodes its class, so the demotion's want is
  // the module's own flops (NGD-5 at u_dm_src's want). lead_merge_used is a
  // superset of merge_en (the schema's lead_why): R2 is held on a set bit,
  // which the model's r2_busy takes the same way.
  logic rr2q_cr02h;
  logic  rpc_cr01h;
  assign rpc_cr01h = rlpwe_cr01h && rldst_cr01h == ZROW;
  logic [rcu_dec_pkg::CLS_W-1:0] rlcls_cr01h;
  assign rlcls_cr01h = rcu_dec_pkg::rcu_cls_a1(rlop_cr01h, rldrw_cr01h, rpc_cr01h);
  always_ff @(posedge rcu_core_clk) rr2q_cr02h <= rlmrg_cr01h & rlcls_cr01h[rcu_dec_pkg::CLS_GDST];
  always_ff @(posedge rcu_core_clk) begin
    if (rst_r01h) begin
      mrxv_cr01h <= 1'b0;
      crxv_cr01h <= 1'b0;
      prxv_cr01h <= 1'b0;
      prxv2_cr02h <= 1'b0;
      rivq_cr02h <= 1'b0;
      ostq_cr03h <= 1'b0;
    end else begin
      mrxv_cr01h <= mv_cr00h;
      crxv_cr01h <= cv_cr00h;
      prxv_cr01h <= pv_cr00h;
      prxv2_cr02h <= prxv_cr01h;
      rivq_cr02h <= riv_cr01h;
      ostq_cr03h <= ost_cr02h;
    end
  end
  // pca_rcu_mig lands at a no-flop end: its payload goes straight into
  // these flops in the cycle it arrives (AR rev 285 (5); RA's ruling on
  // RI-22 (7), option A), beside the flopped valid, and the row lands in
  // the FIFO a cycle on, under prxv2. A cycle a boundary flop would cost;
  // no contract changes (PCA's credits count entries, as before).
  logic [WW-1:0]  pwq_cr02h;
  logic [WMR-1:0] prowq_cr02h;
  logic [WD-1:0]  pdatq_cr02h;
  logic pq_en_cr01h;
  assign pq_en_cr01h = prxv_cr01h;
  always_ff @(posedge rcu_core_clk) begin
    if (pq_en_cr01h) begin
      pwq_cr02h   <= pw_cr01h;
      prowq_cr02h <= prow_cr01h;
      pdatq_cr02h <= pdat_cr01h;
    end
  end

  // The R op's class (rcu_dec_pkg, the model's decode; the R slot carries
  // no atomic and no copy): it reads R2 when it merges into a GPR, and holds
  // RW when it writes a GPR or is a collective (the model's r2_busy, rw_busy).
  logic rgd_cr02h;
  assign rgd_cr02h = rcls_cr02h[rcu_dec_pkg::CLS_GDST];
  logic rrw_cr02h;
  assign rrw_cr02h = rgd_cr02h | (rcls_cr02h[rcu_dec_pkg::CLS_UNIT +: 3] == rcu_dec_pkg::U_COLL);
  logic r2b_cr02h;  // the R op holds R2
  assign r2b_cr02h = rivq_cr02h & rr2q_cr02h;
  logic rwb_cr02h;   // the R op holds RW
  assign rwb_cr02h = rivq_cr02h & rrw_cr02h;

  // ---- Kill --------------------------------------------------------------
  // kv_q in K, the mask flopped at K's edge by ccv_rcu's kill detector (its
  // boundary flop, AR 338): kact and kmn act in K+1.
  // mig_kmask accumulates killed warps until each one's next map lands; a
  // land clears its warp two cycles on (P+2's edge, from flops: the entry's
  // warp and the mask, never the input), unless a kill of that warp acts in
  // P+1 or P+2 (it drops the map). A PCA row of the new migration lands at
  // least two cycles after its map (RI's ordering note; the bench holds it).
  // From the kill event to its ack (rcu_kill's kpend, kpd), a map or
  // command landing for a warp this kill named (kcur, its mask held from
  // K+2) is a late one OOE or RAU sent before the kill reached it: it is
  // dropped a cycle after it lands (P+1, as a kill's drop at K+1), its
  // credit returned, and a map then clears nothing (RA 185 (2)). No
  // legitimate one of those warps lands before the ack: RAU relaunches
  // only after it. Not the whole mask: a warp an earlier kill left in it
  // may relaunch meanwhile, and its first map must land and clear it.
  logic kact_cr02h;
  logic  kvq_cr01h;   // kill_v_q: ccv_rcu's kill detector (RA rev 127)
  assign kvq_cr01h = kv_cr01h;
  logic [NWP-1:0] kmask_cr02h;
  logic [Q-1:0] mjl_cr02h, kmh_cr03h;   // entry i landed last cycle; its warp clears next
  logic [Q-1:0] cjl_cr02h;              // command entry i landed last cycle
  // RA 198, RA 201: the command that landed last cycle is a restore (dir 1)
  // for a warp in mig_kmask. It is stale whenever it lands, before or after
  // the ack: a relaunched warp's first migration is a demotion, whose map
  // clears the bit before any restore of it can come. Dropped a cycle after
  // landing as a late drop is, its credit returned, no launch.
  // The payload (cw, cd) lands at a no-flop end, so it goes straight into
  // the queue's flops (AR rev 285 (5)); the mask as of the landing cycle is
  // kept beside it, and the check reads both a cycle later.
  logic [NWP-1:0] kmv_cr02h;   // inmask() as a vector
  assign kmv_cr02h = kmask_cr02h | (kact_cr02h ? kmn_cr02h : '0);
  // kmq is kmv a cycle late, written only when kmv moves: a kill landing
  // (kact) or the cycle after a clear (kmc, a map of a killed warp landed).
  logic           kmc_cr04h;                                                  // kmask lost bits last cycle
  logic [NWP-1:0] kmq_cr03h;                                                  // kmv of the cycle before
  logic            kmc_en_cr03h;
  assign kmc_en_cr03h = (|kmh_cr03h) | kmc_cr04h;
  logic            kmq_en_cr02h;
  assign kmq_en_cr02h = kact_cr02h | kmc_cr04h;
  always_ff @(posedge rcu_core_clk) begin
    if (rst_r01h) kmc_cr04h <= 1'b0;
    else if (kmc_en_cr03h) kmc_cr04h <= |kmh_cr03h;
  end
  always_ff @(posedge rcu_core_clk) begin
    if (rst_r01h) kmq_cr03h <= '0;
    else if (kmq_en_cr02h) kmq_cr03h <= kmv_cr02h;
  end
  logic         c1e_cr02h;                                                    // a restore landed while a mask bit stands (enable side)
  logic [Q-1:0] c1k_cr02h;                                                    // per entry: landed last cycle, stale
  always_ff @(posedge rcu_core_clk) begin
    if (rst_r01h) begin
      kact_cr02h <= 1'b0;
    end else begin
      kact_cr02h <= kvq_cr01h;
    end
  end
  // kpd lands straight in a flop (kpdq: K+2 to a cycle past the ack),
  // the late-drop window: in K+1 killed() covers this kill's warps, and
  // nothing of a pending kill's warps lands the cycle after its ack (RAU
  // relaunches only after it).
  // kcur: the pending kill's own mask, loaded at each kill's K+1. A kill
  // landing while one is pending (kpdq in its K+1) joins it, as rcu_kill
  // sends one ack for both; otherwise it starts afresh. Read only under kpdq.
  logic kpdq_cr03h;
  logic [NWP-1:0] kcur_cr03h;
  logic kcur_en_cr02h;
  assign kcur_en_cr02h = kact_cr02h;
  logic kpdq_en_cr02h;
  assign kpdq_en_cr02h = kact_cr02h | kpdq_cr03h;
  always_ff @(posedge rcu_core_clk) begin
    if (rst_r01h) kpdq_cr03h <= 1'b0;
    else if (kpdq_en_cr02h) kpdq_cr03h <= kpd_cr02h;
  end
  always_ff @(posedge rcu_core_clk) begin
    if (kcur_en_cr02h) kcur_cr03h <= kmn_cr02h | (kpdq_cr03h ? kcur_cr03h : '0);
  end
  logic kld_cr02h;
  assign kld_cr02h = LATE_DROP & kpdq_cr03h;
  // The killed-now test: a warp in this kill's mask, in K+1.
  function automatic logic killed(input logic [WW-1:0] w, input logic act, input logic [NWP-1:0] m);
    killed = act & m[w];
  endfunction
  // A warp in mig_kmask, this cycle's kill included (see the mask below).
  function automatic logic inmask(input logic [WW-1:0] w, input logic [NWP-1:0] km,
                                  input logic act, input logic [NWP-1:0] m);
    inmask = km[w] | (act & m[w]);
  endfunction

  // ---- Pairing queues ----------------------------------------------------
  logic [Q-1:0]     mq_v_cr02h, cq_v_cr02h;
  logic [Q-1:0]     mq_free_cr02h, cq_free_cr02h;
  logic [WW-1:0]    mq_w_cr02h [Q];
  logic             mq_d_cr02h [Q];
  logic [NG*WR-1:0] mq_g_cr02h [Q];
  logic [NP*WP-1:0] mq_p_cr02h [Q];
  logic [WW-1:0]    cq_w_cr02h [Q];
  logic             cq_d_cr02h [Q];
  logic [Q-1:0] mq_land_cr01h;   // into the free entry
  assign mq_land_cr01h = mrxv_cr01h ? mq_free_cr02h : '0;
  logic [Q-1:0] cq_land_cr01h;
  assign cq_land_cr01h = crxv_cr01h ? cq_free_cr02h : '0;

  // The kmask clear (above): P+1 finds the landed entry's warp in the mask.
  logic [Q-1:0] kmhn_cr02h;
  logic [NWP-1:0] kmclr_cr03h;
  always_comb begin
    kmclr_cr03h = '0;
    for (int i = 0; i < Q; i++) begin
      kmhn_cr02h[i] = mjl_cr02h[i] & inmask(mq_w_cr02h[i], kmask_cr02h, kact_cr02h, kmn_cr02h) & ~killed(mq_w_cr02h[i], kact_cr02h, kmn_cr02h) &
                      ~(kld_cr02h & kcur_cr03h[mq_w_cr02h[i]]);
      if (kmh_cr03h[i] & ~killed(mq_w_cr02h[i], kact_cr02h, kmn_cr02h))
        kmclr_cr03h |= NWP'(1) << mq_w_cr02h[i];
    end
  end
  logic kmp_en_cr01h;
  assign kmp_en_cr01h = mrxv_cr01h | crxv_cr01h | (|mjl_cr02h) | (|cjl_cr02h) | (|kmh_cr03h);
  always_ff @(posedge rcu_core_clk) begin
    if (rst_r01h) begin
      mjl_cr02h <= '0;
      cjl_cr02h <= '0;
      kmh_cr03h <= '0;
    end else if (kmp_en_cr01h) begin
      mjl_cr02h <= mq_land_cr01h;
      cjl_cr02h <= cq_land_cr01h;
      kmh_cr03h <= kmhn_cr02h;
    end
  end
  // kill_warp_mask lands at a no-flop end, so it goes straight into a flop
  // (ccv_rcu's kill detector, at K's edge; AR rev 285 (5), AR 338) and joins
  // the mask a cycle on, in K+1. Every reader takes the mask with this
  // kill's warps ORed in for that cycle (inmask), which is the mask as it
  // stood when the raw input fed it: the clear never takes a warp the kill
  // acting in that cycle names (kmclr excludes killed()), so the two agree.
  logic kmask_en_cr02h;
  assign kmask_en_cr02h = kact_cr02h | (|kmh_cr03h);
  always_ff @(posedge rcu_core_clk) begin
    if (rst_r01h) kmask_cr02h <= '0;
    else if (kmask_en_cr02h)
      kmask_cr02h <= (kmask_cr02h & ~kmclr_cr03h) | (kact_cr02h ? kmn_cr02h : '0);
  end

  // ---- Restore FIFO state (declared here: the restore pick reads it) -----
  logic [F-1:0]   f_v_cr02h, f_dead_cr02h, hd_cr02h, tl_cr02h;
  logic           f_r16_cr02h [F];   // mig_row is 16
  logic [WW-1:0]  f_w_cr02h [F];
  logic [NG-1:0]  f_rg_cr02h [F];    // mig_row one-hot, GPR rows (row 16 in f_r16)
  logic [WD-1:0]  f_dat_cr02h [F];
  logic           rs_busy_cr02h;
  (* keep *) logic dm_busy_cr02h;   // dm_wk_cr03h is its copy for the wake
  logic           rs_v_cr03h, rs_v_cr04h;   // rs_v_a1, rs_v_a2

  logic hd_v_cr02h, hd_dead_cr02h;
  logic [WW-1:0] hd_w_cr02h;
  always_comb begin
    hd_v_cr02h = |(hd_cr02h & f_v_cr02h);
    hd_dead_cr02h = |(hd_cr02h & f_dead_cr02h);
    hd_w_cr02h = '0;
    for (int i = 0; i < F; i++) hd_w_cr02h |= {WW{hd_cr02h[i]}} & f_w_cr02h[i];
  end
  // A dead head pops without a write, never beside a write's pop.
  logic dpop_cr02h;
  assign dpop_cr02h = hd_v_cr02h & hd_dead_cr02h & ~rs_v_cr03h & ~rs_v_cr04h;
  logic hd_en_cr02h;
  assign hd_en_cr02h = rs_v_cr03h | dpop_cr02h;
  logic [F-1:0] fvn_cr02h, fdn_cr02h, f16n_cr02h;   // the FIFO's next state (below)
  // Next cycle's head, for the restore pick: the head that stays (live
  // unless it goes dead now), or a row landing into the empty FIFO. A head
  // that moves is not predicted (the pick waits a cycle).
  logic hn_hd_cr02h;
  assign hn_hd_cr02h = ~hd_en_cr02h & hd_v_cr02h & ~|(hd_cr02h & fdn_cr02h);
  logic hn_pw_cr01h;
  assign hn_pw_cr01h = ~hd_en_cr02h & ~hd_v_cr02h & prxv2_cr02h & |(tl_cr02h & hd_cr02h);

  // ---- Picks and launch --------------------------------------------------
  // Both picks are flopped one-hots of a map entry and its command, made a
  // cycle ahead from the entries that stay: demotion, the lowest paired
  // entry; restore, the paired map of the FIFO head's warp (PCA sends
  // restores in RAU's order, so the head's warp is the one to launch; a
  // pick by entry order could hold a paired warp that can never launch
  // while the head's waits behind it; RI's reading of the Launch
  // condition). One migration a warp: at most one entry matches.
  // The picks see the entries a kill drops a cycle late; a launch needs its
  // map entry still valid, so a dropped pick only costs a cycle.
  logic [Q-1:0] dk_mi_cr02h, dk_ci_cr02h, rk_mi_cr02h, rk_ci_cr02h;

  // Launch possible, from flops: the engine is free and the pick holds.
  // A demotion a kill stopped holds the next one until its credits are
  // home (dmk, below): a launch would spend them and starve the kill's
  // ack (RA 185 (3)).
  logic dmk_cr03h;
  logic dlp_cr02h;
  assign dlp_cr02h = |(dk_mi_cr02h & mq_v_cr02h) & ~dm_busy_cr02h & ~(KQ_DM & dmk_cr03h);
  logic rlp_cr02h;
  assign rlp_cr02h = |(rk_mi_cr02h & mq_v_cr02h) & ~rs_busy_cr02h & hd_v_cr02h & ~hd_dead_cr02h;

  // The picked maps' fields (a 4:1 one-hot AND-OR on flops).
  logic [WW-1:0]    dk_w_cr02h, rk_w_cr02h;
  logic [NG*WR-1:0] dk_g_cr02h, rk_g_cr02h;
  logic [NP*WP-1:0] dk_p_cr02h, rk_p_cr02h;
  always_comb begin
    dk_w_cr02h = '0; dk_g_cr02h = '0; dk_p_cr02h = '0;
    rk_w_cr02h = '0; rk_g_cr02h = '0; rk_p_cr02h = '0;
    for (int i = 0; i < Q; i++) begin
      dk_w_cr02h |= {WW{dk_mi_cr02h[i]}} & mq_w_cr02h[i];
      dk_g_cr02h |= {(NG*WR){dk_mi_cr02h[i]}} & mq_g_cr02h[i];
      dk_p_cr02h |= {(NP*WP){dk_mi_cr02h[i]}} & mq_p_cr02h[i];
      rk_w_cr02h |= {WW{rk_mi_cr02h[i]}} & mq_w_cr02h[i];
      rk_g_cr02h |= {(NG*WR){rk_mi_cr02h[i]}} & mq_g_cr02h[i];
      rk_p_cr02h |= {(NP*WP){rk_mi_cr02h[i]}} & mq_p_cr02h[i];
    end
  end

  // Launch, at the edge ending a cycle whose pick holds, whose engine is
  // free and whose warp this cycle's kill does not name.
  logic dl_cr02h;
  assign dl_cr02h = dlp_cr02h & ~killed(dk_w_cr02h, kact_cr02h, kmn_cr02h);
  logic rl_cr02h;
  assign rl_cr02h = rlp_cr02h & ~killed(hd_w_cr02h, kact_cr02h, kmn_cr02h);

  // Entries a kill drops this cycle, and every entry leaving: a launch the
  // kill blocks drops its entries as a kill's, so the possible launches
  // name them (shallower than the launches).
  // A late drop (RA 185 (2)): an entry that landed last cycle, while a kill
  // is pending, for a warp that kill named (this cycle's kill drops its
  // own through mq_kd). No pick names it yet: picks are a cycle behind.
  logic [Q-1:0] mq_kd_cr02h, cq_kd_cr02h, mq_ld_cr02h, cq_ld_cr02h, mq_clr_cr02h, cq_clr_cr02h;
  always_comb begin
    c1e_cr02h = 1'b0;
    for (int i = 0; i < Q; i++) c1e_cr02h |= cjl_cr02h[i] & cq_d_cr02h[i];
    c1e_cr02h &= DIR1_DROP & (|kmq_cr03h);
    for (int i = 0; i < Q; i++) begin
      c1k_cr02h[i]   = DIR1_DROP & cjl_cr02h[i] & cq_d_cr02h[i] & kmq_cr03h[cq_w_cr02h[i]];
      mq_kd_cr02h[i] = mq_v_cr02h[i] & killed(mq_w_cr02h[i], kact_cr02h, kmn_cr02h);
      cq_kd_cr02h[i] = cq_v_cr02h[i] & killed(cq_w_cr02h[i], kact_cr02h, kmn_cr02h);
      mq_ld_cr02h[i] = kld_cr02h & mjl_cr02h[i] & mq_v_cr02h[i] & kcur_cr03h[mq_w_cr02h[i]] &
                       ~killed(mq_w_cr02h[i], kact_cr02h, kmn_cr02h);
      cq_ld_cr02h[i] = cjl_cr02h[i] & cq_v_cr02h[i] & ((kld_cr02h & kcur_cr03h[cq_w_cr02h[i]]) | c1k_cr02h[i]) &
                       ~killed(cq_w_cr02h[i], kact_cr02h, kmn_cr02h);
    end
    mq_clr_cr02h = (dlp_cr02h ? dk_mi_cr02h : '0) | (rlp_cr02h ? rk_mi_cr02h : '0) | mq_kd_cr02h | mq_ld_cr02h;
    cq_clr_cr02h = (dlp_cr02h ? dk_ci_cr02h : '0) | (rlp_cr02h ? rk_ci_cr02h : '0) | cq_kd_cr02h | cq_ld_cr02h;
  end
  logic [Q-1:0] mq_vn_cr02h;
  assign mq_vn_cr02h = (mq_v_cr02h & ~mq_clr_cr02h) | mq_land_cr01h;
  logic [Q-1:0] cq_vn_cr02h;
  assign cq_vn_cr02h = (cq_v_cr02h & ~cq_clr_cr02h) | cq_land_cr01h;

  // Valid and free flops, under a land, a possible launch, a kill or a late drop.
  logic qv_en_cr01h;
  assign qv_en_cr01h = mrxv_cr01h | crxv_cr01h | dlp_cr02h | rlp_cr02h | kact_cr02h |
                     (kld_cr02h & ((|mjl_cr02h) | (|cjl_cr02h))) | c1e_cr02h;
  always_ff @(posedge rcu_core_clk) begin
    if (rst_r01h) begin
      mq_v_cr02h    <= '0;
      cq_v_cr02h    <= '0;
      mq_free_cr02h <= Q'(1);
      cq_free_cr02h <= Q'(1);
    end else if (qv_en_cr01h) begin
      mq_v_cr02h    <= mq_vn_cr02h;
      cq_v_cr02h    <= cq_vn_cr02h;
      mq_free_cr02h <= lowest(~mq_vn_cr02h);
      cq_free_cr02h <= lowest(~cq_vn_cr02h);
    end
  end
  // Payloads: each entry under its land (the flopped valid and free bit).
  for (genvar i = 0; i < Q; i++) begin : g_q
    logic mq_en_cr01h;
    assign mq_en_cr01h = mrxv_cr01h & mq_free_cr02h[i];
    logic cq_en_cr01h;
    assign cq_en_cr01h = crxv_cr01h & cq_free_cr02h[i];
    always_ff @(posedge rcu_core_clk) begin
      if (mq_en_cr01h) begin
        mq_w_cr02h[i] <= mw_cr01h;
        mq_d_cr02h[i] <= md_cr01h;
        mq_g_cr02h[i] <= mg_cr01h;
        mq_p_cr02h[i] <= mp_cr01h;
      end
      if (cq_en_cr01h) begin
        cq_w_cr02h[i] <= cw_cr01h;
        cq_d_cr02h[i] <= cd_cr01h;
      end
    end
  end

  // The next picks, from the entries that stay but for the possible
  // launches (a kill's drops are seen a cycle on, above).
  logic [Q-1:0] dkn_mi_cr02h, dkn_ci_cr02h, rkn_mi_cr02h, rkn_ci_cr02h;
  always_comb begin
    logic [Q-1:0] msa, csa, hit;
    logic [Q-1:0] mat [Q];
    msa = mq_v_cr02h & ~(dlp_cr02h ? dk_mi_cr02h : '0) & ~(rlp_cr02h ? rk_mi_cr02h : '0);
    csa = cq_v_cr02h & ~(dlp_cr02h ? dk_ci_cr02h : '0) & ~(rlp_cr02h ? rk_ci_cr02h : '0);
    for (int i = 0; i < Q; i++)
      for (int j = 0; j < Q; j++)
        mat[i][j] = msa[i] & csa[j] & (mq_w_cr02h[i] == cq_w_cr02h[j]) & (mq_d_cr02h[i] == cq_d_cr02h[j]);
    for (int i = 0; i < Q; i++) begin
      hit[i] = |mat[i] & ~mq_d_cr02h[i];
      rkn_mi_cr02h[i] = |mat[i] & mq_d_cr02h[i] &
                        ((hn_hd_cr02h & (mq_w_cr02h[i] == hd_w_cr02h)) |
                         (hn_pw_cr01h & (mq_w_cr02h[i] == pwq_cr02h)));
      // That warp's one restore command (read only beside its map).
      rkn_ci_cr02h[i] = csa[i] & cq_d_cr02h[i] &
                        ((hn_hd_cr02h & (cq_w_cr02h[i] == hd_w_cr02h)) |
                         (hn_pw_cr01h & (cq_w_cr02h[i] == pwq_cr02h)));
    end
    dkn_mi_cr02h = lowest(hit);
    dkn_ci_cr02h = '0;
    for (int i = 0; i < Q; i++) dkn_ci_cr02h |= {Q{dkn_mi_cr02h[i]}} & lowest(mat[i]);
  end
  always_ff @(posedge rcu_core_clk) begin
    if (rst_r01h) begin
      dk_mi_cr02h <= '0;
      dk_ci_cr02h <= '0;
      rk_mi_cr02h <= '0;
      rk_ci_cr02h <= '0;
    end else begin
      dk_mi_cr02h <= dkn_mi_cr02h;
      dk_ci_cr02h <= dkn_ci_cr02h;
      rk_mi_cr02h <= rkn_mi_cr02h;
      rk_ci_cr02h <= rkn_ci_cr02h;
    end
  end

  // Credits: one per entry leaving, one out a cycle per channel (RI-6 (a)):
  // a possible launch's (a kill-blocked one's entries are its kill's), now;
  // a kill's other drops, counted and added a cycle on. Each channel is a
  // held no-flop end, a ccv_common_cr_dst (TI-595 (D), TI-598: PULSE 0,
  // FLOPPED 0): rel_n is this cycle's releases, its owed count the rest,
  // its credit flop the output.
  localparam int WK = $clog2(Q + 1);
  localparam int RM = 2 + Q;                       // REL_MAX
  localparam int WRN = $clog2(RM + 1);
  logic [WK-1:0] mkc_cr03h, ckc_cr03h;   // a kill's other drops, counted
  logic [Q-1:0] mkx_cr02h;
  assign mkx_cr02h = (mq_kd_cr02h & ~(dlp_cr02h ? dk_mi_cr02h : '0) & ~(rlp_cr02h ? rk_mi_cr02h : '0)) | mq_ld_cr02h;
  logic [Q-1:0] ckx_cr02h;
  assign ckx_cr02h = (cq_kd_cr02h & ~(dlp_cr02h ? dk_ci_cr02h : '0) & ~(rlp_cr02h ? rk_ci_cr02h : '0)) | cq_ld_cr02h;
  logic [WRN-1:0] mrel_cr02h;
  assign mrel_cr02h = WRN'(dlp_cr02h) + WRN'(rlp_cr02h) + WRN'(mkc_cr03h);
  logic [WRN-1:0] crel_cr02h;
  assign crel_cr02h = WRN'(dlp_cr02h) + WRN'(rlp_cr02h) + WRN'(ckc_cr03h);
  logic kc_en_cr02h;
  assign kc_en_cr02h = kact_cr02h | (mkc_cr03h != '0) | (ckc_cr03h != '0) | (|mjl_cr02h) | (|cjl_cr02h);
  always_ff @(posedge rcu_core_clk) begin
    if (rst_r01h) begin
      mkc_cr03h <= '0;
      ckc_cr03h <= '0;
    end else if (kc_en_cr02h) begin
      mkc_cr03h <= WK'($countones(mkx_cr02h));
      ckc_cr03h <= WK'($countones(ckx_cr02h));
    end
  end
  ccv_common_cr_dst #(
    .FLOPPED (0),
    .DEPTH   (ccv_params_pkg::CCV_CREDIT_DEPTH),
    .WIDTH   (1),
    .REL_MAX (RM),
    .PULSE   (0)
  ) u_map_cr (
    .clk       (rcu_core_clk),
    .rst_n     (rst_cr01h_n),
    .valid_in  (1'b0),
    .land_rel  (1'b0),
    .land_hold (mrxv_cr01h),
    .rel_n     (mrel_cr02h),
    .credit_o  (mcr_cr02h),
    .credit_n  ()
  );
  ccv_common_cr_dst #(
    .FLOPPED (0),
    .DEPTH   (ccv_params_pkg::CCV_CREDIT_DEPTH),
    .WIDTH   (1),
    .REL_MAX (RM),
    .PULSE   (0)
  ) u_rau_cr (
    .clk       (rcu_core_clk),
    .rst_n     (rst_cr01h_n),
    .valid_in  (1'b0),
    .land_rel  (1'b0),
    .land_hold (crxv_cr01h),
    .rel_n     (crel_cr02h),
    .credit_o  (ccr_cr02h),
    .credit_n  ()
  );

  // ---- Demotion engine ---------------------------------------------------
  logic [WW-1:0]    dm_w_cr02h;
  logic [NG*WR-1:0] dm_g_cr02h;
  logic [NP*WP-1:0] dm_p_cr02h;
  logic [NR:0]      dm_oh_cr02h;   // the rows sent, one-hot: bit r, row r next (NR: all sent)
  logic [1:0]       dm_wc_cr02h;
  logic [WC-1:0]    dm_cr_cr02h;
  (* keep *) logic  dm_v_cr03h;                 // the engine's; u_dm_src holds the port's
  (* keep *) logic  dm_wk_cr03h, dm_r2_cr03h;   // the wake's (a block output); R2's lead (the slices)
  logic             dv_o_cr01h;                 // the D leads' own flop

  // The row decided now, one-hot: past the row in A+1.
  logic [NR:0] dm_noh_cr02h;
  assign dm_noh_cr02h = dm_v_cr03h ? (dm_oh_cr02h << 1) : dm_oh_cr02h;
  logic dm_p16_cr02h;
  assign dm_p16_cr02h = dm_noh_cr02h[NG];
  // The want into u_dm_src, held to cr_src's want arrival (7 NGD; TI-638):
  // its own copies of the valid and the busy bit, off the wide loads of
  // the row shift and the engine, and the wake counter's zero flopped a
  // cycle early (RA-168).
  (* keep *) logic dm_vw_cr03h, dm_bw_cr02h;
  logic            dm_wz_cr02h;                 // dm_wc_cr02h == 0
  // Shadows of the four row bits it reads, {NR, NR-1, NG, NG-1}, kept
  // apart from the one-hot's wide row-select loads, written as it is.
  (* keep *) logic [3:0] dm_ow_cr02h;
  logic dm_wr_cr02h;   // dm_noh_cr02h[NR]
  assign dm_wr_cr02h = dm_vw_cr03h ? dm_ow_cr02h[2] : dm_ow_cr02h[3];
  logic dm_w16_cr02h;   // dm_p16_cr02h
  assign dm_w16_cr02h = dm_vw_cr03h ? dm_ow_cr02h[0] : dm_ow_cr02h[1];
  logic dm_want_cr02h;
  assign dm_want_cr02h = dm_bw_cr02h & dm_wz_cr02h & ~dm_wr_cr02h &
                       (dm_w16_cr02h | ~r2b_cr02h);
  // The sending end, ccv_common_cr_src (TI-537): COMB (RA-160, RA-163,
  // AR 429), a credit spent the cycle it returns; FLOPPED 0, its own valid
  // and payload flops drive the port, the payload loaded the cycle after go.
  // The stall is already a flop here (ostq). dm_v_cr03h stays the engine's
  // own copy of the valid (NGD-7: the port's flop is cr_src's).
  logic dm_go_cr02h;
  logic dm_kill_cr02h;
  assign dm_kill_cr02h = killed(dm_w_cr02h, kact_cr02h, kmn_cr02h);
  // A kill that stops a demotion holds its ack until dm_cred is back at its
  // depth (RA 185 (3)): set at that stop, clear once the counter is full.
  // A flag, never a bare full term, which would tie the ack to a surviving
  // warp's demotion, and holds the next launch (above).
  logic dmk_en_cr02h;
  assign dmk_en_cr02h = (dm_busy_cr02h & kact_cr02h) | dmk_cr03h;
  always_ff @(posedge rcu_core_clk) begin
    if (rst_r01h) dmk_cr03h <= 1'b0;
    else if (dmk_en_cr02h) dmk_cr03h <= (dm_busy_cr02h & dm_kill_cr02h) | (dmk_cr03h & (dm_cr_cr02h != WC'(CD)));
  end
  logic dm_r16_cr03h;                            // the row in A+1 is 16
  assign dm_r16_cr03h = dm_oh_cr02h[NG];
  logic dm_end_cr03h;                  // row 16 goes out
  assign dm_end_cr03h = dm_v_cr03h & dm_r16_cr03h;
  logic dm_busyn_cr02h;
  assign dm_busyn_cr02h = dl_cr02h | (dm_busy_cr02h & ~dm_end_cr03h & ~dm_kill_cr02h);

  // Every cycle: the busy bit, the sender's valid, its row-16 flag, the wake.
  always_ff @(posedge rcu_core_clk) begin
    if (rst_r01h) begin
      dm_busy_cr02h <= 1'b0;
      dm_bw_cr02h   <= 1'b0;
      dm_v_cr03h    <= 1'b0;
      dm_vw_cr03h   <= 1'b0;
      dm_wk_cr03h   <= 1'b0;
      dm_r2_cr03h   <= 1'b0;
      dv_o_cr01h    <= 1'b0;
    end else begin
      dm_busy_cr02h <= dm_busyn_cr02h;
      dm_bw_cr02h   <= dm_busyn_cr02h;
      dm_v_cr03h    <= dm_go_cr02h;
      dm_vw_cr03h   <= dm_go_cr02h;
      dm_wk_cr03h   <= dm_busyn_cr02h;
      dm_r2_cr03h   <= dm_busyn_cr02h;
      // The D leads from row 14 on (a cycle early at most: a lead only
      // readies the read), while the engine stays busy.
      dv_o_cr01h    <= dm_busy_cr02h & ~dm_end_cr03h & ~dm_kill_cr02h & (|dm_noh_cr02h[NR:NG-2]);
    end
  end
  // The map, whenever the engine is free and a pick holds (the launch but
  // for a kill of its warp, which leaves the engine free: no harm).
  logic dm_ld_en_cr02h;
  assign dm_ld_en_cr02h = dlp_cr02h;
  always_ff @(posedge rcu_core_clk) begin
    if (dm_ld_en_cr02h) begin
      dm_w_cr02h <= dk_w_cr02h;
      dm_g_cr02h <= dk_g_cr02h;
      dm_p_cr02h <= dk_p_cr02h;
    end
  end
  // Row, wake counter and credits.
  logic dm_row_en_cr02h;
  assign dm_row_en_cr02h = dm_v_cr03h | dlp_cr02h;
  logic dm_wc_en_cr02h;
  assign dm_wc_en_cr02h = dl_cr02h | (dm_wc_cr02h != 2'd0);
  always_ff @(posedge rcu_core_clk) begin
    if (rst_r01h) begin
      dm_oh_cr02h <= (NR+1)'(1);
      dm_ow_cr02h <= '0;
      dm_wc_cr02h <= '0;
      dm_wz_cr02h <= 1'b1;
    end else begin
      if (dm_row_en_cr02h) dm_oh_cr02h <= dm_busy_cr02h ? {dm_oh_cr02h[NR-1:0], 1'b0} : (NR+1)'(1);
      if (dm_row_en_cr02h) dm_ow_cr02h <= dm_busy_cr02h ?
          {dm_oh_cr02h[NR-1], dm_oh_cr02h[NR-2], dm_oh_cr02h[NG-1], dm_oh_cr02h[NG-2]} : 4'd0;
      if (dm_wc_en_cr02h) dm_wc_cr02h <= dl_cr02h ? 2'(WL - 1) : dm_wc_cr02h - 2'd1;
      if (dm_wc_en_cr02h) dm_wz_cr02h <= dl_cr02h ? (WL == 1) : (dm_wc_cr02h == 2'd1);
    end
  end
  // The payload, under the sender's valid: the row read in A+1, its number
  // the one-hot's.
  logic [WMR-1:0] dm_rown_cr03h;
  always_comb begin
    dm_rown_cr03h = '0;
    for (int r = 0; r < NR + 1; r++) dm_rown_cr03h |= dm_oh_cr02h[r] ? WMR'(r) : '0;
  end
  // The row's data is the module's own register, under the engine's copy
  // of the valid: R2's or D_p's lanes, a mux on inputs that cr_src's
  // payload would put between the module's ports and its child (NGD-5).
  // The warp and row number, from the module's flops, ride cr_src's.
  logic [WD-1:0] dm_pd_cr04h;
  logic dm_pay_en_cr03h;
  assign dm_pay_en_cr03h = dm_v_cr03h;
  always_ff @(posedge rcu_core_clk) begin
    if (dm_pay_en_cr03h) dm_pd_cr04h <= dm_r16_cr03h ? {{(WD - NP * 32){1'b0}}, dq_cr03h} : rd2_cr03h;
  end
  assign odat_cr04h = dm_pd_cr04h;
  ccv_common_cr_src #(
    .FLOPPED (1'b0),
    .DEPTH   (CD),
    .AVAIL   ("COMB"),
    .PAY_W   (WW + WMR),
    .LEAD_W  (0)
  ) u_dm_src (
    .clk       (rcu_core_clk),
    .rst_n     (rst_cr01h_n),
    .want      (dm_want_cr02h),
    .stall     (ostq_cr03h),
    .credit_in (ocr_cr01h),
    .refund_n  (1'b0),
    .lead_d    (1'b0),
    .pay_d     ({dm_w_cr02h, dm_rown_cr03h}),
    .go        (dm_go_cr02h),
    .valid_o   (ov_cr03h),
    .lead_o    (),
    .pay_o     ({ow_cr04h, orow_cr04h}),
    .count_q   (dm_cr_cr02h),
    .thr_q     ()
  );
  assign owk_cr03h  = dm_wk_cr03h;

  // Read requests. R2: the next row's map entry (a 16:1 one-hot AND-OR on
  // flops; the zero register past row 15), the lead while busy. D0-D3: the
  // predicate map, the lead from row 15 on (its flop above).
  always_comb begin
    r2row_cr02h = (dm_noh_cr02h[NG] | dm_noh_cr02h[NR]) ? ZROW : '0;
    for (int a = 0; a < NG; a++) r2row_cr02h |= {WR{dm_noh_cr02h[a]}} & dm_g_cr02h[a*WR +: WR];
  end
  assign r2v_cr01h  = dm_r2_cr03h;   // dm_busy, R2's own copy: the wake's drives a block output (NGD-7 at assembly)
  assign dv_cr01h   = {NP{dv_o_cr01h}};
  assign drow_cr02h = dm_p_cr02h;

  // ---- Restore engine ----------------------------------------------------
  logic [WW-1:0]    rs_w_cr02h;
  logic [NG*WR-1:0] rs_g_cr02h;
  logic [NP*WP-1:0] rs_p_cr02h;
  logic             rs_l16_cr03h, rs_l16_cr04h;   // rs_last_a1, and a cycle on
  logic [F-1:0]     rs_sel_cr03h, rs_sel_cr04h;
  logic             rs_cr_cr04h;
  logic             rsc_o_cr02h, e16_o_cr02h;      // rs_can and e_16, for the outputs alone
  logic             rwsel_o_cr03h;                 // rwsel's own flop

  // The entry decided now: the head, past a write already in A+1.
  logic [F-1:0] e_cr02h;
  assign e_cr02h = rs_v_cr03h ? rot(hd_cr02h) : hd_cr02h;
  logic e_v_cr02h;
  assign e_v_cr02h = |(e_cr02h & f_v_cr02h);
  logic e_dead_cr02h;
  assign e_dead_cr02h = |(e_cr02h & f_dead_cr02h);
  logic e_16_cr02h;
  always_comb begin
    e_16_cr02h = 1'b0;
    for (int i = 0; i < F; i++) e_16_cr02h |= e_cr02h[i] & f_r16_cr02h[i];
  end
  // From flops alone: a live row is at e and nothing blocks it but RW. The
  // row is the engine's warp's (PCA sends a restore's rows contiguously,
  // RA-28 (b); mig_rs_warp below checks it).
  logic rs_can_cr02h;
  assign rs_can_cr02h = rs_busy_cr02h & e_v_cr02h & ~e_dead_cr02h & ~rs_l16_cr03h & ~rs_l16_cr04h;
  logic rs_want_cr02h;
  assign rs_want_cr02h = rs_can_cr02h & (e_16_cr02h | ~rwb_cr02h);
  logic rs_end_cr04h;          // row 16 written
  assign rs_end_cr04h = rs_v_cr04h & rs_l16_cr04h;
  logic rs_kill_cr02h;
  assign rs_kill_cr02h = killed(rs_w_cr02h, kact_cr02h, kmn_cr02h);
  logic rs_busyn_cr02h;
  assign rs_busyn_cr02h = rl_cr02h | (rs_busy_cr02h & ~rs_end_cr04h & ~rs_kill_cr02h);

  always_ff @(posedge rcu_core_clk) begin
    if (rst_r01h) begin
      rs_busy_cr02h <= 1'b0;
      rs_v_cr03h    <= 1'b0;
      rs_v_cr04h    <= 1'b0;
      rs_l16_cr03h  <= 1'b0;
      rs_l16_cr04h  <= 1'b0;
      rs_sel_cr03h  <= '0;
      rs_sel_cr04h  <= '0;
      rwsel_o_cr03h <= 1'b0;
    end else begin
      rs_busy_cr02h <= rs_busyn_cr02h;
      rs_v_cr03h    <= rs_want_cr02h;
      rs_v_cr04h    <= rs_v_cr03h;
      rs_l16_cr03h  <= rs_want_cr02h & e_16_cr02h;
      rs_l16_cr04h  <= rs_l16_cr03h;
      rs_sel_cr03h  <= e_cr02h;
      rs_sel_cr04h  <= rs_sel_cr03h;
      rwsel_o_cr03h <= rs_want_cr02h & ~e_16_cr02h;
    end
  end
  // The map, whenever the engine is free and the head's pick holds.
  logic rs_ld_en_cr02h;
  assign rs_ld_en_cr02h = rlp_cr02h;
  always_ff @(posedge rcu_core_clk) begin
    if (rs_ld_en_cr02h) begin
      rs_w_cr02h <= rk_w_cr02h;
      rs_g_cr02h <= rk_g_cr02h;
      rs_p_cr02h <= rk_p_cr02h;
    end
  end

  // The FIFO: land at the tail under the flopped valid, pop at the write's
  // A+2 or a dead head, head advanced in the write's A+1. A row of a warp
  // in mig_kmask goes dead a cycle after it lands (or at K+1); one decided
  // or in its write writes all the same (a dead row pops only at the head,
  // never beside a write). The write's pop is the entry behind the head:
  // the head moved past it in A+1.
  logic tl_en_cr01h;
  assign tl_en_cr01h = prxv2_cr02h;
  always_ff @(posedge rcu_core_clk) begin
    if (rst_r01h) begin
      hd_cr02h <= F'(1);
      tl_cr02h <= F'(1);
    end else begin
      if (hd_en_cr02h) hd_cr02h <= rot(hd_cr02h);
      if (tl_en_cr01h) tl_cr02h <= rot(tl_cr02h);
    end
  end
  logic [NR-1:0] prow1h_cr01h;
  assign prow1h_cr01h = NR'(1) << prowq_cr02h;
  for (genvar i = 0; i < F; i++) begin : g_f
    logic land_cr01h;
    assign land_cr01h = prxv2_cr02h & tl_cr02h[i];
    logic pop_cr02h;
    assign pop_cr02h = (rs_v_cr04h & hd_cr02h[(i + 1) % F]) | (dpop_cr02h & hd_cr02h[i]);
    logic kd_cr02h;
    assign kd_cr02h = f_v_cr02h[i] & ~f_dead_cr02h[i] & inmask(f_w_cr02h[i], kmask_cr02h, kact_cr02h, kmn_cr02h);
    assign fvn_cr02h[i] = land_cr01h | (f_v_cr02h[i] & ~pop_cr02h);
    assign fdn_cr02h[i] = ~land_cr01h & (f_dead_cr02h[i] | kd_cr02h);
    assign f16n_cr02h[i] = land_cr01h ? prow1h_cr01h[NG] : f_r16_cr02h[i];
    logic fv_en_cr02h;
    assign fv_en_cr02h = land_cr01h | pop_cr02h | kd_cr02h;
    always_ff @(posedge rcu_core_clk) begin
      if (rst_r01h) begin
        f_v_cr02h[i]    <= 1'b0;
        f_dead_cr02h[i] <= 1'b0;
      end else if (fv_en_cr02h) begin
        f_v_cr02h[i]    <= fvn_cr02h[i];
        f_dead_cr02h[i] <= fdn_cr02h[i];
      end
    end
    logic f_en_cr01h;
    assign f_en_cr01h = land_cr01h;
    always_ff @(posedge rcu_core_clk) begin
      if (f_en_cr01h) begin
        f_w_cr02h[i]   <= pwq_cr02h;
        f_r16_cr02h[i] <= prow1h_cr01h[NG];
        f_rg_cr02h[i]  <= prow1h_cr01h[NG-1:0];
        f_dat_cr02h[i] <= pdatq_cr02h;
      end
    end
  end

  // The outputs' own flops: rs_can and e_16 a cycle ahead, from the next
  // state (a register that drives an output is held to its budget on every
  // path it starts, so these feed nothing else but RW's lead).
  logic [F-1:0] hdn_cr02h;
  assign hdn_cr02h = hd_en_cr02h ? rot(hd_cr02h) : hd_cr02h;
  logic [F-1:0] en_cr02h;
  assign en_cr02h = rs_want_cr02h ? rot(hdn_cr02h) : hdn_cr02h;
  logic rscn_cr02h;
  assign rscn_cr02h = rs_busyn_cr02h & |(en_cr02h & fvn_cr02h) & ~|(en_cr02h & fdn_cr02h) &
                    ~(rs_want_cr02h & e_16_cr02h) & ~rs_l16_cr03h;
  logic e16n_cr02h;
  assign e16n_cr02h = |(en_cr02h & f16n_cr02h);
  `CCV_ASSERT(mig_pop_sel, !(rs_v_cr04h && rs_sel_cr04h != rot(rot(rot(hd_cr02h)))))
  always_ff @(posedge rcu_core_clk) begin
    if (rst_r01h) begin
      rsc_o_cr02h <= 1'b0;
      e16_o_cr02h <= 1'b0;
    end else begin
      rsc_o_cr02h <= rscn_cr02h;
      e16_o_cr02h <= e16n_cr02h;
    end
  end

  // The write: RW (a GPR row) or PG0-PG3 (row 16), the entry's data in A+2.
  // RW's row in A+1: the decided entry's mig_row (one-hot) on the map.
  logic [WD-1:0] wdat_cr04h;
  logic [WR-1:0] rwrown_cr03h;
  always_comb begin
    logic [NG-1:0] rg;
    wdat_cr04h = '0;
    for (int i = 0; i < F; i++) wdat_cr04h |= {WD{rs_sel_cr04h[i]}} & f_dat_cr02h[i];
    rg = '0;
    for (int i = 0; i < F; i++) rg |= {NG{rs_sel_cr03h[i]}} & f_rg_cr02h[i];
    rwrown_cr03h = '0;
    for (int a = 0; a < NG; a++) rwrown_cr03h |= {WR{rg[a]}} & rs_g_cr02h[a*WR +: WR];
  end
  assign rwv_cr02h   = rsc_o_cr02h & ~e16_o_cr02h;
  assign rwsel_cr03h = rwsel_o_cr03h;
  assign rwrow_cr03h = rwrown_cr03h;
  assign rwdat_cr04h = wdat_cr04h;
  assign gv_cr02h    = rsc_o_cr02h & e16_o_cr02h;
  assign grow_cr03h  = rs_p_cr02h;
  assign gdat_cr04h  = wdat_cr04h[NP*32-1:0];
  // pca_rcu_mig: release at write, or a dead row's pop (TI-598: PULSE 0,
  // FLOPPED 0, land_rel).
  ccv_common_cr_dst #(
    .FLOPPED (0),
    .DEPTH   (ccv_params_pkg::CCV_CREDIT_DEPTH),
    .WIDTH   (1),
    .PULSE   (0)
  ) u_pca_cr (
    .clk       (rcu_core_clk),
    .rst_n     (rst_cr01h_n),
    .valid_in  (1'b0),
    .land_rel  (rs_v_cr04h | dpop_cr02h),
    .land_hold (1'b0),
    .rel_n     ('0),
    .credit_o  (rs_cr_cr04h),
    .credit_n  ()
  );
  assign pcr_cr04h   = rs_cr_cr04h;

  // ---- Quiesce and busy --------------------------------------------------
  // busy is flopped from this cycle's state and the inbound valids: a cycle
  // late at the end only (conservative for rcu_kill's idle).
  logic quiet_q_cr02h, busy_q_cr02h;
  logic hold_k_cr01h;
  always_comb begin
    hold_k_cr01h = dm_busy_cr02h & inmask(dm_w_cr02h, kmask_cr02h, kact_cr02h, kmn_cr02h);
    for (int i = 0; i < F; i++)
      hold_k_cr01h |= f_v_cr02h[i] & (f_dead_cr02h[i] | inmask(f_w_cr02h[i], kmask_cr02h, kact_cr02h, kmn_cr02h));
    for (int i = 0; i < Q; i++)
      hold_k_cr01h |= (mq_v_cr02h[i] & inmask(mq_w_cr02h[i], kmask_cr02h, kact_cr02h, kmn_cr02h)) |
                     (cq_v_cr02h[i] & inmask(cq_w_cr02h[i], kmask_cr02h, kact_cr02h, kmn_cr02h));
    // The kill ack never precedes a pairing credit (RA 183 (10)): a
    // killed entry's drop is counted in mkc/ckc, then owed in the map and
    // command ends, whose credit flops stay high while anything is owed.
    if (KQ_CR) hold_k_cr01h |= mcr_cr02h | ccr_cr02h | (mkc_cr03h != '0) | (ckc_cr03h != '0);
    if (KQ_DM) hold_k_cr01h |= dmk_cr03h;
  end
  logic busyn_cr01h;
  assign busyn_cr01h = dm_busy_cr02h | rs_busy_cr02h | |mq_v_cr02h | |cq_v_cr02h | |f_v_cr02h |
                     mcr_cr02h | ccr_cr02h | (mkc_cr03h != '0) | (ckc_cr03h != '0) | dm_v_cr03h | rs_v_cr03h | rs_v_cr04h |
                     rs_cr_cr04h | mrxv_cr01h | crxv_cr01h | prxv_cr01h | prxv2_cr02h | kvq_cr01h | kact_cr02h |
                     (BUSY_DC & (dm_cr_cr02h != WC'(CD)));
  // RA 202 (1): rcu_pca_mig's credit is no wake, so the block's clock must
  // not gate while one is out (after row 16, dm_busy is low): busy holds
  // until u_dm_src's count is back at its depth.
  // Not the raw valids: map, rau, pca and kill land at no-flop ends, whose
  // inputs go straight into a flop (AR rev 285 (5)); their captures above
  // cover the cycle after, the clock gate's hysteresis the one before.
  always_ff @(posedge rcu_core_clk) begin
    if (rst_r01h) begin
      quiet_q_cr02h <= 1'b1;
      busy_q_cr02h  <= 1'b0;
    end else begin
      quiet_q_cr02h <= ~hold_k_cr01h;
      busy_q_cr02h  <= busyn_cr01h;
    end
  end
  assign quiet_cr02h = quiet_q_cr02h;
  assign busy_cr02h  = busy_q_cr02h;

  // ---- Checks (Migration tab, Flops and checks) --------------------------
  // Credits guarantee room: no land into a full queue or FIFO.
  `CCV_ASSERT(mig_map_room, !(mrxv_cr01h && mq_free_cr02h == '0))
  `CCV_ASSERT(mig_cmd_room, !(crxv_cr01h && cq_free_cr02h == '0))
  `CCV_ASSERT(mig_fifo_overrun, !(prxv2_cr02h && |(tl_cr02h & f_v_cr02h)))
  // A map or command entry leaves only by a launch, the kill event (K+1) or
  // a late drop while the kill is pending (RA 185 (2)),
  // never by kmask's level: a relaunched warp's command can land before its
  // map, or its map in the two cycles before kmask clears (RA, re:RI-19).
  logic q_drop_bad_cr02h;
  always_comb begin
    q_drop_bad_cr02h = 1'b0;
    for (int i = 0; i < Q; i++) begin
      q_drop_bad_cr02h |= qv_en_cr01h & mq_v_cr02h[i] & ~mq_vn_cr02h[i] &
                          ~((dlp_cr02h & dk_mi_cr02h[i]) | (rlp_cr02h & rk_mi_cr02h[i])) &
                          ~killed(mq_w_cr02h[i], kact_cr02h, kmn_cr02h) & ~mq_ld_cr02h[i];
      q_drop_bad_cr02h |= qv_en_cr01h & cq_v_cr02h[i] & ~cq_vn_cr02h[i] &
                          ~((dlp_cr02h & dk_ci_cr02h[i]) | (rlp_cr02h & rk_ci_cr02h[i])) &
                          ~killed(cq_w_cr02h[i], kact_cr02h, kmn_cr02h) & ~cq_ld_cr02h[i];
    end
  end
  `CCV_ASSERT(mig_q_drop, !q_drop_bad_cr02h)
  // Rows go out 0..16, then the engine is done.
  `CCV_ASSERT(mig_dm_row, !(dm_v_cr03h && dm_oh_cr02h[NR]))
  // PCA sends a restore's rows contiguously (RA-28 (b)): a live row at e
  // while the engine is busy is the warp's own.
  logic [WW-1:0] e_w_cr02h;
  always_comb begin
    e_w_cr02h = '0;
    for (int i = 0; i < F; i++) e_w_cr02h |= {WW{e_cr02h[i]}} & f_w_cr02h[i];
  end
  `CCV_ASSERT(mig_rs_warp, !(rs_can_cr02h && e_w_cr02h != rs_w_cr02h))
  // The outputs' flops agree with what they stand for.
  `CCV_ASSERT(mig_rs_oflops, rsc_o_cr02h == rs_can_cr02h && (!rs_can_cr02h || e16_o_cr02h == e_16_cr02h))
  // Row 16 is the last of a restore: nothing of the warp follows it.
  `CCV_ASSERT(mig_rs_last, !(rs_l16_cr04h && rs_v_cr04h && rs_v_cr03h))
  // A restore map names no zero register, GPR row or predicate (A-64; RA rev
  // 140 (7)), and no row twice (TI-25).
  logic map_bad_cr01h;
  always_comb begin
    map_bad_cr01h = 1'b0;
    for (int q = 0; q < NP; q++) map_bad_cr01h |= mp_cr01h[q*WP +: WP] == WP'(ccv_prov_pkg::CCV_P_PRED_ZERO);
    for (int a = 0; a < NG; a++) begin
      map_bad_cr01h |= mg_cr01h[a*WR +: WR] == ZROW;
      for (int b = 0; b < a; b++) map_bad_cr01h |= mg_cr01h[a*WR +: WR] == mg_cr01h[b*WR +: WR];
    end
  end
  `CCV_ASSERT(mig_restore_map, !(mrxv_cr01h && md_cr01h && map_bad_cr01h))

endmodule
`undef CCV_CLK
`undef CCV_RST
