//===-- miu_test.cpp - unit tests of the MIU model's resources ------------===//
//
// Each test holds one structure of miu_res.h to its sentence in the MIU tab,
// and each has a negative: the broken behaviour the test must refuse.
// Run by sim/miu/run-tests.sh (the check-miu-unit job, MI-1).
//===----------------------------------------------------------------------===//
#include "miu_ids.h"
#include "miu_res.h"

#include <cstdio>
#include <cstdlib>
#include <cstring>

using namespace ccv::miu;

static int fails = 0, checks = 0;
#define CHECK(c)                                                              \
  do {                                                                        \
    ++checks;                                                                 \
    if (!(c)) {                                                               \
      ++fails;                                                                \
      std::fprintf(stderr, "%s:%d: FAIL %s\n", __FILE__, __LINE__, #c);       \
    }                                                                         \
  } while (0)

// MA-5: 10 credits a slot; an entry frees on its arrival slot; a slot
// returns at most one credit a cycle, so two frees in a cycle take two.
static void memopCredits() {
  MemopCredits mc(4, 10);
  for (unsigned i = 0; i != 10; ++i) CHECK(mc.arrive(2));
  CHECK(!mc.arrive(2));                 // the 11th on slot 2: refused
  CHECK(mc.arrive(0));                  // other slots unaffected
  CHECK(mc.heldTotal() == 11);
  CHECK(mc.free(2) && mc.free(2));      // two entries of slot 2 free at once
  CHECK(mc.owed(2) == 2);
  CHECK(!mc.arrive(2));                 // owed credits are not OOE's yet
  CHECK(mc.tick(false) == 0x4u);        // one pulse on slot 2 ...
  CHECK(mc.tick(false) == 0x4u);        // ... and the second a cycle later
  CHECK(mc.tick(false) == 0);
  CHECK(mc.owedPastOneCycles() == 1);
  CHECK(mc.arrive(2));
  CHECK(!mc.free(1));                   // slot 1 holds nothing: refused
  // The drain guard keeps one owed credit back while set.
  CHECK(mc.free(0));
  CHECK(mc.tick(true) == 0);
  CHECK(mc.tick(true) == 0);
  CHECK(mc.withheldCycles() == 2);
  CHECK(mc.tick(false) == 0x1u);
  // With two owed on the guarded slot, one still goes.
  CHECK(mc.arrive(0) && mc.arrive(0) && mc.free(0) && mc.free(0));
  CHECK(mc.tick(true) == 0x1u);
  CHECK(mc.tick(true) == 0);
}

// MA-25: entry credits per bank; a store needs an entry and a store-data
// credit; returns refill; a return past the reset count is refused.
static void bankCredits() {
  BankCredits bc(8, 16, 12);
  for (unsigned i = 0; i != 12; ++i) CHECK(bc.take(3, true));
  CHECK(!bc.can(3, true));              // store data spent
  CHECK(bc.can(3, false));              // a lookup still has entries
  for (unsigned i = 0; i != 4; ++i) CHECK(bc.take(3, false));
  CHECK(!bc.can(3, false) && !bc.take(3, false));
  CHECK(bc.can(4, true));               // banks are independent
  CHECK(bc.ret(1u << 3, 0) && bc.can(3, false) && !bc.can(3, true));
  CHECK(bc.ret(0, 1u << 3) && bc.can(3, true));
  CHECK(!bc.ret(1u << 5, 0));           // bank 5 spent nothing
  BankCredits full(8, 16, 12);
  CHECK(full.allHome());
}

// MA-8: 32 entries, fully associative, LRU.
static void tlb() {
  Tlb t(4);
  for (uint64_t p = 0; p != 4; ++p) { CHECK(!t.lookup(p)); t.fill(p); }
  CHECK(t.lookup(0));                   // 0 is now the most recent
  t.fill(9);                            // evicts 1, the least recent
  CHECK(t.holds(0) && !t.holds(1) && t.holds(9));
  t.fill(9);                            // a page held twice is one entry
  CHECK(t.holds(2) && t.holds(3));
  t.clear();
  CHECK(!t.holds(0) && !t.holds(9));
  CHECK(t.hits() == 1 && t.misses() == 4);
}

// MA-8 in the Common tab's format (AR 392): one walk at a time, oldest
// first, three dependent PTE reads at 6/13/13 bits, requests for one page
// merged, FET's wait behind a data walk counted, AR 391's extra latency.
static void walker() {
  const uint64_t base = uint64_t(0xF0) << 40, pg = uint64_t(1) << 16;
  Walker w({6, 13, 13}, base, 16);
  CHECK(w.levels() == 3 && w.vpnBits() == 32);
  CHECK(w.span() == pg * (1 + 64 + 64 * 8192));
  // VA 0x0000_8123_4567_0000: VPN 0x81234567; root idx VA[47:42] = 0x20,
  // middle VA[41:29] = 0x91a, leaf VA[28:16] = 0x0567.
  const uint64_t vpn = 0x81234567;
  CHECK((vpn >> 26) == 0x20 && ((vpn >> 13) & 0x1fff) == 0x91a && (vpn & 0x1fff) == 0x567);
  uint64_t a = 0;
  CHECK(w.idle() && !w.wantRead(a));
  w.request(vpn, Walker::kData);
  w.request(0x777, Walker::kItlb);      // waits behind the data walk
  w.request(vpn, Walker::kItlb);        // merges into the queued data walk
  w.cycle();
  CHECK(w.busy() && w.wantRead(a));
  CHECK(a == base + 0x20 * 8);          // the root: 64 entries at the base
  w.sent();
  CHECK(!w.wantRead(a));                // one read in flight at a time
  w.cycle();
  CHECK(!w.got());                      // root back: not done
  CHECK(w.wantRead(a));
  CHECK(a == base + pg * (1 + 0x20) + 0x91a * 8);   // middle node 0x20
  w.sent();
  CHECK(!w.got());
  CHECK(w.wantRead(a));
  CHECK(a == base + pg * (1 + 64 + ((vpn >> 13))) + 0x567 * 8);   // leaf node
  CHECK(a < base + w.span());
  w.sent();
  CHECK(w.got());                       // leaf back: done
  CHECK(w.doneVpn() == vpn && w.doneSrc() == (Walker::kData | Walker::kItlb));
  w.cycle();                            // the ITLB's walk starts next
  CHECK(w.busy() && w.walks() == 2);
  for (int l = 0; l != 2; ++l) { w.sent(); CHECK(!w.got()); }
  w.sent();
  CHECK(w.got() && w.doneVpn() == 0x777 && w.doneSrc() == Walker::kItlb);
  CHECK(w.itlbWaits() == 1);
  CHECK(w.idle());
  // AR 391: an extra cycle a level holds the next read back that long.
  Walker x({6, 13, 13}, base, 16, 8, 2);
  x.request(1, Walker::kData);
  x.cycle();
  CHECK(x.wantRead(a));
  x.sent();
  CHECK(!x.got());
  CHECK(!x.wantRead(a));                // waiting its extra cycles
  x.cycle();
  CHECK(!x.wantRead(a));
  x.cycle();
  CHECK(x.wantRead(a));
}

// F-SHARED (MI-46, MA rev 221): a negative .shared sum faults. The
// negative: the sum read signed (a region offset of -4 taken as before the
// region's start and so inside nothing past its end) must miss at least
// one of these faults, which the real check takes.
template <class F> static unsigned sharedCases(F fault) {
  const uint64_t size = 0xC000;                       // 48 KiB
  const uint64_t neg4 = uint64_t(0) - 4;              // base 0, disp -4
  unsigned wrong = 0;
  wrong += fault(0, 4, size);                         // the first word: no fault
  wrong += fault(0xBFFC, 4, size);                    // the last word: no fault
  wrong += !fault(0xBFFD, 4, size);                   // across the end
  wrong += !fault(0xC000, 1, size);                   // past the end
  wrong += !fault(neg4, 4, size);                     // negative: faults
  wrong += !fault(neg4 & 0xffffffffu, 1, size);       // the same, already wrapped
  wrong += !fault(uint64_t(0) - 0x10000, 4, size);    // far negative
  return wrong;
}
static void sharedFaults() {
  CHECK(sharedCases(sharedFault) == 0);
  CHECK(sharedNegative(uint64_t(0) - 4) && !sharedNegative(0xBFFC));
  // The control: the signed reading, which takes -4 as inside the region.
  auto signedRead = [](uint64_t sum, unsigned bytes, uint64_t size) {
    return int64_t(int32_t(uint32_t(sum))) + int64_t(bytes) > int64_t(size);
  };
  CHECK(sharedCases(signedRead) != 0);
}

// MA-34 (option B): 160 req_ids in the 8-bit field, in 4 interleaved
// quarters of 40 as rtl/miu/miu_ids.sv: slot s takes only ids i * 4 + s,
// never one at or past 160. Negative: the old blocked quarters (slot 1's
// first id 40, or 64 at 256 ids) would fail the residue check.
static void reqIds() {
  ccv_miu::MiuIds ids(8, 4, 160, nullptr);
  CHECK(ids.size() == 160 && ids.holds(159) && !ids.holds(160));
  unsigned seen[4] = {0, 0, 0, 0};
  bool ok = true;
  for (unsigned cyc = 0; cyc != 60; ++cyc) {
    for (unsigned s = 0; s != 4; ++s)
      if (ids.any(s)) {
        const unsigned id = ids.take(s);
        ok = ok && id < 160 && id % 4 == s && id / 4 == seen[s];
        ++seen[s];
      }
    ids.tick();
  }
  CHECK(ok);                                           // each quarter in order, interleaved
  CHECK(seen[0] == 40 && seen[1] == 40 && seen[2] == 40 && seen[3] == 40);
  CHECK(!ids.any(0) && !ids.any(3));                   // 160 taken: none past the cap
  ids.release(5);                                      // quarter 1's id 5
  ids.release(200);                                    // not the pool's: ignored
  for (unsigned i = 0; i != 4; ++i) ids.tick();
  CHECK(ids.any(1) && !ids.any(0));
  CHECK(ids.take(1) == 5);
}

// MA-61 (MA rev 361): a masked warp's memop at kill_valid + FLIGHT - 1 lands
// before the ack and is voided; with the hold one cycle short the ack leaves
// in that cycle, and the memop is past it (the directed control).
static bool flightVoids(uint64_t hold, uint64_t flight) {
  KillFlight kf(hold);
  const uint64_t k = 100, arrive = k + flight - 1;
  kf.kill(k);
  bool acked = false, voided = false;
  for (uint64_t t = k; t != k + 2 * flight + 2 && !acked; ++t) {
    const bool ack = kf.mayAck(t);     // decided on the cycle's first state
    if (t == arrive) voided = kf.open() && !ack;
    if (ack) { kf.ack(); acked = true; }
  }
  return acked && voided;
}
static void killFlight() {
  for (uint64_t f : {1u, 2u, 8u, 13u}) {
    CHECK(flightVoids(f, f));
    CHECK(!flightVoids(f - 1, f));      // negative: one cycle short
  }
  KillFlight kf(8);
  CHECK(kf.mayAck(5) && !kf.open());   // no kill: nothing to hold
  kf.kill(10);
  kf.kill(12);                          // a second kill keeps the first start
  CHECK(kf.since(17) == 7 && !kf.mayAck(17) && kf.mayAck(18));
  kf.ack();
  CHECK(!kf.open());
}

// MA rev 374 (re TI-700): the ack's floor is max(flight, ready gap). A
// ready MIU sent in the landing's cycle reaches RAU no later than the ack;
// with the flight alone (ready-after-ack) and a flight under the gap, it
// lands after it.
static void readyGap() {
  const uint64_t ack_lat = 1, k = 100;
  for (uint64_t ready_lat : {2u, 3u, 5u}) {
    const uint64_t g = readyAckGap(ready_lat, ack_lat);
    CHECK(g == ready_lat - ack_lat);
    for (uint64_t flight : {0u, 1u, 8u}) {
      KillFlight kf(flight, g);
      CHECK(kf.floor() == std::max(flight, g));
      kf.kill(k);
      uint64_t a = k;
      while (!kf.mayAck(a)) ++a;
      CHECK(!readyAfterAck(k, ready_lat, a, ack_lat));
      uint64_t b = k;
      while (!kf.mayAckFlightOnly(b)) ++b;
      CHECK(readyAfterAck(k, ready_lat, b, ack_lat) == (flight < g));   // negative
    }
  }
  CHECK(readyAckGap(1, 1) == 0 && readyAckGap(0, 1) == 0);
  // MI-100 (17): an arrival under the mask is legal within the latest
  // kill's flight only; a second kill restarts the window, not the floor.
  {
    KillFlight kf(8);
    CHECK(!kf.pastFlight(k + 100));
    kf.kill(k);
    CHECK(!kf.pastFlight(k + 8) && kf.pastFlight(k + 9));   // negative: past the flight
    kf.kill(k + 5);
    CHECK(!kf.pastFlight(k + 13) && kf.pastFlight(k + 14));
    kf.ack();
    CHECK(!kf.pastFlight(k + 100));
  }
  // MA rev 375: the directed case, today's crossings (ready 2, ack 1) with
  // the flight forced to 0. The floor at the gap: the ready sent in the
  // landing's cycle lands with the ack, which passes; the floor at 0: the
  // ack leaves at the landing and the ready lands after it, which fails.
  {
    KillFlight kf(0, readyAckGap(2, ack_lat));
    kf.kill(k);
    CHECK(!kf.mayAck(k) && kf.mayAck(k + 1));
    CHECK(!readyAfterAck(k, 2, k + 1, ack_lat));
    CHECK(kf.mayAckFlightOnly(k));
    CHECK(readyAfterAck(k, 2, k, ack_lat));    // negative: floor at 0
  }
}

// MA-63 (MA rev 376): two demotions of a warp before its first ready owe
// two readies, and the books balance; the count kept as a bit (ready-merge)
// owes one and the books fail. A kill clears the count; past kMax overflows.
static void readyOwed() {
  ReadyOwed r;
  CHECK(r.demote(3) && r.demote(3) && r.owed(3) == 2 && r.books(3));
  r.sent(3);
  CHECK(r.owed(3) == 1 && r.books(3));
  r.sent(3);
  CHECK(r.owed(3) == 0 && !r.any() && r.books(3) && r.sentN(3) == 2);
  ReadyOwed m;   // negative: ready-merge
  CHECK(m.demote(3, true) && m.books(3));
  CHECK(m.demote(3, true) && m.owed(3) == 1 && !m.books(3));
  m.sent(3);
  CHECK(!m.books(3));
  ReadyOwed k;
  CHECK(k.demote(5) && k.demote(5));
  k.kill(5);
  CHECK(k.owed(5) == 0 && k.books(5) && k.cleared(5) == 2);
  ReadyOwed o;
  for (unsigned i = 0; i != ReadyOwed::kMax; ++i) CHECK(o.demote(7));
  CHECK(!o.demote(7));   // past WA's bound of 2: the third fails (MA rev 377)
}

// MA rev 372, OA 601: the directed case for the late address. A memop the
// kill completed before its address; a new live memop on its tag before the
// late address lands (what RAU's kill completion forbids), which the check
// must catch. Then: a late address with the tag free is dropped, and an
// address of another seq clears the debt as an ordinary one.
static void lateAddr() {
  LateAddr la;
  CHECK(la.land(5, 100, true) == LateAddr::kFresh);           // nothing owed
  la.kill(5, 100);
  CHECK(la.owed(5));
  CHECK(la.land(5, 100, true) == LateAddr::kLateMeetsLive);   // the directed case
  CHECK(!la.owed(5));
  la.kill(5, 100);
  CHECK(la.land(5, 100, false) == LateAddr::kLate);           // dropped, tag free
  CHECK(la.land(5, 100, false) == LateAddr::kFresh);          // owed once only
  la.kill(6, 200);
  CHECK(la.land(6, 201, true) == LateAddr::kFresh && !la.owed(6));   // another seq
  la.kill(7, 300);
  CHECK(la.land(8, 300, true) == LateAddr::kFresh && la.owed(7));    // another tag
}

// MA-71 (MA rev 524; the cases MA rev 535 asks): the bounds count only a
// line's credited cycles, and the hash defer counts only a line that can be
// asked. Each case has its control (CCV_MIU_BREAK, as the model reads it),
// which run-tests.sh runs and must fail.
static bool brk(const char *n) {
  const char *v = std::getenv("CCV_MIU_BREAK");
  return v && std::strstr(v, n);
}
static void creditedWait() {
  const bool blind = brk("credit-blind-count");
  const uint64_t kMax = 256;
  // A yielded pass whose bank DCU starves of credit past the bound: no CHECK.
  CreditedWait y;
  y.yielded = true;
  for (unsigned c = 0; c != 1000; ++c) y.tick(false, blind);
  CHECK(!y.yieldOver(kMax));
  // The same pass, credited past the bound: the CHECK still fires.
  for (unsigned c = 0; c != 257; ++c) y.tick(true, blind);
  CHECK(y.yieldOver(kMax));
  // A dropped pass (MI-85) likewise: starved, then credited.
  CreditedWait r;
  r.reask = true;
  for (unsigned c = 0; c != 1000; ++c) r.tick(false, blind);
  CHECK(!r.reaskOver(kMax));
  for (unsigned c = 0; c != 256; ++c) r.tick(true, blind);
  CHECK(!r.reaskOver(kMax));            // at the bound, not past it
  r.tick(true, blind);
  CHECK(r.reaskOver(kMax));
  // Interleaved: 300 credited cycles among starved ones still CHECK.
  CreditedWait m;
  m.yielded = true;
  for (unsigned c = 0; c != 600; ++c) m.tick(c % 2 == 0, blind);
  CHECK(m.yieldOver(kMax));
}
static void hashDefer() {
  const bool blind = brk("defer-blind");
  // Asked hash 3 last cycle; another hash's unsent line has no credit:
  // it does not count, so hash 3 is released.
  HashDefer a;
  a.line(3, 3, true, blind);
  a.line(5, 3, false, blind);
  CHECK(a.same && !a.held());
  // The same with the other line credited (askable): hash 3 is held.
  HashDefer b;
  b.line(3, 3, true, blind);
  b.line(5, 3, true, blind);
  CHECK(b.held());
  // Only hash 3 unsent: nothing to give way to.
  HashDefer c;
  c.line(3, 3, false, blind);
  CHECK(!c.held());
}

int main() {
  memopCredits();
  bankCredits();
  tlb();
  walker();
  sharedFaults();
  reqIds();
  killFlight();
  lateAddr();
  readyGap();
  readyOwed();
  creditedWait();
  hashDefer();
  std::printf("miu unit: %d checks, %d failed\n", checks, fails);
  return fails ? 1 : 0;
}
