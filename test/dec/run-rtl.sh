#!/usr/bin/env bash
# EI's DEC RTL benches under Verilator, assertions on (DEC tab D13, item
# 11): each module against the DEC model. One PASS line each; any failure
# fails the run.
#   dec_slot: test/dec/dec_slot_tb.cpp, three seeds, every head's uops held
#             to the model's decode (decodeWord, buildUops) and the queue,
#             kill and credit timing to dec_core's; and its controls held
#             (the held mask ignored), killq (the clear spares the queue),
#             crack (one uop an instruction), sext (decodeWord's
#             dec-no-sext), credit (credits a cycle late), each of which
#             must fail, lead (warp_id with the payload, not the valid;
#             FA-35 (1)), which must fail too, and upper (FET's bytes past the length nonzero),
#             which dec_slot_instr_len must stop.
set -uo pipefail
cd "$(dirname "$0")/../.."
B=build/dec-rtl; mkdir -p "$B"
fail=0
say() { printf '  %-52s %s\n' "$1" "$2"; }
if ! test/dec/cg-build.sh dec_slot "$B/dec_slot" >"$B/dec_slot.build.log" 2>&1; then
  say dec_slot "FAIL (build; $B/dec_slot.build.log)"; exit 1
fi
tb=$B/dec_slot/tb
for seed in 1 2 3; do
  if "$tb" --seed "$seed" --cycles 100000 >"$B/dec_slot.$seed.log" 2>&1 &&
     grep -q ": PASS$" "$B/dec_slot.$seed.log"; then
    say "dec_slot seed $seed" "PASS ($(grep -o '[0-9]* uops checked' "$B/dec_slot.$seed.log"))"
  else
    say "dec_slot seed $seed" "FAIL ($B/dec_slot.$seed.log)"; tail -5 "$B/dec_slot.$seed.log" | sed 's/^/    /'; fail=1
  fi
done
for c in held killq crack sext credit lead; do
  if ! "$tb" --cycles 20000 --control "$c" >"$B/dec_slot.$c.log" 2>&1; then
    say "dec_slot control $c" "caught"
  else
    say "dec_slot control $c" "NOT CAUGHT ($B/dec_slot.$c.log)"; fail=1
  fi
done
if ! "$tb" --cycles 20000 --control upper >"$B/dec_slot.upper.log" 2>&1 &&
   grep -q "Assertion failed in .*dec_slot_instr_len" "$B/dec_slot.upper.log"; then
  say "dec_slot control upper" "caught"
else
  say "dec_slot control upper" "NOT CAUGHT ($B/dec_slot.upper.log)"; fail=1
fi
exit $fail
