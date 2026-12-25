//===-- dcu_test.cpp - unit tests of dcu::Core ---------------------------===//
//
// The DCU model's timing, driven at its decoded interface, with no skeleton:
// each test lands requests and fills cycle by cycle and checks the cycle of
// every launch against the DCU tab (docs/design-snapshots/dcu-spec.md; the
// live doc wins), plus the never-happens conditions, each with a negative
// control that must fail. The kernels (tools/check-kernel.sh with the model
// in place) cover the data paths; these pin the cycles.
//
// Usage: dcu-test [-v]. Exit status 0 iff every test passes.
//===----------------------------------------------------------------------===//
#include "dcu_core.h"

#include <algorithm>
#include <array>
#include <cstdio>
#include <cstring>
#include <deque>
#include <functional>
#include <map>
#include <string>
#include <vector>

using namespace ccv::dcu;

namespace {

int g_fail = 0;
bool g_verbose = false;
std::string g_test;

/// MLC's line for an address: distinct per line.
uint8_t pat(uint64_t pa, unsigned k) { return uint8_t(((pa * 2654435761u) >> 24) + k); }

#define EXPECT(c, ...)                                                                      \
  do {                                                                                      \
    if (!(c)) {                                                                             \
      ++g_fail;                                                                             \
      std::fprintf(stderr, "FAIL %s:%d [%s] %s: ", __FILE__, __LINE__, g_test.c_str(), #c); \
      std::fprintf(stderr, __VA_ARGS__);                                                    \
      std::fputc('\n', stderr);                                                             \
    }                                                                                       \
  } while (0)

struct H : Hooks {
  std::vector<std::string> fails;
  std::map<std::string, uint64_t> bins;
  void fail(const std::string &m) override {
    fails.push_back(m);
    if (g_verbose) std::fprintf(stderr, "  core fail: %s\n", m.c_str());
  }
  void hit(const char *b, uint64_t n) override { bins[b] += n; }
  std::map<std::string, uint64_t> peaks;
  void peak(const char *b, uint64_t v) override { peaks[b] = std::max(peaks[b], v); }
};

/// A bench: the core, its inputs by cycle, and what it launched, by cycle.
struct Bench {
  H h;
  Core core;
  uint64_t t = 0;
  std::map<uint64_t, std::vector<Req>> reqs;
  std::map<uint64_t, Fill> fills;
  struct Launch { uint64_t t; Rsp r; };
  std::vector<Launch> rsps;
  std::vector<std::pair<uint64_t, Out::Notice>> notices;
  std::vector<std::pair<uint64_t, MlcReq>> mlc;
  std::map<uint64_t, Probe> probes;   ///< ccv_mlc_dcu_probe landings, by cycle
  std::vector<std::pair<uint64_t, ProbeAck>> acks;
  std::vector<std::pair<uint64_t, unsigned>> wakes;   ///< dcu_mwake launches (TI-808)
  std::map<uint64_t, uint32_t> clrs;                  ///< rau_dcu_clr beats, by cycle
  /// Answer MLC's requests itself, `mlc_lat` cycles after launch.
  bool auto_mlc = true;
  unsigned mlc_lat = 20;
  /// Hold fills to ccv_mlc_dcu_rsp's credits (CCV_CREDIT_DEPTH fill buffers),
  /// as MIU does; off, a fill lands when it is answered.
  bool fill_credits = false;
  unsigned fcred = ccv::kCreditDepth;
  std::deque<Fill> fq;
  bool mlc_block = false;   ///< hold ccv_dcu_mlc_req's credit back
  std::vector<Req> held;   ///< requests the core did not accept yet
  std::array<bool, kSlots> can{{true, true, true, true}};   ///< each rsp slot's rsp_can
  unsigned cred = 8;   ///< each rsp slot's credits offered
  /// MIU's all-slots yield (MA rev 413): no lookup offered while the level,
  /// seen 2 cycles on (DCU's flop and a link), stands.
  bool yield = false;
  bool lv1 = false, lv2 = false;
  /// The test-port classes (TpClass) the core reported since this was cleared.
  unsigned tp_seen = 0;
  explicit Bench(Config c) : core(c, h) {}

  void run(uint64_t until) {
    for (; t < until; ++t) {
      std::vector<Req> in;
      auto it = reqs.find(t);
      if (it != reqs.end()) held.insert(held.end(), it->second.begin(), it->second.end());
      if (!yield) {
        if (core.accepting()) in.swap(held);
      } else if (core.accepting() && !lv2) {   // MIU offers one lookup a slot a cycle, oldest first
        std::array<bool, kSlots> took{};
        for (auto h = held.begin(); h != held.end();)
          if (!took[h->slot]) {
            took[h->slot] = true;
            in.push_back(*h);
            h = held.erase(h);
          } else {
            ++h;
          }
      }
      std::optional<Fill> f;
      auto fi = fills.find(t);
      if (fi != fills.end()) f = fi->second;
      if (fill_credits) {   // MIU's side of ccv_mlc_dcu_rsp: a fill waits for a credit
        if (f) fq.push_back(*f);
        f.reset();
        if (fcred && !fq.empty()) {
          f = fq.front();
          fq.pop_front();
          --fcred;
        }
      }
      Ports p;
      for (unsigned s = 0; s != kSlots; ++s) {
        p.rsp_can[s] = can[s];
        p.rsp_credits[s] = cred;
        p.ntc_can[s] = true;
      }
      p.mlc_can = !mlc_block;
      if (auto ci = clrs.find(t); ci != clrs.end()) p.mon_clr = ci->second;
      std::optional<Probe> pr;
      auto pi = probes.find(t);
      if (pi != probes.end()) pr = pi->second;
      Out o = core.cycle(t, in, f, p, pr);
      tp_seen |= core.tpMask();
      lv2 = lv1;
      lv1 = o.slot_guarantee;
      if (fill_credits) fcred += o.fill_release;
      if (o.prb_ack) acks.push_back({t, *o.prb_ack});
      if (o.mwake >= 0) wakes.push_back({t, unsigned(o.mwake)});
      for (const Rsp &r : o.rsps) rsps.push_back({t, r});
      for (const auto &n : o.notices) notices.push_back({t, n});
      if (o.mlc) {
        mlc.push_back({t, *o.mlc});
        if (auto_mlc) {
          Fill x;
          x.id = o.mlc->id;
          for (unsigned k = 0; k != kLineBytes; ++k) x.line[k] = pat(o.mlc->pa, k);
          x.own = o.mlc->op == MlcOp::AcquireData || o.mlc->op == MlcOp::AcquirePerm;
          x.miss = true;
          // A launch at t lands its payload at t+2; MLC answers, landing
          // mlc_lat later.
          fills[t + mlc_lat] = x;
        }
      }
    }
  }
  /// The launch cycle of req_id's response, or ~0.
  uint64_t at(unsigned id) const {
    for (const Launch &l : rsps)
      if (l.r.req_id == id) return l.t;
    return ~uint64_t(0);
  }
  const Rsp *rsp(unsigned id) const {
    for (const Launch &l : rsps)
      if (l.r.req_id == id) return &l.r;
    return nullptr;
  }
  const Rsp *rspLast(unsigned id) const {
    const Rsp *p = nullptr;
    for (const Launch &l : rsps)
      if (l.r.req_id == id) p = &l.r;
    return p;
  }
};

Req rd(unsigned slot, unsigned id, uint64_t pa) {
  Req r;
  r.slot = slot;
  r.req_id = id;
  r.pa = pa;
  r.op = Op::Read;
  return r;
}
Req st(unsigned slot, unsigned id, uint64_t pa, unsigned byte, uint8_t v) {
  Req r = rd(slot, id, pa);
  r.op = Op::Store;
  r.mask[byte] = true;
  r.wdata[byte] = v;
  return r;
}

/// Lines of one bank (bank 0 at 8 banks: line address [9:7] = 0), distinct sets.
uint64_t bank0(unsigned i) { return uint64_t(i) * 8 * kLineBytes; }

Config cfg(unsigned hit) {
  Config c;
  c.lat_hit = hit;
  c.wp_bits = hit == 8 ? 5 : 0;
  return c;
}

/// Warm a line into L1 (a read miss and its fill), then run quiet.
void warm(Bench &b, uint64_t pa, unsigned id = 60) {
  b.reqs[b.t].push_back(rd(0, id, pa));
  b.run(b.t + 60);
}

/// Whether the core refused something with a message containing `what`.
bool refused(const Bench &b, const char *what) {
  for (const std::string &f : b.h.fails)
    if (f.find(what) != std::string::npos) return true;
  return false;
}

void test(const char *name, const std::function<void()> &f) {
  g_test = name;
  const int before = g_fail;
  f();
  if (g_verbose || g_fail != before)
    std::fprintf(stderr, "%s %s\n", g_fail == before ? "ok  " : "FAIL", name);
}

} // namespace

int main(int argc, char **argv) {
  g_verbose = argc > 1 && !std::strcmp(argv[1], "-v");

  // The hit pipes: a read hit launches at P + 2 (A, L1_HIT 7), P + 3 (C, 8;
  // predicted right) or P + 4 (B, 9). The MIU tab's L1-hit budget.
  for (unsigned hit : {7u, 8u, 9u})
    test(hit == 7 ? "hit-pipe-A" : hit == 8 ? "hit-pipe-C" : "hit-pipe-B", [&] {
      Bench b(cfg(hit));
      warm(b, 0x1000);
      const uint64_t P = b.t;
      b.reqs[P].push_back(rd(1, 1, 0x1000));
      b.run(P + 20);
      EXPECT(b.at(1) == P + hit - 5, "launched at P+%lld, want P+%u", (long long)(b.at(1) - P), hit - 5);
      EXPECT(b.rsp(1) && b.rsp(1)->hit && b.rsp(1)->data, "a hit with data");
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });

  // A miss, notices on: the read goes to MLC; the fill is noticed in its landing cycle F
  // and the refill launches at F + 1 + CCV_LAT_FILL_NOTICE (OA-23).
  test("miss-notice-refill", [] {
    Config c = cfg(9);
    c.notice = true;   // CCV_DCU_NOTICE=1: off by default (DI-4), kept working
    Bench b(c);
    b.reqs[0].push_back(rd(2, 7, 0x2000));
    b.run(100);
    EXPECT(b.mlc.size() == 1 && b.mlc[0].second.op == MlcOp::Read, "one MLC read");
    const uint64_t F = b.mlc[0].first + b.mlc_lat;
    EXPECT(b.notices.size() == 1 && b.notices[0].first == F && b.notices[0].second.slot == 2 &&
               b.notices[0].second.req_id == 7, "notice at the fill's cycle");
    EXPECT(b.at(7) == F + 1 + ccv::prov::kLatFillNotice, "refill at F+%lld",
           (long long)(b.at(7) - F));
    EXPECT(b.rsp(7) && !b.rsp(7)->hit && b.rsp(7)->mlc_miss, "a refill, not a hit");
  });

  // Un-noticed (CCV_DCU_NOTICE=0, the default), the refill answers at the floor: its valid
  // at F + CCV_LAT_FILL_NOTICE, so it launches at F + 3 (DI-4, MA rev 129).
  test("unnoticed-refill-floor", [] {
    Config c = cfg(9);
    c.notice = false;
    Bench b(c);
    b.reqs[0].push_back(rd(2, 7, 0x2000));
    b.run(100);
    EXPECT(b.mlc.size() == 1, "one MLC read");
    const uint64_t F = b.mlc[0].first + b.mlc_lat;
    EXPECT(b.notices.empty(), "no notice");
    EXPECT(b.at(7) == F + ccv::prov::kLatFillNotice - 1, "refill at F+%lld, want F+%u",
           (long long)(b.at(7) - F), ccv::prov::kLatFillNotice - 1);
  });

  // Two lookups due in one cycle to one bank: slot order; the loser waits in
  // the bank's queue and is served when the bank frees (2 cycles), late.
  test("bank-conflict-slot-order", [] {
    Bench b(cfg(9));
    warm(b, bank0(1), 60);
    warm(b, bank0(2), 61);
    const uint64_t P = b.t;
    b.reqs[P] = {rd(3, 1, bank0(1)), rd(0, 2, bank0(2))};
    b.run(P + 30);
    EXPECT(b.at(2) == P + 4, "slot 0 on time: P+%lld", (long long)(b.at(2) - P));
    EXPECT(b.at(1) == P + 6, "slot 3 a bank turn later: P+%lld", (long long)(b.at(1) - P));
    EXPECT(b.h.bins["dcu_bank_loser_s3"] == 1, "a slot-3 loser");
  });
  // Control: both granted is two accesses in one bank's busy cycles.
  test("bank-both-granted-control", [] {
    Config c = cfg(9);
    c.brk = "bank-both-granted";
    Bench b(c);
    warm(b, bank0(1), 60);
    warm(b, bank0(2), 61);
    b.reqs[b.t] = {rd(0, 1, bank0(1)), rd(1, 2, bank0(2))};
    b.run(b.t + 30);
    EXPECT(!b.h.fails.empty(), "the control must fail");
  });

  // The age bound (AR 364): a waiter under a stream of on-time hits to its
  // bank is served once it has waited CCV_DCU_BANK_AGE, blocking the stream.
  for (bool ignored : {false, true})
    test(ignored ? "bank-age-ignored-control" : "bank-age-bound", [&] {
      Config c = cfg(9);
      if (ignored) c.brk = "bank-age-ignored";
      Bench b(c);
      warm(b, bank0(1), 60);
      warm(b, bank0(2), 61);
      warm(b, bank0(3), 62);
      const uint64_t P = b.t;
      // Two lookups to bank 0 every other cycle keep it busy; id 1 loses.
      b.reqs[P] = {rd(0, 2, bank0(2)), rd(1, 1, bank0(1))};
      for (unsigned k = 1; k != 40; ++k) b.reqs[P + 2 * k] = {rd(0, 2 + k, bank0(2 + k % 2))};
      b.run(P + 120);
      const uint64_t w = b.at(1) - P;
      if (!ignored)
        EXPECT(w <= 4 + ccv::prov::kDcuBankAge + 2, "served within the bound: P+%lld", (long long)w);
      else
        EXPECT(w > 4 + ccv::prov::kDcuBankAge + 2, "the control must starve it: P+%lld", (long long)w);
      EXPECT(ignored || b.h.bins["dcu_age_block"] >= 1, "an age-bound block");
    });

  // A store hit, variant (b): the ack on the hit's cycle; the read and the
  // write deferred, read to write CCV gap (5); a later load of the line
  // waits for the write; the line is dirty and holds the store's byte.
  for (bool early : {false, true})
    test(early ? "store-write-early-control" : "store-deferred", [&] {
      Config c = cfg(9);
      if (early) c.brk = "store-write-early";
      Bench b(c);
      // Owned: a partial store miss acquires the line with its data.
      b.reqs[0].push_back(st(0, 1, 0x3000, 5, 0xaa));
      b.run(80);
      const uint64_t P = b.t;
      b.reqs[P] = {st(0, 2, 0x3000, 6, 0xbb)};
      b.reqs[P + 1] = {rd(1, 3, 0x3000)};
      b.run(P + 40);
      if (early) {
        EXPECT(!b.h.fails.empty(), "the control must fail");
        return;
      }
      EXPECT(b.at(2) == P + 4, "store ack at P+%lld", (long long)(b.at(2) - P));
      EXPECT(b.h.bins["dcu_store_write"] == 1 && b.h.bins["dcu_store_rdwr_sum"] >= 5, "write 5 after read");
      EXPECT(b.at(3) > P + 1 + 4, "the load waits for the write: P+%lld", (long long)(b.at(3) - P));
      EXPECT(b.rsp(3) && b.rsp(3)->line[5] == 0xaa && b.rsp(3)->line[6] == 0xbb, "merged bytes");
      EXPECT(b.core.dirtyLine(0x3000) && b.core.ownedLine(0x3000), "owned and dirty");
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });

  // A merged miss (MA-12): a second read of a line in flight joins its
  // buffer and is answered from the fill; one MLC request.
  test("merged-miss", [] {
    Bench b(cfg(9));
    b.reqs[0] = {rd(0, 1, 0x4000)};
    b.reqs[3] = {rd(1, 2, 0x4000)};
    b.run(80);
    EXPECT(b.mlc.size() == 1, "one MLC request, not %zu", b.mlc.size());
    EXPECT(b.rsp(1) && b.rsp(2), "both answered");
    EXPECT(b.h.bins["dcu_merged"] == 1, "one merged");
  });

  // Waiting (MA-12; slice 2, part 1): a fifth request to a line whose merge
  // list is full, and a miss with every entry in use, wait in their bank's
  // queue as miss-wait, keeping their entry credit; the channel is never
  // held. Each is answered once its fill is written or an entry frees.
  test("wait-merge-full", [] {
    Bench b(cfg(9));
    b.mlc_lat = 40;
    for (unsigned k = 0; k != 6; ++k) b.reqs[k] = {rd(k % 4, k, 0x5000)};
    b.run(15);
    EXPECT(b.core.accepting() && b.h.bins["dcu_miss_wait_list"], "waits with the merge list full, channel open");
    b.run(150);
    EXPECT(b.rsp(4) && b.rsp(5), "both answered after the fill");
    EXPECT(b.mlc.size() == 1, "one MLC request: the waiters hit the written line, not %zu", b.mlc.size());
    EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
  });
  test("wait-entries-full", [] {
    Bench b(cfg(9));
    b.mlc_lat = 60;
    b.fill_credits = true;   // 16 misses' fills, as MIU sends them (DI-48)
    for (unsigned k = 0; k != 17; ++k) b.reqs[k] = {rd(0, k, 0x10000 + uint64_t(k) * 0x80000)};
    b.run(45);
    EXPECT(b.core.accepting() && b.h.bins["dcu_miss_wait_entry"], "waits with 16 entries in use, channel open");
    b.run(200);
    EXPECT(b.rsp(16) != nullptr, "the 17th answered");
    EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
  });

  // DI-43 (the RTL's form, victim at F+2): fills to one set land a cycle
  // apart, so each snapshot waits for the fold table's margin of the one
  // before's write, oldest first, one a bank a cycle, within 3 * (NFW - 1)
  // + 2. Then nine lines more of the set fill a full set: no pick takes a
  // way written that cycle. dcu-fill-nomargin snapshots inside the margin
  // (no lookup sees it; the wait bin stays 0), dcu-fill-rsv-grant releases
  // the written way's reservation at its write, refused.
  for (const char *ctl : {(const char *)nullptr, "dcu-fill-nomargin", "dcu-fill-rsv-grant"})
    test(ctl ? (std::string(ctl) + "-control").c_str() : "fill-snap-margin", [&] {
      bool caught = false;
      uint64_t late = 0, wmax = 0;
      for (unsigned wp : {5u, 0u})
        for (unsigned gap = 1; gap != 4; ++gap) {
          Config c = cfg(wp ? 8 : 9);
          c.victim_at = 2;
          if (ctl) c.brk = ctl;
          Bench b(c);
          b.fill_credits = true;
          for (unsigned k = 0; k != 24; ++k)
            b.reqs[uint64_t(k) * gap] = {rd(0, k, 0x10000 + uint64_t(k) * c.sets * kLineBytes)};
          b.run(600);
          late += b.h.bins["dcu_fill_snap_late"];
          wmax = std::max(wmax, b.h.peaks["dcu_fill_snap_wait_max"]);
          if (refused(b, "writes this cycle")) caught = true;
          else if (!ctl || std::string(ctl) != "dcu-fill-rsv-grant")
            EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
          if (!ctl || std::string(ctl) != "dcu-fill-rsv-grant")
            EXPECT(b.rsp(23) != nullptr, "the last read answered (wp %u, gap %u)", wp, gap);
        }
      // One way a set, no fold table (so no margin): the second fill waits
      // for a free way; the first's write frees it, but the second may take
      // it only a cycle on, once the snapshot can see the write.
      {
        Config c = cfg(9);
        c.victim_at = 2;
        c.ways = 1;
        if (ctl) c.brk = ctl;
        Bench b(c);
        b.fill_credits = true;
        b.reqs[0] = {rd(0, 1, 0x10000)};
        b.reqs[1] = {rd(0, 2, 0x10000 + uint64_t(c.sets) * kLineBytes)};
        b.run(300);
        if (refused(b, "writes this cycle")) caught = true;
        else if (!ctl || std::string(ctl) != "dcu-fill-rsv-grant") {
          EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
          EXPECT(b.rsp(2) != nullptr, "the second read answered");
        }
      }
      if (g_verbose) std::fprintf(stderr, "  late %llu, wait max %llu\n", (unsigned long long)late, (unsigned long long)wmax);
      if (!ctl) EXPECT(late >= 1 && wmax >= 1 && !caught, "snapshots waited (late %llu, max %llu)",
                       (unsigned long long)late, (unsigned long long)wmax);
      else if (std::string(ctl) == "dcu-fill-nomargin") EXPECT(wmax == 0 && !caught, "no wait without the margin");
      else EXPECT(caught, "the control is refused");
    });

  // Replacement is tree-PLRU (MA-30), not true LRU. Ways 0-7 of one set fill
  // in order (the lowest invalid way first) and are read in order; then way
  // 0 is read again. PLRU's victim is way 4 (line 4); true LRU's would be
  // line 1. A ninth line of the set then evicts line 4, and line 1 still hits.
  test("plru-victim", [] {
    Bench b(cfg(9));
    const uint64_t stride = uint64_t(Config{}.sets) * kLineBytes;
    for (unsigned i = 0; i != 8; ++i) warm(b, 0x40000 + i * stride, 60 + i);
    b.reqs[b.t].push_back(rd(0, 1, 0x40000));
    b.run(b.t + 30);
    b.reqs[b.t].push_back(rd(0, 2, 0x40000 + 8 * stride));
    b.run(b.t + 60);
    b.reqs[b.t].push_back(rd(0, 3, 0x40000 + 1 * stride));
    b.run(b.t + 60);
    b.reqs[b.t].push_back(rd(0, 4, 0x40000 + 4 * stride));
    b.run(b.t + 60);
    EXPECT(b.rsp(1) && b.rsp(1)->hit, "line 0 hits");
    EXPECT(b.rsp(2) && !b.rsp(2)->hit, "line 8 misses");
    EXPECT(b.rsp(3) && b.rsp(3)->hit, "line 1 still hits (true LRU would have evicted it)");
    EXPECT(b.rsp(4) && !b.rsp(4)->hit, "line 4 was PLRU's victim");
    EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
  });

  // A hit touches PLRU a cycle after its D2 (D + 3), a bank-conflict loser
  // included, and only then (dcu_bctl's pu_q; MA's DI-26 answer). After
  // ways 0-7 fill and are read in order the victim is way 0; three reads of
  // the set in one cycle (one bank: two lose) touch ways 0, 4 and 2, each
  // moving the victim (to 4, 2, then 6). All three touch at the winner's
  // D + 3, so the victim moves once, 0 to 6. plru-at-serve, the control,
  // touches at serve: the winner at D, the losers as each is served.
  for (bool ctl : {false, true}) {
    test(ctl ? "plru-at-serve-control" : "plru-touch-at-d3", [&] {
      Config c = cfg(9);
      if (ctl) c.brk = "plru-at-serve";
      Bench b(c);
      const uint64_t stride = uint64_t(Config{}.sets) * kLineBytes, base = 0x40000;
      for (unsigned i = 0; i != 8; ++i) warm(b, base + i * stride, 60 + i);
      const unsigned v0 = b.core.victimWay(base);
      b.reqs[b.t] = {rd(0, 1, base), rd(1, 2, base + 4 * stride), rd(2, 3, base + 2 * stride)};
      std::vector<unsigned> moves;
      unsigned v = v0;
      for (uint64_t end = b.t + 40; b.t < end;) {
        b.run(b.t + 1);
        const unsigned n = b.core.victimWay(base);
        if (n != v) moves.push_back(n);
        v = n;
      }
      const bool ok = v0 == 0 && moves.size() == 1 && moves[0] == 6;
      EXPECT(b.rsp(1) && b.rsp(2) && b.rsp(3) && b.rsp(3)->hit, "all three hit");
      EXPECT(ctl ? !ok : ok, "victim %u, then %zu moves (last %u)", v0, moves.size(), moves.empty() ? 99u : moves.back());
    });
  }

  // Eviction: a dirty victim is read from its bank and written back whole.
  test("evict-writeback", [] {
    Config c = cfg(9);
    c.ways = 1;
    Bench b(c);
    b.reqs[0] = {st(0, 1, 0x6000, 0, 0x11)};
    b.run(60);
    b.reqs[60] = {rd(0, 2, 0x6000 + uint64_t(c.sets) * kLineBytes)};   // same set
    b.run(200);
    bool wb = false;
    for (const auto &m : b.mlc) wb |= m.second.op == MlcOp::Write && m.second.pa == 0x6000 &&
                                       m.second.data && m.second.line[0] == 0x11;
    EXPECT(wb, "the dirty line written back with its data");
    EXPECT(b.h.bins["dcu_evict"] == 1 && b.h.bins["dcu_evict_read"] == 1, "evicted, read");
  });

  // Way prediction (pipe C): with two lines whose folds match in one set,
  // index selection predicts the lower way; a hit on the other is a
  // mispredict: a second bank access two cycles on, answered at due + 2 with
  // the right line, as a bank-conflict loser (DI-2, AR 390). The control
  // answers at due with the predicted way's line.
  for (bool ctl : {false, true})
    test(ctl ? "wp-late-at-due-control" : "wp-mispredict", [&] {
      Config c = cfg(8);
      c.wp_recent = false;
      if (ctl) c.brk = "wp-late-at-due";
      Bench b(c);
      // Tags 1 and 67 (chunks 3 and 2) fold alike at 5 bits.
      const uint64_t a = uint64_t(1) * c.sets * kLineBytes, x = uint64_t(67) * c.sets * kLineBytes;
      warm(b, a, 60);
      warm(b, x, 61);
      const uint64_t P = b.t;
      b.reqs[P] = {rd(0, 1, x)};
      b.run(P + 20);
      const Rsp *r = b.rsp(1);
      if (ctl) {
        EXPECT(b.at(1) == P + 3 && r && r->line[0] != pat(x, 0),
               "the control answers at due with the wrong line");
        return;
      }
      EXPECT(b.at(1) == P + 5, "mispredict at due + 2: P+%lld", (long long)(b.at(1) - P));
      EXPECT(b.h.bins["dcu_wp_reread"] == 1, "one re-read");
      EXPECT(r && r->line[0] == pat(x, 0), "the true way's line");
      EXPECT(b.h.bins["dcu_wp_wrong"] == 1, "one mispredict");
    });

  // The re-read's wait bound (MA rev 565): a mispredict's re-read goes ahead
  // of aged waiters and new leads, behind at most a booked write and its
  // bank's held fills. Under a stream of hits to its bank it is served at
  // due + 2; the control lets the stream pass it, and the bound must catch it.
  for (bool ctl : {false, true})
    test(ctl ? "dcu-reread-yields-control" : "reread-wait-bound", [&] {
      Config c = cfg(8);
      c.wp_recent = false;
      if (ctl) c.brk = "dcu-reread-yields";
      Bench b(c);
      const uint64_t a = uint64_t(1) * c.sets * kLineBytes, x = uint64_t(67) * c.sets * kLineBytes;
      warm(b, a, 60);
      warm(b, x, 61);
      const uint64_t P = b.t;
      b.reqs[P] = {rd(0, 1, x)};
      for (uint64_t k = 1; k <= 60; ++k) b.reqs[P + 2 * k] = {rd(0, uint32_t(1 + k), a)};
      b.run(P + 400);
      if (ctl) {
        bool wb = false;
        for (const std::string &f : b.h.fails) wb = wb || f.find("re-read waited") != std::string::npos;
        EXPECT(wb, "the control must fail the wait bound");
        return;
      }
      EXPECT(b.h.fails.empty(), "no failure: %s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
      EXPECT(b.at(1) == P + 5, "the re-read at due + 2 under the stream: P+%lld", (long long)(b.at(1) - P));
    });

  // MA-29's candidate predictor (CCV_DCU_WAYPRED_SEL=mru): the set's most
  // recently used valid way, by LRU state alone. Two lines of one set, x the
  // more recent: a read of a mispredicts (due + 2); a read of a again hits at
  // due, since its first read made it the most recent.
  test("wp-mru", [&] {
    Config c = cfg(8);
    c.wp_mru = true;
    Bench b(c);
    const uint64_t a = uint64_t(1) * c.sets * kLineBytes, x = uint64_t(2) * c.sets * kLineBytes;
    warm(b, a, 60);
    warm(b, x, 61);
    uint64_t P = b.t;
    b.reqs[P] = {rd(0, 1, a)};
    b.run(P + 20);
    EXPECT(b.at(1) == P + 5 && b.h.bins["dcu_wp_wrong"] == 1, "a, not the MRU way: mispredict at due + 2");
    EXPECT(b.rsp(1) && b.rsp(1)->line[0] == pat(a, 0), "a's line");
    P = b.t;
    b.reqs[P] = {rd(0, 2, a)};
    b.run(P + 20);
    EXPECT(b.at(2) == P + 3 && b.h.bins["dcu_wp_wrong"] == 1, "a, now the MRU way: hit at due");
  });

  // A UE in a clean line is recovered: invalidated, refetched as a miss.
  test("ue-clean-recover", [] {
    Config c = cfg(9);
    c.ue_every = 1;
    Bench b(c);
    warm(b, 0x7000);
    b.reqs[b.t] = {rd(0, 1, 0x7000)};
    b.run(b.t + 80);
    // The first answer carries a double-bit syndrome (TI-528); the second,
    // the refetch's, is a clean miss.
    EXPECT(b.rsp(1) && b.rsp(1)->ue_first && b.rsp(1)->flip >= 0 && b.rsp(1)->flip2 >= 0,
           "first answer: a double-bit syndrome");
    EXPECT(b.h.bins["ue_recover"] == 1 && b.rspLast(1) && !b.rspLast(1)->hit && b.rspLast(1)->flip < 0 &&
               b.rspLast(1)->flip2 < 0, "recovered as a miss");
  });

  // CCV_DCU_UE_LINE (MI-149): the UE lands on the named line, once, at or
  // after its cycle; a hit on another line, or before the cycle, is clean.
  test("ue-line-aimed", [] {
    Config c = cfg(9);
    c.ue_line_set = true;
    c.ue_line = 0x7000;
    c.ue_line_at = 1000;   // past both lines' warm-up
    Bench a(c);
    warm(a, 0x7000);
    warm(a, 0x9000);
    EXPECT(a.t + 40 < c.ue_line_at, "the warm-up ends before the cycle");
    const uint64_t t0 = a.t;
    a.reqs[t0] = {rd(0, 1, 0x7000)};       // before the cycle: clean
    a.reqs[t0 + 1] = {rd(0, 2, 0x9000)};   // another line: clean
    a.run(t0 + 30);
    EXPECT(a.h.bins["ue_recover"] == 0, "no UE before the cycle or on another line");
    const uint64_t t1 = std::max(a.t, c.ue_line_at);
    a.reqs[t1] = {rd(0, 3, 0x7000)};
    a.run(t1 + 80);
    EXPECT(a.h.bins["ue_line_aimed"] == 1 && a.h.bins["ue_recover"] == 1, "the aimed line's read is the UE");
    EXPECT(a.rsp(3) && a.rsp(3)->ue_first, "its first answer carries the syndrome");
    a.reqs[a.t] = {rd(0, 4, 0x7000)};
    a.run(a.t + 80);
    EXPECT(a.h.bins["ue_line_aimed"] == 1 && a.h.bins["ue_recover"] == 1, "once only");
  });

  // A UE in a dirty line is core-fatal: DCU withholds the read (AR 389,
  // TI-487 (3)) and raises ue; the control ue-answer answers it anyway.
  for (bool ctl : {false, true})
    test(ctl ? "ue-answer-control" : "ue-dirty-withheld", [&] {
      Config c = cfg(8);
      c.ue_every = 1;
      if (ctl) c.brk = "ue-answer";
      Bench b(c);
      b.reqs[0] = {st(0, 1, 0x8000, 3, 0x5a)};   // owned and dirty
      b.run(80);
      b.reqs[b.t] = {rd(0, 2, 0x8000)};
      b.run(b.t + 40);
      EXPECT(b.h.bins["ue_fatal"] == 1, "core-fatal");
      if (ctl) EXPECT(b.rsp(2) != nullptr, "the control answers the withheld read");
      else EXPECT(b.rsp(2) == nullptr, "the read is withheld");
    });

  // CCV_DCU_UE_FATAL_AT (MI-100): the first read hit at or after the cycle is
  // core-fatal and withheld, whatever the line; one before it is answered.
  test("ue-fatal-at", [] {
    Config c2 = cfg(9);
    c2.ue_fatal_at = 200;
    Bench b2(c2);
    warm(b2, 0x7000);
    const uint64_t t0 = b2.t;
    EXPECT(t0 < c2.ue_fatal_at, "warmed before the cycle (%llu)", (unsigned long long)t0);
    b2.reqs[t0] = {rd(0, 1, 0x7000)};
    b2.reqs[c2.ue_fatal_at + 1] = {rd(0, 2, 0x7000)};
    b2.run(c2.ue_fatal_at + 40);
    EXPECT(b2.rsp(1) != nullptr, "the read before the cycle is answered");
    EXPECT(b2.rsp(2) == nullptr && b2.h.bins["ue_fatal"] == 1, "the read after it is withheld, core-fatal");
  });

  // CCV_DCU_UE_FATAL_AT on a fill's answer (MI-101, MA rev 349): a miss
  // whose fill lands past the cycle is withheld, and it fires once even
  // after an earlier core-fatal UE.
  test("ue-fatal-at-fill", [] {
    Config c = cfg(9);
    c.ue_fatal_at = 5;
    Bench b(c);
    b.reqs[0] = {rd(0, 1, 0x7000)};   // a miss: its fill lands well past 5
    b.run(120);
    EXPECT(b.rsp(1) == nullptr && b.h.bins["dcu_ue_fatal_at"] == 1, "the fill's answer is withheld");
    EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
  });
  test("ue-fatal-at-after-ue", [] {
    Config c = cfg(8);
    c.ue_every = 1;
    c.ue_fatal_at = 150;
    Bench b(c);
    b.reqs[0] = {st(0, 1, 0x8000, 3, 0x5a)};   // owned and dirty
    b.run(80);
    b.reqs[b.t] = {rd(0, 2, 0x8000)};          // the dirty line's UE: fatal
    b.run(b.t + 40);
    EXPECT(b.h.bins["ue_fatal"] == 1, "the first fatal");
    warm(b, 0x7000);
    b.reqs[std::max<uint64_t>(b.t, 151)] = {rd(0, 3, 0x7000)};
    b.run(std::max<uint64_t>(b.t, 151) + 40);
    EXPECT(b.h.bins["dcu_ue_fatal_at"] == 1 && b.h.bins["ue_fatal"] == 2 && b.rsp(3) == nullptr,
           "fires once more after the first, withheld");
  });

  // ECC (MA-28 (c), AR 401): an injected stored-bit error reaches MIU on the
  // read (its check bits are the block's), DCU counts the CE and rewrites the
  // corrected line `gap` cycles on; a read before the rewrite is not held
  // and finds the same bit (MIU corrects it the same way).
  test("ecc-ce-rewrite", [] {
    Config c = cfg(9);
    c.ecc_every = 1;
    Bench b(c);
    warm(b, 0x7000);
    const uint64_t t0 = b.t;
    b.reqs[t0] = {rd(0, 1, 0x7000)};
    b.reqs[t0 + 1] = {rd(1, 2, 0x7000)};
    b.run(t0 + 60);
    const auto *r1 = b.rsp(1), *r2 = b.rsp(2);
    EXPECT(r1 && r1->hit && r1->flip >= 0, "the first read carries the stored bit in error");
    EXPECT(b.h.bins["dcu_ce"] >= 1 && b.h.bins["dcu_ecc_write"] >= 1, "a CE counted and rewritten");
    EXPECT(r2 && r2->hit, "the second read hits");
    uint64_t t1 = 0, t2 = 0;
    for (const auto &l : b.rsps) {
      if (l.r.req_id == 1) t1 = l.t;
      if (l.r.req_id == 2) t2 = l.t;
    }
    EXPECT(t2 < t1 + c.gap && r2->flip == r1->flip, "the second read does not wait, and sees the same bit");
  });

  // MA rev 441 (2), CCV_DCU_CE_SECOND: a CE's answer is followed by a second
  // on the same req_id, the line re-read through bstm's corrector (syndrome
  // zero), a late answer within the response stage's bound of the first
  // read. ce-second-drop, the control, sends only the first.
  for (bool ctl : {false, true})
    test(ctl ? "ce-second-drop-control" : "ce-second-answer", [&] {
      Config c = cfg(9);
      c.ecc_every = 1;
      c.ce_second = true;
      c.rs_check = true;
      if (ctl) c.brk = "ce-second-drop";
      Bench b(c);
      warm(b, 0x7000);
      const uint64_t t0 = b.t;
      b.reqs[t0] = {rd(0, 1, 0x7000)};
      b.run(t0 + 80);
      std::vector<std::pair<uint64_t, const Rsp *>> a;
      for (const auto &l : b.rsps)
        if (l.r.req_id == 1) a.push_back({l.t, &l.r});
      if (ctl) {
        EXPECT(a.size() == 1 && a[0].second->flip >= 0, "the control sends only the CE answer");
        return;
      }
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
      EXPECT(a.size() == 2, "two answers on req_id 1, got %zu", a.size());
      if (a.size() != 2) return;
      EXPECT(a[0].second->flip >= 0 && a[1].second->flip < 0, "the CE answer, then the corrected one");
      EXPECT(a[0].second->line == a[1].second->line, "the same line, corrected");
      EXPECT(a[1].first - a[0].first <= b.core.rsBound(), "second %llu cycles after the first",
             (unsigned long long)(a[1].first - a[0].first));
      std::printf("  ce-second: %llu cycles after the first answer\n", (unsigned long long)(a[1].first - a[0].first));
    });

  // CCV_DCU_CE_SECOND_UE (MI-219): the CE's re-read finds a transient
  // double-bit error: three answers on the id, the CE's, the UE's (two bits
  // of one word) and the corrected line, the line kept (no refetch).
  test("ce-second-ue", [&] {
    Config c = cfg(9);
    c.ecc_every = 1;
    c.ce_second = true;
    c.ce_second_ue = true;
    c.rs_check = true;
    Bench b(c);
    warm(b, 0x7000);
    const uint64_t t0 = b.t;
    b.reqs[t0] = {rd(0, 1, 0x7000)};
    b.run(t0 + 120);
    std::vector<const Rsp *> a;
    for (const auto &l : b.rsps)
      if (l.r.req_id == 1) a.push_back(&l.r);
    EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    EXPECT(a.size() == 3, "three answers on req_id 1, got %zu", a.size());
    if (a.size() != 3) return;
    EXPECT(a[0]->flip >= 0 && a[0]->flip2 < 0, "the CE answer first");
    EXPECT(a[1]->flip >= 0 && a[1]->flip2 >= 0, "then the UE's");
    EXPECT(a[2]->flip < 0 && a[2]->flip2 < 0 && a[2]->line == a[0]->line, "then the corrected line");
    EXPECT(b.h.bins["ue_recover"] == 0 && b.h.bins["dcu_ce_second_ue"] == 1, "no refetch, one UE second");
  });

  // dcu_fix (slice 1): one rewrite in flight and one pending. Three CEs in
  // one cycle, in three banks: two are rewritten, read then written 5 cycles
  // later, and the third is counted (ce_rewrite_full) and not rewritten. The
  // control ce-rewrite-unbounded takes all three, which the model refuses.
  for (bool ctl : {false, true})
    test(ctl ? "ecc-ce-rewrite-full-control" : "ecc-ce-rewrite-full", [&] {
      Config c = cfg(9);
      c.ecc_every = 1;
      if (ctl) c.brk = "ce-rewrite-unbounded";
      Bench b(c);
      for (unsigned k = 0; k != 3; ++k) warm(b, 0x10000 + k * kLineBytes, 60 + k);
      const uint64_t t0 = b.t;
      b.reqs[t0] = {rd(0, 1, 0x10000), rd(1, 2, 0x10000 + kLineBytes), rd(2, 3, 0x10000 + 2 * kLineBytes)};
      b.run(t0 + 80);
      if (ctl) {
        EXPECT(!b.h.fails.empty(), "the model refuses a third rewrite held");
        return;
      }
      EXPECT(b.h.bins["dcu_ce"] == 3, "three CEs counted, got %llu", (unsigned long long)b.h.bins["dcu_ce"]);
      EXPECT(b.h.bins["ce_rewrite_full"] == 1, "one CE found dcu_fix full");
      EXPECT(b.h.bins["dcu_ecc_read"] == 2 && b.h.bins["dcu_ecc_write"] == 2, "two rewrites, read and written");
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });

  // Pipe C's fold compare (slice 1). Two lines of one set whose folds are
  // equal: the second's first read is a fold-match miss (it reads, and
  // discards); once both are resident, the second (the higher way) is an
  // alias mispredict, re-read at due + 2. A line of no matching fold misses
  // with no read, so its bank serves the next lookup a cycle later, not two.
  test("wp-fold-bins", [] {
    Config c = cfg(8);
    c.wp_recent = false;   // slice 1's SEL 0, the lowest matching way (TI's params change pending, DI-24)
    const unsigned k = c.wp_bits;
    Bench b(c);
    const uint64_t a = 0x50000, alias = a ^ ((uint64_t(1) | uint64_t(1) << k) << 16);
    warm(b, a, 60);
    warm(b, alias, 61);
    EXPECT(b.h.bins["dcu_wp_fold_miss"] == 1, "the alias's miss matched a's fold");
    const uint64_t P = b.t;
    b.reqs[P] = {rd(0, 1, alias)};
    b.run(P + 30);
    EXPECT(b.h.bins["dcu_wp_alias"] == 1, "an alias mispredict");
    EXPECT(b.at(1) == P + 3 + 2, "the alias answers at due + 2, at P+%lld", (long long)(b.at(1) - P));
    EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
  });
  for (bool ctl : {false, true})
    test(ctl ? "wp-nomatch-noread-control" : "wp-nomatch-noread", [&] {
      Config c = cfg(8);
      if (ctl) c.brk = "wp-nomatch-reads";
      Bench b(c);
      warm(b, bank0(1), 60);
      const uint64_t P = b.t;
      b.reqs[P] = {rd(0, 1, bank0(2)), rd(1, 2, bank0(1))};   // one bank: a no-match miss, then a hit
      b.run(P + 60);
      EXPECT(b.h.bins["dcu_wp_nomatch_miss"] >= 1, "a no-match miss");
      const uint64_t want = P + 3 + (ctl ? 2 : 1);
      if (ctl) EXPECT(b.at(2) != P + 3 + 1, "the control reads on no match: the hit waits two cycles");
      else EXPECT(b.at(2) == want, "the hit waits one cycle, at P+%lld", (long long)(b.at(2) - P));
    });

  // Two lookups due in one bank in one cycle: counted (the stub MIU sends
  // them), and refused under the MIU model, whose A2 drops all but one
  // (DI-25 (4), MA rev 156).
  for (bool strict : {false, true})
    test(strict ? "cycle-conflict-refused" : "cycle-conflict-counted", [&] {
      Config c = cfg(9);
      c.no_cycle_conflict = strict;
      Bench b(c);
      warm(b, bank0(1), 60);
      warm(b, bank0(2), 61);
      b.reqs[b.t] = {rd(0, 1, bank0(1)), rd(1, 2, bank0(2))};
      b.run(b.t + 40);
      EXPECT(b.h.bins["dcu_cycle_conflict"] == 1, "one conflict counted");
      EXPECT(b.h.fails.empty() != strict, "refused only under the MIU model");
    });

  // A late answer takes any free response slot (slice 1, response slots;
  // MIU matches by req_id). Two lookups in one bank in one cycle: slot 1's
  // loses and answers late; with slot 1 closed it goes out on slot 0. The
  // control late-own-slot keeps it on slot 1, where it never leaves.
  for (bool ctl : {false, true})
    test(ctl ? "late-any-slot-control" : "late-any-slot", [&] {
      Config c = cfg(9);
      if (ctl) c.brk = "late-own-slot";
      Bench b(c);
      warm(b, bank0(1), 60);
      warm(b, bank0(2), 61);
      b.can[1] = false;
      b.reqs[b.t] = {rd(0, 1, bank0(1)), rd(1, 2, bank0(2))};
      b.run(b.t + 40);
      if (ctl) {
        EXPECT(b.rsp(2) == nullptr, "the control holds the answer on its own slot");
        EXPECT(b.h.bins["dcu_late_holds_bank"] == 0, "a late-own-slot answer is not a bank answer");
        return;
      }
      EXPECT(b.rsp(1) && b.rsp(1)->slot == 0, "the winner on its own slot");
      EXPECT(b.rsp(2) && b.rsp(2)->slot == 0, "the loser on slot 0, the free one");
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });

  // ---- Slice 2, parts 1-2 -------------------------------------------------

  // The request to MLC: a miss's tag result is flopped at D2 (H+4 = P+1)
  // under every pipe, and its bank offers it from its head flops a cycle
  // on, so its valid launches at H+6 (P+3) at the earliest (DI-66, MA rev
  // 227: no straight offer). A second miss the same cycle, in another bank, is
  // the oldest unsent one next cycle: one a cycle.
  for (unsigned hit : {7u, 8u, 9u})
    test(hit == 7 ? "mlc-h6-A" : hit == 8 ? "mlc-h6-C" : "mlc-h6-B", [&] {
      Bench b(cfg(hit));
      b.reqs[3] = {rd(0, 1, 0x2000), rd(1, 2, 0x2080)};
      b.run(60);
      EXPECT(b.mlc.size() == 2, "two requests");
      EXPECT(b.mlc.size() == 2 && b.mlc[0].first == 6 && b.mlc[1].first == 7,
             "valids at P+%lld and P+%lld, want P+3 and P+4",
             (long long)(b.mlc.empty() ? 0 : b.mlc[0].first - 3),
             (long long)(b.mlc.size() < 2 ? 0 : b.mlc[1].first - 3));
      EXPECT(b.h.bins["dcu_mlc_earliest"] == 1, "one at D2 + 2");
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });

  // A second miss to a line merges into its entry; dcu-mshr-nomerge, the
  // control, allocates it an entry of its own, which the CHECK refuses.
  for (bool ctl : {false, true})
    test(ctl ? "dcu-mshr-nomerge-control" : "mshr-merge", [&] {
      Config c = cfg(9);
      if (ctl) c.brk = "dcu-mshr-nomerge";
      Bench b(c);
      b.reqs[0] = {rd(0, 1, 0x2000)};
      b.reqs[1] = {rd(1, 2, 0x2000)};
      b.run(80);
      if (ctl) {
        EXPECT(refused(b, "second miss buffer entry"), "the control is refused");
        return;
      }
      EXPECT(b.mlc.size() == 1 && b.h.bins["dcu_merged"] == 1, "one request, merged");
      EXPECT(b.rsp(1) && b.rsp(2), "both answered");
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });

  // Fill answers launch at F+3 at the earliest (valid at MIU at F+4);
  // dcu-fill-early answers at F+2, which the CHECK refuses.
  for (bool ctl : {false, true})
    test(ctl ? "dcu-fill-early-control" : "fill-answer-floor", [&] {
      Config c = cfg(9);
      if (ctl) c.brk = "dcu-fill-early";
      Bench b(c);
      b.reqs[0] = {rd(0, 1, 0x2000)};
      b.run(80);
      const uint64_t F = b.mlc.empty() ? 0 : b.mlc[0].first + b.mlc_lat;
      if (ctl) {
        EXPECT(refused(b, "fill answer launched at F+2"), "the control is refused");
        return;
      }
      EXPECT(b.at(1) == F + 3, "answered at F+%lld", (long long)(b.at(1) - F));
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });

  // A full merge list makes the fifth request to its line wait in its
  // bank's queue; a sixth to the line waits behind it, in order.
  // A bank loser that misses (DI-48): its tag result is known at its D2,
  // which is its bank's winner's D2; one dcu_mshr a bank takes one new miss
  // a cycle (MA-34), so the loser's miss waits in its bank's queue and
  // retries on port 0, after the winner's, and its slot's next miss
  // (another bank, a cycle or more later) is unaffected.
  // dcu-bank-two-miss lets the loser's miss in beside the winner's, which
  // the CHECK in startMiss refuses. dcu-loser-miss-late decides the loser's
  // miss at its access, a late miss that retries on port 0 (MA-33): the
  // same outcome, no id reused.
  for (const char *brk : {"", "dcu-bank-two-miss", "dcu-loser-miss-late"})
    test(!*brk ? "loser-miss-retry" : std::string(brk) == "dcu-bank-two-miss" ? "dcu-bank-two-miss-control"
                                                                               : "dcu-loser-miss-late-control",
         [&] {
      const std::string k = brk;
      unsigned caught = 0, two = 0, late = 0, busy = 0;
      for (unsigned d = 1; d != 5; ++d) {
        Config c = cfg(9);
        c.brk = k;
        Bench b(c);
        b.reqs[0] = {rd(0, 1, bank0(1)), rd(3, 2, bank0(2))};   // slot 3 loses bank 0
        b.reqs[d] = {rd(3, 3, bank0(3) + kLineBytes)};          // its next miss, bank 1
        b.run(120);
        if (refused(b, "offered while in use")) ++caught;
        if (refused(b, "started two misses")) ++two;
        busy += b.h.bins["dcu_bank_miss_busy"] != 0;
        uint64_t t1 = ~uint64_t(0), t2 = ~uint64_t(0);
        for (const auto &m : b.mlc) {
          if (m.second.pa == bank0(1)) t1 = m.first;
          if (m.second.pa == bank0(2)) t2 = m.first;
        }
        if (g_verbose) std::fprintf(stderr, "  d %u: winner's MLC request at %llu, loser's at %llu\n", d,
                                    (unsigned long long)t1, (unsigned long long)t2);
        if (t2 > t1 + 1 && t2 != ~uint64_t(0)) ++late;
        if (k != "dcu-bank-two-miss") {
          EXPECT(b.h.fails.empty(), "d %u: %s", d, b.h.fails.empty() ? "" : b.h.fails[0].c_str());
          EXPECT(b.rsp(1) && b.rsp(2) && b.rsp(3), "d %u: every read answered", d);
        }
      }
      if (k == "dcu-bank-two-miss") {
        EXPECT(two == 4, "the control's second miss in bank 0 is refused (%u of 4)", two);
        return;
      }
      EXPECT(late == 4 && caught == 0, "the loser's miss leaves after the winner's (%u of 4), no id reused (%u)",
             late, caught);
      if (k.empty()) EXPECT(busy == 4, "the loser waits for its bank's port (%u of 4)", busy);
    });

  // dcu-miss-reorder lets the sixth pass, which the CHECK refuses.
  for (bool ctl : {false, true})
    test(ctl ? "dcu-miss-reorder-control" : "miss-wait-order", [&] {
      Config c = cfg(9);
      if (ctl) c.brk = "dcu-miss-reorder";
      Bench b(c);
      b.mlc_lat = 40;
      for (unsigned k = 0; k != 4; ++k) b.reqs[k] = {rd(0, k, 0x2000)};
      b.reqs[4] = {rd(0, 4, 0x2000)};
      b.reqs[6] = {rd(0, 5, 0x2000)};
      b.run(120);
      if (ctl) {
        EXPECT(refused(b, "passed a waiting one"), "the control is refused");
        return;
      }
      EXPECT(b.h.bins["dcu_miss_wait_list"] >= 1, "the fifth waits for room in the list");
      EXPECT(b.rsp(4) && b.rsp(5) && b.at(4) <= b.at(5), "answered in order");
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });

  // Tag-stale (slice 2, part 1): a lookup that lost its bank with a hit on
  // a clean victim's way, and reads after the fill's write, looks up again
  // and misses. dcu-fill-nostale reads the fill's line under the victim's
  // tag. One way a set, so the victim is the set's only line.
  for (bool ctl : {false, true})
    test(ctl ? "dcu-fill-nostale-control" : "tag-stale-relook", [&] {
      Config c = cfg(9);
      c.ways = 1;
      if (ctl) c.brk = "dcu-fill-nostale";
      Bench b(c);
      const uint64_t v = bank0(1), n = v + uint64_t(c.sets) * kLineBytes, o = bank0(2);
      warm(b, v, 60);
      warm(b, o, 61);
      const uint64_t P = b.t;
      b.reqs[P] = {rd(0, 1, n)};
      b.run(P + 4);   // its request launched (H+6)
      const uint64_t F = b.mlc.back().first + b.mlc_lat;
      // Under B, D = P + 1: both lookups' D is F + 2, after the victim's
      // choice (F + 1); the victim's lookup loses the bank to o's. (A cycle
      // later past lag 1: the fill's write waits for the dirty bit's flop.)
      const uint64_t A = F + 1 + (c.vdirty_lag > 1 ? c.vdirty_lag - 1 : 0);
      b.reqs[A] = {rd(0, 2, o), rd(1, 3, v)};
      b.run(F + 80);
      const Rsp *r = b.rsp(3);
      if (ctl) {
        EXPECT(r && r->hit && r->line[0] != pat(v, 0), "the control reads the fill's line");
        return;
      }
      EXPECT(b.h.bins["dcu_tag_stale"] == 1 && b.h.bins["dcu_tag_stale_relook"] == 1,
             "marked stale (%llu), looked up again (%llu)",
             (unsigned long long)b.h.bins["dcu_tag_stale"],
             (unsigned long long)b.h.bins["dcu_tag_stale_relook"]);
      EXPECT(r && !r->hit && r->line[0] == pat(v, 0), "a miss, refilled with its own line");
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });

  // A late lookup's miss (MA-33): tag-stale's relook misses at its access,
  // cycles past its D, so it waits and retries on port 0, and its slot's
  // next miss (its bank's, MA-34) has the bank's offer to itself.
  // (dcu-late-miss-port, its control, is retired: per bank the two never
  // share a D2; DCU tab rev 148, DI-61.)
  // MA-34 (DI-58): a miss buffer id's bank is its line's bank, checked at
  // allocation and on MLC's answer. dcu-miss-other-bank, the control, takes
  // another bank's offered id: refused at the miss and at its fill.
  for (const char *brk : {"", "dcu-miss-other-bank"})
    test(*brk ? "dcu-miss-other-bank-control" : "miss-id-bank", [brk] {
      Config c = cfg(9);
      c.brk = brk;
      Bench b(c);
      b.reqs[0].push_back(rd(0, 7, 0x2000));
      b.run(100);
      size_t alloc = 0, ans = 0;
      for (const auto &f : b.h.fails) {
        alloc += f.find("miss buffer id") != std::string::npos;
        ans += f.find("MLC answered req_id") != std::string::npos;
      }
      if (*brk) {
        EXPECT(alloc == 1 && ans == 1, "the control is caught at allocation (%zu) and fill (%zu)", alloc, ans);
      } else {
        EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
        EXPECT(b.rsp(7) && !b.rsp(7)->hit, "the miss is answered");
      }
    });

  test("late-miss-retry", [&] {
      unsigned retried = 0;
      for (unsigned d = 0; d != 8; ++d) {
        Config c = cfg(9);
        c.ways = 1;
        Bench b(c);
        const uint64_t v = bank0(1), n = v + uint64_t(c.sets) * kLineBytes, o = bank0(2);
        const uint64_t x = bank0(3);   // bank 0, its own set
        warm(b, v, 60);
        warm(b, o, 61);
        const uint64_t P = b.t;
        b.reqs[P] = {rd(0, 1, n)};
        b.run(P + 4);
        const uint64_t F = b.mlc.back().first + b.mlc_lat;
          const uint64_t A = F + 1 + (c.vdirty_lag > 1 ? c.vdirty_lag - 1 : 0);
        b.reqs[A] = {rd(0, 2, o), rd(1, 3, v)};
        b.reqs[A + d].push_back(rd(1, 4, x));
        b.run(F + 120);
        retried += b.h.bins["dcu_late_miss_retry"] != 0;
        {
          EXPECT(b.h.fails.empty(), "d %u: %s", d, b.h.fails.empty() ? "" : b.h.fails[0].c_str());
          EXPECT(b.rsp(2) && b.rsp(3) && b.rsp(4), "d %u: every read answered", d);
          const Rsp *r = b.rsp(3);
          EXPECT(r && !r->hit && r->line[0] == pat(v, 0), "d %u: the relook misses, refilled", d);
        }
      }
      EXPECT(retried == 8, "the late miss retries on port 0: %u of 8", retried);
    });

  // Part 2's controls on one dirty eviction: one way a set, a store makes
  // the line dirty, a read of another line of its set evicts it.
  struct Evict {
    Config c;
    Bench b;
    uint64_t F = 0;
    static Config conf(const char *brk, unsigned ue_evict) {
      Config c = cfg(9);
      c.ways = 1;
      c.ue_evict_every = ue_evict;
      if (brk) c.brk = brk;
      return c;
    }
    explicit Evict(const char *brk, unsigned ue_evict = 0) : c(conf(brk, ue_evict)), b(c) {
      b.reqs[0] = {st(0, 1, 0x6000, 0, 0x11)};
      b.run(60);
      b.reqs[60] = {rd(0, 2, 0x6000 + uint64_t(c.sets) * kLineBytes)};
      b.run(64);
      F = b.mlc.back().first + b.mlc_lat;
    }
    bool wroteBack() const {
      for (const auto &m : b.mlc)
        if (m.second.op == MlcOp::Write && m.second.pa == 0x6000 && m.second.line[0] == 0x11) return true;
      return false;
    }
  };
  // DI-42: a read of a line just filled, its D0 in the fill's fold write
  // cycle or the next, takes the re-read (late, answered); dcu-ft-margin
  // answers it from the margin's read, refused. Swept over the read's issue.
  for (bool ctl : {false, true})
    test(ctl ? "dcu-ft-margin-control" : "ft-margin-reread", [&] {
      unsigned hits = 0, refusals = 0;
      for (uint64_t t = 1; t < 80; ++t) {
        Config c = cfg(8);   // pipe C: the fold table
        if (ctl) c.brk = "dcu-ft-margin";
        Bench b(c);
        b.reqs[0] = {rd(0, 1, 0x6000)};
        b.reqs[t] = {rd(1, 2, 0x6000)};
        b.run(t + 120);
        if (b.h.bins["dcu_ft_margin_reread"]) {
          ++hits;
          EXPECT(b.rsp(2), "the re-read answers (issue %llu)", (unsigned long long)t);
        }
        if (refused(b, "write margin")) ++refusals;
        else if (!ctl) EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
      }
      if (ctl) EXPECT(refusals >= 1, "the control is refused");
      else EXPECT(hits >= 1 && refusals == 0, "a read in the margin re-read (%u)", hits);
    });
  for (bool ctl : {false, true})
    test(ctl ? "dcu-wb-drop-control" : "wb-sent", [&] {
      Evict e(ctl ? "dcu-wb-drop" : nullptr);
      e.b.run(200);
      EXPECT(e.wroteBack() != ctl, ctl ? "the control drops the line" : "the line written back");
      if (!ctl) EXPECT(e.b.h.fails.empty(), "%s", e.b.h.fails.empty() ? "" : e.b.h.fails[0].c_str());
    });
  // A UE in the dirty victim's read (DI-185, MA rev 509; AR 370): core-fatal,
  // its writeback never sent and its fill's write withheld, so the way keeps
  // the victim: a later load of it hits with its data. The fill's own load
  // is still answered from its buffer. wb-ue-writes-fill, the control,
  // writes the fill, and the later load misses.
  for (bool ctl : {false, true})
    test(ctl ? "wb-ue-writes-fill-control" : "ue-evict-read", [&] {
      Evict e(ctl ? "wb-ue-writes-fill" : nullptr, 1);
      e.b.run(200);
      EXPECT(e.b.h.bins["dcu_ue_evict_read"] == 1 && e.b.h.bins["ue_fatal"] == 1, "core-fatal in the victim's read");
      EXPECT(!e.wroteBack(), "the writeback is never sent");
      EXPECT(e.b.rsp(2) && e.b.rsp(2)->data, "the fill's load is answered from its buffer");
      e.b.reqs[e.b.t] = {rd(0, 3, 0x6000)};
      e.b.run(e.b.t + 40);
      if (ctl) {
        EXPECT(e.b.h.bins["dcu_fill_write_withheld"] == 0, "the control wrote the fill");
        EXPECT(e.b.rsp(3) && !e.b.rsp(3)->hit, "the control replaced the victim: its later load misses");
      } else {
        EXPECT(e.b.h.bins["dcu_fill_write_withheld"] == 1, "the fill's write withheld");
        EXPECT(e.b.rsp(3) && e.b.rsp(3)->hit && e.b.rsp(3)->data && e.b.rsp(3)->line[0] == 0x11,
               "the way kept the victim: its later load hits with its data");
        EXPECT(e.b.h.fails.empty(), "%s", e.b.h.fails.empty() ? "" : e.b.h.fails[0].c_str());
      }
    });
  for (bool ctl : {false, true})
    test(ctl ? "dcu-wb-early-control" : "wb-read-first", [&] {
      Evict e(ctl ? "dcu-wb-early" : nullptr);
      e.b.run(200);
      if (ctl) {
        EXPECT(refused(e.b, "before its read"), "the control is refused");
        return;
      }
      EXPECT(e.b.h.bins["dcu_fill_wait_victim"] == 1 && e.wroteBack(), "read, then written");
      EXPECT(e.b.h.fails.empty(), "%s", e.b.h.fails.empty() ? "" : e.b.h.fails[0].c_str());
    });
  // A miss to the line in writeback waits for MLC's ack (its own request
  // after the writeback's); dcu-wb-refetch fetches it at once, refused.
  for (bool ctl : {false, true})
    test(ctl ? "dcu-wb-refetch-control" : "wb-then-refetch", [&] {
      Evict e(ctl ? "dcu-wb-refetch" : nullptr);
      e.b.run(e.F + 8);
      e.b.reqs[e.b.t] = {rd(0, 3, 0x6000)};
      e.b.run(e.b.t + 150);
      if (ctl) {
        EXPECT(refused(e.b, "second miss buffer entry"), "the control is refused");
        return;
      }
      EXPECT(e.b.h.bins["dcu_miss_wait_wb"] >= 1, "it waited for the writeback");
      EXPECT(e.b.rsp(3) && e.b.mlc.back().second.op == MlcOp::Read && e.b.mlc.back().second.pa == 0x6000,
             "answered, from a read sent after the writeback");
      EXPECT(e.b.h.fails.empty(), "%s", e.b.h.fails.empty() ? "" : e.b.h.fails[0].c_str());
    });
  // A store hitting the reserved dirty victim waits (miss-wait) and looks
  // up again after the fill's write, then after the writeback's ack;
  // dcu-wb-store lets it write the reserved victim, refused.
  for (bool ctl : {false, true})
    test(ctl ? "dcu-wb-store-control" : "wb-store-waits", [&] {
      Evict e(ctl ? "dcu-wb-store" : nullptr);
      e.b.run(e.F + 3 + e.c.vdirty_lag);   // after the victim's read (F+3, later by the dirty bit's lag), before W
      e.b.reqs[e.b.t] = {st(0, 3, 0x6000, 1, 0x22)};
      e.b.run(e.b.t + 200);
      if (ctl) {
        EXPECT(!e.b.h.fails.empty(), "the control is refused");
        return;
      }
      EXPECT(e.b.h.bins["dcu_store_rsv_wait"] >= 1, "the store waited");
      EXPECT(e.wroteBack() && e.b.rsp(3), "written back, the store answered");
      EXPECT(e.b.h.fails.empty(), "%s", e.b.h.fails.empty() ? "" : e.b.h.fails[0].c_str());
    });

  // A load behind a store waiting on its line's reserved dirty victim waits
  // behind it and sees its data (DI-76, MA-38 (1)); dcu-st-rsv-noorder lets
  // the load hit the still-present line first, refused.
  for (bool ctl : {false, true})
    test(ctl ? "dcu-st-rsv-noorder-control" : "load-after-rsv-store", [&] {
      Evict e(ctl ? "dcu-st-rsv-noorder" : nullptr);
      e.b.run(e.F + 3 + e.c.vdirty_lag);   // after the victim's read (F+3, later by the dirty bit's lag), before W
      const uint64_t P = e.b.t;
      e.b.reqs[P] = {st(0, 3, 0x6000, 1, 0x22)};
      e.b.reqs[P + 1] = {rd(1, 4, 0x6000)};
      e.b.run(P + 300);
      if (ctl) {
        EXPECT(refused(e.b, "older store waiting on its victim"), "the control is refused");
        return;
      }
      EXPECT(e.b.h.bins["dcu_store_rsv_wait"] >= 1, "the store waited");
      EXPECT(e.b.rsp(4) && e.b.rsp(4)->line[1] == 0x22, "the load sees the store");
      EXPECT(e.b.h.fails.empty(), "%s", e.b.h.fails.empty() ? "" : e.b.h.fails[0].c_str());
    });

  // ---- Slice 2, part 3 -----------------------------------------------------

  // An exclusive read (an atomic's A1) misses with AcquireData: an owned,
  // clean line.
  auto excl = [](unsigned slot, unsigned id, uint64_t pa) {
    Req r = rd(slot, id, pa);
    r.op = Op::AtomRead;
    return r;
  };
  auto own = [&](Bench &b, uint64_t pa, unsigned id) {
    b.reqs[b.t].push_back(excl(0, id, pa));
    b.run(b.t + 60);
  };

  // ownership_granted (MA rev 458): 1 iff an exclusive request is answered
  // on a line DCU holds exclusive. A shared line's AtomRead misses, and the
  // AcquireData fill answers it hit 0, owned; the next hits, owned; a load
  // never. excl-answer-shared, the control, answers an AtomRead hit from a
  // shared line, and the CHECK refuses it.
  for (bool ctl : {false, true})
    test(ctl ? "excl-answer-shared-control" : "excl-answer-owned", [&] {
      Config c = cfg(9);
      if (ctl) c.brk = "excl-answer-shared";
      Bench b(c);
      const uint64_t pa = bank0(3);
      warm(b, pa);   // shared: a load's fill
      EXPECT(!b.core.ownedLine(pa), "the warmed line is shared");
      b.reqs[b.t].push_back(excl(0, 1, pa));
      b.run(b.t + 60);
      if (ctl) {
        EXPECT(refused(b, "does not hold exclusive"), "the control is refused");
        return;
      }
      EXPECT(b.rsp(1) && !b.rsp(1)->hit && b.rsp(1)->own, "the acquire's fill answer grants ownership");
      b.reqs[b.t].push_back(excl(0, 2, pa));
      b.reqs[b.t + 1].push_back(rd(1, 3, pa));
      b.run(b.t + 40);
      EXPECT(b.rsp(2) && b.rsp(2)->hit && b.rsp(2)->own, "the owned line's AtomRead hits, owned");
      EXPECT(b.rsp(3) && b.rsp(3)->hit && !b.rsp(3)->own, "a load is never granted ownership");
      EXPECT(b.h.bins["dcu_excl_hit"] >= 1, "dcu_excl_hit");
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });

  // Store hits book their writes at the read: exactly the gap on, at most
  // two a bank between read and write. Three store hits in one bank: reads
  // at R and R+2, the third once the first write is done.
  test("store-hit-bookings", [&] {
    Bench b(cfg(9));
    for (unsigned i = 1; i != 4; ++i) own(b, bank0(i), 60 + i);
    const uint64_t P = b.t;
    b.reqs[P] = {st(0, 1, bank0(1), 0, 1)};
    b.reqs[P + 1] = {st(0, 2, bank0(2), 0, 2)};
    b.reqs[P + 2] = {st(0, 3, bank0(3), 0, 3)};
    b.run(P + 40);
    EXPECT(b.rsp(1) && b.rsp(2) && b.rsp(3) && b.rsp(1)->hit && !b.rsp(1)->data, "three acks, hit, no data");
    EXPECT(b.h.peaks["dcu_store_booked_max"] == 2, "two bookings at most (%llu)",
           (unsigned long long)b.h.peaks["dcu_store_booked_max"]);
    EXPECT(b.h.bins["dcu_store_write"] == 3, "three writes");
    EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
  });

  // A UE in a store hit's merge read (WA-24 (23), DI-95, DI-96; MA rev 343):
  // core-fatal, the store acked at its contract but never merged over the
  // lost bytes, and only that read withheld, so a later load of the line
  // reads the pre-store data (harmless, the core is dead). The control
  // dcu-ue-merge-write merges it anyway, which the load then sees.
  for (bool ctl : {false, true})
    test(ctl ? "dcu-ue-merge-write-control" : "ue-merge-read", [&] {
      Config c = cfg(9);
      c.ue_merge_every = 1;
      if (ctl) c.brk = "dcu-ue-merge-write";
      Bench b(c);
      own(b, bank0(1), 61);
      const uint64_t P = b.t;
      b.reqs[P] = {st(0, 1, bank0(1), 0, 0x5a)};
      b.run(P + 40);
      b.reqs[b.t] = {rd(0, 2, bank0(1))};
      b.run(b.t + 40);
      EXPECT(b.rsp(1) && b.rsp(1)->hit && !b.rsp(1)->data, "the store's ack at its contract");
      EXPECT(b.h.bins["dcu_ue_merge_read"] == 1 && b.h.bins["ue_fatal"] == 1, "core-fatal in the merge read");
      EXPECT(b.h.peaks.count("dcu_store_read_wait_max"), "the store's queue wait measured");
      EXPECT(b.rsp(2) && b.rsp(2)->data, "the later load is answered (only the merge read withheld)");
      if (b.rsp(2) && b.rsp(2)->data) {
        if (ctl) EXPECT(b.rsp(2)->line[0] == 0x5a, "the control wrote the store");
        else EXPECT(b.rsp(2)->line[0] != 0x5a, "the store never wrote over the lost bytes");
      }
    });

  // CCV_DCU_ST_CONFLICT (AR 484 (4)): a store hit waits k cycles in its bank
  // queue, its ack still at the contract, its write the gap after its read.
  test("st-conflict-wait", [&] {
    Config c = cfg(9);
    c.st_conflict = 12;
    Bench b(c);
    own(b, bank0(1), 61);
    const uint64_t P = b.t;
    b.reqs[P] = {st(0, 1, bank0(1), 0, 0x5a)};
    b.run(P + 60);
    EXPECT(b.rsp(1) && b.rsp(1)->hit, "acked");
    EXPECT(b.h.peaks["dcu_store_read_wait_max"] == 12, "waited 12 (%llu)",
           (unsigned long long)b.h.peaks["dcu_store_read_wait_max"]);
    EXPECT(b.h.bins["dcu_store_write"] == 1 && b.h.fails.empty(), "written, no CHECK");
  });

  // The proposed CCV_DCU_ST_WAIT_MAX (AR 484 (4), MA-60, DI-102):
  // BANK_AGE + 2 (2 (QDEPTH - 1) + 2 + 1 + 2 MSHR_PER_BANK) = 146; a store
  // hit held one cycle past it (CCV_DCU_ST_CONFLICT, the control) is refused.
  test("st-read-bound-control", [&] {
    Config c = cfg(9);
    c.st_conflict = c.age + 2 * (2 * (c.qdepth - 1) + 2 + 1 + 2 * ccv::kDcuMshrPerBank) + 1;
    Bench b(c);
    own(b, bank0(1), 61);
    b.reqs[b.t] = {st(0, 1, bank0(1), 0, 0x5a)};
    b.run(b.t + 220);
    EXPECT(refused(b, "past the bound"), "the control is refused");
  });

  // Three back-to-back same-bank store hits with loads behind them, under
  // CCV_DCU_ORDER_FIFO 1 (DI-189 (4), MA rev 514): the bk-starved idle case,
  // the head waiting on dcu_bord's two bookings. Every store reads within
  // CCV_DCU_STORE_READ_BOUND, every load behind it is answered after it, and
  // the bound's CHECK stays live.
  for (unsigned k : {0u, 2u})
  test(k ? "st-three-fifo-bound-ready2" : "st-three-fifo-bound", [&] {
    Config c = cfg(9);
    c.order_fifo = 1;
    c.st_ready = k;   // MA rev 515 (ii): the store leads' kept accesses too
    Bench b(c);
    for (unsigned i = 1; i <= 3; ++i) own(b, bank0(i), 60 + i);
    const uint64_t P = b.t;
    for (unsigned i = 1; i <= 3; ++i) b.reqs[P + i - 1] = {st(0, i, bank0(i), 0, uint8_t(0x50 + i))};
    for (unsigned i = 1; i <= 3; ++i) b.reqs[P + 2 + i] = {rd(0, 10 + i, bank0(i))};
    b.run(P + 120);
    for (unsigned i = 1; i <= 3; ++i) {
      EXPECT(b.rsp(i) && b.rsp(i)->hit && !b.rsp(i)->data, "store %u acked", i);
      EXPECT(b.rsp(10 + i) && b.rsp(10 + i)->data && b.rsp(10 + i)->line[0] == 0x50 + i,
             "load %u behind its store sees it", i);
    }
    EXPECT(b.h.bins["dcu_store_write"] == 3, "three writes (%llu)", (unsigned long long)b.h.bins["dcu_store_write"]);
    if (k) EXPECT(b.h.bins["dcu_store_lead_access"] >= 1, "a store lead took its own access (none held it)");
    if (k) EXPECT(b.h.bins["dcu_store_lead_access"] + b.h.bins["dcu_store_lead_lost"] == 3,
                  "each store lead took its access or lost (%llu, %llu)",
                  (unsigned long long)b.h.bins["dcu_store_lead_access"], (unsigned long long)b.h.bins["dcu_store_lead_lost"]);
    else EXPECT(!b.h.bins.count("dcu_store_lead_access"), "no store lead access at k 0");
    EXPECT(b.h.peaks["dcu_store_read_wait_max"] <= b.core.srBound(), "within the bound (%llu of %u)",
           (unsigned long long)b.h.peaks["dcu_store_read_wait_max"], b.core.srBound());
    EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
  });

  // CCV_DCU_ORDER_LATE (DI-190 (A)): a load lead held behind an older store
  // of its line takes its D0 cycle anyway (wasted) and still waits as a
  // loser, answered after the store.
  test("order-late-waste", [&] {
    Config c = cfg(9);
    c.order_fifo = 1;
    c.order_late = true;
    Bench b(c);
    own(b, bank0(1), 61);
    const uint64_t P = b.t;
    b.reqs[P] = {st(0, 1, bank0(1), 0, 0x5a)};
    b.reqs[P + 3] = {rd(0, 2, bank0(1))};   // two cycles behind: the store's head holds one (store_hold 3) and gl_q one (MA rev 581 (a))
    b.run(P + 60);
    EXPECT(b.h.bins["dcu_order_late_waste"] >= 1, "the held lead's cycle wasted (%llu)",
           (unsigned long long)b.h.bins["dcu_order_late_waste"]);
    EXPECT(b.rsp(2) && b.rsp(2)->data && b.rsp(2)->line[0] == 0x5a, "the load sees the store");
    EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
  });

  // MA rev 581 (a): dcu_bctl's gl_q, the pin check's cycle. A store hit's
  // read is granted a cycle later than without it (CCV_DCU_STORE_GL=0,
  // pricing only): its ack (at its lookup) stays, and a younger load of its
  // line, ordered behind the write, moves by one.
  test("store-gl", [&] {
    uint64_t ack[2] = {0, 0}, ld[2] = {0, 0}, gl[2] = {0, 0};
    for (int on : {0, 1}) {
      Config c = cfg(9);
      c.store_gl = on;
      Bench b(c);
      own(b, bank0(1), 61);
      const uint64_t P = b.t;
      b.reqs[P] = {st(0, 1, bank0(1), 0, 0x5a)};
      b.reqs[P + 1] = {rd(1, 2, bank0(1))};
      b.run(P + 60);
      ack[on] = b.at(1) - P;
      ld[on] = b.at(2) - P;
      gl[on] = b.h.bins["dcu_store_gl"];
      EXPECT(b.rsp(2) && b.rsp(2)->data && b.rsp(2)->line[0] == 0x5a, "gl %d: the load sees the store", on);
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    }
    std::printf("  store-gl: ack +%llu/+%llu, load +%llu/+%llu (off/on), gl holds %llu\n",
                (unsigned long long)ack[0], (unsigned long long)ack[1], (unsigned long long)ld[0],
                (unsigned long long)ld[1], (unsigned long long)gl[1]);
    EXPECT(gl[0] == 0 && gl[1] >= 1, "the hold only with gl");
    EXPECT(ack[1] == ack[0], "the ack at its lookup either way");
    EXPECT(ld[1] == ld[0] + 1, "the load behind the write a cycle later (%llu vs %llu)", (unsigned long long)ld[1], (unsigned long long)ld[0]);
  });

  // A store miss with a load and a store merged behind it (part 3): the
  // fill takes the leading store only, so the load sees it and not the
  // younger store, which looks up again after W. Answers at F+k+4 (k = 1).
  // dcu-st-mergeall merges the younger store too, refused by the CHECK.
  for (bool ctl : {false, true})
    test(ctl ? "dcu-st-mergeall-control" : "fill-merge-leading-stores", [&] {
      Config c = cfg(9);
      if (ctl) c.brk = "dcu-st-mergeall";
      Bench b(c);
      b.reqs[0] = {st(0, 1, 0x2000, 0, 0x11)};
      b.reqs[1] = {rd(1, 2, 0x2000)};
      b.reqs[2] = {st(2, 3, 0x2000, 1, 0x33)};
      b.run(120);
      if (ctl) {
        EXPECT(refused(b, "merged a store behind a load"), "the control is refused");
        return;
      }
      const uint64_t F = b.mlc.empty() ? 0 : b.mlc[0].first + b.mlc_lat;
      EXPECT(b.mlc.size() == 1 && b.mlc[0].second.op == MlcOp::AcquireData, "one AcquireData");
      EXPECT(b.at(1) == F + 5 && b.rsp(1) && !b.rsp(1)->hit && !b.rsp(1)->data,
             "the merged store answered at F+%lld, hit 0, no data", (long long)(b.at(1) - F));
      EXPECT(b.at(2) == F + 5 && b.rsp(2) && b.rsp(2)->line[0] == 0x11 && b.rsp(2)->line[1] == pat(0x2000, 1),
             "the load at F+%lld sees the older store only", (long long)(b.at(2) - F));
      EXPECT(b.rsp(3) && b.h.bins["dcu_st_relook"] == 1, "the younger store looked up again");
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });

  // The merge cap (MA rev 401, DI-107): a fill merges at most its merge
  // list's stores (4); a fifth store waits (miss-wait) and looks up after
  // the write, so a later read sees every store. dcu-fill-merge-uncapped
  // lets the list take a fifth, refused.
  for (bool ctl : {false, true})
    test(ctl ? "dcu-fill-merge-uncapped-control" : "fill-merge-cap", [&] {
      Config c = cfg(9);
      if (ctl) c.brk = "dcu-fill-merge-uncapped";
      Bench b(c);
      const unsigned n = c.merge + 1;
      for (unsigned i = 0; i != n; ++i) b.reqs[i] = {st(i % kSlots, 1 + i, 0x2000, i, uint8_t(0x11 * (i + 1)))};
      b.run(150);
      b.reqs[150] = {rd(0, 20, 0x2000)};
      b.run(200);
      if (ctl) {
        EXPECT(refused(b, "past the cap"), "the control is refused");
        return;
      }
      EXPECT(b.h.peaks["dcu_fill_merge_max"] == c.merge, "merged %llu",
             (unsigned long long)b.h.peaks["dcu_fill_merge_max"]);
      bool all = b.rsp(20) != nullptr;
      for (unsigned i = 0; all && i != n; ++i) all = b.rsp(20)->line[i] == uint8_t(0x11 * (i + 1));
      EXPECT(all, "the read sees every store");
      for (unsigned i = 0; i != n; ++i) EXPECT(b.rsp(1 + i), "store %u answered", 1 + i);
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });

  // MA-68 (AR 505): a fill's merged stores are answered only once their
  // bytes are in the line, and its loads read the merged line.
  // store-answer-before-merge answers the stores at the floor, refused.
  for (bool ctl : {false, true})
    test(ctl ? "store-answer-before-merge-control" : "fill-merge-answer-order", [&] {
      Config c = cfg(9);
      if (ctl) c.brk = "store-answer-before-merge";
      Bench b(c);
      for (unsigned i = 0; i != c.merge; ++i) b.reqs[i] = {st(i % kSlots, 1 + i, 0x2000, i, uint8_t(0x21 * (i + 1)))};
      b.reqs[c.merge] = {rd(0, 20, 0x2000)};
      b.run(150);
      if (ctl) {
        EXPECT(refused(b, "before its last merge"), "the control is refused");
        return;
      }
      EXPECT(b.h.peaks["dcu_fill_merge_max"] == c.merge, "merged %llu",
             (unsigned long long)b.h.peaks["dcu_fill_merge_max"]);
      bool all = b.rsp(20) != nullptr;
      for (unsigned i = 0; all && i != c.merge; ++i) all = b.rsp(20)->line[i] == uint8_t(0x21 * (i + 1));
      EXPECT(all, "the fill's load reads every merged store");
      for (unsigned i = 0; i != c.merge; ++i)
        EXPECT(b.rsp(1 + i), "store %u answered", 1 + i);
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });

  // A store hit on a shared line is an upgrade (AcquireData, its own way);
  // dcu-st-shared writes the shared line in place, refused.
  for (bool ctl : {false, true})
    test(ctl ? "dcu-st-shared-control" : "store-upgrade", [&] {
      Config c = cfg(9);
      if (ctl) c.brk = "dcu-st-shared";
      Bench b(c);
      warm(b, 0x2000);   // a read miss: shared
      const size_t n = b.mlc.size();
      b.reqs[b.t] = {st(0, 1, 0x2000, 0, 0x11)};
      b.run(b.t + 60);
      if (ctl) {
        EXPECT(refused(b, "not owned"), "the control is refused");
        return;
      }
      EXPECT(b.mlc.size() == n + 1 && b.mlc.back().second.op == MlcOp::AcquireData, "an upgrade");
      EXPECT(b.h.bins["dcu_upgrade_data"] == 1 && b.h.bins["dcu_evict"] == 0, "its own way, no victim");
      EXPECT(b.rsp(1) != nullptr, "the store answered");
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });

  // A store hit's write sets the dirty bit, so the line goes back to MLC at
  // eviction; dcu-st-dirty leaves it clear, and the line is lost.
  for (bool ctl : {false, true})
    test(ctl ? "dcu-st-dirty-control" : "store-sets-dirty", [&] {
      Config c = cfg(9);
      c.ways = 1;
      if (ctl) c.brk = "dcu-st-dirty";
      Bench b(c);
      own(b, 0x6000, 60);
      b.reqs[b.t] = {st(0, 1, 0x6000, 0, 0x11)};
      b.run(b.t + 30);
      b.reqs[b.t] = {rd(0, 2, 0x6000 + uint64_t(c.sets) * kLineBytes)};
      b.run(b.t + 80);
      bool wb = false;
      for (const auto &m : b.mlc) wb |= m.second.op == MlcOp::Write && m.second.pa == 0x6000;
      EXPECT(wb != ctl, ctl ? "the control loses the line" : "the dirty line written back");
      if (!ctl) EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });

  // A load behind a store hit to its line waits for the store's write;
  // dcu-st-noorder lets it read first, refused.
  for (bool ctl : {false, true})
    test(ctl ? "dcu-st-noorder-control" : "load-after-store", [&] {
      Config c = cfg(9);
      if (ctl) c.brk = "dcu-st-noorder";
      Bench b(c);
      own(b, 0x2000, 60);
      const uint64_t P = b.t;
      b.reqs[P] = {st(0, 1, 0x2000, 0, 0x11)};
      b.reqs[P + 1] = {rd(1, 2, 0x2000)};
      b.run(P + 40);
      if (ctl) {
        EXPECT(refused(b, "before an older store's write"), "the control is refused");
        return;
      }
      EXPECT(b.rsp(2) && b.rsp(2)->line[0] == 0x11, "the load sees the store");
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });

  // CCV_DCU_ORDER_STALE (MA rev 510, DI-186): dcu_bord's order mask is a
  // cycle old and only over-blocks. A load landing 0 to 3 cycles behind a
  // store hit to its line still waits for the store's write and sees it,
  // the whole order held (no CHECK), and the stale mask blocks something
  // (bins). The model queues a store at its landing, two cycles and more
  // before a younger lookup's decision, so a mask that under-blocked would
  // pass here: its control, bord-stale-underblock, is dcu_bord's bench's,
  // where an entry is queued at D1.
  test("order-stale-overblocks", [&] {
    uint64_t stale = 0;
    for (unsigned off = 0; off != 4; ++off) {
      Config c = cfg(9);
      c.order_stale = true;
      Bench b(c);
      own(b, 0x2000, 60);
      const uint64_t P = b.t;
      if (off) {
        b.reqs[P] = {st(0, 1, 0x2000, 0, 0x11)};
        b.reqs[P + off] = {rd(1, 2, 0x2000)};
      } else {
        b.reqs[P] = {st(0, 1, 0x2000, 0, 0x11), rd(1, 2, 0x2000)};
      }
      b.run(P + 40);
      stale += b.h.bins["dcu_order_stale_new"] + b.h.bins["dcu_order_stale_block"] + b.h.bins["dcu_order_stale_lead"];
      EXPECT(b.h.fails.empty(), "off %u: %s", off, b.h.fails.empty() ? "" : b.h.fails[0].c_str());
      EXPECT(b.rsp(2) && b.rsp(2)->line[0] == 0x11, "off %u: the load sees the store", off);
    }
    EXPECT(stale > 0, "the stale mask blocked something");
  });

  // ---- Slice 2, part 4 -----------------------------------------------------

  // A probe's outcomes (part 4's table): an ack carries data iff the line
  // was dirty; an invalidate leaves the line absent (the next read misses),
  // a downgrade leaves it shared (a store then upgrades).
  test("probe-outcomes", [&] {
    Bench b(cfg(9));
    const uint64_t sh = bank0(1), ow = bank0(2), dt = bank0(3), ab = bank0(4), dd = bank0(5);
    warm(b, sh, 60);
    own(b, ow, 61);
    b.reqs[b.t] = {st(0, 62, dt, 0, 0x44)};
    b.run(b.t + 60);
    b.reqs[b.t] = {st(0, 63, dd, 0, 0x55)};
    b.run(b.t + 60);
    uint64_t T = b.t;
    b.probes[T] = Probe{0, sh, true};
    b.probes[T + 1] = Probe{1, ow, false};
    b.probes[T + 2] = Probe{2, dt, true};
    b.probes[T + 3] = Probe{3, ab, true};
    b.run(T + 20);
    b.probes[b.t] = Probe{0, dd, false};
    b.run(b.t + 20);
    EXPECT(b.acks.size() == 5, "five acks (%zu)", b.acks.size());
    for (const auto &a : b.acks) {
      const bool want = (a.second.id == 2 && a.first < T + 20) || (a.second.id == 0 && a.first >= T + 20);
      EXPECT(a.second.data == want, "probe %u's ack %s data", a.second.id, want ? "with" : "without");
      if (want) EXPECT(a.second.line[0] == (a.second.id == 2 ? 0x44 : 0x55), "the dirty line");
    }
    b.reqs[b.t] = {rd(0, 1, sh), rd(1, 2, dt)};   // invalidated: misses
    b.reqs[b.t + 1] = {st(2, 3, ow, 0, 1)};          // downgraded: an upgrade
    b.run(b.t + 80);
    EXPECT(b.rsp(1) && !b.rsp(1)->hit && b.rsp(2) && !b.rsp(2)->hit, "invalidated lines miss");
    EXPECT(b.h.bins["dcu_upgrade_data"] == 1, "a downgraded line's store upgrades");
    EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
  });

  // A probe of a line whose miss is sent and not filled acks at once with no
  // data; one whose fill is in its buffer, not written, waits for W.
  test("probe-vs-miss-buffers", [&] {
    Bench b(cfg(9));
    b.mlc_lat = 30;
    b.reqs[0] = {rd(0, 1, 0x2000)};
    b.probes[10] = Probe{0, 0x2000, true};
    b.run(40);
    EXPECT(b.acks.size() == 1 && b.acks[0].first <= 12 && !b.acks[0].second.data, "acked at once, no data");
    EXPECT(b.h.bins["dcu_prb_ack_sent"] == 1, "against a sent entry");
    const uint64_t F = b.mlc[0].first + b.mlc_lat;
    b.reqs[b.t] = {rd(0, 2, 0x4000)};
    b.run(b.t + 4);
    const uint64_t F2 = b.mlc.back().first + b.mlc_lat;
    b.probes[F2 + 1] = Probe{1, 0x4000, true};
    b.run(F2 + 30);
    EXPECT(b.h.bins["dcu_prb_wait_fill"] == 1 && b.h.bins["dcu_prb_inval_shared"] == 1,
           "waited for W, then invalidated the line");
    (void)F;
    EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
  });

  // A probe waits behind an older store to its line (part 3's order), so the
  // acked store's bytes leave with the ack; dcu-prb-nostore passes it.
  for (bool ctl : {false, true})
    test(ctl ? "dcu-prb-nostore-control" : "probe-behind-store", [&] {
      Config c = cfg(9);
      if (ctl) c.brk = "dcu-prb-nostore";
      Bench b(c);
      own(b, 0x2000, 60);
      const uint64_t P = b.t;
      b.reqs[P] = {st(0, 1, 0x2000, 0, 0x11)};
      b.probes[P + 1] = Probe{0, 0x2000, true};
      b.run(P + 30);
      if (ctl) {
        EXPECT(refused(b, "before an acked store's write"), "the control is refused");
        return;
      }
      EXPECT(b.acks.size() == 1 && b.acks[0].second.data && b.acks[0].second.line[0] == 0x11,
             "the ack carries the store's bytes");
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });

  // A probe of a line whose dirty victim's writeback has not launched takes
  // the line from its buffer, with the data, and cancels the writeback, so
  // the line reaches MLC once (AR-409, rev 108); a miss to it then fetches
  // it again. dcu-prb-double sends the writeback too, refused.
  for (bool ctl : {false, true})
    test(ctl ? "dcu-prb-double-control" : "probe-cancels-writeback", [&] {
      Config c = cfg(9);
      c.ways = 1;
      if (ctl) c.brk = "dcu-prb-double";
      Bench b(c);
      b.reqs[0] = {st(0, 1, 0x6000, 0, 0x11)};
      b.run(60);
      const uint64_t y = 0x6000 + uint64_t(c.sets) * kLineBytes;   // same set
      b.reqs[60] = {rd(0, 2, y)};
      while (b.t < 200 && (b.mlc.empty() || b.mlc.back().second.pa != y)) b.run(b.t + 1);
      b.mlc_block = true;   // the victim's writeback waits for a credit
      b.run(b.t + 60);
      EXPECT(b.h.bins["dcu_evict_read"] == 1, "the victim was read");
      const size_t sent = b.mlc.size();
      b.probes[b.t] = Probe{0, 0x6000, true};
      b.run(b.t + 20);
      b.mlc_block = false;
      b.run(b.t + 40);
      if (ctl) {
        EXPECT(refused(b, "sent after a probe took it"), "the control is refused");
        return;
      }
      EXPECT(b.acks.size() == 1 && b.acks[0].second.data && b.acks[0].second.line[0] == 0x11,
             "the ack carries the dirty line");
      EXPECT(b.h.bins["dcu_prb_wb_cancel"] == 1, "the writeback cancelled");
      for (size_t i = sent; i < b.mlc.size(); ++i)
        EXPECT(b.mlc[i].second.pa != 0x6000, "no writeback of the probed line");
      b.reqs[b.t] = {rd(0, 3, 0x6000)};
      b.run(b.t + 80);
      EXPECT(b.rsp(3) && !b.rsp(3)->hit, "the line is fetched again");
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });

  // dcu_mon (PF-64, TI-808): an arm at a read's hit wakes nothing until its
  // line changes; a store to it wakes its context, once; a missing arm wakes
  // at once; rau_dcu_clr drops an entry, so a later store wakes nothing; a
  // probe invalidate and a fill over the way wake too; several trig bits
  // leave one a cycle, lowest first. dcu-mon-store-notrig, the control, lets
  // the store's write pass with no wake: the CHECK refuses it.
  auto arm = [](unsigned slot, unsigned id, uint64_t pa, unsigned warp) {
    Req r = rd(slot, id, pa);
    r.arm = true;
    r.arm_warp = warp;
    return r;
  };
  for (bool ctl : {false, true})
    test(ctl ? "dcu-mon-store-notrig-control" : "mon-store-wakes", [&] {
      Config c = cfg(9);
      if (ctl) c.brk = "dcu-mon-store-notrig";
      Bench b(c);
      b.reqs[0] = {st(0, 9, 0x2000, 0, 0x01)};   // owned, so the stores below hit and merge
      b.run(80);
      EXPECT(b.h.bins["store_hit"] == 0, "the first store missed");
      b.reqs[b.t] = {arm(0, 1, 0x2000, 5)};
      b.run(b.t + 40);
      EXPECT(b.wakes.empty(), "no wake while the line is unchanged");
      EXPECT(b.h.bins["dcu_mon_arm_hit"] == 1, "armed at its hit");
      const uint64_t T = b.t;
      b.reqs[T] = {st(0, 2, 0x2000, 3, 0x5a)};
      b.run(T + 60);
      if (ctl) {
        EXPECT(refused(b, "changed with no wake"), "the control is refused");
        return;
      }
      EXPECT(b.wakes.size() == 1 && b.wakes[0].second == 5, "one wake, warp 5 (%zu)", b.wakes.size());
      EXPECT(b.h.bins["dcu_mon_trig_store"] == 1, "a store hit's merge triggered it");
      b.reqs[b.t] = {st(0, 3, 0x2000, 4, 0x5b)};   // the wake freed the entry: no second wake
      b.run(b.t + 60);
      EXPECT(b.wakes.size() == 1, "the wake cleared the entry (%zu)", b.wakes.size());
      b.reqs[b.t] = {arm(0, 1, 0x2000, 5)};   // a re-arm, then a store, wakes again
      b.run(b.t + 40);
      b.reqs[b.t] = {st(0, 2, 0x2000, 5, 0x5c)};
      b.run(b.t + 60);
      EXPECT(b.wakes.size() == 2 && b.wakes[1].second == 5, "a re-armed entry wakes again");
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });

  test("mon-miss-wakes-at-once", [&] {
    Bench b(cfg(9));
    b.reqs[0] = {arm(0, 1, 0x3000, 7)};
    b.run(10);
    EXPECT(b.wakes.size() == 1 && b.wakes[0].second == 7, "a missing arm wakes at once");
    b.run(100);
    EXPECT(b.wakes.size() == 1, "and once: no way recorded (%zu)", b.wakes.size());
    EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
  });

  test("mon-clr-drops", [&] {
    Bench b(cfg(9));
    warm(b, 0x2000);
    b.reqs[b.t] = {arm(0, 1, 0x2000, 3)};
    b.run(b.t + 40);
    b.clrs[b.t] = 1u << 3;
    b.run(b.t + 4);
    b.reqs[b.t] = {st(0, 2, 0x2000, 0, 0x11)};
    b.run(b.t + 60);
    EXPECT(b.wakes.empty(), "a cleared entry wakes nothing");
    EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
  });

  test("mon-probe-and-fill-wake", [&] {
    Config c = cfg(9);
    c.ways = 1;
    Bench b(c);
    warm(b, 0x2000);
    const uint64_t other = 0x2000 + kLineBytes;   // the next set
    warm(b, other);
    b.reqs[b.t] = {arm(0, 1, 0x2000, 2), arm(1, 2, other, 1)};
    b.run(b.t + 40);
    EXPECT(b.wakes.empty(), "no wake yet");
    b.probes[b.t] = Probe{0, other, true};   // an invalidate of warp 1's line
    b.run(b.t + 20);
    EXPECT(b.wakes.size() == 1 && b.wakes[0].second == 1, "the invalidate wakes warp 1");
    // Another line of 0x2000's set (one way) fills over warp 2's way.
    b.reqs[b.t] = {rd(0, 3, 0x2000 + uint64_t(c.sets) * kLineBytes)};
    b.run(b.t + 100);
    EXPECT(b.wakes.size() == 2 && b.wakes[1].second == 2, "the fill over the way wakes warp 2 (%zu)", b.wakes.size());
    EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
  });

  test("mon-one-wake-a-cycle", [&] {
    Bench b(cfg(9));
    warm(b, 0x2000);
    b.reqs[b.t] = {arm(0, 1, 0x2000, 9)};
    b.reqs[b.t + 1] = {arm(0, 2, 0x2000, 4)};
    b.run(b.t + 40);
    EXPECT(b.wakes.empty(), "no wake yet");
    b.probes[b.t] = Probe{0, 0x2000, true};
    b.run(b.t + 20);
    EXPECT(b.wakes.size() == 2 && b.wakes[0].second == 4 && b.wakes[1].second == 9 &&
               b.wakes[1].first == b.wakes[0].first + 1,
           "lowest first, a cycle apart");
    EXPECT(b.h.bins["dcu_mwake_queued"] >= 1, "two trig bits stood at once");
    EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
  });

  // MA rev 560: the model wakes in dcu_mon.sv's cycle. A write at W wakes
  // at W+2, a missing arm looked up at A at A+3; a clear in the pick's cycle
  // (W+1) takes the pick and no wake goes out.
  test("mon-wake-rtl-cycle", [&] {
    Bench b(cfg(9));
    warm(b, 0x2000);
    b.reqs[b.t] = {arm(0, 1, 0x2000, 6)};
    b.run(b.t + 40);
    b.probes[b.t] = Probe{0, 0x2000, true};
    b.run(b.t + 30);
    EXPECT(b.wakes.size() == 1 && b.wakes[0].first == b.core.lastMonTouch() + 2,
           "a write at W wakes at W+2 (%llu vs %llu)", b.wakes.empty() ? 0ull : (unsigned long long)b.wakes[0].first,
           (unsigned long long)b.core.lastMonTouch());
    b.reqs[b.t] = {arm(0, 2, 0x3000, 8)};
    b.run(b.t + 30);
    EXPECT(b.wakes.size() == 2 && b.wakes[1].first == b.core.lastMonArm() + 3,
           "a missing arm at A wakes at A+3 (%llu vs %llu)", b.wakes.size() < 2 ? 0ull : (unsigned long long)b.wakes[1].first,
           (unsigned long long)b.core.lastMonArm());
    EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
  });
  test("mon-clr-takes-the-pick", [&] {
    // Find W from a first run, then clear at W in a second, same traffic:
    // dcu_mon's entry flop (cq) holds it to W+1, the pick's cycle. A clear
    // at the port at W+1 is too late: cq has it at W+2, the send's cycle,
    // when the wake's flop is set.
    uint64_t W = 0;
    for (int pass = 0; pass != 3; ++pass) {
      Bench b(cfg(9));
      warm(b, 0x2000);
      b.reqs[b.t] = {arm(0, 1, 0x2000, 6)};
      b.run(b.t + 40);
      const uint64_t P = b.t;
      b.probes[P] = Probe{0, 0x2000, true};
      if (pass) b.clrs[W + pass - 1] = 1u << 6;
      b.run(P + 30);
      if (!pass) {
        W = b.core.lastMonTouch();
        EXPECT(b.wakes.size() == 1, "the first pass wakes");
      } else if (pass == 1) {
        EXPECT(b.wakes.empty(), "a clear a cycle before the pick's sends no wake (%zu)", b.wakes.size());
      } else {
        EXPECT(b.wakes.size() == 1 && b.wakes[0].first == W + 2, "a clear at W+1 is too late (%zu)", b.wakes.size());
      }
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    }
  });

  // dcu-prb-nodirty acks a dirty line without its data, refused.
  test("dcu-prb-nodirty-control", [&] {
    Config c = cfg(9);
    c.brk = "dcu-prb-nodirty";
    Bench b(c);
    b.reqs[0] = {st(0, 1, 0x2000, 0, 0x11)};
    b.run(60);
    b.probes[b.t] = Probe{0, 0x2000, false};
    b.run(b.t + 20);
    EXPECT(refused(b, "without data for a dirty line"), "the control is refused");
  });

  // dcu-prb-stale: an invalidate leaves the way's fold valid bit set, which
  // the next lookup of its set (pipe C) refuses.
  for (bool ctl : {false, true})
    test(ctl ? "dcu-prb-stale-control" : "probe-clears-fold", [&] {
      Config c = cfg(8);
      if (ctl) c.brk = "dcu-prb-stale";
      Bench b(c);
      warm(b, 0x2000);
      b.probes[b.t] = Probe{0, 0x2000, true};
      b.run(b.t + 20);
      b.reqs[b.t] = {rd(0, 1, 0x2000)};
      b.run(b.t + 60);
      if (ctl) {
        EXPECT(refused(b, "fold valid bit"), "the control is refused");
        return;
      }
      EXPECT(b.rsp(1) && !b.rsp(1)->hit, "a miss after the invalidate");
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });

  // A recovered UE's second answer comes from a fill (part 4).
  // dcu-ue-noanswer drops the refetch; dcu-ue-stale looks the bad line up
  // again: both refused.
  for (const char *ctl : {"", "dcu-ue-noanswer", "dcu-ue-stale"})
    test(*ctl ? ctl : "ue-second-answer", [&] {
      Config c = cfg(9);
      c.ue_every = 1;
      if (*ctl) c.brk = ctl;
      Bench b(c);
      warm(b, 0x7000);
      b.reqs[b.t] = {rd(0, 1, 0x7000)};
      b.run(b.t + 2200);
      if (*ctl) {
        EXPECT(!b.h.fails.empty(), "the control is refused");
        return;
      }
      EXPECT(b.rsp(1) && b.rsp(1)->ue_first, "first answer before the fill");
      EXPECT(b.rspLast(1) && b.rspLast(1)->fid >= 0, "answered from a fill");
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });

  // DI-106 (MA's ruling, MA tab rev 400): a dirty victim's read, queued
  // behind lookups that lost its bank while a lookup wins it every cycle,
  // keeps its fill's write (and the fill buffer's ccv_mlc_dcu_rsp credit)
  // waiting; once ready K, the read joins the held class, then the write.
  // dcu-evictr-unheld, the control, keeps queue order: the write is late,
  // refused (the DI-106 CHECK).
  for (bool ctl : {false, true})
    test(ctl ? "dcu-evictr-unheld-control" : "evictr-held", [&] {
      Config c = cfg(9);
      c.ways = 1;
      if (ctl) c.brk = "dcu-evictr-unheld";
      Bench b(c);
      std::vector<uint64_t> hot;   // bank 0's lines, none in the victim's set
      for (unsigned i = 1; hot.size() != 14; ++i)
        if ((i * 8) % c.sets != (0x6000 / kLineBytes) % c.sets) hot.push_back(bank0(i));
      for (uint64_t pa : hot) warm(b, pa);
      b.reqs[b.t] = {st(0, 1, 0x6000, 0, 0x11)};
      b.run(b.t + 60);
      b.reqs[b.t] = {rd(0, 2, 0x6000 + uint64_t(c.sets) * kLineBytes)};
      b.run(b.t + 4);
      const uint64_t F = b.mlc.back().first + b.mlc_lat;
      // Two hits a cycle to bank 0 from F - 6 for 10 cycles: one wins, one
      // queues ahead of the victim's read (enqueued at F).
      unsigned id = 10;
      for (uint64_t d = 0; d != 10; ++d)
        for (unsigned s = 0; s != 2; ++s, ++id) b.reqs[F - 6 + d].push_back(rd(s, id, hot[(2 * d + s) % hot.size()]));
      b.fill_credits = true;
      uint64_t rel = 0;   // the fill buffer's credit back
      while (b.t < F + 200) {
        const unsigned before = b.fcred;
        b.run(b.t + 1);
        if (b.fcred > before && !rel) rel = b.t - 1;
      }
      if (ctl) {
        EXPECT(refused(b, "DI-106"), "the control is refused (credit back at F + %llu)",
               (unsigned long long)(rel - F));
        return;
      }
      EXPECT(b.h.bins["dcu_evictr_held"] == 1, "the victim's read went held");
      EXPECT(rel && rel <= F + 3 + ccv::prov::kDcuFillAge + 2 * (c.gap + 1) + 2, "credit back at F + %llu",
             (unsigned long long)(rel - F));
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });

  // DI-37 (MA rev 403): a fill write held K cycles takes the bank ahead of
  // a lost lookups' queue, so it writes within K + (gap + 1) + 2 (fills - 1)
  // of ready; dcu-fill-unheld, the control, leaves it in queue order behind
  // them, refused by the corrected CHECK.
  for (bool ctl : {false, true})
    test(ctl ? "dcu-fill-unheld-control" : "fill-held", [&] {
      Config c = cfg(9);
      c.ways = 1;
      if (ctl) c.brk = "dcu-fill-unheld";
      Bench b(c);
      std::vector<uint64_t> hot;
      for (unsigned i = 1; hot.size() != 14; ++i)
        if ((i * 8) % c.sets != (0x6000 / kLineBytes) % c.sets) hot.push_back(bank0(i));
      for (uint64_t pa : hot) warm(b, pa);
      b.reqs[b.t] = {rd(0, 2, 0x6000)};   // a clean miss: no victim read
      b.run(b.t + 4);
      const uint64_t F = b.mlc.back().first + b.mlc_lat;
      unsigned id = 10;
      for (uint64_t d = 0; d != 10; ++d)
        for (unsigned s = 0; s != 2; ++s, ++id) b.reqs[F - 6 + d].push_back(rd(s, id, hot[(2 * d + s) % hot.size()]));
      b.run(F + 200);
      if (ctl) {
        EXPECT(refused(b, "DI-37"), "the control is refused");
        return;
      }
      EXPECT(b.h.bins["dcu_fill_held"] >= 1, "the fill went held");
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });

  // MA rev 577 (b), fhq: an aged fill drops the park's want (no hold, no
  // go), so it yields at most the hold and go decided before it aged. Bank
  // 0's lookups lose for three cycles with no response credit (the park
  // cap off, so seven answers park) while a clean miss's fill lands; one
  // credit comes back as the fill ages, so the parked answers want the bank
  // and most of their gos find no slot. fill-aged-nohold, the control,
  // keeps the want: the fill waits behind the holds and DI-37's CHECK
  // refuses it. fhq-off keeps the want and the yield CHECK, which refuses.
  for (const char *mode : {"", "dcu-fill-aged-nohold", "dcu-fhq-off"})
    test(*mode ? std::string(mode + 4).append("-control").c_str() : "fill-aged-yield", [&] {
      Config c = cfg(9);
      c.ways = 1;
      c.park_want = 1;
      c.park_bank = 0;
      c.brk = mode;
      Bench b(c);
      std::vector<uint64_t> hot;
      for (unsigned i = 1; hot.size() != 8; ++i)
        if ((i * 8) % c.sets != (0x6000 / kLineBytes) % c.sets) hot.push_back(bank0(i));
      for (uint64_t pa : hot) warm(b, pa);
      b.yield = true;
      b.reqs[b.t] = {rd(0, 2, 0x6000)};   // a clean miss: no victim read
      b.run(b.t + 4);
      const uint64_t F = b.mlc.back().first + b.mlc_lat;
      unsigned id = 10;
      for (uint64_t d = 0; d != 3; ++d)
        for (unsigned s = 0; s != kSlots; ++s, ++id) b.reqs[F - 12 + d].push_back(rd(s, id, hot[(s + d) % 8]));
      b.run(F - 12);
      b.cred = 0;
      b.run(F + ccv::prov::kDcuFillAge + 3);
      b.cred = 1;
      b.run(F + 60);
      b.cred = 8;
      b.run(F + 200);
      if (*mode) {
        EXPECT(refused(b, std::string(mode) == "dcu-fhq-off" ? "MA rev 577" : "DI-37"), "the control is refused");
        return;
      }
      EXPECT(b.h.bins["dcu_want_fhq"] >= 1 && b.h.bins["dcu_fill_aged_yield"] >= 1, "fhq %llu, aged yields %llu",
             (unsigned long long)b.h.bins["dcu_want_fhq"], (unsigned long long)b.h.bins["dcu_fill_aged_yield"]);
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
      std::printf("  fill-aged-yield: parked %llu, aged yields %llu (max %llu a fill), want drops %llu (max %llu a fill)\n",
                  (unsigned long long)b.h.bins["dcu_rsp_parked"], (unsigned long long)b.h.bins["dcu_fill_aged_yield"],
                  (unsigned long long)b.h.peaks["dcu_fill_aged_yield_max"], (unsigned long long)b.h.bins["dcu_want_fhq"],
                  (unsigned long long)b.h.peaks["dcu_want_fhq_max"]);
    });

  // The response park (MA-66, MA rev 406): a bank's late answer that finds
  // every slot taken by contracted answers moves to the park and frees its
  // bank; without a park, or under dcu-no-park, it holds its bank. Slots 0
  // and 1 read bank 0 (one loses: a late answer), then hits on all four
  // slots to other banks take every slot in the cycle that answer is due.
  for (const char *mode : {"park", "nopark", "dcu-no-park"})
    test(std::string("rsp-park-").append(mode).c_str(), [&] {
      Config c = cfg(9);
      c.park = std::string(mode) == "nopark" ? 0 : 1;
      if (std::string(mode) == "dcu-no-park") c.brk = mode;
      Bench b(c);
      std::vector<uint64_t> l;
      for (unsigned k = 0; k != 5; ++k) l.push_back(0x10000 + uint64_t(k) * kLineBytes);   // banks 0..4
      for (uint64_t pa : l) warm(b, pa);
      warm(b, l[0] + 8 * kLineBytes);
      const uint64_t T = b.t;
      b.reqs[T] = {rd(0, 1, l[0]), rd(1, 2, l[0] + 8 * kLineBytes)};
      unsigned id = 10;
      for (uint64_t d = 2; d != 10; d += 2)   // even cycles: a bank re-reads no sooner
        for (unsigned s = 0; s != kSlots; ++s, ++id) b.reqs[T + d].push_back(rd(s, id, l[1 + s]));
      b.run(T + 60);
      EXPECT(b.rsp(1) && b.rsp(2), "both answered");
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
      const uint64_t held = b.h.bins["dcu_late_holds_bank"], parked = b.h.bins["dcu_rsp_parked"];
      if (std::string(mode) == "park") EXPECT(parked == 1 && held == 0, "parked %llu, held %llu", (unsigned long long)parked, (unsigned long long)held);
      else EXPECT(parked == 0 && held >= 1, "parked %llu, held %llu", (unsigned long long)parked, (unsigned long long)held);
    });

  // The pin (MA rev 408): a parked answer's line holds still until its
  // re-read. Slot 1's read of a bank-0 line loses and parks; then every
  // slot answers every cycle (banks 1-4 on even cycles, 5-7 and 0 on odd
  // ones), so the re-read waits; slot 3's store to the parked line, in the
  // stream, waits for it. dcu-no-pin, the control, lets the store write
  // first, and the re-read's CHECK must refuse the changed line.
  for (const char *mode : {"pin", "pin-credit", "pin-cap", "dcu-no-pin"})
    test(std::string("rsp-park-").append(mode).c_str(), [&] {
      Config c = cfg(9);
      const bool ctl = std::string(mode) == "dcu-no-pin";
      if (ctl) c.brk = mode;
      c.late_credit = std::string(mode) == "pin-credit";   // MA rev 411 (a): credit back at the launch
      // MA rev 413: bank 0 reads nothing while one is parked (pin-cap); the
      // others test the pin alone, uncapped (the bench sends without credits).
      c.park_bank = std::string(mode) == "pin-cap" ? 1 : 0;
      Bench b(c);
      std::vector<uint64_t> l;
      for (unsigned k = 0; k != 8; ++k) l.push_back(0x10000 + uint64_t(k) * kLineBytes);   // banks 0..7
      const uint64_t pl = l[0] + 8 * kLineBytes, o0 = l[0] + 16 * kLineBytes;   // bank 0
      for (uint64_t pa : l) warm(b, pa);
      warm(b, pl);
      warm(b, o0);
      const uint64_t T = b.t;
      b.reqs[T] = {rd(0, 1, l[0]), rd(1, 2, pl)};
      unsigned id = 10;
      // The bench sends without credits, bank 0 at its read rate: a capped
      // bank's queue stays within 16 at 24 cycles, and under pin-credit the
      // re-read, which waits for the free bit (MA rev 462 (4)), at 32.
      const uint64_t dn = std::string(mode) == "pin-cap" ? 24 : std::string(mode) == "pin-credit" ? 32 : 40;
      for (uint64_t d = 2; d != dn; ++d)
        for (unsigned s = 0; s != kSlots; ++s, ++id) {
          if (d == 9 && s == 3) b.reqs[T + d].push_back(st(3, 9, pl, 0, uint8_t(pat(pl, 0) ^ 0xff)));
          else b.reqs[T + d].push_back(rd(s, id, d % 2 ? (s == 3 ? o0 : l[5 + s]) : l[1 + s]));
        }
      b.run(T + 120);
      if (ctl) {
        EXPECT(refused(b, "changed before its re-read"), "the control is refused");
        return;
      }
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
      EXPECT(b.h.bins["dcu_rsp_parked"] >= 1 && b.h.bins["dcu_park_reread"] >= 1, "parked %llu, re-read %llu",
             (unsigned long long)b.h.bins["dcu_rsp_parked"], (unsigned long long)b.h.bins["dcu_park_reread"]);
      EXPECT(b.rsp(2) && b.rsp(2)->line[0] == pat(pl, 0), "the parked answer carries the line it first read");
      EXPECT(b.rsp(9), "the store answered");
      if (std::string(mode) == "pin-cap") EXPECT(b.h.bins["dcu_park_cap_stall"] >= 1, "bank 0 stalled its reads while capped");
      // The store's write waited for the re-read (the pin). Its ack, a fill
      // answer when the store misses, may launch first (MA rev 421 (a)).
      EXPECT(b.h.bins["dcu_pin_wait_store"] + b.h.bins["dcu_pin_wait_fill"] >= 1 || (b.rsp(2) && b.rsp(9) && b.at(9) > b.at(2) - 4),
             "the store's write waited, or came after the re-read: store %llu, fill %llu",
             (unsigned long long)b.h.bins["dcu_pin_wait_store"], (unsigned long long)b.h.bins["dcu_pin_wait_fill"]);
    });

  // MA rev 461 (3): a park re-read has no av; a CE it finds on an entry
  // without the ce bit sends that first answer and the entry stays, in
  // flight to D7, for the corrected second. park-reread-ce-retires, the
  // control, retires the entry with the CE'd first answer alone: one
  // answer, where MIU's CE-second CHECK (sim/miu) refuses it.
  for (bool ctl : {false, true})
    test(ctl ? "park-reread-ce-retires-control" : "park-reread-ce", [&] {
      // The stream is fixed; which read a CE lands on is the inject period's
      // choice: periods 2 to 9 together put one on a park re-read.
      uint64_t rrce = 0;
      unsigned lone_all = 0;
      for (unsigned ev = 2; ev != 10; ++ev) {
        Config c = cfg(9);
        c.ecc_every = ev;
        c.ce_second = true;
        c.park_bank = 1;
        if (ctl) c.brk = "park-reread-ce-retires";
        Bench b(c);
        std::vector<uint64_t> l;
        for (unsigned k = 0; k != 8; ++k) l.push_back(0x10000 + uint64_t(k) * kLineBytes);   // banks 0..7
        const uint64_t pl = l[0] + 8 * kLineBytes, o0 = l[0] + 16 * kLineBytes;   // bank 0
        for (uint64_t pa : l) warm(b, pa);
        warm(b, pl);
        warm(b, o0);
        const uint64_t T = b.t;
        b.reqs[T] = {rd(0, 1, l[0]), rd(1, 2, pl)};
        unsigned id = 10;
        for (uint64_t d = 2; d != 24; ++d)
          for (unsigned s = 0; s != kSlots; ++s, ++id)
            b.reqs[T + d].push_back(rd(s, id, d % 2 ? (s == 3 ? o0 : l[5 + s]) : l[1 + s]));
        b.run(T + 160);
        EXPECT(b.h.fails.empty(), "period %u: %s", ev, b.h.fails.empty() ? "" : b.h.fails[0].c_str());
        rrce += b.h.bins["dcu_park_reread_ce"];
        // Every CE'd answer (its flip set) has a second, corrected answer of
        // its request after it; the control leaves one without.
        unsigned lone = 0;
        for (size_t i = 0; i != b.rsps.size(); ++i) {
          if (b.rsps[i].r.flip < 0) continue;
          bool again = false;
          for (size_t k = i + 1; k != b.rsps.size() && !again; ++k) again = b.rsps[k].r.req_id == b.rsps[i].r.req_id;
          lone += !again;
        }
        if (!ctl) EXPECT(lone == 0, "period %u: %u CE'd answer(s) without a second", ev, lone);
        lone_all += lone;
        // DI-164: a request answered again had a CE'd answer before (MIU
        // completes on a clean one, and a further answer finds no id).
        unsigned dup = 0;
        for (size_t i = 0; i != b.rsps.size(); ++i)
          for (size_t k = i + 1; k != b.rsps.size() && b.rsps[i].t >= T; ++k)
            if (b.rsps[k].r.req_id == b.rsps[i].r.req_id && b.rsps[i].r.flip < 0) {
              ++dup;
              break;
            }
        EXPECT(dup == 0, "period %u: %u request(s) answered again after a clean answer", ev, dup);
      }
      EXPECT(rrce >= 1, "a park re-read found a CE: %llu", (unsigned long long)rrce);
      if (ctl) EXPECT(lone_all >= 1, "the control leaves a CE'd answer without its second");
    });

  // DI-232 (3), MA rev 559: dcu_btag's prefetch-bit clear, which the model
  // drops exactly as the RTL does (Core::pfClrEdge). Seeded streams with
  // the prefetcher on: two slots walk one region eight lines apart (one
  // bank, sets one apart) a cycle after each other, so demands hit
  // prefetched lines while the prefetcher's fills write the bank. A fill's
  // W while a clear pends holds the bank (dcu_pf_clr_held), but a bank
  // access holds its bank two cycles, so no demand's D2 meets the hold and
  // no clear is lost. With btag's write port writing (pf-clr-write-port; no
  // writer yet in the model or dcu_bctl), every clear behind the bank's
  // pending one is lost and its line keeps its bit. never-drop, the
  // control, loses none and pends none. The core refuses nothing.
  for (unsigned mode : {0u, 1u, 2u})
    test(mode == 0 ? "pf-clr-held" : mode == 1 ? "pf-clr-write-port" : "pf-clr-never-drop-control", [&] {
      uint64_t lost = 0, held = 0, clr = 0;
      for (unsigned seed = 1; seed != 9; ++seed) {
        Config c = cfg(9);
        c.pf.en = true;
        c.pf_clr_drop = mode != 2;
        Bench b(c);
        b.core.testPfWritePort(mode != 0);
        unsigned id = 10;
        uint64_t x = seed * 0x9e3779b97f4a7c15ull;
        const uint64_t base = 0x40000;
        for (uint64_t d = 0; d != 600; ++d) {
          x = x * 6364136223846793005ull + 1442695040888963407ull;
          const uint64_t k = d / 2 + (x >> 62);
          b.reqs[d].push_back(rd(d % 4, id++ & 0xff, base + (k + (d & 1 ? 8 : 0)) * kLineBytes));
        }
        b.run(900);
        lost += b.h.bins["dcu_pf_clr_lost"];
        held += b.h.bins["dcu_pf_clr_held"];
        clr += b.h.bins["dcu_pf_clr"];
        EXPECT(b.h.fails.empty(), "seed %u: %s", seed, b.h.fails.empty() ? "" : b.h.fails[0].c_str());
      }
      if (g_verbose)
        std::fprintf(stderr, "  pf clears %llu, held %llu, lost %llu\n", (unsigned long long)clr,
                     (unsigned long long)held, (unsigned long long)lost);
      if (mode == 0) {
        EXPECT(clr >= 1 && held >= 1, "clears (%llu) and holds (%llu)", (unsigned long long)clr, (unsigned long long)held);
        EXPECT(lost == 0, "a clear lost (%llu) with no write port", (unsigned long long)lost);
      }
      if (mode == 1) EXPECT(lost >= 1 && clr >= 1, "clears lost (%llu of %llu)", (unsigned long long)lost, (unsigned long long)(lost + clr));
      if (mode == 2) EXPECT(lost == 0 && clr == 0 && held == 0, "never-drop: %llu lost, %llu pended", (unsigned long long)lost, (unsigned long long)clr);
    });

  // TI-998: a prefetch whose fill evicts a dirty line. fillWrite takes the
  // bank's in-flight count back and the entry stays on as the victim's
  // writeback until MLC acknowledges it; it is no longer the bank's
  // prefetch, so pfTick's MA-70 CHECK (count == live pf entries) holds.
  // dcu-pf-evict-keeps-pf, the control, leaves the entry marked pf and
  // the CHECK fires (coremark128's ECC-7 step at compiler 885d950 met it
  // as 164 CHECKs on bank 6).
  for (bool ctl : {false, true})
    test(ctl ? "pf-evict-keeps-pf-control" : "pf-fill-dirty-victim", [&] {
      Config c = cfg(9);
      c.pf.en = true;
      if (ctl) c.brk = "dcu-pf-evict-keeps-pf";
      Bench b(c);
      unsigned id = 1;
      uint64_t t = 0;
      const uint64_t set_stride = uint64_t(c.sets) * kLineBytes;
      for (unsigned w = 0; w != c.ways; ++w)   // every way of sets 0..63 dirty
        for (unsigned s = 0; s != 64; ++s, t += 2)
          b.reqs[t].push_back(st(s % 4, id++ & 0xff, w * set_stride + s * kLineBytes, 0, uint8_t(w + s)));
      b.run(t + 200);
      EXPECT(b.h.fails.empty(), "dirtying: %s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
      t = b.t;
      for (unsigned s = 0; s != 64; ++s, t += 4)   // a read stream through them, a new tag
        b.reqs[t].push_back(rd(s % 4, id++ & 0xff, c.ways * set_stride + s * kLineBytes));
      b.run(t + 400);
      const uint64_t dv = b.h.bins["dcu_pf_fill_dirty_victim"];
      EXPECT(dv >= 1, "no prefetch fill evicted a dirty line");
      if (!ctl)
        EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
      else
        EXPECT(refused(b, "prefetches in flight"), "an entry kept pf past its fill went unnoticed (%llu dirty-victim fills)",
               (unsigned long long)dv);
      if (g_verbose) std::fprintf(stderr, "  pf fills over a dirty victim %llu, fails %zu\n", (unsigned long long)dv, b.h.fails.size());
    });

  // DI-164 (1)(a), MI-185 (5): late answers whose reads were CE'd, bank 0
  // contended (seeded streams, MIU's side driven here, no A1 gate). Some
  // CE entry is written before its read's late answer parks (so it does
  // not merge) and the answer re-reads after dcu_fix rewrote the line: that
  // clean answer is the read's only one, the unmerged CE entry dropped
  // (dcu_park_ce_unmerged_drop). No request is answered again after a
  // clean answer. The dropped entry's pin is released in its retire cycle
  // (its line's open CE copies fall by the drops then), and no pin
  // outlives the stream (MA on MI-185 (5), DI-182). Two controls, each
  // must fail: dcu-park-ce-unmerged-kept keeps the entry and answers
  // again (the kernel line's control too, cm128 ECC 7); ce-drop-keeps-pin
  // drops the entry but keeps its line pinned.
  for (unsigned mode : {0u, 1u, 2u})
    test(mode == 1 ? "park-ce-unmerged-kept-control" : mode == 2 ? "ce-drop-keeps-pin-control" : "park-ce-unmerged-drop", [&] {
      const bool ctl = mode != 0;
      uint64_t drop = 0;
      unsigned dup_all = 0, kept_pin = 0;
      // Seeded streams: two lines of bank 0 read often (bank conflicts, so
      // late answers), the rest spread; some period and seed put a CE on a
      // late answer's first read and dcu_fix's rewrite before its re-read.
      for (unsigned ev = 2; ev != 8; ++ev)
        for (unsigned seed = 1; seed != 9; ++seed) {
          Config c = cfg(9);
          c.ecc_every = ev;
          c.ce_second = true;
          c.park_want = 0;   // the opportunistic go this stimulus was built on (the want hold leaves no unmerged drop in it)
          if (mode == 1) c.brk = "dcu-park-ce-unmerged-kept";
          if (mode == 2) c.brk = "ce-drop-keeps-pin";
          Bench b(c);
          std::vector<uint64_t> l;
          for (unsigned k = 0; k != 8; ++k) l.push_back(0x10000 + uint64_t(k) * kLineBytes);   // banks 0..7
          const uint64_t pl = l[0] + 8 * kLineBytes;   // bank 0
          for (uint64_t pa : l) warm(b, pa);
          warm(b, pl);
          const uint64_t T = b.t;
          unsigned id = 10;
          uint64_t x = seed * 0x9e3779b97f4a7c15ull;
          for (uint64_t d = 0; d != 30; d += 2)
            for (unsigned s = 0; s != kSlots; ++s, ++id) {
              x = x * 6364136223846793005ull + 1442695040888963407ull;
              const unsigned r = unsigned(x >> 59);   // 0..31
              b.reqs[T + d].push_back(rd(s, id, r < 3 ? pl : r < 6 ? l[0] : l[1 + (r % 7)]));
            }
          // Cycle by cycle: at a drop's retire cycle, its line's open CE
          // copies fall by the drops (its pin released then, not at the
          // drain); ce-drop-keeps-pin, that control, keeps the copy.
          std::vector<uint64_t> all = l;
          all.push_back(pl);
          while (b.t < T + 260) {
            std::vector<size_t> pre;
            for (uint64_t pa : all) pre.push_back(b.core.ceOpenOf(pa));
            const uint64_t d0 = b.h.bins["dcu_park_ce_unmerged_drop"];
            b.run(b.t + 1);
            const uint64_t dd = b.h.bins["dcu_park_ce_unmerged_drop"] - d0;
            if (!dd) continue;
            for (size_t k = 0; k != all.size(); ++k)
              if (all[k] == b.core.lastCeDropLine() && b.core.ceOpenOf(all[k]) + dd > pre[k]) ++kept_pin;
          }
          const unsigned ev_ = ev, sd = seed;
          drop += b.h.bins["dcu_park_ce_unmerged_drop"];
          unsigned dup = 0;
          for (size_t i = 0; i != b.rsps.size(); ++i)
            for (size_t k = i + 1; k != b.rsps.size() && b.rsps[i].t >= T; ++k)
              if (b.rsps[k].r.req_id == b.rsps[i].r.req_id && b.rsps[i].r.flip < 0) {
                ++dup;
                break;
              }
          if (!ctl) EXPECT(b.h.fails.empty(), "period %u seed %u: %s", ev_, sd, b.h.fails.empty() ? "" : b.h.fails[0].c_str());
          // Every pin released once the stream drains: the dropped entry's
          // ce_open_ copy goes with it, so no line stays pinned.
          bool held = b.core.ceOpenCount() != 0;
          for (uint64_t pa : l) held |= b.core.linePinned(pa);
          held |= b.core.linePinned(pl);
          if (!ctl) EXPECT(!held, "period %u seed %u: a pin outlives the stream", ev_, sd);
          if (!ctl) EXPECT(dup == 0, "period %u seed %u: %u request(s) answered again after a clean answer", ev_, sd, dup);
          dup_all += dup;
        }
      std::printf("  park-ce-unmerged%s: drops %llu, answered again %u, pin kept past its drop %u\n",
                  mode == 1 ? " (control: entry kept)" : mode == 2 ? " (control: pin kept)" : "",
                  (unsigned long long)drop, dup_all, kept_pin);
      if (mode == 0) {
        EXPECT(drop >= 1, "an unmerged CE entry dropped: %llu", (unsigned long long)drop);
        EXPECT(kept_pin == 0, "%u dropped entries kept their pin past their retire cycle", kept_pin);
      }
      if (mode == 1) EXPECT(dup_all >= 1, "the control answers a request again after its clean answer");
      if (mode == 2) EXPECT(kept_pin >= 1, "the control keeps a dropped entry's pin");
    });

  // MA rev 580 (6): a CE entry written between a late answer's want and its
  // go, under the defaults (the want hold, park_want 1). The stimulus of
  // park-ce-unmerged-drop, with a third hot line of bank 0 and three
  // densities; under the want hold it reaches dcu_park_ce_unmerged_drop
  // too (a search of 3 x 13 x 32 streams found 30; the ten pinned here
  // drop and keep MIU's credits), so the drop path stays live past the
  // knob, and the same three
  // checks hold here: no request answered again after a clean answer, no
  // dropped entry's pin past its retire cycle, no pin past the stream.
  // The two controls, each must fail, as in the old mode's test.
  for (unsigned mode : {0u, 1u, 2u})
    test(mode == 1 ? "park-ce-unmerged-want-kept-control" : mode == 2 ? "ce-drop-want-keeps-pin-control" : "park-ce-unmerged-want-drop", [&] {
      const bool ctl = mode != 0;
      uint64_t drop = 0;
      unsigned dup_all = 0, kept_pin = 0, hits = 0;
      // {density, CE period, seed}
      static const unsigned pin[][3] = {{0, 3, 26}, {0, 4, 26}, {0, 11, 8}, {0, 12, 18}, {1, 10, 6},
                                        {2, 6, 8},  {2, 6, 18}, {2, 13, 4}, {2, 13, 11}, {2, 13, 22}};
      for (const auto &p : pin) {
            const unsigned mix = p[0], ev = p[1], seed = p[2];
            Config c = cfg(9);
            c.ecc_every = ev;
            c.ce_second = true;
            if (mode == 1) c.brk = "dcu-park-ce-unmerged-kept";
            if (mode == 2) c.brk = "ce-drop-keeps-pin";
            Bench b(c);
            std::vector<uint64_t> l;
            for (unsigned k = 0; k != 8; ++k) l.push_back(0x10000 + uint64_t(k) * kLineBytes);   // banks 0..7
            const uint64_t pl = l[0] + 8 * kLineBytes, pm = l[0] + 16 * kLineBytes;   // bank 0
            for (uint64_t pa : l) warm(b, pa);
            warm(b, pl);
            warm(b, pm);
            const uint64_t T = b.t;
            unsigned id = 10;
            uint64_t x = seed * 0x9e3779b97f4a7c15ull + mix;
            const unsigned step = mix == 1 ? 1 : 2, span = mix == 2 ? 60 : 30;
            for (uint64_t d = 0; d < span; d += step)
              for (unsigned s = 0; s != kSlots; ++s, ++id) {
                x = x * 6364136223846793005ull + 1442695040888963407ull;
                const unsigned r = unsigned(x >> 59);   // 0..31
                b.reqs[T + d].push_back(rd(s, id, r < 3 ? pl : r < 5 ? pm : r < 8 ? l[0] : l[1 + (r % 7)]));
              }
            std::vector<uint64_t> all = l;
            all.push_back(pl);
            all.push_back(pm);
            while (b.t < T + 400) {
              std::vector<size_t> pre;
              for (uint64_t pa : all) pre.push_back(b.core.ceOpenOf(pa));
              const uint64_t d0 = b.h.bins["dcu_park_ce_unmerged_drop"];
              b.run(b.t + 1);
              const uint64_t dd = b.h.bins["dcu_park_ce_unmerged_drop"] - d0;
              if (!dd) continue;
              for (size_t k = 0; k != all.size(); ++k)
                if (all[k] == b.core.lastCeDropLine() && b.core.ceOpenOf(all[k]) + dd > pre[k]) ++kept_pin;
            }
            const unsigned ev_ = ev, sd = seed, mx = mix;
            const uint64_t dr = b.h.bins["dcu_park_ce_unmerged_drop"];
            drop += dr;
            hits += dr != 0;
            unsigned dup = 0;
            for (size_t i = 0; i != b.rsps.size(); ++i)
              for (size_t k = i + 1; k != b.rsps.size() && b.rsps[i].t >= T; ++k)
                if (b.rsps[k].r.req_id == b.rsps[i].r.req_id && b.rsps[i].r.flip < 0) {
                  ++dup;
                  break;
                }
            if (!ctl) EXPECT(b.h.fails.empty(), "mix %u period %u seed %u: %s", mx, ev_, sd, b.h.fails.empty() ? "" : b.h.fails[0].c_str());
            bool held = b.core.ceOpenCount() != 0;
            for (uint64_t pa : all) held |= b.core.linePinned(pa);
            if (!ctl) EXPECT(!held, "mix %u period %u seed %u: a pin outlives the stream", mx, ev_, sd);
            if (!ctl) EXPECT(dup == 0, "mix %u period %u seed %u: %u request(s) answered again after a clean answer", mx, ev_, sd, dup);
            dup_all += dup;
          }
      std::printf("  park-ce-unmerged-want%s: drops %llu in %u streams, answered again %u, pin kept past its drop %u\n",
                  mode == 1 ? " (control: entry kept)" : mode == 2 ? " (control: pin kept)" : "",
                  (unsigned long long)drop, hits, dup_all, kept_pin);
      if (mode == 0) {
        EXPECT(hits == 10, "every pinned stream drops an unmerged CE entry under the want hold: %u of 10", hits);
        EXPECT(kept_pin == 0, "%u dropped entries kept their pin past their retire cycle", kept_pin);
      }
      if (mode == 1) EXPECT(dup_all >= 1, "the control answers a request again after its clean answer");
      if (mode == 2) EXPECT(kept_pin >= 1, "the control keeps a dropped entry's pin");
    });

  // MA rev 462 (4): a park re-read goes on a bank freed for it at L-6: the
  // bank's access two cycles before, or a hold of the cycle between when
  // nothing else queues (its waiters held back by order or a pin ask for
  // nothing: the store here waits on the parked line). The CHECK in
  // schedule() holds the bank free at every go. park-hold-busy, the
  // control, holds with work queued; MA's measure of it is S1's busy-hold
  // bin (dcu_park_hold_busy > 0), too rare to build here.
  test("park-free-hold", [&] {
      Config c = cfg(9);
      c.park_bank = 0;
      c.park_free = true;
      c.park_want = 0;   // the free bit's mode, not the want hold's (now the default)
      Bench b(c);
      std::vector<uint64_t> l;
      for (unsigned k = 0; k != 8; ++k) l.push_back(0x10000 + uint64_t(k) * kLineBytes);   // banks 0..7
      const uint64_t pl = l[0] + 8 * kLineBytes, o0 = l[0] + 16 * kLineBytes;   // bank 0
      for (uint64_t pa : l) warm(b, pa);
      warm(b, pl);
      warm(b, o0);
      const uint64_t o1 = l[0] + 24 * kLineBytes;   // bank 0
      warm(b, o1);
      const uint64_t T = b.t;
      b.reqs[T] = {rd(0, 1, l[0]), rd(1, 2, pl)};
      unsigned id = 10;
      for (uint64_t d = 2; d != 40; ++d)
        for (unsigned s = 0; s != kSlots; ++s, ++id) {
          if (d == 9 && s == 3) b.reqs[T + d].push_back(st(3, 9, pl, 0, uint8_t(pat(pl, 0) ^ 0xff)));
          else b.reqs[T + d].push_back(rd(s, id, d % 2 ? (s == 3 && d < 24 ? o0 : l[5 + s]) : l[1 + s]));
        }
      b.run(T + 200);
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
      EXPECT(b.h.bins["dcu_park_go"] >= 1 && b.h.bins["dcu_park_free_access"] >= 1 && b.h.bins["dcu_park_hold"] >= 1,
             "re-reads on a freed bank %llu (by an access %llu, by a hold %llu)",
             (unsigned long long)b.h.bins["dcu_park_go"], (unsigned long long)b.h.bins["dcu_park_free_access"],
             (unsigned long long)b.h.bins["dcu_park_hold"]);
      EXPECT(b.h.bins["dcu_park_reread"] == b.h.bins["dcu_park_go"], "every re-read on a go: %llu of %llu",
             (unsigned long long)b.h.bins["dcu_park_go"], (unsigned long long)b.h.bins["dcu_park_reread"]);
      EXPECT(b.h.bins["dcu_park_hold_busy"] == 0, "no hold with work queued: %llu",
             (unsigned long long)b.h.bins["dcu_park_hold_busy"]);
      EXPECT(b.rsp(2) && b.rsp(9), "the parked answer and the store answered");
  });

  // MA rev 575: a younger store never writes a line an older load's parked
  // answer re-reads. The load (a bank-conflict loser) reads, finds no slot at
  // its launch and parks; the store, younger, of its line, is held at its
  // grant from the load's read to its park decision (dcu_store_hold), and
  // after that by the park's own store hold. The parked answer carries the
  // line as it was. dcu-store-nohold, the control, grants it: its write lands
  // before the re-read, which answers the store's byte, and the pin CHECK
  // (MA rev 408) catches it.
  // Mode 2, the RTL's, holds on any older late answer of the bank; mode 3
  // (MA rev 578 (3) (b)) on one of the store's set, compared a cycle early.
  for (int v : {0, 1, 2, 3})
    test(v == 1 ? "store-hold-control" : v == 3 ? "store-hold-set-early" : v ? "store-hold-bank" : "store-hold", [&] {
      const int ctl = v == 1;
      unsigned held = 0, wrong = 0, parked = 0, caught_n = 0;
      for (uint64_t sd = 1; sd != 8; ++sd) {
        Config c = cfg(9);
        c.park_bank = 0;
        c.store_hold = v >= 2 ? unsigned(v) : 1;
        if (ctl) c.brk = "dcu-store-nohold";
        Bench b(c);
        std::vector<uint64_t> l;
        for (unsigned k = 0; k != 8; ++k) l.push_back(0x10000 + uint64_t(k) * kLineBytes);   // banks 0..7
        const uint64_t pl = l[0] + 8 * kLineBytes, o0 = l[0] + 16 * kLineBytes;   // bank 0
        for (uint64_t pa : l) warm(b, pa);
        warm(b, pl);
        warm(b, o0);
        b.reqs[b.t].push_back(st(0, 61, pl, 1, 0x5a));   // owned: the store below hits
        b.run(b.t + 60);
        const uint64_t T = b.t;
        b.reqs[T] = {rd(0, 1, l[0]), rd(1, 2, pl)};
        unsigned id = 10;
        for (uint64_t d = 1; d != 40; ++d)
          for (unsigned s = 0; s != kSlots; ++s, ++id) {
            if (d == sd && s == 3) b.reqs[T + d].push_back(st(3, 9, pl, 0, uint8_t(pat(pl, 0) ^ 0xff)));
            else b.reqs[T + d].push_back(rd(s, id, d % 2 ? (s == 3 ? o0 : l[5 + s]) : l[1 + s]));
          }
        b.run(T + 200);
        bool caught = false;
        for (const std::string &f : b.h.fails) caught |= f.find("changed before its re-read") != std::string::npos;
        if (ctl) caught_n += caught;
        if (!ctl || !caught) EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
        const Rsp *r = b.rsp(2);
        EXPECT(r && b.rsp(9), "store at +%llu: the load and the store answered", (unsigned long long)sd);
        held += b.h.bins["dcu_store_hold"] != 0;
        parked += b.h.bins["dcu_rsp_parked"] != 0;
        if (r && r->data && r->line[0] != pat(pl, 0)) ++wrong;
        if (!ctl) EXPECT(!r || r->line[0] == pat(pl, 0), "store at +%llu: the parked answer read the younger store's byte",
                         (unsigned long long)sd);
      }
      std::printf("  store-hold%s: held in %u of 7, parked in %u, answers with the store's byte %u, pin CHECK %u\n",
                  ctl ? " (control: no hold)" : "", held, parked, wrong, caught_n);
      EXPECT(held >= 1, "the hold met: %u", held);
      if (ctl) EXPECT(wrong >= 1 && caught_n >= 1, "the control answers a parked load with a younger store's byte, and the pin CHECK catches it");
    });

  // CCV_DCU_LOAD_QUEUE_BOUND (MA rev 417, 423; TI-718): the model's bounds,
  // built from its Config, equal the params' derives at the defaults; a bank
  // waiter under an endless stream of on-time hits is served within it.
  // bank-age-ignored, the control, starves it past, and the CHECK refuses.
  for (int v : {0, 1, 2})
    test(v == 1 ? "load-queue-bound-control" : v == 2 ? "load-queue-bound-ce" : "load-queue-bound", [&] {
      const bool ignored = v == 1;
      Config c = cfg(9);
      if (ignored) c.brk = "bank-age-ignored";
      if (v == 2) c.ecc_every = 1, c.ce_second = true;   // MA rev 441 (2): every read a CE
      Bench b(c);
      // MA rev 443 (2): thrice with the CE's second answer, built here from
      // the params' terms (215 at READ_TO_SLOT 3, 219 at 5, DI-143), since
      // the params hold the twice form until CCV_DCU_CE_SECOND is on.
      namespace p = ccv::prov;
      const unsigned thrice = p::kDcuBankAge +
                              2 * (3 * (p::kDcuBankQdepth - 1) + 2 + 1 + 2 * ccv::kDcuMshrPerBank + p::kDcuParkBank +
                                   p::kDcuParkInflight) +
                              p::kDcuRspStageBound;
      if (v == 2) EXPECT(b.core.lqBound() == thrice, "CCV_DCU_LOAD_QUEUE_BOUND with CE re-reads %u, want %u",
                         b.core.lqBound(), thrice);
      else EXPECT(b.core.lqBound() == ccv::prov::kDcuLoadQueueBound, "CCV_DCU_LOAD_QUEUE_BOUND %u, params %u",
                  b.core.lqBound(), ccv::prov::kDcuLoadQueueBound);
      EXPECT(b.core.rsBound() == ccv::prov::kDcuRspStageBound, "CCV_DCU_RSP_STAGE_BOUND %u, params %u",
             b.core.rsBound(), ccv::prov::kDcuRspStageBound);
      if (v != 2) EXPECT(b.core.srBound() == ccv::prov::kDcuStoreReadBound, "CCV_DCU_STORE_READ_BOUND %u, params %u",
                         b.core.srBound(), ccv::prov::kDcuStoreReadBound);
      // launch-ready at F + (CCV_LAT_FILL_NOTICE - 1) + (CCV_DCU_FILL_MERGE_MAX + 1)
      const unsigned ready = c.lat_notice - 1 + c.merge + 1;
      EXPECT(ready + b.core.rsFillBound() == ccv::prov::kDcuFillAnswerBound,
             "CCV_DCU_FILL_ANSWER_BOUND %u + %u, params %u", ready, b.core.rsFillBound(),
             ccv::prov::kDcuFillAnswerBound);
      warm(b, bank0(1), 60);
      warm(b, bank0(2), 61);
      warm(b, bank0(3), 62);
      const uint64_t P = b.t;
      b.reqs[P] = {rd(0, 2, bank0(2)), rd(1, 1, bank0(1))};
      // Every read a CE costs its bank a re-read and a rewrite, and its
      // park entry counts in the cap until the re-read's D7 (DI-153, MA rev
      // 461): the -ce stream comes at a third of the rate, three accesses a
      // lookup as the bound counts them, as MIU's credits would pace it
      // (the bench does not model request credits).
      const unsigned gap = v == 2 ? 6 : 2;
      // The stream outlasts the bound (404 at MA rev 476, DI-169; 240 at MA
      // rev 469), so the control's starved waiter crosses it.
      for (unsigned k = 1; k != 320; ++k) b.reqs[P + gap * k] = {rd(0, 2 + k, bank0(2 + k % 2))};
      b.run(P + 360 * gap);
      if (ignored) {
        EXPECT(refused(b, "past CCV_DCU_LOAD_QUEUE_BOUND"), "the control is refused");
        return;
      }
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
      EXPECT(b.h.peaks["dcu_wait_max"] <= b.core.lqBound(), "waited %llu", (unsigned long long)b.h.peaks["dcu_wait_max"]);
      if (v == 2)
        std::printf("  load-queue-bound-ce: wait max %llu, rsp stage max %llu, ce re-reads %llu\n",
                    (unsigned long long)b.h.peaks["dcu_wait_max"], (unsigned long long)b.h.peaks["dcu_rsp_stage_max"],
                    (unsigned long long)b.h.bins["dcu_ce_reread"]);
    });

  // The response stage's bound (MA rev 416-417): a late answer parks, then
  // every slot answers every cycle; MIU (the bench) yields while the level
  // stands, so its re-read finds a slot within 28 of its read. dcu-no-yield,
  // the control, never raises the level: the stream keeps the slots, and the
  // CHECK refuses.
  for (const char *mode : {"bound", "dcu-no-yield", "bound-ce"})
    test(std::string("rsp-stage-").append(mode).c_str(), [&] {
      Config c = cfg(9);
      const bool ctl = std::string(mode) == "dcu-no-yield";
      if (ctl) c.brk = mode;
      const bool ce = std::string(mode) == "bound-ce";
      // MA rev 441 (2): every read a CE. The stream is the bound test's, which
      // the CE re-reads take past the banks' entries (the bench does not
      // pace requests by MIU's credits), so over-admission is binned here,
      // not refused: the response stage's bound is what this variant holds.
      if (ce) c.ecc_every = 1, c.ce_second = true, c.credits_strict = false;
      c.rs_check = true;
      Bench b(c);
      b.yield = true;
      std::vector<uint64_t> l;
      for (unsigned k = 0; k != 8; ++k) l.push_back(0x10000 + uint64_t(k) * kLineBytes);   // banks 0..7
      const uint64_t pl = l[0] + 8 * kLineBytes, o0 = l[0] + 16 * kLineBytes;   // bank 0
      for (uint64_t pa : l) warm(b, pa);
      warm(b, pl);
      warm(b, o0);
      const uint64_t T = b.t;
      b.reqs[T] = {rd(0, 1, l[0]), rd(1, 2, pl)};
      unsigned id = 10;
      // Banks 1-4 on even cycles, 5-7 and 0 on odd ones: each bank at its rate.
      // The stream outlasts the bound (216 at MA rev 476, DI-169), so the
      // control's parked answer crosses it.
      for (uint64_t d = 2; d != 300; ++d)
        for (unsigned s = 0; s != kSlots; ++s, ++id)
          b.reqs[T + d].push_back(rd(s, id, d % 2 ? (s == 3 ? o0 : l[5 + s]) : l[1 + s]));
      b.run(T + 460);
      if (ctl) {
        EXPECT(refused(b, "past the response stage's bound"), "the control is refused");
        return;
      }
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
      EXPECT(b.h.bins["dcu_rsp_parked"] >= 1 && b.h.bins["dcu_slot_guarantee"] >= 1, "parked %llu, level %llu",
             (unsigned long long)b.h.bins["dcu_rsp_parked"], (unsigned long long)b.h.bins["dcu_slot_guarantee"]);
      EXPECT(b.rsp(2) != nullptr, "the parked answer launched");
      if (ce)
        std::printf("  rsp-stage-bound-ce: rsp stage max %llu, wait max %llu, ce re-reads %llu, second answers %llu\n",
                    (unsigned long long)b.h.peaks["dcu_rsp_stage_max"], (unsigned long long)b.h.peaks["dcu_wait_max"],
                    (unsigned long long)b.h.bins["dcu_ce_reread"], (unsigned long long)b.h.bins["dcu_ce_second"]);
    });

  // MA rev 423: the park holds banks x (k + i) (32; 40 at DI-143) and is never full. A
  // burst of conflict losers on every bank, with no response credit while
  // they drain, parks k per bank plus the reads in flight past the cap
  // (24 here); the control, banks x k = 16 entries, overflows and the
  // CHECK refuses.
  for (const char *mode : {"bound", "banks-x-k", "bound-ce"})
    test(std::string("park-full-").append(mode).c_str(), [&] {
      Config c = cfg(9);
      const bool ctl = std::string(mode) == "banks-x-k";
      const bool ce = std::string(mode) == "bound-ce";
      if (ce) c.ecc_every = 1, c.ce_second = true;   // MA rev 441 (2): every read a CE
      if (ctl) c.park = c.banks * c.park_bank;
      // banks x (k + i): 32 at READ_TO_SLOT 3, 40 at 5 (DI-143); the control banks x k.
      const unsigned want = c.banks * (c.park_bank + (ctl ? 0 : ccv::prov::kDcuParkInflight));
      EXPECT(c.park == want, "park entries %u, want %u", c.park, want);
      Bench b(c);
      std::vector<uint64_t> l;
      for (unsigned k = 0; k != 8; ++k) l.push_back(0x10000 + uint64_t(9 * k) * kLineBytes);   // banks 0..7, sets apart
      for (uint64_t pa : l) warm(b, pa);
      b.yield = true;
      std::vector<std::vector<uint64_t>> m(8);   // four lines in each bank, sets apart
      for (unsigned k = 0; k != 8; ++k)
        for (unsigned w = 0; w != 4; ++w) {
          m[k].push_back(l[k] + uint64_t(w) * 8 * 64 * kLineBytes);
          if (w) warm(b, m[k].back());
        }
      const uint64_t T = b.t;
      unsigned id = 10;
      // Bank k takes all four slots for two cycles from T + 2k: seven
      // conflict losers queue on it, read every 2 cycles. MIU gives no
      // response credit while they drain, so each bank parks k and
      // then the reads already in flight.
      for (unsigned k = 0; k != 8; ++k)
        for (uint64_t d = 0; d != 2; ++d)
          for (unsigned s = 0; s != kSlots; ++s, ++id)
            b.reqs[T + 2 * k + d].push_back(rd(s, id, m[k][(s + d) % 4]));
      b.run(T + 1);
      b.cred = 0;
      b.run(T + 40);
      b.cred = 8;
      b.run(T + 300);
      if (ctl) {
        EXPECT(refused(b, "the response park is full"), "the control is refused");
        return;
      }
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
      EXPECT(b.h.peaks["dcu_park_max"] > c.banks * c.park_bank, "the park passed banks x k: %llu",
             (unsigned long long)b.h.peaks["dcu_park_max"]);
      if (ce)
        std::printf("  park-full-bound-ce: park max %llu, rsp stage max %llu, wait max %llu, ce re-reads %llu\n",
                    (unsigned long long)b.h.peaks["dcu_park_max"], (unsigned long long)b.h.peaks["dcu_rsp_stage_max"],
                    (unsigned long long)b.h.peaks["dcu_wait_max"], (unsigned long long)b.h.bins["dcu_ce_reread"]);
    });

  // DI-158, MA rev 465 (b): an answer on a fill's victim never parks. A
  // set's eight lines are warm and a ninth misses; lines 1-7 are read round
  // robin (a read every 4 cycles), so line 0 is the PLRU victim. A first
  // run finds the cycle P of the fill's pick; then line 0 is read once, k
  // cycles before P (its PLRU touch lands after the pick), with MIU's
  // response credits stopped from then to P + 12, so its answer is lost on
  // the reserved victim: it relooks (after the write, a miss). relook-ce:
  // every read a CE, so the read's second answer comes from the relook,
  // never a park entry. relook-stale (np_stale, the RTL's tag-stale form):
  // the read never answers from its first read and relooks, lost or not.
  // victim-hit-parks, the control, parks it, and the fill's CHECK (or the
  // re-read's) refuses.
  for (const char *mode : {"relook", "relook-ce", "relook-stale", "victim-hit-parks"})
    test(std::string("park-victim-").append(mode).c_str(), [&] {
      const bool ctl = std::string(mode) == "victim-hit-parks";
      const bool ce = std::string(mode) == "relook-ce";
      const bool stale = std::string(mode) == "relook-stale";   // np_stale: every read on the victim relooks
      uint64_t rl = 0, cerl = 0, second = 0, P = 0;
      bool refusedAny = false;
      std::string fail;
      for (int k = -1; k != 10; ++k) {   // -1: the run that finds P
        Config c = cfg(9);
        if (ctl) c.brk = mode;
        if (ce) c.ecc_every = 1, c.ce_second = true;
        c.np_stale = stale;
        Bench b(c);
        std::vector<uint64_t> a;
        for (unsigned w = 0; w != 9; ++w) a.push_back(0x10000 + uint64_t(w) * c.sets * kLineBytes);   // one set
        for (unsigned w = 0; w != 8; ++w) warm(b, a[w], 60 + w);
        const uint64_t T = b.t;
        b.reqs[T].push_back(rd(0, 9, a[8]));
        unsigned id = 10;
        for (uint64_t d = 0; d < 80; d += 4, ++id) b.reqs[T + 1 + d].push_back(rd(1 + unsigned(d / 4) % 3, id, a[1 + (d / 4) % 7]));
        if (k < 0) {
          const uint64_t v0 = b.h.bins["dcu_victim_plru"] + b.h.bins["dcu_victim_invalid"];
          while (b.t < T + 200 && b.h.bins["dcu_victim_plru"] + b.h.bins["dcu_victim_invalid"] == v0) b.run(b.t + 1);
          P = b.t - 1;
          EXPECT(b.t < T + 200, "the fill picked its victim");
          continue;
        }
        const uint64_t at = P - uint64_t(k);
        b.reqs[at].push_back(rd(3, 50, a[0]));
        b.run(at);
        b.cred = 0;
        b.run(P + 12);
        b.cred = 8;
        b.run(T + 400);
        rl += b.h.bins["dcu_np_relook"] + b.h.bins["dcu_np_stale_relook"];
        cerl += b.h.bins["dcu_np_ce_relook"];
        second += b.h.bins["dcu_ce_second"];
        if (ctl) refusedAny |= refused(b, "pinned for a parked answer") || refused(b, "changed before its re-read");
        else if (!b.h.fails.empty() && fail.empty()) fail = b.h.fails[0];
        if (!ctl) EXPECT(b.rsp(50), "k %d: line 0's read answered", k);
      }
      if (ctl) {
        EXPECT(refusedAny, "the control is refused");
        return;
      }
      EXPECT(fail.empty(), "%s", fail.c_str());
      if (ce) EXPECT(cerl >= 1, "a CE'd read on the victim relooked: %llu", (unsigned long long)cerl);
      else EXPECT(rl >= 1, "a lost answer on the victim relooked: %llu", (unsigned long long)rl);
      std::printf("  park-victim-%s: pick at cycle %llu, relooks %llu, ce relooks %llu, ce second %llu\n", mode,
                  (unsigned long long)P, (unsigned long long)rl, (unsigned long long)cerl, (unsigned long long)second);
    });

  // MA rev 443 (3a): a CE's re-read counts as its load's read in the
  // same-line order, so a younger store to the line, queued before the CE
  // was found, waits for it and stays out of the second answer.
  // ce-reread-unordered, the control, lets the store go first, and the
  // store CHECK refuses it.
  for (bool ctl : {false, true})
    test(ctl ? "ce-reread-unordered-control" : "ce-reread-order", [&] {
      Config c = cfg(9);
      c.ecc_every = 1;
      c.ce_second = true;
      if (ctl) c.brk = "ce-reread-unordered";
      Bench b(c);
      b.reqs[b.t] = {st(0, 1, 0x8000, 0, 0x44)};   // owned and dirty, so the store hits
      b.run(b.t + 120);
      const uint64_t T = b.t;
      b.reqs[T] = {rd(0, 2, 0x8000)};
      // The store lands after the load's first read (a store 0-1 cycles
      // behind an older load is applied first today, a separate question:
      // DI-135) and before its re-read.
      b.reqs[T + 3] = {st(1, 3, 0x8000, 0, 0xa5)};
      b.run(T + 80);
      if (ctl) {
        EXPECT(refused(b, "read before an older load of it"), "the control is refused");
        return;
      }
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
      std::vector<const Rsp *> a;
      for (const auto &l : b.rsps)
        if (l.r.req_id == 2) a.push_back(&l.r);
      EXPECT(a.size() == 2 && a[0]->line == a[1]->line && a[1]->line[0] == 0x44,
             "two answers, the second without the younger store");
      EXPECT(b.rsp(3) != nullptr, "the store answered");
    });

  // MA rev 443 (3b): from a CE's first read to its re-read the line stays
  // put (pinned): an invalidating probe landing between waits, and the
  // re-read finds the way its first read hit (the CHECK).
  // ce-reread-unpinned, the control, lets the probe invalidate first.
  for (bool ctl : {false, true})
    test(ctl ? "ce-reread-unpinned-control" : "ce-reread-pin", [&] {
      Config c = cfg(9);
      c.ecc_every = 1;
      c.ce_second = true;
      if (ctl) c.brk = "ce-reread-unpinned";
      Bench b(c);
      warm(b, 0x7000);
      const uint64_t T = b.t;
      b.reqs[T] = {rd(0, 2, 0x7000)};
      b.probes[T + 3] = Probe{9, 0x7000, true};
      b.run(T + 120);
      if (ctl) {
        EXPECT(refused(b, "did not find the way its first read hit"), "the control is refused");
        return;
      }
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
      unsigned n = 0;
      for (const auto &l : b.rsps) n += l.r.req_id == 2;
      EXPECT(n == 2 && b.rspLast(2) && b.rspLast(2)->flip < 0, "the corrected second answer");
    });

  // MA rev 444 (DI-135 (4)): same-line lookups order by landing (slot order
  // within a cycle), a load from its landing to its D included. A store hit
  // landing 0-3 cycles after an older load of its line (later slot in the
  // same cycle) stays out of the load's answer; a store on an earlier slot
  // of the same cycle is older, and the load sees it. dcu-order-by-d, the
  // control, places the load at its D: the store landing a cycle behind
  // reads first, and the store CHECK, by landing, refuses it.
  for (bool ctl : {false, true})
    test(ctl ? "order-by-d-control" : "order-by-landing", [&] {
      for (int off = -1; off != 4; ++off) {
        if (ctl && off != 1) continue;
        Config c = cfg(9);
        if (ctl) c.brk = "dcu-order-by-d";
        Bench b(c);
        b.reqs[b.t] = {st(0, 1, 0x8000, 0, 0x44)};   // owned and dirty, so the store hits
        b.run(b.t + 120);
        const uint64_t T = b.t;
        if (off < 0) b.reqs[T] = {st(0, 3, 0x8000, 0, 0xa5), rd(1, 2, 0x8000)};   // the store is older
        else if (off == 0) b.reqs[T] = {rd(0, 2, 0x8000), st(1, 3, 0x8000, 0, 0xa5)};
        else {
          b.reqs[T] = {rd(0, 2, 0x8000)};
          b.reqs[T + uint64_t(off)] = {st(1, 3, 0x8000, 0, 0xa5)};
        }
        b.run(T + 80);
        if (ctl) {
          EXPECT(refused(b, "read before an older load of it"), "the control is refused");
          continue;
        }
        EXPECT(b.h.fails.empty(), "off %d: %s", off, b.h.fails.empty() ? "" : b.h.fails[0].c_str());
        EXPECT(b.rsp(2) && b.rsp(3), "off %d: both answered", off);
        if (b.rsp(2))
          EXPECT(b.rsp(2)->line[0] == (off < 0 ? 0xa5 : 0x44), "off %d: the load read %02x", off, b.rsp(2)->line[0]);
      }
    });

  // MA rev 446 (DI-136): the RTL compares a lead's set, not its line, and
  // only where a store is involved. A store hit queues as a store read; a
  // load of another line in its set landing behind it is a false block
  // (bin dcu_order_set_false); a load behind a load of the set is none.
  // A store's write outstanding counts as the RTL's pending entry.
  // CCV_DCU_ORDER_SET blocks it as the RTL would: the load loses its
  // on-time access, waits, and answers no sooner.
  for (bool set : {false, true})
    test(set ? "order-set-blocks" : "order-set-false-bin", [&] {
      Config c = cfg(9);
      c.order_set = set;
      Bench b(c);
      const uint64_t other = 0x8000 + uint64_t(c.sets) * kLineBytes;   // same set, same bank
      EXPECT(b.core.bankOf(other) == b.core.bankOf(0x8000), "same bank");
      b.reqs[b.t] = {st(0, 1, other, 0, 0x44)};   // owned and dirty, so the store hits
      b.reqs[b.t + 40] = {rd(0, 4, 0x8000)};
      b.run(b.t + 160);
      const uint64_t T = b.t;
      b.reqs[T] = {rd(0, 5, 0x8000)};
      b.reqs[T + 1] = {rd(1, 6, 0x8000 + 2 * uint64_t(c.sets) * kLineBytes)};   // load behind load: no block
      b.run(T + 40);
      EXPECT(b.h.bins["dcu_order_set_false"] == 0, "load behind load: %llu", (unsigned long long)b.h.bins["dcu_order_set_false"]);
      const uint64_t lose0 = b.h.bins["dcu_bank_loser"];
      const uint64_t U = b.t;
      b.reqs[U] = {st(0, 3, other, 0, 0xa5), rd(1, 2, 0x8000)};
      b.run(U + 80);
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
      EXPECT(b.rsp(2) && b.rsp(3), "both answered");
      EXPECT(b.h.bins["dcu_order_set_false"] == 1, "false blocks %llu", (unsigned long long)b.h.bins["dcu_order_set_false"]);
      const uint64_t lost = b.h.bins["dcu_bank_loser"] - lose0;
      std::printf("  order-set: set=%d bank losers %llu, load answered at +%llu\n", int(set), (unsigned long long)lost,
                  b.rsp(2) ? (unsigned long long)(b.at(2) - U) : 0ull);
      static uint64_t at_full = 0;   // the full-line run's answer, first
      if (!set) at_full = b.at(2) - U;
      else EXPECT(b.at(2) - U >= at_full, "the set compare never answers sooner: +%llu, +%llu",
                  (unsigned long long)(b.at(2) - U), (unsigned long long)at_full);
    });

  // MA rev 447 (DI-139): a recovered UE's load counts as unread in its
  // line's order until its second answer. Its refetch waits (it lost the
  // bank, so it is late); a younger store to the line misses on the
  // invalidated way and fills first. The store must not merge into that
  // fill ahead of the load, nor write before the load's second answer, which
  // reads the line as it was. ue-refetch-unordered, the control, lets the
  // store merge: the second answer shows its byte, and the CHECK refuses.
  for (bool ctl : {false, true})
    test(ctl ? "ue-refetch-unordered-control" : "ue-refetch-order", [&] {
      Config c = cfg(9);
      c.ue_line_set = true;
      c.ue_line = 0x8000;
      c.ue_line_at = 1000;
      if (ctl) c.brk = "ue-refetch-unordered";
      Bench b(c);
      uint64_t near = 0;
      for (uint64_t k = 1; k != 4096 && !near; ++k)
        if (b.core.bankOf(0x8000 + k * kLineBytes) == b.core.bankOf(0x8000)) near = 0x8000 + k * kLineBytes;
      warm(b, 0x8000);
      warm(b, near);
      b.reqs[b.t] = {rd(0, 1, 0x8000)};
      b.run(b.t + 40);
      EXPECT(b.rsp(1) && b.rsp(1)->line[0] != 0xa5, "the line's first byte");
      const uint8_t before = b.rsp(1) ? b.rsp(1)->line[0] : 0;
      const uint64_t T = std::max(b.t, c.ue_line_at);
      b.reqs[T] = {rd(0, 7, near), rd(1, 2, 0x8000)};   // 0x8000 loses the bank: its UE's refetch is late
      b.reqs[T + 1] = {st(0, 3, 0x8000, 0, 0xa5)};
      b.run(T + 200);
      EXPECT(b.h.bins["ue_recover"] == 1, "the aimed UE recovers");
      const Rsp *two = b.rspLast(2);
      if (ctl) {
        EXPECT(refused(b, "recovered UE's load") || refused(b, "before an older load"), "the control is refused");
        EXPECT(two && two->line[0] == 0xa5, "the control's second answer shows the store: %02x", two ? two->line[0] : 0);
        return;
      }
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
      EXPECT(b.rsp(3) && two && !two->ue_first, "both answered: store %d, load %d (%d)", b.rsp(3) != nullptr, two != nullptr, two ? int(two->ue_first) : -1);
      if (two) EXPECT(two->line[0] == before, "the second answer reads the line before the store: %02x", two->line[0]);
      std::printf("  ue-refetch: merge waits %llu, refilled hits %llu, merged behind %llu\n",
                  (unsigned long long)b.h.bins["dcu_st_merge_ue_wait"], (unsigned long long)b.h.bins["ue_second_refilled_hit"],
                  (unsigned long long)b.h.bins["dcu_st_merge_behind"]);
    });

  // CRU's config access (MA-72, PF-62): the registers read back as the
  // model's configuration, writes clamp into range and replace the
  // prefetcher, the counters are read-only, other addresses read 0.
  test("cfg-access", [&] {
    Bench b(cfg(7));
    EXPECT(b.core.cfgAccess(false, 0x00, 0) == 0x1c, "PF_CTRL at reset, prefetcher off: %x", b.core.cfgAccess(false, 0x00, 0));
    EXPECT(b.core.cfgAccess(false, 0x01, 0) == (4u | 16u << 8 | 4u << 16 | 2u << 20 | 32u << 24), "PF_SHAPE's defaults");
    EXPECT(b.core.cfgAccess(false, 0x02, 0) == (16u | 4u << 8 | 4u << 16), "PF_LIMITS' defaults");
    EXPECT(b.core.cfgAccess(false, 0x03, 0) == (12u | 25u << 8 | 75u << 16), "PF_THROTTLE's defaults");
    EXPECT(b.core.cfgAccess(true, 0x00, 0x1d) == 0, "a write answers 0");
    EXPECT(b.core.config().pf.en, "EN written on");
    EXPECT(b.core.cfgAccess(true, 0x01, 0u | 0u << 8 | 0u << 16 | 0u << 20 | 63u << 24) == 0, "a write answers 0");
    EXPECT(b.core.cfgAccess(false, 0x01, 0) == (0u | 1u << 8 | 1u << 16 | 1u << 20 | 32u << 24), "out of range clamped: %x", b.core.cfgAccess(false, 0x01, 0));
    b.core.cfgAccess(true, 0x02, 31u | 31u << 8 | 7u << 16);
    EXPECT(b.core.cfgAccess(false, 0x02, 0) == (16u | 16u << 8 | 4u << 16), "limits clamped: %x", b.core.cfgAccess(false, 0x02, 0));
    b.core.cfgAccess(true, 0x03, 10u | 120u << 8 | 50u << 16);
    EXPECT(b.core.cfgAccess(false, 0x03, 0) == (10u | 100u << 8 | 50u << 16), "throttle: %x", b.core.cfgAccess(false, 0x03, 0));
    EXPECT(b.core.config().pf.epoch == 1024, "EPOCH is log2 cycles");
    b.core.cfgAccess(true, 0x10, 77);
    for (unsigned a = 0x10; a <= 0x15; ++a) EXPECT(b.core.cfgAccess(false, a, 0) == 0, "counter %x reads 0, read-only", a);
    b.core.cfgAccess(true, 0x3f, 5);
    EXPECT(b.core.cfgAccess(false, 0x3f, 0) == 0 && b.core.cfgAccess(false, 0x04, 0) == 0, "unmapped reads 0");
    b.core.cfgAccess(true, 0x00, 0x1d | 1u << 8);
    EXPECT(b.core.cfgAccess(false, 0x00, 0) == 0x1d, "CLEAR clears itself: %x", b.core.cfgAccess(false, 0x00, 0));
    warm(b, 0x1000);
    EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
  });

  // CCV_DCU_WARM (MA 635): a preloaded line is resident before the first
  // cycle; its first read hits with the preloaded data, sends nothing to MLC,
  // and the preload leaves PLRU at reset.
  test("warm-preload", [&] {
    Bench b(cfg(7));
    const unsigned v0 = b.core.victimWay(0x1000);
    Line l{};
    for (unsigned i = 0; i != kLineBytes; ++i) l[i] = uint8_t(0x5a ^ i);
    b.core.preload(0x1010, l);   // any address in the line
    EXPECT(b.core.victimWay(0x1000) == v0, "preload touched PLRU: victim %u, was %u", b.core.victimWay(0x1000), v0);
    b.reqs[2].push_back(rd(0, 1, 0x1000));
    b.run(40);
    EXPECT(b.rsp(1) && b.rsp(1)->hit && b.rsp(1)->data && b.rsp(1)->line == l, "a hit with the preloaded data");
    EXPECT(b.mlc.empty(), "a preloaded line sent %zu request(s) to MLC", b.mlc.size());
    EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
  });

  // MA 638 (on DI-280): the SV-hosted lockstep's tp-idle check (MA 637)
  // reads the core's tpMask() every cycle, and its controls make only the
  // miss class fire. Here each of the eight classes fires on a stimulus that
  // makes its event, from a warm line whose hits report none; tp-<class>-dead,
  // each class's control, clears that bit (testTpKill) and must be caught, so
  // a dead class cannot pass as idle.
  {
    struct Cls { unsigned bit; const char *name; };
    const Cls cls[] = {{kTpMiss, "miss"}, {kTpFill, "fill"}, {kTpStore, "store"}, {kTpWb, "wb"},
                       {kTpPrb, "prb"},   {kTpMon, "mon"},   {kTpPf, "pf"},       {kTpErr, "err"}};
    const uint64_t L = 0x3000, M = 0x3000 + 64 * kLineBytes;
    test("tp-hit-idle", [&] {
      Bench b(cfg(9));
      warm(b, L);
      EXPECT(b.tp_seen & kTpMiss && b.tp_seen & kTpFill, "the warm's miss and fill reported (%#x)", b.tp_seen);
      b.tp_seen = 0;
      for (unsigned k = 0; k != 20; ++k) b.reqs[b.t + 3 * k] = {rd(k % kSlots, k, L)};
      b.run(b.t + 80);
      EXPECT(b.tp_seen == 0, "hits report no class (%#x)", b.tp_seen);
      EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
    });
    for (const Cls &k : cls)
      for (bool ctl : {false, true}) {
        const std::string name = std::string("tp-") + k.name + (ctl ? "-dead-control" : "-fires");
        test(name.c_str(), [&] {
          Config c = cfg(9);
          const std::string n = k.name;
          if (n == "wb") c.ways = 1;
          if (n == "pf") c.pf.en = true;
          if (n == "err") c.ecc_every = 1;
          Bench b(c);
          if (ctl) b.core.testTpKill(k.bit);
          if (n == "wb") {   // a dirty line, then a read of its set evicts it
            b.reqs[b.t] = {st(0, 70, L, 0, 0x11)};
            b.run(b.t + 60);
          } else if (n != "pf") {
            warm(b, L);
          }
          b.tp_seen = 0;
          const uint64_t T = b.t;
          if (n == "miss" || n == "fill") b.reqs[T] = {rd(0, 1, M)};
          if (n == "store") b.reqs[T] = {st(0, 1, L, 0, 0x22)};
          if (n == "wb") b.reqs[T] = {rd(0, 1, L + uint64_t(c.sets) * kLineBytes)};
          if (n == "prb") b.probes[T] = Probe{0, L, true};
          if (n == "mon") {
            Req r = rd(0, 1, L);
            r.arm = true;
            r.arm_warp = 3;
            b.reqs[T] = {r};
          }
          if (n == "err") b.reqs[T] = {rd(0, 1, L)};
          if (n == "pf")   // a stream the prefetcher trains on
            for (unsigned d = 0; d != 200; ++d) b.reqs[T + d] = {rd(d % kSlots, d & 0xff, 0x40000 + uint64_t(d) * kLineBytes)};
          b.run(T + (n == "pf" ? 400 : 80));
          const bool fired = b.tp_seen & k.bit;
          if (ctl) EXPECT(!fired, "the dead class passes as idle (%#x)", b.tp_seen);
          else EXPECT(fired, "class %s fired (%#x)", k.name, b.tp_seen);
          EXPECT(b.h.fails.empty(), "%s", b.h.fails.empty() ? "" : b.h.fails[0].c_str());
        });
      }
  }

  if (g_fail) std::fprintf(stderr, "dcu-test: %d failure(s)\n", g_fail);
  else std::printf("dcu-test: all passed\n");
  return g_fail ? 1 : 0;
}
