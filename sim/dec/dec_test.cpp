//===-- dec_test.cpp - DEC core unit tests --------------------------------===//
//
// Each test drives dec::Core through a bench: a FET that lands instructions
// against its fet_dec credits, and an OOE that holds and returns dec_ooe
// credits. The bench checks the port rules on every cycle: no send without
// a credit (E never holds, D11 (5)), each warp's uops in program order, a
// pair whole, on two adjacent slots in one cycle.
//
// Every test has a negative control: a Core::brk that breaks the rule it
// checks, which must make it fail (CLAUDE.md: every claim has one). A test
// whose claim is an assertion of the core's runs the breaking input itself.
//
// Usage: dec-test [test-name]; exit 0 only if every test passes and every
// control fails.
//===----------------------------------------------------------------------===//
#include "dec_core.h"

#include <cstdio>
#include <functional>
#include <map>
#include <string>
#include <vector>

using namespace ccv::dec;

namespace {

struct Sent { uint64_t t; Send s; };

// The form these tests were written for: D13's X2 walk on the current
// cycle's view (c1 = 0, c1_parts 7), the model's default until DEC rev 101
// (FA rev 260 on EI-53) made the RTL's form, (c1) with fix (2), the default.
// Each test keeps the timing it was written to; the (c1) tests set c1 and
// c1_parts themselves, and run-rtl, the kernels and the SV-hosted runs hold
// the default form.
static Config walkBase() {
  Config c;
  c.c1 = 0;
  c.c1_parts = 7;
  return c;
}

struct Bench {
  Core core;
  uint64_t t = 0;
  std::map<uint64_t, Shape> shapes;          // tag -> the decoder's answer
  std::map<uint64_t, uint64_t> landed;       // tag -> landing cycle
  std::array<unsigned, kOut> ooe{};          // dec_ooe credits DEC holds
  std::vector<std::pair<uint64_t, unsigned>> ret;   // (cycle, slot) a credit lands back
  unsigned ooe_lat = 4;                      // OOE takes a uop and its credit is back this later
  bool ooe_hold = false;                     // OOE takes nothing: no credit returns
  std::array<unsigned, kOut> lat_add{};      // more latency on some slots' returns
  std::array<unsigned, kIn> fet{};           // FET's fet_dec credits
  bool fet_overrun = false;                  // FET sends without a credit (a negative input)
  uint64_t next_tag = 1;
  std::vector<Sent> log;
  std::map<unsigned, unsigned> owed;         // warp -> uops landed and not yet sent (FET's count)
  std::map<uint64_t, uint64_t> released;     // tag -> cycle its credit came back
  std::vector<Arrival> pending;              // landing this cycle
  std::map<unsigned, std::pair<uint64_t, unsigned>> last;  // warp -> (tag, uop) last sent
  std::vector<std::string> fails;
  Out out;                                   // the last cycle's
  std::vector<std::pair<uint64_t, Out>> outs;

  explicit Bench(Config c = walkBase(), const std::string &brk = "")
      : core(c, [this](const Arrival &a) { return shapes.at(a.tag); }) {
    core.brk = brk;
    ooe.fill(ccv::kCreditDepth);
    fet.fill(c.depth);
    cfgDepth = c.depth;
  }

  void fail(const std::string &m) { fails.push_back("t=" + std::to_string(t) + ": " + m); }

  /// FET lands an instruction this cycle on `slot`.
  uint64_t land(unsigned slot, unsigned warp, unsigned n = 1, bool pair = false,
                unsigned epoch = 0, bool fault = false) {
    if (fet[slot] == 0 && !fet_overrun) fail("bench: FET lands without a credit");
    if (fet[slot]) --fet[slot];
    const uint64_t tag = next_tag++;
    shapes[tag] = Shape{n, pair, fault};
    landed[tag] = t;
    owed[warp] += n;
    pending.push_back({slot, slot / kBind, warp, epoch, tag});
    return tag;
  }

  void step(bool kill_valid = false, std::optional<Kill> kill = std::nullopt) {
    for (auto it = ret.begin(); it != ret.end();)
      if (it->first <= t) { ++ooe[it->second]; it = ret.erase(it); } else ++it;
    In in;
    in.kill_valid = kill_valid;
    in.kill = kill;
    in.arrivals = pending;
    in.cred = ooe;
    out = core.cycle(t, in);
    pending.clear();
    for (const Send &s : out.sends) {
      if (ooe[s.slot] == 0) fail("send on slot " + std::to_string(s.slot) + " without a credit");
      else --ooe[s.slot];
      if (!ooe_hold) ret.push_back({t + ooe_lat + lat_add[s.slot], s.slot});
      log.push_back({t, s});
      --owed[s.warp];
      auto l = last.find(s.warp);
      if (s.uop == 0) {
        if (l != last.end() && (l->second.first >= s.tag ||
                                l->second.second + 1 != shapes[l->second.first].n))
          fail("warp " + std::to_string(s.warp) + " out of program order");
      } else if (l == last.end() || l->second.first != s.tag || l->second.second + 1 != s.uop) {
        fail("warp " + std::to_string(s.warp) + " uop out of order");
      }
      last[s.warp] = {s.tag, s.uop};
    }
    // A pair: both uops this cycle, adjacent.
    for (const Send &s : out.sends)
      if (s.pair && s.uop == 0) {
        bool ok = false;
        for (const Send &u : out.sends) ok |= u.tag == s.tag && u.uop == 1 && u.slot == s.slot + 1;
        if (!ok) fail("a pair split");
      }
    for (unsigned k = 0; k != kIn; ++k) {
      for (unsigned r = 0; r != out.release[k]; ++r) {
        ++fet[k];
        if (fet[k] > core_depth()) fail("FET holds more credits than the depth");
      }
    }
    for (uint64_t tag : out.freed) released[tag] = t;
    for (uint64_t tag : out.dropped) released[tag] = t;
    outs.push_back({t, out});
    ++t;
  }
  unsigned core_depth() const { return cfgDepth; }
  unsigned cfgDepth = ccv::kCreditDepth;

  void run(unsigned n) { for (unsigned i = 0; i != n; ++i) step(); }

  std::vector<Sent> sendsOf(uint64_t tag) const {
    std::vector<Sent> v;
    for (const Sent &s : log) if (s.s.tag == tag) v.push_back(s);
    return v;
  }
  unsigned sendsAt(uint64_t c) const {
    unsigned n = 0;
    for (const Sent &s : log) n += s.t == c;
    return n;
  }
  /// The bench's and the core's failures, for a test that expects none.
  bool clean(std::string &why) const {
    for (const auto &f : fails) { why = f; return false; }
    for (const auto &f : core.failures()) { why = f; return false; }
    return true;
  }
};

struct Result { bool pass; std::string why; };
#define EXPECT(c, msg) do { if (!(c)) return Result{false, msg}; } while (0)
#define CLEAN(b) do { std::string w_; if (!(b).clean(w_)) return Result{false, w_}; } while (0)

// D13 (12): take at t, the first uop's send at t+3 (the bypass).
Result takeToSend(const std::string &brk) {
  Bench b(walkBase(), brk);
  b.run(5);
  const uint64_t a = b.land(0, 0);
  b.run(6);
  CLEAN(b);
  auto s = b.sendsOf(a);
  EXPECT(s.size() == 1, "one uop");
  EXPECT(s[0].t == b.landed[a] + kTakeToSend, "take to send is " + std::to_string(s[0].t - b.landed[a]));
  EXPECT(b.released[a] == s[0].t, "the credit returns with the last uop");
  EXPECT(b.core.stats().bypass == 1, "the bypass bin");
  return {true, ""};
}

// A pair goes whole, on the first two adjacent credited slots after the
// uops before it (D11 (4)).
Result pairWhole(const std::string &brk) {
  Bench b(walkBase(), brk);
  b.ooe = {1, 0, 1, 0, 1, 1};
  b.ooe_hold = true;
  const uint64_t a = b.land(0, 0);
  const uint64_t p = b.land(1, 0, 2, true);
  b.run(4);
  CLEAN(b);
  auto sa = b.sendsOf(a), sp = b.sendsOf(p);
  EXPECT(sa.size() == 1 && sa[0].s.slot == 0, "the single uop on slot 0");
  EXPECT(sp.size() == 2, "the pair goes");
  EXPECT(sp[0].t == sp[1].t && sp[0].s.slot == 4 && sp[1].s.slot == 5, "the pair on slots 4, 5");
  return {true, ""};
}

// A crack goes across cycles with its cursor, as many uops as credits allow
// (D10); a fault is FET's count of identical uops (D11 (9)).
Result crackAcross(const std::string &brk) {
  Bench b(walkBase(), brk);
  b.ooe = {1, 1, 1, 0, 0, 0};
  b.ooe_lat = 3;
  b.run(3);                                 // X at 4, the pointer at 0
  const uint64_t c = b.land(0, 0, 4);
  b.run(8);
  const uint64_t f = b.land(2, 1, 3, false, 0, true);
  b.run(10);
  CLEAN(b);
  auto sc = b.sendsOf(c), sf = b.sendsOf(f);
  EXPECT(sc.size() == 4 && sf.size() == 3, "every uop goes");
  EXPECT(b.sendsAt(b.landed[c] + kTakeToSend) == 3, "three uops in the first cycle, on the three credits");
  EXPECT(sc[0].t == b.landed[c] + kTakeToSend && sc[3].t > sc[0].t, "the crack crosses cycles");
  for (const Sent &s : sf) EXPECT(s.s.fault && s.s.n == 3, "fault uops");
  EXPECT(b.core.stats().crack_split >= 1, "the crack-split bin");
  return {true, ""};
}

// The kill (D10 (5)): kill_valid at 3, the mask at 4, the clear at 5 in every
// stage (E, X2 and X1, D13 (12)); the held mask drops arrivals until the ack
// at 3 + 3 + lat.
Result killAck(const std::string &brk) {
  Config cfg = walkBase();
  Bench b(cfg, brk);
  b.run(2);
  const uint64_t x = b.land(0, 0);          // t=2: X1 at 3, X2 at 4, in E at 5
  b.step();
  const uint64_t x2 = b.land(0, 0);         // t=3: in X2 at 5
  const uint64_t y = b.land(2, 1);
  b.step(true);                             // t=3: kill_valid
  const uint64_t z = b.land(0, 0);          // t=4: in X1 at 5
  b.step(false, Kill{1u, 5});               // t=4: the mask, warp 0
  b.step();                                 // t=5: the clear
  const uint64_t w = b.land(0, 0);          // t=6: under the held mask
  b.step();
  b.run(1);                                 // t=7
  const uint64_t ack_t = 3 + 3 + cfg.arrive_lat;
  while (b.t < ack_t) b.step();
  EXPECT(!b.outs[ack_t - 1].second.ack, "no ack before 3 + 3 + lat");
  b.step();                                 // the ack's cycle
  EXPECT(b.out.ack && b.out.ack_epoch == 5, "kill_ack with its epoch at 3 + 3 + lat");
  EXPECT(ack_t - 3 <= cfg.ack_bound, "within CCV_DEC_KILL_ACK_BOUND");
  const uint64_t v = b.land(0, 0);
  b.run(4);
  EXPECT(b.out.ack, "the ack is a level");
  CLEAN(b);
  EXPECT(b.sendsOf(y).size() == 1 && b.sendsOf(y)[0].t == 3 + kTakeToSend,
         "the live warp's uop goes at 6");
  EXPECT(b.sendsOf(x).empty() && b.sendsOf(x2).empty() && b.sendsOf(z).empty() &&
             b.sendsOf(w).empty(),
         "the killed warp's instructions never go");
  EXPECT(b.released[x] == 5 && b.released[x2] == 5 && b.released[z] == 5,
         "the clear returns their credits at 5");
  EXPECT(b.released[w] == 6, "a held-mask arrival's credit returns as it lands");
  EXPECT(b.sendsOf(v).size() == 1 && b.sendsOf(v)[0].t == b.landed[v] + kTakeToSend,
         "after the ack the warp's instructions go");
  return {true, ""};
}

// The bound: an arrival latency that puts the ack past the param fails.
Result killBound(const std::string &brk) {
  (void)brk;
  Config cfg = walkBase();
  cfg.arrive_lat = cfg.ack_bound - 2;      // ack at kv + bound + 1
  Bench b(cfg);
  b.step(true);
  b.step(false, Kill{1u, 1});
  b.run(cfg.ack_bound + 2);
  EXPECT(!b.core.failures().empty(), "an ack past the bound is a failure");
  Config ok = walkBase();
  Bench c(ok);
  c.step(true);
  c.step(false, Kill{1u, 1});
  c.run(ok.ack_bound + 2);
  CLEAN(c);
  return {true, ""};
}

// Four warps share six output slots that OOE frees slowly: uops wait with
// no send held and no order broken (D11 (5)).
Result fullShare(const std::string &brk) {
  Bench b(walkBase(), brk);
  b.ooe_lat = 14;
  std::array<unsigned, kTier1> held{};      // FET's own per-warp count
  std::vector<uint64_t> tags;
  std::map<uint64_t, unsigned> warp_of;
  for (unsigned c = 0; c != 200; ++c) {
    for (unsigned k = 0; k != kTier1 && c < 60; ++k) {
      held[k] = b.owed[k];                             // landed, not yet sent
      const unsigned n = 1 + (c + k) % 3 / 2;          // ones and twos
      const unsigned slot = k * kBind + c % kBind;
      if (b.fet[slot] && held[k] + n <= ccv::prov::kDecqWarpMax) {
        tags.push_back(b.land(slot, k, n));
        warp_of[tags.back()] = k;
      }
    }
    b.step();
  }
  CLEAN(b);
  for (uint64_t tg : tags) EXPECT(b.sendsOf(tg).size() == b.shapes[tg].n, "every uop goes");
  EXPECT(b.core.stats().wait_beside > 0, "a wait beside another warp's send");
  EXPECT(b.core.stats().no_credit_head > 0, "a ready head with no credited output slot");
  EXPECT(b.core.idle(), "DEC drains");
  return {true, ""};
}

// The pointer (D11 (5)): with two credited output slots, the pointer's
// tier-1 slot with a head sends; the core asserts it every cycle.
Result pointerSends(const std::string &brk) {
  Bench b(walkBase(), brk);
  b.ooe = {1, 1, 0, 0, 0, 0};
  b.ooe_lat = 1;
  for (unsigned c = 0; c != 40; ++c) {
    for (unsigned k = 0; k != kTier1 && c < 12; ++k)
      if (b.fet[k * kBind] && b.owed[k] + 2 <= ccv::prov::kDecqWarpMax)
        b.land(k * kBind, k, 2);
    b.step();
  }
  CLEAN(b);
  // Every tier-1 slot got a turn.
  std::array<unsigned, kTier1> n{};
  for (const Sent &s : b.log) ++n[s.s.tier1];
  for (unsigned k = 0; k != kTier1; ++k) EXPECT(n[k] > 0, "every slot sends");
  return {true, ""};
}

// D11 (5) as DEC rev 98 amends it (EI-48, FA rev 183): the pointer steps
// on a cycle some tier-1 slot's buffer holds an entry at its start, and
// holds otherwise, so DEC's RTL pointer, which sleeps with its clock, stays
// the model's. Its control steps it every cycle (the old rule).
Result pointerHolds(const std::string &brk) {
  Bench b(walkBase(), brk);
  b.run(6);
  EXPECT(b.core.pointer() == 0, "empty cycles hold the pointer");
  b.ooe.fill(0);                            // no credits: the entry stays held
  b.land(0, 0);
  b.run(4);
  const unsigned p0 = b.core.pointer();
  b.run(3);
  EXPECT(b.core.pointer() == (p0 + 3) % kTier1, "a held entry steps it a slot a cycle");
  b.ooe.fill(1);                            // it drains
  b.run(10);
  const unsigned p1 = b.core.pointer();
  b.run(5);
  CLEAN(b);
  EXPECT(b.core.pointer() == p1, "empty again, it holds");
  return {true, ""};
}

// D11 (6): uops held for a warp <= CCV_P_DECQ_WARP_MAX; past it, a failure.
Result warpQueue(const std::string &brk) {
  (void)brk;
  const unsigned m = ccv::prov::kDecqWarpMax;
  Bench ok;
  ok.ooe.fill(0);
  ok.land(0, 0, 4);
  ok.land(1, 0, m - 4);
  ok.run(4);
  CLEAN(ok);
  EXPECT(ok.core.heldUops(0) == m, "the warp holds its maximum");
  Bench over;
  over.ooe.fill(0);
  over.land(0, 0, 4);
  over.land(1, 0, m - 3);
  over.run(4);
  EXPECT(!over.core.failures().empty(), "one uop past the maximum is a failure");
  return {true, ""};
}

// D12 (15), D11 (6): an instruction past the share (FET's borrow) is held
// whole, and the warp holds it alone. A second instruction landing while
// the first still holds more than the share is a failure, even within the
// weaker bound (the largest instruction's uops).
Result borrow(const std::string &brk) {
  const unsigned m = ccv::prov::kDecqWarpMax;
  Bench ok(walkBase(), brk);
  ok.ooe.fill(0);
  ok.land(0, 0, m + 2);
  ok.run(4);
  CLEAN(ok);
  EXPECT(ok.core.heldUops(0) == m + 2, "the warp holds its borrowed instruction whole");
  EXPECT(ok.core.stats().warp_borrow > 0, "bin warp_borrow");
  Bench two(walkBase(), brk);
  two.ooe.fill(0);
  two.ooe[0] = two.ooe[1] = 1;
  two.ooe_hold = true;
  two.land(0, 0, m + 2);
  two.run(6);
  EXPECT(two.core.heldUops(0) == m, "two of the borrowed instruction's uops went");
  two.land(1, 0, 1);
  two.run(4);
  bool named = false;
  for (const std::string &f : two.core.failures()) named |= f.find("D12 (15)") != std::string::npos;
  EXPECT(named, "a second instruction beside a borrow past the share is a failure");
  return {true, ""};
}

// D11 (7): each fet_dec slot's occupancy, landing to free, is at most d; the
// credit returns the cycle the entry's last uop goes.
Result occupancy(const std::string &brk) {
  Bench b(walkBase(), brk);
  b.ooe.fill(0);
  b.ooe_hold = true;
  std::vector<uint64_t> tags;
  for (unsigned i = 0; i != ccv::kCreditDepth; ++i) { tags.push_back(b.land(0, 0)); b.step(); }
  b.run(3);
  EXPECT(b.core.stats().max_occ == ccv::kCreditDepth, "the slot fills to d");
  b.ooe = {1, 0, 0, 0, 0, 0};
  b.ooe_hold = false;
  b.ooe_lat = 2;
  b.run(20);
  CLEAN(b);
  for (uint64_t tg : tags) {
    auto s = b.sendsOf(tg);
    EXPECT(s.size() == 1, "each goes");
    EXPECT(b.outs[s.back().t].second.release[0] == 1,
           "the credit returns the cycle the last uop goes");
  }
  Bench over;
  over.ooe.fill(0);
  over.fet_overrun = true;
  for (unsigned i = 0; i != ccv::kCreditDepth + 1; ++i) { over.land(0, 0); over.step(); }
  EXPECT(!over.core.failures().empty(), "d + 1 on one slot is a failure");
  return {true, ""};
}

// CCV_DEC_SEL=oldest: the head that landed earliest goes first, whatever the
// pointer (D11 (13)). Its control runs the same input under rr.
Result oldest(const std::string &brk) {
  Config c = walkBase();
  c.sel = brk == "rr" ? Sel::RR : Sel::Oldest;
  Bench b(c);
  b.ooe.fill(0);
  b.ooe_hold = true;
  const uint64_t a = b.land(6, 3);          // tier-1 slot 3, at 0
  b.step();
  const uint64_t bb = b.land(2, 1);         // tier-1 slot 1, at 1
  b.run(4);                                 // both held (the pointer steps while one is, DEC rev 98)
  for (unsigned i = 0; i != kTier1 && b.core.pointer() != 1; ++i) b.step();
  EXPECT(b.core.pointer() == 1, "the pointer at 1, before slot 3 under rr");
  b.ooe[0] = 1;
  b.run(4);
  CLEAN(b);
  EXPECT(b.sendsOf(a).size() == 1 && b.sendsOf(bb).empty(), "the oldest head goes first");
  return {true, ""};
}

// No launch flush (D10): a new warp on a tier-1 slot finds it empty, or the
// core fails; and the epoch proxy bin (D11 (10)).
Result launchAndEpoch(const std::string &brk) {
  (void)brk;
  Bench ok;
  ok.land(0, 0);
  ok.run(4);
  ok.land(0, 4);
  ok.run(4);
  CLEAN(ok);
  Bench bad(walkBase());
  bad.ooe.fill(0);
  bad.land(0, 0);
  bad.step();
  bad.land(0, 4);
  bad.run(2);
  EXPECT(!bad.core.failures().empty(), "a new warp on a slot that holds another's is a failure");
  Bench ep;
  ep.ooe.fill(0);
  ep.land(0, 0, 1, false, 0);
  ep.step();
  ep.land(0, 0, 1, false, 0);
  ep.step();
  EXPECT(ep.core.stats().epoch_change == 0, "the same epoch is not counted");
  ep.land(0, 0, 1, false, 1);
  ep.step();
  CLEAN(ep);
  EXPECT(ep.core.stats().epoch_change == 1, "a landing in another epoch is counted");
  return {true, ""};
}

// D12 (5)-(6), AR 563: one warp in a CAS loop (pairs back to back), one
// sending singles, OOE's credit returns throttled so credits run short and
// two adjacent credited slots are rare. The pair-wait flag makes every pair
// go; each warp's order holds (the bench checks it).
Result pairWait(const std::string &brk) {
  Bench b(walkBase(), brk);
  b.ooe.fill(1);
  b.ooe_lat = 3;
  b.lat_add = {0, 1, 0, 1, 0, 1};           // adjacent credits come back apart
  std::vector<uint64_t> pairs, singles;
  for (unsigned c = 0; c != 400; ++c) {
    if (c < 300) {
      if (b.owed[0] == 0 && b.fet[0]) pairs.push_back(b.land(0, 0, 2, true));
      for (unsigned s = 2; s != 4; ++s)
        if (b.fet[s] && b.owed[1] + 1 <= ccv::prov::kDecqWarpMax)
          singles.push_back(b.land(s, 1));
    }
    b.step();
  }
  unsigned done = 0;
  for (uint64_t p : pairs) done += b.sendsOf(p).size() == 2;
  EXPECT(pairs.size() >= 20 && done == pairs.size(),
         "every pair goes (" + std::to_string(done) + " of " + std::to_string(pairs.size()) + ")");
  CLEAN(b);
  for (uint64_t x : singles) EXPECT(b.sendsOf(x).size() == 1, "every single goes");
  EXPECT(b.core.stats().pair_wait > 0, "the pair-wait bin");
  EXPECT(b.core.stats().singles_held > 0, "the singles-held bin");
  return {true, ""};
}

// M0's kill bins (D9 (4)): a kill that takes a crack with its cursor inside
// it, and one that takes a pair X has flagged and not sent (half-selected).
// The crack's rest never goes; the flag goes with its pair, so the single X
// held behind it goes once the clear is done.
Result killMid(const std::string &brk) {
  {
    Bench b(walkBase(), brk);
    b.ooe = {1, 1, 1, 0, 0, 0};
    b.ooe_lat = 8;                          // no credit back before the clear
    b.run(3);
    const uint64_t c = b.land(0, 0, 4);     // X at 4 takes 3 of 4, they go at 5
    b.run(2);
    b.step(true);                           // t=5: kill_valid
    b.step(false, Kill{1u, 1});             // t=6: the mask, warp 0
    b.step();                               // t=7: the clear, cursor at 3 of 4
    b.run(16);
    CLEAN(b);
    EXPECT(b.sendsOf(c).size() == 3, "the killed crack's rest never goes (" +
                                         std::to_string(b.sendsOf(c).size()) + " sent)");
    EXPECT(b.released.count(c) && b.released[c] == 7, "its credit returns at the clear");
    EXPECT(b.core.stats().kill_mid_crack == 1, "the kill-mid-crack bin");
  }
  {
    Bench b(walkBase(), brk);
    b.ooe = {1, 0, 1, 0, 1, 0};             // no two adjacent credits: a pair waits
    b.ooe_hold = true;
    b.run(3);
    const uint64_t p = b.land(0, 0, 2, true);
    for (unsigned i = 0; i != 8 && b.core.stats().pair_wait == 0; ++i) b.step();
    EXPECT(b.core.stats().pair_wait > 0, "X flags the pair");
    const uint64_t x = b.land(2, 1);        // warp 1's single, held behind the flag
    b.run(4);
    EXPECT(b.sendsOf(x).empty(), "the single waits behind the flagged pair");
    const uint64_t kv = b.t;
    b.step(true);
    b.step(false, Kill{1u, 1});
    b.step();                               // the clear takes the flagged pair
    b.run(6);
    CLEAN(b);
    EXPECT(b.sendsOf(p).empty(), "the killed pair never goes");
    EXPECT(b.sendsOf(x).size() == 1 && b.sendsOf(x)[0].t > kv + 2,
           "the single goes once the kill took the flag");
    EXPECT(b.core.stats().kill_pair_half == 1, "the kill-pair-half bin");
  }
  return {true, ""};
}

// EI-27 (2), FA's D15 rev 75: with the head state a cycle late ((c1),
// c1_parts bit 8), a crack placed in part offers its remainder two cycles
// later, not one. Placed alone on c credited lanes, n uops go in
// k = ceil(n/c) placements over exactly 3k - 2 cycles, first send to last
// (2k - 1 with one cycle's wait): chwidth.multi at 16 on six lanes (7, not
// 5) and ld.pred over 4 (four uops) on three (4, not 3). Each remainder
// counts once in the c1_rem2 bin.
Result remTwo(const std::string &brk) {
  struct Case { const char *what; unsigned n, lanes; };
  for (const Case &cs : {Case{"chwidth.multi 16", 16, 6}, Case{"ld.pred over 4", 4, 3}}) {
    Config c = walkBase();
    c.c1 = 1;
    c.c1_parts = 15;
    Bench b(c, brk);
    for (unsigned s = cs.lanes; s != kOut; ++s) b.ooe[s] = 0;
    b.run(3);
    const uint64_t a = b.land(0, 0, cs.n);
    b.run(40);
    CLEAN(b);
    auto v = b.sendsOf(a);
    const std::string w = std::string(cs.what) + ": ";
    EXPECT(v.size() == cs.n, w + "every uop goes");
    const unsigned k = (cs.n + cs.lanes - 1) / cs.lanes;
    const uint64_t span = v.back().t - v.front().t + 1;
    EXPECT(span == 3 * k - 2, w + std::to_string(span) + " cycles, not 3k - 2 = " + std::to_string(3 * k - 2));
    for (unsigned i = 0; i + 1 < k; ++i)
      EXPECT(b.sendsAt(v.front().t + 3 * i) == cs.lanes, w + "placement " + std::to_string(i) + " fills its lanes");
    EXPECT(b.core.stats().c1_rem2 == k - 1, w + "the c1_rem2 bin is " + std::to_string(b.core.stats().c1_rem2));
  }
  return {true, ""};
}

// EI-30, DEC D15 rev 76 (b2): the slot three after the pointer is offered
// only when the other three offer nothing, and then from lane 0. Slots land
// instructions of one to five uops on every lane credited; under b2 p+3
// goes alone at lane 0 (the p3_lane0 bin) and is withheld beside another
// slot's partial fill (p3_withheld), and never sends beside another slot
// (the model's assertion). Under b1 it never goes beside or alone from the
// pointer's fourth place, and the full walk leaves both bins empty. Under
// beta (DEC rev 80 (4)) p+2 and p+3 are never walked: the beta_withheld bin
// counts a head left there with lanes credited (the model's assertion holds
// the walk to it), and every other arm leaves that bin empty.
Result walkReach(const std::string &brk) {
  for (unsigned walk : {2u, 1u, 0u, 3u}) {
    Config c = walkBase();
    c.walk = walk;
    Bench b(c, brk);
    b.ooe_lat = 2;
    unsigned seq = 0;
    for (unsigned cyc = 0; cyc != 400; ++cyc) {
      // Two phases: every slot busy (partial fills beside p+3), then one
      // slot alone (p+3 with the other three empty).
      const bool alone = (cyc / 50) % 2;
      for (unsigned k = 0; k != kTier1 && cyc < 360; ++k) {
        if (alone && k != (cyc / 100) % kTier1) continue;
        const unsigned n = 1 + (seq * 7 + k * 3) % 5;
        if (b.fet[k * kBind] && b.owed[k] + n <= ccv::prov::kDecqWarpMax) {
          b.land(k * kBind, k, n);
          ++seq;
        }
      }
      b.step();
    }
    CLEAN(b);
    const Stats &st = b.core.stats();
    const std::string w = "walk " + std::to_string(walk) + ": ";
    if (walk == 3)
      EXPECT(st.beta_withheld > 0, w + "p+2 or p+3 was never withheld (beta_withheld empty)");
    else
      EXPECT(st.beta_withheld == 0, w + "the beta_withheld bin counts " + std::to_string(st.beta_withheld));
    if (walk == 3) {
      EXPECT(st.p3_lane0 == 0, w + "the p3_lane0 bin counts " + std::to_string(st.p3_lane0));
    } else if (walk == 2) {
      EXPECT(st.p3_lane0 > 0, w + "p+3 never went alone from lane 0 (p3_lane0 empty)");
      EXPECT(st.p3_withheld > 0, w + "p+3 was never withheld beside a partial fill (p3_withheld empty)");
    } else {
      EXPECT(st.p3_lane0 == 0, w + "the p3_lane0 bin counts " + std::to_string(st.p3_lane0));
      if (walk == 0)
        EXPECT(st.p3_withheld == 0, w + "the p3_withheld bin counts " + std::to_string(st.p3_withheld));
    }
    std::array<unsigned, kTier1> n{};
    for (const Sent &s : b.log) ++n[s.s.tier1];
    for (unsigned k = 0; k != kTier1; ++k) EXPECT(n[k] > 0, w + "every slot sends");
  }
  return {true, ""};
}

struct Test {
  const char *name;
  std::function<Result(const std::string &)> fn;
  std::vector<std::string> controls;   // each must make the test fail
};

}  // namespace

int main(int argc, char **argv) {
  const std::vector<Test> tests = {
      {"take-to-send", takeToSend, {"no-bypass"}},
      {"pair-whole", pairWhole, {"split-pair"}},
      {"crack-across", crackAcross, {"no-cursor"}},
      {"kill-ack", killAck, {"late-ack", "keep-killed-e", "no-held"}},
      {"kill-bound", killBound, {}},
      {"full-share", fullShare, {"no-credit-view"}},
      {"pointer", pointerSends, {"skip-pointer"}},
      {"pointer-holds", pointerHolds, {"free-pointer"}},
      {"walk-reach", walkReach, {"b2-p3", "b2-never", "beta-p2"}},
      {"warp-queue", warpQueue, {}},
      {"borrow", borrow, {"weak-borrow"}},
      {"occupancy", occupancy, {"late-release"}},
      {"oldest", oldest, {"rr"}},
      {"launch-epoch", launchAndEpoch, {}},
      {"pair-wait", pairWait, {"no-pair-wait"}},
      {"kill-mid", killMid, {"kill-keeps-flag", "kill-spares-buffer"}},
      {"rem-two", remTwo, {"c1-rem1", "c1-rem"}},
  };
  const std::string only = argc > 1 ? argv[1] : "";
  unsigned bad = 0, n = 0, nc = 0;
  for (const Test &t : tests) {
    if (!only.empty() && only != t.name) continue;
    ++n;
    const Result r = t.fn("");
    std::printf("%-14s %s%s%s\n", t.name, r.pass ? "PASS" : "FAIL", r.pass ? "" : ": ",
                r.why.c_str());
    bad += !r.pass;
    for (const std::string &c : t.controls) {
      ++nc;
      const Result rc = t.fn(c);
      std::printf("  control %-14s %s%s%s\n", c.c_str(), rc.pass ? "PASSED (must fail)" : "fails",
                  rc.pass ? "" : ": ", rc.why.c_str());
      bad += rc.pass;
    }
  }
  std::printf("dec-test: %u tests, %u controls, %s\n", n, nc,
              bad ? "FAILED" : "all pass, every control fails");
  return bad ? 1 : 0;
}
