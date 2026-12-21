//===-- syu_block.cpp - the SYU model at the swap boundary ------------------===//
//
// Unpacks SYU's receivers, the kill and the wake sidebands into syu::Core's
// structs and packs its sends back. The core holds every structure, timing
// and decision; this file reads only SYU's own receivers and fabric ends and
// writes only its own senders (stub.h). The oracle is never read here: the
// kernel's barrier count check (Kernel::barCompleted, TI-872) is fed from the
// core's completions, as the stub feeds it.
//
// The receivers return a credit when the core takes a message into D, not
// when this file moves it into the core's queue (creditAtRelease): the
// queues are the receivers' CCV_CREDIT_DEPTH entries, the op queue of S7.
//
// Environment:
//   CCV_SYU_CRU=1     (the default) timed waits go to CRU on
//                     ccv_syu_cru_wait, and cru_twake releases them (PF-63;
//                     the CRU stub's deadlines, TI-877; RAU's restore of a
//                     demoted waiter, TI-888, TI-899). =0: no CRU, timed and
//                     monitored waits return at once (Knobs::cru).
//   CCV_SYU_STATS=1   S13's reported figures on stderr at the end.
//   CCV_SYU_CTX_TRACE=<file>  the syu_ctx lock-step trace (syu::TraceRec;
//                     test/syu/ctx_tb.cpp replays it into the RTL slices).
// CCV_SYU_IMPL=model selects this file (makeImpl, kernel.cpp; TI-872).
//===----------------------------------------------------------------------===//
#include "stub.h"
#include "syu_core.h"

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <memory>
#include <string>

namespace ccv {
namespace skel {
namespace {

namespace S = ccv::syu;

unsigned envu(const char *n, unsigned d) {
  const char *v = std::getenv(n);
  return v && *v ? unsigned(std::strtoul(v, nullptr, 0)) : d;
}

class SyuModel : public Stub {
  Sender *sender(unsigned chan) {
    for (const Out &o : outs)
      if (o.ci->chan == chan && o.slot == 0) return o.tx;
    return nullptr;
  }
  const bool ends_ = envu("CCV_SYU_ENDS", 1) != 0;

public:
  SyuModel(int inst, Kernel &k)
      : Stub(inst, k), cru_(chanId("ccv_syu_cru_wait")),
        core_(knobs(k), S::Hooks{[this](const char *b) { hit(b); },
                                 [this](const std::string &f) { k_.fail("%s", f.c_str()); },
                                 [this](unsigned w, unsigned id) {
                                   k_.hit("bar_complete");   // the stub's bin
                                   k_.barCompleted(w, id);
                                 }}) {
    if (const char *t = std::getenv("CCV_SYU_CTX_TRACE"); t && *t) {
      trace_ = std::fopen(t, "wb");
      if (!trace_) k_.fail("syu: cannot write CCV_SYU_CTX_TRACE %s", t);
      core_.setTrace(trace_);
    }
  }
  /// The model's bins, and the stub's name for the same event beside each,
  /// so check-kernel's COVER counts read the same in either block.
  void hit(const char *b) {
    k_.hit(b);
    static const char *const kStub[][2] = {
        {"syu_arrive", "bar_arrive"},
        {"syu_wait_never_arrived", "bar_wait_unarrived"},
        {"syu_wait_guard_false", "bar_wait_guard_false"},
    };
    for (const auto &m : kStub)
      if (!std::strcmp(b, m[0])) k_.hit(m[1]);
  }
  ~SyuModel() override {
    if (trace_) std::fclose(trace_);
    if (!envu("CCV_SYU_STATS", 0)) return;
    const S::Stats &s = core_.stats();
    std::fprintf(stderr,
                 "SYUSTATS cycles=%llu idle=%llu reports=%llu ops=%llu completions=%llu "
                 "d_hold_counted=%llu d_hold_check=%llu d_hold_op=%llu d_hold_cru=%llu d_hold_peak=%llu "
                 "d_hold_check_peak=%llu op_wait_peak=%llu bar_wait_peak=%llu check_wait_peak=%llu drain_yield=%llu x_hold_mcw=%llu "
                 "pending_ctx_peak=%llu pending_lanes_peak=%llu answer_lat_max=%llu "
                 "answer_lat_avg=%.2f tail_max=%llu kill_ack_max=%llu "
                 "sent_ooe=%llu sent_fet=%llu sent_rau=%llu sent_cru=%llu "
                 "p5_wait_ooe=%llu p5_wait_fet=%llu p5_wait_rau=%llu p5_wait_cru=%llu p5_wait_max=%llu "
                 "flops=%u area_rf_bits=%u\n",
                 (unsigned long long)s.cycles, (unsigned long long)s.idle_cycles,
                 (unsigned long long)s.reports, (unsigned long long)s.ops,
                 (unsigned long long)s.completions, (unsigned long long)s.d_hold_counted,
                 (unsigned long long)s.d_hold_check,
                 (unsigned long long)s.d_hold_op, (unsigned long long)s.d_hold_cru,
                 (unsigned long long)s.d_hold_peak, (unsigned long long)s.d_hold_check_peak,
                 (unsigned long long)s.op_wait_peak, (unsigned long long)s.bar_wait_peak,
                 (unsigned long long)s.check_wait_peak, (unsigned long long)s.drain_yield,
                 (unsigned long long)s.x_hold_mcw,
                 (unsigned long long)s.pending_peak,
                 (unsigned long long)s.pending_lanes_peak, (unsigned long long)s.answer_lat_max,
                 s.answer_lat_n ? double(s.answer_lat_sum) / double(s.answer_lat_n) : 0.0,
                 (unsigned long long)s.tail_max, (unsigned long long)s.kill_ack_max,
                 (unsigned long long)s.sent[S::kOoeRel], (unsigned long long)s.sent[S::kFetRel],
                 (unsigned long long)s.sent[S::kRauReady], (unsigned long long)s.sent[S::kCruWait],
                 (unsigned long long)s.p5_wait[S::kOoeRel], (unsigned long long)s.p5_wait[S::kFetRel],
                 (unsigned long long)s.p5_wait[S::kRauReady], (unsigned long long)s.p5_wait[S::kCruWait],
                 (unsigned long long)s.p5_wait_max,
                 S::Core::flopCount(), S::Core::areaRfBits());
  }
  const char *kind() const override { return "syu"; }

private:
  /// S17 (P6): whether a receiving end holds the boundary flop (bnd_rx).
  static unsigned bndRx(unsigned chan) {
    for (const ChanInst &ci : kChanInsts)
      if (ci.chan == chan) return ci.bnd_rx;
    return 0;
  }
  static S::Knobs knobs(const Kernel &k) {
    S::Knobs n;
    n.brk = k.brk;
    n.cru = envu("CCV_SYU_CRU", 1) != 0;
    n.p5 = envu("CCV_SYU_P5", 1) != 0;
    n.p7 = envu("CCV_SYU_P7", 1) != 0;
    n.p10 = envu("CCV_SYU_P10", 1) != 0;
    n.p9 = envu("CCV_SYU_P9", 1) != 0;
    n.p12 = envu("CCV_SYU_P12", 1) != 0;
    n.p13 = envu("CCV_SYU_P13", 1) != 0;
    n.p13_hold = envu("CCV_SYU_P13_H", 3);
    n.p14 = envu("CCV_SYU_P14", 1) != 0;
    n.p8 = envu("CCV_SYU_P8", 1) != 0;
    n.bnd_bar = bndRx(chanId("ccv_ooe_syu_bar"));
    n.bnd_op = bndRx(chanId("ccv_rau_syu_alloc"));
    return n;
  }

  void onKill(uint32_t mask, unsigned epoch) override {
    kill_ = true;
    kill_mask_ = mask;
    kill_epoch_ = epoch;
  }
  bool killQuiet(uint32_t) const override { return core_.killAcked(); }
  bool busy() const override { return core_.busy(); }

  void work() override {
    const Ch &c = ch();
    if (!started_) {
      creditAtRelease(c.ooe_syu);
      creditAtRelease(c.rau_syu);
      started_ = true;
    }
    while (has(c.ooe_syu, 0)) {
      const Receiver::Msg rm = take(c.ooe_syu, 0);
      const Bits &m = rm.payload;
      S::Report r;
      r.warp = unsigned(get(m, c.ooe_syu, "warp_id"));
      r.slot = unsigned(get(m, c.ooe_syu, "cta_slot"));
      r.id = unsigned(get(m, c.ooe_syu, "barrier_id"));
      r.kind = unsigned(get(m, c.ooe_syu, "bar_kind"));
      r.issue = uint32_t(get(m, c.ooe_syu, "issue_mask"));
      r.guard = uint32_t(get(m, c.ooe_syu, "guard_mask"));
      r.aux = uint32_t(get(m, c.ooe_syu, "phase_mask"));
      r.held = get(m, c.ooe_syu, "held") != 0;
      r.arrived = rm.arrived;
      core_.pushReport(r);
    }
    while (has(c.rau_syu, 0)) {
      const Receiver::Msg rm = take(c.rau_syu, 0);
      const Bits &m = rm.payload;
      S::AllocOp o;
      o.op = unsigned(get(m, c.rau_syu, "syu_alloc_op"));
      o.slot = unsigned(get(m, c.rau_syu, "cta_slot"));
      o.base = unsigned(get(m, c.rau_syu, "barrier_base"));
      o.count = unsigned(get(m, c.rau_syu, "barrier_count"));
      o.warp_mask = uint32_t(get(m, c.rau_syu, "warp_mask"));
      o.warp = unsigned(get(m, c.rau_syu, "warp_id"));
      o.last_lanes = unsigned(get(m, c.rau_syu, "last_lanes"));
      o.arrived = rm.arrived;
      core_.pushOp(o);
    }
    S::Inputs in;
    in.twake = fabIn("cru_twake_valid") != 0;
    in.twake_id = unsigned(fabIn("cru_twake_id"));
    in.mwake = fabIn("dcu_mwake_valid") != 0;
    in.mwake_id = unsigned(fabIn("dcu_mwake_id"));
    in.kill = kill_;
    in.kill_mask = kill_mask_;
    in.kill_epoch = kill_epoch_;
    kill_ = false;
    in.can[S::kOoeRel] = can(c.syu_ooe, 0);
    in.can[S::kFetRel] = can(c.syu_fet, 0);
    in.can[S::kRauReady] = can(c.syu_rau, 0);
    in.can[S::kCruWait] = can(cru_, 0);
    in.cru_credits = credits(cru_, 0);
    // S16's ends (Inputs::ends): the core models each REG_LATE end from the
    // wire's credit; can() stays the sender's own limit (avail).
    // CCV_SYU_ENDS=0 drives can directly, for a cycle comparison.
    if (ends_) {
      in.ends = true;
      in.avail = in.can;
      const unsigned ch[S::kChans] = {c.syu_ooe, c.syu_fet, c.syu_rau, cru_};
      for (unsigned k = 0; k != S::kChans; ++k) {
        const Sender *tx = sender(ch[k]);
        in.land[k] = tx && tx->creditLanding();
      }
    }
    for (const S::Send &s : core_.cycle(now_, in)) {
      const uint64_t tid = makeUid(IdClass::kNone, 0);
      switch (s.chan) {
      case S::kOoeRel: {
        Bits r = msgOf(c.syu_ooe);
        put(r, c.syu_ooe, "warp_id", s.warp);
        send(c.syu_ooe, 0, r, tid);
        k_.hit("bar_release");
        break;
      }
      case S::kFetRel: {
        Bits r = msgOf(c.syu_fet);
        put(r, c.syu_fet, "warp_id", s.warp);
        put(r, c.syu_fet, "lane_mask", s.value);
        send(c.syu_fet, 0, r, tid);
        k_.hit("bar_release");
        break;
      }
      case S::kRauReady: {
        Bits r = msgOf(c.syu_rau);
        put(r, c.syu_rau, "warp_id", s.warp);
        send(c.syu_rau, 0, r, tid);
        k_.hit("bar_ready");
        break;
      }
      case S::kCruWait: {
        Bits r = msgOf(cru_);
        put(r, cru_, "warp_id", s.warp);
        put(r, cru_, "wait_count", s.value);
        send(cru_, 0, r, tid);
        break;
      }
      default: break;
      }
    }
    // A message's credit is released the cycle after D takes it or the
    // kill voids it: syu_front releases from a flop of the count, since
    // cr_dst's release pins arrive by 8 NGD and D's take cannot (SI-17).
    for (unsigned i = 0; i != rel_bar_; ++i) release(c.ooe_syu, 0);
    for (unsigned i = 0; i != rel_op_; ++i) release(c.rau_syu, 0);
    rel_bar_ = core_.barTaken();
    rel_op_ = core_.opTaken();
  }

  const unsigned cru_;
  S::Core core_;
  std::FILE *trace_ = nullptr;
  unsigned rel_bar_ = 0, rel_op_ = 0;   // last cycle's takes and voids, released now
  bool started_ = false, kill_ = false;
  uint32_t kill_mask_ = 0;
  unsigned kill_epoch_ = 0;
};

} // namespace

std::unique_ptr<Block> makeSyuModel(int inst, Kernel &k) {
  return std::make_unique<SyuModel>(inst, k);
}

} // namespace skel
} // namespace ccv
