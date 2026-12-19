//===-- rcu_q53_chk.sv - RCU's Q-53 checkers, sim only ---------------------===//
//
// The checkers RCU's RTL owes under Q-53 (docs/open-items.md; the RCU
// spec's Partition tab, "Q-53 checkers owed by RCU's RTL",
// docs/design-snapshots/rcu-arch-partition.md), bound into ccv_rcu
// (test/rcu/rcu_q53_bind.svh). Nothing here is synthesised: it reads the
// block's ports, and for A-45 the migration engine's launch, by the bind's
// connections. Each check is a CCV_ASSERT_AT, so a failure reads as any
// other assertion's (the block lock-step, test/rcu/lockstep.py, counts them).
//
//   q53_arrival  every rcu_ooe_done valid comes at A+1 (slots 5, 6),
//                A+CCV_LAT_LANE-1 (lane slots 0-3; A+6 at the base links) or
//                A+CCV_LAT_SFU-1 (SFU slot 4; A+11) after the issue that
//                names its rob_tag and done_row (the Done tab's table: an
//                issue's valid is on the wire at A-1, its payload at A; a
//                done's valid at A+L, its payload at A+L+1).
//   q53_pair     A-45: every migration launch pairs one map with one command
//                of its warp and direction, both landed and not dropped by a
//                kill (rcu_mig's dl, demotion, and rl, restore).
//   q53_one      one migration a warp: a map or command never lands beside
//                another of the same warp and direction still waiting.
//   q53_rzero,   A-64's restore half: a restore map names no zero GPR row
//   q53_pzero,   (CCV_P_PHYS_ZERO), no zero predicate (CCV_P_PRED_ZERO; RA rev
//   q53_rdup     140 (7)), and gives each architectural register a row of its
//                own (TI-25 (1)); the model checks the same
//                (sim/rcu/rcu_core.cpp). Checked as the map lands: launch copies
//                it unchanged into the engine (Migration tab, Launch).
//
//   q53_iso      A-35, RCU's half at the block (the model's, rcu_core.cpp: TI-13):
//                a restore's GPR rows and predicates are unwritten from its
//                map's landing until the restore writes them (RS on the
//                slices' RW port, PG on rcu_pred's ports 9-12); an issue in A
//                whose class reads a source row, or its guard predicate, that
//                is still unwritten fails. A write in the same cycle counts.
//                A-35's general form, every newly allocated row written before
//                any read, needs OOE's allocation, which only the SV top shows
//                (RI-42); this is the half RCU itself sees.
//
//   q53_dm       the demotion rows at rcu_pca_mig (Migration tab, Pace; RA
//                193): one engine sends rows 0..16 in order, every row of a
//                demotion its row 0's warp; a kill of the warp ends it
//                between rows (Kill), its next row then a new row 0.
//   q53_dmgap    the pace's K form (RA 194, RA 202 (2)): while a demotion has
//                rows to send, a credit (held or arriving: COMB) and no
//                stall, no more than K - 1 = 3 cycles pass without a row.
//                A longer wait is OOE breaking its idle-R rule (OA 590), or
//                RCU's engine slow: either is named. Held only for a run
//                whose OOE held the rule (+q53_idle_r=K); without it the
//                largest gap is printed ("RCU-Q53 dmgap max").
//   q53_rcr      the restore credits at pca_rcu_mig (Credits; RA 193, RA
//                195): one per landed row, in landing order; a live row's
//                credit is the cycle after its write (TI-13) and, under OOE's
//                idle-R rule (+q53_idle_r=K), within L = 6 + (K - 1) + (F - 1)K
//                of its valid once its restore has launched, or of the launch
//                less 3 for a row that landed before it (the valid that row
//                would have had to launch at that edge; RA 195, whose L = 9 is
//                the R-idle bound). The largest latency seen is printed at the
//                end ("RCU-Q53 rcr max").
//   q53_dead     a credit after no write is a dead row's: its warp killed
//                since its last map landed, and no write in its pop's A+1 or
//                A+2 (RI-6 (c)): a dead pop is never beside a write's.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK core_clk
`define CCV_RST rst
module rcu_q53_chk #(
  parameter int NS = 9,                                   // issue slots
  parameter int ND = 7,                                   // done slots
  parameter int CW = 27,                                  // rcu_dec_pkg::CLS_W
  parameter logic [8:0] PL = 9'h0ff,                      // slots whose sources are payload fields (else leads)
  localparam int TW = ccv_prov_pkg::CCV_P_W_ROB_TAG,
  localparam int WW = ccv_params_pkg::CCV_W_WARP_ID,
  localparam int NG = ccv_params_pkg::CCV_GPRS,
  localparam int WR = ccv_prov_pkg::CCV_P_W_PHYS_REG,
  localparam int NWP = 1 << WW,
  localparam int NP = ccv_params_pkg::CCV_PREDS,
  localparam int WP = ccv_prov_pkg::CCV_P_W_PHYS_PRED,
  localparam int ROWS = ccv_prov_pkg::CCV_P_PHYS_REGS,
  localparam int PROWS = ccv_prov_pkg::CCV_P_PRED_REGS,
  localparam int LAT = ccv_prov_pkg::CCV_LAT_LANE,        // derived from the links
  localparam int LSF = ccv_prov_pkg::CCV_LAT_SFU,
  localparam int H = LSF,                                 // A-1 .. A-LSF kept
  localparam int MR = ccv_params_pkg::CCV_W_MIG_ROW,
  localparam int CD = ccv_params_pkg::CCV_CREDIT_DEPTH
) (
  input logic              core_clk,
  input logic              rst_n,
  input logic [NS-1:0]     iv,          // issue valid (A-1)
  input logic [NS*TW-1:0]  itag,        // issue rob_tag (A)
  input logic [NS*2-1:0]   irow,        // issue done_row (A)
  input logic [ND-1:0]     dv,          // done valid (A+L)
  input logic [ND*TW-1:0]  dtag,        // done rob_tag (A+L+1)
  input logic [ND*2-1:0]   drow,        // done done_row (A+L+1)
  input logic              map_v,       // ooe_rcu_map valid (T-1)
  input logic [WW-1:0]     map_w,       // its payload (T)
  input logic              map_d,
  input logic [NG*WR-1:0]  map_g,
  input logic [NP*WP-1:0]  map_p,
  input logic [NS*CW-1:0]  icls,        // each slot's class word (A)
  input logic [NS*2*WR-1:0] isrc,       // phys_src (A)
  input logic [NS*WR-1:0]  isrc2,       // phys_src2 (A)
  input logic [NS*2*WR-1:0] lsrc,       // lead_phys_src (A-1)
  input logic [NS*WR-1:0]  lsrc2,       // lead_phys_src2 (A-1)
  input logic [NS*WP-1:0]  lgp,         // lead_guard_pred (A-1)
  input logic [ROWS*4-1:0] shit,        // slice (0, 0)'s row hits, row r port q at 4r + q
  input logic              sgws,        // ... its RW port carrying a restore row
  input logic [PROWS*17-1:0] phit,      // rcu_pred's row hits, row r port q at 17r + q
  input logic              cmd_v,       // rau_rcu_mig valid (T-1)
  input logic [WW-1:0]     cmd_w,       // its payload (T)
  input logic              cmd_d,
  input logic              kill_valid,  // K-1
  input logic [31:0]       kill_warp_mask, // K
  input logic              dl,          // rcu_mig: a demotion launches at this edge
  input logic [WW-1:0]     dl_w,
  input logic              rl,          // rcu_mig: a restore launches at this edge
  input logic [WW-1:0]     rl_w,
  input logic              ov,          // rcu_pca_mig valid (D+1)
  input logic [WW-1:0]     ow,          // its payload (D+2)
  input logic [MR-1:0]     orow,
  input logic              ost,         // rcu_pca_mig_stall
  input logic              ocr,         // rcu_pca_mig_credit
  input logic              pv,          // pca_rcu_mig valid (T-1)
  input logic [WW-1:0]     pwid,        // its payload (T)
  input logic [MR-1:0]     prow,
  input logic              pcr          // pca_rcu_mig_credit
);
  logic rst;
  assign rst = !rst_n;
  function automatic int lat(int k);
    return (k == 5 || k == 6) ? 1 : (k == 4) ? LSF - 1 : LAT - 1;
  endfunction

  // ---- q53_arrival -------------------------------------------------------
  // hv[j][s]: slot s's issue had its payload (A) j + 1 cycles ago.
  logic [NS-1:0]    ivq, dvq_s;
  logic [ND-1:0]    dvq;
  logic [NS-1:0]    hv [H];
  logic [NS*TW-1:0] ht [H];
  logic [NS*2-1:0]  hr [H];
  always_ff @(posedge core_clk) begin
    ivq <= rst ? '0 : iv;
    dvq <= rst ? '0 : dv;
    for (int j = H - 1; j > 0; j--) begin
      hv[j] <= hv[j - 1]; ht[j] <= ht[j - 1]; hr[j] <= hr[j - 1];
    end
    hv[0] <= rst ? '0 : ivq; ht[0] <= itag; hr[0] <= irow;
  end
  initial for (int j = 0; j < H; j++) hv[j] = '0;
  // A done's payload is on the wire now (its valid was, a cycle ago): its
  // issue's A is L + 1 cycles back, hv[L].
  logic [ND-1:0] dmiss;
  always_comb
    for (int k = 0; k < ND; k++) begin
      automatic int L = lat(k);
      automatic logic hit = 1'b0;
      for (int s = 0; s < NS; s++)
        hit |= hv[L][s] && ht[L][s*TW +: TW] == dtag[k*TW +: TW] && hr[L][s*2 +: 2] == drow[k*2 +: 2];
      dmiss[k] = dvq[k] && !hit;
    end
  `CCV_ASSERT_AT(core_clk, rst, q53_arrival, dmiss == '0)

  // ---- q53_pair, q53_one ---------------------------------------------------
  // Landed and waiting, per (warp, direction): a map or command lands in its
  // payload cycle; a launch takes one of each; a kill drops a killed warp's
  // at the edge ending K+1, as rcu_mig's entries leave (a launch it already
  // made stands; a land at K+1 stays: rcu_mig drops by the kill's event).
  logic          mapq, cmdq, kvq, kap;
  logic [31:0]   kmq;
  logic [1:0]    mc [NWP][2];
  logic [1:0]    cc [NWP][2];
  always_ff @(posedge core_clk) begin
    mapq <= rst ? 1'b0 : map_v;
    cmdq <= rst ? 1'b0 : cmd_v;
    kvq  <= rst ? 1'b0 : kill_valid;
    kap  <= rst ? 1'b0 : kvq;            // high in K+1
    if (kvq) kmq <= kill_warp_mask;
  end
  logic dbad;
  assign dbad = dl && (mc[dl_w][0] == 0 || cc[dl_w][0] == 0);
  logic rbad;
  assign rbad = rl && (mc[rl_w][1] == 0 || cc[rl_w][1] == 0);
  `CCV_ASSERT_AT(core_clk, rst, q53_pair, !dbad && !rbad)
  `CCV_ASSERT_AT(core_clk, rst, q53_one,
                 !(mapq && mc[map_w][map_d] != 0 && !(kap && kmq[map_w])) &&
                 !(cmdq && cc[cmd_w][cmd_d] != 0 && !(kap && kmq[cmd_w])))
  // The counters' next state, combinational (CCV-L04), then flopped.
  logic [1:0] mc_n [NWP][2];
  logic [1:0] cc_n [NWP][2];
  always_comb
    for (int w = 0; w < NWP; w++)
      for (int d = 0; d < 2; d++) begin
        mc_n[w][d] = (kap && kmq[w]) ? 2'd0 : mc[w][d];
        cc_n[w][d] = (kap && kmq[w]) ? 2'd0 : cc[w][d];
        if ((dl && dl_w == w && d == 0) || (rl && rl_w == w && d == 1)) begin
          if (mc_n[w][d] != 0) mc_n[w][d] = mc_n[w][d] - 1'b1;
          if (cc_n[w][d] != 0) cc_n[w][d] = cc_n[w][d] - 1'b1;
        end
        if (mapq && map_w == w && map_d == d && mc_n[w][d] != 2'd3) mc_n[w][d] = mc_n[w][d] + 1'b1;
        if (cmdq && cmd_w == w && cmd_d == d && cc_n[w][d] != 2'd3) cc_n[w][d] = cc_n[w][d] + 1'b1;
      end
  always_ff @(posedge core_clk)
    for (int w = 0; w < NWP; w++)
      for (int d = 0; d < 2; d++) begin
        mc[w][d] <= rst ? 2'd0 : mc_n[w][d];
        cc[w][d] <= rst ? 2'd0 : cc_n[w][d];
      end

  // ---- q53_rzero, q53_rdup ----------------------------------------------
  logic rz, rd, pz;
  always_comb begin
    rz = 1'b0; rd = 1'b0; pz = 1'b0;
    for (int q = 0; q < NP; q++) pz |= map_p[q*WP +: WP] == WP'(ccv_prov_pkg::CCV_P_PRED_ZERO);
    for (int a = 0; a < NG; a++) begin
      rz |= map_g[a*WR +: WR] == WR'(ccv_prov_pkg::CCV_P_PHYS_ZERO);
      for (int b = 0; b < a; b++) rd |= map_g[a*WR +: WR] == map_g[b*WR +: WR];
    end
  end
  `CCV_ASSERT_AT(core_clk, rst, q53_rzero, !(mapq && map_d && rz))
  `CCV_ASSERT_AT(core_clk, rst, q53_rdup, !(mapq && map_d && rd))
  `CCV_ASSERT_AT(core_clk, rst, q53_pzero, !(mapq && map_d && pz))

  // ---- q53_iso -------------------------------------------------------------
  logic [NS*2*WR-1:0] lsq;
  logic [NS*WR-1:0]   ls2q;
  logic [NS*WP-1:0]   lgq;
  logic [255:0]       ug;       // GPR rows unwritten (index space of the 8-bit row)
  logic [63:0]        up;       // predicates unwritten
  always_ff @(posedge core_clk) begin
    lsq <= lsrc; ls2q <= lsrc2; lgq <= lgp;
  end
  // Written now: the restore's GPR row (every slice writes it; slice (0, 0)
  // stands for all), its predicates on PG.
  logic [255:0] gw;
  logic [63:0]  pw;
  always_comb begin
    gw = '0; pw = '0;
    for (int r = 0; r < ROWS; r++) gw[r] = sgws && shit[r*4 + 2];
    for (int r = 0; r < PROWS; r++)
      for (int q = 9; q < 13; q++) pw[r] |= phit[r*17 + q];
  end
  logic [255:0] ugn;
  assign ugn = ug & ~gw;
  logic [63:0]  upn;
  assign upn = up & ~pw;
  logic [NS-1:0] ibad;
  always_comb
    for (int s = 0; s < NS; s++) begin
      automatic logic [CW-1:0] c = icls[s*CW +: CW];
      automatic logic [2*WR-1:0] ps = PL[s] ? isrc[s*2*WR +: 2*WR] : lsq[s*2*WR +: 2*WR];
      automatic logic [WR-1:0] p2 = PL[s] ? isrc2[s*WR +: WR] : ls2q[s*WR +: WR];
      automatic logic [WR-1:0] src [3];
      src[0] = ps[WR +: WR]; src[1] = ps[0 +: WR]; src[2] = p2;
      ibad[s] = 1'b0;
      for (int i = 0; i < 3; i++)
        ibad[s] |= c[rcu_dec_pkg::CLS_READS + i] && ugn[src[i]];
      ibad[s] |= (c[rcu_dec_pkg::CLS_GUARDED] || c[rcu_dec_pkg::CLS_PDATA]) && upn[lgq[s*WP +: WP]];
      ibad[s] &= ivq[s];
    end
  `CCV_ASSERT_AT(core_clk, rst, q53_iso, ibad == '0)
  logic [255:0] ug_n;
  logic [63:0]  up_n;
  always_comb begin
    ug_n = ugn;
    up_n = upn;
    if (mapq && map_d) begin
      for (int a = 0; a < NG; a++) ug_n[map_g[a*WR +: WR]] = 1'b1;
      for (int q = 0; q < NP; q++) up_n[map_p[q*WP +: WP]] = 1'b1;
    end
  end
  always_ff @(posedge core_clk) begin
    ug <= rst ? '0 : ug_n;
    up <= rst ? '0 : up_n;
  end

  // ---- q53_dm, q53_dmgap ---------------------------------------------------
  // OOE's idle-R rule, K (OA 590): +q53_idle_r=K for a run whose OOE held
  // it; 0 (none given) measures q53_dmgap's gap and q53_rcr's latency only,
  // since the skeleton's OOE runs no idle-R (OOE's idle_r_k, 0 by default).
  int KR = 0;
  initial if (!$value$plusargs("q53_idle_r=%d", KR)) KR = 0;
  localparam logic [MR-1:0] R16 = MR'(16);   // the predicate row, the last
  logic          ovq, ostq, ostqq, davq;
  logic [NWP-1:0] kml;                       // last cycle's kill mask (K), or none
  int            dcr;                        // dm_cred before this cycle's go: CD less valids, plus credits, before now
  logic [MR-1:0] dexp;                       // the row the next payload carries (0: a new demotion)
  logic [WW-1:0] dw;                         // the demotion's warp
  logic          dk;                         // a kill named it
  int            dgap;                       // cycles a row could have gone and did not
  int            dgmax;
  logic [NWP-1:0] kmn;   // the kill's mask, in K
  assign kmn = kvq ? kill_warp_mask[NWP-1:0] : '0;
  // A payload now, its valid a cycle ago.
  logic d0;
  assign d0 = ovq && orow == '0;
  logic dord;
  assign dord = !ovq || (orow == dexp && (dexp == '0 || ow == dw)) || (dk && orow == '0);
  logic [WW-1:0] dwn;
  assign dwn = d0 ? ow : dw;
  logic [MR-1:0] dexpn;
  logic          dkn, davl, ddue;
  int            dgapn;
  always_comb begin
    dexpn = dexp;
    if (ovq) dexpn = orow == R16 ? '0 : orow + 1'b1;
    dkn = d0 ? ((kml[ow] || kmn[ow]) && dexpn != '0) : dk;
    if (kmn[dwn] && dexpn != '0) dkn = 1'b1;
    // A credit for this cycle's decision: held after the last go, or arriving.
    davl = dcr - int'(ov) + int'(ocr) > 0;
    // Last cycle's decision was owed a row: one sent, not the last, no kill,
    // a credit, and no stall on the wire then or the cycle before.
    ddue = dexpn != '0 && !dkn && davq && !ostq && !ostqq;
    dgapn = ov ? 0 : ddue ? dgap + 1 : 0;
  end
  `CCV_ASSERT_AT(core_clk, rst, q53_dm, dord)
  `CCV_ASSERT_AT(core_clk, rst, q53_dmgap, KR == 0 || dgapn < KR)
  always_ff @(posedge core_clk) begin
    ovq   <= rst ? 1'b0 : ov;
    ostq  <= rst ? 1'b0 : ost;
    ostqq <= rst ? 1'b0 : ostq;
    davq  <= rst ? 1'b0 : davl;
    kml   <= rst ? '0 : kmn;
    dcr   <= rst ? CD : dcr + int'(ocr) - int'(ov);
    dexp  <= rst ? '0 : dexpn;
    dw    <= dwn;
    dk    <= rst ? 1'b0 : dkn;
    dgap  <= rst ? 0 : dgapn;
    dgmax <= rst ? 0 : dgapn > dgmax ? dgapn : dgmax;
  end

  // ---- q53_rcr, q53_dead ---------------------------------------------------
  // Landed rows in landing order, each with its valid's cycle and its
  // reference (the valid, or the launch less 3 for a row before it; -1 until
  // its restore launches). The k-th credit is the k-th row's (RA 193).
  // The bound, valid to credit: 6 at best (Credits: decided at T+2, credit
  // at D+3), plus K - 1 cycles of RW held before the row's own free cycle,
  // plus K for each of the F - 1 rows the FIFO may hold ahead of it, each
  // needing one of RW's free cycles, at most K apart under the idle-R rule:
  // 6 + (K - 1) + (F - 1)K, 21 at K = 4 (mig_tb measures 19 at M5's worst
  // phase), 9 with R idle (K = 1). RA 195's 9 leaves out the rows ahead.
  int L;
  always_comb L = 6 + (KR - 1) + (CD - 1) * KR;
  localparam int QD = 2 * CD;
  logic          pvq, wrq;
  longint        cyc;
  logic [WW-1:0] rq_w [QD];
  longint        rq_v [QD];
  longint        rq_r [QD];
  int            rq_h, rq_n;
  logic [NWP-1:0] ropen;                      // the warp's restore launched, its row 16 not landed
  logic [NWP-1:0] kdw;                        // the warp killed since its last map landed
  longint        rmax;
  int            rrows, drows;
  logic wr;                   // a restore write now (RW's row, or PG)
  assign wr = (|gw) || (|pw);
  logic [WW-1:0] rq_wn [QD];
  longint        rq_vn [QD];
  longint        rq_rn [QD];
  int            rq_hn, rq_nn;
  logic [NWP-1:0] ropenn, kdwn;
  logic          cbad, dbad2;
  longint        rmaxn;
  always_comb begin
    rq_wn = rq_w; rq_vn = rq_v; rq_rn = rq_r; rq_hn = rq_h; rq_nn = rq_n;
    ropenn = ropen; kdwn = kdw | kmn; rmaxn = rmax;
    cbad = 1'b0; dbad2 = 1'b0;
    if (mapq) kdwn[map_w] = 1'b0;
    // A row lands (its payload now).
    if (pvq) begin
      automatic int i = (rq_h + rq_n) % QD;
      cbad |= rq_n == QD;
      rq_wn[i] = pwid; rq_vn[i] = cyc - 1; rq_rn[i] = ropen[pwid] ? cyc - 1 : -1;
      if (prow == R16) ropenn[pwid] = 1'b0;
      rq_nn = rq_n + 1;
    end
    // Its restore launches: rows of the warp waiting take the launch less 3.
    if (rl) begin
      for (int j = 0; j < QD; j++) begin
        automatic int i = (rq_h + j) % QD;
        if (j < rq_nn && rq_wn[i] == rl_w && rq_rn[i] < 0) rq_rn[i] = rq_vn[i] > cyc - 3 ? rq_vn[i] : cyc - 3;
      end
      ropenn[rl_w] = 1'b1;
    end
    // A write's credit comes the cycle after it (TI-13).
    cbad |= wrq && !pcr;
    if (pcr) begin
      if (rq_nn == 0) cbad = 1'b1;
      else begin
        if (wrq) begin
          // Live: written, after its launch, within L.
          cbad |= rq_rn[rq_h] < 0 || (KR != 0 && !kdw[rq_wn[rq_h]] && cyc - rq_rn[rq_h] > L);
          if (rq_rn[rq_h] >= 0 && cyc - rq_rn[rq_h] > rmaxn) rmaxn = cyc - rq_rn[rq_h];
        end else
          // Dead: a killed warp's, popped with no write in its A+1 or A+2.
          dbad2 = !kdw[rq_wn[rq_h]] || wr;
        rq_hn = (rq_h + 1) % QD;
        rq_nn = rq_nn - 1;
      end
    end
  end
  `CCV_ASSERT_AT(core_clk, rst, q53_rcr, !cbad)
  `CCV_ASSERT_AT(core_clk, rst, q53_dead, !dbad2)
  always_ff @(posedge core_clk) begin
    pvq   <= rst ? 1'b0 : pv;
    wrq   <= rst ? 1'b0 : wr;
    cyc   <= rst ? 0 : cyc + 1;
    rq_w  <= rq_wn;
    rq_v  <= rq_vn;
    rq_r  <= rq_rn;
    rq_h  <= rst ? 0 : rq_hn;
    rq_n  <= rst ? 0 : rq_nn;
    ropen <= rst ? '0 : ropenn;
    kdw   <= rst ? '0 : kdwn;
    rmax  <= rst ? 0 : rmaxn;
    rrows <= rst ? 0 : rrows + int'(pcr && wrq);
    drows <= rst ? 0 : drows + int'(pcr && !wrq);
  end
  int dmrows;
  always_ff @(posedge core_clk) dmrows <= rst ? 0 : dmrows + int'(ov);
  final begin
    if (dmrows > 0) $display("RCU-Q53 dmgap max %0d over %0d rows (K %0d)", dgmax, dmrows, KR);
    if (rrows + drows > 0)
      $display("RCU-Q53 rcr max %0d over %0d live rows, %0d dead (L %0d)", rmax, rrows, drows, KR ? L : 0);
  end
endmodule
`undef CCV_CLK
`undef CCV_RST
