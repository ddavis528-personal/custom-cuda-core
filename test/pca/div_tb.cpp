// pca_div's bench (rtl/pca/pca_div.sv) under Verilator, assertions on.
//
// A value model of pca_div in the PCA model's terms (sim/pca/pca_core.cpp,
// takeDiv, takeCmd's direction 0, takeKill's map and dead mask), in model
// cycles t: in t the kill's mask, then the command, then the state. The RTL
// is held to it every cycle:
//   - a state landing in t is written to the RF at t+1 (we, waddr its place,
//     wdata its payload) if its warp has an open demotion, else dropped;
//   - fet_pca_mig's credit is high in t+1 for every state (R10 at (C));
//   - div_in is high in t+2 for a written warp, unless its kill's mask lands
//     in t+1;
//   - Q8: the RTL's valids, places and dead mask in t+2 equal the model's
//     after t.
//
// Runs:
//   (default)   random segments of legal traffic: E14 (a state no earlier
//               than its command), FET's credits, RAU's places and its
//               bound, kills at any cycle around a state; noise on every
//               payload outside its cycle.
//   --trace F   F from sim/pca's pca-test --div-trace: the PCA model's own
//               runs, every landing at its cycle; the RTL is also held to the
//               model's writes (W), drops (D) and Q8 copy (V).
//   --cg S V    one scenario for check-cg (idle, medium, high), VCD to V.
//   --control C the bench breaks a rule the RTL must catch: ahead (a state
//               before its command, E14), which must fail.
//   --gate H    with the random or trace run: the block's clock gate
//               (ccv_common_clk, hysteresis H) mirrored, its quiescent term
//               pca_eng's as pca_div's outputs reach it (the leads, div_in,
//               dbz, the epoch's compare); an edge the gate closes is not
//               given. Every lead wakes the gate 4 cycles ahead (the least
//               a sender gives), and kill_valid in its own cycle, so a kill
//               may fall on a closed edge: pca_div takes it by its epoch an
//               edge later, and the model takes its mask a cycle later. RAU
//               holds the mask and the epoch between kills. The checks stay
//               every cycle's; a run must close edges and miss a kill_valid.
// Prints "pca_div: ..., N checks, M mismatches, ...: PASS|FAIL".
#include <array>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <fstream>
#include <map>
#include <memory>
#include <random>
#include <set>
#include <sstream>
#include <string>
#include <vector>

#include "Vpca_div.h"
#include "Vpca_div___024root.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

namespace {

constexpr unsigned kNW = 32, kWW = 5, kWP = 5, kPlaces = 31, kDepth = 4;
constexpr unsigned kWD = 1056, kRFW = 212, kNRF = 5;
constexpr unsigned kWords = 17;   // the model's state: 17 x 64 bits

int g_argc;
char **g_argv;
std::string g_ctl;

using Bits = std::array<uint32_t, (kNRF * kRFW + 31) / 32>;   // 1,060 bits, 34 words

struct State { unsigned w = 0; Bits pay{}; };
struct Cmd { unsigned w = 0, dir = 0, place = 0; };

/// The payload: warp_id in the top 5 bits, then the model's state's low 1,051.
Bits payload(unsigned w, const std::array<uint64_t, kWords> &d) {
  Bits b{};
  for (unsigned i = 0; i < kWD - kWW; ++i)
    if (d[i / 64] >> (i % 64) & 1u) b[i / 32] |= 1u << (i % 32);
  for (unsigned i = 0; i < kWW; ++i)
    if (w >> i & 1u) b[(kWD - kWW + i) / 32] |= 1u << ((kWD - kWW + i) % 32);
  return b;
}

// What lands in one model cycle.
struct Land {
  bool kv = false;                     // kill_valid now (the mask lands next cycle; the epoch moves)
  bool km = false;                     // a mask lands now
  uint32_t mask = 0;
  bool cmd = false;
  Cmd c;
  bool st = false;
  State s;
};

// The model's expectations from a trace (W, D, V lines).
struct TraceExp {
  std::map<uint64_t, std::pair<unsigned, unsigned>> w;   // t -> warp, place
  std::map<uint64_t, unsigned> d;                       // t -> warp
  std::map<uint64_t, std::pair<uint32_t, uint32_t>> v;  // t -> open, dead
  std::map<uint64_t, std::map<unsigned, unsigned>> vp;  // t -> open warps' places
};

struct Model {
  uint32_t open = 0, dead = 0;
  std::array<unsigned, kNW> place{};
  std::map<std::string, unsigned> cov;
  // Expected outputs, by the cycle they show.
  struct Wr { unsigned w, place; Bits pay; };
  std::map<uint64_t, Wr> wr;          // RF write in t
  std::set<uint64_t> cr;              // credit in t
  std::map<uint64_t, unsigned> din;   // div_in in t
  std::set<uint64_t> drop;            // a drop in t (no write, a credit)
  std::map<uint64_t, uint32_t> kmask; // masks by the cycle they land
  std::string err;                    // a protocol break the bench made (control ahead)

  void cycle(uint64_t t, const Land &l) {
    if (l.km) {
      kmask[t] = l.mask;
      if (l.mask & open) ++cov["kill_open"];
      dead |= l.mask;
      open &= ~l.mask;
      // A write a cycle ago of a warp this mask kills: no div_in (pca_eng
      // drops it too).
      auto it = din.find(t + 1);
      if (it != din.end() && (l.mask >> it->second & 1u)) { din.erase(it); ++cov["kill_after_state"]; }
    }
    if (l.cmd && l.c.dir == 0) {
      if (open >> l.c.w & 1u) err = "a second direction-0 command for an open warp";
      if (dead >> l.c.w & 1u) ++cov["dead_cleared"];
      dead &= ~(1u << l.c.w);
      open |= 1u << l.c.w;
      place[l.c.w] = l.c.place;
    }
    if (l.cmd && l.c.dir == 1) ++cov["dir1_ignored"];
    if (l.st) {
      const unsigned w = l.s.w;
      cr.insert(t + 1);
      if (open >> w & 1u) {
        wr[t + 1] = Wr{w, place[w], l.s.pay};
        din[t + 2] = w;
        open &= ~(1u << w);
        if (l.cmd && l.c.dir == 0 && l.c.w == w) ++cov["state_with_cmd"];
        else ++cov["state_after_cmd"];
        if (l.km && (l.mask >> w & 1u)) err = "written though killed";
      } else {
        drop.insert(t + 1);
        if (!(dead >> w & 1u)) err = "a state with no command (E14)";
        if (l.km && (l.mask >> w & 1u)) ++cov["kill_with_state"];
        else ++cov["dead_state"];
      }
    }
  }
};

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vpca_div> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t ts = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  Model m;
  const TraceExp *tx = nullptr;
  int64_t t0 = -1;                       // the model's cycle 0: the first after reset
  std::mt19937 noise{0x9d1u};
  bool quiet_inputs = false;             // cg: a payload holds still with no message
  // --gate: ccv_common_clk's mirror (rtl/common/ccv_common_clk.sv): its
  // flops of the reset and the quiescent level, the hysteresis count and
  // the wake's hold; pca_eng's quiescent flop.
  bool gate = false;
  unsigned hyst = 1;
  bool g_rnq = false, g_qq = false, g_full = false, g_qsc = false;
  unsigned g_run = 0, g_hold = 0;
  unsigned ke = 0;                       // RAU's kill_epoch, held
  uint64_t gated = 0, gkills = 0;
  std::set<uint64_t> skipv;              // model cycles whose model copy a gated kill moved
  // Q8's model copy by model cycle, to compare at t+2.
  std::map<uint64_t, std::tuple<uint32_t, uint32_t, std::array<unsigned, kNW>>> q8;

  explicit Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vpca_div>(ctx.get());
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
    if (vcd) vcd->dump(ts);
    ts += 5;
    ctx->timeInc(5);
  }
  void chk(const char *what, uint64_t got, uint64_t want) {
    ++checked;
    if (got != want && ++fails <= 20)
      std::fprintf(stderr, "pca_div: cycle %llu (t %lld): %s %llx, want %llx\n", (unsigned long long)cyc,
                   (long long)(int64_t(cyc) - t0), what, (unsigned long long)got, (unsigned long long)want);
  }

  // One RTL cycle. lead: what lands in the next model cycle; land: now;
  // wake: the gate's wake this cycle. Returns whether a kill_valid fell on
  // an edge the gate closed.
  bool step(const Land &lead, const Land &land, bool rst, bool wake = false) {
    dut->rst_n = !rst;
    dut->fv_cp00h = lead.st;
    dut->cv_cp00h = lead.cmd;
    dut->kv_cp00h = land.kv;   // kill_valid is its own cycle's; the mask lands next
    if (land.st) {
      for (unsigned i = 0; i < 33; ++i) dut->fp_cp01h[i] = land.s.pay[i];
    } else if (!quiet_inputs) {
      for (unsigned i = 0; i < 33; ++i) dut->fp_cp01h[i] = noise();
    }
    if (land.cmd) dut->cp_cp01h = (land.c.w << 6) | (land.c.dir << 5) | land.c.place;
    else if (!quiet_inputs) dut->cp_cp01h = noise() & 0x7ff;
    if (land.km) dut->km_cp01h = land.mask;
    else if (!quiet_inputs && !gate) dut->km_cp01h = noise();
    dut->ke_cp01h = ke;
    dut->pca_core_clk = 0;
    eval();
    if (t0 >= 0 && int64_t(cyc) >= t0) check(uint64_t(int64_t(cyc) - t0), land);
    bool en = true, missed = false;
    if (gate) {
      auto &r = *dut->rootp;
      en = !(g_full && g_hold == 0) || !g_rnq;
      // pca_eng's quiescent term, as far as pca_div reaches it.
      const bool terms = dut->fv_cp00h || dut->cv_cp00h || dut->kv_cp00h || dut->dinv_cp03h ||
                         dut->dbz_cp03h || dut->ke_cp01h != r.pca_div__DOT__kde_cp02h;
      const bool qsc_d = r.pca_div__DOT__rstd_cr02h_n && !terms;
      // The mirror's ungated flops.
      const bool mv = g_qq ? !g_full : g_run != 0;
      unsigned hold = wake ? 6 : g_hold - (g_hold != 0), run = g_run;
      bool full = g_full;
      if (mv) {
        run = g_qq ? g_run + !g_full : 0;
        full = g_qq && g_run + 1 >= hyst;
      }
      if (!g_rnq) { run = 0; full = false; hold = 0; }
      g_rnq = !rst;
      g_qq = g_qsc;
      g_run = run; g_full = full; g_hold = hold;
      if (en) g_qsc = qsc_d;
      else {
        ++gated;
        if (land.kv) { ++gkills; missed = true; }
      }
    }
    if (en) {
      dut->pca_core_clk = 1;
      eval();
    }
    if (rst) ke = 0;   // RAU's epoch resets with the block
    else if (land.kv) ke = (ke + 1) & 3u;
    ++cyc;
    return missed;
  }

  void check(uint64_t t, const Land &land) {
    auto wi = m.wr.find(t);
    const bool we = wi != m.wr.end();
    chk("rf we", dut->rwe_cp02h, we ? 0x1f : 0);
    if (we) {
      for (unsigned k = 0; k < kNRF; ++k) chk("rf waddr", (dut->rwa_cp02h >> (k * kWP)) & 0x1f, wi->second.place);
      bool same = true;
      for (unsigned i = 0; i < 34; ++i) same = same && dut->rwd_cp02h[i] == wi->second.pay[i];
      chk("rf wdata", same, 1);
      m.wr.erase(wi);
    }
    chk("fet_pca_mig credit", dut->fcr_cp02h, m.cr.count(t));
    m.cr.erase(t);
    auto di = m.din.find(t);
    chk("div_in", dut->dinv_cp03h, di != m.din.end());
    if (di != m.din.end()) {
      chk("div_in warp", dut->dinw_cp03h, di->second);
      chk("div_in one-hot", dut->dinh_cp03h, 1u << di->second);
      m.din.erase(di);
    }
    // Q8 against the model's copy after t-2.
    auto qi = q8.find(t - 2);
    if (qi != q8.end()) {
      const auto &[open, dead, pl] = qi->second;
      auto &r = *dut->rootp;
      chk("q8 valids", r.pca_div__DOT__tv_cp02h, open);
      chk("q8 dead", r.pca_div__DOT__dd_cp02h, dead);
      for (unsigned w = 0; w < kNW; ++w)
        if (open >> w & 1u) {
          const unsigned got = unsigned((r.pca_div__DOT__tp_cp02h[(w * kWP) / 32] >> ((w * kWP) % 32)) |
                                        (uint64_t(r.pca_div__DOT__tp_cp02h[(w * kWP) / 32 + 1]) << (32 - (w * kWP) % 32))) & 0x1f;
          chk("q8 place", got, pl[w]);
        }
      q8.erase(q8.begin(), std::next(qi));
    }
  }

  void model(uint64_t t, const Land &l) {
    if (std::getenv("DIV_TB_TRACE") && (l.kv || l.km || l.cmd || l.st))
      std::fprintf(stderr, "t %llu cyc %llu%s%s km %08x%s w%u d%u p%u%s w%u | open %08x dead %08x\n",
                   (unsigned long long)t, (unsigned long long)cyc, l.kv ? " KV" : "", l.km ? " KM" : "", l.mask,
                   l.cmd ? " CMD" : "", l.c.w, l.c.dir, l.c.place, l.st ? " ST" : "", l.s.w, m.open, m.dead);
    m.cycle(t, l);
    q8[t] = {m.open, m.dead, m.place};
    if (tx) {
      // The PCA model's own run: its writes, drops and Q8 copy.
      auto w = tx->w.find(t);
      auto mw = m.wr.find(t + 1);
      chk("model write", w != tx->w.end(), mw != m.wr.end());
      if (w != tx->w.end() && mw != m.wr.end()) {
        chk("model write warp", w->second.first, mw->second.w);
        chk("model write place", w->second.second, mw->second.place);
      }
      chk("model drop", tx->d.count(t), m.drop.count(t + 1));
      if (skipv.count(t)) return;
      auto v = tx->v.upper_bound(t);
      const uint32_t open = v == tx->v.begin() ? 0 : std::prev(v)->second.first;
      const uint32_t dead = v == tx->v.begin() ? 0 : std::prev(v)->second.second;
      chk("model open", open, m.open);
      chk("model dead", dead, m.dead);
    }
  }
};

// ---- Random traffic, legal unless a control breaks it -----------------------------
struct Gen {
  std::mt19937 rng;
  double load;
  bool ahead = false;
  enum St { Free, Waiting, Parked };
  std::array<St, kNW> st{};
  std::array<unsigned, kNW> place{};
  std::array<int64_t, kNW> due{};       // a waiting warp's state: lands from this cycle
  std::array<uint64_t, kNW> blocked{};  // a killed warp: no command until then (its ack)
  uint32_t zombie = 0;                  // killed with its state still to land
  std::vector<bool> pfree = std::vector<bool>(kPlaces, true);
  unsigned fet_cred = kDepth;
  std::deque<uint64_t> cred_back;
  std::array<uint64_t, kWords> data{};
  explicit Gen(uint32_t seed, double ld) : rng(seed), load(ld) {}
  bool coin(double p) { return std::uniform_real_distribution<double>(0, 1)(rng) < p; }
  unsigned pick(unsigned n) { return rng() % n; }
  int freePlace() {
    std::vector<unsigned> f;
    for (unsigned p = 0; p < kPlaces; ++p) if (pfree[p]) f.push_back(p);
    return f.empty() ? -1 : int(f[pick(unsigned(f.size()))]);
  }
  // What lands in model cycle t; `credits` is the RTL's credit pulses seen.
  Land next(uint64_t t, bool kill_now_masked, uint32_t pending_mask) {
    Land l;
    while (!cred_back.empty() && cred_back.front() <= t) { cred_back.pop_front(); ++fet_cred; }
    if (kill_now_masked) { l.km = true; l.mask = pending_mask; }
    // A kill: kill_valid now, the mask next cycle (the caller lands it).
    // The command: a demotion of a free warp, or a restore of a parked one.
    unsigned waiting = 0;
    for (unsigned w = 0; w < kNW; ++w) waiting += st[w] == Waiting;
    if (coin(load * 0.5)) {
      const unsigned w = pick(kNW);
      if (st[w] == Free && t >= blocked[w] && waiting < 4) {
        const int p = freePlace();
        if (p >= 0) {
          l.cmd = true;
          l.c = Cmd{w, 0, unsigned(p)};
          st[w] = Waiting;
          place[w] = unsigned(p);
          pfree[p] = false;
          due[w] = int64_t(t) + (coin(0.3) ? 0 : pick(6));   // E14: no earlier than the command
        }
      } else if (st[w] == Parked && t >= blocked[w]) {
        l.cmd = true;
        l.c = Cmd{w, 1, place[w]};
        st[w] = Free;
        pfree[place[w]] = true;
      }
    }
    // The state: the oldest due, on a credit. A control sends one ahead.
    if (fet_cred) {
      for (unsigned w = 0; w < kNW && !l.st; ++w)
        if (st[w] == Waiting && due[w] <= int64_t(t)) {
          l.st = true;
          for (auto &x : data) x = (uint64_t(rng()) << 32) | rng();
          l.s = State{w, payload(w, data)};
          st[w] = Parked;
          if (zombie >> w & 1u) {   // dropped: the warp is free after its ack
            st[w] = Free;
            blocked[w] = t + 12;
            zombie &= ~(1u << w);
          }
        }
      if (!l.st && ahead && coin(0.05)) {
        // control ahead: a free warp's state before any command
        const unsigned w = pick(kNW);
        if (st[w] == Free) {
          l.st = true;
          l.s = State{w, payload(w, data)};
        }
      }
      if (l.st) --fet_cred;
    }
    return l;
  }
  // The kill's mask lands in t: killed warps' places free, waiting states may
  // still land (and drop) or vanish at FET.
  void killed(uint64_t t, uint32_t mask) {
    for (unsigned w = 0; w < kNW; ++w)
      if (mask >> w & 1u) {
        if (st[w] != Free && !(zombie >> w & 1u)) pfree[place[w]] = true;
        if (st[w] == Waiting && coin(0.5)) {   // its state still lands, and drops
          due[w] = int64_t(t) + pick(3);
          zombie |= 1u << w;
          continue;
        }
        st[w] = Free;
        zombie &= ~(1u << w);
        blocked[w] = t + 12;
      }
  }
  void credit(uint64_t t) { cred_back.push_back(t + 2); }
};

unsigned g_hyst = 0;   // --gate H: 0 off

// A kill_valid on a closed edge: pca_div takes it an edge late, so the
// model takes its mask (landing in t + 1) in t + 2, and its own copy is not
// compared with the PCA model's in t + 1. Nothing else lands in t - 1 to
// t + 4: a lead in those cycles would have held the edge open.
template <class Get>
void lateKill(Bench &b, uint64_t t, Get &&at) {
  Land &a = at(t + 1), &c = at(t + 2);
  c.km = true;
  c.mask |= a.mask;   // a machine check's second kill: all ones
  a.km = false;
  a.mask = 0;
  b.skipv.insert(t + 1);
}

int runRandom(const std::string &scenario, const char *vcd) {
  Bench b(vcd);
  b.gate = g_hyst != 0;
  b.hyst = g_hyst;
  const bool cg = !scenario.empty();
  b.quiet_inputs = cg;
  const double load = cg ? (scenario == "idle" ? 0.0 : scenario == "medium" ? 0.33 : 1.0) : 1.0;
  const unsigned segs = cg ? 1 : 40;
  for (unsigned seg = 0; seg < segs; ++seg) {
    Gen g(0xd1u + seg, cg ? load : (seg % 3 == 1 ? 0.3 : 1.0));
    g.ahead = g_ctl == "ahead";
    b.m = Model{};
    b.q8.clear();
    for (unsigned i = 0; i < 4; ++i) b.step(Land{}, Land{}, true);
    // rst_n's two stages; their wakes stand for the first leads' (t 0 to 3).
    for (unsigned i = 0; i < 3; ++i) b.step(Land{}, Land{}, false, true);
    const unsigned n = cg ? (scenario == "idle" ? 1500 : 3000) : 3000;
    const double kill_p = cg ? (scenario == "high" ? 0.01 : scenario == "medium" ? 0.003 : 0) : 0.02;
    // --gate: traffic in bursts, idle windows between, kills in both.
    auto idle = [&](uint64_t t) { return b.gate && (t / 48) % 2 == 1; };
    bool mask_due = false;
    uint32_t mask_next = 0;
    auto gen = [&](uint64_t t) {
      const bool stim = t < n;
      const bool kprev = mask_due;
      Land l = stim && !idle(t) ? g.next(t, mask_due, mask_next) : Land{};
      if ((!stim || idle(t)) && mask_due) { l.km = true; l.mask = mask_next; }
      mask_due = false;
      if (stim && g.coin(kill_p)) {   // kill_valid in t, its mask in t+1
        l.kv = true;
        mask_due = true;
        mask_next = 0;
        for (unsigned k = 0, c = 1 + g.pick(3); k < c; ++k) mask_next |= 1u << g.pick(kNW);
        // One at a warp whose state is due: L-1, L or L+1 (WA re:PI-18 (ii)).
        for (unsigned w = 0; w < kNW; ++w)
          if (g.st[w] == Gen::Waiting && g.coin(0.5)) { mask_next |= 1u << w; break; }
        // Or at the warp whose state lands now: the mask lands with its write.
        if (l.st && g.coin(0.3)) mask_next |= 1u << l.s.w;
        // Two running only as a machine check's: the second all ones.
        if (kprev && b.gate) mask_next = ~0u;
      }
      return l;
    };
    // The segment's traffic first, so the gate's wakes can lead it.
    std::vector<Land> L;
    L.push_back(gen(0));
    for (uint64_t t = 0; t < n + 8; ++t) {
      const Land &cur = L[t];
      if (cur.st) g.credit(t + 1);
      // The model takes the kill before the command: a dir-0 command in the
      // mask's own cycle opens its warp afresh.
      if (cur.km) g.killed(t, cur.mask & ~(cur.cmd && cur.c.dir == 0 ? 1u << cur.c.w : 0u));
      L.push_back(gen(t + 1));
    }
    L.resize(L.size() + 8);
    auto at = [&](uint64_t t) -> Land & { return L[t]; };
    auto wk = [&](uint64_t t) { return L[t + 5].st || L[t + 5].cmd || L[t].kv; };
    b.t0 = int64_t(b.cyc) + 1;   // this RTL cycle carries model cycle 0's lead
    b.step(L[0], Land{}, false, L[4].st || L[4].cmd);
    for (uint64_t t = 0; t < n + 8; ++t) {
      b.model(t, L[t]);
      if (b.step(L[t + 1], L[t], false, wk(t))) lateKill(b, t, at);
    }
  }
  static const char *const need[] = {"state_with_cmd", "state_after_cmd", "kill_with_state", "kill_after_state",
                                     "dead_state", "dead_cleared", "dir1_ignored", "kill_open"};
  unsigned miss = 0;
  if (!cg && g_ctl.empty())
    for (const char *k : need)
      if (!b.m.cov.count(k)) { std::fprintf(stderr, "pca_div: coverage %s not hit\n", k); ++miss; }
  // --gate: the gate must close edges, and close one on a kill_valid.
  if (b.gate && g_ctl.empty() && (b.gated == 0 || b.gkills == 0)) {
    std::fprintf(stderr, "pca_div: gate closed %llu edges, %llu on a kill_valid\n", (unsigned long long)b.gated,
                 (unsigned long long)b.gkills);
    ++miss;
  }
  const bool ok = b.fails == 0 && miss == 0 && b.checked > 0;
  char gs[96] = "";
  if (b.gate) std::snprintf(gs, sizeof gs, ", gate %u: %llu edges closed, %llu kills late", b.hyst,
                            (unsigned long long)b.gated, (unsigned long long)b.gkills);
  std::printf("pca_div%s%s: %s, %llu cycles%s, %u checks, %u mismatches, %u coverage points missed: %s\n",
              g_ctl.empty() ? "" : ", control ", g_ctl.c_str(), cg ? scenario.c_str() : "random",
              (unsigned long long)b.cyc, gs, b.checked, b.fails, miss, ok ? "PASS" : "FAIL");
  return ok ? 0 : 1;
}

// ---- The PCA model's runs -------------------------------------------------------
int runTrace(const char *path) {
  std::ifstream f(path);
  if (!f) { std::fprintf(stderr, "pca_div: no trace %s\n", path); return 2; }
  std::map<uint64_t, Land> at;
  TraceExp tx;
  std::string line;
  while (std::getline(f, line)) {
    std::istringstream s(line);
    char k;
    unsigned long long t;
    s >> k >> t;
    if (k == 'K') {
      unsigned long long mask;
      s >> std::hex >> mask;
      at[t].kv = true;
      at[t + 1].km = true;
      at[t + 1].mask = uint32_t(mask);
    } else if (k == 'C') {
      unsigned w, d, p;
      unsigned long long took;
      s >> w >> d >> p >> took;
      if (took != t) { std::fprintf(stderr, "pca_div: trace command taken at %llu, landed %llu\n", took, t); return 2; }
      at[t].cmd = true;
      at[t].c = Cmd{w, d, p};
    } else if (k == 'S') {
      unsigned w;
      unsigned long long took;
      s >> w >> took;
      if (took != t) { std::fprintf(stderr, "pca_div: trace state taken at %llu, landed %llu (E14)\n", took, t); return 2; }
      std::array<uint64_t, kWords> d{};
      for (auto &x : d) { unsigned long long v; s >> std::hex >> v; x = v; }
      at[t].st = true;
      at[t].s = State{w, payload(w, d)};
    } else if (k == 'W') {
      unsigned w, p;
      s >> w >> p;
      tx.w[t] = {w, p};
    } else if (k == 'D') {
      unsigned w;
      s >> w;
      tx.d[t] = w;
    } else if (k == 'V') {
      unsigned long long open, dead;
      s >> std::hex >> open >> dead;
      tx.v[t] = {uint32_t(open), uint32_t(dead)};
    }
  }
  Bench b(nullptr);
  b.tx = &tx;
  b.gate = g_hyst != 0;
  b.hyst = g_hyst;
  for (unsigned i = 0; i < 4; ++i) b.step(Land{}, Land{}, true);
  // rst_n's two stages; their wakes stand for the first leads' (t 0 to 3).
  for (unsigned i = 0; i < 3; ++i) b.step(Land{}, Land{}, false, true);
  b.t0 = int64_t(b.cyc) + 1;
  const uint64_t end = (at.empty() ? 0 : at.rbegin()->first) + 8;
  auto get = [&](uint64_t t) { auto it = at.find(t); return it == at.end() ? Land{} : it->second; };
  auto ref = [&](uint64_t t) -> Land & { return at[t]; };
  auto wk = [&](uint64_t t) { const Land a = get(t + 5); return a.st || a.cmd || get(t).kv; };
  b.step(get(0), Land{}, false, get(4).st || get(4).cmd);
  for (uint64_t t = 0; t <= end; ++t) {
    b.model(t, get(t));
    if (b.step(get(t + 1), get(t), false, wk(t))) lateKill(b, t, ref);
  }
  if (!b.m.err.empty()) std::fprintf(stderr, "pca_div: trace breaks the protocol: %s\n", b.m.err.c_str());
  const bool ok = b.fails == 0 && b.checked > 0 && b.m.err.empty();
  char gs[96] = "";
  if (b.gate) std::snprintf(gs, sizeof gs, ", gate %u: %llu edges closed, %llu kills late", b.hyst,
                            (unsigned long long)b.gated, (unsigned long long)b.gkills);
  std::printf("pca_div: trace %s, %llu cycles%s, %u checks, %u mismatches: %s\n", path, (unsigned long long)b.cyc,
              gs, b.checked, b.fails, ok ? "PASS" : "FAIL");
  return ok ? 0 : 1;
}

}  // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  g_argv = argv;
  std::string scenario;
  const char *vcd = nullptr, *trace = nullptr;
  for (int i = 1; i < argc; ++i) {
    if (!std::strcmp(argv[i], "--control") && i + 1 < argc) g_ctl = argv[++i];
    else if (!std::strcmp(argv[i], "--trace") && i + 1 < argc) trace = argv[++i];
    else if (!std::strcmp(argv[i], "--gate") && i + 1 < argc) g_hyst = unsigned(std::atoi(argv[++i]));
    else if (!std::strcmp(argv[i], "--cg") && i + 2 < argc) {
      scenario = argv[++i];
      vcd = argv[++i];
      if (scenario != "idle" && scenario != "medium" && scenario != "high") {
        std::fprintf(stderr, "pca_div: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  }
  if (!g_ctl.empty() && g_ctl != "ahead") {
    std::fprintf(stderr, "pca_div: unknown control %s\n", g_ctl.c_str());
    return 2;
  }
  return trace ? runTrace(trace) : runRandom(scenario, vcd);
}
