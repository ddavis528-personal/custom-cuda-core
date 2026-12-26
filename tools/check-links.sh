#!/usr/bin/env bash
# params/links.json: the repeater split across hardening wrappers
# (docs/physical.md, "Wrappers and links").
#
# The design's own file repeats nothing yet, so everything else in the gate
# runs at STAGES 0. This is where a split is exercised, twice over:
#
#   1. Malformed configurations, each refused by tools/ccv_links.py with its
#      reason named -- a validator that accepts a bad file builds a machine
#      nobody specified.
#
#   2. test/phys/links_split.json -- every feature at once: a link split
#      between both ends, feedthroughs across MIU, SPM and a neighbouring
#      lane, the lockstep lane channels, both EXTERNAL links -- built into a
#      copy of the tree and put through what the real one gets:
#        - the top-level rule, top and wrappers, both views;
#        - the S0 suite: clean seeds, every credit home, every control;
#        - the wiring, traced flop by flop, equal to the C++ skeleton's,
#          stage counts included;
#        - every S1 kernel's final state equal to ccv-sim's;
#        - the SV-hosted run equal to the C++-hosted one, cycle for cycle,
#          kernels and controls: the SV repeaters in the wrappers and the C++
#          skeleton's link model are the same machine.
set -uo pipefail
cd "$(dirname "$0")/.."
R=$(pwd)
B="$R/build"
fail=0
say() { printf '  %-46s %s\n' "$1" "$2"; }
bad() { say "$1" "FAIL -- $2"; fail=1; }
field() { tr ' ' '\n' <"$1" | sed -n "s/^$2=//p" | head -1; }

# -- 1. the validator ---------------------------------------------------------
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
refused=0; missed=""
while IFS='|' read -r want json; do
  [ -z "$want" ] && continue
  printf '{"links": [%s]}\n' "$json" >"$T/bad.json"
  if out=$(CCV_LINKS="$T/bad.json" python3 tools/gen-skel.py --check 2>&1); then
    missed="$missed [accepted: $json]"
  elif ! grep -q -- "$want" <<<"$out"; then
    missed="$missed [$want: $(grep -m1 -v problem <<<"$out" | xargs)]"
  else
    refused=$((refused + 1))
  fi
done <<'CASES'
no channel|{"channel": "nope", "route": "src:0 > dst:0"}
not 'wrapper:stages'|{"channel": "fet_dec_instr", "route": "src:1 > miu > dst:0"}
a route runs|{"channel": "fet_dec_instr", "route": "miu:1 > dst:0"}
EXTERNAL|{"channel": "exb_ext_out", "route": "src:0 > dst:2"}
its own end|{"channel": "fet_dec_instr", "route": "src:0 > dec:1 > dst:0"}
no wrapper|{"channel": "fet_dec_instr", "route": "src:0 > nope:1 > dst:0"}
more than 16|{"channel": "fet_dec_instr", "route": "src:17 > dst:0"}
unknown key|{"channel": "fet_dec_instr", "stage": 1, "route": "src:0 > dst:0"}
also set by|{"channel": "fet_dec_instr", "route": "src:1 > dst:0"}, {"channel": "fet_dec_instr", "route": "src:0 > dst:1"}
totals differ|{"channel": "rcu_lane_ops", "copies": [3], "route": "src:0 > dst:1"}
src stages differ|{"channel": "rcu_lane_ops", "route": "src:0 > dst:1"}, {"channel": "rcu_lane_ops", "copies": [3], "route": "src:1 > dst:0"}
latency-matched with|{"channel": "ooe_fet_redirect", "route": "src:1 > dst:0"}
CASES
if [ -z "$missed" ]; then
  say "links.json: malformed configurations refused" "PASS ($refused cases, each by name)"
else
  bad "links.json validator" "${missed# }"
fi

# An interim top (OA 522, OI-249): ccv_<b> with a non-empty ccv_<b>.tp.txt is
# not RTL yet, so "all" stays legal for it; once the list empties it counts,
# and the control (an emptied list) must put it back among the RTL tops.
if python3 - <<'PY'
import os, sys, tempfile
sys.path.insert(0, "tools")
import ccv_links as lk
r = tempfile.mkdtemp()
os.makedirs(os.path.join(r, "rtl", "zz"))
open(os.path.join(r, "rtl", "zz", "ccv_zz.sv"), "w").write("module ccv_zz;\nendmodule\n")
tp = os.path.join(r, "rtl", "zz", "ccv_zz.tp.txt")
open(tp, "w").write("# test ports\ntp_a\n")
interim = "zz" not in lk.rtl_tops(r)
open(tp, "w").write("# emptied\n\n")
emptied = "zz" in lk.rtl_tops(r)
os.remove(tp)
plain = "zz" in lk.rtl_tops(r)
sys.exit(0 if (interim and emptied and plain) else 1)
PY
then
  say "rtl_tops: an interim top with test ports is not RTL" "PASS (control: an emptied tp.txt counts it again)"
else
  bad "rtl_tops interim top" "a listed tp.txt was counted as RTL, or an emptied one was not"
fi

# no_flop, on a copy of the design's own file with one entry changed: each
# refused by name. A DPI block's sending end off no_flop is a second register
# in series, a link stage no derive counts (AR's rev 309 (1)). The first
# case takes one sending end of a DPI block (ooe) off; rcu, whose top is RTL
# since RI-33, may take its sending ends off, so it is not the case's block.
refused=0; missed=""
while IFS='|' read -r want edit; do
  [ -z "$want" ] && continue
  python3 - "$edit" >"$T/nf.json" <<'PY'
import json, sys
d = json.load(open("params/links.json"))
exec(sys.argv[1], {"nf": d["no_flop"]})
json.dump(d, sys.stdout)
PY
  if out=$(CCV_LINKS="$T/nf.json" python3 tools/gen-skel.py --check 2>&1); then
    missed="$missed [accepted: $edit]"
  elif ! grep -q -- "$want" <<<"$out"; then
    missed="$missed [$want: $(grep -m1 -v problem <<<"$out" | xargs)]"
  else
    refused=$((refused + 1))
  fi
done <<'CASES'
ooe is a DPI block, so its sending end of ooe_rcu_issue stays no_flop|nf[0]["block"].remove("ooe"); nf.append({"block": "ooe", "channels": "all", "except": ["ooe_rcu_issue"], "why": "x"})
fet is a DPI block, so its sending end of|nf[0]["block"].remove("fet")
says no why|nf[1].pop("why")
has no end of channel 'fet_dec_instr'|nf[1]["channels"].append("fet_dec_instr")
"except" goes only with channels "all"|nf[1]["except"] = ["ooe_rcu_map"]
except: rcu has no end of channel 'fet_dec_instr'|nf[1]["channels"] = "all"; nf[1]["except"] = ["miu_rcu_data", "fet_dec_instr"]
is already no_flop|nf.append({"block": "fet", "channels": ["fet_dec_instr"], "why": "x"})
CASES
if [ -z "$missed" ]; then
  say "links.json: malformed no_flop refused" "PASS ($refused cases, each by name)"
else
  bad "links.json no_flop validator" "${missed# }"
fi

# credit_on_receipt (AR's rev 322, RA-41), on a copy of the design's own file
# with one entry changed: each refused by name. On a zero-cycle end there is
# no boundary flop to load the credit from; off its listed ends no schema
# contract carries the receiving block's promise.
refused=0; missed=""
while IFS='|' read -r want edit; do
  [ -z "$want" ] && continue
  python3 - "$edit" >"$T/cor.json" <<'PY'
import json, sys
d = json.load(open("params/links.json"))
exec(sys.argv[1], {"cor": d["credit_on_receipt"], "nf": d["no_flop"]})
json.dump(d, sys.stdout)
PY
  if out=$(CCV_LINKS="$T/cor.json" python3 tools/gen-skel.py --check 2>&1); then
    missed="$missed [accepted: $edit]"
  elif ! grep -q -- "$want" <<<"$out"; then
    missed="$missed [$want: $(grep -m1 -v problem <<<"$out" | xargs)]"
  else
    refused=$((refused + 1))
  fi
done <<'CASES'
a zero-cycle end (no_flop)|cor.append({"end": "lane_rcu_res@rcu", "why": "x"})
is not miu_rcu_data's destination|cor.append({"end": "miu_rcu_data@miu", "why": "x"})
a zero-cycle end (no_flop)|cor.append({"end": "ooe_rcu_issue@rcu", "why": "x"})
not listed: ccv_ooe_rcu_map carries no credit_on_receipt contract|nf[1]["channels"].remove("ooe_rcu_map"); cor.append({"end": "ooe_rcu_map@rcu", "why": "x"})
listed twice|cor.append(dict(cor[0]))
says no why|cor[0].pop("why")
an end is '<channel>@<block type>'|cor.append({"end": "miu_rcu_data", "why": "x"})
unknown key|cor[0]["when"] = "x"
CASES
if [ -z "$missed" ]; then
  say "links.json: credit_on_receipt off its ends refused" "PASS ($refused cases, each by name)"
else
  bad "links.json credit_on_receipt validator" "${missed# }"
fi

# credit_form (AR 428; RA-160/162), on a copy of the design's own file with
# one entry changed: each refused by name. A form is a credited channel's
# sending end's; REG at a flopped sending end runs below full rate at the
# depth it adds (tools/check-formal.sh, credit ends reg). And the entry is
# read: without rcu_pca_mig's COMB entry (RA 202 (3)), RCU's RTL sender
# takes the default REG_LATE, and its checker's DEPTH (the generated bank)
# moves by one. The flopped-end case sets the entry back to REG on its copy,
# the one form refused there.
refused=0; missed=""
while IFS='|' read -r want edit; do
  [ -z "$want" ] && continue
  python3 - "$edit" >"$T/cf.json" <<'PY'
import json, sys
d = json.load(open("params/links.json"))
exec(sys.argv[1], {"cf": d["credit_form"], "nf": d["no_flop"], "pb": d["no_flop_port_budget"]})
json.dump(d, sys.stdout)
PY
  if out=$(CCV_LINKS="$T/cf.json" python3 tools/gen-skel.py --check 2>&1); then
    missed="$missed [accepted: $edit]"
  elif ! grep -q -- "$want" <<<"$out"; then
    missed="$missed [$want: $(grep -m1 -v problem <<<"$out" | xargs)]"
  else
    refused=$((refused + 1))
  fi
done <<'CASES'
REG at a flopped sending end|cf[0]["form"] = "REG"; nf[1]["channels"].remove("rcu_pca_mig"); pb[:] = [e for e in pb if e["end"] != "rcu_pca_mig@rcu"]
is not rcu_pca_mig's source|cf.append({"end": "rcu_pca_mig@pca", "form": "COMB", "why": "x"})
is fixed_latency|cf.append({"end": "rcu_lane_ops@rcu", "form": "COMB", "why": "x"})
is not one of|cf[0]["form"] = "FAST"
listed twice|cf.append(dict(cf[0]))
says no why|cf[0].pop("why")
unknown key|cf[0]["when"] = "x"
an end is '<channel>@<block type>'|cf.append({"end": "rcu_pca_mig", "form": "REG", "why": "x"})
stale|cf.clear()
CASES
if [ -z "$missed" ]; then
  say "links.json: credit_form off its ends refused, read" "PASS ($refused cases, each by name)"
else
  bad "links.json credit_form validator" "${missed# }"
fi

# no_flop_port_budget (AR's rev 326), on a copy of the design's own file with
# one entry changed: each refused by name. Only a no-flop receiving end whose
# link takes no stage is held to its port budget; a flopped end's logic is
# behind the wrapper's flop, and a sending end stays at 0 NGD but for its
# credit input, an entry with "port": "credit" (AR 442 (1)): one naming its
# valid, a payload field or its lead, or no port, is refused.
refused=0; missed=""
while IFS='|' read -r want edit; do
  [ -z "$want" ] && continue
  python3 - "$edit" >"$T/pb.json" <<'PY'
import json, sys
d = json.load(open("params/links.json"))
exec(sys.argv[1], {"pb": d["no_flop_port_budget"], "nf": d["no_flop"], "lk": d["links"]})
json.dump(d, sys.stdout)
PY
  if out=$(CCV_LINKS="$T/pb.json" python3 tools/gen-skel.py --check 2>&1); then
    missed="$missed [accepted: $edit]"
  elif ! grep -q -- "$want" <<<"$out"; then
    missed="$missed [$want: $(grep -m1 -v problem <<<"$out" | xargs)]"
  else
    refused=$((refused + 1))
  fi
done <<'CASES'
a flopped end (not no_flop)|pb.append({"end": "miu_rcu_data@rcu", "why": "x"})
is not lane_rcu_res's destination|pb.append({"end": "lane_rcu_res@lane", "why": "x"})
an end is '<channel>@<block type>'|pb.append({"end": "nosuch_chan@rcu", "why": "x"})
its link takes a repeater stage|lk.append({"channel": "lane_rcu_res", "route": "src:1 > dst:0"})
listed twice|pb.append(dict(pb[0]))
says no why|pb[0].pop("why")
unknown key|pb[0]["when"] = "x"
budgets its valid at a sending end|pb.append({"end": "rcu_pca_mig@rcu", "port": "valid", "why": "x"})
budgets payload field row_data at a sending end|pb.append({"end": "rcu_pca_mig@rcu", "port": "row_data", "why": "x"})
budgets its lead at a sending end|pb.append({"end": "rcu_ooe_done@rcu", "port": "lead_br_taken", "why": "x"})
budgets its lead at a sending end|pb.append({"end": "rcu_pca_mig@rcu", "port": "lead", "why": "x"})
is fixed_latency: its sending end has no credit|pb.append({"end": "rcu_lane_ops@rcu", "port": "credit", "why": "x"})
a flopped end (not no_flop)|nf[1]["channels"].remove("rcu_pca_mig")
names port 'credit' at a receiving end|pb[0]["port"] = "credit"
whose link is no second-kind link|pb.append({"end": "rcu_ooe_done@rcu", "port": "out", "budget": 4, "why": "x"})
whose link is no second-kind link|pb[:] = [e for e in pb if e["end"] != "lane_rcu_res@rcu"]
plus receiver 12 NGD is over 24|[e for e in pb if e["end"] == "lane_rcu_res@lane"][0].update(budget=13)
a number at least 0|[e for e in pb if e["end"] == "lane_rcu_res@lane"][0].pop("budget")
a number at least 0|[e for e in pb if e["end"] == "lane_rcu_res@lane"][0].update(budget="4")
a budget is an|pb[0]["budget"] = 4
names port 'out' at a receiving end|pb[0]["port"] = "out"
CASES
if [ -z "$missed" ]; then
  say "links.json: no_flop_port_budget off its ends refused" "PASS ($refused cases, each by name)"
else
  bad "links.json no_flop_port_budget validator" "${missed# }"
fi
# ...and a sending end's credit input taken (AR 442 (1)): rcu_pca_mig@rcu's
# entry, the design's own since AR 487 (RI-86 (d)), is read as that end's
# credit budget, and as no receiving end's; with it dropped from a copy, the
# end's credit is budgeted no more (the control).
if out=$(python3 - "$T/pbc.json" <<'PY' 2>&1
import json, sys
sys.path.insert(0, "tools")
import ccv_links as lk
ends, _ = lk.schema_ends()
recv, cred, _ = lk.port_budget_entries(sorted(ends), ends, "params/links.json")
assert ("rcu", "rcu_pca_mig") in cred and ("rcu", "rcu_pca_mig") not in recv, (recv, cred)
assert lk.no_flop_port_budget(sorted(ends), ends, "params/links.json") == recv
assert lk.no_flop_credit_budget(sorted(ends), ends, "params/links.json") == cred
d = json.load(open("params/links.json"))
d["no_flop_port_budget"] = [e for e in d["no_flop_port_budget"]
                            if not (e["end"] == "rcu_pca_mig@rcu" and e.get("port") == "credit")]
json.dump(d, open(sys.argv[1], "w"))
_, cred0, _ = lk.port_budget_entries(sorted(ends), ends, sys.argv[1])
assert ("rcu", "rcu_pca_mig") not in cred0, ("control: still budgeted", cred0)
# AR 630: lane_rcu_res@lane's "out" entry is read as that sending end's
# budget, 4 NGD, and as no receiving or credit end; dropped from a copy, the
# end is budgeted no more (the control).
send = lk.no_flop_send_budget(sorted(ends), ends, "params/links.json")
assert send == {("lane", "lane_rcu_res"): 4.0}, send
assert ("lane", "lane_rcu_res") not in recv | cred, (recv, cred)
d = json.load(open("params/links.json"))
d["no_flop_port_budget"] = [e for e in d["no_flop_port_budget"] if e.get("port") != "out"]
json.dump(d, open(sys.argv[1], "w"))
assert not lk.no_flop_send_budget(sorted(ends), ends, sys.argv[1]), "control: still budgeted"
# IN-189: the receiver's input budget is FLOP_TO_FLOP less a port's arrival,
# read from rtl/<blk>/budget/ (else rtl/<blk>/, the old place), else 12.
import os, tempfile
with tempfile.TemporaryDirectory() as t:
    def ngd(where, ports):
        os.makedirs(os.path.dirname(where), exist_ok=True)
        json.dump({"module": "ccv_rcu", "ports": ports}, open(where, "w"))
    assert lk.receive_budget("rcu", "lane_rcu_res", t) == 12.0
    old = os.path.join(t, "rtl", "rcu", "ccv_rcu.ngd.json")
    ngd(old, {"lane_rcu_res_payload": {"arrival": 15.0}})
    assert lk.receive_budget("rcu", "lane_rcu_res", t) == 10.0
    new = os.path.join(t, "rtl", "rcu", "budget", "ccv_rcu.ngd.json")
    ngd(new, {"lane_rcu_res_valid": {"arrival": 12.0},
              "lane_rcu_res_payload.x": {"arrival": 9.0},
              "other_payload": {"arrival": 1.0}})
    rb = lk.receive_budget("rcu", "lane_rcu_res", t)
    assert rb == 16.0, ("budget/ first, 25 less the least arrival", rb)
    # The control: read as arrival (the fault IN-189 (2) found), 4 + 12 would
    # pass the 24 sum; read right, 4 + 16 is still within it, and 9 + 16 not.
    assert 4 + rb <= lk.SECOND_KIND_SUM < 9 + rb
PY
); then
  say "links.json: a sending end's credit budget and a second-kind sender's out budget taken" "PASS"
else
  bad "links.json no_flop_port_budget credit entry" "$(tail -1 <<<"$out")"
fi

# -- 2. a busy split, end to end -------------------------------------------------
if ! command -v verilator >/dev/null 2>&1 || ! command -v yosys >/dev/null 2>&1; then
  say "split configuration" "SKIP -- needs verilator and yosys"
  exit $fail
fi
if [ ! -f "$B/oracle/vadd/oracle.jsonl" ]; then
  bad "split configuration" "no oracles -- tools/check-kernel.sh first"
  exit 1
fi
S="$B/links_split"
# Everything below runs in the copy, and gen-params --settle rewrites the
# parameters it finds: a copy or cd that failed would rewrite the real tree's
# (a full disk once left params/ccv_params.json cut short). So each step must
# succeed, or nothing more runs.
split() {
  rm -rf "$S" && mkdir -p "$S/build" || return 1
  for d in rtl sim tools params schema test docs; do cp -r "$d" "$S/" || return 1; done
  cp -r "$B/oracle" "$S/build/" && cp test/phys/links_split.json "$S/params/links.json" &&
    cd "$S" && [ "$(pwd -P)" != "$(cd "$R" && pwd -P)" ]
}
if ! split; then
  bad "split configuration" "could not make the split tree in $S (disk full?)"
  exit 1
fi
# Parameters first: the contracted latencies derive from the links
# (CCV_LAT_LANE from the lane channels' stages), and the stubs hold the
# lanes to them.
if ! { python3 tools/gen-params.py --settle && python3 tools/gen-params.py &&
       PYTHONPATH=tools python3 tools/gen-skel.py &&
       PYTHONPATH=tools python3 tools/gen-top.py; } \
     >build/gen.log 2>&1; then
  bad "split: generate" "$(tail -2 build/gen.log | xargs)"
  exit 1
fi
say "split: generated" "PASS ($(ls rtl/top/wrap | wc -l) wrapper modules)"

if out=$(python3 tools/check-top-pure.py 2>&1); then
  say "split: top and wrappers hold instances and nets" "PASS (both views)"
else
  bad "split: top-level rule" "$(grep -m1 -E '^  R[0-9]' <<<"$out")"
fi
# Hard reuse under a divergent split: the lanes hold three different things
# -- 30 the common split, lane 07 its own route, lane 06 a feedthrough -- so
# exactly three templates, parameter-free, none the same circuit.
if grep -q "lane: hard reuse, 3 template(s) for 32 instances" <<<"$out"; then
  say "split: lanes hard-reused, 3 templates for 32" "PASS (ccv_lane_w, _v1, _v2)"
else
  bad "split: lane hard reuse" "$(grep -m1 'hard reuse' <<<"$out")"
fi

./tools/check-skel.sh >build/skel_suite.log 2>&1
if grep -q "FAIL" build/skel_suite.log; then
  bad "split: S0 suite" "$(grep -m1 FAIL build/skel_suite.log | xargs)"
else
  say "split: S0 suite, every control, every credit home" "PASS"
fi

./build/skel/ccv-skel --dump-wiring build/wiring.txt
if out=$(python3 tools/check-top-wiring.py --wiring=build/wiring.txt 2>&1); then
  say "split: wiring traced flop by flop == C++" \
      "PASS ($(grep -oE '[0-9]+ slot\(s\) repeated, [0-9]+ flop' <<<"$out" | sed 's/ flop/ stages/'))"
else
  bad "split: wiring through repeaters" "$(sed -n 2p <<<"$out")"
fi

why=""
for k in $(ls -d test/kernels/*/ | xargs -n1 basename); do
  ./build/skel/ccv-skel --kernel "build/oracle/$k/oracle.jsonl" >"build/k_$k.log" 2>&1
  for kv in finished=1 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 \
            check_failures=0 overflows=0 credit_leaks=0 violations=0; do
    [ "$(field "build/k_$k.log" "${kv%%=*}")" = "${kv#*=}" ] || why="$why $k:$kv"
  done
done
[ -z "$why" ] && say "split: every S1 kernel == ccv-sim" "PASS (vadd $(field build/k_vadd.log cycles) cycles)" ||
  bad "split: S1 kernels" "${why# }"

# The lane-local bypass across the split (A-59, TI-8): stages on both lane
# channels stretch CCV_LAT_LANE and the window the lanes forward from, but
# not CCV_LAT_LANE_BYP, since producer and dependant cross the same links.
why=""
for k in $(ls -d test/kernels/*/ | xargs -n1 basename); do
  CCV_OOE_CONFIG=bypass=1 ./build/skel/ccv-skel --kernel "build/oracle/$k/oracle.jsonl" >"build/kb_$k.log" 2>&1
  for kv in finished=1 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 \
            check_failures=0 overflows=0 credit_leaks=0 violations=0; do
    [ "$(field "build/kb_$k.log" "${kv%%=*}")" = "${kv#*=}" ] || why="$why $k:$kv"
  done
done
nb=$(sed -n 's/^COVER .*lane_byp=\([0-9]*\).*/\1/p' build/kb_byp.log)
[ "${nb:-0}" -gt 0 ] || why="$why byp:lane_byp=${nb:-none}"
lat=$(sed -n 's/^static constexpr uint32_t kLatLane = \([0-9]*\);/\1/p' sim/generated/ccv_params.h)
[ -z "$why" ] && say "split: every kernel with OOE's bypass" "PASS (CCV_LAT_LANE $lat, still forwarded at 4; byp's $nb)" ||
  bad "split: kernels with OOE's bypass" "${why# }"

# RCU's RTL included: it holds at every derived CCV_LAT_LANE (RI-49; RA's
# rev 144), the split tree carrying miu_rcu_data@rcu's credit_on_receipt.
./tools/check-sv-hosted.sh >build/svh_suite.log 2>&1
if grep -q "FAIL" build/svh_suite.log; then
  bad "split: SV-hosted == C++-hosted" "$(grep -m1 FAIL build/svh_suite.log | xargs)"
else
  say "split: SV repeaters == C++ link model" \
      "PASS ($(ls -d test/kernels/*/ | wc -l) kernels, $(grep -o '([0-9]* controls)' build/svh_suite.log | tr -dc 0-9) controls, skew caught)"
fi

exit $fail
