//===-- kill_tb.cpp - rau_kill against a value model ----------------------===//
//
// Drives rtl/rau/rau_kill.sv and holds its outputs, every cycle, to a value
// model of the RAU tab's Kill flow, its kill state and fault identity, and
// its CSR map, in the model's terms (sim/rau/rau_core.cpp: takeCfg()'s kill
// request, takeStatus()'s fault, takeMigDone()'s ue, takeAcks(),
// requestMc(), startPending(), startKill(), endKill(), latchFault()), at
// the RTL's documented timing (rtl/rau/rau_kill.sv's header): a request
// registered in t, kill_valid in t + 1, the mask and epoch from t + 2 (the
// slot mask from t's tables); an ack latched first, the kill ending on the
// latch; the fault identity in two stages from t + 1, shown from t + 3; the
// CSR response two cycles after the request lands.
//
// The bench plays the rest of RAU and the eight receivers: tables that
// move (contexts, CTA slots, grid entries with unique live tags, a staging
// grid), rau_intake's taken bits a cycle after a kill takes a grid,
// rau_ctx's registered status warp, acks that rise a random time after
// kill_valid with the epoch they saw (some hold the old level a few cycles
// first, some never come, for the watchdog), and CSR traffic over the map,
// kill_limit small at times. Each segment starts with a reset; a machine
// check leaves RAU dead until the next.
//
// Runs: random segments. --cg <idle|medium|high> <vcd> runs one
// clock-gating scenario (tools/check-cg.py). --control <c> runs the model
// with one rule broken, and the run must fail (test/rau/run-rtl.sh):
//   epoch     an ack of any epoch counts (the model's ignore-epoch)
//   watchdog  the watchdog never fires (no-watchdog)
//   fidover   the fault identity latches at every fault (fault-id-overwrite)
//   merge     a fault kill leaves the pending host kills for a kill of their
//             own (host-after-fault)
// Exit 0 only with no mismatch and every coverage point hit (outside --cg).
//===----------------------------------------------------------------------===//
#include "Vrau_kill.h"
#include "ccv_csr.h"
#include "ccv_params.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include <array>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <memory>
#include <random>
#include <string>
#include <type_traits>

namespace {

constexpr unsigned kNW = 32, kNS = 8, kNG = 8, kNK = 8, kMiu = 4, kNOC = 16;
constexpr unsigned kLimit0 = 8250;          // CCV_RAU_KILL_LIMIT

// The CSR map (TI-811): every offset and field position from ccv_csr.h,
// never a literal. The old map's KILL_LIMIT offset, 0x00, is BLK_ID now.
const ccv_csr::Word &csrWord(const char *n) {
  for (const auto &w : ccv_csr::kHeader)
    if (!std::strcmp(w.name, n)) return w;
  for (const auto &w : ccv_csr::kWindow_rau)
    if (!std::strcmp(w.name, n)) return w;
  std::fprintf(stderr, "kill_tb: no CSR word %s\n", n);
  std::abort();
}
unsigned csrLo(const char *n, const char *f) {
  const ccv_csr::Word &w = csrWord(n);
  for (unsigned i = 0; i < w.nfields; ++i)
    if (!std::strcmp(w.fields[i].name, f)) return w.fields[i].lo;
  std::fprintf(stderr, "kill_tb: no field %s.%s\n", n, f);
  std::abort();
}
const unsigned oBlk = csrWord("BLK_ID").offset, oCg = csrWord("CG_CTRL").offset,
               oStat = csrWord("STATUS").offset, oLim = csrWord("KILL_LIMIT").offset,
               oKst = csrWord("KILL_STATUS").offset, oFid = csrWord("FAULT_ID").offset,
               oFcta = csrWord("FAULT_CTAID").offset, oDsl = csrWord("DEBUG_SEL").offset,
               oBu = csrWord("BRINGUP").offset, oOc0 = csrWord("CNT_LAUNCHES").offset,
               oKh = csrWord("CNT_KILLS_HOST").offset;
const unsigned cgoL = csrLo("CG_CTRL", "cg_override"), cgqL = csrLo("CG_CTRL", "hyst_quiesce"),
               cgsL = csrLo("CG_CTRL", "hyst_stall");
const uint32_t kCgRst = csrWord("CG_CTRL").reset;   // the map's reset (WA re:WI-128: override 0)
const unsigned idlL = csrLo("STATUS", "idle");
// A write names a writable word (not RO, not reserved, not past the
// window's end); anything else errs and changes nothing (WA re:WI-128).
bool csrWritable(unsigned off) {
  for (const auto &w : ccv_csr::kHeader)
    if (w.offset == off) return w.access != ccv_csr::kRo;
  for (const auto &w : ccv_csr::kWindow_rau)
    if (w.offset == off) return w.access != ccv_csr::kRo;
  return false;
}
bool csrRo(unsigned off) {
  for (const auto &w : ccv_csr::kHeader)
    if (w.offset == off) return w.access == ccv_csr::kRo;
  for (const auto &w : ccv_csr::kWindow_rau)
    if (w.offset == off) return w.access == ccv_csr::kRo;
  return false;
}
unsigned csrEnd() {
  unsigned e = 0;
  for (const auto &w : ccv_csr::kWindow_rau) e = w.offset > e ? w.offset : e;
  return e;
}
const unsigned kEnd = csrEnd();   // 0x88
// A slot sees the word alone, the host address's [7:2] (TI-801 (2), TI-818):
// csr_req is {word, data, we}. The value model keeps byte offsets.
constexpr unsigned kWW = ccv::prelim::kWCsrWord, kWMask = (1u << kWW) - 1;
uint64_t csrReq(unsigned off, uint32_t d, bool we) {
  return (uint64_t((off >> 2) & kWMask) << 33) | (uint64_t(d) << 1) | uint64_t(we);
}
unsigned csrOff(uint64_t rq) { return (unsigned(rq >> 33) & kWMask) << 2; }
const uint32_t kBlkId = (ccv_csr::kMapRevision << 16) | (ccv_csr::kInst_rau << 8) | ccv_csr::kType_rau;
constexpr unsigned kOldLim = 0x00;   // the old map's KILL_LIMIT
std::string g_ctl;
int g_argc;
char **g_argv;

template <typename T> void put(T &s, unsigned lsb, unsigned w, uint64_t v) {
  for (unsigned i = 0; i < w; ++i) {
    const unsigned b = lsb + i;
    const uint64_t bit = (v >> i) & 1u;
    if constexpr (std::is_integral_v<T>) s = T((s & ~(T(1) << b)) | (T(bit) << b));
    else s[b / 32] = (s[b / 32] & ~(1u << (b % 32))) | (uint32_t(bit) << (b % 32));
  }
}
template <typename T> uint64_t get(const T &s, unsigned lsb, unsigned w) {
  uint64_t v = 0;
  for (unsigned i = 0; i < w; ++i) {
    const unsigned b = lsb + i;
    uint64_t bit;
    if constexpr (std::is_integral_v<T>) bit = (uint64_t(s) >> b) & 1u;
    else bit = (s[b / 32] >> (b % 32)) & 1u;
    v |= bit << i;
  }
  return v;
}

// The rest of RAU, as rau_kill reads it.
struct Tables {
  std::array<bool, kNW> live{};
  std::array<unsigned, kNW> slot{}, wic{};
  std::array<bool, kNS> slive{};
  std::array<unsigned, kNS> sgrid{};
  std::array<uint32_t, kNS> ctaid{};
  std::array<bool, kNG> glive{};
  std::array<unsigned, kNG> gtag{};
  bool sgv = false;
  unsigned sgtag = 0;
  bool qsc = false;   // the parent's registered quiesced term (STATUS.idle)
};

// One cycle's requests: as lead valids, driven now; as payloads, landing
// the cycle after.
struct Req {
  bool host = false, fault = false, ue = false, csr = false, stend = false;
  bool cfgo = false, sto = false, mdo = false;   // a cfg, status or mig_done with no kill in it
  unsigned grid = 0, warp = 0;   // the kill's tag (0xff: CRU's machine check), the status warp
  uint64_t csrq = 0;             // {word6, data32, we}
};

// Kinds as the RTL's kkind: 0 host, 1 fault, 4 | origin a machine check
// (origin 1 CRU, 2 the watchdog, 3 PCA's ue).
constexpr unsigned kHost = 0, kFault = 1, kMcWd = 6;
bool isMc(unsigned k) { return k >= 4; }

// The value model's state, as the outputs show it in a cycle.
struct State {
  // A kill registered in the cycle before: kill_valid now (kv), or a host
  // kill with no LIVE slot (hk0); its kind.
  bool kv = false, hk0 = false;
  unsigned kind = 0;
  // The waiting kill.
  bool wait = false, kend = false, dead = false;
  unsigned wkind = 0;
  unsigned epoch = 0, acked = 0, count = 0;   // count: cycles since kill_valid
  bool ge = false;               // count >= kill_limit, as the watchdog's flop holds it
  uint32_t mask = 0;
  unsigned slm = 0;              // the slot mask, registered at the start's cycle
  // Pending: host kills by grid entry ([kNG] the staged grid), the fault.
  unsigned ph = 0;
  unsigned fpv = 0;              // pending entries gone free, captured while a kill runs (kc's group)
  bool pf = false, fl = false;   // fl: a fault registered in the cycle before
  // CSRs.
  unsigned limit = kLimit0, sticky = 0, dbg = 0, bu = 0, cgo = (kCgRst >> cgoL) & 1u, cghq = (kCgRst >> cgqL) & 0x3fu,
           cghs = (kCgRst >> cgsL) & 0x3fu;
  bool fv = false, f2 = false;   // f2: the identity's second stage is due
  unsigned fwarp = 0, fwic = 0, ftag = 0, fslot = 0;
  uint32_t fcta = 0;
  std::array<uint32_t, 3> cnt{};
  bool rq_v = false;             // a request landed in the cycle before
  uint64_t rq = 0;
  uint32_t ocs = 0;              // the outside counter the request named, where it landed
  bool done = false, cclr_v = false, err = false;
  uint32_t rdata = 0;
  unsigned cclr_i = 0;
};

struct Model {
  State s;
  std::map<std::string, unsigned> cov;

  static unsigned need(unsigned wkind) { return isMc(wkind) ? (0xffu & ~(1u << kMiu)) : 0xffu; }

  // The cycle's edge: s is the state now, the rest what lands now. taken:
  // rau_intake's taken bits (a grid a kill already took).
  State next(const Req &rq, const Tables &tb, const std::array<bool, kNG> &taken,
             const std::array<bool, kNK> &ack, const std::array<unsigned, kNK> &aep,
             const std::array<uint32_t, kNOC> &ocnt, unsigned fw) {
    const State &c = s;
    State n = c;
    const bool killing = c.kv || c.wait;
    const bool mcrun = (c.kv && isMc(c.kind)) || (c.wait && isMc(c.wkind));

    // takeAcks(): an ack counts with the current epoch, while the kill waits;
    // each is latched first, and the kill ends on the latch.
    unsigned ackn = c.acked;
    bool allin = false;
    if (c.wait && !c.kv) {
      for (unsigned i = 0; i < kNK; ++i) {
        const bool cur = ack[i] && (aep[i] == c.epoch || g_ctl == "epoch");
        if (ack[i] && aep[i] != c.epoch) ++cov["ack_stale"];
        if (cur) ackn |= 1u << i;
      }
      allin = (c.acked & need(c.wkind)) == need(c.wkind);
    }
    // The watchdog: from kill_valid's cycle (count 0), a host or fault kill.
    const bool fire_at_kv = c.kv && c.limit == 0 && !isMc(c.kind);
    const bool fire_wait = c.wait && !c.kv && !isMc(c.wkind) && c.ge;
    const bool fire = (fire_at_kv || fire_wait) && !allin && g_ctl != "watchdog";

    // requestMc(): CRU's all-ones kill, PCA's ue, the watchdog; ignored while
    // dead or while a machine check runs; the first origin wins.
    const bool mcc = rq.host && rq.grid == 0xff, mcu = rq.ue;
    const bool mcr = (mcc || mcu || fire) && !c.dead && !mcrun;
    const unsigned origin = mcc ? 1 : mcu ? 3 : 2;
    if ((mcc || mcu) && mcrun) ++cov["mc_while_mc"];

    // takeCfg()'s host kill: the live entries with the tag that no kill took
    // or is taking, and the staged grid.
    const bool cons = c.kv || c.hk0;
    const bool taken_all = c.kv && c.kind != kHost;
    unsigned hm = 0;
    bool hs = false;
    if (rq.host && rq.grid != 0xff && !c.dead) {
      for (unsigned e = 0; e < kNG; ++e)
        if (tb.glive[e] && !taken[e] && !taken_all && !(cons && ((c.ph >> e) & 1u)) && tb.gtag[e] == rq.grid)
          hm |= 1u << e;
      hs = tb.sgv && tb.sgtag == rq.grid;
      if (!hm && !hs) ++cov["host_stale"];
      if (hs) ++cov["host_staged"];
      if (hm && killing) ++cov["host_in_kill"];
    }
    // A pending bit counts only while its entry is live (WA, Q-a of re:WI-48).
    unsigned gl = 0;
    for (unsigned e = 0; e < kNG; ++e) gl |= unsigned(tb.glive[e]) << e;
    const unsigned phl = g_ctl == "keepph" ? (c.ph & 0xffu) : (c.ph & gl);
    if (c.ph & 0xffu & ~gl) ++cov["host_pending_freed"];
    const unsigned grids = ((cons ? 0 : phl) | hm) & 0xffu;
    unsigned slots = 0;
    for (unsigned i = 0; i < kNS; ++i)
      if (tb.slive[i] && ((grids >> tb.sgrid[i]) & 1u)) slots |= 1u << i;

    // The mask kill_valid's edge writes: a fault's every live context, a
    // machine check's all ones, a host kill's contexts of the slots of the
    // grids it took (the pending bits in kv's cycle).
    uint32_t mk = 0;
    if (c.kv) {
      const unsigned ks = c.slm;
      for (unsigned w = 0; w < kNW; ++w)
        if (isMc(c.kind) || (tb.live[w] && (c.kind == kFault || ((ks >> tb.slot[w]) & 1u)))) mk |= 1u << w;
    }
    const uint32_t inm = c.kv ? mk : c.mask;

    // takeStatus()'s fault: dropped while dead, beside a machine check, or for
    // a context in the running kill's mask.
    bool fault = false;
    if (rq.fault) {
      if (c.dead) ++cov["fault_dead"];
      else if (mcr) ++cov["fault_beside_mc"];
      else if (killing && ((inm >> rq.warp) & 1u)) ++cov["fault_in_mask"];
      else fault = true;
      if (fault && killing) ++cov["fault_queued"];
    }

    // startPending(): a machine check preempts; a fault, then the host kills,
    // wait for no kill.
    const bool can = !c.dead && !killing;
    const bool fst = !mcr && can && (c.pf || fault);
    const bool hst = !mcr && can && !(c.pf || fault) && grids;
    n.kv = mcr || fst || (hst && slots);
    n.hk0 = hst && !slots;
    n.kind = mcr ? 4 + origin : fst ? kFault : kHost;
    n.fl = fault;
    n.pf = (c.pf || fault) && !fst && !mcr;
    if (mcr && killing) ++cov["mc_preempt"];
    if (n.kv) ++cov[mcr ? (origin == 1 ? "kill_mc_cru" : origin == 2 ? "kill_mc_wd" : "kill_mc_ue")
                     : fst ? "kill_fault" : "kill_host"];
    if (n.hk0) ++cov["host_no_broadcast"];
    if (hst && (grids & (grids - 1))) ++cov["host_multi_grid"];
    if (fst && grids) ++cov["fault_takes_host"];

    // The pending host kills: a start takes the grid bits (cons, a cycle on);
    // the staged one ends at its last beat or with a machine check.
    // The register moves only when enabled; then it drops the free entries'.
    const bool phen = rq.host || rq.cfgo || (cons && (c.ph & 0xffu)) || c.fpv ||
                      (((c.ph >> kNG) & 1u) && (rq.stend || (c.kv && isMc(c.kind))));
    unsigned phg = c.ph & 0xffu;
    if (phen && g_ctl != "keepph") phg &= ~c.fpv;
    if (cons && !(g_ctl == "merge" && c.kv && c.kind == kFault)) phg = 0;
    const bool st = (((c.ph >> kNG) & 1u) && !(rq.stend || (c.kv && isMc(c.kind)))) || hs;
    n.ph = (phg | hm) | (unsigned(st) << kNG);
    n.slm = slots;

    // kc's group (a kill valid, waiting or just ended) captures a free under a pending bit.
    if (c.kv || c.wait || c.kend) n.fpv = c.ph & 0xffu & ~gl;

    // The waiting kill.
    if (c.kv) {
      n.wait = true;
      n.kend = false;
      n.wkind = c.kind;
      n.epoch = (c.epoch + 1) & 3;
      n.acked = 0;
      n.count = 1;
      n.ge = c.limit <= 1;
      n.mask = mk;
    } else if (c.wait || c.kend) {
      n.count = c.count == 0xffff ? c.count : c.count + 1;
      n.ge = n.count >= c.limit;
      if (c.wait) {
        n.acked = ackn;
        n.wait = !allin;
        n.kend = allin;
        if (allin) ++cov[isMc(c.wkind) ? "kill_end_mc" : "kill_end"];
        if (allin && isMc(c.wkind)) n.dead = true;
      } else {
        n.kend = false;
      }
    }

    // CSRs: the request that landed in the cycle before is answered now.
    const unsigned off = csrOff(c.rq);
    const uint32_t d = uint32_t(c.rq >> 1);
    const bool wr = c.rq_v && (c.rq & 1u);
    auto w = [&](unsigned o) { return wr && off == o; };
    // The sticky status: the watchdog writes the acks out and origin 2; CRU's
    // or PCA's machine check its origin; a write of ones clears.
    const bool mco = c.kv && isMc(c.kind) && c.kind != kMcWd;
    if (fire) {
      n.sticky = (2u << 8) | (c.kv ? 0xffu : need(c.wkind) & ~c.acked);
      ++cov[c.kv ? "watchdog_at_kv" : "watchdog"];
    } else if (mco) {
      n.sticky = (c.kind & 3u) << 8;
    } else if (w(oKst)) {
      n.sticky = c.sticky & ~(d & 0x3ffu);
      if (c.sticky & d & 0x3ffu) ++cov["sticky_clear"];
    }
    if (w(oLim)) n.limit = d & 0xffffu;
    if (w(kOldLim) && (d & 0xffffu) != c.limit) ++cov["old_limit_write"];   // lands on BLK_ID: nothing
    if (w(oDsl)) n.dbg = d & 0x7fu;
    if (w(oBu)) n.bu = d & 3u;
    if (w(oCg)) n.cgo = (d >> cgoL) & 1u, n.cghq = (d >> cgqL) & 0x3fu, n.cghs = (d >> cgsL) & 0x3fu;
    // latchFault(): a cycle after the fault, by the registered status warp,
    // the warp's fields; a cycle on, its CTA's.
    const bool flat = c.fl && (!c.fv || g_ctl == "fidover");
    n.f2 = flat;
    if (c.f2) {
      n.fcta = tb.ctaid[c.fslot];
      n.ftag = tb.gtag[tb.sgrid[c.fslot]];
    }
    if (flat) {
      n.fv = true;
      n.fwarp = fw;
      n.fwic = tb.wic[fw];
      n.fslot = tb.slot[fw];
      ++cov["fid_latch"];
    } else if (w(oFid)) {
      n.fv = false;
      if (c.fv) ++cov["fid_clear"];
    }
    if (c.fl && c.fv) ++cov["fid_kept"];
    // The kill counters, at kill_valid (a host kill also at hk0).
    const bool inc[3] = {(c.kv || c.hk0) && c.kind == kHost, c.kv && c.kind == kFault, c.kv && isMc(c.kind)};
    for (unsigned i = 0; i < 3; ++i) {
      if (w(oKh + 4 * i)) {
        n.cnt[i] = inc[i] ? 1 : 0;
        ++cov["count_clear"];
      } else if (inc[i] && c.cnt[i] != ~0u) {
        ++n.cnt[i];
      }
    }
    // The responder.
    n.done = c.rq_v;
    n.cclr_v = false;
    n.err = c.rq_v && ((wr && !csrWritable(off)) || off > kEnd);
    if (n.err) {
      if (off > kEnd) ++cov["err_past_end"];
      else if (csrRo(off)) ++cov["err_ro_write"];
      else ++cov["err_reserved_write"];
    }
    if (c.rq_v) {
      uint32_t r = 0;
      if (off == oBlk) r = kBlkId, ++cov["blk_id_read"];
      else if (off == oCg) r = (c.cgo << cgoL) | (c.cghq << cgqL) | (c.cghs << cgsL);
      else if (off == oStat) r = uint32_t(tb.qsc) << idlL, cov["status_idle_read"] += tb.qsc;
      else if (off == oLim) r = c.limit;
      else if (off == oKst) r = c.sticky;
      else if (off == oFid) r = c.fv && !c.f2 ? (1u << 18) | (c.fwarp << 13) | (c.fwic << 8) | c.ftag : 0;
      else if (off == oFcta) r = c.fv && !c.f2 ? c.fcta : 0;
      else if (off == oDsl) r = c.dbg;
      else if (off == oBu) r = c.bu;
      else if (off >= oKh && off < oKh + 12 && !(off & 3)) r = c.cnt[(off - oKh) / 4];
      else r = c.ocs;
      if (off == oFid && c.fv && !c.f2) ++cov["fid_read"];
      n.rdata = r;
      n.cclr_i = ((off - oOc0) >> 2) & 0xfu;
      n.cclr_v = wr && off >= oOc0 && off < oOc0 + 4 * kNOC && !(off & 3);
      if (n.cclr_v) ++cov["outside_clear"];
      ++cov[wr ? "csr_write" : "csr_read"];
    }
    n.rq_v = rq.csr;
    if (rq.csr) {
      n.rq = rq.csrq;
      const unsigned o = csrOff(rq.csrq);
      n.ocs = o >= oOc0 && o < oOc0 + 4 * kNOC && !(o & 3) ? ocnt[(o - oOc0) / 4] : 0;
    }
    return n;
  }
};

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vrau_kill> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  Model m;
  Tables tb;
  std::array<bool, kNK> ack{};
  std::array<unsigned, kNK> aep{};
  std::array<int64_t, kNK> ack_at{}, drop_at{};
  int64_t kv_at = -100;   // the last kill_valid's cycle
  std::array<uint32_t, kNOC> ocnt{};
  std::array<bool, kNG> taken{};    // rau_intake's: a kill took the entry
  unsigned rr = 0;                  // rst_n's two stages: bit 0 the first, bit 1 the second (1: in reset)
  bool live = false;                // the model runs: a reset has passed
  Req pend;                         // the requests whose lead valids went out in the cycle before
  unsigned stw_q = 0;               // rau_ctx's registered status warp
  std::mt19937 rng{0x5a11};
  unsigned never_pct = 3, stale_pct = 30;

  explicit Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vrau_kill>(ctx.get());
    if (vcd_path) {
      vcd = std::make_unique<VerilatedVcdC>();
      dut->trace(vcd.get(), 99);
      vcd->open(vcd_path);
    }
    ack_at.fill(-1);
    drop_at.fill(-1);
  }
  ~Bench() {
    if (vcd) vcd->close();
    dut->final();
  }
  void eval() {
    dut->eval();
    if (vcd) vcd->dump(t);
    t += 5;
    ctx->timeInc(5);
  }
  void chk(const char *what, uint64_t got, uint64_t want) {
    ++checked;
    if (got != want && ++fails <= 20)
      std::fprintf(stderr, "rau_kill: cycle %llu: %s %llx, want %llx\n", (unsigned long long)cyc, what,
                   (unsigned long long)got, (unsigned long long)want);
  }

  void drive(const Req &land, const Req &lead, std::mt19937 &g) {
    dut->cfgv_ca00h = lead.host || lead.cfgo;
    dut->stv_ca00h = lead.fault || lead.sto;
    dut->mdv_ca00h = lead.ue || lead.mdo;
    dut->csrv_ca00h = lead.csr;
    dut->stend_ca00h = lead.stend;
    // A payload's fields mean something only in its cycle; otherwise noise.
    dut->kreq_ca01h = land.host ? 1 : land.cfgo ? 0 : g() & 1;
    dut->kgrid_ca01h = land.host ? land.grid : g() & 0xff;
    dut->ft_ca01h = land.fault ? 1 : land.sto ? 0 : g() & 1;
    dut->stw_ca01h = land.fault || land.sto ? land.warp : g() & 31;
    dut->ue_ca01h = land.ue ? 1 : land.mdo ? 0 : g() & 1;
    const uint64_t noise = (uint64_t(g()) << 32 | g()) & ((1ull << (kWW + 33)) - 1);
    dut->csrq_ca01h = land.csr ? land.csrq : noise;
    unsigned ka = 0;
    uint32_t ke = 0;
    for (unsigned i = 0; i < kNK; ++i) {
      ka |= unsigned(ack[i]) << i;
      ke |= aep[i] << (2 * i);
    }
    dut->kack_ca01h = ka;
    dut->kaep_ca01h = ke;
    uint32_t lv = 0;
    for (unsigned w = 0; w < kNW; ++w) {
      lv |= uint32_t(tb.live[w]) << w;
      put(dut->cslot_ca01h, w * 3, 3, tb.slot[w]);
      put(dut->cwic_ca01h, w * 5, 5, tb.wic[w]);
    }
    dut->clive_ca01h = lv;
    dut->fw_ca01h = stw_q;
    unsigned sl = 0, gl = 0, gk = 0;
    for (unsigned i = 0; i < kNS; ++i) {
      sl |= unsigned(tb.slive[i]) << i;
      put(dut->sgrid_ca01h, i * 3, 3, tb.sgrid[i]);
      put(dut->sctaid_ca01h, i * 32, 32, tb.ctaid[i]);
    }
    uint64_t gt = 0;
    for (unsigned e = 0; e < kNG; ++e) {
      gl |= unsigned(tb.glive[e]) << e;
      gk |= unsigned(taken[e]) << e;
      gt |= uint64_t(tb.gtag[e]) << (8 * e);
    }
    dut->slive_ca01h = sl;
    dut->glive_ca01h = gl;
    dut->gkset_ca01h = gk;
    dut->gtag_ca01h = gt;
    dut->sgv_ca01h = tb.sgv;
    dut->sgtag_ca01h = tb.sgtag;
    dut->qsc_ca02h = tb.qsc;
    for (unsigned i = 0; i < kNOC; ++i) put(dut->ocnt_ca01h, i * 32, 32, ocnt[i]);
  }

  void check() {
    const State &s = m.s;
    chk("kill_valid", dut->kv_ca02h, s.kv);
    chk("kill_warp_mask", dut->kmask_ca02h, s.mask);
    chk("mask, admit's copy", dut->kmask_a_ca02h, s.mask);
    chk("mask, ctx's copy", dut->kmask_c_ca02h, s.mask);
    chk("kill_epoch", dut->kep_ca02h, s.epoch);
    chk("hk0", dut->hk0_ca02h, s.hk0);
    if (s.kv || s.hk0) chk("kind", dut->kkind_ca02h, s.kind);
    chk("pending host kills", dut->kph_ca02h, s.ph);
    chk("wait", dut->kwait_ca02h, s.wait);
    if (s.wait) chk("waiting kind", dut->krk_ca02h, isMc(s.wkind) ? 2 : s.wkind);
    chk("end", dut->kend_ca02h, s.kend);
    chk("dead", dut->dead_ca02h, s.dead);
    chk("fault pends", dut->kpf_ca02h, s.pf);
    chk("kill may start", dut->kmay_ca02h, s.pf || (s.ph & ((1u << kNG) - 1)) != 0);
    chk("bring-up", dut->bu_ca02h, s.bu);
    chk("cg_override", dut->cgo_ca02h, s.cgo);
    chk("hyst_quiesce", dut->cghq_ca02h, s.cghq);
    chk("hyst_stall", dut->cghs_ca02h, s.cghs);
    chk("csr done", get(dut->csr_rsp_ca02h, 0, 1), s.done);
    if (s.done) chk("csr data", get(dut->csr_rsp_ca02h, 1, 32), s.rdata);
    chk("csr err", get(dut->csr_rsp_ca02h, 33, 1), s.err);
    chk("counter clear", dut->cclr_v_ca02h, s.cclr_v);
    if (s.cclr_v) chk("counter clear index", dut->cclr_i_ca02h, s.cclr_i);
  }

  // One cycle. lead: the requests whose valids go out now (they land next
  // cycle). rst: rst_n low now.
  void step(const Req &lead, bool rst, std::mt19937 &g) {
    const Req land = pend;
    dut->rst_n = !rst;
    drive(land, lead, g);
    dut->rau_core_clk = 0;
    eval();
    const bool reset_edge = (rr >> 1) & 1u;
    if (std::getenv("KILL_TB_TRACE") && cyc < 40)
      std::fprintf(stderr, "cyc %llu kv %d wait %d ep %d acks %02x eps %04x model ep %u acked %02x\n",
                   (unsigned long long)cyc, dut->kv_ca02h, dut->kwait_ca02h, dut->kep_ca02h,
                   unsigned(dut->kack_ca01h), unsigned(dut->kaep_ca01h), m.s.epoch, m.s.acked);
    if (live && !reset_edge) {
      check();
      chk("csr_credit", dut->csr_cr_ca01h, land.csr);
    }
    if (reset_edge) {
      // This edge resets: the reset values from the next cycle, and what the
      // captures take now is lost.
      m.s = State{};
      taken.fill(false);
      resetReceivers();
      live = true;
      pend = Req{};
    } else if (live) {
      const State &c = m.s;
      const State n = m.next(land, tb, taken, ack, aep, ocnt, stw_q);
      // rau_intake's taken bits: a kill takes its grids a cycle after it
      // registers (a fault's or machine check's every live entry).
      if (c.kv || c.hk0)
        for (unsigned e = 0; e < kNG; ++e)
          if ((c.kv && c.kind != kHost) ? tb.glive[e] : ((c.ph >> e) & 1u)) taken[e] = true;
      m.s = n;
      pend = lead;
    } else {
      pend = Req{};
    }
    if (land.fault || land.sto) stw_q = land.warp;
    rr = ((rr << 1) | unsigned(rst)) & 3u;
    dut->rau_core_clk = 1;
    eval();
    ++cyc;
    receivers();
  }

  // The eight receivers: an ack level with the epoch it saw. At kill_valid
  // each drops its level, some a few cycles late (the old epoch, stale), and
  // raises it a random time on with the new epoch; a few never.
  // One kill in eight is fast: every receiver drops its level at once and
  // acks in the next cycle, the earliest the RTL can take, so the kill ends
  // at kv + 3, the least WA's kend_min_gap allows (rev 144, re:WI-65 (9)).
  void receivers() {
    const int64_t now = int64_t(cyc);
    const bool kv = dut->kv_ca02h;
    const bool fast = kv && live && rng() % 8 == 0;
    if (kv && live) kv_at = now;
    if (live && dut->kend_ca02h && now - kv_at == 3) ++m.cov["kend_kv3"];
    for (unsigned i = 0; i < kNK; ++i) {
      if (kv && live && fast) {
        drop_at[i] = now;
        ack_at[i] = now + 1;
      } else if (kv && live) {
        const unsigned r = rng() % 100;
        drop_at[i] = (rng() % 100) < stale_pct ? now + 1 + rng() % 5 : now;
        ack_at[i] = r < never_pct ? -1 : now + 2 + rng() % (r < 15 ? 120 : 24);
        if (ack_at[i] >= 0 && ack_at[i] <= drop_at[i]) ack_at[i] = drop_at[i] + 1;
      }
      if (drop_at[i] >= 0 && now >= drop_at[i]) ack[i] = false, drop_at[i] = -1;
      if (ack_at[i] >= 0 && now >= ack_at[i] && drop_at[i] < 0) {
        ack[i] = true;
        aep[i] = dut->kep_ca02h;
        ack_at[i] = -1;
      }
    }
  }
  void resetReceivers() {
    ack.fill(false);
    ack_at.fill(-1);
    drop_at.fill(-1);
  }
};

struct Gen {
  std::mt19937 rng;
  explicit Gen(unsigned seed) : rng(seed) {}
  bool coin(double p) { return std::uniform_real_distribution<double>(0, 1)(rng) < p; }
  unsigned pick(unsigned n) { return rng() % n; }

  bool tagUsed(const Tables &tb, unsigned tag) {
    if (tb.sgv && tb.sgtag == tag) return true;
    for (unsigned i = 0; i < kNG; ++i)
      if (tb.glive[i] && tb.gtag[i] == tag) return true;
    return false;
  }
  unsigned freshTag(const Tables &tb) {
    unsigned tag;
    do tag = pick(255);
    while (tagUsed(tb, tag));
    return tag;
  }
  // Move the tables a little, live tags kept unique; a freed grid entry's
  // taken bit falls with it.
  void tables(Tables &tb, std::array<bool, kNG> &taken, double p) {
    if (coin(p * 0.4)) {
      const unsigned w = pick(kNW);
      tb.live[w] = !tb.live[w];
      tb.slot[w] = pick(kNS);
      tb.wic[w] = pick(32);
    }
    if (coin(p * 0.1)) {
      const unsigned i = pick(kNS);
      tb.slive[i] = !tb.slive[i];
      tb.sgrid[i] = pick(kNG);
      tb.ctaid[i] = rng();
    }
    if (coin(p * 0.04)) {
      const unsigned e = pick(kNG);
      if (tb.glive[e]) tb.glive[e] = false;
      else tb.gtag[e] = freshTag(tb), tb.glive[e] = true;
      taken[e] = false;
    }
    if (coin(p * 0.02)) {
      if (tb.sgv) tb.sgv = false;
      else tb.sgtag = freshTag(tb), tb.sgv = true;
    }
  }
  // A tag a host kill names: mostly a live entry's or the staged grid's.
  unsigned killTag(const Tables &tb, double mc_p) {
    const unsigned r = pick(100);
    if (coin(mc_p * 10)) return 0xff;   // CRU's machine check
    if (r < 10 && tb.sgv) return tb.sgtag;
    if (r < 18) return pick(255);
    for (unsigned k = 0; k < 8; ++k) {
      const unsigned e = pick(kNG);
      if (tb.glive[e]) return tb.gtag[e];
    }
    return pick(255);
  }
  uint64_t csr(bool small_limit) {
    // The map's words (the header, RAU's own, both ends of the counters),
    // the old map's offsets (0x00 KILL_LIMIT, 0x0c, 0x28, 0x2c), reserved
    // 0x38 and three past the end (0x8c, 0xf0, and 0xfc, the last word).
    const unsigned offs[] = {oBlk, oCg, oStat, oLim, oKst, oFid, oFcta, oDsl, oBu, oBu + 4, oOc0,
                             oOc0 + 4, oOc0 + 0x1c, oOc0 + 0x3c, oKh, oKh + 4, oKh + 8, oFid, oFid,
                             oKst, oLim, oLim, kOldLim, 0x0c, 0x28, 0x2c, 0xfc, 0xf0,
                             oStat, 0x38, 0x8c};
    const unsigned off = offs[pick(sizeof offs / sizeof offs[0])];
    const bool we = coin(0.35);
    uint32_t d = rng();
    if (off == oLim || off == kOldLim) d = small_limit ? (coin(0.5) ? pick(40) : pick(4)) : 150 + pick(400);
    if (off == oKst && coin(0.7)) d = 0x3ff;
    return csrReq(off, d, we);
  }
  // One cycle's requests. load: 0 nothing, 1 busy.
  Req cycle(const Tables &tb, double load, double mc_p, double csr_p, bool small_limit) {
    Req r;
    if (coin(0.06 * load)) r.host = true, r.grid = killTag(tb, mc_p);
    if (coin(0.04 * load)) r.fault = true, r.warp = pick(kNW);
    if (coin(mc_p * load)) r.ue = true;
    if (coin(csr_p * load)) r.csr = true, r.csrq = csr(small_limit);
    // The channels' other traffic: grid staging and launches on cfg, the
    // warps' status, the restores' done.
    if (!r.host && coin(0.5 * load)) r.cfgo = true;
    if (!r.fault && coin(0.6 * load)) r.sto = true, r.warp = pick(kNW);
    if (!r.ue && coin(0.05 * load)) r.mdo = true;
    if (tb.sgv && coin(0.02 * load)) r.stend = true;
    return r;
  }
};

void initTables(Bench &b, Gen &g) {
  b.tb = Tables{};
  for (unsigned e = 0; e < kNG; ++e)
    if (g.coin(0.6)) b.tb.gtag[e] = g.freshTag(b.tb), b.tb.glive[e] = true;
  for (unsigned i = 0; i < kNS; ++i) {
    b.tb.slive[i] = g.coin(0.6);
    b.tb.sgrid[i] = g.pick(kNG);
    b.tb.ctaid[i] = g.rng();
  }
  for (unsigned w = 0; w < kNW; ++w) {
    b.tb.live[w] = g.coin(0.6);
    b.tb.slot[w] = g.pick(kNS);
    b.tb.wic[w] = g.pick(32);
  }
  for (auto &c : b.ocnt) c = g.rng();
}

int run(const std::string &scenario, const char *vcd) {
  Bench b(vcd);
  Gen g(0xc0ffee);
  const bool cg = !scenario.empty();
  const unsigned segs = cg ? 1 : 80;
  for (unsigned seg = 0; seg < segs; ++seg) {
    initTables(b, g);
    for (unsigned i = 0; i < 4; ++i) b.step(Req{}, true, g.rng);
    // A segment: a load, a machine-check rate; one in five with acks that
    // never come and kill_limit small (the watchdog).
    const bool wd = !cg && seg % 5 == 0;
    const double load = cg ? (scenario == "idle" ? 0.0 : scenario == "medium" ? 0.3 : 1.0)
                           : (seg % 4 == 1 ? 0.3 : 1.0);
    const double mc_p = cg ? 0.0 : (seg % 7 == 3 ? 0.002 : 0.00005);
    const double csr_p = cg ? 0.02 : 0.15;
    b.never_pct = wd ? 15 : 0;
    const unsigned n = cg ? (scenario == "idle" ? 3000 : 6000) : 4000;
    for (unsigned i = 0; i < n; ++i) {
      g.tables(b.tb, b.taken, cg ? load : 1.0);
      if (g.coin(0.01)) b.ocnt[g.pick(kNOC)] = g.rng();
      if (g.coin(0.05)) b.tb.qsc = !b.tb.qsc;
      Req r = g.cycle(b.tb, load, mc_p, csr_p, wd);
      if (wd && i == 3) r = Req{}, r.csr = true, r.csrq = csrReq(oLim, seg % 10 == 0 ? 0 : g.pick(30), true);
      b.step(r, false, g.rng);
    }
  }
  static const char *const need[] = {
      "kill_host", "kill_fault", "kill_mc_cru", "kill_mc_wd", "kill_mc_ue", "host_no_broadcast",
      "host_multi_grid", "host_staged", "host_stale", "host_in_kill", "host_pending_freed", "fault_queued", "fault_in_mask",
      "fault_dead", "fault_takes_host", "ack_stale", "watchdog", "watchdog_at_kv", "mc_preempt",
      "kill_end", "kill_end_mc", "fid_latch", "fid_kept", "fid_clear", "fid_read", "sticky_clear",
      "count_clear", "outside_clear", "csr_read", "csr_write", "kend_kv3", "old_limit_write", "blk_id_read",
      "err_ro_write", "err_reserved_write", "err_past_end", "status_idle_read"};
  unsigned miss = 0;
  if (!cg)
    for (const char *k : need)
      if (!b.m.cov.count(k)) {
        std::fprintf(stderr, "rau_kill: coverage %s not hit\n", k);
        ++miss;
      }
  const bool ok = b.fails == 0 && miss == 0 && b.checked > 0;
  std::printf("rau_kill%s%s: %s, %llu cycles, %u checks, %u mismatches, %u coverage points missed: %s\n",
              g_ctl.empty() ? "" : ", control ", g_ctl.c_str(), cg ? scenario.c_str() : "random",
              (unsigned long long)b.cyc, b.checked, b.fails, miss, ok ? "PASS" : "FAIL");
  if (!cg) {
    std::printf("rau_kill coverage:");
    for (const char *k : need) std::printf(" %s=%u", k, b.m.cov.count(k) ? b.m.cov[k] : 0);
    std::printf("\n");
  }
  return ok ? 0 : 1;
}

}  // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  g_argv = argv;
  std::string scenario;
  const char *vcd = nullptr;
  for (int i = 1; i + 1 < argc; ++i)
    if (!std::strcmp(argv[i], "--control")) g_ctl = argv[i + 1];
  for (int i = 1; i + 2 < argc; ++i)
    if (!std::strcmp(argv[i], "--cg")) {
      scenario = argv[i + 1];
      vcd = argv[i + 2];
      if (scenario != "idle" && scenario != "medium" && scenario != "high") {
        std::fprintf(stderr, "rau_kill: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd);
}
