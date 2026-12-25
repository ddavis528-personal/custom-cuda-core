//===-- main.cpp - ccv-skel: the Stage 3 skeleton ----------------------===//
//
// Runs the whole machine -- 45 block instances, 110 channel instances, 347
// credited slots -- with the SystemVerilog interface checker Verilated in at
// every slot. The bank is clocked with each cycle's channel signals, so the
// skeleton is judged by the same checker the RTL will be, and the
// load-bearing EV_CH_XFER stream comes from that same code.
//
//   ccv-skel [--cycles N] [--seed S] [--trace FILE] [--force-atomic]
//            [--break MODE] [--port-dump INST=FILE]
//
// --port-dump writes one block instance's ports, a sample a cycle, as a
// VCD named as the SV top names them (RA-34: the stimulus for that block's
// clock-gating replays; sim/skel/portdump.h). INST as the top names it,
// u_ optional: rcu, lane_03.
//
// --break exists to prove the bank is wired, slot by slot, to what it claims
// to check. A clean run from a bank that is not connected looks exactly like
// a clean run from one that is; a violation on EVERY slot, each reported by
// its own checker instance, does not.
//   phantom-all   every receiver returns a credit for nothing   (credit bit)
//   stall-all     every receiver stalls, every sender sends     (stall, valid)
//   atomic-all    every multi-slot channel checked as atomic, then its
//                 lockstep broken, credits and valids separately
//   lockstep-all  on every lockstep channel, ONE instance's slot 0 valid,
//                 then its credit, without its siblings
//   fixed-all     on every fixed-latency slot, a valid whose credit comes
//                 back ONE cycle later than landing allows (A-47)
//
// A fixed-latency slot (schema fixed_latency) owes a credit the cycle its
// message lands, so the controls above answer their forced valids there
// with exactly that prompt credit: each still fires only what it targets.
//   misbind       lane 7 of a lockstep channel carries slot k+1's
//                 instruction in slot k (on a one-slot channel, its
//                 stream's next one): matching valids, different ids
//   misorder      ordered channels: a head taken that is not the oldest of
//                 its stream or key
//   wrong-class   every message stamped with an id class its channel may
//                 not carry
//   misgroup      every binding key names the wrong group (fet->dec's
//                 tier1_id); only the binding checker may fire
//
// --force-atomic runs every multi-slot channel as atomic (stubs AND checks)
// with ordinary traffic, which must be clean -- the partner to atomic-all.
//
// --kernel ORACLE replaces the exercisers with S1's functional stubs and runs
// the kernel ccv-sim recorded in ORACLE (build/oracle/<kernel>/oracle.jsonl,
// from tools/gen-oracle.sh)
// to completion, then compares the final register file and memory with
// ccv-sim's. Its negative controls, each of which must fail the run:
//   corrupt-fetch  one instruction byte flipped between FET and DEC
//   corrupt-load   one lane's load data flipped between MIU and RCU
//   drop-store     a committed store discarded by MIU
//   corrupt-req-id the first EXB->MLC response answers the wrong req_id
//   itlb-double    FET has two ITLB misses outstanding
//   corrupt-disp   one load's displacement is off by 4 on its way OOE->MIU
//   drop-negate    guard negates dropped at issue: @!P0 resolves backwards
//   corrupt-ckpt   as drop-negate, and OOE's redirect names the wrong
//                  checkpoint, which FET must refuse (A-42)
//   stale-free     as drop-negate, and OOE also frees the checkpoint its
//                  redirect restores, which FET must refuse (A-58, V-46)
//   attr-store-as-load  DEC's sched_attr calls a store a load (A-66)
//   attr-coll-as-rcu    DEC gives a cross-lane op lat_class 0, not 5 (AR rev 259)
//   dirty-zero     the zero registers read as garbage (merge kernel; A-64)
//   wrong-merge    RCU sends the second source as merge_data, not the old
//                  destination (merge kernel; A-33, A-44)
//   skip-copy      OOE issues a masked load without its copy-only op (mload
//                  kernel; A-38)
//   late-copy      RCU holds the copy-only op CCV_LAT_LANE cycles before the
//                  lanes, so it lands past its contract (mload; A-38)
//   copy-from-new  the copy-only op reads the load's new destination, not its
//                  old one (mload; A-33)
//   free-new       OOE's retire frees the write's new register, not the old
//                  one, so live values are reallocated (loop kernel)
//   one-line       MIU puts a warp's access in its first lane's line (unal)
//   corrupt-group-mask  FET drops lane 31 from one instruction's group mask,
//                  which OOE sends as its issue mask (A-69)
//   stale-epoch    FET tags the first instruction after a redirect with the
//                  epoch before it, so OOE drops it as wrong-path (A-70)
//   drop-pred-data RCU sends no pred_data: sel's selector reads as 0
//   corrupt-echo   MIU echoes the wrong phys_dst for one load
//   movi-in-lane   RCU sends movi/movi48 to the lanes, which must refuse them
//   srd-selector   DEC sees srd selector 8 (its own plus 8), which is unallocated
//   corrupt-ctaid  RAU sends OOE the wrong CTA index
//   cta-per-warp   RAU gives each warp a CTA slot of its own, one CTA or not
//   cta-shared     RAU gives every warp CTA slot 0, whichever CTA it is
//   no-wait-mark   FET leaves a converged barrier wait unmarked (all_waiting)
//   bar-own-warp   SYU completes a barrier on its own warp's lanes alone
//   bar-no-exit    SYU ignores exit reports, so an exited lane is waited for
//   bar-full-last  SYU takes the CTA's last warp as 32 lanes
//   syu-wait-ignores-guard  SYU waits a bar.wait's guard-false lanes too (OI-402)
//   syu-wait-never-wakes    SYU never answers a nanowait or mwait, so its lanes stay parked
//   syu-bar-uncounted       SYU's barrier completions go uncounted (barriers_end)
//   syu-kphase-serial       SYU's model breaks its kernel-phase serial (SI-30, P13; the model's own)
//   addr-wrap      MIU takes a .global address modulo 2^48, so F-ADDR never fires
//   late-lead      the lane mask goes out with the operands, a cycle late
//   cor-late       each credit-on-receipt slot's first message reaches its
//                  block a cycle after it is presented (AR's rev 322 (b))
//   cor-drop       ...and never: the block drops it
//   lead-copy-corrupt   OOE's issue lead_phys_dst differs from its payload
//                  (RA-43): RCU refuses the copy by name
//   copy-drift     a fanout copy (schema fanout_copies) differs from its field
//   lead-guard-corrupt  OOE's moved guard lead (lead_guard_pred) names the
//                  wrong predicate (RA 109 (a)): RCU reads the wrong guard
//   lead-src-corrupt    R's moved source lead names the wrong first row
//                  (RA 109 (b)): R reads the wrong register
//   ignore-mask    RCU's predicate merge drops the active mask (A-43)
//   conflate-pred  DEC names the guard as the predicate destination (pguard)
//   sfu-valid-stray  lane 3 drives sfu_valid with no SFU op in flight, which
//                  RCU must refuse (RA-16 (b), RA's rev 115)
//   nop-real-op    DEC gives the C_ADD whose sum is stored serial 5, C_RECONV's
//                  no-op, so OOE completes it at rename (RA-16 (f), OA's rev 393)
//   pmov-negate    RCU inverts register pmov's ps0 negate (OA's rev 396); with
//                  CCV_DEC_POR_COPY_AS_PMOV=1, predlane's copy writes ~P0
//   pmov-ps1       DEC sends register pmov's ps1 with ps0's negate flipped;
//                  RCU must refuse it (RA 119)
//   lead-src2-copy OOE's issue lead_phys_src2 on S0 differs from its payload's
//                  phys_src2 by one bit (a copy on S0-S3 since RA's rev 132,
//                  OA's rev 403 on RI-31): RCU refuses the copy by name
//   lead-sec-superset  OOE's lead_sec_mask sets a section beyond the footprint
//                  (R's, footprint 0), legal while it was a superset: RCU
//                  refuses it, exact since OA's rev 403
//   lead-sec-cont  OOE's continuations carry a nonzero lead_sec_mask: RCU
//                  refuses it (a continuation's is zero, OA's rev 403)
//===----------------------------------------------------------------------===//
#include "Vccv_common_chk_bank.h"
#include "verilated.h"

#include "ccv/event.h"
#include "ccv_params.h"
#include "exerciser.h"
#include "kernel.h"
#include "machine.h"
#include "portdump.h"

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <tuple>
#include <vector>

using namespace ccv::skel;

namespace {

PortDump g_dump;   ///< --port-dump: one block's ports, if asked for

template <typename W> void setBit(W &w, uint64_t i, bool v) {
  const uint32_t m = 1u << (i % 32);
  w[i / 32] = v ? (w[i / 32] | m) : (w[i / 32] & ~m);
}
/// n bits of src from bit off, into the bank's wide signal at bit pos, a
/// destination word at a time (the bank is 32-bit words; a bit at a time
/// was half the skeleton's run time, AR-24).
template <typename W> void setRange(W &w, uint64_t pos, const Bits &src, uint32_t off, uint32_t n) {
  while (n) {
    const unsigned sh = unsigned(pos % 32), k = std::min<uint32_t>(32 - sh, n);
    const uint32_t m = k == 32 ? ~0u : ((1u << k) - 1) << sh;
    const uint32_t v = uint32_t(src.get(off, k)) << sh;
    w[pos / 32] = (w[pos / 32] & ~m) | (v & m);
    pos += k; off += k; n -= k;
  }
}

/// Present this cycle's signals to the checker bank, where the bank watches
/// each link: as it leaves the source's wrapper, src_stages repeater stages
/// from the sender -- the same point the SV top's bank sees.
void drive(Vccv_common_chk_bank &bank, Machine &m) {
  auto &slots = m.slots();
  for (const ChanInst &ci : kChanInsts) {
    const ChanDesc &cd = kChans[ci.chan];
    for (unsigned s = 0; s != cd.rate; ++s) {
      const unsigned k = ci.slot_base + s;
      const SlotSignals o = slots[k].at(ci.bnd_src + ci.src_stages);
      setBit(bank.valid, k, o.valid);
      setBit(bank.credit, k, o.credit);
      setBit(bank.stall, k, o.stall);
      // Trace sideband: 64 bits per slot, present because the skeleton is
      // always built with CCV_TRACE.
      bank.tid[k * 2] = uint32_t(o.tid);
      bank.tid[k * 2 + 1] = uint32_t(o.tid >> 32);
      setRange(bank.payload, ci.payload_base + uint64_t(s) * cd.bits, o.payload, 0, cd.bits);
    }
  }
  // Level holds (schema level_hold; AR 497, MI-141, TI-718): each fabric as
  // its channel's source reads it this cycle, fab_cur (gen-skel kHoldFab).
  static_assert(kNumHolds <= 8, "hold_lvl is one Verilated byte");
  uint32_t hl = 0;
  for (unsigned i = 0; i != kNumHolds; ++i)
    hl |= uint32_t(m.fabCur()[kHoldFab[i]] & 1) << i;
  bank.hold_lvl = hl;
  // No stub sleeps and none wakes (Q-33): the wake checkers see a receiver
  // that is never gated, so they hold and stay quiet.
  for (unsigned k = 0; k != kNumChanInsts; ++k) {
    setBit(bank.wake, k, false);
    setBit(bank.rx_gated, k, false);
  }
}

/// S1: a kernel through the machine, to completion.
int runKernel(const std::string &path, const std::string &brk, uint64_t cap,
              const std::string &trace, VerilatedContext &ctx,
              Vccv_common_chk_bank &bank) {
  Kernel k;
  if (std::string e = k.loadOracles(path); !e.empty()) {
    std::fprintf(stderr, "%s\n", e.c_str());
    return 1;
  }
  k.brk = brk;
  k.name = kernelName(path);
  Machine m(ccv::kCreditDepth, [&](int inst) { return makeKernelBlock(inst, k); });
  if (g_dump.active()) m.dump = &g_dump;
  bank.pair_enable = 1;
  // The declared credit exemptions, as the run takes them (Kernel::
  // credit_exempt; AR 436, TI-619).
  bank.exempt_en = k.credit_exempt;
  if (brk == "late-lead")
    for (Slot &s : m.slots()) s.late_lead = true;
  if (brk == "uop-late-lead") uopLateLead(m);
  if (brk == "cor-late" || brk == "cor-drop")
    for (unsigned s = 0; s != kNumSlots; ++s)
      if (m.slots()[s].cor) m.rx(s).holdNext(brk == "cor-drop");

  // Finished: the rule is KernelEnd's, shared with the SV-hosted run.
  KernelEnd end;
  for (uint64_t c = 0; c != cap; ++c) {
    bank.rst_n = c >= KernelEnd::kReset;
    drive(bank, m);
    bank.clk = 0; bank.eval(); ctx.timeInc(5);
    bank.clk = 1; bank.eval(); ctx.timeInc(5);
    // --break nostall-stall (WA-40): every no_stall slot's receiver stalls
    // for one cycle at cycle 2000, and the kernel check must count exactly
    // one stall on each.
    if (brk == "nostall-stall" && c == 2000)
      m.step(false, [&] {
        for (unsigned s = 0; s != kNumSlots; ++s)
          if (kChanNoStall[m.chanInstOf(s).chan]) m.rx(s).stall(true);
      });
    // --break level-credit (TI-962 (b)): every level slot's receiver
    // returns one credit at cycle 2000, which its sender must count and the
    // bank's level_no_credit refuse.
    else if (brk == "level-credit" && c == 2000)
      m.step(false, [&] {
        for (unsigned s = 0; s != kNumSlots; ++s)
          if (kChanLevel[m.chanInstOf(s).chan]) m.rx(s).forceCredit();
      });
    else
      m.step(c < KernelEnd::kRelease);
    if (end.after(c, k, m)) break;
  }
  g_dump.close();
  // MI-8: a run whose CRU took the machine check ends with a dead core, its
  // withheld store's queue entry and credit out by rule (AR 387, AR 389), so
  // the checkers' quiesced_at_end is not asked of it (+ccv_eot_mce). Control
  // mce-no-exempt asks it anyway: such a run must fail it.
  if (k.mce_taken && brk != "mce-no-exempt") {
    static const char *mce_arg[] = {"+ccv_eot_mce"};
    ctx.commandArgsAdd(1, mce_arg);
  }
  bank.final();
  ccv::traceWriter().close();
  printKernelReport(k, m, end, ctx.errorCount());
  if (!trace.empty() && brk == "none") return xferCheck(trace);
  return 0;
}

/// A payload for a forced valid on `slot` that no payload check objects to:
/// zero, except a binding key naming the slot's own group. The wiring
/// controls force valids with no message behind them, and each is meant to
/// trip exactly one property.
Bits wellFormed(Machine &m, unsigned slot) {
  const ChanInst &ci = m.chanInstOf(slot);
  const ChanDesc &cd = kChans[ci.chan];
  Bits b(cd.bits);
  if (cd.bind_key >= 0) {
    const FieldDesc &f = cd.fields[cd.bind_key];
    b.set(f.lsb, f.width, (slot - ci.slot_base) / cd.bind_group);
  }
  return b;
}

} // namespace

int main(int argc, char **argv) {
  uint64_t cycles = 2000, seed = 1;
  std::string trace, brk = "none", dump_wiring, kernel, port_dump;
  bool cycles_given = false;
  bool force_atomic = false;
  for (int i = 1; i < argc; ++i) {
    auto arg = [&](const char *f) { return !std::strcmp(argv[i], f) && i + 1 < argc; };
    if (arg("--cycles"))     { cycles = std::strtoull(argv[++i], nullptr, 0); cycles_given = true; }
    else if (arg("--kernel")) kernel = argv[++i];
    else if (arg("--seed"))  seed = std::strtoull(argv[++i], nullptr, 0);
    else if (arg("--trace")) trace = argv[++i];
    else if (arg("--break")) brk = argv[++i];
    else if (arg("--dump-wiring")) dump_wiring = argv[++i];
    else if (arg("--port-dump")) port_dump = argv[++i];
    else if (!std::strcmp(argv[i], "--force-atomic")) force_atomic = true;
  }
  // Only a traced run checks launches against the bank's XFER events (OI-92).
  setLogLaunches(!trace.empty() && brk == "none");
  // Wiring controls silence organic traffic so nothing else can fire; the
  // semantic ones (misorder, wrong-class) need traffic to be wrong about.
  const bool breaking = brk == "phantom-all" || brk == "stall-all" ||
                        brk == "atomic-all" || brk == "lockstep-all" ||
                        brk == "fixed-all";
  const bool kbreak = brk == "corrupt-fetch" || brk == "corrupt-load" ||
                      brk == "nostall-stall" || brk == "level-credit" ||
                      brk == "drop-store" || brk == "corrupt-req-id" ||
                      brk == "itlb-double" || brk == "corrupt-disp" ||
                      brk == "drop-negate" || brk == "drop-pred-data" ||
                      brk == "corrupt-ckpt" || brk == "stale-free" ||
                      brk == "attr-store-as-load" || brk == "attr-coll-as-rcu" || brk == "dirty-zero" ||
                      brk == "wrong-merge" || brk == "skip-copy" ||
                      brk == "late-copy" || brk == "copy-from-new" ||
                      brk == "free-new" || brk == "one-line" ||
                      brk == "corrupt-group-mask" || brk == "fair-off" ||
                      brk == "fair-late" || brk == "split-swap" ||
                      brk == "fet-merge-word" || brk == "fet-group-blind" || brk == "xlane-ordered-corrupt" ||
                      brk == "no-st-wait" || brk == "stld-blocks-all" || brk == "early-mark" || brk == "beats-dead" ||
                      brk == "no-ro" || brk == "atom-one-slot" || brk == "atom-lane-old" ||
                      brk == "atom-one-pass" || brk == "atom-no-more" || brk == "atom-descending" ||
                      brk == "cas-pd-first" || brk == "cas-pd-inverted" || brk == "cas-swap-always" ||
                      brk == "no-window-fill" || brk == "window-from-base" ||
                      brk == "scalar-base" || brk == "zero-cta-slot" || brk == "lanectx-literal" || brk == "call-link-literal" || brk == "shfl-wrap" || brk == "coll-issue-only" || brk == "r-write-coll-late" || brk == "unballot-lowest" || brk == "lanectx-as-ctatid" || brk == "drop-pred-copy" || brk == "pdata-guard" || brk == "ldpred-whole-word" || brk == "stpred-whole-word" ||
                      brk == "xfer-low-lane" || brk == "resume-mid" || brk == "whole-cta-mask" ||
                      brk == "no-kill" || brk == "withheld-ack" || brk == "stale-ack" ||
                      brk == "stale-epoch" ||
                      brk == "corrupt-echo" || brk == "movi-in-lane" ||
                      brk == "srd-selector" || brk == "enc-word" || brk == "wp-decode-swap" || brk == "wp-past-fault" || brk == "wp-unpadded" || brk == "dec-no-range" ||
                      // DEC model controls (EI-10 (2)): its decoder and its credit borrow.
                      brk == "dec-no-sext" || brk == "dec-swap-src" || brk == "weak-borrow" || brk == "wrong-path-retire" || brk == "no-wrong-path" || brk == "corrupt-ctaid" ||
                      brk == "cta-per-warp" || brk == "cta-shared" || brk == "no-wait-mark" || brk == "bar-own-warp" || brk == "bar-no-exit" ||
                      brk == "syu-wait-ignores-guard" || brk == "syu-wait-never-wakes" || brk == "timed-wait-no-park" || brk == "mig-bad-bounds" || brk == "refill-no-exec" || brk == "park-idle-unmarked" || brk == "park-idle-hold" || brk == "syu-wait-unarrived-parks" || brk == "syu-bar-uncounted" || brk == "syu-kphase-serial" ||
                      brk == "bar-full-last" || brk == "addr-wrap" ||
                      brk == "conflate-pred" || brk == "late-lead" || brk == "uop-late-lead" || brk == "cor-late" || brk == "cor-drop" || brk == "swap-prat0" || brk == "early-hit" || brk == "late-hit-data" || brk == "ce-close-first" || brk == "ue-no-track" || brk == "ue-dirty-recover" || brk == "mce-ignore" || brk == "mce-no-record" || brk == "mce-no-kill" || brk == "cru-twake-never" || brk == "twake-no-restore" || brk == "host-kill-no-prefix" || brk == "admit-per-warp" || brk == "mce-cause-0" || brk == "irq-early" || brk == "kill-drop-atomic" || brk == "kill-keeps-memops" || brk == "fet-reset-on-kill" || brk == "fet-kill-waits-exited" || brk == "pca-kill-keeps-late" || brk == "ue-answer" || brk == "ue-answer-merge" || brk == "ce-second-drop" || brk == "rs-echo" || brk == "corrupt-map" || brk == "mig-row-order" || brk == "resume-pc" || brk == "pca-place" || brk == "rewind-pc" || brk == "early-restore-done" || brk == "mig-beat-order" || brk == "at-end" || brk == "pca-row-order" || brk == "pca-early-done" || brk == "pca-ecc-off" || brk == "pca-kill-early-ack" || brk == "pca-interleave" || brk == "rau-pc-from-drained" || brk == "parked-full-width" || brk == "ue-close-first" || brk == "drop-replay" || brk == "replay-twice" || brk == "no-ready" || brk == "early-ready" || brk == "restore-share" || brk == "guard-at-restore" || brk == "demote-unwanted" || brk == "demote-no-place" || brk == "rau-mig-over-cap" || brk == "ignore-refused" || brk == "notice-wrong-id" || brk == "late-refill" || brk == "hint-wrong-tag" || brk == "safe-on-refill" || brk == "discard-after-safe" || brk == "hint-same-slot" || brk == "walk-no-dcu" || brk == "itlb-no-walk" || brk == "walk-before-faddr" || brk == "two-page-hit" || brk == "no-nohit" || brk == "late-cmpl" || brk == "no-rcu-bypass" || brk == "no-lane-bypass" || brk == "drop-src-valid" || brk == "arch-pred-srcs" ||
                      // WI-26 (1), TI-707: the host binds each context to an oracle
                      // by RAU's launch; this binds it by hardware id, as before.
                      // The RAU stub keeps warp w in context w for life, so no
                      // stub run reuses a context and this cannot fail there yet;
                      // it fails under the RAU model on any kernel that admits a
                      // CTA into a retired one's context (swap, provswap, vadd6).
                      brk == "orc-by-hw" ||
                      brk == "no-resource-cap" || brk == "bad-pos" || brk == "narrow-pipes" ||
                      brk == "ignore-mask" || brk == "skip-read-partial" ||
                      brk == "ordering-on-load" || brk == "memop-ordering" || brk == "guarded-arrive" ||
                      brk == "dcu-one-miss" || brk == "write-through" || brk == "drop-writeback" ||
                      brk == "memop-credit-on-take" || brk == "memop-credit-early" || brk == "memop-credit-one-early" ||
                      // AR 436's controls (TI-619), under the declared credit
                      // exemptions: a credit-free send of any memop (i), a
                      // credit returned for an A3 (ii), A1's at its own
                      // completion (iii).
                      brk == "exempt-any" || brk == "a3-credit-return" || brk == "a1-credit-at-cmpl" ||
                      brk == "deny-ownership" || brk == "local-no-ctx" || brk == "local-base-slot" ||
                      brk == "priv-lane0" || brk == "priv-no-ctx" || brk == "done-row" || brk == "rcu-done-pool" || brk == "lead-corrupt" || brk == "lead-fault-replay" || brk == "lead-fault-drop" || brk == "dcu-set-lead" || brk == "dcu-lead-req-id" || brk == "miu-fold-flip" || brk == "dcu-wp-nocompare" || brk == "dcu-fill-early" || brk == "dcu-fill-nostale" || brk == "dcu-mshr-nomerge" || brk == "dcu-miss-reorder" || brk == "dcu-wb-early" || brk == "dcu-wb-refetch" || brk == "dcu-wb-drop" || brk == "dcu-wb-store" || brk == "dcu-st-shared" || brk == "dcu-st-dirty" || brk == "dcu-st-noorder" || brk == "dcu-st-mergeall" || brk == "dcu-ue-noanswer" || brk == "dcu-ue-stale" || brk == "dcu-prb-nostore" || brk == "dcu-prb-nodirty" || brk == "dcu-prb-stale" || brk == "dcu-evictr-unheld" || brk == "dcu-no-yield" || brk == "miu-ignores-level" || brk == "dcu-fill-merge-uncapped" || brk == "lead-src-clear" || brk == "lead-copy-corrupt" || brk == "copy-drift" || brk == "lead-guard-corrupt" || brk == "lead-src-corrupt" || brk == "pmov-all-lanes" || brk == "slot-field-aux" ||
                      brk == "narrow-carry" || brk == "lane-unmasked" || brk == "wide-xfer" || brk == "no-chw-mark" ||
                      brk == "xfer-unsigned" || brk == "xfer-ignored" || brk == "chw-mark-always" ||
                      brk == "ret-no-stay" || brk == "pred-taken-any" || brk == "ret-held-by-lanes" ||
                      // .shared and SPM (TI's rev 230); FET's barrier parking (TI-40)
                      brk == "spm-one-pass" || brk == "spm-no-wait" || brk == "spm-shared-region" ||
                      brk == "spm-rmw-uncharged" || brk == "spm-rmw-no-merge" ||
                      brk == "bar-park-off" || brk == "held-over-r" || brk == "slots-one" || brk == "held-no-clear" ||
                      brk == "borrow-partial" ||
                      // the SFU result on ccv_lane_rcu_res (RA-16 (b))
                      brk == "sfu-valid-stray" || brk == "sfu-at-lane-lat" ||
                      // serial 5 on a real op (RA-16 (f))
                      brk == "nop-real-op" ||
                      // register pmov's negate (OA's rev 396)
                      brk == "pmov-negate" || brk == "pmov-ps1" ||
                      brk == "lead-src2-copy" || brk == "lead-sec-superset" || brk == "lead-sec-cont" ||
                      // decode-queue credits across a demotion (OA 455 A; AR 395, TI-493)
                      brk == "due-epoch-lost" || brk == "no-straggler-walk" || brk == "straggler-early-credit" ||
                      brk == "mig-before-credits" || brk == "kill-credit-return" ||
                      brk == "bank-credit-ignore" || brk == "dcu-extra-credit" || brk == "fet-ignore-held" ||
                      brk == "dcu-drop-answers" || brk == "dcu-pf-late-keeps-count" || brk == "cru-cfg-no-write" || brk == "barrier-no-demote" || brk == "admit-evt-wrong-slot" || brk == "bar-count-zero" || brk == "park-reread-ce-retires" || brk == "dcu-park-ce-unmerged-kept" || brk == "dcu-park-ce-merge-owed-only" || brk == "dcu-ecc-recode" || brk == "dcu-drop-credit" || brk == "dcu-ft-margin" ||
                      brk == "wp-late-at-due" || brk == "mce-no-exempt" || brk == "miu-keep-credit" ||
                      // the host launch path (task 118): a grid beat RAU takes a
                      // cycle after it lands, SPM's zero dones out of send order
                      brk == "rau-hold-grid" || brk == "spm-zero-order";
  if (kbreak && kernel.empty()) {
    std::fprintf(stderr, "--break %s needs --kernel\n", brk.c_str());
    return 2;
  }
  if (brk != "none" && !breaking && brk != "misorder" &&
      brk != "wrong-class" && brk != "misbind" && brk != "misgroup" &&
      brk != "double-pop" &&
      !kbreak) {
    std::fprintf(stderr, "unknown --break mode %s\n", brk.c_str());
    return 2;
  }

  // The skeleton's connectivity, one line per slot: channel, copy, slot,
  // producer instance, consumer instance, repeater stages each way. tools/check-top-wiring.py compares
  // it with connectivity EXTRACTED from the elaborated SV top, so the two
  // realisations of the wiring are checked against each other. The instance
  // naming rule is implemented here separately from tools/gen-top.py on
  // purpose.
  if (!dump_wiring.empty()) {
    auto name = [](int16_t idx) -> std::string {
      if (idx < 0) return "EXTERNAL";
      const BlkInst &b = kBlkInsts[idx];
      unsigned same = 0;
      for (const BlkInst &o : kBlkInsts) same += o.type == b.type;
      char buf[64];
      if (same == 1) std::snprintf(buf, sizeof buf, "u_%s", blkName(b.type));
      else std::snprintf(buf, sizeof buf, "u_%s_%02u", blkName(b.type), b.index);
      return buf;
    };
    std::FILE *f = std::fopen(dump_wiring.c_str(), "w");
    if (!f) { std::fprintf(stderr, "cannot write %s\n", dump_wiring.c_str()); return 1; }
    // Every flop on the path, as the SV top counts it: the link's stages and
    // each end's boundary flop (pipe(); AR's revs 300 and 301).
    for (const ChanInst &ci : kChanInsts)
      for (unsigned s = 0; s != kChans[ci.chan].rate; ++s)
        std::fprintf(f, "%s %u %u %s %s %u\n", kChans[ci.chan].name, ci.inst, s,
                     name(ci.src).c_str(), name(ci.dst).c_str(), ci.pipe());
    std::fclose(f);
    return 0;
  }

  if (unsigned bad = checkFieldTiling()) {
    std::fprintf(stderr, "%u channel(s) with a broken field table\n", bad);
    return 1;
  }

  auto ctx = std::make_unique<VerilatedContext>();
  // A run that drains is judged at its end: nothing outstanding on any slot
  // (the checkers' quiesced_at_end). Runs cut off mid-traffic -- the wiring
  // controls -- are not asked.
  std::vector<const char *> args(argv, argv + argc);
  if (brk == "none" || brk == "double-pop" || brk == "mce-no-exempt" || brk == "miu-keep-credit" ||
      brk == "exempt-any" || brk == "a3-credit-return" || brk == "a1-credit-at-cmpl")
    args.push_back("+ccv_eot_quiesce");
  ctx->commandArgs(int(args.size()), args.data());
  // Count violations and keep going, rather than stopping at the first: a
  // report that says how many and where is worth more than one that says
  // "something".
  ctx->errorLimit(1 << 30);
  auto bank = std::make_unique<Vccv_common_chk_bank>(ctx.get(), "bank");

  if (!trace.empty() && !ccv::traceWriter().open(trace)) {
    std::fprintf(stderr, "cannot open trace %s\n", trace.c_str());
    return 1;
  }

  if (!port_dump.empty()) {
    const std::string what = kernel.empty() ? "S0 exerciser, seed " + std::to_string(seed)
                                            : "kernel " + kernelName(kernel);
    if (std::string e = g_dump.open(port_dump, what); !e.empty()) {
      std::fprintf(stderr, "%s\n", e.c_str());
      return 2;
    }
  }

  if (!kernel.empty()) {
    if (brk != "none" && !kbreak) {
      std::fprintf(stderr, "--break %s is an S0 control; not with --kernel\n", brk.c_str());
      return 2;
    }
    return runKernel(kernel, brk, cycles_given ? cycles : 20000, trace, *ctx, *bank);
  }

  ExerciseCfg cfg;
  cfg.seed = seed;
  if (breaking) {
    // No organic traffic, consumption or stalls to muddy the control. A
    // random stall landing on a forced valid is a genuine stall_honoured
    // violation -- the first atomic-all run reported 32 of them.
    cfg.p_send = 0.0;
    cfg.p_pop = 0.0;
    cfg.p_stall = 0.0;
  }
  cfg.force_atomic = force_atomic || brk == "atomic-all";
  cfg.misorder = brk == "misorder";
  cfg.wrong_class = brk == "wrong-class";
  cfg.misbind = brk == "misbind";
  cfg.misgroup = brk == "misgroup";
  cfg.double_pop = brk == "double-pop";
  bank->force_atomic = cfg.force_atomic;
  // The exerciser's traffic is synthetic: it sends requests and responses
  // independently, so a request/response pairing cannot hold (see
  // ccv_common_chk_outstanding). The functional stubs turn it on.
  bank->pair_enable = 0;
  bank->exempt_en = 0;   // the exerciser's traffic spends a credit on every message
  Machine m(ccv::kCreditDepth, [&](int inst) { return makeExerciser(inst, cfg); });
  if (g_dump.active()) m.dump = &g_dump;

  // The drain covers the longest link: its stages each way, and a queue of
  // its deeper credits to empty.
  unsigned max_stages = 0;
  for (const ChanInst &ci : kChanInsts) max_stages = std::max<unsigned>(max_stages, ci.pipe());
  const uint64_t kReset = 2, kDrain = 16 + 6 * max_stages, kBreakAt = 6;
  for (uint64_t c = 0; c != cycles; ++c) {
    const bool in_reset = c < kReset;
    setDraining(c + kDrain >= cycles);

    bank->rst_n = !in_reset;
    drive(*bank, m);
    bank->clk = 0; bank->eval(); ctx->timeInc(5);
    bank->clk = 1; bank->eval(); ctx->timeInc(5);

    // The credit a fixed-latency receiver owes a valid forced at cycle v:
    // its payload lands 2 + N cycles on, and the credit goes back then.
    // A credit-on-receipt slot owes none: its boundary flop returns the
    // credit at exactly that cycle (fixed-all delays it there instead).
    auto prompt = [&](unsigned k, uint64_t v, unsigned late = 0) {
      if (kChans[m.chanInstOf(k).chan].fixed_lat && !m.slots()[k].cor &&
          c == v + 2 + m.chanInstOf(k).pipe() + late)
        m.rx(k).forceCredit();
    };
    m.step(in_reset, [&] {
      if (brk == "phantom-all" && c == kBreakAt)
        for (unsigned k = 0; k != kNumSlots; ++k) m.rx(k).forceCredit();
      if (brk == "stall-all" && c == kBreakAt)
        for (unsigned k = 0; k != kNumSlots; ++k) m.rx(k).stall(true);
      // The valid meets the stall where the sender sees it: on a link of N
      // repeater stages, N cycles after the receiver raised it.
      if (brk == "stall-all")
        for (unsigned k = 0; k != kNumSlots; ++k) {
          if (c == kBreakAt + 1 + m.chanInstOf(k).pipe())
            m.tx(k).forceValid(wellFormed(m, k));
          prompt(k, kBreakAt + 1 + m.chanInstOf(k).pipe());
        }
      // atomic-all: a whole group (legal), then ONE slot's credit, then ONE
      // slot's valid. Each is legal for the credit checker -- slot 0 has a
      // message outstanding, and credit to spare -- so only the atomic
      // checks may fire, and each must, on every multi-slot instance.
      // On a fixed-latency channel the whole group is credited promptly
      // (legal), so the lone credit and lone valid that break atomicity are
      // a fresh valid on slot 0 and its own prompt credit.
      if (brk == "atomic-all")
        for (const ChanInst &ci : kChanInsts) {
          if (kChans[ci.chan].rate < 2) continue;
          if (c == kBreakAt)
            for (unsigned s = 0; s != kChans[ci.chan].rate; ++s)
              m.tx(ci.slot_base + s).forceValid(wellFormed(m, ci.slot_base + s));
          if (kChans[ci.chan].fixed_lat) {
            for (unsigned s = 0; s != kChans[ci.chan].rate; ++s)
              prompt(ci.slot_base + s, kBreakAt);
            if (c == kBreakAt + 5 + ci.pipe())
              m.tx(ci.slot_base).forceValid(wellFormed(m, ci.slot_base));
            prompt(ci.slot_base, kBreakAt + 5 + ci.pipe());
            continue;
          }
          // The credit after the message has arrived: N stages later on a
          // repeated link, or it would be a phantom where the bank watches.
          if (c == kBreakAt + 3 + ci.pipe()) m.rx(ci.slot_base).forceCredit();
          if (c == kBreakAt + 5 + ci.pipe())
            m.tx(ci.slot_base).forceValid(wellFormed(m, ci.slot_base));
        }
      // lockstep-all: instance 0's slot 0 alone -- a valid, then (legally,
      // for that slot) its credit. Only the lockstep checks may fire.
      if (brk == "lockstep-all")
        for (const ChanInst &ci : kChanInsts) {
          if (!kChans[ci.chan].lockstep || ci.inst != 0) continue;
          if (c == kBreakAt) m.tx(ci.slot_base).forceValid();
          if (kChans[ci.chan].fixed_lat) prompt(ci.slot_base, kBreakAt);
          else if (c == kBreakAt + 3) m.rx(ci.slot_base).forceCredit();
        }
      // fixed-all: every fixed-latency slot's credit, one cycle late. On a
      // credit-on-receipt slot that is a flop in series on the boundary
      // stage's credit, the register credit on receipt removes (AR's rev
      // 322 (b)): the bank's fixed_latency_prompt must see it.
      if (brk == "fixed-all")
        for (unsigned k = 0; k != kNumSlots; ++k) {
          if (!kChans[m.chanInstOf(k).chan].fixed_lat) continue;
          if (m.slots()[k].cor) m.slots()[k].cor_series = true;
          if (c == kBreakAt) m.tx(k).forceValid(wellFormed(m, k));
          prompt(k, kBreakAt, 1);
        }
    });
  }
  g_dump.close();
  bank->final();
  ccv::traceWriter().close();

  // -- summary: one line, machine-readable, for tools/check-skel.sh --------
  const ExerciseTotals t = exerciseTotals();
  uint64_t overflows = 0, leaks = 0, cor_late = 0;
  unsigned idle = 0, home = 0;
  for (unsigned k = 0; k != kNumSlots; ++k) {
    overflows += m.rx(k).overflows();
    leaks += m.rx(k).leaks();
    cor_late += m.rx(k).corLate();
    if (m.rx(k).received() == 0) ++idle;
    // Conservation: after the drain, every sender holds all its credits.
    if (m.tx(k).credits() == m.tx(k).depth()) ++home;
  }
  std::printf("SKEL cycles=%llu blocks=%u chan_types=%u chan_insts=%u "
              "slots=%u sent=%llu received=%llu mismatches=%llu "
              "tid_mismatches=%llu class_violations=%llu "
              "class_violation_channels=%u overflows=%llu credit_leaks=%llu "
              "cor_late=%llu credits_home=%u idle_slots=%u violations=%d\n",
              (unsigned long long)cycles, kNumBlkInsts, kNumChans,
              kNumChanInsts, kNumSlots, (unsigned long long)t.sent,
              (unsigned long long)t.received,
              (unsigned long long)t.mismatches,
              (unsigned long long)t.tid_mismatches,
              (unsigned long long)t.class_violations,
              t.class_violation_channels,
              (unsigned long long)overflows, (unsigned long long)leaks,
              (unsigned long long)cor_late, home,
              idle, ctx->errorCount());

  if (!trace.empty() && brk == "none") return xferCheck(trace);
  return 0;
}
