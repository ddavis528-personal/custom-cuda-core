// pca_csr's bench (rtl/pca/pca_csr.sv) under Verilator, assertions on.
//
// Random stimulus in the forms pca_csr's senders keep, held to a reference
// written from the contract rather than from the RTL's stages:
//   - the done (dv in C, its direction dd in C+1, noise on dd elsewhere):
//     CNT_SAVES (dd 0) or CNT_RESTORES (dd 1) one higher from C+2;
//   - the ECC events in ccv_common_err's form (a lead el in t, each
//     instance's flag evv and its ue evu in t+1; evv zero in any other
//     cycle, evu noise): CNT_CE and CNT_UE higher by the flags' popcounts
//     from t+4;
//   - the CSR turn (u_err's done ers[0] in X, its err and rdata held from
//     X; own_req held from three cycles before X until after the answer):
//     od in X+2 and in no other cycle, with, for words 9 to 12, the
//     counter's value in X+1 and err 0, and for any other word u_err's
//     answer unchanged; a write to words 9 to 12 zeroes its counter from
//     X+3, the event that would land at X+3 lost;
//   - every counter saturates at 2^32 - 1 (each is preloaded near it now
//     and then);
//   - quiesced: qsc in t+1 is pca_eng's quiesced flop (qs), no port valid,
//     and the epoch and alert levels equal to its copies, in t, and no capture in t and
//     none still in flight: an el or dv in t or t-1, a flag in t-1 or t-2,
//     u_err's done in t, t-1 or t-2. So a capture in t holds it low in t+1.
// Each counter is read every cycle (--public-flat-rw) and compared with the
// reference.
//
// Runs:
//   --run S      S cycles of random stimulus (seeded), checked.
//   --cg S V     one scenario for check-cg (idle, medium, high), VCD to V,
//                checked as --run.
// Controls (test/pca/run-rtl.sh), each of which must fail here:
// CCV_MUT_CSR_NOSAT, CCV_MUT_CSR_PASS, CCV_MUT_CSR_NO_CLEAR,
// CCV_MUT_CSR_QSC_LATE.
#include "Vpca_csr.h"
#include "Vpca_csr___024root.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include <array>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <memory>
#include <random>
#include <string>

namespace {

constexpr unsigned kN = 16, kCW = 32, kDW = 32, kAW = 6;
constexpr unsigned kWSaves = 9;
constexpr uint32_t kMax = 0xffffffffu;

int g_argc;
char **g_argv;

struct Rates {   // per mille, each cycle
  unsigned dv, el, flag, csr, qhi, pre;
};

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vpca_csr> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t ts = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  std::mt19937 g;
  // Bins, to show the run reached what it claims.
  unsigned nsat = 0, nclr = 0, nown = 0, noth = 0, nqhi = 0, nqcap = 0, nlost = 0;

  // The reference: each counter's value in the current cycle, and the
  // increments and clears by the cycle they show in.
  std::array<uint32_t, 4> ref{};
  std::deque<std::array<unsigned, 4>> inc;   // inc[i]: lands in cyc + 1 + i
  std::deque<std::array<bool, 4>> clr;
  // History of the inputs, [0] this cycle.
  std::deque<bool> h_el, h_dv, h_er, h_fl;
  bool dv_prev = false, el_prev = false;
  // The CSR turn.
  int64_t x_next = 20, x_done = -1, oq_change = -1;
  unsigned word = 0, wdata = 0;
  bool we = false;
  uint32_t ers_rd = 0;
  bool ers_err = false;
  // The turn being answered (a new request may be held from X+2 on).
  unsigned a_word = 0;
  bool a_we = false, a_err = false;
  uint32_t a_rd = 0;
  std::array<uint32_t, 4> at_read{};   // the counters in X+1
  bool qe_prev = false, busy_prev = false;
  bool kv_prev = false;          // the port's kill_valid last cycle (pca_csr's kvc)
  unsigned ke_prev = 0;          // and kill_epoch (kec)
  bool fv_prev = false;          // and fet_pca_mig_valid (fvc)

  explicit Bench(unsigned seed, const char *vcd_path) : g(seed) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vpca_csr>(ctx.get());
    if (vcd_path) {
      vcd = std::make_unique<VerilatedVcdC>();
      dut->trace(vcd.get(), 99);
      vcd->open(vcd_path);
    }
    for (int i = 0; i < 8; ++i) {
      inc.push_back({});
      clr.push_back({});
    }
    for (int i = 0; i < 4; ++i) {
      h_el.push_front(false);
      h_dv.push_front(false);
      h_er.push_front(false);
      h_fl.push_front(false);
    }
  }
  ~Bench() {
    if (vcd) vcd->close();
    dut->final();
  }
  void eval() {
    dut->eval();
    if (vcd) vcd->dump(ts);
    ts += 5;
    ctx->timeInc(5);
  }
  void chk(const char *what, uint64_t got, uint64_t want) {
    ++checked;
    if (got != want && ++fails <= 20)
      std::fprintf(stderr, "pca_csr: cycle %llu: %s %llx, want %llx\n", (unsigned long long)cyc, what,
                   (unsigned long long)got, (unsigned long long)want);
  }
  bool pm(unsigned r) { return g() % 1000 < r; }

  uint32_t rtlCnt(unsigned k) { return dut->rootp->pca_csr__DOT__cnt_cp06h[k]; }
  void setCnt(unsigned k, uint32_t v) { dut->rootp->pca_csr__DOT__cnt_cp06h[k] = v; }

  // One cycle: drive the inputs for this cycle, check this cycle's outputs
  // (registered: they show the flops' state), clock, then age the reference.
  void step(const Rates &rt, bool active) {
    // ---- inputs --------------------------------------------------------
    const bool dv = active && pm(rt.dv);
    // dd: the direction in the cycle after dv; noise elsewhere.
    const bool dd = g() & 1u;
    const bool el = active && pm(rt.el);
    // A lead in t-1: this cycle carries its flags.
    unsigned evv = 0;
    if (el_prev)
      for (unsigned i = 0; i < kN; ++i)
        if (pm(rt.flag)) evv |= 1u << i;
    const unsigned evu = g() & 0xffffu;
    unsigned elv = 0;
    if (el) elv = (g() & 0xffffu) | 1u;
    dut->dv_cp03h = dv;
    dut->dd_cp03h = dd;
    dut->el_cp03h = elv;
    dut->evv_cp03h = evv;
    dut->evu_cp03h = evu;

    // The CSR turn: a new request three cycles before its done.
    bool ers0 = false;
    if (active && rt.csr && int64_t(cyc) == x_next - 3) {
      // Mostly the own words and the ones next to them.
      const unsigned r = g() % 16;
      word = r < 10 ? kWSaves + g() % 4 : (r < 13 ? 4 + g() % 5 : 13 + g() % (64 - 13));
      we = g() % 3 == 0;
      wdata = g();
      dut->oq_cp03h = (uint64_t(word) << (kDW + 1)) | (uint64_t(wdata) << 1) | (we ? 1u : 0u);
    }
    if (active && rt.csr && int64_t(cyc) == x_next) {
      ers0 = true;
      x_done = int64_t(cyc);
      // u_err's answer: words 4 to 8 its own, with no err; any other an err.
      ers_err = !(word >= 4 && word <= 8);
      ers_rd = ers_err ? 0 : uint32_t(g());
      a_word = word;
      a_we = we;
      a_err = ers_err;
      a_rd = ers_rd;
      x_next = cyc + 5 + g() % (rt.csr ? 1000 / rt.csr : 1000);
    }
    dut->ers_cp03h = (uint64_t(ers_err) << (kDW + 1)) | (uint64_t(ers_rd) << 1) | (ers0 ? 1u : 0u);

    // Quiesced inputs: pca_eng's terms, idle with probability qhi.
    const bool qhi = pm(rt.qhi);
    const unsigned kmo = g() & 3u;
    const bool aso = g() & 1u;
    dut->qs_cp03h = qhi || (g() & 1u);
    dut->kmo_cp02h = kmo;
    dut->aso_cp02h = aso;
    const bool pv = !qhi && g() % 3 == 0;
    dut->rv_cp00h = pv && (g() & 1u);
    dut->cv_cp00h = pv && (g() & 1u);
    dut->cw_cp00h = pv && (g() & 1u);
    dut->kv_cp00h = pv && (g() & 1u);
    const bool fv_now = pv && (g() & 1u);              // fet_pca_mig_valid on the port
    dut->fvc_cp01h = fv_prev;                          // pca_eng's entry flop of it
    const unsigned ke_now = qhi ? kmo : (g() & 3u);   // kill_epoch on the port
    dut->kec_cp01h = ke_prev;                          // pca_eng's entry flop of it
    dut->cea_cp01h = qhi ? aso : (g() & 1u);
    // The kill's terms through pca_csr's entry flops: last cycle's port.
    const bool qe = dut->qs_cp03h && !(dut->rv_cp00h | dut->cv_cp00h | dut->cw_cp00h | kv_prev |
                                        fv_prev) &&
                    ke_prev == kmo && dut->cea_cp01h == aso;
    kv_prev = dut->kv_cp00h;
    ke_prev = ke_now;
    fv_prev = fv_now;

    // A preload near the top, now and then, in a quiet cycle.
    if (active && pm(rt.pre)) {
      const unsigned k = g() % 4;
      const uint32_t v = kMax - g() % 3;
      setCnt(k, v);
      ref[k] = v;
    }

    // ---- this cycle's outputs (the flops' state) -------------------------
    dut->pca_core_clk = 0;
    eval();
    if (cyc > 8) {
      for (unsigned k = 0; k < 4; ++k) chk(("cnt " + std::to_string(k)).c_str(), rtlCnt(k), ref[k]);
      const bool want_done = x_done >= 0 && int64_t(cyc) == x_done + 2;
      chk("own_done", dut->od_cp05h, want_done);
      if (want_done) {
        const bool own = a_word >= kWSaves && a_word < kWSaves + 4;
        chk("own_err", dut->oer_cp05h, own ? 0 : a_err);
        chk("own_rdata", dut->ord_cp07h, own ? at_read[a_word - kWSaves] : a_rd);
        ++(own ? nown : noth);
      }
      // Quiesced: pca_eng's term and nothing landing or in flight, a cycle ago.
      chk("quiesced", dut->qsc_cp06h, qe_prev && !busy_prev);
      if (dut->qsc_cp06h) ++nqhi;
      if (qe_prev && (h_el[0] || h_dv[0] || h_er[0]) &&
          !(h_el[1] || h_dv[1] || h_dv[2] || h_er[1] || h_er[2] || h_fl[1] || h_fl[2]))
        ++nqcap;   // low only for a capture in the cycle before
    }
    // The counters in X+1: what the read returns.
    if (x_done >= 0 && int64_t(cyc) == x_done + 1) at_read = ref;

    // ---- the reference's next state --------------------------------------
    // A done in t-1 (its direction now) lands in t+2 (dsq, then the counter).
    if (dv_prev) inc[1][dd ? 1 : 0] += 1;
    // Flags now (a lead in t-1) land in t+3.
    for (unsigned i = 0; i < kN; ++i)
      if (evv >> i & 1u) inc[2][(evu >> i & 1u) ? 3 : 2] += 1;
    // u_err's done in t-1: a write's clear lands in t+2.
    if (x_done >= 0 && int64_t(cyc) == x_done + 1 && a_we && a_word >= kWSaves && a_word < kWSaves + 4) {
      clr[1][a_word - kWSaves] = true;
      ++nclr;
    }
    // History for quiesced.
    h_el.push_front(el);
    h_dv.push_front(dv);
    h_er.push_front(ers0);
    h_fl.push_front(evv != 0);
    h_el.pop_back();
    h_dv.pop_back();
    h_er.pop_back();
    h_fl.pop_back();
    // busy(t): a capture now or one still in flight.
    busy_prev = h_el[0] || h_el[1] || h_dv[0] || h_dv[1] || h_dv[2] || h_er[0] || h_er[1] || h_er[2] || h_fl[1] || h_fl[2];
    qe_prev = qe;
    dv_prev = dv;
    el_prev = el;

    dut->pca_core_clk = 1;
    eval();
    ++cyc;
    // Age: what lands in the new cycle.
    const auto in = inc.front();
    const auto cl = clr.front();
    inc.pop_front();
    clr.pop_front();
    inc.push_back({});
    clr.push_back({});
    for (unsigned k = 0; k < 4; ++k) {
      if (cl[k]) {
        if (in[k]) ++nlost;
        ref[k] = 0;
      } else if (in[k]) {
        const uint64_t s = uint64_t(ref[k]) + in[k];
        if (s > kMax) ++nsat;
        ref[k] = s > kMax ? kMax : uint32_t(s);
      }
    }
  }

  int run(uint64_t n, const Rates &rt, const char *what) {
    dut->rst_n = 0;
    for (int i = 0; i < 4; ++i) step(rt, false);
    dut->rst_n = 1;
    for (int i = 0; i < 4; ++i) step(rt, false);
    for (uint64_t i = 0; i < n; ++i) step(rt, true);
    for (int i = 0; i < 16; ++i) step(rt, false);
    std::printf("pca_csr: %s, %llu cycles, %u checks, %u failures; own %u, other %u, clears %u (lost %u), "
                "saturated %u, quiesced %u (low for a capture alone %u)\n",
                what, (unsigned long long)cyc, checked, fails, nown, noth, nclr, nlost, nsat, nqhi, nqcap);
    return fails ? 1 : 0;
  }
};

}  // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  g_argv = argv;
  if (argc == 3 && !std::strcmp(argv[1], "--run")) {
    int rc = 0;
    // Three mixes: sparse with long quiet stretches, dense, and dense with
    // frequent preloads.
    const Rates mix[] = {{30, 20, 300, 20, 700, 2}, {300, 200, 300, 120, 500, 5}, {400, 300, 600, 150, 600, 30}};
    const uint64_t n = std::strtoull(argv[2], nullptr, 0);
    for (unsigned i = 0; i < 3; ++i) {
      Bench b(0x5c5u + i, nullptr);
      rc |= b.run(n, mix[i], ("mix " + std::to_string(i)).c_str());
    }
    return rc;
  }
  if (argc == 4 && !std::strcmp(argv[1], "--cg")) {
    Rates rt{};
    const std::string s = argv[2];
    if (s == "idle") rt = {0, 0, 0, 0, 1000, 0};
    else if (s == "medium") rt = {80, 60, 200, 30, 800, 0};
    else if (s == "high") rt = {250, 180, 300, 90, 600, 0};
    else {
      std::fprintf(stderr, "pca_csr: no scenario %s\n", argv[2]);
      return 2;
    }
    Bench b(0xc5u, argv[3]);
    return b.run(4000, rt, ("cg " + s).c_str());
  }
  std::fprintf(stderr, "usage: tb --run CYCLES | --cg idle|medium|high VCD\n");
  return 2;
}
