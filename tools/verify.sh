#!/usr/bin/env bash
# The gate. Everything that can be checked, checked.
#
# §8: "CI is a Stage 1 concern, not a Stage 7 one... Stand up the harness
# alongside Stage 1c (it needs the event schema and nothing else), and add
# each stage's exit criteria to it as that stage defines them. On a solo
# project this is the single piece of infrastructure whose absence compounds
# fastest."
#
# And: "A stage is not done because it feels done. ANYTHING THAT CAN BE A
# SCRIPT SHOULD BE -- on a solo project, criteria requiring a manual checklist
# decay to nothing, so exit checks belong in the regression, not in
# discipline."
#
# So this file grows one section per stage as that stage defines its criteria.
# Stages not yet reached are listed as pending rather than omitted, because a
# gate that silently covers less than it appears to is worse than a short one.
#
# Usage:
#   tools/verify.sh          the gate
#   tools/verify.sh --full   also regenerate the Stage 1a matrix from the
#                            tools themselves (minutes, not seconds)
#   tools/verify.sh --cached for an intermediate run: keep the Yosys netlists
#                            earlier runs made (build/synth-cache, keyed by
#                            everything a run reads). Its result reads
#                            "CACHED PASS", never "PASS": the gate for a push
#                            is the default, every netlist built clean.
#   tools/verify.sh --changed <base>
#                            a working-branch push's gate (OI-95; DA,
#                            2026-10-31): the build/synth-cache earlier runs
#                            left (as --cached), and only the sections
#                            tools/gate-scope.py names for the change since
#                            <base>, with the ones they wait on; the
#                            generators, the staleness check, the toolchain,
#                            lint and the interface checks always. Its result
#                            reads "SCOPED PASS", never "PASS". The daily
#                            sweep's merge, every release and the nightly run
#                            the default: every section, every netlist clean.
#   tools/verify.sh --only a,b / --skip a,b
#                            only these sections, or all but these (beside
#                            --changed: within its scope). A section whose
#                            `after` one is left out is refused. The result
#                            reads "PARTIAL PASS": half of a gate split across
#                            containers (OI-101; DA, 2026-11-01), which
#                            tools/gate-combine.py joins for gate-push.
#                            Every run writes build/verify/manifest.json: the
#                            commit, its tree, each section's outcome and
#                            log hash; tools/gate-export.sh packs it.
#   tools/verify.sh --resume (or CCV_RESUME=1, which the wrappers pass on)
#                            after a restart killed a run (IS-27): the
#                            sections that run passed are carried over, if
#                            it ran the same commit and tree, committed,
#                            with the same arguments; the rest run again.
#                            A full run keeps build/synth-cache only if that
#                            run's own clear made it (its .gate marker), so
#                            every netlist is still this gate's own. Its
#                            result reads "RESUMED PASS" (or RESUMED before
#                            whatever it would read) and names the count.
#   CCV_JOBS=n               sections run n at a time after the generators
#                            (default: every core; 1 is the serial gate).
#                            Each section's log is build/verify/<job>.log.
#   CCV_KEEP_BUILD=1         keep each section's build directory (owns,
#                            below), which is otherwise removed once the
#                            section passed and every section that reads it
#                            is done (DA, 2026-11-09). A failed section's
#                            stays. CCV_KEEP_UNIT_BUILD=1 keeps check-cg's
#                            and check-ngd's per-unit work directories.
set -uo pipefail
cd "$(dirname "$0")/.."
# Every Yosys the gate runs, SymbiYosys's included, is the strict one: the
# warnings that mean a netlist is not the RTL fail the run (OI-44).
export PATH="$PWD/tools/shim:$PATH"

FULL=0
CACHED=0
BASE=""
ONLY="" SKIP=""
RESUME=${CCV_RESUME:-0}
CCV_ARGS=("$@")
while [ $# -gt 0 ]; do
  case "$1" in
    --full)    FULL=1 ;;
    --cached)  CACHED=1 ;;
    --changed) [ $# -ge 2 ] || { echo "verify: --changed needs a base" >&2; exit 2; }
               BASE=$2; CACHED=1; shift ;;
    --only)    [ $# -ge 2 ] || { echo "verify: --only needs sections" >&2; exit 2; }
               ONLY=$(echo "$2" | tr ',' ' '); shift ;;
    --skip)    [ $# -ge 2 ] || { echo "verify: --skip needs sections" >&2; exit 2; }
               SKIP=$(echo "$2" | tr ',' ' '); shift ;;
    --resume)  RESUME=1 ;;
    *) echo "usage: $0 [--full] [--cached] [--changed <base>] [--only a,b] [--skip a,b] [--resume]" >&2; exit 2 ;;
  esac
  shift
done
# Room for this run, before anything detaches or builds (Daniel,
# 2026-12-16): gates ran out of disk partway, each failure read as whichever
# section hit it first. tools/disk-preflight.py refuses a run the disk
# cannot hold, from what earlier runs of its mode used, and names the
# worktrees whose build/ could go (CCV_RECLAIM=1 clears the idle ones).
DISKMODE=full
[ "$CACHED" = 1 ] && DISKMODE=cached
# A scoped run that synthesises (cg, ngd, or ALL) keeps its own records:
# its need is not a light scoped run's (WI-84).
[ -n "$BASE" ] && { DISKMODE=$(python3 tools/disk-preflight.py mode --base "$BASE") || DISKMODE=synth; }
[ -n "$ONLY$SKIP" ] && DISKMODE=partial
python3 tools/disk-preflight.py check --mode "$DISKMODE" || exit 1
# A long run never runs under its caller (tools/detach.sh; DA, 2026-11-13):
# it detaches and returns; tools/gate-wait.sh waits for it.
. "$(dirname "$0")/detach.sh"; ccv_detach "$0" ${CCV_ARGS[@]+"${CCV_ARGS[@]}"}
# What the run uses: free space sampled until this shell exits, recorded
# with the result (the next preflight's need) and shown in it.
DISKLOG=${CCV_LOGDIR:-$HOME/ccv-logs}
mkdir -p "$DISKLOG"
DISKW="$DISKLOG/disk-watch-$$.json"
python3 tools/disk-preflight.py watch --parent $$ --out "$DISKW" >/dev/null 2>&1 </dev/null &


fail=0
section() { printf '\n== %s ==\n' "$1"; }
run() {
  local name="$1"; shift
  if "$@"; then :; else
    printf '  -> %s FAILED\n' "$name"
    fail=1
  fi
}

section "toolchain"
missing=""
for t in verilator iverilog yosys sby cvc5 python3 g++; do
  printf '  %-12s ' "$t"
  if command -v "$t" >/dev/null 2>&1; then
    echo present
  else
    echo MISSING
    missing="$missing $t"
  fi
done
if [ -n "$missing" ]; then
  echo "  run tools/setup-toolchain.sh --$missing"
  echo "  (checks needing a missing tool SKIP rather than fail, so a partial"
  echo "   environment still gates what it can)"
fi
# Before anything builds: make tracks sources, not the Verilator that
# compiled them, so a build/ another version made is cleared (OI-40).
run "build/ made by this Verilator" python3 tools/build-stamp.py
run "another Verilator's build/ refused" python3 tools/build-stamp.py --selftest
run "a fetched synthesis cache is checked before use" python3 tools/cache-fetch.py --selftest
# The disk preflight refuses a run the disk cannot hold, reclaims only idle
# worktrees, and the result names a run that ran out (Daniel, 2026-12-16).
run "a run the disk cannot hold is refused before it starts" python3 tools/disk-preflight.py --selftest
# OI's 5.020 miscompile (an if/else of two function calls in an always_ff),
# frozen with its flop in both forms: the pinned Verilator must compile both
# alike, and a planted difference must be caught (OI-40).
run "this Verilator compiles OI's 5.020 miscompile right" ./tools/check-vl-reorder.sh
# Yosys's warnings that mean the netlist is not the RTL (bits set to undef,
# an implicit net, conflicting drivers, an undriven read, a loop) fail every
# run: each provoked by a fixture that plain Yosys passes (OI-44).
run "Yosys, strict, everywhere the gate runs it" ./tools/check-yosys-strict.sh --gate

section "documentation"
# Docs decay more quietly than code: a drifted count or a dangling reference
# still reads as authoritative. Both happened during Stage 1.
run "docs consistent" ./tools/check-docs.sh

section "generated artifacts"
# Generate first, then check. Two reasons for doing both rather than either:
#
#   * Generated files are gitignored build products, so a fresh clone has
#     none. Checking alone would fail on every new container, which is the
#     fastest way to teach someone to skip the gate.
#   * Running the generator and THEN asserting nothing further changed also
#     catches a non-deterministic generator -- one whose output depends on
#     dict ordering, say. That would show up downstream as a schema hash that
#     drifts on its own, which is a genuinely confusing thing to debug.
run "generate event schema" python3 tools/gen-event-schema.py
run "generate parameters"   python3 tools/gen-params.py
run "generate interfaces"   python3 tools/gen-interfaces.py
run "generate payload spec" python3 tools/gen-payload-spec.py
run "event schema stable"   python3 tools/gen-event-schema.py --check
run "parameters stable"     python3 tools/gen-params.py --check
run "derived params refuse drift" python3 tools/gen-params.py --selftest
# The opcode table (RI-21 (4)): kOps for the skeleton and ccv_ops_pkg for
# an RTL decode, from params/ops.json, whose rows are append-only.
run "generate opcode table" python3 tools/gen-ops.py
run "opcode table stable"   python3 tools/gen-ops.py --check
run "opcode table refuses a moved row" python3 tools/gen-ops.py --selftest
# The CSR map (Q-59; AR 519-521, TI-800..805): ccv_csr_pkg and ccv_csr.h
# from params/csr_map.json, each window's words, fields, access and reset.
run "generate csr map"      python3 tools/gen-csr.py
run "csr map stable"        python3 tools/gen-csr.py --check
run "csr map refuses a bad word" python3 tools/gen-csr.py --selftest
run "ISA-sourced params match the pinned ISA" python3 tools/check-isa-params.py
run "ISA params that should fail do" python3 tools/check-isa-params.py --selftest
run "interfaces stable"     python3 tools/gen-interfaces.py --check
run "rates refuse drift"     python3 tools/gen-interfaces.py --selftest
# docs/payload-spec.md is generated but TRACKED, unlike the rtl/sim ones --
# it is the per-block sessions' worklist, so it has to be readable on GitHub
# without running anything. Being generated is what stops it disagreeing with
# the schema, which is the failure that would make it worse than no spec.
run "payload spec stable"   python3 tools/gen-payload-spec.py --check
# Which numbers are still made up is a BUILD ARTIFACT rather than something
# anyone has to remember -- the payload-widths pass made that a requirement,
# and a requirement nobody can forget to meet is one the gate produces.
run "generate trust report" python3 tools/gen-trust-report.py
run "trust report stable"   python3 tools/gen-trust-report.py --check
run "generate skel wiring"  python3 tools/gen-skel.py
run "skel wiring stable"    python3 tools/gen-skel.py --check
# Through stub.h, which needs the wiring: C++ and SV agree per opcode.
run "opcode table: C++ and SV agree" python3 tools/gen-ops.py --crosscheck
run "generate SV top"       python3 tools/gen-top.py
run "SV top stable"         python3 tools/gen-top.py --check
# The walkthrough can be checked whole only at the end, from the builds the
# sections make; the inputs that most often move it are fingerprinted into it
# and checked here, in seconds (DA, 2026-10-23). tools/regen.sh rewrites it.
run "walkthrough inputs current" python3 tools/gen-walkthrough.py --check-inputs
run "walkthrough from other inputs refused" python3 tools/gen-walkthrough.py --check-inputs --selftest
# A generator that stops writing a file must not leave it behind, or the
# globs that build from these directories go on compiling it, and only a
# fresh checkout sees the difference (OI-40). Each generator prunes its own;
# a file no generator owns is removed here, after all of them have run.
run "stale generated files removed" python3 tools/genout.py
run "generated dirs hold only generated files" python3 tools/genout.py --check
run "stale generated files refused" python3 tools/genout.py --selftest

# == The sections after the prelude, one job each ==========================

job_s1a() {
  section "Stage 1a -- tool-support spike"
  # Every Stage 1 conclusion is a measurement of a third-party tool, and some
  # decisions exist BECAUSE of a limitation. Two cheap checks here; the full
  # re-measure is --full, and runs in CI on a schedule.
  run "toolchain versions pinned" ./tools/check-toolchain.sh
  run "1a exit criteria" ./tools/check-1a.sh
  # The long tools detach and gate-wait waits (DA, 2026-11-13), with controls.
  run "long tools detach; gate-wait waits" ./tools/check-detach.sh
  if [ "$FULL" = "1" ]; then
    run "matrix unchanged since last measured" python3 tools/check-matrix-drift.py
  fi
}

job_s1b() {
  section "Stage 1b -- assertion primitive library"
  run "1b exit criteria" ./tools/check-1b.sh
}

job_s1c() {
  section "Stage 1c -- event schema mechanism"
  run "1c exit criteria" ./tools/check-1c.sh
  # A test catches a broken emit path; only calibration catches a systematic
  # one-cycle offset, which at correlation reads as a design divergence.
  run "emit-path calibration" ./tools/check-emit-calib.sh

  run "trace identity view" python3 tools/check-trace-ids.py
}

job_s1d() {
  section "Stage 1d -- coding style and lint"
  run "1d exit criteria" ./tools/check-1d.sh
}

job_iface() {
  section "Interface checker convention"
  run "interface convention" ./tools/check-if.sh
  # The gate's own joins, cheap, in a section every run takes (OI-95, OI-101).
  run "gate scope map" python3 tools/gate-scope.py --selftest
  # Every budget in its own block's rtl/<blk>/budget/, every override in its
  # rtl/<blk>/waivers/ (2026-12-25): gate-scope reruns only that block, so an
  # entry for another block's module, a file outside its directory, or an
  # entry left in an rtl/<name>.json index would escape it.
  run "budgets and overrides in their own block's directories" python3 tools/ccv_budget.py --check
  run "a budget or override outside its block's directory is refused" python3 tools/ccv_budget.py --selftest
  run "split gate join" python3 tools/gate-combine.py --selftest
  run "sweep merge settles by history only" tools/sweep-merge.sh --selftest
  # Its control (PI-14): no temp dir, and the fixture refuses to build
  # anywhere else, leaving this worktree untouched.
  run "sweep merge fixture fails closed" sh -c 'h=$(git status --porcelain); ! TMPDIR=/nonexistent/ccv tools/sweep-merge.sh --selftest >/dev/null 2>&1 && [ "$(git status --porcelain)" = "$h" ]'
  run "sweep integrator drops a conflict; pushes carry a release" ./tools/check-sweep.sh
  run "resumed gate carries only what passed on this tree" python3 tools/gate-resume.py --selftest
  run "heavy sections never side by side; overlap caught" python3 tools/gate-apart.py --selftest
  # Where the gate's time goes (Daniel, 2026-12-19): a report, never a
  # verdict; its parser, charges, records and flush hold on a fixture with
  # five controls. Every agent's gate-push records its gates in
  # docs/gate-times/<PREFIX>.jsonl: each line a record, in its own file.
  run "gate time report reads sections, scope and charges" python3 tools/gate-times.py --selftest
  run "gate time records each in its own agent's file" python3 tools/gate-times.py check
  run "register notices carry SWEEP-n and SW-n" python3 .claude/skills/register/notice.py selftest
}

job_xprop() {
  section "X-propagation"
  run "x-prop differential" ./tools/check-xprop.sh
}

job_ctech() {
  section "Clock gating -- the ctech layer and the block gate"
  # rtl/ctech/: every view the same cells and ports; the gate synthesised with
  # each library view is ONE library ICG and no latch; the simulation view is
  # refused by synthesis, glitch-free on both simulators with the enable moving
  # in either phase, and identical to the sky130 cell's own model; mutants
  # without a proper latch must fail. The gate's behaviour is proved in the
  # formal section.
  run "ctech and clock gate" ./tools/check-ctech.sh
}

job_cg() {
  section "Local clock gating -- CG-1 to CG-5, RST-1"
  # docs/rtl-coding-style.md, "Local clock gating" (Daniel, 2026-10-16): every
  # register behind a named enable (CG-1), every enable cone within
  # CCV_NGD_CG_EN NGD (CG-2) and from the module's own flops only (CG-5,
  # 2026-10-18), the reset flopped before any use (RST-1), every repeater the
  # design instantiates a unit of its own, every enable group's DCGE at least
  # CCV_DCGE_MIN_PCT in the idle, medium and high scenarios (CG-3), measured on
  # the netlist with each bench's trace replayed into it. Waivers in
  # rtl/cg-waivers.json, the ratchet in rtl/cg-ratchet.json. The controls run
  # the same pipeline on test/cg/fixtures/ and must each be caught.
  run "local clock gating" python3 tools/check-cg.py
  run "clock gating that should fail does" python3 tools/check-cg.py --selftest
}

job_ngd() {
  section "Logic depth -- NGD-1 to NGD-7"
  # Daniel, 2026-10-17 (docs/rtl-coding-style.md, "Logic depth"): 25 NGD of
  # logic between flops; each module port 12 a side by default, the
  # architect's budgets beside a module's RTL (<module>.ngd.json) where a port
  # needs more; nothing straight through a module, not even a wire, nor logic
  # in a parent between its children (2026-10-18), inner helpers timed as
  # their parent's logic, and held alone to 16 until a module instantiates
  # them (2026-10-19); a register driving an output held on every path it
  # starts to that output's budget, a copy each (* keep *) the remedy
  # (2026-10-19); an
  # assembled block converged from those files level by level, then timed
  # whole, its ports registered on both sides. Each module at its
  # units' parameters, mapped by ABC; the timing pass must agree with ABC's
  # own longest path.
  run "logic depth" python3 tools/check-ngd.py
  run "logic depth that should fail does" python3 tools/check-ngd.py --selftest
}

job_clockgate() {
  section "Clock gating (exploratory)"
  # Synthesis is deferred (§6), and nothing depends on this. It is in the gate
  # for two seconds of runtime because an artifact outside the gate rots, and
  # what it protects is a design direction rather than a build product.
  run "clock gating" ./tools/check-clockgate.sh
}

job_skel() {
  section "Stage 3 -- skeleton (S0: plumbing)"
  # The whole machine wired from the schema, every block an exerciser stub,
  # every slot judged by the Verilated SV checker. S0 proves the machine is
  # connected before any block does anything real; vadd end to end is S1.
  run "skeleton plumbing" ./tools/check-skel.sh
}

job_kernel() {
  section "Stage 3 -- skeleton (S1: vadd)"
  # vadd on functional stubs over the real channel path, final register file
  # and memory compared with ccv-sim's, each clean result paired with a control
  # that must fail. After S0, which builds the binary.
  run "vadd through the machine" ./tools/check-kernel.sh
}

job_ooe_unit() {
  section "Stage 4b -- OOE model unit tests (sim/ooe/)"
  # The paths no S1 kernel reaches yet: squash, deferred free, L1 cancel and
  # replay, bypass groups, several warps, demotion, kill, faults, barriers.
  # The harness's own controls must each be caught, and are held by name.
  run "OOE unit tests" ./tools/check-ooe-unit.sh
}

job_rcu_unit() {
  section "RCU model unit tests (sim/rcu/; RI-2)"
  # The RCU model's own harness, and its named controls; the model is the
  # kernels' default since RI's M0 (CCV_RCU_IMPL=stub selects the stub).
  run "RCU unit tests" ./tools/check-rcu-unit.sh
}

job_miu_unit() {
  section "MIU model unit tests (sim/miu/; MI-1)"
  # MI's own harness; the model is the kernels' default in both hosts since
  # MI's M0 (the makeMiu flip, TI-911), and CCV_MIU_IMPL=stub selects the stub.
  run "MIU unit tests" ./tools/check-miu-unit.sh
}

job_dcu_unit() {
  section "DCU model unit tests (sim/dcu/; DI-1)"
  # DI's own harness; CCV_DCU_IMPL=model selects the model in both hosts,
  # the stub staying the kernels' default until DI's M0.
  run "DCU unit tests" ./tools/check-dcu-unit.sh
}

job_pca_unit() {
  section "PCA model unit tests (sim/pca/; PI-1)"
  # PI's own harness, its PASS line and test count held (TI-749);
  # PCA's model is the kernels' default in both hosts since TI's 5ade4d82
  # (TI-780); CCV_PCA_IMPL=stub selects the stub.
  run "PCA unit tests" ./tools/check-pca-unit.sh
}

job_syu_unit() {
  section "SYU model unit tests (sim/syu/; SI-4, IN-81)"
  # SI's own harness: its PASS line, its controls line and its last line
  # held, each at SI's count (tools/check-syu-unit.sh); the judge's own
  # selftest first, every broken log caught.
  run "SYU unit selftest" ./tools/check-syu-unit.sh --selftest
  run "SYU unit tests" ./tools/check-syu-unit.sh
}

job_fet_unit() {
  section "FET model unit tests (sim/fet/; FA-25, IN-88, FI-14)"
  # FI's own harness: its tests line, its controls line (each control
  # caught) and its last line held, N = tests + controls at FI's count
  # (tools/check-fet-unit.sh); the judge's own selftest first.
  run "FET unit selftest" ./tools/check-fet-unit.sh --selftest
  run "FET unit tests" ./tools/check-fet-unit.sh
}

job_dec_unit() {
  section "DEC model unit tests (sim/dec/; FA-25, IN-88, EI-14)"
  # EI's own runner, which holds its minimums itself: its exit and its
  # exact last line held (tools/check-dec-unit.sh); the judge's selftest
  # first.
  run "DEC unit selftest" ./tools/check-dec-unit.sh --selftest
  run "DEC unit tests" ./tools/check-dec-unit.sh
}

job_dec_rtl() {
  section "DEC RTL benches (EI's test/dec/run-rtl.sh; FA-33)"
  # Each DEC RTL module (DEC D13: dec_slot, dec_emit, dec_ctl, ccv_dec)
  # under Verilator against the model, its controls caught; until rtl/dec/
  # holds a module its line says 'no DEC RTL yet', and RTL without its bench
  # script fails (a control holds that rule every run).
  run "DEC RTL benches" ./tools/check-dec-rtl.sh
}

job_syu_rtl() {
  section "SYU RTL benches (SI's test/syu/run-rtl.sh; SI-10)"
  # Each SYU RTL module under Verilator, assertions on, replayed over the
  # SYU model's own traces, the bench's control and its mutants caught;
  # until rtl/syu/ holds a module its line says 'no SYU RTL yet', and RTL
  # without its bench script fails (a control holds that rule every run).
  # Its build root is build/syu-rtl, never syu_unit's build/syu.
  run "SYU RTL benches" ./tools/check-syu-rtl.sh
}

job_dec_formal() {
  section "DEC formal (EI's test/dec/run-formal.sh; FA-33)"
  # EI's proofs, as its script stands; 'no DEC RTL yet' or 'no DEC proofs
  # yet' until each exists. Lint, stages, check-cg and check-ngd read
  # rtl/dec/ from its first module whatever this says.
  run "DEC formal" ./tools/check-dec-formal.sh
}

job_pca_stats() {
  section "PCA statistics (test/pca/run-stats.sh; WA rev 81 L7, IN-22)"
  # PI's L7 check: the model's counters against its ports and events on the
  # M0 runs, a kill sweep and three controls, its line held (MIN_RUNS,
  # CONTROLS); the wrapper's own selftest first. Reads skel's binary and
  # kernel's oracles.
  run "PCA stats selftest" ./tools/check-pca-stats.sh --selftest
  run "PCA stats" ./tools/check-pca-stats.sh
}

job_pca_formal() {
  section "PCA formal (test/pca/run-formal.sh; TI-711 (4))"
  # PI's proofs and mutants; until rtl/pca/ holds the block it proves
  # nothing and its line says so (TI-749).
  run "PCA formal" ./tools/check-pca-formal.sh
}

job_rau_unit() {
  section "RAU model unit tests (sim/rau/; WI-1)"
  # WI's own harness, its line held exactly; until sim/rau/run-tests.sh
  # exists it says 'no RAU model yet' and passes, checking nothing (task
  # 118). CCV_RAU_IMPL=model selects the model in both hosts, the stub
  # staying the kernels' default until WI's M0.
  run "RAU unit tests" ./tools/check-rau-unit.sh
}

job_ooe_rtl() {
  section "Stage 4c -- OOE RTL (rtl/ooe/)"
  # Each OOE RTL module in lockstep with the model code it implements, at the
  # parameters' sizes, with the harness's controls each caught.
  run "OOE RTL == model" ./test/ooe/run-rtl.sh
}

job_rcu_rtl() {
  section "RCU RTL benches (RI's test/rcu/run-rtl.sh)"
  # Each RCU RTL module under Verilator, assertions on, against its value
  # model, at the units' sizes (the 32-row slice; --full's 192-row one stays
  # RI's local loop), with each bench's named controls each caught.
  run "RCU RTL benches" ./test/rcu/run-rtl.sh
}

job_miu_rtl() {
  section "MIU RTL benches (MI's test/miu/run-rtl.sh; MI-16)"
  # Each MIU RTL module under Verilator, assertions on, against its value
  # model at its units' sizes, with each bench's named controls each caught.
  run "MIU RTL benches" ./test/miu/run-rtl.sh
}

job_rau_rtl() {
  section "RAU RTL benches (WI's test/rau/run-rtl.sh; WI-45)"
  # Each RAU RTL module under Verilator, assertions on, against its value
  # model at its units' sizes, with each bench's named controls each caught;
  # until rtl/rau/ holds a module its line says 'no RAU RTL yet'.
  run "RAU RTL benches" ./tools/check-rau-rtl.sh
}

job_pca_rtl() {
  section "PCA RTL benches (PI's test/pca/run-rtl.sh; PI-20)"
  # Each PCA RTL module under Verilator, assertions on, against its value
  # model, the PCA model's own runs replayed through it (pca-test
  # --div-trace), and each bench's named controls and mutants caught.
  run "PCA RTL benches" ./tools/check-pca-rtl.sh
}

job_dcu_rtl() {
  section "DCU RTL benches (DI's test/dcu/run-rtl.sh; DI-24 (4), DI-27)"
  # Each DCU RTL module under Verilator, assertions on, against its value
  # model at its units' sizes (dcu_bctl at three seeds), with each bench's
  # named controls each caught.
  run "DCU RTL benches" ./test/dcu/run-rtl.sh
}

job_rcu_ls() {
  section "RCU block -- ccv_rcu in lock-step with the model (RI's test/rcu/run-lockstep.sh)"
  # RI's block lock-step (RI-36, RI-37; it replaced TI's rcu_blk): every
  # oracle kernel on the skeleton with the RCU model, its ports dumped and
  # replayed into the assembled ccv_rcu under Verilator, assertions on, every
  # output compared every cycle under its care masks, with RI's controls init
  # and opnd caught; then TI's control corrupt-output (one compared output
  # flipped at a cycle the clean replay matched, caught at that cycle and
  # port). After the skeleton, whose binary writes the dumps, and check-kernel,
  # whose oracles it runs; its own build in build/rcu-ls.
  run "RCU block == model" ./test/rcu/run-lockstep.sh
  run "RCU lock-step control corrupt-output" ./tools/rcu-ls-corrupt.py build/rcu-ls/k/vadd.vcd
}

job_top() {
  section "SV top -- rtl/top/ (generated, tracked)"
  # The same machine as SystemVerilog: 45 stub blocks wired by the 103 channel
  # instances, with the checker bank under CCV_CHECK. After the skeleton, which
  # builds the binary whose wiring this is compared against.
  run "SV top" ./tools/check-top.sh
}

job_formal() {
  section "Formal proofs -- one credited link, and the block clock gate"
  # test/formal/fv_link.sv by PDR: data, overflow, one credit per message,
  # conservation and every checker property with no assumption; bounded
  # response under a draining receiver; full bandwidth at the credit-loop depth
  # (Q-43) -- each with a mutant that must be refuted, and witnesses that the
  # traffic the proofs are about happens.
  # Then the block clock gate on the multiclock model: a clean gated clock with
  # the enable free to move at any step, the cycle behaviour against a history
  # model, and both halves of Q-33 -- mutants and witnesses likewise.
  run "formal proofs" ./tools/check-formal.sh
}

job_phys() {
  section "Physical primitives -- sequential repeater"
  # rtl/phys/ccv_common_rpt.sv through N = 0..4 stages on both simulators, the
  # checker at three points along the link, its enables on the Yosys netlist,
  # and mutants that must each be caught -- one of them only by the netlist.
  run "sequential repeater" ./tools/check-phys.sh
}

job_svh() {
  section "SV-hosted C++ -- the skeleton's blocks inside the SV top"
  # The same top built from rtl/top/dpi/ shims: every block the C++ skeleton's,
  # every connection the generated Verilog's. Every S1 kernel and every kernel
  # control must come out as the C++ host runs them, and one block one cycle
  # late must not. After the skeleton and the kernels, whose runs it compares.
  run "SV-hosted C++" ./tools/check-sv-hosted.sh
}

job_links() {
  section "Hardening wrappers -- params/links.json"
  # The design's own links.json repeats nothing yet. A busy split -- links
  # repeated at both ends, feedthroughs, lockstep lanes, EXTERNAL -- is built in
  # a copy of the tree and must pass the top-level rule, the S0 suite, the
  # wiring trace, every kernel, and SV-hosted == C++-hosted; malformed
  # configurations must each be refused by name.
  run "wrappers and links" ./tools/check-links.sh
}

job_walkthrough() {
  section "Walkthrough -- docs/walkthrough.md"
  # One kernel through the whole machine, every listing produced by running the
  # binaries built above (ccv-skel, the SV-hosted build, the oracle records) and
  # the prose's named properties checked against their sources. After every
  # section it reads from.
  if command -v verilator >/dev/null 2>&1; then
    run "walkthrough current" python3 tools/gen-walkthrough.py --check
  else
    echo "  SKIP -- verilator not installed (the walkthrough runs its builds)"
  fi
}

job_vlint() {
  section "Verilator lint"
  # The generic checks the project linter deliberately does not reimplement:
  # width mismatches, inferred latches, unused and undriven signals.
  if command -v verilator >/dev/null 2>&1; then
    vfail=0
    # file:define -- the credit checker is linted with and without CCV_TRACE,
    # because the trace sideband changes its port list and each variant is a
    # build someone will run.
    for spec in test/smoke/ccv_assert_smoke.sv: rtl/if/ccv_common_chk_credit.sv: \
                rtl/if/ccv_common_chk_credit.sv:CCV_TRACE rtl/if/ccv_common_chk_atomic.sv: \
                rtl/if/ccv_common_chk_lockstep.sv: rtl/if/ccv_common_chk_lockstep.sv:CCV_TRACE \
                rtl/if/ccv_common_chk_binding.sv: rtl/if/ccv_common_chk_outstanding.sv: rtl/if/ccv_common_chk_notice.sv: \
                rtl/if/ccv_common_chk_wake.sv: rtl/if/ccv_common_chk_hold.sv: rtl/clk/ccv_common_clk.sv: rtl/clk/ccv_common_array_cg.sv: \
                rtl/common/ccv_common_array_scan.sv: \
                rtl/macro/ccv_common_sram_1rw.sv: rtl/macro/ccv_common_rf_1r1w.sv: \
                rtl/macro/ccv_common_rf_1r1w_be.sv: rtl/common/ccv_common_secded_enc.sv: \
                rtl/common/ccv_common_secded_syn.sv: rtl/common/ccv_common_secded_fix.sv: \
                rtl/common/ccv_common_cr_nxt.sv: rtl/common/ccv_common_cr_go.sv: \
                rtl/common/ccv_common_cr_dst.sv:; do
      f=${spec%%:*}; def=${spec#*:}
      top=$(basename "$f" .sv)
      [ "$top" = "ccv_assert_smoke" ] && top=dut
      if ! verilator --lint-only --assert -Wall -Wno-DECLFILENAME \
           -Wno-TIMESCALEMOD ${def:+-D$def} \
           -Irtl/include -Irtl/generated --top-module "$top" -y rtl/common \
           rtl/ccv_assert_pkg.sv $(python3 tools/ccv_ctech.py) "$f" >/tmp/vlint.$$ 2>&1; then
        echo "  $f${def:+ (+$def)}:"; sed 's/^/    /' /tmp/vlint.$$ | head -12; vfail=1
      fi
      rm -f /tmp/vlint.$$
    done
    [ "$vfail" = "0" ] && echo "  clean" || fail=1
  else
    echo "  SKIP -- verilator not installed"
  fi
}

# == The pool ===================================================================
# Everything above is the prelude, serial and in order: the toolchain, then
# the generators every check reads. What follows is one job per section, run
# CCV_JOBS at a time (default: every core), each into its own log, printed
# whole in the order written here, with the seconds it took, as soon as it
# and every job before it are done. A job waits for the jobs it reads from
# (after:), and none shares a build directory with another that may run
# beside it. CCV_JOBS=1 is the serial gate.
JOBS="${CCV_JOBS:-$(nproc 2>/dev/null || echo 1)}"
case "$JOBS" in ''|*[!0-9]*|0) echo "verify: CCV_JOBS must be a positive count"; exit 2 ;; esac
# Print order. Each section's own comment says what it reads from.
ORDER="s1a s1b s1c s1d iface xprop ctech cg ngd clockgate skel kernel ooe_unit rcu_unit miu_unit dcu_unit rau_unit pca_unit syu_unit fet_unit dec_unit pca_stats ooe_rtl
       rcu_rtl miu_rtl dcu_rtl rau_rtl pca_rtl syu_rtl dec_rtl rcu_ls top formal pca_formal dec_formal phys svh links walkthrough vlint"
# Start order: the longest chain first, then the longest jobs, then the rest.
START="skel ngd cg ooe_rtl formal kernel pca_stats links svh top ctech phys rcu_rtl rcu_ls dcu_rtl miu_rtl rau_rtl pca_rtl syu_rtl iface xprop s1c s1b
       s1d ooe_unit rcu_unit miu_unit dcu_unit rau_unit pca_unit syu_unit fet_unit dec_unit dec_rtl pca_formal dec_formal s1a clockgate walkthrough vlint"
declare -A after=(
  [kernel]="skel"          # the binary check-skel builds
  [top]="skel"             # its wiring dump
  [svh]="skel kernel"      # both, and the oracles check-kernel makes
  [links]="kernel"         # the oracles, copied into its split tree
  [pca_stats]="skel kernel" # the binary and the oracles its runs read
  [rcu_ls]="skel kernel"   # the binary that writes the port dumps, the oracles it runs
  [walkthrough]="skel kernel svh"
)
# The build directory each section alone writes, removed once it passed
# and every job that names it in `after` is done (DA, 2026-11-09: a gate's
# build/ peaked near 25 GB and twice filled the disk), unless
# CCV_KEEP_BUILD=1; a failed section's stays, for its triage. Nothing after
# the pool reads these (the walkthrough reads skel's, kernel's and svh's,
# which are not here), nor does tools/gate-export.sh, which packs
# build/verify and build/synth-cache, never removed here.
declare -A owns=(
  [cg]="build/cg"               # check-cg's units, structural reads, fixtures
  [ngd]="build/ngd"             # check-ngd's, its structural reads too
  [ooe_rtl]="build/ooe-rtl"
  [rcu_rtl]="build/rcu-rtl"
  [miu_rtl]="build/miu-rtl"
  [dcu_rtl]="build/dcu-rtl"
  [rau_rtl]="build/rau-rtl"
  [pca_rtl]="build/pca-rtl"
  [syu_rtl]="build/syu-rtl"
  [dec_rtl]="build/dec-rtl"
  [rcu_ls]="build/rcu-ls"
  [links]="build/links_split"   # the split tree check-links copies
)
LOGS=build/verify
# --resume (IS-27): an earlier run of this commit and tree, committed, with
# these arguments, keeps its passed sections (build/verify/progress, one
# line a finished section: name, outcome, its log's hash).
RUNID="$(git rev-parse HEAD) $(git rev-parse 'HEAD^{tree}') $(echo "${CCV_ARGS[@]+${CCV_ARGS[@]}}" | tr ' ' '\n' | grep -vx -- --resume | tr '\n' ' ')"
DIRTY=$([ -n "$(git status --porcelain --untracked-files=no)" ] && echo 1 || echo 0)
PREV=build/verify.prev
rm -rf "$PREV"
CARRY=""
if [ "$RESUME" = 1 ]; then
  CARRY=$(python3 tools/gate-resume.py "$LOGS" "$RUNID" "$DIRTY" | tr '\n' ' ')
  if [ -n "$CARRY" ]; then
    mv "$LOGS" "$PREV"
  else
    echo "verify: --resume: no earlier run of this commit, tree and arguments to resume; a whole run"
    RESUME=0
  fi
fi
rm -rf "$LOGS" && mkdir -p "$LOGS"
echo "$RUNID" >"$LOGS/runid"
# check-cg and check-ngd share their Yosys netlists through this cache, keyed
# by everything a run reads, ABC's maps among them (OI-95). Cleared here
# unless --cached or --changed, so the full gate (the daily sweep's merge,
# every release, the nightly) synthesises each one itself (Daniel,
# 2026-10-21); a working-branch push reuses it (DA, 2026-10-31).
# A resumed full run keeps the cache its own clear began (the .gate marker
# names the commit and tree): those netlists are this gate's own.
GATEMARK="$(git rev-parse HEAD) $(git rev-parse 'HEAD^{tree}')"
KEPT=0
if [ "$CACHED" = 0 ]; then
  if [ "$RESUME" = 1 ] && [ "$(cat build/synth-cache/.gate 2>/dev/null)" = "$GATEMARK" ]; then
    KEPT=1
  else
    rm -rf build/synth-cache && mkdir -p build/synth-cache && echo "$GATEMARK" >build/synth-cache/.gate
  fi
fi
# Only a clean gate's unit times are work, not cache hits: check-cg and
# check-ngd record them then, and queue their units slowest first by them
# (DA, 2026-11-03).
# A resumed run's cache hits are not work either.
if [ "$CACHED" = 1 ] || [ "$KEPT" = 1 ]; then export CCV_CLEAN_GATE=0; else export CCV_CLEAN_GATE=1; fi
# --changed: the sections the change needs, and the ones they wait on. The
# walkthrough is built from skel, kernel and svh's runs: with any of them.
# A block-qualified section (cg@rau; Daniel, 2026-12-25) runs that section on
# the named blocks alone, through CCV_CG_BLOCKS / CCV_NGD_BLOCKS. Only the
# scope sets them: a full or unscoped run never inherits a filter.
unset CCV_CG_BLOCKS CCV_NGD_BLOCKS
SCOPE=""
if [ -n "$BASE" ]; then
  section "scope -- the sections the change since $BASE needs"
  sc=$(python3 tools/gate-scope.py "$BASE") || { echo "verify: no scope against $BASE"; exit 2; }
  echo "$sc" | sed 's/^/  /'
  SCOPE=$(echo "$sc" | head -1)
  if [ "$SCOPE" != ALL ]; then
    plain=""
    declare -A qual=()
    for t in $SCOPE; do
      case "$t" in
        cg@*|ngd@*) s=${t%%@*}; qual[$s]="${qual[$s]:+${qual[$s]},}${t#*@}"
                    case " $plain " in *" $s "*) ;; *) plain="$plain $s" ;; esac ;;
        *@*) echo "verify: the scope names $t; only cg and ngd take a block"; exit 2 ;;
        *) plain="$plain $t" ;;
      esac
    done
    [ -n "${qual[cg]:-}" ] && export CCV_CG_BLOCKS=${qual[cg]} && echo "  cg on $CCV_CG_BLOCKS alone (CCV_CG_BLOCKS)"
    [ -n "${qual[ngd]:-}" ] && export CCV_NGD_BLOCKS=${qual[ngd]} && echo "  ngd on $CCV_NGD_BLOCKS alone (CCV_NGD_BLOCKS)"
    SCOPE=$(echo $plain)
    case " $SCOPE " in *" skel "*|*" kernel "*|*" svh "*) SCOPE="$SCOPE walkthrough" ;; esac
    while :; do
      grown=$SCOPE
      for j in $SCOPE; do
        for d in ${after[$j]:-}; do
          case " $grown " in *" $d "*) ;; *) grown="$grown $d" ;; esac
        done
      done
      [ "$grown" = "$SCOPE" ] && break
      SCOPE=$grown
    done
  fi
fi
for j in $ORDER; do
  case " $(echo $START) " in *" $j "*) ;; *) echo "verify: job $j is never started"; exit 2 ;; esac
  declare -F "job_$j" >/dev/null || { echo "verify: no job_$j"; exit 2; }
done
[ "$(echo $ORDER | wc -w)" = "$(echo $START | wc -w)" ] || { echo "verify: ORDER and START differ"; exit 2; }
declare -A state=() t0=() job=() ts0=()
# Sections never side by side (SW-7): tools/heavy-units.json's "sections",
# under CCV_HEAVY_SERIAL (on by default); each other section keeps CCV_JOBS.
APART=$(python3 tools/gate-apart.py sections) || { echo "verify: no heavy sections list"; exit 2; }
apart_busy() {
  local p
  case " $APART " in *" $1 "*) ;; *) return 1 ;; esac
  for p in "${!job[@]}"; do
    [ "${job[$p]}" != "$1" ] && case " $APART " in *" ${job[$p]} "*) return 0 ;; esac
  done
  return 1
}
# Sections never beside a heavy unit (MI-199): tools/heavy-units.json's
# "off_heavy", under CCV_HEAVY_SERIAL. Each holds the heavy-unit lock shared
# for its whole run (gate-apart.py hold, through the lock's turnstile, as a
# light unit of check-cg does), so a heavy unit and it wait for each other
# while light units and other sections go on beside it. check-cg writes each
# heavy unit's exclusive hold to $CCV_HEAVY_SPANS, the hold its own span.
OFF_HEAVY=$(python3 tools/gate-apart.py off-heavy) || { echo "verify: no off_heavy list"; exit 2; }
export CCV_HEAVY_SPANS="$PWD/$LOGS/heavy-spans"
off_heavy_hold() {
  case " $OFF_HEAVY " in *" $1 "*) ;; *) return 0 ;; esac
  # The job's own pid, read here: in the backgrounded command's arguments
  # $BASHPID would be the hold's own, which would then wait for itself.
  local f="$LOGS/$1.hold" w=$SECONDS hp me=$BASHPID
  python3 tools/gate-apart.py hold "$me" build/heavy-unit.lock "$CCV_HEAVY_SPANS" "$1" >"$f" 2>&1 &
  hp=$!
  until grep -qx held "$f"; do
    kill -0 "$hp" 2>/dev/null || { echo "verify: $1: the heavy-unit hold failed: $(cat "$f")"; return 1; }
    sleep 0.2
  done
  echo "  [$1: off heavy units (MI-199): $((SECONDS - w))s waiting for the heavy-unit lock]"
}
# On an interrupt, every job and what it started.
killtree() { local c; for c in $(pgrep -P "$1"); do killtree "$c"; done; kill "$1" 2>/dev/null; }
trap 'for p in "${!job[@]}"; do killtree "$p"; done' EXIT
trap 'exit 130' INT TERM

start_job() {
  local j=$1
  state[$j]=run; t0[$j]=$SECONDS; ts0[$j]=$EPOCHREALTIME
  ( fail=0; off_heavy_hold "$j" || exit 1; "job_$j"; exit $fail ) >"$LOGS/$j.log" 2>&1 </dev/null &
  job[$!]=$j
}
ready() {
  local d
  for d in ${after[$1]:-}; do [ "${state[$d]}" = done ] || return 1; done
}
declare -A cleaned=()
# Each passed section's own directory whose readers (the jobs that name it
# in `after`) are all done; a record of each in build/verify/cleaned.
clean_done() {
  [ "${CCV_KEEP_BUILD:-0}" = 0 ] || return 0
  local k r
  for k in "${!owns[@]}"; do
    [ "${outcome[$k]:-}" = pass ] && [ -z "${cleaned[$k]:-}" ] || continue
    for r in "${!after[@]}"; do
      case " ${after[$r]} " in *" $k "*) [ "${state[$r]}" = done ] || continue 2 ;; esac
    done
    cleaned[$k]=1
    rm -rf ${owns[$k]}
    echo "$k: ${owns[$k]}" >>"$LOGS/cleaned"
  done
}
next=($ORDER)
flush() {
  while [ ${#next[@]} -gt 0 ] && [ "${state[${next[0]}]}" = done ]; do
    cat "$LOGS/${next[0]}.log"
    next=("${next[@]:1}")
  done
}
for j in $START; do state[$j]=wait; done
declare -A outcome=()
nskip=0
for j in $ONLY $SKIP; do
  case " $(echo $ORDER) " in *" $j "*) ;; *) echo "verify: no section $j"; exit 2 ;; esac
done
if [ -n "$SCOPE" ] && [ "$SCOPE" != ALL ]; then
  for j in $START; do
    case " $SCOPE " in *" $j "*) continue ;; esac
    state[$j]=done; outcome[$j]=scope; nskip=$((nskip + 1))
    printf '\n== %s ==\n  SKIPPED -- not in the scope of the change since %s\n' "$j" "$BASE" >"$LOGS/$j.log"
  done
fi
# --only / --skip: the sections another container runs (OI-101).
if [ -n "$ONLY$SKIP" ]; then
  for j in $START; do
    [ "${state[$j]}" = wait ] || continue
    keep=1
    [ -n "$ONLY" ] && { case " $ONLY " in *" $j "*) ;; *) keep=0 ;; esac; }
    case " $SKIP " in *" $j "*) keep=0 ;; esac
    [ "$keep" = 1 ] && continue
    state[$j]=done; outcome[$j]=elsewhere; nskip=$((nskip + 1))
    printf '\n== %s ==\n  SKIPPED -- left to another run (--only/--skip)\n' "$j" >"$LOGS/$j.log"
  done
  for j in $START; do
    [ "${state[$j]}" = wait ] || continue
    for d in ${after[$j]:-}; do
      [ "${outcome[$d]:-}" = elsewhere ] &&
        { echo "verify: $j waits on $d, which --only/--skip leaves out"; exit 2; }
    done
  done
fi
# --resume: the earlier run's passed sections, each log checked against the
# hash its run recorded, are carried over; every other section runs again,
# from its own build directory cleared (a killed build may have left a
# truncated file make would trust).
nres=0
if [ "$RESUME" = 1 ]; then
  for j in $START; do
    [ "${state[$j]}" = wait ] || continue
    if case " $CARRY " in *" $j "*) true ;; *) false ;; esac; then
      { cat "$PREV/$j.log"; echo "  [carried over by --resume: passed in an earlier run of this commit and tree]"; } >"$LOGS/$j.log"
      state[$j]=done; outcome[$j]=pass; nres=$((nres + 1))
      echo "$j pass $(sha256sum "$LOGS/$j.log" | cut -c1-64)" >>"$LOGS/progress"
    elif [ -n "${owns[$j]:-}" ]; then
      rm -rf ${owns[$j]}
    fi
  done
fi
flush
while :; do
  for j in $START; do
    [ "${#job[@]}" -lt "$JOBS" ] || break
    if [ "${state[$j]}" = wait ] && ready "$j" && ! apart_busy "$j"; then start_job "$j"; fi
  done
  [ "${#job[@]}" = 0 ] && break
  pid=""; wait -n -p pid "${!job[@]}"; rc=$?
  [ -n "$pid" ] || continue
  j=${job[$pid]}; unset "job[$pid]"
  state[$j]=done
  printf '  [%s: %ds]\n' "$j" $((SECONDS - ${t0[$j]})) >>"$LOGS/$j.log"
  echo "$j ${ts0[$j]} $EPOCHREALTIME" >>"$LOGS/spans"
  [ "$rc" = 0 ] && outcome[$j]=pass || { outcome[$j]=fail; fail=1; }
  echo "$j ${outcome[$j]} $(sha256sum "$LOGS/$j.log" | cut -c1-64)" >>"$LOGS/progress"
  clean_done
  flush
done
# What ran, not the scheduler's word: two listed sections' spans never meet,
# and no off_heavy section's hold meets a heavy unit's (MI-199).
if [ -n "$APART$OFF_HEAVY" ]; then
  section "heavy sections apart (SW-7, MI-199)"
  run "heavy sections apart" python3 tools/gate-apart.py check "$LOGS/spans" "$CCV_HEAVY_SPANS"
fi
for j in $ORDER; do
  [ "${state[$j]}" = done ] || { printf '\n== %s ==\n  -> never ran: waits on %s\n' "$j" "${after[$j]:-}"; fail=1; }
done

section "pending stages"
# Listed rather than omitted. A gate that appears to cover the whole flow
# while covering only part of it is worse than one that says what it does not.
cat <<'PENDING'
  Stage 2  partition CLOSED (14 blocks, 45 instances, 48 channels); topology,
           block letters, machine parameters and the credit checker encoded.
           Round trip CLOSED at 2 (flops both sides + abutment); it stays a
           per-instance parameter, defaulted to that minimum and not expected
           to move before floorplan.
           Payload widths: every field sized, tiered settled/prov/prelim.
           Rate>1: independent slots, with acceptance / ordering / binding
           per channel. Remaining: per-interface NGD budgets
  Stage 3  S0 plumbing DONE: 45 blocks, 110 channel instances, 163 slots,
           checker bank Verilated in, trace identity carried, Perfetto
           trace, layout cross-checked, slot count re-derived.
           S1 DONE: vadd end to end on functional stubs, final state
           identical to ccv-sim, 0 violations, 27 of 48 channels carrying
           it. Open items: docs/open-items.md, by Q-number.
           S2 started: merge (partial writes under rename, the zero
           registers). Next: masked loads (the copy-only op), divergence,
           loops, SPM and barriers
  Stage 4+ per-block cycle                          -- after the skeleton
PENDING

# The run's record, for tools/gate-combine.py: one commit, its tree, and each
# section's outcome (pass, fail, scope: outside --changed's, elsewhere: left
# to another run) with its log's hash.
{
  printf '{"commit": "%s", "tree": "%s", "dirty": %s, "base": "%s", "cached": %s, "sections": {' \
    "$(git rev-parse HEAD)" "$(git rev-parse 'HEAD^{tree}')" \
    "$([ -n "$(git status --porcelain --untracked-files=no)" ] && echo true || echo false)" \
    "$BASE" "$([ "$CACHED" = 1 ] && echo true || echo false)"
  sep=""
  for j in $ORDER; do
    printf '%s"%s": {"outcome": "%s", "log": "%s"}' "$sep" "$j" "${outcome[$j]:-fail}" \
      "$(sha256sum "$LOGS/$j.log" 2>/dev/null | cut -c1-64)"
    sep=", "
  done
  printf '}}\n'
} >"$LOGS/manifest.json"

section "result"
R=""
[ "$nres" -gt 0 ] && R="RESUMED "
RN=""
[ "$nres" -gt 0 ] && RN=" ($nres of $(echo $ORDER | wc -w) sections carried over from an earlier run of this commit and tree)"
if [ "$fail" = "0" ] && [ -n "$ONLY$SKIP" ]; then
  echo "  ${R}PARTIAL PASS -- $(( $(echo $ORDER | wc -w) - nskip )) of $(echo $ORDER | wc -w) sections${BASE:+, the change since $BASE}; half of a split gate, not a gate$RN"
elif [ "$fail" = "0" ] && [ -n "$BASE" ]; then
  echo "  ${R}SCOPED PASS -- $(( $(echo $ORDER | wc -w) - nskip )) of $(echo $ORDER | wc -w) sections, the change since $BASE, netlists from build/synth-cache$RN"
elif [ "$fail" = "0" ] && [ "$CACHED" = 1 ]; then
  echo "  ${R}CACHED PASS -- netlists from build/synth-cache; not the gate for a push$RN"
elif [ "$fail" = "0" ]; then
  echo "  ${R}PASS$RN"
else
  echo "  FAIL"
fi
# After the result line, which the parsers read as the next after "== result ==".
python3 tools/disk-preflight.py report --watch "$DISKW" --logs "$LOGS" \
  --result "$([ "$fail" = 0 ] && echo pass || echo fail)"
python3 tools/disk-preflight.py record --mode "$DISKMODE" --watch "$DISKW" \
  --result "$([ "$fail" = 0 ] && echo pass || echo fail)"
rm -f "$DISKW"
exit $fail
