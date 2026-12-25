//===-- miu_a2.sv - MIU A2: the leaders' L0 lookup, PA, drop and no-hit ----===//
//
// Spec: CCV per-block architecture specs, MIU tab (MA's Phase 2, slice 1:
//       the stage table's H+1 row, the module partition's miu_a2 row, "The
//       drop", "Translation"), MA rev 199 (re:MI-31): the fixed leader and
//       an L0 of 6 entries per lookup slot at A2 (MA rev 206).
//
// A2 (H+1, tag 06) for each lookup slot k whose req valid launched (miu_lead's
// rv): the leader's VPN, its L0 lookup, the PA and pa_fold for the req
// payload, and the drop; per address slot, the no-hit.
//
// The leader's VPN. miu_lead flops the leader's (address slot, quarter)
// one-hot lq; lookup slot k can take only (0, k) (footprint 4), (s, 2) for
// s < k (a footprint-2 memop's second group) and (k, 0), so the AND-OR over
// miu_agu8's flopped sums S (lane 0 of each octet) reads those alone. By
// the form (miu_lead's fm): local, miu_form's C of the leader's address slot,
// C[47:16]; interleaved, {l6[6] ? R1 : R0, l6[5:0]}, all miu_lead's flops
// (l6 = {0, S[15:11]} + bl, R(ctx)'s VPN[31:6] for its carry 0 and 1);
// else S[47:16]. The page offset: local C[15:0] | lane << 2; interleaved
// {S[10:2], lane, S[1:0]} (O-83); else S[15:0]. The lane is the quarter's
// lane 0, 8q.
//
// The L0 (miu_tlb's flops, 6 entries per lookup slot): hit = any valid
// entry whose VPN matches; the PPN, the PFN's fold (pa_fold, MA-30) and the
// perms by an AND-OR on the match. Below 512 sets the tag reaches into the
// page offset, PA[15:7+log2 sets], and pa_fold XORs that field's fold in
// after the AND-OR (MA-33 (3)); at 512 sets the field is empty. A miss flops ms and the VPN for
// miu_tlb's refill from the 32-entry TLB in A3 (MA rev 199): the L0's
// refill loop, read here at A2 from flops miu_tlb writes later.
//
// The drop (MA-27), one OR, flopped: the leader lane inactive (the fixed
// leader, MA rev 199); an L0 miss; a faulting lane of the memop (F-ALIGN,
// and F-ADDR: S[49:48] not 0, O-75, or the run's windows, O-83; below); a
// bank's loser (dedupe and bank conflict, from A1's flopped
// lead_set_index: a lower lookup slot launching to the same bank; a
// duplicate line is such a bank's loser too); and the group check, ge:
// miu_grp, an inner helper here (MA rev 209), per address slot, each active
// lane on its group leader's line and the active groups' leaders on one
// page, routed to the lookup slots it leads by lq, meeting the rest only at
// this OR. F is read from lq: a leader at quarter 1 only for 4 pipes, at
// quarter 2 for 2 or 4 (miu_lead). The faults route the same way and meet
// ge only at this OR. A dropped
// lookup frees its id and refunds its credit (miu_ids, miu_cred) from this
// flop. The no-hit (MA-4, OA-408): per address slot, any of its memop's
// launched lookups dropped, flopped for ccv_miu_ooe_cmpl_hint at H+2.
//
// A pass (MI-52, MA rev 224): a lookup slot no first pass owns may carry
// a pass miu_lead took from miu_pass (pv, its flop). It needs no L0 lookup:
// its PA line and fold are the candidate's, entering the L0's AND-OR as a
// seventh way under pv (the six closed by it), so the payload takes no mux
// after the compare. It has no leader, group or faults; only its bank can
// drop it. Bank and line go to every first pass ahead of every pass,
// whatever the slots, then by slot order within each (MI-52 (2)), so a
// first pass never loses its contract to a pass. A dropped pass refunds its
// credit from the drop flop like a first pass; a re-ask's launch or drop
// goes to miu_ids by its id's quarter (xc, xd; MI-85), any other pass's
// drop to its requester (pd, its tag and entry a cycle on).
//
// Not yet here: the MQ entry's lines and lane map, and drop_held (an older
// store's overlap found at A2): they come with the MQ's A2 write. Nor a
// predicate transfer's faults (ld.pred, st.pred: lane d's b alone, l = 0),
// which come with its single address from miu_lead.
//
// Flops (tag 07): per lookup slot the PA (48), pa_fold, perms, drop, the
// L0 miss and its VPN, req_id (MA 704 (a): a re-ask's id or miu_ids's
// preselected one, by miu_lead's pr) and the DCU request's two copies of
// req_id, pa_fold and drop, each its own (* keep *) register; per address
// slot the no-hit. Clocked by this
// module's flop of the address slots' valids two cycles on (CG-5). Inputs
// are flops (arrival 0), lc_cm06h miu_agu8's (* keep *) copies of lanes 0's
// and 16's lines for miu_grp's far lanes (MA rev 209, fix (i)); every
// output straight from a flop.
`include "ccv_assert.svh"
`define CCV_CLK miu_core_clk
`define CCV_RST rst_r01h
module miu_a2 #(
  parameter  int NS = ccv_params_pkg::CCV_MIU_PIPES,          // address and lookup slots, 4
  parameter  int N0 = 6,                                      // L0 entries a slot (MA rev 206)
  parameter  int FW = ccv_prov_pkg::CCV_W_PA_FOLD,            // pa_fold, 4
  parameter  int PM = 1,                                      // perms (slice 2's PTE)
  parameter  int DS = ccv_prov_pkg::CCV_DCU_SETS,             // L1 sets, 512 (MA-33 (3))
  parameter  int NE = ccv_params_pkg::CCV_MIU_PIPES * ccv_prov_pkg::CCV_MEMOP_CREDITS, // MQ entries, 40
  parameter  int TW = 8,                                      // a pass's tag {record, L}
  parameter  int IW = ccv_prov_pkg::CCV_P_W_REQ_MIU_DCU,      // req_id, 8
  localparam int LW = 41,                                     // a PA line, PA[47:7]
  localparam int EW = $clog2(NE),
  localparam int SB = $clog2(NS),
  localparam int NQ = 4,                                      // lane quarters (octets)
  localparam int VW = 50,                                     // miu_agu8's exact sum
  localparam int SW = 9,                                      // lead_set_index
  localparam int BW = $clog2(ccv_params_pkg::CCV_DCU_BANKS),  // the bank: lsi's low bits
  // The tag's low PA bit, 7 + log2 sets: the page offset holds tag bits
  // PA[15:TL] below 512 sets, none at 512 (MA-33 (3)).
  localparam int TL = $clog2(ccv_prov_pkg::CCV_P_LINE_BYTES) + $clog2(DS)
) (
  input  logic                miu_core_clk,
  input  logic                rst_n,
  // miu_cap's valids a cycle on, per address slot (this module's enables).
  input  logic [NS-1:0]       v_cm04h,
  // ---- miu_lead's flops: per lookup slot ---------------------------------
  input  logic [NS-1:0]       rv_cm06h,      // the req valid launched
  input  logic [NS*SW-1:0]    lsi_cm06h,     // lead_set_index
  input  logic [NS*NS*NQ-1:0] lq_cm06h,      // the leader's (address slot, quarter)
  input  logic [NS-1:0]       la_cm06h,      // the leader lane active
  input  logic [NS*2-1:0]     fm_cm06h,      // {interleaved, local}
  input  logic [NS*2-1:0]     fmb_cm06h,     // miu_lead's copies: the VPN's low half
  input  logic [NS*2-1:0]     fmc_cm06h,     //   and the page offset
  input  logic [NS*7-1:0]     l6_cm06h,
  input  logic [NS*52-1:0]    rh_cm06h,      // R(ctx)'s VPN[31:6], carry 1 high
  // ---- miu_pass's candidates and miu_lead's take (MI-52, MA rev 224) -----
  input  logic [NS-1:0]       cv_cm04h,      // candidate k stands at H-1 (the lead)
  input  logic [NS-1:0]       pv_cm06h,      // slot k launched a pass (miu_lead's flop)
  input  logic [NS*LW-1:0]    ppa_cm06h,     // its PA line
  input  logic [NS*FW-1:0]    ppf_cm06h,     // its pa_fold
  input  logic [NS*TW-1:0]    ppt_cm06h,     // its tag
  input  logic [NS*EW-1:0]    ppe_cm06h,     // its MQ entry
  input  logic [NS-1:0]       ppr_cm06h,     // a re-ask (miu_lead's pr: only on a pass it took)
  input  logic [NS*IW-1:0]    ppi_cm06h,     //   its id (miu_lead's pi)
  // ---- miu_ids's preselected id, per lookup slot (MA 704 (a)) -------------
  input  logic [NS*IW-1:0]    pid_cm06h,
  // ---- miu_agu8's and miu_form's flops: per address slot -----------------
  input  logic [NS*NQ*VW-1:0] va_cm06h,      // each octet's lane 0 sum
  input  logic [NS*VW-1:0]    c_cm06h,       // the local form's C
  // ---- miu_agu8's flops: per address slot, miu_grp's lanes ----------------
  input  logic [NS*32*VW-1:0] lv_cm06h,      // every lane's sum (miu_agu8's flops)
  input  logic [NS*32-1:0]    am_cm06h,      // every lane's active bit
  input  logic [NS*2*41-1:0]  lc_cm06h,      // lanes 0's and 16's lines again (miu_agu8's keep copies)
  // ---- miu_agu8's flops: per address slot, the lanes' faults -------------
  input  logic [NS*32-1:0]    fal_cm06h,     // F-ALIGN, active lanes only
  input  logic [NS*NQ-1:0]    ilv_cm06h,     // interleaved (O-83), each octet's copy
  input  logic [NS*NQ-1:0]    ow_cm06h,      // an ordinary .global access, each octet's copy
  input  logic [NS*32-1:0]    we_cm06h,      // each lane's S[47:16+k] == W >> k
  // ---- miu_tlb's L0 flops: slot k's entry e at [k*N0 + e] -----------------
  input  logic [NS*N0-1:0]    l0v_cm11h,
  input  logic [NS*N0*32-1:0] l0vpn_cm11h,
  input  logic [NS*N0*32-1:0] l0ppn_cm11h,
  input  logic [NS*N0*FW-1:0] l0fold_cm11h,
  input  logic [NS*N0*PM-1:0] l0pm_cm11h,
  // ---- A2's flops ----------------------------------------------------------
  output logic [NS*48-1:0]    pa_cm07h,      // the req payload's PA
  output logic [NS*FW-1:0]    pf_cm07h,      // pa_fold
  output logic [NS*PM-1:0]    pm_cm07h,      // the page's perms
  output logic [NS-1:0]       dr_cm07h,      // drop
  output logic [NS-1:0]       ms_cm07h,      // L0 miss, to miu_tlb's refill
  output logic [NS*32-1:0]    vpn_cm07h,     // the leader's VPN, to miu_tlb
  output logic [NS-1:0]       nh_cm07h,      // per address slot: the no-hit
  // The req payload's req_id (MA 704 (a)): a re-ask's held id (miu_lead's
  // pi, by its pr), else miu_ids's preselected id, a 2:1 at the flop's D.
  output logic [NS*IW-1:0]    rq_cm07h,
  // The DCU request's copies (MA 704 (a)): per slot k, copy j = 1..2 of
  // req_id (req_id_k<j>) at [(k*2 + j-1)*IW +: IW], of pa_fold
  // (pa_fold_k<j>) at [(k*2 + j-1)*FW +: FW] and of drop (drop_k<j>) at
  // [k*2 + j-1], each from its own (* keep *) flop, equal to its field bit
  // for bit; k1 for DCU banks 0-3, k2 for banks 4-7.
  output logic [NS*2*IW-1:0]  rqk_cm07h,
  output logic [NS*2*FW-1:0]  pfk_cm07h,
  output logic [NS*2-1:0]     drk_cm07h,
  // A pass's fate (MI-52 (2), MI-85): quarter q's re-ask launched past A2
  // (xc) or was dropped (xd), by its id's quarter (miu_ids); slot k's other
  // pass dropped (pd, the requester's failure lead), its tag and entry a
  // cycle on.
  output logic [NS-1:0]       xc_cm07h,
  output logic [NS-1:0]       xd_cm07h,
  output logic [NS-1:0]       pd_cm07h,
  output logic [NS*TW-1:0]    pdt_cm08h,
  output logic [NS*EW-1:0]    pde_cm08h,
  // The dropped pass's entry still stands a cycle on (pdv names the slots
  // whose pde holds one): miu_mq's free past A2 (MA-54, MA rev 588) counts
  // it as a stage until miu_rec's fe takes the failure over.
  output logic [NS-1:0]       pdv_cm08h,
  // Each slot's pass's entry at A2's next cycle, read under pd: the stage
  // before pde (MA-54).
  output logic [NS*EW-1:0]    ppe_cm07h
);

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge miu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- The valids, two cycles on: a memop in A2 (CG-5) -------------------
  // Only any slot's valid is read, so one flop a stage: these and the
  // reset's are this module's only flops under no enable (CG-1's allowance).
  // And any pass candidate's, two cycles on: a pass may be in A2.
  logic v_q_cm05h, v_q_cm06h, c_q_cm05h, c_q_cm06h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      v_q_cm05h <= 1'b0;
      v_q_cm06h <= 1'b0;
      c_q_cm05h <= 1'b0;
      c_q_cm06h <= 1'b0;
    end else begin
      v_q_cm05h <= |v_cm04h;
      v_q_cm06h <= v_q_cm05h;
      c_q_cm05h <= |cv_cm04h;
      c_q_cm06h <= c_q_cm05h;
    end
  end

  // ---- The lanes' faults, per address slot (MA rev 206's drop list) -----
  // F-ALIGN (miu_agu8's, active lanes only); F-ADDR: an ordinary .global
  // lane's S[49:48] not 0 (O-75), or its S in the run's own windows, S >> (16
  // + k) == W >> k (O-83, IS's rev 171); an interleaved lane's b outside
  // [0, L), which is S >> (16 + k) != W >> k, W a multiple of 2^k. The
  // compare is miu_agu8's, beside its adders (we), each lane reading its own
  // octet's ilv and ow. A faulting memop drops every lookup it leads
  // (drop_fault), its completion the fault's (the MQ's; MIU tab, "The drop").
  logic [NS-1:0] ft_cm06h;
  always_comb
    for (int a = 0; a < NS; a++) begin
      ft_cm06h[a] = 1'b0;
      for (int l = 0; l < 32; l++) begin
        logic [VW-1:0] v;
        logic          hi, eq, iv, ov;
        v  = lv_cm06h[(a*32 + l)*VW +: VW];
        iv = ilv_cm06h[a*NQ + l/8];
        ov = ow_cm06h[a*NQ + l/8];
        hi = v[VW-1:48] != '0;
        eq = we_cm06h[a*32 + l];
        ft_cm06h[a] = ft_cm06h[a] | fal_cm06h[a*32 + l] |
                      (am_cm06h[a*32 + l] && (iv ? (hi || !eq) : (ov && (hi || eq))));
      end
    end

  // ---- The group and page check, one miu_grp per address slot -----------
  // Address slot a's footprint from the leaders' quarters: a leader at
  // quarter 1 only for 4 pipes, at quarter 2 for 2 or 4.
  logic [NS-1:0] ok_cm06h;
  logic [NS-1:0] ge_cm06h;
  logic [NS*2-1:0] fl_cm06h;
  always_comb
    for (int a = 0; a < NS; a++) begin
      fl_cm06h[a*2 +: 2] = '0;
      for (int k = 0; k < NS; k++) begin
        fl_cm06h[a*2 + 1] = fl_cm06h[a*2 + 1] | lq_cm06h[(k*NS + a)*NQ + 1];
        fl_cm06h[a*2]     = fl_cm06h[a*2]     | lq_cm06h[(k*NS + a)*NQ + 2];
      end
    end
  for (genvar a = 0; a < NS; a++) begin : g_grp
    miu_grp #(.NL(32), .VW(VW)) u_grp (
      .am(am_cm06h[a*32 +: 32]), .va(lv_cm06h[a*32*VW +: 32*VW]),
      .lc(lc_cm06h[a*2*41 +: 2*41]), .fl(fl_cm06h[a*2 +: 2]), .ok(ok_cm06h[a]));
  end
  logic [NS-1:0] fd_cm06h;   // the lookup's memop has a faulting lane
  always_comb
    for (int k = 0; k < NS; k++) begin
      ge_cm06h[k] = 1'b0;
      fd_cm06h[k] = 1'b0;
      for (int a = 0; a < NS; a++) begin
        ge_cm06h[k] = ge_cm06h[k] | (|lq_cm06h[(k*NS + a)*NQ +: NQ] && ok_cm06h[a]);
        fd_cm06h[k] = fd_cm06h[k] | (|lq_cm06h[(k*NS + a)*NQ +: NQ] && ft_cm06h[a]);
      end
    end

  // The fold of the page offset's tag bits, PA[15:TL] (MA-33 (3)): bit b
  // lands on fold bit (b - TL) mod FW, as ccv_common_wayfold folds a field
  // (sim/skel/wayfold.h's wayFoldLow). Empty at 512 sets, where the page's
  // fold from the L0 is the whole tag's and pa_fold takes no logic here.
  function automatic logic [FW-1:0] lofold(input logic [15:0] off);
    lofold = '0;
    if (ccv_prov_pkg::CCV_DCU_WAYPRED_BITS != 0)
      for (int b = TL; b < 16; b++) lofold[(b - TL) % FW] = lofold[(b - TL) % FW] ^ off[b];
  endfunction

  // Lookup slot k's possible leaders: (0, k), (s < k, 2), (k, 0).
  function automatic logic can(input int k, input int s, input int q);
    can = (s == 0 && q == k) || (s < k && q == 2) || (s == k && q == 0);
  endfunction

  // A pass on lookup slot k loses its bank to any first pass, or to a lower
  // slot's pass (read only where pv_cm06h[k]; a first pass's loser is bl,
  // below). The same bank is the same line's loser too (MA-27). A pass's
  // bank is its PA line's low bits (miu_lead's lead_set_index is a first
  // pass's alone).
  logic [NS-1:0] bk_cm06h;
  always_comb
    for (int k = 0; k < NS; k++) begin
      bk_cm06h[k] = 1'b0;
      for (int j = 0; j < NS; j++)
        if (j != k)
          bk_cm06h[k] = bk_cm06h[k] |
              (rv_cm06h[j] && lsi_cm06h[j*SW +: BW] == ppa_cm06h[k*LW +: BW]) |
              (pv_cm06h[j] && j < k && ppa_cm06h[j*LW +: BW] == ppa_cm06h[k*LW +: BW]);
    end

  logic [NS*48-1:0] pa_d_cm06h;
  logic [NS*FW-1:0] pf_d_cm06h;
  logic [NS*PM-1:0] pm_d_cm06h;
  logic [NS-1:0]    dr_d_cm06h, ms_d_cm06h;
  logic [NS*32-1:0] vpn_d_cm06h;
  logic [NS-1:0]    nh_d_cm06h;
  always_comb begin
    nh_d_cm06h = '0;
    for (int k = 0; k < NS; k++) begin
      logic [VW-1:0] s;
      logic [VW-1:0] c;
      logic [4:0]    ln;
      logic [NS-1:0] so;
      logic          il, lc, ib, lb, ic, lcc, hit, bl, dr;
      logic [31:0]   vpn, ppn;
      logic [15:0]   off;
      logic [FW-1:0] fo;
      logic [PM-1:0] pg;
      logic [6:0]    l6;
      logic [25:0]   r0, r1;
      s = '0; c = '0; ln = '0; so = '0;
      for (int a = 0; a < NS; a++)
        for (int q = 0; q < NQ; q++)
          if (can(k, a, q)) begin
            logic h;
            h  = lq_cm06h[(k*NS + a)*NQ + q];
            s  = s | ({VW{h}} & va_cm06h[(a*NQ + q)*VW +: VW]);
            c  = c | ({VW{h}} & c_cm06h[a*VW +: VW]);
            ln = ln | ({5{h}} & 5'(q * 8));
            so[a] = so[a] | h;
          end
      {il, lc} = fm_cm06h[k*2 +: 2];
      {ib, lb} = fmb_cm06h[k*2 +: 2];
      {ic, lcc} = fmc_cm06h[k*2 +: 2];
      l6 = l6_cm06h[k*7 +: 7];
      {r1, r0} = rh_cm06h[k*52 +: 52];
      vpn[31:16] = lc ? c[47:32] : il ? (l6[6] ? r1[25:10] : r0[25:10]) : s[47:32];
      vpn[15:0]  = lb ? c[31:16] : ib ? {l6[6] ? r1[9:0] : r0[9:0], l6[5:0]} : s[31:16];
      // A slot holds a first pass or a pass, never both (pv_pay). A pass's
      // page offset is picked here, off the compare; its PPN and fold enter
      // the L0's AND-OR as a seventh way, the L0's data ways closed under it
      // (hit, a first pass's, stays as it was: it feeds the no-hit, A2's
      // deepest path, 25.0); its fold takes the place
      // of lofold of the page offset, the shallow side of the fold's XOR. Its
      // drop is picked at the flop's D: dr feeds the no-hit, which stays a
      // first pass's.
      off = lcc ? (c[15:0] | 16'({ln, 2'b00})) : ic ? {s[10:2], ln, s[1:0]} : s[15:0];
      hit = 1'b0; pg = '0;
      ppn = {32{pv_cm06h[k]}} & ppa_cm06h[k*LW + 9 +: 32];
      fo  = '0;
      for (int e = 0; e < N0; e++) begin
        logic m, mg;
        m   = l0v_cm11h[k*N0 + e] && l0vpn_cm11h[(k*N0 + e)*32 +: 32] == vpn;
        mg  = m && !pv_cm06h[k];
        hit = hit | m;
        ppn = ppn | ({32{mg}} & l0ppn_cm11h[(k*N0 + e)*32 +: 32]);
        fo  = fo | ({FW{mg}} & l0fold_cm11h[(k*N0 + e)*FW +: FW]);
        pg  = pg | ({PM{mg}} & l0pm_cm11h[(k*N0 + e)*PM +: PM]);
      end
      // A first pass loses its bank to a lower slot's first pass alone.
      bl = 1'b0;
      for (int j = 0; j < k; j++)
        bl = bl | (rv_cm06h[j] && lsi_cm06h[j*SW +: BW] == lsi_cm06h[k*SW +: BW]);
      pa_d_cm06h[k*48 +: 48]  = {ppn, pv_cm06h[k] ? {ppa_cm06h[k*LW +: 9], 7'b0} : off};
      pf_d_cm06h[k*FW +: FW]  = fo ^ (pv_cm06h[k] ? ppf_cm06h[k*FW +: FW] : lofold(off));
      pm_d_cm06h[k*PM +: PM]  = pg;
      ms_d_cm06h[k]           = rv_cm06h[k] && la_cm06h[k] && !hit;
      vpn_d_cm06h[k*32 +: 32] = vpn;
      // A pass has no leader and no lookup: only its bank can drop it
      // (MI-52 (2): every first pass ranks ahead of every pass, then slot
      // order among the passes; bk_cm06h).
      dr = !la_cm06h[k] || !hit || fd_cm06h[k] || bl || !ge_cm06h[k];
      dr_d_cm06h[k]           = pv_cm06h[k] ? bk_cm06h[k] : dr;
      nh_d_cm06h              = nh_d_cm06h | ({NS{rv_cm06h[k] && dr}} & so);
    end
  end

  // ---- Flops: H+2 ----------------------------------------------------------
  // The payload under an address slot's memop in A2; the miss and the
  // no-hit also the cycle after, to clear them (CG-5: this module's flops).
  logic [NS*48-1:0] pa_q_cm07h;
  (* keep *) logic [NS*FW-1:0] pf_q_cm07h;   // kept: never merged with its copies (pfk)
  logic [NS*PM-1:0] pm_q_cm07h;
  (* keep *) logic [NS-1:0]    dr_q_cm07h;   // kept: never merged with its copies (drk)
  logic [NS-1:0]    ms_q_cm07h, nh_q_cm07h;
  logic [NS*32-1:0] vpn_q_cm07h;
  logic pay_en_cm06h;
  assign pay_en_cm06h = v_q_cm06h;
  logic ms_en_cm06h;
  assign ms_en_cm06h = pay_en_cm06h || (|ms_q_cm07h) || (|nh_q_cm07h) || rst_r01h;
  // The lookup payload loads for a memop in A2 or a pass that may be there.
  logic lk_en_cm06h;
  assign lk_en_cm06h = v_q_cm06h || c_q_cm06h;
  always_ff @(posedge miu_core_clk) begin
    if (lk_en_cm06h) begin
      pa_q_cm07h  <= pa_d_cm06h;
      pf_q_cm07h  <= pf_d_cm06h;
      pm_q_cm07h  <= pm_d_cm06h;
      dr_q_cm07h  <= dr_d_cm06h;
      vpn_q_cm07h <= vpn_d_cm06h;
    end
  end
  always_ff @(posedge miu_core_clk) begin
    if (ms_en_cm06h) begin
      ms_q_cm07h <= (rst_r01h || !pay_en_cm06h) ? '0 : ms_d_cm06h;
      nh_q_cm07h <= (rst_r01h || !pay_en_cm06h) ? '0 : nh_d_cm06h;
    end
  end
  assign pa_cm07h  = pa_q_cm07h;
  assign pf_cm07h  = pf_q_cm07h;
  assign pm_cm07h  = pm_q_cm07h;
  assign dr_cm07h  = dr_q_cm07h;
  assign ms_cm07h  = ms_q_cm07h;
  assign vpn_cm07h = vpn_q_cm07h;
  assign nh_cm07h  = nh_q_cm07h;

  // ---- req_id and the DCU request's copies (MA 704 (a)) -------------------
  // A re-ask keeps its id (miu_lead's pr and pi: set only on a pass it took
  // that is a re-ask); a first pass and any other pass take slot k's
  // preselected id (miu_ids). The 2:1 sits at the flop's D, on the id's
  // path alone, as an AND-OR: so written, check-ngd's mapping keeps the
  // drop's and ppa's paths at their depth before it (MA 704 (a)).
  logic [NS*IW-1:0] rq_d_cm06h;
  always_comb
    for (int k = 0; k < NS; k++)
      rq_d_cm06h[k*IW +: IW] = ({IW{ppr_cm06h[k]}} & ppi_cm06h[k*IW +: IW]) |
                               ({IW{!ppr_cm06h[k]}} & pid_cm06h[k*IW +: IW]);
  (* keep *) logic [NS*IW-1:0] rq_q_cm07h;
  always_ff @(posedge miu_core_clk) begin
    if (lk_en_cm06h) rq_q_cm07h <= rq_d_cm06h;
  end
  assign rq_cm07h = rq_q_cm07h;
  // Copy j of every slot is a register of its own, (* keep *), so synthesis
  // merges none of the bit-equal flops (one register's bit-equal bits fold
  // into one flop); each under its field's enable.
  for (genvar j = 0; j < 2; j++) begin : g_cp
    (* keep *) logic [NS*IW-1:0] rqk_q_cm07h;
    (* keep *) logic [NS*FW-1:0] pfk_q_cm07h;
    (* keep *) logic [NS-1:0]    drk_q_cm07h;
    always_ff @(posedge miu_core_clk) begin
      if (lk_en_cm06h) begin
        rqk_q_cm07h <= rq_d_cm06h;
        pfk_q_cm07h <= pf_d_cm06h;
        drk_q_cm07h <= dr_d_cm06h;
      end
    end
    for (genvar k = 0; k < NS; k++) begin : g_k
      assign rqk_cm07h[(k*2 + j)*IW +: IW] = rqk_q_cm07h[k*IW +: IW];
      assign pfk_cm07h[(k*2 + j)*FW +: FW] = pfk_q_cm07h[k*FW +: FW];
      assign drk_cm07h[k*2 + j]            = drk_q_cm07h[k];
    end
  end

  // ---- A pass's fate -------------------------------------------------------
  // Its loss is the bank's alone; a re-ask reports to its id's quarter, any
  // other pass to its requester (the tag and entry a cycle on, under the
  // lead).
  logic [NS-1:0] xc_d_cm06h, xd_d_cm06h, pd_d_cm06h;
  always_comb begin
    xc_d_cm06h = '0;
    xd_d_cm06h = '0;
    for (int k = 0; k < NS; k++) begin
      logic r;
      r = pv_cm06h[k] && ppr_cm06h[k];
      for (int q = 0; q < NS; q++)
        if (ppi_cm06h[k*IW +: SB] == SB'(q)) begin
          xc_d_cm06h[q] = xc_d_cm06h[q] | (r && !bk_cm06h[k]);
          xd_d_cm06h[q] = xd_d_cm06h[q] | (r && bk_cm06h[k]);
        end
      pd_d_cm06h[k] = pv_cm06h[k] && !ppr_cm06h[k] && bk_cm06h[k];
    end
  end
  // The fates load as levels beside the lookup payload (lk_en), and leave
  // as pulses under lk_q, lk_en a cycle on: a pass is rare beside the
  // candidates that stand, so a gate of their own changes too seldom (CG-3).
  logic [NS-1:0]    xc_q_cm07h, xd_q_cm07h, pd_q_cm07h;
  logic             lk_q_cm07h;
  logic [NS*TW-1:0] pdt_q_cm08h;
  logic [NS*EW-1:0] pde_q_cm08h;
  logic [NS-1:0]    pdv_q_cm08h;
  logic [NS*TW-1:0] ppt_q_cm07h;
  logic [NS*EW-1:0] ppe_q_cm07h;
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) lk_q_cm07h <= 1'b0;
    else          lk_q_cm07h <= lk_en_cm06h;
  end
  always_ff @(posedge miu_core_clk) begin
    if (lk_en_cm06h) begin
      xc_q_cm07h <= xc_d_cm06h;
      xd_q_cm07h <= xd_d_cm06h;
      pd_q_cm07h <= pd_d_cm06h;
    end
  end
  logic [NS-1:0] pdi_cm07h;
  assign pdi_cm07h = pd_q_cm07h & {NS{lk_q_cm07h}};
  // The tag and entry: held from the pass into A2's next cycle, read under
  // pd's lead.
  logic pp_en_cm06h;
  assign pp_en_cm06h = c_q_cm06h;
  always_ff @(posedge miu_core_clk) begin
    if (pp_en_cm06h) begin
      ppt_q_cm07h <= ppt_cm06h;
      ppe_q_cm07h <= ppe_cm06h;
    end
  end
  // One gate for the tag, the entry and their valid (MA rev 588): opened by a
  // drop and by the valid it set, which it clears.
  logic pd_en_cm07h;
  assign pd_en_cm07h = (|(pdi_cm07h | pdv_q_cm08h)) || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (pd_en_cm07h) begin
      pdt_q_cm08h <= ppt_q_cm07h;
      pde_q_cm08h <= ppe_q_cm07h;
      pdv_q_cm08h <= pd_q_cm07h & {NS{lk_q_cm07h && !rst_r01h}};
    end
  end
  assign xc_cm07h  = xc_q_cm07h & {NS{lk_q_cm07h}};
  assign xd_cm07h  = xd_q_cm07h & {NS{lk_q_cm07h}};
  assign pd_cm07h  = pdi_cm07h;
  assign pdt_cm08h = pdt_q_cm08h;
  assign pde_cm08h = pde_q_cm08h;
  assign pdv_cm08h = pdv_q_cm08h;
  assign ppe_cm07h = ppe_q_cm07h;

  // A lookup launches only with a memop in A2.
  `CCV_ASSERT(rv_pay, (rv_cm06h == '0) || pay_en_cm06h)
  // A pass only where its candidate stood, never with a first pass.
  `CCV_ASSERT(pv_pay, ((pv_cm06h == '0) || c_q_cm06h) && ((pv_cm06h & rv_cm06h) == '0))

endmodule
`undef CCV_CLK
`undef CCV_RST
