//===-- stub.h - what every S1 functional stub shares --------*- C++ -*-===//
//
// Channel and field access by name, the S1 wire conventions, the skeleton's
// opcode table, and the Stub base: a Block that reads only its own receivers
// and writes only its own senders, with the testbench hooks a block model may
// use (Kernel: fail, hit/peak, brk, rec for oracle CHECKS only). Split out of
// kernel.cpp so a block model can live in its own file (ooe.cpp is the first)
// and replace its stub through makeKernelBlock without touching the others.
//===----------------------------------------------------------------------===//
#ifndef CCV_SKEL_STUB_H
#define CCV_SKEL_STUB_H

#include "kernel.h"
#include "migbeats.h"
#include "secded.h"
#include "wayfold.h"

#include "ccv/event.h"
#include "ccv_params.h"
#include "exerciser.h"

#include <algorithm>
#include <array>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <map>
#include <memory>
#include <set>
#include <string>
#include <tuple>
#include <vector>

namespace ccv {
namespace skel {

// ---- channels and fields, by name --------------------------------------------

inline unsigned chanId(const char *n) {
  for (const ChanDesc &cd : kChans)
    if (!std::strcmp(cd.name, n)) return cd.id;
  std::fprintf(stderr, "kernel stubs: no channel %s in the wiring\n", n);
  std::abort();
}

struct Ch {
  unsigned fet_dec = chanId("ccv_fet_dec_instr"), dec_ooe = chanId("ccv_dec_ooe_uop"),
           ooe_rcu = chanId("ccv_ooe_rcu_issue"), rcu_lane = chanId("ccv_rcu_lane_ops"),
           lane_rcu = chanId("ccv_lane_rcu_res"), rcu_ooe = chanId("ccv_rcu_ooe_done"),
           rcu_miu = chanId("ccv_rcu_miu_addr"), miu_rcu = chanId("ccv_miu_rcu_data"),
           ooe_miu = chanId("ccv_ooe_miu_memop"), miu_ooe = chanId("ccv_miu_ooe_cmpl"),
           ooe_ret = chanId("ccv_ooe_miu_retire"), ooe_fet = chanId("ccv_ooe_fet_redirect"),
           ooe_free = chanId("ccv_ooe_fet_ckpt_free"), miu_dcu = chanId("ccv_miu_dcu_req"),
           dcu_miu = chanId("ccv_dcu_miu_rsp"), dcu_mlc = chanId("ccv_dcu_mlc_req"),
           mlc_dcu = chanId("ccv_mlc_dcu_rsp"), mlc_dcu_probe = chanId("ccv_mlc_dcu_probe"),
           dcu_mlc_probe_ack = chanId("ccv_dcu_mlc_probe_ack"), fet_mlc = chanId("ccv_fet_mlc_ifill"),
           mlc_fet = chanId("ccv_mlc_fet_ifill_rsp"), miu_fet = chanId("ccv_miu_fet_itlb"),
           fet_miu = chanId("ccv_fet_miu_itlb_req"), mlc_exb = chanId("ccv_mlc_exb_req"),
           exb_mlc = chanId("ccv_exb_mlc_rsp"), exb_ext = chanId("ccv_exb_ext_out"),
           ext_exb = chanId("ccv_ext_exb_in"), rau_fet = chanId("ccv_rau_fet_launch"),
           rau_ooe = chanId("ccv_rau_ooe_alloc"), rau_miu = chanId("ccv_rau_miu_cta"),
           // Notices (OA-23): each promises its partner's valid on the same
           // slot a fixed lead after the notice lands.
           fill_ntc = chanId("ccv_dcu_miu_fill_ntc"), cmpl_hint = chanId("ccv_miu_ooe_cmpl_hint"),
           // DCU's per-bank credit returns (MA-25).
           dcu_cred = chanId("ccv_dcu_miu_cred"),
           // Demotion and migration (TI-24).
           ooe_status = chanId("ccv_ooe_rau_status"), rau_demote = chanId("ccv_rau_ooe_demote"),
           ooe_drained = chanId("ccv_ooe_rau_drained"), ooe_map = chanId("ccv_ooe_rcu_map"),
           rau_rcu_mig = chanId("ccv_rau_rcu_mig"), rau_fet_mig = chanId("ccv_rau_fet_mig"),
           rcu_pca = chanId("ccv_rcu_pca_mig"), fet_pca = chanId("ccv_fet_pca_mig"),
           pca_done = chanId("ccv_pca_rau_mig_done"), rau_pca_mig = chanId("ccv_rau_pca_mig"),
           pca_rcu = chanId("ccv_pca_rcu_mig"), pca_fet = chanId("ccv_pca_fet_mig"),
           // The replay drain (TI-21): a demoted warp's orphans are home.
           miu_ready = chanId("ccv_miu_rau_ready"),
           // The machine check (AR 370): DCU's error levels, CRU's kill request.
           dcu_cru_err = chanId("ccv_dcu_cru_err"), cru_dcu_cfg = chanId("ccv_cru_dcu_cfg"),
           dcu_cru_cfg_rsp = chanId("ccv_dcu_cru_cfg_rsp"), cru_rau_cfg = chanId("ccv_cru_rau_cfg"),
           // Barriers (TI-40): SYU's inputs and its three answers.
           rau_syu = chanId("ccv_rau_syu_alloc"), ooe_syu = chanId("ccv_ooe_syu_bar"),
           syu_ooe = chanId("ccv_syu_ooe_rel"), syu_fet = chanId("ccv_syu_fet_rel"),
           syu_rau = chanId("ccv_syu_rau_ready"),
           // .shared (TI's rev 230): MIU's passes to SPM and its answers.
           miu_spm = chanId("ccv_miu_spm_req"), spm_miu = chanId("ccv_spm_miu_rsp"),
           // TI-46 (b): decode-queue credits back to FET.
           ooe_cred = chanId("ccv_ooe_fet_decq_credit"),
           // The host launch path (Q-50; WA-1, WA-7, AR 468; task 118): CRU's
           // grid beats, RAU's grid events, RAU's zero of a freed SPM region
           // and SPM's answer (WA-8), and MIU's drain level (WA-16 (2)).
           cru_rau_grid = chanId("ccv_cru_rau_grid"), rau_cru_evt = chanId("ccv_rau_cru_grid_evt"),
           rau_spm_zero = chanId("ccv_rau_spm_zero"), spm_zero_done = chanId("ccv_spm_rau_zero_done"),
           miu_rau_drain = chanId("ccv_miu_rau_drain");
};
inline const Ch &ch() { static const Ch c; return c; }
/// ccv_ooe_syu_bar's bar_kind and ccv_rau_syu_alloc's syu_alloc_op (TI-40).
enum : unsigned { kBarArriveK = 0, kBarWaitK = 1, kBarWaitPhaseK = 2, kBarExitK = 3,
                  kTimedWaitK = 4, kMonWaitK = 5, kMonArmK = 6, kBarInitK = 7 };
enum : unsigned { kSyuFree = 0, kSyuAlloc = 1, kSyuDemote = 2, kSyuRestore = 3 };

inline const FieldDesc &field(unsigned chan, const char *n) {
  const ChanDesc &cd = kChans[chan];
  for (unsigned f = 0; f != cd.nfields; ++f)
    if (!std::strcmp(cd.fields[f].name, n)) return cd.fields[f];
  std::fprintf(stderr, "kernel stubs: %s has no field %s\n", cd.name, n);
  std::abort();
}
inline uint64_t get(const Bits &b, unsigned chan, const char *f) {
  const FieldDesc &fd = field(chan, f);
  return b.get(fd.lsb, fd.width < 64 ? fd.width : 64);
}
inline void put(Bits &b, unsigned chan, const char *f, uint64_t v) {
  const FieldDesc &fd = field(chan, f);
  b.set(fd.lsb, fd.width < 64 ? fd.width : 64, v);
}
/// Per-lane 32-bit element L of a wide field: bits [32L+31 : 32L] of it.
inline uint32_t getLane(const Bits &b, unsigned chan, const char *f, unsigned l) {
  return uint32_t(b.get(field(chan, f).lsb + 32 * l, 32));
}
inline void putLane(Bits &b, unsigned chan, const char *f, unsigned l, uint32_t v) {
  b.set(field(chan, f).lsb + 32 * l, 32, v);
}
inline Bits msgOf(unsigned chan) { return Bits(kChans[chan].bits); }
/// FET's divergence-state migration beats (FA-8, TI-917; migbeats.h): beat
/// i of a packed state as a ccv_fet_pca_mig or ccv_pca_fet_mig message, and
/// a received message's beat back as warp, index and data.
inline Bits migBeatMsg(unsigned chan, unsigned warp, unsigned i, const Bits &packed) {
  Bits m = msgOf(chan);
  put(m, chan, "warp_id", warp);
  put(m, chan, "mig_beat_idx", i);
  const FieldDesc &fd = field(chan, "mig_beat");
  const Bits d = ccv::mig::beat(packed, i);
  for (unsigned k = 0; k != fd.width; ++k) m.setBit(fd.lsb + k, d.bit(k));
  return m;
}
inline Bits migBeatData(const Bits &m, unsigned chan) {
  const FieldDesc &fd = field(chan, "mig_beat");
  Bits d(fd.width);
  for (unsigned k = 0; k != fd.width; ++k) d.setBit(k, m.bit(fd.lsb + k));
  return d;
}

constexpr unsigned kLine = 128;            // bytes: CCV_W_DATA / 8
using Line = std::array<uint8_t, kLine>;

inline void putLine(Bits &b, uint32_t lsb, const Line &l) {
  for (unsigned k = 0; k != kLine; ++k) b.set(lsb + 8 * k, 8, l[k]);
}
inline Line getLine(const Bits &b, uint32_t lsb) {
  Line l;
  for (unsigned k = 0; k != kLine; ++k) l[k] = uint8_t(b.get(lsb + 8 * k, 8));
  return l;
}

// ---- L1 check bits on ccv_dcu_miu_rsp (MA-28 (c), AR 401; MA-29, AR 404) ------
// The stored SECDED check bits of each CCV_DCU_ECC_K-bit code word of the
// slot's line, (137,128) at K = 128: 9 a word, 72 a slot
// (CCV_DCU_ECC_CHECK_W), the code rtl/common's SECDED computes (secded.h).
constexpr unsigned kEccK = ccv::kDcuEccK;                 // data bits a code word
constexpr unsigned kEccBytes = kEccK / 8;
constexpr unsigned kLineWords = kLine / kEccBytes;        // code words a slot
inline const Secded &secdedL1() { static const Secded s(kEccK); return s; }
inline unsigned eccR() { return secdedL1().checkBits(); }
static_assert(kLine * 8 % kEccK == 0 && kEccK % 8 == 0, "CCV_DCU_ECC_K");
inline Bits lineWord(const Line &l, unsigned w) {
  Bits d(kEccK);
  for (unsigned b = 0; b != kEccBytes; ++b) d.set(8 * b, 8, l[kEccBytes * w + b]);
  return d;
}
/// DCU's side: the check bits of the line it sends.
inline void putCheckBits(Bits &r, uint32_t lsb, const Line &l) {
  assert(kLineWords * eccR() == ccv::kDcuEccCheckW);
  for (unsigned w = 0; w != kLineWords; ++w)
    r.set(lsb + eccR() * w, eccR(), secdedL1().encode(lineWord(l, w)));
}
/// MIU's side (R2): every word corrected by its check bits; true when any
/// word's syndrome is non-zero, the OR over the slot's code words.
inline bool fixLine(Line &l, const Bits &r, uint32_t lsb) {
  bool any = false;
  for (unsigned w = 0; w != kLineWords; ++w) {
    const Secded::Result x =
        secdedL1().decode(lineWord(l, w), uint32_t(r.get(lsb + eccR() * w, eccR())));
    if (!x.syn) continue;
    any = true;
    for (unsigned b = 0; b != kEccBytes; ++b) l[kEccBytes * w + b] = uint8_t(x.q.get(8 * b, 8));
  }
  return any;
}
/// Whether any word of the line has a double-bit syndrome: a recovered UE's
/// first answer (MIU spec rev 163, ECC; DCU slice 2 part 4; MI-20).
inline bool lineUe(const Line &l, const Bits &r, uint32_t lsb) {
  for (unsigned w = 0; w != kLineWords; ++w)
    if (secdedL1().decode(lineWord(l, w), uint32_t(r.get(lsb + eccR() * w, eccR()))).ded) return true;
  return false;
}
/// Whether every word's syndrome is zero.
inline bool lineClean(const Line &l, const Bits &r, uint32_t lsb) {
  for (unsigned w = 0; w != kLineWords; ++w)
    if (secdedL1().decode(lineWord(l, w), uint32_t(r.get(lsb + eccR() * w, eccR()))).syn) return false;
  return true;
}

// ---- The way predictor's fold (MA-30, AR 405 (3)) -------------------------------
// wayfold.h's fold of the tag, PA[47:7+s], k = CCV_DCU_WAYPRED_BITS and
// s = log2 CCV_DCU_SETS (the environment's override each, the same on both
// sides, as the DCU stub's and model's sets); 0 when off. The page's part,
// PA[47:16], starts above the set index at its built size (MA-33 (3)).
static_assert(kWayFoldLo == 7 + ccv::prov::kWDcuSet, "the fold's tag is above the set index");
static_assert(kWayFoldLo + kWayFoldW == ccv::prov::kWPa, "the fold's tag ends at the PA's top");
inline unsigned wayPredBits() {
  static const unsigned k = [] {
    const char *v = std::getenv("CCV_DCU_WAYPRED_BITS");
    return v && *v ? unsigned(std::strtoul(v, nullptr, 10)) : unsigned(ccv::prov::kDcuWaypredBits);
  }();
  return k;
}
/// log2 of the L1's sets: CCV_DCU_SETS, or the environment's, read as the
/// DCU stub's setsOf() and the model's config read it.
inline unsigned dcuSetBits() {
  static const unsigned b = [] {
    const char *v = std::getenv("CCV_DCU_SETS");
    unsigned n = v && *v ? unsigned(std::strtoul(v, nullptr, 10)) : unsigned(ccv::prov::kDcuSets);
    if (!(n >= 1 && n <= 65536 && !(n & (n - 1)))) n = unsigned(ccv::prov::kDcuSets);
    return wayFoldSetBits(n);
  }();
  return b;
}
inline unsigned paFold(uint64_t pa) { return wayFold(pa, wayPredBits(), dcuSetBits()); }

// ---- S1 wire conventions (docs/skeleton.md lists them) ------------------------
//
// Placeholders for encodings the payload spec leaves to the owning block.
// coh_op. Read and write (a writeback) as before; the acquires DCU's write
// policy needs (DCU spec rev 8): a line with ownership, or ownership alone
// for a store that writes the whole line (TL-C's AcquireBlock and
// AcquirePerm). The stub's codes until CCV_L_W_COH_OP's TL-C subset is
// enumerated.
enum : unsigned { kCohRead = 0, kCohWrite = 1, kCohAcquireData = 2, kCohAcquirePerm = 3 };
enum : unsigned { kStatusComplete = 0, kStatusFault = 1, kStatusReplay = 2 };   // miu_ooe_cmpl.status
enum : unsigned { kMemLoad = 0, kMemStore = 1, kMemPredLoad = 4, kMemPredStore = 5,   // ooe_miu_memop.mem_op
                  kMemAtomicRead = 2, kMemAtomicWrite = 3, // OOE's (AR-21, V-72)
                  kMemMonitor = 6,         // monitor (PF-64, TI-802): arm on ccv_miu_dcu_req
                  kMemFence = 0xE, kMemBulkDiscard = 0xF };
enum : unsigned { kAllocFree = 0, kAllocLaunch = 1,      // rau_ooe_alloc.alloc_op
                  kAllocRestoreAlloc = 2, kAllocRestoreActivate = 3 };
enum : unsigned { kSpaceGlobal = 0, kSpaceShared = 1 }; // ooe_miu_memop.space
enum : unsigned { kFaultNone = 0, kFaultFetch = 1,          // CCV_W_FAULT_CAUSE (ISA §12)
                  kFaultIllegal = 2, kFaultAddr = 6, kFaultShared = 7, kFaultRo = 8,
                  kFaultMachine = 10 };                     // F-MACHINE (O-86, AR 370)
/// ccv_miu_spm_req's spm_op (CCV_L_W_SPM_OP, preliminary): a pass reads or
/// writes its banks' words under byte_mask.
enum : unsigned { kSpmRead = 0, kSpmWrite = 1 };
/// A completion's status on ccv_miu_ooe_cmpl: 0 complete, 1 fault, 2 replay.
enum : unsigned { kCmplDone = 0, kCmplFault = 1, kCmplReplay = 2 };
enum : unsigned { kSizeLine = 7 };                      // size: 2^7 bytes
// ---- the opcode table ---------------------------------------------------------
//
// The skeleton's decoder: an opcode per operation vadd uses, and the operand
// shape rename and register read need. Opcode values are skeleton-local
// (payload spec: opcode is 9 bits, preliminary) -- 0 is reserved.
// kFence orders the warp's memory ops at MIU (IS-11); kBarArrive and
// kBarWait are ISA v1.9's bar.arrive and bar.wait (O-27), reported to SYU
// at retire (TI-40).
// kAtomic: a Format M read-modify-write (O-72; IS-21, AR-21): two decode
// slots, a pair, which OOE splits into A1 (read), A2 (lane op), A3 (write).
// kNop: a hint with no architectural effect (C_RECONV, reconv.hint; RA-16
// (f), OA's rev 393), serial 5: OOE completes it at rename, and it runs
// nowhere.
// kTimedWait, kMonWait: nanowait rs and mwait rs (O-97; OI-386, TI-815),
// serial 6 and 7. RCU executes them, writing nothing, and returns the
// lowest executing lane's rs in aux, as a ret's, and issue mask AND guard in
// branch_mask, as a barrier's (OI-387); OOE reports them at retire
// as ccv_ooe_syu_bar kind 4 (wait_count) and 5 (mwait_bound).
// kBarInit: bar.init #id, n (O-74, IS-22; TI-862 (9), TI-872), serial 9. A
// control-class op as a barrier is: OOE completes it, and reports it at
// retire as ccv_ooe_syu_bar kind 7, its count in the init_count overlay
// (OI-425). DEC packs its imm as the encoding does, id in [5:0] and the
// count in [15:6].
// kMonitor: monitor rbase, rindex (O-97; TI-862 (9), OI-425, OA 704), serial
// 8, control class as bar.init: OOE completes it, and reports it at retire
// as ccv_ooe_syu_bar kind 6, barrier_id and phase_mask 0. Its operands, and
// the arm itself (mem_op 6 to MIU), follow when MIU takes mem_op 6 (TI-802).
enum UopClass : uint8_t { kAlu, kLoad, kStore, kBranch, kExit, kPredLogic, kImm,
                          kFence, kBarArrive, kBarWait, kAtomic, kNop,
                          kTimedWait, kMonWait, kBarInit, kMonitor };
// slots: the decode slots an instruction takes, which FET counts against
// its decode-queue credit and DEC's crack must equal (FA-5, TI-836; FA's
// answer). One; two for a pair (every Format M atomic, ATOM_* and CAS_*);
// the popcount of the op's mask, an empty mask counting 1 (CHWIDTH_MULTI's
// register mask, LD/ST_PRED_*'s predicate mask, as oracle.h's
// Record::uops); two if guarded, else one (bar.arrive under
// CCV_BAR_RELEASE=1, cracked into C_FENCE then the arrive; TI-839, FA-11
// (3)). slotsOf() reads the knob, for FET's count and DEC's crack alike.
enum : unsigned { kSlotsOne = 0, kSlotsTwo = 1, kSlotsMaskPop = 2, kSlotsTwoIfGuarded = 3 };
// fet_kind: what FET's predecode does with an instruction (FA-5, TI-836).
// branch (BRA_PRED): predicted not-taken, a checkpoint. jump (BRA, C_BRA,
// CALL): unguarded, immediate target, predicted taken, no checkpoint
// (FA-15, OA 688: OOE takes it as always taken from its own decode of
// ccv_op_attr). ret (C_RET): register target resolved in RCU (AR-24 (b)).
// bar_wait (C_BAR_WAIT): holds, fetching past when converged, parks when
// diverged (PF-44). timed_wait (NANOWAIT, MWAIT): always parks. exit
// (C_EXIT). chwidth (C_CHWIDTH, CHWIDTH_MULTI): the converged mark (O-81).
enum : unsigned { kFetNone = 0, kFetBranch = 1, kFetJump = 2, kFetRet = 3,
                  kFetBarWait = 4, kFetTimedWait = 5, kFetExit = 6, kFetChwidth = 7 };
struct OpInfo {
  const char *name;
  UopClass cls;
  uint8_t nsrc;         ///< GPR sources, in src_arch order
  bool gdst, pread, pwrite;
  bool guard;           ///< the predicate read is a guard (@pq): an enable
  bool pdata;           ///< the predicate read is DATA to the lane (sel)
  int8_t base_src;      ///< memory: the window base's source
  int8_t index_src;     ///< memory: the per-lane index's source, or -1
  int8_t data_src;      ///< store: the data's source
  // Immediates, as indices into the record's `imms` (operand order), -1 if
  // none. disp/scale go to MIU's AGU on the memop; alu goes to RCU on the
  // issue, which substitutes it into operand slot `imm_slot`.
  int8_t disp_imm, scale_imm, alu_imm, imm_slot;
  // srd: the selector this opcode decodes from, and whether the lane ORs its
  // own index into the operand. The selector is decoded once, by DEC, into
  // one of two opcodes: OOE picks the identity by opcode, and the lane picks
  // OR or pass-through by opcode, so no field carries it past decode.
  int8_t srd_sel = -1;
  bool or_lane = false;
  /// Moves data between lanes (shfl): RCU executes it beside the register
  /// file, which every lane's operand is in (Q-32), and sched_attr's
  /// cross_lane is set.
  bool cross = false;
  /// The bypass group, where the class's is not the op's: FP (OI-16).
  int8_t byp = -1;
  /// Format D's launch-slot mode (O-45): the immediate naming the launch
  /// slot whose window is the base, which no register holds (TI-31).
  int8_t slot_imm = -1;
  /// A predicate transfer (O-19; TI-36): mem_op 4 or 5, one uop per
  /// predicate of its mask, its address lane 0's base.
  bool pxfer = false;
  /// Format D's interleaved local mode (O-69; IS-19): no base register, the
  /// immediate an unsigned byte offset into the warp's spill frame, which
  /// MIU forms from the CTA's local_base and the warp's context.
  bool local = false;
  /// ccv-sim lists a guarded move's old destination first among its uses
  /// (mov.p); it is the merge (A-33), which rename supplies, not a source.
  bool old_dst_use = false;
  /// ccv-sim lists every register field the encoding names, read or not
  /// (cvt.sext's Format A form names rs1 and rs2): the first nsrc are the
  /// op's sources.
  bool unread_fields = false;
  /// chwidth (O-6): 1 the single form, `chwidth rd, width`, 2 the multi
  /// form, `chwidth.multi #regmask, width`, which DEC cracks into one
  /// chwidth uop per register of its mask (AR-24; OA's to settle as one
  /// uop). Each holds rename until it retires (serial = chwidth).
  uint8_t chw = 0;
  /// ret: its source is the link register, which ccv-sim's record does not
  /// list; the compressed form names it in imm[7:4] (Format K, opcode 53).
  bool ret = false;
  /// .shared (ISA section 5.1): space 1 on the memop, no window shift, and
  /// MIU sends it to SPM rather than DCU (TI's rev 230).
  bool shared = false;
  /// A barrier arrive that is also a CTA-scope release fence (AR-505, MA-68
  /// option A): sched_attr rs_miu with mem_kind fence beside serial arrive,
  /// not exec_rcu, lat_class completion; DEC fills a fence's memop fields.
  /// OOE sends it to MIU as a fence and retires it on MIU's completion,
  /// reporting the arrive to SYU at retire. Under CCV_BAR_RELEASE=0
  /// (barRelease()) the row reads as today's control-class arrive.
  bool release = false;
  /// Decode slots (kSlots*): FET's count, DEC's crack (FA-5, TI-836).
  uint8_t slots = kSlotsOne;
  /// FET's predecode kind (kFet*; FA-5, FA-15, TI-836).
  uint8_t fet_kind = kFetNone;
};
// Where each executes (Q-32, Q-38): the lane executes any opcode with a
// per-lane input -- a GPR, or its own hardwired index (srd #0). RCU executes
// the opcodes whose inputs are all warp-level -- the predicate file, an
// immediate: predicate logic, pmov, movi, movi48, branch resolution -- plus
// the ops that move data horizontally between lanes. setp, add.pp, cas and
// sel run in the lane although they touch predicates. srd stays in the lane
// whole: selector 1 is warp-uniform, but splitting one opcode across two
// blocks to save an operand trip on a prologue instruction is a bad trade.
// Memory ops go to MIU.
inline bool inRcu(UopClass c) {
  return c == kPredLogic || c == kBranch || c == kImm || c == kTimedWait || c == kMonWait;
}
inline bool execRcu(const OpInfo *op) { return inRcu(op->cls) || op->cross; }

// sched_attr on ccv_dec_ooe_uop (A-66): what OOE schedules on, decoded by DEC
// so OOE need not decode opcode. Layout MSB first, CCV_P_W_SCHED_ATTR bits:
// bypass_group[3], rs_miu, exec_rcu, cross_lane, writes_gpr, writes_pred,
// mem_kind[2], branch, serial[2:0], lat_class[3]; serial[3] sits at bit 21. Preliminary codes (the schema
// owner's). serial 4, barrier arrive, and the 3-bit field: TI-41, OA's rev 198.
enum : unsigned { kMemKLoad = 0, kMemKStore = 1, kMemKAtomic = 2, kMemKFence = 3 };
enum : unsigned { kLatRcu = 0, kLatLane = 1, kLatL1 = 2, kLatCompletion = 3,
                  kLatSfu = 4, kLatCollective = 5 };
// serial 5, no-op: complete at rename (C_RECONV; RA-16 (f), OA's rev 393).
// serial 6 timed wait (nanowait), 7 monitored wait (mwait): no rename hold,
// reported at retire (OI-386, TI-815).
// serial is 4 bits (SA's SYU batch, TI-862): [2:0] at bits 5:3 and [3] at
// kAttrSerialHiBit, above commit_width, so the widening moved no field.
// 8 monitor arm and 9 barrier init are reserved for MONITOR and BAR_INIT;
// no row carries them until OOE decodes them. 10-15 spare.
enum : unsigned { kSerNone = 0, kSerChwidth = 1, kSerBarrier = 2, kSerExit = 3, kSerArrive = 4,
                  kSerNop = 5, kSerTimedWait = 6, kSerMonWait = 7, kSerMonitor = 8,
                  kSerBarInit = 9 };
// Above bypass_group (CCV_P_W_SCHED_ATTR 21): the CAS pair's first and second
// slots (17, 18; TI-39, OA's rev 189), ret (19: OOE takes its target from
// ccv_rcu_ooe_done.aux and sets stay; AR-24 (b)), and commit_width
// (20: a chwidth.multi sibling commits its width without the hold, which
// sits on the last sibling; AR-24 (c), OA's rev 222).
enum : unsigned { kAttrPairFirstBit = 17, kAttrPairSecondBit = 18, kAttrRetBit = 19,
                  kAttrCommitWidthBit = 20, kAttrSerialHiBit = 21 };
static_assert(kAttrSerialHiBit < ccv::prelim::kPWSchedAttr, "sched_attr is too narrow for its bits");
// bypass_group (OI-16; Daniel's responses OA-4): which bypass penalties an
// op takes, as producer and as consumer, the codes of CCV_P_BYP_GROUPS.
enum : unsigned { kBypInt = 0, kBypFp = 1, kBypAddr = 2, kBypSfu = 3,
                  kBypCollective = 4, kBypPred = 5 };
/// An op's bypass group. S1's table has no FP, SFU or warp-collective op;
/// movi and movi48 are integer although RCU executes them, and a memop
/// consumes as address calculation. An op that writes no result and reads
/// no GPR (a branch, exit) takes 0, don't-care.
inline unsigned bypGroupOf(const OpInfo *op) {
  if (op->byp >= 0) return unsigned(op->byp);
  if (op->cross) return kBypCollective;
  switch (op->cls) {
  case kLoad: case kStore: case kAtomic: return kBypAddr;
  case kPredLogic: return kBypPred;
  default: return kBypInt;
  }
}
/// A lane producer's forward point (AR 629 (2), AR 636): the cycles from its
/// issue to a dependant's that the lane's bypass serves. An integer producer
/// forwards at CCV_LAT_LANE_INT_BYP, every other lane producer at
/// CCV_LAT_LANE_BYP, FP's. On ccv_rcu_lane_ops a forwarded operand's slot is
/// its producer's age less this (RA-285), so RCU's encode and the lane's
/// decode both read it.
inline unsigned laneFwdPoint(const OpInfo *op) {
  return op && bypGroupOf(op) == kBypInt ? ccv::prov::kLatLaneIntByp : ccv::prov::kLatLaneByp;
}
/// The age a forwarded operand's slot counts from: one origin for integer
/// and FP, the lane's fastest forward point, CCV_LAT_LANE_INT_BYP (RA-288;
/// TI-1015, TI-1017). A dp2 producer's slot counts from CCV_LAT_LANE_INT_BYP
/// + CCV_LAT_LANE_DP2 - CCV_LAT_LANE (Daniel, RA 289); no dp2 op runs yet,
/// so its branch comes with dp2's ops rows. A section issues one op a cycle, so the age names one producer;
/// counted from each class's own point (RA 285), an FP result at age 4 and
/// an integer one at age 3 are both slot 0, which lnorm1 and rope meet at
/// the default settings. The class bounds only which slots a producer takes.
inline unsigned laneSlotOrigin(const OpInfo *) { return ccv::prov::kLatLaneIntByp; }
/// A barrier uop (TI-40): reported to SYU at retire. A wait, and an arrive
/// under CCV_BAR_RELEASE=0, complete in OOE without issue, as exit does; an
/// arrive that carries its release fence (releaseFence) completes on MIU's.
inline bool isBarrier(const OpInfo *op) {
  return op->cls == kBarArrive || op->cls == kBarWait || op->cls == kBarInit;
}
/// CCV_BAR_RELEASE (MA-68): 1, the default, makes bar.arrive a CTA-scope
/// release fence (AR-505); 0 restores the arrive with no fence, in the
/// control class, for comparison runs. Read once, as every host reads it.
inline bool barRelease() {
  static const bool on = [] {
    const char *v = std::getenv("CCV_BAR_RELEASE");
    return !(v && *v) || std::strtoul(v, nullptr, 10) != 0;
  }();
  return on;
}
/// The op is a fence by its row's `release` (AR-505), and the knob is on.
inline bool releaseFence(const OpInfo *op) { return op->release && barRelease(); }
/// An arrive's fence ordering, in the ISA's fence layout (IS-11, O-73): scope
/// [2:0] 0, the issuing CTA's threads; ordering [4:3] 2, release.
enum : unsigned { kFenceScopeCta = 0, kFenceOrdRelease = 2,
                  kArriveOrdering = kFenceScopeCta | kFenceOrdRelease << 3 };
inline uint32_t schedAttrOf(const OpInfo *op) {
  const bool rel = releaseFence(op);
  const bool mem = op->cls == kLoad || op->cls == kStore || op->cls == kFence || op->cls == kAtomic || rel;
  const unsigned memk = op->cls == kStore ? kMemKStore : op->cls == kFence || rel ? kMemKFence
                      : op->cls == kAtomic ? kMemKAtomic : kMemKLoad;
  const bool ctl = op->cls == kExit || op->cls == kMonitor || (isBarrier(op) && !rel);
  const unsigned ser = op->cls == kExit ? kSerExit : op->cls == kBarWait ? kSerBarrier
                     : op->cls == kBarArrive ? kSerArrive : op->cls == kNop ? kSerNop
                     : op->cls == kTimedWait ? kSerTimedWait : op->cls == kMonWait ? kSerMonWait
                     : op->cls == kBarInit ? kSerBarInit : op->cls == kMonitor ? kSerMonitor
                     : op->chw ? kSerChwidth : kSerNone;
  // A cross-lane op (shfl) is RCU's but warp-collective: lat_class 5 at
  // CCV_LAT_COLLECTIVE (Daniel's responses OA-4; AR's rev 259, TI's rev
  // 274). RCU may finish it sooner, which V-35 allows; its dependants wake
  // at 5.
  // An atomic wakes its dependants on its last write's completion (A-46).
  // A no-op (serial 5) sets no other bit: lat_class 0 (RA-16 (f)).
  // An SFU op (bypass group SFU: RCP_U32, RSQRT_F32, RCP_F32_P) is a lane's,
  // at CCV_LAT_SFU: lat_class 4, slot 4 (OI-145 (3), RA's rev 146, RI-51).
  const unsigned lat = op->cls == kNop ? kLatRcu
                     : op->cls == kLoad ? kLatL1
                     : op->cls == kStore || op->cls == kFence || op->cls == kAtomic || rel ? kLatCompletion
                     : op->cross ? kLatCollective
                     : execRcu(op) || ctl ? kLatRcu
                     : op->byp == int(kBypSfu) ? kLatSfu : kLatLane;
  return uint32_t(op->ret) << kAttrRetBit |
         uint32_t(bypGroupOf(op)) << 14 |
         uint32_t(mem) << 13 | uint32_t(execRcu(op) || ctl) << 12 |
         uint32_t(op->cross) << 11 | uint32_t(op->gdst) << 10 |
         uint32_t(op->pwrite) << 9 | (mem ? memk : 0u) << 7 |
         uint32_t(op->cls == kBranch) << 6 | (ser & 7u) << 3 |
         uint32_t(ser >> 3) << kAttrSerialHiBit |
         lat;
}
// The three fields DEC adds so OOE never decodes opcode (A-75, TI-1).
enum : unsigned { kPredUseNone = 0, kPredUseGuard = 1, kPredUseData = 2 };
enum : unsigned { kImmLiteral = 0, kImmPredSrcs = 1, kImmWarpBase = 2, kImmCtaid = 3, kImmLaneCtx = 4,
                  kImmPrivOff = 5, kImmCallLink = 6 };
/// A call (call, call.short): a branch that writes a GPR, its link (RA-18).
inline bool isCall(const OpInfo *op) { return op->cls == kBranch && op->gdst; }
/// Bit i: source i is a real read (src_arch's two fields, then src2_arch).
inline unsigned srcValidOf(const OpInfo *op) { return (1u << op->nsrc) - 1u; }
inline unsigned predUseOf(const OpInfo *op) {
  return op->guard ? kPredUseGuard : op->pdata ? kPredUseData : kPredUseNone;
}
/// A collective that reads a predicate source (vote.any, vote.all, ballot):
/// it rides in imm, renamed by OOE as predicate logic's (O-85; TI rev 284).
inline bool collPred(const OpInfo *op) {
  return op->cross && op->nsrc == 0;
}
/// The rows a wrong-path word may decode as (FI-7 (1), TI-860, F15 (17),
/// D12 (18)): the plain ALU and immediate-move classes, one slot, no
/// cross-lane, chwidth, srd, predicate-transfer or return form. A wrong-class
/// word of any other row is one F-ILLEGAL uop (wrongPathRefused). Here, not
/// in kernel.cpp, so the DEC model's decode reads the same rule (EI re:TI-866).
inline bool wrongPathRow(const OpInfo *op) {
  return op && (op->cls == kAlu || op->cls == kImm) && !op->cross && !op->chw && !op->ret && op->srd_sel < 0 &&
         !op->pxfer && op->slot_imm < 0 && op->slots == kSlotsOne && !collPred(op);
}
inline unsigned immKindOf(const OpInfo *op) {
  return op->cls == kPredLogic || collPred(op) ? kImmPredSrcs
         : isCall(op)           ? kImmCallLink
         : op->srd_sel == 0     ? kImmWarpBase
         : op->srd_sel == 1     ? kImmCtaid
         : op->srd_sel == 2     ? kImmLaneCtx
         : op->srd_sel == 3     ? kImmPrivOff : kImmLiteral;
}
inline bool attrMem(uint32_t a) { return (a >> 13) & 1u; }
inline unsigned attrMemKind(uint32_t a) { return (a >> 7) & 3u; }
inline bool attrBranch(uint32_t a) { return (a >> 6) & 1u; }
inline unsigned attrBypGroup(uint32_t a) { return (a >> 14) & 7u; }
inline unsigned attrSerial(uint32_t a) { return ((a >> 3) & 7u) | ((a >> kAttrSerialHiBit) & 1u) << 3; }
/// A per-lane input: a GPR source, or the lane's own index.
inline bool perLaneInput(const OpInfo *op, const Record &r) {
  return !r.gprUses().empty() || op->srd_sel >= 0 || op->chw;
}
/// A timed or monitored wait reads one lane's rs, the lowest lane of issue
/// AND guard (TI-815, OI-387): a scalar RCU picks out, not per-lane work, so
/// it is the one RCU class Q-32's per-lane-input check lets read a GPR.
inline bool oneLaneSrc(const OpInfo *op) {
  return op->cls == kTimedWait || op->cls == kMonWait;
}
// The table itself is generated from params/ops.json (RI-21 (4)): a row
// per opcode, its opcode the row's position + 1, appended only.
#include "ccv_ops.h"
/// A wrong-class uid's word whose row wrongPathRow refuses (FET F15 (17),
/// DEC D12 (18)): DEC sends it on as one F-ILLEGAL uop. Defined in
/// kernel.cpp beside wrongPathRow; the DEC stub and the DEC model's adapter
/// both call it (EI re:TI-864).
bool wrongPathRefused(uint64_t tid, uint64_t word);
/// The copy-only op (A-38): the all-ones opcode, outside the table.
constexpr unsigned kOpCopy = ccv::prelim::kOpPrfCopy;

// Sectioned lanes (Daniel's responses OI-28 to OI-31; change doc "Interface
// spec changes -- sectioned lanes"). ccv_ooe_rcu_issue's slots are select
// resources: the lane sections S0-S3, the MIU pipes P0-P3, then R. An op
// sits in its footprint's lowest slot and marks the rest continuation.
constexpr unsigned kSecs = ccv::kSections;
constexpr unsigned kSlotS0 = 0, kSlotP0 = kSecs, kSlotR = kSecs + ccv::kMiuPipes;
static_assert(kSlotR + 1 == ccv::kIssueResources, "S0-S3, P0-P3, R");
static_assert(kSlotR == ccv::kIssueSlotR, "R's slot (CCV_ISSUE_SLOT_R)");
/// ccv_ooe_rcu_issue's lead (RA-31; OA's rev 307, AR's rev 267; RA's revs
/// 108-113, RA-43, OA's revs 387-391): what OOE knows at select from the RS
/// entry's static fields, opcode-blind, sent a cycle ahead so RCU's end can
/// be zero-cycle. Three kinds (schema lead_why):
///  - ENABLES, a superset each: lead_src_used, lead_imm_used,
///    lead_merge_used, lead_guard_used. A clear bit is a promise.
///    lead_sec_mask is EXACT (OA's rev 403 on RI-31): the footprint, bit for
///    bit, on a lead's slot, and zero on a continuation. lead-sec-superset
///    sets a section beyond the footprint on every lead that leaves one
///    (R's, footprint 0), which RCU must refuse (legal before rev 403);
///    lead-sec-cont sets one on every continuation (fillIssueLeadCopies).
///    lead-src-clear promises no source on every op: RCU must refuse each op
///    that reads one.
///  - MOVED (no payload copy left): lead_guard_pred on every slot, the op's
///    guard or data predicate (RA 109 (a)); lead_phys_src and
///    lead_phys_src2 on R, R's source rows (RA 109 (b); placeIssueSrcRows;
///    on S0-S3 both are copies, lead_phys_src2's since RA's rev 132 and OA's
///    rev 403 on RI-31),
///    and lead_rpsrc on R, R's whole imm (RA's rev 114 (2); issueImm).
///    RCU reads them from the lead (issueGuardPred, issueSrcRows).
///  - COPIES, equal to their payload field (kIssueLeadCopies).
///    A sender calls finishIssueLeads last on every slot, continuations too.
/// putIssueLead sets the enables and the guard: guard_used is set when the
/// op reads its predicate, as guard or data, and it is not the always-true
/// one; guard_pred is the predicate whatever guard_used says.
inline void putIssueLead(Bits &m, unsigned chan, unsigned /*slot*/, unsigned fp, unsigned src_used,
                         bool imm_used, bool merge, bool guard_used, unsigned guard_pred,
                         const std::string &brk) {
  // lead-sec-superset: the lowest section outside the footprint, on every
  // lead that leaves one (R's, whose footprint is 0, and a narrow op's).
  const unsigned out = ~fp & 0xFu;
  put(m, chan, "lead_sec_mask", fp | (brk == "lead-sec-superset" ? out & (0u - out) : 0u));
  put(m, chan, "lead_src_used", brk == "lead-src-clear" ? 0u : src_used & 7u);
  put(m, chan, "lead_imm_used", imm_used);
  put(m, chan, "lead_merge_used", merge);
  put(m, chan, "lead_guard_used", guard_used);
  // lead-guard-corrupt (RA 109 (a)): a moved lead names the wrong
  // predicate on a guarded op. No payload copy is left to compare, so RCU
  // reads the wrong guard, and the result must be wrong.
  const unsigned gp = brk == "lead-guard-corrupt" && guard_used ? guard_pred ^ 1u : guard_pred;
  put(m, chan, "lead_guard_pred", gp);
}
/// The source rows: in the payload on S0-S3 and P0-P3, in the lead on R
/// (moved) and on S0-S3 (a copy). A sender puts phys_src and phys_src2 as
/// ever; on a slot that does not carry them (R) this moves them to the lead
/// and clears the payload's. lead-src-corrupt (RA 109 (b)) names a wrong
/// first-source row in R's moved lead.
inline void placeIssueSrcRows(Bits &m, unsigned chan, unsigned slot, const std::string &brk) {
  if ((field(chan, "phys_src").slots >> slot) & 1u) return;   // a copy, if any: fillIssueLeadCopies
  const uint64_t ps = get(m, chan, "phys_src"), ps2 = get(m, chan, "phys_src2");
  put(m, chan, "phys_src", 0);
  put(m, chan, "phys_src2", 0);
  if (!((field(chan, "lead_phys_src").slots >> slot) & 1u)) return;
  put(m, chan, "lead_phys_src", brk == "lead-src-corrupt" ? ps ^ (1u << ccv::prov::kWPhysReg) : ps);
  put(m, chan, "lead_phys_src2", ps2);
  // R's imm moves to lead_rpsrc too (RA's rev 114 (2)).
  if ((field(chan, "lead_rpsrc").slots >> slot) & 1u && !((field(chan, "imm").slots >> slot) & 1u)) {
    put(m, chan, "lead_rpsrc", get(m, chan, "imm"));
    put(m, chan, "imm", 0);
  }
}
/// The immediate as RCU reads it: the payload's where it carries one, R's
/// moved lead_rpsrc on R (RA's rev 114 (2)).
inline uint32_t issueImm(const Bits &m, unsigned chan, unsigned slot) {
  return uint32_t(get(m, chan, (field(chan, "imm").slots >> slot) & 1u ? "imm" : "lead_rpsrc"));
}
/// The lead copies (RA-43, RA 109 (c)): each lead field and the payload
/// field it mirrors. A copy is filled only on a slot that carries both.
struct IssueLeadCopy { const char *lead, *field; };
inline constexpr IssueLeadCopy kIssueLeadCopies[] = {
    {"lead_opcode", "opcode"},           {"lead_phys_dst", "phys_dst"},
    {"lead_dst_pos", "dst_pos"},         {"lead_dst_width", "dst_width"},
    {"lead_done_row", "done_row"},       {"lead_pred_we", "pred_we"},
    {"lead_phys_pred_dst", "phys_pred_dst"}, {"lead_cont", "cont"},
    {"lead_pred_neg", "pred_neg"},       {"lead_phys_src", "phys_src"},
    {"lead_phys_old_dst", "phys_old_dst"}, {"lead_old_dst_pos", "old_dst_pos"},
    {"lead_src_pos", "src_pos"},         {"lead_phys_src2", "phys_src2"},
};
inline bool issueCopyOn(unsigned chan, const IssueLeadCopy &x, unsigned slot) {
  return (field(chan, x.lead).slots >> slot) & (field(chan, x.field).slots >> slot) & 1u;
}
/// Fill every copy from the payload as built: call it last, on a lead's slot
/// and on each continuation alike. lead-copy-corrupt (the control) flips a
/// bit of lead_phys_dst on every slot that is not a continuation, which the
/// receiving RCU must refuse by name.
inline void fillIssueLeadCopies(Bits &m, unsigned chan, unsigned slot, const std::string &brk) {
  for (const IssueLeadCopy &x : kIssueLeadCopies)
    if (issueCopyOn(chan, x, slot)) put(m, chan, x.lead, get(m, chan, x.field));
  if (brk == "lead-copy-corrupt" && !get(m, chan, "cont"))
    put(m, chan, "lead_phys_dst", get(m, chan, "lead_phys_dst") ^ 1u);
  // lead-src2-copy (RA's rev 132, OA's rev 403 on RI-31): S0's
  // lead_phys_src2 copy off by one bit on every lead there.
  if (brk == "lead-src2-copy" && slot == 0 && !get(m, chan, "cont"))
    put(m, chan, "lead_phys_src2", get(m, chan, "lead_phys_src2") ^ 1u);
  // lead-sec-cont (OA's rev 403): a continuation's section mask set.
  if (brk == "lead-sec-cont" && get(m, chan, "cont"))
    put(m, chan, "lead_sec_mask", 1u << (slot % kSecs));
}
/// What a sender does last on each ccv_ooe_rcu_issue slot, once it knows the
/// slot: R's source rows to their lead, then every copy (RA-43).
inline void finishIssueLeads(Bits &m, unsigned chan, unsigned slot, const std::string &brk) {
  placeIssueSrcRows(m, chan, slot, brk);
  fillIssueLeadCopies(m, chan, slot, brk);
}
/// The first copy on this slot that differs from its payload field, or null.
inline const IssueLeadCopy *issueLeadCopyBroken(const Bits &m, unsigned chan, unsigned slot) {
  for (const IssueLeadCopy &x : kIssueLeadCopies)
    if (issueCopyOn(chan, x, slot) && get(m, chan, x.lead) != get(m, chan, x.field)) return &x;
  return nullptr;
}
/// The moved fields, as RCU reads them: the guard's predicate from the lead
/// on every slot, the source rows from the payload where it carries them
/// and from the lead on R.
inline unsigned issueGuardPred(const Bits &m, unsigned chan) {
  return unsigned(get(m, chan, "lead_guard_pred"));
}
inline void issueSrcRows(const Bits &m, unsigned chan, unsigned slot, unsigned src[3]) {
  const bool pl = (field(chan, "phys_src").slots >> slot) & 1u;
  const unsigned ps = unsigned(get(m, chan, pl ? "phys_src" : "lead_phys_src"));
  src[0] = (ps >> ccv::prov::kWPhysReg) & ((1u << ccv::prov::kWPhysReg) - 1u);
  src[1] = ps & ((1u << ccv::prov::kWPhysReg) - 1u);
  src[2] = unsigned(get(m, chan, pl ? "phys_src2" : "lead_phys_src2"));
}
/// chwidth's codes, and the sections (or pipes) a register of each spans.
enum : unsigned { kChw32 = 0, kChw16 = 1, kChw8 = 2, kChw4 = 3 };
inline unsigned spanOf(unsigned chw) { return chw == kChw32 ? 4u : chw == kChw16 ? 2u : 1u; }
/// A width code's element bits: what a register of that width holds. A
/// narrow write zero-extends to the row (O-38), and a value is compared
/// with ccv-sim's only within it, since ccv-sim keeps the slice's old bits.
inline uint32_t elemMask(unsigned chw) { return chw == kChw32 ? ~0u : (1u << (32u >> chw)) - 1u; }
/// The footprint mask of a register at a position: its span from there.
inline unsigned maskOf(unsigned chw, unsigned pos) { return ((1u << spanOf(chw)) - 1u) << pos; }

constexpr unsigned kNumOps = sizeof kOps / sizeof kOps[0];
/// An atomic's three steps as RCU reads them (AR-21; IS-21), told apart by
/// the issue's done_row (OI-85: 0 A1, 2 A2, 3 A3), since OOE sends each
/// under the atomic's own opcode. A1 reads the address, rbase and rindex,
/// into T like a load; A2 is the lane op, T and rs into N, under the
/// atomic's opcode; A3 sends N, the write's data, like a store's. Not in
/// kOps: never an opcode of their own.
inline constexpr OpInfo kAtomA1 = {"ATOM.A1", kLoad,  2, true,  false, false, false, false,  0,  1, -1, -1, -1, -1, -1};
inline constexpr OpInfo kAtomA2 = {"ATOM.A2", kAlu,   2, true,  false, false, false, false, -1, -1, -1, -1, -1, -1, -1};
inline constexpr OpInfo kAtomA3 = {"ATOM.A3", kStore, 1, false, false, false, false, false, -1, -1,  0, -1, -1, -1, -1};
/// A CAS (OI-127, OA rev 380): its steps are guarded by its qualifier, and
/// A2 reads T, rs_cmp and rs_swap, and writes N and pd, merging pd's
/// inactive lanes from its old name (A-43).
inline constexpr OpInfo kCasA1 = {"CAS.A1", kLoad,  2, true,  true,  false, true,  false,  0,  1, -1, -1, -1, -1, -1};
inline constexpr OpInfo kCasA2 = {"CAS.A2", kAlu,   3, true,  true,  true,  true,  false, -1, -1, -1, -1, -1, -1, -1};
inline constexpr OpInfo kCasA3 = {"CAS.A3", kStore, 1, false, true,  false, true,  false, -1, -1,  0, -1, -1, -1, -1};
/// A Format M compare-and-swap (CAS_G, CAS_S).
inline bool isCas(const OpInfo *op) { return op && !std::strncmp(op->name, "CAS_", 4); }
/// The step's shape; `op`, the atomic's own row, picks a CAS's.
inline const OpInfo *atomStep(unsigned row, const OpInfo *op = nullptr) {
  if (isCas(op)) return row == 0 ? &kCasA1 : row == 2 ? &kCasA2 : row == 3 ? &kCasA3 : nullptr;
  return row == 0 ? &kAtomA1 : row == 2 ? &kAtomA2 : row == 3 ? &kAtomA3 : nullptr;
}
static_assert(kOpCopy > kNumOps, "the copy-only op's code collides with the table");
inline unsigned opcodeOf(const OpInfo *o) { return unsigned(o - kOps) + 1; }
/// O-80: a sized form's transfer, as xfer_size codes it (1 a byte, 2 a
/// halfword), and whether its load sign-extends; 0 and false otherwise.
inline unsigned xferOf(const OpInfo *op) {
  const std::string n = op->name;
  if (n.rfind("SZ_", 0) != 0) return 0;
  return n.find("16") != std::string::npos ? 2u : 1u;
}
inline bool xferSigned(const OpInfo *op) {
  const std::string n = op->name;
  return n.rfind("SZ_", 0) == 0 && n.find("_LD_S") != std::string::npos;
}

/// An add (+1) or subtract (-1) the lane stub computes itself when its
/// destination is narrow, to wrap it at the width (AR-24); 0 otherwise.
inline int arithSign(const OpInfo *op) {
  for (const char *n : {"ADD", "C_ADD", "ADDI", "C_ADDI"})
    if (!std::strcmp(op->name, n)) return 1;
  for (const char *n : {"SUB", "C_SUB"})
    if (!std::strcmp(op->name, n)) return -1;
  return 0;
}
inline const OpInfo *opByName(const std::string &n) {
  for (const OpInfo &o : kOps) if (n == o.name) return &o;
  return nullptr;
}
/// The registers an instruction's sources name, in src_arch order, from
/// its record's GPR uses (AR-24): ccv-sim folds a repeated source into one
/// use (mul.lo R9, R9), lists a guarded move's old destination, and lists
/// register fields an op does not read. chwidth's source is the register
/// it sets (uop k of chwidth.multi: the mask's k-th register), and ret's
/// the link register its immediate names. Empty with ok = false when the
/// record cannot be made to fit the row.
inline std::vector<unsigned> srcRegs(const OpInfo *op, const Record &r, unsigned sub, bool &ok) {
  std::vector<unsigned> g;
  if (op->cls == kAtomic) {
    // Format M (O-72): rbase [18:15], rs [22:19], rindex [26:23], from the
    // encoding, since the record lists a register once however often it is
    // named (an atomic on .shared with rbase = rindex = R0).
    uint32_t w = 0;
    for (unsigned b = 0; b != 4 && b < r.bytes.size(); ++b) w |= uint32_t(r.bytes[b]) << (8 * b);
    // CAS (Format M', 48 bits): rs_cmp [22:19], rs_swap [26:23], rindex
    // [35:32]: {rbase, rindex, rs_cmp, rs_swap}.
    if (isCas(op)) {
      ok = r.bytes.size() >= 6;
      return {(w >> 15) & 15u, ok ? r.bytes[4] & 15u : 0u, (w >> 19) & 15u, (w >> 23) & 15u};
    }
    ok = r.bytes.size() >= 4;
    return {(w >> 15) & 15u, (w >> 23) & 15u, (w >> 19) & 15u};
  }
  for (const RegVal *u : r.gprUses()) g.push_back(u->idx);
  ok = true;
  if (op->chw == 1) {
    const RegVal *d = r.gprDef();
    g.assign(1, d ? d->idx : g.empty() ? 0u : g[0]);
    ok = d || r.gprUses().size() == 1;
    return g;
  }
  if (op->chw == 2) {
    g.assign(1, r.chwReg(sub));
    return g;
  }
  if (op->ret) {
    g.assign(1, r.imms.empty() ? 14u : unsigned(r.imms[0] >> 4) & 15u);
    return g;
  }
  const RegVal *d = r.gprDef();
  if (op->old_dst_use && d && g.size() > op->nsrc && g[0] == d->idx) g.erase(g.begin());
  if (op->unread_fields && g.size() > op->nsrc) g.resize(op->nsrc);
  // A folded repeat: the record names fewer registers than the op reads.
  // Which source repeats is the encoding's (FA-42: FFMA_F0 R14, R5, R10, R5
  // and Format J's FFMA_ACC_F0 R0 += R0 * R2 list two uses), so read the
  // order from the word, as the wrong-path decode does (encRecord: rs0, rs1,
  // rs2, rs, and rd first in a form with fewer source fields), when it names
  // the record's registers; else the last one repeats.
  if (op->cls == kAlu && !g.empty() && g.size() < op->nsrc) {
    uint64_t w = 0;
    for (unsigned b = 0; b != 8 && b < r.bytes.size(); ++b) w |= uint64_t(r.bytes[b]) << (8 * b);
    const OpEnc *e = encOfWord(w);
    if (e && e->opcode == opcodeOf(op)) {
      std::vector<unsigned> h;
      bool f = false;
      for (const char *v : {"rs0", "rs1", "rs2", "rs"})
        if (h.size() < op->nsrc) {
          const uint64_t x = encField(*e, v, w, &f);
          if (f) h.push_back(unsigned(x));
        }
      if (h.size() < op->nsrc) {
        const uint64_t x = encField(*e, "rd", w, &f);
        if (f) h.insert(h.begin(), unsigned(x));
      }
      std::vector<unsigned> a = g, b = h;
      std::sort(a.begin(), a.end()); a.erase(std::unique(a.begin(), a.end()), a.end());
      std::sort(b.begin(), b.end()); b.erase(std::unique(b.begin(), b.end()), b.end());
      if (h.size() == op->nsrc && a == b) g = h;
    }
    while (g.size() < op->nsrc) g.push_back(g.back());
  }
  ok = g.size() == op->nsrc;
  return g;
}
/// srd's opcode for a selector, or null: 4-15 are unallocated (O-83 took 3).
inline const OpInfo *srdBySel(int64_t sel) {
  for (const OpInfo &o : kOps) if (o.srd_sel >= 0 && o.srd_sel == sel) return &o;
  return nullptr;
}
inline const OpInfo *opByCode(unsigned c) {
  return c >= 1 && c <= kNumOps ? &kOps[c - 1] : nullptr;
}
/// An instruction's decode slots from its row's `slots` (FA-5, TI-836):
/// FET's credit count and DEC's crack read this one helper. MASK_POP takes
/// the record's mask (chwidth.multi's registers, a predicate transfer's
/// predicates), an empty one counting 1; TWO_IF_GUARDED is two under
/// CCV_BAR_RELEASE=1 on a guarded row (C_FENCE then the arrive; TI-839),
/// else one.
inline unsigned slotsOf(const OpInfo *op, const Record &r) {
  switch (op->slots) {
  case kSlotsTwo: return 2;
  case kSlotsMaskPop: {
    const uint32_t m = op->chw == 2 ? r.chwMask() : r.predMask();
    return m ? unsigned(__builtin_popcount(m)) : 1u;
  }
  case kSlotsTwoIfGuarded: return op->guard && barRelease() ? 2u : 1u;
  default: return 1;
  }
}
/// The decode slots a word takes by its encoding alone (FI-18 (a); FET F15
/// (23), DEC D11 (9), D12 (20); EI-15 (2)): one count for FET's charge of a
/// wrong-path word, the DEC stub's fault uops for a word it refuses, and
/// the DEC model's host-wrapper pad. The row is the one FET's predecode
/// finds by the opcode alone (predecodeOfWord, EI-16, FA rev 96), its other
/// fixed bits unread, so a known opcode with a broken upper field (DEC's
/// F-ILLEGAL) still counts its row's slots. slotsOf's rule, the mask read from the
/// encoding's own field (CHWIDTH_MULTI's regmask, a predicate transfer's
/// pmask4); an unknown opcode counts 1. len, if given, is the word's bytes.
inline unsigned slotsOfWord(uint64_t word, unsigned len = 0) {
  if (len && len < 8) word &= (uint64_t(1) << (8 * len)) - 1;
  const OpEnc *e = predecodeOfWord(word);
  if (!e) return 1;
  const OpInfo *op = &kOps[e->opcode - 1];
  if (op->slots != kSlotsMaskPop) return slotsOf(op, Record{});
  const uint64_t w = word & (e->bytes >= 8 ? ~0ull : (1ull << (8 * e->bytes)) - 1);
  uint32_t m = 0;
  if (op->chw == 2) {
    m = uint32_t(encField(*e, "regmask", w)) & 0xffffu;
  } else {
    for (unsigned i = 0; i != e->nopnds; ++i)
      if (e->opnds[i].kind == kOpndPmask4) m = uint32_t(encField(*e, e->opnds[i].field, w)) & 15u;
  }
  return m ? unsigned(__builtin_popcount(m)) : 1u;
}

/// req_id allocation on one hop: the lowest free id below 2^width, where the
/// width is the hop's own (CCV_P_W_REQ_*). Running out is a stall, not a
/// wrap -- a reused id would let a response match the wrong request.
class IdPool {
public:
  /// `cap` narrows the pool below the width when the block holds fewer ids
  /// than its req_id can name (MIU's CCV_MIU_DCU_IDS, 160 inside 8 bits;
  /// MA-34). `cap_env`, if set in the environment, narrows it further for a
  /// coverage run: the exhaustion path a wider hop no longer reaches
  /// (CCV_MIU_DCU_IDS=16; MA-6 widened MIU -> DCU to 64 ids).
  explicit IdPool(unsigned chan, const char *cap_env = nullptr, unsigned cap = 0)
      : n_(1u << field(chan, "req_id").width) {
    if (cap >= 1 && cap < n_) n_ = cap;
    if (const char *v = cap_env ? std::getenv(cap_env) : nullptr; v && *v) {
      const unsigned c = unsigned(std::strtoul(v, nullptr, 10));
      if (c >= 1 && c < n_) n_ = c;
    }
  }
  bool any() const { return used_.size() < n_; }
  unsigned take() {
    unsigned i = 0;
    while (used_.count(i)) ++i;
    used_.insert(i);
    return i;
  }
  bool release(unsigned i) { return used_.erase(i) != 0; }
  bool empty() const { return used_.empty(); }
  unsigned cap() const { return n_; }                       ///< ids it may hold
  unsigned inUse() const { return unsigned(used_.size()); } ///< ids out now
private:
  unsigned n_;
  std::set<unsigned> used_;
};

inline uint64_t instrUid(uint64_t seq) { return makeUid(IdClass::kInstr, uint32_t(seq)); }
inline uint32_t g_unowned_txn = 0;   ///< sequence for transactions no instruction owns

/// RAU's admissions as the trace sideband carries them (EV_RAU_ADMIT: grid
/// tag, ctaid, CTA slot; WA-26 (4), TI-691 (4)): the harness's own record,
/// CTA slot -> (grid tag, ctaid), whichever RAU emits it. Each allocation
/// that binds a context is checked against it (Stub::bindOnAlloc).
inline std::map<uint32_t, std::pair<uint32_t, uint32_t>> &admitLog() {
  static std::map<uint32_t, std::pair<uint32_t, uint32_t>> m;
  return m;
}

inline void emit(uint64_t now, uint64_t uid, EventId id, Unit u, uint32_t a = 0,
          uint32_t b = 0, uint32_t c = 0) {
  if (id == EV_RAU_ADMIT) admitLog()[c] = {a, b};
  traceWriter().emit(now, uid, id, uint16_t(u), a, b, c);
}

// ---- the stub base --------------------------------------------------------------

class Stub : public Block {
public:
  Stub(int inst, Kernel &k) : Block(inst), k_(k) {}

  void cycle(uint64_t now) final {
    if (!built_) build();
    now_ = now;
    for (const In &i : ins) i.rx->cycle(now);
    killIn();
    work();
    killOut();
    // Every sender is clocked exactly once a cycle, launching or not.
    for (size_t j = 0; j != outs.size(); ++j) {
      Pend &p = pend_[j];
      outs[j].tx->cycle(p.go, p.msg, p.tid, p.exempt);
      if (p.go) logLaunch(uint16_t(outs[j].ci->chan), p.msg, p.tid);
      if (p.go && outs[j].ci->chan == ch().rau_ooe) bindOnAlloc(p.msg);
      p.go = p.exempt = false;
    }
    if (busy() || kill_pending_) ++k_.busy;
    // A message left in a receiver is one this stub does not handle. The
    // bank's response_within_n will report it; say which, once. A channel
    // the stub holds back on purpose (holdsBack) is its credit backpressure,
    // bounded by that same check, not a message it cannot handle.
    for (const In &i : ins)
      if (!i.rx->empty() && !holds_.count(i.ci->chan) && unhandled_.insert(i.ci->chan).second)
        k_.fail("%s: nothing consumes %s", kind(), kChans[i.ci->chan].name);
  }

  /// The end-of-run hook (FI-25), for a block's own end-of-run checks:
  /// what must hold once the kernel has drained (credits home, nothing in
  /// flight). Under --break at-end the first block instance fails here,
  /// the control that the hook runs, once, before the KERNEL line, in
  /// both hosts.
  void runEnded(bool finished) final {
    if (k_.brk == "at-end" && inst() == 0)
      k_.fail("%s: --break at-end: the end-of-run hook ran (finished=%d)", kind(), int(finished));
    atEnd(finished);
  }

protected:
  /// A block's end-of-run check (FI-25); empty by default. `finished`
  /// false means the run stopped at the cycle cap, where little holds.
  virtual void atEnd(bool /*finished*/) {}
  virtual void work() = 0;
  virtual bool busy() const { return false; }
  virtual const char *kind() const = 0;
  /// The kill (V-24; schema kill_valid): a block that owns warp state drops
  /// the killed warps' when the mask arrives, and acks once quiesced -- it
  /// holds nothing for them and has nothing in flight on their behalf.
  /// onKill runs before work() on the mask's cycle; killQuiet is asked
  /// after work() every cycle until it holds. By default a block is quiet
  /// when it is not busy, exact for a context-wide kill (a fatal fault
  /// kills every warp of the context, IS-2), which is the only one yet.
  virtual void onKill(uint32_t /*mask*/, unsigned /*epoch*/) {}
  virtual bool killQuiet(uint32_t /*mask*/) const { return !busy(); }
  /// A kill has come and this block has not yet acked it.
  bool killPending() const { return kill_pending_; }

  bool can(unsigned chan, unsigned slot, unsigned inst = 0) {
    const int j = outIdx(chan, slot, inst);
    return !pend_[j].go && outs[j].tx->canSend();
  }
  /// Under the run's declared credit exemptions (Kernel::credit_exempt;
  /// schema credit_exempt, AR 436, TI-619), a message its channel exempts
  /// goes credit-free here too, so a sender written before the exemption
  /// spends none on it; exempt-any (control (i)) sends every message on
  /// such a channel credit-free, which Sender::badExempt counts.
  void send(unsigned chan, unsigned slot, const Bits &msg, uint64_t tid,
            unsigned inst = 0) {
    const int j = outIdx(chan, slot, inst);
    if (k_.credit_exempt && outs[j].tx->hasExemption() &&
        (outs[j].tx->exempts(msg) || k_.brk == "exempt-any") && !pend_[j].go &&
        outs[j].tx->canSendExempt()) {
      sendExempt(chan, slot, msg, tid, inst);
      return;
    }
    if (pend_[j].go || !outs[j].tx->canSend()) {
      std::fprintf(stderr, "%s: send on %s slot %u without a credit\n", kind(),
                   kChans[chan].name, slot);
      std::abort();
    }
    // slot_fields (OA's response OI-93): a field defined on other slots
    // only is zero here, or a link that drops it there would lose it.
    const ChanDesc &cd = kChans[chan];
    for (unsigned f = 0; f != cd.nfields; ++f) {
      const FieldDesc &fd = cd.fields[f];
      if ((fd.slots >> slot) & 1u) continue;
      for (uint32_t b = 0; b < fd.width; b += 64)
        if (msg.get(fd.lsb + b, fd.width - b < 64 ? fd.width - b : 64)) {
          k_.fail("%s: %s is set on slot %u; it is defined only on slots %#x (slot_fields)",
                  cd.name, fd.name, slot, unsigned(fd.slots));
          break;
        }
    }
    pend_[j] = {true, withCopies(chan, msg), tid, false};
  }
  /// Fanout copies (schema fanout_copies; MA 659, AR-591, TI-948): the
  /// sender's copies of a field, each its own flop in RTL, repeat it bit
  /// for bit, and a copy of valid is 1 on every message. A block never
  /// writes them; send() fills them here, and take() refuses a message
  /// whose copy differs (--break copy-drift flips one, which take refuses).
  Bits withCopies(unsigned chan, const Bits &msg) const {
    const ChanDesc &cd = kChans[chan];
    Bits out = msg;
    bool drifted = false;
    for (unsigned f = 0; f != cd.nfields; ++f) {
      const FieldDesc &fd = cd.fields[f];
      if (fd.copy_of == kCopyNone) continue;
      uint64_t v = fd.copy_of == kCopyOfValid
                       ? 1u : msg.get(cd.fields[fd.copy_of].lsb, fd.width);
      if (!drifted && k_.brk == "copy-drift") { v ^= 1u; drifted = true; }
      out.set(fd.lsb, fd.width, v);
    }
    return out;
  }
  void checkCopies(unsigned chan, const Bits &msg) {
    const ChanDesc &cd = kChans[chan];
    for (unsigned f = 0; f != cd.nfields; ++f) {
      const FieldDesc &fd = cd.fields[f];
      if (fd.copy_of == kCopyNone) continue;
      const uint64_t want = fd.copy_of == kCopyOfValid
                                ? 1u : msg.get(cd.fields[fd.copy_of].lsb, fd.width);
      if (msg.get(fd.lsb, fd.width) != want) {
        k_.fail("%s: fanout copy %s differs from %s", cd.name, fd.name,
                fd.copy_of == kCopyOfValid ? "valid" : cd.fields[fd.copy_of].name);
        return;
      }
    }
  }
  /// Whether a credit-exempt message may go on a slot this cycle: the run's
  /// exemptions are in force, the channel declares one, nothing is pending
  /// and there is no stall. No credit is needed.
  bool canExempt(unsigned chan, unsigned slot, unsigned inst = 0) {
    const int j = outIdx(chan, slot, inst);
    return k_.credit_exempt && !pend_[j].go && outs[j].tx->canSendExempt();
  }
  /// Send `msg` under its channel's declared credit exemption (schema
  /// credit_exempt; AR 436, TI-619): with no credit, spending none. Only
  /// where canExempt() holds; a payload the exemption does not cover is a
  /// check failure here, and is still sent credit-free, so Sender::badExempt
  /// and the checker bank witness it too.
  void sendExempt(unsigned chan, unsigned slot, const Bits &msg, uint64_t tid,
                  unsigned inst = 0) {
    const int j = outIdx(chan, slot, inst);
    if (!canExempt(chan, slot, inst)) {
      std::fprintf(stderr, "%s: credit-exempt send on %s slot %u, which may not take one now "
                   "(exemptions %s, declared %d)\n", kind(), kChans[chan].name, slot,
                   k_.credit_exempt ? "in force" : "not in force",
                   int(outs[j].tx->hasExemption()));
      std::abort();
    }
    if (!outs[j].tx->exempts(msg) && k_.brk != "exempt-any")
      k_.fail("%s: a credit-free send on slot %u of a payload its exemption does not cover",
              kChans[chan].name, slot);
    pend_[j] = {true, withCopies(chan, msg), tid, true};
  }
  /// The credits a slot holds now: a sender that promises a message for a
  /// later cycle (a notice's partner, OA-23) keeps one back for it.
  unsigned credits(unsigned chan, unsigned slot, unsigned inst = 0) {
    return outs[outIdx(chan, slot, inst)].tx->credits();
  }
  /// Every credit of a slot home: each message sent on it has been taken.
  bool allHome(unsigned chan, unsigned slot, unsigned inst = 0) {
    const int j = outIdx(chan, slot, inst);
    return !pend_[j].go && outs[j].tx->credits() == outs[j].tx->depth();
  }
  bool has(unsigned chan, unsigned slot, unsigned inst = 0) {
    return !rx(chan, slot, inst).empty();
  }
  /// Consume the oldest message on a slot, checking its id class.
  Receiver::Msg take(unsigned chan, unsigned slot, unsigned inst = 0) {
    Receiver &r = rx(chan, slot, inst);
    Receiver::Msg m = r.front();
    r.pop();
    ++k_.rx_per_chan[chan];
    const ChanDesc &cd = kChans[chan];
    if (!((cd.id_classes >> unsigned(uidClass(m.tid))) & 1u)) {
      ++k_.class_violations;
      k_.fail("%s carries id class %u, not in its set", cd.name,
              unsigned(uidClass(m.tid)));
    }
    checkCopies(chan, m.payload);
    return m;
  }
  /// A fabric (kFabs) as this block reads it, the value as the cycle
  /// starts: a broadcast's value, or at a gather's end source `from`'s copy
  /// (its index in the fabric's blks).
  uint64_t fabIn(const char *name, unsigned from = 0) const {
    const FabDesc &f = fab(name);
    const bool end = f.end == myType();
    if (f.kind == FabKind::BROADCAST ? !member(f) : !end || from >= f.nblks) {
      std::fprintf(stderr, "%s: reads fabric %s it does not take\n", kind(), name);
      std::abort();
    }
    return fab_cur[f.slot_base + (f.kind == FabKind::GATHER ? from : 0)];
  }
  /// Drive a fabric for the next cycle: a broadcast from its end, or this
  /// block's own copy of a gather. Undriven, it reads 0 next cycle.
  void fabOut(const char *name, uint64_t v) {
    const FabDesc &f = fab(name);
    unsigned at = 0;
    if (f.kind == FabKind::BROADCAST) {
      if (f.end != myType()) at = ~0u;
    } else {
      at = ~0u;
      for (unsigned i = 0; i != f.nblks; ++i)
        if (f.blks[i] == myType()) at = i;
    }
    if (at == ~0u) {
      std::fprintf(stderr, "%s: drives fabric %s it does not\n", kind(), name);
      std::abort();
    }
    fab_nxt[f.slot_base + at] = v & (f.width == 64 ? ~0ull : (1ull << f.width) - 1);
  }
  /// Whether this block takes part in a fabric: a broadcast's reader or a
  /// gather's source.
  bool member(const FabDesc &f) const {
    for (unsigned i = 0; i != f.nblks; ++i)
      if (f.blks[i] == myType()) return true;
    return false;
  }
  static const FabDesc &fab(const char *name) {
    for (const FabDesc &f : kFabs)
      if (!std::strcmp(f.name, name)) return f;
    std::fprintf(stderr, "no fabric %s\n", name);
    std::abort();
  }
  Blk myType() const { return inst() < 0 ? Blk::EXTERNAL : kBlkInsts[inst()].type; }

  /// Every slot and instance of `chan` this block receives returns its
  /// credits in the landing cycle (Receiver::creditAt, CreditAt::Landing;
  /// RI-36 (2), RI-37 (0)): valid at t, credit at t+1, as an RTL receiver's
  /// <ch>_v_q, where take() would credit at t+2. Call it in the first
  /// work(), before any message; take() each message the cycle it lands.
  void creditAtLanding(unsigned chan) {
    for (const In &i : ins)
      if (i.ci->chan == chan) i.rx->creditAt(CreditAt::Landing);
  }
  /// Every slot and instance of `chan` this block receives returns a
  /// message's credit when the block calls release() for it, not on take()
  /// (CreditAt::Release; MA-5, AR rev 345): a memop's credit stands for its
  /// MIU queue entry. Call it in the first work(), before any message.
  void creditAtRelease(unsigned chan) {
    for (const In &i : ins)
      if (i.ci->chan == chan) i.rx->creditAt(CreditAt::Release);
  }
  /// Under creditAtRelease: the resource one taken message held is free.
  void release(unsigned chan, unsigned slot, unsigned inst = 0) { rx(chan, slot, inst).release(); }
  /// Under creditAtRelease: the message just taken on `slot` holds no
  /// credit, by its channel's declared exemption (Receiver::exempt).
  void exempt(unsigned chan, unsigned slot, unsigned inst = 0) { rx(chan, slot, inst).exempt(); }
  /// The oldest message on a slot, left in place.
  const Receiver::Msg &peek(unsigned chan, unsigned slot, unsigned inst = 0) {
    return rx(chan, slot, inst).front();
  }
  /// Messages on `chan` may wait in their receiver while this stub cannot
  /// take them: its credit backpressure, as OOE's decode queue full is
  /// DEC's (OOE doc, Decode queue).
  void holdsBack(unsigned chan) { holds_.insert(chan); }
  /// The oracle record of an instruction's identity. A wrong-path one
  /// (IdClass::kWrong; FI-7, TI-860) has none, by construction: rec()
  /// returns nullptr for it without failing, and a site that must act on it
  /// tests wrongPath() first.
  static bool wrongPath(uint64_t tid) { return uidClass(tid) == IdClass::kWrong; }
  const Record *rec(uint64_t tid, const char *where) {
    if (wrongPath(tid)) return nullptr;
    const Record *r = uidClass(tid) == IdClass::kNone
                          ? nullptr : k_.bySeq(uidSeq(tid));
    if (!r) k_.fail("%s: no oracle record for identity %016llx", where,
                    (unsigned long long)tid);
    return r;
  }

  Kernel &k_;
  uint64_t now_ = 0;

private:
  /// The host's binding of a context to its oracle (WI-26 (1), TI-707),
  /// whichever RAU sends the allocation: its launch and restore-allocate
  /// bind it by the ctaid and warp_in_cta they carry, its free releases it.
  /// Observed as the message goes, for the checks only.
  void bindOnAlloc(const Bits &m) {
    const Ch &c = ch();
    const unsigned w = unsigned(get(m, c.rau_ooe, "warp_id"));
    const unsigned op = unsigned(get(m, c.rau_ooe, "alloc_op"));
    if (op == kAllocLaunch || op == kAllocRestoreAlloc) {
      const uint32_t ctaid = uint32_t(get(m, c.rau_ooe, "ctaid"));
      k_.bindCtx(w, ctaid, uint32_t(get(m, c.rau_ooe, "warp_in_cta")));
      // Keyed by the admission (WA-26 (4)): the CTA slot the context names
      // holds the ctaid RAU's EV_RAU_ADMIT put there.
      const uint32_t cs = uint32_t(get(m, c.rau_ooe, "cta_slot"));
      auto a = admitLog().find(cs);
      if (a == admitLog().end()) {
        k_.fail("host: context %u allocated in CTA slot %u, which no EV_RAU_ADMIT names", w, cs);
      } else if (a->second.second != ctaid) {
        k_.fail("host: context %u allocated for ctaid %u in CTA slot %u, which EV_RAU_ADMIT gave ctaid %u (grid tag %u)",
                w, ctaid, cs, a->second.second, a->second.first);
      } else {
        k_.hit("admit_keyed");
      }
    } else if (op == kAllocFree) {
      k_.unbindCtx(w);
    }
  }
  Receiver &rx(unsigned chan, unsigned slot, unsigned inst) {
    auto it = in_.find({chan, inst, slot});
    if (it == in_.end()) {
      std::fprintf(stderr, "%s: no input %s[%u] slot %u\n", kind(),
                   kChans[chan].name, inst, slot);
      std::abort();
    }
    return *ins[it->second].rx;
  }
  int outIdx(unsigned chan, unsigned slot, unsigned inst) {
    auto it = out_.find({chan, inst, slot});
    if (it == out_.end()) {
      std::fprintf(stderr, "%s: no output %s[%u] slot %u\n", kind(),
                   kChans[chan].name, inst, slot);
      std::abort();
    }
    return it->second;
  }
  void build() {
    for (size_t j = 0; j != outs.size(); ++j)
      out_[{outs[j].ci->chan, outs[j].ci->inst, outs[j].slot}] = int(j);
    for (size_t j = 0; j != ins.size(); ++j)
      in_[{ins[j].ci->chan, ins[j].ci->inst, ins[j].slot}] = int(j);
    pend_.resize(outs.size());
    built_ = true;
  }

  /// The kill broadcast leads its mask by a cycle (schema kill_valid): seen
  /// valid, the next cycle's mask and epoch are the kill's.
  void killIn() {
    if (!member(fab("kill_valid"))) return;
    if (kill_armed_) {
      kill_mask_ = uint32_t(fabIn("kill_warp_mask"));
      kill_epoch_ = unsigned(fabIn("kill_epoch"));
      kill_pending_ = true;
      kill_acking_ = false;
      onKill(kill_mask_, kill_epoch_);
    }
    kill_armed_ = fabIn("kill_valid") != 0;
  }
  /// The ack, a level with its epoch from quiescence until the next kill.
  /// withheld-ack: MIU never acks; stale-ack: FET acks the epoch before.
  void killOut() {
    if (!member(fab("kill_ack"))) return;
    if (kill_pending_ && killQuiet(kill_mask_) && !(k_.brk == "withheld-ack" && myType() == Blk::MIU)) {
      kill_pending_ = false;
      kill_acking_ = true;
    }
    if (kill_acking_) {
      const unsigned stale = k_.brk == "stale-ack" && myType() == Blk::FET ? 1u : 0u;
      fabOut("kill_ack", 1);
      fabOut("kill_ack_epoch", kill_epoch_ - stale);
    }
  }
  bool kill_armed_ = false, kill_pending_ = false, kill_acking_ = false;
  uint32_t kill_mask_ = 0;
  unsigned kill_epoch_ = 0;

  struct Pend { bool go = false; Bits msg; uint64_t tid = 0; bool exempt = false; };
  bool built_ = false;
  std::map<std::tuple<unsigned, unsigned, unsigned>, int> out_, in_;
  std::vector<Pend> pend_;
  std::set<unsigned> unhandled_;
  std::set<unsigned> holds_;          ///< channels held back on purpose (holdsBack)
};

/// A queued outbound message: slot, payload, identity.
struct Q { unsigned slot; Bits msg; uint64_t tid; };
/// RCU's dones on ccv_rcu_ooe_done name no slot when queued, only their class:
/// the RCU-only class's one slot (CCV_DONE_SLOT_RCU), or the pool of the rest
/// (OA's response OI-93). Not slot numbers.
enum : unsigned { kPoolDone = ~0u, kRcuOnlyDone = ~0u - 1 };
/// The class that completes on CCV_DONE_SLOT_RCU: what RCU executes alone at
/// CCV_LAT_RCU (a cross-lane op is RCU's too, but warp-collective).
/// A barrier that carries its release fence is a memop, MIU's to complete.
inline bool rcuOnlyDone(const OpInfo *op) { return inRcu(op->cls) || (isBarrier(op) && !releaseFence(op)); }
/// R's GPR write (RA-16 (a), RA-29 (a); AR's rev 265): one write port, RW,
/// for every class R executes, because each writes at A+2: the RCU-only
/// class (movi, call's link) at CCV_LAT_RCU - 1, and the collectives early,
/// at the same cycle, though their dependants wake at CCV_LAT_COLLECTIVE
/// (V-35 allows it). params' pipe list counts RW once for both
/// (CCV_PRF_GPR_WRITE_PORTS), which holds only while this does. `coll_late`
/// is the control: collectives write at A + CCV_LAT_COLLECTIVE - 1 instead,
/// which the RCU stub must refuse.
constexpr unsigned kRWriteAt = ccv::prov::kLatRcu - 1;
static_assert(kRWriteAt == 2, "R writes at A+2 (RA-29 (a))");
inline unsigned rWriteAt(const OpInfo *op, bool coll_late) {
  return op->cross && coll_late ? ccv::prov::kLatCollective - 1 : kRWriteAt;
}

/// OOE's implementation behind the swap boundary: the S1 stub (ooe.cpp).
std::unique_ptr<Block> makeOoe(int inst, Kernel &k);

} // namespace skel
} // namespace ccv
#endif // CCV_SKEL_STUB_H
