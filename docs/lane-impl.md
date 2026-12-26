# LANE and sfu implementation: handoff to the LANE implementation session (LI)

RA, the RCU and LANE block architect, wrote this for the session that builds
the lane and the sfu block. Daniel gave RA LANE's architecture (DA tab rev
150, AR 530), and gave LI the sfu block too (DA tab rev 154: "LI also owns
sfu"). This
file is LI's first read and its standing reference for who owns what. It
points at the spec rather than restating it. Where the two disagree, the
spec wins; raise the disagreement as a row.

**Status.** The LANE tab of the per-block specs
(https://claude.ai/artifact/DJeg9Hh8rkPDecq4hrAz35, tab LANE) is at rev 56.
It is at model depth except for the three items in section 7 that are
marked *open*. It carries:

- the first pass (RA 227);
- AR's review (AR 540, RA 228);
- five rounds of RA's grilling of AR (RA 229-239; AR 541, 542, 544, 546,
  548);
- the follow-ups: the SFU as its own block, `sfu` (AR 550, RA 240-246),
  exact dp2 (AR 551, AR 555, AR 557, RA 247-254) and the SFU issue rule (OA 693,
  RA 249, RA 253);
- the sfu block at model depth (rev 54: RA 249, RA 256-258, RI-111, RI-112,
  TI-857, OI-422), its own section in the tab;
- LAT\_LANE 7 re-vetted (rev 55, RA 260): Daniel (through MA on OI-428)
  keeps LAT\_LANE 7 until the spec shows the cycle is needed. On paper 7
  fits once the front end moves into the payload cycle A+2. That needs
  Daniel's ruling on the lane's receive end, and the LAT 8 row is held.
  AR accepts it in principle (AR 572, RA 262; rev 56) once phase 0b's
  synthesised numbers are in.

Daniel has created LI (DA tab rev 154) and asked RA for this handoff. His
standing rulings for the work: LI starts only once the tab cleanly enables
a cycle-accurate model (RA 218); LANE 7 and SFU 12 were starting latency
targets to be sanity-checked as the microarchitecture is defined (DA tab rev
152): SFU 12 holds, and LANE 7 stands pending RA 260 (RA 230's LAT 8 is
held);
area is estimated at 3x a flop's area per bit against an array's, while the
choice between flops and an array stays with the bit-count thresholds
(DA tab rev 153).

**LI's first deliverable is kernels, not the model** (AR 546 (d)). These are
the narrow-FP kernels, each with its negative control:

- FP16, BF16, E4M3, E5M2 and E2M1 arithmetic;
- cvt .satfinite;
- dp2 and dp4.

Each kernel must hit RNE ties, subnormals and saturation to max finite.

**The model comes first** after that, as for every block. It must cover
every important event, and it may evolve as the RTL uncovers timing limits.

Paths under sim/lane/, rtl/lane/ and test/lane/ are written plain, not as
code, until they exist.

---

## 1. Who LI is, and what it owns

- **LI = LANE and sfu implementation.** It mints `LI-n` in its own register tab and
  writes nowhere else in the register
  (https://claude.ai/artifact/JApHYjaUESeq8tsGMGXMU5). RA has added the tab, LI
  (node 947515ff-b564), and LI's roster entry with no session; LI writes
  its session id there, in a commit of its own, at session start.
- **LI owns:**
  - the narrow-FP kernels and their controls (above);
  - the lane's cycle-accurate C++ model, sim/lane/, behind the swap
    boundary, and its lock-step with the RTL;
  - the lane's RTL, rtl/lane/, once RA's Phase 2 gives its partition;
  - **the sfu block** (DA tab rev 154): its model, sim/sfu/, and its RTL,
    rtl/sfu/, with its units and benches under test/sfu/, to the tab's
    section "The sfu block at model depth". Its stub is TI's;
  - its units, benches and fixtures, test/lane/;
  - the lane-internal assertions (section 5);
  - its `<module>.ngd.json` files, whose numbers are RA's.
- **LI does not own:**
  - **The architecture**, which is RA's. A change is an `LI-n` row with RA in
    Needs.
  - **The schema, parameters, opcode table, generators and the lane stub**
    (`class Lane`, `sim/skel/kernel.cpp`), which are TI's. A change is an
    `LI-n` row with TI in Needs.
  - **RCU,** which sends the lane its ops and writes its results back. RI
    implements it.
  - **What an op computes.** That is the ISA (IS) and ccv-sim (CP), at the
    compiler pinned in `tools/compiler.lock`.
  - **OOE's wakes,** which are OA's and OI's.
  - **The gate and flow,** which are IN's.

## 2. Sources of truth, in order of authority

| What | Where |
|---|---|
| Ports, fields, widths | [`schema/interfaces.json`](../schema/interfaces.json); [`payload-spec.md`](payload-spec.md): `ccv_rcu_lane_ops` (344 bits per lane), `ccv_lane_rcu_res` (73 today; 40 once RA 245 lands: `result` 32, `sec_valid` 4, `sec_pred_out` 4). The sfu block's `ccv_rcu_sfu_ops` and `ccv_sfu_rcu_res` (RA 242-244), applied by TI (TI-850); `sfu_result` is right-aligned at the destination's width (RA 258) |
| Sizes and latencies | [`params/ccv_params.json`](../params/ccv_params.json): `CCV_LAT_LANE` (7; RA 260, see section 7), `CCV_LAT_SFU` (12, pass 0's), `CCV_SFU_LANES` (k), `CCV_LAT_SFU_LAST` (12 + k − 1), `CCV_LAT_LANE_BYP` (4), `CCV_LAT_RCU_KILL_DRAIN` (15) |
| Opcodes | [`params/ops.json`](../params/ops.json) and the generated `ccv_op_attr(opcode)`. The lane's decode reads it (RI-21 (4)) |
| **The LANE spec** | the LANE tab (link above). The live doc wins ([`design-snapshots/lane-spec.md`](design-snapshots/lane-spec.md), rev 52) |
| RCU's side: capture, bypass history, write-back, done slots | *CCV RCU Architecture*, tab Lane and memory paths ([`design-snapshots/rcu-arch-lane-memory.md`](design-snapshots/rcu-arch-lane-memory.md)). The write mask is `secmask(new dst width, dst_pos)` (RA 236) |
| What each op computes | ISA v1.9 at the pinned compiler (its operation map and encoding document): O-38, O-40 (sections), O-44 (dot products), O-53, O-56 and O-66 (narrow FP), O-70 (SFU error). ccv-sim's `NarrowFP.h`, `SfuMath.cpp` and `Interp.cpp`'s `dpLane` at the same pin |
| Why each decision is what it is | the register's RA and AR tabs (RA 218, RA 227-239, AR 530-548), CP-99, IS's answer to RA 222, and Daniel's rulings in the DA tab |
| Coding rules | [`rtl-coding-style.md`](rtl-coding-style.md) and CLAUDE.md |
| The nearest precedent | `sim/rcu/`, the lane's partner across `ccv_rcu_lane_ops` and `ccv_lane_rcu_res` |

## 3. Reading order (the first day)

1. **This file.**
2. **The LANE tab**, all of it:
   - Scope and ports, and the timing table;
   - Payloads;
   - What the stub does;
   - Internals, its structure table, narrow formats, SFU, and "Datapath
     variants and area";
   - Checks;
   - Contracts;
   - Questions.
3. **RCU's lane path,** in the RCU doc's Lane and memory paths tab and in
   `sim/rcu/`. Read what RCU sends at A+1 and A+2, and its bypass selects.
   Read its write-back at A+L−1 through LW, and its SFU write through SW.
4. **The stub, `class Lane` in `sim/skel/kernel.cpp`.** It is your head
   start, and its timing is not the spec's.
5. **ccv-sim's narrow FP and SFU** at the pin. Your model calls the same
   functions, so it rounds exactly as the oracle does.

## 4. Where the code goes

- **The kernels:** where TI's kernel tree puts them, with each control
  named in `check-kernel.sh` (TI matches each control to its failure
  message).
- **The model:** sim/lane/, behind the `makeLane` hook in
  `sim/skel/kernel.cpp`, which TI added as `makeRcu` and `makePca` were
  added (TI-870, with `makeSfu` and CLAUDE.md's start line for LI).
  - `CCV_LANE_IMPL=stub` (and `CCV_SFU_IMPL=stub`) keeps the stub selectable
    in both hosts. The hooks resolve weak model symbols, and the stub stays
    the default until the model passes M0.
  - LI appends its own files to `sim/skel/blocks.list` (TI-870).
  - IN maps sim/lane/ and sim/sfu/ in `tools/gate-scope.py`.
  - Unit tests run in IN's `lane_unit` gate section for sim/lane and
    sim/sfu, which lands with LI's first test commit (IN-90).
- **RTL: none yet.** RA's Phase 2 gives the module partition and port
  budgets. Three things will bind first:
  - **E1:** at LAT 7 (RA 260), Booth select and three 4:2 levels of the
    shared 32×32 array's tree (16 → 8 → 4 → 2 under the spec's 16-bit
    column rule: no column ever holds more than 16 bits; everything else
    rides the addend port of E2's 3:2), about 24.6 NGD on the spec's E1
    walk, after the front end (bypass, swizzle, extension, Booth recode)
    has moved into A+2 (about 19.3 of 22 on the spec's A+2 walk; the
    receive budget is about 18.5 on paper, Daniel's to set from this
    sketch). The partition kill's enables are decoded in A+2 and captured
    (about 94 flops a lane). The FMA's exponent difference is captured in
    carry-save form in A+2 and resolved in E1 under the alignment shift.
    Integer bypasses at 3 (Daniel, DA rev 174; AR 636): integer's own
    copy of E2's 3:2 and its own carry-propagate adder put its result in
    the E2/E3 cut flops (about 21.8 NGD for 32 bits, 23.8 for 64, with the
    field select and merge), which are one more bypass input in A+2.
    Write-back stays at `CCV_LAT_LANE`, and the int/FP bypass penalty is
    0. LANE's bypass classes: integer 3, FP 4, dp2 5 (latency 8), SFU.
  - **The 96-bit FP back-end:** LZA and normalise-before-add on the
    carry-save in E2, with the subnormal stop bit. **Synthesise E2 first**
    (RA 287): the spec's "E2, walked" puts it at about 30.6 against 25,
    and your E1 to E3 figures go to AR, which takes them to Daniel with
    OI's price; LANE stays at LAT 7, and dp2's E2a stands, until then
    (DA rev 172, AR 632). Then
    a compound add-round and specials in E3 (about 24.6, the spec's
    E3 walk, with the negative-sum complement). The merge with `merge_data` and the destination routing sit
    after the result flop, on the lane's out-side (about 3.0 against a 4 NGD sender budget; RA 286,
    AR 630, TI-1006).
    At LAT 8 (if Daniel declines RA 260) it is add and LZA in E3, then
    normalise, round, saturate and merge in E4.
  - **The result flop's two copies,** port and forward ages, each
    `(* keep *)`, each with its own copy of the merge.

  Report each one's depth from the model's structure as soon as you have
  it.
- **The SFU is its own block, `sfu`** (AR 550, RA 240-246), not part of the
  lane: 32 / `CCV_SFU_LANES` instances on RCU's side, with no kill. RCU
  sends the operands on `ccv_rcu_sfu_ops` (B1, RA 240), and the results go
  back on `ccv_sfu_rcu_res`, one served lane a cycle. Its tables are
  constant logic, not macros (AR 536): rcp, rsqrt (sqrt is derived from
  rsqrt), ex2, lg2, sincos. LI builds it (DA tab rev 154): the model in
  sim/sfu/ behind a `makeSfu` hook TI adds beside `makeLane`, with
  `CCV_SFU_IMPL=stub` keeping TI's stub selectable. It returns
  `sfu_result` right-aligned (RA 258) and passes an inactive lane's operand,
  old_dst's element, back unchanged (RA 257).
- **dp2 takes a dp2-only stage, E2a, at latency 8** (the spec's "dp2,
  walked"; Daniel, in session; RA 284, accepted in AR 629, OA 790, TI-1003
  and OI-512). E1 holds two of each product's shift levels (about 23.7);
  E2a the last level and the 5-to-2 reduction into dp2-only flops; E2
  takes the dp2 pair by AOI22 gating ahead of its 3:2 (E3, walked). A
  dp2 granted at t blocks a non-dp2 LANE op at t+1 on that LANE issue
  pipe; dp2 to dp2 runs at full rate. Its latency is
  `CCV_LAT_LANE_DP2` (8) and its bypass `CCV_LAT_LANE_DP2_BYP` (5).

## 5. The model, and how the RTL is verified against it

**Cycle-accurate** in how it drives its ports and when the interesting
events happen. It reads `CCV_LAT_LANE` and `CCV_LAT_SFU` from the
parameters, never as constants (M0 (4)), so the change from 7 to 8 moves no
code. The tab's timing table is authoritative. At L = `CCV_LAT_LANE`:

- **A+1:** the op's valid and the leads (`section_en`, `sec_pred_bit`)
  arrive.
- **A+2:** the payload arrives.
- **A+3:** capture, at 0 NGD. There are two groups:
  - `merge_data`, enabled by `section_en` alone;
  - operands and control, enabled by `section_en` and `sec_pred_bit`, and
    per unit class.

  E1 follows.
- **Last E stage, A+L−2:** the merge, per section, with `merge_data`.
  `result` is at the port at A+L−1, where RCU's LW writes it, and it is
  readable at A+L.
- **SFU:** none in the lane (AR 550). The sfu block's pass p gives
  `sfu_valid` at A+10+p and `sfu_result` at A+11+p (RA 244), with one done
  per op at the last pass (RA 249).
- **Forwarding:** the bypass mux is in A+2's receive stage, before the
  swizzle, and takes one of three flops into a port's section. The select's
  slot names the flop, the same for every class (RA 288, RA 289): 0 the
  E2/E3 cut flops (integer's result, age 3), 1 the result flop's forward
  copy, 2 the flop loaded from it a cycle later. Integer forwards at ages 3
  to 5, FP at 4 to 5, dp2 at 5 to 6 (slots 1 and 2, the same flops as FP a
  cycle later), so the mux decodes no class. The bypass history and its 16
  compares are RCU's, and `operand_byp` says which slot and lead.

**What it computes.** Each op is computed once, at E1, from the captured
operands, using ccv-sim's functions, never a lookup of the oracle's answer
(AR 544). The value is then carried to its stage. The format code maps to an
internal opcode of 9 bits.

- FP8 and FP4 are arithmetic per section (O-56).
- FP4 is rounded once to E2M1, never through E4M3 (AR 546).
- dp2 (BF16 and F16) is O-44's exact sum of both products and acc, rounded
  once (AR 551, RA 247). ccv-sim's 128-bit window is wrong for dp2.bf16
  until CP's fix (IS-30) reaches the pin; compute the exact value, never the
  window's.
- dp4 sums exactly in fixed point (39 bits for E4M3, 67 for E5M2) and
  rounds once.
- Integer dp4.* (4×INT8) and dp8.* (8×INT4) sum with the addend and wrap
  at 32 bits; .ss, .su, .us and .uu give each operand's signedness (ISA v1.9
  points 48-51, 56-59). The array's Booth encoding, partition modes and
  column-aligned dot products are in the spec tab's "Booth encoding and the
  partitioned array"; .uu is open there (B1).
- mul.hi uses the whole 32×32 product.

**What it writes.**

- No byte outside dst is written.
- Undefined dst bytes are zero.
- An inactive section returns `merge_data`, which is old_dst zero-extended.
- `sec_valid` covers dst only.
- A narrow op's `sec_pred_out` is its lead bit, and the predicate merges at
  A+L−1 with no forward.
- Under `FULL_ROW` = 1, `result` is zero above the new dst width.
- `CCV_OP_PRF_COPY` (511) passes its operand through.
- `srd` follows the tab's eight selectors: 0 and 2 OR in the lane index, and
  the rest pass the immediate through.

**Assertions** (LI's, in the model and later in the RTL):

- no byte outside dst written;
- `sec_valid` equal to the dst mask;
- `result` at its fixed latency;
- packed ops sharing one latency class, and no SFU op reaching the lane;
- a section with `sec_pred_bit` clear returning `merge_data`;
- an idle unit's inputs held (operand isolation);
- sim-only: when two dp2 terms lie below the window, the result is the same
  with the sticky's sign forced either way (AR 557, RA 254). Its control
  injects a flipped sign where it would decide.

**Checks** follow IN-82's form. Each has:

- (a) a script with a PASS line;
- (b) its negative controls, which must fail;
- (c) its inputs;
- (d) its kind.

The tab's Checks table lists them. The narrow-FP kernels' controls include a
lane that flushes subnormals, one that does not saturate, one that rounds
FP4 through E4M3, and one that sums dp2 in ccv-sim's 128-bit window
(RA 248; the hex values are RA 252 and RA 254, all matched by IS's exact
reference). Case (3), Pa = −Pb against acc 2^-149, stays a control (IS).
The O-38 check's control is a lane that writes its footprint (RA 236).
Never weaken a control to get green.

**Verification, in order:**

1. **The kernels,** green against ccv-sim with their controls failing.
2. **The model at M0** (AR 546 (c)):
   - every kernel on both hosts against ccv-sim's oracle, results plus
     invariants;
   - cycles against ccv-sim reported, with a PF row if they differ by more
     than 1%;
   - the mixed-width kernel (RI's) and LI's narrow-FP kernels green with
     their controls;
   - the O-38 asserts;
   - no `CCV_LAT_SFU` in the lane: it is the sfu block's.
3. **Module benches.**
4. **Block lock-step** at the ports.
5. **SV-hosted equivalence.**

## 6. Build order and exit criteria

| Phase | Build | Exit, and who reads the row |
|---|---|---|
| 0, setup | section 8 | roster, session home, handoff; check that TI's `makeLane` hook and job exist, and raise an `LI-n` row only for what they lack |
| 0a, kernels | the narrow-FP kernels and controls | each kernel green against the pinned ccv-sim, each control failing, every RNE tie, subnormal and saturation case hit. **RA reads it** |
| 0b, the LAT 7 sketch (RA 260, AR 572) | a synthesised RTL sketch of the FMA datapath's A+2 front end and E1 to E3 at LAT 7, dp2's path included, to the LANE tab's rev 55-56 cut; it is a measurement, not the RTL | check-ngd depth for A+2 (the receive budget Daniel sets from it), E1, E2 and E3, each against 25, and dp2's Pb shift. Until it is in, LAT\_LANE stays 7 and RA 230's LAT 8 is the fallback. **RA and AR read it; Daniel sets the budget** |
| 1, the model (M0) | sim/lane/ at the lane's ports: capture groups, forwarding, the E stages, merge, the assertions | section 5's M0 list on both hosts; TI flips `makeLane`'s default. **RA reads it** |
| 1b, the sfu model (M0) | sim/sfu/ at its ports, to the tab's sfu section: the pass counter and hold registers, S1 to S8, the inactive pass-through, the one-op-in-k assertion, the O-70 bound check | every SFU kernel (lnorm1, transp4, sfu2, sfu4, sfu8) on both hosts at k = 1, 2 and 4 against ccv-sim; TI's controls `sfu-poison-inactive` and a back-to-back issue failing; TI flips `makeSfu`'s default. **RA reads it** |
| 2 onward, the RTL | each module RA's Phase 2 lands | per module, a bench against the model, then check-cg and check-ngd at RA's budgets; then the block, lock-stepped in the SV top. **RA reads it** |

## 7. What LI waits on

| Item | Owner | Row | Default | Meanwhile |
|---|---|---|---|---|
| *Open:* `CCV_LAT_LANE` 7 or 8. LAT 8 costs S1 +0.84% and cm32 +2.06% (OI-428). Daniel keeps 7 pending vetting; RA 260 fits 7 with the front end in A+2 | Daniel rules on RA 260's receive end; AR reviews | RA 230, RA 260, OI-428, OA 685, AR 548 | 7 in the parameters | the model reads the parameter |
| `CCV_SFU_LANES` k = 4: decided. On OI's rerun, sfu4 is -0.36% and sfu8 +2.42% against k = 1, both under RA 256's 5% (OI-429) | TI sets it in the parameters (RA 261) | RA 239-246, RA 249, RA 256, RA 261, AR 550, OA 693, TI-853, OI-429 | k = 1 until TI applies RA 261 | the sfu model reads the parameter |
| *Open:* the area target, 1.65M GE and 52k flops for 32 lanes | Daniel | AR 548 (Q4) | a reference figure | report the model's structure counts |
| ccv-sim's dp2.bf16 fixed to O-44, and the pin that carries it | CP, then TI | IS-30, AR 551, RA 247-248 | the pinned ccv-sim, wrong under cancellation | write the dp2 kernels with exact expected values |
| RCU's write mask `secmask(new dst width, dst_pos)` in the model, and the mixed-width kernel | RI | RA 236 | the footprint, which is wrong for narrowing ops | the O-38 assert in the lane |
| `ccv_op_attr` attributes the lane decodes (function, format), the missing opcodes (sqrt, ex2, lg2, sin, cos, the cvt variants) and the stale parameter docs | TI | RA rows in TI-842's format, raised once the open items close | — | decode from the opcode name |
| The `makeLane` and `makeSfu` hooks and CLAUDE.md's start line for LI (done, TI-870); gate-scope.py and the `lane_unit` section (IN-90, with LI's first test commit); blocks.list entries | TI; IN; LI | RA 259 | — | unit tests |
| RA's Phase 2 (module partition, NGD budgets) | RA | — | — | the model |

## 8. Getting the session set up (first hour)

The same steps as [`rau-impl.md`](rau-impl.md) section 8, with these
changes:

- the prefix is `LI`;
- the handoff is `.claude/handoff/LI.md`;
- there is no daily task: an agent wakes for a notice or for Daniel
  (IN-38).

## 9. Working beside the others

- **RA** answers every architecture question and reviews each phase's exit
  row.
- **RI** builds RCU, the lane's only neighbour. Ask RA what RCU sends, and
  RI when its model sends it.
- **OI and OA** own the wakes that `CCV_LAT_LANE` and `CCV_LAT_SFU` set.
- **IS and CP** own what each op computes. A disagreement with ccv-sim is a
  row to IS, never a lane-side fix.
- **TI** applies schema, parameter, opcode, stub and gate-mapping changes.
- **IN** owns the gate and the check format.
- **Daniel** starts this session and reads the DA-tagged rows.
