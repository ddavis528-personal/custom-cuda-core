# rau_ctx under D (WA rev 137, provisional) -- WI's working plan (scratch)
Worktrees: $S/dd (RTL D, detached at 966e57979), $S/dl (model knobs:
DECISION_LAT, SEND_LAT (new), contend cfg, gen-oracle patch, lat bins).
Runs: $S/g4c.sh <out> (D1S1, S1, D1S1P2, cm128) after the gate; tabulate with
a variant of $S/g4tab.py (logs named <k>-<cfg>.log; baseline n=0 in $S/g4bout, cm128 in $S/g4out).
Posted: WI rev 94 (part 2 of G), WI rev 95 (re:WI-65 (3) a + V-64 owner).
Owed to WA: (b) measured check-ngd of rau_ctx under D (<=25 ff, outputs from
flops, credit wants within cr_src budget), (c) G4 with decision+send +1,
(d) paired sends (fet_launch 1 after launch, dir-1 1 after restore-alloc;
PCA_LAG 2 clean; PF-57/58 re-measured), measured flop total under D.
RTL D design:
1. events_q one-hot per context (pick, fr1, act1, dmx, bind, ...): apply per
   row from its own bits (~8-10 NGD) instead of decoding 5-bit warps (V 18-23).
2. eligibility/candidate vectors computed in the apply stage and registered
   (elig_q aligned with row_q); decisions read row_q, elig_q, credit flops,
   kill flops; in-flight mask = events_q one-hot (decisions of t-1).
3. wants from flops; cross-kind terms use the other kind's WANT, not decision
   (pkon = !afr_w & !acw_w(ooe side) ...; act/mcw/syfr use dmd want etc.).
4. pick on the context-age matrix old_q holding the FREE-SLOT order (SLOT_ORD
   age), dropping the ready order (WA: keep matrix; drop minord rows -512).
   Check what the ready order (old_q today) is used for (fallback rank? demotion?).
5. demotion compare terms (capx, occ, cnt, plok, cr5) registered as flops.
6. sends from the event registers a cycle after the decision; payload encode
   (enc32) in the send stage from one-hot; credit counted at decision.
7. fsel from the launch event register, no fnv mux. clive/cfree from row_q
   with the in-flight one-gate correction.
8. keep pca_mig_order assertion + CCV_MUT_PCA_LATE; cst fsm_encoding none.
Model: D semantics must match RTL cycle-exactly for the bench (0 mismatches).

## Prototype log ($S/g5; 2026-12-11)
Tools: $S/g5/mkp.py cur.sv p.sv (D restructure, steps 1-3), $S/g3/mkd.py p.sv d.sv
(registers V-only nets), $S/g5/dbg.py d.sv dd.sv a,b,c (|net probes), timing:
`cd core; PATH=$PWD/tools/shim:$PATH python3 $S/g3/time.py $S/g5/dd.sv $S/g5/build2`
(now blackboxes cr_src), worst paths: `python3 $S/g5/trace.py $S/g5/build2/probe/map.blif 8`.
- v1 (V-only terms registered, ordm matrix, parallel mins): 55.5.
- v2 (+ one-hot event flops h*_q, per-context grid cgr_q for kin, rok from
  edmv_q + early dm want tgv|fbpot): 52.8.
- v3 (+ wants from event regs (cr_src want budget is 7!), credits count the
  in-flight send, fbge flag, prefix inc2 counters, kill-end popcounts a cycle late): 51.4.
  Remaining: (1) decision->eaop/eaow payload regs (pick 32, encode): move encode
  to the send stage from h*_q one-hots (op = |(hpk_q & qsq) etc.); compute hx
  early ((lcr&|xq)|(rok&|xp)). (2) ekev->nkpl popcount 47 (kill end: hke uses
  qsf etc.; register the masked vectors, popcount next cycle). (3) apply: plok_D
  42 from dm_want(bb), tc0_D 40, mig_q 38 (cst decodes -> counts), tnw/rdy_v 37,
  fbe 26, epb 24, eqb 20. (4) counters 38 from eac_D/dcq (inc2 still deep?).
Semantic changes to raise with WA / match in the model: rok counts a potential
demote (tgv|fbpot) and last cycle's; credits count the in-flight send; kill-end
counts a cycle late; fallback head by the free-slot order (ready order gone);
fbge one cycle stale when dt changes.
- v4 (one-hot ooe_alloc send via _s wires everywhere): 71.0 (encode-deep apply). 
- v4b (one-hot AND-OR lookups, no priority loop): 50.3. v5 (mg trio payload from one-hots): 51.1.
- v6 (fnv/d1v flopped from the pick): 48.9; pick 34 -> 27.2. Interim posted: WI tab rev 98 (re:WI-65 (3) b2).
- v7 (apply state one-hot so_v, no encoded compare chain): isa 26 -> 14, eqb 19, rdy 20.
- v8/9 (tier-1 context rows one-hot t1h_q; tier-1 age order matrix t1o_q replaces ranks).
- v10 (pc32 as a tree!, tsoh_q pick slot one-hot, mig/prs floored once): 34.9; adm_m 50.5 -> 33.5.
  Semantic changes so far for the model: rok counts tgv|fbpot + edmv_q; credits count the in-flight send;
  kill-end counts a cycle late; fallback head from free-slot order; fbge stale flag; mig/prs floor once at the end
  (an underflow is an assertion); tier-1 victim by age matrix (same order as ranks).
- v11 (pkon from kin-free afr0/act0: exact, pkon off while killing): pkon 16, pick 26.
- exp: kin registered -> still 35 (floor not kill-only).
- v12 (bpl/plok/tc0 from rows; mig narrow, d1v_q): 35.7. Flops 3841 (+991). mkp-v12.py saved.
  Plateau: 28-36 over ~10 classes; decision priority chain dm->sy->act/fr->pick->mg is serial.
  Posted b3 to WA asking: continue D (Shannon-expand the priority chain, est. 28-30) vs fallback step 2.
- WA revs 142/143: take (ii), one-level static-priority grants over wants; kill
  inputs by budgets (rau_kill out 3, rau_ctx in 22); adm_m as a field from rau_admit.
- v13+14 ((ii) grants; adm_wk field from rau_admit, no prefix count at the input;
  ifm from the event one-hots, no second register): 35.3, 3829 flops. adm_m gone.
- v15 (the grants are exclusive: each kind's sy slot/warp formed from its own
  candidates, picked by an AND-OR of the grants): 33.7.
- n=2 probe (mkp2.py: the eligibility from the rows, V(t-1), then registered):
  33.6. The apply leaves the eligibility path (fbvc, sfs1 off the top), but the
  decision chain (kin -> bind/dir-0 priority -> hd0), the kill-end popcounts and
  the counters hold it: the stacked cycle alone buys ~0.
- v16 (kill-end counts from km_q a cycle ahead: the killed rows hold from kv+1,
  so this is exact and applies in ekev's own cycle, the model's): 34.3 (ABC
  noise ~0.5); counts 30.6-31.5, now pc32 plus the state decode.
  Top at v16: hd0 34.3 (kin before low32 of bind/dir-0), fbvc 34.2 (eligibility,
  n=2's), sfs 32.5 (kin -> act), counts 31, unx 31, fsel/d1v 30.5, ocnt 29.3.
  Inputs: kph 27.9, kwait/kend 24.9, kv 24.5 (budget 22).
- v17 (kin as the last AND after each priority find; a killed lowest candidate
  loses its kind the cycle) + v18 (AC's NOT reads FR's kin-free want, as the
  model's w_fr): 34.5, held by fbvc (eligibility). hd0 31.3, kph 23.2.
  n=2 on v18: 35.5 (ABC +-1), the top now sfs from the sy credit threshold
  through the grant into the slot payload mux; d1v 32.2, counts 31, unx 31.
  Next: per-kind payloads in the event registers, mux at the send.
- v19 (the sy payload select at the send: per-kind slot/warp event registers and
  the grant one-hots, an AND-OR at the send): n=2 32.2; kill inputs <= 20.2.
- v20 (the pick's launch/restore flags beside the pick): n=2 31.5. Top: kill-end
  popcounts 31.5, hd0 31.3, fbc 30.7, mig 30.4, sy want 30.2, fsel/hfr 29.8, ocnt 29.3.
  Outputs: fl pay_d 37.3, fsel 29.3, ao pay_d 25.8, sy pay_d 21.4; input bu 23.9.
- v21-24 (kill-end counts two-stage, hd0 per bit, fbc reset from fbw's own bit,
  mig/unx as two candidates by the late OR): 30.9 (from 31.5).
- v25-28 (fr1 per bit; kill counts' stage 1 the pair sums; fet_launch sends a
  cycle after fnv from flops captured at fnv (warp, grid one-hot, cta, wic) with
  fsel straight from its flop and fl's credit at three thresholds; bu
  registered at the input): 27.8. Outputs: fl pay_d 35.5 -> 15.4, fsel off the
  list, bu off the inputs.
- v29-30 (counters: +1/+2 by a Kogge-Stone prefix AND, saturation from the
  flops; sy want = dmd | wsf | (wac & !wfr0) | (mcw's terms & !wac), exact):
  28.2 (ABC +-1).
- v31-33 (dm warp: the trigger's and the fallback's encodes picked by dmdt,
  held only for the send; res split per kind; pfc as two candidates by eac):
  29.0, held by the pick alone; every other path <= 25.7.
- v34 (the pick as one AND-OR of per-vector scalar selects, exact for each
  SLOT_ORD): 26.9, now the launch/restore flags (fnv_q, d1v_q) from hpk_q.
- v35 (pkl = sr&fbq | su&lxu | sq; pkr = sr&!fbq | su&rxu | sp | so): flags ~21;
  the pick 29.8 unprobed (probes move ABC +-3: time without them).
- v36 (ho from |(eob & ~ifm), not |mo; exact): no change, not on the path.
- v37 (the pick's vector selects without hx: an order select's min is empty
  when its set is; exact): 29.4. The path: ifm (fanout, ~11) -> xq -> mins and
  |xq -> the selects -> a 32-way broadcast -> pick. trace2.py shows side inputs.
- v38-42 (eaov from its own flop; rsq/rsp index the reserved warp's bit in
  each event flop; the union min from the per-kind row terms aq/ap; pkon's
  |cfp and |cap registered with the rows): 28.7-29.1, the pick 24.9.
- v43 (the launch flag from the pick register: fnv = |(hpk_q & xqk_q), xqk_q
  the queue set registered with the pick; exact): 27.3. Top: d1v_q from hpk_q
  27.3 (pkr), hac from cap_v 27.3 (act), the pick from fbrw 26.8, fbc 25.7.
- v44 (d1v the same way, |(hpk_q & ~xqk_q)): 28.0, the pick 28.7 through rcr;
  dropped.
- v45 (low32 of cfp_v and cap_v registered with the rows): act/hac off the list.
- v45 alone: 27.6. Top: d1v_q from hpk_q 27.6 (pkr), the pick from fbrw 26.0,
  fbc 25.7. Outputs: ao pay_d 19.4, sy 17.7, fl 15.5.
- v46-48, tried and dropped (mkp-tried46-48.py): the dir-1 and fl credit checks
  read "anything picked last cycle" (hpkq_q) instead of the direction (not
  exact: never fewer credits), d1v from the pick register, and the migrating
  count with d1v as a late select: 28.1, 29.6, 30.5. Each step moved paths it
  did not touch by up to 3 NGD (ABC's mapping), and the pick's own shape stays:
  the credit decode (lcr, rok with rcr and the mig cap) about 19 from flops, then
  the selects, a 32-way broadcast and the pick's AND-OR, about 10 more.
Semantic changes since v20, for the model: fet_launch one cycle later (WA rev
144, accepted); bu a cycle late (re:WI-65 (9)). Every other step is exact.
