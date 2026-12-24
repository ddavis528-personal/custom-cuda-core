//===-- admit_tb.cpp - rau_admit against a value model ----------------------===//
//
// Drives rtl/rau/rau_admit.sv and holds its outputs, every cycle, to a value
// model of the RAU tab's admission in the model's terms (sim/rau/rau_core.cpp:
// search(), stepSearch(), admit(), decideZero(), takeZeroDone(), takeDrain(),
// the order's push and removals, resourceFree()), at the RTL's documented
// timing (rtl/rau/rau_admit.sv's header): the order written at the end of
// acc_v's cycle from acc_ld's capture (WI-51); a cfg kill_req's entry
// removed a cycle after the take, no start in that cycle (WI-52); the last
// search cycle's abort on anything that may kill or stop launches at its
// end (WI-50 (b)); C8's releases from rau_ctx and rau_kill a cycle late.
//
// The bench plays the rest of RAU and its neighbours:
// - rau_intake: accepted grids into free entries (acc_ld a cycle ahead of
//   acc_v), leads with no acc_v (L2), grids of 0 CTAs; an entry frees once
//   it is exhausted (or killed) and no CTA is live.
// - rau_ctx: the context free map (an admission's contexts held from its
//   capture of adm_v, freed one by one later), the pending sends, a slot's
//   retire level, its syu free a while later, its drain-readable level a
//   while after that (dropped at its capture of the slot's next adm_v), and
//   a resource-free pulse a cycle after each context's free.
// - rau_kill: faults and machine checks (kmay a cycle ahead), host kill
//   requests on cfg (the entry in kph from the next cycle), kill ends, clears.
// - CRU's cfg: launch_enable; SPM: the credit and zero_done in order; MIU:
//   the drain level.
//
// Runs: random segments. --cg <idle|medium|high> <vcd> runs one clock-gating
// scenario (tools/check-cg.py). --control <c> breaks one rule in the model,
// and the run must fail (test/rau/run-rtl.sh):
//   noreset  an accepted entry keeps its last grid's live count and exhausted
//   killins  a fault at the insert's edge does not drop the insert
//   ctxsend  the context pick does not mask the admission in flight to rau_ctx
//   rdstale  the drain reads a slot rau_ctx has not yet seen re-admitted
//   nolead   acc_v is taken without its lead (L1's control)
//   phantom  a lead with no acc_v inserts its entry (L2's control)
//   kmay     the last cycle ignores kmay (WI-50's)
//   kreqstart a search starts in the cycle a cfg kill_req's grids leave (WI-52)
//   abkreq   ... ignores a cfg's kill_req at its take (WI-50 (b), Qb1)
//   abft     ... ignores a status's fault_taken at its take
//   abue     ... ignores a mig_done's ue at its take
// Exit 0 only with no mismatch and every coverage point hit (outside --cg).
//===----------------------------------------------------------------------===//
#include "Vrau_admit.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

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

constexpr unsigned kNG = 8, kNS = 8, kNW = 32, kNB = 64, kSL = 9, kNGR = 1024, kDepth = 4, kNCN = 6;
std::string g_ctl;
uint64_t g_seed = 12345;   // --seed n: the random run's world
// --r7 extra: R7's measure (WA re:WI-55): back-to-back grids of 1 and of 2
// CTAs, 8 each, with the head's shape window (hchg) longer by `extra` in the
// value model; at 0 the RTL is checked against it, past 0 the model alone.
int g_r7 = -1;
unsigned g_r7n = 0;        // the directed grids' CTAs (0: not directed)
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

// What the bench drives in a cycle.
struct In {
  bool cfgv = false, le = false, kreq = false;
  bool stv = false, ft = false, mdv = false, ue = false;
  bool ald = false, av = false;
  unsigned ae = 0, aw = 0, agr = 0, abc = 0;
  uint32_t acnt = 0, afirst = 0;
  bool kv = false, hk0 = false, kwait = false, kend = false, dead = false, kmay = false;
  unsigned kkind = 0, kph = 0;
  bool cclr = false;
  unsigned cclri = 0;
  uint32_t cfree = 0xffffffffu;
  bool sfv = false, rf = false, apend = false;
  unsigned sfs = 0, sret = 0, crd = 0, crl = 0;   // crl: crd's lead (its rise at the next edge)
  bool zdv = false, dlv = false, zcr = false;
  unsigned dl = 0xff;
};

struct Slot {
  unsigned st = 0;   // 0 FREE, 1 BUSY (LIVE or RETIRING), 2 ZEROING
  bool zp = false;
  unsigned grid = 0, sb = 0, sl = 0, bb = 0, bc = 0, w = 0;
  uint32_t ctaid = 0;
  unsigned yg = 0;
  bool fresh = false;   // a drain freed it at the last edge: not picked this cycle (spf)
};
struct Entry {
  uint32_t fc = 0, cc = 0, next = 0, left = 0;
  unsigned w = 0, gr = 0, bc = 0, lv = 0;
  bool exh = false;
};

// The value model: M(t) and the cycle's step.
struct Model {
  // leads captured (what lands this cycle)
  bool cfgc = false, stc = false, mdc = false, aldc = false, zdc = false, dlc = false;
  bool kqc = false, kfc = false, ccc = false;
  bool kpc = false, hchg = false;
  unsigned hxc = 0;       // --r7: the window's extra cycles left   // WI-53: the kill_req removal's cycle; the head's shape loading
  unsigned kphc = 0;
  std::array<bool, kNCN> incq{};
  int pushe1 = -1;        // the entry pushed in the cycle before (WI-53 M5)
  bool succ1 = false;     // an admission in the cycle before (kill_at_admv)   // M2: the counters count a cycle after the search's end
  int kins = -1;   // control killins: the entry inserted at a kill's edge
  unsigned cci = 0;
  bool le = false, rzp = true, rzd = false;
  std::vector<unsigned> ord;   // oldest first
  std::array<Entry, kNG> e{};
  unsigned sc = 0, sgrid = 0;
  uint32_t fctx = 0;
  bool fce = false;
  int fbar = -1, fspm = -1;
  bool rf = false, sf = false;
  unsigned admh1 = 0, admh2 = 0;   // the slot admitted 1 and 2 cycles before
  uint64_t bf = ~0ull;
  uint64_t relp = 0;      // R4: the syu free's release, in the map a cycle later (release late)
  std::array<Slot, kNS> s{};
  std::deque<unsigned> zq;   // slot + 1; 0 the reset zero
  unsigned cr = kDepth;
  bool admv = false;
  unsigned adms = 0, admg = 0, admsb = 0, admsl = 0, admbb = 0, admbc = 0, admw = 0;
  uint32_t admm = 0, admct = 0;
  uint32_t admm2 = 0, admm3 = 0;   // the mask's second and third cycles: rau_admit's CFL, 3 (WA re:WI-62, X2; WA re:WI-113 (2))
  std::array<uint32_t, kNCN> cnt{};
  unsigned dlq = 0xff;
  std::map<std::string, unsigned> hits;
  void hit(const char *k) { ++hits[k]; }

  bool snz(unsigned i) const { return s[i].st != 0 && s[i].sb != s[i].sl; }
  bool fits(unsigned base, unsigned g) const {
    if (base + g > kNGR) return false;
    for (unsigned i = 0; i < kNS; ++i)
      if (snz(i) && base < s[i].sl && s[i].sb < base + g) return false;
    return true;
  }
  int head() const { return ord.empty() ? -1 : int(ord.front()); }

  // The cycle's outputs that are logic of inputs (the spm_zero valid).
  bool zwant(const In &in) const { return !in.dead && (rzp || std::any_of(s.begin(), s.end(), [](const Slot &x) { return x.zp; })); }

  struct Step {
    bool zgo = false;
    uint64_t zpay = 0;
  };

  Step step(const In &in) {
    Step o;
    const bool dead = in.dead;
    const bool killing = in.kv || in.kwait;
    const uint32_t cf = in.cfree & ~(admv && g_ctl != "ctxsend" ? admm : 0u) & ~admm2 & ~admm3;
    const uint32_t admm_was = admv ? admm : 0u;
    const bool late = in.kend || in.sfv || in.rf;
    const bool rfe = rf || late, sfe = sf && !late;
    const int h = head();
    const Entry hz = h >= 0 ? e[unsigned(h)] : Entry{};
    // ---- the search ----
    const bool may = sc == 0 && !ord.empty() && le && rzd && (!hchg || g_ctl == "hchgstart") && hxc == 0;
    // WI-52 (K1): no start in a cycle whose end removes grids rau_admit did
    // not originate (control kreqstart drops the cfg kill_req's hold)
    // WI-53: nor while the kill_req's grids leave (kpc, a cycle later), nor
    // while the head's shape loads after a change other than a push into an
    // empty order (hchg; controls kpcstart and hchgstart drop each)
    const bool start = may && !killing && !dead && !sfe && (!kqc || g_ctl == "kreqstart") && !kfc &&
                       (!kpc || g_ctl == "kpcstart");
    bool succ = false, hold = false, fail = false, exh_now = false;
    unsigned slot = 0;
    const bool kab = kqc && h >= 0 && ((in.kph >> unsigned(h)) & 1u);
    bool ctx_ok = false, bar_ok = false, slot_ok = false, spm_ok = false;
    // a control may lose the head under a search (kreqstart: the kill_req's
    // grids leave a cycle after it starts); the model drops the search and
    // the bench counts the mismatches that follow
    if (sc != 0 && h < 0 && !g_ctl.empty()) sc = 0;
    if (sc != 0 && h < 0) std::fprintf(stderr, "model: search at j %u with the order empty\n", sc), std::abort();
    if (sc == kSL) {
      // WI-50 (b), Qb1: each source of a kill that may start at t's end
      // aborts; a control drops one source each
      bool abort = killing || dead || (in.kmay && g_ctl != "kmay") ||
                   (cfgc && ((in.kreq && g_ctl != "abkreq") || !in.le)) ||
                   (stc && in.ft && g_ctl != "abft") || (mdc && in.ue && g_ctl != "abue");
      ctx_ok = fce && (fctx & ~cf) == 0;
      if (hz.bc == 0) bar_ok = true;
      else if (fbar >= 0) {
        const uint64_t run = ((1ull << hz.bc) - 1) << unsigned(fbar);
        bar_ok = (bf & run) == run;
      }
      int sl = -1;
      for (unsigned i = 0; i < kNS && sl < 0; ++i)
        if (s[i].st == 0 && !s[i].fresh) sl = int(i);
      slot_ok = sl >= 0;
      slot = sl < 0 ? 0 : unsigned(sl);
      spm_ok = hz.gr == 0 || fspm >= 0;
      const bool ok = ctx_ok && bar_ok && slot_ok && spm_ok;
      if (!killing && !dead) {
        if (cfgc && in.kreq) hit("abort_kreq");
        if (stc && in.ft) hit("abort_ft");
        if (mdc && in.ue) hit("abort_ue");
      }
      if (abort || kab) hit(in.kmay && !killing ? "abort_kmay" : "abort");
      else if (ok && (in.apend || admv)) hold = true, hit("hold_apend");
      else if (ok) succ = true;
      else fail = true;
      exh_now = succ && hz.left == 1;
    }
    // SPM: this cycle's candidate (j = sc, or 1 at a start).
    const unsigned j = sc == 0 ? 1 : sc;
    int cand = -1;
    if (j == 1) cand = 0;
    else if (j >= 2 && j - 2 < kNS && snz(j - 2)) cand = int(s[j - 2].sl);
    const bool fit = cand >= 0 && fits(unsigned(cand), hz.gr);
    // C7 and C13 at j = 1, from M(t).
    int nbar = -1;
    if (hz.bc > 0)
      for (unsigned i = 0; i + hz.bc <= kNB && nbar < 0; ++i) {
        const uint64_t run = ((1ull << hz.bc) - 1) << i;
        if ((bf & run) == run) nbar = int(i);
      }
    uint32_t nctx = 0;
    for (unsigned c = 0; c < kNW && pop(nctx) < hz.w; ++c)
      if ((cf >> c) & 1u) nctx |= 1u << c;
    const bool nenough = pop(cf) >= hz.w;

    // ---- the drain, the zero ----
    const unsigned lvl = dlc ? in.dl : dlq;
    // C3 (WA re:WI-55; rev 276 (2)): a drain is applied in the cycle its
    // condition first holds
    unsigned drc = 0;
    if (rzd && !dead)
      for (unsigned i = 0; i < kNS; ++i) {
        // rau_ctx's crd falls 3 cycles after adm_v (admc, aev, srt): the slot
        // admitted in this cycle or either of the 2 before is not readable
        const bool stale = ((admv && adms == i) || (((admh1 | admh2) >> i) & 1u)) && g_ctl != "rdstale";
        if (s[i].st == 1 && ((in.crd >> i) & 1u) && !stale && ((lvl >> i) & 1u)) drc |= 1u << i;
      }
    const unsigned drn = drc;
    admh2 = admh1; admh1 = admv ? 1u << adms : 0u;
    bool drain_free = false;
    for (unsigned i = 0; i < kNS; ++i)
      if (((drn >> i) & 1u) && !snz(i)) drain_free = true;
    if (drn) hit("drain");
    if (drain_free) hit("drain_free");
    // the send: from M(t) and the credit at t's start
    const bool want = zwant(in);
    int zpick = -2;
    if (want) {
      if (rzp) zpick = -1;
      else
        for (unsigned i = 0; i < kNS && zpick == -2; ++i)
          if (s[i].zp) zpick = int(i);
      if (cr == 0) hit("zero_credit_wait");
      else {
        o.zgo = true;
        const unsigned b = zpick < 0 ? 0 : s[unsigned(zpick)].sb, l = zpick < 0 ? kNGR : s[unsigned(zpick)].sl;
        o.zpay = (uint64_t((l * 128 - 1) & 0x1ffff) << 17) | ((b * 128) & 0x1ffff);
      }
    }
    const bool zpop = zdc && !zq.empty();
    const unsigned zhead = zq.empty() ? 0 : zq.front();
    const bool zdone = zdc && !dead;

    // ---- the intake ----
    const bool drop = in.kv && in.kkind != 0;
    bool ins = (g_ctl == "nolead" ? true : aldc) && in.av && !drop;
    if (g_ctl == "phantom" && aldc && !in.av) ins = true;
    // killins: the insert at the kill edge survives the kill's removal
    // a cycle later (the RTL computing the removal without it)
    if (g_ctl == "killins") ins = (aldc && in.av);
    const int kept = kins;
    kins = (g_ctl == "killins" && aldc && in.av && drop) ? int(in.ae) : -1;
    if (aldc && in.av && drop) hit("insert_dropped_by_kill");
    if (aldc && !in.av) hit("lead_without_valid");
    const bool ins_rf = ins && in.acnt != 0;
    const bool le_rise = cfgc && in.le && !le;
    const bool ev_take = le_rise || zdone || drain_free;

    // ---- next state ----
    // C8
    const bool nrf = start ? ev_take : (rfe || ev_take || ins_rf);
    const bool nsf = fail ? !(rfe || ev_take || ins_rf) : (sfe && !(ev_take || ins_rf));
    if (fail && !(rfe || ev_take || ins_rf)) hit("search_failed");
    if (fail && (rfe || ev_take || ins_rf)) hit("fail_retry");
    // search picks
    if (may) {
      fbar = nbar;
      fctx = nctx;
      fce = nenough;
    }
    if (start || (sc != 0 && fspm < 0)) {
      if (start) fspm = -1;
      if (fit && hz.gr != 0 && fspm < 0) fspm = cand;
    }
    // counters (C9), the clear first
    std::array<bool, kNCN> inc{succ, fail && !ctx_ok, fail && !slot_ok, fail && !spm_ok, fail && !bar_ok, false};
    if (fail && !spm_ok) {
      bool dirty = false;
      for (unsigned i = 0; i < kNS; ++i)
        dirty = dirty || (snz(i) && (s[i].st == 2 || (s[i].st == 1 && ((in.sret >> i) & 1u))));
      inc[5] = dirty;
      if (dirty) hit("wait_dirty");
    }
    for (unsigned i = 0; i < kNCN; ++i) {
      const bool iq = g_ctl == "cntnow" ? inc[i] : incq[i];
      if (ccc && cci == i + 1) cnt[i] = iq ? 1 : 0;
      else if (iq && cnt[i] != ~0u) ++cnt[i];
    }
    incq = inc;
    if (fail) {
      if (!ctx_ok) hit("wait_ctx");
      if (!slot_ok) hit("wait_cta");
      if (!spm_ok) hit("wait_spm");
      if (!bar_ok) hit("wait_bar");
    }
    // the admission
    const bool admv_n = succ;
    if (succ) {
      hit("admit");
      if (exh_now) hit("exhaust");
      Entry &g = e[unsigned(h)];
      for (unsigned u = 0; u < kNS; ++u)
        if (u != slot && s[u].st != 0) s[u].yg |= 1u << slot;
      Slot &x = s[slot];
      x = Slot{};
      x.st = 1;
      x.grid = unsigned(h);
      x.ctaid = g.next;
      x.sb = g.gr ? unsigned(fspm) : 0;
      x.sl = g.gr ? unsigned(fspm) + g.gr : 0;
      x.bc = g.bc;
      x.bb = g.bc ? unsigned(fbar) : 0;
      x.w = g.w;
      if (g.bc) bf &= ~(((1ull << g.bc) - 1) << x.bb);
      adms = slot, admm = fctx, admg = unsigned(h), admct = g.next, admsb = x.sb, admsl = x.sl, admbb = x.bb,
      admbc = x.bc, admw = x.w;
      ++g.next;
      --g.left;
      ++g.lv;
      if (exh_now) g.exh = true;
    }
    if (hold || (sc == kSL && !succ && !hold) || succ) {
      // the slot fields the RTL writes at j = 9 regardless (FREE slot: unread)
    }
    admm3 = admm2; admm2 = admm_was;
    admv = admv_n;
    // the syu free's barrier release (rau_ctx, a cycle late), seen by C7 a
    // cycle after that (R4: the map's flops take it, the finder reads them)
    bf |= relp;
    relp = 0;
    if (in.sfv) {
      const Slot &x = s[in.sfs];
      if (x.bc) relp = ((1ull << x.bc) - 1) << x.bb;
      hit("syu_free");
    }
    // drains
    for (Slot &x : s) x.fresh = false;
    for (unsigned i = 0; i < kNS; ++i)
      if ((drn >> i) & 1u) {
        Entry &g = e[s[i].grid];
        if (g.lv) --g.lv;
        if (snz(i)) {
          s[i].st = 2;
          s[i].zp = true;
        } else {
          s[i].st = 0;
          s[i].fresh = true;
        }
      }
    // zero send and done
    if (o.zgo) {
      if (zpick < 0) rzp = false;
      else s[unsigned(zpick)].zp = false;
      zq.push_back(zpick < 0 ? 0 : unsigned(zpick) + 1);
      if (zq.size() >= 2) hit("zero_queued_2");
    }
    if (zpop) {
      zq.pop_front();
      if (!dead) {
        if (zhead == 0) rzd = true;
        else s[zhead - 1].st = 0;
        hit("zero_done");
      }
    }
    cr = cr - (o.zgo ? 1 : 0) + (in.zcr ? 1 : 0);
    // the order: kill removals, exhaust, insert
    std::vector<unsigned> nord;
    for (unsigned x : ord) {
      bool rm = ((kfc || (kpc && ((kphc >> x) & 1u))) && int(x) != kept) || (exh_now && int(x) == h);
      if (kpc && ((kphc >> x) & 1u)) hit("host_kill_removes");
      if (kfc) hit("fault_clears_order");
      if (!rm) nord.push_back(x);
    }
    if (ins && in.acnt != 0) {
      if (std::find(nord.begin(), nord.end(), in.ae) == nord.end()) nord.push_back(in.ae);
      hit("insert");
    }
    if (aldc && in.av) {
      Entry &g = e[in.ae];
      const Entry old = g;
      g = Entry{};
      g.fc = g.next = in.afirst;
      g.cc = g.left = in.acnt;
      g.w = in.aw, g.gr = in.agr, g.bc = in.abc;
      if (g_ctl == "noreset") g.lv = old.lv, g.exh = old.exh;
      if (in.acnt == 0) hit("zero_ctas");
    }
    // WI-53 (1): a change of the head other than a push into an empty order
    // (the order less the kill's removals) loads its shape a cycle later
    bool base_empty = true;
    for (unsigned x : ord)
      if (!((kfc || (kpc && ((kphc >> x) & 1u))) && int(x) != kept)) base_empty = false;
    const bool w1 = aldc && base_empty && ins && in.acnt != 0;
    const bool ord_en = aldc || kpc || kfc || sc == kSL;
    const int nh = nord.empty() ? -1 : int(nord.front());
    const bool hchg_n = ord_en && nh != h && !w1;
    if (hchg_n && nh >= 0) hit("head_shape_load");
    // M5: the new head pushed in this cycle (its shape from the staging
    // register) or in the one before (from the copy just written)
    const int pushe = (ins && in.acnt != 0) ? int(in.ae) : -1;
    if (hchg_n && nh >= 0 && nh == pushe) hit("head_from_staging");
    if (hchg_n && nh >= 0 && nh == pushe1 && nh != pushe) hit("head_from_fresh_copy");
    pushe1 = pushe;
    // R4: a kill in the cycle the admission's messages leave sees the new
    // CTA (slive and sctaid are checked every cycle)
    if (succ1 && in.kmay) hit("kill_at_admv");
    // R4: a start in the cycle after an admission reads the staged rows
    // through the bypasses (its run off the map, its SPM range and grid)
    if (start && succ1) hit("start_at_admv");
    if (start && succ1 && admbc && h >= 0 && e[unsigned(h)].bc) hit("start_at_admv_bar");
    if (start && succ1 && admsl != admsb && h >= 0 && e[unsigned(h)].gr) hit("start_at_admv_spm");
    succ1 = succ;
    if (hchg && sc == 0 && !ord.empty() && le && rzd) hit("start_held_head");
    ord = nord;
    // search count
    if (start) sc = 2, sgrid = unsigned(h), hit("start");
    else if (sc != 0) {
      if (kab || in.kv) sc = 0, hit("search_killed");
      else if (sc == kSL) sc = hold ? kSL : 0;
      else ++sc;
    }
    if (may && !start && kqc) hit("start_held_kill_req");
    rf = nrf;
    sf = nsf;
    // launch_enable, the drain level, the captures
    if (cfgc) le = in.le;
    if (dlc) dlq = in.dl;
    hxc = hchg ? unsigned(g_r7 > 0 ? g_r7 : 0) : (hxc ? hxc - 1 : 0);
    hchg = hchg_n;
    if (kpc && may && !start) hit("start_held_kpc");
    kpc = kqc;
    if (kqc) kphc = in.kph & ((1u << kNG) - 1);
    kqc = cfgc && in.kreq;
    kfc = in.kv && in.kkind != 0;
    ccc = in.cclr && in.cclri >= 1 && in.cclri <= kNCN;
    cci = in.cclri;
    cfgc = in.cfgv, stc = in.stv, mdc = in.mdv, aldc = in.ald, zdc = in.zdv, dlc = in.dlv;
    return o;
  }
};

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vrau_admit> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  Model m;
  bool zv_want = false, pay_due = false;   // the model's send at d: valid in d + 1, payload in d + 2
  uint64_t zpay_next = 0, pay_want = 0;

  explicit Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    ctx->assertOn(g_ctl.empty() && g_r7 <= 0);   // r7 +N: the model alone, the RTL unchecked
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vrau_admit>(ctx.get());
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
  void chk(const char *what, uint64_t got, uint64_t want) {
    ++checked;
    if (g_r7 > 0) return;   // the RTL has no longer window: the model alone
    if (got != want && ++fails <= 20)
      std::fprintf(stderr, "rau_admit: cycle %llu: %s %llx, want %llx\n", (unsigned long long)cyc, what,
                   (unsigned long long)got, (unsigned long long)want);
  }
  void drive(const In &in) {
    auto &d = *dut;
    d.cfgv_ca00h = in.cfgv; d.le_ca01h = in.le; d.kreq_ca01h = in.kreq;
    d.stv_ca00h = in.stv; d.ft_ca01h = in.ft; d.mdv_ca00h = in.mdv; d.ue_ca01h = in.ue;
    d.acc_ld_ca00h = in.ald; d.acc_v_ca01h = in.av; d.acc_e_ca01h = in.ae; d.acc_w_ca01h = in.aw;
    d.acc_gran_ca01h = in.agr; d.acc_bar_ca01h = in.abc; d.acc_cnt_ca01h = in.acnt; d.acc_nz_ca01h = in.acnt != 0; d.acc_first_ca01h = in.afirst;
    d.kv_ca01h = in.kv; d.kkind_ca01h = in.kkind; d.hk0_ca01h = in.hk0; d.kph_ca01h = in.kph;
    d.kwait_ca01h = in.kwait; d.kend_ca01h = in.kend; d.dead_ca01h = in.dead; d.kmay_ca01h = in.kmay;
    d.cclr_v_ca01h = in.cclr; d.cclr_i_ca01h = in.cclri;
    d.cfree_ca01h = in.cfree; d.sfv_ca01h = in.sfv; d.sfs_ca01h = in.sfs; d.rf_ca01h = in.rf;
    d.apend_ca01h = in.apend; d.sret_ca01h = in.sret; d.crd_ca01h = in.crd; d.crl_ca01h = in.crl;
    d.zdv_ca00h = in.zdv; d.dlv_ca00h = in.dlv; d.dl_ca01h = in.dl; d.zcr_ca01h = in.zcr;
  }
  void check(const In &in) {
    const Model &M = m;
    chk("adm_v", dut->adm_v_ca02h, M.admv);
    if (M.admv) {
      chk("adm slot", dut->adm_s_ca02h, M.adms);
      chk("adm mask", dut->adm_m_ca02h, M.admm);
      for (unsigned w = 0, k = 0; w < kNW; ++w)   // warp_in_cta: the rank in the mask (option D)
        if ((M.admm >> w) & 1u) chk("adm warp_in_cta", get(dut->adm_wk_ca02h, 5 * w, 5), k++);
      chk("adm grid", dut->adm_g_ca02h, M.admg);
      chk("adm msel", dut->msel_ca02h, 1u << M.admg);
      chk("adm ctaid", dut->adm_ct_ca02h, M.admct);
      chk("adm spm base", dut->adm_sb_ca02h, M.admsb);
      chk("adm spm limit", dut->adm_sl_ca02h, M.admsl);
      chk("adm bar base", dut->adm_bb_ca02h, M.admbb);
      chk("adm bar count", dut->adm_bc_ca02h, M.admbc);
      chk("adm warps", dut->adm_w_ca02h, M.admw);
    }
    unsigned exh = 0, nol = 0, live = 0;
    for (unsigned g = 0; g < kNG; ++g) {
      exh |= unsigned(M.e[g].exh) << g;
      nol |= unsigned(M.e[g].lv == 0) << g;
    }
    chk("exhausted", dut->exh_ca02h, exh);
    chk("no live CTA", dut->nol_ca02h, nol);
    for (unsigned i = 0; i < kNS; ++i) live |= unsigned(M.s[i].st == 1) << i;
    chk("slive", dut->slive_ca02h, live);
    for (unsigned i = 0; i < kNS; ++i) {
      if (M.s[i].st == 0) continue;
      chk("slot ctaid", get(dut->sctaid_ca02h, 32 * i, 32), M.s[i].ctaid);
      unsigned yg = unsigned((dut->syg_ca02h >> (kNS * i)) & 0xff), nf = 0;
      for (unsigned u = 0; u < kNS; ++u) nf |= unsigned(M.s[u].st != 0) << u;
      chk("younger", yg & nf, M.s[i].yg & nf);
    }
    for (unsigned i = 0; i < kNCN; ++i) chk("counter", get(dut->ocnt_ca02h, 32 * i, 32), M.cnt[i]);
    (void)in;
    chk("spm_zero valid", dut->zv_ca02h, zv_want);
    if (pay_due) chk("spm_zero payload", dut->zp_ca03h, pay_want);
  }
  void cycle(const In &in, bool rst, bool rst_pin = true) {
    dut->rau_core_clk = 0;
    dut->rst_n = !(rst && rst_pin);
    drive(in);
    eval();
    if (!rst) check(in);
    Model::Step st{};
    if (!rst) st = m.step(in);
    dut->rau_core_clk = 1;
    eval();
    pay_due = zv_want;
    pay_want = zpay_next;
    zv_want = !rst && st.zgo;
    zpay_next = st.zpay;
    ++cyc;
  }
};

// The world: the bench's neighbours. Inputs are scheduled at absolute
// cycles; levels (kwait, dead, the free map, rau_ctx's levels) are held here.
struct World {
  std::mt19937_64 rng;
  explicit World(uint64_t seed) : rng(seed) {}
  unsigned pick(unsigned n) { return n ? unsigned(rng() % n) : 0; }
  bool p(unsigned pct) { return pick(100) < pct; }
  std::map<uint64_t, std::vector<std::function<void(In &)>>> at;
  void sched(uint64_t c, std::function<void(In &)> f) { at[c].push_back(std::move(f)); }

  std::array<int, kNW> cslot{};     // -1 free
  uint32_t rsv = 0, rsv2 = 0;                 // admitted last cycle: rau_ctx's table writes them a cycle after its adm_v capture (X2)
  std::array<unsigned, kNS> held{}; // contexts held per slot
  std::array<bool, kNS> sret{}, crd{}, crdq{};   // crd: the value at the next cycle; crdq: this cycle's
  std::array<uint64_t, kNG> acc_at{};
  std::array<bool, kNG> elive{};
  uint64_t apend_to = 0, kill_to = 0, zdone_last = 0, kv_grid = 0;
  uint64_t quiet_to = 0;   // a spell with no new grids, so the order drains to one
  bool killing = false, dead = false, le = true, mc_done = false;
  unsigned lvl = 0xff, load = 50, kills = 3;
  unsigned dsent = ~0u;   // the drain level last sent (MIU sends on a change)
  bool idle = false, allow_mc = false;
  unsigned r7_left = 0;   // --r7: directed grids still to accept
  uint64_t r7_next = 0, r7_first = 0;
  bool cgm = false;       // a clock-gating scenario: steady load (no quiet spells or aimed pushes)

  void reset() {
    at.clear();
    cslot.fill(-1);
    held.fill(0);
    sret.fill(false);
    crd.fill(false);
    crdq.fill(false);
    acc_at.fill(0);
    elive.fill(false);
    apend_to = kill_to = zdone_last = kv_grid = quiet_to = 0;
    killing = dead = mc_done = false;
    le = true;
    lvl = 0xff;
    dsent = ~0u;
  }

  void free_ctx(uint64_t c, unsigned w) {
    sched(c, [this, c, w](In &) {
      if (cslot[w] < 0) return;
      const unsigned s = unsigned(cslot[w]);
      cslot[w] = -1;
      sched(c + 1, [](In &i) { i.rf = true; });
      if (--held[s] == 0) {
        sched(c + 1, [this, s](In &) { sret[s] = true; });
        const uint64_t f = c + 2 + pick(3);
        sched(f, [s](In &i) { i.sfv = true; i.sfs = s; });
        sched(f + pick(6), [this, s](In &) { if (sret[s]) crd[s] = true; });   // crd is a cycle ahead: seen at f + 1 + pick(6)
      }
    });
  }

  // A kill: kmay the cycle before its start where rau_kill decides it, a
  // lead's landing where rau_admit captures it; kv, the wait, the end.
  void kill(uint64_t c, unsigned kind, unsigned src, unsigned kph) {
    killing = true;
    if (src == 0) sched(c, [](In &i) { i.kmay = true; });
    if (src == 1) { sched(c - 1, [](In &i) { i.stv = true; }); sched(c, [](In &i) { i.ft = true; }); }
    if (src == 2) { sched(c - 1, [](In &i) { i.mdv = true; }); sched(c, [](In &i) { i.ue = true; }); }
    sched(c + 1, [kind, kph](In &i) { i.kv = true; i.kkind = kind; i.kph = kph; });
    if (kind != 0 && p(50)) kv_grid = c + 1;   // a grid accepted at kv (G3)
    const uint64_t n = 3 + pick(25);   // rau_kill: the wait flop follows kv, kend after it
    for (uint64_t k = 2; k < n; ++k) sched(c + k, [](In &i) { i.kwait = true; });
    sched(c + n, [this, kind](In &i) {
      i.kend = true;
      killing = false;
      if (kind >= 4) dead = true, mc_done = true;
    });
    kill_to = c + n + 1;
    // the kill frees its warps' contexts within its wait
    for (unsigned w = 0; w < kNW; ++w)
      if (cslot[w] >= 0 && (kind != 0 || p(50))) free_ctx(c + 1 + pick(unsigned(n)), w);
  }

  In make(Model &m, uint64_t c) {
    In in;
    in.le = le;
    auto it = at.find(c);
    if (it != at.end()) {
      for (auto &f : it->second) f(in);
      at.erase(it);
    }
    in.dead = dead;
    uint32_t free = 0;
    for (unsigned w = 0; w < kNW; ++w)
      if (cslot[w] < 0) free |= 1u << w;
    in.cfree = free | rsv | rsv2;   // rau_ctx's cfree drops an admission's contexts at adm_v + 3
    rsv2 = rsv;
    rsv = m.admv ? m.admm : 0u;
    in.apend = c < apend_to;
    for (unsigned s = 0; s < kNS; ++s) {
      in.sret |= unsigned(sret[s]) << s;
      in.crd |= unsigned(crdq[s]) << s;
      in.crl |= unsigned(crd[s] && !crdq[s]) << s;   // rau_ctx's crl: crd rises at the next edge
      crdq[s] = crd[s];
    }
    const bool rep = p(80);   // drawn first, so the scenarios' stream is unchanged
    if (p(2)) lvl ^= 1u << pick(kNS);
    if (p(10)) lvl = 0xff;
    // MIU sends the level when it changes (miu_block); a functional run also
    // repeats it, which a clock-gating scenario does not
    in.dlv = lvl != dsent || (!cgm && rep);
    if (in.dlv) dsent = lvl;
    in.dl = lvl;
    if (p(1)) in.cclr = true, in.cclri = pick(9);

    // rau_ctx sees the admission (m.admv is the RTL's adm_v this cycle)
    if (m.admv) {
      const unsigned s = m.adms;
      for (unsigned w = 0; w < kNW; ++w)
        if ((m.admm >> w) & 1u) {
          cslot[w] = int(s);
          ++held[s];
          free_ctx(c + 2 + pick(g_r7n ? 20 : load > 60 ? (cgm ? 60 : 400) : 120), w);   // a cg scenario keeps lifetimes short: high stays busier than medium
        }
      sret[s] = false;
      sched(c + 2, [this, s](In &) { crd[s] = false; });   // rau_ctx's crd falls at adm_v + 3 (rau_tb; crd is a cycle ahead)
      apend_to = c + 1 + pick(p(15) ? 24 : 4);   // ctx's write at times outlasts the next search
    }
    if (dead) return in;
    // an entry frees once its grid is done or killed and has no CTA live
    for (unsigned e = 0; e < kNG; ++e)
      if (elive[e] && c > acc_at[e] + 2 && m.e[e].lv == 0 &&
          std::find(m.ord.begin(), m.ord.end(), e) == m.ord.end() && p(20))
        elive[e] = false;
    // a grid: the lead now, acc_v next cycle
    // (or aimed at the head's last admission, so the push lands in j = 9 or
    // the cycle before and becomes the head: WI-53 M5's two cases)
    if (g_r7n && r7_left && c >= r7_next) {
      int fe = -1;
      for (unsigned e = 0; e < kNG && fe < 0; ++e)
        if (!elive[e]) fe = int(e);
      if (fe >= 0) {
        in.ald = true;
        In a{};
        a.av = true;
        a.ae = unsigned(fe);
        a.aw = 1;
        a.agr = 0;
        a.abc = 0;
        a.acnt = g_r7n;
        a.afirst = 0;
        elive[unsigned(fe)] = true, acc_at[unsigned(fe)] = c + 1;
        if (!r7_first) r7_first = c + 1;
        --r7_left;
        r7_next = c + 2;
        sched(c + 1, [a](In &i) {
          i.av = a.av; i.ae = a.ae; i.aw = a.aw; i.agr = a.agr; i.abc = a.abc; i.acnt = a.acnt; i.afirst = a.afirst;
        });
      }
    }
    const bool aim_push = !idle && !cgm && m.ord.size() == 1 && m.e[m.ord[0]].left == 1 &&
                          ((m.sc == kSL - 1 && p(95)) || ((m.sc == kSL || m.sc == kSL - 2) && p(60)));
    if (!idle && !cgm && c > quiet_to + 400 && pick(400) == 0) quiet_to = c + 150 + pick(250);
    if ((!idle && c > quiet_to && p(load / 3 + 1)) || c + 1 == kv_grid || aim_push) {
      int fe = -1;
      for (unsigned e = 0; e < kNG && fe < 0; ++e)
        if (!elive[(e + pick(kNG)) % kNG]) fe = int((e + pick(kNG)) % kNG);
      for (unsigned e = 0; e < kNG && (fe < 0 || elive[unsigned(fe)]); ++e)
        if (!elive[e]) fe = int(e);
      if (fe >= 0 && !elive[unsigned(fe)]) {   // may land with a kill's kv (G3)
        in.ald = true;
        In a{};
        a.av = g_ctl == "nolead" || !p(10);
        a.ae = unsigned(fe);
        a.aw = 1 + pick(p(20) ? 32 : 6);
        a.agr = p(30) ? 0 : 1 + pick(p(15) ? 1024 : 160);
        a.abc = p(30) ? 0 : 1 + pick(16);
        a.acnt = p(6) ? 0 : 1 + pick(p(30) ? 12 : 3);
        a.afirst = uint32_t(rng());
        if (g_ctl == "nolead") in.ald = false;
        if (a.av) elive[unsigned(fe)] = true, acc_at[unsigned(fe)] = c + 1;
        sched(c + 1, [a](In &i) {
          i.av = a.av; i.ae = a.ae; i.aw = a.aw; i.agr = a.agr; i.abc = a.abc; i.acnt = a.acnt; i.afirst = a.afirst;
        });
      }
    }
    // cfg: launch_enable, and at times a host kill request (its entry in kph next cycle)
    if (!idle && !in.cfgv && p(2) && !at.count(c + 1)) {
      in.cfgv = true;
      const bool nle = p(85), kreq = p(40);
      le = nle;
      unsigned ent = 0;
      if (kreq && !m.ord.empty()) ent = 1u << m.ord[pick(unsigned(m.ord.size()))];
      sched(c + 1, [nle, kreq](In &i) { i.le = nle; i.kreq = kreq; });
      if (kreq) {
        const unsigned hold = 1 + pick(4);
        for (unsigned k = 0; k < hold; ++k) sched(c + 2 + k, [ent](In &i) { i.kph |= ent; });
        if (!killing && c > kill_to && p(30)) kill(c + 1 + hold, 0, 0, ent);
      }
    }
    // faults: from a status, a mig_done, or rau_kill's own start
    // (or aimed so the kill's take lands on a search's last cycle, WI-50 Qb1)
    const bool aim = m.sc == kSL - 2 && p(8);
    if (!killing && c > kill_to + 2 && kills && (p(1) || aim)) {
      --kills;
      const bool mc = allow_mc && kills == 0;
      kill(c + 2, mc ? 4 : 1, pick(3), 0);   // src 1, 2: the lead at c + 1
    }
    // R4 (kill_at_admv): rau_kill decides a kill in the cycle the admission's
    // messages leave (kmay at j = 9 + 1), its mask built from slive/sctaid then
    if (!killing && c > kill_to + 2 && kills && m.sc == kSL - 1 && p(6)) {
      --kills;
      kill(c + 2, 1, 0, 0);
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
    w.reset();
    w.load = cg ? (scenario == "idle" ? 0 : scenario == "medium" ? 40 : 90) : 10 + w.pick(90);
    w.idle = cg && scenario == "idle";
    w.cgm = cg;
    w.kills = cg ? 0 : w.pick(6);
    w.allow_mc = !cg && seg % 5 == 4;
    for (int r = 0; r < 4; ++r) b.cycle(In{}, true);
    for (int r = 0; r < 2; ++r) b.cycle(In{}, true, false);   // rst_n's two stages (RST-1)
    w.reset();
    const uint64_t c0 = b.cyc;
    w.sched(c0, [](In &i) { i.cfgv = true; });
    w.sched(c0 + 1, [](In &i) { i.le = true; });
    const unsigned len = cg ? 4000 : 2500 + w.pick(2500);
    std::deque<uint64_t> zq;
    for (unsigned k = 0; k < len; ++k) {
      const uint64_t c = b.cyc;
      In in = w.make(b.m, c);
      // spm: credits and dones for this cycle's send (the model's)
      const bool zgo = b.m.zwant(in) && b.m.cr > 0;
      b.cycle(in, false);
      if (zgo) {
        // a quarter of the credits come back slowly, so the depth runs out
        w.sched(c + 1 + (w.pick(4) == 0 ? w.pick(60) : w.pick(6)), [](In &i) { i.zcr = true; });
        uint64_t d = std::max<uint64_t>(c + 3 + w.pick(40), w.zdone_last + 1);
        w.zdone_last = d;
        w.sched(d, [](In &i) { i.zdv = true; });
      }
    }
  }
  const char *need[] = {"start", "admit", "exhaust", "insert", "zero_ctas", "lead_without_valid",
                        "insert_dropped_by_kill", "host_kill_removes", "fault_clears_order", "start_held_kill_req",
                        "search_killed", "abort", "abort_kmay", "abort_kreq", "abort_ft", "abort_ue", "hold_apend", "wait_ctx", "wait_cta", "wait_spm",
                        "wait_bar", "wait_dirty", "search_failed", "fail_retry", "drain", "drain_free",
                        "syu_free", "zero_done", "zero_queued_2", "zero_credit_wait",
                        "head_shape_load", "start_held_head", "start_held_kpc", "head_from_staging",
                        "head_from_fresh_copy", "kill_at_admv", "start_at_admv",
                        "start_at_admv_bar", "start_at_admv_spm"};
  unsigned miss = 0;
  if (!cg)
    for (const char *k : need)
      if (!b.m.hits.count(k) && !hits_all.count(k)) {
        std::fprintf(stderr, "rau_admit: coverage %s not hit\n", k);
        ++miss;
      }
  const bool ok = b.fails == 0 && miss == 0;
  std::printf("rau_admit%s%s: %s, %llu cycles, %u checks, %u mismatches, %u coverage points missed: %s\n",
              g_ctl.empty() ? "" : " control ", g_ctl.c_str(), cg ? scenario.c_str() : "random",
              (unsigned long long)b.cyc, b.checked, b.fails, miss, ok ? "PASS" : "FAIL");
  return ok ? 0 : 1;
}

}   // namespace

// R7's measure: the cycles from the first grid's accepted to the last
// admission, 8 grids of g_r7n CTAs each.
int r7() {
  Bench b(nullptr);
  World w(g_seed);
  unsigned out[2];
  for (unsigned n = 1; n <= 2; ++n) {
    g_r7n = n;
    b.m = Model{};
    w.reset();
    w.idle = true; w.cgm = true; w.kills = 0; w.allow_mc = false; w.load = 0;
    for (int r = 0; r < 4; ++r) b.cycle(In{}, true);
    for (int r = 0; r < 2; ++r) b.cycle(In{}, true, false);
    w.reset();
    const uint64_t c0 = b.cyc;
    w.sched(c0, [](In &i) { i.cfgv = true; });
    w.sched(c0 + 1, [](In &i) { i.le = true; });
    // the grids start once the reset zero is done
    w.r7_left = 8; w.r7_next = c0 + 1100; w.r7_first = 0;
    unsigned adm = 0;
    uint64_t last = 0;
    for (unsigned k = 0; k < 4000 && adm < 8 * n; ++k) {
      const uint64_t c = b.cyc;
      In in = w.make(b.m, c);
      const bool zgo = b.m.zwant(in) && b.m.cr > 0;
      b.cycle(in, false);
      if (b.m.admv) ++adm, last = c;
      if (zgo) {
        w.sched(c + 2, [](In &i) { i.zcr = true; });
        uint64_t d = std::max<uint64_t>(c + 3, w.zdone_last + 1);
        w.zdone_last = d;
        w.sched(d, [](In &i) { i.zdv = true; });
      }
    }
    out[n - 1] = adm == 8 * n ? unsigned(last - w.r7_first) : 0;
    std::printf("rau_admit r7: window +%d, 8 grids of %u CTA(s): %u admissions in %u cycles\n", g_r7, n, adm,
                out[n - 1]);
  }
  std::printf("rau_admit r7: %u checks, %u mismatches%s\n", b.checked, b.fails, g_r7 > 0 ? " (model alone)" : "");
  return (g_r7 == 0 && b.fails) || !out[0] || !out[1] ? 1 : 0;
}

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
    if (!std::strcmp(argv[i], "--r7")) g_r7 = std::atoi(argv[i + 1]);
  }
  if (g_r7 >= 0) return r7();
  return run(scen, vcd);
}
