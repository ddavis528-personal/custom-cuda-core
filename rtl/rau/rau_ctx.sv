//===-- rau_ctx.sv - RAU's contexts, tier 1, demotion and migration -------===//
//
// Spec: docs/design-snapshots/rau-spec.md (live: CCV per-block architecture
//       specs, RAU tab): RTL partition (Phase 2), rau_ctx's row (module row
//       3; WA-33; RAU tab revs 158-174) and its port budgets; WA's rulings on
//       WI-61 (WA rev 124), WI-62 (rev 125: X2, the per-row enable, the ready
//       matrix), WI-64 (rev 128: cwic held).
// Model: sim/rau/rau_core.cpp, Core::decide() (decideDemote, decideFallback,
//       decideAlloc, decideSlot, decideMig), the takes (takeStatus,
//       takeDrained, takeMigDone, takeReady), admit()'s contexts, startKill()
//       and endKillFree(), flushJoins(), fallbackCount().
//
// What it holds: the 32 warp contexts (state, tier-1 slot, CTA slot,
// warp_in_cta, place, the ready bits, restored, provisional, MIU's owed
// ready, the pends: free, activate, bind, dir0; the exit age), the ready
// order (a ready bit and an age row per context), the tier-1 map (valid,
// context, rank, ranked), the per-CTA-slot table (grid, barrier base and
// count, cfg_pend, cfg_sent, syu_free_pend, retiring, the last exit's age, a
// copy of the slots' age matrix), the place map with its kept free count,
// the reserved and migrating counts, unexited, the registered trigger, the
// fallback and 10 counters (ocnt 0, 7-15). It owns ooe_alloc, ooe_demote,
// syu_alloc, miu_cta, fet_launch and the migration trio.
//
// Write-behind (WI, 2026-12-10). A context row's enable must be a shallow
// decode of this module's own flops (CG-2, CG-5) and exact (CG-3), and the
// cycle's decisions are deep, so the state is the row flops plus one cycle
// of registered events: the sends (their pick registers, which the payloads
// read too), the takes, the kill's start and end, and the admission. The
// view V(t) = apply(rows, events) is the model's M(t); the cycle's decisions
// read V and register their events, and each row (tier-1 map, slot, count)
// loads its V when an event names it. apply() is the model's next-state in
// its order: the sends' effects, the takes, the kill's start, its end, the
// admission, the joins (lowest context first).
//
// Timing, in the model's cycles: a send at t is its valid flop in t + 1 and
// its payload flop in t + 2, the payload loaded from the send's event
// register and the tables, which hold.
// - The admission (X2): adm_v is captured here (admc); in admc's cycle the
//   contexts' CTA slot and warp_in_cta and the slot's grid, barriers and age
//   row are written, and its event is registered; the contexts, the slot's
//   row and unexited are in V a cycle later, as the model's capture at the
//   end of admc's cycle. rau_admit's payload is held from adm_v through that
//   cycle (no adm_v in the two cycles after one). miu_cta and its syu_alloc
//   go in adm_v's cycle when they can.
// - The kill's mask is captured from kmask_c in the cycle after kv (kvq),
//   and held by rau_kill through kend; the kill's end is applied at the end
//   of kend's cycle, which counts as a kill (WI-61 Q3 (b)).
// - fallbackCount reads the ready order, tier 1 and the kill at the cycle's
//   start (the model's alignment, WI-65).
//
// Reset: rst_n flopped twice, the second stage a kept copy per group (RST-2).
//
// The reference is sim/rau/rau_core.cpp; test/rau/ctx_tb.cpp holds this
// module to a value model of it.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK rau_core_clk
`define CCV_RST rst_r02h
`ifdef VERILATOR
`define RAU_CTX_CHK
`elsif RAU_CTX_FV
`define RAU_CTX_CHK
`endif
module rau_ctx #(
  parameter int CR_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH,
  parameter     CR_AVAIL = "REG",
  // The model's knobs (WI-61 Q4)
  parameter int DEMOTE   = 0,          // 0 occmo3 or mlc, 1 fallback, 2 off
  parameter bit EVICT    = 1'b0,       // CCV_RAU_RULE=evict: no occmo3
  parameter bit SWAP     = 1'b0,       // CCV_RAU_MODE=swap
  parameter bit RESTORE  = 1'b1,
  parameter bit PROV     = 1'b0,       // CCV_RAU_READY=0
  parameter int MIG_MAX  = ccv_params_pkg::CCV_RAU_MIG_MAX,
  parameter bit CONC     = 1'b1,
  parameter int SLOT_ORD = 2,          // 0 launch, 1 restore, 2 age (the model's default)
  parameter int PLACES   = ccv_params_pkg::CCV_PCA_PLACES,
  parameter bit FALLBACK = 1'b1,
  parameter int FB_LIVE  = 0,          // assertion fb_live's bound in cycles (0: unchecked)
  localparam int NW  = ccv_params_pkg::CCV_WARP_CONTEXTS,          // 32
  localparam int NT  = ccv_params_pkg::CCV_TIER1_WARPS,            // 4
  localparam int NS  = ccv_prov_pkg::CCV_P_MAX_CTA,                // 8
  localparam int NG  = ccv_prov_pkg::CCV_P_GRID_ENTRIES,           // 8
  localparam int NP  = ccv_params_pkg::CCV_PCA_PLACES,             // 31
  localparam int WW  = $clog2(NW),                                 // 5
  localparam int WT1 = $clog2(NT),                                 // 2
  localparam int WSL = $clog2(NS),                                 // 3
  localparam int WGE = $clog2(NG),                                 // 3
  localparam int WPL = ccv_params_pkg::CCV_W_PCA_PLACE,            // 5
  localparam int WCT = ccv_params_pkg::CCV_W_CTAID,                // 32
  localparam int WRC = ccv_params_pkg::CCV_W_RETIRED_CNT,          // 8
  localparam int WMO = ccv_prov_pkg::CCV_P_W_RAU_MO,               // 2
  localparam int MOT = ccv_prov_pkg::CCV_P_RAU_MO_THRESH,          // 3
  localparam int WDT = ccv_prov_pkg::CCV_W_DEMOTION_THRESHOLD,     // 16
  localparam int WAS = ccv_params_pkg::CCV_W_ASID,                 // 8
  localparam int WSA = ccv_params_pkg::CCV_W_SPM_ADDR,             // 17
  localparam int WTH = 11,                                         // T
  localparam int WGB = 10,                                         // SPM base, granules
  localparam int WGR = 11,                                         // SPM limit, granules
  localparam int WBB = 6,                                          // barrier base
  localparam int WBC = 5,                                          // barrier count
  localparam int WWP = 6,                                          // warps per CTA
  localparam int DRR = ccv_params_pkg::CCV_LAT_HOP + ccv_params_pkg::CCV_LAT_DRAIN_SLACK,   // kDrainRead, 3
  localparam int NCN = 10
) (
  input  logic                 rau_core_clk,
  input  logic                 rst_n,
  // ccv_ooe_rau_status
  input  logic                 stv_ca00h,
  input  logic [WW-1:0]        stw_ca01h,
  input  logic                 ft_ca01h,
  input  logic                 stl_ca01h,      // stalled
  input  logic                 mlc_ca01h,      // mlc_miss_seen
  input  logic [WRC-1:0]       ret_ca01h,      // retired_since_restore
  input  logic                 ex_ca01h,       // exited
  input  logic [WMO-1:0]       mo_ca01h,       // memops_out
  input  logic                 wt_ca01h,       // waiting (PF-63/64)
  // ccv_ooe_rau_drained
  input  logic                 drv_ca00h,
  input  logic [WW-1:0]        drw_ca01h,
  input  logic                 dref_ca01h,     // refused
  // ccv_pca_rau_mig_done
  input  logic                 mdv_ca00h,
  input  logic [WW-1:0]        mdw_ca01h,
  input  logic                 mdd_ca01h,      // direction
  input  logic                 ue_ca01h,
  // ccv_syu_rau_ready, ccv_miu_rau_ready
  input  logic                 syv_ca00h,
  input  logic [WW-1:0]        syw_ca01h,
  input  logic                 mrv_ca00h,
  input  logic [WW-1:0]        mrw_ca01h,
  // ccv_cru_rau_twake, ccv_dcu_rau_mwake (PF-63/64)
  input  logic                 twv_ca00h,
  input  logic [WW-1:0]        tww_ca00h,      // a broadcast: the id with its valid
  input  logic                 mwv_ca00h,
  input  logic [WW-1:0]        mww_ca00h,
  // the owned channels' credits
  input  logic                 aocr_ca01h,     // ooe_alloc
  input  logic                 dmcr_ca01h,     // ooe_demote
  input  logic                 sycr_ca01h,     // syu_alloc
  input  logic                 mccr_ca01h,     // miu_cta
  input  logic                 flcr_ca01h,     // fet_launch
  input  logic                 rmcr_ca01h,     // rcu_mig
  input  logic                 fmcr_ca01h,     // fet_mig
  input  logic                 pmcr_ca01h,     // pca_mig
  // rau_admit
  input  logic                 adm_v_ca01h,
  input  logic [WSL-1:0]       adm_s_ca01h,
  input  logic [NW-1:0]        adm_m_ca01h,
  input  logic [NW*5-1:0]      adm_wk_ca01h,   // rau_admit: each admitted context's warp_in_cta
  input  logic [WGE-1:0]       adm_g_ca01h,
  input  logic [WGB-1:0]       adm_sb_ca01h,
  input  logic [WGR-1:0]       adm_sl_ca01h,
  input  logic [WBB-1:0]       adm_bb_ca01h,
  input  logic [WBC-1:0]       adm_bc_ca01h,
  input  logic [WWP-1:0]       adm_w_ca01h,
  input  logic [NS*NS-1:0]     syg_ca01h,      // younger[s][u]: slot u is younger than s
  input  logic [NS*WCT-1:0]    sct_ca01h,      // each slot's ctaid (0 / 20; WA re:WI-61 Q5)
  // rau_intake
  input  logic [WDT-1:0]       dt_ca01h,       // demotion_threshold
  input  logic [WRC-1:0]       pt_ca01h,       // progress_threshold (P)
  input  logic [WAS-1:0]       asid_ca01h,
  input  logic [NG*WTH-1:0]    gth_ca01h,
  input  logic [63:0]          fpc_ca01h,
  input  logic [47:0]          fclo_ca01h,
  input  logic [47:0]          fchi_ca01h,
  input  logic [63:0]          mlb_ca01h,
  input  logic [63:0]          mcb_ca01h,
  input  logic [63:0]          mcl_ca01h,
  input  logic [47:0]          mlo_ca01h,
  // rau_kill
  input  logic                 kv_ca01h,
  input  logic [2:0]           kkind_ca01h,
  input  logic [NG:0]          kph_ca01h,
  input  logic                 kwait_ca01h,
  input  logic [1:0]           krk_ca01h,      // the waiting kill's kind: 0 host, 1 fault, 2 machine check
  input  logic                 kend_ca01h,
  input  logic                 dead_ca01h,
  input  logic                 kpf_ca01h,
  input  logic [NW-1:0]        kmask_c_ca01h,
  input  logic [1:0]           bu_ca01h,       // CSR BRINGUP (0x34): demote off, restore off (WA re:WI-61 Q4)
  input  logic                 cclr_v_ca01h,
  input  logic [3:0]           cclr_i_ca01h,
  // ccv_rau_ooe_alloc
  output logic                 aov_ca02h,
  output logic [1:0]           aop_ca03h,
  output logic [WW-1:0]        aow_ca03h,
  output logic [WT1-1:0]       aot_ca03h,
  output logic [WCT-1:0]       aoct_ca03h,
  output logic [4:0]           aowic_ca03h,
  output logic [WBC-1:0]       aobc_ca03h,
  output logic [WSL-1:0]       aos_ca03h,
  // ccv_rau_ooe_demote
  output logic                 dmv_ca02h,
  output logic [WW-1:0]        dmw_ca03h,
  // ccv_rau_syu_alloc
  output logic                 syav_ca02h,
  output logic [1:0]           syop_ca03h,
  output logic [WSL-1:0]       sys_ca03h,
  output logic [WBB-1:0]       sybb_ca03h,
  output logic [WBC-1:0]       sybc_ca03h,
  output logic [NW-1:0]        sym_ca03h,
  output logic [WW-1:0]        syw_ca03h,
  output logic [4:0]           syll_ca03h,
  // ccv_rau_miu_cta
  output logic                 mcv_ca02h,
  output logic [WSL-1:0]       mcs_ca03h,
  output logic [WSA-1:0]       mcsb_ca03h,
  output logic [WSA-1:0]       mcsl_ca03h,
  output logic [63:0]          mclb_ca03h,
  output logic [63:0]          mccb_ca03h,
  output logic [63:0]          mccl_ca03h,
  output logic [47:0]          mclo_ca03h,
  // ccv_rau_fet_launch
  output logic                 flv_ca02h,
  output logic [WW-1:0]        flw_ca03h,
  output logic [WT1-1:0]       flt_ca03h,
  output logic [63:0]          flpc_ca03h,
  output logic [95:0]          flcb_ca03h,     // {code_hi, code_lo}
  output logic [WAS-1:0]       flas_ca03h,
  output logic [WSL-1:0]       fls_ca03h,
  output logic [NW-1:0]        flm_ca03h,
  // ccv_rau_rcu_mig, ccv_rau_fet_mig, ccv_rau_pca_mig
  output logic                 rmv_ca02h,
  output logic [WW-1:0]        rmw_ca03h,
  output logic                 rmd_ca03h,
  output logic                 fmv_ca02h,
  output logic [WW-1:0]        fmw_ca03h,
  output logic [WT1-1:0]       fmt_ca03h,
  output logic                 fmd_ca03h,
  output logic [WAS-1:0]       fmas_ca03h,     // fet_mig's asid (direction 1; 0 on direction 0)
  output logic [63:0]          fmcb_ca03h,     // fet_mig's code_bounds VPNs {hi[47:16], lo[47:16]} (direction 1)
  output logic                 pmv_ca02h,
  output logic [WW-1:0]        pmw_ca03h,
  output logic                 pmd_ca03h,
  output logic [WPL-1:0]       pmp_ca03h,
  // to rau_admit
  output logic [NW-1:0]        dclr_ca02h,     // rau_dcu_clr (PF-63/64)
  output logic [NW-1:0]        cfree_ca02h,
  output logic                 sfv_ca02h,
  output logic [WSL-1:0]       sfs_ca02h,
  output logic                 rf_ca02h,
  output logic                 apend_ca02h,
  output logic [NS-1:0]        sret_ca02h,
  output logic [NS-1:0]        crd_ca02h,
  output logic [NS-1:0]        crl_ca02h,      // crd's lead: crd may rise at this cycle's end
  // to rau_intake
  output logic [NG-1:0]        fsel_ca02h,
  // to rau_kill
  output logic [NW-1:0]        clive_ca02h,
  // ---- channel ends (WA re:WI-108; WI-106 (i), (6)) ----
  input  logic                 sibi_ca01h,     // rau_intake's level I (a grid live, or a beat or event pending)
  output logic                 wk_ao_ca02h,    // ccv_rau_ooe_alloc's wake (I)
  output logic                 wk_mc_ca02h,    // ccv_rau_miu_cta's wake (I)
  output logic                 wk_sy_ca02h,    // ccv_rau_syu_alloc's wake (I)
  output logic                 wk_fl_ca02h,    // ccv_rau_fet_launch's wake (I)
  output logic                 wk_dm_ca02h,    // ccv_rau_ooe_demote's wake (C)
  output logic                 wk_rm_ca02h,    // ccv_rau_rcu_mig's wake (C)
  output logic                 wk_fm_ca02h,    // ccv_rau_fet_mig's wake (C)
  output logic                 wk_pm_ca02h,    // ccv_rau_pca_mig's wake (C)
  output logic                 cqb_ca02h,      // to rau_kill: C, or a channel's credits not home (WA rev 244)
  output logic                 cr_st_ca01h,    // ccv_ooe_rau_status's credit, at landing
  output logic                 cr_dr_ca01h,    // ccv_ooe_rau_drained's credit
  output logic                 cr_md_ca01h,    // ccv_pca_rau_mig_done's credit
  output logic                 cr_sy_ca01h,    // ccv_syu_rau_ready's credit
  output logic                 cr_mr_ca01h,    // ccv_miu_rau_ready's credit
  output logic                 sl_st_ca01h,    // the same five channels' stalls: constant 0
  output logic                 sl_dr_ca01h,
  output logic                 sl_md_ca01h,
  output logic                 sl_sy_ca01h,
  output logic                 sl_mr_ca01h,
  output logic [NW*WSL-1:0]    cslot_ca02h,
  output logic [NW*5-1:0]      cwic_ca02h,
  output logic [NS*WGE-1:0]    sgrid_ca02h,
  output logic [WW-1:0]        fw_ca02h,
  output logic [NCN*32-1:0]    ocnt_ca02h
);
  logic           bfnd_ca02h;   // a control: the bind takes its place though the binder is in the kill

  localparam logic [2:0] SF = 3'd0, SQ = 3'd1, SA = 3'd2, SD = 3'd3, SDX = 3'd4,
                         SPK = 3'd5, SPD = 3'd6, SR = 3'd7;
  localparam logic [NP-1:0] PL_INIT = NP'((64'd1 << PLACES) - 64'd1);

  // ---- Helpers ---------------------------------------------------------------
  // The lowest set bit of x, one-hot, by a prefix OR (log depth).
  function automatic logic [31:0] low32(input logic [31:0] x);
    logic [31:0] p;
    p = x;
    p = p | (p << 1);
    p = p | (p << 2);
    p = p | (p << 4);
    p = p | (p << 8);
    p = p | (p << 16);
    low32 = x & ~(p << 1);
  endfunction
  // The bits strictly below each position, ORed (exclusive prefix OR).
  function automatic logic [31:0] below32(input logic [31:0] x);
    logic [31:0] p;
    p = x;
    p = p | (p << 1);
    p = p | (p << 2);
    p = p | (p << 4);
    p = p | (p << 8);
    p = p | (p << 16);
    below32 = p << 1;
  endfunction
  // A one-hot's index, by an OR per index bit.
  function automatic logic [4:0] enc32(input logic [31:0] oh);
    logic [4:0] e;
    for (int k = 0; k < 5; k++) begin
      e[k] = 1'b0;
      for (int i = 0; i < 32; i++) if (((i >> k) & 1) != 0) e[k] = e[k] | oh[i];
    end
    enc32 = e;
  endfunction
  function automatic logic [5:0] pc32(input logic [31:0] v);
    logic [5:0] n;
    logic [1:0] a [16]; logic [2:0] b [8]; logic [3:0] d [4]; logic [4:0] e [2];
    for (int i = 0; i < 16; i++) a[i] = 2'(v[2*i]) + 2'(v[2*i+1]);
    for (int i = 0; i < 8; i++)  b[i] = 3'(a[2*i]) + 3'(a[2*i+1]);
    for (int i = 0; i < 4; i++)  d[i] = 4'(b[2*i]) + 4'(b[2*i+1]);
    for (int i = 0; i < 2; i++)  e[i] = 5'(d[2*i]) + 5'(d[2*i+1]);
    n = 6'(e[0]) + 6'(e[1]);
    pc32 = n;
  endfunction
  function automatic logic [3:0] pc8(input logic [7:0] v);
    logic [1:0] a [4]; logic [2:0] b [2];
    for (int i = 0; i < 4; i++) a[i] = 2'(v[2*i]) + 2'(v[2*i+1]);
    for (int i = 0; i < 2; i++) b[i] = 3'(a[2*i]) + 3'(a[2*i+1]);
    pc8 = 4'(b[0]) + 4'(b[1]);
  endfunction
  function automatic logic [31:0] pr16(input logic [31:0] v);
    for (int i = 0; i < 16; i++) pr16[2*i +: 2] = 2'(v[2*i]) + 2'(v[2*i+1]);
  endfunction
  function automatic logic [5:0] add16x2(input logic [31:0] g);
    logic [2:0] a [8]; logic [3:0] b [4]; logic [4:0] c [2];
    for (int i = 0; i < 8; i++) a[i] = 3'(g[4*i +: 2]) + 3'(g[4*i+2 +: 2]);
    for (int i = 0; i < 4; i++) b[i] = 4'(a[2*i]) + 4'(a[2*i+1]);
    for (int i = 0; i < 2; i++) c[i] = 5'(b[2*i]) + 5'(b[2*i+1]);
    add16x2 = 6'(c[0]) + 6'(c[1]);
  endfunction
  function automatic logic [5:0] add4x4(input logic [15:0] g);
    add4x4 = (6'(g[3:0]) + 6'(g[7:4])) + (6'(g[11:8]) + 6'(g[15:12]));
  endfunction
  function automatic logic [1:0] sat1(input logic [1:0] a);   // +1, saturating at DRR
    sat1 = (a == 2'(DRR)) ? a : a + 2'd1;
  endfunction

  // ---- Reset (RST-1, RST-2) ------------------------------------------------
  logic rst_cr01h_n;
  (* keep *) logic rsts_cr02h_n;   // state
  (* keep *) logic rsto_cr02h_n;   // outputs, credits, counters
  always_ff @(posedge rau_core_clk) begin
    rst_cr01h_n  <= rst_n;
    rsts_cr02h_n <= rst_cr01h_n;
    rsto_cr02h_n <= rst_cr01h_n;
  end
  logic rst_r02h;
  assign rst_r02h = !rsts_cr02h_n;
  logic o_rst_r02h;
  assign o_rst_r02h = !rsto_cr02h_n;

  // ---- Lead captures (1 flop each, ungated; WA-33) -----------------------
  // stc .. mrc: the takes' leads; admc: adm_v (X2); kvq: kv; kq: a kill in
  // progress (kv or kwait), which leads kend.
  logic stc_ca01h, drc_ca01h, mdc_ca01h, syc_ca01h, mrc_ca01h, twc_ca01h, mwc_ca01h;
  // twake's and mwake's ids: broadcasts, the id in its valid's cycle, so it
  // lands in a flop of its own beside the valid's capture. Written every
  // cycle (an input valid may not enable it, CG-5): counted in the allowance.
  logic [WW-1:0] tww_ca01h, mww_ca01h;
  // (the mutant's hold is a mux on the D, so the register keeps one form)
  logic [WW-1:0] twwd_ca00h, mwwd_ca00h;
`ifdef CCV_MUT_WAKE_ID_LATE   // run-rtl.sh's mutant: the id not taken with its valid (the wire's id of another cycle)
  assign twwd_ca00h = twv_ca00h ? tww_ca01h : tww_ca00h;
  assign mwwd_ca00h = mwv_ca00h ? mww_ca01h : mww_ca00h;
`else
  assign twwd_ca00h = tww_ca00h;
  assign mwwd_ca00h = mww_ca00h;
`endif
  always_ff @(posedge rau_core_clk) begin
    tww_ca01h <= twwd_ca00h;
    mww_ca01h <= mwwd_ca00h;
  end
  logic admc_q_ca02h, kvq_q_ca02h, ccc_q_ca02h;
  // each counter's index in rau_kill's snapshot, 4 bits apiece, the first lowest
  localparam logic [NCN*4-1:0] CIDX = {4'd15, 4'd14, 4'd13, 4'd12, 4'd11, 4'd10, 4'd9, 4'd8, 4'd7, 4'd0};
  logic [NCN-1:0] cco_q_ca02h;   // step 159: the clear's counter, one-hot
  logic [NCN-1:0] ccod_ca01h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      stc_ca01h    <= 1'b0;
      drc_ca01h    <= 1'b0;
      mdc_ca01h    <= 1'b0;
      syc_ca01h    <= 1'b0;
      mrc_ca01h    <= 1'b0;
      twc_ca01h    <= 1'b0;
      mwc_ca01h    <= 1'b0;
      admc_q_ca02h <= 1'b0;
      kvq_q_ca02h  <= 1'b0;
      ccc_q_ca02h  <= 1'b0;
    end else begin
      stc_ca01h    <= stv_ca00h;
      drc_ca01h    <= drv_ca00h;
      mdc_ca01h    <= mdv_ca00h;
      syc_ca01h    <= syv_ca00h;
      mrc_ca01h    <= mrv_ca00h;
`ifdef CCV_MUT_WAKE_OR_DROP   // run-rtl.sh's mutant (control wake-or-drop): CRU's wake not ORed
      twc_ca01h    <= 1'b0;
`else
      twc_ca01h    <= twv_ca00h;
`endif
      mwc_ca01h    <= mwv_ca00h;
      admc_q_ca02h <= adm_v_ca01h;
      kvq_q_ca02h  <= kv_ca01h;
      ccc_q_ca02h  <= cclr_v_ca01h;
    end
  end
  logic cci_en_ca01h;   // TODO(CG-5): an input; read only with ccc
  assign cci_en_ca01h = cclr_v_ca01h;
  always_comb for (int i = 0; i < NCN; i++) ccod_ca01h[i] = cclr_i_ca01h == CIDX[i * 4 +: 4];
  always_ff @(posedge rau_core_clk) begin
    if (cci_en_ca01h) cco_q_ca02h <= ccod_ca01h;
  end

  // ---- State: the rows (each holds V of the cycle before) --------------------
  (* fsm_encoding = "none" *) logic [2:0] cst_q_ca02h [NW];   // 3 bits a row: no FSM recode (re:WI-65 G6)
  logic [WT1-1:0]  ct1_q_ca02h  [NW];
  logic [WPL-1:0]  cpl_q_ca02h  [NW];
  (* keep *) logic [WSL-1:0]  ccta_q_ca02h [NW];
  (* keep *) logic [WSL-1:0]  ccto_q_ca02h [NW];   // cslot's copy (NGD-7)
       // written at admc (X2)
  logic [4:0]      cwic_q_ca02h [NW];      // written at admc (X2)
  logic [1:0]      cxa_q_ca02h  [NW];      // the exit age a cycle on (see apply)
  logic [NW-1:0]   crm_q_ca02h, crs_q_ca02h, crst_q_ca02h, cprv_q_ca02h, cow_q_ca02h;
  logic [NW-1:0]   cfp_q_ca02h, cap_q_ca02h, cbp_q_ca02h, cd0_q_ca02h;
  logic [NW-1:0]   rdy_q_ca02h;
  logic [NW-1:0]   ordm_q_ca02h [NW];     // ordm[c][j]: j is ahead of c in the free-slot order
  logic [NT-1:0]   t1v_q_ca02h, t1k_q_ca02h;
  logic [WW-1:0]   t1c_q_ca02h  [NT];
  logic [NW-1:0]   t1h_q_ca02h  [NT];
  logic [NW-1:0]   t1h_v_ca02h  [NT];
  logic [WT1-1:0]  t1r_q_ca02h  [NT];
  logic [NT-1:0]   t1o_q_ca02h  [NT];   // t1o[u][v]: v ranks ahead of u
  logic [NT-1:0]   t1o_v_ca02h  [NT];
  logic [NT-1:0]   t1n_ca02h;
  logic [WGE-1:0]  sgr_q_ca02h  [NS];      // written at admc
  logic [WBB-1:0]  sbb_q_ca02h  [NS];
  logic [WBC-1:0]  sbc_q_ca02h  [NS];
  logic [NS-1:0]   sya_q_ca02h  [NS];      // rau_admit's syg, captured at each admission
  (* keep *) logic [1:0] sag_q_ca02h  [NS];   // the last exit's age a cycle on
  (* keep *) logic [1:0] sago_q_ca02h [NS];   // sag_q's copy for crl alone (NGD-7)
  logic [NS-1:0]   scp_q_ca02h, scs_q_ca02h, ssf_q_ca02h, srt_q_ca02h;
  logic [NP-1:0]   pf_q_ca02h;
  logic [WPL-1:0]  pfc_q_ca02h, prs_q_ca02h;
  logic [2:0]      mig_q_ca02h;
  logic [WW:0]     unx_q_ca02h;
  // held directly (M(t) in t)
  logic            tgv_q_ca02h, tgl_q_ca02h;
  logic            tgwk_q_ca02h;   // a wake that landed with the trigger's take
  logic [NW-1:0]   tgo_q_ca02h;   // 1 << tgw_q, loaded with it
  logic            tk4_q_ca02h, tpk_q_ca02h;     // the trigger's kind decoded at its take: WAIT (kind 4); P applies (kind 0 or 4)
  logic [WW-1:0]   tgw_q_ca02h;
  logic [WGE-1:0]  cgr_q_ca02h [NW];      // option D: each context's grid, at its admission
  logic [WRC-1:0]  tgr_q_ca02h;
  logic [WMO-1:0]  tgm_q_ca02h;
  logic [WDT-1:0]  fbc_q_ca02h;
  logic            fbge_q_ca02h;          // option D: fbc >= dt, as a flag
  logic            fbf_q_ca02h, fbwv_q_ca02h, fbr_q_ca02h;
  logic [NW-1:0]   fbwh_q_ca02h;   // the batch waiter, one-hot
  logic [WW-1:0]   fbrw_q_ca02h;
  logic [WT1-1:0]  fbrt_q_ca02h;
  logic [NT-1:0]   fbgs_q_ca02h;   // step 172: the reservation's gap cycle, the victim's slot one-hot
  logic            fbrc_q_ca02h;   // step 173: the reserved waiter took its slot, a cycle ago
  logic [3:0]      dcfq_q_ca02h;   // step 173: the fallback's decline cause (credit, place, cap, kill), registered
  logic            fbg_ca02h;
  assign fbg_ca02h = |fbgs_q_ca02h;
  logic [WT1-1:0]  fbgu_ca02h;     // fbgs_q encoded
  always_comb begin
    fbgu_ca02h = '0;
    for (int u = 0; u < NT; u++) if (fbgs_q_ca02h[u]) fbgu_ca02h = fbgu_ca02h | WT1'(u);
  end
  `CCV_ASSERT(fbgs_oh, (fbgs_q_ca02h & (fbgs_q_ca02h - NT'(1))) == '0)
  logic            apq_q_ca02h;
  logic [1:0]      dcq_q_ca02h  [6];       // occmo3, P, credit, place, cap, kill
  logic [3:0]      evq_q_ca02h;            // launch, demotion, restore, fallback
  logic [NW-1:0]   km_q_ca02h;             // the kill's mask, from kvq's cycle

  // ---- Events: the last cycle's, registered --------------------------------------
  // the sends (each also its payload's pick register)
  logic            edmv_q_ca02h;                          // ooe_demote
  logic [WW-1:0]   edmw_q_ca02h;
  logic [WW-1:0]   pdq_u_dm_ca02h;   // step 163: in the demote's gate
  // option D: ooe_alloc's send, from the one-hot events (defined after them)
  logic            eaov_s_ca02h, eapv_s_ca02h, eaov_q_ca02h;
  logic [1:0]      eaop_s_ca02h;
  logic [WW-1:0]   eaow_s_ca02h;
  logic [WT1-1:0]  eaot_s_ca02h;
  logic [WT1-1:0]  tslq_q_ca02h;
  logic            prov_q_ca02h;
  logic            esyv_q_ca02h, esyd_q_ca02h;            // syu_alloc; a deferred admission's
  (* keep *) logic [1:0]      esyo_q_ca02h;
  (* keep *) logic            sfvo_q_ca02h;   // sfv's copy (NGD-7)
  logic [WW-1:0]   esyw_q_ca02h;
  logic [WSL-1:0]  esys_q_ca02h;
  logic            emgv_q_ca02h, emgd_q_ca02h;            // the migration trio
  logic [WW-1:0]   emgw_q_ca02h;
  logic [WT1-1:0]  emgt_q_ca02h;
  logic [WPL-1:0]  emgp_q_ca02h;
  logic            ebdv_q_ca02h;                          // the bind
  logic [WPL-1:0]  ebdp_q_ca02h;
  logic [NW-1:0]   d1oh_q_ca02h;
  logic            mgb_q_ca02h;
  logic [WT1-1:0]  d1t_q_ca02h;
  logic [WPL-1:0]  d1p_q_ca02h;
  logic d1oh_en_ca02h;
  logic [NW-1:0] hdm_q_ca02h, hfr_q_ca02h, hac_q_ca02h, hpk_q_ca02h, hbd_q_ca02h, hd0_q_ca02h, htd_q_ca02h, hts_q_ca02h, htm_q_ca02h, hty_q_ca02h, htr_q_ca02h;
  assign d1oh_en_ca02h = (|hpk_q_ca02h) | (|d1oh_q_ca02h);
  logic [NW-1:0] qsq0_ca02h;
  logic [WT1-1:0] osct1_ca02h; logic [WPL-1:0] oscpl_ca02h; logic [WSL-1:0] oscta_ca02h;
  logic           mgb_ca02h;    // the bind's dir-0 trio
  always_ff @(posedge rau_core_clk) begin
    if (d1oh_en_ca02h) begin
      d1oh_q_ca02h <= hpk_q_ca02h & ~qsq0_ca02h;
      d1t_q_ca02h  <= eaot_s_ca02h;
      d1p_q_ca02h  <= oscpl_ca02h;
    end
  end
  logic [WW-1:0]   emgw_s_ca02h;
  logic [WT1-1:0]  emgt_s_ca02h;
  logic [WPL-1:0]  emgp_s_ca02h;
  logic            emgd_s_ca02h;
  always_comb begin
    emgd_s_ca02h = |d1oh_q_ca02h;
    emgw_s_ca02h = WW'(enc32(32'(d1oh_q_ca02h | hd0_q_ca02h)));
    emgt_s_ca02h = {WT1{emgd_s_ca02h}} & d1t_q_ca02h;
    emgp_s_ca02h = ({WPL{emgd_s_ca02h}} & d1p_q_ca02h) | ({WPL{mgb_q_ca02h}} & ebdp_q_ca02h);
    for (int c = 0; c < NW; c++) emgp_s_ca02h = emgp_s_ca02h | ({WPL{hd0_q_ca02h[c] & !mgb_q_ca02h}} & cpl_q_ca02h[c]);
    for (int c = 0; c < NW; c++) emgt_s_ca02h = emgt_s_ca02h | ({WT1{hd0_q_ca02h[c]}} & ct1_q_ca02h[c]);
  end
  // the takes (only those that take effect), the kill, the admission
  logic            etdv_q_ca02h, etdr_q_ca02h, etsv_q_ca02h, etmv_q_ca02h, etmd_q_ca02h;
  logic            etyv_q_ca02h, etrv_q_ca02h;
  logic [WW-1:0]   etdw_q_ca02h, etsw_q_ca02h, etmw_q_ca02h, etyw_q_ca02h, etrw_q_ca02h;
  logic            ekdv_q_ca02h, ekev_q_ca02h, ekem_q_ca02h;
  logic            aev_q_ca02h, aes_q_ca02h;
  logic [NW-1:0]   am_q_ca02h;

  // option D: the events one-hot, as flops
  logic          hacd_q_ca02h;   // dmd, beside hac_q
  logic          hdmw_q_ca02h;   // the demote's WAIT trigger was woken: ready_syu set (PF-63/64)
  logic  [NW-1:0] hacm_ca02h;   // act1: hac_q holds it less dmd
  assign hacm_ca02h = hac_q_ca02h & ~{NW{hacd_q_ca02h}};
  // in flight (step 84, WA re:WI-67 (c)): last cycle's decisions by kind,
  // valid and context id (0 demote, 1 free, 2 activate, 3 pick, 4 bind,
  // 5 dir-0 retry), and the kill's end as a mask; a decode per picker group
  logic [5:0]    ifv_q_ca02h;   // [2] is act less dmd: read through ifv_ca02h
  logic          ifv1_q_ca02h, ifv2_q_ca02h, ifv3_q_ca02h, ifv5_q_ca02h;   // step 164
  assign ifv_q_ca02h = {ifv5_q_ca02h, ebdv_q_ca02h, ifv3_q_ca02h, ifv2_q_ca02h, ifv1_q_ca02h, edmv_q_ca02h};
  logic  [5:0]    ifv_ca02h;
  assign ifv_ca02h = {ifv_q_ca02h[5:3], ifv_q_ca02h[2] & !ifv_q_ca02h[0], ifv_q_ca02h[1:0]};
  logic [WW-1:0] ifi_q_ca02h [6];
  logic [NW-1:0] ifk_q_ca02h;   // kendl & kmn a cycle on, which is ekev_q & km_q
  assign ifk_q_ca02h = {NW{ekev_q_ca02h}} & km_q_ca02h;
  function automatic logic [NW-1:0] ifdec(input logic [5:0] v, input logic [WW-1:0] id [6], input logic [NW-1:0] k);
    ifdec = k;
    for (int j = 0; j < 6; j++) ifdec = ifdec | ({NW{v[j]}} & (NW'(1) << id[j]));
  endfunction
  function automatic logic ifhas(input logic [5:0] v, input logic [WW-1:0] id [6], input logic [WW-1:0] w);
    ifhas = 1'b0;
    for (int j = 0; j < 6; j++) ifhas = ifhas | (v[j] & (id[j] == w));
  endfunction
  logic [NW-1:0] ifm_q_ca02h;   // the full mask, for the checks
  assign ifm_q_ca02h = ifdec(ifv_ca02h, ifi_q_ca02h, ifk_q_ca02h);
  // a reader's mask: the kill's end, and the one kind its set can meet
  // (WA re:WI-67 (2)). Why each set meets only its kind: a decision at t reads
  // V of t-1 and this cycle's 'now' terms; the mask at t+1 holds it; a reader
  // at t+1 reads V of t. A context decided at t by kind j sat in j's source set
  // at t-1 and had no event of its own at t, so only a take, a kill or an
  // admission at t can move it, and only under these input contracts:
  //   C1 a drained only for a context with its demote sent, once (RCU, RI)
  //   (no C2: the RTL takes an exit only in ACTIVE or DEMOTING)
  //   C3 one migration done per command, of its direction (the migration path, PI)
  //   C4 an admission only into a free context (rau_admit, WI)
  // Flag states (the model's): free-pending in ACTIVE or PARKING (never with
  // activate-, bind- or dir-0-pending), activate-pending in RESTORING only,
  // bind- and dir-0-pending in PARKING only.
  logic [NW-1:0] imfr_ca02h;
  assign imfr_ca02h = ifk_q_ca02h | ({NW{ifv_ca02h[1]}} & (NW'(1) << ifi_q_ca02h[1]));
  logic [NW-1:0] imac_ca02h;
  assign imac_ca02h = ifk_q_ca02h | ({NW{ifv_ca02h[2]}} & (NW'(1) << ifi_q_ca02h[2]));
  logic [NW-1:0] impk_ca02h;
  assign impk_ca02h = ifk_q_ca02h | ({NW{ifv_ca02h[3]}} & (NW'(1) << ifi_q_ca02h[3]));
  logic [NW-1:0] imbd_ca02h;
  assign imbd_ca02h = ifk_q_ca02h | ({NW{ifv_ca02h[4]}} & (NW'(1) << ifi_q_ca02h[4]));
  logic [NW-1:0] imd0_ca02h;
  assign imd0_ca02h = ifk_q_ca02h | ({NW{ifv_ca02h[5]}} & (NW'(1) << ifi_q_ca02h[5]));
  // each tier-1 slot's context id
  logic [WW-1:0] cid_ca02h [NT];
  always_comb for (int u = 0; u < NT; u++) cid_ca02h[u] = enc32(32'(t1h_q_ca02h[u]));
  logic hdm_en_ca02h;
  logic          trig_ca02h;
  logic          fbpot_ca02h;
  assign hdm_en_ca02h = trig_ca02h | fbpot_ca02h | (|hdm_q_ca02h) | hacd_q_ca02h | rst_r02h;   // step 162: the demote's gate too
  logic hfr_en_ca02h;
  logic [1:0] aocr_q_ca02h, dmcr_q_ca02h, sycr_q_ca02h, mccr_q_ca02h, flcr_q_ca02h, rmcr_q_ca02h, fmcr_q_ca02h, pmcr_q_ca02h;
  logic hac_en_ca02h;
  logic hpk_en_ca02h;
  logic hbd_en_ca02h;
  logic [NW-1:0]  bw1_ca02h;
  logic hd0_en_ca02h;
  logic           mig3_ca02h;
  logic htd_en_ca02h;
  assign htd_en_ca02h = drc_ca01h | (|htd_q_ca02h);
  logic hts_en_ca02h;
  assign hts_en_ca02h = stc_ca01h | (|hts_q_ca02h);
  logic htm_en_ca02h;
  assign htm_en_ca02h = mdc_ca01h | (|htm_q_ca02h);
  logic hty_en_ca02h;
  assign hty_en_ca02h = syc_ca01h | twc_ca01h | mwc_ca01h | (|hty_q_ca02h);
  logic htr_en_ca02h;
  assign htr_en_ca02h = mrc_ca01h | (|htr_q_ca02h);
  logic          tk4_ca02h;
  logic [NW-1:0] kin_ca02h;
  logic d1v_ca02h;
  logic         dmdt_ca02h;
  logic          dmd_ca02h;
  logic [NW-1:0] dmx_ca02h;
  logic          afr_ca02h;
  logic [NW-1:0] fr1_ca02h;   // one-hot: per bit
  logic          act_ca02h;
  logic [NW-1:0] actx1_ca02h;   // act1 less dmd, for hac_q
  logic           hpkd_ca02h;
  logic [NW-1:0]  pick_ca02h;
  logic           hpka_q_ca02h;   // step 139: |hpk_q, one flop
  logic           htra_q_ca02h;   // step 139: a superset of |htr_q
  logic           htma_q_ca02h;   // step 139: a superset of |htm_q
  logic           htsa_q_ca02h;   // step 139: a superset of |hts_q
  logic           htda_q_ca02h;   // step 139: a superset of |htd_q
  logic           hd0a_q_ca02h;   // step 139: a superset of |hd0_q
  logic           hbda_q_ca02h;   // step 139: a superset of |hbd_q
  logic           haca_q_ca02h;   // step 139: a superset of |hac_q
  logic [NW-1:0]  d0w1_ca02h;
  logic          tdr_ca02h;
  logic          tst_ca02h;
  logic [NW-1:0] tsb_ca02h;   // step 143: the start's slot, decoded, not killed
  logic          tsq_ca01h, tgb_ca01h;
  logic [NW-1:0] twh0_ca01h;   // the kill and dead at hty_q, per bit
  logic [NW-1:0] mwh0_ca01h;
  always_ff @(posedge rau_core_clk) begin
    if (hdm_en_ca02h) hdm_q_ca02h <= dmx_ca02h;   // step 153
    if (hfr_en_ca02h) hfr_q_ca02h <= fr1_ca02h;
    if (hac_en_ca02h) hac_q_ca02h <= actx1_ca02h;
    if (hpk_en_ca02h) hpk_q_ca02h <= pick_ca02h;
    if (hpk_en_ca02h) hpka_q_ca02h <= hpkd_ca02h;   // step 139
    eaov_q_ca02h <= afr_ca02h | act_ca02h | hpkd_ca02h;   // == |(fr1 | act1 | pick)
    if (hbd_en_ca02h) hbd_q_ca02h <= {NW{bfnd_ca02h}} & bw1_ca02h;
    if (hd0_en_ca02h) hd0_q_ca02h <= {NW{!d1v_ca02h & mig3_ca02h}} & ~kin_ca02h & (bfnd_ca02h ? bw1_ca02h : d0w1_ca02h);
    if (htd_en_ca02h) for (int c = 0; c < NW; c++) htd_q_ca02h[c] <= tdr_ca02h & (drw_ca01h == WW'(c));
    if (hts_en_ca02h) for (int c = 0; c < NW; c++) hts_q_ca02h[c] <= tsq_ca01h & ex_ca01h & tsb_ca02h[c];   // step 143
    if (htm_en_ca02h) for (int c = 0; c < NW; c++) htm_q_ca02h[c] <= mdc_ca01h & !ue_ca01h & (mdw_ca01h == WW'(c)) & !dead_ca01h & !kin_ca02h[c];   // tmd's kill per bit
    if (hty_en_ca02h) for (int c = 0; c < NW; c++) hty_q_ca02h[c] <= ((syc_ca01h & (syw_ca01h == WW'(c))) | twh0_ca01h[c] | mwh0_ca01h[c]) & !dead_ca01h & !kin_ca02h[c];   // tsy's kill per bit
    if (htr_en_ca02h) for (int c = 0; c < NW; c++) htr_q_ca02h[c] <= mrc_ca01h & (mrw_ca01h == WW'(c)) & !dead_ca01h & !kin_ca02h[c];   // tmr's kill per bit
  end
  logic eafr_ca02h;   // step 136: within a free event (eaop_s 0), from flops
  assign eafr_ca02h = eaov_q_ca02h & !hpka_q_ca02h;   // step 139
  `CCV_ASSERT(hpka_exact, rst_r02h || hpka_q_ca02h == (|hpk_q_ca02h))
  `CCV_ASSERT(eafr_cover, rst_r02h || !(eaov_s_ca02h && eaop_s_ca02h == 2'd0) || eafr_ca02h)
  logic [NW-1:0] ao1h_ca02h;
  assign ao1h_ca02h = hfr_q_ca02h | hacm_ca02h | hpk_q_ca02h;
  always_comb begin
    eaov_s_ca02h = eaov_q_ca02h;
    eaop_s_ca02h = {(|hacm_ca02h) | (|(hpk_q_ca02h & ~qsq0_ca02h)), (|hacm_ca02h) | (|(hpk_q_ca02h & qsq0_ca02h))};
    eaow_s_ca02h = enc32(ao1h_ca02h);
    eaot_s_ca02h = {WT1{|hpk_q_ca02h}} & tslq_q_ca02h;
    for (int c = 0; c < NW; c++) eaot_s_ca02h = eaot_s_ca02h | ({WT1{hfr_q_ca02h[c] | hacm_ca02h[c]}} & ct1_q_ca02h[c]);
    eapv_s_ca02h = prov_q_ca02h;
  end
  logic [4:0] oswic_ca02h; logic [1:0] oscxa_ca02h;
  always_comb begin
    osct1_ca02h = '0; oscpl_ca02h = '0; oscta_ca02h = '0; oswic_ca02h = '0; oscxa_ca02h = '0;
    for (int c = 0; c < NW; c++) begin
      osct1_ca02h = osct1_ca02h | ({WT1{ao1h_ca02h[c]}} & ct1_q_ca02h[c]);
      oscpl_ca02h = oscpl_ca02h | ({WPL{ao1h_ca02h[c]}} & cpl_q_ca02h[c]);
      oscta_ca02h = oscta_ca02h | ({WSL{ao1h_ca02h[c]}} & ccta_q_ca02h[c]);
      oswic_ca02h = oswic_ca02h | ({5{ao1h_ca02h[c]}} & cwic_q_ca02h[c]);
      oscxa_ca02h = oscxa_ca02h | ({2{ao1h_ca02h[c]}} & cxa_q_ca02h[c]);
    end
  end
  always_comb for (int c = 0; c < NW; c++) qsq0_ca02h[c] = cst_q_ca02h[c] == SQ;
  logic [NT-1:0] tsoh_q_ca02h;
  logic [NT-1:0]  s2oh_ca02h;
  always_ff @(posedge rau_core_clk) if (hpk_en_ca02h) tsoh_q_ca02h <= s2oh_ca02h;   // step 157
  logic           prov_ca02h;
  logic [WT1-1:0] slot_ca02h;
  always_ff @(posedge rau_core_clk) if (hpk_en_ca02h) begin tslq_q_ca02h <= slot_ca02h; prov_q_ca02h <= prov_ca02h; end
  // ======== apply(): the view V(t), the model's M(t) =========================
  // ---- the events, one-hot by context
  logic [NW-1:0] hdm_ca02h, hfr_ca02h, hac_ca02h, hpk_ca02h, hbd_ca02h, hd0_ca02h;
  logic [NW-1:0] htd_ca02h, hts_ca02h, htm_ca02h, hty_ca02h, htr_ca02h, hkd_ca02h, hke_ca02h, had_ca02h;
  logic [NW-1:0] qsf_ca02h, qspk_ca02h, qspd_ca02h, qsr_ca02h, qsd_ca02h, qsdx_ca02h;
  always_comb begin
    for (int c = 0; c < NW; c++) begin
      qsf_ca02h[c]  = cst_q_ca02h[c] == SF;
      qspk_ca02h[c] = cst_q_ca02h[c] == SPK;
      qspd_ca02h[c] = cst_q_ca02h[c] == SPD;
      qsr_ca02h[c]  = cst_q_ca02h[c] == SR;
      qsd_ca02h[c]  = cst_q_ca02h[c] == SD;
      qsdx_ca02h[c] = cst_q_ca02h[c] == SDX;
      hdm_ca02h[c] = hdm_q_ca02h[c];
      hfr_ca02h[c] = hfr_q_ca02h[c];
      hac_ca02h[c] = hacm_ca02h[c];
      hpk_ca02h[c] = hpk_q_ca02h[c];
      hbd_ca02h[c] = hbd_q_ca02h[c];
      hd0_ca02h[c] = hd0_q_ca02h[c];
      htd_ca02h[c] = htd_q_ca02h[c];
      hts_ca02h[c] = hts_q_ca02h[c];
      htm_ca02h[c] = htm_q_ca02h[c];
      hty_ca02h[c] = hty_q_ca02h[c];
      htr_ca02h[c] = htr_q_ca02h[c];
      hkd_ca02h[c] = ekdv_q_ca02h & km_q_ca02h[c];
      hke_ca02h[c] = ekev_q_ca02h & km_q_ca02h[c] & !qsf_ca02h[c];
      had_ca02h[c] = aev_q_ca02h & am_q_ca02h[c];
    end
  end
  logic [NW-1:0] hfrk_ca02h;    // a parked warp's free: to PENDING
  assign hfrk_ca02h = hfr_ca02h & qspk_ca02h;
  logic [NW-1:0] hfrf_ca02h;   // freeContext
  assign hfrf_ca02h = hfr_ca02h & ~qspk_ca02h;

  // ---- the contexts: the model's order within its cycle
  logic [2:0]      cst_v_ca02h  [NW];
  logic [7:0]      so_v_ca02h   [NW];
  logic [WT1-1:0]  ct1_v_ca02h  [NW];
  logic [WPL-1:0]  cpl_v_ca02h  [NW];
  logic [1:0]      cxa_v_ca02h  [NW];
  logic [NW-1:0]   crm_v_ca02h, crs_v_ca02h, crst_v_ca02h, cprv_v_ca02h, cow_v_ca02h, cfp_v_ca02h, cap_v_ca02h, cbp_v_ca02h, cd0_v_ca02h;
  logic [NW-1:0]   jn_ca02h, lv_ca02h, cxs_ca02h;
  always_comb begin
    for (int c = 0; c < NW; c++) begin
      logic [7:0] st;
      logic okr;
      st = 8'(1) << cst_q_ca02h[c];
      ct1_v_ca02h[c] = ct1_q_ca02h[c]; cpl_v_ca02h[c] = cpl_q_ca02h[c];
      crm_v_ca02h[c] = crm_q_ca02h[c]; crs_v_ca02h[c] = crs_q_ca02h[c]; crst_v_ca02h[c] = crst_q_ca02h[c];
      cprv_v_ca02h[c] = cprv_q_ca02h[c]; cow_v_ca02h[c] = cow_q_ca02h[c]; cfp_v_ca02h[c] = cfp_q_ca02h[c];
      cap_v_ca02h[c] = cap_q_ca02h[c]; cbp_v_ca02h[c] = cbp_q_ca02h[c]; cd0_v_ca02h[c] = cd0_q_ca02h[c];
      jn_ca02h[c] = 1'b0; lv_ca02h[c] = 1'b0; cxs_ca02h[c] = 1'b0;
      // the sends' effects (at most one a context)
      if (hdm_ca02h[c]) begin
        st = 8'(1) << SD; crm_v_ca02h[c] = 1'b0; crs_v_ca02h[c] = hdmw_q_ca02h; cprv_v_ca02h[c] = 1'b0;
      end
      if (hfrk_ca02h[c]) begin
        st = 8'(1) << SPD; jn_ca02h[c] = crm_q_ca02h[c] & crs_q_ca02h[c];
      end
      if (hfrf_ca02h[c]) begin
        st = 8'(1) << SF; lv_ca02h[c] = 1'b1;
        crm_v_ca02h[c] = 1'b0; crs_v_ca02h[c] = 1'b0; crst_v_ca02h[c] = 1'b0; cprv_v_ca02h[c] = 1'b0; cow_v_ca02h[c] = 1'b0;
        cap_v_ca02h[c] = 1'b0; cbp_v_ca02h[c] = 1'b0; cd0_v_ca02h[c] = 1'b0; ct1_v_ca02h[c] = '0; cpl_v_ca02h[c] = '0;
      end
      if (hfr_ca02h[c]) cfp_v_ca02h[c] = 1'b0;
      if (hac_ca02h[c]) begin
        st = 8'(1) << SA; cap_v_ca02h[c] = 1'b0; crst_v_ca02h[c] = 1'b1;
      end
      if (hpk_ca02h[c]) begin
        st = qsq0_ca02h[c] ? (8'(1) << SA) : (8'(1) << SR); ct1_v_ca02h[c] = eaot_s_ca02h; lv_ca02h[c] = 1'b1;
        if (eapv_s_ca02h) begin cprv_v_ca02h[c] = 1'b1; cow_v_ca02h[c] = 1'b1; end
      end
      if (hbd_ca02h[c]) begin
        cbp_v_ca02h[c] = 1'b0; cd0_v_ca02h[c] = 1'b1; cpl_v_ca02h[c] = ebdp_q_ca02h;
      end
      if (hd0_ca02h[c]) cd0_v_ca02h[c] = 1'b0;
      // the takes, in the model's order
      if (htd_ca02h[c]) begin
        if (etdr_q_ca02h) begin
          if (st[SDX]) cfp_v_ca02h[c] = 1'b1;
          st = 8'(1) << SA;
        end else begin
          st = 8'(1) << SPK; cbp_v_ca02h[c] = 1'b1;
        end
      end
      if (hts_ca02h[c]) begin   // an exit
        if (st[SA] && !cfp_v_ca02h[c]) begin cfp_v_ca02h[c] = 1'b1; cxs_ca02h[c] = 1'b1; end
        else if (st[SD]) begin st = 8'(1) << SDX; cxs_ca02h[c] = 1'b1; end
      end
      if (htm_ca02h[c]) begin
        if (!etmd_q_ca02h) cfp_v_ca02h[c] = 1'b1;
        else cap_v_ca02h[c] = 1'b1;
      end
      okr = (st[SD] || st[SDX] || st[SPK] || st[SPD]) && !hdm_ca02h[c];
      if (hty_ca02h[c] && okr && !crs_v_ca02h[c]) begin
        crs_v_ca02h[c] = 1'b1;
        if (st[SPD] && crm_v_ca02h[c]) jn_ca02h[c] = 1'b1;
      end
      if (htr_ca02h[c]) begin
        if (cow_v_ca02h[c]) begin
          cow_v_ca02h[c] = 1'b0; cprv_v_ca02h[c] = 1'b0;
        end else if (okr && !crm_v_ca02h[c]) begin
          crm_v_ca02h[c] = 1'b1; cprv_v_ca02h[c] = 1'b0;
          if (st[SPD] && crs_v_ca02h[c]) jn_ca02h[c] = 1'b1;
        end
      end
      // the kill's start: the pends drop (bind_pend stays: the end releases
      // the reservation by it)
      if (hkd_ca02h[c]) begin
        cfp_v_ca02h[c] = 1'b0; cap_v_ca02h[c] = 1'b0; cd0_v_ca02h[c] = 1'b0;
      end
      // the kill's end
      if (hke_ca02h[c]) begin
        st = 8'(1) << SF; lv_ca02h[c] = 1'b1; jn_ca02h[c] = 1'b0;
        cow_v_ca02h[c] = 1'b0; crm_v_ca02h[c] = 1'b0; crs_v_ca02h[c] = 1'b0; crst_v_ca02h[c] = 1'b0; cprv_v_ca02h[c] = 1'b0;
        cfp_v_ca02h[c] = 1'b0; cap_v_ca02h[c] = 1'b0; cbp_v_ca02h[c] = 1'b0; cd0_v_ca02h[c] = 1'b0; ct1_v_ca02h[c] = '0; cpl_v_ca02h[c] = '0;
      end
      // the admission (its CTA slot and warp_in_cta are already in the row)
      if (had_ca02h[c]) begin
        st = 8'(1) << SQ; ct1_v_ca02h[c] = '0; cpl_v_ca02h[c] = '0;
        crm_v_ca02h[c] = 1'b0; crs_v_ca02h[c] = 1'b0; crst_v_ca02h[c] = 1'b0; cprv_v_ca02h[c] = 1'b0; cow_v_ca02h[c] = 1'b0;
        cfp_v_ca02h[c] = 1'b0; cap_v_ca02h[c] = 1'b0; cbp_v_ca02h[c] = 1'b0; cd0_v_ca02h[c] = 1'b0;
        jn_ca02h[c] = 1'b1;
      end
      so_v_ca02h[c] = st;
      cst_v_ca02h[c] = {st[4] | st[5] | st[6] | st[7], st[2] | st[3] | st[6] | st[7], st[1] | st[3] | st[5] | st[7]};
      // the exit age: 1 in the cycle after the exit's take, then counting
      cxa_v_ca02h[c] = cxs_ca02h[c] ? 2'd1 : cxa_q_ca02h[c];
    end
  end

  // ---- the ready order: joins enter lowest first (flushJoins). A ready
  // row holds only ready contexts: a leaver's bit clears in the ready rows,
  // a joiner's row loads.
  logic  [NW-1:0] rdl_ca02h;
  assign rdl_ca02h = rdy_q_ca02h & ~lv_ca02h;
  logic  [NW-1:0] jnn_ca02h;
  assign jnn_ca02h = jn_ca02h & ~rdl_ca02h;
  logic  [NW-1:0] rdy_v_ca02h;
  assign rdy_v_ca02h = rdl_ca02h | jnn_ca02h;

  // ---- tier 1: a release lowers every rank above it (ranks compacted from
  // the kept ranked slots); a launch or activate ranks at their count.
  logic [NT-1:0]  rel_ca02h, t1vk_ca02h, t1v_v_ca02h, t1k_v_ca02h;
  logic [WT1-1:0] t1r_v_ca02h [NT];
  logic [WW-1:0]  t1c_v_ca02h [NT];
  logic [WT1:0]   nrk_ca02h;
  logic  [NW-1:0]  relm_ca02h;
  assign relm_ca02h = hfr_ca02h | hke_ca02h;
  logic  [WT1-1:0] act_u_ca02h;   // the activated warp's slot
  assign act_u_ca02h = osct1_ca02h;
  always_comb begin
    for (int u = 0; u < NT; u++)
      t1n_ca02h[u] = ((|hacm_ca02h) & act_u_ca02h == WT1'(u)) | ((|(hpk_q_ca02h & qsq0_ca02h)) & tsoh_q_ca02h[u]);
    for (int u = 0; u < NT; u++) t1o_v_ca02h[u] = t1n_ca02h[u] ? (t1vk_ca02h & ~(NT'(1) << u)) : (t1o_q_ca02h[u] & ~t1n_ca02h);
  end
  always_comb begin
    for (int u = 0; u < NT; u++) rel_ca02h[u] = t1v_q_ca02h[u] & (|(relm_ca02h & t1h_q_ca02h[u]));
    t1vk_ca02h = t1v_q_ca02h & t1k_q_ca02h & ~rel_ca02h;
    nrk_ca02h  = '0;
    for (int u = 0; u < NT; u++) nrk_ca02h = nrk_ca02h + (WT1+1)'(t1vk_ca02h[u]);
    for (int u = 0; u < NT; u++) begin
      logic [WT1:0] r;
      r = '0;
      for (int v = 0; v < NT; v++)
        if (v != u && t1vk_ca02h[v] && t1r_q_ca02h[v] < t1r_q_ca02h[u]) r = r + (WT1+1)'(1);
      t1r_v_ca02h[u] = WT1'(r);
      t1v_v_ca02h[u] = t1v_q_ca02h[u] & ~rel_ca02h[u];
      t1k_v_ca02h[u] = t1vk_ca02h[u];
      t1c_v_ca02h[u] = t1c_q_ca02h[u];
      t1h_v_ca02h[u] = t1h_q_ca02h[u];
      if (eaov_s_ca02h && eaop_s_ca02h == 2'd3 && act_u_ca02h == WT1'(u)) begin
        t1r_v_ca02h[u] = WT1'(nrk_ca02h); t1k_v_ca02h[u] = 1'b1;
      end
      if ((|hpk_q_ca02h) && tsoh_q_ca02h[u]) begin
        t1v_v_ca02h[u] = 1'b1; t1c_v_ca02h[u] = eaow_s_ca02h; t1h_v_ca02h[u] = hpk_q_ca02h;
        t1k_v_ca02h[u] = eaop_s_ca02h == 2'd1;
        if (eaop_s_ca02h == 2'd1) t1r_v_ca02h[u] = WT1'(nrk_ca02h);
      end
    end
  end

  // ---- the CTA slots. A slot retires when its last context frees: at a
  // free, when no other context holds it; at a kill's end (not a machine
  // check's), when one held it after the free and none does after.
  logic [NW-1:0] memq_ca02h [NS];          // memq[s][c]: c's CTA slot is s
  logic [NS-1:0] hd0s_ca02h, hd1s_ca02h, hd2s_ca02h, rtf_ca02h, rtk_ca02h;
  logic [NS-1:0] rtfc_ca02h;   // step 148: rtf's superset, from flops
  logic          rtfa_ca02h;
  logic [NS-1:0] rfs_ca02h, roth_ca02h;   // step 149: fr1's slot, a member staying live
  logic          rtfp_v_ca02h, rtfp_q_ca02h;
  logic [NS-1:0] srt_v_ca02h, ssf_v_ca02h, scp_v_ca02h, scs_v_ca02h;
  logic [1:0]    sag_v_ca02h [NS];
  logic  [NW-1:0] liveq_ca02h;
  assign liveq_ca02h = ~qsf_ca02h;
  logic  [NS-1:0] adms_ca02h;   // payload held (X2)
  assign adms_ca02h = {NS{aev_q_ca02h}} & (NS'(1) << adm_s_ca01h);
  logic  [NS-1:0] sfr_ca02h;
  assign sfr_ca02h = {NS{esyv_q_ca02h & (esyo_q_ca02h == 2'd0)}} & (NS'(1) << esys_q_ca02h);
  logic  [NS-1:0] mcd_ca02h;
  assign mcd_ca02h = {NS{esyv_q_ca02h & (esyo_q_ca02h == 2'd1) & esyd_q_ca02h}} &
                               (NS'(1) << esys_q_ca02h);
  logic  [1:0]    xag_ca02h;     // the freed context's exit age, plus one
  assign xag_ca02h = oscxa_ca02h;
  always_comb begin
    for (int s = 0; s < NS; s++) begin
      for (int c = 0; c < NW; c++) memq_ca02h[s][c] = ccta_q_ca02h[c] == WSL'(s);
      hd0s_ca02h[s] = |(memq_ca02h[s] & liveq_ca02h);
      hd1s_ca02h[s] = |(memq_ca02h[s] & liveq_ca02h & ~hfrf_ca02h);
      hd2s_ca02h[s] = |(memq_ca02h[s] & liveq_ca02h & ~hfrf_ca02h & ~hke_ca02h);
      rtf_ca02h[s]  = hd0s_ca02h[s] & !hd1s_ca02h[s];
      rtfc_ca02h[s] = hd0s_ca02h[s] & !(|(memq_ca02h[s] & liveq_ca02h & ~hfr_q_ca02h));
      rtk_ca02h[s]  = ekev_q_ca02h & !ekem_q_ca02h & hd1s_ca02h[s] & !hd2s_ca02h[s];
      srt_v_ca02h[s] = ((srt_q_ca02h[s] | rtf_ca02h[s] | rtk_ca02h[s]) & !adms_ca02h[s]);
      ssf_v_ca02h[s] = ((ssf_q_ca02h[s] & !sfr_ca02h[s]) | rtf_ca02h[s] | rtk_ca02h[s]) & !adms_ca02h[s];
      sag_v_ca02h[s] = rtk_ca02h[s] ? 2'd1 : rtf_ca02h[s] ? xag_ca02h : sag_q_ca02h[s];
      scp_v_ca02h[s] = adms_ca02h[s] ? !aes_q_ca02h : (scp_q_ca02h[s] & !mcd_ca02h[s]);
      scs_v_ca02h[s] = adms_ca02h[s] ?  aes_q_ca02h : (scs_q_ca02h[s] | mcd_ca02h[s]);
    end
  end

  `CCV_ASSERT(rtfc_cover, rst_r02h || (rtf_ca02h & ~rtfc_ca02h) == '0)
  // ---- places and counts
  logic [NW-1:0] kpl_ca02h;  // a place back
  assign kpl_ca02h = hke_ca02h & ((qspk_ca02h & ~cbp_q_ca02h) | qspd_ca02h | qsr_ca02h);
  logic [NW-1:0] kprs_ca02h;    // a reservation back
  assign kprs_ca02h = hke_ca02h & (qsd_ca02h | qsdx_ca02h | (qspk_ca02h & cbp_q_ca02h));
  logic [NW-1:0] kmg_ca02h;        // a migration ends
  assign kmg_ca02h = hke_ca02h & (qsd_ca02h | qsdx_ca02h | qspk_ca02h | qsr_ca02h);
  logic          eac_ca02h;
  assign eac_ca02h = eaov_s_ca02h & (eaop_s_ca02h == 2'd3);
  logic          drf_ca02h;
  assign drf_ca02h = etdv_q_ca02h & etdr_q_ca02h;
  logic [5:0] nkpl_q_ca02h, nkprs_q_ca02h, nkmg_q_ca02h, nend_q_ca02h;   // option D: the kill's end counted a cycle late
  logic [NW-1:0] kmq_ca02h;
  assign kmq_ca02h = km_q_ca02h & ~qsf_ca02h;
  logic [NW-1:0] kvpl_ca02h;
  assign kvpl_ca02h = kmq_ca02h & ((qspk_ca02h & ~cbp_q_ca02h) | qspd_ca02h | qsr_ca02h);
  logic [NW-1:0] kvrs_ca02h;
  assign kvrs_ca02h = kmq_ca02h & (qsd_ca02h | qsdx_ca02h | (qspk_ca02h & cbp_q_ca02h));
  logic [NW-1:0] kvmg_ca02h;
  assign kvmg_ca02h = kmq_ca02h & (qsd_ca02h | qsdx_ca02h | qspk_ca02h | qsr_ca02h);
  logic [31:0] gkpl_q_ca02h, gkrs_q_ca02h, gkmg_q_ca02h, gend_q_ca02h;   // stage 1: the pair sums
  logic kchg_q_ca02h, gkc_q_ca02h;   // a masked row or the mask loaded; the sums did
  logic km_en_ca02h;
  logic [NW-1:0] row_en_ca02h;   // context c's row loads its V
  always_ff @(posedge rau_core_clk) begin
    kchg_q_ca02h <= km_en_ca02h | (|(row_en_ca02h & km_q_ca02h));   // step 125: the sums reset to their value
    gkc_q_ca02h  <= kchg_q_ca02h;
  end
  logic gk_en_ca02h, nk_en_ca02h;
  assign gk_en_ca02h = kchg_q_ca02h;
  assign nk_en_ca02h = gkc_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      gkpl_q_ca02h <= '0; gkrs_q_ca02h <= '0; gkmg_q_ca02h <= '0; gend_q_ca02h <= '0;
    end else if (gk_en_ca02h) begin
      gkpl_q_ca02h <= pr16(kvpl_ca02h);
      gkrs_q_ca02h <= pr16(kvrs_ca02h);
      gkmg_q_ca02h <= pr16(kvmg_ca02h);
      gend_q_ca02h <= pr16(kmq_ca02h);
    end
  end
  always_ff @(posedge rau_core_clk) begin                                 // stage 2: the pairs added
    if (rst_r02h) begin
      nkpl_q_ca02h <= '0; nkprs_q_ca02h <= '0; nkmg_q_ca02h <= '0; nend_q_ca02h <= '0;
    end else if (nk_en_ca02h) begin
      nkpl_q_ca02h  <= add16x2(gkpl_q_ca02h);
      nkprs_q_ca02h <= add16x2(gkrs_q_ca02h);
      nkmg_q_ca02h  <= add16x2(gkmg_q_ca02h);
      nend_q_ca02h  <= add16x2(gend_q_ca02h);
    end
  end
  logic [NP-1:0]  pf_v_ca02h;
  logic [WPL-1:0] pfc_v_ca02h, prs_v_ca02h;
  logic [2:0]     mig_v_ca02h;
  logic [WW:0]    unx_v_ca02h, unxc0_ca02h;
  logic [2:0]     mgc0_ca02h, mgc1_ca02h;   // mig if no parked free or activate, and if one
  logic            migx_ca02h;
  assign migx_ca02h = (|hfrk_ca02h) | (|hacm_ca02h);
  logic fnv_q_ca02h, d1v_q_ca02h;
  always_comb begin
    logic [3:0] m1, m2, m3, m4;
    logic [WPL:0] p1, p2, p3;
    logic [5:0] nkpl, nkprs, nkmg, nend;
    nkpl  = ekev_q_ca02h ? nkpl_q_ca02h : '0;  nkprs = ekev_q_ca02h ? nkprs_q_ca02h : '0;
    nkmg  = ekev_q_ca02h ? nkmg_q_ca02h : '0;  nend  = ekev_q_ca02h ? nend_q_ca02h : '0;
    pf_v_ca02h = pf_q_ca02h;
    for (int c = 0; c < NW; c++)
      if (hac_ca02h[c] | kpl_ca02h[c]) pf_v_ca02h = pf_v_ca02h | (NP'(1) << cpl_q_ca02h[c]);
    if (ebdv_q_ca02h) pf_v_ca02h = pf_v_ca02h & ~(NP'(1) << ebdp_q_ca02h);
    begin
      logic [WPL-1:0] pc0;
      pc0 = pfc_q_ca02h - WPL'(ebdv_q_ca02h) + WPL'(nkpl);
      pfc_v_ca02h = eac_ca02h ? pc0 + WPL'(1) : pc0;
    end
    // reserved: + demote, - bind, - drained refused, - the kill's (each to 0)
`ifdef CCV_MUT_NO_RESERVE   // run-rtl.sh's mutant (re:WI-65 (4)): a demotion reserves no place
    p1 = (WPL+1)'(prs_q_ca02h);
`else
    p1 = (WPL+1)'(prs_q_ca02h) + (WPL+1)'(edmv_q_ca02h);
`endif
    begin
      logic signed [WPL+2:0] pa, pb;
      pa = $signed({2'b00, p1}) - $signed((WPL+3)'(nkprs));
      pb = pa - $signed((WPL+3)'(ebdv_q_ca02h)) - $signed((WPL+3)'(drf_ca02h));
      prs_v_ca02h = pb[WPL+2] ? '0 : WPL'(pb);
    end
    // migrating: + demote, - a parked free or activate, + restore-allocate,
    // - drained refused, - the kill's (each to 0)
    begin
      logic signed [5:0] ma, mb0, mb1;
      ma  = (nkmg > 6'd15) ? -6'sd16 : $signed(6'(mig_q_ca02h)) - $signed(6'(nkmg));
      mb0 = ma + $signed(6'(edmv_q_ca02h)) + $signed(6'(d1v_q_ca02h)) - $signed(6'(drf_ca02h));
      mb1 = mb0 - 6'sd1;
      mgc0_ca02h = mb0[5] ? '0 : 3'(mb0);
      mgc1_ca02h = mb1[5] ? '0 : 3'(mb1);
      mig_v_ca02h = migx_ca02h ? mgc1_ca02h : mgc0_ca02h;
    end
    unxc0_ca02h = unx_q_ca02h - (WW+1)'(nend) + (aev_q_ca02h ? (WW+1)'(adm_w_ca01h) : '0);
    unx_v_ca02h = (|hfrf_ca02h) ? unxc0_ca02h - (WW+1)'(1) : unxc0_ca02h;
  end

  // ---- option D: the decisions' V-only terms, registered by mkd.py
  // ---- decodes of V
  logic [NW-1:0] isf_ca02h, isq_ca02h, isa_ca02h, isd_ca02h, isdx_ca02h, ispk_ca02h, ispd_ca02h;
  logic [NW-1:0] t1oh_ca02h [NT];         // t1oh[u][c]: tier-1 slot u holds c (valid)
  logic [NS-1:0] osl_ca02h  [NW];         // osl[c][s]: slot s is older than c's slot
  logic [NW-1:0] scsc_ca02h;              // c's slot has its cfg sent
  always_comb begin
    for (int c = 0; c < NW; c++) begin
      isf_ca02h[c] = so_v_ca02h[c][SF];
      isq_ca02h[c] = so_v_ca02h[c][SQ];
      isa_ca02h[c] = so_v_ca02h[c][SA];
      isd_ca02h[c] = so_v_ca02h[c][SD];
      isdx_ca02h[c] = so_v_ca02h[c][SDX];
      ispk_ca02h[c] = so_v_ca02h[c][SPK];
      ispd_ca02h[c] = so_v_ca02h[c][SPD];
      for (int s = 0; s < NS; s++) osl_ca02h[c][s] = sya_q_ca02h[s][ccta_q_ca02h[c]];
      scsc_ca02h[c] = scs_v_ca02h[ccta_q_ca02h[c]];
    end
    for (int u = 0; u < NT; u++)
      for (int c = 0; c < NW; c++) t1oh_ca02h[u][c] = t1v_v_ca02h[u] & t1h_v_ca02h[u][c];
  end
  logic [NW-1:0] live_ca02h;
  assign live_ca02h = ~isf_ca02h;
  logic [NW-1:0] tgs_ca02h;
  assign tgs_ca02h = tgo_q_ca02h;
  logic          ta_ca02h;
  assign ta_ca02h = |(tgs_ca02h & isa_ca02h);
  logic          tcrst_ca02h;
  assign tcrst_ca02h = |(tgs_ca02h & crst_v_ca02h);
  logic          tprv_ca02h;
  assign tprv_ca02h = |(tgs_ca02h & cprv_v_ca02h);
  logic          occ_ca02h;
  assign occ_ca02h = (|hfrf_ca02h) ? (unxc0_ca02h > (WW+1)'(NT + 1)) : (unxc0_ca02h > (WW+1)'(NT));
  logic          cnt_ca02h;
  assign cnt_ca02h = tgm_q_ca02h >= WMO'(MOT);
  logic          plok_ca02h;
  assign plok_ca02h = pfc_v_ca02h > prs_v_ca02h;
  logic          wanted_ca02h;
  assign wanted_ca02h = |rdy_v_ca02h;
  logic          tlm_ca02h;
  assign tlm_ca02h = tgl_q_ca02h | (DEMOTE == 1);
  logic          tc0_ca02h;
  assign tc0_ca02h = tlm_ca02h & !EVICT & (DEMOTE != 1) & !occ_ca02h & !cnt_ca02h;
  logic          tc1_ca02h;
  assign tc1_ca02h = tlm_ca02h & tcrst_ca02h & !tprv_ca02h & (pt_ca01h != '0) & (tgr_q_ca02h < pt_ca01h);
  logic          tnw_ca02h;
  assign tnw_ca02h = (SWAP | tprv_ca02h) & !wanted_ca02h;
  logic [NS-1:0] sfc_ca02h;
  assign sfc_ca02h = ssf_v_ca02h & ~scp_v_ca02h;
  logic [NS-1:0] sfs1_ca02h;
  assign sfs1_ca02h = NS'(low32(32'(sfc_ca02h)));
  logic          dir0_ca02h;   // the pick runs only outside a kill: kin is 0
  assign dir0_ca02h = |(cd0_v_ca02h | cbp_v_ca02h);
  logic [NW-1:0] eqb_ca02h;
  assign eqb_ca02h = isq_ca02h & scsc_ca02h;
  logic [NW-1:0] epb_ca02h;
  assign epb_ca02h = ispd_ca02h & crm_v_ca02h & crs_v_ca02h;
  logic [NW-1:0] eob_ca02h;
  assign eob_ca02h = ispd_ca02h & ~crm_v_ca02h & crs_v_ca02h & ~cow_v_ca02h;
  logic          anyq_ca02h;
  assign anyq_ca02h = |isq_ca02h;
  logic [NT-1:0]  tfr_ca02h;
  assign tfr_ca02h = ~t1v_v_ca02h & ~({NT{fbr_q_ca02h}} & (NT'(1) << fbrt_q_ca02h));
  logic [NT-1:0]  tsl1_ca02h;
  assign tsl1_ca02h = NT'(low32(32'(tfr_ca02h)));
  logic           tfnd_ca02h;
  assign tfnd_ca02h = |tfr_ca02h;
  logic [NP-1:0]  bpl1_ca02h;
  assign bpl1_ca02h = NP'(low32(32'(pf_v_ca02h)));
  logic [WPL-1:0] bpl_ca02h;
  assign bpl_ca02h = WPL'(enc32(32'(bpl1_ca02h)));

  // ---- option D probe: V and the eligibility as flops
  logic [NW-1:0] htd_dv_ca02h ;
  logic [NW-1:0] hts_dv_ca02h ;
  logic [NW-1:0] htm_dv_ca02h ;
  logic [NW-1:0] hkd_dv_ca02h ;
  logic [NW-1:0] hke_dv_ca02h ;
  logic [NW-1:0] had_dv_ca02h ;
  logic [NW-1:0] qsf_dv_ca02h ;
  logic [NW-1:0] qspk_dv_ca02h ;
  logic [NW-1:0] qspd_dv_ca02h ;
  logic [NW-1:0] qsr_dv_ca02h ;
  logic [NW-1:0] qsd_dv_ca02h ;
  logic [NW-1:0] qsdx_dv_ca02h ;
  logic [NW-1:0] hfrf_dv_ca02h ;
  logic [WT1-1:0] ct1_v_dv_ca02h [NW];
  logic [WPL-1:0] cpl_v_dv_ca02h [NW];
  logic [NW-1:0] cprv_v_dv_ca02h ;
  logic [NW-1:0] cfp_v_dv_ca02h ;
  logic [NW-1:0] cap_v_dv_ca02h ;
  logic [NW-1:0] cbp_v_dv_ca02h ;
  assign hbd_en_ca02h = (|cbp_v_dv_ca02h) | (|hbd_q_ca02h) | rst_r02h;   // step 136, 161
  logic [NW-1:0] cd0_v_dv_ca02h ;
  logic [NW-1:0] rdl_dv_ca02h ;
  logic [NW-1:0] rdy_v_dv_ca02h ;
  logic [NT-1:0] t1v_v_dv_ca02h ;
  logic [NS-1:0] srt_v_dv_ca02h ;
  logic [NS-1:0] ssf_v_dv_ca02h ;
  logic [1:0] sag_v_dv_ca02h [NS];
  logic  eac_dv_ca02h ;
  logic [2:0] mgc0_dv_ca02h ;
  logic [2:0] mgc1_dv_ca02h ;
  logic  migx_dv_ca02h ;
  logic [NW-1:0] isf_dv_ca02h ;
  logic [NW-1:0] isq_dv_ca02h ;
  logic [NW-1:0] isa_dv_ca02h ;
  (* keep *) logic [NW-1:0] live_dv_ca02h ;
  (* keep *) logic [NW-1:0] clive_q_ca02h;   // clive's copy (NGD-7)
  logic  wanted_dv_ca02h ;
  logic [NS-1:0] sfc_dv_ca02h ;
  logic  dir0_dv_ca02h ;
  logic [NW-1:0] eqb_dv_ca02h ;
  logic [NW-1:0] epb_dv_ca02h ;
  logic [NW-1:0] eob_dv_ca02h ;
  logic [NW-1:0] dvr_en_ca02h;   // a row's copies: with the row, and through reset
  assign dvr_en_ca02h = {NW{rst_r02h}} | row_en_ca02h;
  for (genvar c = 0; c < NW; c++) begin : g_dvr
    `CCV_ASSERT(dvr_rst, !rst_r02h || (ct1_v_ca02h[c] == '0 && cpl_v_ca02h[c] == '0 && crst_v_ca02h[c] == '0 && cprv_v_ca02h[c] == '0 && cfp_v_ca02h[c] == '0 && cap_v_ca02h[c] == '0 && cbp_v_ca02h[c] == '0 && cd0_v_ca02h[c] == '0 && rdy_v_ca02h[c] == '0 && isf_ca02h[c] == 1'b1 && isq_ca02h[c] == '0 && isa_ca02h[c] == '0 && live_ca02h[c] == '0 && epb_ca02h[c] == '0 && eob_ca02h[c] == '0))
    always_ff @(posedge rau_core_clk) begin
      if (rst_r02h) begin   // step 147: V's reset values
        ct1_v_dv_ca02h[c] <= '0;
        cpl_v_dv_ca02h[c] <= '0;
        cprv_v_dv_ca02h[c] <= '0;
        cfp_v_dv_ca02h[c] <= '0;
        cap_v_dv_ca02h[c] <= '0;
        cbp_v_dv_ca02h[c] <= '0;
        cd0_v_dv_ca02h[c] <= '0;
        rdy_v_dv_ca02h[c] <= '0;
        isf_dv_ca02h[c] <= 1'b1;
        isq_dv_ca02h[c] <= '0;
        isa_dv_ca02h[c] <= '0;
        live_dv_ca02h[c] <= '0;
        clive_q_ca02h[c] <= '0;
        epb_dv_ca02h[c] <= '0;
        eob_dv_ca02h[c] <= '0;
      end else if (row_en_ca02h[c]) begin
        ct1_v_dv_ca02h[c] <= ct1_v_ca02h[c];
        cpl_v_dv_ca02h[c] <= cpl_v_ca02h[c];
        cprv_v_dv_ca02h[c] <= cprv_v_ca02h[c];
        cfp_v_dv_ca02h[c] <= cfp_v_ca02h[c];
        cap_v_dv_ca02h[c] <= cap_v_ca02h[c];
        cbp_v_dv_ca02h[c] <= cbp_v_ca02h[c];
        cd0_v_dv_ca02h[c] <= cd0_v_ca02h[c];
        rdy_v_dv_ca02h[c] <= rdy_v_ca02h[c];
        isf_dv_ca02h[c] <= isf_ca02h[c];
        isq_dv_ca02h[c] <= isq_ca02h[c];
        isa_dv_ca02h[c] <= isa_ca02h[c];
        live_dv_ca02h[c] <= live_ca02h[c];
        clive_q_ca02h[c] <= live_ca02h[c];
        epb_dv_ca02h[c] <= epb_ca02h[c];
        eob_dv_ca02h[c] <= eob_ca02h[c];
      end
    end
  end
  logic htddv_en_ca02h;
  assign htddv_en_ca02h = |(htd_ca02h ^ htd_dv_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (htddv_en_ca02h) htd_dv_ca02h <= htd_ca02h;
  end
  logic htsdv_en_ca02h;
  assign htsdv_en_ca02h = |(hts_ca02h ^ hts_dv_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (htsdv_en_ca02h) hts_dv_ca02h <= hts_ca02h;
  end
  logic htmdv_en_ca02h;
  assign htmdv_en_ca02h = |(htm_ca02h ^ htm_dv_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (htmdv_en_ca02h) htm_dv_ca02h <= htm_ca02h;
  end
  logic hkddv_en_ca02h;
  assign hkddv_en_ca02h = |(hkd_ca02h ^ hkd_dv_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (hkddv_en_ca02h) hkd_dv_ca02h <= hkd_ca02h;
  end
  logic hkedv_en_ca02h;
  assign hkedv_en_ca02h = |(hke_ca02h ^ hke_dv_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (hkedv_en_ca02h) hke_dv_ca02h <= hke_ca02h;
  end
  logic haddv_en_ca02h;
  assign haddv_en_ca02h = |(had_ca02h ^ had_dv_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (haddv_en_ca02h) had_dv_ca02h <= had_ca02h;
  end
  logic qsfdv_en_ca02h;
  assign qsfdv_en_ca02h = |(qsf_ca02h ^ qsf_dv_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (qsfdv_en_ca02h) qsf_dv_ca02h <= qsf_ca02h;
  end
  logic qspkdv_en_ca02h;
  assign qspkdv_en_ca02h = |(qspk_ca02h ^ qspk_dv_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (qspkdv_en_ca02h) qspk_dv_ca02h <= qspk_ca02h;
  end
  logic qspddv_en_ca02h;
  assign qspddv_en_ca02h = |(qspd_ca02h ^ qspd_dv_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (qspddv_en_ca02h) qspd_dv_ca02h <= qspd_ca02h;
  end
  logic qsrdv_en_ca02h;
  assign qsrdv_en_ca02h = |(qsr_ca02h ^ qsr_dv_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (qsrdv_en_ca02h) qsr_dv_ca02h <= qsr_ca02h;
  end
  logic qsddv_en_ca02h;
  assign qsddv_en_ca02h = |(qsd_ca02h ^ qsd_dv_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (qsddv_en_ca02h) qsd_dv_ca02h <= qsd_ca02h;
  end
  logic qsdxdv_en_ca02h;
  assign qsdxdv_en_ca02h = |(qsdx_ca02h ^ qsdx_dv_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (qsdxdv_en_ca02h) qsdx_dv_ca02h <= qsdx_ca02h;
  end
  logic hfrfdv_en_ca02h;
  assign hfrfdv_en_ca02h = |(hfrf_ca02h ^ hfrf_dv_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (hfrfdv_en_ca02h) hfrf_dv_ca02h <= hfrf_ca02h;
  end
  logic rdldv_en_ca02h;
  assign rdldv_en_ca02h = |(rdl_ca02h ^ rdl_dv_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (rdldv_en_ca02h) rdl_dv_ca02h <= rdl_ca02h;
  end
  logic t1_en_ca02h;
  always_ff @(posedge rau_core_clk) begin   // step 165: as t1v_q, in t1's gate
    if (rst_r02h) t1v_v_dv_ca02h <= '0;
    else if (t1_en_ca02h) t1v_v_dv_ca02h <= t1v_v_ca02h;
  end
  logic srtvdv_en_ca02h;   // with its register, and through reset
  logic slr_en_ca02h;
  assign srtvdv_en_ca02h = rst_r02h | slr_en_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (srtvdv_en_ca02h) srt_v_dv_ca02h <= srt_v_ca02h;
  end
  logic ssfvdv_en_ca02h;   // with its register, and through reset
  assign ssfvdv_en_ca02h = rst_r02h | slr_en_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (ssfvdv_en_ca02h) ssf_v_dv_ca02h <= ssf_v_ca02h;
  end
  logic sag_vdv_en_ca02h;
  always_comb begin
    sag_vdv_en_ca02h = 1'b0;
    sag_vdv_en_ca02h = rtfa_ca02h | ekev_q_ca02h;   // step 148
    for (int k = 0; k < NS; k++) sag_vdv_en_ca02h |= sag_q_ca02h[k] != sag_v_dv_ca02h[k];
  end
  always_ff @(posedge rau_core_clk) begin
    if (sag_vdv_en_ca02h) for (int k = 0; k < NS; k++) sag_v_dv_ca02h[k] <= sag_v_ca02h[k];
  end
  `CCV_ASSERT(sagv_cover, rst_r02h || !((|rtf_ca02h) || (|rtk_ca02h)) || rtfa_ca02h || ekev_q_ca02h)
  always_ff @(posedge rau_core_clk) eac_dv_ca02h <= eac_ca02h;
  always_ff @(posedge rau_core_clk) mgc0_dv_ca02h <= mgc0_ca02h;
  always_ff @(posedge rau_core_clk) mgc1_dv_ca02h <= mgc1_ca02h;
  always_ff @(posedge rau_core_clk) migx_dv_ca02h <= migx_ca02h;
  always_ff @(posedge rau_core_clk) wanted_dv_ca02h <= wanted_ca02h;
  logic sfcdv_en_ca02h;   // with its register, and through reset
  logic sl_en_ca02h;
  assign sfcdv_en_ca02h = rst_r02h | sl_en_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (sfcdv_en_ca02h) sfc_dv_ca02h <= sfc_ca02h;
  end
  always_ff @(posedge rau_core_clk) dir0_dv_ca02h <= dir0_ca02h;
  logic eqbdv_en_ca02h;   // with its register, and through reset
  logic rowany_ca02h;   // step 137: within |row_en, from flops
  assign rowany_ca02h = hacd_q_ca02h | eaov_q_ca02h | haca_q_ca02h | hbda_q_ca02h | hd0a_q_ca02h |   // step 139
                        htda_q_ca02h | htsa_q_ca02h | htma_q_ca02h | htra_q_ca02h | (|hty_q_ca02h) |
                        ekdv_q_ca02h | ekev_q_ca02h | aev_q_ca02h;
  `CCV_ASSERT(rowany_cover, rst_r02h || !(|row_en_ca02h) || rowany_ca02h)
  assign eqbdv_en_ca02h = rst_r02h | rowany_ca02h | sl_en_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (eqbdv_en_ca02h) eqb_dv_ca02h <= eqb_ca02h;
  end
  // ======== the cycle's decisions, on V ======================================
  // the fallback's victim, after the flops (step 73): a tier-1 slot's ACTIVE
  // bit is its occupant's ACTIVE flop
  logic [NT-1:0] t1a_ca02h, fbe_ca02h, fbv1_ca02h;
  always_comb begin
    for (int u = 0; u < NT; u++) begin
      t1a_ca02h[u] = |(t1h_q_ca02h[u] & isa_dv_ca02h);
      fbe_ca02h[u] = t1v_v_dv_ca02h[u] & t1k_q_ca02h[u] & t1a_ca02h[u];
    end
    for (int u = 0; u < NT; u++) begin
      fbv1_ca02h[u] = fbe_ca02h[u];
      for (int v = 0; v < NT; v++)
        if (v != u && fbe_ca02h[v] && t1o_q_ca02h[u][v]) fbv1_ca02h[u] = 1'b0;
    end
  end
  logic [NW-1:0]  fbvc_ca02h;              // the victim's context, one-hot
  logic [WT1-1:0] fbvu_ca02h;              // and its tier-1 slot
  always_comb begin
    fbvc_ca02h = '0; fbvu_ca02h = '0;
    for (int u = 0; u < NT; u++) begin
      fbvc_ca02h = fbvc_ca02h | ({NW{fbv1_ca02h[u]}} & t1h_q_ca02h[u]);
      if (fbv1_ca02h[u]) fbvu_ca02h = fbvu_ca02h | WT1'(u);
    end
  end

  logic [NW-1:0] tgsd_ca02h;
  assign tgsd_ca02h = tgo_q_ca02h;
  `CCV_ASSERT(tgo_onehot, !tgv_q_ca02h || tgo_q_ca02h == (NW'(1) << tgw_q_ca02h))
  logic [NW-1:0] fpn_ca02h;   // D:now
  assign fpn_ca02h = cfp_v_ca02h;
  // the trigger's ACTIVE warp meets a demote or a free only: ACTIVE is entered
  // by an activate or a pick (their own events, a cycle later) or a refused
  // drained from DEMOTING (C1); no activate, pick, bind or dir-0 source is
  // ACTIVE or DEMOTING
  logic          tgif_ca02h;
  assign tgif_ca02h = ifk_q_ca02h[tgw_q_ca02h] | (ifv_ca02h[0] & (ifi_q_ca02h[0] == tgw_q_ca02h)) |
                             (ifv_ca02h[1] & (ifi_q_ca02h[1] == tgw_q_ca02h));
  `CCV_ASSERT(ifp_isa, !isa_dv_ca02h[tgw_q_ca02h] || tgif_ca02h == ifm_q_ca02h[tgw_q_ca02h])
  logic [NW-1:0] fps_ca02h;   // D:now: an ACTIVE context's cfp_v, none of its decisions in flight
  assign fps_ca02h = (cfp_q_ca02h | (hts_ca02h & ~(htd_ca02h & {NW{!etdr_q_ca02h}})) | (htm_ca02h & {NW{!etmd_q_ca02h}})) &   // D:now
                               ~(hkd_ca02h | hke_ca02h | had_ca02h);
  `CCV_ASSERT(fps_rows, ((fps_ca02h ^ fpn_ca02h) & isa_dv_ca02h & ~ifm_q_ca02h) == '0)
  `CCV_ASSERT(tfp_rows, !(isa_dv_ca02h[tgw_q_ca02h] && !tgif_ca02h) || fps_ca02h[tgw_q_ca02h] == fpn_ca02h[tgw_q_ca02h])
  logic          tad_ca02h;
  assign tad_ca02h = (|(tgsd_ca02h & isa_dv_ca02h & ~fps_ca02h)) & !tgif_ca02h;
  logic [NT-1:0] t1hok_ca02h;
  logic [NT-1:0] fbbo_ca02h;
  logic [NT-1:0]  fbbad_ca02h;
  for (genvar u = 0; u < NT; u++) begin : g_t1hok
    assign t1hok_ca02h[u] = (t1h_q_ca02h[u] & (t1h_q_ca02h[u] - NW'(1))) == '0;
    assign fbbo_ca02h[u] = (|(t1h_q_ca02h[u] & (ifk_q_ca02h | fps_ca02h))) |
                           ((|t1h_q_ca02h[u]) & ifhas(ifv_ca02h, ifi_q_ca02h, cid_ca02h[u]));
  end
  `CCV_ASSERT(t1h_oh, &t1hok_ca02h)
  `CCV_ASSERT(fbbad_fps, fbbad_ca02h == fbbo_ca02h)   // a warp decided last cycle is not ACTIVE now
  logic          tcrstd_ca02h;
  assign tcrstd_ca02h = |(tgsd_ca02h & crst_q_ca02h);   // step 155: crst_q is the dv copy
  logic          tprvd_ca02h;
  assign tprvd_ca02h = |(tgsd_ca02h & cprv_v_dv_ca02h);
  // the WAIT trigger (kind 4): stalled with waiting, not mlc; the fallback mode's trigger is kind 0
  assign tk4_ca02h = tk4_q_ca02h;
  logic          twnc_ca02h;   // no competitor: declined, not counted
  assign twnc_ca02h = tk4_q_ca02h & !wanted_dv_ca02h;
  logic          tc1d_ca02h;
  assign tc1d_ca02h = tpk_q_ca02h & tcrstd_ca02h & !tprvd_ca02h & (pt_ca01h != '0) & (tgr_q_ca02h < pt_ca01h);
  logic          tnwd_ca02h;
  assign tnwd_ca02h = (SWAP | tprvd_ca02h) & !wanted_dv_ca02h;
  // option D: each lowest-pending pick steps past the last cycle's choice,
  // which V(t-1) still holds (its event flop)
  logic [NS-1:0] sfq_q_ca02h;
  logic [NP-1:0] lpl_q_ca02h;
  // free-pending meets a free only: the demote checks fpn now (tad, fbbad);
  // free-pending is set by an exit in ACTIVE, a refused drained in DEMOTED-
  // EXITED, a dir-0 done in PARKING with no bind- or dir-0-pending (C1, C3),
  // none of which an activate (RESTORING), pick (QUEUED, PARKED), bind or dir-0
  // source (PARKING with bind- or dir-0-pending) can take
  logic [NW-1:0] cfpx_ca02h;
  assign cfpx_ca02h = cfp_v_dv_ca02h & ~imfr_ca02h;
  always_comb
    for (int s = 0; s < NS; s++) begin
      rfs_ca02h[s]  = aocr_q_ca02h[0] & (|(memq_ca02h[s] & cfpx_ca02h));   // step 151
      roth_ca02h[s] = |(memq_ca02h[s] & liveq_ca02h & ~hfrf_ca02h & ~cfpx_ca02h);   // step 152
    end
  assign rtfp_v_ca02h = (|(rfs_ca02h & ~roth_ca02h)) | ekev_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (hfr_en_ca02h) rtfp_q_ca02h <= rtfp_v_ca02h;
  end
`ifdef CCV_MUT_RTFP_LATE   // control: the flag a cycle late fires rtfp_cover
  logic rtfp_l_ca02h;
  always_ff @(posedge rau_core_clk) rtfp_l_ca02h <= rtfp_q_ca02h;
  assign rtfa_ca02h = rtfp_l_ca02h;
`else
  assign rtfa_ca02h = rtfp_q_ca02h;
`endif
  `CCV_ASSERT(rtfp_cover, rst_r02h || !(|rtf_ca02h) || rtfa_ca02h)
  `CCV_ASSERT(ifp_cfp, (cfp_v_dv_ca02h & imfr_ca02h) == (cfp_v_dv_ca02h & ifm_q_ca02h))
  // activate-pending meets an activate only: set only by a dir-1 done in
  // RESTORING (C3), and no other kind's source is RESTORING
`ifdef CCV_MUT_AC_ON_FREE   // run-rtl.sh's mutant (re:WI-67 (2)): the activate set takes the free-pending too
  logic [NW-1:0] acs_ca02h;
  assign acs_ca02h = cap_v_dv_ca02h | cfp_v_dv_ca02h;
`else
  logic [NW-1:0] acs_ca02h;
  assign acs_ca02h = cap_v_dv_ca02h;
`endif
  logic [NW-1:0] capx2_ca02h;
  assign capx2_ca02h = acs_ca02h & ~imac_ca02h;
  `CCV_ASSERT(ifp_cap, (acs_ca02h & imac_ca02h) == (acs_ca02h & ifm_q_ca02h))
  logic          cfpa_ca02h;
  assign cfpa_ca02h = |cfpx_ca02h;
  logic          capa_ca02h;
  assign capa_ca02h = |capx2_ca02h;
  logic [NW-1:0] fpk1_ca02h;
  assign fpk1_ca02h = low32(cfpx_ca02h);
  logic [NW-1:0] apk1_ca02h;   // AC's candidate, before its grant
  assign apk1_ca02h = low32(capx2_ca02h);
  // credit counts at the cycle's start: [0] one or more, [1] two or more
  // option D: from the rows (they hold V(t-1)), not registered from V
  logic [NP-1:0]  bplr1_ca02h;
  assign bplr1_ca02h = NP'(low32(32'(pf_q_ca02h & ~lpl_q_ca02h)));
  logic [WPL-1:0] bplr_ca02h;
  assign bplr_ca02h = WPL'(enc32(32'(bplr1_ca02h)));
  logic           plokr_ca02h;
  assign plokr_ca02h = pfc_q_ca02h > prs_q_ca02h;
  logic           tc0r_ca02h;
  assign tc0r_ca02h = (tgl_q_ca02h | (DEMOTE == 1)) & !EVICT & (DEMOTE != 1) & !(unx_q_ca02h > (WW+1)'(NT)) & !(tgm_q_ca02h >= WMO'(MOT));


  // ---- the kill as this module sees it: kv's cycle, its own mask (kkind:
  // fault every live context, machine check all; host: kph of each context's
  // grid); from the capture, kmask_c
  logic          killing_ca01h;
  assign killing_ca01h = kv_ca01h | kwait_ca01h | kend_ca01h;
  logic [NS-1:0] shit_ca02h;
  always_comb begin
    for (int s = 0; s < NS; s++) shit_ca02h[s] = kph_ca01h[sgr_q_ca02h[s]];
    for (int c = 0; c < NW; c++)
      kin_ca02h[c] = kv_ca01h ? (live_dv_ca02h[c] & ((kkind_ca01h != 3'b000) | kph_ca01h[cgr_q_ca02h[c]]))
                              : ((kwait_ca01h | kend_ca01h) & kmask_c_ca01h[c]);
  end

  // ---- 1. the pairs already started: fet_launch a cycle after its launch,
  // the dir-1 trio a cycle after its restore-allocate
  logic [NW-1:0] xqk_q_ca02h;
  logic fnv_ca02h;   // == the last cycle's pkl
  assign fnv_ca02h = |(hpk_q_ca02h & xqk_q_ca02h);
  assign d1v_ca02h = d1v_q_ca02h;
  logic fnv2_q_ca02h;
  always_ff @(posedge rau_core_clk) fnv2_q_ca02h <= fnv_ca02h;
  logic fl_w_ca02h;
  assign fl_w_ca02h = fnv2_q_ca02h;

  // ---- 2. demotion: the trigger (tryDemote)
  logic          cr5_ca02h;
  assign cr5_ca02h = dmcr_q_ca02h[0] & sycr_q_ca02h[0] & rmcr_q_ca02h[0] & fmcr_q_ca02h[0] & pmcr_q_ca02h[0];
  logic [1:0] bu_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) bu_q_ca02h <= '0;
    else bu_q_ca02h <= bu_ca01h;
  end
  // the decisions' migrating count: the view's, with last cycle's demote and restore
  logic [2:0]    mgn0_ca02h;
  assign mgn0_ca02h = mgc0_dv_ca02h + 3'(edmv_q_ca02h) + 3'(d1v_q_ca02h);
  logic [2:0]    mgn1_ca02h;
  assign mgn1_ca02h = mgc1_dv_ca02h + 3'(edmv_q_ca02h) + 3'(d1v_q_ca02h);
  logic          capn_ca02h;
  assign capn_ca02h = migx_dv_ca02h ? (CONC ? (mgn1_ca02h >= 3'(MIG_MAX)) : (mgn1_ca02h != 3'd0))
                                         : (CONC ? (mgn0_ca02h >= 3'(MIG_MAX)) : (mgn0_ca02h != 3'd0));
  assign trig_ca02h = tgv_q_ca02h & (DEMOTE != 2) & !bu_q_ca02h[0];
  logic          tkp_ca02h;   // tk_ok less tad
  assign tkp_ca02h = trig_ca02h & !killing_ca01h & !dead_ca01h;
  logic          tk_ok_ca02h;
  assign tk_ok_ca02h = tkp_ca02h & tad_ca02h;
  logic [5:0]   dtp_ca02h;   // the reason a trigger takes, before tad
  logic         dmdp_ca02h;  // the demote, before tad
  always_comb begin
    dtp_ca02h = '0;
    dmdp_ca02h = 1'b0;
    if (kpf_ca01h)        dtp_ca02h[5] = tkp_ca02h;   // readers AND tkp: tkp here only tags the stage
    else if (capn_ca02h)  dtp_ca02h[4] = 1'b1;
    else if (!plokr_ca02h) dtp_ca02h[3] = 1'b1;
    else if (tc0r_ca02h)   dtp_ca02h[0] = 1'b1;
`ifndef CCV_MUT_WAIT_NO_COMP   // run-rtl.sh's mutant (control wait-no-competitor-demotes)
    else if (twnc_ca02h)   ;   // WAIT with no warp in the ready order: no send, no count
`endif
    else if (tc1d_ca02h)   dtp_ca02h[1] = 1'b1;
    else if (tnwd_ca02h)   ;   // only when a warp waits: no send, no count
    else if (!cr5_ca02h)  dtp_ca02h[2] = 1'b1;
    else                  dmdp_ca02h = 1'b1;
  end
  logic [1:0]   dct_ca02h [6];
  always_comb begin
    for (int i = 0; i < 6; i++) dct_ca02h[i] = {1'b0, tad_ca02h & (tkp_ca02h & dtp_ca02h[i])};
    if (trig_ca02h && (killing_ca01h || dead_ca01h)) dct_ca02h[5] = 2'd1;
  end
  assign dmdt_ca02h = tad_ca02h & (tkp_ca02h & dmdp_ca02h);

  // ---- 2b. the fallback (decideFallback): the victim, the oldest rank among
  // ACTIVE tier-1 warps with no free pending
  assign fbpot_ca02h = FALLBACK & (DEMOTE != 2) & fbwv_q_ca02h & !fbf_q_ca02h;
  // the victim can go: one ACTIVE, neither exiting nor in flight
  // per tier-1 slot: its context in flight or exiting, and its CTA slot
  logic [WSL-1:0] ctu_ca02h [NT];
  always_comb begin
    for (int u = 0; u < NT; u++) begin
      fbbad_ca02h[u] = (|(t1h_q_ca02h[u] & ifk_q_ca02h)) |
                       (((|(t1h_q_ca02h[u] & (cfp_q_ca02h | (hts_ca02h & ~htd_ca02h)))) |   // D:now
                         (etdr_q_ca02h & (|(t1h_q_ca02h[u] & hts_ca02h))) |   // D:now
                         (!etmd_q_ca02h & (|(t1h_q_ca02h[u] & htm_ca02h)))) &   // D:now
                        !((ekdv_q_ca02h & (|(t1h_q_ca02h[u] & km_q_ca02h))) |
                          (ekev_q_ca02h & (|(t1h_q_ca02h[u] & km_q_ca02h & ~qsf_ca02h))) |   // D:now
                          (aev_q_ca02h & (|(t1h_q_ca02h[u] & am_q_ca02h))))) |
                       ((|t1h_q_ca02h[u]) & ifhas(ifv_ca02h, ifi_q_ca02h, cid_ca02h[u]));
      ctu_ca02h[u] = '0;
      for (int c = 0; c < NW; c++) if (t1h_q_ca02h[u][c]) ctu_ca02h[u] = ctu_ca02h[u] | ccta_q_ca02h[c];
    end
  end
  logic [NT-1:0] fbbad_k1_ca02h, fbbad_k0_ca02h;   // step 168: fbbad with ekev tied
  always_comb
    for (int u = 0; u < NT; u++) begin
      fbbad_k1_ca02h[u] = (|(t1h_q_ca02h[u] & km_q_ca02h)) |
                       (((|(t1h_q_ca02h[u] & (cfp_q_ca02h | (hts_ca02h & ~htd_ca02h)))) |   // D:now
                         (etdr_q_ca02h & (|(t1h_q_ca02h[u] & hts_ca02h))) |   // D:now
                         (!etmd_q_ca02h & (|(t1h_q_ca02h[u] & htm_ca02h)))) &   // D:now
                        !((ekdv_q_ca02h & (|(t1h_q_ca02h[u] & km_q_ca02h))) |
                          (1'b1 & (|(t1h_q_ca02h[u] & km_q_ca02h & ~qsf_ca02h))) |   // D:now
                          (aev_q_ca02h & (|(t1h_q_ca02h[u] & am_q_ca02h))))) |
                       ((|t1h_q_ca02h[u]) & ifhas(ifv_ca02h, ifi_q_ca02h, cid_ca02h[u]));
      fbbad_k0_ca02h[u] = (|(t1h_q_ca02h[u] & {NW{1'b0}})) |
                       (((|(t1h_q_ca02h[u] & (cfp_q_ca02h | (hts_ca02h & ~htd_ca02h)))) |   // D:now
                         (etdr_q_ca02h & (|(t1h_q_ca02h[u] & hts_ca02h))) |   // D:now
                         (!etmd_q_ca02h & (|(t1h_q_ca02h[u] & htm_ca02h)))) &   // D:now
                        !((ekdv_q_ca02h & (|(t1h_q_ca02h[u] & km_q_ca02h))) |
                          (1'b0 & (|(t1h_q_ca02h[u] & km_q_ca02h & ~qsf_ca02h))) |   // D:now
                          (aev_q_ca02h & (|(t1h_q_ca02h[u] & am_q_ca02h))))) |
                       ((|t1h_q_ca02h[u]) & ifhas(ifv_ca02h, ifi_q_ca02h, cid_ca02h[u]));
    end
  `CCV_ASSERT(fbbad_k, fbbad_ca02h == (ekev_q_ca02h ? fbbad_k1_ca02h : fbbad_k0_ca02h))
`ifdef CCV_MUT_FB_EXIT_FOREVER   // run-rtl.sh's mutant: once its victim is seen exiting, the fallback waits on it for good
  logic fbxf_q_ca02h;
  logic fbxf_en_ca02h;
  assign fbxf_en_ca02h = !fbwv_q_ca02h | fbf_q_ca02h | (|(fbvc_ca02h & fpn_ca02h));
  always_ff @(posedge rau_core_clk)
    if (rst_r02h) fbxf_q_ca02h <= 1'b0;
    else if (fbxf_en_ca02h) fbxf_q_ca02h <= fbwv_q_ca02h & !fbf_q_ca02h;
  logic          fbvok_ca02h;
  assign fbvok_ca02h = (|fbe_ca02h) & !(|(fbv1_ca02h & fbbad_ca02h)) & !fbxf_q_ca02h;
`else
  logic          fbvok_ca02h;
  assign fbvok_ca02h = ekev_q_ca02h ? ((|fbe_ca02h) & !(|(fbv1_ca02h & fbbad_k1_ca02h))) :   // step 168
                                      ((|fbe_ca02h) & !(|(fbv1_ca02h & fbbad_k0_ca02h)));
`endif
  logic          fbon2_ca02h;
  logic            fbkg_ca01h;     // the fallback's kill guard
`ifdef CCV_MUT_FB_KILLING   // formal #25's control: a fallback decided during a kill
  assign fbkg_ca01h = 1'b1;
`else
  assign fbkg_ca01h = !killing_ca01h;
`endif
  assign fbon2_ca02h = fbpot_ca02h & !bu_q_ca02h[0] & (dt_ca01h != '0) &
                              fbge_q_ca02h & fbkg_ca01h & !dead_ca01h & fbvok_ca02h;
  logic          fbon_ca02h;
  assign fbon_ca02h = !dmdt_ca02h & fbon2_ca02h;
  logic [1:0]   dcf_ca02h [6];
  logic         dmdf_ca02h;
  always_comb begin
    for (int i = 0; i < 6; i++) dcf_ca02h[i] = 2'd0;
    dmdf_ca02h = 1'b0;
    if (fbon_ca02h) begin
      if (kpf_ca01h)        dcf_ca02h[5] = 2'd1;
      else if (capn_ca02h)  dcf_ca02h[4] = 2'd1;
      else if (!plokr_ca02h) dcf_ca02h[3] = 2'd1;
      else if (!cr5_ca02h)  dcf_ca02h[2] = 2'd1;
      else                  dmdf_ca02h = 1'b1;
    end
  end
  logic          dmdk_ca02h;   // dcf's priority, passed
  assign dmdk_ca02h = !kpf_ca01h & !capn_ca02h & plokr_ca02h & cr5_ca02h;
  logic [11:0]   dcsp_ca02h;   // the counts' sums, packed
  // dcsp_ca02h Shannon-expanded on tad_ca02h (shannon.py)
  logic [1:0] dcf_w1_ca02h [6];
  logic [11:0] dcsp_w1_ca02h;
  logic [1:0] dct_w1_ca02h [6];
  logic dmdf_w1_ca02h;
  logic dmdt_w1_ca02h;
  logic fbon_w1_ca02h;
  always_comb begin
    for (int i = 0; i < 6; i++) dct_w1_ca02h[i] = {1'b0, 1'b1 & (tkp_ca02h & dtp_ca02h[i])};
    if (trig_ca02h && (killing_ca01h || dead_ca01h)) dct_w1_ca02h[5] = 2'd1;
  end
  assign dmdt_w1_ca02h = 1'b1 & (tkp_ca02h & dmdp_ca02h);
  assign fbon_w1_ca02h = !dmdt_w1_ca02h & fbon2_ca02h;
  always_comb begin
    for (int i = 0; i < 6; i++) dcf_w1_ca02h[i] = 2'd0;
    dmdf_w1_ca02h = 1'b0;
    if (fbon_w1_ca02h) begin
      if (kpf_ca01h)        dcf_w1_ca02h[5] = 2'd1;
      else if (capn_ca02h)  dcf_w1_ca02h[4] = 2'd1;
      else if (!plokr_ca02h) dcf_w1_ca02h[3] = 2'd1;
      else if (!cr5_ca02h)  dcf_w1_ca02h[2] = 2'd1;
      else                  dmdf_w1_ca02h = 1'b1;
    end
  end
  assign dcsp_w1_ca02h = {2'(dct_w1_ca02h[5]), 2'(dct_w1_ca02h[4]), 2'(dct_w1_ca02h[3]),
                              2'(dct_w1_ca02h[2]), 2'(dct_w1_ca02h[1]), 2'(dct_w1_ca02h[0])};
  logic [1:0] dcf_w0_ca02h [6];
  logic [11:0] dcsp_w0_ca02h;
  logic [1:0] dct_w0_ca02h [6];
  logic dmdf_w0_ca02h;
  logic dmdt_w0_ca02h;
  logic fbon_w0_ca02h;
  always_comb begin
    for (int i = 0; i < 6; i++) dct_w0_ca02h[i] = {1'b0, 1'b0 & (tkp_ca02h & dtp_ca02h[i])};
    if (trig_ca02h && (killing_ca01h || dead_ca01h)) dct_w0_ca02h[5] = 2'd1;
  end
  assign dmdt_w0_ca02h = 1'b0 & (tkp_ca02h & dmdp_ca02h);
  assign fbon_w0_ca02h = !dmdt_w0_ca02h & fbon2_ca02h;
  always_comb begin
    for (int i = 0; i < 6; i++) dcf_w0_ca02h[i] = 2'd0;
    dmdf_w0_ca02h = 1'b0;
    if (fbon_w0_ca02h) begin
      if (kpf_ca01h)        dcf_w0_ca02h[5] = 2'd1;
      else if (capn_ca02h)  dcf_w0_ca02h[4] = 2'd1;
      else if (!plokr_ca02h) dcf_w0_ca02h[3] = 2'd1;
      else if (!cr5_ca02h)  dcf_w0_ca02h[2] = 2'd1;
      else                  dmdf_w0_ca02h = 1'b1;
    end
  end
  assign dcsp_w0_ca02h = {2'(dct_w0_ca02h[5]), 2'(dct_w0_ca02h[4]), 2'(dct_w0_ca02h[3]),
                              2'(dct_w0_ca02h[2]), 2'(dct_w0_ca02h[1]), 2'(dct_w0_ca02h[0])};
  // dcsp_ca02h Shannon-expanded on dead_ca01h (shannon.py)
  logic [1:0] dcf_w0_d1_ca02h [6];
  logic [1:0] dcf_w1_d1_ca02h [6];
  logic [11:0] dcsp_d1_ca02h;
  logic [11:0] dcsp_w0_d1_ca02h;
  logic [11:0] dcsp_w1_d1_ca02h;
  logic [1:0] dct_w0_d1_ca02h [6];
  logic [1:0] dct_w1_d1_ca02h [6];
  logic dmdf_w0_d1_ca02h;
  logic dmdf_w1_d1_ca02h;
  logic dmdp_d1_ca02h;
  logic dmdt_w0_d1_ca02h;
  logic dmdt_w1_d1_ca02h;
  logic [5:0] dtp_d1_ca02h;
  logic fbon2_d1_ca02h;
  logic fbon_w0_d1_ca02h;
  logic fbon_w1_d1_ca02h;
  logic tkp_d1_ca02h;
  assign tkp_d1_ca02h = trig_ca02h & !killing_ca01h & !1'b1;
  always_comb begin
    dtp_d1_ca02h = '0;
    dmdp_d1_ca02h = 1'b0;
    if (kpf_ca01h)        dtp_d1_ca02h[5] = tkp_d1_ca02h;
    else if (capn_ca02h)  dtp_d1_ca02h[4] = 1'b1;
    else if (!plokr_ca02h) dtp_d1_ca02h[3] = 1'b1;
    else if (tc0r_ca02h)   dtp_d1_ca02h[0] = 1'b1;
`ifndef CCV_MUT_WAIT_NO_COMP
    else if (twnc_ca02h)   ;
`endif
    else if (tc1d_ca02h)   dtp_d1_ca02h[1] = 1'b1;
    else if (tnwd_ca02h)   ;
    else if (!cr5_ca02h)  dtp_d1_ca02h[2] = 1'b1;
    else                  dmdp_d1_ca02h = 1'b1;
  end
  assign fbon2_d1_ca02h = fbpot_ca02h & !bu_q_ca02h[0] & (dt_ca01h != '0) &
                              fbge_q_ca02h & fbkg_ca01h & !1'b1 & fbvok_ca02h;
  always_comb begin
    for (int i = 0; i < 6; i++) dct_w1_d1_ca02h[i] = {1'b0, 1'b1 & (tkp_d1_ca02h & dtp_d1_ca02h[i])};
    if (trig_ca02h && (killing_ca01h || 1'b1)) dct_w1_d1_ca02h[5] = 2'd1;
  end
  assign dmdt_w1_d1_ca02h = 1'b1 & (tkp_d1_ca02h & dmdp_d1_ca02h);
  assign fbon_w1_d1_ca02h = !dmdt_w1_d1_ca02h & fbon2_d1_ca02h;
  always_comb begin
    for (int i = 0; i < 6; i++) dcf_w1_d1_ca02h[i] = 2'd0;
    dmdf_w1_d1_ca02h = 1'b0;
    if (fbon_w1_d1_ca02h) begin
      if (kpf_ca01h)        dcf_w1_d1_ca02h[5] = 2'd1;
      else if (capn_ca02h)  dcf_w1_d1_ca02h[4] = 2'd1;
      else if (!plokr_ca02h) dcf_w1_d1_ca02h[3] = 2'd1;
      else if (!cr5_ca02h)  dcf_w1_d1_ca02h[2] = 2'd1;
      else                  dmdf_w1_d1_ca02h = 1'b1;
    end
  end
  assign dcsp_w1_d1_ca02h = {2'(dct_w1_d1_ca02h[5]), 2'(dct_w1_d1_ca02h[4]), 2'(dct_w1_d1_ca02h[3]),
                              2'(dct_w1_d1_ca02h[2]), 2'(dct_w1_d1_ca02h[1]), 2'(dct_w1_d1_ca02h[0])};
  always_comb begin
    for (int i = 0; i < 6; i++) dct_w0_d1_ca02h[i] = {1'b0, 1'b0 & (tkp_d1_ca02h & dtp_d1_ca02h[i])};
    if (trig_ca02h && (killing_ca01h || 1'b1)) dct_w0_d1_ca02h[5] = 2'd1;
  end
  assign dmdt_w0_d1_ca02h = 1'b0 & (tkp_d1_ca02h & dmdp_d1_ca02h);
  assign fbon_w0_d1_ca02h = !dmdt_w0_d1_ca02h & fbon2_d1_ca02h;
  always_comb begin
    for (int i = 0; i < 6; i++) dcf_w0_d1_ca02h[i] = 2'd0;
    dmdf_w0_d1_ca02h = 1'b0;
    if (fbon_w0_d1_ca02h) begin
      if (kpf_ca01h)        dcf_w0_d1_ca02h[5] = 2'd1;
      else if (capn_ca02h)  dcf_w0_d1_ca02h[4] = 2'd1;
      else if (!plokr_ca02h) dcf_w0_d1_ca02h[3] = 2'd1;
      else if (!cr5_ca02h)  dcf_w0_d1_ca02h[2] = 2'd1;
      else                  dmdf_w0_d1_ca02h = 1'b1;
    end
  end
  assign dcsp_w0_d1_ca02h = {2'(dct_w0_d1_ca02h[5]), 2'(dct_w0_d1_ca02h[4]), 2'(dct_w0_d1_ca02h[3]),
                              2'(dct_w0_d1_ca02h[2]), 2'(dct_w0_d1_ca02h[1]), 2'(dct_w0_d1_ca02h[0])};
  assign dcsp_d1_ca02h = tad_ca02h ? dcsp_w1_d1_ca02h : dcsp_w0_d1_ca02h;
  logic [1:0] dcf_w0_d0_ca02h [6];
  logic [1:0] dcf_w1_d0_ca02h [6];
  logic [11:0] dcsp_d0_ca02h;
  logic [11:0] dcsp_w0_d0_ca02h;
  logic [11:0] dcsp_w1_d0_ca02h;
  logic [1:0] dct_w0_d0_ca02h [6];
  logic [1:0] dct_w1_d0_ca02h [6];
  logic dmdf_w0_d0_ca02h;
  logic dmdf_w1_d0_ca02h;
  logic dmdp_d0_ca02h;
  logic dmdt_w0_d0_ca02h;
  logic dmdt_w1_d0_ca02h;
  logic [5:0] dtp_d0_ca02h;
  logic fbon2_d0_ca02h;
  logic fbon_w0_d0_ca02h;
  logic fbon_w1_d0_ca02h;
  logic tkp_d0_ca02h;
  assign tkp_d0_ca02h = trig_ca02h & !killing_ca01h & !1'b0;
  always_comb begin
    dtp_d0_ca02h = '0;
    dmdp_d0_ca02h = 1'b0;
    if (kpf_ca01h)        dtp_d0_ca02h[5] = tkp_d0_ca02h;
    else if (capn_ca02h)  dtp_d0_ca02h[4] = 1'b1;
    else if (!plokr_ca02h) dtp_d0_ca02h[3] = 1'b1;
    else if (tc0r_ca02h)   dtp_d0_ca02h[0] = 1'b1;
`ifndef CCV_MUT_WAIT_NO_COMP
    else if (twnc_ca02h)   ;
`endif
    else if (tc1d_ca02h)   dtp_d0_ca02h[1] = 1'b1;
    else if (tnwd_ca02h)   ;
    else if (!cr5_ca02h)  dtp_d0_ca02h[2] = 1'b1;
    else                  dmdp_d0_ca02h = 1'b1;
  end
  assign fbon2_d0_ca02h = fbpot_ca02h & !bu_q_ca02h[0] & (dt_ca01h != '0) &
                              fbge_q_ca02h & fbkg_ca01h & !1'b0 & fbvok_ca02h;
  always_comb begin
    for (int i = 0; i < 6; i++) dct_w1_d0_ca02h[i] = {1'b0, 1'b1 & (tkp_d0_ca02h & dtp_d0_ca02h[i])};
    if (trig_ca02h && (killing_ca01h || 1'b0)) dct_w1_d0_ca02h[5] = 2'd1;
  end
  assign dmdt_w1_d0_ca02h = 1'b1 & (tkp_d0_ca02h & dmdp_d0_ca02h);
  assign fbon_w1_d0_ca02h = !dmdt_w1_d0_ca02h & fbon2_d0_ca02h;
  always_comb begin
    for (int i = 0; i < 6; i++) dcf_w1_d0_ca02h[i] = 2'd0;
    dmdf_w1_d0_ca02h = 1'b0;
    if (fbon_w1_d0_ca02h) begin
      if (kpf_ca01h)        dcf_w1_d0_ca02h[5] = 2'd1;
      else if (capn_ca02h)  dcf_w1_d0_ca02h[4] = 2'd1;
      else if (!plokr_ca02h) dcf_w1_d0_ca02h[3] = 2'd1;
      else if (!cr5_ca02h)  dcf_w1_d0_ca02h[2] = 2'd1;
      else                  dmdf_w1_d0_ca02h = 1'b1;
    end
  end
  assign dcsp_w1_d0_ca02h = {2'(dct_w1_d0_ca02h[5]), 2'(dct_w1_d0_ca02h[4]), 2'(dct_w1_d0_ca02h[3]),
                              2'(dct_w1_d0_ca02h[2]), 2'(dct_w1_d0_ca02h[1]), 2'(dct_w1_d0_ca02h[0])};
  always_comb begin
    for (int i = 0; i < 6; i++) dct_w0_d0_ca02h[i] = {1'b0, 1'b0 & (tkp_d0_ca02h & dtp_d0_ca02h[i])};
    if (trig_ca02h && (killing_ca01h || 1'b0)) dct_w0_d0_ca02h[5] = 2'd1;
  end
  assign dmdt_w0_d0_ca02h = 1'b0 & (tkp_d0_ca02h & dmdp_d0_ca02h);
  assign fbon_w0_d0_ca02h = !dmdt_w0_d0_ca02h & fbon2_d0_ca02h;
  always_comb begin
    for (int i = 0; i < 6; i++) dcf_w0_d0_ca02h[i] = 2'd0;
    dmdf_w0_d0_ca02h = 1'b0;
    if (fbon_w0_d0_ca02h) begin
      if (kpf_ca01h)        dcf_w0_d0_ca02h[5] = 2'd1;
      else if (capn_ca02h)  dcf_w0_d0_ca02h[4] = 2'd1;
      else if (!plokr_ca02h) dcf_w0_d0_ca02h[3] = 2'd1;
      else if (!cr5_ca02h)  dcf_w0_d0_ca02h[2] = 2'd1;
      else                  dmdf_w0_d0_ca02h = 1'b1;
    end
  end
  assign dcsp_w0_d0_ca02h = {2'(dct_w0_d0_ca02h[5]), 2'(dct_w0_d0_ca02h[4]), 2'(dct_w0_d0_ca02h[3]),
                              2'(dct_w0_d0_ca02h[2]), 2'(dct_w0_d0_ca02h[1]), 2'(dct_w0_d0_ca02h[0])};
  assign dcsp_d0_ca02h = tad_ca02h ? dcsp_w1_d0_ca02h : dcsp_w0_d0_ca02h;
  assign dcsp_ca02h = dead_ca01h ? dcsp_d1_ca02h : dcsp_d0_ca02h;
  assign dmd_ca02h = dmdt_ca02h | (fbon2_ca02h & dmdk_ca02h);
  assign dmx_ca02h = ({NW{dmdt_ca02h}} & tgsd_ca02h) | ({NW{dmdf_ca02h}} & fbvc_ca02h);
  `CCV_ASSERT(dmx_in_dmd, dmd_ca02h || dmx_ca02h == '0)

  // ---- 3. ooe_alloc and syu_alloc (decideAlloc)
  assign afr_ca02h = aocr_q_ca02h[0] & (|(fpk1_ca02h & ~kin_ca02h));
  assign fr1_ca02h = {NW{aocr_q_ca02h[0]}} & fpk1_ca02h & ~kin_ca02h;
  logic          syl_ca02h;                     // (ii): a want reads its own credits
  assign syl_ca02h = sycr_q_ca02h[0];
  logic [NS-1:0] sfx_ca02h;
  assign sfx_ca02h = sfc_dv_ca02h & ~sfq_q_ca02h;
  logic [NS-1:0] sfs1x_ca02h;
  assign sfs1x_ca02h = NS'(low32(32'(sfx_ca02h)));
  logic          wsf_ca02h;
  assign wsf_ca02h = syl_ca02h & (|sfx_ca02h);
  logic          syfr_ca02h;
  assign syfr_ca02h = wsf_ca02h & !dmd_ca02h;
  logic [NW-1:0] apk_ca02h;
  assign apk_ca02h = cap_v_dv_ca02h;
  logic          wac_ca02h;
  assign wac_ca02h = aocr_q_ca02h[0] & syl_ca02h & (|(apk1_ca02h & ~kin_ca02h));
  logic          wfr0_ca02h;   // FR's want, kin-free
  assign wfr0_ca02h = aocr_q_ca02h[0] & cfpa_ca02h;
  assign act_ca02h = wac_ca02h & !wfr0_ca02h & !dmd_ca02h & !wsf_ca02h;
  logic          actx_ca02h;   // act less dmd, for ifv_q[2]
  assign actx_ca02h = wac_ca02h & !wfr0_ca02h & !wsf_ca02h;
  logic          actk_ca02h;
  assign actk_ca02h = aocr_q_ca02h[0] & syl_ca02h & !wfr0_ca02h & !dmd_ca02h & !wsf_ca02h;
  logic [NW-1:0] act1_ca02h;
  // act1_ca02h Shannon-expanded on tad_ca02h (shannon.py)
  logic [NW-1:0] act1_w1_ca02h;
  logic actk_w1_ca02h;
  logic dmd_w1_ca02h;
  assign dmd_w1_ca02h = dmdt_w1_ca02h | (fbon2_ca02h & dmdk_ca02h);
  assign actk_w1_ca02h = aocr_q_ca02h[0] & syl_ca02h & !wfr0_ca02h & !dmd_w1_ca02h & !wsf_ca02h;
  assign act1_w1_ca02h = {NW{actk_w1_ca02h}} & apk1_ca02h & ~kin_ca02h;
  logic [NW-1:0] act1_w0_ca02h;
  logic actk_w0_ca02h;
  logic dmd_w0_ca02h;
  assign dmd_w0_ca02h = dmdt_w0_ca02h | (fbon2_ca02h & dmdk_ca02h);
  assign actk_w0_ca02h = aocr_q_ca02h[0] & syl_ca02h & !wfr0_ca02h & !dmd_w0_ca02h & !wsf_ca02h;
  assign act1_w0_ca02h = {NW{actk_w0_ca02h}} & apk1_ca02h & ~kin_ca02h;
  assign act1_ca02h = tad_ca02h ? act1_w1_ca02h : act1_w0_ca02h;
  assign actx1_ca02h = {NW{aocr_q_ca02h[0] & syl_ca02h & !wfr0_ca02h & !wsf_ca02h}} & apk1_ca02h & ~kin_ca02h;
  // step 139: the h* vectors' one-bit supersets, each in its vector's gate
  always_ff @(posedge rau_core_clk) begin
    if (hac_en_ca02h) haca_q_ca02h <= aocr_q_ca02h[0] & syl_ca02h & !wfr0_ca02h & !wsf_ca02h;
    if (hbd_en_ca02h) begin
      hbda_q_ca02h <= bfnd_ca02h;
      ebdv_q_ca02h <= !rst_r02h & bfnd_ca02h;   // step 161
      mgb_q_ca02h  <= mgb_ca02h;
      ebdp_q_ca02h <= ({$bits(ebdp_q_ca02h){bfnd_ca02h}} & $bits(ebdp_q_ca02h)'(bplr_ca02h)) | ({$bits(ebdp_q_ca02h){!bfnd_ca02h}} & ebdp_q_ca02h);
    end
    if (hd0_en_ca02h) hd0a_q_ca02h <= !d1v_ca02h & mig3_ca02h;
    if (htd_en_ca02h) htda_q_ca02h <= tdr_ca02h;
    if (hts_en_ca02h) htsa_q_ca02h <= tst_ca02h & ex_ca01h;
    if (htm_en_ca02h) htma_q_ca02h <= mdc_ca01h & !ue_ca01h & !dead_ca01h;
    if (htr_en_ca02h) htra_q_ca02h <= mrc_ca01h & !dead_ca01h;
  end
  logic          mcw_ca02h;
  // mcw_ca02h Shannon-expanded on fbvok_ca02h (shannon.py)
  logic dmd_v1_ca02h;
  logic fbon2_v1_ca02h;
  logic mcw_v1_ca02h;
  assign fbon2_v1_ca02h = fbpot_ca02h & !bu_q_ca02h[0] & (dt_ca01h != '0) &
                              fbge_q_ca02h & fbkg_ca01h & !dead_ca01h & 1'b1;
  assign dmd_v1_ca02h = dmdt_ca02h | (fbon2_v1_ca02h & dmdk_ca02h);
  assign mcw_v1_ca02h = (adm_v_ca01h | apq_q_ca02h) & syl_ca02h & mccr_q_ca02h[0] &
                             !dmd_v1_ca02h & !wsf_ca02h & !wac_ca02h;
  logic dmd_v0_ca02h;
  logic fbon2_v0_ca02h;
  logic mcw_v0_ca02h;
  assign fbon2_v0_ca02h = fbpot_ca02h & !bu_q_ca02h[0] & (dt_ca01h != '0) &
                              fbge_q_ca02h & fbkg_ca01h & !dead_ca01h & 1'b0;
  assign dmd_v0_ca02h = dmdt_ca02h | (fbon2_v0_ca02h & dmdk_ca02h);
  assign mcw_v0_ca02h = (adm_v_ca01h | apq_q_ca02h) & syl_ca02h & mccr_q_ca02h[0] &
                             !dmd_v0_ca02h & !wsf_ca02h & !wac_ca02h;
  assign mcw_ca02h = fbvok_ca02h ? mcw_v1_ca02h : mcw_v0_ca02h;

  // ---- 4. the free-slot pick (decideSlot)
  logic          afr0_ca02h;
  assign afr0_ca02h = aocr_q_ca02h[0] & cfpa_ca02h;
  logic          act0_ca02h;   // AC's want (kin-free: pkon is off while killing)
  assign act0_ca02h = aocr_q_ca02h[0] & syl_ca02h & capa_ca02h;
  logic          pkon_ca02h;
  assign pkon_ca02h = !afr0_ca02h & !act0_ca02h & aocr_q_ca02h[0] & !killing_ca01h & !dead_ca01h;
  // A demotion goes first (A5): this cycle's demote counts against the cap
  // (re:WI-65 (4): a want-level AND; the mutant drops it).
`ifdef CCV_MUT_CAP_NO_DEMOTE   // run-rtl.sh's mutant: a restore ignores this cycle's demote
  logic [2:0]    infl0_ca02h, infl1_ca02h;
  assign infl0_ca02h = mgc0_dv_ca02h;
  assign infl1_ca02h = mgc1_dv_ca02h;
  logic          icap0_ca02h;
  assign icap0_ca02h = CONC ? (infl0_ca02h >= 3'(MIG_MAX)) : (infl0_ca02h != 3'd0);
  logic          icap1_ca02h;
  assign icap1_ca02h = CONC ? (infl1_ca02h >= 3'(MIG_MAX)) : (infl1_ca02h != 3'd0);
  logic          icap_ca02h;
  assign icap_ca02h = migx_dv_ca02h ? icap1_ca02h : icap0_ca02h;
`else
  logic [2:0]    mgs_ca02h;
  assign mgs_ca02h = migx_dv_ca02h ? mgn1_ca02h : mgn0_ca02h;
  logic          icpt_ca02h;
  assign icpt_ca02h = (mgs_ca02h != 3'd7) & (CONC ? (mgs_ca02h >= 3'(MIG_MAX - 1)) : 1'b1);
  logic          icap_ca02h;
  assign icap_ca02h = (tgv_q_ca02h | fbpot_ca02h) ? icpt_ca02h : capn_ca02h;
`endif
  logic          rcr_ca02h;
  assign rcr_ca02h = d1v_ca02h ? (rmcr_q_ca02h[1] & fmcr_q_ca02h[1] & pmcr_q_ca02h[1]) : (rmcr_q_ca02h[0] & fmcr_q_ca02h[0] & pmcr_q_ca02h[0]);
  // re:PI-24 (WA rev 174; RAU tab rev 184): the trio's wake, one level from
  // the view: a PARKED context with both readies latched, or the cycle of
  // the direction-1 send it leads. It may lapse (a kill or P takes the
  // warp). A restore-allocate waits until it is CCV_WAKE_LAT - 1 cycles old,
  // so the trio's valid a cycle later trails the rise by CCV_WAKE_LAT.
  logic       wk_q_ca02h;    // the trio's wake level, last cycle
  logic [1:0] wag_q_ca02h;   // its age then, saturating at CCV_WAKE_LAT - 1
  logic          wpnd_ca02h;   // D:now: the latched readies, the state at the cycle's start
  assign wpnd_ca02h = d1v_ca02h | (RESTORE & !bu_q_ca02h[1] & (|(rdl_ca02h & qspd_ca02h)));
  logic    [1:0] wage_ca02h;
  assign wage_ca02h = (wpnd_ca02h & wk_q_ca02h) ? ((wag_q_ca02h == 2'd3) ? 2'd3 : wag_q_ca02h + 2'd1) : 2'd0;
`ifdef CCV_MUT_WAKE_NOLEAD   // run-rtl.sh's mutant: the restore-allocate does not wait for the wake's lead
  logic          wlead_ca02h;
  assign wlead_ca02h = 1'b1;
`else
  logic          wlead_ca02h;
  assign wlead_ca02h = wpnd_ca02h & (wage_ca02h >= 2'(ccv_params_pkg::CCV_WAKE_LAT - 1));
`endif
  logic          wk_en_ca02h;
  assign wk_en_ca02h = wpnd_ca02h | wk_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      wk_q_ca02h <= 1'b0; wag_q_ca02h <= 2'd0;
    end else if (wk_en_ca02h) begin
      wk_q_ca02h <= wpnd_ca02h; wag_q_ca02h <= wage_ca02h;
    end
  end
  logic          rok_ca02h;
  assign rok_ca02h = RESTORE & !bu_q_ca02h[1] & !dir0_dv_ca02h & rcr_ca02h &
                             !icap_ca02h & wlead_ca02h;
  logic          lcr_ca02h;
  logic [2:0] flthr_ca02h;
  assign lcr_ca02h = (fnv_ca02h & fnv2_q_ca02h) ? flthr_ca02h[2] : (fnv_ca02h | fnv2_q_ca02h) ? flthr_ca02h[1] : flthr_ca02h[0];
  // the two-cycle pick (WA rev 145, rev 147). Stage 1 registers each kind's
  // oldest candidate on the free-slot order (ordm_q), the fallback's waiter and
  // the lowest free tier-1 slot, from state alone, never last cycle's
  // candidates or slots; stage 2 applies this cycle's credits, cap and order to
  // them, and a winner gone stale loses the cycle (the AND with its state now;
  // assertion pick_fresh holds it unreachable).
  function automatic logic [NW-1:0] mmin(input logic [NW-1:0] x, input logic [NW*NW-1:0] m);
    for (int c = 0; c < NW; c++) mmin[c] = x[c] & !(|(x & m[c*NW +: NW]));
  endfunction
  logic [NW*NW-1:0] ordf_ca02h;
  always_comb for (int c = 0; c < NW; c++) ordf_ca02h[c*NW +: NW] = ordm_q_ca02h[c];
  logic [NW-1:0]  c1q_q_ca02h, c1p_q_ca02h, c1o_q_ca02h;
  logic [NT-1:0]  c1s_q_ca02h;
  logic           c1r_q_ca02h, c1rq_q_ca02h, c1pbq_q_ca02h, fbrd_q_ca02h;
  logic [WW-1:0]  c1rw_q_ca02h;
  logic [WT1-1:0] c1rt_q_ca02h;
  logic [NW-1:0]  rws_ca02h;
  assign rws_ca02h = NW'(1) << c1rw_q_ca02h;
  logic [NT-1:0]  rts_ca02h;
  assign rts_ca02h = NT'(1) << c1rt_q_ca02h;
  logic [NW-1:0]  fbrs_ca02h;
  assign fbrs_ca02h = NW'(1) << fbrw_q_ca02h;
  logic [NT-1:0]  fbts_ca02h;
  assign fbts_ca02h = NT'(1) << fbrt_q_ca02h;
  logic [NT-1:0]  t1occ_ca02h;   // occupied now
  assign t1occ_ca02h = t1v_v_dv_ca02h | ({NT{|hpk_q_ca02h}} & tsoh_q_ca02h);
`ifdef CCV_MUT_PICK_NO_HOLD   // run-rtl.sh's mutant: stage 1 forgets last cycle's candidates
  logic [NW-1:0]  c1h_ca02h;
  assign c1h_ca02h = '0;
  logic [NT-1:0]  c1hs_ca02h;
  assign c1hs_ca02h = '0;
`else
  logic [NW-1:0]  c1h_ca02h;
  assign c1h_ca02h = c1q_q_ca02h | c1p_q_ca02h | c1o_q_ca02h | ({NW{c1r_q_ca02h}} & rws_ca02h);
  logic [NT-1:0]  c1hs_ca02h;
  // the slot is held out only behind a warp candidate: with none, stage 2
  // takes nothing, and c1s settles on the lowest free slot instead of
  // alternating, so a gated RAU picks the slot an ungated one does (rau_tb)
`ifdef CCV_MUT_SLOT_ALT   // run-rtl.sh's mutant: the slot held out every cycle
  assign c1hs_ca02h = c1s_q_ca02h | ({NT{c1r_q_ca02h}} & rts_ca02h);
`else
  assign c1hs_ca02h = ({NT{|c1h_ca02h}} & c1s_q_ca02h) | ({NT{c1r_q_ca02h}} & rts_ca02h);
`endif
`endif
  // the pick sets (QUEUED, PARKED, ready) meet a pick only: QUEUED is entered
  // only by an admission into a free context (C4), PARKED only by the free of a
  // parked context (its own event), a join only from those; no other kind's
  // source is QUEUED or PARKED
  logic [NW-1:0]  sq_ca02h;   // each kind's state now
  assign sq_ca02h = eqb_dv_ca02h & ~impk_ca02h;
  logic [NW-1:0]  sp_ca02h;
  assign sp_ca02h = epb_dv_ca02h & ~impk_ca02h;
  logic [NW-1:0]  so_ca02h;
  assign so_ca02h = eob_dv_ca02h & ~impk_ca02h;
  `CCV_ASSERT(ifp_pkset, ((eqb_dv_ca02h | epb_dv_ca02h | eob_dv_ca02h) & impk_ca02h) == ((eqb_dv_ca02h | epb_dv_ca02h | eob_dv_ca02h) & ifm_q_ca02h))
  // stage 1
  logic [NW-1:0]  xq_ca02h;
  assign xq_ca02h = sq_ca02h & ~c1h_ca02h;
  logic [NW-1:0]  xp_ca02h;
  assign xp_ca02h = sp_ca02h & ~c1h_ca02h;
  logic [NW-1:0]  mq_ca02h;
  assign mq_ca02h = mmin(xq_ca02h, ordf_ca02h);
  logic [NW-1:0]  mp_ca02h;
  assign mp_ca02h = mmin(xp_ca02h, ordf_ca02h);
  logic [NW-1:0]  mo_ca02h;
  assign mo_ca02h = PROV ? mmin(so_ca02h & ~c1h_ca02h, ordf_ca02h) : '0;
  // the park candidate ahead of the queue candidate: the oldest of both is park only
  logic [NW-1:0]  mu_ca02h;
  assign mu_ca02h = mmin(xq_ca02h | xp_ca02h, ordf_ca02h);
  logic           pbq_ca02h;
  assign pbq_ca02h = (|xq_ca02h) & (|(mu_ca02h & xp_ca02h & ~xq_ca02h));
`ifdef RAU_CTX_CHK
  logic          pbq2_ca02h;   // the two-min form
  always_comb begin
    pbq2_ca02h = 1'b0;
    for (int c = 0; c < NW; c++) pbq2_ca02h = pbq2_ca02h | (mq_ca02h[c] & (|(ordf_ca02h[c*NW +: NW] & mp_ca02h)));
  end
  `CCV_ASSERT(pbq_one_min, pbq_ca02h == pbq2_ca02h)
`endif
  logic [NT-1:0]  f1_ca02h;
  assign f1_ca02h = ~t1occ_ca02h & ~({NT{fbr_q_ca02h}} & fbts_ca02h) & ~c1hs_ca02h;
  // step 173 (WA re:WI-99 (B)): the victim's slot is occupied through the gap, so no picker can take it
  `CCV_ASSERT(fb_gap_occ, rst_r02h || (fbgs_q_ca02h & ~(t1occ_ca02h & t1v_v_ca02h)) == '0)
  logic           r1_ca02h;
  assign r1_ca02h = fbr_q_ca02h & fbrd_q_ca02h & !(|(fbts_ca02h & (t1occ_ca02h | c1hs_ca02h))) &
                             !(|(fbrs_ca02h & c1h_ca02h)) & (|(fbrs_ca02h & (sq_ca02h | sp_ca02h)));
  logic           s1on_ca01h;
  assign s1on_ca01h = !killing_ca01h & !dead_ca01h;
  logic c1rc_en_ca02h;   // a copy differs from its source
  assign c1rc_en_ca02h = (fbrd_q_ca02h ^ fbr_q_ca02h) | (c1rw_q_ca02h != fbrw_q_ca02h) |
                         (c1rt_q_ca02h != fbrt_q_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (c1rc_en_ca02h) begin
      fbrd_q_ca02h <= fbr_q_ca02h;
      c1rw_q_ca02h <= fbrw_q_ca02h; c1rt_q_ca02h <= fbrt_q_ca02h;
    end
  end
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      c1s_q_ca02h <= '0;
      c1r_q_ca02h <= 1'b0; c1rq_q_ca02h <= 1'b0; c1pbq_q_ca02h <= 1'b0;
    end else begin
      c1s_q_ca02h <= {NT{s1on_ca01h}} & NT'(low32(32'(f1_ca02h)));
      c1r_q_ca02h <= s1on_ca01h & r1_ca02h; c1rq_q_ca02h <= s1on_ca01h & (|(fbrs_ca02h & sq_ca02h));
      c1pbq_q_ca02h <= s1on_ca01h & pbq_ca02h;
    end
  end
  logic c1m_en_ca02h;   // either side nonzero: a zero mask stays zero
  assign c1m_en_ca02h = (|eqb_dv_ca02h) | (|epb_dv_ca02h) | (PROV & (|eob_dv_ca02h)) |
                        (|c1q_q_ca02h) | (|c1p_q_ca02h) | (|c1o_q_ca02h);   // step 136: within 8 NGD
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      c1q_q_ca02h <= '0; c1p_q_ca02h <= '0; c1o_q_ca02h <= '0;
    end else if (c1m_en_ca02h) begin
      c1q_q_ca02h <= s1on_ca01h ? mq_ca02h : '0;
      c1p_q_ca02h <= s1on_ca01h ? mp_ca02h : '0;
      c1o_q_ca02h <= s1on_ca01h ? mo_ca02h : '0;
    end
  end
  // stage 2
  logic           anyq2_ca02h;
  assign anyq2_ca02h = |(isq_dv_ca02h & ~impk_ca02h);
  `CCV_ASSERT(ifp_isq, (isq_dv_ca02h & impk_ca02h) == (isq_dv_ca02h & ifm_q_ca02h))
  logic           c2r_ca02h;
  assign c2r_ca02h = c1r_q_ca02h & (c1rq_q_ca02h ? lcr_ca02h : rok_ca02h);
  logic           bq2_ca02h;
  assign bq2_ca02h = (|c1q_q_ca02h) & lcr_ca02h;
  logic           bp2_ca02h;
  assign bp2_ca02h = (|c1p_q_ca02h) & rok_ca02h;
  logic          selq_ca02h, selp_ca02h;
  always_comb begin
    if (SLOT_ORD == 2)      begin selp_ca02h = bp2_ca02h & (!bq2_ca02h | c1pbq_q_ca02h); selq_ca02h = bq2_ca02h & !selp_ca02h; end
    else if (SLOT_ORD == 1) begin selp_ca02h = bp2_ca02h; selq_ca02h = bq2_ca02h & !bp2_ca02h; end
    else                    begin selq_ca02h = bq2_ca02h; selp_ca02h = bp2_ca02h & !bq2_ca02h; end
  end
  logic           selo_ca02h;
  assign selo_ca02h = PROV & rok_ca02h & !bq2_ca02h & !bp2_ca02h & (|c1o_q_ca02h) & !anyq2_ca02h;
  logic           wr_ca02h;
  assign wr_ca02h = pkon_ca02h & c2r_ca02h;
  logic           wn_ca02h;
  assign wn_ca02h = pkon_ca02h & !c2r_ca02h & (|c1s_q_ca02h) & (selq_ca02h | selp_ca02h | selo_ca02h);
  logic [NW-1:0]  cand_ca02h;
  assign cand_ca02h = wr_ca02h ? rws_ca02h : selq_ca02h ? c1q_q_ca02h : selp_ca02h ? c1p_q_ca02h : c1o_q_ca02h;
  assign s2oh_ca02h = wr_ca02h ? rts_ca02h : c1s_q_ca02h;
  // each candidate's freshness, apart from the select (step 72)
  logic           frr_ca02h;
  assign frr_ca02h = fbr_q_ca02h & (fbrw_q_ca02h == c1rw_q_ca02h) & (fbrt_q_ca02h == c1rt_q_ca02h);
  logic           frn_ca02h;
  assign frn_ca02h = !(fbr_q_ca02h & (|(c1s_q_ca02h & fbts_ca02h)));
  logic           fsr_ca02h;
  assign fsr_ca02h = !(|(rts_ca02h & t1occ_ca02h));
  logic           fsn_ca02h;
  assign fsn_ca02h = !(|(c1s_q_ca02h & t1occ_ca02h)) & frn_ca02h;
  logic           fwr_ca02h;
  assign fwr_ca02h = |(rws_ca02h & (sq_ca02h | sp_ca02h));
  logic           fwq_ca02h;
  assign fwq_ca02h = |(c1q_q_ca02h & (sq_ca02h | sp_ca02h));
  logic           fwp_ca02h;
  assign fwp_ca02h = |(c1p_q_ca02h & (sq_ca02h | sp_ca02h));
  logic           fwo_ca02h;
  assign fwo_ca02h = |(c1o_q_ca02h & so_ca02h);
  logic           frs_ca02h;
  assign frs_ca02h = wr_ca02h ? frr_ca02h : frn_ca02h;
  logic           fresh_ca02h;
  assign fresh_ca02h = wr_ca02h ? (fwr_ca02h & fsr_ca02h & frr_ca02h)
                                        : (fsn_ca02h & (selq_ca02h ? fwq_ca02h : selp_ca02h ? fwp_ca02h : fwo_ca02h));
  logic           stale_ca02h;
  assign stale_ca02h = (wr_ca02h | wn_ca02h) & !fresh_ca02h;
  // hpkd_ca02h Shannon-expanded on pkon_ca02h (shannon.py)
  logic hpkd_w1_ca02h;
  logic hpkd_w0_ca02h;
  assign hpkd_ca02h = pkon_ca02h ? hpkd_w1_ca02h : hpkd_w0_ca02h;
  logic           res_ca02h;   // with hpkd: the reserved waiter took its slot
  assign res_ca02h = wr_ca02h;
  logic           launch_ca02h;
  assign launch_ca02h = hpkd_ca02h & (wr_ca02h ? c1rq_q_ca02h : selq_ca02h);
  assign prov_ca02h = hpkd_ca02h & !wr_ca02h & selo_ca02h;
  // pick_ca02h Shannon-expanded on pkon_ca02h (shannon.py)
  logic [NW-1:0] cand_w1_ca02h;
  logic fresh_w1_ca02h;
  logic [NW-1:0] pick_w1_ca02h;
  logic wn_w1_ca02h;
  logic wr_w1_ca02h;
  assign wr_w1_ca02h = 1'b1 & c2r_ca02h;
  assign wn_w1_ca02h = 1'b1 & !c2r_ca02h & (|c1s_q_ca02h) & (selq_ca02h | selp_ca02h | selo_ca02h);
  assign cand_w1_ca02h = wr_w1_ca02h ? rws_ca02h : selq_ca02h ? c1q_q_ca02h : selp_ca02h ? c1p_q_ca02h : c1o_q_ca02h;
  assign fresh_w1_ca02h = wr_w1_ca02h ? (fwr_ca02h & fsr_ca02h & frr_ca02h)
                                        : (fsn_ca02h & (selq_ca02h ? fwq_ca02h : selp_ca02h ? fwp_ca02h : fwo_ca02h));
  // hpkd_w1_ca02h Shannon-expanded on wpnd_ca02h (shannon.py)
  logic hpkd_w1_w1_ca02h;
  logic hpkd_w1_w0_ca02h;
  assign hpkd_w1_ca02h = wpnd_ca02h ? hpkd_w1_w1_ca02h : hpkd_w1_w0_ca02h;
  // pick_w1_ca02h Shannon-expanded on wpnd_ca02h (shannon.py)
  logic bp2_w1_ca02h;
  logic c2r_w1_ca02h;
  logic [NW-1:0] cand_w1_w1_ca02h;
  logic fresh_w1_w1_ca02h;
  logic [NW-1:0] pick_w1_w1_ca02h;
  logic rok_w1_ca02h;
  logic selo_w1_ca02h;
  logic selp_w1_ca02h;
  logic selq_w1_ca02h;
  logic [1:0] wage_w1_ca02h;
  logic wn_w1_w1_ca02h;
  logic wr_w1_w1_ca02h;
  assign wage_w1_ca02h = (1'b1 & wk_q_ca02h) ? ((wag_q_ca02h == 2'd3) ? 2'd3 : wag_q_ca02h + 2'd1) : 2'd0;
`ifdef CCV_MUT_WAKE_NOLEAD
  logic          wlead_w1_ca02h;
  assign wlead_w1_ca02h = 1'b1;
`else
  logic          wlead_w1_ca02h;
  assign wlead_w1_ca02h = 1'b1 & (wage_w1_ca02h >= 2'(ccv_params_pkg::CCV_WAKE_LAT - 1));
`endif
  assign rok_w1_ca02h = RESTORE & !bu_q_ca02h[1] & !dir0_dv_ca02h & rcr_ca02h &
                             !icap_ca02h & wlead_w1_ca02h;
  assign c2r_w1_ca02h = c1r_q_ca02h & (c1rq_q_ca02h ? lcr_ca02h : rok_w1_ca02h);
  assign bp2_w1_ca02h = (|c1p_q_ca02h) & rok_w1_ca02h;
  always_comb begin
    if (SLOT_ORD == 2)      begin selp_w1_ca02h = bp2_w1_ca02h & (!bq2_ca02h | c1pbq_q_ca02h); selq_w1_ca02h = bq2_ca02h & !selp_w1_ca02h; end
    else if (SLOT_ORD == 1) begin selp_w1_ca02h = bp2_w1_ca02h; selq_w1_ca02h = bq2_ca02h & !bp2_w1_ca02h; end
    else                    begin selq_w1_ca02h = bq2_ca02h; selp_w1_ca02h = bp2_w1_ca02h & !bq2_ca02h; end
  end
  assign selo_w1_ca02h = PROV & rok_w1_ca02h & !bq2_ca02h & !bp2_w1_ca02h & (|c1o_q_ca02h) & !anyq2_ca02h;
  assign wr_w1_w1_ca02h = 1'b1 & c2r_w1_ca02h;
  assign wn_w1_w1_ca02h = 1'b1 & !c2r_w1_ca02h & (|c1s_q_ca02h) & (selq_w1_ca02h | selp_w1_ca02h | selo_w1_ca02h);
  assign cand_w1_w1_ca02h = wr_w1_w1_ca02h ? rws_ca02h : selq_w1_ca02h ? c1q_q_ca02h : selp_w1_ca02h ? c1p_q_ca02h : c1o_q_ca02h;
  assign fresh_w1_w1_ca02h = wr_w1_w1_ca02h ? (fwr_ca02h & fsr_ca02h & frr_ca02h)
                                        : (fsn_ca02h & (selq_w1_ca02h ? fwq_ca02h : selp_w1_ca02h ? fwp_ca02h : fwo_ca02h));
  assign hpkd_w1_w1_ca02h = (wr_w1_w1_ca02h | wn_w1_w1_ca02h) & fresh_w1_w1_ca02h;
  assign pick_w1_w1_ca02h = {NW{hpkd_w1_w1_ca02h}} & cand_w1_w1_ca02h;
  logic bp2_w0_ca02h;
  logic c2r_w0_ca02h;
  logic [NW-1:0] cand_w1_w0_ca02h;
  logic fresh_w1_w0_ca02h;
  logic [NW-1:0] pick_w1_w0_ca02h;
  logic rok_w0_ca02h;
  logic selo_w0_ca02h;
  logic selp_w0_ca02h;
  logic selq_w0_ca02h;
  logic [1:0] wage_w0_ca02h;
  logic wn_w1_w0_ca02h;
  logic wr_w1_w0_ca02h;
  assign wage_w0_ca02h = (1'b0 & wk_q_ca02h) ? ((wag_q_ca02h == 2'd3) ? 2'd3 : wag_q_ca02h + 2'd1) : 2'd0;
`ifdef CCV_MUT_WAKE_NOLEAD
  logic          wlead_w0_ca02h;
  assign wlead_w0_ca02h = 1'b1;
`else
  logic          wlead_w0_ca02h;
  assign wlead_w0_ca02h = 1'b0 & (wage_w0_ca02h >= 2'(ccv_params_pkg::CCV_WAKE_LAT - 1));
`endif
  assign rok_w0_ca02h = RESTORE & !bu_q_ca02h[1] & !dir0_dv_ca02h & rcr_ca02h &
                             !icap_ca02h & wlead_w0_ca02h;
  assign c2r_w0_ca02h = c1r_q_ca02h & (c1rq_q_ca02h ? lcr_ca02h : rok_w0_ca02h);
  assign bp2_w0_ca02h = (|c1p_q_ca02h) & rok_w0_ca02h;
  always_comb begin
    if (SLOT_ORD == 2)      begin selp_w0_ca02h = bp2_w0_ca02h & (!bq2_ca02h | c1pbq_q_ca02h); selq_w0_ca02h = bq2_ca02h & !selp_w0_ca02h; end
    else if (SLOT_ORD == 1) begin selp_w0_ca02h = bp2_w0_ca02h; selq_w0_ca02h = bq2_ca02h & !bp2_w0_ca02h; end
    else                    begin selq_w0_ca02h = bq2_ca02h; selp_w0_ca02h = bp2_w0_ca02h & !bq2_ca02h; end
  end
  assign selo_w0_ca02h = PROV & rok_w0_ca02h & !bq2_ca02h & !bp2_w0_ca02h & (|c1o_q_ca02h) & !anyq2_ca02h;
  assign wr_w1_w0_ca02h = 1'b1 & c2r_w0_ca02h;
  assign wn_w1_w0_ca02h = 1'b1 & !c2r_w0_ca02h & (|c1s_q_ca02h) & (selq_w0_ca02h | selp_w0_ca02h | selo_w0_ca02h);
  assign cand_w1_w0_ca02h = wr_w1_w0_ca02h ? rws_ca02h : selq_w0_ca02h ? c1q_q_ca02h : selp_w0_ca02h ? c1p_q_ca02h : c1o_q_ca02h;
  assign fresh_w1_w0_ca02h = wr_w1_w0_ca02h ? (fwr_ca02h & fsr_ca02h & frr_ca02h)
                                        : (fsn_ca02h & (selq_w0_ca02h ? fwq_ca02h : selp_w0_ca02h ? fwp_ca02h : fwo_ca02h));
  assign hpkd_w1_w0_ca02h = (wr_w1_w0_ca02h | wn_w1_w0_ca02h) & fresh_w1_w0_ca02h;
  assign pick_w1_w0_ca02h = {NW{hpkd_w1_w0_ca02h}} & cand_w1_w0_ca02h;
  assign pick_w1_ca02h = wpnd_ca02h ? pick_w1_w1_ca02h : pick_w1_w0_ca02h;
  logic [NW-1:0] cand_w0_ca02h;
  logic fresh_w0_ca02h;
  logic [NW-1:0] pick_w0_ca02h;
  logic wn_w0_ca02h;
  logic wr_w0_ca02h;
  assign wr_w0_ca02h = 1'b0 & c2r_ca02h;
  assign wn_w0_ca02h = 1'b0 & !c2r_ca02h & (|c1s_q_ca02h) & (selq_ca02h | selp_ca02h | selo_ca02h);
  assign cand_w0_ca02h = wr_w0_ca02h ? rws_ca02h : selq_ca02h ? c1q_q_ca02h : selp_ca02h ? c1p_q_ca02h : c1o_q_ca02h;
  assign fresh_w0_ca02h = wr_w0_ca02h ? (fwr_ca02h & fsr_ca02h & frr_ca02h)
                                        : (fsn_ca02h & (selq_ca02h ? fwq_ca02h : selp_ca02h ? fwp_ca02h : fwo_ca02h));
  assign hpkd_w0_ca02h = (wr_w0_ca02h | wn_w0_ca02h) & fresh_w0_ca02h;
  assign pick_w0_ca02h = {NW{hpkd_w0_ca02h}} & cand_w0_ca02h;
  assign pick_ca02h = pkon_ca02h ? pick_w1_ca02h : pick_w0_ca02h;
  assign slot_ca02h = WT1'(enc32(32'(s2oh_ca02h)));
  logic           pkl_ca02h;
  assign pkl_ca02h = launch_ca02h;
  logic           pkr_ca02h;
  assign pkr_ca02h = hpkd_ca02h & !launch_ca02h;
  logic [WW-1:0]  pkw_ca02h;
  assign pkw_ca02h = enc32(pick_ca02h);
  logic xqk_en_ca02h;
  assign xqk_en_ca02h = (|c1q_q_ca02h) | (c1r_q_ca02h & c1rq_q_ca02h) | (|xqk_q_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (xqk_en_ca02h) xqk_q_ca02h <= c1q_q_ca02h | ({NW{c1r_q_ca02h & c1rq_q_ca02h}} & rws_ca02h);   // the launch-kind candidates
    d1v_q_ca02h <= pkr_ca02h;
  end

  // ---- 5. the migration commands (decideMig)
  assign mig3_ca02h = rmcr_q_ca02h[0] & fmcr_q_ca02h[0] & pmcr_q_ca02h[0];
  // bind-pending meets a bind only: set only by a drained in DEMOTING (C1);
  // a demote's context is ACTIVE until its own event, and no other source is
  // DEMOTING
  logic [NW-1:0]  cbpx_ca02h;
  assign cbpx_ca02h = cbp_v_dv_ca02h & ~imbd_ca02h;
  `CCV_ASSERT(ifp_cbp, (cbp_v_dv_ca02h & imbd_ca02h) == (cbp_v_dv_ca02h & ifm_q_ca02h))
  assign bw1_ca02h = low32(cbpx_ca02h);
`ifdef CCV_MUT_BIND_IN_KILL
  assign bfnd_ca02h = |cbpx_ca02h;
`else
  assign bfnd_ca02h = |(bw1_ca02h & ~kin_ca02h);
`endif
  // dir-0-pending meets a dir-0 retry only: set only by the bind's own event,
  // from bind-pending, which no free (free-pending excludes it), activate, pick
  // or demote source holds
  assign d0w1_ca02h = low32(cd0_v_dv_ca02h & ~imd0_ca02h);
  `CCV_ASSERT(ifp_cd0, (cd0_v_dv_ca02h & imd0_ca02h) == (cd0_v_dv_ca02h & ifm_q_ca02h))
  logic sfq_en_ca02h;
  // step 138: the h* and sfq enables, each from its source set's flops
  assign hfr_en_ca02h = (aocr_q_ca02h[0] & (|cfp_v_dv_ca02h)) | (|hfr_q_ca02h) | rst_r02h;   // step 164: the reset
  assign hac_en_ca02h = (aocr_q_ca02h[0] & (|cap_v_dv_ca02h)) | (|hac_q_ca02h);
  assign hpk_en_ca02h = (|c1q_q_ca02h) | (|c1p_q_ca02h) | (|c1o_q_ca02h) | c1r_q_ca02h | (|hpk_q_ca02h) | rst_r02h;   // step 164
  assign hd0_en_ca02h = (mig3_ca02h & ((|cbp_v_dv_ca02h) | (|cd0_v_dv_ca02h))) | (|hd0_q_ca02h) | rst_r02h;   // step 164
  assign sfq_en_ca02h = (syl_ca02h & (|sfc_dv_ca02h)) | (|sfq_q_ca02h);
  `CCV_ASSERT(hfr_cover, rst_r02h || hfr_en_ca02h || fr1_ca02h == hfr_q_ca02h)
  `CCV_ASSERT(hac_cover, rst_r02h || hac_en_ca02h || actx1_ca02h == hac_q_ca02h)
  `CCV_ASSERT(hpk_cover, rst_r02h || hpk_en_ca02h || pick_ca02h == hpk_q_ca02h)
  `CCV_ASSERT(tsl_cover, rst_r02h || hpk_en_ca02h || !hpkd_ca02h)   // step 157
  `CCV_ASSERT(sfq_cover, rst_r02h || sfq_en_ca02h || ({NS{syfr_ca02h}} & sfs1x_ca02h) == sfq_q_ca02h)
  logic lpl_en_ca02h;
  assign lpl_en_ca02h = (|cbp_v_dv_ca02h) | (|lpl_q_ca02h);   // step 136
  always_ff @(posedge rau_core_clk) begin
    if (sfq_en_ca02h) sfq_q_ca02h <= {NS{syfr_ca02h}} & sfs1x_ca02h;
    if (lpl_en_ca02h) lpl_q_ca02h <= {NP{bfnd_ca02h}} & bplr1_ca02h;
  end
  assign mgb_ca02h = bfnd_ca02h & !d1v_ca02h & mig3_ca02h;
  logic           mgr_ca02h; // a dir-0 retry
  assign mgr_ca02h = !bfnd_ca02h & !d1v_ca02h & mig3_ca02h & (|(d0w1_ca02h & ~kin_ca02h));
  `CCV_ASSERT(mgr_cover, rst_r02h || hd0_en_ca02h || !mgr_ca02h)   // step 164
  logic [NW-1:0]  d0s_ca02h;
  assign d0s_ca02h = {NW{mgr_ca02h}} & d0w1_ca02h;
  logic           mg_w_ca02h;
  assign mg_w_ca02h = d1v_ca02h | mgb_ca02h | mgr_ca02h;
  logic [NW-1:0]  mgsel_ca02h;
  assign mgsel_ca02h = mgb_ca02h ? bw1_ca02h : d0s_ca02h;
  logic [WW-1:0]  mg_wp_ca02h;
  assign mg_wp_ca02h = d1v_ca02h ? eaow_s_ca02h : enc32(mgsel_ca02h);
  logic [WT1-1:0] mg_t_ca02h;
  logic [WPL-1:0] mg_p_ca02h;
  always_comb begin
    mg_t_ca02h = d1v_ca02h ? eaot_s_ca02h : '0;
    mg_p_ca02h = d1v_ca02h ? oscpl_ca02h : (mgb_ca02h ? bplr_ca02h : '0);
    for (int c = 0; c < NW; c++)
      if (!d1v_ca02h && mgsel_ca02h[c]) begin
        mg_t_ca02h = mg_t_ca02h | ct1_v_dv_ca02h[c];
        if (!mgb_ca02h) mg_p_ca02h = mg_p_ca02h | cpl_v_dv_ca02h[c];
      end
  end

  // ---- the sends
  logic           ao_w_ca02h;
  assign ao_w_ca02h = afr_ca02h | act_ca02h | hpkd_ca02h;
  logic [NW-1:0]  ao1_ca02h;   // the free or the activate, one-hot
  assign ao1_ca02h = fr1_ca02h | act1_ca02h;
  logic [1:0]    ao_op_ca02h;
  logic [WW-1:0] ao_wp_ca02h;
  logic [WT1-1:0] ao_t_ca02h;
  always_comb begin
    ao_op_ca02h = afr_ca02h ? 2'd0 : act_ca02h ? 2'd3 : launch_ca02h ? 2'd1 : 2'd2;
    ao_wp_ca02h = (afr_ca02h | act_ca02h) ? enc32(ao1_ca02h) : pkw_ca02h;
    ao_t_ca02h  = '0;
    for (int c = 0; c < NW; c++) if (ao1_ca02h[c]) ao_t_ca02h = ao_t_ca02h | ct1_v_dv_ca02h[c];
    if (!(afr_ca02h | act_ca02h)) ao_t_ca02h = slot_ca02h;
  end
  logic          dm_w_ca02h;
  assign dm_w_ca02h = dmd_ca02h;
  logic [WW-1:0] dm_wp_ca02h;   // exact under dmd
  assign dm_wp_ca02h = dmdt_ca02h ? enc32(tgsd_ca02h) : enc32(fbvc_ca02h);
  // syu_alloc: demote > free > restore (with the activate) > the admission
  logic          sy_w_ca02h;   // dmd/wsf NOTs drop (exact)
  assign sy_w_ca02h = dmd_ca02h | wsf_ca02h | (wac_ca02h & !wfr0_ca02h) |
                            ((adm_v_ca01h | apq_q_ca02h) & syl_ca02h & mccr_q_ca02h[0] & !wac_ca02h);
  logic [1:0]   sy_op_ca02h;
  logic [WW-1:0] sy_wp_ca02h;
  logic [WSL-1:0] sy_s_ca02h;
  logic [WSL-1:0] sdm_ca02h, sac_ca02h;
  always_comb begin
    logic [WSL-1:0] s_dm, s_ac;
    sy_op_ca02h = dmd_ca02h ? 2'd2 : syfr_ca02h ? 2'd0 : act_ca02h ? 2'd3 : 2'd1;
    s_dm = '0;
    s_ac = '0;
    for (int c = 0; c < NW; c++) begin
      if (apk1_ca02h[c]) s_ac = s_ac | ccta_q_ca02h[c];
    end
    s_dm = sdm_ca02h;
    sy_wp_ca02h = ({WW{dmd_ca02h}} & dm_wp_ca02h) | ({WW{act_ca02h}} & enc32(apk1_ca02h));
    sy_s_ca02h  = ({WSL{dmd_ca02h}} & s_dm) | ({WSL{act_ca02h}} & s_ac) |
                  ({WSL{syfr_ca02h}} & WSL'(enc32(32'(sfs1x_ca02h)))) |
                  ({WSL{!(dmd_ca02h | syfr_ca02h | act_ca02h)}} & adm_s_ca01h);
  end

  // ---- the takes that take effect (the kill, dead, a dropped drained)
  logic          dropd_ca01h;
  assign dropd_ca01h = stc_ca01h & ft_ca01h & (stw_ca01h == drw_ca01h);
  assign tdr_ca02h = drc_ca01h & !dropd_ca01h & !dead_ca01h & !kin_ca02h[drw_ca01h];
  assign tsb_ca02h = (NW'(1) << stw_ca01h) & ~kin_ca02h;
  assign tsq_ca01h = stc_ca01h & !dead_ca01h & !ft_ca01h;
  assign tst_ca02h = tsq_ca01h & (|tsb_ca02h);
  assign tgb_ca01h = tsq_ca01h & !ex_ca01h & stl_ca01h;
  logic          tmd_ca02h;
  assign tmd_ca02h = mdc_ca01h & !ue_ca01h & !dead_ca01h & !kin_ca02h[mdw_ca01h];
  logic          tsy_ca02h;
  assign tsy_ca02h = syc_ca01h & !dead_ca01h & !kin_ca02h[syw_ca01h];
  logic          tmr_ca02h;
  assign tmr_ca02h = mrc_ca01h & !dead_ca01h & !kin_ca02h[mrw_ca01h];
  // PF-63/64: the wakes, one-hot each, outside a kill (SYU's rules)
  assign twh0_ca01h = {NW{twc_ca01h}} & (NW'(1) << tww_ca01h);
  assign mwh0_ca01h = {NW{mwc_ca01h}} & (NW'(1) << mww_ca01h);
  // a wake with its warp's WAIT trigger: the ids compared (tgn, which loads
  // it, holds the kill and dead terms), not the hits indexed by stw
  logic          tgwk_ca01h;
  assign tgwk_ca01h = wt_ca01h & ((twc_ca01h & (tww_ca01h == stw_ca01h)) | (mwc_ca01h & (mww_ca01h == stw_ca01h)));
  logic          kendl_ca01h;
  assign kendl_ca01h = kend_ca01h & !dead_ca01h;

  // ======== the events' registers ============================================
  // A valid is a flop of its own, written every cycle; a send's fields load
  // with it under their potential (a decode of flops that holds whenever the
  // send can happen), and hold otherwise (AND-OR on D).
  logic mcv_q_ca02h;   // miu_cta's want (the event flop)
  always_ff @(posedge rau_core_clk) mcv_q_ca02h <= mcw_ca02h;
  // miu_cta went in adm_v's cycle: mcv_q with admc_q (adm_v's flop), not a
  // flop of its own, so mcw drives no more flops than before mcvo_q
  logic mcq_ca02h;
  assign mcq_ca02h = mcv_q_ca02h & admc_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      esyv_q_ca02h <= 1'b0; emgv_q_ca02h <= 1'b0;
      etdv_q_ca02h <= 1'b0; etsv_q_ca02h <= 1'b0; etmv_q_ca02h <= 1'b0; etyv_q_ca02h <= 1'b0;
      etrv_q_ca02h <= 1'b0; ekdv_q_ca02h <= 1'b0; ekev_q_ca02h <= 1'b0; aev_q_ca02h <= 1'b0;
    end else begin
      esyv_q_ca02h <= sy_w_ca02h;
      emgv_q_ca02h <= mg_w_ca02h;
      etdv_q_ca02h <= tdr_ca02h;
      etsv_q_ca02h <= tst_ca02h & ex_ca01h;
      etmv_q_ca02h <= mdc_ca01h & !ue_ca01h;   // an enable only (sy_en): the lead
      etyv_q_ca02h <= syc_ca01h | twc_ca01h | mwc_ca01h;   // an enable: a lead loads the ready rows, changed or not
      etrv_q_ca02h <= mrc_ca01h;   // an enable, as etyv: the lead
      ekdv_q_ca02h <= kvq_q_ca02h;
      ekev_q_ca02h <= kendl_ca01h;
      aev_q_ca02h  <= admc_q_ca02h;
    end
  end
  // syu_alloc's op and the admission's flags: the alloc op goes in adm_v's
  // cycle, which no flop of this module foresees
  always_ff @(posedge rau_core_clk) begin
    esyo_q_ca02h <= sy_op_ca02h;
    sfvo_q_ca02h <= !rst_r02h & sy_w_ca02h & (sy_op_ca02h == 2'd0);
    esyd_q_ca02h <= mcw_ca02h & !adm_v_ca01h & !admc_q_ca02h;
    aes_q_ca02h  <= mcq_ca02h | mcw_ca02h;
    ekem_q_ca02h <= krk_ca01h == 2'd2;
  end
  // ooe_demote
  logic dm_en_ca02h;
  assign dm_en_ca02h = tgv_q_ca02h | fbpot_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (hdm_en_ca02h) begin   // step 162: hdm's gate; hacd clears edmv and hdmw (both within dmd)
      edmw_q_ca02h <= dm_wp_ca02h;   // read only with edmv
      pdq_u_dm_ca02h <= ({WW{edmv_q_ca02h}} & edmw_q_ca02h) | ({WW{!edmv_q_ca02h}} & pdq_u_dm_ca02h);   // step 163
      edmv_q_ca02h <= !rst_r02h & dmd_ca02h;
      hacd_q_ca02h <= dmd_ca02h;
`ifdef CCV_MUT_WOKEN_LOST   // run-rtl.sh's mutant: a wake with its WAIT trigger is lost at the demote
      hdmw_q_ca02h <= 1'b0;
`else
      hdmw_q_ca02h <= dmdt_ca02h & tk4_ca02h & tgwk_q_ca02h;
`endif
    end
  end
  `CCV_ASSERT(dm_cover, rst_r02h || hdm_en_ca02h || !dmd_ca02h)   // step 160, 162
  // syu_alloc's warp and slot (an admission's slot is rau_admit's held one)
  logic sy_en_ca02h;
  assign sy_en_ca02h = sycr_q_ca02h[0] & (dm_en_ca02h | (|ssf_q_ca02h) | (|cap_q_ca02h) | etmv_q_ca02h |
                                  apq_q_ca02h | eaov_s_ca02h | ekev_q_ca02h);
  always_comb begin
    sdm_ca02h = '0;
    sac_ca02h = '0;
    for (int c = 0; c < NW; c++) begin
      if (apk1_ca02h[c]) sac_ca02h = sac_ca02h | ccta_q_ca02h[c];
    end
    if (dmdt_ca02h) sdm_ca02h = ccta_q_ca02h[tgw_q_ca02h];
    else for (int u = 0; u < NT; u++) if (fbv1_ca02h[u]) sdm_ca02h = sdm_ca02h | ctu_ca02h[u];
  end
  logic [WSL-1:0] esdm_q_ca02h, esac_q_ca02h, esad_q_ca02h;
  (* keep *) logic [WSL-1:0] essf_q_ca02h;
  (* keep *) logic [WSL-1:0] essfo_q_ca02h;   // sfs's copy (NGD-7)
  logic [WW-1:0]  ewdm_q_ca02h, ewac_q_ca02h;
  logic [3:0]     esk_q_ca02h;   // the sy grant: demote, free, activate, admission
  logic [3:0]      eskn_ca02h;   // its next
  // eskn_ca02h Shannon-expanded on tad_ca02h (shannon.py)
  logic act_w1_ca02h;
  logic [3:0] eskn_w1_ca02h;
  logic mcw_w1_ca02h;
  logic syfr_w1_ca02h;
  assign syfr_w1_ca02h = wsf_ca02h & !dmd_w1_ca02h;
  assign act_w1_ca02h = wac_ca02h & !wfr0_ca02h & !dmd_w1_ca02h & !wsf_ca02h;
  assign mcw_w1_ca02h = (adm_v_ca01h | apq_q_ca02h) & syl_ca02h & mccr_q_ca02h[0] &
                             !dmd_w1_ca02h & !wsf_ca02h & !wac_ca02h;
  assign eskn_w1_ca02h = {dmd_w1_ca02h, syfr_w1_ca02h, act_w1_ca02h, mcw_w1_ca02h};
  logic act_w0_ca02h;
  logic [3:0] eskn_w0_ca02h;
  logic mcw_w0_ca02h;
  logic syfr_w0_ca02h;
  assign syfr_w0_ca02h = wsf_ca02h & !dmd_w0_ca02h;
  assign act_w0_ca02h = wac_ca02h & !wfr0_ca02h & !dmd_w0_ca02h & !wsf_ca02h;
  assign mcw_w0_ca02h = (adm_v_ca01h | apq_q_ca02h) & syl_ca02h & mccr_q_ca02h[0] &
                             !dmd_w0_ca02h & !wsf_ca02h & !wac_ca02h;
  assign eskn_w0_ca02h = {dmd_w0_ca02h, syfr_w0_ca02h, act_w0_ca02h, mcw_w0_ca02h};
  assign eskn_ca02h = tad_ca02h ? eskn_w1_ca02h : eskn_w0_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (sy_en_ca02h) begin
      esdm_q_ca02h <= sdm_ca02h;
      essf_q_ca02h <= WSL'(enc32(32'(sfs1x_ca02h)));
      essfo_q_ca02h <= WSL'(enc32(32'(sfs1x_ca02h)));
      esad_q_ca02h <= adm_s_ca01h;
      ewdm_q_ca02h <= dm_wp_ca02h;
      esk_q_ca02h  <= eskn_ca02h;
    end
  end
  logic syac_en_ca02h;   // step 146
  assign syac_en_ca02h = sycr_q_ca02h[0] & (|acs_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (syac_en_ca02h) begin
      esac_q_ca02h <= sac_ca02h;
      ewac_q_ca02h <= enc32(apk1_ca02h);
    end
  end
  assign esys_q_ca02h = ({WSL{esk_q_ca02h[3]}} & esdm_q_ca02h) | ({WSL{esk_q_ca02h[2]}} & essf_q_ca02h) |
                        ({WSL{esk_q_ca02h[1]}} & esac_q_ca02h) | ({WSL{esk_q_ca02h[0]}} & esad_q_ca02h);
  assign esyw_q_ca02h = ({WW{esk_q_ca02h[3]}} & ewdm_q_ca02h) | ({WW{esk_q_ca02h[1]}} & ewac_q_ca02h);
  // the migration trio and the bind
  logic mg_en_ca02h;
  assign mg_en_ca02h = d1v_ca02h | (mig3_ca02h & ((|cbp_q_ca02h) | (|cd0_q_ca02h) | etdv_q_ca02h | ebdv_q_ca02h));
  always_ff @(posedge rau_core_clk) begin
    if (mg_en_ca02h) begin
    end
  end
  `CCV_ASSERT(bd_cover, rst_r02h || hbd_en_ca02h || !bfnd_ca02h)   // step 161
  // the takes' warps, from their leads' captures
  logic tk_en_ca01h;
  assign tk_en_ca01h = stc_ca01h | drc_ca01h | mdc_ca01h | syc_ca01h | mrc_ca01h;
  always_ff @(posedge rau_core_clk) begin
    if (tk_en_ca01h) begin
      etdw_q_ca02h <= ({$bits(etdw_q_ca02h){drc_ca01h}} & $bits(etdw_q_ca02h)'(drw_ca01h)) | ({$bits(etdw_q_ca02h){!drc_ca01h}} & etdw_q_ca02h);
      etdr_q_ca02h <= ({$bits(etdr_q_ca02h){drc_ca01h}} & $bits(etdr_q_ca02h)'(dref_ca01h)) | ({$bits(etdr_q_ca02h){!drc_ca01h}} & etdr_q_ca02h);
      etsw_q_ca02h <= ({$bits(etsw_q_ca02h){stc_ca01h}} & $bits(etsw_q_ca02h)'(stw_ca01h)) | ({$bits(etsw_q_ca02h){!stc_ca01h}} & etsw_q_ca02h);
      etmw_q_ca02h <= ({$bits(etmw_q_ca02h){mdc_ca01h}} & $bits(etmw_q_ca02h)'(mdw_ca01h)) | ({$bits(etmw_q_ca02h){!mdc_ca01h}} & etmw_q_ca02h);
      etmd_q_ca02h <= ({$bits(etmd_q_ca02h){mdc_ca01h}} & $bits(etmd_q_ca02h)'(mdd_ca01h)) | ({$bits(etmd_q_ca02h){!mdc_ca01h}} & etmd_q_ca02h);
      etyw_q_ca02h <= ({$bits(etyw_q_ca02h){syc_ca01h}} & $bits(etyw_q_ca02h)'(syw_ca01h)) | ({$bits(etyw_q_ca02h){!syc_ca01h}} & etyw_q_ca02h);
      etrw_q_ca02h <= ({$bits(etrw_q_ca02h){mrc_ca01h}} & $bits(etrw_q_ca02h)'(mrw_ca01h)) | ({$bits(etrw_q_ca02h){!mrc_ca01h}} & etrw_q_ca02h);
    end
  end
  // the kill's mask, held by rau_kill from kvq's cycle through kend
  assign km_en_ca02h = kvq_q_ca02h;
  logic [NW-1:0] kmn_ca02h;
  assign kmn_ca02h = km_en_ca02h ? kmask_c_ca01h : km_q_ca02h;
  logic [NW-1:0] ifmn_ca02h;
  assign ifmn_ca02h = dmx_ca02h | fr1_ca02h | act1_ca02h | pick_ca02h |
                             ({NW{bfnd_ca02h}} & bw1_ca02h) |
                             ({NW{!d1v_ca02h & mig3_ca02h}} & ~kin_ca02h & (bfnd_ca02h ? bw1_ca02h : d0w1_ca02h)) |
                             ({NW{kendl_ca01h}} & kmn_ca02h);
  // the demote's context: the trigger's warp, else the victim's slot's context
  logic [WW-1:0] idfb_ca02h;
  always_comb begin
    idfb_ca02h = '0;
    for (int u = 0; u < NT; u++) idfb_ca02h = idfb_ca02h | ({WW{fbv1_ca02h[u]}} & cid_ca02h[u]);
  end
  logic [WW-1:0] dmid_ca02h;   // the demote's context (a net the harness cuts)
  assign dmid_ca02h = dmdt_ca02h ? tgw_q_ca02h : idfb_ca02h;
  logic [WW-1:0] idpk_ca02h;
  assign idpk_ca02h = wr_ca02h ? c1rw_q_ca02h : selq_ca02h ? enc32(32'(c1q_q_ca02h)) :
                             selp_ca02h ? enc32(32'(c1p_q_ca02h)) : enc32(32'(c1o_q_ca02h));
  always_ff @(posedge rau_core_clk) begin
    ifv2_q_ca02h <= !rst_r02h & actx_ca02h;
    if (hfr_en_ca02h) ifv1_q_ca02h <= !rst_r02h & afr_ca02h;   // step 164
    if (hpk_en_ca02h) ifv3_q_ca02h <= !rst_r02h & hpkd_ca02h;
    if (hd0_en_ca02h) ifv5_q_ca02h <= !rst_r02h & mgr_ca02h;
  end
  logic ifi_en_ca02h;   // any context live: a pick names a live one
  assign ifi_en_ca02h = |live_dv_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (ifi_en_ca02h) begin
      ifi_q_ca02h[0] <= dmid_ca02h;
      ifi_q_ca02h[1] <= enc32(32'(fpk1_ca02h));
      ifi_q_ca02h[2] <= enc32(32'(apk1_ca02h));
      ifi_q_ca02h[3] <= idpk_ca02h;
      ifi_q_ca02h[4] <= enc32(32'(bw1_ca02h));
      ifi_q_ca02h[5] <= enc32(32'(d0w1_ca02h));
    end
  end
`ifdef RAU_CTX_CHK
  `CCV_ASSERT(ifi_in_live, rst_r02h || ifi_en_ca02h ||
              !(|{mgr_ca02h, bfnd_ca02h, hpkd_ca02h, actx_ca02h, afr_ca02h, dmd_ca02h}))
`endif
`ifdef RAU_CTX_CHK
  logic [NW-1:0] ifmo_q_ca02h;   // the old registered mask
  always_ff @(posedge rau_core_clk) ifmo_q_ca02h <= rst_r02h ? '0 : ifmn_ca02h;
  `CCV_ASSERT(ifm_same, ifm_q_ca02h == ifmo_q_ca02h)
`endif
  `CCV_ASSERT(ifp_rdy, (rdy_v_dv_ca02h & impk_ca02h) == (rdy_v_dv_ca02h & ifm_q_ca02h))
  `CCV_ASSERT(t1h_onehot, $countones(t1h_q_ca02h[0]) <= 1 && $countones(t1h_q_ca02h[1]) <= 1 &&
                          $countones(t1h_q_ca02h[2]) <= 1 && $countones(t1h_q_ca02h[3]) <= 1)
  always_ff @(posedge rau_core_clk) begin
    if (km_en_ca02h) km_q_ca02h <= kmask_c_ca01h;
  end
  // the admission: its contexts, and (written now) their CTA slot and
  // warp_in_cta, the slot's grid, barriers and age row
  logic ad_en_ca02h;
  assign ad_en_ca02h = admc_q_ca02h;
  logic [4:0] wk_ca01h [NW];               // warp_in_cta: the mask's bits below
  always_comb
`ifdef CCV_MUT_CWIC_INDEX   // run-rtl.sh's mutant: warp_in_cta taken as the context's index, not rau_admit's field
    for (int c = 0; c < NW; c++) wk_ca01h[c] = 5'(c);
`else
    for (int c = 0; c < NW; c++) wk_ca01h[c] = adm_wk_ca01h[c*5 +: 5];
`endif
  always_ff @(posedge rau_core_clk) begin
    if (ad_en_ca02h) begin
      am_q_ca02h <= adm_m_ca01h;
      for (int c = 0; c < NW; c++) begin
        ccta_q_ca02h[c] <= ({WSL{adm_m_ca01h[c]}} & adm_s_ca01h) | ({WSL{!(adm_m_ca01h[c])}} & ccta_q_ca02h[c]);
        ccto_q_ca02h[c] <= ({WSL{adm_m_ca01h[c]}} & adm_s_ca01h) | ({WSL{!(adm_m_ca01h[c])}} & ccto_q_ca02h[c]);
        cwic_q_ca02h[c] <= ({5{adm_m_ca01h[c]}} & wk_ca01h[c]) | ({5{!(adm_m_ca01h[c])}} & cwic_q_ca02h[c]);
        cgr_q_ca02h[c]  <= ({WGE{adm_m_ca01h[c]}} & adm_g_ca01h) | ({WGE{!(adm_m_ca01h[c])}} & cgr_q_ca02h[c]);
      end
      for (int s = 0; s < NS; s++) begin
        sgr_q_ca02h[s] <= ({WGE{adm_s_ca01h == WSL'(s)}} & adm_g_ca01h) | ({WGE{!(adm_s_ca01h == WSL'(s))}} & sgr_q_ca02h[s]);
        sbb_q_ca02h[s] <= ({WBB{adm_s_ca01h == WSL'(s)}} & adm_bb_ca01h) | ({WBB{!(adm_s_ca01h == WSL'(s))}} & sbb_q_ca02h[s]);
        sbc_q_ca02h[s] <= ({WBC{adm_s_ca01h == WSL'(s)}} & adm_bc_ca01h) | ({WBC{!(adm_s_ca01h == WSL'(s))}} & sbc_q_ca02h[s]);
        sya_q_ca02h[s] <= syg_ca01h[s * NS +: NS];
      end
    end
  end
  always_ff @(posedge rau_core_clk)
    if (ad_en_ca02h)
      for (int c = 0; c < NW; c++)
        for (int j = 0; j < NW; j++)
          ordm_q_ca02h[c][j] <= (adm_m_ca01h[c] & (adm_m_ca01h[j] ? (j < c) : syg_ca01h[32'(ccta_q_ca02h[j]) * NS + 32'(adm_s_ca01h)])) |
                                (!adm_m_ca01h[c] & adm_m_ca01h[j] & syg_ca01h[32'(adm_s_ca01h) * NS + 32'(ccta_q_ca02h[c])]) |
                                (!adm_m_ca01h[c] & !adm_m_ca01h[j] & ordm_q_ca02h[c][j]);
  logic fgc_q_ca02h, fgi_q_ca02h, fg1_q_ca02h, fg0_q_ca02h;
  logic          fchg_ca02h;
  logic          fcnt_ca02h;   // D:now
  logic          fb_en_ca02h;
  always_ff @(posedge rau_core_clk) begin
    fgc_q_ca02h <= rst_r02h | (fb_en_ca02h & fchg_ca02h);
    fgi_q_ca02h <= fb_en_ca02h & fcnt_ca02h;
    fg1_q_ca02h <= (fbc_q_ca02h + WDT'(1)) >= dt_ca01h;
    fg0_q_ca02h <= fbc_q_ca02h >= dt_ca01h;
  end
  assign fbge_q_ca02h = !fgc_q_ca02h & (fgi_q_ca02h ? fg1_q_ca02h : fg0_q_ca02h);

  // ======== the rows load their V when an event names them ===================
  // ct1 and cpl load or keep as and-or terms, so they stay under row_en (CG-4)
  logic [NW-1:0] t1ld_ca02h, t1kp_ca02h, plld_ca02h, plkp_ca02h;
`ifdef CCV_MUT_TCP_FORM   // run-rtl.sh's mutant: ct1 never loads
  assign t1ld_ca02h = '0;
`else
  assign t1ld_ca02h = hpk_ca02h & ~(hke_ca02h | had_ca02h);
`endif
  assign t1kp_ca02h = ~(hfrf_ca02h | hpk_ca02h | hke_ca02h | had_ca02h);
  assign plld_ca02h = hbd_ca02h & ~(hke_ca02h | had_ca02h);
  assign plkp_ca02h = ~(hfrf_ca02h | hbd_ca02h | hke_ca02h | had_ca02h);
  logic [NW-1:0] rsld_ca02h, rskp_ca02h;   // step 156: crst sets on an activate, keeps unless freed or killed
  assign rsld_ca02h = hac_ca02h & ~(hke_ca02h | had_ca02h);
  assign rskp_ca02h = ~(hfrf_ca02h | hke_ca02h | had_ca02h);
  for (genvar c = 0; c < NW; c++) begin : g_ctx
    assign row_en_ca02h[c] = hdm_ca02h[c] | hfr_ca02h[c] | hac_ca02h[c] | hpk_ca02h[c] | hbd_ca02h[c] |
                        hd0_ca02h[c] | htd_ca02h[c] | hts_ca02h[c] | htm_ca02h[c] | hty_ca02h[c] |
                        htr_ca02h[c] | (hkd_ca02h[c] & (cfp_q_ca02h[c] | cap_q_ca02h[c] | cd0_q_ca02h[c])) |
                        hke_ca02h[c] | had_ca02h[c];
    always_ff @(posedge rau_core_clk) begin
      if (rst_r02h) begin
        cst_q_ca02h[c]  <= SF;
        crm_q_ca02h[c]  <= 1'b0;
        crs_q_ca02h[c]  <= 1'b0;
        crst_q_ca02h[c] <= 1'b0;
        cprv_q_ca02h[c] <= 1'b0;
        cow_q_ca02h[c]  <= 1'b0;
        cfp_q_ca02h[c]  <= 1'b0;
        cap_q_ca02h[c]  <= 1'b0;
        cbp_q_ca02h[c]  <= 1'b0;
        cd0_q_ca02h[c]  <= 1'b0;
        ct1_q_ca02h[c]  <= '0;
        cpl_q_ca02h[c]  <= '0;
      end else if (row_en_ca02h[c]) begin
        cst_q_ca02h[c]  <= cst_v_ca02h[c];
        crm_q_ca02h[c]  <= crm_v_ca02h[c];
        crs_q_ca02h[c]  <= crs_v_ca02h[c];
        crst_q_ca02h[c] <= rsld_ca02h[c] | (rskp_ca02h[c] & crst_q_ca02h[c]);
        cprv_q_ca02h[c] <= cprv_v_ca02h[c];
        cow_q_ca02h[c]  <= cow_v_ca02h[c];
        cfp_q_ca02h[c]  <= cfp_v_ca02h[c];
        cap_q_ca02h[c]  <= cap_v_ca02h[c];
        cbp_q_ca02h[c]  <= cbp_v_ca02h[c];
        cd0_q_ca02h[c]  <= cd0_v_ca02h[c];
        ct1_q_ca02h[c]  <= ({WT1{t1ld_ca02h[c]}} & eaot_s_ca02h) | ({WT1{t1kp_ca02h[c]}} & ct1_q_ca02h[c]);   // read only while live
        cpl_q_ca02h[c]  <= ({WPL{plld_ca02h[c]}} & ebdp_q_ca02h) | ({WPL{plkp_ca02h[c]}} & cpl_q_ca02h[c]);
      end
    end
  end
  // the exit ages, four contexts a gate: each a cycle on from its V
  for (genvar g = 0; g < NW / 4; g++) begin : g_xa
    logic [3:0] xn_ca02h;
    always_comb
      for (int i = 0; i < 4; i++) xn_ca02h[i] = hts_q_ca02h[4 * g + i] | (cxa_q_ca02h[4 * g + i] != 2'(DRR));   // step 137: cxs within hts_q
    logic xa_en_ca02h;
    assign xa_en_ca02h = |xn_ca02h;
    always_ff @(posedge rau_core_clk) begin
      if (rst_r02h) for (int i = 0; i < 4; i++) cxa_q_ca02h[4 * g + i] <= '0;
      else if (xa_en_ca02h) for (int i = 0; i < 4; i++) cxa_q_ca02h[4 * g + i] <= sat1(cxa_v_ca02h[4 * g + i]);
    end
  end
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) rdy_q_ca02h <= '0;
    else for (int c = 0; c < NW; c++) if (row_en_ca02h[c]) rdy_q_ca02h[c] <= rdy_v_ca02h[c];
  end
`ifdef RAU_CTX_CHK
  `CCV_ASSERT(rdy_in_row, rst_r02h || ((rdy_v_ca02h ^ rdy_q_ca02h) & ~row_en_ca02h) == '0)
`endif
  assign t1_en_ca02h = eaov_s_ca02h | ekev_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      t1v_q_ca02h <= '0; t1k_q_ca02h <= '0;
    end else if (t1_en_ca02h) begin
      t1v_q_ca02h <= t1v_v_ca02h; t1k_q_ca02h <= t1k_v_ca02h;
    end
  end
  always_ff @(posedge rau_core_clk) begin   // read only while valid
    if (t1_en_ca02h)
      for (int u = 0; u < NT; u++) begin t1c_q_ca02h[u] <= t1c_v_ca02h[u]; t1h_q_ca02h[u] <= t1h_v_ca02h[u]; t1o_q_ca02h[u] <= t1o_v_ca02h[u]; end
  end
  assign sl_en_ca02h = rtfa_ca02h | ekev_q_ca02h |
                     (esyv_q_ca02h & ((esyo_q_ca02h == 2'd0) | esyd_q_ca02h)) | aev_q_ca02h;
  // step 129 (CG-2, CG-3): the slot rows' two halves, each under the events
  // that move it: retire and free flags (rtf, rtk, sfr, adms) and the
  // pending-sync pair (adms, mcd)
  assign slr_en_ca02h = rtfa_ca02h | ekev_q_ca02h |
                      (esyv_q_ca02h & (esyo_q_ca02h == 2'd0)) | aev_q_ca02h;
  logic slc_en_ca02h;
  assign slc_en_ca02h = (esyv_q_ca02h & (esyo_q_ca02h == 2'd1) & esyd_q_ca02h) | aev_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      srt_q_ca02h <= '0; ssf_q_ca02h <= '0;
    end else if (slr_en_ca02h) begin
      srt_q_ca02h <= srt_v_ca02h; ssf_q_ca02h <= ssf_v_ca02h;
    end
  end
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      scp_q_ca02h <= '0; scs_q_ca02h <= '0;
    end else if (slc_en_ca02h) begin
      scp_q_ca02h <= scp_v_ca02h; scs_q_ca02h <= scs_v_ca02h;
    end
  end
`ifdef RAU_CTX_CHK
  `CCV_ASSERT(sl_halves, rst_r02h || (((srt_v_ca02h ^ srt_q_ca02h) | (ssf_v_ca02h ^ ssf_q_ca02h)) == '0 || slr_en_ca02h) &&
                                    (((scp_v_ca02h ^ scp_q_ca02h) | (scs_v_ca02h ^ scs_q_ca02h)) == '0 || slc_en_ca02h))
`endif
  logic [NS-1:0] sgn_ca02h;
  always_comb for (int s = 0; s < NS; s++) sgn_ca02h[s] = sag_q_ca02h[s] != 2'(DRR);
  logic sa_en_ca02h;
  assign sa_en_ca02h = (|sgn_ca02h) | rtfa_ca02h | ekev_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) for (int s = 0; s < NS; s++) sag_q_ca02h[s] <= '0;
    else if (sa_en_ca02h) for (int s = 0; s < NS; s++) sag_q_ca02h[s] <= sat1(sag_v_ca02h[s]);
  end
  always_ff @(posedge rau_core_clk) begin   // crl's copy: crl out 3.8, sag_q reaches 6.5 (NGD-7)
    if (rst_r02h) for (int s = 0; s < NS; s++) sago_q_ca02h[s] <= '0;
    else if (sa_en_ca02h) for (int s = 0; s < NS; s++) sago_q_ca02h[s] <= sat1(sag_v_ca02h[s]);
  end
  for (genvar s = 0; s < NS; s++) begin : g_sagc
    `CCV_ASSERT(sag_copy, rst_r02h || sago_q_ca02h[s] == sag_q_ca02h[s])
  end
  logic rtfo_ca02h, rtfh_ca02h;   // step 154: the flag alone, and the rows held
  // sag_v_dv's own term (sag_vdv_en): a dv copy still settling loads this
  // edge by itself, so the flag is not alone (a kill's age reaches DRR in
  // the last cycle of rtfa, its copy a cycle behind; rau_tb seed 1).
  logic sdvn_ca02h;
  always_comb begin
    sdvn_ca02h = 1'b0;
    for (int s = 0; s < NS; s++) sdvn_ca02h |= sag_q_ca02h[s] != sag_v_dv_ca02h[s];
  end
  assign rtfo_ca02h = rtfa_ca02h & !(|rtf_ca02h) & !(|rtk_ca02h) & !ekev_q_ca02h & !aev_q_ca02h &
                      !(esyv_q_ca02h & ((esyo_q_ca02h == 2'd0) | esyd_q_ca02h)) & !(|sgn_ca02h) & !sdvn_ca02h;
  always_comb begin
    rtfh_ca02h = (srt_v_ca02h == srt_q_ca02h) && (ssf_v_ca02h == ssf_q_ca02h) &&
                 (srt_v_ca02h == srt_v_dv_ca02h) && (ssf_v_ca02h == ssf_v_dv_ca02h) && (sfc_ca02h == sfc_dv_ca02h);
    for (int s = 0; s < NS; s++)
      rtfh_ca02h &= (sat1(sag_v_ca02h[s]) == sag_q_ca02h[s]) && (sag_v_ca02h[s] == sag_v_dv_ca02h[s]);
  end
  `CCV_ASSERT(rtfp_hold, rst_r02h || !rtfo_ca02h || rtfh_ca02h)
  logic pl_en_ca02h;
  assign pl_en_ca02h = edmv_q_ca02h | eaov_q_ca02h | ebdv_q_ca02h | drf_ca02h |
                     ekev_q_ca02h | aev_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      pf_q_ca02h <= PL_INIT; pfc_q_ca02h <= WPL'(PLACES); prs_q_ca02h <= '0;
      mig_q_ca02h <= '0; unx_q_ca02h <= '0;
    end else if (pl_en_ca02h) begin
      pf_q_ca02h <= pf_v_ca02h; pfc_q_ca02h <= pfc_v_ca02h; prs_q_ca02h <= prs_v_ca02h;
      mig_q_ca02h <= mig_v_ca02h; unx_q_ca02h <= unx_v_ca02h;
    end
  end

  // ======== held directly: the trigger, the fallback, the admission's pend ====
  // fallbackCount from the cycle's start (V): the head of the ready order
  // (its waiters), tier 1 and the kill (WI-65's alignment)
  logic [NW-1:0] ord_ca02h, hdo_ca02h;
  always_comb
    for (int c = 0; c < NW; c++) begin
`ifdef CCV_MUT_FB_VIEW77
      ord_ca02h[c] = rdy_v_dv_ca02h[c] & ((RESTORE & !bu_q_ca02h[1]) | isq_dv_ca02h[c]);
`else
      ord_ca02h[c] = rdy_v_dv_ca02h[c] & ((RESTORE & !bu_q_ca02h[1]) | isq_dv_ca02h[c]) & !impk_ca02h[c];
`endif
    end
  // the batch: senior flops (32), the next batch only when no senior is left
  logic [NW-1:0] sen_q_ca02h, sen_v_ca02h;
`ifdef CCV_MUT_BATCH_REBUILD   // run-rtl.sh's mutant: every cycle a new batch (head_stable)
  assign sen_v_ca02h = ord_ca02h;
`else
  assign sen_v_ca02h = (|(sen_q_ca02h & ord_ca02h)) ? sen_q_ca02h & ord_ca02h : ord_ca02h;
`endif
  logic sen_en_ca02h;
  logic sench_q_ca02h;   // step 140: a flop ord reads was loaded at the last edge
  always_ff @(posedge rau_core_clk)
    sench_q_ca02h <= rst_r02h | (|(dvr_en_ca02h & ((rdy_v_ca02h ^ rdy_v_dv_ca02h) | (isq_ca02h ^ isq_dv_ca02h)))) | ekev_q_ca02h | ifv_q_ca02h[3] | (bu_ca01h[1] ^ bu_q_ca02h[1]);
  assign sen_en_ca02h = sench_q_ca02h | ekev_q_ca02h | ifv_q_ca02h[3];
  `CCV_ASSERT(sen_cover, rst_r02h || sen_en_ca02h || sen_v_ca02h == sen_q_ca02h)
  always_ff @(posedge rau_core_clk)
    if (rst_r02h) sen_q_ca02h <= '0;
    else if (sen_en_ca02h) sen_q_ca02h <= sen_v_ca02h;
  always_comb
    for (int c = 0; c < NW; c++) begin
`ifdef CCV_MUT_JOIN_YOUNGEST   // run-rtl.sh's mutant: the newest senior (the bench's join order)
      hdo_ca02h[c] = 1'b0;
      for (int d = 0; d < NW; d++) if (d != c) hdo_ca02h[c] = hdo_ca02h[c] | (ordm_q_ca02h[d][c] & sen_v_ca02h[d]);
      hdo_ca02h[c] = sen_v_ca02h[c] & !hdo_ca02h[c];
`else
      hdo_ca02h[c] = sen_v_ca02h[c] & !(|(ordm_q_ca02h[c] & sen_v_ca02h));
`endif
    end
  // the same head, apart: the oldest senior still in the order, else the
  // oldest in the order (a new batch), each over flops and ord
  logic [NW-1:0] sno_ca02h, hds_ca02h, hdn_ca02h;
  always_comb
    for (int c = 0; c < NW; c++) begin
      sno_ca02h[c] = sen_q_ca02h[c] & ord_ca02h[c];
      hds_ca02h[c] = sno_ca02h[c] & !(|(ordm_q_ca02h[c] & sno_ca02h));
      hdn_ca02h[c] = ord_ca02h[c] & !(|(ordm_q_ca02h[c] & ord_ca02h));
    end
  logic          sany_ca02h;
  assign sany_ca02h = |sno_ca02h;
  logic [NW-1:0] fbwoh_ca02h, fbwm_ca02h;   // the waiter, decoded; its row of ordm (flops only)
  always_comb begin
    fbwm_ca02h = '0;
    for (int c = 0; c < NW; c++) begin
      fbwoh_ca02h[c] = fbwh_q_ca02h[c];
      fbwm_ca02h = fbwm_ca02h | ({NW{fbwoh_ca02h[c]}} & ordm_q_ca02h[c]);
    end
  end
  logic          fq_ca02h;
  assign fq_ca02h = |ord_ca02h;
`ifdef CCV_MUT_JOIN_YOUNGEST
  logic [NW-1:0] fwh_ca02h;
  assign fwh_ca02h = hdo_ca02h;
`elsif CCV_MUT_BATCH_REBUILD
  logic [NW-1:0] fwh_ca02h;
  assign fwh_ca02h = hdo_ca02h;
`else
  logic [NW-1:0] fwh_ca02h;
  assign fwh_ca02h = sany_ca02h ? hds_ca02h : hdn_ca02h;
  `CCV_ASSERT(fwh_oh, (fwh_ca02h & (fwh_ca02h - NW'(1))) == '0)
`endif
`ifdef CCV_MUT_JOIN_YOUNGEST
  logic [NW-1:0] fbwy_ca02h;   // the waiter's column of ordm: those younger
  always_comb for (int d = 0; d < NW; d++) fbwy_ca02h[d] = |(fbwoh_ca02h & ordm_q_ca02h[d]);
  logic          fsame_ca02h;
  assign fsame_ca02h = (|(fbwoh_ca02h & sen_v_ca02h)) & !(|(fbwy_ca02h & sen_v_ca02h));
`elsif CCV_MUT_BATCH_REBUILD
  logic          fsame_ca02h;
  assign fsame_ca02h = (|(fbwoh_ca02h & sen_v_ca02h)) & !(|(fbwm_ca02h & sen_v_ca02h));
`else
  logic          fsame_ca02h;   // the head is the oldest senior: in ord, it stays
  assign fsame_ca02h = |(fbwoh_ca02h & ord_ca02h);
`endif
  assign fchg_ca02h = (fq_ca02h != fbwv_q_ca02h) | (fq_ca02h & !fsame_ca02h);
  assign fcnt_ca02h = fq_ca02h & !killing_ca01h & !dead_ca01h & (&t1v_v_ca02h) & !(&fbc_q_ca02h);
  logic fbfn_ca02h, fbrn_ca02h;   // step 158
  assign fbfn_ca02h = !fchg_ca02h & (dmdf_ca02h | fbf_q_ca02h);
  assign fbrn_ca02h = !fchg_ca02h & (fbg_ca02h | (fbr_q_ca02h & !fbrc_q_ca02h));   // step 173: set wins   // the reserved waiter took its slot
  `CCV_ASSERT(fbl_form, rst_r02h || (fbfn_ca02h == (fchg_ca02h ? 1'b0 : (dmdf_ca02h ? 1'b1 : fbf_q_ca02h)) &&
    fbrn_ca02h == (fchg_ca02h ? 1'b0 : (fbg_ca02h ? 1'b1 : (fbrc_q_ca02h ? 1'b0 : fbr_q_ca02h)))))
  assign fb_en_ca02h = (|rdy_q_ca02h) | aev_q_ca02h | etyv_q_ca02h | etrv_q_ca02h | eaov_s_ca02h |
                              fbwv_q_ca02h | fbr_q_ca02h | fbg_ca02h;   // step 172
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      fbc_q_ca02h <= '0; fbf_q_ca02h <= 1'b0; fbwv_q_ca02h <= 1'b0; fbr_q_ca02h <= 1'b0;
      fbwh_q_ca02h <= '0; fbrw_q_ca02h <= '0; fbrt_q_ca02h <= '0; fbgs_q_ca02h <= '0; fbrc_q_ca02h <= 1'b0;
    end else if (fb_en_ca02h) begin
      fbwv_q_ca02h <= fq_ca02h;   // step 141
      fbwh_q_ca02h <= fbwh_q_ca02h ^ ({NW{fchg_ca02h}} & (fwh_ca02h ^ fbwh_q_ca02h));
      if (fchg_ca02h) begin
        fbc_q_ca02h <= '0;
      end else begin
        fbc_q_ca02h <= fbc_q_ca02h + WDT'(fcnt_ca02h);
      end
      fbf_q_ca02h  <= fbfn_ca02h;   // step 158: and-or terms, so they stay under fb_en
      fbr_q_ca02h  <= fbrn_ca02h;
      fbgs_q_ca02h <= {NT{dmdf_ca02h & !fchg_ca02h}} & fbv1_ca02h;   // step 172
      fbrc_q_ca02h <= fbr_q_ca02h & res_ca02h & hpkd_ca02h;   // step 173
      fbrt_q_ca02h <= ({2{fbg_ca02h}} & fbgu_ca02h) | ({2{!fbg_ca02h}} & fbrt_q_ca02h);
      fbrw_q_ca02h <= ({5{fbg_ca02h}} & enc32(fbwh_q_ca02h)) | ({5{!fbg_ca02h}} & fbrw_q_ca02h);   // fbwh holds: no fchg at the decision
    end
  end
  // the trigger: the last stalled status, registered
  logic tgn_ca02h;
  assign tgn_ca02h = tst_ca02h & !ex_ca01h & stl_ca01h;
  logic tg_en_ca02h;
  assign tg_en_ca02h = tgv_q_ca02h | stc_ca01h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) tgv_q_ca02h <= 1'b0;
    else if (tg_en_ca02h) tgv_q_ca02h <= tgn_ca02h;
  end
  logic tf_en_ca01h;
  assign tf_en_ca01h = stc_ca01h;
  always_ff @(posedge rau_core_clk) begin
    if (tf_en_ca01h) begin
      tgw_q_ca02h <= ({$bits(tgw_q_ca02h){tgn_ca02h}} & $bits(tgw_q_ca02h)'(stw_ca01h)) | ({$bits(tgw_q_ca02h){!tgn_ca02h}} & tgw_q_ca02h);
      tgl_q_ca02h <= ({$bits(tgl_q_ca02h){tgn_ca02h}} & $bits(tgl_q_ca02h)'(mlc_ca01h)) | ({$bits(tgl_q_ca02h){!tgn_ca02h}} & tgl_q_ca02h);
      // read only under a valid trigger (tgv_q), so loaded at every status take
      tk4_q_ca02h <= wt_ca01h & !mlc_ca01h & (DEMOTE != 1);
`ifdef CCV_MUT_P_ON_WAIT_OFF   // run-rtl.sh's mutant (control P-on-wait-off): P not applied to WAIT
      tpk_q_ca02h <= mlc_ca01h | (DEMOTE == 1);
`else
      tpk_q_ca02h <= mlc_ca01h | wt_ca01h | (DEMOTE == 1);
`endif
      tgwk_q_ca02h <= tgwk_ca01h;
      tgo_q_ca02h <= ({NW{tgb_ca01h}} & tsb_ca02h) | ({NW{!tgn_ca02h}} & tgo_q_ca02h);   // step 143   // and-or: the gate is tf_en
      tgr_q_ca02h <= ({$bits(tgr_q_ca02h){tgn_ca02h}} & $bits(tgr_q_ca02h)'(ret_ca01h)) | ({$bits(tgr_q_ca02h){!tgn_ca02h}} & tgr_q_ca02h);
      tgm_q_ca02h <= ({$bits(tgm_q_ca02h){tgn_ca02h}} & $bits(tgm_q_ca02h)'(mo_ca01h)) | ({$bits(tgm_q_ca02h){!tgn_ca02h}} & tgm_q_ca02h);
    end
  end
  always_ff @(posedge rau_core_clk) begin
    if (o_rst_r02h) apq_q_ca02h <= 1'b0;
    else apq_q_ca02h <= (apq_q_ca02h | adm_v_ca01h) & !mcw_ca02h;
  end
  // decline causes, registered (counted a cycle later); the fallback's flag
  logic dcq_nz_ca02h, edmf_q_ca02h;
  always_comb begin
    dcq_nz_ca02h = 1'b0;
    for (int i = 0; i < 6; i++) dcq_nz_ca02h = dcq_nz_ca02h | (|dcq_q_ca02h[i]);
  end
  logic dc_en_ca02h;
  assign dc_en_ca02h = dm_en_ca02h | dcq_nz_ca02h | (|dcfq_q_ca02h);   // step 173
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      for (int i = 0; i < 6; i++) dcq_q_ca02h[i] <= '0;
      edmf_q_ca02h <= 1'b0; dcfq_q_ca02h <= '0;
    end else if (dc_en_ca02h) begin
      for (int i = 0; i < 4; i++) dcfq_q_ca02h[i] <= dcf_ca02h[2 + i][0];   // step 173
      for (int i = 0; i < 6; i++) dcq_q_ca02h[i] <= dcsp_ca02h[2*i +: 2];
      edmf_q_ca02h <= dmdf_ca02h;
    end
  end

  // ---- Credits and the owned channels ----------------------------------------
  // fet_launch's pick register (the others are the events'), and fsel: the
  // picked warp's grid, held to the next pick. A launch's and a restore's
  // (WA re:WI-112: fet_mig's code_bounds on direction 1) load it alike, so
  // rau_intake's fclo/fchi show the picked warp's bounds two cycles after
  // it, when u_fl and u_fm sample their pay_d.
  logic [WW-1:0]  flw_q_ca02h;
  logic [WT1-1:0] flt_q_ca02h;
  // fsel_q, this module's own (fet_launch's live mask), loads at a launch
  // pick only, in the launch's gate; fselo_q, the output (rau_intake's PC and
  // fet_mig's code bounds), at a launch or a restore pick (WA re:WI-117 (3c))
  logic [NG-1:0]  fsel_q_ca02h;
  (* keep *) logic [NG-1:0]  fselo_q_ca02h;
  logic [NG-1:0]  fseln_ca02h; logic [WSL-1:0] fctn_ca02h; logic [4:0] fwin_ca02h;
  always_comb begin
    fseln_ca02h = '0; fctn_ca02h = '0; fwin_ca02h = '0;
    for (int c = 0; c < NW; c++) begin
      fseln_ca02h = fseln_ca02h | ({NG{hpk_q_ca02h[c]}} & (NG'(1) << cgr_q_ca02h[c]));
      fctn_ca02h  = fctn_ca02h  | ({WSL{hpk_q_ca02h[c]}} & ccta_q_ca02h[c]);
      fwin_ca02h  = fwin_ca02h  | ({5{hpk_q_ca02h[c]}} & cwic_q_ca02h[c]);
    end
  end
  logic [WSL-1:0] fct_q_ca02h; logic [4:0] fwi_q_ca02h;
  logic fl_en_ca02h;
  assign fl_en_ca02h = fnv_ca02h;
  logic fs_en_ca02h;   // a launch pick or a restore pick
`ifdef CCV_MUT_FSEL_LAUNCH_ONLY   // run-rtl.sh's mutant: the output fsel loads at a launch only
  assign fs_en_ca02h = fnv_ca02h;
`else
  assign fs_en_ca02h = fnv_ca02h | d1v_q_ca02h;
`endif
  always_ff @(posedge rau_core_clk) begin
    if (fl_en_ca02h) begin flw_q_ca02h <= eaow_s_ca02h; flt_q_ca02h <= eaot_s_ca02h; fct_q_ca02h <= fctn_ca02h; fwi_q_ca02h <= fwin_ca02h;
                           fsel_q_ca02h <= fseln_ca02h; end
  end
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) fselo_q_ca02h <= '0;
    else if (fs_en_ca02h) fselo_q_ca02h <= fseln_ca02h;
  end
  // syu_alloc's slot: an admission's is rau_admit's held payload
  logic [WSL-1:0] psys_ca02h;
  assign psys_ca02h = (esyo_q_ca02h == 2'd1) ? adm_s_ca01h : esys_q_ca02h;

  // payloads, from the pick registers and the tables (which hold)
  logic [WSL-1:0]  ps_ca02h;
  logic [WTH-1:0]  pth_ca01h, fth_ca02h;
  logic [10:0]     nl_ca02h;
  logic [NW-1:0]   smask_ca01h;
  logic [WW-1:0]   slast_ca01h;
  logic [1:0]      ao_pay_op_ca02h;
  logic [WCT-1:0]  ao_pay_ct_ca02h;
  logic [4:0]      ao_pay_wic_ca02h;
  logic [WBC-1:0]  ao_pay_bc_ca02h;
  logic [WSL-1:0]  ao_pay_s_ca02h;
  logic [WBB-1:0]  sy_pay_bb_ca02h;
  logic [WBC-1:0]  sy_pay_bc_ca02h;
  logic [NW-1:0]   sy_pay_m_ca02h;
  logic [WW-1:0]   sy_pay_w_ca02h;
  logic [4:0]      sy_pay_ll_ca02h;
  logic [NW-1:0]   fl_pay_m_ca02h;
  logic [WSA-1:0]  mc_pay_sb_ca01h, mc_pay_sl_ca01h;
  always_comb begin
    // ooe_alloc: a launch or restore-allocate carries the CTA's fields (L1)
    ps_ca02h   = oscta_ca02h;
    ao_pay_op_ca02h  = eaop_s_ca02h;
    if (eaop_s_ca02h == 2'd1 || eaop_s_ca02h == 2'd2) begin
      ao_pay_ct_ca02h  = sct_ca01h[ps_ca02h * WCT +: WCT];   // rau_admit's, stable from jl to the retire
      ao_pay_wic_ca02h = oswic_ca02h;
      ao_pay_bc_ca02h  = sbc_q_ca02h[ps_ca02h];
      ao_pay_s_ca02h   = ps_ca02h;
    end else begin
      ao_pay_ct_ca02h = '0; ao_pay_wic_ca02h = '0; ao_pay_bc_ca02h = '0; ao_pay_s_ca02h = '0;
    end
    // syu_alloc: the alloc op's mask and last warp from rau_admit's held
    // payload (wic follows context order, so the last is the highest)
    smask_ca01h = adm_m_ca01h; slast_ca01h = '0;
    for (int c = 0; c < NW; c++) if (adm_m_ca01h[c]) slast_ca01h = WW'(c);
    pth_ca01h = gth_ca01h[adm_g_ca01h * WTH +: WTH];
    sy_pay_bb_ca02h = '0; sy_pay_bc_ca02h = '0; sy_pay_m_ca02h = '0; sy_pay_w_ca02h = '0; sy_pay_ll_ca02h = '0;
    case (esyo_q_ca02h)
      2'd0: begin sy_pay_bc_ca02h = sbc_q_ca02h[psys_ca02h];
                  sy_pay_bb_ca02h = sy_pay_bc_ca02h != '0 ? sbb_q_ca02h[psys_ca02h] : '0; end
      2'd1: begin sy_pay_bc_ca02h = adm_bc_ca01h;
                  sy_pay_bb_ca02h = sy_pay_bc_ca02h != '0 ? adm_bb_ca01h : '0;
                  sy_pay_m_ca02h = smask_ca01h; sy_pay_w_ca02h = slast_ca01h; sy_pay_ll_ca02h = 5'(pth_ca01h - 1'b1); end
      default: sy_pay_w_ca02h = esyw_q_ca02h;
    endcase
    // fet_launch's live mask: min(32, T - 32 * wic) lanes
    fth_ca02h = '0;
    for (int g = 0; g < NG; g++) fth_ca02h = fth_ca02h | ({WTH{fsel_q_ca02h[g]}} & gth_ca01h[g * WTH +: WTH]);
    nl_ca02h  = fth_ca02h - {fwi_q_ca02h, 5'd0};
    fl_pay_m_ca02h  = nl_ca02h >= 11'd32 ? '1 : NW'((NW+1)'(1) << nl_ca02h[5:0]) - NW'(1);
    // miu_cta's SPM interval, from rau_admit's held payload (an empty one: 128, 0)
    if (adm_sb_ca01h == adm_sl_ca01h[WGB-1:0] && adm_sl_ca01h[WGR-1] == 1'b0) begin
      mc_pay_sb_ca01h = WSA'(128); mc_pay_sl_ca01h = '0;
    end else begin
      mc_pay_sb_ca01h = {adm_sb_ca01h, 7'd0};
      mc_pay_sl_ca01h = {adm_sl_ca01h[WSA-8:0], 7'd0} - WSA'(1);
    end
  end

  localparam logic [31:0] TH21 = {16'd2, 16'd1};
  localparam logic [47:0] TH321 = {16'd3, 16'd2, 16'd1};
  logic [1:0] aothr_ca02h, dmthr_ca02h, sythr_ca02h, mcthr_ca02h;
  logic [2:0] rmthr_ca02h, fmthr_ca02h, pmthr_ca02h;
  // miu_cta and syu_alloc leave the cycle after their decision, as ooe_alloc
  // does (WA: CCV_RAU_ADMIT_LAT 10, the search plus one): each port's valid
  // is a kept copy of its event flop (mcv_q, esyv_q; NGD-7), not the end's
  // valid flop a cycle on. The end's want is still the event flop, so its go
  // (every want goes: the decision read the credit view, sy_go/mc_go) spends
  // the credit in the valid's own cycle and the count falls at the next edge,
  // as the views (sycr_q, mccr_q) and the quiesced flop's CR term expect. The
  // payload is the send stage's register (pdq_u_sy, pdq_u_mc), loaded with
  // the event flop, so it lands a cycle after the valid.
  (* keep *) logic syvo_q_ca02h, mcvo_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (o_rst_r02h) begin
      syvo_q_ca02h <= 1'b0; mcvo_q_ca02h <= 1'b0;
    end else begin
      syvo_q_ca02h <= sy_w_ca02h; mcvo_q_ca02h <= mcw_ca02h;
    end
  end
  logic sygo_ca02h, mcgo_ca02h;   // the ends' go
  `CCV_ASSERT(sy_go, rst_r02h || sygo_ca02h == esyv_q_ca02h)
  `CCV_ASSERT(mc_go, rst_r02h || mcgo_ca02h == mcv_q_ca02h)
  `CCV_ASSERT(syv_copy, rst_r02h || syvo_q_ca02h == esyv_q_ca02h)
  `CCV_ASSERT(mcv_copy, rst_r02h || mcvo_q_ca02h == mcv_q_ca02h)
  assign syav_ca02h = syvo_q_ca02h;
  assign mcv_ca02h  = mcvo_q_ca02h;
  // the kill at the send stage (WA re:WI-113 (4); PI-7 (3), the model's
  // checkPcaGuarantees): a send decided before the kill leaves a cycle later,
  // after kill_valid, so a restore-allocate (op 2) or a migration trio for a
  // warp in the kill (kin: the kill's own mask at kv, kmask_c through kwait
  // and kend) does not go. The forced direction-1 trio, its want a cycle
  // before kv, leaves with kill_valid as before.
  // The drop is taken after go, not at the want (the 0280cc7f3 gate: kin at
  // the senders' wants was 15.2 against the 7.25 a want is required at, and
  // the kill ports ran through to them, NGD-5): each of the four senders'
  // valid and payload registers are this module's own (the no_flop end's
  // form, ccv_common_cr_src FLOPPED 0), its valid a flop of go less the
  // drop, and a dropped send's credit comes back as the end's refund the
  // cycle after (REFUND_W 1). The decisions' credit views (aocr_q, rmcr_q,
  // fmcr_q, pmcr_q) see it spent for the two cycles: a decline, never an
  // overdraw.
  logic          aokx_ca02h;  // ooe_alloc's restore-allocate is for a warp in the kill
  logic          mgkx_ca02h;  // the trio is for a warp in the kill
  assign aokx_ca02h = |(hpk_q_ca02h & ~qsq0_ca02h & kin_ca02h);
  assign mgkx_ca02h = |((d1oh_q_ca02h | hd0_q_ca02h) & kin_ca02h);
  logic          aok_ca02h, mgk_ca02h;   // the drops as taken
`ifdef CCV_MUT_MIG_IN_KILL   // run-rtl.sh's mutant: the sends decided before the kill leave after kill_valid
  assign aok_ca02h = 1'b0;
  assign mgk_ca02h = 1'b0;
`else
  assign aok_ca02h = aokx_ca02h;
  assign mgk_ca02h = mgkx_ca02h;
`endif
  logic aogo_ca02h, rmgo_ca02h, fmgo_ca02h, pmgo_ca02h;   // the ends' go
  // the valid flops (each a flop of go less the drop) and the drops (the
  // refund), reset with the ends
  logic aovq_q_ca02h, rmvq_q_ca02h, fmvq_q_ca02h, pmvq_q_ca02h;
  logic aodr_q_ca02h, rmdr_q_ca02h, fmdr_q_ca02h, pmdr_q_ca02h;
  // one gate for the eight: a go needs its want (the event flops), and each
  // flop clears the cycle after it is set
  logic kd_en_ca02h;
  assign kd_en_ca02h = !rsto_cr02h_n | eaov_s_ca02h | emgv_q_ca02h |
                       aovq_q_ca02h | rmvq_q_ca02h | fmvq_q_ca02h | pmvq_q_ca02h |
                       aodr_q_ca02h | rmdr_q_ca02h | fmdr_q_ca02h | pmdr_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (!rsto_cr02h_n) begin
      aovq_q_ca02h <= 1'b0; rmvq_q_ca02h <= 1'b0; fmvq_q_ca02h <= 1'b0; pmvq_q_ca02h <= 1'b0;
      aodr_q_ca02h <= 1'b0; rmdr_q_ca02h <= 1'b0; fmdr_q_ca02h <= 1'b0; pmdr_q_ca02h <= 1'b0;
    end else if (kd_en_ca02h) begin
      aovq_q_ca02h <= aogo_ca02h & !aok_ca02h;
      rmvq_q_ca02h <= rmgo_ca02h & !mgk_ca02h;
      fmvq_q_ca02h <= fmgo_ca02h & !mgk_ca02h;
      pmvq_q_ca02h <= pmgo_ca02h & !mgk_ca02h;
      aodr_q_ca02h <= aogo_ca02h & aok_ca02h;
      rmdr_q_ca02h <= rmgo_ca02h & mgk_ca02h;
      fmdr_q_ca02h <= fmgo_ca02h & mgk_ca02h;
      pmdr_q_ca02h <= pmgo_ca02h & mgk_ca02h;
    end
  end
  // the receiver never sees a dropped send: a go is a valid or a drop, never both
  `CCV_ASSERT(drop_excl, !(aovq_q_ca02h & aodr_q_ca02h) && !(rmvq_q_ca02h & rmdr_q_ca02h) &&
                         !(fmvq_q_ca02h & fmdr_q_ca02h) && !(pmvq_q_ca02h & pmdr_q_ca02h))
  // the refunds as the ends take them (run-rtl.sh's mutant CCV_MUT_REFUND_TWICE,
  // WA re:WI-117 (1a)(i): the go's own cycle refunds too, so a drop counts its
  // credit twice and the count leaves [0, DEPTH], cr_src's cr_bound)
  logic aorf_ca02h, rmrf_ca02h, fmrf_ca02h, pmrf_ca02h;
`ifdef CCV_MUT_REFUND_TWICE
  assign aorf_ca02h = aodr_q_ca02h | (aogo_ca02h & aok_ca02h);
  assign rmrf_ca02h = rmdr_q_ca02h | (rmgo_ca02h & mgk_ca02h);
  assign fmrf_ca02h = fmdr_q_ca02h | (fmgo_ca02h & mgk_ca02h);
  assign pmrf_ca02h = pmdr_q_ca02h | (pmgo_ca02h & mgk_ca02h);
`else
  assign aorf_ca02h = aodr_q_ca02h;
  assign rmrf_ca02h = rmdr_q_ca02h;
  assign fmrf_ca02h = fmdr_q_ca02h;
  assign pmrf_ca02h = pmdr_q_ca02h;
`endif
  `CCV_ASSERT_T(mig_in_kill, !(aovq_q_ca02h && `CCV_PAST(aogo_ca02h && aokx_ca02h)) &&
                             !(rmvq_q_ca02h && `CCV_PAST(rmgo_ca02h && mgkx_ca02h)) &&
                             !(fmvq_q_ca02h && `CCV_PAST(fmgo_ca02h && mgkx_ca02h)) &&
                             !(pmvq_q_ca02h && `CCV_PAST(pmgo_ca02h && mgkx_ca02h)))
  assign aocr_q_ca02h = eaov_s_ca02h ? {1'b0, aothr_ca02h[1]} : aothr_ca02h;
  assign dmcr_q_ca02h = edmv_q_ca02h ? {1'b0, dmthr_ca02h[1]} : dmthr_ca02h;
  assign sycr_q_ca02h = esyv_q_ca02h ? {1'b0, sythr_ca02h[1]} : sythr_ca02h;
  assign mccr_q_ca02h = mcv_q_ca02h ? {1'b0, mcthr_ca02h[1]} : mcthr_ca02h;
  assign flcr_q_ca02h = flthr_ca02h[1:0];
  assign rmcr_q_ca02h = emgv_q_ca02h ? rmthr_ca02h[2:1] : rmthr_ca02h[1:0];
  assign fmcr_q_ca02h = emgv_q_ca02h ? fmthr_ca02h[2:1] : fmthr_ca02h[1:0];
  assign pmcr_q_ca02h = emgv_q_ca02h ? pmthr_ca02h[2:1] : pmthr_ca02h[1:0];
  // option D: each channel's payload, registered with its want (the send stage)
  logic [$bits({ao_pay_s_ca02h, ao_pay_bc_ca02h, ao_pay_wic_ca02h, ao_pay_ct_ca02h, eaot_s_ca02h, eaow_s_ca02h, ao_pay_op_ca02h})-1:0] pdq_u_ao_ca02h;
  logic [$bits({sy_pay_ll_ca02h, sy_pay_w_ca02h, sy_pay_m_ca02h, sy_pay_bc_ca02h, sy_pay_bb_ca02h, psys_ca02h, esyo_q_ca02h})-1:0] pdq_u_sy_ca02h;
  logic [$bits({mlo_ca01h, mcl_ca01h, mcb_ca01h, mlb_ca01h, mc_pay_sl_ca01h, mc_pay_sb_ca01h, adm_s_ca01h})-1:0] pdq_u_mc_ca02h;
  logic [$bits({fl_pay_m_ca02h, fct_q_ca02h, asid_ca01h})-1:0] pdq_u_fla_ca02h;
  logic [$bits({flt_q_ca02h, flw_q_ca02h})-1:0] pdq_u_flb_ca02h;
  logic [$bits({emgd_s_ca02h, emgw_s_ca02h})-1:0] pdq_u_rm_ca02h;
  logic [$bits({asid_ca01h, emgd_s_ca02h, emgt_s_ca02h, emgw_s_ca02h})-1:0] pdq_u_fm_ca02h;
  logic [$bits({emgp_s_ca02h, emgd_s_ca02h, emgw_s_ca02h})-1:0] pdq_u_pm_ca02h;
  logic pdao_en_ca02h;
  assign pdao_en_ca02h = eaov_s_ca02h;
  logic pddm_en_ca02h;
  assign pddm_en_ca02h = edmv_q_ca02h;
  logic pdsy_en_ca02h;
  assign pdsy_en_ca02h = esyv_q_ca02h;
  logic pdmc_en_ca02h;
  assign pdmc_en_ca02h = mcv_q_ca02h;
  logic pdfl_en_ca02h;
  assign pdfl_en_ca02h = fl_w_ca02h;
  logic pdmg_en_ca02h;
  assign pdmg_en_ca02h = emgv_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (pdao_en_ca02h) pdq_u_ao_ca02h <= {ao_pay_s_ca02h, ao_pay_bc_ca02h, ao_pay_wic_ca02h, ao_pay_ct_ca02h, eaot_s_ca02h, eaow_s_ca02h, ao_pay_op_ca02h};
    if (pdsy_en_ca02h) pdq_u_sy_ca02h <= {sy_pay_ll_ca02h, sy_pay_w_ca02h, sy_pay_m_ca02h, sy_pay_bc_ca02h, sy_pay_bb_ca02h, psys_ca02h, esyo_q_ca02h};
    if (pdmc_en_ca02h) pdq_u_mc_ca02h <= {mlo_ca01h, mcl_ca01h, mcb_ca01h, mlb_ca01h, mc_pay_sl_ca01h, mc_pay_sb_ca01h, adm_s_ca01h};
    if (pdfl_en_ca02h) pdq_u_fla_ca02h <= {fl_pay_m_ca02h, fct_q_ca02h, asid_ca01h};
    if (pdfl_en_ca02h) pdq_u_flb_ca02h <= {flt_q_ca02h, flw_q_ca02h};
    if (pdmg_en_ca02h) pdq_u_rm_ca02h <= {emgd_s_ca02h, emgw_s_ca02h};
    if (pdmg_en_ca02h) pdq_u_fm_ca02h <= {{WAS{emgd_s_ca02h}} & asid_ca01h, emgd_s_ca02h, emgt_s_ca02h, emgw_s_ca02h};
    if (pdmg_en_ca02h) pdq_u_pm_ca02h <= {emgp_s_ca02h, emgd_s_ca02h, emgw_s_ca02h};
  end
  // syu_alloc's and miu_cta's payloads, a cycle after their valid (syvo_q, mcvo_q)
  assign {syll_ca03h, syw_ca03h, sym_ca03h, sybc_ca03h, sybb_ca03h, sys_ca03h, syop_ca03h} = pdq_u_sy_ca02h;
  assign {mclo_ca03h, mccl_ca03h, mccb_ca03h, mclb_ca03h, mcsl_ca03h, mcsb_ca03h, mcs_ca03h} = pdq_u_mc_ca02h;
  // each channel's credit count: CR, credits not home, for the quiesced flop (WA rev 244)
  localparam int CRW = $clog2(CR_DEPTH + 1);
  logic [CRW-1:0] crq_ca02h [8];   // ao, dm, sy, mc, fl, rm, fm, pm
  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CR_DEPTH), .AVAIL(CR_AVAIL),
    .PAY_W(2 + WW + WT1 + WCT + 5 + WBC + WSL), .NTHR(2), .THRESH(TH21), .THR_OUT(1'b1), .REFUND_W(1)) u_ao (
    .clk(rau_core_clk), .rst_n(rsto_cr02h_n), .want(eaov_s_ca02h), .stall(1'b0), .credit_in(aocr_ca01h),
    .refund_n(aorf_ca02h), .lead_d(1'b0),
    .pay_d(pdq_u_ao_ca02h),
    .go(aogo_ca02h), .valid_o(), .lead_o(), .pay_o(),
    .count_q(crq_ca02h[0]), .thr_q(aothr_ca02h));
  logic [2 + WW + WT1 + WCT + 5 + WBC + WSL - 1:0] aopy_q_ca03h;   // the payload follows the valid flop
  logic aopy_en_ca02h;
  assign aopy_en_ca02h = aovq_q_ca02h;
  always_ff @(posedge rau_core_clk) if (aopy_en_ca02h) aopy_q_ca03h <= pdq_u_ao_ca02h;
  assign aov_ca02h = aovq_q_ca02h;
  assign {aos_ca03h, aobc_ca03h, aowic_ca03h, aoct_ca03h, aot_ca03h, aow_ca03h, aop_ca03h} = aopy_q_ca03h;
  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CR_DEPTH), .AVAIL(CR_AVAIL), .PAY_W(WW),
    .NTHR(2), .THRESH(TH21), .THR_OUT(1'b1)) u_dm (
    .clk(rau_core_clk), .rst_n(rsto_cr02h_n), .want(edmv_q_ca02h), .stall(1'b0), .credit_in(dmcr_ca01h),
    .refund_n(1'b0), .lead_d(1'b0), .pay_d(pdq_u_dm_ca02h),
    .go(), .valid_o(dmv_ca02h), .lead_o(), .pay_o(dmw_ca03h), .count_q(crq_ca02h[1]), .thr_q(dmthr_ca02h));
  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CR_DEPTH), .AVAIL(CR_AVAIL),
    .PAY_W(2 + WSL + WBB + WBC + NW + WW + 5), .NTHR(2), .THRESH(TH21), .THR_OUT(1'b1)) u_sy (
    .clk(rau_core_clk), .rst_n(rsto_cr02h_n), .want(esyv_q_ca02h), .stall(1'b0), .credit_in(sycr_ca01h),
    .refund_n(1'b0), .lead_d(1'b0),
    .pay_d('0),   // valid_o and pay_o unused: the port is syvo_q and pdq_u_sy (as u_ao's)
    .go(sygo_ca02h), .valid_o(), .lead_o(), .pay_o(),
    .count_q(crq_ca02h[2]), .thr_q(sythr_ca02h));
  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CR_DEPTH), .AVAIL(CR_AVAIL),
    .PAY_W(WSL + 2 * WSA + 3 * 64 + 48), .NTHR(2), .THRESH(TH21)) u_mc (
    .clk(rau_core_clk), .rst_n(rsto_cr02h_n), .want(mcv_q_ca02h), .stall(1'b0), .credit_in(mccr_ca01h),
    .refund_n(1'b0), .lead_d(1'b0),
    .pay_d('0),   // valid_o and pay_o unused: the port is mcvo_q and pdq_u_mc (as u_ao's)
    .go(mcgo_ca02h), .valid_o(), .lead_o(), .pay_o(),
    .count_q(crq_ca02h[3]), .thr_q(mcthr_ca02h));
  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CR_DEPTH), .AVAIL(CR_AVAIL),
    .PAY_W(WW + WT1 + 64 + 96 + WAS + WSL + NW), .NTHR(3), .THRESH(TH321), .THR_OUT(1'b1)) u_fl (
    .clk(rau_core_clk), .rst_n(rsto_cr02h_n), .want(fl_w_ca02h), .stall(1'b0), .credit_in(flcr_ca01h),
    .refund_n(1'b0), .lead_d(1'b0),
    .pay_d({pdq_u_fla_ca02h, fchi_ca01h, fclo_ca01h, fpc_ca01h, pdq_u_flb_ca02h}),
    .go(), .valid_o(flv_ca02h), .lead_o(),
    .pay_o({flm_ca03h, fls_ca03h, flas_ca03h, flcb_ca03h, flpc_ca03h, flt_ca03h, flw_ca03h}),
    .count_q(crq_ca02h[4]), .thr_q(flthr_ca02h));
  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CR_DEPTH), .AVAIL(CR_AVAIL), .PAY_W(WW + 1),
    .NTHR(3), .THRESH(TH321), .THR_OUT(1'b1), .REFUND_W(1)) u_rm (
    .clk(rau_core_clk), .rst_n(rsto_cr02h_n), .want(emgv_q_ca02h), .stall(1'b0), .credit_in(rmcr_ca01h),
    .refund_n(rmrf_ca02h), .lead_d(1'b0), .pay_d(pdq_u_rm_ca02h),
    .go(rmgo_ca02h), .valid_o(), .lead_o(), .pay_o(), .count_q(crq_ca02h[5]), .thr_q(rmthr_ca02h));
  logic [WW:0] rmpy_q_ca03h;
  // the trio's three payloads share one gate (rm's alone is 6 flops, CG-4)
  logic mgpy_en_ca02h;
  assign mgpy_en_ca02h = rmvq_q_ca02h | fmvq_q_ca02h | pmvq_q_ca02h;
  always_ff @(posedge rau_core_clk) if (mgpy_en_ca02h) rmpy_q_ca03h <= pdq_u_rm_ca02h;
  assign rmv_ca02h = rmvq_q_ca02h;
  assign {rmd_ca03h, rmw_ca03h} = rmpy_q_ca03h;
  // fet_mig's code_bounds: rau_intake's fclo/fchi at pay_d's sample, the cycle
  // after go (as u_fl's), masked by the direction pdq_u_fm holds
  logic fmdq_ca02h;
  assign fmdq_ca02h = pdq_u_fm_ca02h[WW + WT1];
  logic [63:0] fmcbd_ca02h;
  assign fmcbd_ca02h = {64{fmdq_ca02h}} & {fchi_ca01h[47:16], fclo_ca01h[47:16]};
  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CR_DEPTH), .AVAIL(CR_AVAIL), .PAY_W(WAS + 1 + WT1 + WW + 64),
    .NTHR(3), .THRESH(TH321), .THR_OUT(1'b1), .REFUND_W(1)) u_fm (
    .clk(rau_core_clk), .rst_n(rsto_cr02h_n), .want(emgv_q_ca02h), .stall(1'b0), .credit_in(fmcr_ca01h),
    .refund_n(fmrf_ca02h), .lead_d(1'b0), .pay_d({pdq_u_fm_ca02h, 64'd0}),   // pay_o unused: the payload is fmpy_q (NGD-5: no input logic into a child)
    .go(fmgo_ca02h), .valid_o(), .lead_o(), .pay_o(),
    .count_q(crq_ca02h[6]), .thr_q(fmthr_ca02h));
  logic [WAS + 1 + WT1 + WW + 64 - 1:0] fmpy_q_ca03h;
  always_ff @(posedge rau_core_clk) if (mgpy_en_ca02h) fmpy_q_ca03h <= {pdq_u_fm_ca02h, fmcbd_ca02h};
  assign fmv_ca02h = fmvq_q_ca02h;
  assign {fmas_ca03h, fmd_ca03h, fmt_ca03h, fmw_ca03h, fmcb_ca03h} = fmpy_q_ca03h;
  logic pmvi_ca02h;
  ccv_common_cr_src #(.FLOPPED(1'b0), .DEPTH(CR_DEPTH), .AVAIL(CR_AVAIL), .PAY_W(WW + 1 + WPL),
    .NTHR(3), .THRESH(TH321), .THR_OUT(1'b1), .REFUND_W(1)) u_pm (
    .clk(rau_core_clk), .rst_n(rsto_cr02h_n), .want(emgv_q_ca02h), .stall(1'b0), .credit_in(pmcr_ca01h),
    .refund_n(pmrf_ca02h), .lead_d(1'b0), .pay_d(pdq_u_pm_ca02h),
    .go(pmgo_ca02h), .valid_o(), .lead_o(), .pay_o(),
    .count_q(crq_ca02h[7]), .thr_q(pmthr_ca02h));
  logic [WW + 1 + WPL - 1:0] pmpy_q_ca03h;
  always_ff @(posedge rau_core_clk) if (mgpy_en_ca02h) pmpy_q_ca03h <= pdq_u_pm_ca02h;
  assign pmvi_ca02h = pmvq_q_ca02h;
  assign {pmp_ca03h, pmd_ca03h, pmw_ca03h} = pmpy_q_ca03h;
`ifdef CCV_MUT_PCA_LATE   // run-rtl.sh's mutant (re:PI-14 (2)): pca_mig leaves 3 cycles after rcu_mig and fet_mig
  logic [2:0] pmlv_ca02h;
  always_ff @(posedge rau_core_clk) begin
    pmlv_ca02h <= {pmlv_ca02h[1:0], pmvi_ca02h};
  end
  assign pmv_ca02h = pmlv_ca02h[2];
`else
  assign pmv_ca02h = pmvi_ca02h;
`endif


  // ---- Outputs to the siblings: V, the events and the tables -----------------
  logic [WW-1:0] fwo_q_ca02h;
  logic fw_en_ca01h;
  assign fw_en_ca01h = stc_ca01h;
  always_ff @(posedge rau_core_clk) begin
    if (fw_en_ca01h) fwo_q_ca02h <= stw_ca01h;
  end
  logic [NS-1:0] crd_v_ca02h;
  always_comb
    for (int s = 0; s < NS; s++) crd_v_ca02h[s] = srt_v_dv_ca02h[s] & !ssf_v_dv_ca02h[s] & (sag_v_dv_ca02h[s] == 2'(DRR));
  // crl, crd's lead (rau_admit's drain gate, WA rev 276 (2)): crd_v rises at
  // the next edge only where ssf_v_dv falls (the syu free, sfr) or sag_v_dv
  // reaches DRR (it copies sag_q); srt_v_dv rises only with ssf or a young age.
  // sfr from sfv's and sfs's output copies (sfv_copy, sfs_copy; NGD-7).
  logic [NS-1:0] crl_v_ca02h;   // the lead from its flops
  always_comb
    for (int s = 0; s < NS; s++)
      crl_v_ca02h[s] = (sfvo_q_ca02h & (essfo_q_ca02h == WSL'(s))) |
                       ((sago_q_ca02h[s] == 2'(DRR)) & (sag_v_dv_ca02h[s] != 2'(DRR)));
  // crl from rau_ctx's own flops (sfvo_q, essfo_q, sago_q (sag_q's copy), sag_v_dv), no input
  // in its cone (WA rev 277 (iii))
  logic [NS-1:0] crl_o_ca02h;
`ifdef CCV_MUT_CRL_NOFREE   // run-rtl.sh's mutant: the lead without the free's term
  always_comb
    for (int s = 0; s < NS; s++)
      crl_o_ca02h[s] = (sago_q_ca02h[s] == 2'(DRR)) & (sag_v_dv_ca02h[s] != 2'(DRR));
`else
  assign crl_o_ca02h = crl_v_ca02h;
`endif
  // ctx_tb's led-by-crl check as an assertion (WA rev 277 (iii)): every rise
  // of crd was led by crl the cycle before
  `CCV_ASSERT_T(crd_led, rst_r02h || `CCV_PAST(rst_r02h) ||
                         (crd_v_ca02h & ~`CCV_PAST(crd_v_ca02h) & ~`CCV_PAST(crl_o_ca02h)) == '0)
  assign cfree_ca02h = isf_dv_ca02h;
  assign clive_ca02h = clive_q_ca02h;
  assign sfv_ca02h   = sfvo_q_ca02h;
  assign sfs_ca02h   = essfo_q_ca02h;   // read only with sfv
  logic rf_x_ca02h;   // rf's own expression, which rfo_q copies
  assign rf_x_ca02h  = (eaov_s_ca02h & (eaop_s_ca02h == 2'd0)) | (|hke_ca02h);
  // Each next value is reduced to "any bit" before the enable's choice, so
  // rf's copy shares no mux with hac_q, hpk_q or km_q: a shared mux hides
  // their enables from synthesis (CG-4, 96 flops at step 133's measure).
  logic [NW-1:0] rflv_n_ca02h;   // live rows' next value
  logic rfhac_a_ca02h, rfhpk_a_ca02h, rfkm_a_ca02h;   // any bit of each next value
  assign rflv_n_ca02h  = (dvr_en_ca02h & live_ca02h) | (~dvr_en_ca02h & live_dv_ca02h);
  assign rfhac_a_ca02h = !dmd_ca02h & (hac_en_ca02h ? (|actx1_ca02h) : (|hac_q_ca02h));
`ifdef CCV_MUT_RF_COPY   // run-rtl.sh's mutant: a free alone, less the next pick
  assign rfhpk_a_ca02h = 1'b0;
`else
  assign rfhpk_a_ca02h = hpk_en_ca02h ? (|pick_ca02h) : (|hpk_q_ca02h);
`endif
  assign rfkm_a_ca02h  = km_en_ca02h ? (|(kmask_c_ca01h & rflv_n_ca02h)) : (|(km_q_ca02h & rflv_n_ca02h));
  (* keep *) logic rfo_q_ca02h;   // rf's copy (NGD-7)
  always_ff @(posedge rau_core_clk) begin
    rfo_q_ca02h <= !rst_r02h & (((afr_ca02h | act_ca02h | hpkd_ca02h) & !rfhac_a_ca02h & !rfhpk_a_ca02h) |
                                (kendl_ca01h & rfkm_a_ca02h));
  end
  assign rf_ca02h    = rfo_q_ca02h;   // D:now
  // rau_dcu_clr (PF-63/64): one beat in the free's send cycle, from flops:
  // the ooe_alloc free's context going FREE (hfrf: not a PARKING warp's
  // free), a kill end's (hke: its mask's live contexts), all ones at a
  // machine check's end
  logic [NW-1:0] dclr_n_ca02h;
`ifdef CCV_MUT_DCU_CLR_SKIP_KILL   // run-rtl.sh's mutant (control dcu-clr-skip-kill)
  assign dclr_n_ca02h = {NW{ekev_q_ca02h & ekem_q_ca02h}} | hfrf_ca02h;   // D:now
`else
  assign dclr_n_ca02h = {NW{ekev_q_ca02h & ekem_q_ca02h}} | hfrf_ca02h | hke_ca02h;   // D:now
`endif
  // registered with the sends' valids (their send stage); the enable is
  // the flops it loads from, and its own
  logic [NW-1:0] dclr_q_ca02h;
  logic dclr_en_ca02h;
  assign dclr_en_ca02h = (ekev_q_ca02h & (ekem_q_ca02h | (|km_q_ca02h))) | (|hfr_q_ca02h) | (|dclr_q_ca02h);   // step 137
  always_ff @(posedge rau_core_clk) begin
    if (o_rst_r02h) dclr_q_ca02h <= '0;
    else if (dclr_en_ca02h) dclr_q_ca02h <= dclr_n_ca02h;
  end
`ifdef CCV_MUT_DCU_CLR_LATE   // run-rtl.sh's mutant (control dcu-clr-late): the beat a cycle late
  logic [NW-1:0] dclr_l_q_ca02h;
  logic dclrl_en_ca02h;
  assign dclrl_en_ca02h = |(dclr_q_ca02h ^ dclr_l_q_ca02h);
  always_ff @(posedge rau_core_clk) if (dclrl_en_ca02h) dclr_l_q_ca02h <= dclr_q_ca02h;
  assign dclr_ca02h = dclr_l_q_ca02h;
`else
  assign dclr_ca02h = dclr_q_ca02h;
`endif
  assign apend_ca02h = apq_q_ca02h;
  assign sret_ca02h  = srt_v_dv_ca02h;
  assign crd_ca02h   = crd_v_ca02h;
  assign crl_ca02h   = crl_o_ca02h;
  assign fsel_ca02h  = fselo_q_ca02h;
  assign fw_ca02h    = fwo_q_ca02h;
  always_comb begin
    for (int c = 0; c < NW; c++) begin
      cslot_ca02h[c * WSL +: WSL] = ccto_q_ca02h[c];
      cwic_ca02h[c * 5 +: 5]      = cwic_q_ca02h[c];
    end
    for (int i = 0; i < NS; i++) sgrid_ca02h[i * WGE +: WGE] = sgr_q_ca02h[i];
  end

  function automatic logic [31:0] pfx(input logic [31:0] x);   // pfx[k] = &x[k-1:0], pfx[0] = 1
    logic [31:0] p;
    p = x;
    for (int d = 1; d < 32; d = d * 2)
      for (int k = 31; k >= 0; k--) if (k >= d) p[k] = p[k] & p[k - d];
    pfx = {p[30:0], 1'b1};
  endfunction
  function automatic logic [31:0] inc2(input logic [31:0] a, input logic [1:0] i);
    logic [31:0] a1, a2, t; logic s1, s2;
    a1 = a ^ pfx(a);
    t  = pfx({1'b1, a[31:1]});
    a2 = {a[31:1] ^ t[30:0], a[0]};
    s1 = &a; s2 = &a[31:1];
    inc2 = (i == 2'd1) ? (s1 ? a : a1) : (i == 2'd2) ? (s2 ? '1 : a2) : a;
  endfunction
  // ---- Counters (ocnt 0, 7-15): a cycle after the decision -------------------
  // order here: launches, demotions, occmo3, P, credit, place, cap, kill,
  // restores, fallbacks (CSR 0x40, 0x5C-0x7C)
  (* keep *) logic [31:0] cnt_q_ca02h [NCN];
  logic [NCN-1:0] cnz_q_ca02h;   // each counter is nonzero
  logic [1:0]  cinc_ca02h  [NCN];
  logic [NCN-1:0] cclr_ca02h;
  // each counter's index in rau_kill's snapshot, 4 bits apiece, the first lowest
  always_comb begin
    cinc_ca02h[0] = {1'b0, fnv_ca02h};
    cinc_ca02h[1] = {1'b0, edmv_q_ca02h};
    for (int i = 0; i < 6; i++) cinc_ca02h[2 + i] = dcq_q_ca02h[i] + ((i >= 2) ? {1'b0, dcfq_q_ca02h[(i >= 2) ? i - 2 : 0]} : 2'd0);   // step 173
    cinc_ca02h[8] = {1'b0, eac_ca02h};   // D:now
    cinc_ca02h[9] = {1'b0, edmv_q_ca02h & edmf_q_ca02h};
    for (int i = 0; i < NCN; i++) cclr_ca02h[i] = ccc_q_ca02h & cco_q_ca02h[i];   // step 159
  end
  logic [NCN-1:0] cnz_d_ca02h;
  logic cz_en_ca02h;   // an increment, or a clear of a nonzero counter
  always_comb begin
    cz_en_ca02h = 1'b0;
    for (int i = 0; i < NCN; i++)   // step 145
      cz_en_ca02h |= (!cnz_q_ca02h[i] & ((i == 8) ? (eaov_q_ca02h & ((haca_q_ca02h & !hacd_q_ca02h) | hpka_q_ca02h)) : (cinc_ca02h[i] != '0))) |
                     (cclr_ca02h[i] & cnz_q_ca02h[i]);
  end
  `CCV_ASSERT(cz_cover, o_rst_r02h || cz_en_ca02h || cnz_d_ca02h == cnz_q_ca02h)
  always_ff @(posedge rau_core_clk) begin
    if (o_rst_r02h) cnz_q_ca02h <= '0;
    else if (cz_en_ca02h) cnz_q_ca02h <= cnz_d_ca02h;
  end
  for (genvar i = 0; i < NCN; i++) begin : g_cnt
    logic [31:0] sum_ca02h;
    if (i == 8) begin : g_c8   // step 142
      logic [31:0] a1_ca02h;
      assign a1_ca02h = cnt_q_ca02h[i] ^ pfx(cnt_q_ca02h[i]);
      assign sum_ca02h = cnt_q_ca02h[i] ^ ({32{cinc_ca02h[i][0] & !(&cnt_q_ca02h[i])}} & (cnt_q_ca02h[i] ^ a1_ca02h));
    end else begin : g_cx
      assign sum_ca02h = inc2(cnt_q_ca02h[i], cinc_ca02h[i]);
    end
    logic        cn_en_ca02h;
    assign cn_en_ca02h = (cclr_ca02h[i] & cnz_q_ca02h[i]) |
                         ((i == 8) ? (eaov_q_ca02h & ((haca_q_ca02h & !hacd_q_ca02h) | hpka_q_ca02h)) : (cinc_ca02h[i] != '0));   // step 144
    if (i == 8) begin : g_c8c
      `CCV_ASSERT(c8_cover, rst_r02h || !cinc_ca02h[i][0] || cn_en_ca02h)
    end
    if (i >= 2 && i < 8) begin : g_cxh   // re:WI-133 (ii): the upper bits on their own enable
      // A +1 changes bits [31:1] only on bit 0's carry, a +2 always (inc2 keeps bit 0).
      // So [31:1] load on a clear, a +2, or a +1 over a set bit 0, the counter's own
      // flop; bit 0 keeps cn_en. A clear loads them when it sets one (cinc 2 or 3).
      // Saturation and a +3 still hold (inc2), only their load is spent.
      logic cnh_en_ca02h;
      assign cnh_en_ca02h = (cclr_ca02h[i] & (cnz_q_ca02h[i] | cinc_ca02h[i][1])) | (cinc_ca02h[i] == 2'd2) |
                            ((cinc_ca02h[i] == 2'd1) & cnt_q_ca02h[i][0]);
      `CCV_ASSERT(cnh_cover, rst_r02h || !cn_en_ca02h || cnh_en_ca02h ||
                  (cclr_ca02h[i] ? 31'(cinc_ca02h[i] >> 1) : sum_ca02h[31:1]) == cnt_q_ca02h[i][31:1])
      always_ff @(posedge rau_core_clk) begin
        if (o_rst_r02h) cnt_q_ca02h[i] <= '0;
        else begin
          if (cn_en_ca02h) cnt_q_ca02h[i][0] <= cclr_ca02h[i] ? cinc_ca02h[i][0] : sum_ca02h[0];
          if (cnh_en_ca02h) cnt_q_ca02h[i][31:1] <= cclr_ca02h[i] ? 31'(cinc_ca02h[i] >> 1) : sum_ca02h[31:1];
        end
      end
    end else begin : g_cxa
      always_ff @(posedge rau_core_clk) begin
        if (o_rst_r02h) cnt_q_ca02h[i] <= '0;
        else if (cn_en_ca02h) cnt_q_ca02h[i] <= cclr_ca02h[i] ? 32'(cinc_ca02h[i]) : sum_ca02h;
      end
    end
    if (i == 8) begin : g_c8o   // step 150: ocnt's copy (NGD-7)
      (* keep *) logic [31:0] cno_q_ca02h;
      always_ff @(posedge rau_core_clk) begin
        if (o_rst_r02h) cno_q_ca02h <= '0;
        else if (cn_en_ca02h) cno_q_ca02h <= cclr_ca02h[i] ? 32'(cinc_ca02h[i]) : sum_ca02h;
      end
      `CCV_ASSERT(c8o_copy, cno_q_ca02h == cnt_q_ca02h[i])
      assign ocnt_ca02h[i * 32 +: 32] = cno_q_ca02h;
    end else begin : g_cxo
      assign ocnt_ca02h[i * 32 +: 32] = cnt_q_ca02h[i];
    end
    // and-or, not a hold mux (CG-4)
    assign cnz_d_ca02h[i] = (cnz_q_ca02h[i] & !cclr_ca02h[i]) | (cinc_ca02h[i] != '0);
  end

  // ---- Assertions ------------------------------------------------------------
  `CCV_ASSERT(pfc_kept, pfc_q_ca02h == WPL'($countones(pf_q_ca02h)))
  `CCV_ASSERT(prs_le_pfc, prs_q_ca02h <= pfc_q_ca02h)
  // re:WI-65 (4) (WA rev 138), from the rows, as the model's checkInvariants:
  // the migrations in flight are the demoting, parking and restoring rows,
  // never past the cap; the reserved places are the demoting rows and the
  // parking ones still to bind, the bound ones the rest that hold a place,
  // and free + bound = PLACES; a bind always finds its place free.
  logic [5:0] nmig_rows_ca02h;   // D:now
  assign nmig_rows_ca02h = 6'(pc32(qsd_ca02h | qsdx_ca02h | qspk_ca02h | qsr_ca02h));
  logic [5:0] nrsv_rows_ca02h;   // D:now
  assign nrsv_rows_ca02h = 6'(pc32(qsd_ca02h | qsdx_ca02h | (qspk_ca02h & cbp_q_ca02h)));
  logic [5:0] nbnd_rows_ca02h;   // D:now
  assign nbnd_rows_ca02h = 6'(pc32((qspk_ca02h & ~cbp_q_ca02h) | qspd_ca02h | qsr_ca02h));
  `CCV_ASSERT(mig_rows, 6'(mig_q_ca02h) == nmig_rows_ca02h)
  `CCV_ASSERT(mig_cap, nmig_rows_ca02h <= (CONC ? 6'(MIG_MAX) : 6'd1))
  `CCV_ASSERT(rsv_rows, 6'(prs_q_ca02h) == nrsv_rows_ca02h)
  `CCV_ASSERT(place_sum, 6'(pfc_q_ca02h) + nbnd_rows_ca02h == 6'(PLACES))
  `CCV_ASSERT(bind_has_place, !ebdv_q_ca02h || pf_q_ca02h[ebdp_q_ca02h])
  // kend after a wait: in_kill_end (C5, rau_ctx_in_chk), which replaced kend_after_kill
  `CCV_ASSERT(adm_held, !adm_v_ca01h || !(admc_q_ca02h || aev_q_ca02h))   // X2: the payload holds
`ifdef RAU_CTX_CHK
  logic srv_q_ca02h;   // the reserved waiter took its slot last cycle
  always_ff @(posedge rau_core_clk) srv_q_ca02h <= !rst_r02h & res_ca02h & hpkd_ca02h;
  // re:WI-65 (16): a stale reserved pick only when its head was served or left the order
  `CCV_ASSERT(pick_fresh, !stale_ca02h || (wr_ca02h && !frs_ca02h && (srv_q_ca02h || !ord_ca02h[c1rw_q_ca02h])))
`endif
  // the head is a senior, the batch's oldest (what the same-head test relies on)
  `CCV_ASSERT(head_in_batch, !fbwv_q_ca02h || (|(fbwoh_ca02h & sen_q_ca02h)))
  // the head changes only when served, no longer waiting, or a kill ended its wait
  `CCV_ASSERT(head_stable, !(fb_en_ca02h && fbwv_q_ca02h && fchg_ca02h && (|(fbwoh_ca02h & ord_ca02h))) ||
                           killing_ca01h || dead_ca01h)
`ifdef RAU_CTX_CHK
  // the fallback's liveness (WA re:WI-65 (14) (2)): cycles a wanted fallback has
  // waited on its victim (one exists: an ACTIVE tier-1 rank exiting or in flight)
  logic fbwt_ca02h;
  assign fbwt_ca02h = fbpot_ca02h & !bu_q_ca02h[0] & (dt_ca01h != '0) & fbge_q_ca02h &
                    !killing_ca01h & !dead_ca01h & !dmdt_ca02h & (|fbe_ca02h) & !fbvok_ca02h;
  logic [15:0] fbl_q_ca02h;
  logic fbl_en_ca02h;   // counting, or to clear
  assign fbl_en_ca02h = !fbwt_ca02h | (fbl_q_ca02h != '1);
  always_ff @(posedge rau_core_clk)
    if (rst_r02h) fbl_q_ca02h <= '0;
    else if (fbl_en_ca02h) fbl_q_ca02h <= {16{fbwt_ca02h}} & (fbl_q_ca02h + 16'd1);
  `CCV_ASSERT(fb_live, FB_LIVE == 0 || fbl_q_ca02h <= 16'(FB_LIVE))
`endif
  `CCV_ASSERT(one_effect, $countones(dmx_ca02h & (fr1_ca02h | act1_ca02h | pick_ca02h)) == 0)


`ifdef RAU_CTX_CHK
  // re:PI-14 (2) (WA rev 133): each demotion sends its pca_mig no later than 2
  // cycles after its rcu_mig and its fet_mig, so RCU's first row and FET's state
  // reach PCA no earlier than its command. Not on the formal list. Each channel
  // sends in order, so the n-th pca_mig answers the n-th rcu_mig and fet_mig.
  // The answered sends are the oldest, so after each cycle the unanswered ones
  // must all be from that cycle or the one before.
  logic [7:0] pmo_rn_ca02h, pmo_fn_ca02h;   // rcu_mig, fet_mig sends not yet answered
  logic [1:0] pmo_rh_ca02h, pmo_fh_ca02h;   // their sends, this cycle and the last
  always_ff @(posedge rau_core_clk) begin
    if (!rsto_cr02h_n) begin
      pmo_rn_ca02h <= '0; pmo_fn_ca02h <= '0; pmo_rh_ca02h <= '0; pmo_fh_ca02h <= '0;
    end else begin
      pmo_rn_ca02h <= pmo_rn_ca02h + 8'(rmv_ca02h) - 8'(pmv_ca02h);
      pmo_fn_ca02h <= pmo_fn_ca02h + 8'(fmv_ca02h) - 8'(pmv_ca02h);
      pmo_rh_ca02h <= {pmo_rh_ca02h[0], rmv_ca02h};
      pmo_fh_ca02h <= {pmo_fh_ca02h[0], fmv_ca02h};
    end
  end
  logic pmo_late_ca02h;
  assign pmo_late_ca02h = (pmo_rn_ca02h > 8'($countones(pmo_rh_ca02h))) ||
                        (pmo_fn_ca02h > 8'($countones(pmo_fh_ca02h)));
  `CCV_ASSERT(pca_mig_order, !pmo_late_ca02h)
`endif
`ifdef RAU_CTX_FV
  `include "rau_ctx_fv.svh"   // the formal harness (test/rau/)
`endif
`ifdef VERILATOR
`define RAU_CTX_IN_CHK
`elsif RAU_CTX_FV
`define RAU_CTX_IN_CHK
`endif
`ifdef RAU_CTX_IN_CHK   // test/rau/rau_ctx_in_chk.sv
  rau_ctx_in_chk #(.NW(NW), .WW(WW)) u_in_chk (
    .clk(rau_core_clk), .rst_n(rst_n),
    .dmv_ca02h(dmv_ca02h), .dmw_ca03h(dmw_ca03h),
    .rmv_ca02h(rmv_ca02h), .rmd_ca03h(rmd_ca03h), .rmw_ca03h(rmw_ca03h),
    .drv_ca00h(drv_ca00h), .drw_ca01h(drw_ca01h),
    .mdv_ca00h(mdv_ca00h), .mdw_ca01h(mdw_ca01h), .mdd_ca01h(mdd_ca01h),
    .adm_v_ca01h(adm_v_ca01h), .adm_m_ca01h(adm_m_ca01h), .cfree_ca02h(cfree_ca02h),
    .kv_ca01h(kv_ca01h), .kwait_ca01h(kwait_ca01h), .kend_ca01h(kend_ca01h), .dead_ca01h(dead_ca01h),
    .kmask_c_ca01h(kmask_c_ca01h));
`endif
`ifdef RAU_CTX_CHK
  // each output's copy holds its register's value (NGD-7)
  for (genvar c = 0; c < NW; c++) begin : g_cpy
    `CCV_ASSERT(cslot_copy, rst_r02h || ccto_q_ca02h[c] == ccta_q_ca02h[c])
  end
  `CCV_ASSERT(clive_copy, rst_r02h || clive_q_ca02h == live_dv_ca02h)
  // the two agree from each launch pick (fsel_q holds until the next)
  `CCV_ASSERT_T(fsel_copy, rst_r02h || !`CCV_PAST(fl_en_ca02h && !rst_r02h) || fselo_q_ca02h == fsel_q_ca02h)
  `CCV_ASSERT(rf_copy, rst_r02h || rfo_q_ca02h == rf_x_ca02h)
  for (genvar c = 0; c < NW; c++) begin : g_tcp
    `CCV_ASSERT(crst_form, rst_r02h || !row_en_ca02h[c] ||
      ((rsld_ca02h[c] | (rskp_ca02h[c] & crst_q_ca02h[c])) == crst_v_ca02h[c]))
    `CCV_ASSERT(tcp_form, rst_r02h || !row_en_ca02h[c] ||
      (((({WT1{t1ld_ca02h[c]}} & eaot_s_ca02h) | ({WT1{t1kp_ca02h[c]}} & ct1_q_ca02h[c])) == ct1_v_ca02h[c]) &&
       ((({WPL{plld_ca02h[c]}} & ebdp_q_ca02h) | ({WPL{plkp_ca02h[c]}} & cpl_q_ca02h[c])) == cpl_v_ca02h[c])))
  end
  `CCV_ASSERT(sfv_copy, rst_r02h || sfvo_q_ca02h == (esyv_q_ca02h & (esyo_q_ca02h == 2'd0)))
  `CCV_ASSERT(sfs_copy, rst_r02h || !sfvo_q_ca02h || (esk_q_ca02h == 4'b0100 && essfo_q_ca02h == esys_q_ca02h))
`endif
`undef RAU_CTX_IN_CHK
  // ---- channel ends (WA re:WI-108; WI-106 (i), (6)) ------------------------
  // The sibling level's input flop, captured every cycle: the I wakes' gate
  // reads it, never the port (CG-5). Counted in the module's allowance.
  logic sibi_q_ca02h;
  always_ff @(posedge rau_core_clk) sibi_q_ca02h <= sibi_ca01h;
  // C: a context not FREE, or an admission pending (both own flops)
  logic wkc_ca02h;
  assign wkc_ca02h = (|live_dv_ca02h) | apq_q_ca02h;
  logic wki_ca02h;
  assign wki_ca02h = sibi_q_ca02h;
  logic wkr_ca02h;   // the wakes' reset value: 1, held through reset
`ifdef CCV_MUT_WAKE_RST0   // control c1
  assign wkr_ca02h = 1'b0;
`else
  assign wkr_ca02h = 1'b1;
`endif
  (* keep *) logic wkdm_q_ca02h, wkrm_q_ca02h, wkfm_q_ca02h, wkpm_q_ca02h;
  (* keep *) logic wkao_q_ca02h, wkmc_q_ca02h, wksy_q_ca02h, wkfl_q_ca02h;
  // one gate of 8 (CG-4): a flop whose level did not change reloads its value
  logic wkp_en_ca02h;
  assign wkp_en_ca02h = (wkc_ca02h ^ wkdm_q_ca02h) | (wki_ca02h ^ wkao_q_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (o_rst_r02h) begin
      wkdm_q_ca02h <= wkr_ca02h; wkrm_q_ca02h <= wkr_ca02h; wkfm_q_ca02h <= wkr_ca02h; wkpm_q_ca02h <= wkr_ca02h;
      wkao_q_ca02h <= wkr_ca02h; wkmc_q_ca02h <= wkr_ca02h; wksy_q_ca02h <= wkr_ca02h; wkfl_q_ca02h <= wkr_ca02h;
    end else if (wkp_en_ca02h) begin
      wkdm_q_ca02h <= wkc_ca02h; wkrm_q_ca02h <= wkc_ca02h; wkfm_q_ca02h <= wkc_ca02h; wkpm_q_ca02h <= wkc_ca02h;
      wkao_q_ca02h <= wki_ca02h; wkmc_q_ca02h <= wki_ca02h; wksy_q_ca02h <= wki_ca02h; wkfl_q_ca02h <= wki_ca02h;
    end
  end
  assign wk_dm_ca02h = wkdm_q_ca02h;
  assign wk_rm_ca02h = wkrm_q_ca02h;
  assign wk_fm_ca02h = wkfm_q_ca02h;
  assign wk_pm_ca02h = wkpm_q_ca02h;
  assign wk_ao_ca02h = wkao_q_ca02h;
  assign wk_mc_ca02h = wkmc_q_ca02h;
  assign wk_sy_ca02h = wksy_q_ca02h;
  assign wk_fl_ca02h = wkfl_q_ca02h;
  // The quiesced flop's C and CR terms (WA rev 244, re:WI-111): a context
  // not FREE or an admission pending, or any of the eight channels with a
  // credit not home (a credit lands on a counter that runs on the gated
  // clock). Every credit end is REG: the count falls at go's edge, with the
  // valid flop. One ungated kept flop (counted in the allowance), reset to 1.
  logic cqc_ca02h, cqr_ca02h;
`ifdef CCV_MUT_QSC_NO_C
  assign cqc_ca02h = 1'b0;
`else
  assign cqc_ca02h = wkc_ca02h;
`endif
`ifdef CCV_MUT_QSC_NO_CR
  assign cqr_ca02h = 1'b0;
`else
  always_comb begin
    cqr_ca02h = 1'b0;
    for (int k = 0; k < 8; k++) cqr_ca02h = cqr_ca02h | (crq_ca02h[k] != CRW'(CR_DEPTH));
  end
`endif
  // CR in the quiesced flop assumes REG ends: the count falls at go's edge,
  // with the valid flop (WA rev 245, re:WI-112 (3)).
  `CCV_ASSERT(ctx_cr_reg, 64'(CR_AVAIL) == 64'("REG"))
  (* keep *) logic cqb_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (o_rst_r02h) cqb_q_ca02h <= 1'b1;
    else            cqb_q_ca02h <= cqc_ca02h | cqr_ca02h;
  end
  assign cqb_ca02h = cqb_q_ca02h;
  // credits at landing: one flop each from the landing valid (counted in the
  // allowance: CG-5 bars the input valid as an enable)
  (* keep *) logic ckst_q_ca01h, ckdr_q_ca01h, ckmd_q_ca01h, cksy_q_ca01h, ckmr_q_ca01h;
  always_ff @(posedge rau_core_clk) begin
    if (o_rst_r02h) begin
      ckst_q_ca01h <= 1'b0; ckdr_q_ca01h <= 1'b0; ckmd_q_ca01h <= 1'b0; cksy_q_ca01h <= 1'b0; ckmr_q_ca01h <= 1'b0;
    end else begin
      ckst_q_ca01h <= stv_ca00h; ckdr_q_ca01h <= drv_ca00h; ckmd_q_ca01h <= mdv_ca00h;
      cksy_q_ca01h <= syv_ca00h; ckmr_q_ca01h <= mrv_ca00h;
    end
  end
  assign cr_st_ca01h = ckst_q_ca01h;
  assign cr_dr_ca01h = ckdr_q_ca01h;
  assign cr_md_ca01h = ckmd_q_ca01h;
  assign cr_sy_ca01h = cksy_q_ca01h;
  assign cr_mr_ca01h = ckmr_q_ca01h;
  assign sl_st_ca01h = 1'b0;
  assign sl_dr_ca01h = 1'b0;
  assign sl_md_ca01h = 1'b0;
  assign sl_sy_ca01h = 1'b0;
  assign sl_mr_ca01h = 1'b0;

endmodule

`undef RAU_CTX_CHK
`undef CCV_CLK
`undef CCV_RST
