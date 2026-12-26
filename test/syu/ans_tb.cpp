// syu_ans's bench (SYU tab rev 113, S16): syu_ans with 32 slices
// (test/syu/syu_ans_tb.sv) in a closed loop, ans driving every slice's
// credit flops, replays the model's per-cycle trace (sim/syu/syu_core.h
// TraceRec, version 2, from a run that models the ends: `syu-test
// --trace-ends <dir>`, or the block's CCV_SYU_CTX_TRACE with CCV_SYU_ENDS
// on) in lock-step.
//
// The bench plays syu_bar and syu_front as syu_ctx's bench does (each event
// decoded at its source, R1), and ans's other sources from the trace: bar's
// X holding a reserving report and M a timed record, front's take flop (a
// cycle after D's reservation), bar's stage-hold flop, the kill's mask and
// epoch, and each channel's credit on its wire. Every receiver takes its
// payload without a stall (the trace holds none: its can is each end's ok).
//
// Checked each cycle against the model: every send of the four ends (go,
// then the end's valid a cycle later and its payload the cycle after:
// warp, fet_rel's lanes, cru_wait's count), each slice's win against ans's
// (the one slice that clears is ans's winner), the ends' ok, count and
// sent, the slices' can and cxok, M's push (its 0 and count) against the
// model's cruSend, the cru FIFO's entries in order, the reservation,
// cfree, kill_ack and its epoch; and every slice's state, as syu_ctx's
// bench checks it. qsc (S19): the bench drives front's and bar's busy and
// the two landing valids from its own random stream (they reach nothing
// but qsc), and checks qsc against S19's terms as the cycle started.
//
// Usage: tb [--vcd <file>] <trace.syct>...
//        tb --cg <idle|medium|high> <vcd>   (tools/check-cg.py; the traces
//          from $CCV_SYU_TRACE_DIR, else trace/ beside the bench, which
//          test/syu/cg-build.sh writes). idle: reset, then 2000 cycles of
//          nothing. high: every trace back to back, twice. medium: the same,
//          each trace followed by twice its length idle.
// Exit 0 only with no mismatch and every coverage point hit.
#include "Vsyu_ans_tb.h"
#include "verilated.h"
#include "verilated_vcd_c.h"
#include "syu_core.h"

#include <algorithm>
#include <cstdarg>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <dirent.h>
#include <memory>
#include <string>
#include <vector>

using ccv::syu::TraceRec;

namespace {

int g_argc;
char **g_argv;

// CCV_TB_CONTROL=hold: bar holds each kill two cycles, so kill_ack must
// come later than the model's (the control must fail).
const bool g_hold = [] {
  const char *c = std::getenv("CCV_TB_CONTROL");
  return c && !std::strcmp(c, "hold");
}();

struct Cov {
  const char *name;
  uint64_t n = 0;
};
Cov g_cov[] = {{"send_ooe"}, {"send_fet"}, {"send_rau"}, {"send_cancel"}, {"pop_count"}, {"pop_zero"},
               {"push"}, {"push_zero"}, {"fifo_2"}, {"fifo_kill_void"}, {"kill"}, {"kill_ack"},
               {"credit_stall"}, {"rsv_kill_release"}, {"cancel_short"},
               {"two_candidates"}, {"deferred_rel"}, {"qsc"}, {"qsc_wake_bit"}};
enum { kSendOoe, kSendFet, kSendRau, kSendCx, kPopN, kPop0, kPush, kPush0, kFifo2, kFifoKill, kKill, kKillAck,
       kCreditStall, kRsvKill, kCxShort, kTwoCand, kDefRel, kQsc, kQscWake, kNCov };

struct Bench {
  std::unique_ptr<VerilatedContext> ctx{new VerilatedContext};
  std::unique_ptr<Vsyu_ans_tb> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, checked = 0, fails = 0, cycles = 0;
  uint32_t lfsr = 0xace1u;   // qsc's other terms (S19): front's and bar's busy, the landing valids
  unsigned rnd() {           // a bit, set one cycle in eight
    unsigned v = 0;
    for (int i = 0; i != 3; ++i) {
      lfsr = (lfsr >> 1) ^ (-(lfsr & 1u) & 0xb400u);
      v = v << 1 | (lfsr & 1u);
    }
    return v == 7;
  }

  explicit Bench(const char *vcd_path) {
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vsyu_ans_tb>(ctx.get());
    if (vcd_path) {
      vcd = std::make_unique<VerilatedVcdC>();
      dut->trace(vcd.get(), 99);
      vcd->open(vcd_path);
    }
  }
  ~Bench() {
    if (vcd) vcd->close();
    dut->final();
  }
  void half(int clk) {
    dut->syu_core_clk = clk;
    dut->eval();
    if (vcd) vcd->dump(t);
    ++t;
  }
  void zero() {
    auto &d = *dut;
    d.xhit = d.o1hit = d.c1hit = 0;
    d.kv = 0;
    d.mhit = 0, d.mk = d.mid = d.mheld = d.mpar = d.maux = 0;
    d.missue = d.mguard = d.mmet = d.mexp = 0;
    d.o2hit = 0, d.o2op = d.o2sl = 0;
    d.c2hit = 0, d.c2id = d.c2par = d.c2first = d.c2final = 0;
    d.kmask = 0, d.kep = 0;
    d.twhit = d.mwhit = 0;
    d.twl = d.mwl = 0;
    d.xr = d.mt = 0;
    d.frsv = d.fhold = d.bhold = 0;
    d.credit = d.stall = 0;
    d.bv = d.ov = d.fbusy = d.bbusy = 0;
  }
  void reset() {
    zero();
    dut->rst_n = 0;
    for (int i = 0; i != 4; ++i) half(0), half(1);
    dut->rst_n = 1;
    half(0), half(1);   // the reset flop
  }
  void fail(uint64_t cyc, const char *fmt, ...) __attribute__((format(printf, 3, 4)));
};

void Bench::fail(uint64_t cyc, const char *fmt, ...) {
  if (++fails <= 20) {
    std::printf("syu_ans_tb: cycle %llu: ", (unsigned long long)cyc);
    va_list ap;
    va_start(ap, fmt);
    std::vprintf(fmt, ap);
    va_end(ap);
    std::printf("\n");
  }
}

std::vector<TraceRec> load(const std::string &path) {
  std::vector<TraceRec> v;
  std::FILE *f = std::fopen(path.c_str(), "rb");
  if (!f) { std::fprintf(stderr, "syu_ans_tb: cannot open %s\n", path.c_str()); std::exit(2); }
  uint32_t hdr[3];
  if (std::fread(hdr, sizeof hdr, 1, f) != 1 || hdr[0] != ccv::syu::kTraceMagic ||
      hdr[1] != ccv::syu::kTraceVersion || hdr[2] != sizeof(TraceRec)) {
    std::fprintf(stderr, "syu_ans_tb: %s is not a version %u trace of %zu-byte records\n", path.c_str(),
                 ccv::syu::kTraceVersion, sizeof(TraceRec));
    std::exit(2);
  }
  TraceRec r;
  while (std::fread(&r, sizeof r, 1, f) == 1) v.push_back(r);
  std::fclose(f);
  return v;
}


// One trace, from reset.
void replay(Bench &b, const std::vector<TraceRec> &recs, const std::string &name, unsigned idle_x = 0) {
  b.reset();
  if (recs.empty()) return;
  if (!(recs.front().ends & 1u)) {
    std::fprintf(stderr, "syu_ans_tb: %s does not model the ends (syu-test --trace-ends)\n", name.c_str());
    std::exit(2);
  }
  TraceRec state{};   // the model's state at the end of the last cycle run
  uint32_t slots[8] = {};   // front's slot table, as syu_ctx's bench keeps it
  const uint64_t first = recs.front().cycle, last = recs.back().cycle;
  size_t i = 0;
  const uint64_t f0 = b.fails;
  // What each end's port owes: its valid the cycle after go, its payload the
  // cycle after that.
  struct Owed { uint64_t at = ~0ull; uint64_t pay = 0; };
  Owed vowed[4], powed[4][2];   // a payload is owed two cycles on: one per cycle's parity
  bool frsv = false;                     // front's take flop: D reserved last cycle
  unsigned hold_left = 0;                // the control "hold"'s cycles still to drive
  unsigned epoch = 0;
  static const char *const kChName[4] = {"ooe_rel", "fet_rel", "rau_ready", "cru_wait"};
  for (uint64_t cyc = first ? first - 1 : 0; cyc <= last + 4; ++cyc) {
    while (i < recs.size() && recs[i].cycle < cyc) ++i;
    const TraceRec *R = i < recs.size() && recs[i].cycle == cyc ? &recs[i] : nullptr;
    const TraceRec *N = nullptr;
    for (size_t j = R ? i + 1 : i; j < recs.size() && recs[j].cycle <= cyc + 1; ++j)
      if (recs[j].cycle == cyc + 1) N = &recs[j];
    auto &d = *b.dut;
    b.zero();
    if (R) {
      const auto inSlot = [&](unsigned s) {
        uint32_t m = 0;
        for (unsigned c = 0; c != 32; ++c)
          if ((state.flags[c] & 1u) && (state.flags[c] >> 9 & 7u) == s) m |= 1u << c;
        return m;
      };
      const auto changes = [](unsigned k) { return k == 1 || k == 2 || k == 4 || k == 5 || k == 6; };
      d.xhit = R->x_v && changes(R->x_kind) ? 1u << R->x_ctx : 0u;
      if (R->o1_v)
        d.o1hit = R->o1_op == 1 ? R->o1_mask :
                  R->o1_op == 0 ? slots[R->o1_slot & 7u] |
                                  (R->o2_v && R->o2_op == 1 && R->o2_slot == R->o1_slot ? R->o2_mask : 0u) :
                  1u << R->o1_warp;
      d.c1hit = R->c1_v ? inSlot(R->c1_slot) : 0u;
      d.mhit = R->m_v ? 1u << R->m_ctx : 0u;
      d.mk = !R->m_v ? 0u : R->m_kind == 1 ? 1u : R->m_kind == 2 ? 2u : R->m_kind == 4 ? 4u :
             R->m_kind == 5 ? 8u : R->m_kind == 6 ? 16u : 0u;
      d.mid = R->m_id, d.mheld = R->m_held;
      d.mpar = R->m_parity, d.maux = R->m_aux;
      d.missue = R->m_issue, d.mguard = R->m_guard, d.mmet = R->m_met, d.mexp = R->m_expect;
      if (R->o2_v) {
        d.o2hit = R->o2_op == 1 ? R->o2_mask : R->o2_op == 0 ? slots[R->o2_slot & 7u] : 1u << R->o2_warp;
        if (R->o2_op == 1) slots[R->o2_slot & 7u] |= R->o2_mask;
        if (R->o2_op == 0) slots[R->o2_slot & 7u] = 0;
        d.o2op = 1u << R->o2_op;
        d.o2sl = R->o2_slot;
      }
      if (R->c2_v) d.c2hit = inSlot(R->c2_slot);
      d.c2id = R->c2_id, d.c2par = R->c2_parity;
      d.c2first = R->c2_first, d.c2final = R->c2_final;
      d.kmask = R->kill ? R->kill_mask : 0;
      d.kep = R->kill_epoch;
      d.twhit = R->tw_v ? 1u << R->tw_id : 0u;
      d.mwhit = R->mw_v ? 1u << R->mw_id : 0u;
      // ans's other sources: bar's X (a reserving report) and M (a timed record).
      d.xr = R->x_rsv ? 1u << R->x_ctx : 0u;
      d.mt = R->m_v && (R->m_kind == 4 || R->m_kind == 5) ? 1u << R->m_ctx : 0u;
      for (unsigned k = 0; k != 4; ++k) d.credit |= (R->land[k] ? 1u : 0u) << k;
      if (R->kill) { ++g_cov[kKill].n; epoch = R->kill_epoch; hold_left = g_hold ? 2 : 0; }
    }
    d.frsv = frsv;
    d.bhold = state.stage_hold || hold_left;   // the control "hold": bar holds the kill two cycles
    if (hold_left) --hold_left;
    d.kv = N && N->kill;
    // The wake hits' leads (SI-37): ccv_syu's stage 1, the cycle before.
    d.twl = N && N->tw_v ? 1u << N->tw_id : 0u;
    d.mwl = N && N->mw_v ? 1u << N->mw_id : 0u;
    d.bv = b.rnd(), d.ov = b.rnd(), d.fbusy = b.rnd(), d.bbusy = b.rnd();
    b.half(0);
    // qsc after this cycle (S19), from its terms as the cycle starts.
    bool qsc_exp;
    {
      uint32_t sl = d.cfet | d.cooe | d.crdy | d.ccx | d.wdr | d.wdx | d.ev | d.tw | d.mw;
      bool away = false;
      for (unsigned k = 0; k != 4; ++k) away = away || ((d.cnt >> (3 * k)) & 7u) != 4u;
      qsc_exp = !(d.bv || d.ov || d.fbusy || d.bbusy || d.kv || d.kq || d.kpend || d.qv || d.px || d.vld ||
                  away || sl);
      if (qsc_exp && d.qsc) ++g_cov[kQsc].n;
      if (!qsc_exp && !(sl & ~(d.tw | d.mw)) && !(d.bv || d.ov || d.fbusy || d.bbusy || d.kv || d.kq ||
                                                   d.kpend || d.qv || d.px || d.vld || away))
        ++g_cov[kQscWake].n;   // a wake bit alone holds SYU awake
    }
    // ---- As the cycle starts: the ends, the credit flops, the sends ----
    if (R) {
      for (unsigned k = 0; k != 4; ++k) {
        if (R->can[k] != R->e_ok[k])
          b.fail(cyc, "%s: the trace's can %u is not its end's ok %u (a stall: the bench drives none)", kChName[k],
                 R->can[k], R->e_ok[k]);
        if ((d.ok >> k & 1u) != R->e_ok[k] || ((d.cnt >> (3 * k)) & 7u) != R->e_cnt[k] ||
            (d.pv >> k & 1u) != R->e_sent[k])
          b.fail(cyc, "%s's end: ok %u count %u sent %u, the model %u %u %u", kChName[k], d.ok >> k & 1u,
                 unsigned((d.cnt >> (3 * k)) & 7u), d.pv >> k & 1u, R->e_ok[k], R->e_cnt[k], R->e_sent[k]);
        if (k < 3 && (d.can >> k & 1u) != R->can[k])
          b.fail(cyc, "%s: the slices' can %u, the model %u", kChName[k], d.can >> k & 1u, R->can[k]);
      }
      if (d.cxok != R->cancel_ok) b.fail(cyc, "cxok %u, the model %u", d.cxok, R->cancel_ok);
    }
    const uint32_t kh = R && R->kill ? R->kill_mask : 0;
    for (unsigned ch = 0; ch != 4; ++ch) {
      const bool go = d.go >> ch & 1u;
      const uint32_t sw = d.swin[ch];
      bool want = false;
      unsigned warp = 0;
      uint64_t pay = 0;
      if (R && ch < 3 && R->snd_v[ch]) {
        want = true, warp = R->snd_warp[ch];
        pay = ch == 1 ? uint64_t(warp) << 32 | state.pending[warp] : warp;
      } else if (R && ch == 3 && R->pop_v) {
        want = true, warp = R->pop_warp, pay = uint64_t(warp) << 32 | R->pop_val;
        ++g_cov[R->pop_val ? kPopN : kPop0].n;
      } else if (R && ch == 3 && R->snd_v[3]) {
        want = true, warp = R->snd_warp[3], pay = uint64_t(warp) << 32;
      }
      if (go != want)
        b.fail(cyc, "%s: ans %s, the model %s", kChName[ch], go ? "sends" : "does not send", want ? "sends" : "does not");
      // The slice that clears is ans's winner (a pop clears none).
      const bool cancel = ch == 3 && want && !(R && R->pop_v);
      const uint32_t exp_sw = (ch < 3 ? want : cancel) ? 1u << warp : 0u;
      if (sw != exp_sw) b.fail(cyc, "%s: the slices' wins %08x, ans's winner %08x", kChName[ch], sw, exp_sw);
      if (ch == 3 && go && bool(d.pop) != bool(R && R->pop_v))
        b.fail(cyc, "cru_wait: ans %s, the model %s", d.pop ? "pops" : "cancels", R && R->pop_v ? "pops" : "cancels");
      // The port: the valid flop and the payload the end owes.
      const bool v_owed = vowed[ch].at == cyc;
      if (bool(d.pv >> ch & 1u) != v_owed)
        b.fail(cyc, "%s: the port's valid %u, owed %u", kChName[ch], d.pv >> ch & 1u, v_owed);
      Owed &po = powed[ch][cyc & 1];
      if (po.at == cyc) {
        const uint64_t got = ch == 0 ? uint64_t(d.ooe_p) : ch == 1 ? uint64_t(d.fet_p) : ch == 2 ? uint64_t(d.rau_p)
                                                                                         : uint64_t(d.cru_p);
        if (got != po.pay)
          b.fail(cyc, "%s: the port's payload %llx, owed %llx", kChName[ch], (unsigned long long)got,
                 (unsigned long long)po.pay);
      }
      if (want) {
        vowed[ch] = {cyc + 1, 0};
        po = {cyc + 2, pay};   // the same parity: this cycle's owed is checked above
        if (ch < 3 || cancel) ++g_cov[kSendOoe + std::min(ch, 3u)].n;
      }
      // Coverage: a channel held by its credit, two candidates at once.
      if (ch < 3) {
        const uint32_t cand = (ch == 0 ? d.cooe : ch == 1 ? d.cfet : d.crdy) & ~(d.ev | d.wdr | d.wdx | d.tw | d.mw);
        if (cand && !(d.can >> ch & 1u)) ++g_cov[kCreditStall].n;
        if ((d.can >> ch & 1u) && __builtin_popcount(cand) > 1) ++g_cov[kTwoCand].n;
      }
    }
    if ((d.ccx & ~(d.ev | d.wdr | d.wdx | d.tw | d.mw)) && !d.qv && (d.ok >> 3 & 1u) && !d.cxok) ++g_cov[kCxShort].n;
    // M's push, against the model's cruSend.
    {
      const bool want = R && R->push_v, want0 = R && R->push0;
      if (bool(d.push) != want || bool(d.push0) != want0)
        b.fail(cyc, "M's push: ans %u (0 ahead %u), the model %u (%u)", d.push, d.push0, want, want0);
      if (want) ++g_cov[kPush].n;
      if (want0) ++g_cov[kPush0].n;
    }
    // The kill's purge. kill_ack never waits in the model's traces: the kill
    // squashes R to M and clears the masked slices as it acts, and no answer
    // to one is left on its link (syu_ans's no_masked_send); the control
    // "hold" shows the wait on front's and bar's flops is wired.
    if (kh)
      for (unsigned q = 0; q != 9; ++q)
        if ((d.qv >> q & 1u) && (kh >> ((d.qw >> (5 * q)) & 31u) & 1u)) ++g_cov[kFifoKill].n;
    if (d.wdr) ++g_cov[kDefRel].n;
    b.half(1);
    ++b.cycles;
    ++b.checked;
    if (bool(d.qsc) != qsc_exp) b.fail(cyc, "qsc %u, S19's terms %u", d.qsc, qsc_exp);
    // ---- After the cycle: ans's state against the model's ----
    if (R) {
      const bool ack_rise = R->kill_ack && !state.kill_ack;
      if (ack_rise) ++g_cov[kKillAck].n;
      state = *R;
      // The slots in age order (the age matrix: slot i older than j, i < j,
      // at bit 9 i + j), against the model's FIFO in order.
      auto qa = [&](unsigned k) { return (d.qa[k / 32] >> (k % 32)) & 1u; };
      auto older = [&](unsigned i, unsigned j) { return i < j ? qa(9 * i + j) != 0 : qa(9 * j + i) == 0; };
      std::vector<unsigned> slots;
      // The slot sent from last cycle clears this cycle: not the model's.
      for (unsigned q = 0; q != 9; ++q)
        if ((d.qv >> q & 1u) && !(d.px && q == d.pi)) slots.push_back(q);
      std::sort(slots.begin(), slots.end(), [&](unsigned i, unsigned j) { return older(i, j); });
      if (slots.size() != R->q_n)
        b.fail(cyc, "the cru FIFO's valid %03x, the model %u entries", unsigned(d.qv), R->q_n);
      for (unsigned q = 0; q != slots.size() && q != R->q_n; ++q) {
        const unsigned w = (d.qw >> (5 * slots[q])) & 31u;
        const uint32_t v = d.qc[slots[q]];
        if (w != R->q_warp[q] || v != R->q_val[q])
          b.fail(cyc, "the cru FIFO's entry %u (slot %u): context %u count %u, the model %u %u", q, slots[q], w, v,
                 R->q_warp[q], R->q_val[q]);
      }
      if (slots.size() >= 2)
        for (unsigned q = 0; q + 1 != slots.size(); ++q)
          if (!older(slots[q], slots[q + 1]) || older(slots[q + 1], slots[q]))
            b.fail(cyc, "the cru FIFO's age matrix is not an order at slots %u, %u", slots[q], slots[q + 1]);
      if (R->q_n >= 2) ++g_cov[kFifo2].n;
      if (R->rsv_dec_k) ++g_cov[kRsvKill].n;
      if (d.rsv != unsigned(R->rsv - R->rsv_inc))
        b.fail(cyc, "the reservation %u, the model's %u less D's this cycle %u", d.rsv, R->rsv, R->rsv_inc);
      const int cfree = int((d.cfree & 63u) ^ 32u) - 32;   // 6 bits, signed (a 0 queued unreserved)
      if (cfree != R->cru_free + R->rsv_inc)
        b.fail(cyc, "cfree %d, the model's %d with D's reservation this cycle %u back", cfree, R->cru_free,
               R->rsv_inc);
      if (bool(d.kill_ack) != bool(R->kill_ack) || (R->kill_ack && d.kill_ack_epoch != epoch))
        b.fail(cyc, "kill_ack %u epoch %u, the model %u epoch %u", d.kill_ack, d.kill_ack_epoch, R->kill_ack, epoch);
    }
    frsv = R && R->rsv_inc;
    // The slices' state, as syu_ctx's bench checks it.
    for (unsigned c = 0; c != 32; ++c) {
      uint32_t fl = (d.flags[c / 2] >> (c % 2 * 16)) & 0xfffu;
      uint32_t pend = d.pend[c];
      if (d.wdr >> c & 1u) {
        pend = 0;
        if (d.cooe >> c & 1u) fl &= ~(1u << 2);
        if (d.crdy >> c & 1u) fl &= ~(1u << 6);
      }
      if (d.wdx >> c & 1u) fl &= ~((1u << 7) | (1u << 5));
      ++b.checked;
      if (fl != state.flags[c])
        b.fail(cyc, "context %u flags %03x, the model %03x (valid res held armed wp tl rp cp killed; slot<<9)", c,
               fl, unsigned(state.flags[c]));
      if (pend != state.pending[c]) b.fail(cyc, "context %u pending %08x, the model %08x", c, pend, state.pending[c]);
    }
  }
  b.zero();
  for (uint64_t k = 0; k != idle_x * (last + 5 - (first ? first - 1 : 0)); ++k) b.half(0), b.half(1);
  std::printf("syu_ans_tb: %s: %zu records, cycles %llu to %llu, %s\n", name.c_str(), recs.size(),
              (unsigned long long)first, (unsigned long long)last, b.fails == f0 ? "match" : "MISMATCH");
}

std::vector<std::string> traceDir(const char *dir) {
  std::vector<std::string> v;
  if (DIR *d = opendir(dir)) {
    while (dirent *e = readdir(d)) {
      const std::string n = e->d_name;
      // Not activity: an exhaustive sweep (a test named *-sweep, e.g.
      // p13-sweep) and a worst-case bound test (*-bound, e.g. credit-check-bound,
      // which fills every entry to assert a CHECK's bound) check correctness in
      // lock-step, but no workload repeats them.
      if (n.find("-sweep.syct") != std::string::npos || n.find("-bound.syct") != std::string::npos) continue;
      if (n.size() > 5 && n.compare(n.size() - 5, 5, ".syct") == 0) v.push_back(std::string(dir) + "/" + n);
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
  const char *vcd = nullptr, *scen = nullptr;
  std::vector<std::string> traces;
  for (int i = 1; i < argc; ++i) {
    if (!std::strcmp(argv[i], "--vcd") && i + 1 < argc) vcd = argv[++i];
    else if (!std::strcmp(argv[i], "--cg") && i + 1 < argc) {
      scen = argv[++i];
      if (i + 1 < argc) vcd = argv[++i];
    } else if (argv[i][0] != '+') traces.push_back(argv[i]);
  }
  if (scen) {
    const char *env = std::getenv("CCV_SYU_TRACE_DIR");
    std::string dir = env ? env : std::string(argv[0]).substr(0, std::string(argv[0]).find_last_of('/') + 1) + "trace";
    if (dir == "trace" && !env) dir = "./trace";
    traces = std::strcmp(scen, "idle") ? traceDir(dir.c_str()) : std::vector<std::string>();
    if (std::strcmp(scen, "idle") && traces.empty()) {
      std::fprintf(stderr, "syu_ans_tb: --cg %s: no traces in %s\n", scen, dir.c_str());
      return 2;
    }
  }
  Bench b(vcd);
  if (scen && !std::strcmp(scen, "idle")) {
    b.reset();
    for (int i = 0; i != 2000; ++i) b.half(0), b.half(1);
  }
  // high: every trace twice, for check-cg's 1000 counted cycles.
  if (scen && !std::strcmp(scen, "high")) { const auto once = traces; traces.insert(traces.end(), once.begin(), once.end()); }
  for (const auto &p : traces) {
    const auto recs = load(p);
    std::string name = p.substr(p.find_last_of('/') + 1);
    replay(b, recs, name, scen && !std::strcmp(scen, "medium") ? 2 : 0);
  }
  unsigned miss = 0;
  if (!scen) {
    for (unsigned k = 0; k != kNCov; ++k)
      if (!g_cov[k].n) { ++miss; std::printf("syu_ans_tb: coverage %s not hit\n", g_cov[k].name); }
    std::printf("syu_ans_tb: coverage:");
    for (unsigned k = 0; k != kNCov; ++k) std::printf(" %s=%llu", g_cov[k].name, (unsigned long long)g_cov[k].n);
    std::printf("\n");
  }
  const bool ok = !b.fails && !miss;
  std::printf("syu_ans_tb: %zu traces, %llu cycles, %llu checks, %llu mismatches, %u coverage points missed: %s\n",
              traces.size(), (unsigned long long)b.cycles, (unsigned long long)b.checked,
              (unsigned long long)b.fails, miss, ok ? "PASS" : "FAIL");
  return ok ? 0 : 1;
}
