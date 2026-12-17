// tools/check-skel.sh: rtl/common/ccv_common_csr_hdr.sv (TI-801 (d), AR
// 521 (d)), Verilated at BLK_TYPE = 7, INST = 38 and the OWN and CG_LIVE
// the build gives (-GOWN, -GCG_LIVE, mirrored here as -DHDR_OWN,
// -DHDR_CG_LIVE), against a value model of the header, request by request:
// random reads and writes of every word, the host's next request a random
// gap after each response's credit, idle random every cycle, and the block's
// own words answered by this bench at a random latency with random data and
// err. Checked every cycle: done and credit only when a response is due, its
// data and err, own_v only for an own word and own_req with it, and the
// CG_CTRL outputs. A header word is answered three cycles after its csr_valid
// (the RTL's documented latency, not a contract), from the registers and
// idle as they stand at its decode, two cycles after csr_valid.
// The RTL's own controls (-DCCV_CTL_HDR_*: RO_WRITE, NOERR, OWN_EARLY) must
// each make it differ; check-skel.sh builds each and requires that.
// Prints one line; exits 0 when RTL and model agree and every behaviour
// above was reached.
#include "Vccv_common_csr_hdr.h"
#include "verilated.h"

#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <memory>
#include <random>

#ifndef HDR_OWN
#define HDR_OWN 1
#endif
#ifndef HDR_CG_LIVE
#define HDR_CG_LIVE 1
#endif

namespace {
#ifndef HDR_REVISION
#error "HDR_REVISION: params/csr_map.json's revision (tools/check-skel.sh passes it)"
#endif
constexpr unsigned BLK_TYPE = 7, INST = 38, REVISION = HDR_REVISION;   // ccv_csr_pkg::CSR_MAP_REVISION
constexpr uint32_t CG_RESET = 0x00100800;                   // CSR_HDR_CG_CTRL_RESET
constexpr uint32_t CG_MASK = 0x003f3f01;                    // its three fields
constexpr bool OWN = HDR_OWN, CG_LIVE = HDR_CG_LIVE;
} // namespace

int main(int argc, char **argv) {
  const unsigned long cycles = argc > 1 ? std::strtoul(argv[1], nullptr, 10) : 50000;
  auto ctx = std::make_unique<VerilatedContext>();
  ctx->commandArgs(argc, argv);
  auto m = std::make_unique<Vccv_common_csr_hdr>(ctx.get());
  std::mt19937_64 rng(20261216);
  auto pick = [&](unsigned n) { return unsigned(rng() % n); };

  uint32_t cg = CG_RESET;     // CG_CTRL as the model holds it
  uint32_t cg_out = CG_RESET; // the outputs, a cycle behind a write's decode
  // The request in flight.
  enum { kIdle, kLanding, kDecode, kHdrAns, kOwnLead, kOwnWait, kOwnTake, kOwnAns } st = kIdle;
  unsigned word = 0;
  uint32_t wdata = 0;
  bool we = false;
  uint64_t req = 0;
  uint32_t exp_data = 0;
  bool exp_err = false, exp_read = false;
  long gap = 2, own_lat = 0;
  unsigned long diffs = 0, reads = 0, writes = 0, errs = 0, owns = 0, cgw = 0, idle1 = 0;

  m->clk = 0;
  m->rst_n = 0;
  m->csr_valid = 0;
  m->own_done = 0;
  for (int i = 0; i != 4; ++i) { m->clk = 1; m->eval(); m->clk = 0; m->eval(); }
  m->rst_n = 1;
  m->clk = 1; m->eval(); m->clk = 0; m->eval();   // the flopped reset
  auto fail = [&](unsigned long t, const char *what) {
    if (++diffs <= 4)
      std::printf("cycle %lu: %s (word %u, we %d, rsp %llx, own_v %d)\n", t, what, word, we,
                  (unsigned long long)m->csr_rsp, m->own_v);
  };
  for (unsigned long t = 0; t != cycles; ++t) {
    // -- inputs ------------------------------------------------------------
    const bool idle = pick(2);
    m->idle = idle;
    m->csr_valid = 0;
    m->own_done = 0;
    // The block's answer: noise until it answers, then held until its next
    // own_v.
    static bool own_held = false;
    if (!own_held) {
      m->own_rdata = uint32_t(rng());
      m->own_err = pick(2);
    }
    m->csr_req = rng() & ((uint64_t(1) << 39) - 1);   // noise outside the landing cycle
    if (st == kIdle && --gap <= 0) {
      m->csr_valid = 1;
      const unsigned op = pick(100);
      word = op < 20 ? 0 : op < 45 ? 1 : op < 60 ? 2 : op < 65 ? 3 : 4 + pick(60);
      we = pick(2);
      wdata = uint32_t(rng());
      req = uint64_t(word) << 33 | uint64_t(wdata) << 1 | uint64_t(we);
      st = kLanding;
    } else if (st == kLanding) {
      m->csr_req = req;
      st = kDecode;
    } else if (st == kDecode) {
      // Decoded this cycle: the answer, from the registers as they stand.
      const bool own = word >= 4;
      exp_read = !we;
      exp_data = 0;
      exp_err = false;
      if (own && OWN) {
        st = kOwnLead;
      } else {
        if (word == 0) exp_data = REVISION << 16 | INST << 8 | BLK_TYPE;
        if (word == 1 && CG_LIVE) exp_data = cg;
        if (word == 2) exp_data = idle;
        exp_err = (we && (word == 0 || word == 2)) || word == 3 || own;
        if (word == 1 && we && CG_LIVE) cg = wdata & CG_MASK;
        idle1 += word == 2 && idle;
        st = kHdrAns;
      }
      (we ? writes : reads) += 1;
      errs += exp_err;
      cgw += word == 1 && we;
    } else if (st == kOwnWait && own_lat != -1) {
      if (--own_lat <= 0) {
        m->own_done = 1;
        own_held = true;
        exp_data = m->own_rdata;
        exp_err = m->own_err;
        exp_read = true;   // a forwarded write's data is the block's, checked as given
        errs += exp_err;
        st = kOwnTake;
      }
    } else if (st == kOwnTake) {
      st = kOwnAns;
    }
    m->eval();
    // -- compare -------------------------------------------------------------
    const bool done = m->csr_rsp & 1;
    const uint32_t data = uint32_t(m->csr_rsp >> 1);
    const bool err = m->csr_rsp >> 33 & 1;
    static bool ans_now = false;
    if (done != ans_now || m->csr_credit != ans_now) fail(t, "done/credit");
    if (ans_now && done && (err != exp_err || (exp_read && data != exp_data))) fail(t, "data/err");
    const bool lead_now = st == kOwnWait && own_lat == -1;
    if (bool(m->own_v) != lead_now) fail(t, "own_v");
    if (lead_now && m->own_req != req) fail(t, "own_req");
    if (m->cg_override != (cg_out & 1) || m->hyst_quiesce != (cg_out >> 8 & 0x3f) ||
        m->hyst_stall != (cg_out >> 16 & 0x3f))
      fail(t, "cg outputs");
    // -- the edge: next cycle's expectations ----------------------------------
    m->clk = 1;
    m->eval();
    m->clk = 0;
    m->eval();
    cg_out = cg;
    if (ans_now) {   // the answer was shown this cycle: the host may go again
      ans_now = false;
      st = kIdle;
      gap = 1 + pick(4);
    }
    if (st == kHdrAns || st == kOwnAns) ans_now = true;
    if (st == kOwnWait && own_lat == -1) own_lat = 1 + pick(6);
    if (st == kOwnLead) {
      own_held = false;
      st = kOwnWait;
      own_lat = -1;   // own_v shows next cycle
      ++owns;
    }
  }
  m->final();
  const bool reached = reads > 500 && writes > 500 && errs > 100 && idle1 > 50 &&
                       (!OWN || owns > 300) && (!CG_LIVE || cgw > 200);
  std::printf("%s cycles=%lu reads=%lu writes=%lu errs=%lu own=%lu cg-writes=%lu diffs=%lu\n",
              diffs ? "DIFFER" : reached ? "agree" : "UNREACHED", cycles, reads, writes, errs,
              owns, cgw, diffs);
  return diffs || !reached ? 1 : 0;
}
