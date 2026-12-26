#!/usr/bin/env bash
# WI's RAU RTL benches under Verilator, assertions on (docs/rau-impl.md; the
# RAU tab's RTL partition, WA-33): each module against its value model, at
# the parameters its unit uses. One PASS line each; any failure fails the run.
#   rau_kill: test/rau/kill_tb.cpp, the kill fabric, fault identity, CSRs and
#     kill counters against a value model of the Kill flow in the model's
#     terms; controls epoch (an ack of any epoch counts), watchdog (it never
#     fires), fidover (the fault identity latched at every fault), merge
#     (a fault kill leaves the pending host kills) and keepph (a pending host
#     kill kept across its entry's free; WA, Q-a of re:WI-48), each of which
#     must fail; and a mutant CCV_MUT_KEND_EARLY (the kill ending on the
#     unlatched ack, kend at kv + 2), which assertion kend_min_gap must catch
#     (WA rev 144, re:WI-65 (9)).
#   rau_intake: test/rau/intake_tb.cpp, the grid intake, grid table and
#     grid_evt against a value model of the Intake flow and the grid entry's
#     states in the model's terms; controls prio (intake's event before an
#     entry's), conv (an accepted not turned killed by a kill at its
#     decision's end), fresh (rau_admit's levels read in the cycle after the
#     write), mcwait (a machine-check killed not waiting for the kill's
#     end), kmask (a ready bit decided in a cycle a kill starts or ends) and
#     nolead (an acc_v with no acc_ld the cycle before; WI-51), each of which
#     must fail.
#   rau_admit: test/rau/admit_tb.cpp, the grid order, the search, the slots,
#     the barrier map, the zero FIFO and the counters against a value model
#     of the Admit flow in the model's terms; controls noreset (an entry's
#     levels kept across its accept), killins (an insert at a kill's edge
#     survives the kill), ctxsend (the context pick not masking the
#     admission in flight to rau_ctx), rdstale (a drain reading a slot
#     rau_ctx has not yet seen re-admitted), nolead and phantom (acc_v
#     without its lead, a lead taken as an entry; WI-51), kreqstart (a
#     search started as a cfg kill_req's grids leave; WI-52), and kmay, abkreq,
#     abft and abue (the last search cycle missing one kill-start source;
#     WI-50 (b), Qb1), hchgstart and kpcstart (a search started while the
#     head's shape loads, or while a kill_req's grids leave; WI-53), and
#     cntnow (the counters counting at j = 9, not a cycle later; WI-53 M2),
#     each of which must fail; and the mutant CCV_MUT_STAGE_LATE (the entry
#     copies written a cycle late; WI-53 R3) and the mutant CCV_MUT_WK_GROUP
#     (adm_wk's warp_in_cta without the groups of 8 below), which must fail too,
#     and the mutant CCV_MUT_DRAIN_NOLEAD (the drain's gate without crd's lead,
#     crl; WA rev 276 (2)), which assertion admit_drain_gated must catch.
#   rau_ctx: test/rau/ctx_tb.cpp, the contexts, tier 1 and its ranks, the
#     ready order, demotion and the fallback, migration and the places, the
#     admission's sends, the slots' retire state and the counters against a
#     value model of the model's context flow (with WI-61's alignments);
#     controls kendlate (the kill's end a cycle late), kvopen (kv's cycle
#     unmasked), norank (a release leaves the ranks), fbkill (the fallback
#     counting through a kill), ageorder (the pick by context, not CTA
#     age), nobu (CSR BRINGUP (0x34) not read) and dropkeep (a send dropped
#     at the send stage keeps its credit a cycle more; every channel's credit
#     count is checked every cycle), each of which must fail; and a
#     mutant CCV_MUT_CWIC_POPCNT (cwic counting every live same-CTA
#     context, exited ones too), which must fail; a mutant CCV_MUT_PCA_LATE
#     (pca_mig 3 cycles after rcu_mig and fet_mig), which assertion
#     pca_mig_order must catch (re:PI-14 (2)); a mutant CCV_MUT_NO_RESERVE
#     (a demotion reserves no place), which assertion rsv_rows must catch;
#     a mutant CCV_MUT_MIG_IN_KILL (a restore-allocate or a migration trio
#     decided before a kill leaving after kill_valid for a warp in its mask),
#     which assertion mig_in_kill must catch (WA re:WI-113 (4), PI-7 (3));
#     and a second build at CONC = 0 and PLACES = 4, which holds the
#     migration cap's decline and the place decline, with a mutant
#     CCV_MUT_CAP_NO_DEMOTE (a restore not counting the same cycle's
#     demote against the cap) that assertion mig_cap must catch
#     (re:WI-65 (4)).
set -uo pipefail
cd "$(dirname "$0")/../.."
B=build/rau-rtl; mkdir -p "$B"
fail=0
say() { printf '  %-52s %s\n' "$1" "$2"; }
bench() {   # name, build command..., then the run's argv after --
  local name=$1; shift
  local build=() run=()
  while [ "$1" != -- ]; do build+=("$1"); shift; done; shift; run=("$@")
  if ! "${build[@]}" >"$B/$name.build.log" 2>&1; then
    say "$name" "FAIL (build; $B/$name.build.log)"; fail=1; return
  fi
  if "${run[@]}" >"$B/$name.log" 2>&1 && grep -q ": PASS$" "$B/$name.log"; then
    say "$name" "PASS ($(grep -o '[0-9]* checks' "$B/$name.log" | head -1))"
  else
    say "$name" "FAIL ($B/$name.log)"; tail -5 "$B/$name.log" | sed 's/^/    /'; fail=1
  fi
}
control() {   # unit, control: the bench must fail with mismatches
  local u=$1 c=$2
  if [ -x "$B/$u/tb" ] && ! "$B/$u/tb" --control "$c" >"$B/$u.$c.log" 2>&1 &&
     grep -q "control $c: .* [1-9][0-9]* mismatches, .*: FAIL$" "$B/$u.$c.log"; then
    say "$u control $c" "caught"
  else
    say "$u control $c" "NOT CAUGHT ($B/$u.$c.log)"; fail=1
  fi
}
mutant() {   # unit, CCV_MUT_ name: the bench built with the mutation must fail,
             # by mismatches or by one of the RTL's own assertions
  local u=$1 m=$2
  if test/rau/cg-build.sh "$u" "$B/$u.$m" "$m" >"$B/$u.$m.build.log" 2>&1 &&
     ! "$B/$u.$m/tb" >"$B/$u.$m.log" 2>&1 &&
     grep -qE ": .* [1-9][0-9]* mismatches, .*: FAIL$|Assertion failed" "$B/$u.$m.log"; then
    say "$u mutant $m" "caught"
  else
    say "$u mutant $m" "NOT CAUGHT ($B/$u.$m.log)"; fail=1
  fi
}
mutant_assert() {   # unit, CCV_MUT_ name, assertion[, bench args]: the mutated bench must fail by that assertion
  local u=$1 m=$2 n=$3; shift 3
  if test/rau/cg-build.sh "$u" "$B/$u.$m" "$m" >"$B/$u.$m.build.log" 2>&1 &&
     ! "$B/$u.$m/tb" "$@" >"$B/$u.$m.log" 2>&1 && grep -q "CCV $n failed" "$B/$u.$m.log"; then
    say "$u mutant $m" "caught by $n"
  else
    say "$u mutant $m" "NOT CAUGHT by $n ($B/$u.$m.log)"; fail=1
  fi
}
mutant_seeds() {   # unit, CCV_MUT_ name, assertion, seeds...: built once, each seed must fail by that assertion
  local u=$1 m=$2 n=$3 sd miss=; shift 3
  if test/rau/cg-build.sh "$u" "$B/$u.$m" "$m" >"$B/$u.$m.build.log" 2>&1; then
    for sd in "$@"; do
      if "$B/$u.$m/tb" --seed "$sd" >"$B/$u.$m.s$sd.log" 2>&1 || ! grep -q "CCV $n failed" "$B/$u.$m.s$sd.log"; then miss="$miss $sd"; fi
    done
  else miss=build; fi
  if [ -z "$miss" ]; then say "$u mutant $m (seeds $*)" "caught by $n"
  else say "$u mutant $m (seeds $*)" "NOT CAUGHT by $n:$miss ($B/$u.$m.*.log)"; fail=1; fi
}
mutant_case() {   # unit, CCV_MUT_ name, case: the mutated parent bench fails that directed case
  local u=$1 m=$2 c=$3
  if { [ -x "$B/$u.$m/tb" ] || test/rau/cg-build.sh "$u" "$B/$u.$m" "$m" >"$B/$u.$m.build.log" 2>&1; } &&
     ! "$B/$u.$m/tb" --known --only "$c" >"$B/$u.$m.$c.log" 2>&1 && grep -q "cases:.* $c=FAIL" "$B/$u.$m.$c.log"; then
    say "$u mutant $m ($c)" "caught"
  else
    say "$u mutant $m ($c)" "NOT CAUGHT ($B/$u.$m.$c.log)"; fail=1
  fi
}
mutant_first() {   # unit, CCV_MUT_ name, bench check: the mutated bench's first failure is that check's mismatch
  local u=$1 m=$2 n=$3
  if test/rau/cg-build.sh "$u" "$B/$u.$m" "$m" >"$B/$u.$m.build.log" 2>&1 &&
     ! "$B/$u.$m/tb" >"$B/$u.$m.log" 2>&1 &&
     grep -m1 -E "^$u: cycle [0-9]+: |Assertion failed" "$B/$u.$m.log" | grep -q "^$u: cycle [0-9]*: $n "; then
    say "$u mutant $m" "caught by $n"
  else
    say "$u mutant $m" "NOT CAUGHT by $n ($B/$u.$m.log)"; fail=1
  fi
}
bench rau_kill test/rau/cg-build.sh rau_kill "$B/rau_kill" -- "$B/rau_kill/tb"
control rau_kill epoch
control rau_kill watchdog
control rau_kill fidover
control rau_kill merge
control rau_kill keepph
mutant_assert rau_kill CCV_MUT_KEND_EARLY kend_min_gap
mutant_assert rau_kill CCV_MUT_KMAY_NOPH kmay_covers   # #5 (WI-50 (b)): kmay without the pending host kills
mutant rau_kill CCV_MUT_OWN_ERR_PULSE   # WI-71: own_err held from own_done to the next answer (the header's contract)
mutant rau_kill CCV_MUT_CSR_NO_ERR      # WA re:WI-128: err tied 0; RO, reserved and past-the-end accesses must flag it
mutant_assert rau_kill CCV_MUT_TB_STENDIDLE kill_stend_staged   # control stendidle (WA rev 245): a stend with no grid staging
bench rau_intake test/rau/cg-build.sh rau_intake "$B/rau_intake" -- "$B/rau_intake/tb"
control rau_intake prio
control rau_intake conv
control rau_intake fresh
control rau_intake mcwait
control rau_intake kmask
control rau_intake nolead
mutant rau_intake CCV_MUT_TAG_ACCEPT   # re:TI-791: the all-ones tag accepted
bench rau_admit test/rau/cg-build.sh rau_admit "$B/rau_admit" -- "$B/rau_admit/tb"
for c in noreset killins ctxsend rdstale nolead phantom kreqstart kmay abkreq abft abue hchgstart kpcstart cntnow; do control rau_admit $c; done
mutant rau_admit CCV_MUT_STAGE_LATE
mutant rau_admit CCV_MUT_COPY1
mutant rau_admit CCV_MUT_COPY2                               # rau_tb: cfree drops an admission at adm_v + 3: its third mask cycle
mutant rau_admit CCV_MUT_DRAIN_ADM_ONE                       # rau_tb: crd falls at adm_v + 3: a slot drained the cycle after its admission
mutant_first rau_admit CCV_MUT_WK_GROUP "adm warp_in_cta"   # #5: adm_wk without the groups below
mutant_assert rau_admit CCV_MUT_DRAIN_NOLEAD admit_drain_gated   # WA rev 276 (2): the drain's gate without crd's lead (crl)
bench rau_ctx test/rau/cg-build.sh rau_ctx "$B/rau_ctx" -- "$B/rau_ctx/tb"
for c in kendlate kvopen norank fbkill ageorder nobu dropkeep; do control rau_ctx $c; done   # dropkeep: WA re:WI-114 (4b), a dropped send's credit a cycle late
mutant rau_ctx CCV_MUT_CWIC_INDEX
mutant rau_ctx CCV_MUT_WAKE_NOLEAD   # re:PI-24: a restore-allocate before the trio's wake is CCV_WAKE_LAT - 1 old
mutant_assert rau_ctx CCV_MUT_PCA_LATE pca_mig_order   # re:PI-14 (2): pca_mig 3 cycles after rcu_mig
mutant_assert rau_ctx CCV_MUT_NO_RESERVE rsv_rows      # re:WI-65 (4): a demotion reserves its place
mutant_assert rau_ctx CCV_MUT_RF_COPY rf_copy           # re:WI-81 (a): rf's kept copy from its sources' next values
mutant_assert rau_ctx CCV_MUT_TCP_FORM tcp_form         # step 135: ct1/cpl's load-or-keep terms under row_en, held to ct1_v/cpl_v
mutant_assert rau_ctx CCV_MUT_FB_EXIT_FOREVER fb_live   # re:WI-65 (14) (2): a fallback never waits on its victim for good
mutant_assert rau_ctx CCV_MUT_BATCH_REBUILD head_stable   # re:WI-65 (16): a new batch every cycle moves a waiting head
mutant_assert rau_ctx CCV_MUT_AC_ON_FREE ifp_cap   # re:WI-67 (2): the activate set meets a free in flight; the pruned decode is caught
mutant_assert rau_ctx CCV_MUT_CRL_NOFREE crd_led   # WA rev 277 (iii): crl, a flop, without the free's term; a crd rise unled
# the input contracts' controls (WA re:WI-68 (b)): the bench breaks each one
mutant_assert rau_ctx CCV_MUT_TB_DRAINED_TWICE in_drained_owed
mutant_assert rau_ctx CCV_MUT_TB_MIGDONE_TWICE in_migdone_owed
mutant_assert rau_ctx CCV_MUT_TB_ADMIT_BUSY in_admit_free
mutant_assert rau_ctx CCV_MUT_TB_ADMIT_NOHOLD in_admit_held
mutant_assert rau_ctx CCV_MUT_TB_KWAIT_GAP in_kill_wait
mutant_assert rau_ctx CCV_MUT_TB_KEND_IDLE in_kill_end
mutant_assert rau_ctx CCV_MUT_TB_KEND_EARLY in_kend_gap
mutant_assert rau_ctx CCV_MUT_TB_DEAD_BLIP in_dead_sticky
mutant_assert rau_ctx CCV_MUT_TB_KMASK_DRIFT in_kmask_held
mutant_first rau_ctx CCV_MUT_JOIN_YOUNGEST "fallback head"   # re:WI-65 (16): the newest senior heads; the bench's join order fails it
mutant_first rau_ctx CCV_MUT_FB_VIEW77 "fallback head"   # re:WI-65 (19): 77b, the head's order less those in flight; step 77's order lags it
mutant_first rau_ctx CCV_MUT_BIND_IN_KILL "rcu_mig valid"   # re:WI-65 (19): no bind when the lowest binder is in the kill (step 76)
mutant_assert rau_ctx CCV_MUT_MIG_IN_KILL mig_in_kill   # WA re:WI-113 (4): no restore-allocate or trio for a warp in the kill leaves after kill_valid
mutant_assert rau_ctx CCV_MUT_REFUND_TWICE cr_bound   # WA re:WI-117 (1a)(i): a drop refunded twice leaves [0, DEPTH]
# PF-63/64 (WA re:TI-808; RAU tab rev 182): the WAIT trigger, the wakes and rau_dcu_clr
# control wait-no-competitor-demotes. Its first divergence is ocnt 9 (edmv &
# edmf) at cycle 506 since 49ef082d3's stimulus; at 5fc1248e6 it was ooe_demote
# valid at cycle 7867 (WI, the 0280cc7f3 gate)
mutant_first rau_ctx CCV_MUT_WAIT_NO_COMP "counter 9"
mutant_first rau_ctx CCV_MUT_P_ON_WAIT_OFF "syu_alloc valid"  # control P-on-wait-off: the demote's syu_alloc (op 2), a cycle ahead of its ooe_demote
mutant rau_ctx CCV_MUT_WAKE_OR_DROP                             # control wake-or-drop: CRU's wake not ORed
mutant rau_ctx CCV_MUT_WAKE_ID_LATE                             # twake/mwake ids are broadcasts: taken with their valid
mutant rau_ctx CCV_MUT_FSEL_LAUNCH_ONLY                        # re:WI-112: fet_mig code_bounds need fsel at a restore pick
mutant rau_ctx CCV_MUT_SLOT_ALT                                # rau_tb: the slot held out every cycle (a gated RAU picks another tier1_id)
mutant rau_ctx CCV_MUT_WOKEN_LOST                               # a wake with its WAIT trigger lost at the demote
mutant_first rau_ctx CCV_MUT_DCU_CLR_LATE "rau_dcu_clr"         # control dcu-clr-late
mutant_first rau_ctx CCV_MUT_DCU_CLR_SKIP_KILL "rau_dcu_clr"    # control dcu-clr-skip-kill
bench rau_ctx_conc0 test/rau/cg-build.sh rau_ctx_conc0 "$B/rau_ctx_conc0" -- "$B/rau_ctx_conc0/tb"
# re:WI-65 (4): the demote counts first. Since the wake lead (re:PI-24) the mutant's
# double send trips cr_bound first on some seeds (3, 4, 5, 6, 8 since PF-63/64's stimulus) and mig_cap on others (1, 2, 7).
mutant_assert rau_ctx_conc0 CCV_MUT_CAP_NO_DEMOTE mig_cap --seed 2
mutant_seeds rau_ctx_conc0 CCV_MUT_CAP_NO_DEMOTE cr_bound 3 4 5 6 8   # WA re:WI-121: the other seeds (3, 6 for 1, 7 at PF-63/64's stimulus, where 1 and 7 fail by mig_cap first)
# the parent, ccv_rau (Q1 quiesced, WA rev 244): A gated against B overridden.
# rau_tb never compares the outputs while rst_n is low (finding 3; permanent,
# WA re:WI-113 (3): --known is accepted and ignored) and holds the 10 outbound
# wakes A == B from rst_n's rise, all 1 in that cycle (wake_post_reset; control
# c1, CCV_MUT_WAKE_RST0, must fail it); QSC_ZERO, never quiesced, must still
# pass (control c2).
bench rau test/rau/cg-build.sh rau "$B/rau" -- "$B/rau/tb" --known
bench rau_zero test/rau/cg-build.sh rau "$B/rau.zero" CCV_MUT_QSC_ZERO -- "$B/rau.zero/tb" --known --skip counters --segs 0
mutant_case rau CCV_MUT_QSC_ONE csr_asleep   # control c1: always quiesced
mutant_case rau CCV_MUT_QSC_NO_I gev_cr
mutant_case rau CCV_MUT_QSC_NO_A zero_cr
mutant_case rau CCV_MUT_QSC_NO_CR ctx_cr
mutant_case rau CCV_MUT_QSC_NO_K mc_slow
mutant_case rau CCV_MUT_QSC_NO_LEAD mc_slow
mutant_case rau CCV_MUT_QSC_NO_HOLD mc_slow        # WA re:WI-114: caught once the stretch is gone
mutant_case rau CCV_MUT_QSC_NO_C c_live          # WA re:WI-113 (6): twake/mwake on a dropped edge, dead with a context live
mutant_case rau CCV_MUT_WAKE_RST0 zero_cr        # control c1: the wakes reset to 0 (wake_post_reset)
# own, the stretch and the reset term, whose mutants survived every case,
# are removed (WA re:WI-114); own_b2b, lead_gap and rst_csr stay as stimulus
exit $fail
