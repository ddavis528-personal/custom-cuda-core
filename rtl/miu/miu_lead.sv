//===-- miu_lead.sv - MIU A1 group leaders, set-index lead and the valid --===//
//
// Spec: docs/design-snapshots/miu-spec.md (live: CCV per-block architecture
//       specs, MIU tab, "MA's Phase 2", slice 1: the stage table's H row,
//       the module partition's miu_lead row, "Pipes, lane groups and lookup
//       slots", "The drop"), MI-25 (D) (MA revs 191, 195) for the forms, and
//       MI-27 (MA rev 196): A1 is (b), the narrow sum.
//
// A memop of footprint F (4, 2 or 1 pipes) arrives on address slot s, its
// lead pipe ctz(pipes) = s, and owns the lookup slots of its pipes. Its 32
// lanes split into F groups of 32/F consecutive lanes, group g on the
// footprint's g-th slot, and a group's lookup is the line of its leader
// (MA-4): its first lane by position, fixed (MA rev 199, re:MI-31), never
// an address compare (AR 362 (2)). The lookup launches when the group has
// an active lane; when the leader lane is not one, A2 drops it (the memop
// finishes in passes).
//
// A1 (H, tag 05), (b) of MI-27: a first-pass lookup is a .global load,
// whose base sits at bit 16 and up (the slot form's window too), so below
// bit 16 a lane's sum is (index << scale) + disp. A leader is a quarter's
// lane 0, so per address slot and quarter only that lane adds: three
// 16-bit 2-input adds (scale 0, 1, 2) of its index's low bits and the
// quarter's copy of disp (miu_pair's a1q, one per quarter), the scale
// picking after. A group of 16 or 32 lanes takes its first quarter.
// Lookup slot k takes the group of the memop whose pipes hold k
// (footprints are disjoint, V-60, so at most one); the route's AND-OR over
// (address slot, quarter) carries the form's select too.
//
// The set index (lead_set_index: address bits [15:7]) is a field select on
// that sum, with no add (MI-25 (D) (4)): S[15:7] for an ordinary or
// slot-form access; S[10:2] for an interleaved one (O-83: the address below
// bit 16 is {b >> 2, l, b[1:0]}); disp[10:2] for the local form (O-69: C's
// bits [15:7]). Its low bits are the bank (AR 364).
//
// The gate, on every bank (MI-27 (1)): all of used[b] ? ge2[b] : ge1[b],
// miu_cred's flops ge1/ge2 and used[b], this module's flop of its own
// launches last cycle, so the gate reads no bank of the sum.
//
// The leader's whole sum is A2's: miu_a2 picks S from miu_agu8's flops by
// an AND-OR on the (address slot, quarter) one-hot this module flops (at
// most three are possible per lookup slot). For an interleaved leader's
// VPN this module flops its low part beside the sum, l6 = {0, S[15:11]} +
// bl (one 3-input 18-bit add per scale, less 32 when S's own add carries
// out of bit 15), and R(ctx)'s VPN[31:6] for l6's carry 0 and 1 (lo8 +
// ctx and + 1, each carry picking hi or hi + 1, as miu_form's C), so A2
// takes the VPN by one 2:1 (miu_a2: 23.3 NGD, MI-32).
//
// A pass (MI-52 (1), MA rev 224): miu_pass decides at H-1 whether lookup
// slot k takes its candidate k (no memop in A1 owns k by footprint, and the
// credit gate on the candidate's bank passes) and flops the take, tq. At H
// that flop loads the pass's own valid and bank flops beside the first
// pass's, and no 2:1 stands in front of the set index (MA rev 224 placed
// one there; the leader adders' path to it takes the whole 25, MIU tab rev
// 163): lead_set_index is a first pass's alone, and A2 takes a pass's bank
// from its PA line. A slot carries a first pass or a pass, never both (the
// footprint's slots are the first passes' alone). The pass's fields are
// flopped for A2 (miu_a2's payload select), miu_hitq and miu_ids: PA line,
// fold, kind, tag, MQ entry, and a re-ask's held id. The pass spends its
// bank's credit as a first pass does (qv), and used counts it.
//
// Flops (tag 06, H+1), each output from its own: per lookup slot, the
// first pass's valid rv (A2's leader, miu_hitq, miu_tlb), the req valid qv
// (DCU and, as the spend, miu_cred: a first pass or a pass), the id take
// it (miu_ids: a re-ask takes none), and lead_set_index; for A2 the
// leader's (address slot, quarter) one-hot, its lane's activity, the form
// {interleaved, local}, l6 and R(ctx)'s two VPN highs; the pass's take and
// fields; and used by bank (ud), for miu_pass's take at H-1 next cycle.
// Inside, (* keep *) copies: the valid and the bank, for used[b].
//
// Inputs are miu_cap's, miu_pair's, miu_form's, miu_cred's and miu_pass's
// flops (arrival 0; MIU tab, "Port NGD budgets"), and every output comes
// straight from a flop.
//
// The reference is the MIU model's leadersOf and the A1 gate
// (sim/miu/miu_block.cpp), and test/miu/lead_tb.cpp holds this module to a
// value model of them.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK miu_core_clk
`define CCV_RST rst_r01h
module miu_lead #(
  parameter  int NS = ccv_params_pkg::CCV_MIU_PIPES,          // address and lookup slots, 4
  parameter  int NL = ccv_params_pkg::CCV_W_LANE_MASK,        // lanes, 32
  parameter  int WL = 32,                                     // a lane's base
  parameter  int NB = ccv_params_pkg::CCV_DCU_BANKS,          // banks, 8
  parameter  int PW = ccv_prov_pkg::CCV_PRIV_WINDOWS,         // 1
  parameter  int NE = ccv_params_pkg::CCV_MIU_PIPES * ccv_prov_pkg::CCV_MEMOP_CREDITS, // MQ entries, 40
  parameter  int FW = ccv_prov_pkg::CCV_W_PA_FOLD,            // pa_fold
  parameter  int KW = 3,                                      // a lookup's kind (miu_kind_pkg)
  parameter  int TW = 8,                                      // a pass's tag {record, L}
  parameter  int IW = ccv_prov_pkg::CCV_P_W_REQ_MIU_DCU,      // req_id, 8
  parameter  int NC = 7,                                      // miu_pass's candidate registers (MA 696)
  localparam int LW = 41,                                     // a PA line, PA[47:7]
  localparam int EW = $clog2(NE),
  localparam int SW = 9,                                      // lead_set_index: [15:7]
  localparam int NK = 8,                                      // the request's valid and lead_set_index copies (TI-948)
  localparam int BW = (NB > 1) ? $clog2(NB) : 1,
  localparam int NQ = NL / 8,                                 // lane quarters, 4
  localparam int PK = $clog2(PW),
  localparam int WHW = WL - PK,
  localparam int RK = 61                                      // miu_form's rk (k = 0)
) (
  input  logic                miu_core_clk,
  input  logic                rst_n,
  // miu_cap's valids a cycle on: slot s's address lands in its flops now.
  input  logic [NS-1:0]       v_cm04h,
  // A1: slot s may launch first-pass lookups (a global load on its first
  // A1, contracted, with no hold A1 knows from flopped state).
  input  logic [NS-1:0]       ld_cm05h,
  // A1: the slot's memop fields (miu_pair's flops): its pipes, and per lane
  // quarter q a copy of {sh2, sh1, disp[15:0]} at [(s*NQ + q)*18 +: 18].
  input  logic [NS*NS-1:0]    pipes_cm05h,
  input  logic [NS*NQ*18-1:0] dq_cm05h,
  // A1: every lane's operands (miu_cap's flops): the mask, the base (the
  // window decision's) and the index's low 16 bits.
  input  logic [NS*NL-1:0]    am_cm05h,
  input  logic [NS*NL*WL-1:0] base_cm05h,
  input  logic [NS*NL*16-1:0] idx_cm05h,
  // A1: the forms (miu_form's flops at H).
  input  logic [NS*3-1:0]     fs_cm05h,      // {interleaved-eligible, local, slot}
  input  logic [NS*WHW-1:0]   wh_cm05h,
  input  logic [NS*NL-1:0]    dh_cm05h,
  input  logic [NS*RK-1:0]    rk_cm05h,      // {ctx, hi + 1, hi, lo8, bl}, miu_form's
  // The gate (miu_cred's flops).
  input  logic [NB-1:0]       ge1_cm05h,
  input  logic [NB-1:0]       ge2_cm05h,
  // miu_pass's candidates (MI-52, MA rev 224): candidate k stands at H-1
  // (the lead), miu_pass's flop of its take at H, and
  // the register's fields, which hold through H.
  // Register r is on slot r mod NS (MA 696).
  input  logic [NC-1:0]       cv_cm04h,
  input  logic [NC-1:0]       tq_cm05h,
  input  logic [NC*LW-1:0]    ca_cm05h,      // PA line: set index [8:0], bank [BW-1:0]
  input  logic [NC*FW-1:0]    cf_cm05h,
  input  logic [NC*KW-1:0]    ck_cm05h,
  input  logic [NC*TW-1:0]    ct_cm05h,
  input  logic [NC*EW-1:0]    ce_cm05h,
  input  logic [NC-1:0]       cr_cm05h,      // a re-ask: it launches with ci, taking no id
  input  logic [NC*IW-1:0]    ci_cm05h,
  // H+1: lookup slot k's req valid and lead_set_index (DCU), and the spend
  // (miu_cred).
  output logic [NS-1:0]       rv_cm06h,
  output logic [NS*SW-1:0]    lsi_cm06h,
  // A2: lookup slot k's fixed leader (MA rev 199): its (address slot,
  // quarter) one-hot at [k*NS*NQ + s*NQ + q], the lane q*8 of slot s; that
  // lane active; the form {interleaved, local}; and the interleaved VPN's
  // parts: l6 = {0, S[15:11]} + bl (VPN[5:0] and the carry), and R(ctx)'s
  // VPN[31:6] for carry 0 and 1 (26 bits each, rh at [k*52 +: 52], carry 0
  // low).
  output logic [NS*NS*NQ-1:0] lq_cm06h,
  output logic [NS-1:0]       la_cm06h,
  output logic [NS*2-1:0]     fm_cm06h,
  // Two (* keep *) copies of the form, so each of miu_a2's three readers
  // (the VPN's two halves, the page offset) drives 16 loads or fewer.
  output logic [NS*2-1:0]     fmb_cm06h,
  output logic [NS*2-1:0]     fmc_cm06h,
  output logic [NS*7-1:0]     l6_cm06h,
  output logic [NS*52-1:0]    rh_cm06h,
  // H+1: slot k's req valid for DCU and miu_cred's spend, a first pass's or
  // a pass's (rv is a first pass's alone); the take of slot k's
  // preselected id (miu_ids: a re-ask takes none); and used, these
  // launches (qv) by bank, decoded from this module's (* keep *) flops (not a
  // flop itself), read by miu_pass's take.
  output logic [NS-1:0]       qv_cm06h,
  // H+1: the request's fanout copies (MA 659 option (1), AR-591, TI-948):
  // per slot k, copy j = 1..NK of qv (valid_k<j>) at [k*NK + j-1] and of
  // lead_set_index (lead_set_index_k<j>) at [(k*NK + j-1)*SW +: SW], each
  // from its own (* keep *) flop, equal to its field bit for bit.
  output logic [NS*NK-1:0]    qvk_cm06h,
  output logic [NS*NK*SW-1:0] lsik_cm06h,
  output logic [NS-1:0]       it_cm06h,
  output logic [NB-1:0]       ud_cm06h,
  // H+1: the pass slot k took (the taker's flops; miu_hitq, miu_a2,
  // miu_ids): its PA line, fold, kind, tag, MQ entry, and a re-ask's id.
  output logic [NS-1:0]       pv_cm06h,
  output logic [NS*LW-1:0]    pa_cm06h,
  output logic [NS*FW-1:0]    pf_cm06h,
  output logic [NS*KW-1:0]    pk_cm06h,
  output logic [NS*TW-1:0]    pt_cm06h,
  output logic [NS*EW-1:0]    pe_cm06h,
  output logic [NS-1:0]       pr_cm06h,
  output logic [NS*IW-1:0]    pi_cm06h
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge miu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- The valids, a cycle on: an address in A1 (CG-5) -------------------
  // And which pass candidates stood at H-1: a take is possible now.
  logic [NS-1:0] v_q_cm05h;
  logic [NC-1:0] cq_q_cm05h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      v_q_cm05h  <= '0;
      cq_q_cm05h <= '0;
    end else begin
      v_q_cm05h  <= v_cm04h;
      cq_q_cm05h <= cv_cm04h;
    end
  end
  logic c_q_cm05h;
  assign c_q_cm05h = |cq_q_cm05h;

  function automatic logic [15:0] ks16(input logic [15:0] a, input logic [15:0] b);
    logic [15:0] g, p, gn, pn;
    g = a & b;
    p = a ^ b;
    for (int d = 1; d < 16; d = d * 2) begin
      gn = g;
      pn = p;
      for (int i = d; i < 16; i = i + 1) begin
        gn[i] = g[i] | (p[i] & g[i-d]);
        pn[i] = p[i] & p[i-d];
      end
      g = gn;
      p = pn;
    end
    ks16 = (a ^ b) ^ {g[14:0], 1'b0};
  endfunction

  // S[15:11] + bl, beside the sum: a 3:2 of the two operands' low 16 bits
  // and bl << 11, one 18-bit add, bits [17:11]; less 32 when the 16-bit sum
  // carries out of bit 15 (S is that sum's low 16 bits).
  function automatic logic [6:0] l6f(input logic [15:0] a, input logic [15:0] b, input logic [5:0] c);
    logic [17:0] x, y, u, v, g, p, gn, pn;
    logic [16:0] w;
    x = {2'b0, a};
    y = {2'b0, b};
    u = {1'b0, c, 11'b0};
    v = x ^ y ^ u;
    w = (x[16:0] & y[16:0]) | (x[16:0] & u[16:0]) | (y[16:0] & u[16:0]);
    g = v & {w, 1'b0};
    p = v ^ {w, 1'b0};
    for (int d = 1; d < 18; d = d * 2) begin
      gn = g;
      pn = p;
      for (int i = d; i < 18; i = i + 1) begin
        gn[i] = g[i] | (p[i] & g[i-d]);
        pn[i] = p[i] & p[i-d];
      end
      g = gn;
      p = pn;
    end
    x = (v ^ {w, 1'b0}) ^ {g[16:0], 1'b0};
    w = 17'(a) + 17'(b);
    l6f = x[17:11] - {w[16], 5'b0};
  endfunction

  // ---- The gate, every bank -------------------------------------------------
  logic [NB-1:0] used_cm05h;
  logic          gt_cm05h;
  assign gt_cm05h = &((used_cm05h & ge2_cm05h) | (~used_cm05h & ge1_cm05h));

  // ---- Per address slot and quarter: the first lane's sum ----------------
  // The fixed leader (MA rev 199) is a group's first lane by position, a
  // quarter's lane 0, so a quarter adds only that lane: its sums at scale 0,
  // 1 and 2, the scale picking after.
  logic [NS*NQ*SW-1:0] qi_cm05h;     // ordinary: S[15:7]
  logic [NS*NQ*SW-1:0] qj_cm05h;     // interleaved: S[10:2]
  logic [NS*NQ*7-1:0]  q6_cm05h;     // {0, S[15:11]} + bl, the interleaved VPN's low bits
  logic [NS*NQ-1:0]    qh_cm05h;     // the quarter has an active lane
  logic [NS*NQ-1:0]    qa_cm05h;     // its lane 0 is active
  logic [NS-1:0]       sil_cm05h, slc_cm05h;   // the slot's form: interleaved, local
  logic [NS*52-1:0]    sr_cm05h;     // the slot's R(ctx) VPN[31:6], carry 0 and 1
  for (genvar s = 0; s < NS; s = s + 1) begin : g_slot
    always_comb begin
      // Lane d's base by its one-hot, then one compare with W >> k.
      logic [WHW-1:0] bd;
      logic [8:0]     t0, t1;
      logic [6:0]     cx;
      logic [7:0]     l8;
      logic [19:0]    h0, h1;
      bd = '0;
      for (int i = 0; i < NL; i++)
        bd = bd | ({WHW{dh_cm05h[s*NL + i]}} & base_cm05h[(s*NL + i)*WL + PK +: WHW]);
      sil_cm05h[s] = fs_cm05h[s*3 + 2] & (bd == wh_cm05h[s*WHW +: WHW]);
      slc_cm05h[s] = fs_cm05h[s*3 + 1];
      // R(ctx) as miu_form's C: lo8 + ctx, and + 1 for a carry from below;
      // each carry picks hi or hi + 1 (no add after the sum's).
      {cx, h1, h0, l8} = rk_cm05h[s*RK + 6 +: RK - 6];
      t0 = 9'(l8) + 9'(cx);
      t1 = 9'(l8) + 9'(cx) + 9'd1;
      sr_cm05h[s*52 +: 52] = {t1[8] ? h1[17:0] : h0[17:0], t1[7:0],
                              t0[8] ? h1[17:0] : h0[17:0], t0[7:0]};
    end
    for (genvar q = 0; q < NQ; q = q + 1) begin : g_q
      logic [15:0] d_cm05h, ix_cm05h;
      logic        sh1_cm05h, sh2_cm05h;
      logic [47:0] lix_cm05h;        // lane 0's sums at scale 0, 1, 2
      logic [20:0] l6x_cm05h;        // and its l6 at each
      always_comb begin
        d_cm05h   = dq_cm05h[(s*NQ + q)*18 +: 16];
        sh1_cm05h = dq_cm05h[(s*NQ + q)*18 + 16];
        sh2_cm05h = dq_cm05h[(s*NQ + q)*18 + 17];
        for (int c = 0; c < 3; c++)
        begin
          lix_cm05h[c*16 +: 16] = ks16(idx_cm05h[(s*NL + q*8)*16 +: 16] << c, d_cm05h);
          l6x_cm05h[c*7 +: 7]   = l6f(idx_cm05h[(s*NL + q*8)*16 +: 16] << c, d_cm05h,
                                      rk_cm05h[s*RK +: 6]);
        end
        ix_cm05h = ({16{sh2_cm05h}} & lix_cm05h[32 +: 16]) |
                   ({16{sh1_cm05h && !sh2_cm05h}} & lix_cm05h[16 +: 16]) |
                   ({16{!(sh1_cm05h || sh2_cm05h)}} & lix_cm05h[0 +: 16]);
        qi_cm05h[(s*NQ + q)*SW +: SW] = ix_cm05h[7 +: SW];
        qj_cm05h[(s*NQ + q)*SW +: SW] = ix_cm05h[2 +: SW];
        q6_cm05h[(s*NQ + q)*7 +: 7]   = ({7{sh2_cm05h}} & l6x_cm05h[14 +: 7]) |
                                        ({7{sh1_cm05h && !sh2_cm05h}} & l6x_cm05h[7 +: 7]) |
                                        ({7{!(sh1_cm05h || sh2_cm05h)}} & l6x_cm05h[0 +: 7]);
        qh_cm05h[s*NQ + q]            = |am_cm05h[s*NL + q*8 +: 8];
        qa_cm05h[s*NQ + q]            = am_cm05h[s*NL + q*8];
      end
    end
  end

  // ---- Lookup slot k: its group's fixed leader -----------------------------
  // Slot s's memop owns k when pipes_s[k]; its group is g = the pipes below
  // k, of F = |pipes|, the quarters [g * 4/F, (g + 1) * 4/F); the leader is
  // the first of them's lane 0. One-hot over (s, q); the lookup launches if
  // the group has an active lane (A2 drops it if the leader is not one).
  logic [NS*NS*NQ-1:0] rsel_cm05h;   // [k][s][q]
  logic [NS-1:0]       ga_cm05h;     // slot k's group has an active lane
  always_comb begin
    rsel_cm05h = '0;
    ga_cm05h   = '0;
    for (int s = 0; s < NS; s++) begin
      logic [NS-1:0] pp;
      logic [NQ-1:0] h;
      logic          a4, a2, a1;
      pp = pipes_cm05h[s*NS +: NS];
      h  = qh_cm05h[s*NQ +: NQ];
      a4 = &pp;                                    // footprint 4: quarter k
      a1 = (pp & (pp - NS'(1))) == '0;             // footprint 1: the first quarter
      a2 = !a4 && !a1;                             // footprint 2: a half each
      for (int k = s; k < NS; k++) begin
        logic act, up;
        act = v_q_cm05h[s] && ld_cm05h[s] && pp[k];
        up  = k != s;                              // footprint 2's second group
        for (int q = 0; q < NQ; q++)
          rsel_cm05h[(k*NS + s)*NQ + q] = act && (
              (a4 && q == k) || (a2 && q == (up ? 2 : 0)) || (a1 && q == 0));
        ga_cm05h[k] = ga_cm05h[k] | (act && (
              (a4 && h[k]) || (a2 && (up ? (h[2] || h[3]) : (h[0] || h[1]))) || (a1 && (|h))));
      end
    end
  end

  // The leader's fields per lookup slot, routed by the one-hot, and the gate.
  logic [NS-1:0]    rv_d_cm05h, la_d_cm05h;
  logic [NS*SW-1:0] lsi_d_cm05h;
  logic [NS*2-1:0]  fm_d_cm05h;
  logic [NS*7-1:0]  l6_d_cm05h;
  logic [NS*52-1:0] rh_d_cm05h;
  always_comb begin
    for (int k = 0; k < NS; k++) begin
      logic [SW-1:0] si;
      logic [6:0]    s6;
      logic [51:0]   r;
      logic          la, il, lc;
      si = '0; s6 = '0; r = '0; la = 1'b0; il = 1'b0; lc = 1'b0;
      for (int s = 0; s < NS; s++)
        for (int q = 0; q < NQ; q++) begin
          logic h;
          h  = rsel_cm05h[(k*NS + s)*NQ + q];
          // The route and the form in one AND-OR (the form's selects are
          // early): local disp[10:2], interleaved S[10:2], else S[15:7].
          si = si | ({SW{h && slc_cm05h[s]}} & dq_cm05h[(s*NQ + q)*18 + 2 +: SW]) |
                    ({SW{h && !slc_cm05h[s] && sil_cm05h[s]}} & qj_cm05h[(s*NQ + q)*SW +: SW]) |
                    ({SW{h && !slc_cm05h[s] && !sil_cm05h[s]}} & qi_cm05h[(s*NQ + q)*SW +: SW]);
          s6 = s6 | ({7{h}} & q6_cm05h[(s*NQ + q)*7 +: 7]);
          r  = r  | ({52{h}} & sr_cm05h[s*52 +: 52]);
          la = la | (h && qa_cm05h[s*NQ + q]);
          il = il | (h && !slc_cm05h[s] && sil_cm05h[s]);
          lc = lc | (h && slc_cm05h[s]);
        end
      rv_d_cm05h[k]           = ga_cm05h[k] && gt_cm05h;
      lsi_d_cm05h[k*SW +: SW] = si;
      la_d_cm05h[k]           = la;
      fm_d_cm05h[k*2 +: 2]    = {il, lc};
      l6_d_cm05h[k*7 +: 7]    = s6;
      rh_d_cm05h[k*52 +: 52]  = r;
    end
  end

  // ---- Flops: H+1 ----------------------------------------------------------
  // The valids with a memop in A1, or the cycle after a launch to clear
  // them (CG-5: both from this module's own flops); the payload, a guarded
  // one read only under the valid, with a memop in A1. Two (* keep *)
  // copies of the valid and of the bank: one drives the port, the other
  // used[b] (a register that drives an output is held on every path it
  // starts to that output's budget). A pass (miu_pass's take, tq) has its
  // own valid and bank flops beside a first pass's, so nothing of it sits
  // on the leader adders' path to lsi (dh, base: the whole 25, MIU tab rev
  // 163); used ORs both after the flops, and ud_cm06h, miu_pass's used, is
  // the same decode from a third copy of each.
  // The take per slot (a slot takes one register at most), and its re-ask.
  logic [NS-1:0] ts_cm05h, tr_cm05h;
  always_comb begin
    ts_cm05h = '0;
    tr_cm05h = '0;
    for (int r = 0; r < NC; r++) begin
      ts_cm05h[r % NS] |= tq_cm05h[r];
      tr_cm05h[r % NS] |= tq_cm05h[r] && cr_cm05h[r];
    end
  end
  (* keep *) logic [NS-1:0]    ru_q_cm05h;
  (* keep *) logic [NS-1:0]    rvo_q_cm06h;
  (* keep *) logic [NS-1:0]    qvo_q_cm06h;
  (* keep *) logic [NS*BW-1:0] bk_q_cm05h;
  (* keep *) logic [NC-1:0]    pu_q_cm05h;
  (* keep *) logic [NC*BW-1:0] pb_q_cm05h;
  (* keep *) logic [NS-1:0]    ruo_q_cm06h;
  (* keep *) logic [NC-1:0]    puo_q_cm06h;
  (* keep *) logic [NS*BW-1:0] bko_q_cm06h;
  (* keep *) logic [NC*BW-1:0] pbo_q_cm06h;
  (* keep *) logic [NC-1:0]    psq_q_cm06h;  // the take, for the outputs' select
  logic [NS-1:0] it_q_cm06h, pv_q_cm06h;
  logic pay_en_cm05h;
  assign pay_en_cm05h = |v_q_cm05h;
  // cq a cycle on (cs): a register's fields hold from its candidate's first
  // cycle to the cycle after its take, and it reloads only while free (no
  // candidate), so they load here once, on cq's first cycle.
  logic [NC-1:0] cs_q_cm05h;
  logic rv_en_cm05h;
  assign rv_en_cm05h = pay_en_cm05h || c_q_cm05h || (|ru_q_cm05h) || (|pu_q_cm05h) || (|cs_q_cm05h) ||
                      rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (rv_en_cm05h) begin
      ru_q_cm05h  <= rst_r01h ? '0 : rv_d_cm05h;
      ruo_q_cm06h <= rst_r01h ? '0 : rv_d_cm05h;
      pu_q_cm05h  <= rst_r01h ? '0 : tq_cm05h;
      puo_q_cm06h <= rst_r01h ? '0 : tq_cm05h;
      rvo_q_cm06h <= rst_r01h ? '0 : rv_d_cm05h;
      psq_q_cm06h <= rst_r01h ? '0 : tq_cm05h;
      qvo_q_cm06h <= rst_r01h ? '0 : rv_d_cm05h | ts_cm05h;
      it_q_cm06h  <= rst_r01h ? '0 : rv_d_cm05h | (ts_cm05h & ~tr_cm05h);
      pv_q_cm06h  <= rst_r01h ? '0 : ts_cm05h;
      cs_q_cm05h  <= rst_r01h ? '0 : cq_q_cm05h;
    end
  end
  // The pass's fields, a guarded payload read only under pv, loaded per
  // register on the first cycle its candidate stood at H-1 (cq and not
  // cs); a slot's outputs are its taken register's (psq), a 2:1 AND-OR
  // after the flops (MA 696).
  (* keep *) logic [NC*LW-1:0] pa_q_cm06h;   // kept: not merged with pb, which reaches used
  logic [NC*FW-1:0] pf_q_cm06h;
  logic [NC*KW-1:0] pk_q_cm06h;
  logic [NC*TW-1:0] pt_q_cm06h;
  logic [NC*EW-1:0] pe_q_cm06h;
  logic [NC-1:0]    pr_q_cm06h;
  logic [NC*IW-1:0] pi_q_cm06h;
  for (genvar k = 0; k < NC; k++) begin : g_pp
    logic pp_en_cm05h;
    assign pp_en_cm05h = cq_q_cm05h[k] && !cs_q_cm05h[k];
    always_ff @(posedge miu_core_clk) begin
      if (pp_en_cm05h) begin
        pa_q_cm06h[k*LW +: LW]  <= ca_cm05h[k*LW +: LW];
        pf_q_cm06h[k*FW +: FW]  <= cf_cm05h[k*FW +: FW];
        pk_q_cm06h[k*KW +: KW]  <= ck_cm05h[k*KW +: KW];
        pt_q_cm06h[k*TW +: TW]  <= ct_cm05h[k*TW +: TW];
        pe_q_cm06h[k*EW +: EW]  <= ce_cm05h[k*EW +: EW];
        pr_q_cm06h[k]           <= cr_cm05h[k];
        pi_q_cm06h[k*IW +: IW]  <= ci_cm05h[k*IW +: IW];
        pb_q_cm05h[k*BW +: BW]  <= ca_cm05h[k*LW +: BW];
        pbo_q_cm06h[k*BW +: BW] <= ca_cm05h[k*LW +: BW];
      end
    end
  end
  always_comb begin
    pa_cm06h = '0; pf_cm06h = '0; pk_cm06h = '0; pt_cm06h = '0;
    pe_cm06h = '0; pr_cm06h = '0; pi_cm06h = '0;
    for (int r = 0; r < NC; r++) begin
      pa_cm06h[(r % NS)*LW +: LW] |= {LW{psq_q_cm06h[r]}} & pa_q_cm06h[r*LW +: LW];
      pf_cm06h[(r % NS)*FW +: FW] |= {FW{psq_q_cm06h[r]}} & pf_q_cm06h[r*FW +: FW];
      pk_cm06h[(r % NS)*KW +: KW] |= {KW{psq_q_cm06h[r]}} & pk_q_cm06h[r*KW +: KW];
      pt_cm06h[(r % NS)*TW +: TW] |= {TW{psq_q_cm06h[r]}} & pt_q_cm06h[r*TW +: TW];
      pe_cm06h[(r % NS)*EW +: EW] |= {EW{psq_q_cm06h[r]}} & pe_q_cm06h[r*EW +: EW];
      pr_cm06h[r % NS]            |= psq_q_cm06h[r] && pr_q_cm06h[r];
      pi_cm06h[(r % NS)*IW +: IW] |= {IW{psq_q_cm06h[r]}} & pi_q_cm06h[r*IW +: IW];
    end
  end
  (* keep *) logic [NS*SW-1:0] lsi_q_cm06h;
  logic [NS*NS*NQ-1:0] lq_q_cm06h;
  logic [NS-1:0]       la_q_cm06h;
  (* keep *) logic [NS*2-1:0] fm_q_cm06h, fmb_q_cm06h, fmc_q_cm06h;
  logic [NS*7-1:0]     l6_q_cm06h;
  logic [NS*52-1:0]    rh_q_cm06h;
  always_ff @(posedge miu_core_clk) begin
    if (pay_en_cm05h) begin
      lsi_q_cm06h <= lsi_d_cm05h;
      lq_q_cm06h  <= rsel_cm05h;
      la_q_cm06h  <= la_d_cm05h;
      fm_q_cm06h  <= fm_d_cm05h;
      fmb_q_cm06h <= fm_d_cm05h;
      fmc_q_cm06h <= fm_d_cm05h;
      l6_q_cm06h  <= l6_d_cm05h;
      rh_q_cm06h  <= rh_d_cm05h;
    end
  end
  // The bank, for used: a first pass's under its memop (a pass's, pb, is
  // its line's low bits, under the candidate's lead).
  always_ff @(posedge miu_core_clk) begin
    if (pay_en_cm05h)
      for (int k = 0; k < NS; k++) begin
        bk_q_cm05h[k*BW +: BW]  <= lsi_d_cm05h[k*SW +: BW];
        bko_q_cm06h[k*BW +: BW] <= lsi_d_cm05h[k*SW +: BW];
      end
  end
  logic [NB-1:0] udd_cm06h;
  always_comb begin
    used_cm05h = '0;
    udd_cm06h   = '0;
    for (int k = 0; k < NS; k++) begin
      used_cm05h = used_cm05h | ({NB{ru_q_cm05h[k]}} & (NB'(1) << bk_q_cm05h[k*BW +: BW]));
      udd_cm06h   = udd_cm06h | ({NB{ruo_q_cm06h[k]}} & (NB'(1) << bko_q_cm06h[k*BW +: BW]));
    end
    for (int r = 0; r < NC; r++) begin
      used_cm05h = used_cm05h | ({NB{pu_q_cm05h[r]}} & (NB'(1) << pb_q_cm05h[r*BW +: BW]));
      udd_cm06h   = udd_cm06h | ({NB{puo_q_cm06h[r]}} & (NB'(1) << pbo_q_cm06h[r*BW +: BW]));
    end
  end
  assign rv_cm06h  = rvo_q_cm06h;
  assign lsi_cm06h = lsi_q_cm06h;
  assign lq_cm06h  = lq_q_cm06h;
  assign la_cm06h  = la_q_cm06h;
  assign fm_cm06h  = fm_q_cm06h;
  assign fmb_cm06h = fmb_q_cm06h;
  assign fmc_cm06h = fmc_q_cm06h;
  assign l6_cm06h  = l6_q_cm06h;
  assign rh_cm06h  = rh_q_cm06h;
  assign qv_cm06h  = qvo_q_cm06h;
  // The request's copies (TI-948): copy j of every slot is a register of
  // its own, (* keep *), so synthesis merges none of the bit-equal flops
  // (one register's bit-equal bits fold into one flop).
  for (genvar j = 0; j < NK; j++) begin : g_cp
    (* keep *) logic [NS-1:0]    qvk_q_cm06h;
    (* keep *) logic [NS*SW-1:0] lsik_q_cm06h;
    always_ff @(posedge miu_core_clk) begin
      if (rv_en_cm05h)
        qvk_q_cm06h <= rst_r01h ? '0 : rv_d_cm05h | ts_cm05h;
    end
    always_ff @(posedge miu_core_clk) begin
      if (pay_en_cm05h)
        lsik_q_cm06h <= lsi_d_cm05h;
    end
    for (genvar k = 0; k < NS; k++) begin : g_k
      assign qvk_cm06h[k*NK + j]             = qvk_q_cm06h[k];
      assign lsik_cm06h[(k*NK + j)*SW +: SW] = lsik_q_cm06h[k*SW +: SW];
    end
  end
  assign it_cm06h  = it_q_cm06h;
  assign ud_cm06h  = udd_cm06h;
  assign pv_cm06h  = pv_q_cm06h;

  // A valid launches only with a memop in A1 (its payload's enable).
  `CCV_ASSERT(rv_pay, (rv_d_cm05h == '0) || pay_en_cm05h)
  // A pass is taken only after its candidate stood, and never on a slot
  // whose first pass launches (MI-52: miu_pass's own is the footprint's).
  `CCV_ASSERT(pass_pay, (tq_cm05h == '0) || c_q_cm05h)
  // A slot takes one register at most, and only one that stood.
  `CCV_ASSERT(pass_slot, (tq_cm05h & ~cq_q_cm05h) == '0 &&
                         (NC <= NS || $countones(tq_cm05h) == $countones(ts_cm05h)))
  // The gate's stale count (ccv_miu.feedback.json: ge1, ge2, miu_cred's
  // flops of the count after last-but-one cycle, read at A1): a bank this
  // module launched on last cycle (used: at most NS lookups, counted only
  // now) still had a launch's credit (ge1, LK) before that launch is
  // counted, as its gate (used ? ge2 : ge1, and miu_pass's ge2 with no
  // launch) left it, so no count goes below 0 (miu_cred's cred_bound, here
  // at the reader). A count read a cycle staler misses a cycle's launches
  // that used does not cover, and the bank launched on reads below LK.
  `CCV_ASSERT(cred_left, rst_r01h || (used_cm05h & ~ge1_cm05h) == '0)

endmodule
`undef CCV_CLK
`undef CCV_RST
