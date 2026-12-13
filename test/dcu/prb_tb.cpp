//===-- prb_tb.cpp - dcu_prb bench: the probe buffers ----------------------===//
//
// Plays MLC (probes under ccv_mlc_dcu_probe's 4 credits and 2-bit req_ids,
// each line unique while in flight; the ack channel's credits back after a
// random delay), every bank's dcu_mshr (the look's answer a cycle on: a
// queue, an entry sent, a writeback cancelled or already sent, a wait for a
// fill's write, then that write's pulse at the look's own cycle or later),
// dcu_wb (its two buffers, marked as a probe's on a cancel or a dirty read,
// freed by the ack's payload) and the banks (the offer taken after a random
// delay, the done's lead and its buffer a cycle on; a dirty line's data
// into a free dcu_wb buffer first).
//
// Checks, against a value model of the DCU model's probes (probeStart,
// probeServe, the ack's launch): every look is of a probe that needs one,
// its line and buffer; every offer is one hot by the line's bank, with the
// probe's buffer, line and kind, held until its take; every probe is acked
// exactly once, in the order the probes finished (a probe finished in an
// earlier cycle is never acked after a later one), its ack and data those
// of the dcu_wb buffer marked as its own (or 0 and zeros), apb its buffer,
// the probe's credit back (pcr) with the payload and only then; the ack's
// valid only with a credit; pr high exactly while a probe is held; and
// every probe acked within a bound, and looked within a bound of needing
// a look (a re-look lost after a wait fails it).
//
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py): idle is reset and no probe; medium a probe about
// one cycle in twenty; high a probe whenever a credit allows, with long
// bank holds as a probe's queue wait.
// --control <nodirty|fixed|nofw> labels the control builds
// (CCV_CTL_PRB_NODIRTY, CCV_CTL_PRB_FIXED, CCV_CTL_PRB_NOFW), which must
// fail.
//===----------------------------------------------------------------------===//
#include "Vdcu_prb.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include <array>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <deque>
#include <map>
#include <memory>
#include <random>
#include <set>
#include <string>
#include <vector>

namespace {

constexpr unsigned kNBK = 8, kNP = 4, kNCR = 4, kNWB = 2, kWords = 32;   // 1024 bits
constexpr uint64_t kLineMask = (uint64_t(1) << 41) - 1;
constexpr uint64_t kBound = 600;
constexpr uint64_t kLookBound = 4 + 2 * 2 * (kNP - 1) + 2;   // a probe acked within this many cycles of its valid

int g_argc;
char **g_argv;

using Line = std::array<uint32_t, kWords>;

struct Gen {
  std::mt19937_64 r;
  explicit Gen(uint64_t s) : r(s) {}
  unsigned below(unsigned n) { return unsigned(r() % n); }
  bool pct(unsigned p) { return below(100) < p; }
};

// A probe, as MLC and the bench's models see it.
struct Probe {
  enum S { Land, NeedLook, Looking, Waiting, Queued, Offered, InBank, Done, Acking } s = Land;
  unsigned rid = 0, buf = 0;
  bool buf_known = false;
  uint64_t line = 0;
  bool inv = false;
  uint64_t sent = 0;          // its valid's cycle
  uint64_t fin = 0;           // the cycle it finished
  uint64_t fw = UINT64_MAX;   // a wait's fill write, its cycle
  uint64_t need = 0;          // the cycle it last came to need a look
  unsigned waits = 0;
  int wbk = -1;               // the dcu_wb buffer marked as its own
  unsigned bank() const { return unsigned(line & (kNBK - 1)); }
};

struct Wb {
  bool own = false;
  unsigned pid = 0;     // the probe's buffer
  int probe = -1;       // the bench's probe index
  Line d{};
};

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vdcu_prb> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;

  explicit Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vdcu_prb>(ctx.get());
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
  void eval() {
    dut->eval();
    if (vcd) vcd->dump(t);
    t += 5;
  }
  void edge() {
    dut->dcu_core_clk = 0;
    eval();
    dut->dcu_core_clk = 1;
    eval();
    ++cyc;
  }
  void fail(const std::string &what) {
    if (++fails <= 20) std::fprintf(stderr, "prb: cycle %llu: %s\n", (unsigned long long)cyc, what.c_str());
  }
  void chk(bool ok, const std::string &what) {
    ++checked;
    if (!ok) fail(what);
  }
  void zero() {
    dut->pv_cc03h = 0;
    dut->prid_cc04h = 0;
    dut->pl_cc04h = 0;
    dut->pinv_cc04h = 0;
    dut->mm_cc04h = dut->mev_cc04h = dut->mwt_cc04h = 0;
    dut->fwd_cc04h = 0;
    dut->qtk_cc04h = 0;
    dut->dl_cc04h = 0;
    dut->qdv_cc04h = 0;
    dut->qdid_cc04h = 0;
    dut->wpo_cc05h = 0;
    dut->wpi_cc05h = 0;
    for (unsigned w = 0; w < kNWB * kWords; ++w) dut->wd_cc05h[w] = 0;
    dut->acr_cc04h = 0;
  }
  void reset() {
    zero();
    dut->rst_n = 0;
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();   // the flopped reset releases a cycle on (RST-1)
  }
};

int run(const std::string &scenario, const char *vcd, const std::string &ctl, uint64_t seed) {
  const bool rnd = scenario.empty();
  Bench b(vcd);
  Gen g(seed);
  b.reset();

  std::vector<Probe> P;
  std::set<unsigned> live;                 // probes not yet freed
  unsigned pcred = kNP;                    // MLC's probe credits
  std::set<unsigned> rid_free = {0, 1, 2, 3};
  std::set<uint64_t> lines;                // lines in flight
  unsigned acred = kNCR;                   // the ack channel's credits, as MLC returns them
  std::multiset<uint64_t> acr_at;          // credit returns due
  std::array<Wb, kNWB> wb{};
  std::array<uint64_t, kNWB> wb_free_at{};  // a buffer free from this cycle (the ack's free)
  std::map<uint64_t, unsigned> fw_due;      // fill writes due: cycle -> bank
  std::array<std::deque<std::pair<uint64_t, unsigned>>, kNBK> done_q;   // per bank: (lead cycle, probe)
  int pend_land = -1;                       // the probe whose payload lands this cycle
  int pend_ans = -1;                        // the look answered this cycle
  unsigned ans_kind = 0;                    // 0 queue, 1 sent, 2 evict, 3 evict cancelled, 4 wait
  std::array<int, kNBK> pend_done{};        // the probe whose done payload lands this cycle, per bank
  pend_done.fill(-1);
  int ut_bk = -1;                           // the control untaken: its bank and buffer
  unsigned ut_buf = 0;
  bool ut_fired = false;
  int off_probe = -1;                       // the offer's probe
  bool off_taken = false;
  int ack_probe = -1;                       // the ack whose payload is due this cycle
  bool prev_av = false;
  uint64_t last_fw = UINT64_MAX - 1;        // the last fill write's cycle
  // Coverage.
  unsigned c_kind[5] = {}, c_race = 0, c_order = 0, c_starve = 0, c_dirty = 0, c_cancel = 0, c_acks = 0;

  const unsigned n = rnd ? 60000 : 4000;
  const unsigned send_pct = scenario == "idle" ? 0 : scenario == "medium" ? 5 : scenario == "high" ? 100 : 30;
  const bool high = scenario == "high";
  uint64_t stop = n;   // no new probe from here; drain
  for (uint64_t c = 0;; ++c) {
    // ---- the outputs of cycle c (flops), checked ----
    const bool lv = b.dut->lv_cc05h, av = b.dut->av_cc05h, pcr = b.dut->pcr_cc06h;
    const uint64_t lpa = b.dut->lpa_cc05h;
    const unsigned lid = b.dut->lid_cc05h, qo = b.dut->qo_cc05h, qid = b.dut->qid_cc05h;
    const uint64_t qpa = b.dut->qpa_cc05h;
    const bool qinv = b.dut->qinv_cc05h, pr = b.dut->pr_cc05h;

    // pr: a probe whose payload landed by c - 1 and not yet past its ack's valid.
    {
      bool any = false;
      for (unsigned i : live)
        if (P[i].s != Probe::Land && P[i].s != Probe::Acking) any = true;
      b.chk(pr == any, any ? "pr low with a probe held" : "pr high with no probe held");
    }

    // The ack's payload (its valid was at c - 1).
    b.chk(pcr == (ack_probe >= 0), pcr ? "the probe's credit back with no ack's payload" : "an ack's payload without the probe's credit back");
    if (ack_probe >= 0) {
      Probe &p = P[unsigned(ack_probe)];
      b.chk(b.dut->arid_cc06h == p.rid, "the ack's req_id");
      b.chk(b.dut->apb_cc06h == p.buf, "the ack's buffer (apb)");
      const bool data = p.wbk >= 0;
      b.chk(bool(b.dut->aack_cc06h) == data, data ? "a dirty line's ack without its data" : "a clean line's ack with data");
      bool same = true;
      for (unsigned w = 0; w < kWords; ++w)
        if (b.dut->adata_cc06h[w] != (data ? wb[unsigned(p.wbk)].d[w] : 0u)) same = false;
      b.chk(same, "the ack's dirty_data");
      if (data) {
        ++c_dirty;
        const unsigned k = unsigned(p.wbk);
        wb[k].own = false;          // dcu_wb frees it on pcr with apb
        wb_free_at[k] = c + 1;
      }
      ++pcred;
      rid_free.insert(p.rid);
      lines.erase(p.line);
      live.erase(unsigned(ack_probe));
      ++c_acks;
      ack_probe = -1;
    }
    // The ack's valid: a credit held; the oldest finished probe.
    if (av) {
      b.chk(acred > 0, "the ack's valid with no credit");
      if (acred) --acred;
      acr_at.insert(c + 1 + g.below(high ? 4 : 10));
      // Which probe: the ACK buffer is the one whose payload comes next
      // cycle; find it by the finished probes and check order then.
      // (The bench learns it from the payload: pick the unique Done probe
      // whose buffer the RTL names a cycle on. Defer.)
    }

    // ---- the inputs of cycle c ----
    b.zero();
    // Credits back to the ack channel.
    while (!acr_at.empty() && *acr_at.begin() <= c) {
      acr_at.erase(acr_at.begin());
      ++acred;
      b.dut->acr_cc04h = 1;
      break;   // one a cycle
    }
    // The probe's payload (its valid was at c - 1).
    if (pend_land >= 0) {
      Probe &p = P[unsigned(pend_land)];
      b.dut->prid_cc04h = p.rid;
      b.dut->pl_cc04h = p.line;
      b.dut->pinv_cc04h = p.inv;
      p.s = Probe::NeedLook;
      p.need = c;
      pend_land = -1;
    }
    // A new probe's valid.
    if (c < stop && pcred && !rid_free.empty() && g.pct(send_pct)) {
      Probe p;
      p.rid = *std::next(rid_free.begin(), g.below(unsigned(rid_free.size())));
      rid_free.erase(p.rid);
      do {
        p.line = (g.r() & kLineMask);
        if (g.pct(30)) p.line = (p.line & ~uint64_t(0xfff)) | g.below(64);   // near lines, all banks
      } while (lines.count(p.line));
      lines.insert(p.line);
      p.inv = g.pct(60);
      p.sent = c;
      --pcred;
      P.push_back(p);
      live.insert(unsigned(P.size() - 1));
      pend_land = int(P.size() - 1);
      b.dut->pv_cc03h = 1;
    }

    // The look's answer (the look was at c - 1).
    if (pend_ans >= 0) {
      Probe &p = P[unsigned(pend_ans)];
      const unsigned bit = 1u << p.bank();
      switch (ans_kind) {
        case 0: p.s = Probe::Queued; break;
        case 1: b.dut->mm_cc04h = bit; p.s = Probe::Done; p.fin = c; break;
        case 2: b.dut->mm_cc04h = bit; b.dut->mev_cc04h = bit; p.s = Probe::Done; p.fin = c; break;
        case 3: b.dut->mm_cc04h = bit; b.dut->mev_cc04h = bit; p.s = Probe::Done; p.fin = c; ++c_cancel; break;
        case 4:
          if (g.pct(50)) b.dut->mm_cc04h = bit;
          b.dut->mwt_cc04h = bit;
          // A write in the look's own cycle sends it to look again at once.
          p.s = last_fw + 1 == c ? Probe::NeedLook : Probe::Waiting;
          p.need = c;
          break;
      }
      ++c_kind[ans_kind];
      pend_ans = -1;
    }
    // A look in cycle c: answer it next cycle.
    if (lv) {
      int pi = -1;
      for (unsigned i : live)
        if (P[i].line == lpa) pi = int(i);
      b.chk(pi >= 0, "a look of no probe's line");
      if (pi >= 0) {
        Probe &p = P[unsigned(pi)];
        b.chk(p.s == Probe::NeedLook, "a look of a probe that needs none");
        if (p.buf_known) b.chk(p.buf == lid, "a look's buffer changed");
        p.buf = lid;
        p.buf_known = true;
        p.s = Probe::Looking;
        // The answer. A wait's write at F: a look at L sees it iff F <= L - 1.
        unsigned k;
        if (p.fw != UINT64_MAX && p.fw + 1 > c) {
          k = 4;   // the write not yet seen
        } else {
          const unsigned r = g.below(100);
          k = r < 45 ? 0 : r < 60 ? 1 : r < 70 ? 2 : r < 82 ? 3 : 4;
          if (k == 4 && (p.waits >= 2 || p.fw != UINT64_MAX)) k = 0;
          if (k == 3) {
            int fk = -1;
            for (unsigned q = 0; q < kNWB; ++q)
              if (!wb[q].own && wb_free_at[q] <= c) fk = int(q);
            if (fk < 0) k = 2;
            else {
              // dcu_wb's cancel at L: the buffer is the probe's from L + 1.
              Wb &w = wb[unsigned(fk)];
              w.own = true;
              w.pid = lid;
              w.probe = pi;
              for (auto &x : w.d) x = uint32_t(g.r());
              p.wbk = fk;
            }
          }
          if (k == 4) {
            ++p.waits;
            // The fill's write: in the look's own cycle (the answer may miss
            // it), or later.
            const uint64_t F = c + (g.pct(25) ? 0 : 1 + g.below(12));
            p.fw = F;
            if (F == c) ++c_race;
            fw_due[F] = g.below(kNBK);
          }
        }
        if (k != 4) p.fw = UINT64_MAX;
        ans_kind = k;
        pend_ans = pi;
      }
    }
    // Fill writes due now, and random others.
    {
      auto it = fw_due.find(c);
      if (it != fw_due.end()) {
        b.dut->fwd_cc04h = 1u << it->second;
        fw_due.erase(it);
      }
      if (rnd && g.pct(2)) b.dut->fwd_cc04h |= 1u << g.below(kNBK);
      // Any write sends every waiting probe to look again (dcu_mshr's
      // answer says again whether its own write is done).
      if (b.dut->fwd_cc04h) {
        last_fw = c;
        for (unsigned i : live)
          if (P[i].s == Probe::Waiting) {
            P[i].s = Probe::NeedLook;
            P[i].need = c;
          }
      }
    }

    // The offer.
    if (qo) {
      b.chk((qo & (qo - 1)) == 0, "an offer not one hot");
      int pi = -1;
      for (unsigned i : live)
        if (P[i].line == qpa) pi = int(i);
      b.chk(pi >= 0, "an offer of no probe's line");
      if (pi >= 0) {
        Probe &p = P[unsigned(pi)];
        b.chk(qo == (1u << p.bank()), "the offer's bank");
        b.chk(qid == p.buf && qinv == p.inv, "the offer's buffer or kind");
        if (off_probe != pi) {
          b.chk(p.s == Probe::Queued, "an offer of a probe not queued");
          off_probe = pi;
          off_taken = false;
          p.s = Probe::Offered;
        }
        if (!off_taken && g.pct(high ? 30 : 50)) {
          b.dut->qtk_cc04h = qo;
          off_taken = true;
          p.s = Probe::InBank;
          const uint64_t at = c + 2 + g.below(high ? 30 : 12);
          auto &q = done_q[p.bank()];
          q.push_back({std::max(at, q.empty() ? at : q.back().first + 1), unsigned(pi)});
        }
      }
    } else {
      off_probe = -1;
    }
    // The control untaken: a bank sends a done for a buffer it never took
    // (its lead at X, the buffer at X + 1), which prb_done_in_bank catches.
    if (ut_bk >= 0) {
      b.dut->qdv_cc04h |= 1u << unsigned(ut_bk);
      b.dut->qdid_cc04h |= uint16_t(ut_buf << (2 * unsigned(ut_bk)));
      ut_bk = -1;
    }
    if (ctl == "untaken" && !ut_fired && c > 50)
      for (const Probe &p : P)
        if (p.buf_known && (p.s == Probe::Queued || p.s == Probe::Waiting)) {
          const unsigned bk = p.bank();
          if (pend_done[bk] >= 0 || (!done_q[bk].empty() && done_q[bk].front().first <= c)) continue;
          b.dut->dl_cc04h |= 1u << bk;
          ut_bk = int(bk);
          ut_buf = p.buf;
          ut_fired = true;
          break;
        }
    // The banks' dones: the lead at X, the buffer at X + 1; a dirty line's
    // data into a free dcu_wb buffer first.
    for (unsigned bk = 0; bk < kNBK; ++bk) {
      if (pend_done[bk] >= 0) {
        Probe &p = P[unsigned(pend_done[bk])];
        b.dut->qdv_cc04h |= 1u << bk;
        b.dut->qdid_cc04h |= uint16_t(p.buf << (2 * bk));
        p.s = Probe::Done;
        p.fin = c;
        pend_done[bk] = -1;
      }
      auto &q = done_q[bk];
      if (!q.empty() && q.front().first <= c) {
        Probe &p = P[q.front().second];
        if (g.pct(40)) {
          int fk = -1;
          for (unsigned k = 0; k < kNWB; ++k)
            if (!wb[k].own && wb_free_at[k] <= c) fk = int(k);
          if (fk < 0) continue;   // waits for a buffer, as a victim read does
          Wb &w = wb[unsigned(fk)];
          w.own = true;
          w.pid = p.buf;
          w.probe = int(q.front().second);
          for (auto &x : w.d) x = uint32_t(g.r());
          p.wbk = fk;
        }
        b.dut->dl_cc04h |= 1u << bk;
        pend_done[bk] = int(q.front().second);
        q.pop_front();
      }
    }
    // dcu_wb's buffers.
    for (unsigned k = 0; k < kNWB; ++k) {
      if (wb[k].own) {
        b.dut->wpo_cc05h |= 1u << k;
        b.dut->wpi_cc05h |= wb[k].pid << (2 * k);
      }
      for (unsigned w = 0; w < kWords; ++w)
        b.dut->wd_cc05h[k * kWords + w] = wb[k].own || !rnd ? wb[k].d[w] : uint32_t(g.r());
    }

    // The ack's valid in cycle c: the payload comes next cycle. Which probe:
    // the order check needs it now, so read the ACK buffer by elimination at
    // the payload; here, record the finished set.
    if (av) {
      // The probe acked is identified at the payload by arid; check order
      // there against fin.
    }
    // Starvation coverage: a finished probe and no credit.
    {
      bool dn = false;
      for (unsigned i : live)
        if (P[i].s == Probe::Done) dn = true;
      if (dn && !acred) ++c_starve;
    }

    b.edge();

    // After the edge: the ack's valid of cycle c names its probe next cycle
    // (arid). Find it now, before the next cycle's checks, by the payload.
    if (av) {
      const unsigned rid = b.dut->arid_cc06h;
      int pi = -1;
      for (unsigned i : live)
        if (P[i].rid == rid && P[i].s == Probe::Done) pi = int(i);
      b.chk(pi >= 0, "an ack of no finished probe");
      if (pi >= 0) {
        Probe &p = P[unsigned(pi)];
        bool order_ok = true, tie = false;
        for (unsigned i : live)
          if (int(i) != pi && P[i].s == Probe::Done) {
            if (P[i].fin < p.fin) order_ok = false;
            if (P[i].fin == p.fin) tie = true;
          }
        b.chk(order_ok, "an ack passed a probe that finished earlier");
        c_order += tie;
        p.s = Probe::Acking;
        ack_probe = pi;
      }
    }
    prev_av = av;

    // A probe that needs a look gets one soon: a look takes two cycles and
    // at most three others go ahead of it, each at most twice.
    for (unsigned i : live)
      if (P[i].s == Probe::NeedLook && c > P[i].need + kLookBound) {
        b.fail("a probe that needs a look waited past the bound: need " + std::to_string(P[i].need) + " waits " + std::to_string(P[i].waits) + " fw " + std::to_string(P[i].fw) + " last_fw " + std::to_string(last_fw));
        b.fails += 100;
        break;
      }
    // Liveness.
    for (unsigned i : live)
      if (c > P[i].sent + kBound) {
        b.fail("a probe not acked within the bound (line " + std::to_string(P[i].line) + ")");
        b.fails += 100;
        break;
      }
    if (c >= stop && live.empty() && pend_land < 0 && ack_probe < 0) break;
    if (c > stop + 4 * kBound) {
      b.fail("the probes did not drain");
      break;
    }
    if (b.fails > 20) break;
  }
  (void)prev_av;
  if (rnd)
    std::fprintf(stderr,
                 "prb: coverage: queue %u, sent %u, writeback %u, cancelled %u, wait %u, race %u, ties %u, "
                 "no credit %u, dirty acks %u, cancels %u\n",
                 c_kind[0], c_kind[1], c_kind[2], c_kind[3], c_kind[4], c_race, c_order, c_starve, c_dirty, c_cancel);
  if (rnd && (!c_kind[0] || !c_kind[1] || !c_kind[2] || !c_kind[3] || !c_kind[4] || !c_race || !c_order ||
              !c_starve || !c_dirty || !c_cancel)) {
    std::fprintf(stderr, "prb: coverage: a bin is empty\n");
    ++b.fails;
  }
  std::printf("prb%s %s: %llu cycles, %u probes acked, %u values checked, %u mismatches: %s\n",
              ctl.empty() ? ":" : (" control " + ctl + ":").c_str(), rnd ? "random" : scenario.c_str(),
              (unsigned long long)b.cyc, c_acks, b.checked, b.fails, b.fails ? "FAIL" : "PASS");
  return b.fails ? 1 : 0;
}

}  // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  g_argv = argv;
  std::string scenario, ctl;
  const char *vcd = nullptr;
  uint64_t seed = 1;
  for (int i = 1; i + 1 < argc; ++i) {
    if (!std::strcmp(argv[i], "--control")) {
      ctl = argv[i + 1];
      if (ctl != "nodirty" && ctl != "fixed" && ctl != "nofw" && ctl != "untaken") {
        std::fprintf(stderr, "prb: unknown control %s\n", ctl.c_str());
        return 2;
      }
    }
    if (!std::strcmp(argv[i], "--seed")) seed = std::strtoull(argv[i + 1], nullptr, 0);
  }
  for (int i = 1; i + 2 < argc; ++i)
    if (!std::strcmp(argv[i], "--cg")) {
      scenario = argv[i + 1];
      vcd = argv[i + 2];
      if (scenario != "idle" && scenario != "medium" && scenario != "high") {
        std::fprintf(stderr, "prb: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, ctl, seed);
}
