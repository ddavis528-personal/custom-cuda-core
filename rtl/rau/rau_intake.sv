//===-- rau_intake.sv - RAU grid intake, grid table, grid events -----------===//
//
// Spec: docs/design-snapshots/rau-spec.md (live: CCV per-block architecture
//       specs, RAU tab): RTL partition (Phase 2), rau_intake's row, its
//       stage-table row (the grid payload read) and the port budgets (WA-33;
//       WA revs 99-101, 103); Flows, Intake and Kill; States, the grid entry;
//       Output arbitration, grid_evt. The grid order and the per-entry CTA
//       counters sit in rau_admit (WI-46, asked).
// Model: sim/rau/rau_core.cpp, takeCfg(), takeBeat(), decideGridEvt(), the
//       intake write in cycle(), startKill()'s and endKill()'s grid marks.
//
// What it holds: the latched cfg image; the grid staging (the open stage,
// its entry and beat, the stage kill, the staged tag, asid and beat-0 checks);
// the grid table (per entry the tag, shape, CTA count and first ctaid, and
// the 400-bit payload of beats 2-8, written beat by beat straight into a free
// entry, WA's M3); each entry's control (live, accepted sent, kill taken,
// its cause, in kill); intake's pending event; and the grid_evt sender.
//
// Timing, in the model's cycles. A cycle's inputs are held in it (a lead
// valid's capture flop is high in it). rau_kill's flops seen in d hold what
// the model did at d - 1's end: kv or hk0, a kill registered then (its marks
// on the grids); kend, a kill ended at d - 1. The model's state at d's start
// is called M(d).
//
// - A beat is taken in its cycle into the entry the stage holds (beat 0:
//   the lowest entry neither live nor the pending event's). At the last beat
//   t the intake decides: killed (a stage kill, or a host kill of the staged
//   tag pending or registered in t), else error (T, SPM, barriers from beat
//   0, then the tag against every live entry, then the asid against cfg's,
//   cfg's of t included), else accepted. The event is valid from t + 1; an
//   accepted entry is written in t + 1 unless a fault or machine check
//   registered at t's end (kv in t + 1) turns it killed. A machine-check
//   killed waits for that kill's end (kend).
// - grid_evt is decided in d from M(d) and the credit at d's start (this
//   end's counter); its valid flop is high in d + 1 and the payload in d + 2
//   (ccv_common_cr_src, a no_flop end: RAU's own register drives it). Order:
//   an entry's done or killed, the lowest entry, once its accepted has been
//   sent; then intake's event. The entry frees, or the accepted is marked
//   sent, as M(d + 1) has it.
// - done: no kill took the entry, and its CTA count was 0, or rau_admit's
//   levels say every CTA admitted (exhausted) and none live. killed: a kill
//   took it, that kill has ended, and no CTA is live, or the kill was a
//   machine check. rau_admit's levels for an entry are its own from a cycle
//   after it captures the accepted port (acc), so in the cycle after the
//   write they are not read (the entry has no CTA then).
//
// Clock gating (CG-5: every enable from this module's own flops). The table
// fields are enabled per entry and beat by the beat's capture and the stage
// flops. The event and staging registers enable themselves while active,
// so they hold M exactly. The entry control is written a cycle late, from
// the flops that capture what changed it (the send, the write, rau_kill's
// kv, hk0 and kend), and read as M through those flops (the eff_ values);
// the outputs rau_kill reads (live, kill taken) are ungated copies that hold
// M exactly. The one-hot reads' captures are internal-port captures,
// ungated (WA-33).
//
// Reset: rst_n is flopped twice (RST-1), the second stage as one kept copy
// per flop group, so every endpoint takes it at stage 2 (WA-33). Not reset:
// the table, the staged fields, the event's fields (read only under valid).
//
// The reference is sim/rau/rau_core.cpp; test/rau/intake_tb.cpp holds this
// module to a value model of it.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK rau_core_clk
`define CCV_RST rst_r02h
module rau_intake #(
  parameter int DT_RST   = ccv_prov_pkg::CCV_DEMOTION_THRESHOLD,   // demotion_threshold's reset
  parameter int PT_RST   = ccv_prov_pkg::CCV_PROGRESS_THRESHOLD,   // progress_threshold's reset
  parameter int CR_DEPTH = ccv_params_pkg::CCV_CREDIT_DEPTH,       // grid_evt's credits
  parameter     CR_AVAIL = "REG",
  localparam int NG  = ccv_prov_pkg::CCV_P_GRID_ENTRIES,           // grid entries, 8
  localparam int WT  = ccv_prelim_pkg::CCV_L_W_GRID_SEL,           // grid tag, 8
  localparam int WAS = ccv_params_pkg::CCV_W_ASID,                 // 8
  localparam int WDT = ccv_prov_pkg::CCV_W_DEMOTION_THRESHOLD,     // 16
  localparam int WPT = ccv_params_pkg::CCV_W_RETIRED_CNT,          // 8
  localparam int WCT = ccv_params_pkg::CCV_W_CTAID,                // 32
  localparam int WGE = $clog2(NG),                                 // 3
  localparam int NB  = 9,                                          // beats
  localparam int WTH = 11,                                         // T, beat 0 [26:16]
  localparam int WBC = 5,                                          // barriers, beat 0 [31:27]
  localparam int WGR = 11,                                         // SPM granules, beat 0 [42:32]
  localparam int TMAX = ccv_params_pkg::CCV_WARP_CONTEXTS * ccv_params_pkg::CCV_WARP_LANES,   // 1,024
  localparam int GMAX = ccv_params_pkg::CCV_SPM_BYTES / 128,       // granules of 128 bytes, 1,024
  localparam int BMAX = 1 << ccv_params_pkg::CCV_W_BAR_ID,         // 16
  localparam int WEV = 2 + WT + 3,                                 // grid_evt's payload
  localparam int WW  = $clog2(TMAX / 32) + 1                       // warps, ceil(T / 32), 6
) (
  input  logic                 rau_core_clk,
  input  logic                 rst_n,
  // ccv_cru_rau_cfg (rau_kill takes kill_req and kill_grid by wire too)
  input  logic                 cfgv_ca00h,
  input  logic                 le_ca01h,       // launch_enable
  input  logic [WDT-1:0]       dt_ca01h,       // demotion_threshold
  input  logic [WPT-1:0]       pt_ca01h,       // progress_threshold
  input  logic [WAS-1:0]       asid_ca01h,
  input  logic                 kreq_ca01h,     // kill_req
  input  logic [WT-1:0]        kgrid_ca01h,    // kill_grid
  // ccv_cru_rau_grid
  input  logic                 gv_ca00h,
  input  logic [3:0]           gidx_ca01h,     // grid_beat_idx (checked only)
  input  logic                 glast_ca01h,    // grid_beat_last (checked only)
  input  logic [63:0]          gdata_ca01h,
  // rau_kill's flops
  input  logic                 kv_ca01h,       // kill_valid
  input  logic [2:0]           kkind_ca01h,    // with kv or hk0: 0 host, 1 fault, 4-7 machine check
  input  logic                 hk0_ca01h,      // a host kill with no broadcast
  input  logic [NG:0]          kph_ca01h,      // pending host kills; with kv or hk0, the kill's grids
  input  logic                 kwait_ca01h,    // a kill waits for its acks
  input  logic [1:0]           krk_ca01h,      // the waiting kill's kind: 0 host, 1 fault, 2 machine check
  input  logic                 kend_ca01h,     // a kill ended in the cycle before
  input  logic                 dead_ca01h,
  // rau_admit's per-entry levels
  input  logic [NG-1:0]        exh_ca01h,      // every CTA admitted
  input  logic [NG-1:0]        nol_ca01h,      // no CTA live
  // rau_ctx's one-hot read requests (its pick register)
  input  logic [NG-1:0]        fsel_ca01h,     // fet_launch's grid
  input  logic [NG-1:0]        msel_ca01h,     // miu_cta's grid
  // ccv_rau_cru_grid_evt
  input  logic                 gev_cr_ca01h,   // its credit
  output logic                 gev_v_ca02h,    // valid
  output logic                 gev_wk_ca02h,   // its wake: I | staging | rau_admit's A (WA re:WI-108)
  output logic                 cfg_cr_ca01h,   // ccv_cru_rau_cfg's credit, at landing (WI-106 (i))
  output logic                 grid_cr_ca01h,  // ccv_cru_rau_grid's credit
  output logic                 cfg_sl_ca01h,   // their stalls: constant 0 (RAU never stalls a sender)
  output logic                 grid_sl_ca01h,
  // the sibling levels (WA re:WI-108), each a (* keep *) copy holding the level
  output logic                 ilv_ca02h,      // I: an entry live, a beat, a grid staging or written, or an event pending (to rau_ctx and rau_admit)
  input  logic                 alv_ca01h,      // rau_admit's A: a zero queued, sending or pending
  output logic [WEV-1:0]       gev_ca03h,      // {grid_evt, grid_tag, grid_cause}, a cycle after valid
  // to rau_kill (budget 0 out: each a flop of its own)
  output logic [NG-1:0]        glive_ca02h,    // an entry not FREE (the model's, the cycle's write included)
  output logic [NG-1:0]        gkset_ca02h,    // a kill took the entry
  output logic [NG*WT-1:0]     gtag_ca02h,
  output logic                 sgv_ca02h,      // a grid is staging
  output logic [WT-1:0]        sgtag_ca02h,
  output logic                 stend_ca03h,    // the staged grid's last beat was held in the cycle before
  // to rau_admit
  output logic                 acc_ld_ca03h,   // acc_v may come next cycle (WI-51; a superset)
  output logic                 acc_v_ca02h,    // an accepted entry is written in this cycle
  output logic [WGE-1:0]       acc_e_ca02h,
  output logic [WW-1:0]        acc_w_ca02h,    // with acc_v: the grid's warps per CTA, ceil(T / 32)
  output logic [WGR-1:0]       acc_gran_ca02h, // its SPM granules
  output logic [WBC-1:0]       acc_bar_ca02h,  // its barriers
  output logic [WCT-1:0]       acc_cnt_ca02h,  // its cta_count
  output logic                 acc_nz_ca02h,   // cta_count != 0 (WI-53 R5), a plain payload with acc_v
  output logic [WCT-1:0]       acc_first_ca02h,// its first_ctaid
  // the table's shape, to rau_admit and rau_ctx
  output logic [NG*WTH-1:0]    gth_ca02h,
  output logic [NG*WBC-1:0]    gbar_ca02h,
  output logic [NG*WGR-1:0]    ggran_ca02h,
  output logic [NG*WCT-1:0]    gcnt_ca02h,
  output logic [NG*WCT-1:0]    gfirst_ca02h,
  // the cfg image
  output logic                 le_ca02h,
  output logic [WDT-1:0]       dt_ca02h,
  output logic [WPT-1:0]       pt_ca02h,
  output logic [WAS-1:0]       asid_ca02h,
  // the one-hot reads, to rau_ctx's payload flops (5 / 1)
  output logic [63:0]          fpc_ca02h,      // start_pc
  output logic [47:0]          fclo_ca02h,     // code_lo
  output logic [47:0]          fchi_ca02h,     // code_hi
  output logic [63:0]          mlb_ca02h,      // launch_block
  output logic [63:0]          mcb_ca02h,      // const_base
  output logic [63:0]          mcl_ca02h,      // const_limit
  output logic [47:0]          mlo_ca02h       // local_base
);

  localparam logic [1:0] EV_ACC = 2'd0, EV_DONE = 2'd1, EV_ERR = 2'd2, EV_KILL = 2'd3;

  // ---- Reset (RST-1, WA-33: two stages, the second a kept copy per group)
  logic rst_cr01h_n;
  (* keep *) logic rsts_cr02h_n;   // control, staging, event, captures
  (* keep *) logic rsto_cr02h_n;   // output copies, the grid_evt end
  always_ff @(posedge rau_core_clk) begin
    rst_cr01h_n  <= rst_n;
    rsts_cr02h_n <= rst_cr01h_n;
    rsto_cr02h_n <= rst_cr01h_n;
  end
  logic rst_r02h;
  assign rst_r02h = !rsts_cr02h_n;
  logic o_rst_r02h;
  assign o_rst_r02h = !rsto_cr02h_n;

  // ---- Lead captures (1 flop each, ungated, D from the input; WA-33) ----
  logic cfgc_ca01h, gvc_ca01h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      cfgc_ca01h <= 1'b0;
      gvc_ca01h  <= 1'b0;
    end else begin
      cfgc_ca01h <= cfgv_ca00h;
      gvc_ca01h  <= gv_ca00h;
    end
  end

  // ---- The cfg image (takeCfg) -------------------------------------------
  logic           le_q_ca02h;
  logic [WDT-1:0] dt_q_ca02h;
  logic [WPT-1:0] pt_q_ca02h;
  (* keep *) logic [WAS-1:0] asid_q_ca02h, asido_q_ca02h;   // asido: the output's copy
  logic cfg_en_ca01h;
  assign cfg_en_ca01h = cfgc_ca01h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      le_q_ca02h   <= 1'b0;
      dt_q_ca02h   <= WDT'(DT_RST);
      pt_q_ca02h   <= WPT'(PT_RST);
      asid_q_ca02h <= '0;
      asido_q_ca02h <= '0;
    end else if (cfg_en_ca01h) begin
      le_q_ca02h   <= le_ca01h;
      dt_q_ca02h   <= dt_ca01h;
      pt_q_ca02h   <= pt_ca01h;
      asid_q_ca02h <= asid_ca01h;
      asido_q_ca02h <= asid_ca01h;
    end
  end
  assign le_ca02h   = le_q_ca02h;
  assign dt_ca02h   = dt_q_ca02h;
  assign pt_ca02h   = pt_q_ca02h;
  assign asid_ca02h = asido_q_ca02h;

  // ---- rau_kill's flops, decoded (in), and their captures (cap) ----------
  // in: what the model did at the cycle before's end. cap: the same a cycle
  // later, which writes the entry control (CG-5).
  logic       khost_in_ca01h;
  assign khost_in_ca01h = kkind_ca01h == 3'b000;
  logic       kmc_in_ca01h;
  assign kmc_in_ca01h = kkind_ca01h[2];
  logic [1:0] kcz_in_ca01h;
  assign kcz_in_ca01h = kmc_in_ca01h ? 2'd2 : khost_in_ca01h ? 2'd0 : 2'd1;
  logic       knh_in_ca01h;   // a fault or machine check registered
  assign knh_in_ca01h = kv_ca01h & (|kkind_ca01h);
  logic       kgnh_ca01h;
  assign kgnh_ca01h = (kv_ca01h & !khost_in_ca01h) | (!kv_ca01h & kwait_ca01h & (krk_ca01h != 2'd0));
  logic [1:0] kgcz_ca01h;   // the running kill's kind
  assign kgcz_ca01h = kv_ca01h ? kcz_in_ca01h : krk_ca01h;
  logic           kvc_ca02h, hk0c_ca02h, kendc_ca02h;
  logic [2:0]     kindc_ca02h;
  logic [NG-1:0]  kphc_ca02h;
  logic [1:0]     krkc_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      kvc_ca02h   <= 1'b0;
      hk0c_ca02h  <= 1'b0;
      kendc_ca02h <= 1'b0;
    end else begin
      kvc_ca02h   <= kv_ca01h;
      hk0c_ca02h  <= hk0_ca01h;
      kendc_ca02h <= kend_ca01h;
    end
  end
  always_ff @(posedge rau_core_clk) begin
    kindc_ca02h <= kkind_ca01h;
    kphc_ca02h  <= kph_ca01h[NG-1:0];
    krkc_ca02h  <= krk_ca01h;
  end
  logic       khost_c_ca02h;
  assign khost_c_ca02h = kindc_ca02h == 3'b000;
  logic       kmc_c_ca02h;
  assign kmc_c_ca02h = kindc_ca02h[2];
  logic [1:0] kcz_c_ca02h;
  assign kcz_c_ca02h = kmc_c_ca02h ? 2'd2 : khost_c_ca02h ? 2'd0 : 2'd1;

  // ---- The grid table ------------------------------------------------------
  (* keep *) logic [WT-1:0] tag_q_ca02h [NG];
  (* keep *) logic [WT-1:0] tago_q_ca02h [NG];   // gtag's copy
  logic [WTH-1:0] th_q_ca02h    [NG];
  logic [WBC-1:0] bar_q_ca02h  [NG];
  logic [WGR-1:0] gran_q_ca02h [NG];
  logic [WCT-1:0] cnt_q_ca02h  [NG];
  logic [WCT-1:0] fst_q_ca02h  [NG];
  logic           zero_q_ca02h [NG];
  logic [63:0]    pc_q_ca02h   [NG];
  logic [47:0]    clo_q_ca02h  [NG];
  logic [47:0]    chi_q_ca02h  [NG];
  logic [63:0]    lb_q_ca02h   [NG];
  logic [63:0]    cb_q_ca02h   [NG];
  logic [63:0]    cl_q_ca02h   [NG];
  logic [47:0]    lo_q_ca02h   [NG];

  // ---- The entry control: R, a cycle late, and M through the captures ----
  logic [NG-1:0]   live_q_ca02h, asent_q_ca02h, kset_q_ca02h, ink_q_ca02h;
  logic [2*NG-1:0] kc_q_ca02h;
  logic [NG:0]     sel_q_ca02h;   // the send of the cycle before: [NG] intake's event
  logic [1:0]      gpk_q_ca02h;   // its grid_evt
  logic [2:0]      gpc_q_ca02h;   // its cause
  logic            wrc_q_ca02h;   // an accepted entry was written in the cycle before
  logic [WGE-1:0]  wre_q_ca02h;

  // The event's registers (declared here: the control reads them).
  logic           ev_v_q_ca02h, wmc_q_ca02h, evw_q_ca02h;
  logic [1:0]     evk_q_ca02h;
  logic [2:0]     evc_q_ca02h;
  (* keep *) logic [WGE-1:0] eve_q_ca02h, eveo_q_ca02h;   // eveo: acc_e's copy
  logic [WT-1:0]  evt_q_ca02h;

  // One kill's marks on one entry (startKill's mark(); endKill's), the end
  // first: a kill ended at a cycle and one registered at its end.
  function automatic logic [4:0] marks(input logic [4:0] s,   // {kc, ink, kset, live}
                                       input logic st, input logic host, input logic mc,
                                       input logic [1:0] cz, input logic named, input logic bcast,
                                       input logic endo, input logic endmc);
    logic live, kset, ink;
    logic [1:0] kc;
    {kc, ink, kset, live} = s;
    if (endo) ink = 1'b0;
    if (endmc && live) begin
      kset = 1'b1;
      kc   = 2'd2;
      ink  = 1'b0;
    end
    if (st && live && (!host || named) && (!kset || mc)) begin
      kset = 1'b1;
      kc   = cz;
      ink  = bcast;
    end
    marks = {kc, ink, kset, live};
  endfunction

  logic [NG-1:0]   eff_live_ca02h, eff_asent_ca02h;
  // nr: the same without the kills of the cycle before, which only mask
  // (WA-33, the kill): the ready bits and the send's kind read these.
  logic [NG-1:0]   nr_kset_ca02h, nr_ink_ca02h;
  logic [2*NG-1:0] nr_kc_ca02h;
  logic evacc_ca02h;
  assign evacc_ca02h = sel_q_ca02h[NG] & (gpk_q_ca02h == EV_ACC);
  always_comb
    for (int e = 0; e < NG; e++) begin
      logic [4:0] s;
      logic       a;
      s = {kc_q_ca02h[2*e +: 2], ink_q_ca02h[e], kset_q_ca02h[e], live_q_ca02h[e]};
      a = asent_q_ca02h[e];
      // the kills of two cycles before (captured), on R
      s = marks(s, kvc_ca02h | hk0c_ca02h, khost_c_ca02h, kmc_c_ca02h, kcz_c_ca02h, kphc_ca02h[e],
                kvc_ca02h, kendc_ca02h & (krkc_ca02h != 2'd2), kendc_ca02h & (krkc_ca02h == 2'd2));
      // the cycle before's write, then its send
      if (wrc_q_ca02h && wre_q_ca02h == WGE'(e)) begin
        s = 5'b00001;
        a = 1'b0;
      end
      if (sel_q_ca02h[e]) begin
        s = 5'b00000;
        a = 1'b0;
      end
      if (evacc_ca02h && eve_q_ca02h == WGE'(e)) a = 1'b1;
      {nr_kc_ca02h[2*e +: 2], nr_ink_ca02h[e], nr_kset_ca02h[e]} = s[4:1];
      eff_live_ca02h[e] = s[0];
      eff_asent_ca02h[e] = a;
    end
  // live and asent move only at a write or a send; the kill marks at a
  // kill's start or end too.
  logic lv_en_ca02h;
  assign lv_en_ca02h = (|sel_q_ca02h) | wrc_q_ca02h;
  // The marks move at a kill's start with an entry live (marks() reads
  // live_q: they apply before the write and the send), at a kill's end with
  // one live or in kill, or when a send clears an entry that holds one. A
  // free entry holds none (a kill marks only live ones; a send clears them),
  // so a write never moves them.
  logic [NG-1:0] mk_ca02h;
  always_comb
    for (int e = 0; e < NG; e++)
      mk_ca02h[e] = kset_q_ca02h[e] | ink_q_ca02h[e] | (|kc_q_ca02h[2*e +: 2]);
  logic ctl_en_ca02h;
  assign ctl_en_ca02h = (|(sel_q_ca02h[NG-1:0] & mk_ca02h)) |
                      ((kvc_ca02h | hk0c_ca02h) & (|live_q_ca02h)) |
                      (kendc_ca02h & (|(live_q_ca02h | ink_q_ca02h)));
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      live_q_ca02h  <= '0;
      asent_q_ca02h <= '0;
    end else if (lv_en_ca02h) begin
      live_q_ca02h  <= eff_live_ca02h;
      asent_q_ca02h <= eff_asent_ca02h;
    end
  end
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      kset_q_ca02h  <= '0;
      ink_q_ca02h   <= '0;
      kc_q_ca02h    <= '0;
    end else if (ctl_en_ca02h) begin
      kset_q_ca02h  <= nr_kset_ca02h;
      ink_q_ca02h   <= nr_ink_ca02h;
      kc_q_ca02h    <= nr_kc_ca02h;
    end
  end

  // ---- Staging (takeBeat) -------------------------------------------------
  (* keep *) logic stg_q_ca02h;
  logic            skill_q_ca02h;
  logic [1:0]      skc_q_ca02h;
  logic [NB-1:0]   nb_q_ca02h;    // the beat the stage expects, one-hot
  logic [NG-1:0]   se_q_ca02h;    // its entry, one-hot
  (* keep *) logic [WT-1:0] sgt_q_ca02h;   // its tag
  logic [WAS-1:0]  sas_q_ca02h;   // its asid
  logic [2:0]      e0_q_ca02h;    // beat 0's checks: T, SPM, barriers
  logic            str_q_ca02h;   // beat 0's tag is the reserved all ones (WA re:TI-791)
  (* keep *) logic           sgvo_q_ca02h;
  (* keep *) logic [WT-1:0]  sgto_q_ca02h;
  logic                      ald_q_ca03h;     // acc_ld's flop

  // The pending event's entry is held from beat 0.
  logic [NG-1:0] evres_ca02h;
  assign evres_ca02h = (ev_v_q_ca02h | wmc_q_ca02h) ? NG'(1) << eve_q_ca02h : '0;
  logic [NG-1:0] free_ca02h;
  assign free_ca02h = ~eff_live_ca02h & ~evres_ca02h;
  logic [NG-1:0] pick_ca02h;   // the lowest
  assign pick_ca02h = free_ca02h & ~(free_ca02h - NG'(1));
  logic take_ca02h;
  assign take_ca02h = gvc_ca01h & (stg_q_ca02h | !dead_ca01h);
  logic b0_ca02h;            // a stage opens
  assign b0_ca02h = take_ca02h & !stg_q_ca02h;
  // The stage's fields load at every beat 0, one dropped under dead
  // included: they are read only while a stage is open (CG-5: dead is an
  // input, so it steers only the stage bit's D).
  logic b0w_ca02h;
  assign b0w_ca02h = gvc_ca01h & !stg_q_ca02h;
  logic bl_ca02h;
  assign bl_ca02h = gvc_ca01h & stg_q_ca02h & nb_q_ca02h[NB-1];
  logic [NG-1:0] wsel_ca02h;
  assign wsel_ca02h = stg_q_ca02h ? se_q_ca02h : pick_ca02h;
  logic [NB-1:0] bsel_ca02h;
  assign bsel_ca02h = stg_q_ca02h ? nb_q_ca02h : NB'(1);

  // The stage kill as of t: set at beat 0 by a fault or machine-check kill
  // running, and by one registered while staging (the latest cause wins).
  logic       skill_e_ca02h;
  assign skill_e_ca02h = skill_q_ca02h | (stg_q_ca02h & knh_in_ca01h);
  logic [1:0] skc_e_ca02h;
  assign skc_e_ca02h = (stg_q_ca02h & knh_in_ca01h) ? {kkind_ca01h[2], !kkind_ca01h[2]} : skc_q_ca02h;
  logic stg_en_ca02h;
  assign stg_en_ca02h = gvc_ca01h | stg_q_ca02h;
  logic [3:0] stg_e0_ca01h;
  assign stg_e0_ca01h[0] = gdata_ca01h[26:16] == '0 || gdata_ca01h[26:16] > WTH'(TMAX);
  assign stg_e0_ca01h[1] = gdata_ca01h[42:32] > WGR'(GMAX);
  assign stg_e0_ca01h[2] = gdata_ca01h[31:27] > WBC'(BMAX);
  assign stg_e0_ca01h[3] = 1'b0;
  logic stg_d_ca02h;
  logic [NB-1:0] nb_d_ca02h;
  always_comb begin
    stg_d_ca02h = stg_q_ca02h;
    // nb_d is read only under gvc (its gate): a beat shifts the beat's
    // one-hot select, 1 outside a stage, so beat 0 loads 2; the last beat
    // shifts it out (nothing reads nb once the stage closes). One enable
    // gates the whole count (check-cg groups it as one).
    nb_d_ca02h  = bsel_ca02h << 1;
    if (b0w_ca02h) begin
      stg_d_ca02h = !dead_ca01h;
    end else if (bl_ca02h) begin
      stg_d_ca02h = 1'b0;
    end
  end
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      stg_q_ca02h  <= 1'b0;
      sgvo_q_ca02h <= 1'b0;
    end else if (stg_en_ca02h) begin
      stg_q_ca02h  <= stg_d_ca02h;
      sgvo_q_ca02h <= stg_d_ca02h;
    end
  end
  // The beat counter and acc_ld move only at a beat (gvc): without one,
  // nb_d is nb_q and stg_d is stg_q, so ald_q (= stg_q & nb_q[NB-1]) holds.
  logic nbg_en_ca01h;
  assign nbg_en_ca01h = gvc_ca01h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      ald_q_ca03h <= 1'b0;
    end else if (nbg_en_ca01h) begin
      ald_q_ca03h <= stg_d_ca02h & nb_d_ca02h[NB-1];
    end
  end
  always_ff @(posedge rau_core_clk) begin
    if (nbg_en_ca01h) begin
      nb_q_ca02h <= nb_d_ca02h;
    end
  end
  // acc_ld (WI-51): the next beat may be the last, so acc_v may come the
  // cycle after it; acc_v's only cause is the last beat (acco_q below; the
  // machine-check wait and the credit delay grid_evt, never acc_v). Held
  // by its beat gate (above).
  assign acc_ld_ca03h = ald_q_ca03h;
  always_ff @(posedge rau_core_clk) begin
    if (stg_en_ca02h) begin
      if (b0w_ca02h) begin
        se_q_ca02h    <= pick_ca02h;
        skill_q_ca02h <= kgnh_ca01h;
        skc_q_ca02h   <= kgcz_ca01h;
        sgt_q_ca02h   <= gdata_ca01h[WT-1:0];
        sgto_q_ca02h  <= gdata_ca01h[WT-1:0];
        sas_q_ca02h   <= gdata_ca01h[8 +: WAS];
        e0_q_ca02h    <= stg_e0_ca01h[2:0];
`ifdef CCV_MUT_TAG_ACCEPT   // control: the reserved tag accepted, not refused
        str_q_ca02h   <= 1'b0;
`else
        str_q_ca02h   <= &gdata_ca01h[WT-1:0];
`endif
      end else begin
        skill_q_ca02h <= skill_e_ca02h;
        skc_q_ca02h   <= skc_e_ca02h;
      end
    end
  end
  // The accepted port's shape and counts (WI-46, WA's ruling): the stage's
  // own copies, from beats 0 and 1; they hold to the next grid's beat 0,
  // past the write in t + 1, where rau_admit takes them.
  logic [WW-1:0]  sw_q_ca02h;
  logic [WTH-1:0] sth_q_ca02h;   // T, for the table's write at beat 1
  (* keep *) logic [WGR-1:0] sgr_q_ca02h;
  (* keep *) logic [WBC-1:0] sbr_q_ca02h;
  // the accepted port's copies of granules and barriers, out at 0 (the
  // table's write reads the others: 8 entries' loads)
  (* keep *) logic [WGR-1:0] sgro_q_ca02h;
  (* keep *) logic [WBC-1:0] sbro_q_ca02h;
  logic [WCT-1:0] scnt_q_ca02h, sfst_q_ca02h;
  logic           snz_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (stg_en_ca02h) begin
      if (b0w_ca02h) begin
        sw_q_ca02h  <= WW'((gdata_ca01h[16 +: WTH] + WTH'(31)) >> 5);
        sgr_q_ca02h <= gdata_ca01h[32 +: WGR];
        sth_q_ca02h <= gdata_ca01h[16 +: WTH];
        sbr_q_ca02h <= gdata_ca01h[27 +: WBC];
        sgro_q_ca02h <= gdata_ca01h[32 +: WGR];
        sbro_q_ca02h <= gdata_ca01h[27 +: WBC];
      end
      if (gvc_ca01h && stg_q_ca02h && nb_q_ca02h[1]) begin
        scnt_q_ca02h <= gdata_ca01h[31:0];
        snz_q_ca02h  <= gdata_ca01h[31:0] != '0;   // the compare zero_q's write makes
        sfst_q_ca02h <= gdata_ca01h[63:32];
      end
    end
  end
  assign acc_w_ca02h     = sw_q_ca02h;
  assign acc_gran_ca02h  = sgro_q_ca02h;
  assign acc_bar_ca02h   = sbro_q_ca02h;
  assign acc_cnt_ca02h   = scnt_q_ca02h;
  assign acc_nz_ca02h    = snz_q_ca02h;
  assign acc_first_ca02h = sfst_q_ca02h;
  assign sgv_ca02h   = sgvo_q_ca02h;
  assign sgtag_ca02h = sgto_q_ca02h;

  // The last beat, a cycle after it is held: rau_kill clears its staged-grid
  // bit at its capture of this pulse. The bit is read only at a last beat
  // (here), and no grid stages again before the event, so it may stay a
  // cycle or two.
  logic stend_q_ca03h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) stend_q_ca03h <= 1'b0;
    else          stend_q_ca03h <= bl_ca02h;
  end
  assign stend_ca03h = stend_q_ca03h;

  // ---- The table's writes ---------------------------------------------------
  logic [NB-1:0] wr_en_ca02h [NG];   // entry e's beat b is written
  always_comb
    for (int e = 0; e < NG; e++)
      for (int b = 0; b < NB; b++) wr_en_ca02h[e][b] = gvc_ca01h & wsel_ca02h[e] & bsel_ca02h[b];
  always_ff @(posedge rau_core_clk)
    for (int e = 0; e < NG; e++) begin
      // Beat 0's fields enter the entry at beat 1, from the stage's flops
      // (the entry is read only once live, after the last beat), so the
      // write enable is the stage's entry flop, not beat 0's pick (CG-2).
      if (wr_en_ca02h[e][1]) begin
        tag_q_ca02h[e]  <= sgt_q_ca02h;
        tago_q_ca02h[e] <= sgt_q_ca02h;
        th_q_ca02h[e]   <= sth_q_ca02h;
        bar_q_ca02h[e]  <= sbr_q_ca02h;
        gran_q_ca02h[e] <= sgr_q_ca02h;
        cnt_q_ca02h[e]  <= gdata_ca01h[31:0];
        fst_q_ca02h[e]  <= gdata_ca01h[63:32];
        zero_q_ca02h[e] <= gdata_ca01h[31:0] == '0;
      end
      if (wr_en_ca02h[e][2]) pc_q_ca02h[e]  <= gdata_ca01h;
      if (wr_en_ca02h[e][3]) clo_q_ca02h[e] <= gdata_ca01h[47:0];
      if (wr_en_ca02h[e][4]) chi_q_ca02h[e] <= gdata_ca01h[47:0];
      if (wr_en_ca02h[e][5]) lb_q_ca02h[e]  <= gdata_ca01h;
      if (wr_en_ca02h[e][6]) cb_q_ca02h[e]  <= gdata_ca01h;
      if (wr_en_ca02h[e][7]) cl_q_ca02h[e]  <= gdata_ca01h;
      if (wr_en_ca02h[e][8]) lo_q_ca02h[e]  <= gdata_ca01h[47:0];
    end
  always_comb
    for (int e = 0; e < NG; e++) begin
      gtag_ca02h[e * WT +: WT]     = tago_q_ca02h[e];
      gth_ca02h[e * WTH +: WTH]     = th_q_ca02h[e];
      gbar_ca02h[e * WBC +: WBC]   = bar_q_ca02h[e];
      ggran_ca02h[e * WGR +: WGR]  = gran_q_ca02h[e];
      gcnt_ca02h[e * WCT +: WCT]   = cnt_q_ca02h[e];
      gfirst_ca02h[e * WCT +: WCT] = fst_q_ca02h[e];
    end

  // ---- Intake's decision at the last beat (takeBeat's end) ----------------
  // A host kill of the staged tag: rau_kill's pending bit, or one registered
  // in this cycle (takeCfg before takeBeat).
  // (Under dead an open stage always has its stage kill, set by the machine
  // check, so the model's !dead here never decides.)
  logic hs_now_ca02h;
  assign hs_now_ca02h = cfgc_ca01h & kreq_ca01h & (kgrid_ca01h != {WT{1'b1}}) &
                      (kgrid_ca01h == sgt_q_ca02h);
  // The decision, from flops but for four late inputs, each picked last
  // (Shannon): the host kill of the staged tag requested in this cycle
  // (hs_now, from CRU's boundary flop), the asid check against cfg's asid of
  // this cycle, and, outermost, a fault or machine check registered at the
  // cycle before's end (knh, rau_kill's flop).
  logic kns_ca02h;
  assign kns_ca02h = stg_q_ca02h & knh_in_ca01h;
  logic mcw_ca01h;         // a machine check waits for acks
  assign mcw_ca01h = kwait_ca01h & (krk_ca01h == 2'd2);
  logic mcr_ca01h;     // a machine check runs
  assign mcr_ca01h = (kv_ca01h & kmc_in_ca01h) | mcw_ca01h;
  logic [NG-1:0] dup_ca02h;
  always_comb
    for (int e = 0; e < NG; e++) dup_ca02h[e] = eff_live_ca02h[e] & (tag_q_ca02h[e] == sgt_q_ca02h);
  // cause 3, a tag RAU cannot take: a live one, or the machine check's all ones
  logic [3:0] erre_ca02h;
  assign erre_ca02h = {(|dup_ca02h) | str_q_ca02h, e0_q_ca02h[2], e0_q_ca02h[1], e0_q_ca02h[0]};
  logic amm_ca02h;
  assign amm_ca02h = cfgc_ca01h ? (sas_q_ca02h != asid_ca01h) : (sas_q_ca02h != asid_q_ca02h);
  // {kind, cause, waits for the machine check's end}, for ph and the asid check.
  function automatic logic [5:0] dec(input logic ph, input logic amm, input logic skill,
                                     input logic [1:0] skc, input logic [3:0] erre);
    logic       kil;
    logic [1:0] kc, k;
    logic [4:0] err;
    logic [2:0] de, c;
    kil = skill | ph;
    kc  = (ph & !skill) ? 2'd0 : skc;
    err = {amm, erre};
    de  = 3'd4;
    for (int i = 3; i >= 0; i--) if (err[i]) de = 3'(i);
    k   = kil ? EV_KILL : (|err) ? EV_ERR : EV_ACC;
    c   = kil ? 3'(kc) : (|err) ? de : 3'd0;
    dec = {k, c, kil & (kc == 2'd2)};   // ANDed with a machine check running last
  endfunction
  logic [5:0] d00_ca02h;
  assign d00_ca02h = dec(kph_ca01h[NG], '0, skill_q_ca02h, skc_q_ca02h, erre_ca02h);
  logic [5:0] d01_ca02h;
  assign d01_ca02h = dec(kph_ca01h[NG], '1, skill_q_ca02h, skc_q_ca02h, erre_ca02h);
  logic [5:0] d10_ca02h;
  assign d10_ca02h = dec('1,          '0, skill_q_ca02h, skc_q_ca02h, erre_ca02h);
  logic [5:0] d11_ca02h;
  assign d11_ca02h = dec('1,          '1, skill_q_ca02h, skc_q_ca02h, erre_ca02h);
  logic [5:0] da0_ca02h;
  assign da0_ca02h = hs_now_ca02h ? d10_ca02h : d00_ca02h;
  logic [5:0] da1_ca02h;
  assign da1_ca02h = hs_now_ca02h ? d11_ca02h : d01_ca02h;
  logic [5:0] dd_ca02h;
  assign dd_ca02h = amm_ca02h ? da1_ca02h : da0_ca02h;
  logic [1:0] dkc1_ca01h;   // with kns: fault 1, machine check 2
  assign dkc1_ca01h = {kkind_ca01h[2], !kkind_ca01h[2]};
  logic [1:0] dk_ca02h;
  assign dk_ca02h = kns_ca02h ? EV_KILL : dd_ca02h[5:4];
  logic [2:0] dc_ca02h;
  assign dc_ca02h = kns_ca02h ? 3'(dkc1_ca01h) : dd_ca02h[3:1];
  logic       dwmc_ca02h;
  assign dwmc_ca02h = kns_ca02h ? kkind_ca01h[2] : (dd_ca02h[0] & mcr_ca01h);
  logic [WGE-1:0] dse_ca02h;
  always_comb begin
    dse_ca02h = '0;
    for (int e = 0; e < NG; e++) dse_ca02h |= se_q_ca02h[e] ? WGE'(e) : '0;
  end

  // ---- The event --------------------------------------------------------------
  // Valid from the decision's next cycle; a fault or machine check registered
  // at that cycle's end turns an accepted killed (startKill on intake_next);
  // a machine-check killed waits for the kill's end.
  // The conversion is held in cv_q and its cause in cvc_q, so the event's
  // fields load only at the last beat.
  logic       cv_q_ca02h;
  logic [1:0] cvc_q_ca02h;
  logic conv_ca02h;
  assign conv_ca02h = evw_q_ca02h & knh_in_ca01h;
  logic evval_ca02h;
  assign evval_ca02h = ev_v_q_ca02h;
  logic rel_ca02h;   // valid from the next cycle
  assign rel_ca02h = wmc_q_ca02h & kend_ca01h & (krk_ca01h == 2'd2);
  logic [1:0] evk_e_ca02h;
  assign evk_e_ca02h = (conv_ca02h | cv_q_ca02h) ? EV_KILL : evk_q_ca02h;
  logic [1:0] cvd_ca01h;
  assign cvd_ca01h = {kkind_ca01h[2], !kkind_ca01h[2]};
  logic [2:0] evc_e_ca02h;
  assign evc_e_ca02h = conv_ca02h ? 3'(cvd_ca01h) : cv_q_ca02h ? 3'(cvc_q_ca02h) : evc_q_ca02h;
  logic write_ca02h;
  assign write_ca02h = evw_q_ca02h & !conv_ca02h;

  // ---- grid_evt (decideGridEvt) -----------------------------------------------
  // An entry's done or killed is decided a cycle ahead into its ready bit,
  // from M(d) (rau_admit's levels of d) and sent from d + 1 (cr_src's want
  // from flops). A kill registered or ended at d - 1's end (rau_kill's kv,
  // hk0 or kend in d) masks every ready bit's write in d: the entry is read
  // again in d + 1 with the kill's marks in (WA-33, the kill).
  logic [NG-1:0] cand_ca02h, rdy_q_ca02h;
  logic rawk_ca01h;
  assign rawk_ca01h = kv_ca01h | hk0_ca01h | kend_ca01h;
  always_comb
    for (int e = 0; e < NG; e++) begin
      logic nlv, fresh;
      fresh = wrc_q_ca02h & (wre_q_ca02h == WGE'(e));   // rau_admit's levels not yet its own
      nlv   = nol_ca01h[e] | fresh;
      cand_ca02h[e] = eff_live_ca02h[e] & eff_asent_ca02h[e] &
                      ((!nr_kset_ca02h[e] & (zero_q_ca02h[e] | (exh_ca01h[e] & nol_ca01h[e] & !fresh))) |
                       (nr_kset_ca02h[e] & !nr_ink_ca02h[e] & (nlv | (nr_kc_ca02h[2*e +: 2] == 2'd2))));
    end
  logic [NG-1:0] low_ca02h;
  assign low_ca02h = rdy_q_ca02h & ~(rdy_q_ca02h - NG'(1));
  logic anyc_ca02h;
  assign anyc_ca02h = |rdy_q_ca02h;
  logic lk_ca02h;
  logic [1:0] lkc_ca02h;
  always_comb begin
    lk_ca02h  = 1'b0;
    lkc_ca02h = '0;
    for (int e = 0; e < NG; e++)
      if (low_ca02h[e]) begin
        lk_ca02h  = lk_ca02h | nr_kset_ca02h[e];
        lkc_ca02h = lkc_ca02h | nr_kc_ca02h[2*e +: 2];
      end
  end
  // want (cr_src's want at 7): any ready bit (an OR of rdy_q, 3 NGD; its
  // kept copy anyr_q went to fit the module's allowance, WA re:WI-108), and
  // the event's valid from a kept flop.
  (* keep *) logic evvw_q_ca02h;
  logic want_ca02h;
  assign want_ca02h = anyc_ca02h | evvw_q_ca02h;
  logic go_ca02h;
  logic [NG:0] seld_ca02h;
  assign seld_ca02h = !go_ca02h ? '0 : anyc_ca02h ? (NG+1)'(low_ca02h) : (NG+1)'(1) << NG;
  logic [1:0]  gpkd_ca02h;
  assign gpkd_ca02h = anyc_ca02h ? (lk_ca02h ? EV_KILL : EV_DONE) : evk_e_ca02h;
  logic [2:0]  gpcd_ca02h;
  assign gpcd_ca02h = anyc_ca02h ? (lk_ca02h ? 3'(lkc_ca02h) : '0) : evc_e_ca02h;
  logic go_ev_ca02h;
  assign go_ev_ca02h = go_ca02h & !anyc_ca02h;
  // A send needs want: without it, and with no send held, sel holds 0. The
  // payload's kind and cause share the gate: they are read in the cycle
  // after go, before the edge that could reload them.
  logic sel_en_ca02h;
  assign sel_en_ca02h = want_ca02h | (|sel_q_ca02h);
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      sel_q_ca02h  <= '0;
    end else if (sel_en_ca02h) begin
      sel_q_ca02h  <= seld_ca02h;
    end
  end
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      rdy_q_ca02h  <= '0;
    end else begin
      rdy_q_ca02h  <= rawk_ca01h ? '0 : cand_ca02h & ~seld_ca02h[NG-1:0];
    end
  end
  always_ff @(posedge rau_core_clk) begin
    if (sel_en_ca02h) begin
      gpk_q_ca02h <= gpkd_ca02h;
      gpc_q_ca02h <= gpcd_ca02h;
    end
  end
  // The payload, the cycle after go: the sent entry's tag (static while it
  // is live) or the event's.
  logic [WT-1:0] ptag_ca02h;
  always_comb begin
    ptag_ca02h = sel_q_ca02h[NG] ? evt_q_ca02h : '0;
    for (int e = 0; e < NG; e++) ptag_ca02h |= sel_q_ca02h[e] ? tag_q_ca02h[e] : '0;
  end
  // CR: grid_evt's credits not home, in I (WA rev 244, re:WI-111): a credit
  // lands on the counter, which runs on the gated clock. REG: the count
  // falls at go's edge, with the valid flop, so I holds across the send.
  logic [$clog2(CR_DEPTH + 1)-1:0] gcq_ca02h;
  logic gcrn_ca02h;
`ifdef CCV_MUT_QSC_NO_CR
  assign gcrn_ca02h = 1'b0;
`else
  assign gcrn_ca02h = gcq_ca02h != ($clog2(CR_DEPTH + 1))'(CR_DEPTH);
`endif
  // CR in the quiesced flop assumes REG ends: the count falls at go's edge,
  // with the valid flop (WA rev 245, re:WI-112 (3)).
  `CCV_ASSERT(intake_cr_reg, 64'(CR_AVAIL) == 64'("REG"))
  logic [WEV-1:0] gevp_ca03h;
  ccv_common_cr_src #(
    .FLOPPED (1'b0),
    .DEPTH   (CR_DEPTH),
    .AVAIL   (CR_AVAIL),
    .PAY_W   (WEV)
  ) u_gev (
    .clk       (rau_core_clk),
    .rst_n     (rsto_cr02h_n),
    .want      (want_ca02h),
    .stall     (1'b0),
    .credit_in (gev_cr_ca01h),
    .refund_n  (1'b0),
    .lead_d    (1'b0),
    .pay_d     ({gpk_q_ca02h, ptag_ca02h, gpc_q_ca02h}),
    .go        (go_ca02h),
    .valid_o   (gev_v_ca02h),
    .lead_o    (),
    .pay_o     (gevp_ca03h),
    .count_q   (gcq_ca02h),
    .thr_q     ()
  );
  assign gev_ca03h = gevp_ca03h;

  // ---- The event's registers ----------------------------------------------------
  // valid and the machine-check wait are ungated (go and the release read
  // inputs); the write flag and the conversion load at the last beat and
  // the cycle after it, the fields at the last beat alone.
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      ev_v_q_ca02h <= 1'b0;
      evvw_q_ca02h <= 1'b0;
      wmc_q_ca02h  <= 1'b0;
    end else begin   // ungated (CG-1: the last beat's priority is in the D)
      ev_v_q_ca02h <= bl_ca02h ? !dwmc_ca02h : ((evval_ca02h & !go_ev_ca02h) | rel_ca02h);
      evvw_q_ca02h <= bl_ca02h ? !dwmc_ca02h : ((evval_ca02h & !go_ev_ca02h) | rel_ca02h);
      wmc_q_ca02h  <= bl_ca02h ?  dwmc_ca02h : (wmc_q_ca02h & !rel_ca02h);
    end
  end
  logic evw_en_ca02h;
  assign evw_en_ca02h = bl_ca02h | evw_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      evw_q_ca02h <= 1'b0;
      cv_q_ca02h  <= 1'b0;
    end else if (evw_en_ca02h) begin
      evw_q_ca02h <= bl_ca02h & (dk_ca02h == EV_ACC);
      cv_q_ca02h  <= !bl_ca02h & conv_ca02h;
    end
  end
  logic cvc_en_ca02h;
  assign cvc_en_ca02h = evw_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (cvc_en_ca02h) cvc_q_ca02h <= cvd_ca01h;
  end
  logic evl_en_ca02h;
  assign evl_en_ca02h = bl_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (evl_en_ca02h) begin
      evk_q_ca02h <= dk_ca02h;
      evc_q_ca02h <= dc_ca02h;
      eve_q_ca02h <= dse_ca02h;
      eveo_q_ca02h <= dse_ca02h;
      evt_q_ca02h <= sgt_q_ca02h;
    end
  end
  // The write's capture, and the accepted port to rau_admit (its valid is the
  // write's cycle; a fault or machine check rau_admit sees in the same cycle
  // drops it there, as here).
  (* keep *) logic acco_q_ca02h;
  logic acw_en_ca02h;
  assign acw_en_ca02h = evw_q_ca02h | wrc_q_ca02h | gvc_ca01h | acco_q_ca02h;
  logic wre_en_ca02h;
  assign wre_en_ca02h = evw_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (rst_r02h) begin
      wrc_q_ca02h  <= 1'b0;
      acco_q_ca02h <= 1'b0;
    end else if (acw_en_ca02h) begin
      wrc_q_ca02h  <= write_ca02h;
      acco_q_ca02h <= bl_ca02h & (dk_ca02h == EV_ACC);
    end
  end
  always_ff @(posedge rau_core_clk) if (wre_en_ca02h) wre_q_ca02h <= eve_q_ca02h;
  assign acc_v_ca02h = acco_q_ca02h;
  assign acc_e_ca02h = eveo_q_ca02h;

  // ---- The copies rau_kill reads (ungated: the model's, exactly) -----------
  // glive: M(d + 1)'s live entries with d + 1's write (the model's table as
  // takeCfg reads it, after the intake write and before the sends' frees).
  // gkset: M(d + 1)'s kill taken, as of the kills registered by d.
  logic [NG-1:0] glvd_ca02h;
  always_comb begin
    glvd_ca02h = eff_live_ca02h & ~(go_ca02h ? low_ca02h : NG'(0));
    if (write_ca02h) glvd_ca02h |= NG'(1) << eve_q_ca02h;
    if (bl_ca02h && dk_ca02h == EV_ACC) glvd_ca02h |= se_q_ca02h;
  end
  // kraw: kill taken as M(d + 1) has it, the kills of the cycle before in
  // (a mark only sets it, so the sets are ORed in).
  // An entry this cycle writes or accepts is not live yet, so no kill of
  // the cycle before takes it: gkset reads M(d)'s live less the send.
  logic stnh_ca01h;    // a fault or machine check started
  assign stnh_ca01h = (kv_ca01h | hk0_ca01h) & (|kkind_ca01h);
  logic sth_ca01h;   // a host kill started
  assign sth_ca01h = (kv_ca01h | hk0_ca01h) & !(|kkind_ca01h);
  logic endm_ca01h;           // a machine check ended
  assign endm_ca01h = kend_ca01h & (krk_ca01h == 2'd2);
  logic [NG-1:0] kraw_ca02h;
  always_comb
    for (int e = 0; e < NG; e++)
      kraw_ca02h[e] = nr_kset_ca02h[e] |
                      (eff_live_ca02h[e] & (stnh_ca01h | endm_ca01h | (sth_ca01h & kph_ca01h[e])));
  // Both ungated: a send of glive's is go's, which reads the credit input,
  // and gkset reads the kill inputs.
  (* keep *) logic [NG-1:0] glvo_q_ca02h, gkso_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (o_rst_r02h) begin
      glvo_q_ca02h <= '0;
      gkso_q_ca02h <= '0;
    end else begin
      glvo_q_ca02h <= glvd_ca02h;
      gkso_q_ca02h <= kraw_ca02h & eff_live_ca02h & ~(go_ca02h ? low_ca02h : NG'(0));
    end
  end
  assign glive_ca02h = glvo_q_ca02h;
  assign gkset_ca02h = gkso_q_ca02h;

  // ---- The one-hot reads (WA-33: registered a cycle ahead)
  // One capture a channel: more copies leave the read at 5.3 NGD out (the
  // fanout term needs 16 loads a net, about 25 copies an entry), and each
  // is ungated.
  (* keep *) logic [NG-1:0] fsq_q_ca02h, msq_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    fsq_q_ca02h <= fsel_ca01h;
    msq_q_ca02h <= msel_ca01h;
  end
  logic [NG-1:0] fsp_q_ca02h, fsl_q_ca02h, fsh_q_ca02h;
  assign fsp_q_ca02h = fsq_q_ca02h;
  assign fsl_q_ca02h = fsq_q_ca02h;
  assign fsh_q_ca02h = fsq_q_ca02h;
  logic [NG-1:0] mlb_q_ca02h, mcb_q_ca02h, mcl_q_ca02h,
                mlo_q_ca02h;
  assign mlb_q_ca02h = msq_q_ca02h;
  assign mcb_q_ca02h = msq_q_ca02h;
  assign mcl_q_ca02h = msq_q_ca02h;
  assign mlo_q_ca02h = msq_q_ca02h;
  always_comb begin
    fpc_ca02h  = '0;
    fclo_ca02h = '0;
    fchi_ca02h = '0;
    mlb_ca02h  = '0;
    mcb_ca02h  = '0;
    mcl_ca02h  = '0;
    mlo_ca02h  = '0;
    for (int e = 0; e < NG; e++) begin
      fpc_ca02h  |= {64{fsp_q_ca02h[e]}} & pc_q_ca02h[e];
      fclo_ca02h |= {48{fsl_q_ca02h[e]}} & clo_q_ca02h[e];
      fchi_ca02h |= {48{fsh_q_ca02h[e]}} & chi_q_ca02h[e];
      mlb_ca02h  |= {64{mlb_q_ca02h[e]}} & lb_q_ca02h[e];
      mcb_ca02h  |= {64{mcb_q_ca02h[e]}} & cb_q_ca02h[e];
      mcl_ca02h  |= {64{mcl_q_ca02h[e]}} & cl_q_ca02h[e];
      mlo_ca02h  |= {48{mlo_q_ca02h[e]}} & lo_q_ca02h[e];
    end
  end

  // ---- Checks (the model's fail()s; CRU's contract) ---------------------------
  logic [3:0] xidx_ca02h;
  always_comb begin
    xidx_ca02h = '0;
    for (int b = 0; b < NB; b++) xidx_ca02h |= bsel_ca02h[b] ? 4'(b) : '0;
  end
  `CCV_ASSERT(intake_beat_order, !(take_ca02h && (gidx_ca01h != xidx_ca02h ||
                                                  glast_ca01h != bsel_ca02h[NB-1])))
  `CCV_ASSERT(intake_free_entry, !(b0_ca02h && pick_ca02h == '0))
  `CCV_ASSERT(intake_stride_zero, !(b0_ca02h && gdata_ca01h[46:43] != '0))
  `CCV_ASSERT(intake_ld_before_v, !(bl_ca02h && !ald_q_ca03h))
  `CCV_ASSERT(intake_one_event, !(bl_ca02h && (evval_ca02h || wmc_q_ca02h)))
  `CCV_ASSERT(intake_ctaid_range, !(take_ca02h && bsel_ca02h[1] &&
                                     33'(gdata_ca01h[63:32]) + 33'(gdata_ca01h[31:0]) > 33'h1_0000_0000))

  // ---- channel ends and the sibling levels (WA re:WI-108; WI-106 (i), (6)) ----
  // I: an entry live, a beat landing, a grid staging or written, the event
  // pending or waiting a machine check's end, or grid_evt's credits not home
  // (CR; WA rev 244). Read from flops only (NGD-3:
  // glive's D sits behind the kill marks), so I lags the table by a cycle;
  // a late fall only holds the wakes longer, and every rise follows a beat
  // (gvc) that is in I in its own cycle.
  logic ilvn_ca02h;
  assign ilvn_ca02h = (|live_q_ca02h) | gvc_ca01h | stg_q_ca02h | wrc_q_ca02h |
                      evval_ca02h | wmc_q_ca02h | gcrn_ca02h;
  // one ungated copy (counted in the allowance) drives both siblings
  (* keep *) logic ilq_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (o_rst_r02h) ilq_q_ca02h <= 1'b1;
    else            ilq_q_ca02h <= ilvn_ca02h;
  end
  assign ilv_ca02h = ilq_q_ca02h;
  // rau_admit's A lands in the wake's own ungated flop (a kept copy there)
  logic gwl_ca02h;
  assign gwl_ca02h = ilvn_ca02h | alv_ca01h;
`ifdef CCV_MUT_WAKE_RST0   // control c1: the wake reset to 0
  localparam logic WKR = 1'b0;
`else
  localparam logic WKR = 1'b1;   // reset to 1 (WI-107): held through reset
`endif
  (* keep *) logic gwk_q_ca02h;
  always_ff @(posedge rau_core_clk) begin
    if (o_rst_r02h) gwk_q_ca02h <= WKR;
    else            gwk_q_ca02h <= gwl_ca02h;
  end
  assign gev_wk_ca02h = gwk_q_ca02h;
  (* keep *) logic ckcf_q_ca01h, ckgr_q_ca01h;   // the credits: one flop each from the landing valid
  always_ff @(posedge rau_core_clk) begin
    if (o_rst_r02h) begin
      ckcf_q_ca01h <= 1'b0;
      ckgr_q_ca01h <= 1'b0;
    end else begin
      ckcf_q_ca01h <= cfgv_ca00h;
      ckgr_q_ca01h <= gv_ca00h;
    end
  end
  assign cfg_cr_ca01h  = ckcf_q_ca01h;
  assign grid_cr_ca01h = ckgr_q_ca01h;
  assign cfg_sl_ca01h  = 1'b0;
  assign grid_sl_ca01h = 1'b0;

endmodule

`undef CCV_CLK
`undef CCV_RST
