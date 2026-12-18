#!/usr/bin/env bash
# PCA's RTL in the SV top (CCV_PCA_RTL; TI-827 (c)), run locally until TI's
# hook in tools/check-sv-hosted.sh lands. It builds the top as that script's
# RCU section does, with test/pca/ccv_pca_svh.sv (svh.py prep --shim) in place
# of PCA's DPI shim, and runs:
#   every kernel, default config (one that kills, under the RAU model:
#     the stub drops the kill's mask and epoch; PI-34);
#   the swap configs check-sv-hosted runs (stall vadd4 swap provswap,
#     serial evict-on-trigger RAU), where PCA moves warps;
#   transp4 (concurrent, demote at:760) and contend (concurrent, mlc).
# Each run: every shim hosted, no checker violation, the KERNEL/UNUSED/COVER
# lines the C++ skeleton prints for the same run, and "pca=rtl
# divergences=0" (svh.py compare). Then the controls: msg (the compare's
# own), the shadow a cycle late (+ccv_shim_delay=u_pca), and the flip
# (+ccv_pca_svh_flip: restored rows' bit 0 wrong on the top's net; the KERNEL
# compare must fail).
#   test/pca/run-svh.sh [kernel...]     needs build/skel/ccv-skel and build/oracle
set -uo pipefail
cd "$(dirname "$0")/../.."
R=$(pwd)
B="$R/build"
fail=0
say() { printf '  %-46s %s\n' "$1" "$2"; }
bad() { say "$1" "FAIL -- $2"; fail=1; }
SKEL="$B/skel/ccv-skel"
if [ ! -x "$SKEL" ] || [ ! -f "$B/oracle/vadd/oracle.jsonl" ]; then
  echo "run-svh: no $SKEL or oracles: tools/build-skel.sh build/skel and tools/gen-oracle.sh first" >&2
  exit 2
fi
BLOCKS=$(grep -v '^#' sim/skel/blocks.list | sed "s|^|$R/|" | tr '\n' ' ')
CHK="rtl/if/ccv_common_chk_credit.sv rtl/if/ccv_common_chk_atomic.sv rtl/if/ccv_common_chk_lockstep.sv rtl/if/ccv_common_chk_binding.sv rtl/if/ccv_common_chk_outstanding.sv rtl/if/ccv_common_chk_notice.sv rtl/if/ccv_common_chk_wake.sv rtl/if/ccv_common_chk_hold.sv rtl/generated/ccv_common_chk_bank.sv"
GATE="rtl/clk/ccv_common_clk.sv $(python3 tools/ccv_ctech.py | tr '\n' ' ')"
INC="-Irtl/include -Irtl/generated -Irtl/top/ports"
PG="$B/svh_pca_gen"; PV="$B/svh_pca"; VO="$B/svh_pca_vo"
if ! PSRC=$(python3 test/pca/svh.py prep --out "$PG" --shim 2>"$B/svh_pca_prep.log"); then
  bad "PCA RTL in the SV top: builds" "svh.py prep: $(head -1 "$B/svh_pca_prep.log")"
  exit 1
fi
SVP="rtl/ccv_assert_pkg.sv $CHK $GATE $(ls rtl/top/dpi/*.sv | grep -v '/ccv_pca\.sv$' | tr '\n' ' ')"
SVP="$SVP rtl/phys/ccv_common_rpt.sv $(ls rtl/top/wrap/*.sv | tr '\n' ' ') rtl/top/ccv_top.sv test/top/tb_ext.sv test/top/tb_sv_hosted.sv"
SVP="$SVP $(echo "$PSRC" | tr '\n' ' ')"
if ! nice verilator --binary -j "${CCV_JOBS:-2}" --assert --timing -Wno-fatal -Wno-TIMESCALEMOD \
     -DCCV_CHECK -DCCV_TRACE -DCCV_PCA_RTL $INC --top-module tb --Mdir "$VO" -o ccv-svh \
     -CFLAGS "-std=c++17 -O1 -I$R/sim/include -I$R/sim/generated -I$R/sim/skel" \
     $SVP "$R/sim/skel/dpi_host.cpp" $BLOCKS \
     "$R/sim/skel/oracle.cpp" "$R/sim/skel/machine.cpp" "$R/sim/skel/portdump.cpp" \
     "$R/sim/skel/exerciser.cpp" "$R/sim/src/event.cpp" \
     "$R/sim/dpi/ccv_event_dpi.cpp" >"$B/svh_pca_build.log" 2>&1; then
  bad "PCA RTL in the SV top: builds" "$(grep -m1 -iE '%Error|error:' "$B/svh_pca_build.log")"
  exit 1
fi
SVH="$VO/ccv-svh"
mkdir -p "$PV"
lines() { grep -E '^(KERNEL|UNUSED|COVER) ' "$1"; }
field() { tr ' ' '\n' <"$1" | sed -n "s/^$2=//p" | head -1; }
# One run: $1 kernel, $2 tag, then the RTL top's extra plusargs. The config
# is the caller's environment, for both hosts.
run() { local k=$1 t=$2; shift 2
  "$SKEL" --kernel "$B/oracle/$k/oracle.jsonl" >"$PV/$t.cpp.log" 2>/dev/null
  "$SVH" "+ccv_oracle=$B/oracle/$k/oracle.jsonl" "+ccv_pca_svh=$PV/$t" "$@" >"$PV/$t.log" 2>/dev/null
  python3 test/pca/svh.py compare "$PV/$t" >"$PV/$t.cmpfull" 2>&1
  tail -1 "$PV/$t.cmpfull" >"$PV/$t.cmp"; }
check() { local t=$1 why=""
  grep -q "^SVHOST shims=46/46 skewed=none" "$PV/$t.log" || why="$why hosted"
  grep -q " violations=0$" "$PV/$t.log" || why="$why violations"
  [ "$(lines "$PV/$t.cpp.log")" = "$(lines "$PV/$t.log")" ] || why="$why KERNEL"
  grep -qx "pca=rtl divergences=0" "$PV/$t.cmp" || why="$why $(cat "$PV/$t.cmp")"
  [ -z "$why" ] || fails="$fails $t:${why# }"; }

kernels="${*:-$(ls -d test/kernels/*/ | xargs -n1 basename)}"
nk=0; fails=""; onmodel=""
# A kernel that kills runs under WI's RAU model (CCV_RAU_IMPL=model) in both
# hosts. The default RAU stub (sim/skel/kernel.cpp) stops driving
# kill_warp_mask and kill_epoch once its kill ends, so both fall to 0; the RAU
# spec (Kill) and PI-7 (3) hold them to the next kill_valid, and the model
# does. PCA's RTL reads an epoch change without kill_valid as a kill that met
# a gated edge (pca_eng's kd, as ccv_rcu's kill_detect), so under the stub it
# drops its ack and acks epoch 0. PI-34 asks TI for the stub's hold; with it,
# this switch goes.
kills() { [ "$(tr ' ' '\n' <"$PV/$1.cpp.log" | sed -n 's/^kill=//p' | head -1)" != 0 ]; }
for k in $kernels; do
  run "$k" "$k"
  if kills "$k"; then CCV_RAU_IMPL=model run "$k" "$k"; onmodel="$onmodel $k"; fi
  check "$k"; nk=$((nk + 1))
done
for k in stall vadd4 swap provswap; do
  rdy=1; cfg=""
  [ "$k" = provswap ] && cfg=demote_mlc_miss=150,demote_fallback=150 rdy=0
  CCV_RAU_READY=$rdy CCV_OOE_CONFIG=$cfg CCV_RAU_DEMOTE=mlc CCV_RAU_RULE=evict \
    CCV_RAU_CONCURRENT=0 CCV_RAU_MIG_MAX=64 run "$k" "${k}_demote"
  check "${k}_demote"; nk=$((nk + 1))
done
CCV_RAU_CONCURRENT=1 CCV_RAU_DEMOTE=at:760 run transp4 transp4_at760; check transp4_at760; nk=$((nk + 1))
CCV_RAU_CONCURRENT=1 CCV_RAU_DEMOTE=mlc run contend contend_mlc; check contend_mlc; nk=$((nk + 1))
msgs=$(cat "$PV"/*.cmpfull | grep -oE '[0-9]+ messages' | awk '{s += $1} END {print s + 0}')
if [ -z "$fails" ]; then
  say "PCA RTL in the SV top: == C++, == model" "PASS ($nk runs, $msgs PCA messages, pca=rtl divergences=0)"
  [ -z "$onmodel" ] || say "  ...under the RAU model (they kill; PI-34)" "$(echo $onmodel | wc -w):$onmodel"
else
  bad "PCA RTL in the SV top" "${fails# }"
fi

# Controls, on swap with the serial evict RAU (it restores).
missed=""
out=$(python3 test/pca/svh.py compare "$PV/swap_demote" --control msg 2>/dev/null)
echo "$out" | tail -1 | grep -qx "pca=rtl divergences=[1-9][0-9]*" || missed="$missed msg"
ctl() { ( export CCV_RAU_READY=1 CCV_RAU_DEMOTE=mlc CCV_RAU_RULE=evict CCV_RAU_CONCURRENT=0 CCV_RAU_MIG_MAX=64
          run swap "$@" ); }
ctl skew +ccv_shim_delay=u_pca
grep -q "^SVHOST .* skewed=u_pca$" "$PV/skew.log" && grep -qx "pca=rtl divergences=[1-9][0-9]*" "$PV/skew.cmp" ||
  missed="$missed shadow-late"
ctl flip +ccv_pca_svh_flip
[ "$(lines "$PV/flip.cpp.log")" != "$(lines "$PV/flip.log")" ] || missed="$missed flip"
if [ -z "$missed" ]; then
  say "  ...controls: msg, shadow late, flip" "PASS (each caught)"
else
  bad "PCA RTL in the SV top: controls" "not caught:$missed"
fi
[ "${CCV_PCA_SVH_KEEP:-0}" = 1 ] || rm -f "$PV"/*.vcd "$PV"/*.obs
exit $fail
