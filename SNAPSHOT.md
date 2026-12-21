# Snapshot snapshot-2026-12-21-c9a0d26

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-b38c7f66-le34d0` at `c9a0d266ad38f7b92a40d67fb352860f470f39e5`, and this branch is rebuilt from source by
`tools/make-release.sh`; nothing here flows back.

**Start with [`docs/walkthrough.md`](docs/walkthrough.md):** one kernel
through the whole machine, every listing generated from this tree.

What is here beyond the source tree at that commit:

- **Generated files, at their real paths:** `rtl/generated/` (interface
  typedefs in `ccv_interfaces.svh`, parameter packages, the checker
  bank, event ids) and `sim/generated/`. On the development branch
  these are build products and gitignored.
- **`release/`:** the gate log (`verify.log`), the C++ skeleton's
  wiring dump, and for each S1 kernel its run summary, event trace
  (`.ccvtrace`) and two Perfetto views -- open the `.json` files at
  https://ui.perfetto.dev; a view over 1 MB ships as `.json.gz`, which
  the UI opens as it is -- and the ccv-sim oracle record it ran
  against, generated from the pinned compiler snapshot, and the
  same kernel's run with every block hosted by the SV top
  (`.sv-hosted.log`).

| | |
|---|---|
| Source | `ccr-b38c7f66-le34d0` @ `c9a0d266ad38f7b92a40d67fb352860f470f39e5` |
| Built | 2026-12-21 (UTC) |
| Gate | `tools/verify.sh`: PASS |
| Compiler snapshot | custom-cuda-complier `release` @ `b79c766945e148480ea9161329443cfb2f22e108` (source `57f6e67d5aadfcdf4aca5a57b5f8fc2a91d9deb8`) |
| Verilator | Verilator 5.052 2026-09-05 rev v5.052 |
| Icarus | Icarus Verilog version 12.0 (stable) () |
| Yosys | Yosys 0.71 (git sha1 b4c586fd3, Release, GNU /usr/bin/c++ 13.3.0) |

## Kernels

| Kernel | Result |
|---|---|
| `addrhigh` | `name=addrhigh finished=1 cycles=1258 from_fetch=186 retired=5 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/70 violations=0` |
| `addrlimit` | `name=addrlimit finished=1 cycles=1269 from_fetch=197 retired=5 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/70 violations=0` |
| `addrneg` | `name=addrneg finished=1 cycles=1256 from_fetch=184 retired=1 issue_groups=2 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=30/70 violations=0` |
| `atom` | `name=atom finished=1 cycles=10039 from_fetch=8967 retired=29 issue_groups=29 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `atomf` | `name=atomf finished=1 cycles=5850 from_fetch=4778 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `atomhold` | `name=atomhold finished=1 cycles=3354 from_fetch=2282 retired=22 issue_groups=22 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `atomkill` | `name=atomkill finished=1 cycles=12553 from_fetch=11481 retired=1652 issue_groups=1652 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=52/70 violations=0` |
| `bankgrp` | `name=bankgrp finished=1 cycles=1309 from_fetch=237 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `banklose8` | `name=banklose8 finished=1 cycles=1399 from_fetch=327 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `barinitf` | `name=barinitf finished=1 cycles=1260 from_fetch=188 retired=5 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=37/70 violations=0` |
| `borrow` | `name=borrow finished=1 cycles=1276 from_fetch=204 retired=7 issue_groups=7 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/70 violations=0` |
| `brs` | `name=brs finished=1 cycles=1272 from_fetch=200 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `byp` | `name=byp finished=1 cycles=1303 from_fetch=231 retired=14 issue_groups=14 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `callret` | `name=callret finished=1 cycles=1455 from_fetch=383 retired=40 issue_groups=40 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=37/70 violations=0` |
| `cas` | `name=cas finished=1 cycles=8217 from_fetch=7145 retired=56 issue_groups=56 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `chains` | `name=chains finished=1 cycles=1269 from_fetch=197 retired=29 issue_groups=29 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/70 violations=0` |
| `coll` | `name=coll finished=1 cycles=1251 from_fetch=179 retired=24 issue_groups=24 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/70 violations=0` |
| `contend` | `name=contend finished=1 cycles=7499 from_fetch=6427 retired=7104 issue_groups=7104 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `div` | `name=div finished=1 cycles=2151 from_fetch=1079 retired=144 issue_groups=144 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `divchw` | `name=divchw finished=1 cycles=1290 from_fetch=218 retired=5 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=28/70 violations=0` |
| `divtail` | `name=divtail finished=1 cycles=1815 from_fetch=743 retired=96 issue_groups=96 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `divtail2` | `name=divtail2 finished=1 cycles=2691 from_fetch=1619 retired=366 issue_groups=366 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `fence` | `name=fence finished=1 cycles=1260 from_fetch=188 retired=7 issue_groups=7 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `gather` | `name=gather finished=1 cycles=1462 from_fetch=390 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `hit` | `name=hit finished=1 cycles=1414 from_fetch=342 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `lanectx` | `name=lanectx finished=1 cycles=1246 from_fetch=174 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/70 violations=0` |
| `lanectx2` | `name=lanectx2 finished=1 cycles=1373 from_fetch=301 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/70 violations=0` |
| `late` | `name=late finished=1 cycles=1364 from_fetch=292 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `ldpar` | `name=ldpar finished=1 cycles=1349 from_fetch=277 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `lnorm1` | `name=lnorm1 finished=1 cycles=3902 from_fetch=2830 retired=526 issue_groups=526 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=44/70 violations=0` |
| `localsp` | `name=localsp finished=1 cycles=1525 from_fetch=453 retired=40 issue_groups=40 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `loop` | `name=loop finished=1 cycles=4015 from_fetch=2943 retired=407 issue_groups=407 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `merge` | `name=merge finished=1 cycles=1244 from_fetch=172 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/70 violations=0` |
| `missrun` | `name=missrun finished=1 cycles=1306 from_fetch=234 retired=28 issue_groups=28 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `mload` | `name=mload finished=1 cycles=1296 from_fetch=224 retired=11 issue_groups=11 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `mlp` | `name=mlp finished=1 cycles=1311 from_fetch=239 retired=21 issue_groups=21 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `mwmiss` | `name=mwmiss finished=1 cycles=1691 from_fetch=619 retired=88 issue_groups=88 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `narrowadd` | `name=narrowadd finished=1 cycles=1424 from_fetch=352 retired=21 issue_groups=21 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `pgcross` | `name=pgcross finished=1 cycles=1357 from_fetch=285 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `pguard` | `name=pguard finished=1 cycles=1263 from_fetch=191 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/70 violations=0` |
| `plog` | `name=plog finished=1 cycles=1244 from_fetch=172 retired=11 issue_groups=11 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/70 violations=0` |
| `pmovdiv` | `name=pmovdiv finished=1 cycles=1277 from_fetch=205 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=28/70 violations=0` |
| `predkill` | `name=predkill finished=1 cycles=2423 from_fetch=1351 retired=23 issue_groups=24 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `predlane` | `name=predlane finished=1 cycles=2105 from_fetch=1033 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `predmerge` | `name=predmerge finished=1 cycles=2118 from_fetch=1046 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `predspill` | `name=predspill finished=1 cycles=2150 from_fetch=1078 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `predswap` | `name=predswap finished=1 cycles=2383 from_fetch=1311 retired=46 issue_groups=46 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `privwin` | `name=privwin finished=1 cycles=1374 from_fetch=302 retired=52 issue_groups=52 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `provswap` | `name=provswap finished=1 cycles=3264 from_fetch=2192 retired=978 issue_groups=978 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=53/70 violations=0` |
| `retmiss` | `name=retmiss finished=1 cycles=1387 from_fetch=315 retired=19 issue_groups=19 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `roconst` | `name=roconst finished=1 cycles=1251 from_fetch=179 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/70 violations=0` |
| `rogated` | `name=rogated finished=1 cycles=1271 from_fetch=199 retired=7 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/70 violations=0` |
| `rokill` | `name=rokill finished=1 cycles=1665 from_fetch=593 retired=41 issue_groups=4536 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/70 violations=0` |
| `rokilllane` | `name=rokilllane finished=1 cycles=2774 from_fetch=1702 retired=924 issue_groups=10674 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/70 violations=0` |
| `rolaunch` | `name=rolaunch finished=1 cycles=1249 from_fetch=177 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `rolimit` | `name=rolimit finished=1 cycles=1251 from_fetch=179 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/70 violations=0` |
| `roload` | `name=roload finished=1 cycles=1289 from_fetch=217 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `rope` | `name=rope finished=1 cycles=2034 from_fetch=962 retired=354 issue_groups=354 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `ropediv` | `name=ropediv finished=1 cycles=2214 from_fetch=1142 retired=203 issue_groups=203 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `sel` | `name=sel finished=1 cycles=1253 from_fetch=181 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/70 violations=0` |
| `sized` | `name=sized finished=1 cycles=2121 from_fetch=1049 retired=25 issue_groups=25 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `slotform` | `name=slotform finished=1 cycles=1605 from_fetch=533 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `spinwait` | `name=spinwait finished=1 cycles=3230 from_fetch=2158 retired=211 issue_groups=211 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `spmbank` | `name=spmbank finished=1 cycles=1359 from_fetch=287 retired=13 issue_groups=13 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/70 violations=0` |
| `spmlast` | `name=spmlast finished=1 cycles=1383 from_fetch=311 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/70 violations=0` |
| `spmrmw` | `name=spmrmw finished=1 cycles=1334 from_fetch=262 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `srd` | `name=srd finished=1 cycles=1246 from_fetch=174 retired=6 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/70 violations=0` |
| `stall` | `name=stall finished=1 cycles=1745 from_fetch=673 retired=116 issue_groups=116 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `stream` | `name=stream finished=1 cycles=4398 from_fetch=3326 retired=1776 issue_groups=1776 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=53/70 violations=0` |
| `swap` | `name=swap finished=1 cycles=2001 from_fetch=929 retired=174 issue_groups=174 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=52/70 violations=0` |
| `transp4` | `name=transp4 finished=1 cycles=2406 from_fetch=1334 retired=976 issue_groups=976 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=44/70 violations=0` |
| `unal` | `name=unal finished=1 cycles=1341 from_fetch=269 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `vadd` | `name=vadd finished=1 cycles=1361 from_fetch=289 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `vadd4` | `name=vadd4 finished=1 cycles=1751 from_fetch=679 retired=68 issue_groups=68 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `vadd6` | `name=vadd6 finished=1 cycles=2007 from_fetch=935 retired=102 issue_groups=102 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `vaddslow` | `name=vaddslow finished=1 cycles=1736 from_fetch=664 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `wait` | `name=wait finished=1 cycles=1305 from_fetch=233 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=37/70 violations=0` |
| `waypred` | `name=waypred finished=1 cycles=1416 from_fetch=344 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `winbank` | `name=winbank finished=1 cycles=1310 from_fetch=238 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |

## Manifest of release/

```
f29c6e434f5c1566c82c949eca7596356bff3a6964eff2d4f3168304bc964b9c  release/kernels/addrhigh.by_instr.json.gz
a4292b26cfa09833e51bdcea6e00d0a2600cd0d07b1afe96e54be6e4700e4a62  release/kernels/addrhigh.by_unit.json.gz
e4e44449747c0bca2ecaf6312c43a40d69e87071e727f680caf8005c4596540a  release/kernels/addrhigh.ccvtrace
2b2b07755d7d26c112cf22d5fa04d69625681e676474e3237ecada0c080f11f4  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
dd6e97f3cafd1f2be204b7a6e609c3afde3c91f8836b5e7088c52e317215528f  release/kernels/addrhigh.sv-hosted.log
d00c789f04d0125f471d22f653725d057d3368653291c4eb5cee43b9465b3099  release/kernels/addrlimit.by_instr.json
cc874a5407a6d126674b173fded2184249e13f7216706c284e4cd44c6e6eb00e  release/kernels/addrlimit.by_unit.json
a55c5bb8864d10ecad85eaf4bd6e0bf960a4c7197df13a97f357d3cd841ea524  release/kernels/addrlimit.ccvtrace
164e9d98c2640a81f50cd33378812542a170aa37c0042b2312619fdfd36a506a  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
362cd01c47f90c6cd48e5d2b4470b269ad019524820f75bb44c724b1673ad375  release/kernels/addrlimit.sv-hosted.log
d1324a8a0f212292d6234d4a6b8951995d3242b98d5b920d7039b629d37bac0a  release/kernels/addrneg.by_instr.json
8fe05b2dd05cbd69d7440995f3712579855d01cbd7ec944c82feeea568841811  release/kernels/addrneg.by_unit.json
97eaf90b50462c445c2db086ff57d2f6e715b0d129a86b3d308b400f8fb924a9  release/kernels/addrneg.ccvtrace
c4a898adc301bab9f485cf387734886a20ebc115d6e5959511f6a007c9495c0e  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
daf38074b418de659e8cc800671495b76663e9a2529ac8e6fd6692d0d5e9a1b5  release/kernels/addrneg.sv-hosted.log
d1d07d71881d74bab31d583085f5363ba84b0ecdfe69b296b47a22df01656a45  release/kernels/atom.by_instr.json.gz
0d86ceace525085af968b633f39e94d7222c3599d89b55ef0bd8dae0ea7fa54d  release/kernels/atom.by_unit.json.gz
484f058f730eff9b4b3f0c1baf6d3a9aa8db3690955dad2bb2380de724bcd63f  release/kernels/atom.ccvtrace.gz
e3d6dfcb7543f04896fa173591eb377840b42120115dddbef815ae5243aff7c8  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
f3e60ace55d49fb5f0423f4164db23f66b606516dbb9dd62f35af239669eee54  release/kernels/atom.sv-hosted.log
875696d44781ecdfc3c5816c6a186bd201a94812c24583619f08576bbcb0093f  release/kernels/atomf.by_instr.json.gz
9cab5d46e69212fb9ffab528815a3577d435be671a05629dabebf7f5cbee1708  release/kernels/atomf.by_unit.json.gz
c7397f2d0838ee1fe7f82c867c1a11c65bfe1d3055d616806565a6271375fbc4  release/kernels/atomf.ccvtrace.gz
c7249801fbe56e3a25854764967962cab5a765f13ed069a75a9e0bf0d8becd61  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
2acf793be13f2cf06eeeb42caa1eec90345bb9a6bbac2c6c45904936ed385246  release/kernels/atomf.sv-hosted.log
851773512bbc4187086b47442c706e49653da2b0ce5694a243e6e44096a3e131  release/kernels/atomhold.by_instr.json.gz
629ef5da566a291600f819d9e241e2bf9e5f41dea1a0a6e24532f425edc90ae6  release/kernels/atomhold.by_unit.json.gz
015c167a0d1662dc9b955e11958ef92d68177b3369a9bb9eccae25324ff0d129  release/kernels/atomhold.ccvtrace.gz
155ce811dbdb2fc369891b7aa3503f3d4ee54fab8d9559ef5542dda96d3fb7ea  release/kernels/atomhold.log
e6e55bb546b3d5c962af209523efaef5bba08f2ec62d4796630670677de643f2  release/kernels/atomhold.oracle.jsonl
88a6d1d69a0899c1f198faf98788e5b8722f12acd98bfe34a4ce94747ba93aa6  release/kernels/atomhold.sv-hosted.log
de77afa0f4f82392b678328fc38930667a1f33789fe017508706c44ba78e37c8  release/kernels/atomkill.by_instr.json.gz
1757b450fa0b6c83af9bdc11e9157170d4ccafec1d42e511b4188dcc8b0d6146  release/kernels/atomkill.by_unit.json.gz
789eaf0782c254215d10fe78c129873d5c29bdc4ebb0b96b5e36e8e19726570e  release/kernels/atomkill.ccvtrace.gz
79e0039f2cefd6303f5163efa061cf0965d3b5a41bac2ee2b4a5bc423ba0f6df  release/kernels/atomkill.log
4e23d78a339c9cc325647c40cc6f76c349bab146e49a87a199de433129dcc2f5  release/kernels/atomkill.oracle.jsonl
462001d7aff63e44d3a26fcaadabd04aabd0301c58c3e5e7dcdb0aded39717c1  release/kernels/atomkill.sv-hosted.log
059bc61b569a060125c04afcc6ba3fcc8acdefb847ebfa5f4d520b9a90a72309  release/kernels/bankgrp.by_instr.json.gz
16f217c3ca6a3ed14386ff55df5a16b73f608e9fcd19329d1bb30adc6f67f93f  release/kernels/bankgrp.by_unit.json.gz
f75d68984b49f6d11934c29392e0354e5163d171d5a345f46120f20899a1ddcf  release/kernels/bankgrp.ccvtrace
0cb98c799f878337a172df6209747a578cef085a91b46640a2b3766f0e880226  release/kernels/bankgrp.log
8fb64f3fe0cc9d90baecbddc190be1e5b12cca6b3468157e98f2939eae74bb2b  release/kernels/bankgrp.oracle.jsonl
93150c97e004a42ed69c72efcfc26b40e918ee091c28f64f36b99f12dcf15746  release/kernels/bankgrp.sv-hosted.log
66050d22a8fc31daa31cc230b9430abfd406dc9fc40d992fbd0b134368673061  release/kernels/banklose8.by_instr.json.gz
c11d7f46ca42a44a216e6798bbcfb915e241bdfdc6ecca2882488df458a20d68  release/kernels/banklose8.by_unit.json.gz
111d86a9c3cdcd5a042b953814b7e58d9b6df05e2951cfa1e5a5d8a734e6364b  release/kernels/banklose8.ccvtrace
09450b4c64d9e0afdfc40605c8bd41c1bb0b3b0eae1b488761a3e2c32093ce98  release/kernels/banklose8.log
48097abc80fc9b5d8559ef3c4465c0bc58a7a5382e23734704942b2f10fa50c2  release/kernels/banklose8.oracle.jsonl
64be56c19ac220451122fb2234181bc381ee149f811a21dbe0908ddbb7826ea3  release/kernels/banklose8.sv-hosted.log
c68aa80c6bfd23a0ebc91279ec34a99c33f07051c504228187ee872e7d6a66d3  release/kernels/barinitf.by_instr.json.gz
0887018f126fd241daced1b2b07b4d7fc2f5a298e8ce6406452817ed67bca797  release/kernels/barinitf.by_unit.json.gz
79cd53529b5b661f56c08e0073a8882703378e1fe0f32b843772df8c8cde75d1  release/kernels/barinitf.ccvtrace
b7fb02b175fae153d569e1b4ce0d9b30d97e56444a72fdffcfff0d35b85521f7  release/kernels/barinitf.log
5f5cdba696e0fe945ec31f47822000caa5506effcc2f1ed51730590feff67443  release/kernels/barinitf.oracle.jsonl
325bff7fe3fcb4a7b3fd248254e0c87130d3f6ac478d8a2d451273aeab5c32df  release/kernels/barinitf.sv-hosted.log
6d6d8d6573f2c8dc65d3083cebd2eb716dc0885af0d11d967db3db0070023f4f  release/kernels/borrow.by_instr.json.gz
3d8d774e546a7e58e04aee462b2a50a37a6fd013e7f842bff81aaa1e38fcc6cc  release/kernels/borrow.by_unit.json.gz
2d0551815c566acd86be21f8bae5393ead38f86f1e52bb96091346381d693271  release/kernels/borrow.ccvtrace
76de3fb8d2b170dec3f839f2335059ff92e509964b3a62af712f07f4cc4d67ad  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
3401ae612066d62b128cb877677b5e77c7175e12507a0fb60ba7177f7a4300a8  release/kernels/borrow.sv-hosted.log
6663b6424e6e54f4f640bdcdfbfc27c8a7065ef20437f45467810fae17c758aa  release/kernels/brs.by_instr.json.gz
8a18376512d3aa953b9db68a5eee94aafc77963bbe2f1f1904496b81f42258e1  release/kernels/brs.by_unit.json.gz
4e415852b988890ebd02f08f1917e6f5b5f5d3d1493c2f18831a4763f5c2afc1  release/kernels/brs.ccvtrace
8318a5feaf6696a45485546ae6e186d79d8e194b3203bb7022d07322827558d1  release/kernels/brs.log
9d425d5a76ecfeb8b172df677e2611e8a1a02c02a8e658488f7c5ea0d29a7ada  release/kernels/brs.oracle.jsonl
7788e2eeb489f85376cbeba570b9fd0c616c14ea8e14bc1509fb22ce6ba9f39c  release/kernels/brs.sv-hosted.log
2945d672d342f3f2cab5f8fa15cc7bc46ad12c095474a78729a1bff60ff461b1  release/kernels/byp.by_instr.json.gz
eae324f4c2b34e334dcdfb6808a6b123059dbeba4c24b7d670f3ee60d17908d8  release/kernels/byp.by_unit.json.gz
ba9844736bbd281e33ba6a55f05e99322afecb08b2eb2ca213660a285d8f4f45  release/kernels/byp.ccvtrace
01f899c9ff8c0a38501344e63ab123dd4f7ba1e49aafdca21e94236c46253b00  release/kernels/byp.log
ab6cba767a11b6651c6e47041d142da3a4ad85d20f3e9377fc4cf03684cb4ddc  release/kernels/byp.oracle.jsonl
e1bfe453f0ae3cbdf79b1e3221cbb9ad9162562ae9377ac2204bdee8ff501ec3  release/kernels/byp.sv-hosted.log
51fa946a55beed7c09e37148f6a5a5b51e48b5840911ce753297f57d29323839  release/kernels/callret.by_instr.json.gz
9f21ea4aa5a966f38b001aa0e3a34d818ec5a7ef66852c907377a948a72adf10  release/kernels/callret.by_unit.json.gz
a66c4077588009b967ccd4b4206166aeece37a49c8022319c3273840a5b1f1af  release/kernels/callret.ccvtrace
a0793334d72e4ea4a769359ba296a2539bb114fcacd3a9251a8eb5cdf3070a11  release/kernels/callret.log
4b46bcf44a1a0817c2f8c719f8655950fbdc2230ac468f9e4798d213e0d12324  release/kernels/callret.oracle.jsonl
195b8372e9697b34cd4021681c3e396ac75544a1608dc0c3c14b49c0e70a840d  release/kernels/callret.sv-hosted.log
c5b15fd314925288cb4e0b79dc094a00fb4ba4ec4a027b3a8a5251487643f8bf  release/kernels/cas.by_instr.json.gz
3a6ff2c3655faaaa6662f16040b16ce55b5f5a6c47987f2597ef75ad746838b2  release/kernels/cas.by_unit.json.gz
fb108348572156f720eb85b8005b29b2600f07f7582a95d6f11acc34b89d2e51  release/kernels/cas.ccvtrace.gz
0fe3da3f4c296c6c4f2bc32b060d3fe3f58b51d628950f0d0066c69da0c18041  release/kernels/cas.log
4ef826ab82fdbcb257af58875b44cb922407d28220104c5c1dc60f3e0d6014a0  release/kernels/cas.oracle.jsonl
9ec55161a2bb512ce15fef26f810913f8150327f7d74e42a4ac55a26032e844a  release/kernels/cas.sv-hosted.log
f4d40a7284421be0a83ac6ceba5e2d5ca51a0989a655a72ebf312831973c7ac0  release/kernels/chains.by_instr.json.gz
1406da38802459fcab510fa824e7c1022c7209723f717a11d8032faecb72f78f  release/kernels/chains.by_unit.json.gz
fe8dfd00e35e26cd70989d83e6a0ec4b8851b8c48c9589e8c9665e129ef4a8ac  release/kernels/chains.ccvtrace
043be90f77f36c56bec07886ef4214262e0efc35a9111dcbfb969f4a336e45f1  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
35fe5c584a040866c01e26291cad0efff8e4653f467f1a0980771e54bfc7f502  release/kernels/chains.sv-hosted.log
85d14537aae67ce3ff8de3e09190c9963e4e52ad66317e672e151fc0f1d8e7ba  release/kernels/coll.by_instr.json.gz
d1a280a6395f10a0c683f9fb36e1cb716c0ecc7b3b622cc61776d65addaeb6d8  release/kernels/coll.by_unit.json.gz
62717d77d124a062352f3e2b0dd56fb763592c3851401937c63ac587a937fede  release/kernels/coll.ccvtrace
df27ea47ebe2d9bfa9efb6b5a96bde5c99f78a702373d2a12cf84cd126b3f505  release/kernels/coll.log
23e344f0dc1b5b2b9e85c1f1e3b34c626a621b1c9d5218ce7ab8f60b61b3dbca  release/kernels/coll.oracle.jsonl
9ba84b74d10ad35c37a44318677f5f018e495db85e359f9dbc9749d82d7b5f16  release/kernels/coll.sv-hosted.log
50f8814172e6143738629b962b97fb72f684f272d3c28defa55ced4eb8dc5a8b  release/kernels/contend.by_instr.json.gz
d11db2adcb10b9ddff82ca752e65d22ddbd1262afc4a370654af24d4559f388e  release/kernels/contend.by_unit.json.gz
29401a2e608323f38f4e572fbacf0490b48679eae5795f8284777a8b118a77e0  release/kernels/contend.ccvtrace.gz
04080b489b1d59d0c3eef7ea05296e141bd1af9febd2745f0ed35822b5d7cea9  release/kernels/contend.log
1c408e87e2385d070dea3f70482b6864ac1208d89b1d402556e8d2a6c1ca6319  release/kernels/contend.oracle.jsonl
0afee8ffc7292023a482bb08c238916cb64c07806e3194f1e1e84bac24bcd720  release/kernels/contend.sv-hosted.log
32b1a692b8affdbd1837f41a0d230be9963d3b6eee8e69e94b46ec9f2563cdea  release/kernels/div.by_instr.json.gz
b65e3ffcdb3f67f8574ce5ad99cabadf5397d5f1df5a29596cdd04b2ca6c5a95  release/kernels/div.by_unit.json.gz
252fa4a777dd408ca66c71b86512a3542f828a2f57b948e4b3af65ea2a50393a  release/kernels/div.ccvtrace.gz
8fa17d5471eba61bee556a1364a2a15c8a7a57934b7792f4077a6220ebe7b670  release/kernels/div.log
cccf56cf4d6ce370ecdd4c3bde78b452e84061c767c64d45b7a63f495bc9be7b  release/kernels/div.oracle.jsonl
7eab6911f07806c2859cd51106e1a93e6b6d8251e7cbc99ec805d3d90a328b16  release/kernels/div.sv-hosted.log
d414df69e1dd452c6d2d881dafa327f73a020b3157114b1c3632a1f31dac1921  release/kernels/divchw.by_instr.json.gz
2fb8ecd9ea1b443c3cbf5f9a7c96ee44e7f43c288b945a1d3765a8da404f8796  release/kernels/divchw.by_unit.json.gz
5c540d72bcca71db705e5dced5084dc7c211de0c98be4cb67f30c7ad021bfa97  release/kernels/divchw.ccvtrace
89137a42da8c0b45788f88d93387084fad69a63ba4acf86a2b9fb409f65b2b97  release/kernels/divchw.log
d83c050064d38536342d08ba639aa7126ca6c006ad04671a8a2f124f353f5fd2  release/kernels/divchw.oracle.jsonl
9ed3661c9cb5c4a13f38f92a5b21f3c2653ae98cbf94ceb256f99aff3b110e1d  release/kernels/divchw.sv-hosted.log
c3c76b45ccbf8f815d6534bca10cfbe74a275aba1e70fdc4856e82c793615b16  release/kernels/divtail.by_instr.json.gz
6c70658ba5fbe38cfc403f9da2eebf8c70e8029072bf2e1e1bc0aa078bb3ae6d  release/kernels/divtail.by_unit.json.gz
15326da7c070ee124665338f53ea621b5e59e81ec2adf9e8829931aed6f15cbe  release/kernels/divtail.ccvtrace.gz
fad2be74022fe5977b4dc66ff3dc88f1f9dfa1e4c5a05404f8c107d23b503663  release/kernels/divtail.log
961bef320919bf98bf91a758691479124d7fd4e31c39a0a210356dccc4d3f2df  release/kernels/divtail.oracle.jsonl
e6ec7a878f7cc5d2138a2a46bdea827d6ee625db385d30990081bdc0add9fd4a  release/kernels/divtail.sv-hosted.log
9f4bd53ca6971362ad53fb9f3655975b0106e01314e7be6dbe627aa3dca99eb9  release/kernels/divtail2.by_instr.json.gz
a72c3859993cac1902e175f1adeb9bbfff362939c3fae3c9d70d3fb8d5e7f7f7  release/kernels/divtail2.by_unit.json.gz
c31fe0438208fdabaa723f15dc676b7bbb007a27f365b85fa6362bd9848b05ab  release/kernels/divtail2.ccvtrace.gz
e3208c7a0b875a32c4554413cd92fc70e450c7972b7a504128e76b645f4502a4  release/kernels/divtail2.log
fb5d732fcb6cae18ac0d6db597a8a2ce050fb1278bf27e63c194d3dac957af28  release/kernels/divtail2.oracle.jsonl
330a6d8f522fedba2e82d2b3856923b7144e3c38280214b77554a9cee87c6d79  release/kernels/divtail2.sv-hosted.log
b0226f1e400e6fd9c8012cbec263fb3524473b4341d6a46b68028135a943bb85  release/kernels/fence.by_instr.json
c4c6488e65665196296b0b0d24ecd68170f5779d37fdcb91673112ef096a275f  release/kernels/fence.by_unit.json.gz
6d079290dbd46f0a5e07cd0315278e6da99ee0fc43d9a6e0fa74a73518206cb5  release/kernels/fence.ccvtrace
ff92b40ea24a0a9e26b87b9b0c94e6cedc3fc99aa5ec30896a62790c76bfcf96  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
ad9ac7d9fb4ea5e7e89055c0718751ff70804472673c453713a1f095f2997541  release/kernels/fence.sv-hosted.log
34949913031ddda02163d0f7ff91aa5697e748a384c3d62ebd88667d823565fa  release/kernels/gather.by_instr.json.gz
7dbbd099b8c8e74043112cda0c0a4164b9bcffed8e3e774b7cf90cde30c0e8ea  release/kernels/gather.by_unit.json.gz
8df90881040718b03df64beb556bb70e29f39a6ca2cf5045c7dc630af2a9ef4d  release/kernels/gather.ccvtrace
967a5f9d1a197bdf3026424adc2fba01a0752db71423ba2ec53682c5b038f417  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
f0632c0b8c41eefd39255eb37624678b26aab5acc6b98d00c8a2eb82459fe1ef  release/kernels/gather.sv-hosted.log
4e8e35a2ca46dc81e4ebc1ec9b328565a21045782f793cabf937b3a36a9a0ecb  release/kernels/hit.by_instr.json.gz
c72099c40cdbd367f17290d8a1d156c1701f2cc8e6d5601f1d289deaa8175e0b  release/kernels/hit.by_unit.json.gz
eb941663486b2acd84edc9461bca872a9b978dec31eaa058cfb97abcae96c249  release/kernels/hit.ccvtrace
c29672f2a9ee53e0af9298eec9e1851a1a7f5dc46fdda7ceeb53dced8a307058  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
9276f8e0d914f269237ba7206bc6956d5c3e6620ca2c533ecd79a123dfa17f59  release/kernels/hit.sv-hosted.log
d199b985725a4817a2d9aa1b87eff1e2fd9a41e5ee80ec51453294213269bbdd  release/kernels/lanectx.by_instr.json.gz
93b77b1d2c76768d0f40ba1d67603b297a553460fd81c8a4af6005e80bcd678f  release/kernels/lanectx.by_unit.json.gz
53274f5287f621cd634dd89260646bc40ccceacdb532753d15dd9401d4802c9b  release/kernels/lanectx.ccvtrace
00547f1f67ef5711478385bbb1ee6b72357c27cd5259621579a9dd8e46a14d22  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
a724f4bd5f1299a81ed28966935cabcd8b22e30ca2dd80272221191429274318  release/kernels/lanectx.sv-hosted.log
e8bd7be0f3e8276782344ecd48f30bb4a8f73cdfd90e762ca958aa669ebc1936  release/kernels/lanectx2.by_instr.json.gz
e7a37ebc9b79ed0c25625484207e8f618adf12dc0357db90aace410e36d0a9bc  release/kernels/lanectx2.by_unit.json.gz
dd7eca616e48536d89c302b4800169f1d2d07fa16a01b29c0ab8c1a1109bcd9b  release/kernels/lanectx2.ccvtrace
44760aba716562e4cbb0e4bb591f3076656384ec8dec4d2527d3a0de4541f955  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
3afd4f4da2bad486b86b2130adeb3073528fe7560f8216b4c0ffde57c58f0188  release/kernels/lanectx2.sv-hosted.log
a65beb4882c06bf1cd6470af87ce3cce0fbbee85d374c1df2f77b5035e49f047  release/kernels/late.by_instr.json.gz
b203bf6a9a550f261462a2cd85c8f6a659a36c0e245e75998e624dfa7b5d3808  release/kernels/late.by_unit.json.gz
56cb9364c5b28a76b09d58af3444b84cc8e90046cf1add2664f168821d4cdfef  release/kernels/late.ccvtrace
f41b01d4937573c49ac30ecdb9c44522e76a11d5b0aa3df46190f6f0097b62a5  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
70b326356c1875d9fdc4dd11ae6044eae93533e0cba326ad6ad0a6faa8acc9fe  release/kernels/late.sv-hosted.log
025ef197d7427e9fdec14bc520676eda01724c8096e7e317564f93b6ca039403  release/kernels/ldpar.by_instr.json.gz
48863a663c4ad037715d04e916c72e6a2da9f7cfd206a9ecf5aed7fef1a8d736  release/kernels/ldpar.by_unit.json.gz
f6e17dc87e0260ed23804930b68f126cd11ed63d2176e92c89e41055505c79e0  release/kernels/ldpar.ccvtrace
506314694bd64f680695f2a5f19e521aedde3d91eeb3652255f6cf909ab5e3b8  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
a9adab646823f43841a3f1219f2babd882ea19ec492e83ff3de020f9b422ff91  release/kernels/ldpar.sv-hosted.log
4e9398ed98c24b3c4027b06ba07e96aa785b423cbb91c2c329bb5677063c668e  release/kernels/lnorm1.by_instr.json.gz
7d92865c4cbc07fff291498059fd8483b000b85b6c8a756b40f4239d6d254be1  release/kernels/lnorm1.by_unit.json.gz
37c067e6a1077deec5e1498cace9f8da75346eb5dd6782e92ccfdcc81d98623a  release/kernels/lnorm1.ccvtrace.gz
7dafe897881dd2fec4290eb48f6a257eb4abc7f983612b493ac1a586475c1e76  release/kernels/lnorm1.log
0560d358567beba7a91dc402d63be993d8e47b1fa6edda42bf6f0000f784c568  release/kernels/lnorm1.oracle.jsonl
f0002be1e6eab6b450b3b10327434e0024781a3de116a9acd6c814461e89b9b7  release/kernels/lnorm1.sv-hosted.log
34e896b74255620ba2e04c7232a0b3746b8933a2b86508f62f4a8b566155c958  release/kernels/localsp.by_instr.json.gz
4caa3a99992dd8e3d1ca853035d65d583391fea958728f8208aefc9e39525bc2  release/kernels/localsp.by_unit.json.gz
3dd1a6ca1f07e4577dd728c2ad7ad04c7a347d08229505158e64531c30275522  release/kernels/localsp.ccvtrace
4f8d2ccb9a85d3f4aed9a7f42f9a38512126b4240791b443e8d53e428461e006  release/kernels/localsp.log
838201be0a5ffc6f0c09659108ae76cfa47abacb8808dd0e79d194089eb7fcae  release/kernels/localsp.oracle.jsonl
6e757bdf43997196985caa14efdccaf618534ddabbf5eb780fbf34963d6f8c15  release/kernels/localsp.sv-hosted.log
5f68320e870d32dee362552d49748529559392d5fae3713ce637d60d9022692a  release/kernels/loop.by_instr.json.gz
b8c7605e8c565a3ec0d49395243179e0c87d0e741583f99c5fe9752667f6bd4c  release/kernels/loop.by_unit.json.gz
1017692cfbce6ab995de1a68b64e937c47655373b58c3ce5847f249e01b4fa20  release/kernels/loop.ccvtrace.gz
a0811ee0acd3969e849c7a0d16d4d4e021f9ca7a1f68746346faf1895ab03c16  release/kernels/loop.log
f86c35c22ffc21c65b04e75943852ba71c33d450d97356282eb0ef950f91eafc  release/kernels/loop.oracle.jsonl
7abe11fd60da9c78128e864fcfb5fa64363ea53ddeae6fb148f7f624bce238c4  release/kernels/loop.sv-hosted.log
46003e64cbab554b96c5b40a528555c73d5ab058a5ceb6ea9fde3451487a179a  release/kernels/merge.by_instr.json.gz
0e96b9fd8da7c6d93968519f2f79b343caeb8ff8feee1087c98740dfd521d443  release/kernels/merge.by_unit.json.gz
1fd3525e2faa4b02bd8a4880c18ff10425f41db22d11cf8a7664ea3c6d4f7943  release/kernels/merge.ccvtrace
10dff8beb2e07a3ea2c18520673c957072816a10f2323ee2e831f5dc2b9aab08  release/kernels/merge.log
66f129f485a925ea5e6a6623b04e6af664baaa3f1a55f1eaacd083f7f97fafda  release/kernels/merge.oracle.jsonl
7a0bd591ae0adb32e8c525e3d4e954ceacc3baf72fb22c0a8fd6f5bbbb2767cc  release/kernels/merge.sv-hosted.log
50ba944092fb2cfd13c0b8c01e7b7623b03c31c16b3c71488bb5dfa9fe30a969  release/kernels/missrun.by_instr.json.gz
fe5a2604bb5fd320c39f989229d526dbf2801afcb66a11ab606ed77cffda7bca  release/kernels/missrun.by_unit.json.gz
c233558f3ad0d51a4c183bca192819a1bc9cb2ddb00e39f6c649fd639d3665b0  release/kernels/missrun.ccvtrace
e8dff2ca4e3f503580b36db509efffc7265a6b0b14102f87f21b096e6785eb9b  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
c9a7fd826d5b8d8443b5a6fbfce2600121a8371aea317548056f7f728b7a4e84  release/kernels/missrun.sv-hosted.log
c5c1c3cafdbfcb507cacbd0a985d1db58f52babdb493b7d702aa73eb9e132334  release/kernels/mload.by_instr.json.gz
d9ea9b7d0b63958e225382ed57f182f398bedc27a6e87de800ee85fb4ec7034e  release/kernels/mload.by_unit.json.gz
05a7b3f71743034cfecf0e40725c62f79e5e4487408e1820a40de5f76b0ae7f7  release/kernels/mload.ccvtrace
1ab652e9b4d184b43b0f3ac93ad30b9f7fe0fea7b3007b58e46dd338788c7e42  release/kernels/mload.log
753c81546125a3b84a418ce1ada245041566726ee3b41d35de4a0917df802071  release/kernels/mload.oracle.jsonl
7df1155a77e6c15080d4f0e45b17a04d631d920da7cda437642df35c063200d3  release/kernels/mload.sv-hosted.log
6fccf06e5733a95ef16061a03d19015f6313a0108d45e8b8db43fce9dc28a055  release/kernels/mlp.by_instr.json.gz
9f6187e89db92f2d748a550c629bdf4079839cce0e53772c1fdb2743770d5132  release/kernels/mlp.by_unit.json.gz
0733ea657edf21ec5bfe5da39ebbbf749c12a66c358ba16d3f00578a35dda674  release/kernels/mlp.ccvtrace
bab7213abd2879da62d820211e0b5ab32ff9d123c842db1f345fd2fd0338490b  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
0b775cfb548965c8e4fb14c608e868d60986a904c3f316ebe7078519bdf18687  release/kernels/mlp.sv-hosted.log
5211d3c568bccf64d123cf929c7a50a0b52fe574bfcdf2989b90e2b5d28b369e  release/kernels/mwmiss.by_instr.json.gz
4eec8245605b70ede58f58510388e7fd1c91137bfa627504aca8232261bad796  release/kernels/mwmiss.by_unit.json.gz
4fec6d7e80bd646830ebba0e4f819034cd3f2df6d5c8683ec26c1df607c1a7ef  release/kernels/mwmiss.ccvtrace.gz
831e3cad7eff4eaa3e42ed653d4de7ce6adcb92faf59356048e10578bac29c70  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
e088544fd9a9c5bf2e88cffa220b16756b327b160a6371c191916c6093aeaf36  release/kernels/mwmiss.sv-hosted.log
2a4d7e9aec32c9f1af3ca8fcfb92564cf9ff39e14276f6a85dff6aa00315ab68  release/kernels/narrowadd.by_instr.json.gz
a3e6b85645f826d7e60bc48e4dd61d0a6a907b8f2c8d439ffde74ae95a45dbc5  release/kernels/narrowadd.by_unit.json.gz
7648e06a2facdf0b358a26c70bfbba8bbf3461e9a43899ef1dfb647caacbd1e9  release/kernels/narrowadd.ccvtrace
47eba76c9fe1b807147835aade6a5079febd82dbca32fb6360039b33e11fb6b4  release/kernels/narrowadd.log
eab45f36b76a7cbfe2fa325023665b9e56d93b74cb1d04ac1bb1fc2b6a651ccd  release/kernels/narrowadd.oracle.jsonl
285488d013c9950fc8ac4c2c2cbfbee7d0e12c9c67d268f2ada5b17cda937944  release/kernels/narrowadd.sv-hosted.log
293d39f2a0885a26558f38911ee3dec6fb1feff3af1e4b5f61a28c7a5ba23170  release/kernels/pgcross.by_instr.json.gz
40a8798eb217cb74bbdee44f7483f7ad8624063efb84c586b9809b48a539a0f9  release/kernels/pgcross.by_unit.json.gz
6938cbb637eacde9239cdc8d6dce83f5384a715ee82d0d79565120127bb7a8c6  release/kernels/pgcross.ccvtrace
15036cdcd0873e532a3147535e42270286872f518473bed8b158f17d58c9c56b  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
86ee601b47b38306b8081c2d3863d992ade968cd2fbc39a772345696d8abc033  release/kernels/pgcross.sv-hosted.log
e0f773cb19f2ee0be9acacef5c338e3bb5dfbbaa6a1dd5ca2f2f68f356dd1703  release/kernels/pguard.by_instr.json.gz
926d52089f65f088dfeefc5aab3de87f7808d5bfb1b4568ff1b2a727ff4e9f23  release/kernels/pguard.by_unit.json.gz
26c7688b0ef5892b12c0aa2a0e480b4ea6d715141db030440d14a431c12e334c  release/kernels/pguard.ccvtrace
982b9ee66cf9c9eb8cfc883a783dc9c21dab32f14d5911250578af4985a684ea  release/kernels/pguard.log
c65e71f082defade3ed0083a69280af1d14d0311a68bf55d8258dd31cad05810  release/kernels/pguard.oracle.jsonl
26306db4739aba493522b84b9bf8bc5e5ab8967d220bd28033134f117e9f3cf2  release/kernels/pguard.sv-hosted.log
1fcce5db555b8ab184404c753e5ed01815b9d019b620d30aaf4c2f5db4137cf4  release/kernels/plog.by_instr.json.gz
ba70fca2c6d1d712e97a63c14ab6d490632fae8d023ecb59bff9cfda05351b9c  release/kernels/plog.by_unit.json.gz
5fb2be3458ed5330c43f25967b508e94236ff55aa95c0ad0e13e7ba75400050e  release/kernels/plog.ccvtrace
da1004ff3c0e3cfed72408ebb51b1a17d54163eef708eef4cc556b023003180f  release/kernels/plog.log
16b55e1a7ecb24de50dfc324efc9bab38e2a10c4455436cd12558180cb100207  release/kernels/plog.oracle.jsonl
e7af7dc54575ee4a9bf256bd473eb360189f7887a4ba044f06dd659c3199a6ac  release/kernels/plog.sv-hosted.log
f3b4c66bfdc069a07bcc86860d83f9e3c3d258bbfcd8d75be17ad7df433ad4fd  release/kernels/pmovdiv.by_instr.json.gz
46261a32cfcbf084196885a43488a0c92f39fd4f71594a227522608aae2d91c9  release/kernels/pmovdiv.by_unit.json.gz
a42b4202496a33a68c0588c967032ef9a02f6dd70f8b807b280a0af811b17189  release/kernels/pmovdiv.ccvtrace
d489f58101958ca32a54a17b0abf7a6d85a2ad5a3f35647d2eeb0a702084bee0  release/kernels/pmovdiv.log
ce496b9822eb17e0e0df743ba3185a7793f177e9a6f82f69e9704d50baba450b  release/kernels/pmovdiv.oracle.jsonl
4fbb60323089b987474396c404608b942260cacf8f03c472dae992fcb41a1e4d  release/kernels/pmovdiv.sv-hosted.log
91c085ea68a4ef38fa514dd0d12fbb967fb974060e032694a7da090e856af091  release/kernels/predkill.by_instr.json.gz
b7d7122b71fd277cee8e1d123683039356210cb942b739f2ebbd2f36403e1aa1  release/kernels/predkill.by_unit.json.gz
2d25dd9b1e916d020c6c7ba56712001c138382dfb4d9e1c3813f46492173b6f5  release/kernels/predkill.ccvtrace
cc533a422c858e57b69633c39af69e76207653ead40781cef425bb20df535b0a  release/kernels/predkill.log
7ae2a885ffdb4067c67e535cb29586e3ab01b6695107775c12a76494e703751e  release/kernels/predkill.oracle.jsonl
af18ba688f0a7c631b7448214851f8d1e24ec741157142b121b1a28df30ca974  release/kernels/predkill.sv-hosted.log
f7f98b3cf1fa2a07e620c357fc689971953f21133df2679509de1ebb662d315f  release/kernels/predlane.by_instr.json.gz
f6406752d4421fd76ae30e6bee4e764b2431eb4d6fd112c9b4b893ba59ef1ce7  release/kernels/predlane.by_unit.json.gz
249b8301692470b75d52c635b2f8a0a7bc4d3bb9bffeb18b2b6c6ceec99ed794  release/kernels/predlane.ccvtrace
cad11e1781b2228b8c9f4b483e6c2c07d2138e9b5e3e2f2b23c7a76594865c49  release/kernels/predlane.log
8b1aa202a6adeb206ac8a8de238ebd8af029e720ebacd0daf08ac16eb1e52e82  release/kernels/predlane.oracle.jsonl
0b9d1329166a2a4fdcfaef1c050018b0d64037a5aa70965d24537738f3d6f63f  release/kernels/predlane.sv-hosted.log
d82ae01f56650d2f8da730ffd7f1cb14751eccbafcf38387a9472975003d3e73  release/kernels/predmerge.by_instr.json.gz
e43abe1d7ad6660345eee80ff539ee89013c808a0f49817e38d0185d960ec298  release/kernels/predmerge.by_unit.json.gz
cc4b635690ea50c70d9844c8655e2b4a2eec1d2689431b0938eca778ee7862db  release/kernels/predmerge.ccvtrace
360094b18947ce748a6ec03e6dc4a620d6c7b6e9b899bba8fd8886852ed820ff  release/kernels/predmerge.log
a550c77ac6a5e2548a4651924c69dd02621f30e90258501780c6e9e5a506b6c2  release/kernels/predmerge.oracle.jsonl
6208729a0f11b674f03d275822fb5c8d33872322f747207e68bf316ac9ef0514  release/kernels/predmerge.sv-hosted.log
11174da2eabb248462c3d88ae3218db0566915ae00298610addd143eb20fdd6f  release/kernels/predspill.by_instr.json.gz
1c454c89fffb0b97648390a9030875ffd42c8fa237a568e6eaa2170b894f9440  release/kernels/predspill.by_unit.json.gz
ca32bc1db9cbaa53031c5f247903728aec2937a18952a3ba533c9f9d7adb1f1e  release/kernels/predspill.ccvtrace
a3f50b54e42553f3b72f51242ed16bbf65bd4c4b6781be25ec049d3c744108e4  release/kernels/predspill.log
282ab9de66865a1b513e4e53f6c48f838b25191a8107ea454bc202c574e35bcc  release/kernels/predspill.oracle.jsonl
ef1972edc2deb1a1eb991b91790fddd1a783a12a0b61f0c8ed43d5d2f2b8bb4e  release/kernels/predspill.sv-hosted.log
d12fb3791cf0a5589301c906d63dcb514661fa9f9864df12ec76d4176e21cb85  release/kernels/predswap.by_instr.json.gz
13a98c3aad2e5dc45ae48b1e01261f7974f5cd7d6eb0929654627f127b125f4c  release/kernels/predswap.by_unit.json.gz
934f9b73ed85b020190320757c364efcc8b1d5232b70153631ddb28b2d1c0a7c  release/kernels/predswap.ccvtrace.gz
e9274d592fb5c33bfa2254fdf3e76d6bd1cb1a6f00dd639ae656d1933944fff1  release/kernels/predswap.log
268973fbcf8c00c3a13c271d5d08306d16899b2d4152a1cbce50f53fbb669e42  release/kernels/predswap.oracle.jsonl
84bc21471e575d92ad312b192bdfbce5c3f6ffa9b449d0c0c75a2b596c412bbc  release/kernels/predswap.sv-hosted.log
3771e4cad3475cbf5f9041753db336c145709fb771bcc042056529ab65bfe23a  release/kernels/privwin.by_instr.json.gz
8833b34be35f00a4e4f6d8a24e257039f007eb14b03d3d5b8f73de01905572a5  release/kernels/privwin.by_unit.json.gz
6d765a1a505591405eef60530e41fe785435331ea5952aea87a995098b275d17  release/kernels/privwin.ccvtrace.gz
ae77175361f4db48e50504d013a1e85df252d5a7bee2f6b088daf5cfc2c11e8d  release/kernels/privwin.log
59cf1cd0f426d6d51359fe30956f329d533d217b412bb4c51ea024b7411c85a5  release/kernels/privwin.oracle.jsonl
9e4f581039b66bb068a3e8bf978d6f97b49e9998a71ee5fd2e871755a17ef237  release/kernels/privwin.sv-hosted.log
bb3d2aa4bb3a5bcd400cbf701351e5f2883c215622749f48fbd8add29a36cc1f  release/kernels/provswap.by_instr.json.gz
80a4c9ece66ff0d2f8524547530eb27b98aa6bad5d6f019baf10d6c2fddb6539  release/kernels/provswap.by_unit.json.gz
d398b15cf3762054c46e96f40dc51d9374c59fb5f088a6cf3bb82c826e65b14f  release/kernels/provswap.ccvtrace.gz
ad307cbfa1ef16b228050da5e2a2b45dfab63e44ff624bbc310dccebd1b0e2a6  release/kernels/provswap.log
2af252524de533d7e9cbdc2dc97d3dcd36007de62448703ce3e55fbbe9323da8  release/kernels/provswap.oracle.jsonl
0f9f99c2723f3b4ed438e9f03a678d1d35a422926f2b3ec7166e516fabd79ac6  release/kernels/provswap.sv-hosted.log
0c648914aa22482b339fba16285176164220b1e2f0ffb64de3c6534bc20d7309  release/kernels/retmiss.by_instr.json.gz
4e3ce94fa4e73698ac8ef4c36831c83af37a4288d9002f0c27df79f7ac17b267  release/kernels/retmiss.by_unit.json.gz
17ee7e0ae8d6588259b394e963a480d67444a9357c0bbadd3686ee2cbec9428e  release/kernels/retmiss.ccvtrace
20c2e536aa0106a922be4217103ff45d59f964bac4f82d2aa30f9c9a252861ec  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
1c82903f701739d542194dd9bdd518ff7ac0e613d06ee3d55c3ca3427e3e5d5e  release/kernels/retmiss.sv-hosted.log
d58149ccea6d6261659bce72c6285af14e13037fecffa4c856dc982f625eab9b  release/kernels/roconst.by_instr.json
59cb58f793809e8f9d697d319d0c00380b7d1c8362822b701a6c529639e726d9  release/kernels/roconst.by_unit.json
6cb725b09b05317a6fcc761ca5fa9ce195b8ca18ffb23872573525316e0d5a5d  release/kernels/roconst.ccvtrace
71c99bfef28068f5bace6edbae6eec5f3ff2b80623745862554a000b8b9f5fd1  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
7728af8f2bb67013576900e085c243c6b262a2846d580e8e6e29d6c0a7bf6e77  release/kernels/roconst.sv-hosted.log
08a468c4151640f1bbe4a8b18146905615f0e9bc158d99b5e2e9ff1e76574048  release/kernels/rogated.by_instr.json
cdf0935914bbd9c3b8c9c346fae1a36e08dd2afea589f601eca31fc3c85ee2b5  release/kernels/rogated.by_unit.json.gz
1e5d0caceabbed4b991ae87209f0ff427a92c6bed83cd3309b33a4643556bab9  release/kernels/rogated.ccvtrace
320660cf402da1c32204664c9bdb9c7846c4ce6390563694d86be47d04fb1d18  release/kernels/rogated.log
365aec1aa6a3381a37b326531b56ee246af619ff97fb9647aec696ae5952f520  release/kernels/rogated.oracle.jsonl
43aa0ebb572283414d0e395ba661911a88781a51c1323a26ba6cf7b955391141  release/kernels/rogated.sv-hosted.log
707ff89b7d15b03595d0255e4db57a167874cc6dc84ac668a41a8e36a6877fff  release/kernels/rokill.by_instr.json.gz
b04d4f3f201437e7717abe909b3d57e74602df6bb1dda110ad1c6a1d444a3f89  release/kernels/rokill.by_unit.json.gz
ae3c2acc0c2e2000a1e44d0748b8342f4e6181941d8b0c20ec49644c2fcf453d  release/kernels/rokill.ccvtrace
e6278df11463efd88ff2a6346918a8e6beb1e4dc6db4007bfb089bbf8e6002aa  release/kernels/rokill.log
cd9755afb60af5956aef8b8bbbd89bcad40980c4c34dfc0e585a078b0e4c5a1e  release/kernels/rokill.oracle.jsonl
d2508766d191d30724219ef5ea0db44feb33e19712e70d83257f8537f7cfd91a  release/kernels/rokill.sv-hosted.log
5c9e79bccde8b9ccf04ed5195c7813c581b5172b5d720e1fb21509c5b49a7d00  release/kernels/rokilllane.by_instr.json.gz
560c17c4c234b0d41a4f171e15d350b7c6a2fb80f161f29a40b693cc570c32b2  release/kernels/rokilllane.by_unit.json.gz
0f640eef375c1fe08c5eccf5f3133216edf8b1c65f51de73abfd581733b52602  release/kernels/rokilllane.ccvtrace.gz
6c3d10e9d6a292e16f6bb293e0286837c0d58cf3203458e9f66c34900c01c42c  release/kernels/rokilllane.log
0f5b123f2cb79edc6cb6d524df96b7e0255959042f6db9de061feb7255acbd9c  release/kernels/rokilllane.oracle.jsonl
887ec91ed8597a3874dbfa78d5bdb83e34695264f11910e637f2cc42e09cd5a1  release/kernels/rokilllane.sv-hosted.log
349fc7b37b52b80d74861ceec1943a46458777ed7c0f9163c21c48dd3d90c2ed  release/kernels/rolaunch.by_instr.json
a95ccbd0b484f09122c2f2e30909d5e08416a36f326dfe6196fcb7b1ecc0cfba  release/kernels/rolaunch.by_unit.json
dcc8eb3df2cac329beb6ba6593794ba38185f5b72089a8c7e3c734424267166c  release/kernels/rolaunch.ccvtrace
601e83ca715025981ebc4de4949699c0dee028e3dd0629fd999a039bd707e254  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
9a3f9565d2fcf8a2467cb42bca9962e1621218ba53d6aa4bffd694d984c3d206  release/kernels/rolaunch.sv-hosted.log
d58149ccea6d6261659bce72c6285af14e13037fecffa4c856dc982f625eab9b  release/kernels/rolimit.by_instr.json
cf7ca91a312c6c194230e327c21c080be19ec2796661cfff259bd5fbaf8a6e2a  release/kernels/rolimit.by_unit.json
c580a0f3f41a6281faa14c85b552f19bbc559f9ce2dbfee3cfe276db20b93b12  release/kernels/rolimit.ccvtrace
739b088c5899a1d8798b3e9d331cbbe5b903d32ed3c5979eeea40c0f2daab38d  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
5bd5b8e8bce11b9b5b0e2b7fdc991d0089f0f7daac1df96f456dbb4f873f4c34  release/kernels/rolimit.sv-hosted.log
a68a9c10c726a0744c4f3d01891713d55e50a05412b277a08bb7253f2256b797  release/kernels/roload.by_instr.json.gz
e488da3700efad6ab37ec98444559cbff676daf23866dc63c656bad0c8c793ab  release/kernels/roload.by_unit.json.gz
0ac6cc9d21651cc46d3f83f7f99396f8f2d774a24b9e9c16e6dec4356b9fc19e  release/kernels/roload.ccvtrace
b30f25ababe857dba709fcd4ce22eb916865fe5be54544981cd032066ba543d4  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
3e663aa92f9c43f2f5f0a709ed5a373da0dd1b423c7ba6a53c36e76e9fb3cd47  release/kernels/roload.sv-hosted.log
c2711002c9724969cdbb1a98b715a3ad125f17b512e09f425c860e48b8bee49b  release/kernels/rope.by_instr.json.gz
28f2d6d60f0ca3f06dedfaf75cd29d3e4b670dbd42d5afbced278f202f3cc3ea  release/kernels/rope.by_unit.json.gz
1fc795bc5e41672d1be6b749cbead9fb96b9023b72bcdd121f8c38dde9a964e1  release/kernels/rope.ccvtrace.gz
4898e093f7b25a0d7df8067e19c42ab0b85cb5fd5c27803a6671ea010437f78d  release/kernels/rope.log
fd37117c0d7db52680f58175fb2d4ed757fed09b6313dce0df75e481381a74e4  release/kernels/rope.oracle.jsonl
11943440e70fedc589e7e26b77d6eeedbf33eaea2a450cb84e4f5d2059c07a01  release/kernels/rope.sv-hosted.log
30c34afc83295e96438650f498f1391b3a6bbf6511f2c06e07d2cf49457acf2c  release/kernels/ropediv.by_instr.json.gz
139b74741ce09e8a6bff4df9eef1466318fccd3645083a89a59c371340a5b7d2  release/kernels/ropediv.by_unit.json.gz
e9bb2c1ad3438cea850128308f32177ea4d867b171efd6c8d0500c85f8897b8e  release/kernels/ropediv.ccvtrace.gz
3a760b7272ae661766b76b6a6de516b2f79abb81cd46255193a0417ad06275b1  release/kernels/ropediv.log
9e08555a01962947245e28a40ea066a625505370dad7945a4433a5ed893b9f03  release/kernels/ropediv.oracle.jsonl
be01a79bb447338b2f55c19e2bae90e9b82c1f16a187c87c5a9b884a6b41d9cd  release/kernels/ropediv.sv-hosted.log
01ea05ccb17423029cfe7be366b5423127008b040c0d457a31969d402d714590  release/kernels/sel.by_instr.json.gz
3dc9327277f38eea0d12c8ba8431309bb502577e621ab43675e8bfaf796108b6  release/kernels/sel.by_unit.json.gz
8377c46a6e7afe01e78b68174f8cbe393c4edce993cd4fb3cd512c5a708096e5  release/kernels/sel.ccvtrace
8d1bfd23482f0dd329d7471d22b27ea2e24532d5da5d49451e085b1c11c69ad3  release/kernels/sel.log
8d76bd14cc86b3e6fc5ff338e0a63e58014c961bd71bb08407792d5151d0e41a  release/kernels/sel.oracle.jsonl
1a3ff73894608648b3df6af71d045a9d26b0445e0eed333396c385e552d714be  release/kernels/sel.sv-hosted.log
1ca541a86aa55bd89644fccad84e71c84c2f3ae557d33181c392afb1c12339bd  release/kernels/sized.by_instr.json.gz
567ed42c11965d6ef9543b0e2a412bd0a025d0ec06cf1fc0f4e8af52127c5e2d  release/kernels/sized.by_unit.json.gz
8b42e8e774de1c2eee6ffecff51db75b9fc9a63fa8c0eb1501c861e5134d1f56  release/kernels/sized.ccvtrace
5b915b6175b4eeab7566ec3618d0823e36f46f1d9fa8360c245e9899841d5cf6  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
4509285fe4f47fdeaeb5383020ab2b5af8907cd1f59d629d5eee02cb8edad377  release/kernels/sized.sv-hosted.log
1b2e17e920521c07dfe608d9c2aa1da940e0d4aa38e56fa05c91b5f528310fb9  release/kernels/slotform.by_instr.json.gz
3d65d8c49a8b0a1434f1147ca9335524beddb6bf2a20cc3b56fc36268d194138  release/kernels/slotform.by_unit.json.gz
e17afa2e26974a6a22e49a9b6410aab1b478bff18f9346c2f9ba06394be76f27  release/kernels/slotform.ccvtrace
97602647594cb9937d89df55a75e70c2e61d187998351626853592ac9652dc2d  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
cba489663557dfd0334a9ce3b7d79e9503386f783573fef4bc3e4ca9a5cd77d2  release/kernels/slotform.sv-hosted.log
ba879d287dec6c50c1a27fbd22f6bbffffac8002287d12b06e4fd7d36329ab25  release/kernels/spinwait.by_instr.json.gz
e54671b1a303fc132312dee3a359498b3fea0c845ea03d928f35935897a5c691  release/kernels/spinwait.by_unit.json.gz
d1639176809e0e2f3993ee1dd5fd1ee6b4697afad3acc694de17c062a6b8d2a7  release/kernels/spinwait.ccvtrace.gz
219fed3a4c43b1cf4a754963eb923e0a133e147d505ba3e28934307221dfcb1d  release/kernels/spinwait.log
a4e8c1343631f7c450b509f3c79a6434e7d25fef5196b72f0d8289c9915b70cd  release/kernels/spinwait.oracle.jsonl
e911d5654ef5d29bf34df5cdd8dc390a0c063845d420aa897ee11d8e8144120c  release/kernels/spinwait.sv-hosted.log
4a3bb80fd8605ac10f6ac2b1f634c0360b35069a14d6f635048c5006228cadf8  release/kernels/spmbank.by_instr.json.gz
4705210f24cdb45f75e1da9f2fa78a9c855632fff53ffd77ece9645cf34df2a5  release/kernels/spmbank.by_unit.json.gz
eda26d2ed16219fcff8a7729f8f1172e482c6acb3b2a1a2a3803924ae3d4fa10  release/kernels/spmbank.ccvtrace
6cbfbb9735c610fb33c1f4f650d6d5697b5f05a7c9a597884e29fab354e84821  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
3a794ac9766ee8c4b42f9a317606c7c5958c1ff844904fb89d4986f8a08bfe4d  release/kernels/spmbank.sv-hosted.log
b50eb9e3fee7f1b46e3cbfade67b42208de399e68db55f53d4f7dce1842e7706  release/kernels/spmlast.by_instr.json.gz
ab02786636805a1c1f7a7b277e9714563ff24db1c49cf70c515fb9842cafeee8  release/kernels/spmlast.by_unit.json.gz
97c40e4e940d8f8841b2e59acd38e6f04ee271912e517a4cec8a402aee430751  release/kernels/spmlast.ccvtrace
01be21cb1d80fb100c711a649183d319fe05c43c8680eb13519e43f25684efa5  release/kernels/spmlast.log
058bd26df96d7abac4295d031ab57caba454dd288a7dc17e70f3a95259914bff  release/kernels/spmlast.oracle.jsonl
c460099930821e9f7d5f2b1dbee2d3a36b6b3b28a22b2a70f89fa9faf9f179c0  release/kernels/spmlast.sv-hosted.log
f30a645adf3fb93d2f83a66232191e00497c1503db9dc39e8308c97e6af73b23  release/kernels/spmrmw.by_instr.json.gz
f8295e977527cb09e61b141822a9d40836d271af5ac7e824f53f000e1af7968c  release/kernels/spmrmw.by_unit.json.gz
bff6ac79e4ba1166b4bf0731bf1bb16deefa7cec90bd4ade6b2029ae17e72a92  release/kernels/spmrmw.ccvtrace
c38297692d09a3dd6868988d162eb7fefa5a6bdb8b0d82a66578b16e74e3e411  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
f5d339b3fdfd15fcd2436587e7749a64a381261f0946aea2e5588f67cd67f93e  release/kernels/spmrmw.sv-hosted.log
e6ae9fbb4dbaf90258a9dc650a4c72d0508e1f530052fd0a928946f50347c16c  release/kernels/srd.by_instr.json.gz
350a727d91ef94522a09a112be29fbb2ccc980249439044fb2b8a454b2b10486  release/kernels/srd.by_unit.json.gz
39cbbd4652f8456664bc48352def35cffc7b5df3964ce6a245068291c128fb33  release/kernels/srd.ccvtrace
67837adfbea2524c9c0d3db32e249e7123124617378ed704ff03a598a5beb0e2  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
0dc00f4eb43af79a5402e63d2ff190996ae756a5cf1bb7249e85913a27620c8e  release/kernels/srd.sv-hosted.log
b4e5ca8395484ae61275c9aba0cf624e0d2ce03334dd55844b133685d75e9606  release/kernels/stall.by_instr.json.gz
2f6cd27fb9709747c84901f8513fec2e28221e501121edeca8ec92e98296cedf  release/kernels/stall.by_unit.json.gz
9d8cd6fc02859acb0651ff9c76a2ee7fe11097268f2bf52a34f64fe498c08ded  release/kernels/stall.ccvtrace.gz
690ac829ebfdbb71bf5d4068338406d6a8afd8ef1f35d1db1bdb9598f236d4b2  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
00ddd643a0759465561f272f7dafdd5dab17c39cb0fc173f2a70ca5585305dca  release/kernels/stall.sv-hosted.log
b3c7a6a8f9ea2084d7590766a57f9903ff499c6f93669dee6aead695e74d5ee2  release/kernels/stream.by_instr.json.gz
561ca7a1757e3f6054d7bd4f242bd001440a2dbe430625215da8a53fddf51da5  release/kernels/stream.by_unit.json.gz
ee4175fa9733eb265b3fcf43bd309f86ff6dd3061dcd767fe86179ecdda40652  release/kernels/stream.ccvtrace.gz
61d42c09bf0546e5af58b0fdbfb3647d99f74332c648a28c71622dc7516eb740  release/kernels/stream.log
31af2c4e900cc0df12c369f823ae480de720af6db472cfb287b2a361813e73b0  release/kernels/stream.oracle.jsonl
847203504da9c88d158f4b102e6ebd8d501cc9037a6d1b16a8d9e4d99387265d  release/kernels/stream.sv-hosted.log
e08812b3197b0fcfe327e67af5c8d8da38a5936764f27361aaed1be58d99824e  release/kernels/swap.by_instr.json.gz
b87def4f14fc0f0adf64c8dc85f71b24316e9b946a198ce3859a636f3190bfa3  release/kernels/swap.by_unit.json.gz
3e80c7c96a2443c64900bde7c22fbf126d606a67d2f8ff9b49800cea0193da56  release/kernels/swap.ccvtrace.gz
c236c48d150359ac0d93fb096b4d367c2eb412fa142925b8f4b9378d5bcc8d7d  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
41204f08fa007697ed384a85717bb221eabccc4cab912cedf7ad5d87c6c6dc5d  release/kernels/swap.sv-hosted.log
31ee624282dbe52a9e5b3b6d45ee404cff7fd17b5a31bcbfe79ee626226003e0  release/kernels/transp4.by_instr.json.gz
b3ea2b8f56910696f1776ef878e817f62d0a3bd0908fecbffbd143e077f83c96  release/kernels/transp4.by_unit.json.gz
49a0181b6676c392e3dba1f05bd731e09f73b8d56624a3456961eac8798093fc  release/kernels/transp4.ccvtrace.gz
c16dfb95d5d6fffbd2348a79f59bf6afb398bbd08ae77283cd7b610d7e9dd603  release/kernels/transp4.log
58caf35f540e60980ffbaf3aff4d563a22d5ac1996bb9e1e1c3ed31b2182e4e2  release/kernels/transp4.oracle.jsonl
55d19cf0cb7ff10f39fa7d82576a2afb43a683f76ae71a3bd5ff3e97738c5d99  release/kernels/transp4.sv-hosted.log
d4c8e228c2145dd4959ced261f265f24612d9e465f6baa1b8349cec83c349204  release/kernels/unal.by_instr.json.gz
ccd8e69d48fa4b5348febb57aa55c91890284dc1d2aff7f9a6b85b7b624ca0fd  release/kernels/unal.by_unit.json.gz
d1209b17a9ed505c7bb942045236158a532a7cc327b1e706a59cedb46320a1af  release/kernels/unal.ccvtrace
2dc5c2916c50fa71d1943383b194142cc752a5eee1803d14d8b613a3a7091fd4  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
94527f8f348a75d526651d5be00629784651d66d20654ca7fae903c23c2cf971  release/kernels/unal.sv-hosted.log
cbcec31319d999b9b6d0f599f94e16aa193f8e8a6c0121c5db636c983dc911a4  release/kernels/vadd.by_instr.json.gz
392d53a9ee69597ccf2fac298b917ac89add99485b32cb3f3fce2d3d12e8b01c  release/kernels/vadd.by_unit.json.gz
71482afab14e228f0554156012b7b478b7c6478030c093f83b2a9d60c510dba6  release/kernels/vadd.ccvtrace
3ca3b1dbdeb954222df999af10aaa7bca6cbdaecf08d8708324d3056d61347bc  release/kernels/vadd.log
b67b9b431fe032c9ed092afec7d67e4d86efb96acde6774d34c417b6afbf5cb0  release/kernels/vadd.oracle.jsonl
325140b1f8f633a90c154886cfbe2d15137413ffa05e48a957f1f09673f9d680  release/kernels/vadd.sv-hosted.log
2c84be55914a8c0f5c4728bd7f8d9e00e3b4fb0847fb449175208ebf82035dbb  release/kernels/vadd4.by_instr.json.gz
9bf537e30dd13a751f433449d03c0f0eb292335f2c5c210f9c2b449d4eeff301  release/kernels/vadd4.by_unit.json.gz
da4d284193fca289407e4d1d56ccf9f9559a0cca4cd74893cab9b83043473316  release/kernels/vadd4.ccvtrace.gz
9b6636e23c492184ecf0a6808b6c242d1197cd737d5d44c8a13fd48c3b86df26  release/kernels/vadd4.log
73cdf830d3be4018e9d8c7312116a23ceca29bc2927a45d2ce7a7a84f924c021  release/kernels/vadd4.oracle.jsonl
24934ca8aa9c93ac6d0019c2a1a873110a45699a8de7de4aefe159419af4ca7f  release/kernels/vadd4.sv-hosted.log
457ff7e03c924450ab453881f34f501c56b32a56533791bd4131dea302685d6d  release/kernels/vadd6.by_instr.json.gz
c85845b8cf0d6f37e1b66164e2f9e3a941a36a509532fef517ed86a4223754b6  release/kernels/vadd6.by_unit.json.gz
3f7ddd5ffdabc2beb71b0b8e6e3a4681c7e44b74ab39211463c50b8c8d491b05  release/kernels/vadd6.ccvtrace.gz
4b27969d1edefe557feda188accf9d5271d3ab8000038d91539936205ed9bc05  release/kernels/vadd6.log
64e7c524d291900dc9d184ffbd28250dea9d7bea0b08879d2da5afd08d8a4a8c  release/kernels/vadd6.oracle.jsonl
db5b784a3865c0407ece3037fc053fd974b3afd9211dd007e77fa06f118c2de8  release/kernels/vadd6.sv-hosted.log
73c1fa5bbfe6c3b8ee6184fd775f2602e903075783cc7018ea941ef991a4408b  release/kernels/vaddslow.by_instr.json.gz
36df47778f3057e74c91e91cea585620b418f32bd067ee1519a60b4ae0ba8c3e  release/kernels/vaddslow.by_unit.json.gz
2df9b0dcaf952073801d865a08ee81a9cd309f328416a0b569ed88a8f5bb5761  release/kernels/vaddslow.ccvtrace
6dac9593d5981e1f98291074c12fa1c22fdb026e6eb731953123f236476b6269  release/kernels/vaddslow.log
b2f1c0dd58ee467148527b435eeb60f7f4608395d76a594b56c0c4170fb39b47  release/kernels/vaddslow.oracle.jsonl
7db929af8051f798a15d58ce0c96b1d00a3ee0b523802ffc163a07ead6579bfb  release/kernels/vaddslow.sv-hosted.log
998113fa3c288147eda7f12cc3c3d20d2752ddd6c6167bfb5ee7c71f6844830c  release/kernels/wait.by_instr.json.gz
f513859ce06d5ae1206ecdcef97bf5236bea3a3c6f506759fb57902ef4e7ad01  release/kernels/wait.by_unit.json.gz
d1a91e37d844a768f422ab5ae368cb33def20e61fa665cddd9993e67a579b96e  release/kernels/wait.ccvtrace
c5d8d8a54d0d509013cb881a7bc188ee19ceb545f9d05b611a26549447d4da72  release/kernels/wait.log
3fb4eb45b20459da49a7b61badd9736ad5c948a186faa6a4413e33b9b3c781d5  release/kernels/wait.oracle.jsonl
dd04d86bad8e103e3f8ae39510b06212ad758fe125f6d53efd8071ba22cfbef9  release/kernels/wait.sv-hosted.log
3caf98193b08114672fda9d72de81720370a9ffa570586959d31e8462abb8360  release/kernels/waypred.by_instr.json.gz
c1cf8ee76febff572d2c624f00ca9cf0ae4a34e313e8cfb0b2708b5b176ba381  release/kernels/waypred.by_unit.json.gz
3ca6a5aadc03a8919041381dff5618af0a07e9d9fb01edd7b934fe4ed737eafc  release/kernels/waypred.ccvtrace
b364bca5506e86fbf4f4665de0adca086f665590b5905f2f5b0574da7570e111  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
77bf29a48e05be94741616aa97aa3234ed2dd316b639106bc8619498e2717499  release/kernels/waypred.sv-hosted.log
7139260627777c6aaa2aadf9cbbcfba4d475ab9ada9d2cd35cb8b8de17798b5b  release/kernels/winbank.by_instr.json.gz
c8e69458a55a66426b176b1fde927906fa62b2aa6d34ec09acc73a3413ced09d  release/kernels/winbank.by_unit.json.gz
608ebb0063c22e0992b3afedc16e51b8672e6ecce47df0d436789bf382b9ae1f  release/kernels/winbank.ccvtrace
02a0819a15d275fd56e1e33b9377b58998f490ae1de9840eb6d54d7f38e07159  release/kernels/winbank.log
1600732a337fda0f06a256df8e47a32dfc9319899010c6ad185483fb09ee309e  release/kernels/winbank.oracle.jsonl
5e57ea600dc19f1197c44ae3de9a55eb0da333cf5e600101869a79ed204df5ba  release/kernels/winbank.sv-hosted.log
bea0e2b458d3aba4a18d39fb6448b5d3d130b8b56158b0ad8af52be911c8306a  release/verify.log
8e9fe337d148c87988221bc367f18c87982f18a3aec8018ce33a2694cbcea9e4  release/wiring.txt
```
