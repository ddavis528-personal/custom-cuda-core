#!/usr/bin/env bash
# PCA's shared statistics script on the M0 runs (WA rev 81, L7): each run
# writes PCA's ports (--port-dump u_pca=), its events (CCV_PCA_EVLOG) and the
# model's counters (CCV_PCA_STATS); test/pca/pca_stats.py recomputes
# bank_stall, restore_bank_turn, max_write_wait, cmd_to_done and
# valid_to_credit from the first two, and must match the third on every run.
# The runs: the M0 kernels with restores, back-to-back restores (stream under
# the RAU model at TB latency 1000), a ce and a ue (CCV_PCA_ECC_INJECT), and
# core-fatal kills across transp4's restores (CCV_DCU_UE_FATAL_AT, every
# STEP cycles over 1780-2060; STEP 3 by default).
# Controls, each of which must mismatch: a demotion write one cycle late in
# the events (bank_stall and max_write_wait), a restore row's send a cycle
# late on the ports (valid_to_credit), a read a cycle early (restore_bank_turn).
# Needs build/skel/ccv-skel and the oracles (tools/check-skel.sh,
# tools/check-kernel.sh). Prints "pca-stats: N runs match, 3 controls caught".
# Usage: test/pca/run-stats.sh [STEP]
set -uo pipefail
cd "$(dirname "$0")/../.."
STEP=${1:-3}
SKEL=build/skel/ccv-skel
B=build/pca/stats
rm -rf "$B"; mkdir -p "$B"
[ -x "$SKEL" ] && [ -f build/oracle/transp4/oracle.jsonl ] ||
  { echo "pca-stats: no $SKEL or oracles: tools/check-skel.sh and check-kernel.sh first"; exit 2; }
n=0; bad=""
run() {   # name kernel env...
  local nm=$1 k=$2; shift 2
  env "$@" CCV_PCA_IMPL=model CCV_PCA_STATS="$B/$nm.json" CCV_PCA_EVLOG="$B/$nm.ev" \
    "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" --port-dump "u_pca=$B/$nm.vcd" >"$B/$nm.log" 2>&1
  # A ue ends in a machine check, so a run need only end, not finish.
  if ! grep -q '^KERNEL ' "$B/$nm.log" || [ ! -s "$B/$nm.json" ]; then bad="$bad $nm:run"; return; fi
  if ! python3 test/pca/pca_stats.py --vcd "$B/$nm.vcd" --events "$B/$nm.ev" --stats "$B/$nm.json" >"$B/$nm.cmp"; then
    bad="$bad $nm:$(head -c 200 "$B/$nm.cmp")"
  fi
  n=$((n + 1))
}
run swap swap
run provswap provswap
run stream stream
run transp4 transp4 CCV_RAU_DEMOTE=at:760
run b2b stream CCV_RAU_IMPL=model CCV_TB_LATENCY=1000
run ce transp4 CCV_RAU_DEMOTE=at:760 CCV_PCA_ECC_INJECT=0:6:130
run ue transp4 CCV_RAU_DEMOTE=at:760 CCV_PCA_ECC_INJECT=0:6:130:131
grep -q '"restore_bank_turn": [1-9]' "$B/b2b.json" || bad="$bad b2b:no-bank-turn"
grep -q '"bank_stall": [1-9]' "$B/transp4.json" || bad="$bad transp4:no-bank-stall"
for T in $(seq 1780 "$STEP" 2060); do
  run "kill$T" transp4 CCV_RAU_DEMOTE=at:760 CCV_DCU_IMPL=model CCV_MIU_IMPL=model CCV_DCU_UE_FATAL_AT="$T"
  rm -f "$B/kill$T.vcd"
done

# Controls, on transp4 and b2b.
ctl=0; missed=""
cp "$B/transp4.ev" "$B/c1.ev"
python3 - "$B/c1.ev" <<'EOF'
import sys
p = sys.argv[1]
ls = open(p).read().splitlines()
i = next(i for i, l in enumerate(ls) if " PCA_WRITE " in l)
t, rest = ls[i].split(" ", 1)
ls[i] = "%d %s" % (int(t) + 1, rest)
open(p, "w").write("\n".join(ls) + "\n")
EOF
if python3 test/pca/pca_stats.py --vcd "$B/transp4.vcd" --events "$B/c1.ev" --stats "$B/transp4.json" >/dev/null 2>&1; then
  missed="$missed write-late"; else ctl=$((ctl + 1)); fi
python3 - "$B/transp4.vcd" "$B/c2.vcd" <<'EOF'
import sys
# The last row's valid on ccv_pca_rcu_mig held a cycle longer (a send late).
src, dst = sys.argv[1], sys.argv[2]
lines = open(src).read().splitlines()
vid = next(l.split()[3] for l in lines if l.startswith("$var") and l.split()[4] == "pca_rcu_mig_valid")
fall = [i for i, l in enumerate(lines) if l == "0" + vid]
i = fall[-1]
j = next(k for k in range(i + 1, len(lines)) if lines[k].startswith("#") and int(lines[k][1:]) % 10 == 0)
lines.insert(j + 1, "0" + vid)
del lines[i]
open(dst, "w").write("\n".join(lines) + "\n")
EOF
if python3 test/pca/pca_stats.py --vcd "$B/c2.vcd" --events "$B/transp4.ev" --stats "$B/transp4.json" >/dev/null 2>&1; then
  missed="$missed send-late"; else ctl=$((ctl + 1)); fi
cp "$B/b2b.ev" "$B/c3.ev"
python3 - "$B/c3.ev" <<'EOF'
import sys
# Every restore read a cycle earlier: no bank turn before any. (Row 0's
# alone no longer moves b2b's count: since the block decides a cycle ahead,
# the turns it takes from row 0 come back as row 1's.)
p = sys.argv[1]
out = []
for l in open(p).read().splitlines():
    f = l.split()
    if f[1] == "PCA_READ":
        f[0] = str(int(f[0]) - 1)
    out.append(" ".join(f))
open(p, "w").write("\n".join(out) + "\n")
EOF
if python3 test/pca/pca_stats.py --vcd "$B/b2b.vcd" --events "$B/c3.ev" --stats "$B/b2b.json" >/dev/null 2>&1; then
  missed="$missed read-early"; else ctl=$((ctl + 1)); fi
rm -f "$B"/*.vcd

if [ -z "$bad" ] && [ -z "$missed" ]; then
  echo "pca-stats: $n runs match, $ctl controls caught"
  exit 0
fi
[ -n "$bad" ] && echo "pca-stats: FAIL:$bad"
[ -n "$missed" ] && echo "pca-stats: controls not caught:$missed"
exit 1
