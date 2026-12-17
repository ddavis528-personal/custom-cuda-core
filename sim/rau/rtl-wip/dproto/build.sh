#!/bin/bash
# rau_ctx.sv from base.sv: mkp.py's steps, mkd.py's D view, then CCV-L31's
# form (tools/split-decl-init.py: bare declarations, values as assigns) and
# CCV-L30's (hoist.py: each declaration before its first use). Run from
# anywhere; writes ../rau_ctx.sv (rtl/rau/ once it meets the gate).
set -euo pipefail
cd "$(dirname "$0")"
t=$(mktemp -d)
python3 mkp.py base.sv "$t/p.sv" >/dev/null
python3 mkd.py "$t/p.sv" "$t/d.sv" >/dev/null
python3 ../../../../tools/split-decl-init.py "$t/d.sv" >/dev/null
python3 shannon.py "$t/d.sv" pkon_ca02h pick_ca02h wage_ca02h
python3 shannon.py "$t/d.sv" wpnd_ca02h pick_w1_ca02h wage_ca02h
python3 shannon.py "$t/d.sv" pkon_ca02h hpkd_ca02h wage_ca02h
python3 shannon.py "$t/d.sv" wpnd_ca02h hpkd_w1_ca02h wage_ca02h
python3 shannon.py "$t/d.sv" tad_ca02h dcsp_ca02h tkp_ca02h act1_ca02h tkp_ca02h eskn_ca02h tkp_ca02h
SHANNON_TAG=d python3 shannon.py "$t/d.sv" dead_ca01h dcsp_ca02h tkp_ca02h   # step 121: dead meets the decline counts at their flop
SHANNON_TAG=v python3 shannon.py "$t/d.sv" fbvok_ca02h mcw_ca02h fbon2_ca02h
python3 hoist.py "$t/d.sv" ../rau_ctx.sv
# CCV-L19: mkd.py's decision-view copies, x_D_caNNh, named x_dv_caNNh in the RTL
sed -i 's/_D_ca02h/_dv_ca02h/g' ../rau_ctx.sv
# CCV-L23: nets over stage-01 inputs only carry stage 01
for n in cci_en s1on twh0 mwh0 tgwk tk_en tf_en fw_en; do sed -i "s/\\b${n}_ca02h\\b/${n}_ca01h/g" ../rau_ctx.sv; done
python3 split.py ../rau_ctx.sv ../../../../test/rau/rau_ctx_fv.svh ../../../../test/rau/rau_ctx_in_chk.sv
rm -rf "$t"
