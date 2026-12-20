//===-- decq_tb.cpp - ooe_decq against the live model ----------------===//
//
// Runs the model's random unit tests (sim/ooe/ooe_test.cpp, every mode) and,
// just before every core cycle, takes a snapshot of the model's decode queue
// (Core::decodeQueue: each uop's slot and arrival number) and the slots a
// squash flushed in the cycle just run (Core::decqFlushed). Between two
// snapshots, per slot: the uops gone from the front of its old queue are
// rename's dequeues (unless a squash flushed the slot), and the uops new to
// the queue are the arrivals, which go to ooe_decq's ports in arrival
// order. The payload is the arrival number's low bits.
//
// The RTL runs one snapshot behind, so that the arrival lead (DEC's channel
// valid, OA's response OI-58) goes a tick before its uops. A flush is
// registered and applied an edge late: meanwhile the slot shows none (its
// outputs masked by the registered flush), and its old uops hold their
// credits.
//
// After each edge, every slot's count and its 2R - 1 oldest past rename's
// take (payloads for the first R, admission bits for the rest) must be the
// model's, without that edge's arrivals, and the pool's credit count the
// model's (a slot flushed at that edge showing none, its old uops still
// holding their credits). The RTL's assertions (rename within the count,
// arrivals within credit, payload reads through busy entries) run too,
// under --assert.
//
// Negative controls (DECQ_CONTROL=<name>) perturb the driving and must be
// caught: drop-flush (a squash's flush never reaches the RTL), enq-swap (a
// slot's two oldest arrivals in a cycle reach the ports youngest first),
// no-enq-lead (the arrival lead never reaches it), no-take-enable
// (rename's "some warp takes" bit never reaches the take register) and
// no-free-lag (the credits expected as if freed entries returned at once:
// the RTL's free lag must show) and stale-credit-apart (the stale uops a
// late flush drops expected back apart from their slot's credits: each
// must return in its own slot's, with the flush's), and pc-high (an
// arrival's pc[48] set, a bit the payload drops: the RTL's enq_px_zero must
// fire; OA 622), and k-skew (a take's one-hot with bit 0 set too:
// deq_onehot must fire), and fill-late (the fill read an edge after the
// take's, OA-624 (b): by then the take popped), and hw-late (held_walk read an
// edge late, OI-354 (4): a slot's first uops show with it clear), and
// fx-raw (the fill's final_exit expected unfolded, OI-437: the fold shows). The dropped bits ride
// enq_px as {pc[63:48], pc[0]}.
//
// The fill (OA-624, DQ_PF > 0): the payload's top PF bits leave the heads
// (which carry the low P - PF + PK) and are read from the store in the
// cycle after the take, oldest first. After each edge the bench checks
// them against the uops rename took at it, and counts the takes of a uop
// staged at the edge before (an E-bypass take, OA-624 (c)), which must
// occur.
//
// A late flush drops the arrivals staged at its edge (OA 430, re:OI-168
// (B)): in the stage, uops ooe_decrx kept a cycle earlier under the epoch
// the flush ends. The model's queue never holds them, so the bench makes
// them: in every drive that flushes a slot, a stale uop for that slot on
// each spare port, within DEC's credits and the slot's room. They must
// never show, and their credits return with the flush's (the credit
// check). Control keep-across-flush delivers them a drive late, after the
// flush applied, where ooe_decq rightly keeps them as new-epoch arrivals:
// the bench must see them. (ooe_decrx's bench checks that every uop so
// dropped is stale.)
//
// Rename's take is registered and popped at the next edge (OA-21): the
// outputs read past it at once, and its entries hold their credits that
// edge longer, as the model's decq_take_late holds them.
// With --cg <scenario> <vcd> it runs that scenario (test/ooe/cg_trace.h)
// and dumps the VCD its clock-gating unit measures, checking as ever.
// Usage: decq_tb [seeds] | decq_tb --cg <scenario> <vcd>
//===----------------------------------------------------------------------===//
#include "Vooe_decq_tb.h"
#include "verilated.h"
#include "cg_trace.h"
#include "ooe_core.h"

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <memory>
#include <string>
#include <unordered_map>
#include <vector>

using ccv::ooe::Core;


namespace {
#ifndef DQ_PF
#define DQ_PF 0
#define DQ_PK 0
#endif
constexpr unsigned S = DQ_S, E = DQ_E, R = DQ_R, P = DQ_P, PA = DQ_PA, PX = DQ_PX, H = 2 * R - 1;
constexpr unsigned PF = DQ_PF, PK = DQ_PK, PH = P - PF + PK;
constexpr unsigned bits(unsigned n) { unsigned w = 0; while ((1u << w) < n) ++w; return w; }
constexpr unsigned LS = bits(S), LC = bits(DQ_D + 1);

std::unique_ptr<VerilatedContext> ctx;
std::unique_ptr<Vooe_decq_tb> dut;
std::string control;
uint64_t current = 0;    // the serial of the core being followed
std::vector<std::vector<uint64_t>> was;   // each slot's queue, oldest first
unsigned freeing = 0;   // entries the last edge registered to free at this one (decq_free_lag)
std::vector<unsigned> freeing_s(S);   // and per slot: its credits back to FET at the next edge
// An edge as the model made it: the queues before and after, the flushes.
struct Edge {
  std::vector<std::vector<uint64_t>> was, now;
  uint32_t fl = 0;
};
Edge pend;                                // the edge the RTL takes next
bool have_pend = false;
unsigned long long cycles = 0, arrivals = 0, taken = 0, flushes = 0, heads = 0, full = 0, cores = 0, mismatches = 0,
                   stale = 0;
bool led = false;          // the last drive raised the arrival lead
uint32_t hw_last = 0;      // hw-late: the last edge's held_walk
uint32_t late_fl = 0;      // keep-across-flush: the last drive's flushed slots
uint32_t deq_t = 0;        // rename's take, per slot a thermometer (to the RTL one-hot: deq_k)
unsigned long long fills = 0, bypass_fills = 0;
std::vector<std::vector<uint64_t>> fill_want(S), fill_late(S);   // per slot, the take at the last edge (and fill-late's)
std::vector<uint64_t> last_fresh;              // the uops staged at the last edge
std::unordered_map<uint64_t, unsigned long long> arrived;   // each queued uop's arrival drive
unsigned long long min_wait = ~0ull, at_min = 0;            // the fewest edges from arrival to take, and how often

template <typename T> void setField(T &w, unsigned lsb, unsigned n, uint64_t v) {
  for (unsigned b = 0; b != n; ++b) {
    const unsigned i = lsb + b;
    const bool x = (v >> b) & 1u;
    if constexpr (sizeof(T) <= 8) {
      if (x) w |= (T(1) << i); else w &= ~(T(1) << i);
    } else {
      if (x) w[i / 32] |= (1u << (i % 32)); else w[i / 32] &= ~(1u << (i % 32));
    }
  }
}
template <typename T> unsigned getField(const T &w, unsigned lsb, unsigned n) {
  unsigned v = 0;
  for (unsigned b = 0; b != n; ++b) {
    const unsigned i = lsb + b;
    bool x;
    if constexpr (sizeof(T) <= 8) x = (w >> i) & 1u;
    else x = (w[i / 32] >> (i % 32)) & 1u;
    v |= unsigned(x) << b;
  }
  return v;
}

// A uop's payload: its id in the low 16 bits (the admission bits are its
// low PA), the rest a hash of the id, so every payload bit is compared.
uint32_t payWord(uint64_t id, unsigned w) {
  uint64_t x = id * 0x9E3779B97F4A7C15ull + (w + 1) * 0xBF58476D1CE4E5B9ull;
  x ^= x >> 31; x *= 0x94D049BB133111EBull; x ^= x >> 29;
  return w == 0 ? uint32_t(id & 0xffffu) | uint32_t(x << 16) : uint32_t(x);
}
uint32_t lowBits(uint32_t v, unsigned n) { return n >= 32 ? v : v & ((1u << n) - 1); }
template <typename T> void setPay(T &w, unsigned lsb, uint64_t id) {
  for (unsigned b = 0; b < P; b += 32) setField(w, lsb + b, std::min(32u, P - b), payWord(id, b / 32));
}
// Payload bits [lo, lo + n) of uop id at w's lsb.
template <typename T> bool payMatches(const T &w, unsigned lsb, uint64_t id, unsigned lo = 0, unsigned n = P) {
  for (unsigned b = 0; b < n; ++b)
    if (getField(w, lsb + b, 1) != ((payWord(id, (lo + b) / 32) >> ((lo + b) % 32)) & 1u)) return false;
  return true;
}

// The final_exit fold (OI-437, OA 713): with DQ_FXB >= 0 the fill
// slice's bit DQ_FXB (the payload's P - PF + DQ_FXB) is kept only when
// the payload's serial, bits [DQ_SRB, DQ_SRB + 3), is 3 (an exit). The
// control fx-raw expects it unfolded: a parked-idle wait's final_exit
// reaching the fill must be caught.
#ifndef DQ_FXB
#define DQ_FXB -1
#endif
#ifndef DQ_SRB
#define DQ_SRB 0
#endif
unsigned long long fx_folded = 0;
bool payBit(uint64_t id, unsigned b) { return (payWord(id, b / 32) >> (b % 32)) & 1u; }
template <typename T> bool fillMatches(const T &w, unsigned lsb, uint64_t id, bool raw) {
  for (unsigned b = 0; b < PF; ++b) {
    bool want = payBit(id, P - PF + b);
    if (int(b) == DQ_FXB && want) {
      unsigned ser = 0;
      for (unsigned i = 0; i != 3; ++i) ser |= unsigned(payBit(id, DQ_SRB + i)) << i;
      if (ser != 3u) { ++fx_folded; if (!raw) want = false; }
    }
    if (getField(w, lsb + b, 1) != unsigned(want)) return false;
  }
  return true;
}

CgRun cg;   // --cg <scenario> <vcd>: a clock-gating unit's bench (cg_trace.h)

void tick() {
  dut->ooe_core_clk = 0;
  dut->eval();
  cg.dump();
  dut->ooe_core_clk = 1;
  dut->eval();
  cg.dump();
}

void fail(const char *what, unsigned slot, unsigned rtl, unsigned model) {
  if (++mismatches <= 5)
    std::fprintf(stderr, "cycle %llu slot %u: %s (rtl %u, model %u)\n", cycles, slot, what, rtl, model);
}

std::vector<std::vector<uint64_t>> bySlot(const Core &c) {
  std::vector<std::vector<uint64_t>> q(S);
  for (const auto &u : c.decodeQueue()) {
    if (u.slot >= S) { fail("a queued uop with no slot", u.slot, 0, 0); continue; }
    q[u.slot].push_back(u.seq);
  }
  return q;
}

// The uops new to the queues at an edge: arrivals, oldest first.
std::vector<std::pair<uint64_t, unsigned>> freshOf(const Edge &e) {
  uint64_t last = 0;   // the newest arrival number already queued
  for (const auto &q : e.was) for (uint64_t x : q) last = std::max(last, x + 1);
  std::vector<std::pair<uint64_t, unsigned>> fresh;
  for (unsigned s = 0; s != S; ++s)
    for (uint64_t x : e.now[s]) if (x >= last) fresh.push_back({x, s});
  std::sort(fresh.begin(), fresh.end());
  return fresh;
}

void drive(const Edge &e, bool lead, unsigned next_fresh) {
  ++cycles;
  // The edge: dequeues, flushes, arrivals.
  uint64_t last = 0;
  for (const auto &q : e.was) for (uint64_t x : q) last = std::max(last, x + 1);
  deq_t = 0;
  dut->deq_k_cq01h = 0;
  for (unsigned s = 0; s != S; ++s) setField(dut->deq_k_cq01h, s * (R + 1), R + 1, 1u);
  dut->flush_cq01h = 0;
  unsigned held = 0;   // a flushed slot's entries, held until the flush applies
  unsigned in_transit = 0;   // the take registered at this edge, popped at the next
  std::vector<unsigned> frees(S);   // per slot, held and in transit: its credits once they free
  for (unsigned s = 0; s != S; ++s) {
    size_t keep = 0;   // old uops still queued: a suffix of the old queue
    for (uint64_t x : e.now[s]) if (x < last) ++keep;
    for (size_t i = 0; i != keep; ++i)
      if (e.now[s][i] != e.was[s][e.was[s].size() - keep + i]) { fail("survivors not the old queue's tail", s, 0, 0); break; }
    const bool flushed = (e.fl >> s) & 1u;
    if (flushed && keep) fail("a flushed slot kept uops", s, unsigned(keep), 0);
    const unsigned gone = unsigned(e.was[s].size() - keep);
    if (flushed) {
      ++flushes;
      if (control != "drop-flush") {
        dut->flush_cq01h |= 1u << s;
        held += unsigned(e.was[s].size());
        frees[s] += unsigned(e.was[s].size());
      }
    } else {
      if (gone > R) fail("rename took more than its width", s, gone, R);
      setField(deq_t, s * R, R, (1u << gone) - 1);   // a thermometer
      taken += gone;
      in_transit += gone;
      frees[s] += gone;
    }
  }
  // The uops taken per slot, oldest first, for the fill.
  std::vector<std::vector<uint64_t>> took(S);
  for (unsigned s = 0; s != S; ++s) {
    unsigned n = 0;
    while (n != R && getField(deq_t, s * R + n, 1)) ++n;
    took[s].assign(e.was[s].begin(), e.was[s].begin() + n);
    for (uint64_t x : took[s]) {
      if (std::find(last_fresh.begin(), last_fresh.end(), x) != last_fresh.end()) ++bypass_fills;
      auto a = arrived.find(x);
      if (a == arrived.end()) continue;
      const unsigned long long w = cycles - a->second;
      if (w < min_wait) { min_wait = w; at_min = 0; }
      at_min += w == min_wait;
      arrived.erase(a);
    }
  }
  // The take to the RTL one-hot (deq_k: bit t, t uops); the k-skew control
  // sets bit 0 beside a take's, which deq_onehot catches.
  dut->deq_k_cq01h = 0;
  for (unsigned s = 0; s != S; ++s) {
    unsigned n = 0;
    while (n != R && getField(deq_t, s * R + n, 1)) ++n;
    setField(dut->deq_k_cq01h, s * (R + 1), R + 1, (1u << n) | (control == "k-skew" && n ? 1u : 0u));
  }
  // rename's "may take" bits: here exactly the slots it took from.
  dut->deq_sel_cq01h = 0;
  for (unsigned s = 0; s != S; ++s)
    if (getField(deq_t, s * R, R) && control != "no-take-enable") dut->deq_sel_cq01h |= 1u << s;
  auto fresh = freshOf(e);
  if (fresh.size() > E) { fail("more arrivals than ports", 0, unsigned(fresh.size()), E); return; }
  if (control == "enq-swap")
    for (size_t i = 0; i + 1 < fresh.size(); ++i)
      for (size_t j = i + 1; j != fresh.size(); ++j)
        if (fresh[i].second == fresh[j].second) { std::swap(fresh[i], fresh[j]); i = fresh.size(); break; }
  dut->enq_v_cq01h = 0;
  dut->enq_slot_cq01h = 0;
  for (unsigned k = 0; k != E; ++k) setField(dut->enq_px_cq01h, k * PX, PX, 0);
  for (unsigned k = 0; k != fresh.size(); ++k) {
    dut->enq_v_cq01h |= 1u << k;
    setField(dut->enq_slot_cq01h, k * LS, LS, fresh[k].second);
    setPay(dut->enq_pay_cq01h, k * P, fresh[k].first);
  }
  // pc-high: one arrival carries pc[48], a bit the payload drops (OA 622).
  if (control == "pc-high" && !fresh.empty()) setField(dut->enq_px_cq01h, 1, 1, 1);
  arrivals += fresh.size();
  last_fresh.clear();
  for (const auto &f : fresh) { last_fresh.push_back(f.first); arrived[f.first] = cycles; }
  // The stale arrivals: one per spare port for each slot flushed now (or,
  // under keep-across-flush, for each slot flushed at the last drive),
  // within the credits and the slot's room (its old uops and a take in
  // transit at most R). They hold their entries through the next edge, so
  // the credits must cover that edge's arrivals too: the model sent those
  // against credits that never held a stale uop.
  const uint32_t stale_fl = control == "keep-across-flush" ? late_fl : e.fl;
  late_fl = e.fl;
  unsigned used = unsigned(dut->used_cq02h) + unsigned(fresh.size());
  unsigned port = unsigned(fresh.size());
  for (unsigned s = 0; s != S && led; ++s) {
    if (!(stale_fl >> s & 1u)) continue;
    unsigned in_slot = 0;
    for (const auto &f : fresh) in_slot += f.second == s;
    const unsigned held_s = control == "keep-across-flush" ? 0u : unsigned(e.was[s].size()) + R;
    while (port != E && used + next_fresh < DQ_Q && held_s + in_slot < DQ_D) {
      dut->enq_v_cq01h |= 1u << port;
      setField(dut->enq_slot_cq01h, port * LS, LS, s);
      setPay(dut->enq_pay_cq01h, port * P, 0xdead);
      ++port;
      ++used;
      ++in_slot;
      ++stale;
      if (control != "keep-across-flush") ++held;   // freed with the flush
      if (control != "keep-across-flush" && control != "stale-credit-apart") ++frees[s];   // in its slot's
    }
  }
  if (control == "keep-across-flush" && e.fl) lead = true;
  dut->enq_l_cq00h = lead && control != "no-enq-lead";
  led = dut->enq_l_cq00h;
  tick();
  // After the edge, what rename sees (OA's response OI-65): each slot's
  // uops past rename's take, not the ones arriving at this edge (they show
  // from the next: the model's take_young 0); a slot flushed at this edge
  // shows none, its uops held until the flush applies (its outputs masked by
  // the registered flush), as the model's are gone.
  unsigned total = 0;
  for (unsigned s = 0; s != S; ++s) {
    std::vector<uint64_t> want;
    for (uint64_t x : e.now[s]) if (x < last) want.push_back(x);
    const unsigned got = getField(dut->cnt_cq02h, s * LC, LC);
    if (got != want.size()) fail("count differs", s, got, unsigned(want.size()));
    // held_walk (OI-354 (4)): set while the slot offers rename a uop (a
    // superset: a take in transit and a registered flush keep it).
    const uint32_t hw_now = getField(dut->hw_cq02h, 0, S);
    const bool hw = ((control == "hw-late" ? hw_last : hw_now) >> s) & 1u;
    if (!want.empty() && !hw) fail("held_walk clear with uops held", s, hw, 1);
    if (s == S - 1) hw_last = hw_now;
    for (unsigned k = 0; k != H; ++k) {
      const bool v = getField(dut->head_v_cq02h, s * H + k, 1);
      if (v != (k < want.size())) { fail("head valid differs", s, v, k < want.size()); continue; }
      if (!v) continue;
      ++heads;
      if (k < R) {
        if (!payMatches(dut->head_pay_cq02h, (s * R + k) * PH, want[k], 0, PH))
          fail("head payload differs", s, getField(dut->head_pay_cq02h, (s * R + k) * PH, 16), unsigned(want[k] & 0xffffu));
      } else {
        const unsigned g = getField(dut->head_adm_cq02h, (s * (H - R) + k - R) * PA, PA);
        if (g != lowBits(payWord(want[k], 0), PA)) fail("head admission bits differ", s, g, lowBits(payWord(want[k], 0), PA));
      }
    }
    total += unsigned(e.now[s].size());
  }
  full += total == DQ_Q;
  // The fill: the take registered at this edge, read now (fill-late: the
  // last edge's take, read an edge late).
  fill_late = fill_want;
  fill_want = took;
  if (PF) {
    const auto &fw = control == "fill-late" ? fill_late : fill_want;
    for (unsigned s = 0; s != S; ++s)
      for (unsigned l = 0; l != fw[s].size(); ++l) {
        ++fills;
        if (!fillMatches(dut->fill_cq02h, (s * R + l) * PF, fw[s][l], control == "fx-raw"))
          fail("fill differs", s, getField(dut->fill_cq02h, (s * R + l) * PF, 16),
               unsigned(payWord(fw[s][l], (P - PF) / 32) & 0xffffu));
      }
  }
  // The take registered at this edge holds its entries until the next
  // (the model's decq_take_late); with decq_free_lag, the entries freed at
  // this edge (the last edge's take and flushes) hold a cycle more.
  const unsigned lag = (ccv::ooe::Config{}.decq_free_lag && control != "no-free-lag") ? freeing : 0;
  freeing = held + in_transit;
  // Each slot's credits back to FET (TI-46 (b)): what it freed at this
  // edge, registered there, so what the last drive held or had in transit.
  for (unsigned s = 0; s != S; ++s) {
    const unsigned got = getField(dut->crd_cq02h, s * LC, LC);
    if (got != freeing_s[s]) fail("slot credits differ", s, got, freeing_s[s]);
  }
  freeing_s = frees;
  if (unsigned(dut->used_cq02h) != total + held + in_transit + lag)
    fail("credits differ", 0, unsigned(dut->used_cq02h), total + held + in_transit + lag);
}

void hook(const Core &c) {
  if (c.serial() != current) {
    current = c.serial();
    ++cores;
    was.assign(S, {});
    freeing = 0;
    std::fill(freeing_s.begin(), freeing_s.end(), 0u);
    have_pend = false;
    led = false;
    late_fl = 0;
    fill_want.assign(S, {});
    fill_late.assign(S, {});
    last_fresh.clear();
    dut->enq_v_cq01h = 0;
    deq_t = 0;
    dut->deq_k_cq01h = 0;
    for (unsigned s = 0; s != S; ++s) setField(dut->deq_k_cq01h, s * (R + 1), R + 1, 1u);
    dut->deq_sel_cq01h = 0;
    dut->flush_cq01h = 0;
    dut->enq_l_cq00h = 0;
    // The first reset edge, before the flopped reset rises, sees the
    // power-on state (the count one-hot all clear): no assertion looks
    // across the reset (as rob_tb).
    ctx->assertOn(false);
    dut->ooe_rst_r00h = 1;
    tick();
    dut->ooe_rst_r00h = 0;
    ctx->assertOn(true);
    tick();
  }
  Edge e;
  e.was = was;
  e.now = bySlot(c);
  e.fl = c.decqFlushed();
  was = e.now;
  // The lead covers this edge's arrivals and the stale ones a flush brings.
  if (have_pend) drive(pend, !freshOf(e).empty() || e.fl, unsigned(freshOf(e).size()));
  else if (!freshOf(e).empty()) fail("arrivals in a core's first cycle, with no lead", 0, 0, 0);
  pend = std::move(e);
  have_pend = true;
}
} // namespace

int main(int argc, char **argv) {
  const unsigned seeds = argc > 1 && argv[1][0] != '-' ? unsigned(std::atoi(argv[1])) : 25;
  if (const char *c = std::getenv("DECQ_CONTROL")) control = c;
  ctx = std::make_unique<VerilatedContext>();
  ctx->commandArgs(argc, argv);
  std::string vcd;
  if (cg.parse(argc, argv, vcd)) CgRun::prepare(*ctx);
  dut = std::make_unique<Vooe_decq_tb>(ctx.get());
  if (cg.on()) cg.open(*dut, vcd);
  const int model_fails = cg.run(seeds, hook, nullptr);
  cg.close();
  dut->final();
  std::printf("decq_tb control=%s seeds=%u cores=%llu cycles=%llu arrivals=%llu taken=%llu flushes=%llu "
              "heads=%llu pool-full=%llu stale-dropped=%llu fills=%llu bypass-fills=%llu mismatches=%llu model_failures=%d\n",
              control.empty() ? "none" : control.c_str(), seeds, cores, cycles, arrivals, taken, flushes, heads, full,
              stale, fills, bypass_fills, mismatches, model_fails);
  if (DQ_FXB >= 0) std::printf("decq_tb fill: %llu final_exit bits folded (not an exit)\n", fx_folded);
  if (DQ_FXB >= 0 && PF && !cg.on() && fills && !fx_folded) {
    std::fprintf(stderr, "decq_tb: no final_exit fold checked\n");
    return 1;
  }
  std::printf("decq_tb fill: fewest edges from arrival to take %llu (%llu takes)\n", min_wait, at_min);
  if (PF && !cg.on() && !fills) {
    std::fprintf(stderr, "decq_tb: no fill checked\n");
    ++mismatches;
  }
  const int rc = mismatches || model_fails ? 1 : 0;
  dut.reset();
  ctx.reset();
  return rc;
}
