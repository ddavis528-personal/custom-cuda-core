// MA's hardware prefetcher model for DCU (PF-62; MA-70, MA rev 517; AR 510).
// Owner: MA. dcu_core holds one when Config::pf.en is set and calls it at
// five points (DI-191): a demand miss's allocation, a demand use of a
// prefetched line (a hit on its pf bit, or a merge into its miss buffer),
// an idle bank cycle (its tag check and miss buffer), the fill's victim
// pick (an unused prefetched line evicted) and the MLC request pick (last).
// Off, dcu_core never builds it and never calls it: the run is bit-exact.
//
// The design (MA-70): a stream table of `streams` entries, each a page
// (64 KiB, CCV_L_PAGE_SHIFT), its last line, a stride of 1 to stride_max
// lines either way and a confidence; a stream confirmed after `train`
// misses (next-line mode: every miss, stride +1) runs ahead of its demand,
// up to `distance` lines past it, at most `degree` new lines a trigger. A
// candidate waits in its bank's queue (`queue` entries, the newest dropped
// when full) for an idle bank cycle, where dcu_core checks its tag and
// takes a miss buffer while more than `reserve` are free in the bank and
// fewer than `inflight` prefetches of the bank are out. An accuracy
// throttle, an epoch of `epoch` cycles: useful over issued below `acc_lo`
// percent steps the running degree down (to 1), above `acc_hi` up (to
// `degree`). Never past its page, so no translation. Only load misses
// train (train_st off): a prefetched line a store then needs costs an
// ownership round trip. A demand merging into a prefetch still queued for
// MLC lifts it to the miss queue (promote). The defaults are MA's price
// (MA revs 520, 523): S1 -1.38%, stream -36/-65/-69% at TB latency
// 20/300/1000. A bank's cap is min(inflight, its ids - reserve - its
// demand misses): at the defaults the reserve binds.
#ifndef CCV_DCU_PF_H
#define CCV_DCU_PF_H

#include <algorithm>
#include <cstdint>
#include <cstdlib>
#include <deque>
#include <vector>

#include "ccv_params.h"

namespace ccv {
namespace dcu {

struct PfConfig {
  bool en = false;           ///< CCV_DCU_PF: the prefetcher (off: dcu_core holds none)
  bool next_line = false;    ///< CCV_DCU_PF_MODE=nl: next-line, every miss a trigger at stride +1
  unsigned streams = kDcuPfStreams;   ///< CCV_DCU_PF_STREAMS: the table's size (params, MA-72; hardware, not a knob)
  unsigned degree = 4;       ///< CCV_DCU_PF_DEGREE: new lines a trigger, 0 to 7 (0: trains, issues none)
  unsigned distance = 16;    ///< CCV_DCU_PF_DISTANCE: lines ahead of the demand, 1 to 63
  unsigned train = 2;        ///< CCV_DCU_PF_TRAIN: misses that confirm a stream, 1 to 3
  unsigned stride_max = 4;   ///< CCV_DCU_PF_STRIDE_MAX: largest stride in lines, 1 to 7
  unsigned reserve = 4;      ///< CCV_DCU_PF_RESERVE: a bank's miss buffers kept for demand
  unsigned inflight = 16;    ///< CCV_DCU_PF_INFLIGHT: a bank's prefetches in flight
  unsigned queue = kDcuPfQueue;       ///< a bank's candidate queue in use (PF_LIMITS QUEUE_USED, 1 to CCV_DCU_PF_QUEUE; MA-72)
  bool promote = true;       ///< CCV_DCU_PF_PROMOTE: a demand merging into a queued prefetch sends it as a miss
  bool train_st = false;     ///< CCV_DCU_PF_TRAIN_ST: a store miss trains a stream
  bool insert_lru = true;    ///< CCV_DCU_PF_INSERT=lru|mru: a prefetch fill's PLRU position
  bool throttle = true;      ///< CCV_DCU_PF_THROTTLE
  unsigned trig_delay = 0;   ///< CCV_DCU_PF_TRIG_DELAY: with expand > 0, a trigger's candidates may move into the bank queues only this many cycles after its train (the RTL's table and sequencer stages, DI-209/210)
  unsigned seq_trigs = 0;    ///< CCV_DCU_PF_SEQ_TRIGS: with expand > 0, the triggers the sequencer holds (the expanding one and those waiting, in order); 0 unbounded. A trigger past it is refused and its stream's next does not move, so it leaves no hole (MA rev 544, 547)
  unsigned first_mul = 0;    ///< CCV_DCU_PF_FIRST_MUL: a trigger with no run-ahead left (a new stream, or the demand caught up) issues up to first_mul x the running degree; 0 or 1 off (DI-209 (6c), MA rev 549)
  unsigned expand = 0;       ///< CCV_DCU_PF_EXPAND: 0 queues a trigger's candidates at once; n > 0 moves n a cycle into the bank queues (the RTL sequencer, DI-204 (3))
  unsigned epoch = 4096;     ///< CCV_DCU_PF_EPOCH, cycles
  unsigned acc_lo = 25, acc_hi = 75;   ///< CCV_DCU_PF_ACC_LO / _HI, percent
};

class Pf {
public:
  struct Counters { uint64_t issued = 0, useful = 0, late = 0, dropped = 0, evicted_unused = 0, replaced = 0; };

  Pf(const PfConfig &c, unsigned banks, unsigned line_bytes, unsigned page_shift)
      : c_(c), lb_(line_bytes), ps_(page_shift), q_(banks), cur_degree_(c.degree), st_(c.streams) {}

  const PfConfig &config() const { return c_; }
  const Counters &counters() const { return n_; }
  unsigned degree() const { return cur_degree_; }

  /// A demand miss allocated its own buffer (line aligned PA).
  template <class BankOf> void onMiss(uint64_t now, uint64_t pa, BankOf bank_of) { train(now, pa, bank_of, false); }
  /// A demand used a prefetched line: a hit on its pf bit, or (late) a
  /// merge into its miss buffer. The stream runs on from it.
  /// Both halves at once: the model's original form (DI-207 (d)).
  template <class BankOf> void onUse(uint64_t now, uint64_t pa, bool late, BankOf bank_of) {
    onUseCount(late);
    onUseTrain(now, pa, bank_of);
  }
  /// The count half, called when the use happens: USEFUL (late included),
  /// LATE, and the throttle epoch's useful count. A train intake that drops
  /// the use event still counts it (MA rev 539 (5)).
  void onUseCount(bool late) {
    ++n_.useful;
    ++ep_useful_;
    if (late) ++n_.late;
  }
  /// The train half, called through the train intake.
  template <class BankOf> void onUseTrain(uint64_t now, uint64_t pa, BankOf bank_of) { train(now, pa, bank_of, true); }
  void onEvictUnused() { ++n_.evicted_unused; }
  void onIssue() {
    ++n_.issued;
    ++ep_issued_;
  }
  void onDrop() { ++n_.dropped; }
  /// Bank b's oldest candidate, or none.
  bool head(unsigned b, uint64_t &pa) const {
    if (q_[b].empty()) return false;
    pa = q_[b].front();
    return true;
  }
  void pop(unsigned b) { q_[b].pop_front(); }
  bool queued() const {
    if (!seq_.empty()) return true;
    for (const auto &q : q_)
      if (!q.empty()) return true;
    return false;
  }
  /// Once a cycle: the throttle's epoch.
  void tick(uint64_t now) {
    // The sequencer (expand > 0): candidates enter their bank queues
    // `expand` a cycle, oldest trigger first.
    for (unsigned k = 0; k != c_.expand && !seq_.empty() && seq_.front().ready <= now; ++k) {
      pushBank(seq_.front().pa, seq_.front().bank);
      seq_.pop_front();
    }
    if (!c_.throttle || !c_.epoch || now % c_.epoch) return;
    if (ep_issued_) {
      const uint64_t acc = 100 * ep_useful_ / ep_issued_;
      if (acc < c_.acc_lo && cur_degree_ > 1) --cur_degree_;
      else if (acc > c_.acc_hi && cur_degree_ < c_.degree) ++cur_degree_;
    }
    ep_useful_ = ep_issued_ = 0;
  }

private:
  struct Stream {
    bool valid = false;
    uint64_t page = 0, last = 0, next = 0;   ///< line indices within the PA (pa / line)
    int stride = 0;
    unsigned conf = 0;
    uint64_t used = 0;
  };
  PfConfig c_;
  unsigned lb_, ps_;
  std::vector<std::deque<uint64_t>> q_;
  unsigned cur_degree_;
  std::vector<Stream> st_;
  struct Cand { uint64_t pa; unsigned bank; uint64_t ready, trig; };
  std::deque<Cand> seq_;   ///< expand > 0: candidates not yet queued, each with the cycle it may move
  uint64_t tnow_ = 0;      ///< the cycle of the train in progress
  uint64_t trg_ = 0;       ///< the trigger in progress (its candidates' group in seq_)
  /// Triggers in seq_: each one's candidates sit together, oldest first.
  unsigned triggers() const {
    unsigned g = seq_.empty() ? 0 : 1;
    for (size_t i = 1; i < seq_.size(); ++i) g += seq_[i].trig != seq_[i - 1].trig;
    return g;
  }
  Counters n_;
  uint64_t ep_useful_ = 0, ep_issued_ = 0, tick_ = 0;

  uint64_t pageOf(uint64_t li) const { return (li * lb_) >> ps_; }

  template <class BankOf> void push(uint64_t li, BankOf bank_of) {
    const uint64_t pa = li * lb_;
    if (c_.expand) seq_.push_back(Cand{pa, bank_of(pa), tnow_ + c_.trig_delay, trg_});
    else pushBank(pa, bank_of(pa));
  }
  void pushBank(uint64_t pa, unsigned b) {
    auto &q = q_[b];
    if (std::find(q.begin(), q.end(), pa) != q.end()) return;
    if (q.size() >= c_.queue) {
      ++n_.dropped;
      return;
    }
    q.push_back(pa);
  }

  template <class BankOf> void train(uint64_t now, uint64_t pa, BankOf bank_of, bool use) {
    tnow_ = now;
    const uint64_t li = pa / lb_, pg = pageOf(li);
    const int smax = int(c_.next_line ? 1 : c_.stride_max);
    Stream *s = nullptr;
    for (auto &x : st_)
      if (x.valid && x.page == pg) {
        const int64_t d = int64_t(li) - int64_t(x.last);
        // A use inside the run-ahead window keeps its stream (the demand
        // reaching a prefetched line); a miss within the largest stride.
        const bool near = use ? (x.stride && ((x.stride > 0) == (d > 0) || d == 0)) : (d && std::abs(d) <= smax);
        if (near && (!s || x.used > s->used)) s = &x;
      }
    if (!s) {
      if (use) return;   // a use whose stream was replaced: nothing to run on
      Stream *v = &st_[0];
      for (auto &x : st_)
        if (!x.valid || (v->valid && x.used < v->used)) v = &x;
      if (v->valid) ++n_.replaced;
      *v = Stream{};
      v->valid = true;
      v->page = pg;
      v->last = li;
      v->next = li;
      v->used = ++tick_;
      if (c_.next_line || c_.train <= 1) {
        v->stride = 1;
        v->conf = c_.train;
        v->next = li + 1;
        issue(*v, li, bank_of);
      }
      return;
    }
    s->used = ++tick_;
    if (!use) {
      const int d = int(int64_t(li) - int64_t(s->last));
      if (c_.next_line) {
        s->stride = 1;
      } else if (d == s->stride) {
        if (s->conf < 3) ++s->conf;
      } else {
        s->stride = d;
        s->conf = 1;
        s->next = li + uint64_t(int64_t(d));
      }
    }
    const int sg = s->stride >= 0 ? 1 : -1;
    if (!use || int64_t(li) * sg > int64_t(s->last) * sg) s->last = li;
    // Confirmed: train misses seen at one stride (the first miss counts).
    if (s->conf + 1 >= c_.train || c_.next_line) issue(*s, s->last, bank_of);
  }

  /// Lines past `from` at the stream's stride, up to distance strides
  /// ahead, at most the running degree, never past the page.
  template <class BankOf> void issue(Stream &s, uint64_t from, BankOf bank_of) {
    if (!s.stride || !cur_degree_) return;
    const int64_t st = s.stride;
    const int64_t lim = int64_t(from) + st * int64_t(c_.distance);
    auto ahead = [&](int64_t a, int64_t b) { return st > 0 ? a > b : a < b; };
    if (c_.expand && c_.seq_trigs && triggers() >= c_.seq_trigs) return;   // refused: next stays
    int64_t n = int64_t(s.next);
    unsigned deg = cur_degree_;
    if (!ahead(n, int64_t(from))) {
      n = int64_t(from) + st;
      if (c_.first_mul > 1) deg *= c_.first_mul;
    }
    ++trg_;
    for (unsigned k = 0; k != deg && !ahead(n, lim); ++k, n += st) {
      if (n < 0 || pageOf(uint64_t(n)) != s.page) break;
      push(uint64_t(n), bank_of);
    }
    s.next = uint64_t(n);
  }
};

} // namespace dcu
} // namespace ccv
#endif // CCV_DCU_PF_H
