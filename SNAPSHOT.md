# Snapshot snapshot-2026-12-20-352776b

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-b38c7f66-le34d0` at `352776bdef50eb158168d3c9fdc263befa638118`, and this branch is rebuilt from source by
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
| Source | `ccr-b38c7f66-le34d0` @ `352776bdef50eb158168d3c9fdc263befa638118` |
| Built | 2026-12-20 (UTC) |
| Gate | `tools/verify.sh`: PASS |
| Compiler snapshot | custom-cuda-complier `release` @ `f7c1a456cec7fae5f9845519a72faaa8b2aa0ffb` (source `fe6cd775aaa0f89ec557a52dc2d6348d0a5107f8`) |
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
| `atomhold` | `name=atomhold finished=1 cycles=3353 from_fetch=2281 retired=22 issue_groups=22 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `atomkill` | `name=atomkill finished=1 cycles=12553 from_fetch=11481 retired=1652 issue_groups=1652 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=52/70 violations=0` |
| `bankgrp` | `name=bankgrp finished=1 cycles=1309 from_fetch=237 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `banklose8` | `name=banklose8 finished=1 cycles=1391 from_fetch=319 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `barinitf` | `name=barinitf finished=1 cycles=1260 from_fetch=188 retired=5 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=37/70 violations=0` |
| `borrow` | `name=borrow finished=1 cycles=1272 from_fetch=200 retired=7 issue_groups=7 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/70 violations=0` |
| `brs` | `name=brs finished=1 cycles=1272 from_fetch=200 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `byp` | `name=byp finished=1 cycles=1303 from_fetch=231 retired=14 issue_groups=14 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `callret` | `name=callret finished=1 cycles=1455 from_fetch=383 retired=40 issue_groups=40 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=37/70 violations=0` |
| `cas` | `name=cas finished=1 cycles=8217 from_fetch=7145 retired=56 issue_groups=56 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `chains` | `name=chains finished=1 cycles=1269 from_fetch=197 retired=29 issue_groups=29 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/70 violations=0` |
| `coll` | `name=coll finished=1 cycles=1251 from_fetch=179 retired=24 issue_groups=24 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/70 violations=0` |
| `contend` | `name=contend finished=1 cycles=6723 from_fetch=5651 retired=7104 issue_groups=7104 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `div` | `name=div finished=1 cycles=2151 from_fetch=1079 retired=144 issue_groups=144 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `divchw` | `name=divchw finished=1 cycles=1286 from_fetch=214 retired=5 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=28/70 violations=0` |
| `divtail` | `name=divtail finished=1 cycles=1815 from_fetch=743 retired=96 issue_groups=96 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `divtail2` | `name=divtail2 finished=1 cycles=2691 from_fetch=1619 retired=366 issue_groups=366 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `fence` | `name=fence finished=1 cycles=1259 from_fetch=187 retired=7 issue_groups=7 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `gather` | `name=gather finished=1 cycles=1462 from_fetch=390 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `hit` | `name=hit finished=1 cycles=1414 from_fetch=342 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `lanectx` | `name=lanectx finished=1 cycles=1246 from_fetch=174 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/70 violations=0` |
| `lanectx2` | `name=lanectx2 finished=1 cycles=1373 from_fetch=301 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/70 violations=0` |
| `late` | `name=late finished=1 cycles=1364 from_fetch=292 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `ldpar` | `name=ldpar finished=1 cycles=1349 from_fetch=277 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `lnorm1` | `name=lnorm1 finished=1 cycles=3902 from_fetch=2830 retired=526 issue_groups=526 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=44/70 violations=0` |
| `localsp` | `name=localsp finished=1 cycles=1523 from_fetch=451 retired=40 issue_groups=40 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `loop` | `name=loop finished=1 cycles=4015 from_fetch=2943 retired=407 issue_groups=407 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `merge` | `name=merge finished=1 cycles=1244 from_fetch=172 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/70 violations=0` |
| `missrun` | `name=missrun finished=1 cycles=1306 from_fetch=234 retired=28 issue_groups=28 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `mload` | `name=mload finished=1 cycles=1296 from_fetch=224 retired=11 issue_groups=11 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `mlp` | `name=mlp finished=1 cycles=1311 from_fetch=239 retired=21 issue_groups=21 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `mwmiss` | `name=mwmiss finished=1 cycles=1691 from_fetch=619 retired=88 issue_groups=88 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `narrowadd` | `name=narrowadd finished=1 cycles=1410 from_fetch=338 retired=21 issue_groups=21 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `pgcross` | `name=pgcross finished=1 cycles=1357 from_fetch=285 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `pguard` | `name=pguard finished=1 cycles=1263 from_fetch=191 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/70 violations=0` |
| `plog` | `name=plog finished=1 cycles=1244 from_fetch=172 retired=11 issue_groups=11 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/70 violations=0` |
| `pmovdiv` | `name=pmovdiv finished=1 cycles=1277 from_fetch=205 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=28/70 violations=0` |
| `predkill` | `name=predkill finished=1 cycles=2423 from_fetch=1351 retired=23 issue_groups=24 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `predlane` | `name=predlane finished=1 cycles=2105 from_fetch=1033 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `predmerge` | `name=predmerge finished=1 cycles=2118 from_fetch=1046 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `predspill` | `name=predspill finished=1 cycles=2150 from_fetch=1078 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `predswap` | `name=predswap finished=1 cycles=2383 from_fetch=1311 retired=46 issue_groups=46 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `privwin` | `name=privwin finished=1 cycles=1373 from_fetch=301 retired=52 issue_groups=52 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `provswap` | `name=provswap finished=1 cycles=3264 from_fetch=2192 retired=978 issue_groups=978 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=53/70 violations=0` |
| `retmiss` | `name=retmiss finished=1 cycles=1387 from_fetch=315 retired=19 issue_groups=19 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `roconst` | `name=roconst finished=1 cycles=1251 from_fetch=179 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/70 violations=0` |
| `rogated` | `name=rogated finished=1 cycles=1271 from_fetch=199 retired=7 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/70 violations=0` |
| `rokill` | `name=rokill finished=1 cycles=1665 from_fetch=593 retired=41 issue_groups=4536 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/70 violations=0` |
| `rokilllane` | `name=rokilllane finished=1 cycles=2774 from_fetch=1702 retired=924 issue_groups=10674 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/70 violations=0` |
| `rolaunch` | `name=rolaunch finished=1 cycles=1249 from_fetch=177 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `rolimit` | `name=rolimit finished=1 cycles=1251 from_fetch=179 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/70 violations=0` |
| `roload` | `name=roload finished=1 cycles=1289 from_fetch=217 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `rope` | `name=rope finished=1 cycles=2031 from_fetch=959 retired=354 issue_groups=354 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `ropediv` | `name=ropediv finished=1 cycles=2210 from_fetch=1138 retired=203 issue_groups=203 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `sel` | `name=sel finished=1 cycles=1253 from_fetch=181 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/70 violations=0` |
| `sized` | `name=sized finished=1 cycles=2121 from_fetch=1049 retired=25 issue_groups=25 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `slotform` | `name=slotform finished=1 cycles=1603 from_fetch=531 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `spinwait` | `name=spinwait finished=1 cycles=3229 from_fetch=2157 retired=211 issue_groups=211 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `spmbank` | `name=spmbank finished=1 cycles=1359 from_fetch=287 retired=13 issue_groups=13 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/70 violations=0` |
| `spmlast` | `name=spmlast finished=1 cycles=1383 from_fetch=311 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/70 violations=0` |
| `spmrmw` | `name=spmrmw finished=1 cycles=1330 from_fetch=258 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `srd` | `name=srd finished=1 cycles=1246 from_fetch=174 retired=6 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/70 violations=0` |
| `stall` | `name=stall finished=1 cycles=1745 from_fetch=673 retired=116 issue_groups=116 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `stream` | `name=stream finished=1 cycles=4380 from_fetch=3308 retired=1776 issue_groups=1776 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=53/70 violations=0` |
| `swap` | `name=swap finished=1 cycles=2001 from_fetch=929 retired=174 issue_groups=174 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=52/70 violations=0` |
| `transp4` | `name=transp4 finished=1 cycles=2400 from_fetch=1328 retired=976 issue_groups=976 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=44/70 violations=0` |
| `unal` | `name=unal finished=1 cycles=1341 from_fetch=269 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `vadd` | `name=vadd finished=1 cycles=1361 from_fetch=289 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `vadd4` | `name=vadd4 finished=1 cycles=1751 from_fetch=679 retired=68 issue_groups=68 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `vadd6` | `name=vadd6 finished=1 cycles=2007 from_fetch=935 retired=102 issue_groups=102 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `vaddslow` | `name=vaddslow finished=1 cycles=1736 from_fetch=664 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `wait` | `name=wait finished=1 cycles=1305 from_fetch=233 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=37/70 violations=0` |
| `waypred` | `name=waypred finished=1 cycles=1416 from_fetch=344 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `winbank` | `name=winbank finished=1 cycles=1309 from_fetch=237 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |

## Manifest of release/

```
e8f59ec75986a0a1d0696f17aecb930d960853801ba15c8200673603ae36ae6f  release/kernels/addrhigh.by_instr.json.gz
e5b749c33658a5b1ca375c0217724c81a9f852fd98216e20e1492b3822f34944  release/kernels/addrhigh.by_unit.json.gz
e4e44449747c0bca2ecaf6312c43a40d69e87071e727f680caf8005c4596540a  release/kernels/addrhigh.ccvtrace
b2d7b8ab73dd43be59409e2642b1c51b56c28d9f1c67aa12cdc47f7f1a1233c4  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
22d3ca727a29e033e2cfc27b96019b884e15f56b9939ac51d89e9feafc196a2a  release/kernels/addrhigh.sv-hosted.log
4ebc70a1325793196abb144eea01bafd5e7e0341857e0abd996674ce27d65246  release/kernels/addrlimit.by_instr.json
2a476869e9792e7914628a61c85ae664fc3b02daa380574feba289673227b273  release/kernels/addrlimit.by_unit.json
fb824a52fbd5aa4063b869614d8ff2233c66493dad503588b8fa2db485ac8bd1  release/kernels/addrlimit.ccvtrace
a1c085585a6fc23b621acfa215fb3f345317356b2216ec8da1d062c02b26dbb4  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
9296f2e1b4aca49c3911501b904424d222cd91f422b3e8c23ffb93a7f9f4b42e  release/kernels/addrlimit.sv-hosted.log
accd2166fa17a782d26d713dfd5540597eab667e83b4ea8fc097dff3dd0fa662  release/kernels/addrneg.by_instr.json
bf52d66ed020f33bdd768085f7dace61dd692be39774208e65e7ae1e8b060a7e  release/kernels/addrneg.by_unit.json
5667b2aef3e294b8fc21ac746bca06e199ad0df0b64df01e638b8cc17467a836  release/kernels/addrneg.ccvtrace
1d459cf8a484124c18c4092eb2ff4d3215b7f4cd0451e146856329b5b6d9c951  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
532fc0288617ebd78b07bf4a5667fb31b3202c9f0c59ad7be6d2f1351cc1bd73  release/kernels/addrneg.sv-hosted.log
f8020d60bb1621457685d451b138f24e6b2f07bbf1aa82a179f34904b13ad7d5  release/kernels/atom.by_instr.json.gz
09576c479208ecdb946c81076e5b43a171cc2af656b6a46aea19b768c65e1fec  release/kernels/atom.by_unit.json.gz
73cb47ccebdcb62350bbc9d21bc6b726b89949b9214e090c397229702b521b6c  release/kernels/atom.ccvtrace.gz
b98c079d4029fbe964f008f5120e6601eff59b20665e8a819490c1d4e4fd366d  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
cc3d0603abb46f30149ebfb8f0ad708eb42aba1981d70bfa5a30e80d0571deaa  release/kernels/atom.sv-hosted.log
efef3c469b652322e0acc24db8d042b1fec3e1693110a377e2881ad95d5977f5  release/kernels/atomf.by_instr.json.gz
7d762db20bb5f258af8f960102f3f5f6e8bec9c0ced34bb52770d9b1f12f0cb6  release/kernels/atomf.by_unit.json.gz
2a835e5fe09412a08dd912f8b37875e45ee5be09c9e6db2b70ee3bef8a01c5ec  release/kernels/atomf.ccvtrace.gz
cd9b60fa4079ded766be44729831cbd440d455ea85bc61a13f2a5cb61e90f4a0  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
2c56e05b58d86ff3bdb32ded668853b0d5a1eef65d0a32b317be7671af015141  release/kernels/atomf.sv-hosted.log
c7e9c1d681c642020dff79aef9d279d23b1bf445819e5f03ec075b5a4ad9cc3a  release/kernels/atomhold.by_instr.json.gz
d6bbf6acd2bae654433ddc620bab432205464574397814387076d6a5a7e10f56  release/kernels/atomhold.by_unit.json.gz
2ca4b95168df80ea7746365e257ffd17fc01bae68bf8b10703db078011c9ca20  release/kernels/atomhold.ccvtrace.gz
1eec62518c6a6304b2afb23df094a0de7510c0d08607e8846dc442d150449447  release/kernels/atomhold.log
e6e55bb546b3d5c962af209523efaef5bba08f2ec62d4796630670677de643f2  release/kernels/atomhold.oracle.jsonl
ab2ef595bb5fc8be5b081dae5f044c735427b9142a813c18933db83fda2f1d0e  release/kernels/atomhold.sv-hosted.log
19dea434d4a48bd8fd94f363892a00f7a23f2a40f0b356482e1b321ddb552485  release/kernels/atomkill.by_instr.json.gz
d6585a027d0ec2a865211669b8167b95227d5514e7fe951eac7ca0a88a069afa  release/kernels/atomkill.by_unit.json.gz
38fadc5375c4fa658f4caa7ebcfb804d984fe52a18a6281275bb4db15d728c0f  release/kernels/atomkill.ccvtrace.gz
e8a77d4b695c658aef1d10138427772623560e3ce8ac8aeef99aa210e4711c61  release/kernels/atomkill.log
4e23d78a339c9cc325647c40cc6f76c349bab146e49a87a199de433129dcc2f5  release/kernels/atomkill.oracle.jsonl
7b6f3310de0d1a38f9f9fa8e0cc124274b7573bcbfc6cc1e8019d6c4f162b84b  release/kernels/atomkill.sv-hosted.log
d408012b2876ddc2671f612977c411bff94a7c10a6b63993325f2296e88ad28f  release/kernels/bankgrp.by_instr.json.gz
4efafce0dfeda7496ff22428ccea0a903da3f33b77383653920e52f6a213748d  release/kernels/bankgrp.by_unit.json.gz
c48034d404453128d019756649f7dedb94f9c588c6d32ce7173ea78d2b18f886  release/kernels/bankgrp.ccvtrace
18c850ba000f5ba4e9aa8d1c11e6d94fd23e3909bff012e5bafdc67aa96f30ea  release/kernels/bankgrp.log
8fb64f3fe0cc9d90baecbddc190be1e5b12cca6b3468157e98f2939eae74bb2b  release/kernels/bankgrp.oracle.jsonl
ec35fe95ecef7551d0d3b2f830254564a1aa225e352bf80d7be017b37d42d148  release/kernels/bankgrp.sv-hosted.log
ccbb49eba2f9836b91c1ed0786629236d06f2c06b16c1f3d1f2f6609249f7c99  release/kernels/banklose8.by_instr.json.gz
06441945c066517acfee678cf9d5af3bd70be544c31f7ca0a48f74f11f7e8217  release/kernels/banklose8.by_unit.json.gz
03e379233356b656f236c08fbcc0799890a627c656935abdfc2af1e10c095369  release/kernels/banklose8.ccvtrace
eee8be9849377f9affd4704c3ac38dea8b48fed367e408a43189983db5289d0f  release/kernels/banklose8.log
48097abc80fc9b5d8559ef3c4465c0bc58a7a5382e23734704942b2f10fa50c2  release/kernels/banklose8.oracle.jsonl
bf5d16b0da1eacb013be4db8778c3f4e252e7daf2608c0b74cd55f2b08ac5eb3  release/kernels/banklose8.sv-hosted.log
04c83fd58656dc261c3557af2a8f164a9606d69c121e4f33fbc1b185ef1aa544  release/kernels/barinitf.by_instr.json.gz
6ad446a6067f36057e9bd76a5b46f6d23c62656b10ab1f7161be5f6c978e336f  release/kernels/barinitf.by_unit.json.gz
440f6acf841d16d011212ea5df316eaf78befa655818f472662e99258c22ebed  release/kernels/barinitf.ccvtrace
56567e430a9df93001903fa438fbbcaf298b2523020d2308d746e5b77287b7e2  release/kernels/barinitf.log
5f5cdba696e0fe945ec31f47822000caa5506effcc2f1ed51730590feff67443  release/kernels/barinitf.oracle.jsonl
2fd30c450dd4303029c3b15545c45ec9a53322cdca3d6337e8c6898e716d427b  release/kernels/barinitf.sv-hosted.log
52eefaa39f1ee155a5693211ba763d811e9a589b9067cbf8cdf39e8127fd9d64  release/kernels/borrow.by_instr.json.gz
524a20513db91fa7d35013dfb3a93692b9e65a82663f81dc61e18b8051eec7b2  release/kernels/borrow.by_unit.json.gz
d1dd887c7f8903f4782d3a663265e8f37ecd4b156b6ad523a54be99769a0037f  release/kernels/borrow.ccvtrace
a8a96401d8a3b624bea33b2f6eeb23d51a88e20b2e73a5d791c88130b8bd5382  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
427d599c382a05cef588c3dadeb44c7db18be1683242989960366c7953deeb63  release/kernels/borrow.sv-hosted.log
fe67170307cdde13204f1e6bac8fcd55cd0ae003184e0ced6302479050a1a81b  release/kernels/brs.by_instr.json.gz
a2cf5fb1b0ed8ba8147464f8fc52bc28227c3349615704f77a25751b73265f15  release/kernels/brs.by_unit.json.gz
4e415852b988890ebd02f08f1917e6f5b5f5d3d1493c2f18831a4763f5c2afc1  release/kernels/brs.ccvtrace
251db1306cdefc4d0c4aeacc33ce28ce0171e270dc971aa0a2a6470e4168452c  release/kernels/brs.log
9d425d5a76ecfeb8b172df677e2611e8a1a02c02a8e658488f7c5ea0d29a7ada  release/kernels/brs.oracle.jsonl
5bf76783a9a8f1bd08998d2d1e49a507d6cfc455c42e4a1941bf946d24677fbe  release/kernels/brs.sv-hosted.log
28306580c28c6e5656ced0fac3944e7fdc19f2e55f93eb5d7058af227b67f5a3  release/kernels/byp.by_instr.json.gz
defe2f5c4c0786335eb481a44b86f2503db4ecb74e7c47fa45a67f93274baab7  release/kernels/byp.by_unit.json.gz
b2d456094024362c13b7180a3be3312d929bc73315905fec510f939ce1210210  release/kernels/byp.ccvtrace
982aed77352f6b4d501b3e3f6f49b51f79b6ccd06290feaaf1ed94ff851c89b1  release/kernels/byp.log
ab6cba767a11b6651c6e47041d142da3a4ad85d20f3e9377fc4cf03684cb4ddc  release/kernels/byp.oracle.jsonl
7606c006d014c409868d35712d48e2c2f32d7bd1f5c8a8df520a720782d354b9  release/kernels/byp.sv-hosted.log
8a79af203b9f8b8cf761c8248cdb23cd9ab3fba89cd0ae7aeb964336b694f933  release/kernels/callret.by_instr.json.gz
87bfe54152ad2211a06e9d24b8346f0d77bd1864c2019931b6724eb04c48477f  release/kernels/callret.by_unit.json.gz
891122a739531372d32f3294334ee8c65d790f38667967366904eee7d2ba4dd1  release/kernels/callret.ccvtrace
d7d9541f9da62c28499e271e830ab881f9a98ecb860f56cfd1db09c4aff73162  release/kernels/callret.log
4b46bcf44a1a0817c2f8c719f8655950fbdc2230ac468f9e4798d213e0d12324  release/kernels/callret.oracle.jsonl
7cdd00b060f466794ddc1528dbab9fbf7357741414cb95c5fa21964f924cd500  release/kernels/callret.sv-hosted.log
04812ac2303898173818c7a20ebaf607c83a96fed154ce011040678cc17375a1  release/kernels/cas.by_instr.json.gz
67fae3e83da3858a27c1bc85f70524a02e234a92ef610c6e786c91eb616901ce  release/kernels/cas.by_unit.json.gz
dbc96dda91f5fcab7ed4daf7181ceaaf59ea68c6c4fc45c017b8552f1ca2d93b  release/kernels/cas.ccvtrace.gz
aa6bf7eaa7578625045632b34aff384f79e87dc649c1c0d871085b887a57215b  release/kernels/cas.log
4ef826ab82fdbcb257af58875b44cb922407d28220104c5c1dc60f3e0d6014a0  release/kernels/cas.oracle.jsonl
6823d38a7f957d33cb17bad3a365bb3114a94812234fd1c02b3ccaf9947e40f3  release/kernels/cas.sv-hosted.log
b12ca96d43c8dfffe7d22491c30ad6b64739e830277281878bd8d60d41f70aaa  release/kernels/chains.by_instr.json.gz
b8bdfe9fc5428f0f3cf75d9cc3299aad63f626fd0e40e21471b036fb319fe0ae  release/kernels/chains.by_unit.json.gz
fe8dfd00e35e26cd70989d83e6a0ec4b8851b8c48c9589e8c9665e129ef4a8ac  release/kernels/chains.ccvtrace
759299305c0bb4c33a8c42ea5caa84183a91035efef1463d5e909f262ae2cef6  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
67dd631e20dcab2cc852b1639cf35189ac7d84c95e7cbf4635379951809dc3a0  release/kernels/chains.sv-hosted.log
df06b70e5de4807fb63aef7cca60ebffc3cee655e64ea65b95d1f6c54e057dbb  release/kernels/coll.by_instr.json.gz
6c85738393ee39af4228b2f1a528df09e9cc5359ab4973a6d94ddfea47f4f555  release/kernels/coll.by_unit.json.gz
62717d77d124a062352f3e2b0dd56fb763592c3851401937c63ac587a937fede  release/kernels/coll.ccvtrace
59a2b6f9ac26c7929236dacb20fcf2040e96ec7b3d4edb8db220cde9600bf9a2  release/kernels/coll.log
23e344f0dc1b5b2b9e85c1f1e3b34c626a621b1c9d5218ce7ab8f60b61b3dbca  release/kernels/coll.oracle.jsonl
5533df3990164e30343fabf71ba1cedb6487aa54543993d3acb278b453788069  release/kernels/coll.sv-hosted.log
5e690ba21998700fa5c83fa7902abca3020ff8d2b0344af6be49353bb613351f  release/kernels/contend.by_instr.json.gz
91d069a21f2f6a78d3fac230acd3555b84d3c7dd21e4c8f5fb561b7fa08cc0d5  release/kernels/contend.by_unit.json.gz
b0ad443cc38edd14f497acdbf9c85ec8d9722fd123280e321506cf74da84c8d3  release/kernels/contend.ccvtrace.gz
95f25d718b7e7eb1d048059754b4b08e506c16f51043b2e84ea2b57463188f39  release/kernels/contend.log
1c408e87e2385d070dea3f70482b6864ac1208d89b1d402556e8d2a6c1ca6319  release/kernels/contend.oracle.jsonl
3940d5517dbe36c25d905c400dc7921984b40f746e8ad952a7bda5c737375500  release/kernels/contend.sv-hosted.log
fc4cffa19c99cbb5f5d2188d3f8c417e0a20abd2cb6778675b74c1a0e247efc5  release/kernels/div.by_instr.json.gz
7c024f4596d9bed917c2f89a247b11dc9a935af263c01df4d44bcd6ec98bff1a  release/kernels/div.by_unit.json.gz
176d7d792be1cbf92cc4e5a600d7afa848414bed5e79663b161d08d0061f5e7e  release/kernels/div.ccvtrace.gz
73171d2210e9f805c6f9d74d5a41175e739de3a2b52e18d82d6a682bef4e01e8  release/kernels/div.log
cccf56cf4d6ce370ecdd4c3bde78b452e84061c767c64d45b7a63f495bc9be7b  release/kernels/div.oracle.jsonl
804b05ef68c9246209e90e005242deefd1981f93af591911d411932af84eab29  release/kernels/div.sv-hosted.log
f965585981e9ba69d7bdaa45d20aa99fb70ab36ca469631962e6445fcc74e9d0  release/kernels/divchw.by_instr.json.gz
6f575dbb59e861c4b08cbe3d6bc88bfd32d5420a71a9c6b9b9664c912f7f4864  release/kernels/divchw.by_unit.json.gz
0722e16f16d6088fe947caef91c0b06c63fc6fb94e6fca5e4d9b4618b30150f4  release/kernels/divchw.ccvtrace
f1e7e10e191a6587394e1dfac8f8270d4774b7bf783c3c5731ed0205ad67ff01  release/kernels/divchw.log
d83c050064d38536342d08ba639aa7126ca6c006ad04671a8a2f124f353f5fd2  release/kernels/divchw.oracle.jsonl
07d443bac909f1a0c8104d01a62e3c3a99948741b6b5f731b715e4b359dd5a90  release/kernels/divchw.sv-hosted.log
492365bbf858592e63dd31e46ba678d686c5b5ebc7fcc852ab901d824711b3f8  release/kernels/divtail.by_instr.json.gz
e6d52b8b48498f21294ce8cf5f2222900e971b54b434134f71e2022c0eda8088  release/kernels/divtail.by_unit.json.gz
fca4b392a60eb6ffd7fe1b8384f44167c6393c5d12b610eab49aa23f46007170  release/kernels/divtail.ccvtrace.gz
a89335fc02050616262d55303f33ce15f4adefc8b71e9e0c2d2707785e886d59  release/kernels/divtail.log
961bef320919bf98bf91a758691479124d7fd4e31c39a0a210356dccc4d3f2df  release/kernels/divtail.oracle.jsonl
653840d6bf6b8a03ac5ca553c0e178472f545d334210c6711ab53f9ee2cdbbaf  release/kernels/divtail.sv-hosted.log
0be9b4b5f8861ba006648029421761643fad77f387338b0b823ee38dead5ec96  release/kernels/divtail2.by_instr.json.gz
7ff4b7979a94f695f48681edd05e2227e998fb36fdd544172aadef572184a93b  release/kernels/divtail2.by_unit.json.gz
c399c0125444f7a4db16e8990bc1145257d24605249244a87537e73afb4882fc  release/kernels/divtail2.ccvtrace.gz
49a96eb045c7c89a4faf397098d121b32dfc97a8f866c1880a79224afc1f2cbd  release/kernels/divtail2.log
fb5d732fcb6cae18ac0d6db597a8a2ce050fb1278bf27e63c194d3dac957af28  release/kernels/divtail2.oracle.jsonl
cb5b89b9bf3fbc622ab3d5c2bf7800c399bf1503567105ac505967a25d5bf806  release/kernels/divtail2.sv-hosted.log
e663b0fad3ebbe6a160d7773296014916541e2643d570ebe1960d45607b3e877  release/kernels/fence.by_instr.json
5eaeb3603901731c11f2c65d72e13db3e16084542dfc64d531c43a45467bb291  release/kernels/fence.by_unit.json.gz
01d8ffe90f3cba7d3b7053eac31276f8d01692968b6f88981b8e07ad2b0b9c88  release/kernels/fence.ccvtrace
87328776407628d5434114d3a15f1c9ac5dc14b7facc724e2594d56b5ed4339f  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
092fd4f6ad0dc0515fd92907aa831006d1643009f7808bb0bec1530049f3319a  release/kernels/fence.sv-hosted.log
535410fa0cb40c4ffedbd4eadbb124032f5f940b17fe7b6077b3eab9c80fbdc6  release/kernels/gather.by_instr.json.gz
c430bccd8cd673853e2e359ba2d6dd75e5ef9b72978fe78386819b7551e7fb32  release/kernels/gather.by_unit.json.gz
8528760c6fbed65eaf48e2b081ce64531b28389d94ef075185e6201d81ecb732  release/kernels/gather.ccvtrace
fbaf2d781e91e0a481f2c27c65bb9967a1d0ed2f3259d9c1db3ab87f11f57e40  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
6aef489ff7cd25020de11d3e2f5ce2d8142845ef8b2628e24bfc745212316f9f  release/kernels/gather.sv-hosted.log
75c54b7b7faebde4ab22ff06a854f44504925b5fcad063ba0be5b48cc9be2a22  release/kernels/hit.by_instr.json.gz
473650eab1d8c56f40154385e0bf5b554ebb0c427a37173a085290f47de905ad  release/kernels/hit.by_unit.json.gz
6782a21ba8c6cde818d13dcb651465d5828033cd43162674f1bb0d4abcb61d79  release/kernels/hit.ccvtrace
c060022513db7b3c25640a985a95d438724222367027b6a31143a7404436daa6  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
36455474e2cb8ce87b4351624fc60bb62648c6c204e4c47cfd9301539c3d95e3  release/kernels/hit.sv-hosted.log
1c948e3b174ed656430aab94ec29d50004e9292e46f3dfe324891b90a3648f3f  release/kernels/lanectx.by_instr.json.gz
23ee947942ee464d6fc5b8786d107e8a497ca7a50091b058646025929af2ed18  release/kernels/lanectx.by_unit.json.gz
9d3e215c86806a91adc32155d553026628003c0266136c2f7890ebef77258d81  release/kernels/lanectx.ccvtrace
375c597b4eca0bbc789783a9c2cffeaf1c7de0c5b27170b406b103305d6a54cc  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
eb156ffc333b4ae6b20b9f9b6c5c7b3ed9c680b6a1ff3b9e0cd0bab0f986b960  release/kernels/lanectx.sv-hosted.log
425f8b5c1b7516bab7a88aced2b45c22182eab377821ce48a4f6a4691ff971ba  release/kernels/lanectx2.by_instr.json.gz
c6dcd53649b39a7da4158ecdf02e8c7122b3069fa6db0af179f595481345758c  release/kernels/lanectx2.by_unit.json.gz
34253bcfa55ece7ebb9b0c5d7613da346fe240431c5985d1de8d16fe8387c976  release/kernels/lanectx2.ccvtrace
c2f22a63dd6dd83e5b045136fd430ef1b181b535d7e54dcbcaff829d82f2de36  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
b5bed0f03084162625dbb3e57770388d0eb2073af180be7c0a23a4ee6a563a71  release/kernels/lanectx2.sv-hosted.log
782e4e14afc56a1cb581d4ea59eccb2fc0b539f48c92f28a5b8889f9888eeffa  release/kernels/late.by_instr.json.gz
01361032f991d2465c2611402428c77a26e9311a969a9df5901ff46867b44ca7  release/kernels/late.by_unit.json.gz
37855ef085081665fbf53667e7394d1390e378f940000d4a853a87324436c886  release/kernels/late.ccvtrace
69a161dd34c750786c33c23aed990fa71627219190c863881c8da7c33b796771  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
c3fcfd3873bdf8368e73f6a352acb224e28be2489c878b9a1ec914d01d3addb8  release/kernels/late.sv-hosted.log
0f0172b6d475309741d3ae767f724228cd2c24e1e8f5b4ca7873349737d68660  release/kernels/ldpar.by_instr.json.gz
f5131e5086bd7fe36ca0f95ded3603f4f7ed07bfffb2d968dfa34df3d28ffe66  release/kernels/ldpar.by_unit.json.gz
e6172d96255f3426f94e80a1ebb0a6648bf3a1c547dd089e98b7eaa45c12aeba  release/kernels/ldpar.ccvtrace
6f611e6ba03cec4136291619ef954ce71f2e181a8bb244deaaa85126a117468e  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
57ac3e4ef69b69f824dcaafb63e3097771679a3031176322d0d0799fa4018e66  release/kernels/ldpar.sv-hosted.log
61cf935dc366f31bdaea6237e5c6cce4c3975e9afd2dfaccb878db18b59ffb2a  release/kernels/lnorm1.by_instr.json.gz
727aa91be5b8228cae0ae8fca0410e082238366099dbd06e7f3374575f349635  release/kernels/lnorm1.by_unit.json.gz
6989478fcb78d54bce477847bece1e7d0ac1a237c55fc09ef26baa0911dad9a2  release/kernels/lnorm1.ccvtrace.gz
fa13db71ef53a8eee3c467b091add9fe54b2ae4f69de09d98567d331889198db  release/kernels/lnorm1.log
0560d358567beba7a91dc402d63be993d8e47b1fa6edda42bf6f0000f784c568  release/kernels/lnorm1.oracle.jsonl
dd1d1091e5fb9c85efd5bd9d5e59ad49aac00b9a13d7f7d308d4ac12b9a8eecd  release/kernels/lnorm1.sv-hosted.log
32670df3fcdda07dd0c56f793eea1de7fcfd84599dd05326cb8c53115ab27606  release/kernels/localsp.by_instr.json.gz
5941fdac8fc26c170313c4df4d7060dbe30f96345af6ca00bd28e3af59659334  release/kernels/localsp.by_unit.json.gz
3b54b548c9416fe0a33fc9bbc1b9e4fd11189bdf18e2341147b1ee80dc2969df  release/kernels/localsp.ccvtrace
a6ee7173245653069a491eee8e3faafd282610fa0edb029769537efbb24b610b  release/kernels/localsp.log
838201be0a5ffc6f0c09659108ae76cfa47abacb8808dd0e79d194089eb7fcae  release/kernels/localsp.oracle.jsonl
a1545582e3fd2fa9181dbffd28ebb2d1724be9fcac28e4bdb593826bb77924d4  release/kernels/localsp.sv-hosted.log
cb82ac564cd5db3663ea080b54b2ba8a66f1c72478c2f6c0a627b8aa6c1f07aa  release/kernels/loop.by_instr.json.gz
cf2aadf82160f9e84664ab546ba350bf8346114ac7ddba639213a5fca78c71ba  release/kernels/loop.by_unit.json.gz
abe42d6fb269a34c0b340d932c61b8170b6463b7a276596a4d61fee6bdc1671b  release/kernels/loop.ccvtrace.gz
62d5b549ba66285a79f86594fb7dd69fae3decca33f25d2419f62a704599360f  release/kernels/loop.log
f86c35c22ffc21c65b04e75943852ba71c33d450d97356282eb0ef950f91eafc  release/kernels/loop.oracle.jsonl
2ff34782775453d6c2983200d2ef88a10ecaa60a5d34c7a38464cb37896b8799  release/kernels/loop.sv-hosted.log
c066ee60a2e65cb733ba0f526244edaf9c1fd3810f8a80468d72a2a1d104f748  release/kernels/merge.by_instr.json.gz
e268eb57d47a84b22bdcde2788c85225ecf9f05f7d600fe3cf7987198952529d  release/kernels/merge.by_unit.json.gz
1fd3525e2faa4b02bd8a4880c18ff10425f41db22d11cf8a7664ea3c6d4f7943  release/kernels/merge.ccvtrace
7e3e5c5caa853fd7f25b3e6c0080913c254197a5dcf5c07e0293fee6b9aa3753  release/kernels/merge.log
66f129f485a925ea5e6a6623b04e6af664baaa3f1a55f1eaacd083f7f97fafda  release/kernels/merge.oracle.jsonl
68efd4bcf68aceef452dc8a66ba454009031a6de25d2922c1b01156943d69cc0  release/kernels/merge.sv-hosted.log
e686aab34292a6012ebb696972309c071a78db1dad79d3ced8201ead843827be  release/kernels/missrun.by_instr.json.gz
6790f52d1a2aec97bcce4586b332f55bf00167d6a7952f394353180843163ecd  release/kernels/missrun.by_unit.json.gz
3eac57e20530c6d42adc7ff0a209fe43d1afdb53174cac1c208ba12651f58922  release/kernels/missrun.ccvtrace
4cfff819b81bd98bbba8667b963f85c8b72fb1186070f65d4e442454c8a629af  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
b919054dba9cae75f4b6e7f530b2f4a3681a085b53a5967d82b69ac77bb7ae20  release/kernels/missrun.sv-hosted.log
b4f3ff1f23ceaeb16cf514c1a02c5053fe4541ea73825ce73aa7868da6322962  release/kernels/mload.by_instr.json.gz
ad5a4ddb2bee9a0f380728cfd93cd65af1ce24adc4872433f50ff1b5b1340766  release/kernels/mload.by_unit.json.gz
f9208d271d8bc6a2a949b496e6ab7b95b9a60c89c5de00f3133d76d03e370bf5  release/kernels/mload.ccvtrace
a7a378daff37a982dd368c9a7a702cd6a4ca0f003cb16d8407da73fd12e601d7  release/kernels/mload.log
753c81546125a3b84a418ce1ada245041566726ee3b41d35de4a0917df802071  release/kernels/mload.oracle.jsonl
4d8291297e00af3fd9a530d5285d8edd2a1c5b2b36dbe32a971bba44c7ba61a9  release/kernels/mload.sv-hosted.log
2855dca87d2b660a017b5d748c11f7bd6319f6c3c8539740f799ee3c7763708d  release/kernels/mlp.by_instr.json.gz
13b8da5ae6022a76eac687eefb709ec7bdcd42fafded9678cb112adfb40e35e3  release/kernels/mlp.by_unit.json.gz
7da9f193f6fe469c7c50ef84e04e29b0a41f9261de929a02dfab6aad6c7a95d5  release/kernels/mlp.ccvtrace
ea7cad2fe2328a0b9d56bfac2cc6b677d5c27e16896a7ffedc2c70ed9e2480dc  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
c793811e36656f5d91b83f3b0fcc5fdf9a06d12d9fdf6b5bf9fbc38a7521e11d  release/kernels/mlp.sv-hosted.log
10ea8bf3ef3c762587f682176816bcee24fd8819256aec13bc41707606c3f526  release/kernels/mwmiss.by_instr.json.gz
07e6a952348072d4e2d13a1664e9a5e46112ac74b2ad198a8c60c7fb23af9d0b  release/kernels/mwmiss.by_unit.json.gz
0af7e7e4d70d07b57db73c0d02d87941629dffb84fbf1b6e8af72fa442259712  release/kernels/mwmiss.ccvtrace.gz
67b63940e89f6f9453bce7ff0e04b8d9f3669c0591b88f3a8fd340935af51d34  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
daec04e5fb679d2ee4abd33fe5a4fc7cc00660868ae7283dd192582653324e58  release/kernels/mwmiss.sv-hosted.log
e44437dd36d7bc97169571c1d4f7f5bb5117b5891970a28bebd7e769dc65c5ed  release/kernels/narrowadd.by_instr.json.gz
16f9066e1f741757ec6e448b5d66a32fc5df14e7dcb2eda6a23e0b1c41c8d161  release/kernels/narrowadd.by_unit.json.gz
6d1ea14a3f9d2a8798f737c9995215b56bf24dc6ae8770a8fa4077c5a46335db  release/kernels/narrowadd.ccvtrace
dae3301ad0227267fa8cf3b7a66e0906e07c08d4033ff03ff13b21219fee2164  release/kernels/narrowadd.log
eab45f36b76a7cbfe2fa325023665b9e56d93b74cb1d04ac1bb1fc2b6a651ccd  release/kernels/narrowadd.oracle.jsonl
1819c85f00e55939576c5def6960b69cae86f110bbaec7361dc67ef45e0a9ca7  release/kernels/narrowadd.sv-hosted.log
cbc05f81eee193ac36bc29b5357392bea412960b2e0fffeb50df2ee421ee8c1a  release/kernels/pgcross.by_instr.json.gz
c1fd20543f67527d74b7f4661d1eaad13a4d13c44dff44423a22da214e146216  release/kernels/pgcross.by_unit.json.gz
9bad8821d7186b276da47831ae951e03014e2cd727611b0120748b8ccf885519  release/kernels/pgcross.ccvtrace
66a1208426bba37a284bf055549d94765052fa9f090261cd0aa83763d969d88f  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
f676d7f1763b3e13f1842573c20a77519927d6c6c81a3e54abec4581fea62f16  release/kernels/pgcross.sv-hosted.log
9db8311a684304ca0d719d705fc57a1ad857d08234f39585ca803793dc9c8c0b  release/kernels/pguard.by_instr.json.gz
ec7936004634e24a19bdcdd0cd1491a3c45a983c400cd31142957043fc9d0ba4  release/kernels/pguard.by_unit.json.gz
5584a15829f95d9de06eb01ebc10c976021d99e206b839470c916da6ea457d58  release/kernels/pguard.ccvtrace
b52bc48fcb73bb8bfb25682b48e18a6e682ed9877bb5f8a4e31027a26772da88  release/kernels/pguard.log
c65e71f082defade3ed0083a69280af1d14d0311a68bf55d8258dd31cad05810  release/kernels/pguard.oracle.jsonl
ba42dc85214b21b8fbb8473a6dba561bc4853e3fc46a7021c4223dc7e97a9bd2  release/kernels/pguard.sv-hosted.log
2d1caff26cd41c94ddde3999089ff9daf7333c500f709c852bb5d9ce220f5a58  release/kernels/plog.by_instr.json.gz
29d934441430a1cba2ddee70144b54c88bac4504d1d3b92bbad3d19387212e33  release/kernels/plog.by_unit.json.gz
5fb2be3458ed5330c43f25967b508e94236ff55aa95c0ad0e13e7ba75400050e  release/kernels/plog.ccvtrace
a0336b4157716f6bc63dc6e23f34a04c48b61946b383e26a9aa246a49603ff74  release/kernels/plog.log
16b55e1a7ecb24de50dfc324efc9bab38e2a10c4455436cd12558180cb100207  release/kernels/plog.oracle.jsonl
74057046b4c0f87ed82a06b4a4b7e2a19a7cfc7079b2307339b6cf288a284546  release/kernels/plog.sv-hosted.log
45eb4c52bc8b10012ec7496b4c2122557232644b412be27986cd4d36c01c1401  release/kernels/pmovdiv.by_instr.json.gz
61ef26a2e738b7687eed366a29c8632aaa3c8c68a35864ad0551f6190de48559  release/kernels/pmovdiv.by_unit.json.gz
a42b4202496a33a68c0588c967032ef9a02f6dd70f8b807b280a0af811b17189  release/kernels/pmovdiv.ccvtrace
b3e32eb3941afecf64354cf26720769e29907c00bd19f92e91160fe237ba716e  release/kernels/pmovdiv.log
ce496b9822eb17e0e0df743ba3185a7793f177e9a6f82f69e9704d50baba450b  release/kernels/pmovdiv.oracle.jsonl
dfc3f76323206ba9d1eb184b052e1753d7c084d48e08b38966964cb9c63715b0  release/kernels/pmovdiv.sv-hosted.log
4f91a101a760dcd63ba10c52cae5b84235c6d9a0049827b392353b3bfbb83040  release/kernels/predkill.by_instr.json.gz
8a06b733e1e7c133ae3f559d43592ce18fc41146731480168f289905555e8b6e  release/kernels/predkill.by_unit.json.gz
fc38bf5041de3f1a4a793426be8794ed988adebc904a76deed870657915873cd  release/kernels/predkill.ccvtrace
c4e38b05c369b66faf372469a5b2371a055e24e90d933e2a4fe548f1f48c12b7  release/kernels/predkill.log
7ae2a885ffdb4067c67e535cb29586e3ab01b6695107775c12a76494e703751e  release/kernels/predkill.oracle.jsonl
6f37f14d6e4126565c197443cdbdb1b6db71d0c9036454d8d566732cef6d4fe4  release/kernels/predkill.sv-hosted.log
c9c72d0e04054d19755ad0bf389bcc166d1ca303e4ee8138cddba8a8c4af317c  release/kernels/predlane.by_instr.json.gz
382966a58a53958dc99388e1f43011c0f15856b94c378ed0aa15a33c31f0504a  release/kernels/predlane.by_unit.json.gz
1bfe8c3375cde5d50d3f11f81b380f6839aed8a51f692682fd64387398946e7e  release/kernels/predlane.ccvtrace
34164225b7ace59f2cfef713d73a93efa7c60a438337282d5bcb3fc53a1aacc3  release/kernels/predlane.log
8b1aa202a6adeb206ac8a8de238ebd8af029e720ebacd0daf08ac16eb1e52e82  release/kernels/predlane.oracle.jsonl
f7f0e962570623b3dbdb320a9d3dfbc5a5cb52f13bf9ad77ad7e5f2d019caf18  release/kernels/predlane.sv-hosted.log
e3d2b440c93e16b58a852da32c2fed0a93727851df79536e60b9139ba12a8e29  release/kernels/predmerge.by_instr.json.gz
e0aff19edc33b1265c71385ff4f30e945e1ae209acb788c8ba504a62b768b53d  release/kernels/predmerge.by_unit.json.gz
06fdd1f3cf3b78561d58733bc8e202aa2d90794d2338c5dab911173831563ce9  release/kernels/predmerge.ccvtrace
65fb51321823cd18d6ac63e7e67466e6c747a4737ddda31fe3f51025ed001300  release/kernels/predmerge.log
a550c77ac6a5e2548a4651924c69dd02621f30e90258501780c6e9e5a506b6c2  release/kernels/predmerge.oracle.jsonl
ebd497876ee11fed9b2bc219dc59c742c6ec53f773ce47be7b8f8840440f7158  release/kernels/predmerge.sv-hosted.log
f13127a35e5cefe6b52441ef93bcfbe65d90232111ceb7b52abdc02f1c6e4877  release/kernels/predspill.by_instr.json.gz
e227c94c318655ad52b11f9d6007eff9cdd2e4a8157f91b45f1fc0d5905618a0  release/kernels/predspill.by_unit.json.gz
ed2dc5f2b15f00348474f564f819426dac3eb149823e1ecab59a853cefb6082a  release/kernels/predspill.ccvtrace
797edbc8bf7b53828ca7edfd2aa2477b52d30c230d3ef7d3a3fa6c8c058aa246  release/kernels/predspill.log
282ab9de66865a1b513e4e53f6c48f838b25191a8107ea454bc202c574e35bcc  release/kernels/predspill.oracle.jsonl
03a81112c552420b45a6fb586f2dd5a85ff33318adb146890a1555720a65fd11  release/kernels/predspill.sv-hosted.log
d1075b36806efa12117a49fbf478c6cdb279a6f8f9c3c136ccd9d99bc80d75ca  release/kernels/predswap.by_instr.json.gz
3e8b7753c831ca3bf643c86071cc20dfbb8e4ebcce45aaca6a5f9001683254f3  release/kernels/predswap.by_unit.json.gz
a3e4a6501eb69aa7cacd2bb40d563bb0b8026fbb7e886d7d86fb77d4d96433da  release/kernels/predswap.ccvtrace.gz
7a5c95bbaaa3ec013d32ac7ec68c12fd9b804429c1382f11d5cff033abcdfec0  release/kernels/predswap.log
268973fbcf8c00c3a13c271d5d08306d16899b2d4152a1cbce50f53fbb669e42  release/kernels/predswap.oracle.jsonl
c14e161c1815d579909d57298975901f6c0d0007a97086612d2e399ff3b5cfe6  release/kernels/predswap.sv-hosted.log
8ec5921c5665e4fdece593b74270d5da8500a3e88056714e75740b7e4124d612  release/kernels/privwin.by_instr.json.gz
438a4d0e393ca0dc070a63d9d3aca059b7449c6072aa2574cdf6c9b0de49244d  release/kernels/privwin.by_unit.json.gz
5d9ae06cca7602edcd7fd62a721d0e762b0de9de1737362ca8e9da090512b70b  release/kernels/privwin.ccvtrace.gz
ede0c98a80863c487135ac42fc8c890c0643907d5ed20a10ab28828b049df798  release/kernels/privwin.log
59cf1cd0f426d6d51359fe30956f329d533d217b412bb4c51ea024b7411c85a5  release/kernels/privwin.oracle.jsonl
b25b13d431fd414afe96063fa38ef70ee96dadbb552b6d056d329c5a59bb57a6  release/kernels/privwin.sv-hosted.log
757f8ae97c5cf7913a59a460f7b184e3f7a4f715c32303a10c49ce0c1c0de195  release/kernels/provswap.by_instr.json.gz
85fb16dc25fe22426b8aa5957e913ca830bd62e7e0581495fdb44be76b46fb65  release/kernels/provswap.by_unit.json.gz
1065cbd8790ad301b4978fa881b10006c029585f996bbf085fd47bd0f2a573f0  release/kernels/provswap.ccvtrace.gz
b966e7e11126730e4e623bef8275eba2493508838c85ee8d6ce33ad5fc4897e4  release/kernels/provswap.log
2af252524de533d7e9cbdc2dc97d3dcd36007de62448703ce3e55fbbe9323da8  release/kernels/provswap.oracle.jsonl
fdef69d449f5b257210a4807be567c52638f72b4388da523ec76a7eda18b6d1f  release/kernels/provswap.sv-hosted.log
2d1fd957704bc3403b064b26f0ea44b7a102e6bec43e29a482bcb20db74923c5  release/kernels/retmiss.by_instr.json.gz
d0f029370182a8f4a05d517e50103f4af88f99ce4631983523472723725eb528  release/kernels/retmiss.by_unit.json.gz
99059e49901926049681cd19809dbcf82ae3ec0627b2bc1446e14451db309aa4  release/kernels/retmiss.ccvtrace
6e5e5e94fd56bdc6ebac8751ac8c851c209708585dac98ad197819e2536c5cba  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
29a502cdea9f432106cd02fe5ee058b9d9eb0e0bf4ae30083f746f026cba09a2  release/kernels/retmiss.sv-hosted.log
d58149ccea6d6261659bce72c6285af14e13037fecffa4c856dc982f625eab9b  release/kernels/roconst.by_instr.json
59cb58f793809e8f9d697d319d0c00380b7d1c8362822b701a6c529639e726d9  release/kernels/roconst.by_unit.json
6cb725b09b05317a6fcc761ca5fa9ce195b8ca18ffb23872573525316e0d5a5d  release/kernels/roconst.ccvtrace
d7fe6e1dd7b2d6e6959abdb7b6700e15835fc8a2956f4794b6702ec0a9026317  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
02075d93f100bf0cd074baa1fe28b19a7f1cf48c8afb16b8e53b27326efabb77  release/kernels/roconst.sv-hosted.log
08a468c4151640f1bbe4a8b18146905615f0e9bc158d99b5e2e9ff1e76574048  release/kernels/rogated.by_instr.json
3d331780f66d4ddf3659a5ac7c8858e6fd4d7004bbb5f4d6c8713de8c9f5727a  release/kernels/rogated.by_unit.json.gz
1e5d0caceabbed4b991ae87209f0ff427a92c6bed83cd3309b33a4643556bab9  release/kernels/rogated.ccvtrace
f9a58b8aae92b4e8ce6838803140f1fcde9f443f773971de2ad1a33abfb0cfe4  release/kernels/rogated.log
365aec1aa6a3381a37b326531b56ee246af619ff97fb9647aec696ae5952f520  release/kernels/rogated.oracle.jsonl
f40e7af623a70b2c8b136f330ac702f4e2bd48052de68c03cfbd0ed67b9398f4  release/kernels/rogated.sv-hosted.log
d21f73aaf2744f16cf6dbef4071ac714baffb41baae8a6fc1cc938db42668a0c  release/kernels/rokill.by_instr.json.gz
c48c109a35ab361eea300fbe512e1f931032b91ad2a1bd03d13e71f7fd5dd265  release/kernels/rokill.by_unit.json.gz
ae3c2acc0c2e2000a1e44d0748b8342f4e6181941d8b0c20ec49644c2fcf453d  release/kernels/rokill.ccvtrace
fbfecd35f7a0a7fc9f9590934b317fc2ee3613498d83360a002fdf5c07697626  release/kernels/rokill.log
cd9755afb60af5956aef8b8bbbd89bcad40980c4c34dfc0e585a078b0e4c5a1e  release/kernels/rokill.oracle.jsonl
8d8fbfb568395f4d6696d82c2a7e01079a4e5b32c2cb23183fbfda3f6e248d48  release/kernels/rokill.sv-hosted.log
45a9992b7add455dbc2694284c1ba5863f640707c4d16344f0d490a21b412994  release/kernels/rokilllane.by_instr.json.gz
f21b245ac18f7bd7c784959e0bf499f75aa3e6089ca83005732e8621ed6f2c45  release/kernels/rokilllane.by_unit.json.gz
05667a644e7c1880dc8e52ba54aa4337de608cadc1d9c4138617b3098aea3c61  release/kernels/rokilllane.ccvtrace.gz
5f963269a3e9df51ecbcf11b3b677f735d31abac71cc1b34e51ebb97e027fe90  release/kernels/rokilllane.log
0f5b123f2cb79edc6cb6d524df96b7e0255959042f6db9de061feb7255acbd9c  release/kernels/rokilllane.oracle.jsonl
99071ca4a54f23cc33fccd535531cee85d8b5c2123b2d295bec9d406c2ed18f6  release/kernels/rokilllane.sv-hosted.log
349fc7b37b52b80d74861ceec1943a46458777ed7c0f9163c21c48dd3d90c2ed  release/kernels/rolaunch.by_instr.json
a95ccbd0b484f09122c2f2e30909d5e08416a36f326dfe6196fcb7b1ecc0cfba  release/kernels/rolaunch.by_unit.json
dcc8eb3df2cac329beb6ba6593794ba38185f5b72089a8c7e3c734424267166c  release/kernels/rolaunch.ccvtrace
8bf8370c58fed56bd27c509e136d768ad3cd432e831e0e76e2097de9596a29aa  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
04970fb06735bde5a645da56ad39abb0e98ae5fb574758d3c90d690173dab4a1  release/kernels/rolaunch.sv-hosted.log
d58149ccea6d6261659bce72c6285af14e13037fecffa4c856dc982f625eab9b  release/kernels/rolimit.by_instr.json
cf7ca91a312c6c194230e327c21c080be19ec2796661cfff259bd5fbaf8a6e2a  release/kernels/rolimit.by_unit.json
c580a0f3f41a6281faa14c85b552f19bbc559f9ce2dbfee3cfe276db20b93b12  release/kernels/rolimit.ccvtrace
1430e02a5cc4e0699299122a5b792b6d2f162824fc002749ed6cb225e4e6e0ed  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
4465d1fdfe0549f1c4fb9a59f0daeaa72dc3fe7628a0e76dca0cb5750ec66f9f  release/kernels/rolimit.sv-hosted.log
5092a92d2bb04357076dd5a9240ec4e29db9f6ec0e7a9454f4d41fd0fab743a2  release/kernels/roload.by_instr.json.gz
989c51325e3f0c6a2e3c42e7b85e2b2709e8101e460d89de570d9b356480e4db  release/kernels/roload.by_unit.json.gz
9762d3437a97d4c4e3eb8c93d02609c53bf762b94fec5f0d64bb2e8e8d7ab017  release/kernels/roload.ccvtrace
c499f515845e3d9aa333d8b9bfd5a83eb41121263d19ab0384a0f7282312d8d2  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
0e4f6a970c004be90086ad87f399dd773821a1f0d4160a32f28fc985ef8a18ef  release/kernels/roload.sv-hosted.log
7f9eaa968ba778079a49bd1767d1753dba31524492d2ec068bc03e29fe12df89  release/kernels/rope.by_instr.json.gz
b3a884c73a2485375c2ab65a8708394a35509f7203234442b4abeb76676ca041  release/kernels/rope.by_unit.json.gz
593c3d246a9ab7d241bf03f630b0b54cc8f879b137776aa7fe0cd47e0cc88ca0  release/kernels/rope.ccvtrace.gz
0bbcadecbf858aee9f4ccaa538271bdf9dba7d84459afa17526ef12396de950a  release/kernels/rope.log
fd37117c0d7db52680f58175fb2d4ed757fed09b6313dce0df75e481381a74e4  release/kernels/rope.oracle.jsonl
a23e1d8a35e867e4b8f30edc0063cdf6e8782845c8048249a7b525bee38edcc9  release/kernels/rope.sv-hosted.log
892c6039debd09814948d3072696fabbfda8488972013bc1a657521986eb6042  release/kernels/ropediv.by_instr.json.gz
37668230c18c0d3ee7377ff9d182420f0fb2105f3fa2fedd04b81ced94fffc67  release/kernels/ropediv.by_unit.json.gz
47f179d0b5dbafd1c1b9d670609ee7b278710210d22b7085b573d062dc413f9c  release/kernels/ropediv.ccvtrace.gz
33f04c9d3b4809eb51a4da91209ada8d3c731f5fc1ee694634900212957d9fd4  release/kernels/ropediv.log
9e08555a01962947245e28a40ea066a625505370dad7945a4433a5ed893b9f03  release/kernels/ropediv.oracle.jsonl
4270d0cf0c8ae1b7cc7aa8cd9409b68f3e34d3a6f603a4bc5e13c5b0689fc58e  release/kernels/ropediv.sv-hosted.log
8791f68ac21485483a5ac4c16c7c069e04319665e9b1e11b9028206de05d5e62  release/kernels/sel.by_instr.json.gz
47f96ea0ca8afefcd2150218c31adb224f8bf3db8a1c36acbce872949e860574  release/kernels/sel.by_unit.json.gz
df2f37397be1b7de629501fed61d2740aaf2c0cfc40ab62eecc13870ea7fce72  release/kernels/sel.ccvtrace
90d6eb8fb153a232fff74622f5252c5a224550104907349eeb465c1bd5a66a90  release/kernels/sel.log
8d76bd14cc86b3e6fc5ff338e0a63e58014c961bd71bb08407792d5151d0e41a  release/kernels/sel.oracle.jsonl
330751affa6e19f52ed6b5a0ec43046d81dbbf350e87235610a4786b818ddb92  release/kernels/sel.sv-hosted.log
e4d7fb5171caa78693e579e7b665862a89d3e1e325af32c676c88ac5e8b2ab98  release/kernels/sized.by_instr.json.gz
1e7f91dde6bc5414b9f586df52a9dd972388a6a20f2f06a917eeb317243b4c0a  release/kernels/sized.by_unit.json.gz
bcd7b558347b1feed417f1f030eefddcc50d268fa01a6d6d012606a01a540c24  release/kernels/sized.ccvtrace
0d5b5db0909b2e2d118c14d8074b27313b74696a81b0f4ecc36937243f27b4e7  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
60d7accd0bc9696a387c7e97cadde1dc32da7b8b1bc56d3cb42bc5d6893e76f3  release/kernels/sized.sv-hosted.log
9395b9355991251a12e84a24cf24a1fcf86d9195c8ba12907fcddb4960c77b17  release/kernels/slotform.by_instr.json.gz
4ac4dbf81c879620a4477a4973bca0542136456ac60479938e00802b50e731c2  release/kernels/slotform.by_unit.json.gz
36a3ada7c12b32f33658958c80f1a88caac274e542ce04b4c183db594090b638  release/kernels/slotform.ccvtrace
d79dc762db436ac0f3cd6cbb90d401b21ad84acb7bf54ad15eb30b237d7fe6b1  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
f15fa79f6da6b149cdbbf056fd5aa194e9c0e1e1b03dc5b286277553cee50bfc  release/kernels/slotform.sv-hosted.log
7c1434497bf025145a3eb0cee2445578b1688554a66558a6e7c2d40ec8adcd2c  release/kernels/spinwait.by_instr.json.gz
9a4b0e9b54985f32aab9a293c024c79e32ba67222a8d22825b69d3ccbcfcce49  release/kernels/spinwait.by_unit.json.gz
63037e426bbca164b8a0b86a0fff3c7a08ac58a6667a5043c118ff130050326f  release/kernels/spinwait.ccvtrace.gz
bacd095173f2bc72a75aa3b49064228590bf85de75e5fa54be2b68f54016278c  release/kernels/spinwait.log
a4e8c1343631f7c450b509f3c79a6434e7d25fef5196b72f0d8289c9915b70cd  release/kernels/spinwait.oracle.jsonl
57b1853c909a0ea4bb55607b539e0d045f57881966585a81ff4b7e33b2b2c28f  release/kernels/spinwait.sv-hosted.log
98eda3cd4fb2735a85a52a38dbda12106cca2656930ffef8547f47f23c3a19f8  release/kernels/spmbank.by_instr.json.gz
d2d768182a34aee6fde8224a239f09cb1541bd65f207a76d020cfed9512cfa5b  release/kernels/spmbank.by_unit.json.gz
eda26d2ed16219fcff8a7729f8f1172e482c6acb3b2a1a2a3803924ae3d4fa10  release/kernels/spmbank.ccvtrace
6561f5ae1a5cf3f0ac7ee5e42c9fa748ffed1f75caadfff1d4fe2e0e3468d778  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
599d65dab20cab4a2db79473fc9ab017f219065f0883c498db3af3cbc8ec26df  release/kernels/spmbank.sv-hosted.log
f07b2d4ebad7376ab27057206b989ff68ff9bccdda995b4b932b82367f6e0608  release/kernels/spmlast.by_instr.json.gz
c1b930fd27a284f788ebeb3d06da5c2ee5f65ac9c84d86f51d8eae03bf784501  release/kernels/spmlast.by_unit.json.gz
97c40e4e940d8f8841b2e59acd38e6f04ee271912e517a4cec8a402aee430751  release/kernels/spmlast.ccvtrace
1a7e331d3263db884819edf93b79aae1d8e8a2635c5802ac78766b7c05469c58  release/kernels/spmlast.log
058bd26df96d7abac4295d031ab57caba454dd288a7dc17e70f3a95259914bff  release/kernels/spmlast.oracle.jsonl
0318e39e9363b07a9b1e024dbf0d90b0a3202649f3f1563b52fc904829445b16  release/kernels/spmlast.sv-hosted.log
28fd85e27dd8a1ff59a0c8ad512868eafc5afea165c162584601235fdf37cc8c  release/kernels/spmrmw.by_instr.json.gz
4072b4ab54fd4d852dcd4990bc44e0f30e0c72d5dcf9c8ea63ab450330bf96bb  release/kernels/spmrmw.by_unit.json.gz
15b3a9769ccd7268fe4615cc6b036db010af97dd79f2e4567912e66879358c83  release/kernels/spmrmw.ccvtrace
5b51ab2bc47a066578fc803d850c3ac3318c2c3c7fa051c64773da1b85f78378  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
7547252ae9dea4b5ee21f70aa86a8e0be0d0b62db1e419089c1c9411c6267f1f  release/kernels/spmrmw.sv-hosted.log
0b797e9096f85f7333018dad5bbc3900edc967599bb9ac8a9324e99ea720dfd7  release/kernels/srd.by_instr.json.gz
4acae16e675841be22a679e74206303f201e7ed3089c143f5be2be1910338948  release/kernels/srd.by_unit.json.gz
6d30094404c8c8f54848ac45e42b7b7f33b8a613ba7a6e9fbc3fa8d6c9083dd4  release/kernels/srd.ccvtrace
2ce60bedecebb2acc1b378ac1ef31754ee88827787cfa72dd014ab4cdeb1fc18  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
320daff444c84568fde67974aec8ec4db5e18112dbdf1f94ceab764725b559d8  release/kernels/srd.sv-hosted.log
631f4a6485cbc22216a39693cf1048330142caf85112d014f9ea22a3efb6ae49  release/kernels/stall.by_instr.json.gz
cac571196027cd0bee016afdb9403df126185b0ce9fbcb2ac5c1857a3e083178  release/kernels/stall.by_unit.json.gz
3af2b75af9eda5e963ceebe383a23d687d309655b1d5cd18ba6284ccebaa7723  release/kernels/stall.ccvtrace.gz
873cd3d47e8c8fb50f661450116132f89650b2399c0eeff2a0237ab2528e571e  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
a45df84a6e0c489541bc409c98bda28a8e25d1563f6058eded4b2a012543e7b5  release/kernels/stall.sv-hosted.log
527d17133db6c5a931e379b084d9563d41ccb0d2b229307f624f50adf0d04063  release/kernels/stream.by_instr.json.gz
2f301a6c5599fbcc8bdd971e7d1e5a5fb5b0d399fc0d59278645f402baa689ef  release/kernels/stream.by_unit.json.gz
a0ba377edc6945dee36541111c4d2372f4fdfc5ab00348a57bf36fbd1e35427e  release/kernels/stream.ccvtrace.gz
88b891d5d315eff555a7b738171536299420e8c5d1d46db4b28d526e1b2d272e  release/kernels/stream.log
31af2c4e900cc0df12c369f823ae480de720af6db472cfb287b2a361813e73b0  release/kernels/stream.oracle.jsonl
d9daafdd165981b0f429540ae1f893f0649c9d24a4311117bc0508861af2a8e9  release/kernels/stream.sv-hosted.log
234f48eef2428fa8daa1b4abdb0f09ba44e42bd838b65fa52a4471d41b1edfb6  release/kernels/swap.by_instr.json.gz
3ed1bb3183aee185ab13ef86d505b700ff0269316c5ea27e629b9d701d3d6c5f  release/kernels/swap.by_unit.json.gz
406b578748f85514ed1f069a176f416c102235d5feb51e4aebd9c90c8d3ad77b  release/kernels/swap.ccvtrace.gz
9e02256e2b05224e6db9bbaa8c6098674d7bfb3d7047e0be866d72ca2926c458  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
f937d9c7c7aafcbfee2b9bb61ae761d09d3d783d18b00b20009e8a795cdf83cb  release/kernels/swap.sv-hosted.log
a43e2d011b25e0a753e79166c0e2b25e372091e862952e0dbfb7a4b71947f3af  release/kernels/transp4.by_instr.json.gz
5f070fdccc0867b40bd275d3537bf9a8bbb030a6f06e1133a811515c99c3de27  release/kernels/transp4.by_unit.json.gz
5e26e21cf50a4917efbcf2b9b029deff4cc99235fdb1d16d8ad1468c0361edcd  release/kernels/transp4.ccvtrace.gz
d343706d421ef96d898717a307642794a5fda2116e1feefaf301f07f0d40435a  release/kernels/transp4.log
58caf35f540e60980ffbaf3aff4d563a22d5ac1996bb9e1e1c3ed31b2182e4e2  release/kernels/transp4.oracle.jsonl
78c062021abcd55a43fa4903788d700f8d81bd905e3cb1df4e33f26e50b7a520  release/kernels/transp4.sv-hosted.log
5fdfbba810dadbb5c52ee04d925a88ad11103a3966a1bf3a53eea8806cb73fbe  release/kernels/unal.by_instr.json.gz
e97d04a7df8244575b0a290f302b0b36a22cc4e0c3f347037527fff966de677b  release/kernels/unal.by_unit.json.gz
00889fcc168907437600f542b6a361c07512e9684c8b48cb1e9081a88ad8a791  release/kernels/unal.ccvtrace
107ca34a996a5a8ca1ec17ca73518026578218362c0e5d35ded9352d9aadd7e9  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
159baa3b81551adcce5cf648acd45f2cc2c8c55aca268b8baeb89573b121d8bf  release/kernels/unal.sv-hosted.log
d0ba4f39d5c603ec5560a2b6cd7525a48fa46e7d1d73c6d0eb8aed43e37aef0b  release/kernels/vadd.by_instr.json.gz
83461202bd738d26a896c83b3f5a598bb9c9356ddf583dd8cacf9ac97ce8f753  release/kernels/vadd.by_unit.json.gz
7441ab4335a62bece3b63e53d37924835e8f42e5d1ebb9c9cacc5b7d89b8f6f0  release/kernels/vadd.ccvtrace
ed8337ca31dde449a5bc0119e917f548deb8dc4c12c58bc8bfa518f9aabe121c  release/kernels/vadd.log
b67b9b431fe032c9ed092afec7d67e4d86efb96acde6774d34c417b6afbf5cb0  release/kernels/vadd.oracle.jsonl
d6afcb0b8320a47825bc916d644a4ca145a21edecc4658c7b368488b74621347  release/kernels/vadd.sv-hosted.log
95b7567585c4c7d908a6d04ba6186e4efef24c32ebd38566fef7d48b73d2e08a  release/kernels/vadd4.by_instr.json.gz
5e3b020db642cf83665f592dfa2aa74d125daa3278c2d0e907dd1fa9873fd9b8  release/kernels/vadd4.by_unit.json.gz
6494d6f71869d1f88a3d8d52f0d031ebb8a1ab7d2d6521fae37f459a897c383c  release/kernels/vadd4.ccvtrace.gz
ae76ee9eaf77cc16bdb68db79d39881d0897b04a1da9ec6ade0657efc55130b2  release/kernels/vadd4.log
73cdf830d3be4018e9d8c7312116a23ceca29bc2927a45d2ce7a7a84f924c021  release/kernels/vadd4.oracle.jsonl
186ac26261608f427ba5cfd9e05138a9dddd2125de3969492a7198dbc3da57bf  release/kernels/vadd4.sv-hosted.log
92933822efebfc23fc11770491c2ab81003ee7dd189d91e6371413abb7ed59ca  release/kernels/vadd6.by_instr.json.gz
c96b0d469f7af0f3380c4a5e7e41bb3953dd95eb808a24b8167954ccc2901605  release/kernels/vadd6.by_unit.json.gz
8eca0af6baa48e52701c8a27b6cc8429b16c001ccebbf4ecc21fd3aaab976b44  release/kernels/vadd6.ccvtrace.gz
6f4fbd4a6304e184bf75da61f4723bbb49dc8f5e3de7633ccb6cecca6ce2dccb  release/kernels/vadd6.log
64e7c524d291900dc9d184ffbd28250dea9d7bea0b08879d2da5afd08d8a4a8c  release/kernels/vadd6.oracle.jsonl
6a1e5476b9b289e9f7361b689d0a2ca719f1b95738560945bc3da3847f3261ee  release/kernels/vadd6.sv-hosted.log
f0c71cc60ab1005c9e319885187fd41a35481a1b6b982b7976b94ea81cf6e21d  release/kernels/vaddslow.by_instr.json.gz
cf6c80412536637213d65dee84d0ef4c4bc741457bfb2cc2ee44e9525ef284be  release/kernels/vaddslow.by_unit.json.gz
a7ab49e281cdb3ff07197a974be9f53eefe23dac9567f5f8f807700a9aa09fdf  release/kernels/vaddslow.ccvtrace
72f48c2fac364bbcecf359c352e59e9a29c4644785eeb9a48e2d5dec568e650a  release/kernels/vaddslow.log
b2f1c0dd58ee467148527b435eeb60f7f4608395d76a594b56c0c4170fb39b47  release/kernels/vaddslow.oracle.jsonl
fccb3ac390fe0bd37f957a2a0f3f05f43189784ccd9d694c3e2e9421e7178e1c  release/kernels/vaddslow.sv-hosted.log
74a8bde2b3e6484ae8c3709f9d763b46859674fbda227e3921a1dff91e8b1035  release/kernels/wait.by_instr.json.gz
ec2bc4d6e4526ecea4f5fb28f71fbf4ae0e9ca2837c710c4e27dae99bc18e4bf  release/kernels/wait.by_unit.json.gz
2f577c384c6c998f4abcc08718c53aa2a04471e1bfec8753ca65397c276239a9  release/kernels/wait.ccvtrace
a4b541787f89984859702ef435c50b6e83c639eb12de84b361c157ad90a53f9e  release/kernels/wait.log
3fb4eb45b20459da49a7b61badd9736ad5c948a186faa6a4413e33b9b3c781d5  release/kernels/wait.oracle.jsonl
0fc8f12cf20d57b6d52f7b42da7dafa445c23da86dc4666ff21bda1cd3813556  release/kernels/wait.sv-hosted.log
b5efdf0f2cea0f56e8de3d860484bfc123c6c7bbfdc473b629a5e9715b6aae9d  release/kernels/waypred.by_instr.json.gz
d2e016743db45b6a4c9f0a1a782fcb624dacc215c8069be09e6f3a7f7489aefb  release/kernels/waypred.by_unit.json.gz
f5a6427c6394f37612d37a4f9bd4c690746f13fe899bfabc287823dfae4a0e5a  release/kernels/waypred.ccvtrace
777ec4abec2069c99094b44deb2b3845c4765540fdbc48c0bc279fbf0adcc883  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
55e29bba8311093362179e83e578cf24af29e969e2dfe1e0e9d396f000eeb7d8  release/kernels/waypred.sv-hosted.log
37b90336d3c1c8639ec75f89877f0db1b3ad8e50e15504c5bd1cb2fc8bd81597  release/kernels/winbank.by_instr.json.gz
74d6f4c0df51b212807a82b79b264d6ab1294d13ff8edc0330c90ac23c818f1e  release/kernels/winbank.by_unit.json.gz
ed17277a04b1eb4120d82fd78e15c1f0af2e1f1a32965f57e3cfd8bddc0ee699  release/kernels/winbank.ccvtrace
02eca97d1bb54b95974ffe52ab6c1e5746b4edde5d81980f6a36458866d136f7  release/kernels/winbank.log
1600732a337fda0f06a256df8e47a32dfc9319899010c6ad185483fb09ee309e  release/kernels/winbank.oracle.jsonl
539a76266f57314c8bc94927fd6b18f101cc66b2cb9172e7f6feaa48a1533abe  release/kernels/winbank.sv-hosted.log
545aa29e9fa1b6aa0b1b80cabdcfe97aef084fd6907908a3dd937901c15c984a  release/verify.log
8e9fe337d148c87988221bc367f18c87982f18a3aec8018ce33a2694cbcea9e4  release/wiring.txt
```
