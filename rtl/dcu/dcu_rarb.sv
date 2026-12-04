//===-- dcu_rarb.sv - DCU response-slot arbiter (MA-67, DI-142 to DI-147) --===//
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
//      hit, or a parked answer's re-read on the slot its go promised;
//   then, each on the lowest slot left free with a credit not promised,
//   1. a bank's late answer whose lookup has waited CCV_DCU_BANK_AGE,
//      lowest bank first;
//   2. fill answers, the oldest listed buffer first, each buffer's in list
//      order (F+2: one slot a merged request);
//   3. the banks' other late answers, lowest bank first.
// A late bank answer that finds no slot is lost: its bank's lost bit,
// flopped, tells dcu_park to take its descriptor at D4. A fill answer that
// finds none waits in its buffer. Each slot's valid, its one-hot source
// (8 banks, then the 4 fill buffers: dcu_rslot's 12:1 route), a fill
// answer's list index and the answer's req_id (the channel's lead_req_id,
// zero when the slot is idle) are flopped; so is the count each buffer gave
// (atk, to dcu_fill, which takes it a cycle after the decision, so this
// module counts what a buffer still owes itself and holds dcu_fill's count
// to it).
//
// The re-read go at L-5 (DI-144, DI-147). For a launch at L a parked
// answer's re-read reads at L-3 and dcu_bctl arbitrates it at L-4, so the go
// is decided at L-5 = G. A slot is free at L when no ccv_miu_dcu_req valid
// is on it at G (the wire: a lookup there answers at G+5, dropped or not)
// and its credits exceed the promises not yet launched. No go while a fill
// answer is owed or a landed fill is not yet listed (fill answers rank
// ahead). A bank may have a go when its dcu_park wants, its dcu_bctl free
// bit is set, and it had no go last cycle (DI-146: dcu_park's want is a
// cycle behind the go). Old parks first (dcu_park's old bit), then the
// lowest bank; the k-th such bank takes the k-th free slot. The go and its
// slot are flopped to dcu_bctl (the requester) and dcu_park; the promise is
// held here, a slot a stage, until its D3, where its bank's answer arrives
// on that slot with alate clear.
//
// The rsp credits. Per slot of ccv_dcu_miu_rsp, a count of launches and a
// count of credits back, each mod 8, so a slot has CCV_CREDIT_DEPTH less
// their difference. A credit back is captured in a flop first (the
// channel's own pulse: a "credit" waiver, charged to DCU's 2%, Daniel's
// ruling on RI-14), so each count's gate is its own capture flop. A late
// answer takes a slot only with a credit beyond the promises not yet at
// D3; an answer on its own slot always takes it, and the assertion holds a
// credit there (MIU takes every response as it lands, sim/miu/miu_block.cpp).
//
// The slot-guarantee level. Each listed buffer's answers age from the cycle
// they are ready (its listing). The level is the OR of the 8 dcu_park old
// bits and, per buffer, still owing answers aged CCV_DCU_PARK_W_FILL or
// more (from dcu_fill's flopped count, this module's taken count and age),
// flopped; that flop drives ccv_dcu_miu's port and nothing here.
//
// Depth: everything the ranking needs from this module's own state (the
// credits net of launches and promises, each buffer's owed thresholds, its
// place among the listed, its list items' req_ids) is formed beside the
// inputs; the prefix counts are per group (aged banks, the buffers' blocks,
// other banks), merged as saturating thermometers.
//
// Clock gating (CG-5: every enable is this module's own flops). The D3
// decision's flops (the slots' valids, sources, list indices and req_ids,
// the lost bits, the counts given) behind the banks' answer lead (dcu_bctl's
// D2 flop of the answer to come), the buffers' listing lead (dcu_fill's
// capture flop), any buffer listed and any of them set; the fill state
// behind the listing lead and any buffer listed; each credit count behind
// its capture; the go, its slot and the newest promise behind a go possible
// last cycle (some bank wanting and free, no fill owed) or a go set, so a
// go waits a cycle after its first chance, which the bench's model holds;
// the older promises behind any set. The leads' and the level's flops and
// the flopped reset are ungated, within the allowance.
//
// Stage tags: the decision cycle is 05 (D3, and G for the go: both read
// flops, and the req valids from the wire), the leads 04, the flops 06.
//
// Control (build): CCV_CTL_RARB_REREAD_BEFORE_FILL, a go while a fill answer
// is owed (the DCU model's dcu-reread-before-fill); the bench must fail.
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
  localparam int NP    = 4                                            // promise stages, G+1 to G+4
) (
  input  logic                   dcu_core_clk,
  input  logic                   rst_n,
  // dcu_bctl, per bank: the lead (D2: an answer next cycle) and the D3
  // answer: its req_id, its slot, late (not its own slot) and aged (its
  // lookup has waited CCV_DCU_BANK_AGE).
  input  logic [NBK-1:0]         avl_cc04h,
  input  logic [NBK-1:0]         av_cc05h,
  input  logic [NBK*WI-1:0]      arid_cc05h,
  input  logic [NBK*WSL-1:0]     aslot_cc05h,
  input  logic [NBK-1:0]         alate_cc05h,
  input  logic [NBK-1:0]         aage_cc05h,
  // dcu_fill, per buffer: the listing lead (its capture), listed, the
  // answers it owes (a cycle behind this module's atk) and its merge list;
  // and whether a landed fill is not yet listed.
  input  logic [NFB-1:0]         bnl_cc04h,
  input  logic [NFB-1:0]         bv_cc05h,
  input  logic [NFB*WLC-1:0]     bcnt_cc05h,
  input  logic [NFB*LD*WLE-1:0]  blist_cc05h,
  input  logic                   fpend_cc05h,
  // ccv_dcu_miu_rsp's credits back, a slot each.
  input  logic [NS-1:0]          crt_cc05h,
  // The go's inputs at G: ccv_miu_dcu_req's valids from the wire; dcu_park's
  // want and old bits; dcu_bctl's free bits.
  input  logic [NS-1:0]          rv_cc05h,
  input  logic [NBK-1:0]         want_cc05h,
  input  logic [NBK-1:0]         old_cc05h,
  input  logic [NBK-1:0]         free_cc05h,
  // The slots at D4: valid (ccv_dcu_miu_rsp's), lead_req_id, the source
  // (one-hot, banks then buffers) and a fill answer's list index.
  output logic [NS-1:0]          sv_cc06h,
  output logic [NS*WI-1:0]       srid_cc06h,
  output logic [NS*NSRC-1:0]     ssel_cc06h,
  output logic [NS*WLI-1:0]      sfi_cc06h,
  // Per bank: its late answer found no slot (dcu_park); its go and slot
  // (dcu_bctl and dcu_park).
  output logic [NBK-1:0]         lost_cc06h,
  output logic [NBK-1:0]         go_cc06h,
  output logic [NBK*WSL-1:0]     gslot_cc06h,
  // Per buffer: the answers taken (dcu_fill).
  output logic [NFB*WLC-1:0]     atk_cc06h,
  // The slot-guarantee level (ccv_dcu_miu).
  output logic                   lvl_cc06h
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge dcu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  wire rst_r01h = !rst_cr01h_n;

  // A saturating sum of two counts held as thermometers (t[k]: more than k).
  function automatic logic [NS-1:0] thadd(input logic [NS-1:0] a, input logic [NS-1:0] b);
    for (int k = 0; k < NS; k++) begin
      thadd[k] = a[k] | b[k];
      for (int i = 0; i < k; i++) thadd[k] = thadd[k] | (a[i] & b[k-1-i]);
    end
  endfunction

  // ---- The flops' declarations --------------------------------------------
  // Ungated: the leads, a go possible, the level.
  logic            al_q_cc05h, bl_q_cc05h, gq_q_cc06h, lvl_q_cc06h;
  // Credit returns, captured (waived: credit).
  logic [NS-1:0]   crf_q_cc06h;
  // The D3 decision.
  logic [NS-1:0]   sv_q_cc06h;
  logic [NSRC-1:0] ssel_q_cc06h [NS];
  logic [WLI-1:0]  sfi_q_cc06h [NS];
  logic [WI-1:0]   srid_q_cc06h [NS];
  logic [NBK-1:0]  lost_q_cc06h;
  logic [WLC-1:0]  atk_q_cc06h [NFB];
  // The fill state: listed last cycle, the list index before last cycle's
  // takes, the answers' age, the order (older[i][j]: i listed before j) and
  // each buffer's place among those listed last cycle.
  logic [NFB-1:0]  bvq_q_cc06h;
  logic [WLI-1:0]  tk_q_cc06h  [NFB];
  logic [WAG-1:0]  fag_q_cc06h [NFB];
  logic [NFB-1:0]  older_q_cc06h [NFB];
  logic [1:0]      rank_q_cc06h [NFB];
  // The credits: launches and returns, mod 8.
  logic [2:0]      cl_q_cc06h [NS];
  logic [2:0]      cb_q_cc06h [NS];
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
  logic [NS-1:0] crl_cc06h, crg_cc06h;
  always_comb begin
    for (int s = 0; s < NS; s++) begin
      logic [2:0] out, p3, p4;
      out = cl_q_cc06h[s] - cb_q_cc06h[s] + 3'(sv_q_cc06h[s]);
      p3  = 3'(pp_q_cc06h[0][s]) + 3'(pp_q_cc06h[1][s]) + 3'(pp_q_cc06h[2][s]);
      p4  = p3 + 3'(pp_q_cc06h[3][s]);
      crl_cc06h[s] = 4'(out) + 4'(p3) < 4'(NCR);
      crg_cc06h[s] = 4'(out) + 4'(p4) < 4'(NCR);
    end
  end
  // Each buffer's list index now and its thresholds: it owes more than j
  // when dcu_fill's count exceeds last cycle's takes + j.
  logic [WLI-1:0] tke_cc06h [NFB];
  logic [WLC:0]   thr_cc06h [NFB][LD];
  logic [1:0]     cntq_cc06h;
  always_comb begin
    logic [2:0] n;
    n = '0;
    for (int b = 0; b < NFB; b++) begin
      tke_cc06h[b] = tk_q_cc06h[b] + WLI'(atk_q_cc06h[b]);
      for (int j = 0; j < LD; j++) thr_cc06h[b][j] = (WLC+1)'(atk_q_cc06h[b]) + (WLC+1)'(j);
      n = n + 3'(bvq_q_cc06h[b]);
    end
    cntq_cc06h = n[1:0];
  end

  // ---- The buffers now -------------------------------------------------------
  logic [NFB-1:0] newly_cc05h;
  logic [NFB-1:0] fow_cc05h;            // owes an answer
  logic [LD-1:0]  bth_cc05h [NFB];      // owes more than j
  logic [1:0]     frank_cc05h [NFB];    // its place, oldest 0
  logic [NFB-1:0] fro_cc05h [NFB];      // frank one-hot: fro[b][r]
  logic [WI-1:0]  brid_cc05h [NFB][LD]; // the req_id of its j-th next answer
  logic [WLI-1:0] bli_cc05h [NFB][LD];  // and its list index
  always_comb begin
    for (int b = 0; b < NFB; b++) begin
      newly_cc05h[b] = bv_cc05h[b] && !bvq_q_cc06h[b];
      for (int j = 0; j < LD; j++)
        bth_cc05h[b][j] = bv_cc05h[b] && (WLC+1)'(bcnt_cc05h[b*WLC +: WLC]) > thr_cc06h[b][j];
      fow_cc05h[b]   = bth_cc05h[b][0];
      frank_cc05h[b] = newly_cc05h[b] ? cntq_cc06h : rank_q_cc06h[b];
      for (int r = 0; r < NFB; r++) fro_cc05h[b][r] = bv_cc05h[b] && frank_cc05h[b] == 2'(r);
      for (int j = 0; j < LD; j++) begin
        bli_cc05h[b][j]  = tke_cc06h[b] + WLI'(j);
        brid_cc05h[b][j] = '0;
        for (int i = 0; i < LD; i++)
          if (bli_cc05h[b][j] == WLI'(i)) brid_cc05h[b][j] = blist_cc05h[(b*LD + i)*WLE + WLE - WI +: WI];
      end
    end
  end
  // By rank: owes more than j; req_id and list index of the j-th answer.
  logic [LD-1:0]  nth_cc05h [NFB];
  logic [WI-1:0]  rrid_cc05h [NFB][LD];
  logic [WLI-1:0] rli_cc05h [NFB][LD];
  always_comb begin
    for (int r = 0; r < NFB; r++) begin
      nth_cc05h[r] = '0;
      for (int j = 0; j < LD; j++) begin
        rrid_cc05h[r][j] = '0;
        rli_cc05h[r][j]  = '0;
      end
      for (int b = 0; b < NFB; b++) begin
        nth_cc05h[r] = nth_cc05h[r] | ({LD{fro_cc05h[b][r]}} & bth_cc05h[b]);
        for (int j = 0; j < LD; j++) begin
          rrid_cc05h[r][j] = rrid_cc05h[r][j] | ({WI{fro_cc05h[b][r]}} & brid_cc05h[b][j]);
          rli_cc05h[r][j]  = rli_cc05h[r][j]  | ({WLI{fro_cc05h[b][r]}} & bli_cc05h[b][j]);
        end
      end
    end
  end

  // ---- The D3 ranking ---------------------------------------------------------
  // Answers on their own slot, and the slots left to the late ones.
  logic [NS-1:0]  used0_cc05h, fr_cc05h;
  logic [NBK-1:0] own0_cc05h;
  logic [NS-1:0]  osel_cc05h [NBK];     // a bank's own slot, one-hot
  always_comb begin
    used0_cc05h = '0;
    for (int b = 0; b < NBK; b++) begin
      own0_cc05h[b] = av_cc05h[b] && !alate_cc05h[b];
      for (int s = 0; s < NS; s++) begin
        osel_cc05h[b][s] = own0_cc05h[b] && aslot_cc05h[b*WSL +: WSL] == WSL'(s);
        used0_cc05h[s]   = used0_cc05h[s] | osel_cc05h[b][s];
      end
    end
    fr_cc05h = ~used0_cc05h & crl_cc06h;
  end
  // fi[s][k]: slot s is the k-th free one.
  logic [NS-1:0] fi_cc05h [NS];
  always_comb begin
    for (int s = 0; s < NS; s++) begin
      logic [2:0] n;
      n = '0;
      for (int u = 0; u < s; u++) n = n + 3'(fr_cc05h[u]);
      for (int k = 0; k < NS; k++) fi_cc05h[s][k] = fr_cc05h[s] && n == 3'(k);
    end
  end
  // The late bank answers: aged (A) and the rest (B), each with the count of
  // its group's ahead of it.
  logic [NBK-1:0] ca_cc05h, cb_cc05h;
  logic [NS-1:0]  pa_cc05h [NBK];       // A's ahead, exclusive
  logic [NS-1:0]  pb_cc05h [NBK];       // B's ahead within B
  logic [NS-1:0]  na_cc05h;             // A's count
  always_comb begin
    logic [NS-1:0] p [NBK];
    logic [NS-1:0] q [NBK];
    logic [NS-1:0] x [NBK];
    logic [NS-1:0] y [NBK];
    for (int b = 0; b < NBK; b++) begin
      ca_cc05h[b] = av_cc05h[b] && alate_cc05h[b] && aage_cc05h[b];
      cb_cc05h[b] = av_cc05h[b] && alate_cc05h[b] && !aage_cc05h[b];
      p[b] = NS'(ca_cc05h[b]);
      x[b] = NS'(cb_cc05h[b]);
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
    // p, x inclusive; exclusive is the one below.
    for (int b = 0; b < NBK; b++) begin
      pa_cc05h[b] = b == 0 ? '0 : p[b-1];
      pb_cc05h[b] = b == 0 ? '0 : x[b-1];
    end
    na_cc05h = p[NBK-1];
  end
  // The buffers' blocks: rank r's base is A's count and the blocks before.
  logic [NS-1:0] fbase_cc05h [NFB];
  logic [NS-1:0] bbase_cc05h;
  always_comb begin
    logic [NS-1:0] s01, s012, s23;
    s01  = thadd(nth_cc05h[0], nth_cc05h[1]);
    s012 = thadd(s01, nth_cc05h[2]);
    s23  = thadd(nth_cc05h[2], nth_cc05h[3]);
    fbase_cc05h[0] = na_cc05h;
    fbase_cc05h[1] = thadd(na_cc05h, nth_cc05h[0]);
    fbase_cc05h[2] = thadd(na_cc05h, s01);
    fbase_cc05h[3] = thadd(na_cc05h, s012);
    bbase_cc05h    = thadd(na_cc05h, thadd(s01, s23));
  end
  // Each candidate's order, one-hot (oh[k]: exactly k ahead), and the
  // grants: the k-th candidate takes the k-th free slot.
  function automatic logic [NS-1:0] onehot(input logic [NS-1:0] th);
    for (int k = 0; k < NS; k++) onehot[k] = (k == 0 ? 1'b1 : th[k-1]) && !th[k];
  endfunction
  function automatic logic [NS-1:0] thshift(input logic [NS-1:0] th, input int j);
    for (int k = 0; k < NS; k++) thshift[k] = k < j ? 1'b1 : th[k-j];
  endfunction
  logic [NS-1:0] ga_cc05h [NBK];        // ga[b][s]: A bank b takes slot s
  logic [NS-1:0] gb_cc05h [NBK];
  logic [NS-1:0] gf_cc05h [NFB][LD];    // gf[r][j][s]: rank r's j-th answer
  always_comb begin
    for (int b = 0; b < NBK; b++) begin
      logic [NS-1:0] oa, ob;
      oa = onehot(pa_cc05h[b]);
      ob = onehot(thadd(bbase_cc05h, pb_cc05h[b]));
      for (int s = 0; s < NS; s++) begin
        ga_cc05h[b][s] = ca_cc05h[b] && |(oa & fi_cc05h[s]);
        gb_cc05h[b][s] = cb_cc05h[b] && |(ob & fi_cc05h[s]);
      end
    end
    for (int r = 0; r < NFB; r++)
      for (int j = 0; j < LD; j++) begin
        logic [NS-1:0] of;
        of = onehot(thshift(fbase_cc05h[r], j));
        for (int s = 0; s < NS; s++) gf_cc05h[r][j][s] = nth_cc05h[r][j] && |(of & fi_cc05h[s]);
      end
  end
  // What each slot carries, each bank lost, each buffer gave.
  logic [NS-1:0]   sv_nx_cc05h;
  logic [NSRC-1:0] ssel_nx_cc05h [NS];
  logic [WLI-1:0]  sfi_nx_cc05h [NS];
  logic [WI-1:0]   srid_nx_cc05h [NS];
  logic [NBK-1:0]  lost_nx_cc05h;
  logic [WLC-1:0]  tkn_cc05h [NFB];
  always_comb begin
    for (int s = 0; s < NS; s++) begin
      ssel_nx_cc05h[s] = '0;
      sfi_nx_cc05h[s]  = '0;
      srid_nx_cc05h[s] = '0;
      for (int b = 0; b < NBK; b++) begin
        logic t;
        t = osel_cc05h[b][s] || ga_cc05h[b][s] || gb_cc05h[b][s];
        ssel_nx_cc05h[s][b] = t;
        srid_nx_cc05h[s] = srid_nx_cc05h[s] | ({WI{t}} & arid_cc05h[b*WI +: WI]);
      end
      for (int r = 0; r < NFB; r++)
        for (int j = 0; j < LD; j++) begin
          logic t;
          t = gf_cc05h[r][j][s];
          sfi_nx_cc05h[s]  = sfi_nx_cc05h[s]  | ({WLI{t}} & rli_cc05h[r][j]);
          srid_nx_cc05h[s] = srid_nx_cc05h[s] | ({WI{t}} & rrid_cc05h[r][j]);
          for (int b = 0; b < NFB; b++)
            ssel_nx_cc05h[s][NBK + b] = ssel_nx_cc05h[s][NBK + b] | (t && fro_cc05h[b][r]);
        end
      sv_nx_cc05h[s] = |ssel_nx_cc05h[s];
    end
    for (int b = 0; b < NBK; b++) lost_nx_cc05h[b] = (ca_cc05h[b] && !(|ga_cc05h[b])) || (cb_cc05h[b] && !(|gb_cc05h[b]));
    for (int b = 0; b < NFB; b++) begin
      logic [LD-1:0] g;
      for (int j = 0; j < LD; j++) begin
        g[j] = 1'b0;
        for (int r = 0; r < NFB; r++) g[j] = g[j] | (fro_cc05h[b][r] && |gf_cc05h[r][j]);
      end
      // g is a thermometer (a block's grants are its first answers).
      tkn_cc05h[b] = {g[3], g[1] && !g[3], (g[0] && !g[1]) || (g[2] && !g[3])};
    end
  end

  // ---- Ungated flops ---------------------------------------------------------
  // A go possible: some bank wanting and free, and no fill answer owed or on
  // its way.
  logic fblk_cc05h;
  always_comb begin
    fblk_cc05h = fpend_cc05h || |fow_cc05h;
`ifdef CCV_CTL_RARB_REREAD_BEFORE_FILL
    fblk_cc05h = 1'b0;   // the control: a re-read goes ahead of an owed fill answer
`endif
  end
  logic [NFB-1:0] fold_cc05h;           // owes answers aged PARK_W_FILL or more
  always_comb begin
    for (int b = 0; b < NFB; b++) fold_cc05h[b] = fow_cc05h[b] && bvq_q_cc06h[b] && 32'(fag_q_cc06h[b]) >= PWF;
  end
  always_ff @(posedge dcu_core_clk) begin
    if (rst_r01h) begin
      al_q_cc05h  <= 1'b0;
      bl_q_cc05h  <= 1'b0;
      gq_q_cc06h  <= 1'b0;
      lvl_q_cc06h <= 1'b0;
      crf_q_cc06h <= '0;
    end else begin
      al_q_cc05h  <= |avl_cc04h;
      bl_q_cc05h  <= |bnl_cc04h;
      gq_q_cc06h  <= |(want_cc05h & free_cc05h) && !fblk_cc05h;
      lvl_q_cc06h <= |old_cc05h || |fold_cc05h;
      crf_q_cc06h <= crt_cc05h;
    end
  end
  assign lvl_cc06h = lvl_q_cc06h;

  // ---- The D3 flops (stage 06) ------------------------------------------------
  logic atkz_cc06h;
  always_comb begin
    atkz_cc06h = 1'b1;
    for (int b = 0; b < NFB; b++) atkz_cc06h = atkz_cc06h && atk_q_cc06h[b] == '0;
  end
  wire d3_en_cc06h = rst_r01h || al_q_cc05h || bl_q_cc05h || |bvq_q_cc06h || |sv_q_cc06h || |lost_q_cc06h ||
                     !atkz_cc06h;
  always_ff @(posedge dcu_core_clk) begin
    if (d3_en_cc06h) begin
      if (rst_r01h) begin
        sv_q_cc06h   <= '0;
        lost_q_cc06h <= '0;
        for (int s = 0; s < NS; s++) begin
          ssel_q_cc06h[s] <= '0;
          sfi_q_cc06h[s]  <= '0;
          srid_q_cc06h[s] <= '0;
        end
        for (int b = 0; b < NFB; b++) atk_q_cc06h[b] <= '0;
      end else begin
        sv_q_cc06h   <= sv_nx_cc05h;
        lost_q_cc06h <= lost_nx_cc05h;
        for (int s = 0; s < NS; s++) begin
          ssel_q_cc06h[s] <= ssel_nx_cc05h[s];
          sfi_q_cc06h[s]  <= sfi_nx_cc05h[s];
          srid_q_cc06h[s] <= srid_nx_cc05h[s];
        end
        for (int b = 0; b < NFB; b++) atk_q_cc06h[b] <= tkn_cc05h[b];
      end
    end
  end
  always_comb begin
    for (int s = 0; s < NS; s++) begin
      sv_cc06h[s] = sv_q_cc06h[s];
      srid_cc06h[s*WI +: WI]     = srid_q_cc06h[s];
      ssel_cc06h[s*NSRC +: NSRC] = ssel_q_cc06h[s];
      sfi_cc06h[s*WLI +: WLI]    = sfi_q_cc06h[s];
    end
    for (int b = 0; b < NFB; b++) atk_cc06h[b*WLC +: WLC] = atk_q_cc06h[b];
  end
  assign lost_cc06h = lost_q_cc06h;

  // ---- The fill state's flops --------------------------------------------------
  // The order and the places for next cycle: a buffer listed now is the
  // youngest (its column takes the listed, its row clears); a place counts
  // the listed now that are older.
  logic [NFB-1:0] older_nx_cc05h [NFB];
  logic [1:0]     rank_nx_cc05h [NFB];
  always_comb begin
    for (int b = 0; b < NFB; b++)
      for (int i = 0; i < NFB; i++)
        older_nx_cc05h[i][b] = i != b && !newly_cc05h[i] &&
                               ((older_q_cc06h[i][b] && !newly_cc05h[b]) || (newly_cc05h[b] && bvq_q_cc06h[i]));
    for (int b = 0; b < NFB; b++) begin
      logic [2:0] n;
      n = '0;
      for (int i = 0; i < NFB; i++) n = n + 3'(bv_cc05h[i] && older_nx_cc05h[i][b]);
      rank_nx_cc05h[b] = n[1:0];
    end
  end
  wire f_en_cc06h = rst_r01h || bl_q_cc05h || |bvq_q_cc06h;
  always_ff @(posedge dcu_core_clk) begin
    if (f_en_cc06h) begin
      for (int b = 0; b < NFB; b++) begin
        logic [WAG-1:0] ag;
        ag = newly_cc05h[b] ? '0 : fag_q_cc06h[b];
        bvq_q_cc06h[b]  <= !rst_r01h && bv_cc05h[b];
        tk_q_cc06h[b]   <= {WLI{!rst_r01h && bv_cc05h[b]}} & tke_cc06h[b];
        fag_q_cc06h[b]  <= {WAG{!rst_r01h && bv_cc05h[b]}} & (ag + WAG'(ag != '1));
        rank_q_cc06h[b] <= {2{!rst_r01h}} & rank_nx_cc05h[b];
        for (int i = 0; i < NFB; i++) older_q_cc06h[i][b] <= !rst_r01h && older_nx_cc05h[i][b];
      end
    end
  end

  // ---- The credits' counts ---------------------------------------------------
  wire cl_en_cc06h = rst_r01h || |sv_q_cc06h;
  wire cb_en_cc06h = rst_r01h || |crf_q_cc06h;
  always_ff @(posedge dcu_core_clk) begin
    if (cl_en_cc06h) begin
      for (int s = 0; s < NS; s++) cl_q_cc06h[s] <= {3{!rst_r01h}} & (cl_q_cc06h[s] + 3'(sv_q_cc06h[s]));
    end
  end
  always_ff @(posedge dcu_core_clk) begin
    if (cb_en_cc06h) begin
      for (int s = 0; s < NS; s++) cb_q_cc06h[s] <= {3{!rst_r01h}} & (cb_q_cc06h[s] + 3'(crf_q_cc06h[s]));
    end
  end

  // ---- The go at G ---------------------------------------------------------
  // Free at L: no req valid on the slot now, and a credit beyond every
  // promise not yet launched.
  logic [NS-1:0] gfr_cc05h;
  logic [NS-1:0] gfi_cc05h [NS];
  always_comb begin
    gfr_cc05h = ~rv_cc05h & crg_cc06h;
    for (int s = 0; s < NS; s++) begin
      logic [2:0] n;
      n = '0;
      for (int u = 0; u < s; u++) n = n + 3'(gfr_cc05h[u]);
      for (int k = 0; k < NS; k++) gfi_cc05h[s][k] = gfr_cc05h[s] && n == 3'(k);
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
      w = want_cc05h[b] && free_cc05h[b] && !go_q_cc06h[b] && !fblk_cc05h && gq_q_cc06h;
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
        t = (gco_cc05h[b] && |(oo & gfi_cc05h[s])) || (gcn_cc05h[b] && |(on & gfi_cc05h[s]));
        go_nx_cc05h[b]  = go_nx_cc05h[b] | t;
        gsl_nx_cc05h[b] = gsl_nx_cc05h[b] | ({WSL{t}} & WSL'(s));
        pp0_nx_cc05h[s] = pp0_nx_cc05h[s] | t;
      end
    end
  end
  wire g_en_cc06h  = rst_r01h || gq_q_cc06h || |go_q_cc06h;
  wire pp_en_cc06h = rst_r01h || |pp_q_cc06h[0] || |pp_q_cc06h[1] || |pp_q_cc06h[2] || |pp_q_cc06h[3];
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
      for (int b = 0; b < NBK; b++) n = n + 4'(osel_cc05h[b][s]);
      own2_cc05h = own2_cc05h || n > 4'd1;
    end
  end
  `CCV_ASSERT(rarb_own_slot_once, !own2_cc05h)
  `CCV_ASSERT(rarb_promise_answered, (pp_q_cc06h[NP-1] & ~used0_cc05h) == '0)
  // An answer on its own slot finds a credit.
  logic crs_cc05h;
  always_comb begin
    crs_cc05h = 1'b0;
    for (int s = 0; s < NS; s++)
      crs_cc05h = crs_cc05h || (used0_cc05h[s] && cl_q_cc06h[s] - cb_q_cc06h[s] + 3'(sv_q_cc06h[s]) >= 3'(NCR));
  end
  `CCV_ASSERT(rarb_rsp_credit, !crs_cc05h)
  // A buffer listed now gave nothing last cycle (dcu_fill's count is fresh).
  logic [NFB-1:0] anz_cc06h;
  always_comb begin
    for (int b = 0; b < NFB; b++) anz_cc06h[b] = atk_q_cc06h[b] != '0;
  end
  `CCV_ASSERT(rarb_fill_fresh, (newly_cc05h & anz_cc06h) == '0)
  `CCV_ASSERT(rarb_one_listing, $countones(newly_cc05h) <= 1)
  // DI-146: never one bank on two consecutive cycles.
  `CCV_ASSERT(rarb_go_cadence, (go_q_cc06h & go_nx_cc05h) == '0)

endmodule
`undef CCV_CLK
`undef CCV_RST
