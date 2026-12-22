//===-- rau_tb.cpp - ccv_rau, gated against overridden, cycle by cycle -----===//
//
// The RAU parent's bench (WA rev 244, re:WI-111; the RAU tab rev 198). Two
// instances of sim/rau/rtl-wip/ccv_rau.sv take the same inputs every cycle: A runs
// gated, CG_CTRL hysteresis 1 (hyst_quiesce 1), B with CG_CTRL.cg_override
// 1, both set by a CSR write after every reset. Every output of A is held to
// B's in every cycle; clk_gated is A's alone. The environment plays every
// neighbour from A's outputs:
// - CRU: one full cfg after every reset, then grids beat by beat (unique
//   tags, an entry free by its own count from grid_evt), cfg rewrites, host
//   kills of a live tag, now and then a machine check (cfg's all-ones tag);
// - OOE: status for the warps it holds (launch / restore-activate to free),
//   exits, a rare fault; drained after each demote (refused after an exit);
//   SYU's and MIU's ready after each demote; PCA's mig_done after each
//   rcu_mig + pca_mig pair, in its direction;
// - SPM: zero_done for each spm_zero, in order; MIU: the drain level, every
//   slot drained, valid every cycle (a level: not one of the gate's wakes);
// - the eight killers: ack levels dropped at kill_valid and raised with the
//   epoch a random time on;
// - credits for RAU's 10 outbound channels, at random delays, long ones too;
// - CSR accesses of RAU's own words and the header's BLK_ID and STATUS.
// Every credited inbound message has its _wake exactly CCV_WAKE_LAT (4)
// cycles ahead of its valid (the Q-33 minimum), and spurious wakes come now
// and then. A message about a context is cancelled once a kill's mask names
// it (rau_ctx's input contracts, rau_ctx_in_chk).
//
// Checks: (1) every output A == B, every cycle but those with rst_n low
// (permanent, WA re:WI-113 (3)); wake_post_reset, its own check: the 10
// outbound wakes A == B over the 8 cycles from rst_n's rise, and all 1 in
// the first (held through reset, WI-107; control c1, CCV_MUT_WAKE_RST0); (2) nothing lands on a
// dropped edge of A: an inbound valid or its payload a cycle on, an outbound
// credit, a wake id, own_v (u_hdr's handover, read hierarchically), or a
// kill ack's change, in a cycle A's clk_gated is 1; (3) the lag from a lead
// capture to the first taker level as rau_kill sees it (qi, qa, qc, qk),
// FAIL past 1, which qsc's hold covers (WA re:WI-114: no stretch); (4) every CSR request answered within 64
// cycles; (5) the directed counter case: CSR words 0x40..0x7C equal the
// owning child's counter (rau_ctx's ocnt by CIDX, rau_admit's ocnt 1-6).
// Bins: the closed-gate fraction and run lengths, reopens per wake path
// (8 channels, csr_valid, reset), credits landing while closed.
//
// Directed cases (each a segment from reset), one per quiesced term:
//   csr_asleep  an own-word CSR read with the gate closed and nothing else
//   csr_awake   an own-word CSR read inside a spurious wake's hold
//   csr_late    own_v late in a spurious wake's hold (--csr-lead)
//   c_wait      a WAIT warp's timed demote, no inbound message
//   zero_cr     the reset zero's done early, its credit 80 cycles late (NO_CR, NO_A)
//   gev_cr      an error grid's grid_evt credit 80 cycles late    (NO_CR, NO_I)
//   ctx_cr      a one-warp CTA, its free's credit 80 cycles late  (NO_CR, NO_C)
//   le_late     a grid accepted at launch_enable 0, enabled later (NO_I)
//   mc_slow     a machine check while idle, acks 60 cycles on     (NO_K, NO_LEAD)
//   rst_msg     a grid whose first beat lands k cycles after reset
//   c_live      a WAIT warp live with all else idle, then twake and mwake;
//               again once a machine check has left RAU dead          (NO_C)
// WA re:WI-113 (6)'s cases for the terms no case caught (R3); WA re:WI-114
// removed own, the stretch and the reset term, and the cases stay as stimulus:
//   own_b2b     own-word accesses back to back at a closed gate, behind a
//               spurious wake 4..12 cycles ahead of own_v   (own, removed)
//   lead_gap    leads from a closed gate: cfg pairs 1..8 apart, grids with
//               beats 0..6 apart, a cfg 1..8 after a grid           (NO_HOLD)
//   rst_csr     STATUS, an own word and CG_CTRL 1..6 cycles after reset (reset term, removed)
//   counters    the counter words against the children's counters
//
// Usage: tb [--seed N] [--segs N] [--only <case>] [--skip <case>]... [--ungated] [--csr-wake]
//        tb --cg <idle|medium|high> <vcd> [--seed N]
//   --cg        one clock-gating scenario (tools/check-cg.py, unit ccv_rau;
//               test/rau/cg-build.sh rau_cg, built with --trace): A's ports
//               and flops dumped to <vcd> (scope A.ccv_rau), A gated at
//               CG_CTRL hysteresis 1 and B overridden as ever, every check
//               kept; no directed case. One segment from reset: idle no work
//               after the CG_CTRL write; high grids back to back as entries
//               free, a cfg (a host kill in three) about one cycle in 20 and
//               a CSR access whenever the last is answered, about one cycle
//               in 5; medium the same at a third of high's rates
//   --ungated   A overridden too: the environment's legality alone
//   --csr-wake  every own-word CSR access inside a spurious wake's hold, a
//               workaround for own_v reaching rau_kill on the gated clock
//               (csr_asleep fails without it); off by default
//   --known     accepted and ignored: the outputs while rst_n is low are never
//               compared (finding 3: a gated RAU reaches its reset values a
//               cycle late); permanent, WA re:WI-113 (3)
// Prints "rau_tb: ... N checks ...: PASS" or ": FAIL".
//===----------------------------------------------------------------------===//
#include "Vccv_rau.h"
#include "Vccv_rau___024root.h"
#include "ccv_csr.h"
#include "verilated.h"
#if VM_TRACE
#include "verilated_vcd_c.h"
#endif

#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <functional>
#include <map>
#include <memory>
#include <random>
#include <set>
#include <string>
#include <vector>

#ifdef RAU_TB_DIFF   // a debug aid: a generated A-against-B diff of every internal variable
#include RAU_TB_DIFF
#endif

static double g_cyc = 0;   // an assertion's message carries the cycle
double sc_time_stamp() { return g_cyc; }

namespace {

constexpr unsigned kNW = 32, kLat = 4, kDepth = 4, kLagMax = 1, kLagWin = 12;
constexpr uint32_t kCgA = 0x00100100u;   // hyst_stall 16, hyst_quiesce 1, override 0
constexpr uint32_t kCgB = 0x00100801u;   // the reset thresholds, override 1

// inbound credited channels, in u_cg's wake order (wake_ca00h[i])
enum In8 : unsigned { ST, DR, MD, MR, SR, CF, GR, ZD, kNIn };
const char *kInName[kNIn] = {"ooe_rau_status", "ooe_rau_drained", "pca_rau_mig_done", "miu_rau_ready",
                             "syu_rau_ready", "cru_rau_cfg", "cru_rau_grid", "spm_rau_zero_done"};
// outbound channels
enum Out10 : unsigned { FL, AO, DM, RM, FM, PM, MC, SY, GE, SZ, kNOut };
const char *kOutName[kNOut] = {"rau_fet_launch", "rau_ooe_alloc", "rau_ooe_demote", "rau_rcu_mig", "rau_fet_mig",
                               "rau_pca_mig", "rau_miu_cta", "rau_syu_alloc", "rau_cru_grid_evt", "rau_spm_zero"};

uint64_t bits(uint64_t v, unsigned lsb, unsigned w) { return (v >> lsb) & ((w == 64) ? ~0ull : ((1ull << w) - 1)); }
template <std::size_t N> void putw(VlWide<N> &d, unsigned lsb, unsigned w, uint64_t v) {
  for (unsigned i = 0; i < w; ++i) {
    const unsigned b = lsb + i;
    d[b / 32] = (d[b / 32] & ~(1u << (b % 32))) | (uint32_t((v >> i) & 1u) << (b % 32));
  }
}

const ccv_csr::Word *findWord(const char *n) {
  for (const auto &w : ccv_csr::kWindow_rau)
    if (!std::strcmp(w.name, n)) return &w;
  return nullptr;
}
uint64_t csrReq(unsigned off, uint32_t d, bool we) {
  return (uint64_t((off >> 2) & 63u) << 33) | (uint64_t(d) << 1) | uint64_t(we);
}

// One cycle's inputs, both instances alike (but CG_CTRL's write data).
struct In {
  bool rst_n = false;
  uint8_t acks = 0;
  uint16_t aeps = 0;
  bool twv = false, mwv = false;
  uint8_t twid = 0, mwid = 0;
  bool csrv = false;
  uint64_t csrq = 0, csrq_b = 0;   // csrq_b: B's request (differs only for CG_CTRL)
  bool v[kNIn] = {}, wk[kNIn] = {};
  uint64_t pay[kNIn][2] = {};      // payload bits, up to 128
  bool dlv = true;
  uint8_t dl = 0xff;
  bool cr[kNOut] = {};
};

struct Dut {
  std::unique_ptr<Vccv_rau> m;
  Vccv_rau___024root *r = nullptr;
  explicit Dut(VerilatedContext *c, const char *n) : m(new Vccv_rau(c, n)) { r = m->rootp; }
  void apply(const In &i, bool b) {
    Vccv_rau &d = *m;
    d.rst_n = i.rst_n;
    d.kill_acks = i.acks;
    d.kill_ack_epochs = i.aeps;
    d.cru_twake_valid = i.twv; d.cru_twake_id = i.twid;
    d.dcu_mwake_valid = i.mwv; d.dcu_mwake_id = i.mwid;
    d.csr_valid = i.csrv;
    d.csr_req = b ? i.csrq_b : i.csrq;
    d.ooe_rau_status_valid = i.v[ST]; d.ooe_rau_status_wake = i.wk[ST];
    d.ooe_rau_status_payload = uint32_t(i.pay[ST][0]);
    d.ooe_rau_drained_valid = i.v[DR]; d.ooe_rau_drained_wake = i.wk[DR];
    d.ooe_rau_drained_payload[0] = uint32_t(i.pay[DR][0]);
    d.ooe_rau_drained_payload[1] = uint32_t(i.pay[DR][0] >> 32);
    d.ooe_rau_drained_payload[2] = uint32_t(i.pay[DR][1]);
    d.pca_rau_mig_done_valid = i.v[MD]; d.pca_rau_mig_done_wake = i.wk[MD];
    d.pca_rau_mig_done_payload = uint8_t(i.pay[MD][0]);
    d.miu_rau_ready_valid = i.v[MR]; d.miu_rau_ready_wake = i.wk[MR];
    d.miu_rau_ready_payload = uint8_t(i.pay[MR][0]);
    d.syu_rau_ready_valid = i.v[SR]; d.syu_rau_ready_wake = i.wk[SR];
    d.syu_rau_ready_payload = uint8_t(i.pay[SR][0]);
    d.cru_rau_cfg_valid = i.v[CF]; d.cru_rau_cfg_wake = i.wk[CF];
    d.cru_rau_cfg_payload = i.pay[CF][0];
    d.cru_rau_grid_valid = i.v[GR]; d.cru_rau_grid_wake = i.wk[GR];
    d.cru_rau_grid_payload[0] = uint32_t(i.pay[GR][0]);
    d.cru_rau_grid_payload[1] = uint32_t(i.pay[GR][0] >> 32);
    d.cru_rau_grid_payload[2] = uint32_t(i.pay[GR][1]);
    d.spm_rau_zero_done_valid = i.v[ZD]; d.spm_rau_zero_done_wake = i.wk[ZD];
    d.spm_rau_zero_done_payload = uint32_t(i.pay[ZD][0]);
    d.miu_rau_drain_valid = i.dlv; d.miu_rau_drain_wake = 0;
    d.miu_rau_drain_payload = i.dl;
    d.rau_fet_launch_credit = i.cr[FL]; d.rau_ooe_alloc_credit = i.cr[AO];
    d.rau_ooe_demote_credit = i.cr[DM]; d.rau_rcu_mig_credit = i.cr[RM];
    d.rau_fet_mig_credit = i.cr[FM]; d.rau_pca_mig_credit = i.cr[PM];
    d.rau_miu_cta_credit = i.cr[MC]; d.rau_syu_alloc_credit = i.cr[SY];
    d.rau_cru_grid_evt_credit = i.cr[GE]; d.rau_spm_zero_credit = i.cr[SZ];
    d.rau_fet_launch_stall = 0; d.rau_ooe_alloc_stall = 0; d.rau_ooe_demote_stall = 0;
    d.rau_rcu_mig_stall = 0; d.rau_fet_mig_stall = 0; d.rau_pca_mig_stall = 0;
    d.rau_miu_cta_stall = 0; d.rau_syu_alloc_stall = 0; d.rau_cru_grid_evt_stall = 0;
    d.rau_spm_zero_stall = 0;
  }
  bool outV(unsigned o) const {
    const Vccv_rau &d = *m;
    switch (o) {
      case FL: return d.rau_fet_launch_valid;   case AO: return d.rau_ooe_alloc_valid;
      case DM: return d.rau_ooe_demote_valid;   case RM: return d.rau_rcu_mig_valid;
      case FM: return d.rau_fet_mig_valid;      case PM: return d.rau_pca_mig_valid;
      case MC: return d.rau_miu_cta_valid;      case SY: return d.rau_syu_alloc_valid;
      case GE: return d.rau_cru_grid_evt_valid; default: return d.rau_spm_zero_valid;
    }
  }
  bool inCr(unsigned c) const {
    const Vccv_rau &d = *m;
    switch (c) {
      case ST: return d.ooe_rau_status_credit;  case DR: return d.ooe_rau_drained_credit;
      case MD: return d.pca_rau_mig_done_credit; case MR: return d.miu_rau_ready_credit;
      case SR: return d.syu_rau_ready_credit;   case CF: return d.cru_rau_cfg_credit;
      case GR: return d.cru_rau_grid_credit;    default: return d.spm_rau_zero_done_credit;
    }
  }
  // taker levels as rau_kill sees them
  bool takers() const {
    return r->ccv_rau__DOT__u_kill__DOT__qi_ca01h | r->ccv_rau__DOT__u_kill__DOT__qa_ca01h |
           r->ccv_rau__DOT__u_kill__DOT__qc_ca01h | r->ccv_rau__DOT__u_kill__DOT__qk_ca02h;
  }
  uint32_t ctxCnt(unsigned k) const { return r->ccv_rau__DOT__u_ctx__DOT__ocnt_ca02h[k]; }
  uint32_t admCnt(unsigned k) const { return r->ccv_rau__DOT__u_admit__DOT__ocnt_ca02h[k]; }
};

// Every output but clk_gated, compared A against B.
#define RAU_OUTS(X)                                                                          \
  X(kill_valid) X(kill_warp_mask) X(kill_epoch) X(rau_dcu_clr) X(csr_rsp) X(csr_credit)      \
  X(rau_fet_launch_valid) X(rau_fet_launch_payload) X(rau_fet_launch_wake)                   \
  X(rau_ooe_alloc_valid) X(rau_ooe_alloc_payload) X(rau_ooe_alloc_wake)                      \
  X(rau_ooe_demote_valid) X(rau_ooe_demote_payload) X(rau_ooe_demote_wake)                   \
  X(rau_rcu_mig_valid) X(rau_rcu_mig_payload) X(rau_rcu_mig_wake)                            \
  X(rau_fet_mig_valid) X(rau_fet_mig_payload) X(rau_fet_mig_wake)                            \
  X(rau_pca_mig_valid) X(rau_pca_mig_payload) X(rau_pca_mig_wake)                            \
  X(rau_miu_cta_valid) X(rau_miu_cta_payload) X(rau_miu_cta_wake)                            \
  X(rau_syu_alloc_valid) X(rau_syu_alloc_payload) X(rau_syu_alloc_wake)                      \
  X(rau_cru_grid_evt_valid) X(rau_cru_grid_evt_payload) X(rau_cru_grid_evt_wake)             \
  X(rau_spm_zero_valid) X(rau_spm_zero_payload) X(rau_spm_zero_wake)                         \
  X(ooe_rau_status_credit) X(ooe_rau_status_stall) X(ooe_rau_drained_credit)                 \
  X(ooe_rau_drained_stall) X(pca_rau_mig_done_credit) X(pca_rau_mig_done_stall)              \
  X(miu_rau_ready_credit) X(miu_rau_ready_stall) X(syu_rau_ready_credit)                     \
  X(syu_rau_ready_stall) X(cru_rau_cfg_credit) X(cru_rau_cfg_stall) X(cru_rau_grid_credit)   \
  X(cru_rau_grid_stall) X(spm_rau_zero_done_credit) X(spm_rau_zero_done_stall)               \
  X(miu_rau_drain_credit) X(miu_rau_drain_stall)

// The 10 outbound channels' wakes (wake_post_reset)
#define RAU_WAKES(X)                                                                          \
  X(rau_fet_launch_wake) X(rau_ooe_alloc_wake) X(rau_ooe_demote_wake) X(rau_rcu_mig_wake)     \
  X(rau_fet_mig_wake) X(rau_pca_mig_wake) X(rau_miu_cta_wake) X(rau_syu_alloc_wake)           \
  X(rau_cru_grid_evt_wake) X(rau_spm_zero_wake)
constexpr uint64_t kWakeWin = 8;   // wake_post_reset's window: rst_n's rise and 7 cycles on

template <typename T> std::string hexOf(const T &v) {
  char b[24];
  std::snprintf(b, sizeof b, "%llx", (unsigned long long)v);
  return b;
}
template <std::size_t N> std::string hexOf(const VlWide<N> &v) {
  std::string s;
  for (std::size_t i = N; i-- > 0;) {
    char b[12];
    std::snprintf(b, sizeof b, "%08x", v[i]);
    s += b;
  }
  return s;
}

struct Msg { uint64_t p0 = 0, p1 = 0; int warp = -1; };

int g_argc;
char **g_argv;
const char *g_vcd = nullptr;   // --cg: the VCD (A's trace)
VerilatedContext *mkCtx() {
  auto *c = new VerilatedContext;
  c->commandArgs(g_argc, g_argv);
  if (g_vcd) c->traceEverOn(true);
  return c;
}

struct Bench {
  std::unique_ptr<VerilatedContext> ctx{mkCtx()};
  Dut A{ctx.get(), "A"}, B{ctx.get(), "B"};
  std::mt19937_64 rng;
  uint64_t cyc = 0, checks = 0, fails = 0;
  std::string seg = "boot";
  explicit Bench(uint64_t seed) : rng(seed) {}
#if VM_TRACE
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t vt = 0;
  ~Bench() { if (vcd) vcd->close(); }
  bool openVcd(const char *path) {
    vcd = std::make_unique<VerilatedVcdC>();
    A.m->trace(vcd.get(), 99);
    vcd->open(path);
    return vcd->isOpen();
  }
  void dumpVcd() { if (vcd) vcd->dump(vt), vt += 5; }
#else
  bool openVcd(const char *) { return false; }
  void dumpVcd() {}
#endif
  // the traffic's rates (--cg raises them; the defaults are the random
  // segments' and the directed cases', the same draws as ever)
  double gridP = 0.02, cfgP = 0.002, csrP = 0.002;
  uint64_t nGrid = 0, nCfg = 0, nKreq = 0, nCsr = 0, nKill = 0;
  unsigned pick(unsigned n) { return n ? unsigned(rng() % n) : 0; }
  bool p(double x) { return std::uniform_real_distribution<double>(0, 1)(rng) < x; }

  void fail(const char *what, const std::string &detail) {
    ++fails;
    if (fails <= 25)
      std::printf("rau_tb: cycle %llu [%s]%s: %s %s\n", (unsigned long long)cyc, seg.c_str(),
                  in.rst_n ? (cyc - uint64_t(lastRst + 1) < 8 ? " (reset +few)" : "") : (" (reset cycle " + std::to_string(rstIdx) + ")").c_str(), what, detail.c_str());
  }

  // ---- the environment's state ---------------------------------------------
  In in;                                    // this cycle's inputs (held fields carry over)
  std::array<std::map<uint64_t, Msg>, kNIn> q;   // per inbound channel: valid cycle -> message
  std::array<std::set<uint64_t>, kNIn> spur;     // spurious wakes
  std::array<int, kNIn> icr{};                   // the env's credits per inbound channel
  std::array<int, kNIn> paynext;                 // -1, or the payload to drive next cycle
  std::array<Msg, kNIn> payq;
  std::array<std::set<uint64_t>, kNOut> crq;     // outbound credit cycles
  std::array<int, kNOut> crdelay_override;       // a directed case: fixed delay (-1 none)
  std::array<bool, kNOut> prevOut{};             // the valid last cycle: its payload is now
  int crdelay_ao_free = -1;                      // ctx_cr: an ooe_alloc free's credit delay
  int zd_delay = -1;                             // zero_cr: the zero_done's fixed delay
  // OOE's view of the warps
  std::array<bool, kNW> active{}, exited{}, rmig{}, pmig{}, fmig{};
  // CRU
  unsigned freeE = 8, asid = 0;
  std::set<unsigned> tags;
  std::map<uint64_t, uint64_t> gridCb;            // a grid's start_pc -> its code_bounds VPNs {hi, lo}
  std::array<uint64_t, kNW> warpCb{}, warpAt{};             // each launched warp's grid's code_bounds
  uint64_t fchk = 0;
  uint64_t gridBusyTo = 0;
  bool cfgSent = false, le = true;
  unsigned dt = 0, pt = 0;
  bool noNew = false, dead = false, faultSeen = false, allowFault = false;
  // SPM: zero_done in order
  uint64_t zdLast = 0;
  // kills
  bool killing = false;
  uint64_t kvAt = 0;
  uint32_t kmask = 0;                            // the kill's warp mask, from kvAt + 1
  uint64_t migInKill = 0;                        // restore-allocates and trios for a masked warp after kill_valid (mig_in_kill)
  std::array<int64_t, 8> ackAt{};
  int ackLong = 0;                              // mc_slow: acks this many cycles on
  std::map<uint64_t, unsigned> wkid;             // c_live: a wake by id at a cycle (warp | 32 for DCU's mwake)
  // CSR
  struct Csr { uint64_t rq, rqb; bool hdr; std::function<void(uint32_t, bool)> done; };
  std::vector<Csr> csrQ;
  int64_t csrSent = -1, csrBusyFrom = -1;
  Csr csrCur;
  int csrWakeLead = -1;                          // csr_awake: a spurious wake this many cycles before own_v
  int64_t lastRst = -100, csrHold = -1;
  unsigned rstIdx = 0;
  bool csrWakeAll = false;                       // --csr-wake: every own-word access so (finding 1's workaround)
  int csrAfterRst = 4;                           // the CSR master's first csr_valid: this many cycles after rst_n rises
  // load
  double load = 0.5;
  bool quiet = false;

  // ---- bins ------------------------------------------------------------------
  uint64_t closed = 0, total = 0, reopenOther = 0, crClosed = 0;
  std::array<uint64_t, 10> reopen{};   // 8 channels, own_v, reset
  std::map<unsigned, uint64_t> runHist;
  unsigned runLen = 0;
  bool gPrev = false;
  std::array<uint16_t, 4> wakeHist{};   // wake_ca00h at t-1, t-2, ...
  std::array<bool, 4> rstHist{};
  std::vector<uint64_t> leads;
  unsigned maxLag = 0;
  std::map<unsigned, uint64_t> lagHist;
  uint64_t noTake = 0, leadsCaught = 0;
  bool prevV[kNIn] = {};
  uint8_t prevAcks = 0;
  uint16_t prevAeps = 0;

  void resetEnv() {
    for (auto &x : q) x.clear();
    for (auto &x : spur) x.clear();
    icr.fill(kDepth);
    paynext.fill(-1);
    for (auto &x : crq) x.clear();
    crdelay_override.fill(-1);
    prevOut.fill(false);
    crdelay_ao_free = -1; zd_delay = -1;
    active.fill(false); exited.fill(false); rmig.fill(false); pmig.fill(false); fmig.fill(false);
    freeE = 8; tags.clear(); gridBusyTo = 0; gridCb.clear(); warpCb.fill(0);
    cfgSent = false; le = true; dt = 20; pt = 3;
    noNew = false; dead = false; faultSeen = false; allowFault = false;
    zdLast = 0;
    killing = false; ackAt.fill(-1); ackLong = 0; wkid.clear();
    csrQ.clear(); csrSent = -1; csrBusyFrom = -1; csrHold = -1; csrWakeLead = csrWakeAll ? 3 : -1;
    quiet = false;
    in.acks = 0; in.aeps = 0;
    asid = pick(256);
    leads.clear();
  }

  // schedule a message on channel c, its valid at or after cycle t (>= cyc + kLat)
  uint64_t send(unsigned c, uint64_t t, Msg m) {
    t = std::max<uint64_t>(t, cyc + kLat);
    while (q[c].count(t)) ++t;
    q[c][t] = m;
    return t;
  }
  uint64_t outCredit(unsigned o, uint64_t t) {
    while (crq[o].count(t)) ++t;
    crq[o].insert(t);
    return t;
  }

  // ---- CSR -------------------------------------------------------------------
  void csr(unsigned off, uint32_t d, bool we, std::function<void(uint32_t, bool)> done = nullptr) {
    ++nCsr;
    csrQ.push_back({csrReq(off, d, we), csrReq(off, d, we), off < 0x10, done});
  }
  bool bothOverride = false;   // --ungated: A overridden too (the environment's own legality)
  void csrCg() {
    csrQ.push_back({csrReq(0x04, bothOverride ? kCgB : kCgA, true), csrReq(0x04, kCgB, true), true, nullptr});
  }

  // ---- reset -----------------------------------------------------------------
  void doReset(unsigned n = 6) {
    resetEnv();
    for (unsigned i = 0; i < n; ++i) step(true);
    csrCg();
  }

  // ---- the environment, one cycle: from A's outputs now, the inputs now -------
  void env(bool rst) {
    Vccv_rau &a = *A.m;
    const uint64_t t = cyc;
    In &i = in;
    i.rst_n = !rst;
    i.csrv = false;
    i.twv = i.mwv = false;
    for (unsigned c = 0; c < kNIn; ++c) i.v[c] = i.wk[c] = false;
    for (unsigned o = 0; o < kNOut; ++o) i.cr[o] = false;
    rstIdx = rst ? (in.rst_n ? 0 : rstIdx + 1) : 0;
    if (rst) {
      lastRst = int64_t(t);
      for (unsigned c = 0; c < kNIn; ++c) {   // a sender in reset: wakes may lead a valid after it
        auto it = q[c].find(t + kLat);
        if (it != q[c].end()) i.wk[c] = true;
      }
      return;
    }

    // payloads of last cycle's outbound valids
    for (unsigned o = 0; o < kNOut; ++o) {
      if (!prevOut[o]) continue;
      onSend(o);
    }
    for (unsigned o = 0; o < kNOut; ++o) prevOut[o] = A.outV(o);

    // inbound credits back
    for (unsigned c = 0; c < kNIn; ++c)
      if (A.inCr(c)) ++icr[c];

    // kills: acks
    if (a.kill_valid) {
      ++nKill;
      killing = true;
      kvAt = t;
      for (unsigned k = 0; k < 8; ++k) {
        int64_t d = 2 + pick(p(0.1) ? 90 : 20);
        if (ackLong) d = ackLong + pick(4);
        ackAt[k] = int64_t(t) + d;
      }
      ackAt[4] = int64_t(t) + 2;   // MIU first: a machine check does not wait for it
      i.acks = 0;
    }
    if (killing && t == kvAt + 1) {
      const uint32_t mask = a.kill_warp_mask;
      kmask = mask;
      for (unsigned c : {ST, DR, MD, MR, SR})
        for (auto it = q[c].begin(); it != q[c].end();)
          if (it->second.warp >= 0 && ((mask >> it->second.warp) & 1u)) it = q[c].erase(it);
          else ++it;
      for (unsigned w = 0; w < kNW; ++w)
        if ((mask >> w) & 1u) active[w] = false, rmig[w] = pmig[w] = fmig[w] = false;
    }
    for (unsigned k = 0; k < 8; ++k)
      if (ackAt[k] >= 0 && int64_t(t) >= ackAt[k] && t > kvAt) {
        i.acks |= uint8_t(1u << k);
        i.aeps = uint16_t((i.aeps & ~(3u << (2 * k))) | (unsigned(a.kill_epoch) << (2 * k)));
        ackAt[k] = -1;
      }
    if (killing && t > kvAt + 2 && std::all_of(ackAt.begin(), ackAt.end(), [](int64_t x) { return x < 0; })) killing = false;

    if (!dead && !quiet) traffic();
    if (auto it = wkid.find(t); it != wkid.end()) {   // a directed wake by id, whatever A's levels
      if (it->second & 32u) i.mwv = true, i.mwid = uint8_t(it->second & 31u);
      else i.twv = true, i.twid = uint8_t(it->second);
      wkid.erase(it);
    }

    // CSR engine: one at a time
    if (csrSent >= 0 && (a.csr_rsp & 1u)) {
      if (csrCur.done) csrCur.done(uint32_t(a.csr_rsp >> 1), (a.csr_rsp >> 33) & 1u);
      csrSent = -1;
    }
    if (csrSent >= 0 && int64_t(t) - csrSent > 64) {
      fail("csr", "no answer in 64 cycles");
      csrSent = -1;
    }
    // the CSR master waits out the reset's flops (RST-1) after a release
    // own_v is csr_valid + 3: a wake csrWakeLead cycles ahead of own_v goes
    // at csr_valid + 3 - lead, the request held back for a lead past 3
    const bool woke = csrWakeLead >= 0 && !csrQ.empty() && !csrQ.front().hdr;
    if (csrSent < 0 && woke && csrWakeLead > 3 && csrHold < 0 && int64_t(t) > lastRst + csrAfterRst) {
      spur[CF].insert(t);
      csrHold = int64_t(t) + csrWakeLead - 3;
    }
    if (csrSent < 0 && !csrQ.empty() && int64_t(t) > lastRst + csrAfterRst && (!woke || csrWakeLead <= 3 || (csrHold >= 0 && int64_t(t) >= csrHold))) {
      csrCur = csrQ.front();
      csrQ.erase(csrQ.begin());
      i.csrv = true;
      csrSent = int64_t(t);
      if (woke && csrWakeLead <= 3) spur[CF].insert(t + 3 - unsigned(csrWakeLead));
      csrHold = -1;
    } else if (csrSent >= 0 && int64_t(t) == csrSent + 1) {
      i.csrq = csrCur.rq;
      i.csrq_b = csrCur.rqb;
    }

    // the inbound channels: wakes ahead, valids, payloads a cycle on
    for (unsigned c = 0; c < kNIn; ++c) {
      if (paynext[c] >= 0) {
        i.pay[c][0] = payq[c].p0, i.pay[c][1] = payq[c].p1;
        paynext[c] = -1;
      }
      if (q[c].count(t + kLat) || spur[c].count(t)) i.wk[c] = true;
      spur[c].erase(t);
      auto it = q[c].find(t);
      if (it == q[c].end()) continue;
      Msg m = it->second;
      q[c].erase(it);
      if (!ready(c, m)) continue;
      if (icr[c] <= 0) { fail("env", std::string(kInName[c]) + " sent with no credit"); continue; }
      --icr[c];
      i.v[c] = true;
      if (trace) std::printf("T %llu in %s: %llx %llx\n", (unsigned long long)t, kInName[c], (unsigned long long)m.p0, (unsigned long long)m.p1);
      payq[c] = m;
      paynext[c] = 1;
      taken(c, m);
    }
    // outbound credits
    for (unsigned o = 0; o < kNOut; ++o)
      if (crq[o].count(t)) i.cr[o] = true, crq[o].erase(t);
  }

  // a message about to go: still legal?
  bool ready(unsigned c, Msg &m) {
    if (c == ST) {
      const unsigned w = unsigned(m.warp);
      if (!active[w] || exited[w]) return false;
      if (bits(m.p0, 3, 1)) exited[w] = true;
    }
    if (c == DR) {
      const unsigned w = unsigned(m.warp);
      const bool ref = exited[w] || bits(m.p0, 1, 1);
      m.p0 = (m.p0 & ~2ull) | (uint64_t(ref) << 1);
      if (!ref) active[w] = false;
    }
    return true;
  }
  void taken(unsigned c, const Msg &m) {
    if (c == ST && bits(m.p0, 14, 1)) faultSeen = true, noNew = true;
  }

  // RAU sent on o last cycle; its payload is on the port now
  bool trace = false;
  void onSend(unsigned o) {
    Vccv_rau &a = *A.m;
    const uint64_t t = cyc;
    if (trace) {
      std::printf("T %llu out %s:", (unsigned long long)t, kOutName[o]);
      switch (o) {
        case AO: std::printf(" %llx", (unsigned long long)a.rau_ooe_alloc_payload); break;
        case DM: std::printf(" %x", unsigned(a.rau_ooe_demote_payload)); break;
        case RM: std::printf(" %x", unsigned(a.rau_rcu_mig_payload)); break;
        case PM: std::printf(" %x", unsigned(a.rau_pca_mig_payload)); break;
        case SY: std::printf(" %llx", (unsigned long long)a.rau_syu_alloc_payload); break;
        case GE: std::printf(" %x", unsigned(a.rau_cru_grid_evt_payload)); break;
        default: break;
      }
      std::printf("\n");
    }
    int d = crdelay_override[o] >= 0 ? crdelay_override[o] : int(1 + (p(0.1) ? pick(60) : pick(6)));
    if (o == AO) {
      const uint64_t pl = a.rau_ooe_alloc_payload;
      const unsigned op = unsigned(bits(pl, 45, 2)), w = unsigned(bits(pl, 49, 5));
      // WA re:WI-113 (4) (PI-7 (3)): no restore-allocate for a warp in the
      // kill's mask once kill_valid has gone (payloads here are a cycle after
      // their valid, so t > kvAt + 1 is a valid after kill_valid's cycle)
      if (op == 2 && killing && t > kvAt + 1 && ((kmask >> w) & 1u)) {
        ++migInKill;
        fail("mig_in_kill", "ooe_alloc restore-allocate for warp " + std::to_string(w) + ", in the kill's mask, after kill_valid (at " + std::to_string(kvAt) + ")");
      }
      if (op == 1 || op == 3) active[w] = true;
      if (op == 1) exited[w] = false;
      if (op == 0) active[w] = false;
      if (op == 0 && crdelay_ao_free >= 0) d = crdelay_ao_free;
    }
    if (o == FL) {   // fet_launch: {warp, tier1, start_pc, code_bounds, asid, cta_slot, live_mask}
      const auto &pl = a.rau_fet_launch_payload;
      auto fld = [&](unsigned lsb, unsigned w) {
        uint64_t v = 0;
        for (unsigned k = 0; k < w; ++k) v |= uint64_t((pl[(lsb + k) / 32] >> ((lsb + k) % 32)) & 1u) << k;
        return v;
      };
      const unsigned w = unsigned(fld(173, 5));
      const uint64_t pc = fld(107, 64), cb = fld(43, 64), as = fld(35, 8);
      ++checks, ++fchk;
      auto it = gridCb.find(pc);
      if (it == gridCb.end()) fail("fet_launch", "start_pc of no grid sent");
      else if (cb != it->second) fail("fet_launch", "code_bounds not its grid's code_lo/hi VPNs");
      if (as != asid) fail("fet_launch", "asid not cfg's");
      warpCb[w] = it == gridCb.end() ? 0 : it->second;
      warpAt[w] = t;
    }
    if (o == FM) {   // fet_mig: {warp, tier1, direction, asid, code_bounds}
      const auto &pl = a.rau_fet_mig_payload;
      auto fld = [&](unsigned lsb, unsigned w) {
        uint64_t v = 0;
        for (unsigned k = 0; k < w; ++k) v |= uint64_t((pl[(lsb + k) / 32] >> ((lsb + k) % 32)) & 1u) << k;
        return v;
      };
      const unsigned w = unsigned(fld(75, 5)), dir = unsigned(fld(72, 1));
      const uint64_t cb = fld(0, 64), as = fld(64, 8);
      ++checks, ++fchk;
      if (dir == 1 && (as != asid || cb != warpCb[w]))
      {
        std::string other = "no grid's";
        for (auto &[gpc, gcb] : gridCb)
          if (gcb == cb) other = "grid start_pc " + hexOf(gpc) + "'s";
        fail("fet_mig", "direction 1, warp " + std::to_string(w) + " (launched at " + std::to_string(warpAt[w]) + "): asid " + hexOf(as) +
                            " code_bounds " + hexOf(cb) + " (" + other + "), want cfg's asid " + hexOf(asid) +
                            " and the warp's grid's " + hexOf(warpCb[w]));
      }
      if (dir == 0 && (as != 0 || cb != 0)) fail("fet_mig", "direction 0: asid and code_bounds not 0");
    }
    if (o == DM) {
      const unsigned w = unsigned(bits(a.rau_ooe_demote_payload, 1, 5));
      // drained: pc_kept [0], refused [1], arch_state_ready [2], resume_pc [66:3], warp_id [71:67]
      Msg m; m.warp = int(w);
      m.p0 = (uint64_t(rng()) & ~7ull) | 4ull | (uint64_t(p(0.1)) << 1);
      m.p1 = uint64_t(w) << 3;
      send(DR, t + 4 + pick(12), m);
      Msg r; r.warp = int(w); r.p0 = w;
      send(SR, t + 2 + pick(14), r);
      send(MR, t + 2 + pick(24), r);
    }
    if (o == RM || o == PM || o == FM) {   // PCA's done once the trio is out, in its direction
      unsigned w, dir;
      if (o == RM) w = unsigned(bits(a.rau_rcu_mig_payload, 1, 5)), dir = unsigned(bits(a.rau_rcu_mig_payload, 0, 1));
      else if (o == PM) w = unsigned(bits(a.rau_pca_mig_payload, 6, 5)), dir = unsigned(bits(a.rau_pca_mig_payload, 5, 1));
      else w = (a.rau_fet_mig_payload[2] >> 11) & 31u, dir = (a.rau_fet_mig_payload[2] >> 8) & 1u;
      // PCA sends no done for a killed lifetime (PI-7 (3)(f)). WA re:WI-113
      // (4): no command for a warp in the kill's mask leaves after kill_valid
      // (the forced direction-1 trio leaves with it, its payload at kvAt + 1)
      if (killing && t > kvAt + 1 && ((kmask >> w) & 1u)) {
        ++migInKill;
        fail("mig_in_kill", std::string(o == RM ? "rcu_mig" : o == PM ? "pca_mig" : "fet_mig") + " direction " + std::to_string(dir) +
                                " for warp " + std::to_string(w) + ", in the kill's mask, after kill_valid (at " + std::to_string(kvAt) + ")");
        return;
      }
      (o == RM ? rmig : o == PM ? pmig : fmig)[w] = true;
      if (rmig[w] && pmig[w] && fmig[w]) {
        rmig[w] = pmig[w] = fmig[w] = false;
        Msg m; m.warp = int(w); m.p0 = (uint64_t(w) << 2) | (uint64_t(dir) << 1);
        send(MD, t + 4 + pick(12), m);
      }
    }
    if (o == SZ) {
      Msg m; m.p0 = bits(a.rau_spm_zero_payload, 17, 17);
      const uint64_t at = std::max<uint64_t>(zdLast + 1, t + (zd_delay >= 0 ? unsigned(zd_delay) : 4 + pick(p(0.1) ? 80 : 20)));
      zdLast = send(ZD, at, m);
    }
    if (o == GE) {
      const unsigned pl = unsigned(a.rau_cru_grid_evt_payload);
      const unsigned ev = (pl >> 11) & 3u, tag = (pl >> 3) & 0xffu;
      if (ev != 0) { ++freeE; tags.erase(tag); }
    }
    outCredit(o, t + unsigned(d));
  }

  // ---- random traffic --------------------------------------------------------
  void cfg(uint64_t t, bool kreq, unsigned kgrid) {
    Msg m;
    m.p0 = uint64_t(asid) | uint64_t(kgrid & 0xff) << 8 | uint64_t(kreq) << 16 | uint64_t(le) << 17 |
           uint64_t(pt) << 18 | uint64_t(dt) << 26;
    send(CF, t, m);
    cfgSent = true;
    ++nCfg, nKreq += kreq;
  }
  // a grid's 9 beats from cycle t; returns the last beat's cycle
  // (fixGap >= 0: exactly that many idle cycles between beats)
  uint64_t grid(uint64_t t, unsigned T, unsigned cnt, unsigned gr, unsigned br, double gap = 0.3, unsigned gapLen = 4, int fixGap = -1) {
    unsigned tag;
    do tag = pick(255);
    while (tags.count(tag));
    tags.insert(tag);
    --freeE;
    ++nGrid;
    std::array<uint64_t, 9> b{};
    b[0] = uint64_t(tag) | uint64_t(asid) << 8 | uint64_t(T) << 16 | uint64_t(br) << 27 | uint64_t(gr) << 32;
    b[1] = uint64_t(cnt) | uint64_t(uint32_t(rng())) << 32;
    for (unsigned k = 2; k < 9; ++k) b[k] = rng();
    // beat 2 start_pc, beat 3 code_lo [47:0], beat 4 code_hi [47:0] (rau_intake)
    gridCb[b[2]] = (bits(b[4], 16, 32) << 32) | bits(b[3], 16, 32);
    for (unsigned k = 0; k < 9; ++k) {
      Msg m;
      m.p0 = b[k];
      m.p1 = uint64_t(k == 8) | uint64_t(k) << 1;   // last at 64, idx at 65..68
      t = send(GR, t, m) + 1 + (fixGap >= 0 ? unsigned(fixGap) : p(gap) ? pick(gapLen) : 0);
    }
    gridBusyTo = t;
    return t;
  }
  void traffic() {
    const uint64_t t = cyc;
    // CRU's first cfg after reset
    if (!cfgSent) { cfg(t + kLat + pick(4), false, 0); return; }
    // grids
    if (!noNew && freeE > 0 && t >= gridBusyTo && p(gridP * load)) {
      unsigned T = 1 + pick(32);
      if (p(0.4)) T = 1 + pick(96);
      if (p(0.08)) T = 1 + pick(256);
      if (p(0.02)) T = 0;   // error
      const unsigned cnt = p(0.06) ? 0 : 1 + pick(4);
      const unsigned gr = p(0.3) ? 0 : 1 + pick(60);
      const unsigned br = p(0.4) ? 0 : 1 + pick(4);
      grid(t + kLat + pick(3), T, cnt, gr, br);
    }
    // cfg rewrites, host kills
    if (!noNew && p(cfgP * load)) {
      le = p(0.9);
      static const unsigned dts[] = {0, 20, 60, 200};
      dt = dts[pick(4)];
      pt = p(0.5) ? 0 : 3;
      bool kreq = p(0.3);
      unsigned kg = pick(255);
      if (kreq && !tags.empty() && p(0.7)) {
        auto it = tags.begin();
        std::advance(it, pick(unsigned(tags.size())));
        kg = *it;
      }
      cfg(t + kLat + pick(3), kreq, kg);
    }
    // OOE status
    if (p(0.25 * load)) {
      std::vector<unsigned> cand;
      for (unsigned w = 0; w < kNW; ++w)
        if (active[w] && !exited[w]) cand.push_back(w);
      if (!cand.empty()) {
        const unsigned w = cand[pick(unsigned(cand.size()))];
        const bool ex = p(0.08);
        const bool ft = !ex && allowFault && !faultSeen && !killing && p(0.01);
        Msg m; m.warp = int(w);
        m.p0 = uint64_t(0) | uint64_t(pick(4)) << 1 | uint64_t(ex) << 3 | uint64_t(pick(20)) << 4 |
               uint64_t(p(0.5)) << 12 | uint64_t(!ex) << 13 | uint64_t(ft) << 14 | uint64_t(w) << 15;
        send(ST, t + kLat + pick(2), m);
      }
    }
    // wakes by id (CRU's timed, DCU's monitor): only while a warp is held
    if (p(0.004)) {
      std::vector<unsigned> cand;
      for (unsigned w = 0; w < kNW; ++w) if (active[w]) cand.push_back(w);
      if (!cand.empty() && A.r->ccv_rau__DOT__u_kill__DOT__qc_ca01h) {
        const unsigned w = cand[pick(unsigned(cand.size()))];
        if (p(0.5)) in.twv = true, in.twid = uint8_t(w);
        else in.mwv = true, in.mwid = uint8_t(w);
      }
    }
    // spurious wakes
    for (unsigned c = 0; c < kNIn; ++c)
      if (p(0.0005)) spur[c].insert(t + 1);
    // CSR: reads of RAU's words, the header's BLK_ID and STATUS; writes of DEBUG_SEL, counter clears
    if (p(csrP) && csrQ.empty()) {
      const unsigned r = pick(100);
      if (r < 10) csr(pick(2) ? 0x00 : 0x08, 0, false);
      else if (r < 80) {
        const auto &w = ccv_csr::kWindow_rau[pick(sizeof ccv_csr::kWindow_rau / sizeof ccv_csr::kWindow_rau[0])];
        csr(w.offset, 0, false);
      } else if (r < 90) csr(0x20, uint32_t(pick(128)), true);
      else csr(0x40 + 4 * pick(19), 0, true);
    }
  }

  // ---- one cycle -------------------------------------------------------------
  void step(bool rst) {
    env(rst);
    A.apply(in, false);
    B.apply(in, true);
    A.m->core_clk = 0; B.m->core_clk = 0;
    A.m->eval(); B.m->eval();
    dumpVcd();
#ifdef RAU_TB_DIFF
    {
      auto &x = *A.r;
      static int shownPbq = 0;
      static int shownIfm = 0;
      if (x.ccv_rau__DOT__u_ctx__DOT__ifm_q_ca02h != x.ccv_rau__DOT__u_ctx__DOT__ifmo_q_ca02h && cyc > 100 && shownIfm++ < 3) {
        std::printf("IFM %llu: ifm %08x ifmo %08x ifv %02x ifk %08x live %08x ids", (unsigned long long)cyc,
                    x.ccv_rau__DOT__u_ctx__DOT__ifm_q_ca02h, x.ccv_rau__DOT__u_ctx__DOT__ifmo_q_ca02h,
                    x.ccv_rau__DOT__u_ctx__DOT__ifv_ca02h, x.ccv_rau__DOT__u_ctx__DOT__ifk_q_ca02h,
                    x.ccv_rau__DOT__u_ctx__DOT__live_dv_ca02h);
        for (int j = 0; j < 6; ++j) std::printf(" %d", x.ccv_rau__DOT__u_ctx__DOT__ifi_q_ca02h[j]);
        std::printf("\n");
      }
      if (x.ccv_rau__DOT__u_ctx__DOT__ad_en_ca02h && trace)
        std::printf("ADM %llu: m %08x s %d syg", (unsigned long long)cyc, (unsigned)x.ccv_rau__DOT__adm_m_ca02h, (int)x.ccv_rau__DOT__adm_s_ca02h),
        std::printf(" %016llx\n", (unsigned long long)x.ccv_rau__DOT__syg_ca02h);
      if (x.ccv_rau__DOT__u_ctx__DOT__pbq_ca02h != x.ccv_rau__DOT__u_ctx__DOT__pbq2_ca02h && shownPbq++ < 2) {
        std::printf("PBQ %llu: pbq %d pbq2 %d xq %08x xp %08x mq %08x mp %08x mu %08x c1h %08x\n", (unsigned long long)cyc,
                    x.ccv_rau__DOT__u_ctx__DOT__pbq_ca02h, x.ccv_rau__DOT__u_ctx__DOT__pbq2_ca02h,
                    x.ccv_rau__DOT__u_ctx__DOT__xq_ca02h, x.ccv_rau__DOT__u_ctx__DOT__xp_ca02h,
                    x.ccv_rau__DOT__u_ctx__DOT__mq_ca02h, x.ccv_rau__DOT__u_ctx__DOT__mp_ca02h,
                    x.ccv_rau__DOT__u_ctx__DOT__mu_ca02h, x.ccv_rau__DOT__u_ctx__DOT__c1h_ca02h);
        for (int c = 0; c < 32; ++c)
          if (x.ccv_rau__DOT__u_ctx__DOT__cst_q_ca02h[c])
            std::printf("  ctx %2d cst %d cta %d ordm %08x\n", c, x.ccv_rau__DOT__u_ctx__DOT__cst_q_ca02h[c], x.ccv_rau__DOT__u_ctx__DOT__ccta_q_ca02h[c],
                        x.ccv_rau__DOT__u_ctx__DOT__ordm_q_ca02h[c]);
      }
    }
#endif
    compare();
    observe(rst);
    A.m->core_clk = 1; B.m->core_clk = 1;
    A.m->eval(); B.m->eval();
    dumpVcd();
    ++cyc;
    g_cyc = double(cyc);
#ifdef RAU_TB_DIFF
    static unsigned shown = 0;
    if (gPrev == false && wasGated && shown < 6 && cyc > 60) {
      std::printf("reopen at %llu:\n", (unsigned long long)cyc);
      shown += rootDiff(*A.r, *B.r, cyc, 40) ? 1 : 0;
    }
    wasGated = gPrev;
#endif
  }
  bool wasGated = false;

  void observe(bool rst) {
    Vccv_rau___024root &r = *A.r;
    const bool g = A.m->clk_gated;
    ++total;
    // (2) nothing lands on a dropped edge
    std::string what;
    for (unsigned c = 0; c < kNIn; ++c) {
      if (in.v[c]) what += std::string(" ") + kInName[c] + "_valid";
      if (prevV[c]) what += std::string(" ") + kInName[c] + "_payload";
    }
    for (unsigned o = 0; o < kNOut; ++o)
      if (in.cr[o]) what += std::string(" ") + kOutName[o] + "_credit", crClosed += g;
    if (in.twv || in.mwv) what += " twake/mwake";
    if (r.ccv_rau__DOT__own_v_ca00h) what += " own_v";
    if (in.acks != prevAcks || in.aeps != prevAeps) what += " kill_acks";
    if (g && !rst && !what.empty()) fail("dropped edge:", what);
    else if (!rst) ++checks;
    for (unsigned c = 0; c < kNIn; ++c) prevV[c] = in.v[c];
    prevAcks = in.acks, prevAeps = in.aeps;

    // bins
    if (g) ++closed, ++runLen;
    if (!g && gPrev) {
      unsigned b = runLen >= 64 ? 64 : runLen >= 16 ? 16 : runLen >= 8 ? 8 : runLen >= 4 ? 4 : runLen >= 2 ? 2 : 1;
      ++runHist[b];
      runLen = 0;
      // the reopen's cause: a wake registered in the cycle before, or reset
      bool any = false;
      if (!rstHist[0] || !rstHist[1] || !rstHist[2]) ++reopen[9], any = true;
      else
        for (unsigned k = 0; k < 9; ++k)
          if ((wakeHist[0] >> k) & 1u) ++reopen[k], any = true;
      if (!any) ++reopenOther;
    }
    gPrev = g;
    for (unsigned k = 3; k > 0; --k) wakeHist[k] = wakeHist[k - 1], rstHist[k] = rstHist[k - 1];
    wakeHist[0] = r.ccv_rau__DOT__wake_ca00h;
    rstHist[0] = in.rst_n;

    // (3) the lag from a lead's capture to a taker level
    if (rst) { leads.clear(); return; }
    const bool lv = A.takers();
    for (auto it = leads.begin(); it != leads.end();) {
      const uint64_t v = *it;
      if (cyc >= v + 1 && lv) {
        const unsigned lag = unsigned(cyc - v - 1);
        ++lagHist[lag];
        maxLag = std::max(maxLag, lag);
        ++leadsCaught;
        if (lag > kLagMax) fail("lag", "a lead captured at " + std::to_string(v) + " taken over " + std::to_string(lag) + " cycles on (> 1)");
        it = leads.erase(it);
      } else if (cyc > v + 1 + kLagWin ||
                 (cyc > v + 2 && r.ccv_rau__DOT__u_kill__DOT__qsc_q_ca02h)) {
        // no taker: the window ran out, or the block is quiesced again past
        // the lead's hold (a cfg that sets no pend)
        ++noTake;
        it = leads.erase(it);
      } else ++it;
    }
    if (r.ccv_rau__DOT__u_kill__DOT__qld_ca00h && !g) {
      // a later lead restarts the window: an earlier one still without a
      // taker took none (a cfg that sets no pend), and is not charged with
      // the later lead's taker
      noTake += leads.size();
      leads.clear();
      leads.push_back(cyc);
    }
  }

  // The outputs while rst_n is low are uncompared, and only those (--known,
  // permanent: WA re:WI-113 (3); finding 3, a gated RAU reaching its reset
  // values a cycle late). Each cycle's outputs are compared in that cycle,
  // before its edge, against that cycle's rst_n: the cycle rst_n rises in is
  // the first compared. Findings 1 (own_v while gated) and 2 (tier1_id) are
  // fixed in the RTL; eqMasked, their mask, is kept for a finding to come
  uint64_t knownSkips = 0, wakeChecks = 0;
  [[maybe_unused]] static bool eqMasked(const char *n, const void *pa, const void *pb, std::size_t sz) {
    std::vector<uint8_t> x((const uint8_t *)pa, (const uint8_t *)pa + sz), y((const uint8_t *)pb, (const uint8_t *)pb + sz);
    auto clr = [&](unsigned lsb, unsigned w) {
      for (unsigned b = lsb; b < lsb + w; ++b) x[b / 8] &= uint8_t(~(1u << (b % 8))), y[b / 8] &= uint8_t(~(1u << (b % 8)));
    };
    if (!std::strcmp(n, "rau_ooe_alloc_payload")) clr(47, 2);
    if (!std::strcmp(n, "rau_fet_launch_payload")) clr(171, 2);
    if (!std::strcmp(n, "rau_fet_mig_payload")) clr(73, 2);
    return x == y;
  }
  void compare() {
    const Vccv_rau &a = *A.m, &b = *B.m;
    if (!in.rst_n) { ++knownSkips; return; }
    // wake_post_reset (WA re:WI-113 (3)): from the cycle rst_n rises, each of
    // the 10 outbound wakes A == B, a check of its own over the first
    // kWakeWin cycles (the generic compare holds them after); and in that
    // first cycle every wake is 1, held through reset (WI-107; the reset
    // flops release two edges on, so a wake reset to 0 shows there: control
    // c1, CCV_MUT_WAKE_RST0)
    const uint64_t since = cyc - uint64_t(lastRst + 1);
    if (since < kWakeWin) {
#define WK(n)                                                                                     \
      ++checks, ++wakeChecks;                                                                     \
      if (a.n != b.n) fail("wake_post_reset", std::string(#n) + " A " + hexOf(a.n) + " B " + hexOf(b.n)); \
      else if (since == 0 && !a.n) fail("wake_post_reset", std::string(#n) + " 0 in the cycle rst_n rises (not held through reset)");
      RAU_WAKES(WK)
#undef WK
    }
#define CMP(n)                                                                     \
    ++checks;                                                                      \
    if (std::memcmp(&a.n, &b.n, sizeof a.n)) \
      fail("mismatch", std::string(#n) + " A " + hexOf(a.n) + " B " + hexOf(b.n));
    RAU_OUTS(CMP)
#undef CMP
  }

  void run(unsigned n) { for (unsigned k = 0; k < n; ++k) step(false); }
  // run until A has been quiesced and closed for a while (or a bound)
  void settle(unsigned bound = 3000) {
    unsigned c = 0;
    for (unsigned k = 0; k < bound; ++k) {
      step(false);
      c = A.m->clk_gated ? c + 1 : 0;
      if (c >= 20) return;
    }
  }
  // OOE: every warp it holds exits (a directed case's clean-up)
  void exitAll() {
    for (unsigned w = 0; w < kNW; ++w)
      if (active[w] && !exited[w]) {
        Msg m; m.warp = int(w);
        m.p0 = uint64_t(1) << 3 | uint64_t(w) << 15;
        send(ST, cyc + kLat, m);
      }
  }
  // run until the CSR master has nothing queued or in flight (a bound)
  void csrDrain(unsigned bound = 2000) {
    for (unsigned k = 0; k < bound && (!csrQ.empty() || csrSent >= 0); ++k) step(false);
  }
  bool idleOK() {   // A asleep, nothing queued
    for (auto &x : q) if (!x.empty()) return false;
    return A.m->clk_gated && csrQ.empty() && csrSent < 0;
  }
};

}  // namespace

// ---- the directed cases and the random segments --------------------------------
int main(int argc, char **argv) {
  g_argc = argc, g_argv = argv;
  uint64_t seed = 1;
  unsigned segs = 40;
  std::set<std::string> only, skip;
  bool ungated = false, trace = false, csrWake = false;
  std::string cgScen;
  int csrLateLead = 6;   // the latest lead whose own_v the hold still catches (7 drops it)
  for (int k = 1; k < argc; ++k) {
    const std::string a = argv[k];
    if (a == "--seed" && k + 1 < argc) seed = std::strtoull(argv[++k], nullptr, 0);
    else if (a == "--segs" && k + 1 < argc) segs = unsigned(std::strtoul(argv[++k], nullptr, 0));
    else if (a == "--only" && k + 1 < argc) only.insert(argv[++k]);
    else if (a == "--skip" && k + 1 < argc) skip.insert(argv[++k]);
    else if (a == "--ungated") ungated = true;
    else if (a == "--trace") trace = true;
    else if (a == "--csr-wake") csrWake = true;
    else if (a == "--csr-lead" && k + 1 < argc) csrLateLead = int(std::strtol(argv[++k], nullptr, 0));
    else if (a == "--known") {}   // permanent (WA re:WI-113 (3)): kept for the callers
    else if (a == "--cg" && k + 2 < argc) cgScen = argv[++k], g_vcd = argv[++k];
  }
  if (g_vcd && cgScen != "idle" && cgScen != "medium" && cgScen != "high") {
    std::fprintf(stderr, "rau_tb: unknown scenario %s\n", cgScen.c_str());
    return 2;
  }
  Bench b(seed);
  b.bothOverride = ungated;
  b.trace = trace;
  b.csrWakeAll = csrWake;
  b.csrWakeLead = csrWake ? 3 : -1;
  // --cg: one clock-gating scenario, one segment from reset, A traced
  if (g_vcd) {
    if (!b.openVcd(g_vcd)) {
      std::fprintf(stderr, "rau_tb: --cg needs a build with --trace (test/rau/cg-build.sh rau_cg), and %s writable\n", g_vcd);
      return 2;
    }
    b.seg = "cg " + cgScen;
    b.doReset();
    if (cgScen == "idle") {
      b.quiet = true, b.noNew = true;
      b.run(3000);
    } else {
      // medium: k scales the load (grids, cfgs, OOE's statuses) and the
      // grid and CSR draws too, since high's grids wait on free entries
      // and its CSR accesses on the last answer
      const double k = cgScen == "high" ? 1.0 : 1.0 / 3;
      b.gridP = 0.25 * k, b.cfgP = 0.025, b.csrP = 0.2 * k * k;
      b.load = 2.0 * k;
      b.run(6000);
    }
    std::printf("rau_tb: --cg %s: %llu grids, %llu cfgs (%llu host kills), %llu kill_valids, %llu CSR accesses; "
                "gate closed %llu of %llu cycles\n",
                cgScen.c_str(), (unsigned long long)b.nGrid, (unsigned long long)b.nCfg, (unsigned long long)b.nKreq,
                (unsigned long long)b.nKill, (unsigned long long)b.nCsr, (unsigned long long)b.closed,
                (unsigned long long)b.total);
    std::printf("rau_tb: --cg %s, %llu cycles, %llu checks, %llu failures, %s\n", cgScen.c_str(), (unsigned long long)b.cyc,
                (unsigned long long)b.checks, (unsigned long long)b.fails, b.fails ? ": FAIL" : ": PASS");
    return b.fails ? 1 : 0;
  }
  auto want = [&](const char *n) { return (only.empty() || only.count(n)) && !skip.count(n); };
  std::map<std::string, uint64_t> caseFails;
  auto begin = [&](const char *n) { b.seg = n; return b.fails; };
  auto end = [&](const char *n, uint64_t f0) { caseFails[n] = b.fails - f0; };
  // a quiet, settled RAU after reset: its reset zero answered, the gate closed
  auto boot = [&]() {
    b.doReset();
    b.quiet = false;
    b.noNew = true;
    b.run(40);
    b.quiet = true;
    b.settle();
  };

  if (want("csr_asleep")) {
    auto f0 = begin("csr_asleep");
    boot();
    b.run(30);
    bool got = false;
    b.csr(findWord("KILL_LIMIT")->offset, 0, false, [&](uint32_t, bool) { got = true; });
    b.run(80);
    if (!got) b.fail("csr_asleep", "own-word read with the gate closed never answered");
    end("csr_asleep", f0);
  }
  if (want("csr_awake")) {
    auto f0 = begin("csr_awake");
    boot();
    b.run(30);
    b.csrWakeLead = 3;   // a spurious cfg wake 3 cycles before own_v: own_v lands inside its hold
    for (unsigned k = 0; k < 4; ++k) {
      bool got = false;
      b.csr(findWord("KILL_LIMIT")->offset, 0, false, [&](uint32_t, bool) { got = true; });
      b.run(80);
      if (!got) b.fail("csr_awake", "own-word read never answered");
    }
    b.csrWakeLead = b.csrWakeAll ? 3 : -1;
    end("csr_awake", f0);
  }
  if (want("zero_cr")) {
    auto f0 = begin("zero_cr");
    b.doReset();
    b.noNew = true;
    b.crdelay_override[SZ] = 80;   // the reset zero's credit late
    b.zd_delay = 4;                // its done early
    b.run(200);
    end("zero_cr", f0);
  }
  if (want("gev_cr")) {
    auto f0 = begin("gev_cr");
    boot();
    b.quiet = true;
    b.crdelay_override[GE] = 80;
    b.grid(b.cyc + kLat, 0, 1, 0, 0, 0.0);   // T = 0: an error at the last beat
    b.run(200);
    end("gev_cr", f0);
  }
  if (want("ctx_cr")) {
    auto f0 = begin("ctx_cr");
    boot();
    b.quiet = true;
    b.crdelay_ao_free = 80;
    b.grid(b.cyc + kLat, 16, 1, 0, 0, 0.0);   // one CTA of one warp, no SPM, no barriers
    b.run(150);
    for (unsigned w = 0; w < kNW; ++w)
      if (b.active[w]) {   // its exit
        Msg m; m.warp = int(w);
        m.p0 = uint64_t(1) << 3 | uint64_t(w) << 15;
        b.send(ST, b.cyc + kLat, m);
      }
    b.run(250);
    end("ctx_cr", f0);
  }
  if (want("c_wait")) {
    // NO_C's own case: eight warps on four tier-1 slots, all quiet; one running
    // warp reports WAIT, and its demote (a queued competitor) comes from
    // rau_ctx's own timer, with no inbound message to wake the gate
    auto f0 = begin("c_wait");
    boot();
    b.quiet = true;
    b.grid(b.cyc + kLat, 256, 1, 0, 0, 0.0);   // one CTA of eight warps
    b.run(120);
    unsigned sent = 0;
    for (unsigned w = 0; w < kNW && !sent; ++w)
      if (b.active[w]) {
        Msg m; m.warp = int(w);
        m.p0 = uint64_t(1) | uint64_t(w) << 15;   // wait
        b.send(ST, b.cyc + kLat, m);
        ++sent;
      }
    if (!sent) b.fail("c_wait", "no warp launched");
    b.run(300);
    end("c_wait", f0);
  }
  if (want("csr_late")) {
    // the own path's case: own_v lands late in a spurious wake's hold, so the
    // request's own stages (capture, read, answer) outlast the wake
    auto f0 = begin("csr_late");
    boot();
    b.run(30);
    b.csrWakeLead = csrLateLead;
    for (unsigned k = 0; k < 4; ++k) {
      bool got = false;
      b.csr(findWord("KILL_LIMIT")->offset, 0, false, [&](uint32_t, bool) { got = true; });
      b.run(80);
      if (!got) b.fail("csr_late", "own-word read never answered");
    }
    b.csrWakeLead = b.csrWakeAll ? 3 : -1;
    end("csr_late", f0);
  }
  if (want("c_live")) {
    // NO_C (WA re:WI-113 (6)): a WAIT context live with all else idle. One
    // CTA of one warp; it reports WAIT with no competitor (no demote, no
    // count), its credits come home and every inbound channel is quiet.
    // Then CRU's timed wake and DCU's monitor wake for it, broadcasts with
    // no gate wake of their own, land whatever A's levels (the random run
    // sends them only while A's qc is up, which the mutant drops). Its
    // grid's entry is live while it is (I), so C is alone only once a
    // machine check has left RAU dead with its contexts live: the same
    // wakes once more there, which only C keeps on an open edge (dead
    // masks their take, so no output can differ: check (2) catches them)
    auto f0 = begin("c_live");
    boot();
    b.quiet = true;
    b.grid(b.cyc + kLat, 16, 1, 0, 0, 0.0);   // one CTA of one warp
    b.run(150);
    int w0 = -1;
    for (unsigned w = 0; w < kNW && w0 < 0; ++w)
      if (b.active[w]) w0 = int(w);
    if (w0 < 0) b.fail("c_live", "no warp launched");
    else {
      Msg m; m.warp = w0;
      m.p0 = uint64_t(1) | uint64_t(w0) << 15;   // wait
      b.send(ST, b.cyc + kLat, m);
      b.run(150);   // its credits home, the gate free to close
      for (unsigned k = 0; k < 4; ++k) b.wkid[b.cyc + 1 + 40 * k] = (k & 1) ? (32u | unsigned(w0)) : unsigned(w0);
      b.run(200);
      b.cfg(b.cyc + kLat, true, 0xff);   // the machine check
      b.run(200);                        // its acks; dead
      for (unsigned k = 0; k < 4; ++k) b.wkid[b.cyc + 1 + 40 * k] = (k & 1) ? (32u | unsigned(w0)) : unsigned(w0);
      b.run(200);
    }
    end("c_live", f0);
  }
  if (want("own_b2b")) {
    // own (WA re:WI-113 (6); removed, WA re:WI-114): own-word accesses at a closed gate (F1's
    // case, which csr_valid's wake now covers), three back to back (each
    // csr_valid the cycle its predecessor's answer is seen), reads and a
    // counter clear, each burst behind a spurious wake L cycles ahead of
    // own_v, L from none through 4..12: its hold ending before, at and after
    // csr_valid
    auto f0 = begin("own_b2b");
    boot();
    b.run(30);
    for (int L : {-1, 4, 5, 6, 7, 8, 9, 10, 11, 12}) {
      b.csrWakeLead = L;
      unsigned got = 0;
      for (unsigned k = 0; k < 3; ++k) {
        b.csr(findWord("KILL_LIMIT")->offset, 0, false, [&got](uint32_t, bool) { ++got; });
        b.csr(0x40 + 4 * ((unsigned(L) + k) % 16), 0, true, [&got](uint32_t, bool) { ++got; });
      }
      b.csrDrain();
      if (got != 6) b.fail("own_b2b", "lead " + std::to_string(L) + ": " + std::to_string(got) + " of 6 accesses answered");
      b.run(40);   // the gate closes again
    }
    b.csrWakeLead = b.csrWakeAll ? 3 : -1;
    end("own_b2b", f0);
  }
  if (want("lead_gap")) {
    // NO_HOLD (WA re:WI-113 (6); the stretch removed, WA re:WI-114): a close right after a lead
    // valid, and back-to-back busy dips. From a closed gate each time: two
    // cfgs d = 1..8 cycles apart (the second lead landing as the first's
    // busy ends); an error grid (T = 0) and a one-warp grid whose beats come
    // g = 0..6 idle cycles apart (the intake's staging between beats); a
    // cfg d = 1..8 cycles after an error grid's last beat
    auto f0 = begin("lead_gap");
    boot();
    b.quiet = true;
    for (unsigned d = 1; d <= 8; ++d) {
      b.cfg(b.cyc + kLat, false, 0);
      b.cfg(b.cyc + kLat + d, false, 0);
      b.run(30);
      b.settle(400);
    }
    for (unsigned g = 0; g <= 6; ++g) {
      b.grid(b.cyc + kLat, 0, 1, 0, 0, 0.0, 4, int(g));   // an error at the last beat
      b.run(120);
      b.settle(400);
      b.grid(b.cyc + kLat, 16, 1, 0, 0, 0.0, 4, int(g));  // one CTA of one warp
      b.run(150);
      b.exitAll();
      b.run(150);
      b.settle(400);
    }
    for (unsigned d = 1; d <= 8; ++d) {
      const uint64_t last = b.grid(b.cyc + kLat, 0, 1, 0, 0, 0.0, 4, 0);
      b.cfg(last - 1 + d, false, 0);
      b.run(120);
      b.settle(400);
    }
    end("lead_gap", f0);
  }
  if (want("rst_csr")) {
    // the reset term (WA re:WI-113 (6); removed, WA re:WI-114): CSR reads in the first cycles after reset.
    // From a closed gate at hysteresis 1, a reset of 6 cycles, then STATUS
    // (idle: the quiesced flop), an own word and CG_CTRL's write, the first
    // csr_valid k = 1..6 cycles after rst_n rises
    auto f0 = begin("rst_csr");
    for (unsigned k = 1; k <= 6; ++k) {
      boot();
      b.run(20);
      b.resetEnv();
      for (unsigned j = 0; j < 6; ++j) b.step(true);
      b.csrAfterRst = int(k);
      unsigned got = 0;
      b.csr(0x08, 0, false, [&got](uint32_t, bool) { ++got; });   // STATUS
      b.csr(findWord("KILL_LIMIT")->offset, 0, false, [&got](uint32_t, bool) { ++got; });
      b.csrCg();
      b.noNew = true;
      b.load = 0.2;
      b.csrDrain();
      b.csrAfterRst = 4;
      if (got != 2) b.fail("rst_csr", "k " + std::to_string(k) + ": " + std::to_string(got) + " of 2 reads answered");
      b.run(60);
      b.settle(800);
    }
    end("rst_csr", f0);
  }
  if (want("le_late")) {
    auto f0 = begin("le_late");
    boot();
    b.quiet = true;
    b.le = false;
    b.cfg(b.cyc + kLat, false, 0);
    b.run(10);
    b.grid(b.cyc + kLat, 40, 2, 4, 2, 0.0);
    b.run(60);
    b.le = true;
    b.cfg(b.cyc + kLat, false, 0);
    b.run(60);
    b.quiet = false;
    b.load = 0.3;
    b.noNew = true;
    b.settle();
    end("le_late", f0);
  }
  if (want("mc_slow")) {
    auto f0 = begin("mc_slow");
    boot();
    b.quiet = true;
    b.ackLong = 60;
    b.cfg(b.cyc + kLat, true, 0xff);   // the machine check's tag
    b.run(150);
    end("mc_slow", f0);
  }
  if (want("rst_msg")) {
    auto f0 = begin("rst_msg");
    for (unsigned k = 1; k <= 10; ++k) {
      // a reset of 6 cycles; the first cfg k cycles after its release and a
      // grid's first beat a cycle on, each valid's wake 4 cycles ahead (in reset for small k)
      b.resetEnv();
      const uint64_t rel = b.cyc + 6;
      b.quiet = true;
      b.cfg(rel + k, false, 0);
      b.grid(rel + k + 1, 8, 1, 0, 0, 0.0);
      for (unsigned j = 0; j < 6; ++j) b.step(true);
      b.csrCg();
      b.quiet = false;
      b.load = 0.2;
      b.noNew = true;
      b.run(60);
      b.settle(800);
    }
    end("rst_msg", f0);
  }
  if (want("counters")) {
    auto f0 = begin("counters");
    b.doReset();
    b.load = 0.8;
    b.run(1500);
    b.noNew = true;
    b.settle(4000);
    b.quiet = true;
    b.run(30);
    // every outside counter word through the header, against its owner's register
    b.csrWakeLead = 3;   // each handover inside a wake's hold (see csr_asleep)
    for (unsigned i = 0; i < 16; ++i) {
      const unsigned off = 0x40 + 4 * i;
      uint32_t want = i == 0 ? b.B.ctxCnt(0) : i <= 6 ? b.B.admCnt(i - 1) : b.B.ctxCnt(i - 6);
      b.csr(off, 0, false, [&b, off, want](uint32_t d, bool err) {
        if (err || d != want) {
          char s[96];
          std::snprintf(s, sizeof s, "word 0x%02x read %08x err %d, its owner's counter %08x", off, d, err, want);
          b.fail("counter", s);
        }
      });
      b.run(40);
      ++b.checks;
    }
    b.csrWakeLead = b.csrWakeAll ? 3 : -1;
    end("counters", f0);
  }
  // random segments: a burst, then quiet until RAU sleeps
  if (want("random")) {
    auto f0 = begin("random");
    for (unsigned s = 0; s < segs; ++s) {
      b.seg = "random " + std::to_string(s);
      b.doReset();
      b.load = std::array<double, 4>{0.2, 0.5, 1.0, 1.5}[b.pick(4)];
      b.allowFault = b.p(0.15);
      const bool mc = b.p(0.08);
      for (unsigned ph = 0; ph < 3 + b.pick(4); ++ph) {
        b.noNew = b.faultSeen;
        b.run(300 + b.pick(1500));
        if (mc && ph == 1) b.cfg(b.cyc + kLat, true, 0xff), b.noNew = true;
        // an idle stretch: no new work; what is in flight drains; RAU sleeps
        b.noNew = true;
        b.settle(4000);
        b.run(50 + b.pick(300));
      }
    }
    end("random", f0);
  }

  const double frac = b.total ? double(b.closed) / double(b.total) : 0;
  std::printf("rau_tb: cases:");
  for (auto &[n, f] : caseFails) std::printf(" %s=%s", n.c_str(), f ? "FAIL" : "ok");
  std::printf("\nrau_tb: gate closed %llu of %llu cycles (%.1f%%); closed runs:", (unsigned long long)b.closed,
              (unsigned long long)b.total, 100 * frac);
  for (auto &[k, v] : b.runHist) std::printf(" %u+:%llu", k, (unsigned long long)v);
  std::printf("\nrau_tb: reopens by path:");
  static const char *rn[10] = {"status", "drained", "mig_done", "miu_ready", "syu_ready", "cfg", "grid", "zero_done", "csr", "reset"};
  for (unsigned k = 0; k < 10; ++k) std::printf(" %s:%llu", rn[k], (unsigned long long)b.reopen[k]);
  std::printf(" other:%llu; credits landing closed: %llu\n", (unsigned long long)b.reopenOther, (unsigned long long)b.crClosed);
  std::printf("rau_tb: mig commands for a masked warp after kill_valid: %llu (each a mig_in_kill failure; WA re:WI-113 (4))\n", (unsigned long long)b.migInKill);
  std::printf("rau_tb: lead lag (capture to taker level): max %u over %llu leads taken over, %llu with no taker in %u;",
              b.maxLag, (unsigned long long)b.leadsCaught, (unsigned long long)b.noTake, kLagWin);
  for (auto &[k, v] : b.lagHist) std::printf(" %u:%llu", k, (unsigned long long)v);
  std::printf("\n");
  std::printf("rau_tb: rst_n low: %llu cycles uncompared (permanent, WA re:WI-113 (3)); wake_post_reset: %llu checks in the %llu cycles from rst_n's rise\n",
              (unsigned long long)b.knownSkips, (unsigned long long)b.wakeChecks, (unsigned long long)kWakeWin);
  std::printf("rau_tb: seed %llu, %llu cycles, %llu checks, %llu failures, %s\n", (unsigned long long)seed,
              (unsigned long long)b.cyc, (unsigned long long)b.checks, (unsigned long long)b.fails, b.fails ? ": FAIL" : ": PASS");
  return b.fails ? 1 : 0;
}
