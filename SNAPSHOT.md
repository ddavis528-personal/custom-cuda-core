# Snapshot snapshot-2026-12-25-06245ba

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-b38c7f66-le34d0` at `06245bab4a0b3f9d31f675043df837420787e914`, and this branch is rebuilt from source by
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
| Source | `ccr-b38c7f66-le34d0` @ `06245bab4a0b3f9d31f675043df837420787e914` |
| Built | 2026-12-25 (UTC) |
| Gate | `tools/verify.sh`: PASS |
| Compiler snapshot | custom-cuda-complier `release` @ `b79c766945e148480ea9161329443cfb2f22e108` (source `57f6e67d5aadfcdf4aca5a57b5f8fc2a91d9deb8`) |
| Verilator | Verilator 5.052 2026-09-05 rev v5.052 |
| Icarus | Icarus Verilog version 12.0 (stable) () |
| Yosys | Yosys 0.71 (git sha1 b4c586fd3, Release, GNU /usr/bin/c++ 13.3.0) |

## Kernels

| Kernel | Result |
|---|---|
| `addrhigh` | `name=addrhigh finished=1 cycles=1260 from_fetch=186 retired=5 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/71 violations=0` |
| `addrlimit` | `name=addrlimit finished=1 cycles=1271 from_fetch=197 retired=5 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/71 violations=0` |
| `addrneg` | `name=addrneg finished=1 cycles=1258 from_fetch=184 retired=1 issue_groups=2 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=30/71 violations=0` |
| `atom` | `name=atom finished=1 cycles=10041 from_fetch=8967 retired=29 issue_groups=29 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/71 violations=0` |
| `atomf` | `name=atomf finished=1 cycles=5852 from_fetch=4778 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/71 violations=0` |
| `atomhold` | `name=atomhold finished=1 cycles=3355 from_fetch=2281 retired=22 issue_groups=22 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/71 violations=0` |
| `atomkill` | `name=atomkill finished=1 cycles=12555 from_fetch=11481 retired=1652 issue_groups=1652 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=52/71 violations=0` |
| `bankgrp` | `name=bankgrp finished=1 cycles=1311 from_fetch=237 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/71 violations=0` |
| `banklose8` | `name=banklose8 finished=1 cycles=1401 from_fetch=327 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/71 violations=0` |
| `barinitf` | `name=barinitf finished=1 cycles=1262 from_fetch=188 retired=5 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=37/71 violations=0` |
| `borrow` | `name=borrow finished=1 cycles=1278 from_fetch=204 retired=7 issue_groups=7 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/71 violations=0` |
| `brs` | `name=brs finished=1 cycles=1274 from_fetch=200 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/71 violations=0` |
| `byp` | `name=byp finished=1 cycles=1305 from_fetch=231 retired=14 issue_groups=14 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/71 violations=0` |
| `callret` | `name=callret finished=1 cycles=1457 from_fetch=383 retired=40 issue_groups=40 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=37/71 violations=0` |
| `cas` | `name=cas finished=1 cycles=8219 from_fetch=7145 retired=56 issue_groups=56 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/71 violations=0` |
| `chains` | `name=chains finished=1 cycles=1271 from_fetch=197 retired=29 issue_groups=29 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/71 violations=0` |
| `coll` | `name=coll finished=1 cycles=1253 from_fetch=179 retired=24 issue_groups=24 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/71 violations=0` |
| `contend` | `name=contend finished=1 cycles=7329 from_fetch=6255 retired=7104 issue_groups=7104 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/71 violations=0` |
| `div` | `name=div finished=1 cycles=2153 from_fetch=1079 retired=144 issue_groups=144 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/71 violations=0` |
| `divchw` | `name=divchw finished=1 cycles=1292 from_fetch=218 retired=5 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=28/71 violations=0` |
| `divtail` | `name=divtail finished=1 cycles=1817 from_fetch=743 retired=96 issue_groups=96 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/71 violations=0` |
| `divtail2` | `name=divtail2 finished=1 cycles=2693 from_fetch=1619 retired=366 issue_groups=366 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/71 violations=0` |
| `fence` | `name=fence finished=1 cycles=1261 from_fetch=187 retired=7 issue_groups=7 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/71 violations=0` |
| `gather` | `name=gather finished=1 cycles=1464 from_fetch=390 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/71 violations=0` |
| `hit` | `name=hit finished=1 cycles=1416 from_fetch=342 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/71 violations=0` |
| `lanectx` | `name=lanectx finished=1 cycles=1248 from_fetch=174 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/71 violations=0` |
| `lanectx2` | `name=lanectx2 finished=1 cycles=1375 from_fetch=301 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/71 violations=0` |
| `late` | `name=late finished=1 cycles=1366 from_fetch=292 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/71 violations=0` |
| `ldpar` | `name=ldpar finished=1 cycles=1351 from_fetch=277 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/71 violations=0` |
| `lnorm1` | `name=lnorm1 finished=1 cycles=3906 from_fetch=2832 retired=526 issue_groups=526 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=44/71 violations=0` |
| `localsp` | `name=localsp finished=1 cycles=1526 from_fetch=452 retired=40 issue_groups=40 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/71 violations=0` |
| `loop` | `name=loop finished=1 cycles=4017 from_fetch=2943 retired=407 issue_groups=407 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/71 violations=0` |
| `merge` | `name=merge finished=1 cycles=1246 from_fetch=172 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/71 violations=0` |
| `missrun` | `name=missrun finished=1 cycles=1308 from_fetch=234 retired=28 issue_groups=28 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/71 violations=0` |
| `mload` | `name=mload finished=1 cycles=1298 from_fetch=224 retired=11 issue_groups=11 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/71 violations=0` |
| `mlp` | `name=mlp finished=1 cycles=1313 from_fetch=239 retired=21 issue_groups=21 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/71 violations=0` |
| `mwmiss` | `name=mwmiss finished=1 cycles=1693 from_fetch=619 retired=88 issue_groups=88 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/71 violations=0` |
| `narrowadd` | `name=narrowadd finished=1 cycles=1426 from_fetch=352 retired=21 issue_groups=21 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/71 violations=0` |
| `pgcross` | `name=pgcross finished=1 cycles=1359 from_fetch=285 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/71 violations=0` |
| `pguard` | `name=pguard finished=1 cycles=1265 from_fetch=191 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/71 violations=0` |
| `plog` | `name=plog finished=1 cycles=1246 from_fetch=172 retired=11 issue_groups=11 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/71 violations=0` |
| `pmovdiv` | `name=pmovdiv finished=1 cycles=1279 from_fetch=205 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=28/71 violations=0` |
| `predkill` | `name=predkill finished=1 cycles=2425 from_fetch=1351 retired=23 issue_groups=24 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/71 violations=0` |
| `predlane` | `name=predlane finished=1 cycles=2107 from_fetch=1033 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/71 violations=0` |
| `predmerge` | `name=predmerge finished=1 cycles=2120 from_fetch=1046 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/71 violations=0` |
| `predspill` | `name=predspill finished=1 cycles=2152 from_fetch=1078 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/71 violations=0` |
| `predswap` | `name=predswap finished=1 cycles=2385 from_fetch=1311 retired=46 issue_groups=46 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/71 violations=0` |
| `privwin` | `name=privwin finished=1 cycles=1375 from_fetch=301 retired=52 issue_groups=52 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/71 violations=0` |
| `provswap` | `name=provswap finished=1 cycles=3266 from_fetch=2192 retired=978 issue_groups=978 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=53/71 violations=0` |
| `retmiss` | `name=retmiss finished=1 cycles=1389 from_fetch=315 retired=19 issue_groups=19 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/71 violations=0` |
| `roconst` | `name=roconst finished=1 cycles=1253 from_fetch=179 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/71 violations=0` |
| `rogated` | `name=rogated finished=1 cycles=1273 from_fetch=199 retired=7 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/71 violations=0` |
| `rokill` | `name=rokill finished=1 cycles=1667 from_fetch=593 retired=41 issue_groups=4536 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/71 violations=0` |
| `rokilllane` | `name=rokilllane finished=1 cycles=2776 from_fetch=1702 retired=924 issue_groups=10674 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/71 violations=0` |
| `rolaunch` | `name=rolaunch finished=1 cycles=1251 from_fetch=177 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/71 violations=0` |
| `rolimit` | `name=rolimit finished=1 cycles=1253 from_fetch=179 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/71 violations=0` |
| `roload` | `name=roload finished=1 cycles=1291 from_fetch=217 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/71 violations=0` |
| `rope` | `name=rope finished=1 cycles=2040 from_fetch=966 retired=354 issue_groups=354 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/71 violations=0` |
| `ropediv` | `name=ropediv finished=1 cycles=2212 from_fetch=1138 retired=203 issue_groups=203 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/71 violations=0` |
| `sel` | `name=sel finished=1 cycles=1255 from_fetch=181 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/71 violations=0` |
| `sized` | `name=sized finished=1 cycles=2123 from_fetch=1049 retired=25 issue_groups=25 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/71 violations=0` |
| `slotform` | `name=slotform finished=1 cycles=1606 from_fetch=532 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/71 violations=0` |
| `spinwait` | `name=spinwait finished=1 cycles=3231 from_fetch=2157 retired=211 issue_groups=211 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/71 violations=0` |
| `spmbank` | `name=spmbank finished=1 cycles=1361 from_fetch=287 retired=13 issue_groups=13 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/71 violations=0` |
| `spmlast` | `name=spmlast finished=1 cycles=1385 from_fetch=311 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/71 violations=0` |
| `spmrmw` | `name=spmrmw finished=1 cycles=1336 from_fetch=262 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/71 violations=0` |
| `srd` | `name=srd finished=1 cycles=1248 from_fetch=174 retired=6 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/71 violations=0` |
| `stall` | `name=stall finished=1 cycles=1747 from_fetch=673 retired=116 issue_groups=116 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/71 violations=0` |
| `stream` | `name=stream finished=1 cycles=4464 from_fetch=3390 retired=1776 issue_groups=1776 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=53/71 violations=0` |
| `swap` | `name=swap finished=1 cycles=2003 from_fetch=929 retired=174 issue_groups=174 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=52/71 violations=0` |
| `transp4` | `name=transp4 finished=1 cycles=2408 from_fetch=1334 retired=976 issue_groups=976 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=44/71 violations=0` |
| `unal` | `name=unal finished=1 cycles=1343 from_fetch=269 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/71 violations=0` |
| `vadd` | `name=vadd finished=1 cycles=1363 from_fetch=289 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/71 violations=0` |
| `vadd4` | `name=vadd4 finished=1 cycles=1750 from_fetch=676 retired=68 issue_groups=68 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/71 violations=0` |
| `vadd6` | `name=vadd6 finished=1 cycles=2006 from_fetch=932 retired=102 issue_groups=102 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/71 violations=0` |
| `vaddslow` | `name=vaddslow finished=1 cycles=1738 from_fetch=664 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/71 violations=0` |
| `wait` | `name=wait finished=1 cycles=1309 from_fetch=235 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=37/71 violations=0` |
| `waypred` | `name=waypred finished=1 cycles=1418 from_fetch=344 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/71 violations=0` |
| `winbank` | `name=winbank finished=1 cycles=1311 from_fetch=237 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/71 violations=0` |

## Manifest of release/

```
55a361301ce5353a17b97ae66541b14f13bcffc8912838301a23acc507130cf6  release/kernels/addrhigh.by_instr.json.gz
95237c968f0b905f6a6394d20ddd6c44f1591e19d8b0fa0b64026c609a617fb6  release/kernels/addrhigh.by_unit.json.gz
38a1c6bfb2ba065396b66ed95f77044f120dcc9e43c86c1771a766aa494dbc27  release/kernels/addrhigh.ccvtrace
a814cb947b5d5d1db28fa6206f9a39f45750a92e3da0aede918885cb282573f0  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
c076aed0d2c78ae506f4c34351b55064c89010b8e627251a2ea29da677ca2de5  release/kernels/addrhigh.sv-hosted.log
076e38a30bba9174b2b92bfd2846b86fe6531e759022fc2012eccb85ee323465  release/kernels/addrlimit.by_instr.json
dd95f2e8dca182cd5cbe87a64022f793427d2959746e1af4926a8c8d55fc26db  release/kernels/addrlimit.by_unit.json
175df361dd6d03b456006c5226a508a26743778c61a3c6ee22b831a69104ae5d  release/kernels/addrlimit.ccvtrace
a595194f2c889b32c08ddff355d15b70e179465b5cdc547cdb0eb8a594335b18  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
4d650bf200d5554477fdd969467e5f7cda16b496629e0ab44e7e274d71658cc2  release/kernels/addrlimit.sv-hosted.log
7c2baa64c31a88353a459ecd2056b2fdc2774cbcc5908f0487751477182038ef  release/kernels/addrneg.by_instr.json
0b131a67a6fd676f75266948d0cc3dcd8614652d461c2f4d7efd797c59fa3232  release/kernels/addrneg.by_unit.json
3ebb9539bf12d6722ac502fbc4738aeae8fe7f2eca29ab84ff719fa98b4e13be  release/kernels/addrneg.ccvtrace
513f61682a37e484a296f2071974f6438e0cd84fba1818d0c50a03201f1245ee  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
81cb7f1714b7e4c662c19bbf12c14ae7ba4d66e992dc9417e2e0016877e6ef25  release/kernels/addrneg.sv-hosted.log
fd5622dd2afa7452d4d5ad5b62075c376b77551ca03d9541be24b61c3dc27852  release/kernels/atom.by_instr.json.gz
1af6467fee8f7e971822ac0cec150c0b81a25ec3a474890b07b8baf9e43d55d2  release/kernels/atom.by_unit.json.gz
e2a272f8245255a35a027a78a7db854d0392a5910a9c92ab7c3b93b0f31990f9  release/kernels/atom.ccvtrace.gz
f5c797e49982a83cef9c6b67c3eb6a35c1bc3415860f4942f3795cac542600f1  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
205b20d3b462f7613aea6c9e92b756363a8e2100353848497bd15bcc735e31ff  release/kernels/atom.sv-hosted.log
12aa1196f70c1385c93814d57b9e4051df79f3154c3d9586404ecefcfc6d01ea  release/kernels/atomf.by_instr.json.gz
1285077b46ead547d605d3553408a01d6003e6872ed8a6f0b8446472de0aebbc  release/kernels/atomf.by_unit.json.gz
ccd1a573b221f1b17065bf10abb50d19830bca674f35f48982337609e21375c0  release/kernels/atomf.ccvtrace.gz
ba651f76e71b7d9c9835f15cc68c23a112a5b69c6c876dbd7529c73f0150a4de  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
3c0ee40b6864a9da217a10bc657b6cf8cde643605f80dc7027720c9f6fe40181  release/kernels/atomf.sv-hosted.log
a6566797527fc08e64e5f1c9e69a2f01af70a56a1915b476d3bcb2f3988212ae  release/kernels/atomhold.by_instr.json.gz
f7cea79aff2dc83ad4c5bafd76eef955dda9cd9cefe52cb4371de6bc75e0991e  release/kernels/atomhold.by_unit.json.gz
09bebcf473d89676f0af8db49e6fbb8610e67a8cf0460798b53de37c1668da45  release/kernels/atomhold.ccvtrace.gz
8fc7f49f24c92866440293f336a6f9fa515566ec7c1ae2e4b901ec22df7d69e1  release/kernels/atomhold.log
e6e55bb546b3d5c962af209523efaef5bba08f2ec62d4796630670677de643f2  release/kernels/atomhold.oracle.jsonl
d447772dba4efd2482361df067f3575e94e41b645cd3a1991346d1c2b459b43b  release/kernels/atomhold.sv-hosted.log
94e59dd1a16a8418b6eb9f017e1d02c78a51c6c4149d35c510ecc50f60d64edb  release/kernels/atomkill.by_instr.json.gz
e89b39849ec83dd6c31c3994a01e5f0f508978a57db679859067dc30ccdec835  release/kernels/atomkill.by_unit.json.gz
4472ec58f523a7bdb9d18d24e1dc2e05b8f9bc52847bd90a6cd2e42cf48df896  release/kernels/atomkill.ccvtrace.gz
b9a480b91fb88825c4540f63dda99da36602d272308fc689e704564448e85cd6  release/kernels/atomkill.log
4e23d78a339c9cc325647c40cc6f76c349bab146e49a87a199de433129dcc2f5  release/kernels/atomkill.oracle.jsonl
d5665a088a4d39e40c1eff09a095d3095cd93455b860bd575735f94bd1cbac0d  release/kernels/atomkill.sv-hosted.log
87359b8801281cd67e138534b51a4f4c59b530449db4c98a972155f8c57ae17a  release/kernels/bankgrp.by_instr.json.gz
5b059533d2ee386ad63d53727baf5302c8bebc973c926e79437fa0687734d1a3  release/kernels/bankgrp.by_unit.json.gz
8fd0cd3321508deffdd662c4d10be783a25f5ad8706c107e4a96cf65a2e62f35  release/kernels/bankgrp.ccvtrace
8ba3d30a61b9dad13e23f061a4cfd78bbf97de207eb88f340c4344d99fa4ab95  release/kernels/bankgrp.log
8fb64f3fe0cc9d90baecbddc190be1e5b12cca6b3468157e98f2939eae74bb2b  release/kernels/bankgrp.oracle.jsonl
16916fd1bb3b81e8abcd1057abcc21fbc24c5f7b3edfe663529530aa9f728ebe  release/kernels/bankgrp.sv-hosted.log
0af5706c5141767ce90c7f0b313ac7c7615d53714a0682198665a0079f5df7a4  release/kernels/banklose8.by_instr.json.gz
baf6372d2e171441e4ade0b02ca140def57909995adf8a2b6fd32c4f561fc338  release/kernels/banklose8.by_unit.json.gz
80c2cc2175a2b8e3fdf6cb5c6817c397ed8a7e35a0f1d1b454b0be6f259720fa  release/kernels/banklose8.ccvtrace
69f94c601c431690a9b1cb16af2c1104785793408cfd3c2e581ccc534a43dd16  release/kernels/banklose8.log
48097abc80fc9b5d8559ef3c4465c0bc58a7a5382e23734704942b2f10fa50c2  release/kernels/banklose8.oracle.jsonl
5358fac9ba622e09e04b461cf02afc2385b7f827978ccfd9fc2f8168386ba8e1  release/kernels/banklose8.sv-hosted.log
178f7002f8d1cc5e93b6b8f033488e5fe7e96661830e7d9d3ee0bcfcf636b12a  release/kernels/barinitf.by_instr.json.gz
a0a6fcd51f83b497336f3a5506e6e7afe5996b118d48950e0144aff95278cece  release/kernels/barinitf.by_unit.json.gz
8520513480394952dd85b7e8ae883ff16172a19739f0ba44bc99d56ae65207d9  release/kernels/barinitf.ccvtrace
769622677ced5638f8c051fe59f563d30e40d5cf7ee03cdcee00ce501d2e3198  release/kernels/barinitf.log
5f5cdba696e0fe945ec31f47822000caa5506effcc2f1ed51730590feff67443  release/kernels/barinitf.oracle.jsonl
326ef9cd8fc0e6348778843c565f2e6060f03acaee90c1349bdd7d33f3e2f787  release/kernels/barinitf.sv-hosted.log
163e1160ea670e3929500e8e331b7a741b53bc03d128b3fc488385ff814c095e  release/kernels/borrow.by_instr.json.gz
f36ef5d0649ad8adb0fae4ba485175ff1ed5adbaa4f3e5a4e1abd94848428196  release/kernels/borrow.by_unit.json.gz
bd268a97d5d7f01355c982d505bb22e0f095251da89c966e9ad70b2bfb4a3b16  release/kernels/borrow.ccvtrace
8dea8c402d6a0fb88a66d3cbe6f3728d68dec2425a972c0253361c6d45806669  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
5e7c134324b1f21607c849f02ef310102a131f775d0ffd0c3e9e0d5211c7019e  release/kernels/borrow.sv-hosted.log
53e17e670a2f7ea0f7c956c4f64fcbc3b5158086e0e42ccba521740a9423ffa0  release/kernels/brs.by_instr.json.gz
1be0711573deb65e296fd87eccefc43a35ba39a49f080e0390f1ee57082a43f6  release/kernels/brs.by_unit.json.gz
1f3fc0d0cd2df2df6c493d533c3501a53d9b750652869820f99ebe0f0fe4810b  release/kernels/brs.ccvtrace
aab5bb2312bcd0eb258280e4b6a9287996164e5ee1f3a9c402f39aeb9a7bd2e9  release/kernels/brs.log
9d425d5a76ecfeb8b172df677e2611e8a1a02c02a8e658488f7c5ea0d29a7ada  release/kernels/brs.oracle.jsonl
6d1de13f8230432cf470568b20ccdcdbee34ebe193b9d6feeae22ae4497a3e8d  release/kernels/brs.sv-hosted.log
fdfc461d7dbfa6aea034db9334d58a618382b2150957bb94e4a553f865b4fae6  release/kernels/byp.by_instr.json.gz
7592c01e746330ad375d30e5e3d0295e581bed89ba90353cf0a7a8648619a1cd  release/kernels/byp.by_unit.json.gz
e50e4f259b00449d73aab30efe728ea4199d1a23a6ad1e11442257f2b5c962d5  release/kernels/byp.ccvtrace
a27750ddf21f764a7f10aa8ea5290e668f537c891b56b1195999f38e31f2ea8d  release/kernels/byp.log
ab6cba767a11b6651c6e47041d142da3a4ad85d20f3e9377fc4cf03684cb4ddc  release/kernels/byp.oracle.jsonl
16e741dae149a2503b5d349b39e204d510e9d895c10c441237ad5cc62980c6c2  release/kernels/byp.sv-hosted.log
9ccc2274b68ebcd53505f9b83b0eb41ab562eb4e28c75141a10086288588cfae  release/kernels/callret.by_instr.json.gz
4f9d8733986ddca53036bcc96ab16cabbb16af79502e396f0c4805b0ffe8d898  release/kernels/callret.by_unit.json.gz
6c9e86fb7e463d1efa790faa0baec838ebe3f0662d3675c4f6c22ba32bbbb5cf  release/kernels/callret.ccvtrace
c43c0b7e54aa4f27a8c4d206e750539b1faad808af4d47ca212193e52e8d7e28  release/kernels/callret.log
4b46bcf44a1a0817c2f8c719f8655950fbdc2230ac468f9e4798d213e0d12324  release/kernels/callret.oracle.jsonl
2149e58b9a74f12c63bffb9bb384f34cf90925ef43e3302f09293725c489f3c0  release/kernels/callret.sv-hosted.log
840cd03ed87243cee7eba6785ee2bc2fdb795e6b1e6f5793126b94e19f97f3a5  release/kernels/cas.by_instr.json.gz
bfb9829f790b5af05a6549b0359e4b65e1dba2b796283069f9f06befc0352973  release/kernels/cas.by_unit.json.gz
23dfd5c4b155dcbc4470b2a9a4d73ab26cb8c5be8731c55be51ced300e0ab872  release/kernels/cas.ccvtrace.gz
9a8ebc34402716b223474c7c694e9d2a3299b20d69ce04ce3e5b090d7500579b  release/kernels/cas.log
4ef826ab82fdbcb257af58875b44cb922407d28220104c5c1dc60f3e0d6014a0  release/kernels/cas.oracle.jsonl
839c0d744074dd7e20484bbe0bc7c07ca765baa2be7a5f269c115d636d1fe9e9  release/kernels/cas.sv-hosted.log
29c526565482a7dbf335db12346b5a14f61beb1a315ace25e33a0af7c7d391dd  release/kernels/chains.by_instr.json.gz
e6d8d1adcc81b01af4d1c924814d364617d4bdac3ee97224299e225e3c31d6e9  release/kernels/chains.by_unit.json.gz
145fef4efb59acb0f0fc77420734d7140431743bfe6b395cee125a153eb4f449  release/kernels/chains.ccvtrace
68ad5d0dadf98b4ba740ae8892f2a098f7f85dffee50e7390b53e88e6cc2495d  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
8a2481f9d9de9b70adbd8e97f98b5e546b9b5f1e8f1c1e3b4ca4eebe958de58f  release/kernels/chains.sv-hosted.log
d5ddb92dd78381a0de210cdc7783cc3d757bf74ddba09dfe06b83f68826f405a  release/kernels/coll.by_instr.json.gz
adb13b7f06e9f32e9c560d76d22b10e8077079aa38ecdc1828d8ccb4671201d6  release/kernels/coll.by_unit.json.gz
0c936adc75efa62e074f3e0939d0f9dcbdc60286b72e8bcee6ce10048a640ca4  release/kernels/coll.ccvtrace
bf2b7553a28032defb005ac969c84d79bc6858034a88ffa029ea0dbfe4d3fb1e  release/kernels/coll.log
23e344f0dc1b5b2b9e85c1f1e3b34c626a621b1c9d5218ce7ab8f60b61b3dbca  release/kernels/coll.oracle.jsonl
a33765da29fa64f95ee18a61b5f1e68762a65ce0f4289ade16257d183604236c  release/kernels/coll.sv-hosted.log
3d4ede23bf93843efc31883f2167e6f861aff7d6113fe281be8403f95ea413b5  release/kernels/contend.by_instr.json.gz
19b4c5099fd5f868ffcf124dea4f7836a9d8bfa104591b053429dd8e90b2be83  release/kernels/contend.by_unit.json.gz
d1158215d7b7e9213c59bc013a630370d41154c1d49da3b64c63699b8c7b6030  release/kernels/contend.ccvtrace.gz
dce90affe7172f9758207e9e30be3f624270561185ec27c1ae0b5f6e114318b4  release/kernels/contend.log
1c408e87e2385d070dea3f70482b6864ac1208d89b1d402556e8d2a6c1ca6319  release/kernels/contend.oracle.jsonl
dbffbc7d37cf793532249644a8ab93bfc5a17d67819f6ac3fc3b81242aee3dc0  release/kernels/contend.sv-hosted.log
c4de0d5cd497a4697630bbfee49315afc0734d30e0d8860a8404adde1bc5bce7  release/kernels/div.by_instr.json.gz
df8c9e2748e64248db57dc769cfa827d17d705714b41210d8e1c3ac277433f92  release/kernels/div.by_unit.json.gz
ca11077c10fafbdf192e6eaab7e4fb0edb1e600c4767ec331486af47f618b2d9  release/kernels/div.ccvtrace.gz
5c4efe433f2f00e5fa446454f80cc7fa28596b73517b95c257a7dcf5524cdfba  release/kernels/div.log
cccf56cf4d6ce370ecdd4c3bde78b452e84061c767c64d45b7a63f495bc9be7b  release/kernels/div.oracle.jsonl
e9d451542552a5dd764fa744e64777e2fa12463ebc7a37ce8225dc415025a7d5  release/kernels/div.sv-hosted.log
434781f8aefc35d09ef3b3fd7261d0529b21a802ed7b62c1f3df3577de410f6f  release/kernels/divchw.by_instr.json.gz
401db07cfc4da1510c61f38bdd2c6361ae470c95707cd0df98e17e8a2654ee65  release/kernels/divchw.by_unit.json.gz
2dbb5c924e83bdc847c9c60cb0d927163c5b37a2527de6246516e891196a9d01  release/kernels/divchw.ccvtrace
f9c3b9922d731b3c6035ed3cfbab34582bbe2aff95be35326277afaf49f01179  release/kernels/divchw.log
d83c050064d38536342d08ba639aa7126ca6c006ad04671a8a2f124f353f5fd2  release/kernels/divchw.oracle.jsonl
42a6dce0a59fe2f8e46c168c0cdbafa46f9456f6dc906bfc2fd0100178f4c4c0  release/kernels/divchw.sv-hosted.log
34fd1916b29e895e4eac74b24f6f8ed7e832d932eef12408344349cdaaa69283  release/kernels/divtail.by_instr.json.gz
f1e37f9ef4a02dc22273b80d0257038b84048679f984af73fcf8e9d68a084506  release/kernels/divtail.by_unit.json.gz
aeb02c62fa86d295c7aa4d0d4d5633ea3e67b4228ac448fcbed340bc534949ed  release/kernels/divtail.ccvtrace.gz
810ac4232d11f62d223815e133e21abba18bd984e392ddf9e251082c22744f23  release/kernels/divtail.log
961bef320919bf98bf91a758691479124d7fd4e31c39a0a210356dccc4d3f2df  release/kernels/divtail.oracle.jsonl
0bd3a0eec3427179b73381e28efb760c7312ca66b48821aeea7332bd905dad46  release/kernels/divtail.sv-hosted.log
0bfee6cb559972857a8e31cfb082999bd4f58585cd68b84cc74ddd79f84d2567  release/kernels/divtail2.by_instr.json.gz
5fee574e89f1906318f6fc1f86f87763b3b4bc96ceb33b344cea7d9d441db2c9  release/kernels/divtail2.by_unit.json.gz
185b4e004e2e2083c6316f3be8634e3d757338a6b98fc0ee6423b1a0cd44ef75  release/kernels/divtail2.ccvtrace.gz
481181ba6fe447f00a4d963c77f87ccda3dba4c603b8afa8acb1baa7264e71ee  release/kernels/divtail2.log
fb5d732fcb6cae18ac0d6db597a8a2ce050fb1278bf27e63c194d3dac957af28  release/kernels/divtail2.oracle.jsonl
5b8caf658c2c76e35f92b99de0b71338ce3b3a5052ba9fb137218c209dca28d9  release/kernels/divtail2.sv-hosted.log
9b1988e425d869ed19484be7eb1281b7ed9b0b6b6e01ef97895c08a503e9bacc  release/kernels/fence.by_instr.json
3f40e6348adb0473dd604a3844c188bca9b86ce53cacb57023ab7c95add7765e  release/kernels/fence.by_unit.json.gz
f2e689801c41d59e0231cd1acdc562330047411622d6f2bdf20ad3d95d0b9811  release/kernels/fence.ccvtrace
ab4420403260402534eb30f1e6c84594bb5225d3afbc1261e48a455bf0bc5a0a  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
fbbf0fd5b5a0e319ef49835f30a0cbfd1a6fcafecd140764a4508d4654f7230b  release/kernels/fence.sv-hosted.log
45877bd12cbc1aa7d326efd2ebefaa72beccdbdd351a5f85b705c0d8ce7f071c  release/kernels/gather.by_instr.json.gz
d60708fb2722845c2fbba2a5bec812fcc1b283729d11249f5e6f1a1157113155  release/kernels/gather.by_unit.json.gz
06884fe5085652cf76922feebdc98db0047c90c9419e701afeccec476ba8f2b9  release/kernels/gather.ccvtrace
d890345f7bb20e0fcf4a82b9548326b9a59494892213df2170f1903d09553d24  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
0c35b731a45c331e193d35b6ef238aa33abab9232e069390a3bdd25d554ead6f  release/kernels/gather.sv-hosted.log
6680d6b1a445481113bb90f986eefb97c21e57ce35aac04f8389c806f8c0e189  release/kernels/hit.by_instr.json.gz
c8e0970f0b27f1dd46453cfa6614929955232deec0e1b6e1269c4af81c0bfacf  release/kernels/hit.by_unit.json.gz
d6b70e522d8a0065778663e8d9986786191a839e5415f729918133268e3e3d24  release/kernels/hit.ccvtrace
048a60993dc32ee5af736525cf8276293142cdd04383eec628317cccd4a08943  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
462dea96a717ff45daf3276972c559a9c3a979cc139e27ae769899d2790fd0eb  release/kernels/hit.sv-hosted.log
24454fb0ed581f9ebb3c9b36fe2d4903ed4b4f34551671e91d42505b7b33521c  release/kernels/lanectx.by_instr.json.gz
b82d4aa86e35435df433f2566122e25a4edc7b180233ed8247ebc541c0727b65  release/kernels/lanectx.by_unit.json.gz
8baf9ce6d622e1bb4bda6ab907992c2e3cec1bbdda98b9ef2c0400201d7ce745  release/kernels/lanectx.ccvtrace
9c0f54370291ba2d4d8834ae04d8d5098a135a357d56c59c1eef4617651ec9af  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
c4ac119e3b8f4a274442498354dbda5f73ff50aecc8e4d4e5b699b110ccbe842  release/kernels/lanectx.sv-hosted.log
dcb18f4ae7ab08ce8c603857952126a65bb317058358b6fb283eafd23535fe7e  release/kernels/lanectx2.by_instr.json.gz
a320d60f514a82d3b9c4457e618e8aab74141eb557674fde78dbe9f32be27a76  release/kernels/lanectx2.by_unit.json.gz
49738b584a93a5d9fbb6b6facdff98254c05c68e00f4d324494fea6cc3e96d5a  release/kernels/lanectx2.ccvtrace
aec51fcea136c686551dd918c2ef500fe8993acd8bf3983308cbf6aaf806e41b  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
a8f95ffc6a8f07bd2fe39ee8f47ccda245e020021706e4989d243df86515ba6a  release/kernels/lanectx2.sv-hosted.log
9c130aa02f6c46f50a8545a830abe4f8ea42d22bd47a96c73b66dfaf575741cc  release/kernels/late.by_instr.json.gz
b945ef97bcfc86511464e2c079d84f1c41d6cf59422d3352cad72e1f26e3fb80  release/kernels/late.by_unit.json.gz
3894af9c755b73370ab6d3b4c84ff7d0fb0286b9d33f6fd8b43ff77969e7a0fc  release/kernels/late.ccvtrace
f6e206cd69587ea899ca03a1314d24553481b10f24e7d051c34d450e68d9b5a5  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
94d50b0cc018c376385e286113f166815d21e0b2884876c97f2bdf9d66e5a126  release/kernels/late.sv-hosted.log
ce0873df4d720e7ea47be8102d8bae42acd59b4ea3dec9686260f5a4921f1fa5  release/kernels/ldpar.by_instr.json.gz
218b78b445b8421ed1ba2d1604ee4b86c35117d7574588ca36d5d19792aa9069  release/kernels/ldpar.by_unit.json.gz
4fea9fd6c49c883cb1a3c6e26df435e96da40e8981cf03bac24fb957ebb392c8  release/kernels/ldpar.ccvtrace
b9415390564e662a7f5c4de1ed4368e174ccaaa92ca49bffbb5cfcd2fbef7968  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
c02563cccad1996a94a87bcd8061606c7af8dbeba4af5afc1353302c1691c906  release/kernels/ldpar.sv-hosted.log
137d4e152788f6a068858a09ead015fb6e589288b403d938696d2294d474d587  release/kernels/lnorm1.by_instr.json.gz
5b1d1a767fa37e66b7ac8dd590f34f66169f8aa7f98061efafd7d786b3937f30  release/kernels/lnorm1.by_unit.json.gz
b7a8a3b338103d2ab99b55b21fb7c6901491836b480d9dbf8149fb341de422d5  release/kernels/lnorm1.ccvtrace.gz
f82dfeea440e8e75f6cd18301e24d57137629854c672891c72b36984d3414890  release/kernels/lnorm1.log
0560d358567beba7a91dc402d63be993d8e47b1fa6edda42bf6f0000f784c568  release/kernels/lnorm1.oracle.jsonl
7e80ffe529d13f5101e81b6ed2957e630ecb34417fddda970e71c07328e2da38  release/kernels/lnorm1.sv-hosted.log
1674419b81cd3e24f437db66076202c3bf05c579eb15a32896c10961d01e7165  release/kernels/localsp.by_instr.json.gz
185842254a63d75de3e0a7504bfe3fadc22ad709eb138cca54f69a66d767eb40  release/kernels/localsp.by_unit.json.gz
2debee2d37d964c21dbc77482732a0f4e094a5dafcffbfd2ff022ce2f84f921f  release/kernels/localsp.ccvtrace
14040d6a70d9d0992c97e45207612fe0cfb3196e40087f5d3a5aa48b67bc3255  release/kernels/localsp.log
838201be0a5ffc6f0c09659108ae76cfa47abacb8808dd0e79d194089eb7fcae  release/kernels/localsp.oracle.jsonl
09cf8c07432bc2644954af0b212f1deab2db871eefa13511f2b926d4cfe39431  release/kernels/localsp.sv-hosted.log
51b4a009c3609114f03da93605443999598feb9e99a0d7a75d6545fba1b8325f  release/kernels/loop.by_instr.json.gz
62e057328acc8116484d7b0b9acb27316b1a4ffe4693df5bb58cd61f7666c7dc  release/kernels/loop.by_unit.json.gz
4cadc618b4d5f676573c640085b0562693c48a0783ed43fa5e28fbeafcfea78f  release/kernels/loop.ccvtrace.gz
ad2d03754c30bb2ce157f298022a0f26f4ffddd3c3ceb9f76b8798262d4ba112  release/kernels/loop.log
f86c35c22ffc21c65b04e75943852ba71c33d450d97356282eb0ef950f91eafc  release/kernels/loop.oracle.jsonl
8a0430313a7b015a81033439137ba05458e7676f23473e780dfa1c2506f25e75  release/kernels/loop.sv-hosted.log
8cffc4b677a340bdcc829a4c9a0eea35889fb1a24c27952062211a9e04e3ac8c  release/kernels/merge.by_instr.json.gz
7ae2072b58e9444672a5ababe111e7321890914a8aa7d79bd13431538d88ca29  release/kernels/merge.by_unit.json.gz
624318b617bdc37b1665a63fffc6a10c03c891093b67a4ad506054f5710828a3  release/kernels/merge.ccvtrace
695cff446b8b79adbf7c9d36f60c3e8203ded5ca06978a9d7942bf4216e2c50c  release/kernels/merge.log
66f129f485a925ea5e6a6623b04e6af664baaa3f1a55f1eaacd083f7f97fafda  release/kernels/merge.oracle.jsonl
13e428415c344e2394a06f64c256edcb3c49a7b66414694f6e6c6475f1c97e41  release/kernels/merge.sv-hosted.log
6cd0344b1cc28ff24599f92ee320fdc01e9e7e83a9403c40b5382cd732282ad9  release/kernels/missrun.by_instr.json.gz
cd4e8a4ad11614409920f7730602c79fc059e90e31decc2345922acd969c9512  release/kernels/missrun.by_unit.json.gz
d4719937cb0cf7fdb3dc3b100f9ed8465578f8cf50935ed29a534a6e817efb09  release/kernels/missrun.ccvtrace
37ca49d6b93b45bcbae6bbd2eced74b9f55dc2faf38c8330925d1d46b51a239f  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
e3dd70b9c4e865e5277cec5726ee58194da4eec64e7ba67bd78b4509cb26bb5f  release/kernels/missrun.sv-hosted.log
44b4c98c6c7bcc31071cef1ce0504c4df7e92d84642664e50134debdf2af184d  release/kernels/mload.by_instr.json.gz
1b4da2fb2f43a7edee3f9b1ce0d77010abc48dc5815830086fbe6d85eda89726  release/kernels/mload.by_unit.json.gz
22d152d84c3ee7fb50487449bcdd57002269621d697ef093011e6fff336c4629  release/kernels/mload.ccvtrace
95e650733babb10b42038e4dc1142f9eceaccf0974c56b7569b6efe890d63c88  release/kernels/mload.log
753c81546125a3b84a418ce1ada245041566726ee3b41d35de4a0917df802071  release/kernels/mload.oracle.jsonl
11c9015173b6037fcc0e129967369c0bb79dcc108b1fc006bf5af85ca5cb5c92  release/kernels/mload.sv-hosted.log
c88d3eec73eec31506c760b19c378480f3d573e6ed9a0859f719515eff1efaf0  release/kernels/mlp.by_instr.json.gz
1b805ef2919735ab3771a42952fbc14a0ada005985e5b0b034cd806a1ddf6a1b  release/kernels/mlp.by_unit.json.gz
722269d402fb968c25e9e9d0217cff7e94777de029ad1197f938a44397eac42d  release/kernels/mlp.ccvtrace
42322857c389702d1001d4e0ec79451c5a10ecfdcf2e46f0a15b243e2105c71a  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
2097fd224b4cb1a2dcdd5ffb4ccb74fe468e3d4462e43ed88a5410d62100cd63  release/kernels/mlp.sv-hosted.log
94d877fd8a2be4fca36aa5056687ad63b900fe87d9aeff958dc4dad2ed56fd3a  release/kernels/mwmiss.by_instr.json.gz
021313e523b4883faae5babd6d7d997dc2b403bb960f91d96ba7a9767dfb99be  release/kernels/mwmiss.by_unit.json.gz
5e88544ee7097bff311bc5f319df29abe4f0a0114a50a6782238b68585306f02  release/kernels/mwmiss.ccvtrace.gz
ffec892a43a58d231bd83720c6a04e45c626abb4303202bd6f2dd98e3ea5e2b3  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
d931b926da18ffb2061ba55540936bb4f14fce7f4c2944ae97acbefe4214326b  release/kernels/mwmiss.sv-hosted.log
56f40418759946d5943d61d6628b964f83965cd3097c71db2d06bc78c44c360c  release/kernels/narrowadd.by_instr.json.gz
4a49cf9dbe133d2c6adf4efb0a0a6a94a94cd020d7684cbaae9c33dcd033f98d  release/kernels/narrowadd.by_unit.json.gz
ea4ed98b251c25a7d4e58c6328d5df19be299724ea0f1dfddba33182af171e03  release/kernels/narrowadd.ccvtrace
204fabdb897e17c9c63b0099a92baec607777fca2d85b7dd1ff3078a7f116111  release/kernels/narrowadd.log
eab45f36b76a7cbfe2fa325023665b9e56d93b74cb1d04ac1bb1fc2b6a651ccd  release/kernels/narrowadd.oracle.jsonl
8bdf4418b1d42905a32bda0e8c7c339500e036b4786a38d817cd51a014d36cef  release/kernels/narrowadd.sv-hosted.log
eec317cdd19ef120be2d8e6074cd60030ef2996b018bd6ed3e29d11e36f0ad6f  release/kernels/pgcross.by_instr.json.gz
21f2722dcdda4f5eb40797103598f65ec668b021247de408a2f637a60f2ad989  release/kernels/pgcross.by_unit.json.gz
b09b7570c6368f77b9191e3875f795d5abba36ce1ffe074000c5493f468b0af6  release/kernels/pgcross.ccvtrace
c7d4b000f3e5fec9f6cd8ec53f11dca42edb098d2eed0bf15e837b2e2a689e87  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
2ac0f39922d79beb21511892d2647d7638883f3dba0e3cd1d73638fd54d2733e  release/kernels/pgcross.sv-hosted.log
10ca4b7d000e5f7f43f0889875b69440a24666783b0e4d88137ad8d66cca03ff  release/kernels/pguard.by_instr.json.gz
7602163e2a6520be77d41c84359cde328d07f1705d0149d3b9178cfcb8d206d8  release/kernels/pguard.by_unit.json.gz
8415a4279a2658e872c43d45650d7895f1134c0cdaf77aa10e5d93f637f8ab4b  release/kernels/pguard.ccvtrace
98f3f53470bdbc4cca17eba5d48adc978ed1a7118f6e62048d119ea70d3e1e5d  release/kernels/pguard.log
c65e71f082defade3ed0083a69280af1d14d0311a68bf55d8258dd31cad05810  release/kernels/pguard.oracle.jsonl
40a7fdb65cc1d18d64836a7279ac79f5654803c68672ee55e6721f8cd2455555  release/kernels/pguard.sv-hosted.log
8811a2133e1c746578c8e227d99111474955374401075e7832caf07aa63d821a  release/kernels/plog.by_instr.json.gz
af62eb369d3d3e82a3f6621016f291a27e4a9798cb0f9ebea8ac032507e3b7bb  release/kernels/plog.by_unit.json.gz
e64569cff9acfe70ddf6155f2098128bc9dc23d103b08b339d1a181941a743e8  release/kernels/plog.ccvtrace
eba127ba36a2a067ef0ba2486884eaa2320bad5160c7b510a21d77d84e6868aa  release/kernels/plog.log
16b55e1a7ecb24de50dfc324efc9bab38e2a10c4455436cd12558180cb100207  release/kernels/plog.oracle.jsonl
75068b293561d00c65126147569d0b7dc5bb840bc1cd9355c180c851ab8cfcbf  release/kernels/plog.sv-hosted.log
2da12482c372b93a7c4e6a289d6e8576b63300310e92afb1e592f69703cd884a  release/kernels/pmovdiv.by_instr.json.gz
0c3ef319da237d1ab5a0473f14781e2471362f8ffdff4a1489825bb17f6da76e  release/kernels/pmovdiv.by_unit.json.gz
cfccb2d0a4369295d239f1b23d88b379d2494c76c898154f77688a5c344b7664  release/kernels/pmovdiv.ccvtrace
92eb2b341fff6178f23eba67f6319aeffc0acdfe86003fab0f9cd793ace41698  release/kernels/pmovdiv.log
ce496b9822eb17e0e0df743ba3185a7793f177e9a6f82f69e9704d50baba450b  release/kernels/pmovdiv.oracle.jsonl
b2cf295911e31548a691e8328b1652880d99ad5a18c77cab0ab5e1c8dfe9e317  release/kernels/pmovdiv.sv-hosted.log
0d364d86d20e3726753f4cea761e5315dae003a8c92eac76b2a967d1c027c02a  release/kernels/predkill.by_instr.json.gz
58a1cdf6993bc6a9491c9f16b8790ddffb07debe0b63e69e11162ff0c74a07c2  release/kernels/predkill.by_unit.json.gz
cd80718c678df859ad26dbbbeeee4f73f92f1bb0741644f2e39019602f5ff7b6  release/kernels/predkill.ccvtrace
1f0cb07f9fd1ae1100b890fa43ebc3d5897e64d54603d627267982dd2c1b8460  release/kernels/predkill.log
7ae2a885ffdb4067c67e535cb29586e3ab01b6695107775c12a76494e703751e  release/kernels/predkill.oracle.jsonl
e56e38320d34f3169ee45dc5e5653561527d112e674e8ee3617e19f19569a5c7  release/kernels/predkill.sv-hosted.log
e7d43e4808e9800ed4cec45fb3dc09e8bad86813dddb6d1f08637a49d9a83bef  release/kernels/predlane.by_instr.json.gz
0c67b14f4d537df4de3f2fe520eb84cfcb4dd7c9dbe1e39cc7d74738ee8b0645  release/kernels/predlane.by_unit.json.gz
60199bf631a2dae91ef5c5ef02cfbc8e0b875af8a335a03f230972d6e93e90a0  release/kernels/predlane.ccvtrace
2a599ee87c3799c45737139058a794e191cfacf4d60f5d33f6768fbd6acb2f39  release/kernels/predlane.log
8b1aa202a6adeb206ac8a8de238ebd8af029e720ebacd0daf08ac16eb1e52e82  release/kernels/predlane.oracle.jsonl
f7ad1f3174737346ac9aa619fbd086b2ec53dca25bde41033ad85cfdb777eae5  release/kernels/predlane.sv-hosted.log
dc68dfc3e671b391594187c76599b2662a13ea7df2cea7bb7f9544d2820e0dfb  release/kernels/predmerge.by_instr.json.gz
5eea8d17efaa86cea25dcb88eaaff77bf39773867d30a07b191c4f8867aa407d  release/kernels/predmerge.by_unit.json.gz
9b5c6decad13a1060835de2b23b148715edb8ee3eb7cad10dace12c597475836  release/kernels/predmerge.ccvtrace
454308cc8a3c1f74ab7ff003577de515402a4a81db6e3a680b0c79c241abd87c  release/kernels/predmerge.log
a550c77ac6a5e2548a4651924c69dd02621f30e90258501780c6e9e5a506b6c2  release/kernels/predmerge.oracle.jsonl
7c48cff3cd55e6ffaa337a9ab28011a9efb19cdb4ab5e3b34a0fde41918b8d84  release/kernels/predmerge.sv-hosted.log
a2a2d71d99ae40e5f42eeab27ceb2a1719afa65e74680832c1cd07f87e157ad4  release/kernels/predspill.by_instr.json.gz
80895098b8980c431fecb00ae8f5ae77065bdc0b0086adf06c7e24c9baa7a692  release/kernels/predspill.by_unit.json.gz
ca596a91e5b80e8d403ee6f90a52baf9727043f864afcebfd548f4944698e02b  release/kernels/predspill.ccvtrace
e2a2fefd86205212d65b6efc06b06b327cda982e466c2e3e2b6efcf873e815c7  release/kernels/predspill.log
282ab9de66865a1b513e4e53f6c48f838b25191a8107ea454bc202c574e35bcc  release/kernels/predspill.oracle.jsonl
1310b48b2a8f982d22510d9007d545acf7cd55f81008ce44462a7c6f9e50e695  release/kernels/predspill.sv-hosted.log
c3c408560e2db93322e956adefd32ea2245e006c30e76e9d931c3cadc4a1c16f  release/kernels/predswap.by_instr.json.gz
c99743edd1702edb17833ece9a59609e4944dfedb6373d308bac7e6a23781540  release/kernels/predswap.by_unit.json.gz
126ca7221c58e39f1eb092a258e6417eecf5f3267f28d337374c283534ac1eb9  release/kernels/predswap.ccvtrace.gz
bdb334d19be3c034b9351b33155c999d59368888951b0ddfb7ca27a2e3787039  release/kernels/predswap.log
268973fbcf8c00c3a13c271d5d08306d16899b2d4152a1cbce50f53fbb669e42  release/kernels/predswap.oracle.jsonl
d810bdb50741fb8e8d3fc21f6ca78d9dec13f49ed407576cde409c50b438c0d0  release/kernels/predswap.sv-hosted.log
f5713d6c11421e424034471bb369465366c4304d78f5073b3a8cde23a3696a5d  release/kernels/privwin.by_instr.json.gz
46d774c0aca37371adbdf95ffc3f08212f0d9c1f698ea7c013140a1a03501669  release/kernels/privwin.by_unit.json.gz
1b6ab0166984acec31b3d2e7f8970e96415e2c6d34ebc13ef13c1180b915b07f  release/kernels/privwin.ccvtrace.gz
60e5700ce8c9383b263914a4eddc747bee111cfe431ed7c4b76e81181d0a1bca  release/kernels/privwin.log
59cf1cd0f426d6d51359fe30956f329d533d217b412bb4c51ea024b7411c85a5  release/kernels/privwin.oracle.jsonl
51af74e8c6e2c4d6d3e9bf7fd49dfc832e49de2f25fc8803b1947bb6df1710b7  release/kernels/privwin.sv-hosted.log
e9a3bacd32860360c6918b113cbe8a4112ce908ec535477ca472b7fb9a49c862  release/kernels/provswap.by_instr.json.gz
a2be50f36edc1080b07cfd55d26823dac834da8e3ec9402dd48d01e7fa8febb5  release/kernels/provswap.by_unit.json.gz
d21d3f6072d734672a6ce15d0cc63f8bf638ac0ef46240d4d31132e894ec0e32  release/kernels/provswap.ccvtrace.gz
c8039f61af57e4f7ac3cb3fedbd71f1d6cae02cd3893afa072bb20cce70dbb3b  release/kernels/provswap.log
2af252524de533d7e9cbdc2dc97d3dcd36007de62448703ce3e55fbbe9323da8  release/kernels/provswap.oracle.jsonl
fc9b2785d183f18f09c8b2819f42e18461dd68c77f5e2df281b84bbaab7e88b8  release/kernels/provswap.sv-hosted.log
6a376a1955fc36daca5b3c013214e48611e5c65132329b964ad5d4e55c336ead  release/kernels/retmiss.by_instr.json.gz
2a0a080bb10f93421e0068c45d036ddd1b685ae12912f0fedf80a1c71eb67606  release/kernels/retmiss.by_unit.json.gz
9a857f2948b005a7c1f194d1fb254a5caa30ffc2e7fdbab1035a84d61ea81fe4  release/kernels/retmiss.ccvtrace
80a550dc20ab5ec2f3a8aaa7d656d6ff0e3af87d7535dd26c4fd9482cbd5be3d  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
18a5400c28525e80dbd08c6660a8e4193ca12d17e15585e4db0b7e78653ee815  release/kernels/retmiss.sv-hosted.log
58dd3ec1972fa6cb4aa4dfef30e190b17f4b33a752a1fccd4552e0b045f59c7e  release/kernels/roconst.by_instr.json
0114b0e236598ff2f62f9a7b144caf1dd216425d165790aa9c389e4770940832  release/kernels/roconst.by_unit.json
a111c98ba58ad5efd99beb5dda0c71aa74d94c5880621cd6b2fccd337f17b3ca  release/kernels/roconst.ccvtrace
160dbff7e8be8c98570f94a65115fb48166d9cbf0a35f2709f8627e99926aa2b  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
3cf3c836b7f5e10c1ffbe16a7ba4aa9c2f8c77792167331feb32893e6ba1c5a3  release/kernels/roconst.sv-hosted.log
eb33497aa21c298e795b7968777afc0f234c9b95bd42e587c4fedc44ec212e74  release/kernels/rogated.by_instr.json
2697d757c03395b8ee81cf2ba19f3a858ce9ff18887da443d2c57cd1ad7fc8d3  release/kernels/rogated.by_unit.json.gz
6b6b7dabc78ed1084dda6e3b56e572a47530317ca605ee87f9bf1f88dfaeb5c7  release/kernels/rogated.ccvtrace
a6b7a5db16460c7aa92e01e8869e6d57e00388901f9759132e569b064fa5db1e  release/kernels/rogated.log
365aec1aa6a3381a37b326531b56ee246af619ff97fb9647aec696ae5952f520  release/kernels/rogated.oracle.jsonl
f8635433b5659c33a38d12c5ec00854f723b585ac359443d25791a988babef20  release/kernels/rogated.sv-hosted.log
2def0bd1c47b103bcb19f3412fd0b603af1609df873de4886fa9d6610330bbcf  release/kernels/rokill.by_instr.json.gz
5b2188c81cc1441b6355da5706dacd420178b2a8c80fc982e31336168b10dc89  release/kernels/rokill.by_unit.json.gz
733a6a08bef33be4b10fbc19f65a7182db9020a58513cca7592e83a32ba2123b  release/kernels/rokill.ccvtrace
fe506ea5f28fd7d16f215d3a26d4dabd89bda1edeea989626c5d8dbcbee809d0  release/kernels/rokill.log
cd9755afb60af5956aef8b8bbbd89bcad40980c4c34dfc0e585a078b0e4c5a1e  release/kernels/rokill.oracle.jsonl
f6ccd03d61b39e9e64d50811f6e52cae33f91fb188878eebc4fcfd50dc239a70  release/kernels/rokill.sv-hosted.log
ecf1dc80eb8b28972cf260bb358acf66b247a234e505f991197c91a5f088cffe  release/kernels/rokilllane.by_instr.json.gz
872ff4e9f4c4d874b321fe6c3df5998809cd9b3fb26434b204b694293b0b1319  release/kernels/rokilllane.by_unit.json.gz
36d0370187d5bb4eed9861a108d0b7932a3c021ec61baeb6cc1778cd6ffc41fe  release/kernels/rokilllane.ccvtrace.gz
146e657c1879ddd03189bb5610618eb8c043a7b0656b2e89bef009841ba296f6  release/kernels/rokilllane.log
0f5b123f2cb79edc6cb6d524df96b7e0255959042f6db9de061feb7255acbd9c  release/kernels/rokilllane.oracle.jsonl
808dcbc46e7bbbaf8be43d0aae484a56eae284bed14b65004ad2d3f7f5e7f632  release/kernels/rokilllane.sv-hosted.log
ee749c116f90cb7c23fe8feef435472038e97b9d98783222dadb57f7af78b774  release/kernels/rolaunch.by_instr.json
5c1f79790be57191aa1f7fdb1112704791136c0a4847299b4b914a10d771481c  release/kernels/rolaunch.by_unit.json
0274481d14c6f1783b5b994f020a684b3f566450e7eb2cbf9579bd0b5edf233a  release/kernels/rolaunch.ccvtrace
c46d1e01104ba2991e0a29f42db9a823fa8e92143faac8607c83c67bddc96556  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
cca02084590be4d9265cdf524c81e02cd3b857f3cf830b6d510e6073e4afda28  release/kernels/rolaunch.sv-hosted.log
58dd3ec1972fa6cb4aa4dfef30e190b17f4b33a752a1fccd4552e0b045f59c7e  release/kernels/rolimit.by_instr.json
224a43b611b640f5c46953db417cb9c5c978d7cb8193bea03638d89322b1c9e8  release/kernels/rolimit.by_unit.json
e52ad5f90c20cdab56b645ccdc3c0228ed847f2798b6d52798473af036884e7e  release/kernels/rolimit.ccvtrace
275f8e07cdbd14fbb5db06fe9f084f1eee0b4a1fb2d8745c31113e40800664e0  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
aafe8f41ef1993dffe14b222576b15169601956a78f556ee4fa33697862c98cd  release/kernels/rolimit.sv-hosted.log
a8764b5fdfc3553c5bfea3bdc7f4b5f2ffc400218ad758b02989d14478dabc60  release/kernels/roload.by_instr.json.gz
32e234ede81f34515e5591cd6f76a0394b5907b9a489e872a626b053f4b8208b  release/kernels/roload.by_unit.json.gz
a47c149cdc693320eeb2c4dbd3399313fd589867fd3d88bb55e29ecab0bbc459  release/kernels/roload.ccvtrace
04fd6d1aadc57e0256e97b78598f9bc7ed929be218d97cf37c38e4768694247e  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
84c6f73eb9445413f7fcb1ccf8e6d9989749ddbf71b017435439382fae2738d0  release/kernels/roload.sv-hosted.log
9cfbdbea14c7a9a8ba6bd869efeddbe6736d9aee7cc0e3d37fcaeceb24e28017  release/kernels/rope.by_instr.json.gz
d4c85459f2f304fc079d919c988577692299bb0dd76be7bdcbaf83b2c26de11f  release/kernels/rope.by_unit.json.gz
7046c73abdf3d4d439754e0e6b86de24d11380359d8e0fbad966fa757228c24f  release/kernels/rope.ccvtrace.gz
7cc6a935d795d0117f7358afe1f320849a5741d37bccefff1100180c446763aa  release/kernels/rope.log
fd37117c0d7db52680f58175fb2d4ed757fed09b6313dce0df75e481381a74e4  release/kernels/rope.oracle.jsonl
ca05e5819dfe44d3c75bd1d7d402130fe9af8e30f2b6f5cb0bf4e088d1fb67f0  release/kernels/rope.sv-hosted.log
2ce92e09754c48d102127d4d40b7c051cf42801f482f65b5d012a5cb46eef56d  release/kernels/ropediv.by_instr.json.gz
3d81b7117965efb546fba5a5f632ae7ef8b9ee035a21130250c1dd6d27bda5b0  release/kernels/ropediv.by_unit.json.gz
97536643b32d9d442eb813553dd352072f337b08cefebc96929ba0a723029df9  release/kernels/ropediv.ccvtrace.gz
c828823556ba56c469a947eb9049a18912463da63dbcf7021334ea659d926c6c  release/kernels/ropediv.log
9e08555a01962947245e28a40ea066a625505370dad7945a4433a5ed893b9f03  release/kernels/ropediv.oracle.jsonl
33792756c96a71b64ae8555ebfa2706be94e4554f3e32a3795d069cccafed962  release/kernels/ropediv.sv-hosted.log
f242dad3da0cbd99b5a8efd4f50259a57c699911af92702a091294a2c9a60eb3  release/kernels/sel.by_instr.json.gz
53e7bfe85a74d1bac98266b4863dbc39ecd765d80e6038748e7f23efebe66786  release/kernels/sel.by_unit.json.gz
e82d9dcd87d68515fe2d335b41ba531ab8f1ab62243c9ed2b5cdfb7681a6da3f  release/kernels/sel.ccvtrace
52a69c35a92e8bdf1c57f7478406033cec6012709341c778c4ebf6b7afa9f690  release/kernels/sel.log
8d76bd14cc86b3e6fc5ff338e0a63e58014c961bd71bb08407792d5151d0e41a  release/kernels/sel.oracle.jsonl
0a4de50ce72e5984b54e1af6a387939ce56f8b0565d2125a29354010667b7b41  release/kernels/sel.sv-hosted.log
9ff90187e0ab6b8f3bfa6cbbd716f20d513d35445f8fd5fc5bdad1153140a17a  release/kernels/sized.by_instr.json.gz
17ffc64df66dac108bd0521e74628f3dd3c57fc0e569317957a0b5b8a6342fca  release/kernels/sized.by_unit.json.gz
b9fc75a5a018493630d2beae815d7bee207cca2f834b0aa19396f60a38e1012b  release/kernels/sized.ccvtrace
3deba06d814c5a9bcc6afaae59213d89b462c13561d98564dd453482f2a00b82  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
9be0c1d5f4a0316b6d9d984d22da66bb3cb71af8c5822d5c39de322e68333652  release/kernels/sized.sv-hosted.log
0514d435a744ac7b3ed805de2cc97e50cde678b55a0fd957efe746831747e44d  release/kernels/slotform.by_instr.json.gz
016113ee70907967a861dae2dd10d1bc0bd7ea6bb432783ae80b0b69ab144d83  release/kernels/slotform.by_unit.json.gz
5f9f1bed3a424798699a8a10f4f65b78d49b86bf0aad88c347117524b04e44ea  release/kernels/slotform.ccvtrace
1ad8ba253246a3ed4880016a0183535f90be80364ed51c03d5d141d604adbb4e  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
4a2aa3b6b4954eeeac9380fdc7709c573d8e1222b497ba2f587e7a3525724f70  release/kernels/slotform.sv-hosted.log
29118e7db254b01ba8212f064d7d23056da6369653d415f527f0986c89a482ca  release/kernels/spinwait.by_instr.json.gz
293af2dd019a9c7954aa7897818f6348501753d635c65fbafbf063a4684f8138  release/kernels/spinwait.by_unit.json.gz
bb39986017415d6823ea2c3951db2e92cae79ecbcd703006e69b77379ed3dd8f  release/kernels/spinwait.ccvtrace.gz
fa6adcaaa496cb6b651283033a8a7cf21ed875587e4564dc9c74ff15926d9be1  release/kernels/spinwait.log
a4e8c1343631f7c450b509f3c79a6434e7d25fef5196b72f0d8289c9915b70cd  release/kernels/spinwait.oracle.jsonl
505fe057211074650ecd6afffd37b9fa8f17e2c7caa63b1f3bc1f043281c83e1  release/kernels/spinwait.sv-hosted.log
048966bcf5ea291033b3ebced31767824818b85f2b109da1c8d97eef41dd7c35  release/kernels/spmbank.by_instr.json.gz
71c8157b605cb01f960d0343003d1ad3cea13b6e82ef03fe432aca096d246549  release/kernels/spmbank.by_unit.json.gz
ff9115a4f9b6dbed1bc7b48ee03423bac4e9e552c99e9279a94f329908229780  release/kernels/spmbank.ccvtrace
d2256526ba858f83e8d675588831f63814c290c883591e5b49a6d644392854b5  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
74385c239e068e738ade4c0c5f3fdcbe25a96fa7a9c148a472a3c13af7cf7430  release/kernels/spmbank.sv-hosted.log
7d95896288def8a4ce4bb60621107f5d9fd1cf1a7754c4bb12c40ebfc272dc9c  release/kernels/spmlast.by_instr.json.gz
a3d2687762d70af5731473105c83cff7c92f0598e931925c32f318345a78530f  release/kernels/spmlast.by_unit.json.gz
4e0bee6e28894d46ead9c2270d836371bff1e2c3565f9414c6c96d9f0f244fdc  release/kernels/spmlast.ccvtrace
09fc204090b822ddb9fc2aa01128e668cbf4f46a539c5d5906a8b009f4ddab2f  release/kernels/spmlast.log
058bd26df96d7abac4295d031ab57caba454dd288a7dc17e70f3a95259914bff  release/kernels/spmlast.oracle.jsonl
19c912ba3d75fcdfaf7e4f8713bf0b000a4f2d2422b91f170a9200d3b564084b  release/kernels/spmlast.sv-hosted.log
48cb5bff4b6328929e23be7c28c8ec1e92341fe635bb1a440f65ad728dea5865  release/kernels/spmrmw.by_instr.json.gz
5382fdf6b851af817b575a3d6acf0c38e4a3c32c9a891888aaf4fe86761480e5  release/kernels/spmrmw.by_unit.json.gz
ad0e7c2af097c62eb2d439494b30d3f381f1cba0adf81eda300927061287e38f  release/kernels/spmrmw.ccvtrace
c7761e69f2777bdef7c19897210107fc0706b1fcac7b36b6c5048f0e62f99db3  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
d3d2781ea3141b99a27fbb8f813588b177c0e35516a9a45b5246f3e7c81a036a  release/kernels/spmrmw.sv-hosted.log
6690e3a1d0d6d41b1f57db81cecbe380f80caaecf92849de04eea7ba26c1a68a  release/kernels/srd.by_instr.json.gz
55632ce18c2a07f411b4351f4f6dd8f5e2988699a94e5f6836e245bb52dafd0b  release/kernels/srd.by_unit.json.gz
7378ebcc3bbb93cad375abad75442a1c514b1b2ccdad98e44b20ee46297f300f  release/kernels/srd.ccvtrace
dd7c1c9d2e66efaa4c1f115c3905080db4e2afe768afd39c4f58e9d2db56e773  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
b63b8eea642c558bbeff5ac84f82403a15d76d5668580d57dd628e3026e8d492  release/kernels/srd.sv-hosted.log
a034000c31086d63809e568a7213efa88673da842babdd5a16c5285b5f57128c  release/kernels/stall.by_instr.json.gz
b4708286463731af2c1b3d029bcec5daede878c93be59336f3c6256a1365ab40  release/kernels/stall.by_unit.json.gz
dcc445e59ef18e3cc04774994ba9daa53d623a2b88a9371e740462d1b670380c  release/kernels/stall.ccvtrace.gz
5ada061f1dc925682cbe28302e01b8101bb0ad6f56830d061957b30794ff86bf  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
174db5ee83d623e4c9421a1fa81ca6449e5ecf584678013526da90efdfca6f5a  release/kernels/stall.sv-hosted.log
72b279fdaa0d75d4a63b6c5e335b721f1df7e708a4fbfc96e813aa842b969931  release/kernels/stream.by_instr.json.gz
a034b9388bcdb7aed53d8a8f6cbeb442448fc58bfe1cfa2bf62ecd7f9d353c90  release/kernels/stream.by_unit.json.gz
20887c19dfc3a9cec56c8c47490f698d26c4db9c050c9937b23b5cf20f6966c4  release/kernels/stream.ccvtrace.gz
c96cbb262b541c85fa578fff42676aa9df709ae8bf72b0ba03cf51b869163ac9  release/kernels/stream.log
31af2c4e900cc0df12c369f823ae480de720af6db472cfb287b2a361813e73b0  release/kernels/stream.oracle.jsonl
88f3c4d4ebb6366eb849c06ed029f1e69e167af2c11f219cf8a6504f5208b409  release/kernels/stream.sv-hosted.log
6a4b78a0dfe27a30d63a9fac9daba178c6089a0d325b5f8049c660a8a2361f30  release/kernels/swap.by_instr.json.gz
1631da8b000089350aa728931637845a0df15e4da4065665c06623fadc58c952  release/kernels/swap.by_unit.json.gz
401facb2fdab18034305c9f250788b52cec20411a5f1261297c369b1424fa34d  release/kernels/swap.ccvtrace.gz
7153a1f2f8eef6f79351955b22dddbdb873fb7807887f2645f7be154e31fe5e1  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
182fa2207b7a01d28db01a929ed6a143191c62cfc9c030d43ca8fbdf967192f6  release/kernels/swap.sv-hosted.log
f00d0978fc41749c97d837ea71b8236b3b2b8db6e3562e51d9d1ea8e85e1383f  release/kernels/transp4.by_instr.json.gz
7c2f54c0952de6f973aaf48b71f0b3a3c5cc75ec6dcc318daa1223237fc21cd3  release/kernels/transp4.by_unit.json.gz
92fd0aedbe138efc912c6a3dfd41e965c691843fff80d16a810c040b13ed0a11  release/kernels/transp4.ccvtrace.gz
7b11e623e5d5db0a9ff06e67cded58abde28f7b9b90709587971196287ac2034  release/kernels/transp4.log
58caf35f540e60980ffbaf3aff4d563a22d5ac1996bb9e1e1c3ed31b2182e4e2  release/kernels/transp4.oracle.jsonl
0bee69cc445b2b71d679248d83037b5baee5ee78e89ba6ee31a56d2843651913  release/kernels/transp4.sv-hosted.log
b476f9987337be74822713a6208c0d03cfc9c244b137c717844500ccdfd2b259  release/kernels/unal.by_instr.json.gz
b165bdc9c3b691c2454e65de2168e04be7b7a0944fac431043bb4523710a9936  release/kernels/unal.by_unit.json.gz
5f8b689be9453d27c261fb01c2309fd6f6fc0daa6f16588ca2689714bb7b91ad  release/kernels/unal.ccvtrace
95a167596fe49180d9f795487f6c4416fd79fdc9b8a4c484b25620e4fc35ee82  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
665bc60bae05bd9d4c5a1c26dd04f760847b7eafad4941b7290ac14a33527e67  release/kernels/unal.sv-hosted.log
a405cece920d7221412528680a943d2772ef0b6f598462c8e3a23e4ce41ff419  release/kernels/vadd.by_instr.json.gz
f8b3651b1b5cb4d54131319050d70a8ebfc76a5850a97b4101d8ccd527ae02c6  release/kernels/vadd.by_unit.json.gz
01e2b2aa491a1488bda03efb4da2b261165b96e92e856e14341f8655f7368b1a  release/kernels/vadd.ccvtrace
f4af7a18fa9097bdd47ccc6a71e10aa63416f010a9dc0caa58f9cd22dfe4ec23  release/kernels/vadd.log
b67b9b431fe032c9ed092afec7d67e4d86efb96acde6774d34c417b6afbf5cb0  release/kernels/vadd.oracle.jsonl
d25a31fb7d1dd11bac54716497e9c4cd9690c824cef6d2257ad5b09e3bf5595b  release/kernels/vadd.sv-hosted.log
7342be3080842cb20cc59875109051e7be21b8d81e29a2fda35364a07673b89b  release/kernels/vadd4.by_instr.json.gz
15ce75e09bb230f210cee362b63922fbf1a0b963f309294cd90efdb70fc76cd5  release/kernels/vadd4.by_unit.json.gz
fb0b4c93675b0383fdbf34fc4e9c798969ff97cb6f10631b5ddf1ab615c146b4  release/kernels/vadd4.ccvtrace.gz
fec2cb9677055902790d08a978b9cebe233db51a2d0f52a8d341509d8171f031  release/kernels/vadd4.log
73cdf830d3be4018e9d8c7312116a23ceca29bc2927a45d2ce7a7a84f924c021  release/kernels/vadd4.oracle.jsonl
c78134a4caff37f4f932fdb97b45bd8f27c13cf83e96012cd465c3ee0f99914e  release/kernels/vadd4.sv-hosted.log
e16cb71e4cc6dc76b3ee23442b57df2c820063792a4b2c7f682691cf7f94722b  release/kernels/vadd6.by_instr.json.gz
a8ed41aa41ba5d1fc16205f21349519c75ac22fb41533b02a1d28cf5498f3b8d  release/kernels/vadd6.by_unit.json.gz
e05ef551f542e6ba2daebc197da13bb228bf453522418b00fe23202fbc1aabea  release/kernels/vadd6.ccvtrace.gz
af24dfb56ce9f90b8ec5ddb9f64ca9fba747f3af49d8f5e9ead59704e96ba5e5  release/kernels/vadd6.log
64e7c524d291900dc9d184ffbd28250dea9d7bea0b08879d2da5afd08d8a4a8c  release/kernels/vadd6.oracle.jsonl
462bbc6c26aeb43ff25514f6d10dcc6d608102b8f823e82934b20d3be96075a0  release/kernels/vadd6.sv-hosted.log
e17c09b0fe6581d3cfd0b22f967ddbe8e883d52f8d23da2d92a41e0969e9063a  release/kernels/vaddslow.by_instr.json.gz
60d751d98101847f928b51da654cfaae6b562c81df2abe834fed212160b41247  release/kernels/vaddslow.by_unit.json.gz
67e5033cc746bf42803edd84374e64c6c1cab7154545a03eda78860929a1d2ff  release/kernels/vaddslow.ccvtrace
3b3967b33043bf0457f7d78ec559063554f17389ea0022cc742a3bee13ddf93b  release/kernels/vaddslow.log
b2f1c0dd58ee467148527b435eeb60f7f4608395d76a594b56c0c4170fb39b47  release/kernels/vaddslow.oracle.jsonl
2933839d6d5173f0fa05352f90dae9bb35cf21a4898a573a0c743973f78ca415  release/kernels/vaddslow.sv-hosted.log
79d4403494e5ea9a2293130549ceafa37dd5bd4b6d186c1444b19e454e4643a4  release/kernels/wait.by_instr.json.gz
94b19d5edac7d195cda0524e71df3de7aef85e17ca9682c3556193339d6169e0  release/kernels/wait.by_unit.json.gz
eb7991e653770a343b20c935210a93dd82de73e25d4f287ee2aa077f7c41f6d3  release/kernels/wait.ccvtrace
63622256eff7035af93eb64719dd8773b7b2cf7bd2eef109678fc37b487fbacb  release/kernels/wait.log
3fb4eb45b20459da49a7b61badd9736ad5c948a186faa6a4413e33b9b3c781d5  release/kernels/wait.oracle.jsonl
a286d56e0f6516a9e0ca4672d4f2bef598369edac511a0a3c294f3623e965981  release/kernels/wait.sv-hosted.log
c3ba7c624654478b851aa7fc7f9b9047dd7dc146c43b9591c793c41773097c46  release/kernels/waypred.by_instr.json.gz
0a273f53e3aa498e4dfd0f6ade61c2179a110c22bc2d6645781c05aaaa71e6bf  release/kernels/waypred.by_unit.json.gz
2763ce4744ea61882ee4c4174d3636244b438b91f86a22eb6bff24bcc6a204d2  release/kernels/waypred.ccvtrace
dfb40224f43cb89d5e5b0ae25ebca06657aa5788f5675ec13868d5a52cccb62a  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
6ef17f1f36b08e5171831f46386b823577a71e80daf525e56ab34a93d434d73a  release/kernels/waypred.sv-hosted.log
671fbce92af64a24cba670908fa8ea786c1e06a2dab244d5903f4d849e831671  release/kernels/winbank.by_instr.json.gz
c6828b30effc2401e42451cf5a3640c4fbc5e1bfecf1e44d5514fe64cdabeede  release/kernels/winbank.by_unit.json.gz
1ad7cc091019241edce04f449480ba6baccc999d0d902e1bfc3c4b364e3c262c  release/kernels/winbank.ccvtrace
107ff1edec4bd0101a80edc1bde39868b418848ebfb9d80460821d1d7ab99f33  release/kernels/winbank.log
1600732a337fda0f06a256df8e47a32dfc9319899010c6ad185483fb09ee309e  release/kernels/winbank.oracle.jsonl
0f32663f3f1664f3e5697d619494fa0e0c2587a1196c71b61fbaab046dfc9e1d  release/kernels/winbank.sv-hosted.log
dd137d988da41e918ff96fe718d76541b70b515ef4045f0a1f67ed3051ff3648  release/verify.log
c051f5f99a9dd8679eb9badc09bcba9145267080590bc813d094636fa1c69adb  release/wiring.txt
```
