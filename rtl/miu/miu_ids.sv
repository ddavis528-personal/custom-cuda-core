//===-- miu_ids.sv - MIU DCU req_ids: free list, preselected ids, entries -===//
//
// Spec: docs/design-snapshots/miu-spec.md (live: CCV per-block architecture
//       specs, MIU tab, "MA's Phase 2", slice 1: the stage table's A2 row,
//       the module partition's miu_ids row; "Entries, credits and req_ids",
//       MA-6: 64 ids toward DCU).
//
// A lookup holds its req_id from launch (the payload at A2's flops, H+2) to
// the response MIU holds (R1). A dropped lookup (MA-27) gives its id back:
// miu_a2's drop flop names it a cycle after the take, and the id is free
// two cycles after that. The NI ids (CCV_MIU_DCU_IDS, 160 under MA-34's
// option B, in the 8-bit req_id) split into NS quarters of NI/NS (40), and
// lookup slot k takes only from quarter k, so the four takes of a cycle
// never meet and each quarter's pick is its own: a priority over 40 bits,
// never a serial search for four free ids among 160. Quarter k holds the
// ids q*NS + k, q below NI/NS: interleaved, so an id is its quarter's index
// and its slot side by side, {q, k} (NS a power of two), with no adder; the
// preselected id goes out straight from its flops, and no quarter need be a
// power of two (160/4 = 40; TI-590). Ids at or above NI are never taken,
// read or released (rd_rng). A slot whose quarter is empty holds its lookup, as the
// model's IdPool does when the pool is (MI-27 notes the narrower rule).
//
// Each quarter keeps its next id preselected in a flop (pid, valid pv), from
// the free vector a cycle ahead. In A2 slot k takes it (tk[k], miu_lead's
// launch flop: miu_a2 reads pid into the req payload). The next pick is computed before the
// take arrives: the lowest free id of the quarter other than the preselected
// one, so the take only drives a 2:1 at the flop (take, or no id held: the
// new pick; else keep). An id released this cycle is free from the next.
//
// The id-to-entry table: at the take, row id gets the lookup's MQ entry
// (te[k]) and, for slice 2, whether the lookup is a record's pass (tp[k])
// with its tag {record, L} (tt[k], miu_pass's candidate tag; MA rev 242,
// the slice's "At the grant"). A first pass writes tp 0 and its slot's
// leader in L's field: its record, if a missed line takes one at R1, is
// found from its entry. A pass also writes its lanes (tm[k], the lanes its
// line answers, from miu_rec's compares at the pick; MA rev 308 on MI-80),
// which a response that reads its id steers by, and its line (tl[k], VA[47:7];
// MA rev 312 on MI-83): a load's MQ entry frees once its last pass is past
// A2, so a pass that fails after that (no ccv_miu_rcu_data credit, an RA-28
// (a) yield) is asked again as {line, lanes} from its id, with no search.
// At R2 a response's req_id
// (qid, miu_rcap's capture) reads its row into flops (qe, qp, qt, qm, ql), and
// this module holds the id. A
// cycle on, rl frees
// the held id, unless the response was a recovered UE's first answer, whose
// id stays live for the second (AR 370; the releaser decides, once the
// syndrome's flag is flopped). So no release carries an id: it names a read.
//
// Re-asks (MI-85, MA rev 314): a pass that fails after DCU answered (no
// ccv_miu_rcu_data credit, an RA-28 (a) yield) keeps its req_id and is
// asked again from its row, never from miu_rec: its MQ entry may have
// freed. The releaser names such a read on rk in place of rl, and the id
// becomes pending: a bit an id (pn, NI flops), so the store cannot
// overflow by construction (an id is pending at most once, and only while
// held). Each quarter offers one pending id at a time (xv, xi, with the
// row's line and tag read into flops) to miu_pass's ri class, which
// launches it on lookup slot k with the held id, taking none at A2. Picked
// (xg), it is in flight (xf) until A2 launches it (xc: the bit clears, and
// the response reads the row as any pass's) or it fails first (xd at A2,
// xm at the TLB: offered again). The pick is round robin within the
// quarter, the lowest pending id above the one last launched (an offer is
// shown, with its row read, a cycle after its pick), so each
// pending id launches within QN of its quarter's launches; a quarter's
// offer that waits 256 cycles fails x_prog (RA-28 (a)'s bound), so no
// pending id waits more than QN x 256. A pending id is never released,
// read or pending twice (rl_pend, rk_live): none is lost.
//
// Stage tags: A2 is 06. The free vector, the preselected ids, the table,
// the held drops and this module's own leads are its state, one stage, 06,
// as a queue's entries are (CCV-L23's own-stage state); the drops (A2's flop
// a cycle on) and the releases arrive at 06 too, numbered back from their
// effect, as miu_cred's refunds are. A read is numbered back from the free
// vector its release changes: the read 05, its flops (the entry out, the id
// held) 06.
//
// Clock gating (CG-5): the takes, drops, releases and reads are inputs, so
// no enable sees them. This module flops its own leads: a lookup in A1
// (lv, a take may follow), a take (a drop may follow) and a response
// captured (rs: reads follow, then releases); every gate opens on those.
//
// Inputs are other MIU modules' flops: qid from miu_rcap's at arrival 0
// (miu_ids.ngd.json, MI-28), the rest at the default, and
// every output comes straight from a flop (MIU tab, Port NGD budgets).
//
// The reference is the MIU model's IdPool (sim/skel/stub.h) and its uses in
// sim/miu/miu_block.cpp; test/miu/ids_tb.cpp holds this module to a value
// model of the scheme above.
//===----------------------------------------------------------------------===//
`include "ccv_assert.svh"
`define CCV_CLK miu_core_clk
`define CCV_RST rst_r01h
module miu_ids #(
  parameter  int NS = ccv_params_pkg::CCV_MIU_PIPES,                 // lookup slots, 4
  parameter  int IW = ccv_prov_pkg::CCV_P_W_REQ_MIU_DCU,           // req_id, 8
  parameter  int NE = ccv_params_pkg::CCV_MIU_PIPES * ccv_prov_pkg::CCV_MEMOP_CREDITS,   // MQ entries, 40
  parameter  int NR = ccv_params_pkg::CCV_MIU_PIPES,                 // releases and reads a cycle, 4
  parameter  int NI = ccv_params_pkg::CCV_MIU_DCU_IDS,               // ids, 160
  parameter  int TW = 8,                                             // a pass's tag {record, L} (slice 2)
  parameter  int ML = ccv_params_pkg::CCV_WARP_LANES,                    // a pass's lane mask (MI-80), 32
  parameter  int AW = 41,                                            // a pass's line, VA[47:7] (MA rev 312)
  localparam int QN = NI / NS,                                       // ids a quarter, 40
  localparam int QW = $clog2(QN),
  localparam int NSW = $clog2(NS),
  localparam int EW = $clog2(NE),
  localparam int RW = EW + 1 + TW + ML + AW                          // a row: {line, mask, tag, pass, entry}
) (
  input  logic             miu_core_clk,
  input  logic             rst_n,
  // H-1: slot k's lookup reaches A1 next cycle, and may take its id in A2
  // the cycle after: miu_pair's footprint flop own_q (MA 710), flopped
  // here into this module's own A1 lead lv_a_q.
  input  logic [NS-1:0]    lv_cm04h,
  // A2: slot k's lookup launches (miu_lead's flops) and takes its
  // preselected id, for MQ entry te[k].
  input  logic [NS-1:0]    tk_cm06h,
  input  logic [NS*EW-1:0] te_cm06h,
  // ...whether it is a record's pass, and its tag {record, L} (slice 2).
  input  logic [NS-1:0]    tp_cm06h,
  input  logic [NS*TW-1:0] tt_cm06h,
  // ...and a pass's lanes, the ones its line answers (miu_rec's compares at
  // the pick; MA rev 308 on MI-80): an id-read response steers by them.
  input  logic [NS*ML-1:0] tm_cm06h,
  // ...and its line (MA rev 312 on MI-83): a pass that fails after its
  // MQ entry frees (no ccv_miu_rcu_data credit, an RA-28 (a) yield) is
  // asked again as {line, lanes} from its id.
  input  logic [NS*AW-1:0] tl_cm06h,
  // A2's drop (miu_a2's flops, a cycle on): slot k's lookup was dropped;
  // if it took an id last cycle (a re-ask takes none: MI-85), the id is
  // free two cycles on.
  input  logic [NS-1:0]    dp_cm06h,
  // A2: slot k's preselected id and whether it holds one.
  output logic [NS*IW-1:0] pid_cm06h,
  output logic [NS-1:0]    pv_cm06h,
  // A response is captured: its reads come next cycle.
  input  logic             rs_cm04h,
  // Reads: rsp slot j's req_id qid[j] (miu_rcap's capture) reads its entry,
  // flopped; the id is held here too, for the release.
  input  logic [NR-1:0]    qv_cm05h,
  input  logic [NR*IW-1:0] qid_cm05h,
  output logic [NR*EW-1:0] qe_cm06h,
  output logic [NR-1:0]    qp_cm06h,      // ...whether it is a record's pass
  output logic [NR*TW-1:0] qt_cm06h,      // ...and its tag {record, L}
  output logic [NR*ML-1:0] qm_cm06h,      // ...and its lanes
  output logic [NR*AW-1:0] ql_cm06h,      // ...and its line
  // Releases, a cycle after the read: rl[j] frees the id read last cycle on
  // read port j, free from the next cycle.
  input  logic [NR-1:0]    rl_cm06h,
  // ---- Re-asks (MI-85, MA rev 314) ----------------------------------------
  // The releaser keeps read j's id for a re-ask in place of its release
  // (a pass dropped after DCU answered: no ccv_miu_rcu_data credit, an
  // RA-28 (a) yield): the id stays held, pending.
  input  logic [NR-1:0]    rk_cm06h,
  // Quarter k's re-ask, offered to miu_pass's ri class on slot k: its id
  // (held, so A2 takes none) and its row's line and tag.
  output logic [NS-1:0]    xv_cm06h,
  output logic [NS*IW-1:0] xi_cm06h,
  output logic [NS*AW-1:0] xl_cm06h,
  output logic [NS*TW-1:0] xt_cm06h,
  output logic [NS*EW-1:0] xe_cm06h,      //   and its MQ entry (miu_pass: the memop's footprint, MA rev 497)
  input  logic [NS-1:0]    xg_cm06h,      // miu_pass picked it: in flight
  input  logic [NS-1:0]    xc_cm06h,      // it launched past A2 (miu_a2): no longer pending
  input  logic [NS-1:0]    xd_cm06h,      // A2 dropped it (miu_a2): offered again
  input  logic [NS-1:0]    xm_cm06h       // it missed the TLB (miu_pass): offered again
);

  if (NS != (1 << NSW) || NI % NS != 0 || QN < 2 || NI > (1 << IW)) begin : g_chk
    $error("miu_ids: %0d ids do not split into %0d (a power of two) quarters of 2 or more within %0d bits", NI, NS, IW);
  end

  // rst_n flopped before any use (RST-1), inverted after the flop.
  logic rst_cr01h_n;
  always_ff @(posedge miu_core_clk) begin
    rst_cr01h_n <= rst_n;
  end
  logic rst_r01h;
  assign rst_r01h = !rst_cr01h_n;

  // ---- This module's own record of what may change (CG-5) ----------------
  // lv_q[k]: slot k had a lookup in A1 last cycle, so it may take now; rs_q:
  // a response was captured last cycle, so ids are read now; rd_q: ids were
  // read last cycle, so they may be released now.
  // Every enable below comes from these flops, never from the take or the
  // release on the wire, which only select data.
  logic [NS-1:0] lv_a_q_cm05h;         // slot k holds a lookup in A1 (MA 710)
  logic [NS-1:0] lv_q_cm06h;
  logic          rs_q_cm05h;
  logic          rd_q_cm06h;
  logic          ch_q_cm06h;           // a release or a drop freed an id last cycle
  logic [NS-1:0] tl_q_cm06h;           // slot k took an id last cycle (its drop gives it back)
  logic [NS-1:0] dqv_q_cm06h;          // a drop held a cycle (below)
  always_ff @(posedge miu_core_clk) begin
    if (rst_r01h) begin
      lv_a_q_cm05h <= '0;
      lv_q_cm06h <= '0;
      rs_q_cm05h <= 1'b0;
      rd_q_cm06h <= 1'b0;
      ch_q_cm06h <= 1'b1;
      tl_q_cm06h <= '0;
    end else begin
      lv_a_q_cm05h <= lv_cm04h;
      lv_q_cm06h <= lv_a_q_cm05h;
      rs_q_cm05h <= rs_cm04h;
      rd_q_cm06h <= rs_q_cm05h;
      ch_q_cm06h <= (|rl_cm06h) || (|dqv_q_cm06h);
      tl_q_cm06h <= tk_cm06h;
    end
  end

  // ---- The free vector -----------------------------------------------------
  logic [NI-1:0] fr_q_cm06h;           // 1: free
  // The preselected id within its quarter and its valid: one copy for the
  // outputs, one for the picks and the table's enables (NGD-7).
  (* keep *) logic [NS-1:0]    pv_q_cm06h, pvo_q_cm06h;
  (* keep *) logic [NS*QW-1:0] pq_q_cm06h, pqo_q_cm06h;

  // The ids read last cycle (written with the entries read, below).
  logic [NR*IW-1:0] qi_q_cm06h;

  // The releases, decoded.
  logic [NI-1:0] rl_oh_cm06h;
  always_comb begin
    rl_oh_cm06h = '0;
    for (int j = 0; j < NR; j++)
      if (rl_cm06h[j] && qi_q_cm06h[j*IW +: IW] < IW'(NI)) rl_oh_cm06h[qi_q_cm06h[j*IW +: IW]] = 1'b1;
  end

  // The id each slot took last cycle, for a drop to give back.
  logic [NS*QW-1:0] tid_q_cm06h;
  logic tid_en_cm06h;
  assign tid_en_cm06h = |lv_q_cm06h;
  always_ff @(posedge miu_core_clk) begin
    if (tid_en_cm06h) tid_q_cm06h <= pq_q_cm06h;
  end
  // A drop, held a cycle with the id it gives back (each slot's valid and
  // id), so the free vector opens only when an id is freed: the gate opens
  // after a take, when a drop may arrive, or while one is held.
  logic [NS*QW-1:0] dqi_q_cm06h;
  logic dq_en_cm06h;
  assign dq_en_cm06h = (|tl_q_cm06h) || (|dqv_q_cm06h) || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (dq_en_cm06h) begin
      if (rst_r01h) dqv_q_cm06h <= '0;
      else          dqv_q_cm06h <= dp_cm06h & tl_q_cm06h;
      dqi_q_cm06h <= tid_q_cm06h;
    end
  end
  logic [NI-1:0] dp_oh_cm06h;
  always_comb begin
    dp_oh_cm06h = '0;
    for (int k = 0; k < NS; k++)
      if (dqv_q_cm06h[k]) dp_oh_cm06h[(IW'(dqi_q_cm06h[k*QW +: QW]) << NSW) | IW'(k)] = 1'b1;
  end

  // Per quarter: the next pick, the lowest free id but the preselected one;
  // the takes, decoded; the preselect's next value.
  // The picks and the preselected ids decoded come from flops alone; kept,
  // so the take (an input) meets them only at the last mux and AND.
  (* keep *) logic [NS*QW-1:0] nq_cm06h;
  (* keep *) logic [NS-1:0]    nv_cm06h;
  (* keep *) logic [NI-1:0]    ps_oh_cm06h;  // the preselected ids, one-hot
  logic [NS*QW-1:0] pq_d_cm06h;
  logic [NS-1:0]    pv_d_cm06h;
  always_comb begin
    ps_oh_cm06h = '0;
    for (int k = 0; k < NS; k++)
      if (pv_q_cm06h[k]) ps_oh_cm06h[(IW'(pq_q_cm06h[k*QW +: QW]) << NSW) | IW'(k)] = 1'b1;
  end
  logic [NI-1:0]    tk_oh_cm06h;
  (* keep *) logic [NS-1:0]    hv_cm06h;
  (* keep *) logic [NS*QW-1:0] hq_cm06h;
  always_comb
    for (int i = 0; i < NI; i++) tk_oh_cm06h[i] = ps_oh_cm06h[i] && tk_cm06h[i % NS];
  always_comb begin
    for (int k = 0; k < NS; k++) begin
      logic [QN-1:0] f;
      for (int i = 0; i < QN; i++) f[i] = fr_q_cm06h[i*NS + k];
      if (pv_q_cm06h[k]) f[pq_q_cm06h[k*QW +: QW]] = 1'b0;
      // The lowest free: each bit with none free below it (a prefix OR, a
      // tree a bit), one-hot, its index an OR over the bits that set each
      // index bit: log depth over the 40, never a chain of 40 muxes.
      begin
        logic [QN-1:0] pf, oh, m;
        pf = f;                                    // pf[i]: some free at or below i
        for (int d = 1; d < QN; d = d * 2)
          pf = pf | (pf << d);
        oh = f & ~(pf << 1);
        nv_cm06h[k] = |f;
        for (int b = 0; b < QW; b++) begin
          for (int i = 0; i < QN; i++) m[i] = (i >> b) & 1;
          nq_cm06h[k*QW + b] = |(oh & m);
        end
      end
      // The hold, from flops alone (the id held, else the next), then the
      // take (an input) as the last select.
      hv_cm06h[k]          = pv_q_cm06h[k] || nv_cm06h[k];
      hq_cm06h[k*QW +: QW] = pv_q_cm06h[k] ? pq_q_cm06h[k*QW +: QW] : nq_cm06h[k*QW +: QW];
      if (tk_cm06h[k]) begin
        pv_d_cm06h[k]          = nv_cm06h[k];
        pq_d_cm06h[k*QW +: QW] = nq_cm06h[k*QW +: QW];
      end else begin
        pv_d_cm06h[k]          = hv_cm06h[k];
        pq_d_cm06h[k*QW +: QW] = hq_cm06h[k*QW +: QW];
      end
    end
  end

  // The free vector changes on a take or a release; the picks on a take, or
  // while a quarter holds no id and a release may have refilled it.
  logic fr_en_cm06h;
  assign fr_en_cm06h = (|(lv_q_cm06h & pv_q_cm06h)) || rd_q_cm06h || (|dqv_q_cm06h) || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (fr_en_cm06h) begin
      if (rst_r01h) fr_q_cm06h <= '1;
      else          fr_q_cm06h <= (fr_q_cm06h & ~tk_oh_cm06h) | rl_oh_cm06h | dp_oh_cm06h;
    end
  end
  logic pk_en_cm06h;
  assign pk_en_cm06h = (|(lv_q_cm06h & pv_q_cm06h)) || (ch_q_cm06h && !(&pv_q_cm06h)) || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (pk_en_cm06h) begin
      if (rst_r01h) begin
        pv_q_cm06h  <= '0;
        pvo_q_cm06h <= '0;
        pq_q_cm06h  <= '0;
        pqo_q_cm06h <= '0;
      end else begin
        pv_q_cm06h  <= pv_d_cm06h;
        pvo_q_cm06h <= pv_d_cm06h;
        pq_q_cm06h  <= pq_d_cm06h;
        pqo_q_cm06h <= pq_d_cm06h;
      end
    end
  end
  always_comb
    for (int k = 0; k < NS; k++)
      pid_cm06h[k*IW +: IW] = (IW'(pqo_q_cm06h[k*QW +: QW]) << NSW) | IW'(k);
  assign pv_cm06h = pvo_q_cm06h;

  // ---- The id-to-entry table ---------------------------------------------
  // Row q of quarter k is id q*NS + k's, RW bits: {line, mask, tag, pass, entry}.
  // One clock gate a quarter (40 rows, 3,520 flops at RW 88), open when the quarter had
  // a lookup in A1 and holds a preselected id. Its preselected row is
  // written with the lookup's entry whether or not the lookup takes the id:
  // that row's id is free, so its row is read only after a take, which
  // writes it. The row is chosen by the preselect, this module's own flop,
  // and the other rows hold as AND-OR on D, keeping the quarter's one
  // enable (rtl-coding-style.md, "A field held inside a group"); the take
  // touches the free vector only.
  logic [NI*RW-1:0] tb_q_cm06h;       // a row an id: quarter k's are q*NS + k
  for (genvar k = 0; k < NS; k = k + 1) begin : g_tq
    logic tb_en_cm06h;
    assign tb_en_cm06h = lv_q_cm06h[k] && pv_q_cm06h[k];
    logic [RW-1:0] tw_cm06h;
    assign tw_cm06h = {tl_cm06h[k*AW +: AW], tm_cm06h[k*ML +: ML], tt_cm06h[k*TW +: TW], tp_cm06h[k],
                              te_cm06h[k*EW +: EW]};
    logic [QN*RW-1:0] tb_d_cm06h;
    always_comb
      for (int r = 0; r < QN; r++) begin
        logic w;
        w = pq_q_cm06h[k*QW +: QW] == QW'(r);
        tb_d_cm06h[r*RW +: RW] = ({RW{w}} & tw_cm06h) |
                                 ({RW{!w}} & tb_q_cm06h[(r*NS + k)*RW +: RW]);
      end
    always_ff @(posedge miu_core_clk) begin
      if (tb_en_cm06h)
        for (int r = 0; r < QN; r++) tb_q_cm06h[(r*NS + k)*RW +: RW] <= tb_d_cm06h[r*RW +: RW];
    end
  end
  // Read by id: the req_id decoded against each row, the rows AND-ORed (an
  // id past NI matches no row and reads zero).
  logic [NR*RW-1:0] qe_d_cm05h;
  always_comb
    for (int j = 0; j < NR; j++) begin
      logic [RW-1:0] e;
      e = '0;
      for (int i = 0; i < NI; i++)
        if (qid_cm05h[j*IW +: IW] == IW'(i)) e = e | tb_q_cm06h[i*RW +: RW];
      qe_d_cm05h[j*RW +: RW] = e;
    end
  // The entries read and the ids, one gate.
  logic qe_en_cm05h;
  assign qe_en_cm05h = rs_q_cm05h;
  logic [NR*RW-1:0] qe_q_cm06h;
  always_ff @(posedge miu_core_clk) begin
    if (qe_en_cm05h) begin
      qe_q_cm06h <= qe_d_cm05h;
      qi_q_cm06h <= qid_cm05h;
    end
  end
  always_comb
    for (int j = 0; j < NR; j++) begin
      qe_cm06h[j*EW +: EW] = qe_q_cm06h[j*RW +: EW];
      qp_cm06h[j]          = qe_q_cm06h[j*RW + EW];
      qt_cm06h[j*TW +: TW] = qe_q_cm06h[j*RW + EW + 1 +: TW];
      qm_cm06h[j*ML +: ML] = qe_q_cm06h[j*RW + EW + 1 + TW +: ML];
      ql_cm06h[j*AW +: AW] = qe_q_cm06h[j*RW + EW + 1 + TW + ML +: AW];
    end

  // ---- Re-asks (MI-85) -----------------------------------------------------
  // pn_q: an id pending a re-ask; a keep (rk) and a launch (xc) reach it a
  // cycle late, from their own flops (rkq/rki, xcq), so its gate opens only
  // on a change. A quarter's offer: xv_q (an index loaded), ro_q (it,
  // one-hot; kept once launched: the round robin's reference), xf_q (picked,
  // in flight), xcq_q (launched last cycle: its bit clears now, and the
  // quarter loads its next a cycle later), and, a cycle after the load, the
  // row's line and tag read by ro (xr_q), the id (xio_q), the offer's valid
  // (xvo_q) and the indices above ro (ab_q); xa_q is the offer's age (the
  // progress bound).
  logic [NI-1:0]    pn_q_cm06h;
  logic [NS-1:0]    xv_q_cm06h, xf_q_cm06h, xcq_q_cm06h, pa_q_cm06h;
  (* keep *) logic [NS-1:0] xvo_q_cm06h;
  logic [NS*QN-1:0] ro_q_cm06h, ab_q_cm06h;
  logic [NS*QW-1:0] xq_q_cm06h;
  (* keep *) logic [NS*QW-1:0] xio_q_cm06h;
  logic [NS*9-1:0]  xa_q_cm06h;
  logic [NR-1:0]    rkq_q_cm06h;
  logic [NR*IW-1:0] rki_q_cm06h;
  localparam int XW = AW + TW + EW;         // an offer's row: {line, tag, entry}
  logic [NS*XW-1:0] xr_q_cm06h;
  always_ff @(posedge miu_core_clk) rkq_q_cm06h <= rst_r01h ? '0 : rk_cm06h;
  logic rki_en_cm06h;
  assign rki_en_cm06h = rd_q_cm06h;
  always_ff @(posedge miu_core_clk) begin
    if (rki_en_cm06h) rki_q_cm06h <= qi_q_cm06h;
  end
  logic [NI-1:0] rk_oh_cm06h, xc_oh_cm06h;
  always_comb begin
    rk_oh_cm06h = '0;
    for (int j = 0; j < NR; j++)
      if (rkq_q_cm06h[j] && rki_q_cm06h[j*IW +: IW] < IW'(NI)) rk_oh_cm06h[rki_q_cm06h[j*IW +: IW]] = 1'b1;
    for (int k = 0; k < NS; k++)
      for (int i = 0; i < QN; i++)
        xc_oh_cm06h[i*NS + k] = xcq_q_cm06h[k] && ro_q_cm06h[k*QN + i];
  end
  // The pending bits change on a keep or a launch, each of last cycle.
  logic [NI-1:0] pn_d_cm06h;
  assign pn_d_cm06h = (pn_q_cm06h | rk_oh_cm06h) & ~xc_oh_cm06h;
  logic pn_en_cm06h;
  assign pn_en_cm06h = (|rkq_q_cm06h) || (|xcq_q_cm06h) || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (pn_en_cm06h) begin
      if (rst_r01h) pn_q_cm06h <= '0;
      else          pn_q_cm06h <= pn_d_cm06h;
    end
  end
  // Per quarter: the next pick, from flops alone (the pending bits, the mask
  // above the reference), taken only when the quarter holds no offer: the
  // lowest pending index above the reference, else the lowest.
  for (genvar k = 0; k < NS; k = k + 1) begin : g_x
    logic [QN-1:0] xp_cm06h, xoh_cm06h, xab_cm06h;
    logic          xn_cm06h, xfd_cm06h;
    logic [QW-1:0] xnq_cm06h;
    logic [XW-1:0] xnr_cm06h;
    always_comb begin
      logic [QN-1:0] h, ph, pp, ohh, ohp, m;
      for (int i = 0; i < QN; i++) xp_cm06h[i] = pn_q_cm06h[i*NS + k];
`ifdef CCV_CTL_IDS_NORR
      h = '0;   // control (test/miu/run-rtl.sh): the lowest pending, no round robin
`else
      h = xp_cm06h & ab_q_cm06h[k*QN +: QN];
`endif
      ph = h;
      pp = xp_cm06h;
      for (int d = 1; d < QN; d = d * 2) begin
        ph = ph | (ph << d);
        pp = pp | (pp << d);
      end
      ohh = h & ~(ph << 1);
      ohp = xp_cm06h & ~(pp << 1);
      xoh_cm06h = (|h) ? ohh : ohp;
      for (int b = 0; b < QW; b++) begin
        for (int i = 0; i < QN; i++) m[i] = (i >> b) & 1;
        xnq_cm06h[b] = |(xoh_cm06h & m);
      end
      // The mask above the reference, from its flop: an index above some
      // bit of ro (a prefix OR, a tree).
      xab_cm06h = ro_q_cm06h[k*QN +: QN] << 1;
      for (int d = 1; d < QN; d = d * 2) xab_cm06h = xab_cm06h | (xab_cm06h << d);
      // The row of the index loaded, read by ro a cycle after the load.
      xnr_cm06h = '0;
      for (int i = 0; i < QN; i++)
        if (ro_q_cm06h[k*QN + i]) xnr_cm06h = xnr_cm06h | {tb_q_cm06h[(i*NS + k)*RW + EW + 1 + TW + ML +: AW],
                                                             tb_q_cm06h[(i*NS + k)*RW + EW + 1 +: TW],
                                                             tb_q_cm06h[(i*NS + k)*RW +: EW]};
    end
    // The launch (an input) and the grants only select data in the control
    // flops; every gate below opens on this module's flops alone (CG-5).
    assign xn_cm06h  = xv_q_cm06h[k] && xf_q_cm06h[k] && xc_cm06h[k];
    assign xfd_cm06h  = xv_q_cm06h[k] && !xn_cm06h && (xf_q_cm06h[k] || xg_cm06h[k]) &&
                        !xd_cm06h[k] && !xm_cm06h[k];
    logic xc_en_cm06h;
    assign xc_en_cm06h = xv_q_cm06h[k] || pa_q_cm06h[k] || xcq_q_cm06h[k] || rst_r01h;
    always_ff @(posedge miu_core_clk) begin
      if (xc_en_cm06h) begin
        if (rst_r01h) begin
          xv_q_cm06h[k]        <= 1'b0;
          xvo_q_cm06h[k]       <= 1'b0;
          xf_q_cm06h[k]        <= 1'b0;
          xcq_q_cm06h[k]       <= 1'b0;
          xa_q_cm06h[k*9 +: 9] <= '0;
        end else begin
          xv_q_cm06h[k]        <= xv_q_cm06h[k] ? !xn_cm06h : (pa_q_cm06h[k] && !xcq_q_cm06h[k]);
          xf_q_cm06h[k]        <= xfd_cm06h;
          // Shown a cycle after the load, with its row; hidden in flight.
          xvo_q_cm06h[k]       <= xv_q_cm06h[k] && !xn_cm06h && !xfd_cm06h;
          xcq_q_cm06h[k]       <= xn_cm06h;
          xa_q_cm06h[k*9 +: 9] <= xv_q_cm06h[k] ? xa_q_cm06h[k*9 +: 9] + 9'd1 : 9'd0;
        end
      end
    end
    // The load: a quarter with no offer and a pending id, its last launch's
    // bit cleared.
    logic xo_en_cm06h;
    assign xo_en_cm06h = (!xv_q_cm06h[k] && pa_q_cm06h[k] && !xcq_q_cm06h[k]) || rst_r01h;
    always_ff @(posedge miu_core_clk) begin
      if (xo_en_cm06h) begin
        if (rst_r01h) begin
          ro_q_cm06h[k*QN +: QN] <= QN'(1) << (QN - 1);
          xq_q_cm06h[k*QW +: QW] <= '0;
        end else begin
          ro_q_cm06h[k*QN +: QN] <= xoh_cm06h;
          xq_q_cm06h[k*QW +: QW] <= xnq_cm06h;
        end
      end
    end
    // The row, the id and the mask above the reference, a cycle after the
    // load (own flops alone).
    logic xr_en_cm06h;
    assign xr_en_cm06h = (xv_q_cm06h[k] && !xvo_q_cm06h[k] && !xf_q_cm06h[k]) || rst_r01h;
    always_ff @(posedge miu_core_clk) begin
      if (xr_en_cm06h) begin
        if (rst_r01h) begin
          ab_q_cm06h[k*QN +: QN] <= '0;
        end else begin
          xr_q_cm06h[k*XW +: XW]  <= xnr_cm06h;
          xio_q_cm06h[k*QW +: QW] <= xq_q_cm06h[k*QW +: QW];
          ab_q_cm06h[k*QN +: QN]  <= xab_cm06h;
        end
      end
    end
  end
  // A quarter holds a pending id (the offer's gate), from the next bits.
  logic [NS-1:0] pa_d_cm06h;
  always_comb
    for (int k = 0; k < NS; k++) begin
      pa_d_cm06h[k] = 1'b0;
      for (int i = 0; i < QN; i++) pa_d_cm06h[k] = pa_d_cm06h[k] | pn_d_cm06h[i*NS + k];
    end
  always_ff @(posedge miu_core_clk) begin
    if (pn_en_cm06h) begin
      if (rst_r01h) pa_q_cm06h <= '0;
      else          pa_q_cm06h <= pa_d_cm06h;
    end
  end
  always_comb
    for (int k = 0; k < NS; k++) begin
      xv_cm06h[k]          = xvo_q_cm06h[k];
      xi_cm06h[k*IW +: IW] = (IW'(xio_q_cm06h[k*QW +: QW]) << NSW) | IW'(k);
      xl_cm06h[k*AW +: AW] = xr_q_cm06h[k*XW + EW + TW +: AW];
      xt_cm06h[k*TW +: TW] = xr_q_cm06h[k*XW + EW +: TW];
      xe_cm06h[k*EW +: EW] = xr_q_cm06h[k*XW +: EW];
    end

  // Each pending id's wait, from its set (a cycle after the keep) to its
  // clear (a cycle after the launch): for x_wait alone, so synthesis drops it.
  localparam int XWW = $clog2(QN * 256) + 1;
  logic [NI*XWW-1:0] xw_q_cm06h;
  logic xw_en_cm06h;
  assign xw_en_cm06h = (|pn_q_cm06h) || (|rkq_q_cm06h) || rst_r01h;
  always_ff @(posedge miu_core_clk) begin
    if (xw_en_cm06h)
      for (int i = 0; i < NI; i++)
        if (rst_r01h || rk_oh_cm06h[i]) xw_q_cm06h[i*XWW +: XWW] <= '0;
        else if (pn_q_cm06h[i])         xw_q_cm06h[i*XWW +: XWW] <= xw_q_cm06h[i*XWW +: XWW] + XWW'(1);
  end
  logic [NI-1:0] xw_old_cm06h;
  always_comb
    for (int i = 0; i < NI; i++)
      xw_old_cm06h[i] = pn_q_cm06h[i] && xw_q_cm06h[i*XWW +: XWW] >= XWW'(QN * 256);

  // ---- Checks --------------------------------------------------------------
  // A take holds its id; a release frees one held.
  logic [NR-1:0] rl_free_cm06h;        // a release of an id already free
  always_comb
    for (int j = 0; j < NR; j++)
      rl_free_cm06h[j] = rl_cm06h[j] && qi_q_cm06h[j*IW +: IW] < IW'(NI) && fr_q_cm06h[qi_q_cm06h[j*IW +: IW]];
  logic [NR-1:0] rd_out_cm05h;         // a read of an id past NI
  always_comb
    for (int j = 0; j < NR; j++)
      rd_out_cm05h[j] = qv_cm05h[j] && qid_cm05h[j*IW +: IW] >= IW'(NI);
  `CCV_ASSERT(tk_held, (tk_cm06h & ~(pv_q_cm06h & lv_q_cm06h)) == '0)
  `CCV_ASSERT(rs_lead, rs_q_cm05h || qv_cm05h == '0)
  `CCV_ASSERT(rl_read, rd_q_cm06h || rl_cm06h == '0)
  `CCV_ASSERT(rl_live, rl_free_cm06h == '0)
  `CCV_ASSERT(rd_rng, rd_out_cm05h == '0)
  // Re-asks: a keep names a read, never with its release, of an id held and
  // not already pending (or kept last cycle); a pending id (or one kept last
  // cycle) is never released, nor free (no re-ask
  // lost); the offer's handshakes in order; and progress, an offer launched
  // within 256 cycles.
  logic [NR-1:0] rk_bad_cm06h, rl_pn_cm06h;
  always_comb
    for (int j = 0; j < NR; j++) begin
      rk_bad_cm06h[j] = rk_cm06h[j] && (qi_q_cm06h[j*IW +: IW] >= IW'(NI) || fr_q_cm06h[qi_q_cm06h[j*IW +: IW]] ||
                                        pn_q_cm06h[qi_q_cm06h[j*IW +: IW]] || rk_oh_cm06h[qi_q_cm06h[j*IW +: IW]]);
      rl_pn_cm06h[j]  = rl_cm06h[j] && qi_q_cm06h[j*IW +: IW] < IW'(NI) &&
                        (pn_q_cm06h[qi_q_cm06h[j*IW +: IW]] || rk_oh_cm06h[qi_q_cm06h[j*IW +: IW]]);
    end
  logic [NS-1:0] x_old_cm06h;
  always_comb
    for (int k = 0; k < NS; k++) x_old_cm06h[k] = xa_q_cm06h[k*9 + 8];
  `CCV_ASSERT(rk_read, rd_q_cm06h || rk_cm06h == '0)
  `CCV_ASSERT(rk_rl, (rk_cm06h & rl_cm06h) == '0)
  `CCV_ASSERT(rk_live, rk_bad_cm06h == '0)
  `CCV_ASSERT(rl_pend, rl_pn_cm06h == '0)
  `CCV_ASSERT(pn_free, (pn_q_cm06h & fr_q_cm06h) == '0)
  `CCV_ASSERT(xg_off, (xg_cm06h & ~xvo_q_cm06h) == '0)
  `CCV_ASSERT(xc_fl, ((xc_cm06h | xd_cm06h | xm_cm06h) & ~xf_q_cm06h) == '0)
  `CCV_ASSERT(xc_one, ((xc_cm06h & xd_cm06h) | (xc_cm06h & xm_cm06h) | (xd_cm06h & xm_cm06h)) == '0)
  `CCV_ASSERT(x_prog, x_old_cm06h == '0)
  // And per id: launched within QN x 256 cycles of its keep, which the round
  // robin gives, a quarter offering one id at a time (MA, re:MI-87).
  `CCV_ASSERT(x_wait, xw_old_cm06h == '0)

endmodule
`undef CCV_CLK
`undef CCV_RST
