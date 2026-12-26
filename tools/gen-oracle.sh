#!/usr/bin/env bash
# Every S1 kernel's oracle record, generated from the pinned compiler snapshot.
#
# The skeleton takes WHAT each instruction does from ccv-sim and models WHEN
# (strategy §1). The records are not checked in: each gate run assembles
# test/kernels/<k>/ with the snapshot's tools/ccv-as.py and CCV.json and runs
# its built ccv-sim -oracle, writing build/oracle/<k>/oracle.jsonl. The
# snapshot is pinned (tools/compiler.lock), so a compiler change reaches this
# gate only through a reviewed bump -- which is what checking the records in
# used to buy, without the second copy that could drift.
#
# kernel.cfg: SOURCE=<path in the compiler snapshot, or core:<path here>>, an
# optional CTAID=<n> (ccv-sim -ctaid), an optional CTAS=<n>, an optional
# THREADS=<n> (ccv-sim -threads), an optional WARPS=<n> (the CTA's n warps,
# one ccv-sim -cta run that writes oracle.<w>.jsonl for warp w of the CTA,
# sharing its memory: CP-30, CP-31), an optional CONST=<base>:<limit> (F-RO's
# .const range, ccv-sim -const-range), an optional ENTRY=<pc> (ccv-sim
# -entry, a release kernel's launch.txt entry), an optional MAXSTEPS=<n>
# (ccv-sim -max-steps, for a kernel past its default limit), an optional
# OOE_CONFIG=<name=value,...> (the OOE model's settings the kernel runs under,
# written beside its records for both hosts: narrowadd's full_rows), an optional
# LOAD=<addr>:<file> (ccv-sim -load, a release kernel's launch.txt 'load'
# line: a file of little-endian words beside its SOURCE, written at addr
# before the pokes, and so in every run's init memory; one per line, AR 373),
# an optional FAULT=<cause> (the run
# ends in that fault, ccv-sim's exit 3, its record and state at the fault
# written; TI-26, TI-28; with several warps, the first), then one poke per
# line. A kernel of several CTAS is CTAS CTAs of one warp, CTAID upward, each
# its own run: oracle.jsonl for the first, oracle.<w>.jsonl for run w. The
# skeleton launches them side by side, a CTA slot per ctaid
# (Kernel::loadOracles). CTAS with WARPS is CTAS CTAs of WARPS warps (WI-40):
# a -cta run per CTA, its warp v written as oracle.<c * WARPS + v>.jsonl and
# run as context c * WARPS + v; past CCV_P_MAX_WARPS the hardware reuses
# contexts, and the skeleton binds each by (ctaid, warp_in_cta) (WI-26 (1)).
set -uo pipefail
cd "$(dirname "$0")/.."
C=$(tools/fetch-compiler.sh) || exit 1
O=${CCV_ORACLE_DIR:-build/oracle}   # the N sweep's records go elsewhere (below)
rc=0
# Kernel directories as arguments (test/bench/'s, for tools/time-bench.sh)
# are generated alone, into CCV_ORACLE_DIR; with none, every test/kernels/
# kernel, and a kernel removed from test/kernels/ leaves no record behind:
# the checks that run every record (ls build/oracle) would go on running it.
if [ $# -gt 0 ]; then
  kdirs=("$@")
else
  kdirs=(test/kernels/*/)
  for d in "$O"/*/; do
    [ -d "$d" ] && [ ! -d "test/kernels/$(basename "$d")" ] && rm -rf "$d"
  done
fi
# The diverged groups' pick is FET's fairness rule at CCV_FAIR_N (IS-17,
# O-60), ccv-sim's -fairness, so the order the skeleton follows is the one
# FET would pick.
# CCV_FAIR_N in the environment overrides it, for the N sweep
# (tools/sweep-fair.sh), which runs the skeleton's FET at the same N and
# writes the records to CCV_ORACLE_DIR rather than build/oracle.
fair=${CCV_FAIR_N:-$(sed -n 's/.*kFairN = \([0-9]*\);.*/\1/p' sim/generated/ccv_params.h)}
[ -n "$fair" ] || { echo "gen-oracle: no CCV_FAIR_N in sim/generated/ccv_params.h" >&2; exit 1; }
lctx=$(sed -n 's/.*kLaneContexts = \([0-9]*\);.*/\1/p' sim/generated/ccv_params.h)
[ -n "$lctx" ] || { echo "gen-oracle: no CCV_LANE_CONTEXTS in sim/generated/ccv_params.h" >&2; exit 1; }
pwin=$(sed -n 's/.*kPrivWindows = \([0-9]*\);.*/\1/p' sim/generated/ccv_params.h)
[ -n "$pwin" ] || { echo "gen-oracle: no CCV_PRIV_WINDOWS in sim/generated/ccv_params.h" >&2; exit 1; }
for k in "${kdirs[@]}"; do
  k=${k%/}; name=$(basename "$k")
  [ -f "$k/kernel.cfg" ] || continue
  src=$(sed -n 's/^SOURCE=//p' "$k/kernel.cfg")
  case "$src" in
    core:*) srcpath="${src#core:}" ;;
    *)      srcpath="$C/$src" ;;
  esac
  args=()
  while read -r p; do args+=(-poke "$p"); done < <(grep -E '^0x' "$k/kernel.cfg")
  while read -r l; do
    lf="$(dirname "$srcpath")/${l#*:}"
    [ -f "$lf" ] || { printf '  %-46s FAIL (LOAD %s: no such file at the pin)\n' "oracle $name from the pinned ccv-sim" "$l"; lf=/nonexistent; }
    args=("-load=${l%%:*}=$lf" "${args[@]}")
  done < <(sed -n 's/^LOAD=//p' "$k/kernel.cfg")
  ctaid=$(sed -n 's/^CTAID=//p' "$k/kernel.cfg")
  ctas=$(sed -n 's/^CTAS=//p' "$k/kernel.cfg")
  # THREADS=<n>: a CTA of n threads (ccv-sim -threads), so a warp of fewer
  # than 32 launches with only its low lanes live (TI-27 (a)).
  threads=$(sed -n 's/^THREADS=//p' "$k/kernel.cfg")
  warps=$(sed -n 's/^WARPS=//p' "$k/kernel.cfg")
  crange=$(sed -n 's/^CONST=//p' "$k/kernel.cfg")
  fault=$(sed -n 's/^FAULT=//p' "$k/kernel.cfg")
  entry=$(sed -n 's/^ENTRY=//p' "$k/kernel.cfg")
  # A release kernel's launch.txt names its entry, and a pin may move it
  # (d9ddd2c moved coremark-derived's 0x3330 -> 0x332c, OI-91): run from a
  # stale ENTRY and ccv-sim starts mid-code. kernel.cfg must say what the
  # snapshot says.
  lentry=$(sed -n 's/^entry //p' "$(dirname "$srcpath")/launch.txt" 2>/dev/null)
  if [ -n "$lentry" ] && [ $(( ${entry:-0} )) -ne $(( lentry )) ]; then
    printf '  %-46s FAIL (ENTRY %s, but the pinned launch.txt says %s)\n' \
      "oracle $name from the pinned ccv-sim" "${entry:-0}" "$lentry"
    rm -rf "${O:?}/$name"; rc=1; continue
  fi
  # A release kernel's launch.txt gives its .shared bytes, rounded to 128
  # (CP-86, from .ccv_kinfo): ccv-sim raises F-SHARED past them, where RAU's
  # region for the CTA ends (WA-15 (4)). A kernel with no launch.txt keeps
  # ccv-sim's unbounded .shared.
  lshared=$(sed -n 's/^shared //p' "$(dirname "$srcpath")/launch.txt" 2>/dev/null)
  # Its barriers likewise (WA-25 (8), TI-691 (9)): ccv-sim -barriers bounds
  # the CTA's barrier ids to them, as RAU's run of barriers does.
  lbar=$(sed -n 's/^barriers //p' "$(dirname "$srcpath")/launch.txt" 2>/dev/null)
  maxsteps=$(sed -n 's/^MAXSTEPS=//p' "$k/kernel.cfg")
  # PARTIAL=1: ccv-sim stops at MAXSTEPS with lanes still active (exit 1),
  # and each run gets a placeholder final record marked "partial", for a
  # skeleton run bounded by --cycles short of the last record (check-kernel's
  # bounded coremark128, AR rev 350). The skeleton compares nothing against
  # it, and a warp that exits on one fails (Oracle::partial).
  partial=$(sed -n 's/^PARTIAL=//p' "$k/kernel.cfg")
  ooecfg=$(sed -n 's/^OOE_CONFIG=//p' "$k/kernel.cfg")
  # A performance workload's warm boundary (FET F17 (8); FA re:AR-608, AR
  # 608 (4)): an oracle address, moved by every pin as ENTRY is. When the
  # pinned launch.txt names one (CP's "warm <address>"), kernel.cfg must say
  # the same; either way the run must reach it, checked below.
  warm=$(sed -n 's/^WARM_PC=//p' "$k/kernel.cfg")
  out=$O/$name
  rm -rf "$out" && mkdir -p "$out"
  # The launch entry, for the skeleton's RAU (Kernel::loadOracles).
  [ -n "$entry" ] && echo "$entry" > "$out/entry"
  # The CTA's .shared bytes, launch.txt's, for CRU's grid descriptor
  # (Kernel::loadOracles; task 118, WA-26 (1)).
  [ -n "$lshared" ] && echo "$lshared" > "$out/shared"
  [ -n "$lbar" ] && echo "$lbar" > "$out/barriers"
  [ -n "$ooecfg" ] && echo "$ooecfg" > "$out/ooe_config"
  [ -n "$warm" ] && echo "$warm" > "$out/warm_pc"
  ok=1
  python3 "$C/tools/ccv-as.py" "$C/build/generated/CCV.json" "$srcpath" \
    "$out/kernel.bin" >/dev/null || ok=0
  # WARPS: one run of the whole CTA; CTAS: a run per CTA.
  for ((w = 0; ok && w < ${ctas:-1}; ++w)); do
    o="$out/oracle.jsonl"; [ $w = 0 ] || o="$out/oracle.$w.jsonl"
    # CTAS x WARPS: CTA w's run writes its WARPS files in a directory of its
    # own, renumbered below.
    base=0
    if [ -n "$ctas" ] && [ -n "$warps" ]; then
      base=$((w * warps)); rm -rf "$out/cta$w"; mkdir -p "$out/cta$w"; o="$out/cta$w/oracle.jsonl"
    fi
    cta=()
    [ -n "$ctaid$ctas" ] && cta=(-ctaid $(( ${ctaid:-0} + w )))
    # The hardware warp context srd #2 names (O-64): RAU gives run w's warp
    # warp_id w, so ccv-sim's %lanectx must name w too (ccv-sim -context,
    # TI-35). A -cta run's warp v is context -context + v.
    if [ -n "$ctas" ] && [ -n "$warps" ]; then cta+=(-context "$base"); else cta+=(-context "$w"); fi
    [ -n "$warps" ] && cta+=(-cta)
    # O-69's spill space starts past the device's lane contexts, not one
    # core's (ccv-sim's default): CCV_LANE_CONTEXTS, as MIU forms it (IS-19).
    cta+=(-lane-contexts "$lctx")
    # O-83's region per thread, as MIU forms it: CCV_PRIV_WINDOWS windows.
    cta+=(-priv-windows "$pwin")
    "$C/release/bin/ccv-sim" "$out/kernel.bin" "${args[@]}" "${cta[@]}" \
      ${threads:+-threads "$threads"} ${crange:+-const-range "$crange"} \
      ${entry:+-entry "$entry"} ${maxsteps:+-max-steps "$maxsteps"} \
      ${lshared:+-shared-bytes "$lshared"} \
      ${lbar:+-barriers "$lbar"} \
      -bar-epochs "$out/.bar_epochs.$w" \
      -fairness="$fair" -oracle "$o" >/dev/null
    st=$?
    if [ "$partial" = 1 ]; then
      [ $st = 1 ] && [ -n "$maxsteps" ] || ok=0
      fs=("$o"); [ -n "$warps" ] && fs=("$(dirname "$o")"/oracle*.jsonl)   # a -cta run writes every warp's
      for f in "${fs[@]}"; do
        grep -q '^{"final"' "$f" && { ok=0; continue; }
        n=$(grep -vc '^{"init"' "$f")
        python3 -c 'import json,sys; print(json.dumps({"final": {"gpr": [[0]*32]*16, "pred": [0]*4, "mem": [], "issue_groups": int(sys.argv[1]), "partial": 1}}, separators=(",", ":")))' "$n" >>"$f"
      done
      st=0
    fi
    if [ -n "$ctas" ] && [ -n "$warps" ]; then
      for v in $(seq 0 $((warps - 1))); do
        f="$out/cta$w/oracle.jsonl"; [ $v = 0 ] || f="$out/cta$w/oracle.$v.jsonl"
        n=$((base + v)); t="$out/oracle.jsonl"; [ $n = 0 ] || t="$out/oracle.$n.jsonl"
        [ -f "$f" ] && mv "$f" "$t" || ok=0
      done
      rmdir "$out/cta$w" 2>/dev/null || ok=0
      o="$out/oracle.jsonl"; [ $base = 0 ] || o="$out/oracle.$base.jsonl"
    fi
    # A clean run exits 0, a fault 3: either must be the one kernel.cfg names.
    # A kernel of several warps faults in its first; the rest run clean, as
    # the runs the context's kill cuts short (V-24).
    if [ -n "$fault" ] && [ $w = 0 ]; then
      [ $st = 3 ] && grep -q "\"fault\":{\"cause\":\"$fault\"" "$o" || ok=0
    else
      [ $st = 0 ] || ok=0
    fi
  done
  # barriers_end (CP-108/109, SA's SYU batch, TI-862): each CTA's allocated
  # barriers' final epochs, "<ctaid> <id> <epoch>" a line, from every run's
  # ccv-sim -bar-epochs, sorted; SYU checks its own count against it at
  # kernel end. A CTA run several times (a warp a run) writes its line once
  # a run, identical, so duplicates fold.
  cat "$out"/.bar_epochs.* 2>/dev/null | sort -u -n -k1,1 -k2,2 > "$out/barriers_end"
  rm -f "$out"/.bar_epochs.*
  [ -s "$out/barriers_end" ] || rm -f "$out/barriers_end"
  # A -cta run writes a file per warp of the CTA: WARPS of them, a CTA.
  if [ $ok = 1 ] && [ -n "$warps" ]; then
    [ "$(ls "$out"/oracle*.jsonl | wc -l)" = "$(( warps * ${ctas:-1} ))" ] || ok=0
  fi
  # WARM_PC: the pinned launch.txt's warm line if it has one, and a record
  # at that pc in some warp's run, or the boundary is stale (a pin moved it)
  # and every resolution would count as cold.
  if [ $ok = 1 ] && [ -n "$warm" ]; then
    lwarm=$(sed -n 's/^warm //p' "$(dirname "$srcpath")/launch.txt" 2>/dev/null)
    if [ -n "$lwarm" ] && [ $(( warm )) -ne $(( lwarm )) ]; then
      printf '  %-46s FAIL (WARM_PC %s, but the pinned launch.txt says %s)\n' \
        "oracle $name from the pinned ccv-sim" "$warm" "$lwarm"
      rm -rf "${O:?}/$name"; rc=1; continue
    fi
    if ! python3 -c '
import re, sys
p = re.compile(r"\"pc\":%d(?![0-9])" % int(sys.argv[1], 0))
sys.exit(0 if any(p.search(l) for f in sys.argv[2:] for l in open(f)) else 1)
' "$warm" "$out"/oracle*.jsonl; then
      printf '  %-46s FAIL (WARM_PC %s: no record at that pc; a stale boundary)\n' \
        "oracle $name from the pinned ccv-sim" "$warm"
      rm -rf "${O:?}/$name"; rc=1; continue
    fi
  fi
  if [ $ok = 1 ]; then
    printf '  %-46s %s\n' "oracle $name from the pinned ccv-sim" \
      "PASS ($(cat "$out"/oracle*.jsonl | wc -l) records$(
        if [ -n "$ctas" ] && [ -n "$warps" ]; then echo ", $ctas CTAs of $warps warps"
        else echo "${ctas:+, $ctas warps}${warps:+, one CTA of $warps warps}"; fi))"
  else
    printf '  %-46s %s\n' "oracle $name from the pinned ccv-sim" "FAIL"
    rc=1
  fi
done
exit $rc
