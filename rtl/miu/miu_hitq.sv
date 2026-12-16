//===-- miu_hitq.sv - MIU first-pass delay line: each lookup's MQ entry ----===//
//
// Spec: docs/design-snapshots/miu-spec.md (live: CCV per-block architecture
//       specs, MIU tab, "MA's Phase 2", slice 1): the stage table's R1 row
//       ("the hit delay line names each slot's MQ entry"), the module
//       partition's miu_hitq row (1, H+2 to R1: entry and slot, a lookup
//       slot a cycle), and Port NGD budgets (miu_hitq outputs from flops).
//       Slice 2, MA's ruling on MI-76 (a) (MA rev 298; the MIU tab's "Data
//       per line"): the line also carries a pass's {pass, tag}.
//
// A first-pass lookup on lookup slot k launches at H+2 and its response
// valid lands at R1 = H+7 on rsp slot k; that it lands then is its hit. This
// module carries, per lookup slot, which MQ entry and which address slot the
// lookup belongs to, from the lookup's launch to R1, so miu_rsp can name a
// hit's memop without a req_id read. Stage tags count from the memop's
// arrival M = 00, H = 05 (miu_cap's): R1 = 12.
//
// A later pass (MI-76 (a)) lands at its lookup's contract offset when it
// hits, as a first pass does. A lookup slot takes a pass only when no first
// pass owns it, so a slot's line holds one or the other: for a pass, its
// entry, the pass bit and its tag {record, L} (miu_pass's ct at the take),
// so R1 names a hitting pass's record and leader with no req_id read.
//
// The path, per cycle:
// - 05: address slot s's valid, miu_cap's a cycle on (v_cm04h), and lookup
//   slot k's pass candidate valid, miu_pass's flop at H-1 (cv_cm04h),
//   captured every cycle (CG-5): the only ungated flops but the reset's.
//   The candidate's valid goes a stage more (06): the lead of a pass's take.
// - 06: address slot s's {valid, MQ entry}, the entry from miu_pair's A1
//   flops (a1e_cm05h, held from H until the next pairing), under 05's valid.
// - 07: lookup slot k's {valid, entry, address slot}: the valid is
//   miu_lead's req valid (rv_cm06h), the address slot and entry those of
//   the leader's address slot (miu_lead's one-hot lq_cm06h, an AND-OR).
//   A pass the taker took on slot k (its flops: pv_cm06h, pe_cm06h and
//   pt_cm06h) enters in place of a first pass, its pass bit set. Enabled
//   while an address slot was valid at 06, a candidate stood, or the stage
//   holds one.
// - 08 to 12: the same, a stage a cycle, each lookup slot's group enabled
//   from the stage before's valid and its own. At 08 the valid drops a
//   lookup A2 dropped (miu_a2's dr_cm07h): DCU answers no drop (MA-27).
//
// Every group is enabled only while it takes a lookup or clears one, so its
// value changes in each enabled cycle (CG-3), and is closed while idle.
//
// The pass's lanes (MI-80): miu_rec's query (qv at its 00, the tag at 01,
// the lanes whose leader is L at 03) is raised from here, a pass's valid at
// 09 and its tag at 10, so the lanes land at 12, R1, as miu_rsp's mask.
// Each comes from its own output flop, a copy of the line's.
//
// Outputs (R1, 12): per lookup slot, the valid, the entry, the address slot
// (a first pass's; 0 for a pass), the pass bit and the tag (0 for a first
// pass), each straight from a flop that feeds nothing else. A pass's record,
// one-hot (hr, decoded at the flop as the entry is), is miu_rsp's read
// select of the record's copy (MI-187, MA rev 508): a pass's echo, A1 bits
// and lane map come from its record, never from its entry, which may be
// free by R1 (MA-54).
//
// The reference is the MIU model's first-pass hit (sim/miu/miu_block.cpp:
// a first pass's response at its contracted slot), and test/miu/hitq_tb.cpp
// holds this module to a value model of the line.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK miu_core_clk
`define CCV_RST rst_r01h
module miu_hitq #(
  parameter  int NS = ccv_params_pkg::CCV_MIU_PIPES,                                   // 4
  parameter  int NE = ccv_params_pkg::CCV_MIU_PIPES * ccv_prov_pkg::CCV_MEMOP_CREDITS, // 40
  parameter  int NL = 32,                                                              // lanes
  parameter  int NR = ccv_params_pkg::CCV_MIU_MEMOPS_INFLIGHT,                         // records
  parameter  int TW = $clog2(NR) + 5,                                                  // a pass's tag {record, L}
  localparam int NQ = NL / 8,                                                          // quarters
  localparam int EW = $clog2(NE),
  localparam int SB = (NS > 1) ? $clog2(NS) : 1
) (
  input  logic               miu_core_clk,
  input  logic               rst_n,
  // miu_cap's valids a cycle on: address slot s's address lands in A1 now.
  input  logic [NS-1:0]      v_cm04h,
  // miu_pair's A1 flops: address slot s's MQ entry at [s*EW +: EW].
  input  logic [NS*EW-1:0]   a1e_cm05h,
  // miu_lead's flops: lookup slot k's req valid, and its leader's (address
  // slot a, quarter q) one-hot at [(k*NS + a)*NQ + q].
  input  logic [NS-1:0]      rv_cm06h,
  input  logic [NS*NS*NQ-1:0] lq_cm06h,
  // miu_a2's flops: lookup slot k's drop.
  input  logic [NS-1:0]      dr_cm07h,
  // miu_pass's flops at H-1: lookup slot k's pass candidate valid (the lead).
  input  logic [NS-1:0]      cv_cm04h,
  // The pass taker's flops: a pass on lookup slot k, its entry and its tag.
  input  logic [NS-1:0]      pv_cm06h,
  input  logic [NS*EW-1:0]   pe_cm06h,
  input  logic [NS*TW-1:0]   pt_cm06h,
  // R1: lookup slot k's first pass, its MQ entry and its address slot.
  output logic [NS-1:0]      hv_cm12h,
  output logic [NS*EW-1:0]   he_cm12h,
  output logic [NS*NE-1:0]   hd_cm12h,      // a first pass's entry, one-hot (miu_rsp's read select); 0 for a pass
  output logic [NS*SB-1:0]   hs_cm12h,
  output logic [NS-1:0]      hp_cm12h,
  output logic [NS*TW-1:0]   ht_cm12h,
  output logic [NS*NR-1:0]   hr_cm12h,      // a pass's record, one-hot (miu_rsp's read select of its copy)
  // miu_rec's query: lookup slot k holds a pass at 09, its tag at 10.
  output logic [NS-1:0]      qv_cm09h,
  output logic [NS*TW-1:0]   qt_cm10h
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge miu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- 05: the address slots' valids, every cycle (CG-5) -----------------
  logic [NS-1:0] v_q_cm05h;
  logic [NS-1:0] c_q_cm05h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      v_q_cm05h <= '0;
      c_q_cm05h <= '0;
    end else begin
      v_q_cm05h <= v_cm04h;
      c_q_cm05h <= cv_cm04h;
    end
  end

  // ---- 06: each address slot's {valid, entry}, and the pass candidates'
  // valids, under one gate (its own flops: a valid at 05 or 06).
  logic [NS-1:0]    av_q_cm06h;
  logic [NS*EW-1:0] ae_q_cm06h;
  logic [NS-1:0]    c_q_cm06h;
  logic a_en_cm05h;
  assign a_en_cm05h = |v_q_cm05h || |av_q_cm06h || |c_q_cm05h || |c_q_cm06h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      av_q_cm06h <= '0;
      c_q_cm06h  <= '0;
    end else if (a_en_cm05h) begin
      av_q_cm06h <= v_q_cm05h;
      c_q_cm06h  <= c_q_cm05h;
    end
  end
  always_ff @(posedge miu_core_clk) begin
    if (a_en_cm05h) ae_q_cm06h <= a1e_cm05h;
  end

  // ---- 07: each lookup slot's {valid, entry, address slot} ---------------
  // The leader's address slot from the one-hot (OR over its quarters), and
  // that slot's entry, an AND-OR over the address slots.
  logic [NS*EW-1:0] le_d_cm06h;
  logic [NS*SB-1:0] ls_d_cm06h;
  always_comb begin
    for (int k = 0; k < NS; k++) begin
      logic [EW-1:0] e;
      logic [SB-1:0] s;
      e = '0;
      s = '0;
      for (int a = 0; a < NS; a++)
        if (|lq_cm06h[(k*NS + a)*NQ +: NQ]) begin
          e = e | ae_q_cm06h[a*EW +: EW];
          s = s | SB'(a);
        end
      // A pass's entry in place of a first pass's (never both on a slot),
      // each under its own valid: miu_lead's one-hot stands on a slot it
      // does not launch.
      le_d_cm06h[k*EW +: EW] = ({EW{rv_cm06h[k]}} & e) | ({EW{pv_cm06h[k]}} & pe_cm06h[k*EW +: EW]);
      ls_d_cm06h[k*SB +: SB] = {SB{rv_cm06h[k]}} & s;
    end
  end

  logic [NS-1:0]    v_q_cm07h;
  logic [NS*EW-1:0] e_q_cm07h;
  logic [NS*SB-1:0] s_q_cm07h;
  logic [NS-1:0]    p_q_cm07h;
  logic [NS*TW-1:0] t_q_cm07h;
  logic l_en_cm06h;
  assign l_en_cm06h = |av_q_cm06h || |c_q_cm06h || |v_q_cm07h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) v_q_cm07h <= '0;
    else if (l_en_cm06h) v_q_cm07h <= rv_cm06h | pv_cm06h;
  end
  always_ff @(posedge miu_core_clk) begin
    if (l_en_cm06h) begin
      e_q_cm07h <= le_d_cm06h;
      s_q_cm07h <= ls_d_cm06h;
      p_q_cm07h <= pv_cm06h;
      for (int k = 0; k < NS; k++)
        t_q_cm07h[k*TW +: TW] <= {TW{pv_cm06h[k]}} & pt_cm06h[k*TW +: TW];
    end
  end

  // ---- 08: less A2's drops -----------------------------------------------
  logic [NS-1:0]    v_q_cm08h;
  logic [NS*EW-1:0] e_q_cm08h;
  logic [NS*SB-1:0] s_q_cm08h;
  logic [NS-1:0]    p_q_cm08h;
  logic [NS*TW-1:0] t_q_cm08h;
  for (genvar k = 0; k < NS; k++) begin : g_s08
    logic ln_en_cm07h;
    assign ln_en_cm07h = v_q_cm07h[k] || v_q_cm08h[k];
    always_ff @(posedge miu_core_clk) begin
      if (rst_r01h) v_q_cm08h[k] <= 1'b0;
      else if (ln_en_cm07h) v_q_cm08h[k] <= v_q_cm07h[k] && !dr_cm07h[k];
    end
    always_ff @(posedge miu_core_clk) begin
      if (ln_en_cm07h) begin
        e_q_cm08h[k*EW +: EW] <= e_q_cm07h[k*EW +: EW];
        s_q_cm08h[k*SB +: SB] <= s_q_cm07h[k*SB +: SB];
        p_q_cm08h[k] <= p_q_cm07h[k];
        t_q_cm08h[k*TW +: TW] <= t_q_cm07h[k*TW +: TW];
      end
    end
  end

  // ---- 09 to 11: the line ------------------------------------------------
  logic [NS-1:0]    v_q_cm09h;
  (* keep *) logic [NS-1:0]    qv_q_cm09h;   // the query's valid, the port's own flop
  (* keep *) logic [NS*TW-1:0] qt_q_cm10h;   // the query's tag, the port's own flop
  logic [NS*EW-1:0] e_q_cm09h;
  logic [NS*SB-1:0] s_q_cm09h;
  logic [NS-1:0]    p_q_cm09h;
  logic [NS*TW-1:0] t_q_cm09h;
  logic [NS-1:0]    v_q_cm10h;
  logic [NS*EW-1:0] e_q_cm10h;
  logic [NS*SB-1:0] s_q_cm10h;
  logic [NS-1:0]    p_q_cm10h;
  logic [NS*TW-1:0] t_q_cm10h;
  logic [NS-1:0]    v_q_cm11h;
  logic [NS*EW-1:0] e_q_cm11h;
  logic [NS*SB-1:0] s_q_cm11h;
  logic [NS-1:0]    p_q_cm11h;
  logic [NS*TW-1:0] t_q_cm11h;
  for (genvar k = 0; k < NS; k++) begin : g_s09
    logic ln_en_cm08h;
    assign ln_en_cm08h = v_q_cm08h[k] || v_q_cm09h[k];
    always_ff @(posedge miu_core_clk) begin
      if (rst_r01h) begin
        v_q_cm09h[k]  <= 1'b0;
        qv_q_cm09h[k] <= 1'b0;
      end else if (ln_en_cm08h) begin
        v_q_cm09h[k]  <= v_q_cm08h[k];
        qv_q_cm09h[k] <= v_q_cm08h[k] && p_q_cm08h[k];
      end
    end
    always_ff @(posedge miu_core_clk) begin
      if (ln_en_cm08h) begin
        e_q_cm09h[k*EW +: EW] <= e_q_cm08h[k*EW +: EW];
        s_q_cm09h[k*SB +: SB] <= s_q_cm08h[k*SB +: SB];
        p_q_cm09h[k] <= p_q_cm08h[k];
        t_q_cm09h[k*TW +: TW] <= t_q_cm08h[k*TW +: TW];
      end
    end
  end
  for (genvar k = 0; k < NS; k++) begin : g_s10
    logic ln_en_cm09h;
    assign ln_en_cm09h = v_q_cm09h[k] || v_q_cm10h[k];
    always_ff @(posedge miu_core_clk) begin
      if (rst_r01h) v_q_cm10h[k] <= 1'b0;
      else if (ln_en_cm09h) v_q_cm10h[k] <= v_q_cm09h[k];
    end
    always_ff @(posedge miu_core_clk) begin
      if (ln_en_cm09h) begin
        e_q_cm10h[k*EW +: EW] <= e_q_cm09h[k*EW +: EW];
        s_q_cm10h[k*SB +: SB] <= s_q_cm09h[k*SB +: SB];
        p_q_cm10h[k] <= p_q_cm09h[k];
        t_q_cm10h[k*TW +: TW] <= t_q_cm09h[k*TW +: TW];
        qt_q_cm10h[k*TW +: TW] <= t_q_cm09h[k*TW +: TW];
      end
    end
  end
  for (genvar k = 0; k < NS; k++) begin : g_s11
    logic ln_en_cm10h;
    assign ln_en_cm10h = v_q_cm10h[k] || v_q_cm11h[k];
    always_ff @(posedge miu_core_clk) begin
      if (rst_r01h) v_q_cm11h[k] <= 1'b0;
      else if (ln_en_cm10h) v_q_cm11h[k] <= v_q_cm10h[k];
    end
    always_ff @(posedge miu_core_clk) begin
      if (ln_en_cm10h) begin
        e_q_cm11h[k*EW +: EW] <= e_q_cm10h[k*EW +: EW];
        s_q_cm11h[k*SB +: SB] <= s_q_cm10h[k*SB +: SB];
        p_q_cm11h[k] <= p_q_cm10h[k];
        t_q_cm11h[k*TW +: TW] <= t_q_cm10h[k*TW +: TW];
      end
    end
  end

  // ---- 12 (R1): the outputs ----------------------------------------------
  // The valid's (* keep *) copy is the stage's own enable term; the port's
  // flop feeds nothing inside (a register that drives an output is held on
  // every path it starts to that output's budget).
  (* keep *) logic [NS-1:0] vi_q_cm12h;
  (* keep *) logic [NS-1:0] vo_q_cm12h;
  logic [NS*EW-1:0] e_q_cm12h;
  logic [NS*NE-1:0] d_q_cm12h;       // a first pass's e, decoded at the flop: miu_rsp's 40:1 read (a pass reads its record, MI-187)
  logic [NS*SB-1:0] s_q_cm12h;
  logic [NS-1:0]    p_q_cm12h;
  logic [NS*TW-1:0] t_q_cm12h;
  logic [NS*NR-1:0] r_q_cm12h;       // a pass's record, decoded at the flop
  for (genvar k = 0; k < NS; k++) begin : g_s12
    logic ln_en_cm11h;
    assign ln_en_cm11h = v_q_cm11h[k] || vi_q_cm12h[k];
    always_ff @(posedge miu_core_clk) begin
      if (rst_r01h) begin
        vi_q_cm12h[k] <= 1'b0;
        vo_q_cm12h[k] <= 1'b0;
      end else if (ln_en_cm11h) begin
        vi_q_cm12h[k] <= v_q_cm11h[k];
        vo_q_cm12h[k] <= v_q_cm11h[k];
      end
    end
    always_ff @(posedge miu_core_clk) begin
      if (ln_en_cm11h) begin
        e_q_cm12h[k*EW +: EW] <= e_q_cm11h[k*EW +: EW];
        for (int e = 0; e < NE; e++) d_q_cm12h[k*NE + e] <= !p_q_cm11h[k] && e_q_cm11h[k*EW +: EW] == EW'(e);
        s_q_cm12h[k*SB +: SB] <= s_q_cm11h[k*SB +: SB];
        p_q_cm12h[k] <= p_q_cm11h[k];
        t_q_cm12h[k*TW +: TW] <= t_q_cm11h[k*TW +: TW];
        for (int r = 0; r < NR; r++)
          r_q_cm12h[k*NR + r] <= p_q_cm11h[k] && t_q_cm11h[k*TW + 5 +: TW - 5] == (TW - 5)'(r);
      end
    end
  end
  assign hv_cm12h = vo_q_cm12h;
  assign hr_cm12h = r_q_cm12h;
  assign he_cm12h = e_q_cm12h;
  assign hd_cm12h = d_q_cm12h;
  assign hs_cm12h = s_q_cm12h;
  assign hp_cm12h = p_q_cm12h;
  assign qv_cm09h = qv_q_cm09h;
  assign qt_cm10h = qt_q_cm10h;
  assign ht_cm12h = t_q_cm12h;

  // A lookup slot's req valid names exactly one leader (footprints are
  // disjoint, V-60): its one-hot is never two address slots.
  logic [NS-1:0] bad_cm06h;
  for (genvar k = 0; k < NS; k++) begin : g_a
    logic [NS-1:0] as_cm06h;
    for (genvar a = 0; a < NS; a++) begin : g_o
      assign as_cm06h[a] = |lq_cm06h[(k*NS + a)*NQ +: NQ];
    end
    assign bad_cm06h[k] = rv_cm06h[k] && (as_cm06h == '0 || (as_cm06h & (as_cm06h - 1'b1)) != '0);
  end
  `CCV_ASSERT(one_slot, bad_cm06h == '0)
  // A slot takes a pass only when no first pass owns it, and only behind a
  // candidate that stood at H-1 (the lead this module's enable reads).
  `CCV_ASSERT(pass_or_first, (rv_cm06h & pv_cm06h) == '0)
  `CCV_ASSERT(pass_led, (pv_cm06h & ~c_q_cm06h) == '0)

endmodule
`undef CCV_CLK
`undef CCV_RST
