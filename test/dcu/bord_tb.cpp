//===-- bord_tb.cpp - dcu_bord bench: one bank's store bookings and dirty bits ===//
//
// Drives dcu_bord as its bank's dcu_bctl does: one access every other cycle
// at most (the half-rate bank); a booked write takes the access bw names; a
// store read only where bk allows it, its {set, way} and entry a cycle
// after the lead; fills' writes in free cycles, their {set, way} and dirty
// bit a cycle on; dirty-row reads now and then.
//
// Checks, every cycle, against a value model (the model's booking: at most
// two stores between read and write, each written exactly the gap after its
// read): bk, bh and bha, bw and bwa, the store-data read two cycles after the grant
// (re, ra), the free in the write's cycle (fe, fi), and each row read
// against the dirty bits (a store's seen from the cycle after its write, a
// fill's from three after its W).
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py): idle is reset and nothing; medium a store about one
// access in 4; high a store at every access bk allows.
// --control nodirty|three labels a control build (CCV_CTL_BORD_NODIRTY,
// CCV_CTL_BORD_THREE), which must fail; --control busy has the bench's
// bctl ignore bh (an access in the cycle before a booked write), which
// bord_write_busy must catch.
//===----------------------------------------------------------------------===//
#include "Vdcu_bord.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <deque>
#include <memory>
#include <random>
#include <string>
#include <vector>

#include "ccv_params.h"

namespace {

constexpr unsigned kSets = 64, kWays = 8, kNE = 12;
#ifdef BORD_GAP
constexpr unsigned kGap = BORD_GAP;   // a unit at another gap (-GGAP)
#else
constexpr unsigned kGap = ccv::prov::kDcuGap;
#endif

int g_argc;
char **g_argv;

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vdcu_bord> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;

  explicit Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vdcu_bord>(ctx.get());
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
  }
  void edge() {
    dut->dcu_core_clk = 0;
    eval();
    dut->dcu_core_clk = 1;
    eval();
    ++cyc;
  }
  void quiet() {
    dut->sg_cc04h = 0;
    dut->fw_cc04h = 0;
    dut->rv_cc04h = 0;
    dut->flv_cc04h = 0;
    dut->fbk_cc04h = 0;
  }
  void reset() {
    dut->rst_n = 0;
    quiet();
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();
  }
  void fail(const std::string &what) {
    if (++fails <= 20) std::fprintf(stderr, "bord: cycle %llu: %s\n", (unsigned long long)cyc, what.c_str());
  }
  void expect(bool ok, const std::string &what) {
    ++checked;
    if (!ok) fail(what);
  }
};

struct Book {
  uint64_t w;     // the write's cycle
  unsigned sa, si;
};

int run(const std::string &scenario, const char *vcd, const std::string &ctl, uint64_t seed) {
  Bench b(vcd);
  std::mt19937_64 r(seed);
  auto below = [&](unsigned n) { return unsigned(r() % n); };
  const bool rnd = scenario.empty();
  const unsigned n = rnd ? 40000 : scenario == "idle" ? 3000 : 4000;
  const bool idle = scenario == "idle";

  // The model.
  std::deque<Book> book;                         // grant order
  std::array<std::array<bool, kWays>, kSets> dirty{};
  struct Upd {
    uint64_t at;   // seen from this cycle
    unsigned set, way;
    bool v;
  };
  std::vector<Upd> upd;
  std::deque<std::pair<uint64_t, unsigned>> reads;   // a store read's entry, due at G + 2
  struct Row {
    uint64_t lead;
    unsigned set;
    unsigned val = 0;   // the row as it stood two cycles after the lead
  };
  std::deque<Row> rows;
  // The access decided for the next cycle (as dcu_bctl's grant flops).
  enum Kind { None, Store, Fill, Write } next = None;
  unsigned nsa = 0, nsi = 0, nfa = 0;
  bool nfd = false;
  bool busy = false;   // this cycle's access takes the next one too
  // Last cycle's lead's payload, owed now.
  unsigned pSa = 0, pSi = 0, pFa = 0, pRs = 0;
  bool pFd = false;
  unsigned stores = 0, fills = 0, writes = 0, rowsRead = 0, twoLive = 0, refused = 0, dirtyHit = 0, fillLeads = 0;
  unsigned nextEntry = 0, bookedLive = 0;

  b.reset();
  const uint64_t base = b.cyc;
  bool bkQ = true;   // dcu_bctl's bk flop (its reset sets it)
  for (uint64_t c = 0; c < n; ++c) {
    auto &d = *b.dut;
    const uint64_t now = b.cyc;
    // Apply the updates seen from now.
    for (auto it = upd.begin(); it != upd.end();)
      if (it->at <= now) {
        dirty[it->set][it->way] = it->v;
        it = upd.erase(it);
      } else {
        ++it;
      }

    // ---- This cycle's inputs: the access decided last cycle, the payloads ---
    b.quiet();
    d.sg_cc04h = next == Store;
    d.fw_cc04h = next == Fill;
    d.sa_cc05h = pSa;
    d.si_cc05h = pSi;
    d.fa_cc05h = pFa;
    d.fd_cc05h = pFd;
    d.rs_cc05h = pRs;
    const bool sNow = next == Store, fNow = next == Fill;
    const unsigned sNowA = nsa, sNowI = nsi, fNowA = nfa;
    const bool fNowD = nfd;
    if (sNow) {
      book.push_back({now + kGap, nsa, nsi});
      reads.push_back({now + 2, nsi});
      ++stores;
    }
    if (fNow) {
      upd.push_back({now + 3, fNowA >> 3, fNowA & 7, fNowD});
      ++fills;
    }
    pSa = sNowA;
    pSi = sNowI;
    pFa = fNowA;
    pFd = fNowD;
    // A row read now and then (its set a cycle on): dcu_bctl's lead, or a
    // fill's lead for this bank (bank 0) or another (no read).
    const bool lead = !idle && below(rnd ? 3 : 8) == 0;
    const unsigned how = lead ? below(3) : 0;
    const bool rv = lead && how != 2;
    d.rv_cc04h = lead && how == 0;
    d.flv_cc04h = lead && how != 0;
    d.fbk_cc04h = !lead || how == 0 ? 0 : how == 1 ? 1 : 1u << (1 + below(7));
    fillLeads += lead && how == 1;
    pRs = below(kSets);
    if (rv) rows.push_back({now, pRs, 0});
    for (Row &x : rows)
      if (x.lead + 2 == now) {
        x.val = 0;
        for (unsigned w = 0; w < kWays; ++w) x.val |= unsigned(dirty[x.set][w]) << w;
      }
    d.eval();

    // ---- Outputs against the model ------------------------------------------
    size_t liveNext = 0;   // bookings live at the next access (writes at now + 2 on)
    for (const Book &x : book) liveNext += x.w >= now + 2;
    // bk for the next cycle's access: the RTL knew the grants up to last
    // cycle; a store now leaves the next access busy anyway.
    size_t liveBk = 0;
    for (const Book &x : book) liveBk += x.w >= now + 2 && !(sNow && x.w == now + kGap);
    // bk as dcu_bctl flops it (DI-190 (C)): bk1 after a store read granted
    // last cycle, else bk0, both from last cycle's outputs.
    const bool bkNow = bkQ;
    bkQ = d.sg_cc04h ? d.bk1_cc06h : d.bk0_cc06h;
    if (!(sNow || busy) && c >= 2) {   // (bk reads 0 while the flopped reset clears)
      const bool want = liveBk < 2;
      b.expect(bkNow == want, std::string("bk ") + (bkNow ? "1" : "0") + ", " +
                                             std::to_string(liveBk) + " bookings live");
    }
    const Book *wNext = nullptr, *wNow = nullptr, *wHold = nullptr;
    for (const Book &x : book) {
      if (x.w == now + 2) wHold = &x;
      if (x.w == now + 1) wNext = &x;
      if (x.w == now) wNow = &x;
    }
    b.expect(bool(d.bh_cc06h) == (wHold != nullptr), "bh");
    if (wHold && d.bh_cc06h) b.expect(d.bha_cc06h == wHold->sa, "bha " + std::to_string(d.bha_cc06h) + " want " + std::to_string(wHold->sa));
    b.expect(bool(d.bw_cc06h) == (wNext != nullptr), "bw");
    if (wNext && d.bw_cc06h) b.expect(d.bwa_cc06h == wNext->sa, "bwa " + std::to_string(d.bwa_cc06h) + " want " + std::to_string(wNext->sa));
    b.expect(bool(d.fe_cc06h) == (wNow != nullptr), "fe");
    if (wNow && d.fe_cc06h) b.expect(d.fi_cc06h == wNow->si, "fi " + std::to_string(d.fi_cc06h) + " want " + std::to_string(wNow->si));
    const bool reWant = !reads.empty() && reads.front().first == now;
    b.expect(bool(d.re_cc06h) == reWant, "re");
    if (reWant) {
      if (d.re_cc06h) b.expect(d.ra_cc06h == reads.front().second, "ra");
      reads.pop_front();
    }
    if (!rows.empty() && rows.front().lead + 3 == now) {
      const unsigned wv = rows.front().val;
      b.expect(d.dr_cc06h == wv, "dirty row " + std::to_string(rows.front().set) + ": " + std::to_string(d.dr_cc06h) +
                                     " want " + std::to_string(wv));
      dirtyHit += wv != 0;
      rows.pop_front();
      ++rowsRead;
    }
    // The bookings' sets: live from G + 2 through W (unordered).
    {
      std::vector<unsigned> want, got;
      for (const Book &x : book)
        if (x.w - kGap + 2 <= now) want.push_back(x.sa >> 3);
      for (unsigned e = 0; e < 2; ++e)
        if ((d.bkl_cc06h >> e) & 1) got.push_back((d.bks_cc06h >> (6 * e)) & 63);
      std::sort(want.begin(), want.end());
      std::sort(got.begin(), got.end());
      b.expect(want == got, "booked sets: " + std::to_string(got.size()) + " live, want " + std::to_string(want.size()));
      bookedLive += !want.empty();
    }
    if (wNow) {
      ++writes;
      upd.push_back({now + 1, wNow->sa >> 3, wNow->sa & 7, true});
    }
    twoLive += liveNext >= 2;

    // ---- Next cycle's access (dcu_bctl's arbitration, from flops) ----------
    next = None;
    const bool busyNext = sNow || fNow || wNow;   // this cycle's access takes the next
    if (wNext) {
      next = Write;
    } else if (!busyNext && !idle && (!wHold || ctl == "busy")) {   // busy: the bench's bctl ignores bh
      const unsigned rate = rnd ? 2 : scenario == "high" ? 1 : 4;
      const bool want = below(rate) == 0;
      if (want && bkNow) {
        next = Store;
        nsa = below(kSets) << 3 | below(kWays);
        nsi = nextEntry;
        nextEntry = (nextEntry + 1) % kNE;
      } else if (want) {
        ++refused;
      } else if (rnd && below(3) == 0) {
        next = Fill;
        nfa = below(kSets) << 3 | below(kWays);
        nfd = below(2);
      }
    }
    busy = busyNext;
    while (!book.empty() && book.front().w <= now) book.pop_front();
    b.edge();
  }
  (void)base;
  // At a gap of 5 the bank's cadence alone keeps a third booking out (its
  // writes' busy cycles leave no access between), so bk never refuses.
  if (rnd && ctl.empty() && (!stores || !fills || !writes || !rowsRead || !fillLeads || !twoLive || (kGap >= 6 && !refused) || !dirtyHit || !bookedLive)) {
    std::fprintf(stderr, "bord: coverage: stores %u fills %u writes %u rows %u fill_leads %u two_live %u refused %u dirty_rows %u\n",
                 stores, fills, writes, rowsRead, fillLeads, twoLive, refused, dirtyHit);
    ++b.fails;
  }
  if (rnd)
    std::printf("bord: coverage: stores=%u fills=%u writes=%u rows=%u fill_leads=%u two_live=%u refused=%u dirty_rows=%u\n", stores,
                fills, writes, rowsRead, fillLeads, twoLive, refused, dirtyHit);
  const std::string tag = ctl.empty() ? ":" : " control " + ctl + ":";
  std::printf("bord%s %s: %llu cycles, %u values checked, %u mismatches: %s\n", tag.c_str(),
              rnd ? "random" : scenario.c_str(), (unsigned long long)b.cyc, b.checked, b.fails,
              b.fails ? "FAIL" : "PASS");
  return b.fails ? 1 : 0;
}

}  // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  g_argv = argv;
  std::string scenario, ctl;
  const char *vcd = nullptr;
  uint64_t seed = 1;
  for (int i = 1; i + 1 < argc; ++i) {
    if (!std::strcmp(argv[i], "--control")) {
      ctl = argv[i + 1];
      if (ctl != "nodirty" && ctl != "three" && ctl != "busy") {
        std::fprintf(stderr, "bord: unknown control %s\n", ctl.c_str());
        return 2;
      }
    }
    if (!std::strcmp(argv[i], "--seed")) seed = std::strtoull(argv[i + 1], nullptr, 0);
  }
  for (int i = 1; i + 2 < argc; ++i)
    if (!std::strcmp(argv[i], "--cg")) {
      scenario = argv[i + 1];
      vcd = argv[i + 2];
      if (scenario != "idle" && scenario != "medium" && scenario != "high") {
        std::fprintf(stderr, "bord: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, ctl, seed);
}
