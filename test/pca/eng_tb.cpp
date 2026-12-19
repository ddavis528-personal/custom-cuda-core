// pca_eng's bench (rtl/pca/pca_eng.sv) under Verilator, assertions on.
//
// pca_eng is built a step at a time (docs/pca-rtl-partition.md, section 6);
// this bench grows with it. Steps 1 and 2, the demotion's write side and
// the restore's read side, are held to the PCA model under Config::rx (R1's
// receive stage) and COMB's credit loop, cycle by cycle:
//   - each SRAM write the model makes in t (its WRITE event, at the write's
//     ce), the RTL makes in t: ce and we on its bank's 8 instances and on no
//     other, its address (bank L mod 2; {place, row[3:1]}, row 16 at
//     248 + place / 2), and each instance's word the slice's data with its
//     (137,128) check bits (sim/skel/secded.h, bit for bit the RTL's);
//   - each SRAM read the model makes in t (its READ event), the RTL makes in
//     t: ce without we on its bank's 8 instances, at its address;
//   - no access in any other cycle;
//   - ccv_rcu_pca_mig's credit in t+1 for each write in t, and in no other;
//   - each row the model sends on ccv_pca_rcu_mig in t, the RTL's valid in
//     t and its payload (warp, row, the corrected data) in t+1 (cr_src,
//     FLOPPED 0); no valid in any other cycle;
//   - each divergence state the model sends on ccv_pca_fet_mig in t, the
//     same, its payload the RF's word for the restore's place;
//   - each slice's ECC event the model records at s+4 (corrected, or ue),
//     in ccv_common_err's form: the lead of the read's bank (ecl) in s+4,
//     and in s+5 (output flops) the flag of that bank's instance of the
//     slice (ecv), its ue (ecu), the read's address (eca) and a syndrome
//     of the error's weight (ecs: odd for one bit, even and nonzero for
//     two); no flag elsewhere, a lead only at the s+4 of a read of its
//     bank, and a flag only the cycle after its bank's lead.
// The SRAMs and the RFs are the macros' behaviour, driven by the RTL's own
// ports: an SRAM read's word from two cycles on, held; an RF read's from
// the next cycle on, held; the flips the model injects into a write (its X
// records, data bit b % 128 of slice b / 128) stored with the word.
// ccv_fet_pca_mig's states land as the model's do, in FA-8's beats (its G
// records, one a beat, the lead the cycle before; the payload the warp, the
// beat's index and its 212-bit slice of the state the D names, else of
// zeros); pca_eng's own landing (the merged pca_div, PI-28 ruling A) is
// checked the cycle after, a beat at a time: the RF write (div_we, its
// place, the RF the index names and the word) for each beat of a state
// whose last beat has a D, the drop for each beat of one with none, the
// credit (fdcr) for either, none elsewhere; the open set's bit clear after
// a write's last beat. A state FET cut at a kill's mask (a beat 0 before
// its last beat) is checked for its credits and index only. ccv_pca_rcu_mig's
// credits land as the model's do (its L records, on the wire the cycle
// before the model counts them, COMB); ccv_pca_fet_mig's beats (F records)
// against the state each carries, the credit back the cycle after each
// send, as the model's FET never makes a beat wait.
//
// Step 3b-1, the done channel: each done the model sends on pca_rau_done
// (its O records, under Config::r11), the RTL's valid in t and its payload
// (warp, dir, ue) in t+1, none elsewhere. div_in (div_dinv, div_dinw,
// inside pca_eng) is checked at D.t+2 (R7), unless the warp's kill mask
// lands at D.t+1; RAU's done credit comes back the cycle after each valid.
//
// Step 3b-2, ccv_pca_cru_err: each send the model makes (its Q records), the
// RTL's valid in t and its payload (ue, ce_alert, warp) in t+1, none
// elsewhere; ce_alert's level (A records) on cea a cycle ahead of the model
// cycle that reads it, as the done's decision is; CRU's credit back the
// cycle after each valid.
//
// Runs:
//   --trace F   F from sim/pca's pca-test --row-trace: the model's own runs,
//               each landing at its cycle, its accesses and sends expected.
//   --cg S V    one scenario for check-cg (idle, medium, high), VCD to V.
//   --gate H    with --trace: behind a mirror of ccv_common_clk at
//               hysteresis H, quiesced on pca_eng's qsc_cp03h. An input
//               other than kill_valid on a closed edge fails (lost).
//   --cr-lag N  with --trace: RAU's and CRU's credits back N cycles later
//               than the cycle after each valid; FET's at most 1 later.
//   --rtl-inj   with --trace, not --gate: the model's flips (X records) made
//               by pca_eng's own injection (ccv_common_err's INJECT, its
//               igo_cp01h and ito_cp01h) instead of the macro's array: igo
//               names the write's instance two cycles ahead of it, ito
//               holds two the cycle after; each X must be data bit 0, or 0
//               and 1, of one slice. The write's data carry the flips, its
//               check bits the clean word's.
//   --control ahead  with --trace: a state's five beats for a warp with no
//               open demotion land from model cycle 2 (E14 broken):
//               eng_div_e14 must fire.
// Prints "pca_eng: ..., N checks, M mismatches: PASS|FAIL".
#include <array>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <fstream>
#include <map>
#include <memory>
#include <random>
#include <set>
#include <sstream>
#include <string>
#include <vector>

#include "Vpca_eng.h"
#include "Vpca_eng___024root.h"
#include "Vpca_eng_ccv_common_sram_1rw__pi1.h"
#include "ccv_params.h"
#include "secded.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

namespace {

constexpr unsigned kNW = 32, kRows = 17, kPlaces = 31, kDepth = 4;
constexpr unsigned kLanes = 32, kK = 128, kR = 9, kSW = kK + kR, kNSL = 8, kAW = 9;
constexpr unsigned kWRP = 5 + 5 + 1024;   // ccv_rcu_pca_mig_t: warp, row, data
constexpr unsigned kNI = 2 * kNSL, kWords = 17, kWW = 5;
// FA-8's beats (TI-917): a beat's word, its index, the state's beats (an
// RF each in pca_eng), the state, and a beat's payload {warp, index, word}.
constexpr unsigned kRFW = ccv::kWMigBeat, kWBI = ccv::kWFetMigBeatIdx, kNRF = ccv::prov::kFetMigBeats;
constexpr unsigned kWState = ccv::prov::kWFetMigState, kWD = kWW + kWBI + kRFW;
static_assert(kWD == 220 && kWState <= kNRF * kRFW, "a beat's payload is 220 bits; the state fits its beats");

int g_argc;
char **g_argv;
unsigned g_hyst = 0;   // --gate H: ccv_common_clk's hysteresis; 0 off
unsigned g_crlag = 0;  // --cr-lag N: RAU's and CRU's credits back N cycles later, FET's at most kFetLagMax
// FET's credit on ccv_pca_fet_mig comes back at most this much later: the
// model's FET never makes a beat wait (pca_test's Bench), and pca_eng's
// five beats on a depth of 4 go one a cycle only if beat 0's credit is
// back (its flop, focr_q) by beat 4's go: the cycle after the valid, or one
// more.
constexpr unsigned kFetLagMax = 1;
bool g_rtlinj = false;  // --rtl-inj: the flips through pca_eng's own injection
constexpr uint64_t kQscLag = 2;   // qsc_cp03h's cycles to rise once the model idles

using Row = std::array<uint32_t, kLanes>;
struct RowMsg { unsigned w = 0, row = 0; Row d{}; };
struct Cmd { unsigned w = 0, dir = 0, place = 0; };
using Word = std::array<uint32_t, (kSW + 31) / 32>;        // an SRAM instance's word
using Bits = std::array<uint32_t, (kNRF * kRFW + 31) / 32>;   // the RFs' word, 1,060 bits
using Beat = std::array<uint32_t, (kWD + 31) / 32>;      // a beat's payload, 220 bits
struct Land {
  bool row = false, cmd = false, fv = false;   // fv: a divergence state (G), its lead
  RowMsg r;
  Cmd c;
  Beat fp{};                                   // the beat's payload (fdp_cp01h)
};
struct Write { unsigned w, row, place; };
struct DivW { unsigned w, place; Bits d; };   // a D record: the state written
// A beat of ccv_fet_pca_mig landing (G): its state's outcome as the model
// has it at the last beat: written (a D), dropped, or cut (FET stopped at a
// mask before the last beat: the beats landed are credited, their
// write or drop left to the RTL, the RF never made valid).
enum class Out { write, drop, cut };
struct DivB { unsigned w, beat; Out o; unsigned place; Bits d; };
std::string g_ctl;   // --control

/// The divergence state: the model's state's low 1,051 bits (FA-8).
Bits stateBits(const std::array<uint64_t, kWords> &d) {
  Bits b{};
  for (unsigned i = 0; i < kWState; ++i)
    if (d[i / 64] >> (i % 64) & 1u) b[i / 32] |= 1u << (i % 32);
  return b;
}
/// Beat i of a state (ccv_fet_mig_beat_t): warp_id in the top 5 bits, the
/// beat's index under it, then state bits 212i + 211 .. 212i.
Beat beatOf(unsigned w, unsigned i, const Bits &st) {
  Beat b{};
  for (unsigned k = 0; k < kRFW; ++k) {
    const unsigned x = i * kRFW + k;
    if (st[x / 32] >> (x % 32) & 1u) b[k / 32] |= 1u << (k % 32);
  }
  for (unsigned k = 0; k < kWBI; ++k)
    if (i >> k & 1u) b[(kRFW + k) / 32] |= 1u << ((kRFW + k) % 32);
  for (unsigned k = 0; k < kWW; ++k)
    if (w >> k & 1u) b[(kWD - kWW + k) / 32] |= 1u << ((kWD - kWW + k) % 32);
  return b;
}
unsigned sramAddr(unsigned p, unsigned r) { return r == 16 ? 248 + (p >> 1) : (p << 3) | (r >> 1); }

unsigned rowIndex(unsigned place, unsigned row) { return place * kRows + row; }

// Verilator's wide port: 32-bit words, LSB first.
template <size_t N> void setBits(VlWide<N> &v, unsigned lsb, unsigned width, uint64_t x) {
  for (unsigned i = 0; i < width; ++i) {
    const unsigned b = lsb + i;
    if (x >> i & 1u) v[b / 32] |= 1u << (b % 32);
    else v[b / 32] &= ~(1u << (b % 32));
  }
}
template <size_t N> uint64_t getBits(const VlWide<N> &v, unsigned lsb, unsigned width) {
  uint64_t x = 0;
  for (unsigned i = 0; i < width; ++i) {
    const unsigned b = lsb + i;
    x |= uint64_t(v[b / 32] >> (b % 32) & 1u) << i;
  }
  return x;
}

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vpca_eng> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  ccv::skel::Secded ecc{kK};
  uint64_t ts = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  unsigned nsnd = 0, nfs = 0, nce = 0, nue = 0;   // sends, states and ECC events checked
  int64_t t0 = -1;                      // the model's cycle 0
  std::mt19937 noise{0x3e1u};
  bool quiet_inputs = false;            // cg: a payload holds still with no message
  std::map<uint64_t, Write> wr;         // expected writes by model cycle
  std::set<uint64_t> cr;                // expected credits by model cycle
  std::map<uint64_t, Row> data;         // a write's row by model cycle
  std::map<uint64_t, Write> rd;         // expected reads by model cycle
  std::map<uint64_t, RowMsg> snd;       // expected ccv_pca_rcu_mig sends
  std::map<uint64_t, Beat> fsnd;        // expected ccv_pca_fet_mig beats, their payload
  std::map<uint64_t, std::pair<unsigned, unsigned>> ev;   // ECC events at s+4: ce, ue masks
  std::map<uint64_t, std::pair<unsigned, unsigned>> rdi;  // a read's s+4: its bank, address
  unsigned ecl_last = 0;                // the RTL's ECC leads last cycle
  std::set<uint64_t> mcr;               // model cycles a ccv_pca_rcu_mig credit is counted
  std::map<uint64_t, std::vector<unsigned>> flips;   // a write's injected flips
  // --rtl-inj: the flips as pca_eng's injection makes them, by the write's
  // model cycle: the instance (bank * kNSL + slice) and two bits, else one.
  bool rtl_inj = false;
  std::map<uint64_t, std::pair<unsigned, bool>> rinj;
  // ccv_fet_pca_mig's beats landing by model cycle (G), with their
  // state's outcome; the states written (D: warp, place, word), by the
  // last beat's cycle, read only while the trace is parsed; the counts of
  // each outcome checked (states written, dropped, cut).
  std::map<uint64_t, DivB> dg;
  std::map<uint64_t, DivW> rfw;
  std::multimap<uint64_t, unsigned> dcmd;   // direction-0 commands: landing, warp
  unsigned nrfw = 0, ndd = 0, ndin = 0, ncut = 0;
  unsigned credits_seen = 0;
  // cg: RCU's side of ccv_pca_rcu_mig, a credit back cg_lat cycles after
  // each send, one a cycle, in order; and the restores whose row 16 went.
  unsigned cg_lat = 0, cg_rows16 = 0;
  std::set<uint64_t> cg_mcr;
  uint64_t cg_mcr_last = 0;
  bool cg_mov = false;
  // cg: the states' words are random. A write may take
  // a single-bit flip one time in cg_flip, but check-cg replays the trace
  // through the netlist with the macros' own view, fed only by pca_eng's
  // ports, and a flip put into a macro's array is behind them: the replay
  // would read the clean word and differ. So --cg runs with no flips (an
  // SRAM upset is rare in use), and the ECC paths are proved by the value
  // runs and fv_eng, not measured here.
  bool cg = false;
  unsigned cg_flip = 0;
  std::mt19937 cg_rng{11};
  // The macros, driven by the RTL's ports.
  std::array<std::array<Word, 264>, kNI> mem{};
  std::array<std::deque<std::pair<uint64_t, Word>>, kNI> rdq;   // reads issued: cycle, word
  std::array<Word, kNI> rdat{};
  // The SRAM macros inside pca_eng (MACRO-4, PI-28): the RTL's own arrays
  // hold the words, and a write's flips are put into the macro's array the
  // cycle after it lands, so the RTL reads what the model reads. The model's
  // words stay the reference: a macro's rdata must equal them.
  std::array<Vpca_eng_ccv_common_sram_1rw__pi1 *, kNI> mac{};
  std::vector<std::pair<std::pair<unsigned, unsigned>, Word>> inj;   // (instance, address), word
  std::array<bool, kNI> rd_seen{};
  Vpca_eng___024root &R() { return *dut->rootp; }
  // The credits the bench returns (FET's, RAU's done, CRU's), by RTL
  // cycle: the cycle after each valid, cr_lag cycles later under --cr-lag
  // (so a credit is the last thing home, as a slow receiver's is).
  unsigned cr_lag = 0;
  std::set<uint64_t> focr_at, docr_at, eocr_at;
  // Step 4: div_in by model cycle (its RF write's + 2, R7);
  // ccv_pca_rau_mig_done's dones expected, by the model cycle of the valid
  // ({warp, dir, ue}), the payload the cycle after; RAU's credit back the
  // cycle after each valid.
  std::map<uint64_t, unsigned> din;
  std::map<uint64_t, std::array<unsigned, 3>> dn, dn_pay;
  unsigned ndn = 0, ndr = 0, ndu = 0, cg_dones = 0;
  // ccv_pca_cru_err: ce_alert's level by model cycle from its change (A
  // records; on the wire the cycle before the model reads it, as the done's
  // decision is), the sends expected ({ue, ce_alert, warp}, Q records), the
  // payload the cycle after, CRU's credit back the cycle after each valid.
  std::map<uint64_t, bool> alv;
  std::map<uint64_t, std::array<unsigned, 3>> eq, eq_pay;
  unsigned neq = 0, neu = 0;
  // The kill (PI-26): kill_valid on the wire in model cycle K (kv_cp00h),
  // its mask the cycle after (km_cp00h), noise otherwise (held under
  // --gate, as RAU holds it to the next kill). kill_epoch (ke_cp00h) is
  // RAU's, held from K+1 to the next kill's: the bench's own count, 0 from
  // reset, the first kill 1 (the model's epochs are its own). kill_ack is
  // low from K+2 (the cycle after the entry flop kvi takes kill_valid)
  // until a Y record's cycle, then high with that kill's epoch, until the
  // next kill's.
  std::map<uint64_t, std::pair<uint32_t, unsigned>> kills;   // K -> {mask, the bench's epoch}
  unsigned ke = 0;
  uint32_t km = 0;
  // --gate H: ccv_common_clk's mirror (rtl/common/ccv_common_clk.sv): its
  // flops of the reset and the quiescent level (pca_eng's qsc_cp03h), the
  // hysteresis count and the wake's hold. A gated cycle skips the RTL's
  // posedge. A kill_valid on a gated cycle is taken the cycle after from
  // its epoch (kd): its ack expectations move a cycle on (lateKill).
  bool gate = false;
  unsigned hyst = 1;
  bool g_rnq = false, g_qq = false, g_full = false;
  unsigned g_run = 0, g_hold = 0;
  uint64_t gated = 0, gkills = 0;
  std::set<uint64_t> glate;   // model cycles of the kills taken late
  std::vector<std::pair<uint64_t, uint64_t>> gruns;   // gated runs: first model cycle, length
  // By model cycle: qsc_cp03h (bit 0) and RAU's wake cw_cp00h (bit 1).
  std::vector<uint8_t> qv;
  void lateKill(uint64_t k) {
    // kill_ack low from K+3, not K+2; its Y (the next high) a cycle on.
    auto lo = ackv.find(k + 2);
    if (lo == ackv.end() || lo->second.first) return;
    const auto v = lo->second;
    ackv.erase(lo);
    auto hi = ackv.upper_bound(k + 2);
    if (hi != ackv.end() && hi->second.first) {
      const auto y = *hi;
      ackv.erase(hi);
      ackv.emplace(y.first + 1, y.second);
    }
    ackv.emplace(k + 3, v);
  }
  std::map<uint64_t, std::pair<bool, unsigned>> ackv;   // model cycle -> {level, epoch}
  unsigned nkill = 0, nack = 0, ndrop = 0;
  // WA's ruling on the kill's entry flops, (1): no killed warp's row lands
  // after its ack. From the ports alone: the rows sent on pca_rcu_mig and
  // not yet credited (RCU's credit is the landing), in order, each its warp
  // (-1 until its payload, a cycle after the valid); the union of the masks
  // since the last ack. At each ack (a rise, or a new epoch) no row in
  // flight may be the union's, and the union is dead from then: a send of
  // a dead warp fails until a direction-0 command for it lands. kf_acks
  // counts the acks checked with a union, kf_late the union's rows sent
  // after a mask and home before its ack, kf_pre the machine check's
  // preempts (an all-ones kill_valid while a kill pends, (2)).
  std::deque<int> kf_q;
  bool kf_pay = false, kf_clk = false, kf_ack = false, kf_pend = false;
  unsigned kf_ep = 0, kf_acks = 0, kf_late = 0, kf_pre = 0;
  uint32_t kf_u = 0, kf_dead = 0;
  void killFlight(int64_t mt, const Land &land, bool rst) {
    if (rst) {
      kf_q.clear(); kf_pay = kf_ack = kf_pend = false; kf_u = kf_dead = 0;
      return;
    }
    if (kf_pay && kf_clk) {
      const int w = int(getBits(dut->mop_cp03h, 1029, 5));
      for (auto &e : kf_q)
        if (e < 0) { e = w; break; }
      if (kf_dead >> w & 1u) {
        std::fprintf(stderr, "pca_eng: cycle %llu (t %lld): a row of warp %d sent after its kill's ack\n",
                     (unsigned long long)cyc, (long long)mt, w);
        ++fails;
      }
      kf_late += kf_u >> w & 1u;
      kf_pay = false;
    }
    if (kf_clk && dut->mov_cp03h) {
      kf_q.push_back(-1);
      kf_pay = true;
    }
    if (dut->mocr_cp01h && !kf_q.empty()) kf_q.pop_front();
    const bool ack = dut->kill_ack_cp03h;
    const unsigned ep = dut->kill_ack_epoch_cp03h;
    if (ack && (!kf_ack || ep != kf_ep)) {
      for (const int w : kf_q)
        if (w >= 0 && (kf_u >> w & 1u)) {
          std::fprintf(stderr, "pca_eng: cycle %llu (t %lld): a row of killed warp %d in flight at the ack\n",
                       (unsigned long long)cyc, (long long)mt, w);
          ++fails;
        }
      kf_acks += kf_u != 0;
      kf_dead |= kf_u;
      kf_u = 0;
      kf_pend = false;
    }
    kf_ack = ack;
    kf_ep = ep;
    // A kill counts from its entry flop (K+1), after this cycle's ack: an
    // ack at K+1 is still the older kill's, and a preempt is a kill whose
    // entry finds the older one unacked.
    if (auto ki = mt >= 1 ? kills.find(uint64_t(mt - 1)) : kills.end(); !cg && ki != kills.end()) {
      kf_pre += kf_pend && ki->second.first == ~0u;
      kf_pend = true;
      kf_u |= ki->second.first;
    }
    if (land.cmd && land.c.dir == 0) kf_dead &= ~(1u << land.c.w);
  }
  std::pair<bool, unsigned> ackAt(uint64_t m) const {
    auto it = ackv.upper_bound(m);
    return it == ackv.begin() ? std::pair<bool, unsigned>{false, 0} : std::prev(it)->second;
  }
  bool alertAt(int64_t m) const {
    if (m < 0) return false;
    auto it = alv.upper_bound(uint64_t(m));
    return it == alv.begin() ? false : std::prev(it)->second;
  }
  // Checks a cycle late: a send's payload, the ECC event flops.
  std::map<uint64_t, RowMsg> snd_pay;
  std::map<uint64_t, Beat> fsnd_pay;
  // The wakes (pca-spec, Wakes). RAU's wake to PCA (rau_pca_mig's), by RTL
  // cycle; and each of pca_rcu_mig's, pca_fet_mig's, pca_rau_mig_done's
  // and pca_cru_err's receivers as
  // ccv_common_clk keeps it when it is always quiesced: gated in cycle T
  // when its channel's wake came in none of T - 6 to T - 1 (a wake in T
  // opens T + 1 through T + kWakeLat + 2), with ccv_common_chk_wake's
  // obligation on top, kept here bit for bit. A valid while the
  // obligation is owed is a mismatch. From the cycle after reset, as if
  // the reset had woken every receiver.
  static constexpr unsigned kLat = ccv::kWakeLat, kOpen = ccv::kWakeLat + 2;
  std::set<uint64_t> cw;
  struct Rx {
    uint64_t last = 0;   // the latest wake's cycle
    bool gated_q = false, owed_q = false, woken_q = false;
    unsigned age_q = 0, run_q = kLat;
  };
  std::array<Rx, 4> rx{};
  bool rx_on = false;
  // ccv_rau_pca_mig's credit: the lead valid of the last clocked edge.
  bool ccr_want = false;
  unsigned nwk = 0;   // valids checked against their channel's wake
  unsigned nlapse = 0;   // RAU wake cycles that lapsed with no command
  void wakeChk(Rx &r, bool wake, bool valid, const char *what) {
    const bool gated = cyc >= r.last + kOpen + 1;
    const bool sleep_start = gated && !r.gated_q;
    const bool answered = (r.woken_q && r.age_q >= kLat) || r.run_q >= kLat;
    const bool owed = sleep_start || (r.owed_q && !answered);
    const bool woken_d = sleep_start ? wake : owed && (r.woken_q || wake);
    const bool first = wake && (sleep_start || (owed && !r.woken_q));
    const unsigned age_d = first ? 1 : (r.woken_q && r.age_q != kLat) ? r.age_q + 1 : r.age_q;
    if (valid) {
      chk(what, owed, 0);
      ++nwk;
    }
    r.gated_q = gated;
    r.owed_q = owed;
    r.woken_q = woken_d;
    r.age_q = woken_d ? age_d : 0;
    r.run_q = gated ? 0 : std::min(r.run_q + 1, kLat);
    if (wake) r.last = cyc;
  }
  // RAU's wake for a command whose lead is in RTL cycle c, the previous
  // command's in p: a level from 4 to 10 cycles ahead held through c (the
  // trio's wake, RAU tab, Wake; re:PI-24, WA rev 174). Between p and that
  // level, one time in four, a level that lapses with no command (a kill
  // or P took the warp), 1 to 6 cycles long.
  void wakeFor(uint64_t c, uint64_t p, std::mt19937 &g) {
    const uint64_t lead = 4 + g() % 7;
    const uint64_t s = std::max(c >= lead ? c - lead : 0, cyc);
    for (uint64_t x = s; x <= c; ++x) cw.insert(x);
    const uint64_t lo = std::max(p + 1, cyc), len = 1 + g() % 6;
    if (g() % 4 == 0 && lo + len + 1 < s) {
      const uint64_t at = lo + g() % (s - lo - len - 1);
      for (uint64_t x = at; x < at + len; ++x) { cw.insert(x); ++nlapse; }
    }
  }

  explicit Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vpca_eng>(ctx.get());
#define CCV_MAC(b, i) mac[(b) * kNSL + (i)] = R().__PVT__pca_eng__DOT__g_acg__BRA__##b##__KET____DOT__g_sram__BRA__##i##__KET____DOT__u_sram;
#define CCV_MACB(b) CCV_MAC(b, 0) CCV_MAC(b, 1) CCV_MAC(b, 2) CCV_MAC(b, 3) CCV_MAC(b, 4) CCV_MAC(b, 5) CCV_MAC(b, 6) CCV_MAC(b, 7)
    CCV_MACB(0) CCV_MACB(1)
#undef CCV_MACB
#undef CCV_MAC
    static_assert(kNI == 2 * 8, "the macro table names 2 banks of 8");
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
    if (vcd) vcd->dump(ts);
    ts += 5;
    ctx->timeInc(5);
  }
  void chk(const char *what, uint64_t got, uint64_t want) {
    ++checked;
    if (got != want && ++fails <= 20)
      std::fprintf(stderr, "pca_eng: cycle %llu (t %lld): %s %llx, want %llx\n", (unsigned long long)cyc,
                   (long long)(int64_t(cyc) - t0), what, (unsigned long long)got, (unsigned long long)want);
  }

  // One RTL cycle. lead: what lands in the next model cycle; land: now;
  // wake: ccv_common_clk's wake this cycle, besides RAU's (cw), under --gate.
  void step(const Land &lead, const Land &land, bool rst, bool wake = true) {
    dut->rst_n = !rst;
    dut->rv_cp00h = lead.row;
    dut->cv_cp00h = lead.cmd;
    dut->fv_cp00h = lead.fv;
    dut->cw_cp00h = !rst && cw.count(cyc);
    cw.erase(cyc);
    if (land.row) {
      for (unsigned l = 0; l < kLanes; ++l) dut->rp_cp01h[l] = land.r.d[l];
      setBits(dut->rp_cp01h, 1024, 5, land.r.row);
      setBits(dut->rp_cp01h, 1029, 5, land.r.w);
    } else if (!quiet_inputs) {
      for (unsigned i = 0; i < (kWRP + 31) / 32; ++i) dut->rp_cp01h[i] = noise();
    }
    if (land.fv) {
      for (unsigned i = 0; i < (kWD + 31) / 32; ++i) dut->fdp_cp01h[i] = land.fp[i];
      dut->fdp_cp01h[(kWD + 31) / 32 - 1] &= (1u << (kWD % 32)) - 1;
    } else if (!quiet_inputs) {
      for (unsigned i = 0; i < (kWD + 31) / 32; ++i) dut->fdp_cp01h[i] = noise();
    }
    if (land.cmd) dut->cp_cp01h = (land.c.w << 6) | (land.c.dir << 5) | land.c.place;
    else if (!quiet_inputs) dut->cp_cp01h = noise() & 0x7ff;
    macrosIn();
    const int64_t mt = t0 < 0 ? -1 : int64_t(cyc) - t0;   // this cycle's model cycle
    dut->mocr_cp01h = cg_lat ? cg_mcr.count(cyc) != 0 : mt >= -1 && mcr.count(uint64_t(mt + 1));
    dut->focr_cp01h = focr_at.erase(cyc) != 0;
    dut->docr_cp01h = docr_at.erase(cyc) != 0;
    dut->eocr_cp01h = eocr_at.erase(cyc) != 0;
    dut->cea_cp01h = cg ? false : alertAt(mt + 1);
    // ccv_common_err's INJECT: inj_go a pulse two cycles ahead of the write
    // it flips, inj_two's level read the cycle after; free elsewhere.
    {
      const auto gi = rtl_inj && mt >= -2 ? rinj.find(uint64_t(mt + 2)) : rinj.end();
      const auto ti = rtl_inj && mt >= -1 ? rinj.find(uint64_t(mt + 1)) : rinj.end();
      dut->igo_cp01h = gi != rinj.end() ? 1u << gi->second.first : 0u;
      dut->ito_cp01h = ti != rinj.end() ? ti->second.second : quiet_inputs ? false : (noise() & 1u) != 0;
    }
    dut->kv_cp00h = !cg && mt >= 0 && kills.count(uint64_t(mt));
    if (rst) ke = km = 0;
    if (auto ki = mt >= 1 ? kills.find(uint64_t(mt - 1)) : kills.end(); !cg && ki != kills.end()) {
      km = ki->second.first;
      ke = ki->second.second;
      dut->km_cp00h = km;
    } else if (gate) {
      dut->km_cp00h = km;
    } else if (!quiet_inputs) {
      dut->km_cp00h = noise();
    }
    dut->ke_cp00h = ke;
    dut->pca_core_clk = 0;
    eval();
    macrosOut(mt);
    killFlight(mt, land, rst);
    if (!rst && !rx_on) {
      rx_on = true;
      for (auto &r : rx) r.last = cyc - 1;
    }
    if (rx_on) {
      wakeChk(rx[0], dut->mowk_cp03h, dut->mov_cp03h, "pca_rcu_mig wake lead");
      wakeChk(rx[1], dut->fowk_cp03h, dut->fov_cp03h, "pca_fet_mig wake lead");
      wakeChk(rx[2], dut->dowk_cp03h, dut->dov_cp03h, "pca_rau_mig_done wake lead");
      wakeChk(rx[3], dut->eowk_cp03h, dut->eov_cp03h, "pca_cru_err wake lead");
    }
    chk("rau_pca_mig credit", dut->ccr_cp01h, ccr_want);
    if (t0 >= 0 && int64_t(cyc) >= t0) check(uint64_t(int64_t(cyc) - t0));
    if (mt >= 0) {
      qv.resize(size_t(mt) + 1);
      qv[size_t(mt)] = uint8_t(dut->qsc_cp03h | dut->cw_cp00h << 1);
    }
    bool en = true;
    if (gate) {
      en = !(g_full && g_hold == 0) || !g_rnq;
      const bool wk = wake || dut->cw_cp00h;
      // The mirror's ungated flops.
      const bool mv = g_qq ? !g_full : g_run != 0;
      unsigned hold = wk ? 6 : g_hold - (g_hold != 0), run = g_run;
      bool full = g_full;
      if (mv) {
        run = g_qq ? g_run + !g_full : 0;
        full = g_qq && g_run + 1 >= hyst;
      }
      if (!g_rnq) { run = 0; full = false; hold = 0; }
      g_rnq = !rst;
      g_qq = dut->qsc_cp03h;
      g_run = run; g_full = full; g_hold = hold;
      if (!en) {
        ++gated;
        if (!gruns.empty() && gruns.back().first + gruns.back().second == uint64_t(mt)) ++gruns.back().second;
        else if (mt >= 0) gruns.emplace_back(uint64_t(mt), 1);
        // An input on a gated edge is lost: every one but kill_valid (its
        // epoch takes it a cycle late) has its wake or a quiesced level
        // that covers it, a credit by its sender's count not home.
        const struct { bool v; const char *n; } lost[] = {
          {dut->rv_cp00h != 0, "a row lead"}, {dut->cv_cp00h != 0, "a command lead"},
          {dut->fv_cp00h != 0, "a FET state lead"},
          {dut->mocr_cp01h != 0, "ccv_rcu_pca_mig's credit"}, {dut->focr_cp01h != 0, "ccv_fet_pca_mig's credit"},
          {dut->docr_cp01h != 0, "RAU's done credit"}, {dut->eocr_cp01h != 0, "CRU's credit"}};
        for (auto &l : lost)
          if (l.v) {
            std::fprintf(stderr, "pca_eng: cycle %llu (t %lld): %s on a gated edge\n", (unsigned long long)cyc,
                         (long long)mt, l.n);
            ++fails;
          }
        if (dut->kv_cp00h) {
          ++gkills;
          glate.insert(uint64_t(mt));
          lateKill(uint64_t(mt));
        }
      }
    }
    if (en) {
      ccr_want = dut->cv_cp00h != 0;
      dut->pca_core_clk = 1;
      eval();
    }
    kf_clk = en;
    ++cyc;
  }

  // The SRAMs' rdata (a read's word from two cycles on, held), before the
  // cycle's eval. The RFs are the RTL's own (rtl/macro's behavioural view).
  void macrosIn() {
    for (unsigned i = 0; i < kNI; ++i) {
      while (!rdq[i].empty() && rdq[i].front().first + 2 <= cyc) {
        rdat[i] = rdq[i].front().second;
        rd_seen[i] = true;
        rdq[i].pop_front();
      }
    }
    for (const auto &e : inj)
      for (unsigned l = 0; l < Word().size(); ++l) mac[e.first.first]->mem_q[e.first.second][l] = e.second[l];
    inj.clear();
  }
  // The cycle's accesses, after its eval: a write stores its word with the
  // model's flips for it; a read queues its word.
  void macrosOut(int64_t mt) {
    for (unsigned i = 0; i < kNI; ++i) {
      if (!rd_seen[i]) continue;
      bool same = true;
      for (unsigned b = 0; b < kSW; b += 32)
        same = same && getBits(R().pca_eng__DOT__srd_cp01h, i * kSW + b, std::min(32u, kSW - b)) == rdat[i][b / 32];
      chk("sram rdata vs model", same, 1);
    }
    if (dut->fov_cp03h) focr_at.insert(cyc + 1 + std::min(cr_lag, kFetLagMax));
    if (dut->dov_cp03h) docr_at.insert(cyc + 1 + cr_lag);
    if (dut->eov_cp03h) eocr_at.insert(cyc + 1 + cr_lag);
    cg_dones += dut->dov_cp03h;
    if (cg_lat) {
      cg_mcr.erase(cyc);
      if (cg_mov && getBits(dut->mop_cp03h, 1024, 5) == kRows - 1) ++cg_rows16;
      cg_mov = dut->mov_cp03h;
      if (cg_mov) cg_mcr.insert(cg_mcr_last = std::max(cyc + cg_lat, cg_mcr_last + 1));
    }
    for (unsigned i = 0; i < kNI; ++i) {
      if (!(R().pca_eng__DOT__sce_cp02h >> i & 1u)) continue;
      const unsigned a = unsigned(getBits(R().pca_eng__DOT__sad_cp02h, i * kAW, kAW));
      if (a >= 264) continue;   // a bad address: the access check reports it
      if (R().pca_eng__DOT__swe_cp02h >> i & 1u) {
        Word w{};
        for (unsigned b = 0; b < kSW; b += 32) w[b / 32] = uint32_t(getBits(R().pca_eng__DOT__swd_cp02h, i * kSW + b, std::min(32u, kSW - b)));
        auto fi = mt >= 0 && !rtl_inj ? flips.find(uint64_t(mt)) : flips.end();
        if (fi != flips.end())
          for (unsigned x : fi->second)
            if (x / kK == i % kNSL) w[(x % kK) / 32] ^= 1u << (x % 32);
        if (cg && cg_flip && cg_rng() % cg_flip == 0) {
          const unsigned x = cg_rng() % kSW;
          w[x / 32] ^= 1u << (x % 32);
        }
        mem[i][a] = w;
        inj.push_back({{i, a}, w});
      } else {
        rdq[i].emplace_back(cyc, mem[i][a]);
      }
    }
  }

  void check(uint64_t t) {
    credits_seen += dut->rcr_cp03h;
    if (t0 < 0 || (!pending() && !check_all)) return;
    auto wi = wr.find(t);
    const bool we = wi != wr.end();
    unsigned bank = 0, addr = 0;
    if (we) {
      // The tab's bank, L mod 2; the address in PI's layout (pca_eng.sv).
      const unsigned p = wi->second.place, r = wi->second.row;
      bank = rowIndex(p, r) & 1u;
      addr = sramAddr(p, r);
    }
    auto ri = rd.find(t);
    uint32_t want_rce = 0;
    if (ri != rd.end()) {
      const unsigned p = ri->second.place, r = ri->second.row, rb = rowIndex(p, r) & 1u;
      want_rce = 0xffu << (8 * rb);
      for (unsigned i = 0; i < kNSL; ++i)
        chk("sram read addr", getBits(R().pca_eng__DOT__sad_cp02h, (rb * kNSL + i) * kAW, kAW), sramAddr(p, r));
      rdi[t + 4] = {rb, sramAddr(p, r)};
      rd.erase(ri);
    }
    const uint32_t want_ce = we ? (0xffu << (8 * bank)) : 0;
    chk("sram ce", R().pca_eng__DOT__sce_cp02h, want_ce | want_rce);
    chk("sram we", R().pca_eng__DOT__swe_cp02h, want_ce);
    if (we) {
      const Row &d = data.at(t);
      const auto ii = rinj.find(t);
      for (unsigned i = 0; i < kNSL; ++i) {
        const unsigned inst = bank * kNSL + i;
        // --rtl-inj: the instance's data bit 0, and 1 when two, flipped by
        // pca_eng; its check bits stay the clean word's.
        const uint32_t fm = ii != rinj.end() && ii->second.first == inst ? (ii->second.second ? 3u : 1u) : 0u;
        chk("sram addr", getBits(R().pca_eng__DOT__sad_cp02h, inst * kAW, kAW), addr);
        ccv::skel::Bits slice(kK);
        for (unsigned l = 0; l < 4; ++l) slice.set(32 * l, 32, d[4 * i + l]);
        bool same = true;
        for (unsigned l = 0; l < 4; ++l)
          same = same && getBits(R().pca_eng__DOT__swd_cp02h, inst * kSW + 32 * l, 32) == (d[4 * i + l] ^ (l == 0 ? fm : 0u));
        chk("sram wdata", same, 1);
        chk("sram check bits", getBits(R().pca_eng__DOT__swd_cp02h, inst * kSW + kK, kR), ecc.encode(slice));
      }
      wr.erase(wi);
      data.erase(t);
      if (ii != rinj.end()) rinj.erase(ii);
    }
    chk("rcu_pca_mig credit", dut->rcr_cp03h, cr.count(t));
    cr.erase(t);
    divChk(t);
    // A send's payload, the cycle after its valid.
    if (auto pi = snd_pay.find(t); pi != snd_pay.end()) {
      const RowMsg &m = pi->second;
      chk("pca_rcu_mig warp", getBits(dut->mop_cp03h, 1029, 5), m.w);
      chk("pca_rcu_mig row", getBits(dut->mop_cp03h, 1024, 5), m.row);
      for (unsigned l = 0; l < kLanes; ++l) chk("pca_rcu_mig data", dut->mop_cp03h[l], m.d[l]);
      snd_pay.erase(pi);
    }
    if (auto pi = fsnd_pay.find(t); pi != fsnd_pay.end()) {
      unsigned bad = 0;
      for (unsigned b = 0; b < kWD; ++b)
        bad += (dut->fop_cp03h[b / 32] >> (b % 32) & 1u) != (pi->second[b / 32] >> (b % 32) & 1u);
      chk("pca_fet_mig payload bits wrong", bad, 0);
      fsnd_pay.erase(pi);
    }
    chk("pca_rcu_mig valid", dut->mov_cp03h, snd.count(t));
    if (auto si = snd.find(t); si != snd.end()) {
      snd_pay[t + 1] = si->second;
      snd.erase(si);
      nsnd++;
    }
    chk("pca_fet_mig valid", dut->fov_cp03h, fsnd.count(t));
    if (auto fi = fsnd.find(t); fi != fsnd.end()) {
      fsnd_pay[t + 1] = fi->second;
      fsnd.erase(fi);
      nfs++;
    }
    // ccv_pca_rau_mig_done: the valid, then {warp, dir, ue} a cycle on.
    if (auto pi = dn_pay.find(t); pi != dn_pay.end()) {
      const unsigned got = dut->dop_cp03h, want = pi->second[0] << 2 | pi->second[1] << 1 | pi->second[2];
      chk("pca_rau_mig_done payload", got, want);
      dn_pay.erase(pi);
    }
    chk("pca_rau_mig_done valid", dut->dov_cp03h, dn.count(t));
    if (auto di = dn.find(t); di != dn.end()) {
      dn_pay[t + 1] = di->second;
      ndn++;
      ndr += di->second[1];
      ndu += di->second[2];
      dn.erase(di);
    }
    // ccv_pca_cru_err: the valid, then {ue, ce_alert, warp} a cycle on.
    if (auto pi = eq_pay.find(t); pi != eq_pay.end()) {
      const unsigned got = dut->eop_cp03h, want = pi->second[0] << 6 | pi->second[1] << 5 | pi->second[2];
      chk("pca_cru_err payload", got, want);
      eq_pay.erase(pi);
    }
    chk("pca_cru_err valid", dut->eov_cp03h, eq.count(t));
    if (auto ei = eq.find(t); ei != eq.end()) {
      eq_pay[t + 1] = ei->second;
      neq++;
      neu += ei->second[0];
      eq.erase(ei);
    }
    // kill_ack: low from a kill's mask, high from its Y, a level.
    {
      const auto a = ackAt(t);
      chk("kill_ack", dut->kill_ack_cp03h, a.first);
      if (a.first) chk("kill_ack_epoch", dut->kill_ack_epoch_cp03h, a.second);
      if (auto ai = ackv.find(t); ai != ackv.end()) (ai->second.first ? nack : nkill)++;
    }
    // The ECC events (ccv_common_err's form). The lead at s+4: a read of
    // its bank there, and the bank of every event there.
    const unsigned ecl = dut->ecl_cp03h;
    {
      auto li = rdi.find(t);
      const unsigned rbank = li == rdi.end() ? 2u : li->second.first;
      for (unsigned b = 0; b < 2; ++b)
        if (ecl >> b & 1u) chk("ecc lead without a read of its bank", rbank, b);
      auto ni = ev.find(t);
      if (ni != ev.end() && (ni->second.first | ni->second.second)) {
        chk("ecc event's read", li != rdi.end(), 1u);
        if (li != rdi.end()) chk("ecc event's lead", ecl >> li->second.first & 1u, 1u);
      }
    }
    // The payload, the cycle after s+4.
    auto ei = t ? ev.find(t - 1) : ev.end();
    const unsigned ce = ei == ev.end() ? 0 : ei->second.first, ue = ei == ev.end() ? 0 : ei->second.second;
    const unsigned ecv = dut->ecv_cp03h;
    chk("ecc flag without its bank's lead", ecv & ~((ecl_last & 1u ? 0xffu : 0u) | (ecl_last & 2u ? 0xff00u : 0u)), 0u);
    if (ce | ue) {
      auto li = rdi.find(t - 1);
      chk("ecc payload's read", li != rdi.end(), 1u);
      const unsigned rb = li == rdi.end() ? 0 : li->second.first;
      chk("ecc flag", ecv, (ce | ue) << (8 * rb));
      chk("ecc ue", dut->ecu_cp03h & (ce | ue), ue);
      if (li != rdi.end()) chk("ecc row", dut->eca_cp03h, li->second.second);
      for (unsigned i = 0; i < kNSL; ++i) {
        if (!((ce | ue) >> i & 1u)) continue;
        const unsigned syn = unsigned(getBits(dut->ecs_cp03h, i * 9, 9));
        chk("ecc syndrome nonzero", syn != 0, 1u);
        chk("ecc syndrome weight (odd: one bit)", unsigned(__builtin_popcount(syn) & 1), (ce >> i) & 1u);
      }
    } else {
      chk("ecc flag", ecv, 0u);
    }
    ecl_last = ecl;
    nce += ce != 0;
    nue += ue != 0;
    if (ei != ev.end()) ev.erase(ei);
    rdi.erase(rdi.begin(), rdi.lower_bound(t));
  }
  // The state landed at G = t - 1 (pca_eng's div_ section): the decision
  // and the credit at G+1; div_in at G+2 for a written warp, unless its
  // kill's mask landed in its entry flop kmi at G+1 (K = G-1, or G-2 for a
  // kill taken late under --gate); the open set's bit clear at G+2 after a
  // write, unless a new demotion of the warp landed about then.
  bool killedAt(unsigned w, uint64_t m) const {   // a mask for w in kmi in model cycle m
    for (uint64_t k : {m - 2, m - 3}) {
      if (k > m) continue;
      auto ki = kills.find(k);
      if (ki == kills.end() || !(ki->second.first >> w & 1u)) continue;
      if ((k == m - 2) != (glate.count(k) != 0)) return true;
    }
    return false;
  }
  void divChk(uint64_t t) {
    auto gi = t ? dg.find(t - 1) : dg.end();
    const bool cs = gi != dg.end();
    const DivB *g = cs ? &gi->second : nullptr;
    const bool we = cs && g->o == Out::write, cut = cs && g->o == Out::cut;
    // A cut state's beats: the RTL writes or drops each as its open set
    // says; FET stopped before the last, so the RF is never made valid.
    if (!cut) {
      chk("pca_eng div write", R().pca_eng__DOT__div_we_cp02h, we);
      chk("pca_eng div drop", R().pca_eng__DOT__div_drop_cp02h, cs && !we);
    }
    chk("fet_pca_mig credit", dut->fdcr_cp02h, cs);
    if (cs) chk("pca_eng div beat (one-hot)", R().pca_eng__DOT__div_bnh_cp02h, 1u << g->beat);
    const bool last = cs && g->beat == kNRF - 1;
    if (we) {
      chk("pca_eng div place", R().pca_eng__DOT__div_wa_cp02h, g->place);
      unsigned bad = 0;
      for (unsigned b = 0; b < kRFW; ++b) {
        const unsigned x = g->beat * kRFW + b;
        bad += (R().pca_eng__DOT__div_cd_cp02h[b / 32] >> (b % 32) & 1u) != (g->d[x / 32] >> (x % 32) & 1u);
      }
      chk("pca_eng div write beat bits wrong", bad, 0);
      if (last) {
        if (!killedAt(g->w, t)) din[t + 1] = g->w;
        ++nrfw;
      }
    } else if (cs && !cut && last) {
      ++ndd;
    }
    if (cs) dg.erase(gi);
    auto di = din.find(t);
    chk("pca_eng div_in", R().pca_eng__DOT__div_dinv_cp02h, di != din.end());
    if (di != din.end()) {
      chk("pca_eng div_in warp", R().pca_eng__DOT__div_dinw_cp02h, di->second);
      bool cmd = false;
      for (auto ci = dcmd.lower_bound(t >= 3 ? t - 3 : 0); ci != dcmd.end() && ci->first <= t; ++ci)
        cmd = cmd || ci->second == di->second;
      if (!cmd) chk("pca_eng div open set after the write", R().pca_eng__DOT__div_tv_cp02h >> di->second & 1u, 0);
      ++ndin;
      din.erase(di);
    }
  }
  bool pending() const {
    return !wr.empty() || !cr.empty() || !rd.empty() || !snd.empty() || !fsnd.empty() || !ev.empty() ||
           !snd_pay.empty() || !fsnd_pay.empty() || !dn.empty() || !dn_pay.empty() || !eq.empty() ||
           !eq_pay.empty() || !dg.empty() || !rfw.empty() || !din.empty();
  }
  bool check_all = true;
};

int finish(Bench &b, const char *what) {
  const bool ok = b.fails == 0 && b.checked > 0 && !b.pending();
  if (b.pending())
    std::fprintf(stderr, "pca_eng: never checked: %zu writes, %zu credits, %zu reads, %zu sends, %zu states, %zu events, %zu dones, %zu landings\n",
                 b.wr.size(), b.cr.size(), b.rd.size(), b.snd.size() + b.snd_pay.size(), b.fsnd.size() + b.fsnd_pay.size(),
                 b.ev.size(), b.dn.size() + b.dn_pay.size() + b.eq.size() + b.eq_pay.size(),
                 b.dg.size() + b.rfw.size() + b.din.size());
  std::printf("pca_eng: %s, %llu cycles, sends %u, states %u, ce %u, ue %u, wakes %u, lapses %u, dones %u, "
              "restore_dones %u, ue_dones %u, errs %u, ue_errs %u, kills %u, acks %u, dropped %u, kill_acks_checked %u, killed_rows_home %u, kill_preempts %u, rf_writes %u, div_drops %u, "
              "div_cuts %u, div_ins %u, %u checks, %u mismatches: %s\n",
              what, (unsigned long long)b.cyc, b.nsnd, b.nfs, b.nce, b.nue, b.nwk, b.nlapse, b.ndn, b.ndr, b.ndu, b.neq, b.neu,
              b.nkill, b.nack, b.ndrop, b.kf_acks, b.kf_late, b.kf_pre, b.nrfw, b.ndd, b.ncut, b.ndin, b.checked,
              b.fails, ok ? "PASS" : "FAIL");
  return ok ? 0 : 1;
}

void reset(Bench &b) {
  for (unsigned i = 0; i < 4; ++i) b.step(Land{}, Land{}, true);
  for (unsigned i = 0; i < 3; ++i) b.step(Land{}, Land{}, false);   // rst_n's stage, and settle
  b.t0 = int64_t(b.cyc) + 1;   // this RTL cycle carries model cycle 0's lead
}

int runTrace(const char *path, const char *vcd = nullptr) {
  std::ifstream f(path);
  if (!f) { std::fprintf(stderr, "pca_eng: no trace %s\n", path); return 2; }
  std::map<uint64_t, Land> at;
  Bench b(vcd);
  b.gate = g_hyst != 0;
  b.cr_lag = g_crlag;
  b.hyst = g_hyst;
  b.rtl_inj = g_rtlinj;
  std::string line;
  std::map<std::pair<unsigned, unsigned>, Row> rows;   // (warp, row) -> its data, the latest landed
  std::vector<std::tuple<uint64_t, unsigned, unsigned, unsigned>> writes;
  std::vector<std::tuple<uint64_t, unsigned, unsigned>> fsends;   // F: cycle, warp, beat
  std::vector<std::tuple<uint64_t, unsigned, Bits>> dstates;
  std::map<uint64_t, std::pair<unsigned, unsigned>> gs;   // G: payload cycle -> warp, beat
  std::map<uint64_t, bool> idle;   // the model's enable: off from t+1 (1), on again (0)
  uint64_t last = 0;
  while (std::getline(f, line)) {
    std::istringstream s(line);
    char k;
    unsigned long long t;
    s >> k >> t;
    if (k == 'R') {
      RowMsg r;
      s >> r.w >> r.row;
      for (auto &x : r.d) { unsigned long v; s >> std::hex >> v; x = uint32_t(v); }
      at[t].row = true;
      at[t].r = r;
    } else if (k == 'C') {
      Cmd c;
      s >> c.w >> c.dir >> c.place;
      if (at[t].cmd) { std::fprintf(stderr, "pca_eng: two commands landing at %llu\n", t); return 2; }
      at[t].cmd = true;
      at[t].c = c;
      if (c.dir == 0) b.dcmd.emplace(t, c.w);
    } else if (k == 'W') {
      unsigned w, row, p;
      s >> w >> row >> p;
      writes.emplace_back(t, w, row, p);
    } else if (k == 'B') {
      Write r;
      s >> r.w >> r.row >> r.place;
      if (b.rd.count(t)) { std::fprintf(stderr, "pca_eng: two reads at %llu\n", t); return 2; }
      b.rd[t] = r;
    } else if (k == 'S') {
      RowMsg m;
      s >> m.w >> m.row;
      for (auto &x : m.d) { unsigned long v; s >> std::hex >> v; x = uint32_t(v); }
      b.snd[t] = m;
    } else if (k == 'F') {
      unsigned w, bi;
      if (!(s >> w >> bi) || bi >= kNRF) { std::fprintf(stderr, "pca_eng: F at %llu: no beat (an old trace?)\n", t); return 2; }
      fsends.emplace_back(t, w, bi);
    } else if (k == 'E') {
      unsigned w, row, c;
      s >> w >> row >> c;
      (c & 1u ? b.ev[t].second : b.ev[t].first) |= 1u << (c >> 1);
    } else if (k == 'D') {
      unsigned w, p;
      s >> w >> p;
      std::array<uint64_t, kWords> d{};
      for (auto &x : d) { unsigned long long v; s >> std::hex >> v; x = v; }
      if (b.rfw.count(t)) { std::fprintf(stderr, "pca_eng: two states written at %llu\n", t); return 2; }
      b.rfw[t] = DivW{w, p, stateBits(d)};
      dstates.emplace_back(t, w, b.rfw[t].d);
    } else if (k == 'G') {
      // A beat's payload cycle (as R's): its lead the cycle before.
      unsigned w, bi;
      if (!(s >> w >> bi) || bi >= kNRF) { std::fprintf(stderr, "pca_eng: G at %llu: no beat (an old trace?)\n", t); return 2; }
      if (gs.count(t)) { std::fprintf(stderr, "pca_eng: two beats landing at %llu\n", t); return 2; }
      gs[t] = {w, bi};
    } else if (k == 'I') {
      unsigned v;
      s >> v;
      idle[t] = v != 0;
    } else if (k == 'O') {
      unsigned w, dir, ue;
      s >> w >> dir >> ue;
      if (b.dn.count(t)) { std::fprintf(stderr, "pca_eng: two dones at %llu\n", t); return 2; }
      b.dn[t] = {w, dir, ue};
    } else if (k == 'A') {
      unsigned l;
      s >> l;
      b.alv[t] = l != 0;
    } else if (k == 'Q') {
      unsigned ue, al, w;
      s >> ue >> al >> w;
      if (b.eq.count(t)) { std::fprintf(stderr, "pca_eng: two cru_err sends at %llu\n", t); return 2; }
      b.eq[t] = {ue, al, w};
    } else if (k == 'L') {
      b.mcr.insert(t);
    } else if (k == 'X') {
      unsigned x;
      while (s >> x) b.flips[t].push_back(x);
    } else if (k == 'K') {
      unsigned long m;
      unsigned e;
      s >> std::hex >> m >> std::dec >> e;
      b.kills[t] = {uint32_t(m), e & 3u};
      b.ackv[t + 2] = {false, 0};   // the ack flop clears on kvi (K+1)
    } else if (k == 'P') {
      b.cr.insert(t + 1);   // a dead row dropped from its slot: its credit back
      ++b.ndrop;
    } else if (k == 'Y') {
      unsigned e;
      s >> e;
      // A kill clears the ack flop from K+2 (its kvi at K+1): an older
      // kill's ack at K+1 still shows, one at K+2 or later never does.
      if (!b.ackv.count(t)) b.ackv[t] = {true, e & 3u};
    }
    last = std::max<uint64_t>(last, t);
  }
  // --control ahead: a state's five beats from model cycle 2 for a warp
  // with no command by then (E14 broken).
  if (g_ctl == "ahead") {
    unsigned w = 0;
    while (w < kNW && [&] { for (auto &[ct, cw] : b.dcmd) if (cw == w && ct <= 3 + kNRF) return true; return false; }()) ++w;
    for (unsigned i = 0; i < kNRF; ++i) {
      if (gs.count(2 + i) || b.rfw.count(2 + i)) { std::fprintf(stderr, "pca_eng: control ahead: cycle %u taken\n", 2 + i); return 2; }
      gs[2 + i] = {w, i};
    }
  }
  // The beats, a state at a time (FET never interleaves two): beat 0 opens
  // a state, each next beat its warp's and index's successor. A state
  // whose last beat landed is written where a D of its warp is in that
  // cycle, else dropped (the model's choice at the last beat); one FET
  // stopped at a kill's mask has no last beat: cut. A D anywhere else is a
  // trace error. Each beat's payload is its slice of the D's state, else
  // its warp and index over zeros.
  {
    std::vector<std::pair<uint64_t, unsigned>> cur;   // the open state's beats: cycle, warp
    auto close = [&](Out o, const DivW *d) {
      for (unsigned i = 0; i < cur.size(); ++i) {
        const auto [ct, cw] = cur[i];
        b.dg[ct] = DivB{cw, i, o, d ? d->place : 0, d ? d->d : Bits{}};
        at[ct].fv = true;
        at[ct].fp = beatOf(cw, i, b.dg[ct].d);
      }
      b.ncut += o == Out::cut;
      cur.clear();
    };
    for (auto &[t, wb] : gs) {
      const auto [w, bi] = wb;
      if (bi == 0 && !cur.empty()) close(Out::cut, nullptr);
      if (bi != cur.size() || (!cur.empty() && cur[0].second != w)) {
        std::fprintf(stderr, "pca_eng: warp %u's beat %u at %llu out of order\n", w, bi, (unsigned long long)t);
        return 2;
      }
      cur.emplace_back(t, w);
      if (bi == kNRF - 1) {
        auto di = b.rfw.find(t);
        const bool wr = di != b.rfw.end() && di->second.w == w;
        close(wr ? Out::write : Out::drop, wr ? &di->second : nullptr);
      }
    }
    if (!cur.empty()) close(Out::cut, nullptr);
    for (auto &[t, d] : b.rfw) {
      auto gi = b.dg.find(t);
      if (gi == b.dg.end() || gi->second.w != d.w || gi->second.o != Out::write) {
        std::fprintf(stderr, "pca_eng: warp %u's state written at %llu with no last beat\n", d.w, (unsigned long long)t);
        return 2;
      }
    }
    b.rfw.clear();
  }
  // kill_epoch: the bench's own, a count from 1; each Y record's ack is
  // the latest kill's whose entry flop (K+1) precedes it, whose model epoch
  // it must carry: an ack at K+1 is still the older kill's.
  {
    std::map<uint64_t, unsigned> me;   // K -> the model's epoch
    unsigned n = 0;
    for (auto &[k, v] : b.kills) {
      me[k] = v.second;
      v.second = ++n & 3u;
    }
    for (auto &[t, a] : b.ackv) {
      if (!a.first) continue;
      auto ki = b.kills.lower_bound(t - 1);
      if (ki == b.kills.begin()) { std::fprintf(stderr, "pca_eng: an ack at %llu with no kill\n", (unsigned long long)t); return 2; }
      --ki;
      if (me[ki->first] != a.second) {
        std::fprintf(stderr, "pca_eng: the ack at %llu carries epoch %u, its kill's (at %llu) is %u\n", (unsigned long long)t,
                     a.second, (unsigned long long)ki->first, me[ki->first]);
        return 2;
      }
      a.second = ki->second.second;
    }
  }
  // A state's payload is its warp's latest write to the RF before its
  // beat 0's send; its beats follow, a beat's payload its slice of it.
  {
    std::map<unsigned, const Bits *> sending;   // warp -> its state on the way
    for (auto &[t, w, bi] : fsends) {
      if (bi == 0) {
        const Bits *p = nullptr;
        for (auto &[dt, dw, db] : dstates)
          if (dw == w && dt < t) p = &db;
        if (!p) { std::fprintf(stderr, "pca_eng: state of warp %u sent at %llu, never written\n", w, (unsigned long long)t); return 2; }
        sending[w] = p;
      }
      auto si = sending.find(w);
      if (si == sending.end()) { std::fprintf(stderr, "pca_eng: warp %u's beat %u sent at %llu with no beat 0\n", w, bi, (unsigned long long)t); return 2; }
      if (b.fsnd.count(t)) { std::fprintf(stderr, "pca_eng: two beats sent at %llu\n", (unsigned long long)t); return 2; }
      b.fsnd[t] = beatOf(w, bi, *si->second);
    }
  }
  // A write's data is its row's latest landing before it (a warp's rows
  // land once a demotion, in order).
  for (auto &[t, w, row, p] : writes) {
    const RowMsg *m = nullptr;
    for (auto it = at.begin(); it != at.end() && it->first < t; ++it)
      if (it->second.row && it->second.r.w == w && it->second.r.row == row) m = &it->second.r;
    if (!m) { std::fprintf(stderr, "pca_eng: write of warp %u row %u at %llu with no landing\n", w, row, (unsigned long long)t); return 2; }
    if (b.wr.count(t)) { std::fprintf(stderr, "pca_eng: two writes at %llu\n", (unsigned long long)t); return 2; }
    b.wr[t] = Write{w, row, p};
    b.data[t] = m->d;
    b.cr.insert(t + 1);
  }
  // Bin with_cmd (WA re:PI-23 (2)): a row landing in its warp's
  // direction-0 command's own cycle, written the cycle after.
  unsigned with_cmd = 0;
  for (const auto &[t, l] : at)
    if (l.row && l.cmd && l.c.dir == 0 && l.c.w == l.r.w) ++with_cmd;
  // --rtl-inj: each X record as pca_eng's injection makes it, one slice's
  // data bit 0, or 0 and 1, at a write; another flip is not injectable.
  if (b.rtl_inj) {
    for (const auto &[t, xs] : b.flips) {
      auto wi = b.wr.find(t);
      const unsigned sl = xs.empty() ? 0 : xs[0] / kK;
      bool ok = wi != b.wr.end() && (xs.size() == 1 || xs.size() == 2);
      for (unsigned k = 0; ok && k < xs.size(); ++k) ok = xs[k] / kK == sl && xs[k] % kK == k;
      if (!ok) { std::fprintf(stderr, "pca_eng: --rtl-inj: flips at %llu not one slice's bit 0 (and 1) at a write\n", (unsigned long long)t); return 2; }
      const unsigned bank = rowIndex(wi->second.place, wi->second.row) & 1u;
      b.rinj[t] = {bank * kNSL + sl, xs.size() == 2};
    }
    if (b.rinj.empty()) { std::fprintf(stderr, "pca_eng: --rtl-inj: the trace has no flips\n"); return 2; }
  }
  const size_t ninj = b.rinj.size();
  reset(b);
  // RAU's wakes: model cycle m's lead is in RTL cycle t0 + m - 1.
  {
    std::mt19937 g(0x77u + unsigned(at.size()));
    uint64_t p = 0;
    for (const auto &[t, l] : at)
      if (l.cmd) {
        const uint64_t c = uint64_t(b.t0) + t - 1;
        b.wakeFor(c, p, g);
        p = c;
      }
  }
  const uint64_t end = last + 40;
  auto get = [&](uint64_t t) { auto it = at.find(t); return it == at.end() ? Land{} : it->second; };
  // ccv_common_clk's wake in model cycle t (--gate): the leads of rows and
  // states 4 cycles ahead (RCU's and FET's wakes, as the bench's receivers
  // take them), a kill_valid in its own cycle (RAU's), and a ce_alert
  // change on the wire the cycle after (CRU's). RAU's command wake is cw.
  auto wake = [&](uint64_t t) {
    const Land l = get(t + 5);
    return l.row || l.fv || b.kills.count(t) || b.alertAt(int64_t(t) + 2) != b.alertAt(int64_t(t) + 1);
  };
  b.step(get(0), Land{}, false);
  for (uint64_t t = 0; t <= end; ++t) b.step(get(t + 1), get(t), false, wake(t));
  std::string what = std::string("trace ") + path + ", with_cmd " + std::to_string(with_cmd);
  if (b.rtl_inj) {
    what += ", rtl inj " + std::to_string(ninj);
    b.chk("rtl injections left unchecked", b.rinj.size(), 0);
  }
  // pca_eng's quiesced level against the model's idle (I records): in a
  // model run idle from s to e, qsc_cp03h is high from s + kQscLag (the
  // last state's flop, then qsc's own) to e - 2 (the next lead's cycle
  // e - 1 drops it at e), but where RAU's wake (cw) was up the cycle
  // before: the bench raises that ahead of commands and in lapses, and the
  // model has no such input. A kill taken late (--gate) puts the RTL's
  // busy period a cycle behind the model's: its idle run's lag is one
  // more; a credit held back (--cr-lag N), N more. Run ungated and gated
  // alike.
  uint64_t qidle = 0, qlow = 0;
  uint64_t on = 0;   // the busy period's first cycle
  for (auto it = idle.begin(); it != idle.end(); ++it) {
    if (!it->second) { on = it->first; continue; }
    auto nx = std::next(it);
    const uint64_t s = it->first + 1, e = nx == idle.end() ? end + 1 : nx->first;
    const auto k = b.glate.lower_bound(on);
    const uint64_t lag = kQscLag + (k != b.glate.end() && *k < s) + b.cr_lag;
    for (uint64_t m = s + lag; m + 1 < e && m < b.qv.size(); ++m) {
      if (b.qv[m - 1] & 2u) continue;
      ++qidle;
      if (!(b.qv[m] & 1u) && ++qlow <= 5)
        std::fprintf(stderr, "pca_eng: t %llu: not quiesced, the model idle from %llu to %llu\n", (unsigned long long)m,
                     (unsigned long long)s, (unsigned long long)e);
    }
  }
  b.chk("quiesced while the model idles (cycles low)", qlow, 0);
  if (qidle == 0) {
    std::fprintf(stderr, "pca_eng: no model idle cycle to hold qsc to\n");
    ++b.fails;
  }
  what += ", quiesced " + std::to_string(qidle - qlow) + " of " + std::to_string(qidle) + " idle";
  if (b.gate) {
    // The model's idle: each run off from t+1 to its next on.
    uint64_t midle = 0, mruns = 0;
    for (auto it = idle.begin(); it != idle.end(); ++it)
      if (it->second) {
        auto nx = std::next(it);
        const uint64_t e = nx == idle.end() ? end + 1 : nx->first;
        if (e > it->first + 1) { midle += e - it->first - 1; ++mruns; }
      }
    what += ", gated " + std::to_string(b.gated) + " in " + std::to_string(b.gruns.size()) + " runs (model idle " +
            std::to_string(midle) + " in " + std::to_string(mruns) + "), " + std::to_string(b.gkills) + " kills late";
    b.chk("quiesced at the end", b.dut->qsc_cp03h, 1);
    if (b.gated == 0) {
      std::fprintf(stderr, "pca_eng: the gate never closed\n");
      ++b.fails;
    }
  }
  return finish(b, what.c_str());
}

// ---- check-cg's scenarios: RCU's demotions and restores on the RTL's credits ----
// idle: reset and nothing. medium: a demotion now and then, its rows at a
// gap of 1 to 4, and a restore of a demoted warp about as often, RCU's
// credits back 4 to 9 cycles after each row. high: demotions back to back,
// rows on every credit, a restore whenever the queue has room, the credits
// back at 4. A warp is restored once all its rows have been written (40
// cycles after its last landing) and its place is not demoted again until
// then; no kill yet.
int runCg(const char *scen, const char *vcd) {
  const std::string s = scen;
  if (s != "idle" && s != "medium" && s != "high") { std::fprintf(stderr, "pca_eng: no scenario %s\n", scen); return 2; }
  Bench b(vcd);
  b.quiet_inputs = true;
  b.check_all = false;
  std::mt19937 rng(s == "high" ? 7 : 5);
  reset(b);
  const uint64_t cycles = 3000;
  unsigned cred = kDepth, next_w = 0, next_p = 0;
  struct Dm { unsigned w, p, row = 0; uint64_t cmd_at; };
  std::deque<Dm> dms;
  uint64_t last_row = 0, next_dm = 10, next_rs = 40;
  const bool hi = s == "high";
  b.cg_lat = s == "idle" ? 0 : 4;
  b.cg = true;
  b.cg_flip = 0;   // no flips under --cg: the replay cannot see them
  // Demoted warps, ready to restore from the cycle given; restores issued.
  std::deque<std::pair<uint64_t, Dm>> held;
  unsigned rs_issued = 0;
  uint64_t rs_wk = 0, rs_lead = 0;   // RAU's wake for the next restore: its first cycle, the lead
  std::map<uint64_t, Beat> cg_fv;   // FET's beats, by the cycle of the lead
  Land cur;
  for (uint64_t t = 0; t != cycles; ++t) {
    // Credits back: the RTL's credit pulse, spendable the cycle after.
    if (b.dut->rcr_cp03h) ++cred;
    Land nxt;
    if (s != "idle" && t >= next_dm && dms.size() < 2 && held.size() < kPlaces / 2) {
      Dm d{next_w, next_p, 0, t + 1};
      next_w = (next_w + 1) % kNW;
      next_p = (next_p + 1) % kPlaces;
      dms.push_back(d);
      nxt.cmd = true;
      nxt.c = Cmd{d.w, 0, d.p};
      // Its divergence state from FET 3 to 40 cycles after the command
      // lands, a random word: before or after its row 16, its five beats
      // one a cycle, never between another state's.
      uint64_t dc = t + 4 + rng() % 38;
      auto busy = [&](uint64_t c) { for (unsigned i = 0; i < kNRF; ++i) if (cg_fv.count(c + i)) return true; return false; };
      while (busy(dc)) ++dc;
      std::array<uint64_t, kWords> sw{};
      for (auto &x : sw) x = uint64_t(rng()) << 32 | rng();
      const Bits st = stateBits(sw);
      for (unsigned i = 0; i < kNRF; ++i) cg_fv[dc + i] = beatOf(d.w, i, st);
      next_dm = t + (s == "high" ? 18 : 60 + rng() % 120);
    }
    if (auto fi = cg_fv.find(t); fi != cg_fv.end()) {
      nxt.fv = true;
      nxt.fp = fi->second;
      cg_fv.erase(fi);
    }
    const unsigned gap = s == "high" ? 1 : 1 + rng() % 4;
    if (!dms.empty() && cred && t >= dms.front().cmd_at && t >= last_row + gap) {
      Dm &d = dms.front();
      nxt.row = true;
      nxt.r.w = d.w;
      nxt.r.row = d.row;
      for (auto &x : nxt.r.d) x = rng();
      --cred;
      last_row = t;
      if (++d.row == kRows) {
        held.emplace_back(t + 40, d);
        dms.pop_front();
      }
    }
    // A restore: one command a cycle, the queue's room counted by the rows
    // 16 sent (RAU's bound, eng_q_room). RAU's wake (rau_pca_mig's) leads
    // it as a level: in high, held throughout; else from when the restore
    // could go, held through its command 4 to 10 cycles on (re:PI-24).
    const bool rs_ok = s != "idle" && t >= next_rs && !held.empty() && held.front().first <= t &&
                       rs_issued - b.cg_rows16 < 3;
    if (!hi && rs_ok && !rs_wk) {
      rs_wk = b.cyc;
      rs_lead = 4 + rng() % 7;
    }
    if (hi || rs_wk) b.cw.insert(b.cyc);
    if (rs_ok && !nxt.cmd && (hi || (rs_wk && b.cyc >= rs_wk + rs_lead))) {
      const Dm d = held.front().second;
      held.pop_front();
      nxt.cmd = true;
      nxt.c = Cmd{d.w, 1, d.p};
      ++rs_issued;
      rs_wk = 0;
      next_rs = t + (hi ? 1 : 60 + rng() % 120);
    }
    if (!hi && b.cg_lat) b.cg_lat = 4 + rng() % 6;
    b.step(nxt, cur, false);
    cur = nxt;
  }
  std::printf("pca_eng: cg %s, %llu cycles, %u credits, %u restores, %u rows 16 sent, %u dones, %u wake checks: %s\n",
              scen, (unsigned long long)b.cyc, b.credits_seen, rs_issued, b.cg_rows16, b.cg_dones, b.nwk,
              b.fails ? "FAIL" : "PASS");
  return b.fails ? 1 : 0;
}

}  // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  g_argv = argv;
  for (int i = 1; i + 1 < argc;)
    if (!std::strcmp(argv[i], "--control")) {
      g_ctl = argv[i + 1];
      for (int j = i; j + 2 < argc; ++j) argv[j] = argv[j + 2];
      argc -= 2;
    } else if (!std::strcmp(argv[i], "--rtl-inj")) {
      g_rtlinj = true;
      for (int j = i; j + 1 < argc; ++j) argv[j] = argv[j + 1];
      argc -= 1;
    } else if (!std::strcmp(argv[i], "--gate") || !std::strcmp(argv[i], "--cr-lag")) {
      (argv[i][2] == 'g' ? g_hyst : g_crlag) = unsigned(std::atoi(argv[i + 1]));
      for (int j = i; j + 2 < argc; ++j) argv[j] = argv[j + 2];
      argc -= 2;
    } else {
      ++i;
    }
  if (g_rtlinj && g_hyst) { std::fprintf(stderr, "pca_eng: --rtl-inj is not run with --gate\n"); return 2; }
  if (argc == 3 && !std::strcmp(argv[1], "--trace")) return runTrace(argv[2]);
  if (argc == 4 && !std::strcmp(argv[1], "--trace")) return runTrace(argv[2], argv[3]);   // and a VCD, to debug
  if (argc == 4 && !std::strcmp(argv[1], "--cg")) return runCg(argv[2], argv[3]);
  std::fprintf(stderr, "usage: tb [--gate H | --rtl-inj] [--cr-lag N] [--control ahead] --trace F [VCD] | --cg idle|medium|high VCD\n");
  return 2;
}
