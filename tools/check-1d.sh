#!/usr/bin/env bash
# Stage 1d exit criteria (§8):
#
#   "style guide written (§9); lint rules FAIL a deliberately non-compliant
#    sample module -- demonstrated to bite, not merely configured;
#    shared-parameter generation produces matching C++ and RTL definitions
#    from one source"
#
# The middle criterion is checked per RULE, not in aggregate. A fixture that
# trips eight of eleven rules still "fails lint", and the three that went quiet
# would not be noticed until a block relied on one of them.
set -uo pipefail
cd "$(dirname "$0")/.."

TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
fail=0
say() { printf '  %-46s %s\n' "$1" "$2"; }
bad() { say "$1" "FAIL -- $2"; fail=1; }

# -- the style guide exists and documents every rule -----------------------
GUIDE=docs/rtl-coding-style.md
if [ -f "$GUIDE" ]; then
  say "style guide present" "PASS"
else
  bad "style guide present" "$GUIDE missing"
fi

# -- lint bites, rule by rule ---------------------------------------------
# Both fixtures, and CCV-L12 pointed at the fixture schema -- it is a
# cross-file rule keyed on schema/interfaces.json, so it cannot be
# counter-exampled by a .sv file alone.
python3 tools/lint-rtl.py rtl/lint/bad_module.sv >"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py --schema=rtl/lint/bad_interfaces.json \
  rtl/lint/bad_if_checker.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_xprop.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_naming.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_feedback.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_copy.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_table.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_table2.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_table3.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_table4.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_compound.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_midx.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_conn.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_conn2.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_tport.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_conn3.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_conn4.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_tport2.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_conn5.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_conn6.sv >>"$TMP/bad.log" 2>&1
CCV_LINT_FIXTURE_UNITS=reference_xc python3 tools/lint-rtl.py rtl/lint/bad_conn7.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_conn8.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_tport3.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_conn9.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_conn10.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_conn11.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_conn12.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_conn13.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_conn14.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_conn15.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_tport4.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_declare.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_v95.sv >>"$TMP/bad.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/bad_module_names.sv >"$TMP/names.log" 2>&1
python3 tools/lint-rtl.py --blocks=rtl/lint/bad_blocks.json \
  rtl/lint/ccv_reference.sv >>"$TMP/names.log" 2>&1
# The generated design (rtl/top, rtl/generated) is outside the per-file walk,
# so its names are checked by a pass of their own. Its counter-example: the
# real top under the name it had before OI-37.
mkdir -p "$TMP/gen"
sed 's/^module ccv_top /module ccv_core_top /' rtl/top/ccv_top.sv >"$TMP/gen/ccv_core_top.sv"
python3 tools/lint-rtl.py --names="$TMP/gen" rtl/lint/ccv_reference.sv >>"$TMP/names.log" 2>&1
cat "$TMP/names.log" >>"$TMP/bad.log"
if grep -q "CCV-L" "$TMP/bad.log"; then false; else true; fi
if [ $? -eq 0 ]; then
  bad "lint fails the non-compliant sample" "it passed"
else
  say "lint fails the non-compliant sample" "PASS"
fi

# Every rule the linter defines must be demonstrated by the fixture. Deriving
# the expected list from the source rather than hardcoding it means a new rule
# added without a counter-example fails here, instead of shipping unexercised.
# Both construction forms: add("CCV-Lnn", ...) for per-file rules and
# Finding("CCV-Lnn", ...) for the cross-file ones. Matching only the first
# silently excused CCV-L12 from ever being verified.
RULES=$(grep -oP '(?:add|Finding)\("\KCCV-L\d+' tools/lint-rtl.py | sort -u)
missing=""
for r in $RULES; do
  grep -q "$r" "$TMP/bad.log" || missing="$missing $r"
done
if [ -n "$missing" ]; then
  bad "every lint rule has a counter-example" "never fired:$missing"
else
  say "every lint rule fires on the fixture ($(echo "$RULES" | wc -w) rules)" "PASS"
fi

# Every rule must also be documented, or a failure points at a regex rather
# than at the paragraph explaining why the rule exists.
undoc=""
for r in $RULES; do
  grep -q "$r" "$GUIDE" 2>/dev/null || undoc="$undoc $r"
done
if [ -n "$undoc" ]; then
  bad "every lint rule is documented" "not in the style guide:$undoc"
else
  say "every lint rule is documented in the guide" "PASS"
fi

# -- the module namespace, refused by name (DA's response OI-37) -----------
# Each shape the lint must refuse, under the rule that refuses it, by the
# module's or the block's own name: a refusal that went quiet is named here,
# not hidden among the others that still fire.
nmiss=""
for want in "CCV-L28: module widget:" "CCV-L28: module ccv_nosuch:" \
            "CCV-L28: module ccv_nosuch_w:" "CCV-L28: module ccv_reference_pick:" \
            "CCV-L28: module ccv_common:" "CCV-L28: module reference_common:" \
            "CCV-L22: module ccv_reference is a block top" \
            "CCV-L22: module ccv_top is the core top" \
            "CCV-L22: module ccv_reference_w instantiates" \
            "CCV-L22: module reference_gated instantiates" \
            "CCV-L22: module reference_ungated is a sub-block" \
            "CCV-L22: module reference_borrowed is a sub-block" \
            "CCV-L22: module ccv_common_rpt_gated instantiates" \
            "CCV-L28: block fet's module is ccv_fetch" \
            "CCV-L28: block common is a reserved" "CCV-L28: block top is a reserved" \
            "CCV-L28: block ooe_w is not one" "CCV-L28: block Lane is not one" \
            "CCV-L28: module ccv_core_top:" \
            "CCV-L27: module ccv_common_sram_wide is named as a hard macro" \
            "CCV-L27: module reference_own_icg instantiates ccv_common_ctech_icg"; do
  grep -qF "$want" "$TMP/names.log" || nmiss="$nmiss [$want]"
done
nn=$(grep -c "CCV-L2[28]" "$TMP/names.log")
if [ -n "$nmiss" ]; then
  bad "every namespace shape refused by name" "not refused:$nmiss"
elif [ "$nn" != 19 ]; then
  bad "every namespace shape refused by name" "$nn refusals, want exactly the 19 named"
else
  say "module namespace: 19 refusals, each by name" "PASS"
fi

# -- a comparison is not an assignment, and reading one consumes nothing ----
# CCV-L20, L23 and L24 read assignments, and `==`, or `<=` in a condition or
# a macro call, read as one too (OI-40). Refusing a comparison is half of it:
# the other half is that the refusal does not swallow the statement after
# it, which is a rule going quiet with nothing to show. So each finding
# behind a comparison must name the net that is wrong, not the one compared.
amiss=""
for want in "CCV-L23: out_i_cy03h is at stage 03" \
            "CCV-L20: clock 'core_clk' is read as data by 'out_i_cy00h'"; do
  grep -qF "$want" "$TMP/bad.log" || amiss="$amiss [$want]"
done
if [ -n "$amiss" ]; then
  bad "assignments behind a comparison are read" "not found:$amiss"
elif grep -qE "read as data by '(in_data_cy00h|a_cy00h)'|CCV-L23: in_data_cy00h " "$TMP/bad.log"; then
  bad "assignments behind a comparison are read" \
    "a comparison read as an assignment: $(grep -m1 -E "by '(in_data|a)_cy00h'|L23: in_data_cy00h " "$TMP/bad.log")"
else
  say "assignments behind a comparison are read" "PASS"
fi

# -- compliant code must be SILENT -----------------------------------------
# The false-positive regression, and it matters more than usual for the
# X-determinism rules: a rule that fires on correct code gets switched off, and
# a rule that is switched off protects nothing. reference_common_xprop.sv exercises all
# three legal routes on control inputs exactly as suspicious as the fixture's.
gfail=0 gn=0   # the count is the lists', not a number kept by hand
# One fixture per shape the namespace accepts: a block top, its wrapper, a
# sub-block and two common modules, all of the lint fixtures' own block. And
# reference_compare.sv: comparisons in a condition and in a macro call with
# no semicolon, each of which drew a finding before OI-40.
for g in rtl/lint/reference_common_xprop.sv rtl/lint/ccv_reference.sv \
         rtl/lint/ccv_reference_w.sv rtl/lint/reference_gated_enable.sv \
         rtl/lint/reference_common_yosys.sv rtl/lint/reference_compare.sv \
         rtl/lint/reference_feedback.sv rtl/lint/reference_loop.sv rtl/lint/reference_lane.sv \
         rtl/lint/reference_table.sv rtl/lint/reference_table2.sv \
         rtl/lint/reference_table3.sv rtl/lint/reference_top.sv \
         rtl/lint/reference_table4.sv rtl/lint/reference_table4e.sv \
         rtl/lint/reference_cmpdd.sv rtl/lint/reference_midxd.sv \
         rtl/lint/reference_rd.sv rtl/lint/reference_wr.sv \
         rtl/lint/reference_pp.sv rtl/lint/reference_pc.sv rtl/lint/reference_ph.sv \
         rtl/lint/reference_tpp.sv rtl/lint/reference_tpr.sv rtl/lint/reference_tpw.sv \
         rtl/lint/reference_hp.sv rtl/lint/reference_xp.sv rtl/lint/reference_xc.sv \
         rtl/lint/reference_cnp.sv rtl/lint/reference_rhp.sv rtl/lint/reference_dc.sv \
         rtl/lint/reference_mtpp.sv rtl/lint/reference_mtpr.sv rtl/lint/reference_mtpw.sv \
         rtl/lint/reference_ttp.sv rtl/lint/reference_ttr.sv rtl/lint/reference_ttw.sv \
         rtl/lint/reference_pttp.sv rtl/lint/reference_pttr.sv rtl/lint/reference_pttw.sv \
         rtl/lint/reference_kp.sv rtl/lint/reference_fnp.sv rtl/lint/reference_csp.sv \
         rtl/lint/reference_csh.sv rtl/lint/reference_otpp.sv rtl/lint/reference_otpr.sv \
         rtl/lint/reference_gp.sv rtl/lint/reference_gc.sv rtl/lint/reference_gg.sv \
         rtl/lint/reference_bkp.sv rtl/lint/reference_bkh.sv rtl/lint/reference_bkr.sv \
         rtl/lint/reference_bnp.sv rtl/lint/reference_bnr.sv \
         rtl/lint/reference_gtp.sv rtl/lint/reference_gtr.sv \
         rtl/lint/reference_mtop.sv rtl/lint/reference_mrd.sv \
         rtl/lint/reference_ktop.sv rtl/lint/reference_ptop.sv \
         rtl/lint/reference_pm.sv rtl/lint/reference_pw.sv \
         rtl/lint/reference_crhp.sv rtl/lint/reference_cdc.sv \
         rtl/lint/reference_lgtop.sv rtl/lint/reference_lgblk.sv rtl/lint/reference_lgrd.sv \
         rtl/lint/reference_lgsnd.sv rtl/lint/reference_lgcap.sv; do
  gn=$((gn + 1))
  if ! python3 tools/lint-rtl.py "$g" >"$TMP/good.log" 2>&1; then
    bad "compliant code is silent ($g)" "$(grep -m1 'CCV-L' "$TMP/good.log")"
    gfail=1
  fi
done
# reference_lkp.sv's sibling has no timing unit: name it a verified unit for
# this fixture alone (OA-501; the env honours reference_* modules only).
for g in rtl/lint/reference_lkp.sv rtl/lint/reference_lh.sv; do
  gn=$((gn + 1))
  if ! CCV_LINT_FIXTURE_UNITS=reference_xc python3 tools/lint-rtl.py "$g" >"$TMP/good.log" 2>&1; then
    bad "compliant code is silent ($g)" "$(grep -m1 'CCV-L' "$TMP/good.log")"
    gfail=1
  fi
done
[ "$gfail" = "0" ] && say "compliant code is silent ($gn fixtures)" "PASS"

# A block top's port list is two generated headers, <top>_ports.svh then
# <top>_bist_ports.svh (tools/gen-top.py; ccv_syu has both, SI-35 (2)), and
# each header's ports are the top's own boundary ports: untagged by design,
# so a child connected to one is no CCV-L23 finding. Built in $TMP, with its
# headers named by CCV_LINT_PORTS_DIR, so no second ccv_reference stands in
# rtl/. Controls: without the BIST header the BIST port is an untagged net
# again, and a local untagged net between the port and the child still is.
BT="$TMP/bt"; mkdir -p "$BT/ports"
cp rtl/lint/reference_rd.sv "$BT/"
printf '%s\n' '    input  logic core_clk' '  , input  logic ref_rst_r00h' \
  '  , input  logic a_cy01h' '  , output logic ms_cy03h' '  , output logic q_cy04h' \
  >"$BT/ports/ccv_reference_ports.svh"
printf '%s\n' '  , input  logic bist_g1_en' '  , input  logic test_en' \
  >"$BT/ports/ccv_reference_bist_ports.svh"
bt_top() {   # $1: what drives u_rd's l0_cy02h; $2: extra declarations
  cat <<EOF
// A block top whose port list is two generated headers (check-1d, SI-35 (2)).
// Spec: docs/rtl-coding-style.md, CCV-L23 across a connection (OA 481 (2))
\`define CCV_CLK reference_core_clk
\`define CCV_RST ref_rst_r00h
module ccv_reference (
  \`include "ccv_reference_ports.svh"
  \`include "ccv_reference_bist_ports.svh"
);
  logic reference_core_clk;
  $2
  ccv_common_clk u_cg (.clk(core_clk), .rst_n(!ref_rst_r00h), .quiesced(1'b0),
    .stalled(1'b0), .hyst_quiesce(6'd8), .hyst_stall(6'd16), .wake(1'b0),
    .cg_override(1'b1), .te(test_en), .gclk(reference_core_clk), .gated());
  reference_rd u_rd (.reference_core_clk, .ref_rst_r00h, .a_cy01h(a_cy01h),
    .l0_cy02h($1), .ms_cy03h(ms_cy03h));
  always_ff @(posedge reference_core_clk) begin
    if (ref_rst_r00h) q_cy04h <= 1'b0;
    else              q_cy04h <= ms_cy03h;
  end
endmodule
\`undef CCV_CLK
\`undef CCV_RST
EOF
}
bt_top bist_g1_en "" >"$BT/ccv_reference.sv"
CCV_LINT_PORTS_DIR="$BT/ports" python3 tools/lint-rtl.py "$BT/ccv_reference.sv" >"$TMP/bt.log" 2>&1
btok=$? ; btf=$(grep -m1 'CCV-L' "$TMP/bt.log")
mv "$BT/ports/ccv_reference_bist_ports.svh" "$BT/bist.svh"
CCV_LINT_PORTS_DIR="$BT/ports" python3 tools/lint-rtl.py "$BT/ccv_reference.sv" >"$TMP/bt1.log" 2>&1
mv "$BT/bist.svh" "$BT/ports/ccv_reference_bist_ports.svh"
bt_top bist_lo "logic bist_lo; assign bist_lo = bist_g1_en;" >"$BT/ccv_reference.sv"
CCV_LINT_PORTS_DIR="$BT/ports" python3 tools/lint-rtl.py "$BT/ccv_reference.sv" >"$TMP/bt2.log" 2>&1
if [ "$btok" != 0 ]; then
  bad "a block top's BIST header ports are its own (SI-35 (2))" "$btf"
elif ! grep -q "u_rd.l0_cy02h is connected to bist_g1_en, and the net carries no stage" "$TMP/bt1.log"; then
  bad "a block top's BIST header ports are its own (SI-35 (2))" \
      "control: without the BIST header, bist_g1_en was not an untagged net"
elif ! grep -q "u_rd.l0_cy02h is connected to bist_lo, and the net carries no stage" "$TMP/bt2.log"; then
  bad "a block top's BIST header ports are its own (SI-35 (2))" \
      "control: a local untagged net between the BIST port and u_rd was not flagged"
else
  say "a block top's BIST header ports are its own; 2 controls fail (SI-35 (2))" "PASS"
fi

# CCV-L22 reads an always block on core_clk as its own statement, not the
# text after it, and passes a block's reset stage by name (SI-36; AR 598 puts
# the stage on core_clk; Daniel, 2026-12-23: reset flop stages may run on the
# ungated core_clk, a later stage fed by an earlier one included). Built in $TMP. Controls: a data flop beside the
# reset copies fails, and a data block followed by wake_ names fails, which
# passed by position before.
RS="$TMP/rs"; mkdir -p "$RS"
rs_top() {   # $1: the core_clk block's statements; $2: text right after it
  cat <<EOF
// A block top with a reset stage on core_clk (check-1d, SI-36).
// Spec: docs/rtl-coding-style.md, CCV-L22
module ccv_reference (
  input  logic core_clk,
  input  logic rst_n,
  input  logic a_cy00h,
  output logic q_cy01h
);
  (* keep *) logic ref_rst_r01h_n;
  (* keep *) logic co_rst_r01h_n;
  (* keep *) logic co_rst_r02h_n;
  logic d_cy01h;
  always_ff @(posedge core_clk) begin
$1
  end
$2
  logic reference_core_clk;
  ccv_common_clk u_cg (.clk(core_clk), .rst_n(ref_rst_r01h_n), .quiesced(1'b0),
    .stalled(1'b0), .hyst_quiesce(6'd8), .hyst_stall(6'd16), .wake(1'b0),
    .cg_override(1'b1), .te(1'b0), .gclk(reference_core_clk), .gated());
  always_ff @(posedge reference_core_clk) begin
    if (!co_rst_r02h_n) q_cy01h <= 1'b0;
    else                q_cy01h <= a_cy00h;
  end
endmodule
EOF
}
RS_STAGE='    ref_rst_r01h_n <= rst_n;
    co_rst_r01h_n  <= rst_n;
    co_rst_r02h_n  <= co_rst_r01h_n;'
rs_top "$RS_STAGE" "" >"$RS/ccv_reference.sv"
python3 tools/lint-rtl.py "$RS/ccv_reference.sv" >"$TMP/rs.log" 2>&1
rsok=$? ; rsf=$(grep -m1 'CCV-L' "$TMP/rs.log")
rs_top "$RS_STAGE
    d_cy01h <= a_cy00h;" "" >"$RS/ccv_reference.sv"
python3 tools/lint-rtl.py "$RS/ccv_reference.sv" >"$TMP/rs1.log" 2>&1
rs_top "    ref_rst_r01h_n <= rst_n;
    co_rst_r01h_n  <= a_cy00h;" "  logic wake_detect_x_cy01h;" >"$RS/ccv_reference.sv"
python3 tools/lint-rtl.py "$RS/ccv_reference.sv" >"$TMP/rs2.log" 2>&1
RS_L22="CCV-L22: block 'reference' clocks logic on 'core_clk'"
if [ "$rsok" != 0 ]; then
  bad "CCV-L22 passes a block's reset stage on core_clk by name (SI-36)" "$rsf"
elif ! grep -qF "$RS_L22" "$TMP/rs1.log"; then
  bad "CCV-L22 passes a block's reset stage on core_clk by name (SI-36)" \
      "control: a data flop beside the reset copies passed"
elif ! grep -qF "$RS_L22" "$TMP/rs2.log"; then
  bad "CCV-L22 passes a block's reset stage on core_clk by name (SI-36)" \
      "control: a data block passed on the wake_ names after it"
else
  say "CCV-L22 passes a reset stage by name, reads a block as its own statement; 2 controls fail (SI-36)" "PASS"
fi

# CCV-L23's feedback (OI-65): a register reading state of its own stage, and
# a D-side net reading the state it feeds, pass (reference_feedback.sv, above);
# an assign is checked like an always_comb, and a D-side net read anywhere but
# a flop is held to the plain arithmetic.
for want in "mis_cy02h is at stage 02 but combinational" "dnx_cy00h is at stage 00 but combinational"; do
  if grep -q "CCV-L23: $want" "$TMP/bad.log"; then
    say "CCV-L23 refuses ${want%% is at*}" "PASS"
  else
    bad "CCV-L23 refuses ${want%% is at*}" "no finding"
  fi
done

# CCV-L23's declared feedback (OA's ruling on TI-38): reference_loop.sv's
# declared back edge passes (above). bad_feedback.sv's are refused: one with
# no loop behind it, which leaves its stage skip reported; one not an
# architect's; one for a read its reader does not make; and the same loop as
# reference_loop's, undeclared, which the arithmetic refuses. Its declared
# bypass passes too (DA, 2026-10-23; OI-72 (A)), and its if's condition
# counts; bad_feedback.sv's bypass of another pipeline's register, its bypass
# at an offset the tags do not give, and a stage-03 read in an if's condition
# (OI's rev 188) are refused. reference_lane.sv's loop over a net of two
# lanes, every member named, passes, and bad_feedback.sv's reference_lanebad,
# the same with cb_cy06h left out, is refused: lane 0's write comes from it
# (OA 771 (3)).
while IFS='|' read -r what want; do
  if grep -qF "$want" "$TMP/bad.log"; then
    say "CCV-L23 feedback refused: $what" "PASS"
  else
    bad "CCV-L23 feedback refused: $what" "no finding: $want"
  fi
done <<'WANT'
no loop behind it|req_cy02h reads stat_cy03h as declared feedback, but no register
...and its stage skip reported|req_cy02h is at stage 02 but sequential logic over stage(s) 01,03
not an architect's|own_cy02h's declared feedback reads are not an architect's
a read not made|x_cy02h is declared to read stat_cy03h as feedback, but does not read it
the loop undeclared|rqn_cy02h is at stage 02 but sequential logic over stage(s) 01,03
a listed hop that does not exist|q1_cy02h's declared loop q1_cy02h -> q3_cy04h for its read of q3_cy04h does not hold: no hop from q1_cy02h to q3_cy04h
a longer loop not listed|p1_cy02h reads p3_cy04h as declared feedback, but no register
an alignment the tags do not give|m1_cy02h (stage 02) reads m2_cy03h (stage 03), 1 stage(s) ahead, but is declared 2 ahead
...and its stage skip reported|m1_cy02h is at stage 02 but sequential logic over stage(s) 01,03
no alignment declared|n1_cy02h's declared feedback reads give no alignment
a bypass whose source is off the reader's path|offp_cy02h's declared bypass of o2_cy03h does not hold: o2_cy03h is not loaded, 1 register(s) back, from a register at offp_cy02h's stage 02 in its pipeline
...and its stage skip reported|offp_cy02h is at stage 02 but combinational logic over stage(s) 02,03
a table bypass whose same-stage source is another pipeline's|offt_cy02h's declared bypass of otab_cy04h does not hold: otab_cy04h is not loaded, 2 register(s) back
a bypass at an offset the tags do not give|wofs_cy02h (stage 02) reads w2_cy03h (stage 03), 1 stage(s) ahead, but its bypass is declared 2 ahead
a stage-03 read in an if's condition|cnd_cy02h is at stage 02 but combinational logic over stage(s) 02,03
a loop member left out on a net of two lanes (OA 771 (3))|ok_nx_cy02h's declared loop ok_cy03h -> okd_cy04h -> cnt_cy05h for its read of ca_cy06h does not hold: a write to ca_cy06h comes from cb_cy06h, not cnt_cy05h
...and its stage skip reported|ok_nx_cy02h is at stage 02 but combinational logic over stage(s) 02,06
WANT

# A declared copy (EI-43): reference_loop.sv's reqc_cy02h, req_cy02h's kept
# port copy written beside it, takes the loop's verified read and passes
# (above). bad_copy.sv's are refused, one condition each, and a refused
# copy's stage skip stays reported.
while IFS='|' read -r what want; do
  if grep -qF "$want" "$TMP/bad.log"; then
    say "CCV-L23 copy refused: $what" "PASS"
  else
    bad "CCV-L23 copy refused: $what" "no finding: $want"
  fi
done <<'WANT'
another next value|cd_cy02h's declared copy of o_cy02h is refused: a write is not its original's
...and its stage skip reported|cd_cy02h is at stage 02 but sequential logic over stage(s) 01,03
under an if its original is not|ce_cy02h's declared copy of o_cy02h is refused: a write is not beside its original's
reads of its own listed|cf_cy02h's declared copy of o_cy02h is refused: a copy takes its original's reads
not an architect's|cu_cy02h's declared copy is not an architect's
another stage|cs_cy03h's declared copy of o_cy02h is refused: it is not at its original's stage
an original whose loop does not hold|cn_cy02h's declared copy of nl_cy02h is refused: the original's declared reads do not all hold
an original with no declared reads|cx_cy02h's declared copy of g_cy03h is refused: 'g_cy03h' has no declared feedback reads
a write count not the original's|ck_cy02h's declared copy of o_cy02h is refused: it is written 2 time(s), its original 1
WANT

# CCV-L23's declared table (DA rev 131, OA 452's seven conditions):
# reference_table.sv, ooe_ratmap's shape, passes (above). bad_table.sv's
# are refused, one condition each: a declared scalar, an index not at the
# reader's stage, a table whose tag is not its writer's, a reader that does
# not read it, a declaration not an architect's, and a module with no
# assertion; and the shape undeclared, whose read the arithmetic refuses.
while IFS='|' read -r what want; do
  if grep -qF "$want" "$TMP/bad.log"; then
    say "CCV-L23 table refused: $what" "PASS"
  else
    bad "CCV-L23 table refused: $what" "no finding: $want"
  fi
done <<'WANT'
a declared scalar|table spark_cy04h is refused: spark_cy04h is not an array
an index not at the reader's stage|table mpark_cy04h's read by mrd_cy01h is refused: its index 'mri_in_cy00h' is at stage 00, not the reader's own (01)
a tag not its writer's|table bpark_cy05h is refused: bpark_cy05h is tagged stage 05, but its writes' data, index and enable reach stage 03
a reader that does not read|table npark_cy04h lists reader nrd_out_cy02h, which does not read it
not an architect's|table opark_cy04h is refused: not an architect's (by 'OI'
no assertion|table apark_cy04h is refused: reference_tnoassert holds no assertion naming its write enable
...and each refused read's stage skip reported|ord_cy01h is at stage 01 but combinational logic over stage(s) 01,04 gives 04
undeclared, the arithmetic refuses it|urd_cy01h is at stage 01 but combinational logic over stage(s) 01,04 gives 04
WANT

# Two writers (OA-479 (b); Daniel, 2026-11-24): reference_table2.sv,
# dcu_bctl's fold-table shape (a lookup's read-modify-write loop and a fill
# at stage 04 at one port), passes (above). bad_table2.sv's are refused: a
# fill enable asserted against no read, a third writer not declared, and a
# fill enable asserted against no loop enable (DI-42's write conflict); and
# each refused port's stage skip stays reported. reference_table3.sv, the
# fold table as DI wrote it (DI-51: row registers in a generate loop, each
# written and read under a compare of a tagged index with its row number,
# the lookup's enable a net through the generate block), passes;
# bad_table3.sv's row compare a stage early, and a declaration leaving
# out the rows' own read-modify-write (DI-53), are refused.
while IFS='|' read -r what want; do
  if grep -qF "$want" "$TMP/bad.log"; then
    say "CCV-L23 two-writer table refused: $what" "PASS"
  else
    bad "CCV-L23 two-writer table refused: $what" "no finding: $want"
  fi
done <<'WANT'
an unasserted second enable|table ntab_cy03h is refused: writer fill's enable (nfe_cy04h) is named in no assertion with the read
an undeclared second writer|table utab_cy03h is refused: an undeclared writer reaches its write port: ugd_cy05h, uge_cy05h, ugi_cy05h, at stage 05
no write-conflict assertion|table ctab_cy03h is refused: writer fill's enable (cfe_cy04h) is named in no assertion with the loop writer's (cle_cy02h)
a row compare not at the reader's stage|table mtab_cy03h's read by mrd_cy02h is refused: its index 'mli_cy01h' is at stage 01, not the reader's own (02)
a row's own read not listed|table otab_cy03h is refused: its loop writer lookup reads no listed reader
...and the refused port's stage skip reported|upe_cy02h is at stage 02 but combinational logic over stage(s) 02,04,05 gives 05
WANT

# A one-hot row select (OA 717 (c)): reference_table4.sv reads its table
# through "if (rh_cy01h[r])" and reference_table4e.sv through
# "rh_cy01h[r] == 1'b1", each declaring under "onehot" the assertion that
# rh_cy01h is $onehot0 and that assertion's two-bit control; both pass
# (above). bad_table4.sv's are refused: no "onehot" declaration, an
# assertion that is no $onehot0, a control named nowhere, and a select that
# is no single bit (its index stays the row number).
while IFS='|' read -r what want; do
  if grep -qF "$want" "$TMP/bad.log"; then
    say "CCV-L23 one-hot select refused: $what" "PASS"
  else
    bad "CCV-L23 one-hot select refused: $what" "no finding: $want"
  fi
done <<'WANT'
no onehot declaration|reference_ohn.feedback.json: table park_cy04h's read by rd_cy01h is refused: its row is selected by rh_cy01h[i], a one-hot select, and the declaration names no "onehot"
an assertion that is no $onehot0|reference_oha.feedback.json: table park_cy04h's read by rd_cy01h is refused: its one-hot select's assertion 'rh_onehot' does not call $onehot0(rh_cy01h)
a control named nowhere|reference_ohc.feedback.json: table park_cy04h's read by rd_cy01h is refused: its one-hot select's control 'oh-nosuch' is named nowhere in rtl/lint
a select that is no single bit|reference_ohx.feedback.json: table park_cy04h's read by rd_cy01h is refused: its index 'r' is not a tagged register
WANT

# Compound assignments: "x |= y" reads x and y. bad_compound.sv ORs a
# stage-04 register into a stage-01 net through "|=", and is refused; the
# read in reference_table4e.sv (above) is a compound one, and passes. And
# reference_cmpdd.sv builds a D-side net with "|=" (MI-225): the target of
# a compound assignment is no read of it, so the net stays D-side and its
# next-stage input is allowed; it is in the compliant list above.
if grep -qF "acc_cy01h is at stage 01 but combinational logic over stage(s) 01,04 gives 04" "$TMP/bad.log"; then
  say "CCV-L23 reads a compound assignment's inputs" "PASS"
else
  bad "CCV-L23 reads a compound assignment's inputs" "no finding for bad_compound.sv's acc_cy01h"
fi

# A target with two indices, "x[i][j] = y" (EI-43 (1)): bad_midx.sv writes
# a stage-01 net so over a stage-04 register, and is refused. And
# reference_midxd.sv builds a D-side net so (DI-303): such a target is no
# read of it, so the net stays D-side; it is in the compliant list above.
if grep -qF "m_cy01h is at stage 01 but combinational logic over stage(s) 01,04 gives 04" "$TMP/bad.log"; then
  say "CCV-L23 reads a write with two indices" "PASS"
else
  bad "CCV-L23 reads a write with two indices" "no finding for bad_midx.sv's m_cy01h"
fi

# reference_cnp.sv: a "from" cone over two listed parent registers (OA-495
# (a)), and reference_rhp.sv: a hop through a child's register named
# "u_d.a_cy02h>r_cy03h>y_cy03h" (OA-495 (c)), pass; bad_conn4.sv's cone
# leaving a register out and hop naming a register its input does not reach
# are refused.
# reference_hp.sv: a register loop whose hop crosses a register-free helper,
# traced as the parent's logic (OI-213), passes; reference_xp.sv names a
# crossing of a child's combinational path, "u_x.a_cy02h>y_cy02h" (OA-494),
# and passes; bad_conn3.sv's named crossing of a registered path is refused.
# reference_kp.sv: a cone naming a crossing of a sibling whose input traces
# back to a listed register (OA-498) passes; bad_conn6.sv's crossing tracing
# to an unlisted register is refused. reference_lkp.sv: a cone from a
# verified sibling's output through a register-free helper's named crossing
# (OA-501), passes; bad_conn7.sv's cone omitting that output is refused.
# reference_ttp's writer also has an
# output the parent leaves unconnected, which reaches nothing (OI-219).
# bad_conn5.sv's reference_vttp: a writer whose table does not verify (no
# assertion) keeps its back edges (OA-497).
# reference_ttp/ttr/ttw: a sibling table's writer fed from later registers,
# its inputs reaching its output only through the table register, excused
# by the verified table (OI-217); bad_conn5.sv's writer input reaching the
# output around the register is reported. reference_pttp/pttr/pttw: the
# writer's inputs reach the table register through write-pipeline registers
# whose whole fanout ends there, excused (OA-500); bad_conn5.sv's
# reference_xttp gives one pipeline register an output the parent reads,
# and its input's back edge is reported.
# reference_mtpp/mtpr/mtpw: a sibling's table register reaching its output
# through a select, read by u_r (OA-496), passes; bad_tport2.sv's register
# reaching the output through a second register is refused.
# reference_tpp/tpr/tpw: a table read through an input port (OA-492 (3)),
# rob_w and redir's shape, passes; bad_tport.sv's wrong ahead, port fed
# through logic and missing assertion are refused.
# reference_gtp/gtr: a register-free child's port table, its assertion a
# `CCV_ASSERT_T in the parent naming the table, its connection's back edge
# excused by the verified table (OI-230 (f) and (g), OA 514); bad_tport4.sv's
# label in neither (a _T under another label), a registered reader's label
# only in its parent, and a parent assertion naming no table net are refused.
# reference_otpp/otpr: the port table's writer the parent's own register
# (OI-226 (c)), passes; bad_tport3.sv's writer a parent wire, and its
# declaration signed by OI, are refused.
# reference_fnp.sv: a cone formed by a function call, declared after the
# registers' always_ff, its argument and its body's register read the cone
# (OI-226 (a)), passes; bad_conn8.sv's cones leaving out the call's
# register argument, and the register its body reads, are refused.
# reference_csp.sv: a helper sum of a register with nets at the helper
# output's stage, feeding only that register (OI-226 (b), ooe_rename's
# u_fg), exempt; bad_conn8.sv's sum with a net past that stage is reported.
# reference_gp.sv: a child's input reaching its output only through the
# child's own register-free child, traced as the child's logic (OI-227
# (e)), declared and verified; bad_conn9.sv's same shape with a register in
# the grandchild is refused.
# reference_bkp.sv: a register read back a cycle on, its reader's input
# reaching no output that feeds the register (OA 513, u_ren1's option B),
# declared "readback" from the register's cone, passes, and so does
# reference_bnp.sv's read-back of a parent register (u_ren1nr's pn_*,
# OA 514); bad_conn10.sv's
# same shape with a closing path through the reader is refused.
# reference_pp.sv: a loop closed by two parent registers, declared hop by
# hop (OI-207, OA-489), and a register-free helper in a same-stage self-loop,
# exempt (OA-488 (1)); bad_conn2.sv's untraced hop and helper feeding a
# second register are refused.
# CCV-L23 across a connection (OA 481-483; TI-554..556): reference_top.sv,
# the MIU L0 refill's shape, with its cross-module loop declared, passes
# (above). bad_conn.sv's are refused: the loop undeclared, an untagged child
# port, a wrong "ahead", a loop that does not close, and a declaration with
# no assertion; and the ratchet excuses a listed back edge, refuses a stale
# entry, and refuses one not in its baseline.
# reference_mtop.sv: one input concatenating three writers' nets, its
# "from" listing them most significant first (OA-630, OI-344), passes;
# reference_crhp.sv: a registered hop through reference_cdc, whose output
# comes from a concatenation, "{y, z} = ...", and is the last port before an
# `ifdef block, passes (OI-439 (2), (3)); bad_conn14.sv's hop to an output
# no assignment drives is refused by name, not by a crash (OI-439 (2)).
# bad_conn11.sv's declarations dropping a writer, swapping two, and with one
# writer a stage off the entry's lag are refused.
# reference_ktop.sv: one per-kind key, "reference_rd[*].l0_cy02h", covering
# two instances with {i} in its fields (MA 631, MA 632; DI-271), passes;
# bad_conn12.sv's are refused: a covered instance that is no loop, a key for
# no instance, a per-instance key a per-kind key also covers, and {i} with
# an instance name ending in no number.
# reference_ptop.sv: three writers, each through its own middle instance,
# the loop written once with {i} as each writer's number (DI-274, MA 633),
# passes; bad_conn13.sv's are refused: one writer's own loop not closing, a
# loop short of each writer, and {i} with writers ending in no number.
# reference_lgtop.sv: a loop that leaves on one channel's field and comes
# back on another's, through another block's top, its leg declared as
# "outside" (MA 707 on MI-262), passes; bad_conn15.sv's are refused: the
# other block not carrying the out field to the back field, a port of
# another type there, the out field not driven by the loop's instance, the
# back field reaching no input of the next, a whole-port assignment not one
# element per field, a malformed leg, a loop not listing the other block,
# and {i} in a loop not written per writer.
while IFS='|' read -r what want; do
  if grep -qF "$want" "$TMP/bad.log"; then
    say "CCV-L23 connection refused: $what" "PASS"
  else
    bad "CCV-L23 connection refused: $what" "no finding: $want"
  fi
done <<'WANT'
an undeclared back edge|reference_utop's u_rd (reference_urd): output ms_cy03h (its stage 03, the parent's 03) depends on input l0_cy02h (its stage 02, fed at 06), so the parent tags it 4 stage(s) earlier
an untagged port on a connection|reference_ntop's u_rd.l0 is connected to nl0_cy06h, and the child's port carries no stage tag
a wrong ahead|cross-module loop u_rd.l0_cy02h is refused: ahead is 3, but the net lies 4 stage(s) past the input's tag
a loop that does not close|cross-module loop u_rd.l0_cy02h is refused: the loop does not close: no output of u_rd reaches an input of u_wr
no stale-read assertion|cross-module loop u_rd.l0_cy02h is refused: no assertion 'conn_l0_fresh' in the parent or reference_ard
a port table's wrong ahead|table rd_cy04h (an input port) is refused: ahead is 2, but rd_cy04h lies 1 stage(s) past its reader's (03)
a port table fed through logic|table rd_cy04h (an input port) is refused: in reference_gtpp, rd_cy04h is not fed directly by u_w's register rd_cy04h
a table writer whose table does not verify|reference_vttp's u_w (reference_vttw): output rd_cy02h (its stage 02, the parent's 02) depends on input en_cy01h
a cone naming an unverified sibling's output|cross-module loop u_c.v_cy01h is refused: cone output u_x.y_cy02h: reference_xc's tags are not verified
a helper crossing whose sibling source is unlisted|cross-module loop u_c.v_cy01h is refused: u_x.y_cy02h reaches u_c.v_cy01h through the cone but no listed crossing names it
a cone crossing traced to an unlisted register|cross-module loop u_c.v_cy01h is refused: cone crossing u_x.a_cy02h>y_cy02h: its input a_cy02h traces to oq_cy04h, not only to listed registers
a write-pipeline register with one more fanout|reference_xttp's u_w (reference_xttw): output rd_cy02h (its stage 02, the parent's 02) depends on input d_cy00h (its stage 00, fed at 04)
a table writer's input around its register|reference_lttp's u_w (reference_lttw): output rd_cy02h (its stage 02, the parent's 02) depends on input d_cy01h (its stage 01, fed at 04) combinationally
a sibling table through a second register|table rd_cy04h (an input port) is refused: u_w.tab_cy03h is not a register reaching an output of reference_qtpw through combinational logic only
a port table with no assertion|table rd_cy04h (an input port) is refused: no assertion 'hd_read_not_written' in reference_stpr
a cone missing a register|cross-module loop u_c.v_cy01h is refused: register(s) kk_cy04h reach u_c.v_cy01h through the cone but are not listed
a registered hop its input does not reach|cross-module loop u_c.v_cy01h is refused: hop u_d.a_cy02h>s_cy03h>y_cy03h: reference_sdc's input a_cy02h does not reach s_cy03h's next value or enable
a registered crossing|cross-module loop u_c.v_cy01h is refused: crossing u_q.a_cy02h>y_cy03h: reference_qqreg has no combinational path from a_cy02h to y_cy03h
a register loop's untraced hop|cross-module loop u_c.v_cy01h is refused: the loop's hop rm_cy03h -> rm_cy04h is not traced
a helper whose output feeds another register|reference_hpp's u_h (reference_hph): output y (its stage none, the parent's 02) depends on input a (its stage none, fed at 03) combinationally
a control no bench names|cross-module loop u_rd.l0_cy02h is refused: its control 'conn-l0-nosuch' is named nowhere
a port table's writer a parent wire|table rd_cy04h (an input port) is refused: wrd_cy04h is not a register of reference_wtpp
a parent-register port table unsigned|reference_utpr.feedback.json: table rd_cy04h (an input port) is refused: not an architect's (by 'OI'
a call's register argument left out|reference_fanp.feedback.json: cross-module loop u_c.v_cy01h is refused: register(s) fk_cy04h reach u_c.v_cy01h through the cone but are not listed
a register a call's body reads left out|reference_fbnp.feedback.json: cross-module loop u_c.v_cy01h is refused: register(s) gk_cy04h reach u_c.v_cy01h through the cone but are not listed
a helper sum with a net past its output's stage|reference_lcsp's u_h (reference_csh): output y (its stage none, the parent's 03) depends on input a (its stage none, fed at 04) combinationally
a reach through a grandchild with a register|reference_rgp.feedback.json: cross-module loop u_c.a_cy01h is refused: u_c's input a_cy01h does not reach its output y_cy02h
a read-back with a closing path|reference_ckp.feedback.json: cross-module loop u_r.c_cy01h is refused: a closing path exists: u_r.c_cy01h reaches its output l
a register-free reader's label in neither|table rd_cy04h (an input port) is refused: no assertion 'hd_read_not_written' in reference_nqp, the parent of the register-free reference_nqr
a registered reader's label only in its parent|reference_rqr.feedback.json: table rd_cy04h (an input port) is refused: no assertion 'hd_read_not_written' in reference_rqr
a parent assertion naming no table net|reference_xqr.feedback.json: table rd_cy04h (an input port) is refused: assertion 'hd_read_not_written' in reference_xqp does not name the table
...and its connection's back edge kept|reference_xqp's u_r (reference_xqr): output o_cy03h (its stage none, the parent's 03) depends on input rd_cy04h (its stage none, fed at 04) combinationally
several writers, one dropped|reference_mdtop.feedback.json: cross-module loop u_rd.l0_cy02h is refused: the writers' nets are not u_rd.l0_cy02h's concatenation bit for bit
several writers, two swapped|reference_mstop.feedback.json: cross-module loop u_rd.l0_cy02h is refused: the writers are listed out of order
a per-kind key, one covered instance no loop|reference_kmtop.feedback.json: cross-module loop reference_rd[*].l0_cy02h (as u_rd1.l0_cy02h) is refused: u_rd1.l0_cy02h is not fed by u_wr1.l0_cy06h's net
a per-kind key for no instance|reference_kntop.feedback.json: cross-module loop reference_zz[*].l0_cy02h is refused: no instance of reference_zz in this module
a per-kind key and a per-instance key both|reference_kdtop.feedback.json: cross-module loop reference_rd[*].l0_cy02h is refused: u_rd1.l0_cy02h is declared both per instance and per kind
a per-kind {i} with no instance number|reference_kitop.feedback.json: cross-module loop reference_rd[*].l0_cy02h is refused: a field reads {i}, but instance u_rda's name ends in no number
a per-writer loop that does not close for one writer|reference_pbtop.feedback.json: cross-module loop u_rd.l0_cy02h is refused: the loop does not close: no output of u_m1 reaches an input of u_w1
a per-writer loop short of each writer|reference_petop.feedback.json: cross-module loop u_rd.l0_cy02h is refused: "loop" must list its instances from the reader (u_rd) to each writer: for u_w2 it reads u_rd -> u_m2
a per-writer {i} with no writer number|reference_pntop.feedback.json: cross-module loop u_rd.l0_cy02h is refused: "loop" reads {i}, but writer u_wc's name ends in no number
several writers, one a stage off the lag|reference_mltop.feedback.json: cross-module loop u_rd.l0_cy02h is refused: ahead is 4, but writer u_w0.l0_cy05h's net w0_l0_cy05h lies 3 stage(s) past the input's tag
a hop's output no assignment drives|reference_urhp.feedback.json: cross-module loop u_c.v_cy01h is refused: hop u_d.a_cy02h>r_cy03h>y_cy03h: reference_udc's output y_cy03h has no assignment the lint reads
an outside leg the other block does not close|reference_lztop.feedback.json: cross-module loop u_rd.q_cy02h is refused: outside leg: in reference_lgblkz, lb_payload.id depends on none of lq_payload.id
an outside leg on a port of another type|reference_lttop.feedback.json: cross-module loop u_rd.q_cy02h is refused: outside leg: lq_payload is of type reference_lgq_t in reference_lttop but reference_lgb_t in reference_lgblkt
an outside leg whose out field the loop does not drive|reference_lotop.feedback.json: cross-module loop u_rd.q_cy02h is refused: outside leg: no output of u_snd reaches lq_payload.id
an outside leg whose back field reaches no input of the loop|reference_lbtop.feedback.json: cross-module loop u_rd.q_cy02h is refused: outside leg: lb_payload.id reaches no input of u_cap
an outside leg's port assigned whole, not per field|reference_lwtop.feedback.json: cross-module loop u_rd.q_cy02h is refused: outside leg: no output of u_snd reaches lq_payload.id (lq_payload is assigned whole from 3 element(s), not one per field (2))
a malformed outside leg|reference_lmtop.feedback.json: cross-module loop u_rd.q_cy02h is refused: "outside" is {"through": <block top>, "out": "<port>.<field>" or a list of them, "back": "<port>.<field>"}
an outside leg the loop does not list|reference_lstop.feedback.json: cross-module loop u_rd.q_cy02h is refused: outside leg: "loop" lists reference_lgblk once, between the instance whose output leaves on "out" and the one "back" reaches
an outside leg's {i} outside a per-writer loop|reference_litop.feedback.json: cross-module loop u_rd.q_cy02h is refused: outside leg: lq_payload{i}.id reads {i}, but the loop is not written per writer
WANT
python3 tools/lint-rtl.py --conn-ratchet=rtl/lint/bad_conn_ratchet.json \
  --conn-baseline=rtl/lint/bad_conn_baseline.json rtl/lint/bad_conn.sv >"$TMP/cratchet.log" 2>&1
if ! grep -q "reference_utop's u_rd (reference_urd)" "$TMP/cratchet.log" &&
   grep -q "reference_utop.u_wr ms_cy03h now meets the rule" "$TMP/cratchet.log" &&
   grep -q "reference_utop.u_rd a_cy01h was not on the list" "$TMP/cratchet.log"; then
  say "CCV-L23's connection ratchet excuses, and only shrinks" "PASS (listed excused; stale and unlisted refused)"
else
  bad "CCV-L23's connection ratchet" "$(grep 'CCV-L23' "$TMP/cratchet.log" | head -3)"
fi

# CCV-L30, declare before use (Daniel, 2026-12-07): a late declaration is
# refused and an early one is silent; the fixture ratchet excuses its listed
# use and refuses a stale entry and one not in its baseline; and an empty
# ratchet refuses a read that still passes --allow-use-before-declare, while
# a read without it is silent.
python3 tools/lint-rtl.py --declare-ratchet=rtl/lint/bad_declare_ratchet.json \
  --declare-baseline=rtl/lint/bad_declare_baseline.json rtl/lint/bad_declare.sv >"$TMP/dratchet.log" 2>&1
python3 tools/lint-rtl.py --declare-ratchet=rtl/lint/bad_declare_empty.json \
  --declare-read=rtl/lint/bad_declare_read.txt rtl/lint/ccv_reference.sv >"$TMP/dflag.log" 2>&1
python3 tools/lint-rtl.py --declare-ratchet=rtl/lint/bad_declare_empty.json \
  --declare-read=rtl/lint/bad_declare_empty.json rtl/lint/ccv_reference.sv >"$TMP/dnoflag.log" 2>&1
if grep -q "CCV-L30: module reference_late: late_cy01h is used before its declaration" "$TMP/bad.log" &&
   ! grep -q "CCV-L30: module reference_early" "$TMP/bad.log" &&
   ! grep -q "CCV-L30: module reference_late" "$TMP/dratchet.log" &&
   grep -q "reference_early early_cy01h is now declared before use, or is gone" "$TMP/dratchet.log" &&
   grep -q "reference_early ghost_cy01h was not on the list" "$TMP/dratchet.log" &&
   grep -q "bad_declare_empty.json is empty: remove --allow-use-before-declare" "$TMP/dflag.log" &&
   ! grep -q "CCV-L30" "$TMP/dnoflag.log"; then
  say "CCV-L30: declare before use, its ratchet only shrinks, the flag goes when empty" "PASS"
else
  bad "CCV-L30: declare before use and its ratchet" "$(grep -h 'CCV-L30' "$TMP/bad.log" "$TMP/dratchet.log" "$TMP/dflag.log" "$TMP/dnoflag.log" | head -4)"
fi

# CCV-L31, no Verilog-95 type and no declaration value (Daniel, 2026-12-12):
# each refused form in bad_v95.sv is refused and reference_plain is silent;
# the fixture ratchet excuses its listed one and refuses a stale entry and one
# not in its baseline; a testbench keeps a variable's initial value (fv_div's
# boot); the generated trees are read too (a `wire` written into a copy of
# the top); and tools/split-decl-init.py, its selftest passing, rewrites the
# fixture into a form the rule passes.
python3 tools/lint-rtl.py --v95-ratchet=rtl/lint/bad_v95_ratchet.json \
  --v95-baseline=rtl/lint/bad_v95_baseline.json rtl/lint/bad_v95.sv >"$TMP/vratchet.log" 2>&1
python3 tools/lint-rtl.py --v95-ratchet=rtl/lint/bad_v95_baseline.json \
  --v95-baseline=rtl/lint/bad_v95_baseline.json test/pca/fv_div.sv >"$TMP/vtb.log" 2>&1
mkdir -p "$TMP/v95gen" "$TMP/v95fix/rtl/lint"
sed 's/^\(\s*\)logic /\1wire /' rtl/top/ccv_top.sv >"$TMP/v95gen/ccv_top.sv"
python3 tools/lint-rtl.py --v95-gen="$TMP/v95gen" rtl/lint/ccv_reference.sv >"$TMP/vgen.log" 2>&1
cp rtl/lint/bad_v95.sv rtl/lint/split_v95.sv
python3 tools/split-decl-init.py --selftest >"$TMP/vsplit.log" 2>&1; vself=$?
python3 tools/split-decl-init.py rtl/lint/split_v95.sv >>"$TMP/vsplit.log" 2>&1
python3 tools/lint-rtl.py rtl/lint/split_v95.sv >"$TMP/vsplitlint.log" 2>&1
rm -f rtl/lint/split_v95.sv
v95_ok=1
for want in "y_cy01h is declared \`wire\`, a Verilog-95 type" \
            "w_cy00h is declared \`wire\` with a value" \
            "p_cy00h is declared \`wire\`, a Verilog-95 type" \
            "r_cy01h is declared \`reg\`, a Verilog-95 type" \
            "i_cy00h is declared with a value" \
            "old_cy01h is declared \`wire\` with a value"; do
  grep -q "CCV-L31: module reference_v95: $want" "$TMP/bad.log" || { v95_ok=0; echo "missing: $want"; }
done >"$TMP/vmiss.log"
if [ "$v95_ok" = 1 ] &&
   ! grep -q "CCV-L31: module reference_plain" "$TMP/bad.log" &&
   ! grep -q "CCV-L31: module reference_v95: old_cy01h" "$TMP/vratchet.log" &&
   grep -q "reference_plain gone_cy00h is now a plain declaration, or is gone" "$TMP/vratchet.log" &&
   grep -q "reference_plain ghost_cy00h was not on the list" "$TMP/vratchet.log" &&
   ! grep -q "CCV-L31.*boot" "$TMP/vtb.log" &&
   grep -q "ccv_top.sv:[0-9]*: CCV-L31: \`wire\` is a Verilog-95 type" "$TMP/vgen.log" &&
   [ "$vself" = 0 ] && ! grep -q "CCV-L31" "$TMP/vsplitlint.log"; then
  say "CCV-L31: no Verilog-95 type, no declaration value; its ratchet only shrinks; the rewrite passes it" "PASS"
else
  bad "CCV-L31: no Verilog-95 type, no declaration value" "$(cat "$TMP/vmiss.log"; grep -h 'CCV-L31\|FAIL' "$TMP/vratchet.log" "$TMP/vtb.log" "$TMP/vgen.log" "$TMP/vsplit.log" "$TMP/vsplitlint.log" | head -4)"
fi

# An orphan declaration (MI-44): a <module>.feedback.json beside no .sv
# defining that module is never read, so it is refused; and so is one
# beside the RTL, outside its waivers directory (the user, 2026-12-25).
mkdir -p "$TMP/orphan/waivers" "$TMP/orphan2"
cp rtl/lint/waivers/reference_hp.feedback.json "$TMP/orphan/waivers/ghost_miu.feedback.json"
python3 tools/lint-rtl.py --orphan-root="$TMP/orphan" rtl/lint/reference_hp.sv >"$TMP/orphan.log" 2>&1
cp rtl/lint/reference_hp.sv rtl/lint/waivers/reference_hp.feedback.json "$TMP/orphan2/"
python3 tools/lint-rtl.py --orphan-root="$TMP/orphan2" rtl/lint/reference_hp.sv >"$TMP/orphan2.log" 2>&1
if grep -q "ghost_miu.feedback.json is declared for module ghost_miu, which no .sv beside its waivers directory defines" "$TMP/orphan.log" &&
   grep -q "reference_hp.feedback.json lives in .*/orphan2/waivers/ now" "$TMP/orphan2.log"; then
  say "CCV-L23: an orphan feedback declaration, and one beside its RTL, are refused" "PASS"
else
  bad "CCV-L23: an orphan feedback declaration, and one beside its RTL" "no finding: $(head -2 "$TMP/orphan.log" "$TMP/orphan2.log" | tr '\n' ' ')"
fi

# MA signs a declaration under rtl/miu/ or rtl/dcu/ only (MA-32): the
# reference table, signed by MA, passes read as a DCU module and is refused
# read as an OOE one.
mkdir -p "$TMP/ma/waivers"
cp rtl/lint/reference_table.sv "$TMP/ma/"
sed 's/"by": "OA"/"by": "MA"/' rtl/lint/waivers/reference_table.feedback.json >"$TMP/ma/waivers/reference_table.feedback.json"
python3 tools/lint-rtl.py --signer-path=rtl/dcu "$TMP/ma/reference_table.sv" >"$TMP/ma-dcu.log" 2>&1; ma_dcu=$?
python3 tools/lint-rtl.py --signer-path=rtl/ooe "$TMP/ma/reference_table.sv" >"$TMP/ma-ooe.log" 2>&1
if [ "$ma_dcu" = 0 ] && grep -q "table park_cy04h is refused: not an architect's (by 'MA'" "$TMP/ma-ooe.log"; then
  say "CCV-L23: MA signs only for MIU and DCU" "PASS (a DCU table passes; an OOE one is refused)"
else
  bad "CCV-L23: MA signs only for MIU and DCU" "dcu exit $ma_dcu: $(grep -m1 'CCV-L' "$TMP/ma-dcu.log"); ooe: $(grep -m1 'CCV-L23' "$TMP/ma-ooe.log")"
fi

# The block's architect signs, and no one else (DA-135): an AR-signed table
# passes read as an AR block's module (rtl/common) and is refused read as an
# OOE one; an RA-signed one passes read as RCU. A loop across two blocks needs
# both: reference_kp's loop, with its sibling reference_xc placed in the MIU
# (CCV_LINT_FIXTURE_BLOCKS), is refused signed by OA alone and by OA, MA and
# AR, and passes signed by OA and MA.
sed 's/"by": "OA"/"by": "AR"/' rtl/lint/waivers/reference_table.feedback.json >"$TMP/ma/waivers/reference_table.feedback.json"
python3 tools/lint-rtl.py --signer-path=rtl/common "$TMP/ma/reference_table.sv" >"$TMP/ar-common.log" 2>&1; ar_common=$?
python3 tools/lint-rtl.py --signer-path=rtl/ooe "$TMP/ma/reference_table.sv" >"$TMP/ar-ooe.log" 2>&1
sed 's/"by": "OA"/"by": "RA"/' rtl/lint/waivers/reference_table.feedback.json >"$TMP/ma/waivers/reference_table.feedback.json"
python3 tools/lint-rtl.py --signer-path=rtl/rcu "$TMP/ma/reference_table.sv" >"$TMP/ra-rcu.log" 2>&1; ra_rcu=$?
if [ "$ar_common" = 0 ] && [ "$ra_rcu" = 0 ] &&
   grep -q "table park_cy04h is refused: not an architect's (by 'AR'; it needs OA)" "$TMP/ar-ooe.log"; then
  say "CCV-L23: only the block's architect signs" "PASS (AR in its block, RA in RCU; AR in OOE refused)"
else
  bad "CCV-L23: only the block's architect signs" "ar/common exit $ar_common, ra/rcu exit $ra_rcu: $(grep -m1 'CCV-L23' "$TMP/ar-ooe.log")"
fi
# The blocks given their own architects since (AR 580): each one's architect
# signs there, and AR, the default it would otherwise fall back to, is refused.
ba_bad=""
for pair in syu:SA lane:RA sfu:RA rau:WA pca:WA fet:FA dec:FA; do
  d=${pair%%:*}; who=${pair#*:}
  sed "s/\"by\": \"OA\"/\"by\": \"$who\"/" rtl/lint/waivers/reference_table.feedback.json >"$TMP/ma/waivers/reference_table.feedback.json"
  python3 tools/lint-rtl.py --signer-path=rtl/$d "$TMP/ma/reference_table.sv" >"$TMP/own-$d.log" 2>&1 || ba_bad="$ba_bad $d:$who-refused"
  sed 's/"by": "OA"/"by": "AR"/' rtl/lint/waivers/reference_table.feedback.json >"$TMP/ma/waivers/reference_table.feedback.json"
  python3 tools/lint-rtl.py --signer-path=rtl/$d "$TMP/ma/reference_table.sv" >"$TMP/ar-$d.log" 2>&1
  grep -q "table park_cy04h is refused: not an architect's (by 'AR'; it needs $who)" "$TMP/ar-$d.log" || ba_bad="$ba_bad $d:AR-passed"
done
if [ -z "$ba_bad" ]; then
  say "CCV-L23: SA, RA, WA and FA sign their blocks (AR 580)" "PASS (7 directories: owner passes, AR refused)"
else
  bad "CCV-L23: SA, RA, WA and FA sign their blocks (AR 580)" "$ba_bad"
fi
for v in one both extra; do
  mkdir -p "$TMP/xb-$v/waivers"
  cp rtl/lint/reference_kp.sv rtl/lint/reference_pc.sv rtl/lint/reference_xc.sv "$TMP/xb-$v/"
  case $v in
    one) by='"OA"' ;; both) by='["OA", "MA"]' ;; extra) by='["OA", "MA", "AR"]' ;;
  esac
  python3 - "$TMP/xb-$v/waivers/reference_kp.feedback.json" "$by" <<'PY'
import json, sys
d = json.load(open("rtl/lint/waivers/reference_kp.feedback.json"))
d["reads"]["u_c.v_cy01h"]["by"] = json.loads(sys.argv[2])
json.dump(d, open(sys.argv[1], "w"), indent=2)
PY
  CCV_LINT_FIXTURE_BLOCKS=reference_xc=rtl/miu python3 tools/lint-rtl.py --signer-path=rtl/ooe \
    "$TMP/xb-$v/reference_kp.sv" >"$TMP/xb-$v.log" 2>&1
done
if ! grep -q "CCV-L23" "$TMP/xb-both.log" &&
   grep -q "is refused: not its block architect's (by 'OA'; it needs MA and OA)" "$TMP/xb-one.log" &&
   grep -q "is refused: not its block architect's (by \['OA', 'MA', 'AR'\]; it needs MA and OA)" "$TMP/xb-extra.log"; then
  say "CCV-L23: a loop across blocks needs both architects" "PASS (OA+MA passes; OA alone and OA+MA+AR refused)"
else
  bad "CCV-L23: a loop across blocks needs both architects" "both: $(grep -m1 'CCV-L23' "$TMP/xb-both.log"); one: $(grep -m1 'CCV-L23' "$TMP/xb-one.log"); extra: $(grep -m1 'CCV-L23' "$TMP/xb-extra.log")"
fi
# The block an outside leg goes through signs too (MA 707): reference_lgtop's
# loop, with reference_lgblk placed in the DCU, is refused signed by OA alone
# and passes signed by OA and MA.
for v in one both; do
  mkdir -p "$TMP/lg-$v/waivers"
  cp rtl/lint/reference_lgtop.sv rtl/lint/reference_lgblk.sv rtl/lint/reference_lgrd.sv \
     rtl/lint/reference_lgsnd.sv rtl/lint/reference_lgcap.sv "$TMP/lg-$v/"
  case $v in one) by='"OA"' ;; both) by='["OA", "MA"]' ;; esac
  python3 - "$TMP/lg-$v/waivers/reference_lgtop.feedback.json" "$by" <<'PY'
import json, sys
d = json.load(open("rtl/lint/waivers/reference_lgtop.feedback.json"))
d["reads"]["u_rd.q_cy02h"]["by"] = json.loads(sys.argv[2])
json.dump(d, open(sys.argv[1], "w"), indent=2)
PY
  CCV_LINT_FIXTURE_BLOCKS=reference_lgblk=rtl/dcu python3 tools/lint-rtl.py --signer-path=rtl/ooe \
    "$TMP/lg-$v/reference_lgtop.sv" >"$TMP/lg-$v.log" 2>&1
done
if ! grep -q "CCV-L23" "$TMP/lg-both.log" &&
   grep -q "is refused: not its block architect's (by 'OA'; it needs MA and OA)" "$TMP/lg-one.log"; then
  say "CCV-L23: an outside leg needs the other block's architect" "PASS (OA+MA passes; OA alone refused)"
else
  bad "CCV-L23: an outside leg needs the other block's architect" "both: $(grep -m1 'CCV-L23' "$TMP/lg-both.log"); one: $(grep -m1 'CCV-L23' "$TMP/lg-one.log")"
fi

# CCV-L29 (DA, 2026-10-23): an untagged net at module level and one in a
# generate block are refused, and ccv_reference.sv's struct field, function
# local and procedural local, which are not nets, pass (above). Its ratchet
# excuses what it lists, and refuses an entry that now meets the rule and one
# that was not in the baseline when the rule was made.
for want in untag_nx untag_par; do
  if grep -q "CCV-L29: net $want of module" "$TMP/bad.log"; then
    say "CCV-L29 refuses $want, untagged" "PASS"
  else
    bad "CCV-L29 refuses $want, untagged" "no finding"
  fi
done
python3 tools/lint-rtl.py --stage-ratchet=rtl/lint/bad_stage_ratchet.json \
  --stage-baseline=rtl/lint/bad_stage_baseline.json rtl/lint/bad_naming.sv >"$TMP/ratchet.log" 2>&1
if ! grep -q "CCV-L29: net untag_nx" "$TMP/ratchet.log" &&
   grep -q "CCV-L29: net untag_par" "$TMP/ratchet.log" &&
   grep -q "CCV-L29: ccv_reference out_d_cy01h now meets the rule" "$TMP/ratchet.log" &&
   grep -q "CCV-L29: ccv_reference never_listed was not on the list" "$TMP/ratchet.log"; then
  say "CCV-L29's ratchet excuses, and only shrinks" "PASS (listed excused; tagged and unlisted refused)"
else
  bad "CCV-L29's ratchet" "$(grep 'CCV-L29' "$TMP/ratchet.log" | head -3)"
fi

# CCV-L26 makes a claim about a TOOL, so the claim is checked against the
# tool: every form the rule permits must actually be readable by Yosys. A
# permitted form Yosys rejects would be the worst outcome available -- both
# simulators green, lint silent, formal dead -- so this is the direction that
# gets measured on every run. If a Yosys upgrade widens what it accepts, the
# rule is merely conservative; if one narrows it, this fails.
if command -v yosys >/dev/null 2>&1; then
  # Through the read every flow makes (tools/ccv_slang.py, read_slang).
  if yosys -q -p "$(python3 tools/ccv_slang.py --top reference_common_yosys \
                    rtl/lint/reference_common_yosys.sv); prep -top reference_common_yosys" \
       >"$TMP/l26.log" 2>&1; then
    say "yosys reads every form CCV-L26 permits" "PASS"
  else
    bad "yosys reads every form CCV-L26 permits" \
        "$(grep -m1 -i error "$TMP/l26.log")"
  fi
else
  say "yosys reads every form CCV-L26 permits" "SKIP -- yosys not installed"
fi

# -- the real tree is clean ------------------------------------------------
if python3 tools/lint-rtl.py -q >"$TMP/clean.log" 2>&1; then
  say "lint clean across rtl/, test/, spike/" "PASS"
else
  bad "lint clean across the tree" "$(head -3 "$TMP/clean.log" | tr '\n' ' ')"
fi

# -- shared parameters: one source, two languages, same values -------------
if python3 tools/gen-params.py --check >"$TMP/gen.log" 2>&1; then
  say "generated parameter files current" "PASS"
else
  bad "generated parameter files current" "$(head -1 "$TMP/gen.log")"
fi

# §9's actual concern is not that the files exist but that they cannot DRIFT.
# So compare the values, in both languages, against the source of truth --
# which is the check that would have caught the failure §9 describes, "a
# correlation run silently comparing two differently-sized machines".
if python3 - >/dev/null <<'PY'
import json, re, sys, os
root = os.getcwd()
src = json.load(open(os.path.join(root, "params/ccv_params.json")))
sv = open(os.path.join(root, "rtl/generated/ccv_params_pkg.sv")).read()
h = open(os.path.join(root, "sim/generated/ccv_params.h")).read()

# Mirrors tools/gen-params.py: provisional parameters lose the CCV_P_ prefix
# and land in ccv::prov, because the namespace is what keeps "unfinished"
# visible at the use site.
PROV = {"provisional", "tunable"}


def camel(n):
    parts = [p for p in n.split("_") if p != "CCV"]
    return "".join(p.capitalize() for p in parts)

bad = []
for p in src["params"]:
    name, val = p["name"], p["value"]
    # Each tier strips its own prefix on the C++ side, because the namespace
    # already carries it: ccv::prov::kWImm, ccv::prelim::kWOpcode. Mirroring
    # the generator here rather than restating the rule is the point -- this
    # check exists to catch the two drifting apart.
    prelim = p["status"] == "preliminary"
    prov = p["status"] in PROV and not prelim
    # Both packages live in one generated file; the value must appear once.
    m = re.search(r"localparam\s+int\s+%s\s*=\s*(\d+)\s*;" % re.escape(name), sv)
    if not m:
        bad.append("%s missing from SystemVerilog" % name)
    elif int(m.group(1)) != val:
        bad.append("%s: SV %s vs source %d" % (name, m.group(1), val))
    if prelim:
        cn = "k" + camel(name.replace("CCV_L_", ""))
    elif prov:
        cn = "k" + camel(name.replace("CCV_P_", ""))
    else:
        cn = "k" + camel(name)
    m = re.search(r"constexpr\s+uint32_t\s+%s\s*=\s*(\d+)\s*;" % re.escape(cn), h)
    if not m:
        bad.append("%s missing from C++ (as %s)" % (name, cn))
    elif int(m.group(1)) != val:
        bad.append("%s: C++ %s vs source %d" % (name, m.group(1), val))
if bad:
    sys.exit("; ".join(bad))
print("PARAMS MATCH")
PY
then
  say "C++ and RTL parameter values agree with source" "PASS"
else
  bad "C++ and RTL parameter values agree" "see above"
fi

exit $fail
