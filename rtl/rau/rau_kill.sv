//===-- rau_kill.sv - RAU kill fabric, fault identity, CSRs, snapshot ------===//
//
// Spec: docs/design-snapshots/rau-spec.md (live: CCV per-block architecture
//       specs, RAU tab): RTL partition (Phase 2), rau_kill's row and the
//       rules between the modules (WA-33; WA revs 99-101); Flows, Kill;
//       Structures, Kill state and Fault identity; CSR map.
// Model: sim/rau/rau_core.cpp, decideKill(), takeCfg()'s kill request,
//       takeStatus()'s fault, takeMigDone()'s ue, takeAcks(), requestMc(),
//       startPending(), startKill(), endKill(), latchFault().
//
// What it holds: the kill state (the running kill's kind, epoch, the ack
// latch, the watchdog, dead), the pending host kills (a bit per grid entry
// and one for the staged grid) and the pending fault, the kill mask and its
// copies, the fault identity, RAU's CSRs (kill_limit, the sticky kill
// status, the debug index, bring-up, the clock gate's fields), the three
// kill counters, and the CSR responder whose read path takes the other 16
// counters as data. It drives the kill broadcast and nothing else on a
// channel.
//
// Timing, in the model's cycles. A request is registered in t, the cycle
// its payload is held (the lead valid's capture flop is high in t): a host
// kill (cfg kill_req with a grid's tag), a fault (status fault_taken), a
// machine check (cfg kill_req with the all-ones tag, a PCA restore done
// with ue, or the watchdog). Requests of one cycle start together at its
// edge (the model's I7): kill_valid is high in t + 1 (kv), the mask and
// the epoch from t + 2, held until the next kill's kill_valid. Every write
// that edge makes is enabled by this module's own flops: the lead valid
// captures and the kill state; kill_req, kill_grid, fault_taken, ue and
// the acks steer only D (CG-5; WA-33). The kill's kind and its host grids
// are written at t + 1, enabled by kv, from kind_q (the kind decided in t)
// and the pending host-kill bits, which hold the grids decided in t until
// kv takes them.
//
// The host mask takes two cycles (WI-10 (3)): in t, the grid set (the tag
// match ORed with the pending bits) selects each CTA slot's bit into the
// 8-bit slot mask's flops, and a set with no LIVE slot (each entry's
// LIVE-slot bit, beside the set) is a kill with no broadcast (hk0: no
// kill_valid, no epoch, no watchdog; the grids end killed when their slots
// drain, which the grid table does from hk0); in t + 1 each context takes
// its slot's bit, qualified by not FREE, into the mask flops. A fault
// kill's mask is every context not FREE, a machine check's all ones.
//
// Acks are levels with their epoch; an ack counts only with the current
// epoch, latched in ack until the next kill. The kill ends on the latch:
// in the cycle after the last ack it waits for is read (all eight, a
// machine check all but MIU's), so the end and the watchdog both read
// registered state (WI-22 (11)), and kend is high the cycle after. A
// pending kill registers in the cycle after kend's (WI-10 (6)). The
// watchdog counts from kill_valid's cycle, 0 there, and fires when the
// count reaches kill_limit with a latched ack still out, a fault or host
// kill only: it writes the sticky status and starts a machine check in
// that cycle. kill_limit = 0 fires in kill_valid's cycle (WI-10 (10)).
//
// Fault identity: latched in two stages from a cycle after the fault
// registers (fl), only while valid is 0 (ISA §12.6; DA 141): at fl, the
// warp, its warp_in_cta and its CTA slot, by rau_ctx's registered status
// warp; a cycle on, the slot's ctaid and its grid's tag. The tables do not
// change for a live context, so the values are the model's; the CSR shows
// them from t + 3 (the RAU tab says t + 2; WI tab).
//
// CSRs (the CSR map, params/csr_map.json, TI-811: every offset and field
// position comes from ccv_csr_pkg). RAU's slot is ccv_common_csr_hdr's in
// ccv_rau (WI-71, re:TI-823): the header answers BLK_ID, CG_CTRL and STATUS
// (words 0-3), owns the slot's credit, and hands this module words 4..63 as
// own_v (csrv here, a cycle ahead) and own_req (csrq, {word, write data,
// write enable}, MSB first, held by the header). The answer goes two cycles
// after the request lands: the request is flopped first, so every CSR write
// is enabled by this module's flops (CG-5). own_done is a cycle's pulse;
// own_rdata and own_err hold from it to the next answer, as the header
// requires; the control CCV_MUT_OWN_ERR_PULSE drops err's hold. An outside
// counter is read where the request lands, its word decoded from the
// payload. A counter clear lands at that edge, and an event in the same
// cycle counts after it. The other 16 counters' clears leave as cclr_v and
// cclr_i (offset 0x40 + 4 x cclr_i), a cycle after; each owner clears at its
// capture of them. The debug data words (DEBUG_DATA_0-3, 0x24-0x30) read 0
// until the snapshot's table read is built.
//
// err (TI-809; WA re:WI-128, RAU tab rev 189): set with done when a write
// names no writable word (an RO or reserved word, anything past 0x88),
// and on any access past 0x88 (word 34); such a write
// changes nothing. A write to an rw_idle word outside configuration mode
// never reaches RAU: CRU refuses it (CFG_MODE, ERR_STATUS), so RAU does not
// check it. The mutation control CCV_MUT_CSR_NO_ERR ties err to 0.
//
// Counter offsets: the order of the CSR map's list, 0x40 launches,
// admissions, admission waits by contexts, CTA slot, SPM, barriers, dirty,
// demotions, declines by occmo3, P, command credit, place, migration cap,
// kill, restores, fallbacks (ocnt 0 to 15), then this module's kills by
// host 0x80, fault 0x84 and machine check 0x88.
//
// Reset: rst_n is flopped twice (RST-1), the second stage as one kept copy
// per flop group, so every endpoint takes it at stage 2 (WA-33). Not reset:
// the request flops, the slot mask (read only at a host kill's kv), the
// fault identity's fields (read only under valid).
//
// Every output is a flop of its own: a register the decisions read has a
// kept copy for its output (NGD-7).
//
// The reference is sim/rau/rau_core.cpp; test/rau/kill_tb.cpp holds this
// module to a value model of it.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`include "ccv_csr_pkg.sv"
`define CCV_CLK rau_core_clk
`define CCV_RST rst_r02h
module rau_kill #(
  parameter int KILL_LIMIT = ccv_prov_pkg::CCV_RAU_KILL_LIMIT,   // kill_limit's reset
  parameter int NMC = 3,              // mask copies: kill_warp_mask, rau_ctx's, SYU's own net (WA-42); rau_admit's dropped: no reader; WA rev 245
  localparam int NW = ccv_params_pkg::CCV_WARP_CONTEXTS,          // contexts, 32
  localparam int NS = ccv_prov_pkg::CCV_P_MAX_CTA,                // CTA slots, 8
  localparam int NG = ccv_prov_pkg::CCV_P_GRID_ENTRIES,           // grid entries, 8
  localparam int WE = ccv_prov_pkg::CCV_P_W_KILL_EPOCH,           // 2
  localparam int WT = ccv_prelim_pkg::CCV_L_W_GRID_SEL,           // grid tag, 8
  localparam int WCA = ccv_prelim_pkg::CCV_L_W_CSR_WORD,          // 6: the word (TI-801 (2))
  localparam int WCD = ccv_params_pkg::CCV_W_CSR,                 // 32
  localparam int WCT = ccv_params_pkg::CCV_W_CTAID,               // 32
  localparam int NK = 8,              // killers: FET DEC OOE RCU MIU SPM SYU PCA
  localparam int KMIU = 4,            // MIU's ack, which a machine check does not wait for
  localparam int NOC = 16,            // the other modules' counters
  localparam int WW = $clog2(NW),     // 5
  localparam int WSL = $clog2(NS),    // 3
  localparam int WGE = $clog2(NG)     // 3
) (
  input  logic                 rau_core_clk,
  input  logic                 rst_n,
  // Lead valids on the wire, each a cycle ahead of its payload.
  input  logic                 cfgv_ca00h,     // ccv_cru_rau_cfg valid
  input  logic                 stv_ca00h,      // ccv_ooe_rau_status valid
  input  logic                 mdv_ca00h,      // ccv_pca_rau_mig_done valid
  input  logic                 csrv_ca00h,     // own_v: the header's handover of an own word, a cycle ahead (WI-71)
  // Payload fields, in the cycle after their valid.
  input  logic                 kreq_ca01h,     // cfg kill_req
  input  logic [WT-1:0]        kgrid_ca01h,    // cfg kill_grid
  input  logic                 ft_ca01h,       // status fault_taken
  input  logic [WW-1:0]        stw_ca01h,      // status warp
  input  logic                 ue_ca01h,       // mig_done ue
  input  logic [WCA+WCD:0]     csrq_ca01h,     // own_req: {word, data, write enable}, held by the header
  // The kill acks: levels, each with the epoch it answers (from the eight blocks' flops).
  input  logic [NK-1:0]        kack_ca01h,
  input  logic [NK*WE-1:0]     kaep_ca01h,
  // Tables, from the other modules' flops (the host-kill mask, the fault identity).
  input  logic [NW-1:0]        clive_ca01h,    // rau_ctx: context not FREE
  input  logic [NW*WSL-1:0]    cslot_ca01h,    // rau_ctx: each context's cta_slot
  input  logic [NW*5-1:0]      cwic_ca01h,     // rau_ctx: each context's warp_in_cta
  input  logic [WW-1:0]        fw_ca01h,       // rau_ctx: the registered status warp (the faulting warp at fl)
  input  logic [NS-1:0]        slive_ca01h,    // rau_admit: CTA slot LIVE
  input  logic [NS*WGE-1:0]    sgrid_ca01h,    // rau_ctx: each slot's grid entry
  input  logic [NS*WCT-1:0]    sctaid_ca01h,   // rau_admit: each slot's ctaid
  input  logic [NG-1:0]        glive_ca01h,    // rau_intake: grid entry not FREE
  input  logic [NG-1:0]        gkset_ca01h,    // rau_intake: a kill already took the entry
  input  logic [NG*WT-1:0]     gtag_ca01h,     // rau_intake: each entry's tag
  input  logic                 sgv_ca01h,      // rau_intake: a grid is staging
  input  logic [WT-1:0]        sgtag_ca01h,    // rau_intake: the staging grid's tag
  input  logic                 stend_ca00h,    // rau_intake: the staged grid's last beat (internal port, pulse)
  input  logic [NOC*32-1:0]    ocnt_ca01h,     // the other 16 counters, for the snapshot
  // the block's quiesced flop's terms (WA rev 244, re:WI-111; RAU tab rev 198)
  input  logic [7:0]           qlead_ca00h,    // the eight credited inbound channels' valids
  input  logic                 qi_ca01h,       // rau_intake's I (with grid_evt's CR)
  input  logic                 qa_ca01h,       // rau_admit's A (with spm_zero's CR)
  input  logic                 qc_ca01h,       // rau_ctx's C, or its eight channels' CR
  // The kill broadcast.
  output logic                 kv_ca02h,       // kill_valid
  output logic [NW-1:0]        kmask_ca02h,    // kill_warp_mask
  output logic [WE-1:0]        kep_ca02h,      // kill_epoch
  output logic [NW-1:0]        kmask_c_ca02h,  // the mask, rau_ctx's copy
  output logic [NW-1:0]        kmask_s_ca02h,  // kill_warp_mask_syu: SYU's own net, no other load (WA-42)
  // Kill state, for the other modules' decisions.
  output logic [2:0]           kkind_ca02h,    // with kv or hk0: 0 host, 1 fault, 4-7 machine check (origin in [1:0])
  output logic                 hk0_ca02h,      // a host kill with no broadcast registered in the cycle before
  output logic [NG:0]          kph_ca02h,      // pending host kills ([NG] the staged grid); with kv or hk0, the kill's grids
  output logic                 kwait_ca02h,    // a kill waits for its acks
  output logic [1:0]           krk_ca02h,      // the waiting kill's kind: 0 host, 1 fault, 2 machine check
  output logic                 kend_ca02h,     // the last ack was read in the cycle before
  output logic                 dead_ca02h,     // after a machine check's acks, until rst_n
  output logic                 kpf_ca02h,      // a fault kill pends
  output logic                 kmay_ca02h,     // rau_admit: a kill may start at this cycle's end (WI-50 (b))
  // CSRs out.
  output logic [1:0]           bu_ca02h,       // BRINGUP: demote off, restore off
  output logic                 cclr_v_ca02h,   // an outside counter (0x40-0x7C) cleared
  output logic [3:0]           cclr_i_ca02h,   // which: word - CNT_LAUNCHES
  output logic                 own_done_ca02h, // the answer: a cycle's pulse
  output logic [WCD-1:0]       own_rdata_ca02h,// its read data, held to the next answer
  output logic                 own_err_ca02h,  // its err, held to the next answer
  output logic                 qsc_ca02h       // the block is quiesced: u_cg's quiesced, u_hdr's idle
);

  localparam logic [NK-1:0] NEED_ALL = {NK{1'b1}};
  localparam logic [NK-1:0] NEED_MC  = ~(NK'(1) << KMIU);

  // ---- Reset (RST-1: two stages; WA re:WI-117 (3a) folds the second
  // stage's three group copies into one kept flop, the chain's own)
  logic rst_cr01h_n;
  (* keep *) logic rstk_cr02h_n;
  always_ff @(posedge rau_core_clk) begin
    rst_cr01h_n  <= rst_n;
    rstk_cr02h_n <= rst_cr01h_n;
  end
  logic rst_r02h;
  assign rst_r02h = !rstk_cr02h_n;
  logic m_rst_r02h;
  assign m_rst_r02h = rst_r02h;
  logic c_rst_r02h;
  assign c_rst_r02h = rst_r02h;

  // ---- Lead captures (1 flop each, ungated, D from the input; WA-33) ----
  logic cfgc_ca01h, stc_ca01h, mdc_ca01h, sendc_ca01h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      cfgc_ca01h  <= 1'b0;
      stc_ca01h   <= 1'b0;
      mdc_ca01h   <= 1'b0;
      sendc_ca01h <= 1'b0;
    end else begin
      cfgc_ca01h  <= cfgv_ca00h;
      stc_ca01h   <= stv_ca00h;
      mdc_ca01h   <= mdv_ca00h;
      sendc_ca01h <= stend_ca00h;
    end
  end
  // own_v's capture: the request lands in this cycle (the header holds
  // own_req from then on; it owns the slot's credit).
  logic csrc_ca01h;
  always_ff @(posedge rau_core_clk) begin
    if (c_rst_r02h) csrc_ca01h <= 1'b0;
    else            csrc_ca01h <= csrv_ca00h;
  end

  // ---- State declarations -----------------------------------------------
  // The start's flops. Kept: each has a kept copy for its output (NGD-7).
  (* keep *) logic          kv_q_ca02h, hk0_q_ca02h;
  (* keep *) logic [2:0]    kind_q_ca02h;
  (* keep *) logic          pf_q_ca02h;
  logic          fl_q_ca02h;
  // The waiting kill (enabled by kv, the wait, and kend's fall).
  (* keep *) logic          wt_q_ca02h, dead_q_ca02h;
  (* keep *) logic [1:0]    rk_q_ca02h;
  (* keep *) logic [WE-1:0] ep_q_ca02h;
  logic          wdge_q_ca02h;
  // kend's output and its own uses (the enable, the quiesced flop's qk) are
  // two copies (NGD-7: the output is required at 3)
  (* keep *) logic kend_q_ca02h, kendo_q_ca02h;
  logic [NG-1:0] fpv_q_ca02h;  // pending host kills whose entries went free (kc's group)
  logic [NK-1:0] ack_q_ca02h;
  logic [15:0]   wd_q_ca02h;
  // Pending host kills.
  (* keep *) logic [NG:0]   ph_q_ca02h;
  logic           phg_ca02h;
  assign phg_ca02h = |ph_q_ca02h[NG-1:0];
  // The mask, this module's copy.
  logic [NW-1:0] mski_q_ca02h;
  // CSRs.
  logic [15:0]   lim_q_ca02h;
  logic          lim0_q_ca02h, lim1_q_ca02h;   // kill_limit == 0, kill_limit <= 1
  logic [15:0]   lm1_q_ca02h;                  // kill_limit - 1
  logic [6:0]    dbg_q_ca02h;
  logic [1:0]    bu_q_ca02h;
  logic [NK+1:0] stk_q_ca02h;                  // sticky: [7:0] acks out, [9:8] origin
  // The request, flopped.
  logic [WCA+WCD:0] rq_q_ca02h;
  logic          rq2_q_ca02h;

  // ---- The request's fields (stage 02: the flopped request) --------------
  logic [WCA-1:0] roff_ca02h;   // the word
  assign roff_ca02h = rq_q_ca02h[WCD + 1 +: WCA];
  logic [WCD-1:0] rdat_ca02h;
  assign rdat_ca02h = rq_q_ca02h[1 +: WCD];
  logic           rwe_ca02h;
  assign rwe_ca02h = rq_q_ca02h[0];
  logic           wr_ca02h;
  assign wr_ca02h = rq2_q_ca02h & rwe_ca02h;
  // Every word is the CSR map's (TI-811, params/csr_map.json through
  // ccv_csr_pkg): RAU's from word 4 (0x10); the common header's words 0-3
  // are ccv_common_csr_hdr's, which hands on only words 4..63 (WI-71).
  localparam logic [WCA-1:0] O_LIM  = ccv_csr_pkg::CSR_RAU_KILL_LIMIT;
  localparam logic [WCA-1:0] O_KST  = ccv_csr_pkg::CSR_RAU_KILL_STATUS;
  localparam logic [WCA-1:0] O_FID  = ccv_csr_pkg::CSR_RAU_FAULT_ID;
  localparam logic [WCA-1:0] O_FCTA = ccv_csr_pkg::CSR_RAU_FAULT_CTAID;
  localparam logic [WCA-1:0] O_DSL  = ccv_csr_pkg::CSR_RAU_DEBUG_SEL;
  localparam logic [WCA-1:0] O_BU   = ccv_csr_pkg::CSR_RAU_BRINGUP;
  localparam logic [WCA-1:0] O_OC0  = ccv_csr_pkg::CSR_RAU_CNT_LAUNCHES;       // ocnt 0
  localparam logic [WCA-1:0] O_KH   = ccv_csr_pkg::CSR_RAU_CNT_KILLS_HOST;
  localparam logic [WCA-1:0] O_KF   = ccv_csr_pkg::CSR_RAU_CNT_KILLS_FAULT;
  localparam logic [WCA-1:0] O_KM   = ccv_csr_pkg::CSR_RAU_CNT_KILLS_MACHINE_CHECK;
  localparam logic [WCA-1:0] O_END = O_KM;   // the window's last word (0x88, word 34)
  logic wlim_ca02h;
  assign wlim_ca02h = wr_ca02h & (roff_ca02h == O_LIM);
  logic wkst_ca02h;
  assign wkst_ca02h = wr_ca02h & (roff_ca02h == O_KST);
  logic wfid_ca02h;
  assign wfid_ca02h = wr_ca02h & (roff_ca02h == O_FID);
  logic wdsl_ca02h;
  assign wdsl_ca02h = wr_ca02h & (roff_ca02h == O_DSL);
  logic wbu_ca02h;
  assign wbu_ca02h = wr_ca02h & (roff_ca02h == O_BU);
  logic wkh_ca02h;
  assign wkh_ca02h = wr_ca02h & (roff_ca02h == O_KH);
  logic wkf_ca02h;
  assign wkf_ca02h = wr_ca02h & (roff_ca02h == O_KF);
  logic wkm_ca02h;
  assign wkm_ca02h = wr_ca02h & (roff_ca02h == O_KM);
  logic wcnt_ca02h;   // the NOC outside counters, from O_OC0
  assign wcnt_ca02h = wr_ca02h & (roff_ca02h >= O_OC0) & (roff_ca02h < WCA'(O_OC0 + NOC));

  // ---- The kill decision, every cycle ------------------------------------
  logic kmc_q_ca02h;
  assign kmc_q_ca02h = kind_q_ca02h[2];
  logic rkmc_ca02h;
  assign rkmc_ca02h = rk_q_ca02h[1];
  logic kill_ca02h;   // the model's killing()
  assign kill_ca02h = kv_q_ca02h | wt_q_ca02h;
  logic [NK-1:0] need_ca02h;
  assign need_ca02h = rkmc_ca02h ? NEED_MC : NEED_ALL;

  // The acks: a level counts only with the current epoch, and only while
  // the kill waits (in kv's cycle the epoch is about to move, and no ack of
  // the new one can exist). Each is latched first; the kill ends on the
  // latch, so the end and the watchdog both read registered state (WI-22
  // (11)), a cycle after the ack's own.
  logic [NK-1:0] cur_ca02h;
  always_comb
    for (int i = 0; i < NK; i++)
      cur_ca02h[i] = kack_ca01h[i] & (kaep_ca01h[i * WE +: WE] == ep_q_ca02h);
  // So kend is never earlier than kv + 3 (WA rev 144, re:WI-65 (9)): kv
  // clears the latch, the wait takes its first acks at kv + 1, the latch
  // shows them at kv + 2 and kend is flopped at kv + 3, a host kill with
  // nothing in flight too, since need is never empty. rau_ctx's two-stage
  // kill-end count relies on it; kend_min_gap holds it. The mutation control
  // CCV_MUT_KEND_EARLY (never defined by a unit, an ngd run or the SV-hosted
  // build) ends on the unlatched ack, which lets kend go at kv + 2.
`ifdef CCV_MUT_KEND_EARLY
  logic [NK-1:0] acks_ca02h;
  assign acks_ca02h = ack_q_ca02h | ({NK{wt_q_ca02h}} & cur_ca02h);
`else
  logic [NK-1:0] acks_ca02h;
  assign acks_ca02h = ack_q_ca02h;
`endif
  logic allin_ca02h;
  assign allin_ca02h = wt_q_ca02h & !kv_q_ca02h & ((acks_ca02h & need_ca02h) == need_ca02h);

  // The watchdog fires at kill_valid's cycle with kill_limit 0, or once the
  // count reaches kill_limit, an ack still out; never for a machine check.
  logic fire_en_ca02h;
  assign fire_en_ca02h = (kv_q_ca02h & lim0_q_ca02h & !kmc_q_ca02h) |
                       (wt_q_ca02h & !kv_q_ca02h & !rkmc_ca02h & wdge_q_ca02h);
  logic fire_ca02h;
  assign fire_ca02h = fire_en_ca02h & !allin_ca02h;

  // Machine-check requests, by origin: CRU's all-ones kill (1), the
  // watchdog (2), PCA's ue (3); the first in the model's order wins, and one
  // while dead, or while a machine check runs, is ignored.
  logic mcc_ca01h;
  assign mcc_ca01h = cfgc_ca01h & kreq_ca01h & (kgrid_ca01h == {WT{1'b1}});
  logic mcu_ca01h;
  assign mcu_ca01h = mdc_ca01h & ue_ca01h;
  logic mcrun_ca02h;
  assign mcrun_ca02h = (kv_q_ca02h & kmc_q_ca02h) | (wt_q_ca02h & rkmc_ca02h);
  logic mcr_ca02h;
  assign mcr_ca02h = (mcc_ca01h | mcu_ca01h | fire_ca02h) & !dead_q_ca02h & !mcrun_ca02h;
  logic [1:0] mco_ca01h;
  assign mco_ca01h = mcc_ca01h ? 2'b01 : mcu_ca01h ? 2'b11 : 2'b10;

  // Host kills: the grid entries a request names now (live, not yet taken
  // by a kill, and not among the grids a kill takes this cycle), and the
  // staged grid.
  logic hreq_ca02h;
  assign hreq_ca02h = cfgc_ca01h & kreq_ca01h & (kgrid_ca01h != {WT{1'b1}}) & !dead_q_ca02h;
  logic taken_all_ca02h;   // a fault or machine check took every grid
  assign taken_all_ca02h = kv_q_ca02h & (kind_q_ca02h != 3'b000);
  logic [NG-1:0] hm_ca02h;
  always_comb
    for (int e = 0; e < NG; e++)
      hm_ca02h[e] = hreq_ca02h & glive_ca01h[e] & !gkset_ca01h[e] & !taken_all_ca02h &
                    !((kv_q_ca02h | hk0_q_ca02h) & ph_q_ca02h[e]) &
                    (gtag_ca01h[e * WT +: WT] == kgrid_ca01h);
  logic hs_ca02h;
  assign hs_ca02h = hreq_ca02h & sgv_ca01h & (sgtag_ca01h == kgrid_ca01h);
  // The grid set a host kill starting now takes: the pending bits not taken
  // by the kill of the cycle before, and the match.
  logic cons_ca02h;
  assign cons_ca02h = kv_q_ca02h | hk0_q_ca02h;
  // A pending bit counts only while its entry is live: a done or killed that
  // frees the entry drops it (WA, Q-a of re:WI-48). Here at once; in the
  // register a cycle after kc's group captures the free (fpv_q), well before
  // the entry's next grid's last beat makes it live again (9 beats on). A
  // bit pending past a kill's end is live there (the start in that cycle
  // takes every bit) or already captured, since kc's group runs to kend.
  logic [NG-1:0] pkm_ca02h;
  assign pkm_ca02h = glive_ca01h & {NG{!cons_ca02h}};
  logic [NG-1:0] phe_ca02h;
  assign phe_ca02h = (ph_q_ca02h[NG-1:0] & pkm_ca02h) | hm_ca02h;
  // Its first cycle (t to t + 1): the 8-bit slot mask, each LIVE slot's
  // bit, registered; no LIVE slot, no broadcast. The broadcast's test reads
  // each entry's LIVE-slot bit, off the grid set's path.
  logic [NS-1:0] hsl_ca02h;
  logic [NG-1:0] egl_ca01h;
  always_comb begin
    for (int s = 0; s < NS; s++)
      hsl_ca02h[s] = slive_ca01h[s] & phe_ca02h[sgrid_ca01h[s * WGE +: WGE]];
    for (int e = 0; e < NG; e++) begin
      egl_ca01h[e] = 1'b0;
      for (int s = 0; s < NS; s++)
        egl_ca01h[e] |= slive_ca01h[s] & (sgrid_ca01h[s * WGE +: WGE] == WGE'(e));
    end
  end
  logic bc_ca02h;
  assign bc_ca02h = |(phe_ca02h & egl_ca01h);
  logic [NS-1:0] slm_q_ca02h;
  logic slm_en_ca02h;   // a host kill can start only then
  assign slm_en_ca02h = cfgc_ca01h | phg_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (slm_en_ca02h) slm_q_ca02h <= hsl_ca02h;
  end

  // The mask kv's edge writes (t + 1 to t + 2), from kind_q and the slot
  // mask: each context takes its slot's bit by an 8:1 select on cta_slot.
  logic [NW-1:0] mskd_ca02h;
  always_comb
    for (int w = 0; w < NW; w++)
      mskd_ca02h[w] = kmc_q_ca02h | (clive_ca01h[w] &
                      ((kind_q_ca02h == 3'b001) | slm_q_ca02h[cslot_ca01h[w * WSL +: WSL]]));
  // In a kill's mask this cycle: kv's cycle reads the mask being formed,
  // the wait the internal mask copy (indexed first, so no mux shares D).
  logic inm_ca02h;
  assign inm_ca02h = (kv_q_ca02h & mskd_ca02h[stw_ca01h]) |
                   (!kv_q_ca02h & wt_q_ca02h & mski_q_ca02h[stw_ca01h]);

  // A fault: dropped while dead, for a context in the running kill's mask,
  // or beside a machine check registered in the same cycle (WA, V4).
  // The mask test only decides whether the fault is kept: a fault starts
  // only with no kill running, when no context is in a mask, so the start
  // reads the fault without it.
  logic fb_ca02h;
  assign fb_ca02h = stc_ca01h & ft_ca01h & !dead_q_ca02h & !mcr_ca02h;
  logic fault_ca02h;
  assign fault_ca02h = fb_ca02h & !inm_ca02h;

  // Start: a machine check preempts; anything else waits for no kill.
  logic can_ca02h;
  assign can_ca02h = !dead_q_ca02h & !kill_ca02h;
  logic fst_ca02h;
  assign fst_ca02h = !mcr_ca02h & can_ca02h & (pf_q_ca02h | fb_ca02h);
  logic hst_ca02h;
  assign hst_ca02h = !mcr_ca02h & can_ca02h & !(pf_q_ca02h | fb_ca02h) & (|phe_ca02h);
  logic kvd_ca02h;
  assign kvd_ca02h = mcr_ca02h | fst_ca02h | (hst_ca02h & bc_ca02h);
  logic hk0d_ca02h;
  assign hk0d_ca02h = hst_ca02h & !bc_ca02h;
  logic [2:0] kndd_ca02h;
  assign kndd_ca02h = mcr_ca02h ? {1'b1, mco_ca01h} : 3'(fst_ca02h);

  // The start's flops change only when a start is possible (a request's
  // capture, a pending kill or fault, a running kill's watchdog) or to fall
  // back; each output's flop is a kept copy of the one the decisions read
  // (NGD-7).
  logic st_en_ca02h;
  assign st_en_ca02h = cfgc_ca01h | stc_ca01h | mdc_ca01h | pf_q_ca02h | phg_ca02h |
                     kv_q_ca02h | hk0_q_ca02h | wt_q_ca02h | fl_q_ca02h;
  (* keep *) logic       kvo_q_ca02h, hk0o_q_ca02h, pfo_q_ca02h;
  logic pfd_ca02h;
  assign pfd_ca02h = (pf_q_ca02h | fault_ca02h) & !fst_ca02h & !mcr_ca02h;
  (* keep *) logic [2:0] kindo_q_ca02h;
  // pf_q's own gate (WA re:WI-117 (3a)): it moves only at a status capture
  // (a fault sets it) or while it is set (a start or a machine check clears it)
  logic pf_en_ca02h;
  assign pf_en_ca02h = stc_ca01h | pf_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) pf_q_ca02h <= 1'b0;
    else if (pf_en_ca02h) pf_q_ca02h <= pfd_ca02h;
  end
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      kv_q_ca02h    <= 1'b0;
      kvo_q_ca02h   <= 1'b0;
      hk0_q_ca02h   <= 1'b0;
      hk0o_q_ca02h  <= 1'b0;
      fl_q_ca02h    <= 1'b0;
      pfo_q_ca02h   <= 1'b0;
      kind_q_ca02h  <= '0;
      kindo_q_ca02h <= '0;
    end else if (st_en_ca02h) begin
      kv_q_ca02h    <= kvd_ca02h;
      kvo_q_ca02h   <= kvd_ca02h;
      hk0_q_ca02h   <= hk0d_ca02h;
      hk0o_q_ca02h  <= hk0d_ca02h;
      fl_q_ca02h    <= fault_ca02h;
      pfo_q_ca02h   <= pfd_ca02h;
      kind_q_ca02h  <= kndd_ca02h;
      kindo_q_ca02h <= kndd_ca02h;
    end
  end

  // ---- Pending host kills ------------------------------------------------
  // Set by a request, taken by the next kill (every start takes the grid
  // bits; a machine check the staged one too), and the staged grid's bit
  // cleared at its last beat.
  // fpv_q (a free captured while a kill runs) also enables it.
  logic ph_en_ca02h;
  assign ph_en_ca02h = cfgc_ca01h | (cons_ca02h & phg_ca02h) | (|fpv_q_ca02h) |
                     (ph_q_ca02h[NG] & (sendc_ca01h | (kv_q_ca02h & kmc_q_ca02h)));
  logic stclr_ca02h;
  assign stclr_ca02h = sendc_ca01h | (kv_q_ca02h & kmc_q_ca02h);
  logic [NG:0] phd_ca02h;
  assign phd_ca02h = {(ph_q_ca02h[NG] & !stclr_ca02h) | hs_ca02h,
                           (ph_q_ca02h[NG-1:0] & ~fpv_q_ca02h & {NG{!cons_ca02h}}) | hm_ca02h};
  (* keep *) logic [NG:0] pho_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      ph_q_ca02h  <= '0;
      pho_q_ca02h <= '0;
    end else if (ph_en_ca02h) begin
      ph_q_ca02h  <= phd_ca02h;
      pho_q_ca02h <= phd_ca02h;
    end
  end
  // kmay (WI-50 (b)): the starts rau_admit does not see in its own captures
  // (cfg kill_req, status fault_taken, mig_done ue) are a pending fault and a
  // pending host kill, so a kill may start at this cycle's end only with pf_q
  // or a grid's ph_q bit set; the watchdog fires only while a kill runs, which
  // rau_admit aborts on already. A superset: it holds through a kill and in
  // hk0's cycle (ph_q is the kill's grids then), when rau_admit aborts anyway
  // or a search loses a cycle. One ungated kept flop from both groups' D.
  (* keep *) logic kmay_q_ca02h;
  logic kmayd_ca02h;
`ifdef CCV_MUT_KMAY_NOPH   // control: the pending host kill left out
  assign kmayd_ca02h = pf_en_ca02h ? pfd_ca02h : pf_q_ca02h;
`else
  assign kmayd_ca02h = (pf_en_ca02h ? pfd_ca02h : pf_q_ca02h) |
                       (|(ph_en_ca02h ? phd_ca02h[NG-1:0] : ph_q_ca02h[NG-1:0]));
`endif
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) kmay_q_ca02h <= 1'b0;
    else          kmay_q_ca02h <= kmayd_ca02h;
  end

  // ---- The waiting kill --------------------------------------------------
  // The watchdog's compare reads kill_limit - 1, kept beside kill_limit, so
  // the next count's compare is the present count's: count + 1 >= limit.
  logic kc_en_ca02h;
  assign kc_en_ca02h = kv_q_ca02h | wt_q_ca02h | kend_q_ca02h;
  logic [15:0] wdn_ca02h;
  assign wdn_ca02h = kv_q_ca02h ? 16'h0001 : wd_q_ca02h + 16'(wd_q_ca02h != 16'hFFFF);
  logic wdged_ca02h;
  assign wdged_ca02h = (kv_q_ca02h & lim1_q_ca02h) |
                     (!kv_q_ca02h & (lim0_q_ca02h | (wd_q_ca02h >= lm1_q_ca02h)));
  logic wtd_ca02h;
  assign wtd_ca02h = kv_q_ca02h | (wt_q_ca02h & !allin_ca02h);
  logic deadd_ca02h;
  assign deadd_ca02h = dead_q_ca02h | (allin_ca02h & rkmc_ca02h);
  logic [1:0] rkd_ca02h;
  assign rkd_ca02h = ({2{kv_q_ca02h}} & {kmc_q_ca02h, !kmc_q_ca02h & kind_q_ca02h[0]}) |
                         ({2{!kv_q_ca02h}} & rk_q_ca02h);
  logic [WE-1:0] epd_ca02h;
  assign epd_ca02h = ep_q_ca02h + WE'(kv_q_ca02h);
  (* keep *) logic          wto_q_ca02h, deado_q_ca02h;
  (* keep *) logic [1:0]    rko_q_ca02h;
  (* keep *) logic [WE-1:0] epo_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      wt_q_ca02h    <= 1'b0;
      wto_q_ca02h   <= 1'b0;
      kend_q_ca02h  <= 1'b0;
      kendo_q_ca02h <= 1'b0;
      dead_q_ca02h  <= 1'b0;
      deado_q_ca02h <= 1'b0;
      rk_q_ca02h    <= '0;
      rko_q_ca02h   <= '0;
      ep_q_ca02h    <= '0;
      epo_q_ca02h   <= '0;
      ack_q_ca02h   <= '0;
      wd_q_ca02h    <= '0;
      fpv_q_ca02h   <= '0;
      wdge_q_ca02h  <= 1'b0;
    end else if (kc_en_ca02h) begin
      wd_q_ca02h    <= wdn_ca02h;
      wdge_q_ca02h  <= wdged_ca02h;
      fpv_q_ca02h   <= ph_q_ca02h[NG-1:0] & ~glive_ca01h;
      wt_q_ca02h    <= wtd_ca02h;
      wto_q_ca02h   <= wtd_ca02h;
      kend_q_ca02h  <= allin_ca02h;
      kendo_q_ca02h <= allin_ca02h;
      dead_q_ca02h  <= deadd_ca02h;
      deado_q_ca02h <= deadd_ca02h;
      rk_q_ca02h    <= rkd_ca02h;
      rko_q_ca02h   <= rkd_ca02h;
      ep_q_ca02h    <= epd_ca02h;
      epo_q_ca02h   <= epd_ca02h;
      ack_q_ca02h   <= {NK{!kv_q_ca02h}} & (ack_q_ca02h | ({NK{wt_q_ca02h}} & cur_ca02h));
    end
  end

  // ---- The mask and its copies (from t + 2, held to the next kill) -------
  // NMC copies for the outputs and one, the last, for this module's own test.
  (* keep *) logic [NW-1:0] msk_q_ca02h [NMC + 1];
  logic msk_en_ca02h;
  assign msk_en_ca02h = kv_q_ca02h;
  assign mski_q_ca02h = msk_q_ca02h[NMC];
  for (genvar c = 0; c <= NMC; c++) begin : g_msk
    always_ff @(posedge rau_core_clk) begin
      if (m_rst_r02h) msk_q_ca02h[c] <= '0;
      else if (msk_en_ca02h) msk_q_ca02h[c] <= mskd_ca02h;
    end
  end
  assign kmask_ca02h   = msk_q_ca02h[0];
  assign kmask_c_ca02h = msk_q_ca02h[NMC > 1 ? 1 : 0];
  assign kmask_s_ca02h = msk_q_ca02h[NMC > 2 ? 2 : 0];

  // ---- Sticky kill status (KILL_STATUS, 0x14) -----------------------------------------
  // The watchdog writes the acks still out and its origin; a machine check
  // from CRU or PCA writes its origin and clears the acks (it names none);
  // a write of ones clears.
  logic mco_kv_ca02h;
  assign mco_kv_ca02h = kv_q_ca02h & kmc_q_ca02h & (kind_q_ca02h[1:0] != 2'b10);
  logic stk_en_ca02h;
  assign stk_en_ca02h = fire_en_ca02h | mco_kv_ca02h | (wkst_ca02h & (|stk_q_ca02h));
  logic [NK-1:0] out_ca02h;
  assign out_ca02h = kv_q_ca02h ? NEED_ALL : (need_ca02h & ~ack_q_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (c_rst_r02h) stk_q_ca02h <= '0;
    else if (stk_en_ca02h)
      stk_q_ca02h <= ({(NK+2){fire_ca02h}} & {2'b10, out_ca02h}) |
                     ({(NK+2){!fire_ca02h & mco_kv_ca02h}} & {kind_q_ca02h[1:0], NK'(0)}) |
                     ({(NK+2){!fire_ca02h & !mco_kv_ca02h}} & stk_q_ca02h &
                      ~({(NK+2){wkst_ca02h}} & rdat_ca02h[NK+1:0]));
  end

  // ---- The request, flopped; RW CSRs -------------------------------------
  logic rq_en_ca01h;
  assign rq_en_ca01h = csrc_ca01h;
  always_ff @(posedge rau_core_clk) begin
    if (rq_en_ca01h) rq_q_ca02h <= csrq_ca01h;
  end
  always_ff @(posedge rau_core_clk) begin
    if (c_rst_r02h) rq2_q_ca02h <= 1'b0;
    else rq2_q_ca02h <= csrc_ca01h;
  end
  logic rw_en_ca02h;
  assign rw_en_ca02h = wlim_ca02h | wdsl_ca02h | wbu_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (c_rst_r02h) begin
      lim_q_ca02h  <= 16'(KILL_LIMIT);
      lim0_q_ca02h <= KILL_LIMIT == 0;
      lim1_q_ca02h <= KILL_LIMIT <= 1;
      lm1_q_ca02h  <= 16'(KILL_LIMIT - 1);
      dbg_q_ca02h  <= '0;
      bu_q_ca02h   <= '0;
    end else if (rw_en_ca02h) begin
      lim_q_ca02h  <= ({16{wlim_ca02h}} & rdat_ca02h[15:0]) | ({16{!wlim_ca02h}} & lim_q_ca02h);
      lim0_q_ca02h <= (wlim_ca02h & (rdat_ca02h[15:0] == '0)) | (!wlim_ca02h & lim0_q_ca02h);
      lim1_q_ca02h <= (wlim_ca02h & (rdat_ca02h[15:1] == '0)) | (!wlim_ca02h & lim1_q_ca02h);
      lm1_q_ca02h  <= ({16{wlim_ca02h}} & (rdat_ca02h[15:0] - 16'd1)) | ({16{!wlim_ca02h}} & lm1_q_ca02h);
      dbg_q_ca02h  <= ({7{wdsl_ca02h}} & rdat_ca02h[6:0]) | ({7{!wdsl_ca02h}} & dbg_q_ca02h);
      bu_q_ca02h   <= ({2{wbu_ca02h}} & rdat_ca02h[1:0]) | ({2{!wbu_ca02h}} & bu_q_ca02h);
    end
  end
  assign bu_ca02h   = bu_q_ca02h;

  // ---- Fault identity (FAULT_ID 0x18, FAULT_CTAID 0x1C) ---------------------------------------
  // Two stages. At fl (the fault registered the cycle before), while valid
  // is 0: valid, the warp, its warp_in_cta and its CTA slot, by the
  // registered status warp. A cycle on (f2): the slot's ctaid and its
  // grid's tag. The CSR shows valid once both are in (fvis), from t + 3.
  // Any write to FAULT_ID clears valid, and a latch in the same cycle wins.
  logic            fv_q_ca02h, f2_q_ca02h;
  logic [WT-1:0]   ftag_q_ca02h;
  logic [WCT-1:0]  fcta_q_ca02h;
  logic [4:0]      fwic_q_ca02h;
  logic [WW-1:0]   fwp_q_ca02h;
  logic [WSL-1:0]  fsl_q_ca02h;
  logic flat_ca02h;
  assign flat_ca02h = fl_q_ca02h & !fv_q_ca02h;
  logic fid_en_ca02h;
  assign fid_en_ca02h = flat_ca02h | (wfid_ca02h & fv_q_ca02h) | f2_q_ca02h;
  logic fvis_ca02h;
  assign fvis_ca02h = fv_q_ca02h & !f2_q_ca02h;
  // Indexed selects (a balanced mux, not a priority chain).
  logic [WSL-1:0] fsl_ca01h;
  assign fsl_ca01h = cslot_ca01h[fw_ca01h * WSL +: WSL];
  logic [4:0]     fwc_ca01h;
  assign fwc_ca01h = cwic_ca01h[fw_ca01h * 5 +: 5];
  logic [WGE-1:0] fge_ca02h;
  assign fge_ca02h = sgrid_ca01h[fsl_q_ca02h * WGE +: WGE];
  logic [WCT-1:0] fct_ca02h;
  assign fct_ca02h = sctaid_ca01h[fsl_q_ca02h * WCT +: WCT];
  logic [WT-1:0]  ftg_ca02h;
  assign ftg_ca02h = gtag_ca01h[fge_ca02h * WT +: WT];
  always_ff @(posedge rau_core_clk) begin
    if (c_rst_r02h) begin
      fv_q_ca02h <= 1'b0;
      f2_q_ca02h <= 1'b0;
    end else if (fid_en_ca02h) begin
      fv_q_ca02h <= flat_ca02h | (fv_q_ca02h & !wfid_ca02h);
      f2_q_ca02h <= flat_ca02h;
    end
  end
  // The fields share valid's gate (not reset: read only under valid).
  always_ff @(posedge rau_core_clk) begin
    if (fid_en_ca02h) begin
      fwic_q_ca02h <= ({5{flat_ca02h}} & fwc_ca01h) | ({5{!flat_ca02h}} & fwic_q_ca02h);
      fwp_q_ca02h  <= ({WW{flat_ca02h}} & fw_ca01h) | ({WW{!flat_ca02h}} & fwp_q_ca02h);
      fsl_q_ca02h  <= ({WSL{flat_ca02h}} & fsl_ca01h) | ({WSL{!flat_ca02h}} & fsl_q_ca02h);
      ftag_q_ca02h <= ({WT{f2_q_ca02h}} & ftg_ca02h) | ({WT{!f2_q_ca02h}} & ftag_q_ca02h);
      fcta_q_ca02h <= ({WCT{f2_q_ca02h}} & fct_ca02h) | ({WCT{!f2_q_ca02h}} & fcta_q_ca02h);
    end
  end

  // ---- Kill counters (0x80 host, 0x84 fault, 0x88 machine check) ---------
  // 32-bit, saturating; a clear and an event in one cycle leave 1.
  logic [31:0] cnt_q_ca02h [3];
  logic [2:0]  cinc_ca02h, cclr_ca02h;
  assign cinc_ca02h = {kv_q_ca02h & kmc_q_ca02h,
                       kv_q_ca02h & (kind_q_ca02h == 3'b001),
                       (kv_q_ca02h | hk0_q_ca02h) & (kind_q_ca02h == 3'b000)};
  assign cclr_ca02h = {wkm_ca02h, wkf_ca02h, wkh_ca02h};
  for (genvar i = 0; i < 3; i++) begin : g_cnt
    logic cnt_en_ca02h;
    assign cnt_en_ca02h = cinc_ca02h[i] | (cclr_ca02h[i] & (|cnt_q_ca02h[i]));
    always_ff @(posedge rau_core_clk) begin
      if (c_rst_r02h) cnt_q_ca02h[i] <= '0;
      else if (cnt_en_ca02h)
        cnt_q_ca02h[i] <= ({32{cclr_ca02h[i]}} & 32'(cinc_ca02h[i])) |
                          ({32{!cclr_ca02h[i]}} & ((&cnt_q_ca02h[i]) ? cnt_q_ca02h[i] : cnt_q_ca02h[i] + 32'd1));
    end
  end

  // ---- The responder: read data, done, and the outside counters' clears --
  // An outside counter is read where the request lands, by its word
  // decoded from the payload (an AND-OR, so the counters go almost straight
  // into a flop), and answered with the rest a cycle later.
  logic [WCA-1:0] qoff_ca01h;   // the word
  assign qoff_ca01h = csrq_ca01h[WCD + 1 +: WCA];
  logic [31:0] ocs_ca01h;
  always_comb begin
    ocs_ca01h = '0;
    for (int i = 0; i < NOC; i++)
      ocs_ca01h |= {32{qoff_ca01h == WCA'(O_OC0 + i)}} & ocnt_ca01h[i * 32 +: 32];
  end
  logic [31:0] oc_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rq_en_ca01h) oc_q_ca02h <= ocs_ca01h;
  end
  logic [WCD-1:0] rd_ca02h;
  always_comb begin
    rd_ca02h = '0;
    unique case (roff_ca02h)
      O_LIM:  rd_ca02h = WCD'(lim_q_ca02h);
      O_KST:  rd_ca02h = WCD'(stk_q_ca02h);
      O_FID:  rd_ca02h = fvis_ca02h ? WCD'({1'b1, fwp_q_ca02h, fwic_q_ca02h, ftag_q_ca02h}) : '0;
      O_FCTA: rd_ca02h = fvis_ca02h ? WCD'(fcta_q_ca02h) : '0;
      O_DSL:  rd_ca02h = WCD'(dbg_q_ca02h);
      O_BU:   rd_ca02h = WCD'(bu_q_ca02h);
      O_KH:   rd_ca02h = cnt_q_ca02h[0];
      O_KF:   rd_ca02h = cnt_q_ca02h[1];
      O_KM:   rd_ca02h = cnt_q_ca02h[2];
      default: rd_ca02h = oc_q_ca02h;   // 0 unless an outside counter's word
    endcase
  end
  // err: a write to no writable word, or any access past the window's end.
  logic wok_ca02h;   // the write names a writable word
  assign wok_ca02h = wlim_ca02h | wkst_ca02h | wdsl_ca02h | wbu_ca02h | wcnt_ca02h
                   | wkh_ca02h | wkf_ca02h | wkm_ca02h;
  logic erc_ca02h;
  assign erc_ca02h = (wr_ca02h & !wok_ca02h) | (roff_ca02h > O_END);
  logic [WCD:0] rsp_q_ca02h;
  logic         err_q_ca02h;
  logic         ccv_q_ca02h;
  logic [3:0]   cci_q_ca02h;
  logic rsp_en_ca02h;
  assign rsp_en_ca02h = rq2_q_ca02h | rsp_q_ca02h[0];
  always_ff @(posedge rau_core_clk) begin
    if (c_rst_r02h) begin
      rsp_q_ca02h <= '0;
      err_q_ca02h <= 1'b0;
      ccv_q_ca02h <= 1'b0;
      cci_q_ca02h <= '0;
    end else if (rsp_en_ca02h) begin
      rsp_q_ca02h <= {({WCD{rq2_q_ca02h}} & rd_ca02h) | ({WCD{!rq2_q_ca02h}} & rsp_q_ca02h[WCD:1]), rq2_q_ca02h};
`ifdef CCV_MUT_OWN_ERR_PULSE   // control: err for the answer's cycle only, not held to the next
      err_q_ca02h <= rq2_q_ca02h & erc_ca02h;
`else
      err_q_ca02h <= (rq2_q_ca02h & erc_ca02h) | (!rq2_q_ca02h & err_q_ca02h);
`endif
      ccv_q_ca02h <= rq2_q_ca02h & wcnt_ca02h;
      cci_q_ca02h <= ({4{rq2_q_ca02h}} & 4'(roff_ca02h - O_OC0)) | ({4{!rq2_q_ca02h}} & cci_q_ca02h);
    end
  end
  // The answer to the header (own_done, own_rdata, own_err): done a pulse,
  // the data and err held from it to the next (ccv_common_csr_hdr's OWN WORDS).
  assign own_done_ca02h  = rsp_q_ca02h[0];
  assign own_rdata_ca02h = rsp_q_ca02h[WCD:1];
`ifdef CCV_MUT_CSR_NO_ERR
  assign own_err_ca02h   = 1'b0;
`else
  assign own_err_ca02h   = err_q_ca02h;
`endif
  assign cclr_v_ca02h  = ccv_q_ca02h;
  assign cclr_i_ca02h  = cci_q_ca02h;

  // ---- Quiesced (WA rev 244, re:WI-111; WA re:WI-114) -----------------
  // busy is the OR of the terms; qsc_q needs it low two cycles running (the
  // hold, busy_q). The leads are inputs: a capture in cycle T clears qsc
  // from T + 1, as ccv_common_clk requires; the worst lag from a capture to
  // the level of the sibling that takes it is 1 (rau_tb fails past it), so
  // the hold covers it without a stretch. WA re:WI-114 removed three terms
  // whose mutants survived: own (csr_valid's wake covers the own word's
  // pipeline), the lead stretch, and the reset term (qsc_q's reset value no
  // longer holds it low past reset: CG_CTRL's hysteresis, CCV_CG_HYST_QUIESCE
  // > 3 by WA-41's require, keeps the gate open through those cycles).
  logic qld_ca00h, qk_ca02h, qib_ca01h, qab_ca01h, qcb_ca01h, qbusy_ca02h;
`ifdef CCV_MUT_QSC_NO_LEAD
  assign qld_ca00h = 1'b0;
`else
  assign qld_ca00h = |qlead_ca00h;
`endif
`ifdef CCV_MUT_QSC_NO_K
  assign qk_ca02h = 1'b0;
`else
  // a kill running, starting, pending, waiting its acks or ending
  assign qk_ca02h = kv_q_ca02h | hk0_q_ca02h | pf_q_ca02h | fl_q_ca02h | wt_q_ca02h |
                    kend_q_ca02h | (|ph_q_ca02h) | (|fpv_q_ca02h);
`endif
`ifdef CCV_MUT_QSC_NO_I
  assign qib_ca01h = 1'b0;
`else
  assign qib_ca01h = qi_ca01h;
`endif
`ifdef CCV_MUT_QSC_NO_A
  assign qab_ca01h = 1'b0;
`else
  assign qab_ca01h = qa_ca01h;
`endif
  assign qcb_ca01h = qc_ca01h;   // NO_C and NO_CR sit in the siblings
  logic qbusy_q_ca02h;
  assign qbusy_ca02h = qld_ca00h | qk_ca02h | qib_ca01h | qab_ca01h | qcb_ca01h;
  (* keep *) logic qsc_q_ca02h;
  logic qscd_ca02h;
`ifdef CCV_MUT_QSC_NO_HOLD
  assign qscd_ca02h = !qbusy_ca02h;
`else
  assign qscd_ca02h = !qbusy_ca02h & !qbusy_q_ca02h;
`endif
`ifdef CCV_MUT_QSC_ONE   // control c1: always quiesced
  localparam logic QSC_C = 1'b1;
`else
  localparam logic QSC_C = 1'b0;
`endif
`ifdef CCV_MUT_QSC_ZERO   // control c2: never quiesced (passes; costs only power)
  localparam logic QSC_Z = 1'b1;
`else
  localparam logic QSC_Z = 1'b0;
`endif
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      qbusy_q_ca02h <= 1'b0;
      qsc_q_ca02h   <= 1'b1;
    end else begin
      qbusy_q_ca02h <= qbusy_ca02h;
      qsc_q_ca02h   <= !QSC_Z & (qscd_ca02h | QSC_C);
    end
  end
  assign qsc_ca02h = qsc_q_ca02h;
  // quiesced only after two cycles with every term low (WA rev 244 (2a)),
  // from the second cycle after reset (its reset value is 1)
`ifndef CCV_MUT_QSC_ONE
`ifndef CCV_MUT_QSC_NO_HOLD
  `CCV_ASSERT_T(qsc_two_idle, !(qsc_q_ca02h && !`CCV_PAST(rst_r02h) &&
                               (`CCV_PAST(qbusy_ca02h) || `CCV_PAST(`CCV_PAST(qbusy_ca02h)))))
`endif
`endif

  // ---- Outputs -----------------------------------------------------------
  assign kv_ca02h    = kvo_q_ca02h;
  assign kep_ca02h   = epo_q_ca02h;
  assign kkind_ca02h = kindo_q_ca02h;
  assign hk0_ca02h   = hk0o_q_ca02h;
  assign kph_ca02h   = pho_q_ca02h;
  assign kwait_ca02h = wto_q_ca02h;
  assign krk_ca02h   = rko_q_ca02h;
  assign kend_ca02h  = kendo_q_ca02h;
  assign dead_ca02h  = deado_q_ca02h;
  assign kpf_ca02h   = pfo_q_ca02h;
  assign kmay_ca02h  = kmay_q_ca02h;
  `CCV_ASSERT(kmay_covers, !(kvd_ca02h && !(cfgc_ca01h & kreq_ca01h) && !(stc_ca01h & ft_ca01h) && !(mdc_ca01h & ue_ca01h) && !kill_ca02h && !kmay_q_ca02h))

  // ---- Contracts ---------------------------------------------------------
  // A kill other than a machine check starts only with no kill running
  // (bounds b and c: kill_valid twice running only for a machine check).
  `CCV_ASSERT(kill_start_idle, !(kvd_ca02h && !mcr_ca02h && kill_ca02h))
  // A current-epoch ack never falls before its kill ends (WI-10 (9)).
  `CCV_ASSERT(kill_ack_held, !(wt_q_ca02h && !kv_q_ca02h && !allin_ca02h && |(ack_q_ca02h & ~cur_ca02h)))
  // kend no earlier than kv + 3 (WA rev 144, re:WI-65 (9)): no kv in either
  // of the two cycles before kend's.
  `CCV_ASSERT_T(kend_min_gap, !(kend_q_ca02h && (`CCV_PAST(kv_q_ca02h) || `CCV_PAST(`CCV_PAST(kv_q_ca02h)))))
  // The staged grid's last beat comes a cycle after rau_intake last showed
  // the staging (its sgv falls at the edge stend rises): the hazard of the
  // parent's back edge u_kill.stend_ca00h (ccv_rau.feedback.json; WA rev 245).
  `CCV_ASSERT_T(kill_stend_staged, !(stend_ca00h && !`CCV_PAST(sgv_ca01h)))
  // Nothing starts once dead (bound m).
  `CCV_ASSERT(kill_dead_quiet, !(dead_q_ca02h && (kvd_ca02h || hk0d_ca02h)))
  // The fault identity is written at most once while valid (bound l).
  `CCV_ASSERT(fault_id_sticky, !(flat_ca02h && fv_q_ca02h))
  // A machine check latches no fault identity.
  `CCV_ASSERT(fault_not_beside_mc, !(fault_ca02h && mcr_ca02h))

endmodule
`undef CCV_CLK
`undef CCV_RST
