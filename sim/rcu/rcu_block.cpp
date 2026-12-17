//===-- rcu_block.cpp - the RCU model at the swap boundary ----------------===//
//
// Unpacks RCU's channels into rcu::Core's structs and packs its outputs
// back, and nothing else: the core holds every structure, timing and
// decision. Reads only RCU's own receivers and writes only its own senders
// (stub.h); the oracle is consulted for checks, never for decisions.
//
// What lives here rather than in the core:
//   - the op-class decode, from the skeleton's op table (the RTL's comes from
//     a generated table, Pipeline tab);
//   - the testbench hooks: Kernel::gpr and Kernel::pred as the register
//     files, the restore's maps for the final compare, coverage bins, check
//     failures, and the oracle checks of what R computes;
//   - the receivers of the three non-fixed-latency inputs (map, command and
//     PCA rows) as the storage behind the core's queues: a message stays in
//     its receiver until the core frees its entry, so its credit returns
//     when the spec returns it.
//   - CCV_RCU_EVLOG=<file>: the core's events, one a line, and after each
//     GPR write the row's value (gpr_row), which no trace event carries.
//===----------------------------------------------------------------------===//
#include <string>
#include "stub.h"
#include "rcu_core.h"
#include "rcu_decode.h"

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <memory>

namespace ccv {
namespace skel {
namespace {

namespace R = ccv::rcu;

inline unsigned getSec(const Bits &b, unsigned chan, const char *f, unsigned k, unsigned w) {
  return unsigned(b.get(field(chan, f).lsb + w * k, w));
}
inline void putSec(Bits &b, unsigned chan, const char *f, unsigned k, unsigned w, unsigned v) {
  b.set(field(chan, f).lsb + w * k, w, v);
}

class RcuModel : public Stub, R::Hooks {
public:
  RcuModel(int inst, Kernel &k)
      : Stub(inst, k), core_(config(k), R::Files{&k.gpr, &k.pred}, *this) {
    // A register file comes up holding garbage: each physical GPR a distinct
    // pattern, so a read of one nothing wrote cannot pass by reading zero.
    // The zero registers read zero (A-64): they have no row. Both files are
    // indexed by a physical register, the zero one included, which sits at or
    // above the pool (CCV_P_PHYS_ZERO >= CCV_P_PHYS_REGS; OI-254).
    constexpr unsigned kFile = ccv::prov::kPhysZero + 1;
    static_assert(kFile > ccv::prov::kPhysRegs, "the zero GPR lies outside the pool");
    k.gpr.assign(kFile, {});
    for (unsigned p = 0; p != ccv::prov::kPhysRegs; ++p)
      for (unsigned l = 0; l != R::kLanes; ++l) k.gpr[p][l] = 0xdead0000u | p << 5 | l;
    k.pred.assign(kFile, 0);
    const Ch &c = ch();
    // Map, command and PCA rows wait in their receivers until the core frees
    // their entries: that is when their credits return (Migration tab).
    holdsBack(c.pca_rcu);
    holdsBack(c.ooe_map);
    holdsBack(c.rau_rcu_mig);
    if (const char *p = std::getenv("CCV_RCU_EVLOG")) evlog_ = std::fopen(p, "w");
  }
  ~RcuModel() override {
    if (evlog_) std::fclose(evlog_);
    // Sweep data, as OOE's CCV_OOE_STATS: RCU's counters, as JSON, when
    // CCV_RCU_STATS names a file (docs/rcu-model.md).
    const char *path = std::getenv("CCV_RCU_STATS");
    if (!path || !*path) return;
    FILE *f = std::fopen(path, "w");
    if (!f) return;
    const R::Core::Stats &s = core_.stats();
    std::fprintf(f, "{\n  \"kernel\": \"%s\",\n  \"cycles\": %llu,\n  \"counters\": {\n", k_.name.c_str(), (unsigned long long)now_);
    const std::pair<const char *, uint64_t> c[] = {
        {"lane_ops", s.lane_ops}, {"r_ops", s.r_ops}, {"memops", s.memops}, {"dones", s.dones},
        {"gpr_writes", s.gpr_writes}, {"pred_writes", s.pred_writes}, {"byp_sels", s.byp_sels},
        {"rsrc_fwd", s.rsrc_fwd}, {"demote_rows", s.demote_rows}, {"restore_rows", s.restore_rows},
        {"mig_r_waits", s.mig_r_waits}, {"mig_credit_waits", s.mig_credit_waits},
        {"restore_holds", s.restore_holds}, {"max_demote_cycles", s.max_demote_cycles},
        {"max_restore_cycles", s.max_restore_cycles}, {"rt_rows", s.rt_rows}, {"rt_ue_rows", s.rt_ue_rows}, {"fifo_full", s.fifo_full}, {"late_drops", s.late_drops},
        {"max_mig_r_run", s.max_mig_r_run}};
    for (const auto &e : c) std::fprintf(f, "    \"%s\": %llu,\n", e.first, (unsigned long long)e.second);
    std::fprintf(f, "    \"dones_slot\": [");
    for (unsigned i = 0; i != R::kDoneSlots; ++i)
      std::fprintf(f, "%s%llu", i ? ", " : "", (unsigned long long)s.dones_slot[i]);
    std::fprintf(f, "]\n  }\n}\n");
    std::fclose(f);
  }
  const char *kind() const override { return "rcu"; }

private:
  static R::Config config(Kernel &k) {
    R::Config cfg;
    cfg.brk = k.brk;
    // A break of the RCU model alone, for RI's own lock-step controls
    // (test/rcu/run-lockstep.sh), which the skeleton's --break list need not
    // name: dm-end-early and rs-head-now (WI-36), kill-k-stop (the engines
    // stopped by a kill in K, not at K+1's edge), ue-noskip (the round trip
    // holds a row PCA sent with a ue, RI-87), kd-early (a kill's drop credits
    // owed a cycle early, as the model was before the dm1530 fix), kpick-drop
    // (a kill drops a killed warp's flopped pick in K, not after K's launch),
    // wait-aux-zero (a nanowait's or mwait's aux 0, OI-386), wait-bm-zero (its
    // branch_mask 0, OI-387), pick-oldest (the demote pick by age, not by
    // rcu_mig's lowest entry, OI-395), only on a run with no --break.
    if (const char *b = std::getenv("CCV_RCU_BREAK"); b && *b && cfg.brk == "none") {
      if (std::string(b) != "dm-end-early" && std::string(b) != "rs-head-now" && std::string(b) != "kill-k-stop" &&
          std::string(b) != "ue-noskip" && std::string(b) != "kd-early" && std::string(b) != "kpick-drop" &&
          std::string(b) != "wait-aux-zero" && std::string(b) != "wait-bm-zero" && std::string(b) != "pick-oldest") {
        std::fprintf(stderr, "CCV_RCU_BREAK=%s: not an RCU model break\n", b);
        std::exit(2);
      }
      cfg.brk = b;
    }
    // AR-24's interim (no narrowing in this build); CCV_RCU_FULL_ROW=0 runs
    // the Register file tab's secmask writes instead, every port's (AR 544
    // (d)(i), RA-236), once the lane stub reads a widening chwidth's source
    // at its own width (RI-109).
    const char *fr = std::getenv("CCV_RCU_FULL_ROW");
    cfg.full_row = !(fr && std::string(fr) == "0");
    if (const char *kc = std::getenv("CCV_RCU_KILL_DRAIN_CUT")) cfg.kill_drain_cut = unsigned(std::atoi(kc));
    if (const char *ik = std::getenv("CCV_RCU_IDLE_R_K")) cfg.idle_r_k = unsigned(std::atoi(ik));
    for (const ChanInst &ci : kChanInsts) {
      if (ci.chan == chanId("ccv_ooe_rcu_issue")) cfg.issue_stages = std::max(cfg.issue_stages, unsigned(ci.stages + ci.bnd_rx));
      if (ci.chan == chanId("ccv_rcu_ooe_done")) cfg.done_stages = std::max(cfg.done_stages, unsigned(ci.stages + ci.bnd_rx));
    }
    return cfg;
  }

  // ---- hooks --------------------------------------------------------------------
  void fail(const std::string &m) override { k_.fail("%s", m.c_str()); }
  void event(const R::Event &e) override {
    if (evlog_) {
      std::fprintf(evlog_, "%llu %s %u %u %u %u\n", (unsigned long long)e.t, R::evName(e.ev), e.a, e.b, e.c, e.d);
      // The log only: the row as the write leaves it, every lane, for the
      // RTL lock-step's data compare (test/rcu/evmon.py).
      if (e.ev == R::Ev::GprWrite) {
        std::fprintf(evlog_, "%llu gpr_row %u", (unsigned long long)e.t, e.a);
        for (unsigned l = 0; l != R::kLanes; ++l) std::fprintf(evlog_, " %x", k_.gpr[e.a][l]);
        std::fprintf(evlog_, "\n");
      }
    }
    // The trace's events (schema/events.json, ids 33-47, TI's 6cbabba): the
    // core's four fields packed into the schema's three. No RCU event names
    // one instruction, so uid is 0. docs/rcu-model.md has the packing.
    using E = R::Ev;
    switch (e.ev) {
    case E::GprWrite: emit(e.t, 0, EV_RCU_GPR_WRITE, UNIT_RCU, e.a, e.b, e.d << 4 | e.c); break;
    case E::PredWrite: emit(e.t, 0, EV_RCU_PRED_WRITE, UNIT_RCU, e.a, e.b, e.d); break;
    case E::Branch: emit(e.t, 0, EV_RCU_BRANCH, UNIT_RCU, e.a, e.c, e.d); break;
    case E::GuardFwd: emit(e.t, 0, EV_RCU_GUARD_FWD, UNIT_RCU, e.a, e.b, e.c); break;
    case E::RsrcFwd: emit(e.t, 0, EV_RCU_RSRC_FWD, UNIT_RCU, e.a, e.b, e.c); break;
    case E::BypassSel: emit(e.t, 0, EV_RCU_BYPASS_SEL, UNIT_RCU, e.a, e.b, e.c | e.d << 8); break;
    case E::KillDrain: emit(e.t, 0, EV_RCU_KILL_DRAIN, UNIT_RCU, e.a, e.b, e.c); break;
    case E::KillAck: emit(e.t, 0, EV_RCU_KILL_ACK, UNIT_RCU, e.a); break;
    case E::MigPair: emit(e.t, 0, EV_RCU_MIG_PAIR, UNIT_RCU, e.a, e.b); break;
    case E::MigRowOut: emit(e.t, 0, EV_RCU_MIG_ROW_OUT, UNIT_RCU, e.a, e.b); break;
    case E::MigRowIn: emit(e.t, 0, EV_RCU_MIG_ROW_IN, UNIT_RCU, e.a, e.b); break;
    case E::MigWaitR: emit(e.t, 0, EV_RCU_MIG_WAIT, UNIT_RCU, e.a, e.b, 0); break;
    case E::MigWaitCredit: emit(e.t, 0, EV_RCU_MIG_WAIT, UNIT_RCU, e.a, e.b, 1); break;
    case E::RestoreHold: emit(e.t, 0, EV_RCU_RESTORE_HOLD, UNIT_RCU, e.a); break;
    case E::RestoreDone: emit(e.t, 0, EV_RCU_RESTORE_DONE, UNIT_RCU, e.a); break;
    case E::Idle: emit(e.t, 0, EV_RCU_IDLE, UNIT_RCU, 1); break;
    case E::Wake: emit(e.t, 0, EV_RCU_IDLE, UNIT_RCU, 0); break;
    }
  }
  void hit(const char *bin) override { k_.hit(bin); }
  bool ueRow(unsigned w, unsigned r) override {
    // Parked records are keyed by the warp's oracle (PI 2af8c904, WI-26 (1)):
    // a context a later CTA reuses must not read its predecessor's rows.
    const auto it = k_.parked.find(k_.orcIdx(w));
    return it != k_.parked.end() && ((it->second.ue_rows >> r) & 1u);
  }
  void restored(const R::MapMsg &m) override {
    // The predicate row closes the transfer: the warp's maps, for the final
    // compare, are the restore map's (an observation).
    for (unsigned a = 0; a != R::kArchGprs; ++a) k_.ratOf(m.warp)[a] = m.gpr[a];
    if (!k_.prat.empty() && m.warp < k_.prat.size() && !k_.prat[m.warp].empty())
      for (unsigned p = 0; p != R::kArchPreds; ++p) k_.prat[m.warp][p] = m.pred[p];
  }
  void rResult(const R::Issue &is, uint32_t lanes, const R::Word &gnew, uint32_t em, bool pw,
               uint32_t pval) override {
    const OpInfo *op = opByCode(is.opcode);
    if (!op) return;
    const Record *r = rec(is.tid, "rcu");
    // A wait's rs is one lane's, picked out, not per-lane work (oneLaneSrc, TI-817).
    if (r && inRcu(op->cls) && !oneLaneSrc(op) && perLaneInput(op, *r))
      k_.fail("rcu: %s has a per-lane input; the lane executes it (Q-32)", op->name);
    // A collective is judged, as a lane's op is, only on its last execution:
    // OOE wakes it early behind an L1 load and replays it on a miss.
    if (op->cross) k_.executing("rcu", is.tid);
    if (!r) return;
    if (pw)
      if (const RegVal *d = r->predDef())
        if (pval != d->p)
          k_.fail("rcu: seq %llu P%u = %08x, oracle %08x", (unsigned long long)r->seq, d->idx, pval, d->p);
    if (op->gdst && !op->ret) {
      const RegVal *d = r->gprDef();
      if (!d) { k_.fail("rcu: seq %llu writes a GPR ccv-sim does not", (unsigned long long)r->seq); return; }
      for (unsigned l = 0; l != R::kLanes; ++l)
        if (((lanes >> l) & 1u) && (gnew[l] & em) != (d->v[l] & em)) {
          if (op->cross)
            k_.failHeld("rcu", is.tid, "rcu: seq %llu R%u lane %u = %08x, oracle %08x", (unsigned long long)r->seq,
                        d->idx, l, gnew[l], d->v[l]);
          else
            k_.fail("rcu: seq %llu R%u lane %u = %08x, oracle %08x", (unsigned long long)r->seq, d->idx, l,
                    gnew[l], d->v[l]);
          break;
        }
    }
  }
  void branch(const R::Issue &is, const R::Done &d, uint32_t active) override {
    const OpInfo *op = opByCode(is.opcode);
    const Record *r = rec(is.tid, "rcu");
    if (!op || !r) return;
    if (!op->ret) {
      if (r->taken != d.bm)
        k_.fail("rcu: seq %llu branch taken by %08x, oracle %08x", (unsigned long long)r->seq, d.bm, r->taken);
      return;
    }
    // A ret's lanes are judged by target, a pass at a time, and held: OOE
    // may issue it on a speculated L1 hit and replay it (CP-54). A pass is
    // its active lanes, as the stub keys it: keyed by the lanes returned, a
    // speculated issue on stale data returns other lanes than its replay, so
    // the replay never clears its failure (coremark32, RI-16's runs).
    // --break ret-held-by-lanes (RI-18) keys it so: retmiss must fail.
    const std::string at = "rcu ret " + std::to_string(k_.brk == "ret-held-by-lanes" ? d.bm : active);
    k_.executing(at, is.tid);
    if (d.bm && d.aux != uint32_t(r->target))
      k_.failHeld(at, is.tid, "rcu: seq %llu ret to %08x, oracle %08llx", (unsigned long long)r->seq, d.aux,
                  (unsigned long long)r->target);
    if (d.bm != r->taken)
      k_.failHeld(at, is.tid, "rcu: seq %llu ret pass returns lanes %08x, oracle %08x", (unsigned long long)r->seq,
                  d.bm, r->taken);
  }

  // ---- decode ---------------------------------------------------------------------
  R::Issue decode(const Receiver::Msg &m, unsigned slot) {
    const Ch &c = ch();
    const Bits &p = m.payload;
    R::Issue is;
    is.tid = m.tid;
    is.cont = get(p, c.ooe_rcu, "cont") != 0;
    is.tag = unsigned(get(p, c.ooe_rcu, "rob_tag"));
    is.done_row = unsigned(get(p, c.ooe_rcu, "done_row"));
    is.warp = unsigned(get(p, c.ooe_rcu, "warp_id"));
    is.issue_mask = uint32_t(get(p, c.ooe_rcu, "issue_mask"));
    // RA-43: R's sources ride the lead (moved); a copy that differs from its
    // payload is OOE's broken promise, refused by name.
    if (const IssueLeadCopy *x = issueLeadCopyBroken(p, c.ooe_rcu, slot))
      k_.fail("rcu: issue %#llx on slot %u: %s %#llx differs from its payload's %s %#llx (a lead copy, RA-43)",
              (unsigned long long)m.tid, slot, x->lead, (unsigned long long)get(p, c.ooe_rcu, x->lead),
              x->field, (unsigned long long)get(p, c.ooe_rcu, x->field));
    unsigned src[3];
    issueSrcRows(p, c.ooe_rcu, slot, src);
    is.src = {src[0], src[1], src[2]};
    for (unsigned i = 0; i != 3; ++i) {
      is.src_pos[i] = getSec(p, c.ooe_rcu, "src_pos", i, ccv::kWPhysPos);
      is.src_w[i] = getSec(p, c.ooe_rcu, "src_width", i, ccv::kWChwidth);
    }
    is.dst = unsigned(get(p, c.ooe_rcu, "phys_dst"));
    is.dst_pos = unsigned(get(p, c.ooe_rcu, "dst_pos"));
    is.dst_w = unsigned(get(p, c.ooe_rcu, "dst_width"));
    is.old_dst = unsigned(get(p, c.ooe_rcu, "phys_old_dst"));
    is.old_pos = unsigned(get(p, c.ooe_rcu, "old_dst_pos"));
    is.pguard = issueGuardPred(p, c.ooe_rcu);
    is.pneg = get(p, c.ooe_rcu, "pred_neg") != 0;
    is.pdst = unsigned(get(p, c.ooe_rcu, "phys_pred_dst"));
    is.pold = unsigned(get(p, c.ooe_rcu, "phys_pred_old_dst"));
    is.pwe = get(p, c.ooe_rcu, "pred_we") != 0;
    is.merge = get(p, c.ooe_rcu, "merge_en") != 0;
    is.foot = unsigned(get(p, c.ooe_rcu, "footprint"));
    is.imm = issueImm(p, c.ooe_rcu, slot);
    is.opcode = unsigned(get(p, c.ooe_rcu, "opcode"));
    is.lead.sec = unsigned(get(p, c.ooe_rcu, "lead_sec_mask"));
    is.lead.src = unsigned(get(p, c.ooe_rcu, "lead_src_used"));
    is.lead.imm = get(p, c.ooe_rcu, "lead_imm_used") != 0;
    is.lead.merge = get(p, c.ooe_rcu, "lead_merge_used") != 0;
    is.lead.guard = get(p, c.ooe_rcu, "lead_guard_used") != 0;
    is.lead.gpred = unsigned(get(p, c.ooe_rcu, "lead_guard_pred"));
    if (is.cont) return is;
    const bool copy = is.opcode == kOpCopy;
    const OpInfo *op = copy ? nullptr : opByCode(is.opcode);
    if (!copy && !op) {
      k_.fail("rcu: unknown opcode %u", is.opcode);
      is.oc.unit = R::Unit::Lane;
      return is;
    }
    // O-72's atomics (IS-21; AR-21): one opcode, three steps by done_row,
    // each issued as its step's class: A1 an address like a load's (base
    // port 0, index 1), A2 the lane op on T and rs, A3 a store of N (port 0).
    // The lanes still see the atomic's opcode, which names A2's operation.
    if (op && op->cls == kAtomic) {
      // A CAS's own steps (OI-127): guarded, and A2 reads rs_cmp and
      // rs_swap and writes pd.
      const OpInfo *step = atomStep(is.done_row, op);
      if (!step) {
        k_.fail("rcu: rob tag %u's atomic issued on row %u, no step of it", is.tag, is.done_row);
        is.oc.unit = R::Unit::Lane;
        return is;
      }
      op = step;
      is.atom = true;
    }
    // A guarded or masked CAS's copy (A-38) names its pd as well as rd. A2
    // merges pd's inactive lanes from the same old name on every pass
    // (OI-127, OA rev 380), so the copy leaves the predicate to it: the
    // core models a copy's predicate half only for ld.pred's (TI, 11-08).
    // Only an atomic's copy names both (RI rev 48): a load writes a GPR or,
    // ld.pred's, a predicate alone. The copy carries the copy opcode, not
    // its class, and issues ahead of its atomic's first step, so RCU cannot
    // see the class; the check reads it from ccv-sim's record of the
    // instruction (a check, never a decision: pwe is cleared either way).
    if (copy && is.pwe && is.dst != R::kZero) {
      if (const Record *r = rec(is.tid, "rcu")) {
        const OpInfo *o = opByName(r->op);
        if (!o || o->cls != kAtomic)
          k_.fail("rcu: a copy writes both a GPR and a predicate outside the atomic class "
                  "(%s, rob tag %u)", r->op.c_str(), is.tag);
      }
      is.pwe = false;
    }
    is.oc = rcudec::classOf(op, copy, copy && is.pwe && is.dst == R::kZero);
    is.name = op ? op->name : "a copy";
    // call's link is OOE's pc + length in imm (imm_kind 6; RA-18, RA-30):
    // the core reads it as the spec says.
    if (k_.brk == "dirty-zero") {
      k_.gpr[R::kZero].fill(0x5a5a5a5au);
      k_.pred[R::kPZero] = 0xa5a5a5a5u;
    }
    return is;
  }
  /// A message landed in a held-back receiver this cycle: its newest, once.
  /// This block's own receiver of a rate-1 input (its slot 0).
  Receiver &own(unsigned chan) {
    for (const In &i : ins)
      if (i.ci->chan == chan && i.slot == 0) return *i.rx;
    std::fprintf(stderr, "rcu: no input %s\n", kChans[chan].name);
    std::abort();
  }
  bool fresh(unsigned chan, unsigned &seen) {
    Receiver &r = own(chan);
    if (r.size() <= seen) return false;
    ++seen;
    return true;
  }
  const Bits &newest(unsigned chan) { Receiver &r = own(chan); return r.at(r.size() - 1).payload; }

  // ---- the cycle ---------------------------------------------------------------------
  void work() override {
    const Ch &c = ch();
    // Issue and lane results credit in the landing cycle (RI-36, RI-40 (a)):
    // valid at t, credit at t+1, as the RTL's <ch>_v_q returns them. Both are
    // taken the cycle they land, below.
    if (!armed_) {
      armed_ = true;
      creditAtLanding(c.ooe_rcu);
      creditAtLanding(c.lane_rcu);
      creditAtLanding(c.sfu_rcu);
    }
    R::In in;
    for (unsigned s = 0; s != R::kRes; ++s)
      if (has(c.ooe_rcu, s)) in.iss[s] = decode(take(c.ooe_rcu, s), s);
    // Lane results: all 32 lanes, or it is not lockstep.
    unsigned n = 0;
    for (unsigned l = 0; l != R::kLanes; ++l) n += has(c.lane_rcu, 0, l);
    if (n != 0 && n != R::kLanes) k_.fail("rcu: %u of 32 lanes answered", n);
    if (n == R::kLanes) {
      R::LaneRes r;
      const auto lw = lane_tid_.find(now_);
      for (unsigned l = 0; l != R::kLanes; ++l) {
        Receiver::Msg m = take(c.lane_rcu, 0, l);
        if (lw != lane_tid_.end() && m.tid != lw->second)
          k_.fail("rcu: lane %u answered for another instruction", l);
        r.result[l] = uint32_t(get(m.payload, c.lane_rcu, "result"));
        r.sec_valid[l] = uint8_t(get(m.payload, c.lane_rcu, "sec_valid"));
        r.sec_pred_out[l] = uint8_t(get(m.payload, c.lane_rcu, "sec_pred_out"));
      }
      in.lres = r;
    }
    lane_tid_.erase(now_);
    // SFU results (AR 550): one pass from each sfu instance that sent; the
    // core holds them to every instance, the pass due and its instruction.
    {
      R::SfuRes r;
      bool any = false;
      for (unsigned g = 0; g != R::kSfus; ++g) {
        if (!has(c.sfu_rcu, 0, g)) continue;
        Receiver::Msg m = take(c.sfu_rcu, 0, g);
        r.v[g] = any = true;
        r.result[g] = uint32_t(get(m.payload, c.sfu_rcu, "sfu_result"));
        r.tid[g] = m.tid;
      }
      if (any) in.sres = r;
    }
    for (unsigned j = 0; j != R::kPipes; ++j) {
      if (!has(c.miu_rcu, j)) continue;
      Receiver::Msg m = take(c.miu_rcu, j);
      R::MiuData d;
      d.tid = m.tid;
      d.active = uint32_t(get(m.payload, c.miu_rcu, "active_mask"));
      d.pred_result = uint32_t(get(m.payload, c.miu_rcu, "pred_result"));
      d.dst = unsigned(get(m.payload, c.miu_rcu, "phys_dst"));
      d.pos = unsigned(get(m.payload, c.miu_rcu, "dst_pos"));
      d.w = unsigned(get(m.payload, c.miu_rcu, "dst_width"));
      d.ppred = unsigned(get(m.payload, c.miu_rcu, "phys_pred"));
      d.pwe = get(m.payload, c.miu_rcu, "pred_we") != 0;
      for (unsigned l = 0; l != R::kLanes; ++l) d.data[l] = getLane(m.payload, c.miu_rcu, "load_data", l);
      in.mdat[j] = d;
    }
    if (fresh(c.ooe_map, seen_map_)) {
      const Bits &m = newest(c.ooe_map);
      R::MapMsg mm;
      mm.warp = unsigned(get(m, c.ooe_map, "warp_id"));
      mm.dir = unsigned(get(m, c.ooe_map, "direction"));
      const FieldDesc &gm = field(c.ooe_map, "gpr_map"), &pm = field(c.ooe_map, "pred_map");
      const unsigned gw = gm.width / R::kArchGprs, pwd = pm.width / R::kArchPreds;
      for (unsigned a = 0; a != R::kArchGprs; ++a) mm.gpr[a] = unsigned(m.get(gm.lsb + a * gw, gw));
      for (unsigned q = 0; q != R::kArchPreds; ++q) mm.pred[q] = unsigned(m.get(pm.lsb + q * pwd, pwd));
      in.map = mm;
    }
    if (fresh(c.rau_rcu_mig, seen_cmd_)) {
      const Bits &m = newest(c.rau_rcu_mig);
      in.cmd = R::CmdMsg{unsigned(get(m, c.rau_rcu_mig, "warp_id")), unsigned(get(m, c.rau_rcu_mig, "direction"))};
    }
    if (fresh(c.pca_rcu, seen_pca_)) {
      const Bits &m = newest(c.pca_rcu);
      R::MigRow r;
      r.warp = unsigned(get(m, c.pca_rcu, "warp_id"));
      r.row = unsigned(get(m, c.pca_rcu, "mig_row"));
      const unsigned dl = field(c.pca_rcu, "row_data").lsb;
      for (unsigned l = 0; l != R::kLanes; ++l) r.data[l] = uint32_t(m.get(dl + 32 * l, 32));
      in.pca = r;
    }
    in.pca_can_send = can(c.rcu_pca, 0);
    in.pca_home = allHome(c.rcu_pca, 0);
    for (unsigned s = 0; s != R::kDoneSlots; ++s) in.done_can[s] = can(c.rcu_ooe, s);
    for (unsigned j = 0; j != R::kPipes; ++j) in.addr_can[j] = can(c.rcu_miu, j);
    for (unsigned l = 0; l != R::kLanes; ++l) in.lane_can = in.lane_can && can(c.rcu_lane, 0, l);
    for (unsigned g = 0; g != R::kSfus; ++g) in.sfu_can = in.sfu_can && can(c.rcu_sfu, 0, g);

    R::Out out;
    core_.cycle(now_, in, out);

    if (out.lane && in.lane_can) {
      for (unsigned l = 0; l != R::kLanes; ++l) send(c.rcu_lane, 0, laneMsg(*out.lane, l), out.lane->tid, l);
      lane_tid_[now_ + R::kLaneW] = out.lane->tid;
    }
    // ccv_rcu_sfu_ops (AR 550, RA-243): instance g takes lanes kSfuK*g to
    // kSfuK*g + kSfuK - 1 of the enables and port 0's raw words.
    if (out.sfu && in.sfu_can) {
      const R::SfuMsg &o = *out.sfu;
      const unsigned olsb = field(c.rcu_sfu, "sfu_operand").lsb;
      for (unsigned g = 0; g != R::kSfus; ++g) {
        Bits m = msgOf(c.rcu_sfu);
        put(m, c.rcu_sfu, "sfu_active", (o.active >> (R::kSfuK * g)) & ((1u << R::kSfuK) - 1u));
        put(m, c.rcu_sfu, "sfu_subop", o.subop);
        put(m, c.rcu_sfu, "sfu_src_pos", o.src_pos);
        put(m, c.rcu_sfu, "sfu_src_width", o.src_w);
        for (unsigned p = 0; p != R::kSfuK; ++p) m.set(olsb + 32 * p, 32, o.operand[R::kSfuK * g + p]);
        send(c.rcu_sfu, 0, m, o.tid, g);
      }
    }
    for (const R::Done &d : out.dones) {
      if (d.slot >= R::kDoneSlots || !can(c.rcu_ooe, d.slot)) continue;
      Bits m = msgOf(c.rcu_ooe);
      put(m, c.rcu_ooe, "rob_tag", d.tag);
      put(m, c.rcu_ooe, "done_row", d.row);
      if (d.bt) put(m, c.rcu_ooe, "branch_taken", 1);
      if (d.bm) put(m, c.rcu_ooe, "branch_mask", d.bm);
      if (d.aux || d.aux_set) put(m, c.rcu_ooe, "aux", d.aux_set ? 1u : d.aux);
      if (d.lbt) put(m, c.rcu_ooe, "lead_br_taken", 1);
      if (d.lbm) put(m, c.rcu_ooe, "lead_br_mask", d.lbm);
      send(c.rcu_ooe, d.slot, m, d.tid);
    }
    for (const R::Addr &a : out.addrs) {
      if (!can(c.rcu_miu, a.slot)) continue;
      Bits m = msgOf(c.rcu_miu);
      put(m, c.rcu_miu, "rob_tag", a.tag);
      put(m, c.rcu_miu, "active_mask", a.active);
      for (unsigned l = 0; l != R::kLanes; ++l) {
        putLane(m, c.rcu_miu, "base_per_lane", l, a.base[l]);
        putLane(m, c.rcu_miu, "index_per_lane", l, a.index[l]);
        putLane(m, c.rcu_miu, "store_data", l, a.data[l]);
      }
      send(c.rcu_miu, a.slot, m, a.tid);
    }
    if (out.pca) {
      Bits m = msgOf(c.rcu_pca);
      put(m, c.rcu_pca, "warp_id", out.pca->warp);
      put(m, c.rcu_pca, "mig_row", out.pca->row);
      const unsigned dl = field(c.rcu_pca, "row_data").lsb;
      for (unsigned l = 0; l != R::kLanes; ++l) m.set(dl + 32 * l, 32, out.pca->data[l]);
      send(c.rcu_pca, 0, m, makeUid(IdClass::kNone, 0));
    }
    if (out.map_credit) { take(c.ooe_map, 0); --seen_map_; }
    if (out.cmd_credit) { take(c.rau_rcu_mig, 0); --seen_cmd_; }
    if (out.pca_credit) { take(c.pca_rcu, 0); --seen_pca_; }
  }

  Bits laneMsg(const R::LaneMsg &lm, unsigned l) {
    const Ch &c = ch();
    Bits o = msgOf(c.rcu_lane);
    unsigned en = 0;
    for (unsigned k = 0; k != R::kSecs; ++k) {
      const R::LaneSec &s = lm.sec[k];
      if (!s.en) continue;
      en |= 1u << k;
      putSec(o, c.rcu_lane, "sec_opcode", k, ccv::prelim::kWOpcode, s.opcode);
      putSec(o, c.rcu_lane, "sec_owner", k, ccv::kWPhysPos, s.owner);
      for (unsigned i = 0; i != R::kPorts; ++i) {
        putSec(o, c.rcu_lane, "sec_opnd_pos", k * R::kPorts + i, ccv::kWPhysPos, s.pos[i]);
        putSec(o, c.rcu_lane, "sec_opnd_width", k * R::kPorts + i, ccv::kWChwidth, s.w[i]);
        putSec(o, c.rcu_lane, "operand_byp", k * R::kPorts + i, ccv::prov::kWLaneBypSel, s.byp[i]);
      }
      putSec(o, c.rcu_lane, "sec_dst_pos", k, ccv::kWPhysPos, s.dst_pos);
      putSec(o, c.rcu_lane, "sec_dst_width", k, ccv::kWChwidth, s.dst_w);
    }
    put(o, c.rcu_lane, "section_en", en);
    const unsigned olsb = field(c.rcu_lane, "operand").lsb;
    for (unsigned i = 0; i + 1 < R::kPorts; ++i) o.set(olsb + 32 * i, 32, lm.opnd[l][i]);
    put(o, c.rcu_lane, "merge_data", lm.opnd[l][R::kMergePort]);
    put(o, c.rcu_lane, "sec_pred_bit", lm.pred_bit[l]);
    put(o, c.rcu_lane, "sec_pred_data", lm.pred_data[l]);
    return o;
  }

  void onKill(uint32_t mask, unsigned epoch) override { core_.kill(mask, epoch); }
  bool killQuiet(uint32_t) const override { return core_.killQuiet(); }
  bool busy() const override { return !core_.idle(); }

  R::Core core_;
  std::FILE *evlog_ = nullptr;
  unsigned seen_map_ = 0, seen_cmd_ = 0, seen_pca_ = 0;
  bool armed_ = false;
  std::map<uint64_t, uint64_t> lane_tid_;   ///< the lane message's tid, by its results' cycle
};

} // namespace

/// The RCU model (sim/rcu/), behind TI's makeRcu hook (RA-38).
std::unique_ptr<Block> makeRcuModel(int inst, Kernel &k) { return std::make_unique<RcuModel>(inst, k); }

} // namespace skel
} // namespace ccv
