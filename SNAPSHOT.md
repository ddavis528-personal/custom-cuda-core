# Snapshot snapshot-2026-12-26-0b801f1

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-b38c7f66-le34d0` at `0b801f18a2196ab5f6aef1daafaa89351f791896`, and this branch is rebuilt from source by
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
| Source | `ccr-b38c7f66-le34d0` @ `0b801f18a2196ab5f6aef1daafaa89351f791896` |
| Built | 2026-12-26 (UTC) |
| Gate | `tools/verify.sh`: PASS |
| Compiler snapshot | custom-cuda-complier `release` @ `885d950288d00d8fc06cb6ff8c373d23bcb8231b` (source `e9470da5fe1b13fde527585b107896c4902d4c53`) |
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
3b1cbcd1fbb45e0215f161c4bb0aa8d6f0cd8946d69636c8efe996a589ac2652  release/kernels/addrhigh.by_instr.json.gz
923c91d2f492c0c8dacac724dfc5ac3b95f5d00cdcbede971155b1edaa90bd1f  release/kernels/addrhigh.by_unit.json.gz
38a1c6bfb2ba065396b66ed95f77044f120dcc9e43c86c1771a766aa494dbc27  release/kernels/addrhigh.ccvtrace
a814cb947b5d5d1db28fa6206f9a39f45750a92e3da0aede918885cb282573f0  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
5b480f27e95e12ecb6fd2bda8306a735648fc2a37e2946e77e4408174679b0f9  release/kernels/addrhigh.sv-hosted.log
076e38a30bba9174b2b92bfd2846b86fe6531e759022fc2012eccb85ee323465  release/kernels/addrlimit.by_instr.json
dd95f2e8dca182cd5cbe87a64022f793427d2959746e1af4926a8c8d55fc26db  release/kernels/addrlimit.by_unit.json
175df361dd6d03b456006c5226a508a26743778c61a3c6ee22b831a69104ae5d  release/kernels/addrlimit.ccvtrace
a595194f2c889b32c08ddff355d15b70e179465b5cdc547cdb0eb8a594335b18  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
296318e1e876ec22d4ee7e1e29e71a28117dedd5fa4d46f740528b3f7b02f665  release/kernels/addrlimit.sv-hosted.log
7c2baa64c31a88353a459ecd2056b2fdc2774cbcc5908f0487751477182038ef  release/kernels/addrneg.by_instr.json
0b131a67a6fd676f75266948d0cc3dcd8614652d461c2f4d7efd797c59fa3232  release/kernels/addrneg.by_unit.json
3ebb9539bf12d6722ac502fbc4738aeae8fe7f2eca29ab84ff719fa98b4e13be  release/kernels/addrneg.ccvtrace
513f61682a37e484a296f2071974f6438e0cd84fba1818d0c50a03201f1245ee  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
d4ddc4e9c35fedbf3286a0f7e750ccbd9ca1bb1ef468f18c844d68531d9d2110  release/kernels/addrneg.sv-hosted.log
f5f3a5f60840b3c4e312bed4760081feb40965ef62cb0b98be9b895f4682eb99  release/kernels/atom.by_instr.json.gz
fd2f21769306a1e1f38476962fdcc14a467e63604c0d2b8ec7414fe2029e3ae7  release/kernels/atom.by_unit.json.gz
8a38ad916849a384fedde77c696cf3528ce081f259189d95c7e738ff8827b0d2  release/kernels/atom.ccvtrace.gz
f5c797e49982a83cef9c6b67c3eb6a35c1bc3415860f4942f3795cac542600f1  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
e5a93b70ec39e017f6be44b912257b920404ef70c5c82c219bb18a955f042092  release/kernels/atom.sv-hosted.log
1308c53321bb906e4fba60a4463cec3d68a6e09cd50f79feda8ad9c302fcb9d7  release/kernels/atomf.by_instr.json.gz
3dad7abb918adcf014109b1e6ae7d0145132084d3ea003da4398237b95372946  release/kernels/atomf.by_unit.json.gz
dc61ce2f53e4dd55dee4111e3d0a6533244eb1f6807a53302cfccea9cea2892d  release/kernels/atomf.ccvtrace.gz
ba651f76e71b7d9c9835f15cc68c23a112a5b69c6c876dbd7529c73f0150a4de  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
983b077f12ed400187f6881ab24037234072e9f7cb601b13a0f2a91ccef9ef4f  release/kernels/atomf.sv-hosted.log
5accd813bf0061eeda853dbc0600da5e06b85a8cc0138e6afcaed4c5f3af9d6b  release/kernels/atomhold.by_instr.json.gz
80a2b9b3785c8bb1e404caa04b422df47e36442a72822adc57b0ba42b66f942d  release/kernels/atomhold.by_unit.json.gz
61cd350e3b8a68996f1605757cb0e5b62abe805b3db678f6bb9d7c775efe95b4  release/kernels/atomhold.ccvtrace.gz
8fc7f49f24c92866440293f336a6f9fa515566ec7c1ae2e4b901ec22df7d69e1  release/kernels/atomhold.log
e6e55bb546b3d5c962af209523efaef5bba08f2ec62d4796630670677de643f2  release/kernels/atomhold.oracle.jsonl
c58307a65a32e822727e7fc0da5bbb0a02d8a46aa660ed307d82998bb44eb370  release/kernels/atomhold.sv-hosted.log
29536afc17b3c6e7daf948e0bed59754a78f34f1449c4c75750fa3f8ed2a2019  release/kernels/atomkill.by_instr.json.gz
57deaa5c828bfb2788a06313ec50daa23b7fb981e08392e2874d027205e8df32  release/kernels/atomkill.by_unit.json.gz
d469317a5df16bffc47a3db745c7387994a7be19ebdea109955fe168edfed98a  release/kernels/atomkill.ccvtrace.gz
b9a480b91fb88825c4540f63dda99da36602d272308fc689e704564448e85cd6  release/kernels/atomkill.log
4e23d78a339c9cc325647c40cc6f76c349bab146e49a87a199de433129dcc2f5  release/kernels/atomkill.oracle.jsonl
2026a5e46b30a929e54ba50550d925f5584b34df2335b8648f4090193d1e829f  release/kernels/atomkill.sv-hosted.log
2e68ab01d54086cdb80188b10035d5551ec834f08f8981666349418ff532cb7c  release/kernels/bankgrp.by_instr.json.gz
3b3d23fc2586b0766de729da55fa1c4a73918124a83554c65f2311d6ad2bdc20  release/kernels/bankgrp.by_unit.json.gz
8fd0cd3321508deffdd662c4d10be783a25f5ad8706c107e4a96cf65a2e62f35  release/kernels/bankgrp.ccvtrace
8ba3d30a61b9dad13e23f061a4cfd78bbf97de207eb88f340c4344d99fa4ab95  release/kernels/bankgrp.log
8fb64f3fe0cc9d90baecbddc190be1e5b12cca6b3468157e98f2939eae74bb2b  release/kernels/bankgrp.oracle.jsonl
4d3853ac14c4c3d781fcdccbaba41be815a6afaa88f08f7dd349cde03b6a086b  release/kernels/bankgrp.sv-hosted.log
dc1460e98b969e52f1e5fb6d2807f1da912ecc9f8063e7c655cddd4c2ac922bf  release/kernels/banklose8.by_instr.json.gz
6c2f5176f834cc9ed13051db0d5d480a49a39aba9834015249e353e0da6e4fa0  release/kernels/banklose8.by_unit.json.gz
80c2cc2175a2b8e3fdf6cb5c6817c397ed8a7e35a0f1d1b454b0be6f259720fa  release/kernels/banklose8.ccvtrace
69f94c601c431690a9b1cb16af2c1104785793408cfd3c2e581ccc534a43dd16  release/kernels/banklose8.log
48097abc80fc9b5d8559ef3c4465c0bc58a7a5382e23734704942b2f10fa50c2  release/kernels/banklose8.oracle.jsonl
82929aa5d2d362951828cec48ad1681c900ad33a703df0cdf41b0b1bfbdb7a39  release/kernels/banklose8.sv-hosted.log
5ee56871d8cc3d4cb6bdff36156bd69a1158cee550bacef00d882590059830c9  release/kernels/barinitf.by_instr.json.gz
5a47ae64b963d47892260b1162bcc37c5528b8def5fc45d02cb1cf14b5a18a5f  release/kernels/barinitf.by_unit.json.gz
8520513480394952dd85b7e8ae883ff16172a19739f0ba44bc99d56ae65207d9  release/kernels/barinitf.ccvtrace
769622677ced5638f8c051fe59f563d30e40d5cf7ee03cdcee00ce501d2e3198  release/kernels/barinitf.log
5f5cdba696e0fe945ec31f47822000caa5506effcc2f1ed51730590feff67443  release/kernels/barinitf.oracle.jsonl
ab9348d3ce70826b8f026732c06b584a244a787bf7d089dfe2baef16bb77296f  release/kernels/barinitf.sv-hosted.log
c06cea220ca540190e27b001144466cbf51ad3167b173ae51da668a2c290d0a8  release/kernels/borrow.by_instr.json.gz
cfad29e4a44af9cb50b985ccf1939c15f4a7f6cc747bb4f1c390b0ae17ca9012  release/kernels/borrow.by_unit.json.gz
bd268a97d5d7f01355c982d505bb22e0f095251da89c966e9ad70b2bfb4a3b16  release/kernels/borrow.ccvtrace
8dea8c402d6a0fb88a66d3cbe6f3728d68dec2425a972c0253361c6d45806669  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
4ddfc8418f3c90b1cc5199188e5bba91462170d447da4aa070b2f5c643944a03  release/kernels/borrow.sv-hosted.log
45c09262657a792cb39d0b12b6ee6ec335ef5d7f6405708bc1d008696c3c02f8  release/kernels/brs.by_instr.json.gz
5b946ba7cb0cc65c5994b0a99be7d74126f710a151059ab1a2da8d5c73d40284  release/kernels/brs.by_unit.json.gz
1f3fc0d0cd2df2df6c493d533c3501a53d9b750652869820f99ebe0f0fe4810b  release/kernels/brs.ccvtrace
aab5bb2312bcd0eb258280e4b6a9287996164e5ee1f3a9c402f39aeb9a7bd2e9  release/kernels/brs.log
9d425d5a76ecfeb8b172df677e2611e8a1a02c02a8e658488f7c5ea0d29a7ada  release/kernels/brs.oracle.jsonl
4c8f49a83f5d91f31c07cd2cca62942a2b620be01b678d6c445b8d0619167411  release/kernels/brs.sv-hosted.log
831076036ff7b9896f48e1c6d848f5d46d401197e3028a71b7cc59a12d7b2d9e  release/kernels/byp.by_instr.json.gz
8d911b8485dafcece00694e9333ba23f9fd258609fc26ef9bc0fca6e0c3de9a9  release/kernels/byp.by_unit.json.gz
e50e4f259b00449d73aab30efe728ea4199d1a23a6ad1e11442257f2b5c962d5  release/kernels/byp.ccvtrace
a27750ddf21f764a7f10aa8ea5290e668f537c891b56b1195999f38e31f2ea8d  release/kernels/byp.log
ab6cba767a11b6651c6e47041d142da3a4ad85d20f3e9377fc4cf03684cb4ddc  release/kernels/byp.oracle.jsonl
39e8c5947d201526730c139f69a2f3e18d60be2db89aa077f294fe59dfe42155  release/kernels/byp.sv-hosted.log
87c69840f938f5cdfd692ab47850faf438c82bcca39308d368657f12be5323f9  release/kernels/callret.by_instr.json.gz
a8f78ddeba2758a0e49f90c343d2d3ea452726f5fcb2eb3778745c7b694adbb4  release/kernels/callret.by_unit.json.gz
6c9e86fb7e463d1efa790faa0baec838ebe3f0662d3675c4f6c22ba32bbbb5cf  release/kernels/callret.ccvtrace
c43c0b7e54aa4f27a8c4d206e750539b1faad808af4d47ca212193e52e8d7e28  release/kernels/callret.log
4b46bcf44a1a0817c2f8c719f8655950fbdc2230ac468f9e4798d213e0d12324  release/kernels/callret.oracle.jsonl
2714472e20f0cb2430a00cb67a7caf41cdbb4be539d0883cbdb01dabf9bfced3  release/kernels/callret.sv-hosted.log
22575cf8f2c563c15e61d9163b6f762ad7433609ebc0c591758a8d9a98101860  release/kernels/cas.by_instr.json.gz
58cf3a984935a856620335af9aea5ffc9a506b176becd7ba500140624483ff47  release/kernels/cas.by_unit.json.gz
170206d8371f1f826b9e70bec6dedc47b89cd4c921cce68d65f335c6206e89b2  release/kernels/cas.ccvtrace.gz
9a8ebc34402716b223474c7c694e9d2a3299b20d69ce04ce3e5b090d7500579b  release/kernels/cas.log
4ef826ab82fdbcb257af58875b44cb922407d28220104c5c1dc60f3e0d6014a0  release/kernels/cas.oracle.jsonl
ed6e60ed3fd336f6e23fba6dde8efd7fa7ab369d8b746361a1fc457e75ce108b  release/kernels/cas.sv-hosted.log
c0493874bf89b998c8fc974cbaceda92a03cf684731c63a03ea49ffea7d3f2a6  release/kernels/chains.by_instr.json.gz
afc44a61963bfc1b3408f9143f24bc60374976ebb0ef5fcfc95b1bf9bcda58d9  release/kernels/chains.by_unit.json.gz
145fef4efb59acb0f0fc77420734d7140431743bfe6b395cee125a153eb4f449  release/kernels/chains.ccvtrace
68ad5d0dadf98b4ba740ae8892f2a098f7f85dffee50e7390b53e88e6cc2495d  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
0b2f044b84f0af603e1c64fe61a652ae5103f3aabf7324e44001f03d8f8b3de0  release/kernels/chains.sv-hosted.log
644a7dbc3b7c29020afad9a6f8adf4a6e3d9687ebf3c66b505333313f48f55fb  release/kernels/coll.by_instr.json.gz
3839d47eba2a752eb75d0cd2be86e2f4d5d2f87f8c1592c80284222441b96e37  release/kernels/coll.by_unit.json.gz
0c936adc75efa62e074f3e0939d0f9dcbdc60286b72e8bcee6ce10048a640ca4  release/kernels/coll.ccvtrace
bf2b7553a28032defb005ac969c84d79bc6858034a88ffa029ea0dbfe4d3fb1e  release/kernels/coll.log
23e344f0dc1b5b2b9e85c1f1e3b34c626a621b1c9d5218ce7ab8f60b61b3dbca  release/kernels/coll.oracle.jsonl
f76d0d263080f332d85c60a95aca46c73981369877a7bfbcd58c20006e503c3c  release/kernels/coll.sv-hosted.log
273337b89f58efb1a82b1d0c18097bb81fe258ed07431ce6811a07302f595d27  release/kernels/contend.by_instr.json.gz
67d6f90acf139e1ff010afd18931c4985f94701dc2be4e2e2831c7240155e0e6  release/kernels/contend.by_unit.json.gz
6aae1a59efa48108fd5640fbb8518b238faaa054803b18a70587e8e8cdf98aea  release/kernels/contend.ccvtrace.gz
dce90affe7172f9758207e9e30be3f624270561185ec27c1ae0b5f6e114318b4  release/kernels/contend.log
1c408e87e2385d070dea3f70482b6864ac1208d89b1d402556e8d2a6c1ca6319  release/kernels/contend.oracle.jsonl
a9a3aa2908fac96795cffe9264f98eacb67a1fef4dc8d246a331548e81291ebc  release/kernels/contend.sv-hosted.log
0e6f7eaf7ca7d8f7d6dbba302ccaa540846f562ec9108d6ccd5716f29d20a5c9  release/kernels/div.by_instr.json.gz
db1010de3b449d3dd416060eb2bf3399aebab8c78ed3ef066caf85c8d32d0136  release/kernels/div.by_unit.json.gz
a2ef9245a4cec29486deb5ff8fd4529661c7ab6f0e727b5715db68de7c52943b  release/kernels/div.ccvtrace.gz
5c4efe433f2f00e5fa446454f80cc7fa28596b73517b95c257a7dcf5524cdfba  release/kernels/div.log
cccf56cf4d6ce370ecdd4c3bde78b452e84061c767c64d45b7a63f495bc9be7b  release/kernels/div.oracle.jsonl
5d3d37ab7b83d69c5eb046e6e893558551b2dfeb26b5d45e5f296d6816313a41  release/kernels/div.sv-hosted.log
3b95a3b7aba3965889e19a9822435951f1dbaff0de648233ed56820bf492a874  release/kernels/divchw.by_instr.json.gz
dcddde28ce0e47a4e207d032c4bad73dd7dd600f08d2adb3625e7b58e8696987  release/kernels/divchw.by_unit.json.gz
2dbb5c924e83bdc847c9c60cb0d927163c5b37a2527de6246516e891196a9d01  release/kernels/divchw.ccvtrace
f9c3b9922d731b3c6035ed3cfbab34582bbe2aff95be35326277afaf49f01179  release/kernels/divchw.log
d83c050064d38536342d08ba639aa7126ca6c006ad04671a8a2f124f353f5fd2  release/kernels/divchw.oracle.jsonl
f8cc6256f4fb17941bde9dafd1538eed50f98438c6677f38e2f4bf37252e5642  release/kernels/divchw.sv-hosted.log
e9b3ec5de22b53c93fa7722bc7b553714159b4e0a5952572df17589e59a8f852  release/kernels/divtail.by_instr.json.gz
d7ec56bd22e9d2f1b5807abbbe66fb44cfe073dc8a5d43d188eb2ae41b719386  release/kernels/divtail.by_unit.json.gz
8f368045788b714422bbb51593967627bb1f5c94a2e2ad68c63913c9320607ce  release/kernels/divtail.ccvtrace.gz
810ac4232d11f62d223815e133e21abba18bd984e392ddf9e251082c22744f23  release/kernels/divtail.log
961bef320919bf98bf91a758691479124d7fd4e31c39a0a210356dccc4d3f2df  release/kernels/divtail.oracle.jsonl
9a85932f78e4bcf51611652eba54e57f1e129a550dcc64d30e5d810bc2496469  release/kernels/divtail.sv-hosted.log
51b3e534f046673aef7ecda97ccc3677e315314e41fa765d37411df7233f42cc  release/kernels/divtail2.by_instr.json.gz
c0ea5198ca9fc96d32bc5243fc59875010ccc7de595571a971719b24c586f391  release/kernels/divtail2.by_unit.json.gz
4efc0a33d6a0126e680aca0cb31b6fe4f37ff2a6eebf0c396b62390bc3523213  release/kernels/divtail2.ccvtrace.gz
481181ba6fe447f00a4d963c77f87ccda3dba4c603b8afa8acb1baa7264e71ee  release/kernels/divtail2.log
fb5d732fcb6cae18ac0d6db597a8a2ce050fb1278bf27e63c194d3dac957af28  release/kernels/divtail2.oracle.jsonl
73c0278ff98f38bcc68f71950405c4f1b1a2bd7dd4887282cc8e3efffc4af140  release/kernels/divtail2.sv-hosted.log
9b1988e425d869ed19484be7eb1281b7ed9b0b6b6e01ef97895c08a503e9bacc  release/kernels/fence.by_instr.json
f5ab0518907bdaaec339efb40125f59cff7c8493a02d1a60481365bbbeba8aa7  release/kernels/fence.by_unit.json.gz
f2e689801c41d59e0231cd1acdc562330047411622d6f2bdf20ad3d95d0b9811  release/kernels/fence.ccvtrace
ab4420403260402534eb30f1e6c84594bb5225d3afbc1261e48a455bf0bc5a0a  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
056191ffa9d659c05303a2fd0a82ad1dac0118b8ed54a73d314ef62f1bd037b7  release/kernels/fence.sv-hosted.log
0efb35cf7b8659a472f4a70140d8e0ddb760f806364ad0435cd4da7e69a4ff7a  release/kernels/gather.by_instr.json.gz
643d5992d3d82a67a98409d58c4f49748dd5e5d4aad9d24a902167ba612f2629  release/kernels/gather.by_unit.json.gz
06884fe5085652cf76922feebdc98db0047c90c9419e701afeccec476ba8f2b9  release/kernels/gather.ccvtrace
d890345f7bb20e0fcf4a82b9548326b9a59494892213df2170f1903d09553d24  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
5302a0695c36efd7ff11bace45a893c2cad3205818d382257a101770ed30077b  release/kernels/gather.sv-hosted.log
700a1943f6918a1926bd479e693bf39f13fe1771097591684fb241d13d3f56bf  release/kernels/hit.by_instr.json.gz
1a86bbd59473204276f6eb18cd1f45e74de2bbc035c784c5463ff50018350359  release/kernels/hit.by_unit.json.gz
d6b70e522d8a0065778663e8d9986786191a839e5415f729918133268e3e3d24  release/kernels/hit.ccvtrace
048a60993dc32ee5af736525cf8276293142cdd04383eec628317cccd4a08943  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
2df479608288db96d6cf88a955535288b74a5d3ca1a5680694db53aa2babb37b  release/kernels/hit.sv-hosted.log
45a883dd0d1460186fd6f98b52829a4baa0635da01fda15d3eca933e92c88d3c  release/kernels/lanectx.by_instr.json.gz
90c85c7d846d6eb586abc9ed7285b803628b4e5476cda787f669539b23471a88  release/kernels/lanectx.by_unit.json.gz
8baf9ce6d622e1bb4bda6ab907992c2e3cec1bbdda98b9ef2c0400201d7ce745  release/kernels/lanectx.ccvtrace
9c0f54370291ba2d4d8834ae04d8d5098a135a357d56c59c1eef4617651ec9af  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
c3a6685df5d69d3711342da3c53433e34240e144e5863095b738db3c665e5ece  release/kernels/lanectx.sv-hosted.log
fbcf781d575edb3aabf7ffd5b681662245bf88e2627183162d2e23be35e9627d  release/kernels/lanectx2.by_instr.json.gz
1f5446f2fb135b3155b3704498cefab53f78e8e7cb71be231745f873474d8ff4  release/kernels/lanectx2.by_unit.json.gz
49738b584a93a5d9fbb6b6facdff98254c05c68e00f4d324494fea6cc3e96d5a  release/kernels/lanectx2.ccvtrace
aec51fcea136c686551dd918c2ef500fe8993acd8bf3983308cbf6aaf806e41b  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
0ef4d4e0b2962fb53b7daa80fa64f8768f78b4e1e33052216b73148bbc7e0178  release/kernels/lanectx2.sv-hosted.log
55c52816f240f4c7ad064a3b17fd395db6405e29a947103b4f48e09fc91cdedd  release/kernels/late.by_instr.json.gz
1547da972df6055e5258d8cef61a3a9a4a9885bffa2be281cb59f454672dfcad  release/kernels/late.by_unit.json.gz
3894af9c755b73370ab6d3b4c84ff7d0fb0286b9d33f6fd8b43ff77969e7a0fc  release/kernels/late.ccvtrace
f6e206cd69587ea899ca03a1314d24553481b10f24e7d051c34d450e68d9b5a5  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
b6c6be3afdc61cc3e9ab8fe8ba8c217dc9abce6a1d3d8f174d546966b83a777f  release/kernels/late.sv-hosted.log
0fde3c1542ae9cb0e9fc29a26210fef7690e48d86a12e441f9e814c7ffa40559  release/kernels/ldpar.by_instr.json.gz
ab4fece6caefedf0b3004498afabb8fa5db58697778f4bfa66873c84e40f3dea  release/kernels/ldpar.by_unit.json.gz
4fea9fd6c49c883cb1a3c6e26df435e96da40e8981cf03bac24fb957ebb392c8  release/kernels/ldpar.ccvtrace
b9415390564e662a7f5c4de1ed4368e174ccaaa92ca49bffbb5cfcd2fbef7968  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
afd2f038126308dc4231c8c9fcbfb971941ddc8fb97c30a3e10f18c01f047f6d  release/kernels/ldpar.sv-hosted.log
d14aad4ae5a7f7eb5ef166c23ca97d274dfa10f593c367c244bcdd561103cd78  release/kernels/lnorm1.by_instr.json.gz
f752d8e65ab1aa2f5239f66e5674987651c9d75b2aecb54051d9cc719b828ec3  release/kernels/lnorm1.by_unit.json.gz
191bab281cbebda3b07ab3e1363cab6c3048ee1fd90654372ec509a509bcc066  release/kernels/lnorm1.ccvtrace.gz
f82dfeea440e8e75f6cd18301e24d57137629854c672891c72b36984d3414890  release/kernels/lnorm1.log
0560d358567beba7a91dc402d63be993d8e47b1fa6edda42bf6f0000f784c568  release/kernels/lnorm1.oracle.jsonl
661b1551714b883b5933b929e92c4dfbfd519039f92f737707b7e321359869e1  release/kernels/lnorm1.sv-hosted.log
6e079a7d2a4647a3cf212974449b8f07ef6871dfbd1ebb64e132a5f9f56f47d3  release/kernels/localsp.by_instr.json.gz
103a332655b60168a42ade1f38f84a30b95b7f0329955edf7e5d5109b9847d9d  release/kernels/localsp.by_unit.json.gz
2debee2d37d964c21dbc77482732a0f4e094a5dafcffbfd2ff022ce2f84f921f  release/kernels/localsp.ccvtrace
14040d6a70d9d0992c97e45207612fe0cfb3196e40087f5d3a5aa48b67bc3255  release/kernels/localsp.log
838201be0a5ffc6f0c09659108ae76cfa47abacb8808dd0e79d194089eb7fcae  release/kernels/localsp.oracle.jsonl
6468e7f2cf3dde7af0e8cb93f02b1c34199c354682a76a813bc13d8831fa6d87  release/kernels/localsp.sv-hosted.log
746103bbc9a5b19142bcee321040b3df0487abc9e101bc435c43d53e60938470  release/kernels/loop.by_instr.json.gz
a6bbfb0fe73d3841783cb8af3994a4bb21b3f102b906853df804d8a3d4e82d7b  release/kernels/loop.by_unit.json.gz
4c9b892ad33c035f9a06abb88ed43c2e6d1327f21b13c19874327cd359cbc2c6  release/kernels/loop.ccvtrace.gz
ad2d03754c30bb2ce157f298022a0f26f4ffddd3c3ceb9f76b8798262d4ba112  release/kernels/loop.log
f86c35c22ffc21c65b04e75943852ba71c33d450d97356282eb0ef950f91eafc  release/kernels/loop.oracle.jsonl
0768111da95dd5c8a684f3763491efd85b28e5be55c3dd2304ee9b5f0bc0d7cd  release/kernels/loop.sv-hosted.log
aa3c0965b66510aec22bbd6ba5ef11093ccfc048c6611b3d1547dfbaaca6b96e  release/kernels/merge.by_instr.json.gz
ec367e98915524744158f74f6758443bf7869bdb84082642d1ff6b437edf79e7  release/kernels/merge.by_unit.json.gz
624318b617bdc37b1665a63fffc6a10c03c891093b67a4ad506054f5710828a3  release/kernels/merge.ccvtrace
695cff446b8b79adbf7c9d36f60c3e8203ded5ca06978a9d7942bf4216e2c50c  release/kernels/merge.log
66f129f485a925ea5e6a6623b04e6af664baaa3f1a55f1eaacd083f7f97fafda  release/kernels/merge.oracle.jsonl
8f31faa919f65f4dceae975df18cc34af118ef7f9cab0cb50ae8f43582bde2a7  release/kernels/merge.sv-hosted.log
bf10e2abc46b37ec4d6fbd35d2d9b7690a668c2b5be9418a1a3350a722f7bf80  release/kernels/missrun.by_instr.json.gz
01b24c2a5c486074fc1263a304bbbe1a080adb43e9876f9d3e691f98d2a28ae9  release/kernels/missrun.by_unit.json.gz
d4719937cb0cf7fdb3dc3b100f9ed8465578f8cf50935ed29a534a6e817efb09  release/kernels/missrun.ccvtrace
37ca49d6b93b45bcbae6bbd2eced74b9f55dc2faf38c8330925d1d46b51a239f  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
a7644c71eff5d6bcb09a8fe8a893fcbe5ce1dd9f70450e0ead3e1d011992500b  release/kernels/missrun.sv-hosted.log
409cadcda65d693e4117c2cac6ab3005ea3db9f00a84ecd841a27e525d23b9f5  release/kernels/mload.by_instr.json.gz
eacf46c076b3cd74ddcfbf3d0852466874c7a09e4e7eda64e98d012862c2b119  release/kernels/mload.by_unit.json.gz
22d152d84c3ee7fb50487449bcdd57002269621d697ef093011e6fff336c4629  release/kernels/mload.ccvtrace
95e650733babb10b42038e4dc1142f9eceaccf0974c56b7569b6efe890d63c88  release/kernels/mload.log
753c81546125a3b84a418ce1ada245041566726ee3b41d35de4a0917df802071  release/kernels/mload.oracle.jsonl
2f76f7f03a0cd2e63d990a7b7744a290f88cefc915cda7b034d680f07e683002  release/kernels/mload.sv-hosted.log
82344d9de350331e596e4ed4faef3ab52e77c43ee75f2cfc9db4e5e3e0189652  release/kernels/mlp.by_instr.json.gz
bcdb27d142bbe7ca7bae544d37aab12e6163aa0ce37597d4c9cc4b7239cfa044  release/kernels/mlp.by_unit.json.gz
722269d402fb968c25e9e9d0217cff7e94777de029ad1197f938a44397eac42d  release/kernels/mlp.ccvtrace
42322857c389702d1001d4e0ec79451c5a10ecfdcf2e46f0a15b243e2105c71a  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
9c05ada1b83542c363d99ea14c5c772d18e0a0f90ab7ca6e56e45e9c05fed0c6  release/kernels/mlp.sv-hosted.log
e4eec58f80ea39135e93d79ec2ca6aa41ed4493630c1e5f44a0044a7451edae8  release/kernels/mwmiss.by_instr.json.gz
d6975be3d7652d663598b3644162949a226d75959d3de516ea3d3ece64d13ed9  release/kernels/mwmiss.by_unit.json.gz
2db92f553bc62f66fe405ad7f8c64ea4fead65f58d5c7a5aac7763f45e2f4869  release/kernels/mwmiss.ccvtrace.gz
ffec892a43a58d231bd83720c6a04e45c626abb4303202bd6f2dd98e3ea5e2b3  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
d6c95b016265f61557b015dab3b893325d9e89221e845a347c5c78dd401bb0c0  release/kernels/mwmiss.sv-hosted.log
30d270eafc2764a0f72a3e5d3b02e1ef728f24b3bce3e3c8df231514aa6bc443  release/kernels/narrowadd.by_instr.json.gz
3473067fd10192859ae6c7d60ed7c985ed19a870b2c8e3055b7a28ca907afc6f  release/kernels/narrowadd.by_unit.json.gz
ea4ed98b251c25a7d4e58c6328d5df19be299724ea0f1dfddba33182af171e03  release/kernels/narrowadd.ccvtrace
204fabdb897e17c9c63b0099a92baec607777fca2d85b7dd1ff3078a7f116111  release/kernels/narrowadd.log
eab45f36b76a7cbfe2fa325023665b9e56d93b74cb1d04ac1bb1fc2b6a651ccd  release/kernels/narrowadd.oracle.jsonl
d3c705ce5ee4f9dfb8e13ebcc3e78096070ab153a73de607762ac8904cd12102  release/kernels/narrowadd.sv-hosted.log
022bc35e2a0c050bdb0dd54ad587d672fc9f419b15e2a9d0ff0766d53ef3a844  release/kernels/pgcross.by_instr.json.gz
a1afae8d86938aed55a90e61be41c8aaeba48c8ded9876a7d9779e09706bcd02  release/kernels/pgcross.by_unit.json.gz
b09b7570c6368f77b9191e3875f795d5abba36ce1ffe074000c5493f468b0af6  release/kernels/pgcross.ccvtrace
c7d4b000f3e5fec9f6cd8ec53f11dca42edb098d2eed0bf15e837b2e2a689e87  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
5c1dbb55b57aa837c0eec4d80092cc26bc421d7c33346f22ec3ee8e11897ad98  release/kernels/pgcross.sv-hosted.log
8547af0db78a564535c1134ddb34058666f0b33205eaf0146caf02118b80a407  release/kernels/pguard.by_instr.json.gz
76da3bb1d044848c1735b194d52a095910f689614fd992405e328b4f45895c54  release/kernels/pguard.by_unit.json.gz
8415a4279a2658e872c43d45650d7895f1134c0cdaf77aa10e5d93f637f8ab4b  release/kernels/pguard.ccvtrace
98f3f53470bdbc4cca17eba5d48adc978ed1a7118f6e62048d119ea70d3e1e5d  release/kernels/pguard.log
c65e71f082defade3ed0083a69280af1d14d0311a68bf55d8258dd31cad05810  release/kernels/pguard.oracle.jsonl
2933893d43e7cfb22a0825a740a464db4bcf7ed5460d10516a23edc43902bbff  release/kernels/pguard.sv-hosted.log
80752fc65144ef4ce8f640e7d6b9b8b8334032d4c4669f8bb0a57660e2456ac6  release/kernels/plog.by_instr.json.gz
7fb1ccbc7e06114f44064e98ae9152df7034d703b900f5e01d761ec3c3559b8e  release/kernels/plog.by_unit.json.gz
e64569cff9acfe70ddf6155f2098128bc9dc23d103b08b339d1a181941a743e8  release/kernels/plog.ccvtrace
eba127ba36a2a067ef0ba2486884eaa2320bad5160c7b510a21d77d84e6868aa  release/kernels/plog.log
16b55e1a7ecb24de50dfc324efc9bab38e2a10c4455436cd12558180cb100207  release/kernels/plog.oracle.jsonl
d542399f8f54b4c90756ff4c420d2b570f4c4277cc3c5e5f10a4cb5b000b68f8  release/kernels/plog.sv-hosted.log
a462497722c969d36abd6fdd1072cc1a9443b7e419139476cee068378e5d9388  release/kernels/pmovdiv.by_instr.json.gz
05f1ed9404b376e6ff590b34889d3a41456042892d5dbebc72a68eeee2371e28  release/kernels/pmovdiv.by_unit.json.gz
cfccb2d0a4369295d239f1b23d88b379d2494c76c898154f77688a5c344b7664  release/kernels/pmovdiv.ccvtrace
92eb2b341fff6178f23eba67f6319aeffc0acdfe86003fab0f9cd793ace41698  release/kernels/pmovdiv.log
ce496b9822eb17e0e0df743ba3185a7793f177e9a6f82f69e9704d50baba450b  release/kernels/pmovdiv.oracle.jsonl
d09900132ed22d6b4db087b365f732d926d07d186ae7658a5a763542def34c9e  release/kernels/pmovdiv.sv-hosted.log
015d7d14cb038a6feda1627343b58da850bc1e59d995614fe214fe6b5ce5b755  release/kernels/predkill.by_instr.json.gz
45b490cb145d0b939061b0330db7c61adbe974d19a3bbe0162699b28c92ab4ff  release/kernels/predkill.by_unit.json.gz
cd80718c678df859ad26dbbbeeee4f73f92f1bb0741644f2e39019602f5ff7b6  release/kernels/predkill.ccvtrace
1f0cb07f9fd1ae1100b890fa43ebc3d5897e64d54603d627267982dd2c1b8460  release/kernels/predkill.log
7ae2a885ffdb4067c67e535cb29586e3ab01b6695107775c12a76494e703751e  release/kernels/predkill.oracle.jsonl
a0f65757048b1aceef2050c8a899a9749c33a3c1583e46cfdcd39279cf4a0c58  release/kernels/predkill.sv-hosted.log
6aee8588428464b626f332b1458022c06c7d19842e098170b837b27ca31deb62  release/kernels/predlane.by_instr.json.gz
d82b75fb1f1d07ed7856557f60bf90e3353443d8c8d23f9db5b11b5d1ead4028  release/kernels/predlane.by_unit.json.gz
60199bf631a2dae91ef5c5ef02cfbc8e0b875af8a335a03f230972d6e93e90a0  release/kernels/predlane.ccvtrace
2a599ee87c3799c45737139058a794e191cfacf4d60f5d33f6768fbd6acb2f39  release/kernels/predlane.log
8b1aa202a6adeb206ac8a8de238ebd8af029e720ebacd0daf08ac16eb1e52e82  release/kernels/predlane.oracle.jsonl
6e87b36c11876d94ea75d746ca56c1716c79d636497d992aa835aa202d08d0aa  release/kernels/predlane.sv-hosted.log
11416c57d9706467fa54ef2ae165177f3698a1c6a6730c71204f388341784a80  release/kernels/predmerge.by_instr.json.gz
da7b55f87a202a54420dc276a2ff874516e2bd2e2c10ed9ba913ce83102307f2  release/kernels/predmerge.by_unit.json.gz
9b5c6decad13a1060835de2b23b148715edb8ee3eb7cad10dace12c597475836  release/kernels/predmerge.ccvtrace
454308cc8a3c1f74ab7ff003577de515402a4a81db6e3a680b0c79c241abd87c  release/kernels/predmerge.log
a550c77ac6a5e2548a4651924c69dd02621f30e90258501780c6e9e5a506b6c2  release/kernels/predmerge.oracle.jsonl
0b8650119f025951a10a0d0ebdae71ed9b85df026625fa8882c5f23ac28b67aa  release/kernels/predmerge.sv-hosted.log
7b74d9f18026670ffd7ec0a75724ff457b55d3143659ccf91ee1cf254cb04a4a  release/kernels/predspill.by_instr.json.gz
088ad1b9bea4ccf9663c11fb7069a4cc03e07e1d037455ffd2ac694d369502aa  release/kernels/predspill.by_unit.json.gz
ca596a91e5b80e8d403ee6f90a52baf9727043f864afcebfd548f4944698e02b  release/kernels/predspill.ccvtrace
e2a2fefd86205212d65b6efc06b06b327cda982e466c2e3e2b6efcf873e815c7  release/kernels/predspill.log
282ab9de66865a1b513e4e53f6c48f838b25191a8107ea454bc202c574e35bcc  release/kernels/predspill.oracle.jsonl
0dc6d16fe355d6318109bca3a5278943cd5ccbd67fd7bcada8b219ce45fd1c83  release/kernels/predspill.sv-hosted.log
90f33f04a7c6f514262a0cc32883066c69ebaf3bc9499efabcea71f7a83a446f  release/kernels/predswap.by_instr.json.gz
9574ebf477d41c40883c829c90c08c424da33f9ce8902502dcd33407bc339d0f  release/kernels/predswap.by_unit.json.gz
db4e910fec9351c290fa9c8d099bf281c05e37c4b44879efc19cad30b27908c5  release/kernels/predswap.ccvtrace.gz
bdb334d19be3c034b9351b33155c999d59368888951b0ddfb7ca27a2e3787039  release/kernels/predswap.log
268973fbcf8c00c3a13c271d5d08306d16899b2d4152a1cbce50f53fbb669e42  release/kernels/predswap.oracle.jsonl
d7fb742f61a7122418413ac09a3c4f5177359ff3c2f49e13e18bdad713c55f6b  release/kernels/predswap.sv-hosted.log
58e7b116f96b258dff6f9b5e9c46e846abf400fb8496ac24f0f939bc652e794a  release/kernels/privwin.by_instr.json.gz
252c27a437997016fb35d2ba4b50e244596e37b021ebf140029b7e22e7178ad9  release/kernels/privwin.by_unit.json.gz
1ff6ee78e89bd5423e75e1349b3b811ba6dbda7d0a7bcf71cd7df3973dc98f92  release/kernels/privwin.ccvtrace.gz
60e5700ce8c9383b263914a4eddc747bee111cfe431ed7c4b76e81181d0a1bca  release/kernels/privwin.log
59cf1cd0f426d6d51359fe30956f329d533d217b412bb4c51ea024b7411c85a5  release/kernels/privwin.oracle.jsonl
bcd87a21c8b4e1f2395dd6207acacbb2b0d49860b4f95d9fe959d22a2cf077e4  release/kernels/privwin.sv-hosted.log
46f7704c324c74bfc772740aac4811b6e5e8932d6f575597f207cd8bb7dc77cf  release/kernels/provswap.by_instr.json.gz
bae0121b957b4f6707f8a55c48b8d68cc841030a5b6b24dec226c08927f7e571  release/kernels/provswap.by_unit.json.gz
c53c5baccbb980c4b533add76edf230c3bc8388c5fbd0d38607dce1f70b60335  release/kernels/provswap.ccvtrace.gz
c8039f61af57e4f7ac3cb3fedbd71f1d6cae02cd3893afa072bb20cce70dbb3b  release/kernels/provswap.log
2af252524de533d7e9cbdc2dc97d3dcd36007de62448703ce3e55fbbe9323da8  release/kernels/provswap.oracle.jsonl
c25040a39c88e9a327e2ec93c72231067cd5acb24223678f4599d642bf3e817b  release/kernels/provswap.sv-hosted.log
56a1d19b2da7412d9b58217c1c695bddf2c98fd1b8c44fc8912218fc1f09298e  release/kernels/retmiss.by_instr.json.gz
5395fbc6f90c9aea2571e9ffb36884cd2944a3d975ebf02899b79db9d79e6618  release/kernels/retmiss.by_unit.json.gz
9a857f2948b005a7c1f194d1fb254a5caa30ffc2e7fdbab1035a84d61ea81fe4  release/kernels/retmiss.ccvtrace
80a550dc20ab5ec2f3a8aaa7d656d6ff0e3af87d7535dd26c4fd9482cbd5be3d  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
ef41eb420ff84462a620ec6802714a997c36c5af3d8bdfd3a67b4fb592278049  release/kernels/retmiss.sv-hosted.log
58dd3ec1972fa6cb4aa4dfef30e190b17f4b33a752a1fccd4552e0b045f59c7e  release/kernels/roconst.by_instr.json
0114b0e236598ff2f62f9a7b144caf1dd216425d165790aa9c389e4770940832  release/kernels/roconst.by_unit.json
a111c98ba58ad5efd99beb5dda0c71aa74d94c5880621cd6b2fccd337f17b3ca  release/kernels/roconst.ccvtrace
160dbff7e8be8c98570f94a65115fb48166d9cbf0a35f2709f8627e99926aa2b  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
f499c0358f02eba02429e8498babd4782bad74cf03d977666460a21d15003e3f  release/kernels/roconst.sv-hosted.log
eb33497aa21c298e795b7968777afc0f234c9b95bd42e587c4fedc44ec212e74  release/kernels/rogated.by_instr.json
e8da13778e5602b6b42c85f8ba1451b25e4432a02f6dd539c400f380c7405385  release/kernels/rogated.by_unit.json.gz
6b6b7dabc78ed1084dda6e3b56e572a47530317ca605ee87f9bf1f88dfaeb5c7  release/kernels/rogated.ccvtrace
a6b7a5db16460c7aa92e01e8869e6d57e00388901f9759132e569b064fa5db1e  release/kernels/rogated.log
365aec1aa6a3381a37b326531b56ee246af619ff97fb9647aec696ae5952f520  release/kernels/rogated.oracle.jsonl
cb49afc049c1ff7fe8255c1bd7848f43b48957fcabec519dd3ad9c14d9b9a8eb  release/kernels/rogated.sv-hosted.log
e83ab1bc7cca789a473e6bda52ecf1ecacb0f825e43b848de5a72d642ca508f4  release/kernels/rokill.by_instr.json.gz
4a2bb0b4e96450c7683fd39d6138805c525f2dcdf1d7c82fb2ea6946969d6399  release/kernels/rokill.by_unit.json.gz
733a6a08bef33be4b10fbc19f65a7182db9020a58513cca7592e83a32ba2123b  release/kernels/rokill.ccvtrace
fe506ea5f28fd7d16f215d3a26d4dabd89bda1edeea989626c5d8dbcbee809d0  release/kernels/rokill.log
cd9755afb60af5956aef8b8bbbd89bcad40980c4c34dfc0e585a078b0e4c5a1e  release/kernels/rokill.oracle.jsonl
8a2e58ca32740e38751e65ea3819b012def3718857a666e4daf03b9e9673ba8e  release/kernels/rokill.sv-hosted.log
b72abed34c6d8c587d29ac4f264700ee3c8c097b55dc7f39a0ad53a434ebcd7c  release/kernels/rokilllane.by_instr.json.gz
454a02a060f2b780323f5a7d2333b9cb975831a43c0072e891cc868696b71655  release/kernels/rokilllane.by_unit.json.gz
b052c7501002e9232ceadf15c0d528363ff0d4d50bf560496b707f5ccdccc6ca  release/kernels/rokilllane.ccvtrace.gz
146e657c1879ddd03189bb5610618eb8c043a7b0656b2e89bef009841ba296f6  release/kernels/rokilllane.log
0f5b123f2cb79edc6cb6d524df96b7e0255959042f6db9de061feb7255acbd9c  release/kernels/rokilllane.oracle.jsonl
3271fcee87ef96fb9bc7fa6ac73ad99c77d34117fb25393d6631cd225ec35675  release/kernels/rokilllane.sv-hosted.log
ee749c116f90cb7c23fe8feef435472038e97b9d98783222dadb57f7af78b774  release/kernels/rolaunch.by_instr.json
5c1f79790be57191aa1f7fdb1112704791136c0a4847299b4b914a10d771481c  release/kernels/rolaunch.by_unit.json
0274481d14c6f1783b5b994f020a684b3f566450e7eb2cbf9579bd0b5edf233a  release/kernels/rolaunch.ccvtrace
c46d1e01104ba2991e0a29f42db9a823fa8e92143faac8607c83c67bddc96556  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
d5405c8fbcb348d1e60da3baff4e9d09b1e3bad7b076e3a9e4da98860b871780  release/kernels/rolaunch.sv-hosted.log
58dd3ec1972fa6cb4aa4dfef30e190b17f4b33a752a1fccd4552e0b045f59c7e  release/kernels/rolimit.by_instr.json
224a43b611b640f5c46953db417cb9c5c978d7cb8193bea03638d89322b1c9e8  release/kernels/rolimit.by_unit.json
e52ad5f90c20cdab56b645ccdc3c0228ed847f2798b6d52798473af036884e7e  release/kernels/rolimit.ccvtrace
275f8e07cdbd14fbb5db06fe9f084f1eee0b4a1fb2d8745c31113e40800664e0  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
ba1460b620be638de355d427d91efad6f148778df8b25a4701e3645ebb23e044  release/kernels/rolimit.sv-hosted.log
3879d0d613fb72ea4d5e91234e52a7f8a6aa16216bbc8f39fda892bd0fd9e11f  release/kernels/roload.by_instr.json.gz
6d4b0e40a0fdb59f189eab9401b7ba7890ab188cef3acb5c7a671ad5908bba05  release/kernels/roload.by_unit.json.gz
a47c149cdc693320eeb2c4dbd3399313fd589867fd3d88bb55e29ecab0bbc459  release/kernels/roload.ccvtrace
04fd6d1aadc57e0256e97b78598f9bc7ed929be218d97cf37c38e4768694247e  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
f45e54f338877789016c3c6bde717d45ea05c670930094b41412c448abf5e161  release/kernels/roload.sv-hosted.log
6dd3bdb0d1ebeaf4d81f7618e2498977e53395add75f56d57660c3dfe7e21878  release/kernels/rope.by_instr.json.gz
aca7ec12115080c3f0164f8686d91b9ceb32deea1dd68428fa78ed3782c8fdb8  release/kernels/rope.by_unit.json.gz
8454a0762394c729f58e0307a5704ce9624949b9149c6feb7670b30e4f7fbf9a  release/kernels/rope.ccvtrace.gz
7cc6a935d795d0117f7358afe1f320849a5741d37bccefff1100180c446763aa  release/kernels/rope.log
fd37117c0d7db52680f58175fb2d4ed757fed09b6313dce0df75e481381a74e4  release/kernels/rope.oracle.jsonl
619635134bcf59f0133c357a3cbce5b2cc60ebd2d8e42cf0d7250487147c030b  release/kernels/rope.sv-hosted.log
379680262dc8a00645dcceec5259b238342de8e15eb64d9a7b33e3a983be5d21  release/kernels/ropediv.by_instr.json.gz
0b82823ba57104d1c49d17de06d8fdd90070458abd0c9d83c740950c6e0952c3  release/kernels/ropediv.by_unit.json.gz
a2cad98b0da9fd0c47c55cf3b31cbbda3e3b99537ce59f73adca967c91bbec17  release/kernels/ropediv.ccvtrace.gz
c828823556ba56c469a947eb9049a18912463da63dbcf7021334ea659d926c6c  release/kernels/ropediv.log
9e08555a01962947245e28a40ea066a625505370dad7945a4433a5ed893b9f03  release/kernels/ropediv.oracle.jsonl
bb949672cad0faf2423d7285e097d12f65ce4f24443fc069826f1e8e1ae62163  release/kernels/ropediv.sv-hosted.log
46469a485e15dbc78f3adb1a3b5d058ca9ab40db9842ce3b3f640c1529d68835  release/kernels/sel.by_instr.json.gz
99ca40e43aba918a4c34b63bf84c76f4343293d3d1f3b10ba1b61e0af76d7606  release/kernels/sel.by_unit.json.gz
e82d9dcd87d68515fe2d335b41ba531ab8f1ab62243c9ed2b5cdfb7681a6da3f  release/kernels/sel.ccvtrace
52a69c35a92e8bdf1c57f7478406033cec6012709341c778c4ebf6b7afa9f690  release/kernels/sel.log
8d76bd14cc86b3e6fc5ff338e0a63e58014c961bd71bb08407792d5151d0e41a  release/kernels/sel.oracle.jsonl
eeb905e24603dd11d5c6bd53f985307062fad3f234921869962fd804719ee6e9  release/kernels/sel.sv-hosted.log
41867b050087dfb79cb2623bb6ba1fbed06d4bad0679b257226fbacea6fea1ef  release/kernels/sized.by_instr.json.gz
fb621bc7ba49ee5585a86e280787106cc3191dfe9f594aec65359fb3677ef4ef  release/kernels/sized.by_unit.json.gz
b9fc75a5a018493630d2beae815d7bee207cca2f834b0aa19396f60a38e1012b  release/kernels/sized.ccvtrace
3deba06d814c5a9bcc6afaae59213d89b462c13561d98564dd453482f2a00b82  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
549e9a7b8ffe6f61273da6974f2edef111f8d6f8401d39ad6e7d436b376c1626  release/kernels/sized.sv-hosted.log
54f740ba71c6a405f9fc15e473a90a2f8bab23de614928640c86200e18e310dc  release/kernels/slotform.by_instr.json.gz
7f86360935923b4ae55db8e8f6eef4a5276ace97eac691845490b50239b0eb62  release/kernels/slotform.by_unit.json.gz
5f9f1bed3a424798699a8a10f4f65b78d49b86bf0aad88c347117524b04e44ea  release/kernels/slotform.ccvtrace
1ad8ba253246a3ed4880016a0183535f90be80364ed51c03d5d141d604adbb4e  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
bfc8a6440b603464875ea74538d9ec037aa4679cf422c7e3957f99f67ddf11fd  release/kernels/slotform.sv-hosted.log
fa80790f9f5901c91b472dfb514bafcf492c821b34ae6b430d22b3e28f6f0450  release/kernels/spinwait.by_instr.json.gz
4306749c4282acf7ec3f40317d5b38b1a59e038e8aef3afdad8bbb51e3558913  release/kernels/spinwait.by_unit.json.gz
277fdf8826e8cb5ca7ce0847796911178e6e9c2e1b4e171259149cad572b29f3  release/kernels/spinwait.ccvtrace.gz
fa6adcaaa496cb6b651283033a8a7cf21ed875587e4564dc9c74ff15926d9be1  release/kernels/spinwait.log
a4e8c1343631f7c450b509f3c79a6434e7d25fef5196b72f0d8289c9915b70cd  release/kernels/spinwait.oracle.jsonl
8d85b08a27fed4ca477068ce753997402c9f8009a511124cfae15f9fb9964299  release/kernels/spinwait.sv-hosted.log
c9c3a9046a07eb5708adc5376edcffb5fae0f603176c2fefa89693b7079b13ee  release/kernels/spmbank.by_instr.json.gz
319c214b3dc3a629b30c8a0e155ad35d900c222152dd4a07f19c5b338015631e  release/kernels/spmbank.by_unit.json.gz
ff9115a4f9b6dbed1bc7b48ee03423bac4e9e552c99e9279a94f329908229780  release/kernels/spmbank.ccvtrace
d2256526ba858f83e8d675588831f63814c290c883591e5b49a6d644392854b5  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
dfa8f415bf023cc8f6fcd5fb11a662ccae003cd51801920f4beba49310dd2047  release/kernels/spmbank.sv-hosted.log
c3bbf9f809c56cc282c018f7b9343156fecb661933f1f4378b701312e321aff9  release/kernels/spmlast.by_instr.json.gz
d3eeb017578a17826aa967e7c50442050ae1a0648b1071b1534e8693128285e6  release/kernels/spmlast.by_unit.json.gz
4e0bee6e28894d46ead9c2270d836371bff1e2c3565f9414c6c96d9f0f244fdc  release/kernels/spmlast.ccvtrace
09fc204090b822ddb9fc2aa01128e668cbf4f46a539c5d5906a8b009f4ddab2f  release/kernels/spmlast.log
058bd26df96d7abac4295d031ab57caba454dd288a7dc17e70f3a95259914bff  release/kernels/spmlast.oracle.jsonl
584a1bafd34ae9e6d1be30b6a25586fdc4636b823b60a765002c8bf9f9f13b2f  release/kernels/spmlast.sv-hosted.log
ab4b595d813f566a167c50b29ea7bd83691367f7d00bba9aa002871b6b80b971  release/kernels/spmrmw.by_instr.json.gz
710f1b3caf51936f24391322b0245d3f9efd470cefa752be29bbe2ec06fe0221  release/kernels/spmrmw.by_unit.json.gz
ad0e7c2af097c62eb2d439494b30d3f381f1cba0adf81eda300927061287e38f  release/kernels/spmrmw.ccvtrace
c7761e69f2777bdef7c19897210107fc0706b1fcac7b36b6c5048f0e62f99db3  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
c3da297487be5e2a33ab14e2063712098a4959ffc3ba550478913158fbc44a12  release/kernels/spmrmw.sv-hosted.log
9389bcfae9282df5c1d99b80fbd0c6de8b8f573641c1dc84ac222ac5bac2a780  release/kernels/srd.by_instr.json.gz
9959f8c908fba4f4e2d16f9b94539a1dff83fab07476fbe5d6472d03f03af437  release/kernels/srd.by_unit.json.gz
7378ebcc3bbb93cad375abad75442a1c514b1b2ccdad98e44b20ee46297f300f  release/kernels/srd.ccvtrace
dd7c1c9d2e66efaa4c1f115c3905080db4e2afe768afd39c4f58e9d2db56e773  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
29f08a54ed24b765ace5c8cf263a0e286a8b989cfb3b8f975e54d7dc105b3067  release/kernels/srd.sv-hosted.log
cb3c5024e10db39f30e9e446ca897d1a1bff31ce8e8fd97f67e1d963e4634866  release/kernels/stall.by_instr.json.gz
7633b4a2f0646910ae89ce24b8ab171bc464c3a44bb5ff9c765e6307771c4da6  release/kernels/stall.by_unit.json.gz
0cb6a79f61dc6ef38f431ca21d967ad86f3b618f1beda9f768049ef71bc89abb  release/kernels/stall.ccvtrace.gz
5ada061f1dc925682cbe28302e01b8101bb0ad6f56830d061957b30794ff86bf  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
1992d1f47eb62573f15deb500dd67de73e012cc308c90632dfb56d7e590be4da  release/kernels/stall.sv-hosted.log
74230ff50747da56261976bdcfd7194d8d0f369eb871f28f13ae2f891111d5ea  release/kernels/stream.by_instr.json.gz
67fb1847b3b096c57d1e97498d06693bbfe1b97ed38afebb19b5675469a0b607  release/kernels/stream.by_unit.json.gz
7ed8a7851f37f5f6063fb738dbdab1115c6a06270eafe0a8d05ab524c01961d0  release/kernels/stream.ccvtrace.gz
c96cbb262b541c85fa578fff42676aa9df709ae8bf72b0ba03cf51b869163ac9  release/kernels/stream.log
31af2c4e900cc0df12c369f823ae480de720af6db472cfb287b2a361813e73b0  release/kernels/stream.oracle.jsonl
60b7ca3a9ef202cec8feaa4be0ca563bd38b9246a880e11837597eb4b0e2ba53  release/kernels/stream.sv-hosted.log
32adfbb42eee9df387dbca9b5b193c86d54628627b984bc0819ee3a4b464eb37  release/kernels/swap.by_instr.json.gz
c8aa30b997a795e1f208528fac7211b0aad1d5206691a0e81ad42c7ff39a8253  release/kernels/swap.by_unit.json.gz
7c7cfc2cd14b55bc3f166784aa6f2d6ab0573de35c1425b6d3d302c638686c0a  release/kernels/swap.ccvtrace.gz
7153a1f2f8eef6f79351955b22dddbdb873fb7807887f2645f7be154e31fe5e1  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
18885b93b068dd9cf8715b0410c313f934874ef338da3548ce44c452485c29f0  release/kernels/swap.sv-hosted.log
934872ecbe37cd52dc5de4d035b1ced008185ccbda4ae966ed274d99d3bbe165  release/kernels/transp4.by_instr.json.gz
92bda8eb750deb80afc89f591d63aa9dd20f1cced9126d80f952900aa4dcff1e  release/kernels/transp4.by_unit.json.gz
49efa40743bf19bda2252c3fe3547027213ce44d5cef24d0d5cfcb8dd42541f6  release/kernels/transp4.ccvtrace.gz
7b11e623e5d5db0a9ff06e67cded58abde28f7b9b90709587971196287ac2034  release/kernels/transp4.log
58caf35f540e60980ffbaf3aff4d563a22d5ac1996bb9e1e1c3ed31b2182e4e2  release/kernels/transp4.oracle.jsonl
74f5bf7e8d024a213dc1bc3f8e74d6743efb9a491c9d6a7a9928ba1adb22df74  release/kernels/transp4.sv-hosted.log
c50752eb54dd2965b57d114e254f3c77e9a23fe32d84b387ab01983e842d9a23  release/kernels/unal.by_instr.json.gz
f182e0ad84f56f0f6c2479bddab9677c57ddd5e9bce2e9cfb718f05ad5786566  release/kernels/unal.by_unit.json.gz
5f8b689be9453d27c261fb01c2309fd6f6fc0daa6f16588ca2689714bb7b91ad  release/kernels/unal.ccvtrace
95a167596fe49180d9f795487f6c4416fd79fdc9b8a4c484b25620e4fc35ee82  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
78b4825932d82acca57398da1def9ec36539bc21428191d6a057a2549d8ab967  release/kernels/unal.sv-hosted.log
a01b2e8ad369e2d41ed595d9682cbd3a8bed1fbbf93366951fc678eef58d1381  release/kernels/vadd.by_instr.json.gz
bfb34ae4d19a524d8a00938d0ad40025fb9872e679bad5ebf98e8c08969cbeb6  release/kernels/vadd.by_unit.json.gz
01e2b2aa491a1488bda03efb4da2b261165b96e92e856e14341f8655f7368b1a  release/kernels/vadd.ccvtrace
f4af7a18fa9097bdd47ccc6a71e10aa63416f010a9dc0caa58f9cd22dfe4ec23  release/kernels/vadd.log
b67b9b431fe032c9ed092afec7d67e4d86efb96acde6774d34c417b6afbf5cb0  release/kernels/vadd.oracle.jsonl
1f433e77880db8eef92ac1510b891d1585999dfb8e16ec75c6f6a6e905f0e65b  release/kernels/vadd.sv-hosted.log
bbc03ca2dc9c0e585e0a3eb5d477217cd57be9742101b2ddc286be7c92a52848  release/kernels/vadd4.by_instr.json.gz
b0516f7dd8bd9b91e8b8e4496f6afcfb715304c3e6f0d9520286093ad561b6ef  release/kernels/vadd4.by_unit.json.gz
44e892949bab4047264658ff4f8c01372cc18a877146c134b407a8a9b2b20c39  release/kernels/vadd4.ccvtrace.gz
fec2cb9677055902790d08a978b9cebe233db51a2d0f52a8d341509d8171f031  release/kernels/vadd4.log
73cdf830d3be4018e9d8c7312116a23ceca29bc2927a45d2ce7a7a84f924c021  release/kernels/vadd4.oracle.jsonl
6c8faa01b701ac9cb621e6d8eee716ddd256585f9bebbf354bf221e7448fd9a9  release/kernels/vadd4.sv-hosted.log
8df731892e429d3f8498719d1f8e22f9c2d884b7d4e689a1b394c1a39479a43d  release/kernels/vadd6.by_instr.json.gz
1d0365cd388d36bddba9902c1ec438b33afc4d17f6433274fa6cc346ed608058  release/kernels/vadd6.by_unit.json.gz
6f7e179fa46c7531cf171f621693188b0c89b397bd61e1bbe14cfbf74b2e7db3  release/kernels/vadd6.ccvtrace.gz
af24dfb56ce9f90b8ec5ddb9f64ca9fba747f3af49d8f5e9ead59704e96ba5e5  release/kernels/vadd6.log
64e7c524d291900dc9d184ffbd28250dea9d7bea0b08879d2da5afd08d8a4a8c  release/kernels/vadd6.oracle.jsonl
87baba6d13f9a8c22d954eb8e84f2ca68f362b872ad61f72ee0efe48fc2a7b2b  release/kernels/vadd6.sv-hosted.log
e0b9dbe5139f073162142b297de2791657cc5078419070b56238583e4c431f24  release/kernels/vaddslow.by_instr.json.gz
6a03ea68686175bca71b7c3cca8413c350144c2f5d977020110f43da325dfb55  release/kernels/vaddslow.by_unit.json.gz
67e5033cc746bf42803edd84374e64c6c1cab7154545a03eda78860929a1d2ff  release/kernels/vaddslow.ccvtrace
3b3967b33043bf0457f7d78ec559063554f17389ea0022cc742a3bee13ddf93b  release/kernels/vaddslow.log
b2f1c0dd58ee467148527b435eeb60f7f4608395d76a594b56c0c4170fb39b47  release/kernels/vaddslow.oracle.jsonl
0b10abd6ab0ac085422a00fe522e9f2c1aa55468ae07669e9571dab0f753d75a  release/kernels/vaddslow.sv-hosted.log
fc320511901d3917fb74b45274bf99fbcb218f69a9ce5b179eaa75ba90ee633a  release/kernels/wait.by_instr.json.gz
ed8012c4a5948c25799ab6c42cc3f64fceab7a025d080d8d1e79c4c615a11428  release/kernels/wait.by_unit.json.gz
eb7991e653770a343b20c935210a93dd82de73e25d4f287ee2aa077f7c41f6d3  release/kernels/wait.ccvtrace
63622256eff7035af93eb64719dd8773b7b2cf7bd2eef109678fc37b487fbacb  release/kernels/wait.log
3fb4eb45b20459da49a7b61badd9736ad5c948a186faa6a4413e33b9b3c781d5  release/kernels/wait.oracle.jsonl
b9d2b8859a5da6d25bbad48b6e95ffa769dda41963e30f5e79470bd10c3837d0  release/kernels/wait.sv-hosted.log
0ee74f1d757ca300774f4cf361a84b73f166c73ae96f0aa953d09c8664c79bcb  release/kernels/waypred.by_instr.json.gz
d944cebe90299aaf76c5b56a98de914541a01747fd356fc238d053ca59cea203  release/kernels/waypred.by_unit.json.gz
2763ce4744ea61882ee4c4174d3636244b438b91f86a22eb6bff24bcc6a204d2  release/kernels/waypred.ccvtrace
dfb40224f43cb89d5e5b0ae25ebca06657aa5788f5675ec13868d5a52cccb62a  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
6b87c1e2b2f3c084d1a126adf2303e2a2f5869319bb86d4224aaff0d0b5ad412  release/kernels/waypred.sv-hosted.log
fff0e90e2793f2be6def07b95523938f99750f1f999d53df1e307a5fbb3dccba  release/kernels/winbank.by_instr.json.gz
44446d5152e77a3e902669c36e115284bc92aeba343d9dd8c2ecc1738d5f2fb8  release/kernels/winbank.by_unit.json.gz
1ad7cc091019241edce04f449480ba6baccc999d0d902e1bfc3c4b364e3c262c  release/kernels/winbank.ccvtrace
107ff1edec4bd0101a80edc1bde39868b418848ebfb9d80460821d1d7ab99f33  release/kernels/winbank.log
1600732a337fda0f06a256df8e47a32dfc9319899010c6ad185483fb09ee309e  release/kernels/winbank.oracle.jsonl
792a29d179115f0bafe6d339fdb3cddbee13c91df45afae99f762dd3d4c5ae70  release/kernels/winbank.sv-hosted.log
e72ee859a32cdac3e0649264247abed8e3111fd895a1a2b68bdf946d2478322e  release/verify.log
c051f5f99a9dd8679eb9badc09bcba9145267080590bc813d094636fa1c69adb  release/wiring.txt
```
