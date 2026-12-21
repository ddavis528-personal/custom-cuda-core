//===-- syu_bar_pipe.sv - SYU: the arrays, R's and X's data, M (syu_bar, S18) -===//
//
// Spec: docs/design-snapshots/syu-spec.md (live: CCV per-block architecture
//       specs, SYU tab rev 137): S2 and S15 (the rows), S4 (the count
//       rule's split), S14 (P1, P2, P4, P7, P9, P10), S17 (1) (D's read),
//       S18 (syu_bar's split: this is syu_bar_pipe).
// Model: sim/syu/syu_core.cpp: stageD()'s read, the R stage's capture,
//       stageX(), stageM()'s record (mArrive()'s write and pending count,
//       writeRow()), the cycle's array write, and traceStart()'s M fields
//       (the slices' and ans's view).
//
// One instance, under syu_bar's wiring-only parent. It holds the two row
// arrays (A0, ids 0-7; A1, ids 8-15: a context's row is 8 segments of 32
// lanes), W (last cycle's write, which the arrays take) and W2 (W's last
// write), X's data register, M, and P9's pending count. A report moves
// D (t), R (t+1: front's fr), X (t+2: front's fx), M (pipe's), in the
// model's order within a cycle (P10, SA rev 132):
//
// - D: the arrays read the row of fr's warp while R holds, else the bar
//   queue's head's while front's queue holds one, else the warp of the
//   report landing (S17 (1): D takes at landing, P6; the payload is the
//   wrapper's boundary flop, by wire). re is pipe's flop, on the lead below
//   or the port's valid (a report lands next cycle). The macro reads
//   before it writes: the row comes back next cycle without the write
//   presented this cycle (W) and next (W then).
// - R: X's data register (xd) takes the read's rows, with W2 (the write
//   the read missed) and W (this cycle's) forwarded in, as fr moves to X;
//   while X holds it takes W's write to its own row. Beside it R flops
//   X's row selects (rv[w], live[w]) with this cycle's M forwarded, and
//   X's forward selects: M's next write and W's next write against X's
//   warp next cycle.
// - X (front's fx): each array's row is M's write (a report that left X
//   last cycle for M, whose write is its X row: no count-rule phase, for
//   X holds behind those), else W's, else xd. A segment reads 0 when its
//   row-valid after this cycle's M is clear (the completion bypass). An
//   arrive takes its old segment and the new one (old | lanes) with the
//   row it writes; a wait its met lanes; a wait.phase its met lanes from
//   the entry's parity after this cycle's M; an exit its 16 covered bits
//   after the exit. Each 4-lane group's count of the lanes above it goes
//   to M for the count rule's final.
// - M: an arrive writes its row (into W): the new segment; a default
//   completion's 0 (its lanes were the completing phase); or, for a
//   count-rule final phase, the lanes cnt's remainder leaves over (the top
//   mrem of them). A count-rule phase before the final writes nothing.
//   A default-rule arrive counts its new lanes (P9) into the pending-count
//   flop, with its entry, unless it completes; cnt adds it next cycle.
//
// The kill acts the cycle after it reaches pipe's kin: pipe flops whether
// it takes X's next report (kfx) and R's next (kfr, the warp D reads), so
// X's and R's holds are front's, the kill applied, from pipe's own flops.
// M's register is kept twice: M as the cycle starts (the slices, ans and
// front apply the kill themselves) and M after the kill (row and cnt).
//
// Stage tags (CCV-L23): pipe's state is one stage, cb01h; every input is
// tagged cb00h, the read's data cb01h.
//
// Gates (CG): R's flops and M's data on X's lead (front's queue, landing,
// fr or fx: a report may be at R or X next cycle); M's flags on that lead
// or M valid; the pending count on M valid or itself; W on M's write; W2
// on W; the arrays on one array clock gate, open on a read or a write
// (MACRO-4). Ungated: the lead and the reset.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK syu_core_clk
`define CCV_RST rst_r01h
module syu_bar_pipe #(
  localparam int NW = ccv_params_pkg::CCV_WARP_CONTEXTS,   // 32
  localparam int WW = ccv_params_pkg::CCV_W_WARP_ID,       // 5
  localparam int SW = ccv_prov_pkg::CCV_P_W_CTA_SLOT,      // 3
  localparam int NS = 1 << SW,                             // 8 CTA slots
  localparam int IW = ccv_params_pkg::CCV_W_BAR_ID,        // 4
  localparam int NI = 1 << IW,                             // 16 barrier ids
  localparam int EW = ccv_params_pkg::CCV_W_BAR_ENTRY,     // 6
  localparam int NE = ccv_params_pkg::CCV_BARRIER_ENTRIES, // 64
  localparam int LM = ccv_params_pkg::CCV_W_LANE_MASK,     // 32
  localparam int CW = ccv_params_pkg::CCV_W_BAR_INIT_COUNT, // 10: an init's count (aux's low bits)
  localparam int SA = NI / 2,                              // 8 ids an array
  localparam int RW = SA * LM,                             // 256: a row
  localparam int PW = 6,                                   // a count of 32 lanes
  localparam int NG = LM / 4,                              // 8 groups of 4 lanes
  localparam int GW = 5                                    // a group's count above it (0-28)
) (
  input  logic                 syu_core_clk,
  input  logic                 rst_n,
  // front: D's read (S17 (1), P10) and X's lead.
  input  logic                 vb_cb00h,          // front's vb: a report lands this cycle
  input  logic                 qne_cb00h,         // front's queue holds a report (landed before this cycle)
  input  logic [WW-1:0]        qhw_cb00h,         //   its head's warp
  // The bar channel at SYU's port (S17 (1), P6; a wire through the parents):
  // the valid (a report lands next cycle: re's lead) and, in the landing
  // cycle, the payload's warp (the wrapper's boundary flop), which D reads
  // when front's queue is empty.
  input  logic                 bvl_cb00h,
  input  logic [WW-1:0]        bpw_cb00h,
  input  logic                 frv_cb00h,         // fr (R) holds a report
  input  logic [WW-1:0]        frw_cb00h,
  input  logic [SW-1:0]        frsl_cb00h,
  // front's fx (X); pipe applies the kill that acts this cycle (kfx).
  input  logic                 fxv_cb00h,
  input  logic [WW-1:0]        fxw_cb00h,
  input  logic [SW-1:0]        fxsl_cb00h,
  input  logic [IW-1:0]        fxid_cb00h,
  input  logic [2:0]           fxkd_cb00h,
  input  logic [LM-1:0]        fxis_cb00h,
  input  logic [LM-1:0]        fxgu_cb00h,
  input  logic [LM-1:0]        fxax_cb00h,
  input  logic [15:0]          fxc_cb00h,         // fx's four 8-lane counts of issue & guard (front's, from landing)
  input  logic                 fxhd_cb00h,
  input  logic [EW-1:0]        fxent_cb00h,       // base[slot] + id
  input  logic [NE-1:0]        fxoh_cb00h,        //   one-hot
  // The kill: the one that acts next cycle, and the last one's mask.
  input  logic                 kin_cb00h,
  input  logic [NW-1:0]        kinm_cb00h,
  input  logic [NW-1:0]        kmask_cb00h,
  // cnt's flops.
  input  logic                 xhold_cb00h,       // M keeps its report next cycle (another phase, an init's second)
  input  logic                 xhra_cb00h,        //   the same, cnt's copy for the read address alone (NGD-8)
  input  logic                 mcwa_cb00h,        // M holds a count-rule arrive phase (P10: X holds behind it)
  input  logic                 mdf_cb00h,         // M's entry is under the default rule (n = 0)
  input  logic                 mclr_cb00h,        // M completes a count-rule phase or an init
  input  logic                 mfl_cb00h,         //   and flips its entry's parity (P13: not when k is even)
  input  logic [PW-1:0]        mrem_cb00h,        //   a phase's remainder after it (the final's: lanes left over)
  input  logic [NE-1:0]        par_cb00h,         // each entry's parity
  input  logic [NS*NW-1:0]     smk_cb00h,         // the slot copy's contexts
  // row's flops.
  input  logic [NW*NI-1:0]     rv_cb00h,          // row-valid, [NI*v + id]
  input  logic [NW*LM-1:0]     live_cb00h,        // live lanes, [LM*v + lane]
  input  logic                 cpo_cb00h,         // cov_pre for M's arrive
  input  logic                 rvo_cb00h,         // rv_other
  // To row and cnt: M, with the kill that acts this cycle applied.
  output logic                 mv_o_cb01h,
  output logic                 mar_o_cb01h,       //   an arrive
  output logic                 mex_o_cb01h,       //   an exit
  output logic                 min_o_cb01h,       //   an init
  output logic [WW-1:0]        mw_o_cb01h,
  output logic [SW-1:0]        msl_o_cb01h,
  output logic [IW-1:0]        mid_o_cb01h,
  output logic [IW-1:0]        mic_o_cb01h,       // M's id, the slices' copy (NGD-7; S19)
  output logic [EW-1:0]        ment_o_cb01h,
  output logic                 mown_o_cb01h,      // the arrive's segment covers its context's live lanes
  output logic                 msnz_o_cb01h,      //   and is not 0
  output logic [LM-1:0]        mln_o_cb01h,       // the report's lanes (issue & guard)
  output logic [NI-1:0]        mcv_o_cb01h,       // the exit's covered bits
  // To cnt: the pending count (P9): last cycle's default arrive's new lanes.
  output logic                 pv_o_cb01h,
  output logic [EW-1:0]        pe_o_cb01h,
  output logic [PW-2:0]        pnl_o_cb01h,       // the pending count's halves: lanes 0-15
  output logic [PW-2:0]        pnh_o_cb01h,       //   and 16-31 (cnt adds both)
  // To the slices and ans: M as the cycle starts (each applies the kill).
  output logic [WW-1:0]        mwf_o_cb01h,       // M's warp (front, ctx; its own copy, NGD-7)
  output logic [NW-1:0]        mhit_o_cb01h,      // a record that changes the context
  output logic                 mkw_o_cb01h,       //   its kind, one-hot: wait
  output logic                 mkp_o_cb01h,       //     wait.phase
  output logic                 mkn_o_cb01h,       //     nanowait
  output logic                 mkm_o_cb01h,       //     mwait
  output logic                 mka_o_cb01h,       //     arm
  output logic                 mheld_o_cb01h,
  output logic                 mpar_o_cb01h,      //   the entry's parity as X read it (P2)
  output logic                 maxz_o_cb01h,      //   aux is not 0
  output logic [LM-1:0]        missue_o_cb01h,
  output logic [LM-1:0]        mguard_o_cb01h,
  output logic [LM-1:0]        mmet_o_cb01h,      //   the wait's lanes met at X
  output logic [LM-1:0]        maux_o_cb01h,      //   aux (wait.phase's expected phases; ans's count)
  output logic [NW-1:0]        mt_o_cb01h,        // a timed record (nanowait, mwait): its context
  output logic                 bhold_o_cb01h,     // M holds a context of the kill's mask
  // To front: M's look-ahead (P7).
  output logic                 mla_o_cb01h,       // M holds an exit or an n = 0 init
  output logic [SW-1:0]        mlsl_o_cb01h,      //   its slot
  // DFT (params/bist.json; TI-958, SA-31 (2)): the two macros' broadcast
  // BIST group 1, each macro's spare row, scan, and the array gate's scan
  // override. Ported up unchanged to ccv_syu, whose wrapper ties them off
  // until BIST insertion. Each is ccv_syu's port of bist.json's name, with
  // its stage here (CCV-L23: a sequential child's ports say their stage).
  input  logic                 bist_g1_en_cb00h,
  input  logic                 bist_g1_re_cb00h,
  input  logic [WW-1:0]        bist_g1_raddr_cb00h,
  input  logic                 bist_g1_we_cb00h,
  input  logic [WW-1:0]        bist_g1_waddr_cb00h,
  input  logic [RW-1:0]        bist_g1_wdata_cb00h,
  input  logic                 rep_bar_rf0_row_en_cb00h,
  input  logic [WW-1:0]        rep_bar_rf0_row_cb00h,
  input  logic                 rep_bar_rf1_row_en_cb00h,
  input  logic [WW-1:0]        rep_bar_rf1_row_cb00h,
  input  logic                 scan_en_cb00h,
  input  logic                 test_en_cb00h
);
  localparam logic [2:0] K_ARRIVE = 3'd0, K_WAIT = 3'd1, K_PHASE = 3'd2, K_EXIT = 3'd3,
                         K_NANO = 3'd4, K_MWAIT = 3'd5, K_ARM = 3'd6, K_INIT = 3'd7;

  // Mutants (test/syu/run-rtl.sh): each must fail the bench.
`ifdef CCV_MUT_PIPE_NOW2
  localparam bit M_NOW2 = 1'b1;      // R leaves out W2 (the write its read missed)
`else
  localparam bit M_NOW2 = 1'b0;
`endif
`ifdef CCV_MUT_PIPE_NOMFWD
  localparam bit M_NOMFWD = 1'b1;    // X leaves out M's write to its row
`else
  localparam bit M_NOMFWD = 1'b0;
`endif
`ifdef CCV_MUT_PIPE_NORVF
  localparam bit M_NORVF = 1'b1;     // R's row-valid select leaves out M's change
`else
  localparam bit M_NORVF = 1'b0;
`endif
`ifdef CCV_MUT_PIPE_PENDKEEP
  localparam bit M_PENDKEEP = 1'b1;  // a default completion keeps its pending count
`else
  localparam bit M_PENDKEEP = 1'b0;
`endif
`ifdef CCV_MUT_PIPE_NOPORTW
  localparam bit M_NOPORTW = 1'b1;   // D reads the queue head's row at landing, never the port's warp
`else
  localparam bit M_NOPORTW = 1'b0;
`endif
`ifdef CCV_MUT_PIPE_NOBVL
  localparam bit M_NOBVL = 1'b1;     // the arrays' re leaves out the port valid's lead
`else
  localparam bit M_NOBVL = 1'b0;
`endif
`ifdef CCV_MUT_PIPE_RANKLO
  localparam bit M_RANKLO = 1'b1;    // the count rule's final writes its lowest lanes
`else
  localparam bit M_RANKLO = 1'b0;
`endif

  // ---- Reset (RST-1) ----
  logic rst_cb01h_n;
  always_ff @(posedge syu_core_clk) rst_cb01h_n <= rst_n;
  logic rst_r01h;
  assign rst_r01h = !rst_cb01h_n;

  // ---- The state ----
  logic             xl_q_cb01h, re_q_cb01h;            // the lead: a report may be at R or X; the arrays read
  logic             fl_q_cb01h;                        // fr or fx held a report last cycle (M's flags' lead)
  logic             kfx_q_cb01h, kfr_q_cb01h;          // the kill acting this cycle takes fx, fr
  // M (the kill that acts this cycle applied in mva; mvb is M as the cycle starts).
  logic             mvb_q_cb01h;
  (* keep *) logic  mva_q_cb01h, mar_q_cb01h, mex_q_cb01h;
  (* keep *) logic  mva_k_cb01h, mar_k_cb01h, mex_k_cb01h, min_k_cb01h;
  (* keep *) logic [WW-1:0] mw_q_cb01h, mw_k_cb01h, mwf_k_cb01h;
  (* keep *) logic [SW-1:0] msl_q_cb01h, msl_k_cb01h;
  (* keep *) logic [IW-1:0] mid_q_cb01h, mid_k_cb01h, mic_k_cb01h;
  (* keep *) logic [EW-1:0] ment_q_cb01h, ment_k_cb01h;
  (* keep *) logic  mown_q_cb01h, msnz_q_cb01h, mown_k_cb01h, msnz_k_cb01h;
  (* keep *) logic [LM-1:0] mln_q_cb01h, mln_k_cb01h;
  logic [NI-1:0]    mcv_q_cb01h;
  logic [LM-1:0]    mnw_q_cb01h;                       // the arrive's new lanes, lanes & ~old segment (P9's count)
  logic [RW-1:0]    mrow_q_cb01h;                      // the row M writes (the new segment in it)
  logic [NG*GW-1:0] mga_q_cb01h;                       // each group's count of the lanes above it
  logic [NW-1:0]    mhit_q_cb01h, mt_q_cb01h;
  (* keep *) logic  mkw_q_cb01h, mkp_q_cb01h, mkn_q_cb01h, mkm_q_cb01h, mka_q_cb01h;
  (* keep *) logic  mheld_q_cb01h, mpar_q_cb01h, maxz_q_cb01h;
  logic             bhold_q_cb01h, mla_q_cb01h;
  logic [SW-1:0]    mlsl_q_cb01h;
  (* keep *) logic [LM-1:0] mis_q_cb01h, mgu_q_cb01h, mmet_q_cb01h, max_q_cb01h;
  // The outputs' own copies (NGD-7, TI-958): each is loaded by its output
  // alone; its hold reads the main register, which carries the rest. Both
  // (* keep *), or synthesis merges them.
  (* keep *) logic  mkw_k_cb01h, mkp_k_cb01h, mkn_k_cb01h, mkm_k_cb01h, mka_k_cb01h, mheld_k_cb01h, mpar_k_cb01h, maxz_k_cb01h;
  (* keep *) logic [LM-1:0] mis_k_cb01h, mgu_k_cb01h, mmet_k_cb01h, max_k_cb01h;
  // The pending count (P9).
  (* keep *) logic  pv_q_cb01h, pv_k_cb01h;
  logic [EW-1:0]    pe_q_cb01h;
  logic [PW-2:0]    pnl_q_cb01h, pnh_q_cb01h;          // the count's halves (lanes 0-15, 16-31)
  // W: last cycle's write (the arrays take it); W2: W's last.
  logic             wv_q_cb01h, warr_q_cb01h, w2v_q_cb01h, w2arr_q_cb01h;
  logic [WW-1:0]    wrow_q_cb01h, w2row_q_cb01h;
  logic [RW-1:0]    wdat_q_cb01h, w2dat_q_cb01h;
  // X's data register and R's selects for X.
  logic [2*RW-1:0]  xd_q_cb01h;
  logic [1:0]       fmq_q_cb01h, fwq_q_cb01h;          // X's row is M's write, W's (per array)
  logic [NI-1:0]    rvx_q_cb01h;                       // X's context's row-valid, M's change in
  logic [LM-1:0]    lvx_q_cb01h;                       //   and its live lanes
  logic             xmw_q_cb01h;                       // X's warp is M's (made at R: fx's warp next cycle is M's)
  logic             xms_q_cb01h;                       //   and X's slot is M's

  // ---- The holds (front's, from pipe's flops and the kill's) ----
  // fx and fr with the kill acting this cycle applied; X holds behind M
  // (M busy, or M's count-rule phase writes X's warp's row, P10); R holds
  // while X does.
  logic fxa_cb01h, fra_cb01h, xmcw_cb01h, xh_cb01h, rh_cb01h;
  assign fxa_cb01h  = fxv_cb00h && !kfx_q_cb01h;
  assign fra_cb01h  = frv_cb00h && !kfr_q_cb01h;
  assign xmcw_cb01h = mcwa_cb00h && xmw_q_cb01h;   // xmw: fx's warp is M's (R's flop)
  assign xh_cb01h   = fxa_cb01h && (xhold_cb00h || xmcw_cb01h);
  assign rh_cb01h   = fra_cb01h && xh_cb01h;
  // X's report next cycle is fx's while it holds, else fr's (each select
  // below is made for both, and xh picks).

  // ---- The arrays ----
  // D's read: fr's row while R holds, else the queue's head's.
  logic [WW-1:0] ra_cb01h;
  // (rh = fra && fxa && (xhold || xmcw): each branch of xhold made from
  // pipe's flops and front's, and cnt's xhold picks last.)
  logic rpr_cb01h, rpm_cb01h;
  logic [WW-1:0] rap_cb01h, ram_cb01h;
  assign rpr_cb01h = fra_cb01h && fxa_cb01h;
  assign rpm_cb01h = rpr_cb01h && xmcw_cb01h;
  // D's report: the queue head's while front's queue holds one, else the
  // one landing (S17 (1): taken at landing, P6).
  logic [WW-1:0] dw_cb00h;
  assign dw_cb00h  = (qne_cb00h || M_NOPORTW) ? qhw_cb00h : bpw_cb00h;
  assign rap_cb01h = rpr_cb01h ? frw_cb00h : dw_cb00h;
  assign ram_cb01h = rpm_cb01h ? frw_cb00h : dw_cb00h;
  assign ra_cb01h  = xhra_cb00h ? rap_cb01h : ram_cb01h;   // (xhold's own copy: M's hold fans xhold out)
  logic [2*RW-1:0] rd_cb01h;
  logic acg_en_cb01h, rf_clk;
  assign acg_en_cb01h = re_q_cb01h || wv_q_cb01h;
  ccv_common_array_cg u_acg (
    .clk    (syu_core_clk),
    .en     (acg_en_cb01h),
    .test_en(test_en_cb00h),
    .gclk   (rf_clk)
  );
  for (genvar a = 0; a < 2; a++) begin : g_rf
    ccv_common_rf_1r1w #(.W(RW), .D(NW)) u_rf (
      .clk   (rf_clk),
      .re    (re_q_cb01h),
      .raddr (ra_cb01h),
      .rdata (rd_cb01h[RW*a +: RW]),
      .we    (wv_q_cb01h && warr_q_cb01h == 1'(a)),
      .waddr (wrow_q_cb01h),
      .wdata (wdat_q_cb01h),
      .bist_en   (bist_g1_en_cb00h),
      .bist_re   (bist_g1_re_cb00h),
      .bist_raddr(bist_g1_raddr_cb00h),
      .bist_we   (bist_g1_we_cb00h),
      .bist_waddr(bist_g1_waddr_cb00h),
      .bist_wdata(bist_g1_wdata_cb00h),
      .rep_row_en(a == 0 ? rep_bar_rf0_row_en_cb00h : rep_bar_rf1_row_en_cb00h),
      .rep_row   (a == 0 ? rep_bar_rf0_row_cb00h : rep_bar_rf1_row_cb00h),
      .scan_en   (scan_en_cb00h)
    );
  end

  // ---- M this cycle, as row and cnt find it ----
  // M writes its row: an arrive, but not while cnt keeps M for its final
  // (xhold: P13's M1 and M2, which write nothing).
  logic we_cb01h, mph_cb00h;
  assign we_cb01h  = mva_q_cb01h && mar_q_cb01h && !xhold_cb00h;
  assign mph_cb00h = mclr_cb00h;   // with an arrive: a count-rule phase (an init writes nothing)
  // The default completion (S18): the same as row's and cnt's.
  logic dflt_cb01h, mcomp_cb01h, mset_cb01h;
  assign dflt_cb01h  = mva_q_cb01h && mar_q_cb01h && mdf_cb00h && cpo_cb00h && mown_q_cb01h &&
                       (rvo_cb00h || msnz_q_cb01h);
  assign mcomp_cb01h = dflt_cb01h || (mva_q_cb01h && mclr_cb00h);
  // M's row-valid bit after its write: set unless it completes; for the
  // final phase, if lanes are left over.
  assign mset_cb01h  = we_cb01h && !dflt_cb01h && (mph_cb00h ? (|mrem_cb00h) : msnz_q_cb01h);

  // ---- M's write data ----
  // The count rule's final: the top mrem lanes, a lane's rank above its
  // group's count (from X) plus the lanes above it in the group.
  logic [LM-1:0] rs_cb01h, mseg_cb01h;
  logic [RW-1:0] wd_cb01h;
  logic [PW-1:0] mlp_cb01h;
  assign mlp_cb01h = PW'($countones(mln_q_cb01h));
  always_comb
    for (int g = 0; g < NG; g++)
      for (int j = 0; j < 4; j++) begin
        logic [PW-1:0] r;
        logic [3:0]    up;
        up = 4'((5'b11110 << j) & 5'b01111);      // the group's lanes above j
        r  = PW'(mga_q_cb01h[GW*g +: GW]) + PW'($countones(mln_q_cb01h[4*g +: 4] & up));
        rs_cb01h[4*g + j] = mln_q_cb01h[4*g + j] && (M_RANKLO ? (mlp_cb01h - PW'(1) - r) < mrem_cb00h
                                                              : r < mrem_cb00h);
      end
  assign mseg_cb01h = dflt_cb01h ? '0 : mph_cb00h ? rs_cb01h : mrow_q_cb01h[LM*mid_q_cb01h[IW-2:0] +: LM];
  always_comb
    for (int s = 0; s < SA; s++)
      wd_cb01h[LM*s +: LM] = (mid_q_cb01h[IW-2:0] == (IW-1)'(s)) ? mseg_cb01h : mrow_q_cb01h[LM*s +: LM];

  // ---- R: X's data next cycle, and its selects ----
  // Each array: while X holds, its own row with W's write to it; else the
  // read's (fr's row), with W2 and W forwarded in (the read missed both).
  logic [2*RW-1:0] xd_n_cb01h;
  logic [1:0]      fwx_cb01h, fwr_cb01h, fw2r_cb01h, fmq_n_cb01h, fwq_n_cb01h;
  always_comb
    for (int a = 0; a < 2; a++) begin
      logic sx, sw, sw2, sr;
      fwx_cb01h[a]  = wv_q_cb01h && wrow_q_cb01h == fxw_cb00h && warr_q_cb01h == 1'(a);
      fwr_cb01h[a]  = wv_q_cb01h && wrow_q_cb01h == frw_cb00h && warr_q_cb01h == 1'(a);
      fw2r_cb01h[a] = w2v_q_cb01h && w2row_q_cb01h == frw_cb00h && w2arr_q_cb01h == 1'(a) && !M_NOW2;
      // (AND-OR, so the hold is data, not an enable from fx's inputs: CG-5.)
      sx  = xh_cb01h && !fwx_cb01h[a];
      sw  = xh_cb01h ? fwx_cb01h[a] : fwr_cb01h[a];
      sw2 = !xh_cb01h && !fwr_cb01h[a] && fw2r_cb01h[a];
      sr  = !xh_cb01h && !fwr_cb01h[a] && !fw2r_cb01h[a];
      xd_n_cb01h[RW*a +: RW] = (xd_q_cb01h[RW*a +: RW] & {RW{sx}}) | (wdat_q_cb01h & {RW{sw}}) |
                               (w2dat_q_cb01h & {RW{sw2}}) | (rd_cb01h[RW*a +: RW] & {RW{sr}});
      // Next cycle W is this cycle's M write; M's next write is X's row
      // when X moves into M this cycle (an arrive, fr's warp).
      fwq_n_cb01h[a] = we_cb01h && (xh_cb01h ? mw_q_cb01h == fxw_cb00h : mw_q_cb01h == frw_cb00h) &&
                       mid_q_cb01h[IW-1] == 1'(a);
      fmq_n_cb01h[a] = !xh_cb01h && fxa_cb01h && fxkd_cb00h == K_ARRIVE && fxw_cb00h == frw_cb00h &&
                       fxid_cb00h[IW-1] == 1'(a) && !M_NOMFWD;
    end
  // X's row selects next cycle, with this cycle's M in: its completion
  // clears its id over its slot, its write sets its own bit, its exit
  // clears its lanes.
  logic [NI-1:0] rvx_n_cb01h;
  logic [LM-1:0] lvx_n_cb01h;
  logic          nxm_cb01h, nxs_cb01h;
  // (Each select is made for fx's warp and for fr's, and xh picks last:
  // xh fans out to every bit, fxw's and frw's decodes only to their own.)
  logic [NI-1:0] rvf_cb00h, rvr_cb00h, rvs_cb01h;
  logic [LM-1:0] lvf_cb00h, lvr_cb00h, lvs_cb01h;
  assign rvf_cb00h = rv_cb00h[NI*fxw_cb00h +: NI];
  assign rvr_cb00h = rv_cb00h[NI*frw_cb00h +: NI];
  assign lvf_cb00h = live_cb00h[LM*fxw_cb00h +: LM];
  assign lvr_cb00h = live_cb00h[LM*frw_cb00h +: LM];
  assign rvs_cb01h = (rvf_cb00h & {NI{xh_cb01h}}) | (rvr_cb00h & {NI{!xh_cb01h}});
  assign lvs_cb01h = (lvf_cb00h & {LM{xh_cb01h}}) | (lvr_cb00h & {LM{!xh_cb01h}});
  assign nxm_cb01h = (xh_cb01h ? mw_q_cb01h == fxw_cb00h : mw_q_cb01h == frw_cb00h) && !M_NORVF;
  assign nxs_cb01h = (xh_cb01h ? msl_q_cb01h == fxsl_cb00h : msl_q_cb01h == frsl_cb00h) && !M_NORVF;
  always_comb
    for (int i = 0; i < NI; i++)
      rvx_n_cb01h[i] = (rvs_cb01h[i] && !(mcomp_cb01h && nxs_cb01h && mid_q_cb01h == IW'(i))) ||
                       (mset_cb01h && nxm_cb01h && mid_q_cb01h == IW'(i));
  assign lvx_n_cb01h = lvs_cb01h & ~(mln_q_cb01h & {LM{mva_q_cb01h && mex_q_cb01h && nxm_cb01h}});
  // The kill's, likewise: X's next (fx's or fr's), R's next (fr's or the
  // queue head's), M's next (M's own or fx's).
  logic kfx_n_cb01h, kfr_n_cb01h, kmn_cb01h;
  assign kfx_n_cb01h = kin_cb00h && (xh_cb01h ? kinm_cb00h[fxw_cb00h] : kinm_cb00h[frw_cb00h]);
  assign kfr_n_cb01h = kin_cb00h && (rh_cb01h ? kinm_cb00h[frw_cb00h] : kinm_cb00h[dw_cb00h]);
  // xmw's next: X's warp next cycle is M's next cycle.
  logic xmw_n_cb01h, xms_n_cb01h;

  // ---- X ----
  logic xar_cb00h, xwt_cb00h, xph_cb00h, xex_cb00h;
  assign xar_cb00h = fxkd_cb00h == K_ARRIVE;
  assign xwt_cb00h = fxkd_cb00h == K_WAIT;
  assign xph_cb00h = fxkd_cb00h == K_PHASE;
  assign xex_cb00h = fxkd_cb00h == K_EXIT;
  logic [LM-1:0] xln_cb00h;
  assign xln_cb00h = fxis_cb00h & fxgu_cb00h;
  // Each array's row: M's write, else W's, else X's data register.
  logic [2*RW-1:0] rb_cb01h;
  always_comb
    for (int a = 0; a < 2; a++)
      rb_cb01h[RW*a +: RW] = fmq_q_cb01h[a] ? mrow_q_cb01h :
                             (fwq_q_cb01h[a] ? wdat_q_cb01h : xd_q_cb01h[RW*a +: RW]);
  // Row-valid after this cycle's M.
  logic [NI-1:0] rvn_cb01h;
  logic          inm_cb01h, xm_cb01h;
  assign inm_cb01h = xms_q_cb01h;   // X's context is of M's slot (asserted below; R's flop)
  assign xm_cb01h  = xmw_q_cb01h;   // X's warp is M's (R's flop)
  always_comb
    for (int i = 0; i < NI; i++)
      rvn_cb01h[i] = (rvx_q_cb01h[i] && !(mcomp_cb01h && inm_cb01h && mid_q_cb01h == IW'(i))) ||
                     (mset_cb01h && xm_cb01h && mid_q_cb01h == IW'(i));
  // The live lanes after this cycle's M (an exit of fx's context).
  logic [LM-1:0] lvn_cb01h, lu_cb01h;
  assign lvn_cb01h = lvx_q_cb01h & ~(mln_q_cb01h & {LM{mva_q_cb01h && mex_q_cb01h && xm_cb01h}});
  assign lu_cb01h  = lvn_cb01h & ~xln_cb00h;   // live lanes the report does not bring (an exit's new live)
  // X's id: its segment (old, the bypass applied) and the new.
  logic [LM-1:0] sgi_cb01h, so_cb01h, sn_cb01h;
  logic          rvi_cb01h;
  // (M's change applied after fxid's select: idm, M's id is X's.)
  logic idm_cb01h;
  assign idm_cb01h = mid_q_cb01h == fxid_cb00h;
  assign rvi_cb01h = (rvx_q_cb01h[fxid_cb00h] && !(mcomp_cb01h && inm_cb01h && idm_cb01h)) ||
                     (mset_cb01h && xm_cb01h && idm_cb01h);
  assign sgi_cb01h = rb_cb01h[LM*fxid_cb00h +: LM];
  assign so_cb01h  = sgi_cb01h & {LM{rvi_cb01h}};
  assign sn_cb01h  = so_cb01h | xln_cb00h;
  // An arrive's new segment covers the live lanes: the live lanes it does
  // not bring were there (each branch from its own early terms).
  // (Each id's terms made beside xcv's, and fxid picks one bit last.)
  logic xown_cb01h, xsnz_cb01h;
  logic [NI-1:0] cvi_cb01h, nzi_cb01h;
  always_comb
    for (int i = 0; i < NI; i++) begin
      cvi_cb01h[i] = !(|(lu_cb01h & ~rb_cb01h[LM*i +: LM]));
      nzi_cb01h[i] = |rb_cb01h[LM*i +: LM];
    end
  assign xown_cb01h = rvi_cb01h ? cvi_cb01h[fxid_cb00h] : !(|lu_cb01h);
  assign xsnz_cb01h = (|xln_cb00h) || (rvi_cb01h && nzi_cb01h[fxid_cb00h]);
  // The row M writes: X's, the new segment at its id.
  logic [RW-1:0] xrow_cb01h;
  always_comb
    for (int s = 0; s < SA; s++)
      xrow_cb01h[LM*s +: LM] = (fxid_cb00h[IW-2:0] == (IW-1)'(s)) ? sn_cb01h
                                                                  : rb_cb01h[RW*fxid_cb00h[IW-1] + LM*s +: LM];
  // The entry's parity after this cycle's M (the drain never reaches X's slot, P7).
  logic xpar_cb01h;
  // M's flip forwarded: a default completion's, or cnt's mfl (P13: a
  // report of k phases flips the parity k mod 2 times).
  logic mflp_cb01h;
  assign mflp_cb01h = dflt_cb01h || (mva_q_cb01h && mfl_cb00h);
  assign xpar_cb01h = (|(par_cb00h & fxoh_cb00h)) ^ (mflp_cb01h && ment_q_cb01h == fxent_cb00h);
  // A wait's met lanes: the segment's (a clear bit: its phase completed,
  // or never arrived, O-99); a wait.phase's: the expected phase is not
  // the entry's.
  logic [LM-1:0] xmet_cb01h;
  assign xmet_cb01h = xln_cb00h & (xph_cb00h ? ~(fxax_cb00h ^ {LM{xpar_cb01h}}) : ~so_cb01h);
  // An exit's covered bits: each id's segment covers the new live lanes.
  logic [NI-1:0] xcv_cb01h;
  always_comb
    for (int i = 0; i < NI; i++)
      xcv_cb01h[i] = rvn_cb01h[i] ? cvi_cb01h[i] : !(|lu_cb01h);
  // Each 4-lane group's count of the lanes above it (the count rule's
  // final at M), from front's 8-lane counts (fxc): the bytes above the
  // group's byte, plus, for a byte's low group, the byte's high group.
  logic [NG*GW-1:0] xga_cb00h;
  logic [GW-1:0]    xab_cb00h [4];   // each byte's count of the bytes above it
  assign xab_cb00h[3] = '0;
  assign xab_cb00h[2] = GW'(fxc_cb00h[15:12]);
  assign xab_cb00h[1] = GW'(fxc_cb00h[15:12]) + GW'(fxc_cb00h[11:8]);
  assign xab_cb00h[0] = GW'(fxc_cb00h[15:12]) + GW'(fxc_cb00h[11:8]) + GW'(fxc_cb00h[7:4]);
  always_comb
    for (int k = 0; k < 4; k++) begin
      xga_cb00h[GW*(2*k+1) +: GW] = xab_cb00h[k];
      xga_cb00h[GW*(2*k) +: GW]   = xab_cb00h[k] + GW'($countones(xln_cb00h[8*k+4 +: 4]));
    end

  // ---- M's next cycle ----
  // Kept for another phase or an init's second cycle (cnt's xhold), else
  // X's report unless X holds (P10's hold behind M's count-rule write).
  logic          kp_cb00h, tx_cb01h, nvb_cb01h, nva_cb01h, nla_cb01h, nbh_cb01h;
  logic [WW-1:0] nw_cb01h;
  logic [2:0]    nkd_cb01h;
  assign kp_cb00h  = xhold_cb00h;
  assign tx_cb01h  = !xhold_cb00h && fxa_cb01h && !xmcw_cb01h;
  assign nvb_cb01h = (kp_cb00h && mva_q_cb01h) || tx_cb01h;
  assign nw_cb01h  = (mw_q_cb01h & {WW{kp_cb00h}}) | (fxw_cb00h & {WW{!kp_cb00h}});
  assign kmn_cb01h = kp_cb00h ? kinm_cb00h[mw_q_cb01h] : kinm_cb00h[fxw_cb00h];
  assign nva_cb01h = nvb_cb01h && !(kin_cb00h && kmn_cb01h);
  assign xmw_n_cb01h = xh_cb01h ? (kp_cb00h ? fxw_cb00h == mw_q_cb01h : 1'b1)
                                : (kp_cb00h ? frw_cb00h == mw_q_cb01h : frw_cb00h == fxw_cb00h);
  assign xms_n_cb01h = xh_cb01h ? (kp_cb00h ? fxsl_cb00h == msl_q_cb01h : 1'b1)
                                : (kp_cb00h ? frsl_cb00h == msl_q_cb01h : frsl_cb00h == fxsl_cb00h);
  // The kind (kept: M's own, from its one-hot classes; arrive is 0).
  logic [2:0] mkd_cb01h;
  (* keep *) logic min_q_cb01h;   // keep: else merged with min_k, its output copy (NGD-7)
  assign mkd_cb01h = {mkn_q_cb01h || mkm_q_cb01h || mka_q_cb01h || min_q_cb01h,
                      mkp_q_cb01h || mex_q_cb01h || mka_q_cb01h || min_q_cb01h,
                      mkw_q_cb01h || mex_q_cb01h || mkm_q_cb01h || min_q_cb01h};
  assign nkd_cb01h = (mkd_cb01h & {3{kp_cb00h}}) | (fxkd_cb00h & {3{!kp_cb00h}});
  logic [CW-1:0] nax_cb01h;
  assign nax_cb01h = (max_q_cb01h[CW-1:0] & {CW{kp_cb00h}}) | (fxax_cb00h[CW-1:0] & {CW{!kp_cb00h}});
  logic [SW-1:0] nsl_cb01h;
  assign nsl_cb01h = (msl_q_cb01h & {SW{kp_cb00h}}) | (fxsl_cb00h & {SW{!kp_cb00h}});
  assign nla_cb01h = nvb_cb01h && (nkd_cb01h == K_EXIT || (nkd_cb01h == K_INIT && nax_cb01h == '0));
  // bhold: M next holds a context of the kill's mask as it then stands.
  // kmask is front's flop, a cycle behind kin; a kill landing now voids
  // M next if it is in its mask (nva), and leaves it out of bhold if not.
  assign nbh_cb01h = nvb_cb01h && !kin_cb00h && kmask_cb00h[nw_cb01h];
  // The one-hot context and its class (the slices' and ans's).
  logic [NW-1:0] nhit_cb01h, nt_cb01h;
  logic          nchg_cb01h, ntm_cb01h;
  assign nchg_cb01h = nkd_cb01h == K_WAIT || nkd_cb01h == K_PHASE || nkd_cb01h == K_NANO ||
                      nkd_cb01h == K_MWAIT || nkd_cb01h == K_ARM;
  assign ntm_cb01h  = nkd_cb01h == K_NANO || nkd_cb01h == K_MWAIT;
  assign nhit_cb01h = (NW'(1) << nw_cb01h) & {NW{nvb_cb01h && nchg_cb01h}};
  assign nt_cb01h   = (NW'(1) << nw_cb01h) & {NW{nvb_cb01h && ntm_cb01h}};
  // The pending count (P9): a default-rule arrive's new lanes, unless it
  // completes (its lanes were the completing phase).
  logic          pv_n_cb01h;
  logic [PW-2:0] pnl_n_cb01h, pnh_n_cb01h;
  assign pv_n_cb01h = mva_q_cb01h && mar_q_cb01h && mdf_cb00h && (M_PENDKEEP || !dflt_cb01h);
  // (Two halves: one popcount of 32 lanes from a flop is over the depth;
  // cnt adds both, beside its other early operand.)
  assign pnl_n_cb01h = (PW-1)'($countones(mnw_q_cb01h[LM/2-1:0]));
  assign pnh_n_cb01h = (PW-1)'($countones(mnw_q_cb01h[LM-1:LM/2]));

  // ---- The registers ----
  // Ungated: the lead. A report may be at R or X next cycle (front's
  // queue, landing, fr or fx), and the arrays read for D or a held fr.
  logic xl_n_cb00h;
  assign xl_n_cb00h = qne_cb00h || vb_cb00h || frv_cb00h || fxv_cb00h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      xl_q_cb01h <= 1'b0;
      re_q_cb01h <= 1'b0;
      fl_q_cb01h <= 1'b0;
    end else begin
      xl_q_cb01h <= xl_n_cb00h;
      re_q_cb01h <= xl_n_cb00h || (bvl_cb00h && !M_NOBVL);
      fl_q_cb01h <= frv_cb00h || fxv_cb00h;
    end
  end

  // R's flops, on the lead: X's data, its selects, and the kill's for
  // X's and R's next reports (R's: the warp D reads).
  logic r_en_cb01h;
  assign r_en_cb01h = xl_q_cb01h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      kfx_q_cb01h <= 1'b0;
      kfr_q_cb01h <= 1'b0;
      xmw_q_cb01h <= 1'b0;
      xms_q_cb01h <= 1'b0;
      fmq_q_cb01h <= '0;
      fwq_q_cb01h <= '0;
      rvx_q_cb01h <= '0;
      lvx_q_cb01h <= '0;
    end else if (r_en_cb01h) begin
      kfx_q_cb01h <= kfx_n_cb01h;
      kfr_q_cb01h <= kfr_n_cb01h;
      xmw_q_cb01h <= xmw_n_cb01h;
      xms_q_cb01h <= xms_n_cb01h;
      fmq_q_cb01h <= fmq_n_cb01h;
      fwq_q_cb01h <= fwq_n_cb01h;
      rvx_q_cb01h <= rvx_n_cb01h;
      lvx_q_cb01h <= lvx_n_cb01h;
    end
  end
  // (No reset: X's data is read only under fx, which a reset clears.)
  always_ff @(posedge syu_core_clk) if (r_en_cb01h) xd_q_cb01h <= xd_n_cb01h;

  // M's flags: on X's lead, or while M holds a report.
  // (fl: fr or fx held a report last cycle, so fx may this cycle.)
  logic mf_en_cb01h;
  assign mf_en_cb01h = fl_q_cb01h || mvb_q_cb01h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      mvb_q_cb01h   <= 1'b0;
      mva_q_cb01h   <= 1'b0;
      mva_k_cb01h   <= 1'b0;
      mla_q_cb01h   <= 1'b0;
      mlsl_q_cb01h  <= '0;
      bhold_q_cb01h <= 1'b0;
      mhit_q_cb01h  <= '0;
      mt_q_cb01h    <= '0;
    end else if (mf_en_cb01h) begin
      mvb_q_cb01h   <= nvb_cb01h;
      mva_q_cb01h   <= nva_cb01h;
      mva_k_cb01h   <= nva_cb01h;
      mla_q_cb01h   <= nla_cb01h;
      mlsl_q_cb01h  <= nsl_cb01h;
      bhold_q_cb01h <= nbh_cb01h;
      mhit_q_cb01h  <= nhit_cb01h;
      mt_q_cb01h    <= nt_cb01h;
    end
  end

  // M's data: on X's lead; a kept report keeps its own (AND-OR, so the
  // keep stays out of the enable).
  logic md_en_cb01h, h_cb00h, x_cb00h;
  assign md_en_cb01h = xl_q_cb01h;
  assign h_cb00h = kp_cb00h;
  assign x_cb00h = !kp_cb00h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      mar_q_cb01h   <= 1'b0;
      mar_k_cb01h   <= 1'b0;
      mex_q_cb01h   <= 1'b0;
      mex_k_cb01h   <= 1'b0;
      min_q_cb01h   <= 1'b0;
      min_k_cb01h   <= 1'b0;
      mkw_q_cb01h   <= 1'b0;
      mkw_k_cb01h   <= 1'b0;
      mkp_q_cb01h   <= 1'b0;
      mkp_k_cb01h   <= 1'b0;
      mkn_q_cb01h   <= 1'b0;
      mkn_k_cb01h   <= 1'b0;
      mkm_q_cb01h   <= 1'b0;
      mkm_k_cb01h   <= 1'b0;
      mka_q_cb01h   <= 1'b0;
      mka_k_cb01h   <= 1'b0;
      mw_q_cb01h    <= '0;
      mw_k_cb01h    <= '0;
      mwf_k_cb01h   <= '0;
      msl_q_cb01h   <= '0;
      msl_k_cb01h   <= '0;
      mid_q_cb01h   <= '0;
      mid_k_cb01h   <= '0;
      mic_k_cb01h   <= '0;
      ment_q_cb01h  <= '0;
      ment_k_cb01h  <= '0;
      mown_q_cb01h  <= 1'b0;
      mown_k_cb01h  <= 1'b0;
      msnz_q_cb01h  <= 1'b0;
      msnz_k_cb01h  <= 1'b0;
      mln_q_cb01h   <= '0;
      mln_k_cb01h   <= '0;
      mcv_q_cb01h   <= '0;
      mnw_q_cb01h   <= '0;
      mrow_q_cb01h  <= '0;
      mga_q_cb01h   <= '0;
      mheld_q_cb01h <= 1'b0;
      mheld_k_cb01h <= 1'b0;
      mpar_q_cb01h  <= 1'b0;
      mpar_k_cb01h  <= 1'b0;
      maxz_q_cb01h  <= 1'b0;
      maxz_k_cb01h  <= 1'b0;
      mis_q_cb01h   <= '0;
      mis_k_cb01h   <= '0;
      mgu_q_cb01h   <= '0;
      mgu_k_cb01h   <= '0;
      mmet_q_cb01h  <= '0;
      mmet_k_cb01h  <= '0;
      max_q_cb01h   <= '0;
      max_k_cb01h   <= '0;
    end else if (md_en_cb01h) begin
      mar_q_cb01h   <= (mar_q_cb01h && h_cb00h)   || (xar_cb00h && x_cb00h);
      mar_k_cb01h   <= (mar_q_cb01h && h_cb00h)   || (xar_cb00h && x_cb00h);
      mex_q_cb01h   <= (mex_q_cb01h && h_cb00h)   || (xex_cb00h && x_cb00h);
      mex_k_cb01h   <= (mex_q_cb01h && h_cb00h)   || (xex_cb00h && x_cb00h);
      min_q_cb01h   <= (min_q_cb01h && h_cb00h)   || (fxkd_cb00h == K_INIT && x_cb00h);
      min_k_cb01h   <= (min_q_cb01h && h_cb00h)   || (fxkd_cb00h == K_INIT && x_cb00h);
      mkw_q_cb01h   <= (mkw_q_cb01h && h_cb00h)   || (xwt_cb00h && x_cb00h);
      mkw_k_cb01h   <= (mkw_q_cb01h && h_cb00h)   || (xwt_cb00h && x_cb00h);
      mkp_q_cb01h   <= (mkp_q_cb01h && h_cb00h)   || (xph_cb00h && x_cb00h);
      mkp_k_cb01h   <= (mkp_q_cb01h && h_cb00h)   || (xph_cb00h && x_cb00h);
      mkn_q_cb01h   <= (mkn_q_cb01h && h_cb00h)   || (fxkd_cb00h == K_NANO && x_cb00h);
      mkn_k_cb01h   <= (mkn_q_cb01h && h_cb00h)   || (fxkd_cb00h == K_NANO && x_cb00h);
      mkm_q_cb01h   <= (mkm_q_cb01h && h_cb00h)   || (fxkd_cb00h == K_MWAIT && x_cb00h);
      mkm_k_cb01h   <= (mkm_q_cb01h && h_cb00h)   || (fxkd_cb00h == K_MWAIT && x_cb00h);
      mka_q_cb01h   <= (mka_q_cb01h && h_cb00h)   || (fxkd_cb00h == K_ARM && x_cb00h);
      mka_k_cb01h   <= (mka_q_cb01h && h_cb00h)   || (fxkd_cb00h == K_ARM && x_cb00h);
      mw_q_cb01h    <= nw_cb01h;
      mw_k_cb01h    <= nw_cb01h;
      mwf_k_cb01h   <= nw_cb01h;
      msl_q_cb01h   <= nsl_cb01h;
      msl_k_cb01h   <= nsl_cb01h;
      mid_q_cb01h   <= (mid_q_cb01h & {IW{h_cb00h}})   | (fxid_cb00h & {IW{x_cb00h}});
      mid_k_cb01h   <= (mid_q_cb01h & {IW{h_cb00h}})   | (fxid_cb00h & {IW{x_cb00h}});
      mic_k_cb01h   <= (mid_q_cb01h & {IW{h_cb00h}})   | (fxid_cb00h & {IW{x_cb00h}});
      ment_q_cb01h  <= (ment_q_cb01h & {EW{h_cb00h}})  | (fxent_cb00h & {EW{x_cb00h}});
      ment_k_cb01h  <= (ment_q_cb01h & {EW{h_cb00h}})  | (fxent_cb00h & {EW{x_cb00h}});
      mown_q_cb01h  <= (mown_q_cb01h && h_cb00h)  || (xown_cb01h && x_cb00h);
      mown_k_cb01h  <= (mown_q_cb01h && h_cb00h)  || (xown_cb01h && x_cb00h);
      msnz_q_cb01h  <= (msnz_q_cb01h && h_cb00h)  || (xsnz_cb01h && x_cb00h);
      msnz_k_cb01h  <= (msnz_q_cb01h && h_cb00h)  || (xsnz_cb01h && x_cb00h);
      mln_q_cb01h   <= (mln_q_cb01h & {LM{h_cb00h}})   | (xln_cb00h & {LM{x_cb00h}});
      mln_k_cb01h   <= (mln_q_cb01h & {LM{h_cb00h}})   | (xln_cb00h & {LM{x_cb00h}});
      mcv_q_cb01h   <= (mcv_q_cb01h & {NI{h_cb00h}})   | (xcv_cb01h & {NI{x_cb00h}});
      mnw_q_cb01h   <= (mnw_q_cb01h & {LM{h_cb00h}})   | (xln_cb00h & ~so_cb01h & {LM{x_cb00h}});
      mrow_q_cb01h  <= (mrow_q_cb01h & {RW{h_cb00h}})  | (xrow_cb01h & {RW{x_cb00h}});
      mga_q_cb01h   <= (mga_q_cb01h & {(NG*GW){h_cb00h}}) | (xga_cb00h & {(NG*GW){x_cb00h}});
      mheld_q_cb01h <= (mheld_q_cb01h && h_cb00h) || (fxhd_cb00h && x_cb00h);
      mheld_k_cb01h <= (mheld_q_cb01h && h_cb00h) || (fxhd_cb00h && x_cb00h);
      mpar_q_cb01h  <= (mpar_q_cb01h && h_cb00h)  || (xpar_cb01h && xwt_cb00h && x_cb00h);
      mpar_k_cb01h  <= (mpar_q_cb01h && h_cb00h)  || (xpar_cb01h && xwt_cb00h && x_cb00h);
      maxz_q_cb01h  <= (maxz_q_cb01h && h_cb00h)  || ((|fxax_cb00h) && x_cb00h);
      maxz_k_cb01h  <= (maxz_q_cb01h && h_cb00h)  || ((|fxax_cb00h) && x_cb00h);
      mis_q_cb01h   <= (mis_q_cb01h & {LM{h_cb00h}})   | (fxis_cb00h & {LM{x_cb00h}});
      mis_k_cb01h   <= (mis_q_cb01h & {LM{h_cb00h}})   | (fxis_cb00h & {LM{x_cb00h}});
      mgu_q_cb01h   <= (mgu_q_cb01h & {LM{h_cb00h}})   | (fxgu_cb00h & {LM{x_cb00h}});
      mgu_k_cb01h   <= (mgu_q_cb01h & {LM{h_cb00h}})   | (fxgu_cb00h & {LM{x_cb00h}});
      mmet_q_cb01h  <= (mmet_q_cb01h & {LM{h_cb00h}})  | (xmet_cb01h & {LM{x_cb00h && (xwt_cb00h || xph_cb00h)}});
      mmet_k_cb01h  <= (mmet_q_cb01h & {LM{h_cb00h}})  | (xmet_cb01h & {LM{x_cb00h && (xwt_cb00h || xph_cb00h)}});
      max_q_cb01h   <= (max_q_cb01h & {LM{h_cb00h}})   | (fxax_cb00h & {LM{x_cb00h}});
      max_k_cb01h   <= (max_q_cb01h & {LM{h_cb00h}})   | (fxax_cb00h & {LM{x_cb00h}});
    end
  end

  // The pending count (P9): on M valid, or while it holds one.
  logic pd_en_cb01h;
  assign pd_en_cb01h = (mva_q_cb01h && mar_q_cb01h) || pv_q_cb01h;   // an arrive at M, or one held
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      pv_q_cb01h <= 1'b0;
      pv_k_cb01h <= 1'b0;
    end else if (pd_en_cb01h) begin
      pv_q_cb01h <= pv_n_cb01h;
      pv_k_cb01h <= pv_n_cb01h;
    end
  end
  // Its entry and count: data, read only under pv (no reset).
  always_ff @(posedge syu_core_clk)
    if (pd_en_cb01h) begin
      pe_q_cb01h <= ment_q_cb01h;
      pnl_q_cb01h <= pnl_n_cb01h;
      pnh_q_cb01h <= pnh_n_cb01h;
    end

  // W: the write M made last cycle, which the arrays take; W2: W's last
  // (the write a read presented with it missed).
  logic wv_en_cb01h, wd_en_cb01h, w2v_en_cb01h, w2d_en_cb01h;
  assign wv_en_cb01h  = we_cb01h || wv_q_cb01h;
  assign wd_en_cb01h  = mva_q_cb01h && mar_q_cb01h;   // a superset of we (CG-5: pipe's flops)
  assign w2v_en_cb01h = wv_q_cb01h || w2v_q_cb01h;
  assign w2d_en_cb01h = wv_q_cb01h;
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) wv_q_cb01h <= 1'b0;
    else if (wv_en_cb01h) wv_q_cb01h <= we_cb01h;
  end
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) w2v_q_cb01h <= 1'b0;
    else if (w2v_en_cb01h) w2v_q_cb01h <= wv_q_cb01h;
  end
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      wrow_q_cb01h <= '0;
      warr_q_cb01h <= 1'b0;
      wdat_q_cb01h <= '0;
    end else if (wd_en_cb01h) begin
      wrow_q_cb01h <= mw_q_cb01h;
      warr_q_cb01h <= mid_q_cb01h[IW-1];
      wdat_q_cb01h <= wd_cb01h;
    end
  end
  always_ff @(posedge syu_core_clk) begin
    if (rst_r01h) begin
      w2row_q_cb01h <= '0;
      w2arr_q_cb01h <= 1'b0;
      w2dat_q_cb01h <= '0;
    end else if (w2d_en_cb01h) begin
      w2row_q_cb01h <= wrow_q_cb01h;
      w2arr_q_cb01h <= warr_q_cb01h;
      w2dat_q_cb01h <= wdat_q_cb01h;
    end
  end

  // ---- The outputs ----
  assign mv_o_cb01h     = mva_k_cb01h;
  assign mar_o_cb01h    = mar_k_cb01h;
  assign mex_o_cb01h    = mex_k_cb01h;
  assign min_o_cb01h    = min_k_cb01h;
  assign mw_o_cb01h     = mw_k_cb01h;
  assign mwf_o_cb01h    = mwf_k_cb01h;
  assign msl_o_cb01h    = msl_k_cb01h;
  assign mid_o_cb01h    = mid_k_cb01h;
  assign mic_o_cb01h    = mic_k_cb01h;
  assign ment_o_cb01h   = ment_k_cb01h;
  assign mown_o_cb01h   = mown_k_cb01h;
  assign msnz_o_cb01h   = msnz_k_cb01h;
  assign mln_o_cb01h    = mln_k_cb01h;
  assign mcv_o_cb01h    = mcv_q_cb01h;
  assign pv_o_cb01h     = pv_k_cb01h;
  assign pe_o_cb01h     = pe_q_cb01h;
  assign pnl_o_cb01h    = pnl_q_cb01h;
  assign pnh_o_cb01h    = pnh_q_cb01h;
  assign mhit_o_cb01h   = mhit_q_cb01h;
  assign mkw_o_cb01h    = mkw_k_cb01h;
  assign mkp_o_cb01h    = mkp_k_cb01h;
  assign mkn_o_cb01h    = mkn_k_cb01h;
  assign mkm_o_cb01h    = mkm_k_cb01h;
  assign mka_o_cb01h    = mka_k_cb01h;
  assign mheld_o_cb01h  = mheld_k_cb01h;
  assign mpar_o_cb01h   = mpar_k_cb01h;
  assign maxz_o_cb01h   = maxz_k_cb01h;
  assign missue_o_cb01h = mis_k_cb01h;
  assign mguard_o_cb01h = mgu_k_cb01h;
  assign mmet_o_cb01h   = mmet_k_cb01h;
  assign maux_o_cb01h   = max_k_cb01h;
  assign mt_o_cb01h     = mt_q_cb01h;
  assign bhold_o_cb01h  = bhold_q_cb01h;
  assign mla_o_cb01h    = mla_q_cb01h;
  assign mlsl_o_cb01h   = mlsl_q_cb01h;

  // ---- Assertions ----
  `CCV_ASSERT_KNOWN(syu_bar_pipe_xhold_known, xhold_cb00h)
  `CCV_ASSERT(syu_bar_pipe_xhra, xhra_cb00h == xhold_cb00h)
  `CCV_ASSERT_KNOWN(syu_bar_pipe_fxv_known, fxv_cb00h)
  // cnt keeps M only with a report in it.
  `CCV_ASSERT(syu_bar_pipe_hold, !xhold_cb00h || mva_q_cb01h)
  // While M is kept, fx holds too: X never moves into a kept M.
  `CCV_ASSERT(syu_bar_pipe_xh, !(xhold_cb00h && fxa_cb01h) || mvb_q_cb01h)
  // X's hold behind M's count-rule write (P10) is behind an arrive.
  `CCV_ASSERT(syu_bar_pipe_mcw, !mcwa_cb00h || (mva_q_cb01h && mar_q_cb01h))
  // inm (X's context is of M's slot) is the slot copy's (P10: RTL only).
  `CCV_ASSERT(syu_bar_pipe_inm, !(fxa_cb01h && mva_q_cb01h && smk_cb00h[NW*fxsl_cb00h + fxw_cb00h]) ||
                                (inm_cb01h == smk_cb00h[NW*msl_q_cb01h + fxw_cb00h]))
  // R's flops for X: X's warp and slot are M's.
  `CCV_ASSERT(syu_bar_pipe_xmw, !fxa_cb01h || (xmw_q_cb01h == (mw_q_cb01h == fxw_cb00h) &&
                                               xms_q_cb01h == (msl_q_cb01h == fxsl_cb00h)))
  // A report's lanes are live (the count rule's final writes fewer than
  // its lanes, so it never covers its context: row's mown for a phase).
  `CCV_ASSERT(syu_bar_pipe_lanes, !(tx_cb01h && xar_cb00h) || (xln_cb00h & ~lvn_cb01h) == '0)
  // The two copies of M agree.
  `CCV_ASSERT(syu_bar_pipe_copy, mva_k_cb01h == mva_q_cb01h && mw_k_cb01h == mw_q_cb01h && mwf_k_cb01h == mw_q_cb01h &&
                                 mid_k_cb01h == mid_q_cb01h && mic_k_cb01h == mid_q_cb01h && mln_k_cb01h == mln_q_cb01h &&
                                 pv_k_cb01h == pv_q_cb01h)
  // M after the kill is M as the cycle starts, or empty.
  `CCV_ASSERT(syu_bar_pipe_mva, !mva_q_cb01h || mvb_q_cb01h)
endmodule
`undef CCV_CLK
`undef CCV_RST
