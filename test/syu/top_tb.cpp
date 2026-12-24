// ccv_syu's bench (SYU tab rev 141, S19): the block at its ports
// (test/syu/syu_top_tb.sv), in lock-step with the model's port behaviour,
// read from two traces of one run (`syu-test --trace-top <dir>`: each
// message taken at landing, the ends modelled): the front trace
// (sim/syu/syu_core.h FrontRec: what lands, the kill, the credits each queue
// frees, written every cycle) and the syu_ctx trace (TraceRec: twake,
// mwake, the credits landing on the four outbound wires, the sends and the
// state the fet payload reads, kill_ack).
//
// The ports against the model's cycles (t, a trace cycle):
//   ooe_syu_bar_valid at t     a report lands at t + 1 (the valid leads its
//                              payload a cycle; the payload at t + 1)
//   rau_syu_alloc_valid        likewise, an op
//   kill_valid at t            the kill the model takes at t + 1 (front's kv,
//                              ccv_syu's capture flop); the mask and the
//                              epoch at t + 1, beside the flop
//   cru_twake_valid at t       the twake the slices take at t + 2 (P14's
//                              two stages; the trace's tw_v is stage 2's)
//   dcu_mwake_valid at t       likewise
//   syu_*_credit at t          the model's credit landing at t
//   each inbound _wake at t    its valid at t + CCV_WAKE_LAT (the sender's
//                              rule, exactly: no earlier, so a late wake in
//                              the RTL shows)
// and checked against it:
//   ooe_syu_bar_credit, rau_syu_alloc_credit   the cycle after the take or
//                              void that frees the entry, one a cycle
//   syu_*_valid at t + 1, its payload at t + 2 for a send at t (REG_LATE;
//                              fet_rel's lanes as the cycle of the send
//                              started, cru_wait's count the pop's, 0 a
//                              cancel)
//   kill_ack, kill_ack_epoch   the model's after each cycle
//   ooe_syu_bar_stall, rau_syu_alloc_stall     0
//   every outbound _wake       high in each of the CCV_WAKE_LAT cycles
//                              before each of its valids
//   the absorbing state        qsc high with front's or bar's work in flight
//                              or a slice's wake bit set (syu_top_tb.sv's
//                              absorb_bad) fails
//
// Each trace runs twice, in the two clock modes of S19: CG_CTRL's override
// open, and the gate closing whenever it can (both thresholds 1); both must
// match the model exactly. Before each trace, reset, CG_CTRL's write and,
// once SYU sleeps, a read of STATUS (a CSR read asleep: idle 1).
//
// Controls (test/syu/run-rtl.sh), each of which must fail:
// CCV_MUT_TOP_RAWTWAKE, CCV_MUT_TOP_RAWKILL, CCV_MUT_TOP_NOWAKEO,
// CCV_MUT_TOP_WAKESHORT (in ccv_syu.sv), CCV_MUT_TOP_QSC_NOWAKEBIT (in
// syu_ans.sv), CCV_MUT_NOKILLED (in syu_ctx.sv: syu_top_killed_lag, the
// declared loop's assertion).
//
// Usage: tb [--vcd <file>] <trace dir> | <trace>.syft...   (each .syft with
//        its .syct beside it)
//        tb --cg <idle|medium|high> <vcd>   (tools/check-cg.py; the traces
//          from $CCV_SYU_TRACE_DIR, else trace/ beside the bench): idle:
//          reset, then 2000 cycles of nothing; high: every trace back to
//          back, twice; medium: each followed by twice its length idle. The
//          gate closing mode.
// Exit 0 only with no mismatch and every coverage point hit.
#include "Vsyu_top_tb.h"
#include "verilated.h"
#include "verilated_vcd_c.h"
#include "syu_core.h"

#include <algorithm>
#include <cstdarg>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <dirent.h>
#include <map>
#include <memory>
#include <string>
#include <vector>

using ccv::syu::FrontRec;
using ccv::syu::TraceRec;

namespace {

int g_argc;
char **g_argv;
constexpr int kLat = 4;   // CCV_WAKE_LAT
uint64_t g_lead_fails = 0;   ///< valids whose outbound wake was low within kLat (P14's check)
const char *const kChName[4] = {"syu_ooe_rel", "syu_fet_rel", "syu_rau_ready", "syu_cru_wait"};

struct Cov {
  const char *name;
  uint64_t n;
};
enum {
  kGated, kWakeBar, kWakeOp, kWakeKill, kWakeTw, kWakeMw, kWakeEarly, kSendAsleepWake, kCsrAsleep,
  kSendOoe, kSendFet, kSendRau, kSendCru, kKillAck, kNCov
};
Cov g_cov[kNCov] = {{"gated", 0},          {"wake_bar_asleep", 0}, {"wake_op_asleep", 0},
                    {"wake_kill_asleep", 0}, {"wake_twake_asleep", 0}, {"wake_mwake_asleep", 0},
                    {"wake_in_close", 0},    {"send_after_sleep", 0}, {"csr_read_asleep", 0},
                    {"send_ooe", 0},         {"send_fet", 0},         {"send_rau", 0},
                    {"send_cru", 0},         {"kill_ack", 0}};
// The phase of the close at each asleep wake: cycles since qsc rose (0..7,
// 8 = later), by source: twake, mwake, kill.
uint64_t g_phase[3][9];

struct Owed {
  int64_t at = INT64_MIN;
  uint64_t pay = 0;
};

struct Bench {
  std::unique_ptr<VerilatedContext> ctx{new VerilatedContext};
  std::unique_ptr<Vsyu_top_tb> m;
  std::unique_ptr<VerilatedVcdC> tfp;
  uint64_t t = 0, cycles = 0, checked = 0, fails = 0;
  std::string where;
  unsigned ep_last = 0;   // the last kill's epoch at the port, across traces
  bool ep_any = false;    // a kill has been driven since the bench began
  explicit Bench(const char *vcd) {
    ctx->commandArgs(g_argc, g_argv);
    m.reset(new Vsyu_top_tb(ctx.get()));
    if (vcd) {
      Verilated::traceEverOn(true);
      tfp.reset(new VerilatedVcdC);
      m->trace(tfp.get(), 99);
      tfp->open(vcd);
    }
    zero();
  }
  ~Bench() {
    if (tfp) tfp->close();
    m->final();
  }
  void half(int clk) {
    m->core_clk = clk;
    m->eval();
    if (tfp) tfp->dump(t);
    ++t;
  }
  void zero() {
    m->kill_valid = 0;
    m->kill_warp_mask = rnd32();
    m->kill_epoch = rnd32() & 3u;
    m->dcu_mwake_valid = 0;
    m->dcu_mwake_id = rnd32() & 31u;
    m->cru_twake_valid = 0;
    m->cru_twake_id = rnd32() & 31u;
    m->csr_valid = 0;
    m->csr_req = 0;
    m->ooe_syu_bar_valid = 0;
    for (int i = 0; i != 4; ++i) m->ooe_syu_bar_payload[i] = 0;
    m->ooe_syu_bar_wake = 0;
    m->rau_syu_alloc_valid = 0;
    m->rau_syu_alloc_payload = 0;
    m->rau_syu_alloc_wake = 0;
    m->syu_ooe_rel_credit = m->syu_fet_rel_credit = m->syu_rau_ready_credit = m->syu_cru_wait_credit = 0;
    m->syu_ooe_rel_stall = m->syu_fet_rel_stall = m->syu_rau_ready_stall = m->syu_cru_wait_stall = 0;
  }
  uint32_t lfsr = 0xace1u;
  uint32_t rnd32() {
    uint32_t r = 0;
    for (int i = 0; i != 32; ++i) {
      lfsr = (lfsr >> 1) ^ (-(lfsr & 1u) & 0xb400u);
      r = r << 1 | (lfsr & 1u);
    }
    return r;
  }
  void fail(int64_t cyc, const char *fmt, ...) {
    ++fails;
    if (fails > 20) return;
    char buf[400];
    va_list ap;
    va_start(ap, fmt);
    std::vsnprintf(buf, sizeof buf, fmt, ap);
    va_end(ap);
    std::printf("syu_top_tb: %s cycle %lld: %s\n", where.c_str(), (long long)cyc, buf);
  }
  template <class T> void eq(int64_t cyc, const char *what, T rtl, T model) {
    ++checked;
    if (rtl != model)
      fail(cyc, "%s %llx, the model's %llx", what, (unsigned long long)rtl, (unsigned long long)model);
  }
  // One cycle: inputs already set; checks run between the halves.
  void tick() {
    half(0);
    half(1);
    ++cycles;
  }
  // A CSR access: csr_valid leads the request a cycle; returns the
  // response's data and err, or ~0 with no answer in 8 cycles.
  uint64_t csr(unsigned word, uint32_t wdata, bool we) {
    zero();
    m->csr_valid = 1;
    tick();
    zero();
    m->csr_req = (uint64_t(word & 63u) << 33) | (uint64_t(wdata) << 1) | (we ? 1u : 0u);
    for (int i = 0; i != 8; ++i) {
      half(0);
      const uint64_t rsp = m->csr_rsp;
      const bool cr = m->csr_credit;
      half(1);
      ++cycles;
      zero();
      if (rsp & 1u) {
        if (!cr) fail(-1, "csr_rsp done without csr_credit");
        return rsp >> 1;
      }
    }
    return ~0ull;
  }
};

void setBits(uint32_t *w, unsigned lsb, unsigned width, uint32_t v) {
  for (unsigned b = 0; b != width; ++b) {
    const unsigned p = lsb + b;
    if (v >> b & 1u) w[p / 32] |= 1u << (p % 32);
  }
}
// ccv_ooe_syu_bar_t, LSB first: held, phase_mask, guard, issue, kind, id, slot, warp.
void packBar(Bench &b, const FrontRec &r) {
  uint32_t w[4] = {0, 0, 0, 0};
  setBits(w, 0, 1, r.bl_held);
  setBits(w, 1, 32, r.bl_aux);
  setBits(w, 33, 32, r.bl_guard);
  setBits(w, 65, 32, r.bl_issue);
  setBits(w, 97, 3, r.bl_kind);
  setBits(w, 100, 4, r.bl_id);
  setBits(w, 104, 3, r.bl_slot);
  setBits(w, 107, 5, r.bl_warp);
  for (int i = 0; i != 4; ++i) b.m->ooe_syu_bar_payload[i] = w[i];
}
// ccv_rau_syu_alloc_t, LSB first: last_lanes, warp, warp_mask, op, count, base, slot.
uint64_t packOp(const FrontRec &r) {
  return uint64_t(r.ol_last & 31u) | uint64_t(r.ol_warp & 31u) << 5 | uint64_t(r.ol_mask) << 10 |
         uint64_t(r.ol_op & 3u) << 42 | uint64_t(r.ol_count & 31u) << 44 | uint64_t(r.ol_base & 63u) << 49 |
         uint64_t(r.ol_slot & 7u) << 55;
}

template <class R> std::vector<R> loadRecs(const std::string &p, uint32_t magic, uint32_t version) {
  std::vector<R> v;
  std::FILE *f = std::fopen(p.c_str(), "rb");
  if (!f) {
    std::fprintf(stderr, "syu_top_tb: cannot read %s\n", p.c_str());
    std::exit(2);
  }
  uint32_t hdr[3];
  if (std::fread(hdr, sizeof hdr, 1, f) != 1 || hdr[0] != magic || hdr[1] != version || hdr[2] != sizeof(R)) {
    std::fprintf(stderr, "syu_top_tb: %s: not a trace of this version\n", p.c_str());
    std::fclose(f);
    std::exit(2);
  }
  R r;
  while (std::fread(&r, sizeof r, 1, f) == 1) v.push_back(r);
  std::fclose(f);
  return v;
}

struct Trace {
  std::string name;
  std::vector<FrontRec> f;                 // every cycle, from 0
  std::map<uint64_t, TraceRec> c;          // the cycles written
  size_t n = 0;                            // cycles replayed: up to a model failure or two landings at once
};

Trace loadPair(const std::string &syft) {
  Trace tr;
  tr.name = syft.substr(syft.find_last_of('/') + 1);
  tr.f = loadRecs<FrontRec>(syft, ccv::syu::kFrontMagic, ccv::syu::kFrontVersion);
  const std::string syct = syft.substr(0, syft.size() - 5) + ".syct";
  for (const TraceRec &r : loadRecs<TraceRec>(syct, ccv::syu::kTraceMagic, ccv::syu::kTraceVersion))
    tr.c[r.cycle] = r;
  for (; tr.n != tr.f.size(); ++tr.n) {
    const FrontRec &R = tr.f[tr.n];
    if (R.cycle != tr.n) {
      std::fprintf(stderr, "syu_top_tb: %s: front record %zu is cycle %llu\n", syft.c_str(), tr.n,
                   (unsigned long long)R.cycle);
      std::exit(2);
    }
    if (R.fails || R.multi) break;
  }
  return tr;
}

unsigned g_stopped = 0;
const bool g_ctl_late = false;
// CCV_TB_CONTROL=epoch-norot: no epoch rotation, so a trace's first kill
// repeats the last trace's epoch and the seam check must catch it (SI-37).
bool g_epoch_norot = false;

// One trace in one clock mode. sleep: CG_CTRL = both thresholds 1, override
// 0 (the gate closes whenever it can); else the override open.
void replay(Bench &b, const Trace &tr, bool sleep, unsigned idle_x = 0) {
  b.where = tr.name + (sleep ? " (sleep)" : " (open)");
  const uint64_t f0 = b.fails;
  // Reset.
  b.zero();
  b.m->rst_n = 0;
  for (int i = 0; i != 4; ++i) b.tick();
  b.m->rst_n = 1;
  // Reset leaves every endpoint at cycle 2: the block's stage, then each
  // child's own flop (AR 598, CCV_RST_LAT 2).
  b.tick();
  b.tick();
  // CG_CTRL, then idle until SYU sleeps, then STATUS asleep.
  const uint32_t cg = sleep ? (1u << 16 | 1u << 8) : (1u | 8u << 8 | 16u << 16);
  const uint64_t wr = b.csr(1, cg, true);
  if (wr == ~0ull || (wr >> 32 & 1u)) b.fail(-1, "CG_CTRL's write: no answer or err (%llx)", (unsigned long long)wr);
  bool slept = false;
  for (int i = 0; i != 24; ++i) {
    b.zero();
    b.tick();
    slept = slept || b.m->clk_gated;
  }
  if (sleep != bool(b.m->clk_gated))
    b.fail(-1, "after 24 idle cycles the gate is %s", b.m->clk_gated ? "closed" : "open");
  {
    const bool asleep = b.m->clk_gated;
    const uint64_t st = b.csr(2, 0, false);
    if (st == ~0ull) b.fail(-1, "STATUS: no answer%s", asleep ? " (asleep)" : "");
    else if ((st & 1u) != 1u || (st >> 32 & 1u)) b.fail(-1, "STATUS %llx: idle 0 or err", (unsigned long long)st);
    else if (asleep) ++g_cov[kCsrAsleep].n;
  }
  for (int i = 0; i != 16; ++i) {
    b.zero();
    b.tick();
  }
  // The trace, with the leads of its first cycles before it (t < 0).
  const int64_t n = int64_t(tr.n);
  auto F = [&](int64_t t) -> const FrontRec * { return t >= 0 && t < n ? &tr.f[size_t(t)] : nullptr; };
  auto C = [&](int64_t t) -> const TraceRec * {
    if (t < 0 || t >= n) return nullptr;
    auto it = tr.c.find(uint64_t(t));
    return it == tr.c.end() ? nullptr : &it->second;
  };
  TraceRec state{};   // the model's state after the last written cycle
  unsigned owed_b = 0, owed_o = 0, prel_b = 0, prel_o = 0;
  Owed vowed[4], powed[4][2];
  unsigned epoch = 0;
  bool ack = false;
  // kill_epoch's contract: each kill's epoch differs from the last one's
  // (RAU's count), and RAU is not reset between kernels. The traces are
  // the model's tests, each from its own reset, so most of them start at
  // epoch 1. The bench rotates each trace's epochs by one offset, so the
  // trace's first kill follows the last trace's, and checks kill_ack_epoch
  // through the same offset. Only the epoch's value changes, never when a
  // kill lands (SI-37; CG-3's scenarios are checked traffic).
  unsigned ep_off = 0;
  for (size_t i = 0; i != tr.n; ++i)
    if (tr.f[i].kill) { ep_off = (b.ep_last + 1u - tr.f[i].kill_epoch) & 3u; break; }
  if (g_epoch_norot) ep_off = 0;
  std::vector<uint8_t> wk[4], vl[4];   // the outbound wakes and valids, a cycle each
  int64_t qsc_rose = -1000;
  bool qsc_last = false;
  bool asl = false;     // the gate closed since the last outbound valid (send_after_sleep)
  const int64_t tail = 12;
  for (int64_t t = -kLat - 1; t < n + tail; ++t) {
    const FrontRec *R = F(t), *R1 = F(t + 1);
    const TraceRec *T = C(t), *T2 = C(t + 2);
    b.zero();
    // ---- The inputs ----
    b.m->ooe_syu_bar_valid = R1 && R1->bl_v;
    b.m->rau_syu_alloc_valid = R1 && R1->ol_v;
    if (R && R->bl_v) packBar(b, *R);
    if (R && R->ol_v) b.m->rau_syu_alloc_payload = packOp(*R);
    const FrontRec *W = F(t + kLat + 1);
    b.m->ooe_syu_bar_wake = W && W->bl_v;
    b.m->rau_syu_alloc_wake = W && W->ol_v;
    b.m->kill_valid = R1 && R1->kill;
    if (R && R->kill) {
      b.m->kill_warp_mask = R->kill_mask;
      b.m->kill_epoch = (R->kill_epoch + ep_off) & 3u;
      // The contract, across the traces' seams as within one (SA, re:SI-37).
      if (b.ep_any && b.m->kill_epoch == b.ep_last)
        b.fail(t, "a kill at epoch %u, the last kill's epoch", b.m->kill_epoch);
      b.ep_last = b.m->kill_epoch, b.ep_any = true;
    }
    if (T2 && T2->tw_v) b.m->cru_twake_valid = 1, b.m->cru_twake_id = T2->tw_id;
    if (T2 && T2->mw_v) b.m->dcu_mwake_valid = 1, b.m->dcu_mwake_id = T2->mw_id;
    if (T) {
      b.m->syu_ooe_rel_credit = T->land[0];
      b.m->syu_fet_rel_credit = T->land[1];
      b.m->syu_rau_ready_credit = T->land[2];
      b.m->syu_cru_wait_credit = T->land[3];
    }
    b.half(0);
    // ---- Coverage: what lands on a sleeping SYU ----
    const bool gated = b.m->clk_gated;
    if (gated) ++g_cov[kGated].n;
    asl = asl || gated;
    const bool q = b.m->qsc;
    if (q && !qsc_last) qsc_rose = t;
    qsc_last = q;
    if (q) {
      const unsigned ph = unsigned(std::min<int64_t>(t - qsc_rose, 8));
      const bool tw = b.m->cru_twake_valid, mw = b.m->dcu_mwake_valid, kv = b.m->kill_valid;
      if (tw) ++g_phase[0][ph];
      if (mw) ++g_phase[1][ph];
      if (kv) ++g_phase[2][ph];
      if (gated) {
        if (b.m->ooe_syu_bar_wake) ++g_cov[kWakeBar].n;
        if (b.m->rau_syu_alloc_wake) ++g_cov[kWakeOp].n;
        if (kv) ++g_cov[kWakeKill].n;
        if (tw) ++g_cov[kWakeTw].n;
        if (mw) ++g_cov[kWakeMw].n;
      } else if (tw || mw || kv || b.m->ooe_syu_bar_wake || b.m->rau_syu_alloc_wake) {
        ++g_cov[kWakeEarly].n;   // quiesced, the gate not yet closed
      }
    }
    // ---- The ports, as the cycle starts ----
    if (b.m->absorb_bad) b.fail(t, "qsc high with front's or bar's work in flight or a wake bit set (the absorbing state)");
    b.eq<unsigned>(t, "ooe_syu_bar_stall", b.m->ooe_syu_bar_stall, 0);
    b.eq<unsigned>(t, "rau_syu_alloc_stall", b.m->rau_syu_alloc_stall, 0);
    {
      const unsigned tb = owed_b + prel_b, to = owed_o + prel_o;
      b.eq<unsigned>(t, "ooe_syu_bar_credit", b.m->ooe_syu_bar_credit, tb != 0);
      b.eq<unsigned>(t, "rau_syu_alloc_credit", b.m->rau_syu_alloc_credit, to != 0);
      owed_b = tb - (tb != 0);
      owed_o = to - (to != 0);
      prel_b = R ? R->bar_rel : 0;
      prel_o = R ? R->op_rel : 0;
    }
    if (T && T->kill) epoch = (T->kill_epoch + ep_off) & 3u;
    for (unsigned ch = 0; ch != 4; ++ch) {
      const bool v = ch == 0 ? b.m->syu_ooe_rel_valid : ch == 1 ? b.m->syu_fet_rel_valid
                     : ch == 2 ? b.m->syu_rau_ready_valid : b.m->syu_cru_wait_valid;
      const bool w = ch == 0 ? b.m->syu_ooe_rel_wake : ch == 1 ? b.m->syu_fet_rel_wake
                     : ch == 2 ? b.m->syu_rau_ready_wake : b.m->syu_cru_wait_wake;
      wk[ch].push_back(w);
      vl[ch].push_back(v);
      if (v && asl) ++g_cov[kSendAsleepWake].n, asl = false;
      if (v != (vowed[ch].at == t))
        b.fail(t, "%s_valid %u, the model %u", kChName[ch], v, vowed[ch].at == t);
      Owed &po = powed[ch][size_t(t) & 1u];
      if (po.at == t) {
        const uint64_t got = ch == 0 ? uint64_t(b.m->syu_ooe_rel_payload) : ch == 1 ? uint64_t(b.m->syu_fet_rel_payload)
                             : ch == 2 ? uint64_t(b.m->syu_rau_ready_payload) : uint64_t(b.m->syu_cru_wait_payload);
        if (got != po.pay)
          b.fail(t, "%s_payload %llx, the model %llx", kChName[ch], (unsigned long long)got, (unsigned long long)po.pay);
        ++b.checked;
      }
      bool want = false;
      uint64_t pay = 0;
      if (T && ch < 3 && T->snd_v[ch]) {
        const unsigned warp = T->snd_warp[ch];
        want = true;
        pay = ch == 1 ? uint64_t(warp) << 32 | state.pending[warp] : warp;
      } else if (T && ch == 3 && T->pop_v) {
        want = true, pay = uint64_t(T->pop_warp) << 32 | T->pop_val;
      } else if (T && ch == 3 && T->snd_v[3]) {
        want = true, pay = uint64_t(T->snd_warp[3]) << 32;
      }
      if (want) {
        vowed[ch] = {t + 1, 0};
        po = {t + 2, pay};
        ++g_cov[kSendOoe + ch].n;
      }
    }
    b.half(1);
    ++b.cycles;
    // ---- After the cycle ----
    if (T) {
      if (T->kill_ack && !state.kill_ack) ++g_cov[kKillAck].n;
      state = *T;
    }
    if (t >= 0 && t < n) {
      if (bool(b.m->kill_ack) != bool(state.kill_ack) || (state.kill_ack && b.m->kill_ack_epoch != epoch))
        b.fail(t, "kill_ack %u epoch %u, the model %u epoch %u", b.m->kill_ack, b.m->kill_ack_epoch,
               state.kill_ack, epoch);
      ++b.checked;
    }
    (void)ack;
  }
  // The outbound wakes: high in each of the CCV_WAKE_LAT cycles before each valid.
  for (unsigned ch = 0; ch != 4; ++ch)
    for (size_t i = 0; i != vl[ch].size(); ++i) {
      if (!vl[ch][i]) continue;
      bool after_sleep = false;
      for (int k = 1; k <= kLat; ++k) {
        if (i < size_t(k)) break;
        ++b.checked;
        if (!wk[ch][i - size_t(k)]) {
          ++g_lead_fails;
          b.fail(int64_t(i) - kLat - 1, "%s_valid with %s_wake low %d cycles before it", kChName[ch], kChName[ch], k);
          break;
        }
      }
      (void)after_sleep;
    }
  if (tr.n != tr.f.size()) ++g_stopped;
  if (b.fails != f0) std::printf("syu_top_tb: %s: FAIL\n", b.where.c_str());
  // --cg medium: the trace, then twice its length idle.
  for (uint64_t k = 0; k != idle_x * uint64_t(n + tail); ++k) {
    b.zero();
    b.tick();
  }
}

std::vector<std::string> listTraces(const std::string &dir) {
  std::vector<std::string> v;
  if (DIR *d = opendir(dir.c_str())) {
    while (dirent *e = readdir(d)) {
      const std::string n = e->d_name;
      if (n.size() > 5 && n.compare(n.size() - 5, 5, ".syft") == 0) v.push_back(dir + "/" + n);
    }
    closedir(d);
  }
  std::sort(v.begin(), v.end());
  return v;
}

}  // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  g_argv = argv;
  if (const char *c = std::getenv("CCV_TB_CONTROL")) g_epoch_norot = !std::strcmp(c, "epoch-norot");
  const char *vcd = nullptr, *scen = nullptr;
  int a = 1;
  if (a + 1 < argc && !std::strcmp(argv[a], "--vcd")) vcd = argv[a + 1], a += 2;
  else if (a + 1 < argc && !std::strcmp(argv[a], "--cg")) {
    scen = argv[a + 1], a += 2;
    if (a < argc) vcd = argv[a++];
  }
  const bool idle = scen && !std::strcmp(scen, "idle");
  std::vector<std::string> files;
  if (scen) {
    if (std::strcmp(scen, "idle") && std::strcmp(scen, "medium") && std::strcmp(scen, "high")) {
      std::fprintf(stderr, "syu_top_tb: --cg %s: not idle, medium or high\n", scen);
      return 2;
    }
    const char *env = std::getenv("CCV_SYU_TRACE_DIR");
    const std::string self = argv[0], here = self.find('/') == std::string::npos ? "." : self.substr(0, self.find_last_of('/'));
    if (!idle) files = listTraces(env ? std::string(env) : here + "/trace");
    if (!idle && files.empty()) {
      std::fprintf(stderr, "syu_top_tb: --cg %s: no traces\n", scen);
      return 2;
    }
    if (!std::strcmp(scen, "high")) { const auto once = files; files.insert(files.end(), once.begin(), once.end()); }
  } else {
    for (; a < argc; ++a) {
      const std::string p = argv[a];
      if (p.size() > 5 && p.compare(p.size() - 5, 5, ".syft") == 0) files.push_back(p);
      else for (const std::string &f : listTraces(p)) files.push_back(f);
    }
    if (files.empty()) {
      std::fprintf(stderr, "usage: tb [--vcd <file>] <trace dir> | <trace>.syft...\n");
      return 2;
    }
  }
  Bench b(vcd);
  if (idle) {
    // Reset, the gate-closing CG_CTRL, then 2000 cycles of nothing.
    b.zero();
    b.m->rst_n = 0;
    for (int i = 0; i != 4; ++i) b.tick();
    b.m->rst_n = 1;
    b.tick();
    b.tick();
    const uint64_t wr = b.csr(1, 1u << 16 | 1u << 8, true);
    if (wr == ~0ull || (wr >> 32 & 1u)) b.fail(-1, "CG_CTRL's write: no answer or err (%llx)", (unsigned long long)wr);
    for (int i = 0; i != 2000; ++i) {
      b.zero();
      b.tick();
    }
  }
  uint64_t tcyc = 0;
  for (const std::string &f : files) {
    const Trace tr = loadPair(f);
    tcyc += tr.n;
    if (scen) {
      replay(b, tr, true, !std::strcmp(scen, "medium") ? 2 : 0);
      continue;
    }
    replay(b, tr, false);
    replay(b, tr, true);
  }
  unsigned missed = 0;
  for (const Cov &c : g_cov)
    if (!c.n && !scen) {
      std::printf("syu_top_tb: coverage %s: not reached\n", c.name);
      ++missed;
    }
  std::printf("syu_top_tb: phase of the close at an asleep wake (twake, mwake, kill):");
  for (int s = 0; s != 3; ++s) {
    std::printf(" [");
    for (int p = 0; p != 9; ++p) std::printf("%s%llu", p ? " " : "", (unsigned long long)g_phase[s][p]);
    std::printf("]");
  }
  std::printf("\n");
  std::printf("syu_top_tb: %llu valids with their outbound wake low within CCV_WAKE_LAT (the lead, P14)\n",
              (unsigned long long)g_lead_fails);
  std::printf("syu_top_tb: %zu traces (%u stopped early), %llu trace cycles, %llu bench cycles, %llu checks, %llu "
              "mismatches, %u coverage points missed: %s\n",
              files.size(), g_stopped, (unsigned long long)tcyc, (unsigned long long)b.cycles,
              (unsigned long long)b.checked, (unsigned long long)b.fails, missed,
              b.fails || missed ? "FAIL" : "PASS");
  return b.fails || missed ? 1 : 0;
}
