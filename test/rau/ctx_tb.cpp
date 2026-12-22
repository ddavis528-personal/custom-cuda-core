//===-- ctx_tb.cpp - rau_ctx against a value model --------------------------===//
//
// Drives rtl/rau/rau_ctx.sv and holds its outputs, every cycle, to a value
// model of the RAU tab's contexts in the model's terms (sim/rau/rau_core.cpp:
// decideDemote(), tryDemote(), decideFallback(), decideAlloc(), decideSlot(),
// decideMig(), sendFree(), freeContext(), sendActivate(), sendAdmission(),
// takeDrained(), takeStatus(), takeMigDone(), takeReady(), the kill's start
// and end, flushJoins(), fallbackCount()), at the RTL's documented timing
// (rtl/rau/rau_ctx.sv's header; sim/rau/notes/ctx-design.md) and the model
// alignments WA ruled: the admission's contexts, its slot's row and
// unexited written at the end of the cycle after adm_v (X2, re:WI-62); the
// kill's end applied at the end of kend's cycle, which counts as a kill
// (re:WI-61 Q3 (b)); the fallback count read from the cycle's start: its
// order, tier 1 and kill (WI-65).
// The ready order is a list here, as in the model, not the RTL's matrix.
//
// The bench plays the rest of RAU and its neighbours:
// - rau_admit: admissions into free contexts and drain-readable slots
//   (adm_v, no lead), its payload held to the next, the slots' age matrix.
// - rau_intake: the cfg image, T per grid entry, and the fet_launch fields a
//   cycle after rau_ctx's fsel (its own flop); miu_cta's fields by the
//   admission's grid.
// - rau_kill: host, fault and machine-check kills (kv, the wait, kend, the
//   mask from the cycle after kv), a pending fault (kpf), dead after a
//   machine check, counter clears.
// - OOE: status (stalls with and without an MLC miss, exits, fault_taken),
//   drained after a demote (refused at times, always after an exit);
//   SYU's and MIU's ready after a demote, a stale one at times; PCA's
//   mig_done after each trio; every channel's credits, at times slowly.
//
// Runs: random segments. --cg <idle|medium|high> <vcd> runs one clock-gating
// scenario (tools/check-cg.py). --control <c> breaks one rule in the model,
// and the run must fail (test/rau/run-rtl.sh):
//   kendlate  the kill's end applied a cycle after kend's
//   kvopen    kv's cycle not masked by rau_ctx's own copy of the kill's mask
//   dropkeep  a send dropped at the send stage keeps its credit a cycle more
//   norank    a tier-1 release leaves the ranks above it
//   fbkill    the fallback count runs during a kill
//   ageorder  the free-slot pick takes the lowest context, not the oldest CTA
//   nobu      CSR BRINGUP (0x34) (demote off, restore off) not read (WA re:WI-61 Q4)
// Exit 0 only with no mismatch and every coverage point hit (outside --cg).
//===----------------------------------------------------------------------===//
#include "Vrau_ctx.h"
#include "Vrau_ctx___024root.h"
#include "verilated.h"
#include "verilated_vcd_c.h"
#include "ccv_params.h"

#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <functional>
#include <map>
#include <memory>
#include <random>
#include <string>
#include <vector>

namespace {

constexpr unsigned kNW = 32, kNT = 4, kNS = 8, kNG = 8, kNP = 31, kDepth = 4, kNCN = 10, kDrr = 3;
constexpr unsigned kMigMax = 4, kMoThresh = 3;
constexpr unsigned kCidx[kNCN] = {0, 7, 8, 9, 10, 11, 12, 13, 14, 15};
// the RTL unit's knobs (cg-units.json; the defaults)
constexpr unsigned kDemote = 0;
// CTX_CONC, CTX_PLACES: run-rtl.sh's second build, CONC = 0 (the cap at one
// migration) and PLACES = 4 (the places run short: decline_place)
#ifndef CTX_CONC
#define CTX_CONC 1
#endif
constexpr bool kEvict = false, kSwap = false, kRestore = true, kProv = false, kConc = CTX_CONC, kFallback = true;
#ifndef CTX_PLACES
#define CTX_PLACES 31
#endif
constexpr unsigned kSlotOrd = 2, kPlaces = CTX_PLACES;

std::string g_ctl;
uint64_t g_seed = 12345;
int g_argc;
char **g_argv;

template <typename T> void put(T &s, unsigned lsb, unsigned w, uint64_t v) {
  for (unsigned i = 0; i < w; ++i) {
    const unsigned b = lsb + i;
    s[b / 32] = (s[b / 32] & ~(1u << (b % 32))) | (uint32_t((v >> i) & 1u) << (b % 32));
  }
}
template <typename T> uint64_t get(const T &s, unsigned lsb, unsigned w) {
  uint64_t v = 0;
  for (unsigned i = 0; i < w; ++i) {
    const unsigned b = lsb + i;
    v |= uint64_t((s[b / 32] >> (b % 32)) & 1u) << i;
  }
  return v;
}
unsigned pop(uint64_t v) { return unsigned(__builtin_popcountll(v)); }

enum : unsigned { kCrAo, kCrDm, kCrSy, kCrMc, kCrFl, kCrRm, kCrFm, kCrPm, kNCr };
enum St : unsigned { F = 0, Q = 1, A = 2, D = 3, DX = 4, PK = 5, PD = 6, R = 7 };

struct Grid {   // rau_intake's per-entry fields
  unsigned T = 1;
  uint64_t pc = 0, clo = 0, chi = 0, lb = 0, cb = 0, cl = 0, lo = 0;
};

// What the bench drives in a cycle. A take's payload is in the cycle its
// lead's capture lands; the lead (stv, ...) is the cycle before.
struct In {
  bool stv = false, drv = false, mdv = false, syv = false, mrv = false;
  bool st = false, ft = false, stl = false, mlc = false, ex = false;
  unsigned stw = 0, ret = 0, mo = 0;
  bool dr = false, dref = false;
  unsigned drw = 0;
  bool md = false, mdd = false, ue = false;
  unsigned mdw = 0;
  bool sy = false, mr = false;
  unsigned syw = 0, mrw = 0;
  // PF-63/64: status's waiting; CRU's timed and DCU's monitored wake (lead, then the take)
  bool wt = false, twv = false, mwv = false, tw = false, mw = false;
  unsigned tww = 0, mww = 0;
  unsigned twvw = 0, mwvw = 0;   // the id on the wire, with its valid (a broadcast: one beat)
  std::array<bool, kNCr> cr{};
  // rau_admit (the payload held from one adm_v to the next)
  bool av = false;
  unsigned as = 0, ag = 0, asb = 0, asl = 0, abb = 0, abc = 0, aw = 0;
  uint32_t am = 0, act = 0;
  uint64_t syg = 0;
  std::array<uint32_t, kNS> sct{};   // rau_admit's sctaid, each slot's, written at its admission (Q5)
  // rau_intake
  unsigned dt = 0, pt = 0, asid = 0;
  // rau_kill
  bool kv = false, kwait = false, kend = false, dead = false, kpf = false, cclr = false;
  unsigned bu = 0;   // rau_kill's CSR BRINGUP (0x34): bit 0 demote off, bit 1 restore off
  unsigned kkind = 0, kph = 0, krk = 0, cclri = 0;
  uint32_t kmask = 0;
};

struct Sends {
  bool ao = false, dm = false, sy = false, mc = false, fl = false, mg = false;
  unsigned ao_op = 0, ao_w = 0, ao_t = 0, ao_wic = 0, ao_bc = 0, ao_s = 0;
  uint32_t ao_ct = 0;
  unsigned dm_w = 0;
  unsigned sy_op = 0, sy_s = 0, sy_bb = 0, sy_bc = 0, sy_w = 0, sy_ll = 0;
  uint32_t sy_m = 0;
  unsigned mc_s = 0, mc_sb = 0, mc_sl = 0;
  uint64_t mc_lb = 0, mc_cb = 0, mc_cl = 0, mc_lo = 0;
  unsigned fl_w = 0, fl_t = 0, fl_as = 0, fl_s = 0;
  uint64_t fl_pc = 0, fl_clo = 0, fl_chi = 0;
  uint32_t fl_m = 0;
  unsigned mg_w = 0, mg_t = 0, mg_p = 0;
  bool mg_d = false;
  unsigned mg_as = 0; uint64_t mg_clo = 0, mg_chi = 0;   // fet_mig's asid and code bounds (direction 1)
  uint32_t clr = 0;   // rau_dcu_clr (PF-63/64)
  bool dm_wait = false, dm_woken = false;   // the bench's: a WAIT trigger's demote (CRU or DCU readies it, not SYU), and woken with it
};

struct Ctx {
  St st = F;
  unsigned t1 = 0, cta = 0, wic = 0, pl = 0, xa = 0;
  bool rm = false, rs = false, rst = false, prv = false, ow = false;
  bool fp = false, ap = false, bp = false, d0 = false;
};
struct Slot {
  unsigned gr = 0, bb = 0, bc = 0, ag = 0;
  uint32_t ct = 0;
  bool cp = false, cs = false, sf = false, rt = false;
  bool used = false;   // the bench's: admitted at least once (its fields are defined)
};

// The value model: M(t) and the cycle's step.
struct Model {
  std::array<Ctx, kNW> c{};
  std::vector<unsigned> ord;   // the ready order, oldest first
  std::array<bool, kNT> t1v{};
  std::array<unsigned, kNT> t1c{};
  std::array<int, kNT> t1r{};
  std::array<Slot, kNS> s{};
  uint32_t pf = (kPlaces >= 32 ? ~0u : ((1u << kPlaces) - 1));
  unsigned prs = 0, mig = 0, unx = 0;
  bool tgv = false, tgl = false;
  bool tgwt = false, tgwk = false;   // the trigger's waiting, and a wake that landed with it (PF-63/64)
  unsigned tgw = 0, tgr = 0, tgm = 0;
  unsigned fbc = 0;
  bool fbf = false, fbr = false;
  bool fbxf = false;   // CCV_MUT_FB_EXIT_FOREVER's flag, mirrored so only fb_live can catch it
  int fbw = -1;
  unsigned fbrw = 0, fbrt = 0;
  bool fbg = false;   // WA re:WI-98 (a): the reservation's gap cycle (the RTL's fbgs_q); fbr follows a cycle later
  bool fbrc = false;  // WA re:WI-99 (P1): the reserved waiter took its slot last cycle (the RTL's fbrc_q); fbr clears a cycle on
  unsigned fbgw = 0, fbgt = 0;
  bool fnv = false, d1v = false, apq = false;
  bool wk = false, wsent = false;   // the trio's wake level last cycle, and a dir-1 send since it rose (re:PI-24)
  unsigned wage = 0;                // its age then
  bool admc = false, mcq = false;   // X2: adm_v captured; miu_cta went with it
  unsigned fnw = 0, fnt = 0, d1w = 0, d1t = 0, d1p = 0;
  std::array<unsigned, 6> dcq{};
  std::array<bool, 4> evq{};
  std::array<uint32_t, kNCN> cnt{};
  bool ccc = false, kvq = false;
  unsigned cci = 0;
  std::array<unsigned, kNCr> cr{};
  // the kill at the send stage (WA re:WI-113 (4); PI-7 (3)): last cycle's
  // restore-allocate or trio for a warp in the kill now does not go; its
  // credit, counted spent for this cycle's decisions, comes back after them
  Sends lo{};
  bool dao = false, dmg = false, dao1 = false, dmg1 = false, dao2 = false, dmg2 = false;
  // outputs held in flops
  bool sfv = false, rf = false;
  unsigned sfs = 0, fsel = 0, fw = 0;
  bool fwv = false;
  // control kendlate: the end held a cycle
  bool kend_late = false;
  unsigned krk_late = 0;
  uint32_t kmask_late = 0;
  // option D (WA rev 137): a decision reads V(t-1), the rows as the last
  // cycle began (pv), and the in-flight state, what the last cycle decided:
  // its events' contexts (lifm), its pick's tier-1 slot (lslot), and each
  // lowest-pending choice (lf free, la activate, lb bind, ld dir-0 retry,
  // ls syu free's slot, lp the bind's place), which the RTL steps past.
  struct Rows {
    std::array<Ctx, kNW> c{};
    std::array<bool, kNT> t1v{};
    std::array<unsigned, kNT> t1c{};
    std::array<int, kNT> t1r{};
    std::array<Slot, kNS> s{};
    uint32_t pf = 0;
    unsigned prs = 0, mig = 0, unx = 0;
    std::vector<unsigned> ord;
  };
  Rows pv;
  bool pvv = false;
  uint32_t lifm = 0;
  bool ldmd = false;   // a demotion decided last cycle (the RTL's edmv_q)
  unsigned buq = 0;    // bu, a cycle late
  int lslot = -1, lf = -1, la = -1, lb = -1, ld = -1, ls = -1, lp = -1;
  // the two-cycle pick (WA rev 145, 147): stage 1's candidates, registered
  struct Cand { int q = -1, p = -1, o = -1, r = -1, slot = -1, rslot = -1, rw = 0, rt = 0; bool rq = false, pbq = false; };
  Cand cand;
  bool fbrd = false;   // fbr a cycle ago: the reservation as stage 1 sees it (the model's fbvis)
  unsigned stale = 0;
  std::array<Grid, kNG> *grids = nullptr;
  std::map<std::string, unsigned> hits;
  void hit(const char *k) { ++hits[k]; }

  Model() { cr.fill(kDepth); t1r.fill(-1); }
  unsigned pfc() const { return pop(pf); }
  bool inord(unsigned w) const { return std::find(ord.begin(), ord.end(), w) != ord.end(); }
  void leave(unsigned w) { ord.erase(std::remove(ord.begin(), ord.end(), w), ord.end()); }
  unsigned ranked() const {
    unsigned n = 0;
    for (unsigned t = 0; t < kNT; ++t) n += t1v[t] && t1r[t] >= 0;
    return n;
  }
  void release(unsigned w) {
    const unsigned t = c[w].t1;
    if (!t1v[t] || t1c[t] != w) return;
    const int r = t1r[t];
    t1v[t] = false;
    t1r[t] = -1;
    if (r >= 0 && g_ctl != "norank")
      for (unsigned u = 0; u < kNT; ++u)
        if (t1v[u] && t1r[u] > r) --t1r[u];
  }
  bool live(unsigned w) const { return c[w].st != F; }
  // The free-slot order (D5): a before b when its CTA is older, else its wic.
  bool precedes(unsigned a, unsigned b, uint64_t syg) const {
    if (g_ctl == "ageorder") return a < b;
    const unsigned sa = c[a].cta, sb = c[b].cta;
    if (sa != sb) return (syg >> (sa * kNS + sb)) & 1u;
    return c[a].wic < c[b].wic;
  }
  // option D (WA rev 137): the ready order is dropped; the fallback's waiter
  // is the first ready waiter in the free-slot order
  // batch join order (WA re:WI-65 (16)): the head is the oldest senior on the
  // slot order; the seniors are the waiters that stood when their batch began,
  // less those served or no longer waiting; a new batch begins when none is left
  // The order is the view's (option D): the ready and queued masks of the
  // last cycle's count; the restore switch is the cycle's own (bu_q).
  uint32_t sen = 0, rdyv = 0, isqv = 0;
  int firstWaiter(unsigned bu, uint64_t syg) {
    // 77b (WA re:WI-65 (19)): less those in flight (ifm_q: served or killed
    // last cycle), flops at the picker
    // CTX_TB_VIEW77 measures step 77 (no mask) against CCV_MUT_FB_VIEW77's
    // build, for the stale-head bin; never a pass/fail run
    static const bool v77 = std::getenv("CTX_TB_VIEW77") != nullptr;
    const uint32_t q = rdyv & ((kRestore && !(bu & 2u)) ? ~0u : isqv) & (v77 ? ~0u : ~lifm);
    rdyv = 0; isqv = 0;
    for (unsigned w : ord) {
      rdyv |= 1u << w;
      if (c[w].st == Q) isqv |= 1u << w;
    }
    sen &= q;
    if (!sen) sen = q;
    int h = -1;
    for (unsigned w = 0; w < kNW; ++w)   // the view's waiters, some of which may have left ord since
      if (((sen >> w) & 1u) && (h < 0 || precedes(w, unsigned(h), syg))) h = int(w);
    return h;
  }

  // One cycle: the decisions on M(t) and the inputs, then the next state.
  Sends step(const In &in) {
    Sends o;
    const bool killing = in.kv || in.kwait || in.kend, dead = in.dead;
    const unsigned bu = g_ctl == "nobu" ? 0u : buq;   // option D: bu as registered (the RTL's bu_q)
    uint32_t kin = 0;
    for (unsigned w = 0; w < kNW; ++w) {
      const bool k = in.kv ? g_ctl != "kvopen" && live(w) && (in.kkind != 0 || ((in.kph >> s[c[w].cta].gr) & 1u))
                           : (in.kwait || in.kend) && ((in.kmask >> w) & 1u);
      kin |= uint32_t(k) << w;
    }
    auto inkill = [&](unsigned w) { return (kin >> w) & 1u; };
    dao = lo.ao && lo.ao_op == 2 && inkill(lo.ao_w);
    dmg = lo.mg && inkill(lo.mg_w);
    if (dao) hit("restore_alloc_in_kill");
    if (dmg) hit(lo.mg_d ? "dir1_in_kill" : "dir0_in_kill");
    if ((dao || dmg) && in.kv) hit("drop_at_kill_valid");   // WA re:WI-117 (1a)(iii): a go in kill_valid's own cycle
    const Rows V = pvv ? pv : Rows{c, t1v, t1c, t1r, s, pf, prs, mig, unx, ord};
    const bool fbr0 = fbr;
    const unsigned fbrw0 = fbrw, fbrt0 = fbrt;
    const bool fbg0 = fbg;   // the gap: the victim's slot held from the pickers, fbr set from it
    const unsigned fbgt0 = fbgt;
    if (fbrc) { fbr = false; fbrc = false; }   // the delayed clear; a set this cycle wins
    if (fbg0) { fbr = true; fbrt = fbgt; fbrw = fbgw; fbg = false; }
    pv = Rows{c, t1v, t1c, t1r, s, pf, prs, mig, unx, ord};
    pvv = true;
    auto ifl = [&](unsigned w) { return (lifm >> w) & 1u; };
    uint32_t ifm_n = 0;
    const int fw0 = firstWaiter(bu, in.syg);
    // the lag WA asked stated (re:WI-65 (19)): cycles the head holds the
    // fallback while it no longer waits in the order as it stands now
    if (fw0 >= 0) {
      bool now = false;
      for (unsigned w : ord) now = now || (w == unsigned(fw0) && (c[w].st == Q || (kRestore && !(bu & 2u))));
      if (!now) hit("fb_head_stale");
      hit("fb_head_cycles");
    }
    bool all0 = true;
    for (unsigned t = 0; t < kNT; ++t) all0 = all0 && t1v[t];
    // the counters: last cycle's registered events, and a clear captured then
    {
      const unsigned inc[kNCN] = {evq[0], evq[1], dcq[0], dcq[1], dcq[2], dcq[3], dcq[4], dcq[5], evq[2], evq[3]};
      for (unsigned i = 0; i < kNCN; ++i) {
        if (ccc && cci == kCidx[i]) cnt[i] = inc[i];
        else cnt[i] = uint64_t(cnt[i]) + inc[i] > 0xffffffffull ? 0xffffffffu : cnt[i] + inc[i];
      }
    }
    std::array<unsigned, 6> dc{};
    std::array<bool, 4> ev{};
    auto cr1 = [&](unsigned ch) { return cr[ch] >= 1; };
    auto cr2 = [&](unsigned ch) { return cr[ch] >= 2; };
    const std::array<unsigned, kNS> ag0 = [&] {
      std::array<unsigned, kNS> a{};
      for (unsigned i = 0; i < kNS; ++i) a[i] = s[i].ag;
      return a;
    }();
    std::array<unsigned, kNW> xa0{};
    for (unsigned w = 0; w < kNW; ++w) xa0[w] = c[w].xa;
    // ages advance; an event below overrides
    for (auto &x : s) x.ag = std::min(x.ag + 1, kDrr);
    for (auto &x : c) x.xa = std::min(x.xa + 1, kDrr);

    // ---- 1. the pairs already started
    if (fnv) {
      o.fl = true;
      o.fl_w = fnw; o.fl_t = fnt;
      const Ctx &x = c[fnw];
      const Grid &g = (*grids)[s[x.cta].gr];
      o.fl_pc = g.pc; o.fl_clo = g.clo; o.fl_chi = g.chi; o.fl_as = in.asid; o.fl_s = x.cta;
      const int nl = int(g.T) - int(32 * x.wic);
      o.fl_m = nl >= 32 ? ~0u : nl <= 0 ? 0u : ((1u << nl) - 1);
    }
    if (d1v) {
      o.mg = true; o.mg_w = d1w; o.mg_t = d1t; o.mg_d = true; o.mg_p = d1p;
      const Grid &g = (*grids)[s[c[d1w].cta].gr];
      o.mg_as = in.asid; o.mg_clo = g.clo; o.mg_chi = g.chi;   // direction 1 only; 0 otherwise
    }

    // ---- 2. demotion
    const bool fbf0 = fbf;   // the RTL's fbf_q: this cycle's fallback sets fbf after
    bool dmd = false, dmw = false;   // dmw: a woken WAIT trigger's demote (ready_syu set)
    unsigned v = 0;
    const bool wanted = !V.ord.empty();
    auto cap = [&](unsigned m) { return kConc ? m >= kMigMax : m > 0; };
    const unsigned mgn = V.mig + (ldmd ? 1 : 0) + (d1v ? 1 : 0);   // the RTL's mgn: V lags last cycle's demote and restore pick
    auto creds5 = [&] { return cr1(kCrDm) && cr1(kCrSy) && cr1(kCrRm) && cr1(kCrFm) && cr1(kCrPm); };
    auto tryDemote = [&](unsigned w, unsigned kind, bool st) -> bool {
      if (in.kpf) { ++dc[5]; hit("decline_kill"); return false; }
      if (cap(mgn)) { ++dc[4]; hit("decline_cap"); return false; }   // option D: the view's count, last cycle's demote and restore
      if (!(pop(V.pf) > V.prs)) { ++dc[3]; hit("decline_place"); return false; }
      if (kind == 0 && st && !kEvict && kDemote != 1) {
        const bool occ = V.unx > kNT, mo = tgm >= kMoThresh;
        if (!occ && !mo) { ++dc[0]; hit("decline_occmo3"); return false; }
        hit(occ ? "occmo3_occ" : "occmo3_count");
      }
      // PF-63/64: the WAIT trigger demotes only while a warp waits in the ready order
      if (kind == 4 && !wanted) { hit("wait_no_competitor"); return false; }
      if (st && V.c[w].rst && !V.c[w].prv && in.pt > 0 && tgr < in.pt) {
        if (kind == 0) { ++dc[1]; hit("decline_P"); return false; }
        if (kind == 4) { ++dc[1]; hit("wait_p_declined"); return false; }
        hit("barrier_exempt_P");
      }
      if ((kSwap || V.c[w].prv) && !wanted && kind != 2) return false;
      if (!creds5()) { ++dc[2]; hit("decline_credit"); return false; }
      return true;
    };
    if (tgv && (bu & 1u)) hit("bu_demote_off");
    if (tgv && kDemote != 2 && !(bu & 1u)) {
      const unsigned w = tgw;
      if (killing || dead) { ++dc[5]; hit("decline_kill"); }
      else if (V.c[w].st == A && !ifl(w) && !c[w].fp) {   // decided last cycle, or exited now: not ACTIVE
        const unsigned kind = tgl || kDemote == 1 ? 0 : tgwt ? 4 : 1;
        if (tryDemote(w, kind, true)) {
          dmd = true; v = w; hit("demote_trigger");
          if (kind == 4) { hit("wait_demoted"); dmw = tgwk; if (dmw) hit("wait_demoted_woken"); o.dm_wait = true; o.dm_woken = dmw; }
        }
      } else hit("trigger_stale");
    }
#ifdef CCV_MUT_FB_EXIT_FOREVER
    // the mutant (rau_ctx's fbxf_q): once the victim is seen exiting, the
    // fallback waits on it for good; the bench's model mutates alike
    const bool fbx0 = fbxf;
    {
      int vx = -1, bx = 1 << 30;
      for (unsigned t = 0; t < kNT; ++t) {
        if (!V.t1v[t]) continue;
        const unsigned w = V.t1c[t];
        if (V.c[w].st == A && V.t1r[t] >= 0 && V.t1r[t] < bx) bx = V.t1r[t], vx = int(w);
      }
      fbxf = (fbw < 0 || fbf0) ? false : (fbx0 || (vx >= 0 && c[unsigned(vx)].fp));
    }
#else
    const bool fbx0 = false;
#endif
    if (!dmd && kFallback && kDemote != 2 && !(bu & 1u) && in.dt != 0 && fbw >= 0 && !fbf && fbc >= in.dt && !killing && !dead && !fbx0) {
      int vic = -1, best = 1 << 30;
      for (unsigned t = 0; t < kNT; ++t) {
        if (!V.t1v[t]) continue;
        const unsigned w = V.t1c[t];
        if (V.c[w].st == A && V.t1r[t] >= 0 && V.t1r[t] < best) best = V.t1r[t], vic = int(w);   // an exiting one too: it waits
      }
      if (vic >= 0 && (ifl(unsigned(vic)) || c[unsigned(vic)].fp)) hit("fallback_inflight");   // waits for the view
      else if (vic >= 0 && tryDemote(unsigned(vic), 2, false)) {
        dmd = true; v = unsigned(vic);
        fbf = true; fbg = true; fbgt = c[v].t1; fbgw = unsigned(fbw);
        ev[3] = true;
        hit("demote_fallback");
      }
    }
    bool syu_taken = false, alloc_taken = false;
    if (dmd) {
      o.dm = true; o.dm_w = v;
      o.sy = true; o.sy_op = 2; o.sy_w = v; o.sy_s = c[v].cta;
      syu_taken = true;
      ifm_n |= 1u << v;
    }

    // ---- 3. ooe_alloc and syu_alloc: one-level static grants over wants
    // (WA rev 143): ooe_alloc FR > AC > PK, syu_alloc DT/FB > SF > AC > AD; a
    // want reads its own candidates (V, past the last cycle's choice) and
    // credits; a higher kind that wants blocks a lower one's grant.
    auto lowest = [&](auto pend, int last) {   // the lowest pending, past last cycle's choice
      for (unsigned w = 0; w < kNW; ++w)
        if (pend(w) && int(w) != last) return int(w);
      return -1;
    };
    const bool syl = cr1(kCrSy);
    const int frc = lowest([&](unsigned w) { return V.c[w].fp && !ifl(w); }, lf);
    const int acc = lowest([&](unsigned w) { return V.c[w].ap && !ifl(w); }, la);
    const bool wfr = cr1(kCrAo) && frc >= 0;               // FR's want (kill-free)
    const bool wac0 = cr1(kCrAo) && syl && acc >= 0;       // AC's want (kill-free)
    int sfc = -1;
    for (unsigned i = 0; i < kNS && sfc < 0; ++i)
      if (V.s[i].sf && !V.s[i].cp && int(i) != ls) sfc = int(i);
    const bool wsf = syl && sfc >= 0;
    int freew = -1, sfree = -1, actw = -1;
    if (wfr && !inkill(unsigned(frc))) freew = frc;
    if (freew >= 0) {
      o.ao = true; o.ao_op = 0; o.ao_w = unsigned(freew); o.ao_t = c[unsigned(freew)].t1;
      alloc_taken = true;
      ifm_n |= 1u << unsigned(freew);
    }
    if (wsf && !dmd) {
      sfree = sfc;
      const Slot &x = s[unsigned(sfree)];
      o.sy = true; o.sy_op = 0; o.sy_s = unsigned(sfree); o.sy_bc = x.bc; o.sy_bb = x.bc ? x.bb : 0;
      syu_taken = true;
      hit("syu_free");
    }
    const bool wac = wac0 && !inkill(unsigned(acc));
    if (wac && !wfr && !dmd && !wsf) {
      actw = acc;
      const unsigned w = unsigned(actw);
      o.ao = true; o.ao_op = 3; o.ao_w = w; o.ao_t = c[w].t1;
      o.sy = true; o.sy_op = 3; o.sy_w = w; o.sy_s = c[w].cta;
      alloc_taken = syu_taken = true;
      ifm_n |= 1u << w;
    }
    bool mcnow = false;
    if ((in.av || apq) && syl && cr1(kCrMc) && !dmd && !wsf && !wac) {
      mcnow = true;
      const Grid &g = (*grids)[in.ag];
      o.mc = true; o.mc_s = in.as;
      if (in.asb == in.asl) o.mc_sb = 128, o.mc_sl = 0;
      else o.mc_sb = (in.asb * 128) & 0x1ffff, o.mc_sl = (in.asl * 128 - 1) & 0x1ffff;
      o.mc_lb = g.lb; o.mc_cb = g.cb; o.mc_cl = g.cl; o.mc_lo = g.lo;
      o.sy = true; o.sy_op = 1; o.sy_s = in.as; o.sy_bc = in.abc; o.sy_bb = in.abc ? in.abb : 0;
      o.sy_m = in.am;
      unsigned last = 0;
      for (unsigned w = 0; w < kNW; ++w) if ((in.am >> w) & 1u) last = w;
      o.sy_w = last; o.sy_ll = (g.T - 1) & 31;
      syu_taken = true;
      hit(in.av ? "adm_send_now" : "adm_send_deferred");
    } else if (in.av || apq) hit("adm_wait");

    // ---- 4. the free-slot pick over two cycles (WA rev 145, 147)
    int pick = -1;
    unsigned slot = 0;
    bool to_res = false, prov = false;
    bool dir0 = false;
    for (unsigned w = 0; w < kNW; ++w) dir0 = dir0 || V.c[w].d0 || V.c[w].bp;
    // option D: the view's count, last cycle's demotion and this cycle's
    // possible one (a trigger or the fallback armed), as the RTL's infl
    const bool dpot = tgv || (kFallback && kDemote != 2 && fbw >= 0 && !fbf0);
    const unsigned minfl = mgn + (dpot ? 1 : 0);
    // re:PI-24 (WA rev 174): the trio's wake, one level from the view: a
    // PARKED context with both readies, or the direction-1 send's cycle; a
    // restore-allocate waits until it is CCV_WAKE_LAT - 1 cycles old.
    bool wpnd = d1v;
    if (kRestore && !(bu & 2u))
      for (unsigned w = 0; w < kNW; ++w) wpnd = wpnd || (V.c[w].st == PD && V.c[w].rm && V.c[w].rs);
    const unsigned wage_n = wpnd && wk ? std::min(wage + 1, 3u) : 0u;
    const bool wlead = wpnd && wage_n >= ccv::kWakeLat - 1;
    if (wk && !wpnd && !wsent) hit("wake_lapsed");
    const bool rok0 = kRestore && !(bu & 2u) && !dir0 && !cap(minfl) &&
                     (d1v ? cr2(kCrRm) && cr2(kCrFm) && cr2(kCrPm) : cr1(kCrRm) && cr1(kCrFm) && cr1(kCrPm));
    const bool rok = rok0 && wlead;
    if (rok0 && !wlead && cand.p >= 0) hit("wake_lead_wait");
    const bool lcr = fnv ? cr2(kCrFl) : cr1(kCrFl);
    // each kind's state now: V, less the last cycle's events
    auto sq = [&](unsigned w) { return V.c[w].st == Q && V.s[V.c[w].cta].cs && !ifl(w); };
    auto sp = [&](unsigned w) { return V.c[w].st == PD && V.c[w].rm && V.c[w].rs && !ifl(w); };
    auto so = [&](unsigned w) { return V.c[w].st == PD && !(V.c[w].rm && V.c[w].rs) && V.c[w].rs && !V.c[w].ow && !ifl(w); };
    auto occ = [&](unsigned t) { return V.t1v[t] || int(t) == lslot; };
    if (bu & 2u)
      for (unsigned w = 0; w < kNW; ++w)
        if (V.c[w].st == PD && V.c[w].rm && V.c[w].rs) { hit("bu_restore_off"); break; }
    const bool pkon = cr1(kCrAo) && !wfr && !wac0 && !killing && !dead;
    {   // stage 2: last cycle's candidates under this cycle's credits, cap and order
      const Cand &k = cand;
      const bool c2r = k.r >= 0 && (k.rq ? lcr : rok);
      const bool bq = k.q >= 0 && lcr, bp = k.p >= 0 && rok;
      bool selq, selp;
      if (kSlotOrd == 2) { selp = bp && (!bq || k.pbq); selq = bq && !selp; }
      else if (kSlotOrd == 1) { selp = bp; selq = bq && !bp; }
      else { selq = bq; selp = bp && !bq; }
      bool anyq = false;
      for (unsigned w = 0; w < kNW; ++w) anyq = anyq || (V.c[w].st == Q && !ifl(w));
      const bool selo = kProv && rok && !bq && !bp && k.o >= 0 && !anyq;
      const bool wr = pkon && c2r, wn = pkon && !c2r && k.slot >= 0 && (selq || selp || selo);
      if (wr || wn) {
        const unsigned w = unsigned(wr ? k.r : selq ? k.q : selp ? k.p : k.o);
        const unsigned t = unsigned(wr ? k.rslot : k.slot);
        const bool fst = (!wr && selo) ? so(w) : (sq(w) || sp(w));
        const bool frs = wr ? (fbr0 && fbrw0 == unsigned(k.rw) && fbrt0 == unsigned(k.rt)) : !(fbr0 && t == fbrt0);
        if (fst && !occ(t) && frs) {
          pick = int(w); slot = t; to_res = wr; prov = !wr && selo;
          if (wr) hit("fb_reservation_taken");
          if (bq && bp) hit("pick_both_classes");
        } else {
          if (wr && !frs && fst && !occ(t)) { hit("fb_reservation_lost"); } else {
          ++stale;
          std::fprintf(stderr, "ctx_tb stale: w%u t%u wr%d selq%d selp%d selo%d fst%d occ%d frs%d | st=%u V.st=%u ifl=%d lslot=%d V.t1v=%d fbr0=%d fbrt0=%u\n",
                       w, t, wr, selq, selp, selo, fst, occ(t), frs, unsigned(c[w].st), unsigned(V.c[w].st), int(ifl(w)), lslot, int(V.t1v[t]), fbr0, fbrt0);
          }
        }
      }
    }
    if (pick >= 0) {
      const unsigned w = unsigned(pick);
      const bool launch = c[w].st == Q;
      o.ao = true; o.ao_op = launch ? 1 : 2; o.ao_w = w; o.ao_t = slot;
      const Slot &x = s[c[w].cta];
      o.ao_ct = x.ct; o.ao_wic = c[w].wic; o.ao_bc = x.bc; o.ao_s = c[w].cta;
      {
        // WI-64: a lower sibling has exited and freed, so a count of the
        // CTA's held contexts below w would come out low (control
        // CCV_MUT_CWIC_POPCNT, before the count moved to rau_admit)
        unsigned held = 0;
        for (unsigned j = 0; j < w; ++j) held += live(j) && c[j].cta == c[w].cta;
        if (held < c[w].wic) hit("cwic_after_exit");
      }
      alloc_taken = true;
      ifm_n |= 1u << w;
      hit(launch ? "launch" : "restore_alloc");
    }
    {   // stage 1: each kind's oldest candidate, the fallback's waiter and the
        // lowest free tier-1 slot, from state alone, holding out last cycle's
      Cand n;
      if (!killing && !dead) {
        const Cand &k = cand;
        const bool hold = g_ctl != "pick-no-hold";
        auto held = [&](unsigned w) { return hold && (int(w) == k.q || int(w) == k.p || int(w) == k.o || (k.r >= 0 && int(w) == k.rw)); };
        const bool kany = k.q >= 0 || k.p >= 0 || k.o >= 0 || k.r >= 0;   // the slot held out only behind a warp candidate
        auto t1held = [&](unsigned t) { return hold && ((kany && int(t) == k.slot) || (k.r >= 0 && int(t) == k.rt)); };
        for (unsigned t = 0; t < kNT && n.slot < 0; ++t)
          if (!occ(t) && !(fbr0 && t == fbrt0) && !t1held(t)) n.slot = int(t);
        if (fbg0 && !occ(fbgt0)) hit("fb_gap_slot_free");   // the slot free in the gap: unreached (a fallback is never in a kill; the victim frees 2+ cycles on); the RTL's fb_gap_occ
        if (fbr0 && fbrd && !occ(fbrt0) && !t1held(fbrt0) && !held(fbrw0) && (sq(fbrw0) || sp(fbrw0))) {
          n.r = int(fbrw0); n.rslot = int(fbrt0); n.rq = sq(fbrw0);
        }
        for (unsigned w = 0; w < kNW; ++w) {
          if (held(w)) continue;
          if (sq(w) && (n.q < 0 || precedes(w, unsigned(n.q), in.syg))) n.q = int(w);
          if (sp(w) && (n.p < 0 || precedes(w, unsigned(n.p), in.syg))) n.p = int(w);
          if (kProv && so(w) && (n.o < 0 || precedes(w, unsigned(n.o), in.syg))) n.o = int(w);
        }
        n.pbq = n.q >= 0 && n.p >= 0 && precedes(unsigned(n.p), unsigned(n.q), in.syg);
      }
      n.rw = int(fbrw0); n.rt = int(fbrt0);
      cand = n;
      fbrd = fbr0;
      if (std::getenv("CTX_TB_PICK"))
        std::fprintf(stderr, "  pick=%d slot=%u | cand q%d p%d r%d slot%d | lifm=%x lslot=%d pkon=%d lcr=%d\n", pick, slot, n.q, n.p, n.r, n.slot,
                     lifm, lslot, pkon, lcr);
      if (std::getenv("CTX_TB_PICK"))
        std::fprintf(stderr, "  rok=%d dir0=%d minfl=%u mig=%u dmd=%d d1v=%d pbq=%d Vmig=%u ldmd=%d dpot=%d cr rm%u fm%u pm%u\n", rok, dir0, minfl, mig, dmd, d1v, cand.pbq, V.mig, ldmd, dpot, unsigned(cr[kCrRm]), unsigned(cr[kCrFm]), unsigned(cr[kCrPm]));
    }

    // ---- 5. the migration commands
    const bool mig3 = cr1(kCrRm) && cr1(kCrFm) && cr1(kCrPm);
    int bw = -1, d0w = -1;
    unsigned bpl = 0;
    {
      const int b = lowest([&](unsigned w) { return V.c[w].bp && !ifl(w); }, lb);
      if (b >= 0 && !inkill(unsigned(b))) bw = b;
      // the bind-under-kill rule (step 76; WA re:WI-65 (19) asks it directed):
      // the lowest binder is in the kill, so nothing binds this cycle
      if (b >= 0 && inkill(unsigned(b))) hit("bind_low_in_kill");
    }
    if (bw >= 0) {
      const uint32_t pfv = V.pf & ~(lp >= 0 ? 1u << lp : 0u);
      if (!pfv) std::fprintf(stderr, "ctx_tb model: a bind with no free place\n");
      bpl = unsigned(__builtin_ctz(pfv | (1u << 31)));
      ifm_n |= 1u << unsigned(bw);
      hit("bind");
      if (!o.mg && mig3) {
        o.mg = true; o.mg_w = unsigned(bw); o.mg_t = c[unsigned(bw)].t1; o.mg_d = false; o.mg_p = bpl;
        hit("dir0_send");
      }
    } else if (!o.mg && mig3) {
      {
        const int b = lowest([&](unsigned w) { return V.c[w].d0 && !ifl(w); }, ld);
        if (b >= 0 && !inkill(unsigned(b))) d0w = b;
      }
      if (d0w >= 0) {
        const unsigned w = unsigned(d0w);
        o.mg = true; o.mg_w = w; o.mg_t = c[w].t1; o.mg_d = false; o.mg_p = c[w].pl;
        hit("dir0_retry");
      }
    }

    // ======== the sends' effects
    std::vector<unsigned> joins;
    auto join = [&](unsigned w) { joins.push_back(w); };
    auto unjoin = [&](unsigned w) { joins.erase(std::remove(joins.begin(), joins.end(), w), joins.end()); };
    bool rf_n = false;
    if (dmd) {
      Ctx &x = c[v];
      x.st = D; x.rm = false; x.rs = dmw; x.prv = false;
      ++prs; ++mig;
      ev[1] = true;
    }
    if (freew >= 0) {
      const unsigned w = unsigned(freew);
      Ctx &x = c[w];
      if (x.st != PK) o.clr |= 1u << w;   // goes FREE
      x.fp = false;
      rf_n = true;
      if (x.st == PK) {
        release(w);
        x.st = PD;
        if (mig) --mig;
        if (x.rm && x.rs) join(w);
        hit("free_pk");
      } else {
        release(w);
        leave(w); unjoin(w);
        --unx;
        bool other = false;
        for (unsigned u = 0; u < kNW; ++u) other = other || (u != w && c[u].st != F && c[u].cta == x.cta);
        if (!other) {
          Slot &y = s[x.cta];
          y.rt = true; y.sf = true; y.ag = std::min(xa0[w] + 1, kDrr);
          hit("slot_retire");
        }
        const unsigned cta = x.cta, wic = x.wic;
        x = Ctx{};
        x.cta = cta; x.wic = wic;   // the RTL keeps them (unchecked while free)
        hit("free_exit");
      }
    }
    if (sfree >= 0) s[unsigned(sfree)].sf = false;
    if (actw >= 0) {
      Ctx &x = c[unsigned(actw)];
      x.ap = false; x.st = A; x.rst = true;
      t1r[x.t1] = int(ranked());
      pf |= 1u << x.pl;
      if (mig) --mig;
      ev[2] = true;
      hit("activate");
    }
    if (mcnow && !in.av && !admc) { s[in.as].cp = false; s[in.as].cs = true; }
    if (mcnow) apq = false;
    unsigned fsel_n = fsel;
    bool fnv_n = false, d1v_n = false;
    if (pick >= 0) {
      const unsigned w = unsigned(pick);
      Ctx &x = c[w];
      const bool launch = x.st == Q;
      if (launch) {
        fnv_n = true; fnw = w; fnt = slot;
        fsel_n = 1u << s[x.cta].gr;
      }
      const unsigned nr = [&] {
        unsigned n = 0;
        for (unsigned u = 0; u < kNT; ++u) n += t1v[u] && t1r[u] >= 0 && u != slot;
        return n;
      }();
      x.t1 = slot; t1v[slot] = true; t1c[slot] = w;
      leave(w); unjoin(w);
      if (to_res) fbrc = true;
      if (launch) {
        x.st = A; t1r[slot] = int(nr);
        ev[0] = true;
      } else {
        x.st = R; t1r[slot] = -1; ++mig;
        if (prov) x.prv = x.ow = true;
        d1v_n = true; d1w = w; d1t = slot; d1p = x.pl;
        fsel_n = 1u << s[x.cta].gr;   // a restore pick loads fsel too (fet_mig's code_bounds; WA re:WI-112)
      }
    }
    if (bw >= 0) {
      Ctx &x = c[unsigned(bw)];
      x.bp = false; x.d0 = true; x.pl = bpl;
      pf &= ~(1u << bpl);
      if (prs) --prs;
      if (o.mg && !o.mg_d && o.mg_w == unsigned(bw)) x.d0 = false;
    } else if (o.mg && !o.mg_d) c[o.mg_w].d0 = false;

    // ======== the takes
    bool tgv_n = false;
    const bool dropd = in.st && in.ft && in.stw == in.drw;
    if (in.dr && !dropd && !dead && !inkill(in.drw)) {
      Ctx &x = c[in.drw];
      if (in.dref) {
        const bool xk = x.st == DX;
        x.st = A;
        if (prs) --prs;
        if (mig) --mig;
        if (xk) x.fp = true;
        hit(xk ? "dx_refused" : "drained_refused");
      } else {
        x.st = PK; x.bp = true;
        hit("drained");
      }
    }
    if (in.st && !dead && !inkill(in.stw) && !in.ft) {
      Ctx &x = c[in.stw];
      if (in.ex) {
        if (x.st == A && !x.fp) x.fp = true, x.xa = 1;
        else if (x.st == D) x.st = DX, x.xa = 1, hit("exit_demoting");
      } else if (in.stl) {
        tgv_n = true;
      }
    }
    if (in.md && !in.ue && !dead && !inkill(in.mdw)) {
      if (!in.mdd) c[in.mdw].fp = true;
      else c[in.mdw].ap = true;
    }
    for (unsigned r = 0; r < 2; ++r) {
      if (!(r == 0 ? in.sy : in.mr) || dead) continue;
      const unsigned w = r == 0 ? in.syw : in.mrw;
      Ctx &x = c[w];
      if (r == 1 && !inkill(w) && x.ow) { x.ow = false; x.prv = false; continue; }
      const bool ok = x.st == D || x.st == DX || x.st == PK || x.st == PD;
      if ((dmd && v == w) || inkill(w) || !ok) { hit("ready_stale"); continue; }
      bool &bit = r == 0 ? x.rs : x.rm;
      if (bit) continue;
      bit = true;
      if (r == 1) x.prv = false;
      if (x.st == PD && x.rs && x.rm) join(w);
    }
    // PF-63/64: CRU's and DCU's wakes, SYU's ready under its rules; one that
    // lands with its warp's WAIT trigger latches into the trigger
    bool tgwk_n = false;
    for (unsigned r = 0; r < 2; ++r) {
      if (!(r == 0 ? in.tw : in.mw) || dead) continue;
      const unsigned w = r == 0 ? in.tww : in.mww;
      Ctx &x = c[w];
      if (!inkill(w) && !(dmd && v == w) && x.st == A && !x.fp && tgv_n && in.stw == w && in.wt) {
        tgwk_n = true;
        hit("wake_with_trigger");
        continue;
      }
      const bool ok = x.st == D || x.st == DX || x.st == PK || x.st == PD;
      if ((dmd && v == w) || inkill(w) || !ok) { hit("wake_dropped"); continue; }
      if (x.rs) continue;
      x.rs = true;
      if (x.st == PD && x.rm) join(w);
      hit("wake_ready");
    }

    // ---- the kill's start: the pends drop (a cycle after kv)
    if (kvq)
      for (unsigned w = 0; w < kNW; ++w)
        if ((in.kmask >> w) & 1u) c[w].fp = c[w].ap = c[w].d0 = false;   // bp stays (WI)

    // ---- the kill's end
    auto kill_end = [&](unsigned krk, uint32_t kmask) {
      const bool mce = krk == 2;
      std::array<bool, kNS> had{};
      for (unsigned w = 0; w < kNW; ++w) if (c[w].st != F) had[c[w].cta] = true;
      for (unsigned w = 0; w < kNW; ++w) {
        Ctx &x = c[w];
        if (!((kmask >> w) & 1u) || x.st == F) continue;
        ifm_n |= 1u << w;   // option D: the kill's end is in flight a cycle (the RTL's hke)
        switch (x.st) {
          case D: case DX: if (prs) --prs; if (mig) --mig; hit("kill_end_D"); break;
          case PK:
            if (x.bp) { if (prs) --prs; } else pf |= 1u << x.pl;
            if (mig) --mig;
            hit("kill_end_PK");
            break;
          case PD: pf |= 1u << x.pl; hit("kill_end_PD"); break;
          case R: pf |= 1u << x.pl; if (mig) --mig; hit("kill_end_R"); break;
          default: break;
        }
        x.ow = false;
        o.clr |= 1u << w;
        release(w);
        leave(w); unjoin(w);
        --unx;
        const unsigned cta = x.cta, wic = x.wic;
        x = Ctx{};
        x.cta = cta; x.wic = wic;
        x.xa = c[w].xa;
        rf_n = true;
      }
      if (mce) o.clr = ~0u;   // all ones at a machine check's end
      if (!mce)
        for (unsigned i = 0; i < kNS; ++i) {
          bool any = false;
          for (unsigned w = 0; w < kNW; ++w) any = any || (c[w].st != F && c[w].cta == i);
          if (had[i] && !any) { s[i].rt = true; s[i].sf = true; s[i].ag = 1; hit("kill_retire"); }
        }
    };
    if (g_ctl == "kendlate") {
      if (kend_late && !dead) kill_end(krk_late, kmask_late);
      kend_late = in.kend; krk_late = in.krk; kmask_late = in.kmask;
    } else if (in.kend && !dead) kill_end(in.krk, in.kmask);

    // ---- the admission's capture
    if (in.av && !mcnow) apq = true;
    if (admc) {
      unsigned k = 0;
      for (unsigned w = 0; w < kNW; ++w) {
        if (!((in.am >> w) & 1u)) continue;
        Ctx &x = c[w];
        const unsigned xa = x.xa;
        x = Ctx{};
        x.st = Q; x.cta = in.as; x.wic = k++; x.xa = xa;
        join(w);
      }
      unx += in.aw;
      Slot &y = s[in.as];
      y.gr = in.ag; y.ct = in.act; y.bb = in.abb; y.bc = in.abc; y.rt = false; y.sf = false; y.used = true;
      const bool sent = mcq || mcnow;
      y.cp = !sent; y.cs = sent;
      if (!sent) hit("adm_deferred");
    }
    mcq = in.av && mcnow;
    admc = in.av;

    // ---- flushJoins: lowest context first
    std::sort(joins.begin(), joins.end());
    for (unsigned w : joins)
      if (!inord(w)) ord.push_back(w);

    // ---- fallbackCount, on the cycle's start: its order, tier 1 and kill
    // (WI-65: the RTL reads the order from its flops)
    if (fw0 != fbw) {
      fbw = fw0; fbc = 0; fbf = false; fbr = false; fbg = false;
    } else if (fw0 >= 0 && (g_ctl == "fbkill" || !killing) && !dead) {
      if (all0 && fbc < 0xffff) ++fbc;
    } else if (fw0 >= 0 && killing && !dead && all0 && in.dt != 0 && fbc + 1 == in.dt && !fbf)
      hit("fb_count_held_kill");   // the count a kill holds at the threshold (control fbkill)

    // ---- registers
    tgv = tgv_n;
    if (tgv_n) tgw = in.stw, tgl = in.mlc, tgr = in.ret, tgm = in.mo, tgwt = in.wt, tgwk = tgwk_n;
    if (o.clr) { hit("dcu_clr_sent"); hits["dcu_clr_contexts"] += pop(o.clr); }
    fnv = fnv_n; d1v = d1v_n;
    if (wpnd && !wk) wsent = false;
    if (d1v_n) wsent = true;
    wk = wpnd; wage = wage_n;
    if (d0w >= 0) ifm_n |= 1u << unsigned(d0w);
    lifm = ifm_n;
    ldmd = dmd;
    buq = in.bu;
    lslot = pick >= 0 ? int(slot) : -1;
    lf = freew; la = actw; lb = bw; ld = d0w; ls = sfree; lp = bw >= 0 ? int(bpl) : -1;
    dcq = dc; evq = ev;
    ccc = in.cclr; cci = in.cclri; kvq = in.kv;
    sfv = sfree >= 0; if (sfv) sfs = unsigned(sfree);
    rf = rf_n;
    fsel = fsel_n;
    if (in.st) fw = in.stw, fwv = true;
    // credits: a send spends now; a credit returned now counts next cycle
    const bool sent[kNCr] = {o.ao, o.dm, o.sy, o.mc, o.fl, o.mg, o.mg, o.mg};
    // a send dropped after go (rau_ctx's own valid flop) spends at go and its
    // refund, the drop's flop, counts the cycle after: its credit is back two
    // cycles after the want (control dropkeep: a cycle later still)
    const bool bao = g_ctl == "dropkeep" ? dao2 : dao1, bmg = g_ctl == "dropkeep" ? dmg2 : dmg1;
    dao2 = dao1, dmg2 = dmg1;
    dao1 = dao, dmg1 = dmg;
    const bool back[kNCr] = {bao, false, false, false, false, bmg, bmg, bmg};
    for (unsigned ch = 0; ch < kNCr; ++ch) {
      if (sent[ch] && cr[ch] == 0) std::fprintf(stderr, "ctx_tb model: channel %u sends with no credit\n", ch);
      cr[ch] = cr[ch] - sent[ch] + in.cr[ch] + back[ch];
    }
    lo = o;
    (void)ag0;
    if (prs > pfc()) std::fprintf(stderr, "ctx_tb model: reserved %u > free %u\n", prs, pfc());
    {   // the reservation and the migrations, recounted (the model's own check)
      unsigned rs = 0, mg = 0, bound = 0;
      for (const Ctx &x : c) {
        rs += x.st == D || x.st == DX || (x.st == PK && x.bp);
        mg += x.st == D || x.st == DX || (x.st == PK) || x.st == R || (x.st == A && false);
        if ((x.st == PK && !x.bp) || x.st == PD || x.st == R) {
          if (bound >> x.pl & 1u) std::fprintf(stderr, "ctx_tb model: place %u bound twice\n", x.pl);
          if (pf >> x.pl & 1u) std::fprintf(stderr, "ctx_tb model: bound place %u free\n", x.pl);
          bound |= 1u << x.pl;
        }
      }
      if (rs != prs) std::fprintf(stderr, "ctx_tb model: reserved %u, recounted %u\n", prs, rs);
      if (std::getenv("CTX_TB_ST")) { std::string os; for (unsigned w = 0; w < kNW; ++w) os += std::to_string(int(c[w].st)) + (c[w].bp ? "b" : "") + " ";
        std::fprintf(stderr, "  st: %s prs=%u mig=%u dmd=%d v=%u\n", os.c_str(), prs, mig, dmd, v); }
      (void)mg;
    }
    return o;
  }
};

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vrau_ctx> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  // WA re:WI-114 (4b): a send dropped at the send stage costs only its own
  // credit's round: spent at go, refunded the cycle after (rau_ctx's drop
  // after go). Every cycle, each channel's credit count equals the model's,
  // which gives the dropped send's credit back then (control dropkeep: a
  // cycle late)
  bool dropAo = false, dropMg = false;
  uint64_t drops = 0, dropChecks = 0;
  Model m;
  std::array<Grid, kNG> grids{};
  Sends d1{}, v1{}, p2{};   // decided last cycle (option D: the send stage), valid now, payload now
  unsigned fsel_q = 0;   // rau_intake's capture of fsel
  unsigned fsel1 = 0;    // the model's fsel a cycle ago (option D)

  explicit Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    ctx->assertOn(g_ctl.empty());
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vrau_ctx>(ctx.get());
    if (vcd_path) {
      vcd = std::make_unique<VerilatedVcdC>();
      dut->trace(vcd.get(), 99);
      vcd->open(vcd_path);
    }
    m.grids = &grids;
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
  unsigned crd1 = 0, crl1 = 0;   // crd and crl as the last check read them
  void chk(const char *what, uint64_t got, uint64_t want) {
    ++checked;
    if (got != want && ++fails <= 20)
      std::fprintf(stderr, "rau_ctx: cycle %llu: %s %llx, want %llx\n", (unsigned long long)cyc, what,
                   (unsigned long long)got, (unsigned long long)want);
  }
  void drive(const In &in) {
    auto &d = *dut;
    d.stv_ca00h = in.stv; d.stw_ca01h = in.stw; d.ft_ca01h = in.ft; d.stl_ca01h = in.stl; d.mlc_ca01h = in.mlc;
    d.ret_ca01h = in.ret; d.ex_ca01h = in.ex; d.mo_ca01h = in.mo; d.wt_ca01h = in.wt;
    d.twv_ca00h = in.twv; d.tww_ca00h = in.twvw; d.mwv_ca00h = in.mwv; d.mww_ca00h = in.mwvw;
    d.drv_ca00h = in.drv; d.drw_ca01h = in.drw; d.dref_ca01h = in.dref;
    d.mdv_ca00h = in.mdv; d.mdw_ca01h = in.mdw; d.mdd_ca01h = in.mdd; d.ue_ca01h = in.ue;
    d.syv_ca00h = in.syv; d.syw_ca01h = in.syw; d.mrv_ca00h = in.mrv; d.mrw_ca01h = in.mrw;
    d.aocr_ca01h = in.cr[kCrAo]; d.dmcr_ca01h = in.cr[kCrDm]; d.sycr_ca01h = in.cr[kCrSy];
    d.mccr_ca01h = in.cr[kCrMc]; d.flcr_ca01h = in.cr[kCrFl]; d.rmcr_ca01h = in.cr[kCrRm];
    d.fmcr_ca01h = in.cr[kCrFm]; d.pmcr_ca01h = in.cr[kCrPm];
    d.adm_v_ca01h = in.av; d.adm_s_ca01h = in.as; d.adm_m_ca01h = in.am;
    {   // rau_admit's warp_in_cta of each admitted context: its mask bits below (option D)
      unsigned k = 0;
      for (unsigned w = 0; w < kNW; ++w) {
        put(d.adm_wk_ca01h, 5 * w, 5, (in.am >> w) & 1u ? k : 0);
        k += (in.am >> w) & 1u;
      }
    }
    d.adm_g_ca01h = in.ag; d.adm_sb_ca01h = in.asb; d.adm_sl_ca01h = in.asl;
    d.adm_bb_ca01h = in.abb; d.adm_bc_ca01h = in.abc; d.adm_w_ca01h = in.aw; d.syg_ca01h = in.syg;
    d.dt_ca01h = in.dt; d.pt_ca01h = in.pt; d.asid_ca01h = in.asid;
    for (unsigned g = 0; g < kNG; ++g) put(d.gth_ca01h, 11 * g, 11, grids[g].T);
    for (unsigned i = 0; i < kNS; ++i) put(d.sct_ca01h, 32 * i, 32, in.sct[i]);
    d.bu_ca01h = in.bu;
    // rau_intake: its AND-OR from its capture of fsel; miu_cta's by the admission's grid
    uint64_t pc = 0, clo = 0, chi = 0;
    for (unsigned g = 0; g < kNG; ++g)
      if ((fsel_q >> g) & 1u) pc |= grids[g].pc, clo |= grids[g].clo, chi |= grids[g].chi;
    d.fpc_ca01h = pc; d.fclo_ca01h = clo; d.fchi_ca01h = chi;
    const Grid &ga = grids[in.ag];
    d.mlb_ca01h = ga.lb; d.mcb_ca01h = ga.cb; d.mcl_ca01h = ga.cl; d.mlo_ca01h = ga.lo;
    d.kv_ca01h = in.kv; d.kkind_ca01h = in.kkind; d.kph_ca01h = in.kph; d.kwait_ca01h = in.kwait;
    d.krk_ca01h = in.krk; d.kend_ca01h = in.kend; d.dead_ca01h = in.dead; d.kpf_ca01h = in.kpf;
    d.kmask_c_ca01h = in.kmask; d.cclr_v_ca01h = in.cclr; d.cclr_i_ca01h = in.cclri;
  }
  void check() {
    const Model &M = m;
    auto &d = *dut;
    // the fallback's head (re:WI-65 (16)): the RTL's against the join order
    if (kFallback && kDemote != 2)
      // the waiter is held one-hot (step 102): its bit's index, or a value no
      // index has when more or fewer than one bit is set
      chk("fallback head", d.rootp->rau_ctx__DOT__fbwv_q_ca02h ?
            (__builtin_popcount(uint32_t(d.rootp->rau_ctx__DOT__fbwh_q_ca02h)) == 1 ?
               uint64_t(__builtin_ctz(uint32_t(d.rootp->rau_ctx__DOT__fbwh_q_ca02h))) : uint64_t(0xdead))
            : ~uint64_t(0),
          M.fbw >= 0 ? uint64_t(M.fbw) : ~uint64_t(0));
    // the channels: valid in t + 1, payload in t + 2; syu_alloc and miu_cta
    // a cycle earlier, valid in the decision's next cycle (WA: CCV_RAU_ADMIT_LAT
    // 10), payload a cycle after
    chk("ooe_alloc valid", d.aov_ca02h, v1.ao);
    chk("ooe_demote valid", d.dmv_ca02h, v1.dm);
    chk("syu_alloc valid", d.syav_ca02h, d1.sy);
    chk("miu_cta valid", d.mcv_ca02h, d1.mc);
    chk("fet_launch valid", d.flv_ca02h, v1.fl);
    chk("rcu_mig valid", d.rmv_ca02h, v1.mg);
    chk("fet_mig valid", d.fmv_ca02h, v1.mg);
    chk("pca_mig valid", d.pmv_ca02h, v1.mg);
    chk("rau_dcu_clr", d.dclr_ca02h, v1.clr);
    const Sends &p = p2;
    if (p.ao) {
      chk("ooe_alloc op", d.aop_ca03h, p.ao_op);
      chk("ooe_alloc warp", d.aow_ca03h, p.ao_w);
      chk("ooe_alloc tier1", d.aot_ca03h, p.ao_t);
      const bool cta = p.ao_op == 1 || p.ao_op == 2;
      chk("ooe_alloc ctaid", d.aoct_ca03h, cta ? p.ao_ct : 0);
      chk("ooe_alloc wic", d.aowic_ca03h, cta ? p.ao_wic : 0);
      chk("ooe_alloc barrier_count", d.aobc_ca03h, cta ? p.ao_bc : 0);
      chk("ooe_alloc slot", d.aos_ca03h, cta ? p.ao_s : 0);
    }
    if (p.dm) chk("ooe_demote warp", d.dmw_ca03h, p.dm_w);
    const Sends &q = v1;   // syu_alloc's and miu_cta's payloads
    if (q.sy) {
      chk("syu_alloc op", d.syop_ca03h, q.sy_op);
      chk("syu_alloc slot", d.sys_ca03h, q.sy_s);
      chk("syu_alloc barrier_base", d.sybb_ca03h, q.sy_bb);
      chk("syu_alloc barrier_count", d.sybc_ca03h, q.sy_bc);
      chk("syu_alloc mask", d.sym_ca03h, q.sy_m);
      chk("syu_alloc warp", d.syw_ca03h, q.sy_w);
      chk("syu_alloc last_lanes", d.syll_ca03h, q.sy_ll);
    }
    if (q.mc) {
      chk("miu_cta slot", d.mcs_ca03h, q.mc_s);
      chk("miu_cta spm_base", d.mcsb_ca03h, q.mc_sb);
      chk("miu_cta spm_limit", d.mcsl_ca03h, q.mc_sl);
      chk("miu_cta launch_block", d.mclb_ca03h, q.mc_lb);
      chk("miu_cta const_base", d.mccb_ca03h, q.mc_cb);
      chk("miu_cta const_limit", d.mccl_ca03h, q.mc_cl);
      chk("miu_cta local_base", d.mclo_ca03h, q.mc_lo);
    }
    if (p.fl) {
      chk("fet_launch warp", d.flw_ca03h, p.fl_w);
      chk("fet_launch tier1", d.flt_ca03h, p.fl_t);
      chk("fet_launch pc", d.flpc_ca03h, p.fl_pc);
      chk("fet_launch code_lo", get(d.flcb_ca03h, 0, 48), p.fl_clo);
      chk("fet_launch code_hi", get(d.flcb_ca03h, 48, 48), p.fl_chi);
      chk("fet_launch asid", d.flas_ca03h, p.fl_as);
      chk("fet_launch slot", d.fls_ca03h, p.fl_s);
      chk("fet_launch live_mask", d.flm_ca03h, p.fl_m);
    }
    if (p.mg) {
      chk("rcu_mig warp", d.rmw_ca03h, p.mg_w);
      chk("rcu_mig dir", d.rmd_ca03h, p.mg_d);
      chk("fet_mig warp", d.fmw_ca03h, p.mg_w);
      chk("fet_mig tier1", d.fmt_ca03h, p.mg_t);
      chk("fet_mig dir", d.fmd_ca03h, p.mg_d);
      chk("fet_mig asid", d.fmas_ca03h, p.mg_as);
      chk("fet_mig code_lo vpn", uint64_t(d.fmcb_ca03h) & 0xffffffffu, (p.mg_clo >> 16) & 0xffffffffu);
      chk("fet_mig code_hi vpn", uint64_t(d.fmcb_ca03h) >> 32, (p.mg_chi >> 16) & 0xffffffffu);
      chk("pca_mig warp", d.pmw_ca03h, p.mg_w);
      chk("pca_mig dir", d.pmd_ca03h, p.mg_d);
      chk("pca_mig place", d.pmp_ca03h, p.mg_p);
    }
    // the siblings' views: option D reads them from V(t-1), the rows as the
    // last cycle began (the model's pv)
    const Model::Rows &R = M.pv;
    uint32_t fr = 0;
    unsigned sret = 0, crd = 0;
    for (unsigned w = 0; w < kNW; ++w) fr |= uint32_t(R.c[w].st == F) << w;
    chk("cfree", d.cfree_ca02h, fr);
    chk("clive", d.clive_ca02h, ~fr);
    chk("sfv", d.sfv_ca02h, M.sfv);
    if (M.sfv) chk("sfs", d.sfs_ca02h, M.sfs);
    chk("rf", d.rf_ca02h, M.rf);
    chk("apend", d.apend_ca02h, M.apq);
    for (unsigned i = 0; i < kNS; ++i) {
      sret |= unsigned(R.s[i].rt) << i;
      crd |= unsigned(R.s[i].rt && !R.s[i].sf && R.s[i].ag >= kDrr) << i;
      if (M.s[i].used) chk("sgrid", get(&d.sgrid_ca02h, 3 * i, 3), M.s[i].gr);
    }
    chk("sret", d.sret_ca02h, sret);
    chk("crd", d.crd_ca02h, crd);
    // crl, crd's lead (rau_admit's drain gate): every rise of crd was led
    chk("crd rise without crl", crd & ~crd1 & ~crl1, 0);
    crd1 = crd, crl1 = d.crl_ca02h;
    chk("fsel", d.fsel_ca02h, fsel1);   // option D: a cycle later, with fet_launch
    if (M.fwv) chk("fw", d.fw_ca02h, M.fw);
    for (unsigned w = 0; w < kNW; ++w) {
      if (M.c[w].st == F) continue;
      chk("cslot", get(d.cslot_ca02h, 3 * w, 3), M.c[w].cta);
      chk("cwic", get(d.cwic_ca02h, 5 * w, 5), M.c[w].wic);
    }
    for (unsigned i = 0; i < kNCN; ++i) chk(("counter " + std::to_string(kCidx[i])).c_str(), get(d.ocnt_ca02h, 32 * i, 32), M.cnt[i]);
  }
  void cycle(const In &in, bool rst, bool rst_pin = true) {
    dut->rau_core_clk = 0;
    dut->rst_n = !(rst && rst_pin);
    drive(in);
    eval();
    if (!rst) check();
    Sends st{};
    const unsigned fs_before = m.fsel;
    if (std::getenv("CTX_TB_CST") && !rst) {
      std::string os; for (unsigned w = 0; w < kNW; ++w) os += std::to_string(unsigned(dut->rootp->rau_ctx__DOT__cst_q_ca02h[w])) + " ";
      std::fprintf(stderr, "c%llu cst: %s mig_q=%u\n", (unsigned long long)cyc, os.c_str(), unsigned(dut->rootp->rau_ctx__DOT__mig_q_ca02h));
    }
    if (std::getenv("CTX_TB_DM") && !rst) {
      auto *r = dut->rootp;
      const auto &V = m.pvv ? m.pv : m.pv;
      std::fprintf(stderr, "c%llu dm: tb tgv=%d tgw=%u tgl=%d mig=%u Vpf=%x Vprs=%u Vunx=%u tgm=%u | rtl tgv=%u tgl=%u ta=%u capx=%u pfc=%u prs=%u unx=%u tgm=%u tc1=%u tnw=%u bu=%u\n",
        (unsigned long long)cyc, m.tgv, m.tgw, m.tgl, m.mig, V.pf, V.prs, V.unx, m.tgm,
        unsigned(r->rau_ctx__DOT__tgv_q_ca02h), unsigned(r->rau_ctx__DOT__tgl_q_ca02h), unsigned(r->rau_ctx__DOT__isa_dv_ca02h),
        unsigned(r->rau_ctx__DOT__capn_ca02h), unsigned(r->rau_ctx__DOT__pfc_q_ca02h), unsigned(r->rau_ctx__DOT__prs_q_ca02h),
        unsigned(r->rau_ctx__DOT__unx_q_ca02h), unsigned(r->rau_ctx__DOT__tgm_q_ca02h), unsigned(r->rau_ctx__DOT__tgw_q_ca02h),
        unsigned(r->rau_ctx__DOT__tgr_q_ca02h), unsigned(r->rau_ctx__DOT__bu_q_ca02h));
      std::fprintf(stderr, "c%llu dm2: tb Vrst=%d Vprv=%d tgr=%u pt=%u | rtl crst=%x cprv=%x\n", (unsigned long long)cyc,
        V.c[m.tgw].rst, V.c[m.tgw].prv, m.tgr, in.pt, unsigned(r->rau_ctx__DOT__crst_q_ca02h), unsigned(r->rau_ctx__DOT__cprv_v_dv_ca02h));
      std::fprintf(stderr, "c%llu dm3: tb lifm=%x fbw=%d fbf=%d fbc=%u dt=%u | rtl fbvc=%x t1k=%x hdm=%x hpk=%x hfr=%x hac=%x fbf=%u fbwv=%u fbge=%u\n", (unsigned long long)cyc,
        m.lifm, m.fbw, m.fbf, m.fbc, in.dt, unsigned(r->rau_ctx__DOT__fbvc_ca02h), unsigned(r->rau_ctx__DOT__t1k_q_ca02h),
        unsigned(r->rau_ctx__DOT__hdm_q_ca02h), unsigned(r->rau_ctx__DOT__hpk_q_ca02h), unsigned(r->rau_ctx__DOT__hfr_q_ca02h),
        unsigned(r->rau_ctx__DOT__hac_q_ca02h), unsigned(r->rau_ctx__DOT__fbf_q_ca02h), unsigned(r->rau_ctx__DOT__fbwv_q_ca02h), unsigned(r->rau_ctx__DOT__fg0_q_ca02h)); std::fprintf(stderr, "c%llu dm4: fbc_q=%u fbwh_q=%08x\n", (unsigned long long)cyc, unsigned(r->rau_ctx__DOT__fbc_q_ca02h), unsigned(r->rau_ctx__DOT__fbwh_q_ca02h)); { std::string os; for (unsigned w : m.ord) os += std::to_string(w) + "/" + std::to_string(int(m.c[w].st)) + " ";
      std::fprintf(stderr, "c%llu dm5: ord=%s | rtl rdy=%x\n", (unsigned long long)cyc, os.c_str(), unsigned(r->rau_ctx__DOT__rdy_q_ca02h)); }
    }
    if (std::getenv("CTX_TB_FBL") && !rst && dut->rootp->rau_ctx__DOT__fbl_q_ca02h > unsigned(std::atoi(std::getenv("CTX_TB_FBL")))) { auto *r = dut->rootp;
      std::fprintf(stderr, "c%llu fbl=%u fbw=%u fbvc=%x t1k=%x lifm=%x fbf=%u mfbw=%d mfbc=%u\n", (unsigned long long)cyc, unsigned(r->rau_ctx__DOT__fbl_q_ca02h),
        unsigned(r->rau_ctx__DOT__fbwh_q_ca02h), unsigned(r->rau_ctx__DOT__fbvc_ca02h), unsigned(r->rau_ctx__DOT__t1k_q_ca02h), m.lifm,
        unsigned(r->rau_ctx__DOT__fbf_q_ca02h), m.fbw, m.fbc); }
    if (!rst) {
      // every channel's credit count against the model's: the count is the
      // model's plus last cycle's send, still in its event flop
      const bool lsent[kNCr] = {m.lo.ao, m.lo.dm, m.lo.sy, m.lo.mc, m.lo.fl, m.lo.mg, m.lo.mg, m.lo.mg};
      static const char *crn[kNCr] = {"credit count ao", "credit count dm", "credit count sy", "credit count mc",
                                      "credit count fl", "credit count rm", "credit count fm", "credit count pm"};
      for (unsigned ch = 0; ch < kNCr; ++ch)
        chk(crn[ch], dut->rootp->rau_ctx__DOT__crq_ca02h[ch], m.cr[ch] + lsent[ch]);
      dropChecks += dropAo + dropMg;   // the cycle after a drop: its credit home
    }
    dropAo = dropMg = false;
    if (!rst) {
      st = m.step(in);
      if (m.dao) d1.ao = false;   // the send stage's kill (WA re:WI-113 (4))
      if (m.dmg) d1.mg = false;
      dropAo = m.dao, dropMg = m.dmg;
      drops += m.dao + m.dmg;
    }
    static const char *tr = std::getenv("CTX_TB_TRACE");
    static const unsigned trn = std::getenv("CTX_TB_TRACE_N") ? unsigned(std::atoi(std::getenv("CTX_TB_TRACE_N"))) : 40;
    if (tr && !rst && cyc >= uint64_t(std::atoll(tr)) && cyc < uint64_t(std::atoll(tr)) + trn) {
      std::fprintf(stderr, "c%llu in:%s%s%s%s%s%s%s%s%s k%d%d%d m%x | out:%s%s%s%s%s%s fp=%x | pf=%x prs=%u mig=%u | rtl pf=%x pfc=%u prs=%u mig=%u\n", (unsigned long long)cyc,
                   in.st ? (" st" + std::to_string(in.stw) + (in.ex ? "x" : "") + (in.ft ? "f" : "")).c_str() : "",
                   in.dr ? (" dr" + std::to_string(in.drw) + (in.dref ? "r" : "")).c_str() : "",
                   in.md ? (" md" + std::to_string(in.mdw) + "/" + std::to_string(in.mdd)).c_str() : "",
                   in.sy ? (" sy" + std::to_string(in.syw)).c_str() : "", in.mr ? (" mr" + std::to_string(in.mrw)).c_str() : "",
                   in.av ? (" av" + std::to_string(in.as)).c_str() : "", in.stv ? " stv" : "", in.drv ? " drv" : "",
                   in.mdv ? " mdv" : "", in.kv, in.kwait, in.kend, in.kmask,
                   st.ao ? (" ao" + std::to_string(st.ao_op) + ":" + std::to_string(st.ao_w)).c_str() : "",
                   st.dm ? (" dm" + std::to_string(st.dm_w)).c_str() : "", st.sy ? (" sy" + std::to_string(st.sy_op)).c_str() : "",
                   st.mc ? " mc" : "", st.fl ? " fl" : "", st.mg ? (" mg" + std::to_string(st.mg_w)).c_str() : "",
                   [&] { unsigned f = 0; for (unsigned w = 0; w < kNW; ++w) f |= unsigned(m.c[w].fp) << w; return f; }(),
                   m.pf, m.prs, m.mig, unsigned(dut->rootp->rau_ctx__DOT__pfc_q_ca02h));
    }
    if (std::getenv("CTX_TB_PICK"))
      std::fprintf(stderr, "c%llu rtl: hpk_q=%x c1q=%x c1s=%x\n", (unsigned long long)cyc, unsigned(dut->rootp->rau_ctx__DOT__hpk_q_ca02h),
                   unsigned(dut->rootp->rau_ctx__DOT__c1q_q_ca02h), unsigned(dut->rootp->rau_ctx__DOT__c1s_q_ca02h)); if (std::getenv("CTX_TB_PICK")) std::fprintf(stderr, "c%llu rtl2: c1p=%x pbq=%u dir0D=%u migxD=%u mig=%u mgc0D=%u mgc1D=%u\n", (unsigned long long)cyc,
      unsigned(dut->rootp->rau_ctx__DOT__c1p_q_ca02h), unsigned(dut->rootp->rau_ctx__DOT__c1pbq_q_ca02h), unsigned(dut->rootp->rau_ctx__DOT__dir0_dv_ca02h),
      unsigned(dut->rootp->rau_ctx__DOT__migx_dv_ca02h), unsigned(dut->rootp->rau_ctx__DOT__mig_q_ca02h), unsigned(dut->rootp->rau_ctx__DOT__mgc0_dv_ca02h), unsigned(dut->rootp->rau_ctx__DOT__mgc1_dv_ca02h)); if (std::getenv("CTX_TB_PICK")) std::fprintf(stderr, "c%llu rtl3: edmv=%u tgv=%u fbwv=%u fbf=%u\n", (unsigned long long)cyc,
      unsigned(dut->rootp->rau_ctx__DOT__edmv_q_ca02h), unsigned(dut->rootp->rau_ctx__DOT__tgv_q_ca02h), unsigned(dut->rootp->rau_ctx__DOT__fbwv_q_ca02h), unsigned(dut->rootp->rau_ctx__DOT__fbf_q_ca02h)); if (std::getenv("CTX_TB_PICK")) std::fprintf(stderr, "c%llu rtl4: rm%u fm%u pm%u d1v=%u\n", (unsigned long long)cyc, unsigned(dut->rootp->rau_ctx__DOT__rmcr_q_ca02h), unsigned(dut->rootp->rau_ctx__DOT__fmcr_q_ca02h), unsigned(dut->rootp->rau_ctx__DOT__pmcr_q_ca02h), unsigned(dut->rootp->rau_ctx__DOT__d1v_q_ca02h));
    const unsigned fsel_now = dut->fsel_ca02h;
    dut->rau_core_clk = 1;
    eval();
    fsel_q = rst ? 0 : fsel_now;
    fsel1 = rst ? 0 : fs_before;
    p2 = v1;
    v1 = d1;
    d1 = st;
    ++cyc;
  }
};

// The world: the bench's neighbours, scheduled at absolute cycles.
struct World {
  std::mt19937_64 rng;
  std::mt19937_64 rng2;   // PF-63/64's stimulus (waiting, the wakes): a stream of its own
  explicit World(uint64_t seed) : rng(seed), rng2(seed ^ 0x9e3779b97f4a7c15ull) {}
  unsigned pick(unsigned n) { return n ? unsigned(rng() % n) : 0; }
  bool p(unsigned pct) { return pick(100) < pct; }
  unsigned pick2(unsigned n) { return n ? unsigned(rng2() % n) : 0; }
  bool p2(unsigned pct) { return pick2(100) < pct; }
  std::map<uint64_t, bool> wbusy[2];   // CRU's twake, DCU's mwake: one take a cycle each
  // a wake take at c + 1 (its lead now)
  void wake(In &in, uint64_t c, unsigned w) {
    const unsigned k = p2(50) ? 0 : 1;
    if (wbusy[k].count(c + 1)) return;
    wbusy[k][c + 1] = true;
    (k == 0 ? in.twv : in.mwv) = true;
    (k == 0 ? in.twvw : in.mwvw) = w;
    sched(c + 1, [k, w](In &i) { if (k == 0) i.tw = true, i.tww = w; else i.mw = true, i.mww = w; });
  }
  // a wake take at d or the next free cycle on its channel, its lead the cycle before (d > c + 1)
  void wakeAt(uint64_t d, unsigned w) {
    const unsigned k = p2(50) ? 0 : 1;
    d = slot_at(wbusy[k], d);
    sched(d - 1, [k, w](In &i) { (k == 0 ? i.twv : i.mwv) = true; (k == 0 ? i.twvw : i.mwvw) = w; });
    sched(d, [k, w](In &i) { if (k == 0) i.tw = true, i.tww = w; else i.mw = true, i.mww = w; });
  }
  std::map<uint64_t, std::vector<std::function<void(In &)>>> at;
  void sched(uint64_t c, std::function<void(In &)> f) { at[c].push_back(std::move(f)); }
  // one take per channel a cycle: the next free cycle at or after c
  std::map<uint64_t, bool> busy[6];   // status, drained, mig_done, syu, miu, credit is per channel below
  std::array<std::map<uint64_t, bool>, kNCr> crbusy;
  uint64_t slot_at(std::map<uint64_t, bool> &b, uint64_t c) {
    while (b.count(c)) ++c;
    b[c] = true;
    return c;
  }

  // the held rau_admit payload, rau_intake's image, rau_kill's levels
  In hold;
  std::array<uint64_t, kNS> age{};   // admission order per slot (larger: younger)
  uint64_t agen = 0, last_av = 0, kill_from = 0, kill_to = 0, quiet_to = 0;
  bool killing = false, dead = false, mc_done = false, allow_mc = false, cgm = false;
  unsigned load = 50, kills = 3;
  uint32_t kmask = 0;
  bool slow = false;     // OOE drains slowly: the migrations reach their cap
  bool bu_seg = false;   // CSR BRINGUP (0x34) moves now and then (WA re:WI-61 Q4)
  uint32_t exited = 0;   // OOE sends nothing more for a warp after its exit

  void reset(std::array<Grid, kNG> &grids, bool cg) {
    at.clear();
    for (auto &b : busy) b.clear();
    for (auto &b : wbusy) b.clear();
    for (auto &b : crbusy) b.clear();
    for (auto &x : q) x.clear();
    hold = In{};
    hold.bu = 0;
    age.fill(0);
    agen = last_av = kill_from = kill_to = quiet_to = 0;
    killing = dead = mc_done = false;
    kmask = 0;
    exited = 0;
    for (auto &g : grids) {
      g.T = 1 + pick(256);
      if (p(20)) g.T = 32 * (1 + pick(8));
      g.pc = rng(); g.clo = rng() & 0xffffffffffffull; g.chi = rng() & 0xffffffffffffull;
      g.lb = rng(); g.cb = rng(); g.cl = rng(); g.lo = rng() & 0xffffffffffffull;
    }
    static const unsigned dts[] = {0, 6, 20, 60};
    static const unsigned pts[] = {0, 3, 12};
    hold.dt = cg ? 20 : dts[pick(4)];
    hold.pt = cg ? 3 : pts[pick(3)];
    hold.asid = pick(256);
  }

  void credit(uint64_t c, unsigned ch) {
    const uint64_t d = slot_at(crbusy[ch], c + 1 + (p(10) ? pick(40) : pick(5)));
    sched(d, [ch](In &i) { i.cr[ch] = true; });
  }
  // the responses to the model's sends at c
  void respond(const Model &m, const Sends &o, uint64_t c) {
    const bool sent[kNCr] = {o.ao, o.dm, o.sy, o.mc, o.fl, o.mg, o.mg, o.mg};
    for (unsigned ch = 0; ch < kNCr; ++ch) if (sent[ch]) credit(c, ch);
    (void)m;
    if (o.dm) {
      const unsigned w = o.dm_w;
      q[0][slot_at(busy[1], c + 4 + (slow ? 30 + pick(60) : pick(12)))] = {w, p(12)};
#ifdef CCV_MUT_TB_DRAINED_TWICE   // control for in_drained_owed (C1): a second drained, unasked
      q[0][slot_at(busy[1], c + 20 + pick(12))] = {w, p(12)};
#endif
      // a WAIT trigger's warp is readied by its wake (CRU's deadline or DCU's
      // monitor), not by SYU; now and then never (it stays parked)
      if (!o.dm_wait) q[2][slot_at(busy[3], c + 2 + pick(14))] = {w, false};
      else if (!o.dm_woken && p2(90)) wakeAt(c + 2 + pick2(40), w);   // a woken one is ready already
      q[3][slot_at(busy[4], c + 2 + pick(24))] = {w, false};
    }
    if (o.mg) q[1][slot_at(busy[2], c + 4 + pick(12))] = {o.mg_w, o.mg_d};
#ifdef CCV_MUT_TB_MIGDONE_TWICE   // control for in_migdone_owed (C3): a second done per command
    if (o.mg) q[1][slot_at(busy[2], c + 20 + pick(12))] = {o.mg_w, o.mg_d};
#endif
  }
  // the takes OOE, PCA, SYU and MIU send: decided at the lead, from M(lead)
  struct Tk { unsigned w; bool b; };
  std::array<std::map<uint64_t, Tk>, 4> q;   // drained, mig_done, syu ready, miu ready
  void takes(Model &m, uint64_t c, In &in) {
    auto gone = [&](unsigned w) { return killing && ((kmask >> w) & 1u); };
    // payloads at c (their leads went out at c - 1)
    for (unsigned k = 0; k < 4; ++k) {
      auto it = q[k].find(c);
      if (it == q[k].end()) continue;
      const Tk t = it->second;
      q[k].erase(it);
      if (k == 0) in.dr = true, in.drw = t.w, in.dref = t.b;
      if (k == 1) in.md = true, in.mdw = t.w, in.mdd = t.b;
      if (k == 2) in.sy = true, in.syw = t.w;
      if (k == 3) in.mr = true, in.mrw = t.w;
    }
    // leads for c + 1: a neighbour does not send for a killed or changed context
    for (unsigned k = 0; k < 4; ++k) {
      auto it = q[k].find(c + 1);
      if (it == q[k].end()) continue;
      Tk &t = it->second;
      const Ctx &x = m.c[t.w];
      bool ok = !gone(t.w);
      if (k == 0) {
#ifndef CCV_MUT_TB_DRAINED_TWICE
        ok = ok && (x.st == D || x.st == DX);
#endif
        if (x.st == DX || (in.st && in.ex && in.stw == t.w)) t.b = true;   // OOE refuses after an exit
      }
#ifndef CCV_MUT_TB_MIGDONE_TWICE
      if (k == 1) ok = ok && (t.b ? x.st == R && !x.ap : x.st == PK && !x.bp && !x.d0);
#endif
      if (!ok) { q[k].erase(it); continue; }
      if (k == 0) in.drv = true;
      if (k == 1) in.mdv = true;
      if (k == 2) in.syv = true;
      if (k == 3) in.mrv = true;
    }
  }

  // A kill starting (kv) at k, kind 0 host, 1 fault, 4 machine check.
  void kill(uint64_t k, unsigned kind, unsigned kph) {
    killing = true;
    kill_from = k;
    if (kind == 1) { sched(k - 2, [](In &i) { i.kpf = true; }); sched(k - 1, [](In &i) { i.kpf = true; }); }
    sched(k, [kind, kph](In &i) { i.kv = true; i.kkind = kind; i.kph = kph; });
    uint64_t n = 3 + pick(19);   // kend at kv + 3 or later: rau_kill's kend_min_gap (WA rev 144)
#ifdef CCV_MUT_TB_KEND_EARLY   // control for in_kend_gap (C5): kend at kv + 2
    if (p(50)) n = 2;
#endif
    const unsigned rk = kind == 0 ? 0 : kind == 1 ? 1 : 2;
    for (uint64_t j = 1; j < n; ++j) {
#ifdef CCV_MUT_TB_KWAIT_GAP   // control for in_kill_wait (C5): the wait drops a cycle
      if (j == 1 && n > 3 && p(50)) continue;
#endif
      sched(k + j, [rk](In &i) { i.kwait = true; i.krk = rk; });
    }
    sched(k + n, [this, kind, rk](In &i) {
      i.kend = true; i.krk = rk;
      if (kind >= 4) dead = true, mc_done = true;
    });
    kill_to = k + n;
  }

  In make(Model &m, uint64_t c) {
    In in = hold;
    in.av = false;
    auto it = at.find(c);
    if (it != at.end()) {
      for (auto &f : it->second) f(in);
      at.erase(it);
    }
    // a kill's mask: the model's view at kv; held through kend
    if (in.kv) {
      kmask = 0;
      for (unsigned w = 0; w < kNW; ++w)
        if (m.c[w].st != F && (in.kkind != 0 || ((in.kph >> m.s[m.c[w].cta].gr) & 1u))) kmask |= 1u << w;
      m.hit(in.kkind == 0 ? "kill_host" : in.kkind == 1 ? "kill_fault" : "kill_mc");
      // a neighbour drops what it owed a killed context: a send whose lead
      // has not gone out never comes, even after kend (one left queued
      // outlived the kill and reached a later context of the warp: seed 5)
      for (auto &qk : q)
        for (auto e = qk.upper_bound(c); e != qk.end();)
          e = ((kmask >> e->second.w) & 1u) ? qk.erase(e) : std::next(e);
    }
    if (in.kwait || in.kend) in.kmask = kmask;
    if (c > kill_to && killing) killing = false;
    in.dead = dead && c > kill_to;
#ifdef CCV_MUT_TB_DEAD_BLIP   // control for in_dead_sticky (C5): dead for one cycle
    if (!killing && !dead && p(1)) in.dead = true;
#endif
#ifdef CCV_MUT_TB_KMASK_DRIFT   // control for in_kmask_held (C5): the mask moves under a wait
    if (in.kwait && !in.kv && p(20)) in.kmask ^= 1u << pick(kNW);
#endif
#ifdef CCV_MUT_TB_KEND_IDLE   // control for in_kill_end (C5): a kend with no wait
    if (!killing && !in.kv && !in.kwait && p(1)) in.kend = true;
#endif
    takes(m, c, in);
    const bool idle = cgm && load == 0;   // --cg idle: reset and then no work, no CSR access
    if (!idle && p(1)) in.cclr = true, in.cclri = pick(16);
    // CSR BRINGUP (0x34): restore off for long stretches (the parked pile up and the
    // places run short), then any value now and then
    if (bu_seg && pick(200) == 0) hold.bu = in.bu = p(50) ? 2u : pick(4);
    if (dead) return in;

    // OOE's status, for c + 1
    if (!busy[0].count(c + 1) && p(cgm ? load / 3 : 25)) {
      std::vector<unsigned> cand;
      for (unsigned w = 0; w < kNW; ++w)
        if (((m.c[w].st == A && !m.c[w].fp) || m.c[w].st == D) && !((exited >> w) & 1u) &&
            !(q[0].count(c + 1) && q[0][c + 1].w == w))
          cand.push_back(w);
      if (!cand.empty()) {
        const unsigned w = cand[pick(unsigned(cand.size()))];
        busy[0][c + 1] = true;
        const bool ex = p(m.c[w].st == D ? 30 : 12);
        if (ex) exited |= 1u << w;
        const bool ft = !ex && !killing && !allow_mc && kills && c > kill_to + 4 && p(3);
        const bool mlc = p(50), stl = !ex;
        const unsigned ret = pick(20), mo = pick(4);
        const bool wt = stl && p2(cgm ? 0 : 40);   // PF-63/64: waiting
        in.stv = true;
        sched(c + 1, [w, ex, ft, mlc, stl, ret, mo, wt](In &i) {
          i.st = true; i.stw = w; i.ex = ex; i.ft = ft; i.mlc = mlc; i.stl = stl; i.ret = ret; i.mo = mo; i.wt = wt;
        });
        if (wt && p2(25)) wake(in, c, w);   // a wake with its WAIT trigger
        if (ft) { --kills; kill(c + 4, 1, 0); }
      }
    }
    // PF-63/64: a wake for a demoted or parked warp, or any warp (dropped
    // unless it is one)
    if (!cgm && p2(3)) {
      std::vector<unsigned> cand;
      for (unsigned w = 0; w < kNW; ++w)
        if (m.c[w].st == D || m.c[w].st == DX || m.c[w].st == PK || m.c[w].st == PD) cand.push_back(w);
      wake(in, c, !cand.empty() && p2(70) ? cand[pick2(unsigned(cand.size()))] : pick2(kNW));
    }
    // a stale ready now and then
    if (!idle && p(2) && !busy[3].count(c + 2)) {
      busy[3][c + 2] = true;
      q[2][c + 2] = {pick(kNW), false};
    }
    // rau_kill: a host kill or a machine check, starting at c + 2
    // a kill aimed to hold the fallback's count just short of its threshold (control fbkill)
    const bool fb_aim = !cgm && m.fbw >= 0 && !m.fbf && hold.dt != 0 && m.fbc + 3 == hold.dt;
    // a kill aimed at a pending bind, its grid in the kill (bin bind_low_in_kill on every seed)
    int bd_aim = -1;
    for (unsigned w = 0; w < kNW && bd_aim < 0; ++w) if (m.c[w].bp) bd_aim = int(w);
    if (!killing && c > kill_to + 3 && kills && c >= last_av + 2 && !at.count(c + 1) &&
        p(cgm ? 0 : fb_aim ? 40 : bd_aim >= 0 ? 4 : 1)) {
      unsigned kph = 0;
      for (unsigned i = 0; i < kNS; ++i)
        if (m.s[i].used && p(50)) kph |= 1u << m.s[i].gr;
      if (bd_aim >= 0 && !fb_aim) kph |= 1u << m.s[m.c[bd_aim].cta].gr;
      const bool mc = allow_mc && kills == 1;
      --kills;
      kill(c + 2, mc ? 4 + pick(4) : 0, kph);
    }
    // rau_admit: an admission, adm_v at c + 1 (X2: no adm_ld)
    const bool kill_soon = killing || (kill_from > c && kill_from <= c + 4);
    if (!kill_soon && !dead && c >= last_av + 10 && !m.apq && c >= quiet_to && p(load)) {
      std::vector<unsigned> slots;
      for (unsigned i = 0; i < kNS; ++i) {
        bool occ = false;
        for (unsigned w = 0; w < kNW; ++w) occ = occ || (m.c[w].st != F && m.c[w].cta == i);
        const Slot &x = m.s[i];
        if (!occ && !x.cp && (!x.used || (x.rt && !x.sf && x.ag >= kDrr))) slots.push_back(i);
      }
      uint32_t fr = 0;
      for (unsigned w = 0; w < kNW; ++w) if (m.c[w].st == F) fr |= 1u << w;
      const unsigned g = pick(kNG), nw = (m.grids->at(g).T + 31) / 32;
      if (!slots.empty() && pop(fr) >= nw) {
        const unsigned s = slots[pick(unsigned(slots.size()))];
        uint32_t mask = 0;
        std::vector<unsigned> f;
        for (unsigned w = 0; w < kNW; ++w) if ((fr >> w) & 1u) f.push_back(w);
        std::shuffle(f.begin(), f.end(), rng);
        for (unsigned k = 0; k < nw; ++k) mask |= 1u << f[k];
#ifdef CCV_MUT_TB_ADMIT_BUSY   // control for in_admit_free (C4): a context in use admitted
        if (p(20) && fr != ~0u) {
          unsigned u = pick(kNW);
          while ((fr >> u) & 1u) u = (u + 1) % kNW;
          mask = (mask & ~(1u << f[0])) | (1u << u);
        }
#endif
        exited &= ~mask;
        last_av = c + 1;
        const unsigned sb = pick(1024), sl = p(15) ? sb : sb + 1 + pick(1024 - sb);
        const unsigned bc = p(30) ? 0 : 1 + pick(16), bb = pick(64 - bc + 1) & 63;
        const uint32_t ct = uint32_t(rng());
        age[s] = ++agen;
        uint64_t syg = 0;
        for (unsigned a = 0; a < kNS; ++a)
          for (unsigned b = 0; b < kNS; ++b)
            if (a != b && age[b] > age[a]) syg |= 1ull << (a * kNS + b);
        sched(c + 1, [this, s, g, mask, nw, sb, sl, bb, bc, ct, syg](In &i) {
          hold.as = s; hold.ag = g; hold.am = mask; hold.aw = nw; hold.asb = sb; hold.asl = sl;
          hold.abb = bb; hold.abc = bc; hold.act = ct; hold.syg = syg; hold.sct[s] = ct;
          i.as = s; i.ag = g; i.am = mask; i.aw = nw; i.asb = sb; i.asl = sl; i.abb = bb; i.abc = bc;
          i.act = ct; i.syg = syg; i.sct[s] = ct;
          i.av = true;
        });
#ifdef CCV_MUT_TB_ADMIT_NOHOLD   // control for in_admit_held (C4b): the mask changes after adm_v
        if (p(30)) {
          const uint32_t flip = 1u << pick(kNW);
          sched(c + 2, [flip](In &i) { i.am ^= flip; });
        }
#endif
        if (!cgm && p(10)) quiet_to = c + 50 + pick(300);
      }
    }
    return in;
  }
};

int run(const std::string &scenario, const char *vcd) {
  Bench b(vcd);
  const bool cg = !scenario.empty();
  World w(cg ? 7 : g_seed);
  const unsigned nseg = cg ? 1 : 30;
  std::map<std::string, unsigned> hits_all;
  for (unsigned seg = 0; seg < nseg; ++seg) {
    for (auto &kv : b.m.hits) hits_all[kv.first] += kv.second;
    b.m = Model{};
    b.m.grids = &b.grids;
    b.d1 = b.v1 = b.p2 = Sends{};
    w.reset(b.grids, cg);
    w.load = cg ? (scenario == "idle" ? 0 : scenario == "medium" ? 20 : 60) : 5 + w.pick(60);
    w.cgm = cg;
    w.kills = cg ? 0 : w.pick(6);
    w.allow_mc = !cg && seg % 5 == 4;
    w.slow = !cg && seg % 3 == 1;
    w.bu_seg = !cg && seg % 8 == 5;
    for (int r = 0; r < 4; ++r) b.cycle(w.hold, true);
    for (int r = 0; r < 2; ++r) b.cycle(w.hold, true, false);   // rst_n's stages (RST-1)
    const unsigned len = cg ? 4000 : 2500 + w.pick(2500);
    for (unsigned k = 0; k < len; ++k) {
      const uint64_t c = b.cyc;
      In in = w.make(b.m, c);
      b.cycle(in, false);
      w.respond(b.m, b.v1, c);   // syu_alloc's and miu_cta's credits at least two cycles after their valid
    }
  }
  for (auto &kv : b.m.hits) hits_all[kv.first] += kv.second;
  const char *need[] = {"launch", "demote_trigger", "demote_fallback", "trigger_stale", "decline_occmo3", "fb_count_held_kill",
                        "decline_P", "decline_credit", "decline_kill", "occmo3_occ",
                        "occmo3_count", "barrier_exempt_P", "restore_alloc", "activate", "free_pk",
                        "free_exit", "slot_retire", "syu_free", "adm_send_now", "adm_deferred",
                        "adm_send_deferred", "bind", "dir0_send", "dir0_retry", "drained", "drained_refused",
                        "dx_refused", "exit_demoting", "ready_stale", "kill_host", "kill_fault", "kill_mc",
                        "kill_end_D", "kill_end_PK", "kill_end_PD", "kill_end_R", "kill_retire",
                        "fb_reservation_taken", "bind_low_in_kill", "pick_both_classes", "bu_demote_off",
                        "bu_restore_off", "cwic_after_exit", "wake_lead_wait", "wake_lapsed",
                        // PF-63/64 (RAU tab rev 182)
                        "wait_demoted", "wait_no_competitor", "wait_p_declined", "wake_dropped",
                        "wake_with_trigger", "wait_demoted_woken", "wake_ready", "dcu_clr_sent",
                        // WA re:WI-117 (1a)(iii): a send dropped at go in kill_valid's own cycle
                        "drop_at_kill_valid"};
  // the CONC = 0 build holds the cap and the core flow; the rest is the default's
  const char *need0[] = {"decline_cap", "decline_place", "launch", "demote_trigger", "demote_fallback", "restore_alloc",
                         "activate", "free_pk", "free_exit", "kill_host", "kill_fault"};
  std::vector<const char *> needs(std::begin(need), std::end(need));
  if (!kConc) needs.assign(std::begin(need0), std::end(need0));
  unsigned miss = 0;
  if (!cg)
    for (const char *k : needs)
      if (!hits_all.count(k)) {
        std::fprintf(stderr, "rau_ctx: coverage %s not hit\n", k);
        ++miss;
      }
  if (std::getenv("CTX_TB_HITS"))
    for (auto &kv : hits_all) std::fprintf(stderr, "  %-24s %u\n", kv.first.c_str(), kv.second);
  std::printf("rau_ctx: dropped sends %llu, each checked through its refund: %llu\n", (unsigned long long)b.drops,
              (unsigned long long)b.dropChecks);
  const bool ok = b.fails == 0 && miss == 0;
  // decline_cap needs CONC = 0: at MIG_MAX = 4 the migrations hold every
  // tier-1 slot, so no ACTIVE warp is left to trigger
  std::printf("rau_ctx%s%s%s: %s, %llu cycles, %u checks, %u mismatches, %u coverage points missed: %s\n",
              kConc ? "" : " conc0", g_ctl.empty() ? "" : " control ", g_ctl.c_str(), cg ? scenario.c_str() : "random",
              (unsigned long long)b.cyc, b.checked, b.fails, miss, ok ? "PASS" : "FAIL");
  return ok ? 0 : 1;
}

}   // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  g_argv = argv;
  std::string scen;
  const char *vcd = nullptr;
  for (int i = 1; i + 1 < argc; ++i) {
    if (!std::strcmp(argv[i], "--control")) g_ctl = argv[i + 1];
    if (!std::strcmp(argv[i], "--cg")) scen = argv[i + 1], vcd = i + 2 < argc ? argv[i + 2] : nullptr;
    if (!std::strcmp(argv[i], "--vcd")) vcd = argv[i + 1];
    if (!std::strcmp(argv[i], "--seed")) g_seed = std::strtoull(argv[i + 1], nullptr, 0);
  }
  return run(scen, vcd);
}
