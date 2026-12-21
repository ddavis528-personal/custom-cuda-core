//===-- ooe_rename.sv - OOE rename: the go, Rename 1 and 2, the free lists ---===//
//
// Spec: the design doc's Rename's go decision and Stage boundaries (OA-21,
//       OA-22; Rename 1, OI-67, OOE doc rev 285); docs/ooe-rtl-plan.md,
//       ooe_rename, slices 4, 5 and 7 (its first step and 7c).
//
// Rename's go and its first stage, assembled. ooe_go takes, from decq's
// output register and rename's registered state, each warp's prefix and the
// lanes, and counts every candidate's writers before it in lane order. In
// the same cycle (Rename 1: the model's rename_stages 3) one ooe_headrd per
// slot reads that slot's heads through the pending group, ooe_ren1 picks
// the lanes, each with its name index and each read's in-group writer as a
// lane, and the Rename 1 register captures them beside the free lists'
// heads. The free lists are this module's (OI-67 (3)): their request is the
// go's count of taken writers, which reads decq's payload, so it cannot
// leave rename without a through path. ooe_ren1n binds the names from the
// Rename 1 register for what reads it next: the pending group (ooe_rat's
// write ports and the heads' reads) and Rename 2.
//
// Rename 2 (slice 7c) reads the Rename 1 register: ooe_rendep looks up each
// uop's producers and registers its RS rows by allocation port, and the
// Rename 2 register holds the group for Rename 3: ooe_prodmap's record of
// its names and codes, and ooe_rs's allocation request. Ports are packed per
// class in lane order, a masked load's copy on the RCU port after its main
// (as ooe_rendep, ooe_prodmap and ooe_rs number them). A lane with neither
// class bit (an exit, a decode fault) takes no RS entry. A lane carries its
// decode-time attributes (c_x: the reads it makes and its bypass fields)
// from its head, as decq gives them.
//
// Not yet here (slice 7's next steps): rename's pool and floor registers
// and its counters (ooe_rencred), so the go's pool, floors and ROB terms
// are ports; restore-allocate's writes and atomics (asserted absent); the
// narrow allocator (slice 6): names are whole rows.
//
// Clock gating: the Rename 1 register's payload is clocked while some slot
// had a head (ooe_go's registered sel, a superset of a take), the Rename 2
// register's while Rename 1 holds a lane; their valid bits every cycle. The
// reference is the model: test/ooe/rename_tb.cpp.
//
// Reset line: the go's, the free lists', ooe_rendep's and ooe_prodmap's own;
// the Rename 1 and 2 registers' valid bits clear.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`include "ooe_pl.svh"
`include "ooe_conf.svh"
`define CCV_CLK ooe_core_clk
`define CCV_RST rst_r01h

module ooe_rename #(
  parameter int S  = 4,                  // tier-1 slots (CCV_TIER1_WARPS)
  parameter int R  = 4,                  // rename width (CCV_ISSUE_WIDTH)
  parameter int PA = 9,                  // admission bits a head
  parameter int LU = 5,                  // an unmet floor's width
  parameter int LB = 6,                  // a ROB run's width
  parameter int LT = 3,                  // a cycle's retirements' width
  parameter int C  = 4,                  // checkpoints per slot (CCV_P_BR_CKPTS)
  parameter int NG = 192,                // GPR rows (CCV_P_PHYS_REGS)
  parameter int NP = 48,                 // predicate names (CCV_P_PRED_REGS)
  parameter int GW = 10,                 // GPR name: row and position
  parameter int PW = 6,                  // predicate name (CCV_P_W_PHYS_PRED)
  parameter int FB = 8,                  // a free list's candidate buffer
  parameter int FK = 4,                  // its refill banks
  parameter int NS = 4,                  // GPR row sections: 4 the narrow allocator (slice 6, OI-81), 0 whole rows
  parameter int FR = 0,                  // with NS: every register a whole row (AR-24's interim, full_rows)
  parameter int FS = 1,                  // free sources the free lists OR: the four per-warp ROBs in the stage (OA-24)
  parameter int AG = 16,                 // architectural GPRs a slot (CCV_GPRS)
  parameter int AP = 4,                  // and predicates (CCV_PREDS)
  parameter int MQ = 4,                  // restores queued at most: RAU's outstanding (CCV_RAU_MIG_MAX)
  parameter int FLG = 16,                // a slot's GPR rename floor (CCV_P_REN_FLOOR)
  parameter int CLG = 64,                // and ceiling (CCV_P_REN_CEIL)
  parameter int FLP = 4,                 // predicates' (CCV_P_PRED_REN_FLOOR)
  parameter int CLP = 20,                // (CCV_P_PRED_REN_CEIL)
  parameter int F  = 4,                  // ooe_rs's prompt free count, per class (TI-19's cap)
  parameter int N  = 62,                 // RS entries (CCV_P_RS_RCU + CCV_P_RS_MIU)
  parameter int NR = 30,                 // RS RCU entries (CCV_P_RS_RCU)
  parameter int NU = 8,                  // lat_class codes
  parameter int G  = 8,                  // bypass groups (CCV_P_BYP_GROUPS)
  // ooe_rendep's code table (its CT; rendep-params.py's at today's parameters).
  parameter logic [2*NU*G*G-1:0] CT = 1024'hffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff3ffffffff1fff4ffffffffffffffffffffffffffffffff,
  localparam int H  = 2 * R - 1,
  localparam int NC = S * R,
  localparam int GR = $clog2(NG),
  localparam int PR = $clog2(NP),   // a predicate free list entry's index (its candidates' rows)
  localparam int NSB = (NS > 0) ? NS : 1,   // section port widths when NS is 0
  localparam int GNK = (NS > 0) ? 2 : 1,    // the GPR free list's candidates a slot
  localparam int NN = NG << (GW - GR),   // GPR names: rows by positions
  localparam int LS = (S > 1) ? $clog2(S) : 1,
  localparam int LC = (C > 1) ? $clog2(C) : 1,
  localparam int MW = 16 * GW + 4 * PW,
  localparam int XM = 6 * R + 2,
  localparam int LX = $clog2(XM + 1),
  localparam int XW = 21,                // a head's Rename 2 attributes (c_x)
  localparam int XL = XW + 3,            // a lane's: and its class bits (RS, MIU, copy)
  localparam int FW = 130,               // a head's fill payload (ooe_ren2's)
  localparam int XF = XL + 11,           // what ooe_ren1 carries a lane: the attributes, widths and c_wset
  localparam int LA = $clog2(R + 1),     // an allocation count
  localparam int LR = (R > 1) ? $clog2(R) : 1,   // a lane's rank among its slot's lanes
  localparam int TW = LS + LR,           // a port's ROB tag: {slot, rank}
  localparam int P  = 2 * R,             // RS allocation ports: R RCU, then R MIU
  localparam int LP = $clog2(P),
  localparam int W  = $clog2(N),
  localparam int CW = 2 * G,
  // The free lists' frees by owner: each slot's a carry-save pair of
  // counts (ooe_freelist's LT).
  localparam int GLT = $clog2(NG + 1),
  localparam int PLT = $clog2(NP + 1),
  // The counters' widths: RS room per class and free names, each with a
  // lagged take on it (R more), and each slot's floor and ceiling
  // remainders, signed.
  localparam int NM = N - NR,
  localparam int CR = $clog2(NR + R + 1),
  localparam int CM = $clog2(NM + R + 1),
  localparam int CG = $clog2(NG + R + 1),
  localparam int HW = $clog2(AG + CLG + 1) + 2,
  localparam int LRF = $clog2(NR + 1),
  localparam int LMF = $clog2(NM + 1),
  localparam int RP2 = 1 << $clog2(R)    // R, padded to a power of 2
) (
  input  logic              ooe_core_clk,
  input  logic              ooe_rst_r00h,
  // decq's output register: each slot's heads, their admission bits, and
  // the first R's rename fields (bit h * S + s: slot s's head h).
  input  logic [S*H-1:0]    hv_cq01h,
  input  logic [S*H*PA-1:0] ha_cq01h,
  input  logic [NC*3*4-1:0] c_src_cq01h,
  input  logic [NC*4-1:0]   c_dst_cq01h,
  input  logic [NC*2-1:0]   c_pguard_cq01h,
  input  logic [NC*2-1:0]   c_pdst_cq01h,
  input  logic [NC*2*2-1:0] c_pq_cq01h,
  input  logic [NC-1:0]     c_br_cq01h,
  input  logic [NC*LC-1:0]  c_ckpt_cq01h,
  // And each head's Rename 2 attributes: bit 0 an atomic, 1 the copy reads
  // the guard, 2 its consumer group is none (RCU executes it), 3 no bypass
  // as a producer, 4-7 the GPR reads (src0..2, the merge source), 8 it reads
  // its guard, 9 the predicate-logic sources, 10 the predicate merge, 11-13
  // its consumer group, 14-16 its lat_class, 17-19 its bypass group, 20
  // its main's wake is speculative (an L1-contracted global load: its RS
  // row's timer kind, OA re:OI-104).
  input  logic [NC*XW-1:0]  c_x_cq01h,
  // A chwidth or chwidth.multi sibling: its destination's width is the one
  // it sets (AR-24 (d), TI's rev 185), from decq's payload.
  input  logic [NC-1:0]     c_wset_cq01h,
  input  logic [NC*2-1:0]   c_wnew_cq01h,
  // Each head's fill payload, for its ROB entry (ooe_ren2's, OA 622):
  // pc[47:32], pc[31:1], the group mask, imm, ilen, pred_taken, ret,
  // mem_kind; decq's fill read, the cycle after the take (OA 624-626), per
  // candidate h * S + s: slot s's taken entry at position h.
  input  logic [NC*FW-1:0]  c_fl_cq03h,
  // Each slot's committed width table (OI-57, AR-24 (d)): its next value,
  // a cycle after its lead (a chwidth's or sibling's retire, a launch or a
  // restore-allocate; the ROB's, until it is built).
  input  logic [S-1:0]      cwl_cq00h,
  input  logic [S*32-1:0]   cwd_cq01h,
  // The go's other inputs (the ROB's registers, until it is built), and
  // its leads.
  input  logic [S*LB-1:0]   run_cq01h,
  input  logic [S-1:0]      reach_cq01h,
  input  logic [S*LT-1:0]   ret_cq01h,
  input  logic [S-1:0]      hold_l_cq00h,
  input  logic [S-1:0]      sq_l_cq00h,
  input  logic [S-1:0]      dq_ev_cq01h,
  input  logic [S-1:0]      rob_en_cq01h,
  // Each slot occupied (its warp resident, the slot state's register), and
  // ooe_rs's frees per class (TI-19; OA-644 (A)): this cycle's
  // confirmations, which this module counts up to F a class through
  // ooe_conf from ooe_rs's cn and cy and ooe_wake's fin, and last cycle's
  // frees past that count (flr, flm), ooe_rs's registers.
  input  logic [S-1:0]      occ_cq01h,
  input  logic [S-1:0]      occ_l_cq00h,    // its lead, the next cycle's
  input  logic              rsf_l_cq00h,    // some RS free next cycle (below): the counters' lead
  input  logic [N-1:0]      cn_cq01h,       // ooe_rs: confirms now
  input  logic [N-1:0]      cy_cq01h,       // ooe_rs: confirms if final
  input  logic [N-1:0]      fin_cq01h,      // ooe_wake: final
  input  logic [LRF-1:0]    flr_cq01h,
  input  logic [LMF-1:0]    flm_cq01h,
  // ooe_rat's speculative maps.
  input  logic [S*MW-1:0]   rat_cq02h,
  // ooe_rat's capture of the group before last, written into its maps at
  // this edge (OI-83 (b)): the heads' reads take it under the pending group.
  input  logic [R-1:0]      po_v_cq02h,
  input  logic [R*LS-1:0]   po_slot_cq02h,
  input  logic [R*4-1:0]    po_dst_cq02h,
  input  logic [R-1:0]      po_gwe_cq02h,
  input  logic [R*GW-1:0]   po_gname_cq02h,
  input  logic [R*2-1:0]    po_pdst_cq02h,
  input  logic [R-1:0]      po_pwe_cq02h,
  input  logic [R*PW-1:0]   po_pname_cq02h,
  // The free lists' frees (the retire stage's register) and their leads,
  // per source (source f's at f * the width).
  input  logic [FS-1:0]     gfree_l_cq00h,
  input  logic [FS*NG-1:0]  gfree_cq01h,
  input  logic [FS*NG*NSB-1:0] gfree_sec_cq01h,   // NS > 0: the GPR sections freed, row r's at r * NS (in place of gfree)
  input  logic [FS-1:0]     pfree_l_cq00h,
  input  logic [FS*NP-1:0]  pfree_cq01h,
  // The take, to decq (deq_t, deq_sel) and ooe_rat (tk).
  output logic [S*R-1:0]    take_cq02h,
  // Each slot's ROB allocation: how many entries the take allocates.
  output logic [S*LA-1:0]   al_n_cq02h,
  output logic [S-1:0]      sel_cq02h,
  // ooe_rs's registered grant: the entries the group in Rename 3 took at
  // the last edge, by port.
  input  logic [P-1:0]      gnt_v_cq03h,
  input  logic [P*W-1:0]    gnt_idx_cq03h,
  // The Rename 1 register, as ooe_rat's write ports read it, the names bound.
  output logic [R-1:0]      q_v_cq03h,
  output logic [R*LS-1:0]   q_slot_cq03h,
  output logic [R*4-1:0]    q_dst_cq03h,
  output logic [R-1:0]      q_gwe_cq03h,
  output logic [R*GW-1:0]   q_gname_cq03h,
  output logic [R*2-1:0]    q_pdst_cq03h,
  output logic [R-1:0]      q_pwe_cq03h,
  output logic [R*PW-1:0]   q_pname_cq03h,
  output logic [R-1:0]      q_br_cq03h,
  output logic [R*LC-1:0]   q_ckpt_cq03h,
  // Each lane's width codes (AR-24 (d)): src0..2's and the destination's,
  // 2 bits each, from the committed table at rename.
  output logic [R*8-1:0]    q_w_cq03h,
  // Rename 2's fills to the ROBs (ooe_ren2: the lanes two cycles after the
  // take, ooe_rob_w's fl_*), and their leads.
  output logic              fl_l_cq03h,
  output logic              fl_brl_cq03h,
  output logic [R-1:0]      fl_v_cq04h,
  output logic [S*R-1:0]    fl_m_cq04h,
  output logic [R-1:0]      fl_mem_cq04h,
  output logic [R*2-1:0]    fl_rs_cq04h,
  output logic [R-1:0]      fl_gwe_cq04h,
  output logic [R*4-1:0]    fl_dst_cq04h,
  output logic [R*GW-1:0]   fl_gname_cq04h,
  output logic [R*GW-1:0]   fl_gold_cq04h,
  output logic [R*NSB-1:0]  fl_gsec_cq04h,
  output logic [R-1:0]      fl_pwe_cq04h,
  output logic [R*2-1:0]    fl_pdst_cq04h,
  output logic [R*PW-1:0]   fl_pname_cq04h,
  output logic [R*PW-1:0]   fl_pold_cq04h,
  output logic [R-1:0]      fl_pfree_cq04h,
  output logic [R-1:0]      fl_br_cq04h,
  output logic [R*LC-1:0]   fl_ckpt_cq04h,
  output logic [R-1:0]      fl_ptaken_cq04h,
  output logic [R-1:0]      fl_ret_cq04h,
  output logic [R*32-1:0]   fl_gmask_cq04h,
  output logic [R*48-1:0]   fl_pcn_cq05h,   // a cycle after the other fill fields (OA 626)
  output logic [R*48-1:0]   fl_tgt_cq05h,
  output logic [R*16-1:0]   fl_pchi_cq04h,
  output logic [R*NSB-1:0]  fl_gnsec_cq04h,
  output logic [R-1:0]      fl_palloc_cq04h,
  output logic [R-1:0]      fl_store_cq04h,
  output logic [R-1:0]      fl_wc_cq04h,     // piece (h): a width commit, and its width
  output logic [R*2-1:0]    fl_wv_cq04h,
  // Rename 3, to ooe_rs: the allocation request by port (its lead, the
  // request's D) and the rows (ooe_rendep's stage register).
  output logic [P-1:0]      req_l_cq03h,
  output logic [P-1:0]      req_cq04h,
  output logic [P-1:0]      row_prod_cq04h,
  output logic [P*N-1:0]    row_dep_cq04h,
  output logic [2*P*N-1:0]  row_code_cq04h,
  output logic [2*P-1:0]    akind_cq04h,   // each port's timer kind and latency class (OA, re:OI-104)
  output logic [3*P-1:0]    acls_cq04h,
  output logic [P*P-1:0]    grp_dep_cq04h,
  output logic [2*P*P-1:0]  grp_code_cq04h,
  output logic [P*P-1:0]    prv_dep_cq04h,
  output logic [2*P*P-1:0]  prv_code_cq04h,
  // Each port's ROB entry (piece (g), OA 631): its slot, and its lane's
  // rank among the group's lanes of that slot, as ooe_rob_w's fills land;
  // ooe_rs adds the ROB's allocation base. Payload, read with the request.
  output logic [P*TW-1:0] tg_cq04h,
  // Each port's home issue slot, with the request, and RS entry
  // (ooe_ent_t) a cycle later (OA-643 (A)), ooe_ren2's (piece (a), OA 642); from each slot's warp, ctaid
  // and warp_in_cta, ooe_slot's levels while the slot holds its warp.
  input  logic [S*5-1:0]    swarp_cq03h,
  input  logic [S*32-1:0]   sctaid_cq03h,
  input  logic [S*5-1:0]    swic_cq03h,
  output logic [P*OOE_PL_EW-1:0] pay_cq05h,
  // The restore-allocate (OI-41, OI-427): each slot ooe_slot loads by one
  // (rsl) or releases (rel); ooe_ratmap's read of its warp's parked layout
  // (pk_v, its slot, each GPR's position and width); to ooe_rat, the slot
  // whose lanes write a cycle on (rstl) and each lane a restore's (q_rst:
  // both maps); to ooe_ratmap, a slot whose maps hold its every write (rq).
  input  logic [S-1:0]      rsl_cq02h,
  input  logic              rsl_l_cq01h,   // rsl's lead (ooe_slot): the queue's gate (CG-5)
  input  logic [S-1:0]      rel_cq02h,
  input  logic [S-1:0]      pk_l_cq01h,    // pk_v's lead by slot (ooe_ratmap): the layout table's gate
  input  logic              pk_v_cq02h,
  input  logic [LS-1:0]     pk_s_cq02h,
  input  logic [AG*2-1:0]   pk_pos_cq02h,
  input  logic [AG*2-1:0]   pk_w_cq02h,
  output logic [S-1:0]      rstl_cq02h,
  output logic [R-1:0]      q_rst_cq03h,
  output logic [S-1:0]      rq_cq02h,
  // Last of the list (the home ports, above): lint reads a port before an
  // `ifdef only with a port after it.
  output logic [P*9-1:0]    home_cq04h
`ifdef CCV_CHECK_RENAME
  // Read only by test/ooe/rename_tb.cpp (CCV_CHECK_RENAME, its own, as the
  // free lists keep CCV_CHECK for theirs): Rename 1's reads, which only
  // Rename 2 reads in the design.
  ,
  output logic [R*4*GW-1:0] q_g_cq03h,      // src0..2, the old destination
  output logic [R*4*PW-1:0] q_p_cq03h,      // guard, old destination, q0, q1
  // The counters' on-time values, which the model's go reads (each lagged
  // counter less its lagged take), and what the go reads of them.
  output logic [4*8-1:0]    chk_cred_cq04h, // RS RCU, RS MIU, GPR names, predicate names
  output logic [S*LU-1:0]   chk_unmet_g_cq04h,
  output logic [S*LU-1:0]   chk_unmet_p_cq04h,
  output logic [S*LU-1:0]   chk_room_g_cq04h,
  output logic [S*LU-1:0]   chk_room_p_cq04h,
  // Controls: the pool's correction dropped (no lagged take subtracted),
  // or the names' older take, which their pool register takes (OA's rev
  // 219); the go reading the unmet on time, or the registered unmet with
  // no last take subtracted (OI-134).
  input  logic              ctl_notq,
  input  logic              ctl_notq2,
  input  logic              ctl_unow,
  input  logic              ctl_nolt,
  input  logic              ctl_norq,       // the go's room read with no lagged take subtracted (u_go.room)
  input  logic              ctl_pels,       // the go's pool change lead cut off (u_go.pool_en)
  input  logic              ctl_noprv,      // ooe_rendep's G-1 hits dropped from prv_dep (OA-496)
  input  logic              ctl_pwd,        // the pending group's valid dropped from the reads (pw-drop, OA 509)
  input  logic              ctl_pnl,        // Rename 2's register skips every other group (pn-late, pn_bound)
  input  logic              ctl_posk,       // the reads ignore the captured group every other cycle (po-skip, po_seen, OA 523)
  input  logic              ctl_pst,        // Rename 2's MIU ports 0 and 1 swap payloads (port-steer, piece (a))
  input  logic              ctl_rslw,       // a restore-allocate takes one GPR and one predicate a cycle (restore-slow, V-64)
  input  logic              ctl_rpkl,       // a restore-allocate's parked layout lost: every GPR whole, at 0 (park-lost)
  input  logic              ctl_notqa,      // the older take counts a restore's rows as a go take (no-tqa)
  input  logic              ctl_rkep,       // a queued restore survives its slot's release (restore-kept, OA 705 (2))
  input  logic              ctl_rbl,        // the go's rbusy a cycle late (rbusy-late, rbusy_no_take, OA 709 (B)(i))
  input  logic              ctl_nopb,       // the front's arriving layout read from the table, not bypassed (no-pk-byp, pks_not_read_written, OA 709 (B)(ii))
  input  logic              ctl_rscd,       // ooe_ren1n not told a lane is a restore's: it names it from a candidate (restore-cand, restore_name/restore_no_rt, OA 709 (B)(iii))
  input  logic              ctl_rstd,       // rstl dropped (rstl-drop, rstl_exact, OA 709 (B)(v))
  input  logic              ctl_rsrt,       // a restore lane returns a row unused (restore-rt, restore_no_rt, OA 709 (B)(iii))
  input  logic              ctl_rqlt,       // the map request a cycle late (rq-late, the bench's restore map request check, OA 709 (B)(v))
  input  logic              ctl_fo2,        // the front written two-hot (front-two-hot, front_one_hot: the one-hot select's control, OA 717 (c))
  input  logic              ctl_rlst        // a ready front starts a cycle late (restore-late-start, restore_starts and the bench's queue wait, OA 720)
`endif
);

  logic rst_r01h;
  always_ff @(posedge ooe_core_clk) rst_r01h <= ooe_rst_r00h;

  // -- The go ---------------------------------------------------------------
  // Its pool registers and their corrections, the floors and rooms, from
  // rename's counters (below).
  logic [4*LX-1:0]    px_cq04h;
  (* keep *) logic [4*(R+1)-1:0] pl_cq03h;   // tq_*'s copy for the go alone (OI-207's register loop)
  logic [4*(R+1)-1:0] pl_nx_cq02h;
  logic [S*LU-1:0]    unmet_g_cq04h, unmet_p_cq04h, room_g_cq04h, room_p_cq04h;
  logic [S*LU-1:0]    ug_go_cq05h, up_go_cq05h;   // the go's: the registered unmet less the last take (OI-134)
  logic               pool_en_cq04h;
  logic [R-1:0]      lane_v_cq02h;
  logic [R*NC-1:0]   lane_c_cq02h;
  logic [NC*2*R-1:0] wb_cq02h;
  logic [2*R-1:0]    wt_cq02h;
  logic [2*R-1:0]    fwt_cq02h;   // the free lists' requests: the go's, or a restore-allocate's (below)
  logic              rbusy_l_cq02h;   // a restore-allocate's lanes next cycle (below)
  logic              rbg_cq02h;       // the go's rbusy (rbusy-late: a cycle late)
`ifdef CCV_CHECK_RENAME
  logic              rbd_cq02h;
  always_ff @(posedge ooe_core_clk) rbd_cq02h <= rbusy_l_cq02h;
  assign rbg_cq02h = ctl_rbl ? rbd_cq02h : rbusy_l_cq02h;
`else
  assign rbg_cq02h = rbusy_l_cq02h;
`endif
  ooe_go #(.S(S), .R(R), .PA(PA), .LU(LU), .LB(LB), .LT(LT)) u_go (
    .ooe_core_clk, .ooe_rst_r00h, .hv_cq01h, .ha_cq01h, .px_cq01h(px_cq04h), .pl_cq02h(pl_cq03h),
    .unmet_g_cq01h(ug_go_cq05h), .unmet_p_cq01h(up_go_cq05h), .room_g_cq01h(room_g_cq04h),
    .room_p_cq01h(room_p_cq04h), .run_cq01h,
    .reach_cq01h, .ret_cq01h, .hold_l_cq00h, .rbusy_l_cq00h(rbg_cq02h), .sq_l_cq00h, .dq_ev_cq01h, .rob_en_cq01h,
    .pool_en_cq01h(pool_en_cq04h), .take_cq02h, .sel_cq02h, .lane_v_cq02h, .lane_c_cq02h, .wb_cq02h, .wt_cq02h);
  // Each slot's allocation count: its take, a thermometer, counted.
  always_comb
    for (int s = 0; s < S; s++) begin
      al_n_cq02h[s * LA +: LA] = '0;
      for (int r = 0; r < R; r++)
        if (take_cq02h[s * R + r]) al_n_cq02h[s * LA +: LA] = LA'(r + 1);
    end

  // -- The free lists ---------------------------------------------------------
  logic [R-1:0]    galv_cq02h, palv_cq02h;
  logic [R*GR-1:0] galloc_cq02h;
  logic [R*PW-1:0] palloc_cq02h;
  logic [$clog2(FB+1)-1:0] gavail_cq02h, pavail_cq02h;   // the counts rename sees: the go's pool, from slice 7's counters
  // Each port's owner, the slot of the lane its entry goes to (Rename 1's
  // lanes, below), and the frees the free lists count by owner.
  logic [R*LS-1:0] gown_cq02h, pown_cq02h;
  logic [S*2*GLT-1:0] gfsp_cq03h;
  logic [S*2*PLT-1:0] pfsp_cq03h;
  // The free lists' candidates: the GPR rows' home candidates (NS > 0),
  // read by Rename 2's names; the predicates' unread.
  logic [S*GNK-1:0]           gcv_cq02h;
  logic [S-1:0]               pcv_cq02h, gcs_cq02h, pcs_cq02h;
  logic [S*GNK*GR-1:0]        gcr_cq02h;
  // As Rename 2's names take them: two a slot, none when NS is 0.
  logic [S*2-1:0]             ncv_cq02h;
  logic [S*2*GR-1:0]          ncr_cq02h;
  if (NS > 0) begin : g_nc
    assign ncv_cq02h = gcv_cq02h;
    assign ncr_cq02h = gcr_cq02h;
  end else begin : g_nonc
    assign ncv_cq02h = '0;
    assign ncr_cq02h = '0;
  end
  logic [S*PR-1:0]            pcr_cq02h;
  logic [R-1:0]      l_v_cq02h, l_gwe_cq02h, l_pwe_cq02h, l_br_cq02h;
  logic [R*XL-1:0]   l_x_cq02h;
  logic [R*XF-1:0]      l_xw_cq02h;
  logic [R*10-1:0]      l_w_cq02h;
  logic [R-1:0]         l_ws_cq02h;      // a width commit (c_wset), for the ROB fill (piece (h))
  logic [R-1:0]    sa_v_cq03h, rt_v_cq03h;
  logic [R*GR-1:0] sa_row_cq03h, rt_row_cq03h;
  logic [R*NSB-1:0] sa_sec_cq03h;
  // Each lane's leads to the free list: it writes a GPR (its sections next
  // cycle), and it is narrow (it may return its row next cycle).
  logic [R-1:0] sal_cq02h, rtl_cq02h;
  for (genvar l = 0; l < R; l++) begin : g_sal
    assign sal_cq02h[l] = NS != 0 && l_v_cq02h[l] && l_gwe_cq02h[l];
    assign rtl_cq02h[l] = NS != 0 && FR == 0 && l_v_cq02h[l] && l_gwe_cq02h[l] && !l_x_cq02h[l * XL + 3] &&
                          l_w_cq02h[l * 10 + 6 +: 2] != 2'd0;
  end
  ooe_freelist #(.N(NG), .A(R), .B(FB), .K(FK), .S(S), .NS(NS), .FS(FS)) u_gfree (
    .ooe_core_clk, .ooe_rst_r00h, .alloc_req_cq01h(fwt_cq02h[0 +: R]), .free_l_cq00h(gfree_l_cq00h),
    .free_mask_cq01h(gfree_cq01h), .own_slot_cq01h(gown_cq02h), .alloc_v_cq02h(galv_cq02h),
    .alloc_idx_cq02h(galloc_cq02h), .avail_cq02h(gavail_cq02h), .fsp_cq03h(gfsp_cq03h),
    // Sections (NS > 0; OI-81, OI-82): the retire stage's section frees,
    // Rename 2's allocations and returns, and the home candidates.
    .free_sec_cq01h(gfree_sec_cq01h), .sa_l_cq00h(sal_cq02h), .rt_l_cq00h(rtl_cq02h), .sa_v_cq01h(sa_v_cq03h),
    .sa_row_cq01h(sa_row_cq03h), .sa_sec_cq01h(sa_sec_cq03h), .rt_v_cq01h(rt_v_cq03h), .rt_row_cq01h(rt_row_cq03h),
    .cand_v_cq02h(gcv_cq02h), .cand_row_cq02h(gcr_cq02h), .cand_same_cq02h(gcs_cq02h));
  ooe_freelist #(.N(NP), .A(R), .B(FB), .K(FK), .S(S), .FS(FS)) u_pfree (
    .ooe_core_clk, .ooe_rst_r00h, .alloc_req_cq01h(fwt_cq02h[R +: R]), .free_l_cq00h(pfree_l_cq00h),
    .free_mask_cq01h(pfree_cq01h), .own_slot_cq01h(pown_cq02h), .alloc_v_cq02h(palv_cq02h),
    .alloc_idx_cq02h(palloc_cq02h), .avail_cq02h(pavail_cq02h), .fsp_cq03h(pfsp_cq03h),
    // Sections: none yet (whole rows until Rename 2's narrow lanes, OI-81).
    .free_sec_cq01h('0), .sa_l_cq00h('0), .rt_l_cq00h('0), .sa_v_cq01h('0), .sa_row_cq01h('0), .sa_sec_cq01h('0),
    .rt_v_cq01h('0), .rt_row_cq01h('0), .cand_v_cq02h(pcv_cq02h), .cand_row_cq02h(pcr_cq02h), .cand_same_cq02h(pcs_cq02h));

  // -- The restore-allocate (OI-41, OI-427) -----------------------------------
  // A slot ooe_slot loads by a restore-allocate (rsl) waits in arrival order
  // (rq_s; ra: i arrived before j), arrivals together lowest slot first, as
  // the model's restore queue; a release drops it. ooe_ratmap reads each
  // one's parked layout, the asked lowest first, one a cycle (its rpd), the
  // result (pk) two edges after the pick: mirrored here (mpd, and each
  // slot's phase ph: 1 read, 2 its layout here), so a slot is ready from
  // flops the cycle its layout arrives. The oldest waiting slot is the
  // front; ready, it takes its registers through rename's ports while the
  // go stalls (rbusy, the go's lead, a cycle ahead): GPR k at port k while
  // k < the GPRs left (rg) and the GPR free list offers ports 0..k,
  // predicates the same (rp); each GPR a fresh row at its parked position,
  // of its parked width (sections secMask). Each slot's layout is kept
  // (pks, a table) until its lanes; in the cycle it arrives the front's
  // first lanes take it from the input. The last lanes start ooe_ratmap's
  // map (rq) two edges on (rc), once ooe_rat's committed maps hold them.
  localparam int BND = (AG + R - 1) / R + 1;   // V-64's bound (AG >= AP)
  (* keep *) logic [S-1:0]   rq_s_cq02h;   // copied for rstl (rq_o): kept apart (NGD-7)
  (* keep *) logic [S*S-1:0] ra_cq02h;     // and ra_o
  logic [S-1:0]     mpd_cq02h, mqa_cq02h, mpk_cq02h, fo_cq02h, rdy_cq02h;
  logic [S*2-1:0]   ph_cq02h, rc_cq02h;
  (* keep *) logic [4:0] rg_cq02h, rgc_cq02h;   // the count left, and a copy for the ports' chain and fin
  (* keep *) logic [2:0] rp_cq02h, rpc_cq02h;
  logic [3:0]       vt_cq02h;
  logic             act_cq02h, byp_cq02h, fin_cq02h, frl_cq02h;
  logic             rb_cq02h;        // a queued slot is ready (go's rbusy, flopped): the lanes' select
  logic             rsll_cq02h;      // rsl's lead, flopped
  logic [S-1:0]     pkl_cq02h;       // pk_v's lead by slot, flopped
  logic [LS-1:0]    fs_cq02h;
  logic [R-1:0]     gl_cq02h, pl_cq02h;
  logic [4:0]       ng_cq02h;
  logic [2:0]       np_cq02h;
  // The mirror's pick: the lowest of the waiting and the asked.
  always_comb begin
    mqa_cq02h = mpd_cq02h | rsl_cq02h;
    mpk_cq02h = '0;
    for (int i = S - 1; i >= 0; i--)
      if (mqa_cq02h[i]) mpk_cq02h = S'(1) << i;
  end
  // The front: the queued slot no other queued one arrived before. fo is a
  // flop, written beside the queue from its next state (below); front_of
  // gives the same from the queue's flops, which front_flopped holds it to.
  function automatic logic [S-1:0] front_of(input logic [S-1:0] q, input logic [S*S-1:0] a);
    for (int i = 0; i < S; i++) begin
      front_of[i] = q[i];
      for (int j = 0; j < S; j++)
        if (j != i && q[j] && a[j * S + i]) front_of[i] = 1'b0;
    end
  endfunction
  `CCV_ASSERT(front_flopped, fo_cq02h == front_of(rq_s_cq02h, ra_cq02h))
  always_comb begin
    fs_cq02h = '0;
    for (int i = 0; i < S; i++)
      rdy_cq02h[i] = ph_cq02h[i * 2 +: 2] == 2'd2;
    for (int i = S - 1; i >= 0; i--)
      if (fo_cq02h[i]) fs_cq02h = LS'(i);
  end
`ifdef CCV_CHECK_RENAME
  // restore-late-start: the front starts only once it was ready the cycle
  // before, a cycle late (OA 720's control).
  // Held to the CG and RST rules (OA 721 (b)): enabled only when it changes.
  logic [S-1:0] frd_cq02h;
  logic         frd_en_cq02h;
  assign frd_en_cq02h = (fo_cq02h & rdy_cq02h) != frd_cq02h;
  always_ff @(posedge ooe_core_clk)
    if (rst_r01h) frd_cq02h <= '0;
    else if (frd_en_cq02h) frd_cq02h <= fo_cq02h & rdy_cq02h;
  assign act_cq02h = (fo_cq02h & rdy_cq02h & (ctl_rlst ? frd_cq02h : '1)) != '0;
`else
  assign act_cq02h = (fo_cq02h & rdy_cq02h) != '0;
`endif
  // OA 720 (OA 605 (4)): the queue holds at most MQ restores, RAU's
  // outstanding, and is work-conserving: a ready front starts that cycle,
  // so V-64's count (vt, from the front's first lane) is the restore's
  // whole time from its start, and the bench holds its wait in the queue
  // to (MQ - 1) x BND.
  // The bench's alone (no formal flow reads ooe_rename), as the grant
  // checks below: chformal drops them before synthesis, but the count's
  // cone still left ABC mapping po_dst_cq02h 0.3 NGD deeper, past its
  // stage; under the define the netlist is the one before (OA 721 (a)).
`ifdef CCV_CHECK_RENAME
  `CCV_ASSERT(restore_q_depth, 32'($countones(rq_s_cq02h)) <= MQ)
  `CCV_ASSERT(restore_starts, (fo_cq02h & rdy_cq02h) == '0 || act_cq02h)
`endif
  logic nopb_cq02h;
`ifdef CCV_CHECK_RENAME
  assign nopb_cq02h = ctl_nopb;
  // The children's check controls, at the stage each child reads them
  // (Rename 2's 03 is rename's 04, ooe_rendep's 02 is rename's 04).
  logic ctl_pst_cq04h, ctl_noprv_cq04h;
  assign ctl_pst_cq04h   = ctl_pst;
  assign ctl_noprv_cq04h = ctl_noprv;
`else
  assign nopb_cq02h = 1'b0;
`endif
  assign byp_cq02h = (pkl_cq02h & fo_cq02h) != '0 && !nopb_cq02h;   // the front's layout arrives now (pk_led: pk_v at pk_s)
  assign frl_cq02h = (fo_cq02h & rel_cq02h) != '0;
  `CCV_ASSERT(front_one_hot, $onehot0(fo_cq02h))
  // Its lanes: port k while k is under what is left and its free list
  // offers ports 0..k (restore-slow: one of each a cycle).
  logic rslw_cq02h;
`ifdef CCV_CHECK_RENAME
  assign rslw_cq02h = ctl_rslw;
`else
  assign rslw_cq02h = 1'b0;
`endif
  always_comb begin
    logic gok, pok;
    gok = act_cq02h;
    pok = act_cq02h;
    ng_cq02h = '0;
    np_cq02h = '0;
    for (int k = 0; k < R; k++) begin
      gok = gok && galv_cq02h[k] && 5'(k) < rgc_cq02h && !(rslw_cq02h && k > 0);
      pok = pok && palv_cq02h[k] && 3'(k) < rpc_cq02h && !(rslw_cq02h && k > 0);
      gl_cq02h[k] = gok;
      pl_cq02h[k] = pok;
      if (gok) ng_cq02h = 5'(k + 1);
      if (pok) np_cq02h = 3'(k + 1);
    end
  end
  // rstl, ooe_rat's lead, from copies of the queue's flops (NGD-7: the
  // originals reach the go's rbusy deeper than the output's budget). Lanes
  // come while either list offers port 0 and has a name left (gl and pl
  // ripple from port 0), so rstl is the front, ready, with one of those.
  (* keep *) logic [S-1:0]   rq_o_cq02h, rdy_o_cq02h;
  logic rstd_cq02h;
`ifdef CCV_CHECK_RENAME
  assign rstd_cq02h = ctl_rstd;
`else
  assign rstd_cq02h = 1'b0;
`endif
  (* keep *) logic [S*S-1:0] ra_o_cq02h;
  (* keep *) logic           rgz_o_cq02h, rpz_o_cq02h;   // rg, rp non-zero
  always_comb begin
    logic any0;
    any0 = (galv_cq02h[0] && rgz_o_cq02h) || (palv_cq02h[0] && rpz_o_cq02h);
    for (int i = 0; i < S; i++) begin
      logic f;
      f = rq_o_cq02h[i] && rdy_o_cq02h[i] && any0;
      for (int j = 0; j < S; j++)
        if (j != i && rq_o_cq02h[j] && ra_o_cq02h[j * S + i]) f = 1'b0;
      rstl_cq02h[i] = f && !rstd_cq02h;
    end
  end
  `CCV_ASSERT(rstl_exact, rstl_cq02h == ((gl_cq02h | pl_cq02h) != '0 ? fo_cq02h : '0))
  // The parked layouts: a word a slot, {width, position} a GPR, written as
  // ooe_ratmap's read arrives.
  logic [AG*4-1:0] pks_cq03h [S];
  logic [S-1:0]    pks_en_cq02h;
  logic [AG*4-1:0] pkd_cq02h;
  always_comb
    for (int a = 0; a < AG; a++) pkd_cq02h[a * 4 +: 4] = {pk_w_cq02h[a * 2 +: 2], pk_pos_cq02h[a * 2 +: 2]};
  // The leads, flopped: the gates read only this module's flops (CG-5).
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      rsll_cq02h <= 1'b0;
      pkl_cq02h  <= '0;
    end else begin
      rsll_cq02h <= rsl_l_cq01h;
      pkl_cq02h  <= pk_l_cq01h;
    end
  end
  `CCV_ASSERT(rsl_led, rsl_cq02h == '0 || rsll_cq02h)
  `CCV_ASSERT(pk_led, pkl_cq02h == (pk_v_cq02h ? S'(1) << pk_s_cq02h : S'(0)))
  for (genvar s = 0; s < S; s++) begin : g_pks
    assign pks_en_cq02h[s] = pkl_cq02h[s];
    always_ff @(posedge ooe_core_clk)
      if (pks_en_cq02h[s]) pks_cq03h[s] <= pkd_cq02h;
  end
  // The front's layout: arriving now (its first lanes), else its word.
  logic [AG*4-1:0] fpk_cq02h;
  logic            rdt_cq02h;   // the table read (no bypass)
  assign rdt_cq02h = act_cq02h && !byp_cq02h;
  // The front's stored layout, selected by the one-hot front itself (fo), not
  // by its encoded index: no encode and decode on the restore lanes' path.
  always_comb begin
    fpk_cq02h = '0;
    for (int i = 0; i < S; i++)
      // A row-register table read (CCV-L23's declared table pks_cq03h): the
      // row is selected by the front register's one-hot bit, written as a
      // compare so the lint reads fo_cq02h as the read's index (same logic).
      if (fo_cq02h[i] == 1'b1) fpk_cq02h = fpk_cq02h | pks_cq03h[i];
    if (byp_cq02h) fpk_cq02h = pkd_cq02h;
  end
  `CCV_ASSERT(pks_not_read_written, !(rdt_cq02h && (pks_en_cq02h[fs_cq02h] || (pks_en_cq02h & fo_cq02h) != '0)))
  `CCV_ASSERT(pk_mirror, !pk_v_cq02h || ph_cq02h[pk_s_cq02h * 2 +: 2] == 2'd2)
  // Each lane's registers: GPR AG - rg + k, predicate AP - rp + k; its
  // position and sections (park-lost: every GPR whole, at 0; full rows:
  // whole, at its position, as the model's allocSlice).
  logic rpkl_cq02h;
`ifdef CCV_CHECK_RENAME
  assign rpkl_cq02h = ctl_rpkl;
`else
  assign rpkl_cq02h = 1'b0;
`endif
  // The registers as one-hots a lane rotates (rd1h: GPR AG - rg at bit 0's
  // lane; rp1h: predicate AP - rp), held beside the counts, so a lane's
  // register is wiring off a flop rather than a subtraction from one. They are
  // stored (rd1s, rp1s) with the bit of rg = 0 (rp = 0) inverted, so flops at
  // all zero hold the one-hot of counts at zero, as before the first reset.
  logic [R*4-1:0]   r_dst_cq02h;
  logic [R*2-1:0]   r_pdst_cq02h, r_pos_cq02h;
  logic [R*NSB-1:0] r_sec_cq02h;
  localparam logic [15:0] RD0 = 16'(1) << 4'(AG);   // rd1h at rg = 0
  localparam logic [3:0]  RP0 = 4'(1) << 2'(AP);    // rp1h at rp = 0
  logic [15:0]      rd1h_cq02h, rd1s_cq02h;
  logic [3:0]       rp1h_cq02h, rp1s_cq02h;
  assign rd1h_cq02h = rd1s_cq02h ^ RD0;
  assign rp1h_cq02h = rp1s_cq02h ^ RP0;
  // fin without a count's compare: gl and pl are prefixes (gok ripples from
  // port 0 and stops at the count), so every name left is granted exactly
  // when none is left or the lane at count - 1 is granted; count == k + 1 is
  // the one-hot's bit AG - 1 - k, told from a count of 0 by rgnz (rpnz).
  (* keep *) logic rgnz_cq02h, rpnz_cq02h;   // rg != 0, rp != 0: fin's own copies
  logic fg_cq02h, fp_cq02h;
  always_comb begin
    fg_cq02h = !rgnz_cq02h;
    fp_cq02h = !rpnz_cq02h;
    for (int k = 0; k < R; k++) begin
      if (rgnz_cq02h && rd1h_cq02h[(AG + 15 - k) % 16] && gl_cq02h[k]) fg_cq02h = 1'b1;
      if (rpnz_cq02h && rp1h_cq02h[(AP + 3 - k) % 4] && pl_cq02h[k]) fp_cq02h = 1'b1;
    end
  end
  assign fin_cq02h = act_cq02h && fg_cq02h && fp_cq02h;
  `CCV_ASSERT(fin_by_onehot, fin_cq02h == (act_cq02h && rgc_cq02h == ng_cq02h && rpc_cq02h == np_cq02h))
  logic [R*16-1:0]  rdk_cq02h;
  logic [R*4-1:0]   rpk_cq02h;
  function automatic logic [15:0] rot16(input logic [15:0] x, input int k);
    rot16 = k == 0 ? x : (x << k) | (x >> (16 - k));
  endfunction
  function automatic logic [3:0] rot4(input logic [3:0] x, input int k);
    rot4 = (k % 4) == 0 ? x : (x << (k % 4)) | (x >> (4 - k % 4));
  endfunction
  always_comb
    for (int k = 0; k < R; k++) begin
      logic [3:0] a;
      logic [1:0] pd;
      rdk_cq02h[k * 16 +: 16] = rot16(rd1h_cq02h, k);
      rpk_cq02h[k * 4 +: 4]   = rot4(rp1h_cq02h, k);
      a = '0;
      pd = '0;
      for (int e = 0; e < 16; e++)
        if (rdk_cq02h[k * 16 + e]) a = a | 4'(e);
      for (int e = 0; e < 4; e++)
        if (rpk_cq02h[k * 4 + e]) pd = pd | 2'(e);
      r_dst_cq02h[k * 4 +: 4]  = a;
      r_pdst_cq02h[k * 2 +: 2] = pd;
    end
  always_comb
    for (int k = 0; k < R; k++) begin
      logic [1:0] w, ps;
      logic [3:0] lay;
      lay = '0;
      for (int e = 0; e < 16; e++)
        if (rdk_cq02h[k * 16 + e]) lay = lay | fpk_cq02h[e * 4 +: 4];
      ps = rpkl_cq02h ? 2'd0 : lay[1:0];
      w  = (rpkl_cq02h || FR != 0) ? 2'd0 : lay[3:2];
      r_pos_cq02h[k * 2 +: 2] = ps;
      r_sec_cq02h[k * NSB +: NSB] = NSB'(w == 2'd0 ? 4'hf : w == 2'd1 ? (4'h3 << {ps[1], 1'b0}) : (4'h1 << ps));
    end
  // The free lists' requests: the go's, or the restore's.
  assign fwt_cq02h = wt_cq02h | {pl_cq02h, gl_cq02h};
  `CCV_ASSERT(restore_no_take, !(act_cq02h && wt_cq02h != '0))
  // The next state.
  logic [S-1:0]   rq_nx_cq02h, mpd_nx_cq02h;
  logic [S*S-1:0] ra_nx_cq02h;
  logic [S*2-1:0] ph_nx_cq02h, rc_nx_cq02h;
  logic [S-1:0]   rqi_cq02h;     // the map request, two edges after the last lanes
  logic [S-1:0]   fn_cq02h;   // the slot finished
  logic [S-1:0]   rlq_cq02h;  // the releases the queue drops (OA 705 (2))
`ifdef CCV_CHECK_RENAME
  assign rlq_cq02h = ctl_rkep ? '0 : rel_cq02h;
`else
  assign rlq_cq02h = rel_cq02h;
`endif
  assign fn_cq02h = fin_cq02h ? fo_cq02h : '0;
  always_comb begin
    rq_nx_cq02h  = (rq_s_cq02h | rsl_cq02h) & ~fn_cq02h & ~rlq_cq02h;
    mpd_nx_cq02h = mqa_cq02h & ~mpk_cq02h;
    for (int i = 0; i < S; i++) begin
      for (int j = 0; j < S; j++)
        ra_nx_cq02h[i * S + j] = (rsl_cq02h[i] && rsl_cq02h[j]) ? (i < j)
                               : rsl_cq02h[i] ? 1'b0 : rsl_cq02h[j] ? 1'b1 : ra_cq02h[i * S + j];
      if (mpk_cq02h[i])                                   ph_nx_cq02h[i * 2 +: 2] = 2'd1;
      else if (ph_cq02h[i * 2 +: 2] == 2'd1)              ph_nx_cq02h[i * 2 +: 2] = 2'd2;
      else if (rsl_cq02h[i] || fn_cq02h[i] || rel_cq02h[i]) ph_nx_cq02h[i * 2 +: 2] = 2'd0;
      else                                                ph_nx_cq02h[i * 2 +: 2] = ph_cq02h[i * 2 +: 2];
      rc_nx_cq02h[i * 2 +: 2] = fn_cq02h[i] ? 2'd2 : rc_cq02h[i * 2 +: 2] != 2'd0 ? rc_cq02h[i * 2 +: 2] - 2'd1 : 2'd0;
    end
  end
  `CCV_ASSERT(restore_arrives_once, (rsl_cq02h & rq_s_cq02h) == '0)
  // The next front, both ways the front may finish (fin is deep, so it
  // picks last): rq_nx without the front's own finish, and with it.
  logic [S-1:0] fo_nx_cq02h, rqn0_cq02h, rqn1_cq02h;
  assign rqn0_cq02h  = (rq_s_cq02h | rsl_cq02h) & ~rlq_cq02h;
  assign rqn1_cq02h  = rqn0_cq02h & ~fo_cq02h;
  assign fo_nx_cq02h = fin_cq02h ? front_of(rqn1_cq02h, ra_nx_cq02h) : front_of(rqn0_cq02h, ra_nx_cq02h);
  // What the front's flop is written: under front-two-hot, a second bit
  // beside the front's (OA 717 (c): the select on fo reads one bit only
  // while front_one_hot holds, and this break must trip it).
  logic [S-1:0] fo_w_cq02h;
`ifdef CCV_CHECK_RENAME
  assign fo_w_cq02h = ctl_fo2 && fo_nx_cq02h != '0 ? fo_nx_cq02h | {fo_nx_cq02h[S-2:0], fo_nx_cq02h[S-1]} : fo_nx_cq02h;
`else
  assign fo_w_cq02h = fo_nx_cq02h;
`endif
  // The go's lead: a queued slot ready next cycle.
  logic [S-1:0] rdy_nx_cq02h;
  always_comb begin
    rbusy_l_cq02h = 1'b0;
    for (int i = 0; i < S; i++) begin
      rdy_nx_cq02h[i] = ph_nx_cq02h[i * 2 +: 2] == 2'd2;
      if (rq_nx_cq02h[i] && rdy_nx_cq02h[i]) rbusy_l_cq02h = 1'b1;
    end
  end
  always_comb
    for (int i = 0; i < S; i++) rqi_cq02h[i] = rc_cq02h[i * 2 +: 2] == 2'd1;
`ifdef CCV_CHECK_RENAME
  logic [S-1:0] rqd_cq02h;
  always_ff @(posedge ooe_core_clk) rqd_cq02h <= rqi_cq02h;
  assign rq_cq02h = ctl_rqlt ? rqd_cq02h : rqi_cq02h;
`else
  assign rq_cq02h = rqi_cq02h;
`endif
  logic rs_en_cq02h;   // the queue's and the mirror's clock: something waits, arrives or is in flight
  assign rs_en_cq02h = rsll_cq02h || rq_s_cq02h != '0 || mpd_cq02h != '0 || rc_cq02h != '0 ||
                       ph_cq02h != '0;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      rq_s_cq02h <= '0;
      mpd_cq02h  <= '0;
      ph_cq02h   <= '0;
      rc_cq02h   <= '0;
      ra_cq02h   <= '0;
      fo_cq02h   <= '0;
      rb_cq02h   <= 1'b0;
      rq_o_cq02h <= '0;
      rdy_o_cq02h <= '0;
      ra_o_cq02h <= '0;
    end else if (rs_en_cq02h) begin
      rq_s_cq02h <= rq_nx_cq02h;
      mpd_cq02h  <= mpd_nx_cq02h;
      ph_cq02h   <= ph_nx_cq02h;
      rc_cq02h   <= rc_nx_cq02h;
      ra_cq02h   <= ra_nx_cq02h;
      fo_cq02h   <= fo_w_cq02h;
      rb_cq02h   <= rbusy_l_cq02h;
      rq_o_cq02h <= rq_nx_cq02h;
      rdy_o_cq02h <= rdy_nx_cq02h;
      ra_o_cq02h <= ra_nx_cq02h;
    end
  end
  // rb is go's rbusy, held (written whenever the queue's clock runs: with
  // it stopped nothing is queued, and rbusy was low the cycle before), so
  // the go took nothing this cycle: the restore's lanes may take the lanes'
  // select from it, a flop, with act within it.
  `CCV_ASSERT(rb_is_ready, rb_cq02h == ((rq_s_cq02h & rdy_cq02h) != '0))
  // OA 709 (B)(i): the go reads rbusy at its 00 and blocks every slot's
  // take at its 02, the cycle the restore's lanes hold the ports (rb). No
  // take while they do; rbusy-late (the go's a cycle late) must fire it.
  `CCV_ASSERT(rbusy_no_take, !rb_cq02h || take_cq02h == '0)
  // The front's count left, and V-64's: the cycles from its first, ready.
  // Its clock: the front active, or a count left part-spent (vt counts
  // every active cycle short of the last, so a release finds it non-zero),
  // from this module's flops alone (CG-5: a release is an input).
  logic rf_en_cq02h;
  assign rf_en_cq02h = act_cq02h || vt_cq02h != '0;
  logic [4:0] rg_nx_cq02h;
  logic [2:0] rp_nx_cq02h;
  logic [15:0] rd1h_nx_cq02h;
  logic [3:0]  rp1h_nx_cq02h;
  always_comb begin
    // rotated by the names taken: gl, pl are thermometers from port 0
    rd1h_nx_cq02h = gl_cq02h[0] ? '0 : rd1h_cq02h;
    rp1h_nx_cq02h = pl_cq02h[0] ? '0 : rp1h_cq02h;
    for (int k = 1; k < R + 1; k++) begin
      if (gl_cq02h[k - 1] && (k == R || !gl_cq02h[k % R])) rd1h_nx_cq02h = rd1h_nx_cq02h | rot16(rd1h_cq02h, k);
      if (pl_cq02h[k - 1] && (k == R || !pl_cq02h[k % R])) rp1h_nx_cq02h = rp1h_nx_cq02h | rot4(rp1h_cq02h, k);
    end
    if (fin_cq02h || frl_cq02h) begin
      rd1h_nx_cq02h = 16'(1) << 4'(AG - AG);
      rp1h_nx_cq02h = 4'(1);
    end
  end
  assign rg_nx_cq02h = (fin_cq02h || frl_cq02h) ? 5'(AG) : rg_cq02h - ng_cq02h;
  assign rp_nx_cq02h = (fin_cq02h || frl_cq02h) ? 3'(AP) : rp_cq02h - np_cq02h;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      rg_cq02h <= 5'(AG);
      rp_cq02h <= 3'(AP);
      rgc_cq02h <= 5'(AG);
      rpc_cq02h <= 3'(AP);
      rd1s_cq02h <= 16'(1) ^ RD0;
      rp1s_cq02h <= 4'(1) ^ RP0;
      vt_cq02h <= '0;
      rgz_o_cq02h <= AG != 0;
      rpz_o_cq02h <= AP != 0;
      rgnz_cq02h <= AG != 0;
      rpnz_cq02h <= AP != 0;
    end else if (rf_en_cq02h) begin
      rg_cq02h <= rg_nx_cq02h;
      rp_cq02h <= rp_nx_cq02h;
      rgc_cq02h <= rg_nx_cq02h;
      rpc_cq02h <= rp_nx_cq02h;
      rd1s_cq02h <= rd1h_nx_cq02h ^ RD0;
      rp1s_cq02h <= rp1h_nx_cq02h ^ RP0;
      vt_cq02h <= (fin_cq02h || frl_cq02h) ? '0 : vt_cq02h + 4'd1;
      rgz_o_cq02h <= rg_nx_cq02h != '0;
      rpz_o_cq02h <= rp_nx_cq02h != '0;
      rgnz_cq02h <= rg_nx_cq02h != '0;
      rpnz_cq02h <= rp_nx_cq02h != '0;
    end
  end
  `CCV_ASSERT(count_copies, rgz_o_cq02h == (rg_cq02h != '0) && rpz_o_cq02h == (rp_cq02h != '0) &&
                            rgnz_cq02h == (rg_cq02h != '0) && rpnz_cq02h == (rp_cq02h != '0) &&
                            rgc_cq02h == rg_cq02h && rpc_cq02h == rp_cq02h &&
                            rd1h_cq02h == 16'(1) << 4'(AG - 32'(rg_cq02h)) && rp1h_cq02h == 4'(1) << 2'(AP - 32'(rp_cq02h)))
  `CCV_ASSERT(restore_bound, !fin_cq02h || 32'(vt_cq02h) + 1 <= BND)   // V-64

  // -- Rename 1: every candidate's reads, then the lanes -----------------------
  // A head's write bits are its admission bits (3 GPR, 4 predicate), as the
  // go counts them.
  // Its class bits, from the same: an RS entry (RCU or MIU), MIU, a copy;
  // a lane carries them with the head's Rename 2 attributes (c_x).
  logic [NC-1:0]    c_gwe_cq01h, c_pwe_cq01h;
  logic [NC*XL-1:0] c_xl_cq01h;
  for (genvar s = 0; s < S; s++) begin : g_cw
    for (genvar h = 0; h < R; h++) begin : g_h
      assign c_gwe_cq01h[h * S + s] = ha_cq01h[(s * H + h) * PA + 3];
      assign c_pwe_cq01h[h * S + s] = ha_cq01h[(s * H + h) * PA + 4];
      assign c_xl_cq01h[(h * S + s) * XL +: XL] = {c_x_cq01h[(h * S + s) * XW +: XW], ha_cq01h[(s * H + h) * PA + 2],
                                                   ha_cq01h[(s * H + h) * PA + 1],
                                                   ha_cq01h[(s * H + h) * PA + 0] | ha_cq01h[(s * H + h) * PA + 1]};
    end
  end
  // The committed width tables (AR-24 (d)): written a cycle after their
  // lead. A width changes only at a chwidth's retire, behind its hold (a
  // sibling changes no register a younger uop of its group reads), so each
  // candidate reads the table with no in-group override; a chwidth's own
  // destination takes the width it sets.
  logic [S-1:0]    cwe_cq01h;
  logic [S*32-1:0] cwt_cq02h;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) cwe_cq01h <= '0;
    else          cwe_cq01h <= cwl_cq00h;
  end
  // Reset is a launch's table: every register 32 bits (A-64).
  for (genvar s = 0; s < S; s++) begin : g_cwt
    logic cwt_en_cq01h;
    assign cwt_en_cq01h = cwe_cq01h[s] | rst_r01h;
    always_ff @(posedge ooe_core_clk)
      if (cwt_en_cq01h) cwt_cq02h[s * 32 +: 32] <= rst_r01h ? '0 : cwd_cq01h[s * 32 +: 32];
  end
  logic [NC*10-1:0] c_w_cq02h;   // src0..2, the destination (as it is set), the old destination
  // Candidate c's destination width, cwt_cq02h[s * 32 + 2 * dst +: 2]: the
  // same indexed read, written as an AND-OR over the destination's decode
  // (the decode ooe_ren1's writer map shares), not a mux on its bits, so
  // they drive one decode (NGD-3, c_dst_cq01h's fanout term).
  function automatic logic [1:0] cwdst(input int s, input int c);
    logic [1:0] v;
    v = '0;
    for (int e = 0; e < 16; e++)
      v = v | (cwt_cq02h[s * 32 + 2 * e +: 2] & {2{c_dst_cq01h[c * 4 +: 4] == 4'(e)}});
    cwdst = v;
  endfunction
  for (genvar s = 0; s < S; s++) begin : g_cwr
    for (genvar h = 0; h < R; h++) begin : g_h
      for (genvar i = 0; i < 3; i++) begin : g_i
        assign c_w_cq02h[(h * S + s) * 10 + i * 2 +: 2] =
          cwt_cq02h[s * 32 + 2 * c_src_cq01h[((h * S + s) * 3 + i) * 4 +: 4] +: 2];
      end
      logic [1:0] cwo_cq02h;   // the old destination's own width (cwt_cq02h's)
      assign cwo_cq02h = cwdst(s, h * S + s);
      assign c_w_cq02h[(h * S + s) * 10 + 6 +: 2] =
        c_wset_cq01h[h * S + s] ? c_wnew_cq01h[(h * S + s) * 2 +: 2] : cwo_cq02h;
      // The old destination's own width, for a merge's placement (slice 6).
      assign c_w_cq02h[(h * S + s) * 10 + 8 +: 2] = cwo_cq02h;
    end
  end
  logic [NC*XF-1:0] c_xw_cq02h;
  for (genvar c = 0; c < NC; c++) begin : g_cxw
    assign c_xw_cq02h[c * XF +: XF] = {c_wset_cq01h[c], c_w_cq02h[c * 10 +: 10], c_xl_cq01h[c * XL +: XL]};
  end

  // The Rename 1 register's copy the heads' reads see as the pending group
  // (NGD-7: the register drives the outputs; its copy, the reads, which go
  // on to the register again), and the names bound from it.
  (* keep *) logic [R-1:0]    o_v_cq03h, o_gwe_cq03h, o_pwe_cq03h;
  (* keep *) logic [R*LS-1:0] o_slot_cq03h;
  (* keep *) logic [R*4-1:0]  o_dst_cq03h;
  (* keep *) logic [R*2-1:0]  o_pdst_cq03h;
  (* keep *) logic [R-1:0]    p_v_cq03h, p_gwe_cq03h, p_pwe_cq03h;
  (* keep *) logic [R*LS-1:0] p_slot_cq03h;
  (* keep *) logic [R*4-1:0]  p_dst_cq03h;
  (* keep *) logic [R*2-1:0]  p_pdst_cq03h;
  logic [S*16*R-1:0]   p_gkm_cq03h;   // the pending group's writers, per slot and register (#35)
  logic [S*4*R-1:0]    p_pkm_cq03h;
  logic [S*R*4*GW-1:0] c_gv_cq02h;
  logic [S*R*4*R-1:0]  c_gw_cq01h;
  logic [S*R*4*PW-1:0] c_pv_cq02h;
  logic [S*R*4*R-1:0]  c_gk_cq03h, c_pk_cq03h;  // each read's pending writer, one-hot by port (#35)
  logic [S*R*4*R-1:0]  c_pw_cq01h;
  // The pending group's valid as the reads take it. pw-drop (OA 509's
  // pw-late, a cycle late, would read a stage-04 copy at 03, which the stage
  // tags refuse): none, so a read misses a writer still in flight (pw_seen).
  logic [R-1:0] pw_v_cq03h;
  // The captured group's valid as the reads take it. po-skip (OA 523): none
  // on every other cycle, so a read misses a write ooe_rat has captured but
  // not yet written into its flops (po_seen).
  logic [R-1:0] rd_po_v_cq02h;
`ifdef CCV_CHECK_RENAME
  assign pw_v_cq03h = ctl_pwd ? '0 : p_v_cq03h;
  logic posk_ph_cq01h;
  always_ff @(posedge ooe_core_clk) posk_ph_cq01h <= rst_r01h ? 1'b0 : !posk_ph_cq01h;
  assign rd_po_v_cq02h = ctl_posk && posk_ph_cq01h ? '0 : po_v_cq02h;
`else
  assign pw_v_cq03h = p_v_cq03h;
  assign rd_po_v_cq02h = po_v_cq02h;
`endif
  for (genvar s = 0; s < S; s++) begin : g_rd
    logic [R*3*4-1:0] src_cq01h;
    logic [R*4-1:0]   dst_cq01h;
    logic [R-1:0]     gwe_cq01h, pwe_cq01h;
    logic [R*2-1:0]   pguard_cq01h, pdst_cq01h;
    logic [R*2*2-1:0] pq_cq01h;
    for (genvar h = 0; h < R; h++) begin : g_h
      assign src_cq01h[h * 12 +: 12]   = c_src_cq01h[(h * S + s) * 12 +: 12];
      assign dst_cq01h[h * 4 +: 4]     = c_dst_cq01h[(h * S + s) * 4 +: 4];
      assign gwe_cq01h[h]              = c_gwe_cq01h[h * S + s];
      assign pguard_cq01h[h * 2 +: 2]  = c_pguard_cq01h[(h * S + s) * 2 +: 2];
      assign pdst_cq01h[h * 2 +: 2]    = c_pdst_cq01h[(h * S + s) * 2 +: 2];
      assign pwe_cq01h[h]              = c_pwe_cq01h[h * S + s];
      assign pq_cq01h[h * 4 +: 4]      = c_pq_cq01h[(h * S + s) * 4 +: 4];
    end
    ooe_headrd #(.S(S), .SL(s), .R(R), .A(R), .GW(GW), .PW(PW)) u_rd (
      .rat_cq02h(rat_cq02h[s * MW +: MW]), .h_src_cq01h(src_cq01h), .h_dst_cq01h(dst_cq01h),
      .h_gwe_cq01h(gwe_cq01h), .h_pguard_cq01h(pguard_cq01h), .h_pdst_cq01h(pdst_cq01h), .h_pwe_cq01h(pwe_cq01h),
      .h_pq_cq01h(pq_cq01h), .po_v_cq02h(rd_po_v_cq02h), .po_slot_cq02h, .po_dst_cq02h, .po_gwe_cq02h, .po_gname_cq02h,
      .po_pdst_cq02h, .po_pwe_cq02h, .po_pname_cq02h, .pw_v_cq01h(pw_v_cq03h),
      .pw_gkm_cq01h(p_gkm_cq03h[s * 16 * R +: 16 * R]), .pw_pkm_cq01h(p_pkm_cq03h[s * 4 * R +: 4 * R]),
      .h_gv_cq01h(c_gv_cq02h[s * R * 4 * GW +: R * 4 * GW]), .h_gk_cq01h(c_gk_cq03h[s * R * 4 * R +: R * 4 * R]),
      .h_gw_cq01h(c_gw_cq01h[s * R * 4 * R +: R * 4 * R]),
      .h_pv_cq01h(c_pv_cq02h[s * R * 4 * PW +: R * 4 * PW]), .h_pk_cq01h(c_pk_cq03h[s * R * 4 * R +: R * 4 * R]),
      .h_pw_cq01h(c_pw_cq01h[s * R * 4 * R +: R * 4 * R]));
  end
  for (genvar l = 0; l < R; l++) begin : g_lxw
    assign l_x_cq02h[l * XL +: XL] = l_xw_cq02h[l * XF +: XL];
    assign l_w_cq02h[l * 10 +: 10] = l_xw_cq02h[l * XF + XL +: 10];
    assign l_ws_cq02h[l]           = l_xw_cq02h[l * XF + XL + 10];
  end
  logic [R*LS-1:0]   l_slot_cq02h;
  logic [R*4-1:0]    l_dst_cq02h;
  logic [R*2-1:0]    l_pdst_cq02h;
  logic [R*2*R-1:0]  l_idx_cq02h;
  logic [R*LC-1:0]   l_ckpt_cq02h;
  logic [R*4*GW-1:0] l_g_cq02h;
  logic [R*4*R-1:0]  l_gl_cq02h, l_pl_cq02h;
  logic [R*4*PW-1:0] l_p_cq02h;
  logic [R*4*R-1:0]  l_gk_cq02h, l_pk_cq02h;
  logic [R*4-1:0]    l_gs_cq02h;
  logic [S*16*R-1:0] l_gkm_cq02h;
  logic [S*4*R-1:0]  l_pkm_cq02h;
  // ooe_ren1's lanes, which a restore-allocate's replace while it runs
  // (the go takes nothing then).
  logic [R-1:0]      e_v_cq02h, e_gwe_cq02h, e_pwe_cq02h, e_br_cq02h;
  logic [R*LS-1:0]   e_slot_cq02h;
  logic [R*4-1:0]    e_dst_cq02h;
  logic [R*2-1:0]    e_pdst_cq02h;
  logic [R*2*R-1:0]  e_idx_cq02h;
  logic [R*LC-1:0]   e_ckpt_cq02h;
  logic [R*4*GW-1:0] e_g_cq02h;
  logic [R*4*R-1:0]  e_gl_cq02h, e_pl_cq02h;
  logic [R*4*PW-1:0] e_p_cq02h;
  logic [R*XF-1:0]   e_xw_cq02h;
  logic [R*4*R-1:0]  e_gk_cq02h, e_pk_cq02h;
  logic [R*4-1:0]    e_gs_cq02h;
  logic [S*16*R-1:0] e_gkm_cq02h;
  logic [S*4*R-1:0]  e_pkm_cq02h;
  ooe_ren1 #(.S(S), .R(R), .GW(GW), .GR(GR), .PW(PW), .LC(LC), .XW(XF)) u_ren1 (
    .c_dst_cq01h, .c_gwe_cq01h, .c_pdst_cq01h, .c_pwe_cq01h, .c_br_cq01h, .c_ckpt_cq01h, .c_x_cq01h(c_xw_cq02h),
    .c_gv_cq01h(c_gv_cq02h), .c_gk_cq01h(c_gk_cq03h), .c_gw_cq01h, .c_pv_cq01h(c_pv_cq02h), .c_pk_cq01h(c_pk_cq03h),
    .c_pw_cq01h, .lane_v_cq02h, .lane_c_cq02h,
    .wb_cq02h, .l_v(e_v_cq02h), .l_slot(e_slot_cq02h), .l_dst(e_dst_cq02h), .l_gwe(e_gwe_cq02h),
    .l_pdst(e_pdst_cq02h), .l_pwe(e_pwe_cq02h), .l_idx(e_idx_cq02h), .l_br(e_br_cq02h), .l_ckpt(e_ckpt_cq02h),
    .l_g(e_g_cq02h), .l_gl(e_gl_cq02h), .l_p(e_p_cq02h), .l_pl(e_pl_cq02h), .l_x(e_xw_cq02h),
    .l_gk(e_gk_cq02h), .l_pk(e_pk_cq02h), .l_gs(e_gs_cq02h), .l_gkm(e_gkm_cq02h), .l_pkm(e_pkm_cq02h));
  // A restore-allocate's lanes: lane k port k, its GPR and predicate (no
  // reads, no class bits: no RS entry, no ROB fill), each a writer of the
  // pending group (the next group's reads take its names, #35).
  `CCV_ASSERT(restore_lanes_alone, !(act_cq02h && e_v_cq02h != '0))
  // u_ren1's lanes are its candidates' fields, lane-selected (AND-OR on
  // lane_c), so all of them but the name index are zero while the go takes
  // nothing (rb_lanes_zero): the restore's lanes merge by OR, off the path
  // from the candidates, and only the index is chosen.
  always_comb begin
    l_v_cq02h    = e_v_cq02h | gl_cq02h | pl_cq02h;
    l_gwe_cq02h  = e_gwe_cq02h | gl_cq02h;
    l_pwe_cq02h  = e_pwe_cq02h | pl_cq02h;
    l_br_cq02h   = e_br_cq02h;
    l_slot_cq02h = e_slot_cq02h | (rb_cq02h ? {R{fs_cq02h}} : '0);
    l_dst_cq02h  = e_dst_cq02h | (rb_cq02h ? r_dst_cq02h : '0);
    l_pdst_cq02h = e_pdst_cq02h | (rb_cq02h ? r_pdst_cq02h : '0);
    l_gkm_cq02h  = e_gkm_cq02h;
    l_pkm_cq02h  = e_pkm_cq02h;
    if (rb_cq02h) begin
      l_idx_cq02h = '0;
      for (int k = 0; k < R; k++) begin
        l_idx_cq02h[(k * 2 + 0) * R + k] = gl_cq02h[k];
        l_idx_cq02h[(k * 2 + 1) * R + k] = pl_cq02h[k];
      end
    end else
      l_idx_cq02h = e_idx_cq02h;
    for (int k = 0; k < R; k++)
      for (int t = 0; t < S; t++) begin
        for (int e = 0; e < 16; e++)
          l_gkm_cq02h[(t * 16 + e) * R + k] |= fo_cq02h[t] & rdk_cq02h[k * 16 + e] & gl_cq02h[k];
        for (int e = 0; e < 4; e++)
          l_pkm_cq02h[(t * 4 + e) * R + k] |= fo_cq02h[t] & rpk_cq02h[k * 4 + e] & pl_cq02h[k];
      end
    l_ckpt_cq02h = e_ckpt_cq02h;
    l_g_cq02h    = e_g_cq02h;
    l_gl_cq02h   = e_gl_cq02h;
    l_p_cq02h    = e_p_cq02h;
    l_pl_cq02h   = e_pl_cq02h;
    l_xw_cq02h   = e_xw_cq02h;
    l_gk_cq02h   = e_gk_cq02h;
    l_pk_cq02h   = e_pk_cq02h;
    l_gs_cq02h   = e_gs_cq02h;
  end
  `CCV_ASSERT(rb_lanes_zero, !rb_cq02h || {e_v_cq02h, e_gwe_cq02h, e_pwe_cq02h, e_br_cq02h, e_slot_cq02h, e_dst_cq02h,
                                           e_pdst_cq02h, e_gkm_cq02h, e_pkm_cq02h, e_ckpt_cq02h, e_g_cq02h, e_gl_cq02h,
                                           e_p_cq02h, e_pl_cq02h, e_xw_cq02h, e_gk_cq02h, e_pk_cq02h, e_gs_cq02h} == '0)

  // Port k's owner: the slot of the lane whose name index is k (each
  // writing lane's names, one-hot by port: GPR, then predicate).
  always_comb begin
    gown_cq02h = '0;
    pown_cq02h = '0;
    for (int k = 0; k < R; k++)
      for (int l = 0; l < R; l++) begin
        if (l_v_cq02h[l] && l_gwe_cq02h[l] && l_idx_cq02h[(l * 2 + 0) * R + k])
          gown_cq02h[k * LS +: LS] = gown_cq02h[k * LS +: LS] | l_slot_cq02h[l * LS +: LS];
        if (l_v_cq02h[l] && l_pwe_cq02h[l] && l_idx_cq02h[(l * 2 + 1) * R + k])
          pown_cq02h[k * LS +: LS] = pown_cq02h[k * LS +: LS] | l_slot_cq02h[l * LS +: LS];
      end
  end

  // -- The Rename 1 register ---------------------------------------------------
  // Its payload while some slot had a head (the go's registered sel, a
  // superset of a take); its valid bits every cycle. The pending group's
  // fields twice (NGD-7), each copy (* keep *): o_ for the outputs, p_ for
  // the heads' reads; the name index and the free lists' heads three times:
  // q_ for the new names out (by 3), r_ for Rename 2's reads and names (an
  // in-group writer's name bound through it), p_ for the heads' reads; Rename
  // 2 reads the p_ copy of the pending group's fields too. Each lane's
  // attributes once (x_, Rename 2's), its valid again and the RS ports it
  // takes for the request's lead (o_lv, o_c: bit 0 an RCU port, 1 an MIU
  // port; an output's, decoded so the copy is no other register's twin).
  (* keep *) logic [R*2*R-1:0] q_idx_cq03h;
  (* keep *) logic [R*GR-1:0]  q_galloc_cq03h;
  (* keep *) logic [R*PW-1:0]  q_palloc_cq03h;
  (* keep *) logic [R*2*R-1:0] r_idx_cq03h;
  (* keep *) logic [R*GR-1:0]  r_galloc_cq03h;
  (* keep *) logic [R*PW-1:0]  r_palloc_cq03h;
  (* keep *) logic [R*4*GW-1:0] q_gv_cq03h;
  (* keep *) logic [R*4*GW-1:0] qo_gv_cq03h;   // the pending names again, for the names out (NGD-7)
  (* keep *) logic [R*5-1:0]    no_na_cq03h;   // and the narrow attributes
  (* keep *) logic [R*4*R-1:0] q_gl_cq03h;
  // Each read's pending writer, by port (#35): ooe_ren1n takes that port's
  // name, as the Rename 2 register's copy below holds it, over the value.
  (* keep *) logic [R*4*R-1:0] q_gk_cq03h;
  (* keep *) logic [R*4*R-1:0] qo_gk_cq03h;    // again, for the names out (NGD-7)
  logic [R*4*R-1:0]            q_pk_cq03h;
  (* keep *) logic [R*4-1:0]   q_gs_cq03h, qo_gs_cq03h;   // each read seen by placement (#35), twice (NGD-7)
  logic [R*4*R-1:0]  q_pl_cq03h;
  logic [R*4*PW-1:0] q_pv_cq03h;
  (* keep *) logic [R*XL-1:0] x_x_cq03h;
  (* keep *) logic [R*10-1:0] w_cq03h;         // each lane's width codes, to the names
  (* keep *) logic [R*4*R-1:0] qo_gl_cq03h;    // the in-group writer lanes again, for the names out (NGD-7)
  (* keep *) logic [R*10-1:0]  wq_cq03h;       // and the width codes
  // Each lane's allocation width and home position, formed in Rename 1 so
  // ooe_ren1n's placement starts from flops (#35): nq_ for the names out,
  // nr_ for the r_ and p_ copies, each (* keep *) (NGD-7).
  (* keep *) logic [R*2-1:0]  nq_al_cq03h, nq_hm_cq03h;
  (* keep *) logic [R*2-1:0]  nr_al_cq03h, nr_hm_cq03h;
  logic [R*2-1:0]             l_nal_cq02h, l_nhm_cq02h;
  // And the width decoded (bit 0 width 0, bit 1 width 1), each copy's
  // own: ooe_ren1n's placement compares read flops (NGD-1, 25.7).
  (* keep *) logic [R*2-1:0]  nq_k_cq03h, nr_k_cq03h;
  logic [R*2-1:0]             l_nk_cq02h;
  always_comb
    for (int l = 0; l < R; l++) begin
      l_nk_cq02h[l * 2]     = l_nal_cq02h[l * 2 +: 2] == 2'd0;
      l_nk_cq02h[l * 2 + 1] = l_nal_cq02h[l * 2 +: 2] == 2'd1;
    end
  always_comb
    for (int l = 0; l < R; l++) begin
      logic [1:0]    w;
      logic [LS-1:0] sl;
      sl = l_slot_cq02h[l * LS +: LS];
      w  = (FR != 0 || l_x_cq02h[l * XL + 3]) ? 2'd0 : l_w_cq02h[l * 10 + 6 +: 2];
      l_nal_cq02h[l * 2 +: 2] = w;
      l_nhm_cq02h[l * 2 +: 2] = (w == 2'd1) ? {sl[0], 1'b0} : 2'(sl);
    end
  // The narrow names' own copies of the lanes' slot, write bit and width
  // codes, each (* keep *): the outputs' registers reach no placement
  // (NGD-7 at NS 4).
  (* keep *) logic [R*LS-1:0] n_slot_cq03h;
  (* keep *) logic [R-1:0]    n_gwe_cq03h;
  (* keep *) logic [R*8-1:0]  wo_cq03h;          // the first 8 bits of each lane's, out
  (* keep *) logic [R*2-1:0] o_c_cq03h;
  (* keep *) logic [2*R*LP-1:0] d_ppk_cq03h;    // each lane's ports, ooe_rendep's port select alone (OA, re:OI-135)
  (* keep *) logic [R-1:0]   o_lv_cq03h;
  // Each lane's ports, packed per class in lane order: a main on its
  // class's next port, a copy on the RCU port after its main. Counted from
  // the takes (tr: v && (!mem || cp), tm: v && mem), which load no bypass
  // net again.
  function automatic logic [2*R*LP-1:0] ports_tk(input logic [R-1:0] tr, input logic [R-1:0] tm,
                                                  input logic [R-1:0] mem);
    logic [LP-1:0] ri, mi;
    logic [2*R*LP-1:0] pp;
    ri = '0;
    mi = '0;
    pp = '0;
    for (int l = 0; l < R; l++) begin
      pp[l * LP +: LP]       = mem[l] ? LP'(R) + mi : ri;
      pp[(R + l) * LP +: LP] = ri;
      if (tm[l]) mi = mi + 1'b1;
      if (tr[l]) ri = ri + 1'b1;
    end
    ports_tk = pp;
  endfunction
  logic              r1_en_cq02h;
  assign r1_en_cq02h = sel_cq02h != '0 || act_cq02h;
  // A restore-allocate's lanes, and each one's position and sections, for
  // its names (piece (f)): n_ for the q_ copy's, r_ for the r_ copy's, o_
  // for the output, each (* keep *) (NGD-7).
  (* keep *) logic [R-1:0]     n_rs_cq03h, r_rs_cq03h, o_rs_cq03h;
  (* keep *) logic [R*2-1:0]   n_pos_cq03h, r_pos_cq03h;
  (* keep *) logic [R*NSB-1:0] n_sec_cq03h;
  // The lanes' valid for the restore's section allocations (n_rs and n_gwe
  // hold while no lane loads, so a stale restore lane never allocates).
  (* keep *) logic [R-1:0]     n_v_cq03h;
  always_ff @(posedge ooe_core_clk) begin
    if (r1_en_cq02h) begin
      n_rs_cq03h  <= {R{act_cq02h}};
      r_rs_cq03h  <= {R{act_cq02h}};
      o_rs_cq03h  <= {R{act_cq02h}};
      n_pos_cq03h <= r_pos_cq02h;
      r_pos_cq03h <= r_pos_cq02h;
      n_sec_cq03h <= r_sec_cq02h;
    end
  end
  assign q_rst_cq03h = o_rs_cq03h & o_v_cq03h;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      o_v_cq03h  <= '0;
      o_lv_cq03h <= '0;
      p_v_cq03h  <= '0;
      n_v_cq03h  <= '0;
    end else begin
      o_v_cq03h  <= l_v_cq02h;
      o_lv_cq03h <= l_v_cq02h;
      p_v_cq03h  <= l_v_cq02h;
      n_v_cq03h  <= l_v_cq02h;
    end
  end
  always_ff @(posedge ooe_core_clk) begin
    if (r1_en_cq02h) begin
      o_slot_cq03h   <= l_slot_cq02h;
      o_dst_cq03h    <= l_dst_cq02h;
      o_gwe_cq03h    <= l_gwe_cq02h;
      o_pdst_cq03h   <= l_pdst_cq02h;
      o_pwe_cq03h    <= l_pwe_cq02h;
      q_idx_cq03h    <= l_idx_cq02h;
      q_br_cq03h     <= l_br_cq02h;
      q_ckpt_cq03h   <= l_ckpt_cq02h;
      q_gv_cq03h     <= l_g_cq02h;
      qo_gv_cq03h    <= l_g_cq02h;
      q_gl_cq03h     <= l_gl_cq02h;
      q_pv_cq03h     <= l_p_cq02h;
      q_pl_cq03h     <= l_pl_cq02h;
      q_galloc_cq03h <= galloc_cq02h;
      q_palloc_cq03h <= palloc_cq02h;
      p_slot_cq03h   <= l_slot_cq02h;
      p_dst_cq03h    <= l_dst_cq02h;
      p_gwe_cq03h    <= l_gwe_cq02h;
      p_pdst_cq03h   <= l_pdst_cq02h;
      p_pwe_cq03h    <= l_pwe_cq02h;
      p_gkm_cq03h    <= l_gkm_cq02h;
      p_pkm_cq03h    <= l_pkm_cq02h;
      r_idx_cq03h    <= l_idx_cq02h;
      r_galloc_cq03h <= galloc_cq02h;
      r_palloc_cq03h <= palloc_cq02h;
      q_gk_cq03h     <= l_gk_cq02h;
      qo_gk_cq03h    <= l_gk_cq02h;
      q_pk_cq03h     <= l_pk_cq02h;
      q_gs_cq03h     <= l_gs_cq02h;
      qo_gs_cq03h    <= l_gs_cq02h;
      x_x_cq03h      <= l_x_cq02h;
      w_cq03h        <= l_w_cq02h;
      n_slot_cq03h   <= l_slot_cq02h;
      qo_gl_cq03h    <= l_gl_cq02h;
      wq_cq03h       <= l_w_cq02h;
      nq_al_cq03h    <= l_nal_cq02h;
      nq_hm_cq03h    <= l_nhm_cq02h;
      nr_al_cq03h    <= l_nal_cq02h;
      nr_hm_cq03h    <= l_nhm_cq02h;
      nq_k_cq03h     <= l_nk_cq02h;
      nr_k_cq03h     <= l_nk_cq02h;
      n_gwe_cq03h    <= l_gwe_cq02h;
      for (int l = 0; l < R; l++) wo_cq03h[l * 8 +: 8] <= l_w_cq02h[l * 10 +: 8];
      for (int l = 0; l < R; l++)
        no_na_cq03h[l * 5 +: 5] <= {l_x_cq02h[l * XL + 3 + 7], l_x_cq02h[l * XL + 3 + 4 +: 3], l_x_cq02h[l * XL + 3]};
      for (int l = 0; l < R; l++)
        o_c_cq03h[l * 2 +: 2] <= {l_x_cq02h[l * XL] && l_x_cq02h[l * XL + 1],
                                  l_x_cq02h[l * XL] && (!l_x_cq02h[l * XL + 1] || l_x_cq02h[l * XL + 2])};
    end
  end

  assign q_v_cq03h    = o_v_cq03h;
  assign q_slot_cq03h = o_slot_cq03h;
  assign q_dst_cq03h  = o_dst_cq03h;
  assign q_gwe_cq03h  = o_gwe_cq03h;
  assign q_pdst_cq03h = o_pdst_cq03h;
  assign q_pwe_cq03h  = o_pwe_cq03h;
  assign q_w_cq03h = wo_cq03h;

  // -- The names bound ---------------------------------------------------------
  // Each lane's narrow attributes (slice 6): an atomic, its GPR reads
  // src0..2, a merge (its merge source read).
  logic [R*5-1:0]  na_cq03h;
  for (genvar l = 0; l < R; l++) begin : g_na
    // The attributes sit above the three class bits (c_xl).
    assign na_cq03h[l * 5 +: 5] = {x_x_cq03h[l * XL + 3 + 7], x_x_cq03h[l * XL + 3 + 4 +: 3], x_x_cq03h[l * XL + 3]};
  end
  // Rename 2's sections and returns, to the GPR free list (NS > 0).
  // The other copies' sections and returns: unread (the q_ copy's go out).
  logic [R-1:0]    r_sav_cq03h, r_rtv_cq03h;
  logic [R*GR-1:0] r_sar_cq03h, r_rtr_cq03h;
  logic [R*NSB-1:0] r_sas_cq03h;
  // The new names out, from the q_ copy (its reads unused).
  logic [R*4*GW-1:0] q_gx_cq03h;
  logic [R*4*PW-1:0] q_px_cq03h;
  // The group before this one's new names, for its reads (#35), as the
  // Rename 2 register holds them: Rename 2 reads m_gname/m_pname, and pq_ is
  // a (* keep *) copy for the names out (NGD-7).
  (* keep *) logic [R*GW-1:0] pq_gname_cq04h;
  logic [R*GW-1:0]            r_gname_cq03h;
  logic [R*PW-1:0]            r_pname_cq03h;
  logic [R*GW-1:0]            m_gname_cq04h;      // each GPR name: its row and, with sections, its position
  logic [R*PW-1:0]            m_pname_cq04h;
  logic                       r2_en_cq03h;
  logic                       m2_en_cq03h;   // Rename 2's register (pn-late below)
  assign r2_en_cq03h = p_v_cq03h != '0;
  always_ff @(posedge ooe_core_clk)
    if (r2_en_cq03h) begin
      pq_gname_cq04h <= r_gname_cq03h;
    end
  // ooe_ren1n's names and sections, which a restore-allocate's lanes
  // replace: each GPR its own fresh row, at its parked position, no
  // return (piece (f)).
  logic [R*GW-1:0]  e_qgname_cq03h, e_rgname_cq03h;
  logic [R-1:0]     e_sav_cq03h, e_rtv_cq03h;
  logic [R*GR-1:0]  e_sar_cq03h;
  logic [R*NSB-1:0] e_sas_cq03h;
  logic [R-1:0]     nrs_cq03h;     // the restore lanes ooe_ren1n names itself
`ifdef CCV_CHECK_RENAME
  assign nrs_cq03h = ctl_rscd ? '0 : n_rs_cq03h;
`else
  assign nrs_cq03h = n_rs_cq03h;
`endif
  ooe_ren1n #(.R(R), .GW(GW), .GR(GR), .PW(PW), .NS(NS), .S(S)) u_ren1n (
    .q_idx_cq01h(q_idx_cq03h), .q_galloc_cq01h(q_galloc_cq03h), .q_palloc_cq01h(q_palloc_cq03h),
    .q_g_cq01h(qo_gv_cq03h), .q_gl_cq01h(qo_gl_cq03h), .q_p_cq01h('0), .q_pl_cq01h('0),
    .q_gk_cq01h(qo_gk_cq03h), .q_pk_cq01h('0), .pn_gname_cq01h(pq_gname_cq04h), .pn_pname_cq01h('0),
    .q_rs_cq01h(nrs_cq03h), .q_rpos_cq01h(n_pos_cq03h),
    .q_gs_cq01h(qo_gs_cq03h),
    .q_slot_cq01h(n_slot_cq03h), .q_gwe_cq01h(n_gwe_cq03h), .q_na_cq01h(no_na_cq03h), .q_nw_cq01h(wq_cq03h),
    .q_nal_cq01h(nq_al_cq03h), .q_nhm_cq01h(nq_hm_cq03h), .q_nk_cq01h(nq_k_cq03h),
    .cand_v_cq01h(ncv_cq02h), .cand_row_cq01h(ncr_cq02h), .cand_same_cq01h(gcs_cq02h),
    .n_gname(e_qgname_cq03h), .n_pname(q_pname_cq03h), .n_g(q_gx_cq03h), .n_p(q_px_cq03h),
    .n_sa_v(e_sav_cq03h), .n_sa_row(e_sar_cq03h), .n_sa_sec(e_sas_cq03h), .n_rt_v(e_rtv_cq03h), .n_rt_row(rt_row_cq03h));
  // Rename 2's, from the r_ copy: the new names and the reads.
  logic [R*4*GW-1:0] r_g_cq03h;
  logic [R*4*PW-1:0] r_p_cq03h;
  ooe_ren1n #(.R(R), .GW(GW), .GR(GR), .PW(PW), .NS(NS), .S(S)) u_ren1nr (
    .q_idx_cq01h(r_idx_cq03h), .q_galloc_cq01h(r_galloc_cq03h), .q_palloc_cq01h(r_palloc_cq03h),
    .q_g_cq01h(q_gv_cq03h), .q_gl_cq01h(q_gl_cq03h), .q_p_cq01h(q_pv_cq03h), .q_pl_cq01h(q_pl_cq03h),
    .q_gk_cq01h(q_gk_cq03h), .q_pk_cq01h(q_pk_cq03h), .pn_gname_cq01h(m_gname_cq04h), .pn_pname_cq01h(m_pname_cq04h),
    .q_rs_cq01h(r_rs_cq03h), .q_rpos_cq01h(r_pos_cq03h),
    .q_gs_cq01h(q_gs_cq03h),
    .q_slot_cq01h(n_slot_cq03h), .q_gwe_cq01h(n_gwe_cq03h), .q_na_cq01h(na_cq03h), .q_nw_cq01h(w_cq03h),
    .q_nal_cq01h(nr_al_cq03h), .q_nhm_cq01h(nr_hm_cq03h), .q_nk_cq01h(nr_k_cq03h),
    .cand_v_cq01h(ncv_cq02h), .cand_row_cq01h(ncr_cq02h), .cand_same_cq01h(gcs_cq02h),
    .n_gname(e_rgname_cq03h), .n_pname(r_pname_cq03h), .n_g(r_g_cq03h), .n_p(r_p_cq03h),
    .n_sa_v(r_sav_cq03h), .n_sa_row(r_sar_cq03h), .n_sa_sec(r_sas_cq03h), .n_rt_v(r_rtv_cq03h), .n_rt_row(r_rtr_cq03h));
  assign q_gname_cq03h = e_qgname_cq03h;
  assign r_gname_cq03h = e_rgname_cq03h;
  if (NS > 0) begin : g_rsn
    logic [R-1:0] x_rtv_cq03h;
`ifdef CCV_CHECK_RENAME
    assign x_rtv_cq03h = ctl_rsrt ? e_rtv_cq03h | n_rs_cq03h : e_rtv_cq03h;
`else
    assign x_rtv_cq03h = e_rtv_cq03h;
`endif
    always_comb
      for (int l = 0; l < R; l++) begin
        sa_v_cq03h[l]               = n_rs_cq03h[l] ? n_v_cq03h[l] && n_gwe_cq03h[l] : e_sav_cq03h[l];
        sa_row_cq03h[l * GR +: GR]  = e_sar_cq03h[l * GR +: GR];   // a restore lane's own allocation (ooe_ren1n, q_rs)
        sa_sec_cq03h[l * NSB +: NSB] = n_rs_cq03h[l] ? n_sec_cq03h[l * NSB +: NSB] : e_sas_cq03h[l * NSB +: NSB];
        rt_v_cq03h[l]               = x_rtv_cq03h[l];              // none on a restore lane (ooe_ren1n, q_rs)
      end
    // ooe_ren1n names a restore's lanes itself (q_rs: no candidate, its own
    // allocation, the parked position), so no select follows its names.
    for (genvar l = 0; l < R; l++) begin : g_rsname
      `CCV_ASSERT(restore_name, !n_rs_cq03h[l] || !n_gwe_cq03h[l] ||
                  q_gname_cq03h[l * GW +: GW] == {q_galloc_cq03h[l * GR +: GR], n_pos_cq03h[l * 2 +: 2]} &&
                  e_sar_cq03h[l * GR +: GR] == q_galloc_cq03h[l * GR +: GR])
      `CCV_ASSERT(restore_no_rt, !n_rs_cq03h[l] || !x_rtv_cq03h[l])
    end
  end else begin : g_rsw
    assign sa_v_cq03h    = e_sav_cq03h;
    assign sa_row_cq03h  = e_sar_cq03h;
    assign sa_sec_cq03h  = e_sas_cq03h;
    assign rt_v_cq03h    = e_rtv_cq03h;
  end
`ifdef CCV_CHECK_RENAME
  assign q_g_cq03h = r_g_cq03h;
  assign q_p_cq03h = r_p_cq03h;
`endif

  // -- Rename 2's fills (ooe_ren2; OA 622) -------------------------------------
  // The lanes in the take's cycle, led by each slot's first head (the go's
  // sel's D), and a cycle later the names bound from the Rename 1 register:
  // each lane's new names and its old destinations' (u_ren1nr's reads 3
  // and 1).
  logic [S-1:0]    f_sl_cq01h;
  logic [R*GW-1:0] f_gold_cq03h;
  logic [R*PW-1:0] f_pold_cq03h;
  logic [R*3*GW-1:0] f_src_cq03h;
  logic [R*3*PW-1:0] f_prd_cq03h;
  for (genvar s = 0; s < S; s++) begin : g_fsl
    assign f_sl_cq01h[s] = hv_cq01h[s * H];
  end
  for (genvar l = 0; l < R; l++) begin : g_fl
    assign f_src_cq03h[l * 3 * GW +: 3 * GW] = r_g_cq03h[l * 4 * GW +: 3 * GW];
    assign f_prd_cq03h[l * 3 * PW +: PW]       = r_p_cq03h[(l * 4 + 0) * PW +: PW];
    assign f_prd_cq03h[(l * 3 + 1) * PW +: 2 * PW] = r_p_cq03h[(l * 4 + 2) * PW +: 2 * PW];
    assign f_gold_cq03h[l * GW +: GW] = r_g_cq03h[(l * 4 + 3) * GW +: GW];
    assign f_pold_cq03h[l * PW +: PW] = r_p_cq03h[(l * 4 + 1) * PW +: PW];
  end
  ooe_ren2 #(.S(S), .R(R), .GW(GW), .GR(GR), .PW(PW), .LC(LC), .NS(NS), .FR(FR), .XL(XL)) u_ren2 (
    .ooe_core_clk, .ooe_rst_r00h, .sl_l_cq00h(f_sl_cq01h),
    .v_cq01h(l_v_cq02h & ~{R{act_cq02h}}), .slot_cq01h(l_slot_cq02h), .dst_cq01h(l_dst_cq02h), .gwe_cq01h(l_gwe_cq02h),
    .pdst_cq01h(l_pdst_cq02h), .pwe_cq01h(l_pwe_cq02h), .br_cq01h(l_br_cq02h), .ckpt_cq01h(l_ckpt_cq02h),
    .x_cq01h(l_x_cq02h), .w_cq01h(l_w_cq02h), .ws_cq01h(l_ws_cq02h), .lc_cq01h(lane_c_cq02h),
    .gname_cq02h(r_gname_cq03h), .gold_cq02h(f_gold_cq03h), .pname_cq02h(r_pname_cq03h), .pold_cq02h(f_pold_cq03h),
    .fill_cq02h(c_fl_cq03h),
    .src_cq02h(f_src_cq03h), .prd_cq02h(f_prd_cq03h), .swarp_cq02h(swarp_cq03h), .sctaid_cq02h(sctaid_cq03h),
    .swic_cq02h(swic_cq03h), .pay_cq04h(pay_cq05h), .home_cq03h(home_cq04h),
    .fl_l_cq02h(fl_l_cq03h), .fl_brl_cq02h(fl_brl_cq03h), .fl_v_cq03h(fl_v_cq04h), .fl_m_cq03h(fl_m_cq04h),
    .fl_mem_cq03h(fl_mem_cq04h), .fl_rs_cq03h(fl_rs_cq04h), .fl_gwe_cq03h(fl_gwe_cq04h), .fl_dst_cq03h(fl_dst_cq04h),
    .fl_gname_cq03h(fl_gname_cq04h), .fl_gold_cq03h(fl_gold_cq04h), .fl_gsec_cq03h(fl_gsec_cq04h),
    .fl_pwe_cq03h(fl_pwe_cq04h), .fl_pdst_cq03h(fl_pdst_cq04h), .fl_pname_cq03h(fl_pname_cq04h),
    .fl_pold_cq03h(fl_pold_cq04h), .fl_pfree_cq03h(fl_pfree_cq04h), .fl_br_cq03h(fl_br_cq04h),
    .fl_ckpt_cq03h(fl_ckpt_cq04h), .fl_ptaken_cq03h(fl_ptaken_cq04h), .fl_ret_cq03h(fl_ret_cq04h),
    .fl_gmask_cq03h(fl_gmask_cq04h), .fl_pcn_cq04h(fl_pcn_cq05h), .fl_tgt_cq04h(fl_tgt_cq05h),
    .fl_pchi_cq03h(fl_pchi_cq04h), .fl_gnsec_cq03h(fl_gnsec_cq04h), .fl_palloc_cq03h(fl_palloc_cq04h),
    .fl_store_cq03h(fl_store_cq04h), .fl_wc_cq03h(fl_wc_cq04h), .fl_wv_cq03h(fl_wv_cq04h)
`ifdef CCV_CHECK_RENAME
    , .ctl_pst_cq03h(ctl_pst_cq04h)
`endif
    );
  // -- Rename's counters (slice 7b; OI-73, OI-74, OI-75; OA's revs 207, 208, 213-216)
  // The takes reach the counters a cycle late, from the Rename 1 register:
  // each class's take and each slot's names, one-hot. Each counter is
  // lagged (it lacks last cycle's take), and every reader subtracts that
  // take, so each sees the on-time value: the go's pool registers through
  // their correction (pl), the floors and rooms in logic.
  // How many of R bits are set, one-hot: a thermometer formed pairwise
  // (bit j - 1: j or more), then its edge.
  function automatic logic [R:0] oh_count(input logic [R-1:0] v);
    logic [RP2*(R+1)-1:0] t;   // RP2 thermometers of R + 1 bits, bit 0 always set
    logic [R:0] a, b, y;
    t = '0;
    for (int i = 0; i < RP2; i++) t[i * (R + 1)] = 1'b1;
    for (int i = 0; i < R; i++) t[i * (R + 1) + 1] = v[i];
    for (int l = 1; l < RP2; l = l * 2)
      for (int i = 0; i + l < RP2; i = i + 2 * l) begin
        a = t[i * (R + 1) +: R + 1];
        b = t[(i + l) * (R + 1) +: R + 1];
        for (int j = 0; j <= R; j++) begin
          y[j] = 1'b0;
          for (int k = 0; k <= j; k++) y[j] = y[j] | (a[k] & b[j - k]);
        end
        t[i * (R + 1) +: R + 1] = y;
      end
    for (int j = 0; j <= R; j++) oh_count[j] = t[j] && (j == R || !t[j == R ? 0 : j + 1]);
  endfunction
  function automatic logic [$clog2(R+1)-1:0] oh_val(input logic [R:0] oh);
    logic [$clog2(R+1)-1:0] n;
    n = '0;
    for (int i = 0; i <= R; i++) if (oh[i]) n = n | $clog2(R+1)'(i);
    oh_val = n;
  endfunction
  logic [R-1:0] tk_r_cq02h, tk_m_cq02h, tk_g_cq02h, tk_p_cq02h;
  logic [S*R-1:0] tk_gs_cq02h, tk_ps_cq02h;
  always_comb
    for (int l = 0; l < R; l++) begin
      tk_r_cq02h[l] = l_v_cq02h[l] && l_x_cq02h[l * XL] && (!l_x_cq02h[l * XL + 1] || l_x_cq02h[l * XL + 2]);
      tk_m_cq02h[l] = l_v_cq02h[l] && l_x_cq02h[l * XL] && l_x_cq02h[l * XL + 1];
      tk_g_cq02h[l] = l_v_cq02h[l] && l_gwe_cq02h[l];
      tk_p_cq02h[l] = l_v_cq02h[l] && l_pwe_cq02h[l];
      for (int s = 0; s < S; s++) begin
        // Under rb the lanes are the restore's, at the front's slot (one-hot
        // fo, rb_lanes_zero); otherwise the slot is the lane's own.
        tk_gs_cq02h[s * R + l] = tk_g_cq02h[l] && (rb_cq02h ? fo_cq02h[s] : e_slot_cq02h[l * LS +: LS] == LS'(s));
        tk_ps_cq02h[s * R + l] = tk_p_cq02h[l] && (rb_cq02h ? fo_cq02h[s] : e_slot_cq02h[l * LS +: LS] == LS'(s));
      end
    end
  // The same takes, each class's from its own x bits and then selected per
  // lane (lane_c is one-hot or zero, as ooe_ren1's fx reads it), so the
  // port select loads neither l_x nor the take terms.
  logic [NC-1:0] cr_cq01h, cm_cq01h, cmem_cq01h;
  logic [R-1:0]  kr_cq02h, km_cq02h, kmem_cq02h;
  always_comb begin
    for (int c = 0; c < NC; c++) begin
      cr_cq01h[c]   = c_xl_cq01h[c * XL] && (!c_xl_cq01h[c * XL + 1] || c_xl_cq01h[c * XL + 2]);
      cm_cq01h[c]   = c_xl_cq01h[c * XL] && c_xl_cq01h[c * XL + 1];
      cmem_cq01h[c] = c_xl_cq01h[c * XL + 1];
    end
    for (int l = 0; l < R; l++) begin
      kr_cq02h[l]   = lane_v_cq02h[l] && |(lane_c_cq02h[l * NC +: NC] & cr_cq01h);
      km_cq02h[l]   = lane_v_cq02h[l] && |(lane_c_cq02h[l * NC +: NC] & cm_cq01h);
      kmem_cq02h[l] = |(lane_c_cq02h[l * NC +: NC] & cmem_cq01h);
    end
  end
  always_ff @(posedge ooe_core_clk)
    if (r1_en_cq02h) d_ppk_cq03h <= ports_tk(kr_cq02h, km_cq02h, kmem_cq02h);
  logic [R:0]       tq_r_cq03h, tq_m_cq03h, tq_g_cq03h, tq_p_cq03h;
  logic             tqa_cq03h;   // the take register holds a restore's rows (piece (f))
  logic [S*(R+1)-1:0] tq_gs_cq03h, tq_ps_cq03h;
  logic             tq_nz_cq03h, tq_en_cq02h;
  assign tq_nz_cq03h = !tq_r_cq03h[0] || !tq_m_cq03h[0] || !tq_g_cq03h[0] || !tq_p_cq03h[0];
  assign tq_en_cq02h = r1_en_cq02h || tq_nz_cq03h;
  // The go reads its own copy of the four class takes, so u_go.pl reads one
  // register directly: the loop u_go.wb/wt -> takes -> pl_cq03h -> u_go.pl
  // is declared in ooe_rename.feedback.json (OI-207, OA-489). The control
  // no-take-q blinds only the go's copy.
`ifdef CCV_CHECK_RENAME
  assign pl_nx_cq02h = ctl_notq ? {4{(R + 1)'(1)}}
                     : {oh_count(tk_p_cq02h), oh_count(tk_g_cq02h), oh_count(tk_m_cq02h), oh_count(tk_r_cq02h)};
`else
  assign pl_nx_cq02h = {oh_count(tk_p_cq02h), oh_count(tk_g_cq02h), oh_count(tk_m_cq02h), oh_count(tk_r_cq02h)};
`endif
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      tq_r_cq03h  <= (R + 1)'(1);
      tq_m_cq03h  <= (R + 1)'(1);
      tq_g_cq03h  <= (R + 1)'(1);
      tq_p_cq03h  <= (R + 1)'(1);
      tq_gs_cq03h <= {S{(R + 1)'(1)}};
      tq_ps_cq03h <= {S{(R + 1)'(1)}};
      pl_cq03h    <= {4{(R + 1)'(1)}};
      tqa_cq03h   <= 1'b0;
    end else if (tq_en_cq02h) begin
      pl_cq03h   <= pl_nx_cq02h;
      tqa_cq03h  <= act_cq02h;
      tq_r_cq03h <= oh_count(tk_r_cq02h);
      tq_m_cq03h <= oh_count(tk_m_cq02h);
      tq_g_cq03h <= oh_count(tk_g_cq02h);
      tq_p_cq03h <= oh_count(tk_p_cq02h);
      for (int s = 0; s < S; s++) begin
        tq_gs_cq03h[s * (R + 1) +: R + 1] <= oh_count(tk_gs_cq02h[s * R +: R]);
        tq_ps_cq03h[s * (R + 1) +: R + 1] <= oh_count(tk_ps_cq02h[s * R +: R]);
      end
    end
  end
  // The counters: RS room per class (up by ooe_rs's frees), free names (up
  // by the free lists' counts, two edges after the free: OI-75 (b)), and
  // each slot's floor and ceiling remainders (arch + floor or ceiling, less
  // held; down by its names, up by its frees). Each takes its lagged take.
  // Clocked while a take is registered, a free list counts a free, or
  // ooe_rs's free lead came (its flop); the pool registers likewise.
  // A class's confirmations, counted to F as a thermometer (bit k: more
  // than k), by a tree of saturating merges: a pair's bit k is either's,
  // or a's bit i with b's bit k-1-i.
  function automatic logic [F-1:0] th_merge(input logic [F-1:0] a, input logic [F-1:0] b);
    logic [F-1:0] c;
    for (int k = 0; k < F; k++) begin
      c[k] = a[k] | b[k];
      for (int i = 0; i < k; i++) c[k] = c[k] | (a[i] & b[k - 1 - i]);
    end
    th_merge = c;
  endfunction
  function automatic logic [F-1:0] sat_th(input logic [N-1:0] v, input int lo, input int hi);
    logic [N*F-1:0] t;
    t = '0;
    for (int i = lo; i < hi; i++) t[i * F] = v[i];
    for (int w = 1; w < N; w = w * 2)
      for (int i = lo; i + w < hi; i = i + 2 * w)
        t[i * F +: F] = th_merge(t[i * F +: F], t[(i + w) * F +: F]);
    sat_th = t[lo * F +: F];
  endfunction
  logic [N-1:0] cf_cq01h;                   // this cycle's confirmations, ooe_rs's (ooe_conf)
  logic [F-1:0] fpr_cq01h, fpm_cq01h;       // their counts, to F, per class
  always_comb begin
    for (int i = 0; i < N; i++) cf_cq01h[i] = ooe_conf(cn_cq01h[i] | cy_cq01h[i], 1'b1, fin_cq01h[i], cy_cq01h[i]);
    fpr_cq01h = sat_th(cf_cq01h, 0, NR);
    fpm_cq01h = sat_th(cf_cq01h, NR, N);
  end
  `CCV_ASSERT(cn_cy_apart, (cn_cq01h & cy_cq01h) == '0)
  // Saturated at XM for a pool register.
  function automatic logic [LX-1:0] sat_x(input logic [CG:0] v);
    sat_x = $signed(v) < 0 ? '0 : (v > (CG+1)'(XM) ? LX'(XM) : LX'(v));
  endfunction
  // A remainder less a take, at 0 and saturated at LU bits.
  function automatic logic [LU-1:0] rem_of(input logic [HW-1:0] u, input logic [R:0] oh);
    logic [HW-1:0] d;
    d = u - HW'(oh_val(oh));
    rem_of = $signed(d) <= 0 ? '0 : ($signed(d) >= $signed(HW'((1 << LU) - 1)) ? '1 : LU'(d));
  endfunction

  logic [CR-1:0]   rcl_cq04h, rcl_nx_cq03h;
  logic [CM-1:0]   mcl_cq04h, mcl_nx_cq03h;
  logic [S*HW-1:0] ufg_cq04h, ucg_cq04h, ufp_cq04h, ucp_cq04h;            // floor and ceiling remainders, GPR and predicate
  logic [S*HW-1:0] ufg_nx_cq03h, ucg_nx_cq03h, ufp_nx_cq03h, ucp_nx_cq03h;
  logic [4*LX-1:0] bx_nx_cq03h;
  // The names above every floor: the names no slot holds less its floor
  // still unspent. Every allocated name is a slot's, so the free names,
  // lagged, are the pool less every slot's lagged held, and the two terms
  // sum to the pool less, per slot, its floor or its held past it, the
  // larger: K - the held past each floor, K the pool less every floor.
  // Registered from the remainders, which lack last cycle's take, the
  // pool register lacks two cycles' (OI-76): the older, registered now,
  // is taken here, and the go corrects for the newer. One carry-save tree
  // (ccv_common_csa): each slot's remainder where it is negative (held past its
  // floor), and K less the older take, a select of constants.
  function automatic logic [CG:0] past_floor(input logic [HW-1:0] u);
    past_floor = u[HW-1] ? (CG+1)'($signed(u)) : '0;
  endfunction
  function automatic logic [CG:0] k_less(input logic [R:0] oh, input int k);
    logic [CG:0] x;
    x = '0;
    for (int j = 0; j <= R; j++) x = x | ({(CG + 1){oh[j]}} & (CG+1)'(k - j));
    k_less = x;
  endfunction
  function automatic logic [(S+1)*(CG+1)-1:0] pool_ops(input logic [S*HW-1:0] u, input logic [CG:0] kt);
    logic [(S+1)*(CG+1)-1:0] x;
    for (int s = 0; s < S; s++) x[s * (CG + 1) +: CG + 1] = past_floor(u[s * HW +: HW]);
    x[S * (CG + 1) +: CG + 1] = kt;
    pool_ops = x;
  endfunction
  // The older takes, as a control leaves them. A restore's rows are none
  // (piece (f)): the model holds a restore-allocate's names at once
  // (Slot::held_gpr), never as a take of the go, so they reach the pool
  // only through the counters (tqa: the take register held a restore).
  logic [R:0] tqo_g_cq03h, tqo_p_cq03h;
`ifdef CCV_CHECK_RENAME
  assign tqo_g_cq03h = (ctl_notq2 || (tqa_cq03h && !ctl_notqa)) ? (R + 1)'(1) : tq_g_cq03h;
  assign tqo_p_cq03h = (ctl_notq2 || (tqa_cq03h && !ctl_notqa)) ? (R + 1)'(1) : tq_p_cq03h;
`else
  assign tqo_g_cq03h = tqa_cq03h ? (R + 1)'(1) : tq_g_cq03h;
  assign tqo_p_cq03h = tqa_cq03h ? (R + 1)'(1) : tq_p_cq03h;
`endif
  for (genvar c = 0; c < 2; c++) begin : g_pool
    logic [(S+1)*(CG+1)-1:0] op_cq04h;
    logic [CG:0]             sum_cq04h;
    logic [2*(CG+1)-1:0]     pr_cq04h;    // the tree's pair, unread
    assign op_cq04h = c == 0 ? pool_ops(ufg_cq04h, k_less(tqo_g_cq03h, NG - S * (AG + FLG)))
                             : pool_ops(ufp_cq04h, k_less(tqo_p_cq03h, NP - S * (AP + FLP)));
    ccv_common_csa #(.N(S + 1), .W(CG + 1)) u_pool (.op(op_cq04h), .sum(sum_cq04h), .pair(pr_cq04h));
  end
  // The RS counters' prompt count arrives last (ooe_wake's fin through the
  // thermometer), so each counter's next value, and its pool register's, is
  // formed for every count 0..F from the rest, and the thermometer selects
  // one (a carry-select on the count; OA-645 (c)).
  function automatic logic [F:0] th_oh(input logic [F-1:0] t);
    logic [F:0] o;
    o[0] = !t[0];
    for (int k = 1; k < F; k++) o[k] = t[k - 1] & !t[k];
    o[F] = t[F - 1];
    th_oh = o;
  endfunction
  logic [F:0] fsr_cq02h, fsm_cq02h;       // the counts, one-hot
  // rs_free_lag 1 (OA 650): the counters take the prompt count an edge
  // after the frees, as ooe_rs's registered pick sees them, so it comes
  // from a register (fq), clocked with the frees' lead and an edge more to
  // clear.
  logic         rsf_en_cq01h;
  logic [F-1:0] fqr_cq02h, fqm_cq02h;
  logic         fqv_cq02h;
  logic         fq_en_cq01h;
  assign fq_en_cq01h = rsf_en_cq01h || fqv_cq02h;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      fqr_cq02h <= '0;
      fqm_cq02h <= '0;
      fqv_cq02h <= 1'b0;
    end else if (fq_en_cq01h) begin
      fqr_cq02h <= fpr_cq01h;
      fqm_cq02h <= fpm_cq01h;
      fqv_cq02h <= fpr_cq01h[0] || fpm_cq01h[0];
    end
  end
  assign fsr_cq02h = th_oh(fqr_cq02h);
  assign fsm_cq02h = th_oh(fqm_cq02h);
  // A counter's next value, or its pool register's (px), at the count fs
  // selects.
  function automatic logic [CG:0] rs_sel(input logic [CG:0] c, input logic [CG:0] fl, input logic [R:0] tq,
                                         input logic [F:0] fs, input logic px);
    logic [CG:0] x, v;
    x = '0;
    for (int k = 0; k < F + 1; k++) begin
      v = c + fl - (CG+1)'(oh_val(tq)) + (CG+1)'(k);
      x = x | ({(CG + 1){fs[k]}} & (px ? (CG+1)'(sat_x(v)) : v));
    end
    rs_sel = x;
  endfunction
  always_comb begin
    rcl_nx_cq03h = CR'(rs_sel((CG+1)'(rcl_cq04h), (CG+1)'(flr_cq01h), tq_r_cq03h, fsr_cq02h, 1'b0));
    mcl_nx_cq03h = CM'(rs_sel((CG+1)'(mcl_cq04h), (CG+1)'(flm_cq01h), tq_m_cq03h, fsm_cq02h, 1'b0));
    // The pool registers: RS room; names less every slot's floor owed,
    // from held before last cycle's takes (OI-74 (iii)), and less the
    // older take (OI-76).
    bx_nx_cq03h[0 * LX +: LX] = LX'(rs_sel((CG+1)'(rcl_cq04h), (CG+1)'(flr_cq01h), tq_r_cq03h, fsr_cq02h, 1'b1));
    bx_nx_cq03h[1 * LX +: LX] = LX'(rs_sel((CG+1)'(mcl_cq04h), (CG+1)'(flm_cq01h), tq_m_cq03h, fsm_cq02h, 1'b1));
    bx_nx_cq03h[2 * LX +: LX] = sat_x(g_pool[0].sum_cq04h);
    bx_nx_cq03h[3 * LX +: LX] = sat_x(g_pool[1].sum_cq04h);
  end
  // Each slot's remainders at the next edge: the remainder, its lagged
  // take's negation and its frees' pair, one carry-save tree each (ccv_common_csa).
  // A one-hot take's negation, a remainder wide: a select of constants.
  function automatic logic [HW-1:0] oh_neg(input logic [R:0] oh);
    logic [HW-1:0] x;
    x = '0;
    for (int k = 0; k <= R; k++) x = x | ({HW{oh[k]}} & (HW'(0) - HW'(k)));
    oh_neg = x;
  endfunction
  // A slot's frees, its pair's two counts each widened to a remainder's
  // width. Every operand of the free list's tree is a count and their sum
  // is under 2^LT, so no compressor drops a carry: the two sum to the
  // frees exactly.
  function automatic logic [2*HW-1:0] g_pair(input logic [S*2*GLT-1:0] f, input int s);
    g_pair = {HW'(f[(2 * s + 1) * GLT +: GLT]), HW'(f[2 * s * GLT +: GLT])};
  endfunction
  function automatic logic [2*HW-1:0] p_pair(input logic [S*2*PLT-1:0] f, input int s);
    p_pair = {HW'(f[(2 * s + 1) * PLT +: PLT]), HW'(f[2 * s * PLT +: PLT])};
  endfunction
  for (genvar s = 0; s < S; s++) begin : g_rem
    logic [HW-1:0] ntg_cq03h, ntp_cq03h;     // the lagged takes, negated
    logic [4*HW-1:0] gop_cq04h, cgop_cq04h;
    logic [4*HW-1:0] pop_cq04h, cpop_cq04h;
    logic [2*HW-1:0] fgp_cq03h, cgp_cq03h, fpp_cq03h, cpp_cq03h;   // the trees' pairs, unread
    assign ntg_cq03h = oh_neg(tq_gs_cq03h[s * (R + 1) +: R + 1]);
    assign ntp_cq03h = oh_neg(tq_ps_cq03h[s * (R + 1) +: R + 1]);
    assign gop_cq04h  = {g_pair(gfsp_cq03h, s), ntg_cq03h, ufg_cq04h[s * HW +: HW]};
    assign cgop_cq04h = {g_pair(gfsp_cq03h, s), ntg_cq03h, ucg_cq04h[s * HW +: HW]};
    assign pop_cq04h  = {p_pair(pfsp_cq03h, s), ntp_cq03h, ufp_cq04h[s * HW +: HW]};
    assign cpop_cq04h = {p_pair(pfsp_cq03h, s), ntp_cq03h, ucp_cq04h[s * HW +: HW]};
    ccv_common_csa #(.N(4), .W(HW)) u_fg (.op(gop_cq04h), .sum(ufg_nx_cq03h[s * HW +: HW]), .pair(fgp_cq03h));
    ccv_common_csa #(.N(4), .W(HW)) u_cg (.op(cgop_cq04h), .sum(ucg_nx_cq03h[s * HW +: HW]), .pair(cgp_cq03h));
    ccv_common_csa #(.N(4), .W(HW)) u_fp (.op(pop_cq04h), .sum(ufp_nx_cq03h[s * HW +: HW]), .pair(fpp_cq03h));
    ccv_common_csa #(.N(4), .W(HW)) u_cp (.op(cpop_cq04h), .sum(ucp_nx_cq03h[s * HW +: HW]), .pair(cpp_cq03h));
  end
  logic cnt_en_cq03h;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) rsf_en_cq01h <= 1'b0;
    else          rsf_en_cq01h <= rsf_l_cq00h;
  end
  assign cnt_en_cq03h = tq_nz_cq03h || rsf_en_cq01h || fqv_cq02h || gfsp_cq03h != '0 || pfsp_cq03h != '0;
  // The RS pool registers are formed from the counters' next values, so
  // they are clocked with them. The names' are formed from the remainders
  // as they stand, less the older take: clocked while a names' take is
  // registered, and an edge after the remainders move (nv). They change
  // on few of those cycles, the GPR pool mostly at XM and the predicates'
  // mostly at its floors' (CG-3, waived: rtl/cg-waivers.json); with the
  // counters, under their enable and nv, that gate fell to 68% in medium.
  logic nv_cq04h, nv_nx_cq03h, pxn_en_cq03h;
  logic [2*LX-1:0] pxr_cq04h, pxn_cq04h;   // RS RCU, MIU; GPR, predicate names
  assign px_cq04h = {pxn_cq04h, pxr_cq04h};
  assign nv_nx_cq03h  = !tq_g_cq03h[0] || !tq_p_cq03h[0] || gfsp_cq03h != '0 || pfsp_cq03h != '0;
  assign pxn_en_cq03h = nv_cq04h || !tq_g_cq03h[0] || !tq_p_cq03h[0];
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      rcl_cq04h <= CR'(NR);
      mcl_cq04h <= CM'(NM);
      ufg_cq04h <= {S{HW'(AG + FLG)}};
      ucg_cq04h <= {S{HW'(AG + CLG)}};
      ufp_cq04h <= {S{HW'(AP + FLP)}};
      ucp_cq04h <= {S{HW'(AP + CLP)}};
      pxr_cq04h <= {sat_x((CG+1)'(NM)), sat_x((CG+1)'(NR))};
    end else if (cnt_en_cq03h) begin
      rcl_cq04h <= rcl_nx_cq03h;
      mcl_cq04h <= mcl_nx_cq03h;
      ufg_cq04h <= ufg_nx_cq03h;
      ucg_cq04h <= ucg_nx_cq03h;
      ufp_cq04h <= ufp_nx_cq03h;
      ucp_cq04h <= ucp_nx_cq03h;
      pxr_cq04h <= bx_nx_cq03h[0 +: 2 * LX];
    end
  end
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      nv_cq04h <= 1'b0;
      pxn_cq04h <= {sat_x((CG+1)'(NP) - (CG+1)'(S * (AP + FLP))),
                                     sat_x((CG+1)'(NG) - (CG+1)'(S * (AG + FLG)))};
    end else begin
      nv_cq04h <= nv_nx_cq03h;
      if (pxn_en_cq03h) pxn_cq04h <= bx_nx_cq03h[2 * LX +: 2 * LX];
    end
  end
  // The rooms' lagged takes, as a control leaves them (no-room-take: none).
  logic [S*(R+1)-1:0] tqr_gs_cq03h, tqr_ps_cq03h;
`ifdef CCV_CHECK_RENAME
  assign tqr_gs_cq03h = ctl_norq ? {S{(R + 1)'(1)}} : tq_gs_cq03h;
  assign tqr_ps_cq03h = ctl_norq ? {S{(R + 1)'(1)}} : tq_ps_cq03h;
`else
  assign tqr_gs_cq03h = tq_gs_cq03h;
  assign tqr_ps_cq03h = tq_ps_cq03h;
`endif
  // The readers: the corrections, each class's lagged take; a slot's floor
  // unmet (an occupied slot's) and its room to its ceiling, each its
  // remainder less its lagged take.
  always_comb
    for (int s = 0; s < S; s++) begin
      unmet_g_cq04h[s * LU +: LU] = occ_cq01h[s] ? rem_of(ufg_cq04h[s * HW +: HW], tq_gs_cq03h[s * (R + 1) +: R + 1]) : '0;
      unmet_p_cq04h[s * LU +: LU] = occ_cq01h[s] ? rem_of(ufp_cq04h[s * HW +: HW], tq_ps_cq03h[s * (R + 1) +: R + 1]) : '0;
      room_g_cq04h[s * LU +: LU]  = rem_of(ucg_cq04h[s * HW +: HW], tqr_gs_cq03h[s * (R + 1) +: R + 1]);
      room_p_cq04h[s * LU +: LU]  = rem_of(ucp_cq04h[s * HW +: HW], tqr_ps_cq03h[s * (R + 1) +: R + 1]);
    end
  // OI-134 (OI-114's registered form, OA's rev 358): the go reads each
  // slot's unmet a cycle late, from a register, less the names its last
  // take wrote (the lagged take, tq_gs/tq_ps); none read on time. The
  // register takes, per slot (its GPR and predicate unmets, and whether it
  // was occupied), only when the unmet can move: a slot's occupancy
  // changed at the last edge (that slot's alone: a slot's unmet reads only
  // its own occupancy and remainders; and every slot once out of reset, since a
  // slot may be occupied from the first cycle, its lead held off in
  // reset), or, in an occupied slot, frees reached the remainders at it
  // or the slot's take of a class is registered now. A class whose unmet
  // is 0 stands there under a take (its floor is met), and one at the
  // ceiling of LU bits whose remainder is a whole take above it stands
  // there under anything. The edge that clears a lagged take also takes
  // it from the remainder, so the unmet stands then (CG-3: clocked on
  // cnt_en a cycle late, it changed on half its cycles).
  // None reads sel: a load on it remaps Rename 1's q_gv cone.
  logic [S*LU-1:0] ur_g_cq05h, ur_p_cq05h;
  logic [S-1:0]    ur_oc_cq05h;     // the occupancy the register took with (1, not known, from reset)
  logic [S-1:0]    ur_o_cq02h;      // each slot's occupancy changed at the last edge
  logic [S-1:0]    ur_fg_cq04h;     // GPR frees reached each slot's remainder
  logic [S-1:0]    ur_fp_cq04h;     // predicate frees reached each slot's remainder
  logic [S-1:0]    ur_en_cq04h;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) begin
      ur_o_cq02h <= '1;
      ur_fg_cq04h <= '0;
      ur_fp_cq04h <= '0;
    end else begin
      ur_o_cq02h <= occ_l_cq00h ^ occ_cq01h;
      for (int s = 0; s < S; s++) begin
        ur_fg_cq04h[s] <= g_pair(gfsp_cq03h, s) != '0;
        ur_fp_cq04h[s] <= p_pair(pfsp_cq03h, s) != '0;
      end
    end
  end
  // A class stands at the top when its register holds the ceiling of LU
  // bits and its remainder is a whole take above it.
  function automatic logic top_of(input logic [LU-1:0] u, input logic [HW-1:0] f);
    top_of = u == '1 && $signed(f) >= $signed(HW'((1 << LU) - 1 + R));
  endfunction
  logic [S-1:0] hg_cq05h, hp_cq05h;        // a class standing at the top
  always_comb
    for (int s = 0; s < S; s++) begin
      hg_cq05h[s] = top_of(ur_g_cq05h[s * LU +: LU], ufg_cq04h[s * HW +: HW]);
      hp_cq05h[s] = top_of(ur_p_cq05h[s * LU +: LU], ufp_cq04h[s * HW +: HW]);
      ur_en_cq04h[s] = (ur_o_cq02h[s] && !rst_r01h)
                    || (ur_oc_cq05h[s] && ur_fg_cq04h[s] && !hg_cq05h[s])
                    || (ur_oc_cq05h[s] && ur_fp_cq04h[s] && !hp_cq05h[s])
                    || (ur_oc_cq05h[s] && !tq_gs_cq03h[s * (R + 1)] && ur_g_cq05h[s * LU +: LU] != '0 && !hg_cq05h[s])
                    || (ur_oc_cq05h[s] && !tq_ps_cq03h[s * (R + 1)] && ur_p_cq05h[s * LU +: LU] != '0 && !hp_cq05h[s]);
    end
  for (genvar s = 0; s < S; s++) begin : g_ur
    always_ff @(posedge ooe_core_clk) begin
      if (rst_r01h) begin
        ur_g_cq05h[s * LU +: LU] <= '0;
        ur_p_cq05h[s * LU +: LU] <= '0;
        ur_oc_cq05h[s]           <= 1'b1;
      end else if (ur_en_cq04h[s]) begin
        ur_g_cq05h[s * LU +: LU] <= unmet_g_cq04h[s * LU +: LU];
        ur_p_cq05h[s * LU +: LU] <= unmet_p_cq04h[s * LU +: LU];
        ur_oc_cq05h[s]           <= occ_cq01h[s];
      end
    end
  end
  // An unmet less a take, one-hot, at 0.
  function automatic logic [LU-1:0] less_oh(input logic [LU-1:0] u, input logic [R:0] oh, input logic on);
    logic [LU:0] d;
    d = {1'b0, u} - (on ? (LU + 1)'(oh_val(oh)) : '0);
    less_oh = d[LU] ? '0 : d[LU-1:0];
  endfunction
`ifdef CCV_CHECK_RENAME
  logic [S*LU-1:0] ux_g_cq05h, ux_p_cq05h;     // the controls' unmet: on time, or registered
  logic            ux_lt_cq05h;                 // the last take subtracted
  assign ux_g_cq05h  = ctl_unow ? unmet_g_cq04h : ur_g_cq05h;
  assign ux_p_cq05h  = ctl_unow ? unmet_p_cq04h : ur_p_cq05h;
  assign ux_lt_cq05h = !ctl_unow && !ctl_nolt;
`else
  logic [S*LU-1:0] ux_g_cq05h, ux_p_cq05h;
  logic            ux_lt_cq05h;
  assign ux_g_cq05h  = ur_g_cq05h;
  assign ux_p_cq05h  = ur_p_cq05h;
  assign ux_lt_cq05h = 1'b1;
`endif
  always_comb
    for (int s = 0; s < S; s++) begin
      ug_go_cq05h[s * LU +: LU] = less_oh(ux_g_cq05h[s * LU +: LU], tq_gs_cq03h[s * (R + 1) +: R + 1], ux_lt_cq05h);
      up_go_cq05h[s * LU +: LU] = less_oh(ux_p_cq05h[s * LU +: LU], tq_ps_cq03h[s * (R + 1) +: R + 1], ux_lt_cq05h);
    end
  // The go's change lead for its fits' clocks: a superset, from the
  // registered sel (a take may come), a registered take, the counters'
  // or pool registers' enable, a slot's occupancy changing, the unmet's
  // register taking (OI-134; its take terms are within cnt_en).
`ifdef CCV_CHECK_RENAME
  // pool-en-short: no lead, so a take, a free or the unmet's register moves
  // the go's inputs unled. (Its sel term alone is never caught in 25 seeds:
  // there the sel term covers every change the bench makes.)
  assign pool_en_cq04h = !ctl_pels && (sel_cq02h != '0 || (cnt_en_cq03h || nv_cq04h || occ_l_cq00h != occ_cq01h || ur_o_cq02h != '0 || (ur_fg_cq04h | ur_fp_cq04h) != '0));
`else
  assign pool_en_cq04h = sel_cq02h != '0 || cnt_en_cq03h || nv_cq04h || occ_l_cq00h != occ_cq01h || ur_o_cq02h != '0 || (ur_fg_cq04h | ur_fp_cq04h) != '0;
`endif
`ifdef CCV_CHECK_RENAME
  // Free names on time: the pool less every slot's held, on time.
  // Ten bits, signed: the 8-bit credit the bench compares, and a sign the
  // over-grant check reads (a pool of 128 or more sets bit 7 unsigned).
  function automatic logic [9:0] names_on(input logic [S*HW-1:0] u, input logic [R:0] tq, input int n, input int w);
    logic [9:0] x;
    x = 10'(n) - 10'(oh_val(tq));
    for (int s = 0; s < S; s++) x = x - 10'(w) + 10'($signed(u[s * HW +: HW]));   // a remainder is signed
    names_on = x;
  endfunction
  logic [9:0] chk_gn_cq04h, chk_pn_cq04h;
  assign chk_gn_cq04h = names_on(ufg_cq04h, tq_g_cq03h, NG, AG + FLG);
  assign chk_pn_cq04h = names_on(ufp_cq04h, tq_p_cq03h, NP, AP + FLP);
  assign chk_cred_cq04h = {chk_pn_cq04h[7:0], chk_gn_cq04h[7:0], 8'(mcl_cq04h - CM'(oh_val(tq_m_cq03h))),
                           8'(rcl_cq04h - CR'(oh_val(tq_r_cq03h)))};
  assign chk_unmet_g_cq04h = unmet_g_cq04h;
  assign chk_unmet_p_cq04h = unmet_p_cq04h;
  assign chk_room_g_cq04h  = room_g_cq04h;
  assign chk_room_p_cq04h  = room_p_cq04h;
  // No over-grant at the full deficit (OA-489, the u_go loop): the go
  // decides on counters three cycles behind its takes, so each credit and
  // each slot's room, on time (every take in flight subtracted), stays at
  // or above zero. A dropped in-flight term (the controls no-take-q,
  // no-take-q2, no-last-take) can break it.
  logic [S-1:0] chk_rg_ok_cq04h, chk_rp_ok_cq04h;
  always_comb
    for (int s = 0; s < S; s++) begin
      chk_rg_ok_cq04h[s] = !(1'(HW'(ucg_cq04h[s * HW +: HW] - HW'(oh_val(tq_gs_cq03h[s * (R + 1) +: R + 1]))) >> (HW - 1)));
      chk_rp_ok_cq04h[s] = !(1'(HW'(ucp_cq04h[s * HW +: HW] - HW'(oh_val(tq_ps_cq03h[s * (R + 1) +: R + 1]))) >> (HW - 1)));
    end
  `CCV_ASSERT(no_over_grant_names, !chk_gn_cq04h[9] && !chk_pn_cq04h[9])
  `CCV_ASSERT(no_over_grant_rs, rcl_cq04h >= CR'(oh_val(tq_r_cq03h)) && mcl_cq04h >= CM'(oh_val(tq_m_cq03h)))
  `CCV_ASSERT(no_over_grant_room, chk_rg_ok_cq04h == '1 && chk_rp_ok_cq04h == '1)
`endif

  // -- Rename 2 ---------------------------------------------------------------
  // Each lane's fields as ooe_rendep reads them: a uop that takes an RS
  // entry, its class bits and attributes, its names and reads (the
  // predicate reads in its order: guard, q0, q1, the old destination).
  logic [R-1:0]       d_v_cq03h, d_mem_cq03h, d_cp_cq03h, d_atom_cq03h, d_cguard_cq03h, d_cnone_cq03h, d_nob_cq03h,
                      d_spec_cq03h;
  logic [R*4-1:0]     d_gsv_cq03h, d_psv_cq03h;
  logic [R*4*PW-1:0]  d_psn_cq03h;
  logic [R*3-1:0]     d_cg_cq03h, d_unit_cq03h, d_pg_cq03h;
  for (genvar l = 0; l < R; l++) begin : g_d
    localparam int X = l * XL;
    assign d_v_cq03h[l]      = p_v_cq03h[l] && x_x_cq03h[X];
    assign d_mem_cq03h[l]    = x_x_cq03h[X + 1];
    assign d_cp_cq03h[l]     = x_x_cq03h[X + 2];
    assign d_atom_cq03h[l]   = x_x_cq03h[X + 3];
    assign d_cguard_cq03h[l] = x_x_cq03h[X + 4];
    assign d_cnone_cq03h[l]  = x_x_cq03h[X + 5];
    assign d_nob_cq03h[l]    = x_x_cq03h[X + 6];
    assign d_gsv_cq03h[l * 4 +: 4] = x_x_cq03h[X + 7 +: 4];
    assign d_psv_cq03h[l * 4 +: 4] = {x_x_cq03h[X + 13], x_x_cq03h[X + 12], x_x_cq03h[X + 12], x_x_cq03h[X + 11]};
    assign d_cg_cq03h[l * 3 +: 3]   = x_x_cq03h[X + 14 +: 3];
    assign d_unit_cq03h[l * 3 +: 3] = x_x_cq03h[X + 17 +: 3];
    assign d_pg_cq03h[l * 3 +: 3]   = x_x_cq03h[X + 20 +: 3];
    assign d_spec_cq03h[l]          = x_x_cq03h[X + 23];
    assign d_psn_cq03h[l * 4 * PW +: 4 * PW] = {r_p_cq03h[(l * 4 + 1) * PW +: PW], r_p_cq03h[(l * 4 + 3) * PW +: PW],
                                               r_p_cq03h[(l * 4 + 2) * PW +: PW], r_p_cq03h[(l * 4 + 0) * PW +: PW]};
  end
  logic [N-1:0]    eg_cq03h, ec_cq03h, ep_cq03h;
  logic [N*GW-1:0] egn_cq03h;
  logic [N*PW-1:0] epn_cq03h;
  logic [N*CW-1:0] ecv_cq03h;
  // The lead: a group enters Rename 2 next cycle while some slot has a
  // head (the go's registered sel, a superset of a take).
  ooe_rendep #(.N(N), .A(R), .NG(NN), .NP(NP), .NU(NU), .G(G), .CT(CT)) u_dep (
    .ooe_core_clk, .ooe_rst_r00h, .v_l_cq00h(|sel_cq02h), .v_cq01h(d_v_cq03h), .mem_cq01h(d_mem_cq03h),
    .cp_cq01h(d_cp_cq03h), .pp_cq01h(d_ppk_cq03h), .atom_cq01h(d_atom_cq03h), .gwe_cq01h(p_gwe_cq03h), .gname_cq01h(r_gname_cq03h),
    .pwe_cq01h(p_pwe_cq03h), .pname_cq01h(r_pname_cq03h), .gsv_cq01h(d_gsv_cq03h), .gsn_cq01h(r_g_cq03h),
    .psv_cq01h(d_psv_cq03h), .psn_cq01h(d_psn_cq03h), .cguard_cq01h(d_cguard_cq03h), .cg_cq01h(d_cg_cq03h),
    .cnone_cq01h(d_cnone_cq03h), .unit_cq01h(d_unit_cq03h), .pg_cq01h(d_pg_cq03h), .nob_cq01h(d_nob_cq03h),
    .spec_cq01h(d_spec_cq03h),
    .eg_cq01h(eg_cq03h), .egn_cq01h(egn_cq03h), .ep_cq01h(ep_cq03h), .epn_cq01h(epn_cq03h), .ecv_cq01h(ecv_cq03h),
    .gnt_v_cq01h(gnt_v_cq03h), .gnt_idx_cq01h(gnt_idx_cq03h),
    .row_prod_cq02h(row_prod_cq04h), .row_dep_cq02h(row_dep_cq04h), .row_code_cq02h(row_code_cq04h),
    .grp_dep_cq02h(grp_dep_cq04h), .grp_code_cq02h(grp_code_cq04h), .prv_dep_cq02h(prv_dep_cq04h),
    .prv_code_cq02h(prv_code_cq04h), .akind_cq02h(akind_cq04h), .acls_cq02h(acls_cq04h)
`ifdef CCV_CHECK_RENAME
    , .ctl_noprv_cq02h(ctl_noprv_cq04h)
`endif
    );

`ifdef CCV_CHECK_RENAME

  // pw_seen (OA 509, the u_ren1 pending-writer loop): each head's read of a
  // register that a pending-group port still in flight writes (granted at
  // 02, in Rename 1's register now, not yet in the map) names that port, the
  // last one, as its pending writer; it never takes the map's stale entry.
  // Recomputed here from the register's own lanes, apart from the go's
  // per-register writer map (p_gkm/p_pkm) and the valid the reads take.
  function automatic logic [R-1:0] chk_pw(input int s, input logic [3:0] a, input int k);
    logic [R-1:0] m, w;
    logic later;
    for (int p = 0; p < R; p++)
      m[p] = p_v_cq03h[p] && p_slot_cq03h[p * LS +: LS] == LS'(s) &&
             (k == 0 ? p_gwe_cq03h[p] && p_dst_cq03h[p * 4 +: 4] == a
                     : p_pwe_cq03h[p] && p_pdst_cq03h[p * 2 +: 2] == a[1:0]);
    later = 1'b0;
    for (int p = R - 1; p >= 0; p--) begin
      w[p]  = m[p] && !later;
      later = later || m[p];
    end
    chk_pw = w;
  endfunction
  logic chk_pw_ok_cq03h;
  always_comb begin
    chk_pw_ok_cq03h = 1'b1;
    for (int s = 0; s < S; s++)
      for (int h = 0; h < R; h++)
        for (int i = 0; i < 4; i++) begin
          logic [3:0] ga;
          logic [1:0] pa;
          ga = i < 3 ? c_src_cq01h[((h * S + s) * 3 + i) * 4 +: 4] : c_dst_cq01h[(h * S + s) * 4 +: 4];
          pa = i == 0 ? c_pguard_cq01h[(h * S + s) * 2 +: 2] : i == 1 ? c_pdst_cq01h[(h * S + s) * 2 +: 2]
             : c_pq_cq01h[((h * S + s) * 2 + (i % 2)) * 2 +: 2];
          if (c_gk_cq03h[((s * R + h) * 4 + i) * R +: R] != chk_pw(s, ga, 0) ||
              c_pk_cq03h[((s * R + h) * 4 + i) * R +: R] != chk_pw(s, {2'b00, pa}, 1))
            chk_pw_ok_cq03h = 1'b0;
        end
  end
  `CCV_ASSERT(pw_seen, chk_pw_ok_cq03h)

  // po_seen (OA 523 (a)(ii), the rename-to-rat loop's visibility): a read
  // of slot s's register at the edge the captured group (po_*, ooe_rat's
  // capture, written into its flops at this edge) holds a write to it
  // takes that group's name, the last such port's, unless a younger write
  // overrides it: a pending writer (c_gk/c_pk) or an in-group one
  // (c_gw/c_pw). Recomputed from the ports themselves, apart from the
  // reads' own valid (po-skip cuts that one).
  function automatic logic chk_po(input int s, input logic [3:0] a, input int k,
                                  input logic [GW-1:0] gv, input logic [PW-1:0] pv);
    logic hit;
    logic [GW-1:0] gn;
    logic [PW-1:0] pn;
    hit = 1'b0; gn = '0; pn = '0;
    for (int p = 0; p < R; p++)
      if (po_v_cq02h[p] && po_slot_cq02h[p * LS +: LS] == LS'(s))
        if (k == 0 ? po_gwe_cq02h[p] && po_dst_cq02h[p * 4 +: 4] == a
                   : po_pwe_cq02h[p] && po_pdst_cq02h[p * 2 +: 2] == a[1:0]) begin
          hit = 1'b1;
          gn  = po_gname_cq02h[p * GW +: GW];
          pn  = po_pname_cq02h[p * PW +: PW];
        end
    chk_po = !hit || (k == 0 ? gv == gn : pv == pn);
  endfunction
  logic chk_po_ok_cq03h;
  always_comb begin
    chk_po_ok_cq03h = 1'b1;
    for (int s = 0; s < S; s++)
      for (int h = 0; h < R; h++)
        for (int i = 0; i < 4; i++) begin
          logic [3:0] ga;
          logic [1:0] pa;
          int         o;
          ga = i < 3 ? c_src_cq01h[((h * S + s) * 3 + i) * 4 +: 4] : c_dst_cq01h[(h * S + s) * 4 +: 4];
          pa = i == 0 ? c_pguard_cq01h[(h * S + s) * 2 +: 2] : i == 1 ? c_pdst_cq01h[(h * S + s) * 2 +: 2]
             : c_pq_cq01h[((h * S + s) * 2 + (i % 2)) * 2 +: 2];
          o  = (s * R + h) * 4 + i;
          if (c_gk_cq03h[o * R +: R] == '0 && c_gw_cq01h[o * R +: R] == '0 &&
              !chk_po(s, ga, 0, c_gv_cq02h[o * GW +: GW], '0))
            chk_po_ok_cq03h = 1'b0;
          if (c_pk_cq03h[o * R +: R] == '0 && c_pw_cq01h[o * R +: R] == '0 &&
              !chk_po(s, {2'b00, pa}, 1, '0, c_pv_cq02h[o * PW +: PW]))
            chk_po_ok_cq03h = 1'b0;
        end
  end
  `CCV_ASSERT(po_seen, chk_po_ok_cq03h)
`endif

  // The ports a group requests: the RCU ports its mains and copies take,
  // then the MIU ports, each class's from its first.
  function automatic logic [P-1:0] req_of(input logic [R-1:0] v, input logic [R-1:0] mem, input logic [R-1:0] cp);
    logic [P-1:0] q;
    logic [LP-1:0] nr, nm;
    nr = '0;
    nm = '0;
    for (int l = 0; l < R; l++) begin
      if (v[l] && (!mem[l] || cp[l])) nr = nr + 1'b1;
      if (v[l] && mem[l]) nm = nm + 1'b1;
    end
    for (int k = 0; k < R; k++) begin
      q[k]     = LP'(k) < nr;
      q[R + k] = LP'(k) < nm;
    end
    req_of = q;
  endfunction
  // A producer's codes for each consumer group (ooe_rendep's).
  function automatic logic [CW-1:0] codes_of(input logic [2:0] unit, input logic [2:0] pg, input logic nob);
    logic [CW-1:0] c;
    for (int g = 0; g < G; g++) begin
      c[g * 2 +: 2] = 2'd3;
      if (!nob)
        for (int un = 0; un < NU; un++)
          for (int pq = 0; pq < G; pq++)
            if (unit == 3'(un) && pg == 3'(pq)) c[g * 2 +: 2] = CT[((un * G + pq) * G + g) * 2 +: 2];
    end
    codes_of = c;
  endfunction

  // The request's lead, from its own copies (o_lv, o_c); the request, from
  // Rename 2's.
  logic [LP-1:0] o_nr_cq03h, o_nm_cq03h;
  always_comb begin
    o_nr_cq03h = '0;
    o_nm_cq03h = '0;
    for (int l = 0; l < R; l++) begin
      if (o_lv_cq03h[l] && o_c_cq03h[l * 2]) o_nr_cq03h = o_nr_cq03h + 1'b1;
      if (o_lv_cq03h[l] && o_c_cq03h[l * 2 + 1]) o_nm_cq03h = o_nm_cq03h + 1'b1;
    end
    for (int k = 0; k < R; k++) begin
      req_l_cq03h[k]     = LP'(k) < o_nr_cq03h;
      req_l_cq03h[R + k] = LP'(k) < o_nm_cq03h;
    end
  end

  // Each port's {slot, rank}: the lane on it (a main on its class's port, a
  // copy on the RCU port after its main, as ports_tk), its slot, and the
  // lanes of that slot before it, every valid lane counted, as ooe_ren2's
  // fill mask (fl_m) counts them and ooe_rob_w places its fills.
  function automatic logic [P*TW-1:0] tags_of(input logic [R-1:0] v, input logic [R-1:0] tr,
                                                   input logic [R-1:0] tm, input logic [R*LS-1:0] sl);
    logic [P*TW-1:0] t;
    logic [LP-1:0]        ri, mi;
    logic [LR-1:0]        rk;
    t  = '0;
    ri = '0;
    mi = '0;
    for (int l = 0; l < R; l++) begin
      rk = '0;
      for (int j = 0; j < l; j++)
        if (v[j] && sl[j * LS +: LS] == sl[l * LS +: LS]) rk = rk + 1'b1;
      for (int p = 0; p < R; p++) begin
        if (tr[l] && ri == LP'(p)) t[p * TW +: TW]       = {sl[l * LS +: LS], rk};
        if (tm[l] && mi == LP'(p)) t[(R + p) * TW +: TW] = {sl[l * LS +: LS], rk};
      end
      if (tm[l]) mi = mi + 1'b1;
      if (tr[l]) ri = ri + 1'b1;
    end
    tags_of = t;
  endfunction

  // -- The Rename 2 register: the group in Rename 3 -----------------------------
  // ooe_prodmap's record of it (its payload while Rename 1 holds a lane) and
  // ooe_rs's request (its lead's twin, from Rename 2's copies: while Rename 1
  // holds a lane or the request is set, to clear it).
  logic [R-1:0]       m_v_cq04h, m_gwe_cq04h, m_pwe_cq04h, m_cv_cq04h;
  logic [2*R*LP-1:0]  m_pp_cq04h;
  logic [R*CW-1:0]    m_cvc_cq04h;
  logic               rq_en_cq03h;
  assign rq_en_cq03h = r2_en_cq03h || req_cq04h != '0;
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h) m_v_cq04h <= '0;
    else          m_v_cq04h <= d_v_cq03h;
  end
  always_ff @(posedge ooe_core_clk) begin
    if (rst_r01h)         req_cq04h <= '0;
    else if (rq_en_cq03h) req_cq04h <= req_of(d_v_cq03h, d_mem_cq03h, d_cp_cq03h);
  end
`ifdef CCV_CHECK_RENAME
  // pn_bound (OA 514, pw_seen's Rename 2 half; u_ren1nr's pn_gname and
  // pn_pname, read back from m_gname/m_pname): a read whose pending writer
  // is a port of the group before it takes that port's new name from Rename
  // 2's register, so the register must hold that group, the one just ahead
  // in order, and the port must write the class it reads. Each group is
  // numbered as it enters Rename 1's register; the number follows it into
  // p_ (with q_) and into m_ with its names.
  logic [7:0] chk_gseq_cq03h, chk_pseq_cq03h, chk_mseq_cq04h;
  always_ff @(posedge ooe_core_clk)
    if (rst_r01h)         chk_gseq_cq03h <= '0;
    else if (r1_en_cq02h) chk_gseq_cq03h <= chk_gseq_cq03h + 8'd1;
  always_ff @(posedge ooe_core_clk)
    if (r1_en_cq02h) chk_pseq_cq03h <= chk_gseq_cq03h;
  always_ff @(posedge ooe_core_clk)
    if (m2_en_cq03h) chk_mseq_cq04h <= chk_pseq_cq03h;
  logic chk_pn_ok_cq04h;
  always_comb begin
    chk_pn_ok_cq04h = 1'b1;
    for (int pnl = 0; pnl < R; pnl++)
      for (int pni = 0; pni < 4; pni++)
        if (o_v_cq03h[pnl]) begin
          if ((q_gk_cq03h[(pnl * 4 + pni) * R +: R] | q_pk_cq03h[(pnl * 4 + pni) * R +: R]) != '0 &&
              chk_mseq_cq04h != chk_pseq_cq03h - 8'd1)
            chk_pn_ok_cq04h = 1'b0;
          if ((q_gk_cq03h[(pnl * 4 + pni) * R +: R] & ~m_gwe_cq04h) != '0 ||
              (q_pk_cq03h[(pnl * 4 + pni) * R +: R] & ~m_pwe_cq04h) != '0)
            chk_pn_ok_cq04h = 1'b0;
        end
  end
  `CCV_ASSERT(pn_bound, chk_pn_ok_cq04h)
`endif
  // Rename 2's register enable; pn-late (a check build's control for
  // pn_bound) skips every other group, so a read finds the names of the
  // group before the one it waits on.
`ifdef CCV_CHECK_RENAME
  assign m2_en_cq03h = r2_en_cq03h && !(ctl_pnl && chk_pseq_cq03h[0]);
`else
  assign m2_en_cq03h = r2_en_cq03h;
`endif
  always_ff @(posedge ooe_core_clk) begin
    if (m2_en_cq03h) begin
      m_gwe_cq04h   <= p_gwe_cq03h;
      m_pwe_cq04h   <= p_pwe_cq03h;
      m_cv_cq04h    <= d_cp_cq03h;
      m_gname_cq04h <= r_gname_cq03h;
      m_pname_cq04h <= r_pname_cq03h;
      m_pp_cq04h    <= ports_tk(d_v_cq03h & (~d_mem_cq03h | d_cp_cq03h), d_v_cq03h & d_mem_cq03h, d_mem_cq03h);
      tg_cq04h      <= tags_of(p_v_cq03h, d_v_cq03h & (~d_mem_cq03h | d_cp_cq03h), d_v_cq03h & d_mem_cq03h, p_slot_cq03h);
      for (int l = 0; l < R; l++)
        m_cvc_cq04h[l * CW +: CW] <= codes_of(d_unit_cq03h[l * 3 +: 3], d_pg_cq03h[l * 3 +: 3], d_nob_cq03h[l]);
    end
  end
  ooe_prodmap #(.N(N), .NR(NR), .A(R), .NG(NN), .NP(NP), .G(G)) u_map (
    .ooe_core_clk, .ooe_rst_r00h, .v_l_cq00h(|d_v_cq03h), .v_cq01h(m_v_cq04h), .gwe_cq01h(m_gwe_cq04h),
    .gname_cq01h(m_gname_cq04h), .pwe_cq01h(m_pwe_cq04h), .pname_cq01h(m_pname_cq04h),
    .pm_cq01h(m_pp_cq04h[0 +: R * LP]), .cv_cq01h(m_cv_cq04h), .pc_cq01h(m_pp_cq04h[R * LP +: R * LP]),
    .cvc_cq01h(m_cvc_cq04h), .gnt_v_cq02h(gnt_v_cq03h), .gnt_idx_cq02h(gnt_idx_cq03h), .eg_cq03h,
    .egn_cq03h, .ec_cq03h, .ep_cq03h, .epn_cq03h, .ecv_cq03h);

  // A lane's names come from what its free list offers: every name a take
  // asks for is there.
  `CCV_ASSERT(gname_offered, (fwt_cq02h[0 +: R] & ~galv_cq02h) == '0)
  `CCV_ASSERT(pname_offered, (fwt_cq02h[R +: R] & ~palv_cq02h) == '0)
endmodule
`undef CCV_CLK
`undef CCV_RST
