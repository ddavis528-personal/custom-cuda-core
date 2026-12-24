# Snapshot snapshot-2026-12-24-40eaa31

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-b38c7f66-le34d0` at `40eaa31b40fdd76959e6c317c9fed0d3c6160b37`, and this branch is rebuilt from source by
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
| Source | `ccr-b38c7f66-le34d0` @ `40eaa31b40fdd76959e6c317c9fed0d3c6160b37` |
| Built | 2026-12-24 (UTC) |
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
6c5232550d29e5322614147e55dcd8e60a8dcb5ce978b8eaabb9070df6caf91e  release/kernels/addrhigh.by_instr.json.gz
aa4b6740c9bc40b9478766b57cb960b2d915c74a72ccab3b27f67881a1a4897a  release/kernels/addrhigh.by_unit.json.gz
e4e44449747c0bca2ecaf6312c43a40d69e87071e727f680caf8005c4596540a  release/kernels/addrhigh.ccvtrace
9c24511c722dba78cc745b22f77583b3c1c87ea6adb50f2022034a6640caaebc  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
f3cfb045b26c8c7e867e81e20644bbe7036c92311fac9169c7d32b75634c65b3  release/kernels/addrhigh.sv-hosted.log
d00c789f04d0125f471d22f653725d057d3368653291c4eb5cee43b9465b3099  release/kernels/addrlimit.by_instr.json
cc874a5407a6d126674b173fded2184249e13f7216706c284e4cd44c6e6eb00e  release/kernels/addrlimit.by_unit.json
a55c5bb8864d10ecad85eaf4bd6e0bf960a4c7197df13a97f357d3cd841ea524  release/kernels/addrlimit.ccvtrace
bac9d8d138d2d4047621666e3acdedfabe069ef5e7b9912c81559e99dc147afa  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
e22ede227f81acb125f25d00bea1c85f28aa7c9d613382fde1a0346518aec3c4  release/kernels/addrlimit.sv-hosted.log
d1324a8a0f212292d6234d4a6b8951995d3242b98d5b920d7039b629d37bac0a  release/kernels/addrneg.by_instr.json
8fe05b2dd05cbd69d7440995f3712579855d01cbd7ec944c82feeea568841811  release/kernels/addrneg.by_unit.json
97eaf90b50462c445c2db086ff57d2f6e715b0d129a86b3d308b400f8fb924a9  release/kernels/addrneg.ccvtrace
21b11a824849b74fc89484bb5768a1a567fd96409fb5fe344c37be0d49d0eb2d  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
1b0d495b088bab3b3090193250bafe60fc7f84b306c08b44caa675f297cb8b0f  release/kernels/addrneg.sv-hosted.log
b4747ba6fb7c7e21e5044cf332770eb884f95bcac130af4d075b32f9bb77c340  release/kernels/atom.by_instr.json.gz
03177e191f7cc0ec1807f3ce2976eec17d2297b5c1ac010f5ae6f8fba69c5da7  release/kernels/atom.by_unit.json.gz
063cb4a5fb5aaeae0be73e953c2bf8a069c7dfa0939ba8a9e01c8404180ab06a  release/kernels/atom.ccvtrace.gz
e53bfc0ae9f22ebfdba936cd814a0be461ee347e5afe7f99f4bf2eb95bf2cb45  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
6c8ee747b0d6e6b9afdfc4fe422a96276dad84296fd7c33454950f5edeb71935  release/kernels/atom.sv-hosted.log
8742b191819af0faca840ef6cc5b6d8d447ddfd5244a6a25baa46e27c6c76728  release/kernels/atomf.by_instr.json.gz
9bcd9439b4317cce0e2ce30465465bfc4946dc419f8d00aa1ca45f614f1726ae  release/kernels/atomf.by_unit.json.gz
71143fcc84ce7fb4f9ba869f5e4b8155c688e65f31f30d1433a18768abb97962  release/kernels/atomf.ccvtrace.gz
3ad70f052912215ffb37d401d3d0364118167f98a84278dfb85afcc8441753ff  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
f24f441721eecde37309df0a38e924208621de1c34491f85f235bd4b76dee602  release/kernels/atomf.sv-hosted.log
8bc5c20e26f2d9984534129de9b8bb7d2aeb14621b0d5d93dc7778aa7d746d04  release/kernels/atomhold.by_instr.json.gz
0a39a57724e526f874f07fda1a1688ca61f800f396e36e2a0175278a4de8f01d  release/kernels/atomhold.by_unit.json.gz
5b8891a46139984a64e72777a6dedc72c5acf12d09aa985c32726099a0578674  release/kernels/atomhold.ccvtrace.gz
d3b3abb07ae31f5f1cc035d625cbaa3df0ef8db4ee6bf64be28e51abd05b3157  release/kernels/atomhold.log
e6e55bb546b3d5c962af209523efaef5bba08f2ec62d4796630670677de643f2  release/kernels/atomhold.oracle.jsonl
d5413ab3ff6150b06ad273aa4d908cad533b7cdaa34bec84327faff71627334b  release/kernels/atomhold.sv-hosted.log
e92bef6c9dc954a64ffebc8dc276cf657992e65c071ded0f4d8affa4d3d4d3c2  release/kernels/atomkill.by_instr.json.gz
4b9011d61657bfee101349b20fe8530a63c988fb3e13f812b59e36d618243088  release/kernels/atomkill.by_unit.json.gz
ead8d066aa33e25a91c81c782a895c5622da913310871a453511682e8b27a197  release/kernels/atomkill.ccvtrace.gz
baf6ee23b1e51bd92559828e1223df662dc3dcbb93c37c52133792765309ae69  release/kernels/atomkill.log
4e23d78a339c9cc325647c40cc6f76c349bab146e49a87a199de433129dcc2f5  release/kernels/atomkill.oracle.jsonl
3ff624c87e1d2154dba64a394281717e439f7d7874ee611bcd8b34c696198631  release/kernels/atomkill.sv-hosted.log
519822b52be3921cb94b7385fc465f14786a6b87ba53a977fbc2bf4575e73394  release/kernels/bankgrp.by_instr.json.gz
8e7033ba62616901036a75e86aad3ece0bdc195318caf229bce12c813950f2d0  release/kernels/bankgrp.by_unit.json.gz
f75d68984b49f6d11934c29392e0354e5163d171d5a345f46120f20899a1ddcf  release/kernels/bankgrp.ccvtrace
06ac235b8a66825c70e96004bfff395f0118437b8ec8a5d31d40c594a5ddcf91  release/kernels/bankgrp.log
8fb64f3fe0cc9d90baecbddc190be1e5b12cca6b3468157e98f2939eae74bb2b  release/kernels/bankgrp.oracle.jsonl
8b1e655b1b0e229758a0d6e77949188d116cf3710a49b370cb076da7024308a8  release/kernels/bankgrp.sv-hosted.log
120f11e44d02e5f84003922f3d0854d7a5466b395bbd9f0fa35526cc4923f788  release/kernels/banklose8.by_instr.json.gz
725083bb952d1db94551e7b2fbd3f20aebe36a03e05bf9cc57a9792b2064a6f7  release/kernels/banklose8.by_unit.json.gz
111d86a9c3cdcd5a042b953814b7e58d9b6df05e2951cfa1e5a5d8a734e6364b  release/kernels/banklose8.ccvtrace
5665ba8d469de48da04c361a095029d23884257f3c7d410d815463bdf6603d02  release/kernels/banklose8.log
48097abc80fc9b5d8559ef3c4465c0bc58a7a5382e23734704942b2f10fa50c2  release/kernels/banklose8.oracle.jsonl
009a3b1778719b57f6fe16a44ecc3791e5dbe5e4aa5b1f065ef6e2907988169a  release/kernels/banklose8.sv-hosted.log
3955a30fc3db601971f43eb8e556fb2cba31132ca4ab3ab17a0b7f239937fa26  release/kernels/barinitf.by_instr.json.gz
efae74f4a915181519be833e74dc4d6a166e6ce6ffd5ef5b1992c671cf4df78a  release/kernels/barinitf.by_unit.json.gz
79cd53529b5b661f56c08e0073a8882703378e1fe0f32b843772df8c8cde75d1  release/kernels/barinitf.ccvtrace
611195f8e38591c3d6ae9b93293925b187a5d4c3080c6f4e761fdc0821dec99d  release/kernels/barinitf.log
5f5cdba696e0fe945ec31f47822000caa5506effcc2f1ed51730590feff67443  release/kernels/barinitf.oracle.jsonl
16111bce9e07d84a0f3dc418ac45abe81a68d94907e5186d2bce914008f4ca33  release/kernels/barinitf.sv-hosted.log
e96f36cf70e3c4f96d3b179c2b65fdb6d8d7ce629cc419318992b9905ea6841a  release/kernels/borrow.by_instr.json.gz
d566f6efc051fc3fa81f01d3121023cb1f2435c5f8d40df4dcd3a6d4503d4ac3  release/kernels/borrow.by_unit.json.gz
2d0551815c566acd86be21f8bae5393ead38f86f1e52bb96091346381d693271  release/kernels/borrow.ccvtrace
acdf7a2d8b13a647aded264cf9e265e6df6da67d8b2553a47bb509d080d80071  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
6e2556fb2a99ba688f9699f72af6d8592d9dbeed84cf220d411125fa297b93f0  release/kernels/borrow.sv-hosted.log
9e3d7bbaa676528fb0f5cf1bb5affb270706a07e9725b54a0d1257475e2dcc7b  release/kernels/brs.by_instr.json.gz
92a9d1a2e123220a6bf0d34a6524e45755e922df8addb2f02c76434f0343b8e1  release/kernels/brs.by_unit.json.gz
4e415852b988890ebd02f08f1917e6f5b5f5d3d1493c2f18831a4763f5c2afc1  release/kernels/brs.ccvtrace
7c7351c3e2f650ed5931ca4e575e8e8e3d9c1c2b93344f5f831977bafca27b47  release/kernels/brs.log
9d425d5a76ecfeb8b172df677e2611e8a1a02c02a8e658488f7c5ea0d29a7ada  release/kernels/brs.oracle.jsonl
21fc2a4edda5ba2105d429748d49239948e2c917ca7ba434a86a17059a4da8f0  release/kernels/brs.sv-hosted.log
606bc3d94987e28fa7175a964fe97fb0bc07fae5300818d718fd03ff56411692  release/kernels/byp.by_instr.json.gz
0dde0791afd2bb3360a8b1afabcb0006698c4b64a8d2594c4d30b995e0af3d60  release/kernels/byp.by_unit.json.gz
ba9844736bbd281e33ba6a55f05e99322afecb08b2eb2ca213660a285d8f4f45  release/kernels/byp.ccvtrace
5d37174f9de9e7a1c1bf4b9beeac926014dfcc8f8f8adad530fc221a6a2ae7f8  release/kernels/byp.log
ab6cba767a11b6651c6e47041d142da3a4ad85d20f3e9377fc4cf03684cb4ddc  release/kernels/byp.oracle.jsonl
a6fc3fe9835c589946c4336219fea9293828dbed98f30892c058917bfeb552ef  release/kernels/byp.sv-hosted.log
7980fa248bad68f9632439ad89aec42b505e260bec2ddc370622cb6d1307fbfa  release/kernels/callret.by_instr.json.gz
a42cda25dd26f5e64510e0104c4fa1d21cc64654c58faf31851b294e7ac851c5  release/kernels/callret.by_unit.json.gz
a66c4077588009b967ccd4b4206166aeece37a49c8022319c3273840a5b1f1af  release/kernels/callret.ccvtrace
3484167aba13b19b67a4892147740b707f08bb658ae7d5b9c92c20e1ec377466  release/kernels/callret.log
4b46bcf44a1a0817c2f8c719f8655950fbdc2230ac468f9e4798d213e0d12324  release/kernels/callret.oracle.jsonl
1801f61d2a874673a6a4c9856dee79c7c72d24b328565320e9795c483e167198  release/kernels/callret.sv-hosted.log
6dbdb3c8034e0b63353444223bc167a1726305fcd680d3b085e386d8228c28a5  release/kernels/cas.by_instr.json.gz
1baaf9b33282f5495a56b190ee08e75d2343f74293e6cfa2f2c4dba9aff9c468  release/kernels/cas.by_unit.json.gz
d97127f49673084ef0b6f15863dcc20fdbbe5601f63ae4334d603ad739830ac0  release/kernels/cas.ccvtrace.gz
a8212591323ca8cdad9376be22bf066f9958fb159d9d01c1752139dcaf842154  release/kernels/cas.log
4ef826ab82fdbcb257af58875b44cb922407d28220104c5c1dc60f3e0d6014a0  release/kernels/cas.oracle.jsonl
ec2c37d14c32edf4da31e81820a04f6d89e98c1f0eb4b23db4903079ca174162  release/kernels/cas.sv-hosted.log
26e870661e6759edeb9cc7bc7c60d2f0dc021851618bb2cbffb3b6f37b210fa5  release/kernels/chains.by_instr.json.gz
bbba632584af7d677f06378ba3c3eb9acf36a05d2280dff05e7ea888ed05b390  release/kernels/chains.by_unit.json.gz
fe8dfd00e35e26cd70989d83e6a0ec4b8851b8c48c9589e8c9665e129ef4a8ac  release/kernels/chains.ccvtrace
1dd83198faed7a03ec6e3aae8255e16602068d0f9a30882eeea57740fe02d28d  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
3436368b9f488638c8b71046bd25564c97653485914f3ce7cc656aafe5a88e62  release/kernels/chains.sv-hosted.log
7be73dacc756f6dc4539e8049479001da1e82c414f3a08284ca4079cf470acc9  release/kernels/coll.by_instr.json.gz
77ca46d9aedfdf7344c9812b9223582b36efdbb77b2437af01f78e82c1061a9c  release/kernels/coll.by_unit.json.gz
62717d77d124a062352f3e2b0dd56fb763592c3851401937c63ac587a937fede  release/kernels/coll.ccvtrace
0108c04ee5fe85e3264efebc29cf49f4b1c57444a499e1d3a1c24d18396166af  release/kernels/coll.log
23e344f0dc1b5b2b9e85c1f1e3b34c626a621b1c9d5218ce7ab8f60b61b3dbca  release/kernels/coll.oracle.jsonl
c3c0c24f0c04534b5713ff846de800e7ef4f42924233177541a77002248184e9  release/kernels/coll.sv-hosted.log
006defc856248b8470888eacf8a7581525979181e7450f5671de55ba9bdb8662  release/kernels/contend.by_instr.json.gz
9ffdcab2504ca2e63be2b5e002376892c57103892f4d352b3bcbb006726c47e3  release/kernels/contend.by_unit.json.gz
d35c012fac8326d66de31d32532e1b2e24e3a5888b6b3758a5b131f0ed5fbb18  release/kernels/contend.ccvtrace.gz
2604778d19da83faf6682f48ef3951661a4e74cde2c7934c1b69a6b8abcd57a5  release/kernels/contend.log
1c408e87e2385d070dea3f70482b6864ac1208d89b1d402556e8d2a6c1ca6319  release/kernels/contend.oracle.jsonl
2c7d46ad71aacfcb973ec8abb7f140b7f268cf8e3541bbc90a964da60a5f52d0  release/kernels/contend.sv-hosted.log
1c16ccbe5f6175332c5562eedb45125db31be0234cd00190d3ae26731a72ab99  release/kernels/div.by_instr.json.gz
577b45bc470af0bf17187d720c53332a8f5d9a006c4b4257ac48e3e435d5ed3e  release/kernels/div.by_unit.json.gz
60ff2cbee864e09d19bf8e0db308caa47d1c7b99d7723d947977f93b5ccde953  release/kernels/div.ccvtrace.gz
f96ae53c509fa15927e57c0161b69dfbf1a1c8b42f37901580ec11c85252f0db  release/kernels/div.log
cccf56cf4d6ce370ecdd4c3bde78b452e84061c767c64d45b7a63f495bc9be7b  release/kernels/div.oracle.jsonl
a83ebb9383f260d35080a9571759be8846102b5813aee76c2d8b3d70b0ea5dbf  release/kernels/div.sv-hosted.log
4da28fc70e06381d981ee2d53e9a1d655b2c7c8c5f60033495c34ba77e21d7a6  release/kernels/divchw.by_instr.json.gz
ba8e3c5d997836833d253865c3b3ce433de44dc2b94f9b123b288ae2711f27c0  release/kernels/divchw.by_unit.json.gz
5c540d72bcca71db705e5dced5084dc7c211de0c98be4cb67f30c7ad021bfa97  release/kernels/divchw.ccvtrace
048e16ce1361e1b16654d8810683594ee0e9da8631a8022e67c3077dd45254f1  release/kernels/divchw.log
d83c050064d38536342d08ba639aa7126ca6c006ad04671a8a2f124f353f5fd2  release/kernels/divchw.oracle.jsonl
f07412429a15cfb945cd67a67a7f66dae284082d1bc0bd9de97c661da3f709be  release/kernels/divchw.sv-hosted.log
8ef12c9984b84adedbf551c62b5241fe15ae5b2aa3c56e85aefeb129ace8a41e  release/kernels/divtail.by_instr.json.gz
0390058fd2ed31a98114bc03717d1b433dc7706fb9fb2d8068520002e8b8b978  release/kernels/divtail.by_unit.json.gz
8a7af4c7499a4facdb598f4a71e6bcee9cd2a2ab5e1b7bd41e5441f055660026  release/kernels/divtail.ccvtrace.gz
6c6e345f2e34d115e6d66ba9d35d02318d9be8036024587730648dcd9510015b  release/kernels/divtail.log
961bef320919bf98bf91a758691479124d7fd4e31c39a0a210356dccc4d3f2df  release/kernels/divtail.oracle.jsonl
6d83410caec65ec4d5fa415fd82744b2f19114d0d811d4203ad9db15f2bec114  release/kernels/divtail.sv-hosted.log
9b60382598f2324dbad580daf9b797532061460deff8e952cedef8455c65c7e0  release/kernels/divtail2.by_instr.json.gz
5a32127d5adc731cc0786908b7b7c770dfd502dd72c498c6db185cabf50b5922  release/kernels/divtail2.by_unit.json.gz
89448066db1fde64e51043d3005bbf5964f3801611253b2ae2f6679ac1f5ce34  release/kernels/divtail2.ccvtrace.gz
543cadb20f2fa49e09f7d60f83a6cd9d834a4e9c909a80b8ea07ecdc0e290f31  release/kernels/divtail2.log
fb5d732fcb6cae18ac0d6db597a8a2ce050fb1278bf27e63c194d3dac957af28  release/kernels/divtail2.oracle.jsonl
82aa7d72b6ca261eea48db6b3a5764aa030e160ae87f22dfb422c3396f7d3950  release/kernels/divtail2.sv-hosted.log
809be192a1505ec9385f40c653b875d4148e3cb152233510348f21b258efca5a  release/kernels/fence.by_instr.json
34ba87bfa61ceb23775e5f62c38b29a5f0fcf192ece5cfb9c24f674a7dc5812d  release/kernels/fence.by_unit.json.gz
2f155c60903e8abb498387dbd6a67c8396e93a85ee15d241c2f34beb991e04f0  release/kernels/fence.ccvtrace
512d1542741f7cedd43e69283eca25655c62f16117a9c4a0e0c13a045768262b  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
0ebcb351b553e967c251bc18ff06f9694ee87743eaf87629c16848b7957b1b35  release/kernels/fence.sv-hosted.log
460f97c869349f558aade2aa5c706d3629face6ac02c9f67bb36a49e2c026bbc  release/kernels/gather.by_instr.json.gz
3a4a0c57f817759230feba22c1957fbc99753980b78bce036fa917506370fd33  release/kernels/gather.by_unit.json.gz
412deda9ff2b817f06f56a27134a3e19527482ef656434ca5e7fb08bf41f3245  release/kernels/gather.ccvtrace
7092742b84cc87f4e1185a937c9532c2b4bb31319eb523a75eda70081d731554  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
88e32304067ac493353b1adec7c91a51aee7e35b245d96fde2fad8b015a5bd1c  release/kernels/gather.sv-hosted.log
0f628366f38023dd5a75273d89e9567682a9db755eb692145741a35b176e1523  release/kernels/hit.by_instr.json.gz
d29f2121e78e710c4dca59e50a6e90fe2849d6af7cbf5bdeb8f161d401d0496e  release/kernels/hit.by_unit.json.gz
eb941663486b2acd84edc9461bca872a9b978dec31eaa058cfb97abcae96c249  release/kernels/hit.ccvtrace
8d1a31cb65109f8794fa0605d3bcfe77ff855409a0f45fe9045cdd1b101cd47f  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
abdff55c9b1fab32b08733b3ce6dbe815c08254366102ce4ea3cfc11b069e596  release/kernels/hit.sv-hosted.log
661f2a6174793b3c628998b9485e244faaf2ccdcb30bbbe0979a468da5d5937b  release/kernels/lanectx.by_instr.json.gz
a43d28b7a09278ec1fc46cd56a47ce8d83fce788698c97ec17a8df7d363f3a74  release/kernels/lanectx.by_unit.json.gz
53274f5287f621cd634dd89260646bc40ccceacdb532753d15dd9401d4802c9b  release/kernels/lanectx.ccvtrace
6895b4ce2ab466aeb746f85409f2c8c34e1b7a90c8d02ad745f50e867e512251  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
57ae22d07982782770830cf85c21ef78a08efb87a7ffc7f7182a29d40621ff67  release/kernels/lanectx.sv-hosted.log
b75a3219404823d61a7f0cf401ff8ffa9b1f27c0be6f210a983e67072769d8be  release/kernels/lanectx2.by_instr.json.gz
f58d85ff5de06cdc3331acbec2d0aa4bcb1715171acd3548867fedf1ee21fc26  release/kernels/lanectx2.by_unit.json.gz
dd7eca616e48536d89c302b4800169f1d2d07fa16a01b29c0ab8c1a1109bcd9b  release/kernels/lanectx2.ccvtrace
4cee0e7c7ae1fb995ba0f5a5bdc423270a601e77f21bbf281ab111cce566c133  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
6d3cb24a1e18c79dbcc53cffe5b6ef128fdeb59499961dacb025c49d79ba8b98  release/kernels/lanectx2.sv-hosted.log
8dc0f97d7f3401c7ee043ffacb9171c47c55c73d300c8414deb58cd887f2e50d  release/kernels/late.by_instr.json.gz
757be8b323c1439de4158fd95b8eeb084a9c915d21235836db467d8ae5254ead  release/kernels/late.by_unit.json.gz
56cb9364c5b28a76b09d58af3444b84cc8e90046cf1add2664f168821d4cdfef  release/kernels/late.ccvtrace
8852a1911fd63cdae6e8c170931c7190011e4d3085c8366046b22901fe4393d1  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
25d915499c43661dff407fb748068e99ac01a1dba925fbf2d81428272bb52326  release/kernels/late.sv-hosted.log
2060a3a46b4c4849b212fdb492341304e1fabeaec32e373aea77a374b0c15f47  release/kernels/ldpar.by_instr.json.gz
cf55626227eb91f6a44b8cce764c283142fc21d02509149244dc5769d4bf5d9f  release/kernels/ldpar.by_unit.json.gz
f6e17dc87e0260ed23804930b68f126cd11ed63d2176e92c89e41055505c79e0  release/kernels/ldpar.ccvtrace
29c01d93984ef431b3a575aa5d26ba43405d2ac66daf1d4bc60746df2b15ced9  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
e7b59bf58efe36d2d387367f670cfeb2ea0918979d273239ac78da6b1a654317  release/kernels/ldpar.sv-hosted.log
073237b1a68f8f6ec05f0179aab7202efad95e699173f7d916f172185d5f166a  release/kernels/lnorm1.by_instr.json.gz
ee7caaa2f22df5d78edff917d81ff21e754ce2745fc3b9655d4b8c3c602a75cf  release/kernels/lnorm1.by_unit.json.gz
c24ebb56795f5762a576d6cd27bed664503d296bc8535e63ad9558fd97fdbccb  release/kernels/lnorm1.ccvtrace.gz
b7cd1082a9722d6bb81b01973b3e7f6dc0aa435e82aea4856c93347a74868317  release/kernels/lnorm1.log
0560d358567beba7a91dc402d63be993d8e47b1fa6edda42bf6f0000f784c568  release/kernels/lnorm1.oracle.jsonl
778f3cb591adc781bc80cf6cd3bbfbf9bc274628381d587f78bdccee17c4f5bc  release/kernels/lnorm1.sv-hosted.log
c8de37707d294a05692c78909af8f6fbb736da8d5679a2c6a6a7e1a69397d5b8  release/kernels/localsp.by_instr.json.gz
677c86d1394e6ef1a0453c47a0dfe66ff798038100cb0f9ec0b6fb415d5eed70  release/kernels/localsp.by_unit.json.gz
6ab2e37f6bdb65efb0a43dcaafb9a9837435cc180ef0da619edaf83593a05d27  release/kernels/localsp.ccvtrace
e7149f17faf2859e8654314eb4f9575b195044173487ae591d08efc41d484d0d  release/kernels/localsp.log
838201be0a5ffc6f0c09659108ae76cfa47abacb8808dd0e79d194089eb7fcae  release/kernels/localsp.oracle.jsonl
19a2fd39dde457ef8a4b65fc98dee30f76a52ca2423cbf5a027c054159987f14  release/kernels/localsp.sv-hosted.log
cefc8eec0ebf199ac6e74c4371405a32b54b0ca716661e51d7f8c7fcf7cb554e  release/kernels/loop.by_instr.json.gz
4f63c8780afd89b2e339dfd2196c2fe3eddc1a6ed35e6547ac020c7f1c2c5ff5  release/kernels/loop.by_unit.json.gz
5133642558a99e70bf9e1913916f0921242ffd2baf381b6248819aee55a43aa3  release/kernels/loop.ccvtrace.gz
9ecb923b7a7b26a552fd88a56aaf79b01928b346a3300ec24201586ff63b75a5  release/kernels/loop.log
f86c35c22ffc21c65b04e75943852ba71c33d450d97356282eb0ef950f91eafc  release/kernels/loop.oracle.jsonl
28c381e7dbfc6ab41513742891256d0984e798102a4d0c09d9bdee63e166b6ce  release/kernels/loop.sv-hosted.log
847f05f1ead49857a218a0015a10d4580df25d12c5cd7461e4f9c0178c0a898e  release/kernels/merge.by_instr.json.gz
3773d30050fd037a8ef418f0a48d3a80fcaf77de276f6deafdd5e9333d161d94  release/kernels/merge.by_unit.json.gz
1fd3525e2faa4b02bd8a4880c18ff10425f41db22d11cf8a7664ea3c6d4f7943  release/kernels/merge.ccvtrace
b00a169422a8354f71a0c5b2d28c6aa77c7cae16084aa321f821a53dc00fa831  release/kernels/merge.log
66f129f485a925ea5e6a6623b04e6af664baaa3f1a55f1eaacd083f7f97fafda  release/kernels/merge.oracle.jsonl
9178234df05e719db5dede27b38da82ff621680f4a42840692394129496be947  release/kernels/merge.sv-hosted.log
1b4688febc20711bbebaaee3fc03622f1fa316b60f4e9585f5f06127b38a9dc1  release/kernels/missrun.by_instr.json.gz
0d7985f0b4d778f34db5f0d1f3786fc4105374240785317ad3394b6eff4a70b3  release/kernels/missrun.by_unit.json.gz
c233558f3ad0d51a4c183bca192819a1bc9cb2ddb00e39f6c649fd639d3665b0  release/kernels/missrun.ccvtrace
0cb98d58a9dd5146b1f5a651e2356731b54af592302b27a5fa555d378b2a9e30  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
f100c32d1eb9d18caac9a51c519d0feb37d0b31695b355fddde4a5ccd25ee0ce  release/kernels/missrun.sv-hosted.log
9fac268f9ef5cc70f7f511fbd8a21b5e92c24ceecccf80fa620ac685d3502c3e  release/kernels/mload.by_instr.json.gz
ced72ac4448723f51f75624f6461d4853ae00901beb098b31b870eaafedd4d20  release/kernels/mload.by_unit.json.gz
05a7b3f71743034cfecf0e40725c62f79e5e4487408e1820a40de5f76b0ae7f7  release/kernels/mload.ccvtrace
037bd904deca2339c02916224ed12ec6073ea20c1f16b04a8956b285553236ca  release/kernels/mload.log
753c81546125a3b84a418ce1ada245041566726ee3b41d35de4a0917df802071  release/kernels/mload.oracle.jsonl
34de74cbf9a25f880ba2cb9c8564d4c0019426a0c4ae32c45233e93ea5ee7dea  release/kernels/mload.sv-hosted.log
a6102245efc17cd0115b741321b9d2aaa30a4f32fdf84cd32b06271dcfcb0e68  release/kernels/mlp.by_instr.json.gz
d9420eeb513bc6fc3749c39d751eb68d602d31eb692c12ce51f82ec4f90ab838  release/kernels/mlp.by_unit.json.gz
0733ea657edf21ec5bfe5da39ebbbf749c12a66c358ba16d3f00578a35dda674  release/kernels/mlp.ccvtrace
baa1d645254ba63dce07714d55f38a8fe619ab8544fbec214912cb799147581b  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
e9dd977b9ce3a58390074f0f1e24833e84492f536d6db975b7749a7a35847b7e  release/kernels/mlp.sv-hosted.log
861b55c54d12b70974687c35008612ab9c5ddcb414f6be06179c69e074c3d7b0  release/kernels/mwmiss.by_instr.json.gz
3ed7d4318ef955026fcfb71495e2783d3a9a486443b056885538c696594c043e  release/kernels/mwmiss.by_unit.json.gz
eea480dc8475e6dcf568bccc670877a61a934d05de7d48133e440551f32a7e5b  release/kernels/mwmiss.ccvtrace.gz
14f22eb69b480797c9667432f9db0d3f8320a2913a9e6d74b11ec6fd1c1a1aef  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
749e5a287aea387482e0b7aa6ed991fe4c86da7512e5f6edd99e8c6070f522a2  release/kernels/mwmiss.sv-hosted.log
318300203f48797e34512acf1adcd6fb996322ac3d11a9d188964e9dc9b9c2c8  release/kernels/narrowadd.by_instr.json.gz
4805469ba16cf9ecb4e505336304589424cbdc1190a20d94cdd7d5c2ad5ae250  release/kernels/narrowadd.by_unit.json.gz
7648e06a2facdf0b358a26c70bfbba8bbf3461e9a43899ef1dfb647caacbd1e9  release/kernels/narrowadd.ccvtrace
1fee8f39c0af6cc12dad3809a669b67c63e747c9084ee0d1cff88e7f0f7a0db8  release/kernels/narrowadd.log
eab45f36b76a7cbfe2fa325023665b9e56d93b74cb1d04ac1bb1fc2b6a651ccd  release/kernels/narrowadd.oracle.jsonl
7c2786b42bf2428fc71260e24d386bbd73a652c643327baee670debf75362fe8  release/kernels/narrowadd.sv-hosted.log
b3944d2c77ae028db2bfd8ca178426fd12c4b06a9151cf56f5ce9d1795d2a373  release/kernels/pgcross.by_instr.json.gz
7bc07ee73cacbbbfd4a9f49ede58ca045f47ae714c55a3c09e3efe01378c603e  release/kernels/pgcross.by_unit.json.gz
6938cbb637eacde9239cdc8d6dce83f5384a715ee82d0d79565120127bb7a8c6  release/kernels/pgcross.ccvtrace
d0b9d1b8780e000f870a6ffadcd14539fc8d8e68e706489031f8c3d5c62dd28d  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
7c2e65d8c47f075779dcb52477064b53f0ba969a2fedf6c9718380b73f90c6e3  release/kernels/pgcross.sv-hosted.log
4ed7b16f74dcb6bbca1498a11c2215e5dc8a25e4e3375d85336ceafdc5eced54  release/kernels/pguard.by_instr.json.gz
85c7d5e5c93ed063e23f66357142dbe3790a981803acce1537be4fa291de11be  release/kernels/pguard.by_unit.json.gz
26c7688b0ef5892b12c0aa2a0e480b4ea6d715141db030440d14a431c12e334c  release/kernels/pguard.ccvtrace
6bcd8db837fc19d6b76f62de4994ce671edba30864098830ce94cc1bfad9d080  release/kernels/pguard.log
c65e71f082defade3ed0083a69280af1d14d0311a68bf55d8258dd31cad05810  release/kernels/pguard.oracle.jsonl
d3f5cff27bd5d109eced234afcacdd5e34a4d72c95fd240b984dfdb2571a92e8  release/kernels/pguard.sv-hosted.log
f003e0250a3d9cc9ff52593ff649da8f3beeda71167a3abd49c06e654483f4d6  release/kernels/plog.by_instr.json.gz
460d6722aea853a2a91cd527ccb0ed1a29d6f39c20d689ecb8a7be7b4ee9e3da  release/kernels/plog.by_unit.json.gz
5fb2be3458ed5330c43f25967b508e94236ff55aa95c0ad0e13e7ba75400050e  release/kernels/plog.ccvtrace
6229932fdaa8404c0edc1e3e3f55b420d79787340d27035496cff151bcb42180  release/kernels/plog.log
16b55e1a7ecb24de50dfc324efc9bab38e2a10c4455436cd12558180cb100207  release/kernels/plog.oracle.jsonl
66f71b2414f3621ee9049d5bf02e7776b2cd46cea9c963e741f50d0f8d01f661  release/kernels/plog.sv-hosted.log
f02fc2f0c52bf2a93de96d0b6c01379f29acfccea24376403abf2aa7be04178a  release/kernels/pmovdiv.by_instr.json.gz
922f690442f609c534e72dc2fe4ffda3bd55622018007734bdf77818dd26c193  release/kernels/pmovdiv.by_unit.json.gz
a42b4202496a33a68c0588c967032ef9a02f6dd70f8b807b280a0af811b17189  release/kernels/pmovdiv.ccvtrace
be78ea233c9a6624ed696e895059f711852b3e600128566e337deed6c5fb1d7a  release/kernels/pmovdiv.log
ce496b9822eb17e0e0df743ba3185a7793f177e9a6f82f69e9704d50baba450b  release/kernels/pmovdiv.oracle.jsonl
4c4af1ff5833deca51488bc4c403a73d33df4509c8582ad33f3acc976727afdf  release/kernels/pmovdiv.sv-hosted.log
b39f5fac67b224267aa8ee429b7cd41fac5589745b1b0cbc606f3869079e4992  release/kernels/predkill.by_instr.json.gz
5ba367c345030bde91e81318c576a4b3fe9535e57fd0e9c31ed397f3723c5f9f  release/kernels/predkill.by_unit.json.gz
722e77c670b4b5de7d0d2167da1983a6ce8e17a96a2091b14e60abe683b9b7b6  release/kernels/predkill.ccvtrace
63162e2aa42a2625d3d7b94905927e5af86c71eb92f4869b65c549d0bc157c2e  release/kernels/predkill.log
7ae2a885ffdb4067c67e535cb29586e3ab01b6695107775c12a76494e703751e  release/kernels/predkill.oracle.jsonl
e45a870cf2e281dcab884f9f084f17ca072c998146c960f9fb73c9386c598d45  release/kernels/predkill.sv-hosted.log
cf32adaf548fd5c6420213ab22a11eb218c34384365a029dce0f4bc8f440a3f5  release/kernels/predlane.by_instr.json.gz
9196ce45c16ab248278b26ef28ea5f785cd0247b80dac4838b5584c355bdf93e  release/kernels/predlane.by_unit.json.gz
249b8301692470b75d52c635b2f8a0a7bc4d3bb9bffeb18b2b6c6ceec99ed794  release/kernels/predlane.ccvtrace
fd41f19d22670599b5b25ae7ef2c1763e7fefac421face93391631488a2577b3  release/kernels/predlane.log
8b1aa202a6adeb206ac8a8de238ebd8af029e720ebacd0daf08ac16eb1e52e82  release/kernels/predlane.oracle.jsonl
566e1d2492c14633078c5f3b251eed4d0de6a53aff9dda9a717a89e341e84014  release/kernels/predlane.sv-hosted.log
85dc4d5a8b0d65248ef5ebd5ff4039ddc8fe0513b64697cb63fe7d11806e0d78  release/kernels/predmerge.by_instr.json.gz
2a3373acf2ae1358404ad544a2e6f345913e5bead693651f520ec5c0f9e4bd01  release/kernels/predmerge.by_unit.json.gz
cc4b635690ea50c70d9844c8655e2b4a2eec1d2689431b0938eca778ee7862db  release/kernels/predmerge.ccvtrace
b0fe563375dd0bd3a2306ce99714085ed41f9fcf38b4779b4005060a19f35bf4  release/kernels/predmerge.log
a550c77ac6a5e2548a4651924c69dd02621f30e90258501780c6e9e5a506b6c2  release/kernels/predmerge.oracle.jsonl
594041b81ea074e28f31c0d45407ee34c39a341e73392fea7076be3b7e7faf72  release/kernels/predmerge.sv-hosted.log
5181203fee26ee3cc5d541283d5c66cc84a449d61ca88a8d067edd926ccc6bed  release/kernels/predspill.by_instr.json.gz
f5ec01c839a530d2004ce79e2ddf0b7c86420d8e43243bdc3375be343257e413  release/kernels/predspill.by_unit.json.gz
ca32bc1db9cbaa53031c5f247903728aec2937a18952a3ba533c9f9d7adb1f1e  release/kernels/predspill.ccvtrace
2f8f73ecbf17260a66925826eb82d2b7c210c03c1abf4af3f548fb9db4883b1f  release/kernels/predspill.log
282ab9de66865a1b513e4e53f6c48f838b25191a8107ea454bc202c574e35bcc  release/kernels/predspill.oracle.jsonl
c2b262d3020e3ab499d931610287998f6c437853408a54015a615322c8d4d30d  release/kernels/predspill.sv-hosted.log
5a2260369c95f0b4f83e7e074798732f132b1415834fdc149398891d4adc7950  release/kernels/predswap.by_instr.json.gz
1b1ae42898e3dbfd40745fedb8b548e32e2d37fa08ad7f283960fbdec0d7cca3  release/kernels/predswap.by_unit.json.gz
22dabddea1eca448c1966174ed029f0d97aae72de785ed2935c53722ad38f085  release/kernels/predswap.ccvtrace.gz
5abc18001f35258c54342c7986dabcaadac340821341bcd5d5ab6cd67c5a51a7  release/kernels/predswap.log
268973fbcf8c00c3a13c271d5d08306d16899b2d4152a1cbce50f53fbb669e42  release/kernels/predswap.oracle.jsonl
5443c682d081d3532b254e529ccf0904579fc9a2e0ff4fb3767276e95505e9c1  release/kernels/predswap.sv-hosted.log
47bc757cdc70b6d0aaee5bf6bca8eaf8a42b0e247504d11ce30b8a854acbfadd  release/kernels/privwin.by_instr.json.gz
bdcbd304fb0471aa387e123ed65613443e5fbac9dcbdb086d6e806025d97be65  release/kernels/privwin.by_unit.json.gz
385aedc075a555965fc54a9ab730a9c706272555f7da559ebfc28f1db501f113  release/kernels/privwin.ccvtrace.gz
ce153ad97179bb6603d368439a2d29a757ed33b98bdadf02d6913d784780304a  release/kernels/privwin.log
59cf1cd0f426d6d51359fe30956f329d533d217b412bb4c51ea024b7411c85a5  release/kernels/privwin.oracle.jsonl
81e7c2e7203025a719a06906cf2394ec7463c9641c486e6dd9d4b51fdac49c71  release/kernels/privwin.sv-hosted.log
cf2ca335193c9e0bdd93c9e0b16e970d2e1eee77a832a858c1ef80af556d57e4  release/kernels/provswap.by_instr.json.gz
61c4b00c151537120bb83134c94e0d6da2a534d36a2c4a9688d5ba907f0c4155  release/kernels/provswap.by_unit.json.gz
88c6502215b708f6bbd4002c4e590d0950fe6a06055162f601058a6699dfe500  release/kernels/provswap.ccvtrace.gz
0284b4ed14a38aa90282072fc3950022359d1b94e730f74622a201e2259c167d  release/kernels/provswap.log
2af252524de533d7e9cbdc2dc97d3dcd36007de62448703ce3e55fbbe9323da8  release/kernels/provswap.oracle.jsonl
6164905c4e88e6681d63016c104f12cd2afe6f7b7c827b240c2042d3b2140e0a  release/kernels/provswap.sv-hosted.log
0fcd311885d1e9c3ecb3cf814fb6e385b176d1d3dcaa541483d4db7148d2714e  release/kernels/retmiss.by_instr.json.gz
4a0120390d72f56bd4ed0c73e39201e1270a633149a645cd3624813a85bb9476  release/kernels/retmiss.by_unit.json.gz
17ee7e0ae8d6588259b394e963a480d67444a9357c0bbadd3686ee2cbec9428e  release/kernels/retmiss.ccvtrace
442d3a6f91c9ff9efb70e731d638a16a5adeffa8505760248e8567869b2087c2  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
58def7e4ef2b5b21734c878bc49d6c32e0cc8b289138e6968af1a8902c007b20  release/kernels/retmiss.sv-hosted.log
d58149ccea6d6261659bce72c6285af14e13037fecffa4c856dc982f625eab9b  release/kernels/roconst.by_instr.json
59cb58f793809e8f9d697d319d0c00380b7d1c8362822b701a6c529639e726d9  release/kernels/roconst.by_unit.json
6cb725b09b05317a6fcc761ca5fa9ce195b8ca18ffb23872573525316e0d5a5d  release/kernels/roconst.ccvtrace
f3779185a59f4402af42ca486f953dbfda9c974acad1b080f39e8e4d56a1aa78  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
ac8cfc5fb6ca5aead895e7220c9ecf31d041c7784be6f3fb223a9b71c1a20e44  release/kernels/roconst.sv-hosted.log
08a468c4151640f1bbe4a8b18146905615f0e9bc158d99b5e2e9ff1e76574048  release/kernels/rogated.by_instr.json
81630a34a261b640e22f5b439e2cbd019288df9b1048cb8ac39d79e930c215c0  release/kernels/rogated.by_unit.json.gz
1e5d0caceabbed4b991ae87209f0ff427a92c6bed83cd3309b33a4643556bab9  release/kernels/rogated.ccvtrace
34f8872b80765836551a9cd51a8f5909c0db986a153e09165556d240a0fcea5c  release/kernels/rogated.log
365aec1aa6a3381a37b326531b56ee246af619ff97fb9647aec696ae5952f520  release/kernels/rogated.oracle.jsonl
46d84a3a697feb9ed6b936aef5cd7208539604de6eb96866b02479388dff62cc  release/kernels/rogated.sv-hosted.log
cbfeb33196dfb267b5b92bef040fa815d9582b0dc5377dc4bbf3ab2e690b51e3  release/kernels/rokill.by_instr.json.gz
19d08793c39a0fbd8afa745f57a460a4edd877bd97aa41ad626a6d50466b901d  release/kernels/rokill.by_unit.json.gz
ae3c2acc0c2e2000a1e44d0748b8342f4e6181941d8b0c20ec49644c2fcf453d  release/kernels/rokill.ccvtrace
b2fbeed71960b6f7536d9b3d98fecbcae7d131a7ba7958cc3a39febbc699133f  release/kernels/rokill.log
cd9755afb60af5956aef8b8bbbd89bcad40980c4c34dfc0e585a078b0e4c5a1e  release/kernels/rokill.oracle.jsonl
4cb32f993b7cc3d11d66a1907f2a78ca6042c9184a9258af2fb9f5e3f1ebc475  release/kernels/rokill.sv-hosted.log
694d40cb8d769695f02e952b096349d965513b03666f8903fef0efaf884c8c5a  release/kernels/rokilllane.by_instr.json.gz
5bcb3fd331779b0ce3663c89608a05a0a749fdb441df2b1dc466b21a72de5f21  release/kernels/rokilllane.by_unit.json.gz
e805ea404e684ecf3277a12fe5219c641f55174410a47a0fdf74b5516028188f  release/kernels/rokilllane.ccvtrace.gz
9f95a8c9925c683ad574ad28e9948f6fb528bda7b661a9e790ace3ec9ce384a1  release/kernels/rokilllane.log
0f5b123f2cb79edc6cb6d524df96b7e0255959042f6db9de061feb7255acbd9c  release/kernels/rokilllane.oracle.jsonl
000d85b3156671993a6ca72879c78c49361a58942941fd20680246fef208689a  release/kernels/rokilllane.sv-hosted.log
349fc7b37b52b80d74861ceec1943a46458777ed7c0f9163c21c48dd3d90c2ed  release/kernels/rolaunch.by_instr.json
a95ccbd0b484f09122c2f2e30909d5e08416a36f326dfe6196fcb7b1ecc0cfba  release/kernels/rolaunch.by_unit.json
dcc8eb3df2cac329beb6ba6593794ba38185f5b72089a8c7e3c734424267166c  release/kernels/rolaunch.ccvtrace
3a1c5fa9c1f7c0b2370ee12b62a0458c9204ab0cc76bc47d0f2f1d6cb0ab626d  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
edfc52cdea4c05a72bce84792da5684d21851c3dfed4a708a661f20301cfe80a  release/kernels/rolaunch.sv-hosted.log
d58149ccea6d6261659bce72c6285af14e13037fecffa4c856dc982f625eab9b  release/kernels/rolimit.by_instr.json
cf7ca91a312c6c194230e327c21c080be19ec2796661cfff259bd5fbaf8a6e2a  release/kernels/rolimit.by_unit.json
c580a0f3f41a6281faa14c85b552f19bbc559f9ce2dbfee3cfe276db20b93b12  release/kernels/rolimit.ccvtrace
fba219f20b2aebc26aec84fa5bb444bc82f058a34f1bafeb4923d528f70ec288  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
1a4535523b605e772ef261fe156fcb734649a31d3a642133bae924c786eb21c2  release/kernels/rolimit.sv-hosted.log
a5487e82f77f2fc440f58d0b72f73146dc77c8f4883e0b25ea627434ee137beb  release/kernels/roload.by_instr.json.gz
906f94656446adb3435c39b84e640abb29aa676314c912a9babc5af7236ef1e7  release/kernels/roload.by_unit.json.gz
0ac6cc9d21651cc46d3f83f7f99396f8f2d774a24b9e9c16e6dec4356b9fc19e  release/kernels/roload.ccvtrace
ef7f9ed21d1d82bbb2156cbdb007d261d5a7fe50a65b6cad1a3de4308f727c4c  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
b8dcda437d74432debef6929037b971b84e3002caa99de9e3ad9c038294a0c6a  release/kernels/roload.sv-hosted.log
efd43464a415c6941f55f21eed21a21215f53e6dabf095973aafbaa0c4177daf  release/kernels/rope.by_instr.json.gz
af2201a602203986fec0dbc4a1add27693912f579c234d11a396f59eff70d356  release/kernels/rope.by_unit.json.gz
47f05ea927496482e3823f8daa8c76377e927bf3a36d774892e3ef730f56a19f  release/kernels/rope.ccvtrace.gz
8b7046233ad663382e1300bfee3b4e8ae1719917f60d9cbcb0d82a1bb0381d72  release/kernels/rope.log
fd37117c0d7db52680f58175fb2d4ed757fed09b6313dce0df75e481381a74e4  release/kernels/rope.oracle.jsonl
49a129add28da0edba78f23dd0ce9bef60906355c5690b5be124ef1659ebd656  release/kernels/rope.sv-hosted.log
fb372ef7b5dd553bf7c0d3c09648af01bb03fef4c26f95b03c6530375d9dec6a  release/kernels/ropediv.by_instr.json.gz
518e47fd96b59bdd4bb0983e05cd2548de51decbfb0b9a807818eb54d6ea0081  release/kernels/ropediv.by_unit.json.gz
720a3b2ab161d722b02b8afa39cbeca17059105c37f153fa791d2a3b100df227  release/kernels/ropediv.ccvtrace.gz
f7496341ab58ced1d16419a7930150d66fda97ad53df7ac65a6ecf7426f6b721  release/kernels/ropediv.log
9e08555a01962947245e28a40ea066a625505370dad7945a4433a5ed893b9f03  release/kernels/ropediv.oracle.jsonl
41a3c967597f984cb46a09ef5f677a0466113cec8b427618f34af30c7c1ceb80  release/kernels/ropediv.sv-hosted.log
5cc14bfa284cbdd88530aa599ddfc099d9980ad218fd6a6efb31b804431f4a0f  release/kernels/sel.by_instr.json.gz
401431959418004deff436ba307d363ebc096982c2e3c7ab6e0ca837fb0cff65  release/kernels/sel.by_unit.json.gz
8377c46a6e7afe01e78b68174f8cbe393c4edce993cd4fb3cd512c5a708096e5  release/kernels/sel.ccvtrace
b05195def8fa97e4e891033b990666df8cad642aa6a4a27180f421cedef10e4c  release/kernels/sel.log
8d76bd14cc86b3e6fc5ff338e0a63e58014c961bd71bb08407792d5151d0e41a  release/kernels/sel.oracle.jsonl
f6e10d3b4f9df336c308faf70198f21d715eb91255f6fc64109668cb500d9516  release/kernels/sel.sv-hosted.log
fd6253f60b9615b568d5aa036ada6000070bdc732377529b6019cbe9faee3f2a  release/kernels/sized.by_instr.json.gz
c4e47c05af304d1421090db03b9da1bb771080a9538ccafb6b2e0a661bb21eb0  release/kernels/sized.by_unit.json.gz
8b42e8e774de1c2eee6ffecff51db75b9fc9a63fa8c0eb1501c861e5134d1f56  release/kernels/sized.ccvtrace
339eb40dbdaf5b17a6ce4f6902675374f2fc12bc877c8916dd856c24187d8827  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
8244c23eb13a4e66aed5a5371499c97f4fefd23b6b0e1067559e0159de3e40ad  release/kernels/sized.sv-hosted.log
83b21ef6990da9c158bc9068787ba9cdbac2e8146b9d53b9b730afd7e51e06da  release/kernels/slotform.by_instr.json.gz
16ffdacc94e8a6237a6355d3436ef26d4cb6b6f80957a630d7430c3b4255296b  release/kernels/slotform.by_unit.json.gz
f3de3482657639cd3a9f094edd6e4b2fa7de7a02ee998c1220b28525f9ac2fda  release/kernels/slotform.ccvtrace
f423b67edf54ed0805835102de0d93be08dc02c7e3dc1bcbb7caa50f2a79591c  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
151aeffa1be7f61f1746d91bc96cc3a02db2384bc7b134439a8e40636121d1ed  release/kernels/slotform.sv-hosted.log
125c521b6be43eac1fd75aa419ea0249525562caad65668280d131b70f9beba3  release/kernels/spinwait.by_instr.json.gz
9af39d2ce112a30e55ef5a9ef672d42ed0a957e605285f346a6b2559ed956605  release/kernels/spinwait.by_unit.json.gz
527286bc0085b8100e3d6cef63cc9631fc0e03c39c9eebd311531c3aadda8476  release/kernels/spinwait.ccvtrace.gz
a891f04f9f77079a6dead6e74bcb845bb8082cf6acb0bc8c31c693c89ee6ba02  release/kernels/spinwait.log
a4e8c1343631f7c450b509f3c79a6434e7d25fef5196b72f0d8289c9915b70cd  release/kernels/spinwait.oracle.jsonl
26dfad522cf9820636d2e7db3f65076e6d3e01d425716fdf976ed13bc15d6370  release/kernels/spinwait.sv-hosted.log
f84ad7f8c755b9d86b764f1664cf99252c2206c546025e045b5da58ce5ac72d0  release/kernels/spmbank.by_instr.json.gz
e43ecdf003525d424c5912c5b5e66477206a432bb95256e6929ee340e757be24  release/kernels/spmbank.by_unit.json.gz
eda26d2ed16219fcff8a7729f8f1172e482c6acb3b2a1a2a3803924ae3d4fa10  release/kernels/spmbank.ccvtrace
9eda357af7bc06e9fbaa0e8b3d031b7596dd450f965ccca6bf6b90a59b5a011b  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
c3bdd4d186059e15a0080946ff7f5269f929f0a527d30464ea86c2d5be26ac8d  release/kernels/spmbank.sv-hosted.log
25777fe4c5aed64b1fa6f69ffeee3ac2e688f6509441429804b36e00b44ef1ff  release/kernels/spmlast.by_instr.json.gz
1da992779d21f5f425aea7b34b8d547640a9370bf9eb138155b7b641a4d5af0a  release/kernels/spmlast.by_unit.json.gz
97c40e4e940d8f8841b2e59acd38e6f04ee271912e517a4cec8a402aee430751  release/kernels/spmlast.ccvtrace
71ebb7b509be316c5c70d7d7a2c79014190f12f4f0053209bd1917114b141c64  release/kernels/spmlast.log
058bd26df96d7abac4295d031ab57caba454dd288a7dc17e70f3a95259914bff  release/kernels/spmlast.oracle.jsonl
5b6b78e018df7cf9e38732268b3e73fee934abf4e004c707d8ed282f43ded13b  release/kernels/spmlast.sv-hosted.log
89ddf2e6d6146901b5283d697a8e72bc6703f062b63a7d51f2881a9eb37893f7  release/kernels/spmrmw.by_instr.json.gz
99add7341118a13c22c32861ddc6eb5ffaa1fb547b024f76a540acd01ff7e1f6  release/kernels/spmrmw.by_unit.json.gz
bff6ac79e4ba1166b4bf0731bf1bb16deefa7cec90bd4ade6b2029ae17e72a92  release/kernels/spmrmw.ccvtrace
3b79e3652219114c7ca600d8c1c8ce2991b0f93391b8dbd5310fb883a2269362  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
40acd730011f18d5181a1989a88913236927af50f1d265362781fc33605bc5bc  release/kernels/spmrmw.sv-hosted.log
be8804fa9a09e85d61b922f73d750664e0cb06b9075589d8f69893b1ff788873  release/kernels/srd.by_instr.json.gz
23f9a087761353e8fa5212df552d0f7d66a324b005275eaf61a0e1213beab2b0  release/kernels/srd.by_unit.json.gz
39cbbd4652f8456664bc48352def35cffc7b5df3964ce6a245068291c128fb33  release/kernels/srd.ccvtrace
37a33549f099a820c70698f8fe2161634772154a98b577599b79f0fd3486d53b  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
9a76de31338e194ec6d2715c41df72f8379ff89853eed6ad86c7e4b88cfb4f19  release/kernels/srd.sv-hosted.log
1b430561955b8486fb0d4024408604497b63aa4500e05cccb9cb00e3b15241db  release/kernels/stall.by_instr.json.gz
d49d864289857c7a6660408339b67a6df5ed36e9860bd5fbf4ae7ea4fc8bbcf0  release/kernels/stall.by_unit.json.gz
29d5ab83a851d3d0f54cbc6af0378c84a99522d1b12d8dde889ce6643352a5f0  release/kernels/stall.ccvtrace.gz
2997d4954ab5fd7b16f8415fa5c222483ee39392c62f2ff5ad3b69a3b2df48d4  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
f822fbf1e277ae37fbdcef4913ed0d868279b9c77c0edaa238e727ae22b03cdc  release/kernels/stall.sv-hosted.log
7e7cfe81a45da2cda4f2bcda4c148935118ff6b6300aa1185d0d7c47650944eb  release/kernels/stream.by_instr.json.gz
6410e71cc76dc152ed006dd42e7b58accf0bd55f34f072f5a2ae28b2a57131a5  release/kernels/stream.by_unit.json.gz
18a69b47ac43d70941a78e5e4e0aadba004d6d0cf184247a75eb269f6c139f4f  release/kernels/stream.ccvtrace.gz
8905fcdbf72e4399b310bf45a20c95bbfad1274f7f35d45043e1fd5dcd346c8a  release/kernels/stream.log
31af2c4e900cc0df12c369f823ae480de720af6db472cfb287b2a361813e73b0  release/kernels/stream.oracle.jsonl
6169726cd7ae5e2ef814fd617415f41a575d3d28632c78a6e42c3ee5a435b197  release/kernels/stream.sv-hosted.log
cd11248685d725be0847f09a8aa0689d9886ac491050d8f8a84ae62ca525d47f  release/kernels/swap.by_instr.json.gz
57cf94cdf155509dadfacba97b670c65dbce06d71a91f80369eeee7c8e6e2ab5  release/kernels/swap.by_unit.json.gz
96b48a3040362f269f0ccfb35e2e18723b0fce57916adcff097fa3fe7efc73a9  release/kernels/swap.ccvtrace.gz
4bd85e95472e51044cc8eb2f79a3c71197feca06705dc2b0614248c4788209a3  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
8c7495556157454cbe64da89ae27255dc1f14bf3072d626ab7cef4a779458dec  release/kernels/swap.sv-hosted.log
d20bc6c8f8c669b81aae501b2f8516f3fe2ecb6b39f6253a10466c35ae6191fa  release/kernels/transp4.by_instr.json.gz
f7bd821f0f05a8b21e52f5cbe5425dfa144496099fc40f67679a8d7b3c59f20b  release/kernels/transp4.by_unit.json.gz
635a11aa067e01082f5411559f57814fdebc2c0a97726c8c6963c6ebbb63711b  release/kernels/transp4.ccvtrace.gz
15e081fc5ecb6c4b6a5f07b4310f677d36be5d06931fe46aee2b969885d3fe9b  release/kernels/transp4.log
58caf35f540e60980ffbaf3aff4d563a22d5ac1996bb9e1e1c3ed31b2182e4e2  release/kernels/transp4.oracle.jsonl
c930422140c29ce643621911b3314faadac94e4c0b8981ad9fa6045642b0f045  release/kernels/transp4.sv-hosted.log
47ccf68359c01aa3edcfe43d0b493a2d5046cd2ab56ed79237c58d16fe2b1733  release/kernels/unal.by_instr.json.gz
8d772d5ae09a3a2311d021624bff187b374d6fece99daa2524df1fbc4484e1d8  release/kernels/unal.by_unit.json.gz
c7a3b9f286e380e207582e2483248ff68925023fc800785e7c96258d71c4a247  release/kernels/unal.ccvtrace
720f713eb68ef2d574fbbf622ca3604e28963271be5489c82691f1c47d100dc2  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
6173f471503bb6c2f8742d34ff8cbc204eda18ab10f50721f07ae30f6a0c0eb9  release/kernels/unal.sv-hosted.log
fd9900dd8c5472b50cc9b89ba1ce560330a0357b1c37f4e732adffe0df036872  release/kernels/vadd.by_instr.json.gz
d9f954839ebc6a1d55d0a28f05c2bf4704753dfb360836a0bcd6de09885854bd  release/kernels/vadd.by_unit.json.gz
71482afab14e228f0554156012b7b478b7c6478030c093f83b2a9d60c510dba6  release/kernels/vadd.ccvtrace
7a41e3e332027907360c57d45c69614ea0afa2047230e5cc63bd63d1ac1770ca  release/kernels/vadd.log
b67b9b431fe032c9ed092afec7d67e4d86efb96acde6774d34c417b6afbf5cb0  release/kernels/vadd.oracle.jsonl
7426d74fddf8d0cd1b85b4502096efe8f9e62765d6dd70f58a41fbcea0cba99e  release/kernels/vadd.sv-hosted.log
766f1498a220ca26c7aea6fccb610ad66272675b327d65141a99839d367ee6cc  release/kernels/vadd4.by_instr.json.gz
005181104fccc0dd228e97abfcbbf980a8e3ed10c4959c676803ea7e03ab8fb7  release/kernels/vadd4.by_unit.json.gz
86e7e0748bd7209f6574b66d63bea625919b4e1e817213d5be47477db57842b3  release/kernels/vadd4.ccvtrace.gz
8dec94e0eb25c889c4718948f0ba9ddfc4cd8825cae520497d71efb758ed0d48  release/kernels/vadd4.log
73cdf830d3be4018e9d8c7312116a23ceca29bc2927a45d2ce7a7a84f924c021  release/kernels/vadd4.oracle.jsonl
bcf4da8c1f38f67325196d97e4bcc90fcc60907040799ed8ebad2bd1aed5e8ee  release/kernels/vadd4.sv-hosted.log
f6e473cc614b4146374acf482cf215dd66d73359ca21273bf5acc503050c24a2  release/kernels/vadd6.by_instr.json.gz
ed662a322cc18d10fed92a0dff7bb90d759d96506990093fe27b11d2a45a3a86  release/kernels/vadd6.by_unit.json.gz
80db2310a3f11e84edc585ce96f0e76aa7e8feffbe91394667e6a41b8989bf67  release/kernels/vadd6.ccvtrace.gz
4121ac7a1aef3d994f53172dba19767b2501b03914df9d4a9f5489892943530f  release/kernels/vadd6.log
64e7c524d291900dc9d184ffbd28250dea9d7bea0b08879d2da5afd08d8a4a8c  release/kernels/vadd6.oracle.jsonl
7948fe7b5d20b097fd9be11cbd2e70394a4ca6e6c1ecdbc77a8f7447c5065331  release/kernels/vadd6.sv-hosted.log
3e3640e095e186ecba0a686f56e52085c4c56771d2e245839821404a7a3e8a5d  release/kernels/vaddslow.by_instr.json.gz
f0ed48645512920f407e7f9b7533d06e74e3cffd130ee577d9dd65aaaf2c27c1  release/kernels/vaddslow.by_unit.json.gz
2df9b0dcaf952073801d865a08ee81a9cd309f328416a0b569ed88a8f5bb5761  release/kernels/vaddslow.ccvtrace
6e5f962ed5070ed1ad805b828968ee3f09bbf33394deae50cab77d7fba6b25f9  release/kernels/vaddslow.log
b2f1c0dd58ee467148527b435eeb60f7f4608395d76a594b56c0c4170fb39b47  release/kernels/vaddslow.oracle.jsonl
e2ab7f8e1923da5b93a3c1e72fd09f69f948351bd7f1f5473c41962b12c7fd61  release/kernels/vaddslow.sv-hosted.log
38e558b1d70430cd972abc01120e3d6396e6442548f637c9c23af3a2f947e5db  release/kernels/wait.by_instr.json.gz
9cc31aa7521bd2e78690ebcfb24cd10377b21673f4ad23cb001e4f8094e602ad  release/kernels/wait.by_unit.json.gz
d1a91e37d844a768f422ab5ae368cb33def20e61fa665cddd9993e67a579b96e  release/kernels/wait.ccvtrace
20d8ceb64b1093ba4510ce4859fd6792440fff2d5e868a2500659d66be723928  release/kernels/wait.log
3fb4eb45b20459da49a7b61badd9736ad5c948a186faa6a4413e33b9b3c781d5  release/kernels/wait.oracle.jsonl
365cdf3bf4e71fb6fd40e3da142c0e76ea981a8bfbe83b0dfa217a4e7293d98e  release/kernels/wait.sv-hosted.log
86cde5adbce28f6feccee7dba49c9302a4040511dc19a3e0390e896c81d4fe06  release/kernels/waypred.by_instr.json.gz
62bc563c416b8e596f1d7a699bd5069d85d26c35518266eb2256a73671d103dc  release/kernels/waypred.by_unit.json.gz
3ca6a5aadc03a8919041381dff5618af0a07e9d9fb01edd7b934fe4ed737eafc  release/kernels/waypred.ccvtrace
9da10f08cbffeef61cfd4b8c56ec7202b072862d5d06c66f1fa95b648fffe37b  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
893ce6e81302d36f0c35856db170679b8cb8e1b319103f0aa22148971888c84b  release/kernels/waypred.sv-hosted.log
92edb3bd0a334c09b41ac7ad504ad0ec864125472c2aedb465b3aff9a5e12dbc  release/kernels/winbank.by_instr.json.gz
6159bb9d2eb483faac7b97d7d3c4d9708dd1ebc20e2f547b610ab5d089727642  release/kernels/winbank.by_unit.json.gz
57b8d01c53d34ee31debd5ddf76dd612d8cdaedbc6dbb260cd38825425e47f78  release/kernels/winbank.ccvtrace
6a48a84e7dec929364928ff3ba686a8bbbe13f1887292a2959d61e9e6dbce305  release/kernels/winbank.log
1600732a337fda0f06a256df8e47a32dfc9319899010c6ad185483fb09ee309e  release/kernels/winbank.oracle.jsonl
0977662e56a718122af4e7b74b5b536ed63e0c45f9cee44322a7cc21440a2fda  release/kernels/winbank.sv-hosted.log
4e109444eec9dfacd0538be87abe0ecdd5551a3725910382f0bc57abba3d21c6  release/verify.log
8e9fe337d148c87988221bc367f18c87982f18a3aec8018ce33a2694cbcea9e4  release/wiring.txt
```
