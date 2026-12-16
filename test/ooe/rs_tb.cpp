//===-- rs_tb.cpp - ooe_rs against the live model --------------------===//
//
// Runs the model's random unit tests (sim/ooe/ooe_test.cpp, every mode,
// and the directed tests) and drives ooe_rs with what the model's RS did in
// each core cycle (Core::wakeLog): its frees, and its allocations in order,
// each on its class's next port, with the row the model wrote: a
// dependency bit and line select for each entry already in the RS, for an
// entry allocated in the same cycle the port that took it, and whether it
// writes a register (Core::rsProduces).
//
// The RTL runs two cycles behind the model, from snapshots, so that every
// lead (OA's response OI-58) is driven before its event: the next cycle's
// allocations per port (req_l) and squash (sq_l), and the completion
// channel's valid two cycles ahead (cmpl_l: an L1 hit's confirmation is
// freed two edges after it). The confirmation leads' terms are the model's
// as they stand: the full-latency line's change at the next edge
// (Core::wakeLineChanges a cycle before), final (Core::rsFinal), issued
// (Core::rsIssued, less this cycle's grants) and the grants.
//
// After the edge, each port's registered grant must be the entry the model
// took, and no other port granted; the valid bits must be the model's, and every valid row's
// dependency bits (Core::depBit) and, where the bit is set and the
// configured penalties fit the lines, its line select (Core::cellCode).
//
// ooe_rs confirms and replays on its own (OI-45): its issued register is
// set from the grants and cleared by its replays and frees, and it reads
// wake's held misses and final bits as the model's pass read them
// (Core::wakeLog hop_msd, cf_fin); the squash's frees are driven apart.
// No entry is allocated in the cycle it is freed (rs_same_edge off, the
// go's counters never counting a free in its own cycle).
//
// Negative controls (RS_CONTROL=<name>) perturb the driving and must be
// caught: no-msd (no held miss reaches the RTL, so its replays are
// missed), drop-squash-free (a squash's frees never reach it), drop-group
// (a row's references to entries allocated in the same cycle never reach
// the RTL), no-req-lead, no-sq-lead, no-cmpl-lead and no-fin (the leads,
// and the final bits, never reach it). The rows' comparison holds column
// clearing: a valid row that kept a freed entry's bit differs. Every valid
// entry's kind and class (ooe_wake's, OA re:OI-104) are compared with what
// its allocation drove; control no-kind drives none, and must be caught.
// Control first-cycle-issue grants, to the issue register, an entry
// allocated at the last edge, whose payload (a cycle after its request,
// OA-643 (A)) has not landed: pay_landed must catch it.
//
// C9h (OA rev 372; the model's cmpl_split 8): an entry an L1 hit's
// confirmation frees stays off rename's row mask, so a row allocated at
// that edge may name it; ooe_rs clears the column at the next edge, the
// hold's. Its column flag and the new rows' bits on it are not compared at
// the free's edge (held_cols), and are at the next.
//
// The column flags (hcol_cq02h) are compared, every column after every
// edge, with their definition kept here: set when a row naming the entry is
// written, clear from the edge that frees it unless a row written at that
// edge names its next occupant. Control stale-hcol keeps the reference's
// flags through a free, and must be caught: the comparison holds clearing.
// Control drop-prv loses the group ahead's producers (prv_dep), and
// stale-live names entries ooe_rs keeps as if stale (below).
//
// The squash's decode (top piece (g); OA 631, OA 632): each allocation
// drives its port's ROB tag ({slot, rank}) and each slot's allocation
// base, from the model's ROB log; a squash drives each slot's mask and its
// lead a cycle ahead, and the entries the mask takes must be what the model
// frees (ooe_rs frees them itself; sqf_cq01h drives the rest). After each
// edge ooe_wake's squash frees (sqf_o_cq02h) are compared with the model's.
// Controls sqm-off (each mask a ROB entry off), no-sqe-lead (no mask lead)
// and tg-off (each rank one off) must be caught. RS_NODEC=1 drives no
// decode, every squash free on sqf_cq01h; drop-squash-free and no-sq-lead
// run so.
//
// The decode is registered (OA 633 (A)): the squash frees its entries a
// cycle after the mask, the model's sq_pend for that cycle, and the
// valid compare reads valid & ~pend. Control sq-grant lets the model's
// select grant a pending entry; ooe_rs's squash_no_grant assertion must
// fail by name.
//
// With --cg <scenario> <vcd> it runs that scenario (test/ooe/cg_trace.h)
// and dumps the VCD its clock-gating unit measures, checking as ever.
// Usage: rs_tb [seeds] | rs_tb --cg <scenario> <vcd>
//===----------------------------------------------------------------------===//
#include "Vooe_rs_tb.h"
#include "verilated.h"
#include "cg_trace.h"
#include "ooe_core.h"

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <memory>
#include <string>
#include <vector>

using ccv::ooe::Core;

using ccv::ooe::Config;
int ooeTestDirectedHookedWith(void (*hook)(const Core &), void (*cfg)(Config &));
// The RS as built (OI-45): no entry is allocated in the cycle it is freed,
// under the go whose counters never count a free in its own cycle.
void rsConfig(Config &c) {
  c.fits_stale = 6;
  c.rs_same_edge = false;
  // sq-grant (OA 633 (A)): select may take an entry its branch squash frees
  // next cycle; ooe_rs's squash_no_grant must name the grant.
  if (const char *k = std::getenv("RS_CONTROL")) c.inject_sq_grant = std::string(k) == "sq-grant";
}

namespace {
#ifndef RS_PW
#define RS_PW 1   // ooe_rs's PW as built (cg-build.sh builds the unit's 182, ooe_pl.svh's OOE_PL_EW)
#endif
#ifndef RS_SA
#define RS_SA 4    // ooe_rs's SA and D as built (the defaults)
#endif
#ifndef RS_D
#define RS_D 36
#endif
constexpr unsigned N = RS_N, NR = RS_NR, A = RS_A, P = 2 * A, PW = RS_PW, SA = RS_SA, D = RS_D;
constexpr unsigned bits(unsigned n) { unsigned w = 0; while ((1u << w) < n) ++w; return w; }
constexpr unsigned W = bits(N), LSA = SA > 1 ? bits(SA) : 1, LD = bits(D), LR = A > 1 ? bits(A) : 1;
constexpr unsigned MT = 6;   // the model's rob_tag index bits (ccv::prov::kWRobIdx)

std::unique_ptr<VerilatedContext> ctx;
std::unique_ptr<Vooe_rs_tb> dut;
std::string control;
// Each port's payload, driven a cycle after its request (OA-643 (A)).
std::vector<uint8_t> pay_pend;
uint64_t current = 0;
std::vector<uint8_t> hcol;        // the column flags' reference
std::vector<uint8_t> kref;        // each entry's kind and class as allocated: the reference
std::vector<int> etag;            // each entry's ROB entry as allocated, slot * D + index (-1: none)
std::vector<uint8_t> sqd_last;    // the entries the decode found last cycle: ooe_rs frees them now
unsigned long long tagged = 0, decoded = 0, sqf_os = 0, tag_cores = 0;
// RS_NODEC=1: no squash decode (no mask, no lead), every squash free on
// sqf_cq01h, the path the top keeps for the others' frees; the controls
// drop-squash-free and no-sq-lead run so (the decode leaves sqf empty here).
bool nodec = false;
unsigned long long kinds = 0;     // valid entries whose kind and class were compared
constexpr unsigned NCL = RS_NC;

// A core cycle as the model ended it.
// An entry's issue slot, one-hot, from its footprint (as trio_tb's).
uint16_t homeSlot(unsigned res) {
  for (unsigned k = 0; k != 4; ++k) if (res >> k & 1) return uint16_t(1u << k);
  for (unsigned k = 0; k != 4; ++k) if (res >> (5 + k) & 1) return uint16_t(1u << (4 + k));
  return res >> 4 & 1 ? uint16_t(1u << 8) : 0;
}

struct Snap {
  std::vector<unsigned> ralloc, cidx;   // allocations in order; the entries completing
  std::vector<uint8_t> rfree, hfree, grant, valid, dep, code, prod, fin, iss, wtl3, msd, cfin, sqf, pend, conf, pcf;
  std::vector<uint8_t> kc;              // each entry's {class, kind} as ooe_wake's timers take it
  std::vector<uint16_t> home;           // and its issue slot, one-hot (RA-39 (c); trio_tb checks the payload)
  bool sq = false, cmpl = false, codes = false;
  // The squash's decode (piece (g)): each allocation's ROB entry, {slot,
  // rank among the slot's allocations, index}; each slot's allocation base
  // (its first allocation's index); the slots squashing and every ROB
  // entry they take, slot-major as ooe_rob_w's sqm_o.
  struct Tag { unsigned slot = 0, rank = 0, idx = 0; };
  std::vector<Tag> atag;
  std::vector<unsigned> alb;
  std::vector<uint8_t> sqm;
  unsigned sqs = 0;
  bool tags = false;   // the core's ROBs are the RTL's: SA slots at most, D entries
};
Snap empty() {
  Snap y;
  y.rfree.assign(N, 0); y.pend.assign(N, 0); y.hfree.assign(N, 0); y.grant.assign(N, 0); y.valid.assign(N, 0); y.dep.assign(N * N, 0);
  y.code.assign(N * N, 0); y.prod.assign(N, 0); y.fin.assign(N, 0); y.iss.assign(N, 0); y.wtl3.assign(N, 0);
  y.msd.assign(N, 0); y.cfin.assign(N, 0); y.sqf.assign(N, 0); y.conf.assign(N, 0); y.pcf.assign(N, 0); y.kc.assign(N, 0); y.home.assign(N, 0);
  y.alb.assign(SA, 0); y.sqm.assign(SA * D, 0);
  return y;
}
Snap snapCycle(const Core &c) {
  const Core::WakeLog &w = c.wakeLog();
  Snap y = empty();
  y.ralloc = w.ralloc;
  y.codes = c.wakeLinesFit();
  {
    const auto &rl = c.robLog();
    y.tags = c.config().rob_depth == D && c.slots() <= SA;
    std::vector<uint8_t> has(SA, 0);
    for (const auto &al : rl.alloc)
      if (al.slot < SA && !has[al.slot]) { has[al.slot] = 1; y.alb[al.slot] = al.idx; }
    for (unsigned e : w.ralloc) {
      Snap::Tag t;
      t.slot = c.rsSlot(e);
      t.idx = c.rsRob(e);
      for (const auto &al : rl.alloc) {
        if (al.slot != t.slot) continue;
        if (al.idx == t.idx) break;
        ++t.rank;
      }
      y.atag.push_back(t);
    }
    for (const auto &q : rl.squash) if (q.slot < SA) y.sqs |= 1u << q.slot;
    for (const auto &q : rl.sq_ent) {
      const unsigned sl = q.first >> MT, ix = q.first & ((1u << MT) - 1);
      if (sl < SA && ix < D) y.sqm[sl * D + ix] = 1;
    }
  }
  for (unsigned i = 0; i != N; ++i) {
    y.rfree[i] = w.rfree[i];
    y.hfree[i] = i < w.hfree.size() && w.hfree[i];
    y.grant[i] = i < w.grant.size() && w.grant[i];
    y.valid[i] = c.rsValid(i);
    y.pend[i] = c.rsSqPend(i);
    y.prod[i] = c.rsProduces(i);
    if (c.rsValid(i)) {
      const auto k = c.wakeKindClass(i);
      y.kc[i] = uint8_t((k.second << 2) | k.first);
      y.home[i] = homeSlot(c.rsRes(i));
    }
    // Final as ooe_wake holds it in the cycle: an entry confirmed in it was.
    y.fin[i] = c.rsFinal(i) || (i < w.conf.size() && w.conf[i]);
    y.iss[i] = c.rsIssued(i);
    y.wtl3[i] = c.rsValid(i) && c.wakeLineChanges(i, 3);
    if (w.rfree[i] && !(i < w.conf.size() && w.conf[i])) y.sq = true;
    // Confirmation's inputs as the model's pass read them in the cycle
    // (ooe_rs runs it from its own issued register and matrix, OI-45), and
    // the frees that are not confirmations: the registered squash's.
    y.msd[i] = i < w.hop_msd.size() && w.hop_msd[i];
    y.cfin[i] = i < w.cf_fin.size() && w.cf_fin[i];
    y.sqf[i] = w.rfree[i] && !(i < w.conf.size() && w.conf[i]);
    y.conf[i] = w.rfree[i] && i < w.conf.size() && w.conf[i];
    y.pcf[i] = y.conf[i] || (w.rfree[i] && i < w.sqcf.size() && w.sqcf[i]);   // rename's count: a squash's free of an entry confirming now too
    if (i < w.cmpl.size() && w.cmpl[i]) { y.cmpl = true; y.cidx.push_back(i); }
    for (unsigned j = 0; j != N; ++j) {
      y.dep[i * N + j] = c.depBit(i, j);
      y.code[i * N + j] = uint8_t(c.cellCode(i, j));
    }
  }
  return y;
}
std::vector<Snap> hist;           // the snapshots not yet driven, oldest first, and the one before
unsigned long long prev = 0;   // cells on the group granted at the last edge (prv_dep)
unsigned long long cycles = 0, cores = 0, allocs = 0, group = 0, frees = 0, reuse = 0, rows = 0, cells = 0,
                   stale = 0, mismatches = 0, held_cols = 0, lates = 0;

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
template <typename T> unsigned getField(const T &w, unsigned lsb, unsigned n) {
  unsigned v = 0;
  for (unsigned b = 0; b != n; ++b) v |= unsigned(getBit(w, lsb + b)) << b;
  return v;
}
template <typename T> void clearAll(T &w, unsigned n) { for (unsigned i = 0; i != n; ++i) setBit(w, i, false); }

CgRun cg;   // --cg <scenario> <vcd>: a clock-gating unit's bench (cg_trace.h)

void tick() {
  dut->ooe_core_clk = 0;
  dut->eval();
  cg.dump();
  dut->ooe_core_clk = 1;
  dut->eval();
  cg.dump();
}

// Each allocation of a cycle on its class's next port, in the model's
// order: the entry on each port (N for none). False if a class overflows.
bool portsOf(const Snap &y, std::vector<unsigned> &entry_of, std::vector<int> &port_of) {
  entry_of.assign(P, N);
  port_of.assign(N, -1);
  unsigned next[2] = {0, 0};
  for (unsigned e : y.ralloc) {
    const unsigned cls = e >= NR;
    if (next[cls] == A) return false;
    const unsigned p = cls * A + next[cls]++;
    port_of[e] = int(p);
    entry_of[p] = e;
  }
  return true;
}

// The completion channel's valid for a cycle's completions, a lane each.
void driveCmplLead(const Snap *c) {
  clearAll(dut->cmpl_l_cq00h, NCL);
  if (!c || control == "no-cmpl-lead") return;
  for (unsigned k = 0; k != c->cidx.size() && k != NCL; ++k) setBit(dut->cmpl_l_cq00h, k, true);
}
// Its payload, the RS entries, on the same lanes.
void drivePayload(const Snap &c) {
  clearAll(dut->cmpl_idx_cq00h, NCL * W);
  for (unsigned k = 0; k != c.cidx.size() && k != NCL; ++k)
    for (unsigned b = 0; b != W; ++b) setBit(dut->cmpl_idx_cq00h, k * W + b, (c.cidx[k] >> b) & 1u);
}

// The leads of a cycle's events (n: the next cycle's allocations and
// squash; c: the completions whose valid goes now).
void driveLeads(const Snap *n, const Snap *c) {
  clearAll(dut->req_l_cq00h, P);
  dut->sq_l_cq00h = 0;
  driveCmplLead(c);
  if (!n) return;
  std::vector<unsigned> entry_of;
  std::vector<int> port_of;
  portsOf(*n, entry_of, port_of);
  for (unsigned p = 0; p != P; ++p)
    if (entry_of[p] != N && control != "no-req-lead") setBit(dut->req_l_cq00h, p, true);
  dut->sq_l_cq00h = n->sq && control != "no-sq-lead";
}

void fail(const char *what, unsigned a, unsigned b, unsigned rtl, unsigned model) {
  if (++mismatches <= 5)
    std::fprintf(stderr, "cycle %llu: %s (%u, %u: rtl %u, model %u)\n", cycles, what, a, b, rtl, model);
}

void hook(const Core &c) {
  if (c.rsEntries() != N || c.rsRcuEntries() != NR) {
    std::fprintf(stderr, "rs_tb: the core has %u RS entries (%u RCU), the RTL %u (%u)\n", c.rsEntries(),
                 c.rsRcuEntries(), N, NR);
    std::exit(2);
  }
  if (c.serial() != current) {
    current = c.serial();
    ++cores;
    tag_cores += c.config().rob_depth == D && c.slots() <= SA;
    hcol.assign(N, 0);
    kref.assign(N, 0);
    etag.assign(N, -1);
    sqd_last.assign(N, 0);
    clearAll(dut->req_cq01h, P);
    clearAll(dut->sq_e_cq00h, SA);
    clearAll(dut->sqm_cq01h, SA * D);
    clearAll(dut->tg_cq01h, P * (LSA + LR));
    clearAll(dut->alo_cq01h, SA * D);
    clearAll(dut->sqf_cq01h, N);
    clearAll(dut->msd_cq01h, N);
    clearAll(dut->cfin_cq01h, N);
    clearAll(dut->pay_cq02h, P * PW);
    pay_pend.assign(P * PW, 0);
    driveLeads(nullptr, nullptr);
    clearAll(dut->cmpl_idx_cq00h, NCL * W);
    dut->ooe_rst_r00h = 1;
    tick();
    dut->ooe_rst_r00h = 0;
    tick();
    // Two empty cycles ahead of the core's first, so that its leads go
    // before it; and an empty one before those, for the timer leads.
    hist.assign(3, empty());
  }
  hist.push_back(snapCycle(c));
  // hist: [a - 1, a, a + 1, a + 2]; drive cycle a.
  const Snap &pm = hist[0], &y = hist[1], &n1 = hist[2], &n2 = hist[3];
  ++cycles;
  std::vector<unsigned> entry_of, entry_prev;
  std::vector<int> port_of, port_prev;
  if (!portsOf(y, entry_of, port_of)) { fail("more allocations than ports", 0, 0, A + 1, A); hist.erase(hist.begin()); return; }
  portsOf(pm, entry_prev, port_prev);   // the last edge's allocations, by port (the registered grant)
  clearAll(dut->req_cq01h, P);
  clearAll(dut->row_dep_cq01h, P * N);
  clearAll(dut->row_code_cq01h, 2 * P * N);
  clearAll(dut->grp_dep_cq01h, P * P);
  clearAll(dut->grp_code_cq01h, 2 * P * P);
  clearAll(dut->prv_dep_cq01h, P * P);
  clearAll(dut->prv_code_cq01h, 2 * P * P);
  clearAll(dut->row_prod_cq01h, P);
  clearAll(dut->akind_cq01h, 2 * P);
  clearAll(dut->acls_cq01h, 3 * P);
  clearAll(dut->home_cq01h, P * 9);
  // The payload of the last edge's allocations, a cycle after its request.
  clearAll(dut->pay_cq02h, P * PW);
  for (unsigned b = 0; b != P * PW; ++b)
    if (pay_pend[b]) setBit(dut->pay_cq02h, b, true);
  pay_pend.assign(P * PW, 0);
  clearAll(dut->tg_cq01h, P * (LSA + LR));
  clearAll(dut->alo_cq01h, SA * D);
  // The squash's decode: the entries valid now (a - 1's) whose ROB entry
  // a's squash takes. ooe_rs frees them itself; sqf drives the rest of
  // the squash's frees (the model's others: an atomic's, optb's).
  // The decode is registered (OA 633 (A)): what it finds now frees at
  // the next edge, a + 1's frees in the model; sqf leaves out the entries
  // it found last cycle, which ooe_rs frees now.
  std::vector<uint8_t> sqd(N, 0);
  if (y.tags && !nodec) {
    for (unsigned j = 0; j != N; ++j)
      if (pm.valid[j] && etag[j] >= 0 && y.sqm[unsigned(etag[j])] && !y.rfree[j]) {   // another free now: the register leaves it out
        sqd[j] = 1;
        ++decoded;
        if (!n1.rfree[j] || (j < n1.sqf.size() && !n1.sqf[j])) fail("the squash takes an entry the model keeps", j, 0, 1, 0);
      }
    for (unsigned s2 = 0; s2 != SA; ++s2)
      setBit(dut->alo_cq01h, s2 * D + y.alb[s2] % D, true);   // ooe_rob_w's alo, one-hot
  }
  for (unsigned k = 0; k != y.ralloc.size(); ++k) {
    const unsigned e = y.ralloc[k];
    if (!y.tags || port_of[e] < 0) { etag[e] = -1; continue; }
    const Snap::Tag &t = y.atag[k];
    const unsigned p = unsigned(port_of[e]);
    const unsigned rk = t.rank + (control == "tg-off" ? 1u : 0u);
    for (unsigned b = 0; b != LR; ++b) setBit(dut->tg_cq01h, p * (LSA + LR) + b, (rk >> b) & 1u);
    for (unsigned b = 0; b != LSA; ++b) setBit(dut->tg_cq01h, p * (LSA + LR) + LR + b, (t.slot >> b) & 1u);
    etag[e] = int(t.slot * D + t.idx);
    ++tagged;
  }
  for (unsigned p = 0; p != P; ++p) {
    const unsigned e = entry_of[p];
    if (e == N) continue;
    setBit(dut->req_cq01h, p, true);
    setBit(dut->row_prod_cq01h, p, y.prod[e]);
    // Its kind and class with its row; control no-kind loses them.
    kref[e] = y.kc[e];
    for (unsigned b = 0; b != 9; ++b) setBit(dut->home_cq01h, p * 9 + b, (y.home[e] >> b) & 1u);
    // A payload as an allocation's: its own bits, a mix of the allocation's
    // count (trio_tb checks what is read; this bench clocks the store).
    {
      uint64_t x = 0x9e3779b97f4a7c15ull * (allocs + 1);
      for (unsigned b = 0; b != PW; ++b) {
        if (b % 64 == 0) { x ^= x >> 31; x *= 0xbf58476d1ce4e5b9ull; x ^= x >> 29; }
        pay_pend[p * PW + b] = (x >> (b % 64)) & 1u;
      }
    }
    const unsigned k = control == "no-kind" ? 0u : y.kc[e];
    for (unsigned b = 0; b != 2; ++b) setBit(dut->akind_cq01h, p * 2 + b, (k >> b) & 1u);
    for (unsigned b = 0; b != 3; ++b) setBit(dut->acls_cq01h, p * 3 + b, (k >> (2 + b)) & 1u);
    ++allocs;
    for (unsigned j = 0; j != N; ++j) {
      if (!y.dep[e * N + j]) continue;
      const unsigned code = y.codes ? y.code[e * N + j] & 3u : 0;
      if (port_of[j] >= 0) {
        const unsigned q = unsigned(port_of[j]);
        setBit(dut->grp_dep_cq01h, p * P + q, control != "drop-group");
        setBit(dut->grp_code_cq01h, (p * P + q) * 2, code & 1u);
        setBit(dut->grp_code_cq01h, (p * P + q) * 2 + 1, (code >> 1) & 1u);
        ++group;
      } else if (port_prev[j] >= 0) {
        // Granted at the last edge: rename knew it by that group's port.
        const unsigned q = unsigned(port_prev[j]);
        setBit(dut->prv_dep_cq01h, p * P + q, control != "drop-prv");
        setBit(dut->prv_code_cq01h, (p * P + q) * 2, code & 1u);
        setBit(dut->prv_code_cq01h, (p * P + q) * 2 + 1, (code >> 1) & 1u);
        ++prev;
      } else {
        setBit(dut->row_dep_cq01h, p * N + j, true);
        setBit(dut->row_code_cq01h, (p * N + j) * 2, code & 1u);
        setBit(dut->row_code_cq01h, (p * N + j) * 2 + 1, (code >> 1) & 1u);
      }
    }
    // Rename looks a row's producers up a stage before it writes it, so a
    // row may name an entry freed now; ooe_rs masks it (the model's row
    // never does). Every allocated row names every entry freed now.
    // Likewise a stale name: rename's lookup ran on ooe_prodmap's names a
    // stage before, which an entry not valid now, or the group ahead's (its
    // names not yet rewritten), may still hold. ooe_rs masks all three; the
    // bench names every one of them in every row. Control stale-live names
    // every other entry too, which ooe_rs keeps, and must be caught: the
    // stale bits reach the comparison, so only the mask drops them.
    for (unsigned j = 0; j != N; ++j)
      if ((y.rfree[j] || !pm.valid[j] || port_prev[j] >= 0 || control == "stale-live") && !y.dep[e * N + j]) {
        setBit(dut->row_dep_cq01h, p * N + j, true);
        ++stale;
      }
  }
  for (unsigned j = 0; j != N; ++j) {
    setBit(dut->sqf_cq01h, j, y.sqf[j] && !sqd_last[j] && control != "drop-squash-free");
    setBit(dut->msd_cq01h, j, y.msd[j] && control != "no-msd");
    setBit(dut->cfin_cq01h, j, y.cfin[j]);
    frees += y.rfree[j];
    reuse += y.rfree[j] && port_of[j] >= 0;
    // The confirmation leads' terms as they stand in a.
    setBit(dut->wtl3_cq00h, j, pm.wtl3[j]);
    setBit(dut->fin_cq00h, j, control != "no-fin" && y.fin[j]);
    setBit(dut->gnt_cq01h, j, y.grant[j]);
  }
  // Control first-cycle-issue: an entry allocated at the last edge granted
  // now, alone, to the issue register, before its payload lands
  // (pay_landed). Its lead is driven a cycle ahead, as ooe_sched's, in
  // each cycle that allocates, so the grant is checked.
  static bool fci_l = false;
  dut->gnt_l_cq01h = 0;
  if (control == "first-cycle-issue") {
    if (fci_l)
      for (unsigned j = 0; j != N; ++j)
        if (port_prev[j] >= 0) {
          clearAll(dut->gnt_cq01h, N);
          setBit(dut->gnt_cq01h, j, true);
          break;
        }
    fci_l = false;
    for (unsigned j = 0; j != N; ++j) fci_l = fci_l || port_of[j] >= 0;
    dut->gnt_l_cq01h = fci_l;
  }
  // The completions arriving with this edge's valid flop: a + 1's.
  drivePayload(n1);
  driveLeads(&n1, &n2);
  // The squash register's input, a + 1's mask, and its lead, a superset of
  // its changes: a + 2's squash, or a + 1's (cleared at the edge after).
  // Control sqm-off shifts each mask a ROB entry; no-sqe-lead drops the
  // lead.
  clearAll(dut->sqm_cq01h, SA * D);
  clearAll(dut->sq_e_cq00h, SA);
  if (n1.tags && !nodec)
    for (unsigned b = 0; b != SA * D; ++b)
      if (n1.sqm[b]) setBit(dut->sqm_cq01h, control == "sqm-off" ? (b / D) * D + (b % D + 1) % D : b, true);
  if (control != "no-sqe-lead" && !nodec)
    for (unsigned s2 = 0; s2 != SA; ++s2) setBit(dut->sq_e_cq00h, s2, ((n1.sqs | n2.sqs) >> s2) & 1u);
  tick();
  // After it: every entry the squash freed now, for ooe_wake.
  for (unsigned j = 0; j != N; ++j) {
    const bool f = getBit(dut->sqf_o_cq02h, j);
    if (f != bool(y.sqf[j])) fail("ooe_wake's squash free differs", j, 0, f, y.sqf[j]);
    sqf_os += f;
  }
  // After the edge: the grants, registered, every port's.
  for (unsigned p = 0; p != P; ++p) {
    const unsigned e = entry_of[p];
    const bool v = getBit(dut->gnt_v_cq03h, p);
    if (e == N) {
      if (v) fail("a port the model did not allocate on was granted", p, 0, 1, 0);
      continue;
    }
    const unsigned idx = getField(dut->gnt_idx_cq03h, p * W, W);
    if (!v) fail("a port the model allocated on was not granted", p, e, 0, 1);
    else if (idx != e) fail("granted a different entry", p, 0, idx, e);
  }
  // The column flags' reference, then the RTL's.
  std::vector<uint8_t> named(N, 0);
  for (unsigned p = 0; p != P; ++p)
    if (entry_of[p] != N)
      for (unsigned j = 0; j != N; ++j) named[j] |= y.dep[entry_of[p] * N + j];
  for (unsigned j = 0; j != N; ++j) {
    hcol[j] = ((hcol[j] && (!y.rfree[j] || control == "stale-hcol")) || named[j]) ? 1 : 0;
    const bool h = getBit(dut->hcol_cq02h, j);
    if (y.hfree[j]) { ++held_cols; continue; }   // C9h: a row may name it until the next edge
    if (h != bool(hcol[j])) fail("column flag differs", j, 0, h, hcol[j]);
  }
  // Rename's late counts (OA-644 (A)), registered at the edge: each
  // class's frees in the cycle less its confirmations, at most 4 (TI-19's
  // cap; control late-cap takes 3).
  {
    const unsigned cap = control == "late-cap" ? 3u : 4u;
    // rs_late_lag (OA-645 L1): two registered stages, so the count at this
    // edge is the last cycle's frees.
    const Snap &ly = c.config().rs_late_lag ? pm : y;
    unsigned fr[2] = {}, cf[2] = {};
    for (unsigned i = 0; i != N; ++i) { fr[i >= NR] += ly.rfree[i]; cf[i >= NR] += ly.pcf[i]; }
    const unsigned want[2] = {fr[0] - std::min(cf[0], cap), fr[1] - std::min(cf[1], cap)};
    const unsigned got[2] = {unsigned(dut->flr_o_cq02h), unsigned(dut->flm_o_cq02h)};
    for (unsigned k = 0; k != 2; ++k) {
      lates += want[k];
      if (got[k] != want[k]) {
        fail("late free count differs", k, 0, got[k], want[k]);
        if (std::getenv("RS_DEBUG"))
          for (unsigned i = k ? NR : 0; i != (k ? N : NR); ++i)
            if (y.rfree[i] || y.conf[i] || y.iss[i] || y.hfree[i])
              std::fprintf(stderr, "  e%u rfree %u conf %u sqf %u hfree %u iss %u cfin %u prod %u valid %u\n", i, y.rfree[i],
                           y.conf[i], y.sqf[i], y.hfree[i], y.iss[i], y.cfin[i], y.prod[i], y.valid[i]);
      }
    }
  }
  // After it: the valid bits and every valid row.
  for (unsigned i = 0; i != N; ++i) {
    // valid_out is the scheduler's: an entry waiting on its squash's free
    // is masked (OA 633 (A)), as the model's select skips it.
    const bool v = getBit(dut->valid_out_cq02h, i);
    const bool mv = y.valid[i] && !(y.pend[i] && !nodec);   // no decode, no mask
    if (v != mv) { fail("valid differs", i, 0, v, mv); continue; }
    if (!v) continue;
    ++rows;
    ++kinds;
    const unsigned k = getField(dut->kind_o_cq02h, i * 2, 2) | getField(dut->cls_o_cq02h, i * 3, 3) << 2;
    if (k != kref[i]) fail("kind and class differ", i, 0, k, kref[i]);
    for (unsigned j = 0; j != N; ++j) {
      const bool d = getBit(dut->dep_cq02h, i * N + j);
      if (y.hfree[j] && port_of[i] >= 0) continue;   // C9h: cleared at the next edge, compared there
      if (d != bool(y.dep[i * N + j])) { fail("dependency bit differs", i, j, d, y.dep[i * N + j]); continue; }
      if (!d || !y.codes || y.pend[i]) continue;   // a squashed row, dead until its free
      ++cells;
      const unsigned code = getField(dut->code_cq02h, (i * N + j) * 2, 2);
      if (code != y.code[i * N + j]) fail("line select differs", i, j, code, y.code[i * N + j]);
    }
  }
  sqd_last = sqd;
  hist.erase(hist.begin());
}
} // namespace

int main(int argc, char **argv) {
  const unsigned seeds = argc > 1 && argv[1][0] != '-' ? unsigned(std::atoi(argv[1])) : 25;
  if (const char *c = std::getenv("RS_CONTROL")) control = c;
  if (const char *c = std::getenv("RS_NODEC")) nodec = std::string(c) == "1";
  ctx = std::make_unique<VerilatedContext>();
  ctx->commandArgs(argc, argv);
  std::string vcd;
  if (cg.parse(argc, argv, vcd)) CgRun::prepare(*ctx);
  dut = std::make_unique<Vooe_rs_tb>(ctx.get());
#ifdef RS_CHECK   // the CCV_CHECK_RS build (run-rtl.sh) has the control port; check-cg's has not
  // free1 (OA 650): allocation at free+1; ooe_rs's free2 must fire.
  dut->ctl_free1 = control == "free1";
  // rank (OA 657): every class's last grant count read as 0; pick_split must fire.
  dut->ctl_rank = control == "rank";
#endif
  if (cg.on()) cg.open(*dut, vcd);
  // The directed tests in the ordinary run; a scenario is the random tests'.
  const int model_fails = (cg.on() ? 0 : ooeTestDirectedHookedWith(hook, rsConfig)) + cg.run(seeds, nullptr, hook, rsConfig);
  cg.close();
  dut->final();
  std::printf("rs_tb control=%s seeds=%u cores=%llu cycles=%llu allocs=%llu in-group=%llu frees=%llu "
              "same-edge=%llu rows=%llu cells=%llu stale=%llu kinds=%llu held-cols=%llu tag-cores=%llu tagged=%llu decoded=%llu "
              "wake-frees=%llu lates=%llu mismatches=%llu model_failures=%d\n",
              control.empty() ? "none" : control.c_str(), seeds, cores, cycles, allocs, group, frees, reuse,
              rows, cells, stale, kinds, held_cols, tag_cores, tagged, decoded, sqf_os, lates, mismatches, model_fails);
  const int rc = mismatches || model_fails ? 1 : 0;
  dut.reset();
  ctx.reset();
  return rc;
}
