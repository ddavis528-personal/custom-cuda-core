//===-- dec_core.cpp - DEC's cycle-accurate model, decode aside ----------===//
//
// See dec_core.h for the timing this implements and the spec it follows.
//===----------------------------------------------------------------------===//
#include "dec_core.h"

#include <algorithm>
#include <cstdarg>
#include <cstdio>

namespace ccv {
namespace dec {

void Core::fail(const char *fmt, ...) {
  char b[512];
  va_list ap;
  va_start(ap, fmt);
  std::vsnprintf(b, sizeof b, fmt, ap);
  va_end(ap);
  fails_.push_back(b);
}

bool Core::idle() const {
  if (!rx_.empty() || !x1_.empty() || !e_.empty()) return false;
  for (const auto &b : buf_)
    if (!b.empty()) return false;
  return true;
}

unsigned Core::heldUops(unsigned k) const {
  unsigned n = 0;
  for (const Entry &e : buf_[k]) n += e.sh.n - e.sent;
  return n;
}

void Core::release(const Arrival &a, Out &out) {
  if (occ_[a.slot] == 0) {
    fail("dec: fet_dec slot %u returns a credit it does not hold", a.slot);
    return;
  }
  --occ_[a.slot];
  ++out.release[a.slot];
}

/// The kill's clear (D10 (5)): t+2 from kill_valid, every stage at once.
void Core::clearKilled(uint32_t mask, Out &out) {
  auto killed = [&](unsigned w) { return (mask >> (w & 31)) & 1u; };
  for (auto *v : {&rx_, &x1_})
    for (auto it = v->begin(); it != v->end();) {
      if (!killed(it->a.warp)) { ++it; continue; }
      release(it->a, out);
      out.dropped.push_back(it->a.tag);
      ++st_.kill_drops;
      it = v->erase(it);
    }
  for (unsigned k = 0; k != kTier1; ++k) {
    if (brk == "kill-spares-buffer") break;
    auto &b = buf_[k];
    for (auto it = b.begin(); it != b.end();) {
      if (!killed(it->a.warp)) { ++it; continue; }
      // M0's kill bins (D9 (4)): a pair X flagged and has not sent (the pair
      // half-selected: picked, waiting for two adjacent credits), and a crack
      // with its cursor inside it.
      if (flag_[k].on && flag_[k].tag == it->a.tag) ++st_.kill_pair_half;
      if (it->sel > 0 && it->sel < it->sh.n) ++st_.kill_mid_crack;
      release(it->a, out);
      out.dropped.push_back(it->a.tag);
      ++st_.kill_drops;
      it = b.erase(it);
    }
  }
  if (brk != "keep-killed-e")
    e_.erase(std::remove_if(e_.begin(), e_.end(),
                            [&](const Send &s) { return killed(s.warp); }),
             e_.end());
}

/// E: the uops X selected last cycle go out. An entry frees, and its fet_dec
/// credit returns, the cycle its last uop goes (D11 (7)).
void Core::emit(uint64_t t, Out &out, std::array<unsigned, kOut> &sent_now) {
  for (const Send &s : e_) {
    auto &b = buf_[s.tier1];
    auto it = std::find_if(b.begin(), b.end(), [&](const Entry &e) { return e.a.tag == s.tag; });
    if (it == b.end()) {
      fail("dec: a uop of instruction %llu goes out with no entry behind it",
           (unsigned long long)s.tag);
      continue;
    }
    if (it->sent == 0) {
      // (c1)'s bypass rule offers an instruction the cycle after its write.
      const unsigned tts = kTakeToSend + (c1Bypass() ? 1 : 0);
      if (t < it->landed + tts)
        fail("dec: instruction %llu goes out %llu cycles after landing (D13 (12): %u)",
             (unsigned long long)s.tag, (unsigned long long)(t - it->landed), tts);
      if (t == it->landed + tts) ++st_.bypass;
    }
    ++it->sent;
    out.sends.push_back(s);
    ++sent_now[s.slot];
    ++st_.uops;
    if (it->sent == it->sh.n) {
      if (it != b.begin())
        fail("dec: instruction %llu finishes before an older one of tier-1 slot %u",
             (unsigned long long)s.tag, s.tier1);
      Arrival a = it->a;
      b.erase(it);
      out.freed.push_back(a.tag);
      ++st_.instrs;
      if (brk == "late-release") late_.push_back(a);
      else release(a, out);
    }
  }
  e_.clear();
}

/// X2: X1's registers write into their tier-1 slot's buffer; X1: last
/// cycle's arrivals decode into X1's registers (D13 (12)).
void Core::decode(uint64_t t) {
  for (Entry &e : x1_) {
    e.decoded = t;
    if (e.sh.n == 0 || (e.sh.pair && e.sh.n != 2)) {
      fail("dec: instruction %llu decodes to %u uops%s", (unsigned long long)e.a.tag, e.sh.n,
           e.sh.pair ? " as a pair" : "");
      if (e.sh.n == 0) e.sh.n = 1;
      e.sh.pair = e.sh.pair && e.sh.n == 2;
    }
    auto &b = buf_[e.a.tier1];
    b.push_back(e);
    if (b.size() > 2 * cfg_.depth)
      fail("dec: tier-1 slot %u buffers %zu instructions, past 2d = %u (D11 (7))", e.a.tier1,
           b.size(), 2 * cfg_.depth);
  }
  x1_.clear();
  for (Entry &e : rx_) {
    e.sh = dec_(e.a);
    x1_.push_back(e);
  }
  rx_.clear();
}

/// X's selection for E (D10, D11 (4)-(5)).
void Core::select(uint64_t t, const In &in, const std::array<unsigned, kOut> &sent_now) {
  // The credits E will hold next cycle: this cycle's, less E's sends now.
  std::array<bool, kOut> cred{};
  unsigned ncred = 0;
  for (unsigned s = 0; s != kOut; ++s) {
    const unsigned spent = brk == "no-credit-view" ? 0 : sent_now[s];
    cred[s] = in.cred[s] > spent;
    if (cfg_.c1 && (cfg_.c1_parts & 1) && brk != "c1-cred") {
      // (c1): the maps were made a cycle ago, from that cycle's view, and
      // a lane counts only if its counter also covers a send this cycle; a
      // credit is never assumed to return (D14 (3)).
      const bool c = cv1_[s] >= 2;
      st_.c1_cred_held += cred[s] && !c;
      cred[s] = c;
    }
    cv1_[s] = in.cv1 ? ((*in.cv1)[s] ? 2u : 0u) : in.cred[s] > spent ? in.cred[s] - spent : 0;
    ncred += cred[s];
  }
  const unsigned ncred0 = ncred;
  bool adjacent0 = false;
  for (unsigned s = 0; s + 1 < kOut; ++s) adjacent0 |= cred[s] && cred[s + 1];

  auto headOf = [&](unsigned k) -> const Entry * {
    for (const Entry &e : buf_[k])
      if (e.sel < e.sh.n) return &e;
    return nullptr;
  };

  // The order the tier-1 slots fill in.
  std::array<unsigned, kTier1> order{};
  const unsigned first = brk == "skip-pointer" ? (ptr_ + 1) % kTier1 : ptr_;
  for (unsigned i = 0; i != kTier1; ++i) order[i] = (first + i) % kTier1;
  if (cfg_.sel == Sel::Oldest)
    std::stable_sort(order.begin(), order.end(), [&](unsigned a, unsigned b) {
      const Entry *ha = headOf(a), *hb = headOf(b);
      if (!ha || !hb) return ha && !hb;
      return ha->landed < hb->landed;
    });

  std::array<bool, kTier1> head{}, sent{}, rem{};
  for (unsigned k = 0; k != kTier1; ++k) {
    const Entry *h = headOf(k);
    head[k] = h != nullptr;
    // (c1): a crack's remainder waits the cycle after a part placement,
    // unless (the relief) its slot holds the pointer; with c1_parts bit 8
    // (the head state a cycle late), two cycles.
    const bool late = (cfg_.c1_parts & 8) && brk != "c1-rem1";
    if (h && cfg_.c1 && (cfg_.c1_parts & 2) && brk != "c1-rem" && h->sel > 0 &&
        (h->part + 1 == t || (late && h->part + 2 == t)) && !(cfg_.c1 == 2 && k == ptr_)) {
      rem[k] = true;
      head[k] = false;
      ++st_.c1_rem_defer;
    } else if (h && cfg_.c1 && (cfg_.c1_parts & 8) && h->sel > 0 && h->part + 3 == t) {
      ++st_.c1_rem2;   // EI-27 (2)'s bin: offered once its two cycles' wait is over
    }
  }
  unsigned pos = 0;
  auto nextCred = [&](unsigned from) -> int {
    for (unsigned s = from; s < kOut; ++s)
      if (cred[s]) return int(s);
    return -1;
  };
  auto nextPair = [&](unsigned from) -> int {
    for (unsigned s = from; s + 1 < kOut; ++s)
      if (cred[s] && cred[s + 1]) return int(s);
    return -1;
  };
  auto place = [&](Entry &e, unsigned s) {
    e_.push_back({s, e.a.warp, e.a.tier1, e.a.tag, e.sel, e.sh.n, e.sh.pair, e.sh.fault});
    cred[s] = false;
    --ncred;
    ++e.sel;
    pos = s + 1;
  };
  auto entryOf = [&](unsigned k, uint64_t tag) -> Entry * {
    for (Entry &e : buf_[k])
      if (e.a.tag == tag) return &e;
    return nullptr;
  };

  // THE PAIR-WAIT FLAG (D12 (5), AR 563). A flag whose pair a kill took is
  // gone. When the uop X would offer first (slot p's head under rr, the
  // oldest head under oldest) is a pair's first and no two consecutive
  // output slots hold a credit, X flags that slot.
  for (unsigned k = 0; k != kTier1; ++k)
    if (flag_[k].on && !entryOf(k, flag_[k].tag) && brk != "kill-keeps-flag") flag_[k].on = false;
  bool flags0 = false;
  for (const Flag &f : flag_) flags0 |= f.on;
  bool set_now = false;
  if (head[order[0]] && brk != "no-pair-wait") {
    const unsigned k = order[0];
    const Entry *h = headOf(k);
    if (!flag_[k].on && h->sh.pair && h->sel == 0 && !adjacent0) {
      flag_[k] = {true, h->a.tag, t};
      set_now = true;
    }
  }
  // While a flag is set X sends no other uop; the flagged pairs go, older
  // flag first, each in the first cycle two consecutive slots hold credits.
  std::vector<unsigned> flagged;
  for (unsigned k : order)
    if (flag_[k].on) flagged.push_back(k);
  std::stable_sort(flagged.begin(), flagged.end(),
                   [&](unsigned a, unsigned b) { return flag_[a].since < flag_[b].since; });
  bool hold = false;
  std::array<const Entry *, kTier1> fpair{};   // the flagged pair that went
  for (unsigned k : flagged) {
    const int a = nextPair(pos);
    if (a < 0) { hold = true; break; }
    Entry *e = entryOf(k, flag_[k].tag);
    place(*e, unsigned(a));
    place(*e, unsigned(a) + 1);
    sent[k] = true;
    fpair[k] = e;
    flag_[k].on = false;
  }
  if (hold) {
    for (const Flag &f : flag_) st_.pair_wait += f.on;
    for (unsigned k = 0; k != kTier1; ++k)
      if (head[k] && !flag_[k].on) { ++st_.singles_held; break; }
  }

  // The walk's reach (D15 rev 76, EI-30): under b2 the slot three after
  // the pointer is offered only when the other three offer nothing (their
  // maps the identity), from the walk's start: lane 0, or past the flagged
  // pairs that went; under b1 never. Breaks: b2-p3 offers it always,
  // b2-never withholds it always (b1 under b2's name).
  const bool reach = cfg_.walk && cfg_.sel == Sel::RR && kTier1 == 4;
  const bool others = head[order[0]] || head[order[1]] || head[order[2]];
  std::array<bool, kTier1> walked{};   // the walk placed a uop of order[i]
  for (unsigned i = 0; i != kTier1; ++i) {
    const unsigned k = order[i];
    if (hold) break;
    if (rem[k]) continue;
    if (reach && cfg_.walk == 3 && i >= 2 && brk != "beta-p2") {
      if (head[k] && ncred > 0) ++st_.beta_withheld;
      continue;
    }
    if (reach && i == 3 && head[k] && (cfg_.walk == 1 || others || brk == "b2-never") &&
        brk != "b2-p3") {
      if (others && ncred > 0) ++st_.p3_withheld;
      continue;
    }
    const size_t walk0 = e_.size();
    unsigned offered = 0;           // the slot's heads at the cycle's start, so far
    for (Entry &e : buf_[k]) {
      if (e.sel == e.sh.n && &e != fpair[k]) continue;
      if (offered++ == cfg_.heads) break;
      if (e.sel == e.sh.n) continue;
      if (e.sh.pair && e.sel == 0 && brk != "split-pair") {
        // A pair that is not offered first waits for its turn without a flag.
        const int a = nextPair(pos);
        if (a < 0) break;
        place(e, unsigned(a));
        place(e, unsigned(a) + 1);
        sent[k] = true;
        continue;
      }
      if (brk == "no-cursor" && e.sel == 0) {
        unsigned left = 0;
        for (unsigned s = pos; s < kOut; ++s) left += cred[s];
        if (left < e.sh.n) break;
      }
      const unsigned before = e.sel;
      while (e.sel < e.sh.n) {
        const int s = nextCred(pos);
        if (s < 0) break;
        place(e, unsigned(s));
        sent[k] = true;
      }
      if (e.sel < e.sh.n) {
        if (e.sel > before) e.part = t;
        if (e.sel > before && before == 0) ++st_.crack_split;
        break;
      }
    }
    walked[i] = e_.size() > walk0;
  }

  // beta's assertion: the walk places nothing from p+2 or p+3.
  if (reach && cfg_.walk == 3 && (walked[2] || walked[3]))
    fail("dec: tier-1 slot %u (two or three after the pointer) walked under beta (DEC rev 80 (4))",
         walked[2] ? order[2] : order[3]);
  // b2's assertion: p+3 sends only when the other three send nothing.
  if (reach && cfg_.walk != 3 && walked[3]) {
    if (sent[order[0]] || sent[order[1]] || sent[order[2]])
      fail("dec: tier-1 slot %u (three after the pointer) sends beside another slot (D15 rev 76, b%u)",
           order[3], cfg_.walk);
    else if (!others && pos > 0 && !fpair[order[0]] && !fpair[order[1]] && !fpair[order[2]] &&
             !fpair[order[3]])
      ++st_.p3_lane0;
  }
  bool any = false;
  for (unsigned k = 0; k != kTier1; ++k) any |= sent[k];
  for (unsigned k = 0; k != kTier1; ++k) {
    if (!head[k] || sent[k]) continue;
    if (ncred == 0) ++st_.no_credit_head;
    if (any) ++st_.wait_beside;
  }

  // The pointer assertion (D11 (5)): with two credited output slots, the
  // pointer's slot sends if it has a head. The pair-wait hold is a working
  // path, never asserted against (D12 (5)): a cycle with a flag is exempt.
  if (cfg_.sel == Sel::RR && ncred0 >= 2 && head[ptr_] && !sent[ptr_] && !flags0 && !set_now)
    fail("dec: the pointer's tier-1 slot %u holds a head and sends nothing with %u "
         "credited output slots (D11 (5))", ptr_, ncred0);
}

/// The receiver flop: this cycle's arrivals.
void Core::receive(uint64_t t, const In &in, Out &out) {
  for (const Arrival &a : in.arrivals) {
    if (a.slot >= kIn || a.tier1 != a.slot / kBind) {
      fail("dec: fet_dec slot %u carries tier1_id %u (bound: slot / %u)", a.slot, a.tier1, kBind);
      continue;
    }
    if ((held_ >> (a.warp & 31)) & 1u && brk != "no-held") {
      // Dropped under the held mask, its credit returned as it lands.
      ++out.release[a.slot];
      out.dropped.push_back(a.tag);
      ++st_.held_drops;
      continue;
    }
    if (++occ_[a.slot] > cfg_.depth)
      fail("dec: fet_dec slot %u holds %u instructions, past its depth %u (D11 (7))", a.slot,
           occ_[a.slot], cfg_.depth);
    st_.max_occ = std::max(st_.max_occ, occ_[a.slot]);
    const unsigned k = a.tier1;
    bool held_here = !buf_[k].empty();
    bool epoch_other = false;
    for (const Entry &e : buf_[k]) epoch_other |= e.a.warp == a.warp && e.a.epoch != a.epoch;
    for (const auto *v : {&rx_, &x1_})
      for (const Entry &e : *v)
        if (e.a.tier1 == k) {
          held_here = true;
          epoch_other |= e.a.warp == a.warp && e.a.epoch != a.epoch;
        }
    if (warp_[k] != a.warp) {
      // No launch flush (D10): a new warp finds its slot empty.
      if (held_here)
        fail("dec: warp %u lands on tier-1 slot %u, which still holds warp %u's instructions",
             a.warp, k, warp_[k]);
      warp_[k] = a.warp;
    }
    if (epoch_other) ++st_.epoch_change;
    Entry e;
    e.a = a;
    e.landed = t;
    rx_.push_back(e);
  }
}

Out Core::cycle(uint64_t t, const In &in) {
  Out out;
  ++st_.cycles;
  // The pointer's step (D11 (5) as DEC rev 98 amends it): one tier-1 slot
  // on a cycle some tier-1 slot's buffer holds an entry at the cycle's
  // start (dec_slot's held count, ne), held otherwise. DEC's clock sleeps
  // only when none does, so the RTL's pointer stays this one through it.
  bool occupied = false;
  for (const auto &b : buf_) occupied |= !b.empty();

  for (const Arrival &a : late_) release(a, out);
  late_.clear();

  if (in.kill_valid) kv_ = t;
  if (in.kill) {
    if (!kv_ || *kv_ + 1 != t)
      fail("dec: a kill mask at %llu with no kill_valid the cycle before",
           (unsigned long long)t);
    const uint64_t kv = kv_ ? *kv_ : t - 1;
    clear_at_ = t + 1;
    clear_mask_ = in.kill->mask;
    kill_epoch_ = in.kill->epoch;
    ack_ = false;
    ack_at_ = kv + 3 + cfg_.arrive_lat + (brk == "late-ack" ? 1 : 0);
    if (*ack_at_ - kv > cfg_.ack_bound)
      fail("dec: the kill ack would go %llu cycles after kill_valid, past "
           "CCV_DEC_KILL_ACK_BOUND = %u", (unsigned long long)(*ack_at_ - kv), cfg_.ack_bound);
    st_.max_ack = std::max(st_.max_ack, unsigned(*ack_at_ - kv));
  }
  if (clear_at_ && *clear_at_ == t) {
    clearKilled(clear_mask_, out);
    held_ = clear_mask_;
    clear_at_.reset();
  }

  std::array<unsigned, kOut> sent_now{};
  emit(t, out, sent_now);
  decode(t);
  if (brk == "no-bypass" || c1Bypass()) {
    // X selects only from what the buffer held at the cycle's start: the
    // new entries wait a cycle.
    std::array<std::deque<Entry>, kTier1> fresh;
    for (unsigned k = 0; k != kTier1; ++k)
      while (!buf_[k].empty() && buf_[k].back().decoded == t) {
        fresh[k].push_front(buf_[k].back());
        buf_[k].pop_back();
      }
    for (unsigned k = 0; k != kTier1; ++k) {
      // An instruction its slot's heads would have offered at its write.
      unsigned left = 0;
      for (const Entry &e : buf_[k]) left += e.sel < e.sh.n;
      for (std::size_t i = 0; i < fresh[k].size() && left + i < cfg_.heads; ++i) ++st_.c1_bypass_defer;
    }
    select(t, in, sent_now);
    for (unsigned k = 0; k != kTier1; ++k)
      for (Entry &e : fresh[k]) buf_[k].push_back(e);
  } else {
    select(t, in, sent_now);
  }
  receive(t, in, out);

  if (ack_at_ && *ack_at_ == t) {
    ack_ = true;
    ack_epoch_ = kill_epoch_;
    held_ = 0;
    ack_at_.reset();
  }
  out.ack = ack_;
  out.ack_epoch = ack_epoch_;

  // The queue assertion, per warp (D11 (6)). FET fetches an instruction
  // of more slots than the share only from full credits, borrowing into a
  // negative count, and nothing more until the count covers the next one
  // (CCV_P_DECQ_WARP_MAX's doc, OA's rev 263): so a warp holds at most the
  // share or its largest held instruction's uops, whichever is more.
  for (unsigned k = 0; k != kTier1; ++k) {
    const unsigned h = heldUops(k);
    unsigned bound = cfg_.warp_max;
    for (const Entry &e : buf_[k]) bound = std::max(bound, e.sh.n);
    st_.max_warp_uops = std::max(st_.max_warp_uops, h);
    if (h > cfg_.warp_max && h <= bound) ++st_.warp_borrow;
    if (h > bound)
      fail("dec: DEC holds %u uops for warp %u, past CCV_P_DECQ_WARP_MAX = %u and its largest "
           "instruction's %u (D11 (6))", h, warp_[k], cfg_.warp_max, bound);
    // D12 (15): past the share, every uop held is a sibling of one
    // instruction (FET borrows only from full credits, so nothing of the
    // warp was queued, and fetches nothing more until returns cover it).
    if (h > cfg_.warp_max && brk != "weak-borrow") {
      unsigned owners = 0;
      for (const Entry &e : buf_[k]) owners += e.sh.n > e.sent;
      if (owners > 1)
        fail("dec: warp %u holds %u uops, past CCV_P_DECQ_WARP_MAX = %u, from %u instructions; "
             "past the share they are one instruction's (D12 (15))", warp_[k], h, cfg_.warp_max,
             owners);
    }
  }

  if (occupied || brk == "free-pointer") ptr_ = (ptr_ + 1) % kTier1;
  return out;
}

}  // namespace dec
}  // namespace ccv
