# dec_slot (D13 step 1): state and measurements

Daniel approved the start in scratch against TI's e413951dd (2026-12-18).

## Where it lives
- Worktree /home/user/ei-rtl, branch ei-dec-rtl (from ei-dec-joint f2aac623c).
  Commit d59233fc6, NOT pushed: it reads TI's generated ccv_op_dec and
  ccv_op_slots, which land only with TI's push of e413951dd. Then merge
  ei-dec-rtl into the push branch and gate-push.
- Generated files: scratchpad/rtl/gen.sh applies TI's gen-ops from e413951dd
  (scratchpad/rtl/gen-ops-ti905.py), then restores tools/gen-ops.py.
  rtl/generated and sim/generated are ignored in the worktree.
- Files: rtl/include/dec_types.svh (guarded cu typedefs: dec_entry_t 265
  bits, constants), rtl/include/dec_fn.svh (functions, included inside the
  module after `import ccv_ops_pkg::*`; a package cannot see the compilation
  unit's interface types in the gate's Yosys), rtl/dec/dec_slot.sv,
  test/dec/{dec_slot_tb.cpp, dec_slot_tbtop.sv, cg-build.sh, cg-units.json,
  run-rtl.sh}.
- Bench: test/dec/run-rtl.sh, 3 seeds x 100k cycles (~368k uops each),
  controls held, killq, crack, sext, credit, upper (all caught).
- Checks: `PATH=$PWD/tools/shim:$PATH python3 tools/check-cg.py --unit dec_slot`,
  the same with check-ngd.py (CCV_KEEP_UNIT_BUILD=1 keeps
  build/ngd/u_dec_slot/map.blif; scratchpad/rtl/path.py traces the worst
  path: env BLIF, FROM, TO, N). lint-rtl: 0 findings.

## Numbers at d59233fc6
- check-cg: 2465 flops, 2403 in 13 gates, worst enable 3.9 NGD, 49.6k cells.
  Only CG-4 small groups and CG-1 lines within the allowance.
- check-ngd: flop-flop 38.9 (X, receiver to entry, through the generated
  decoder); in-flop 20.0; flop-out 6.7 (heads, budget 4); rel_n 17.5 (slot 0)
  against 15.5, slot 1 met; NGD-5 fp to land_rel/land_hold 10-12; NGD-3 fp 33.
- Decoder probe from fp: range_ok 12.4, hit 19.3, legal 21.0, opcode 21.9,
  attr 23.8, info 26.4, ccv_op_slots 29.2, dec_x entry 34.6. Balanced
  reductions: attr 16.3, info 16.8, legal 16.2.

## Rules learned writing it
- L26: no packed arrays of structs, no multi-dimensional packed arrays
  (flatten, x[i*W +: W]), no int'() casts. L23: logic over cd00h and cd01h
  flops is _cd01h. L04: write `p < NH + 1`, not `<=`, in loop bounds.
- CG-1 flags an enable `if` with an `else`; write the enable form or an
  unconditional ternary. CG-3 counts a group's changes per enabled cycle
  (cj prefix-count flops failed at 66-69%; hq flops, a group under 8, pass).
- Credit release: hq (head channel slots, from rdn and qch after writes,
  enable rd_en | write while cnt < NH) and popt (pop's thermometer) are
  flops, so pf = popcount(popt & hq_j).

## Open
- EI-21 (FA): X's split, the drop (warp_id lead field recommended), the
  heads' budget. EI-22 (TI): balanced reductions, past-length bytes zero,
  warp_id lead field.
- rel_n met in both slots at bb1a80727 (the stand-in's removal changed ABC's
  mapping); X 38.8. Branch tip bb1a80727, on f1e5f95e2's gen-ops.

## X1/X2 split (D13 (12), DEC rev 67): ccf6380a8
- X1 (cd01h): x1d/x1s/x1f (ccv_op_dec, ccv_op_slots, the word) under rv;
  x1v ungated. X2 (cd02h): dec_x on X1's register, the queue write. Every
  former _cd01h queue/credit net is _cd02h; ports head/hcnt/ne_cd02h.
- Kill: kx_cd01h (X1's warps, from rw at the mask cycle), kq_cd02h from
  swd_cd01h (the slot's warp flop sw_cd01h, or rw when rv). kq is X1's
  warp whenever X1 holds one (dec_slot_kxq), so the clear's credit release
  is (kall ? occ + x1v : 0) + xr, kall = kc && kq: two terms, rel_n met.
  (A counter over X1 and the queue fed by the take fails L23: cd00h input.)
- dec_fn.svh dec_x: flat source selection (k0/k1 per i beside drop),
  dst_arch reads gin[0]/low_bit(chwm) directly, dec_pop_or1 a balanced tree
  with the empty test on the mask, dec_pop4_or1 a table (Yosys shared one
  adder behind a mux otherwise).
- Numbers: run-rtl 3 seeds + 6 controls; cg 3039 flops, 2975 in 15 gates,
  worst enable 3.9, DCGE >= 97%; ngd flop-flop 23.5 (X1 23.5 on the
  unbalanced decoder; X2: n 23.5 (chwm popcount), mask 21.0, arg_slot 20.1,
  src 19.9). Lever not taken: count the mask in X1 from the word's
  ENC_CHWIDTH_MULTI_F_REGMASK beside the decoder (~-3).
- Tools: scratchpad rtl/path.py (TO=<net> N=<k> worst paths in the kept
  build/ngd/u_dec_slot/map.blif), rtl/qfield.py (q_cd02h bit -> entry field;
  entry 265 bits: gs3 [3:0], mask [19:4], n [24:20], kind [27:25], u above),
  rtl/fld.sv (ccv_op_dec_t bit ranges; imm[0] 183..215).

## After the split (FA revs 107-110, DEC revs 68-70)
- e386e85cf: mask cracks' n from X1's ccv_op_slots (its pc0/pc1 count the
  raw word's mask); 80dd83ecd: n = fetch_fault ? 1 : sl.slots for every
  word (a fetch-faulted word's bytes can count 5; D11 (9) charges 1);
  dec_n_ok/dec_slot_n assert legal n against the crack ($countones, sim).
- X1 on 83d0afaf4 (TI's balanced trees): 22.5-23.6, same as the chain;
  EI-22's 16.3 was an isolated probe (zz_probe2), not dec_slot context.
  X1's in-context path: word bit fanout (~4), row match (~6), OR (~8-10).
- ei-dec-rtl-lead: warp_id leads (5988fbd1f). lw_cd00h/dl_cd00h flopped at
  fv; hml = kl ? kill_warp_mask : hmd (hm's next); rp lands with lw; kr
  reads lw. Bench drives warp_id with the valid (0 without); control lead.
- contend (scratchpad x1/ct-*.log, CCV_DEC_STATS=1): l1_hit 1215->1008,
  l1_late 563->770, hit_under_miss 553->318, reexec 118->31; others pay
  <= 1.05 cycles a redirect.
- scratchpad rtl/gen-bal.sh regenerates on 83d0afaf4's gen-ops; gen.sh on
  f1e5f95e2's (what ei-dec-rtl lands on).
