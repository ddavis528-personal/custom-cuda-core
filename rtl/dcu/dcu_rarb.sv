//===-- dcu_rarb.sv - DCU response-slot arbiter (MA-67, DI-142 to DI-148) --===//
//
// Spec: docs/design-snapshots/dcu-spec.md (live: CCV per-block architecture
//       specs, DCU tab, rev 216: the module partition's dcu_rarb row,
//       "Response slots and late answers (MA-67)", "Where the park, pin and
//       level sit (DI-142, MA rev 451)", the hit pipeline's D3 row, the fill
//       path's F+2 row and "Answer slots").
//
// One instance, at D3. Two decisions a cycle, each flopped:
//
// The slots at D3 (launching at D4). Each of the CCV_DCACHE_LOOKUPS slots of
// ccv_dcu_miu_rsp takes at most one answer:
//   0. a bank's answer on its own slot (alate clear): a contracted first-pass
//      hit, or a parked answer's re-read on the slot its go promised; and a
//      store's ack on its lookup's slot (DI-189 (6), MA's ruling: dcu_bctl's
//      ack lane, a second request a bank, beside its answer). An ack has no
//      source (dcu_rslot routes zero data and check bits, a valid code
//      word) and its own flopped bit, sak, for hit; its req_id is its lane's;
//   then, in this order, the k-th on the k-th slot free of those,
//   1. a bank's late answer whose lookup has waited CCV_DCU_BANK_AGE,
//      lowest bank first;
//   2. fill answers, the oldest listed buffer first, each buffer's in list
//      order (F+2: one slot a merged request);
//   3. the banks' other late answers, lowest bank first.
// A slot's credit is checked after the choice (DI-148, MA rev 456): a late bank
// answer takes its slot only with a credit beyond the promises not yet at
// D3, a fill answer only if its slot and every free slot before it have one
// (so a buffer's answers stay in order). A late bank answer that finds no
// slot, or no credit on it, is lost: its bank's lost bit, flopped, tells
// dcu_park to take its descriptor at D4. A fill answer that finds none
// waits in its buffer. Each slot's valid, its one-hot source (8 banks, then
// the 4 fill buffers: dcu_rslot's 12:1 route), a fill answer's list index
// and the answer's req_id (the channel's lead_req_id, zero when the slot is
// idle) are flopped; so is the count each buffer gave (atk, to dcu_fill).
//
// The fill answers owed. This module keeps its own count per buffer,
// loaded at the listing lead from the banks' entry read (dcu_fill's fcnt,
// the same wires; only the fill's bank's is not zero) and less its takes,
// so no answer waits on dcu_fill's flopped count. The count is held a cycle
// behind (before last cycle's takes, less them as it is read), and so are
// the sums of what the older buffers and all of them owe: the takes are
// always the first owed in age order, so each sum now is the held one less
// last cycle's takes, a thermometer shift (WT wide: exact).
//
// The re-read go at L-5 (DI-144, DI-147). For a launch at L a parked
// answer's re-read reads at L-3 and dcu_bctl arbitrates it at L-4, so the go
// is decided at L-5 = G. A slot is free at L when no ccv_miu_dcu_req valid
// is on it at G (the wire: a lookup there answers at G+5, dropped or not).
// Fill answers rank ahead (MA rev 421 (a), narrowed by MA rev 467 (1)): no
// go on a fill's take cycle F (fpend: its count unknown), and the k-th go
// only while the free slots at L outnumber the fill answers owed by k (lim,
// formed beside the ranking), at the lead (F+1) its count from fcnt (MA on
// DI-169 (a): one held cycle a fill, CCV_DCU_FILL_HOLD). A bank may have a go when its dcu_park wants
// and it had no go last cycle (DI-146: dcu_park's want is a cycle behind the
// go). No dcu_bctl free bit holds it (MA rev 571 (4a), withdrawing it as MA
// 468 did): the go wins its bank and dcu_bctl yields. Old parks first (dcu_park's old
// bit), then the lowest bank; the k-th such bank takes the k-th free slot
// whose credits exceed every promise not yet launched (MA rev 467 (2): the
// spare credit is a flop formed a cycle ahead, so it is among the free
// slots, ahead of the ranking; late and fill answers still check theirs
// after the choice, DI-148). The go and its slot are flopped to
// dcu_bctl (the requester) and dcu_park; the promise is held here, a slot a
// stage, until its D3, where its bank's answer arrives on that slot with
// alate clear.
//
// The rsp credits. Per slot of ccv_dcu_miu_rsp, the credits in use as a
// thermometer, up a launch and down a credit back, last cycle's launch
// added as it is read. A credit back is captured in a flop first (the
// channel's own pulse: a "credit" waiver, charged to DCU's 2%, Daniel's
// ruling on RI-14); the count's gate is on when a slot has a launch or a
// return and not both, so it changes every cycle it is on. An answer on its
// own slot always takes it, and the assertion holds a credit there (MIU
// takes every response as it lands, sim/miu/miu_block.cpp).
//
// The slot-guarantee level. Each listed buffer's answers age from the cycle
// they are ready (its listing). The level is the OR of the 8 dcu_park old
// bits and, per buffer, still owing answers aged CCV_DCU_PARK_W_FILL or
// more, flopped; that flop drives ccv_dcu_miu's port and nothing here.
//
// Depth (25 NGD): the fill side runs from this module's flops alone; the
// credits are off the slots' order; the prefix counts are per group (aged
// banks, the buffers' blocks, other banks), merged as saturating
// thermometers. The ports' valids, the counts given and the takes' copies
// are kept apart from this module's own (NGD-7, fanout).
//
// Clock gating (CG-5: every enable is this module's own flops). The D3
// decision's flops (the slots' valids, sources, list indices and req_ids,
// the lost bits, the counts given) behind the banks' answer lead (dcu_bctl's
// D2 flop of the answer to come), any buffer owing (before last cycle's
// takes) and any of them set; the fill state behind fpend's flop (a fill
// landed and not yet listed: on at the listing lead, which the assertion
// holds) and any buffer owing; the credits as above; the go, its slot and
// the newest promise behind a go possible last cycle (some bank wanting and
// free; not the fill hold, which would hold F+1 as well: MA on DI-169 (a))
// or a go set, so a go waits a cycle after its first
// chance, which the bench's model holds; the older promises behind any set.
// The leads' and the level's flops and the flopped reset are ungated,
// within the allowance; the ack lane's slot reservations (kres, from its
// lead) are waived as a lead (rtl/cg-waivers.json, RI-15).
//
// Stage tags: the decision cycle is 05 (D3, and G for the go: both read
// flops, and the req valids from the wire), the flops 06. Every input is
// read in the decision's cycle, so the leads (a cycle ahead of what they
// lead) are tagged 05 here too; the logic that reads the state's flops is
// at their stage, 06, as is the state itself.
//
// Control (build): CCV_CTL_RARB_REREAD_BEFORE_FILL, a go as if no fill answer
// were owed (the DCU model's dcu-reread-before-fill); the bench must fail.
// CCV_CTL_RARB_LEAD_UNCOUNTED, the lead's count left out of the go's fill
// answers (rarb-lead-uncounted); the bench must fail.
// CCV_CTL_RARB_HOLD_ONE_MORE, a fill's hold of every go kept through F+1:
// rarb_fill_hold must fail.
// CCV_CTL_RARB_ACK_COLLIDE (ack-lane-collide, DI-189 (6)): the second lane
// dropped, an ack lost when its bank answers in the same cycle; the bench
// must fail. CCV_CTL_RARB_GO_BLOCKED (go-blocked, MA rev 571 (4a)): a go
// held while its bank has an answer next cycle, the bank's answer winning
// it as the withdrawn free bit did; the bench must fail.
// CCV_CTL_RARB_GO_BOOKED (go-booked, MA rev 576-579): a go granted over
// dcu_bctl's bkw and fhq; the bench must fail.
//
// Not here: refill notices (CCV_DCU_NOTICE = 0: no promised fill answer),
// and the select's copies per 137-bit group for dcu_rslot's fanout (with
// dcu_rslot).
//
// test/dcu/rarb_tb.cpp holds this module to a value model of the same
// rules, written as the DCU model's slot loop (sim/dcu/dcu_core.cpp, the
// response ranking and parkReread), a slot at a time.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK dcu_core_clk
`define CCV_RST rst_r01h
module dcu_rarb #(
  parameter  int NBK   = ccv_params_pkg::CCV_DCU_BANKS,               // 8
  parameter  int NS    = ccv_prov_pkg::CCV_DCACHE_LOOKUPS,          // rsp slots, 4
  parameter  int NFB   = ccv_params_pkg::CCV_CREDIT_DEPTH,            // fill buffers, 4
  parameter  int NCR   = ccv_params_pkg::CCV_CREDIT_DEPTH,            // rsp credits a slot, 4
  parameter  int LD    = 4,                                           // merge list
  parameter  int WI    = ccv_prov_pkg::CCV_P_W_REQ_MIU_DCU,           // req_id
  parameter  int WLE   = ccv_prov_pkg::CCV_P_W_REQ_MIU_DCU + 7,       // list item, req_id on top
  parameter  int PWF   = ccv_prov_pkg::CCV_DCU_PARK_W_FILL,         // a fill answer's level age, 4
  localparam int WSL   = NS > 1 ? $clog2(NS) : 1,                     // 2
  localparam int WLC   = $clog2(LD + 1),                              // 3
  localparam int WLI   = LD > 1 ? $clog2(LD) : 1,                     // 2
  localparam int WCR   = $clog2(NCR + 1),                             // 3
  localparam int NSRC  = NBK + NFB,                                   // 12
  localparam int NC    = 2 * NBK + NFB * LD,                          // ranked candidates, 32
  localparam int NG    = 2 * NBK,                                     // go candidates, 16
  localparam int WAG   = 3,                                           // fill age, saturating
  localparam int NP    = 4,                                           // promise stages, G+1 to G+4
  localparam int WT    = NFB * LD                                     // the fill sums: all a buffer set can owe, 16
) (
  input  logic                   dcu_core_clk,
  input  logic                   rst_n,
  // dcu_bctl, per bank: the lead (D2: an answer next cycle) and the D3
  // answer: its req_id, its slot, late (not its own slot) and aged (its
  // lookup has waited CCV_DCU_BANK_AGE).
  input  logic [NBK-1:0]         avl_cc05h,
  // and of those, an answer on its own slot (its slot beside it): the
  // leads of dcu_rslot's lead (DI-149).
  input  logic [NBK-1:0]         aown_cc05h,
  input  logic [NBK*WSL-1:0]     aoslot_cc05h,
  input  logic [NBK-1:0]         av_cc05h,
  input  logic [NBK*WI-1:0]      arid_cc05h,
  input  logic [NBK*WSL-1:0]     aslot_cc05h,
  input  logic [NBK-1:0]         alate_cc05h,
  input  logic [NBK-1:0]         aage_cc05h,
  // dcu_bctl, per bank: the store's ack lane (DI-189 (6), MA's ruling: a
  // second request, not a dcu_rslot source). The lead (D2: a store lookup,
  // its slot on aoslot beside it) and the D3 ack: valid, req_id and slot,
  // all from dcu_bctl's flops. MIU reads an ack's hit and req_id alone (an
  // ack carries no data, sim/miu/miu_block.cpp), so both come from this lane,
  // never the bank's shared answer.
  input  logic [NBK-1:0]         kl_cc05h,
  input  logic [NBK-1:0]         kv_cc05h,
  input  logic [NBK*WI-1:0]      krid_cc05h,
  input  logic [NBK*WSL-1:0]     kslot_cc05h,
  // dcu_fill, per buffer: the listing lead (its capture, one hot) and the
  // merge list once listed; whether a landed fill is not yet listed (from
  // its take to its lead, both included). The banks' entry counts, read at
  // the lead (dcu_fill's fcnt: only the fill's bank's is not zero).
  input  logic [NFB-1:0]         bnl_cc05h,
  input  logic [NBK*WLC-1:0]     fcnt_cc05h,
  input  logic [NFB*LD*WLE-1:0]  blist_cc05h,
  input  logic                   fpend_cc05h,
  // ccv_dcu_miu_rsp's credits back, a slot each.
  input  logic [NS-1:0]          crt_cc05h,
  // The go's inputs at G: ccv_miu_dcu_req's valids from the wire; dcu_park's
  // want and old bits; dcu_bctl's bkw (a booked write's access within G + 1
  // to G + 3) and fhq (a fill held past its hold), data from its flops, either
  // of which withholds the bank's go (MA rev 576-579).
  input  logic [NS-1:0]          rv_cc05h,
  input  logic [NBK-1:0]         want_cc05h,
  input  logic [NBK-1:0]         old_cc05h,
  input  logic [NBK-1:0]         bkw_cc05h,
  input  logic [NBK-1:0]         fhq_cc05h,
  // The slots at D4: valid (ccv_dcu_miu_rsp's), lead_req_id, the source
  // (one-hot, banks then buffers) and a fill answer's list index.
  output logic [NS-1:0]          sv_cc06h,
  output logic [NS*WI-1:0]       srid_cc06h,
  output logic [NS*NSRC-1:0]     ssel_cc06h,
  output logic [NS*WLI-1:0]      sfi_cc06h,
  // Per slot: it carries a store's ack (no source: hit 1, no data).
  output logic [NS-1:0]          sak_cc06h,
  // Per bank: its late answer found no slot (dcu_park); its go and slot
  // (dcu_bctl and dcu_park).
  output logic [NBK-1:0]         lost_cc06h,
  output logic [NBK-1:0]         go_cc06h,
  output logic [NBK*WSL-1:0]     gslot_cc06h,
  // Per buffer: the answers taken (dcu_fill).
  output logic [NFB*WLC-1:0]     atk_cc06h,
  // The slot-guarantee level (ccv_dcu_miu).
  output logic                   lvl_cc06h,
  // dcu_rslot's lead (DI-149, MA rev 457): per slot, it may carry an
  // answer next cycle (a superset of next cycle's valid).
  output logic [NS-1:0]          sl_cc06h
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge dcu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // A saturating sum of two counts held as thermometers (t[k]: more than k).
  function automatic logic [NS-1:0] thadd(input logic [NS-1:0] a, input logic [NS-1:0] b);
    for (int k = 0; k < NS; k++) begin
      thadd[k] = a[k] | b[k];
      for (int i = 0; i < k; i++) thadd[k] = thadd[k] | (a[i] & b[k-1-i]);
    end
  endfunction

  function automatic logic [NS-1:0] onehot(input logic [NS-1:0] th);
    for (int k = 0; k < NS; k++) onehot[k] = (k == 0 ? 1'b1 : th[k-1]) && !th[k];
  endfunction
  function automatic logic [NS-1:0] thshift(input logic [NS-1:0] th, input int j);
    for (int k = 0; k < NS; k++) thshift[k] = k < j ? 1'b1 : th[k-j];
  endfunction
  function automatic logic [WT-1:0] thaddw(input logic [WT-1:0] a, input logic [WT-1:0] b);
    for (int k = 0; k < WT; k++) begin
      thaddw[k] = a[k] | b[k];
      for (int i = 0; i < k; i++) thaddw[k] = thaddw[k] | (a[i] & b[k-1-i]);
    end
  endfunction
  // A WT-wide count (a thermometer) less a count one hot, no lower than 0.
  function automatic logic [WT-1:0] thsubw(input logic [WT-1:0] a, input logic [NS:0] gh);
    for (int k = 0; k < WT; k++) begin
      thsubw[k] = 1'b0;
      for (int m = 0; m < NS + 1; m++)
        if (k + m < WT) thsubw[k] = thsubw[k] | (gh[m] & a[k+m]);
    end
  endfunction

  // ---- The flops' declarations --------------------------------------------
  // Ungated: the leads, a go possible, the level.
  logic            fq_q_cc06h, gq_q_cc06h, lvl_q_cc06h;
  // dcu_rslot's lead, per slot (the port's and this module's enables, one
  // flop: it drives the port straight and the gates' ORs).
  logic [NS-1:0]   sl_q_cc06h;
  // Credit returns, captured (waived: credit).
  logic [NS-1:0]   crf_q_cc06h;
  // The D3 decision.
  // The slots' valids and the counts given: the ports' copies and this
  // module's (NGD-7).
  (* keep *) logic [NS-1:0] sv_q_cc06h;
  (* keep *) logic [NS-1:0] svk_q_cc06h;
  logic [NSRC-1:0] ssel_q_cc06h [NS];
  logic [NS-1:0]   kres_q_cc06h;        // the ack lane's slots, from its lead
  logic [NS-1:0]   sak_q_cc06h;
  logic [WLI-1:0]  sfi_q_cc06h [NS];
  logic [WI-1:0]   srid_q_cc06h [NS];
  logic [NBK-1:0]  lost_q_cc06h;
  (* keep *) logic [WLC-1:0] atk_q_cc06h [NFB];
  (* keep *) logic [WLC-1:0] atkk_q_cc06h [NFB];
  // The fill state: the answers owed (ot[b][j]: more than j), the list
  // index before last cycle's takes, the answers' age and the order
  // (older[i][b]: i listed before b).
  logic [LD-1:0]   ot_q_cc06h  [NFB];
  logic [WLI-1:0]  tk_q_cc06h  [NFB];
  logic [WAG-1:0]  fag_q_cc06h [NFB];
  logic [NFB-1:0]  older_q_cc06h [NFB];
  // The answers owed by the buffers older than each and by all, before last
  // cycle's takes (exact: WT is every answer the buffers can owe), and the fill answers taken last cycle
  // (a thermometer): the takes are the first owed in age order, so the sums
  // now are these less it.
  logic [WT-1:0]   fsa_q_cc06h [NFB];
  logic [WT-1:0]   fst_q_cc06h;
  // The takes one hot, a copy for each sum (fanout).
  (* keep *) logic [NS:0] ftk_q_cc06h [NFB+1];
  // The credits in use, last cycle's launch not yet counted (ocr[s][k]:
  // more than k).
  logic [NCR-1:0]  ocr_q_cc06h [NS];
  // The go: per bank (two copies: the port's and this module's), its slot,
  // and the promises by stage (pp[k]: a go k + 1 cycles back; its answer is
  // at D3 when k = NP - 1).
  (* keep *) logic [NBK-1:0] go_q_cc06h;
  (* keep *) logic [NBK-1:0] goo_q_cc06h;
  logic [WSL-1:0]  gsl_q_cc06h [NBK];
  logic [NS-1:0]   pp_q_cc06h [NP];

  // ---- From this module's state alone (beside the inputs) -----------------
  // Each slot's credits now, net of the launch decided last cycle; whether
  // it has one beyond the promises not yet at D3 (a late answer's), and
  // beyond every promise (a go's).
  // Both are formed for either launch last cycle and the launch's own copy
  // picks one, so the launch flop is not at the head of the ranking; with
  // the credits in use a thermometer, each is one of its bits by the count
  // of promises.
  logic [NS-1:0] crl_cc06h, crg_cc06h;
  always_comb begin
    for (int s = 0; s < NS; s++) begin
      logic [3:0] p3, p4;                // the promises' count, one hot
      logic       l0, l1, g0, g1;
      for (int c = 0; c < 4; c++) begin
        p3[c] = 2'(pp_q_cc06h[0][s]) + 2'(pp_q_cc06h[1][s]) + 2'(pp_q_cc06h[2][s]) == 2'(c);
        p4[c] = 3'(pp_q_cc06h[0][s]) + 3'(pp_q_cc06h[1][s]) + 3'(pp_q_cc06h[2][s]) + 3'(pp_q_cc06h[3][s]) == 3'(c);
      end
      l0 = 1'b0;
      l1 = 1'b0;
      g0 = 1'b0;
      g1 = 1'b0;
      for (int c = 0; c < 4; c++) begin
        if (NCR - 1 - c >= 0) begin
          l0 = l0 | (p3[c] & !ocr_q_cc06h[s][NCR-1-c]);
          g0 = g0 | (p4[c] & !ocr_q_cc06h[s][NCR-1-c]);
        end
        if (NCR - 2 - c >= 0) begin
          l1 = l1 | (p3[c] & !ocr_q_cc06h[s][NCR-2-c]);
          g1 = g1 | (p4[c] & !ocr_q_cc06h[s][NCR-2-c]);
        end
      end
      crl_cc06h[s] = (svk_q_cc06h[s] & l1) | (!svk_q_cc06h[s] & l0);
      crg_cc06h[s] = (svk_q_cc06h[s] & g1) | (!svk_q_cc06h[s] & g0);
    end
  end
  // The go's spare credit (MA rev 467 (2)), a flop formed a cycle ahead:
  // spq[j][s], slot s's credits next cycle, net of the launch now in svk,
  // exceed the promises then at G+2 to G+4 (pp[0..2] now) by j more; the go
  // reads spq[svk + pp[0]], its launch and newest promise from flops, so
  // its free slots are those with a spare credit, ahead of the ranking.
  // A slot's credit in use goes up with a launch and down with a credit back
  // (the credits in use, below).
  logic [NS-1:0] crup_cc06h;
  assign crup_cc06h = svk_q_cc06h & ~crf_q_cc06h;
  logic [NS-1:0] crdn_cc06h;
  assign crdn_cc06h = crf_q_cc06h & ~svk_q_cc06h;
  logic [NS-1:0] spq_q_cc06h [3];
  logic [NS-1:0] spn_cc06h [3];
  always_comb begin
    for (int s = 0; s < NS; s++) begin
      logic [NCR-1:0] o;
      logic [1:0]     c;
      o = (crup_cc06h[s] ? {ocr_q_cc06h[s][NCR-2:0], 1'b1} :
           crdn_cc06h[s] ? {1'b0, ocr_q_cc06h[s][NCR-1:1]} : ocr_q_cc06h[s]);
      c = 2'(pp_q_cc06h[0][s]) + 2'(pp_q_cc06h[1][s]) + 2'(pp_q_cc06h[2][s]);
      for (int j = 0; j < 3; j++) begin
        spn_cc06h[j][s] = 1'b0;
        for (int u = 0; u < 4; u++)
          if (NCR - 1 - u - j >= 0) spn_cc06h[j][s] = spn_cc06h[j][s] | (c == 2'(u) && !o[NCR-1-u-j]);
      end
    end
  end
  logic [NS-1:0] spg_cc06h;            // a spare credit for a go, now
  always_comb begin
    for (int s = 0; s < NS; s++)
      spg_cc06h[s] = pp_q_cc06h[0][s] ? (svk_q_cc06h[s] ? spq_q_cc06h[2][s] : spq_q_cc06h[1][s])
                                      : (svk_q_cc06h[s] ? spq_q_cc06h[1][s] : spq_q_cc06h[0][s]);
  end
  // Each buffer: owes an answer; its list index now; the answers owed by
  // the buffers listed before it, and by all (saturating thermometers).
  function automatic logic [NS-1:0] lth(input logic [LD-1:0] t);
    for (int k = 0; k < NS; k++) lth[k] = k < LD ? t[k] : 1'b0;
  endfunction
  logic [LD-1:0]  oe_cc06h [NFB];       // owed now: ot less last cycle's takes
  logic [NFB-1:0] fow_cc06h;            // owes an answer now
  logic [NFB-1:0] fowr_cc06h;           // owed one before last cycle's takes
  logic [WLI-1:0] tke_cc06h [NFB];
  logic [NS-1:0]  fa_cc06h [NFB];
  logic [NS-1:0]  ftot_cc06h;
  logic [WT-1:0]  fae_cc06h [NFB];
  logic [WT-1:0]  fte_cc06h;
  always_comb begin
    for (int b = 0; b < NFB; b++) begin
      for (int j = 0; j < LD; j++) begin
        oe_cc06h[b][j] = 1'b0;
        for (int m = 0; j + m < LD; m++) oe_cc06h[b][j] = oe_cc06h[b][j] | (atkk_q_cc06h[b] == WLC'(m) && ot_q_cc06h[b][j+m]);
      end
      fow_cc06h[b]  = oe_cc06h[b][0];
      fowr_cc06h[b] = ot_q_cc06h[b][0];
      tke_cc06h[b] = tk_q_cc06h[b] + WLI'(atkk_q_cc06h[b]);
      fae_cc06h[b] = thsubw(fsa_q_cc06h[b], ftk_q_cc06h[b]);
      fa_cc06h[b]  = fae_cc06h[b][NS-1:0];
    end
    fte_cc06h  = thsubw(fst_q_cc06h, ftk_q_cc06h[NFB]);
    ftot_cc06h = fte_cc06h[NS-1:0];
  end
  // The req_id and list index of each buffer's j-th answer from now.
  logic [WI-1:0]  brid_cc05h [NFB][LD];
  logic [WLI-1:0] bli_cc06h [NFB][LD];
  always_comb begin
    for (int b = 0; b < NFB; b++)
      for (int j = 0; j < LD; j++) begin
        bli_cc06h[b][j]  = tke_cc06h[b] + WLI'(j);
        brid_cc05h[b][j] = '0;
        for (int i = 0; i < LD; i++)
          brid_cc05h[b][j] = brid_cc05h[b][j] |
                             ({WI{bli_cc06h[b][j] == WLI'(i)}} & blist_cc05h[(b*LD + i)*WLE + WLE - WI +: WI]);
      end
  end

  // ---- The D3 ranking ---------------------------------------------------------
  // Answers on their own slot, and the slots left to the late ones.
  logic [NS-1:0]  used0_cc05h, usedr_cc06h, fr_cc06h, pcs_cc06h;
  logic [NBK-1:0] own0_cc05h;
  logic [NS-1:0]  osel_cc05h [NBK];     // a bank's own slot, one-hot
  // A store's ack takes its own slot as an own-slot answer does (its
  // lookup's: no promise is ever made to it, as for a lookup's answer), a
  // second lane beside the bank's answer: both may be due at D3 (a store
  // lead that lost to a re-read or a waiter's access, MA rev 514 (6)).
  logic [NBK-1:0] kv0_cc05h;
  logic [NS-1:0]  ksel_cc05h [NBK];     // a bank's ack slot, one-hot
  logic [NS-1:0]  kuse_cc05h;           // a slot carrying an ack
  logic [NS-1:0]  uex_cc05h;            // own-slot answers and acks, exact
  always_comb begin
    used0_cc05h = '0;
    kuse_cc05h  = '0;
    for (int b = 0; b < NBK; b++) begin
      own0_cc05h[b] = av_cc05h[b] && !alate_cc05h[b];
`ifdef CCV_CTL_RARB_ACK_COLLIDE
      kv0_cc05h[b] = kv_cc05h[b] && !av_cc05h[b];   // control: one lane a bank, the ack dropped
`else
      kv0_cc05h[b] = kv_cc05h[b];
`endif
      for (int s = 0; s < NS; s++) begin
        osel_cc05h[b][s] = own0_cc05h[b] && aslot_cc05h[b*WSL +: WSL] == WSL'(s);
        ksel_cc05h[b][s] = kv0_cc05h[b] && kslot_cc05h[b*WSL +: WSL] == WSL'(s);
        kuse_cc05h[s]    = kuse_cc05h[s] | ksel_cc05h[b][s];
        used0_cc05h[s]   = used0_cc05h[s] | osel_cc05h[b][s];
      end
    end
    // The slots the ack lane may take, reserved from its lead (a flop: the
    // ranking's depth stays the own-slot answers'); a store that missed
    // holds its slot from the late and fill answers that cycle.
    uex_cc05h   = used0_cc05h | kuse_cc05h;   // what launches on its own slot (the assertions')
    usedr_cc06h = used0_cc05h | kres_q_cc06h;
    fr_cc06h = ~usedr_cc06h;
    // A fill answer's slot and every free slot before it have a credit.
    for (int s = 0; s < NS; s++) begin
      pcs_cc06h[s] = 1'b1;
      for (int u = 0; u < s + 1; u++) pcs_cc06h[s] = pcs_cc06h[s] && (usedr_cc06h[u] || crl_cc06h[u]);
    end
  end
  // fi[s][k]: slot s is the k-th free one.
  logic [NS-1:0] fi_cc05h [NS];
  always_comb begin
    for (int s = 0; s < NS; s++) begin
      logic [2:0] n;
      n = '0;
      for (int u = 0; u < s; u++) n = n + 3'(fr_cc06h[u]);
      for (int k = 0; k < NS; k++) fi_cc05h[s][k] = fr_cc06h[s] && n == 3'(k);
    end
  end
  // The late bank answers: aged (A) and the rest (B), each with the count of
  // its group's ahead of it.
  logic [NBK-1:0] ca_cc05h, cb_cc05h;
  logic [NS-1:0]  pa_cc05h [NBK];       // A's ahead, exclusive
  logic [NS-1:0]  na_cc05h;             // A's count
  logic [NS-1:0]  nl_cc05h;             // every late answer's count
  logic [NS-1:0]  lb_cc06h [NBK];       // B's ahead in all: A's, the fills', B's before it
  always_comb begin
    logic [NS-1:0] p [NBK];
    logic [NS-1:0] q [NBK];
    logic [NS-1:0] x [NBK];
    logic [NS-1:0] y [NBK];
    logic [NS-1:0] u [NBK+1];
    logic [NS-1:0] v [NBK+1];
    for (int b = 0; b < NBK; b++) begin
      ca_cc05h[b] = av_cc05h[b] && alate_cc05h[b] && aage_cc05h[b];
      cb_cc05h[b] = av_cc05h[b] && alate_cc05h[b] && !aage_cc05h[b];
      p[b] = NS'(ca_cc05h[b]);
      x[b] = NS'(av_cc05h[b] && alate_cc05h[b]);
      u[b] = NS'(ca_cc05h[b]);
    end
    u[NBK] = ftot_cc06h;
    // p: A's prefix; x: every late answer's prefix; u: A's suffix, the
    // fills' count after the last bank. B's count ahead, A's + the fills' +
    // B's before it, is x before b + u from b: one add after the trees
    // (NGD: the late and aged bits are the latest inputs here).
    for (int d = 1; d < NBK + 1; d = 2 * d) begin
      for (int b = 0; b < NBK; b++) begin
        q[b] = b >= d ? thadd(p[b], p[b-d]) : p[b];
        y[b] = b >= d ? thadd(x[b], x[b-d]) : x[b];
      end
      for (int b = 0; b < NBK + 1; b++) v[b] = b + d < NBK + 1 ? thadd(u[b], u[b+d]) : u[b];
      for (int b = 0; b < NBK; b++) begin
        p[b] = q[b];
        x[b] = y[b];
      end
      for (int b = 0; b < NBK + 1; b++) u[b] = v[b];
    end
    // p, x inclusive; exclusive is the one below.
    for (int b = 0; b < NBK; b++) begin
      pa_cc05h[b] = b == 0 ? '0 : p[b-1];
      lb_cc06h[b] = b == 0 ? u[0] : thadd(x[b-1], u[b]);
    end
    na_cc05h = p[NBK-1];
    nl_cc05h = x[NBK-1];
  end
  // lv[k]: the k-th in order is a late bank answer (A's come first, then
  // the fills', then B's): from the counts, not the grants (NGD: svk).
  logic [NS-1:0] lv_cc05h;
  always_comb begin
    logic [NS-1:0] naf, nlf;
    naf = thadd(na_cc05h, ftot_cc06h);
    nlf = thadd(nl_cc05h, ftot_cc06h);
    lv_cc05h = na_cc05h | (nlf & ~naf);
  end
  // Each buffer's block starts after A's and the older buffers' answers.
  logic [NS-1:0] fbase_cc06h [NFB];
  always_comb begin
    for (int b = 0; b < NFB; b++) fbase_cc06h[b] = thadd(na_cc05h, fa_cc06h[b]);
  end
  // The fill answers taken now: the free slots before the first one short
  // of credit, less A's, no more than are owed.
  logic [NS-1:0] ftk_nx_cc06h;
  logic [NS:0]   ftkh_nx_cc05h;
  always_comb begin
    logic [NS-1:0] nfp, nah, sh;
    nfp = '0;
    for (int s = 0; s < NS; s++) nfp = thadd(nfp, NS'(fr_cc06h[s] && pcs_cc06h[s]));
    nah = onehot(na_cc05h);
    for (int k = 0; k < NS; k++) begin
      sh[k] = 1'b0;
      for (int m = 0; m < NS; m++)
        if (k + m < NS) sh[k] = sh[k] | (nah[m] & nfp[k+m]);
    end
    ftk_nx_cc06h = sh & ftot_cc06h;
    for (int m = 0; m < NS + 1; m++)
      ftkh_nx_cc05h[m] = (m == 0 ? 1'b1 : ftk_nx_cc06h[m-1]) && (m == NS ? 1'b1 : !ftk_nx_cc06h[m]);
  end
  // Each candidate's order, one-hot (oh[k]: exactly k ahead), and the
  // grants: the k-th candidate takes the k-th free slot.
  logic [NS-1:0] ga_cc05h [NBK];        // ga[b][s]: A bank b takes slot s
  logic [NS-1:0] gb_cc05h [NBK];
  logic [NS-1:0] gf_cc05h [NFB][LD];    // gf[b][j][s]: buffer b's j-th answer
  logic [NS-1:0] lg_cc05h [NS];         // lg[s][k]: slot s takes the k-th late bank answer
  always_comb begin
    for (int s = 0; s < NS; s++)
      for (int k = 0; k < NS; k++) lg_cc05h[s][k] = crl_cc06h[s] && fi_cc05h[s][k];
    for (int b = 0; b < NBK; b++) begin
      logic [NS-1:0] oa, ob;
      oa = onehot(pa_cc05h[b]);
      ob = onehot(lb_cc06h[b]);
      for (int s = 0; s < NS; s++) begin
        ga_cc05h[b][s] = crl_cc06h[s] && ca_cc05h[b] && |(oa & fi_cc05h[s]);
        gb_cc05h[b][s] = crl_cc06h[s] && cb_cc05h[b] && |(ob & fi_cc05h[s]);
      end
    end
    for (int b = 0; b < NFB; b++)
      for (int j = 0; j < LD; j++) begin
        logic [NS-1:0] of;
        of = onehot(thshift(fbase_cc06h[b], j));
        for (int s = 0; s < NS; s++) gf_cc05h[b][j][s] = pcs_cc06h[s] && oe_cc06h[b][j] && |(of & fi_cc05h[s]);
      end
  end
  // lrid[k]: the id of the late bank answer k-th in order (A's, then B's).
  logic [WI-1:0] lrid_cc05h [NS];
  always_comb begin
    for (int k = 0; k < NS; k++) begin
      lrid_cc05h[k] = '0;
      for (int b = 0; b < NBK; b++) begin
        logic [NS-1:0] oa, ob;
        oa = onehot(pa_cc05h[b]);
        ob = onehot(lb_cc06h[b]);
        lrid_cc05h[k] = lrid_cc05h[k] |
                        ({WI{(ca_cc05h[b] && oa[k]) || (cb_cc05h[b] && ob[k])}} & arid_cc05h[b*WI +: WI]);
      end
    end
  end
  // What each slot carries, each bank lost, each buffer gave.
  logic [NS-1:0]   sv_nx_cc05h;
  logic [NSRC-1:0] ssel_nx_cc05h [NS];
  logic [WLI-1:0]  sfi_nx_cc06h [NS];
  logic [WI-1:0]   srid_nx_cc05h [NS];
  logic [NBK-1:0]  lost_nx_cc05h;
  logic [WLC-1:0]  tkn_cc05h [NFB];
  logic [LD-1:0]   gtk_cc05h [NFB];     // gtk[b][j]: buffer b's j-th answer taken
  always_comb begin
    for (int s = 0; s < NS; s++) begin
      ssel_nx_cc05h[s] = '0;
      sfi_nx_cc06h[s]  = '0;
      srid_nx_cc05h[s] = '0;
      for (int b = 0; b < NBK; b++) begin
        logic t;
        t = osel_cc05h[b][s] || ga_cc05h[b][s] || gb_cc05h[b][s];
        ssel_nx_cc05h[s][b] = t;
        srid_nx_cc05h[s] = srid_nx_cc05h[s] | ({WI{osel_cc05h[b][s]}} & arid_cc05h[b*WI +: WI]) |
                           ({WI{ksel_cc05h[b][s]}} & krid_cc05h[b*WI +: WI]);
      end
      // The late answers' ids by order, then the k-th to the k-th free slot
      // (the grants' own product, regrouped: NGD, the slot count is late).
      for (int k = 0; k < NS; k++)
        srid_nx_cc05h[s] = srid_nx_cc05h[s] | ({WI{lg_cc05h[s][k]}} & lrid_cc05h[k]);
      for (int b = 0; b < NFB; b++)
        for (int j = 0; j < LD; j++) begin
          logic t;
          t = gf_cc05h[b][j][s];
          sfi_nx_cc06h[s]  = sfi_nx_cc06h[s]  | ({WLI{t}} & bli_cc06h[b][j]);
          srid_nx_cc05h[s] = srid_nx_cc05h[s] | ({WI{t}} & brid_cc05h[b][j]);
          ssel_nx_cc05h[s][NBK + b] = ssel_nx_cc05h[s][NBK + b] | t;
        end
      // Any source at all: own-slot answers, acks, the fills', and the late
      // bank answers by order (the grants' OR, regrouped: NGD).
      sv_nx_cc05h[s] = used0_cc05h[s] || kuse_cc05h[s] || |ssel_nx_cc05h[s][NSRC-1:NBK] ||
                       |(lg_cc05h[s] & lv_cc05h);
    end
    for (int b = 0; b < NBK; b++) lost_nx_cc05h[b] = (ca_cc05h[b] && !(|ga_cc05h[b])) || (cb_cc05h[b] && !(|gb_cc05h[b]));
    for (int b = 0; b < NFB; b++) begin
      for (int j = 0; j < LD; j++) gtk_cc05h[b][j] = |gf_cc05h[b][j];
      // gtk is a thermometer (a block's grants are its first answers).
      tkn_cc05h[b] = {gtk_cc05h[b][3], gtk_cc05h[b][1] && !gtk_cc05h[b][3],
                      (gtk_cc05h[b][0] && !gtk_cc05h[b][1]) || (gtk_cc05h[b][2] && !gtk_cc05h[b][3])};
    end
  end

  // ---- Ungated flops ---------------------------------------------------------
  // A go possible: some bank wanting, and no landed fill unlisted.
  // The fill answers owed (ftot) count against the free slots (lim, below).
  // The lead buffer's count, from the banks' read (only its bank's is not zero).
  logic [WLC-1:0] fc_cc05h;
  always_comb begin
    fc_cc05h = '0;
    for (int k = 0; k < NBK; k++) fc_cc05h = fc_cc05h | fcnt_cc05h[k*WLC +: WLC];
  end
  logic           fblk_cc05h;
  logic [NS-1:0]  fgo_cc06h;            // fill answers owed, as the go counts them (ftot's)
  logic [WLC-1:0] fsh_cc05h;            // and the lead buffer's count on top: lim's shift
  always_comb begin
    fblk_cc05h = fpend_cc05h;
    fgo_cc06h  = ftot_cc06h;
    fsh_cc05h  = '0;
`ifndef CCV_CTL_RARB_LEAD_UNCOUNTED
    // At the lead (F+1) the listed buffer's count is fcnt's, not yet in
    // ftot's flops (MA on DI-169 (a)); the control leaves it out. It
    // enters last, as lim's shift (NGD: fcnt is the latest input here).
    fsh_cc05h = |bnl_cc05h ? fc_cc05h : '0;
`endif
`ifdef CCV_CTL_RARB_REREAD_BEFORE_FILL
    fblk_cc05h = 1'b0;   // the control: a re-read goes as if no fill answer were owed
    fgo_cc06h  = '0;
    fsh_cc05h  = '0;
`endif
  end
  logic [NFB-1:0] fold_cc05h;           // owes answers aged PARK_W_FILL or more
  always_comb begin
    for (int b = 0; b < NFB; b++) fold_cc05h[b] = fow_cc06h[b] && 32'(fag_q_cc06h[b]) >= PWF;
  end
  // dcu_rslot's lead (DI-149): a slot may carry an answer next cycle when
  // a bank's own-slot answer or a store's ack is due on it (the store
  // lookup's D2 lead, hit or not, on its slot), any late bank answer is due, a
  // fill answer is owed or a fill is landing or listing (fpend, the lead),
  // or a promise falls due on it. A superset of next cycle's valid
  // (asserted below); it is also this module's answer lead, so the D3
  // gate reads it (the fill gate keeps fpend's flop: sl, open on every
  // bank answer, would leave it 34% efficient). The 4 flops are waived as
  // a lead (rtl/cg-waivers.json, RI-15).
  logic          slate_cc05h;           // a late bank answer due
  logic          sfill_cc06h;           // a fill answer owed or on its way
  logic [NS-1:0] sown_cc05h;            // a bank's own-slot answer due on it
  logic [NS-1:0] sl_nx_cc05h;
  logic [NS-1:0] kres_nx_cc05h;
  always_comb begin
    slate_cc05h = |(avl_cc05h & ~aown_cc05h);
    sfill_cc06h = fpend_cc05h || |bnl_cc05h || |fowr_cc06h;
    for (int s = 0; s < NS; s++) begin
      sown_cc05h[s] = 1'b0;
      for (int b = 0; b < NBK; b++)
        sown_cc05h[s] = sown_cc05h[s] | ((aown_cc05h[b] || kl_cc05h[b]) && aoslot_cc05h[b*WSL +: WSL] == WSL'(s));
    end
    sl_nx_cc05h = sown_cc05h | {NS{slate_cc05h || sfill_cc06h}} | pp_q_cc06h[NP-2];
    for (int s = 0; s < NS; s++) begin
      kres_nx_cc05h[s] = 1'b0;
      for (int b = 0; b < NBK; b++)
        kres_nx_cc05h[s] = kres_nx_cc05h[s] | (kl_cc05h[b] && aoslot_cc05h[b*WSL +: WSL] == WSL'(s));
    end
  end
  assign sl_cc06h = sl_q_cc06h;
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      sl_q_cc06h  <= '0;
      kres_q_cc06h <= '0;
      fq_q_cc06h  <= 1'b0;
      gq_q_cc06h  <= 1'b0;
      lvl_q_cc06h <= 1'b0;
      crf_q_cc06h <= '0;
    end else begin
      sl_q_cc06h  <= sl_nx_cc05h;
      kres_q_cc06h <= kres_nx_cc05h;
      fq_q_cc06h  <= fpend_cc05h;
      gq_q_cc06h  <= |want_cc05h;   // not fblk: a fill's F holds only its own cycle's go (DI-169 (a))
      lvl_q_cc06h <= |old_cc05h || |fold_cc05h;
      crf_q_cc06h <= crt_cc05h;
    end
  end
  assign lvl_cc06h = lvl_q_cc06h;

  // ---- The D3 flops (stage 06) ------------------------------------------------
  logic atkz_cc06h;
  always_comb begin
    atkz_cc06h = 1'b1;
    for (int b = 0; b < NFB; b++) atkz_cc06h = atkz_cc06h && atkk_q_cc06h[b] == '0;
  end
  logic d3_en_cc06h;
  assign d3_en_cc06h = rst_r01h || |sl_q_cc06h || |fowr_cc06h || |svk_q_cc06h || |lost_q_cc06h ||
                     !atkz_cc06h;
  always_ff @(posedge dcu_core_clk) begin
    if (d3_en_cc06h) begin
      if (rst_r01h) begin
        sv_q_cc06h   <= '0;
        svk_q_cc06h  <= '0;
        for (int c = 0; c <= NFB; c++) ftk_q_cc06h[c] <= (NS+1)'(1);
        lost_q_cc06h <= '0;
        for (int s = 0; s < NS; s++) begin
          ssel_q_cc06h[s] <= '0;
          sak_q_cc06h[s]  <= 1'b0;
          sfi_q_cc06h[s]  <= '0;
          srid_q_cc06h[s] <= '0;
        end
        for (int b = 0; b < NFB; b++) begin
          atk_q_cc06h[b]  <= '0;
          atkk_q_cc06h[b] <= '0;
        end
      end else begin
        sv_q_cc06h   <= sv_nx_cc05h;
        svk_q_cc06h  <= sv_nx_cc05h;
        for (int c = 0; c <= NFB; c++) ftk_q_cc06h[c] <= ftkh_nx_cc05h;
        lost_q_cc06h <= lost_nx_cc05h;
        for (int s = 0; s < NS; s++) begin
          ssel_q_cc06h[s] <= ssel_nx_cc05h[s];
          sak_q_cc06h[s]  <= kuse_cc05h[s];
          sfi_q_cc06h[s]  <= sfi_nx_cc06h[s];
          srid_q_cc06h[s] <= srid_nx_cc05h[s];
        end
        for (int b = 0; b < NFB; b++) begin
          atk_q_cc06h[b]  <= tkn_cc05h[b];
          atkk_q_cc06h[b] <= tkn_cc05h[b];
        end
      end
    end
  end
  always_comb begin
    for (int s = 0; s < NS; s++) begin
      sv_cc06h[s] = sv_q_cc06h[s];
      srid_cc06h[s*WI +: WI]     = srid_q_cc06h[s];
      ssel_cc06h[s*NSRC +: NSRC] = ssel_q_cc06h[s];
      sak_cc06h[s]               = sak_q_cc06h[s];
      sfi_cc06h[s*WLI +: WLI]    = sfi_q_cc06h[s];
    end
    for (int b = 0; b < NFB; b++) atk_cc06h[b*WLC +: WLC] = atk_q_cc06h[b];
  end
  assign lost_cc06h = lost_q_cc06h;

  // ---- The fill state's flops --------------------------------------------------
  // A buffer is loaded at its lead (its count from the banks' read, its
  // index and age zero, the youngest: its column takes those owing, its row
  // clears); else its count falls by the answers taken now.
  logic [LD-1:0]  ot_nx_cc05h [NFB];
  logic [NFB-1:0] older_nx_cc05h [NFB];
  always_comb begin
    for (int b = 0; b < NFB; b++) begin
      for (int j = 0; j < LD; j++)
        ot_nx_cc05h[b][j] = bnl_cc05h[b] ? (WLC+1)'(fc_cc05h) > (WLC+1)'(j) : oe_cc06h[b][j];
      for (int i = 0; i < NFB; i++)
        older_nx_cc05h[i][b] = i != b && !bnl_cc05h[i] &&
                               (bnl_cc05h[b] ? fow_cc06h[i] : older_q_cc06h[i][b]);
    end
  end
  // The sums: a buffer loaded is the youngest, so it is behind all now owed
  // and the total takes its count.
  logic [WT-1:0] fst_nx_cc05h;
  always_comb begin
    logic [WT-1:0] add;
    for (int k = 0; k < WT; k++) add[k] = |bnl_cc05h && (WLC+1)'(fc_cc05h) > (WLC+1)'(k);
    fst_nx_cc05h = thaddw(fte_cc06h, add);
  end
  logic f_en_cc06h;
  assign f_en_cc06h = rst_r01h || fq_q_cc06h || |fowr_cc06h;
  always_ff @(posedge dcu_core_clk) begin
    if (f_en_cc06h) begin
      for (int b = 0; b < NFB; b++) begin
        ot_q_cc06h[b]  <= {LD{!rst_r01h}} & ot_nx_cc05h[b];
        fsa_q_cc06h[b] <= {WT{!rst_r01h}} & (bnl_cc05h[b] ? fte_cc06h : fae_cc06h[b]);
        tk_q_cc06h[b]  <= {WLI{!rst_r01h && !bnl_cc05h[b]}} & tke_cc06h[b];
        fag_q_cc06h[b] <= {WAG{!rst_r01h && !bnl_cc05h[b] && fow_cc06h[b]}} & (fag_q_cc06h[b] + WAG'(fag_q_cc06h[b] != '1));
        for (int i = 0; i < NFB; i++) older_q_cc06h[i][b] <= !rst_r01h && older_nx_cc05h[i][b];
      end
      fst_q_cc06h <= {WT{!rst_r01h}} & fst_nx_cc05h;
    end
  end

  // ---- The credits in use ------------------------------------------------------
  // Up a launch, down a credit back; the gate is on when some slot has one
  // and not the other, so it changes every cycle it is on.
  logic cr_en_cc06h;
  assign cr_en_cc06h = rst_r01h || |(svk_q_cc06h ^ crf_q_cc06h);
  // (crup and crdn, a slot's credit up and down, are declared above, before
  // the free slots read them: CCV-L30.)
  always_ff @(posedge dcu_core_clk) begin
    if (cr_en_cc06h) begin
      for (int s = 0; s < NS; s++) begin
        ocr_q_cc06h[s] <= {NCR{!rst_r01h}} & (({NCR{crup_cc06h[s]}} & {ocr_q_cc06h[s][NCR-2:0], 1'b1}) |
                                              ({NCR{crdn_cc06h[s]}} & {1'b0, ocr_q_cc06h[s][NCR-1:1]}) |
                                              ({NCR{!crup_cc06h[s] && !crdn_cc06h[s]}} & ocr_q_cc06h[s]));
      end
    end
  end

  // ---- The go at G ---------------------------------------------------------
  // Free at L: no req valid on the slot now, and a spare credit beyond
  // every promise not yet launched (spg, from flops).
  logic [NS-1:0] gfr_cc06h;
  logic [NS-1:0] gfi_cc06h [NS];
  always_comb begin
    gfr_cc06h = ~rv_cc05h & spg_cc06h;
    for (int s = 0; s < NS; s++) begin
      logic [2:0] n;
      n = '0;
      for (int u = 0; u < s; u++) n = n + 3'(gfr_cc06h[u]);
      for (int k = 0; k < NS; k++) gfi_cc06h[s][k] = gfr_cc06h[s] && n == 3'(k);
    end
  end
  // The banks that may go: old first, then the rest, each lowest first.
  logic [NBK-1:0] gco_cc05h, gcn_cc05h;
  logic [NS-1:0]  go_th_cc05h [NBK];    // old: ahead, exclusive
  logic [NS-1:0]  gn_th_cc05h [NBK];    // the rest: ahead within, exclusive
  logic [NS-1:0]  go_n_cc05h;           // old: count
  always_comb begin
    logic [NS-1:0] p [NBK];
    logic [NS-1:0] q [NBK];
    logic [NS-1:0] x [NBK];
    logic [NS-1:0] y [NBK];
    for (int b = 0; b < NBK; b++) begin
      logic w;
`ifdef CCV_CTL_RARB_GO_BOOKED
      w = want_cc05h[b] && !go_q_cc06h[b];   // the control: bkw and fhq ignored
`else
      w = want_cc05h[b] && !go_q_cc06h[b] && !bkw_cc05h[b] && !fhq_cc05h[b];
`endif
`ifdef CCV_CTL_RARB_GO_BLOCKED
      w = w && !avl_cc05h[b];
`endif
      gco_cc05h[b] = w && old_cc05h[b];
      gcn_cc05h[b] = w && !old_cc05h[b];
      p[b] = NS'(gco_cc05h[b]);
      x[b] = NS'(gcn_cc05h[b]);
    end
    for (int d = 1; d < NBK; d = 2 * d) begin
      for (int b = 0; b < NBK; b++) begin
        q[b] = b >= d ? thadd(p[b], p[b-d]) : p[b];
        y[b] = b >= d ? thadd(x[b], x[b-d]) : x[b];
      end
      for (int b = 0; b < NBK; b++) begin
        p[b] = q[b];
        x[b] = y[b];
      end
    end
    for (int b = 0; b < NBK; b++) begin
      go_th_cc05h[b] = b == 0 ? '0 : p[b-1];
      gn_th_cc05h[b] = b == 0 ? '0 : x[b-1];
    end
    go_n_cc05h = p[NBK-1];
  end
  logic [NBK-1:0] go_nx_cc05h;
  logic [WSL-1:0] gsl_nx_cc05h [NBK];
  logic [NS-1:0]  pp0_nx_cc05h;
  // A landed fill unlisted, or no go possible last cycle, holds every go:
  // applied after the ranking, off its head. lim[k]: the free slots at L
  // outnumber the fill answers owed by more than k (MA rev 467 (1)), so the
  // k-th go (by its rank, one hot) may go; formed beside the ranking.
  logic gok_cc06h;
  always_comb begin
`ifdef CCV_CTL_RARB_HOLD_ONE_MORE
    gok_cc06h = gq_q_cc06h && !fblk_cc05h && !fq_q_cc06h;   // the control: a fill holds F+1 as well
`else
    gok_cc06h = gq_q_cc06h && !fblk_cc05h;
`endif
  end
  // lim[k]: the free slots outnumber the fill answers owed by more than k.
  // limb counts ftot's alone; the lead's count c shifts it (lim[k] =
  // limb[k + c], none past NS), the same as adding c to ftot first.
  logic [NS-1:0] nfr_cc05h, limb_cc05h, lim_cc05h;
  always_comb begin
    logic [NS-1:0] fo;
    nfr_cc05h = '0;
    for (int s = 0; s < NS; s++) nfr_cc05h = thadd(nfr_cc05h, NS'(!rv_cc05h[s]));
    fo = onehot(fgo_cc06h);
    for (int k = 0; k < NS; k++) begin
      limb_cc05h[k] = 1'b0;
      for (int j = 0; j + k < NS; j++) limb_cc05h[k] = limb_cc05h[k] | (fo[j] & nfr_cc05h[j+k]);
    end
    lim_cc05h = limb_cc05h >> fsh_cc05h;
  end
  always_comb begin
    pp0_nx_cc05h = '0;
    for (int b = 0; b < NBK; b++) begin
      logic [NS-1:0] oo, on;
      oo = onehot(go_th_cc05h[b]);
      on = onehot(thadd(go_n_cc05h, gn_th_cc05h[b]));
      go_nx_cc05h[b]  = 1'b0;
      gsl_nx_cc05h[b] = '0;
      for (int s = 0; s < NS; s++) begin
        logic t;
        logic [NS-1:0] gl;
        gl = gfi_cc06h[s] & lim_cc05h;   // oo, on one-hot: the slot and the limit at one rank
        t = gok_cc06h && ((gco_cc05h[b] && |(oo & gl)) || (gcn_cc05h[b] && |(on & gl)));
        go_nx_cc05h[b]  = go_nx_cc05h[b] | t;
        gsl_nx_cc05h[b] = gsl_nx_cc05h[b] | ({WSL{t}} & WSL'(s));
        pp0_nx_cc05h[s] = pp0_nx_cc05h[s] | t;
      end
    end
  end
  logic g_en_cc06h;
  assign g_en_cc06h = rst_r01h || gq_q_cc06h || |go_q_cc06h;
  logic pp_en_cc06h;
  assign pp_en_cc06h = rst_r01h || |pp_q_cc06h[0] || |pp_q_cc06h[1] || |pp_q_cc06h[2] || |pp_q_cc06h[3];
  always_ff @(posedge dcu_core_clk) begin
    if (g_en_cc06h) begin
      go_q_cc06h    <= {NBK{!rst_r01h}} & go_nx_cc05h;
      goo_q_cc06h   <= {NBK{!rst_r01h}} & go_nx_cc05h;
      pp_q_cc06h[0] <= {NS{!rst_r01h}} & pp0_nx_cc05h;
      for (int b = 0; b < NBK; b++) gsl_q_cc06h[b] <= {WSL{!rst_r01h}} & gsl_nx_cc05h[b];
    end
  end
  always_ff @(posedge dcu_core_clk) begin
    if (pp_en_cc06h) begin
      for (int k = 1; k < NP; k++) pp_q_cc06h[k] <= {NS{!rst_r01h}} & pp_q_cc06h[k-1];
    end
  end
  // spn reads the credit count (moved only under cr_en) and pp[0..2]; a
  // change in pp[0..2] leaves some pp nonzero the cycle after (pp_en), so
  // the go's enable adds nothing here.
  logic sp_en_cc06h;
  assign sp_en_cc06h = rst_r01h || cr_en_cc06h || pp_en_cc06h;
  always_ff @(posedge dcu_core_clk) begin
    if (sp_en_cc06h)
      for (int j = 0; j < 3; j++) spq_q_cc06h[j] <= rst_r01h ? {NS{j < NCR}} : spn_cc06h[j];
  end
  assign go_cc06h = goo_q_cc06h;
  always_comb begin
    for (int b = 0; b < NBK; b++) gslot_cc06h[b*WSL +: WSL] = gsl_q_cc06h[b];
  end

  // ---- Assertions ------------------------------------------------------------
  // One answer on its own slot a slot; a promise's bank answers on its slot.
  logic own2_cc05h;
  always_comb begin
    own2_cc05h = 1'b0;
    for (int s = 0; s < NS; s++) begin
      logic [3:0] n;
      n = '0;
      for (int b = 0; b < NBK; b++) n = n + 4'(osel_cc05h[b][s]) + 4'(ksel_cc05h[b][s]);
      own2_cc05h = own2_cc05h || n > 4'd1;
    end
  end
  `CCV_ASSERT(rarb_own_slot_once, !own2_cc05h)
  // Every ack had its lead, and an ack leaves on its slot, never lost.
  // (Its history is simulation's alone.)
`ifndef SYNTHESIS
  logic [NBK-1:0] kl_q_cc06h;
  always_ff @(posedge dcu_core_clk) kl_q_cc06h <= rst_r01h ? '0 : kl_cc05h;
  `CCV_ASSERT(rarb_ack_lead, (kv_cc05h & ~kl_q_cc06h) == '0)
  logic kout_cc06h;
  always_comb begin
    kout_cc06h = 1'b0;
    for (int s = 0; s < NS; s++) kout_cc06h = kout_cc06h || (kuse_cc05h[s] && !kres_q_cc06h[s]);
  end
  `CCV_ASSERT(rarb_ack_reserved, !kout_cc06h)
`endif
  `CCV_ASSERT(rarb_promise_answered, (pp_q_cc06h[NP-1] & ~uex_cc05h) == '0)
  // An answer on its own slot finds a credit.
  logic crs_cc06h;
  always_comb begin
    crs_cc06h = 1'b0;
    for (int s = 0; s < NS; s++)
      crs_cc06h = crs_cc06h || (uex_cc05h[s] && (ocr_q_cc06h[s][NCR-1] || (svk_q_cc06h[s] && ocr_q_cc06h[s][NCR-2])));
  end
  `CCV_ASSERT(rarb_rsp_credit, !crs_cc06h)
  // A buffer loaded owes nothing; its lead comes with fpend's flop (the
  // fill state's enable); one listing a cycle.
  // A landed fill holds every go at most CCV_DCU_FILL_HOLD cycles from its
  // F (MA on DI-169 (a), DI-170): a go possible (some bank wanting last
  // cycle) that the gate refuses is refused only within that many
  // cycles of a fill's take. Its history is simulation's alone.
`ifndef SYNTHESIS
  logic       awf_q_cc06h;              // some bank wanting last cycle
  logic [3:0] asince_q_cc06h;           // cycles since the last F, saturating
  always_ff @(posedge dcu_core_clk) begin
    awf_q_cc06h    <= !rst_r01h && |want_cc05h;
    asince_q_cc06h <= rst_r01h ? '1 : fpend_cc05h ? 4'd1 : asince_q_cc06h + 4'(asince_q_cc06h != '1);
  end
  `CCV_ASSERT(rarb_fill_hold, !(awf_q_cc06h && !gok_cc06h) ||
                              (fpend_cc05h ? 0 : 32'(asince_q_cc06h)) < ccv_prov_pkg::CCV_DCU_FILL_HOLD)
`endif
  `CCV_ASSERT(rarb_fill_fresh, (bnl_cc05h & fow_cc06h) == '0)
  `CCV_ASSERT(rarb_fill_lead, bnl_cc05h == '0 || fq_q_cc06h)
  // Every bank answer had its lead, and every slot's valid its lead
  // (dcu_rslot's payload gate).
  `CCV_ASSERT(rarb_answer_lead, (av_cc05h | kv_cc05h) == '0 || |sl_q_cc06h)
  `CCV_ASSERT(rarb_slot_lead, (sv_nx_cc05h & ~sl_q_cc06h) == '0)
  `CCV_ASSERT(rarb_one_listing, $countones(bnl_cc05h) <= 1)
  // The held sums are the owed answers' sums; the takes formed early are
  // the fill grants.
  logic fsum_ok_cc06h;
  always_comb begin
    logic [NS-1:0] t, a;
    logic [2:0]    n;
    t = '0;
    fsum_ok_cc06h = 1'b1;
    for (int b = 0; b < NFB; b++) begin
      a = '0;
      for (int i = 0; i < NFB; i++)
        if (i != b) a = thadd(a, {NS{older_q_cc06h[i][b]}} & lth(oe_cc06h[i]));
      fsum_ok_cc06h = fsum_ok_cc06h && (!fow_cc06h[b] || a == fa_cc06h[b]);
      t = thadd(t, lth(oe_cc06h[b]));
    end
    fsum_ok_cc06h = fsum_ok_cc06h && t == ftot_cc06h;
  end
  `CCV_ASSERT(rarb_fill_sums, fsum_ok_cc06h)
  logic [2:0] ftkn_cc05h;
  always_comb begin
    ftkn_cc05h = '0;
    for (int b = 0; b < NFB; b++) ftkn_cc05h = ftkn_cc05h + tkn_cc05h[b];
  end
  `CCV_ASSERT(rarb_fill_taken, $countones(ftk_nx_cc06h) == 32'(ftkn_cc05h))
  // DI-146: never one bank on two consecutive cycles.
  `CCV_ASSERT(rarb_spare_credit, rst_r01h || spg_cc06h == crg_cc06h)
  `CCV_ASSERT(rarb_go_cadence, (go_q_cc06h & go_nx_cc05h) == '0)

endmodule
`undef CCV_CLK
`undef CCV_RST
