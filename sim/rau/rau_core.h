//===-- rau_core.h - the RAU's cycle-accurate model -----------*- C++ -*-===//
//
// The RAU block as the CCV per-block architecture spec's RAU tab times it
// (docs/design-snapshots/rau-spec.md; the live doc wins), with WA's rulings
// on WI's round-1 questions (register, WA tab, re:WI-2 to re:WI-17): every
// output on the tab's cycle, every input taken the cycle it lands, and the
// idle and wait periods. It is NOT an RTL clone (Daniel, 2026-11-02, for
// the RCU; docs/rau-impl.md section 5): it keeps the state the port timing
// needs, in whatever form is simplest.
//
// The core knows nothing of the skeleton: rau_block.cpp decodes the
// channels into the structs below and packs the outputs back, so the unit
// tests (rau_test.cpp) drive it directly.
//
// THE CYCLE. cycle(t) runs once per cycle in two halves.
//   1. Decide: every output RAU launches in t (its valid flop high in t,
//      the receiver holding the payload at t + CCV_LAT_HOP; WA's A1, A2),
//      computed from registered state as it stands at t's start. No
//      decision reads an input of t (the decision is one flop deep: an
//      input held at t is acted on at t + 1 at the earliest).
//   2. Register: the inputs whose payload RAU holds in t, in the fixed
//      order cfg > grid beat > drained > status > PCA done > SYU ready >
//      MIU ready > zero_done > drain level > kill acks (WA's A4), then the
//      effects of the sends of half 1. What half 2 writes is seen from
//      t + 1.
// Credits: In::credits carries each output channel's credits at t's start.
// A send spends one; a credit returned in t is seen at t + 1.
//===----------------------------------------------------------------------===//
#ifndef CCV_RAU_CORE_H
#define CCV_RAU_CORE_H

#include "ccv_params.h"

#include <array>
#include <cstdint>
#include <deque>
#include <functional>
#include <map>
#include <optional>
#include <string>
#include <vector>

namespace ccv {
namespace rau {

constexpr unsigned kCtx = ccv::kWarpContexts;          ///< 32 warp contexts
constexpr unsigned kTier1 = ccv::kTier1Warps;          ///< 4 tier-1 slots
constexpr unsigned kCtas = ccv::prov::kMaxCta;         ///< 8 CTA slots
constexpr unsigned kGrids = ccv::prov::kGridEntries;   ///< 8 grid entries
constexpr unsigned kPlaces = ccv::kPcaPlaces;          ///< 31 PCA places
constexpr unsigned kBars = ccv::kBarrierEntries;       ///< 64 barrier entries
constexpr unsigned kBarsPerCta = 1u << ccv::kWBarId;   ///< 16, intake's cause 2
constexpr unsigned kGranule = 128;                     ///< SPM granule, bytes
constexpr unsigned kGranules = ccv::kSpmBytes / kGranule;   ///< 1024
constexpr unsigned kLanes = ccv::kWarpLanes;
constexpr unsigned kEpochs = 1u << ccv::prov::kWKillEpoch;
constexpr unsigned kKillers = 8;                       ///< FET DEC OOE RCU MIU SPM SYU PCA
constexpr unsigned kMiuAck = 4;                        ///< MIU's place in that order (I11)
constexpr unsigned kTagNone = 0xff;                    ///< the reserved all-ones tag
constexpr unsigned kSearchCycles = ccv::prov::kRauSearchLen;   ///< admission's fixed search (WA-4; CCV_P_RAU_SEARCH_LEN)
/// The search cycle at which the context and barrier-run finders read the
/// registered maps (WA's C7, C13: WI picks it; both confirmed in cycle 9).
/// CCV_P_RAU_FIND_CYCLE (WI-20 (5); its doc says this meaning, TI-739).
constexpr unsigned kFindCycle = ccv::prov::kRauFindCycle;
static_assert(kFindCycle >= 1 && kFindCycle <= kSearchCycles, "a search cycle");
static_assert(kSpmBytes % kGranule == 0, "SPM is whole granules");
/// The drain bit is read from the last exit's registration + this (WA-24 (7)).
constexpr unsigned kDrainRead = ccv::kLatHop + ccv::kLatDrainSlack;
/// A killed context's MIU ready may still land for the crossing's cycles
/// after the kill ends (TI-700 option 2): CCV_LAT_HOP + link_n + bnd_rx - 1,
/// which TI requires below 9. Within it the ready is dropped, not failed.
constexpr unsigned kKillRaceWindow = 8;
/// PF-57's and PF-58's bars (RAU tab, Admission; S18): beat 0 to the first
/// fet_launch, and a retire to the next admission, zeroing excluded. Each is
/// asserted only where its preconditions hold; the maxima are stats.
constexpr unsigned kPf57Cycles = 40, kPf58Cycles = 64;

// ---- codes the channels carry -------------------------------------------------

enum : unsigned { kOpFree = 0, kOpLaunch = 1, kOpRestoreAlloc = 2, kOpRestoreActivate = 3 };
enum : unsigned { kSyuFree = 0, kSyuAlloc = 1, kSyuDemote = 2, kSyuRestore = 3 };
enum : unsigned { kEvtAccepted = 0, kEvtDone = 1, kEvtError = 2, kEvtKilled = 3 };
enum : unsigned { kCauseHost = 0, kCauseFault = 1, kCauseMachine = 2 };   ///< on killed
enum : unsigned { kErrT = 0, kErrSpm = 1, kErrBar = 2, kErrTag = 3, kErrAsid = 4 };
/// The machine check's origin in the sticky kill status (WA's I11).
enum : unsigned { kMcNone = 0, kMcCru = 1, kMcWatchdog = 2, kMcPcaUe = 3 };

// ---- inputs: the payloads RAU holds this cycle ---------------------------------

struct Cfg {   ///< ccv_cru_rau_cfg: a full image, latched whole
  unsigned demotion_threshold = 0, progress_threshold = 0, asid = 0, kill_grid = 0;
  bool launch_enable = false, kill_req = false;
};
struct Beat {   ///< ccv_cru_rau_grid
  unsigned idx = 0;
  bool last = false;
  uint64_t data = 0;
};
struct Drained {   ///< ccv_ooe_rau_drained
  unsigned warp = 0;
  bool refused = false, arch_state_ready = false, pc_kept = false;
  uint64_t resume_pc = 0;   ///< check-only (WA-22 (9))
};
struct Status {   ///< ccv_ooe_rau_status
  unsigned warp = 0, retired = 0, memops_out = 0;
  bool fault_taken = false, stalled = false, mlc_miss_seen = false, exited = false;
  bool waiting = false;   ///< PF-63/64: with stalled, the WAIT demotion trigger (TI-802)
  bool woken = false;     ///< RAU's own: a wake landed with this wait trigger (RAU tab rev 182)
};
struct MigDone {   ///< ccv_pca_rau_mig_done
  unsigned warp = 0, direction = 0;
  bool ue = false;
};

/// The output channels, for credits and for the sends.
enum Chan : unsigned {
  kChOoeAlloc, kChOoeDemote, kChFetLaunch, kChMiuCta, kChSyuAlloc, kChRcuMig, kChFetMig,
  kChPcaMig, kChGridEvt, kChSpmZero, kNumChans
};
const char *chanName(unsigned c);

struct In {
  std::optional<Cfg> cfg;
  std::optional<Beat> beat;
  std::optional<Drained> drained;
  std::optional<Status> status;
  std::optional<MigDone> mig_done;
  std::optional<unsigned> syu_ready, miu_ready;
  /// PF-63/64 (RAU tab rev 182-183; TI-802): the two broadcast wakes, a
  /// context id each, ORed with SYU's ready into the warp's event ready.
  std::optional<unsigned> twake, mwake;
  std::optional<unsigned> zero_done;   ///< spm_base, bytes
  unsigned drain_level = 0xff;         ///< ccv_miu_rau_drain, a bit per CTA slot
  /// The kill acks as RAU reads them this cycle: a level and its epoch per
  /// receiver, in the gather's order (FET DEC OOE RCU MIU SPM SYU PCA).
  std::array<bool, kKillers> ack{};
  std::array<unsigned, kKillers> ack_epoch{};
  std::array<unsigned, kNumChans> credits{};   ///< at the cycle's start
  /// WI-130 pricing (WA rev 273 (B)): a held send leaves on ooe_alloc /
  /// syu_alloc this cycle, so a send with no hold may not leave beside it.
  bool busy_ao = false, busy_sy = false;
};

// ---- outputs: what RAU launches this cycle -----------------------------------

struct Alloc {   ///< ccv_rau_ooe_alloc (fields an op does not use are zero, L1)
  unsigned op = 0, warp = 0, tier1 = 0, ctaid = 0, warp_in_cta = 0, barrier_count = 0, cta_slot = 0;
};
struct FetLaunch {
  unsigned warp = 0, tier1 = 0, asid = 0, cta_slot = 0;
  uint64_t start_pc = 0, code_lo = 0, code_hi = 0;
  uint32_t live_mask = 0;
};
struct MiuCta {
  unsigned cta_slot = 0, spm_base = 0, spm_limit = 0;   ///< bytes, both ends included
  uint64_t launch_block = 0, const_base = 0, const_limit = 0, local_base = 0;
};
struct SyuAlloc {
  unsigned op = 0, cta_slot = 0, barrier_base = 0, barrier_count = 0, warp = 0, last_lanes = 0;
  uint32_t warp_mask = 0;
};
struct Mig {   ///< the three commands, sent together
  unsigned warp = 0, tier1 = 0, direction = 0, place = 0;
  unsigned asid = 0;                     ///< direction 1: cfg's asid (TI-887)
  uint64_t code_lo = 0, code_hi = 0;     ///< direction 1: the grid's code image, first and last byte
};
struct GridEvt {
  unsigned evt = 0, tag = 0, cause = 0;
};
struct SpmZero {
  unsigned base = 0, limit = 0;   ///< bytes, both ends included
};
struct KillOut {   ///< the kill fabric as RAU drives it this cycle
  bool valid = false;
  uint32_t mask = 0;
  unsigned epoch = 0;
};

struct Out {
  std::optional<Alloc> alloc;
  std::optional<unsigned> demote;   ///< ccv_rau_ooe_demote's warp_id (squash_to_retirement 1)
  std::optional<FetLaunch> fet_launch;
  std::optional<MiuCta> miu_cta;
  std::optional<SyuAlloc> syu;
  std::optional<Mig> mig;
  std::optional<GridEvt> grid_evt;
  std::optional<SpmZero> spm_zero;
  KillOut kill;
  /// ccv_rau_dcu_clr (PF-64, RAU tab): the contexts that went FREE this
  /// cycle, seen by DCU the cycle after; all ones at a machine check's end.
  uint32_t dcu_clr = 0;
  /// An admission (the trace sideband's EV_RAU_ADMIT, TI-691 (4), WA's N2):
  /// one per warp, keyed by grid tag, ctaid and warp_in_cta, with its context.
  struct Admit { unsigned tag, ctaid, warp_in_cta, ctx, cta_slot; };
  std::vector<Admit> admits;
};

// ---- knobs ------------------------------------------------------------------

struct Knobs {
  std::string demote = "occmo3";   ///< CCV_RAU_DEMOTE: occmo3, mlc, fallback, at:<c>, off
  bool evict_rule = false;         ///< CCV_RAU_RULE=evict: no occmo3
  bool swap_mode = false;          ///< CCV_RAU_MODE=swap
  bool restore = true;             ///< CCV_RAU_RESTORE
  bool provisional = false;        ///< CCV_RAU_READY=0
  /// MI-95's stopgap: MIU's unowed readies (WA-24 (e); one per bulk discard
  /// without a demotion) are dropped into ready_unowed_stopgap, not failed,
  /// until MI counts demotions only (WA, re WI rev 19; MA 380).
  bool miu_strays = true;
  unsigned P = ccv::prov::kProgressThreshold;   ///< CCV_RAU_P: progress_threshold's reset
  unsigned mig_max = ccv::kRauMigMax;   ///< CCV_RAU_MIG_MAX (params, TI-784; = CCV_TIER1_WARPS); the env knob may only lower it
  bool concurrent = true;          ///< CCV_RAU_CONCURRENT
  std::string slot_order = "age";      ///< CCV_RAU_SLOT_ORDER: age (the RTL's, WA-3; default re:TI-771), launch, restore
  unsigned places = kPlaces;       ///< CCV_RAU_PLACES
  unsigned kill_limit = ccv::prov::kRauKillLimit;               ///< CCV_RAU_KILL_LIMIT_OVR
  unsigned demotion_threshold = ccv::prov::kDemotionThreshold;  ///< CCV_RAU_DEMOTION_THRESHOLD
  bool fallback = true;            ///< CCV_RAU_FALLBACK
  /// CSR BRINGUP (0x34), bring-up (WA-20 (12), AR 479; rau_kill's register, reset 0):
  /// bit 0 demote off, bit 1 restore off. rau_ctx ANDs it into every
  /// demotion and restore start, the fallback's included (WA, re:WI-61 Q4).
  unsigned bringup = 0;            ///< CCV_RAU_BRINGUP
  /// WI-61 Q3(a), open (X3): the cycles from an admission's success to its
  /// contexts' join, unexited count and launch candidacy. 0: at the success
  /// (as ruled before); 1: at rau_ctx's capture (adm_ld, Q1); 2: the
  /// reservation at t + 2 (X2). The free map takes them at the success.
  unsigned admit_join = 3;         ///< CCV_RAU_ADMIT_JOIN: a join's extra cycles (1: rau_admit's mask copy through t+2, re:WI-62;
                                   ///< 3: the RTL's table (WI-130): adm_v after the search's last cycle, the X2 capture, the row write)
  /// WI-130 (the RTL's stage table, pricing only): an exited warp's free is
  /// decided this many cycles after its exit status is seen (rau_ctx's row
  /// update before afr), and a retiring CTA's syu_alloc free this many after
  /// the retire (esyv_q after hfr_q). 0 is the model as ruled.
  unsigned free_lat = 1;           ///< CCV_RAU_FREE_LAT
  unsigned syu_free_lat = 1;       ///< CCV_RAU_SYU_FREE_LAT
  /// WI-130: a CTA's drain reaches its spm_zero and its grid's done or
  /// killed this many cycles later (the retire chain, +3 in the SV-hosted vadd).
  unsigned retire_lat = 2;         ///< CCV_RAU_RETIRE_LAT (2: table A', WA rev 276, rau_admit's drain capture removed; was 3)
  /// WI-130 pricing, WA rev 273: the pick bypass (stage 1 reads a context in
  /// its join cycle, the admission's row write: launch +3, not +4).
  unsigned pick_bypass = 1;        ///< CCV_RAU_PICK_BYPASS
  /// WA rev 273 (B1): the restore-activate's ooe_alloc leaves at its decision,
  /// with its syu_alloc restore, not AOV_LAT cycles on (CCV_RAU_ACT_LEAD).
  bool act_lead = false;
  /// WA rev 273 (B2): syu_alloc's restore (op 3) / demote (op 2) wait this
  /// many cycles, to the cycle of their pair (CCV_RAU_SYU_ACT_LAT, _DM_LAT).
  unsigned syu_act_lat = 1, syu_dm_lat = 1;   ///< A' with B2d (WA rev 277): 1 each
  bool self_zero = false;          ///< CCV_RAU_SELF_ZERO: answer its own zeros
  /// re:PI-24 (WA rev 174, RAU tab rev 184): a restore-allocate waits until
  /// the trio's wake level is this many cycles old (CCV_WAKE_LAT - 1), so its
  /// direction-1 valid at t + 1 trails the rise by CCV_WAKE_LAT.
  /// CCV_RAU_MIG_WAKE_LEAD may only lower it, and a lowered lead is a negative
  /// control only (WA re:WI-121 (2)): it breaks the sender's CCV_WAKE_LAT
  /// contract, so wakeCheck and ccv_common_chk_wake must fail it. The RTL
  /// builds only the default.
  unsigned mig_wake_lead = ccv::kWakeLat - 1;
  /// WI-65 G4 (a measurement, not a policy): the cycles a decision's view
  /// lags its registered state. A change that enables a decision (a ready
  /// join, a pending free, activate or bind, a tier-1 slot's release, the
  /// fallback's reservation, a trigger) is seen this many cycles late; one
  /// that disables it (a slot taken, a context picked, a kill) at once, as
  /// the RTL's in-flight masks would. 0 is the model as ruled.
  unsigned decision_lat = 0;       ///< CCV_RAU_DECISION_LAT
  /// WA re:WI-95 (a) (a measurement, not a policy): the fallback's
  /// reservation is seen this many cycles later than the demote's, as when
  /// fbr/fbrt/fbrw load from a registered decision. Its slot is masked from
  /// the other pickers at once (the registered victim's mask in the gap).
  unsigned fb_resv_lat = 1;        ///< CCV_RAU_FB_RESV_LAT (WA re:WI-98: 1, the RTL's registered reservation)
  unsigned fb_resv_clr_lat = 1;    ///< CCV_RAU_FB_RESV_CLR_LAT (WA re:WI-99 P1: 1, the RTL's registered clear; a set wins)
  /// WA rev 143 (WI-65 (8) (ii)): each alloc kind's grant is its want and
  /// no higher kind's want on a shared channel, one level (not the chain of
  /// taken flags with a second credit). Off: the model as ruled before D.
  bool grant_static = false;       ///< CCV_RAU_GRANT_STATIC
  /// WA rev 145 (re:WI-65 (10) (2)): the slot pick over two cycles. Stage 1
  /// registers each kind's candidate (queue, park, provisional, the fallback's
  /// waiter) and a free tier-1 slot from state alone, never last cycle's
  /// candidates (the in-flight mask covers the extra cycle); stage 2, the next
  /// cycle, applies the credits, caps and order to them, and loses the cycle
  /// when its winner went stale. 1 is the pick in one cycle.
  unsigned pick_stages = 2;        ///< CCV_RAU_PICK_STAGES (2: the RTL's two-stage pick, c1q then hpkd; WI-130)
  unsigned fb_view = 1;            ///< CCV_RAU_FB_VIEW: the fallback's order, 1 = 77b (the view less those in flight), 2 = step 77 (the view alone; a pricing comparison)
  unsigned self_zero_row = 128;    ///< bytes a row, at a row a cycle (J5)
  std::string brk;                 ///< CCV_BREAK, the negative controls
};

/// Every coverage bin the core can hit, in name order: rau-test fails a hit
/// of a name not here, and names each one no unit test reaches (WI-19).
inline constexpr const char *kBins[] = {
    "admit_abort_enable", "admit_abort_kill", "admit_hold_head", "admit_hold_kill_req", "admit_wait_bar", "admit_wait_bar_frag",
    "admit_wait_cta", "admit_wait_ctx", "admit_wait_dirty", "admit_wait_spm", "admit_wait_spm_frag",
    "barrier_exempt_P", "cta_wider_than_tier1", "decline_P", "decline_cmd_credit", "decline_kill",
    "decline_occmo3", "demote", "demote_no_place", "demote_spare", "dir0_slip", "drain_wait",
    "fallback_fire", "fallback_waiter_slot", "fault_under_mc", "grid_done", "grid_evt_credit_wait",
    "grid_zero_ctas", "kill", "kill_host_partial", "kill_host_stale", "kill_machine_check",
    "kill_mid_migration", "kill_pca_ue", "kill_stale_ack", "kill_watchdog", "launch_credit_wait", "wake_lapsed", "wake_lead_wait",
    "wait_demoted", "wait_no_competitor", "wait_p_declined", "wake_dropped", "wake_with_trigger", "dcu_clr_sent",
    "launch_error_T", "launch_error_asid", "launch_error_bar", "launch_error_spm",
    "launch_error_tag", "mc_skips_drain", "occmo3_by_count", "occmo3_by_occupancy",
    "occmo3_declined", "parked", "pc_kept_launch", "pc_kept_restore", "pca_done_in_kill_race",
    "prov_demote", "provisional", "rau_mig_cap", "rau_mig_overlap", "ready", "ready_after_kill_ack",
    "ready_dropped", "ready_in_kill", "ready_in_kill_owed", "ready_join_multi", "ready_on_parking", "ready_stale", "ready_unowed_stopgap", "refused",
    "restored", "slot_age_restore", "slot_launch_first", "slot_refill_parked", "slot_restore_first",
    "syu_alloc_delayed", "syu_ready", "trigger_stale", "zero_credit_wait", "zero_queued_2",
};

/// What the core reports to its host: failures, coverage bins, stats.
struct Hooks {
  std::function<void(const std::string &)> fail = [](const std::string &) {};
  std::function<void(const char *)> hit = [](const char *) {};
  /// Trace notes (admit, launch, demote, parked, restored, exit, free, kill, ...).
  std::function<void(const char *, unsigned)> note;
  /// Each drained RAU takes, for the host's check-only resume_pc compare (WA-22 (9)).
  std::function<void(const Drained &)> drained;
};

// ---- the core ----------------------------------------------------------------

class Core {
public:
  Core(const Knobs &k, Hooks h);
  Out cycle(const In &in);
  bool busy() const;
  /// At the run's end: a context held, a grid not done, a place or a
  /// barrier entry not returned (the tab's end-of-run refusals).
  void finish();
  /// The result file's rau.<name> statistics (WA's J4).
  std::map<std::string, uint64_t> stats() const;
  uint64_t now() const { return now_; }
  /// For the host's kill bookkeeping (rau_block.cpp): a kill is running,
  /// its kind (kCauseHost, kCauseFault, kCauseMachine), and the machine
  /// check has left the core dead.
  bool killActive() const { return killing(); }
  unsigned killKind() const { return kill_kind_; }
  bool isDead() const { return dead_; }
  /// The ready order, oldest first (rau-test's join-order check only).
  std::vector<unsigned> readyOrder() const { return {ready_.begin(), ready_.end()}; }

  // ---- state, as the tab's Structures names it ----
  enum class W : uint8_t { Free, Queued, Active, Demoting, DemotingExited, Parking, Parked, Restoring };
  enum class S : uint8_t { Free, Live, Retiring, Zeroing };
  enum class G : uint8_t { Free, Accepted, Launching, Draining };
  static const char *name(W w);

  struct Context {
    W st = W::Free;
    unsigned tier1 = 0, cta = 0, wic = 0, place = 0;
    bool ready_miu = false, ready_syu = false, restored = false;
    bool provisional = false;          ///< restored before its ready (CCV_RAU_READY=0)
    // one pending op a context (Output arbitration)
    bool free_pend = false;            ///< ooe_alloc free: an exit's, or PARKING's
    bool activate_pend = false;        ///< restore-activate + syu_alloc restore
    bool bind_pend = false;            ///< a normal drained: bind the place next cycle
    bool dir0_pend = false;            ///< the direction-0 trio waits
    bool adm_pend = false;             ///< admitted, not yet joined (Knobs::admit_join)
    uint64_t adm_at = 0;               ///< its admission's cycle
    uint64_t exit_at = 0;              ///< the exit's registration (H2)
    uint64_t demote_at = 0;            ///< the demote send (F7's proxy)
  };
  struct Slot {   ///< a CTA slot
    S st = S::Free;
    unsigned grid = 0, ctaid = 0;
    unsigned spm_base = 0, spm_limit = 0;   ///< granules; limit exclusive; empty: base == limit
    unsigned bar_base = 0, bar_count = 0, warps = 0, warps_left = 0;
    uint32_t mask = 0;                       ///< its contexts
    bool cfg_pend = false, cfg_sent = false; ///< miu_cta + syu_alloc alloc
    bool syu_free_pend = false;
    uint64_t syu_free_vis = 0;               ///< Knobs::syu_free_lat: the cycle the free may be decided
    unsigned dealt = 0;                      ///< admit-per-warp: contexts dealt so far
    bool zero_pend = false;
    uint64_t zero_vis = 0;                   ///< Knobs::retire_lat: the cycle its spm_zero may be decided
    bool drained = false;
    bool fresh = false;                      ///< a drain freed it this cycle: no search picks it yet (rau_admit's spf)
    uint64_t last_exit = 0;                  ///< drain read from here + kDrainRead
    bool drain_waited = false;
    bool delayed = false;                    ///< syu_alloc_delayed hit once
    uint32_t younger = 0;                    ///< the age matrix's row: slots admitted after it (C15)
  };
  struct Grid {
    G st = G::Free;
    unsigned tag = 0, T = 0, bar_count = 0, granules = 0, ctas_live = 0;
    uint32_t cta_count = 0, next_ctaid = 0;
    uint32_t first_ctaid = 0;   ///< beat 1 [63:32]: the CTAs are first_ctaid .. first_ctaid + count - 1 (WA, re WI-26 (2))
    uint64_t pc = 0, code_lo = 0, code_hi = 0, launch_block = 0, const_base = 0,
             const_limit = 0, local_base = 0;
    bool accepted_sent = false;
    bool done_pend = false, killed_pend = false;
    uint64_t evt_vis = 0;                    ///< Knobs::retire_lat: the cycle a drain's done or killed may be snapshotted
    unsigned kill_cause = 0;
    bool kill_cause_set = false;   ///< a kill took it: killed replaces done
    bool in_kill = false;          ///< its kill still waits for acks
    unsigned warps() const { return (T + kLanes - 1) / kLanes; }
  };

private:
  // decide half
  void decide(const In &in, Out &o);
  void decideKill(Out &o);
  void decideGridEvt(const In &in, Out &o);
  void decideZero(const In &in, Out &o);
  bool tryDemote(unsigned w, unsigned kind, const Status *s, const In &in, Out &o);
  bool decideDemote(const In &in, Out &o);
  bool decideAt(const In &in, Out &o);
  void decideAlloc(const In &in, Out &o);
  void decideSlot(const In &in, Out &o);
  void pickStage1();
  bool pickStateOk(unsigned w, int kind) const;
  void decideMig(const In &in, Out &o);
  void decideFallback(const In &in, Out &o);
  int firstWaiter() const;
  void fallbackCount();
  void grantCheck(const Out &o, bool ao, bool sy, const In &in, const char *what);
  void sendFree(unsigned w);
  void sendActivate(unsigned w);
  void sendAdmission(unsigned s, Out &o);
  void search(Out &o);
  void stepSearch(unsigned j, unsigned gi, Out &o);
  void admit(unsigned s, unsigned gi, uint32_t m, Out &o);
  void dealWarp(Out &o);
  // register half
  void takeCfg(const Cfg &c);
  void takeBeat(const Beat &b);
  void takeDrained(const Drained &d);
  void takeStatus(const Status &s);
  void takeMigDone(const MigDone &m);
  void takeReady(unsigned w, bool syu);
  void takeWake(unsigned w, bool timed);
  void takeZeroDone(unsigned base);
  void takeDrain(unsigned level);
  void takeAcks(const In &in);
  void selfZero();
  void latchFault(unsigned w);
  void requestMc(unsigned origin);
  void startPending();
  void endGridKill(unsigned e);
  // helpers
  void fail(const char *fmt, ...);
  bool killing() const { return kill_st_ != KillSt::None; }
  bool inKill(unsigned w) const { return killing() && ((kill_mask_ >> w) & 1u); }
  /// rau_ctx's view: kend's cycle, the one after the last ack's latch, still
  /// counts as a kill for every rau_ctx decision and input (WA, re:WI-61
  /// Q3(b)); its frees land at that cycle's end. kend-unmasked: not.
  /// CSR BRINGUP (0x34) (Knobs::bringup); ignore-bringup: not read.
  bool demoteOn() const { return !(k_.bringup & 1u) || k_.brk == "ignore-bringup"; }
  bool restoreOn() const { return k_.restore && (!(k_.bringup & 2u) || k_.brk == "ignore-bringup"); }
  bool ctxKill() const { return killing() || (kend_now_ && k_.brk != "kend-unmasked"); }
  bool ctxInKill(unsigned w) const {
    return inKill(w) || (kend_now_ && k_.brk != "kend-unmasked" && ((kend_mask_ >> w) & 1u));
  }
  bool occupied(unsigned t) const { return t1_valid_ & (1u << t); }
  unsigned rank(unsigned w) const;
  bool olderSlot(unsigned a, unsigned b) const { return (slots_[a].younger >> b) & 1u; }
  bool before(unsigned a, unsigned b) const;   ///< the free-slot order's key
  bool isReady(unsigned w) const { return ctx_[w].ready_miu && ctx_[w].ready_syu; }
  void readyJoin(unsigned w);
  void flushJoins();
  void countDecline(const char *s) {
    if (k_.brk == "decline-same-cycle") ++stat_[s];
    else ++decl_pend_[s];
  }
  void readyLeave(unsigned w);
  void freeContext(unsigned w);
  void retire(unsigned s);
  void releaseTier1(unsigned w);
  void startKill(unsigned kind, uint32_t mask, uint32_t host_grids);
  void endKill();
  void endKillFree();
  /// A resource-free event (C8): sets the flag, and releases a failed search.
  void resourceFree() {
    res_free_ = true;
    search_failed_ = false;
  }
  uint32_t liveMask() const;
  uint32_t reserveCut() const;
  uint32_t gridMask(unsigned g) const;
  void checkInvariants(const In &in);
  void checkPcaGuarantees(const Out &o);   ///< PI-7 (3): what PCA's formal assumes of RAU
  unsigned freePlaces() const;
  unsigned barrierRun(unsigned n, uint64_t map) const;
  bool spmFits(unsigned base, unsigned g) const;
  uint32_t lowestFree(unsigned n) const;

  Knobs k_;
  Hooks h_;
  uint64_t now_ = 0;
  // the decide half's send effects, applied before the register half; and
  // what waits for the register half (an admission's success)
  std::vector<std::function<void()>> post_;
  std::vector<std::function<void(Out &)>> late_;
  int demoted_now_ = -1;                ///< the warp demoted this cycle (G1)
  uint32_t freed_now_ = 0;              ///< contexts gone FREE this cycle (rau_dcu_clr)
  bool mc_freed_ = false;               ///< a machine check's end this cycle: clear all
  uint32_t live_at_start_ = 0;          ///< re:WI-125 (2): contexts not FREE at the cycle's start
  bool mc_end_obs_ = false;             ///< re:WI-125 (2): kend of a machine check this cycle
  uint32_t freed_prev_ = 0;             ///< dcu-clr-late: the cycle before's record
  uint32_t at_set_ = 0;                 ///< CCV_RAU_DEMOTE=at: warps still to demote
  uint64_t t_open_ = ~uint64_t(0);      ///< the first launch's cycle (CCV_RAU_DEMOTE=at:)
  uint32_t latched_stale_ = 0;          ///< latch-stale-ready (a negative control)
  /// MIU readies owed to a context for its provisional restores: MIU sends
  /// exactly one ready per demotion, and a warp restored before it arrives
  /// still gets it (MA's answer to WI-24 U3). One is dropped (ready_stale)
  /// before any later ready counts; cleared when a kill of the context ends.
  uint8_t ready_owed_[kCtx] = {};
  uint64_t killed_until_[kCtx] = {};   ///< the kill race's end, a context's (kKillRaceWindow)
  int fault_now_ = -1;                  ///< a fault_taken registered this cycle
  uint32_t t1_demoted_ = 0;             ///< tier-1 slots a PARKING free vacated

  std::array<Context, kCtx> ctx_{};
  std::array<Slot, kCtas> slots_{};
  std::array<Grid, kGrids> grids_{};
  // tier-1 map
  uint32_t t1_valid_ = 0;
  std::array<unsigned, kTier1> t1_ctx_{};
  std::array<int, kTier1> t1_rank_{};   ///< -1: unranked (RESTORING)
  // the grid order: accepted grids with CTAs left, in accept order
  std::deque<unsigned> order_;
  // staging, in a free entry (WA's M3)
  bool staging_ = false;
  unsigned stage_entry_ = 0, stage_beats_ = 0;
  Grid stage_{};
  unsigned stage_asid_ = 0, stage_tag_ = kTagNone;
  bool stage_killed_ = false;
  unsigned stage_kill_cause_ = 0;
  // intake's result: decided at the last beat (intake_next_), its event and
  // entry write the cycle after (intake_evt_, intake_write_; B2, PF-57)
  struct IntakeEvt { bool valid = false; GridEvt e; unsigned entry = ~0u; };
  IntakeEvt intake_next_{}, intake_evt_{}, intake_wait_mc_{};
  // The machine-check wait's release: the kill's end (1), then its next
  // cycle's end moves the event to intake_next_ (2), the RTL's release
  // through its event-valid flop.
  unsigned mc_rel_ = 0;
  // grid_evt's ready snapshot (decideGridEvt): the entries whose done or
  // killed the cycle before decided, sent from this cycle, with their kind
  // and cause as of that cycle; empty when a kill started or ended at the
  // end of the cycle before that (kedge_prev_).
  uint32_t gev_rdy_ = 0, gev_kill_ = 0;
  unsigned gev_cause_[kGrids] = {};
  bool kedge_now_ = false, kedge_prev_ = false;
  Grid intake_grid_{};
  bool intake_write_ = false;
  // The table as the cycle's sends find it, the intake write in and the
  // sends' frees not yet: what the last beat's tag check reads, as
  // rau_intake's table does.
  struct Seen { bool live = false, kset = false; unsigned tag = 0; };
  std::array<Seen, kGrids> seen_{};
  // places
  uint32_t place_free_ = 0;
  unsigned place_reserved_ = 0;
  // barrier map, bit set = free
  uint64_t bar_free_ = ~0ull;
  // counts
  unsigned migs_ = 0, unexited_ = 0;
  struct AdmJoin { uint32_t mask; uint64_t due; };
  std::vector<AdmJoin> adm_joins_;   ///< Knobs::admit_join's pending joins
  // the last status, registered; a trigger valid for the cycle after (E8)
  std::optional<Status> trig_;
  // CCV_RAU_DECISION_LAT: when each enabling change is seen (WI-65 G4)
  std::array<uint64_t, kCtx> vis_{};
  std::array<uint64_t, kTier1> t1vis_{};
  uint64_t fbvis_ = 0;
  std::deque<std::pair<uint64_t, Status>> trigq_;
  uint64_t lat() const { return now_ + 1 + k_.decision_lat; }
  bool seen(uint64_t at) const { return now_ >= at; }
  // cfg's latched image
  Cfg cfg_{};
  bool cfg_seen_ = false;
  unsigned P_ = 0, demotion_threshold_ = 0;
  // the ready order: ready QUEUED and PARKED warps, in the order they became ready
  std::deque<unsigned> ready_;
  uint32_t join_now_ = 0;   ///< this cycle's joins, appended lowest context first (flushJoins)
  std::map<std::string, uint64_t> decl_pend_;   ///< declines decided this cycle, counted next
  // the fallback
  unsigned fb_count_ = 0;
  bool fb_fired_ = false;
  int fb_waiter_ = -1;                  ///< the first waiter the count runs for
  uint32_t fb_rdy_v_ = 0, fb_isq_v_ = 0;   ///< the order as the view shows it: the ready and queued masks at the last cycle's count (option D)
  uint32_t fb_batch_ = 0;               ///< the fallback's batch (WA re:WI-65 (16)): the waiters present when it began, less those served or gone
  bool fb_resv_ = false;                ///< the victim's slot, reserved (K4)
  bool fb_resv_clr_ = false;            ///< the reserved waiter took its slot: fb_resv_ clears a cycle on
  unsigned fb_resv_t1_ = 0, fb_resv_waiter_ = 0;
  /// Knobs::pick_stages == 2: stage 1's registered candidates (-1: none).
  struct PickCand { int q = -1, p = -1, o = -1, r = -1, slot = -1, rslot = -1; };
  PickCand cand_;
  // admission
  unsigned search_ = 0;                 ///< 0 idle, else the search cycle 1..9
  bool res_free_ = false;               ///< a resource-free event since the search began (C8)
  bool search_failed_ = false;          ///< waiting for a resource-free event
  unsigned search_grid_ = 0;
  uint32_t found_ctx_ = 0;
  int found_bar_ = -1, found_spm_ = -1;
  // The RTL's start holds and release timing (WI-52 K1, WI-53 (1), WA's R4):
  bool hchg_ = false;                   ///< the head changed other than by a push into an empty order
  int head_prev_ = -1, pushed_ = -1;    ///< the head at the last cycle's end; this cycle's push
  unsigned kq_hold_ = 0;                ///< cycles a cfg kill_req of a live grid still holds the start
  bool drain_prev_ = false;             ///< a drain's condition held in the cycle before (C3)
  uint64_t rel_pend_ = 0;               ///< syu frees' runs, in the map a cycle later (release late)
  unsigned deal_rr_ = 0;                ///< admit-per-warp: the next CTA slot dealt to
  int admit_pend_ = -1;                 ///< the CTA slot whose miu_cta and syu alloc wait
  // launches and migrations in flight between their halves
  std::optional<FetLaunch> fet_next_;   ///< t + 1 after its ooe_alloc launch
  std::optional<Mig> dir1_next_;        ///< t + 1 after its restore-allocate
  // The trio's wake (re:PI-24): one level, high while a PARKED context a
  // restore-allocate could take is waiting, and through its direction-1 send.
  bool wake_ = false;          ///< the level this cycle
  unsigned wake_age_ = 0;      ///< cycles it has been high before this one
  uint64_t wake_rise_ = 0;     ///< the cycle it rose
  bool wake_sent_ = false;     ///< a direction-1 send since it rose
  void wakeStep();
  void wakeCheck(const Out &o);
  // zero
  struct ZeroQ { unsigned base; int slot; uint64_t ready; };   ///< slot -1: the reset zero
  std::deque<ZeroQ> zero_fifo_;
  bool reset_zero_pend_ = true, reset_zero_done_ = false;
  // the kill
  enum class KillSt : uint8_t { None, Valid, Wait } kill_st_ = KillSt::None;
  /// The kill's end as rau_ctx sees it (kend): pending from endKill, kend_now_
  /// in the cycle after, whose end frees kend_mask_'s contexts.
  bool kend_pend_ = false, kend_now_ = false, kend_mc_ = false;
  uint32_t kend_mask_ = 0;
  /// re:OI-477 (WA rev 254): a bit a warp, set at kill open for a warp that
  /// owes MIU's ready then (ready_owed, or a demotion without its ready);
  /// cleared on the ready's use or at the kill's end.
  uint32_t kill_owed_ = 0;
  unsigned kill_kind_ = 0;              ///< kCauseHost, kCauseFault, kCauseMachine
  uint32_t kill_mask_ = 0, kill_grids_ = 0;
  unsigned kill_epoch_ = 0;
  // PF-57 and PF-58 (S18): a span open while its preconditions held at its start.
  uint64_t pf57_at_ = ~0ull, pf58_at_ = ~0ull, pf58_excl_ = 0;
  unsigned pf57_tag_ = 0;
  uint64_t pf57_max_ = 0, pf58_max_ = 0;
  /// stall.syu_alloc_credit (WA re:SA-20 (d)): the longest run and the sum
  /// of cycles an op waits for syu_alloc's credit; syu_cr_dm_, this cycle's
  /// demotion declined with that credit at 0.
  uint64_t syu_cr_peak_ = 0, syu_cr_sum_ = 0, syu_cr_run_ = 0;
  bool syu_cr_dm_ = false;
  void syuCreditStall(const In &in);
  uint64_t kill_start_at_ = 0;          ///< the open kill's registration cycle (PI-7 (3) (f))
  uint32_t mig_open_ = 0;               ///< warps with a migration command sent and its PCA done not in (PI-7 (3))
  KillOut last_kill_;                   ///< the kill fabric as driven last cycle (PI-7 (3))
  uint32_t drv_mask_ = 0;               ///< the mask and epoch as driven, held to the next kill
  unsigned drv_epoch_ = 0;
  uint8_t acked_ = 0;
  bool ended_now_ = false;              ///< a kill ended this cycle (I6)
  uint64_t watchdog_ = 0;
  bool wd_fired_ = false;
  uint32_t pend_host_ = 0;              ///< host kills pending, a bit per grid entry
  bool pend_host_stage_ = false;
  bool pend_fault_ = false;
  bool pend_mc_ = false;
  unsigned pend_mc_origin_ = kMcNone;
  bool dead_ = false;
  uint8_t sticky_out_ = 0;
  unsigned sticky_origin_ = kMcNone;
  struct FaultId { unsigned tag = 0, ctaid = 0, wic = 0, warp = 0; bool valid = false; } fid_;
  uint64_t fid_writes_ = 0;
  // statistics (J4)
  std::map<std::string, uint64_t> stat_;
  uint64_t drain_wait_max_ = 0, mig_done_max_ = 0;
};

}  // namespace rau
}  // namespace ccv

#endif  // CCV_RAU_CORE_H
