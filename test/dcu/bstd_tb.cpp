//===-- bstd_tb.cpp - dcu_bstd bench: one bank's store-data entries -------===//
//
// Drives dcu_bstd as ccv_miu_dcu_req and its bank's dcu_bctl do: each slot's
// lead (valid, lead_set_index's bank bits) at H+1 and its payload (coh_op,
// drop, write_data, byte_mask) at H+3, several slots on the bank at once at
// times (MIU drops all but the lowest, and now and then that one too); MIU's
// credits (a store is sent only while the bank has an entry for it, counting
// those in flight); dcu_bctl's reads of entries in use (a store hit's or a
// fill's merge) and their frees.
//
// Checks, every cycle, against a value model (the tab's dcu_bstd: the
// lowest free entry, taken by a store that is not dropped): the store bit
// and its index at H+4, each read's data and mask two cycles after its grant,
// and std_ret a cycle after each free.
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py): idle is reset and nothing; medium a lookup on the
// bank about one cycle in 3; high one nearly every cycle.
// --control highest|dropwrite labels a control build (CCV_CTL_BSTD_HIGHEST,
// CCV_CTL_BSTD_DROPWRITE), which must fail; --control freeread frees an
// entry in its read's grant cycle, which bstd_free_read must catch.
//===----------------------------------------------------------------------===//
#include <algorithm>
#include "Vdcu_bstd.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include <array>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <deque>
#include <memory>
#include <random>
#include <string>
#include <vector>

namespace {

constexpr unsigned kSlots = 4, kNB = 3, kNE = 12, kWD = 1024, kWM = 128, kWC = 4, kBank = 0;

int g_argc;
char **g_argv;

template <typename W> void setBit(W &w, unsigned bit, bool v) {
  const uint32_t m = uint32_t(1) << (bit % 32);
  w[bit / 32] = v ? (w[bit / 32] | m) : (w[bit / 32] & ~m);
}
template <typename W> bool getBit(const W &w, unsigned bit) { return (w[bit / 32] >> (bit % 32)) & 1; }
template <typename W> void setBits(W &w, unsigned lsb, unsigned width, uint64_t v) {
  for (unsigned i = 0; i < width; ++i) setBit(w, lsb + i, (v >> i) & 1);
}

using Line = std::vector<uint32_t>;   // a line or a mask, 32 bits a word

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vdcu_bstd> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;

  explicit Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vdcu_bstd>(ctx.get());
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
    dut->rv_cc01h = 0;
    dut->drop_cc03h = 0;
    dut->re_cc04h = 0;
    dut->fe_cc04h = 0;
    for (unsigned w = 0; w < kSlots * kWC / 32 + 1 && w < 1; ++w) dut->coh_cc03h = 0;
  }
  void reset() {
    dut->rst_n = 0;
    quiet();
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();
  }
  void fail(const std::string &what) {
    if (++fails <= 20) std::fprintf(stderr, "bstd: cycle %llu: %s\n", (unsigned long long)cyc, what.c_str());
  }
  void expect(bool ok, const std::string &what) {
    ++checked;
    if (!ok) fail(what);
  }
};

int run(const std::string &scenario, const char *vcd, const std::string &ctl, uint64_t seed) {
  Bench b(vcd);
  std::mt19937_64 r(seed);
  auto below = [&](unsigned n) { return unsigned(r() % n); };
  const bool rnd = scenario.empty();
  const unsigned n = rnd ? 40000 : scenario == "idle" ? 3000 : 4000;
  const unsigned rate = rnd ? 2 : scenario == "high" ? 1 : 3;   // a lookup on the bank one cycle in rate
  const bool noise = rnd;

  // The model.
  std::array<bool, kNE> used{};
  std::array<uint64_t, kNE> since{};   // the cycle its store's payload landed
  std::array<Line, kNE> data, mask;
  struct Pay {
    bool on = false, store = false, drop = false;
    unsigned slot = 0, coh = 0;
    Line wd, bm;
  };
  std::deque<Pay> pipe(2);   // the payload owed two cycles after its lead
  unsigned inflight = 0;      // stores led, payload not yet landed
  bool wantSv = false;
  unsigned wantIx = 0;
  bool wantRead = false, wantRet = false, readNext = false;
  unsigned readE = 0, readNextE = 0;
  unsigned stores = 0, drops = 0, reads = 0, frees = 0, multi = 0, full = 0;

  b.reset();
  for (uint64_t c = 0; c < n; ++c) {
    auto &d = *b.dut;
    // ---- Outputs against the model ------------------------------------------
    b.expect(bool(d.sv_cc04h) == wantSv, std::string("store bit ") + (d.sv_cc04h ? "1" : "0"));
    if (wantSv && d.sv_cc04h)
      b.expect(d.ix_cc04h == wantIx, "index " + std::to_string(d.ix_cc04h) + " want " + std::to_string(wantIx));
    b.expect(bool(d.ret_cc05h) == wantRet, "std_ret");
    if (wantRead) {
      bool ok = true;
      for (unsigned w = 0; w < kWD / 32; ++w) ok = ok && d.rd_cc06h[w] == data[readE][w];
      b.expect(ok, "read data of entry " + std::to_string(readE));
      ok = true;
      for (unsigned w = 0; w < kWM / 32; ++w) ok = ok && d.rm_cc06h[w] == mask[readE][w];
      b.expect(ok, "read mask of entry " + std::to_string(readE));
    }
    wantSv = wantRet = false;
    wantRead = readNext, readE = readNextE, readNext = false;   // a read's data two cycles after its grant

    // ---- The payload owed now (led two cycles ago) ---------------------------
    Pay p = pipe.front();
    pipe.pop_front();
    d.drop_cc03h = 0;
    d.coh_cc03h = 0;
    for (unsigned s = 0; s < kSlots; ++s) {   // every slot's payload: noise, the picked one real
      for (unsigned w = 0; w < kWD / 32; ++w) d.wd_cc03h[s * kWD / 32 + w] = noise ? uint32_t(r()) : 0;
      for (unsigned w = 0; w < kWM / 32; ++w) d.bm_cc03h[s * kWM / 32 + w] = noise ? uint32_t(r()) : 0;
      if (noise) {
        d.coh_cc03h |= uint32_t(below(16)) << (s * kWC);
        if (below(2)) d.drop_cc03h |= 1u << s;
      }
    }
    if (p.on) {
      d.coh_cc03h = (d.coh_cc03h & ~(0xfu << (p.slot * kWC))) | (p.coh << (p.slot * kWC));
      d.drop_cc03h = (d.drop_cc03h & ~(1u << p.slot)) | (unsigned(p.drop) << p.slot);
      for (unsigned w = 0; w < kWD / 32; ++w) d.wd_cc03h[p.slot * kWD / 32 + w] = p.wd[w];
      for (unsigned w = 0; w < kWM / 32; ++w) d.bm_cc03h[p.slot * kWM / 32 + w] = p.bm[w];
      if (p.store) --inflight;
      if (p.store && !p.drop) {
        unsigned e = 0;
        while (e < kNE && used[e]) ++e;
        if (e == kNE) b.fail("model: no free entry");
        else {
          used[e] = true, since[e] = c, data[e] = p.wd, mask[e] = p.bm;
          wantSv = true, wantIx = e;
          ++stores;
        }
      } else if (p.store) {
        ++drops;
      }
    }

    // ---- dcu_bctl: a read and a free of entries in use ------------------------
    d.re_cc04h = 0;
    d.fe_cc04h = 0;
    d.ra_cc04h = noise ? below(16) : 0;
    d.fi_cc04h = noise ? below(16) : 0;
    std::vector<unsigned> live;
    for (unsigned e = 0; e < kNE; ++e)
      if (used[e] && since[e] < c) live.push_back(e);
    if (!live.empty() && scenario != "idle" && below(2)) {
      const unsigned e = live[below(unsigned(live.size()))];
      d.re_cc04h = 1, d.ra_cc04h = e;
      readNext = true, readNextE = e;
      ++reads;
    }
    unsigned usedN = 0;
    for (bool u : used) usedN += u;
    // Frees keep the entries churning; when the bank is full they come sooner.
    if (d.re_cc04h && ctl != "freeread") live.erase(std::find(live.begin(), live.end(), unsigned(d.ra_cc04h)));   // never the entry read now
    if (!live.empty() && scenario != "idle" && below(usedN + inflight >= kNE - 1 ? 2 : 4) == 0) {
      const unsigned e = live[below(unsigned(live.size()))];
      d.fe_cc04h = 1, d.fi_cc04h = e;
      used[e] = false;
      wantRet = true;
      ++frees;
    }

    // ---- The leads, the payload two cycles on --------------------------------
    Pay q;
    unsigned rv = 0, lsb = 0;
    for (unsigned s = 0; s < kSlots; ++s) {   // other banks' lookups
      const unsigned bk = noise ? 1 + below(7) : 1;
      if (noise && below(3) == 0) rv |= 1u << s;
      lsb |= bk << (s * kNB);
    }
    if (scenario != "idle" && below(rate) == 0) {
      // One or more slots name this bank; the lowest is the pick.
      unsigned first = kSlots;
      const unsigned k = below(5) == 0 ? 2 : 1;
      for (unsigned i = 0; i < k; ++i) {
        const unsigned s = below(kSlots);
        rv |= 1u << s;
        lsb = (lsb & ~(7u << (s * kNB))) | (kBank << (s * kNB));
        if (s < first) first = s;
      }
      for (unsigned s = 0; s < first; ++s)   // a lower slot on another bank, never this one
        if ((lsb >> (s * kNB) & 7) == kBank) lsb = (lsb & ~(7u << (s * kNB))) | (1u << (s * kNB));
      if (k > 1) ++multi;
      q.on = true, q.slot = first;
      // A store only with a credit (MA-25): entries in use and stores in flight.
      const bool roomy = usedN + inflight < kNE;
      if (!roomy) ++full;
      const unsigned kind = below(4);
      q.coh = roomy ? (kind == 0 ? 1 : kind == 1 ? 3 : kind == 2 ? 0 : 2) : (below(2) ? 0 : 2);
      q.store = q.coh != 0 && q.coh != 2;
      q.drop = below(8) == 0;
      if (q.store) ++inflight;
      q.wd.resize(kWD / 32), q.bm.resize(kWM / 32);
      for (auto &w : q.wd) w = uint32_t(r());
      for (auto &w : q.bm) w = uint32_t(r());
    }
    d.rv_cc01h = rv;
    d.lsb_cc01h = lsb;
    pipe.push_back(q);
    b.edge();
  }
  if (rnd && ctl.empty() && (!stores || !drops || !reads || !frees || !multi || !full)) {
    std::fprintf(stderr, "bstd: coverage: stores %u drops %u reads %u frees %u multi %u full %u\n", stores, drops,
                 reads, frees, multi, full);
    ++b.fails;
  }
  if (rnd)
    std::printf("bstd: coverage: stores=%u dropped=%u reads=%u frees=%u multi_slot=%u bank_full=%u\n", stores, drops,
                reads, frees, multi, full);
  const std::string tag = ctl.empty() ? ":" : " control " + ctl + ":";
  std::printf("bstd%s %s: %llu cycles, %u values checked, %u mismatches: %s\n", tag.c_str(),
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
      if (ctl != "highest" && ctl != "dropwrite" && ctl != "freeread") {
        std::fprintf(stderr, "bstd: unknown control %s\n", ctl.c_str());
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
        std::fprintf(stderr, "bstd: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, ctl, seed);
}
