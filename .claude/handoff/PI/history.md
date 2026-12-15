# PI history (append only; search, do not read whole)

## Register state (12-13)
- Sweep Sun 12-13: bookmarks Conventions 24, AR 513, OA 663, IS 217, TI 784,
  OI 576, CP 169, MA 550, MI 221, DI 274, DA 144, WA 167, RA 214, RI 143,
  WI 117, PI 52, SW 27, IN 37; PCA spec tab 98 (ERR_ROW decode). SWEEP-7
  still newest. SW-10 (SWEEP-8 pca_stats 29 vs 28) = DI-223, fixed in
  dbffdb9b; re:SW-10 (rev 52) asks SW to take PI at 7c753387+. re:DI-226
  (rev 51): DI carries fv_eng.sv's CCV-L31 by PI (blob 766685a2); PI
  lands the same blob. split-decl-init.py must run from the tree's tools/
  (it tells test/ benches by its own path; elsewhere it turns flop
  initial values into assigns).
- SWEEP-7 (SW rev 25, release d9f2993b, source 4d27eadc: Yosys 0.71 and
  read_slang) merged in main as f33d18c4; tools/setup-toolchain.sh run
  after it (it builds Yosys and sby from source, ~1 h).
- a9785133 (R10 in the model) SCOPED PASS 11/31, pushed.
- PI rev 39: re:PI-18 (WA's (i)-(iii)); rev 40: PI-19 (Needs TI: params
  CCV_RAU_MIG_SKEW, the two ORDER_SLACKs, CCV_RAU_MIG_MAX 4,
  CCV_PCA_RESTORE_QUEUE 3 with QUEUE+1 == MIG_MAX). Notices sent.
- Never TaskStop a bg-run.sh task: it kills the detached job too.
- Pings Fri 12-11: all 16 ponged ok. Next Friday: ping again.
- Sweep Sat 12-12: bookmarks Conventions 24, AR 513, OA 648, IS 217,
  TI 775, OI 559, CP 169, MA 529, MI 215, DI 245, DA 144, WA 161, RA 213,
  RI 140, WI 112, PI 42, SW 25, IN 25. SWEEP-7 still newest (merged).
  PI rev 41: re:AR 513 (moot: WA-36 withdrawn; fet_pca_mig at
  CCV_CREDIT_DEPTH), no notice. IN-22: gate section pca_stats runs
  check-pca-stats.sh (MIN, MIN_RUNS 48, CONTROLS 3 are PI's to raise in a
  commit changing the script). RI-104 closed: RCU lockstep under PCA model.

## Register bookmarks (sweep 2026-12-10, covering 12-07..12-10)
Conventions 24, AR 507, OA 627, IS 215, TI 762, OI 536, CP 168, MA 491, MI 197,
DI 219, DA 141, WA 128, RA 210, RI 131, WI 88, PI 23, SW 18, IN 14, PCA tab 90.
SWEEP-4 (SW rev 18): release 10645daf, source cb08321a (has OI 47433bec
idle_r_k; NOT IN's e93106e7 SECDED proof, IN's branch was dropped: PI-8 (6)
stays open until it lands). Merged as d4a1c28d; with 2af8c904, SCOPED PASS
31/31, pushed. Branch tip 2af8c904. SW sends no notice for a regular sweep
(SW-8): find the newest SWEEP-n in the SW tab's Sweeps table daily.
Pings 12-11 (Fri): IS and DI pinged PI; pongs sent, both ok.
TI-755 answered PI rev 21: PI's rtl/top/g deletion merges cleanly. Closed.
Never merge origin/main yourself (stray, TI-726; SW sweeps --skip=main).
FYI 12-05: TI-752 (04f32607) scoped gates seed build/synth-cache from CI's
release archive (CCV_CACHE_FETCH=0 skips); TI-746: don't delete
build/.verilator between gates until a53d2d0b lands. OI-323/TI-753: OOE's
demote fallback now off by default (pca_kill_drop 0 on transp4:2 unless
demote_fallback=50); TI's stub control, not ours.
Pings Fri 12-04 to all 15 (AR OA IS TI OI CP RA RI MA RH MI DI WA WI SW):
every pong checked ok. Next Friday: ping again.
FYI WI re:MI-149: TI's PCA stub hangs on kill (onKill erases ctx_, late
rows recreate it); our model already drops killed arrivals (PI-7).
RA 202 (2) / PCA tab rev 90 K-form row stream = test-plan E13, in the model
(Core::rowStream, Config::row_loop 4 RTL / 9 skeleton, max_row_gap, bin
row_gap_k, 3 tests; 37 pass; 11 stress runs clean in pca-try).

## Findings from ramp-up
1. Task 118 (TI-691 (3), (5), (10)) not landed: no makePca/CCV_PCA_IMPL, no
   blocks.list or gate-scope entry (sim/pca falls to ALL = full gate per
   push), no check-pca-unit, no CCV_PCA_ECC_INJECT, no per-mask killQuiet,
   no mixed RAU/PCA check-skel builds. TI-698..TI-703 call it "next".
2. schema/events.json has no PCA events; lock-step will need them (TI).
3. None of the tab's four controls exists in the skeleton (pca-interleave,
   pca-early-done, pca-ecc-off, pca-kill-early-ack); stub has pca-row-order,
   early-restore-done, pca-place. check-kernel.sh ~2474 says places =
   PARKED + 1 (now + 3).
4. RCU's kill terms and RI's interleave bench control (aff0a83f) are on
   ri-wa12, not main: clearing the dead mask is safe only by timing.
5. CLAUDE.md has no start pointer for PI/WI; roadmap Part 0 predates RAU/PCA.
