//===-- rename_tb.cpp - ooe_rename (go, Rename 1 and 2) against the model ---===//
//
// Runs the model's directed unit tests and its random ones (sim/ooe/
// ooe_test.cpp) and drives ooe_rename as the core will hold it beside
// ooe_rat (test/ooe/ooe_rename_tb.sv; ooe-rtl-plan.md, slice 7's first
// step): the go reads what the model's go read (Core::goLog, as go_tb drives
// it), every candidate shows its head's fields (Core::ratLog's renames, as
// ren1_tb drives them; a head no lane takes shows random ones), and the free
// lists take the model's frees (FreeVec::cycleFrees, as freelist_tb drives
// them). Nothing tells the RTL what was taken or which names: its go takes,
// its Rename 1 picks the lanes, its free lists offer the names its go's
// writer counts ask for, and ooe_rat takes the go's take. Each candidate
// carries its head's Rename 2 attributes (c_x), and ooe_rs's grant is the
// model's allocation of the group, on the ports the model's order gives
// (rendep_tb's numbering), at the edge rendep_tb drives it.
//
// The go's leads and a free's are the next cycle's, so the RTL runs a model
// cycle behind: a cycle is driven at the start of the one after next, once
// the next one's logs and its whole free interval (the pre-cycle hook: the
// frees the inputs made between cycles included) are in. Before the edge,
// the go's takes and lanes must be the model's; after it, every lane of the
// Rename 1 register must be the model's rename: slot, destinations, the new
// names the free lists gave, branch and checkpoint, and every read. And
// ooe_rendep's stage register holds the group a cycle older: its request
// and each port's row must be the model's, as rendep_tb holds them.
//
// A core is skipped when the RTL is not built for it (other slots, widths,
// checkpoints, pool sizes, floors and ceilings (run-rtl.sh builds the
// ceiling test's too) or free-list buffer, or sectioned names: the
// narrow allocator is slice 6). It is stopped, from that cycle on not driven
// at all, at an atomic (slice 7's later steps), at a demote (the swap
// test's: rename's counters past one are not the model's yet, OI-428), the
// cycle before a demote's walk drops a slot's held heads (OI-428), or
// where the go's inputs and rename's log disagree on what the RTL cannot
// know (a lane order other than the go's, a head's write bits other than
// its rename's, allocations other than the renames' writers); each counted.
//
// Negative controls (RENAME_CONTROL=<name>) perturb the driving and must be
// caught: no-rsl-lead and no-pk-lead (ooe_slot's and ooe_ratmap's leads
// dropped: rsl_led, pk_led), drop-free (frees never reach the free lists), no-lead (nor their
// leads), no-write-bits (no head's admission bits say it writes, so the go
// asks for no names), no-hold (the go's hold lead never reaches it),
// restore-late (each restore 7 steps later: rename_after_restore must
// name it, OA 636), drop-restore (no checkpoint restore reaches ooe_rat),
// no-sq-l (no
// squash's lead reaches rename: top piece (g)'s control), no-reads (no head's
// attributes say it reads a source), no-grant (ooe_rs's grant never
// reaches rename), no-take-q (the go's pool correction drops the lagged
// take, a check-build input: OA's rev 208) and no-take-q2 (the names' pool
// register drops the older take: OA's rev 219), unmet-now (the go reads the
// unmet on time, not its register: OI-134) and no-last-take (the register's
// unmet, its last take not subtracted), no-room-take (the go's room read
// with no lagged take) and pool-en-short (the go's pool change lead cut
// off; fits_fresh, from seed 5), no-prv (ooe_rendep's G-1 hits
// dropped from prv_dep: OA-496's control for u_map's table read), pw-drop
// (the pending group's valid dropped from the head reads; pw_seen, OA
// 509's control for u_ren1's pending-writer loop, in place of its pw-late),
// pn-late (Rename 2's register skips every other group; pn_bound, OA 514).
// Rename 2's fills (ooe_ren2, OA 622): each lane's ROB fill two edges after
// its take, held to the model's allocation (RobLog::Alloc, as rob_tb drives
// ooe_rob_w), and each slot's allocation count to its took; fill-order
// (the taken heads' fill payloads reversed across the group's lanes),
// late-fill (each head's payload a cycle late), drop-tgt-add (no
// immediate in the taken target) and tg-rank (each RS port's ROB entry
// expected a rank later, piece (g)) must be caught.
// Rename 2's RS payload and home slot per port (piece (a), OA 642): each
// entry the model allocates, as Core::allocIssue forms it, field by field
// in ooe_ent_t's order at the request's edge; the rob tag zero (ooe_rs's),
// chwidth Core::opWidth's (piece (h)), imm only where the op sends one, and fp and
// home only where the core's footprint minimums are CCV_FOOT_MIN. Controls
// port-steer (the MIU class's first two ports swap payloads, a check-build
// input) and slot-rot (each slot's warp, ctaid and warp_in_cta levels are
// the next slot's).
// no-take-q to pool-en-short need names that bind: run-rtl.sh's scarce build (RENAME_SCARCE), 144 rows and a
// GPR ceiling of 24, the model's set alike.
// The sectioned build (RENAME_SECTIONS) adds no-merge (no head's attributes
// say it reads its merge source, so a merge places by its sources).
// Restore-allocates (piece (f), OI-427): the swap test's cores and, in the
// sectioned build, the parked layout's (narrow registers off position 0,
// demoted once its heads are renamed) drive ooe_slot's load (rsl, a step
// after the model's allocation), ooe_rat's release and ooe_ratmap's read
// (the lowest of the waiting slots, its layout two steps later); each
// restore row is held to the model's (slot, destinations, names, positions)
// and the restore's last lane to rq. Controls restore-slow (one GPR and one
// predicate a cycle: restore_bound, V-64) and park-lost (the sectioned
// build's: every GPR whole, at 0) must be caught.
// With --cg <scenario> <vcd> it runs that scenario (test/ooe/cg_trace.h)
// and dumps the VCD its clock-gating unit measures, checking as ever.
// Usage: rename_tb [seeds] | rename_tb --cg <scenario> <vcd>
//===----------------------------------------------------------------------===//
#include "Vooe_rename_tb.h"
#include "verilated.h"
#include "cg_trace.h"
#include "ooe_core.h"
#include "ccv_params.h"
#include "pl_fields.h"

#include <algorithm>
#include <array>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <memory>
#include <random>
#include <map>
#include <string>
#include <vector>

using ccv::ooe::Config;
using ccv::ooe::Core;
using ccv::ooe::kNoEntry;

int ooeTestDirectedPrePostWith(void (*pre)(const Core &), void (*post)(const Core &), void (*cfg)(Config &));
int ooeTestSwapPrePostWith(void (*pre)(const Core &), void (*post)(const Core &), void (*cfg)(Config &));
int ooeTestParkedPrePostWith(void (*pre)(const Core &), void (*post)(const Core &), void (*cfg)(Config &));
int ooeTestPxferPrePostWith(void (*pre)(const Core &), void (*post)(const Core &), void (*cfg)(Config &));
int ooeTestRestoreQueuePrePostWith(void (*pre)(const Core &), void (*post)(const Core &), void (*cfg)(Config &));
// cw-hold-0 (piece (h), OI-469): a chwidth's hold lifts at its retire
// (cw_hold_lag 0), so a reader renames before ccv_ooe's committed-width path
// has written the width it set; the bench, at that path's timing, must fail.
bool g_cw_hold0 = false;
// go_tb's: a slot never holds more heads than the window. The scarce build's
// names (RENAME_SCARCE): the RTL's rows and GPR ceiling.
void renameConfig(Config &c) {
  if (g_cw_hold0) c.cw_hold_lag = 0;
  c.decq_warp_max = 6;
  c.restore_lag = 3;   // piece (f): ooe_slot's load, ooe_ratmap's read (OI-427)
  if (RENAME_SCARCE) {
    c.phys_regs = RENAME_NG;
    c.ren_ceil = RENAME_CLG;
  }
}
// The sectioned build's random tests, over each test's own settings: every
// core sectioned, under the decided narrow allocator (OI-81, OI-82): home
// placement and the allocator's defaults. Its directed tests keep their own
// (their timing expectations are for whole rows); those sectioned are benched.
// A clock-gating scenario's cores are fault-free at rename: the RTL has no
// rename-time faults yet (F-WIDTH, F-FORMAT), and a core stopped at one
// leaves a trace the netlist's replay cannot follow (its group's grant never
// comes). The comparison runs keep them, and stop there (fault).
bool g_cg_no_faults = false;
// pend-follows: the model's placement sees the pending group's writes
// (cand_indep_pend off), which the RTL's does not (#35).
bool g_pend_follows = false;
// The parked-layout core runs through its demote (see kDemote).
bool g_demote_runs = false;
void renameSectioned(Config &c);
void renameParked(Config &c) {
  g_demote_runs = true;
  renameSectioned(c);
}
void renameSectioned(Config &c) {
  if (g_cg_no_faults)
    c.inject_no_width_fault = c.inject_no_sized_fault = c.inject_no_converged_fault = c.inject_no_format_fault = true;
  {
    const Config d;
    c.sectioned = true;
    c.full_rows = false;
    c.place = 0;
    c.cand = d.cand;
    c.cand_lag = d.cand_lag;
    c.cand_return = d.cand_return;
    c.cand_indep = d.cand_indep;
    c.cand_indep_pend = d.cand_indep_pend && !g_pend_follows;
    c.cand_home = d.cand_home;
    c.ret_late = d.ret_late;
  }
  c.restore_lag = 3;
  if (g_cw_hold0) c.cw_hold_lag = 0;
}

namespace {
constexpr unsigned S = RENAME_S, R = RENAME_R, RP = RENAME_RP, C = RENAME_C, GW = RENAME_GW, PW = RENAME_PW,
                   NG = RENAME_NG, NP = RENAME_NP;
constexpr unsigned N = RENAME_N, NR = RENAME_NR, FLG = RENAME_FLG, CLG = RENAME_CLG, FLP = RENAME_FLP, CLP = RENAME_CLP;
constexpr unsigned NC = S * R, PA = 9, LU = 5, LB = 6, LT = 3, H = 2 * R - 1, XM = 6 * R + 2, FB = 8, FK = 4, XW = 21,
                   P = 2 * R, FW = 130, LA = R < 4 ? 2 : 3, NSB = RENAME_NS ? RENAME_NS : 1;
constexpr uint64_t PCM = (uint64_t(1) << 48) - 1;
constexpr unsigned bits(unsigned n) { unsigned w = 0; while ((1u << w) < n) ++w; return w ? w : 1; }
constexpr unsigned LS = bits(S), LC = bits(C), LX = bits(XM + 1), W = bits(N), LR = bits(R);

std::unique_ptr<VerilatedContext> ctx;
std::unique_ptr<Vooe_rename_tb> dut;
std::string control;
// RENAME_DEBUG: each benched core, each stop and why, and a mismatch's lanes;
// RENAME_NO_DIRECTED: the random tests alone. Debug aids, never in the gate.
const bool g_debug = std::getenv("RENAME_DEBUG") != nullptr;
const long long g_dbg_lo = std::getenv("RENAME_DBG_LO") ? std::atoll(std::getenv("RENAME_DBG_LO")) : 0,
                g_dbg_hi = std::getenv("RENAME_DBG_HI") ? std::atoll(std::getenv("RENAME_DBG_HI")) : -1,
                g_dbg_core = std::getenv("RENAME_DBG_CORE") ? std::atoll(std::getenv("RENAME_DBG_CORE")) : -1;
std::mt19937 rng(11);
uint64_t current = 0;
bool skip = false;      // a core this RTL is not built for
bool fp_held = true;    // its footprint minimums are the RTL's (CCV_FOOT_MIN): the payload's fp is compared
bool imm_held = true;   // its core index is the RTL's (CCV_P_CORE_ID) and its call links real: imm is
bool stopped = false;   // a core past a cycle this slice does not cover: no longer driven
unsigned long long model_only = 0;   // cores refused at a model-only go form (OA 710)
// The committed width tables' drive at ccv_ooe's timing (piece (h)): each
// slot's pending leads (the step each leads at, its table), the table its
// last lead carried (cwd_cq01h's), and the one it leads now.
uint64_t cw_step = 0;
std::array<std::vector<std::pair<uint64_t, std::array<uint8_t, 16>>>, S> cw_pend;
std::array<std::array<uint8_t, 16>, S> cw_data{}, cw_next{};
unsigned long long cycles = 0, cores = 0, skipped = 0, stops = 0, takes = 0, lanes = 0, nops = 0, names = 0, pnames = 0,
                   frees = 0, counted = 0, rows = 0, tags = 0, cells = 0, grp_cells = 0, prv_cells = 0, extra = 0, mismatches = 0,
                   wlanes = 0;   // lanes with a narrow width code (AR-24 (d))
std::vector<uint8_t> ct_rtl;
unsigned long long core_steps = 0;
bool dbgWindow() {
  return (long long)cores == g_dbg_core && g_dbg_lo <= (long long)core_steps && (long long)core_steps <= g_dbg_hi;
}
// rename_after_restore (OA 636, re:OI-351): ooe_rob_w restores the RAT a
// cycle after its squash (OA 633 (B)), so the bench drives each restore a
// step after the model's (restore-late: 7 more, past the model's minimum
// act-to-rename gap). Per slot, a window opens the step after the squash's
// lead (sq_l) and closes when ooe_rat's maps hold the restore, two edges
// after its drive; a take of the slot inside it reads a map not restored.
std::vector<std::vector<std::pair<unsigned, unsigned>>> rs_line;   // restores in flight to the drive
std::vector<long long> sq_from, sq_vis;   // per slot: window start, the step its maps hold the restore (-1: none)
unsigned long long sq_windows = 0, sq_closed = 0;
long long sq_lo = -1;   // the least take step past its restore's drive
unsigned long long fills = 0, brfills = 0;   // fills checked, branches among them
// The restore-allocates (piece (f), OI-427): ooe_slot's load a cycle after
// the model's (rsl), ooe_ratmap's read as it is built: the asked and the
// waiting, the lowest picked, its layout two edges on (pk). Each slot's
// registers taken so far, and the step its last were (rename's map request
// two edges on).
uint32_t rsl_due = 0, rm_pd = 0;
std::array<std::array<uint8_t, 16>, 8> rm_lay{};
std::vector<std::pair<long long, unsigned>> rm_q;   // {step due, slot}
std::vector<unsigned> rs_g, rs_p;
std::vector<long long> rs_fin;
// OA 705's two conditions on the restore lag (from the slot's load to the
// first lane): rename serves the other warps meanwhile (lag-served counts
// the go's lanes in those cycles), and a slot released in it leaves nothing
// behind: no lane, no map request (cancelled counts them, and a lane or
// request for such a slot fails).
std::vector<long long> rs_lag_from;
std::vector<char> rs_cancelled;
// OA 720 (OA 605 (4)): the restore queue, as rename's flops hold it. Per
// slot its arrival (rsl) and the step its layout arrives (pk: the front is
// ready), and whether its lanes have begun. The queue is work-conserving:
// with no restore in progress and the oldest queued one ready, its lanes
// begin that step. Its wait from ready to its first lane is held to
// (CCV_RAU_MIG_MAX - 1) x V-64's bound. restore-late-start must fail both.
std::vector<long long> rq_arr, rq_rdy;
std::vector<char> rq_on;
unsigned long long rq_starts = 0, rq_wait_max = 0;
unsigned long long rst_lag_cycles = 0, rst_lag_served = 0, rst_cancel = 0;
unsigned long long rst_rows = 0, rst_done = 0, rst_parked = 0;   // rst_parked: a layout not every GPR whole at 0
unsigned long long pay_fields = 0;   // RS payload fields compared (piece (a))
constexpr unsigned kEW = 182;        // OOE_PL_EW: an RS entry, ooe_ent_t (the packing is held to it)
// A step's fills, due two edges after its take: the lanes' allocations (a
// nop lane's too) and whether they are checked (a stop drops them).
struct FillDue { std::vector<Core::RobLog::Alloc> a; std::vector<bool> real; };
std::vector<FillDue> fdue;
// decq's fill read (OA 624-626): each candidate's fill payload as the take's
// cycle sets it, driven on c_fl a cycle later.
std::vector<uint8_t> cfl_cur, cfl_prev;
std::vector<std::vector<uint64_t>> late_f;   // late-fill: the last step's payloads, by candidate   // the code table the RTL was built with (default settings)

template <typename T> void setBit(T &w, unsigned i, bool v) {
  if constexpr (sizeof(T) <= 8) {
    if (v) w |= (T(1) << i); else w &= ~(T(1) << i);
  } else {
    if (v) w[i / 32] |= (1u << (i % 32)); else w[i / 32] &= ~(1u << (i % 32));
  }
}
template <typename T> bool getBit(const T &w, unsigned i) {
  if constexpr (sizeof(T) <= 8) return (w >> i) & 1u;
  else return (w[i / 32] >> (i % 32)) & 1u;
}
template <typename T> void setField(T &w, unsigned lsb, unsigned n, unsigned v) {
  for (unsigned b = 0; b != n; ++b) setBit(w, lsb + b, (v >> b) & 1u);
}
template <typename T> unsigned getField(const T &w, unsigned lsb, unsigned n) {
  unsigned v = 0;
  for (unsigned b = 0; b != n; ++b) v |= unsigned(getBit(w, lsb + b)) << b;
  return v;
}
template <typename T> void clearAll(T &w, unsigned n) { for (unsigned i = 0; i != n; ++i) setBit(w, i, false); }
template <typename T> void setField64(T &w, unsigned lsb, unsigned n, uint64_t v) {
  for (unsigned b = 0; b != n; ++b) setBit(w, lsb + b, (v >> b) & 1u);
}
template <typename T> uint64_t getField64(const T &w, unsigned lsb, unsigned n) {
  uint64_t v = 0;
  for (unsigned b = 0; b != n; ++b) v |= uint64_t(getBit(w, lsb + b)) << b;
  return v;
}
unsigned sat(unsigned v, unsigned w) { return std::min(v, (1u << w) - 1); }
// A model name as the RTL's: a whole row at position 0, or with sections the
// model's own (row * 4 + position).
unsigned gname(unsigned n) { return RENAME_NS ? n : n * 4; }

CgRun cg;   // --cg <scenario> <vcd>: a clock-gating unit's bench (cg_trace.h)

// RENAME_VCD=<path> with RENAME_DEBUG: core RENAME_DBG_CORE's steps
// RENAME_DBG_LO to RENAME_DBG_HI dumped (a debug aid).
std::unique_ptr<VerilatedVcdC> g_dvcd;
uint64_t g_dvt = 0;
bool dbgWindow();
void tick() {
  const bool dv = g_dvcd && dbgWindow();
  dut->ooe_core_clk = 0;
  dut->eval();
  cg.dump();
  if (dv) g_dvcd->dump(g_dvt);
  g_dvt += 5;
  dut->ooe_core_clk = 1;
  dut->eval();
  cg.dump();
  if (dv) { g_dvcd->dump(g_dvt); g_dvcd->flush(); }
  g_dvt += 5;
}
void fail(const char *what, unsigned a, unsigned b, unsigned rtl, unsigned model) {
  if (++mismatches <= 8)
    std::fprintf(stderr, "cycle %llu (core %llu step %llu): %s (%u, %u: rtl %u, model %u)\n", cycles, cores, core_steps, what, a, b, rtl, model);
}
// OA 720's restore queue checks print within a budget of their own, so a
// control's earlier mismatches (a late start's lanes) never hide them.
unsigned long long q_fails = 0;
void failQueue(const char *what, unsigned a, unsigned rtl, unsigned model) {
  ++mismatches;
  if (++q_fails <= 8)
    std::fprintf(stderr, "cycle %llu (core %llu step %llu): %s (%u, 0: rtl %u, model %u)\n", cycles, cores, core_steps, what, a, rtl, model);
}

// One model cycle: its logs (the post-cycle hook) and its free lists' whole
// interval (the next pre-cycle hook).
// Its group as Rename 2 and 3 see it (rendep_tb's Cyc): each renamed uop
// with its ports, and the model's rows for the group's entries.
/// One field of an RS entry: its name, width and the model's value; a
/// field the bench does not hold (care false) is not compared.
struct PayF { const char *n; unsigned w; uint64_t v; bool care; };
struct Uop {
  Core::RatLog::Ren r;
  std::vector<PayF> pay[2];  // its entries' RS payloads (ooe_ren2, piece (a)), ooe_ent_t's order
  unsigned home[2] = {};     // and their home slots, one-hot
  unsigned pm = 0, pc = 0;   // its main entry's port, its copy's
  uint8_t kc[2] = {};        // its entries' {class, kind}, the model's wakeKindClass (OA, re:OI-104)
  unsigned tg = 0;           // its ROB entry by {slot, rank among the slot's allocations this cycle} (piece (g))
};
struct Grp {
  std::vector<Uop> grp;
  std::vector<unsigned> port_of;      // entry -> port in this group, or P
  std::vector<uint8_t> dep, code;     // the model's rows, entry-major (N x N)
  std::vector<uint8_t> valid, rfree;  // each entry valid after the cycle, freed in it
  bool codes = true;
};
struct Cycle {
  Core::GoLog g;
  Core::RatLog w;
  Core::RenEvents ev;
  Grp y;
  std::vector<unsigned> gal, gfr, pal, pfr;
  std::vector<Core::SecEvent> gsf;   // RENAME_NS: the GPR section frees
  std::vector<Core::RobLog::Alloc> a;   // the ROB allocations, lane order (ooe_ren2's fills)
  std::vector<uint32_t> swarp, sctaid, swic;   // each slot's warp, ctaid and warp_in_cta after the cycle
  // The cycle's restore-allocates (ooe_slot's loads, op 2), each with its
  // warp's parked layout: {width, position} per GPR (piece (f)).
  std::vector<std::pair<unsigned, std::array<uint8_t, 16>>> rsa;
  bool demote = false;   // the cycle's new demotes (ooe_slot's)
  std::string stalls;                // RENAME_DEBUG: the model's stall counters that moved
};
std::vector<Grp> past;    // the groups stepped, oldest first: the last three
Cycle prev, cur;          // the cycle to drive, and the next one
bool have_prev = false, have_cur = false;
std::vector<Core::RatLog::Ret> prev_ret;   // the cycle before prev's retirements

// The code table for a core's settings, as rendep-params.py builds the RTL's.
std::vector<uint8_t> ctOf(const Core &c) {
  const Config &k = c.config();
  const auto &pens = c.wakePens();
  std::vector<uint8_t> t(Config::kUnits * Config::kGroups * Config::kGroups, 3);
  for (unsigned u = 0; u != Config::kUnits; ++u)
    for (unsigned pg = 0; pg != Config::kGroups; ++pg)
      for (unsigned g = 0; g != Config::kGroups; ++g) {
        const unsigned w = k.bypass ? k.bypWake(u, pg, g) : 0;
        if (!w) continue;
        const unsigned pen = w - k.fastOf(u);
        for (unsigned i = 0; i != pens.size(); ++i)
          if (pens[i] == pen) t[(u * Config::kGroups + pg) * Config::kGroups + g] = uint8_t(i);
      }
  return t;
}

// An RS entry's payload as ooe_ren2 forms it (ooe_ent_t, rtl/include/
// ooe_pl.svh; pl_tb's entryOf, field by field): the model's issue of the
// entry as allocated (Core::allocIssue), its names resolved. The rob tag
// is ooe_rs's (zero here), chwidth Core::opWidth's (0 on a copy), and the
// imm of an op that sends none is not held.
unsigned plw(const char *n) {
  for (const auto &f : kIssFields)
    if (!std::strcmp(f.name, n)) return f.width;
  std::fprintf(stderr, "rename_tb: no field %s\n", n);
  std::exit(2);
}
std::vector<PayF> payOf(const Core &c, const ccv::ooe::Issue &x) {
  using ccv::ooe::Issue;
  const auto row = [&c](unsigned n) { return uint64_t(c.nameRow(n)); };
  const auto pos = [&c](unsigned n) { return uint64_t(c.namePos(n)); };
  const unsigned fp = x.res == Issue::kRcuOp ? 0u : x.footprint;
  const unsigned R8 = ccv::prov::kWPhysReg, P2 = ccv::kWPhysPos, C2 = ccv::kWChwidth;
  return {
      {"rob_tag", plw("rob_tag"), 0, true},
      {"row", 2, x.row, true},
      {"warp_id", plw("warp_id"), x.warp, true},
      {"issue_mask", plw("issue_mask"), x.issue_mask, true},
      {"fp", ccv::kSections, fp, fp_held},
      {"gpr_reads", 3, x.gpr_reads & 7u, true},
      {"send_imm", 1, x.send_imm, true},
      {"merge", 1, x.merge, true},
      {"pread", 1, x.pread, true},
      {"guard_pred", plw("lead_guard_pred"), x.ppguard, true},
      {"opcode", plw("opcode"), x.copy ? ccv::prelim::kOpPrfCopy : x.opcode, true},
      {"phys_dst", plw("phys_dst"), row(x.pdst), true},
      {"dst_pos", plw("dst_pos"), pos(x.pdst), true},
      {"dst_width", plw("dst_width"), x.dst_w, true},
      {"pred_we", 1, x.pred_we, true},
      {"phys_pred_dst", plw("phys_pred_dst"), x.ppdst, true},
      {"pred_neg", 1, x.pred_neg, true},
      {"phys_src", plw("phys_src"), row(x.psrc[0]) << R8 | row(x.psrc[1]), true},
      {"phys_src2", plw("phys_src2"), row(x.psrc[2]), true},
      {"phys_old_dst", plw("phys_old_dst"), row(x.pold), true},
      {"old_dst_pos", plw("old_dst_pos"), pos(x.pold), true},
      {"src_pos", plw("src_pos"), pos(x.psrc[0]) | pos(x.psrc[1]) << P2 | pos(x.psrc[2]) << (2 * P2), true},
      {"phys_pred_old_dst", plw("phys_pred_old_dst"), x.ppold, true},
      {"merge2", 1, x.merge, true},
      {"bypass_group", plw("bypass_group"), x.byp_group, true},
      {"src_width", plw("src_width"), uint64_t(x.src_w[0] | x.src_w[1] << C2 | x.src_w[2] << (2 * C2)), true},
      {"chwidth", plw("chwidth"), x.chwidth, true},
      {"imm", plw("imm"), x.send_imm ? x.imm : 0u, x.send_imm && imm_held},
  };
}
unsigned homeOf(const ccv::ooe::Issue &x) {
  using ccv::ooe::Issue;
  const unsigned NS = ccv::kSections;
  if (x.res == Issue::kRcuOp) return 1u << (2 * NS);
  return 1u << ((x.res == Issue::kMemop ? NS : 0u) + unsigned(__builtin_ctz(x.footprint)));
}

// A cycle's group and the model's rows for it, after the cycle.
Grp snapGroup(const Core &c) {
  Grp y;
  y.port_of.assign(N, P);
  unsigned ri = 0, mi = 0;
  for (const auto &r : c.ratLog().ren) {
    if (r.rst || r.main == kNoEntry) continue;
    Uop x;
    x.r = r;
    x.pm = r.mem ? R + mi++ : ri++;
    x.pc = r.copy != kNoEntry ? ri++ : 0;
    for (unsigned k = 0; k != 2; ++k) {
      const unsigned e = k == 0 ? r.main : r.copy;
      if (e == kNoEntry) continue;
      const auto kc = c.wakeKindClass(e);
      x.kc[k] = uint8_t((kc.second << 2) | kc.first);
      const auto is = c.allocIssue(e, k == 0 ? x.pm : x.pc);
      x.pay[k] = payOf(c, is);
      x.home[k] = homeOf(is);
    }
    {
      // Its ROB entry: the model's RS owner, ranked among the slot's
      // allocations this cycle as ooe_rob_w places its fills.
      const unsigned sl = c.rsSlot(r.main), rob = c.rsRob(r.main);
      unsigned rk = 0;
      bool seen = false;
      for (const auto &al : c.robLog().alloc) {
        if (al.slot != sl) continue;
        if (al.idx == rob) { seen = true; break; }
        ++rk;
      }
      if (!seen) fail("RS entry's ROB entry not allocated this cycle", r.main, 0, rob, sl);
      if (control == "tg-rank") ++rk;
      x.tg = sl << LR | rk;
    }
    if (x.pm < P) y.port_of[r.main] = x.pm;
    if (r.copy != kNoEntry && x.pc < P) y.port_of[r.copy] = x.pc;
    y.grp.push_back(x);
  }
  if (ri > R || mi > R) fail("more allocations than ports", 0, 0, ri + mi, R);
  y.dep.assign(size_t(N) * N, 0);
  y.code.assign(size_t(N) * N, 0);
  y.valid.assign(N, 0);
  y.rfree.assign(N, 0);
  const Core::WakeLog &wl = c.wakeLog();
  for (unsigned e = 0; e != N; ++e) {
    y.valid[e] = c.rsValid(e);
    y.rfree[e] = e < wl.rfree.size() && wl.rfree[e];
    for (unsigned j = 0; j != N; ++j) {
      y.dep[e * N + j] = c.depBit(e, j);
      y.code[e * N + j] = uint8_t(c.cellCode(e, j));
    }
  }
  y.codes = ctOf(c) == ct_rtl;
  return y;
}

// ooe_rs's registered grant: a group's entries on its ports.
void driveGrant(const Grp *y) {
  clearAll(dut->gnt_v_cq03h, P);
  clearAll(dut->gnt_idx_cq03h, P * W);
  if (!y || control == "no-grant") return;
  for (const Uop &x : y->grp) {
    setBit(dut->gnt_v_cq03h, x.pm, true);
    setField(dut->gnt_idx_cq03h, x.pm * W, W, x.r.main);
    if (x.r.copy != kNoEntry) {
      setBit(dut->gnt_v_cq03h, x.pc, true);
      setField(dut->gnt_idx_cq03h, x.pc * W, W, x.r.copy);
    }
  }
}

// Group y's RS payloads, MSB first from each port's top, a cycle after
// its request (OA-643 (A)).
void comparePay(const Grp &y) {
  for (const Uop &x : y.grp)
    for (unsigned k = 0; k != 2; ++k) {
      if (k == 1 && x.r.copy == kNoEntry) continue;
      const unsigned p = k == 0 ? x.pm : x.pc;
      unsigned lsb = (p + 1) * kEW;
      for (const PayF &f : x.pay[k]) {
        lsb -= f.w;
        const uint64_t got = getField(dut->pay_cq05h, lsb, f.w);
        ++pay_fields;
        if (f.care && got != f.v) {
          fail("RS payload", p, k, unsigned(got), unsigned(f.v));
          if (g_debug) std::fprintf(stderr, "  field %s: rtl %llx model %llx\n", f.n, (unsigned long long)got, (unsigned long long)f.v);
        }
      }
      if (lsb != p * kEW) { std::fprintf(stderr, "rename_tb: payload width %u, not %u\n", (p + 1) * kEW - lsb, kEW); std::exit(2); }
    }
}

// ooe_rendep's stage register against the model's rows for group y, whose
// group ahead is a (allocated at the edge before y's): rendep_tb's compare.
void compareRows(const Grp &y, const Grp *a) {
  std::vector<uint8_t> req(P, 0);
  for (const Uop &x : y.grp) {
    req[x.pm] = 1;
    if (x.r.copy != kNoEntry) req[x.pc] = 1;
  }
  for (unsigned p = 0; p != P; ++p)
    if (getBit(dut->req_cq04h, p) != bool(req[p])) fail("RS request", p, 0, getBit(dut->req_cq04h, p), req[p]);
  for (const Uop &x : y.grp)
    for (unsigned k = 0; k != 2; ++k) {
      const unsigned e = k == 0 ? x.r.main : x.r.copy;
      if (k == 1 && e == kNoEntry) continue;
      const unsigned p = k == 0 ? x.pm : x.pc;
      ++rows;
      const bool prod = k == 1 || x.r.gwe || x.r.pwe;
      if (getBit(dut->row_prod_cq04h, p) != prod) fail("row_prod", p, 0, getBit(dut->row_prod_cq04h, p), prod);
      const unsigned kc = getField(dut->akind_cq04h, p * 2, 2) | getField(dut->acls_cq04h, p * 3, 3) << 2;
      if (kc != x.kc[k]) fail("kind and class", p, 0, kc, x.kc[k]);
      ++tags;
      const unsigned tg = getField(dut->tg_cq04h, p * (LS + LR), LS + LR);
      if (tg != x.tg) fail("ROB entry {slot, rank}", p, 0, tg, x.tg);
      // Its home slot, with the request (its payload a cycle later:
      // comparePay).
      {
        const unsigned h = getField(dut->home_cq04h, p * 9, 9);
        if (fp_held && h != x.home[k]) fail("RS home slot", p, k, h, x.home[k]);
      }
      std::vector<uint8_t> want_row(N, 0), want_grp(P, 0), want_prv(P, 0);
      std::vector<uint8_t> code_row(N, 0), code_grp(P, 0), code_prv(P, 0);
      for (unsigned j = 0; j != N; ++j) {
        if (!y.dep[e * N + j]) continue;
        ++cells;
        const uint8_t c = y.code[e * N + j];
        if (y.port_of[j] < P) {
          want_grp[y.port_of[j]] = 1;
          code_grp[y.port_of[j]] = c;
          ++grp_cells;
        } else if (a && a->port_of[j] < P) {
          want_prv[a->port_of[j]] = 1;
          code_prv[a->port_of[j]] = c;
          ++prv_cells;
        } else {
          want_row[j] = 1;
          code_row[j] = c;
        }
      }
      for (unsigned j = 0; j != N; ++j) {
        const bool got = getBit(dut->row_dep_cq04h, p * N + j);
        if (want_row[j] && !got) {
          fail("row_dep missing", p, j, 0, 1);
          if (g_debug)
            std::fprintf(stderr, "  consumer slot %u gname %u src %u %u %u (reads %x) pold %u merge %d wsrc %u %u %u wdst %u\n",
                         x.r.slot, x.r.gname, x.r.psrc[0], x.r.psrc[1], x.r.psrc[2], x.r.greads, x.r.pold, x.r.gmerge,
                         x.r.wsrc[0], x.r.wsrc[1], x.r.wsrc[2], x.r.wdst);
        }
        // ooe_rs's masks: not valid before the row's edge (the cycle ahead's
        // state), freed at it, or the group ahead's.
        if (!want_row[j] && got) {
          if (!a || !a->valid[j] || y.rfree[j] || a->port_of[j] < P) ++extra;
          else fail("row_dep extra", p, j, 1, 0);
        }
        if (want_row[j] && got && y.codes) {
          const unsigned gc = getField(dut->row_code_cq04h, (p * N + j) * 2, 2);
          if (gc != code_row[j]) fail("row_code", p, j, gc, code_row[j]);
        }
      }
      for (unsigned q = 0; q != P; ++q) {
        const bool gg = getBit(dut->grp_dep_cq04h, p * P + q), gp = getBit(dut->prv_dep_cq04h, p * P + q);
        if (gg != bool(want_grp[q])) fail("grp_dep", p, q, gg, want_grp[q]);
        if (gp != bool(want_prv[q])) fail("prv_dep", p, q, gp, want_prv[q]);
        if (gg && want_grp[q] && y.codes) {
          const unsigned c = getField(dut->grp_code_cq04h, (p * P + q) * 2, 2);
          if (c != code_grp[q]) fail("grp_code", p, q, c, code_grp[q]);
        }
        if (gp && want_prv[q] && y.codes) {
          const unsigned c = getField(dut->prv_code_cq04h, (p * P + q) * 2, 2);
          if (c != code_prv[q]) fail("prv_code", p, q, c, code_prv[q]);
        }
      }
    }
}

void clearInputs() {
  clearAll(dut->hv_cq01h, S * H);
  clearAll(dut->ha_cq01h, S * H * PA);
  dut->occ_cq01h = 0;
  dut->occ_l_cq00h = 0;
  dut->rsf_l_cq00h = 0;
  dut->cn_cq01h = dut->cy_cq01h = dut->fin_cq01h = 0;
  dut->flr_cq01h = dut->flm_cq01h = 0;
  dut->ctl_notq = control == "no-take-q";
  dut->ctl_notq2 = control == "no-take-q2";
  dut->ctl_unow = control == "unmet-now";
  dut->ctl_nolt = control == "no-last-take";
  dut->ctl_norq = control == "no-room-take";
  dut->ctl_pels = control == "pool-en-short";
  dut->ctl_noprv = control == "no-prv";
  dut->ctl_pwd = control == "pw-drop";
  dut->ctl_pnl = control == "pn-late";
  dut->ctl_posk = control == "po-skip";
  dut->ctl_pst = control == "port-steer";
  dut->ctl_pwl = control == "pw-lost";
  dut->ctl_rslw = control == "restore-slow";
  dut->ctl_rpkl = control == "park-lost";
  dut->ctl_notqa = control == "no-tqa";
  dut->ctl_rkep = control == "restore-kept";
  dut->ctl_rbl = control == "rbusy-late";
  dut->ctl_nopb = control == "no-pk-byp";
  dut->ctl_rscd = control == "restore-cand";
  dut->ctl_rstd = control == "rstl-drop";
  dut->ctl_rsrt = control == "restore-rt";
  dut->ctl_rqlt = control == "rq-late";
  dut->ctl_fo2 = control == "front-two-hot";
  dut->ctl_rlst = control == "restore-late-start";
  clearAll(dut->run_cq01h, S * LB);
  clearAll(dut->ret_cq01h, S * LT);
  dut->reach_cq01h = 0;
  dut->hold_l_cq00h = (1u << S) - 1;
  dut->sq_l_cq00h = 0;
  dut->dq_ev_cq01h = 0;
  dut->rob_en_cq01h = 0;
  dut->gfree_l_cq00h = 0;
  dut->pfree_l_cq00h = 0;
  clearAll(dut->gfree_cq01h, NG);
  clearAll(dut->gfree_sec_cq01h, RENAME_NS ? NG * RENAME_NS : NG);
  clearAll(dut->pfree_cq01h, NP);
  dut->rsl_cq02h = dut->rel_cq02h = 0;
  dut->rsl_l_cq01h = 0;
  dut->pk_l_cq01h = 0;
  dut->pk_v_cq02h = 0;
  dut->pk_s_cq02h = 0;
  dut->pk_pos_cq02h = dut->pk_w_cq02h = 0;
  clearAll(dut->rgl_cq00h, S * RP);
  clearAll(dut->rpl_cq00h, S * RP);
  clearAll(dut->ret_gwe_cq01h, S * RP);
  clearAll(dut->ret_pwe_cq01h, S * RP);
  clearAll(dut->restore_cq00h, S);
  clearAll(dut->squash_cq00h, S);
  clearAll(dut->release_cq00h, S);
  clearAll(dut->gnt_v_cq03h, P);
  clearAll(dut->gnt_idx_cq03h, P * W);
  clearAll(dut->c_wset_cq01h, NC);
  clearAll(dut->c_wnew_cq01h, NC * 2);
  clearAll(dut->cwl_cq00h, S);
  clearAll(dut->cwd_cq01h, S * 32);
}

// The go's inputs, as go_tb drives them: decq's heads and rename's and the
// ROB's registers from this cycle, the leads from the next.
void driveGo(const Core::GoLog &g, const Core::GoLog &nx) {
  for (unsigned s = 0; s != S; ++s) setBit(dut->hold_l_cq00h, s, nx.hold[s] && control != "no-hold");
  dut->sq_l_cq00h = control == "no-sq-l" ? 0u : nx.flush & ((1u << S) - 1);
  for (unsigned s = 0; s != S; ++s)
    if ((nx.flush >> s) & 1u) { sq_from[s] = (long long)core_steps + 1; sq_vis[s] = -1; ++sq_windows; }
  for (unsigned s = 0; s != S; ++s) {
    setBit(dut->dq_ev_cq01h, s, g.adm[s] != nx.adm[s]);
    setBit(dut->rob_en_cq01h, s, g.run[s] != nx.run[s] || g.reach[s] != nx.reach[s] || g.ret[s] != nx.ret[s]);
    setBit(dut->occ_cq01h, s, g.occ[s]);
    setBit(dut->occ_l_cq00h, s, nx.occ[s]);
  }
  for (unsigned s = 0; s != S; ++s) {
    const auto &q = g.adm[s];
    for (unsigned p = 0; p != H && p < q.size(); ++p) {
      setBit(dut->hv_cq01h, s * H + p, true);
      unsigned a = q[p];
      if (control == "no-write-bits") a &= ~(3u << 3);
      setField(dut->ha_cq01h, (s * H + p) * PA, PA, a);
    }
    setField(dut->run_cq01h, s * LB, LB, sat(g.run[s], LB));
    setBit(dut->reach_cq01h, s, g.reach[s]);
    setField(dut->ret_cq01h, s * LT, LT, sat(g.ret[s], LT));
  }
}

// Every candidate a random uop; the taken ones are overwritten.
void randomCandidates() {
  for (unsigned c = 0; c != NC; ++c) {
    for (unsigned i = 0; i != 3; ++i) setField(dut->c_src_cq01h, (c * 3 + i) * 4, 4, rng() & 15);
    setField(dut->c_dst_cq01h, c * 4, 4, rng() & 15);
    setField(dut->c_pguard_cq01h, c * 2, 2, rng() & 3);
    setField(dut->c_pdst_cq01h, c * 2, 2, rng() & 3);
    for (unsigned i = 0; i != 2; ++i) setField(dut->c_pq_cq01h, (c * 2 + i) * 2, 2, rng() & 3);
    setBit(dut->c_br_cq01h, c, rng() & 1);
    setField(dut->c_ckpt_cq01h, c * LC, LC, rng() % C);
    setField(dut->c_x_cq01h, c * XW, XW, rng() & ((1u << XW) - 1));
    // The ROB fill fields: random only in the ordinary run. A clock-gating
    // scenario sets only the taken ones (setPay), so their FW bits a
    // candidate don't swamp its input activity (CG-3: idle < medium < high).
    if (!cg.on())
      for (unsigned b = 0; b != FW; ++b) cfl_cur[c * FW + b] = rng() & 1u;
  }
}

// A head's fill payload (ooe_ren2's, lsb first): pc[47:32], pc[31:1], the
// group mask, imm, ilen, pred_taken, ret, mem_kind, opcode, pred_neg,
// imm_kind (piece (a)). A branch's ilen and imm from its
// fall-through and target; a store's mem_kind 1, another memop's not.
std::vector<uint64_t> fillPay(const Core::RobLog::Alloc &a) {
  const uint64_t pc = (uint64_t(a.epchi) << 32) | (uint64_t(a.pclo) << 1);
  // DEC's imm and ilen (ooe_ren2's RS imm reads them: a literal, a
  // call's link); a branch's as its target gives them.
  unsigned ilen = a.ilen & 3, imm = a.imm;
  if (a.br) {
    ilen = unsigned(((a.pcn - pc) & PCM) >> 1) - 1;
    imm = unsigned(int64_t(a.tgt - a.pcn) / 2);
    if (control == "drop-tgt-add") imm = 0;
  }
  unsigned mk = rng() & 3;
  if (a.store) mk = 1;
  else if (a.mem && mk == 1) mk = 2;
  // {ik3, pneg, op9, mk2, ret, ptaken, ilen2, imm32, gmask32, pc31:1, pc47:32} as three 64-bit words.
  std::vector<uint64_t> f(3, 0);
  auto put = [&](unsigned lsb, unsigned n, uint64_t v) {
    for (unsigned b = 0; b != n; ++b)
      if ((v >> b) & 1u) f[(lsb + b) / 64] |= uint64_t(1) << ((lsb + b) % 64);
  };
  put(0, 16, pc >> 32);
  put(16, 31, pc >> 1);
  put(47, 32, a.br ? a.gmask : a.egmask);
  put(79, 32, imm);
  put(111, 2, ilen);
  put(113, 1, a.br ? a.ptaken : rng() & 1);
  put(114, 1, a.br ? a.ret : rng() & 1);
  put(115, 2, mk);
  put(117, 9, a.opcode);
  put(126, 1, a.pred_neg);
  put(127, 3, a.imm_kind);
  return f;
}
void setPay(unsigned c, const std::vector<uint64_t> &f) {
  for (unsigned b = 0; b != FW; ++b) cfl_cur[c * FW + b] = (f[b / 64] >> (b % 64)) & 1u;
}

// A renamed head's Rename 2 attributes (ooe_rename's c_x).
unsigned attrOf(const Core::RatLog::Ren &r) {
  unsigned x = 0;
  x |= unsigned(r.atomic) << 0;
  x |= unsigned(r.cguard) << 1;
  x |= unsigned(r.cgroup == 7) << 2;
  x |= unsigned(r.nob) << 3;
  if (control != "no-reads") {
    x |= (r.greads & 7u) << 4;
    x |= unsigned(r.gmerge && control != "no-merge") << 7;
    x |= unsigned(r.pguse) << 8;
    x |= unsigned(r.plogic) << 9;
    x |= unsigned(r.pmerge) << 10;
  }
  x |= (r.cgroup == 7 ? 0u : r.cgroup & 7u) << 11;
  x |= (r.unit & 7u) << 14;
  x |= (r.pgroup & 7u) << 17;
  x |= unsigned(r.spec && control != "no-spec") << 20;
  return x;
}

// prev's retirements a cycle later, as the ROB's retire-stage register holds them.
void driveRetire() {
  std::vector<unsigned> rport(S, 0);
  for (const auto &r : prev_ret) {
    const unsigned q = r.slot * RP + rport[r.slot]++;
    setBit(dut->ret_gwe_cq01h, q, r.gwe);
    setField(dut->ret_dst_cq01h, q * 4, 4, r.dst);
    setField(dut->ret_gname_cq01h, q * GW, GW, gname(r.gname));
    setBit(dut->ret_pwe_cq01h, q, r.pwe);
    setField(dut->ret_pdst_cq01h, q * 2, 2, r.pdst);
    setField(dut->ret_pname_cq01h, q * PW, PW, r.pname);
  }
}

// Why a core stopped: the go's log missing, a restore-allocate or an
// atomic, a rename-time fault's lane without a rename (no RTL yet), the lane order, a head's write
// bits, the allocations, the takes.
enum Why { kNoLog, kRstAtomic, kFault, kOrder, kBits, kAlloc, kTook, kWalk, kDemote, kWhys };
const char *const kWhyName[kWhys] = {"no-log", "rst-atomic", "fault", "order", "write-bits", "allocs", "took", "walk-drop", "demote"};
unsigned long long why[kWhys] = {};
void stop(Why w) {
  if (g_debug) std::fprintf(stderr, "  stop %s at cycle %llu\n", kWhyName[w], cycles);
  stopped = true;
  ++stops;
  ++why[w];
}

// Rename 2's fill register against a step's allocations (rob_tb's
// driveFills): lane by lane, a nop lane its valid and slot alone; the names
// where written, a branch's record where a branch.
void checkFills(const FillDue &d) {
  for (unsigned k = 0; k != R; ++k) {
    const bool v = getBit(dut->fl_v_cq04h, k), want = k < d.a.size();
    if (v != want) { fail("fill valid differs", k, 0, v, want); continue; }
    for (unsigned s = 0; s != S; ++s)
      if (getBit(dut->fl_m_cq04h, s * R + k) != (want && d.a[k].slot == s)) fail("fill slot differs", k, s, !want, want);
    if (!v || !d.real[k]) continue;
    const auto &a = d.a[k];
    ++fills;
    auto eq = [&](const char *what, uint64_t got, uint64_t want) {
      if (got != want) fail(what, k, 0, unsigned(got), unsigned(want));
    };
    eq("fill mem", getBit(dut->fl_mem_cq04h, k), a.mem);
    eq("fill RS entries", getField(dut->fl_rs_cq04h, k * 2, 2), a.rs);
    eq("fill store", getBit(dut->fl_store_cq04h, k), a.store);
    // Piece (h): a width commit and its width (the destination's as set).
    eq("fill width commit", getBit(dut->fl_wc_cq04h, k), a.wc);
    if (a.wc) eq("fill width", getField(dut->fl_wv_cq04h, k * 2, 2), a.wv);
    eq("fill GPR write", getBit(dut->fl_gwe_cq04h, k), a.gwe);
    if (a.gwe) {
      eq("fill destination", getField(dut->fl_dst_cq04h, k * 4, 4), a.dst);
      eq("fill GPR name", getField(dut->fl_gname_cq04h, k * GW, GW), gname(a.gname));
      eq("fill old GPR name", getField(dut->fl_gold_cq04h, k * GW, GW), gname(a.gold));
      eq("fill old sections", getField(dut->fl_gsec_cq04h, k * NSB, NSB), RENAME_NS ? a.gsec : (a.gsec ? 1u : 0u));
      eq("fill new sections", getField(dut->fl_gnsec_cq04h, k * NSB, NSB), RENAME_NS ? a.gnsec : (a.gnsec ? 1u : 0u));
    }
    eq("fill predicate write", getBit(dut->fl_pwe_cq04h, k), a.pwe);
    eq("fill predicate allocation", getBit(dut->fl_palloc_cq04h, k), a.pwe);
    if (a.pwe) {
      eq("fill predicate destination", getField(dut->fl_pdst_cq04h, k * 2, 2), a.pdst);
      eq("fill predicate name", getField(dut->fl_pname_cq04h, k * PW, PW), a.pname);
      eq("fill old predicate name", getField(dut->fl_pold_cq04h, k * PW, PW), a.pold);
      eq("fill predicate free", getBit(dut->fl_pfree_cq04h, k), a.pfree);
    }
    eq("fill branch", getBit(dut->fl_br_cq04h, k), a.br);
    if (a.br) {
      ++brfills;
      eq("fill checkpoint", getField(dut->fl_ckpt_cq04h, k * LC, LC), a.ckpt);
      eq("fill prediction", getBit(dut->fl_ptaken_cq04h, k), a.ptaken);
      eq("fill ret", getBit(dut->fl_ret_cq04h, k), a.ret);
      eq("fill group mask", getField(dut->fl_gmask_cq04h, k * 32, 32), a.gmask);
      eq("fill pc[47:32]", getField(dut->fl_pchi_cq04h, k * 16, 16), a.pchi);
    }
  }
}

// The late fields (OA 626): a branch's fall-through and taken target, a
// cycle after its other fill fields.
void checkLate(const FillDue &d) {
  for (unsigned k = 0; k != R && k != d.a.size(); ++k) {
    if (!d.real[k] || !d.a[k].br) continue;
    const auto &a = d.a[k];
    if (getField64(dut->fl_pcn_cq05h, k * 48, 48) != (a.pcn & PCM))
      fail("fill fall-through", k, 0, unsigned(getField64(dut->fl_pcn_cq05h, k * 48, 48)), unsigned(a.pcn));
    if (getField64(dut->fl_tgt_cq05h, k * 48, 48) != (a.tgt & PCM))
      fail("fill target", k, 0, unsigned(getField64(dut->fl_tgt_cq05h, k * 48, 48)), unsigned(a.tgt));
  }
}

// Cycle P, driven with the leads of N, then compared.
void step(const Cycle &P, const Cycle &N) {
  const Core::GoLog &g = P.g;
  const Core::RatLog &w = P.w;
  if (!g.valid || g.adm.size() != S || !N.g.valid || N.g.adm.size() != S) { stop(kNoLog); return; }
  for (const auto &r : w.ren)
    if (r.atomic) { stop(kRstAtomic); return; }
  // A restore's rows (piece (f)): a cycle of them alone, the go stalled.
  std::vector<const Core::RatLog::Ren *> rst;
  for (const auto &r : w.ren)
    if (r.rst) rst.push_back(&r);
  if (!rst.empty() && (rst.size() != w.ren.size() || !g.lanes.empty() || rst.size() > R)) {
    fail("a restore's rows beside a take", 0, 0, unsigned(rst.size()), unsigned(w.ren.size()));
    stop(kOrder);
    return;
  }
  // An atomic at a head already moves the shares (OI-80's reserve), so the
  // core stops at its arrival there, not its rename.
  for (const auto &q : g.adm)
    for (const uint16_t a : q)
      if ((a >> 7) & 3u) { stop(kRstAtomic); return; }
  if (g.lanes.size() > R) { fail("more lanes than the width", 0, 0, unsigned(g.lanes.size()), R); stop(kOrder); return; }
  // The go's lanes, each with its rename: rename order is lane order. A
  // head with neither class bit (an exit, a decode fault) takes its lane
  // and renames nothing, so no rename logs it; any other lane is the next
  // rename, of its slot, its write bits its admission bits'.
  std::vector<const Core::RatLog::Ren *> lane(g.lanes.size(), nullptr);
  std::vector<unsigned> head(S, 0);
  unsigned gw = 0, pw = 0, j = 0;
  for (unsigned k = 0; k != g.lanes.size(); ++k) {
    const unsigned s = g.lanes[k].first, h = g.lanes[k].second;
    if (s >= S || h != head[s]++ || h >= g.adm[s].size()) { stop(kOrder); return; }
    const uint16_t a = g.adm[s][h];
    if ((a & 3u) == 0) { ++nops; continue; }
    if (j == w.ren.size() || w.ren[j].slot != s) {
      if (g_debug)
        std::fprintf(stderr, "  order: lane %u slot %u head %u, rename %u of %zu (slot %u)%s\n", k, s, h, j, w.ren.size(),
                     j < w.ren.size() ? w.ren[j].slot : 99u, P.stalls.c_str());
      if (g_debug) {
        for (const auto &x : g.lanes) std::fprintf(stderr, "    lane slot %u head %u adm %x\n", x.first, x.second, x.second < g.adm[x.first].size() ? unsigned(g.adm[x.first][x.second]) : 0xffffu);
        for (const auto &x : w.ren) std::fprintf(stderr, "    ren slot %u gwe %d\n", x.slot, int(x.gwe));
      }
      stop(w.faults ? kFault : kOrder);
      return;
    }
    const auto &r = w.ren[j++];
    if (bool((a >> 3) & 1u) != r.gwe || bool((a >> 4) & 1u) != r.pwe) { stop(w.faults ? kFault : kBits); return; }
    if (r.main == kNoEntry || bool((a >> 1) & 1u) != r.mem || bool((a >> 2) & 1u) != (r.copy != kNoEntry)) {
      stop(w.faults ? kFault : kBits);
      return;
    }
    lane[k] = &r;
    gw += r.gwe;
    pw += r.pwe;
  }
  if (j != w.ren.size() - rst.size()) { stop(w.faults ? kFault : kOrder); return; }
  for (const auto *x : rst) { gw += x->gwe; pw += x->pwe; }
  if (P.gal.size() != gw || P.pal.size() != pw) { stop(kAlloc); return; }
  for (unsigned s = 0; s != S; ++s)
    if (head[s] != g.took[s]) { stop(kTook); return; }
  // A demote (the swap test's): rename's counters past one are not yet the
  // model's (OI-428), so the core stops at the first. The parked layout's
  // one warp, alone in its core, runs through it (park-lost's stimulus).
  if ((P.demote || N.demote) && !g_demote_runs) { stop(kDemote); return; }
  // A demote's walk flush (OA 451) drops a slot's held heads with no squash
  // lead, which ooe_go's held allowances (hhold) do not see: the core stops
  // the cycle before (the swap tests', piece (f); raised in OI-428).
  for (unsigned s = 0; s != S; ++s)
    if (g.adm[s].size() - g.took[s] > N.g.adm[s].size() && !(((g.flush | N.g.flush | w.release) >> s) & 1u)) {
      stop(kWalk);
      return;
    }
  for (const auto &r : w.ret)
    if (std::count_if(w.ret.begin(), w.ret.end(), [&](const auto &x) { return x.slot == r.slot; }) > RP) {
      fail("more retirements than ports", r.slot, 0, RP + 1, RP);
      stop(kOrder);
      return;
    }

  ++cycles;
  ++core_steps;
  clearInputs();
  driveGo(g, N.g);
  // The restore-allocates: ooe_slot's load, its release (ooe_rat's), and
  // ooe_ratmap's read of the parked layout.
  const long long now = (long long)core_steps;
  if (g_debug && (long long)cores == g_dbg_core && g_dbg_lo <= now && now <= g_dbg_hi) {
    std::fprintf(stderr, "  step %lld lanes %zu ren %zu restore %d nxrestore %d flush %x nxflush %x cred %u %u %u %u pin %u %u %u %u\n", now, g.lanes.size(), w.ren.size(), int(g.restore), int(N.g.restore), g.flush, N.g.flush, g.cred[0], g.cred[1], g.cred[2], g.cred[3], g.pin[0], g.pin[1], g.pin[2], g.pin[3]);
    for (const auto &x : g.lanes) std::fprintf(stderr, "    lane s%u h%u adm %x\n", x.first, x.second, unsigned(g.adm[x.first][x.second]));
    for (const auto &x : w.ren) std::fprintf(stderr, "    ren s%u gwe %d pwe %d rst %d\n", x.slot, int(x.gwe), int(x.pwe), int(x.rst));
    std::fprintf(stderr, "    squash %x release %x restores %zu rets %zu gal %zu pal %zu gfr %zu pfr %zu\n", w.squash, w.release, w.restore.size(), w.ret.size(), P.gal.size(), P.pal.size(), P.gfr.size(), P.pfr.size());
    for (unsigned s = 0; s != S; ++s) std::fprintf(stderr, "    s%u adm %zu->%zu occ %d->%d hold %d->%d run %u reach %d ret %u\n", s, g.adm[s].size(), N.g.adm[s].size(), int(g.occ[s]), int(N.g.occ[s]), int(g.hold[s]), int(N.g.hold[s]), g.run[s], int(g.reach[s]), g.ret[s]);
  }
  dut->rsl_cq02h = rsl_due;
  dut->rel_cq02h = w.release & ((1u << S) - 1);
  for (unsigned s = 0; s != S; ++s) {
    if ((rsl_due >> s) & 1u) { rs_lag_from[s] = now; rs_cancelled[s] = 0; rq_arr[s] = now; rq_rdy[s] = -1; rq_on[s] = 0; }
    if (((w.release >> s) & 1u) && rs_lag_from[s] >= 0) { rs_lag_from[s] = -1; rs_cancelled[s] = 1; ++rst_cancel; }
    if ((w.release >> s) & 1u) { rq_arr[s] = rq_rdy[s] = -1; rq_on[s] = 0; }
  }
  if (std::any_of(rs_lag_from.begin(), rs_lag_from.end(), [](long long x) { return x >= 0; })) {
    ++rst_lag_cycles;
    rst_lag_served += !g.lanes.empty();
  }
  {
    const uint32_t qa = rm_pd | rsl_due;
    if (qa) {
      const unsigned s = unsigned(__builtin_ctz(qa));
      rm_pd = qa & ~(1u << s);
      rm_q.push_back({now + 2, s});
    }
    if (!rm_q.empty() && rm_q.front().first == now) {
      const unsigned s = rm_q.front().second;
      rm_q.erase(rm_q.begin());
      if (rq_arr[s] >= 0) rq_rdy[s] = now;
      dut->pk_v_cq02h = 1;
      dut->pk_s_cq02h = s;
      uint64_t pos = 0, wd = 0;
      for (unsigned a = 0; a != 16; ++a) {
        pos |= uint64_t(rm_lay[s][a] & 3u) << (a * 2);
        wd |= uint64_t((rm_lay[s][a] >> 2) & 3u) << (a * 2);
      }
      dut->pk_pos_cq02h = uint32_t(pos);
      dut->pk_w_cq02h = uint32_t(wd);
    }
    rsl_due = 0;
    for (const auto &x : P.rsa) {
      rsl_due |= 1u << x.first;
      rm_lay[x.first] = x.second;
    }
    // The leads, a cycle ahead: rsl's (ooe_slot's), and pk_v's by slot
    // (ooe_ratmap's). no-rsl-lead and no-pk-lead drop them: rename's gates
    // never open, and rsl_led or pk_led fires.
    if (control != "no-rsl-lead") dut->rsl_l_cq01h = rsl_due != 0;
    if (control != "no-pk-lead" && !rm_q.empty() && rm_q.front().first == now + 1)
      dut->pk_l_cq01h = 1u << rm_q.front().second;
  }
  // ooe_rs's frees (OA-644 (A)): this cycle's confirmations as ooe_rs and
  // ooe_wake give them, cn (confirms now) and cy with fin (confirms when
  // final), as many a class as the model's confirmation frees, uncapped, on
  // random entries, either form, with noise rename must not count (cy
  // without fin, fin alone); last cycle's frees past the count; their lead.
  // Control drop-confirm loses one confirmation, which the count must show.
  {
    uint64_t cn = 0, cy = 0, fin = 0;
    for (unsigned k = 0; k != 2; ++k) {
      const unsigned lo = k ? RENAME_NR : 0, hi = k ? RENAME_N : RENAME_NR;
      std::vector<unsigned> es;
      for (unsigned e = lo; e != hi; ++e) es.push_back(e);
      std::shuffle(es.begin(), es.end(), rng);
      unsigned i = 0;
      for (; i != std::min<unsigned>(P.ev.rs_conf_live[k], unsigned(es.size())); ++i) {
        if (rng() & 1) cn |= 1ull << es[i];
        else { cy |= 1ull << es[i]; fin |= 1ull << es[i]; }
      }
      for (; i != es.size(); ++i) {
        const unsigned r = rng() & 7;
        if (r == 0) cy |= 1ull << es[i];
        else if (r == 1) fin |= 1ull << es[i];
      }
    }
    if (control == "drop-confirm" && (cn | (cy & fin))) {
      const uint64_t c = cn | (cy & fin);
      const uint64_t b = c & ~(c - 1);
      cn &= ~b;
      cy &= ~b;
    }
    dut->cn_cq01h = cn;
    dut->cy_cq01h = cy;
    dut->fin_cq01h = fin;
  }
  dut->flr_cq01h = P.ev.rs_late_prev[0];
  dut->flm_cq01h = P.ev.rs_late_prev[1];
  // The live confirmations (OA 650: ooe_rename registers them itself, so
  // the model's lagged count would lag them twice).
  dut->rsf_l_cq00h = N.ev.rs_conf_live[0] || N.ev.rs_conf_live[1] || N.ev.rs_late_prev[0] || N.ev.rs_late_prev[1];
  // Last cycle's take's fill read, then this cycle's candidates.
  cfl_cur.assign(NC * FW, 0);
  if (cfl_prev.size() == NC * FW)
    for (unsigned b = 0; b != NC * FW; ++b) setBit(dut->c_fl_cq03h, b, cfl_prev[b] != 0);
  randomCandidates();
  // The lanes' allocations, one a lane in lane order (a nop lane's too).
  const bool have_a = P.a.size() == g.lanes.size();
  if (have_a)
    for (unsigned k = 0; k != g.lanes.size(); ++k)
      if (P.a[k].slot != g.lanes[k].first) { stop(kAlloc); return; }
  if (!have_a) { stop(kAlloc); return; }
  {
    std::vector<std::vector<uint64_t>> pays(g.lanes.size());
    for (unsigned k = 0; k != g.lanes.size(); ++k) pays[k] = fillPay(P.a[k]);
    std::vector<std::vector<uint64_t>> drv = pays;
    if (control == "fill-order") std::reverse(drv.begin(), drv.end());
    if (control == "late-fill") {
      std::vector<std::vector<uint64_t>> was = late_f;
      late_f = pays;
      for (unsigned k = 0; k != drv.size(); ++k) if (k < was.size()) drv[k] = was[k];
    }
    for (unsigned k = 0; k != g.lanes.size(); ++k) setPay(g.lanes[k].second * S + g.lanes[k].first, drv[k]);
  }
  for (unsigned k = 0; k != g.lanes.size(); ++k) {
    const unsigned x = g.lanes[k].second * S + g.lanes[k].first;
    // A nop lane's fields are random but its branch bit: it makes no
    // checkpoint (decq's branch bit is its admission bit's).
    if (!lane[k]) { setBit(dut->c_br_cq01h, x, false); continue; }
    const auto &r = *lane[k];
    for (unsigned i = 0; i != 3; ++i) setField(dut->c_src_cq01h, (x * 3 + i) * 4, 4, r.src[i]);
    setField(dut->c_dst_cq01h, x * 4, 4, r.dst);
    setField(dut->c_pguard_cq01h, x * 2, 2, r.pguard);
    setField(dut->c_pdst_cq01h, x * 2, 2, r.pdst);
    for (unsigned i = 0; i != 2; ++i) setField(dut->c_pq_cq01h, (x * 2 + i) * 2, 2, r.pq[i]);
    setBit(dut->c_br_cq01h, x, r.br);
    setField(dut->c_ckpt_cq01h, x * LC, LC, r.ckpt);
    setField(dut->c_x_cq01h, x * XW, XW, attrOf(r));
    // AR-24 (d): a chwidth's destination width is the one it sets.
    // no-wset (piece (h)): no head is a width commit; the fill's must differ.
    setBit(dut->c_wset_cq01h, x, r.wset && control != "no-wset");
    setField(dut->c_wnew_cq01h, x * 2, 2, r.wset ? r.wdst : rng() & 3);
  }
  // The committed width tables, at ccv_ooe's timing (piece (h), OI-469):
  // ooe_rob_w's retire lead, ooe_rat's table, then rename's lead, so a
  // change (a width commit's, a restore-allocate's load) leads CW_LAG cycles
  // after the cycle it is made in would; the table follows its lead a cycle
  // on. A launch's clear and a directed test's preset lead at once (ooe_rat
  // clears at the release, and a preset is the test's backdoor).
  // no-cw-write drops the leads.
  {
    constexpr unsigned CW_LAG = 2;
    ++cw_step;
    const uint32_t now = N.w.alloc & ~N.w.alloc_rst;
    for (unsigned s = 0; s != S && s < N.w.cw.size(); ++s)
      if ((N.w.cw_changed >> s) & 1u)
        cw_pend[s].push_back({cw_step + (((N.w.preset | now) >> s) & 1u ? 0 : CW_LAG), N.w.cw[s]});
    for (unsigned s = 0; s != S; ++s) {
      bool lead = false;
      for (auto it = cw_pend[s].begin(); it != cw_pend[s].end();)
        if (it->first == cw_step) { lead = true; cw_next[s] = it->second; it = cw_pend[s].erase(it); }
        else ++it;
      for (unsigned a = 0; a != 16; ++a) setField(dut->cwd_cq01h, s * 32 + a * 2, 2, cw_data[s][a]);
      setBit(dut->cwl_cq00h, s, lead && control != "no-cw-write");
      if (lead) cw_data[s] = cw_next[s];
    }
  }
  // Each slot's warp, ctaid and warp_in_cta: levels, the cycle's.
  for (unsigned s = 0; s != S && s < P.swarp.size(); ++s) {
    // slot-rot: each slot shows the next one's.
    const unsigned q = control == "slot-rot" ? (s + 1) % S : s;
    setField(dut->swarp_cq03h, s * 5, 5, P.swarp[q]);
    setField(dut->sctaid_cq03h, s * 32, 32, P.sctaid[q]);
    setField(dut->swic_cq03h, s * 5, 5, P.swic[q]);
  }
  // ooe_rs's grant, for the group three steps back.
  driveGrant(past.size() >= 3 ? &past[past.size() - 3] : nullptr);
  // ooe_rat's events, as rat_tb drives them.
  rs_line.push_back(w.restore);
  const size_t lag = control == "restore-late" ? 8 : 1;
  std::vector<std::pair<unsigned, unsigned>> due;
  if (rs_line.size() > lag) { due = rs_line.front(); rs_line.erase(rs_line.begin()); }
  for (const auto &r : due) {
    if (control == "drop-restore") continue;
    setBit(dut->restore_cq00h, r.first, true);
    setField(dut->restore_ckpt_cq00h, r.first * LC, LC, r.second);
    if (sq_from[r.first] >= 0 && sq_vis[r.first] < 0) sq_vis[r.first] = (long long)core_steps + 2;
  }
  for (unsigned s = 0; s != S; ++s) {
    setBit(dut->squash_cq00h, s, (w.squash >> s) & 1u);
    setBit(dut->release_cq00h, s, (w.release >> s) & 1u);
    // A squash to retirement or a release rewrites the maps on the same
    // path (ooe_rat's whole-map write), and closes the window as a restore.
    if ((((w.squash | w.release) >> s) & 1u) && sq_from[s] >= 0 && sq_vis[s] < 0) sq_vis[s] = (long long)core_steps + 2;
  }
  std::vector<unsigned> rport(S, 0);
  for (const auto &r : w.ret) {
    const unsigned q = r.slot * RP + rport[r.slot]++;
    setBit(dut->rgl_cq00h, q, r.gwe);
    setBit(dut->rpl_cq00h, q, r.pwe);
  }
  driveRetire();
  // The free lists: this cycle's frees, the next one's lead.
  if (control != "drop-free") {
    // With sections the GPR list takes the section frees, and returns rows itself.
    if (RENAME_NS) {
      for (const auto &f : P.gsf)
        for (unsigned j = 0; j != RENAME_NS; ++j)
          if ((f.sec >> j) & 1u) setBit(dut->gfree_sec_cq01h, f.row * RENAME_NS + j, true);
    } else {
      for (unsigned p : P.gfr) setBit(dut->gfree_cq01h, p, true);
    }
    for (unsigned p : P.pfr) setBit(dut->pfree_cq01h, p, true);
  }
  dut->gfree_l_cq00h = !(RENAME_NS ? N.gsf.empty() : N.gfr.empty()) && control != "no-lead";
  dut->pfree_l_cq00h = !N.pfr.empty() && control != "no-lead";
  frees += P.gfr.size() + P.pfr.size();
  dut->ooe_core_clk = 0;
  dut->eval();

  // Before the edge: the restore's lead to ooe_rat (rstl), and its map
  // request (rq) two edges after its last registers.
  {
    const unsigned want = rst.empty() ? 0u : 1u << rst[0]->slot;
    if (dut->rstl_cq02h != want) fail("restore lead differs", 0, 0, dut->rstl_cq02h, want);
    for (unsigned s = 0; s != S; ++s) {
      const bool rq = (dut->rq_cq02h >> s) & 1u, wq = rs_fin[s] >= 0 && now == rs_fin[s] + 2;
      if (rq != wq) fail("restore map request differs", s, 0, rq, wq);
      if (rq && rs_cancelled[s]) fail("restore map request after its slot's release", s, 0, rq, 0);
    }
    for (unsigned s = 0; s != S; ++s)
      if ((w.release >> s) & 1u) { rs_g[s] = rs_p[s] = 0; }
    if (g_debug && !rst.empty()) std::fprintf(stderr, "  restore rows %zu slot %u at step %lld\n", rst.size(), rst[0]->slot, now);
    if (!rst.empty()) {
      if (rs_cancelled[rst[0]->slot]) fail("restore lane after its slot's release", rst[0]->slot, 0, 1, 0);
      rs_lag_from[rst[0]->slot] = -1;
    }
    for (const auto *x : rst) {
      rs_g[x->slot] += x->gwe;
      rs_p[x->slot] += x->pwe;
    }
    if (!rst.empty() && rs_g[rst[0]->slot] == 16 && rs_p[rst[0]->slot] == 4) {
      rs_fin[rst[0]->slot] = now;
      rs_g[rst[0]->slot] = rs_p[rst[0]->slot] = 0;
      rq_on[rst[0]->slot] = 0;
      rq_arr[rst[0]->slot] = rq_rdy[rst[0]->slot] = -1;
      ++rst_done;
    }
  }
  if (g_debug && (g.restore || N.g.restore || dut->rsl_cq02h || dut->pk_v_cq02h || dut->rstl_cq02h || !rst.empty()))
    std::fprintf(stderr, "  cycle %llu step %lld: restore %d->%d rsl %x pk %d/%u rstl %x rst %zu took %u %u %u %u lanes %zu\n", cycles, now,
                 int(g.restore), int(N.g.restore), unsigned(dut->rsl_cq02h), int(dut->pk_v_cq02h), unsigned(dut->pk_s_cq02h),
                 unsigned(dut->rstl_cq02h), rst.size(), g.took[0], g.took[1], g.took[2], g.took[3], g.lanes.size());
  // Before the edge: the go's takes, per slot a thermometer.
  for (unsigned s = 0; s != S; ++s) {
    unsigned t = 0;
    for (unsigned r = 0; r != R; ++r) t += getBit(dut->take_cq02h, s * R + r);
    for (unsigned r = 0; r != R; ++r)
      if (getBit(dut->take_cq02h, s * R + r) != (r < t)) fail("take is no thermometer", s, r, t, 0);
    if (t != g.took[s]) fail("take differs", s, 0, t, g.took[s]);
    if (sq_from[s] >= 0 && (long long)core_steps >= sq_from[s]) {
      const long long now = (long long)core_steps;
      if (sq_vis[s] >= 0 && now >= sq_vis[s]) {
        // The maps hold the restore: the window closes at the slot's next take.
        if (t) {
          sq_lo = sq_lo < 0 ? now - sq_vis[s] : std::min(sq_lo, now - sq_vis[s]);
          ++sq_closed;
          sq_from[s] = -1;
        }
      } else if (t) {
        if (++mismatches <= 8)
          std::fprintf(stderr, "cycle %llu: CCV rename_after_restore failed: slot %u takes %u before its restore reaches ooe_rat (step %lld, maps at %lld)\n",
                       cycles, s, t, now, sq_vis[s]);
        sq_from[s] = -1;
      }
    }
    if (getField(dut->al_n_cq02h, s * LA, LA) != t) fail("allocation count differs", s, 0, getField(dut->al_n_cq02h, s * LA, LA), t);
    takes += t;
  }
  // Rename's counters as the go reads them: each credit on time (the
  // lagged counter less its lagged take), each slot's unmet floor and room.
  for (unsigned r = 0; r != 4; ++r) {
    if (r == 3 && g.cred[3] >= 1000) continue;   // predicates not renamed
    const unsigned got = getField(dut->chk_cred_cq04h, r * 8, 8);
    if (got != g.cred[r]) fail("credit differs", r, 0, got, g.cred[r]);
  }
  for (unsigned s = 0; s != S; ++s) {
    auto chk = [&](const char *what, const auto &port, unsigned want) {
      const unsigned got = getField(port, s * LU, LU);
      if (got != sat(want, LU)) fail(what, s, 0, got, sat(want, LU));
    };
    if (std::getenv("RENAME_VERBOSE") && mismatches < 3 &&
        (getField(dut->chk_unmet_g_cq04h, s * LU, LU) != sat(s < g.unmet_on_g.size() ? g.unmet_on_g[s] : g.unmet_g[s], LU) ||
         getField(dut->chk_room_g_cq04h, s * LU, LU) != sat(g.room_g[s], LU)))
      std::fprintf(stderr, "  step %llu of core %llu: slot %u occ %d unmet_g %u room_g %u, rtl %u %u\n", core_steps, cores, s,
                   int(g.occ[s]), g.unmet_g[s], g.room_g[s], getField(dut->chk_unmet_g_cq04h, s * LU, LU),
                   getField(dut->chk_room_g_cq04h, s * LU, LU));
    // OI-114's registered form: the check ports are the unmet floors as
    // formed this cycle, before ooe_rename's register.
    chk("unmet GPR floor differs", dut->chk_unmet_g_cq04h, s < g.unmet_on_g.size() ? g.unmet_on_g[s] : g.unmet_g[s]);
    chk("unmet predicate floor differs", dut->chk_unmet_p_cq04h, s < g.unmet_on_p.size() ? g.unmet_on_p[s] : g.unmet_p[s]);
    chk("GPR room differs", dut->chk_room_g_cq04h, g.room_g[s]);
    chk("predicate room differs", dut->chk_room_p_cq04h, g.room_p[s]);
  }
  ++counted;
  tick();
  prev_ret = w.ret;
  // Rename 2's fill leads, a cycle after the take: some lane, a branch.
  {
    bool l = false, bl = false;
    for (unsigned k = 0; k != g.lanes.size(); ++k) { l = true; bl |= lane[k] && lane[k]->br; }
    if (dut->fl_l_cq03h != l) fail("fill lead differs", 0, 0, dut->fl_l_cq03h, l);
    if (dut->fl_brl_cq03h != bl) fail("fill branch lead differs", 0, 0, dut->fl_brl_cq03h, bl);
  }
  // The fills of the take two edges back.
  // (The take's edge, then this one: the step before's fills.)
  if (!fdue.empty()) checkFills(fdue.back());
  if (fdue.size() >= 2) checkLate(fdue[fdue.size() - 2]);
  {
    FillDue d;
    d.a = P.a;
    for (unsigned k = 0; k != g.lanes.size(); ++k) d.real.push_back(lane[k] != nullptr);
    fdue.push_back(d);
    if (fdue.size() > 2) fdue.erase(fdue.begin());
  }
  cfl_prev = cfl_cur;

  // ooe_rendep's stage register: the group a step back, its group ahead two.
  if (!past.empty()) compareRows(past.back(), past.size() >= 2 ? &past[past.size() - 2] : nullptr);
  if (past.size() >= 2) comparePay(past[past.size() - 2]);
  past.push_back(P.y);
  if (past.size() > 3) past.erase(past.begin());

  // After it: the Rename 1 register, lane by lane; a nop lane writes nothing;
  // a restore's lanes (q_rst) its fresh rows alone.
  for (unsigned k = 0; k != R; ++k)
    if (getBit(dut->q_rst_cq03h, k) != (k < rst.size())) fail("restore lane differs", k, 0, getBit(dut->q_rst_cq03h, k), k < rst.size());
  // OA 720's queue checks read the DUT's own restore lanes (q_rst, its slot
  // in q_slot), not the model's, so a late start in the RTL shows
  // (restore-late-start). The model's last lanes cleared the slot above.
  {
    const bool dq = dut->q_rst_cq03h != 0;
    const unsigned ds = dq ? unsigned(getField(dut->q_slot_cq03h, 0, LS)) : 0u;
    if (dq && ds < S && !rq_on[ds] && rq_arr[ds] >= 0) {
      const long long wt = rq_rdy[ds] >= 0 ? now - rq_rdy[ds] : now - rq_arr[ds];
      const unsigned bnd = (16 + R - 1) / R + 1, most = (4 - 1) * bnd;   // CCV_RAU_MIG_MAX 4, V-64's bound
      rq_on[ds] = 1;
      ++rq_starts;
      rq_wait_max = std::max<unsigned long long>(rq_wait_max, (unsigned long long)wt);
      if (wt > (long long)most) failQueue("restore waited in the queue past (MIG_MAX - 1) x V-64", ds, unsigned(wt), most);
    }
    if (!dq && std::none_of(rq_on.begin(), rq_on.end(), [](char c) { return c != 0; })) {
      int fr = -1;
      for (unsigned q = 0; q != S; ++q)
        if (rq_arr[q] >= 0 && (fr < 0 || rq_arr[q] < rq_arr[fr])) fr = int(q);
      if (fr >= 0 && rq_rdy[fr] >= 0 && rq_rdy[fr] <= now) failQueue("restore queue idle with its front ready", unsigned(fr), 0, 1);
    }
  }
  if (!rst.empty()) {
    for (unsigned k = 0; k != R; ++k) {
      const bool v = getBit(dut->q_v_cq03h, k), want = k < rst.size();
      if (v != want) { fail("restore lane valid differs", k, 0, v, want); continue; }
      if (!v) continue;
      const auto &r = *rst[k];
      ++rst_rows;
      auto eq = [&](const char *what, unsigned got, unsigned want) {
        if (got != want) fail(what, k, 0, got, want);
      };
      eq("restore slot", getField(dut->q_slot_cq03h, k * LS, LS), r.slot);
      eq("restore GPR write", getBit(dut->q_gwe_cq03h, k), r.gwe);
      eq("restore predicate write", getBit(dut->q_pwe_cq03h, k), r.pwe);
      if (r.gwe) {
        eq("restore destination", getField(dut->q_dst_cq03h, k * 4, 4), r.dst);
        eq("restore GPR name", getField(dut->q_gname_cq03h, k * GW, GW), gname(r.gname));
      }
      if (r.pwe) {
        eq("restore predicate destination", getField(dut->q_pdst_cq03h, k * 2, 2), r.pdst);
        eq("restore predicate name", getField(dut->q_pname_cq03h, k * PW, PW), r.pname);
      }
    }
    return;
  }
  for (unsigned k = 0; k != R; ++k) {
    const bool v = getBit(dut->q_v_cq03h, k), want = k < g.lanes.size();
    if (v != want) { fail("lane valid differs", k, 0, v, want); continue; }
    if (!v) continue;
    if (!lane[k]) {
      if (getField(dut->q_slot_cq03h, k * LS, LS) != g.lanes[k].first)
        fail("nop lane's slot", k, 0, getField(dut->q_slot_cq03h, k * LS, LS), g.lanes[k].first);
      if (getBit(dut->q_gwe_cq03h, k) || getBit(dut->q_pwe_cq03h, k)) fail("a nop lane writes", k, 0, 1, 0);
      continue;
    }
    const auto &r = *lane[k];
    ++lanes;
    auto eq = [&](const char *what, unsigned i, unsigned got, unsigned want) {
      if (got != want) fail(what, k, i, got, want);
    };
    eq("slot", 0, getField(dut->q_slot_cq03h, k * LS, LS), r.slot);
    eq("GPR write", 0, getBit(dut->q_gwe_cq03h, k), r.gwe);
    eq("predicate write", 0, getBit(dut->q_pwe_cq03h, k), r.pwe);
    eq("branch", 0, getBit(dut->q_br_cq03h, k), r.br);
    if (r.gwe) { eq("destination", 0, getField(dut->q_dst_cq03h, k * 4, 4), r.dst); ++names; }
    if (r.gwe) {
      const unsigned got = getField(dut->q_gname_cq03h, k * GW, GW);
      if (g_debug && got != gname(r.gname))
        std::fprintf(stderr, "  lane %u slot %u wdst %u wset %d atomic %d merge %d src %u %u %u reads %x wsrc %u %u %u pold %u\n",
                     k, r.slot, r.wdst, r.wset, r.atomic, r.gmerge, r.psrc[0], r.psrc[1], r.psrc[2], r.greads,
                     r.wsrc[0], r.wsrc[1], r.wsrc[2], r.pold);
      eq("new GPR name", 0, got, gname(r.gname));
    }
    if (r.pwe) { eq("predicate destination", 0, getField(dut->q_pdst_cq03h, k * 2, 2), r.pdst); ++pnames; }
    if (r.pwe) eq("new predicate name", 0, getField(dut->q_pname_cq03h, k * PW, PW), r.pname);
    if (r.br) eq("checkpoint", 0, getField(dut->q_ckpt_cq03h, k * LC, LC), r.ckpt);
    for (unsigned i = 0; i != 3; ++i) eq("source read", i, getField(dut->q_g_cq03h, (k * 4 + i) * GW, GW), gname(r.psrc[i]));
    eq("old destination", 0, getField(dut->q_g_cq03h, (k * 4 + 3) * GW, GW), gname(r.pold));
    eq("guard", 0, getField(dut->q_p_cq03h, (k * 4 + 0) * PW, PW), r.ppguard);
    eq("old predicate destination", 0, getField(dut->q_p_cq03h, (k * 4 + 1) * PW, PW), r.ppold);
    for (unsigned i = 0; i != 2 && r.plogic; ++i)
      eq("predicate-logic source", i, getField(dut->q_p_cq03h, (k * 4 + 2 + i) * PW, PW), r.pqn[i]);
    // AR-24 (d): the width codes, each source's and the destination's.
    for (unsigned i = 0; i != 3; ++i) eq("source width", i, getField(dut->q_w_cq03h, k * 8 + i * 2, 2), r.wsrc[i]);
    eq("destination width", 0, getField(dut->q_w_cq03h, k * 8 + 6, 2), r.wdst);
    unsigned narrow = r.wdst != 0;
    for (unsigned i = 0; i != 3; ++i) narrow |= r.wsrc[i] != 0;
    wlanes += narrow;
  }
}

void newCore(const Core &c) {
  current = c.serial();
  cw_step = 0;
  for (unsigned s = 0; s != S; ++s) { cw_pend[s].clear(); cw_data[s] = {}; cw_next[s] = {}; }
  ++cores;
  const auto &cfg = c.config();
  const auto &gf = c.gprFree(), &pf = c.predFree();
  skip = c.slots() != S || cfg.ckpts != C || cfg.rename_width > R || cfg.retire_per_rob > RP ||
         cfg.pred_zero != (1u << PW) - 1 || cfg.sectioned != (RENAME_NS != 0) ||
         (RENAME_NS && (cfg.full_rows || cfg.place != 0 || cfg.cand != 2 || cfg.cand_lag != 2 || !cfg.cand_return || !cfg.cand_indep ||
                        cfg.cand_indep_pend == g_pend_follows ||
                        !cfg.cand_home || !cfg.ret_late)) || !cfg.rename_preds || gf.capacity() != NG || pf.capacity() != NP ||
         gf.bufferCap() != FB || gf.banks() != FK || pf.bufferCap() != FB || pf.banks() != FK || c.rsEntries() != N ||
         c.rsRcuEntries() != NR || cfg.ren_floor != FLG || cfg.ren_ceil != CLG || cfg.pred_ren_floor != FLP ||
         cfg.pred_ren_ceil != CLP || cfg.restore_lag != 3 ||
         // rename_one_warp 1 and 2 are model-only (OA 710, OI-435): ooe_go builds 0.
         cfg.rename_one_warp != Config().rename_one_warp;
  // A core stopped mid-run may leave a group in flight, whose grant never
  // comes: the reset is raised first (its retirements unneeded).
  const bool was_stopped = stopped;
  skipped += skip;
  model_only += cfg.rename_one_warp != Config().rename_one_warp;
  fp_held = cfg.foot_min == Config().foot_min;
  imm_held = cfg.core_id == ccv::prov::kCoreId && !cfg.inject_no_call_link;
  if (g_debug && !skip)
    std::fprintf(stderr, "core %llu benched: slots %u sectioned %d place %u\n", cores, c.slots(), cfg.sectioned, cfg.place);
  stopped = false;
  have_prev = have_cur = false;
  // The last core's retirements leave ooe_rat's retire stage as its leads
  // said, then the reset.
  clearInputs();
  if (was_stopped) {
    // Its inputs are no longer the model's, so the RTL's input assertions
    // are off until the reset (flopped, RST-1: two edges) holds it.
    ctx->assertOn(false);
    dut->ooe_rst_r00h = 1;
    tick();
    tick();
    ctx->assertOn(true);
  }
  driveRetire();
  tick();
  prev_ret.clear();
  past.clear();
  fdue.clear();
  cfl_cur.clear();
  cfl_prev.clear();
  late_f.clear();
  core_steps = 0;
  rs_line.clear();
  rsl_due = rm_pd = 0;
  rm_q.clear();
  rs_g.assign(S, 0);
  rs_p.assign(S, 0);
  rs_fin.assign(S, -1);
  rs_lag_from.assign(S, -1);
  rq_arr.assign(S, -1);
  rq_rdy.assign(S, -1);
  rq_on.assign(S, 0);
  rs_cancelled.assign(S, 0);
  sq_from.assign(S, -1);
  sq_vis.assign(S, -1);
  // The flopped reset (RST-1), as go_tb's: its last edge is the model's
  // first clock, so the rotation starts where the model's does. The free
  // lists refill an edge later than the model's, at the end of the first
  // cycle, which allocates nothing.
  clearInputs();
  dut->ooe_rst_r00h = 1;
  tick();
  tick();
  dut->ooe_rst_r00h = 0;
  tick();
  if (!skip && (!gf.cycleFrees().empty() || !pf.cycleFrees().empty())) fail("a free before a core's first cycle", 0, 0, 1, 0);
}

void pre(const Core &c) {
  if (c.serial() != current) { newCore(c); return; }
  if (skip || stopped || !have_cur) return;
  // cur's whole free interval is in.
  cur.gal = c.gprFree().cycleAllocs();
  cur.gfr = c.gprFree().cycleFrees();
  cur.gsf = c.cycleSecFrees();
  if (g_debug) {
    static std::map<std::string, uint64_t> last;
    cur.stalls.clear();
    if (last.size() > c.counters.size()) last.clear();
    for (const auto &[k, v] : c.counters)
      if (k.rfind("stall.", 0) == 0 && v != last[k]) cur.stalls += " " + k + "+" + std::to_string(v - last[k]);
    last = c.counters;
  }
  cur.pal = c.predFree().cycleAllocs();
  cur.pfr = c.predFree().cycleFrees();
  if (have_prev) step(prev, cur);
  prev = cur;
  have_prev = true;
  have_cur = false;
}

void post(const Core &c) {
  if (c.serial() != current) newCore(c);   // a core no pre-cycle hook saw: skipped below
  if (g_debug)
    for (const auto &a : c.slotLog().alloc)
      if (a.op == ccv::ooe::kAllocRestoreAlloc && (skip || stopped)) {
        const auto &f = c.config();
        std::fprintf(stderr, "  unbenched restore: core %llu skip %d slots %u ckpts %u w %u preds %d ns %d NG %u N %u floor %u ceil %u lag %u\n", cores, int(skip), c.slots(), f.ckpts, f.rename_width, int(f.rename_preds), int(f.sectioned), c.gprFree().capacity(), c.rsEntries(), f.ren_floor, f.ren_ceil, f.restore_lag);
      }
  if (skip) return;
  if (stopped) return;
  cur.g = c.goLog();
  cur.w = c.ratLog();
  cur.y = snapGroup(c);
  cur.ev = c.renEvents();
  cur.a = c.robLog().alloc;
  cur.swarp.assign(S, 0);
  cur.sctaid.assign(S, 0);
  cur.swic.assign(S, 0);
  cur.rsa.clear();
  cur.demote = !c.slotLog().demote.empty();
  for (const auto &a : c.slotLog().alloc)
    if (a.op == ccv::ooe::kAllocRestoreAlloc) {
      std::array<uint8_t, 16> l{};
      for (unsigned g = 0; g != 16; ++g) l[g] = uint8_t((c.parkedWidth(a.warp, g) << 2) | c.parkedPos(a.warp, g));
      cur.rsa.push_back({a.slot, l});
      rst_parked += std::any_of(l.begin(), l.end(), [](uint8_t x) { return x != 0; });
      if (g_debug) std::fprintf(stderr, "  restore-allocate slot %u warp %u at core %llu step %llu\n", a.slot, a.warp, cores, core_steps);
    }
  for (unsigned s = 0; s != S; ++s) {
    cur.swarp[s] = c.slotWarp(s);
    cur.sctaid[s] = c.slotCtaid(s);
    cur.swic[s] = c.slotWic(s);
  }
  have_cur = true;
}
} // namespace

int main(int argc, char **argv) {
  const unsigned seeds = argc > 1 && argv[1][0] != '-' ? unsigned(std::atoi(argv[1])) : 25;
  if (const char *c = std::getenv("RENAME_CONTROL")) control = c;
  g_pend_follows = control == "pend-follows";
  g_cw_hold0 = control == "cw-hold-0";
  {
    Config base;
    Core c(base);
    ct_rtl = ctOf(c);
  }
  ctx = std::make_unique<VerilatedContext>();
  ctx->commandArgs(argc, argv);
  std::string vcd;
  const char *dvcd = g_debug ? std::getenv("RENAME_VCD") : nullptr;
  if (cg.parse(argc, argv, vcd) || dvcd) CgRun::prepare(*ctx);
  dut = std::make_unique<Vooe_rename_tb>(ctx.get());
  if (cg.on()) cg.open(*dut, vcd);
  if (dvcd) {
    g_dvcd = std::make_unique<VerilatedVcdC>();
    dut->trace(g_dvcd.get(), 99);
    g_dvcd->open(dvcd);
  }
  // A reset before anything: a core's first tick (its retirements' leads)
  // comes before its own reset, and the registers start unknown.
  clearInputs();
  dut->ooe_rst_r00h = 1;
  tick();
  tick();
  dut->ooe_rst_r00h = 0;
  // The directed tests in the ordinary run; a scenario is the random tests'.
  g_cg_no_faults = cg.on();
  if (RENAME_NS) ooeTestRandomOver(renameSectioned);
  // OA 720: the queued restores' test's cores this build benched (the
  // ceiling build's floors skip them all), counted apart.
  const bool directed = !cg.on() && !std::getenv("RENAME_NO_DIRECTED");
  int model_fails =
      directed ? ooeTestDirectedPrePostWith(pre, post, renameConfig) + ooeTestSwapPrePostWith(pre, post, RENAME_NS ? renameSectioned : renameConfig) +
                     (RENAME_NS ? ooeTestParkedPrePostWith(pre, post, renameParked) : 0) +
                     (RENAME_NS ? ooeTestPxferPrePostWith(pre, post, renameSectioned) : 0)
               : 0;
  const unsigned long long rq_cores0 = cores - skipped;
  if (directed) model_fails += ooeTestRestoreQueuePrePostWith(pre, post, RENAME_NS ? renameSectioned : renameConfig);
  const unsigned long long rq_live = cores - skipped - rq_cores0;
  model_fails += cg.run(seeds, pre, post, renameConfig);
  cg.close();
  if (g_dvcd) { g_dvcd->close(); g_dvcd.reset(); }   // before the model it traces
  dut->final();
  std::printf("rename_after_restore: windows=%llu closed=%llu least-take-past-maps=%lld\n", sq_windows, sq_closed, sq_lo);
  std::printf("rename_tb control=%s seeds=%u cores=%llu cycles=%llu skipped=%llu stopped=%llu takes=%llu "
              "lanes=%llu nops=%llu gpr-names=%llu pred-names=%llu frees=%llu rows=%llu rob-tags=%llu pay-fields=%llu cells=%llu grp=%llu prv=%llu "
              "masked=%llu narrow-lanes=%llu fills=%llu branch-fills=%llu mismatches=%llu model_failures=%d\n",
              control.empty() ? "none" : control.c_str(), seeds, cores, cycles, skipped, stops, takes, lanes, nops, names,
              pnames, frees, rows, tags, pay_fields, cells, grp_cells, prv_cells, extra, wlanes, fills, brfills, mismatches, model_fails);
  std::printf("rename_tb restores: rows=%llu done=%llu parked=%llu lag-cycles=%llu lag-served=%llu cancelled=%llu "
              "queue-starts=%llu queue-wait-max=%llu\n", rst_rows,
              rst_done, rst_parked, rst_lag_cycles, rst_lag_served, rst_cancel, rq_starts, rq_wait_max);
  // OA 710 (1): a model-only go form is refused, and said so, never skipped silently.
  if (model_only)
    std::printf("%s: refused %llu core(s) configured rename_one_warp != 0: model-only, ooe_go builds form 0 (OA 710)\n", "rename_tb", model_only);
  std::printf("rename_tb stops:");
  for (unsigned k = 0; k != kWhys; ++k) std::printf(" %s=%llu", kWhyName[k], why[k]);
  std::printf("\n");
  // idle has no lanes; a run with no narrow width shows the widths nothing
  // OA 720: the queued restores' test, wherever this build benches it, must
  // have queued one behind another; a build with random seeds (the design's
  // own settings) must bench it.
  const bool rq_cov = !directed || (rq_live ? rq_wait_max > 0 : !seeds);
  if (!rq_cov)
    std::fprintf(stderr, "rename_tb: no restore waited in the queue (OA 720; %llu queue-test cores benched)\n", rq_live);
  const int rc = mismatches || model_fails || !rq_cov || (!cg.on() && (!lanes || !rows || !fills || (seeds && (!wlanes || !brfills)))) ? 1 : 0;
  dut.reset();
  ctx.reset();
  return rc;
}
