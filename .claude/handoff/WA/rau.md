# RAU open work: option D and Phase 2 (tier 2)

Read before answering WI or writing the RAU tab.

000. RAU option D timing and proofs (WA revs 158-165):
   - PI-19 amended (rev 158): MIG_MAX derives CCV_TIER1_WARPS, require PCA_RESTORE_QUEUE+1 >= MIG_MAX;
     TI-784 landed it (00efec2a), WI reads kRauMigMax.
   - rev 159-161: ifm_q registered; fallback first waiter = batch join order (32 senior flops),
     ord from V & ~ifm_q (77b: 32.4 NGD, contend 30030/32374/39310, stale-head bin 0);
     head_stable assertion, bind-under-kill bin + CCV_MUT_BIND_IN_KILL; fb_live block bound =
     drain + free credit + pick/lead (RAU tab, param row for TI later).
   - rev 162-163 (WI-67): (a) refused, (c) per-kind ifv/ifi/ifk landed (0cb1f93bf), (b) unused.
     Step 85 (census-pruned readers, ifp_*) accepted on condition: structural argument per reader
     + formal proof + mutant (a pruned reader takes a 2nd kind). loop 24.8, rau_ctx 27.2; over 25:
     dcq_q 26.8, hac_q 26.2, apend 26.0, rest 25.3-25.5.
   - rev 164 (WI-68): whole-unit proof infeasible (no SMT solver, Yosys OOM). Compositional
     method accepted: (A) unassumed decision lemmas (or proved invariants), (B) cut + PDR;
     every input contract also a bench assertion, listed with sender owner (WA then raises
     sender-side rows: RI for RCU, PI for migration); covers per kind and 2 kinds in flight;
     false-assumption control; formal-flow entries + memory via an IN row WI raises. NW-8 declined.
   - rev 165 (TI-791 (3)): all-ones grid tag REFUSED (grid_evt error, cause 3, no entry, run
     goes on, counted), not asserted. RAU tab rev 181 (.100312, .120423); rau-impl.md amended.
     WI's rev 116 (asserted, citing rau-impl.md's old list) crossed it. WI changes the model
     (rau_core.cpp:1425) and RTL; TI adds '100 grid 255 error 3' after.
   - TI-790/791 FYI: stub admits whole CTAs and reuses contexts/slots; WA-26 (4) keys and
     (6) CRU script landed; widebar3 stays in test/kernels-rau.
   - Next: rau_ctx <= 25 -> set input budgets pairwise (adm_m 26.7, kv 22.5 must drop) ->
     RAU tab D section (see item 1 list).

000. RAU Phase 2, WA's top task. Partition is in the RAU tab ('RTL partition
   (Phase 2)', revs 158-168): rau_intake, rau_admit, rau_ctx, rau_kill.
   WI builds module by module and asks per module; WA grills, rules in WA's
   responses table (revs 103-115), and writes the tab. Ruled: WI-44 (kill),
   WI-46 (order/head-shape/head-only counters in admit, ports 0/12 x2),
   WI-47 (adm_v and drain-readable 0/12, reserve at capture), WI-48 (grid_evt
   +1 cycle, payload 6/1, asid 15, kill_grid/kill_req intake 13), WI-49 (kph
   clears at free; rau_kill kill_grid 17/kill_req 14), WI-50 option (b) +
   start-may-come-next 0/12, WI-51 (acc_ld lead 3/1, sole internal lead),
   WI-52 (no search start the cycle after kill_req). WA-34 (TI-755) and WA-35
   (AR-507: CRU cfg from staging flops) closed.
   WI-53 ruled (WA revs 116-117, RAU tab 169): no commit cycle; counters a
   cycle late; head shape loads a cycle after a head change (hchg no-start);
   sctaid/slive stay at jl (test kill-at-admv); CCV_MUT_<name> RTL mutations
   allowed (listed in docs/rau-impl.md); acc_nz granted; rau_admit inputs
   from sibling flops and boundary cfg/status/mig fields in-side 14.
   WI-54 ruled (WA rev 118, RAU tab 170): CG-3 by C1 dirty-flop enables,
   C2 own one-hot narrower enables, C3 drain levels a cycle late only where
   the reader is intake's done/killed; rest in 2% or a waiver row.
   OPEN with WI: hchg/kpc no-start counts and the R7 entry-copy port's cost
   on S1/cm128/cm32 (<1% to move efc/ecc to intake), CG-3 remeasure after
   C1-C3, Qb2/Qb3, L1-L3. rau_admit 2,831 flops, flop-flop 23.6.
   Still to fold into the RAU/PCA tabs: WI-33 (d), (f) and controls
   fault-id-overwrite, victim-exited; WI-39 admit-per-warp text (round-robin
   per-warp contexts, widebar 3x12); DA's WI-41 ruling (M0 launch allowance
   kernels x 13, WA rev 97); TI-734 kill fixes (3273ca2f); grid_cause note
   (TI-713, 256c1e16); PCA tab: RA 210 restore-row credit L = 21, RA 204
   citations. WI-45 rau_rtl gate job waits on WI's test/rau/run-rtl.sh.
