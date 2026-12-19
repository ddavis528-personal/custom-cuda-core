//===-- bctl_tb.cpp - dcu_bctl bench: one bank's arbitration and predictor --===//
//
// Drives one bank (BANK 0 at the unit's size) as the block does: each slot's
// lead on the channel's wires in H+1 (at most one naming the bank a cycle,
// MIU's A2; the others name other banks), its set from its dcu_cap in D0, its
// payload (req_id, pa_fold, drop) in D1, and dcu_btag's tag result in D2
// (noise on every wire that carries no lookup). MIU's entry credits bound
// the lookups in the bank to the queue's depth: a lead spends one, ent_ret
// returns one, a drop is refunded by MIU. dcu_fix asks for accesses and
// holds each until fxg shows it.
//
// A value model of the bank (the DCU tab's slice 1, "Bank arbitration" and
// "LRU and the predictor", as the DCU model's schedule() and serveLook()
// state them) is checked every cycle: the SRAM's ce, address and we and
// fxg; the answer carry (av, req_id, slot, late); the misses (mv); ent_ret;
// and the PLRU victim of a set the bench names. The bench keeps the tags
// (which line each way holds) and the fold table it preloads through the
// write port; lines in a set share folds often, so lookups mispredict,
// fold-match miss and no-match miss.
//
// Slice 2 (DI-36): every lookup holds a queue entry, its payload (line,
// op, exclusive, fold) on D1's wires from the slots' dcu_cap flops. The
// bench plays dcu_mshr: each lookup presented at D2 (dv) that missed gets an
// outcome a cycle on (placed, or waiting with a cause; a miss behind this
// cycle's wait waits for bank order), and the bank's retry offer (rov, its
// stamp and payload, checked against the model's miss-wait FIFO) is granted
// a cycle on at random, its outcome two cycles after the grant. The credits
// follow the entries: back at a waiter's access, a granted hit's D2, or a
// placement.
//
// Random mode covers: every arbitration outcome (re-read, aged waiter,
// fix, new lookup, waiter), the bypass of an empty queue,
// the queue at its deepest (two credits short, held by the pipeline), drops
// freeing the cycle, no-match misses freeing it, two credits due in a
// cycle, mispredicts. --cg <idle|medium|high> <vcd> runs one clock-gating
// scenario (tools/check-cg.py). --control flat (the model puts the new
// lookup ahead of the re-read), --control nofree (a dropped access keeps
// its cycle), --control order (a miss presented past the bank's waiter) and
// --control unheld (the model never holds a fill's write, DI-37) and
// --control nomargin (the model answers a lookup whose fold row was read in a
// fill's write cycle or the next at its hit slot, DI-42) must fail.
//
// Slice 2 part 1's fills (DI-39): the bench plays dcu_mshr and dcu_fill, a
// fill's lead (flv, the bank one hot) and a cycle on its payload (the set,
// fold and buffer) for a line the set does not hold. The model picks the
// victim at the payload's cycle (the lowest invalid way, else the PLRU
// victim, else the lowest way not reserved), reserves it, touches it in the
// PLRU two cycles on (seen three on), and grants the write as the RTL's order has it: a held
// write (its access at F+8 or later, K = 4) after the mispredict re-read,
// an unheld one only when nothing else takes the cycle. At W the SRAM's
// address, we, wdv and wdb are checked, and the way takes the line (the
// bench's tags and the fold table).
//
// Tag-stale marking (increment B, DI-70): the model marks every queued hit
// naming a fill's {set, way} at W, and a D2 hit whose tag read came before a
// W but whose data read comes after; a stale head asks dcu_btag for a relook
// (xv, xs, xl checked), taken in a cycle no lead names the bank, and the
// bench answers it from its tags three cycles on: a hit takes the new way, a
// miss joins the miss-wait FIFO. Every access is checked to read its own
// lookup's line (a waiter's and a re-read's at the access, a granted
// answer's at D2). --control nostale, against the build with marking off
// (dcu_bctl_nostale) and a model without it, must fail that check.
//===----------------------------------------------------------------------===//
#include "Vdcu_bctl.h"
#include "verilated.h"
#include "verilated_vcd_c.h"
#include "../../sim/generated/ccv_params.h"   // CCV_DCU_WAYPRED_BITS, the fold width

#include <algorithm>
#include <array>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <deque>
#include <map>
#include <memory>
#include <random>
#include <string>
#include <vector>

#ifndef BCTL_BK
#define BCTL_BK 0   // the bank this build drives (its strap bank_cr00h; cg-build.sh dcu_bctl_bk<k>, MA 647/649)
#endif

namespace {

constexpr unsigned kSlots = 4, kNB = 3, kWS = 9, kWays = 8, kWI = ccv::prov::kWReqMiuDcu, kWF = ccv::prov::kDcuWaypredBits, kWR = kWS - kNB;
constexpr unsigned kSets = 1u << kWR, kQD = 16, kAge = 16, kBank = BCTL_BK, kWWY = 3, kLines = 24;
constexpr uint64_t kPinLife = 48;   // the bench's longest pin (dcu_park's entries drain)

uint64_t g_seed = 0x5eed;
unsigned g_nset = kSets; // --sets N: every random set pick from the first N (default all; the stream unchanged)
// (A narrowed run is the snapshot bound's same-set stress, MA rev 566: it
// requires its own bins, fill, fill_held_waiter and fill_held_handoff, not
// the full list the default runs cover.)
bool g_nonsd = false;    // --control no_nsd (against dcu_bctl_nsd: a window loser at D2 queued fresh)
bool g_pnh = false;      // --control pay_nohold (against dcu_bctl_pnh: a payload snapshots past an older same-set waiter)
bool g_mcmark = false;   // --control mc_mark (a label: the model is unchanged)
bool g_wdsel = false;    // --control wdsel (a label, against dcu_bctl_wds: the model unchanged)
bool g_san = false;      // --control store_answer (a label, against dcu_bctl_san: the model unchanged)
bool g_lbyp = false;     // --control lead_bypass (a label, against dcu_bctl_lb: the model unchanged)
bool g_nog2 = false;     // --control no_g2 (a label, against dcu_bctl_ng2: the model unchanged)
bool g_vhp = false;      // --control victim_hit_parks (against dcu_bctl_vhp: the model's window off too)
bool g_rhd = false;   // --control reread_held (against dcu_bctl_rhd: a re-read granted ahead of a held fill)
bool g_rbk = false;   // --control reread_book (against dcu_bctl_rbk: a re-read granted beside a booking)
bool g_exh = false;   // --control exm_held (a label, against dcu_bctl_exh: the model unchanged)
bool g_wfo = false;   // --control wf_other (a label, against dcu_bctl_wfo: the model unchanged)
bool g_fnk = false;   // --control fixnokill (against dcu_bctl_fnk: the rewrite's cancel ignored)
bool g_old = false;   // --old: drive dcu_park's old bit (runs of its own: the seeded controls keep their stimulus)
bool g_pos = false;   // --control park_old_stores (a label, against dcu_bctl_pos: park's old ignored, the model unchanged)
bool g_clv = false;   // --control clean_victim (a label, against dcu_bctl_clv: vdr ignored, the model unchanged)
bool g_khd0 = false;  // --control khd0 (a label, against dcu_bctl_khd0: khd tied to 0, the model unchanged)
bool g_novf = false;  // --control novf (a label, against dcu_bctl_novf: no victim hold on khd, the model unchanged)
bool g_snh = false;   // --control store_nohold (a label, against dcu_bctl_snh: the RTL never holds a store read, the model unchanged)
bool g_wcki = false;  // --control wckignored (a label, against dcu_bctl_wcki: wck tied to 0, the model unchanged)
bool g_snp = false;   // --control store_nopin (a label, against dcu_bctl_snp: spin ignored, the model unchanged)
bool g_vf = false;       // --vf: the victim's stimulus (no-lookup stretch, head lean to a dirty victim's set; MA rev 569)
bool g_nsdAim = false;   // --nsd: a fill leads on the set of a D2 hit that lost with the FIFO empty (no_nsd's reach)
bool g_park = false;  // --park: drive dcu_park's re-read want and dcu_rarb's go (runs of its own, as --old)
bool g_pgu = false;   // --control park_unheld (a label, against dcu_bctl_pgu: the want holds nothing, the model unchanged)
constexpr unsigned kWl = 41;

template <typename W> void setBits(W &w, unsigned lsb, unsigned width, uint64_t v) {
  for (unsigned i = 0; i < width; ++i) {
    const unsigned bit = lsb + i, word = bit / 32, off = bit % 32;
    const uint32_t m = uint32_t(1) << off;
    w[word] = (v >> i) & 1 ? (w[word] | m) : (w[word] & ~m);
  }
}
int g_argc;
char **g_argv;

struct Gen {
  std::mt19937_64 r;
  explicit Gen(uint64_t s) : r(s) {}
  unsigned below(unsigned n) { return unsigned(r() % n); }
  uint64_t bits() { return r(); }
};

/// A lookup, by the cycle of its D0.
struct Look {
  bool valid = false;
  unsigned slot = 0, set = 0, rid = 0, line = 0, fold = 0;
  bool drop = false, hit = false, won = false, anym = false;
  bool held = false;            // DI-190 (A): granted, but the order compare held it (cancelled at D1)
  unsigned way = 0, pway = 0;   // indices (pway valid when anym)
  uint64_t pa = 0;              // the line, PA[47:7]
  unsigned coh = 0, op = 0;
  bool excl = false;
  bool dvp = false;             // presented to dcu_mshr at D2 (no waiter ahead)
  bool dvx = false;             // what the check expects (--control order: dvp, waiters ignored)
  int accLine = -2;             // granted: the line its way held at its access (D1)
  unsigned sti = 0;             // its store-data entry (dcu_bstd's, driven at D1)
};

enum class GK { None, New, Wait, RR, Fix, Fill, Book, Park, Evict };
struct Grant {
  GK k = GK::None;
  unsigned addr = 0, rid = 0, slot = 0;
  bool w = false;
  int line = -1;   // a fill's
  bool chg = false; // a fill's: its fold-table write gates the row whatever it holds
  bool dv = false;  // a fill's: its victim is dirty, read into dcu_wb by its EvictR
  int ln = -1;      // a waiter's or re-read's: its lookup's line
  uint64_t d2q = 0; // a waiter's: its D2 (the head's wait, DI-72)
  bool st = false;  // a waiter's: a store's read (part 3, DI-189)
  unsigned sti = 0;
};
/// A fill's write slot, from its victim pick.
struct FSlot {
  unsigned set = 0, way = 0, buf = 0, line = 0;
  uint64_t pick = 0, gone = ~uint64_t(0);   // pick: its payload's cycle (F+2)
  uint64_t wayAt = ~uint64_t(0);            // the cycle its way is known (its snapshot's + 1)
  bool yd = false;                          // held, it yielded to the port once (DI-46)
  bool pw = false;                          // it found every way reserved or pinned once
  bool pf = false;                          // a prefetch's fill (INSERT_LRU skips its touch)
  bool vv = false;                          // its victim is a valid line: its grant waits for the dirty bit (DI-256)
  uint64_t pwAt = 0;                        // the cycle it first found that
  bool dty = false;                         // its valid victim is dirty (vdr at V + 1)
  bool evd = false;                         // and has been read into dcu_wb (the EvictR)
  unsigned ent = 0;                         // its dcu_wb entry (fwent with the payload)
};
constexpr unsigned kNfw = 4, kKh = ccv::prov::kDcuFillAge;   // CCV_DCU_FILL_AGE (DI-37)
// dcu_bord's read to write, CCV_DCU_GAP: a store read granted at G is written
// at W = G + kGap, bh at W - 2 and bw at W - 1 (dcu_bctl checks both against
// its own flops, bctl_bh_own and bctl_bw_own, at its GAP, the same param).
constexpr unsigned kGap = ccv::prov::kDcuGap;
static_assert(kGap >= 5, "dcu_bord's gap is at least 5");
struct Ent {
  unsigned addr = 0, rid = 0, slot = 0;
  uint64_t d2 = 0;
  int line = -1;                // its lookup's line
  bool stale = false;           // tag-stale (DI-70)
  uint64_t inQ = 0;             // the cycle it is in the RTL's queue (its D2 + 2)
  uint64_t pa = 0;              // a relook's miss: the waiter's payload
  unsigned op = 0, fold = 0;
  bool excl = false;
  bool st = false;              // a store (its read waits here: DI-189)
  unsigned sti = 0;
};

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vdcu_bctl> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  bool flat = false, nofree = false, order = false, unheld = false, nomargin = false, nostale = false;
  bool narrow = false;   // --control narrow: the stale window W alone, RTL and model (DI-72)
  // Tag-stale (DI-70): the fills' writes by cycle, the relook's ask and the
  // one in flight (taken at a, its result at a + 3, written at a + 4).
  std::map<uint64_t, unsigned> fillAt;
  bool xvM = false;
  // The prefetcher's check (DI-232): dcu_pf_bq's head (on, its line), shown
  // this cycle and last; the ask is a check's (askPf); the check in flight
  // (taken at a: kl at a + 2, kpa at a + 3); its pop a cycle after the ask.
  // INSERT_LRU (ilru, the run's) and each fill's prefetch bit.
  Gen pg{1};
  Gen wg{2};   // dcu_wb's lines: a stream of its own, so the rest of the stimulus is as before
  Gen og{3};   // dcu_park's old bit: a stream of its own as well
  unsigned oldLeft = 0;
  bool oldNow = false;
  // dcu_park's re-read (MA revs 565-579), under --park: its want (park's
  // flop), dcu_rarb's go (rarb's flop: a cycle after the want, unless the
  // bank's bkw or fhq withholds it or rarb picks another bank) and the entry
  // (a way pinned 8 cycles or more, no fill's, held pinned past its access).
  // A stream of its own: the other runs keep their stimulus.
  Gen kpg{0x9a2c};
  // The EvictR (DI-256): dcu_btag's dirty bits at V + 1 (vdr), dcu_wb's
  // buffer offer (wof, a level dropped the cycle after the read's vr), the
  // read's grant cycle and entry (vent at G and G + 1) and ewt's next value.
  // A stream of its own. (Its read at G is an access, so nothing is granted
  // at G: its fill writes at G + 2 at the earliest, dcu_wb's contract.)
  Gen evg{0x5e1d};
  bool wofL = false, ewtExp = false;
  uint64_t evG = ~uint64_t(0);
  unsigned evEnt = 0;
  bool pkWant = false, pkGo = false, prevPk = false;
  unsigned pkSet = 0, pkWay = 0, pkRid = 0, pkSlot = 0;
  int pkLine = -1;
  uint64_t pkPinTill = 0;
  bool phOn = false, phvDrv = false, phPrev = false, askPf = false, popNow = false, popNext = false, ilru = false;
  uint64_t phLine = 0;
  // dcu_wb's buffers (DI-245, MA rev 568): a line and a live bit each, held
  // like flops, sometimes the shown head's or the check's line. khd at
  // R + 3 is the compare of R + 2's (k2's) against the check's line.
  uint64_t wbPa[2] = {0, 0};
  bool wbLv[2] = {false, false}, khdExp = false, khdVf = false;
  // A dirty victim's fill write (W) and its set: it has left the tags (a
  // read from W + 2) but is live in dcu_wb only from W + 4, so a check of
  // its set whose k2 is W + 2 or W + 3 is held (MA rev 569).
  std::vector<std::pair<uint64_t, unsigned>> vfW;
  int lastVfSet = -1;
  bool vfStretch = false;  // the main loop's no-lookup stretch: the head leans to a pending victim only there
  bool pfree = false;    // dcu_btag's port is free this cycle (a take of the offer: DI-73)
  struct Rel { bool on = false, hit = false; uint64_t a = 0, pa = 0; unsigned set = 0, way = 0; int line = -1; };
  Rel rel, ask, krel;   // krel: the prefetcher's check in flight (DI-232)
  bool sameSet = false;   // the random run's: fills biased to the sets others hold
  // The fold table's port (DI-46): the driver's credits, its entries (the
  // cycle each is in the RTL's queue, the entries ahead then), the payload
  // to drive next cycle, and the write a credit's return answers.
  static constexpr unsigned kPc = 4;   // the port's credits (its queue holds kPc - 2)
  unsigned pcr = kPc;
  bool flood = false;   // --flood: a lead whenever a credit allows
  struct PEnt { unsigned set = 0, way = 0; uint64_t at = 0; unsigned ahead = 0; };
  std::deque<PEnt> pq;
  bool pPay = false;
  PEnt pNext;
  uint64_t pWrote = ~uint64_t(0);
  unsigned pwMax = 0, phMax = 0, hwMax = 0, pqMax = 0, qwMax = 0;
  std::map<unsigned, uint64_t> heldAt;   // a slot's buf -> when it was held (DI-37's wait)
  std::map<std::string, unsigned> cov;
  // The data SRAMs (DI-87 (1)(a), DI-88): the write sources driven (each a
  // 1,096-bit word, code word i at [i*137, (i+1)*137) = data then check),
  // the arrays' model, and the reads' rows and words due.
  static constexpr unsigned kDB = 8 * 137, kDW = (kDB + 31) / 32;
  using DWord = std::array<uint32_t, kDW>;
  std::vector<DWord> dmem = std::vector<DWord>(512);
  std::vector<bool> dknown = std::vector<bool>(512);
  DWord fixd{}, fbuf[kNfw]{};
  std::map<uint64_t, unsigned> rowDue, rdDue;
  static bool dbit(const DWord &w, unsigned i) { return (w[i / 32] >> (i % 32)) & 1; }
  // Its own generator, so the rest of the stimulus is what it was before
  // the arrays were added (the controls' first failures stay where they were).
  Gen dg{0xda7a};
  DWord randWord(Gen &g);
  // The clock-gating scenarios scale the data's own activity with the
  // work (idle holds it, CG-3 orders the inputs' activity): 0 the random
  // run (every cycle's line new), else the denominator of a change's odds.
  unsigned dataRate = 0;
  void driveData() {
    Gen &g = dg;
    if (dataRate == ~0u) return;
    for (unsigned b = 0; b < kNfw; ++b)
      if (g.below(dataRate ? dataRate : 8) == 0) fbuf[b] = randWord(g);
    if (!dataRate || g.below(dataRate) == 0) fixd = randWord(g);
    for (unsigned w = 0; w < kDW; ++w) dut->fxd_cc04h[w] = fixd[w];
    for (unsigned b = 0; b < kNfw; ++b)
      for (unsigned i = 0; i < 8; ++i)
        for (unsigned k = 0; k < 137; ++k) {
          const bool v = dbit(fbuf[b], i * 137 + k);
          const unsigned at = k < 128 ? (b * 8 + i) * 128 + k : (b * 8 + i) * 9 + (k - 128);
          uint32_t &x = k < 128 ? dut->fbd_cc04h[at / 32] : dut->fbc_cc04h[at / 32];
          x = (x & ~(1u << (at % 32))) | (uint32_t(v) << (at % 32));
        }
  }

  // Slice 2: the miss-wait FIFO (oldest first), the head's stamp, the
  // offer, the retry's grants (this cycle, one and two back) and dcu_mshr's
  // outcomes, which the bench plays.
  struct Wt { uint64_t pa = 0; unsigned rid = 0, op = 0, fold = 0, cause = 0; bool excl = false; unsigned sti = 0; };
  std::deque<Wt> W;
  uint64_t hstamp = 0;
  bool rovM = false, g0 = false, g1 = false, g2 = false, rovPrev = false;
  bool stampK = false;
  uint64_t stampOff = 0;
  unsigned wmax = 0;
  struct Out { bool v = false, wait = false; unsigned why = 0; };
  std::map<uint64_t, Out> outAt;
  struct D3 { bool v = false, miss = false, pres = false; Wt w; } d3;
  uint64_t lastPa = 0, lastCoh = 0;
  uint32_t lastFold1 = 0, lastExcl = 0;
  static uint64_t paOf(unsigned line, unsigned set) {
    return (uint64_t((line * 0x9E3779B1u) & 0xFFFFFFFFu) << 9) | uint64_t(set) << kNB | kBank;
  }

  // The bench's tags and folds: per set, each way's line (-1 invalid).
  std::array<std::array<int, kWays>, kSets> tags{};
  // dcu_btag's view (DI-72): its RMW writes a fill's tag at W+1, so a read
  // at W+1 still sees the old one (tags holds the data's line from W).
  std::array<std::array<int, kWays>, kSets> rtags{};
  int rtPend = -1, rtLine = -1;   // last cycle's W, its {set, way} and line
  static unsigned foldOf(unsigned line, unsigned set) { return (line * 7 + set) % 6; }   // < 2^kWF
  static_assert(kWF >= 3, "the bench's folds take 3 bits");

  // The model.
  std::vector<Look> L;   // by D0 cycle
  Grant G;               // this cycle's access
  std::deque<Ent> Q;
  unsigned owed = 0, qmax = 0;
  std::map<uint64_t, bool> wantEr;
  struct Ans { bool v = false; unsigned rid = 0, slot = 0; bool late = false, age = false; unsigned addr = 0; bool park = false; };
  Ans dsWant;            // the descriptor dcu_park takes a cycle after av (D4)
  bool dsDue = false;
  unsigned capLeft = 0;  // the park's cap: the cycles it stays up
  bool capNow = false;
  // dcu_park's pins (DI-155 (1)): each set's pinned ways, a random walk; the
  // answer to the set dcu_bctl checks comes a cycle on (park's flop).
  std::array<uint8_t, kSets> pinM{};
  std::array<std::array<uint64_t, 8>, kSets> pinAt{};   // when each pin was set
  std::array<std::array<uint64_t, 8>, kSets> pinOn{};   // when each pin last went from clear to set
  std::array<uint8_t, kSets> pinPrev{};
  // The store read's pin check (MA rev 578 (4)): dcu_bctl's sck (ga's set,
  // a keep copy), dcu_park's answer a cycle on (spin, a way mask), picked by
  // ga's way; the cycle after ga loads (glB) the answer is the old set's.
  uint8_t spinNext = 0, spinDrv = 0;
  unsigned gaWayB = 0;
  bool glB = true, gaUnk = false;
  uint8_t vpinNext = 0, vpinDrv = 0;
  int vpinSetNext = -1, vpinSetDrv = -1;   // the set each answer is for
  uint64_t predPick = ~uint64_t(0);   // the slot checked next cycle (named now: its pick)
  uint64_t chkPrev = ~uint64_t(0);    // the slot checked last cycle: this cycle's snapshot
  uint64_t snapPrev = ~uint64_t(0);   // the slot snapshotted last cycle (picking now)
  bool vckDue = false;
  unsigned vckWant = 0;
  // The no-park window (DI-158, MA rev 465 (b)): each cycle's sets in it
  // (the check, the snapshot, the pick) and its slots' {set, way}; the
  // check's set and whether a lead took it; the snapshot's set; each read's
  // address by its access; the answered reads, for the window's check.
  std::map<uint64_t, std::vector<unsigned>> npS, npR;
  std::map<uint64_t, std::pair<int, bool>> ckAt;
  std::map<uint64_t, int> snapSet;
  std::map<uint64_t, unsigned> rdAt;
  std::map<uint64_t, unsigned> nsdAt;   // no_nsd's diagnostic: each would-be loser's {set, way} by its D2
  std::vector<std::pair<uint64_t, unsigned>> ansAcc;
  /// An answered read's access: checked against the victims already picked
  /// (to their writes), and kept for those picked later.
  void ansRec(uint64_t a, unsigned addr) {
    for (const FSlot &f : FS)
      if (f.wayAt != ~uint64_t(0) && (f.set << kWWY | f.way) == addr && a + 3 >= f.wayAt && a < f.gone)
        fail("model: a read answered from a fill's victim inside the no-park window (DI-158), access " +
             std::to_string(a) + ", pick " + std::to_string(f.wayAt));
    ansAcc.emplace_back(a, addr);
  }
  bool npAt(uint64_t x, unsigned a) const {
    if (g_vhp) return false;
    auto s = npS.find(x);
    if (s != npS.end())
      for (unsigned v : s->second) if (v == a >> kWWY) return true;
    auto r = npR.find(x);
    if (r != npR.end())
      for (unsigned v : r->second) if (v == a) return true;
    return false;
  }
  bool prevWR = false;   // last cycle's access was a waiter's or a re-read's
  bool prev2WR = false;  // the cycle before's (its answer at av now)
  // The store-read hold a cycle early (MA rev 578 (3)): the set the
  // waiter's preload (ga) holds, the late answers' sets at G+1 and av, the
  // waiter not yet written (hn) and the hold flop as dcu_bctl keeps them.
  unsigned prevWRset = 0, prev2WRset = 0, gaSetB = 0;
  bool hnB = false, shB = true, relX4 = false;
  uint64_t relX4At = ~uint64_t(0);
  std::map<uint64_t, Ans> wantAv;
  // Part 3's stores (DI-189): dcu_bord as the bench plays it (bk, and the
  // bookings live from G + 2 to W = G + kGap), the store read's fields a cycle
  // on, the acks due. Its own generator keeps the rest of the stream.
  Gen kg{0x5707e};
  bool sgSeen = false;   // dcu_bctl's sg last cycle (its booking's set on sga now)
  bool bkNow = false, bkNext = true;   // bk now, and dcu_bctl's flop next cycle (its reset sets it)
  std::deque<std::pair<uint64_t, unsigned>> books;   // G, set
  // dcu_bord's booking pair: each booking in the entry tp names at its
  // capture (G + 2), its set held there until the entry's next booking.
  struct BookEnt { uint64_t g = 0; unsigned set = 0; bool used = false; };
  BookEnt bent[2];
  unsigned btp = 0;
  // dcu_bord's booked write as the bench plays it (DI-188, DI-240): bh at
  // W - 2, bw at W - 1, its {set, way} (bwa) from W - 1, dcu_bstm's merged
  // word (bmd) and UE (mue) at W - 1, each held until the next booking's.
  std::deque<std::pair<uint64_t, unsigned>> bkw;   // G, sga
  bool bhN = false, bwN = false, bmueN = false;
  unsigned bwaN = 0;
  // The booked write's pin check (MA rev 571 (4b)): dcu_bord's bha at W - 2
  // (random between bookings: dcu_bctl takes it only at bh), dcu_bctl's wck
  // at W - 1, dcu_park's wpin from pinM at W. A store read is held while
  // its line is pinned, so the bench never pins a write's own way at W
  // (bctl_wpin_store would fire).
  unsigned bhaN = 0, wckPrev = 0;
  uint64_t bwGN = 0, bwGPrev = 0;   // the booked write's G
  bool bwPrev = false;
  DWord bmdN{}, bmdG{};
  Gen bg{0xb00c};
  // The mispredict's re-read held behind a booking (DI-240 (a1)): it goes
  // first at the next free cycle.
  bool mph = false;
  Grant rrH;
  bool prevSt = false;
  unsigned prevSga = 0, prevSgi = 0;
  std::map<uint64_t, Ans> wantSav;
  std::array<std::array<uint8_t, kWays - 1>, kSets> pl{};
  std::multimap<uint64_t, std::pair<unsigned, unsigned>> plTouch;   // visible-from cycle -> set, way (in order)
  std::multimap<uint64_t, std::pair<unsigned, unsigned>> plFill;    // a fill's touch: after the hits' that cycle
  // Fills: the write slots, the lead sent last cycle (its payload now).
  std::vector<FSlot> FS;
  bool fLead = false;
  FSlot fNext;
  uint32_t lastFset = 0, lastFfold = 0, lastFbuf = 0;
  // The fill's fold writes per set (the last two cycles that changed its
  // entry): a granted lookup whose D0 is one of them or a cycle after takes
  // the re-read (DI-42's margin).
  std::map<unsigned, std::pair<int64_t, int64_t>> ftw;

  // The credit loop and dcu_fix.
  unsigned out = 0;      // lookups in the bank (credits spent)
  uint64_t lastLsi = 0;  // the wires held still between lookups (--cg)
  uint32_t lastRid = 0, lastFold = 0;
  // dcu_fix: 0 idle, 1 the lead now, 2 the payload now, 3 pending (granted
  // from the cycle after the payload), then a gap.
  unsigned fxs = 0;
  bool fxw = false;
  unsigned fxa = 0, fxGap = 0;
  // dcu_bctl's view of it: fw and fa (the payload's flops) and the cancel
  // fk (DCU tab slice 2 part 3; a fill's write to fa's {set, way} after the
  // read's grant, or while the write waits, makes the write a read).
  bool fwM = false, fkM = false;
  unsigned faM = 0;

  Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vdcu_bctl>(ctx.get());
    if (vcd_path) {
      vcd = std::make_unique<VerilatedVcdC>();
      dut->trace(vcd.get(), 99);
      vcd->open(vcd_path);
    }
    for (auto &s : tags) s.fill(-1);
    for (auto &s : rtags) s.fill(-1);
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
  void chkPort(bool got, bool want) {
    ++checked;
    if (got != want) fail(std::string("fwcr: got ") + (got ? "1" : "0") + " want " + (want ? "1" : "0"));
  }
  void fail(const std::string &what) {
    if (++fails <= 20) std::fprintf(stderr, "bctl: cycle %llu: %s\n", (unsigned long long)cyc, what.c_str());
  }
  void quiet() {
    dut->rv_cc01h = 0;
    dut->fwe_cc00h = 0;
    dut->flv_cc03h = 0;
    dut->fxv_cc03h = 0;
    dut->ov_cc04h = 0;
    dut->owait_cc04h = 0;
    dut->rgv_cc04h = 0;
  }
  void reset() {
    dut->bank_cr00h = kBank;   // the strap, as ccv_dcu ties it (MA 649)
    dut->rst_n = 0;
    quiet();
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();
  }

  static void plTouchRef(std::array<uint8_t, kWays - 1> &b, unsigned way) {
    unsigned n = 0;
    for (unsigned half = kWays / 2, lo = 0; half; half /= 2) {
      const bool right = way >= lo + half;
      b[n] = !right;
      if (right) lo += half;
      n = 2 * n + 1 + right;
    }
  }
  static unsigned plVictimRef(const std::array<uint8_t, kWays - 1> &b) {
    unsigned n = 0, lo = 0;
    for (unsigned half = kWays / 2; half; half /= 2) {
      const bool right = b[n];
      if (right) lo += half;
      n = 2 * n + 1 + right;
    }
    return lo;
  }

  // Preload a set's way through the fold write port (and the bench's tags).
  void fill(unsigned set, unsigned way, int line) {
    tags[set][way] = line;
    rtags[set][way] = line;
    dut->fwe_cc00h = 1;
    edge();
    dut->fwe_cc00h = 0;
    dut->fws_cc01h = set;
    dut->fwy_cc01h = way;
    dut->fwf_cc01h = foldOf(unsigned(line), set);
    edge();
  }

  /// One cycle: lead (D0 next cycle) and fix decided by the caller.
  void step(Gen &g, bool lead, unsigned rnd, bool hitBias, bool flead) {
    const uint64_t c = cyc;
    if (L.size() < c + 3) L.resize(c + 3);
    // The head as the RTL's flops hold it now (before this cycle's marks).
    const bool hs0 = !Q.empty() && Q.front().stale && Q.front().inQ <= c;
    // The head is held (DI-158): in the no-park window as its flag, a cycle
    // ahead, saw it; it neither goes nor relooks. A loser queued at its D2
    // last cycle is not yet among the flag's candidates (the RTL's pa_q
    // bypass): its D2 was not in the window a cycle before (else stale), so
    // only a check at that D2 could hold it; granted now, its access is in
    // flight at that check's snapshot and its way is not picked (exm).
    const bool npH = !Q.empty() && c >= 1 && Q.front().d2 + 1 != c && npAt(c - 1, Q.front().addr);
    if (!Q.empty() && c >= 1 && Q.front().d2 + 1 == c && !Q.front().stale && npAt(c - 1, Q.front().addr)) ++cov["np_head_new"];
    const bool xb0 = (rel.on && c >= rel.a + 1 && c <= rel.a + 4) || (krel.on && c >= krel.a + 1 && c <= krel.a + 3);
    // The RTL's flops now: the hit FIFO's entries and the miss-wait FIFO's.
    bool qe0 = W.empty();
    for (const Ent &e : Q) qe0 = qe0 && e.inQ > c;
    // Every access reads its own lookup's line (a waiter's, a re-read's).
    if ((G.k == GK::Wait || G.k == GK::RR || G.k == GK::Park) && tags[G.addr >> kWWY][G.addr & (kWays - 1)] != G.ln)
      fail("model: a lookup read a way its line has left (tag-stale)");
    // dcu_btag's tag write lands a cycle after W (DI-72).
    if (rtPend >= 0) rtags[unsigned(rtPend) >> kWWY][unsigned(rtPend) & (kWays - 1)] = rtLine;
    rtPend = -1;
    // W: the fill's way takes its line (the fold table's write lands at the
    // end of this cycle, so the next D0 sees it).
    if (G.k == GK::Fill) {
      rtPend = int(G.addr);
      rtLine = G.line;
      checked += 2;
      if (dut->ms_cc04h != G.addr >> kWWY || dut->mwy_cc04h != (G.addr & (kWays - 1)))
        fail("ms/mwy: not the fill's {set, way} at its W");
      const unsigned fs = G.addr >> kWWY, fw = G.addr & (kWays - 1);
      const int old = tags[fs][fw];
      // (the RTL decides a cycle ahead: a grant in the cycle the slot takes its
      // payload or its way counts as a change, its fields on the bypass)
      if (G.chg || old < 0 || foldOf(unsigned(old), fs) != foldOf(unsigned(G.line), fs)) {
        auto &e = ftw.try_emplace(fs, std::make_pair(int64_t(-9), int64_t(-9))).first->second;
        e = {int64_t(c), e.first};
      }
      tags[fs][fw] = G.line;
      fillAt[c] = G.addr;
      if (G.dv) vfW.emplace_back(c, fs);
      // Tag-stale marking: every queued hit naming the written way.
      if (!nostale)
        for (Ent &q : Q)
          if (q.addr == G.addr && !q.stale) q.stale = true, ++cov["stale_queue"];
    }
    if (fillAt.size() > 8) fillAt.erase(fillAt.begin());
    // The lead on the wires now names this bank at D0 = c + 1.
    unsigned rv = 0;
    uint32_t lsbw = 0;
    int ls = -1;
    if (lead && out < kQD) {
      ls = int(g.below(kSlots));
      Look &n = L[c + 1];
      n.valid = true;
      n.slot = unsigned(ls);
      n.set = g.below(g_nset);
      // Now and then a lookup to the set a fill writes this cycle: its D0 in
      // the fill's margin (DI-42).
      if (rnd && G.k == GK::Fill && g.below(4) == 0) n.set = G.addr >> kWWY;
      n.rid = g.below(1u << kWI);
      // A resident line most of the time.
      const auto &ts = rtags[n.set];   // what dcu_btag reads at D0
      int line = -1;
      if (g.below(10) < (hitBias ? 9u : 7u)) {
        const unsigned w0 = g.below(kWays);
        for (unsigned k = 0; k < kWays && line < 0; ++k) line = ts[(w0 + k) % kWays];
      }
      if (line < 0) line = int(g.below(kLines));
      n.line = unsigned(line);
      n.fold = foldOf(n.line, n.set);
      n.drop = rnd && g.below(16) == 0;
      n.pa = paOf(n.line, n.set);
      static const unsigned cohs[6] = {0, 0, 0, 2, 1, 3};
      n.coh = cohs[g.below(6)];
      n.op = n.coh == 0 ? 0 : n.coh == 2 ? 1 : 2;
      n.excl = g.below(2);
      n.sti = kg.below(16);
      n.hit = false;
      for (unsigned w = 0; w < kWays; ++w)
        if (ts[w] == line) { n.hit = true; n.way = w; }
      n.anym = false;
      // The fold table is bctl's, written at W (its D0 read sees W's).
      const auto &tf = tags[n.set];
      for (unsigned w = 0; w < kWays && !n.anym; ++w)
        if (tf[w] >= 0 && foldOf(unsigned(tf[w]), n.set) == n.fold) { n.anym = true; n.pway = w; }
      ++out;
      rv |= 1u << ls;
      lsbw |= kBank << (ls * kNB);
    }
    // Other slots: other banks (noise).
    for (unsigned s = 0; s < kSlots; ++s)
      if (int(s) != ls && rnd && g.below(3) == 0) {
        rv |= 1u << s;
        lsbw |= ((kBank + 1 + g.below(7)) % 8) << (s * kNB);   // another bank
      }
    dut->rv_cc01h = rv;
    dut->lsb_cc01h = lsbw;
    // D0's set; D1's payload; D2's tag result.
    const Look &l0 = L[c], &l1 = c >= 1 ? L[c - 1] : L[c], &l2 = c >= 2 ? L[c - 2] : L[c];
    uint64_t lsi = 0;
    for (unsigned s = 0; s < kSlots; ++s) {
      uint64_t v = rnd ? g.below(512) : lastLsi >> (s * kWS) & 511;
      if (l0.valid && l0.slot == s) v = uint64_t(l0.set) << kNB | kBank;
      lsi |= v << (s * kWS);
    }
    dut->lsi_cc02h = lsi;
    lastLsi = lsi;
    uint32_t rid = 0, fold = 0, drop = 0;
    for (unsigned s = 0; s < kSlots; ++s) {
      uint32_t r = rnd ? g.below(1u << kWI) : lastRid >> (s * kWI) & ((1u << kWI) - 1),
               f = rnd ? g.below(1u << kWF) : lastFold >> (s * kWF) & ((1u << kWF) - 1), d = rnd ? g.below(2) : 0;
      if (l0.valid && l0.slot == s) { r = l0.rid; f = l0.fold; d = l0.drop; }
      rid |= r << (s * kWI);
      fold |= f << (s * kWF);
      drop |= d << s;
    }
    dut->rid_cc02h = rid;
    dut->fold_cc02h = fold;
    dut->drop_cc02h = drop;
    lastRid = rid;
    lastFold = fold;
    // D1's payload from the slots' dcu_cap flops.
    {
      const bool l1v0 = c >= 1 && l1.valid;
      uint32_t f1 = 0, ex = 0;
      uint64_t co = 0;
      for (unsigned s = 0; s < kSlots; ++s) {
        uint64_t pa = rnd ? (g.bits() & ((uint64_t(1) << kWl) - 1)) : lastPa;
        uint32_t f = rnd ? g.below(1u << kWF) : lastFold1 >> (s * kWF) & ((1u << kWF) - 1);
        uint64_t ch = rnd ? g.below(16) : lastCoh >> (s * 4) & 15;
        uint32_t e = rnd ? g.below(2) : lastExcl >> s & 1;
        if (l1v0 && l1.slot == s) { pa = l1.pa; f = l1.fold; ch = l1.coh; e = l1.excl; }
        setBits(dut->pa_cc03h, s * kWl, kWl, pa);
        f1 |= f << (s * kWF);
        co |= ch << (s * 4);
        ex |= e << s;
      }
      dut->fold_cc03h = f1;
      dut->sti_cc03h = l1v0 ? l1.sti : rnd ? kg.below(16) : 0;
      dut->coh_cc03h = uint32_t(co);
      dut->excl_cc03h = ex;
      lastFold1 = f1;
      lastCoh = co;
      lastExcl = ex;
    }
    // dcu_mshr: this cycle's outcome for the bank, and the retry's grant
    // (the bank offered last cycle and was not granted then).
    Out o;
    {
      auto it = outAt.find(c);
      if (it != outAt.end()) { o = it->second; outAt.erase(it); }
      dut->ov_cc04h = o.v;
      dut->owait_cc04h = o.v ? o.wait : rnd ? g.below(2) : 0;
      dut->owhy_cc04h = o.v ? o.why : rnd ? g.below(4) : 0;
      g0 = rovPrev && !g1 && g.below(3) != 0;
      if (g0) {
        dut->rgv_cc04h = 1;
        dut->rgb_cc04h = kBank;
      } else {
        dut->rgv_cc04h = rnd && g.below(2);
        dut->rgb_cc04h = (kBank + 1 + g.below(7)) % 8;   // another bank
      }
    }
    if (l2.valid && c >= 2) {
      dut->hit_cc04h = l2.hit;
      dut->way_cc04h = l2.hit ? 1u << l2.way : 0;
    } else if (rnd) {
      dut->hit_cc04h = g.below(2);
      dut->way_cc04h = 1u << g.below(8);
    }
    // A relook's result (dcu_btag's flops, a cycle with no D2 lookup).
    if (rel.on && c == rel.a + 3) {
      if (l2.valid && c >= 2) fail("bench: a relook's result beside a D2 lookup");
      dut->hit_cc04h = rel.hit;
      dut->way_cc04h = rel.hit ? 1u << rel.way : 0;
    }
    // dcu_fix: a request held until its access.
    if (fxs == 1) fxs = 2;
    else if (fxs == 2) fxs = 3;
    else if (fxs == 0 && fxGap) --fxGap;
    else if (fxs == 0 && rnd && g.below(40) == 0) {
      fxs = 1;
      fxw = g.below(2);
      fxa = g.below(512);
      // Now and then a held fill's {set, way}, so that its write may cancel
      // the rewrite (fk; DCU tab slice 2 part 3). By the cycle's parity, not
      // a draw, so the rest of the run's stream is as it was.
      if (c & 1)
        for (const FSlot &f : FS)
          if (f.wayAt <= c) {
            fxa = f.set << kWWY | f.way;
            break;
          }
    }
    dut->fxv_cc03h = fxs == 1;
    // dcu_park's cap (MA rev 461 (2)), a flop there: up in bursts.
    if (capLeft) --capLeft, capNow = true;
    else if (rnd && g.below(30) == 0) capLeft = g.below(10), capNow = true;
    else capNow = false;
    dut->pcap_cc04h = capNow;
    // dcu_park's old bit (MA rev 569 (4c)), a flop there: up in bursts; it
    // holds every new store read on the bank.
    if (oldLeft) --oldLeft, oldNow = true;
    else if (rnd && g_old && og.below(40) == 0) oldLeft = og.below(12), oldNow = true;
    else oldNow = false;
    dut->pold_cc04h = oldNow;
    // dcu_park's want and its entry, dcu_rarb's go (flops there); the entry
    // is noise while nothing is wanted.
    dut->pkw_cc04h = pkWant;
    dut->pkg_cc04h = pkGo;
    dut->pks_cc04h = pkWant || !rnd ? pkSlot : kpg.below(kSlots);
    dut->pkr_set_cc04h = pkWant || !rnd ? pkSet : kpg.below(kSets);
    dut->pkr_way_cc04h = pkWant || !rnd ? pkWay : kpg.below(kWays);
    dut->pkr_rid_cc04h = pkWant || !rnd ? pkRid : kpg.below(1u << kWI);
    // dcu_pf_bq's head for this bank (its own draws: the run's stream is as
    // it was): popped a cycle after the ask (its pop masks the next head a
    // cycle), now and then gone without one (taken by another bank's order).
    // (a dirty victim read out whose fill has not yet written: in the
    // no-lookup stretch the head leans to its set)
    int vfPend = -1;
    for (const FSlot &f : FS)
      if (f.dty && f.evd && f.gone > c) vfPend = int(f.set);
    phPrev = phvDrv;
    popNow = popNext;
    popNext = false;
    if (popNow) phOn = false;
    else if (rnd && !phOn && ((vfStretch && vfPend >= 0) || pg.below(6) == 0)) {
      phOn = true;
      unsigned ps = pg.below(g_nset);
      // (now and then the set of a dirty victim read out and not yet
      // written, or of the last one: its hold)
      if (vfStretch && vfPend >= 0) ps = unsigned(vfPend);
      else if (g_vf && lastVfSet >= 0 && pg.below(2) == 0) ps = unsigned(lastVfSet);
      phLine = (pg.bits() & ((uint64_t(1) << (kWl - kWS)) - 1)) << kWS | uint64_t(ps) << kNB | kBank;
    } else if (phOn && pg.below(20) == 0) {
      phOn = false;
      ++cov["pf_gone"];
    }
    phvDrv = phOn && !popNow;
    dut->phv_cc04h = phvDrv;
    dut->phla_cc04h = phOn ? phLine : rnd ? (pg.bits() & ((uint64_t(1) << kWl) - 1)) : 0;
    dut->ilru_cc04h = ilru;
    for (unsigned k = 0; k < 2; ++k) {
      if (!rnd || wg.below(5) != 0) continue;
      wbLv[k] = wg.below(3) != 0;
      wbPa[k] = krel.on && wg.below(2) ? krel.pa
              : phOn && wg.below(2)    ? phLine
                                       : wg.bits() & ((uint64_t(1) << kWl) - 1);
    }
    for (unsigned w = 0; w < 3; ++w) dut->wbpa_cc04h[w] = 0;
    for (unsigned k = 0; k < 2; ++k)
      for (unsigned b = 0; b < kWl; ++b)
        if (wbPa[k] >> b & 1) dut->wbpa_cc04h[(k * kWl + b) / 32] |= 1u << ((k * kWl + b) % 32);
    dut->wblv_cc04h = (wbLv[0] ? 1u : 0u) | (wbLv[1] ? 2u : 0u);
    dut->fxw_cc04h = fxs == 2 ? fxw : rnd ? g.below(2) : 0;
    dut->fxa_cc04h = fxs == 2 ? fxa : rnd ? g.below(512) : 0;
    // dcu_mshr's and dcu_fill's fill: the payload of last cycle's lead, and
    // a new lead (this bank's, when a slot and a line are free; another
    // bank's as noise).
    const bool fPay = fLead;
    if (fPay) {
      dut->fwset_cc03h = fNext.set;
      dut->fwfold_cc03h = foldOf(fNext.line, fNext.set);
      dut->fwpf_cc03h = fNext.pf;
      dut->fwb_cc03h = fNext.buf;
    } else {
      dut->fwset_cc03h = rnd ? g.below(g_nset) : lastFset;
      dut->fwfold_cc03h = rnd ? g.below(1u << kWF) : lastFfold;
      dut->fwpf_cc03h = rnd ? pg.below(2) : 0;
      dut->fwb_cc03h = rnd ? g.below(kNfw) : lastFbuf;
    }
    dut->fwent_cc03h = fPay ? fNext.ent : rnd ? evg.below(16) : 0;
    {
      // vdr: the set's dirty bits for the slot whose valid victim was picked
      // last cycle (V + 1); noise otherwise. wof: on at random, off from the
      // cycle after an EvictR's read.
      unsigned v = rnd ? evg.below(256) : 0;
      for (FSlot &f : FS)
        if (f.vv && f.wayAt + 1 == c && f.gone > c) {
          v = evg.below(256);
          f.dty = v >> f.way & 1;
          ++cov[f.dty ? "victim_dirty" : "victim_clean"];
        }
      dut->vdr_cc04h = uint8_t(v);
      if (evG != ~uint64_t(0) && c == evG + 1) wofL = false;
      else if (!wofL && evg.below(4) != 0) wofL = true;
      dut->wof_cc04h = wofL;
    }
    lastFset = dut->fwset_cc03h;
    lastFfold = dut->fwfold_cc03h;
    lastFbuf = dut->fwb_cc03h;
    fLead = false;
    FSlot fNew;
    unsigned pend = fPay, busyBuf = fPay ? 1u << fNext.buf : 0;
    for (const FSlot &f : FS)
      if (f.gone > c) ++pend, busyBuf |= 1u << f.buf;
    dut->flv_cc03h = 0;
    dut->fbk_cc03h = rnd ? g.below(256) & ~(1u << kBank) : 0;   // other banks
    const bool nsdAim = g_nsdAim && Q.empty() && c >= 2 && l2.valid && !l2.won && l2.hit && !l2.drop && l2.op != 2;
    if ((flead || nsdAim) && pend < kNfw) {
      fNew.set = g.below(g_nset);
      if (nsdAim) fNew.set = l2.set, ++cov["nsd_aim"];
      // In the random run, half the time a set another fill holds (the
      // reservations, DI-43); the clock-gating scenarios keep their stimulus.
      if (sameSet && !FS.empty() && g.below(2) == 0) fNew.set = FS[g.below(unsigned(FS.size()))].set;
      // And, half the time a stale lookup waits, its own line back into its
      // set (another way), so a relook can hit (DI-70).
      int back = -1;
      if (sameSet)
        for (const Ent &q : Q)
          if (q.stale && g.below(2) == 0) {
            fNew.set = q.addr >> kWWY, back = q.line;
            break;
          }
      std::vector<unsigned> free;
      for (unsigned l = 0; l < kLines; ++l) {
        bool used = false;
        for (unsigned w = 0; w < kWays; ++w) used |= tags[fNew.set][w] == int(l);
        for (const FSlot &f : FS) used |= f.gone > c && f.set == fNew.set && f.line == l;
        if (fPay) used |= fNext.set == fNew.set && fNext.line == l;
        if (!used) free.push_back(l);
      }
      bool portSet = pPay && pNext.set == fNew.set;
      for (const PEnt &e : pq) portSet |= e.set == fNew.set;
      if (portSet) free.clear();   // the port's write would restore the way's old fold
      if (!free.empty()) {
        fNew.line = free[g.below(unsigned(free.size()))];
        for (unsigned l : free)
          if (int(l) == back) fNew.line = l;
        while (busyBuf >> fNew.buf & 1) ++fNew.buf;
        fNew.ent = evg.below(16);
        fLead = true;
        dut->flv_cc03h = 1;
        dut->fbk_cc03h = 1u << kBank;
      }
    } else if (rnd && g.below(4) == 0) {
      dut->flv_cc03h = 1;   // another bank's
    }
    dut->fls_cc03h = fLead ? fNew.set : dut->fwset_cc03h;   // (no draw: the random stream unchanged)
    // The no-park window now: the check (the lead's set, vck's), the
    // snapshot (the payload's set, the slot checked last cycle unless a lead
    // took that check), the pick (last cycle's snapshot); the slots that
    // hold their ways (from the cycle after the pick to their grant).
    {
      std::vector<unsigned> &v = npS[c];
      if (fLead) v.push_back(fNew.set);
      if (vckDue) v.push_back(vckWant);
      if (fPay) v.push_back(fNext.set);
      auto k = ckAt.find(c - 1);
      if (c >= 1 && k != ckAt.end() && k->second.first >= 0 && !k->second.second) v.push_back(unsigned(k->second.first));
      auto sn = snapSet.find(c - 1);
      if (c >= 1 && sn != snapSet.end()) v.push_back(unsigned(sn->second));
      ckAt[c] = {vckDue ? int(vckWant) : -1, fLead};
      std::vector<unsigned> &r = npR[c];
      for (const FSlot &f : FS)
        if (f.wayAt < c && c < f.gone) r.push_back(f.set << kWWY | f.way);
      for (auto *m : {&npS, &npR})
        while (!m->empty() && m->begin()->first + 8 < c) m->erase(m->begin());
      while (!ckAt.empty() && ckAt.begin()->first + 8 < c) ckAt.erase(ckAt.begin());
      while (!snapSet.empty() && snapSet.begin()->first + 8 < c) snapSet.erase(snapSet.begin());
      while (!rdAt.empty() && rdAt.begin()->first + 8 < c) rdAt.erase(rdAt.begin());
    }
    // dcu_park's pins: now and then a way of a set a fill holds (or any)
    // pinned or let go, at most 6 a set (k + i).
    if (rnd && g.below(6) == 0) {
      const unsigned st = !FS.empty() && g.below(2) ? FS[g.below(unsigned(FS.size()))].set : g.below(g_nset);
      const unsigned w = g.below(kWays);
      if ((pinM[st] >> w & 1) || __builtin_popcount(pinM[st]) < 6) pinM[st] ^= uint8_t(1u << w), pinAt[st][w] = c;
    }
    // Now and then a burst: a fill's set gets its six pins at once (the
    // way a set's late answers park together), so a set pinned out happens.
    if (rnd && !FS.empty() && g.below(150) == 0) {   // (1 in 300 left victim_pin_wait at 0 on a seed)
      const unsigned st = FS[g.below(unsigned(FS.size()))].set;
      for (unsigned w = 0; w < kWays && __builtin_popcount(pinM[st]) < 6; ++w)
        if (!(pinM[st] >> w & 1)) pinM[st] |= uint8_t(1u << w), pinAt[st][w] = c;
    }
    // A pin lasts while its parked answer drains, never long (kPinLife).
    for (unsigned st = 0; st < kSets; ++st)
      for (unsigned w = 0; pinM[st] && w < kWays; ++w)
        if ((pinM[st] >> w & 1) && c - pinAt[st][w] > kPinLife) pinM[st] &= uint8_t(~(1u << w));
    // The park's entry stays pinned from its want to past its access.
    if (c <= pkPinTill) pinM[pkSet] |= uint8_t(1u << pkWay), pinAt[pkSet][pkWay] = c;
    for (unsigned st = 0; st < kSets; ++st)
      if (uint8_t nw = uint8_t(pinM[st] & ~pinPrev[st]))
        for (unsigned w = 0; w < kWays; ++w)
          if (nw >> w & 1) pinOn[st][w] = c;
    pinPrev = pinM;
    dut->spin_cc04h = spinNext;
    spinDrv = spinNext;
    dut->vpin_cc04h = vpinNext;
    vpinDrv = vpinNext, vpinSetDrv = vpinSetNext;
    // The write port's other user (part 4's invalidations; DI-45): in the
    // random run, now and then a write of a valid way's own fold, in a set
    // no fill holds or is about to, so it changes nothing but takes the
    // port: its lead now, its payload next cycle, the write the cycle after.
    dut->fwe_cc00h = 0;
    if (pPay) {
      dut->fws_cc01h = pNext.set;
      dut->fwy_cc01h = pNext.way;
      dut->fwf_cc01h = foldOf(unsigned(tags[pNext.set][pNext.way]), pNext.set);
      pq.push_back(pNext);
      pqMax = std::max(pqMax, unsigned(pq.size()));
      pPay = false;
    }
    if (sameSet && pcr && (flood || g.below(16) == 0)) {
      const unsigned s = g.below(g_nset), w = g.below(kWays);
      bool held = tags[s][w] < 0 || (fPay && fNext.set == s) || (fLead && fNew.set == s);
      for (const FSlot &f : FS) held |= f.set == s;
      if (!held) {
        pNext = PEnt{s, w, c + 2, unsigned(pq.size())};
        pPay = true;
        --pcr;
        dut->fwe_cc00h = 1;
        ++cov["port_write"];
      }
    }
    // dcu_bord: its bookings live from G + 2 to W = G + kGap; bk when fewer
    // than two writes would be live from the next cycle's G + 2 (now and
    // then not, as its other terms would hold it).
    while (!books.empty() && books.front().first + kGap + 1 < c) books.pop_front();
    {
      // bk a cycle ahead (DI-190 (C)): bk0 counts the bookings granted
      // before now, bk1 the one granted now (G = c) too; dcu_bctl flops the
      // one its store read now picks, so bk this cycle is last cycle's pick.
      bkNow = bkNext;
      // As dcu_bord does, the bench books what dcu_bctl sends: sg at G, its
      // set on sga at G + 1 (sg and sga are checked against the model).
      if (sgSeen) books.emplace_back(c - 1, unsigned(dut->sga_cc04h) >> kWWY);
      if (sgSeen) bkw.emplace_back(c - 1, unsigned(dut->sga_cc04h));
      const bool sgNow = dut->sg_cc04h;
      sgSeen = sgNow;
      unsigned kl = 0, ks = 0, base = 0;
      for (const auto &b : books) {
        if (b.first + 2 == c) bent[btp] = {b.first, b.second, true}, btp ^= 1;
        if (b.first + kGap >= c + 4) ++base;
      }
      for (unsigned e = 0; e < 2; e++) {
        if (bent[e].used && bent[e].g + 2 <= c && c <= bent[e].g + kGap) kl |= 1u << e;
        ks |= bent[e].set << (e * kWR);
      }
      const bool ok = !(rnd && kg.below(8) == 0);
      dut->bk0_cc04h = base < 2 && ok;
      dut->bk1_cc04h = base < 1 && ok;
      bkNext = sgNow ? base < 1 && ok : base < 2 && ok;
      dut->bkl_cc04h = kl;
      dut->bks_cc04h = ks;
    }
    // dcu_bord's bh and bw, dcu_bstm's merge (W = G + kGap).
    {
      while (!bkw.empty() && bkw.front().first + kGap < c) bkw.pop_front();
      bhN = bwN = false;
      for (const auto &b : bkw) {
        if (b.first + kGap - 2 == c) bhN = true, bhaN = b.second;
        if (b.first + kGap - 1 == c) {
          bwN = true;
          bwaN = b.second;
          bwGN = b.first;
          bmdN = randWord(bg);
          bmueN = rnd && bg.below(8) == 0;
        }
      }
      dut->bh_cc04h = bhN;
      dut->bw_cc04h = bwN;
      dut->bwa_cc04h = bwaN;
      dut->bha_cc04h = bhN ? bhaN : bg.below(kSets << kWWY);
      // wck: the {set, way} bha named at W - 2, from a flop at W - 1.
      const unsigned wck = unsigned(dut->wck_set_cc04h) << kWWY | unsigned(dut->wck_way_cc04h);
      if (bwN) {
        ++checked;
        ++cov["wck_write"];
        if (wck != bwaN) fail("wck: got " + std::to_string(wck) + " want " + std::to_string(bwaN));
      }
      // park's answer to last cycle's wck. On the write's own way at W only
      // a pin its store read saw (set by G - 2, as its grant was decided at G - 1: spin held
      // it, so only store-nopin's read meets one, MA rev 578 (4)); a later pin is
      // masked (same-line order keeps one from coming).
      const unsigned wst = (wckPrev >> kWWY) & (kSets - 1), wwy = wckPrev & (kWays - 1);
      const bool wpm = pinM[wst] >> wwy & 1;
      const bool wp = wpm && (!bwPrev || pinOn[wst][wwy] + 2 <= bwGPrev);
      if (wp) ++cov[bwPrev ? "wpin_store" : "wpin_idle"];
      dut->wpin_cc04h = wp;
      wckPrev = wck, bwPrev = bwN, bwGPrev = bwGN;
      dut->mue_cc04h = bmueN;
      for (unsigned w = 0; w < kDW; ++w) dut->bmd_cc04h[w] = bmdN[w];
    }
    driveData();
    dut->eval();

    // ---- the model, this cycle ----
    // The port: the credit returned for last cycle's write; the head writes
    // now unless the fill does (W), and the entry's wait is checked.
    chkPort(dut->fwcr_cc03h, pWrote + 1 == c);
    if (dut->fwcr_cc03h) ++pcr;
    if (!pq.empty() && pq.front().at <= c && G.k != GK::Fill) {
      const PEnt &e = pq.front();
      const unsigned w = unsigned(c - e.at);
      pwMax = std::max(pwMax, w);
      if (w) ++cov["port_wait"];
      if (w > 4 + 2 * e.ahead)
        fail("model: a port write waited " + std::to_string(w) + " cycles, " + std::to_string(e.ahead) + " ahead");
      pq.pop_front();
      pWrote = c;
    }
    const bool pwn = !pq.empty() && pq.front().at <= c + 1;
    const bool l1v = c >= 1 && l1.valid, l2v = c >= 2 && l2.valid;
    unsigned wsa = 0;
    if (G.k == GK::New) wsa = l1.set << kWWY | (l1.anym ? l1.pway : 0);
    else if (G.k == GK::Fix) wsa = fxa;
    else wsa = G.addr;
    const bool realAcc = G.k == GK::New ? (!l1.drop && l1.anym) : G.k != GK::None;
    auto chk = [&](const char *what, uint64_t got, uint64_t want) {
      ++checked;
      if (got != want) fail(std::string(what) + ": got " + std::to_string(got) + " want " + std::to_string(want));
    };
    // A booked write's UE withholds ce and we; it spends the slot all the same.
    chk("ce", dut->ce_cc04h, realAcc && !(G.k == GK::Book && !G.w));
    // The relook's ask and payload.
    chk("xv", dut->xv_cc04h, xvM);
    if (rel.on && c == rel.a + 1) chk("xs", dut->xs_cc04h, rel.set);
    if (rel.on && c == rel.a + 2) chk("xl", dut->xl_cc04h, rel.pa);
    // The prefetcher's check: its pop, its ask's payload, dcu_mshr's K lead
    // and line (DI-232).
    chk("ppop", dut->ppop_cc04h, popNow);
    if (krel.on && c == krel.a + 1) chk("xs", dut->xs_cc04h, krel.set);
    if (krel.on && c == krel.a + 2) chk("xl", dut->xl_cc04h, krel.pa);
    chk("kl", dut->kl_cc04h, krel.on && c == krel.a + 2);
    if (krel.on && c == krel.a + 3) chk("kpa", dut->kpa_cc04h, krel.pa);
    chk("khd", dut->khd_cc04h, krel.on && c == krel.a + 3 && khdExp);
    if (krel.on && c == krel.a + 3 && khdExp) ++cov[khdVf ? "pf_check_victim" : "pf_check_wb"];
    if (krel.on && c == krel.a + 2) {
      khdExp = (wbLv[0] && wbPa[0] == krel.pa) || (wbLv[1] && wbPa[1] == krel.pa);
      khdVf = false;
      for (const auto &v : vfW) khdVf = khdVf || ((c == v.first + 2 || c == v.first + 3) && v.second == krel.set);
      khdVf = khdVf && !khdExp;
      khdExp = khdExp || khdVf;
    }
    while (!vfW.empty() && vfW.front().first + 3 < c) vfW.erase(vfW.begin());
    // A granted lookup's access (D1) reads the way its fold predicted.
    if (G.k == GK::New && c >= 1 && l1.valid)
      L[c - 1].accLine = l1.anym ? tags[l1.set][l1.pway] : -1;
    const bool busy = nofree ? G.k != GK::None : realAcc;
    if (realAcc) chk("sa", dut->sa_cc04h, wsa);
    chk("fxg", dut->fxg_cc04h, G.k == GK::Fix);
    // The EvictR's read (DI-256): vr and evr with its access, its entry on
    // vent at G and G + 1; ewt from last cycle's slots and offer.
    chk("vr", dut->vr_cc04h, G.k == GK::Evict);
    chk("evr", dut->evr_cc04h, G.k == GK::Evict);
    if (evG != ~uint64_t(0) && (c == evG || c == evG + 1)) chk("vent", dut->vent_cc04h, kBank << 4 | evEnt);
    chk("ewt", dut->ewt_cc04h, ewtExp);
    if (ewtExp) ++cov["evict_wait_wb"];
    chk("we", dut->we_cc04h, ((G.k == GK::Fix || G.k == GK::Book) && G.w) || G.k == GK::Fill);
    chk("wdv", dut->wdv_cc04h, G.k == GK::Fill);
    if (G.k == GK::Fill) chk("wdb", dut->wdb_cc04h, G.slot);
    // The data SRAMs: the read's lead now and its row a cycle on; a write
    // takes the granted source's word; a read's word is on rdata two cycles
    // on (the arrays' model; an address never written is not checked).
    {
      const bool dwe = ((G.k == GK::Fix || G.k == GK::Book) && G.w) || G.k == GK::Fill;
      const bool drd = realAcc && !dwe && G.k != GK::Book;
      chk("rd", dut->rd_cc04h, drd);
      if (drd) rdAt[c] = wsa;
      auto r = rowDue.find(c);
      if (r != rowDue.end()) {
        chk("rrow", dut->rrow_cc05h, r->second);
        rowDue.erase(r);
      }
      auto d = rdDue.find(c);
      if (d != rdDue.end()) {
        if (dknown[d->second]) {
          ++checked;
          ++cov["dat_read"];
          for (unsigned w = 0; w < kDW; ++w)
            if (dut->rdata_cc06h[w] != dmem[d->second][w]) {
              fail("rdata: word " + std::to_string(w) + " of row " + std::to_string(d->second));
              break;
            }
        }
        rdDue.erase(d);
      }
      if (realAcc && dwe) {
        dmem[wsa] = G.k == GK::Fix ? fixd : G.k == GK::Book ? bmdG : fbuf[G.slot];
        dknown[wsa] = true;
        ++cov[G.k == GK::Fix ? "dat_write_fix" : G.k == GK::Book ? "dat_write_book" : "dat_write_fill"];
      }
      if (drd) {
        rowDue[c + 1] = wsa;
        rdDue[c + 2] = wsa;
      }
    }
    {
      auto it = wantEr.find(c);
      chk("ent_ret", dut->ent_ret_cc04h, it != wantEr.end() && it->second);
      if (it != wantEr.end()) wantEr.erase(it);
      if (dut->ent_ret_cc04h) --out;
    }
    {
      auto it = wantAv.find(c);
      const Ans a = it != wantAv.end() ? it->second : Ans{};
      chk("av", dut->av_cc04h, a.v);
      // dcu_park's: every answer but its own re-read's, its descriptor a
      // cycle on: the row it read and its req_id; a hit, no MLC miss.
      chk("pav", dut->pav_cc04h, a.v && !a.park);
      if (dsDue) {
        chk("ds_set", dut->ds_set_cc06h, dsWant.addr >> kWWY);
        chk("ds_way", dut->ds_way_cc06h, dsWant.addr & (kWays - 1));
        chk("ds_rid", dut->ds_rid_cc04h, dsWant.rid);
        chk("ds_flags", dut->ds_hit_cc04h * 4 + dut->ds_og_cc04h * 2 + dut->ds_miss_cc04h, 4);
      }
      dsDue = a.v && !a.park;
      dsWant = a;
      if (a.v) {
        chk("arid", dut->arid_cc04h, a.rid);
        chk("aslot", dut->aslot_cc04h, a.slot);
        chk("alate", dut->alate_cc04h, a.late);
        chk("aage", dut->aage_cc04h, a.age);
        if (a.age) ++cov["answer_aged"];
      }
      if (it != wantAv.end()) wantAv.erase(it);
      const bool d2 = c >= 2 && l2.valid && !l2.drop;
      chk("dv", dut->dv_cc04h, d2 && l2.dvx);
      // A demand's D2 (dcu_btag clears the hit way's prefetch bit).
      chk("pu", dut->pu_cc04h, d2);
      if (d2 && l2.dvp) chk("mslot", dut->mslot_cc04h, l2.slot);
      chk("rov", dut->rov_cc04h, rovM);
      if (rovM) {
        const Wt &h = W.front();
        const uint64_t k = (dut->rstp_cc04h - hstamp) & 1023;
        if (!stampK) { stampK = true; stampOff = k; }
        chk("rstp", k, stampOff);
        if (c - hstamp >= 512) fail("bench: an offered stamp 512 cycles old");
        chk("rpa", dut->rpa_cc04h, h.pa);
        chk("rrid", dut->rrid_cc04h, h.rid);
        chk("rop", dut->rop_cc04h, h.op);
        chk("rexcl", dut->rexcl_cc04h, h.excl);
        chk("rfold", dut->rfold_cc04h, h.fold);
        chk("rsti", dut->rsti_cc04h, h.sti);
      }
      rovPrev = dut->rov_cc04h;
    }
    // PLRU: updates visible from this cycle, then the victim read now.
    for (auto it = plTouch.begin(); it != plTouch.end() && it->first <= c;) {
      plTouchRef(pl[it->second.first], it->second.second);
      it = plTouch.erase(it);
    }
    for (auto it = plFill.begin(); it != plFill.end() && it->first <= c;) {
      plTouchRef(pl[it->second.first], it->second.second);
      it = plFill.erase(it);
    }

    // A store keeps a granted lead's access, a read nobody uses, and waits
    // as a loser (DI-189 (5)); so does a lead the order compare held, a
    // loser with no store bit (DI-190 (A)).
    const bool st2 = l2v && l2.op == 2;
    const bool kp2 = st2 || (l2v && l2.held);
    const bool wn2 = l2v && l2.won && !l2.drop && !kp2, lq2 = l2v && (!l2.won || kp2) && !l2.drop;
    // DI-42: its D0 (c - 2) in the margin of a fill's fold write to its set.
    bool mg2 = false;
    if (l2v && !nomargin) {
      auto it = ftw.find(l2.set);
      if (it != ftw.end())
        for (int64_t e : {it->second.first, it->second.second})
          mg2 = mg2 || e == int64_t(c) - 2 || e == int64_t(c) - 3;
    }
    const bool mpr = wn2 && l2.hit && (mg2 || l2.way != l2.pway);
    // Tag-stale at D2 (DI-70): a fill wrote its {set, way} after its tag
    // read (D0 = c - 2) and before its data read (D1 granted; else later).
    const unsigned a2 = l2.set << kWWY | l2.way;
    auto wAt = [&](uint64_t x, unsigned a) {
      auto it = fillAt.find(x);
      return it != fillAt.end() && it->second == a;
    };
    // dcu_btag writes the tag at W+1 (DI-72): W at D0 - 1 is stale too.
    const bool dsw = !nostale && l2v && l2.hit && (wn2 || lq2) && c >= 3 &&
                     (wAt(c - 2, a2) || (!narrow && wAt(c - 3, a2)) ||
                      ((lq2 || mpr) && (wAt(c - 1, a2) || wAt(c, a2))));
    // In the no-park window (DI-158): stale too, for every kind. The RTL
    // takes it at the lookup's D1 (the window a cycle back); a check in
    // this cycle is not in it (the read is in flight at its snapshot).
    // A loser whose set the window holds at its D2 itself (a check, the
    // snapshot, the payload) is stale too: queued, it could go at D2 + 1 and
    // read at the pick, past the reads it keeps out (exm).
    bool dnl = false;
    if (!g_vhp && !g_nonsd && l2v && l2.hit && lq2) {
      auto s = npS.find(c);
      if (s != npS.end())
        for (unsigned v : s->second) dnl = dnl || v == l2.set;
    }
    if (dnl && !(c >= 1 && npAt(c - 1, a2))) ++cov["np_d2_loser_now"];
    if (dnl && !(c >= 1 && npAt(c - 1, a2)) && Q.empty()) ++cov["np_d2_loser_empty"];   // (--nsd's reach)
    // no_nsd (DI-251 (6)): the losers nsd would mark, followed to their
    // grant (nsd_ctl_*), so the control's reach shows in its coverage.
    if (g_nonsd && l2v && l2.hit && lq2 && !(c >= 1 && npAt(c - 1, a2))) {
      auto s = npS.find(c);
      bool w = false;
      if (s != npS.end())
        for (unsigned v : s->second) w = w || v == l2.set;
      if (w) {
        ++cov["nsd_ctl_would"];
        ++cov["nsd_ctl_qsz_" + std::to_string(std::min<size_t>(Q.size(), 4)) + "_g" + std::to_string(int(G.k))];
        nsdAt[c] = a2;
        for (const FSlot &f : FS)
          if (f.set == l2.set && f.gone > c && (f.wayAt == ~uint64_t(0) || f.way == l2.way)) ++cov["nsd_ctl_fill_set"];
      }
    }
    const bool dnp = l2v && l2.hit && (wn2 || lq2) && ((c >= 1 && npAt(c - 1, a2)) || dnl);
    const bool dst = dsw || dnp;
    if (dsw) ++cov[wn2 ? (mpr ? "stale_d2_reread" : "stale_d2_won") : "stale_d2_loser"];
    if (dnp && !dsw) ++cov[wn2 ? "np_d2_won" : "np_d2_loser"];
    const bool mp = mpr && !dst;
    if (wn2 && l2.hit && mg2) ++cov["margin_reread"];
    // A store read goes only when dcu_bord can book its write and dcu_park
    // holds no old entry (MA rev 569 (4c)).
    // Nor while a late answer (a waiter's or a re-read's access, now or
    // its next two cycles to av) is before its rarb decision (MA rev 575).
    // MA rev 578 (3): on the store's set, compared a cycle early; a waiter
    // being written (a new head, or the D2 loser with none queued) holds.
    const bool lbB = lq2 && Q.empty();
    const bool wndB = hnB || lbB;
    const unsigned waSet = !Q.empty() ? Q.front().addr >> kWWY : l2.set;
    const unsigned waWay = (!Q.empty() ? Q.front().addr : a2) & (kWays - 1);
    const bool waReal = !Q.empty() || l2.valid;
    const bool hzNow = shB || wndB;
    const bool spNow = glB || (spinDrv >> gaWayB & 1);   // MA rev 578 (4): ga's line pinned
    const bool skNow = bkNow && !oldNow && !pkWant && !hzNow && !spNow;
    const bool aged = !Q.empty() && !Q.front().stale && !npH && c - Q.front().d2 >= kAge - 2 &&
                      (!Q.front().st || skNow);
    const bool l2wait = (lq2 && l2.hit) || (wn2 && dst);
    const Ent l2e{a2, l2.rid, l2.slot, c, int(l2.line), dst, c + 2, l2.pa, l2.op, l2.fold, l2.excl, st2, l2.sti};
    // The waiter that may go: the queue's head unless stale; with none
    // queued, the D2 loser that hit unless stale.
    bool candOk = false;
    Ent candE;
    if (!Q.empty()) candOk = !Q.front().stale && !npH, candE = Q.front();
    else if (l2wait && !dst) candOk = true, candE = l2e;
    if (npH && !Q.front().stale) ++cov["np_head"];
    // A store waits for dcu_bord's bk.
    if (candOk && candE.st && !skNow)
      candOk = false, ++cov[!bkNow ? "store_bk_wait" : oldNow ? "store_old_wait" : pkWant ? "store_park_wait" : hzNow ? "store_hold" : "store_pin_wait"];
    // The lead's same-set order (DI-189 (1)): behind every older store-like
    // lookup of its set (the FIFO, D2, D1, the read at G and G + 1, the
    // bookings).
    bool blk = false;
    if (l0.valid) {
      const unsigned s0 = l0.set;
      for (const Ent &q : Q) blk = blk || (q.st && q.addr >> kWWY == s0);
      blk = blk || (lq2 && st2 && l2.set == s0);
      blk = blk || (c >= 1 && l1.valid && !l1.drop && l1.op == 2 && l1.set == s0);
      blk = blk || (G.k == GK::Wait && G.st && G.addr >> kWWY == s0);
      blk = blk || (prevSt && prevSga >> kWWY == s0);
      // bkl and bks flopped in dcu_bctl (DI-190 (C)): a booking is seen
      // from G + 3 to W + 1 there, and from G + 2 by bctl's own G + 2 term.
      for (const auto &b : books) blk = blk || (b.first + 2 <= c && c <= b.first + kGap + 1 && b.second == s0);
    }
    Grant n;
    bool popped = false;
    // A held fill waiting 16 cycles or more blocks the FIFO's accesses
    // (DI-72): the credit loop stops the leads.
    bool hwo = false;
    for (const FSlot &f : FS)
      if (f.pick < c && f.gone > c && !unheld && c >= f.pick + kKh + 1 + 16) hwo = true;
    if (hwo) ++cov["fill_blocks_fifo"];
    const bool l0v = l0.valid;
    // The park's cap stops the reads that could park: the aged head, the
    // new lookup (a loser then) and the waiter; the re-read, dcu_fix and
    // the fills go regardless (MA rev 461 (2)).
    const bool agedC = aged && !capNow, l0vC = l0v && !capNow, candC = candOk && !capNow;
    if (!busy && capNow) ++cov[aged ? "cap_stop_aged" : l0v ? "cap_stop_new" : candOk ? "cap_stop_wait" : "cap_idle"];
    // The booked write (DI-188): bw grants its access at W, whatever else
    // waits (bh kept the cycle before free); bh and bw grant nothing else. A
    // mispredict that meets them is held and goes first at the next free
    // cycle (DI-240 (a1)).
    const bool bkb = bhN || bwN;
    if (bwN) {
      n = Grant{GK::Book, bwaN, 0, 0, !bmueN};
      bmdG = bmdN;
      ++cov[bmueN ? "book_ue" : "book_write"];
    }
    // dcu_bctl's view of the park (MA revs 576-579): the bank's held fill
    // past KH (fhq) and the booked write's window (bkw, bh at G - 1 to
    // G + 1), each of which withholds rarb's go; the want holds every other
    // access off the bank unless fhq; the go takes the next cycle's access.
    bool fhqM = false;
    for (const FSlot &f : FS)
      if (f.pick < c && f.gone > c && c - f.pick >= kKh + 1) fhqM = true;
    bool bkwM = false;
    for (const auto &b : bkw)
      if (b.first + kGap - 2 + 1 >= c && b.first + kGap - 2 <= c + 1) bkwM = true;
    if (!unheld) chk("fhq", dut->fhq_cc04h, fhqM);
    chk("bkw", dut->bkw_cc04h, bkwM);
    const bool pwhM = pkWant && !pkGo && !fhqM;
    const bool bkbP = bkb || pwhM || pkGo;
    if (pkWant && !pkGo && fhqM) ++cov["park_fill_first"];
    if (pkGo) {
      if (busy || bkb) fail("model: the park's go met an access, bh or bw");
      n = Grant{GK::Park, pkSet << kWWY | pkWay, pkRid, pkSlot, false};
      n.ln = pkLine;
      ++cov["park_reread"];
    }
    // The re-read held from earlier cycles (the RTL's mph_q), for the
    // victim pick's exclusion below.
    const bool mphQ = mph;
    const unsigned rrHa = rrH.addr;
    Grant rrM{GK::RR, l2.set << kWWY | l2.way, l2.rid, l2.slot, false};
    rrM.ln = int(l2.line);
    if (!busy && bkbP && ((mp && !flat) || mph)) {
      if (!mph) rrH = rrM, ++cov[bkb ? "reread_book_hold" : "reread_park_hold"];
      mph = true;
    }
    const bool mpe = (mp && !flat) || mph;
    if (!busy && pwhM && !bkb && (l0v || aged || candOk || fxs == 3)) ++cov["park_holds_bank"];
    if (!busy && !bkbP) {
      // The fills' writes waiting now: the oldest held, else the oldest.
      int fh = -1, fa = -1;
      for (size_t k = 0; k != FS.size(); ++k) {
        const FSlot &f = FS[k];
        if (f.pick >= c || f.gone <= c) continue;
        if (fa < 0 || f.pick < FS[size_t(fa)].pick) fa = int(k);
        if (!unheld && c - f.pick >= kKh + 1 && (fh < 0 || f.pick < FS[size_t(fh)].pick)) fh = int(k);
      }
      // The head (the oldest) is a waiter once it has its way (DI-43).
      // A valid victim's slot waits two cycles more, for its dirty bit (V + 1)
      // and its flop (lag 2: DI-256, MA rev 592).
      if (fa >= 0 && FS[size_t(fa)].wayAt + 2 * FS[size_t(fa)].vv > c) fa = -1, fh = -1;
      // Its dirty victim not yet read waits for dcu_wb's offer (DI-256).
      if (fa >= 0 && FS[size_t(fa)].dty && !FS[size_t(fa)].evd && !wofL) {
        fa = -1, fh = -1;
        ++cov["evict_no_offer"];
      }
      // dcu_btag's port is free (no lead names the bank, no relook asks):
      // else the fills do not compete (DI-72).
      pfree = !(xvM || ls >= 0);
      if (!pfree && fa >= 0) {
        fa = -1, fh = -1;
        ++cov["dcu_tag_rmw_wait"];
      }
      // The port holds an entry next cycle: an unheld fill yields to it, a
      // held one once (DI-46), leaving the cycle idle (the others wait behind
      // it). Under a mispredict's re-read, a held fill that has not yielded
      // yields to the port and the re-read takes the cycle (its yield not
      // spent); one that has yielded goes ahead of the re-read (MA rev 565).
      if (pwn && mpe) {
        if (fh >= 0 && !FS[size_t(fh)].yd) fh = -1;
      } else if (pwn) {
        if (fh >= 0 && !FS[size_t(fh)].yd) {
          FS[size_t(fh)].yd = true;
          fh = -2;
          ++cov["fill_yield"];
        } else if (fh < 0 && fa >= 0) {
          fa = -1;
          ++cov["fill_yield_unheld"];
        } else if (fh >= 0) {
          ++cov["fill_wins_port"];
        }
      }
      auto fillGrant = [&](int k, const char *bin) {
        FSlot &f = FS[size_t(k)];
        if (f.dty && !f.evd) {
          // The victim's read into dcu_wb: the slot stays for its write.
          n = Grant{GK::Evict, f.set << kWWY | f.way, 0, f.buf, false};
          f.evd = true;
          evEnt = f.ent;
          lastVfSet = int(f.set);   // (the prefetcher's head leans to it: the victim's hold)
          ++cov[std::string(bin) + "_evict"];
          return;
        }
        n = Grant{GK::Fill, f.set << kWWY | f.way, 0, f.buf, true, int(f.line),
                  c == f.pick + 1 || c == f.wayAt};
        n.dv = f.evd;
        f.gone = c + 1;
        // No read answered from the victim from a cycle before the check
        // (its pick - 3; dcu_park pins those before) to the write.
        for (const auto &x : ansAcc)
          if (x.second == (f.set << kWWY | f.way) && x.first + 3 >= f.wayAt && x.first <= c)
            fail("model: a read answered from a fill's victim inside the no-park window (DI-158), access " +
                 std::to_string(x.first) + ", pick " + std::to_string(f.wayAt));
        if (c >= f.pick + kKh + 1) hwMax = std::max(hwMax, unsigned(c - (f.pick + kKh + 1)));
        ++cov[bin];
        if (c - f.pick > kKh + 2) ++cov["fill_late"];
      };
      if (mpe && fh >= 0) {
        // The bank order (MA rev 565): booked write, held fill, the
        // mispredict's re-read, aged waiter. The re-read waits in mph.
        if (!mph) rrH = rrM;
        mph = true;
        ++cov["fill_held_reread"];
        fillGrant(fh, "fill_held");
      } else if (mpe) {
        n = mph ? rrH : rrM;
        if (mph) ++cov["reread_book_late"];
        mph = false;
        ++cov["reread"];
      } else if (fh == -2) {
      } else if (fh >= 0) {
        if (l0v || aged || fxs == 3 || candOk) ++cov["fill_held_block"];
        fillGrant(fh, "fill_held");
      } else if (agedC) {
        if (!hwo) {
          n = Grant{GK::Wait, Q.front().addr, Q.front().rid, Q.front().slot, false};
          n.ln = Q.front().line;
          n.d2q = Q.front().d2;
          n.st = Q.front().st;
          n.sti = Q.front().sti;
          Q.pop_front();
          ++cov["aged"];
        }
      } else if (fxs == 3) {
        n = Grant{GK::Fix, 0, 0, 0, fwM};
        if (fxw && !fwM) ++cov["fix_write_cancelled"];
        ++cov["fix"];
      } else if (l0vC) {
        n = Grant{GK::New, 0, 0, 0, false};
        L[c].won = true;
        L[c].held = blk;
        ++cov[blk ? "lead_order_block" : "new"];
      } else if (mp && flat) {
        n = Grant{GK::RR, l2.set << kWWY | l2.way, l2.rid, l2.slot, false};
        n.ln = int(l2.line);
      } else if (candC) {
        if (!hwo) {
          n = Grant{GK::Wait, candE.addr, candE.rid, candE.slot, false};
          n.ln = candE.line;
          n.d2q = candE.d2;
          n.st = candE.st;
          n.sti = candE.sti;
          if (!Q.empty()) Q.pop_front();
          else popped = true, ++cov["bypass"];
          ++cov["waiter"];
        }
      } else if (fa >= 0) {
        fillGrant(fa, "fill_unheld");
      }
    } else if (l0v && G.k == GK::New && l1.drop) ++cov["drop_busy"];
    if (G.k == GK::New && !realAcc && (n.k != GK::None)) ++cov[l1.drop ? "drop_freed" : "nomatch_freed"];
    if (n.k == GK::Wait && n.st) ++cov["store_read"];
    if (l2wait && !popped) Q.push_back(l2e);
    if (l2wait && st2) ++cov["store_wait"];
    if (Q.size() > kQD) fail("model: the queue overflows its credits");
    if (Q.size() > qmax) qmax = unsigned(Q.size());
    if (Q.size() + 3 >= kQD) ++cov["queue_deep"];
    if (mp) ++cov["mispredict"];
    if (l2v && !l2.drop && !l2.hit && l2.anym) ++cov["fold_match_miss"];
    if (l2v && !l2.drop && !l2.hit && !l2.anym) ++cov["no_match_miss"];
    // Credits.
    // Slice 2's D3: the D2 lookup of last cycle leaves, or waits; the retry's
    // outcome; the head's stamp; the next offer; the D1 lookup presented?
    bool e2 = false;
    {
      const size_t n0 = W.size();
      if (d3.v && d3.miss) {
        if (d3.pres && !o.v) fail("bench: no outcome for a presented miss");
        if (d3.pres && o.v && !o.wait) {
          e2 = true;
          ++cov["placed"];
        } else {
          Wt w = d3.w;
          w.cause = d3.pres ? o.why : 3;
          W.push_back(w);
          ++cov[d3.pres ? (o.why == 3 ? "wait_order" : "wait_mshr") : "wait_held"];
        }
      }
      // The relook's result at R+4: a hit takes its new way (stale again if
      // a fill wrote it since the read), a miss leaves for the miss-wait FIFO.
      bool x4m = false;
      if (rel.on && c == rel.a + 4) {
        relX4 = true, relX4At = c;
        if (Q.empty() || Q.front().line != rel.line) fail("model: a relook's head left");
        else if (rel.hit) {
          Ent &h = Q.front();
          h.addr = rel.set << kWWY | rel.way;
          h.stale = false;
          for (uint64_t x = rel.a + (narrow ? 1 : 0); x <= c; ++x) h.stale = h.stale || wAt(x, h.addr);
          ++cov[h.stale ? "relook_restale" : "relook_hit"];
        } else {
          const Ent h = Q.front();
          Q.pop_front();
          if (d3.v && d3.miss) fail("model: a relook's miss beside a D3 miss");
          W.push_back(Wt{h.pa, h.rid, h.op, h.fold, 3, h.excl, h.sti});
          x4m = true;
          ++cov["relook_miss"];
        }
        rel.on = false;
      }
      if (g2) {
        if (W.empty()) fail("model: a retry's outcome with no waiter");
        else if (!o.wait) {
          W.pop_front();
          e2 = true;
          ++cov["retry_placed"];
        } else {
          W.front().cause = o.why;
          ++cov["retry_again"];
        }
      }
      if (g2 || (d3.v && d3.miss && n0 == 0) || (x4m && n0 == 0)) hstamp = c;
      if (W.size() > wmax) wmax = unsigned(W.size());
      if (W.size() >= 3) ++cov["waiters_deep"];
      rovM = !W.empty() && !g0 && !g1;
      if (g0) ++cov["retry_grant"];
      const bool held = (wn2 || lq2) && !l2.dvp && !l2.hit;
      if (l1v) {
        L[c - 1].dvp = !l1.drop && W.empty() && !held;
        L[c - 1].dvx = order ? !l1.drop : L[c - 1].dvp;
      }
      // dcu_mshr's outcome for a miss presented now, a cycle on (a miss
      // behind this cycle's wait waits too: its bank order).
      if ((wn2 || lq2) && l2.dvp && !l2.hit) {
        Out n;
        n.v = true;
        if (o.v && o.wait) n.wait = true, n.why = 3;
        else if (g.below(3) == 0) n.wait = true, n.why = g.below(3);
        if (outAt.count(c + 1)) fail("bench: two outcomes in a cycle");
        outAt[c + 1] = n;
      }
      if (g0) {
        Out n;
        n.v = true;
        if (g.below(3) == 0) n.wait = true, n.why = g.below(3);
        if (outAt.count(c + 2)) fail("bench: two outcomes in a cycle");
        outAt[c + 2] = n;
      }
      d3 = D3{};
      if (wn2 || lq2) {
        d3.v = true;
        d3.miss = !l2.hit;
        d3.pres = l2.dvp;
        d3.w = Wt{l2.pa, l2.rid, l2.op, l2.fold, 0, l2.excl, l2.sti};
      }
      g2 = g1;
      g1 = g0;
    }
    const bool e1 = G.k == GK::Wait || (wn2 && l2.hit && !dst);
    owed += e1 + e2;
    if (e1 && e2) ++cov["two_credits"];
    if (owed) {
      wantEr[c + 1] = true;
      --owed;
    }
    // Drops: MIU refunds the credit.
    if (l1v && l1.drop) --out;
    // Answers and misses.
    if (wn2 && l2.hit && !mpr && !dst) {
      wantAv[c + 1] = Ans{true, l2.rid, l2.slot, false, false, l2.set << kWWY | l2.way};
      ansRec(c - 1, l2.set << kWWY | l2.way);
      if (l2.accLine != int(l2.line)) fail("model: a granted lookup answered from a way its line has left (tag-stale)");
    }
    // A waiter's answer launches at c + 3 (dcu_rarb's D3 a cycle after av);
    // the model ranks it aged when CCV_DCU_BANK_AGE has passed from its
    // lookup's D (its D2 - 1) by then (sim/dcu/dcu_core.cpp, the late
    // answers' rank). A re-read is never so old.
    const bool gWR = (G.k == GK::Wait && !G.st) || G.k == GK::RR;   // a store's read answers nothing
    if (gWR) ansRec(c, G.addr);
    if (g_nonsd && G.k == GK::Wait) {
      auto it = nsdAt.find(G.d2q);
      if (it != nsdAt.end() && it->second == G.addr) {
        ++cov[c == G.d2q + 1 ? "nsd_ctl_go1" : c == G.d2q + 2 ? "nsd_ctl_go2" : "nsd_ctl_go_late"];
        ++cov["nsd_ctl_dly_" + std::to_string(std::min<uint64_t>(c - G.d2q, 9))];
        for (const FSlot &f : FS)
          if (f.set << kWWY == (G.addr & ~((1u << kWWY) - 1)) && f.gone > c)
            ++cov[f.wayAt == ~uint64_t(0) ? "nsd_ctl_go_unpicked" : f.way == (G.addr & ((1u << kWWY) - 1)) ? "nsd_ctl_go_victim" : "nsd_ctl_go_other_way"];
      }
    }
    while (!ansAcc.empty() && ansAcc.front().first + 200 < c) ansAcc.erase(ansAcc.begin());
    if (gWR)
      wantAv[c + 2] = Ans{true, G.rid, G.slot, true, G.k == GK::Wait && c - G.d2q + 4 >= kAge, G.addr};
    // The park's re-read answers to rarb as any read does, neither late nor
    // aged, and dcu_park never parks it (no pav, no descriptor).
    if (G.k == GK::Park) {
      ansRec(c, G.addr);
      wantAv[c + 2] = Ans{true, G.rid, G.slot, false, false, G.addr, true};
    }
    // dcu_rarb's leads (DI-149): an answer may come next cycle (a waiter's
    // or re-read's access last cycle, or a lookup granted at D2), and of
    // those a lookup's, on its own slot.
    chk("avl", dut->avl_cc04h, prevWR || prevPk || wn2);
    chk("aown", dut->aown_cc04h, wn2);
    // MA rev 514 (6): a store lead that lost to a waiter's access or a
    // re-read acks at D3 beside that access's answer, each on its own lane.
    if (lq2 && st2 && l2.hit && (prevWR || wn2)) ++cov["store_ack_beside_answer"];
    if (wn2) chk("aoslot", dut->aoslot_cc04h, l2.slot);
    {
      const bool busyB = G.k == GK::Wait || G.k == GK::RR || G.k == GK::Fix;
      const bool gaEnB = !busyB && wndB;
      // With no waiter (none queued, no D2 loser) the RTL's wa is a stale
      // register, and what ga takes is a don't-care: the next waiter is
      // written (wnd holds the store) before its set is checked. Followed
      // from sck a cycle on (gaUnk); the hold computed from it then (shB) is
      // a don't-care too, under wnd.
      if (gaUnk) gaSetB = unsigned(dut->sck_set_cc04h), gaUnk = false;
      else chk("sck", dut->sck_set_cc04h, gaSetB);
      spinNext = pinM[gaSetB & (kSets - 1)];
      unsigned shs = gaEnB ? waSet : gaSetB;
      const unsigned gs = unsigned(G.addr >> kWWY);
      shB = (gWR && shs == gs) || (prevWR && shs == prevWRset) || (prev2WR && shs == prev2WRset);
      hnB = (n.k == GK::Wait && !popped) || (relX4 && relX4At == c) || (wndB && busyB);
      if (gaEnB) gaSetB = shs, gaWayB = waWay, gaUnk = !waReal;
      glB = gaEnB;
      prev2WRset = prevWRset;
      prevWRset = gs;
    }
    prev2WR = prevWR;
    prevWR = gWR;
    prevPk = G.k == GK::Park;
    // The store's ack lane (DI-189 (6)): a store at D2, its ack at D3 on its
    // own slot when it hit; the store read's access (G) and its {set, way}
    // and entry a cycle on.
    chk("sal", dut->sal_cc04h, lq2 && st2);
    if (lq2 && st2 && l2.hit) wantSav[c + 1] = Ans{true, l2.rid, l2.slot, false, false, 0}, ++cov["store_ack"];
    {
      auto it = wantSav.find(c);
      chk("sav", dut->sav_cc04h, it != wantSav.end());
      if (it != wantSav.end()) {
        chk("srid", dut->srid_cc04h, it->second.rid);
        chk("sslot", dut->sslot_cc04h, it->second.slot);
        wantSav.erase(it);
      }
    }
    chk("sg", dut->sg_cc04h, G.k == GK::Wait && G.st);
    if (prevSt) {
      chk("sga", dut->sga_cc04h, prevSga);
      chk("sgi", dut->sgi_cc04h, prevSgi);
    }
    prevSt = G.k == GK::Wait && G.st;
    prevSga = G.addr;
    prevSgi = G.sti;
    if ((wn2 || lq2) && l2.hit) plTouch.emplace(c + 2, std::make_pair(l2.set, l2.way));
    // The victim's snapshot (DI-43, MA rev 184): one a cycle, of a set outside
    // the fold table's margin: the oldest slot still without a way, else the
    // new payload (F+2), which otherwise waits without a way. Reserved: the
    // ways of the slots that have them, and of the write at W (held until the
    // snapshot sees it).
    auto inMargin = [&](unsigned set) {
      auto it = ftw.find(set);
      if (it == ftw.end()) return false;
      for (int64_t e : {it->second.first, it->second.second})
        if (e == int64_t(c) || e + 1 == int64_t(c)) return true;
      return false;
    };
    {
      // The candidate (DI-155 (1); DI-157, MA rev 464), named two cycles
      // ahead of its snapshot: its set on vck_set next cycle (the check),
      // dcu_park's answer the cycle after with the snapshot. A fill's lead
      // takes its cycle's check (dcu_park reads the lead's set), so the
      // payload is snapshotted next and the slot checked then waits. The
      // snapshot takes it alone, outside the margin.
      if (vckDue) chk("vck_set", dut->vck_set_cc04h, vckWant);
      int pk = -1;
      if (fPay) {
        FSlot f = fNext;
        f.pick = c;
        FS.push_back(f);
        // It yields to an older slot of its set still without a way (MA
        // rev 566, DI-243): a candidate then, not snapshotted on arrival
        // (--control pay_nohold drops the yield here and in the RTL). The
        // snapshot its lead's check paid for (its set's) goes to the oldest
        // such slot, not the one snapshotted last cycle; else none is taken.
        bool held = false;
        int ho = -1;
        for (size_t k = 0; k + 1 < FS.size(); ++k)
          if (FS[k].set == f.set && FS[k].wayAt == ~uint64_t(0) && FS[k].gone > c) {
            held = true;
            if (ho < 0 && FS[k].pick != snapPrev) ho = int(k);
          }
        if (inMargin(f.set)) ++cov["fill_resnap"];
        else if (held && !g_pnh) {
          ++cov["fill_held_waiter"];
          if (ho >= 0) pk = ho, ++cov["fill_held_handoff"];
        } else pk = int(FS.size() - 1);
      } else if (chkPrev != ~uint64_t(0)) {
        for (size_t k = 0; k != FS.size(); ++k)
          if (FS[k].pick == chkPrev && FS[k].pick != snapPrev && FS[k].wayAt == ~uint64_t(0) && FS[k].gone > c) {
            if (inMargin(FS[k].set)) ++cov["snap_cand_margin"];
            else pk = int(k);
          }
      }
      uint64_t snapPick = ~uint64_t(0);
      if (pk >= 0) {
        FSlot &f = FS[size_t(pk)];
        snapPick = f.pick;
        unsigned rsv = 0;
        for (const FSlot &x : FS)
          if (&x != &f && x.set == f.set && x.gone >= c && x.wayAt <= c) {
            rsv |= 1u << x.way;
            if (x.gone <= c + 1) ++cov[x.gone == c ? "victim_rsv_at_w" : "victim_rsv_at_grant"];
          }
        if (vpinSetDrv != int(f.set)) fail("bench: the snapshot's set is not the one checked");
        const unsigned pin = vpinDrv;
        // The reads in flight (DI-158): the last read (an access one or two
        // cycles back), this cycle's waiter or re-read, and the re-read a
        // booking or a held fill keeps waiting (DI-240, MA rev 565), out of
        // the pick.
        unsigned exm = 0;
        if (!g_vhp) {
          auto r1 = rdAt.find(c - 1);
          if (r1 == rdAt.end()) r1 = rdAt.find(c - 2);
          if (r1 != rdAt.end() && r1->second >> kWWY == f.set) exm |= 1u << (r1->second & (kWays - 1));
          if ((G.k == GK::Wait || G.k == GK::RR || G.k == GK::Park) && G.addr >> kWWY == f.set) exm |= 1u << (G.addr & (kWays - 1));
          if (mphQ && rrHa >> kWWY == f.set) {
            exm |= 1u << (rrHa & (kWays - 1));
            ++cov["np_exclude_held"];
          }
          if (exm & ~(rsv | pin)) ++cov["np_exclude"];
        }
        const unsigned rsvp = rsv | pin | exm;
        int vw = -1;
        for (unsigned w = 0; w < kWays && vw < 0; ++w)
          if (tags[f.set][w] < 0 && !(rsvp >> w & 1)) vw = int(w);
        if (vw >= 0) ++cov["victim_invalid"];
        else {
          const unsigned pv = plVictimRef(pl[f.set]);
          if (!(rsvp >> pv & 1)) vw = int(pv), ++cov["victim_plru"];
          else {
            ++cov[(pin >> pv & 1) && !(rsv >> pv & 1) ? "victim_pinned" : "victim_skip"];
            for (unsigned w = 0; w < kWays && vw < 0; ++w)
              if (!(rsvp >> w & 1)) vw = int(w);
          }
        }
        if (rsv) ++cov["victim_rsv_set"];
        snapSet[c] = int(f.set);
        if (vw < 0) {
          ++cov["victim_pin_wait"];
          if (!f.pw) f.pwAt = c;
          f.pw = true;
        } else {
          f.way = unsigned(vw);
          f.wayAt = c + 1;
          f.vv = tags[f.set][vw] >= 0;
          ++cov[f.vv ? "victim_valid_wait" : "victim_invalid_now"];
          const uint64_t wt = c - f.pick;
          ++cov["snap_wait_" + std::to_string(wt)];
          if (!f.pw && wt > 4 * (kNfw - 1) + 2) fail("model: a fill waited past its snapshot bound");
          if (ilru && f.pf) ++cov["fill_pf_untouched"];
          else plFill.emplace(c + 3, std::make_pair(f.set, f.way));
        }
      }
      if (fPay) ++cov["fill"];
      // The slot checked next cycle: not the one snapshotted now (the one
      // checked now may be named again).
      const uint64_t chkNow = fLead ? ~uint64_t(0) : predPick;
      const uint64_t chkName = predPick;
      predPick = ~uint64_t(0);
      bool predPw = false;   // (a pinned-out slot is named last)
      // (the RTL's pnv, two cycles after the no-victim snapshot)
      auto xpw = [&](const FSlot &x) { return x.pw && c >= x.pwAt + 2; };
      for (const FSlot &x : FS)
        if (x.wayAt == ~uint64_t(0) && x.gone > c + 1 && x.pick != snapPick &&
            (predPick == ~uint64_t(0) || xpw(x) < predPw || (xpw(x) == predPw && x.pick < predPick)))
          predPick = x.pick, predPw = xpw(x), vckWant = x.set;
      vckDue = predPick != ~uint64_t(0);
      if (fLead && chkName != ~uint64_t(0)) ++cov["pin_check_lost_to_lead"];
      chkPrev = chkNow;
      snapPrev = snapPick;
    }
    // dcu_park's check now: the lead's set (from dcu_mshr) when a lead
    // came, else vck_set; its answer next cycle.
    vpinSetNext = fLead ? int(fNew.set) : int(dut->vck_set_cc04h & (kSets - 1));
    vpinNext = pinM[unsigned(vpinSetNext)];
    FS.erase(std::remove_if(FS.begin(), FS.end(), [&](const FSlot &x) { return x.gone <= c; }), FS.end());
    fNew.pf = rnd && pg.below(3) == 0;
    if (fLead) fNext = fNew;
    // dcu_fix sees its access and lets go.
    if (G.k == GK::Fix) {
      fxs = 0;
      fxGap = 2;
    }
    // The relook's ask (the RTL's xv flop): taken in a cycle no lead names
    // the bank; else asked anew when the head is stale and none is in flight.
    {
      if (krel.on && c == krel.a + 3) krel.on = false;
      if (xvM && askPf) {
        if (ls < 0) {
          krel = ask;
          krel.on = true;
          krel.a = c;
          xvM = askPf = false;
          ++cov["pf_check"];
          if (hs0) ++cov["pf_check_stale_wait"];
        } else {
          ++cov["pf_check_held"];
        }
      } else if (xvM) {
        if (ls < 0) {
          rel = ask;
          rel.on = true;
          rel.a = c;
          rel.hit = false;
          for (unsigned w = 0; w < kWays; ++w)
            if (rtags[rel.set][w] == rel.line) rel.hit = true, rel.way = w;
          xvM = false;
          ++cov["relook"];
        } else {
          ++cov["relook_held"];
        }
      } else if (!xb0 && hs0) {
        xvM = true;
        ask = Rel{};
        ask.set = Q.front().addr >> kWWY;
        ask.pa = Q.front().pa;
        ask.line = Q.front().line;
      } else if (!xb0 && phPrev) {
        // The prefetcher's check (DI-232): an idle bank (both FIFOs empty
        // as its flops hold them), its head shown last cycle and still now.
        if (!qe0) ++cov["pf_busy"];
        else if (!phvDrv) ++cov["pf_head_left"];
        else {
          xvM = askPf = popNext = true;
          ask = Rel{};
          ask.set = unsigned(phLine >> kNB) & (kSets - 1);
          ask.pa = phLine;
          ++cov["pf_ask"];
        }
      }
    }
    // The fill's grant is offered (mc) and dcu_btag takes it; the grant is
    // confirmed at W (mw). An offer taken and not granted is a spare read
    // (DI-25, DI-72, DI-73).
    ++checked;
    if (n.k == GK::Fill && !dut->mc_cc04h) fail("mc: a fill granted unoffered");
    chk("mw", dut->mw_cc04h, G.k == GK::Fill);
    if (dut->mc_cc04h && pfree && n.k != GK::Fill) ++cov["dcu_tag_rmw_spare"];
    if (n.k == GK::Wait) qwMax = std::max(qwMax, unsigned(c - n.d2q));
    // The rewrite's cancel, as dcu_bctl's flops take it this cycle.
    {
      // (a booked write on the rewrite's row cancels it as a fill's does)
      const bool fkn = (G.k == GK::Fill || G.k == GK::Book) && G.addr == faM;
      if (G.k == GK::Book && G.addr == faM) ++cov["fix_book_cancel"];
      const bool fkk = (fkM || fkn);
      const bool fkC = G.k == GK::Fix && !G.w;
      if (fxs == 2) fwM = fxw && !fkk, faM = fxa;
      else if (fkk) fwM = false;
      if (fkC) fkM = false;
      else if (fkn) fkM = true;
    }
    // dcu_rarb's go a cycle after the want, unless withheld (bkw, fhq, or
    // another bank's); dcu_park's want falls after the go, and rises now
    // and then on a way pinned 8 cycles or more that no fill holds.
    if (g_park && rnd) {
      const bool bkwD = dut->bkw_cc04h, fhqD = dut->fhq_cc04h;
      const bool goN = pkWant && !pkGo && !bkwD && !fhqD && kpg.below(4) != 0;
      if (pkWant && !pkGo && (bkwD || fhqD)) ++cov[bkwD ? "park_go_bkw" : "park_go_fhq"];
      bool wantN = pkWant && !pkGo;
      if (!pkWant && !pkGo && G.k != GK::Park && kpg.below(6) == 0) {
        const unsigned st = kpg.below(g_nset), w0 = kpg.below(kWays);
        for (unsigned i = 0; i < kWays && !wantN; ++i) {
          const unsigned w = (w0 + i) % kWays;
          bool ok = (pinM[st] >> w & 1) && pinAt[st][w] + 8 <= c && tags[st][w] >= 0;
          for (const FSlot &f : FS)
            ok = ok && !(f.set == st && (f.wayAt == ~uint64_t(0) || f.way == w));
          if (ok) {
            wantN = true;
            pkSet = st, pkWay = w, pkLine = tags[st][w];
            pkRid = kpg.below(1u << kWI), pkSlot = kpg.below(kSlots);
            ++cov["park_want"];
          }
        }
      }
      if (wantN || goN) pkPinTill = c + 8;
      pkWant = wantN;
      pkGo = goN;
    }
    if (n.k == GK::Evict) evG = c + 1;
    ewtExp = false;
    for (const FSlot &f : FS) ewtExp = ewtExp || (f.dty && !f.evd && f.gone > c);
    ewtExp = ewtExp && !wofL;
    G = n;
    edge();
  }
};

Bench::DWord Bench::randWord(Gen &g) {
  DWord w{};
  for (unsigned i = 0; i < kDW; ++i) w[i] = uint32_t(g.r());
  w[kDW - 1] &= (1u << (kDB % 32)) - 1;   // 1,096 bits: the top word's low 8
  return w;
}

int run(const std::string &scenario, const char *vcd, bool flat, bool nofree, bool order, bool unheld,
        bool nomargin, bool flood, bool creditPlus, bool nostale, bool narrow) {
  Bench b(vcd);
  b.flood = flood;
  if (creditPlus) b.pcr = Bench::kPc + 1;   // the control: a credit the port has no entry for
  b.flat = flat;
  b.nofree = nofree;
  b.order = order;
  b.unheld = unheld;
  b.nomargin = nomargin;
  b.nostale = nostale;
  b.narrow = narrow;
  b.dataRate = scenario.empty() ? 0 : scenario == "idle" ? ~0u : scenario == "medium" ? 12 : 2;
  // A control proves the bench's own comparison catches its fault: the RTL's
  // assertions, which a diverged stimulus can trip first, are off for it.
  if (flat || nofree || order || unheld || nomargin || g_khd0) Verilated::assertOn(false);
  Gen g(g_seed);
  b.reset();
  const bool rnd = scenario.empty();
  b.sameSet = rnd;
  // The prefetcher's head and fill bits draw from their own stream; INSERT_LRU
  // is on for odd seeds (the default's among them), off for even.
  b.pg = Gen(g_seed * 0x9E3779B97F4A7C15ull + 1);
  b.wg = Gen(g_seed * 0x9E3779B97F4A7C15ull + 2);
  b.ilru = rnd && (g_seed & 1);
  // Preload: each set's ways, a few left invalid, lines sharing folds.
  if (scenario != "idle") {
    for (unsigned s = 0; s < kSets; ++s) {
      std::vector<unsigned> pool;
      for (unsigned l = 0; l < kLines; ++l) pool.push_back(l);
      for (unsigned w = 0; w < kWays; ++w) {
        if (rnd && g.below(8) == 0) continue;
        const unsigned k = g.below(unsigned(pool.size()));
        b.fill(s, w, int(pool[k]));
        pool.erase(pool.begin() + k);
      }
    }
    b.edge();
    b.edge();
  }
  const unsigned n = rnd ? 80000 : scenario == "idle" ? 3000 : 6000;
  for (unsigned i = 0; i < n; ++i) {
    const unsigned phase = (i / 500) % 4;
    bool lead;
    if (scenario == "idle") lead = false;
    else if (scenario == "medium") lead = g.below(3) == 0;
    else if (scenario == "high") lead = g.below(10) < 9;
    else lead = phase == 0 ? g.below(10) < 9 : phase == 1 ? g.below(3) == 0
               : phase == 2 ? true : g.below(2) == 0;
    // Fills: a few in medium, more in high and random (a burst now and then,
    // so a set's ways are reserved together and writes wait for the bank).
    bool flead;
    if (scenario == "idle") flead = false;
    else if (scenario == "medium") flead = g.below(16) == 0;
    else if (scenario == "high") flead = g.below(6) == 0;
    else flead = phase == 2 ? g.below(6) == 0 : g.below(30) == 0;
    // Random: now and then a stretch with no lookups and fills going on, so
    // the bank goes idle while dirty victims leave (the prefetcher's checks
    // land beside their writes: the victim's hold, MA rev 569). Only under
    // --vf, so every other run and control keeps its stimulus and seeds.
    b.vfStretch = rnd && g_vf && i % 2000 >= 1800;
    if (b.vfStretch) lead = false, flead = g.below(8) == 0;
    b.step(g, lead, rnd, !rnd, flead);
    // --control unheld: its model's slots part from the RTL's, and the bench
    // would then drive past the RTL's contract: stop at the first mismatch.
    if (unheld && b.fails) break;
  }
  if (rnd) {
    // A narrowed run (--sets N) requires only its own bins; the held-payload
    // bins never happen where the payload ignores the hold (pay_nohold).
    if (g_nset < kSets) {
      for (const char *k : {"fill", "fill_held_waiter", "fill_held_handoff"})
        if (!b.cov[k] && !(g_pnh && std::strncmp(k, "fill_held", 9) == 0)) {
          std::fprintf(stderr, "bctl: coverage: %s never happened\n", k);
          ++b.fails;
        }
    } else {
      for (const char *k : {"reread", "aged", "answer_aged", "fix", "new", "waiter", "bypass", "queue_deep",
                            "drop_freed", "nomatch_freed", "mispredict", "fold_match_miss",
                            "no_match_miss", "two_credits", "placed", "wait_mshr", "wait_order",
                            "wait_held", "retry_grant", "retry_placed", "retry_again", "waiters_deep",
                            "fill", "victim_invalid", "victim_plru", "victim_skip", "victim_rsv_set",
                            "fill_held", "fill_unheld", "fill_held_block", "fill_held_reread",
                            "margin_reread", "fill_resnap", "victim_rsv_at_grant", "victim_rsv_at_w",
                            "port_write", "fill_yield", "fill_yield_unheld", "fill_wins_port", "port_wait",
                            "stale_queue", "stale_d2_loser", "relook", "relook_held",
                            "relook_hit", "relook_miss", "dcu_tag_rmw_wait", "dcu_tag_rmw_spare",
                            "dat_read", "dat_write_fill", "cap_stop_aged", "cap_stop_new", "cap_stop_wait",
                            "victim_pinned", "victim_pin_wait", "snap_cand_margin",
                            "store_read", "store_wait", "store_bk_wait", "store_ack", "store_ack_beside_answer",
                            "lead_order_block", "pf_ask", "pf_check", "pf_check_held", "pf_check_wb", "pf_check_victim", "pf_busy",
                            "pf_head_left", "pf_gone", "book_write", "book_ue", "dat_write_book",
                            "reread_book_hold", "fill_held_waiter", "fill_held_handoff", "wck_write", "wpin_idle", "store_hold", "store_pin_wait",
                            "victim_dirty", "victim_clean", "evict_no_offer", "evict_wait_wb", "fill_held_evict", "fill_unheld_evict"})
        // (pf_check_victim is required of the --vf runs, which carry the victim's stimulus)
        if (!b.cov[k] && !(nostale && std::strncmp(k, "stale", 5) == 0) && !(nostale && std::strncmp(k, "relook", 6) == 0) &&
            !(!g_vf && !std::strcmp(k, "pf_check_victim"))) {
          std::fprintf(stderr, "bctl: coverage: %s never happened\n", k);
          ++b.fails;
        }
      if (g_park)
        for (const char *k : {"park_want", "park_reread", "park_go_bkw", "park_go_fhq", "park_fill_first",
                              "park_holds_bank", "reread_park_hold", "store_park_wait"})
          if (!b.cov[k]) {
            std::fprintf(stderr, "bctl: coverage: %s never happened\n", k);
            ++b.fails;
          }
      // --nsd: the window's loser with the FIFO empty, the one nsd alone
      // keeps from going at D2 + 1 (MA rev 578 (6)).
      if (g_nsdAim)
        for (const char *k : {"nsd_aim", "np_d2_loser_empty"})
          if (!b.cov[k] && !(g_nonsd && !std::strcmp(k, "np_d2_loser_empty"))) {
            std::fprintf(stderr, "bctl: coverage: %s never happened\n", k);
            ++b.fails;
          }
      if (g_old && !b.cov["store_old_wait"]) {
        std::fprintf(stderr, "bctl: coverage: store_old_wait never happened\n");
        ++b.fails;
      }
      // A loser in the window at its own D2 (DI-232): none where the window
      // is off (victim_hit_parks) or that loser is queued fresh (no_nsd).
      if (!g_vhp && !g_nonsd && !b.cov["np_d2_loser_now"]) {
        std::fprintf(stderr, "bctl: coverage: np_d2_loser_now never happened\n");
        ++b.fails;
      }
      if (b.ilru && !b.cov["fill_pf_untouched"]) {
        std::fprintf(stderr, "bctl: coverage: fill_pf_untouched never happened\n");
        ++b.fails;
      }
    }
    std::fprintf(stderr, "bctl: coverage:");
    for (auto &kv : b.cov) std::fprintf(stderr, " %s=%u", kv.first.c_str(), kv.second);
    std::fprintf(stderr, " queue_max=%u waiters_max=%u port_wait_max=%u held_wait_max=%u port_queue_max=%u head_wait_max=%u\n",
                 b.qmax, b.wmax, b.pwMax, b.hwMax, b.pqMax, b.qwMax);
  }
  const char *ctl = flat     ? " control flat:"
                    : nofree ? " control nofree:"
                    : order  ? " control order:"
                    : unheld ? " control unheld:"
                    : nomargin ? " control nomargin:"
                    : nostale ? " control nostale:"
                    : narrow ? " control narrow:"
                    : g_mcmark ? " control mc_mark:"
                    : g_wdsel ? " control wdsel:"
                    : g_lbyp ? " control lead_bypass:"
                    : g_nog2 ? " control no_g2:"
                    : g_san ? " control store_answer:"
                    : g_nonsd ? " control no_nsd:"
                    : g_pnh ? " control pay_nohold:"
                    : g_vhp ? " control victim_hit_parks:"
                    : g_rhd ? " control reread_held:"
                    : g_rbk ? " control reread_book:"
                    : g_exh ? " control exm_held:"
                    : g_wfo ? " control wf_other:"
                    : g_fnk ? " control fixnokill:"
                    : g_khd0 ? " control khd0:"
                    : g_novf ? " control novf:"
                    : g_clv ? " control clean_victim:"
                    : g_wcki ? " control wckignored:"
                    : g_pgu ? " control park_unheld:"
                    : g_snh ? " control store_nohold:"
                    : g_snp ? " control store_nopin:"
                    : g_pos ? " control park_old_stores:"
                             : ":";
  std::printf("bctl%s %s: %llu cycles, %u values checked, %u mismatches: %s\n", ctl,
              rnd ? "random" : scenario.c_str(), (unsigned long long)b.cyc, b.checked, b.fails,
              b.fails ? "FAIL" : "PASS");
  return b.fails ? 1 : 0;
}

}  // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  g_argv = argv;
  std::string scenario;
  const char *vcd = nullptr;
  bool flat = false, nofree = false, order = false, unheld = false, nomargin = false;
  bool flood = false, creditPlus = false, nostale = false, narrow = false;
  for (int i = 1; i < argc; ++i)
    if (!std::strcmp(argv[i], "--flood")) flood = true;
    else if (!std::strcmp(argv[i], "--old")) g_old = true;
    else if (!std::strcmp(argv[i], "--park")) g_park = true;
    else if (!std::strcmp(argv[i], "--nsd")) g_nsdAim = true;
    else if (!std::strcmp(argv[i], "--vf")) g_vf = true;
  for (int i = 1; i + 1 < argc; ++i) {
    if (!std::strcmp(argv[i], "--control")) {
      if (!std::strcmp(argv[i + 1], "flat")) flat = true;
      else if (!std::strcmp(argv[i + 1], "nofree")) nofree = true;
      else if (!std::strcmp(argv[i + 1], "order")) order = true;
      else if (!std::strcmp(argv[i + 1], "unheld")) unheld = true;
      else if (!std::strcmp(argv[i + 1], "nomargin")) nomargin = true;
      else if (!std::strcmp(argv[i + 1], "credit_plus")) creditPlus = true;
      else if (!std::strcmp(argv[i + 1], "nostale")) nostale = true;
      else if (!std::strcmp(argv[i + 1], "narrow")) narrow = true;
      else if (!std::strcmp(argv[i + 1], "no_nsd")) g_nonsd = true;
      else if (!std::strcmp(argv[i + 1], "pay_nohold")) g_pnh = true;   // (against dcu_bctl_pnh)
      else if (!std::strcmp(argv[i + 1], "mc_mark")) g_mcmark = true;   // (against dcu_bctl_mcm: the model unchanged)
      else if (!std::strcmp(argv[i + 1], "wdsel")) g_wdsel = true;
      else if (!std::strcmp(argv[i + 1], "lead_bypass")) g_lbyp = true;
      else if (!std::strcmp(argv[i + 1], "no_g2")) g_nog2 = true;
      else if (!std::strcmp(argv[i + 1], "store_answer")) g_san = true;
      else if (!std::strcmp(argv[i + 1], "reread_book")) g_rbk = true;   // (against dcu_bctl_rbk: the model unchanged)
      else if (!std::strcmp(argv[i + 1], "reread_held")) g_rhd = true;   // (against dcu_bctl_rbk: the model unchanged)
      else if (!std::strcmp(argv[i + 1], "exm_held")) g_exh = true;   // (against dcu_bctl_exh: the model unchanged)
      else if (!std::strcmp(argv[i + 1], "wf_other")) g_wfo = true;   // (against dcu_bctl_wfo: the model unchanged)
      else if (!std::strcmp(argv[i + 1], "park_old_stores")) g_pos = true;   // (against dcu_bctl_pos: the model unchanged)
      else if (!std::strcmp(argv[i + 1], "khd0")) g_khd0 = true;   // (against dcu_bctl_khd0: the model unchanged)
      else if (!std::strcmp(argv[i + 1], "novf")) g_novf = true;   // (against dcu_bctl_novf: the model unchanged)
      else if (!std::strcmp(argv[i + 1], "clean_victim")) g_clv = true;   // (against dcu_bctl_clv: the model unchanged)
      else if (!std::strcmp(argv[i + 1], "wckignored")) g_wcki = true;   // (against dcu_bctl_wcki: the model unchanged)
      else if (!std::strcmp(argv[i + 1], "park_unheld")) g_pgu = true;   // (against dcu_bctl_pgu, with --park: the model unchanged)
      else if (!std::strcmp(argv[i + 1], "store_nopin")) g_snp = true;   // (against dcu_bctl_snp: the model unchanged)
      else if (!std::strcmp(argv[i + 1], "store_nohold")) g_snh = true;   // (against dcu_bctl_snh: the model unchanged)
      else if (!std::strcmp(argv[i + 1], "fixnokill")) g_fnk = true;   // (against dcu_bctl_fnk: the model unchanged)
      else if (!std::strcmp(argv[i + 1], "victim_hit_parks")) g_vhp = true;   // (against dcu_bctl_vhp)      // (against dcu_bctl_wds: the model unchanged)
      else {
        std::fprintf(stderr, "bctl: unknown control %s\n", argv[i + 1]);
        return 2;
      }
    }
    if (!std::strcmp(argv[i], "--sets")) {
      g_nset = unsigned(std::strtoul(argv[i + 1], nullptr, 0));
      if (g_nset < 1 || g_nset > kSets) {
        std::fprintf(stderr, "bctl: --sets takes 1 to %u\n", kSets);
        return 2;
      }
    }
    if (!std::strcmp(argv[i], "--seed")) g_seed = std::strtoull(argv[i + 1], nullptr, 0);
  }
  for (int i = 1; i + 2 < argc; ++i)
    if (!std::strcmp(argv[i], "--cg")) {
      scenario = argv[i + 1];
      vcd = argv[i + 2];
      if (scenario != "idle" && scenario != "medium" && scenario != "high") {
        std::fprintf(stderr, "bctl: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, flat, nofree, order, unheld, nomargin, flood, creditPlus, nostale, narrow);
}
