# Snapshot snapshot-2026-12-22-3bed903

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-b38c7f66-le34d0` at `3bed903cf63c5d8c754eec5c440b0e62e08656c9`, and this branch is rebuilt from source by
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
| Source | `ccr-b38c7f66-le34d0` @ `3bed903cf63c5d8c754eec5c440b0e62e08656c9` |
| Built | 2026-12-22 (UTC) |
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
| `contend` | `name=contend finished=1 cycles=7350 from_fetch=6278 retired=7104 issue_groups=7104 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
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
4c83cc12dd7275d04b5c01831e0431b567642f733cafa00336ddef3327a7321d  release/kernels/addrhigh.by_instr.json.gz
d6d5321b4c8f4810835068d88fb9a7823432fe8e6ab4e31f0a521b0f672ac8fb  release/kernels/addrhigh.by_unit.json.gz
e4e44449747c0bca2ecaf6312c43a40d69e87071e727f680caf8005c4596540a  release/kernels/addrhigh.ccvtrace
6ec714163a15271220ed6d6860bdf003a04d5c66d103924ea9613269a1ea5d0f  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
5c1c19831d05cfef7f4056ec7967ac6d255c5fde4d71a9836d7963df81ff5e18  release/kernels/addrhigh.sv-hosted.log
d00c789f04d0125f471d22f653725d057d3368653291c4eb5cee43b9465b3099  release/kernels/addrlimit.by_instr.json
cc874a5407a6d126674b173fded2184249e13f7216706c284e4cd44c6e6eb00e  release/kernels/addrlimit.by_unit.json
a55c5bb8864d10ecad85eaf4bd6e0bf960a4c7197df13a97f357d3cd841ea524  release/kernels/addrlimit.ccvtrace
285ad947dd8c280bde3bf8fdd8184450f4385f68930060d8da87c360c1d23e03  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
4cb925357a16aa8164a04b25e6a2ce1f187a0bd5667830a72bb2bfe4c1cc959f  release/kernels/addrlimit.sv-hosted.log
d1324a8a0f212292d6234d4a6b8951995d3242b98d5b920d7039b629d37bac0a  release/kernels/addrneg.by_instr.json
8fe05b2dd05cbd69d7440995f3712579855d01cbd7ec944c82feeea568841811  release/kernels/addrneg.by_unit.json
97eaf90b50462c445c2db086ff57d2f6e715b0d129a86b3d308b400f8fb924a9  release/kernels/addrneg.ccvtrace
5028eccc1dd349feae8898eb1624af0ab802795d955b58454ec9945b5afbf524  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
670ccb08b4e78ecd8e8cdd465ac48ed887ef83c3ea87422d6a0dc79dd798a923  release/kernels/addrneg.sv-hosted.log
973a150a438257d19ec8b82ab26fd3967f617a7c68ac8dc31d4e97e2b6645a89  release/kernels/atom.by_instr.json.gz
afc851b8523b719b4de275a6392916caafc07558800a305dfdd282f63e70a3fa  release/kernels/atom.by_unit.json.gz
1faf0ce256e16401381b8e2f2545b2777621673d73bc8013ff330d9db32a7fec  release/kernels/atom.ccvtrace.gz
ccf74bb1a105a5d894d8a27d03301011564fe239cab58c7e36e473409ed0ab2e  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
e0bc3713951779a0ecd7db7a7194c3557c4940932939fa040b9cc780ee15f8f2  release/kernels/atom.sv-hosted.log
50e6748df3053673f296640b9959cead25c015fa53befa7dcc3fd6181e719bdb  release/kernels/atomf.by_instr.json.gz
b04b1f8fe277ea5bde55fdbdcc26a35eb7f172a63f489806823eccb1009d04e5  release/kernels/atomf.by_unit.json.gz
c75401e82f93fdf7687e7d9930e3ebd719f4b47ba478d4989f3f1346013ce3c8  release/kernels/atomf.ccvtrace.gz
d1b56be7de446b196c3b9034a74655af081e64fe38fe59c4b5e54424ecae52c8  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
ac6e0b586ac1798154f4c51412ae8bc6a16c5b97ac3af7727249cc31b9445243  release/kernels/atomf.sv-hosted.log
0d910de080c1568315cafec00925b7d103c9f5263d877ac0ff6481af10b849ac  release/kernels/atomhold.by_instr.json.gz
c7569c9186de4a635063e05765939ac3f9477c51fe8ebd55f9aee72beae31a71  release/kernels/atomhold.by_unit.json.gz
ff116d259049f858349455209f8030db0d61d57efb2e6dd16edc96c1a7c7ea89  release/kernels/atomhold.ccvtrace.gz
9841486aa4c9760f8d0c8fba0d0381a727584e9a0d755257cddcc50404b8a9a0  release/kernels/atomhold.log
e6e55bb546b3d5c962af209523efaef5bba08f2ec62d4796630670677de643f2  release/kernels/atomhold.oracle.jsonl
482639f068be93e96994dbfeaaea96c3fae0021a630df4ead4b0ff6f286eb105  release/kernels/atomhold.sv-hosted.log
92ac77683805d65a1c95ac33cfd2418501d974abae761c5574adca029744224f  release/kernels/atomkill.by_instr.json.gz
06acab50bd0543b0967ab5a01ed87707a42895c0dac1b83ba26e5577917c2bfe  release/kernels/atomkill.by_unit.json.gz
c4d5380d540be70287e94a2ae670eeaad4d1c767cf9d3842570a886fa1c1887c  release/kernels/atomkill.ccvtrace.gz
20fd6ae965bc5bfdec051d1c7201d46f8caba4f3c49c39b01d727b59ab26790b  release/kernels/atomkill.log
4e23d78a339c9cc325647c40cc6f76c349bab146e49a87a199de433129dcc2f5  release/kernels/atomkill.oracle.jsonl
63fefb4c6dacab5c38b52b3782ff8e8a87fd1dd59aa979bb7f26e9638dde4b20  release/kernels/atomkill.sv-hosted.log
913aa9406fd6a19a8884e9fe2fe67c0dc30a0808f40d4169da9804836911ab17  release/kernels/bankgrp.by_instr.json.gz
631022833d8a220dc1b54d6a6b333f041faf2a9bdc8d734fc9be6289f3f41df0  release/kernels/bankgrp.by_unit.json.gz
f75d68984b49f6d11934c29392e0354e5163d171d5a345f46120f20899a1ddcf  release/kernels/bankgrp.ccvtrace
ebbede2dc124eefeeca00ce3538e1b42fb5e654ba3591e06c2d9b6b0b7d8f79e  release/kernels/bankgrp.log
8fb64f3fe0cc9d90baecbddc190be1e5b12cca6b3468157e98f2939eae74bb2b  release/kernels/bankgrp.oracle.jsonl
af52c91bf61d583ac7d69be7559ebfe48f8e61c300354a096d0fba036f348ce9  release/kernels/bankgrp.sv-hosted.log
5c2516b3177c377755f9db30128698a84c4bda90348f1ec2a5a251c8f1a8d206  release/kernels/banklose8.by_instr.json.gz
536c46bc0fe856498df631d76be49a690f042a4bcf01bb8e78b4ec7a58f7296e  release/kernels/banklose8.by_unit.json.gz
111d86a9c3cdcd5a042b953814b7e58d9b6df05e2951cfa1e5a5d8a734e6364b  release/kernels/banklose8.ccvtrace
c3d38d752bbd5da66606a769d7f99a3c57dbbf23f893d9f5f13920c312105828  release/kernels/banklose8.log
48097abc80fc9b5d8559ef3c4465c0bc58a7a5382e23734704942b2f10fa50c2  release/kernels/banklose8.oracle.jsonl
9ea85ba92c2d1f38f338df100e41187b37ed6200ad4180ff4c1d81c0e005a20e  release/kernels/banklose8.sv-hosted.log
3746f58f6d28c5c63039a5ebeb9dd90acc3a52807f140180e9a37abb291701ab  release/kernels/barinitf.by_instr.json.gz
08c44e410980225db1e5a5519fe79af50c608dce418a3634cd627a6d419da49c  release/kernels/barinitf.by_unit.json.gz
79cd53529b5b661f56c08e0073a8882703378e1fe0f32b843772df8c8cde75d1  release/kernels/barinitf.ccvtrace
ae8951eb5e9a55050afefc9ba6adb0eafc072a6ac791a24e0f1f735f690dcb94  release/kernels/barinitf.log
5f5cdba696e0fe945ec31f47822000caa5506effcc2f1ed51730590feff67443  release/kernels/barinitf.oracle.jsonl
6bd1cb1a752c36bd29e1a8b0d28b0bfb73d769cacf30d849e1ec10731b202255  release/kernels/barinitf.sv-hosted.log
e68f7ea35078562ef652ef65774537034d3c0e467d7efd00032f62a8fcc444e1  release/kernels/borrow.by_instr.json.gz
4f4d8eacc779266b8c45fdbf8c42becf8c1d459243effe9b4ab4a9354ab14549  release/kernels/borrow.by_unit.json.gz
2d0551815c566acd86be21f8bae5393ead38f86f1e52bb96091346381d693271  release/kernels/borrow.ccvtrace
2173580d5cf938d43dcc6f1351eb7e86acefc8e12f4ee75e53b30b1b2532ed60  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
8f43ed3ebcbb6da60f25e687b7ea5cc2f74434eb6eda314de2ddd67fbbb7ef0b  release/kernels/borrow.sv-hosted.log
53c523b6213e4977de0dd8cb01681d38a6fa5c43740d34a9215958f9f5bd7cf8  release/kernels/brs.by_instr.json.gz
5218a7b946dc9f6c5bb296d26c4db0f392c564c92547753c01b5bc9d70e7c09d  release/kernels/brs.by_unit.json.gz
4e415852b988890ebd02f08f1917e6f5b5f5d3d1493c2f18831a4763f5c2afc1  release/kernels/brs.ccvtrace
68f801ed891df191b53cd1f7970522bd61f0197c076cec626920f69cbcf9a32d  release/kernels/brs.log
9d425d5a76ecfeb8b172df677e2611e8a1a02c02a8e658488f7c5ea0d29a7ada  release/kernels/brs.oracle.jsonl
b232da22c2712521106820bc8e0d910b48c388b42117b2d8e21f997298c39a06  release/kernels/brs.sv-hosted.log
e3f1443c13b4c683e94d96905eee63a8411aa4c33da242ab1584998d1b4e7498  release/kernels/byp.by_instr.json.gz
87b3362ff9259febdf568e0b9f062bf0350a7225c05202c52f6b2df6eb9b10c7  release/kernels/byp.by_unit.json.gz
ba9844736bbd281e33ba6a55f05e99322afecb08b2eb2ca213660a285d8f4f45  release/kernels/byp.ccvtrace
cf152de4e188ab133dfa5de6f8f154629f613e9bad0c0a36475fc84a0355afab  release/kernels/byp.log
ab6cba767a11b6651c6e47041d142da3a4ad85d20f3e9377fc4cf03684cb4ddc  release/kernels/byp.oracle.jsonl
1c71a56377129883a94975babe8465866b53bcc1f4e7c4f546e288ba25352d5c  release/kernels/byp.sv-hosted.log
fa8ec9a7049dad22bee46a54c294f4a333ce9ec4abaf27647f0bafb270e8e07d  release/kernels/callret.by_instr.json.gz
547cf583463aba9ccc4af214580d04f25893733e7535b35370ef768985b5af11  release/kernels/callret.by_unit.json.gz
a66c4077588009b967ccd4b4206166aeece37a49c8022319c3273840a5b1f1af  release/kernels/callret.ccvtrace
1ecd4c2b13e7934547dd8deb5186dee5be60b3d91117a795d4466494f0f1b2bd  release/kernels/callret.log
4b46bcf44a1a0817c2f8c719f8655950fbdc2230ac468f9e4798d213e0d12324  release/kernels/callret.oracle.jsonl
d5240988c6a8d685950a5158d4907eee534766d3282e8dbe86f4ab995f34ac05  release/kernels/callret.sv-hosted.log
9376b5646072dca78b5d988231328eb1fd421ef80bd0179f4f5cceaf305cb543  release/kernels/cas.by_instr.json.gz
ec90ca8fd05c5164104b9745a466ec463234300db9080e6c0d81e2cf2d47b1eb  release/kernels/cas.by_unit.json.gz
e7c7bb69ac6c626f67f4a10bf7bc9de5ed76348849d185979701d37e00126130  release/kernels/cas.ccvtrace.gz
0185b9413368239b9f68157e174cd0e655576fa8e4582bf3d2190c4c2e313392  release/kernels/cas.log
4ef826ab82fdbcb257af58875b44cb922407d28220104c5c1dc60f3e0d6014a0  release/kernels/cas.oracle.jsonl
3b0013098822927ab171ffcbdbe07937f7497ea1e23999ffd03aa4482fb7c3f7  release/kernels/cas.sv-hosted.log
869ad2f6e78680b734de914759c6aa49c13f803d5b3007fb62f8edf13d8f0ff9  release/kernels/chains.by_instr.json.gz
28737dc3fa31dbf6a703eec7344691d28496e849f1e3992b5e418ad669da6689  release/kernels/chains.by_unit.json.gz
fe8dfd00e35e26cd70989d83e6a0ec4b8851b8c48c9589e8c9665e129ef4a8ac  release/kernels/chains.ccvtrace
47ca5d7d8edb5e3ca733aad954dd5da87ec64ff71bf397172294e2c2b7eb0fac  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
9972630c1eed17b7a39e54ef8c9638656983b47c3eb7447dd625a6eaf1e499ba  release/kernels/chains.sv-hosted.log
d09b47867c26fff1e8a28fc5c7b8c1bbcfc0af377ed22fdb5dbd0989321e2552  release/kernels/coll.by_instr.json.gz
ab25967ae1f49247022d58be4aa9aa04056d18b267729a778ed35401b259ab9d  release/kernels/coll.by_unit.json.gz
62717d77d124a062352f3e2b0dd56fb763592c3851401937c63ac587a937fede  release/kernels/coll.ccvtrace
99bd17e0d1fcbe21e3db83961af75a05ddc83c694d8b5aa1887475e0406f5af5  release/kernels/coll.log
23e344f0dc1b5b2b9e85c1f1e3b34c626a621b1c9d5218ce7ab8f60b61b3dbca  release/kernels/coll.oracle.jsonl
7be6e15caf2d0d504b7d8e89aa2fa43e57997fbf9f9cf0e618e697fc0c57c084  release/kernels/coll.sv-hosted.log
5a056794e0605369c5dd9aad8b517ef445dad738fb2bb216b962be3a64d19b0a  release/kernels/contend.by_instr.json.gz
5f54817184616d1ddd63258485d03dc7a69746b0c8295824afaa4ff40b7d3645  release/kernels/contend.by_unit.json.gz
04870b40f4d0079e28c3c78b1828dc3010873d7bffefe5970b5a954216c0f697  release/kernels/contend.ccvtrace.gz
7e23823184c460e8e6dcda617cb6a1ce1dbc12ea5d5389c82f1026f00fe1a382  release/kernels/contend.log
1c408e87e2385d070dea3f70482b6864ac1208d89b1d402556e8d2a6c1ca6319  release/kernels/contend.oracle.jsonl
6ed45a7b00fd5bc37b29d3a4268e8032cce8d752c2cca2a481c9c83899fef016  release/kernels/contend.sv-hosted.log
3ff5d8d29a66723e87bba695e7dbab53ff3480348ae7824763bbce98505e6a6f  release/kernels/div.by_instr.json.gz
c7abad797ae35a0d678ac65b4d3a6bd34eaa3eba99c2e6fd3fc1fc2b9a05aa39  release/kernels/div.by_unit.json.gz
4ebd83db7faa7ed3aa5f8c2037d6579c3213cdf34b94556a4f46e3519a445e89  release/kernels/div.ccvtrace.gz
2703e11b4647c0a627c0bde918a7da9e5a9280090e6f5cb4fe023a9e338d2ae4  release/kernels/div.log
cccf56cf4d6ce370ecdd4c3bde78b452e84061c767c64d45b7a63f495bc9be7b  release/kernels/div.oracle.jsonl
37032290d4a8861a686633c042e584d2ddfd4dd7bac7db9d47aac75627d4d102  release/kernels/div.sv-hosted.log
544fead7a92de63f82f08904f74fb5babb6295ed0171a99175eca66fb8a629f5  release/kernels/divchw.by_instr.json.gz
296cd10fac92e86ef05f7f63e6290cf55aa1e3cd066c16be49903ed41c349fbb  release/kernels/divchw.by_unit.json.gz
5c540d72bcca71db705e5dced5084dc7c211de0c98be4cb67f30c7ad021bfa97  release/kernels/divchw.ccvtrace
ee329a094638f1f3ae070c77955e1ef1829b80866e41f559565cb6ea495cf3d2  release/kernels/divchw.log
d83c050064d38536342d08ba639aa7126ca6c006ad04671a8a2f124f353f5fd2  release/kernels/divchw.oracle.jsonl
d21c4316f92f6a56f52b2fd8c27d9b3550ca56f4922dfc3a8de9a3131c5089e9  release/kernels/divchw.sv-hosted.log
77e9e1f4c64d198d91bc8c9d1945e0f67817f6d2a032e3a0e271c3ff2e7ab61a  release/kernels/divtail.by_instr.json.gz
569722b66cd4c03c2c2c0d259528cbf8832935b3c7a0ffecb058850cc4eaef19  release/kernels/divtail.by_unit.json.gz
923266af215dd6eb20e150acf592593a6a460626d526ef9a87f0b63ae8008d64  release/kernels/divtail.ccvtrace.gz
dd5a51f34fb5236b03394e1c2dc9c28b59a6fa4a7ceaa0d71e9294a4f0d26e40  release/kernels/divtail.log
961bef320919bf98bf91a758691479124d7fd4e31c39a0a210356dccc4d3f2df  release/kernels/divtail.oracle.jsonl
cf251da89aeb01b5683678c9efed0c3b60ba11ecb5d9881747665c23f9653429  release/kernels/divtail.sv-hosted.log
cbe41a4ad9ba73f7036a7cb83250757b38079d3a64b3b565c1d02b899943e9e0  release/kernels/divtail2.by_instr.json.gz
e7be30de51ae3eec24de553d03e2636cdd74e33a613e64b03b55f75f84829ef4  release/kernels/divtail2.by_unit.json.gz
dedd90058d0bf9299079bae5d3fa45b95b079ca72f59955e76cd3ad35301c226  release/kernels/divtail2.ccvtrace.gz
5c376d4661b268b1a37753143094964db4cbba6856210f4718af152a842f9049  release/kernels/divtail2.log
fb5d732fcb6cae18ac0d6db597a8a2ce050fb1278bf27e63c194d3dac957af28  release/kernels/divtail2.oracle.jsonl
12b1da6342a9771e6812ca079bcb61a523fcfb5ffb22fe4d8df6cde4620fa15b  release/kernels/divtail2.sv-hosted.log
809be192a1505ec9385f40c653b875d4148e3cb152233510348f21b258efca5a  release/kernels/fence.by_instr.json
d0c7be35c5b116db37fb78b36e28515c254ec215598381fabc78abb7a3d54f8b  release/kernels/fence.by_unit.json.gz
2f155c60903e8abb498387dbd6a67c8396e93a85ee15d241c2f34beb991e04f0  release/kernels/fence.ccvtrace
e954421104aafa9384827574b18fe772cbc5dad0f0a8d19d83b8c4a85ea5ca31  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
120408ce998c5132d2e1101e5290d0c964eb612603253ee3517c05fee0590711  release/kernels/fence.sv-hosted.log
df91c8026023864488990601ff454ba4d886c6f188709bd01dcad96595edb0c2  release/kernels/gather.by_instr.json.gz
4b9d09ade7dacd8ca6f1146d8a0ed46ad3fed77cb2ee70763686980a553b596d  release/kernels/gather.by_unit.json.gz
412deda9ff2b817f06f56a27134a3e19527482ef656434ca5e7fb08bf41f3245  release/kernels/gather.ccvtrace
9e2a0323e2105d8bdfd450d4ffc218d8df0e2c305d4d8c74138e3de2be5339a8  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
d986c766305794d3ccdd98515951e3da2f9a4c1b0267cd524be14aefc3bc7dce  release/kernels/gather.sv-hosted.log
f1bfd96a0645b53b1593c81b40f4852bb66cabfa6ee095f7042db8760fb2c970  release/kernels/hit.by_instr.json.gz
5757e979ba9c98daf5a0cea1867adb584c3f9b6e87caba401af5d52d85c2a289  release/kernels/hit.by_unit.json.gz
eb941663486b2acd84edc9461bca872a9b978dec31eaa058cfb97abcae96c249  release/kernels/hit.ccvtrace
c8432dfecdf2264652ceed9020911e573fd2e6ad59547b1c2b4e6a153842815d  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
9c66b7a2ab1204d993d1b89d6461b3ba26077e6709260dcc1915fe640a40b425  release/kernels/hit.sv-hosted.log
176bb942df3f8f94256e34a526f3e6ca92eb2015fc46bab8b9e43f630b2e039b  release/kernels/lanectx.by_instr.json.gz
1a150977feb632d970d7dcd072a0103fd71c8ef09cb2f37af23dca596f1e7081  release/kernels/lanectx.by_unit.json.gz
53274f5287f621cd634dd89260646bc40ccceacdb532753d15dd9401d4802c9b  release/kernels/lanectx.ccvtrace
8dd240eff2acfc0205705c46f42a938cf96304efca087705b7f0fc2a32fa9d23  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
0530a762f83c24cca57ec67176682fdc25578999ffa8d04a74149b30196356b1  release/kernels/lanectx.sv-hosted.log
9c84e7b30dd4ca2b9d653bfdbada655398623a5d4c9bcd52137e4239c244da3c  release/kernels/lanectx2.by_instr.json.gz
76a9c8671b9024c6ff42b658adde938afd0b64bc022260123618f8815827f9cb  release/kernels/lanectx2.by_unit.json.gz
dd7eca616e48536d89c302b4800169f1d2d07fa16a01b29c0ab8c1a1109bcd9b  release/kernels/lanectx2.ccvtrace
f2f4261a5c3a2e00fdcdc02ae1359f7f73a51fec0fa993e89ae202893ee87ac5  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
37190e24e76c386fd6e58d46719dd660d634c0f49f9564c9076e4bfc28340b2d  release/kernels/lanectx2.sv-hosted.log
8f55eaaf39c817b3a93008ee18bc2999bb63c3b7dd5145f29a0aa19bb45f4312  release/kernels/late.by_instr.json.gz
99379b8fde9dcc24b43148537e13113ded2346affdb62455edda1ac1da895968  release/kernels/late.by_unit.json.gz
56cb9364c5b28a76b09d58af3444b84cc8e90046cf1add2664f168821d4cdfef  release/kernels/late.ccvtrace
b68fa04fd2ec103d18d42daec444c0d87d9636d71859d5156c797ca1dcbb5664  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
8011cd038b3f70d41d81ae503fc2c707adbf460bc438e6f3ec8a922644e13808  release/kernels/late.sv-hosted.log
8046e88ab9cc035da52a25909055a3fe02e035111ab56bf5f484a57f1a54603c  release/kernels/ldpar.by_instr.json.gz
df0eea97e6867b7f1e37fadc65bcb3230089a6924bdf62e8d67b51a0fc74d730  release/kernels/ldpar.by_unit.json.gz
f6e17dc87e0260ed23804930b68f126cd11ed63d2176e92c89e41055505c79e0  release/kernels/ldpar.ccvtrace
4c931af00d57bf3be6ad35ccae99b8ecdf74b139bec9909aa99b763b029b139c  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
2d993d098848e18229c87623166aac48898fef8e7d9809cce5bbaaf75e754101  release/kernels/ldpar.sv-hosted.log
9d071306bead46538072c1abf7831f2b660723baabb4a8bc5da7f434b5a22837  release/kernels/lnorm1.by_instr.json.gz
b7cc047565ff9f4202d5afb3d34f4722f2694812c5f587c32d748f4e70f16dba  release/kernels/lnorm1.by_unit.json.gz
8c79576e87bf6297e01091c3328928536cc2fce7a2163a5c1581070ec7459956  release/kernels/lnorm1.ccvtrace.gz
9bb4fc86097b62d1b1ee4fdb7c076fde998ab76d8b51e3e8939a55b319550f14  release/kernels/lnorm1.log
0560d358567beba7a91dc402d63be993d8e47b1fa6edda42bf6f0000f784c568  release/kernels/lnorm1.oracle.jsonl
c80b3a1fc17af977814915d9719e60088012cf8f5e1673028131ee20132bccee  release/kernels/lnorm1.sv-hosted.log
dbf84562c99b28b6863064f7a59d38113c88c5deb25b57c40a1efb6982308865  release/kernels/localsp.by_instr.json.gz
3434fc3c326cec0d518787040b143893ed6b306ef2e4dda8faea5f469bf4617d  release/kernels/localsp.by_unit.json.gz
6ab2e37f6bdb65efb0a43dcaafb9a9837435cc180ef0da619edaf83593a05d27  release/kernels/localsp.ccvtrace
e273472c84ac282ff395029ca5629ed001609c89883545efbf5a3645508155af  release/kernels/localsp.log
838201be0a5ffc6f0c09659108ae76cfa47abacb8808dd0e79d194089eb7fcae  release/kernels/localsp.oracle.jsonl
aa4ffb6d1e141340880581269f373c38ca0be240957e017074cfdc0f84cd8f78  release/kernels/localsp.sv-hosted.log
1b055ee6243d8126e79e69e1c22f5b2e71506574d68e254f6286eb480a4a9b60  release/kernels/loop.by_instr.json.gz
9a7c7b01cec8b47e02c052f3734f9be1c0a5df47c2900ead6dc73c3c1f146d2d  release/kernels/loop.by_unit.json.gz
88791864044aac98b9ba411f60362f57e1b7b9f552d9486b7a96035bca26c518  release/kernels/loop.ccvtrace.gz
3e425298a769d079bb78bdaa4263d0c26616659a3c07654efb1737e8c96dbd60  release/kernels/loop.log
f86c35c22ffc21c65b04e75943852ba71c33d450d97356282eb0ef950f91eafc  release/kernels/loop.oracle.jsonl
0bfef91df22d3fd1872df2e894bff509ddf9ae11572eb8508e54d252c98658be  release/kernels/loop.sv-hosted.log
8f1587dbeedbdf8f573121a77e3ac2fdb8c9d5afb3ba9ba100db5fdd278bd1f5  release/kernels/merge.by_instr.json.gz
c9a5265c1f238ab5cb8f6d4b0a44f63b36c138b28e97cbb97537f2d25c9be28b  release/kernels/merge.by_unit.json.gz
1fd3525e2faa4b02bd8a4880c18ff10425f41db22d11cf8a7664ea3c6d4f7943  release/kernels/merge.ccvtrace
97818524a5e88132b2f29f1e5e7c4412d900f785fab0f2f68105d69430810fb6  release/kernels/merge.log
66f129f485a925ea5e6a6623b04e6af664baaa3f1a55f1eaacd083f7f97fafda  release/kernels/merge.oracle.jsonl
de7cbb4f9db48915e2b8632bfc7bdcc58b5b75bd56693cba92b49154ce2e962c  release/kernels/merge.sv-hosted.log
451c07b1d129f6238b6eef3c78c6fd68a7ca574dad2d974bb7b765661d9559a4  release/kernels/missrun.by_instr.json.gz
92faf0019fab6f82121290a4fc3262a2595a9621bc981c72ccad28bb1b510205  release/kernels/missrun.by_unit.json.gz
c233558f3ad0d51a4c183bca192819a1bc9cb2ddb00e39f6c649fd639d3665b0  release/kernels/missrun.ccvtrace
c7ebe95cb8b5694b94403e396e94fa98d15743e71c57dce7363a1769b0c4f0f2  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
3740ba0c8ed7daa7a04507ceff1c80e29551919696a4bee96a943fda316ab2e7  release/kernels/missrun.sv-hosted.log
21dc68898063c18c5dfe8f48662e5b3d760b1e8d5e5c32e94c8e539052abde0c  release/kernels/mload.by_instr.json.gz
cafab358462ac2b52720c0541ccfd372e57d8718147ad06cbbf4c188b7e29209  release/kernels/mload.by_unit.json.gz
05a7b3f71743034cfecf0e40725c62f79e5e4487408e1820a40de5f76b0ae7f7  release/kernels/mload.ccvtrace
197bda34f7027fd6953245a993a3dd42c9e9f5f95ba9cca2502cdcc27425a0e7  release/kernels/mload.log
753c81546125a3b84a418ce1ada245041566726ee3b41d35de4a0917df802071  release/kernels/mload.oracle.jsonl
fbf3b804c3e6cdf7d94bdf4c4909d84231b7799cf40dacce9afa93869d73b7c5  release/kernels/mload.sv-hosted.log
dea9bbba7b42535ea0ac728d059986dc6a81577acaeb1f4fdeebf341814951f0  release/kernels/mlp.by_instr.json.gz
6c7ab1605e20ff2ae171352105a4cd3bb2ed14850c670d8865b2695886fa5d10  release/kernels/mlp.by_unit.json.gz
0733ea657edf21ec5bfe5da39ebbbf749c12a66c358ba16d3f00578a35dda674  release/kernels/mlp.ccvtrace
b59535b2812acb58e6385c357c889cf4530874c081d276ae3b61d15717c54075  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
e4f06ab7ec6b9512bb92f78ab704b488f4098034a543259e25e787f4d7ba2c42  release/kernels/mlp.sv-hosted.log
4ad2a603604699e2330501ff86fec97889a6c30defb9833a115112379c45d77b  release/kernels/mwmiss.by_instr.json.gz
7c30107c89a07a019c7bcca10cacfa8258f26ee629657ea4f8eecae3ce205890  release/kernels/mwmiss.by_unit.json.gz
dddbd4cdada459b2187561d0dfbb52b8e9c5401d66c1ef01f7cc56ccc586f9c0  release/kernels/mwmiss.ccvtrace.gz
89b86b5fc34386e84c378f0d3211df04a35d1c3999a9a4d35bc253e35e8d0076  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
93d741a99ca141b3dff5014696d930aaf3b560cb8d8126e5705f75c5b7ae4683  release/kernels/mwmiss.sv-hosted.log
9bd00293e79adcd2adf9ed1e02226d99f534da0a84d9ff192e52c11a3e76a91e  release/kernels/narrowadd.by_instr.json.gz
b38668227858876f31630317c1b4c42ed3f2316d44cca938a921a3e9027a15f8  release/kernels/narrowadd.by_unit.json.gz
7648e06a2facdf0b358a26c70bfbba8bbf3461e9a43899ef1dfb647caacbd1e9  release/kernels/narrowadd.ccvtrace
e3ed5a2b3a6e565f61cd521c64e7395256487167f85c8638b942cd15f0ecb017  release/kernels/narrowadd.log
eab45f36b76a7cbfe2fa325023665b9e56d93b74cb1d04ac1bb1fc2b6a651ccd  release/kernels/narrowadd.oracle.jsonl
bd32b732192a24eb8a0d0930878618800d3a3e446b98341fc2b65efa7dd7918f  release/kernels/narrowadd.sv-hosted.log
530cbea2b367c8e6649be1a3035ef3c5cdadbec0f457f55086654a30c54f0a74  release/kernels/pgcross.by_instr.json.gz
6cc151b7b031abd5af55f74f8e7566c18b2b1780526478a243970a03f685ad0a  release/kernels/pgcross.by_unit.json.gz
6938cbb637eacde9239cdc8d6dce83f5384a715ee82d0d79565120127bb7a8c6  release/kernels/pgcross.ccvtrace
32479632a91d767a293cb752b2ab605a83463529dbdb04ab8ff3ae4894cb496d  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
a0bb96a0edea919ced6e2b7dfa28755e957ed620304932bdbaa6e29cedb8006c  release/kernels/pgcross.sv-hosted.log
9ac7ada5aa1452fd1d067772b69d0f9619ef8ea8cff874ceaef3541c5e1932bc  release/kernels/pguard.by_instr.json.gz
bcb7eec2bbd34692315d23a6e7a6d92c4568e89e2240f051cdcf7c766a9953f5  release/kernels/pguard.by_unit.json.gz
26c7688b0ef5892b12c0aa2a0e480b4ea6d715141db030440d14a431c12e334c  release/kernels/pguard.ccvtrace
75f41913e7e2ea1761bdaed30bb284ac7dbc2bdbbca47c965dc6229fd9c75d7a  release/kernels/pguard.log
c65e71f082defade3ed0083a69280af1d14d0311a68bf55d8258dd31cad05810  release/kernels/pguard.oracle.jsonl
26990d7262209d3cc15595b6ef52e4195797ccea775132b7c317024966a1bcd8  release/kernels/pguard.sv-hosted.log
9a6e7faa0ba063f1375312b10da060131691133d35c4edc83c4b16a63987edb5  release/kernels/plog.by_instr.json.gz
725137e84ec6c0efccd0ea758d560691b0660a8282a5a816b116c0b0582219d8  release/kernels/plog.by_unit.json.gz
5fb2be3458ed5330c43f25967b508e94236ff55aa95c0ad0e13e7ba75400050e  release/kernels/plog.ccvtrace
4e13088f35014c27a3706aaf6b55a9b66fd4db07e1d92c5fd3c39d75187ef968  release/kernels/plog.log
16b55e1a7ecb24de50dfc324efc9bab38e2a10c4455436cd12558180cb100207  release/kernels/plog.oracle.jsonl
9eb9bb355fb5e1cbd509f26ad24b9b3455532a00302262169ae120b067ec6d3c  release/kernels/plog.sv-hosted.log
ce0304390966836ce8b505eaf49d143d53eb3f813e297cc618d1e4bc60a0f4e1  release/kernels/pmovdiv.by_instr.json.gz
dd101323b117c9efcaaef07a0a21957f5e18cf28a55a85a7ef4dab005856c25d  release/kernels/pmovdiv.by_unit.json.gz
a42b4202496a33a68c0588c967032ef9a02f6dd70f8b807b280a0af811b17189  release/kernels/pmovdiv.ccvtrace
0efa9f0a86a1277373b03de6003a5eeac96192530223d29de3816e7ef2eae8e7  release/kernels/pmovdiv.log
ce496b9822eb17e0e0df743ba3185a7793f177e9a6f82f69e9704d50baba450b  release/kernels/pmovdiv.oracle.jsonl
e4794d4d820d7efa975984b5ff4899afade2dfc91307fe8fdb9b7afbd41231e2  release/kernels/pmovdiv.sv-hosted.log
bc90bb5034f7bb885acd0cd0d38f0b119fba09bb06c949a4fe8f5c5ee5f294a2  release/kernels/predkill.by_instr.json.gz
b212a9bc6a19fcf0facc98d20f07f4ca172ae9fa6415d926d911eae42bce4ca6  release/kernels/predkill.by_unit.json.gz
35241ab3393b26889d314fe0aed13e0f6f3ad6066681cfebf9477368b31d6bc9  release/kernels/predkill.ccvtrace
9f3ab3b00b01e11d9cb830f1698670a781c4e3df5ec6e9ac1667e6e419c0e033  release/kernels/predkill.log
7ae2a885ffdb4067c67e535cb29586e3ab01b6695107775c12a76494e703751e  release/kernels/predkill.oracle.jsonl
c7e413793f81200b066dc429329bc2aa7232519989fbadd473b71f8d1cec9b19  release/kernels/predkill.sv-hosted.log
9b967e7baaf03f3a5ad036797222a413430e75ed8a0338d75689c22be885394f  release/kernels/predlane.by_instr.json.gz
4cba31156d3cb11ffb4468c98b2e24c043b38bdbb2453504470c116f582eb4f9  release/kernels/predlane.by_unit.json.gz
249b8301692470b75d52c635b2f8a0a7bc4d3bb9bffeb18b2b6c6ceec99ed794  release/kernels/predlane.ccvtrace
a5db4be1f21552db389e609293f82b8408edee7b031443a675f4e8999b7b7c6c  release/kernels/predlane.log
8b1aa202a6adeb206ac8a8de238ebd8af029e720ebacd0daf08ac16eb1e52e82  release/kernels/predlane.oracle.jsonl
c8d340c0add28470e53cd9e25a50b8f5e878a50a6c9169e4d549cd2226a6933a  release/kernels/predlane.sv-hosted.log
72eef664b7f264ce4b9c3f945d37f9a45f96cacab52ba923d984f55762435d66  release/kernels/predmerge.by_instr.json.gz
8f16aca390dc8d92744e4c70bd0fea174be8bd5db2c9079a099e137631bf2912  release/kernels/predmerge.by_unit.json.gz
cc4b635690ea50c70d9844c8655e2b4a2eec1d2689431b0938eca778ee7862db  release/kernels/predmerge.ccvtrace
0163d7a80c4632ae60a64f8b467106978bfd8325a8c7705284a7509c86efc527  release/kernels/predmerge.log
a550c77ac6a5e2548a4651924c69dd02621f30e90258501780c6e9e5a506b6c2  release/kernels/predmerge.oracle.jsonl
883a0805a118cdbc1d864996bceb307a6632308015ba4cfe0f0448ea17fca0ee  release/kernels/predmerge.sv-hosted.log
e2620c4fc5198996be3e998ecf549d64ca4e36c11341ae08b38556776ceab406  release/kernels/predspill.by_instr.json.gz
057234a7bef1a9fdfdfbcf0db8c04615cb3956ad49de1b673c48b8fd883097eb  release/kernels/predspill.by_unit.json.gz
ca32bc1db9cbaa53031c5f247903728aec2937a18952a3ba533c9f9d7adb1f1e  release/kernels/predspill.ccvtrace
c89ce645354fbef3c597846fe1181cc9ece8b1f5cd23575b78b917600ea50bc6  release/kernels/predspill.log
282ab9de66865a1b513e4e53f6c48f838b25191a8107ea454bc202c574e35bcc  release/kernels/predspill.oracle.jsonl
85ae007005ebf3fa47a41d15dc157e1249fdf1df3923ee31405ffed9a64b3165  release/kernels/predspill.sv-hosted.log
c93f62b1fc9c00eca906224324beef2e65cba4c3398426929f2ff7f7077c20fb  release/kernels/predswap.by_instr.json.gz
344be3a24ca51805070e383479719c942e3b6a86e71781e796434cadfd0a786d  release/kernels/predswap.by_unit.json.gz
7e942cc0136fafdc8d51e5efd755e6e765e25bc8d63aae227fc07ab366aeb664  release/kernels/predswap.ccvtrace.gz
c63e0c1847b675f20224c77205fb308c9413423c3c4ad3521068e91e481d3dc0  release/kernels/predswap.log
268973fbcf8c00c3a13c271d5d08306d16899b2d4152a1cbce50f53fbb669e42  release/kernels/predswap.oracle.jsonl
775fda3693ec9181c0db5c1dc137205e1e4201ee94fc6df12a1b5bd9581f34bc  release/kernels/predswap.sv-hosted.log
c5f298bc74b7d13e1db551113864d1599cff7ff48f23d256cdd62915dbd88f82  release/kernels/privwin.by_instr.json.gz
719b0a026a96fdbb1cdf7a338eff4c16ed058d2081111181483d00283e8ff319  release/kernels/privwin.by_unit.json.gz
b7cbdeede1d03636e88e7ab2940593ddad0ae74ddbf57d1144249cd7973dbb2d  release/kernels/privwin.ccvtrace.gz
3e5147682111dbec4279af3b50b848f89084b1a5dcc4c1c7405b3545a570268d  release/kernels/privwin.log
59cf1cd0f426d6d51359fe30956f329d533d217b412bb4c51ea024b7411c85a5  release/kernels/privwin.oracle.jsonl
cf4d0e3c910a132ce76f009622aa56422b47b68294f1eb690c3c1b3dc00fa7d6  release/kernels/privwin.sv-hosted.log
91d2a839955be28bd633762b3b2b249e0d81cf694ca9569a36c01180fcb01086  release/kernels/provswap.by_instr.json.gz
5df889bca3f1e9abc52049edb1a6fe1e58a3db913a634a3c94759d87cead60b1  release/kernels/provswap.by_unit.json.gz
d0eeae366652a00920db87ca3cc4e8c711c61ec7f2139a85dd7fcdd677cff12a  release/kernels/provswap.ccvtrace.gz
aad08cea1d76c6791f9f89104d2690fe4d4bb6cf618e7243594cd15042452b16  release/kernels/provswap.log
2af252524de533d7e9cbdc2dc97d3dcd36007de62448703ce3e55fbbe9323da8  release/kernels/provswap.oracle.jsonl
83f7c9ad7c28b7d7fceb3d26ba1187fda683767f19879369510f99d6ece6d186  release/kernels/provswap.sv-hosted.log
52fcc549fe7c6d5b3d7f9dcfd11d1cb219641a4760beab7b14e6d77f428e4b74  release/kernels/retmiss.by_instr.json.gz
ecc01e09259789fe935b7d05edd718e6cb10f0b6daaec95e9752eccf2b92b03b  release/kernels/retmiss.by_unit.json.gz
17ee7e0ae8d6588259b394e963a480d67444a9357c0bbadd3686ee2cbec9428e  release/kernels/retmiss.ccvtrace
8d80102264770e9e75e0d707e660155508f563c16e786958809bfd1dd5936d0b  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
38d1d59deecaa1db70f5a8e7290dbbe90f5ee1699adadaf1edcfd509ae013265  release/kernels/retmiss.sv-hosted.log
d58149ccea6d6261659bce72c6285af14e13037fecffa4c856dc982f625eab9b  release/kernels/roconst.by_instr.json
59cb58f793809e8f9d697d319d0c00380b7d1c8362822b701a6c529639e726d9  release/kernels/roconst.by_unit.json
6cb725b09b05317a6fcc761ca5fa9ce195b8ca18ffb23872573525316e0d5a5d  release/kernels/roconst.ccvtrace
adabc1f5948f60dc8ce523462290af95f45be9b12a1c0c72f44e312deb45e798  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
f058b7a373a2923d302e00cbd705f2b14f8d4686aec2d9af522870c950cd06c7  release/kernels/roconst.sv-hosted.log
08a468c4151640f1bbe4a8b18146905615f0e9bc158d99b5e2e9ff1e76574048  release/kernels/rogated.by_instr.json
fbfae3c5ddf8be5c03924d5ffcba16118a51ce2ddbfcde24cd3c1759a1200d3a  release/kernels/rogated.by_unit.json.gz
1e5d0caceabbed4b991ae87209f0ff427a92c6bed83cd3309b33a4643556bab9  release/kernels/rogated.ccvtrace
4acdfc672dd8eb439905790ce5199a3bde0bf608ebe596f6c7b775df6aff735b  release/kernels/rogated.log
365aec1aa6a3381a37b326531b56ee246af619ff97fb9647aec696ae5952f520  release/kernels/rogated.oracle.jsonl
c16b55854ae6e72c953d46a9073e2b0cc2df875b5f29db846be1f3310d731d84  release/kernels/rogated.sv-hosted.log
4ac65651dc416c7e81ba28e1db3284127a16b671c598f4855f67ad917747e1e1  release/kernels/rokill.by_instr.json.gz
2e3edb804f33b55ade651e3e5dd6ec7121373f4fa4964c1e19c053ab9a99d6e5  release/kernels/rokill.by_unit.json.gz
ae3c2acc0c2e2000a1e44d0748b8342f4e6181941d8b0c20ec49644c2fcf453d  release/kernels/rokill.ccvtrace
d3f4a52630f158f605462c99a99cde21c244550248c0078549448683a049adb6  release/kernels/rokill.log
cd9755afb60af5956aef8b8bbbd89bcad40980c4c34dfc0e585a078b0e4c5a1e  release/kernels/rokill.oracle.jsonl
1c5e132f23d1b5aa73108ccf58dca12aec6ba27e421f8605588ba7bc24a79c20  release/kernels/rokill.sv-hosted.log
b3e468b5a511a8e1771b5ae11bc50afe4cf1a23c884af22b5c76c9f6fe34b09e  release/kernels/rokilllane.by_instr.json.gz
39c8a21b7b02c1294ce6cb12be3b1225f2717f4104f289c844a2ffe29b5fdb88  release/kernels/rokilllane.by_unit.json.gz
3b0bbbed720d5e602ca6786a80b2df0fc634956f5e7327dd667ef6b032ecf5ab  release/kernels/rokilllane.ccvtrace.gz
1f2a9e21b0fab90aa0348702776b2dbed370a3a4709bbc5d9e8a2e81e0ef174b  release/kernels/rokilllane.log
0f5b123f2cb79edc6cb6d524df96b7e0255959042f6db9de061feb7255acbd9c  release/kernels/rokilllane.oracle.jsonl
3a0998dff629a846abf25b182bcbf1dc5b900f4cd6c96d14e52628e2c6806d5f  release/kernels/rokilllane.sv-hosted.log
349fc7b37b52b80d74861ceec1943a46458777ed7c0f9163c21c48dd3d90c2ed  release/kernels/rolaunch.by_instr.json
a95ccbd0b484f09122c2f2e30909d5e08416a36f326dfe6196fcb7b1ecc0cfba  release/kernels/rolaunch.by_unit.json
dcc8eb3df2cac329beb6ba6593794ba38185f5b72089a8c7e3c734424267166c  release/kernels/rolaunch.ccvtrace
c98ab14d6b6267679102f8703ac0bea5c3d112b05a96e629f063b41f994a78ae  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
8693abc8bccd178d31d49cba077378f69bd63fecab88b10e433608b89093d1eb  release/kernels/rolaunch.sv-hosted.log
d58149ccea6d6261659bce72c6285af14e13037fecffa4c856dc982f625eab9b  release/kernels/rolimit.by_instr.json
cf7ca91a312c6c194230e327c21c080be19ec2796661cfff259bd5fbaf8a6e2a  release/kernels/rolimit.by_unit.json
c580a0f3f41a6281faa14c85b552f19bbc559f9ce2dbfee3cfe276db20b93b12  release/kernels/rolimit.ccvtrace
e69ea458dfe4c86417217c9f14309fec1d6c54f578433cb2fa6dc15d982284dc  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
11998dbc538b0e0ea771198b0570085b76667c23105ada6a9033beabc0201f12  release/kernels/rolimit.sv-hosted.log
b60c4098c2ebc8fd75fc883210a71c7940755eb21370bb660cd863d6349d8f26  release/kernels/roload.by_instr.json.gz
051bc0f3baadc558d773cfe79445ac9c70d134abad6caeee82caf2b4f5229e42  release/kernels/roload.by_unit.json.gz
0ac6cc9d21651cc46d3f83f7f99396f8f2d774a24b9e9c16e6dec4356b9fc19e  release/kernels/roload.ccvtrace
baaa940c1ef4af1b14f90b330c5549a91db86d25cc669f8d5e06595953856a74  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
66d9e59db6cae6c7a4203588c59fde4945042047f0c02c0886bc122024c8e218  release/kernels/roload.sv-hosted.log
dd3d8b40016201e0395c364aa4e4b8e545ee741dcd1f98754b87e095351fd1b3  release/kernels/rope.by_instr.json.gz
5828d63622499bfc441791a6c4cbd77925e0e27d813eea10522be4d467ffd3af  release/kernels/rope.by_unit.json.gz
d4a7d7bbbe55f3e12ffd517cb692f2b0586d7da94051994ab2c682cc80ca2b75  release/kernels/rope.ccvtrace.gz
2d59667c16ecafe3a0bb4f9bf698edb08d02ce2fe6f4e7a43c3c70d05956c5b2  release/kernels/rope.log
fd37117c0d7db52680f58175fb2d4ed757fed09b6313dce0df75e481381a74e4  release/kernels/rope.oracle.jsonl
b5e8c5cbfcd7a6d39f918e90726ec24b9baf249bcec4a74d9139479df092aca2  release/kernels/rope.sv-hosted.log
ab0a25c8af7d37978b24ccaba377300afe566a2c97797021d3362d2059b3882e  release/kernels/ropediv.by_instr.json.gz
9f6a2be9907e6ef694e6574e296f1f4ce8d8b782c00df1962ce939d5b838260f  release/kernels/ropediv.by_unit.json.gz
dabedec20adcafe1d484b5dc1bb572e0ed812b755f1472c322d8897b75421e7e  release/kernels/ropediv.ccvtrace.gz
abc2ef0e28415f143957ef0c1644f00ad882f443e87ce49be9fe75bf8edaf11b  release/kernels/ropediv.log
9e08555a01962947245e28a40ea066a625505370dad7945a4433a5ed893b9f03  release/kernels/ropediv.oracle.jsonl
f7a2f0c1f82947ab6bd67e2edee096aad8f54d940ad90503221b4939cbe19e37  release/kernels/ropediv.sv-hosted.log
2b61c732dffad57f55aada7f404d84408bb5dd80675fe20a071f1c2514d89ad6  release/kernels/sel.by_instr.json.gz
0cb95ae3f975e3d04ad288d0fc31de2ee3f7cc961d65e9a0acfbe6864905e789  release/kernels/sel.by_unit.json.gz
8377c46a6e7afe01e78b68174f8cbe393c4edce993cd4fb3cd512c5a708096e5  release/kernels/sel.ccvtrace
a67af4a7cb8470a229f571f0ca370e279bca5635d4b2b218036ca361fffba03e  release/kernels/sel.log
8d76bd14cc86b3e6fc5ff338e0a63e58014c961bd71bb08407792d5151d0e41a  release/kernels/sel.oracle.jsonl
953742006d26009c4e04b02f077ee8d228c8cca9b35c2ac99799d1be89d61ae0  release/kernels/sel.sv-hosted.log
6cc9f30a1ee2b4929ae32c0ae16f518a3f8822c10af4e4585c6e41469beb0c5e  release/kernels/sized.by_instr.json.gz
180df88d5e9367bf48117fb8d21ef064c795e13d28b20148366d4fe7b9dd192a  release/kernels/sized.by_unit.json.gz
8b42e8e774de1c2eee6ffecff51db75b9fc9a63fa8c0eb1501c861e5134d1f56  release/kernels/sized.ccvtrace
869668776f1e87db628223dc7323974f54d939fa4fc70fc10dd38c5d747c4370  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
6a50d31496d3be608bbe055c5adc1340e950090486443de30312b0491a5e6bea  release/kernels/sized.sv-hosted.log
816536ed2ef412c39273914abea8214d0274824a53048f5b97914272c7468720  release/kernels/slotform.by_instr.json.gz
c2054dfcf9c0c2d98184c06ad174057760029d7ced746fd6f6de0e3870963ba4  release/kernels/slotform.by_unit.json.gz
f3de3482657639cd3a9f094edd6e4b2fa7de7a02ee998c1220b28525f9ac2fda  release/kernels/slotform.ccvtrace
ba0bac440d73c4a83dfdc5cd456982ee1864212c672a916ab8b916bb9c55a060  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
afd1dddb4667e0be3f44b753a1ba121107c3f5c1785a9fa18893c612637429f6  release/kernels/slotform.sv-hosted.log
17ea8837e4a8c1b7fc6de5919b1335c3bd43a2193007c56985e1fa98d8968f87  release/kernels/spinwait.by_instr.json.gz
29d1133bdb7d63964a386a92def6223a23cbaf9100f064b9b735a9e4c21e5545  release/kernels/spinwait.by_unit.json.gz
068185ca0b3091d1759ab7083195f56c923092de7d86f944cec102842430e381  release/kernels/spinwait.ccvtrace.gz
e2405761f5cd19f13279bb751d493ec7543bf6d9aac176a5004a034f8bdf6004  release/kernels/spinwait.log
a4e8c1343631f7c450b509f3c79a6434e7d25fef5196b72f0d8289c9915b70cd  release/kernels/spinwait.oracle.jsonl
03ee1b21883840e911419dfa6dbf1176b92569b3dc600a282cd24dc32f384759  release/kernels/spinwait.sv-hosted.log
5cbce747976cff0ba0a2e346a8be1de1e1155baff0397da4a8ff88c5745341a4  release/kernels/spmbank.by_instr.json.gz
865ad9b5e82b4203416470082f7ad2afffffc6e0797d0121b0dda310dad4d96c  release/kernels/spmbank.by_unit.json.gz
eda26d2ed16219fcff8a7729f8f1172e482c6acb3b2a1a2a3803924ae3d4fa10  release/kernels/spmbank.ccvtrace
50c71473bd7e4aaaf71808e3508dffcd2f4f4245966b15da396165b10e63ad5b  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
90073c80af0bb7cebc858611834d253cccd29edb85c468be81f176ea1766b3fd  release/kernels/spmbank.sv-hosted.log
06ab6f8c9d842de3f2427e768ee149ef84b1586c5ebad3a7f56d7d04be7d6465  release/kernels/spmlast.by_instr.json.gz
f719831f81a02bc9d550adfa85ff042d44013fe27b6d9fe15157ef3c87d4d01e  release/kernels/spmlast.by_unit.json.gz
97c40e4e940d8f8841b2e59acd38e6f04ee271912e517a4cec8a402aee430751  release/kernels/spmlast.ccvtrace
731500d40aa04b6725b01e24023b688986ddb5a2204949b89413fc9821cf5f11  release/kernels/spmlast.log
058bd26df96d7abac4295d031ab57caba454dd288a7dc17e70f3a95259914bff  release/kernels/spmlast.oracle.jsonl
b1198821104435827bf858a12713338536f4ba2dee8b5c9a8e2f30c0a572eb79  release/kernels/spmlast.sv-hosted.log
e76c6be60d73061fc783562cb116d91e5c4a31c55ea499ef6dc021b95a92bbd9  release/kernels/spmrmw.by_instr.json.gz
9db80536b452f0db2eafe534a3824ea0205490f557a40907a3859e1140ff4c87  release/kernels/spmrmw.by_unit.json.gz
bff6ac79e4ba1166b4bf0731bf1bb16deefa7cec90bd4ade6b2029ae17e72a92  release/kernels/spmrmw.ccvtrace
5a9ee5db907dbae47acbfa04e39776ae1ebed29ac7894f7f19d87e61d202a7d8  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
553657ae1a5106632bc383577955a3e493452d1efcf47731a639c50e25d2e161  release/kernels/spmrmw.sv-hosted.log
0ed37dbcf68b7b6bba9ab0e4c92e397df372e55f3a832d3a12e4051421c4da8a  release/kernels/srd.by_instr.json.gz
d1626775e0b7e8d9731ce9687f720fb71d4e2447e0b143aa9aa482ae85fb15ea  release/kernels/srd.by_unit.json.gz
39cbbd4652f8456664bc48352def35cffc7b5df3964ce6a245068291c128fb33  release/kernels/srd.ccvtrace
e5af36b56eaf089195b0b8a1a3f86f3e93cd863972d008e1eb538c563176c20d  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
c4325a1735ae61ea0a1e5878ce11d090c8b287a3efd6b483f4a92f3fa1937207  release/kernels/srd.sv-hosted.log
7f86c2acee1dd46ce91be384295cc441d9bd0a158093c17fe62e5bcefa77cf52  release/kernels/stall.by_instr.json.gz
ddcd8787b2e2c036423195c66bc441db72f3aad834f944ec4f61e6744df76dcf  release/kernels/stall.by_unit.json.gz
6aa564009ca155a3d60082e91bf1eb85a5d3bf5a626eaad666972dade0afbdaa  release/kernels/stall.ccvtrace.gz
e6e753d1c5e727e7415fd6ede41028ffe2f43f49a28d47960cd18e4495cafbdd  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
07c2fcf94374d5847f0355591f20c18e95d75d002ceb1271cd0a550c203326a0  release/kernels/stall.sv-hosted.log
dc99b2650425e632eb1bb123564c78639ea1489d4a8b7c7bbbd5d52db8a2586a  release/kernels/stream.by_instr.json.gz
37d66e6d41afdc666da47382c203262d1e1cc5421bdd026323b6bc5001c32fad  release/kernels/stream.by_unit.json.gz
f42d76483e2ca917d7f17a73b99cedb10b147d7f4dfe7364b04059d8a89746ca  release/kernels/stream.ccvtrace.gz
550ea7ce6ab46499927e0f82d0a04fb2669c907f4b3ad34b357038c7646bba3e  release/kernels/stream.log
31af2c4e900cc0df12c369f823ae480de720af6db472cfb287b2a361813e73b0  release/kernels/stream.oracle.jsonl
8678df2757ef089016ad82959b847e70dd0d7f991b470e542409d42902fc7089  release/kernels/stream.sv-hosted.log
44ba4b690295459bd54b598a38c0f4e3ca1171d4984c2bdd38ff930f828a1c5e  release/kernels/swap.by_instr.json.gz
1b2333c40e59b2d7c1271544e6fa6960081ca702112cb8de863bc25149f7c1b6  release/kernels/swap.by_unit.json.gz
18af65f0ee86a4807fdd0f6ac4a3809577717d10a0a4c8e3b4fb5379a658f170  release/kernels/swap.ccvtrace.gz
7fcd55c69de3fac8ce0be43347b9d7bb72d540badec4288b121aecb8e9fc81a2  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
29359f2686abace2080f87c6f42d55dc9a3aaa759437a07bbb6af5fa96646c3d  release/kernels/swap.sv-hosted.log
9f50ec338ee7d02978cb6433d9814ddf0d224a035878169b3f6ca7103e4ee478  release/kernels/transp4.by_instr.json.gz
f8bb58ab07772c3a7806155e0ca7b2b216b61ea99ea7d67cd8ea20c1892baea8  release/kernels/transp4.by_unit.json.gz
d48813af933d92caecac00b30dd25eab17d86560a2a3dfc6a249b07cbd343c29  release/kernels/transp4.ccvtrace.gz
f19518c871c2972496d483f5e210ef5e41cf15025c331ce2d368533cdc9e592e  release/kernels/transp4.log
58caf35f540e60980ffbaf3aff4d563a22d5ac1996bb9e1e1c3ed31b2182e4e2  release/kernels/transp4.oracle.jsonl
9ede3b0655f708b5a0043c9546fcba3b2048aa9a222382cf32203a432e811233  release/kernels/transp4.sv-hosted.log
6292b535b5d29b988e90b529f83c572acc3542328c89499530e554605ce83dbd  release/kernels/unal.by_instr.json.gz
8c2c5dabded331dde3253b5e54da11d370be316e1152710e9fb1f35f16b40d97  release/kernels/unal.by_unit.json.gz
c7a3b9f286e380e207582e2483248ff68925023fc800785e7c96258d71c4a247  release/kernels/unal.ccvtrace
10996310f0f67d1e80602acff416526a910bd8c463e414d68330d42a0a2d9081  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
468f24ad464cd1e0663f655b2aa73f2b37fecd04f99045a971be921086345e1f  release/kernels/unal.sv-hosted.log
b7d4af6f8d55de89c99c305061eb3256f239bb39d2cdd02639ea30d80da0bdff  release/kernels/vadd.by_instr.json.gz
7c5a5f73a35c94a771ccccf78659337ac97c65d7e11fc1efb687b5c2c43aaa62  release/kernels/vadd.by_unit.json.gz
71482afab14e228f0554156012b7b478b7c6478030c093f83b2a9d60c510dba6  release/kernels/vadd.ccvtrace
2bceae9198e5d734eecc4d6cafcf3342eeccf7a0250c082aeb700228464324de  release/kernels/vadd.log
b67b9b431fe032c9ed092afec7d67e4d86efb96acde6774d34c417b6afbf5cb0  release/kernels/vadd.oracle.jsonl
fce689b0c4ffffad420676a60f17fd2049ece1b02a52ce25cc3372da4360c2a7  release/kernels/vadd.sv-hosted.log
ab1b1641479954a7e54399b98e09ffc7c1fa976d8133ba4e4ac092ff4f0ef3be  release/kernels/vadd4.by_instr.json.gz
0677d44a3419fe066f29add3304cc0ab5f66de7f6334892204205b63783c0b4f  release/kernels/vadd4.by_unit.json.gz
94ebaabe94103b893074dde45df38e119962dccab1e16e7b644fd54282422bab  release/kernels/vadd4.ccvtrace.gz
f83ae562198c375f9decca812279cc996d1e6b6443bbe7d340b4c7cf4647c9f6  release/kernels/vadd4.log
73cdf830d3be4018e9d8c7312116a23ceca29bc2927a45d2ce7a7a84f924c021  release/kernels/vadd4.oracle.jsonl
51e14a5fc4931473fd1e1bf5c38b86488bdfc8584f465d4950199bc7d9df86f4  release/kernels/vadd4.sv-hosted.log
f541a985dde5d56d18b82215825971f5ace4cbed84a7c441c35f378b8e4f77b6  release/kernels/vadd6.by_instr.json.gz
08c65045baed53a9a8ba1df994eb586adddf5038d3fc84d5f740848610a04c22  release/kernels/vadd6.by_unit.json.gz
8bfa7f522be6626d2cb5518d717ca0ea67c872dbfe963d4fcc2e8743718d9791  release/kernels/vadd6.ccvtrace.gz
6aa7fe576d0d08d07ab1f116b6370422ad38a2ccc466449a3811fc349fdd1d5b  release/kernels/vadd6.log
64e7c524d291900dc9d184ffbd28250dea9d7bea0b08879d2da5afd08d8a4a8c  release/kernels/vadd6.oracle.jsonl
19581e6b6b6b96ce56d4e9da261157f26521f5f1b689a7ba68de7b2700e668c8  release/kernels/vadd6.sv-hosted.log
88f0ea3d2f0b3d8f30d026566063132a2f0c8b4f2e58fc9831e10bc556199a00  release/kernels/vaddslow.by_instr.json.gz
1a0f41afaa94317d62691f0af8ceded1537bdf0b02a13ba6863557a279626bf0  release/kernels/vaddslow.by_unit.json.gz
2df9b0dcaf952073801d865a08ee81a9cd309f328416a0b569ed88a8f5bb5761  release/kernels/vaddslow.ccvtrace
5140e237b82669ac4210724e1a865266fb97e84efd39e07784a5b63a72b9be3f  release/kernels/vaddslow.log
b2f1c0dd58ee467148527b435eeb60f7f4608395d76a594b56c0c4170fb39b47  release/kernels/vaddslow.oracle.jsonl
90a15ffa1314e4caeb1774f30f285687a3353023eb6786b77508265a5ca63df8  release/kernels/vaddslow.sv-hosted.log
03bc44c48d805b7f5764e1e98a113f49aa5f310540b28ad6ba0721ce1cc9cd65  release/kernels/wait.by_instr.json.gz
4b66fcd0cfa93cae668528c2c213b086916468d52e36f6521c384f96ba92d828  release/kernels/wait.by_unit.json.gz
d1a91e37d844a768f422ab5ae368cb33def20e61fa665cddd9993e67a579b96e  release/kernels/wait.ccvtrace
d14cf8b631aedf81e5a5a018b89599fa6a8254119f835a334f12a1970232109b  release/kernels/wait.log
3fb4eb45b20459da49a7b61badd9736ad5c948a186faa6a4413e33b9b3c781d5  release/kernels/wait.oracle.jsonl
c60d64ab819c4a8a43fd0f925d665d4229ee259c44ab6b4512837070b99c0f09  release/kernels/wait.sv-hosted.log
ff16ba6ab96e0a89a7e046e5e3a6872197feed5d14c02ecb438c891a7c121466  release/kernels/waypred.by_instr.json.gz
d20d5f1af5cb82bd51281c6a6a3ce8b57780a7a4683125f926cd258d5008894c  release/kernels/waypred.by_unit.json.gz
3ca6a5aadc03a8919041381dff5618af0a07e9d9fb01edd7b934fe4ed737eafc  release/kernels/waypred.ccvtrace
6300c7d137d4bb1d5f52de429af227c06738c30bd9d2f6afd602dd82d5d8be1d  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
a1a528a22974ccd64008573abcb2f50ecce678da5f9ed989a39beb2b7c351e94  release/kernels/waypred.sv-hosted.log
77bf874577e1f2145014ebf61d1c1ee01ac87714e56b91ef6c0c330cd2aa49f4  release/kernels/winbank.by_instr.json.gz
6df02bb45d954626f5cef7a181b2677ae5e3cc2dec9d5622b68997c8d71d9436  release/kernels/winbank.by_unit.json.gz
57b8d01c53d34ee31debd5ddf76dd612d8cdaedbc6dbb260cd38825425e47f78  release/kernels/winbank.ccvtrace
f726dff144719d4bb565ec6735d966f9b04a5f2390b54e4f3f30bba2d58daf97  release/kernels/winbank.log
1600732a337fda0f06a256df8e47a32dfc9319899010c6ad185483fb09ee309e  release/kernels/winbank.oracle.jsonl
423e3fa1f7ceb8d8752de586b42b757489930e3e693ad2ed81fa6cdcab4cc25f  release/kernels/winbank.sv-hosted.log
6b8923f5102e0bde43bd0ea92d72b6da34df68798696e161e5675a904e16c565  release/verify.log
8e9fe337d148c87988221bc367f18c87982f18a3aec8018ce33a2694cbcea9e4  release/wiring.txt
```
