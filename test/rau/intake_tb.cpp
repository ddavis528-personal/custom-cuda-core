//===-- intake_tb.cpp - rau_intake against a value model --------------------===//
//
// Drives rtl/rau/rau_intake.sv and holds its outputs, every cycle, to a value
// model of the RAU tab's intake and grid table in the model's terms
// (sim/rau/rau_core.cpp: takeCfg(), takeBeat(), decideGridEvt(), the intake
// write in cycle(), startKill()'s and endKill()'s grid marks), at the RTL's
// documented timing (rtl/rau/rau_intake.sv's header): rau_kill's flops seen
// in d are what the model did at d - 1's end; grid_evt decided in d is
// valid in d + 1 and its payload in d + 2; an accepted entry is written in
// the cycle after its last beat. The host-kill match and the tag check read
// the table as the cycle's sends found it (before their frees), which the
// model does too (WI tab).
//
// The bench plays the rest of RAU and CRU:
// - CRU sends grids beat by beat, with gaps, a new one only once the last
//   one's intake event has gone and an entry is free (by its own count:
//   down at beat 0, up at done, killed or error), the asid changed only
//   with no grid live or staging; cfg writes with launch_enable, the
//   thresholds, and kill requests naming the staged tag at times.
// - rau_kill: kills of each kind (a host kill's grids, with or without a
//   broadcast; a fault; a machine check, which may preempt a running kill
//   and leaves RAU dead), each waiting a while for its acks; the staged
//   grid's pending bit as rau_kill keeps it.
// - rau_admit: CTAs admitted into the accepted entries and drained, the
//   levels a cycle late, and noise in an entry's levels in the cycle after
//   its write, before rau_admit has captured it.
// - rau_ctx: one-hot read requests.
// - grid_evt's credit, returned a while after each send, at times slowly.
//
// Runs: random segments. --cg <idle|medium|high> <vcd> runs one
// clock-gating scenario (tools/check-cg.py). --control <c> runs the model
// with one rule broken, and the run must fail (test/rau/run-rtl.sh):
//   prio     intake's event goes before an entry's done or killed
//   conv     an accepted is not turned killed by a kill at its decision's end
//   fresh    an entry's admit levels are read in the cycle after its write
//   mcwait   a machine-check killed in staging does not wait for the kill's end
//   kmask    a kill registered or ended does not mask the ready bits' write
//   nolead   acc_ld is not seen, so an acc_v comes with no lead the cycle
//            before (WI-51, L1; the RTL's intake_ld_before_v holds it too)
// Exit 0 only with no mismatch and every coverage point hit (outside --cg).
//===----------------------------------------------------------------------===//
#include "Vrau_intake.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include <array>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <map>
#include <memory>
#include <random>
#include <string>
#include <type_traits>

namespace {

constexpr unsigned kNG = 8, kDepth = 4;
constexpr unsigned kDt0 = 50, kPt0 = 8;     // CCV_DEMOTION_THRESHOLD, CCV_PROGRESS_THRESHOLD
constexpr unsigned kTmax = 1024, kGmax = 1024, kBmax = 16;
enum : unsigned { kAcc = 0, kDone = 1, kErr = 2, kKill = 3 };
std::string g_ctl;
int g_argc;
char **g_argv;

template <typename T> void put(T &s, unsigned lsb, unsigned w, uint64_t v) {
  for (unsigned i = 0; i < w; ++i) {
    const unsigned b = lsb + i;
    const uint64_t bit = (v >> i) & 1u;
    if constexpr (std::is_integral_v<T>) s = T((s & ~(T(1) << b)) | (T(bit) << b));
    else s[b / 32] = (s[b / 32] & ~(1u << (b % 32))) | (uint32_t(bit) << (b % 32));
  }
}
template <typename T> uint64_t get(const T &s, unsigned lsb, unsigned w) {
  uint64_t v = 0;
  for (unsigned i = 0; i < w; ++i) {
    const unsigned b = lsb + i;
    uint64_t bit;
    if constexpr (std::is_integral_v<T>) bit = (uint64_t(s) >> b) & 1u;
    else bit = (s[b / 32] >> (b % 32)) & 1u;
    v |= bit << i;
  }
  return v;
}
uint64_t mask(unsigned w) { return w >= 64 ? ~0ull : (1ull << w) - 1; }

// What intake reads in a cycle.
struct In {
  bool cfgc = false, le = false, kreq = false;
  unsigned dt = 0, pt = 0, asid = 0, kgrid = 0;
  bool gvc = false, last = false;
  unsigned idx = 0;
  uint64_t data = 0;
  bool kv = false, hk0 = false, kwait = false, kend = false, dead = false;
  unsigned kkind = 0, kph = 0, krk = 0;
  std::array<bool, kNG> exh{}, nol{};   // the true levels (the model's ctas_live, the grid's state)
  unsigned fsel = 0, msel = 0;
  bool cr = false;
};

struct Entry {
  bool live = false, asent = false, kset = false, ink = false;
  unsigned kc = 0, tag = 0, th = 0, bar = 0, gran = 0;
  uint32_t cnt = 0, first = 0;
  bool zero = false;
  std::array<uint64_t, 7> pay{};
  unsigned wrote = 0;   // beats written since reset, a bit each
};
struct Ev {
  bool v = false, wmc = false, rel = false;   // rel: the machine check's wait ends; valid next cycle
  unsigned k = 0, c = 0, e = 0, tag = 0;
};
struct State {
  std::array<Entry, kNG> g;
  bool stg = false, skill = false;
  unsigned se = 0, nb = 0, skc = 0, stag = 0, sasid = 0, e0 = 0;
  Ev ev;
  bool evw = false;   // an accepted decided in the cycle before
  bool le = false;
  unsigned dt = kDt0, pt = kPt0, asid = 0;
  unsigned cr = kDepth;
  // The ready bits: an entry's done or killed decided in the cycle before
  // from M then (rau_admit's levels then), with its kind; masked in a cycle
  // that sees a kill registered or ended (kv, hk0, kend).
  std::array<bool, kNG> rdy{};
  std::array<unsigned, kNG> rk{}, rc{};
};
// What the RTL shows in the next cycle (and the payload two on).
struct Exp {
  bool gev_v = false;
  unsigned pay = 0;     // {evt, tag, cause}, for the cycle after
  unsigned glive = 0, gkset = 0;
  bool sgv = false, stend = false, acc = false;
  unsigned sgtag = 0, acc_e = 0;
  unsigned acc_w = 0, acc_gran = 0, acc_bar = 0;
  uint32_t acc_cnt = 0, acc_first = 0;
  bool le = false;
  unsigned dt = kDt0, pt = kPt0, asid = 0;
  unsigned fsel = 0, msel = 0;
};

struct Out {
  int sel = -1;   // the send: an entry, kNG intake's event, -1 none
  unsigned k = 0, c = 0, tag = 0;
  int write = -1;
  bool last = false;
};

struct Model {
  State s;
  std::map<std::string, unsigned> cov;
  void hit(const char *k) { ++cov[k]; }

  static unsigned kcz(unsigned kind) { return (kind & 4) ? 2 : kind == 0 ? 0 : 1; }

  // One cycle: the state at its start, the inputs it holds.
  Out cycle(const In &in) {
    Out o;
    State &m = s;
    const bool khost = in.kkind == 0, kmc = (in.kkind & 4) != 0;
    const unsigned kc = kcz(in.kkind);
    const bool knh = in.kv && !khost;
    // M(d): what the model did at the cycle before's end (startKill's and
    // endKill's marks; the staged grid; the machine check's waiting event).
    for (unsigned e = 0; e < kNG; ++e) {
      Entry &g = m.g[e];
      if (in.kend && in.krk != 2) g.ink = false;
      if (in.kend && in.krk == 2 && g.live) g.kset = true, g.kc = 2, g.ink = false;
      const bool st = in.kv || in.hk0;
      if (st && g.live && (!khost || ((in.kph >> e) & 1u)) && (!g.kset || kmc)) {
        g.kset = true;
        g.kc = kc;
        g.ink = in.kv;
      }
    }
    if (m.stg && knh) m.skill = true, m.skc = kc;
    if (m.ev.wmc && in.kend && in.krk == 2 && g_ctl != "mcwait") m.ev.rel = true, hit("mc_wait_released");
    const bool conv = m.evw && knh && g_ctl != "conv";
    if (conv) m.ev.k = kKill, m.ev.c = kc, hit("accepted_turned_killed");
    const bool write = m.evw && !conv;
    // The ready bits of d + 1, from M(d).
    const bool rawk = in.kv || in.hk0 || in.kend;
    std::array<bool, kNG> nrdy{};
    std::array<unsigned, kNG> nrk{}, nrc{};
    for (unsigned e = 0; e < kNG; ++e) {
      const Entry &g = m.g[e];
      if ((rawk && g_ctl != "kmask") || !g.live || !g.asent) continue;
      const bool done = !g.kset && (g.zero || (in.exh[e] && in.nol[e]));
      const bool killed = g.kset && !g.ink && (in.nol[e] || g.kc == 2);
      nrdy[e] = done || killed;
      nrk[e] = g.kset ? kKill : kDone;
      nrc[e] = g.kset ? g.kc : 0;
    }
    if (rawk) {
      bool any = false;
      for (unsigned e = 0; e < kNG; ++e) any = any || (m.g[e].live && m.g[e].asent);
      if (any) hit("ready_masked_by_kill");
    }
    // decideGridEvt, from the ready bits and the credit at d's start.
    int pick = -1;
    for (unsigned e = 0; e < kNG && pick < 0; ++e)
      if (m.rdy[e]) pick = int(e);
    const bool want = pick >= 0 || m.ev.v;
    if (want && m.cr == 0) hit("credit_wait");
    if (want && m.cr > 0) {
      if (pick >= 0 && !(g_ctl == "prio" && m.ev.v)) {
        const Entry &g = m.g[unsigned(pick)];
        o.sel = pick;
        o.k = m.rk[unsigned(pick)];
        o.c = m.rc[unsigned(pick)];
        o.tag = g.tag;
        if ((o.k == kKill) != g.kset) hit("ready_kind_before_kill");
        if (m.ev.v) hit("entry_before_event");
        if (o.k == kDone) hit(g.zero ? "done_zero_ctas" : "done");
        else hit(o.c == 0 ? "killed_host" : o.c == 1 ? "killed_fault" : "killed_mc");
        if (o.k == kKill && o.c == 2 && !in.nol[unsigned(pick)]) hit("mc_skips_drain");
      } else {
        o.sel = kNG;
        o.k = m.ev.k;
        o.c = m.ev.c;
        o.tag = m.ev.tag;
        if (o.k == kAcc) hit("accepted");
        else if (o.k == kErr) hit(o.c == 0 ? "error_T" : o.c == 1 ? "error_spm" : o.c == 2 ? "error_bar" : o.c == 3 ? "error_tag" : "error_asid");
        else hit(o.c == 0 ? "staged_killed_host" : o.c == 1 ? "staged_killed_fault" : "staged_killed_mc");
      }
    }
    // The intake write, then the sends' effects (post_).
    if (write) {
      Entry &g = m.g[m.ev.e];
      g.live = true, g.asent = false, g.kset = false, g.ink = false, g.kc = 0;
      o.write = int(m.ev.e);
    }
    unsigned snap = 0;   // the table as takeCfg and takeBeat read it: before the frees
    for (unsigned e = 0; e < kNG; ++e) snap |= unsigned(m.g[e].live) << e;
    const unsigned live_d = [&] {   // M(d)'s live, for beat 0's pick
      unsigned v = 0;
      for (unsigned e = 0; e < kNG; ++e) v |= unsigned(m.g[e].live) << e;
      return write ? v & ~(1u << m.ev.e) : v;
    }();
    const bool evres = m.ev.v || m.ev.wmc;
    const unsigned evres_e = m.ev.e;
    if (o.sel >= 0 && o.sel < int(kNG)) {
      Entry &g = m.g[unsigned(o.sel)];
      g.live = g.asent = g.kset = g.ink = false;
      g.kc = 0;
    } else if (o.sel == int(kNG)) {
      if (m.ev.k == kAcc) m.g[m.ev.e].asent = true;
      m.ev.v = false;
    }
    m.cr = m.cr - (o.sel >= 0 ? 1 : 0) + (in.cr ? 1 : 0);
    if (o.sel >= 0 && o.sel < int(kNG)) nrdy[unsigned(o.sel)] = false;
    m.rdy = nrdy, m.rk = nrk, m.rc = nrc;
    m.evw = false;
    // takeCfg (the asid check reads it after).
    if (in.cfgc) {
      m.le = in.le, m.dt = in.dt, m.pt = in.pt, m.asid = in.asid;
      if (in.kreq && in.kgrid != 0xff && m.stg && in.kgrid == m.stag && !in.dead) hit("staged_kill_same_cycle_req");
    }
    // takeBeat.
    if (in.gvc) {
      if (!m.stg) {
        if (in.dead) {
          hit("beat_dropped_dead");
        } else {
          unsigned free = ~live_d & ((1u << kNG) - 1);
          if (evres) free &= ~(1u << evres_e);
          unsigned e = 0;
          while (e < kNG && !((free >> e) & 1u)) ++e;
          m.stg = true;
          m.se = e;
          m.nb = 1;
          const bool kgnh = (in.kv && !khost) || (!in.kv && in.kwait && in.krk != 0);
          m.skill = kgnh;
          m.skc = in.kv ? kc : in.krk;
          if (kgnh) hit("beat0_in_kill");
          m.stag = unsigned(in.data & 0xff);
          m.sasid = unsigned((in.data >> 8) & 0xff);
          const unsigned th = unsigned((in.data >> 16) & 0x7ff), gr = unsigned((in.data >> 32) & 0x7ff),
                         br = unsigned((in.data >> 27) & 0x1f);
          m.e0 = unsigned(th == 0 || th > kTmax) | unsigned(gr > kGmax) << 1 | unsigned(br > kBmax) << 2;
          Entry &g = m.g[e];
          g.tag = m.stag, g.th = th, g.bar = br, g.gran = gr;
          g.wrote |= 1u;
        }
      } else {
        Entry &g = m.g[m.se];
        const unsigned b = m.nb;
        const uint64_t d = in.data;
        g.wrote |= 1u << b;
        if (b == 1) g.cnt = uint32_t(d), g.first = uint32_t(d >> 32), g.zero = uint32_t(d) == 0;
        else g.pay[b - 2] = (b == 3 || b == 4 || b == 8) ? d & mask(48) : d;
        if (b < 8) {
          ++m.nb;
        } else {
          // The intake's decision.
          o.last = true;
          m.stg = false;
          const bool hs = in.cfgc && in.kreq && in.kgrid != 0xff && in.kgrid == m.stag && !in.dead;
          const bool ph = ((in.kph >> kNG) & 1u) || hs;
          const bool kil = m.skill || ph;
          const unsigned kcause = (ph && !m.skill) ? 0 : m.skc;
          Ev v;
          v.e = m.se;
          v.tag = m.stag;
          if (kil) {
            v.k = kKill, v.c = kcause;
            const bool mcrun = (in.kv && kmc) || (in.kwait && in.krk == 2);
            if (kcause == 2 && mcrun && g_ctl != "mcwait") v.wmc = true, hit("mc_wait");
            else v.v = true;
            if (ph && !m.skill) hit(hs && !((in.kph >> kNG) & 1u) ? "staged_host_same_cycle" : "staged_host_pending");
          } else {
            int cause = -1;
            const unsigned asid = m.asid;   // cfg of this cycle included
            if (m.e0 & 1) cause = 0;
            else if (m.e0 & 2) cause = 1;
            else if (m.e0 & 4) cause = 2;
            else if (m.stag == 0xff) cause = 3, hit("error_tag_reserved");
            else {
              for (unsigned x = 0; x < kNG; ++x)
                if (((snap >> x) & 1u) && m.g[x].tag == m.stag && x != m.se) cause = 3;
              if (cause < 0 && m.sasid != asid) cause = 4;
            }
            if (cause >= 0) v.k = kErr, v.c = unsigned(cause);
            else v.k = kAcc, v.c = 0, m.evw = true;
            v.v = true;
          }
          m.ev = v;
        }
      }
    }
    if (m.ev.rel) m.ev.rel = m.ev.wmc = false, m.ev.v = true;
    return o;
  }
};

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vrau_intake> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  Model m;
  Exp exp, prev;
  bool pay_due = false;
  unsigned pay_want = 0;
  unsigned rr = 0;
  bool live = false;

  explicit Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    ctx->assertOn(g_ctl.empty());   // a control's model diverges: its mismatches tell
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vrau_intake>(ctx.get());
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
    ctx->timeInc(5);
  }
  uint64_t ld_prev = 0;   // acc_ld in the cycle before
  void chk(const char *what, uint64_t got, uint64_t want) {
    ++checked;
    if (got != want && ++fails <= 20)
      std::fprintf(stderr, "rau_intake: cycle %llu: %s %llx, want %llx\n", (unsigned long long)cyc, what,
                   (unsigned long long)got, (unsigned long long)want);
  }

  void check() {
    const State &s = m.s;
    chk("grid_evt valid", dut->gev_v_ca02h, exp.gev_v);
    if (pay_due) chk("grid_evt payload", dut->gev_ca03h, pay_want);
    chk("glive", dut->glive_ca02h, exp.glive);
    chk("gkset", dut->gkset_ca02h, exp.gkset);
    for (unsigned e = 0; e < kNG; ++e)
      if ((exp.glive >> e) & 1u) chk("gtag", get(dut->gtag_ca02h, 8 * e, 8), s.g[e].tag);
    chk("sgv", dut->sgv_ca02h, exp.sgv);
    if (exp.sgv) chk("sgtag", dut->sgtag_ca02h, exp.sgtag);
    chk("stend", dut->stend_ca03h, exp.stend);
    chk("acc_v", dut->acc_v_ca02h, exp.acc);
    // WI-51 (L1): acc_v has acc_ld the cycle before (control nolead hides it)
    if (dut->acc_v_ca02h) chk("acc_ld the cycle before acc_v", ld_prev, 1);
    ld_prev = g_ctl == "nolead" ? 0 : dut->acc_ld_ca03h;
    if (exp.acc) {
      chk("acc_e", dut->acc_e_ca02h, exp.acc_e);
      chk("acc warps", dut->acc_w_ca02h, exp.acc_w);
      chk("acc granules", dut->acc_gran_ca02h, exp.acc_gran);
      chk("acc barriers", dut->acc_bar_ca02h, exp.acc_bar);
      chk("acc cta_count", dut->acc_cnt_ca02h, exp.acc_cnt);
      chk("acc cta_count nonzero", dut->acc_nz_ca02h, exp.acc_cnt != 0);
      chk("acc first_ctaid", dut->acc_first_ca02h, exp.acc_first);
    }
    chk("launch_enable", dut->le_ca02h, exp.le);
    chk("demotion_threshold", dut->dt_ca02h, exp.dt);
    chk("progress_threshold", dut->pt_ca02h, exp.pt);
    chk("asid", dut->asid_ca02h, exp.asid);
    for (unsigned e = 0; e < kNG; ++e) {
      const Entry &g = s.g[e];
      if (!g.live) continue;
      chk("T", get(dut->gth_ca02h, 11 * e, 11), g.th);
      chk("barriers", get(dut->gbar_ca02h, 5 * e, 5), g.bar);
      chk("granules", get(dut->ggran_ca02h, 11 * e, 11), g.gran);
      chk("cta_count", get(dut->gcnt_ca02h, 32 * e, 32), g.cnt);
      chk("first_ctaid", get(dut->gfirst_ca02h, 32 * e, 32), g.first);
    }
    auto rd = [&](unsigned sel, unsigned f) -> uint64_t {
      uint64_t v = 0;
      for (unsigned e = 0; e < kNG; ++e)
        if ((sel >> e) & 1u) v |= s.g[e].pay[f];
      return v;
    };
    auto known = [&](unsigned sel, unsigned b) {
      for (unsigned e = 0; e < kNG; ++e)
        if (((sel >> e) & 1u) && !((s.g[e].wrote >> b) & 1u)) return false;
      return true;
    };
    const unsigned fs = exp.fsel, ms = exp.msel;
    if (known(fs, 2)) chk("start_pc", dut->fpc_ca02h, rd(fs, 0));
    if (known(fs, 3)) chk("code_lo", dut->fclo_ca02h, rd(fs, 1));
    if (known(fs, 4)) chk("code_hi", dut->fchi_ca02h, rd(fs, 2));
    if (known(ms, 5)) chk("launch_block", dut->mlb_ca02h, rd(ms, 3));
    if (known(ms, 6)) chk("const_base", dut->mcb_ca02h, rd(ms, 4));
    if (known(ms, 7)) chk("const_limit", dut->mcl_ca02h, rd(ms, 5));
    if (known(ms, 8)) chk("local_base", dut->mlo_ca02h, rd(ms, 6));
  }

  // lead: the valids that go out now (cfg, grid), which land next cycle;
  // land: the payloads held now. lv: the admit levels driven (noise where
  // rau_admit has not captured the entry yet).
  bool quiet = false;   // a clock-gating scenario: noise holds its last value
  void drive(const In &land, bool cfgv, bool gv, const std::array<bool, kNG> &dexh,
             const std::array<bool, kNG> &dnol, std::mt19937 &g) {
    dut->cfgv_ca00h = cfgv;
    dut->gv_ca00h = gv;
    dut->le_ca01h = land.cfgc ? land.le : quiet ? dut->le_ca01h : g() & 1;
    dut->dt_ca01h = land.cfgc ? land.dt : quiet ? dut->dt_ca01h : g() & 0xffff;
    dut->pt_ca01h = land.cfgc ? land.pt : quiet ? dut->pt_ca01h : g() & 0xff;
    dut->asid_ca01h = land.cfgc ? land.asid : quiet ? dut->asid_ca01h : g() & 0xff;
    dut->kreq_ca01h = land.cfgc ? land.kreq : quiet ? dut->kreq_ca01h : g() & 1;
    dut->kgrid_ca01h = land.cfgc ? land.kgrid : quiet ? dut->kgrid_ca01h : g() & 0xff;
    dut->gidx_ca01h = land.gvc ? land.idx : quiet ? dut->gidx_ca01h : g() & 15;
    dut->glast_ca01h = land.gvc ? land.last : quiet ? dut->glast_ca01h : g() & 1;
    dut->gdata_ca01h = land.gvc ? land.data : quiet ? dut->gdata_ca01h : (uint64_t(g()) << 32 | g());
    dut->kv_ca01h = land.kv;
    dut->hk0_ca01h = land.hk0;
    dut->kkind_ca01h = land.kkind;
    dut->kph_ca01h = land.kph;
    dut->kwait_ca01h = land.kwait;
    dut->krk_ca01h = land.krk;
    dut->kend_ca01h = land.kend;
    dut->dead_ca01h = land.dead;
    unsigned ex = 0, nl = 0;
    for (unsigned e = 0; e < kNG; ++e) ex |= unsigned(dexh[e]) << e, nl |= unsigned(dnol[e]) << e;
    dut->exh_ca01h = ex;
    dut->nol_ca01h = nl;
    dut->fsel_ca01h = land.fsel;
    dut->msel_ca01h = land.msel;
    dut->gev_cr_ca01h = land.cr;
  }

  // One cycle. rst: rst_n low now.
  Out step(const In &land, bool cfgv, bool gv, const std::array<bool, kNG> &dexh,
           const std::array<bool, kNG> &dnol, bool rst, std::mt19937 &g) {
    dut->rst_n = !rst;
    drive(land, cfgv, gv, dexh, dnol, g);
    dut->rau_core_clk = 0;
    eval();
    const bool reset_edge = (rr >> 2) & 1u;   // rst_n is flopped twice, then the flops it resets
    if (live && !reset_edge) check();
    Out o;
    if (reset_edge) {
      m.s = State{};
      exp = Exp{};
      pay_due = false;
      ld_prev = 0;
      live = true;
    } else if (live) {
      State before = m.s;
      o = m.cycle(land);
      // gkset next cycle: the kill taken as M(d)'s marks leave it, before
      // the sends' frees, on the entries live next cycle.
      unsigned ksd = 0;
      {
        State c = before;
        const bool khost = land.kkind == 0, kmc = (land.kkind & 4) != 0;
        for (unsigned e = 0; e < kNG; ++e) {
          Entry &x = c.g[e];
          if (land.kend && land.krk != 2) x.ink = false;
          if (land.kend && land.krk == 2 && x.live) x.kset = true;
          if ((land.kv || land.hk0) && x.live && (!khost || ((land.kph >> e) & 1u)) && (!x.kset || kmc)) x.kset = true;
          ksd |= unsigned(x.kset) << e;
        }
      }
      Exp n;
      n.gev_v = o.sel >= 0;
      pay_due = exp.gev_v;
      pay_want = exp.pay;
      n.pay = (o.k << 11) | (o.tag << 3) | o.c;
      unsigned gl = 0;
      for (unsigned e = 0; e < kNG; ++e) gl |= unsigned(m.s.g[e].live) << e;
      if (m.s.evw) gl |= 1u << m.s.ev.e;
      n.glive = gl;
      n.gkset = ksd & gl;
      n.sgv = m.s.stg;
      n.sgtag = m.s.stag;
      n.stend = o.last;
      n.acc = m.s.evw;
      n.acc_e = m.s.ev.e;
      if (n.acc) {
        const Entry &x = m.s.g[m.s.ev.e];
        n.acc_w = (x.th + 31) / 32, n.acc_gran = x.gran, n.acc_bar = x.bar;
        n.acc_cnt = x.cnt, n.acc_first = x.first;
      }
      n.le = m.s.le, n.dt = m.s.dt, n.pt = m.s.pt, n.asid = m.s.asid;
      n.fsel = land.fsel, n.msel = land.msel;
      exp = n;
    }
    rr = ((rr << 1) | unsigned(rst)) & 7u;
    dut->rau_core_clk = 1;
    eval();
    ++cyc;
    return o;
  }
};

// The rest of RAU and CRU.
struct World {
  std::mt19937 rng;
  explicit World(unsigned seed) : rng(seed) {}
  bool quiet = false;   // a clock-gating scenario: noise holds its last value
  unsigned q_kkind = 0, q_kph = 0, q_krk = 0;
  std::array<bool, kNG> q_dexh{}, q_dnol{};
  bool coin(double p) { return std::uniform_real_distribution<double>(0, 1)(rng) < p; }
  unsigned pick(unsigned n) { return rng() % n; }

  // CRU
  int beat = -1;           // the next beat of the grid being sent, -1 none
  bool waiting = false;    // its intake event has not gone
  int release_at = -1;
  unsigned free_cnt = kNG;
  unsigned asid = 0;
  std::array<uint64_t, 9> beats{};
  unsigned last_tag = 0;
  // rau_kill
  int kst = 0;             // 0 idle, 1 waiting
  int wait_left = 0;
  unsigned krk = 0;
  bool dead = false, ph8 = false, stend_seen = false;
  // rau_admit: per entry, CTAs admitted and live; captured a cycle after the write
  std::array<uint32_t, kNG> adm{}, lv{};
  std::array<int64_t, kNG> fresh_at{};
  std::deque<int> credits;   // cycles left per credit in flight
  bool slow_cr = false;

  void reset() {
    beat = -1, waiting = false, release_at = -1, free_cnt = kNG, asid = 0;
    kst = 0, wait_left = 0, krk = 0, dead = false, ph8 = false;
    adm.fill(0), lv.fill(0), fresh_at.fill(-1);
    credits.clear();
  }

  uint64_t beat0(const State &s, unsigned load_mix) {
    unsigned tag;
    const unsigned r = pick(100);
    auto used = [&](unsigned t) {
      for (unsigned e = 0; e < kNG; ++e)
        if (s.g[e].live && s.g[e].tag == t) return true;
      return false;
    };
    if (r < 4) {
      tag = 0;
      for (unsigned e = 0; e < kNG; ++e)
        if (s.g[e].live) tag = s.g[e].tag;   // a live tag again: error 3
    } else if (r < 7) {
      tag = 0xff;   // the machine check's tag: refused, error 3 (WA re:TI-791)
    } else {
      do tag = pick(255);
      while (used(tag));
    }
    last_tag = tag;
    unsigned th = 1 + pick(kTmax), gr = pick(kGmax + 1), br = pick(kBmax + 1);
    const unsigned q = pick(100);
    if (q < 3) th = 0;
    else if (q < 6) th = kTmax + 1 + pick(900);
    else if (q < 9) gr = kGmax + 1 + pick(900);
    else if (q < 12) br = kBmax + 1 + pick(15);
    (void)load_mix;
    const unsigned as = pick(100) < 4 ? (asid + 1 + pick(200)) & 0xff : asid;
    return uint64_t(tag) | uint64_t(as) << 8 | uint64_t(th) << 16 | uint64_t(br) << 27 | uint64_t(gr) << 32;
  }

  // The leads and payloads of one cycle. land: the payloads of the leads
  // sent in the cycle before (filled in by the caller). Returns the leads.
  void cru(const State &s, In &lead, bool &cfgv, bool &gv, double load, int64_t now) {
    cfgv = gv = false;
    if (release_at >= 0 && now >= release_at) waiting = false, release_at = -1;
    // a beat
    if (beat < 0 && !waiting && free_cnt > 0 && coin(0.08 * load) && !(dead && !coin(0.05))) {
      beat = 0;
      beats[0] = beat0(s, 0);
      const unsigned cnt = pick(100) < 8 ? 0 : 1 + pick(6);
      const uint32_t first = pick(100) < 10 ? uint32_t(0xffffffffu - cnt) : uint32_t(rng() % (0xffffffffull - cnt));
      beats[1] = uint64_t(cnt) | uint64_t(first) << 32;
      for (unsigned b = 2; b < 9; ++b) beats[b] = uint64_t(rng()) << 32 | rng();
    }
    if (beat >= 0 && coin(0.7)) {
      gv = true;
      lead.gvc = true;
      lead.idx = unsigned(beat);
      lead.last = beat == 8;
      lead.data = beats[unsigned(beat)];
      if (beat == 0 && !dead) --free_cnt;
      if (beat == 8) {
        waiting = !dead || s.stg;   // a dropped grid has no event
        beat = -1;
      } else {
        ++beat;
      }
    }
    // cfg
    if (coin(0.03 * load + 0.002)) {
      cfgv = true;
      lead.cfgc = true;
      lead.le = coin(0.8);
      lead.dt = pick(100);
      lead.pt = pick(16);
      bool quiet = !s.stg && beat < 0 && !waiting && !s.ev.v && !s.ev.wmc;
      for (unsigned e = 0; e < kNG; ++e) quiet = quiet && !s.g[e].live;
      if (quiet && coin(0.3)) asid = pick(256);
      lead.asid = asid;
      lead.kreq = coin(0.3);
      lead.kgrid = (s.stg || beat >= 0) && coin(0.6) ? last_tag : pick(256);
      if (coin(0.05)) lead.kgrid = 0xff;
    }
  }

  // rau_kill's flops for this cycle (they reflect a kill decided at the
  // cycle before's end). sgv/sgtag/cfg as rau_kill read them in the cycle
  // before, for the staged bit.
  void kill(In &in, const State &s, double load, double mc_p, bool hs_prev, bool stend_prev) {
    in.kv = in.hk0 = in.kend = false;
    in.kkind = quiet ? q_kkind : pick(8);
    in.kph = quiet ? q_kph : pick(512) & ~(1u << kNG);
    // the staged bit: set by a host kill of the staged tag, cleared by
    // rau_kill's capture of stend (a cycle after it), or a machine check
    if (stend_seen) ph8 = false;
    stend_seen = stend_prev;
    if (hs_prev) ph8 = true;
    if (kst == 1) {
      if (--wait_left <= 0) {
        in.kend = true;
        kst = 0;
        if (krk == 2) dead = true;
      } else if (krk != 2 && coin(mc_p * 20)) {
        in.kv = true, in.kkind = 4 + pick(4);
        krk = 2, wait_left = 2 + pick(40);
        ph8 = false;
      }
    } else if (!dead && coin(0.015 * load + mc_p)) {
      const unsigned r = pick(100);
      unsigned kind, ph = 0;
      if (coin(mc_p * 50)) kind = 4 + pick(4);
      else if (r < 55) kind = 0;
      else kind = 1;
      if (kind == 0) {
        for (unsigned e = 0; e < kNG; ++e)
          if (s.g[e].live && !s.g[e].kset && coin(0.4)) ph |= 1u << e;
        if (coin(0.1)) ph |= 1u << pick(kNG);   // a stale bit: an entry not live
        if (coin(0.35)) {
          in.hk0 = true, in.kkind = 0, in.kph = ph;
          goto done;
        }
      }
      in.kv = true, in.kkind = kind, in.kph = kind == 0 ? ph : in.kph;
      krk = kind == 0 ? 0 : kind == 1 ? 1 : 2;
      kst = 1, wait_left = 2 + pick(load > 0.5 ? 60 : 20);
      if (krk == 2) ph8 = false;
    }
  done:
    in.kph = (in.kph & ((1u << kNG) - 1)) | (unsigned(ph8) << kNG);
    in.kwait = kst == 1 && !in.kv ? true : (kst == 1 && in.kv && krk == 2 && wait_left > 0 ? false : false);
    if (kst == 1 && !in.kv) in.kwait = true;
    // a preempting machine check's kv: the wait goes on beside it
    if (in.kv && kst == 1 && (in.kkind & 4)) in.kwait = wait_left > 0 && krk == 2 && false;
    in.krk = kst == 1 || in.kend ? krk : quiet ? q_krk : pick(4) & 3;
    if (in.kend) in.krk = krk;
    q_kkind = in.kkind, q_kph = in.kph & ((1u << kNG) - 1), q_krk = in.krk;
    in.dead = dead;   // set with the machine check's kend
  }

  // rau_admit: admissions and drains; levels as of the cycle before.
  void admit(In &in, std::array<bool, kNG> &dexh, std::array<bool, kNG> &dnol, const State &s, double load,
             int64_t now) {
    for (unsigned e = 0; e < kNG; ++e) {
      const Entry &g = s.g[e];
      in.exh[e] = g.cnt > 0 && adm[e] == g.cnt;
      in.nol[e] = lv[e] == 0;
      const bool noise = !g.live || now == fresh_at[e];
      dexh[e] = noise ? (quiet ? q_dexh[e] : coin(0.5)) : in.exh[e];
      dnol[e] = noise ? (quiet ? q_dnol[e] : coin(0.5)) : in.nol[e];
      q_dexh[e] = dexh[e], q_dnol[e] = dnol[e];
      if (!g.live) in.exh[e] = dexh[e], in.nol[e] = dnol[e];
      if (now == fresh_at[e]) {   // rau_admit has not captured the entry: the levels are not its
        if (g_ctl == "fresh") in.exh[e] = dexh[e], in.nol[e] = dnol[e];
        else in.exh[e] = false, in.nol[e] = true;
      }
    }
    // this cycle's admissions and drains, seen next cycle
    for (unsigned e = 0; e < kNG; ++e) {
      const Entry &g = s.g[e];
      if (!g.live || now <= fresh_at[e] + 2) continue;
      if (!g.kset && !dead && adm[e] < g.cnt && coin(0.08 * load + 0.01)) ++adm[e], ++lv[e];
      if (lv[e] && coin(g.kset ? 0.05 : 0.02 * load + 0.004)) --lv[e];
    }
  }
  void written(unsigned e, int64_t now) {
    adm[e] = 0, lv[e] = 0;
    fresh_at[e] = now + 1;
  }
};

int run(const std::string &scenario, const char *vcd) {
  Bench b(vcd);
  World w(0x1a7a);
  const bool cg = !scenario.empty();
  const unsigned segs = cg ? 1 : 60;
  In pend;
  for (unsigned seg = 0; seg < segs; ++seg) {
    w.reset();
    pend = In{};
    std::array<bool, kNG> dz{};
    for (unsigned i = 0; i < 4; ++i) b.step(In{}, false, false, dz, dz, true, w.rng);
    for (unsigned i = 0; i < 3; ++i) b.step(In{}, false, false, dz, dz, false, w.rng);
    b.quiet = w.quiet = cg;
    const double load = cg ? (scenario == "idle" ? 0.0 : scenario == "medium" ? 0.3 : 1.0)
                           : (seg % 4 == 1 ? 0.3 : 1.0);
    const double mc_p = cg ? 0.0 : (seg % 6 == 2 ? 0.003 : 0.0002);
    w.slow_cr = !cg && seg % 5 == 3;
    const unsigned n = cg ? (scenario == "idle" ? 3000 : 6000) : 5000;
    bool hs_prev = false, stend_prev = false;
    for (unsigned i = 0; i < n; ++i) {
      const int64_t now = int64_t(b.cyc);
      const State &s = b.m.s;
      In land = pend;
      In lead;
      bool cfgv, gv;
      w.cru(s, lead, cfgv, gv, load, now);
      w.kill(land, s, load, mc_p, hs_prev, stend_prev);
      std::array<bool, kNG> dexh{}, dnol{};
      w.admit(land, dexh, dnol, s, load, now);
      // The one-hot reads scale with the load in a clock-gating scenario
      // (none in idle); random runs add non-one-hot noise.
      const double sel_p = cg ? 0.3 * load : 0.3;
      land.fsel = w.coin(sel_p) ? 1u << w.pick(kNG) : (!cg && w.coin(0.05)) ? w.pick(256) : 0;
      land.msel = w.coin(sel_p) ? 1u << w.pick(kNG) : 0;
      // credits
      land.cr = false;
      for (auto &c : w.credits) --c;
      if (!w.credits.empty() && w.credits.front() <= 0) land.cr = true, w.credits.pop_front();
      hs_prev = land.cfgc && land.kreq && land.kgrid != 0xff && s.stg && land.kgrid == s.stag && !land.dead;
      const Out o = b.step(land, cfgv, gv, dexh, dnol, false, w.rng);
      stend_prev = o.last;
      if (b.dut->gev_v_ca02h) w.credits.push_back(1 + int(w.pick(w.slow_cr ? 40 : 5)));   // the RTL's sends
      if (o.sel >= 0) {
        if (o.sel == int(kNG)) {
          w.release_at = now + 2 + w.pick(4);
          if (o.k != kAcc) ++w.free_cnt;
        } else {
          ++w.free_cnt;
        }
      }
      if (o.write >= 0) w.written(unsigned(o.write), now);
      pend = lead;
    }
    // The last cycle's leads land, with nothing new, before the next reset
    // (rst_n is flopped twice: the flops still run for two cycles).
    {
      std::array<bool, kNG> dexh{}, dnol{};
      In land = pend;
      land.dead = w.dead;
      w.admit(land, dexh, dnol, b.m.s, 0.0, int64_t(b.cyc));
      const Out o = b.step(land, false, false, dexh, dnol, false, w.rng);
      (void)o;
    }
  }
  static const char *const need[] = {
      "accepted", "done", "done_zero_ctas", "killed_host", "killed_fault", "killed_mc", "mc_skips_drain",
      "error_T", "error_spm", "error_bar", "error_tag", "error_tag_reserved", "error_asid", "staged_killed_host",
      "staged_killed_fault", "staged_killed_mc", "staged_host_pending", "staged_host_same_cycle",
      "mc_wait", "mc_wait_released", "ready_masked_by_kill", "ready_kind_before_kill", "accepted_turned_killed", "credit_wait", "entry_before_event",
      "beat0_in_kill", "beat_dropped_dead"};
  unsigned miss = 0;
  if (!cg)
    for (const char *k : need)
      if (!b.m.cov.count(k)) {
        std::fprintf(stderr, "rau_intake: coverage %s not hit\n", k);
        ++miss;
      }
  const bool ok = b.fails == 0 && miss == 0 && b.checked > 0;
  std::printf("rau_intake%s%s: %s, %llu cycles, %u checks, %u mismatches, %u coverage points missed: %s\n",
              g_ctl.empty() ? "" : ", control ", g_ctl.c_str(), cg ? scenario.c_str() : "random",
              (unsigned long long)b.cyc, b.checked, b.fails, miss, ok ? "PASS" : "FAIL");
  if (!cg) {
    std::printf("rau_intake coverage:");
    for (const char *k : need) std::printf(" %s=%u", k, b.m.cov.count(k) ? b.m.cov[k] : 0);
    std::printf("\n");
  }
  return ok ? 0 : 1;
}

}  // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  g_argv = argv;
  std::string scenario;
  const char *vcd = nullptr;
  for (int i = 1; i + 1 < argc; ++i)
    if (!std::strcmp(argv[i], "--control")) g_ctl = argv[i + 1];
  for (int i = 1; i + 2 < argc; ++i)
    if (!std::strcmp(argv[i], "--cg")) {
      scenario = argv[i + 1];
      vcd = argv[i + 2];
      if (scenario != "idle" && scenario != "medium" && scenario != "high") {
        std::fprintf(stderr, "rau_intake: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd);
}
