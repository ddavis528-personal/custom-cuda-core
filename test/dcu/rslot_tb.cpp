//===-- rslot_tb.cpp - dcu_rslot bench: one ccv_dcu_miu_rsp slot's route --===//
//
// Drives one response slot as dcu_rarb, dcu_bdat and dcu_fill do: the lead
// (sl) at D3, a superset of the next cycle's valid; at D4 the valid, its
// source (one of the 8 banks or the 4 fill buffers, one hot) and req_id,
// beside the banks' flops behind the macro, the fill buffers' lines,
// check bits and miss bits, and the banks' dcu_bstm encode flops (a CE's
// second answer, MA rev 498 (3)(v)). Checks, a cycle after every valid, the payload
// MIU takes (req_id, read_data, check_bits, hit, ownership_granted,
// mlc_miss) against a value model of the DCU model's response fields
// (sim/dcu/dcu_block.cpp: a bank's answer carries the stored check bits,
// hit 1, mlc_miss 0; a fill's answer its encoded check bits, hit 0, the
// fill's mlc_miss; a dcu_bstm's answer its corrected line and fresh check
// bits, hit 1, mlc_miss 0; ownership_granted 0 until dcu_bctl carries the line's
// state, DI-151, though the model sets it on an AtomRead, MA rev 458); a
// store's ack (DI-189 (6): dcu_rarb's sak, no source) hit 1, mlc_miss 0, no
// data (read_data and check_bits zero; the model's ack, rspFor, has none).
// In random mode every data wire changes every cycle, the lead is set on
// cycles with no valid after it, and valids come back to back.
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py): idle is reset and no answer; medium an answer on
// about a third of the cycles; high one nearly every cycle; a bank's flop
// changes only with its read, a fill buffer's only with a fill.
// --control nolead builds on CCV_CTL_RSLOT_NO_LEAD (the payload gated on
// last cycle's valid), --control bstmraw on CCV_CTL_RSLOT_BSTM_RAW (a
// dcu_bstm source routed from its bank's flop behind the macro): both must
// fail.
//===----------------------------------------------------------------------===//
#include "Vdcu_rslot.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include <array>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <memory>
#include <random>
#include <string>
#include <vector>

namespace {

constexpr unsigned kBanks = 8, kNfb = 4, kNw = 8, kKw = 128, kR = 9, kCwd = kKw + kR;
constexpr unsigned kLb = kNw * kKw, kCw = kNw * kR, kNsrc = kBanks + kNfb + kBanks;

using Bits = std::vector<bool>;

int g_argc;
char **g_argv;

template <typename W>
void putBits(W &w, unsigned at, const Bits &v) {
  for (unsigned i = 0; i < v.size(); ++i) {
    const unsigned k = at + i;
    if (v[i]) w[k / 32] |= 1u << (k % 32);
    else w[k / 32] &= ~(1u << (k % 32));
  }
}
template <typename W>
Bits getBits(const W &w, unsigned at, unsigned n) {
  Bits v(n);
  for (unsigned i = 0; i < n; ++i) v[i] = w[(at + i) / 32] >> ((at + i) % 32) & 1;
  return v;
}

struct Pay {
  unsigned rid = 0;
  Bits data = Bits(kLb), chk = Bits(kCw);
  bool hit = false, miss = false;
};

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vdcu_rslot> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;

  explicit Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vdcu_rslot>(ctx.get());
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
  void reset() {
    dut->rst_n = 0;
    dut->sl_cc05h = 0;
    dut->sv_cc06h = 0;
    dut->ssel_cc06h = 0;
    dut->sak_cc06h = 0;
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();   // the flopped reset releases a cycle on (RST-1)
  }
  void fail(const std::string &what) {
    if (++fails <= 20)
      std::fprintf(stderr, "rslot: cycle %llu: %s\n", (unsigned long long)cyc, what.c_str());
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
  auto rbits = [&](unsigned n) {
    Bits v(n);
    for (unsigned i = 0; i < n; ++i) v[i] = r() & 1;
    return v;
  };
  b.reset();
  const bool rnd = scenario.empty();
  const unsigned n = rnd ? 40000 : scenario == "idle" ? 3000 : 4000;
  auto &d = *b.dut;
  // The sources' state: a bank's flop behind the macro, a buffer's line.
  std::array<Bits, kBanks> bq, mq;
  std::array<Bits, kNfb> fd, fc;
  std::array<bool, kNfb> fm{};
  for (auto &x : bq) x = Bits(kNw * kCwd);
  for (auto &x : mq) x = Bits(kNw * kCwd);
  for (auto &x : fd) x = Bits(kLb);
  for (auto &x : fc) x = Bits(kCw);
  bool vnext = false;   // the valid decided for next cycle (its lead now)
  bool want = false;    // a payload due this cycle
  Pay exp;
  unsigned cov_b2b = 0, cov_extra = 0, cov_bank = 0, cov_fill = 0, cov_bstm = 0, cov_ack = 0;
  bool vprev = false;

  for (unsigned c = 0; c < n; ++c) {
    // ---- The payload of last cycle's valid --------------------------------
    if (want) {
      b.expect(d.req_id_cc07h == exp.rid, "req_id " + std::to_string(d.req_id_cc07h) + " want " +
                                              std::to_string(exp.rid));
      b.expect(getBits(d.read_data_cc07h, 0, kLb) == exp.data, "read_data");
      b.expect(getBits(d.check_bits_cc07h, 0, kCw) == exp.chk, "check_bits");
      b.expect(bool(d.hit_cc07h) == exp.hit, "hit");
      b.expect(bool(d.mlc_miss_cc07h) == exp.miss, "mlc_miss");
      b.expect(!d.ownership_granted_cc07h, "ownership_granted");
    }
    if (!ctl.empty() && b.fails) break;   // a control has diverged

    // ---- D4: this cycle's valid (decided last cycle) -----------------------
    const bool v = vnext;
    unsigned src = 0;
    if (v) {
      src = below(kNsrc + 1);   // kNsrc: a store's ack, no source
      if (src == kNsrc) {
        ++cov_ack;
      } else if (src < kBanks) {
        ++cov_bank;
        bq[src] = rbits(kNw * kCwd);   // its read lands behind the macro
      } else if (src < kBanks + kNfb) {
        ++cov_fill;
      } else {
        ++cov_bstm;
        mq[src - kBanks - kNfb] = rbits(kNw * kCwd);   // its re-read's encode
      }
    }
    if (rnd) {   // noise: every source's wires change
      for (unsigned k = 0; k < kBanks; ++k) {
        if (!(v && k == src)) bq[k] = rbits(kNw * kCwd);
        if (!(v && k + kBanks + kNfb == src)) mq[k] = rbits(kNw * kCwd);
      }
      for (unsigned f = 0; f < kNfb; ++f) {
        fd[f] = rbits(kLb);
        fc[f] = rbits(kCw);
        fm[f] = r() & 1;
      }
    } else if (scenario != "idle" && below(64) == 0) {   // now and then a fill lands
      const unsigned f = below(kNfb);
      fd[f] = rbits(kLb);
      fc[f] = rbits(kCw);
      fm[f] = r() & 1;
    }
    const unsigned rid = v ? below(256) : (rnd ? below(256) : 0);
    d.sv_cc06h = v;
    d.ssel_cc06h = v && src != kNsrc ? (1u << src) : 0;
    d.sak_cc06h = v && src == kNsrc;
    d.srid_cc06h = rid;
    for (unsigned k = 0; k < kBanks; ++k) {
      putBits(d.bq_cc06h, k * kNw * kCwd, bq[k]);
      putBits(d.mq_cc06h, k * kNw * kCwd, mq[k]);
    }
    unsigned fmw = 0;
    for (unsigned f = 0; f < kNfb; ++f) {
      putBits(d.fdata_cc06h, f * kLb, fd[f]);
      putBits(d.fchk_cc06h, f * kCw, fc[f]);
      fmw |= unsigned(fm[f]) << f;
    }
    d.fmiss_cc06h = fmw;
    // The model: the answer's fields.
    want = v;
    if (v) {
      exp.rid = rid;
      if (src == kNsrc) {
        exp.data = Bits(kLb);
        exp.chk = Bits(kCw);
        exp.hit = true;
        exp.miss = false;
      } else if (src < kBanks || src >= kBanks + kNfb) {
        const Bits &q = src < kBanks ? bq[src] : mq[src - kBanks - kNfb];
        for (unsigned w = 0; w < kNw; ++w) {
          for (unsigned i = 0; i < kKw; ++i) exp.data[w * kKw + i] = q[w * kCwd + i];
          for (unsigned i = 0; i < kR; ++i) exp.chk[w * kR + i] = q[w * kCwd + kKw + i];
        }
        exp.hit = true;
        exp.miss = false;
      } else {
        exp.data = fd[src - kBanks];
        exp.chk = fc[src - kBanks];
        exp.hit = false;
        exp.miss = fm[src - kBanks];
      }
    }
    cov_b2b += v && vprev;
    vprev = v;

    // ---- D3: next cycle's valid and this cycle's lead ----------------------
    vnext = scenario == "idle"     ? false
            : scenario == "medium" ? (c % 3 == 0 && below(10) < 9)
            : scenario == "high"   ? below(10) < 9
                                   : ((c / 64) % 2 ? below(10) < 8 : below(4) == 0);
    // The lead: every valid's, and in random mode now and then one with no
    // valid after it (a late answer that took another slot, or none).
    const bool extra = !vnext && (rnd ? below(4) == 0 : below(16) == 0) && scenario != "idle";
    cov_extra += extra;
    d.sl_cc05h = vnext || extra;
    b.edge();
  }
  if (rnd && ctl.empty() && (!cov_b2b || !cov_extra || !cov_bank || !cov_fill || !cov_bstm || !cov_ack)) {
    std::fprintf(stderr, "rslot: coverage: back to back %u, lead alone %u, bank %u, fill %u, bstm %u, ack %u\n",
                 cov_b2b, cov_extra, cov_bank, cov_fill, cov_bstm, cov_ack);
    ++b.fails;
  }
  std::printf("rslot%s %s: %llu cycles, %u values checked, %u mismatches: %s\n",
              ctl.empty() ? ":" : (" control " + ctl + ":").c_str(),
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
    if (!std::strcmp(argv[i], "--control")) ctl = argv[i + 1];
    if (!std::strcmp(argv[i], "--seed")) seed = std::strtoull(argv[i + 1], nullptr, 0);
  }
  if (!ctl.empty() && ctl != "nolead" && ctl != "bstmraw") {
    std::fprintf(stderr, "rslot: unknown control %s\n", ctl.c_str());
    return 2;
  }
  for (int i = 1; i + 2 < argc; ++i)
    if (!std::strcmp(argv[i], "--cg")) {
      scenario = argv[i + 1];
      vcd = argv[i + 2];
      if (scenario != "idle" && scenario != "medium" && scenario != "high") {
        std::fprintf(stderr, "rslot: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, ctl, seed);
}
