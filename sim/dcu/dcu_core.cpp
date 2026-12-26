//===-- dcu_core.cpp - the DCU's cycle-accurate model ---------------------===//
//
// See dcu_core.h for the cycle and the pipes. The DCU tab's Internals are the
// spec; the comments cite the rows that decide each rule.
//===----------------------------------------------------------------------===//
#include "dcu_core.h"
#include "../skel/wayfold.h"   // the one fold MIU and DCU share (AR 405 (3)); header only

#include <algorithm>
#include <cstdio>

namespace ccv {
namespace dcu {

namespace {
/// A waiting miss's next MSHR decision: the RTL's offer, grant and retry (DI-36).
constexpr uint64_t kRetryLag = 5;
/// DI-37 (MA, DCU tab rev 114; CCV_DCU_FILL_AGE, TI-533): K, the cycles a ready fill write waits
/// before it beats new lookups; it writes within K + 5 of ready.
constexpr uint64_t kFillHold = ccv::prov::kDcuFillAge;
/// DI-43 (MA rev 184): in the RTL's form a fill's victim snapshot waits for
/// its bank's older fills' snapshots and for the fold table's margin of
/// their writes, at most 3 cycles for each other fill the bank holds (its
/// snapshot, its write's two-cycle margin) and 2 for a write already at W.
constexpr uint64_t kSnapWait = 3 * (kCreditDepth - 1) + 2;
std::string fmt(const char *f, unsigned long long a = 0, unsigned long long b = 0,
                unsigned long long c = 0) {
  char buf[256];
  std::snprintf(buf, sizeof buf, f, a, b, c);
  return buf;
}
} // namespace

Core::Core(const Config &c, Hooks &h) : c_(c), h_(h) {
  if (c_.lat_hit == 7) pipe_ = Pipe::A;
  else if (c_.lat_hit == 8) pipe_ = Pipe::C;
  else if (c_.lat_hit == 9) pipe_ = Pipe::B;
  else h_.fail(fmt("dcu: CCV_LAT_L1_HIT %llu has no pipe (7 A, 8 C, 9 B; MA-26)", c_.lat_hit));
  if (pipe_ == Pipe::C && !c_.wp_bits)
    h_.fail("dcu: CCV_LAT_L1_HIT 8 needs way prediction (CCV_DCU_WAYPRED_BITS > 0; MA-26)");
  if (pipe_ != Pipe::C) c_.wp_bits = 0;
  if (!c_.banks || (c_.banks & (c_.banks - 1)) || c_.sets % c_.banks)
    h_.fail(fmt("dcu: %llu banks do not divide %llu sets", c_.banks, c_.sets));
  l1_.assign(size_t(c_.sets) * c_.ways, Way{});
  plru_.assign(size_t(c_.sets) * (c_.ways > 1 ? c_.ways - 1 : 0), 0);
  bfree_.assign(c_.banks, 0);
  shh_seq_.assign(c_.banks, 0);
  gl_seq_.assign(c_.banks, 0);
  shh_q_.assign(c_.banks, false);
  go_.assign(c_.banks, {});
  hold_.assign(c_.banks, {});
  pfc_.assign(c_.banks, {});
  gave_.assign(c_.banks, 0);
  bq_.resize(c_.banks);
  if (c_.pf.en) {   // MA-70
    pf_ = std::make_unique<Pf>(c_.pf, c_.banks, unsigned(kLineBytes), unsigned(ccv::kLPageShift));
    pf_out_.assign(c_.banks, 0);
  }
  oprev_.resize(c_.banks);
  osnap_.resize(c_.banks);
  book_.resize(c_.banks);
  ent_owed_.assign(c_.banks, 0);
  std_owed_.assign(c_.banks, 0);
  ent_used_.assign(c_.banks, 0);
  ent_due_.clear();
  wb_ack_due_.clear();
  seen_ent_.assign(c_.banks, 0);
  seen_std_.assign(c_.banks, 0);
  std_used_.assign(c_.banks, 0);
  for (unsigned i = 0; i != c_.banks * c_.ids; ++i) free_ids_.insert(i);
  nf_.assign(c_.banks, std::nullopt);
  pk_.assign(c_.banks, std::nullopt);
  for (unsigned b = 0; b != c_.banks; ++b) {
    nf_[b] = pickFree(b, {});
    pk_[b] = nf_[b] ? pickFree(b, {*nf_[b]}) : std::nullopt;
  }
}

// ---- the arrays -------------------------------------------------------------

Core::Way *Core::find(uint64_t pa) {
  Way *s = setOf(pa);
  for (unsigned i = 0; i != c_.ways; ++i)
    if (s[i].valid && s[i].line == pa) return &s[i];
  return nullptr;
}
const Core::Way *Core::find(uint64_t pa) const { return const_cast<Core *>(this)->find(pa); }
int Core::wayOf(uint64_t pa) const {
  const Way *w = find(pa);
  return w ? int(w - &l1_[size_t((pa / kLineBytes) % c_.sets) * c_.ways]) : -1;
}
bool Core::dirtyLine(uint64_t pa) const { const Way *w = find(pa); return w && w->dirty; }
bool Core::ownedLine(uint64_t pa) const { const Way *w = find(pa); return w && w->owned; }

/// The bank: the set index's low bits (line address [9:7] at 8 banks), or
/// under CCV_DCU_BANK_HASH the within-page XOR (MA-20, AR 372 (2)). One
/// function, so the hash changes one place.
unsigned Core::bankOf(uint64_t pa) const {
  const uint64_t m = c_.banks - 1, l = pa / kLineBytes;
  uint64_t b = l & m;
  if (c_.hash) {
    const unsigned lb = unsigned(__builtin_ctz(c_.banks));
    b ^= ((l >> lb) & m) ^ ((l >> (2 * lb)) & m);
  }
  return unsigned(b);
}

/// The way predictor's fold of pa's tag, PA[47:7+log2 sets]: the page's
/// PA[47:16] and the offset's PA[15:7+log2 sets], each in k-bit chunks
/// XORed: MIU's pa_fold and the fold table's entry, one function (TI-518,
/// AR 405 (3), MA-33 (3)).
unsigned Core::fold(uint64_t pa) const {
  return ccv::skel::wayFold(pa, c_.wp_bits, ccv::skel::wayFoldSetBits(c_.sets));
}

/// Pipe C's predictor (MA-23 (C), MA-26): among the valid ways whose fold
/// matches pa's, CCV_DCU_WAYPRED_SEL picks the lowest way (index) or the most
/// recently used (recent, true LRU); mru (MA-29) ignores the fold and picks
/// the set's most recently used valid way. Read before the hit touches LRU.
bool Core::predicted(uint64_t pa) {
  const Way *p = predictedWay(pa);
  return p && p->line == pa;
}

const Core::Way *Core::predictedWay(uint64_t pa) {
  const Way *s = setOf(pa), *pick = nullptr;
  if (c_.wp_mru) {   // MA-29's candidate: the set's most recently used valid way, by LRU state alone
    for (unsigned i = 0; i != c_.ways; ++i)
      if (s[i].valid && (!pick || s[i].used > pick->used)) pick = &s[i];
    return pick;
  }
  const unsigned f = fold(pa);
  for (unsigned i = 0; i != c_.ways; ++i)
    if (s[i].valid && fold(s[i].line) == f) {
      if (!pick || (c_.wp_recent && s[i].used > pick->used)) pick = &s[i];
      if (!c_.wp_recent) break;
    }
  return pick;
}

bool Core::foldMatch(uint64_t pa) {
  const Way *s = setOf(pa);
  const unsigned f = fold(pa);
  for (unsigned i = 0; i != c_.ways; ++i)
    if (s[i].valid && fold(s[i].line) == f) return true;
  return false;
}

void Core::merge(Line &l, const Req &r) const {
  for (unsigned k = 0; k != kLineBytes; ++k)
    if (r.mask[k]) l[k] = r.wdata[k];
}

/// A store whose byte mask covers its line needs no read (AR-19).
/// skip-read-partial takes every store for one.
bool Core::fullLine(const Req &r, const std::string &brk) {
  return brk == "skip-read-partial" || r.mask.all();
}

// Tree-PLRU over a power-of-two number of ways (MA-30). Bit 0 sends the
// victim left (lower ways), 1 right.
void Core::plruTouch(size_t set, unsigned way) {
  if (c_.ways < 2) return;
  uint8_t *b = &plru_[set * (c_.ways - 1)];
  unsigned n = 0;
  for (unsigned half = c_.ways / 2, lo = 0; half; half /= 2) {
    const bool right = way >= lo + half;
    b[n] = !right;   // point away from the way just used
    if (right) lo += half;
    n = 2 * n + 1 + right;
  }
}

unsigned Core::plruVictim(size_t set) const {
  if (c_.ways < 2) return 0;
  const uint8_t *b = &plru_[set * (c_.ways - 1)];
  unsigned n = 0, lo = 0;
  for (unsigned half = c_.ways / 2; half; half /= 2) {
    const bool right = b[n];
    if (right) lo += half;
    n = 2 * n + 1 + right;
  }
  return lo;
}

/// pa's line into its set: its own way if resident, else the lowest invalid
/// way, else the tree-PLRU victim (MA-30); if a pending write or store holds
/// that one, the lowest way none holds (slice 2 sets the held case).
/// A dirty victim is read from its bank (EvictR) and written back whole.
void Core::preload(uint64_t pa, const Line &l) {
  pa &= ~uint64_t(kLineBytes - 1);
  Way *s = setOf(pa), *w = find(pa);
  for (unsigned i = 0; i != c_.ways && !w; ++i)
    if (!s[i].valid) w = &s[i];
  if (!w) {
    h_.fail(fmt("dcu: CCV_DCU_WARM: line %llx's set has no free way", pa));
    return;
  }
  w->valid = w->fvalid = true;
  w->line = pa;
  w->data = l;
  w->owned = w->dirty = false;
}

Core::Way *Core::install(uint64_t pa, const Line &l, bool owned, bool dirty) {
  Way *w = find(pa);
  if (!w) {
    Way *s = setOf(pa);
    for (unsigned i = 0; i != c_.ways && !w; ++i)
      if (!s[i].valid) w = &s[i];
    if (!w) {
      Way *v = &s[plruVictim(size_t(s - l1_.data()) / c_.ways)];
      if (!held(v->line) && !pinned(v->line)) w = v;
      else {
        h_.hit("dcu_plru_held");
        for (unsigned i = 0; i != c_.ways && !w; ++i)
          if (!held(s[i].line) && !pinned(s[i].line)) w = &s[i];
      }
    }
    if (!w) {
      h_.fail(fmt("dcu: every way of line %llx's set is held: no victim", pa));
      w = s;
    }
    if (w->valid && w->dirty)   // only write-through's RMW installs here, and it dirties nothing
      h_.fail(fmt("dcu: write-through's install of line %llx found a dirty victim", pa));
  }
  w->valid = true;
  w->fvalid = true;
  w->fill_t = now_;
  w->flip = -1;   // a fill writes good check bits
  w->ecc_wr = false;
  w->line = pa;
  w->data = l;
  w->owned = owned;
  w->dirty = dirty;
  monTouch(*w);
  touch(*w);
  if (dirty) h_.dirty(pa, l);
  return w;
}

// ---- requests in ------------------------------------------------------------

/// A hit's ownership_granted (MA rev 458): 1 iff an exclusive request (an
/// AtomRead) is answered on a line DCU holds exclusive (owned) when its read
/// is done. CHECK: no exclusive request is answered hit 1 on a line DCU does
/// not hold exclusive; excl-answer-shared, the control, answers one from a
/// shared line, and this refuses it.
void Core::exclAnswer(const Req &r, const Way &w, Rsp &s) {
  if (r.op != Op::AtomRead) return;
  s.own = w.owned;
  if (!w.owned)
    h_.fail(fmt("dcu: an exclusive request (req_id %u) was answered hit from line %llx, which DCU does not hold "
                "exclusive (MA rev 458)",
                r.req_id, (unsigned long long)r.pa));
  else
    h_.hit("dcu_excl_hit");
}

Rsp Core::rspFor(const Req &r) const {
  Rsp s;
  s.slot = r.slot;
  s.req_id = r.req_id;
  s.tid = r.tid;
  return s;
}

/// A store, or an atomic's read, that cannot finish in L1 (not resident,
/// not owned) goes to MLC; so does any read that misses.
bool Core::needsMlc(const Req &r) const {
  const Way *w = find(r.pa);
  if (r.op == Op::Read) return !w;
  if (r.op == Op::Store && c_.brk == "write-through") return true;
  if (r.op == Op::Store && c_.brk == "dcu-st-shared") return !w;   // writes a shared line in place
  if (r.op == Op::AtomRead && c_.brk == "excl-answer-shared") return !w;   // answers it from a shared line
  return !w || !w->owned;
}

/// A store's write left: its store-data credit goes home (MA-25). Freeing an
/// entry the bank does not hold is a model bug, refused by name.
void Core::stdLeave(unsigned b) {
  if (!std_used_[b]) {
    h_.fail(fmt("dcu: bank %u frees a store-data entry it does not hold", b));
    return;
  }
  ++std_owed_[b];
  --std_used_[b];
}

bool Core::rsvDirty(const Way *w) const {
  if (!w || w->rsv < 0 || !w->dirty || c_.brk == "dcu-wb-store") return false;
  auto it = miss_.find(unsigned(w->rsv));
  return it != miss_.end() && it->second.line != w->line;
}

void Core::arrive(const Req &r0, uint64_t t) {
  Req r = r0;
  r.seq = ++seq_;   // landing order (MA rev 444)
  const unsigned b = bankOf(r.pa);
  ++ent_used_[b];
  if (r.op == Op::Store) ++std_used_[b];
  ++st_.lookups;
  // DI-201 (MA rev 536): dcu_rarb reserves a store lookup's slot from its
  // ack lane's lead, a flop, hit or not; the late and fill answers skip it
  // at the ack's launch (the ack itself, on its own slot, takes it).
  if (r.op == Op::Store && c_.ack_resv) kres_[t + dOff() + launchOff()][r.slot] = true;
  // A line with a miss in flight takes the request into its buffer's merge
  // list (MA-12), so it is answered from the fill, in order.
  for (auto &m : miss_)
    if (m.second.line == r.pa && m.second.k != MK::Evict) {
      missOrWait(r, t + 1);   // its store data stays held until the fill merges it
      return;
    }
  // A store hit to an owned line, variant (b) (MA-17, MA-24): its read and
  // its whole-line write wait in the bank's queue as deferred work, holding
  // its data and mask; MIU's ack leaves on the hit's cycle.
  if (r.op == Op::Store && !needsMlc(r) && !wb_lines_.count(r.pa) && rsvDirty(find(r.pa))) {
    // A store hitting a reserved dirty victim (slice 2, part 2) waits in its
    // bank's queue as miss-wait, its credits held, and looks up again after
    // the fill's write; dcu-wb-store, the control, lets it write.
    h_.hit("dcu_store_rsv_wait");
    h_.hit("dcu_miss_wait");
    bq_[b].push_back(Acc{Acc::MissW, t, t + 1, r.pa, r, 0, {}});
    return;
  }
  if (r.op == Op::Store && !needsMlc(r) && !wb_lines_.count(r.pa)) {
    // DI-189 (5): the RTL learns a lead's kind at D1, so a store lead never
    // keeps its own access; it waits as a loser, its read from its D2 hit's
    // arbitration on (CCV_DCU_ST_READY = 2).
    Acc a{Acc::StoreR, t, t + c_.st_ready, r.pa, r, 0, {}};
    a.req.born_p = t;
    bq_[b].push_back(a);
    stp_.emplace(r.pa, t);
    hold(r.pa);   // pinned (no eviction) until its write is done
    Rsp ack = rspFor(r);
    ack.hit = true;   // part 3: hit 1, no data: the ack that frees MIU's store
    respond(t + dOff() + launchOff(), ack);
    h_.hit("store_hit");
    h_.hit("dcu_store_deferred");
    ++st_.store_def;
    // MA rev 515 (ii): with the RTL's form (st_ready > 0) the store's lead
    // still competes at D0 as any lead does and, granted, keeps its access:
    // a bank cycle nobody uses. It answers nothing and never queues.
    if (c_.st_ready) {
      Req l = r;
      l.st_lead = true;
      ontime_[t + dOff()].push_back(l);
    }
    return;
  }
  // A store or atomic that needs MLC is known a miss from the tags (D2).
  if (r.op != Op::Read && needsMlc(r) && !wb_lines_.count(r.pa)) {
    // The lookup entry leaves at its placement; the store-data entry is
    // held until the store's write leaves, when the fill merges it (DCU
    // spec, MA-25).
    missOrWait(r, t + 1);
    return;
  }
  ontime_[t + dOff()].push_back(r);
}

// ---- the banks --------------------------------------------------------------

/// The park's own cycle (DI-153, MA rev 460-461): CE entries written at
/// their read's D7, re-reads ending at their D7, and the k + i bound.
void Core::parkTick() {
  for (auto it = ce_pend_.begin(); it != ce_pend_.end();) {
    if (it->due > now_) {
      ++it;
      continue;
    }
    auto own = late_.end();
    for (auto l = late_.begin(); l != late_.end(); ++l)
      if (l->parked && (l->lst || l->stay || (l->ce && !l->has_cfx)) && l->req_id == it->e.req_id &&
          l->pa == it->e.pa && l->tid == it->e.tid)
        own = l;
    // dcu-park-ce-merge-owed-only, DI-164 (1)(b)'s control (TI-763): a CE
    // entry merges only into a late answer still owed, as before the fix.
    if (own != late_.end() && c_.brk == "dcu-park-ce-merge-owed-only" && !(own->lst && !own->stay && !own->ce))
      own = late_.end();
    // Late and CE'd: one entry, merged even while its re-read is in flight
    // (dcu_park's keep2: lst and ce keep it past the re-read's D7). DI-164:
    // also when that re-read found the CE itself (stay, or ce once in flight
    // past D7): the read owes one corrected second answer, so its CE is
    // open once (the copy this read's hit opened goes) and the entry holds
    // the lookup's credit until its re-read. coremark128 at
    // CCV_DCU_ECC_INJECT=7 found both (a second entry answered twice;
    // ce_open_ leaked a copy a read).
    if (own != late_.end() && (own->lst && !own->stay && !own->ce)) {
      own->ce = true;
      own->has_cfx = true;
      own->cfx = it->e.cfx;
      own->ce_ue_done = it->e.ce_ue_done;
      h_.hit("dcu_park_ce_merge");
    } else if (own != late_.end()) {
      own->ce = true;
      own->has_cfx = true;
      own->cfx = it->e.cfx;
      own->ce_ue_done = it->e.ce_ue_done;
      auto co = ce_open_.find(own->pa);
      if (co != ce_open_.end()) ce_open_.erase(co);
      h_.hit("dcu_park_ce_merge_reread");
    } else {
      late_.push_back(it->e);
      h_.hit("dcu_park_ce_entry");
    }
    it = ce_pend_.erase(it);
  }
  for (auto it = late_.begin(); it != late_.end();) {
    if (!it->parked || !it->fly || it->fly > now_) {
      ++it;
      continue;
    }
    if (it->stay || (it->ce && it->lst)) {   // keeps the ce bit, owes the corrected second answer
      // MA's ruling on DI-164 (3): an entry that stays is a new late answer
      // from this cycle (its re-read's D7). Its age and old bit restart
      // here, as dcu_park's do, and RSP_STAGE_BOUND holds it unchanged.
      it->rd = now_;
      it->fly = 0;
      it->stay = false;
      it->lst = false;
      it->ce = true;
      ++it;
    } else {
      it = late_.erase(it);
    }
  }
  // The park's bound (DI-153, MA rev 460-461): at most k + i entries a
  // bank, CE entries and re-reads in flight counted.
  if (c_.park_bank) {
    std::vector<unsigned> n(c_.banks, 0);
    for (const Rsp &x : late_)
      if (x.parked && x.bank >= 0) ++n[unsigned(x.bank)];
    for (unsigned b = 0; b != c_.banks; ++b) {
      h_.peak("dcu_park_bank_max", n[b]);
      if (n[b] > c_.park_bank + c_.park_inflight)
        h_.fail(fmt("dcu: bank %llu holds %llu park entries, past k + i = %llu", b, n[b],
                    c_.park_bank + c_.park_inflight));
    }
  }
}

/// A parked answer's re-read (MA rev 408): the bank's oldest parked answer
/// takes the bank after a booked write and a held fill, ahead of every
/// other access, when a slot is free at the read's launch (no promise
/// there, credit to reserve, no contracted answer known there or waiting
/// on it, no lookup due now on it); the answer is then promised on that slot, like a noticed refill.
bool Core::parkReread(unsigned b) {
  if (!ports_) return false;
  const Ports &p = *ports_;
  auto best = late_.end();
  for (auto it = late_.begin(); it != late_.end(); ++it)
    if (it->parked && !it->fly && unsigned(it->bank) == b && !ceWaits(*it) &&
        (best == late_.end() || it->born < best->born))
      best = it;
  if (best == late_.end()) return false;
  const uint64_t at = now_ + launchOff();
  // MA rev 421 (a), narrowed by MA rev 467 (1) (DI-159): fill answers go
  // ahead of the parked answers' re-reads, so a fill answer waits at most
  // rsFillBound() (its fill buffer's credit, DI-123): a re-read takes a
  // free slot at `at` only while the free slots there outnumber the fill
  // answers owed there, those waiting and those timed by then; each holds
  // only its own slot (MA on DI-166: holding every go while any fill is
  // timed starved the park through coremark128's fill bursts).
  // dcu-reread-before-fill, the control, keeps no order.
  unsigned nfill = 0;
  if (c_.brk != "dcu-reread-before-fill") {
    for (const Rsp &x : late_) nfill += x.fid >= 0 && !x.parked;
    for (auto r = timed_.begin(); r != timed_.end() && r->first <= at; ++r)
      nfill += r->second.fid >= 0;
    if (fill_at_ != ~0ull && now_ < fill_at_ + c_.fill_hold) nfill = kSlots;   // a fill's F holds every go: no count yet (MA on DI-169 (a))
  }
  // The go takes the first free slot whose credits exceed its promises
  // (MA rev 467 (2), DI-159: dcu_rarb's k-th wanting bank to the k-th such
  // slot, from its spare-credit flops); a late answer and a fill answer keep
  // the credit after the choice (DI-148, MA rev 456).
  int s = -1;
  unsigned nfree = 0;
  bool short_cr = false;
  for (unsigned k = 0; k != kSlots; ++k) {
    // Why each slot is not free (dcu_park_noslot_*), the first reason found.
    const char *why = nullptr;
    if (promise_at_.count({at, k})) why = "dcu_park_noslot_promise";
    if (!why)
      for (auto r = timed_.lower_bound(at); r != timed_.end() && r->first == at && !why; ++r)
        if (r->second.bank < 0 && r->second.fid < 0 && r->second.slot == k) why = "dcu_park_noslot_timed";
    if (!why)
      for (const Rsp &x : late_)
        if (x.bank < 0 && x.fid < 0 && x.slot == k) why = "dcu_park_noslot_late";
    if (!why)
      for (const Req &x : due_now_)   // lookups due now answer at `at` on their slot
        if (x.slot == k) why = "dcu_park_noslot_due";
    if (why) {
      if (s < 0) h_.hit(why);
      continue;
    }
    ++nfree;
    if (s >= 0) continue;
    if (p.rsp_credits[k] > resv_[k]) s = int(k);
    else short_cr = true;
  }
  if (nfree && nfree <= nfill) {
    h_.hit("dcu_park_noslot_fill");
    h_.hit("dcu_park_reread_noslot");
    return false;
  }
  if (nfill) h_.hit("dcu_park_reread_beside_fill");
  if (s < 0) {
    if (short_cr) {
      h_.hit("dcu_park_noslot_credit");
      h_.hit("dcu_rsp_credit_short");
    }
    h_.hit("dcu_park_reread_noslot");
    return false;
  }
  claim(b);
  const Rsp x = *best;
  Way &w = l1_[size_t(x.way)];
  if (x.ce && !x.lst) {
    // CHECK (MA rev 443 (3b)): a CE's re-read reads the tag its first read
    // hit (ce-reread-unpinned, the control, lets the way go).
    if (!w.valid || w.line != x.pa)
      h_.fail(fmt("dcu: a CE's re-read of line %llx did not find the way its first read hit", x.pa));
  } else if (!w.valid || w.line != x.pa || w.data != x.line)
    h_.fail(fmt("dcu: a parked answer's line %llx changed before its re-read (MA rev 408: pinned until then)", x.pa));
  Rsp r = x;
  r.line = w.data;
  r.parked = false;
  r.lst = r.ce = r.stay = r.has_cfx = false;
  r.fly = 0;
  r.bank = -1;
  r.slot = unsigned(s);
  // The entry stays valid, in flight, until the re-read's D7 (DI-155 (3),
  // MA rev 461): the cap counts it and its line stays pinned. Then it
  // retires, or stays: a late answer's that was CE'd sends its first answer
  // (the CE's) and stays for the corrected second; a re-read that finds a
  // CE on an entry without the ce bit sends that first answer and stays.
  // park-reread-ce-retires, the control, retires it then, and MIU's CE
  // second CHECK must fire.
  best->fly = now_ + 8;
  best->ent = -1;   // a late answer's credit leaves with its first answer
  if (x.ce && !x.lst && c_.ce_second_ue && !x.ce_ue_done) {
    // CCV_DCU_CE_SECOND_UE (MI-219): the re-read finds a double-bit error,
    // a transient one, as the stub's: its answer carries a UE syndrome in
    // word 0, and the entry stays, its line pinned and its lookup's credit
    // held, for one more re-read, the corrected answer MIU waits for after
    // any UE answer (MA rev 447 (a)).
    r.flip = 0;
    r.flip2 = 1;
    best->ce_ue_done = true;
    best->stay = true;
    h_.hit("dcu_ce_second_ue");
  } else if (x.ce && !x.lst) {   // the corrected second answer, through bstm's corrector
    r.flip = -1;
    h_.hit("dcu_ce_second");
    auto co = ce_open_.find(x.pa);
    if (co != ce_open_.end()) ce_open_.erase(co);
    if (x.has_cfx) {
      // Its lookup's entry credit: back at the re-read's read, or at its
      // launch under late_credit (MA rev 441 (2)).
      if (c_.late_credit && !x.cfx.ent_gone) r.ent = int(b);
      else entLeave(b, x.cfx, now_ + 1);
    }
    best->stay = false;
  } else if (x.ce) {      // late and CE'd: the first answer, with its CE
    h_.hit("dcu_park_ce_first");
    best->stay = true;
  } else {                // a late answer: read again, and checked again
    Req q;
    q.pa = x.pa;
    r.flip = eccOnHit(w, q);
    best->stay = r.flip >= 0 && c_.ce_second && c_.brk != "park-reread-ce-retires";
    if (r.flip >= 0) {
      h_.hit("dcu_park_reread_ce");
      if (best->stay) ce_open_.insert(x.pa);
    }
  }
  // DI-164: a late answer whose read was CE'd and whose CE entry did not
  // merge (written while the answer was not yet parked, ceWaits()) re-reads
  // here; when dcu_fix has rewritten the line since, it reads clean, and
  // that clean first answer is the read's only one: MIU completes on it.
  // Its CE entry retires with it, its lookup entry's credit back at this
  // read (coremark128 at CCV_DCU_ECC_INJECT=7: kept, MIU found a second
  // answer for a req_id it had completed).
  // dcu-park-ce-unmerged-kept, DI-164 (1)(a)'s control (TI-763): the CE
  // entry stays and sends its second answer after the clean one.
  const bool ce_drop = !x.ce && x.lst && r.flip < 0 && c_.brk != "dcu-park-ce-unmerged-kept";
  h_.hit("dcu_park_reread");
  h_.peak("dcu_park_wait_max", at - x.born);
  rsCheck(at - x.rd, false);
  if (at - x.born >= c_.park_w) h_.hit("dcu_rsp_late_ge_w");
  promised_.emplace(at, r);
  promise_at_.insert({at, unsigned(s)});
  if (ce_drop) {
    for (auto l = late_.begin(); l != late_.end();) {
      if (l->ce && !l->lst && l->has_cfx && !l->fly && l->tid == x.tid && l->req_id == x.req_id && l->pa == x.pa) {
        h_.hit("dcu_park_ce_unmerged_drop");
        ce_drop_pa_ = l->pa;
        // ce-drop-keeps-pin, the control (MA on DI-182): the dropped
        // entry's open copy stays, its line pinned past its retire.
        auto co = ce_open_.find(l->pa);
        if (co != ce_open_.end() && c_.brk != "ce-drop-keeps-pin") ce_open_.erase(co);
        if (!l->cfx.ent_gone) entLeave(unsigned(l->bank), l->cfx, now_ + 1);
        l = late_.erase(l);
      } else {
        ++l;
      }
    }
    for (auto pe = ce_pend_.begin(); pe != ce_pend_.end();) {
      if (pe->e.tid == x.tid && pe->e.req_id == x.req_id && pe->e.pa == x.pa) {
        h_.hit("dcu_park_ce_unmerged_drop");
        ce_drop_pa_ = pe->e.pa;
        auto co = ce_open_.find(pe->e.pa);
        if (co != ce_open_.end() && c_.brk != "ce-drop-keeps-pin") ce_open_.erase(co);
        if (!pe->e.cfx.ent_gone) entLeave(unsigned(pe->e.bank), pe->e.cfx, now_ + 1);
        pe = ce_pend_.erase(pe);
      } else {
        ++pe;
      }
    }
  }
  ++resv_[unsigned(s)];
  return true;
}

/// The response stage's bounds (MA rev 416-423, AR 500-501; params since
/// TI-718), read (or launch-ready) to launch, term by term: the age the
/// level rises at (W_f 4 for a fill answer, W 8 for a parked or bank one) +
/// lambda (CCV_LAT_SLOT_GUAR, 2: DCU flop and MIU's boundary flop) + the
/// slots' horizon 8 (max(L_c, L_f): MIU's contracts and DCU's promised
/// refills hold their slots that long, MI-135, DI-122) + 1 + the drain on
/// the kSlots slots of the answers ranked ahead: a fill answer drains
/// behind the other fill answers, ceil(CCV_CREDIT_DEPTH x
/// CCV_DCU_FILL_MERGE_MAX / CCV_DCACHE_LOOKUPS) = ceil(16/4) = 4, so
/// 4+2+8+1+4 = 19; a parked one behind those and the park, ceil((16 +
/// CCV_DCU_PARK) / 4) = 12, so 8+2+8+1+12 = 31 = CCV_DCU_RSP_STAGE_BOUND.
/// A fill answer is launch-ready at most F + CCV_LAT_FILL_NOTICE - 1 +
/// (CCV_DCU_FILL_MERGE_MAX + 1) = F + 8, so it launches by F + 27 =
/// CCV_DCU_FILL_ANSWER_BOUND, within its credit's CCV_P_TIMEOUT_N.
static unsigned ceilDiv(unsigned a, unsigned b) { return (a + b - 1) / b; }
unsigned Core::rsFillBound() const {
  return c_.park_w_fill + c_.lat_guar + c_.slot_horizon + 1 + ceilDiv(c_.fills * c_.merge, kSlots);
}
/// MA rev 467-469 (DI-161/162) add two terms: (gap + 2), a re-read the
/// fill-first rule holds while the free slots do not outnumber the fill
/// answers owed, and (FILL_AGE + gap + 1), one held fill's answer ahead of
/// it: 35 + 17 = 52. MIU's 2-cycle reaction to the level (MI-163) is
/// lat_guar, already a term.
/// MA rev 476 (DI-169 (a) with (c)) prices the drain at a fill buffer's
/// least turnaround, turn = CCV_LAT_FILL_NOTICE + 1 + CCV_RT_ABUT +
/// CCV_CREDIT_TURNAROUND = 9, at the worst alignment: per turnaround the
/// park gets at least LOOKUPS x (turn - CD x h) - CD x MM slots, so the
/// drain is ceil((CD x MM + PARK + LOOKUPS x CD x h) x turn / that), h the
/// cycles a fill holds every go (fill_hold, CCV_DCU_FILL_HOLD): 180, and
/// 8 + 2 + 8 + 1 + 180 + 7 + 10 = 216. The rate must be positive (h = 2 is not).
unsigned Core::rsBound() const {
  const unsigned turn = c_.lat_notice + 1 + ccv::kRtAbut + ccv::kCreditTurnaround;
  const unsigned held = c_.fills * c_.fill_hold;
  const unsigned rate = kSlots * (turn > held ? turn - held : 0);
  const unsigned rate_net = rate > c_.fills * c_.merge ? rate - c_.fills * c_.merge : 0;
  if (!rate_net) return ~0u >> 1;   // no bound (h too large): the CHECK can never pass as a bound
  const unsigned drain = ceilDiv((c_.fills * c_.merge + c_.banks * (c_.park_bank + c_.park_inflight) + kSlots * held) * turn, rate_net);
  return c_.park_w + c_.lat_guar + c_.slot_horizon + 1 + drain + (c_.gap + 2) + unsigned(kFillHold + c_.gap + 1);
}
/// CCV_DCU_STORE_READ_BOUND (MA-60, MA rev 454, 468 (b)): a store's read
/// waits as a load's does (lqBound's terms without its capped episode), plus
/// one old park entry's hold of the bank's new store reads (MA rev 467 (3)),
/// at most its response stage less PARK_W: 232.
unsigned Core::srBound() const {
  return c_.age + 2 * ((c_.ce_second ? 3 : 2) * (c_.qdepth - 1) + 2 + 1 + 2 * c_.ids + c_.park_bank + c_.park_inflight) +
         (rsBound() - c_.park_w);
}

/// CCV_DCU_LOAD_QUEUE_BOUND (MA rev 417; MA-60's form, the store-read bound
/// plus the park's terms): BANK_AGE, then one access every other cycle for
/// each of 2 x (QDEPTH - 1) (a waiter ahead and its re-read or booked write),
/// 2 + 1 (MA-60), 2 x MSHR_PER_BANK (held fills and their victims' reads) and
/// park_bank (the parked answers' re-reads), and one cap stall, ended by a
/// parked answer's re-read within the response stage's bound. With a CE's
/// second answer (CCV_DCU_CE_SECOND), each waiter ahead may also take a
/// CE re-read: thrice, 215 (MA rev 443 (2)).
unsigned Core::lqBound() const {
  if (c_.lq_bound) return c_.lq_bound;
  return c_.age + 2 * ((c_.ce_second ? 3 : 2) * (c_.qdepth - 1) + 2 + 1 + 2 * c_.ids + c_.park_bank + c_.park_inflight) + (c_.park_bank ? rsBound() : 0);
}

void Core::rsCheck(uint64_t age, bool fill) {
  h_.peak(fill ? "dcu_rsp_stage_fill_max" : "dcu_rsp_stage_max", age);
  const unsigned bound = fill ? rsFillBound() : rsBound();
  if (c_.rs_check && age > bound)
    h_.fail(fmt(fill ? "dcu: a fill answer waited %llu cycles from launch-ready, past its bound %llu"
                     : "dcu: a late answer spent %llu cycles from its read, past the response stage's bound %llu",
                age, bound));
}

bool Core::parkCapped(unsigned b) const {
  if (!c_.park_bank) return false;
  unsigned n = 0;
  for (const Rsp &x : late_) n += (x.parked || c_.park_resv) && x.bank >= 0 && unsigned(x.bank) == b;
  if (c_.park_resv)   // a read in flight may park: its entry is reserved at issue
    for (const auto &x : timed_) n += x.second.bank >= 0 && unsigned(x.second.bank) == b && x.second.way >= 0;
  return n >= c_.park_bank;
}

bool Core::victimHit(const Rsp &x) const {
  if (x.way < 0 || c_.brk == "victim-hit-parks") return false;
  const Way &v = l1_[size_t(x.way)];
  if (!v.valid || v.line != x.pa) return true;   // written (or invalidated) since its read
  auto it = v.rsv >= 0 ? miss_.find(unsigned(v.rsv)) : miss_.end();
  return it != miss_.end() && it->second.line != x.pa;   // a fill's victim; an upgrade keeps its line
}

/// The relook (DI-158, MA rev 465 (b)): the lookup again, its tags read
/// anew (a re-read, so no fold compare), in its bank's queue from the next
/// cycle. Its entry credit, if the answer held it, goes with it; its load
/// queue bound counts from now.
void Core::npRelook(const Rsp &x, bool holds) {
  Req q = x.rq;
  q.reread = true;
  q.np_relook = true;
  q.ent_gone = !holds;
  q.qd = now_;
  const unsigned b = bankOf(x.pa);
  bq_[b].push_back(Acc{Acc::Look, x.born - dOff(), now_ + 1, x.pa, q, 0, {}});
}

bool Core::pinned(uint64_t line) const {
  // A CE's re-read pending (MA rev 443 (3b)): its way is not a victim and
  // no probe of it completes until the re-read; ce-reread-unpinned, the
  // control, lets them.
  if (ceOpen(line) && c_.brk != "ce-reread-unpinned") return true;
  return parkPinned(line);
}

bool Core::parkPinned(uint64_t line) const {
  if (c_.brk == "dcu-no-pin") return false;
  // A pure CE entry (ce without a lost answer) pins by ceOpen() alone, in
  // pinned() and olderLook(), so ce-reread-unpinned and ce-reread-unordered,
  // the controls, still let its way and its order go.
  for (const Rsp &x : late_)
    if (x.parked && x.pa == line && !(x.ce && !x.lst)) return true;
  return false;
}

/// self: a store hit's own lead (st_lead), whose own hold is not ahead of it.
bool Core::heldFor(unsigned b, uint64_t line, uint64_t seq, bool self) const {
  auto it = held_.find(line);
  unsigned h = it == held_.end() ? 0 : it->second;
  if (self && h) --h;
  if (c_.brk == "dcu-order-by-d") return h != 0;
  unsigned young = 0;
  for (const Acc &x : bq_[b]) young += x.k == Acc::StoreR && x.line == line && x.req.seq > seq;
  return h > young;
}

bool Core::olderPending(uint64_t line, uint64_t seq) const {
  for (const auto &d : ontime_)
    for (const Req &q : d.second)
      if (q.pa == line && q.op != Op::Store && q.seq < seq) return true;
  for (const Req &q : due_now_)
    if (q.pa == line && q.op != Op::Store && q.seq < seq) return true;
  return false;
}

bool Core::setFalse(unsigned b, uint64_t line, bool store, uint64_t seq) const {
  const uint64_t set = setIdx(line);
  auto other = [&](uint64_t l) { return l != line && setIdx(l) == set; };
  for (const auto &h : held_)   // a store's write outstanding: the RTL holds a lead behind it by the set too
    if (h.second && other(h.first) && bankOf(h.first) == b) return true;
  for (const Acc &x : bq_[b])
    if (x.req.seq < seq && other(x.line) && (x.k == Acc::Look || x.k == Acc::StoreR) && (store || storeLike(x)))
      return true;
  for (const auto &d : ontime_)
    for (const Req &q : d.second)
      if (q.seq < seq && bankOf(q.pa) == b && other(q.pa) && (store || q.op == Op::Store)) return true;
  for (const Req &q : due_now_)
    if (q.seq < seq && bankOf(q.pa) == b && other(q.pa) && (store || q.op == Op::Store)) return true;
  return false;
}

/// dcu_bord's mask a cycle old (CCV_DCU_ORDER_STALE): an older lookup or
/// store read of the line in the queue as the previous cycle began.
bool Core::staleLook(unsigned b, uint64_t line, bool store, uint64_t seq) const {
  for (const Acc &x : oprev_[b])
    if (x.line == line && (x.k == Acc::Look || x.k == Acc::StoreR) && (store || storeLike(x)) &&
        (seq == ~0ull || x.req.seq < seq))
      return true;
  return false;
}

/// The entry was in the queue as the previous cycle began (dcu_bord's mask
/// covers it).
bool Core::inPrev(unsigned b, const Acc &a) const {
  for (const Acc &x : oprev_[b])
    if (x.k == a.k && x.req.seq == a.req.seq && x.line == a.line) return true;
  return false;
}

bool Core::olderLook(unsigned b, size_t upto, uint64_t line, bool store, uint64_t seq) const {
  stale_hit_ = false;
  if (c_.brk == "dcu-st-noorder") return false;

  // MA rev 444: by landing. dcu-order-by-d, the control, keeps the
  // positional order, where a lookup is placed at its D.
  const bool landing = seq != ~0ull && c_.brk != "dcu-order-by-d";
  if (store && parkPinned(line)) return true;   // a parked answer's line: the store waits for its re-read
  // A CE's re-read counts as its load's read in the same-line order (MA rev
  // 443 (3a)): a store waits for it; ce-reread-unordered, the control,
  // lets it pass, and the store CHECK refuses.
  if (store && ceOpen(line) && c_.brk != "ce-reread-unordered") return true;
  // A recovered UE's load, likewise, until its second answer (MA rev 447);
  // ue-refetch-unordered, the control, lets a younger store pass.
  if (store && ueOlder(line, seq) && c_.brk != "ue-refetch-unordered") return true;
  const size_t end = landing ? bq_[b].size() : std::min(upto, bq_[b].size());
  for (size_t j = 0; j != end; ++j) {
    const Acc &x = bq_[b][j];
    if (landing && (j == upto || x.req.seq >= seq)) continue;   // itself, or younger by landing
    if (store && x.req.ce_fix && c_.brk == "ce-reread-unordered") continue;   // the control: the re-read leaves the order
    if (x.line == line && (x.k == Acc::Look || x.k == Acc::StoreR) && (store || storeLike(x)))
      return true;
    // A store waiting on its line's reserved dirty victim (rsvDirty) is
    // accepted and its line still present: a later request of the line
    // waits behind it, as behind a queued store read (DI-76, MA-38 (1)).
    // dcu-st-rsv-noorder, the control, lets it pass.
    if (x.line == line && x.k == Acc::MissW && x.req.op == Op::Store && c_.brk != "dcu-st-rsv-noorder" &&
        rsvDirty(find(line)))
      return true;
  }
  if (c_.order_stale && staleLook(b, line, store, landing ? seq : ~0ull)) {
    stale_hit_ = true;
    return true;
  }
  return false;
}

/// A store hit's read may go when its write can be booked `gap` on: at most
/// two a bank between read and write, and no booked write in the access's
/// two cycles (part 3: reads at R and R+2, writes at R+5 and R+7).
bool Core::bookable(unsigned b) const {
  if (book_[b].size() >= 2) return false;
  const uint64_t w = now_ + c_.gap;
  for (const auto &x : book_[b])
    if (x.first + 1 >= w && x.first <= w + 1) return false;
  return true;
}

/// A waiter may go: ready; a lookup or store read only with no older one of
/// its line ahead, no write of its line outstanding (a later lookup waits
/// for a store's or a fill's write; DCU tab, hit pipeline) and its line not
/// being written back; a fill's write only after the victim reads queued
/// ahead of it in its bank (a victim leaves before its way is overwritten).
bool Core::eligible(unsigned b, size_t i) const {
  const Acc &a = bq_[b][i];
  if (a.ready > now_) return false;
  switch (a.k) {
  case Acc::Look:
  case Acc::StoreR: {
    if (parkCapped(b)) return false;   // MA rev 413: k of its answers parked, the bank issues no read
    // CCV_DCU_ORDER_STALE: an entry queued since the previous cycle began is
    // not in dcu_bord's mask yet: blocked by default.
    // CCV_DCU_ORDER_FIFO (pricing): dcu_bctl's hit FIFO goes from its head
    // only, so an older lookup or store read of any line, not yet gone,
    // holds this one (re-reads and CE re-reads take their own paths).
    if (c_.order_fifo && !a.req.reread && !a.req.ce_fix)
      for (size_t j = 0; j != i; ++j) {
        const Acc &x = bq_[b][j];
        if ((x.k == Acc::Look || x.k == Acc::StoreR) && !x.req.reread && !x.req.ce_fix) {
          h_.hit(x.k == Acc::StoreR ? "dcu_fifo_hol_store" : "dcu_fifo_hol_look");
          return false;
        }
      }
    if (c_.order_stale && !inPrev(b, a)) {
      h_.hit("dcu_order_stale_new");
      return false;
    }
    if (olderLook(b, i, a.line, storeLike(a), a.req.seq)) {
      if (stale_hit_) h_.hit("dcu_order_stale_block");
      return false;
    }
    if (inWb(a.line)) return false;
    // MA rev 444: a store read waits for an older lookup of its line that
    // has landed and not reached its D (dcu-order-by-d, the control, lets it go).
    if (a.k == Acc::StoreR && c_.brk != "dcu-order-by-d" && olderPending(a.line, a.req.seq)) return false;
    if (a.k == Acc::StoreR && !bookable(b)) return false;
    // MA rev 467 (3) (DI-159): while the bank's park holds an old entry (one
    // that raises the level), the bank grants no new store read until that
    // entry's go, so no write is booked across its re-read; those booked
    // drain within the gap + 2. park-old-stores, the control, grants them.
    // DI-249 (b) (CCV_DCU_PARK_WANT=1): held while the park wants a go, so
    // no write is booked after want rises.
    if (a.k == Acc::StoreR && (c_.park_want == 1 ? parkWant(b) : parkOld(b)) && c_.brk != "park-old-stores") return false;
    // MA rev 575: held at its grant while an older lookup of its line is
    // between its read and its park decision.
    if (a.k == Acc::StoreR && c_.store_hold &&
        (c_.store_hold == 3 ? shh_seq_[b] != a.req.seq || shh_q_[b] : storeHold(b, a.line, a.req.seq))) {
      h_.hit("dcu_store_hold");
      if (c_.brk != "dcu-store-nohold") return false;
    }
    // MA rev 581 (a): dcu_bctl's gl_q, the cycle after ga loads: the pin
    // check reads the old set's spin, so the store read waits.
    if (a.k == Acc::StoreR && c_.store_gl && (shh_seq_[b] != a.req.seq || gl_seq_[b] != a.req.seq)) {
      h_.hit("dcu_store_gl");
      return false;
    }
    // CCV_DCU_ST_CONFLICT (AR 484 (4)): a store hit loses its bank for k
    // cycles, as to a conflict, so the done hold's control has a late ue.
    if (a.k == Acc::StoreR && c_.st_conflict && now_ < a.born + c_.st_conflict) return false;
    if (c_.brk == "dcu-st-noorder") return true;
    // A store read holds its own line from arrival: only another's write
    // blocks it, which its hold count shows as more than the store reads
    // queued for the line.
    unsigned reads = 0;
    for (const Acc &x : bq_[b]) reads += x.k == Acc::StoreR && x.line == a.line;
    auto it = held_.find(a.line);
    const unsigned h = it == held_.end() ? 0 : it->second;
    return h <= reads;
  }
  case Acc::FillW:
    // (the RTL's form: its way is known a cycle after its snapshot, the
    // write a cycle on, however late the snapshot; DI-43)
    if (c_.victim_at >= 2 && a.fb != ~0u && now_ < a.born + 2) return false;
    if (c_.vdirty_lag && a.vval && now_ < a.born + 2 + c_.vdirty_lag) {
      h_.hit("dcu_vdirty_lag_wait");
      return false;
    }
    // No pin on its victim holds it (DI-158, MA rev 465 (b), which drops
    // MA rev 408's hold): the pick skipped pinned ways, and no answer on a
    // reserved victim parks after it (victimHit()); fillWrite() CHECKs it.
    // An upgrade's fill rewrites the parked line itself, whose way it did
    // not pick: that hold stays (part 3, not yet in the RTL).
    if (a.fb != ~0u && pinned(a.line)) return false;
    if (c_.brk == "dcu-wb-early") return true;
    for (size_t j = 0; j != i; ++j)
      if (bq_[b][j].k == Acc::EvictR && bq_[b][j].fb == a.fb) return false;
    return true;
  case Acc::EvictR:
    if (c_.vdirty_lag && now_ < a.born + 2 + c_.vdirty_lag) return false;
    return wb_used_ < c_.wb;   // DI-21: waits for a writeback buffer
  case Acc::StoreW:
  case Acc::EccR:
  case Acc::EccW:
    return true;
  case Acc::MissW:
    return false;   // no bank access: retryWaits() takes it
  case Acc::Prb: {
    // Behind every older store to its line, queued or between read and
    // write (part 3's order; dcu-prb-nostore, the control, passes them); a
    // dirty line's read needs a writeback buffer (DI-21).
    if (c_.brk != "dcu-prb-nostore" && (held(a.line) || olderLook(b, i, a.line, false))) return false;
    if (pinned(a.line)) return false;   // a parked answer's line waits for its re-read (MA rev 408)
    const Way *w = find(a.line);
    return !(w && w->dirty) || wb_used_ < c_.wb;
  }
  }
  return true;
}

/// A bank access starts now: the single-ported half-rate bank must be free
/// (it takes one access every other cycle; AR 364). Never-happens: two
/// accesses in one bank's busy cycles (the control bank-both-granted).
void Core::claim(unsigned b) {
  if (bfree_[b] > now_)
    h_.fail(fmt("dcu: bank %llu accessed at cycle %llu, busy until %llu", b, now_, bfree_[b]));
  bfree_[b] = now_ + 2;
}

void Core::unhold(uint64_t line) {
  auto it = held_.find(line);
  if (it == held_.end() || !it->second) {
    h_.fail(fmt("dcu: line %llx released a write it did not hold", line));
    return;
  }
  if (!--it->second) held_.erase(it);
}

void Core::serveLook(const Req &r, uint64_t born) {
  const unsigned b = bankOf(r.pa);
  const unsigned late = unsigned(now_ - born - dOff());   // cycles past its D
  // Its entry credit (DI-36): a waiter's goes back at its access, a granted
  // lookup's at its D2 hit, a miss's at its placement (missOrWait).
  const uint64_t hit_ret = late ? now_ : now_ + 1;
  if (late) {
    ++st_.waited;
    h_.peak("dcu_wait_max", late);
    // CHECK (MA rev 417): a bank waiter reads within the load-queue bound;
    // bank-age-ignored, the control, starves one past it.
    const uint64_t q = r.qd ? now_ - r.qd : late;   // a relooked miss waiter's from its relook
    h_.peak("dcu_load_queue_max", q);
    if (q > lqBound())
      h_.fail(fmt("dcu: a lookup waited %llu cycles in bank %llu's queue, past CCV_DCU_LOAD_QUEUE_BOUND %llu",
                  q, b, lqBound()));
  }
  Way *w = stale_way_ ? stale_way_ : find(r.pa);
  stale_way_ = nullptr;
  if (r.ce_fix) {
    // CHECK (MA rev 443 (3b)): the re-read reads the tag its first read
    // hit (ce-reread-unpinned, the control, lets the way go).
    auto it = ce_open_.find(r.pa);
    if (it != ce_open_.end()) ce_open_.erase(it);
    // A relook (DI-158) looks the line up anew: once the fill has written,
    // it misses, and the fill's answer is the corrected second one.
    if (!r.np_relook && (!w || int(w - l1_.data()) != r.ce_way))
      h_.fail(fmt("dcu: a CE's re-read of line %llx did not find the way its first read hit", r.pa));
  }
  if (r.op == Op::Store && rsvDirty(w)) {   // back in its queue, its credit out
    h_.hit("dcu_store_rsv_wait");
    h_.hit("dcu_miss_wait");
    bq_[b].push_back(Acc{Acc::MissW, born, now_ + 1, r.pa, r, 0, {}});
    return;
  }
  if (r.op == Op::Store) {
    // A store that waited as a lookup (its line was being written back, or
    // it lost its bank): an owned hit merges now; else it misses, and its
    // store-data entry stays held until the fill merges it.
    if (w && w->owned && c_.brk != "write-through") {
      stdLeave(b);
      entLeave(b, r, hit_ret);
      // CHECK (slice 2, part 2): no store writes a reserved victim whose read
      // has gone to the writeback buffer (dcu-wb-store, the control).
      if (w->rsv >= 0 && miss_.count(unsigned(w->rsv)) && miss_.at(unsigned(w->rsv)).vread &&
          miss_.at(unsigned(w->rsv)).line != w->line)
        h_.fail(fmt("dcu: a store wrote line %llx after its victim read", w->line));
      w->flip = -1;   // the RMW's read corrects, its write is good (MA-28 (c))
      w->ecc_wr = false;
      merge(w->data, r);
      monTouch(*w, true);
      w->dirty = true;
      touch(*w);
      h_.dirty(r.pa, w->data);
      Rsp ack = rspFor(r);
      ack.hit = true;
      respond(now_ + launchOff(), ack);
      h_.hit("store_hit");
      return;
    }
    missOrWait(r, now_ - dOff() + 1, late || r.reread);
    return;
  }
  const bool hit = w && (r.op == Op::Read || w->owned || (r.op == Op::AtomRead && c_.brk == "excl-answer-shared"));
  if (r.arm) monArm(r, hit ? w : nullptr);
  // Pipe C's fold compare (slice 1, MA-30): a lookup whose fold matches no
  // valid way of its set is a miss that reads nothing (dcu_bctl clears the
  // SRAM ce at D1, so the bank's next cycle is free); a fold match on a
  // miss reads the predicted way's word and discards it. A tag hit always
  // has a fold match (the CHECK).
  const bool fm = c_.wp_bits && !r.reread && !c_.wp_mru && foldMatch(r.pa);
  // DI-42 (MA's DCU tab rev 121): a granted lookup whose fold row was read
  // (D0 = H+2, a cycle before P) in a fill's fold write cycle or the next
  // discards its compare; on a hit it takes the mispredict's re-read.
  const bool mg = c_.wp_bits && !r.reread && !late && inMargin(r.pa, born - 1);
  // CHECK (part 4): a way's fold valid bit tracks its tag's valid bit, so
  // after an invalidate no fold match names it (dcu-prb-stale, the control).
  if (c_.wp_bits) {
    const Way *set = setOf(r.pa);
    for (unsigned k = 0; k != c_.ways; ++k)
      if (set[k].fvalid && !set[k].valid)
        h_.fail(fmt("dcu: way %llu of line %llx's set has its fold valid bit set, invalid", k, r.pa));
  }
  if (c_.wp_bits && !r.reread && !c_.wp_mru) {
    if (hit && !fm && !mg) h_.fail(fmt("dcu: a tag hit on line %llx without a fold match", r.pa));
    if (!hit && fm) {
      h_.hit("dcu_wp_fold_miss");
      h_.hit("dcu_wp_reaccess_cycles", 2);
    } else if (!hit) {
      h_.hit("dcu_wp_nomatch_miss");
      if (bfree_[b] == now_ + 2 && c_.brk != "wp-nomatch-reads") bfree_[b] = now_ + 1;
    }
  }
  if (!hit) {
    missOrWait(r, now_ - dOff() + 1, late || r.reread);
    return;
  }
  // CHECK (part 3): no load reads a line an older store to it has not yet
  // written (dcu-st-noorder, the control).
  for (auto it = stp_.lower_bound(r.pa); it != stp_.end() && it->first == r.pa; ++it)
    if (it->second < born)
      h_.fail(fmt("dcu: a load of line %llx read before an older store's write", r.pa));
  for (const Acc &x : bq_[b])
    if (x.k == Acc::MissW && x.req.op == Op::Store && x.line == r.pa && x.born < born)
      h_.fail(fmt("dcu: a load of line %llx read before an older store waiting on its victim", r.pa));
  if (mg && c_.brk != "dcu-ft-margin") {
    h_.hit("dcu_ft_margin_reread");
    h_.hit("dcu_wp_reaccess_cycles", 2);
    entLeave(b, r, now_ + 1);
    Req x = r;
    x.reread = true;
    x.ent_gone = true;
    bq_[b].push_back(Acc{Acc::Look, born, now_ + 2, r.pa, x, 0, {}});
    bq_[b].back().tway = int(w - l1_.data());
    return;
  }
  // CHECK (DI-42): no lookup answers from a fold row read in the margin
  // (dcu-ft-margin, the control, answers it at its hit slot).
  if (mg) h_.fail(fmt("dcu: a lookup of line %llx answered from a fold row read in a fill's write margin", r.pa));
  if (c_.wp_bits && !r.reread) {
    if (predicted(r.pa)) {
      ++st_.wp_right;
      h_.hit("dcu_wp_right");
    } else if (!noCompare()) {
      // A mispredict (DI-2; MA rev 121, AR 390, OA 442): the true way is
      // re-read in a second, ordinary access, under the half-rate rule and
      // the bank's queue, so it answers no earlier than due + 2, as a
      // bank-conflict loser would. It keeps its queue entry until then.
      // wp-late-at-due (dcu-wp-nocompare, AR 405's name for it), the control,
      // answers at due with the predicted way's line, which the oracle must
      // catch.
      ++st_.wp_wrong;
      h_.hit("dcu_wp_wrong");
      if (!c_.wp_mru) h_.hit("dcu_wp_alias");   // another valid way shares its fold
      h_.hit("dcu_wp_reaccess_cycles", 2);
      entLeave(b, r, now_ + 1);   // its hit at D2 frees its entry (dcu_bctl)
      Req x = r;
      x.reread = true;
      x.ent_gone = true;
      bq_[b].push_back(Acc{Acc::Look, born, now_ + 2, r.pa, x, 0, {}});
      bq_[b].back().tway = int(w - l1_.data());
      return;
    } else {
      ++st_.wp_wrong;
      h_.hit("dcu_wp_wrong");
    }
  }
  // DI-158: a read on a fill's reserved victim. Counted (the price of
  // MA rev 465 (b)'s window); under np_stale it never answers from this
  // read and relooks, its entry credit with it, until the fill has written.
  if (w->rsv >= 0 && miss_.count(unsigned(w->rsv)) && miss_.at(unsigned(w->rsv)).line != r.pa) {
    h_.hit("dcu_np_read");
    if (c_.np_stale && c_.brk != "victim-hit-parks") {
      Req x = r;
      x.reread = true;
      x.np_relook = true;
      x.qd = now_;
      bq_[b].push_back(Acc{Acc::Look, born, now_ + 2, r.pa, x, 0, {}});
      h_.hit("dcu_np_stale_relook");
      return;
    }
  }
  const int ue = ueOnHit(*w);
  if (ue == 1) {   // recovered: the line is gone, the read refetches it
    // Part 4: the refetch merges or allocates under the same req_id; the
    // fill's answer is the second. dcu-ue-noanswer drops the refetch;
    // dcu-ue-stale keeps the line and looks it up again (no fill).
    ue_open_[{r.slot, r.req_id}] = now_;
    ue_lopen_.emplace(r.pa, r.seq);   // MA rev 447: unread in its line's order until its second answer
    ue_lkey_[{r.slot, r.req_id}] = {r.pa, r.seq};
    // The first answer (TI-528, MI-20): the line as read, with a double-bit
    // syndrome in its first word, on the lookup's own slot. MIU withholds
    // the completion and keeps the req_id for the second.
    Rsp f = rspFor(r);
    f.data = true;
    f.line = w->data;
    f.flip = 0;
    f.flip2 = 1;
    f.hit = true;
    exclAnswer(r, *w, f);
    f.ue_first = true;
    if ((late || r.reread) && c_.brk != "late-own-slot") f.bank = int(b);
    f.born = born + dOff();
    respond(now_ + launchOff(), f);
    if (c_.brk == "dcu-ue-noanswer") return;
    if (c_.brk == "dcu-ue-stale") {
      w->valid = true;
      bq_[b].push_back(Acc{Acc::Look, born, now_ + 2, r.pa, r, 0, {}});
      return;
    }
    missOrWait(r, now_ - dOff() + 1, late || r.reread);
    return;
  }
  // MA rev 411 (a): a late answer keeps its entry credit until it launches
  // (Config::late_credit), so the answers a bank owes stay within its
  // credits and MIU, short of them, sends that bank nothing.
  const bool hold = c_.late_credit && (late || r.reread) && c_.brk != "late-own-slot" && !r.ent_gone &&
                    !(ue == 2 && !answerUe(r));
  // A UE's withheld read leaves now; any other hit leaves once its answer
  // is known not to be a CE that DCU answers again (below).
  const bool left_early = !hold && ue == 2;
  if (left_early) entLeave(b, r, hit_ret);
  if (ue == 2) {
    // Core-fatal (AR 370 (4), AR 389, TI-487 (3)): DCU withholds the read.
    // MIU completes it on the machine-check kill, with no data. ue-answer,
    // the control, answers it anyway, ue-answer-merge only a predicate
    // store's merge read, and MIU must refuse the answer.
    h_.withheld(r.req_id);
    if (!answerUe(r)) return;
  }
  // Read before touch(): once touched, the line asked for is the set's most
  // recent, and a recent-way predictor would always name it (TI, MI-9 (3):
  // the control below never fired).
  const bool wp_miss = c_.wp_bits && !predicted(r.pa);
  // A granted lookup's touch, at D + 3 (a loser's was set when it lost;
  // a re-read's with its first access). plru-at-serve, the control, touches
  // now, at serve, as the model did before slice 1.
  if (c_.brk == "plru-at-serve") {
    touch(*w);
  } else {
    w->used = ++tick_;
    if (!late && !r.reread) touchLater(*w);
  }
  ++st_.hits;
  if (w->pf) {   // MA-70: a demand's first use of a prefetched line
    w->pf = false;
    if (c_.pf_clr_drop) pfcap_.push_back(PfCap{size_t(w - l1_.data()), w->line, now_ + 2});   // DI-232 (3): kb may drop it
    h_.hit("dcu_pf_useful");
    pfTrain(r.pa, true, false);
  }
  if (!miss_.empty()) h_.hit("hit_under_miss");
  Rsp s = rspFor(r);
  s.data = true;
  s.line = w->data;
  // A CE's second answer reads through bstm's corrector: syndrome zero,
  // whatever the array still holds (MA rev 441 (2)).
  s.flip = r.ce_fix ? -1 : eccOnHit(*w, r);
  // CCV_DCU_CE_SECOND_UE (MI-219): the re-read finds a transient double-bit
  // error: a UE syndrome in word 0, and one more corrected re-read (below).
  const bool ce_ue = r.ce_fix && c_.ce_second_ue && !r.ce_ue_done;
  if (ce_ue) {
    s.flip = 0;
    s.flip2 = 1;
    h_.hit("dcu_ce_second_ue");
  } else if (r.ce_fix) {
    h_.hit("dcu_ce_second");
  }
  // MA rev 441 (2): a CE answered again keeps its lookup entry (MIU's
  // credit) until its re-read, so MIU's credits pace the re-reads and
  // the bank's work per entry stays counted (CCV_DCU_LOAD_QUEUE_BOUND).
  const bool ce_again = (c_.ce_second && s.flip >= 0 && !r.ce_fix && c_.brk != "ce-second-drop") || ce_ue;
  if (!hold && !left_early && !ce_again) entLeave(b, r, hit_ret);
  s.hit = true;
  exclAnswer(r, *w, s);
  if (noCompare() && wp_miss) {
    s.flip = -1;
    // The predicted way's line, not the line asked for (the control): the
    // picked way's data completed without the tag compare. With no fold
    // match there is no predicted way, and the lookup is a miss above.
    const Way *p = predictedWay(r.pa);
    if (p) s.line = p->data;
  }
  if (r.reread && !r.ce_fix) h_.hit("dcu_wp_reread");
  if ((late || r.reread) && c_.brk != "late-own-slot") s.bank = int(b);
  s.pa = r.pa;
  s.way = int(w - l1_.data());
  s.has_rq = true;
  s.rq = r;
  if (hold && !ce_again) s.ent = int(b);   // a CE answered again: its re-read returns the entry
  // The park's per-set reservation (MA rev 408): parked answers plus reads
  // issued and not yet answered in a set stay within ways - 1, so a victim
  // pick always finds an unpinned way. Measured here, at the read's issue:
  // dcu_park_cap_defer counts the reads the cap would have deferred.
  {
    const size_t set = size_t(s.way) / c_.ways;
    unsigned n = 1;
    auto in_set = [&](const Rsp &x) { return x.data && x.way >= 0 && size_t(x.way) / c_.ways == set; };
    for (const auto &x : timed_) n += in_set(x.second);
    for (const auto &x : promised_) n += in_set(x.second);
    for (const Rsp &x : late_) n += in_set(x);
    h_.peak("dcu_park_set_max", n);
    if (n > c_.ways - 1) h_.hit("dcu_park_cap_defer");
  }
  s.born = born + dOff();   // its D: a late answer's age counts from there
  respond(now_ + launchOff(), s);
  // MA rev 441 (2): a CE answer is no answer to MIU, which withholds the
  // completion and keeps the req_id; DCU sends the corrected line as a
  // second answer, a re-read of the line through bstm's corrector, queued
  // in its bank like a mispredict's re-read, holding the lookup's entry,
  // and answered as a late answer, its age from the first read's D. Never
  // dropped: it waits in the bank's queue.
  // ce-second-drop, the control, drops it, and MIU must find the id
  // never answered.
  if (ce_again) {
    Req x = r;
    x.reread = true;   // its entry, if still held, leaves at its read (or its launch, under late_credit)
    x.ce_fix = true;
    x.ce_way = s.way;
    x.ce_ue_done = ce_ue;
    // DI-158, MA rev 465 (b): on a way a fill holds, the second answer is
    // no park entry and no pin: it looks the line up again, a miss once the
    // fill has written (the fill's answer, corrected), else a corrected
    // re-read; its entry credit stays with it.
    if (victimHit(s)) {
      h_.hit("dcu_np_ce_relook");
      npRelook(s, !r.ent_gone);   // a CE answered again keeps its entry (above)
      return;
    }
    ce_open_.insert(r.pa);
    if (c_.park_bank) {
      // DI-153, MA rev 460: the second answer is the park's. dcu_park
      // writes a CE entry at the read's D7 (seen from D8), merged into the
      // read's own entry if its first answer parked (one entry a read);
      // its re-read, pin, priority and cap are the park's, and its lookup
      // entry keeps MIU's credit until the re-read reads. Its age counts
      // from this read.
      Rsp e = s;
      e.bank = int(b);
      e.parked = true;
      e.ce = true;
      e.lst = false;
      e.rd = now_ + launchOff();
      e.has_cfx = true;
      e.cfx = x;
      e.ent = -1;
      e.ce_ue_done = ce_ue;
      ce_pend_.push_back(CePend{now_ + 8, e});
      h_.hit("dcu_ce_reread");
      return;
    }
    // The model ranks re-reads first in their bank, so its queue keeps the
    // order by itself; the controls also hold the re-read back, as an RTL
    // re-read that lost its bank would be, so the store or probe they let
    // through lands first.
    const bool ctl = c_.brk == "ce-reread-unordered" || c_.brk == "ce-reread-unpinned";
    bq_[b].push_back(Acc{Acc::Look, born, now_ + (ctl ? 12 : 2), r.pa, x, 0, {}});
    h_.hit("dcu_ce_reread");
  }
}

void Core::serve(const Acc &a, uint64_t born) {
  const unsigned b = bankOf(a.line);
  switch (a.k) {
  case Acc::Look:
    if (a.stale) {
      // Its tags read again in a free RF cycle before its data read: the
      // model's lookup re-finds its line. dcu-fill-nostale, the control,
      // reads the way its first tag result named, now the fill's line.
      if (c_.brk == "dcu-fill-nostale") stale_way_ = &l1_[size_t(a.tway)];
      else h_.hit("dcu_tag_stale_relook");
    }
    serveLook(a.req, born);
    break;
  case Acc::StoreR: {
    // The store's read (SECDED-corrected, 2 stages): D3 merges under the
    // mask, and the whole line goes back to the bank `gap` cycles on.
    // CHECK (MA-60, MA rev 417): it reads within the same bound, which
    // CRU's done hold covers.
    h_.peak("dcu_store_read_wait_max", now_ - born);
    if (now_ - born > lqBound())
      h_.fail(fmt("dcu: a store hit's read waited %llu cycles, past CCV_DCU_LOAD_QUEUE_BOUND %llu", now_ - born,
                  lqBound()));
    entLeave(b);
    Way *w = find(a.line);
    if (!w) {
      h_.fail(fmt("dcu: a deferred store's line %llx left L1 before its read", a.line));
      break;
    }
    // CHECKs (part 3): no store writes a line that is not owned
    // (dcu-st-shared), nor before an older load of its line has read.
    if (!w->owned) {
      h_.fail(fmt("dcu: a store wrote line %llx, which is not owned", a.line));
      break;
    }
    // By landing (MA rev 444): a load still before its D counts too.
    bool older = olderPending(a.line, a.req.seq);
    for (const Acc &x : bq_[b])
      older |= x.k == Acc::Look && x.line == a.line && !storeLike(x) && (x.born < a.born || x.req.seq < a.req.seq);
    older |= ueOlder(a.line, a.req.seq);   // a recovered UE's load, until its second answer (MA rev 447)
    // A CE's load, until its park entry's re-read (MA rev 443 (3a), DI-155):
    // the entry's line is unread in the same-line order.
    for (const Rsp &x : late_)
      older |= x.parked && x.ce && x.has_cfx && !x.fly && x.pa == a.line && x.cfx.seq < a.req.seq;
    for (const CePend &p : ce_pend_)
      older |= p.e.pa == a.line && p.e.cfx.seq < a.req.seq;
    if (older) h_.fail(fmt("dcu: a store to line %llx read before an older load of it", a.line));
    // CHECK (slice 2, part 2): no store writes a reserved victim whose read
    // has gone to the writeback buffer (dcu-wb-store, the control).
    if (w->rsv >= 0 && miss_.count(unsigned(w->rsv)) && miss_.at(unsigned(w->rsv)).vread &&
        miss_.at(unsigned(w->rsv)).line != w->line)
      h_.fail(fmt("dcu: a store wrote line %llx after its victim read", w->line));
    // The store's wait in its bank queue, placement to read (MA rev 343, for
    // AR's done hold, WA-28): its worst, a peak bin.
    h_.peak("dcu_store_read_wait_max", now_ - a.born);
    // CHECK (AR 484 (4), MA-60, DI-102): a store hit reads within the
    // proposed CCV_DCU_ST_WAIT_MAX of its placement: it ages in BANK_AGE;
    // then a bank access every 2 cycles goes to, at most, the waiters ahead
    // of it with their booked writes (2 (QDEPTH - 1)), the writes booked
    // before it (2), a mispredict's re-read (1) and, since a held fill goes
    // ahead of an aged waiter, each of its bank's misses' fill write and
    // victim read (2 MSHR_PER_BANK). CCV_DCU_ST_CONFLICT past it, the
    // control, must trip it.
    {
      const uint64_t bound = c_.age + 2 * (2 * (c_.qdepth - 1) + 2 + 1 + 2 * ccv::kDcuMshrPerBank);
      if (now_ - a.born > bound)
        h_.fail(fmt("dcu: a store hit read %llu cycles after its placement, past the bound %llu",
                    now_ - a.born, bound));
    }
    st_.store_rd_wait_max = std::max(st_.store_rd_wait_max, now_ - a.born);
    // A UE in the merge read (dcu-spec slice 2; WA-24 (23), DI-95) is
    // core-fatal: DCU withholds the read, so the store never writes over the
    // lost bytes (AR 370, TI-487); its write leaves the line as it was. Only
    // that read is withheld (MA rev 343, DI-96 (b)): a later load of the
    // line may read the pre-store data, harmless with the core dead. Its
    // ack has launched already or will: dcu_ue_ack_gap_max is the ack to
    // ccv_dcu_cru_err's ue, the delay WA-24 (8) waits out.
    const bool mue = c_.ue_merge_every && !ue_raised_ && ++ue_merge_n_ % c_.ue_merge_every == 0;
    if (mue) {
      ue_raised_ = true;
      ue_merge_ack_ = int64_t(a.req.born_p + dOff() + launchOff());
      h_.hit("dcu_ue_merge_read");
      h_.hit("ue_fatal");
      h_.fatal();
      std::fprintf(stderr, "UE dcu: core-fatal in a store's merge read, line %llx\n",
                   (unsigned long long)a.line);
    }
    w->flip = -1;   // the RMW's read corrects, its write is good (MA-28 (c))
    w->ecc_wr = false;
    // dcu-ue-merge-write, the control, writes the store over the lost bytes.
    if (!mue || c_.brk == "dcu-ue-merge-write") merge(w->data, a.req);
    monTouch(*w, true);
    if (c_.brk != "dcu-st-dirty") {   // the control's write leaves the bit clear
      w->dirty = true;
      h_.dirty(a.line, w->data);
    }
    touch(*w);
    const uint64_t at = c_.brk == "store-write-early" ? now_ + 1 : now_ + c_.gap;
    book_[b].emplace(at, Acc{Acc::StoreW, now_, at, a.line, a.req, 0, {}});
    h_.peak("dcu_store_booked_max", book_[b].size());
    h_.hit("dcu_store_read");
    break;
  }
  case Acc::StoreW: {
    stdLeave(b);
    unhold(a.line);
    for (auto it = stp_.lower_bound(a.line); it != stp_.end() && it->first == a.line; ++it)
      if (it->second == a.req.born_p) {
        stp_.erase(it);
        break;
      }
    st_.rd_wr_cycles += now_ - a.born;
    h_.hit("dcu_store_write");
    // MA rev 571 (4b): dcu_bctl checks the booked write's line against the
    // park (wck, a cycle ahead). A store read granted after an older load of
    // its line read the bank, but before that answer parked, is not held by
    // olderLook(), and its write then meets the pin: the parked load's
    // re-read would return the younger store's data. Counted (DI-248).
    if (parkPinned(a.line)) h_.hit("dcu_pin_store_write");
    h_.hit("dcu_store_rdwr_sum", now_ - a.born);
    if (now_ - a.born < c_.gap) h_.fail(fmt("dcu: store write %llu cycles after its read, under the gap %llu (TI-483)", now_ - a.born, c_.gap));
    if (now_ - a.born > c_.gap) h_.fail(fmt("dcu: store write %llu cycles after its read, not the gap %llu (part 3)", now_ - a.born, c_.gap));
    break;
  }
  case Acc::FillW:
    if (a.fb == ~0u) {   // write-through's RMW fill (installed at F)
      unhold(a.line);
      h_.hit("dcu_fill_write");
    } else {
      if (now_ - a.born >= c_.age) h_.hit("dcu_fill_write_aged");
      // CHECK (DI-37, corrected by MA rev 403): a fill writes within
      // K + (gap + 1) + 2 (CCV_CREDIT_DEPTH - 1) of ready: its hold, a
      // store write booked just before the hold began, and the bank's other
      // held fills (a victim read and a write each) ahead of it; so its
      // buffer's ccv_mlc_dcu_rsp credit returns inside the channel's bound.
      // A late answer no longer holds its bank (MA rev 408: the descriptor
      // park never fills), so no fill is exempt; one a late answer delayed
      // (dcu-no-park, the control) is binned dcu_fill_late_exempt and
      // refused. In the RTL's form a snapshot that
      // waited past the hold (DI-43) moves the bound's start to its way's
      // write.
      // A fill whose victim's read went held (DI-106) goes held at once,
      // but its bound stays DI-37's: the bank's other held fills and a late
      // answer's hold can come first; DI-106's CHECK below bounds it whole.
      const uint64_t from = c_.victim_at >= 2 ? std::max(a.ready + kFillHold, a.born + 2) : a.ready + kFillHold;
      const uint64_t others = 2 * (uint64_t(ccv::kCreditDepth) - 1);
      if (now_ > from + c_.gap + 1 + others) {
        if (a.late) h_.hit("dcu_fill_late_exempt");   // binned, no longer exempt (MA rev 408)
        h_.fail(fmt("dcu: fill buffer %llu wrote its line %llu cycles after ready (DI-37: K + gap + 1 + 2 (fills - 1))",
                      a.fb, now_ - a.ready));
      }
      // CHECK (DI-106): a fill behind its dirty victim's read writes within
      // K + 2 (gap + 1) + 2 of its first ready: the read held at K, behind
      // at most a booked write, then the write, 2 on, held at once. Not
      // when it waited on a writeback buffer or an older store to its
      // victim (the channel's check bounds those, DI-37).
      if (a.r0 && !a.unb && now_ > a.r0 + kFillHold + 2 * (c_.gap + 1) + 2)
        h_.fail(fmt("dcu: fill buffer %llu wrote its line %llu cycles after its victim's read was ready (DI-106: K + 2 (gap + 1) + 2)",
                    a.fb, now_ - a.r0));
      fillWrite(a.fb);
    }
    break;
  case Acc::EccR: {
    // dcu_fix's read of the line in error (slice 1): corrected, flopped,
    // encoded, flopped, then written kFixRdWr cycles on. A rewrite whose
    // line has left (a fill wrote good bits) or that an RMW rewrote is moot.
    Way *w = find(a.line);
    if (!w || !w->ecc_wr) {
      h_.hit("dcu_ecc_write_moot");
      h_.hit("ce_rewrite_cancelled");
      fixDone();
      break;
    }
    h_.hit("dcu_ecc_read");
    bq_[b].push_back(Acc{Acc::EccW, now_, now_ + kFixRdWr, a.line, a.req, 0, {}});
    break;
  }
  case Acc::EccW: {
    // The corrected line goes back (MA-28 (c)): the stored bit is good again.
    if (now_ - a.born < kFixRdWr)
      h_.fail(fmt("dcu: CE rewrite written %llu cycles after its read, under %llu", now_ - a.born, kFixRdWr));
    Way *w = find(a.line);
    if (!w || !w->ecc_wr) {
      h_.hit("dcu_ecc_write_moot");   // the line left, or an RMW rewrote it
      h_.hit("ce_rewrite_cancelled");
    } else {
      w->flip = -1;
      w->ecc_wr = false;
      h_.hit("dcu_ecc_write");
    }
    // dcu_fix's entry leaves a cycle after its write's grant, from a flop
    // (its P_DN phase; MA rev 498 (1)(e)): it holds its place, and a CE
    // found now still sees it, until then.
    fix_leave_ = now_ + 1;
    break;
  }
  case Acc::MissW:
    h_.fail("dcu: a waiting miss was served as a bank access");
    break;
  case Acc::Prb:
    h_.peak("dcu_prb_read_wait_max", now_ - born);   // measured (MA rev 417 asks its bound)
    probeServe(a.fb);
    break;
  case Acc::EvictR: {
    // The dirty victim's read (slice 2, part 2) into a writeback buffer;
    // its fill's write takes the bank's next access, 2 cycles on.
    Miss &m = miss_.at(a.fb);
    m.wb = l1_[size_t(m.way)].data;
    if (l1_[size_t(m.way)].flip >= 0) h_.hit("dcu_evict_read_ce");
    // A UE in the victim's read (DI-185, MA rev 509; AR 370): core-fatal.
    // dcu_wb holds its buffer unsent until the kill's reset, and the fill's
    // write is withheld too, so the lost line is never overwritten.
    if (c_.ue_evict_every && !ue_raised_ && ++ue_evict_n_ % c_.ue_evict_every == 0) {
      ue_raised_ = true;
      m.vue = true;
      h_.hit("dcu_ue_evict_read");
      h_.hit("ue_fatal");
      h_.fatal();
      std::fprintf(stderr, "UE dcu: core-fatal in a dirty victim's read, line %llx\n",
                   (unsigned long long)m.vline);
    }
    m.vread = true;
    ++wb_used_;
    h_.peak("dcu_wb_max", wb_used_);
    h_.hit("dcu_evict_read");
    for (Acc &x : bq_[b])
      if (x.k == Acc::FillW && x.fb == a.fb) x.ready = std::max(x.ready, now_ + 2);
    h_.hit("dcu_fill_wait_victim");
    break;
  }
  }
}

/// Each bank, each cycle it is free, takes, in slice 1's order (DCU tab,
/// bank arbitration): a mispredict's re-read; the oldest eligible waiter
/// once it has waited CCV_DCU_BANK_AGE (it blocks new lookups and fills until
/// served; AR 364); dcu_fix's CE rewrite read or write; the first lookup due
/// now in slot order (MA-7); else the oldest eligible waiter (a fill writes
/// only in a cycle with no lookup to its bank: AR's MA-7 ask). Lookups due
/// now that do not win wait in the bank's queue and answer later, as a miss
/// would. bank-order-flat, the control, drops the re-read's and the
/// rewrite's precedence.
void Core::schedule() {
  parkTick();
  std::vector<Req> due;
  auto it = ontime_.find(now_);
  if (it != ontime_.end()) {
    due = std::move(it->second);
    ontime_.erase(it);
  }
  due_now_ = due;
  // MA rev 416: with park_age, the banks take their turns (and so their
  // re-reads their slots) oldest parked answer first; else bank order.
  std::vector<unsigned> order(c_.banks);
  for (unsigned b = 0; b != c_.banks; ++b) order[b] = b;
  if (c_.park_age) {
    std::vector<uint64_t> key(c_.banks, ~0ull);
    for (const Rsp &x : late_)
      if (x.parked) key[unsigned(x.bank)] = std::min(key[unsigned(x.bank)], x.born);
    std::stable_sort(order.begin(), order.end(), [&](unsigned x, unsigned y) { return key[x] < key[y]; });
  }
  for (const unsigned b : order) {
    if (c_.order_stale) {   // dcu_bord's flops: the queue as the previous cycle began
      oprev_[b] = std::move(osnap_[b]);
      osnap_[b] = bq_[b];
    }
    std::vector<Req> in;
    for (const Req &r : due)
      if (bankOf(r.pa) == b) in.push_back(r);
    std::stable_sort(in.begin(), in.end(), [](const Req &x, const Req &y) { return x.slot < y.slot; });
    // Two lookups due in one bank in one cycle: the stub MIU sends them, but
    // MIU's A2 drops all but the lowest slot (MA-27), so under the MIU model
    // this never happens (the CHECK; DI-25 (4), MA rev 156).
    if (in.size() > 1) {
      h_.hit("dcu_cycle_conflict", in.size() - 1);
      if (c_.no_cycle_conflict)
        h_.fail(fmt("dcu: %llu lookups due in bank %llu at cycle %llu; MIU's A2 drops all but one (MA-27)",
                    in.size(), b, now_));
    }
    // The RTL's fill form (CCV_DCU_VICTIM_AT >= 2; dcu_bctl, DI-39): a fill's
    // write is no ordinary waiter: it goes held (below) or only when no
    // lookup waiter is eligible, and never ages.
    const bool rf = c_.victim_at >= 2;
    size_t old = bq_[b].size(), oldf = bq_[b].size();
    for (size_t i = 0; i != bq_[b].size(); ++i)
      if (eligible(b, i)) {
        // dcu-reread-yields, the control: a re-read that yields never ages.
        if (c_.brk == "dcu-reread-yields" && bq_[b][i].k == Acc::Look && bq_[b][i].req.reread) continue;
        if (rf && bq_[b][i].k == Acc::FillW) {
          if (oldf == bq_[b].size()) oldf = i;
          continue;
        }
        old = i;
        break;
      }
    // MA rev 461 (2): the cap stops a new lead, the aged head and a waiter
    // that may park an answer (a read's lookup); the mispredict re-read,
    // dcu_fix's read and the park re-read go regardless.
    const bool capped = parkCapped(b);
    if (capped && old != bq_[b].size() && capRead(bq_[b][old])) {
      h_.hit("dcu_park_cap_stall_wait");
      old = bq_[b].size();
    }
    const bool aged = old != bq_[b].size() && now_ - bq_[b][old].born >= c_.age &&
                      c_.brk != "bank-age-ignored";
    // The re-read and the CE rewrite, which go ahead of new lookups.
    const bool flat = c_.brk == "bank-order-flat";
    size_t rr = bq_[b].size(), fx = bq_[b].size();
    for (size_t i = 0; i != bq_[b].size() && !flat; ++i) {
      const Acc &x = bq_[b][i];
      if (rr == bq_[b].size() && x.k == Acc::Look && x.req.reread && eligible(b, i)) rr = i;
      if (fx == bq_[b].size() && (x.k == Acc::EccR || x.k == Acc::EccW) && eligible(b, i)) fx = i;
    }
    size_t win = in.size(), oblk = in.size();   // oblk: the first lead its order holds
    for (size_t i = 0; i != in.size() && win == in.size(); ++i) {
      const uint64_t l = in[i].pa;
      bool earlier = false;
      for (size_t j = 0; j != i; ++j) earlier |= in[j].pa == l;
      const bool noord = c_.brk == "dcu-st-noorder";
      const bool ol = olderLook(b, bq_[b].size(), l, in[i].op == Op::Store, in[i].seq);
      if (ol && stale_hit_ && !earlier && (noord || !heldFor(b, l, in[i].seq, in[i].st_lead))) h_.hit("dcu_order_stale_lead");
      if (oblk == in.size() && !earlier && !inWb(l) && (ol || (!noord && heldFor(b, l, in[i].seq, in[i].st_lead)))) oblk = i;
      if (!earlier && (noord || !heldFor(b, l, in[i].seq, in[i].st_lead)) && !ol && !inWb(l)) {
        // MA rev 446 (2): the RTL's set compare would hold it here too.
        bool sf = setFalse(b, l, in[i].op == Op::Store, in[i].seq);
        for (size_t j = 0; j != i; ++j)   // an older lead this cycle
          sf |= in[j].pa != l && setIdx(in[j].pa) == setIdx(l) && (in[i].op == Op::Store || in[j].op == Op::Store);
        if (sf) {
          h_.hit("dcu_order_set_false");
          if (c_.order_set) {
            if (oblk == in.size()) oblk = i;
            continue;
          }
        }
        win = i;
      }
    }
    if (capped && !in.empty()) {   // MA rev 413: no read while k of its answers are parked
      win = in.size();
      oblk = in.size();
      h_.hit("dcu_park_cap_stall");
    }
    bool fill_waits = false;
    for (size_t i = 0; i != bq_[b].size(); ++i)
      fill_waits |= bq_[b][i].k == Acc::FillW && eligible(b, i);
    // A held fill (DI-37, MA's ruling, DCU tab rev 114): a fill write ready
    // K cycles takes the bank ahead of new lookups and queued work, but not
    // a booked store write (served above) nor an older store to its set
    // (the victim's (set, way)); so it writes within K + 5 of ready and the
    // fill buffer's ccv_mlc_dcu_rsp credit comes back inside its bound.
    // dcu-fill-unheld, the control, keeps the old order, and the CHECK in
    // serve() must catch the late write.
    size_t hf = bq_[b].size();
    for (size_t i = 0; i != bq_[b].size() && hf == bq_[b].size() && !flat; ++i) {
      const Acc &x = bq_[b][i];
      if (x.k != Acc::FillW || now_ < x.ready + (x.vheld ? 0 : kFillHold) || c_.brk == "dcu-fill-unheld") continue;
      // DI-37's unbounded terms (MA, DCU tab rev 115) rely on the channel's
      // 32-cycle check, each with its longest wait: a fill behind its
      // victim's read (no writeback buffer), behind an older store to its
      // victim (the hold suspended, its age kept), or in a bank a late
      // answer holds (in the response loop).
      // DI-106 (MA's ruling, MA tab rev 400): a held fill's victim read
      // joins the held class, so the fill behind it is not left behind a
      // store burst: its EvictR goes first, still behind booked writes and
      // an older store to the victim. dcu-evictr-unheld, the control,
      // keeps the EvictR in queue order; the channel's 32-cycle check
      // must catch the late credit.
      size_t pick = i;
      if (!eligible(b, i)) {
        size_t ev = bq_[b].size();
        for (size_t j = 0; j != i; ++j)
          if (bq_[b][j].k == Acc::EvictR && bq_[b][j].fb == x.fb) { ev = j; break; }
        if (ev != bq_[b].size() && c_.brk != "dcu-evictr-unheld" && !eligible(b, ev)) bq_[b][i].unb = true;
        if (ev == bq_[b].size() || c_.brk == "dcu-evictr-unheld" || !eligible(b, ev)) {
          h_.peak("dcu_fill_wait_victim_max", now_ - x.ready);
          continue;
        }
        pick = ev;
      }
      // Its (set, way): the way its buffer reserved, whose line an older
      // store may still be reading or writing.
      const Way *set = setOf(x.line);
      uint64_t vl = ~uint64_t(0);
      for (unsigned k = 0; k != c_.ways; ++k)
        if (set[k].valid && set[k].rsv == int(x.fb)) vl = set[k].line;
      if (pick != i) vl = bq_[b][pick].line;
      bool st = false;
      for (size_t j = 0; j != pick; ++j)
        st |= (bq_[b][j].k == Acc::StoreR || bq_[b][j].k == Acc::StoreW) &&
              (bq_[b][j].line == vl || bq_[b][j].line == x.line);
      if (!st) hf = pick;
      else {
        bq_[b][i].unb = true;
        h_.peak("dcu_fill_wait_store_max", now_ - x.ready);
      }
    }
    const bool both = c_.brk == "bank-both-granted";
    // A store's booked write takes the bank now; an access now would still
    // be busy at a write booked next cycle.
    auto bk = book_[b].begin();   // due now (one overdue is refused by the gap CHECK)
    if (bk != book_[b].end() && bk->first <= now_ && bfree_[b] <= now_) {
      const Acc a = bk->second;
      book_[b].erase(bk);
      claim(b);
      serve(a, a.born);
      // The bank order puts a booked write ahead of a mispredict's re-read
      // (DCU tab, bank arbitration): one due now waits (dcu_bctl's re-read
      // takes due + 2 with no wait of its own: DI-240's question).
      for (const Acc &x : bq_[b])
        if (x.k == Acc::Look && x.req.reread && x.ready == now_) h_.hit("dcu_reread_book_wait");
    }
    const bool next_booked = book_[b].count(now_ + 1) != 0;
    if (next_booked)
      for (const Acc &x : bq_[b])
        if (x.k == Acc::Look && x.req.reread && x.ready == now_) h_.hit("dcu_reread_booknext_wait");
    // MA rev 462 (4): the re-read the free bit granted goes first; in a held
    // cycle the bank takes nothing (its new lookups lose, a mispredict's
    // re-read waits behind the go).
    bool took = false, hold = false;
    if (c_.park_free || c_.park_want) {
      const bool mp = rr != bq_[b].size();
      if (go_[b].erase(now_)) {
        // MA rev 463 (c): dcu_rarb gives no go a bank had last cycle
        // (DI-146); the re-read it gave holds the bank now.
        if (gave_[b] && gave_[b] + 1 == now_) {
          h_.hit("dcu_park_go_skip");
        } else {
          if (mp) h_.hit("dcu_park_go_mispredict_wait");
          // CHECK: the free bit holds (the bank free now, no write booked next).
          if (bfree_[b] > now_ || next_booked)
            h_.fail(fmt("dcu: bank %llu is not free at cycle %llu, where the free bit sent its park re-read", b, now_));
          if (bfree_[b] <= now_ && !next_booked && parkReread(b)) {
            took = true;
            gave_[b] = now_;
            h_.hit("dcu_park_go");
            if (!in.empty()) h_.hit("dcu_park_reread_block");
          } else {
            // No slot at the launch: dcu_rarb gives no go, and the bank's
            // next free bit (decided meanwhile) may.
            h_.hit("dcu_park_go_lost");
            if (hold_[b].count(now_ - 1)) h_.hit("dcu_park_hold_nogo");
          }
        }
      }
      hold_[b].erase(now_ - 1);
      if (hold_[b].count(now_)) {
        hold = true;
        h_.hit("dcu_park_hold");
        if (!in.empty()) h_.hit("dcu_park_hold_lost", in.size());
        if (mp) h_.hit("dcu_park_hold_mispredict");
      }
      // MA rev 577: a held fill yields to the park's hold or go only for a
      // want decided before it aged (fhq, parkFree): one hold and its go.
      // CHECK it; fill-aged-nohold, the control, must break DI-37's bound.
      if ((took || hold) && hf != bq_[b].size()) {
        h_.hit("dcu_fill_aged_yield");
        h_.peak("dcu_fill_aged_yield_max", bq_[b][hf].ylds + 1);
        if (++bq_[b][hf].ylds > 2 && c_.brk != "dcu-fill-aged-nohold")
          h_.fail(fmt("dcu: a held fill buffer %llu yielded to the park's re-read %u cycles (MA rev 577: one hold and its go)",
                      (unsigned long long)bq_[b][hf].fb, bq_[b][hf].ylds));
      }
    }
    if (took || hold) {
    } else if ((bfree_[b] <= now_ && !next_booked) || (both && win != in.size())) {
      if (hf != bq_[b].size()) {   // ahead of a re-read (MA rev 565)
        if (!in.empty()) h_.hit("dcu_fill_held_block");
        h_.hit(bq_[b][hf].k == Acc::EvictR ? "dcu_evictr_held" : "dcu_fill_held");
        const Acc a = bq_[b][hf];
        bq_[b].erase(bq_[b].begin() + long(hf));
        claim(b);
        serve(a, a.born);
        // Its fill stays held: it writes at the bank's next access after
        // the read (ready, 2 on), without waiting K again.
        if (a.k == Acc::EvictR)
          for (Acc &x : bq_[b])
            if (x.k == Acc::FillW && x.fb == a.fb) { x.vheld = true; x.ylds = a.ylds; }
      } else if (!c_.park_free && !c_.park_want && parkReread(b)) {
        if (!in.empty()) h_.hit("dcu_park_reread_block");
      } else if ((rr != bq_[b].size() && !(c_.brk == "dcu-reread-yields" && (aged || win != in.size()))) ||
                 (!aged && fx != bq_[b].size())) {
        // dcu-reread-yields: the control lets aged waiters and new leads
        // pass a re-read, which the wait bound below must catch.
        const size_t i = rr != bq_[b].size() && !(c_.brk == "dcu-reread-yields" && (aged || win != in.size())) ? rr : fx;
        if (!in.empty()) h_.hit(rr != bq_[b].size() ? "dcu_reread_block" : "dcu_fix_block");
        const Acc a = bq_[b][i];
        if (rr != bq_[b].size() && a.ready < now_) {
          h_.hit("dcu_reread_late");
          h_.peak("dcu_reread_late_max", now_ - a.ready);
          // MA rev 565: a re-read waits at most a booked write and its
          // bank's held fills, 2 + 2 MSHR_PER_BANK accesses of 2 cycles.
          const uint64_t rb = 2 * (2 + 2 * uint64_t(ccv::kDcuMshrPerBank));
          if (now_ - a.ready > rb)
            h_.fail(fmt("dcu: bank %zu re-read waited %llu cycles past ready, over %llu (MA rev 565)", size_t(b),
                        (unsigned long long)(now_ - a.ready), (unsigned long long)rb));
        }
        bq_[b].erase(bq_[b].begin() + long(i));
        claim(b);
        serve(a, a.born);
      } else if (aged) {
        if (!in.empty() || fill_waits) {
          ++st_.age_blocks;
          h_.hit("dcu_age_block");
        }
        const Acc a = bq_[b][old];
        bq_[b].erase(bq_[b].begin() + long(old));
        claim(b);
        serve(a, a.born);
      } else if (win != in.size()) {
        const Req r = in[win];
        in.erase(in.begin() + long(win));
        claim(b);
        if (fill_waits) {
          ++st_.fill_wait;
          h_.hit("dcu_fill_wait");
        }
        if (r.st_lead) {   // the store lead's kept access: read, unused
          h_.hit("dcu_store_lead_access");
          ++st_.store_lead_access;
        } else
          serveLook(r, now_ - dOff());
        // bank-both-granted: the control grants every lookup due now.
        while (both && !in.empty()) {
          const Req x = in.front();
          in.erase(in.begin());
          claim(b);
          serveLook(x, now_ - dOff());
        }
      } else if (c_.order_late && oblk != in.size()) {
        // DI-190 (A): the compare is flopped, so the held lead takes its D0
        // cycle and is cancelled at D1; it waits as a loser (below).
        claim(b);
        h_.hit("dcu_order_late_waste");
      } else if (old != bq_[b].size() || oldf != bq_[b].size()) {
        const size_t i = old != bq_[b].size() ? old : oldf;
        const Acc a = bq_[b][i];
        bq_[b].erase(bq_[b].begin() + long(i));
        claim(b);
        serve(a, a.born);
      }
    } else if (fill_waits) {
      ++st_.fill_wait;
      h_.hit("dcu_fill_wait");
    }
    for (size_t li = 0; li != in.size(); ++li) {
      const Req &r = in[li];
      if (r.st_lead) {   // a store lead that lost: its StoreR already waits
        h_.hit("dcu_store_lead_lost");
        continue;
      }
      const bool wb = inWb(r.pa);
      const bool ord = heldFor(b, r.pa, r.seq) || olderLook(b, bq_[b].size(), r.pa, r.op == Op::Store, r.seq);
      bool earlier = false;   // an earlier lookup of its line this cycle
      for (size_t j = 0; j != li; ++j) earlier |= in[j].pa == r.pa;
      if (wb) h_.hit("dcu_miss_wait_wb");   // its line's writeback awaits MLC's ack
      if (ord) h_.hit("dcu_order_first");
      ++st_.losers;
      h_.hit("dcu_bank_loser");
      h_.hit(r.slot == 0 ? "dcu_bank_loser_s0" : r.slot == 1 ? "dcu_bank_loser_s1"
             : r.slot == 2 ? "dcu_bank_loser_s2" : "dcu_bank_loser_s3");
      // A loser's tag result is known at its D2 (dcu_bctl: "a lead that lost
      // the bank waits for its tag result"); a read that misses goes to
      // dcu_mshr then, on its slot's port, and never waits for the bank:
      // only hits join the queue (DI-48). One that waits for order (a held
      // line, an older lookup of its line, its writeback, an earlier lookup
      // of its line now) keeps the queue's order. dcu-loser-miss-late, the
      // control, decides it at its access instead, a late miss that retries
      // on port 0 (MA-33), so it leaves the winner's cycle late.
      if (r.op == Op::Read && !find(r.pa) && !wb && !ord && !earlier &&
          c_.brk != "dcu-loser-miss-late") {
        h_.hit("dcu_loser_miss");
        missOrWait(r, now_ - dOff() + 1);
        continue;
      }
      bq_[b].push_back(Acc{Acc::Look, now_ - dOff(), now_, r.pa, r, 0, {}});
      if (const Way *tw = find(r.pa))
        if (r.op == Op::Read || tw->owned) bq_[b].back().tway = int(tw - l1_.data());
      // Its tag result is known at its D2: a hit touches at D + 3 (dcu_bctl
      // updates PLRU for every hit, a loser included; MA's DI-26 answer).
      if (c_.brk != "plru-at-serve" && r.op != Op::Store) {
        const Way *w = find(r.pa);
        if (w && (r.op == Op::Read || w->owned)) touchLater(*w);
      }
    }
    parkFree(b, bfree_[b] == now_ + 2);
    if (c_.store_hold == 3 || c_.store_gl) shhRecord(b);
  }
}

/// MA rev 578 (3) (b): the hold flop for the next cycle's store grant. The
/// bank's head store read (its oldest queued) and its set's compare against
/// the older lookups read and not yet at their park decision, from this
/// cycle's end state; a head that changes by the grant holds a cycle.
void Core::shhRecord(unsigned b) {
  gl_seq_[b] = shh_seq_[b];
  shh_seq_[b] = 0;
  shh_q_[b] = false;
  for (const Acc &x : bq_[b])
    if (x.k == Acc::StoreR) {
      shh_seq_[b] = x.req.seq;
      shh_q_[b] = storeHold(b, x.line, x.req.seq);
      return;
    }
}

/// A CE entry whose load's first answer has not launched (late, waiting for
/// its slot, or re-read and in flight) waits for it: its corrected second
/// answer never goes first. (A late answer parked when the CE is written
/// merges with it instead, parkTick().)
bool Core::ceWaits(const Rsp &x) const {
  if (!x.ce || x.lst || !x.has_cfx) return false;
  for (const Rsp &y : late_)
    if (&y != &x && y.tid == x.tid && y.req_id == x.req_id && y.pa == x.pa && !(y.ce && !y.lst)) return true;
  return false;
}

bool Core::parkOld(unsigned b) const {
  for (const Rsp &x : late_)
    if (x.parked && !x.fly && x.bank >= 0 && unsigned(x.bank) == b && now_ - x.rd >= c_.park_w) return true;
  return false;
}

bool Core::parkWant(unsigned b) const {
  for (const Rsp &x : late_)
    if (x.parked && !x.fly && x.bank >= 0 && unsigned(x.bank) == b && !ceWaits(x)) return true;
  return false;
}

/// MA rev 575: a lookup of `line`, older than `seq`, read and not yet at its
/// launch (where it answers or parks), or late and unparked.
bool Core::storeHold(unsigned b, uint64_t line, uint64_t seq) const {
  auto in = [&](const Rsp &x) {
    if (!x.has_rq || x.fid >= 0 || x.rq.op == Op::Store || x.rq.seq >= seq) return false;
    if (c_.store_hold == 2) return x.bank >= 0 && unsigned(x.bank) == b;   // the RTL's: any late answer of the bank
    if (c_.store_hold == 3)   // MA rev 578 (3) (b): a late answer of the bank and the store's set (a cycle early, shhRecord())
      return x.bank >= 0 && unsigned(x.bank) == b && (x.pa / kLineBytes) % c_.sets == (line / kLineBytes) % c_.sets;
    return x.pa == line && bankOf(x.pa) == b;
  };
  for (const auto &x : timed_)
    if (in(x.second)) return true;
  for (const Rsp &x : late_)
    if (!x.parked && in(x)) return true;
  return false;
}

bool Core::capRead(const Acc &a) const {
  return a.k == Acc::Look && a.req.op != Op::Store && !a.req.reread && !a.req.ce_fix;
}

/// MA rev 462 (4): the free bit, at L-6 for the read at L-3 (here: decided
/// after the bank's turn at t - 2 for a re-read at t). The bank is free at
/// t when it was accessed now (busy through t - 1), or when its queue is
/// empty and dcu_bctl holds the cycle between idle; never with a write
/// booked through t + 1, nor while a fill may turn held by t.
/// park-hold-busy, the control, holds with work queued: the busy-hold bin
/// must count it.
void Core::parkFree(unsigned b, bool claimed) {
  if (c_.park_want && ports_) {
    // DI-249 (b): decided at G = now_ for the read at L-3 = now_ + 2.
    if (!parkWant(b)) return;
    if (go_[b].count(now_ + 1)) {   // a go last cycle (dcu_rarb, DI-146): none now, no hold
      h_.hit("dcu_want_go_prev");
      return;
    }
    // MA rev 577 (fhq): an aged fill (bctl's fill-hold flops) drops the
    // want: no hold, no go, so a fill yields at most the hold and go decided
    // before it aged, and the parked re-read yields once per aged fill,
    // while that fill waits (DI-37's bound). dcu-fhq-off, a control, keeps
    // the want, and the yield CHECK in schedule() must refuse it.
    Acc *fhq = nullptr;
    for (Acc &x : bq_[b])
      if (!fhq && x.k == Acc::FillW && now_ >= x.ready + (x.vheld ? 0 : kFillHold)) fhq = &x;
    if (fhq && c_.brk != "dcu-fill-aged-nohold" && c_.brk != "dcu-fhq-off") {
      h_.hit("dcu_want_fhq");
      h_.peak("dcu_want_fhq_max", ++fhq->fhqs);
      return;
    }
    hold_[b].insert(now_ + 1);
    if (!book_[b].empty() && book_[b].begin()->first <= now_ + 3) {   // bkw
      h_.hit("dcu_want_bkw");
      return;
    }
    go_[b].insert(now_ + 2);
    return;
  }
  if (!c_.park_free || !ports_) return;
  bool want = false;
  for (const Rsp &x : late_) want |= x.parked && !x.fly && x.bank >= 0 && unsigned(x.bank) == b && !ceWaits(x);
  if (!want) return;
  const uint64_t t = now_ + 2;
  // A write booked through t + 1 (an overdue one included) takes the bank
  // in the re-read's two cycles.
  if (!book_[b].empty() && book_[b].begin()->first <= t + 1) {
    h_.hit("dcu_park_free_booked");
    return;
  }
  // The queue as dcu_bctl's arbitration sees it: its eligible waiters; under
  // the cap its reads cannot go (MA rev 461 (2)), so they leave the bank
  // idle and count as empty.
  const bool capped = parkCapped(b);
  bool busy = false;
  for (size_t i = 0; i != bq_[b].size(); ++i) {
    const Acc &x = bq_[b][i];
    if (x.k == Acc::FillW && t >= x.ready + (x.vheld ? 0 : kFillHold)) {
      h_.hit("dcu_park_free_fill");
      return;
    }
    // A waiter held back (by its line's order, a pin, its writeback) asks
    // for nothing.
    busy |= x.k != Acc::FillW && !(capped && capRead(x)) && eligible(b, i);
  }
  if (claimed) {
    go_[b].insert(t);
    h_.hit("dcu_park_free_access");
    return;
  }
  if (busy && c_.brk != "park-hold-busy") {
    h_.hit("dcu_park_free_busy");
    return;
  }
  if (busy) h_.hit("dcu_park_hold_busy");
  hold_[b].insert(now_ + 1);
  go_[b].insert(t);
}

// ---- the miss path ------------------------------------------------------------

void Core::mlcReq(MlcOp op, uint64_t pa, const Line *d, unsigned id, uint64_t tid, uint64_t d2) {
  MlcReq m;
  m.id = id;
  m.pa = pa;
  m.op = op;
  m.tid = tid;
  if (d) {
    m.data = true;
    m.line = *d;
  }
  to_mlc_.push_back({d2, m});
}

/// Slice 2, part 1: a miss merges or allocates at D2; else it takes an
/// entry in its bank's queue, marked miss-wait, keeping its entry credit
/// (MA-12's hold: MIU's credits stop the channel, nothing is refused). A
/// miss also waits while its bank already holds a waiting one, so a line's
/// requests stay in arrival order (one line is one bank); dcu-miss-reorder,
/// the control, lets a new miss pass a waiting one of its line.
void Core::missOrWait(const Req &r, uint64_t d2, bool late) {
  const unsigned b = bankOf(r.pa);
  // A late lookup's miss (MA-33): a waiter, or a re-read, decides its miss
  // at its access, cycles past its D; it waits and retries on port 0. Per
  // bank (MA-34) it can no longer meet another miss of its bank at one D2,
  // so this is kept by choice, one path for every miss that waits (DCU tab
  // rev 148, DI-61); dcu-late-miss-port, its control, is retired.
  // A second miss in one bank in one cycle (MA-34: one dcu_mshr a bank,
  // one new miss a cycle): a bank-conflict loser deciding its miss at D2
  // beside its bank's winner waits the same way and retries on port 0.
  // dcu-bank-two-miss, the control, lets it in (the CHECK in startMiss).
  if (!late && nm_.count({b, d2}) && c_.brk != "dcu-bank-two-miss") {
    h_.hit("dcu_bank_miss_busy");
    h_.hit("dcu_miss_wait");
    bq_[b].push_back(Acc{Acc::MissW, now_, d2 + kRetryLag, r.pa, r, 0, {}});
    return;
  }
  if (late) {
    h_.hit("dcu_late_miss_retry");
    h_.hit("dcu_miss_wait");
    bq_[b].push_back(Acc{Acc::MissW, now_, d2 + kRetryLag, r.pa, r, 0, {}});
    return;
  }
  bool waits = false;
  for (const Acc &x : bq_[b]) {
    if (x.k != Acc::MissW) continue;
    if (c_.brk == "dcu-miss-reorder" && x.line == r.pa) continue;
    waits = true;
    break;
  }
  const char *why = "dcu_miss_wait_order";
  const unsigned port = r.slot + 1;
  if (waits) nf_pq_ |= 1u << b;   // it presents its request and waits
  else {
    for (const Acc &x : bq_[b])
      if (x.k == Acc::MissW && x.line == r.pa)
        h_.fail(fmt("dcu: a miss to line %llx passed a waiting one", r.pa));
    if (startMiss(r, d2, port, &why)) {
      entLeave(b, r, d2 + 1);   // placed: it leaves at D3 (dcu_bctl)
      return;
    }
  }
  // CHECK: a line's misses never pass a waiting one (slice 2, part 1).
  // Its entry credit stays out until it leaves the queue.
  h_.hit(why);
  h_.hit("dcu_miss_wait");
  // The RTL's retry (DI-35, DI-36): the wait is known at D3 (d2 + 1), the
  // head is offered a cycle on, granted the next, and the retry's D2 (its
  // MSHR decision) comes two cycles after the grant: d2 + 5 at the earliest.
  bq_[b].push_back(Acc{Acc::MissW, now_, d2 + kRetryLag, r.pa, r, 0, {}});
}

/// Waiting misses retry on the MSHR's one retry port (spec DCU tab rev
/// 110): each bank offers its oldest waiter, and the oldest of those by
/// age takes the port, ahead of every new miss. Age is the RTL's (DI-35):
/// a 10-bit stamp of when the waiter became its bank's head, compared
/// modulo 2^10, ties to the lowest bank; a retry that waits again is
/// stamped anew (MA's rule), so no offered stamp ages past half the range. A line its fill has since
/// written is a hit: it looks up again in its own bank (a late answer),
/// with no retry. Leaving the queue returns its entry credit.
namespace {
constexpr uint64_t kStampBits = 10;   // the RTL's retry stamp (DI-35)
/// a strictly older than b, by the RTL's stamps modulo 2^kStampBits.
bool older(uint64_t a, uint64_t b) {
  const uint64_t m = (uint64_t(1) << kStampBits) - 1, d = (b - a) & m;
  return d != 0 && d <= (m >> 1);
}
}  // namespace

void Core::retryWaits() {
  int pb = -1;
  size_t pi = 0;
  for (unsigned b = 0; b != c_.banks; ++b) {
    for (size_t i = 0; i != bq_[b].size(); ++i) {
      Acc &a = bq_[b][i];
      if (a.k != Acc::MissW) continue;
      if (!a.headed) {   // the bank's head from now: stamped (DI-35)
        a.headed = true;
        a.stamp = now_;
      }
      h_.hit("dcu_miss_wait_cycles");
      if (a.ready > now_) break;
      const Req &r = a.req;
      const Way *w = find(r.pa);
      if (r.op == Op::Store && rsvDirty(w)) break;   // until its fill's write
      if (w && (r.op == Op::Read || w->owned)) {
        a.k = Acc::Look;   // keeps its place and its credit: served as a waiter
        a.req.qd = now_;   // its bank-queue bound counts from here (its miss wait is the miss path's)
        h_.hit("dcu_miss_wait_relook");
        break;
      }
      if (pb < 0 || older(a.stamp, bq_[unsigned(pb)][pi].stamp)) {
        pb = int(b);
        pi = i;
      }
      break;   // a bank offers its oldest
    }
  }
  if (pb < 0) return;
  const unsigned b = unsigned(pb);
  const Req r = bq_[b][pi].req;
  const char *why = nullptr;
  if (startMiss(r, now_, 0, &why)) {   // its retry is its D2, on port 0
    bq_[b].erase(bq_[b].begin() + long(pi));
    entLeave(b, r, now_ + 1);   // placed at its D3
    h_.hit("dcu_miss_wait_done");
  } else {
    bq_[b][pi].stamp = now_;   // waits again: stamped anew (DI-35)
    // Its outcome at R+3, re-offered at R+4, its next D2 at R+7: now + 5.
    bq_[b][pi].ready = now_ + kRetryLag;
    h_.hit("dcu_miss_wait_again");
  }
}

/// A writeback's acknowledgement takes effect: its line leaves the
/// writeback buffer and its entry frees.
void Core::wbAcked(unsigned id) {
  auto it = miss_.find(id);
  if (it == miss_.end()) return;
  wb_lines_.erase(it->second.line);
  it->second.acked = true;
  maybeFree(id);
}

void Core::freeId(unsigned id) {
  free_ids_.insert(id);
  freed_.insert(id);
}

/// Bank b's lowest free id not in `out` (an id freed this cycle counts as
/// free; one taken last cycle does not yet).
std::optional<unsigned> Core::pickFree(unsigned b, const std::set<unsigned> &out) const {
  for (unsigned i = b * c_.ids; i != (b + 1) * c_.ids; ++i)
    if (((free_ids_.count(i) && !ua_.count(i)) || freed_.count(i)) && !out.count(i)) return i;
  return std::nullopt;
}

/// The next cycle's offers and picks, a bank at a time, under the RTL's
/// enable: a request, a free in the bank, or a pick for an empty offer.
void Core::nfNext() {
  std::set<unsigned> ua;
  for (unsigned b = 0; b != c_.banks; ++b) {
    const bool req = (nf_pq_ >> b) & 1;
    bool fr = false;
    for (unsigned i : freed_) fr = fr || idBank(i) == b;
    if (!(req || fr || (pk_[b] && !nf_[b]))) continue;
    if (req && nf_[b]) ua.insert(*nf_[b]);
    if (req || !nf_[b]) {
      nf_[b] = pk_[b];
      if (req && !nf_[b]) h_.hit("dcu_mshr_id_skipped");
    }
  }
  // The picks see the offers taken last cycle as in use (ua_), then this
  // cycle's are added for the cycle after.
  for (unsigned b = 0; b != c_.banks; ++b) {
    std::set<unsigned> out;
    if (nf_[b]) out.insert(*nf_[b]);
    for (unsigned i : ua) out.insert(i);
    pk_[b] = pickFree(b, out);
  }
  ua_ = std::move(ua);
  nf_pq_ = 0;
  while (!nm_.empty() && nm_.begin()->second + 64 < now_) nm_.erase(nm_.begin());
  freed_.clear();
}

/// A missing request: into its line's buffer's merge list if one is in
/// flight and has room, else a buffer of its own if one is free (with
/// dcu-one-miss, only when none is). False: it stalls, and so does the
/// channel (accepting()).
bool Core::startMiss(const Req &r, uint64_t d2, unsigned, const char **why) {   // its port: its bank (MA-34)
  const char *dummy;
  if (!why) why = &dummy;
  const unsigned bk = bankOf(r.pa);
  // CHECK (MA-34): a bank takes at most one new miss a cycle, a retry or a
  // slot's (A2 sends no two lookups to one bank, MA-27; a bank holding a
  // waiter queues its own new miss behind it).
  if (!nm_.insert({bk, d2}).second) h_.fail(fmt("dcu: bank %u started two misses in one cycle (D2 %llu)", bk, d2));
  nf_pq_ |= 1u << bk;   // every request takes its bank's offer
  for (auto &m : miss_)
    if (m.second.line == r.pa && m.second.k != MK::Evict && c_.brk != "dcu-mshr-nomerge") {
      if (m.second.filled) {   // filled, not yet written (slice 2, part 1)
        *why = "dcu_miss_wait_filled";
        return false;
      }
      if (m.second.reqs.size() >= c_.merge + (c_.brk == "dcu-fill-merge-uncapped" ? 1 : 0)) {
        *why = "dcu_miss_wait_list";
        return false;
      }
      m.second.reqs.push_back(r);
      ++st_.merged;
      h_.hit("dcu_merged");
      if (m.second.pf) {   // MA-70: a demand reached a prefetch in flight (late)
        m.second.pf = false;
        if (c_.brk != "dcu-pf-late-keeps-count")   // the control (DI-192 (d))
          --pf_out_[bankOf(r.pa)];   // a demand miss now: no longer the bank's prefetch
        h_.hit("dcu_pf_late");
        pfTrain(r.pa, true, true);
        if (c_.pf.promote)   // MA-70: a demand's merge lifts a queued prefetch to the miss queue
          for (auto q = pf_mlc_.begin(); q != pf_mlc_.end(); ++q)
            if (q->second.id == m.first) {
              to_mlc_.push_back(*q);
              pf_mlc_.erase(q);
              h_.hit("dcu_pf_promoted");
              break;
            }
      }
      return true;
    }
  // Its writeback first (part 2): the line comes back after MLC's ack.
  if (wb_lines_.count(r.pa) && c_.brk != "dcu-wb-refetch") {
    *why = "dcu_miss_wait_wb";
    return false;
  }
  if (!nf_[bk]) {   // no id of its bank offered
    *why = "dcu_miss_wait_entry";
    return false;
  }
  if (c_.brk == "dcu-one-miss")
    for (auto &m : miss_)
      if (m.second.k != MK::Evict) {
        *why = "dcu_miss_wait_entry";
        return false;
      }
  // CHECKs (slice 2): no two valid entries hold one line, and a line is
  // never fetched while its writeback awaits MLC's acknowledgement.
  for (auto &m : miss_)
    if (m.second.line == r.pa)
      h_.fail(fmt("dcu: a second miss buffer entry for line %llx", r.pa));
  if (wb_lines_.count(r.pa))   // dcu-wb-refetch, the control (DI-48)
    h_.fail(fmt("dcu: line %llx fetched while its writeback awaits MLC's acknowledgement", r.pa));
  // dcu-miss-other-bank, the control (DI-58): the miss takes another
  // bank's offered id, which the CHECK below refuses.
  unsigned ob = bk;
  if (c_.brk == "dcu-miss-other-bank")
    for (unsigned k = 1; k != c_.banks; ++k)
      if (nf_[(bk + k) % c_.banks]) {
        ob = (bk + k) % c_.banks;
        break;
      }
  const unsigned id = *nf_[ob];
  if (!free_ids_.erase(id)) h_.fail(fmt("dcu: miss buffer id %u offered while in use", id));
  nf_[ob].reset();   // taken: its bank's next pick is offered next cycle
  // CHECK (MA-34): an id's bank is its line's bank.
  if (idBank(id) != bk) h_.fail(fmt("dcu: miss buffer id %u for line %llx of bank %u", id, r.pa, bk));
  ++st_.misses;
  h_.peak("dcu_mshr_max", miss_.size() + 1);
  if (r.op != Op::Store || c_.pf.train_st)
    pfTrain(r.pa, false, false);
  if (r.op == Op::Read) {
    miss_[id] = newMiss(MK::Fill, r.pa, {r}, {});
    mlcReq(MlcOp::Read, r.pa, nullptr, id, r.tid, d2);
    h_.hit("l1_miss");
  } else if (r.op == Op::AtomRead) {
    miss_[id] = newMiss(MK::AcqData, r.pa, {r}, {});
    mlcReq(MlcOp::AcquireData, r.pa, nullptr, id, r.tid, d2);
    h_.hit("l1_miss");
    h_.hit("atomic_acquire");
  } else if (c_.brk == "write-through") {
    // The policy before rev 8: every store a read-merge-write in MLC.
    if (fullLine(r, c_.brk)) {
      miss_[id] = newMiss(MK::WriteAck, r.pa, {r}, r.wdata);
      Way *w = find(r.pa);
      if (w) {
        w->data = r.wdata;
        monTouch(*w, true);
      }
      mlcReq(MlcOp::Write, r.pa, &r.wdata, id, r.tid, d2);
      stdLeave(bankOf(r.pa));   // the whole line's write leaves for MLC
      h_.hit("full_line");
    } else {
      miss_[id] = newMiss(MK::RmwRead, r.pa, {r}, {});
      mlcReq(MlcOp::Read, r.pa, nullptr, id, r.tid, d2);
    }
  } else if (fullLine(r, c_.brk)) {
    h_.hit(find(r.pa) ? "dcu_upgrade_perm" : "dcu_store_miss");
    miss_[id] = newMiss(MK::AcqPerm, r.pa, {r}, {});
    mlcReq(MlcOp::AcquirePerm, r.pa, nullptr, id, r.tid, d2);
    h_.hit("full_line");
  } else {
    h_.hit(find(r.pa) ? "dcu_upgrade_data" : "dcu_store_miss");
    miss_[id] = newMiss(MK::AcqData, r.pa, {r}, {});
    mlcReq(MlcOp::AcquireData, r.pa, nullptr, id, r.tid, d2);
    h_.hit("l1_miss");
  }
  return true;
}

/// A fill, a grant or a writeback's acknowledgement (slice 2, parts 1-2).
/// A fill lands in its fill buffer at F and answers its merged requests from
/// it (valid at F + CCV_LAT_FILL_NOTICE at the earliest); its victim is
/// chosen at F+1, and its bank write (W) takes a free access from F+3 on,
/// behind a dirty victim's read. Its entry stays valid until W and its last
/// answer; then a dirty victim's writeback takes the entry over.
void Core::onFill(const Fill &f) {
  auto it = miss_.find(f.id);
  if (it == miss_.end() || (it->second.filled && it->second.k != MK::Evict)) {
    h_.fail(fmt("dcu: MLC answered req_id %llu, which is not outstanding", f.id));
    ++fill_release_;
    return;
  }
  Miss &m = it->second;
  if (idBank(f.id) != bankOf(m.line))   // CHECK (MA-34): an id's bank is its line's
    h_.fail(fmt("dcu: MLC answered req_id %llu for line %llx of bank %u", f.id, m.line, bankOf(m.line)));
  const uint64_t at = floorAt() - (c_.brk == "dcu-fill-early" ? 1 : 0);
  switch (m.k) {
  case MK::Evict:
    // MLC's acknowledgement: no fill buffer, the credit back at once, and
    // the entry free (CHECK: it names a writeback whose request has gone).
    ++fill_release_;
    if (!m.written || std::find(wbsend_.begin(), wbsend_.end(), f.id) != wbsend_.end())
      h_.fail(fmt("dcu: MLC acknowledged req_id %llu, a writeback not yet sent", f.id));
    if (c_.wb_ack_delay) wb_ack_due_.emplace(now_ + c_.wb_ack_delay, f.id);
    else wbAcked(f.id);
    return;
  case MK::WriteAck: {
    Miss w = std::move(m);
    miss_.erase(it);
    freeId(f.id);
    ++fill_release_;
    respond(at, rspFor(w.reqs.front()));
    for (size_t i = 1; i < w.reqs.size(); ++i) {   // merged behind it: look up again
      const unsigned b = bankOf(w.line);
      // Its entry credit went back when it merged; a store's data entry is
      // still held from its arrival.
      Req x = w.reqs[i];
      x.ent_gone = true;
      bq_[b].push_back(Acc{Acc::Look, now_, now_, w.line, x, 0, {}});
    }
    return;
  }
  case MK::RmwRead: {
    Miss w = std::move(m);
    miss_.erase(it);
    freeId(f.id);
    ++fill_release_;
    Line l = f.line;
    merge(l, w.reqs.front());
    stdLeave(bankOf(w.line));   // the partial store's write leaves with the merge
    install(w.line, l, false, false);
    hold(w.line);
    bq_[bankOf(w.line)].push_back(Acc{Acc::FillW, now_, now_, w.line, Req{}, ~0u, {}});
    // Write-through only: no port; its own bank's lowest free id (the
    // read's, just freed, at the latest).
    const unsigned wb_b = bankOf(w.line);
    unsigned id = ~0u;
    for (unsigned i = wb_b * c_.ids; i != (wb_b + 1) * c_.ids && id == ~0u; ++i)
      if (free_ids_.count(i)) id = i;
    if (id == ~0u) h_.fail(fmt("dcu: no free miss buffer id in bank %u for a write-through", wb_b));
    free_ids_.erase(id);
    for (auto &o : nf_)
      if (o && *o == id) o.reset();
    for (auto &o : pk_)
      if (o && *o == id) o.reset();
    miss_[id] = newMiss(MK::WriteAck, w.line, std::move(w.reqs), l);
    mlcReq(MlcOp::Write, w.line, &l, id, miss_[id].reqs.front().tid, now_);
    return;
  }
  default:
    break;
  }
  ++st_.fills;
  const bool want_own = m.k != MK::Fill;
  if (want_own && !f.own) {
    h_.fail(fmt("dcu: MLC answered the acquire of line %llx (req_id %llu) without ownership",
                m.line, f.id));
    return;
  }
  m.filled = m.fb = true;
  m.f_at = now_;
  // AcquirePerm's grant carries no data: the buffer starts from zeros and
  // its one full-line store covers every byte (part 3).
  Line l = m.k == MK::AcqPerm ? m.reqs.front().wdata : f.line;
  bool dirty = false;
  const unsigned b = bankOf(m.line);
  // Part 3: the fill buffer takes the stores ahead of the list's first load,
  // in order, one a cycle (the j-th merges at F+j+2, freeing its store-data
  // entry then); a store behind a load, and all after it, look up again
  // after the write (W). Anything needing ownership a shared fill did not
  // bring does too. dcu-st-mergeall, the control, merges every store.
  const bool all = c_.brk == "dcu-st-mergeall";
  size_t cut = 0;
  bool seen_load = false;
  for (; cut != m.reqs.size(); ++cut) {
    const Req &r = m.reqs[cut];
    if (r.op != Op::Read && !want_own) break;
    if (r.op == Op::Store) {
      // A recovered UE's load of the line, landed before this store and not
      // yet answered again, is a load ahead (MA rev 447); the control
      // ue-refetch-unordered merges the store anyway, and the CHECK refuses.
      const bool ue_ahead = ueOlder(m.line, r.seq);
      if (ue_ahead) h_.hit("dcu_st_merge_ue_wait");
      if ((seen_load || ue_ahead) && !all && !(ue_ahead && !seen_load && c_.brk == "ue-refetch-unordered")) {
        h_.hit("dcu_st_merge_behind");
        break;
      }
      if (ue_ahead) h_.fail(fmt("dcu: the fill of line %llx merged a store behind a recovered UE's load", m.line));
      if (m.k != MK::AcqPerm || cut) merge(l, r);
      ++m.kst;
      dirty = true;
      std_at_.emplace(now_ + m.kst + 1, b);
      // CHECK (part 3): a fill merges no store behind a load (a load never
      // sees a store MIU sent after it; dcu-st-mergeall, the control).
      if (seen_load) h_.fail(fmt("dcu: the fill of line %llx merged a store behind a load", m.line));
      h_.hit(seen_load ? "dcu_st_merge_behind" : "dcu_st_merge_ahead");
    } else {
      seen_load = true;
    }
  }
  h_.peak("dcu_fill_merge_max", m.kst);
  // CHECK (MA rev 401): a fill merges at most a merge list's stores
  // (CCV_DCU_FILL_MERGE_MAX), whose term bounds its ready, F+k+3, and so
  // its ccv_mlc_dcu_rsp credit (DI-107). dcu-fill-merge-uncapped, the
  // control, lets a full list take one more, refused here.
  if (m.kst > c_.merge)
    h_.fail(fmt("dcu: the fill of line %llx merged %llu stores, past the cap %llu (DI-107)", m.line, m.kst,
                c_.merge));
  // Answers: valid at F+4 with no store merged; else the encode follows the
  // last merge (F+k+3), so valid at F+k+5 (launch F+k+4), un-noticed.
  const uint64_t at_k = floorAt() + (m.kst ? m.kst + 1 : 0) - (c_.brk == "dcu-fill-early" ? 1 : 0);
  // The k-th merge frees its store-data entry at F + k + 1 (std_at_ above):
  // the last store's bytes are in the line then (MA-68).
  const uint64_t merged = m.kst ? now_ + m.kst + 1 : 0;
  size_t i = 0;
  for (; i != cut; ++i) {
    const Req &r = m.reqs[i];
    Rsp s = rspFor(r);
    s.fid = int(f.id);
    s.born = now_;
    ++m.owed;
    s.merged = merged;
    if (r.op == Op::Store) {   // merged: a late answer, hit 0, no data
      // store-answer-before-merge, the control, answers a merged store at
      // the floor, before the merges behind it: the launch CHECK refuses.
      respond(c_.brk == "store-answer-before-merge" ? floorAt() : at_k, s);
      continue;
    }
    if (fatalAt(m.line, "a fill's answer")) {   // withheld: never owed (MI-101)
      --m.owed;
      h_.withheld(r.req_id);
      continue;
    }
    s.data = true;
    s.line = l;
    s.mlc_miss = f.miss;
    s.own = r.op == Op::AtomRead && f.own;   // MA rev 458: the fill granted it
    if (r.op == Op::Read && !m.kst) refill(s, *ports_);
    else respond(at_k, s);
  }
  // What needed ownership a shared fill did not bring looks up again, in
  // order, after the fill's write (W).
  for (; i != m.reqs.size(); ++i) m.relook.push_back(m.reqs[i]);
  m.fl = l;
  m.fown = want_own;
  m.fdirty = dirty;
  hold(m.line);   // lookups of its line queued behind the write
  vpend_.push_back(f.id);
  h_.peak("dcu_fill_max", size_t(std::count_if(miss_.begin(), miss_.end(),
                                                [](const auto &x) { return x.second.fb; })));
}

/// F+1 (slice 2, part 1): the fill's way. Its line's own way if resident (an
/// upgrade), else the lowest invalid way, else the tree-PLRU victim,
/// skipping a way another fill reserves or a pending write holds. Reserved
/// until W and marked most recently used. A dirty victim is read first
/// (part 2), no earlier than F+3; the fill's write follows it.
bool Core::pickVictim(unsigned id) {
  Miss &m = miss_.at(id);
  Way *s = setOf(m.line);
  // In the RTL's form a way written this cycle (W) stays reserved: its
  // write is not yet in the fold table the snapshot reads (DI-43, MA rev
  // 184). dcu-fill-rsv-grant, the control, releases it, and the CHECK below
  // must catch the pick.
  const bool rf = c_.victim_at >= 2;
  auto wn = [&](const Way &x) {
    return rf && c_.brk != "dcu-fill-rsv-grant" &&
           std::count(wnow_.begin(), wnow_.end(), size_t(&x - l1_.data())) != 0;
  };
  auto free_way = [&](const Way &x) { return x.rsv < 0 && !wn(x) && !(x.valid && (held(x.line) || pinned(x.line))); };
  Way *w = find(m.line);
  if (w && w->rsv >= 0) w = nullptr;
  if (!w)
    for (unsigned k = 0; k != c_.ways && !w; ++k)
      if (!s[k].valid && s[k].rsv < 0) w = &s[k];
  bool plru = false;
  if (!w) {
    Way *v = &s[plruVictim(size_t(s - l1_.data()) / c_.ways)];
    if (free_way(*v)) {
      w = v;
      plru = true;
    } else {
      h_.hit("dcu_victim_skipped");
      h_.hit("dcu_plru_held");
      for (unsigned k = 0; k != c_.ways && !w; ++k)
        if (free_way(s[k])) w = &s[k];
    }
  }
  if (!w) {
    h_.hit("dcu_fill_victim_wait");
    if (!m.vnofree) m.vno_at = now_;
    m.vnofree = true;
    return false;
  }
  // CHECK (DI-43): no fill takes a way another fill writes now, whose line
  // the snapshot cannot see (two fills on one way, the first one's lost).
  if (rf && std::count(wnow_.begin(), wnow_.end(), size_t(w - l1_.data())))
    h_.fail(fmt("dcu: a fill of line %llx took way %llu, which a fill writes this cycle (DI-43)", m.line,
                unsigned(w - l1_.data()) % c_.ways));
  // DI-158 (MA rev 465): a slot pinned (or reserved) out waits for a way;
  // its wait, from its first pick that found none.
  if (m.vnofree) h_.peak("dcu_fill_pinout_wait_max", now_ - m.vno_at);
  if (!w->valid) h_.hit("dcu_victim_invalid");
  else if (plru) h_.hit("dcu_victim_plru");
  if (w->valid && w->pf && w->line != m.line) {   // MA-70
    h_.hit("dcu_pf_evicted_unused");
    pf_->onEvictUnused();
  }
  w->rsv = int(id);
  m.way = int(w - l1_.data());
  if (m.pf && c_.pf.insert_lru) {   // MA-70: a prefetch's line stays the set's next victim
    w->used = 0;
    h_.hit("dcu_pf_insert_lru");
  } else
  // Made most recently used: at once, or, in the RTL's form, from dcu_bctl's
  // flops a cycle on (seen two cycles after the pick).
  if (c_.victim_at >= 2) {
    w->used = ++tick_;
    touch_at_.emplace(now_ + 2, size_t(w - l1_.data()));   // after a hit's due the same cycle
  } else {
    touch(*w);
  }
  const unsigned b = bankOf(m.line);
  const uint64_t ready = m.f_at + 2 + c_.victim_at + (m.kst ? m.kst + 2 : 0);   // encode F+1, or F+k+3 (part 3)
  if (w->valid && w->line != m.line) {
    h_.hit("dcu_evict");
    ++st_.evicts;
    if (w->dirty) {
      h_.hit("dcu_evict_dirty");
      m.vdirty = true;
      m.vline = w->line;
      bq_[b].push_back(Acc{Acc::EvictR, now_, ready, w->line, Req{}, id, {}});
      bq_[b].back().vval = true;
    } else {
      h_.hit("dcu_evict_clean");
    }
  }
  bq_[b].push_back(Acc{Acc::FillW, now_, ready, m.line, Req{}, id, {}});
  bq_[b].back().vval = w->valid && w->line != m.line;
  if (m.vdirty) bq_[b].back().r0 = ready;
  // dcu-wb-early, the control: the fill's write ahead of its victim's read.
  if (c_.brk == "dcu-wb-early" && m.vdirty) std::swap(bq_[b][bq_[b].size() - 1], bq_[b][bq_[b].size() - 2]);
  return true;
}

/// The RTL's form (CCV_DCU_VICTIM_AT >= 2; DI-43, MA rev 184): after the
/// bank's access, so that this cycle's write (W) is known. One snapshot a
/// bank a cycle, to its oldest fill still without a way whose set is
/// outside the fold table's margin (a fill's fold write this cycle or
/// last); dcu-fill-nomargin, the control, ignores the margin.
///
/// MA rev 566 (DI-243): a fill never snapshots while an older fill that
/// still needs a way waits on its set, so an older fill only ever waits
/// behind older ones. Here that is the order itself (oldest first, and a
/// same-set waiter shares its older fill's margin), which the CHECK holds.
void Core::pickVictims() {
  std::vector<char> took(c_.banks, 0);
  std::vector<uint64_t> waiting;   // the sets of ready fills passed over this cycle
  for (size_t k = 0; k != vpend_.size();) {
    Miss &m = miss_.at(vpend_[k]);
    const unsigned b = bankOf(m.line);
    const uint64_t set = (m.line / kLineBytes) % c_.sets;
    if (m.f_at + c_.victim_at > now_) {
      ++k;
      continue;
    }
    if (took[b]) {
      waiting.push_back(set);
      ++k;
      continue;
    }
    if (c_.wp_bits && c_.brk != "dcu-fill-nomargin" && inMargin(m.line, now_)) {
      h_.hit("dcu_fill_snap_margin");
      waiting.push_back(set);
      ++k;
      continue;
    }
    if (std::find(waiting.begin(), waiting.end(), set) != waiting.end())
      h_.fail(fmt("dcu: fill of line %llx snapshotted past an older fill waiting on its set (MA rev 566)", m.line));
    took[b] = 1;
    const uint64_t wait = now_ - (m.f_at + c_.victim_at);
    if (!pickVictim(vpend_[k])) {
      waiting.push_back(set);
      ++k;
      continue;
    }
    if (wait) h_.hit("dcu_fill_snap_late");
    h_.peak("dcu_fill_snap_wait_max", wait);
    // CHECK (DI-43): the snapshot waits at most kSnapWait (unless a pick
    // found no free way, the model's own held lines, which the RTL has not).
    if (!m.vnofree && wait > kSnapWait)
      h_.fail(fmt("dcu: fill of line %llx waited %llu cycles for its victim snapshot, past %llu (DI-43)", m.line,
                  wait, kSnapWait));
    vpend_.erase(vpend_.begin() + long(k));
  }
}

/// W: the fill's line, tags and fold go into its reserved way together. A
/// dirty victim's entry becomes its writeback (part 2); requests that need
/// ownership the fill did not bring look up again now.
void Core::fillWrite(unsigned id) {
  Miss &m = miss_.at(id);
  Way &w = l1_[size_t(m.way)];
  // DI-185: a fill whose dirty victim's read was a UE never writes;
  // wb-ue-writes-fill, the control, writes it anyway (the unit test
  // ue-evict-read sees the victim's line replaced). Its writeback stays
  // unsent either way: dcu_wb holds the buffer.
  if (m.vue) m.vdirty = false;
  if (m.vue && c_.brk != "wb-ue-writes-fill") {
    // Withheld: the way keeps the victim, its reservation and the fill's
    // hold go, the writeback is never sent (its buffer stays held), and the
    // fill's answers still leave from its buffer; its merged requests look
    // up again, as after any fill.
    w.rsv = -1;
    unhold(m.line);
    m.written = true;
    m.vdirty = false;
    if (m.pf) {   // MA-70: a withheld prefetch is out of flight too (TI-998)
      --pf_out_[bankOf(m.line)];
      m.pf = false;
    }
    for (Req r : m.relook) {
      r.ent_gone = true;
      bq_[bankOf(m.line)].push_back(Acc{Acc::Look, now_, now_, m.line, r, 0, {}});
    }
    m.relook.clear();
    h_.hit("dcu_fill_write_withheld");
    maybeFree(id);
    return;
  }
  if (m.vdirty && !m.vread)
    h_.fail(fmt("dcu: the fill of line %llx wrote over dirty victim %llx before its read", m.line, m.vline));
  // CHECK (DI-158, MA rev 465 (b)): no pin names the line the fill writes
  // over (a parked answer's, a CE's re-read): the pick skipped pinned ways
  // and nothing parks on a reserved one. victim-hit-parks, the control,
  // parks such answers, and this (or the re-read's own CHECK) must fire.
  if (w.valid && w.line != m.line && pinned(w.line))
    h_.fail(fmt("dcu: the fill of line %llx wrote over line %llx, pinned for a parked answer's re-read (DI-158)",
                m.line, w.line));
  // DI-42: the fill's fold write, when it changes the way's entry (dcu_bctl
  // skips an unchanged one), opens the set's read-after-write margin.
  if (!w.fvalid || fold(w.line) != fold(m.line)) {
    auto &e = ftw_.try_emplace(size_t((m.line / kLineBytes) % c_.sets), ~0ull, ~0ull).first->second;
    e = {now_, e.first};
  }
  wnow_.push_back(size_t(m.way));
  w.valid = true;
  w.fvalid = true;
  w.fill_t = now_;
  w.flip = -1;   // a fill writes good check bits
  w.ecc_wr = false;
  w.line = m.line;
  w.data = m.fl;
  monTouch(w);
  w.owned = m.fown;
  w.dirty = m.fdirty;
  w.rsv = -1;
  w.pf = m.pf;   // MA-70
  // The prefetch is no longer in flight once written: its count goes back
  // and the entry stops being the bank's prefetch, even while it stays on
  // as the dirty victim's writeback (TI-998: an Evict entry still marked pf
  // was counted live on the victim's bank). dcu-pf-evict-keeps-pf, the
  // control, leaves the mark.
  if (m.pf) {
    --pf_out_[bankOf(m.line)];
    if (m.vdirty) h_.hit("dcu_pf_fill_dirty_victim");
    if (c_.brk != "dcu-pf-evict-keeps-pf") m.pf = false;
  }
  // Tag-stale marking (slice 2, part 1): a queued lookup whose tag result
  // named this way would read the fill's line under its old tag.
  for (Acc &x : bq_[bankOf(m.line)])
    if (x.k == Acc::Look && x.tway == m.way && x.line != m.line && !x.stale) {
      x.stale = true;
      h_.hit("dcu_tag_stale");
    }
  if (m.fdirty) h_.dirty(m.line, m.fl);
  unhold(m.line);
  m.written = true;
  h_.hit("dcu_fill_write");
  h_.hit("dcu_fill_write_wait", now_ - (m.f_at + 2 + c_.victim_at));
  const unsigned b = bankOf(m.line);
  for (Req r : m.relook) {
    r.ent_gone = true;   // its entry credit went back when it merged; its store data stays
    h_.hit("dcu_merge_relook");
    if (r.op == Op::Store) h_.hit("dcu_st_relook");
    bq_[b].push_back(Acc{Acc::Look, now_, now_, m.line, r, 0, {}});
  }
  m.relook.clear();
  if (m.vdirty) {
    m.k = MK::Evict;
    m.line = m.vline;
    wb_lines_.insert(m.vline);
    wbsend_.push_back(id);
  }
  maybeFree(id);
}

void Core::answered(unsigned id) {
  auto it = miss_.find(id);
  if (it == miss_.end() || !it->second.owed) {
    h_.fail(fmt("dcu: a fill answer for entry %llu, which owes none", id));
    return;
  }
  --it->second.owed;
  maybeFree(id);
}

/// A fill buffer frees once written and answered (its credit home); the
/// entry once its fill is written and answered, or, as a writeback, once
/// MLC has acknowledged it.
void Core::maybeFree(unsigned id) {
  auto it = miss_.find(id);
  Miss &m = it->second;
  if (m.fb && m.written && !m.owed) {
    m.fb = false;
    ++fill_release_;
    // The fill buffer's hold, its landing to its credit's release (DI-106:
    // the channel bound's DCU share), a dirty victim's apart.
    h_.peak(m.vdirty ? "dcu_fill_hold_dirty_max" : "dcu_fill_hold_max", now_ - m.f_at);
  }
  const bool done = m.k == MK::Evict ? m.acked && !m.fb : m.written && !m.fb;
  if (done) {
    miss_.erase(it);
    freeId(id);
  }
}

/// OA-23: a refill noticed leaves exactly CCV_LAT_FILL_NOTICE after its
/// notice's payload lands (valid at F+6), its slot and credit reserved when
/// the notice goes; it may slip never. Un-noticed, it goes at the floor,
/// valid at F+4, if it can (DI-4, MA rev 129).
void Core::refill(const Rsp &r, const Ports &p) {
  const uint64_t at = now_ + 1 + c_.lat_notice + (c_.brk == "late-refill" ? 1 : 0);
  const unsigned s = r.slot;
  const bool ok = c_.notice && p.ntc_can[s] && p.rsp_credits[s] > resv_[s] && !promise_at_.count({at, s}) &&
                  std::none_of(notices_.begin(), notices_.end(),
                               [&](const Out::Notice &n) { return n.slot == s; });
  if (!ok) {
    // Un-noticed: the floor, 2 cycles ahead of a noticed one.
    respond(floorAt() - (c_.brk == "dcu-fill-early" ? 1 : 0), r);
    return;
  }
  notices_.push_back({s, c_.brk == "notice-wrong-id" ? r.req_id ^ 1u : r.req_id, r.tid});
  promised_.emplace(at, r);
  promise_at_.insert({at, s});
  ++resv_[s];
  ++st_.notices;
  h_.hit("fill_notice");
}

// ---- ECC on a read hit (MA-28 (c), AR 401; CCV_DCU_ECC_INJECT) -------------
/// Every Nth read hit flips one stored data bit of its line, under the check
/// bits of the line as written (the knob that replaced MIU's
/// CCV_MIU_ECC_INJECT; the count is the DCU stub's). The read carries it to
/// MIU, which finds it by the syndrome and withholds the completion; DCU's
/// own syndrome, over the same words (the slot's read), finds it too:
/// it counts the CE and queues the corrected line's rewrite `gap` cycles on,
/// a bank write like a store's RMW. It does not hold the line: a read before
/// the rewrite finds the same bit and is corrected the same way, so nothing
/// waits on it, and a rewrite whose line has left (a fill wrote good bits)
/// is dropped. The check bits are the block's: dcu-ecc-recode, the
/// control, codes the bad line, so MIU's syndrome is zero and the oracle
/// must catch the bad data.
int Core::eccOnHit(Way &w, const Req &r) {
  if (c_.ecc_every && w.flip < 0 && ++ecc_hits_ % c_.ecc_every == 0)
    w.flip = int((ecc_hits_ / c_.ecc_every * 67) % (kLineBytes * 8));
  if (w.flip < 0) return -1;
  ++st_.ce;
  h_.hit("dcu_ce");
  if (!w.ecc_wr) {
    if (fix_.size() >= 2 && c_.brk != "ce-rewrite-unbounded") {
      // dcu_fix holds one rewrite and one pending: this CE is counted and
      // not rewritten; the line is corrected again on its next read.
      ++st_.ce_full;
      h_.hit("ce_rewrite_full");
    } else {
      w.ecc_wr = true;
      fix_.push_back(r.pa);
      if (fix_.size() > 2) h_.fail(fmt("dcu: %zu CE rewrites held, dcu_fix holds 2", fix_.size()));
      if (fix_.size() == 1) fixStart(now_ + kFixStart);
    }
  }
  return w.flip;
}

/// dcu_fix's front rewrite asks its bank for the read.
void Core::fixStart(uint64_t ready) {
  const uint64_t l = fix_.front();
  bq_[bankOf(l)].push_back(Acc{Acc::EccR, now_, ready, l, Req{}, 0, {}});
}

/// The front rewrite is written (or moot): the pending one starts.
void Core::fixDone() {
  if (fix_.empty()) {
    h_.fail("dcu: a CE rewrite finished that dcu_fix did not hold");
    return;
  }
  fix_.pop_front();
  if (!fix_.empty()) fixStart(now_ + 1);
}

// ---- machine errors (AR 370, MA-19; the stub's injection, CCV_DCU_UE_INJECT) --

/// CCV_DCU_UE_FATAL_AT (MI-100, MI-101, MA rev 349): the first read hit or
/// fill answer at or after the cycle is a core-fatal UE, withheld, once,
/// even after an earlier UE (to show MIU answers a kill once).
bool Core::fatalAt(uint64_t line, const char *where) {
  if (!c_.ue_fatal_at || ue_at_fired_ || now_ < c_.ue_fatal_at) return false;
  ue_at_fired_ = true;
  ue_raised_ = true;
  h_.hit("ue_fatal");
  h_.hit("dcu_ue_fatal_at");
  h_.fatal();
  std::fprintf(stderr, "UE dcu: core-fatal at cycle %llu (CCV_DCU_UE_FATAL_AT) on %s, line %llx\n",
               (unsigned long long)now_, where, (unsigned long long)line);
  return true;
}

/// Every Nth read hit is a double-bit error at the array row the line
/// occupies (its set and way). A clean line at a row the track table does
/// not hold, with room in it, is recovered: the row recorded, the line
/// invalidated, the read refetched as a miss (1). A dirty line, a second UE
/// at a recorded row, or a full table is core-fatal (2): ue rises on
/// ccv_dcu_cru_err. Controls: ue-no-track, ue-dirty-recover.
int Core::ueOnHit(Way &w) {
  if (fatalAt(w.line, "a read hit")) return 2;   // MI-100
  if (ue_raised_) return 0;
  const bool aimed = c_.ue_line_set && !ue_line_done_ && w.line == c_.ue_line && now_ >= c_.ue_line_at;
  const bool every = c_.ue_every && !(++ue_hits_ % c_.ue_every);
  if (!aimed && !every) return 0;
  if (aimed) {
    ue_line_done_ = true;
    h_.hit("ue_line_aimed");
  }
  const uint64_t loc = uint64_t(&w - l1_.data());
  const bool hard = std::find(ue_loc_.begin(), ue_loc_.end(), loc) != ue_loc_.end();
  const bool full = ue_loc_.size() >= c_.ue_track;
  if ((!w.dirty || c_.brk == "ue-dirty-recover") &&
      (c_.brk == "ue-no-track" || (!hard && !full))) {
    if (c_.brk != "ue-no-track") ue_loc_.push_back(loc);
    w.valid = false;
    w.fvalid = false;
    monTouch(w);
    h_.hit("ue_recover");
    return 1;
  }
  ue_raised_ = true;
  h_.hit("ue_fatal");
  h_.fatal();
  std::fprintf(stderr, "UE dcu: core-fatal at set %llu way %llu (%s), line %llx\n",
               (unsigned long long)(loc / c_.ways), (unsigned long long)(loc % c_.ways),
               w.dirty ? "dirty" : hard ? "a recorded location" : "table full",
               (unsigned long long)w.line);
  return 2;
}

// ---- probes (slice 2, part 4) -------------------------------------------------

/// A probe checks the miss buffers before its lookup: an entry sent and not
/// filled acks at once (DCU does not hold the line; waiting could deadlock
/// against an MLC holding the grant for the ack); one filled and not written,
/// or a reserved dirty victim, waits for the fill's write; one in writeback
/// acks with no data, since the writeback carries the line, unless the
/// writeback has not launched: then the probe takes the line from its
/// buffer with the data, and the writeback is cancelled, so the line reaches
/// MLC once (AR-409, DCU tab rev 108; dcu-prb-double, the control, sends it
/// too). Its buffer and entry free when the ack launches, and misses to the
/// line wait until then. Else it looks up, a queue entry of its bank.
void Core::probeStart(unsigned id) {
  PrbBuf &x = prb_.at(id);
  const uint64_t pa = x.p.pa;
  for (const auto &m : miss_) {
    if (m.second.line != pa) continue;
    if (m.second.k == MK::Evict) {
      auto q = std::find(wbsend_.begin(), wbsend_.end(), m.first);
      if (q != wbsend_.end()) {
        if (c_.brk != "dcu-prb-double") wbsend_.erase(q);
        Miss &w = miss_.at(m.first);
        w.pcancel = true;
        x.dirty = x.wb = true;
        x.wbid = int(m.first);
        x.ack.data = true;
        x.ack.line = w.wb;
        h_.clean(pa);   // its line leaves with the ack
        h_.hit("dcu_prb_wb_cancel");
      }
      return probeDone(id, "dcu_prb_ack_wb");
    }
    if (m.second.filled && !m.second.written) {
      x.s = PrbBuf::WaitW;
      x.wfid = int(m.first);
      h_.hit("dcu_prb_wait_fill");
      return;
    }
    return probeDone(id, "dcu_prb_ack_sent");
  }
  if (const Way *w = find(pa))
    if (w->rsv >= 0 && w->dirty && miss_.count(unsigned(w->rsv)) && miss_.at(unsigned(w->rsv)).line != pa) {
      x.s = PrbBuf::WaitW;
      x.wfid = w->rsv;
      h_.hit("dcu_prb_wait_fill");
      return;
    }
  x.s = PrbBuf::Queued;
  const unsigned b = bankOf(pa);
  for (const Acc &a : bq_[b])
    if (a.line == pa && storeLike(a)) {
      h_.hit("dcu_prb_wait_store");
      break;
    }
  bq_[b].push_back(Acc{Acc::Prb, now_, now_ + 1, pa, Req{}, id, {}});
}

/// The probe's lookup (the tag RF's read-modify-write) and its outcome:
/// absent, ack; invalidate, the way invalid (fold valid and dirty cleared);
/// downgrade, an owned line shared; a dirty line's data read into a
/// writeback buffer and carried by the ack. Lookups that named its way are
/// tag-stale (part 1's rule).
void Core::probeServe(unsigned id) {
  PrbBuf &x = prb_.at(id);
  const uint64_t pa = x.p.pa;
  // CHECK (part 4): no acked store is lost to a probe (dcu-prb-nostore).
  if (stp_.count(pa)) h_.fail(fmt("dcu: probe %llu read line %llx before an acked store's write", id, pa));
  Way *w = find(pa);
  if (!w) return probeDone(id, x.p.inval ? "dcu_prb_inval_absent" : "dcu_prb_down_absent");
  const bool dirty = w->dirty;
  if (dirty) {
    x.dirty = true;
    x.wb = true;
    ++wb_used_;
    h_.peak("dcu_wb_max", wb_used_);
    h_.hit("dcu_prb_data_read");
    if (w->flip >= 0) h_.hit("dcu_prb_read_ce");
    if (c_.brk != "dcu-prb-nodirty") {
      x.ack.data = true;
      x.ack.line = w->data;
    }
    h_.clean(pa);   // its line leaves with the ack
  }
  const char *bin;
  if (x.p.inval) {
    bin = dirty ? "dcu_prb_inval_dirty" : w->owned ? "dcu_prb_inval_owned" : "dcu_prb_inval_shared";
    w->valid = w->owned = w->dirty = false;
    if (c_.brk != "dcu-prb-stale") w->fvalid = false;
    monTouch(*w);   // a recall or invalidate; a downgrade changes no data
  } else {
    bin = dirty ? "dcu_prb_down_dirty" : w->owned ? "dcu_prb_down_owned" : "dcu_prb_down_shared";
    w->owned = w->dirty = false;
  }
  const int way = int(w - l1_.data());
  for (Acc &a : bq_[bankOf(pa)])
    if (a.k == Acc::Look && a.tway == way && !a.stale) {
      a.stale = true;
      h_.hit("dcu_tag_stale");
      h_.hit("dcu_prb_relook");
    }
  probeDone(id, bin);
}

void Core::probeDone(unsigned id, const char *bin) {
  PrbBuf &x = prb_.at(id);
  x.s = PrbBuf::Done;
  x.ack.id = id;
  h_.hit(bin);
  prb_done_.push_back(id);
}

// ---- the cycle ----------------------------------------------------------------

Out Core::cycle(uint64_t t, const std::vector<Req> &in, const std::optional<Fill> &fill,
                const Ports &p, const std::optional<Probe> &prb) {
  now_ = t;
  ports_ = &p;
  notices_.clear();
  Out o;
  // rau_dcu_clr (PF-64): the freed contexts' entries, valid and trig.
  // Applied in monCycle, where the RTL's flops take it.
  if (p.mon_clr) h_.hit("dcu_mon_clr");
  // Hits' PLRU touches due now (D + 3), before this cycle's victim picks.
  for (auto it = touch_at_.begin(); it != touch_at_.end() && it->first <= now_; it = touch_at_.erase(it))
    plruTouchWay(it->second);
  // Merged stores' store-data entries free at their merge (part 3).
  for (auto it = std_at_.begin(); it != std_at_.end() && it->first <= now_; it = std_at_.erase(it))
    stdLeave(it->second);
  // dcu_fix's front rewrite leaves (MA rev 498 (1)(e)), before this
  // cycle's reads find a CE: a CE found in the leave cycle takes its room.
  if (fix_leave_ && fix_leave_ <= now_) {
    fix_leave_ = 0;
    fixDone();
  }
  fill_release_ = 0;
  // Victims for the fills that landed before now (F+1), oldest first; a
  // fill whose set has no free way waits in its buffer (its credit held).
  wnow_.clear();
  if (c_.victim_at < 2)
    for (size_t k = 0; k != vpend_.size();) {
      if (miss_.at(vpend_[k]).f_at + c_.victim_at <= now_ && pickVictim(vpend_[k])) vpend_.erase(vpend_.begin() + long(k));
      else ++k;
    }
  while (!wb_ack_due_.empty() && wb_ack_due_.begin()->first <= now_) {
    wbAcked(wb_ack_due_.begin()->second);
    wb_ack_due_.erase(wb_ack_due_.begin());
  }
  if (fill) { fill_at_ = now_; onFill(*fill); }
  // Probes (part 4): a landed one takes its buffer; those waiting on a
  // fill's write look again once it is done.
  if (prb) {
    if (prb_.count(prb->id) || prb_.size() >= kPrbBufs)
      h_.fail(fmt("dcu: probe req_id %llu landed with no free buffer", prb->id));
    else {
      prb_[prb->id].p = *prb;
      h_.hit(prb->inval ? "dcu_prb_inval" : "dcu_prb_down");
      probeStart(prb->id);
    }
  }
  for (auto &x : prb_)
    if (x.second.s == PrbBuf::WaitW) {
      auto it = miss_.find(unsigned(x.second.wfid));
      if (it == miss_.end() || it->second.written) probeStart(x.first);
    }
  retryWaits();
  // dcu_fill_bufs_full (MA-34, DI-58): cycles every fill buffer was held,
  // so MLC could send no fill; the recheck of 4 buffers under gtw reads it.
  if (size_t(std::count_if(miss_.begin(), miss_.end(), [](const auto &x) { return x.second.fb; })) >= c_.fills)
    h_.hit("dcu_fill_bufs_full");
  // dcu_wb_full (DI-21): cycles a victim read waited for a writeback buffer.
  if (wb_used_ >= c_.wb) {
    bool waits = false;
    for (const auto &q : bq_)
      for (const Acc &x : q) waits |= x.k == Acc::EvictR && x.ready <= now_;
    if (waits) h_.hit("dcu_wb_full");
  }
  for (const Req &r : in) arrive(r, t);
  schedule();
  if (c_.victim_at >= 2) pickVictims();
  pfTrainDrain();
  if (pf_ && c_.pf.en) pfTick();   // MA-70 (EN, PF_CTRL[0], may clear while pf_ is held)
  // ccv_dcu_mlc_req, one a cycle (slice 2, part 2): writebacks first,
  // oldest first, each on its fill's entry (it frees a writeback buffer, so
  // lets a fill write); then misses. drop-writeback (dcu-wb-drop), the
  // control, never sends a dirty victim's line.
  if (p.mlc_can && !wbsend_.empty()) {
    const unsigned id = wbsend_.front();
    wbsend_.pop_front();
    // CHECK (part 4): a writeback a probe took is never sent too
    // (dcu-prb-double; its entry may have freed with the probe's ack).
    auto mi = miss_.find(id);
    if (mi == miss_.end() || mi->second.pcancel)
      h_.fail(fmt("dcu: writeback of entry %llu sent after a probe took it", id));
    if (mi != miss_.end()) {
      Miss &m = mi->second;
      --wb_used_;
      h_.clean(m.line);
      if (c_.brk == "drop-writeback" || c_.brk == "dcu-wb-drop") {
        wb_lines_.erase(m.line);
        m.acked = true;
        maybeFree(id);
      } else {
        MlcReq q;
        q.id = id;
        q.pa = m.line;
        q.op = MlcOp::Write;
        q.data = true;
        q.line = m.wb;
        o.mlc = q;
        h_.hit("dcu_wb_sent");
      }
    }
  } else if (p.mlc_can) {
    // The oldest unsent miss, its valid no earlier than D2 + 2 (H+6 for a
    // lookup's own D2): offered from its bank's head flops the cycle after
    // its allocation, never straight from D2 (DI-66, MA rev 227). A bank
    // whose miss launched last cycle is passed over now (dcu_mpick: a bank
    // learns of its send a cycle on, its head picked a cycle ahead; DI-65),
    // as DI-35's retry grant passes over the bank it granted.
    // Oldest D2 first, ties (one D2, two banks) to the lowest bank (DI-64).
    auto pass = [&](const MlcReq &q) { return mlc_last_t_ + 1 == t && bankOf(q.pa) == mlc_last_bank_; };
    auto it = to_mlc_.end();
    for (auto j = to_mlc_.begin(); j != to_mlc_.end(); ++j) {
      if (j->first + 1 >= t || pass(j->second)) continue;
      if (it == to_mlc_.end() || j->first < it->first ||
          (j->first == it->first && bankOf(j->second.pa) < bankOf(it->second.pa)))
        it = j;
    }
    if (it != to_mlc_.end()) {
      if (std::any_of(to_mlc_.begin(), to_mlc_.end(), [&](const auto &q) {
            return q.first < it->first && pass(q.second); }))
        h_.hit("dcu_mpick_pass");
      if (it->first + 2 == t) h_.hit("dcu_mlc_earliest");
      // dcu_mpick's stamp is 10 bits, taken at D2 and compared modulo
      // (DI-64, DCU tab rev 150): a miss picked past half the range would
      // order wrongly in the RTL, so the bin counts any (dcu_mpick_alias).
      if (t - it->first > 512) h_.hit("dcu_mpick_alias");
      o.mlc = it->second;
      mlc_last_t_ = t;
      mlc_last_bank_ = bankOf(it->second.pa);
      to_mlc_.erase(it);
    } else if (!to_mlc_.empty() && to_mlc_.front().first + 1 < t) {
      h_.hit("dcu_mpick_pass");
    }
    // MA-70: a prefetch only when no miss is ready, oldest first.
    if (!o.mlc && pf_ && !pf_mlc_.empty() && pf_mlc_.front().first + 1 < t && !pass(pf_mlc_.front().second)) {
      o.mlc = pf_mlc_.front().second;
      mlc_last_t_ = t;
      mlc_last_bank_ = bankOf(o.mlc->pa);
      pf_mlc_.pop_front();
      h_.hit("dcu_pf_sent");
    }
  }
  // Probe acks, one a cycle, in the order their probes finished; the
  // payload's launch frees the buffer, its credit and a writeback buffer.
  if (!prb_done_.empty() && p.prb_can) {
    const unsigned id = prb_done_.front();
    prb_done_.pop_front();
    PrbBuf &x = prb_.at(id);
    if (x.dirty != x.ack.data)
      h_.fail(fmt("dcu: probe %llu acked ", id) + (x.ack.data ? "with data for a clean line" : "without data for a dirty line"));
    if (x.wb) --wb_used_;
    if (x.wbid >= 0 && miss_.count(unsigned(x.wbid))) {   // the cancelled writeback's entry
      Miss &w = miss_.at(unsigned(x.wbid));
      wb_lines_.erase(w.line);
      w.acked = true;
      maybeFree(unsigned(x.wbid));
    }
    o.prb_ack = x.ack;
    prb_.erase(id);
  }
  // Responses: promised refills first (a promise never slips), then those
  // due now, then those owed, one a slot a cycle.
  std::array<bool, kSlots> used{};
  std::array<unsigned, kSlots> cr = p.rsp_credits;
  for (auto it = promised_.begin(); it != promised_.end() && it->first <= t;) {
    const unsigned s = it->second.slot;
    if (it->first < t || !p.rsp_can[s] || used[s]) {
      h_.fail(fmt("dcu: the refill promised on slot %llu at cycle %llu cannot launch", s, it->first));
    } else {
      o.rsps.push_back(it->second);
      used[s] = true;
      --cr[s];
    }
    --resv_[s];
    promise_at_.erase({it->first, s});
    it = promised_.erase(it);
  }
  for (auto it = timed_.begin(); it != timed_.end() && it->first <= t; it = timed_.erase(it)) {
    late_.push_back(it->second);
    late_.back().rd = t;
  }
  // Contracted answers (and the miss path's) on their own slot first; then
  // late bank answers, lowest bank first, each on the lowest free slot. One
  // that finds none keeps its word and holds its bank (slice 1, response
  // slots): the bank takes no access next cycle.
  // Slice 2, part 1's order for the late ones: a bank's late answer that
  // has waited CCV_DCU_BANK_AGE, then fill answers oldest first, then the
  // banks' other late answers, lowest bank first. Fill answers, like bank
  // ones, take any free slot.
  auto rank = [&](const Rsp &x) {
    if (x.bank < 0 && x.fid < 0) return 0;
    if (x.bank >= 0 && t - x.born >= c_.age) return 1;
    return x.fid >= 0 ? 2 : 3;
  };
  std::stable_sort(late_.begin(), late_.end(), [&](const Rsp &x, const Rsp &y) {
    const int a = rank(x), b = rank(y);
    if (a != b) return a < b;
    if (a == 2) return x.born < y.born;
    if (a == 3 || a == 1) return x.bank < y.bank;
    return false;
  });
  // The response park (MA-66, MA rev 408): a bank answer that finds no
  // slot leaves its line as a descriptor in one of `park` shared entries
  // and frees its bank; it re-reads its bank in schedule() (parkReread).
  // Its line is pinned until then (pinned()), so the re-read finds
  // what the first read did (the CHECK; dcu-no-pin, the control, pins
  // nothing). dcu-no-park, the control, never parks: a late answer holds
  // its bank, and a fill behind it misses DI-37's bound.
  unsigned parked = 0;
  for (const Rsp &x : late_) parked += x.parked;
  // What the pins hold back this cycle (MA rev 408 asks the drain terms):
  // a store, a probe, a fill of the line, a fill over it (its victim).
  for (const Rsp &x : late_) {
    if (!x.parked || c_.brk == "dcu-no-pin") continue;
    for (const Acc &a : bq_[unsigned(x.bank)]) {
      if (a.line == x.pa && storeLike(a)) h_.hit("dcu_pin_wait_store");
      if (a.line == x.pa && a.k == Acc::Prb) h_.hit("dcu_pin_wait_prb");
      if (a.k == Acc::FillW && a.fb != ~0u) {
        auto mi = miss_.find(a.fb);
        if (a.line == x.pa || (mi != miss_.end() && mi->second.way == x.way)) h_.hit("dcu_pin_wait_fill");
      }
    }
  }
  // Late answers in rank order take the free slots in order, the k-th the
  // k-th, and each slot's credit is checked after the choice (DI-148, MA
  // rev 456): a bank answer on a slot without a credit beyond the
  // promises finds none (it parks); a fill answer goes only if its slot
  // and every free slot before it have one, so a buffer's answers stay in
  // order. A slot so chosen is spent either way.
  bool fill_short = false;  // a free slot handed out lacked a credit
  std::array<bool, kSlots> spent{};
  std::array<bool, kSlots> kres{};
  {
    kres_.erase(kres_.begin(), kres_.lower_bound(t));
    auto ki = kres_.find(t);
    if (ki != kres_.end()) {
      kres = ki->second;
      kres_.erase(ki);
    }
  }
  for (auto it = late_.begin(); it != late_.end();) {
    if (it->parked) {   // a descriptor: it leaves by its re-read (above)
      ++it;
      continue;
    }
    int s = -1;
    bool short_cr = false;
    if (it->bank < 0 && it->fid < 0) {
      if (!used[it->slot] && p.rsp_can[it->slot] && cr[it->slot] > resv_[it->slot]) s = int(it->slot);
    } else {
      int k = -1;
      for (unsigned j = 0; j != kSlots && k < 0; ++j)
        if (!used[j] && !spent[j] && !kres[j] && p.rsp_can[j]) k = int(j);
      if (k >= 0) {
        spent[unsigned(k)] = true;
        const bool ok = cr[unsigned(k)] > resv_[unsigned(k)];
        fill_short |= !ok;
        if (ok && !(it->fid >= 0 && fill_short)) s = k;
        else short_cr = true;
      }
    }
    if (short_cr) h_.hit("dcu_rsp_credit_short");
    if (s >= 0) {
      if ((it->bank >= 0 || it->fid >= 0) && t - it->born >= c_.park_w) h_.hit("dcu_rsp_late_ge_w");
      if (it->bank >= 0 || it->fid >= 0) rsCheck(t - it->rd, it->fid >= 0);
      it->slot = unsigned(s);
      o.rsps.push_back(*it);
      used[s] = true;
      --cr[s];
      it = late_.erase(it);
    } else {
      ++st_.rsp_credit_wait;
      h_.hit("dcu_rsp_wait");
      // Why (MA-66): every slot it may take already launched this cycle,
      // or a free one's channel cannot take it (rsp_can), or its credits
      // are spent or reserved for promised refills.
      {
        bool any_free = false, any_can = false;
        for (unsigned k = 0; k != kSlots; ++k) {
          if ((it->bank < 0 && it->fid < 0) && k != it->slot) continue;
          if (used[k] || ((it->bank >= 0 || it->fid >= 0) && kres[k])) continue;
          any_free = true;
          any_can |= p.rsp_can[k];
        }
        h_.hit(!any_free ? "dcu_rsp_wait_slots" : !any_can ? "dcu_rsp_wait_can" : "dcu_rsp_wait_credit");
        h_.peak("dcu_rsp_wait_max", t - it->born);
      }
      if (it->fid >= 0) h_.hit("dcu_fill_rsp_wait");
      if (it->bank >= 0 && !it->parked && it->way >= 0 && c_.brk != "dcu-no-park" && it->has_rq && victimHit(*it)) {
        // DI-158, MA rev 465 (b): its way is a fill's victim (or written
        // since its read): it never parks, as its re-read would find the
        // fill's line; it looks up again, its entry credit with it.
        h_.hit("dcu_np_relook");
        npRelook(*it, it->ent >= 0);   // a late answer's credit (MA rev 411 (a)) goes with it
        it = late_.erase(it);
        continue;
      }
      if (it->bank >= 0 && !it->parked && it->way >= 0 && c_.brk != "dcu-no-park") {
        if (parked < c_.park) {
          it->parked = true;
          it->lst = true;
          ++parked;
          h_.hit("dcu_rsp_parked");
          h_.peak("dcu_park_max", parked);
        } else if (c_.park) {
          h_.fail(fmt("dcu: the response park is full (%llu entries): a late answer holds its bank (MA rev 408: never full)", c_.park));
        }
      }
      if (it->bank >= 0 && !it->parked) {
        h_.hit("dcu_late_holds_bank");
        for (Acc &x : bq_[unsigned(it->bank)])
          if (x.k == Acc::FillW) {
            x.late = true;
            if (t >= x.ready + kFillHold) h_.peak("dcu_fill_wait_late_max", t - x.ready);
          }
        bfree_[unsigned(it->bank)] = std::max(bfree_[unsigned(it->bank)], t + 1);
      }
      ++it;
    }
  }
  // The slot-guarantee level (MA rev 406): high while a late answer has
  // waited W since its bank read (rd, MA rev 416: the bank queue before
  // the read is its own term, which no slot yield drains); dcu-no-yield,
  // the control, never raises it.
  {
    uint64_t oldest = 0, oldest_fill = 0, oldest_other = 0;
    for (const Rsp &x : late_)
      if (x.bank >= 0 || x.fid >= 0 || x.parked) {
        oldest = std::max(oldest, t - x.rd);   // from the read (MA rev 416); a fill answer's from launch-ready (rev 420)
        (x.fid >= 0 ? oldest_fill : oldest_other) = std::max(x.fid >= 0 ? oldest_fill : oldest_other, t - x.rd);
      }
    rsCheck(oldest_fill, true);
    rsCheck(oldest_other, false);
    // A fill answer raises the level at W_f, a parked or bank one at W.
    const bool lvl = oldest_fill >= c_.park_w_fill || oldest_other >= c_.park_w;
    o.slot_guarantee = lvl && c_.brk != "dcu-no-yield";
    if (c_.sg_force_p) {
      o.slot_guarantee = o.slot_guarantee || sg_force_n_ < c_.sg_force_h;
      sg_force_n_ = (sg_force_n_ + 1) % c_.sg_force_p;
    }
    if (lvl) h_.hit("dcu_rsp_wait_ge_w");
    if (o.slot_guarantee) h_.hit("dcu_slot_guarantee");
  }
  // A late answer's held entry credit goes back at its launch (MA rev 411 (a)).
  for (const Rsp &r : o.rsps)
    if (r.ent >= 0) entLeaveAt(unsigned(r.ent), t);
  // CHECK (MA-68, AR 505: bar.arrive is a CTA-scope release fence): a fill's
  // answer, a merged store's included and a W_f wait's, launches only after
  // the fill buffer took its last merged store, so a store is answered once
  // its bytes are in the line and a load from that fill reads them
  // (store-answer-before-merge, the control).
  for (const Rsp &r : o.rsps)
    if (r.merged && t <= r.merged)
      h_.fail(fmt("dcu: a fill's answer (req_id %llu) launched at %llu, before its last merge at %llu (MA-68)",
                  r.req_id, t, r.merged));
  // Fill answers that launched: their entries owe one fewer.
  // CHECKs (part 4): a recovered UE's second answer comes from a fill, and
  // comes (within kUeAnswerBound cycles).
  for (const Rsp &r : o.rsps) {
    if (r.ue_first) continue;
    // By req_id alone, as MIU matches (a late second answer launches on
    // slot 0, MA-33's retry port, not its request's slot).
    auto it = ue_open_.begin();
    while (it != ue_open_.end() && it->first.second != r.req_id) ++it;
    if (it == ue_open_.end() || it->second == t) continue;
    // MA rev 447 (DI-139): or a hit on a line a fill wrote after the UE.
    const auto key = ue_lkey_.at(it->first);
    const bool refilled = r.fid < 0 && r.hit && r.way >= 0 && l1_[size_t(r.way)].line == key.first &&
                          l1_[size_t(r.way)].fill_t > it->second;
    if (r.fid < 0 && !refilled)
      h_.fail(fmt("dcu: a recovered UE's second answer (req_id %llu) is neither a fill's nor a refilled line's hit",
                  r.req_id));
    if (refilled) h_.hit("ue_second_refilled_hit");
    auto lo = ue_lopen_.equal_range(key.first);   // the load is read: its line's order goes on
    for (auto li = lo.first; li != lo.second; ++li)
      if (li->second == key.second) {
        ue_lopen_.erase(li);
        break;
      }
    ue_lkey_.erase(it->first);
    ue_open_.erase(it);
  }
  for (const auto &u : ue_open_)
    if (t - u.second == kUeAnswerBound)
      h_.fail(fmt("dcu: a recovered UE (req_id %llu) has no second answer after %llu cycles", u.first.second,
                  kUeAnswerBound));
  // CHECK (slice 2, part 1): no fill answer's valid reaches MIU before
  // F+4, so none launches before F+3 (dcu-fill-early, the control).
  for (const Rsp &r : o.rsps)
    if (r.fid >= 0) {
      if (t + 1 < r.born + c_.lat_notice)
        h_.fail(fmt("dcu: a fill answer launched at F+%llu", t - r.born));
      answered(unsigned(r.fid));
    }
  o.notices = notices_;
  // MA-25's credit returns: at most one of each a bank a cycle.
  while (!ent_due_.empty() && ent_due_.begin()->first <= t) {
    entLeave(ent_due_.begin()->second);
    ent_due_.erase(ent_due_.begin());
  }
  for (unsigned b = 0; b != c_.banks; ++b) {
    h_.peak("dcu_ent_owed_max", ent_owed_[b]);   // dcu_bctl's owed counter (MA's DI-26 answer)
    if (ent_owed_[b]) { --ent_owed_[b]; o.ent_ret |= uint8_t(1u << b); h_.hit("dcu_ent_ret"); }
    if (std_owed_[b]) { --std_owed_[b]; o.std_ret |= uint8_t(1u << b); h_.hit("dcu_std_ret"); }
    // The queue's bounds, which MIU's credits keep (MA-25).
    size_t looks = ent_used_[b];
    if (looks >= c_.qdepth) { ++st_.at_qdepth; h_.hit("dcu_at_qdepth"); }
    if (std_used_[b] >= c_.stdata) { ++st_.at_stdata; h_.hit("dcu_at_stdata"); }
    // Refused once per admission past a bound, as the stub does, not every
    // cycle the bank stays over.
    const bool rose = looks > seen_ent_[b] || std_used_[b] > seen_std_[b];
    seen_ent_[b] = looks;
    seen_std_[b] = std_used_[b];
    if (rose && (looks > c_.qdepth || std_used_[b] > c_.stdata)) {
      if (c_.credits_strict)
        h_.fail(fmt("dcu: bank %llu holds %llu lookup entries and %llu store-data entries, past its credits (MA-25)",
                    b, looks, std_used_[b]));
      else
        h_.hit("dcu_queue_over");
    }
    h_.peak("dcu_qpeak", looks);
    h_.peak("dcu_stpeak", std_used_[b]);
  }
  if (ue_raised_ && !ue_sent_) {
    o.ue_raise = true;
    ue_sent_ = true;
    if (ue_merge_ack_ >= 0) {   // WA-24 (23): the store's ack to the ue
      const int64_t gap = int64_t(now_) - ue_merge_ack_;
      if (gap >= 0) h_.peak("dcu_ue_ack_gap_max", uint64_t(gap));
      else h_.hit("dcu_ue_merge_before_ack");
      std::fprintf(stderr, "UE dcu: the store's ack to ccv_dcu_cru_err's ue, %lld cycles\n", (long long)gap);
    }
  }
  if (!busy()) {
    ++st_.idle;
    h_.hit("dcu_idle_cycles");
  }
  o.fill_release = fill_release_;
  pfClrEdge();
  o.mwake = monCycle();
  nfNext();
  tp_mask_ = tpEvents(in, fill, prb, o) & ~tp_kill_;
  return o;
}

/// dcu_btag's prefetch-bit clear (DI-232 (3), MA rev 559: the model drops
/// exactly the clears the RTL drops), its flops one for one. A demand hit
/// clears its way's bit at its bank access (D0, serveLook); btag captures
/// the clear at D2, so it is judged here at D0 + 2, against the fills whose
/// W (their bank access, fillWrite) is then. At D2: a fill writing the hit
/// way wins (its bit stands); else, while the bank's hold (kb_q) is set,
/// the clear is lost and the line keeps its bit (dcu_pf_clr_lost); else it
/// is captured and pends. A pending clear writes in the first cycle no
/// fill writes the bank, or merges into a fill to its set; while it pends,
/// a fill W to another set of the bank sets the hold for the next cycle
/// (dcu_pf_clr_held). A bank access holds its bank two cycles (claim), so
/// no second D2 comes in the cycle after a capture or a fill's W: with no
/// writer on btag's write port (state changes; none in the model or
/// dcu_bctl yet, and its writes join the hold when they come) no clear is
/// lost, and the bin stays 0 (pf-clr-drop, dcu_test).
void Core::pfClrEdge() {
  if (pfcap_.empty() && std::none_of(pfc_.begin(), pfc_.end(), [](const PfClr &p) { return p.v || p.kb; })) return;
  for (unsigned b = 0; b != c_.banks; ++b) {
    PfClr &p = pfc_[b];
    std::vector<size_t> fs;   // the sets a fill's W writes in this bank now
    for (size_t i : wnow_)
      if (bankOf(l1_[i].line) == b) fs.push_back(size_t((l1_[i].line / kLineBytes) % c_.sets));
    bool cap = false;
    size_t cset = 0;
    for (const PfCap &c : pfcap_) {
      if (c.d2 != now_ || bankOf(c.line) != b) continue;
      Way &w = l1_[c.way];
      if (std::count(wnow_.begin(), wnow_.end(), c.way)) continue;   // the fill wins
      if (p.kb) {
        h_.hit("dcu_pf_clr_lost");
        if (w.valid && w.line == c.line) w.pf = true;
        continue;
      }
      h_.hit("dcu_pf_clr");
      if (cap) h_.fail(fmt("dcu: two prefetch-bit clears in bank %u in one cycle (one D2 a bank)", b));
      cap = true;
      cset = size_t((c.line / kLineBytes) % c_.sets);
    }
    // The write port (pf_twe_, the unit tests' only) writes when no fill
    // does, to another set: the clear waits and holds.
    const bool pfree = fs.empty() ? !pf_twe_ : std::count(fs.begin(), fs.end(), p.set) != 0;
    const bool pcvn = cap || (p.v && !pfree);
    const size_t set = cap ? cset : p.set;
    const bool kbn = pcvn && (fs.empty() ? pf_twe_ : std::any_of(fs.begin(), fs.end(), [&](size_t s) { return s != set; }));
    if (kbn) h_.hit("dcu_pf_clr_held");
    p = {pcvn, kbn, set};
  }
  pfcap_.erase(std::remove_if(pfcap_.begin(), pfcap_.end(), [&](const PfCap &c) { return c.d2 <= now_; }), pfcap_.end());
}

Pf::Counters Core::pfCounts() const {
  Pf::Counters n = pf_base_;
  if (pf_) {
    const Pf::Counters &p = pf_->counters();
    n.issued += p.issued; n.useful += p.useful; n.late += p.late;
    n.dropped += p.dropped; n.evicted_unused += p.evicted_unused; n.replaced += p.replaced;
  }
  return n;
}

void Core::pfTrain(uint64_t pa, bool use, bool late) {
  if (!pf_) return;
  // CCV_DCU_PF_TRACE (model-only): each train event and each train taken, to stderr.
  static const bool tr = getenv("CCV_DCU_PF_TRACE") != nullptr;
  if (tr) fprintf(stderr, "PFT %llu ev %llx %s%s deg %u iss %llu\n", (unsigned long long)now_, (unsigned long long)pa,
                  use ? "use" : "miss", late ? " late" : "", pf_->degree(), (unsigned long long)pf_->counters().issued);
  auto bk = [this](uint64_t a) { return bankOf(a); };
  if (!c_.pf_train_rate) {
    if (use) pf_->onUse(now_, pa, late, bk);
    else pf_->onMiss(now_, pa, bk);
    return;
  }
  // A use counts toward the accuracy when it happens, dropped or not; only
  // its train goes through the intake (MA 7ab4de587, DI-207 (d)).
  if (use) pf_->onUseCount(late);
  // FIFO 0: the RTL's intake, pf_train_slots slots per bank, a new event
  // dropped while its bank's slots are all held; the drain picks round
  // robin from the bank after the last one trained, a bank's oldest first.
  const bool full = c_.pf_train_fifo
      ? pf_tq_.size() >= c_.pf_train_fifo
      : size_t(std::count_if(pf_tq_.begin(), pf_tq_.end(), [&](const PfTrain &x) { return bankOf(x.pa) == bankOf(pa); }))
            >= std::max(1u, c_.pf_train_slots);
  if (full) {
    h_.hit(use ? "dcu_pf_train_drop_use" : "dcu_pf_train_drop_miss");
    return;
  }
  pf_tq_.push_back({now_, pa, use, late});
}

void Core::pfTrainDrain() {
  if (!pf_) { pf_tq_.clear(); return; }
  auto bk = [this](uint64_t a) { return bankOf(a); };
  if (!c_.pf_train_rate) return;
  h_.peak("dcu_pf_train_q_max", pf_tq_.size());
  for (unsigned k = 0; k != c_.pf_train_rate && !pf_tq_.empty(); ++k) {
    auto it = pf_tq_.begin();
    if (!c_.pf_train_fifo) {   // round robin over the banks' slots
      unsigned best = ~0u;
      for (auto i = pf_tq_.begin(); i != pf_tq_.end(); ++i) {
        if (i->t + c_.pf_train_lat > now_) continue;
        const unsigned d = (bankOf(i->pa) + c_.banks - pf_trr_ - 1) % c_.banks;
        if (d < best) best = d, it = i;
      }
      if (best == ~0u) break;
      pf_trr_ = bankOf(it->pa);
    } else if (it->t + c_.pf_train_lat > now_) {
      break;
    }
    const PfTrain x = *it;
    pf_tq_.erase(it);
    static const bool tr = getenv("CCV_DCU_PF_TRACE") != nullptr;
    if (tr) fprintf(stderr, "PFT %llu tr %llx %s\n", (unsigned long long)now_, (unsigned long long)x.pa, x.use ? "use" : "miss");
    if (x.use) pf_->onUseTrain(now_, x.pa, bk);
    else pf_->onMiss(now_, x.pa, bk);
  }
}

void Core::pfRestart() {
  pf_tq_.clear();
  pf_base_ = pfCounts();
  if (!c_.pf.en && !pf_) return;   // never on: nothing held
  pf_ = std::make_unique<Pf>(c_.pf, c_.banks, unsigned(kLineBytes), unsigned(ccv::kLPageShift));
  if (pf_out_.empty()) pf_out_.assign(c_.banks, 0);
}

uint32_t Core::cfgAccess(bool write, unsigned addr, uint32_t w) {
  auto fld = [](uint32_t v, unsigned lo, unsigned bits) { return (v >> lo) & ((1u << bits) - 1); };
  auto clamp = [](uint32_t v, uint32_t lo, uint32_t hi) { return std::min(std::max(v, lo), hi); };
  PfConfig &p = c_.pf;
  if (write) {
    switch (addr) {
    case 0x00:
      p.en = fld(w, 0, 1); p.next_line = fld(w, 1, 1); p.insert_lru = fld(w, 2, 1);
      p.throttle = fld(w, 3, 1); p.promote = fld(w, 4, 1); p.train_st = fld(w, 5, 1);
      // FREEZE holds the counters (MA rev 520): nothing counts while it is
      // set, as dcu_pfcfg holds them. Leaving it, the base drops what the
      // prefetcher counted meanwhile, so the counts resume from the held
      // values (modular: a config write's restart moves counts into it).
      if (fld(w, 9, 1) && !pf_freeze_) pf_frz_ = pfCounts();
      if (!fld(w, 9, 1) && pf_freeze_) {
        const Pf::Counters n = pfCounts();
        pf_base_.issued += pf_frz_.issued - n.issued;
        pf_base_.useful += pf_frz_.useful - n.useful;
        pf_base_.late += pf_frz_.late - n.late;
        pf_base_.dropped += pf_frz_.dropped - n.dropped;
        pf_base_.evicted_unused += pf_frz_.evicted_unused - n.evicted_unused;
        pf_base_.replaced += pf_frz_.replaced - n.replaced;
      }
      pf_freeze_ = fld(w, 9, 1);
      if (fld(w, 8, 1)) {   // CLEAR: the table, the queues and the counters
        pfRestart();   // a held prefetcher stays held: prefetches in flight still reach it
        pf_base_ = {};
        pf_frz_ = {};
        return 0;
      }
      break;
    case 0x01:
      p.degree = fld(w, 0, 3);
      p.distance = clamp(fld(w, 8, 6), 1, 63);
      p.stride_max = clamp(fld(w, 16, 3), 1, 7);
      p.train = clamp(fld(w, 20, 2), 1, 3);
      p.streams = clamp(fld(w, 24, 6), 1, ccv::kDcuPfStreams);
      break;
    case 0x02:
      p.inflight = clamp(fld(w, 0, 5), 0, ccv::kDcuMshrPerBank);
      p.reserve = clamp(fld(w, 8, 5), 0, ccv::kDcuMshrPerBank);
      p.queue = clamp(fld(w, 16, 3), 1, ccv::kDcuPfQueue);
      break;
    case 0x03:
      p.epoch = 1u << fld(w, 0, 4);
      p.acc_lo = clamp(fld(w, 8, 7), 0, 100);
      p.acc_hi = clamp(fld(w, 16, 7), 0, 100);
      break;
    default:
      return 0;   // the counters are read-only; other addresses ignore writes
    }
    pfRestart();
    return 0;
  }
  const Pf::Counters n = pf_freeze_ ? pf_frz_ : pfCounts();
  auto sat = [](uint64_t v) { return uint32_t(std::min<uint64_t>(v, 0xffffffffu)); };
  unsigned lg = 0;
  while (lg < 15 && (2u << lg) <= p.epoch) ++lg;
  switch (addr) {
  case 0x00:
    return uint32_t(p.en) | uint32_t(p.next_line) << 1 | uint32_t(p.insert_lru) << 2 |
           uint32_t(p.throttle) << 3 | uint32_t(p.promote) << 4 | uint32_t(p.train_st) << 5 |
           uint32_t(pf_freeze_) << 9;
  case 0x01:
    return p.degree | p.distance << 8 | p.stride_max << 16 | p.train << 20 | p.streams << 24;
  case 0x02: return p.inflight | p.reserve << 8 | p.queue << 16;
  case 0x03: return lg | p.acc_lo << 8 | p.acc_hi << 16;
  case 0x10: return sat(n.issued);
  case 0x11: return sat(n.useful);
  case 0x12: return sat(n.late);
  case 0x13: return sat(n.dropped);
  case 0x14: return sat(n.evicted_unused);
  case 0x15: return sat(n.replaced);
  default: return 0;
  }
}

// ---- dcu_mon (PF-64, TI-808; MA rev 555) ------------------------------------

/// A write of a way's line (data, a fill or install over it, an
/// invalidate), compared in its cycle (W) with every valid entry: a match
/// sets trig at W's end. The way is kept for the arms in flight (r0, r1).
/// dcu-mon-store-notrig, the control, lets a store's write pass unseen; the
/// CHECK in monCycle must catch it.
void Core::monTouch(const Way &w, bool store) {
  if (store && c_.brk == "dcu-mon-store-notrig") return;
  const int64_t loc = int64_t(&w - l1_.data());
  mon_wl_.push_back(loc);
  mon_t_touch_ = now_;
  for (unsigned i = 0; i != kMon; ++i)
    if (mon_[i].valid && mon_[i].loc == loc) {
      mon_pend_ |= 1u << i;
      h_.hit(store ? "dcu_mon_trig_store" : "dcu_mon_trig_line");
    }
}

void Core::monSnap(Mon &m) {
  m.sv = m.loc >= 0;
  if (!m.sv) return;
  const Way &w = l1_[size_t(m.loc)];
  m.sline = w.valid ? w.line : ~0ull;
  m.sdata = w.data;
}

/// A monitor's arm at its lookup (A, TI-808): a hit records the way, a miss
/// records none and triggers at once (the fill that answers it would trigger
/// it, so the way adds nothing). The entry is written at A+1's end, as
/// dcu_mon.sv writes it, with trig set by a miss or by a write of the way at
/// A or A+1 (a spurious wake at worst); a re-arm overwrites. The arm is seen
/// at every look of its read (a mispredict's re-read, a relook), each before
/// the read that answers it.
void Core::monArm(const Req &r, const Way *hit) {
  if (r.op != Op::Read || r.arm_warp >= kMon) {
    h_.fail(fmt("dcu: an arm on a lookup of op %llu, warp %llu (TI-808: a read's, one of %llu contexts)",
                unsigned(r.op), r.arm_warp, kMon));
    return;
  }
  MonArm a;
  a.warp = unsigned(r.arm_warp);
  a.m.valid = true;
  if (hit) {
    a.m.loc = int64_t(hit - l1_.data());
    monSnap(a.m);
    h_.hit("dcu_mon_arm_hit");
  } else {
    h_.hit("dcu_mon_arm_miss");
  }
  marm_now_.push_back(a);
  mon_t_arm_ = now_;
}

/// The cycle's end, dcu_mon.sv's flops (MA rev 560: a write at W wakes at
/// W+2, a missing arm at A+3). The pick: the first entry by warp id with
/// trig set, not one being armed, from the table as it stood this cycle; it
/// goes out next cycle (mwake_q_) unless a clear takes it now, and either
/// way its entry clears (the wake frees it: the warp re-arms if it waits
/// again). A clear (mon_clr_q_, rau_dcu_clr a cycle late through dcu_mon's
/// entry flop) wins over a trig, an arm and a pick. Then the arms
/// at A+1 write their entries and this cycle's writes land their trig.
/// CHECK: an armed way, not triggered, holds what it held at its arm (a
/// write that set no trig is a lost wake). Returns the wake sent now.
int Core::monCycle() {
  const int out = mwake_q_;
  if (out >= 0) h_.hit("dcu_mwake");
  const uint32_t clr = mon_clr_q_;
  bool cq_en = mon_clr_q_ || !marm_now_.empty() || !marm_q_.empty();
  for (const Mon &m : mon_) cq_en |= m.valid;
  if (cq_en) mon_clr_q_ = ports_ ? ports_->mon_clr : 0;
  uint32_t arming = 0;
  for (const MonArm &a : marm_q_) arming |= 1u << a.warp;
  int pk = -1;
  for (unsigned i = 0; i != kMon && pk < 0; ++i)
    if (mon_[i].valid && mon_[i].trig && !(arming >> i & 1)) pk = int(i);
  mwake_q_ = pk >= 0 && !(clr >> pk & 1) ? pk : -1;
  if (pk >= 0) mon_[pk] = Mon{};
  for (unsigned i = 0; i != kMon; ++i)
    if (clr >> i & 1) mon_[i] = Mon{};
  auto written = [&](int64_t loc) {
    return loc >= 0 && std::find(mon_wl_.begin(), mon_wl_.end(), loc) != mon_wl_.end();
  };
  uint32_t armed = 0;
  for (MonArm &a : marm_q_) {
    Mon &m = mon_[a.warp];
    if (clr >> a.warp & 1) continue;
    if (a.ak) {   // a clear at A dropped it
      m = Mon{};
      continue;
    }
    if (m.valid) h_.hit("dcu_mon_rearm");
    m = a.m;
    m.trig = a.m.loc < 0 || a.r0 || written(a.m.loc);
    armed |= 1u << a.warp;
  }
  unsigned ntrig = 0;
  for (unsigned i = 0; i != kMon; ++i) {
    Mon &m = mon_[i];
    if (m.valid && !(armed >> i & 1) && !(clr >> i & 1) && (mon_pend_ >> i & 1)) m.trig = true;
    ntrig += m.trig;
    if (!m.valid || m.trig || !m.sv) continue;
    const Way &w = l1_[size_t(m.loc)];
    if ((w.valid ? w.line : ~0ull) != m.sline || w.data != m.sdata)
      h_.fail(fmt("dcu: warp %llu's monitored way changed with no wake (TI-808)", i));
  }
  if (ntrig > 1) h_.hit("dcu_mwake_queued");
  // This cycle's arms go to A+1, with the writes at A raced against them.
  marm_q_.clear();
  for (MonArm &a : marm_now_) {
    a.r0 = written(a.m.loc);
    a.ak = clr >> a.warp & 1;
    marm_q_.push_back(a);
  }
  marm_now_.clear();
  mon_wl_.clear();
  mon_pend_ = 0;
  return out;
}

bool Core::busy() const {
  if (mon_pend_ || mon_clr_q_ || mwake_q_ >= 0 || !marm_q_.empty() || !marm_now_.empty()) return true;
  for (const Mon &m : mon_)
    if (m.trig) return true;
  if (!vpend_.empty() || !wbsend_.empty() || !ontime_.empty() || !miss_.empty() || !to_mlc_.empty() ||
      !timed_.empty() || !late_.empty() || !promised_.empty() ||
      !ent_due_.empty() || !wb_ack_due_.empty() || (ue_raised_ && !ue_sent_) || !pf_mlc_.empty())
    return true;
  for (const auto &q : bq_)
    if (!q.empty()) return true;
  for (const auto &q : book_)
    if (!q.empty()) return true;
  if (!std_at_.empty() || !prb_.empty()) return true;
  return false;
}

/// MA 637, MA 638: this cycle's test-port classes, the queues holding work
/// and the events of the cycle, each against its counter's last value.
unsigned Core::tpEvents(const std::vector<Req> &in, const std::optional<Fill> &fill,
                        const std::optional<Probe> &prb, const Out &o) {
  unsigned m = tpQueues();
  const Stats &s = st_;
  for (const Req &r : in)
    if (r.op != Op::Read) m |= kTpStore;
  if (s.misses != tp_s_.misses || s.merged != tp_s_.merged || o.mlc) m |= kTpMiss;
  if (fill || s.fills != tp_s_.fills || s.notices != tp_s_.notices || s.held_cycles != tp_s_.held_cycles ||
      o.fill_release || !o.notices.empty())
    m |= kTpFill;
  if (s.store_def != tp_s_.store_def || s.at_stdata != tp_s_.at_stdata) m |= kTpStore;
  if (s.evicts != tp_s_.evicts) m |= kTpWb;
  if (prb || o.prb_ack) m |= kTpPrb;
  if (o.mwake >= 0 || mon_t_arm_ != tp_marm_ || mon_t_touch_ != tp_mtouch_) m |= kTpMon;
  const Pf::Counters pc = pfCounts();
  if (pc.issued != tp_pf_.issued || pc.useful != tp_pf_.useful || pc.late != tp_pf_.late ||
      pc.dropped != tp_pf_.dropped || pc.evicted_unused != tp_pf_.evicted_unused || pc.replaced != tp_pf_.replaced)
    m |= kTpPf;
  if (s.ce != tp_s_.ce || o.ue_raise) m |= kTpErr;
  tp_s_ = s;
  tp_pf_ = pc;
  tp_marm_ = mon_t_arm_;
  tp_mtouch_ = mon_t_touch_;
  return m;
}

unsigned Core::tpQueues() const {
  unsigned m = 0;
  if (!miss_.empty() || !to_mlc_.empty()) m |= kTpMiss;
  if (!vpend_.empty() || !promised_.empty()) m |= kTpFill;
  if (!std_at_.empty()) m |= kTpStore;
  if (!wbsend_.empty() || !wb_ack_due_.empty()) m |= kTpWb;
  if (!prb_.empty()) m |= kTpPrb;
  if (mon_pend_ || mon_clr_q_ || mwake_q_ >= 0 || !marm_q_.empty() || !marm_now_.empty()) m |= kTpMon;
  for (const Mon &x : mon_)
    if (x.trig) m |= kTpMon;
  if (!pf_mlc_.empty()) m |= kTpPf;
  if (ue_raised_) m |= kTpErr;
  return m;
}

/// MA-70: each bank idle this cycle (no access, none booked or given for
/// the next, no lookup due then) checks its oldest prefetch candidate's tag
/// and, absent and not in flight, takes its bank's offered miss buffer
/// while more than the reserve are free and fewer than the cap of its
/// prefetches are out; else the candidate is dropped (counted). The check
/// takes the bank's access (claim), as a lookup's would.
void Core::pfTick() {
  Pf &p = *pf_;
  p.tick(now_);
  // CHECK (DI-192 (d)): a bank's prefetch count is its live prefetch entries.
  {
    std::vector<unsigned> live(c_.banks, 0);
    for (const auto &m : miss_)
      if (m.second.pf) ++live[bankOf(m.second.line)];
    for (unsigned b = 0; b != c_.banks; ++b)
      if (live[b] != pf_out_[b])
        h_.fail(fmt("dcu: bank %u counts %u prefetches in flight, %u live (MA-70)", b, pf_out_[b], live[b]));
  }
  const auto due = ontime_.find(now_ + 1);
  for (unsigned b = 0; b != c_.banks; ++b) {
    uint64_t pa;
    if (!p.head(b, pa)) continue;
    if (c_.pf_offer_gap > 1 && pf_chk_.size() == c_.banks && pf_chk_[b] && now_ + 1 < pf_chk_[b] + c_.pf_offer_gap)
      continue;
    if (bfree_[b] > now_ || go_[b].count(now_ + 1) || hold_[b].count(now_) || hold_[b].count(now_ + 1) ||
        book_[b].count(now_) || book_[b].count(now_ + 1) || nm_.count({b, now_}))
      continue;
    // A demand miss waiting in the bank's queue (MissW) gets a free id
    // before any prefetch does (DI-193 (3)): the bank issues none meanwhile.
    if (std::any_of(bq_[b].begin(), bq_[b].end(), [](const Acc &x) { return x.k == Acc::MissW; })) continue;
    bool next = false;
    if (due != ontime_.end())
      for (const Req &r : due->second) next |= bankOf(r.pa) == b;
    if (next) continue;
    p.pop(b);
    claim(b);
    if (pf_chk_.size() != c_.banks) pf_chk_.assign(c_.banks, 0);
    pf_chk_[b] = now_ + 1;
    h_.hit("dcu_pf_check");
    bool inflight = wb_lines_.count(pa) != 0 || held(pa);
    for (const auto &m : miss_) inflight |= m.second.line == pa;
    if (find(pa) || inflight) {
      h_.hit("dcu_pf_drop_present");
      // Its line in a writeback buffer alone (DI-245, MA rev 568): the
      // RTL's khd, a prefetch of an unsent victim's line that would
      // refetch stale data from MLC.
      if (!find(pa) && wb_lines_.count(pa)) h_.hit("dcu_pf_drop_wb");
      p.onDrop();
      continue;
    }
    unsigned nfree = 0;
    for (unsigned i = b * c_.ids; i != (b + 1) * c_.ids; ++i) nfree += unsigned(free_ids_.count(i));
    if (!nf_[b] || nfree <= c_.pf.reserve || pf_out_[b] >= c_.pf.inflight) {
      h_.hit("dcu_pf_drop_mshr");
      p.onDrop();
      continue;
    }
    // nm_ is keyed (bank, D2); a prefetch's D2 is its check cycle, now_,
    // and schedule() has already run this cycle, so no demand miss of the
    // bank takes this cycle's key after it (DI-192 (f)).
    nm_.insert({b, now_});
    nf_pq_ |= 1u << b;
    // It takes the bank's offer, as startMiss does: pk_[b] never holds
    // that id, since nfNext picks pk_ with the offer counted as in use
    // (DI-192 (c)); nfNext moves pk_ to the offer next cycle.
    const unsigned id = *nf_[b];
    if (!free_ids_.erase(id)) h_.fail(fmt("dcu: miss buffer id %u offered while in use", id));
    nf_[b].reset();
    miss_[id] = newMiss(MK::Fill, pa, {}, {});
    miss_[id].pf = true;
    ++pf_out_[b];
    MlcReq q;
    q.id = id;
    q.pa = pa;
    q.op = MlcOp::Read;
    pf_mlc_.push_back({now_, q});
    p.onIssue();
    h_.hit("dcu_pf_issued");
    h_.peak("dcu_mshr_max", miss_.size());
  }
}


} // namespace dcu
} // namespace ccv
