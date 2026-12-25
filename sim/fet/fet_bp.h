//===-- fet_bp.h - FET F18's direction predictor and BTB, functional -----===//
//
// FET F18 (FET tab rev 201; FA-41): the arrays and functions of F18 (3) and
// (13), as plain functions of the tables. Timing (B's pipe, the FTQ, L0, the
// update queues and the banks' ports) is the core's: this file says what a
// lookup returns and what a training update writes, never when.
//
// Every function here is F18 (13)'s, normative: the indices, tags, agree
// form, provider and alternate, the weak-new rule, training, allocation with
// the same-tag rule, aging, the duplicate filter's key, and the reset values.
// The BTB's set index and tag, and which control slot a third control of a
// window replaces, are not in (13): FI's reading, raised in the FI tab.
//
// Sizes are named as F18 (10)'s params will be (TI, FI-27 (1)); the model
// takes them from ccv::prov when they land.
//===----------------------------------------------------------------------===//
#ifndef CCV_FET_BP_H
#define CCV_FET_BP_H

#include "fet_predecode.h"

#include <algorithm>
#include <array>
#include <cstdint>
#include <deque>
#include <vector>

namespace ccv {
namespace fet {
namespace bp {

constexpr unsigned kTables = 5;          ///< CCV_FET_BP_TAGE_TABLES
constexpr unsigned kTageRows = 1024;     ///< CCV_FET_BP_TAGE_ENTRIES / 2: a row holds both control slots
constexpr unsigned kBaseRows = 2048;     ///< CCV_FET_BP_BASE_ENTRIES / 2
constexpr unsigned kLocalPerSlot = 4096; ///< CCV_FET_BP_LOCAL_ENTRIES / 2: one half per control slot
constexpr unsigned kLhRows = 128;        ///< CCV_FET_BP_LHIST_ENTRIES / 2, per tier-1 slot
constexpr unsigned kBtbSets = 256;       ///< CCV_FET_BTB_WINDOWS / ways
constexpr unsigned kBtbWays = 4;         ///< CCV_FET_BTB_WAYS
constexpr unsigned kFilter = 16;         ///< CCV_FET_BP_DEDUP
constexpr uint64_t kAgePeriod = 1u << 18;   ///< F18 (13): TAGE updates between useful shifts

/// fold(x, L, n): the XOR of the successive n-bit pieces of x's low L bits.
inline uint64_t fold(uint64_t x, unsigned L, unsigned n) {
  if (L < 64) x &= (uint64_t(1) << L) - 1;
  const uint64_t m = (uint64_t(1) << n) - 1;
  uint64_t r = 0;
  for (unsigned at = 0; at < L; at += n) r ^= (x >> at) & m;
  return r;
}

/// A slot's speculative histories: global (64) and path (16).
struct Hist {
  uint64_t g = 0;
  uint16_t p = 0;
  bool operator==(const Hist &o) const { return g == o.g && p == o.p; }
};

/// One branch's lookup: the final prediction, its two halves, and what
/// training needs (F18 (13), Prediction).
struct Look {
  bool pred = false;        ///< the chooser's pick
  bool tage = false;        ///< TAGE's prediction (after the weak-new rule)
  bool local = false;       ///< the local table's
  int prov = -1;            ///< provider table, -1: none (the base)
  int alt = -1;             ///< alternate table, -1: the base
  bool prov_pred = false, alt_pred = false;
  bool weak_new = false;    ///< the provider deferred to the alternate
  unsigned lh_idx = 0;      ///< the local-history entry it read
  uint16_t lh = 0;          ///< the local history it read
};

/// The direction predictor, shared by the slots but for the local
/// histories (per slot).
class Dir {
public:
  /// small: the 12 KB rung (F18 (3), AR 618), for Daniel's choice: tagged
  /// tables of 1,024 entries with 9-bit tags, 64 local-history rows a slot
  /// and a local table of 4,096. Each index loses a bit.
  explicit Dir(unsigned slots, bool small = false)
      : rb_(small ? 9 : 10), tb_(small ? 9 : 10), lb_(small ? 11 : 12), lh_rows_(small ? kLhRows / 2 : kLhRows),
        lhist_(slots, std::vector<uint16_t>(2 * lh_rows_, 0)) {
    reset();
  }

  void reset() {
    for (auto &t : tagged_) t.assign(2u << rb_, Tagged());
    base_.assign(2 * kBaseRows, 2);
    chooser_.assign(2 * kBaseRows, 1);
    local_.assign(2u << lb_, 2);
    for (auto &l : lhist_) l.assign(l.size(), 0);
    filter_.clear();
    updates_ = 0;
  }

  static unsigned histLen(unsigned i) { return 4u << i; }   // 4, 8, 16, 32, 64

  unsigned row(unsigned i, uint64_t pc, const Hist &h) const {
    const uint64_t win = pc >> 5;
    const unsigned L = histLen(i), P = L < 16 ? L : 16;
    uint64_t r = (win ^ (win >> 10) ^ fold(h.g, L, 10) ^ (fold(h.p, P, 10) << 1) ^ (0x9e5u * i)) % (1u << rb_);
    return unsigned((r & ~uint64_t(1)) | (win & 1));
  }
  /// The 12 KB rung's tag: FI's reading of "folded to 9 bits" (FI-29),
  /// the same form one bit narrower.
  unsigned tagOf(unsigned i, uint64_t pc, const Hist &h) const {
    const unsigned L = histLen(i);
    return unsigned(((pc >> 1) ^ fold(h.g, L, tb_) ^ (fold(h.g, L, tb_ - 1) << 1)) % (1u << tb_));
  }
  static unsigned plainIdx(uint64_t pc, unsigned c) { return 2 * unsigned((pc >> 5) % kBaseRows) + c; }
  unsigned lhIdx(uint64_t pc, unsigned c) const { return 2 * unsigned((pc >> 5) % lh_rows_) + c; }
  unsigned localIdx(uint64_t pc, unsigned c, uint16_t lh) const {
    const uint64_t win = pc >> 5;
    uint64_t r = (win ^ (win >> lb_) ^ fold(lh, 16, lb_)) % (1u << lb_);
    r = (r & ~uint64_t(1)) | (win & 1);
    return (1u << lb_) * c + unsigned(r);
  }

  /// A lookup with the slot's histories as they stand (B1 to B3). btfn is
  /// the branch's BTFN direction, from its BTB target.
  Look look(unsigned slot, uint64_t pc, unsigned c, bool btfn, const Hist &h) const {
    const unsigned li = lhIdx(pc, c);
    return lookWith(pc, c, btfn, h, li, lhist_[slot][li]);
  }

  Look lookWith(uint64_t pc, unsigned c, bool btfn, const Hist &h, unsigned li, uint16_t lh) const {
    Look o;
    o.lh_idx = li;
    o.lh = lh;
    for (int i = int(kTables) - 1; i >= 0; --i) {
      const Tagged &e = tagged_[i][2 * row(unsigned(i), pc, h) + c];
      if (e.tag != tagOf(unsigned(i), pc, h)) continue;
      if (o.prov < 0) o.prov = i;
      else { o.alt = i; break; }
    }
    const bool base_pred = (base_[plainIdx(pc, c)] >= 2) == btfn;
    o.alt_pred = o.alt >= 0 ? entry(o.alt, pc, c, h).ctr >= 0 : base_pred;
    if (o.prov >= 0) {
      const Tagged &p = entry(o.prov, pc, c, h);
      o.prov_pred = p.ctr >= 0;
      o.weak_new = (p.ctr == 0 || p.ctr == -1) && p.u == 0;
      o.tage = o.weak_new ? o.alt_pred : o.prov_pred;
    } else {
      o.prov_pred = base_pred;
      o.tage = base_pred;
    }
    o.local = (local_[localIdx(pc, c, lh)] >= 2) == btfn;
    o.pred = chooser_[plainIdx(pc, c)] >= 2 ? o.local : o.tage;
    return o;
  }

  /// B3: the branch's predicted direction into the histories (g, p and
  /// its local-history entry). brk lh-off: the local history is not written.
  static void shift(Hist &h, uint64_t pc, bool dir) {
    h.g = (h.g << 1) | (dir ? 1u : 0u);
    h.p = uint16_t((h.p << 2) | ((pc >> 1) & 3));
  }
  void writeLh(unsigned slot, unsigned li, uint16_t v) { lhist_[slot][li] = v; }
  uint16_t lhAt(unsigned slot, unsigned li) const { return lhist_[slot][li]; }

  /// A training update's writes, computed from what its read saw (F18
  /// (13), Ports): read in a cycle B leaves the bank free, written the next.
  /// A read in the cycle of an earlier update's write sees the old value
  /// (the RF writes at the clock edge), so two updates a cycle apart can
  /// both miss each other's allocation: the case the same-tag rule covers.
  struct Plan {
    struct TW { unsigned i, idx; uint16_t tag; int8_t ctr; uint8_t u; };
    struct BW { uint8_t arr, v; unsigned idx; };   // arr 0 base, 1 chooser, 2 local
    std::vector<TW> t;
    std::vector<BW> b;
    unsigned did = 0;   // 2 allocated, 4 same-tag, 8 aged, 16 provider gone
  };

  /// The duplicate filter (F18 (13), rev 222): checked at enqueue against
  /// the last 16 updates enqueued, so a duplicate never takes a queue entry.
  /// Its key is (PC 23, fold(g, 64, 12), outcome). True: a duplicate.
  bool dup(uint64_t pc, const Hist &h, bool taken) {
    const uint64_t key = ((pc & 0x7fffff) << 13) | (fold(h.g, 64, 12) << 1) | (taken ? 1u : 0u);
    for (uint64_t k : filter_)
      if (k == key) return true;
    filter_.push_back(key);
    if (filter_.size() > kFilter) filter_.pop_front();
    return false;
  }

  /// Training at resolution (F18 (13), Training): the read and the
  /// modification. o is B's lookup as the checkpoint kept it (its provider
  /// table and the four predictions; FI-28 (10)); the indices come from the
  /// checkpoint's histories. A split never reaches here.
  Plan read(uint64_t pc, unsigned c, bool btfn, const Hist &h, uint16_t lh, const Look &o, bool taken,
            bool sametag_on) const {
    Plan w;
    // The local table and the chooser always train.
    const unsigned lx = localIdx(pc, c, lh), px = plainIdx(pc, c);
    w.b.push_back({2, satv(local_[lx], taken == btfn ? 1 : -1, 0, 3), lx});
    if (o.local != o.tage) w.b.push_back({1, satv(chooser_[px], o.local == taken ? 1 : -1, 0, 3), px});
    auto tw = [&](unsigned i, const Tagged &e) {
      w.t.push_back({i, 2 * row(i, pc, h) + c, e.tag, e.ctr, e.u});
    };
    if (o.prov >= 0) {
      // The provider B found, trained only if its tag still matches.
      Tagged p = entry(o.prov, pc, c, h);
      if (p.tag == tagOf(unsigned(o.prov), pc, h)) {
        p.ctr = int8_t(satv8(p.ctr, taken ? 1 : -1, -4, 3));
        if (o.prov_pred != o.alt_pred) p.u = satv(p.u, o.prov_pred == taken ? 1 : -1, 0, 3);
        tw(unsigned(o.prov), p);
      } else {
        w.did |= 16;
      }
    } else {
      w.b.push_back({0, satv(base_[px], taken == btfn ? 1 : -1, 0, 3), px});
    }
    if (o.tage != taken) {
      bool done = false;
      for (unsigned i = unsigned(o.prov + 1); i < kTables && !done; ++i) {
        Tagged e = entry(int(i), pc, c, h);
        const unsigned t = tagOf(i, pc, h);
        if (sametag_on && e.tag == t) {
          e.ctr = int8_t(satv8(e.ctr, taken ? 1 : -1, -4, 3));
          tw(i, e);
          done = true;
          w.did |= 4;
        } else if (e.u == 0) {
          tw(i, {uint16_t(t), int8_t(taken ? 0 : -1), 0});
          done = true;
          w.did |= 2;
        }
      }
      if (!done)
        for (unsigned i = unsigned(o.prov + 1); i < kTables; ++i) {
          Tagged e = entry(int(i), pc, c, h);
          if (e.u) { --e.u; tw(i, e); }
        }
    }
    return w;
  }

  /// The write port, the cycle after the read. Counts a TAGE update for aging.
  unsigned write(const Plan &w) {
    for (const Plan::TW &t : w.t) tagged_[t.i][t.idx] = {t.tag, t.ctr, t.u};
    for (const Plan::BW &b : w.b) (b.arr == 0 ? base_ : b.arr == 1 ? chooser_ : local_)[b.idx] = b.v;
    unsigned did = w.did;
    if (++updates_ % kAgePeriod == 0) {
      for (auto &t : tagged_)
        for (Tagged &e : t) e.u >>= 1;
      did |= 8;
    }
    return did;
  }

  /// A lookup, then its read and write at once (the tests').
  unsigned train(uint64_t pc, unsigned c, bool btfn, const Hist &h, unsigned li, uint16_t lh, bool taken,
                 bool sametag_on) {
    return write(read(pc, c, btfn, h, lh, lookWith(pc, c, btfn, h, li, lh), taken, sametag_on));
  }

private:
  struct Tagged { uint16_t tag = 0; int8_t ctr = 0; uint8_t u = 0; };
  Tagged &entry(int i, uint64_t pc, unsigned c, const Hist &h) {
    return tagged_[unsigned(i)][2 * row(unsigned(i), pc, h) + c];
  }
  const Tagged &entry(int i, uint64_t pc, unsigned c, const Hist &h) const {
    return tagged_[unsigned(i)][2 * row(unsigned(i), pc, h) + c];
  }
  static void sat(uint8_t &v, int d, int lo, int hi) {
    const int n = int(v) + d;
    v = uint8_t(n < lo ? lo : n > hi ? hi : n);
  }
  static uint8_t satv(uint8_t v, int d, int lo, int hi) { sat(v, d, lo, hi); return v; }
  static int satv8(int8_t v, int d, int lo, int hi) { sat8(v, d, lo, hi); return v; }
  static void sat8(int8_t &v, int d, int lo, int hi) {
    const int n = int(v) + d;
    v = int8_t(n < lo ? lo : n > hi ? hi : n);
  }
  unsigned rb_, tb_, lb_, lh_rows_;   ///< row, tag and local-index bits; local-history rows
  std::array<std::vector<Tagged>, kTables> tagged_;
  std::vector<uint8_t> base_, chooser_, local_;
  std::vector<std::vector<uint16_t>> lhist_;
  std::deque<uint64_t> filter_;
  uint64_t updates_ = 0;
};

/// The BTB (F18 (3)): 1,024 windows of 32 bytes, 4-way, tree pseudo-LRU, a
/// tag of 10 bits and two control slots of {offset 4, kind, target}. The
/// set is the window's low 8 bits and the tag the next 10 (FI's reading;
/// F18 states neither).
class Btb {
public:
  enum class K : uint8_t { None, Branch, Jump, Call, Ret };
  /// len: the control's bytes, for a taken block's end and a call's push
  /// (FI-28 (8)).
  struct Ctl { K kind = K::None; unsigned off = 0; uint64_t target = 0; unsigned len = 0; };
  /// half: 0 lists the window's two lowest-offset controls, 1 the next two
  /// (F18 (3), (14); FET rev 227, FI-30).
  struct Entry { bool valid = false; unsigned tag = 0; unsigned half = 0; std::array<Ctl, 2> ctl{}; };
  /// A window's listed controls, in offset order (at most four).
  struct List { unsigned n = 0; std::array<Ctl, 4> c{}; };

  Btb() : sets_(kBtbSets) {}
  void reset() { sets_.assign(kBtbSets, Set()); }

  static unsigned setOf(uint64_t win) { return unsigned(win % kBtbSets); }
  static unsigned tagOf(uint64_t win) { return unsigned((win / kBtbSets) % 1024); }
  static unsigned offOf(uint64_t pc) { return unsigned((pc >> 1) & 15); }

  /// The window's controls from both its ways, read in one set access; a
  /// lookup touches each way's LRU only when asked.
  List list(uint64_t win, bool touch) {
    Set &s = sets_[setOf(win)];
    List l;
    for (unsigned h = 0; h != 2; ++h) {
      const int w = way(s, win, h);
      if (w < 0) continue;
      if (touch) s.touch(unsigned(w));
      for (const Ctl &c : s.e[unsigned(w)].ctl)
        if (c.kind != K::None && l.n < 4) l.c[l.n++] = c;
    }
    for (unsigned i = 1; i < l.n; ++i)   // at most four: an insertion sort
      for (unsigned j = i; j > 0 && l.c[j].off < l.c[j - 1].off; --j) std::swap(l.c[j], l.c[j - 1]);
    return l;
  }

  /// Whether the control at pc is listed.
  bool listed(uint64_t pc, K kind) {
    const List l = list(pc >> 5, false);
    for (unsigned i = 0; i != l.n; ++i)
      if (l.c[i].kind == kind && l.c[i].off == offOf(pc)) return true;
    return false;
  }

  /// D allocates a control it found unlisted (F18 (4), (14)). The row is
  /// rewritten with the window's controls in offset order, its four lowest
  /// kept: a new lower control moves the higher ones up, into half 1, and a
  /// fifth above them all is never listed (-1). keep_low false (a control,
  /// btb-keep-any): the new control displaces the highest instead. bumped
  /// reports a listed control dropped.
  int allocate(uint64_t pc, K kind, uint64_t target, unsigned len, bool *bumped = nullptr, bool keep_low = true) {
    const uint64_t win = pc >> 5;
    const unsigned off = offOf(pc);
    List l = list(win, false);
    std::vector<Ctl> v;
    for (unsigned i = 0; i != l.n; ++i)
      if (l.c[i].off != off) v.push_back(l.c[i]);   // the same offset of another kind: a false hit, replaced
    const Ctl nc{kind, off, target, len};
    v.push_back(nc);
    std::sort(v.begin(), v.end(), [](const Ctl &a, const Ctl &b) { return a.off < b.off; });
    if (bumped) *bumped = false;
    if (v.size() > 4) {
      if (v.back().off == off && keep_low) return -1;
      if (!keep_low) {
        // Displace the highest listed control other than the new one.
        for (size_t i = v.size(); i-- > 0;)
          if (v[i].off != off) { v.erase(v.begin() + long(i)); break; }
      } else {
        v.pop_back();
      }
      if (bumped) *bumped = true;
    }
    Set &s = sets_[setOf(win)];
    int w0 = way(s, win, 0), w1 = way(s, win, 1);
    auto fill = [&](int &w, unsigned h, int other) {
      if (w < 0) {
        w = int(s.victim(other));
        s.e[unsigned(w)] = Entry();
      }
      Entry &e = s.e[unsigned(w)];
      e.valid = true;
      e.tag = tagOf(win);
      e.half = h;
      e.ctl = {};
      for (unsigned k = 0; k != 2 && 2 * h + k < v.size(); ++k) e.ctl[k] = v[2 * h + k];
      s.touch(unsigned(w));
    };
    fill(w0, 0, w1);
    if (v.size() > 2) fill(w1, 1, w0);
    else if (w1 >= 0) s.e[unsigned(w1)].valid = false;
    for (unsigned i = 0; i != v.size(); ++i)
      if (v[i].off == off) return int(i);
    return -1;
  }

  /// A ret's last resolved target, written on its redirect.
  void setTarget(uint64_t pc, K kind, uint64_t target) {
    if (Ctl *c = at(pc, kind)) c->target = target;
  }
  /// A false hit: D invalidates that control.
  void invalidate(uint64_t pc, K kind) {
    if (Ctl *c = at(pc, kind)) *c = Ctl();
  }
  /// The model's test hook: drop the window's half h (its way aged out).
  void evictHalf(uint64_t win, unsigned h) {
    Set &s = sets_[setOf(win)];
    const int w = way(s, win, h);
    if (w >= 0) s.e[unsigned(w)].valid = false;
  }

private:
  struct Set {
    std::array<Entry, kBtbWays> e{};
    uint8_t plru = 0;   ///< tree: bit 0 root (1: right half older), bits 1-2 the halves
    void touch(unsigned w) {
      if (w < 2) { plru |= 1; plru = uint8_t(w == 0 ? (plru | 2) : (plru & ~2)); }
      else { plru &= ~1; plru = uint8_t(w == 2 ? (plru | 4) : (plru & ~4)); }
    }
    /// The pseudo-LRU victim, never way `keep` (the window's other half).
    unsigned victim(int keep = -1) const {
      for (unsigned w = 0; w != kBtbWays; ++w)
        if (!e[w].valid && int(w) != keep) return w;
      unsigned v = (plru & 1) ? ((plru & 4) ? 3 : 2) : ((plru & 2) ? 1 : 0);
      if (int(v) == keep) v ^= 1;   // its pair in the same half of the tree
      return v;
    }
  };
  static int way(const Set &s, uint64_t win, unsigned h) {
    for (unsigned w = 0; w != kBtbWays; ++w)
      if (s.e[w].valid && s.e[w].tag == tagOf(win) && s.e[w].half == h) return int(w);
    return -1;
  }
  Ctl *at(uint64_t pc, K kind) {
    Set &s = sets_[setOf(pc >> 5)];
    for (unsigned h = 0; h != 2; ++h) {
      const int w = way(s, pc >> 5, h);
      if (w < 0) continue;
      for (Ctl &c : s.e[unsigned(w)].ctl)
        if (c.kind == kind && c.off == offOf(pc)) return &c;
    }
    return nullptr;
  }
  std::vector<Set> sets_;
};

}  // namespace bp
}  // namespace fet
}  // namespace ccv

#endif  // CCV_FET_BP_H
