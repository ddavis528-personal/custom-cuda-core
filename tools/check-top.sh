#!/usr/bin/env bash
# The SystemVerilog top level: rtl/top/ccv_top.sv, its generated block
# port lists and stubs, and test/top/tb_top.sv -- all from
# tools/gen-top.py.
#
# With stub blocks nothing moves, so what this proves is structural:
#   - it elaborates clean in all three tools, with and without the checker
#     bank and the trace sideband;
#   - it simulates, in Icarus and in Verilator, with the bank attached;
#   - synthesis sees no checker at all unless CCV_CHECK is defined (B-1);
#   - it holds block instances and nets and nothing else -- no gate, flop,
#     constant or clock gate -- every block holds its one ccv_common_clk, whose
#     own decision is the block's clk_gated, and eleven deliberately impure
#     copies are refused (tools/check-top-pure.py);
#   - its connectivity, EXTRACTED from the elaborated netlist, is bit for bit
#     the C++ skeleton's -- and a deliberately miswired copy is rejected.
set -uo pipefail
cd "$(dirname "$0")/.."
R=$(pwd)
B="$R/build"
mkdir -p "$B"
fail=0
say() { printf '  %-46s %s\n' "$1" "$2"; }
bad() { say "$1" "FAIL -- $2"; fail=1; }

CHK="rtl/if/ccv_common_chk_credit.sv rtl/if/ccv_common_chk_atomic.sv rtl/if/ccv_common_chk_lockstep.sv rtl/if/ccv_common_chk_binding.sv rtl/if/ccv_common_chk_outstanding.sv rtl/if/ccv_common_chk_notice.sv rtl/if/ccv_common_chk_wake.sv rtl/if/ccv_common_chk_hold.sv rtl/generated/ccv_common_chk_bank.sv"
STUBS=$(ls rtl/top/stubs/*.sv | tr '\n' ' ')
# The assertion package first: the checkers import it, and every tool wants a
# package declared before its first use.
PKG="rtl/ccv_assert_pkg.sv"
# The hardening wrappers, and the repeater they instantiate at every end.
WRAP="rtl/phys/ccv_common_rpt.sv $(ls rtl/top/wrap/*.sv | tr '\n' ' ')"
# Every block's clock gate, and the ctech view its ICG resolves to
# ($CCV_CTECH, default the simulation view; tools/ccv_ctech.py).
GATE="rtl/clk/ccv_common_clk.sv $(python3 tools/ccv_ctech.py | tr '\n' ' ')"
# The CSR header every stub but CRU's answers its slot with (TI-823).
HDR="rtl/common/ccv_common_csr_hdr.sv"
TOP="$GATE $HDR $STUBS $WRAP rtl/top/ccv_top.sv"
INC="-Irtl/include -Irtl/generated -Irtl/top/ports"

# -- Verilator -Wall, three builds people will actually run -----------------
if command -v verilator >/dev/null 2>&1; then
  for D in "" "-DCCV_CHECK" "-DCCV_CHECK -DCCV_TRACE"; do
    if verilator --lint-only --assert -Wall -Wno-DECLFILENAME -Wno-TIMESCALEMOD \
         $D $INC --top-module ccv_top $PKG $CHK $TOP >"$B/top_lint.log" 2>&1; then
      say "verilator -Wall: top ${D:-(synthesis view)}" "PASS"
    else
      bad "verilator -Wall: top ${D:-(synthesis view)}" \
          "$(grep -m1 -E '%(Warning|Error)' "$B/top_lint.log")"
    fi
  done
  # ...and it RUNS under Verilator with the bank and trace sideband attached.
  if verilator --binary -j 0 --assert --timing -Wno-fatal -Wno-TIMESCALEMOD \
       -DCCV_CHECK -DCCV_TRACE $INC --top-module tb --Mdir "$B/top_vo" \
       -CFLAGS "-I$R/sim/include -I$R/sim/generated" \
       $PKG $CHK $TOP test/top/tb_top.sv \
       "$R/sim/src/event.cpp" "$R/sim/dpi/ccv_event_dpi.cpp" \
       >"$B/top_vb.log" 2>&1; then
    out=$({ "$B/top_vo/Vtb" 2>&1 || true; } 2>/dev/null)
    if grep -q TOP_OK <<<"$out" && ! grep -q "CCV .* failed" <<<"$out"; then
      say "verilator: top + checker bank simulates quiet" "PASS"
    else
      bad "verilator: top simulates" "$(grep -m1 -E 'failed|Error' <<<"$out")"
    fi
    # The partner: a phantom credit on the outbound external port must be
    # reported by THAT channel's checker, by name -- so the bank in the SV top
    # is live and wired to the top's own ports.
    out=$({ "$B/top_vo/Vtb" +phantom 2>&1 || true; } 2>/dev/null)
    if grep -q "u_exb_ext_out_s0.*no_phantom_credit" <<<"$out"; then
      say "  ...+phantom: the bank in the top fires" "PASS"
    else
      bad "checker bank live in the SV top" "+phantom was not reported"
    fi
  else
    bad "verilator: top builds with checkers" "$(grep -m1 -i error "$B/top_vb.log")"
  fi
fi

# -- Icarus: the same top, both ways ----------------------------------------
if command -v iverilog >/dev/null 2>&1; then
  for D in "" "-DCCV_CHECK"; do
    if iverilog -g2012 -gassertions $D $INC -o "$B/top.vvp" -s tb \
         $PKG $CHK $TOP test/top/tb_top.sv >"$B/top_iv.log" 2>&1; then
      out=$(vvp "$B/top.vvp" 2>&1)
      if grep -q TOP_OK <<<"$out" && ! grep -q "CCV .* failed" <<<"$out"; then
        say "icarus: top simulates ${D:-(no checkers)}" "PASS"
      else
        bad "icarus: top simulates ${D:-}" "$(grep -m1 -E 'failed|ERROR' <<<"$out")"
      fi
    else
      bad "icarus: top compiles ${D:-}" "$(head -1 "$B/top_iv.log")"
    fi
  done
fi

# -- Yosys: the synthesis view has every block and no checker ---------------
if command -v yosys >/dev/null 2>&1; then
  # read_slang (tools/ccv_slang.py, IN-24 (3)): the top read whole, every
  # block, wrapper, checker and clock cell as a shell (an empty black box with
  # its ports), so the top's own instances are what is counted. read_slang
  # flattens what it elaborates; Verilator and Icarus above elaborate every
  # body.
  view() {   # $1 = defines (CCV_CHECK or none), $2 = extra files; prints "<blocks> <checkers>"
    yosys -p "$(python3 - "$1" "$2 ${TOP% rtl/top/ccv_top.sv}" <<'PY'
import sys
sys.path.insert(0, "tools")
import ccv_slang as c
files = ["rtl/ccv_assert_pkg.sv", "rtl/top/ccv_top.sv"]
print(c.read_cmd(files, "ccv_top", defines=sys.argv[1].split(),
                 shells=c.shells(files, sys.argv[2].split())))
PY
); hierarchy -check -top ccv_top; select -list t:ccv_*" \
      2>&1 | awk '/^ccv_top\/u_/ {n++} /^ccv_top\/u_checkers$/ {c++}
                  END {print n+0, c+0}'
  }
  read -r nb nc <<<"$(view "" "")"
  read -r nb2 nc2 <<<"$(view "CCV_CHECK" "$CHK")"
  if [ "$nb" = "45" ] && [ "$nc" = "0" ] && [ "$nc2" = "1" ]; then
    say "yosys: 45 blocks; checkers only under CCV_CHECK" "PASS"
  else
    bad "yosys synthesis view" \
        "blocks $nb, checkers $nc without CCV_CHECK / $nc2 with (want 45, 0, 1)"
  fi
fi

# -- the top-level rule: block instances and nets, nothing else -------------
# No gate, flop, constant or clock gate at the top: each block gates core_clk
# inside itself. Checked on the elaborated netlist, both views, and each
# mutant -- the clock gate the top used to have among them -- must be refused
# for the rule it breaks.
if command -v yosys >/dev/null 2>&1; then
  if out=$(python3 tools/check-top-pure.py 2>&1); then
    say "top and wrappers: only instances and nets" "PASS (both views)"
  else
    bad "top: only block instances and nets" "$(grep -m1 -E '^  R[0-9]' <<<"$out")"
  fi
  refused=""
  for m in gate tie flop float unloaded wrapgate wraptie dupreuse paramreuse gatetie gateclk rptunits cortie corfree nstieother nstieone nsfree bisttieone bistunlisted; do
    python3 tools/check-top-pure.py --mutate=$m >"$B/top_pure_$m.log" 2>&1
    rc=$?
    [ $rc -eq 1 ] && refused="$refused $m" ||
      bad "top rule refuses a $m" "$(grep -m1 -E 'MUTANT|TOP_PURE ok|mutation' "$B/top_pure_$m.log")"
  done
  [ "$refused" = " gate tie flop float unloaded wrapgate wraptie dupreuse paramreuse gatetie gateclk rptunits cortie corfree nstieother nstieone nsfree bisttieone bistunlisted" ] &&
    say "  ...and refuses 19 impure copies: top, wrapper, reuse, gate, units, credit on receipt, no stall, BIST tie" "PASS"
fi

# -- connectivity: the elaborated SV top IS the C++ skeleton's wiring -------
if [ -x "$B/skel/ccv-skel" ] && "$B/skel/ccv-skel" --dump-wiring "$B/wiring.txt"; then
  if out=$(python3 tools/check-top-wiring.py --wiring="$B/wiring.txt" 2>&1); then
    say "SV top wiring == C++ skeleton wiring" \
        "PASS ($(grep -oE '[0-9]+ bits' <<<"$out"))"
  else
    bad "SV top wiring == C++ skeleton wiring" "$(echo "$out" | sed -n 2p)"
  fi
  # Refused means a FAIL verdict: a missing mutation site exits 3 and is no
  # refusal.
  # Captured, not piped to grep -q: under pipefail a grep that quits at its
  # first match would fail the pipeline through the writer's SIGPIPE.
  mut=$(python3 tools/check-top-wiring.py --wiring="$B/wiring.txt" --mutate 2>&1)
  if ! grep -q "^TOPWIRING mutated top: FAIL" <<<"$mut"; then
    bad "wiring check rejects a miswired top" "the mutated top was not refused"
  else
    say "  ...and rejects a lane swapped in a copy" "PASS"
  fi
  mut=$(python3 tools/check-top-wiring.py --wiring="$B/wiring.txt" --mutate-nostall 2>&1)
  if ! grep -q "is not tied to 0" <<<"$mut"; then
    bad "wiring check rejects an untied no_stall sender" "the untied top was not refused"
  else
    say "  ...and rejects an untied no_stall sender stall (AR 586)" "PASS"
  fi
  mut=$(python3 tools/check-top-wiring.py --wiring="$B/wiring.txt" --mutate-level 2>&1)
  if ! grep -q "credit input .* is not tied to 0" <<<"$mut"; then
    bad "wiring check rejects an untied level sender credit" "the untied top was not refused"
  else
    say "  ...and rejects an untied level sender credit (TI-962 (b))" "PASS"
  fi
  mut=$(python3 tools/check-top-wiring.py --wiring="$B/wiring.txt" --mutate-dedicated 2>&1)
  if ! grep -q "is not rau's kill_warp_mask_syu net" <<<"$mut"; then
    bad "wiring check rejects SYU's kill_warp_mask on the shared net" "the shared top was not refused"
  else
    say "  ...and rejects SYU's dedicated kill_warp_mask on the shared net (WA-42)" "PASS"
  fi
else
  bad "SV top wiring == C++ skeleton wiring" \
      "no skeleton binary -- run tools/check-skel.sh first"
fi

exit $fail
