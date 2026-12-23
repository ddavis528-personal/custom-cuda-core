# Snapshot snapshot-2026-12-23-874a769

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-b38c7f66-le34d0` at `874a769e391285d0b469393d89afdf399658f89e`, and this branch is rebuilt from source by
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
| Source | `ccr-b38c7f66-le34d0` @ `874a769e391285d0b469393d89afdf399658f89e` |
| Built | 2026-12-23 (UTC) |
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
| `atomhold` | `name=atomhold finished=1 cycles=3353 from_fetch=2281 retired=22 issue_groups=22 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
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
| `contend` | `name=contend finished=1 cycles=6723 from_fetch=5651 retired=7104 issue_groups=7104 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `div` | `name=div finished=1 cycles=2151 from_fetch=1079 retired=144 issue_groups=144 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `divchw` | `name=divchw finished=1 cycles=1290 from_fetch=218 retired=5 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=28/70 violations=0` |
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
| `localsp` | `name=localsp finished=1 cycles=1524 from_fetch=452 retired=40 issue_groups=40 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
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
| `spmrmw` | `name=spmrmw finished=1 cycles=1334 from_fetch=262 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `srd` | `name=srd finished=1 cycles=1246 from_fetch=174 retired=6 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/70 violations=0` |
| `stall` | `name=stall finished=1 cycles=1745 from_fetch=673 retired=116 issue_groups=116 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `stream` | `name=stream finished=1 cycles=4380 from_fetch=3308 retired=1776 issue_groups=1776 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=53/70 violations=0` |
| `swap` | `name=swap finished=1 cycles=2001 from_fetch=929 retired=174 issue_groups=174 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=52/70 violations=0` |
| `transp4` | `name=transp4 finished=1 cycles=2403 from_fetch=1331 retired=976 issue_groups=976 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=44/70 violations=0` |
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
0753d9244d4fdb344979ca632fa4b3f80db94efaf2d67c73103966c7a6e05852  release/kernels/addrhigh.by_instr.json.gz
de8ee8580cd6077f9d3a8c2db172cdc6b5790445419b274bb38c196336aa2158  release/kernels/addrhigh.by_unit.json.gz
e4e44449747c0bca2ecaf6312c43a40d69e87071e727f680caf8005c4596540a  release/kernels/addrhigh.ccvtrace
9c24511c722dba78cc745b22f77583b3c1c87ea6adb50f2022034a6640caaebc  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
9b0b479513be0e186e2b8268395870435b9e5b50f5f8a55906100ebda1f89c77  release/kernels/addrhigh.sv-hosted.log
d00c789f04d0125f471d22f653725d057d3368653291c4eb5cee43b9465b3099  release/kernels/addrlimit.by_instr.json
cc874a5407a6d126674b173fded2184249e13f7216706c284e4cd44c6e6eb00e  release/kernels/addrlimit.by_unit.json
a55c5bb8864d10ecad85eaf4bd6e0bf960a4c7197df13a97f357d3cd841ea524  release/kernels/addrlimit.ccvtrace
bac9d8d138d2d4047621666e3acdedfabe069ef5e7b9912c81559e99dc147afa  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
7e9159d158dcef413500039e3e0bdb0342b0efc52105bddaf649b8a3133d262b  release/kernels/addrlimit.sv-hosted.log
d1324a8a0f212292d6234d4a6b8951995d3242b98d5b920d7039b629d37bac0a  release/kernels/addrneg.by_instr.json
8fe05b2dd05cbd69d7440995f3712579855d01cbd7ec944c82feeea568841811  release/kernels/addrneg.by_unit.json
97eaf90b50462c445c2db086ff57d2f6e715b0d129a86b3d308b400f8fb924a9  release/kernels/addrneg.ccvtrace
21b11a824849b74fc89484bb5768a1a567fd96409fb5fe344c37be0d49d0eb2d  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
824355a3321e9ce2c3b0563d55dbc5abefab09975c88b2172c7a96206f0a54cb  release/kernels/addrneg.sv-hosted.log
67c0156f4d0c9062c4e8104737f9f140818475aa015dd6f296e37ad628616b9a  release/kernels/atom.by_instr.json.gz
bf23785ea67e661b50cda857c67dd0174056f7d717f399184ecf515d7a844e55  release/kernels/atom.by_unit.json.gz
2ebffd91da32bfd4190fc6aacf77c04392336e5fe135c11a10c4d0c8dd7963c7  release/kernels/atom.ccvtrace.gz
e53bfc0ae9f22ebfdba936cd814a0be461ee347e5afe7f99f4bf2eb95bf2cb45  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
b684bd7427bf09d69d94a23ab57d99a2b02f052307d7f0dcddc06098ff2caf98  release/kernels/atom.sv-hosted.log
4007615be50f249ff72825db2a6a25e9a3f02ec0b1a5a9cb7819080f23e989f6  release/kernels/atomf.by_instr.json.gz
d70078605bee5f38ba172a748dc627d37463c1e17d799f5666e48cc2290af6ee  release/kernels/atomf.by_unit.json.gz
a0177a2b03e68f2ac45d93dc8fbf05dc49526d918bf3a1fbec0ce7cb6622a378  release/kernels/atomf.ccvtrace.gz
3ad70f052912215ffb37d401d3d0364118167f98a84278dfb85afcc8441753ff  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
02ea925a0a544019e25f5add240ce61aed8906008473d7a6240920958fb033b7  release/kernels/atomf.sv-hosted.log
9c7aec0a236fb2d1d4e1cf0cca166ab52ac51e774cfb75b667fed58811c53e0f  release/kernels/atomhold.by_instr.json.gz
53a0b66f092ec06cfe6e82c385b1b8dcf73a57f35a32c87bd3f95a4132c339fb  release/kernels/atomhold.by_unit.json.gz
5e651ad2fd856b8218dc1115e21b15940de31463a6f9cfe9984bf5dc3ceed5d3  release/kernels/atomhold.ccvtrace.gz
d3b3abb07ae31f5f1cc035d625cbaa3df0ef8db4ee6bf64be28e51abd05b3157  release/kernels/atomhold.log
e6e55bb546b3d5c962af209523efaef5bba08f2ec62d4796630670677de643f2  release/kernels/atomhold.oracle.jsonl
fe82cc01c6e7f2993a16a959620ac1977db39d7640911dbb98120fadbc246f0d  release/kernels/atomhold.sv-hosted.log
e5c9e1000c6138d7bec42ae714f0d2621088af99ecf9d8c0dde4449993ee325c  release/kernels/atomkill.by_instr.json.gz
8060ab209b00e12baf88a52ef323ad8e97a215296b2e66ef5aba2d43d12713e0  release/kernels/atomkill.by_unit.json.gz
17503b4af8f6fd90f446cb5d97eba7073b24bef7a1f37e3ca71110ec9c002212  release/kernels/atomkill.ccvtrace.gz
baf6ee23b1e51bd92559828e1223df662dc3dcbb93c37c52133792765309ae69  release/kernels/atomkill.log
4e23d78a339c9cc325647c40cc6f76c349bab146e49a87a199de433129dcc2f5  release/kernels/atomkill.oracle.jsonl
f985465291156c225403549efec832ae650ca0b755da5ed893290eff1fcd7cc9  release/kernels/atomkill.sv-hosted.log
9116fcf8d67cf9f9e3df50a9ea9b0630dd4c618fb96b1808f7365df980284bc2  release/kernels/bankgrp.by_instr.json.gz
c505c3865319065f081095bcc75654d06c27c76ce4b38b0f94facb38cc250d0b  release/kernels/bankgrp.by_unit.json.gz
f75d68984b49f6d11934c29392e0354e5163d171d5a345f46120f20899a1ddcf  release/kernels/bankgrp.ccvtrace
06ac235b8a66825c70e96004bfff395f0118437b8ec8a5d31d40c594a5ddcf91  release/kernels/bankgrp.log
8fb64f3fe0cc9d90baecbddc190be1e5b12cca6b3468157e98f2939eae74bb2b  release/kernels/bankgrp.oracle.jsonl
dbcf93d14f93761d0efe7742800435723c7276ab1dff41e5ecdd736fb24c23a1  release/kernels/bankgrp.sv-hosted.log
12dc4aba03809bca959fe15b88dd3758a3505e82a8eb6c96640e29183a6bbd46  release/kernels/banklose8.by_instr.json.gz
49740d76cf1c69fdbbfab434614ed9b599eab77e896f400edfd379e787fb8db3  release/kernels/banklose8.by_unit.json.gz
111d86a9c3cdcd5a042b953814b7e58d9b6df05e2951cfa1e5a5d8a734e6364b  release/kernels/banklose8.ccvtrace
5665ba8d469de48da04c361a095029d23884257f3c7d410d815463bdf6603d02  release/kernels/banklose8.log
48097abc80fc9b5d8559ef3c4465c0bc58a7a5382e23734704942b2f10fa50c2  release/kernels/banklose8.oracle.jsonl
f9dab571cece7abd0d092c2bb7da2d5d746781d57b444b61a6fb71745375a66e  release/kernels/banklose8.sv-hosted.log
248cb258d6a3ebcaad71410ec08b3a68c566ef420f34ed896645a64e70e886e3  release/kernels/barinitf.by_instr.json.gz
7c24706bda1667bb8e0f4bc0ae4a634a7bcc7ebdac0fe2294ebd92e0a4215297  release/kernels/barinitf.by_unit.json.gz
79cd53529b5b661f56c08e0073a8882703378e1fe0f32b843772df8c8cde75d1  release/kernels/barinitf.ccvtrace
611195f8e38591c3d6ae9b93293925b187a5d4c3080c6f4e761fdc0821dec99d  release/kernels/barinitf.log
5f5cdba696e0fe945ec31f47822000caa5506effcc2f1ed51730590feff67443  release/kernels/barinitf.oracle.jsonl
ec05515d06a55c35e2c5bc996ea57432886442a4964b1cd541964706803735d0  release/kernels/barinitf.sv-hosted.log
306866d7dd699104bde08bf0ebff7a0f0404f9d1c8699305d4c9aaef76d082a9  release/kernels/borrow.by_instr.json.gz
8dd926092e941b24b876c1604ab6079543a706d6512ceb9818811174fcc8d621  release/kernels/borrow.by_unit.json.gz
2d0551815c566acd86be21f8bae5393ead38f86f1e52bb96091346381d693271  release/kernels/borrow.ccvtrace
acdf7a2d8b13a647aded264cf9e265e6df6da67d8b2553a47bb509d080d80071  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
27630a83943eb25a4952001a7da776fff12734e101accb8ac39b1f0fb19262a1  release/kernels/borrow.sv-hosted.log
d12eb59b0c2ba64f0cec31a317f9cb37a66096c8b18dc0e53d4ac87bc8d5011e  release/kernels/brs.by_instr.json.gz
4c8d4a97923daf9177e8e7405fcfd66b1c519fb28bcaa1eb03780bc21fd3655a  release/kernels/brs.by_unit.json.gz
4e415852b988890ebd02f08f1917e6f5b5f5d3d1493c2f18831a4763f5c2afc1  release/kernels/brs.ccvtrace
7c7351c3e2f650ed5931ca4e575e8e8e3d9c1c2b93344f5f831977bafca27b47  release/kernels/brs.log
9d425d5a76ecfeb8b172df677e2611e8a1a02c02a8e658488f7c5ea0d29a7ada  release/kernels/brs.oracle.jsonl
2848e17991250dee04b1a4f2d0a4c7d66f3e96e8c20a99e1a3439294307ff664  release/kernels/brs.sv-hosted.log
218d958b117d3e338109f90da22c50fc3cee1b0d46b5fb9988085009c7404446  release/kernels/byp.by_instr.json.gz
fbb7c177c6a566c10d9d0a2697967c612fba49a37acb40b5753c10acb6de60bd  release/kernels/byp.by_unit.json.gz
ba9844736bbd281e33ba6a55f05e99322afecb08b2eb2ca213660a285d8f4f45  release/kernels/byp.ccvtrace
5d37174f9de9e7a1c1bf4b9beeac926014dfcc8f8f8adad530fc221a6a2ae7f8  release/kernels/byp.log
ab6cba767a11b6651c6e47041d142da3a4ad85d20f3e9377fc4cf03684cb4ddc  release/kernels/byp.oracle.jsonl
69fe3d640b7cc7f20500cfa0b46abe0666eef4222a81b2fcef0701db27f65012  release/kernels/byp.sv-hosted.log
b17c510e65fd050383363471295d30b63d69325696e34c3585d69fd953d506c8  release/kernels/callret.by_instr.json.gz
31ae6ee38a4aa2828f3c264dc7c6b1f9e347a78ef306207850c1d7cfcaa677e3  release/kernels/callret.by_unit.json.gz
a66c4077588009b967ccd4b4206166aeece37a49c8022319c3273840a5b1f1af  release/kernels/callret.ccvtrace
3484167aba13b19b67a4892147740b707f08bb658ae7d5b9c92c20e1ec377466  release/kernels/callret.log
4b46bcf44a1a0817c2f8c719f8655950fbdc2230ac468f9e4798d213e0d12324  release/kernels/callret.oracle.jsonl
5956623cb6f2638f43e8c4021071cd87a3e6dc441f2acb4de8ef3b7b94abe15f  release/kernels/callret.sv-hosted.log
d75cc6b949d6c6bc9248a13a5f0b3c1fd119568f5803f211712e07acef10c825  release/kernels/cas.by_instr.json.gz
b9d6f8c67c102de4279de4815e6537f9341c9929b6744fe514a785e658b2419f  release/kernels/cas.by_unit.json.gz
8bd05a69449e8dd9f2cba6031f631b238564af12521a87b4e3c4a56de9791c68  release/kernels/cas.ccvtrace.gz
a8212591323ca8cdad9376be22bf066f9958fb159d9d01c1752139dcaf842154  release/kernels/cas.log
4ef826ab82fdbcb257af58875b44cb922407d28220104c5c1dc60f3e0d6014a0  release/kernels/cas.oracle.jsonl
f0b68a838593faf84e58bf1778206b1a1ba916f9f30be37f7d0ad2b782c7245a  release/kernels/cas.sv-hosted.log
aba375b9ef22457f77412416a8a797eb6717e717894382f0497f4e2a244cb293  release/kernels/chains.by_instr.json.gz
c52d334aef84017692f7de4fa52f540ae7e0ea3dc25a4f7130143541c12f9a62  release/kernels/chains.by_unit.json.gz
fe8dfd00e35e26cd70989d83e6a0ec4b8851b8c48c9589e8c9665e129ef4a8ac  release/kernels/chains.ccvtrace
1dd83198faed7a03ec6e3aae8255e16602068d0f9a30882eeea57740fe02d28d  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
e473d3696b54edd4d249306dca90fec6a80a1da32581fe662744f0b34303fc94  release/kernels/chains.sv-hosted.log
76e992f6716c2b158fe9b30672d3b6cbbe1a4968e3d3ae6fb311259b9bb5fbc7  release/kernels/coll.by_instr.json.gz
7b08bc6da685f716f56bbe7c852be0393f4b26132177b9e8ebe85100547fadba  release/kernels/coll.by_unit.json.gz
62717d77d124a062352f3e2b0dd56fb763592c3851401937c63ac587a937fede  release/kernels/coll.ccvtrace
0108c04ee5fe85e3264efebc29cf49f4b1c57444a499e1d3a1c24d18396166af  release/kernels/coll.log
23e344f0dc1b5b2b9e85c1f1e3b34c626a621b1c9d5218ce7ab8f60b61b3dbca  release/kernels/coll.oracle.jsonl
7de6888a81315a5f4e73f13734a0e2728f794ef88379ecf48415fb3877fe592a  release/kernels/coll.sv-hosted.log
86db97bd4c1d0cdb071984960fd549f5e1da0a22286df05fe71968fc187a810e  release/kernels/contend.by_instr.json.gz
90e8a31cb682d1c3c1766a03c9413a6daa2e6250a9c1939ff959185b18142cf2  release/kernels/contend.by_unit.json.gz
9a36dfe7abb49521fa0091670033280bad5d32ce7bd60a255dc82e90d28bf77d  release/kernels/contend.ccvtrace.gz
2604778d19da83faf6682f48ef3951661a4e74cde2c7934c1b69a6b8abcd57a5  release/kernels/contend.log
1c408e87e2385d070dea3f70482b6864ac1208d89b1d402556e8d2a6c1ca6319  release/kernels/contend.oracle.jsonl
0d4db037a9bc39366aa46a19be166848cba1732b5f9aaee53221fd35b28ceeea  release/kernels/contend.sv-hosted.log
8a2aadc815c1467ab29cd99309febf6996e3fbf355a7c8ea077293b6f77f2fda  release/kernels/div.by_instr.json.gz
d844aa360de8374094f0832422f0a2bda8048d895ebd4a8385c65f147d833886  release/kernels/div.by_unit.json.gz
16d4fbb830ab7fdcbf5ed32527cad0c85e4523fde25e228c175bcff2e9a90f21  release/kernels/div.ccvtrace.gz
f96ae53c509fa15927e57c0161b69dfbf1a1c8b42f37901580ec11c85252f0db  release/kernels/div.log
cccf56cf4d6ce370ecdd4c3bde78b452e84061c767c64d45b7a63f495bc9be7b  release/kernels/div.oracle.jsonl
71f0f0b9305fd7d899618855820b46c3b50ed457042cec0e9c2ad71bb4ec3e04  release/kernels/div.sv-hosted.log
260aa8ca4fd59c96c28a69f968542e4d8207322ff47c0ec2cde797901a35a478  release/kernels/divchw.by_instr.json.gz
62499772fd2c871e01609b8e7debada452142bc07909996869a4725c3ed27b29  release/kernels/divchw.by_unit.json.gz
5c540d72bcca71db705e5dced5084dc7c211de0c98be4cb67f30c7ad021bfa97  release/kernels/divchw.ccvtrace
048e16ce1361e1b16654d8810683594ee0e9da8631a8022e67c3077dd45254f1  release/kernels/divchw.log
d83c050064d38536342d08ba639aa7126ca6c006ad04671a8a2f124f353f5fd2  release/kernels/divchw.oracle.jsonl
7de2595f477cf7d54c4da0d72131adb560fca9efe2ba17b177c100346e4ec43c  release/kernels/divchw.sv-hosted.log
68a0e45b5a37843824b2461603ce8c233077bf1795ebe9097f2cf0401994acf9  release/kernels/divtail.by_instr.json.gz
c1ef46d3aea214e76dfa8f7bcb9804ee148241709db74dd1a51e9ba0ab274db4  release/kernels/divtail.by_unit.json.gz
9bc6812fb7ffb6bd4c3dd0cb188bc965d1d24a17934f8c663878d3f2802e967a  release/kernels/divtail.ccvtrace.gz
6c6e345f2e34d115e6d66ba9d35d02318d9be8036024587730648dcd9510015b  release/kernels/divtail.log
961bef320919bf98bf91a758691479124d7fd4e31c39a0a210356dccc4d3f2df  release/kernels/divtail.oracle.jsonl
18b1669bd7907a184891379c4f5bb3b2f5f005e15f9d3520d9c645b610a509ec  release/kernels/divtail.sv-hosted.log
d712d02b1afa1bff4b402c00b86c5b68021058e96f172a3634c9bcba27955ccc  release/kernels/divtail2.by_instr.json.gz
c622c9f94187b1ca4f3c277d5d9e3bd93130a4976f06b9d364426fc51cd01384  release/kernels/divtail2.by_unit.json.gz
f4f9ce0692015ccc97ccd7baa0dab45af333c29529b81f351f7783261b4f1751  release/kernels/divtail2.ccvtrace.gz
543cadb20f2fa49e09f7d60f83a6cd9d834a4e9c909a80b8ea07ecdc0e290f31  release/kernels/divtail2.log
fb5d732fcb6cae18ac0d6db597a8a2ce050fb1278bf27e63c194d3dac957af28  release/kernels/divtail2.oracle.jsonl
ea12c9a372de4977e040c9c9c169fa5d790e40814ef95bdc67424e8f3bacaf78  release/kernels/divtail2.sv-hosted.log
809be192a1505ec9385f40c653b875d4148e3cb152233510348f21b258efca5a  release/kernels/fence.by_instr.json
5b30cdcd77c39eaa0cf90a2ad4384eafe24b863aeb31f510b570f86f48cbb4f4  release/kernels/fence.by_unit.json.gz
2f155c60903e8abb498387dbd6a67c8396e93a85ee15d241c2f34beb991e04f0  release/kernels/fence.ccvtrace
512d1542741f7cedd43e69283eca25655c62f16117a9c4a0e0c13a045768262b  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
32c836f16ae9f655179d1d9993e0ae5b0b7f2c3cf00bd1d84c6b703b9b85d953  release/kernels/fence.sv-hosted.log
5a5bd8d8e814d55705c8db622bd179054b884d88b27ee568c30c39c997247a56  release/kernels/gather.by_instr.json.gz
9555f8456621342f1474f6758959eca47ad09eda6500983786de2a129bbc1a32  release/kernels/gather.by_unit.json.gz
412deda9ff2b817f06f56a27134a3e19527482ef656434ca5e7fb08bf41f3245  release/kernels/gather.ccvtrace
7092742b84cc87f4e1185a937c9532c2b4bb31319eb523a75eda70081d731554  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
c3267c2eb1f3e5154bf95556b73124a2ef622ab5c680b958f8bf40a2f0fe1956  release/kernels/gather.sv-hosted.log
a0febd56fb704cb991ec8058bbf2237e0730839891eaedb6f6a459d5a44392b4  release/kernels/hit.by_instr.json.gz
d36fe9a4146c27dccdbe2c64e241d0731f92b119624bc52630a3059abd617b4e  release/kernels/hit.by_unit.json.gz
eb941663486b2acd84edc9461bca872a9b978dec31eaa058cfb97abcae96c249  release/kernels/hit.ccvtrace
8d1a31cb65109f8794fa0605d3bcfe77ff855409a0f45fe9045cdd1b101cd47f  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
cd6396ad197c0a6706c9bb39a5b0d0b1d5bdb77d1ac0339a24bf8beda0b4c19d  release/kernels/hit.sv-hosted.log
25d0a62ff5c7bbe767999d594aad35824d6fb1ae3dfabce1bfdd56a696c4e795  release/kernels/lanectx.by_instr.json.gz
4d875d590c30c0f66be7971adfaa1e15f1d764801c9e74f16ac9fd887c89d193  release/kernels/lanectx.by_unit.json.gz
53274f5287f621cd634dd89260646bc40ccceacdb532753d15dd9401d4802c9b  release/kernels/lanectx.ccvtrace
6895b4ce2ab466aeb746f85409f2c8c34e1b7a90c8d02ad745f50e867e512251  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
46c13b41a285d9b8030971b49cc19850224b012f15d877715033863c5eb8841b  release/kernels/lanectx.sv-hosted.log
beb53ee7521e9aa623a7877c079a9ac4907498e3040cfe4d40a405288060178d  release/kernels/lanectx2.by_instr.json.gz
a628af423060706e73e77418b9646c307412f59746a02b70812001aeb3a0ccc4  release/kernels/lanectx2.by_unit.json.gz
dd7eca616e48536d89c302b4800169f1d2d07fa16a01b29c0ab8c1a1109bcd9b  release/kernels/lanectx2.ccvtrace
4cee0e7c7ae1fb995ba0f5a5bdc423270a601e77f21bbf281ab111cce566c133  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
17afa893fa6e20ecfd9b4065077d0ab28d25f0ef38aa43ddac0ab1c39505f8d6  release/kernels/lanectx2.sv-hosted.log
ab607fbcef828f6af3319dbc3cbf22d700321bacc497e0285c908ce8ee795403  release/kernels/late.by_instr.json.gz
504cdd7514b25edac5fd499b3d8cf522f547ab81150a4b029b8e736c0634d229  release/kernels/late.by_unit.json.gz
56cb9364c5b28a76b09d58af3444b84cc8e90046cf1add2664f168821d4cdfef  release/kernels/late.ccvtrace
8852a1911fd63cdae6e8c170931c7190011e4d3085c8366046b22901fe4393d1  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
567e957487ae2263705400012e99c50b8a0bc1fb58f29d36b4b903d6b8e712df  release/kernels/late.sv-hosted.log
7ca40429b774dc9aa2c3221065968f9af1ac86cfffdc0656d064d2a374a7bd98  release/kernels/ldpar.by_instr.json.gz
a8d2ffb0714fb888ef06ef6d917c5a64957cbfdc87c88743883d7c78c1f75241  release/kernels/ldpar.by_unit.json.gz
f6e17dc87e0260ed23804930b68f126cd11ed63d2176e92c89e41055505c79e0  release/kernels/ldpar.ccvtrace
29c01d93984ef431b3a575aa5d26ba43405d2ac66daf1d4bc60746df2b15ced9  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
27c989dbf6a551b50aeb7e2bbd74846784d194b570e5df7ed433dfc2a2ead82a  release/kernels/ldpar.sv-hosted.log
b62eb1735cfa1132779d6fdfa29c28e46a54bc8c8a53b8feb05c6f70b58c16dd  release/kernels/lnorm1.by_instr.json.gz
189cf4edce6da6b388c8d1afc797c31379bcc6620143379122ef3387818297ad  release/kernels/lnorm1.by_unit.json.gz
66728986a550f9e0a9b04bc1cd78a13cf27057a91259cc73bd98a16a307d7cb6  release/kernels/lnorm1.ccvtrace.gz
b7cd1082a9722d6bb81b01973b3e7f6dc0aa435e82aea4856c93347a74868317  release/kernels/lnorm1.log
0560d358567beba7a91dc402d63be993d8e47b1fa6edda42bf6f0000f784c568  release/kernels/lnorm1.oracle.jsonl
5d228360ab836b40175c31d4823750b3957b2317b1739a02b09f5fc42eed3a0a  release/kernels/lnorm1.sv-hosted.log
97974ecd7f62d9f36b3f7511c9284e1831f5ca66c4c96bc009a9549f160c05c7  release/kernels/localsp.by_instr.json.gz
b66a12e4666b6758daf4056b5171cfe644d813075553c1e0e69764fddf912320  release/kernels/localsp.by_unit.json.gz
6ab2e37f6bdb65efb0a43dcaafb9a9837435cc180ef0da619edaf83593a05d27  release/kernels/localsp.ccvtrace
e7149f17faf2859e8654314eb4f9575b195044173487ae591d08efc41d484d0d  release/kernels/localsp.log
838201be0a5ffc6f0c09659108ae76cfa47abacb8808dd0e79d194089eb7fcae  release/kernels/localsp.oracle.jsonl
93cf1d26f792fcf970a545ead9c7c95a583a6ea66a1d18797e27a46f198e45bb  release/kernels/localsp.sv-hosted.log
cf4500fe1c27578f1b69bd5afc13c848f644d5e7455cef6beab7d80e7fdc9112  release/kernels/loop.by_instr.json.gz
27b0efcfe47280d238f7b1d5498590c94c87a19e9026c3e7058c02a89cc0cd89  release/kernels/loop.by_unit.json.gz
b3e27ec5adbf6639528b3801f511a5f97d101e05396ddcdc018bdb344d158a3a  release/kernels/loop.ccvtrace.gz
9ecb923b7a7b26a552fd88a56aaf79b01928b346a3300ec24201586ff63b75a5  release/kernels/loop.log
f86c35c22ffc21c65b04e75943852ba71c33d450d97356282eb0ef950f91eafc  release/kernels/loop.oracle.jsonl
8659f50fba48887c9da8d9382f81d321c8db760b1cc0b4c4b11012fe546448e3  release/kernels/loop.sv-hosted.log
b0b07f030cc35d7da20176f6a5bbc0cac71b839bfd746615758176f783636ff5  release/kernels/merge.by_instr.json.gz
20797bb535f77497e718b10604e89ab9228a86517d86c30edf468af7b0add68f  release/kernels/merge.by_unit.json.gz
1fd3525e2faa4b02bd8a4880c18ff10425f41db22d11cf8a7664ea3c6d4f7943  release/kernels/merge.ccvtrace
b00a169422a8354f71a0c5b2d28c6aa77c7cae16084aa321f821a53dc00fa831  release/kernels/merge.log
66f129f485a925ea5e6a6623b04e6af664baaa3f1a55f1eaacd083f7f97fafda  release/kernels/merge.oracle.jsonl
5e4791f70768890331ace6546d76fdccb05dad6aaab98c653d8d63642e04905a  release/kernels/merge.sv-hosted.log
59f2e640160e86728aafa5f8145a9bbb14f7663899aa33d24786771d4cdb4a87  release/kernels/missrun.by_instr.json.gz
b8576701115e1409ac9fe57ee26245a8b0a2aa1975b7680838f3a14715e9ed66  release/kernels/missrun.by_unit.json.gz
c233558f3ad0d51a4c183bca192819a1bc9cb2ddb00e39f6c649fd639d3665b0  release/kernels/missrun.ccvtrace
0cb98d58a9dd5146b1f5a651e2356731b54af592302b27a5fa555d378b2a9e30  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
d3b81a48ba747794451c49651e3499b818e4cd45e57f020e31e21a769cbcbd93  release/kernels/missrun.sv-hosted.log
13ce37765cf66819b88fdae8fe526cb4477ddd9df4a6fddaf9dbdfd737bf5603  release/kernels/mload.by_instr.json.gz
8c0ef654fbd583306af2f56e49a4b3ce7d53de162e68ddf789a1b133ba75d45d  release/kernels/mload.by_unit.json.gz
05a7b3f71743034cfecf0e40725c62f79e5e4487408e1820a40de5f76b0ae7f7  release/kernels/mload.ccvtrace
037bd904deca2339c02916224ed12ec6073ea20c1f16b04a8956b285553236ca  release/kernels/mload.log
753c81546125a3b84a418ce1ada245041566726ee3b41d35de4a0917df802071  release/kernels/mload.oracle.jsonl
8db289f2d6e90ef671078b7c97deb243ca5eeabdbe9b6a1ddd06be5f1c21e584  release/kernels/mload.sv-hosted.log
444eb2b3f9adf109adfea94b06a28f969f8addfbc1c338182d87acd12fbcebfd  release/kernels/mlp.by_instr.json.gz
d183ab54928bdc0c8e6650765edda5be1d83f0e151de0f1e637ed04f3e41d0a8  release/kernels/mlp.by_unit.json.gz
0733ea657edf21ec5bfe5da39ebbbf749c12a66c358ba16d3f00578a35dda674  release/kernels/mlp.ccvtrace
baa1d645254ba63dce07714d55f38a8fe619ab8544fbec214912cb799147581b  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
4cc6c3f29b9b8b3e3e1bf5cdb34090c5fc64ac73f3924c6f06dc7acac87a92be  release/kernels/mlp.sv-hosted.log
415929ab4c4b97f4d1cace385a81c1ecbaee064b2f0a96b37d290f8384d3e237  release/kernels/mwmiss.by_instr.json.gz
515dcadc223573a2a61585c1bb85a6262eeed8670a3f0992b6ea9d873521f458  release/kernels/mwmiss.by_unit.json.gz
4060edce3a501e50cb4956c9509976ad25041e962786aebe20fd6e898a4f50a7  release/kernels/mwmiss.ccvtrace.gz
14f22eb69b480797c9667432f9db0d3f8320a2913a9e6d74b11ec6fd1c1a1aef  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
aa8dd10f65c2abc1fddec529a6a2c94b0fd4342eeb64f450df61ab972d2c8167  release/kernels/mwmiss.sv-hosted.log
66ded5f9d267b5d690071ff2bbbffca645fb02bdaafa6d9d4d2816ace8107a84  release/kernels/narrowadd.by_instr.json.gz
db24e09be23961f90c72f0910dcb0e94e8f459ca115a701494579df642056ed4  release/kernels/narrowadd.by_unit.json.gz
7648e06a2facdf0b358a26c70bfbba8bbf3461e9a43899ef1dfb647caacbd1e9  release/kernels/narrowadd.ccvtrace
1fee8f39c0af6cc12dad3809a669b67c63e747c9084ee0d1cff88e7f0f7a0db8  release/kernels/narrowadd.log
eab45f36b76a7cbfe2fa325023665b9e56d93b74cb1d04ac1bb1fc2b6a651ccd  release/kernels/narrowadd.oracle.jsonl
89b7c1ac8be29d029026cba2e745f8f46dd478527360e1c47fe45461b9e7b0b5  release/kernels/narrowadd.sv-hosted.log
56f03fc457ae7f01dfe13c4892ccae1e2ddd19a906d63fccb05d456ad1fdc220  release/kernels/pgcross.by_instr.json.gz
2bb15b0f05ac453bfeee17082f50e7f0109d0741f40a706a145f6daf6ae43b02  release/kernels/pgcross.by_unit.json.gz
6938cbb637eacde9239cdc8d6dce83f5384a715ee82d0d79565120127bb7a8c6  release/kernels/pgcross.ccvtrace
d0b9d1b8780e000f870a6ffadcd14539fc8d8e68e706489031f8c3d5c62dd28d  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
4ee4651eed6becf24f47509db81e161f61e70af3b78fe1c3f412c51c7695e126  release/kernels/pgcross.sv-hosted.log
876c1006b73d80de76590832a55f283e7aaf4f84deb6e4a8af74460d427426cb  release/kernels/pguard.by_instr.json.gz
4a87dafa08f8e1e5f0bb9c3e676e7dfcb9af260e5bc764d1aee5604a414c828a  release/kernels/pguard.by_unit.json.gz
26c7688b0ef5892b12c0aa2a0e480b4ea6d715141db030440d14a431c12e334c  release/kernels/pguard.ccvtrace
6bcd8db837fc19d6b76f62de4994ce671edba30864098830ce94cc1bfad9d080  release/kernels/pguard.log
c65e71f082defade3ed0083a69280af1d14d0311a68bf55d8258dd31cad05810  release/kernels/pguard.oracle.jsonl
38d6d1befba8e09c6513d305d6f5acd4f292d0854adfe4f2e5f16e6a0504f065  release/kernels/pguard.sv-hosted.log
36158f9f9434aa770cfe30a0a4b19a93c50eb0da196e3475f91a29955f805b99  release/kernels/plog.by_instr.json.gz
5be3d16ea9ee27a86051b2add19f36267a0bb367a219bfaa9ac5dd297ab0b371  release/kernels/plog.by_unit.json.gz
5fb2be3458ed5330c43f25967b508e94236ff55aa95c0ad0e13e7ba75400050e  release/kernels/plog.ccvtrace
6229932fdaa8404c0edc1e3e3f55b420d79787340d27035496cff151bcb42180  release/kernels/plog.log
16b55e1a7ecb24de50dfc324efc9bab38e2a10c4455436cd12558180cb100207  release/kernels/plog.oracle.jsonl
09534cf0817dd7d9ea915ef0dc0d4a699f145db2ef40302d3ac8e5c274ab2820  release/kernels/plog.sv-hosted.log
64cf36a52bd80f6034c3245ca4d6bb7acf353e7e561e747a2ee22e1fce2e96bb  release/kernels/pmovdiv.by_instr.json.gz
805051c88046b1ea4f8fd97ee9f3098b89579129e1f7aafacb204f255f1d2791  release/kernels/pmovdiv.by_unit.json.gz
a42b4202496a33a68c0588c967032ef9a02f6dd70f8b807b280a0af811b17189  release/kernels/pmovdiv.ccvtrace
be78ea233c9a6624ed696e895059f711852b3e600128566e337deed6c5fb1d7a  release/kernels/pmovdiv.log
ce496b9822eb17e0e0df743ba3185a7793f177e9a6f82f69e9704d50baba450b  release/kernels/pmovdiv.oracle.jsonl
01da9d511a32660b23dfc9266ee5e1821a3c13e241c2594227ddff158e0ef382  release/kernels/pmovdiv.sv-hosted.log
b186b92b5571915fb4340881919458803a7e7f01d187ca656b60cbf1b66a539b  release/kernels/predkill.by_instr.json.gz
de1ce64e5f208b05d4f020fd7ba40a96a657e056c9b0433f7c87a956ac82d1b7  release/kernels/predkill.by_unit.json.gz
722e77c670b4b5de7d0d2167da1983a6ce8e17a96a2091b14e60abe683b9b7b6  release/kernels/predkill.ccvtrace
63162e2aa42a2625d3d7b94905927e5af86c71eb92f4869b65c549d0bc157c2e  release/kernels/predkill.log
7ae2a885ffdb4067c67e535cb29586e3ab01b6695107775c12a76494e703751e  release/kernels/predkill.oracle.jsonl
5a95a154f68643bcf283eaf30bb5ac675e630232a5e9a3d8e3fc9ff6d8697d0e  release/kernels/predkill.sv-hosted.log
b8b9fd568fee894969e0a1491cc14ec3457810cad63275d0b2f7a0ef52fa5823  release/kernels/predlane.by_instr.json.gz
44fd8e4950e6eecb9912d1e7b8bff2f7d7367b6d5b87e111ababd91b39d0c35b  release/kernels/predlane.by_unit.json.gz
249b8301692470b75d52c635b2f8a0a7bc4d3bb9bffeb18b2b6c6ceec99ed794  release/kernels/predlane.ccvtrace
fd41f19d22670599b5b25ae7ef2c1763e7fefac421face93391631488a2577b3  release/kernels/predlane.log
8b1aa202a6adeb206ac8a8de238ebd8af029e720ebacd0daf08ac16eb1e52e82  release/kernels/predlane.oracle.jsonl
a11fde858bd7850cedbc4510db65de80d238cddc3fe10541e83aae699c4e98f3  release/kernels/predlane.sv-hosted.log
b9b293a4045e2777b22c5574115666933eda1cbdda85557ab688675f9f55a88e  release/kernels/predmerge.by_instr.json.gz
ea23f4d5f23bb3d311505448c85e2018fd3fded0e8ebd850c4cdc45226987317  release/kernels/predmerge.by_unit.json.gz
cc4b635690ea50c70d9844c8655e2b4a2eec1d2689431b0938eca778ee7862db  release/kernels/predmerge.ccvtrace
b0fe563375dd0bd3a2306ce99714085ed41f9fcf38b4779b4005060a19f35bf4  release/kernels/predmerge.log
a550c77ac6a5e2548a4651924c69dd02621f30e90258501780c6e9e5a506b6c2  release/kernels/predmerge.oracle.jsonl
9ed482844851d9bf7d12986dde1e0a00dcce0e0540e7ffd351a78f3000bdc2b8  release/kernels/predmerge.sv-hosted.log
c5d8253f5cd2f1adf16f8b82efcc64b4b6bbfedb2659539bb143fac8c4e9f5b2  release/kernels/predspill.by_instr.json.gz
2d1b45a8969ac34857431c1e3f0cefc7788113167500a020f4333f70ee783967  release/kernels/predspill.by_unit.json.gz
ca32bc1db9cbaa53031c5f247903728aec2937a18952a3ba533c9f9d7adb1f1e  release/kernels/predspill.ccvtrace
2f8f73ecbf17260a66925826eb82d2b7c210c03c1abf4af3f548fb9db4883b1f  release/kernels/predspill.log
282ab9de66865a1b513e4e53f6c48f838b25191a8107ea454bc202c574e35bcc  release/kernels/predspill.oracle.jsonl
8a874e52426f153194a3062759f850d9544824213c42e46180b4c4928e808e2d  release/kernels/predspill.sv-hosted.log
b3bf16fb393168e01e4f7b50dc03c9cd35d134794da5a2875c9d0ce8adeffa43  release/kernels/predswap.by_instr.json.gz
173e7a30271f9a238772d6d9f1dbee6094d001affe605b046bdef18b37c1e63f  release/kernels/predswap.by_unit.json.gz
7bf3d43eca4f3372ba3045826f9d846efdbdd9073811008087452bd2b3b1d2c5  release/kernels/predswap.ccvtrace.gz
5abc18001f35258c54342c7986dabcaadac340821341bcd5d5ab6cd67c5a51a7  release/kernels/predswap.log
268973fbcf8c00c3a13c271d5d08306d16899b2d4152a1cbce50f53fbb669e42  release/kernels/predswap.oracle.jsonl
c3c55c3ec8ce0f3651eaf45e587221583bf058358400e15de6d9e4df617533d0  release/kernels/predswap.sv-hosted.log
da7fdd3225a539c63022e1a18bf2dfce6f628ad2562ec6f918f12041ee7380b5  release/kernels/privwin.by_instr.json.gz
a79d96e3a3321d04187bf2fc7648b023b0bc22a6f2f63202acafaec7b96d2e0e  release/kernels/privwin.by_unit.json.gz
0756a7d37a94316d4e30f9c50dde3aaf7862690c9c7f03be161707ccd81660cc  release/kernels/privwin.ccvtrace.gz
ce153ad97179bb6603d368439a2d29a757ed33b98bdadf02d6913d784780304a  release/kernels/privwin.log
59cf1cd0f426d6d51359fe30956f329d533d217b412bb4c51ea024b7411c85a5  release/kernels/privwin.oracle.jsonl
8e73312044b3918ff5e9060b9c17dd524ace4be4c800a3018b72469512f4f232  release/kernels/privwin.sv-hosted.log
fddf1646b270fd286e340636651e65f1a037086099e56fcbdac530a789381802  release/kernels/provswap.by_instr.json.gz
d2edf468c935a4d6945c1a3ed0919cd6c6b1e9302374c911f858253fd52a7c35  release/kernels/provswap.by_unit.json.gz
99b7fc248a78f73b08e7623da47dd6086bb304d79fd30e9027a699eddb7a3a89  release/kernels/provswap.ccvtrace.gz
0284b4ed14a38aa90282072fc3950022359d1b94e730f74622a201e2259c167d  release/kernels/provswap.log
2af252524de533d7e9cbdc2dc97d3dcd36007de62448703ce3e55fbbe9323da8  release/kernels/provswap.oracle.jsonl
db22c8fb308264eccb10cf4cac7412a4b893bafd1ae5c26d268109789d9e3e27  release/kernels/provswap.sv-hosted.log
ae262fe14ab26a94ae416d49797c96662691e0391f51560163110028d5ec41dc  release/kernels/retmiss.by_instr.json.gz
5baf6fc2cf5c8ce71924d7358455ff3831e6747634d0504a456f21c247f01fcf  release/kernels/retmiss.by_unit.json.gz
17ee7e0ae8d6588259b394e963a480d67444a9357c0bbadd3686ee2cbec9428e  release/kernels/retmiss.ccvtrace
442d3a6f91c9ff9efb70e731d638a16a5adeffa8505760248e8567869b2087c2  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
027adc24d8271b60f63532fc9c272cd47f1c880f4b989b01cdef0074400c8ef5  release/kernels/retmiss.sv-hosted.log
d58149ccea6d6261659bce72c6285af14e13037fecffa4c856dc982f625eab9b  release/kernels/roconst.by_instr.json
59cb58f793809e8f9d697d319d0c00380b7d1c8362822b701a6c529639e726d9  release/kernels/roconst.by_unit.json
6cb725b09b05317a6fcc761ca5fa9ce195b8ca18ffb23872573525316e0d5a5d  release/kernels/roconst.ccvtrace
f3779185a59f4402af42ca486f953dbfda9c974acad1b080f39e8e4d56a1aa78  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
24c2b56fb8c907bc714a2339fe91f818f7c4bcc83bea8a4e73b7d08aa79aa07e  release/kernels/roconst.sv-hosted.log
08a468c4151640f1bbe4a8b18146905615f0e9bc158d99b5e2e9ff1e76574048  release/kernels/rogated.by_instr.json
90ed84d617a96a490b80d2264a69f1bdeb8a6f9496ec3e64b56006a61ab5aa90  release/kernels/rogated.by_unit.json.gz
1e5d0caceabbed4b991ae87209f0ff427a92c6bed83cd3309b33a4643556bab9  release/kernels/rogated.ccvtrace
34f8872b80765836551a9cd51a8f5909c0db986a153e09165556d240a0fcea5c  release/kernels/rogated.log
365aec1aa6a3381a37b326531b56ee246af619ff97fb9647aec696ae5952f520  release/kernels/rogated.oracle.jsonl
ba838de6c0393db1b9e73fe100e17f758bf8578f4503732bfc970fcf680416d8  release/kernels/rogated.sv-hosted.log
0087c8f2cd100ed09d4de68daba914f29050a24f1357b98e07864c8da4112b25  release/kernels/rokill.by_instr.json.gz
04e3aa7530cb01e32745e3ed08d59de516456fa3b49aed3aa99896376be4831b  release/kernels/rokill.by_unit.json.gz
ae3c2acc0c2e2000a1e44d0748b8342f4e6181941d8b0c20ec49644c2fcf453d  release/kernels/rokill.ccvtrace
b2fbeed71960b6f7536d9b3d98fecbcae7d131a7ba7958cc3a39febbc699133f  release/kernels/rokill.log
cd9755afb60af5956aef8b8bbbd89bcad40980c4c34dfc0e585a078b0e4c5a1e  release/kernels/rokill.oracle.jsonl
952028651cd0c5ab1e61577d51ebdbc0f3c18a8fb02d78aeb6dfe17153ecf9e2  release/kernels/rokill.sv-hosted.log
cd3a03bd8081e57be93b3b66923ffe6acad5b3aecf8f7a3cf08e6589423025e2  release/kernels/rokilllane.by_instr.json.gz
f2e1f5344767baaab942e3f2aa11db4ef2b17a2b9646abed6f9fda4acd7ca5d7  release/kernels/rokilllane.by_unit.json.gz
9b329aeea1f7ce4559b344a091c2710aecaf2f8b326d0499eb8673f67c157a2c  release/kernels/rokilllane.ccvtrace.gz
9f95a8c9925c683ad574ad28e9948f6fb528bda7b661a9e790ace3ec9ce384a1  release/kernels/rokilllane.log
0f5b123f2cb79edc6cb6d524df96b7e0255959042f6db9de061feb7255acbd9c  release/kernels/rokilllane.oracle.jsonl
448d448c80034e17d9c9c060710714b3e6684cb48826eaa4657a6388bb41d35c  release/kernels/rokilllane.sv-hosted.log
349fc7b37b52b80d74861ceec1943a46458777ed7c0f9163c21c48dd3d90c2ed  release/kernels/rolaunch.by_instr.json
a95ccbd0b484f09122c2f2e30909d5e08416a36f326dfe6196fcb7b1ecc0cfba  release/kernels/rolaunch.by_unit.json
dcc8eb3df2cac329beb6ba6593794ba38185f5b72089a8c7e3c734424267166c  release/kernels/rolaunch.ccvtrace
3a1c5fa9c1f7c0b2370ee12b62a0458c9204ab0cc76bc47d0f2f1d6cb0ab626d  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
31bc8f8f333b79cad13b10e9d1506fe692c482be4cecdc6c1ed9e66692eabde0  release/kernels/rolaunch.sv-hosted.log
d58149ccea6d6261659bce72c6285af14e13037fecffa4c856dc982f625eab9b  release/kernels/rolimit.by_instr.json
cf7ca91a312c6c194230e327c21c080be19ec2796661cfff259bd5fbaf8a6e2a  release/kernels/rolimit.by_unit.json
c580a0f3f41a6281faa14c85b552f19bbc559f9ce2dbfee3cfe276db20b93b12  release/kernels/rolimit.ccvtrace
fba219f20b2aebc26aec84fa5bb444bc82f058a34f1bafeb4923d528f70ec288  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
cada85ea77f483a0b37498cf3eec87aca49f7ee6c07cb4e70a44f9aea65cd670  release/kernels/rolimit.sv-hosted.log
2073b547a49295f4ac1e6ae06f56546e85fc20eda6be52beadc8e9abc88ae08d  release/kernels/roload.by_instr.json.gz
4d1593f84641f4b4c2b70c6b05b94de3e57dba022f02a0a7b85a10d1a656553a  release/kernels/roload.by_unit.json.gz
0ac6cc9d21651cc46d3f83f7f99396f8f2d774a24b9e9c16e6dec4356b9fc19e  release/kernels/roload.ccvtrace
ef7f9ed21d1d82bbb2156cbdb007d261d5a7fe50a65b6cad1a3de4308f727c4c  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
0e1bcba545bb257b8ddbc06537164ff5d8131863caeeeb6a8c1371a424604b32  release/kernels/roload.sv-hosted.log
9084d290b3183c3032033cbccafb076426a527ce996e1ac9a77b6387e6373b64  release/kernels/rope.by_instr.json.gz
08ff10bc8cf323953dfc769cde246e1792630f9b0abf1c768ea4d8f762e8fe03  release/kernels/rope.by_unit.json.gz
7f980fb5cabbd4c998fd74d51235672819cfe875f1271fb5c1964dfa2c1c9c00  release/kernels/rope.ccvtrace.gz
8b7046233ad663382e1300bfee3b4e8ae1719917f60d9cbcb0d82a1bb0381d72  release/kernels/rope.log
fd37117c0d7db52680f58175fb2d4ed757fed09b6313dce0df75e481381a74e4  release/kernels/rope.oracle.jsonl
f51764267bfcf939ad4a81360080e7187ca80f5151407cf0ceefcf28c56bb672  release/kernels/rope.sv-hosted.log
ac6fe28abdf8556f8a84a9f77efa50bf81103e5e462825e5031b75f533f9bbc2  release/kernels/ropediv.by_instr.json.gz
f790a735324b2460143ab9ab82a28498be6fcb5b29c3efb0c27e0430b34c88f8  release/kernels/ropediv.by_unit.json.gz
b38935feac58fe9e5df872c196100a7aa9408ba43505f001bb2ac114f970d230  release/kernels/ropediv.ccvtrace.gz
f7496341ab58ced1d16419a7930150d66fda97ad53df7ac65a6ecf7426f6b721  release/kernels/ropediv.log
9e08555a01962947245e28a40ea066a625505370dad7945a4433a5ed893b9f03  release/kernels/ropediv.oracle.jsonl
f43ed52ef9a96c8e4d7a92a2a10f44061e3a7f64d4bbc6e176d887425f81af85  release/kernels/ropediv.sv-hosted.log
2133da7cbc4b550cb28e787d9e248d7622498d452bc5febe7e76674afed51532  release/kernels/sel.by_instr.json.gz
8430bd56797fc756839337111e3ab893a594747208292880650a43aa8cc1f5f0  release/kernels/sel.by_unit.json.gz
8377c46a6e7afe01e78b68174f8cbe393c4edce993cd4fb3cd512c5a708096e5  release/kernels/sel.ccvtrace
b05195def8fa97e4e891033b990666df8cad642aa6a4a27180f421cedef10e4c  release/kernels/sel.log
8d76bd14cc86b3e6fc5ff338e0a63e58014c961bd71bb08407792d5151d0e41a  release/kernels/sel.oracle.jsonl
6a8ad5ccc04d514767feca2a776647e9a7b217185479ebbee1703e047228a264  release/kernels/sel.sv-hosted.log
fae90cb18bc6309386ebda70c2f5e8905e4839e4c8d51a1dc0a3ff93cd85706e  release/kernels/sized.by_instr.json.gz
dbfbc62f359bdeb0d4e766ce4942689e07a41c0a0d4460717a6b0da200d6d148  release/kernels/sized.by_unit.json.gz
8b42e8e774de1c2eee6ffecff51db75b9fc9a63fa8c0eb1501c861e5134d1f56  release/kernels/sized.ccvtrace
339eb40dbdaf5b17a6ce4f6902675374f2fc12bc877c8916dd856c24187d8827  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
8f15918eb49ebd6a32212a4bf1e34299ece6e6253a84cca47b5a630d60870c40  release/kernels/sized.sv-hosted.log
d23b7e71fc559ac9f258180185a38e0a742d71cbd21c9d0eaca1d76388ebcd75  release/kernels/slotform.by_instr.json.gz
7ae70977d3de2f1ff501705ac11d34169a66ee3d4dc204c1c1d37ebf5d14c084  release/kernels/slotform.by_unit.json.gz
f3de3482657639cd3a9f094edd6e4b2fa7de7a02ee998c1220b28525f9ac2fda  release/kernels/slotform.ccvtrace
f423b67edf54ed0805835102de0d93be08dc02c7e3dc1bcbb7caa50f2a79591c  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
a50e4a770f0e20260453c93f93a98b45f1183762fd3769cc23f3862d4ed876e6  release/kernels/slotform.sv-hosted.log
040811e428302b4d2ccbcf7636f96bef4eaeb1db1055e9eff73d00f129518cf9  release/kernels/spinwait.by_instr.json.gz
3a557d221f300e60c8e12ce3f25939fda8141574967eebe625cec036d41bd117  release/kernels/spinwait.by_unit.json.gz
f8033481180ae4ab8b37aed39cfeae37ba0ed0141b8777d81c884c8e878a8a96  release/kernels/spinwait.ccvtrace.gz
a891f04f9f77079a6dead6e74bcb845bb8082cf6acb0bc8c31c693c89ee6ba02  release/kernels/spinwait.log
a4e8c1343631f7c450b509f3c79a6434e7d25fef5196b72f0d8289c9915b70cd  release/kernels/spinwait.oracle.jsonl
64ab15f9dcb76427a7fb5db3ee2ba3c00d9ee2e11f41af9b60c86b4ae9dfdb53  release/kernels/spinwait.sv-hosted.log
4c8913d7e06425eb82a1c61cead61fb52fc10ab18062f2e9e13372b5b763bb01  release/kernels/spmbank.by_instr.json.gz
02f1a55176b93ab7f7abde4b41255e57cbf487c5d756c02e23a7adb75f3a00e2  release/kernels/spmbank.by_unit.json.gz
eda26d2ed16219fcff8a7729f8f1172e482c6acb3b2a1a2a3803924ae3d4fa10  release/kernels/spmbank.ccvtrace
9eda357af7bc06e9fbaa0e8b3d031b7596dd450f965ccca6bf6b90a59b5a011b  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
0f687e60ea1ce1109ee7103cd6d26157b95d4f2977a5e24f12327ab571b8eaed  release/kernels/spmbank.sv-hosted.log
44869d0287df0ae24564b45f2fe212538362b3068535762e1f47e23b61574dc7  release/kernels/spmlast.by_instr.json.gz
3cdea88e74fb413999e7e5796e56836f2f26512ff5c58709ac0870d25cd27c8d  release/kernels/spmlast.by_unit.json.gz
97c40e4e940d8f8841b2e59acd38e6f04ee271912e517a4cec8a402aee430751  release/kernels/spmlast.ccvtrace
71ebb7b509be316c5c70d7d7a2c79014190f12f4f0053209bd1917114b141c64  release/kernels/spmlast.log
058bd26df96d7abac4295d031ab57caba454dd288a7dc17e70f3a95259914bff  release/kernels/spmlast.oracle.jsonl
214871dcad582cbfe288be4d9c2bbbfc68baf4439ea46b3c50b884d8e0e332a8  release/kernels/spmlast.sv-hosted.log
5d69fb0658b8a0e953b78e06ab1219c227fd66264f3559264c7c1573a684f615  release/kernels/spmrmw.by_instr.json.gz
3ecaf5ec40648a6ed7632a959de0aecdaafd11c4908ccabcd9cdd420f428e6d5  release/kernels/spmrmw.by_unit.json.gz
bff6ac79e4ba1166b4bf0731bf1bb16deefa7cec90bd4ade6b2029ae17e72a92  release/kernels/spmrmw.ccvtrace
3b79e3652219114c7ca600d8c1c8ce2991b0f93391b8dbd5310fb883a2269362  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
a1d9456025226b7d172bd1ac205079dc1748a5492eb78c01b0272efd23661b77  release/kernels/spmrmw.sv-hosted.log
903d57e0d2d0d6957e3d50e9dbad8d2f7eaba9ba38ff81b220e89ef65aa1def4  release/kernels/srd.by_instr.json.gz
34e186b686220956a45cae33352f70e2c209228a4565144047791d7b8e2966bb  release/kernels/srd.by_unit.json.gz
39cbbd4652f8456664bc48352def35cffc7b5df3964ce6a245068291c128fb33  release/kernels/srd.ccvtrace
37a33549f099a820c70698f8fe2161634772154a98b577599b79f0fd3486d53b  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
7c23e6cf73b11d2c62cbbda2c05c09f62765d969974b600cfb7f68ef9f87d0e8  release/kernels/srd.sv-hosted.log
ab2fc2417675bdea19f5e98113e39f67b62aa33edf335706ef7908c66079505a  release/kernels/stall.by_instr.json.gz
ad1722d002b6d1b58b226f6115a34a3443f72e84a35d79fcdccb75d5cf91b868  release/kernels/stall.by_unit.json.gz
8d25ecaf02307ba0944fba6134566a5b485bd3629bd3868ac99f0b721038648b  release/kernels/stall.ccvtrace.gz
2997d4954ab5fd7b16f8415fa5c222483ee39392c62f2ff5ad3b69a3b2df48d4  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
c47474f6fd9be31d18bf203764938141edde0ec8fc60c16530c7bd18c1295ede  release/kernels/stall.sv-hosted.log
13dfdee208b611bc65c0b01457baa77af247508370890949508b6107956deeb3  release/kernels/stream.by_instr.json.gz
36ac546ee1541a42b795180c6ac8e2648420f40011fc7559aeb67adb62120157  release/kernels/stream.by_unit.json.gz
eb4c8fd78ef6980da9b8f79a07fd9f860db732864d4e95264e3b1097824d2ef9  release/kernels/stream.ccvtrace.gz
8905fcdbf72e4399b310bf45a20c95bbfad1274f7f35d45043e1fd5dcd346c8a  release/kernels/stream.log
31af2c4e900cc0df12c369f823ae480de720af6db472cfb287b2a361813e73b0  release/kernels/stream.oracle.jsonl
bb82a5e93851b5bc4f6f4dcb321c30ea52dead3d9d42d67fd20680a2a2ac73b9  release/kernels/stream.sv-hosted.log
63d145a6b1b6a37c097f72588e62c4dbf598052fb9fc062126a61684ae2f32cc  release/kernels/swap.by_instr.json.gz
fe32ed4e7063ff235b6fd1ff10326f2a88ee5cde60f51d8e8cfad189a69f4d06  release/kernels/swap.by_unit.json.gz
7c57cdd6160a9509b7d612e27ae8416249a3ed1981597aca60652607e7b6526d  release/kernels/swap.ccvtrace.gz
4bd85e95472e51044cc8eb2f79a3c71197feca06705dc2b0614248c4788209a3  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
b18dcf041c3161eb112909c8ed95696b5de0b6bd49b3f3de76eaabbfbbbf6e55  release/kernels/swap.sv-hosted.log
a4d1c88c8f3bfb2614198161a2989f0233df5444c7ff22d3f134bba6924a7810  release/kernels/transp4.by_instr.json.gz
59df86550b08dbf56a53ea10a7ec4b6156cb0a48daf565b5bc8a5f9eb05bae66  release/kernels/transp4.by_unit.json.gz
2b6222a9660360140bb3611d575664f03edcf0f80930cd997af8581725a3f1d4  release/kernels/transp4.ccvtrace.gz
15e081fc5ecb6c4b6a5f07b4310f677d36be5d06931fe46aee2b969885d3fe9b  release/kernels/transp4.log
58caf35f540e60980ffbaf3aff4d563a22d5ac1996bb9e1e1c3ed31b2182e4e2  release/kernels/transp4.oracle.jsonl
5efe18d8ff62f944cf7b642091f7ae60601016ba0f0789762cbe6216286e1bce  release/kernels/transp4.sv-hosted.log
7f7fbc629c1a66a38d7daa169aeef682a041090c63c3c5fbb22e0e6ad92987e0  release/kernels/unal.by_instr.json.gz
c3872f0bd0f9370c9ab9c3fa74197e9749e3418a5401665b08bc72b6319ff65a  release/kernels/unal.by_unit.json.gz
c7a3b9f286e380e207582e2483248ff68925023fc800785e7c96258d71c4a247  release/kernels/unal.ccvtrace
720f713eb68ef2d574fbbf622ca3604e28963271be5489c82691f1c47d100dc2  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
da3b1f4f5e75f63e17f033810c31137e005d75b30b5ca45b44e7cacdf3c54928  release/kernels/unal.sv-hosted.log
630b757db116b4545f501ac3296a0b6176888fd3856b6f61e387abd04373e395  release/kernels/vadd.by_instr.json.gz
e08f88ba21f445e9b630df57d3c0e1b88e3ce4b9a6638e69a0275feaeaf58bbe  release/kernels/vadd.by_unit.json.gz
71482afab14e228f0554156012b7b478b7c6478030c093f83b2a9d60c510dba6  release/kernels/vadd.ccvtrace
7a41e3e332027907360c57d45c69614ea0afa2047230e5cc63bd63d1ac1770ca  release/kernels/vadd.log
b67b9b431fe032c9ed092afec7d67e4d86efb96acde6774d34c417b6afbf5cb0  release/kernels/vadd.oracle.jsonl
8941b0c04254d7307ba68278f7cc5af1a785b3791350b981d5664acb7be5ed2a  release/kernels/vadd.sv-hosted.log
2ae36a9ee9c0610e74c4282f0d2c737e03a1beeeea48741d40e015b68b751891  release/kernels/vadd4.by_instr.json.gz
7ceabbae8a52ee57adcb81cc174bb4d5761fa870f173153c3f16edde2170aee6  release/kernels/vadd4.by_unit.json.gz
011dbc4a5df563531a5c2406895f0706a0f2a093c46ccc300f75a4d61f740618  release/kernels/vadd4.ccvtrace.gz
8dec94e0eb25c889c4718948f0ba9ddfc4cd8825cae520497d71efb758ed0d48  release/kernels/vadd4.log
73cdf830d3be4018e9d8c7312116a23ceca29bc2927a45d2ce7a7a84f924c021  release/kernels/vadd4.oracle.jsonl
bee9fb77524e75050fa2fe83f49dcb14b425c0f52804986302880fc39eb3bb82  release/kernels/vadd4.sv-hosted.log
9883afd03d15d17ba58d568c4a6f4b464e840ba743cb5d49d4cd6f972fa8d277  release/kernels/vadd6.by_instr.json.gz
3e3ddd27cb6fa9094c853174623e6f3a11955afb2850402f548e7134288245cb  release/kernels/vadd6.by_unit.json.gz
a2f0dfeedf01a495d58ea78ea01d84d234e525cabe87c22dcb9068717e9c2fac  release/kernels/vadd6.ccvtrace.gz
4121ac7a1aef3d994f53172dba19767b2501b03914df9d4a9f5489892943530f  release/kernels/vadd6.log
64e7c524d291900dc9d184ffbd28250dea9d7bea0b08879d2da5afd08d8a4a8c  release/kernels/vadd6.oracle.jsonl
7841fa03398f278d0fd2c8f9c76d95bbf7c1fb616fb8b6c0ef2cd3e81b735536  release/kernels/vadd6.sv-hosted.log
6b82264e1d4caa5aeed6ea9645026c268b46334831c1e308791ddf89a550cc27  release/kernels/vaddslow.by_instr.json.gz
6100a386c52df85b99037cc6b8cd3bd8a1eeda16562b052a0a603d5c983f7aa2  release/kernels/vaddslow.by_unit.json.gz
2df9b0dcaf952073801d865a08ee81a9cd309f328416a0b569ed88a8f5bb5761  release/kernels/vaddslow.ccvtrace
6e5f962ed5070ed1ad805b828968ee3f09bbf33394deae50cab77d7fba6b25f9  release/kernels/vaddslow.log
b2f1c0dd58ee467148527b435eeb60f7f4608395d76a594b56c0c4170fb39b47  release/kernels/vaddslow.oracle.jsonl
984bf35205beaae2f643a31838938699f77344d3cb64b9325d74cb5b1844707a  release/kernels/vaddslow.sv-hosted.log
db643e31d74e5b7feca9380e1e82fcae21478cd10faf342e1f6c66a782a63d12  release/kernels/wait.by_instr.json.gz
4d77dc739fca0b5fcaa6e665f51cef8593d4b12041877c2ef5e64fdbdb69250e  release/kernels/wait.by_unit.json.gz
d1a91e37d844a768f422ab5ae368cb33def20e61fa665cddd9993e67a579b96e  release/kernels/wait.ccvtrace
20d8ceb64b1093ba4510ce4859fd6792440fff2d5e868a2500659d66be723928  release/kernels/wait.log
3fb4eb45b20459da49a7b61badd9736ad5c948a186faa6a4413e33b9b3c781d5  release/kernels/wait.oracle.jsonl
d4e01e68fd707922739911aa8fd31cd3fa0077a65115e48a90e95849badbb1b1  release/kernels/wait.sv-hosted.log
3dd37f3a370e06c6cd75ef0c9c96136b4824ef65819d6bad3be60bfc2d9d5890  release/kernels/waypred.by_instr.json.gz
c826623351d4246ee97352e715e4edf0c7daf6e12c871af1bde679438416f1e1  release/kernels/waypred.by_unit.json.gz
3ca6a5aadc03a8919041381dff5618af0a07e9d9fb01edd7b934fe4ed737eafc  release/kernels/waypred.ccvtrace
9da10f08cbffeef61cfd4b8c56ec7202b072862d5d06c66f1fa95b648fffe37b  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
47467db9ceea4f40a9a2db8aa7c5d125277cfda1d9f2edd6e464740cdd202ea1  release/kernels/waypred.sv-hosted.log
25f2cee6ce092b9d541209fe403b081ee333fb6f9ad8ef17244c72b4c8f40e7f  release/kernels/winbank.by_instr.json.gz
a902c43de8da9cb0fdeed66bf449de6cf6f35e92734d9bcba770f75b455633da  release/kernels/winbank.by_unit.json.gz
57b8d01c53d34ee31debd5ddf76dd612d8cdaedbc6dbb260cd38825425e47f78  release/kernels/winbank.ccvtrace
6a48a84e7dec929364928ff3ba686a8bbbe13f1887292a2959d61e9e6dbce305  release/kernels/winbank.log
1600732a337fda0f06a256df8e47a32dfc9319899010c6ad185483fb09ee309e  release/kernels/winbank.oracle.jsonl
fa42dcdb55c489405f1192af2beb0e83e1fa87690eb994609a3a4bd4ea937294  release/kernels/winbank.sv-hosted.log
64a4b7818ac341dad73b489cb4bd34e05b51f131cbd0bdb1c04e5e0292b11276  release/verify.log
8e9fe337d148c87988221bc367f18c87982f18a3aec8018ce33a2694cbcea9e4  release/wiring.txt
```
