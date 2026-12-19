//===-- pca_eng.sv - PCA's engine: rows, places, reads, sends, the kill ------===//
//
// Spec: docs/design-snapshots/pca-spec.md (live: CCV per-block architecture
//       specs, PCA tab); docs/pca-rtl-partition.md, pca_eng (option A, WA rev
//       149, and WA's rulings R1 to R10, Q2, Q9).
// Model: sim/pca/pca_core.cpp, under Config::rx (R1's receive stage, PI's
//       proposal to WA): writeRow(), takeCmd()'s direction 0.
//
// Built a step at a time, each into its bench in lock-step with the model
// (docs/pca-rtl-partition.md, section 6). Steps 1 and 2 are here.
// Step 1, the demotion's write side:
//   - the receive buffer: CCV_CREDIT_DEPTH slots, a FIFO, each holding a
//     row of ccv_rcu_pca_mig SECDED-encoded as it lands (R1: 8 slices of
//     (137,128)), its warp, its row, its place and whether the place is
//     known (placed);
//   - the direction-0 places: a valid and a place per warp, written from
//     the command's capture the cycle after it lands (the context map's
//     direction-0 half; step 4 adds the rest);
//   - Q2 (WA rev 149): a row that lands before its command, or with it, is
//     written from the command's flopped place a cycle after the command
//     lands. A per-slot flop marks, as the command lands, the slots of its
//     warp not yet placed, so the decision then reads flops only;
//   - the write decision: the head slot, placed, its bank not accessed the
//     cycle before, is written to its bank's 8 instances (ce, we, its
//     address, wdata its encoded slices) and leaves the buffer;
//   - ccv_rcu_pca_mig's credit: released at the write, out of cr_dst's
//     credit flop the cycle after (FLOPPED 0, PULSE 0).
//   - ccv_rau_pca_mig's credit: every command is taken the cycle it
//     lands (eng_q_room), so its credit is cr_dst's pulse, a flop of the
//     lead valid (PULSE 1; channel.h CreditAt::Landing). That flop is
//     also the command's lead capture, cl.
// Step 2, the restore's read side, with the decode inside (option A):
//   - the restore queue: CCV_PCA_RESTORE_QUEUE + 1 entries in landing
//     order, entry 0 the reader, each a warp and a place (R5: the reader
//     starts the cycle after its command lands at the earliest);
//   - the read decision, from flops, in the model's readRow order: no read
//     once a ue is known; row 0 only with a ccv_pca_fet_mig credit and no
//     divergence state waiting (B3); B1, read ahead 2 against the credits;
//     the bank not accessed the cycle before; R9, which holds the bank for
//     a receive head that has waited 5 cycles. The write yields to the read
//     otherwise;
//   - the pipe, s+1 to s+4: the read's bank word flopped at s+2's end
//     (w3) and moved with its read (w4), the syndrome flopped at s+3, the
//     fix at s+4; a ue at s+4 drops every read
//     in flight (F4) and empties the skid;
//   - the skid, two rows: the s+4 row not sent waits, and credits go to its
//     head first (B2);
//   - ccv_pca_rcu_mig: COMB, decided a cycle ahead, the sending end this
//     module's own (cr_nxt, spending last cycle's send, and a COMB
//     decision, as cr_src's FLOPPED 0 is), its valid and data this
//     module's registers;
//   - ccv_pca_fet_mig: row 0's read enables the RFs a cycle later (rre, rra
//     the reader's place), and the state goes from s+2 (REG_LATE, its
//     sending end this module's own, as rcu_mig's), its word held by the
//     RFs;
//   - the ECC events, in ccv_common_err's form: a lead per bank at s+4
//     (ecl), then at s+5 each instance's flag (ecv), and per slice the ue
//     (ecu) and syndrome (ecs) with the read's row (eca), which the block
//     top wires to both banks' instances.
//   - the map's other half, the tail and the dones (R5), and the
//     ccv_pca_cru_err sender;
//   - the kill, by lazy drop: a dead row is still read, and dropped at s+4
//     or in the skid, never cancelled in place (the dead bit a slot keeps
//     from its landing, Config::rx; R4b); the ack on the model's cycle once the
//     union is quiet: no credit to home, no union row landing or waiting,
//     no dead read left (WA-27, E14; re:PI-26).
//   - the done and cru_err wakes (R5), one term set in two kept copies:
//     high while a row, command or migration is in flight, a done or a
//     pend waits, or the alert level differs from the last one sent.
// Step to come: the clock enable.
//
// The row arrays' layout (PI's proposal to WA, in place of the tab's L =
// place x 17 + row, address L / 2): the bank is place[0] ^ row[0], which
// is L mod 2, so the model's banks and timing are the tab's; the address
// in the bank is {place, row[3:1]} for rows 0 to 15 (words 0 to 247) and
// 248 + place[4:1] for row 16 (248 to 263). Every one of the 528 words
// but one is used, as with L, and the address is wiring, not an add.
//
// Timing, in a row's cycles: its valid leads at P-1 (stage 00); its payload
// lands at P (01) and is encoded into the slot at P's edge (02). From P+1
// the slot may be written: the decision reads only flops (the slot, the
// command's capture and its per-slot mark, the banks' last access), and
// the macro samples ce, we, addr and wdata at the decision's edge. The
// credit is on the wire the cycle after the write (03). A command lands at
// C (01), is in its capture at C+1 and in the place table from C+2; a row
// landing at C+1 takes its place from the capture.
//
// A read decided at s: the macro samples ce and addr at s's edge and holds
// rdata from s+2, its bank's word flopped at s+2's edge; the syndrome is flopped
// at s+3's; s+4 fixes the word, and the row is decided for the send then,
// on the wire at s+4 with its payload at s+5 (FLOPPED 0). The ECC
// events are on the wire at s+5. A ue known at s+4 stops every read and
// send from s+5. Row 0's RF read is at s+1 (rre), its word held from s+2,
// when the state may go. A ue of three or more bits in a slice (an odd
// syndrome no column of the code matches) the fix calls ded as well; it
// stops a cycle later, its row and the next sent. The model flips at most
// two bits a slice, so no trace reaches it.
//
// Clock gating: each slot's data, warp and row behind its landing (the lead
// capture and the write pointer); its place and placed behind its landing
// or its Q2 mark; the place table in groups of eight warps, each enabled
// from the capture when one of its entries is set; the command capture
// behind its lead. Step 2's: the queue's entries and the RF read's place
// copies behind a landing or a pop; the pipe's tags behind each stage's
// valid; the words behind s+2 (w3) and s+3 (w4); the syndrome
// behind s+3; the skid's rows behind a push or a shift; the send's data
// behind its valid. The lead captures, the slot valids, marks and
// pointers, the banks' last access, the pipe's and the senders' valids,
// R9's count, the skid's count, the ue stop, the wakes and RAU's wake
// held (ar) and the reset are ungated,
// within the 2%.
//
// Mutation controls (never defined by a unit or an ngd run): CCV_MUT_ENG
// _NO_BUSY writes a bank accessed the cycle before; CCV_MUT_ENG_Q2_LATE
// writes a row placed by Q2 a cycle late, once its slot holds the place;
// CCV_MUT_ENG_Q2_EARLY writes a row landing with its command in its landing
// cycle, from the command on the wire; CCV_MUT_ENG_CREDIT_AT_LAND returns the
// credit as the row lands; CCV_MUT_ENG_SYN_BANK takes the syndrome from the
// word a stage on (the other bank's when two reads overlap);
// CCV_MUT_ENG_ECC_FIX_LATE fixes from the syndrome being formed, not the
// flopped one; CCV_MUT_ENG_WAKE_LATE drops RAU's wake from the restore's
// wakes; CCV_MUT_ENG_WAKE_NO_SKID drops the skid's term;
// CCV_MUT_ENG_ERR_NO_UE sends a ue done's pca_cru_err with its ue bit clear;
// CCV_MUT_ENG_ALERT_STALE sends the level last sent, not ce_alert's;
// CCV_MUT_ENG_ALERT_NO_HOLD sends an alert-only change without its hold;
// CCV_MUT_ENG_DWAKE_NO_MAP drops the map's term from the dones' wake;
// CCV_MUT_ENG_EWAKE_NO_ALERT drops the alert's term from cru_err's.
//
// Reset: rst_n is flopped once (RST-1), as ccv_pca's other children (RST-2). Not reset: the slots' data, warp,
// row and place, the table's places, the command capture's fields, the
// queue's warps and places, the pipe's tags and words, the syndrome, the
// skid's rows and the send's data, read only under their valids; and R9's
// bank, read only once its count has reached 5.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`include "ccv_interfaces.svh"
`define CCV_CLK pca_core_clk
`define CCV_RST rst_r01h
module pca_eng #(
  localparam int NW   = ccv_params_pkg::CCV_WARP_CONTEXTS,       // warps, 32
  localparam int WW   = ccv_params_pkg::CCV_W_WARP_ID,           // 5
  localparam int WR   = ccv_params_pkg::CCV_W_MIG_ROW,           // 5
  localparam int WP   = ccv_params_pkg::CCV_W_PCA_PLACE,         // 5
  localparam int WDAT = ccv_params_pkg::CCV_W_DATA,              // 1,024
  localparam int NS   = ccv_params_pkg::CCV_CREDIT_DEPTH,        // receive slots, 4
  localparam int WRP  = WW + WR + WDAT,                          // ccv_rcu_pca_mig_t, 1,034
  localparam int WC   = WW + 1 + WP,                             // ccv_rau_pca_mig_t, 11
  localparam int K    = 128,                                     // a code word's data bits
  localparam int R    = $clog2(K + $clog2(K) + 1) + 1,           // its check bits, 9
  localparam int SW   = K + R,                                   // an instance's word, 137
  localparam int NSL  = WDAT / K,                                // slices, 8 a bank
  localparam int NB   = 2,                                       // banks
  localparam int NI   = NB * NSL,                                // SRAM instances, 16
  localparam int SD   = 264,                                     // a bank's words (the partition)
  localparam int AW   = $clog2(SD),                              // a bank's address, 9
  localparam int GW   = 8,                                       // warps per place group
  localparam int NG   = NW / GW,                                 // 4 groups
  // ccv_fet_pca_mig and ccv_pca_fet_mig: the divergence state in beats
  // (FA-8, TI-917), each {warp_id, mig_beat_idx, mig_beat}; beat b is an
  // RF's word, so an RF a beat.
  localparam int RFW  = ccv_params_pkg::CCV_W_MIG_BEAT,          // a beat, an RF's word, 212
  localparam int NRF  = ccv_prov_pkg::CCV_FET_MIG_BEATS,         // beats, an RF each, 5
  localparam int WBI  = ccv_params_pkg::CCV_W_FET_MIG_BEAT_IDX,  // a beat's index, 3
  localparam int WD   = WW + WBI + RFW                           // a beat's payload, 220
) (
  input  logic                 pca_core_clk,
  input  logic                 rst_n,
  // ccv_rcu_pca_mig: the lead valid on the wire, the payload a cycle after,
  // and the credit out.
  input  logic                 rv_cp00h,
  input  logic [WRP-1:0]       rp_cp01h,
  output logic                 rcr_cp03h,
  // ccv_rau_pca_mig: the lead valid on the wire, the payload a cycle after,
  // its wake, and the credit out (each command is taken as it lands).
  input  logic                 cv_cp00h,
  input  logic [WC-1:0]        cp_cp01h,
  input  logic                 cw_cp00h,      // its wake
  output logic                 ccr_cp01h,
  // ccv_fet_pca_mig: the lead valid on the wire (fv_cp00h, below), the
  // state a cycle after, and the credit out (a flop, every state released
  // at L+1: R10 at (C))
  input  logic [WD-1:0]        fdp_cp01h,
  output logic                 fdcr_cp02h,
  // ccv_pca_rcu_mig: the restore's rows
  output logic                 mov_cp03h,
  output logic [WRP-1:0]       mop_cp03h,
  input  logic                 mocr_cp01h,
  // ccv_pca_fet_mig: the restore's divergence state
  output logic                 fov_cp03h,
  output logic [WD-1:0]        fop_cp03h,
  input  logic                 focr_cp01h,
  // The two channels' wakes, each its own flop (pca-spec, Wakes)
  output logic                 mowk_cp03h,
  output logic                 fowk_cp03h,
  output logic                 dowk_cp03h,    // ccv_pca_rau_mig_done's wake
  output logic                 eowk_cp03h,    // ccv_pca_cru_err's wake
  // The ECC events, ccv_common_err's: the lead per bank at s+4; at s+5
  // each instance's flag (bank b's slice i at b*NSL + i), and per slice its
  // ue and syndrome, with the read's row (its SRAM address)
  output logic [NB-1:0]        ecl_cp03h,
  output logic [NI-1:0]        ecv_cp03h,
  output logic [NSL-1:0]       ecu_cp03h,
  output logic [AW-1:0]        eca_cp03h,
  output logic [NSL*R-1:0]     ecs_cp03h,
  // ccv_pca_rau_mig_done: the valid, the payload {warp, direction, ue} a
  // cycle after it, and the credit in
  output logic                 dov_cp03h,
  output logic [WW+1:0]        dop_cp03h,
  input  logic                 docr_cp01h,
  // ccv_pca_cru_err: the valid, the payload {ue, ce_alert, warp} a cycle
  // after it, and the credit in; ce_alert's level from ccv_common_err's
  // flop (alert_q), the level this cycle's sends carry
  output logic                 eov_cp03h,
  output logic [WW+1:0]        eop_cp03h,
  input  logic                 eocr_cp01h,
  input  logic                 cea_cp01h,
  // ccv_rau_pca_kill: the lead valid on the wire, the mask and epoch a cycle
  // after it; the ack (a level, high once the union is quiet) and its epoch,
  // each from its own copy (NGD-7)
  input  logic                 kv_cp00h,
  input  logic [NW-1:0]        km_cp00h,
  input  logic [1:0]           ke_cp00h,
  output logic                 kill_ack_cp03h,
  output logic [1:0]           kill_ack_epoch_cp03h,
  // ccv_fet_pca_mig's lead valid (the state's landing, below; also a term
  // of the clock enable), and the quiesced level to ccv_common_clk, a
  // flop: high when nothing is in flight and no input lands (pca-spec,
  // Clock gating)
  input  logic                 fv_cp00h,
  output logic                 qsc_cp03h,
  // Kept copies of the two flops quiesced compares with input levels (kme
  // against kei's copy keo, as aso against cea_cp01h), so that the block's quiesced
  // flop (pca_csr's, behind qsc_cp03h) compares the inputs landing now from
  // the ports, not through this module
  output logic [1:0]           kmo_cp02h,
  output logic                 aso_cp02h,
  // A kept copy of kei, kill_epoch's entry flop, for pca_csr's quiesced
  // compare (TI-857 (a): one entry flop per input, in this module's
  // allowance, and pca_csr keeps no ungated epoch flop of its own)
  output logic [1:0]           keo_cp01h,
  // A kept copy of div_fl, fet_pca_mig_valid's entry flop, for the same
  // compare (TI-857 (d): the valid goes straight into a flop)
  output logic                 fvo_cp01h,
  // ccv_common_err's INJECT (ERR_CTRL [16]; pca-spec, CSR): inj_go, a
  // one-cycle pulse naming the instance (bank b's slice i at b*NSL + i),
  // and inj_two, a level from its flop (two bits, else one)
  input  logic [NI-1:0]        igo_cp01h,
  input  logic                 ito_cp01h
);

  // ---- Reset (RST-1: one stage, as the block's common children; RST-2) ----------------------------------------
  (* keep *) logic rst_cr01h_n;
  always_ff @(posedge pca_core_clk) rst_cr01h_n <= rst_n;
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- Lead captures (ungated, D from the wire) --------------------------
  logic rl_cp01h, kl_cp01h, div_fl_cp01h;
  // cl, the command's lead capture, is u_ccr's credit pulse (below): one
  // flop, as RAU's CSR credit is its request's lead capture.
  logic cl_cp01h;
  logic kd_cp01h;                    // a kill seen by its epoch (below)
  // The kill's entry flops (below).
  logic          kvi_cp01h;
  logic [1:0]    kei_cp01h;
  (* keep *) logic [1:0] keo_q_cp01h;   // kei's copy, out to pca_csr (NGD-7)
  (* keep *) logic       fvo_q_cp01h;   // div_fl's copy, out to pca_csr (NGD-7)
  logic [NW-1:0] kmi_cp01h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      rl_cp01h     <= 1'b0;
      kl_cp01h     <= 1'b0;
      div_fl_cp01h <= 1'b0;
      fvo_q_cp01h  <= 1'b0;
    end else begin
      rl_cp01h     <= rv_cp00h;
      kl_cp01h     <= kvi_cp01h | kd_cp01h;
      div_fl_cp01h <= fv_cp00h;
      fvo_q_cp01h  <= fv_cp00h;
    end
  end

  // ---- The three credits in, each a flop first (AR 567) --------------------
  // ccv_pca_fet_mig's, ccv_pca_rau_mig_done's and ccv_pca_cru_err's credits
  // land straight in a flop (links.json no_flop), and the counters and the
  // gos read the flop: a credit is free the cycle after it lands, as the
  // REG form's, the loop within REG_LATE's 4 + 2N + 1 (each channel's form).
  logic focr_q_cp02h, docr_q_cp02h, eocr_q_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      focr_q_cp02h <= 1'b0;
      docr_q_cp02h <= 1'b0;
      eocr_q_cp02h <= 1'b0;
    end else begin
      focr_q_cp02h <= focr_cp01h;
      docr_q_cp02h <= docr_cp01h;
      eocr_q_cp02h <= eocr_cp01h;
    end
  end

  // ---- The kill's entry flops (WA re:PI-31, TI-829, IN-79) ------------------
  // The kill is RAU's broadcast, outside links.json, so its three inputs go
  // straight into flops, as ccv_rcu's kill_detect: kvi takes kill_valid
  // every cycle; kei takes kill_epoch every cycle (the epoch compare, kd,
  // must see a kill whose kill_valid met a gated edge); kmi takes
  // kill_warp_mask when kvi or kd says its mask is on the wire (RAU holds it
  // from kill_valid + 1 to the next kill_valid). Everything below reads the
  // kill a cycle late: from here on K names the cycle kvi is high (the
  // port's kill_valid + 1), "kill_valid" means kvi, and the mask and the
  // epoch are kmi's and kei's at K+1, so the bubble, the drop and the ack
  // each sit a cycle later from the port than before the entry flops (the
  // model's Core takes its kill inputs through the same register).
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      kvi_cp01h <= 1'b0;
      kei_cp01h <= 2'd0;
      keo_q_cp01h <= 2'd0;
    end else begin
      kvi_cp01h <= kv_cp00h;
      kei_cp01h <= ke_cp00h;
      keo_q_cp01h <= ke_cp00h;
    end
  end
  assign keo_cp01h = keo_q_cp01h;
  assign fvo_cp01h = fvo_q_cp01h;

  // ---- The kill's epoch (rau-spec, Kill; pca-spec, Clock gating) ----------
  // A kill whose kill_valid met a gated edge is seen by its epoch: RAU
  // holds the mask and epoch from kill_valid + 1 until the next kill's
  // kill_valid, and kme keeps the last one taken (0 from reset, the epoch
  // RAU starts at). kd: the epoch's flop kei differs, no mask landing now;
  // it takes the kill a cycle late, as if kvi were now.
  logic [1:0] kme_cp02h;
`ifdef CCV_MUT_ENG_KILL_NO_EPOCH
  assign kd_cp01h = 1'b0;
`else
  assign kd_cp01h = (kei_cp01h != kme_cp02h) & !kl_cp01h;
`endif
  // kmi's enable: kvi, or kd's own term (written again here so that kd and
  // kmi_en each stay a stage-01 net read only by flops; CCV-L23's D-side
  // feedback exemption).
  logic kmi_en_cp01h;
`ifdef CCV_MUT_ENG_KILL_NO_EPOCH
  assign kmi_en_cp01h = kvi_cp01h;
`else
  assign kmi_en_cp01h = kvi_cp01h | ((kei_cp01h != kme_cp02h) & !kl_cp01h);
`endif
  always_ff @(posedge pca_core_clk) begin
    if (kmi_en_cp01h) kmi_cp01h <= km_cp00h;
  end

  // ---- The kill's capture (WA-27; E14) --------------------------------------
  // kl: the kill's mask is in its entry flop kmi (K+1). kmv: the mask
  // captured (K+2), when the queue, the table, the pending demotions and
  // the fetch's want drop the mask's warps from the flop kmm. The kill
  // takes a bubble at K..K+2 in the decisions it would race (the read,
  // the write, the sends, the dones), as the model's killBubble.
  logic          kmv_cp02h;
  logic [NW-1:0] kmm_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) kmv_cp02h <= 1'b0;
    else          kmv_cp02h <= kl_cp01h;
  end
  logic kmm_en_cp01h;
  assign kmm_en_cp01h = kl_cp01h;
  always_ff @(posedge pca_core_clk) begin
    if (kmm_en_cp01h) kmm_cp02h <= kmi_cp01h;
  end
  (* keep *) logic [1:0] kmo_q_cp02h;   // kme's copy to the output (NGD-7)
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      kme_cp02h   <= 2'd0;
      kmo_q_cp02h <= 2'd0;
    end else if (kmm_en_cp01h) begin
      kme_cp02h   <= kei_cp01h;
      kmo_q_cp02h <= kei_cp01h;
    end
  end
  assign kmo_cp02h = kmo_q_cp02h;
  logic [NW-1:0] klm_cp01h;                // the mask landing now, 0 if none
  assign klm_cp01h = {NW{kl_cp01h}} & kmi_cp01h;
  logic [NW-1:0] kdm_cp02h;                // the mask at K+2, 0 otherwise (the drops)
  assign kdm_cp02h = kmm_cp02h & {NW{kmv_cp02h}};
  // The bubble at K+1 and K+2 in the read and the write (the model's
  // killBubble(2)), a flop with its copy for the SRAM ports (NGD-7).
  (* keep *) logic kbb_cp02h;
  (* keep *) logic kbbo_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      kbb_cp02h  <= 1'b0;
      kbbo_cp02h <= 1'b0;
    end else begin
      kbb_cp02h  <= kvi_cp01h | kl_cp01h;
      kbbo_cp02h <= kvi_cp01h | kl_cp01h;
    end
  end

  // ---- The command's capture ---------------------------------------------
  logic [WW-1:0] cpw_cp01h;
  logic          cpd_cp01h;
  logic [WP-1:0] cpp_cp01h;
  assign cpw_cp01h = cp_cp01h[WC-1 -: WW];
  assign cpd_cp01h = cp_cp01h[WP];
  assign cpp_cp01h = cp_cp01h[WP-1:0];
  logic c0_cp01h;                          // a direction-0 command landing now
  assign c0_cp01h = cl_cp01h & !cpd_cp01h;
  logic          cmv_cp02h;
  logic [WW-1:0] cmw_cp02h;
  logic [WP-1:0] cmp_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) cmv_cp02h <= 1'b0;
    else          cmv_cp02h <= c0_cp01h;
  end
  logic cm_en_cp01h;
  assign cm_en_cp01h = cl_cp01h;
  always_ff @(posedge pca_core_clk) begin
    if (cm_en_cp01h) begin
      cmw_cp02h <= cpw_cp01h;
      cmp_cp02h <= cpp_cp01h;
    end
  end

  // ---- The dead warps (E14) ------------------------------------------------
  // dm: the warps a kill has stopped, until each one's next direction-0
  // command. dn is this cycle's view: the mask landing now is in it, a
  // direction-0 command landing now takes its warp out. A slot captures its
  // row's dead bit from dn as it lands, the queue refuses a dead warp's
  // command, and pca_div's state is masked by dn as it lands.
  logic [NW-1:0] dm_cp02h, dn_cp02h, c0h_cp01h, cpo_cp01h;
  assign cpo_cp01h = NW'(1) << cpw_cp01h;
  assign c0h_cp01h = {NW{c0_cp01h}} & cpo_cp01h;
  assign dn_cp02h  = (dm_cp02h | klm_cp01h) & ~c0h_cp01h;
  logic dm_en_cp01h;
  assign dm_en_cp01h = kl_cp01h | (cl_cp01h & (|dm_cp02h));
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h)         dm_cp02h <= '0;
    else if (dm_en_cp01h) dm_cp02h <= dn_cp02h;
  end

  // ---- The place table, from the capture -----------------------------------
  // An open demotion's place per warp, eight warps a group, each group
  // enabled when the capture sets one of its entries (CG-5: own flops).
  // Place NONE (all ones, past the last place) marks no open demotion, so
  // the table needs no valid bits. Step 4 sets an entry back to NONE at its
  // done; in step 1 a warp is demoted once.
  localparam logic [WP-1:0] NONE = '1;
  if (ccv_params_pkg::CCV_PCA_PLACES >= 2**WP)
    $error("pca_eng: place %0d is a place, not NONE", 2**WP - 1);
  logic [NW*WP-1:0] tp_cp02h;
  // The done decided last cycle (step 4's pick register, below): a
  // demotion's done sets its entry back to NONE, seen from the cycle after
  // its valid is on the wire, before RAU can send the warp's next command.
  (* keep *) logic pkv_cp02h;        // a done decided last cycle
  logic          pkd_cp02h;          // its direction
  logic          pku_cp02h;          // its ue
  logic          pks_cp02h;          // it was div_in's warp (then dqh holds it, one-hot)
  logic [NW-1:0] pkh_cp02h;          // else its warp, one-hot
  logic [NW-1:0] dqh_cp02h;          // div_in's capture, one-hot (0 if none)
  logic [NW-1:0] pkx_cp02h;          // its warp, one-hot
  logic [NW-1:0] pko_cp02h;          // the same, 0 if no done
  logic [WW-1:0] pkw_cp02h;          // its warp, encoded (the payload's)
  assign pkx_cp02h = pks_cp02h ? dqh_cp02h : pkh_cp02h;
  assign pko_cp02h = {NW{pkv_cp02h}} & pkx_cp02h;
  always_comb begin
    pkw_cp02h = '0;
    for (int w = 0; w < NW; w++) pkw_cp02h = pkw_cp02h | ({WW{pkx_cp02h[w]}} & WW'(w));
  end
  for (genvar g = 0; g < NG; g++) begin : g_tbl
    logic [GW-1:0] sg_cp02h, cg_cp02h;
    assign sg_cp02h = (GW'(1) << cmw_cp02h[2:0]) &
                      {GW{cmv_cp02h && cmw_cp02h[WW-1:3] == (WW - 3)'(g)}};
    // A demotion's done clears its entry, and so does a kill of its warp
    // (K+2, from the flopped mask).
    assign cg_cp02h = (pko_cp02h[g*GW +: GW] & {GW{!pkd_cp02h}}) | (kmm_cp02h[g*GW +: GW] & {GW{kmv_cp02h}});
    logic t_en_cp02h;
    assign t_en_cp02h = |(sg_cp02h | cg_cp02h);
    logic [GW*WP-1:0] tpn_cp02h;
    always_comb begin
      for (int i = 0; i < GW; i++)
        tpn_cp02h[i*WP +: WP] = ({WP{sg_cp02h[i]}} & cmp_cp02h) |
                                ({WP{!sg_cp02h[i] & cg_cp02h[i]}} & NONE) |
                                ({WP{!sg_cp02h[i] & !cg_cp02h[i]}} & tp_cp02h[(g*GW + i)*WP +: WP]);
    end
    always_ff @(posedge pca_core_clk) begin
      if (rst_r01h)        tp_cp02h[g*GW*WP +: GW*WP] <= '1;
      else if (t_en_cp02h) tp_cp02h[g*GW*WP +: GW*WP] <= tpn_cp02h;
    end
  end

  // ---- The divergence state's landing (WA re:PI-28, ruling A) -------------
  // ccv_fet_pca_mig: its valid leads at L-1 (fv), its payload lands at L
  // (fdp) and is captured at L's edge (div_cd, div_cw, div_coh). In L+1
  // (div_cs) the decision reads the capture and the table: a warp with an
  // open demotion is written to the RFs (div_we, at its place div_wa,
  // sampled by the RFs at L+1's edge); any other is dropped. The credit is
  // high in L+1, every state written or dropped then (R10 at (C)); div_in
  // (div_dinv) is high in L+2 for a written warp (R7), unless its kill's
  // mask lands with the write.
  //
  // E14 (WA re:PI-14 (2)): a demotion's command lands no later than its
  // state, so the decision reads the valid table for a command before L and
  // the command capture for one at L. A kill's mask landing at L or before
  // drops the state; one at L+1 finds it written. The order in one cycle is
  // the model's: the kill, then the command, then the state.
  //
  // The places are pca_eng's own table (tp, above), which holds a warp's
  // place from its direction-0 command to its done or kill, so it is the
  // place whenever div_tv is set (eng_div_place). div_tv, one valid a warp,
  // is set by a direction-0 command and cleared when the state is written
  // or dropped, or by the warp's kill (Q8). The dead mask is pca_eng's dm.
  logic [RFW-1:0] div_cd_cp02h;      // the beat: drives only the RFs' wdata
  logic [WBI-1:0] div_cb_cp02h;      // its index, checked (eng_div_beat), never steering
  logic [WW-1:0] div_cw_cp02h;       // the decision's copies of its warp
  logic [NW-1:0] div_coh_cp02h;
  logic [WW-1:0] div_fpw_cp01h;
  assign div_fpw_cp01h = fdp_cp01h[WD-1 -: WW];
  logic div_cap_en_cp01h;
  assign div_cap_en_cp01h = div_fl_cp01h;
  always_ff @(posedge pca_core_clk) begin
    if (div_cap_en_cp01h) begin
      div_cd_cp02h  <= fdp_cp01h[RFW-1:0];
      div_cb_cp02h  <= fdp_cp01h[RFW +: WBI];
      div_cw_cp02h  <= div_fpw_cp01h;
    end
  end
  // The warp's one-hot decodes after the flop: fet_pca_mig's payload goes
  // straight into it (TI-857 (d)).
  assign div_coh_cp02h = NW'(1) << div_cw_cp02h;
  logic div_cs_cp02h;
  (* keep *) logic div_csh_cp02h;    // div_cs's copy for div_in's enable (its own fanout tree)
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      div_cs_cp02h  <= 1'b0;
      div_csh_cp02h <= 1'b0;
    end else begin
      div_cs_cp02h  <= div_fl_cp01h;
      div_csh_cp02h <= div_fl_cp01h;
    end
  end

  // The decision at L+1.
  logic [NW-1:0] div_tv_cp02h;       // an open demotion whose state is not in
  logic div_same_cp02h;
  assign div_same_cp02h = cmw_cp02h == div_cw_cp02h;
  logic div_chit_cp02h;              // its command, landed with it
  assign div_chit_cp02h = cmv_cp02h & div_same_cp02h;
  logic div_khit_cp02h;              // a kill, landed with it
  assign div_khit_cp02h = |(kdm_cp02h & div_coh_cp02h);
  logic div_tvh_cp02h;
  assign div_tvh_cp02h = |(div_tv_cp02h & div_coh_cp02h);
  logic [WP-1:0] div_tph_cp02h;
  always_comb begin
    div_tph_cp02h = '0;
    for (int w = 0; w < NW; w++)
      div_tph_cp02h = div_tph_cp02h | ({WP{div_coh_cp02h[w]}} & tp_cp02h[w*WP +: WP]);
  end
  logic div_open_cp02h;
  assign div_open_cp02h = (div_tvh_cp02h & !div_khit_cp02h) | div_chit_cp02h;
  logic div_we_cp02h;
  assign div_we_cp02h = div_cs_cp02h & div_open_cp02h;
  logic div_drop_cp02h;
  assign div_drop_cp02h = div_cs_cp02h & !div_open_cp02h;
  logic [WP-1:0] div_wa_cp02h;
  assign div_wa_cp02h = div_chit_cp02h ? cmp_cp02h : div_tph_cp02h;

  // The beats (FA-8): PCA counts them itself, one-hot, and writes beat b
  // to RF b at the warp's place; the index and warp each beat carries are
  // checked, never used to steer (TI-917). Every beat is decided as above;
  // the last closes the landing (div_tv's clear, div_in). A kill of the
  // warp whose beats are open, its mask landing (klm, the model's onKill,
  // before that cycle's beat), restarts the count: its beats drop with its
  // rows (PI-31), and FET sends no more of them. E14 reads per beat: the
  // command lands no later than beat 0.
  logic [NRF-1:0] div_bnh_cp02h;     // the beat landing next, one-hot
  logic div_last_cp02h;
  assign div_last_cp02h = div_bnh_cp02h[NRF-1];
  logic div_kwr_cp02h;               // the mask landing now hits this warp
  assign div_kwr_cp02h = |(klm_cp01h & div_coh_cp02h);
  logic div_bn_en_cp02h;
  assign div_bn_en_cp02h = div_cs_cp02h | div_kwr_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h)             div_bnh_cp02h <= NRF'(1);
    else if (div_bn_en_cp02h) div_bnh_cp02h <= (div_kwr_cp02h | div_last_cp02h) ? NRF'(1) :
                                               {div_bnh_cp02h[NRF-2:0], 1'b0};
  end
  // div_in's warp is the state's, so it loads at beat 0 alone (CG-3: the
  // other beats would load the same warp). b0h: div_bnh[0]'s copy for that
  // enable, with div_bnh's reset and enable.
  (* keep *) logic div_b0h_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h)             div_b0h_cp02h <= 1'b1;
    else if (div_bn_en_cp02h) div_b0h_cp02h <= div_kwr_cp02h | div_last_cp02h;
  end

  // div_tv, eight warps a group, each enabled only when one of its bits
  // changes (CG-5: own flops). set: a direction-0 command, unless its state
  // lands with it and takes it at once; clear: the write or drop of a state
  // its command did not bring in the same cycle, or a kill of a valid warp.
  logic div_wclr_cp02h;
`ifdef CCV_MUT_ENG_DIV_NO_CLEAR
  assign div_wclr_cp02h = 1'b0;
`else
  assign div_wclr_cp02h = div_cs_cp02h & div_last_cp02h & !div_chit_cp02h;
`endif
  logic div_set_cp02h;
  assign div_set_cp02h = cmv_cp02h & !(div_cs_cp02h & div_same_cp02h & div_last_cp02h);
  for (genvar g = 0; g < NG; g++) begin : g_dtv
    logic [GW-1:0] cdec_cp02h, wdec_cp02h, tvg_cp02h, kmg_cp02h, sg_cp02h, cg_cp02h;
    assign cdec_cp02h = (GW'(1) << cmw_cp02h[2:0]) & {GW{cmw_cp02h[WW-1:3] == (WW - 3)'(g)}};
    assign wdec_cp02h = (GW'(1) << div_cw_cp02h[2:0]) & {GW{div_cw_cp02h[WW-1:3] == (WW - 3)'(g)}};
    assign tvg_cp02h = div_tv_cp02h[g*GW +: GW];
    assign kmg_cp02h = kdm_cp02h[g*GW +: GW];
    assign sg_cp02h = cdec_cp02h & {GW{div_set_cp02h}};
    assign cg_cp02h = wdec_cp02h & {GW{div_wclr_cp02h}};
    logic t_en_cp02h;
    assign t_en_cp02h = (|sg_cp02h) | (|cg_cp02h) | (|(kmg_cp02h & tvg_cp02h));
    always_ff @(posedge pca_core_clk) begin
      if (rst_r01h)        div_tv_cp02h[g*GW +: GW] <= '0;
      else if (t_en_cp02h) div_tv_cp02h[g*GW +: GW] <= ((tvg_cp02h & ~kmg_cp02h) | sg_cp02h) & ~cg_cp02h;
    end
  end

  // fet_pca_mig's credit: every state released at L+1.
  logic div_cr_cp02h;
  ccv_common_cr_dst #(
    .FLOPPED (0),
    .DEPTH   (ccv_params_pkg::CCV_CREDIT_DEPTH),
    .WIDTH   (1),
    .PULSE   (1)
  ) u_fdcr (
    .clk       (pca_core_clk),
    .rst_n     (rst_cr01h_n),
    .valid_in  (div_fl_cp01h),
    .land_rel  (1'b0),
    .land_hold (1'b0),
    .rel_n     ('0),
    .credit_o  (div_cr_cp02h),
    .credit_n  ()
  );
`ifdef CCV_MUT_ENG_DIV_DROP_KEEPS_CREDIT
  assign fdcr_cp02h = div_cr_cp02h & !div_drop_cp02h;
`else
  assign fdcr_cp02h = div_cr_cp02h;
`endif

  // div_in (R7): L+2, not for a warp whose mask lands with the write. Its
  // warp, binary and one-hot, loaded with each state decided (a write is
  // one), so its enable is a flop (CG-5); valid only with div_dinv.
  logic          div_dinv_cp02h;
  logic [WW-1:0] div_dinw_cp02h;
  logic [NW-1:0] div_dinh_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) div_dinv_cp02h <= 1'b0;
    else          div_dinv_cp02h <= div_we_cp02h & div_last_cp02h & !div_kwr_cp02h;
  end
  logic div_din_en_cp02h;
  assign div_din_en_cp02h = div_csh_cp02h & div_b0h_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (div_din_en_cp02h) begin
      div_dinw_cp02h <= div_cw_cp02h;
      div_dinh_cp02h <= div_coh_cp02h;
    end
  end

  // ---- The landing: encode (R1) and the place ------------------------------
  logic [WW-1:0]   rpw_cp01h;
  logic [WR-1:0]   rpr_cp01h;
  logic [WDAT-1:0] rpd_cp01h;
  assign rpw_cp01h = rp_cp01h[WRP-1 -: WW];
  assign rpr_cp01h = rp_cp01h[WDAT +: WR];
  assign rpd_cp01h = rp_cp01h[WDAT-1:0];
  // The encoded row: slice i's word {check bits, data} at i x SW.
  logic [NSL*SW-1:0] enc_cp01h;
  for (genvar i = 0; i < NSL; i++) begin : g_enc
    logic [R-1:0] chk_cp01h;
    ccv_common_secded_enc #(.K(K)) u_enc (
      .data (rpd_cp01h[i*K +: K]),
      .chk  (chk_cp01h)
    );
    assign enc_cp01h[i*SW +: SW] = {chk_cp01h, rpd_cp01h[i*K +: K]};
  end
  // The warp's place: the table's, or the capture's for a command a cycle
  // ago, not yet in the table.
  logic [NW-1:0] rpo_cp01h;
  assign rpo_cp01h = NW'(1) << rpw_cp01h;
  logic rch_cp02h;
  assign rch_cp02h = cmv_cp02h & (cmw_cp02h == rpw_cp01h);
  logic [WP-1:0] rpt_cp02h;
  always_comb begin
    rpt_cp02h = '0;
    for (int w = 0; w < NW; w++)
      rpt_cp02h = rpt_cp02h | ({WP{rpo_cp01h[w]}} & tp_cp02h[w*WP +: WP]);
  end
  // Each entry's open bit, from the flops ahead of the landing's mux.
  logic [NW-1:0] tk_cp02h;
  for (genvar w = 0; w < NW; w++) begin : g_tk
    assign tk_cp02h[w] = tp_cp02h[w*WP +: WP] != NONE;
  end
  logic rph_cp02h;
  assign rph_cp02h = |(tk_cp02h & rpo_cp01h) | rch_cp02h;
  logic [WP-1:0] rpp_cp02h;
  assign rpp_cp02h = rch_cp02h ? cmp_cp02h : rpt_cp02h;
  // A place's bank and its row's address there (the layout in the header).
  function automatic logic rbank(input logic [WP-1:0] p, input logic [WR-1:0] r);
    return p[0] ^ r[0];
  endfunction
  function automatic logic [AW-1:0] raddr(input logic [WP-1:0] p, input logic [WR-1:0] r);
    // Row 16 at 248 + p / 2: 0_1111_1xxx for p / 2 < 8, 1_0000_0xxx above.
    return r[WR-1] ? {p[4], {4{!p[4]}}, !p[4], p[3:1]} : {p, r[3:1]};
  endfunction

  // ---- The receive buffer ------------------------------------------------
  logic [NS-1:0]        sv_cp02h;    // a row held
  logic [NS-1:0]        sk_cp02h;    // its place known: it may be written
  (* keep *) logic [NS-1:0] skr_cp02h;   // sk but for this cycle's Q2 mark (pm)
  (* keep *) logic [NS-1:0] skro_cp02h;  // its copy for the SRAM ports (NGD-7)
  (* keep *) logic [NS-1:0]        sb_cp02h;    // its bank, a cycle after it is known
  (* keep *) logic [NS-1:0]        pm_cp02h;    // Q2: its command landed last cycle
  (* keep *) logic [NS-1:0]        pb_cp02h;    // Q2: its bank, from that command
  logic [NS*NSL*SW-1:0] sd_cp02h;    // its encoded row
  logic [NS*WW-1:0]     sw_cp02h;    // its warp
  logic [NS*WR-1:0]     sr_cp02h;    // its row
  logic [NS*AW-1:0]     sa_cp02h;    // its address in the bank, once known
  logic [NS-1:0]        wp_cp02h;    // the slot the next landing takes, one-hot
  (* keep *) logic [NS-1:0]        hp_cp02h;    // the head, one-hot
  // Copies of the head (NGD-7): per bank, the one that selects wdata, and
  // the one that selects the address.
  (* keep *) logic [NS-1:0] hpb0_cp02h;
  (* keep *) logic [NS-1:0] hpb1_cp02h;
  (* keep *) logic [NS-1:0] hpa_cp02h, hpl_cp02h;   // hpl: the head's address alone
  // The SRAM ports' own copies of the decision's registers (NGD-7): the
  // ports' cone (below) reads these, the module's flops the originals.
  (* keep *) logic [NS-1:0] hpo_cp02h, pmo_cp02h, pbo_cp02h, sbo_cp02h;
  logic [NS-1:0] ld_cp02h;           // the slot a row lands in now
  // A slot's dead bit: its warp was dead as the row landed (dn), or a kill
  // took it since. The head, once dead, is dropped at its turn: taken, its
  // credit returned, nothing written (E14; the model's lazy drop).
  logic [NS-1:0] sdk_cp02h;
  logic hd_cp02h;                    // the head dropped now
  assign hd_cp02h = |(hp_cp02h & sv_cp02h & sdk_cp02h) & !kbb_cp02h;
  // Mutation control CCV_MUT_ENG_Q2_EARLY (WA re:PI-23 (2)): a row landing
  // with its command into an empty buffer is written in its landing cycle,
  // from the command on the wire, not the flopped place; it never takes a
  // slot. Outside the mutant, ee is 0 and synthesis removes it.
  (* keep *) logic [NB-1:0] bz_cp02h;    // the banks accessed last cycle
  (* keep *) logic [NB-1:0] bzo_cp02h;   // its copy for the SRAM ports (NGD-7)
  logic [NB-1:0] rdb_cp02h;          // the bank the restore reads now (below)
  logic ee_cp02h, eb_cp01h;
`ifdef CCV_MUT_ENG_Q2_EARLY
  assign eb_cp01h = rbank(cpp_cp01h, rpr_cp01h);
  assign ee_cp02h = rl_cp01h & c0_cp01h & (cpw_cp01h == rpw_cp01h) & !(|sv_cp02h) & !bz_cp02h[eb_cp01h] &
                    !rdb_cp02h[eb_cp01h];
`else
  assign eb_cp01h = 1'b0;
  assign ee_cp02h = 1'b0;
`endif
  assign ld_cp02h = wp_cp02h & {NS{rl_cp01h & !ee_cp02h}};

  // ---- The restore queue (step 2) ------------------------------------------
  // Direction-1 commands in landing order, entry 0 the reader: a shift
  // register of NQ, each its warp and place. A command lands into the first
  // free entry at C's edge, so the reader starts at C+1 at the earliest
  // (R5). The reader leaves at its row 16's read, or at a ue in its warp.
  localparam int NQ   = ccv_params_pkg::CCV_PCA_RESTORE_QUEUE + 1;   // 4
  (* keep *) logic [NQ-1:0]    qv_cp02h;
  logic [NQ*WW-1:0] qw_cp02h;
  (* keep *) logic [NQ*WP-1:0] qp_cp02h;
  (* keep *) logic [WR-1:0]    rn_cp02h;        // the reader's next row
  (* keep *) logic [WR-1:0] rno_cp02h;      // its copy for the SRAM ports (NGD-7)
  (* keep *) logic [WP-1:0] q0o_cp02h;      // entry 0's place, its copy for the ports
  logic [WW-1:0]    q0w_cp02h;
  (* keep *) logic [WP-1:0]    q0p_cp02h;
  assign q0w_cp02h = qw_cp02h[0 +: WW];
  assign q0p_cp02h = qp_cp02h[0 +: WP];

  // ---- The read decision (step 2), from flops ------------------------------
  // The model's readRow, in its order: no read once a ue is known (ue_stop,
  // from the cycle after its s+4); row 0 only with a ccv_pca_fet_mig credit
  // and no divergence state waiting to go (B3); B1, the credits against
  // the rows in flight; the bank not accessed the cycle before; R9, the
  // write guard. Its inputs are the reader's entry and row, the pipe's
  // valids, the skid's count, the send's flops and the two senders'
  // counters.
  (* keep *) logic          ue_stop_cp02h;      // a ue known, from its s+5
  logic          v1_cp02h, v2_cp02h, v3_cp02h, v4_cp02h;   // the reads at s+1 .. s+4
  logic [1:0]    scq_cp02h;          // rows in the skid
  (* keep *) logic mvq_cp02h;         // a row sent now (the send's own valid copy)
  logic          mpo_cp02h;          // a row popped now: sent, or dead and dropped
  (* keep *) logic sel_cp02h;         // the row sent now is the pipe's, not the skid's
  logic          lns_cp02h;          // a credit landed last cycle, not spent by its send
  (* keep *) logic          fp_cp02h;           // a divergence state waits to go to FET
  (* keep *) logic          fvq_cp02h;          // the state goes now (the FET send's own valid copy)
  logic [2:0]    wc_cp02h;           // cycles the receive head has waited, to 5
  (* keep *) logic          hbq_cp02h;          // its bank, last cycle
  (* keep *) logic hbqo_cp02h;       // its copy for the SRAM ports (NGD-7)
  logic [2:0]    mcnt_cp02h;         // ccv_pca_rcu_mig's counter: its credits and last cycle's send
  (* keep *) logic mgs_cp02h;        // last cycle's send, the counter's copy (mvq's twin)
  // The skid's pop and push this cycle: a skid row sent, the s+4 row kept.
  logic sko_cp02h, ski_cp02h;
  assign sko_cp02h = mpo_cp02h & !sel_cp02h;
  assign ski_cp02h = v4_cp02h & !(mpo_cp02h & sel_cp02h);
  // B1 (read ahead 2): c + 2 > p + q, c the credits left after this
  // cycle's send, p the reads at s+1 to s+3, q the skid after this cycle.
  // c = count - (a credit that landed last cycle and is in the count, but
  // not yet the model's): the pop moves to the left. The counter spends a
  // send the cycle after (mgs), so the credits are mcnt - mgs, and a skid
  // row sent (sko) less mgs leaves a pipe row sent on the right.
  // The model's form, kept for eng_b1_ahead only: B1 itself is b1ok, its
  // value for this cycle decided the cycle before (below).
  logic [3:0] b1l_cp02h, b1r_cp02h;
  // A live skid row popped (sko with mgs) leaves the skid and spends its
  // credit: they cancel. A dead row popped (sko, no mgs) spends nothing and
  // still counts in q until next cycle, as the model's B1 (dead_pop_).
  assign b1l_cp02h = 4'(mcnt_cp02h) + 4'd2 + 4'(sko_cp02h & mgs_cp02h);
  assign b1r_cp02h = 4'(lns_cp02h) + 4'(v1_cp02h) + 4'(v2_cp02h) + 4'(v3_cp02h) +
                     4'(scq_cp02h) + 4'(ski_cp02h) + 4'(mgs_cp02h);
  (* keep *) logic b1ok_cp02h;                  // B1 holds now (a flop, from last cycle)
  logic rbk_cp02h;                   // the reader's bank
  assign rbk_cp02h = rbank(q0p_cp02h, rn_cp02h);
  (* keep *) logic rz_cp02h;                    // reading row 0 (a flop, kept with rn)
  (* keep *) logic fnz_cp02h;                   // a ccv_pca_fet_mig credit held (a flop)
  // rok: !rz | (!fp & !fvq & fnz), folded in one flop as rzf is, so hp's
  // enable (go, through rdx) reads no fanout tree of fp (CG-2, 8 NGD).
  (* keep *) logic rok_cp02h;
  (* keep *) logic wc5_cp02h;        // R9: the head has waited 5 (a flop)
  (* keep *) logic wc5o_cp02h;       // its copy for the SRAM ports (NGD-7)
  logic rdx_cp02h;                   // the read may go, its bank aside
  assign rdx_cp02h = qv_cp02h[0] & !ue_stop_cp02h & rok_cp02h & b1ok_cp02h & !kbb_cp02h;
  // The same from the flops' copies, for the SRAM ports (NGD-7): their
  // select fans out to every instance, so its cone reads nothing else.
  (* keep *) logic qvo_cp02h, ueso_cp02h, b1oko_cp02h, rzf_cp02h;
  logic rdxo_cp02h;
  assign rdxo_cp02h = qvo_cp02h & !ueso_cp02h & b1oko_cp02h & !kbbo_cp02h &
                      rzf_cp02h;
  // Per bank: not accessed the cycle before, and R9's guard not holding it
  // for the write (g_dec, below, with the write's).
  logic [2*NB-1:0] drdb_cp02h, dgob_cp02h;   // g_dec's, below: [k*NB +: NB]
  assign rdb_cp02h = drdb_cp02h[0 +: NB];
  logic rd_cp02h;                    // the read goes
  assign rd_cp02h = |rdb_cp02h;

  // ---- The write decision --------------------------------------------------
  // The head may be written once its place is known (sk, which Q2's mark
  // sets as the command lands); its bank is sb, or pb under the mark.
  logic hk_cp02h, hb_cp02h;   // (g_dec)
  // Its address: the slot's, or, the cycle Q2 marks it, the capture's place
  // at the head's row. hpa is one-hot (a rotation of NS'(1)), so the head's
  // row and its address are each one AND-OR over the slots, and the mark's
  // address is raddr once, on the head's row, beside them: the capture's
  // place fans out to one raddr, not one a slot (NGD-8 at the SRAMs' addr).
  logic [WR-1:0] hr_cp02h;
  logic [AW-1:0] hsl_cp02h;          // the head's own address
  logic          hpm_cp02h;          // the head marked by Q2
  logic [AW-1:0] hsa_cp02h;
  always_comb begin
    hr_cp02h  = '0;
    hsl_cp02h = '0;
    for (int j = 0; j < NS; j++) begin
      hr_cp02h  = hr_cp02h  | ({WR{hpa_cp02h[j]}} & sr_cp02h[j*WR +: WR]);
      hsl_cp02h = hsl_cp02h | ({AW{hpl_cp02h[j]}} & sa_cp02h[j*AW +: AW]);
    end
  end
  assign hpm_cp02h = |(hpa_cp02h & pmo_cp02h);
  assign hsa_cp02h = hpm_cp02h ? raddr(cmp_cp02h, hr_cp02h) : hsl_cp02h;
  logic [AW-1:0] ha_cp02h;
  assign ha_cp02h = ee_cp02h ? raddr(cpp_cp01h, rpr_cp01h) : hsa_cp02h;
  // A bank accessed last cycle is busy now (the macro's every-other-cycle).
  logic go_cp02h;
// A write yields to a read of its bank in the same cycle (the restore's
  // reads go first; R9 bounds the wait).
  // The decision is made twice (NGD-7): from the registers, for the
  // module's own flops (k 0), and from their copies, for the SRAM ports
  // (k 1).
  // Each pair flat, k's at [k*W +: W] (CCV-L26).
  logic [2*NS-1:0] dhp_cp02h, dpm_cp02h, dpb_cp02h, dsb_cp02h;
  logic [2*WR-1:0] drn_cp02h;
  logic [2*WP-1:0] dqp_cp02h;
  logic [1:0]         dhbq_cp02h;
  assign dhp_cp02h  = {hpo_cp02h, hp_cp02h};
  assign dpm_cp02h  = {pmo_cp02h, pm_cp02h};
  assign dpb_cp02h  = {pbo_cp02h, pb_cp02h};
  assign dsb_cp02h  = {sbo_cp02h, sb_cp02h};
  assign drn_cp02h  = {rno_cp02h, rn_cp02h};
  assign dqp_cp02h  = {q0o_cp02h, q0p_cp02h};
  assign dhbq_cp02h = {hbqo_cp02h, hbq_cp02h};
  logic [1:0] dkb_cp02h;
  assign dkb_cp02h = {kbbo_cp02h, kbb_cp02h};
  logic [2*NS-1:0] dskr_cp02h;
  logic [2*NB-1:0] dbz_cp02h;
  logic [1:0]      dwc5_cp02h;
  assign dskr_cp02h = {skro_cp02h, skr_cp02h};
  assign dbz_cp02h  = {bzo_cp02h, bz_cp02h};
  assign dwc5_cp02h = {wc5o_cp02h, wc5_cp02h};
  logic [2*AW-1:0] drda_cp02h;
  logic [NB-1:0] dqb_cp02h;            // k 1's drdb but rdxo, from flops
  logic [NB-1:0] phb_cp02h, peb_cp02h;  // k 1's head hit and ECC write, by bank
  for (genvar k = 0; k < 2; k++) begin : g_dec
    logic kbk_cp02h, khk_cp02h, khb_cp02h, kgo_cp02h;
    logic [NB-1:0] kdrdb_cp02h;      // this k's drdb
    assign kdrdb_cp02h = drdb_cp02h[k*NB +: NB];
    logic [NB-1:0] kbz_cp02h;        // this k's bz copy
    assign kbz_cp02h = dbz_cp02h[k*NB +: NB];
    assign kbk_cp02h = rbank(dqp_cp02h[k*WP +: WP], drn_cp02h[k*WR +: WR]);
    assign drda_cp02h[k*AW +: AW] = raddr(dqp_cp02h[k*WP +: WP], drn_cp02h[k*WR +: WR]);
    for (genvar b = 0; b < NB; b++) begin : g_rdb
      // k 0's in one AND: its cone is go's, hp's enable (CG-2, 8 NGD). k 1's
      // flop-only part (dqb) selects the port's address apart from rdxo.
      if (k == 0) begin : g_own_rd
        assign drdb_cp02h[b] = rdx_cp02h & (kbk_cp02h == 1'(b)) & !dbz_cp02h[b] &
                               !(dwc5_cp02h[0] & (dhbq_cp02h[0] == 1'(b)));
      end else begin : g_port_rd
        assign dqb_cp02h[b] = (kbk_cp02h == 1'(b)) & !dbz_cp02h[NB + b] &
                              !(dwc5_cp02h[1] & (dhbq_cp02h[1] == 1'(b)));
        assign drdb_cp02h[NB + b] = rdxo_cp02h & dqb_cp02h[b];
      end
    end
    // Writable: its place known, not dead, and not the kill's bubble.
    assign khk_cp02h = |(dhp_cp02h[k*NS +: NS] & (dskr_cp02h[k*NS +: NS] | dpm_cp02h[k*NS +: NS]) & ~sdk_cp02h) &
                       !dkb_cp02h[k];
    assign khb_cp02h = |(dhp_cp02h[k*NS +: NS] & ((dpm_cp02h[k*NS +: NS] & dpb_cp02h[k*NS +: NS]) | (~dpm_cp02h[k*NS +: NS] & dsb_cp02h[k*NS +: NS])));
`ifdef CCV_MUT_ENG_NO_BUSY
    assign kgo_cp02h = khk_cp02h & !kdrdb_cp02h[khb_cp02h];
`elsif CCV_MUT_ENG_Q2_LATE
    assign kgo_cp02h = khk_cp02h & !(|(dhp_cp02h[k*NS +: NS] & dpm_cp02h[k*NS +: NS])) & !kbz_cp02h[khb_cp02h] &
                       !kdrdb_cp02h[khb_cp02h];
`else
    assign kgo_cp02h = khk_cp02h & !kbz_cp02h[khb_cp02h] & !kdrdb_cp02h[khb_cp02h];
`endif
    if (k == 0) begin : g_own_go
      assign dgob_cp02h[0 +: NB] = {(kgo_cp02h & khb_cp02h) | (ee_cp02h & eb_cp01h),
                                    (kgo_cp02h & !khb_cp02h) | (ee_cp02h & !eb_cp01h)};
    end else begin : g_port_go
      // The SRAM pins' copy, sliced by bank: each bank's head hit is one
      // AND-OR over the slots, with no mux on the head's bank, so ce and we
      // set up in time at the macro (NGD-8). eng_go_copy: the same as k 0's.
      for (genvar b = 0; b < NB; b++) begin : g_pgo
        // Flat: a mapped slot by its place's bank, else a ready one by its
        // slot's bank (k 0's (skr | pm) & (pm ? pb : sb), as a sum of products;
        // pm and skr are never both set, eng_pm_skr, so no ~pm term).
        logic [NS-1:0] pbs_cp02h;    // the slots whose bank is b, and writable
        assign pbs_cp02h = (pmo_cp02h & (pbo_cp02h ^ {NS{1'(b == 0)}})) |
                           (skro_cp02h & (sbo_cp02h ^ {NS{1'(b == 0)}}));
        assign phb_cp02h[b] = |(hpo_cp02h & ~sdk_cp02h & pbs_cp02h) & !kbbo_cp02h;
        assign peb_cp02h[b] = ee_cp02h & (eb_cp01h == 1'(b));
`ifdef CCV_MUT_ENG_NO_BUSY
        assign dgob_cp02h[NB + b] = (phb_cp02h[b] & !drdb_cp02h[NB + b]) | peb_cp02h[b];
`elsif CCV_MUT_ENG_Q2_LATE
        assign dgob_cp02h[NB + b] = (phb_cp02h[b] & !(|(hpo_cp02h & pmo_cp02h)) & !dbz_cp02h[NB + b] &
                                     !drdb_cp02h[NB + b]) | peb_cp02h[b];
`else
        assign dgob_cp02h[NB + b] = (phb_cp02h[b] & !dbz_cp02h[NB + b] & !drdb_cp02h[NB + b]) | peb_cp02h[b];
`endif
      end
    end
    if (k == 0) begin : g_own
      assign hk_cp02h = khk_cp02h;
      assign hb_cp02h = khb_cp02h;
      assign go_cp02h = kgo_cp02h;
    end
  end
  logic [NB-1:0] gob_cp02h;          // the bank written now
  assign gob_cp02h = dgob_cp02h[0 +: NB];
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      bz_cp02h  <= '0;
      bzo_cp02h <= '0;
    end else begin
      bz_cp02h  <= gob_cp02h | rdb_cp02h;
      bzo_cp02h <= gob_cp02h | rdb_cp02h;
    end
  end

  // Every SRAM instance's pins, bank b's slice i at b x NSL + i, sampled at
  // the decision's edge; rdata held from s+2.
  logic [NI-1:0]    sce_cp02h, swe_cp02h;
  logic [NI*AW-1:0] sad_cp02h;
  logic [NI*SW-1:0] swd_cp02h;
  logic [NI*SW-1:0] srd_cp01h;
  // The SRAM ports: the head's encoded row to every instance of its bank.
  logic [NSL*SW-1:0] wd0_cp02h, wd1_cp02h;
  always_comb begin
    wd0_cp02h = '0;
    wd1_cp02h = '0;
    for (int j = 0; j < NS; j++) begin
      wd0_cp02h = wd0_cp02h | ({NSL*SW{hpb0_cp02h[j]}} & sd_cp02h[j*NSL*SW +: NSL*SW]);
      wd1_cp02h = wd1_cp02h | ({NSL*SW{hpb1_cp02h[j]}} & sd_cp02h[j*NSL*SW +: NSL*SW]);
    end
  end
  // The address is drdb ? drda : ha, with drdb's flop-only part (dqb)
  // taken first, so the select that fans out to every instance is rdxo.
  logic [NB*AW-1:0] sqa_cp02h;       // per bank, [b*AW +: AW]
  for (genvar b = 0; b < NB; b++) begin : g_sqa
    assign sqa_cp02h[b*AW +: AW] = dqb_cp02h[b] ? drda_cp02h[AW +: AW] : ha_cp02h;
  end
  // Each bank's address once, kept, so it fans out to the bank's NSL
  // instances after the mux: rdxo then selects AW bits a bank, not one
  // mux an instance (NGD-8 at the SRAMs' addr).
  (* keep *) logic [NB*AW-1:0] bad_cp02h;
  for (genvar b = 0; b < NB; b++) begin : g_bad
    assign bad_cp02h[b*AW +: AW] = rdxo_cp02h ? sqa_cp02h[b*AW +: AW] : ha_cp02h;
  end
  // ECC injection (ccv_common_err's INJECT): inj_go[k] asks instance k to
  // flip bit 0 (inj_two 0) or bits 0 and 1 of the next word it writes,
  // after the encode, so its read takes a ce corrected exactly or a ue.
  // The pulse is an input, never an enable (CG-5), so it is caught raw: its
  // valid and the instance's index, 5 flops of the module's 2%. The cycle
  // after, the instance's pending bit and its two are set, under one gate
  // that the caught valid or a pending bit opens (32 flops). The
  // instance's write clears its bit; a set in that cycle wins, so a request
  // flips the first write of its instance after the cycle its pulse is
  // caught (inj_go at c: a write at c + 2 or later). inj_two is read as the
  // bit is set: ccv_common_err holds it from its ERR_CTRL write on.
  localparam int IW = $clog2(NI);
  logic [IW-1:0] ige_cp01h;          // inj_go's index
  always_comb begin
    ige_cp01h = '0;
    for (int k = 0; k < NI; k++) ige_cp01h = ige_cp01h | (igo_cp01h[k] ? IW'(k) : '0);
  end
  logic          igv_cp02h;          // a pulse caught
  logic [IW-1:0] igi_cp02h;          // its instance
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      igv_cp02h <= 1'b0;
      igi_cp02h <= '0;
    end else begin
      igv_cp02h <= |igo_cp01h;
      igi_cp02h <= ige_cp01h;
    end
  end
  logic [NI-1:0] pnd_cp02h, pnt_cp02h;   // each instance's request pending, and its two
  logic [NI-1:0] pns_cp02h;          // the request set now
  for (genvar k = 0; k < NI; k++) begin : g_pns
    assign pns_cp02h[k] = igv_cp02h & (igi_cp02h == IW'(k));
  end
  // The clear reads the own copy of the write go (gob), never the SRAM
  // pins' (swe): those carry only the macro's loads (NGD-8, eng_go_copy).
  logic [NI-1:0] pwr_cp02h;          // each instance written now
  for (genvar k = 0; k < NI; k++) begin : g_pwr
    assign pwr_cp02h[k] = gob_cp02h[k / NSL];
  end
  logic pnd_en_cp02h;
  assign pnd_en_cp02h = igv_cp02h | (|pnd_cp02h);
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      pnd_cp02h <= '0;
      pnt_cp02h <= '0;
    end else if (pnd_en_cp02h) begin
`ifdef CCV_MUT_ENG_INJ_HOLD
      pnd_cp02h <= pnd_cp02h | pns_cp02h;
`else
      pnd_cp02h <= pns_cp02h | (pnd_cp02h & ~pwr_cp02h);
`endif
      pnt_cp02h <= (pns_cp02h & {NI{ito_cp01h}}) | (~pns_cp02h & pnt_cp02h);
    end
  end
  // Each instance's flip: bit 0, and bit 1 with its two.
  logic [NI*SW-1:0] sfl_cp02h;
  for (genvar k = 0; k < NI; k++) begin : g_sfl
`ifdef CCV_MUT_ENG_INJ_ONE
    assign sfl_cp02h[k*SW +: SW] = SW'(pnd_cp02h[k]);
`else
    assign sfl_cp02h[k*SW +: SW] = SW'({pnd_cp02h[k] & pnt_cp02h[k], pnd_cp02h[k]});
`endif
  end
  for (genvar b = 0; b < NB; b++) begin : g_bank
    for (genvar i = 0; i < NSL; i++) begin : g_inst
      // go | rd, with go's !rd absorbed: the shorter cone (NGD-8).
`ifdef CCV_MUT_ENG_NO_BUSY
      assign sce_cp02h[b*NSL + i] = dgob_cp02h[NB + b] | drdb_cp02h[NB + b];
`elsif CCV_MUT_ENG_Q2_LATE
      assign sce_cp02h[b*NSL + i] = dgob_cp02h[NB + b] | drdb_cp02h[NB + b];
`else
      assign sce_cp02h[b*NSL + i] = (phb_cp02h[b] & !dbz_cp02h[NB + b]) | peb_cp02h[b] | drdb_cp02h[NB + b];
`endif
      assign swe_cp02h[b*NSL + i] = dgob_cp02h[NB + b];
      assign sad_cp02h[(b*NSL + i)*AW +: AW] = bad_cp02h[b*AW +: AW];
      assign swd_cp02h[(b*NSL + i)*SW +: SW] = sfl_cp02h[(b*NSL + i)*SW +: SW] ^
                                               (ee_cp02h ? enc_cp01h[i*SW +: SW] :
                                                (b == 0) ? wd0_cp02h[i*SW +: SW] : wd1_cp02h[i*SW +: SW]);
    end
  end
  // The SRAMs (MACRO-4; PI-28): one array gate a bank, clocking its NSL
  // instances (k 8, floor 50%). It opens on the edge after a bank's access
  // (bz: a read's data edge, a write's busy one) and whenever an access may
  // be decided in this bank: a slot held whose bank is b (a write; the head
  // is held, eng_mark_held) or the queue's head live with its next row in b
  // (a read). Every term comes from the module's own flops (CG-5), within
  // 8 NGD; it opens about 1.2x the bank's needed edges in medium. The
  // BIST, repair and scan pins are left at their tie-offs (mission mode)
  // until ccv_pca ports them up; test_en is tied off here, as DCU's.
  logic [NB-1:0] acg_en_cp02h;
  logic [NB-1:0] arr_clk;
  for (genvar b = 0; b < NB; b++) begin : g_acg
    logic [NS-1:0] swb_cp02h;        // the slots held whose bank is b
    assign swb_cp02h = sv_cp02h & (((pm_cp02h & pb_cp02h) | (~pm_cp02h & sb_cp02h)) ^ {NS{1'(b == 0)}});
    assign acg_en_cp02h[b] = bz_cp02h[b] | (|swb_cp02h) |
                             (qv_cp02h[0] & !ue_stop_cp02h & (rbk_cp02h == 1'(b))) | ee_cp02h;
    ccv_common_array_cg u_acg (.clk(pca_core_clk), .en(acg_en_cp02h[b]), .test_en(1'b0), .gclk(arr_clk[b]));
    for (genvar i = 0; i < NSL; i++) begin : g_sram
      ccv_common_sram_1rw #(.W(SW), .D(SD), .DATA_W(K), .ECC_K(K)) u_sram (
        .clk   (arr_clk[b]),
        .ce    (sce_cp02h[b*NSL + i]),
        .we    (swe_cp02h[b*NSL + i]),
        .addr  (sad_cp02h[(b*NSL + i)*AW +: AW]),
        .wdata (swd_cp02h[(b*NSL + i)*SW +: SW]),
        .rdata (srd_cp01h[(b*NSL + i)*SW +: SW]));
    end
    `CCV_ASSERT(eng_acg_ce, !(|sce_cp02h[b*NSL +: NSL]) || acg_en_cp02h[b])
  end

  // ---- The slots and their pointers ---------------------------------------
  logic [NS-1:0] pop_cp02h;          // the head written now
  assign pop_cp02h = hp_cp02h & {NS{go_cp02h | hd_cp02h}};
  // Q2's mark: as a direction-0 command lands, its warp's slots not placed,
  // the one landing with it included.
  logic [NS-1:0] pmn_cp02h;
  for (genvar j = 0; j < NS; j++) begin : g_pm
    // (Each side compared alone: a mux of the landing's warp and the
    // slot's would be the slot's D, and Yosys would merge the two.)
    // A dead slot (sdk) is never marked: it is dropped, never written, and
    // may be dropped (hd) unplaced as its warp's next command lands.
    logic ml_cp02h, ms_cp02h;        // landing, or held live, its warp's, not placed
    assign ml_cp02h = !rph_cp02h & (rpw_cp01h == cpw_cp01h);
    assign ms_cp02h = sv_cp02h[j] & !sk_cp02h[j] & !sdk_cp02h[j] & (sw_cp02h[j*WW +: WW] == cpw_cp01h);
    assign pmn_cp02h[j] = c0_cp01h & (ld_cp02h[j] ? ml_cp02h : ms_cp02h);
  end
  // Each slot's place known, and its bank: at the landing, from the table
  // or the capture; as Q2 marks it, from the command on the wire.
  // Q2's bank is flopped from the wire every cycle (pb, read only under
  // the mark), and kept in sb from the cycle after.
  logic [NS-1:0] skn_cp02h, pbn_cp02h;
  for (genvar j = 0; j < NS; j++) begin : g_sk
    assign skn_cp02h[j] = ld_cp02h[j] ? rph_cp02h : sk_cp02h[j] & !pop_cp02h[j];
    assign pbn_cp02h[j] = ld_cp02h[j] ? rbank(cpp_cp01h, rpr_cp01h) :
                                        rbank(cpp_cp01h, sr_cp02h[j*WR +: WR]);
  end
  // Q2's mark reaches sk through pm, a flop it already has: the mark's
  // compare against the port's warp (cp) feeds pm's D and no other
  // (NGD-3), and sk is the two ORed (sk' = skn | pmn as before).
  assign sk_cp02h = skr_cp02h | pm_cp02h;
  logic wp_en_cp01h, hp_en_cp02h;
  assign wp_en_cp01h = rl_cp01h & !ee_cp02h;
  assign hp_en_cp02h = go_cp02h | hd_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      sv_cp02h <= '0;
      skr_cp02h <= '0;
      skro_cp02h <= '0;
      pm_cp02h  <= '0;
      pmo_cp02h <= '0;
    end else begin
      sv_cp02h  <= (sv_cp02h & ~pop_cp02h) | ld_cp02h;
      skr_cp02h <= skn_cp02h;
      skro_cp02h <= skn_cp02h;
      pm_cp02h  <= pmn_cp02h;
      pmo_cp02h <= pmn_cp02h;
    end
  end
  always_ff @(posedge pca_core_clk) begin
    pb_cp02h  <= pbn_cp02h;
    pbo_cp02h <= pbn_cp02h;
  end
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h)         wp_cp02h <= NS'(1);
    else if (wp_en_cp01h) wp_cp02h <= {wp_cp02h[NS-2:0], wp_cp02h[NS-1]};
  end
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      hp_cp02h   <= NS'(1);
      hpo_cp02h  <= NS'(1);
      hpb0_cp02h <= NS'(1);
      hpb1_cp02h <= NS'(1);
      hpa_cp02h  <= NS'(1);
      hpl_cp02h  <= NS'(1);
    end else if (hp_en_cp02h) begin
      hp_cp02h   <= {hp_cp02h[NS-2:0], hp_cp02h[NS-1]};
      hpo_cp02h  <= {hpo_cp02h[NS-2:0], hpo_cp02h[NS-1]};
      hpb0_cp02h <= {hpb0_cp02h[NS-2:0], hpb0_cp02h[NS-1]};
      hpb1_cp02h <= {hpb1_cp02h[NS-2:0], hpb1_cp02h[NS-1]};
      hpa_cp02h  <= {hpa_cp02h[NS-2:0], hpa_cp02h[NS-1]};
      hpl_cp02h  <= {hpl_cp02h[NS-2:0], hpl_cp02h[NS-1]};
    end
  end
  // The landing row's dead bit, |(rpo & dn), with c0 (the credit pulse's
  // cone) taken last: rpo is one-hot, so ~c0h's bit is c0 at rpw == cpw
  // (NGD-7: u_ccr's pulse is copied out to ccr and must reach sdk in 12).
  logic ldd_cp02h;
  assign ldd_cp02h = |(rpo_cp01h & (dm_cp02h | klm_cp01h)) & !(c0_cp01h & (rpw_cp01h == cpw_cp01h));
  `CCV_ASSERT(eng_ldd, ldd_cp02h == |(rpo_cp01h & dn_cp02h))
  for (genvar j = 0; j < NS; j++) begin : g_slot
    // The dead bit: at the landing, the warp's in dn; then any kill of it.
    logic sdk_en_cp02h, sdk_h_cp02h;
    assign sdk_en_cp02h = ld_cp02h[j] | kl_cp01h;
`ifdef CCV_MUT_ENG_KILL_HELD_LIVE
    // Mutation control (fv_eng FV_KILL, write_live): a kill misses the
    // rows already held, which are then written.
    assign sdk_h_cp02h = sdk_cp02h[j];
`else
    assign sdk_h_cp02h = sdk_cp02h[j] | |(klm_cp01h & (NW'(1) << sw_cp02h[j*WW +: WW]));
`endif
    always_ff @(posedge pca_core_clk) begin
      if (rst_r01h)          sdk_cp02h[j] <= 1'b0;
      else if (sdk_en_cp02h) sdk_cp02h[j] <= ld_cp02h[j] ? ldd_cp02h : sdk_h_cp02h;
    end
    // The row: its data, warp and row behind its landing.
    logic sd_en_cp02h;
    assign sd_en_cp02h = ld_cp02h[j];
    always_ff @(posedge pca_core_clk) begin
      if (sd_en_cp02h) begin
        sd_cp02h[j*NSL*SW +: NSL*SW] <= enc_cp01h;
        sw_cp02h[j*WW +: WW]         <= rpw_cp01h;
        sr_cp02h[j*WR +: WR]         <= rpr_cp01h;
      end
    end
    // The address: at the landing, or from the capture after Q2's mark.
    logic sa_en_cp02h;
    assign sa_en_cp02h = ld_cp02h[j] | pm_cp02h[j];
    always_ff @(posedge pca_core_clk) begin
      if (sa_en_cp02h) begin
        sa_cp02h[j*AW +: AW] <= ld_cp02h[j] ? raddr(rpp_cp02h, rpr_cp01h) :
                                              raddr(cmp_cp02h, sr_cp02h[j*WR +: WR]);
        sb_cp02h[j]          <= ld_cp02h[j] ? rbank(rpp_cp02h, rpr_cp01h) : pb_cp02h[j];
        sbo_cp02h[j]         <= ld_cp02h[j] ? rbank(rpp_cp02h, rpr_cp01h) : pb_cp02h[j];
      end
    end
  end

  // ---- The restore queue's register (step 2) -------------------------------
  // A direction-1 command lands into the first free entry; with a pop, the
  // entries shift down and it lands behind the last. RAU's bound keeps the
  // queue from overflowing (eng_q_room).
  logic ins_cp02h;                   // a direction-1 command landing now, its warp not dead
  // (dn, a direction-1 landing taking out nothing: the port's warp and the
  // mask arrive late, so one mux on the warp, NGD-3.)
  assign ins_cp02h = cl_cp01h & cpd_cp01h & !(|((dm_cp02h | klm_cp01h) & cpo_cp01h));
  logic go_m_cp02h;                  // ccv_pca_rcu_mig's send decision (u_msrc)
  logic [WW-1:0] t4w_cp02h;          // the s+4 read's warp (below)
  logic ue_now_cp02h;                // a ue at s+4 (below)
  logic uek_now_cp02h;               // a live read's ue at s+4 (below)
  logic d4_cp02h;                    // the s+4 read is dead, from K+2 (below)
  logic qpop_cp02h;                  // the reader leaves the queue
  logic qpu_cp02h;                   // ... on its ue
  // The compare reads its own copy of the s+4 warp (t4wc, kept): t4w's
  // fanout would sit at the head of the compaction's path to the RF's
  // read address (NGD-1).
  (* keep *) logic [WW-1:0] t4wc_cp02h;
  assign qpu_cp02h  = ue_now_cp02h & !d4_cp02h & qv_cp02h[0] & (q0w_cp02h == t4wc_cp02h);
  assign qpop_cp02h = (rd_cp02h & rn_cp02h[WR-1]) | qpu_cp02h;
  logic [NQ-1:0]    qvn_cp02h;
  logic [NQ*WW-1:0] qwn_cp02h;
  logic [NQ*WP-1:0] qpn_cp02h;
  // The kill's compaction (K+2, kmv): the mask's warps leave the queue (the
  // reader's with them, which restarts at row 0 with the next), the rest
  // move down in order, and a landing goes behind them. Each entry that
  // stays moves to the count of those staying below it. The read is in the
  // kill's bubble at K+2 (kbb, eng_kill_rd), so only a ue pops here: the
  // read's decision stays off the compaction (NGD-1).
  // The ue's pop arrives late (the s+4 compare), so it stays off the
  // prefix counts (NGD-1): entries 1 up compact among themselves (c1, n1),
  // and entry 0's stay, the pop's AND, only picks at the end whether they
  // land a slot up behind it or from slot 0.
  localparam int QC = $clog2(NQ + 1);
  logic [NQ-1:0]    qs_cp02h;        // the entries that stay
  logic             qs0b_cp02h;      // entry 0 stays the mask (before a pop)
  logic [NQ*QC-1:0] qcn_cp02h;       // per entry above 0, those above 0 staying below it
  logic [QC-1:0]    qns_cp02h;       // those above 0 staying
  logic kd0_cp02h;                   // the reader's entry leaves (with no pop)
  for (genvar j = 0; j < NQ; j++) begin : g_qs
    logic km_cp02h;                  // the mask takes this entry's warp
    assign km_cp02h = |(kmm_cp02h & (NW'(1) << qw_cp02h[j*WW +: WW]));
    if (j == 0) begin : g_0
      assign qs0b_cp02h  = qv_cp02h[0] & !km_cp02h;
      assign qs_cp02h[0] = qs0b_cp02h & !qpu_cp02h;
    end else begin : g_n
      assign qs_cp02h[j] = qv_cp02h[j] & !km_cp02h;
    end
  end
  always_comb begin
    qns_cp02h = '0;
    qcn_cp02h[0 +: QC] = '0;
    for (int j = 1; j < NQ; j++) begin
      qcn_cp02h[j*QC +: QC] = qns_cp02h;
      qns_cp02h = qns_cp02h + QC'(qs_cp02h[j]);
    end
  end
  assign kd0_cp02h = kmv_cp02h & qv_cp02h[0] & !qs_cp02h[0];
  // Entries 1 up, compacted from slot 0 (a slot NQ - 1 is never filled).
  logic [NQ-1:0]    qas_cp02h;
  logic [NQ*WW-1:0] qaw_cp02h;
  logic [NQ*WP-1:0] qap_cp02h;
  for (genvar i = 0; i < NQ; i++) begin : g_qa
    always_comb begin
      qas_cp02h[i]           = 1'b0;
      qaw_cp02h[i*WW +: WW]  = '0;
      qap_cp02h[i*WP +: WP]  = '0;
      for (int j = i + 1; j < NQ; j++) begin
        qas_cp02h[i]          = qas_cp02h[i] | (qs_cp02h[j] & (qcn_cp02h[j*QC +: QC] == QC'(i)));
        qaw_cp02h[i*WW +: WW] = qaw_cp02h[i*WW +: WW] |
                                ({WW{qs_cp02h[j] & (qcn_cp02h[j*QC +: QC] == QC'(i))}} & qw_cp02h[j*WW +: WW]);
        qap_cp02h[i*WP +: WP] = qap_cp02h[i*WP +: WP] |
                                ({WP{qs_cp02h[j] & (qcn_cp02h[j*QC +: QC] == QC'(i))}} & qp_cp02h[j*WP +: WP]);
      end
    end
  end
  logic [NQ-1:0]    qks_cp02h;       // the entries staying that land at i
  logic [NQ-1:0]    qik_cp02h;       // the landing goes to i
  logic [NQ*WW-1:0] qkw_cp02h;
  logic [NQ*WP-1:0] qkp_cp02h;
  for (genvar i = 0; i < NQ; i++) begin : g_qk
    logic ik_cp02h, ia_cp02h, ib_cp02h;   // the landing goes here; with 0 staying, or not
    logic             ss_cp02h;           // a staying entry lands here
    logic [WW-1:0]    sw_cp02h;
    logic [WP-1:0]    sp_cp02h;
    assign ib_cp02h = qns_cp02h == QC'(i);
    if (i == 0) begin : g_0
      assign ia_cp02h = 1'b0;
      assign ss_cp02h = qs_cp02h[0] | qas_cp02h[0];
      assign sw_cp02h = qs_cp02h[0] ? qw_cp02h[0 +: WW] : qaw_cp02h[0 +: WW];
      assign sp_cp02h = qs_cp02h[0] ? qp_cp02h[0 +: WP] : qap_cp02h[0 +: WP];
    end else begin : g_n
      assign ia_cp02h = qns_cp02h == QC'(i - 1);
      assign ss_cp02h = qs_cp02h[0] ? qas_cp02h[i - 1] : qas_cp02h[i];
      assign sw_cp02h = qs_cp02h[0] ? qaw_cp02h[(i - 1)*WW +: WW] : qaw_cp02h[i*WW +: WW];
      assign sp_cp02h = qs_cp02h[0] ? qap_cp02h[(i - 1)*WP +: WP] : qap_cp02h[i*WP +: WP];
    end
    assign ik_cp02h = qs_cp02h[0] ? ia_cp02h : ib_cp02h;
    assign qik_cp02h[i] = ik_cp02h;
    assign qks_cp02h[i] = ss_cp02h;
    assign qkw_cp02h[i*WW +: WW] = sw_cp02h | ({WW{cl_cp01h & ik_cp02h}} & cpw_cp01h);
    assign qkp_cp02h[i*WP +: WP] = sp_cp02h | ({WP{cl_cp01h & ik_cp02h}} & cpp_cp01h);
  end
  for (genvar j = 0; j < NQ; j++) begin : g_q
    logic up_cp02h, nv_cp02h, ff_cp02h, ih_cp02h, qva_cp02h, qvb_cp02h;
    assign up_cp02h = (j + 1 < NQ) ? qv_cp02h[(j + 1) % NQ] : 1'b0;   // the entry above
    assign nv_cp02h = (j > 0) ? qv_cp02h[(j + NQ - 1) % NQ] : 1'b1;   // the entry below
    // The first free entry after this cycle's pop. Every landing writes its
    // warp and place there, a direction-0 one too: only the valid reads the
    // direction, so the data's mux and enable stay off the port's payload.
    assign ff_cp02h = qpop_cp02h ? (qv_cp02h[j] & !up_cp02h) : (!qv_cp02h[j] & nv_cp02h);
    assign ih_cp02h = cl_cp01h & ff_cp02h;
    // The landing's ins arrives last (the port's warp, the kill's mask): an
    // AND-OR after the kill's and the pop's muxes (NGD-3).
    assign qva_cp02h = kmv_cp02h ? qks_cp02h[j] : (qpop_cp02h ? up_cp02h : qv_cp02h[j]);
    assign qvb_cp02h = kmv_cp02h ? qik_cp02h[j] : ff_cp02h;
    assign qvn_cp02h[j] = qva_cp02h | (ins_cp02h & qvb_cp02h);
    assign qwn_cp02h[j*WW +: WW] = kmv_cp02h ? qkw_cp02h[j*WW +: WW] : ih_cp02h ? cpw_cp01h :
                                   qpop_cp02h ? qw_cp02h[((j + 1) % NQ)*WW +: WW] : qw_cp02h[j*WW +: WW];
    assign qpn_cp02h[j*WP +: WP] = kmv_cp02h ? qkp_cp02h[j*WP +: WP] : ih_cp02h ? cpp_cp01h :
                                   qpop_cp02h ? qp_cp02h[((j + 1) % NQ)*WP +: WP] : qp_cp02h[j*WP +: WP];
  end
  logic q_en_cp02h;
  assign q_en_cp02h = cl_cp01h | qpop_cp02h | kmv_cp02h;
  // The RF read's place, entry 0's: copies, one an RF.
  (* keep *) logic [NRF*WP-1:0] rra_q_cp03h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      qv_cp02h  <= '0;
      qvo_cp02h <= 1'b0;
    end else if (q_en_cp02h) begin
      qv_cp02h  <= qvn_cp02h;
      qvo_cp02h <= qvn_cp02h[0];
    end
  end
  always_ff @(posedge pca_core_clk) begin
    if (q_en_cp02h) begin
      qw_cp02h    <= qwn_cp02h;
      qp_cp02h    <= qpn_cp02h;
      q0o_cp02h   <= qpn_cp02h[0 +: WP];
      rra_q_cp03h <= {NRF{qpn_cp02h[0 +: WP]}};
    end
  end
  // The reader's next row.
  logic rn_en_cp02h;
  // (No read at kmv, the kill's bubble: there the reader holds, or
  // restarts if the kill took its entry.)
  assign rn_en_cp02h = rd_cp02h | qpop_cp02h | kmv_cp02h;
  logic rnz_cp02h;                   // the reader restarts
`ifdef CCV_MUT_ENG_KILL_NO_RESTART
  assign rnz_cp02h = qpop_cp02h;   // mutant: the reader runs on past a kill of its entry
`else
  assign rnz_cp02h = qpop_cp02h | kd0_cp02h;
`endif
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      rn_cp02h  <= '0;
      rno_cp02h <= '0;
      rz_cp02h  <= 1'b1;
    end else if (rn_en_cp02h) begin
      rn_cp02h  <= rnz_cp02h ? '0 : rn_cp02h + WR'(rd_cp02h);
      rno_cp02h <= rnz_cp02h ? '0 : rn_cp02h + WR'(rd_cp02h);
      rz_cp02h  <= rnz_cp02h | (rz_cp02h & !rd_cp02h);   // rn + 1 is never 0: only the pop wraps it
    end
  end
  // The RF read (RF read at s+1, its word held from s+2): row 0's read
  // enables every RF a cycle later; a copy an RF.
  (* keep *) logic [NRF-1:0] rre_q_cp03h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) rre_q_cp03h <= '0;
    else          rre_q_cp03h <= {NRF{rd_cp02h & rz_cp02h}};
  end

  // ---- The divergence RFs (MACRO-4; WA re:PI-28, ruling A) -----------------
  // NRF register files hold a parked warp's divergence state at its place,
  // written by the landing (below) at L+1 and read by row 0's read. One
  // array gate clocks all five (k 5, floor 60.7%), open only on an edge an
  // RF samples: a write's (div_cs, the landing's decision cycle) or a
  // read's (rre_q). An RF needs no edge after its access (its rdata holds),
  // so the enable is the accesses alone, from the module's own flops (CG-5).
  // test_en and the BIST, repair and scan pins are left at their tie-offs
  // until ccv_pca ports them up, as the SRAMs'.
  logic rcg_en_cp03h;
  assign rcg_en_cp03h = div_cs_cp02h | rre_q_cp03h[0];
  logic rf_clk;
  ccv_common_array_cg u_rcg (.clk(pca_core_clk), .en(rcg_en_cp03h), .test_en(1'b0), .gclk(rf_clk));
  /* verilator lint_off UNUSEDSIGNAL */
  logic [NRF*RFW-1:0] rfd_cp01h;     // held from s+2; the last beat's top bits pad
  /* verilator lint_on UNUSEDSIGNAL */
  for (genvar i = 0; i < NRF; i++) begin : g_rf
    ccv_common_rf_1r1w #(.W(RFW), .D(ccv_params_pkg::CCV_PCA_PLACES)) u_rf (
      .clk   (rf_clk),
      .re    (rre_q_cp03h[i]),
      .raddr (rra_q_cp03h[i*WP +: WP]),
      .rdata (rfd_cp01h[i*RFW +: RFW]),
      .we    (div_we_cp02h & div_bnh_cp02h[i]),
      .waddr (div_wa_cp02h),
      .wdata (div_cd_cp02h));
  end
  `CCV_ASSERT(eng_rcg_rf, !(div_we_cp02h || rre_q_cp03h[0]) || rcg_en_cp03h)

  // R9's count: the cycles the receive head has been writable and not
  // written, to 5; and its bank.
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      wc_cp02h  <= '0;
      wc5_cp02h <= 1'b0;
      wc5o_cp02h <= 1'b0;
    end else begin
      // (hk is 0 in the kill's bubble and for a dead head: the wait restarts.)
      wc_cp02h  <= !(hk_cp02h & !go_cp02h) ? 3'd0 : (wc_cp02h == 3'd5) ? 3'd5 : wc_cp02h + 3'd1;
      wc5_cp02h <= hk_cp02h & !go_cp02h & wc_cp02h[2];   // from 4 or 5 to 5
      wc5o_cp02h <= hk_cp02h & !go_cp02h & wc_cp02h[2];
    end
  end
  always_ff @(posedge pca_core_clk) begin
    hbq_cp02h  <= hb_cp02h;
    hbqo_cp02h <= hb_cp02h;
  end

  // ---- The read pipe: s+1 .. s+4 -------------------------------------------
  // A read's valid moves a stage a cycle; a ue at s+4 drops every read in
  // flight (F4). Each stage's tag {warp, row, bank} follows its valid,
  // with the place, for the ECC event's row.
  logic [WR-1:0] t1r_cp02h, t2r_cp02h, t3r_cp02h, t4r_cp02h;
  logic [WW-1:0] t1w_cp02h, t2w_cp02h, t3w_cp02h;
  logic [WP-1:0] t1p_cp02h, t2p_cp02h, t3p_cp02h, t4p_cp02h;
  logic          t1b_cp02h, t2b_cp02h, t3b_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      v1_cp02h <= 1'b0;
      v2_cp02h <= 1'b0;
      v3_cp02h <= 1'b0;
      v4_cp02h <= 1'b0;
    end else begin
      v1_cp02h <= rd_cp02h & !uek_now_cp02h;
      v2_cp02h <= v1_cp02h & !uek_now_cp02h;
      v3_cp02h <= v2_cp02h & !uek_now_cp02h;
      v4_cp02h <= v3_cp02h & !uek_now_cp02h;
    end
  end
  logic t1_en_cp02h, t2_en_cp02h, t3_en_cp02h, t4_en_cp02h;
  assign t1_en_cp02h = rd_cp02h;
  assign t2_en_cp02h = v1_cp02h;
  assign t3_en_cp02h = v2_cp02h;
  assign t4_en_cp02h = v3_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (t1_en_cp02h) {t1w_cp02h, t1r_cp02h, t1b_cp02h, t1p_cp02h} <= {q0w_cp02h, rn_cp02h, rbk_cp02h, q0p_cp02h};
  end
  always_ff @(posedge pca_core_clk) begin
    if (t2_en_cp02h) {t2w_cp02h, t2r_cp02h, t2b_cp02h, t2p_cp02h} <= {t1w_cp02h, t1r_cp02h, t1b_cp02h, t1p_cp02h};
  end
  always_ff @(posedge pca_core_clk) begin
    if (t3_en_cp02h) {t3w_cp02h, t3r_cp02h, t3b_cp02h, t3p_cp02h} <= {t2w_cp02h, t2r_cp02h, t2b_cp02h, t2p_cp02h};
  end
  always_ff @(posedge pca_core_clk) begin
    if (t4_en_cp02h) {t4w_cp02h, t4wc_cp02h, t4r_cp02h, t4p_cp02h} <= {t3w_cp02h, t3w_cp02h, t3r_cp02h, t3p_cp02h};
  end
  // The s+3 and s+4 reads' warps, one-hot, so the kill's mask landing at
  // s+3 or s+4 is an AND-OR, not a mux on the warp (the mask arrives late:
  // NGD-3).
  logic [NW-1:0] t3h_cp02h, t4h_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (t3_en_cp02h) t3h_cp02h <= NW'(1) << t2w_cp02h;
  end
  always_ff @(posedge pca_core_clk) begin
    if (t4_en_cp02h) t4h_cp02h <= t3h_cp02h;
  end
  // The kill's dead reads (the model's KillDrop): a read in the pipe when
  // its warp's kill lands (klm, at K+1) is dead from then on. It moves on
  // as any read, but sends nothing, spends no credit and its ue stops
  // nothing; its ECC events still count. No read goes at K+1 or K+2 (kbb)
  // and the queue drops the warp at K+2, so klm along the pipe is the only
  // source. d3k and d4k are the s+3 and s+4 reads' bits with this cycle's klm.
  logic d2_cp02h, d3_cp02h, d3k_cp02h, d4k_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      d2_cp02h <= 1'b0;
      d3_cp02h <= 1'b0;
      d4_cp02h <= 1'b0;
    end else begin
      d2_cp02h <= v1_cp02h & (|(klm_cp01h & (NW'(1) << t1w_cp02h)));
      d3_cp02h <= v2_cp02h & (d2_cp02h | (|(klm_cp01h & (NW'(1) << t2w_cp02h))));
      d4_cp02h <= v3_cp02h & d3k_cp02h;
    end
  end
  assign d3k_cp02h = d3_cp02h | (|(klm_cp01h & t3h_cp02h));
  assign d4k_cp02h = d4_cp02h | (|(klm_cp01h & t4h_cp02h));

  // The word read: the macro holds rdata from s+2, and its bank's word
  // is flopped at s+2's end (w3), then moves with its read to s+4 (w4).
  // So no bank mux sits between the word's flops and the syndrome.
  logic [NSL*SW-1:0] w3_cp02h, w4_cp02h;
  logic w3_en_cp02h, w4_en_cp02h;
  assign w3_en_cp02h = v2_cp02h;
  assign w4_en_cp02h = v3_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (w3_en_cp02h) w3_cp02h <= t2b_cp02h ? srd_cp01h[NSL*SW +: NSL*SW] : srd_cp01h[0 +: NSL*SW];
  end
  always_ff @(posedge pca_core_clk) begin
    if (w4_en_cp02h) w4_cp02h <= w3_cp02h;
  end
  // s+3: the syndrome, flopped (option A).
  logic [NSL*R-1:0] synn_cp02h, syn_cp02h;
  for (genvar i = 0; i < NSL; i++) begin : g_syn
    ccv_common_secded_syn #(.K(K)) u_syn (
`ifdef CCV_MUT_ENG_SYN_BANK
      // Mutation control: the syndrome from the other bank's word.
      .data (w4_cp02h[i*SW +: K]),
      .chk  (w4_cp02h[i*SW + K +: R]),
`else
      .data (w3_cp02h[i*SW +: K]),
      .chk  (w3_cp02h[i*SW + K +: R]),
`endif
      .syn  (synn_cp02h[i*R +: R])
    );
  end
  // A double error's syndrome: nonzero, of even weight. Every column of
  // the code has odd weight, so the syndrome's parity is the word's own,
  // taken from the word beside the syndrome rather than after it. The
  // stop's early half, flopped with the syndrome so the stop at s+4 is a
  // flop's.
  logic [NSL-1:0] pden_cp02h;
  for (genvar i = 0; i < NSL; i++) begin : g_pde
    assign pden_cp02h[i] = (synn_cp02h[i*R +: R] != '0) & !(^w3_cp02h[i*SW +: SW]);
  end
  logic pde_cp02h;
  logic syn_en_cp02h;
  assign syn_en_cp02h = v3_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (syn_en_cp02h) begin
      syn_cp02h <= synn_cp02h;
      pde_cp02h <= |pden_cp02h;
    end
  end
  // s+4: the fix, per slice.
  logic [WDAT-1:0] q4_cp02h;
  logic [NSL-1:0]  sec_cp02h, ded_cp02h;
  for (genvar i = 0; i < NSL; i++) begin : g_fix
    ccv_common_secded_fix #(.K(K)) u_fix (
      .data (w4_cp02h[i*SW +: K]),
`ifdef CCV_MUT_ENG_ECC_FIX_LATE
      // Mutation control: the fix from this cycle's syndrome, a stage late.
      .syn  (synn_cp02h[i*R +: R]),
`else
      .syn  (syn_cp02h[i*R +: R]),
`endif
      .q    (q4_cp02h[i*K +: K]),
      .sec  (sec_cp02h[i]),
      .ded  (ded_cp02h[i])
    );
  end
  assign ue_now_cp02h = v4_cp02h & pde_cp02h;
  // A dead read's ue stops nothing (the model's check counts it, and the
  // ECC events below take the unmasked ue).
  assign uek_now_cp02h = ue_now_cp02h & !d4k_cp02h;
  // The stop: from the cycle after the ue's s+4, nothing is read or sent.
  // A ue of three or more bits in a slice (an odd syndrome no column
  // matches) the fix calls ded too; it stops a cycle later, its row and
  // the next sent (no model case: the model flips at most two a slice).
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      ue_stop_cp02h <= 1'b0;
      ueso_cp02h    <= 1'b0;
    end else begin
      ue_stop_cp02h <= ue_stop_cp02h | uek_now_cp02h | (v4_cp02h & !d4k_cp02h & (|ded_cp02h));
      ueso_cp02h    <= ue_stop_cp02h | uek_now_cp02h | (v4_cp02h & !d4k_cp02h & (|ded_cp02h));
    end
  end
  // The ECC events, in ccv_common_err's form (its lead at t, its payload
  // at t+1). The lead, per bank, is a read of the bank at s+4 (el: v4's D
  // by the bank; elo its copy for the port, NGD-7); the payload, the cycle
  // after the fix: each instance's flag, an error in its slice of a read
  // of its bank (a dead read's too: its events count), and per slice the
  // ue, the syndrome and the read's row, under the lead.
  logic [NB-1:0] el_cp02h, eln_cp02h;
  (* keep *) logic [NB-1:0] elo_cp03h;
  (* keep *) logic [NI-1:0] ev_q_cp03h;
  for (genvar b = 0; b < NB; b++) begin : g_eln
    assign eln_cp02h[b] = v3_cp02h & !uek_now_cp02h & (t3b_cp02h == 1'(b));
  end
  logic [NI-1:0] evn_cp02h;
  for (genvar b = 0; b < NB; b++) begin : g_evn
`ifdef CCV_MUT_ENG_ECC_BANK
    // Mutation control: the flag on the other bank's instances.
    assign evn_cp02h[b*NSL +: NSL] = {NSL{el_cp02h[NB-1-b]}} & (sec_cp02h | ded_cp02h);
`else
    assign evn_cp02h[b*NSL +: NSL] = {NSL{el_cp02h[b]}} & (sec_cp02h | ded_cp02h);
`endif
  end
  logic ev_en_cp02h;
  assign ev_en_cp02h = v3_cp02h | (|el_cp02h) | (|ev_q_cp03h);
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      el_cp02h   <= '0;
      elo_cp03h  <= '0;
      ev_q_cp03h <= '0;
    end else if (ev_en_cp02h) begin
      el_cp02h   <= eln_cp02h;
      elo_cp03h  <= eln_cp02h;
      ev_q_cp03h <= evn_cp02h;
    end
  end
  (* keep *) logic [NSL-1:0]   eu_q_cp03h;
  (* keep *) logic [AW-1:0]    er_q_cp03h;
  (* keep *) logic [NSL*R-1:0] es_q_cp03h;
  // The payload is read only under a flag, and a flag is a lead with a
  // nonzero syndrome (sec | ded is |syn), so it loads only on an error: on
  // every lead it would change on half the reads (the row) and hold zeros.
  logic ep_en_cp02h;
  assign ep_en_cp02h = (|el_cp02h) & (|syn_cp02h);
  always_ff @(posedge pca_core_clk) begin
    if (ep_en_cp02h) begin
      eu_q_cp03h <= ded_cp02h;
`ifdef CCV_MUT_ENG_ECC_ROW
      // Mutation control: the row of the read a stage behind.
      er_q_cp03h <= raddr(t3p_cp02h, t3r_cp02h);
`else
      er_q_cp03h <= raddr(t4p_cp02h, t4r_cp02h);
`endif
      es_q_cp03h <= syn_cp02h;
    end
  end
  assign ecl_cp03h = elo_cp03h;
  assign ecv_cp03h = ev_q_cp03h;
  assign ecu_cp03h = eu_q_cp03h;
  assign eca_cp03h = er_q_cp03h;
  assign ecs_cp03h = es_q_cp03h;

  // ---- The skid: two rows -------------------------------------------------
  // The s+4 row not sent this cycle waits here; credits go to the skid's
  // head first (B2). pos is where a row pushed now goes.
  logic [WDAT-1:0] e0d_cp02h, e1d_cp02h;
  logic [WW-1:0]   e0w_cp02h, e1w_cp02h;
  logic [WR-1:0]   e0r_cp02h, e1r_cp02h;
  logic [1:0] pos_cp02h, scqn_cp02h;
  assign pos_cp02h  = scq_cp02h - 2'(sko_cp02h);
  assign scqn_cp02h = uek_now_cp02h ? 2'd0 : pos_cp02h + 2'(ski_cp02h);
  // The entries' enables and the shift drive a row's width each, so they
  // are flops, loaded with next cycle's value from next cycle's v4, mpo,
  // sel and scq (NGD-3: a wide fanout from logic, which synthesis shares
  // with B1's, is too deep). eng_skid_en holds them to this cycle's.
  logic e0_en_cp02h, e1_en_cp02h, sh_cp02h;
  logic skin_cp02h, skon_cp02h, shn_cp02h, e0n_cp02h, e1n_cp02h;
  logic [1:0] posn_cp02h;
  assign skon_cp02h = go_m_cp02h & (scqn_cp02h != 2'd0);
  assign skin_cp02h = v3_cp02h & !uek_now_cp02h & !(go_m_cp02h & (scqn_cp02h == 2'd0));
  assign posn_cp02h = scqn_cp02h - 2'(skon_cp02h);
  assign shn_cp02h  = skon_cp02h & (scqn_cp02h == 2'd2);
  assign e0n_cp02h  = (skin_cp02h & (posn_cp02h == 2'd0)) | shn_cp02h;
  assign e1n_cp02h  = skin_cp02h & (posn_cp02h == 2'd1);
  (* keep *) logic e0q_cp02h, e1q_cp02h, shq_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      e0q_cp02h <= 1'b0;
      e1q_cp02h <= 1'b0;
      shq_cp02h <= 1'b0;
    end else begin
      e0q_cp02h <= e0n_cp02h;
      e1q_cp02h <= e1n_cp02h;
      shq_cp02h <= shn_cp02h;
    end
  end
  assign sh_cp02h    = shq_cp02h;
  assign e0_en_cp02h = e0q_cp02h;
  assign e1_en_cp02h = e1q_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (e0_en_cp02h) begin
      e0d_cp02h <= sh_cp02h ? e1d_cp02h : q4_cp02h;
      e0w_cp02h <= sh_cp02h ? e1w_cp02h : t4w_cp02h;
      e0r_cp02h <= sh_cp02h ? e1r_cp02h : t4r_cp02h;
    end
  end
  always_ff @(posedge pca_core_clk) begin
    if (e1_en_cp02h) begin
      e1d_cp02h <= q4_cp02h;
      e1w_cp02h <= t4w_cp02h;
      e1r_cp02h <= t4r_cp02h;
    end
  end
  // Each skid row's dead bit, loaded with it and taking each cycle's klm
  // (two flops, outside the gates: their D reads klm every cycle).
  logic ed0_cp02h, ed1_cp02h, ed0n_cp02h, ed1n_cp02h;
  assign ed1n_cp02h = e1_en_cp02h ? d4k_cp02h :
                                    (ed1_cp02h | (|(klm_cp01h & (NW'(1) << e1w_cp02h))));
  assign ed0n_cp02h = sh_cp02h    ? (ed1_cp02h | (|(klm_cp01h & (NW'(1) << e1w_cp02h)))) :
                      e0_en_cp02h ? d4k_cp02h :
                                    (ed0_cp02h | (|(klm_cp01h & (NW'(1) << e0w_cp02h))));
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      ed0_cp02h <= 1'b0;
      ed1_cp02h <= 1'b0;
    end else begin
      ed0_cp02h <= ed0n_cp02h;
      ed1_cp02h <= ed1n_cp02h;
    end
  end
  // sel: the row sent next comes from the pipe (the skid is empty); selp
  // its copy for the payload's mux.
  (* keep *) logic selp_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      scq_cp02h  <= '0;
      sel_cp02h  <= 1'b1;
      selp_cp02h <= 1'b1;
    end else begin
      scq_cp02h  <= scqn_cp02h;
      sel_cp02h  <= scqn_cp02h == 2'd0;
      selp_cp02h <= scqn_cp02h == 2'd0;
    end
  end

  // ---- ccv_pca_rcu_mig: the rows out (COMB, a no-flop end) ----------------
  // Decided a cycle ahead: next cycle's row is the skid's head, or the
  // s+3 read reaching s+4. The sending end is this module's own, as
  // ccv_common_cr_src's FLOPPED 0 is (cr_go.ngd.json): the count's register
  // {ok, thr, count} here, its next value ccv_common_cr_nxt's, the decision
  // cr_go's COMB on a count one send late (below); the valid and the
  // payload, loaded with the valid,
  // this module's flops. So B1 and B3 read the counters as this module's
  // own flops.
  localparam int MCW = $clog2(NS + 1);
  logic m_want_cp02h;
  assign m_want_cp02h = (scqn_cp02h != 2'd0) | v3_cp02h;
  // The counter spends last cycle's send (mgs), so the send (its late
  // stall, and the credit) reaches no adder: the count is one send late,
  // and a credit is there while the count less that send is not 0 (its
  // thr, at 2, or its ok and no send), or one lands now (COMB).
  logic [MCW+1:0] mcr_cp02h, mcd_cp02h, mcr_rst_cp02h;   // {ok, thr (two), count}
  logic           m_inr_cp02h;
  ccv_common_cr_nxt #(.DEPTH(NS), .SPEND_W(1), .CRED_W(1), .REFUND_W(0), .NTHR(1),
                      .THRESH(16'd2), .LATE_COUNT(1'b0)) u_mnxt (
    .count_q   (mcr_cp02h[MCW-1:0]),
    .ok_q      (mcr_cp02h[MCW+1]),
    .spend_n   (mgs_cp02h),
    .credit_in (mocr_cp01h),
    .refund_n  (1'b0),
    .d         (mcd_cp02h),
    .rst_d     (mcr_rst_cp02h),
    .in_range  (m_inr_cp02h)
  );
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) mcr_cp02h <= mcr_rst_cp02h;
    else          mcr_cp02h <= mcd_cp02h;
  end
  assign mcnt_cp02h = 3'(mcr_cp02h[MCW-1:0]);
`ifdef CCV_MUT_ENG_KILL_LATE_STOP
  // mutant: a kill stops the sends from K+2 (kl), not from kvi's cycle
  assign go_m_cp02h = m_want_cp02h & !(ue_stop_cp02h | uek_now_cp02h) & !kl_cp01h &
                      (mcr_cp02h[MCW] | (mcr_cp02h[MCW+1] & !mgs_cp02h) | mocr_cp01h);
`else
  assign go_m_cp02h = m_want_cp02h & !(ue_stop_cp02h | uek_now_cp02h) & !kvi_cp01h &
                      (mcr_cp02h[MCW] | (mcr_cp02h[MCW+1] & !mgs_cp02h) | mocr_cp01h);
`endif
  // The row going next cycle is dead (the skid's head after this cycle, or
  // the s+3 read): it pops, with a credit there as a send would (the
  // model's avail), but sends nothing and spends none (gl, the live go).
  logic dpn_cp02h, gl_cp02h;
`ifdef CCV_MUT_ENG_KILL_SENDS_DEAD
  assign dpn_cp02h = 1'b0;   // mutant: a killed row is sent
`else
  assign dpn_cp02h = (scqn_cp02h != 2'd0) ? ed0n_cp02h : d3k_cp02h;
`endif
  assign gl_cp02h  = go_m_cp02h & !dpn_cp02h;
  // The send's valid, its own copy (mvq), and the credit that landed and
  // was not spent.
  (* keep *) logic mov_q_cp03h;
  (* keep *) logic mpe_cp02h;   // the payload's enable, its own copy
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      mov_q_cp03h <= 1'b0;
      mpo_cp02h   <= 1'b0;
      mvq_cp02h   <= 1'b0;
      mpe_cp02h   <= 1'b0;
      mgs_cp02h   <= 1'b0;
      lns_cp02h   <= 1'b0;
    end else begin
      mov_q_cp03h <= gl_cp02h;
      mpo_cp02h   <= go_m_cp02h;
      mvq_cp02h   <= gl_cp02h;
      mpe_cp02h   <= gl_cp02h;
      mgs_cp02h   <= gl_cp02h;
      lns_cp02h   <= mocr_cp01h & !gl_cp02h;
    end
  end
  assign mov_cp03h = mov_q_cp03h;
  // The payload, loaded the cycle the valid is out: the warp and row, and
  // the row's data.
  (* keep *) logic [WRP-1:0] mop_q_cp03h;
  // The sent row's warp, the module's own copy (the tail's bsn reads it).
  (* keep *) logic [WW-1:0] mopw_cp02h;
  logic mop_en_cp02h;
  assign mop_en_cp02h = mpe_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (mop_en_cp02h) begin
      mop_q_cp03h <= selp_cp02h ? {t4w_cp02h, t4r_cp02h, q4_cp02h} :
                                  {e0w_cp02h, e0r_cp02h, e0d_cp02h};
      mopw_cp02h  <= selp_cp02h ? t4w_cp02h : e0w_cp02h;
    end
  end
  assign mop_cp03h = mop_q_cp03h;

  // B1's value for next cycle (eng_b1_ahead), from this cycle's flops and
  // decisions. With P = c + 2 - q - v1 - v2 - v3, c the count and q the
  // skid after this cycle's pop and push, next cycle's B1 is
  // P + x - rd > 0, x a credit landing now that this cycle's send spends
  // (it is in next cycle's count, and not in lns). A ue now stops next
  // cycle's read, so q need not see it.
  logic [1:0] qn_cp02h;
  assign qn_cp02h = pos_cp02h + 2'(ski_cp02h);
  logic [3:0] p1l_cp02h, p1r_cp02h;
  assign p1l_cp02h = 4'(mcnt_cp02h) + 4'd2;      // c is mcnt - mgs: mgs to the right
  assign p1r_cp02h = 4'(qn_cp02h) + 4'(v1_cp02h) + 4'(v2_cp02h) + 4'(v3_cp02h) + 4'(mgs_cp02h);
  logic g0_cp02h, g1_cp02h, g2_cp02h, x_cp02h, b1n_cp02h;
  assign g0_cp02h = p1l_cp02h >= p1r_cp02h;
  assign g1_cp02h = p1l_cp02h >= p1r_cp02h + 4'd1;
  assign g2_cp02h = p1l_cp02h >= p1r_cp02h + 4'd2;
  assign x_cp02h  = mocr_cp01h & gl_cp02h;
  // A dead pipe row popped next cycle (the skid empty, the s+3 read dead)
  // leaves p and never reaches q, and spends nothing: one more to the left,
  // as x. A dead skid row popped next cycle still counts in q then (the
  // model's B1), so it changes nothing here.
  logic dpp_cp02h, y_cp02h;
  assign dpp_cp02h = go_m_cp02h & (qn_cp02h == 2'd0) & d3k_cp02h;
  assign y_cp02h   = x_cp02h | dpp_cp02h;
  // y arrives last (the credit, the kill's mask): an AND-OR after the read's
  // mux, not a mux after it (NGD-3).
  logic b1a_cp02h, b1y_cp02h;
  assign b1a_cp02h = rd_cp02h ? g2_cp02h : g1_cp02h;
  assign b1y_cp02h = rd_cp02h ? g1_cp02h : g0_cp02h;
  assign b1n_cp02h = b1a_cp02h | (y_cp02h & b1y_cp02h);
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      b1ok_cp02h  <= 1'b1;
      b1oko_cp02h <= 1'b1;
    end else begin
      b1ok_cp02h  <= b1n_cp02h;
      b1oko_cp02h <= b1n_cp02h;
    end
  end

  // ---- ccv_pca_fet_mig: the divergence state (the credit a flop first) ----
  // Row 0's read reads the RFs at s+1; the state goes from s+2, its word
  // held. The count spends at the send's valid (fvq, last cycle's go), so
  // the go reaches no adder; what is free now is the count less that send
  // (its thr, at 2, or its ok and no send), or the credit's flop (focr_q),
  // as the done's and cru_err's (AR 567).
  logic f_go_cp02h;
  logic [MCW+1:0] fcr_cp02h, fcd_cp02h, fcr_rst_cp02h;   // {ok, thr (two), count}
  logic           f_inr_cp02h;
  ccv_common_cr_nxt #(.DEPTH(NS), .SPEND_W(1), .CRED_W(1), .REFUND_W(0), .NTHR(1),
                      .THRESH(16'd2), .LATE_COUNT(1'b0)) u_fnxt (
    .count_q   (fcr_cp02h[MCW-1:0]),
    .ok_q      (fcr_cp02h[MCW+1]),
    .spend_n   (fvq_cp02h),
    .credit_in (focr_q_cp02h),
    .refund_n  (1'b0),
    .d         (fcd_cp02h),
    .rst_d     (fcr_rst_cp02h),
    .in_range  (f_inr_cp02h)
  );
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      fcr_cp02h <= fcr_rst_cp02h;
      fnz_cp02h <= 1'b1;
    end else begin
      fcr_cp02h <= fcd_cp02h;
      fnz_cp02h <= fcd_cp02h[MCW-1:0] != '0;
    end
  end
  // The state's warp, for the kill's drop at K+2 and each beat's warp_id;
  // beat 0 goes at none of K .. K+2. fp is high while beats remain: fbh,
  // one-hot, the beat going next. Once beat 0 has gone the rest follow,
  // one a credit, a kill or not (FA-8: the beats as one message; PI-31's
  // drop is FET's, at the receiving end, as PCA's of FET's).
  logic [WW-1:0] fpw_cp02h;
  logic fpw_en_cp02h, f_want_cp02h, fkd_cp02h;
  assign fpw_en_cp02h = rd_cp02h & rz_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (fpw_en_cp02h) fpw_cp02h <= q0w_cp02h;
  end
  logic [NRF-1:0] fbh_cp02h;         // the beat going next, one-hot
  logic [NRF-1:0] fbq_cp02h;         // the beat going now (at fvq), one-hot
  logic f_last_cp02h, f_kd0_cp02h, f_dn_cp02h;
  assign f_last_cp02h = fbh_cp02h[NRF-1];
  assign fkd_cp02h    = |(kdm_cp02h & (NW'(1) << fpw_cp02h));
  assign f_kd0_cp02h  = fkd_cp02h & fbh_cp02h[0];
  assign f_want_cp02h = fp_cp02h & (!fbh_cp02h[0] | !(kvi_cp01h | kl_cp01h | kmv_cp02h));
  logic f_av_cp02h;                  // a ccv_pca_fet_mig credit free now
  assign f_av_cp02h = fcr_cp02h[MCW] | (fcr_cp02h[MCW+1] & !fvq_cp02h) | focr_q_cp02h;
  assign f_go_cp02h = f_want_cp02h & f_av_cp02h;
  assign f_dn_cp02h = f_go_cp02h & f_last_cp02h;   // the last beat goes
  logic fb_en_cp02h;
  assign fb_en_cp02h = f_go_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h)         fbh_cp02h <= NRF'(1);
    else if (fb_en_cp02h) fbh_cp02h <= f_dn_cp02h ? NRF'(1) : {fbh_cp02h[NRF-2:0], 1'b0};
  end
  (* keep *) logic fov_q_cp03h;
  logic rok_d_cp02h;                 // rok's (and rzf's) next value
  assign rok_d_cp02h = !(rn_en_cp02h ? (rnz_cp02h | (rz_cp02h & !rd_cp02h)) : rz_cp02h) |
                       (!((fp_cp02h & !f_dn_cp02h & !f_kd0_cp02h) | (rd_cp02h & rz_cp02h)) & !f_go_cp02h &
                        (fcd_cp02h[MCW-1:0] != '0));
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      fp_cp02h    <= 1'b0;
      rzf_cp02h   <= 1'b1;
      rok_cp02h   <= 1'b1;
      fvq_cp02h   <= 1'b0;
      fov_q_cp03h <= 1'b0;
    end else begin
      fp_cp02h    <= (fp_cp02h & !f_dn_cp02h & !f_kd0_cp02h) | (rd_cp02h & rz_cp02h);
      // rzf: the copy of !rz | (!fp & !fvq & fnz), folded in one flop so
      // rdxo is one AND of flops (NGD-8 at the SRAMs' addr).
      rzf_cp02h   <= rok_d_cp02h;
      rok_cp02h   <= rok_d_cp02h;
      fvq_cp02h   <= f_go_cp02h;
      fov_q_cp03h <= f_go_cp02h;
    end
  end
  assign fov_cp03h = fov_q_cp03h;
  // fbq: the beat that went at the go, for its payload at the valid.
  logic fbq_en_cp02h;
  assign fbq_en_cp02h = f_go_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (fbq_en_cp02h) fbq_cp02h <= fbh_cp02h;
  end
  logic [RFW-1:0] fbd_cp02h;         // its RF's word
  logic [WBI-1:0] fbi_cp02h;         // its index
  always_comb begin
    fbd_cp02h = '0;
    fbi_cp02h = '0;
    for (int i = 0; i < NRF; i++) begin
      fbd_cp02h = fbd_cp02h | ({RFW{fbq_cp02h[i]}} & rfd_cp01h[i*RFW +: RFW]);
      fbi_cp02h = fbi_cp02h | ({WBI{fbq_cp02h[i]}} & WBI'(i));
    end
  end
  logic [WD-1:0] fop_q_cp03h;
  logic fop_en_cp02h;
  assign fop_en_cp02h = fvq_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (fop_en_cp02h) fop_q_cp03h <= {fpw_cp02h, fbi_cp02h, fbd_cp02h};
  end
  assign fop_cp03h = fop_q_cp03h;

  // ---- Step 4: the map's other half, the tail and the dones -----------------
  // A demotion closes when its row 16 is written and its divergence state
  // is in pca_div's RF (div_in), whichever comes second; a restore when its
  // last credit is home (B5), its rows all sent or stopped by a ue. Each
  // close pends a done; the dones go a restore's first, the lowest warp
  // first in each direction (the model's dones()).
  //
  // CG-5: no enable reads div_in. div_in is captured (dq, ungated, as a
  // lead) and the map's bits take it a cycle later from the capture; in
  // its own cycle it reaches only the pick's D, by the comparison of its
  // warp with the flops' lowest demotion (at most one warp closes by it).
  //
  // R11 (PI's proposal to WA, Config::r11): a demotion closed by its row
  // 16's write has its done decided the cycle after the write, from the
  // write's flop (w16), not in the write's cycle.

  // Lowest set bit, {any, index}: a tree of halves, WW levels.
  function automatic logic [WW:0] ffs(input logic [NW-1:0] v);
    logic [NW-1:0]    a;
    logic [NW*WW-1:0] ix;
    logic             al, ah;
    logic [WW-1:0]    il, ih;
    a  = v;
    ix = '0;
    for (int l = 0; l < WW; l++) begin
      for (int k = 0; k < (NW >> (l + 1)); k++) begin
        al = a[2*k];
        ah = a[2*k + 1];
        il = ix[2*k*WW +: WW];
        ih = ix[(2*k + 1)*WW +: WW] | (WW'(1) << l);
        a[k] = al | ah;
        ix[k*WW +: WW] = al ? il : ih;
      end
    end
    return {a[0], ix[0 +: WW]};
  endfunction

  // Row 16's write, flopped: the head slot's warp (row 16 is the only row
  // with its top bit set).
  logic [WW-1:0] hw_cp02h;
  always_comb begin
    hw_cp02h = '0;
    for (int j = 0; j < NS; j++)
      hw_cp02h = hw_cp02h | ({WW{hpa_cp02h[j]}} & sw_cp02h[j*WW +: WW]);
  end
  logic          w16v_cp02h;         // row 16 written last cycle
  logic [NW-1:0] w16h_cp02h;         // the last write's warp, one-hot
  // div_in's capture (a lead capture: ungated, D from the wire), one-hot
  logic          dqv_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      w16v_cp02h <= 1'b0;
      dqv_cp02h  <= 1'b0;
    end else begin
      w16v_cp02h <= go_cp02h & hr_cp02h[WR-1];
      dqv_cp02h  <= div_dinv_cp02h;
    end
  end
  // w16h holds the warp of the head while it is a writable row 16 (hk, a
  // superset of go); w16v says whether row 16 was written last cycle. It is
  // read only then (w16o), when its last load was that write's (CG-3: a
  // load per row 16, not per write).
  logic w16h_en_cp02h;
  assign w16h_en_cp02h = hk_cp02h & hr_cp02h[WR-1];
  always_ff @(posedge pca_core_clk) begin
    if (w16h_en_cp02h) w16h_cp02h <= NW'(1) << hw_cp02h;
  end
  // dqh changes only with a capture now (div_dinv) or one last cycle (dqv,
  // to clear it): idle, its gate is shut (TI-857 (c), CG-1).
  logic dqh_en_cp02h;
  assign dqh_en_cp02h = div_dinv_cp02h | dqv_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h)          dqh_cp02h <= '0;
    else if (dqh_en_cp02h) dqh_cp02h <= {NW{div_dinv_cp02h}} & div_dinh_cp02h & ~dn_cp02h;   // a dead warp's: dropped
  end

  // The map's demotion half: row 16 written (r16) and the state in (dv),
  // per warp, while the demotion is open.
  logic [NW-1:0] r16_cp02h, dv_cp02h;
  logic [NW-1:0] w16o_cp02h, dqo_cp02h;
  assign w16o_cp02h = {NW{w16v_cp02h}} & w16h_cp02h;
  assign dqo_cp02h  = dqh_cp02h;
  // div_in captured last cycle closed then if its row 16 was in by then
  // (r16 holds last cycle's write from this cycle).
  logic [NW-1:0] dqc_cp02h, dqs_cp02h;
  assign dqc_cp02h = dqo_cp02h & r16_cp02h;
  assign dqs_cp02h = dqo_cp02h & ~r16_cp02h;
  // Closed now, from flops: row 16's write meets the state.
  logic [NW-1:0] cno_cp02h;
  assign cno_cp02h = w16o_cp02h & (dv_cp02h | dqs_cp02h);
  // The kill's drops, at K+2 (kmv) from the mask's flop: the map, the
  // pends, the tail's entries and the FET state of its warps. Nothing they
  // feed goes at K .. K+2 (the dones' and FET's bubble, below), so the
  // drop a cycle after the mask is the model's at the mask.
  logic m_en_cp02h;
  assign m_en_cp02h = w16v_cp02h | dqv_cp02h | kmv_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      r16_cp02h <= '0;
      dv_cp02h  <= '0;
    end else if (m_en_cp02h) begin
      r16_cp02h <= (r16_cp02h | w16o_cp02h) & ~cno_cp02h & ~dqc_cp02h & ~kdm_cp02h;
      dv_cp02h  <= (dv_cp02h | dqs_cp02h) & ~cno_cp02h & ~kdm_cp02h;
    end
  end
  // Closed now by div_in itself: its row 16 written before, or last cycle.
  // Per warp from flops (cv), so div_in's own cycle is one AND-OR (NGD-3).
  logic [NW-1:0] cv_cp02h;
  assign cv_cp02h = r16_cp02h | w16o_cp02h;
  logic cdc_cp02h;
`ifdef CCV_MUT_ENG_DIV_LATE
  // Mutation control: div_in closes only from its capture, a cycle late.
  assign cdc_cp02h = 1'b0 & div_dinv_cp02h & |(cv_cp02h & div_dinh_cp02h);
`else
  assign cdc_cp02h = div_dinv_cp02h & |(cv_cp02h & div_dinh_cp02h);
`endif

  // The tail: restores whose rows are all sent (row 16's send) or stopped
  // by a ue, each waiting for its credits home. Its count is the rows still
  // out at the load, less a credit a cycle; at 0 the restore's done pends
  // and the entry frees. Two entries: a ue and a row 16 sent in the same
  // cycle take both.
  localparam int NT = 2;
  logic [NT-1:0]    tv_cp02h, tu_cp02h, trd_cp02h, tfr_cp02h;
  logic [NT*NW-1:0] twh_cp02h;        // each entry's warp, one-hot
  logic [NT*NS-1:0] tc_cp02h;         // each entry's count, a thermometer (bit 0: not 0)
  assign tfr_cp02h = ~tv_cp02h | trd_cp02h;
  // The row sent now (the send's payload is loaded from it now).
  logic [WW-1:0] snw_cp02h;
  logic [WR-1:0] snr_cp02h;
  assign snw_cp02h = selp_cp02h ? t4w_cp02h : e0w_cp02h;
  assign snr_cp02h = selp_cp02h ? t4r_cp02h : e0r_cp02h;
  // The rows still out after this cycle's credit.
  // As a thermometer: from the count alone (a place more for last cycle's
  // send, which the count still holds), then a place less for the credit.
  logic [NS-1:0] ot1_cp02h, ot0_cp02h, out_cp02h;
  for (genvar i = 0; i < NS; i++) begin : g_ot
    assign ot1_cp02h[i] = 4'(mcnt_cp02h) + 4'(i) < 4'(NS);
  end
  assign ot0_cp02h = mgs_cp02h ? {ot1_cp02h[NS-2:0], 1'b1} : ot1_cp02h;
  assign out_cp02h = mocr_cp01h ? (ot0_cp02h >> 1) : ot0_cp02h;
  // A: row 16 sent; B: a ue at s+4, its count 0 if its restore sent no row
  // (its rows are the latest sent, if any).
  logic lda_cp02h, ldb_cp02h, bsn_cp02h;
  // A killed row's ue at K+1 loads B as a live one would (no kill on the
  // path, NGD-1); its entry leaves at K+2 (tkd), sooner than a live one's.
  assign ldb_cp02h = ue_now_cp02h & !d4_cp02h;
  assign lda_cp02h = mvq_cp02h & snr_cp02h[WR-1] & !(ldb_cp02h & selp_cp02h);
  assign bsn_cp02h = (mvq_cp02h & (snw_cp02h == t4w_cp02h)) | (mopw_cp02h == t4w_cp02h);
  logic [NT-1:0] sla_cp02h, slb_cp02h;
  assign sla_cp02h = {NT{lda_cp02h}} & (tfr_cp02h[0] ? 2'b01 : 2'b10);
  assign slb_cp02h = {NT{ldb_cp02h}} & (lda_cp02h ? (tfr_cp02h[0] ? 2'b10 : 2'b00) :
                                                    (tfr_cp02h[0] ? 2'b01 : 2'b10));
  logic t_en_cp02h;
  assign t_en_cp02h = lda_cp02h | ldb_cp02h | (|tv_cp02h);   // a kill drops only a valid entry
  // An entry of a killed warp leaves at K+2, B's of a ue at K+1 among them.
  // A load at K+2 is never one: the send then is live (a dead row pops, no
  // mvq) and a dead row's ue (d4) loads nothing.
  logic [NT-1:0] tkd_cp02h;
  for (genvar e = 0; e < NT; e++) begin : g_tkd
    assign tkd_cp02h[e] = |(twh_cp02h[e*NW +: NW] & kdm_cp02h);
  end
  // Each entry's next state, and from it whether it is done next cycle
  // (trd: valid with its count 0), flopped so the pick reads it from a flop.
  logic [NT-1:0]    tvn_cp02h, tun_cp02h, trdn_cp02h;
  logic [NT*NW-1:0] twhn_cp02h;
  logic [NT*NS-1:0] tcn_cp02h;
  always_comb begin
    tvn_cp02h = sla_cp02h | slb_cp02h | (tv_cp02h & ~trd_cp02h & ~tkd_cp02h);
    for (int e = 0; e < NT; e++) begin
      // An entry's warp and kind load on its own enable (twl, below); its
      // data holds nothing, so the enable stays the flops' own.
      twhn_cp02h[e*NW +: NW] = sla_cp02h[e] ? (NW'(1) << snw_cp02h) : (NW'(1) << t4w_cp02h);
      tun_cp02h[e]           = !sla_cp02h[e];
      if (sla_cp02h[e]) begin
        tcn_cp02h[e*NS +: NS]  = out_cp02h;
      end else if (slb_cp02h[e]) begin
        tcn_cp02h[e*NS +: NS]  = bsn_cp02h ? out_cp02h : '0;
      end else begin
        tcn_cp02h[e*NS +: NS]  = mocr_cp01h ? (tc_cp02h[e*NS +: NS] >> 1) : tc_cp02h[e*NS +: NS];
      end
      trdn_cp02h[e] = tvn_cp02h[e] & !tcn_cp02h[e*NS];
    end
  end
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      tv_cp02h  <= '0;
      trd_cp02h <= '0;
    end else if (t_en_cp02h) begin
      tv_cp02h  <= tvn_cp02h;
      trd_cp02h <= trdn_cp02h;
    end
  end
  always_ff @(posedge pca_core_clk) begin
    if (t_en_cp02h) begin
      tc_cp02h  <= tcn_cp02h;
    end
  end
  // Each entry's load enable, from flops only (CG-5): a load's candidates
  // (row 16's load giving way to a ue's dropped), so a superset of sla|slb
  // (eng_t_twl). A spurious load writes a free entry, which tvn keeps
  // invalid.
  logic lda0_cp02h, ldb0_cp02h;
  logic [NT-1:0] twl_en_cp02h;
  assign lda0_cp02h = mvq_cp02h & snr_cp02h[WR-1];
  assign ldb0_cp02h = ldb_cp02h;
  assign twl_en_cp02h[0] = tfr_cp02h[0] & (lda0_cp02h | ldb0_cp02h);
  assign twl_en_cp02h[1] = tfr_cp02h[1] & ((lda0_cp02h & !tfr_cp02h[0]) |
                                           (ldb0_cp02h & (!tfr_cp02h[0] | lda0_cp02h)));
  for (genvar e = 0; e < NT; e++) begin : g_twl
    always_ff @(posedge pca_core_clk) begin
      if (twl_en_cp02h[e]) begin
        twh_cp02h[e*NW +: NW] <= twhn_cp02h[e*NW +: NW];
        tu_cp02h[e]           <= tun_cp02h[e];
      end
    end
  end

  // The dones the tail pends now, by warp.
  logic [NW-1:0] trn_cp02h, tru_cp02h;
  always_comb begin
    trn_cp02h = '0;
    tru_cp02h = '0;
    for (int e = 0; e < NT; e++) begin
      trn_cp02h = trn_cp02h | ({NW{trd_cp02h[e]}} & twh_cp02h[e*NW +: NW]);
      tru_cp02h = tru_cp02h | ({NW{trd_cp02h[e] & tu_cp02h[e]}} & twh_cp02h[e*NW +: NW]);
    end
  end

  // The pends: closed, not yet decided; pdu a restore's ue. The done
  // decided last cycle (pko) leaves them now.
  // The kill's mask (kdm, K+2) leaves the flops only: the pick at K+2 is
  // in the kill's bubble (dkb_n), so it reads the pends unmasked, a gate
  // less on its path (NGD-1).
  logic [NW-1:0] pd_cp02h, pdu_cp02h, pds_cp02h, pus_cp02h, pdn_cp02h, pun_cp02h;
  assign pds_cp02h = (pd_cp02h | dqc_cp02h | cno_cp02h | trn_cp02h) & ~pko_cp02h;
  assign pus_cp02h = (pdu_cp02h | tru_cp02h) & ~pko_cp02h;
  assign pdn_cp02h = pds_cp02h & ~kdm_cp02h;
  assign pun_cp02h = pus_cp02h & ~kdm_cp02h;
  logic pd_en_cp02h;
  assign pd_en_cp02h = m_en_cp02h | pkv_cp02h | (|trd_cp02h);   // m_en has kmv
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      pd_cp02h  <= '0;
      pdu_cp02h <= '0;
    end else if (pd_en_cp02h) begin
      pd_cp02h  <= pdn_cp02h;
      pdu_cp02h <= pun_cp02h;
    end
  end

  // The pick: a restore's done first (the place table has no entry for
  // its warp), else the lowest demotion, the flops' or div_in's.
  logic [NW-1:0] pdm_cp02h;
  assign pdm_cp02h = pds_cp02h & tk_cp02h;
  // pbl[v]: a demotion pends below warp v (a prefix OR, log depth).
  logic [NW-1:0] pbl_cp02h;
  always_comb begin
    pbl_cp02h = pdm_cp02h << 1;
    for (int s = 1; s < NW; s = s * 2) pbl_cp02h = pbl_cp02h | (pbl_cp02h << s);
  end
  // rbl[v]: a restore's done pends below warp v. The lowest pend of each
  // kind, one-hot, is the pends less those with one below.
  // A ue restore's done waits for ccv_pca_cru_err's credit, its pulse
  // leaving with it; a demotion's or another restore's may pass it (G1).
  logic [NW-1:0] prs_cp02h, rbl_cp02h;
  logic          eok_cp02h;          // ccv_pca_cru_err's credit free, from flops
  assign prs_cp02h = pds_cp02h & ~tk_cp02h & ~(pus_cp02h & {NW{!eok_cp02h}});
  always_comb begin
    rbl_cp02h = prs_cp02h << 1;
    for (int s = 1; s < NW; s = s * 2) rbl_cp02h = rbl_cp02h | (rbl_cp02h << s);
  end
  logic [NW-1:0] frh_cp02h, fdh_cp02h;
  logic          fra_cp02h, fda_cp02h;   // any restore's, any demotion's
  assign frh_cp02h = prs_cp02h & ~rbl_cp02h;
  assign fdh_cp02h = pdm_cp02h & ~pbl_cp02h;
  assign fra_cp02h = |prs_cp02h;
  assign fda_cp02h = |pdm_cp02h;
  logic rfi_cp02h;                   // a restore's done is picked
`ifdef CCV_MUT_ENG_DONE_ORDER
  // Mutation control: the lowest warp's done, whatever its direction.
  logic [WW:0] fr_cp02h, fd_cp02h;
  assign fr_cp02h = ffs(prs_cp02h);
  assign fd_cp02h = ffs(pdm_cp02h);
  assign rfi_cp02h = fr_cp02h[WW] & !(fd_cp02h[WW] & (fd_cp02h[WW-1:0] < fr_cp02h[WW-1:0])) &
                     !(cdc_cp02h & (div_dinw_cp02h < fr_cp02h[WW-1:0]));
`else
  assign rfi_cp02h = fra_cp02h;
`endif
  logic rpu_cp02h;                   // the picked restore's ue
  assign rpu_cp02h = |(pus_cp02h & frh_cp02h);
  // The same where cru_err's credit is free (eok), the only case a ue done
  // goes: then the pick is the lowest of pds & ~tk, which the ue pends do
  // not enter, so they meet the pick only at its end (NGD-1).
  logic [NW-1:0] pr1_cp02h, rb1_cp02h;
  logic          rpk_cp02h;          // eok & rpu
  assign pr1_cp02h = pds_cp02h & ~tk_cp02h;
  always_comb begin
    rb1_cp02h = pr1_cp02h << 1;
    for (int s = 1; s < NW; s = s * 2) rb1_cp02h = rb1_cp02h | (rb1_cp02h << s);
  end
  assign rpk_cp02h = eok_cp02h & |(pus_cp02h & pr1_cp02h & ~rb1_cp02h);
  logic sdv_cp02h;                   // div_in's warp is the done
`ifdef CCV_MUT_ENG_DONE_ORDER
  assign sdv_cp02h = cdc_cp02h & !rfi_cp02h & (!fd_cp02h[WW] | (div_dinw_cp02h < fd_cp02h[WW-1:0]));
`else
  // Div_in's warp wins where it closes, no restore's done pends and no
  // demotion's pends below it: per warp from flops (sok).
  logic [NW-1:0] sok_cp02h;
  assign sok_cp02h = cv_cp02h & ~pbl_cp02h & {NW{!fra_cp02h}};
  `ifdef CCV_MUT_ENG_DIV_LATE
  assign sdv_cp02h = 1'b0 & div_dinv_cp02h & |(sok_cp02h & div_dinh_cp02h);
  `else
  assign sdv_cp02h = div_dinv_cp02h & |(sok_cp02h & div_dinh_cp02h);
  `endif
`endif
  logic d_want_cp02h, go_d_cp02h;
  assign d_want_cp02h = fra_cp02h | fda_cp02h | cdc_cp02h;
  localparam int DCW = $clog2(NS + 1);
  // The credit spends last cycle's go (dgs, a copy of the valid), so the
  // go (div_in's late OR) reaches no adder: the count is one send late,
  // and the credit is there while the count less that send is not 0
  // (its thr, at 2, or its ok and no send), or the credit's flop (docr_q).
  logic [DCW+1:0] dcr_cp02h, dcd_cp02h, dcr_rst_cp02h;   // {ok, thr (two), count}
  logic           d_inr_cp02h;
  (* keep *) logic dgs_cp02h;        // last cycle's go, the count's copy
  ccv_common_cr_nxt #(.DEPTH(NS), .SPEND_W(1), .CRED_W(1), .REFUND_W(0), .NTHR(1),
                      .THRESH(16'd2), .LATE_COUNT(1'b0)) u_dnxt (
    .count_q   (dcr_cp02h[DCW-1:0]),
    .ok_q      (dcr_cp02h[DCW+1]),
    .spend_n   (dgs_cp02h),
    .credit_in (docr_q_cp02h),
    .refund_n  (1'b0),
    .d         (dcd_cp02h),
    .rst_d     (dcr_rst_cp02h),
    .in_range  (d_inr_cp02h)
  );
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) dcr_cp02h <= dcr_rst_cp02h;
    else          dcr_cp02h <= dcd_cp02h;
  end
  logic d_av_cp02h;                  // a done credit free now
  assign d_av_cp02h = dcr_cp02h[DCW] | (dcr_cp02h[DCW+1] & !dgs_cp02h) | docr_q_cp02h;
  // No done goes at K .. K+2 (the model's none at K+1 .. K+3): the drops
  // land at K+2's edge.
  logic dkb_n_cp02h;
  assign dkb_n_cp02h = !(kvi_cp01h | kl_cp01h | kmv_cp02h);
  assign go_d_cp02h = d_want_cp02h & d_av_cp02h & dkb_n_cp02h;
  // The pick's register (ungated: its D reads div_in) and the valid's
  // copies: the module's (pkv), the wire's and the payload's enable.
  (* keep *) logic dov_q_cp03h;
  (* keep *) logic dpe_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      pkv_cp02h   <= 1'b0;
      dov_q_cp03h <= 1'b0;
      dpe_cp02h   <= 1'b0;
      dgs_cp02h   <= 1'b0;
    end else begin
      pkv_cp02h   <= go_d_cp02h;
      dov_q_cp03h <= go_d_cp02h;
      dpe_cp02h   <= go_d_cp02h;
      dgs_cp02h   <= go_d_cp02h;
    end
  end
  always_ff @(posedge pca_core_clk) begin
    pkd_cp02h <= !sdv_cp02h & rfi_cp02h;
    pku_cp02h <= !sdv_cp02h & rfi_cp02h & rpu_cp02h;
    pks_cp02h <= sdv_cp02h;
  end
  // pkh is read only the cycle after a pends' done (pkv & !pks), so it loads
  // whenever a done may pend: the pends' flops or a source of a new one
  // (dqc within dqh, cno within w16v, trn within trd), a superset of that
  // go from flops, shallow enough for its gate (CG-2).
  logic pkh_en_cp02h;
  assign pkh_en_cp02h = (|pd_cp02h) | (|dqh_cp02h) | w16v_cp02h | (|trd_cp02h);
  always_ff @(posedge pca_core_clk) begin
    if (pkh_en_cp02h) pkh_cp02h <= rfi_cp02h ? frh_cp02h : fdh_cp02h;
  end
  assign dov_cp03h = dov_q_cp03h;
  // The payload, {warp, direction, ue}, loaded the cycle the valid is out.
  logic [WW+1:0] dop_q_cp03h;
  logic dop_en_cp02h;
  assign dop_en_cp02h = dpe_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (dop_en_cp02h) dop_q_cp03h <= {pkw_cp02h, pkd_cp02h, pku_cp02h};
  end
  assign dop_cp03h = dop_q_cp03h;

  // ---- ccv_pca_cru_err: a ue done's pulse and ce_alert's changes ----------
  // A ue done sends {1, ce_alert, warp} with its done, in the same cycle;
  // a change of ce_alert's level from the last sent, with no ue send, sends
  // {0, ce_alert, 0} (F5, G1). One send a cycle, on the credit's flop (REG).
  logic ue_go_cp02h, chg_cp02h, e_go_cp02h;
`ifdef CCV_MUT_ENG_DONE_ORDER
  assign ue_go_cp02h = go_d_cp02h & !sdv_cp02h & rfi_cp02h & rpu_cp02h;
`else
  // A restore's done picked means the done's go is the credit alone, and
  // no div_in done: so from flops and the done's credit, not div_in.
  assign ue_go_cp02h = rpk_cp02h & d_av_cp02h & dkb_n_cp02h;   // rpk: a restore's pends
`endif
  logic as_cp02h;                    // the level last sent
  logic euq_cp02h, eaq_cp02h;        // the ue bit and ce_alert, a cycle on
  // A change goes where there is a credit; a ue done had its credit when
  // its restore was picked (prs). Both at once send the ue's message, which
  // carries the level too.
  // An alert-only change waits until the level has differed from the last
  // sent five cycles running (this one, eaq's and ag's three), so the
  // wake, a flop on that difference, leads its valid by CCV_WAKE_LAT
  // (the model's kAlertHold). ag counts eaq's runs, saturating at 3; a send
  // moves as, which ends the run.
  logic [1:0] ag_cp02h;
  logic       agp_cp02h;               // eaq differs from the level sent
  assign agp_cp02h = eaq_cp02h != as_cp02h;
`ifdef CCV_MUT_ENG_ALERT_NO_HOLD
  assign chg_cp02h  = (cea_cp01h != as_cp02h) & eok_cp02h;
`else
  assign chg_cp02h  = (cea_cp01h != as_cp02h) & agp_cp02h & (ag_cp02h == 2'd3) & eok_cp02h;
`endif
  assign e_go_cp02h = ue_go_cp02h | chg_cp02h;
  localparam int ECW = $clog2(NS + 1);
  // The credit spends last cycle's send (egs, a copy of the valid), so
  // neither the ue's go, late from the pick's encoder (rpu), nor ce_alert
  // runs through the adder; what is free now is the count less that send,
  // from flops: two or more, or one with nothing sent last cycle, or the
  // credit's flop (eocr_q).
  logic [ECW+1:0] ecr_cp02h, ecd_cp02h, ecr_rst_cp02h;   // {ok, thr (two), count}
  logic           e_inr_cp02h;
  (* keep *) logic egs_cp02h;        // last cycle's send, the count's copy
  ccv_common_cr_nxt #(.DEPTH(NS), .SPEND_W(1), .CRED_W(1), .REFUND_W(0), .NTHR(1),
                      .THRESH(16'd2), .LATE_COUNT(1'b0)) u_enxt (
    .count_q   (ecr_cp02h[ECW-1:0]),
    .ok_q      (ecr_cp02h[ECW+1]),
    .spend_n   (egs_cp02h),
    .credit_in (eocr_q_cp02h),
    .refund_n  (1'b0),
    .d         (ecd_cp02h),
    .rst_d     (ecr_rst_cp02h),
    .in_range  (e_inr_cp02h)
  );
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) ecr_cp02h <= ecr_rst_cp02h;
    else          ecr_cp02h <= ecd_cp02h;
  end
  assign eok_cp02h = ecr_cp02h[ECW] | (ecr_cp02h[ECW+1] & !egs_cp02h) | eocr_q_cp02h;
  // The valid, its payload's enable copy, and what the payload loads a
  // cycle on: the ue bit and the level sent (ungated: their D reads the
  // inputs); the warp is the done's (pkw), the cycle after its go.
  (* keep *) logic eov_q_cp03h;
  (* keep *) logic epe_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      eov_q_cp03h <= 1'b0;
      epe_cp02h   <= 1'b0;
      egs_cp02h   <= 1'b0;
    end else begin
      eov_q_cp03h <= e_go_cp02h;
      epe_cp02h   <= e_go_cp02h;
      egs_cp02h   <= e_go_cp02h;
    end
  end
  logic as_en_cp02h;
  assign as_en_cp02h = e_go_cp02h;
  (* keep *) logic aso_q_cp02h;   // as's copy to the output (NGD-7)
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      as_cp02h    <= 1'b0;
      aso_q_cp02h <= 1'b0;
    end else if (as_en_cp02h) begin
      as_cp02h    <= cea_cp01h;
      aso_q_cp02h <= cea_cp01h;
    end
  end
  assign aso_cp02h = aso_q_cp02h;
  always_ff @(posedge pca_core_clk) begin
    euq_cp02h <= ue_go_cp02h;
    eaq_cp02h <= cea_cp01h;
  end
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) ag_cp02h <= 2'd0;
    else          ag_cp02h <= !agp_cp02h ? 2'd0 : ag_cp02h == 2'd3 ? 2'd3 : ag_cp02h + 2'd1;
  end
  // The level the payload carries.
  logic epa_cp02h;
`ifdef CCV_MUT_ENG_ALERT_STALE
  logic asd_cp02h;
  always_ff @(posedge pca_core_clk) asd_cp02h <= as_cp02h;
  assign epa_cp02h = asd_cp02h;
`else
  assign epa_cp02h = eaq_cp02h;
`endif
  assign eov_cp03h = eov_q_cp03h;
  logic [WW+1:0] eop_q_cp03h;
  logic eop_en_cp02h;
  assign eop_en_cp02h = epe_cp02h;
  always_ff @(posedge pca_core_clk) begin
`ifdef CCV_MUT_ENG_ERR_NO_UE
    if (eop_en_cp02h) eop_q_cp03h <= {1'b0, epa_cp02h, pkw_cp02h & {WW{euq_cp02h}}};
`else
    if (eop_en_cp02h) eop_q_cp03h <= {euq_cp02h, epa_cp02h, pkw_cp02h & {WW{euq_cp02h}}};
`endif
  end
  assign eop_cp03h = eop_q_cp03h;

  // ---- ccv_rau_pca_kill's ack (WA-27; E14) --------------------------------
  // The ack is a level, high once the union of the kills since it was last
  // high is quiet: the credits of every row sent for a union warp before
  // the kill home, no union row in the receive buffer, no dead read in the
  // pipe or the skid (the model's quiet, a cycle ahead: quiet here is the
  // model's next cycle). It drops the cycle after a kill's lead and stays
  // low at K+1 and K+2. Not seen here, as the model sees them: a union
  // warp's command behind a held queue head, and its divergence states.
  //
  // The sent rows' warps, newest first, shifted at each send (the
  // payload's enable): the last NS - mcnt are out (mcnt still holds the
  // send loading now, which is never a union row: a row picked at K+1 is
  // dead).
  // Its own flops, kept apart from the payload's warp (NGD-7).
  (* keep *) logic [NS*WW-1:0] bw_cp02h;
  logic bw_en_cp02h;
  assign bw_en_cp02h = mpe_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (bw_en_cp02h) bw_cp02h <= {bw_cp02h[(NS-1)*WW-1:0], snw_cp02h};
  end
  // At K+2: the credits still to land before the newest union row sent
  // before the kill is home (the credits come home in send order).
  logic [2:0] kno_cp02h, kpos_cp02h;
  assign kno_cp02h = 3'(NS) - mcnt_cp02h;
  always_comb begin
    kpos_cp02h = 3'd0;
    for (int i = NS - 1; i >= 0; i--) begin
      if (3'(i) < kno_cp02h && kmm_cp02h[bw_cp02h[i*WW +: WW]]) kpos_cp02h = kno_cp02h - 3'(i);
    end
  end
  // kc: those credits, less each one landing (a flop, outside the gates).
  // Both candidates take the landing first and the larger is chosen last,
  // the compare and the decrement side by side (NGD-1).
  logic [2:0] kc_cp02h, kcn_cp02h, kpd_cp02h, kcd_cp02h;
  logic       kpg_cp02h;             // the kill's count replaces kc
  assign kpg_cp02h = kmv_cp02h && kpos_cp02h > kc_cp02h;
  assign kpd_cp02h = kpos_cp02h - 3'(mocr_cp01h && kpos_cp02h != 3'd0);
  assign kcd_cp02h = kc_cp02h - 3'(mocr_cp01h && kc_cp02h != 3'd0);
  assign kcn_cp02h = kpg_cp02h ? kpd_cp02h : kcd_cp02h;
  // ku: the union's warps, from the mask's cycle until the ack; kp: a kill
  // pending. A mask landing with none pending starts the union afresh, so
  // ku (no reset) is read only while kp holds (in kqf), and never holds a
  // warp no kill since the last ack named (fv_eng's FV_KILL: ku == su).
  logic [NW-1:0] ku_cp02h;
  logic kp_cp02h, kfq_cp02h, kfin_cp02h, kq_cp02h;
  logic ku_en_cp01h;
  assign ku_en_cp01h = kl_cp01h;
  always_ff @(posedge pca_core_clk) begin
    if (ku_en_cp01h) ku_cp02h <= (ku_cp02h & {NW{kp_cp02h}}) | klm_cp01h;
  end
  // quiet, read only when no mask lands (kl low), so klm is 0 in it.
  // (b) No union row in the receive buffer after this cycle, nor landing
  // now.
  logic [NS-1:0] kus_cp02h;
  for (genvar j = 0; j < NS; j++) begin : g_kus
    assign kus_cp02h[j] = sv_cp02h[j] & !pop_cp02h[j] & ku_cp02h[sw_cp02h[j*WW +: WW]];
  end
  logic kqb_cp02h;
`ifdef CCV_MUT_ENG_KILL_ACK_HELD
  // Mutation control (fv_eng FV_KILL, ack_quiet): the held rows are not
  // waited for.
  assign kqb_cp02h = !(rl_cp01h & ku_cp02h[rpw_cp01h]);
`else
  assign kqb_cp02h = !(|kus_cp02h) & !(rl_cp01h & ku_cp02h[rpw_cp01h]);
`endif
  // (c) No dead read left in the pipe or the skid after next cycle's pop:
  // s+3 and s+4 after this cycle, the s+4 one popped next cycle when the
  // skid is empty, and the skid's rows past the one popped next cycle.
  logic kqc_cp02h;
  assign kqc_cp02h = !(v2_cp02h & !uek_now_cp02h & d2_cp02h) &
                     !(v3_cp02h & !uek_now_cp02h & d3_cp02h & !(go_m_cp02h & (scqn_cp02h == 2'd0))) &
                     !((scqn_cp02h != 2'd0) & ed0n_cp02h & !go_m_cp02h) &
                     !((scqn_cp02h == 2'd2) & ed1n_cp02h);
  // (a) and (c) are the model's next cycle, so they wait in kqq a cycle;
  // (b) is this cycle's, the landing row's warp now known. The quiet so
  // formed is the model's this cycle; it waits in kqf a cycle more, and the
  // ack rises the cycle after that (the model's ack clears its kill the
  // cycle after quiet, unless a kill_valid lands then).
  logic kqa_cp02h, kqq_cp02h, kqf_cp02h;
`ifdef CCV_MUT_ENG_KILL_EARLY_ACK
  assign kqa_cp02h = kqc_cp02h;
`else
  // kcn == 0, the landing taken last (a kill's count replacing kc is at
  // least 1).
  assign kqa_cp02h = (kpg_cp02h ? (kpos_cp02h == 3'd1) & mocr_cp01h :
                                  (kc_cp02h == 3'd0) | ((kc_cp02h == 3'd1) & mocr_cp01h)) & kqc_cp02h;
`endif
  assign kq_cp02h = kqq_cp02h & kqb_cp02h;
  assign kfin_cp02h = kp_cp02h & kqf_cp02h & !kl_cp01h & !kvi_cp01h;
  (* keep *) logic ack_q_cp03h, ackm_cp03h;   // the ack, and the module's own copy (NGD-7)
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      kc_cp02h    <= 3'd0;
      kp_cp02h    <= 1'b0;
      kfq_cp02h   <= 1'b0;
      kqq_cp02h   <= 1'b0;
      kqf_cp02h   <= 1'b0;
      ack_q_cp03h <= 1'b0;
      ackm_cp03h  <= 1'b0;
    end else begin
      kc_cp02h    <= kcn_cp02h;
      kp_cp02h    <= (kp_cp02h & !kfin_cp02h) | kl_cp01h;
      kfq_cp02h   <= kfin_cp02h;
      kqq_cp02h   <= kqa_cp02h & !kl_cp01h;
      kqf_cp02h   <= kp_cp02h & kq_cp02h & !kl_cp01h & !kmv_cp02h & !kvi_cp01h & !kfin_cp02h;
      ack_q_cp03h <= (ackm_cp03h | kfin_cp02h) & !kvi_cp01h & !kl_cp01h;
      ackm_cp03h  <= (ackm_cp03h | kfin_cp02h) & !kvi_cp01h & !kl_cp01h;
    end
  end
  assign kill_ack_cp03h = ack_q_cp03h;
  // The ack's epoch: the pending kill's, loaded while it pends (kme is
  // the newest mask's from K+2, when kp rises), so it is the acked one's.
  logic [1:0] kae_q_cp03h;
  logic kae_en_cp02h;
  assign kae_en_cp02h = kp_cp02h;
  always_ff @(posedge pca_core_clk) begin
    if (kae_en_cp02h) kae_q_cp03h <= kme_cp02h;
  end
  assign kill_ack_epoch_cp03h = kae_q_cp03h;

  // ---- The restore's wakes: ccv_pca_rcu_mig's and ccv_pca_fet_mig's -------
  // Each a flop, written every cycle (pca-spec, Wakes; re:PI-2 (H2)), of
  // RAU's inbound wake OR a restore landing, queued, read, in the skid or
  // sending, or its divergence state waiting or going. A row's terms run
  // unbroken from its command's landing to its send, so a send at T has
  // the wake from T - 4 at the latest. Before the landing, RAU's wake is a
  // level held from its lead (at least CCV_WAKE_LAT) through its command's
  // valid, so it covers row 0's state, which can go at the command's
  // valid + 4. The level may lapse with no command; PCA takes it as a
  // level and keeps no armed bit (re:PI-24, WA rev 174; RAU tab, Wake).
  logic wkn_cp02h;
  assign wkn_cp02h = cw_cp00h | cv_cp00h | cl_cp01h | (|qv_cp02h) |
                     v1_cp02h | v2_cp02h | v3_cp02h | v4_cp02h | (scq_cp02h != 2'd0) |
                     mvq_cp02h | fp_cp02h | fvq_cp02h;
  (* keep *) logic mowk_q_cp03h, fowk_q_cp03h;   // each drives a block output (NGD-7)
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      mowk_q_cp03h <= 1'b0;
      fowk_q_cp03h <= 1'b0;
    end else begin
`ifdef CCV_MUT_ENG_WAKE_LATE
      mowk_q_cp03h <= wkn_cp02h & !cw_cp00h;
      fowk_q_cp03h <= wkn_cp02h & !cw_cp00h;
`elsif CCV_MUT_ENG_WAKE_NO_SKID
      mowk_q_cp03h <= wkn_cp02h & !(scq_cp02h != 2'd0);
      fowk_q_cp03h <= wkn_cp02h & !(scq_cp02h != 2'd0);
`else
      mowk_q_cp03h <= wkn_cp02h;
      fowk_q_cp03h <= wkn_cp02h;
`endif
    end
  end
  assign mowk_cp03h = mowk_q_cp03h;
  assign fowk_cp03h = fowk_q_cp03h;

  // ---- The dones' and cru_err's wakes ------------------------------------
  // Each a flop, written every cycle (pca-spec, Wakes): the restore's terms,
  // a demotion's command captured (cmv, until the place table has it) or
  // open in the map (tk, until its done), a restore in the tail (tv), a
  // done pending (pd, pdu) or picked (pkv), or ce_alert's level differing
  // from the last sent. A done goes only from these, so its wake runs
  // from its command's lead; an alert-only change waits (ag) until its
  // term has led it.
  logic wkd_cp02h;
`ifdef CCV_MUT_ENG_DWAKE_NO_MAP
  assign wkd_cp02h = wkn_cp02h | cmv_cp02h | (|tv_cp02h) | (|pd_cp02h) |
                     (|pdu_cp02h) | pkv_cp02h | (cea_cp01h != as_cp02h);
`elsif CCV_MUT_ENG_EWAKE_NO_ALERT
  assign wkd_cp02h = wkn_cp02h | cmv_cp02h | (|tk_cp02h) | (|tv_cp02h) | (|pd_cp02h) |
                     (|pdu_cp02h) | pkv_cp02h;
`else
  assign wkd_cp02h = wkn_cp02h | cmv_cp02h | (|tk_cp02h) | (|tv_cp02h) | (|pd_cp02h) |
                     (|pdu_cp02h) | pkv_cp02h | (cea_cp01h != as_cp02h);
`endif
  (* keep *) logic dowk_q_cp03h, eowk_q_cp03h;   // each drives a block output (NGD-7)
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      dowk_q_cp03h <= 1'b0;
      eowk_q_cp03h <= 1'b0;
    end else begin
      dowk_q_cp03h <= wkd_cp02h;
      eowk_q_cp03h <= wkd_cp02h;
    end
  end
  assign dowk_cp03h = dowk_q_cp03h;
  assign eowk_cp03h = eowk_q_cp03h;

  // ---- The clock enable's quiesced level (pca-spec, Clock gating) ----------
  // A flop, written every cycle, to ccv_common_clk's quiesced: high when
  // the map, the restore queue, the tail, the receive buffer, the read pipe,
  // the skid and the sends are empty, every credit is home, no ce_alert
  // change waits and no kill pends, and no input lands now. Its terms are
  // every valid of work in flight, the lead captures' included, so the
  // level runs unbroken from an input to the last state it moves: a gap
  // would let the gate close an edge mid-work (with a hysteresis of 1, the
  // edge three cycles on). The dones' and cru_err's wake terms are
  // repeated unmutated, so the wake mutants leave the enable alone.
  // The divergence state's landing is its lead (fv), its capture (div_fl),
  // its decision and credit (div_cs) and div_in (div_dinv); its table and
  // the RFs move only with those.
  logic qin_cp00h, qwk_cp02h, qrd_cp02h, qsd_cp02h, qkc_cp02h, qcr_cp02h, qbz_cp02h;
  // fv is not here: fet_pca_mig's valid goes straight into div_fl, which
  // qwk holds a cycle on, and the wake and hysteresis cover the gap, as the
  // RCU's no-flop valids (TI-857 (d)).
  assign qin_cp00h = rv_cp00h | cv_cp00h | cw_cp00h;
  assign qwk_cp02h = rl_cp01h | cl_cp01h | kvi_cp01h | kl_cp01h | div_fl_cp01h | div_cs_cp02h | div_dinv_cp02h | (|sv_cp02h) | (|qv_cp02h) | cmv_cp02h |
                     (|tk_cp02h) | (|tv_cp02h) | (|pd_cp02h) | (|pdu_cp02h) | pkv_cp02h;
  assign qrd_cp02h = v1_cp02h | v2_cp02h | v3_cp02h | v4_cp02h | (scq_cp02h != 2'd0) | (|bz_cp02h) |
                     w16v_cp02h | dqv_cp02h;
  assign qsd_cp02h = mvq_cp02h | mpo_cp02h | mgs_cp02h | lns_cp02h | fp_cp02h | fvq_cp02h |
                     dgs_cp02h | dpe_cp02h | egs_cp02h | epe_cp02h;
  // qkf and qbf: qkc's and qbz's flop-only terms (in qsf).
  logic qkf_cp02h, qbf_cp02h;
  assign qkf_cp02h = kmv_cp02h | kbb_cp02h | kp_cp02h | kfq_cp02h;
  assign qkc_cp02h = qkf_cp02h | (kei_cp01h != kme_cp02h);
  // A credit in its entry flop (focr_q, docr_q, eocr_q) is home: the
  // counter takes it at the next edge, so the level falls when it lands,
  // as it did when the counter took the credit straight (AR 567).
  logic qfh_cp02h, qdh_cp02h, qeh_cp02h;
  assign qfh_cp02h = (fcr_cp02h[MCW-1:0] == MCW'(NS)) | ((fcr_cp02h[MCW-1:0] == MCW'(NS - 1)) & focr_q_cp02h);
  assign qdh_cp02h = (dcr_cp02h[DCW-1:0] == DCW'(NS)) | ((dcr_cp02h[DCW-1:0] == DCW'(NS - 1)) & docr_q_cp02h);
  assign qeh_cp02h = (ecr_cp02h[ECW-1:0] == ECW'(NS)) | ((ecr_cp02h[ECW-1:0] == ECW'(NS - 1)) & eocr_q_cp02h);
  assign qcr_cp02h = (mcr_cp02h[MCW-1:0] != MCW'(NS)) | !qfh_cp02h | !qdh_cp02h | !qeh_cp02h;
  assign qbf_cp02h = agp_cp02h | (ag_cp02h != 2'd0);
  assign qbz_cp02h = (cea_cp01h != as_cp02h) | qbf_cp02h;
  // qsf: no flop holds work; qsn adds the inputs. The same function as
  // !(qin | qwk | qrd | qsd | qkc | qcr | qbz), split at the inputs.
  logic qsf_cp02h;
`ifdef CCV_MUT_ENG_QSC_STUCK
  assign qsf_cp02h = 1'b0;
`elsif CCV_MUT_ENG_QSC_NO_CREDIT
  assign qsf_cp02h = !(qwk_cp02h | qrd_cp02h | qsd_cp02h | qkf_cp02h | qbf_cp02h);
`else
  assign qsf_cp02h = !(qwk_cp02h | qrd_cp02h | qsd_cp02h | qkf_cp02h | qcr_cp02h | qbf_cp02h);
`endif
  logic qsn_cp02h;
  assign qsn_cp02h = qsf_cp02h & !qin_cp00h & !qkc_cp02h & !qbz_cp02h;
  (* keep *) logic qsc_q_cp03h;   // drives a block output (NGD-7)
  always_ff @(posedge pca_core_clk) begin
    if (rst_r01h) begin
      qsc_q_cp03h <= 1'b0;
    end else begin
      qsc_q_cp03h <= qsn_cp02h;
    end
  end
  assign qsc_cp03h = qsc_q_cp03h;

  // ---- ccv_rcu_pca_mig's credit: released at the write ---------------------
  logic rcr_n_cp03h;
  ccv_common_cr_dst #(
    .FLOPPED (0),
    .PULSE   (0),
    .DEPTH   (NS),
    .WIDTH   (1),
    .REL_MAX (1)
  ) u_rcr (
    .clk       (pca_core_clk),
    .rst_n     (rst_cr01h_n),
    .valid_in  (1'b0),
`ifdef CCV_MUT_ENG_CREDIT_AT_LAND
    .land_rel  (rl_cp01h),
    .land_hold (1'b0),
    .rel_n     (1'b0),
`else
    .land_rel  (1'b0),
    .land_hold (rl_cp01h),
    .rel_n     (go_cp02h | ee_cp02h | hd_cp02h),
`endif
    .credit_o  (rcr_cp03h),
    .credit_n  (rcr_n_cp03h)
  );

  // ---- ccv_rau_pca_mig's credit: at landing --------------------------------
  // Its one flop, cv a cycle on, is also the command's lead capture, cl.
  logic ccr_n_cp01h;
  logic ccq_cp01h;
  ccv_common_cr_dst #(
    .FLOPPED (0),
    .PULSE   (1),
    .DEPTH   (1),
    .WIDTH   (1)
  ) u_ccr (
    .clk       (pca_core_clk),
    .rst_n     (rst_cr01h_n),
    .valid_in  (cv_cp00h),
    .land_rel  (1'b0),
    .land_hold (1'b0),
    .rel_n     (1'b0),
    .credit_o  (ccq_cp01h),
    .credit_n  (ccr_n_cp01h)
  );
  assign cl_cp01h = ccq_cp01h;
  // The divergence state's landing (pca_div's, folded in: WA re:PI-28).
  // A state is written at its warp's place; E14: dropped only for a dead
  // warp (dm at L+1 is the dead mask with the kill and the command that land
  // with the decision); one open demotion a warp; the credit is the release.
  `CCV_ASSERT(eng_div_place, !(div_we_cp02h && !div_chit_cp02h && div_tph_cp02h == NONE))
  `CCV_ASSERT(eng_div_e14, !(div_drop_cp02h && !(|(dm_cp02h & div_coh_cp02h))))
  `CCV_ASSERT(eng_div_cmd_on_open, !(cmv_cp02h && |(div_tv_cp02h & ~kdm_cp02h & (NW'(1) << cmw_cp02h))))
  `CCV_ASSERT(eng_div_credit_at_release, fdcr_cp02h == div_cs_cp02h)
  `CCV_ASSERT(eng_div_write_live, !(div_we_cp02h && |(dm_cp02h & div_coh_cp02h)))
  // The beats (TI-917): each carries the index PCA counts, and a beat after
  // beat 0 the warp of the beats open (div_dinw, the last landing's warp).
  `CCV_ASSERT(eng_div_beat, !(div_cs_cp02h && (NRF'(1) << div_cb_cp02h) != div_bnh_cp02h))
  `CCV_ASSERT(eng_div_b0h, div_b0h_cp02h == div_bnh_cp02h[0])
  `CCV_ASSERT(eng_div_beat_warp, !(div_cs_cp02h && !div_bnh_cp02h[0] && div_cw_cp02h != div_dinw_cp02h))
  // E14 at beats (FA-8): no command for the warp whose beats are landing, so
  // a state is written whole or dropped whole, as the model's gather decides.
  `CCV_ASSERT(eng_div_e14_beat, !(cmv_cp02h && !div_bnh_cp02h[0] && div_same_cp02h))
  // The sender's: fbh one-hot, at beat 0 whenever no state waits.
  `CCV_ASSERT(eng_f_beat, (fbh_cp02h != '0) && ((fbh_cp02h & (fbh_cp02h - NRF'(1))) == '0) && (fp_cp02h || fbh_cp02h[0]))
  `CCV_ASSERT(eng_go_copy, dgob_cp02h[NB +: NB] == dgob_cp02h[0 +: NB])
`ifdef CCV_MUT_ENG_CCR_RL
  assign ccr_cp01h = ccq_cp01h & !rl_cp01h;   // mutant: lost when a row lands too
`else
  assign ccr_cp01h = ccq_cp01h;
`endif

  // ---- Assertions --------------------------------------------------------
  // A row lands only in a free slot (RCU holds a credit for it).
  `CCV_ASSERT(eng_rx_free, !(rl_cp01h && |(wp_cp02h & sv_cp02h)))
  // Q2's mark is only on a held slot, its place now known.
  `CCV_ASSERT(eng_mark_held, !(|(pm_cp02h & ~(sv_cp02h & sk_cp02h))))
  // A slot's place is known only while it holds a row.
  `CCV_ASSERT(eng_known_held, !(|(sk_cp02h & ~sv_cp02h)))
  // The macro: no bank accessed two cycles running.
  `CCV_ASSERT(eng_bank_rest, !(|(gob_cp02h & bz_cp02h)))
  // A bank is read or written, never both, in a cycle.
  `CCV_ASSERT(eng_bank_one, !(|(gob_cp02h & rdb_cp02h)))
  // The restore queue has room for every command RAU sends (CCV_RAU_MIG_MAX).
  `CCV_ASSERT(eng_q_room, !(ins_cp02h && !qpop_cp02h && !kmv_cp02h && qv_cp02h[NQ-1]))
  // The senders' counts stay within 0 .. NS (cr_src's cr_bound).
  `CCV_ASSERT(eng_m_bound, m_inr_cp02h)
  `CCV_ASSERT(eng_f_bound, f_inr_cp02h)
  // B1 decided a cycle ahead is the model's B1 now, until a ue stops reads.
  `CCV_ASSERT(eng_b1_ahead, ue_stop_cp02h || (b1ok_cp02h == (b1l_cp02h > b1r_cp02h)))
  // R9's flop is the count's 5, and the row-0 flop the row's 0.
  `CCV_ASSERT(eng_wc5, wc5_cp02h == (wc_cp02h == 3'd5))
  // The ports' copies with a reset agree with their registers (the rest
  // load with theirs and are read only behind a valid that has a reset).
  `CCV_ASSERT(eng_copies, (hpo_cp02h == hp_cp02h) && (hpl_cp02h == hpa_cp02h) && (pmo_cp02h == pm_cp02h) &&
                          (rno_cp02h == rn_cp02h))
  `CCV_ASSERT(eng_copies_rd, (qvo_cp02h == qv_cp02h[0]) && (ueso_cp02h == ue_stop_cp02h) &&
                             (b1oko_cp02h == b1ok_cp02h) && 
                             (rzf_cp02h == (!rz_cp02h | (!fp_cp02h & !fvq_cp02h & fnz_cp02h))) &&
                             (rok_cp02h == rzf_cp02h))
  // Q2 marks only a slot not placed (ml: !rph; ms: !sk), so a mark and skr
  // are never both set (the SRAM ports' bank match leans on it).
  `CCV_ASSERT(eng_pm_skr, (pm_cp02h & skr_cp02h) == '0)
  `CCV_ASSERT(eng_copies_bz, (bzo_cp02h == bz_cp02h) && (skro_cp02h == skr_cp02h) && (wc5o_cp02h == wc5_cp02h))
  // The counters' copies of last cycle's send are its valids.
  `CCV_ASSERT(eng_copies_gs, (mgs_cp02h == mvq_cp02h) && (dgs_cp02h == pkv_cp02h))
  `CCV_ASSERT(eng_rz, rz_cp02h == (rn_cp02h == '0))
  `CCV_ASSERT(eng_fnz, fnz_cp02h == (fcr_cp02h[MCW-1:0] != '0))
  // The skid never takes a third row (B1 bounds the reads in flight).
  `CCV_ASSERT(eng_skid_room, !(ski_cp02h && pos_cp02h == 2'd2))
  `CCV_ASSERT(eng_skid_en, (sh_cp02h == (sko_cp02h & (scq_cp02h == 2'd2))) &&
                           (e0_en_cp02h == ((ski_cp02h & (pos_cp02h == 2'd0)) | (sko_cp02h & (scq_cp02h == 2'd2)))) &&
                           (e1_en_cp02h == (ski_cp02h & (pos_cp02h == 2'd1))))
  // A skid row is sent only from a held entry.
  `CCV_ASSERT(eng_skid_pop, !(sko_cp02h && scq_cp02h == 2'd0))
  // Step 4. The done's count stays within 0 .. NS.
  `CCV_ASSERT(eng_d_bound, d_inr_cp02h)
  `CCV_ASSERT(eng_e_bound, e_inr_cp02h && !(e_go_cp02h && !eok_cp02h))
  // The tail has room for every load.
  // The flopped done is the entry's state: valid with its count 0.
`ifndef CCV_MUT_ENG_DONE_ORDER
  // The read is in the kill's bubble at K+2: the compaction pops on a ue only.
  `CCV_ASSERT(eng_kill_rd, !kmv_cp02h || !rd_cp02h)
  `CCV_ASSERT(eng_t3h, !v3_cp02h || t3h_cp02h == (NW'(1) << t3w_cp02h))
  `CCV_ASSERT(eng_t4h, !v4_cp02h || t4h_cp02h == (NW'(1) << t4w_cp02h))
`ifndef CCV_MUT_ENG_KILL_EARLY_ACK
  `CCV_ASSERT(eng_kill_kz, kqa_cp02h == ((kcn_cp02h == 3'd0) & kqc_cp02h))
`endif
  // The ue pick taken apart from the ue pends is the pick's own, with the
  // credit free.
  `CCV_ASSERT(eng_rpk, rpk_cp02h == (eok_cp02h & fra_cp02h & rpu_cp02h))
`endif
  `CCV_ASSERT(eng_t_done, trd_cp02h == (tv_cp02h & ~{tc_cp02h[NS], tc_cp02h[0]}))
  `CCV_ASSERT(eng_t_twl, !(|((sla_cp02h | slb_cp02h) & ~twl_en_cp02h)))
  `CCV_ASSERT(eng_t_room, !(lda_cp02h && !(|tfr_cp02h)) && !(ldb_cp02h && (lda_cp02h ? tfr_cp02h != 2'b11 : !(|tfr_cp02h))))
  // A warp's demotion done clears its place before RAU's next command for it.
  // A ue done's ccv_pca_cru_err pulse leaves with it, and only with one.
  `CCV_ASSERT(eng_ue_err, euq_cp02h == (pkv_cp02h & pku_cp02h))
  `CCV_ASSERT(eng_clear_cmd, !(pkv_cp02h && !pkd_cp02h && cmv_cp02h && cmw_cp02h == pkw_cp02h))
  // A demotion closes once: div_in and row 16 each come once per demotion.
  `CCV_ASSERT(eng_w16_once, !(|(w16o_cp02h & (r16_cp02h | pd_cp02h))))
  // div_in's one-hot is its warp's (pca_div drives both from one capture).
  // The done's warp is one-hot.
  `CCV_ASSERT(eng_pk_hot, !pkv_cp02h || (pkx_cp02h == (NW'(1) << pkw_cp02h)))
  `CCV_ASSERT(eng_din_hot, !(div_dinv_cp02h && div_dinh_cp02h != (NW'(1) << div_dinw_cp02h)))
  `CCV_ASSERT(eng_div_once, !(div_dinv_cp02h && |((dv_cp02h | dqs_cp02h | pd_cp02h) & (NW'(1) << div_dinw_cp02h))))
  // A demotion's done is an open demotion's.
  `CCV_ASSERT(eng_dem_open, !(pkv_cp02h && pkd_cp02h == 1'b0 && !tk_cp02h[pkw_cp02h]))

endmodule
`undef CCV_CLK
`undef CCV_RST
