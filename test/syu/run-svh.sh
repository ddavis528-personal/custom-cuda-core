#!/usr/bin/env bash
# SYU's RTL in the SV top (CCV_SYU_RTL; TI-958), run locally until TI's hook
# in tools/check-sv-hosted.sh lands. PCA's (test/pca/run-svh.sh) is the
# pattern. It builds the top with test/syu/ccv_syu_svh.sv (svh.py prep
# --shim) in place of SYU's DPI shim, and runs every kernel at the default
# config, both hosts with SYU's model (CCV_SYU_IMPL=model: the stub is not
# cycle-exact to the RTL). Each run: every shim hosted, no checker
# violation, the KERNEL/UNUSED/COVER lines the C++ skeleton prints for the
# same run, and "syu=rtl divergences=0" (svh.py compare). Then the
# controls, on CONTROL_KERNEL: msg (the compare's own), the shadow a cycle
# late (+ccv_shim_delay=u_syu), and the flip (+ccv_syu_svh_flip: bit 0 of
# every release to OOE wrong on the top's net; the KERNEL compare must fail).
#   test/syu/run-svh.sh [kernel...]     needs build/skel/ccv-skel and build/oracle
# It matches only with TI's swap (TI-954): while params/links.json keeps SYU
# in no_flop "all", the shim is the boundary register and the RTL top, which
# leaves its receiving ends' boundary flop to the wrapper (SA-31 (1)), sees
# every crossing a cycle early. Run before the swap, it diverges by design.
set -uo pipefail
export CCV_SYU_IMPL=model
CONTROL_KERNEL=${CCV_SYU_SVH_CONTROL:-transp4}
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
PG="$B/svh_syu_gen"; PV="$B/svh_syu"; VO="$B/svh_syu_vo"
if ! PSRC=$(python3 test/syu/svh.py prep --out "$PG" --shim 2>"$B/svh_syu_prep.log"); then
  bad "SYU RTL in the SV top: builds" "svh.py prep: $(head -1 "$B/svh_syu_prep.log")"
  exit 1
fi
SVP="rtl/ccv_assert_pkg.sv $CHK $GATE $(ls rtl/top/dpi/*.sv | grep -v '/ccv_syu\.sv$' | tr '\n' ' ')"
SVP="$SVP rtl/phys/ccv_common_rpt.sv $(ls rtl/top/wrap/*.sv | tr '\n' ' ') rtl/top/ccv_top.sv test/top/tb_ext.sv test/top/tb_sv_hosted.sv"
SVP="$SVP $(echo "$PSRC" | tr '\n' ' ')"
if ! nice verilator --binary -j "${CCV_JOBS:-2}" --assert --timing -Wno-fatal -Wno-TIMESCALEMOD \
     -DCCV_CHECK -DCCV_TRACE -DCCV_SYU_RTL $INC --top-module tb --Mdir "$VO" -o ccv-svh \
     -CFLAGS "-std=c++17 -O1 -I$R/sim/include -I$R/sim/generated -I$R/sim/skel" \
     $SVP "$R/sim/skel/dpi_host.cpp" $BLOCKS \
     "$R/sim/skel/oracle.cpp" "$R/sim/skel/machine.cpp" "$R/sim/skel/portdump.cpp" \
     "$R/sim/skel/exerciser.cpp" "$R/sim/src/event.cpp" \
     "$R/sim/dpi/ccv_event_dpi.cpp" >"$B/svh_syu_build.log" 2>&1; then
  bad "SYU RTL in the SV top: builds" "$(grep -m1 -iE '%Error|error:' "$B/svh_syu_build.log")"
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
  "$SVH" "+ccv_oracle=$B/oracle/$k/oracle.jsonl" "+ccv_syu_svh=$PV/$t" "$@" >"$PV/$t.log" 2>/dev/null
  python3 test/syu/svh.py compare "$PV/$t" >"$PV/$t.cmpfull" 2>&1
  tail -1 "$PV/$t.cmpfull" >"$PV/$t.cmp"; }
check() { local t=$1 why=""
  grep -q "^SVHOST shims=46/46 skewed=none" "$PV/$t.log" || why="$why hosted"
  grep -q " violations=0$" "$PV/$t.log" || why="$why violations"
  [ "$(lines "$PV/$t.cpp.log")" = "$(lines "$PV/$t.log")" ] || why="$why KERNEL"
  grep -qx "syu=rtl divergences=0" "$PV/$t.cmp" || why="$why $(cat "$PV/$t.cmp")"
  [ -z "$why" ] || fails="$fails $t:${why# }"; }

kernels="${*:-$(ls -d test/kernels/*/ | xargs -n1 basename)}"
nk=0; fails=""
for k in $kernels; do
  run "$k" "$k"
  check "$k"; nk=$((nk + 1))
done
msgs=$(cat "$PV"/*.cmpfull | grep -oE '[0-9]+ messages' | awk '{s += $1} END {print s + 0}')
if [ -z "$fails" ]; then
  say "SYU RTL in the SV top: == C++, == model" "PASS ($nk runs, $msgs SYU messages, syu=rtl divergences=0)"
else
  bad "SYU RTL in the SV top" "${fails# }"
fi

# Controls, on CONTROL_KERNEL: transp4, four warps at two barriers, so SYU
# releases warps (barinitf faults before its first barrier: nothing to flip).
missed=""
[ -f "$PV/$CONTROL_KERNEL.vcd" ] || run "$CONTROL_KERNEL" "$CONTROL_KERNEL"
out=$(python3 test/syu/svh.py compare "$PV/$CONTROL_KERNEL" --control msg 2>/dev/null)
echo "$out" | tail -1 | grep -qx "syu=rtl divergences=[1-9][0-9]*" || missed="$missed msg"
run "$CONTROL_KERNEL" skew +ccv_shim_delay=u_syu
grep -q "^SVHOST .* skewed=u_syu$" "$PV/skew.log" && grep -qx "syu=rtl divergences=[1-9][0-9]*" "$PV/skew.cmp" ||
  missed="$missed shadow-late"
run "$CONTROL_KERNEL" flip +ccv_syu_svh_flip
[ "$(lines "$PV/flip.cpp.log")" != "$(lines "$PV/flip.log")" ] || missed="$missed flip"
if [ -z "$missed" ]; then
  say "  ...controls: msg, shadow late, flip" "PASS (each caught)"
else
  bad "SYU RTL in the SV top: controls" "not caught:$missed"
fi
[ "${CCV_SYU_SVH_KEEP:-0}" = 1 ] || rm -f "$PV"/*.vcd "$PV"/*.obs
exit $fail
