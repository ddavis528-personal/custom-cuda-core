// pca_eng's formal harness (test/pca/run-formal.sh), step 1: the demotion's
// write side (docs/pca-rtl-partition.md, section 6), at 4 warps (FV_WARPS,
// AR 494) and every other parameter full,
// against a shadow of the write written here, independently, in the PCA
// model's terms (sim/pca/pca_core.cpp, writeRow() under Config::rx).
//
// Every input is free but for the environment's promises, assumed:
//   credits      RCU lands a row only on a credit it holds: NS after reset,
//                one spent at each valid, one back the cycle after each
//                credit pulse.
//   rows         a row's index is 0 to 16, and a warp's row 16 lands
//                once (one demotion a warp, never closed: no div_in).
//   places       every direction-0 command of a warp names one place, a
//                free constant per warp from cycle 1, below CCV_PCA_PLACES
//                (in step 1 a warp is demoted once; step 4 brings the done
//                that frees its place).
//   commands     a warp's direction-0 command comes once: its demotion
//                never closes (no div_in, no kill), and RAU opens one
//                demotion a warp (eng_div_cmd_on_open).
//   no restore   no direction-1 command: this harness is the write side
//                alone, and step 2's read side, in pca_eng since, stays
//                idle under it (h_noread). The read side's rdata inputs
//                (SRAM and RF) are free; its two senders send nothing, so
//                neither credit comes back (no credit is owed).
//   no div_in    fet_pca_mig's lead is held low (assumed, never tied: a
//                constant would let Yosys fold the flops it enables into
//                their undefined init), so pca_eng's own landing stays
//                idle and no demotion closes (fv_div.sv proves the
//                landing), and RAU
//                returns no done credit, nor CRU an error credit
//                (ce_alert is free: its changes spend the four and stop).
//                Step 3b's dones (the map, the
//                tail and the pick) are the value bench's (run-rtl.sh,
//                pca_eng traces and their mutants); here they hold only
//                pca_eng's own assertions (eng_t_done, eng_pk_hot,
//                eng_d_bound, eng_t_room, eng_w16_once), with h_map: the
//                map, tail and pick idle, and each landed row 16 in one
//                place (a slot, the write, or r16).
//   no kill      ccv_rau_pca_kill's valid is held low (assumed): the
//                shadow writes every row it lands. The read side's kill (a
//                dead row dropped from the read pipe or the skid, the
//                reader's restart) is the value bench's: run-rtl.sh's kill
//                traces and its kill mutants.
//   FV_KILL      instead, the kill on the write side: kill_valid free from
//                cycle 4, each with its epoch (kill_epoch counts the kills
//                sent, the one on the wire included; no kill met a gated
//                edge) and a free mask, taken at kill_valid + 1 as RAU
//                holds it. A warp is dead from its mask's landing (the
//                port's cycle + 2) until its next direction-0 command
//                (WA re:PI-26 (2)): a row landing dead, or held when its
//                warp is killed, is dropped at the head, its credit sent,
//                nothing written. The write and the drop wait out the
//                kill's bubble (+2, +3). Claimed besides the four below:
//     write_live a dead row is never written;
//     ack_quiet  the ack rises only with no row of the kills' warps held
//                but one landed the cycle before (the quiet's look at the
//                buffer is two cycles before the ack);
//     ack_epoch  the ack's epoch is the newest kill's whose mask landed;
//     ack_falls  the ack is low at the port's kill_valid + 2 and + 3.
//                (A kill's ack with rows out on ccv_pca_rcu_mig is the
//                read side's, here idle.)
// Under them, for all time (k-induction on every assertion at once, with
// the helpers below; none holds inductively alone):
//   write_place  a write goes to its row's bank and address at the place
//                its warp's command named (the layout in pca_eng.sv's
//                header, written here a second time: bank place[0] ^
//                row[0], row 16 at 248 + place / 2, else place x 8 +
//                row / 2).
//   write_after  a row is written only once its warp's command has landed,
//                a cycle before at the latest (Q2).
//   write_exact  the head row is written in exactly the cycles it may be:
//                it landed, its command landed a cycle before or earlier,
//                and its bank was not accessed the cycle before (the
//                macro's every-other-cycle).
//   credit_exact the credit goes out the cycle after each write, and only
//                then (R1's receive stage: the payload + 2 at the soonest).
// and pca_eng's own assertions (eng_rx_free, eng_mark_held,
// eng_known_held, eng_bank_rest) with its credit end's (owed_bound,
// land_one).
`include "ccv_if.svh"
`include "ccv_params_pkg.sv"
`include "ccv_assert.svh"
`define CCV_CLK clk
`define CCV_RST !up
module fv_eng #(
  parameter int NW   = ccv_params_pkg::CCV_WARP_CONTEXTS,
  parameter int WW   = ccv_params_pkg::CCV_W_WARP_ID,
  parameter int WR   = ccv_params_pkg::CCV_W_MIG_ROW,
  parameter int WP   = ccv_params_pkg::CCV_W_PCA_PLACE,
  parameter int WDAT = ccv_params_pkg::CCV_W_DATA,
  parameter int NS   = ccv_params_pkg::CCV_CREDIT_DEPTH,
  parameter int NPL  = ccv_params_pkg::CCV_PCA_PLACES,
  parameter int WRP  = WW + WR + WDAT,
  parameter int WC   = WW + 1 + WP,
  parameter int WD   = ccv_params_pkg::CCV_W_WARP_ID + ccv_params_pkg::CCV_W_FET_MIG_BEAT_IDX
                      + ccv_params_pkg::CCV_W_MIG_BEAT,       // a beat of fet_pca_mig (FA-8)
  parameter int FV_WARPS = 4
) (
  input logic clk,
  // ---- Free inputs: top-level ports, free in every cycle -------------------
  input logic             rst_n,
  input logic             rv, cv,
  input logic [WRP-1:0]   rp,
  input logic [WC-1:0]    cp,
  input logic [NW*WP-1:0] pl_in,   // the places, taken once at cycle 0
  input logic             mocr, focr,
  input logic             docr,        // RAU's done credit, held low
  input logic             eocr,        // CRU's pca_cru_err credit, held low
  input logic             cea,         // ce_alert's level, free
  input logic             kv,          // the kill's valid: held low, or free under FV_KILL
  input logic [NW-1:0]    km,          // the kill's mask, free; its epoch, assumed
  input logic [1:0]       ke,
  input logic             rwk,        // RAU's wake: no proved property reads the wakes
  input logic             fv,          // fet_pca_mig's lead, held low (no div_in)
  input logic [WD-1:0]    fdp,         // its payload, free
  input logic [15:0]      igo,         // ccv_common_err's inj_go (NI): free, no property reads swd
  input logic             ito          // its inj_two, free
);
  localparam int NSL = 8, SW = 137, NB = 2, NI = NB * NSL, AW = 9, K = 128, R = SW - K;
  localparam int WN  = $clog2(NS + 1);

  // ---- Reset: as fv_div's (IN-36). rst_n low in cycles 0 and 1, high from
  // 2; every DUT flop starts anywhere, so the flopped reset clears them by
  // cycle 4 (RST-2). No lead before cycle 4 ---------------------------------
  logic [2:0] boot = '0;
  always_ff @(posedge clk) begin
    if (boot != 3'd5) boot <= boot + 3'd1;
  end
  logic up;       // every shadow flop has seen a clean cycle
  assign up = boot == 3'd5;
  always @(posedge clk) assume (rst_n == (boot >= 3'd2));
  always @(posedge clk) if (boot < 3'd4) assume (!rv && !cv);

  logic          rcr;
  logic [NI-1:0] sce, swe;
  logic [NI*AW-1:0] sad;
  logic [NI*SW-1:0] swd;
  // The SRAMs are pca_eng's own (MACRO-4, PI-28): run-formal reads them as
  // shells and deletes their cells, so their rdata, srd, is free in every
  // cycle as the port was; their pins are read inside pca_eng.
  logic [NI*SW-1:0] srd;
  assign sce = dut.sce_cp02h;
  assign swe = dut.swe_cp02h;
  assign sad = dut.sad_cp02h;
  assign swd = dut.swd_cp02h;
  assign srd = dut.srd_cp01h;
  logic [NB-1:0]    ecl;
  logic [NI-1:0]    ecv;
  logic [NSL-1:0]   ecu;
  logic [NSL*R-1:0] ecs;
  logic             ack;          // the kill's ack and its epoch
  logic [1:0]       kae;
  pca_eng dut (
    .pca_core_clk (clk),
    .rst_n        (rst_n),
    .rv_cp00h     (rv),
    .rp_cp01h     (rp),
    .rcr_cp03h    (rcr),
    .cv_cp00h     (cv),
    .cp_cp01h     (cp),
    .mov_cp03h    (),
    .mop_cp03h    (),
    .mocr_cp01h   (mocr),
    .fov_cp03h    (),
    .fop_cp03h    (),
    .focr_cp01h   (focr),
    .cw_cp00h     (rwk),
    .mowk_cp03h   (),
    .fowk_cp03h   (),
    .dowk_cp03h   (),
    .eowk_cp03h   (),
    .ecl_cp03h    (ecl),
    .ecv_cp03h    (ecv),
    .ecu_cp03h    (ecu),
    .eca_cp03h    (),
    .ecs_cp03h    (ecs),
    .dov_cp03h    (),
    .dop_cp03h    (),
    .docr_cp01h   (docr),
    .eov_cp03h    (),
    .eop_cp03h    (),
    .eocr_cp01h   (eocr),
    .cea_cp01h    (cea),
    .kv_cp00h     (kv),
    .km_cp00h     (km),
    .ke_cp00h     (ke),
    .kill_ack_cp03h       (ack),
    .kill_ack_epoch_cp03h (kae),
    .fv_cp00h     (fv),
    .fdp_cp01h    (fdp),
    .fdcr_cp02h   (),
    .ccr_cp01h    (),
    .qsc_cp03h    (),
    .kmo_cp02h    (),
    .aso_cp02h    (),
    .igo_cp01h    (igo),
    .ito_cp01h    (ito)
  );

  // ---- The environment -------------------------------------------------------
  // The places: a constant per warp from cycle 1, each below CCV_PCA_PLACES.
  logic [NW*WP-1:0] plc = '0;
  always_ff @(posedge clk) if (boot == 3'd0) plc <= pl_in;
  always @(posedge clk) if (boot != 3'd0)
    for (int i = 0; i < NW; i++) assume (plc[i*WP +: WP] < WP'(NPL));
  // The leads, a cycle later: the payloads' cycle.
  logic rq = 1'b0, cq = 1'b0;
  always_ff @(posedge clk) begin
    rq <= rv;
    cq <= cv;
  end
  logic [WW-1:0] rw;
  assign rw = rp[WRP-1 -: WW];
  logic [WR-1:0] rr;
  assign rr = rp[WDAT +: WR];
  logic [WW-1:0] cw;
  assign cw = cp[WC-1 -: WW];
  logic          cd;
  assign cd = cp[WP];
  logic [WP-1:0] cpl;
  assign cpl = cp[WP-1:0];
  logic [WP-1:0] cplw;          // the command's warp's place
  always @(*) begin
    cplw = '0;
    for (int i = 0; i < NW; i++) if (cw == WW'(i)) cplw = plc[i*WP +: WP];
  end
  always @(posedge clk) if (cq && !cd) assume (cpl == cplw);     // places
`ifndef FV_READ
  always @(posedge clk) if (cq) assume (!cd);                     // no restore
  always @(posedge clk) assume (!mocr && !focr);                  // nothing sent, nothing owed
  always @(posedge clk) assume (!fv && !docr);                    // no state lands (no div_in), no done credit
  always @(posedge clk) assume (!eocr);                           // no pca_cru_err credit back
`endif
  // The kills sent before this cycle (kill_epoch's count, mod 4).
  logic [1:0] cnt = '0;
  always_ff @(posedge clk) cnt <= boot < 3'd4 ? 2'd0 : cnt + 2'(kv);
`ifdef FV_KILL
`ifdef FV_READ
  $error("fv_eng: FV_KILL is the write side's");
`endif
  always @(posedge clk) if (boot < 3'd4) assume (!kv);            // no kill in the boot
  always @(posedge clk) assume (ke == cnt + 2'(kv));              // each kill its epoch
`else
  // No kill, in the decode miter too: a kill only bubbles the read decision
  // (kbb), never the decode of a read issued, and the miter's helpers are
  // not inductive with it free. The kill is the RTL bench's (run-rtl.sh,
  // lock-step with the model, the KILL_* mutants) and FV_KILL's.
  always @(posedge clk) assume (!kv);                             // no kill
  always @(posedge clk) assume (ke == 2'd0);                      // nor a late one (the epoch)
`endif
  always @(posedge clk) if (rq) assume (rr <= WR'(16));            // rows
  // A warp's row 16 lands once: step 1 demotes a warp once, and with div_in
  // low its demotion never closes, so RCU never starts a second.
  logic [NW-1:0] r16s = '0;
  always_ff @(posedge clk)
    if (boot < 3'd4)                  r16s <= '0;
    else if (rq && rr == WR'(16))     r16s <= r16s | (NW'(1) << rw);
  always @(posedge clk) if (rq && rr == WR'(16)) assume (!r16s[rw]); // row 16 once
  // AR 494's reduced harness: rows and commands of FV_WARPS warps (4), at
  // pca_eng's full parameters; the place table's other entries stay NONE.
  always @(posedge clk) if (rq) assume (rw < WW'(FV_WARPS));
  always @(posedge clk) if (cq) assume (cw < WW'(FV_WARPS));
  // RCU's credits: NS after reset, one spent at each valid, one back the
  // cycle after each pulse.
  logic [WN-1:0] cr = WN'(NS);
  always_ff @(posedge clk) begin
    if (boot < 3'd4) cr <= WN'(NS);
    else             cr <= cr - WN'(rv) + WN'(rcr);
  end
  always @(posedge clk) if (rv) assume (cr != '0);                 // credits

  // ---- The shadow ------------------------------------------------------------
  // A warp's command seen: set at the edge of its landing cycle, so it reads
  // 1 from the cycle after (Q2: a row is written a cycle after its command
  // at the soonest); seen2 a cycle later still.
  logic [NW-1:0] seen = '0, seen2 = '0;
  logic           c0;
  assign c0 = cq && !cd;
  logic          c0q = 1'b0;    // a direction-0 command landed the cycle before
  logic [WW-1:0] cwq = '0;      // its warp
  // The rows held: a ring of NS, in landing order, each with its warp, its
  // row, and whether it landed before its command (or with it), for the
  // witnesses.
  localparam int WI = $clog2(NS);
  logic [NS-1:0]    qv = '0, qb = '0;
  logic [NS*WW-1:0] qw = '0;
  logic [NS*WR-1:0] qr = '0;
  logic [WI-1:0]    qh = '0, qt = '0;   // head, tail
  // The kill's shadow (FV_KILL; 0 without): kv1..kv3, kill_valid 1 to 3
  // cycles back; the mask landing now (klm_s, at kv2) and its warps dropped
  // from the table (kdm_s, at kv3); the bubble (kbb_s); the dead warps
  // (sdm), each until its next direction-0 command; each held row's dead
  // bit (qd); the warps whose place the table holds (tvs); the warps any
  // kill named (kx); the kills' warps since the last ack (su); the epoch of
  // the newest kill whose mask landed (skme).
  logic          rqq = 1'b0;    // a row landed the cycle before
  logic          arise;         // the ack rising
  logic [NW-1:0] klm_s, kdm_s, tvs, kx, su;
  logic [NS-1:0] qd;
  logic          kbb_s, kv1;
  logic [1:0]    skme;
  logic          ackq = 1'b0;
  assign arise = ack && !ackq;
  always_ff @(posedge clk) begin
    rqq  <= rq;
    ackq <= up && ack;
  end
`ifdef FV_KILL
  logic kv1_q = 1'b0, kv2 = 1'b0, kv3 = 1'b0;
  assign kv1 = kv1_q;
  logic [NW-1:0] kmi_s = '0, kmm_s = '0, sdm = '0, tvs_q = '0, kx_q = '0, su_q = '0;
  logic [NS-1:0] qd_q = '0;
  logic [1:0]    skme_q = '0;
  assign klm_s = kv2 ? kmi_s : '0;
  assign kdm_s = kv3 ? kmm_s : '0;
  assign kbb_s = kv2 | kv3;
  assign tvs   = tvs_q;
  assign kx    = kx_q;
  assign su    = su_q;
  assign qd    = qd_q;
  assign skme  = skme_q;
  always_ff @(posedge clk) begin
    kv1_q <= kv;
    kv2   <= kv1_q;
    kv3   <= kv2;
    if (kv1_q) kmi_s <= km;
    if (kv2)   kmm_s <= kmi_s;
    if (!up) begin
      sdm    <= '0;
      tvs_q  <= '0;
      kx_q   <= '0;
      su_q   <= '0;
      skme_q <= '0;
    end else begin
      sdm    <= (sdm | klm_s) & ~(c0 ? NW'(1) << cw : '0);
      tvs_q  <= (tvs_q & ~kdm_s) | (c0q ? NW'(1) << cwq : '0);
      kx_q   <= kx_q | klm_s;
      su_q   <= (arise ? '0 : su_q) | klm_s;
      if (kv2) skme_q <= cnt;
    end
    for (int j = 0; j < NS; j++)
      if (rq && qt == WI'(j)) qd_q[j] <= |((sdm | klm_s) & (NW'(1) << rw)) && !(c0 && cw == rw);
      else                    qd_q[j] <= qd_q[j] | |(klm_s & (NW'(1) << qw[j*WW +: WW]));
  end
`else
  assign kv1 = 1'b0;
  assign klm_s = '0;
  assign kdm_s = '0;
  assign kbb_s = 1'b0;
  assign tvs   = seen2;
  assign kx    = '0;
  assign su    = '0;
  assign qd    = '0;
  assign skme  = '0;
`endif
  // The head, its place, bank and address.
  logic          hv, hb4, hqd;
  logic [WW-1:0] hw;
  logic [WR-1:0] hr;
  logic [WP-1:0] hp;
  logic [WN-1:0] qn;
  always @(*) begin
    hv = 1'b0; hb4 = 1'b0; hqd = 1'b0; hw = '0; hr = '0; hp = '0; qn = '0;
    for (int j = 0; j < NS; j++) begin
      qn = qn + WN'(qv[j]);
      if (qh == WI'(j)) begin
        hv  = qv[j];
        hb4 = qb[j];
        hqd = qd[j];
        hw  = qw[j*WW +: WW];
        hr  = qr[j*WR +: WR];
      end
    end
    for (int i = 0; i < NW; i++) if (hw == WW'(i)) hp = plc[i*WP +: WP];
  end
  function automatic logic fbank(input logic [WP-1:0] p, input logic [WR-1:0] r);
    return p[0] ^ r[0];
  endfunction
  function automatic logic [AW-1:0] faddr(input logic [WP-1:0] p, input logic [WR-1:0] r);
    return r == WR'(16) ? AW'(248) + AW'(p[WP-1:1]) : AW'({p, r[3:1]});
  endfunction
  logic           hseen;
  assign hseen = |(seen & (NW'(1) << hw));
  logic           bank;
  assign bank = fbank(hp, hr);
  logic [AW-1:0]  addr;
  assign addr = faddr(hp, hr);
  logic [NB-1:0] busy = '0;     // the bank accessed the cycle before
  // The head is written (may) once it is live, its command seen, its bank
  // rested and the kill's bubble past; dropped (hdrop), dead, once the
  // bubble is past. Either pops it and sends its credit.
  logic           may, hdrop;
  assign may   = hv && !hqd && hseen && !busy[bank] && !kbb_s;
  assign hdrop = hv && hqd && !kbb_s;
  logic          wq = 1'b0;     // a write or a drop the cycle before
  logic [NB-1:0]  wb;
  assign wb = {NB{may}} & (NB'(1) << bank);
  always_ff @(posedge clk) begin
    if (!up) begin
      seen  <= '0;
      seen2 <= '0;
      c0q   <= 1'b0;
      qv    <= '0;
      qh    <= '0;
      qt    <= '0;
      busy  <= '0;
      wq    <= 1'b0;
    end else begin
      if (c0) seen <= seen | (NW'(1) << cw);
      seen2 <= seen;
      c0q   <= c0;
      cwq   <= cw;
      busy  <= wb;
      wq    <= may || hdrop;
      if (may || hdrop) begin
        for (int j = 0; j < NS; j++) if (qh == WI'(j)) qv[j] <= 1'b0;
        qh <= qh + WI'(1);
      end
      if (rq) begin
        for (int j = 0; j < NS; j++)
          if (qt == WI'(j)) begin
            qv[j]          <= 1'b1;
            qw[j*WW +: WW] <= rw;
            qr[j*WR +: WR] <= rr;
            qb[j]          <= !(|(seen & (NW'(1) << rw)));
          end
        qt <= qt + WI'(1);
      end
    end
  end
  if (2**WI != NS) $error("fv_eng: the shadow's ring takes CCV_CREDIT_DEPTH a power of 2");

  // ---- What pca_eng does -----------------------------------------------------
  logic [NB-1:0] gob;
  assign gob = {sce[NSL], sce[0]};
  logic          wr;
  assign wr = |gob;
  logic ports_one;              // every instance of a bank driven as one
  always @(*) begin
    ports_one = 1'b1;
    for (int b = 0; b < NB; b++)
      for (int i = 0; i < NSL; i++) begin
        ports_one = ports_one && sce[b*NSL + i] == gob[b] && swe[b*NSL + i] == gob[b];
        ports_one = ports_one && sad[(b*NSL + i)*AW +: AW] == sad[0 +: AW];
      end
  end

  `CCV_ASSERT(write_place, !wr || (gob == (NB'(1) << bank) && sad[0 +: AW] == addr && ports_one))
  `CCV_ASSERT(write_after, !wr || (hv && hseen))
  `CCV_ASSERT(write_exact, gob == wb && ports_one)
  `CCV_ASSERT(credit_exact, rcr == wq)
`ifdef FV_KILL
  `CCV_ASSERT(write_live, !wr || !hqd)
  logic quiet_ok;               // every kills' warp's row held is the newest, landed last cycle
  always @(*) begin
    quiet_ok = 1'b1;
    for (int j = 0; j < NS; j++)
      if (qv[j] && |(su & (NW'(1) << qw[j*WW +: WW])))
        quiet_ok = quiet_ok && rqq && WI'(j) == WI'(qt - WI'(1));
  end
  `CCV_ASSERT(ack_quiet, !arise || quiet_ok)
  `CCV_ASSERT(ack_epoch, !ack || kae == cnt - 2'(kv1))
  `CCV_ASSERT(ack_falls, !(kv2 || kv3) || !ack)
`endif

  // ---- Helpers: pca_eng's state against the shadow's ------------------------
  // Proved with the rest (the "all" run); they are the induction's
  // strengthening, each a claim about the RTL in its own right.
  logic [NS-1:0] onehot_h, onehot_t;
  always @(*) begin
    onehot_h = '0;
    onehot_t = '0;
    for (int j = 0; j < NS; j++) begin
      onehot_h[j] = qh == WI'(j);
      onehot_t[j] = qt == WI'(j);
    end
  end
  logic slots_ok, tbl_ok;
  always @(*) begin
    slots_ok = 1'b1;
    for (int j = 0; j < NS; j++) begin
      logic [WW-1:0] w;
      logic [WR-1:0] r;
      logic [WP-1:0] p;
      logic          s, s2;
      w = qw[j*WW +: WW];
      r = qr[j*WR +: WR];
      p = '0;
      s = 1'b0;
      s2 = 1'b0;
      for (int i = 0; i < NW; i++)
        if (w == WW'(i)) begin
          p  = plc[i*WP +: WP];
          s  = seen[i];
          s2 = seen2[i];
        end
      if (qv[j]) begin
        slots_ok = slots_ok && dut.sw_cp02h[j*WW +: WW] == w && dut.sr_cp02h[j*WR +: WR] == r;
        if (!qd[j]) begin       // a dead row's slot is dropped, not read
          slots_ok = slots_ok && dut.sk_cp02h[j] == s;
          slots_ok = slots_ok && dut.pm_cp02h[j] == (c0q && cwq == w && !s2);
          if (dut.pm_cp02h[j]) slots_ok = slots_ok && dut.pb_cp02h[j] == fbank(p, r);
          if (dut.sk_cp02h[j] && !dut.pm_cp02h[j])
            slots_ok = slots_ok && dut.sa_cp02h[j*AW +: AW] == faddr(p, r) && dut.sb_cp02h[j] == fbank(p, r);
        end
      end
    end
    tbl_ok = dut.cmv_cp02h == c0q && (!c0q || dut.cmw_cp02h == cwq);
    for (int i = 0; i < NW; i++)
      if (c0q && cwq == WW'(i)) tbl_ok = tbl_ok && dut.cmp_cp02h == plc[i*WP +: WP];
    for (int i = 0; i < NW; i++)
      tbl_ok = tbl_ok && dut.tp_cp02h[i*WP +: WP] == (tvs[i] ? plc[i*WP +: WP] : {WP{1'b1}});
  end
  logic shadow_ok;
  always @(*) begin
    shadow_ok = (seen2 & ~seen) == '0 && (seen >> FV_WARPS) == '0 && !(&busy) && cr <= WN'(NS);
    for (int j = 0; j < NS; j++) begin
      if (qv[j]) shadow_ok = shadow_ok && qw[j*WW +: WW] < WW'(FV_WARPS) && qr[j*WR +: WR] <= WR'(16);
      if (qt != qh) shadow_ok = shadow_ok && qv[j] == (WI'(WI'(j) - qh) < WI'(qt - qh));
      else          shadow_ok = shadow_ok && qv[j] == qv[0];
    end
  end
  `CCV_ASSERT(h_shadow, shadow_ok)
  `CCV_ASSERT(h_ptr, dut.hp_cp02h == onehot_h && dut.hpb0_cp02h == onehot_h && dut.hpb1_cp02h == onehot_h &&
                     dut.hpa_cp02h == onehot_h && dut.hpl_cp02h == onehot_h && dut.wp_cp02h == onehot_t)
  `CCV_ASSERT(h_held, dut.sv_cp02h == qv && dut.bz_cp02h == busy)
  `CCV_ASSERT(h_slots, slots_ok)
  `CCV_ASSERT(h_table, tbl_ok)
  `CCV_ASSERT(h_leads, dut.rl_cp01h == rq && dut.cl_cp01h == cq && dut.rst_cr01h_n)
  `CCV_ASSERT(h_noread, dut.qv_cp02h == '0 && !dut.v1_cp02h && !dut.v2_cp02h && !dut.v3_cp02h && !dut.v4_cp02h)
`ifdef FV_KILL
  // The kill against its shadow: the entry flops, the capture, the bubble,
  // the dead warps and slots, the epoch, the union and the ack's pipe
  // (nothing sent: no credit to wait for, ccv_pca_rcu_mig's counter at its
  // reset value, the read pipe and skid idle).
  // A dead row's warp was killed, a live row's warp is not dead; and a warp
  // commanded two cycles back whose place the table no longer holds is dead
  // (a kill dropped it, and no command since).
  logic kq_ok;
  always @(*) begin
    kq_ok = 1'b1;
    for (int j = 0; j < NS; j++)
      if (qv[j]) kq_ok = kq_ok && (qd[j] ? kx[qw[j*WW +: WW]] : !sdm[qw[j*WW +: WW]]);
  end
  `CCV_ASSERT(h_kill, kq_ok && (seen2 & ~tvs & ~sdm) == '0 && dut.kvi_cp01h == kv1 && dut.kl_cp01h == kv2 && dut.kmv_cp02h == kv3 &&
                      dut.kbb_cp02h == kbb_s && dut.kbbo_cp02h == kbb_s &&
                      (!kv2 || dut.kmi_cp01h == kmi_s) && (!kv3 || dut.kmm_cp02h == kmm_s) &&
                      dut.dm_cp02h == sdm && (dut.sdk_cp02h & dut.sv_cp02h) == (qd & qv) &&
                      dut.kei_cp01h == cnt && dut.kme_cp02h == skme &&
                      skme == cnt - 2'(kv1) - 2'(kv2 && !kv3) &&
                      (tvs & ~seen2) == '0 && (sdm & ~kx) == '0 && (su & ~kx) == '0)
  `CCV_ASSERT(h_ack, dut.ackm_cp03h == ack && !(ack && dut.kp_cp02h) && dut.kfq_cp02h == arise &&
                     (!dut.kp_cp02h || dut.ku_cp02h == su) && (dut.kp_cp02h || arise || su == '0) &&
                     dut.kc_cp02h == 3'd0 && dut.scq_cp02h == 2'd0 && dut.mcr_cp02h == dut.mcr_rst_cp02h)
`else
  // No kill (kv held low): its lead, capture and bubble idle, no warp dead,
  // and no held row's slot marked dead.
  `CCV_ASSERT(h_nokill, !dut.kl_cp01h && !dut.kmv_cp02h && !dut.kbb_cp02h && !dut.kbbo_cp02h &&
                        dut.dm_cp02h == '0 && (dut.sdk_cp02h & dut.sv_cp02h) == '0)
`endif
  `CCV_ASSERT(h_credits, cr + qn + WN'(rq) + WN'(rcr) == WN'(NS) && dut.u_rcr.g_owed.owed_q == '0)
`ifndef FV_READ
  // Step 3b's state with no div_in and no restore: nothing closes, nothing
  // pends, the tail and the pick stay idle and the done credit full; and a
  // warp's row 16, landed once (r16s), is in exactly one place: held in a
  // slot, written last cycle (w16o) or written before (r16).
  logic map_ok;
  always @(*) begin
    map_ok = (dut.r16_cp02h & dut.w16o_cp02h) == '0 && dut.w16v_cp02h == (|dut.w16o_cp02h);
    for (int i = 0; i < NW; i++) begin
      logic [WN-1:0] n16;
      n16 = '0;
      for (int j = 0; j < NS; j++)
        n16 = n16 + WN'(qv[j] && qw[j*WW +: WW] == WW'(i) && qr[j*WR +: WR] == WR'(16));
      // A killed warp's row 16 may be dropped, or its place's bit cleared.
      if (kx[i]) map_ok = map_ok && n16 + WN'(dut.r16_cp02h[i]) + WN'(dut.w16o_cp02h[i]) <= WN'(r16s[i]);
      else       map_ok = map_ok && n16 + WN'(dut.r16_cp02h[i]) + WN'(dut.w16o_cp02h[i]) == WN'(r16s[i]);
    end
  end
  `CCV_ASSERT(h_map, map_ok && !dut.dqv_cp02h && dut.dqh_cp02h == '0 && dut.dv_cp02h == '0 &&
                     dut.pd_cp02h == '0 && dut.pdu_cp02h == '0 && dut.tv_cp02h == '0 &&
                     dut.trd_cp02h == '0 && !dut.pkv_cp02h && !dut.dov_q_cp03h && !dut.dpe_cp02h &&
                     dut.dcr_cp02h == dut.dcr_rst_cp02h && !dut.dgs_cp02h)
  // FA-8's beats, idle with no div_in and no restore: no beat lands, the
  // next to land is beat 0, and no state goes out, its next beat beat 0.
  localparam int NRF = ccv_prov_pkg::CCV_FET_MIG_BEATS;
  `CCV_ASSERT(h_beats, !dut.div_fl_cp01h && !dut.div_cs_cp02h && dut.div_bnh_cp02h == NRF'(1) &&
                       !dut.fp_cp02h && dut.fbh_cp02h == NRF'(1) && dut.div_b0h_cp02h)
  // With no div_in, no kill and no restore, a demotion never closes, so RCU
  // commands a warp once (one open demotion a warp: eng_div_cmd_on_open).
  always @(posedge clk) if (c0) assume (!seen[cw]);               // a warp commanded once
  // Its open demotion: set two cycles after the command (L+1), so within
  // seen2; and the command at L+1 finds its warp not yet in seen2.
  `CCV_ASSERT(h_div, (dut.div_tv_cp02h & ~seen2) == '0 && !(c0q && seen2[cwq]))
`endif

`ifdef FV_READ
  // ---- Step 2's decode miter (FV_READ; the dec target alone) --------------
  // Restores and both credits are free here (the no-restore and nothing-owed
  // assumptions above are off), and the write side's properties are not
  // claimed: run-formal.sh proves only the *_dec assertions, which hold
  // whatever the credits and the queue do. Q3 and Q12 of docs/
  // pca-rtl-partition.md, in the pipeline's form: what the staged decode
  // delivers at s+4 is a one-stage decode of the word the macro returned
  // for that read at s+2.
  // A read seen at the ports, at s: a bank's instances enabled, not written
  // (the macro samples ce and addr at s's edge and returns rdata from s+2).
  logic [NB-1:0] rpb;
  assign rpb = {sce[NSL] & !swe[NSL], sce[0] & !swe[0]};
  logic          prd;
  assign prd = |rpb;
  // The shadow's pipe: valids, the bank, the word at s+2 (X3) and at s+3
  // to s+4 (X4), and the one-stage reference decode of X4.
  logic rv1 = 1'b0, rv2 = 1'b0, rv3 = 1'b0, rv4 = 1'b0;
  logic rb1 = 1'b0, rb2 = 1'b0, rb3 = 1'b0, rb4 = 1'b0;
  logic [NSL*SW-1:0] x3 = '0, x4 = '0;
  logic [NSL*R-1:0]  xsyn;
  logic [NSL*K-1:0]  xq;
  logic [NSL-1:0]    xsec, xded, xpde;
  for (genvar i = 0; i < NSL; i++) begin : g_ref
    ccv_common_secded_syn #(.K(K)) u_rsyn (
      .data (x4[i*SW +: K]),
      .chk  (x4[i*SW + K +: R]),
      .syn  (xsyn[i*R +: R])
    );
    ccv_common_secded_fix #(.K(K)) u_rfix (
      .data (x4[i*SW +: K]),
      .syn  (xsyn[i*R +: R]),
      .q    (xq[i*K +: K]),
      .sec  (xsec[i]),
      .ded  (xded[i])
    );
    // A double error, as the spec defines it: a nonzero syndrome with the
    // word's parity even.
    assign xpde[i] = (xsyn[i*R +: R] != '0) & !(^x4[i*SW +: SW]);
  end
  logic sue;                    // the shadow's ue at s+4: every read in flight dropped (F4)
  assign sue = rv4 & (|xpde);
  // The ECC events, a cycle after s+4 (ccv_common_err's payload): each
  // instance's flag, and per slice the ue and the syndrome.
  logic [NI-1:0]    xev = '0;
  logic [NSL-1:0]   xeu = '0;
  logic [NSL*R-1:0] xes = '0;
  always_ff @(posedge clk) begin
    if (!up) begin
      rv1 <= 1'b0; rv2 <= 1'b0; rv3 <= 1'b0; rv4 <= 1'b0;
      xev <= '0;
    end else begin
      rv1 <= prd & !sue;
      rv2 <= rv1 & !sue;
      rv3 <= rv2 & !sue;
      rv4 <= rv3 & !sue;
      xev <= {(rv4 & rb4) ? (xsec | xded) : '0, (rv4 & !rb4) ? (xsec | xded) : '0};
    end
    rb1 <= rpb[1];
    rb2 <= rb1;
    rb3 <= rb2;
    rb4 <= rb3;
    if (rv4) begin
      xeu <= xded;
      xes <= xsyn;
    end
    if (rv2) x3 <= rb2 ? srd[NSL*SW +: NSL*SW] : srd[0 +: NSL*SW];
    if (rv3) x4 <= x3;
  end
  // The claims.
  `CCV_ASSERT(pipe_dec, dut.v1_cp02h == rv1 && dut.v2_cp02h == rv2 && dut.v3_cp02h == rv3 && dut.v4_cp02h == rv4)
  `CCV_ASSERT(fix_dec, !rv4 || (dut.q4_cp02h == xq && dut.sec_cp02h == xsec && dut.ded_cp02h == xded))
  `CCV_ASSERT(ue_dec, !rv4 || dut.ue_now_cp02h == (|xpde))
  `CCV_ASSERT(ecc_lead, ecl == {rv4 & rb4, rv4 & !rb4})
  `CCV_ASSERT(ecc_dec, ecv == xev && (xev == '0 || (ecu == xeu && ecs == xes)))
  // The code's side of the stop, that a double error (xpde) is one the fix
  // calls ded, is a fact of the code alone: test/pca/fv_ded.sv proves it for
  // every word, combinationally, where here it would cost the induction an
  // XOR identity per frame.
  // Helpers, the induction's strengthening; each a claim of its own.
  `CCV_ASSERT(h_one_dec, !(&rpb))
  `CCV_ASSERT(h_copies_dec, dut.rno_cp02h == dut.rn_cp02h && dut.q0o_cp02h == dut.q0p_cp02h &&
                            dut.hbqo_cp02h == dut.hbq_cp02h &&
                            // the read port's copies (3b-2: rdxo, its own enable term)
                            dut.qvo_cp02h == dut.qv_cp02h[0] && dut.ueso_cp02h == dut.ue_stop_cp02h &&
                            dut.b1oko_cp02h == dut.b1ok_cp02h &&
                            dut.rzf_cp02h == (!dut.rz_cp02h || (!dut.fp_cp02h && !dut.fvq_cp02h && dut.fnz_cp02h)) &&
                            dut.rok_cp02h == dut.rzf_cp02h)
  // No kill (kv held low): its lead, capture and the read's bubble idle.
  `CCV_ASSERT(h_nokill_dec, !dut.kl_cp01h && !dut.kmv_cp02h && !dut.kbb_cp02h && !dut.kbbo_cp02h)
  `CCV_ASSERT(h_bank_dec, (!rv1 || dut.t1b_cp02h == rb1) && (!rv2 || dut.t2b_cp02h == rb2) &&
                         (!rv3 || dut.t3b_cp02h == rb3) && dut.el_cp02h == {rv4 & rb4, rv4 & !rb4})
  `CCV_ASSERT(h_word_dec, (!rv3 || dut.w3_cp02h == x3) && (!rv4 || dut.w4_cp02h == x4))
  `CCV_ASSERT(h_syn_dec, !rv4 || (dut.syn_cp02h == xsyn && dut.pde_cp02h == (|xpde)))
`ifdef FV_REACH
  `CCV_ASSERT(reach_decode, !(rv4 && |xsec))                  // a corrected word decoded
  `CCV_ASSERT(reach_ue, !(sue && rv3))                        // a ue dropping a read behind it
`endif
`endif

`ifdef FV_REACH
  // Non-vacuity (run-formal.sh): each must FAIL, its counterexample the
  // witness that the assumptions leave the case reachable.
  `CCV_ASSERT(reach_write, !may)
  `CCV_ASSERT(reach_write_q2, !(may && hb4))                  // a row ahead of its command
  `CCV_ASSERT(reach_with_cmd, !(rq && c0 && rw == cw))        // a row with its command
  `CCV_ASSERT(reach_bank_wait, !(hv && hseen && busy[bank]))
  `CCV_ASSERT(reach_full, !(qn == WN'(NS)))
  `CCV_ASSERT(reach_row16, !(may && hr == WR'(16) && hp[WP-1]))
`ifdef FV_KILL
  `CCV_ASSERT(reach_drop, !hdrop)                             // a dead row dropped
  `CCV_ASSERT(reach_ack, !arise)                              // a kill acked
  `CCV_ASSERT(reach_kill_live, !(may && kx[hw]))              // a killed warp's row written, after its command
  `CCV_ASSERT(reach_drop_held, !(hdrop && !qb[qh] && kx[hw] && hseen)) // a row held live, then killed
`endif
`endif
endmodule

`undef CCV_CLK
`undef CCV_RST
