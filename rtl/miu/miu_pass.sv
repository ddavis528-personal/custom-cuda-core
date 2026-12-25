//===-- miu_pass.sv - MIU passes: every MQ-sourced lookup, picked and translated --===//
//
// Spec: MA's ruling on MI-52 (MA rev 224; slice 2's launch, the MIU tab's
//       partition row to follow with slice 2's notice): a module, one
//       instance, that picks and readies every MQ-sourced lookup (a load's
//       later passes, window fills, the drain, st.pred's read-merge-write
//       and an atomic's A1/A3 among them, and the walker's reads), looks the
//       line's page up in the 32-entry TLB (its one port, round robin with
//       the L0 refills: miu_tlb) before it offers it, and flops a candidate
//       for each lookup slot at H-1: valid, PA line, set index, bank,
//       pa_fold, kind and MQ entry.
//
// The order (MI-52 (1)): the walker, then a drain whose N_drain guard has
// fired, then window fills and later passes, oldest MQ entry first, then
// the other drains, oldest first. Any change is a measured MA row.
// Re-asks (MI-85, MA rev 314): class ri, above rf and below rg. miu_ids
// offers one pending req_id a quarter (xv, with the id, its row's line and
// tag); the lowest quarter offering is picked (xg, a cycle on; a quarter
// picked last cycle is masked, as an entry is, while miu_ids' offer falls).
// It goes to the TLB as a later pass (kind K_LATER, no MQ entry: pk stays
// low) and its candidate carries the id (cr, ci), which A2 launches in
// place of a preselected one; a TLB miss goes back to miu_ids (xm), which
// offers it again, as does an A2 drop (miu_a2's).
//
// What asks (the requester, the MQ's line state in slice 2, MI's): per MQ
// entry, a level in one of three classes (rg the fired drain, rf a fill or
// later pass, rd another drain), the line to look up (va: VA[47:7]) and the
// lookup's kind. A level stays up until this module names the entry in pe;
// the requester lowers it by its next edge, and holds the entry's va and
// kind for that one cycle more (this module reads them a cycle after the
// pick, from its own flop of the pick). In the rf class the requester may
// queue more (miu_rec, MA rev 272): rm says another request stands past the
// one last picked, and while it does the entry may be picked the next cycle
// too; such a pick reads vn and tn, the request after va's, in place of va
// and the tag (va is the earlier pick's, held a cycle more). A lookup that misses the TLB comes
// back on tx (its page goes to the walker from miu_tlb); one A2 drops comes
// back through miu_a2's drop. Either way the requester raises it again.
// Kinds (miu_kind_pkg, MI-55; the requester's codes, the walker's all ones):
//   0 K_LATER a memop's later pass   1 K_FILL  a window fill
//   2 K_DRAIN a store's drain        3 K_RMW   a st.pred drain's RMW
//   4 K_ATOM1 an atomic's A1         5 K_ATOM3 an atomic's A3
//   6 unused                         7 K_WALK  the walker's read
// No fault check on a pass: every execute fault is decided at A2 and A3 on
// the memop's VAs, before it enters the MQ (MI-55).
// The walker's read (wv, then a cycle on its PA line and fold) skips the
// TLB; the walker sends one only while wb is low.
//
// The age order: a bit for each pair of MQ entries, i < j, set while i is
// older (an allocation is younger than every entry, and among one cycle's
// allocations the lower arrival slot is older). miu_mq's allocations
// (me, under this module's flop of the memop's valid) write it; a free
// writes nothing, since an entry asks only while it holds a memop. 780
// flops at 40 entries.
//
// Credits and room: a pick reserves a candidate register, so a TLB result
// always finds one, and spends one of miu_tlb's NS pass-queue entries; both
// return with the result (pg, miu_tlb's grant, flopped here, is the lead of
// its result). A pick waits while the reserved and the held candidates
// fill the NC registers, while the picks at the TLB fill its NS queue, and
// while the walker's read is staged (the walker first): it loads when a
// register is free beyond those reserved.
//
// NC candidate registers (MA 696; 7, from MI-245's room measure): register
// r is on lookup slot r mod NS, and a slot offers the older of its loaded
// registers; the outputs are the NC registers, and miu_lead takes a slot's
// by the take (tq); miu_a2 and miu_hitq read cs, a slot's any-register valid. The take runs over the NS slots' offers.
// A candidate on its slot is offered to that lookup slot at H-1, and it is
// taken when no memop in A1 owns k next cycle by footprint (own, miu_pair's
// H-1 flop), its own footprint meets none of A1's first passes' (own) nor
// any older candidate's taken this cycle (the full A1 gate, below), and the
// candidate's bank has no launch this cycle (used[b]) and
// two cycles' credit (ge2[b]); the pass spends its bank's entry credit
// through miu_cred. A pass launches at H+1, a cycle after the first passes
// A1 admits beside this take, which this gate cannot see: ge2 covers those
// (four slots at most) and the pass, so the count never goes below 0; rev
// 235's used ? ge2 : ge1 let it reach -1 (MI-91 (5), MA rev 324;
// test/miu/lead_tb.cpp --credit, control passrule). This module flops the take (tq), and at H miu_lead
// loads the pass's valid and bank and its fields by that flop (MI-52 (1),
// MA rev 224), reading the register, which holds
// through H. Taken, it leaves; held (pass_slot_busy), it stays. The set index and the bank are
// the PA line's bits [8:0] and [2:0] (PA[15:7], PA[9:7]: page offset, AR
// 362, AR 364), sent as such, with no flops of their own. pa_fold is the
// TLB entry's fold of the PPN with the page offset's tag bits PA[15:TL]
// folded in (MA-35, as miu_a2's lofold), the walker's from the walker.
//
// The full A1 gate (RA-28 (a); MIU tab rev 327; Daniel's ruling (b), MA rev
// 497): a later pass (kind K_LATER, a re-ask among them) carries its memop's
// footprint, the pipes miu_mq's allocation names (mp, kept per MQ entry:
// NE x NS flops, written beside the age order); a re-ask finds it by the
// entry miu_ids offers with it (xe). Every other kind carries none. Among
// the candidates, oldest loaded first, one is taken only when its footprint
// meets no older one taken this cycle: an overlapping candidate is skipped,
// not a stop, so a younger disjoint one may go, and the oldest eligible is
// always taken. So two passes slotted in a cycle never share a GPR section,
// nor a pass a first pass's, and a pass that hits reaches R2 with its data
// cycle clear by construction. The candidates' age is a bit a pair (6 at
// NS 4), a loaded register the youngest (the walker's, loaded beside a hit,
// the older: it has no footprint). The take is NS-1 rounds of the rule, each
// fixing one more by age, so it needs no loop.
//
// Stages (tags _cmNNh), this module's own count: the inputs at 01, every
// register of the state (the age order, the pick, the credits, the queue
// of lookups at the TLB, the walker's stage and the candidates) one stage,
// 02, as dcu_mshr's state is (CCV-L23's own-stage state), and the TLB's VPN
// and the requester's answers at 03. miu_tlb counts its pass port from its
// own lead: pv (here 02) is its pl_cm06h, vq (03) its pvpn_cm07h, its
// grant pg_cm09h is pg_cm01h here and its result ph/pp/pf_cm10h are
// ph/pp/pf_cm01h here, the cycle after pg_q_cm02h.
//
// Inputs are other modules' flops (arrival 0), and every enable comes from
// this module's own flops (CG-5): the memop's valid, the requests' any, the
// grant and the walker's lead are flopped first. Every output comes straight
// from a flop; a register read inside as well as out has a (* keep *) copy.
//
// Pairs (cap 2: MA 626, 627, 657): an rf entry's request may carry a second
// line on its page (miu_snd's way 1: p1 with va1's offset and rt1's tag, and
// pn1/vn1/tn1 beside vn), read with the pick as va and vn are. One TLB lookup
// serves both: the queue keeps way 1's offset and tag, a hit loads two
// registers (way 0 then way 1, after the walker's) and a miss returns both
// tags (tx with tx1, tv with tv1: two of miu_rec's failure ports). A pick
// reserves one register, as before; it cannot know it is a pair until its
// read a cycle on (a third pick running reads a request still in miu_snd's
// nx). There way 1 reserves a second only if one is spare past a pick or
// the walker's load beside it; else way 1 is dropped, and its tag returns
// on tx1 with the result, hit or miss, as an A2 drop's would (miu_snd asks
// it again). nr keeps the registers reserved until the result: a spare
// one taken at the read for any pick (the pair flag is too deep to count
// there), given back a cycle on (rel) if the pick read no pair. The two
// registers of a pair know each other (pm), and the
// A1 gate among candidates exempts the pair, whose writes shape A merges
// (MA 620): one footprint, taken in one cycle.
//
// The reference is test/miu/pass_tb.cpp's value model (the MIU model's
// later passes run on idle slots from a translation made at the memop's
// start; slice 2's model change to MI-52's order and TLB port is MI's).
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK miu_core_clk
`define CCV_RST rst_r01h
module miu_pass #(
  parameter  int NS = ccv_params_pkg::CCV_MIU_PIPES,                                   // lookup slots, 4
  parameter  int NE = ccv_params_pkg::CCV_MIU_PIPES * ccv_prov_pkg::CCV_MEMOP_CREDITS, // MQ entries, 40
  parameter  int NB = ccv_params_pkg::CCV_DCU_BANKS,                                   // banks, 8
  parameter  int VW = 32,                                                              // VPN, VA[47:16]
  parameter  int PW = 32,                                                              // PPN, PA[47:16]
  parameter  int FW = ccv_prov_pkg::CCV_W_PA_FOLD,                                     // pa_fold, 3
  parameter  int DS = ccv_prov_pkg::CCV_DCU_SETS,                                      // L1 sets, 512
  parameter  int KW = 3,                                                               // a lookup's kind
  parameter  int TW = 8,                                                               // a pass's tag {record, leader} (slice 2)
  parameter  int IW = ccv_prov_pkg::CCV_P_W_REQ_MIU_DCU,                               // req_id, 8 (a re-ask's)
  parameter  int NC = 7,                                                               // candidate registers, register r on slot r mod NS (MA 696)
  localparam int OW = 16 - $clog2(ccv_prov_pkg::CCV_P_LINE_BYTES),                     // line in page, PA[15:7]
  localparam int TL = $clog2(ccv_prov_pkg::CCV_P_LINE_BYTES) + $clog2(DS),             // the tag's low bit
  localparam int LW = PW + OW,                                                         // a PA line, PA[47:7]
  localparam int AW = VW + OW,                                                         // a VA line, VA[47:7]
  localparam int EW = $clog2(NE),
  localparam int SB = (NS > 1) ? $clog2(NS) : 1,
  localparam int BW = (NB > 1) ? $clog2(NB) : 1,
  localparam int CW = $clog2(NS + 1),
  localparam int RC = $clog2(NC + 1),                                                  // a count of registers
  localparam int NP = NE * (NE - 1) / 2                                                // age pairs
) (  // NS a power of two: the queue's pointers wrap by their width
  input  logic               miu_core_clk,
  input  logic               rst_n,
  // ---- miu_mq's allocations: the age order -------------------------------
  input  logic [NS-1:0]      mv_cm00h,      // a memop on arrival slot j (the lead)
  input  logic [NS*EW-1:0]   me_cm01h,      // its entry, slot j's at [j*EW +: EW]
  input  logic [NS*NS-1:0]   mp_cm01h,      // its pipes, the footprint (slot j's at [j*NS +: NS]; MA rev 497)
  // ---- the requests, by MQ entry (the requester's flops) -----------------
  input  logic [NE-1:0]      rg_cm01h,      // a drain whose N_drain guard fired
  input  logic [NE-1:0]      rf_cm01h,      // a window fill or a later pass
  input  logic [NE-1:0]      rd_cm01h,      // another drain
  input  logic [NE*AW-1:0]   va_cm01h,      // entry e's line at [e*AW +: AW]: {VPN, PA[15:7]}
  input  logic [NE*KW-1:0]   kd_cm01h,      // entry e's kind at [e*KW +: KW]
  input  logic [NE*TW-1:0]   tg_cm01h,      // entry e's pass tag {record, L} (miu_rec's rt)
  input  logic [NE-1:0]      rm_cm01h,      // rf: a further request stands (the entry may be picked again)
  input  logic [NE*AW-1:0]   vn_cm01h,      // rf: the request after va's, its line
  input  logic [NE*TW-1:0]   tn_cm01h,      //   and tag
  // Pairs (cap 2): way 1 beside va (p1) and beside vn (pn1), on its page.
  input  logic [NE-1:0]      p1_cm01h,
  // va1 and vn1 are miu_snd's whole lines, VA[47:7] (MA 705 (f): each port
  // one whole net, so ccv_miu wires each writer's net with no slice); only
  // the line in page, VA[15:7] ([OW-1:0]), is read here, the page being
  // way 0's. Widening the port, not narrowing miu_snd's out copies, leaves
  // miu_snd's netlist as it was: narrowed, its flop to flop mapped 0.5 NGD
  // deeper (25.3, ABC's map -r on an unchanged S1 path).
  input  logic [NE*AW-1:0]   va1_cm01h,     // its line, VA[47:7]: [OW-1:0] read
  input  logic [NE*TW-1:0]   rt1_cm01h,
  input  logic [NE-1:0]      pn1_cm01h,
  input  logic [NE*AW-1:0]   vn1_cm01h,     //   likewise
  input  logic [NE*TW-1:0]   tn1_cm01h,
  // ---- re-asks (MI-85): miu_ids' offers, one a quarter (its flops) -------
  input  logic [NS-1:0]      xv_cm01h,      // quarter k offers a pending id
  input  logic [NS*IW-1:0]   xi_cm01h,      //   the id (held: A2 takes none)
  input  logic [NS*AW-1:0]   xl_cm01h,      //   its line, VA[47:7]
  input  logic [NS*TW-1:0]   xt_cm01h,      //   and tag
  input  logic [NS*EW-1:0]   xe_cm01h,      //   and its MQ entry, for its footprint (MA rev 497)
  // ---- the walker's read: no TLB -----------------------------------------
  input  logic               wv_cm00h,      // the lead
  input  logic [LW-1:0]      wpa_cm01h,     // its PA line
  input  logic [FW-1:0]      wf_cm01h,      // its fold (the walker's, of the PPN)
  // ---- miu_tlb's pass port ------------------------------------------------
  input  logic               pg_cm01h,      // a pass granted (its result a cycle on)
  input  logic               ph_cm01h,      // the result: hit,
  input  logic [PW-1:0]      pp_cm01h,      //   PPN
  input  logic [FW-1:0]      pf_cm01h,      //   and fold of the PPN
  // ---- A1, to take a candidate --------------------------------------------
  input  logic [NS-1:0]      own_cm01h,     // A1 owns slot k next cycle, by footprint (miu_pair's H-1 flop)
  input  logic [NB-1:0]      ge1_cm01h,     // miu_cred's gate
  input  logic [NB-1:0]      ge2_cm01h,
  input  logic [NB-1:0]      used_cm01h,    // miu_lead's flop of last cycle's launches
  // ---- out: to miu_tlb ----------------------------------------------------
  output logic               pv_cm02h,      // a pick (miu_tlb's lead)
  output logic [VW-1:0]      vq_cm03h,      // its VPN, a cycle on
  // ---- out: to the requester ---------------------------------------------
  output logic               pk_cm02h,      // an entry picked
  output logic [EW-1:0]      pe_cm02h,      //   which
  output logic               tx_cm03h,      // a pick missed the TLB
  output logic [EW-1:0]      te_cm03h,      //   which entry
  output logic [TW-1:0]      tt_cm03h,      //   and its tag
  output logic               tx1_cm03h,     // a pair's way 1 fails: a miss, or dropped for room
  output logic [TW-1:0]      tt1_cm03h,
  // The miss a cycle on (MA-54, MA rev 588): tx leads miu_rec's failure port
  // and tt4 is its tag a cycle behind; te4 under tv4 is the pass's entry,
  // still a stage of miu_mq's free past A2 until miu_rec's fe holds it.
  // The queue of picks at the TLB (MA-54): its entries, re-ask flags and
  // pointers, for miu_mq's stages (slot q stands while (q - qr) mod NS < ni).
  output logic [NS*EW-1:0]   qe_cm02h,
  output logic [NS-1:0]      qx_cm02h,
  output logic [SB-1:0]      qr_cm02h,
  output logic [CW-1:0]      ni_cm02h,
  output logic               tv_cm04h,
  output logic [EW-1:0]      te_cm04h,
  output logic [TW-1:0]      tt_cm04h,
  output logic               tv1_cm04h,
  output logic [TW-1:0]      tt1_cm04h,
  output logic               wb_cm02h,      // the walker's read is staged
  // ---- out: to miu_ids, a re-ask ------------------------------------------
  output logic [NS-1:0]      xg_cm02h,      // quarter k's offer picked
  output logic [NS-1:0]      xm_cm03h,      // a re-ask missed the TLB: quarter k's offered again
  // ---- out: the candidates, one a lookup slot (miu_lead, miu_a2) ---------
  output logic [NC-1:0]      cv_cm02h,
  output logic [NS-1:0]      cs_cm02h,      // slot k has a register standing (miu_a2, miu_hitq: per slot)
  output logic [NC*LW-1:0]   ca_cm02h,      // PA line: set index [8:0], bank [BW-1:0]
  output logic [NC*FW-1:0]   cf_cm02h,
  output logic [NC*KW-1:0]   ck_cm02h,
  output logic [NC*TW-1:0]   ct_cm02h,      // a candidate's tag (the walker's 0)
  output logic [NC*EW-1:0]   ce_cm02h,
  output logic [NC-1:0]      cr_cm02h,      // a candidate is a re-ask: it launches with ci, taking no id
  output logic [NC*IW-1:0]   ci_cm02h,
  output logic [NC-1:0]      tq_cm03h       // candidate k taken: miu_lead's select at H (MA rev 224)
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge miu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  localparam logic [KW-1:0] KWALK = miu_kind_pkg::K_WALK; // the walker's kind

  // The page offset's tag bits, PA[15:TL], folded as miu_a2's lofold (MA-35).
  function automatic logic [FW-1:0] lofold(input logic [OW-1:0] off);
    logic [15:0] a;
    a = {off, 7'b0};
    lofold = '0;
    if (FW > 0)
      for (int b = TL; b < 16; b++) lofold[(b - TL) % FW] = lofold[(b - TL) % FW] ^ a[b];
  endfunction

  // The age pair (i, j), i < j: its bit.
  function automatic int pix(input int i, input int j);
    pix = i * NE - i * (i + 1) / 2 + (j - i - 1);
  endfunction

  // ---- the leads, flopped (CG-5) -----------------------------------------
  logic [NS-1:0] mv_q_cm01h;                 // an allocation this cycle
  logic          ra_q_cm02h;                 // a request stood last cycle
  logic          wl_q_cm01h;                 // the walker's lead
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      mv_q_cm01h <= '0;
      ra_q_cm02h <= 1'b0;
      wl_q_cm01h <= 1'b0;
    end else begin
      mv_q_cm01h <= mv_cm00h;
      ra_q_cm02h <= (|rg_cm01h) || (|rf_cm01h) || (|rd_cm01h) || (|xv_cm01h);
      wl_q_cm01h <= wv_cm00h;
    end
  end

  // ---- the age order (state, 02) -----------------------------------------
  // ao: arrival slot s allocates entry e this cycle.
  logic [NS*NE-1:0] ao_cm01h;
  logic [NE-1:0]    al_cm01h;                // e allocated
  always_comb begin
    al_cm01h = '0;
    for (int s = 0; s < NS; s++)
      for (int e = 0; e < NE; e++) begin
        ao_cm01h[s*NE + e] = mv_q_cm01h[s] && me_cm01h[s*EW +: EW] == EW'(e);
        al_cm01h[e] = al_cm01h[e] || ao_cm01h[s*NE + e];
      end
  end
  logic [NP-1:0] og_q_cm02h;                 // (i, j), i < j: i is older
  logic ag_en_cm01h;
  assign ag_en_cm01h = |mv_q_cm01h;
  for (genvar i = 0; i < NE; i++) begin : g_ai
    for (genvar j = i + 1; j < NE; j++) begin : g_aj
      localparam int P = i * NE - i * (i + 1) / 2 + (j - i - 1);
      logic sm_cm01h;                        // both this cycle: i's slot the lower
      always_comb begin
        sm_cm01h = 1'b0;
        for (int s = 0; s < NS; s++)
          for (int t = s + 1; t < NS; t++)
            sm_cm01h = sm_cm01h || (ao_cm01h[s*NE + i] && ao_cm01h[t*NE + j]);
      end
      always_ff @(posedge miu_core_clk) begin
        if (ag_en_cm01h)
          // AND/OR, not a held mux, so synthesis keeps one gate for the
          // matrix instead of an enable per pair (as ooe_age).
          og_q_cm02h[P] <= (og_q_cm02h[P] && !al_cm01h[i] && !al_cm01h[j])
                         || (al_cm01h[j] && !al_cm01h[i])
                         || (al_cm01h[i] && al_cm01h[j] && sm_cm01h);
      end
    end
  end

  // ---- the footprints, by MQ entry (state, 02; MA rev 497) ------------------
  // Written with the age order, from the same allocation decode, under its
  // gate, AND/OR on D as the order's (one gate, not one an entry).
  logic [NE*NS-1:0] fp_q_cm02h;
  logic [NE*NS-1:0] fp_d_cm01h;
  always_comb
    for (int e = 0; e < NE; e++) begin
      logic [NS-1:0] w;
      w = '0;
      for (int s = 0; s < NS; s++) w |= {NS{ao_cm01h[s*NE + e]}} & mp_cm01h[s*NS +: NS];
      fp_d_cm01h[e*NS +: NS] = w | ({NS{!al_cm01h[e]}} & fp_q_cm02h[e*NS +: NS]);
    end
  always_ff @(posedge miu_core_clk) begin
    if (ag_en_cm01h) fp_q_cm02h <= fp_d_cm01h;
  end

  // ---- the state's registers (02) ------------------------------------------
  (* keep *) logic [NE-1:0] pk_q_cm02h;     // last cycle's pick, one-hot (kept: pkr and pkp are its copies)
  // Its copy for the reads of the picked entry (line, tag, kind,
  // footprint): those are most of its loads, and kept apart they leave the
  // pick's own masks and bb a short net (OI-362).
  (* keep *) logic [NE-1:0] pkr_q_cm02h;
  (* keep *) logic [NE-1:0] pkp_q_cm02h;     // and the pair's reads' (cap 2)
  logic           bb_q_cm02h;                // and the entry's pick the cycle before too
  (* keep *) logic pv_q_cm02h;               // and its valid
  logic [EW-1:0]  pe_q_cm02h;                // its entry
  (* keep *) logic [CW-1:0] ni_q_cm02h;              // picks at the TLB: issued, no result yet
  logic           pg_q_cm02h;                // the TLB's grant: its result now
  logic [SB-1:0]  qw_q_cm02h, qr_q_cm02h;    // the queue of picks at the TLB, in order
  (* keep *) logic [SB-1:0] qrh_q_cm02h;     // qr's copy for the head's reads (qr goes out)
  logic [RC-1:0]  nr_q_cm02h;                // the registers its picks reserve (one, or two a pair)
  logic [NS-1:0]    qa_q_cm02h;              // a pair asked: way 1's line in page and tag
  logic [NS-1:0]    qs_q_cm02h;              // a register was spare for way 1 (else it drops, its tag returns)
  logic             rel_q_cm02h;             // last cycle's read took a spare register for no pair
  logic [NS*OW-1:0] qo1_q_cm02h;
  logic [NS*TW-1:0] qt1_q_cm02h;
  logic [NS*EW-1:0] qe_q_cm02h;
  logic [NS*KW-1:0] qk_q_cm02h;
  logic [NS*TW-1:0] qt_q_cm02h;
  logic [NS*OW-1:0] qo_q_cm02h;
  logic [NS-1:0]    qx_q_cm02h;              // a re-ask, its id
  logic [NS*IW-1:0] qi_q_cm02h;
  logic [NS*NS-1:0] qp_q_cm02h;              // a later pass's footprint
  logic           ws_q_cm02h;                // the walker's read, staged
  logic [LW-1:0]  wa_q_cm02h;
  logic [FW-1:0]  wf_q_cm02h;
  (* keep *) logic [NC-1:0] cv_q_cm02h;      // the candidates (inside; cvo the outputs')
  (* keep *) logic [NC-1:0] cvo_q_cm02h;
  (* keep *) logic [NC*LW-1:0] ca_q_cm02h;   // the outputs'
  (* keep *) logic [NC*BW-1:0] cb_q_cm02h;   // its bank bits, for the take gate
  logic [NC*FW-1:0] cf_q_cm02h;
  logic [NC*KW-1:0] ck_q_cm02h;
  logic [NC*TW-1:0] ct_q_cm02h;
  logic [NC*EW-1:0] ce_q_cm02h;
  logic [NC-1:0]    cr_q_cm02h;
  logic [NC*IW-1:0] ci_q_cm02h;
  logic [NC*NS-1:0] cp_q_cm02h;              // a later pass's footprint (MA rev 497)
  logic [NC*(NC-1)/2-1:0] co_q_cm02h;        // (j, k), j < k: j loaded first
  logic [NC*NC-1:0] pm_q_cm02h;              // loaded from a pair's hit: its partner, one-hot ([k*NC + j])

  // Room: the held candidates, the registers the picks at the TLB reserve
  // and last cycle's pick leave one free, for a pick or the walker's read.
  // A pair's way 1 keeps a register only if one is spare past those and
  // this cycle's pick or walker's load.
  logic [RC-1:0] oc_cm02h;
  always_comb begin
    oc_cm02h = '0;
    for (int k = 0; k < NC; k++) oc_cm02h = RC'(oc_cm02h + RC'(cv_q_cm02h[k]));
  end
  // Each as a decode of the reserved count against the free count's
  // thresholds (constants), not an adder and a compare: fg[m], at least m
  // registers free; rv[n], n reserved (nr, and the read pick's one).
  logic [NC+1:0] fg_cm02h;
  always_comb
    for (int m = 0; m < NC + 2; m++) fg_cm02h[m] = (RC + 1)'(NC) - (RC + 1)'(oc_cm02h) >= (RC + 1)'(m);
  logic room_cm02h, spare_cm02h;
  always_comb begin
    room_cm02h = 1'b0;
    spare_cm02h = 1'b0;
    for (int n = 0; n < NC + 1; n++) begin
      // room: free > nr + pv; spare: free >= nr + 3.
      room_cm02h  |= nr_q_cm02h == RC'(n) && (pv_q_cm02h ? (NC + 1 >= n + 2 && fg_cm02h[n + 2 > NC + 1 ? NC + 1 : n + 2])
                                                          : fg_cm02h[n + 1 > NC + 1 ? NC + 1 : n + 1]);
      spare_cm02h |= nr_q_cm02h == RC'(n) && NC >= n + 3 && fg_cm02h[n + 3 > NC + 1 ? NC + 1 : n + 3];
    end
  end

  // ---- the pick (D side of the 02 registers) -------------------------------
  // older(j, e): j is older than e.
  logic [NE*NE-1:0] od_cm02h;                // [e*NE + j]
  always_comb begin
    od_cm02h = '0;
    for (int e = 0; e < NE; e++)
      for (int j = 0; j < NE; j++)
        if (j < e)      od_cm02h[e*NE + j] = og_q_cm02h[pix(j, e)];
        else if (j > e) od_cm02h[e*NE + j] = !og_q_cm02h[pix(e, j)];
  end
  // Each class's oldest, the class by the order, while there is room.
  function automatic logic [NE-1:0] oldest(input logic [NE-1:0] r, input logic [NE*NE-1:0] od);
    for (int e = 0; e < NE; e++) oldest[e] = r[e] && !(|(r & od[e*NE +: NE]));
  endfunction
  logic [NE-1:0] mg_cm02h, mf_cm02h, md_cm02h;  // the requests, last cycle's pick masked
  assign mg_cm02h = rg_cm01h & ~pk_q_cm02h;
  assign mf_cm02h = rf_cm01h & ~(pk_q_cm02h & ~rm_cm01h);   // rf may follow itself (MA rev 272)
  assign md_cm02h = rd_cm01h & ~pk_q_cm02h;
  logic [NE-1:0] og_cm02h, of_cm02h, odr_cm02h, pn_cm02h;
  assign og_cm02h  = oldest(mg_cm02h, od_cm02h);
  assign of_cm02h  = oldest(mf_cm02h, od_cm02h);
  assign odr_cm02h = oldest(md_cm02h, od_cm02h);
  // Re-asks: the lowest quarter offering, last cycle's masked.
  (* keep *) logic [NS-1:0] px_q_cm02h;      // last cycle's re-ask pick, one-hot
  logic [NS-1:0] mx_cm02h, ox_cm02h, xn_cm02h;
  assign mx_cm02h = xv_cm01h & ~px_q_cm02h;
  always_comb begin
    logic [NS-1:0] lo;                       // some offer below
    lo = '0;
    for (int k = 1; k < NS; k++) lo[k] = lo[k-1] || mx_cm02h[k-1];
    ox_cm02h = mx_cm02h & ~lo;
  end
  // At NC registers past NS, the TLB's pass queue (NS picks) bounds the
  // picks too: a pick waits while the picks at the TLB and last cycle's
  // fill it (flops alone).
  logic qroom_cm02h;
  assign qroom_cm02h = (CW + 1)'(ni_q_cm02h) + (CW + 1)'(pv_q_cm02h) < (CW + 1)'(NS);
  logic go_cm02h;
  assign go_cm02h = room_cm02h && qroom_cm02h && !ws_q_cm02h;
  // The pick without room (pr, xr), go applied at the flops: room's count
  // meets the pick only there (pe is read only with pk).
  logic [NE-1:0] pr_n_cm02h;
  logic [NS-1:0] xr_cm02h;
  always_comb begin
    pr_n_cm02h = '0;
    xr_cm02h = '0;
    if (|mg_cm02h)      pr_n_cm02h = og_cm02h;
    else if (|mx_cm02h) xr_cm02h = ox_cm02h;
    else                pr_n_cm02h = (|mf_cm02h) ? of_cm02h : odr_cm02h;
  end
  assign pn_cm02h = go_cm02h ? pr_n_cm02h : '0;
  assign xn_cm02h = go_cm02h ? xr_cm02h : '0;
  logic [EW-1:0] pen_cm02h;
  always_comb begin
    pen_cm02h = '0;
    for (int e = 0; e < NE; e++) if (pr_n_cm02h[e]) pen_cm02h |= EW'(e);
  end
  logic pany_cm02h, xany_cm02h;   // the raw pick holds an entry, a re-ask
  assign pany_cm02h = |pr_n_cm02h;
  assign xany_cm02h = |xr_cm02h;
  (* keep *) logic pvo_q_cm02h;              // the pick's valid, for pv
  (* keep *) logic pko_q_cm02h;              // and for pk
  (* keep *) logic [EW-1:0] peo_q_cm02h;     // its entry, for pe
  (* keep *) logic [NS-1:0] xgo_q_cm02h;     // the re-ask pick, for xg
  logic pk_en_cm02h;
  // A pick needs room. Its superset leaves out last cycle's pick, which
  // enables the gate by itself; the held candidates and the picks at the
  // TLB stay in, since a candidate may wait several cycles for its take
  // (MI-91 (5)), a free register alone keeping the gate on (CG-3).

  // At NC registers, room's count is too deep for an enable (CG-2): its
  // superset, a free register, with the TLB queue's room (flops alone).
  assign pk_en_cm02h = (ra_q_cm02h && !ws_q_cm02h && !(&cv_q_cm02h) && qroom_cm02h) || pv_q_cm02h || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (pk_en_cm02h) begin
      pk_q_cm02h  <= rst_r01h ? '0 : pn_cm02h;
      pkr_q_cm02h <= rst_r01h ? '0 : pn_cm02h;
      pkp_q_cm02h <= rst_r01h ? '0 : pn_cm02h;
      px_q_cm02h  <= rst_r01h ? '0 : xn_cm02h;
      xgo_q_cm02h <= rst_r01h ? '0 : xn_cm02h;
      bb_q_cm02h  <= !rst_r01h && go_cm02h && (|(pr_n_cm02h & pk_q_cm02h));
      pv_q_cm02h  <= !rst_r01h && go_cm02h && (pany_cm02h || xany_cm02h);
      pvo_q_cm02h <= !rst_r01h && go_cm02h && (pany_cm02h || xany_cm02h);
      pko_q_cm02h <= !rst_r01h && go_cm02h && pany_cm02h;
      pe_q_cm02h  <= pen_cm02h;
      peo_q_cm02h <= pen_cm02h;
    end
  end
  assign pv_cm02h = pvo_q_cm02h;
  assign pk_cm02h = pko_q_cm02h;
  assign pe_cm02h = peo_q_cm02h;
  assign xg_cm02h = xgo_q_cm02h;

  // ---- a cycle after the pick: its line, the VPN to the TLB ---------------
  logic [AW-1:0] pa_cm02h;                   // the picked entry's line
  logic [KW-1:0] pkd_cm02h;                  // and kind
  logic [TW-1:0] ptg_cm02h;                  // and tag
  // A pick right after the entry's own reads the request after va's.
  always_comb begin
    logic [AW-1:0] a, n;
    logic [TW-1:0] g, m;
    a = '0; n = '0; g = '0; m = '0;
    pkd_cm02h = '0;
    for (int e = 0; e < NE; e++) begin
      a |= {AW{pkr_q_cm02h[e]}} & va_cm01h[e*AW +: AW];
      n |= {AW{pkr_q_cm02h[e]}} & vn_cm01h[e*AW +: AW];
      g |= {TW{pkr_q_cm02h[e]}} & tg_cm01h[e*TW +: TW];
      m |= {TW{pkr_q_cm02h[e]}} & tn_cm01h[e*TW +: TW];
      pkd_cm02h |= {KW{pkr_q_cm02h[e]}} & kd_cm01h[e*KW +: KW];
    end
    // A re-ask's, from its quarter's offer (miu_ids holds it while picked).
    for (int k = 0; k < NS; k++) begin
      a |= {AW{px_q_cm02h[k]}} & xl_cm01h[k*AW +: AW];
      g |= {TW{px_q_cm02h[k]}} & xt_cm01h[k*TW +: TW];
    end
    pa_cm02h  = bb_q_cm02h ? n : a;
    ptg_cm02h = bb_q_cm02h ? m : g;
  end
  // The pair beside it (a re-ask's never: pkp is an entry's pick alone).
  logic          py_cm02h;                   // way 1 stands
  logic [OW-1:0] po1_cm02h;                  //   its line in page
  logic [TW-1:0] pt1_cm02h;                  //   and tag
  always_comb begin
    logic y, z;
    logic [OW-1:0] o, w;
    logic [TW-1:0] g, m;
    y = 1'b0; z = 1'b0; o = '0; w = '0; g = '0; m = '0;
    for (int e = 0; e < NE; e++) begin
      y |= pkp_q_cm02h[e] && p1_cm01h[e];
      z |= pkp_q_cm02h[e] && pn1_cm01h[e];
      o |= {OW{pkp_q_cm02h[e]}} & va1_cm01h[e*AW +: OW];
      w |= {OW{pkp_q_cm02h[e]}} & vn1_cm01h[e*AW +: OW];
      g |= {TW{pkp_q_cm02h[e]}} & rt1_cm01h[e*TW +: TW];
      m |= {TW{pkp_q_cm02h[e]}} & tn1_cm01h[e*TW +: TW];
    end
    py_cm02h  = bb_q_cm02h ? z : y;
    po1_cm02h = bb_q_cm02h ? w : o;
    pt1_cm02h = bb_q_cm02h ? m : g;
  end
  logic [IW-1:0] pid_cm02h;                  // a re-ask's id
  always_comb begin
    pid_cm02h = '0;
    for (int k = 0; k < NS; k++) pid_cm02h |= {IW{px_q_cm02h[k]}} & xi_cm01h[k*IW +: IW];
  end
  // The pick's footprint: the entry's, a re-ask's by its offered entry; a
  // later pass's only (a re-ask's kind reads K_LATER).
  logic [NS-1:0] pfp_cm02h;
  always_comb begin
    logic [NS-1:0] f;
    f = '0;
    for (int e = 0; e < NE; e++) f |= {NS{pkr_q_cm02h[e]}} & fp_q_cm02h[e*NS +: NS];
    for (int k = 0; k < NS; k++)
      for (int e = 0; e < NE; e++)
        f |= {NS{px_q_cm02h[k] && xe_cm01h[k*EW +: EW] == EW'(e)}} & fp_q_cm02h[e*NS +: NS];
    pfp_cm02h = (pkd_cm02h == miu_kind_pkg::K_LATER) ? f : '0;
  end
  logic [VW-1:0] vq_q_cm03h;
  logic vq_en_cm02h;
  assign vq_en_cm02h = pv_q_cm02h;
  always_ff @(posedge miu_core_clk) begin
    if (vq_en_cm02h) vq_q_cm03h <= pa_cm02h[OW +: VW];
  end
  assign vq_cm03h = vq_q_cm03h;

  // ---- the queue of picks at the TLB: their entry, kind and page offset ---
  for (genvar q = 0; q < NS; q++) begin : g_q
    logic q_en_cm02h;
    assign q_en_cm02h = pv_q_cm02h && qw_q_cm02h == SB'(q);
    always_ff @(posedge miu_core_clk) begin
      if (q_en_cm02h) begin
        qe_q_cm02h[q*EW +: EW] <= pe_q_cm02h;
        qk_q_cm02h[q*KW +: KW] <= pkd_cm02h;
        qt_q_cm02h[q*TW +: TW] <= ptg_cm02h;
        qo_q_cm02h[q*OW +: OW] <= pa_cm02h[OW-1:0];
        qx_q_cm02h[q]          <= |px_q_cm02h;
        qi_q_cm02h[q*IW +: IW] <= pid_cm02h;
        qp_q_cm02h[q*NS +: NS] <= pfp_cm02h;
        qa_q_cm02h[q]          <= py_cm02h;
        qs_q_cm02h[q]          <= spare_cm02h;
        qo1_q_cm02h[q*OW +: OW] <= po1_cm02h;
        qt1_q_cm02h[q*TW +: TW] <= pt1_cm02h;
      end
    end
  end
  logic [EW-1:0] he_cm02h;                   // the queue's head
  logic [KW-1:0] hk_cm02h;
  logic [TW-1:0] ht_cm02h;
  logic [OW-1:0] ho_cm02h;
  logic          hx_cm02h;
  logic [IW-1:0] hi_cm02h;
  logic [NS-1:0] hp_cm02h;
  logic          hy_cm02h;                   // the head's pair, kept
  logic          hd_cm02h;                   //   or dropped
  logic [OW-1:0] ho1_cm02h;
  logic [TW-1:0] ht1_cm02h;
  always_comb begin
    hx_cm02h = '0;
    hi_cm02h = '0;
    hp_cm02h = '0;
    hy_cm02h = 1'b0;
    hd_cm02h = 1'b0;
    ho1_cm02h = '0;
    ht1_cm02h = '0;
    for (int q = 0; q < NS; q++) begin
      hx_cm02h |= (qrh_q_cm02h == SB'(q)) && qx_q_cm02h[q];
      hi_cm02h |= {IW{qrh_q_cm02h == SB'(q)}} & qi_q_cm02h[q*IW +: IW];
      hp_cm02h |= {NS{qrh_q_cm02h == SB'(q)}} & qp_q_cm02h[q*NS +: NS];
      hy_cm02h |= (qrh_q_cm02h == SB'(q)) && qa_q_cm02h[q] && qs_q_cm02h[q];
      hd_cm02h |= (qrh_q_cm02h == SB'(q)) && qa_q_cm02h[q] && !qs_q_cm02h[q];
      ho1_cm02h |= {OW{qrh_q_cm02h == SB'(q)}} & qo1_q_cm02h[q*OW +: OW];
      ht1_cm02h |= {TW{qrh_q_cm02h == SB'(q)}} & qt1_q_cm02h[q*TW +: TW];
    end
  end
  always_comb begin
    he_cm02h = '0;
    hk_cm02h = '0;
    ht_cm02h = '0;
    ho_cm02h = '0;
    for (int q = 0; q < NS; q++) begin
      he_cm02h |= {EW{qrh_q_cm02h == SB'(q)}} & qe_q_cm02h[q*EW +: EW];
      hk_cm02h |= {KW{qrh_q_cm02h == SB'(q)}} & qk_q_cm02h[q*KW +: KW];
      ht_cm02h |= {TW{qrh_q_cm02h == SB'(q)}} & qt_q_cm02h[q*TW +: TW];
      ho_cm02h |= {OW{qrh_q_cm02h == SB'(q)}} & qo_q_cm02h[q*OW +: OW];
    end
  end
  // The grant, flopped: the result is here while pg_q is.
  logic pg_en_cm02h;
  assign pg_en_cm02h = (ni_q_cm02h != '0) || pg_q_cm02h || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (pg_en_cm02h) pg_q_cm02h <= !rst_r01h && pg_cm01h;
  end
  (* keep *) logic [CW-1:0] nio_q_cm02h;     // ni's copy out (miu_mq's hold, MA-54)
  logic qp_en_cm02h;
  assign qp_en_cm02h = pv_q_cm02h || pg_q_cm02h || rel_q_cm02h || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (qp_en_cm02h) begin
      qw_q_cm02h <= rst_r01h ? '0 : SB'(qw_q_cm02h + SB'(pv_q_cm02h));
      qr_q_cm02h <= rst_r01h ? '0 : SB'(qr_q_cm02h + SB'(pg_q_cm02h));
      qrh_q_cm02h <= rst_r01h ? '0 : SB'(qrh_q_cm02h + SB'(pg_q_cm02h));
      nr_q_cm02h <= rst_r01h ? '0 : RC'(nr_q_cm02h + (pv_q_cm02h ? RC'(1) + RC'(spare_cm02h) : RC'(0))
                                                   - RC'(rel_q_cm02h)
                                                   - (pg_q_cm02h ? RC'(1) + RC'(hy_cm02h) : RC'(0)));
      rel_q_cm02h <= !rst_r01h && pv_q_cm02h && spare_cm02h && !py_cm02h;
      ni_q_cm02h <= rst_r01h ? '0 : CW'(ni_q_cm02h + CW'(pv_q_cm02h) - CW'(pg_q_cm02h));
      nio_q_cm02h <= rst_r01h ? '0 : CW'(ni_q_cm02h + CW'(pv_q_cm02h) - CW'(pg_q_cm02h));
    end
  end

  // ---- a miss, back to the requester ---------------------------------------
  logic tx_q_cm03h;
  logic [EW-1:0] te_q_cm03h;
  logic [TW-1:0] tt_q_cm03h;
  logic tx1_q_cm03h;
  logic [TW-1:0] tt1_q_cm03h;
  logic tx_en_cm02h;
  assign tx_en_cm02h = pg_q_cm02h || tx_q_cm03h || tx1_q_cm03h || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (tx_en_cm02h) begin
      tx_q_cm03h <= !rst_r01h && pg_q_cm02h && !ph_cm01h && !hx_cm02h;
      te_q_cm03h <= he_cm02h;
      tt_q_cm03h <= ht_cm02h;
      tx1_q_cm03h <= !rst_r01h && pg_q_cm02h && (hd_cm02h || (!ph_cm01h && hy_cm02h));
      tt1_q_cm03h <= ht1_cm02h;
    end
  end
  // A re-ask's miss goes to miu_ids by its id's quarter (the low bits), not
  // to the requester.
  logic [NS-1:0] xm_q_cm03h;
  always_ff @(posedge miu_core_clk) begin
    if (tx_en_cm02h)
      for (int k = 0; k < NS; k++)
        xm_q_cm03h[k] <= !rst_r01h && pg_q_cm02h && !ph_cm01h && hx_cm02h && hi_cm02h[SB-1:0] == SB'(k);
  end
  assign xm_cm03h = xm_q_cm03h;
  // The miss held a cycle: one gate for the valid, entry and tag (opened by
  // the miss and by the valid it set, which it clears).
  logic tv_q_cm04h;
  logic [EW-1:0] te_q_cm04h;
  logic [TW-1:0] tt_q_cm04h;
  logic tv1_q_cm04h;
  logic [TW-1:0] tt1_q_cm04h;
  logic tv_en_cm03h;
  assign tv_en_cm03h = tx_q_cm03h || tx1_q_cm03h || tv_q_cm04h || tv1_q_cm04h || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (tv_en_cm03h) begin
      tv_q_cm04h <= !rst_r01h && tx_q_cm03h;
      te_q_cm04h <= te_q_cm03h;
      tt_q_cm04h <= tt_q_cm03h;
      tv1_q_cm04h <= !rst_r01h && tx1_q_cm03h;
      tt1_q_cm04h <= tt1_q_cm03h;
    end
  end
  assign qe_cm02h = qe_q_cm02h;
  assign qx_cm02h = qx_q_cm02h;
  assign qr_cm02h = qr_q_cm02h;
  assign ni_cm02h = nio_q_cm02h;
  assign tv_cm04h = tv_q_cm04h;
  assign te_cm04h = te_q_cm04h;
  assign tt_cm04h = tt_q_cm04h;
  assign tx_cm03h = tx_q_cm03h;
  assign te_cm03h = te_q_cm03h;
  assign tt_cm03h = tt_q_cm03h;
  assign tx1_cm03h = tx1_q_cm03h;
  assign tt1_cm03h = tt1_q_cm03h;
  assign tv1_cm04h = tv1_q_cm04h;
  assign tt1_cm04h = tt1_q_cm04h;

  // ---- the walker's read, staged -------------------------------------------
  logic wl_cm02h;                            // it loads now: the walker first
  assign wl_cm02h = ws_q_cm02h && room_cm02h;
  logic ws_en_cm02h;
  assign ws_en_cm02h = wl_q_cm01h || ws_q_cm02h || rst_r01h;
  (* keep *) logic wso_q_cm02h;              // for wb
  always_ff @(posedge miu_core_clk) begin
    if (ws_en_cm02h) begin
      ws_q_cm02h  <= !rst_r01h && (wl_q_cm01h || (ws_q_cm02h && !wl_cm02h));
      wso_q_cm02h <= !rst_r01h && (wl_q_cm01h || (ws_q_cm02h && !wl_cm02h));
    end
  end
  logic wa_en_cm01h;
  assign wa_en_cm01h = wl_q_cm01h;
  always_ff @(posedge miu_core_clk) begin
    if (wa_en_cm01h) begin
      wa_q_cm02h <= wpa_cm01h;
      wf_q_cm02h <= wf_cm01h;
    end
  end
  assign wb_cm02h = wso_q_cm02h;

  // ---- the candidates --------------------------------------------------------
  // A TLB hit takes the lowest free register, the walker's read the next
  // (the lowest with no grant), and a pair's way 1 the highest (above both: it loads only with a
  // register spare past them, so the lower loads first, as the age bits
  // take it; and it needs no third-lowest).
  logic [NC-1:0] f0_cm02h, f1_cm02h, hf_cm02h;   // the two lowest free, the highest
  // Round robin (MI, MA 696: the slot binding's cost): the free registers
  // in order from a pointer, tm[j] = j at or past it (a thermometer of
  // flops). j comes before k when both sit on one side of the pointer and
  // j < k, or j sits past it and k before it. Flat one-hot terms, not a
  // priority chain: free before k, one or two of them, and free after.
  logic [NC-1:0] tm_q_cm02h;
  always_comb
    for (int k = 0; k < NC; k++) begin
      logic b1, b2, ab;
      b1 = 1'b0; b2 = 1'b0; ab = 1'b0;
      for (int j = 0; j < NC; j++)
        if (j != k) begin
          logic bf;
          bf = (j < k) ? (tm_q_cm02h[j] || !tm_q_cm02h[k]) : (tm_q_cm02h[j] && !tm_q_cm02h[k]);
          b2 = b2 || (bf && b1 && !cv_q_cm02h[j]);
          b1 = b1 || (bf && !cv_q_cm02h[j]);
          ab = ab || (!bf && !cv_q_cm02h[j]);
        end
      f0_cm02h[k] = !cv_q_cm02h[k] && !b1;
      f1_cm02h[k] = !cv_q_cm02h[k] && b1 && !b2;
      hf_cm02h[k] = !cv_q_cm02h[k] && !ab;
    end
  logic rl_cm02h;                            // a TLB hit loads now
  assign rl_cm02h = pg_q_cm02h && ph_cm01h;
  // In the round robin's order: a grant's result takes the first free
  // register, a pair's way 1 the next, and the walker's read the last while
  // a grant is in hand (else the first): the pass lines of a pick sit on
  // successive slots. The data selects are of flops alone (not room's), and
  // only cv says what loaded (a free register's contents are unread).
  logic [NC-1:0] sw_cm02h;                   // the walker's data select
  // Kept off the grant's and its pair's: then the walker has no room.
  assign sw_cm02h = !ws_q_cm02h ? '0 : pg_q_cm02h ? hf_cm02h & ~f0_cm02h & ~(hy_cm02h ? f1_cm02h : '0) : f0_cm02h;
  logic [NC-1:0] lw_cm02h, lr_cm02h;         // the register each loads
  assign lw_cm02h = wl_cm02h ? sw_cm02h : '0;
  logic [NC-1:0] lg_cm02h;                   // the register a grant's result loads
  assign lg_cm02h = pg_q_cm02h ? f0_cm02h : '0;
  assign lr_cm02h = rl_cm02h ? lg_cm02h : '0;
  // Way 1's data goes to the second free register unless it is the
  // walker's (flops alone).
  logic [NC-1:0] s1_cm02h;
  assign s1_cm02h = f1_cm02h & ~sw_cm02h;
  logic [NC-1:0] sy_cm02h, sx_cm02h;         // the data selects: way 1's, way 0's (the walker's sw)
  assign sy_cm02h = s1_cm02h;
  assign sx_cm02h = ~s1_cm02h & ~sw_cm02h;
  logic [NC-1:0] l1_cm02h;                   // a pair's way 1
  assign l1_cm02h = (rl_cm02h && hy_cm02h) ? f1_cm02h : '0;
  // What a hit would load (flops alone): the hit (ph, a late input) meets
  // the next state only at its last select (cv, co).
  logic [NC-1:0] ah_cm02h, lh_cm02h;
  assign ah_cm02h = !pg_q_cm02h ? '0 : f0_cm02h | (hy_cm02h ? f1_cm02h : '0);
  assign lh_cm02h = lw_cm02h | ah_cm02h;     // ld with a hit
  // Offered (MA 696): register k is on slot k mod NS, and a slot offers the
  // older of its loaded registers (the age bits, flops alone).
  logic [NC-1:0] sof_cm02h;
  always_comb
    for (int k = 0; k < NC; k++) begin
      sof_cm02h[k] = cv_q_cm02h[k];
      for (int j = k % NS; j < NC; j += NS)
        if (j < k)      sof_cm02h[k] = sof_cm02h[k] && !(cv_q_cm02h[j] && co_q_cm02h[j*NC - j*(j+1)/2 + (k-j-1)]);
        else if (j > k) sof_cm02h[k] = sof_cm02h[k] && !(cv_q_cm02h[j] && !co_q_cm02h[k*NC - k*(k+1)/2 + (j-k-1)]);
    end
  // The take, by slot (MA 696): each slot's offered register first (sof,
  // flops alone), then the rule over NS slots as at NC = NS.
  // A pair's two registers, each naming the other (flops alone).
  logic [NC*NC-1:0] pr_cm02h;                // [k*NC + j]: j and k one pair
  always_comb
    for (int k = 0; k < NC; k++)
      for (int j = 0; j < NC; j++)
        pr_cm02h[k*NC + j] = pm_q_cm02h[k*NC + j] && pm_q_cm02h[j*NC + k];
  // Slot s's offered register: any, its bank and its footprint, AND-OR'd.
  logic [NS-1:0]    sv_cm02h;
  logic [NS*BW-1:0] sb_cm02h;
  logic [NS*NS-1:0] sp_cm02h;
  always_comb begin
    sv_cm02h = '0; sb_cm02h = '0; sp_cm02h = '0;
    for (int k = 0; k < NC; k++) begin
      sv_cm02h[k % NS] |= sof_cm02h[k];
      sb_cm02h[(k % NS)*BW +: BW] |= {BW{sof_cm02h[k]}} & cb_q_cm02h[k*BW +: BW];
      sp_cm02h[(k % NS)*NS +: NS] |= {NS{sof_cm02h[k]}} & cp_q_cm02h[k*NS +: NS];
    end
  end
  // Eligible: offered, its slot free of a first pass, its footprint clear
  // of every first pass's, and its bank's credit gate passes.
  logic [NS-1:0] el_cm02h;
  always_comb begin
    for (int t = 0; t < NS; t++) begin
      logic [BW-1:0] b;
      b = sb_cm02h[t*BW +: BW];
      el_cm02h[t] = sv_cm02h[t] && !own_cm01h[t] && !(|(sp_cm02h[t*NS +: NS] & own_cm01h)) &&
                    !used_cm01h[b] && ge2_cm01h[b];
    end
  end
  // The full A1 gate among the slots' offers: cx[t][u], u's older than t's
  // and their footprints meeting, not one pair (flops alone); then NS-1
  // rounds, each fixing the next oldest.
  logic [NS*NS-1:0] cx_cm02h;                // [t*NS + u]
  always_comb begin
    cx_cm02h = '0;
    for (int k = 0; k < NC; k++)
      for (int j = 0; j < NC; j++)
        if (j % NS != k % NS) begin
          logic older;
          if (j < k) older = co_q_cm02h[j*NC - j*(j+1)/2 + (k-j-1)];
          else       older = !co_q_cm02h[k*NC - k*(k+1)/2 + (j-k-1)];
`ifdef CCV_CTL_PASS_OVER_PASS
          older = 1'b0;   // control (test/miu/run-rtl.sh): no gate among the passes
`endif
          cx_cm02h[(k % NS)*NS + (j % NS)] |= sof_cm02h[k] && sof_cm02h[j] && older && !pr_cm02h[k*NC + j];
        end
    for (int t = 0; t < NS; t++)
      for (int u = 0; u < NS; u++)
        cx_cm02h[t*NS + u] = cx_cm02h[t*NS + u] && (|(sp_cm02h[t*NS +: NS] & sp_cm02h[u*NS +: NS]));
  end
  logic [NS-1:0] ts_cm02h;                   // slot t takes its offer
  always_comb begin
    logic [NS-1:0] t;
    t = el_cm02h;
    for (int r = 1; r < NS; r++) begin
      logic [NS-1:0] u;
      for (int k = 0; k < NS; k++) u[k] = el_cm02h[k] && !(|(cx_cm02h[k*NS +: NS] & t));
      t = u;
    end
    ts_cm02h = t;
  end
  logic [NC-1:0] tk_cm02h;
  always_comb
    for (int k = 0; k < NC; k++) tk_cm02h[k] = sof_cm02h[k] && ts_cm02h[k % NS];
  logic [LW-1:0] hpa_cm02h;                   // the hit's PA line and fold
  logic [FW-1:0] hpf_cm02h;
  assign hpa_cm02h = {pp_cm01h, ho_cm02h};
  assign hpf_cm02h = pf_cm01h ^ lofold(ho_cm02h);
  logic [LW-1:0] hpa1_cm02h;                  // and its pair's
  logic [FW-1:0] hpf1_cm02h;
  assign hpa1_cm02h = {pp_cm01h, ho1_cm02h};
  assign hpf1_cm02h = pf_cm01h ^ lofold(ho1_cm02h);
  // The take, flopped, shares the candidates' gate: miu_lead at H loads
  // candidate k by it, and reads the register, which holds through H (a
  // free one loads at H's end at the earliest).
  logic [NC-1:0] tq_q_cm03h;
  logic cv_en_cm02h;
  assign cv_en_cm02h = (|cv_q_cm02h) || (|tq_q_cm03h) || pg_q_cm02h || ws_q_cm02h || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (cv_en_cm02h) begin
      for (int k = 0; k < NC; k++) begin
        cv_q_cm02h[k]  <= !rst_r01h && ((ph_cm01h ? lh_cm02h[k] : lw_cm02h[k]) || (cv_q_cm02h[k] && !tk_cm02h[k]));
        cvo_q_cm02h[k] <= !rst_r01h && ((ph_cm01h ? lh_cm02h[k] : lw_cm02h[k]) || (cv_q_cm02h[k] && !tk_cm02h[k]));
      end
      tq_q_cm03h <= rst_r01h ? '0 : tk_cm02h;
    end
  end
  // The candidates' age: a loaded register is the youngest; of those loaded
  // together, the walker's, then the hit's, then its pair's (the lower,
  // but the walker's above a hit's). It changes only on a
  // load, so its gate is a load's (6 flops, under 8: the module's 2%).
  logic co_en_cm02h;
  assign co_en_cm02h = pg_q_cm02h || (ws_q_cm02h && !(&cv_q_cm02h)) || rst_r01h;
  logic [NC-1:0] ld_cm02h;                   // register k loads
  assign ld_cm02h = lw_cm02h | lr_cm02h | l1_cm02h;
  // The pointer moves past the last register a grant's result takes, hit
  // or not (flops alone: the hit is a late input), its pair's way 1 if
  // any, else the walker's (one-hot each): tm[j] = some register before j,
  // or the last.
  logic [NC-1:0] lp_cm02h, tm_d_cm02h;
  assign lp_cm02h = pg_q_cm02h ? (hy_cm02h ? f1_cm02h : f0_cm02h) : lw_cm02h;
  always_comb
    for (int j = 0; j < NC; j++)
      tm_d_cm02h[j] = (|lp_cm02h) ? (lp_cm02h[NC-1] || (j > 0 && (|(lp_cm02h & ((NC'(1) << j) - NC'(1)))))) : tm_q_cm02h[j];
  always_ff @(posedge miu_core_clk) begin
    if (co_en_cm02h)
      tm_q_cm02h <= rst_r01h ? '1 : tm_d_cm02h;
    if (co_en_cm02h)
      for (int j = 0; j < NC; j++)
        for (int k = j + 1; k < NC; k++)
          // Of two loaded together: the walker's, then the hit's, then its
          // pair's (by role: the round robin orders no index).
          co_q_cm02h[j*NC - j*(j+1)/2 + (k-j-1)] <= ph_cm01h ?
            (lh_cm02h[k] && (!lh_cm02h[j] || lw_cm02h[j] || (lg_cm02h[j] && !lw_cm02h[k]))) ||
            (co_q_cm02h[j*NC - j*(j+1)/2 + (k-j-1)] && !lh_cm02h[j]) :
            (lw_cm02h[k] && !lw_cm02h[j]) || (co_q_cm02h[j*NC - j*(j+1)/2 + (k-j-1)] && !lw_cm02h[j]);
  end
  for (genvar k = 0; k < NC; k++) begin : g_c
    logic c_en_cm02h;
    // A free register loads whenever a result or the walker may land (CG-5:
    // the hit bit is an input, so it gates only cv; and the enable stays
    // off the free-register priority). What a free register holds is unread.
    assign c_en_cm02h = !cv_q_cm02h[k] && (pg_q_cm02h || ws_q_cm02h);
    always_ff @(posedge miu_core_clk) begin
      if (c_en_cm02h) begin
        // One-hot AND-OR (the walker's, way 1's, way 0's), the three
        // selects' fanout trees side by side.
        ca_q_cm02h[k*LW +: LW] <= ({LW{sw_cm02h[k]}} & wa_q_cm02h) | ({LW{sy_cm02h[k]}} & hpa1_cm02h) |
                                  ({LW{sx_cm02h[k]}} & hpa_cm02h);
        cb_q_cm02h[k*BW +: BW] <= ({BW{sw_cm02h[k]}} & wa_q_cm02h[BW-1:0]) | ({BW{sy_cm02h[k]}} & ho1_cm02h[BW-1:0]) |
                                  ({BW{sx_cm02h[k]}} & ho_cm02h[BW-1:0]);
        cf_q_cm02h[k*FW +: FW] <= ({FW{sw_cm02h[k]}} & wf_q_cm02h) | ({FW{sy_cm02h[k]}} & hpf1_cm02h) |
                                  ({FW{sx_cm02h[k]}} & hpf_cm02h);
        ck_q_cm02h[k*KW +: KW] <= sw_cm02h[k] ? KWALK : hk_cm02h;
        ct_q_cm02h[k*TW +: TW] <= ({TW{sy_cm02h[k]}} & ht1_cm02h) | ({TW{sx_cm02h[k]}} & ht_cm02h);
        ce_q_cm02h[k*EW +: EW] <= sw_cm02h[k] ? '0 : he_cm02h;
        cr_q_cm02h[k]          <= !sw_cm02h[k] && hx_cm02h;
        ci_q_cm02h[k*IW +: IW] <= hi_cm02h;
        cp_q_cm02h[k*NS +: NS] <= sw_cm02h[k] ? '0 : hp_cm02h;
        pm_q_cm02h[k*NC +: NC] <= sw_cm02h[k] ? '0 : l1_cm02h[k] ? lr_cm02h : l1_cm02h;
      end
    end
  end
  assign tq_cm03h = tq_q_cm03h;
  assign cv_cm02h = cvo_q_cm02h;
  // A slot's candidate valid, for the readers that see one candidate a slot:
  // any of its registers (r mod NS) standing, from the output copies.
  always_comb
    for (int k = 0; k < NS; k++) begin
      cs_cm02h[k] = 1'b0;
      for (int r = k; r < NC; r += NS)
        cs_cm02h[k] = cs_cm02h[k] | cvo_q_cm02h[r];
    end
  assign ca_cm02h = ca_q_cm02h;
  assign cf_cm02h = cf_q_cm02h;
  assign ck_cm02h = ck_q_cm02h;
  assign ct_cm02h = ct_q_cm02h;
  assign ce_cm02h = ce_q_cm02h;
  assign cr_cm02h = cr_q_cm02h;
  assign ci_cm02h = ci_q_cm02h;

  // ---- assertions ------------------------------------------------------------
  // A hit always finds a register (the reservation), and the TLB's queue
  // never holds more than NS (its credits).
  `CCV_ASSERT(hit_room, !(rl_cm02h && (f0_cm02h == '0 || (wl_cm02h && pg_q_cm02h && f1_cm02h == '0))))
  // The walker's read, when it loads, finds its register (walk_room).
  `CCV_ASSERT(walk_room, !(wl_cm02h && sw_cm02h == '0))
  `CCV_ASSERT(pair_room, !(rl_cm02h && hy_cm02h && (l1_cm02h == '0 || (l1_cm02h & (lw_cm02h | lr_cm02h)) != '0)))
  `CCV_ASSERT(ni_bound, ni_q_cm02h <= CW'(NS) && nr_q_cm02h <= RC'(NC) && RC'(ni_q_cm02h) <= nr_q_cm02h)
  // A pair only on a pick of an entry, never a re-ask's.
  `CCV_ASSERT(pair_entry, !(pv_q_cm02h && py_cm02h && (|px_q_cm02h)))
  // A grant only while a pick is at the TLB.
  `CCV_ASSERT(pg_owed, !(pg_q_cm02h && ni_q_cm02h == '0))
  // The walker sends no read while one is staged.
  `CCV_ASSERT(walk_one, !(wl_q_cm01h && ws_q_cm02h))
  // The full A1 gate: no two taken share a section, nor one a first pass's.
  // A pair's two are one write (shape A): exempt from each other.
  function automatic logic fp_clash(input logic [NC-1:0] t, input logic [NC*NS-1:0] cp, input logic [NS-1:0] own,
                                    input logic [NC*NC-1:0] pr);
    fp_clash = 1'b0;
    for (int k = 0; k < NC; k++)
      if (t[k]) begin
        fp_clash = fp_clash || (|(cp[k*NS +: NS] & own));
        for (int j = 0; j < k; j++)
          fp_clash = fp_clash || (t[j] && !pr[k*NC + j] && (|(cp[k*NS +: NS] & cp[j*NS +: NS])));
      end
  endfunction
  // (Control pass-over-pass, CCV_CTL_PASS_OVER_PASS, must trip it.)
  `CCV_ASSERT(a1_fp, !fp_clash(tk_cm02h, cp_q_cm02h, own_cm01h, pr_cm02h))
  // A slot takes one register at most (MA 696).
  function automatic logic slot_two(input logic [NC-1:0] t);
    slot_two = 1'b0;
    for (int k = 0; k < NC; k++)
      for (int j = k + NS; j < NC; j += NS) slot_two = slot_two || (t[k] && t[j]);
  endfunction
  `CCV_ASSERT(slot_one, !slot_two(tk_cm02h))
  // A pick is one entry, and one that asked.
  `CCV_ASSERT(pick_one, $onehot0(pn_cm02h) && ((pn_cm02h & ~(rg_cm01h | rf_cm01h | rd_cm01h)) == '0))
  // A re-ask pick is one quarter, offering, and never with an entry's.
  `CCV_ASSERT(xpick_one, $onehot0(xn_cm02h) && ((xn_cm02h & ~xv_cm01h) == '0) && !((|xn_cm02h) && (|pn_cm02h)))
  // The re-asks' stale reads (ccv_miu.feedback.json: miu_ids' offer, read
  // at its declared lag): miu_ids holds a picked offer until it sees the
  // pick (xg, this module's flop of it), so the cycle after a pick, when
  // this module reads the re-ask's line and tag by that flop and masks the
  // quarter, the offer still stands; miu_ids' xg_off, here at the reader.
  // An offer read a cycle later than declared is still up the cycle the
  // mask has passed: the quarter is picked again, and a cycle on, read
  // here, its offer has fallen.
  `CCV_ASSERT(xpick_stands, rst_r01h || (px_q_cm02h & ~xv_cm01h) == '0)
  // The requests' stale reads (ccv_miu.feedback.json: the requester's
  // level, rm, line, tag and pairs, each read at its declared lag): the
  // requester's rf counts requests past last-but-one cycle's pick, this
  // module masks last cycle's (unless rm), so a request is picked once. A
  // later pass's tag {record, L} names one request (no pass of a (record,
  // line) stands while another is picked), so a pick, read a cycle on,
  // reads no tag that a pick of its entry at the TLB still holds. A level
  // read a cycle later than declared stands past the mask: the request is
  // picked again while its first pick waits at the TLB.
  logic [NS-1:0] qv_cm02h;                   // the queue's picks at the TLB
  logic          dup_cm02h;                  // a pick reads a tag one of them holds
  always_comb begin
    dup_cm02h = 1'b0;
    for (int q = 0; q < NS; q++) begin
      qv_cm02h[q] = CW'(SB'(SB'(q) - qr_q_cm02h)) < ni_q_cm02h;
      if (qv_cm02h[q] && !qx_q_cm02h[q] && qk_q_cm02h[q*KW +: KW] == miu_kind_pkg::K_LATER &&
          qe_q_cm02h[q*EW +: EW] == pe_q_cm02h)
        dup_cm02h = dup_cm02h || qt_q_cm02h[q*TW +: TW] == ptg_cm02h ||
                    (qa_q_cm02h[q] && qt1_q_cm02h[q*TW +: TW] == ptg_cm02h) ||
                    (py_cm02h && (qt_q_cm02h[q*TW +: TW] == pt1_cm02h ||
                                  (qa_q_cm02h[q] && qt1_q_cm02h[q*TW +: TW] == pt1_cm02h)));
    end
  end
  `CCV_ASSERT(pick_once, rst_r01h || !((|pkr_q_cm02h) && pkd_cm02h == miu_kind_pkg::K_LATER && dup_cm02h))
  // The take's stale credit reads (ccv_miu.feedback.json: ge2, miu_cred's
  // flop of the count after last-but-one cycle, and used, miu_lead's flop of
  // last cycle's launches): a take needs no launch on its bank last cycle
  // and two cycles' credit, so the spends counted this cycle leave the bank
  // none, and the cycle after a take (the register still holds its bank)
  // its bank still reads ge2: the take's pass and the first passes A1
  // admits beside it fit. A count or used read a cycle staler takes on a
  // bank whose count has fallen below two cycles' credit.
  logic [NC-1:0] tc_bad_cm03h;   // take k's bank short of credit
  always_comb
    for (int k = 0; k < NC; k++) tc_bad_cm03h[k] = tq_q_cm03h[k] && !ge2_cm01h[cb_q_cm02h[k*BW +: BW]];
  `CCV_ASSERT(take_credit, rst_r01h || tc_bad_cm03h == '0)

endmodule
`undef CCV_CLK
`undef CCV_RST
