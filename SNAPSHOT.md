# Snapshot snapshot-2026-12-05-e3c927a

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-b38c7f66-le34d0` at `e3c927a556b5836bf121cbb2a6016037cd51be49`, and this branch is rebuilt from source by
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
| Source | `ccr-b38c7f66-le34d0` @ `e3c927a556b5836bf121cbb2a6016037cd51be49` |
| Built | 2026-12-05 (UTC) |
| Gate | `tools/verify.sh`: RESUMED PASS (28 of 29 sections carried over from an earlier run of this commit and tree) |
| Compiler snapshot | custom-cuda-complier `release` @ `6536de5f5d05ad97251228529564839c19c15a30` (source `73adccc2c849f1b84098815f3e260eb6df5dc247`) |
| Verilator | Verilator 5.052 2026-09-05 rev v5.052 |
| Icarus | Icarus Verilog version 12.0 (stable) () |
| Yosys | Yosys 0.33 (git sha1 2584903a060) |

## Kernels

| Kernel | Result |
|---|---|
| `addrhigh` | `name=addrhigh finished=1 cycles=1258 from_fetch=186 retired=5 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/67 violations=0` |
| `addrlimit` | `name=addrlimit finished=1 cycles=1231 from_fetch=159 retired=5 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/67 violations=0` |
| `addrneg` | `name=addrneg finished=1 cycles=1256 from_fetch=184 retired=1 issue_groups=2 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/67 violations=0` |
| `atom` | `name=atom finished=1 cycles=9773 from_fetch=8701 retired=29 issue_groups=29 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/67 violations=0` |
| `atomf` | `name=atomf finished=1 cycles=5812 from_fetch=4740 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/67 violations=0` |
| `atomkill` | `name=atomkill finished=1 cycles=12526 from_fetch=11454 retired=1652 issue_groups=1652 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=52/67 violations=0` |
| `borrow` | `name=borrow finished=1 cycles=1272 from_fetch=200 retired=7 issue_groups=7 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/67 violations=0` |
| `brs` | `name=brs finished=1 cycles=1272 from_fetch=200 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/67 violations=0` |
| `byp` | `name=byp finished=1 cycles=1302 from_fetch=230 retired=14 issue_groups=14 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/67 violations=0` |
| `callret` | `name=callret finished=1 cycles=1428 from_fetch=356 retired=40 issue_groups=40 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=37/67 violations=0` |
| `cas` | `name=cas finished=1 cycles=8013 from_fetch=6941 retired=56 issue_groups=56 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/67 violations=0` |
| `chains` | `name=chains finished=1 cycles=1269 from_fetch=197 retired=29 issue_groups=29 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/67 violations=0` |
| `coll` | `name=coll finished=1 cycles=1251 from_fetch=179 retired=24 issue_groups=24 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/67 violations=0` |
| `div` | `name=div finished=1 cycles=2151 from_fetch=1079 retired=144 issue_groups=144 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/67 violations=0` |
| `divchw` | `name=divchw finished=1 cycles=1286 from_fetch=214 retired=5 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=28/67 violations=0` |
| `divtail` | `name=divtail finished=1 cycles=1815 from_fetch=743 retired=96 issue_groups=96 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/67 violations=0` |
| `divtail2` | `name=divtail2 finished=1 cycles=2691 from_fetch=1619 retired=366 issue_groups=366 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/67 violations=0` |
| `fence` | `name=fence finished=1 cycles=1256 from_fetch=184 retired=7 issue_groups=7 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=37/67 violations=0` |
| `gather` | `name=gather finished=1 cycles=1361 from_fetch=289 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/67 violations=0` |
| `hit` | `name=hit finished=1 cycles=1412 from_fetch=340 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/67 violations=0` |
| `lanectx` | `name=lanectx finished=1 cycles=1238 from_fetch=166 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/67 violations=0` |
| `lanectx2` | `name=lanectx2 finished=1 cycles=1365 from_fetch=293 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/67 violations=0` |
| `late` | `name=late finished=1 cycles=1362 from_fetch=290 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/67 violations=0` |
| `ldpar` | `name=ldpar finished=1 cycles=1347 from_fetch=275 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/67 violations=0` |
| `lnorm1` | `name=lnorm1 finished=1 cycles=3867 from_fetch=2795 retired=526 issue_groups=526 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=44/67 violations=0` |
| `localsp` | `name=localsp finished=1 cycles=1508 from_fetch=436 retired=40 issue_groups=40 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/67 violations=0` |
| `loop` | `name=loop finished=1 cycles=4015 from_fetch=2943 retired=407 issue_groups=407 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/67 violations=0` |
| `merge` | `name=merge finished=1 cycles=1244 from_fetch=172 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/67 violations=0` |
| `missrun` | `name=missrun finished=1 cycles=1305 from_fetch=233 retired=28 issue_groups=28 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/67 violations=0` |
| `mload` | `name=mload finished=1 cycles=1295 from_fetch=223 retired=11 issue_groups=11 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/67 violations=0` |
| `mlp` | `name=mlp finished=1 cycles=1310 from_fetch=238 retired=21 issue_groups=21 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/67 violations=0` |
| `mwmiss` | `name=mwmiss finished=1 cycles=1690 from_fetch=618 retired=88 issue_groups=88 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/67 violations=0` |
| `narrowadd` | `name=narrowadd finished=1 cycles=1419 from_fetch=347 retired=21 issue_groups=21 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/67 violations=0` |
| `pgcross` | `name=pgcross finished=1 cycles=1355 from_fetch=283 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/67 violations=0` |
| `pguard` | `name=pguard finished=1 cycles=1255 from_fetch=183 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/67 violations=0` |
| `plog` | `name=plog finished=1 cycles=1244 from_fetch=172 retired=11 issue_groups=11 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/67 violations=0` |
| `pmovdiv` | `name=pmovdiv finished=1 cycles=1277 from_fetch=205 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=28/67 violations=0` |
| `predkill` | `name=predkill finished=1 cycles=2389 from_fetch=1317 retired=23 issue_groups=24 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/67 violations=0` |
| `predlane` | `name=predlane finished=1 cycles=1969 from_fetch=897 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/67 violations=0` |
| `predmerge` | `name=predmerge finished=1 cycles=1981 from_fetch=909 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/67 violations=0` |
| `predspill` | `name=predspill finished=1 cycles=2135 from_fetch=1063 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/67 violations=0` |
| `predswap` | `name=predswap finished=1 cycles=2359 from_fetch=1287 retired=46 issue_groups=46 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/67 violations=0` |
| `privwin` | `name=privwin finished=1 cycles=1331 from_fetch=259 retired=52 issue_groups=52 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/67 violations=0` |
| `provswap` | `name=provswap finished=1 cycles=3276 from_fetch=2204 retired=978 issue_groups=978 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=53/67 violations=0` |
| `retmiss` | `name=retmiss finished=1 cycles=1358 from_fetch=286 retired=19 issue_groups=19 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/67 violations=0` |
| `roconst` | `name=roconst finished=1 cycles=1251 from_fetch=179 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/67 violations=0` |
| `rogated` | `name=rogated finished=1 cycles=1271 from_fetch=199 retired=7 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/67 violations=0` |
| `rokill` | `name=rokill finished=1 cycles=1664 from_fetch=592 retired=41 issue_groups=4536 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=33/67 violations=0` |
| `rokilllane` | `name=rokilllane finished=1 cycles=2776 from_fetch=1704 retired=924 issue_groups=10674 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=33/67 violations=0` |
| `rolaunch` | `name=rolaunch finished=1 cycles=1249 from_fetch=177 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=30/67 violations=0` |
| `rolimit` | `name=rolimit finished=1 cycles=1251 from_fetch=179 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/67 violations=0` |
| `roload` | `name=roload finished=1 cycles=1288 from_fetch=216 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/67 violations=0` |
| `rope` | `name=rope finished=1 cycles=2020 from_fetch=948 retired=354 issue_groups=354 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/67 violations=0` |
| `ropediv` | `name=ropediv finished=1 cycles=2221 from_fetch=1149 retired=203 issue_groups=203 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/67 violations=0` |
| `sel` | `name=sel finished=1 cycles=1245 from_fetch=173 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/67 violations=0` |
| `sized` | `name=sized finished=1 cycles=2159 from_fetch=1087 retired=25 issue_groups=25 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/67 violations=0` |
| `slotform` | `name=slotform finished=1 cycles=1585 from_fetch=513 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/67 violations=0` |
| `spinwait` | `name=spinwait finished=1 cycles=3221 from_fetch=2149 retired=211 issue_groups=211 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/67 violations=0` |
| `spmbank` | `name=spmbank finished=1 cycles=1359 from_fetch=287 retired=13 issue_groups=13 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/67 violations=0` |
| `spmlast` | `name=spmlast finished=1 cycles=1377 from_fetch=305 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/67 violations=0` |
| `spmrmw` | `name=spmrmw finished=1 cycles=1329 from_fetch=257 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/67 violations=0` |
| `srd` | `name=srd finished=1 cycles=1238 from_fetch=166 retired=6 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/67 violations=0` |
| `stall` | `name=stall finished=1 cycles=1743 from_fetch=671 retired=116 issue_groups=116 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/67 violations=0` |
| `stream` | `name=stream finished=1 cycles=4339 from_fetch=3267 retired=1776 issue_groups=1776 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=53/67 violations=0` |
| `swap` | `name=swap finished=1 cycles=1999 from_fetch=927 retired=174 issue_groups=174 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=52/67 violations=0` |
| `transp4` | `name=transp4 finished=1 cycles=2395 from_fetch=1323 retired=976 issue_groups=976 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=44/67 violations=0` |
| `unal` | `name=unal finished=1 cycles=1294 from_fetch=222 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/67 violations=0` |
| `vadd` | `name=vadd finished=1 cycles=1351 from_fetch=279 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/67 violations=0` |
| `vadd4` | `name=vadd4 finished=1 cycles=1735 from_fetch=663 retired=68 issue_groups=68 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/67 violations=0` |
| `vadd6` | `name=vadd6 finished=1 cycles=1991 from_fetch=919 retired=102 issue_groups=102 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/67 violations=0` |
| `vaddslow` | `name=vaddslow finished=1 cycles=1726 from_fetch=654 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/67 violations=0` |
| `waypred` | `name=waypred finished=1 cycles=1414 from_fetch=342 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/67 violations=0` |

## Manifest of release/

```
b7e50543d462f0a94fc55f3214508754a1b3472f4ceba9c8e6d31ff3abec4f55  release/kernels/addrhigh.by_instr.json.gz
bcd9f95b1e59d4acb94b3200c349521de4a8a4fb3b0093f57ab28db7fffe873d  release/kernels/addrhigh.by_unit.json.gz
2b7d20161f7416f227cc7d2c2c910ae274b7e2cf28363cee344c0e897c5b751f  release/kernels/addrhigh.ccvtrace
ad0c2f27fd59ad8313f54713d033dc767681b5958b2b331006887677e3851109  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
37781271ab7c025cbdd5c39e38c0c3b0a414a230f0eebf9269e941903abaf261  release/kernels/addrhigh.sv-hosted.log
709046b9c053cc974ed05cd6bceceea48589366efe6e64d276104ceca035c444  release/kernels/addrlimit.by_instr.json
814190bcd9c085230849536212c58713723600baf6d94cb4a87a3d5bb4f1e792  release/kernels/addrlimit.by_unit.json
2a0c1083824aea9ebb2bad63d8cff02ea20e29d71708251fbadb5f1d98b685da  release/kernels/addrlimit.ccvtrace
b049bdbd2c40dfc85ef76e0f80042e55ec9d636e209a3e2bd6dd5c678d5d0c43  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
9b38bde0146920f84f0e1d020bc0db4da63cf7ebf28a2f37ae270e1d47733cc9  release/kernels/addrlimit.sv-hosted.log
649e676e040a8d1a45fd80869a16d96488d5cf2151316d95d26d7c1225b73f9f  release/kernels/addrneg.by_instr.json
c5fe7c684fda61e915f902901c5528068ce3cf86780e6169c17e9de50e456b41  release/kernels/addrneg.by_unit.json
414926203d046e8f84471e21e3e5802b20b66f70fc68fc182e8cb54756910177  release/kernels/addrneg.ccvtrace
c5daff4b083d8d03a876798bedcd238fc75de70b526bef76c194f5b354a975ff  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
bab8d971f6f4561b0c2efbd8af3d02258575df2deddb6e9990cd9cf4b0617679  release/kernels/addrneg.sv-hosted.log
8d710db4b304c36ede9174e379b1cfba9d8ad9ec0076bcc91a2730b0397571bd  release/kernels/atom.by_instr.json.gz
80626c0118d8fe948f6595a4bc062d643918093f18c6bdc9199a75f71c4c3f37  release/kernels/atom.by_unit.json.gz
742d71645c6bcd79cacc105a6aa9fa4d262488167f7ff055857a293a2ef45cdc  release/kernels/atom.ccvtrace.gz
52e34578a64118865f6e24e7086d288eb04a2deef375d78ed6c9c459df718565  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
4a5e2463b824a1d455a8b8edec2b789b20a322d6f80b64fe47bdff44db1d80b4  release/kernels/atom.sv-hosted.log
896049d412b47bd3ed22f94973d263ab13c5e935c21113c16de3c79b97968f4f  release/kernels/atomf.by_instr.json.gz
752c7e3559c2e729515a868df2c5e511b88dedd2f39499095fbe72580deb53ed  release/kernels/atomf.by_unit.json.gz
aa473b402111caaaaaaedf9e4f3064cfe9ff0467568dba12f3b66cbf79c43fbf  release/kernels/atomf.ccvtrace.gz
3d2413003fc83a65b09b8cae367529e4899a8302d3c84895f7338f194aee80f7  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
c69957b464e98695c20da0c26b1d0817a2b2d0b156ee1c45a07d680e2eed0746  release/kernels/atomf.sv-hosted.log
2790397e7c8e04882fc86ae8d1f6f2b26cc2263195d9ea657cb3e567e39552ac  release/kernels/atomkill.by_instr.json.gz
48008c3b26153a73ff88fe66ce405b17838f74e70eba48efb6039d0ad96115d3  release/kernels/atomkill.by_unit.json.gz
76883367292d31e14323a9f1d38e32b5eb5f7507ed855261f31485de6b67eafd  release/kernels/atomkill.ccvtrace.gz
cfec6636ef306b758a85a318748aaa917ab841a428c5daccc2b74b5ba71be4e3  release/kernels/atomkill.log
af49c708be9f10b75777674a665ac2bbc0e60939fc65ac2cb25ccddd030125e2  release/kernels/atomkill.oracle.jsonl
2de723cf675a294dbc53e26f15d2371d17beb99c09ac0603d4f09179e09538b8  release/kernels/atomkill.sv-hosted.log
945b7cd20d604f7db326260c214a330d0619578f8f474d07c39b955dd731c169  release/kernels/borrow.by_instr.json.gz
d0757e40056746de73256284558b43cb57fa4ef83e260586920d6068e5b2fcd0  release/kernels/borrow.by_unit.json.gz
0067292e6e6c3639d8bf285c17654c88d8039452192de85f10aa9eac414e7c80  release/kernels/borrow.ccvtrace
afb5a8558c8cb07493d187caa975b446a89adb8006f463e91fc0d96124c827af  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
d48307d2c8cb548ca2e808a2f2e7531522694e836a22914563788604917e3fc2  release/kernels/borrow.sv-hosted.log
6a2ee73a54bbf9612c52af649d41ae622d67322dac84ac209888d029cabd7452  release/kernels/brs.by_instr.json.gz
284b74fc9532d19e190faefc8b676cea999ae984ef323138c6a46bed11fe8961  release/kernels/brs.by_unit.json.gz
83d7c93546ff531d75b771c47e073633f7a6d11de979407feaa9dc4c9fb253bd  release/kernels/brs.ccvtrace
d3d86d18d2e1bacefc52b998850bb0834de7c64d3dff629bdeed60ef272a7b1c  release/kernels/brs.log
e3c1cb3379580cf1aae44e8ddc8e846ef6fd661a573cfe0a8d4444b18a14dc56  release/kernels/brs.oracle.jsonl
ebb0b40df499f5cc2562ee70f21bc841a0d2ba2b6c5d7e6323713dae02c41060  release/kernels/brs.sv-hosted.log
4d7529640e09d2e525424b2b767f33dd9564a62076fef24b718285268d92156d  release/kernels/byp.by_instr.json.gz
b7e70a0863f62174c1f2c35a080ff9353b092a690532d64870d863b012595f6a  release/kernels/byp.by_unit.json.gz
ae008f53a661372e102d57d1728f20d245ff32b10414405524334561efc61442  release/kernels/byp.ccvtrace
5a54961f9f110963f46e66708ea15d62a5f7c1f385071e8f79431c4cd6ec7374  release/kernels/byp.log
5a03dfa4f3603fef49f1e3639e74e34152ca3ca5ef8e41eb959f8323040fa2d5  release/kernels/byp.oracle.jsonl
7b4a4ec71b8dd3129c2a2d059b34462e4bbd9623dbbd17a4fc478663c493fd28  release/kernels/byp.sv-hosted.log
b49df7a213facd21455382ab36c51aa32252cdbc3f0de3269c480b7575e8fba5  release/kernels/callret.by_instr.json.gz
7eea7e7e9374f9e12a41ea071f30c5a09adb8a9eeffb47d24c7f9736b69e90b4  release/kernels/callret.by_unit.json.gz
3ec93ba9a6b96ea0dbac2feaba376fae6f3c8dbc76c933d44bd0f2906b2eb434  release/kernels/callret.ccvtrace
d4afb240b563cfa5bdfd34e7d4722844297bf85a82a0178e2e8efcd34d8068fd  release/kernels/callret.log
9b1d1b50b527f732362f837250aa2f26dabf3e76e16a4794856ebd8f105635b8  release/kernels/callret.oracle.jsonl
0758c428812029721c3fd7491d354fb180aabb53b3259643b2659fbf13677417  release/kernels/callret.sv-hosted.log
bb837385dcf33453951146802e81d6812969970ca7ac23232a2147e638022309  release/kernels/cas.by_instr.json.gz
f1bc15e5f03f8d1626bc918e36e70bd1a73cf4a6a297b4316f5a41ee02739828  release/kernels/cas.by_unit.json.gz
ea72de3da8bc62ea141f714e65361cba8245ffc0bd9643eda8ed8d3e6a793ce9  release/kernels/cas.ccvtrace.gz
3b4cdb61ecc9b7568d1cd5b45503a9a71d4b25453b1f1178f89ae22eb3ccd775  release/kernels/cas.log
0ab31a9443336fe5d08e1a5fa5fcba3bc279b19022f7c5007908d39d8ef39536  release/kernels/cas.oracle.jsonl
bac576a973c3d0ebe55303405a4713e5d7ac82a95101a63dc154072e1d3cc40e  release/kernels/cas.sv-hosted.log
53f22e98ae6d9359b1d6103485fc2f2886567fb050a93ff23312f02f3b491efd  release/kernels/chains.by_instr.json.gz
e3c64bae914e98d87e206f9fb674bb333aa124d84d001bf90f7651a6f9550a9c  release/kernels/chains.by_unit.json.gz
6abed016c7ebe3c492089efecadb6bbfd45197d97ec019df5cce57865fba17a0  release/kernels/chains.ccvtrace
8f1d9001559d0ebcdce95828c6004508326b5d42636cef26c5bbbc666b9df2d5  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
ab0e29e7257954c5edc41c75dfd98fc8fd3e93195392c0a76589c19932ae8304  release/kernels/chains.sv-hosted.log
7783e91fca0c36d43558ef79ddba646910624b3563a4dff59529f30e0dad826b  release/kernels/coll.by_instr.json.gz
0768d91ef4c8b41cf44a100caf066a16aff490f80e408de10dd8b56b53388fe8  release/kernels/coll.by_unit.json.gz
27f663c307dbc7649f365b6251842c3b3f4ab0805348951a7b953994029f4796  release/kernels/coll.ccvtrace
5a6e4a44fe5d0603a6d1da4fac7a30fc3a7d624c05054a8d6873a67beb195922  release/kernels/coll.log
dd718d23c88df5dc7d92b055d8542865aa0e029118486af127312a8a578cfcbc  release/kernels/coll.oracle.jsonl
7fac9fa76ac5e2c9692486aa849c713ae17b9214a67be34202b4197e6d3badf8  release/kernels/coll.sv-hosted.log
1735fbfb3ad86891d5509f242e3431764de374814760211498b196c46cf8ca3c  release/kernels/div.by_instr.json.gz
d53005d4103acf73f29a2360467d0169b31910f2315ee0e4d91413339146f4a5  release/kernels/div.by_unit.json.gz
ec80572bd1d85a054c7893290d00f13dee0825e14f288241d81fe0eeada60259  release/kernels/div.ccvtrace.gz
917cce9603c91da2129b0ae688d9d1f3eb0bc2343f2052b2aec891f76a3ffd1a  release/kernels/div.log
71a567b85cf85622631490187563de9a5661099c78a590adff4ed0a0c3d24c16  release/kernels/div.oracle.jsonl
a08d20f8bb7d89dbbb06e1e6a9860a23dfbf06c727227b41a8cd36342f1e0b5c  release/kernels/div.sv-hosted.log
9d33fd77095eadbf73850415dc1cf7665f57613c57d5e6ad24be4671a9be0622  release/kernels/divchw.by_instr.json.gz
8f62381250f607235265d85d52fcf5b38142a2e66a5c5ceb649ad3da31b503df  release/kernels/divchw.by_unit.json.gz
17a6bef5fd771d5ea56b468fe1d3c8df7738af462d3896d0dd3f6361717d7aee  release/kernels/divchw.ccvtrace
58aa5b03261a79b6ee35fbd491da510096730d485245846d4a3003814a36e8b3  release/kernels/divchw.log
58a541797f7a2df0a1c7528ae6a3edec212db90c7d3eb20656806f38b5c10b3d  release/kernels/divchw.oracle.jsonl
e4a3a35c5efd234eb2e656cbfd024d5d3a04f8c727f662419cfde2d2343a6eae  release/kernels/divchw.sv-hosted.log
99ad4c13f451199900e9eb285fec3e5c00e0971248dd3d880b67f3afdf7b9924  release/kernels/divtail.by_instr.json.gz
d6cac456cbb1cfb652e7fd7dfd34275028dc47dc981bd1e2c216c5c4e0cb87bc  release/kernels/divtail.by_unit.json.gz
b993a5704adb68d50967b5ba8bd65c1c4d4c1996a7e4ad8a947c1e969c11d2dd  release/kernels/divtail.ccvtrace.gz
524812f44f21e03c5fbb208de486ef36122956d7ccca8afa911d83d729b92fb2  release/kernels/divtail.log
75f11a75c9b3b336e446140af4579f05b46c363a76b7aab3ec88154a07ba097d  release/kernels/divtail.oracle.jsonl
5f9ce0017bfe31f6b415f95d5bf1a80afd7876281baff2534442bc6c74b8bb01  release/kernels/divtail.sv-hosted.log
8141cc3e8e05ee323981da5fa196e5ae26725f591e9bed5ec3a85f87df7f1996  release/kernels/divtail2.by_instr.json.gz
24b7d6bb0798d0c5e7748c0356ea7453ce97b122687e6da128e8ac4f49d2a6b5  release/kernels/divtail2.by_unit.json.gz
685dc61aaf52cd384fc8a5671ac892c7d14de93cbea98e7aba449b1fe80948ab  release/kernels/divtail2.ccvtrace.gz
0be174d834007344ee9595f3f6499fadb0db50c8a4aef4beaaf3af4540e5afd3  release/kernels/divtail2.log
b2db6b05eb6cf4a0a7677e31d0c6c2952d5cab49d353f0bb1883fe0b2a20ed14  release/kernels/divtail2.oracle.jsonl
df74570d3db537d52a17f701cdafeb7dc10ec6079895b7e28f9693af51040094  release/kernels/divtail2.sv-hosted.log
de2ce29962c05632172ee0075af581c36dad033caa5c2ccaf7d2dce29a2bce7e  release/kernels/fence.by_instr.json
acaaeb155929f6504954ca0c3c0d95b65dc9db9741d6a8d1c7940278752345bc  release/kernels/fence.by_unit.json.gz
7b3998ce8f133104a086d91794af0c43c12745446b85176e2fee3108507ad01e  release/kernels/fence.ccvtrace
8c69d8f1a511e39bf0d70ee5b618f63a244bec06902e91ec3d9b0e90d4d8ef22  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
adfb28a8381d4c93cebcf74056083989c53a748b3dad9dd453e6549b74d9c062  release/kernels/fence.sv-hosted.log
e9dbc303f221f85ca8120af2762c41d91a29e02a4ad2f035e7b685ff34eee637  release/kernels/gather.by_instr.json.gz
37c2fddddb5b33b81f59be74aa95ff06fd5b42ef62f07cc896f27c855db57d9c  release/kernels/gather.by_unit.json.gz
500a3f78b9969c7d3ce6fdf8a3a970c9e30c0be949d46e345ca695ad8302cbd7  release/kernels/gather.ccvtrace
0c1456ed02ec2d04b2a265d99327fb552d2b78c80e05b0638f5de079e61e8766  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
61a61b5855e187146083bce46fc12e204ac5aaa51ca882f187c587a909abf7dc  release/kernels/gather.sv-hosted.log
3b48e178eb35789c912e2a1e9302897ead98bbc1ff8059124eb63e62171d83f7  release/kernels/hit.by_instr.json.gz
ade669b8cd9c497a5a9f73bde509a049defad536290dd9d4112b2f5e5847547a  release/kernels/hit.by_unit.json.gz
4db6d3c810f66c6ac88e28ce33d047345e81bec30dcce5e486787536fbc20a28  release/kernels/hit.ccvtrace
59fdff5e35415ef8818bfc424f5f2c2f950fa8997a6c905d3b86f2570e4fd061  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
c77bbed0d8238d7226facdd33a689fbdd0eb96ed3fcfdc0bee121a8209fee713  release/kernels/hit.sv-hosted.log
49414f717e7805fe24d1ec5ec93fd2a9ab84b719c436219badcab4feebe3f4b6  release/kernels/lanectx.by_instr.json.gz
e45607759cdaab0b040f1c0cbe5972abd2b9704bc1b14d3c1fbd75e60ca11d02  release/kernels/lanectx.by_unit.json.gz
bd27a4c5c1d7744e2c6000aef5c8dd7438a35e5a06fdbb20ec03eec828331c21  release/kernels/lanectx.ccvtrace
f348d4f004f51f7b61cbeb670888c93ccfc2832eee941ea6bbda466133a54185  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
6eff03acb1b8d8c91edcf507a7cf30b1dcb8f2ec9315862bad147b11382ae890  release/kernels/lanectx.sv-hosted.log
96d552ff177821f28401d5bab5ef4fa60b939b35e78908b6a12842073028d583  release/kernels/lanectx2.by_instr.json.gz
fb2414a5107c5551cd58e3308df720d0a8103b67fa9e44b782608618375931b4  release/kernels/lanectx2.by_unit.json.gz
45ca07cee36d437418086ca6f802e69c7a4844119a83ce3ade2a3623fad5595f  release/kernels/lanectx2.ccvtrace
53275f26a3707777efc723452d97ffb301ce25d34c892d31c3fccf8cca0cb003  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
ea2f3b85e0f6e1d514a9423f776fdd55097ac345c2ebd18adf5d1dca1b516209  release/kernels/lanectx2.sv-hosted.log
219367d8bd207a3fcdb776320803edfa7aaeec1eeebf9a422140068e4fe1fe2b  release/kernels/late.by_instr.json.gz
a6166b71ddfbd60b702ff76fce074d4aa6cdfa89741769881508714093a795c6  release/kernels/late.by_unit.json.gz
64cdfbf3c1df0d779f25b495fe39fab1e9fc222b11c62ddb837706befa0ec964  release/kernels/late.ccvtrace
ee0bb341f6721c8a89803ab286360aa31d60d3dbcc404c54480be22d13540a8f  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
963f00294dfb86d46ebaa6ab39bc408df8514bf0e07d5ebae5049904282afa2e  release/kernels/late.sv-hosted.log
7ce7efeb31aa4276d0ab7845375232d60f577af15ab2fc5774d3a14352a11e0d  release/kernels/ldpar.by_instr.json.gz
dfee825ab47658d4bfa268f9a6a3615b5a31979119906b4f95e49cf016026808  release/kernels/ldpar.by_unit.json.gz
05666ac3c27dff10ea725e41559e5f1f5a7df5c43d9c3a17efc3b7451d78f6b3  release/kernels/ldpar.ccvtrace
0841087d076f2a723b72512674314ff0eb8b3d71fe642b0b4b23f073b79133d9  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
ee614df43fc1a120d3aea5f1859ce2f5c5bdf985ab6dbaa6fc4eb8282a4ed33b  release/kernels/ldpar.sv-hosted.log
645eeb7aff0b05e5d709d6b0faab9d34541cc5be29e257c2fa6950a4e2171ab6  release/kernels/lnorm1.by_instr.json.gz
4b9c1e78c0a723f5688257d734aeb3b99bfe6bc1ebe6e1c0362594e66e18a47b  release/kernels/lnorm1.by_unit.json.gz
aa04258b74510997ddd2271ad8725e6905ddedac4ac32fd8f07e2220b86b509b  release/kernels/lnorm1.ccvtrace.gz
8f685db7123d454135a1da8cb0b6b2e22bc70a6365ef4403ae779bc7ecdf9f8c  release/kernels/lnorm1.log
a8d85811af988a1b9fc00db1517300af3d93ec8e589e403d3b9113fa9e0ffc86  release/kernels/lnorm1.oracle.jsonl
42cefa379901321ad6ae5761465b73bd332fa4fb30fb456704f87d86301bd9cc  release/kernels/lnorm1.sv-hosted.log
e130b0fb866d793c3c48b83fd3e564c5bf059ad9934f911f49d484531c494499  release/kernels/localsp.by_instr.json.gz
64557b62bbcc2536bbd74393bfc9dd7c5b9b1d21e2fc6a6522a7aa95278fa948  release/kernels/localsp.by_unit.json.gz
d0bd24f8e0d15c9aae25aef442745a65e06cce5d109f9985b95db24fd0e4ed3a  release/kernels/localsp.ccvtrace
e6245faf79b3b2ab7fd8f75f19c26a82c89ad538f0885421af53eb83f55a5938  release/kernels/localsp.log
55e3c9f36e7f7d38c0ddd38903aff4bb4509ae862015c592e6b937ea258042ca  release/kernels/localsp.oracle.jsonl
3c53611effedfced81547688cda2f121e1095bb98d6671cbccceaf8d994c3bc1  release/kernels/localsp.sv-hosted.log
d71bd8512758a5f5d9d5e26acf45b3961bf93c4844d3c65c83ed628658732788  release/kernels/loop.by_instr.json.gz
50b2c6672829b4c323e1b476998ab26a80d8cc5bfc759ea0ddcad346bb47f6e2  release/kernels/loop.by_unit.json.gz
63aa290b694b03e3be2f5a4434b9b313c7dbb647b5a1f36a3d23b6811a3fec1c  release/kernels/loop.ccvtrace.gz
c6bcee286bf7c0d85e684cf150ed9ef480f098c6c3ac54c19094e14f76eb3978  release/kernels/loop.log
03ce5920c06c93e93516d8e53c3f7169f14e3593de204eacceffc0b8a3e32016  release/kernels/loop.oracle.jsonl
46b5315caf8bf6cf48d18c6f0ef444f3a446757cde58165b8cd8e7f3edea516c  release/kernels/loop.sv-hosted.log
470b192c22fc00b246fd80062351a83ac4bdac6ad9ac65619f7567b63aa68f7d  release/kernels/merge.by_instr.json.gz
a698b9b820a7267ac8ea544da5f1205b75ad9a698dbaa36ad4289c305fe4217b  release/kernels/merge.by_unit.json.gz
c3c1b3ca17a46c1038704d84b7011e62889f98043eb589ed7e6bcae3da8c064c  release/kernels/merge.ccvtrace
2d9eaac223df836d0eb35ac22da8fe5996780c5f99ebc16a7f836b9edc2262cb  release/kernels/merge.log
f96d28815f8756b1f5a45ded53e6170883d2dfa10f9eef0d14b8050b1318164a  release/kernels/merge.oracle.jsonl
3d25009326eec0ed0f064e2f914b3846f77ecb6305d4dca19de9b73d4778ff19  release/kernels/merge.sv-hosted.log
ce56adf82db7b268f3d10e5a68af764b5b7671c7ef7825523b3d089de2b4d9e4  release/kernels/missrun.by_instr.json.gz
da191dbd98d163cb9e9c1163fff1fa1fc86e4eeb32c08e9ed191ee5f74b478b5  release/kernels/missrun.by_unit.json.gz
e4d7c3a4293c0e97bab482bf23d2b9ed5dac927b86db854d22cc3f7d8d5835b3  release/kernels/missrun.ccvtrace
98054f4e21f54b808323abf793c1eecb3fe1125616dbfc0efc91b6a835257fa9  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
66d761c0b974d0977c5733c9228a2e92f1c8611cae7d219ee202713b2785bd19  release/kernels/missrun.sv-hosted.log
46aed6f5c127f780520c07b400679fffd2fc31e3d5ee3c7084d8758c08242b2d  release/kernels/mload.by_instr.json.gz
cc870bcf583d8509ee05d2996999ea622c833e9c6b1768f692febb0cb28cbbf6  release/kernels/mload.by_unit.json.gz
fa448a39e7592ee8e7fdf5f3ace07fc7980fa85021b3325f28c90eaf47c0573e  release/kernels/mload.ccvtrace
c9e3927f948bb93c36373efb50dd703c00476d95a626b370ff4a31ddabdd62b7  release/kernels/mload.log
8000e477b9a95dfb9f0af964e8346acb9d36f1358fd06ffc4ff7cf599d2b8868  release/kernels/mload.oracle.jsonl
61e61c831e56a973e06befd90e4d4b7cbce72e30f2c6def9c861b1bdb579479b  release/kernels/mload.sv-hosted.log
9520202af5e28bc5d05fa20d2d4dcf105d98119638daa8568e80dae62c6375f3  release/kernels/mlp.by_instr.json.gz
624c6dd38d9279896d362b1c2d21876d81724eefaef501d46a2e18039b19d124  release/kernels/mlp.by_unit.json.gz
b9249cc2ec1f032824eabf51c25d1182451ca39c37b95160541b92f60c3e8401  release/kernels/mlp.ccvtrace
fb3069c0eec6e94b220be214aa0062329351455bef61ba05ba3467a3305c20b7  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
5261fd8ebb4e5e730fc298d85606de9637176fbd8f972db1d1303ebb9159ca3b  release/kernels/mlp.sv-hosted.log
4dbb452e0a50889594c9fa77c895feb464ab717de543e7edb1a9a37be61ab798  release/kernels/mwmiss.by_instr.json.gz
b62e30036820b80ca47d40666a0bd1f20328aa87be6132c73bb7cadb02340efb  release/kernels/mwmiss.by_unit.json.gz
cc95cd19cbfa89036401fea301515fd2f709897d83893bb80ce878ab3c53cb0d  release/kernels/mwmiss.ccvtrace.gz
0ec206bff967ea21b5ae91949b6b762bd04e09e50b824461b067189eef708eaf  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
8df35268a1f9ed13c97d43c1e1ed20fcdb54de862bbfa11ef746af6532192f4d  release/kernels/mwmiss.sv-hosted.log
a9546a12c2b13ac00cd9dad2da7d481421dafeddc20e58e5bc5df8065e8df387  release/kernels/narrowadd.by_instr.json.gz
c5ed0e88cb02de5b2c0d162cb7264137fd7c975da6867dd894862caaf3be0f02  release/kernels/narrowadd.by_unit.json.gz
193c3e4901fd8a84a5d71b619c6c729985648a29d3210aa1dc68e048dfe927e6  release/kernels/narrowadd.ccvtrace
f3b4371bfb8425e036042ff45847a5a8fdb326f3f64689afef2f5e452fb8840c  release/kernels/narrowadd.log
40a2cf629853dd404bb06b4a07e35abde3d12efc13f26ffe28f923daf2994574  release/kernels/narrowadd.oracle.jsonl
640cd1714c6844490cffd69dd2d5ef62653c19aa2f21e2a8af69f11966b055d4  release/kernels/narrowadd.sv-hosted.log
108cc2d5098159abe323b7a71592a083ae5047529cf0c12187fdb2d0b15c0632  release/kernels/pgcross.by_instr.json.gz
bd4ad34dc49bb9952b2bd02daff1045f773b95e255211d51f4891e4a31e1e930  release/kernels/pgcross.by_unit.json.gz
94a91c510796bffbf33f43ac5efc60a84c69dda9ef5ceeec764f848698043e9f  release/kernels/pgcross.ccvtrace
bea20a9648f763fb81bc1c88a81886e10ed8850f6722c732f934b4d56870018f  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
d0f37ada63bd35c7c13985765dd7acdd89247d2312638d7ac575f4b1860eaed5  release/kernels/pgcross.sv-hosted.log
f25a2a26e11eb87cfe0ffc1e3ebd35b6f83414adb647dc318b1ca89db9cf66b6  release/kernels/pguard.by_instr.json.gz
63b117f6b8dbfad73e8ee7fa82a70abc3bdcd4e5b13e748a2037cd392ddb02a7  release/kernels/pguard.by_unit.json.gz
88b876f9f056002e246a408f045595db28fae023eeca63602aeb7f27f07978c0  release/kernels/pguard.ccvtrace
67d7cc2f820fc2c1e4a88eb88bd8f8a2606b3336ca22be9b9c7c62110af02b51  release/kernels/pguard.log
690e56f1cb8d97cbf67124b7dff3ad0a90cb8981814cd1709cf0cd0e035b3bd9  release/kernels/pguard.oracle.jsonl
e2307aafe09fec796372d07975c056350460c2cdf70ebac00329f480a8619468  release/kernels/pguard.sv-hosted.log
570f4805a93f605a5c08f5cefac81f39de0ca0ee71fded9fe39946d22c774382  release/kernels/plog.by_instr.json.gz
e5cef82df5935de97165ae1191461d4d3066d0ae63d4a46d7de8d251d0f94651  release/kernels/plog.by_unit.json.gz
c9a7e689e6cc65863056da5beed9cea66b6147ead36ec1977a584c7a8358c5cb  release/kernels/plog.ccvtrace
478ab1cac5bcffc56f9f309daf5e8e763a895916cca1f8f1ef59d627e6ac1973  release/kernels/plog.log
0c99915e2da60f4670da00504a6371d7d17701d4431e733a3ff8fa98a2030d6a  release/kernels/plog.oracle.jsonl
c08f2138c536b94bb9f7593f9053fbbbd394211e4387b712e7b236a5d24d1e71  release/kernels/plog.sv-hosted.log
648a9fc12543fabd15e375e4a9794c271e41639929a84448ea08a4ad0014ba25  release/kernels/pmovdiv.by_instr.json.gz
d73d5e14a3c4be550dc0d461ae6f48b1e8bba4df73ea56ac5beeca38a210a37c  release/kernels/pmovdiv.by_unit.json.gz
e60e0ab0ebf264c7aa2a85703113d135a3f98a4cfe3e14325f05083ecc4350de  release/kernels/pmovdiv.ccvtrace
5774a86f1175086413f91b5deab1422f6baad40f4a1eb427aed05b3c06f5d432  release/kernels/pmovdiv.log
7bc646cff6166a51bdce03d7c1b7209e871f0a91d743083a9b910a80bcd0b33f  release/kernels/pmovdiv.oracle.jsonl
d2b2f0a518dd2fc6c2dd4d47d98fa5e5febbee5d84bfef51934ac79369c8a674  release/kernels/pmovdiv.sv-hosted.log
a16b28072637a929113477ef5c90420dc6946188262dce5fb295979b3327bcc3  release/kernels/predkill.by_instr.json.gz
97426b4d5dfb3c9bc6caaf1b782d183e7794ffc97fda0ba032b933afc9364977  release/kernels/predkill.by_unit.json.gz
058cad6bd874a4bca677b7af39d9b5ae31ac43ddfcd60554314f798e354c75e3  release/kernels/predkill.ccvtrace
64c2a1ea56c92e546888bdc0ad9392a966446c0e94a8143c7a8ef6a0662dc2ad  release/kernels/predkill.log
c7e0520a05c39e38fa15182cb9dce2cb4e69fa6f6ddc5114c55ecf481bfc8afb  release/kernels/predkill.oracle.jsonl
2ea9f26da3ed27a7f129c9c71a6c728126f208d08ef8937e53d6536da7947b0a  release/kernels/predkill.sv-hosted.log
288ed54d9375102a233981eef21f7871e59a89f9f38095b1be4e2d6708013bd2  release/kernels/predlane.by_instr.json.gz
acf347698686c0e4d665f71bf7e480d9a850405e546ef921fc667a6fd8d95a94  release/kernels/predlane.by_unit.json.gz
07bd8ac06a082c09f28abb0315a2c1055ff54c205bce7cf9fbce6ad3abc27347  release/kernels/predlane.ccvtrace
42a8f56dfb9fa1b91b66b8c3dc34c47108d3a52e5de50a034c613793193db9bf  release/kernels/predlane.log
c45f4177b9e84fc8a6e36b13534a0c7636eb30a3f8531847100ce5e23bf404b1  release/kernels/predlane.oracle.jsonl
93a1303e4bba69c057bc40383f618c750f5334ea92530117f55f338a488523ce  release/kernels/predlane.sv-hosted.log
9ff6ea948d5176c7ff0b531673009e1941518de32e8a91e926b8d4aa6d715b7d  release/kernels/predmerge.by_instr.json.gz
ebd661447b86a56e5443070ad76b050b17a1237d3eebb0fbfb473f9764feb677  release/kernels/predmerge.by_unit.json.gz
9ab9a08a2ec6a96a353d6b98df796399baac30a68bd27756608d3d647c256074  release/kernels/predmerge.ccvtrace
d23ba410d0948a6c96955fd484c5fed96b5956f529b5ea2046ee5f99972fb49b  release/kernels/predmerge.log
6c737c49434bcd08e3e0814c8b1dbf15c586ae74f7929ba3148ddcee2c62c845  release/kernels/predmerge.oracle.jsonl
4c0b6148414341a8de2ee21864f5cf1d40e9ef61d135cae3f4bd041e4c1e96d0  release/kernels/predmerge.sv-hosted.log
4e39f4f87afd27e1e18617788263c06a6c102d7effd6269a8dea2592fea6cfa3  release/kernels/predspill.by_instr.json.gz
bedad3487f7517bc4447c02c32e2517bab12733c10bdadae443e5173f5cd075b  release/kernels/predspill.by_unit.json.gz
f8e740992bcf744d6dcedff11a1879ae371bc91d620cb29ff7fa457257074ec3  release/kernels/predspill.ccvtrace
b049c155c9cfcb6a208890d4c37edf13d56721504b1236ac2b74d37608f51706  release/kernels/predspill.log
b7c84c6478117ffa0f06da0e6ad1e4628e2683426a7911080810e78e06a5242e  release/kernels/predspill.oracle.jsonl
f247253eb60eec773e65510b5ded532b19ed3872fc9f80d0bec4e2fe4a188b32  release/kernels/predspill.sv-hosted.log
dc11f8ed0b93cf8662e30aa4011febd74380174e71d5c534d4454d593a2fc785  release/kernels/predswap.by_instr.json.gz
be089b348623760d0d85b1af9b055a47e332b0bcb7d5a14544bc0653796d901b  release/kernels/predswap.by_unit.json.gz
f835f2422a4c72f3872da8c57e8ebb3d44446a73d74818874166c673de131560  release/kernels/predswap.ccvtrace.gz
89787f16abae53cd5f57ea26949fa9267fe2af1acf5523d07c71ac792e90f554  release/kernels/predswap.log
a6d4f7ed517553816d889c7c9eeb6bcfd1f6c973fbf682ecb69f3c2de619f7bb  release/kernels/predswap.oracle.jsonl
71d9afa9ddeb1171d9b83c4b7f5b644f54ee063bc4972c79ae07bbae894d3975  release/kernels/predswap.sv-hosted.log
e15bb968fdfb466d5624761e60e43faeec05e61da62e5f16e5a2c14612a3fd90  release/kernels/privwin.by_instr.json.gz
fc3f2d6b2b3b9822b38e1e5e74b99d381ffa80d57ab6da5f2612ebd77abb591c  release/kernels/privwin.by_unit.json.gz
20753e154a171ef8758225cfa40594709c1616ec97c33250139d0a0d9ef3ce14  release/kernels/privwin.ccvtrace.gz
f8d6039ccb8183d9b894ede9f0c899d3c3b67da07f42463d6b6ae93536479c63  release/kernels/privwin.log
861f686fc4480363472908d679d8815e8c957d768e7ab32c826930527b0fb7a8  release/kernels/privwin.oracle.jsonl
ae733d519b4db64339b13289ddd80d291972e2176813e6653a5a19cfcdbb0596  release/kernels/privwin.sv-hosted.log
095171f2999131f5457638a9b41ef205f813a19c47f2d2c2079687d9a94e15af  release/kernels/provswap.by_instr.json.gz
3fae1c908371a79e173ebfce62a815cd45414809d59cd236c9d6f4c3178d6b62  release/kernels/provswap.by_unit.json.gz
19c63de21d6ab5970b59dc51879b0b519bea90a9cb6ab8e83b9105a87487170a  release/kernels/provswap.ccvtrace.gz
ef13095e36cc63f13c96a8cfe94d9178b01fdbdee5c1c9c911b6363091224a68  release/kernels/provswap.log
c9c32a793d54cc7401477f582487f7e8b345b2669a75337b8d6327120d98e5dc  release/kernels/provswap.oracle.jsonl
8533f55fb95996008e2ef9474bea0c71470a5243c9e9a2e33339518d95d3e421  release/kernels/provswap.sv-hosted.log
0b6473b0667f0321a01fe656d29b88a90b5cbc473852d77bc256d8514ccd29a6  release/kernels/retmiss.by_instr.json.gz
fd1e0d0175f6d08d1a1b1d4dccd242a9b27f8a4b6f82aacdecf1263414bed400  release/kernels/retmiss.by_unit.json.gz
eef5bbd040578d0d940e59f90333343617d2c9d02ec49dccc669ea482bc0afd2  release/kernels/retmiss.ccvtrace
4b988031ab91cf9c181fd0b9b2f555a9de7cab92e685f18fea0cb4678deab371  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
cbe31b0e19543ddb7576fd15024bfba67e14a43cfecd0fb63ff854b41efe17c2  release/kernels/retmiss.sv-hosted.log
515d420780112f58cddecaa0eb888f69facd3ba9060fdb5a9274222cf5b7dae0  release/kernels/roconst.by_instr.json
64f5191fed5605b40c218a47e2f201d0525c38600f9fbf439923d0c40bcbdbe9  release/kernels/roconst.by_unit.json
a40620fbea72aefb04e086a74e9d85f45fe4cf31d6f396a68c01b77e63e86bdb  release/kernels/roconst.ccvtrace
d710bd3409db1f2a51d2fdae5f6b483464c80644539ded4979a64f0582769ce0  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
91f9639032500478e7ebae378cba45a2670cfbd8ec19372f8bebfc1624069c3c  release/kernels/roconst.sv-hosted.log
9c0df559708413f4cc9404761551ea8976b31939e2a060a794d918f84211ea6f  release/kernels/rogated.by_instr.json
c2ca66eeb1f3205cfceaf2cdc5d7bdae2c71f6c88075c4f756cee2851346e411  release/kernels/rogated.by_unit.json.gz
495a2287e40e7e30733b4601cf042e794692a31fb2fb0b5763c07eb3a9db02e8  release/kernels/rogated.ccvtrace
a4a2f83ac9aa03448be79862ec96ae287788658486746e513dc4b3c436443650  release/kernels/rogated.log
7cd02bd4cceec5a044d6b4d6a80df1e68ed0ae71b0b2a953143636d5b809ea6c  release/kernels/rogated.oracle.jsonl
0e5124188bcdac7104bc8ba1e3a09b3941a07eefcbcc47251c7a50380ff83462  release/kernels/rogated.sv-hosted.log
4767333a49a08dea8a0ee2b5a36778519659c2c4fe08392d4c795df9056a924d  release/kernels/rokill.by_instr.json.gz
2e7fdf2933c998f17894d829e994f2d48136a3493d9e06dca5a3581fcdf8600c  release/kernels/rokill.by_unit.json.gz
c17ca26134e7748e5a44ea040ca195b7205f23ab2000ec6ea22638cc19c18b2b  release/kernels/rokill.ccvtrace
74ff647e9048575e8ee680875ebb1c9427cc56f56322f5a20c2f3b67554dd98b  release/kernels/rokill.log
94efcef96af469a512d346ce61623980fe86383188eaebd55120f716db596f14  release/kernels/rokill.oracle.jsonl
183fa71c8b41c9e7fb942eeb38d59fed3d3020d23f260e6e7b1b69de58246791  release/kernels/rokill.sv-hosted.log
f0bc2d8f2069897e52b3d9733661c7cd56d3f189d0c216a70c547e341fc5b778  release/kernels/rokilllane.by_instr.json.gz
4fe43d6704db927b5cbc0570f716b3c01ccfd2ae639a7a5bb94ce72e4ff2d6c3  release/kernels/rokilllane.by_unit.json.gz
5523a93d289776fbef92d93f2499079ba558d43a46996857a6e66f158c523efd  release/kernels/rokilllane.ccvtrace.gz
c6db4390480e7aa8d7c2e59ddd2a03203cfd51089468b700eca41db6b08ef239  release/kernels/rokilllane.log
f5ca6e666eff2f44894df74a291b43b3c0e7be0a63a47d795fdefd7b22016f45  release/kernels/rokilllane.oracle.jsonl
fa1ac99f97f630ea5a4391d8ec6dbd3e12ec88f0db2e7a7773c9228ddd9e9e1e  release/kernels/rokilllane.sv-hosted.log
3164ddfe5e80c74eca2f60c94770958f95ad7b1aa623194dbfed06f9ad06fb25  release/kernels/rolaunch.by_instr.json
b131adc21bd843dc3c835d98ae74ec0edd9846a7dd01ad38d93cb4be8f6cbe26  release/kernels/rolaunch.by_unit.json
edd9a0bc2ab9541440afe0fb1ff51a0acea81e5499c75b49cd155b84beaecc95  release/kernels/rolaunch.ccvtrace
dba5150cdc8e10073870ee580c906f2aeafd061afc911f1079fb54dfbd3e88fd  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
c36a2c548b9c9a270db5ca3ee849e58bb75f4b4388dc8173cde8568e73676e16  release/kernels/rolaunch.sv-hosted.log
515d420780112f58cddecaa0eb888f69facd3ba9060fdb5a9274222cf5b7dae0  release/kernels/rolimit.by_instr.json
cfc5a723e60bafdf6971a086857d1a1c480602025fa85d0f4840016427691bff  release/kernels/rolimit.by_unit.json
17b4f1ce17650ce055a6be9519f68109779429c366af833485b8f9c68690fbaa  release/kernels/rolimit.ccvtrace
a2f117fbdd76d1837ac177dec99211d87daa783de8e0643df41adfebd66f2ee8  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
daccbba73bbbf5bdd9caef491221c711af43720bfaed796eaaac27978c13483a  release/kernels/rolimit.sv-hosted.log
41123c753f5047985ae83dfcac52616c0dbcc8beedabaee36a9ee5fed37078a5  release/kernels/roload.by_instr.json.gz
5c83620d15760d6420ef43d348a07d9fbb1e69ae8abb3deda574d07b30b6806d  release/kernels/roload.by_unit.json.gz
4cd5cd76087920f17bdefc5b4c0e5fe479a7e1c6bba275fa5cd036d70a103506  release/kernels/roload.ccvtrace
027eb07198b480e2960677304e96fecd2a087f83dab4380419d858b118136bd3  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
ed815f4c74f75040981c6edad3fa0172fd4783303cc2c63162d372063bfec07d  release/kernels/roload.sv-hosted.log
1a441b130a9d6d3c5a2693b2fa442acb2c0bf31c68757f96f6d06e1da29dcbbe  release/kernels/rope.by_instr.json.gz
bc6570963469ace84941e6301783e6485f29882ca67f49e6fa2d2038e7446931  release/kernels/rope.by_unit.json.gz
f47f1e35a51cda07625a16e0085f31e5bf885de417fa59d7e1eb1012a1ded1b0  release/kernels/rope.ccvtrace.gz
895065d36cb2ccd16382fe208730b6af2ed9f4290722bca7516de061e2672945  release/kernels/rope.log
d55f9efae392dc8877c102c01c0810e7654b666b6ede386328108164c6cf88f3  release/kernels/rope.oracle.jsonl
0e86618cc584b9c605cf69471d55a1bdfcf4583821cc06c25ca198aa55622ab8  release/kernels/rope.sv-hosted.log
e21ba9f7ce9ec3b9433d8fa3c67d3cd5e8d865159bf83057bf42490c02a31eee  release/kernels/ropediv.by_instr.json.gz
8f54ee044c7932b7faf1f1c1832ccd3ee0b384f746fe33d386a31454d4172287  release/kernels/ropediv.by_unit.json.gz
6729226b9ba1e3c04f8423efd7203bb44d866d5e6a3f122d045a29a3cf81ad81  release/kernels/ropediv.ccvtrace.gz
3d6f977f33fe09065dab4c531ffad81fd2948f57510afbd84301a1cfcb2344c7  release/kernels/ropediv.log
10c0ec6ec18b7b44638c790033109198c079d07c1537bf193353ccedd00a920f  release/kernels/ropediv.oracle.jsonl
9f226b534d6b5763cc53fa128c339c52ae9c08827938ba445b9a233e6c728319  release/kernels/ropediv.sv-hosted.log
7d24962a53d26e1af9d15e07f1447e830664b17659ef5ee663fab2c4a4fb92c6  release/kernels/sel.by_instr.json.gz
b013ff814da0cdd473b7eb6437a080bc5553364614d75f5c779ca510feed1383  release/kernels/sel.by_unit.json.gz
6028799914dfb07057d86c6627d9be26beb6326b32d05aff868aafb6440f1a1c  release/kernels/sel.ccvtrace
0b3c48296ca9b182b8b39f762867e84c73eaf6474f56c1ba0d1f8ba95ecd7ec9  release/kernels/sel.log
87f6a81e8afa004c8039bf2f61c90176fcf29ab29bb17ac44aa016a5cc8438fe  release/kernels/sel.oracle.jsonl
c9d2cecf5fdbc6ae9748ba5ba34f99c159d0b37483181215c4da9949a7f6f750  release/kernels/sel.sv-hosted.log
c3d35f9d3a738002a8ce9aea1874452c2cd617f06b41b4bdc415bcd72d30ef29  release/kernels/sized.by_instr.json.gz
eaf1755a90af2061f59b0ce5312bbaf0a26403b3c9332899c0f2b9ed5c012d1d  release/kernels/sized.by_unit.json.gz
9df44d77d6972511d08aaa69bd6156512b7d7e8d2004a82a3d82e1589e2e5fc7  release/kernels/sized.ccvtrace
c4a47d37add0edcee1450a6dceb3cfcaa4943edf7b6c798d68500e76906cde9b  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
1a888c51af8fce970f63ca4dbf515bb85a39ce8ca549e630d8e576258fd673b3  release/kernels/sized.sv-hosted.log
831c39c65b6874fdc42068acc57fae8e7ddd83fddcc24a3286d393a1e76603df  release/kernels/slotform.by_instr.json.gz
eea5923c0f3bed30c31c05e01668a65cd7a8838cb02742e1f4f1ffad78997827  release/kernels/slotform.by_unit.json.gz
e2503f714e7db7e00722389e110bab2cf0e9b68bf433ff75a29c7d96ec63ef2c  release/kernels/slotform.ccvtrace
a968bf785e907665bc26b5ab11aeb629167090c0764ae1391bed74e00a5026ab  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
f54c8a1c60ec460be8eff1178a83355deb0151b085ad6148b36c174185c8be6a  release/kernels/slotform.sv-hosted.log
3faf71e3608ad2e89f67e8e83c6fd55b582811efe07c202222f34574d896a600  release/kernels/spinwait.by_instr.json.gz
3792f9238d849a58f7f267c784e39e3b608a548e4ec47bd5eea8b3420bda05dd  release/kernels/spinwait.by_unit.json.gz
01b1b509918f18669ebbd73fab5db8e9c597012b286b57d0b33df0676da977b6  release/kernels/spinwait.ccvtrace.gz
94bb640edea6633cf041317b42edbca75cad4d4f06bf38b50e38912d41f53ab2  release/kernels/spinwait.log
868920637236c878b33779bd450439466fc3626996a3164573dc11d437d5c709  release/kernels/spinwait.oracle.jsonl
d0c87421c5426f09d25d70459beec8f4dac94d1c3a06cd079a5fcbea24358173  release/kernels/spinwait.sv-hosted.log
6d39ba47c8040ef2640fd11182411e54c4f8aeb6277403f7478b2246ae2d7ab3  release/kernels/spmbank.by_instr.json.gz
f7120b896b0612f24dbf9c28086c9b875488d50ad40130447fa99228f98dd6f7  release/kernels/spmbank.by_unit.json.gz
2a946f980c691a63425b735d72ed6b1776912f096f37dca911f8dbdf761e3f2c  release/kernels/spmbank.ccvtrace
0845d4f0903efb577644a7e70dd8d4398930a046769110b812db441a172fd300  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
5240ce386049c9a02b5014fa68be7a7e9b750f099d34a9a89ef96cec5bd97378  release/kernels/spmbank.sv-hosted.log
d0c5d9865477f7d14abac06a94fd18a83141d5855f71751d143b578bca89f61c  release/kernels/spmlast.by_instr.json.gz
ec0fa93699f32e2336f0515116213073af51c26993b79e7cc2e30595bbcbb951  release/kernels/spmlast.by_unit.json.gz
7f66707b4469dea312de86e6ed8a49cb04c9d7f718aafa6b32a8e4033928c687  release/kernels/spmlast.ccvtrace
964965de3b83b2fd16883aae43345e4e23b5b6e39bcb137d31ed5ae3df9a60ee  release/kernels/spmlast.log
058bd26df96d7abac4295d031ab57caba454dd288a7dc17e70f3a95259914bff  release/kernels/spmlast.oracle.jsonl
d6e60500698ccabbddb3b38fd57db1cff3a219b54c49305d46e9d68820872a7d  release/kernels/spmlast.sv-hosted.log
5ef00225eb7e8ad230a6d9696131fef2db1c73a532e878dad74f6b7660fd1e97  release/kernels/spmrmw.by_instr.json.gz
a3c22bac325e17464fce2b867d288ccfb75edc5f433626c98137994cfea0822e  release/kernels/spmrmw.by_unit.json.gz
d63d5ab310d032118a3331c3cd9535dba42f95a657beea7c1e8bd8195fbf7505  release/kernels/spmrmw.ccvtrace
efa707dae6778758eb78f7a92e6e0911ad948a72a69e62c3cabf6e4223cf6bc1  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
4b42e8b1b887d66b775686b8b72313892da180373b42e7734e7916f33d75725e  release/kernels/spmrmw.sv-hosted.log
383f2049d9ca6cda2f37c2fbe82d81258560df1bd8271853a40bde0b33f3fd3b  release/kernels/srd.by_instr.json.gz
7109ac18467fe8d50bc38e29987e3deee3ef4a855e39b1ae79819ec70b61dc28  release/kernels/srd.by_unit.json.gz
fc5e6f6d51cb0bd82e6a863b49f375c6ff50d3c1975b977a6c6da6c79c2197e9  release/kernels/srd.ccvtrace
f4dd1d8f2ee88dfd33e6a33369d3909f5748f290c5b2487019d3d107cfad36e2  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
d1466adb7824015458508f402a21bed1a13aba816abe865e014db2d9a7932b5b  release/kernels/srd.sv-hosted.log
7ead7b5dddccf4cf7881f080134a8c74dce26145280739c04f85d081327b291a  release/kernels/stall.by_instr.json.gz
e599df97992bde0ecd3a5fb2799afb07eccd1e8ca55c8d11fdda4a100f280b94  release/kernels/stall.by_unit.json.gz
2bcdd481272236e1bb6341fd87c4677627a25fabe91124a6a69d343f438dc920  release/kernels/stall.ccvtrace.gz
6156c8f95364bbe4804073a240c3881099880e1e6b82512ef6178aa729fcceb6  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
a24451be51c30439caeb921b8fdb46aec4a5a73735a22192517ec442be5334ed  release/kernels/stall.sv-hosted.log
1e283ac3b1b9f7694153f2a1a4797df2492068bdfd4aaf5304fa303f8a0880fa  release/kernels/stream.by_instr.json.gz
13f9bb8f63e611e9862a7419e2cf8a93268093635228b6c0522485f4b66446d6  release/kernels/stream.by_unit.json.gz
ec29ed4f0a721216bbf78d7bdda30b2bbaa92dc293dfb0d5c8c76fbb87297112  release/kernels/stream.ccvtrace.gz
012762162f99bbecd095f78bffdd9b7d0e6c047b63b5204fffe4d986695e6f30  release/kernels/stream.log
889029a6efd1eb4fe5ba22a085974ff59107044c44255cc3de5c186597612098  release/kernels/stream.oracle.jsonl
00a957155172632540e411c7b3290c4864f3cb3b51b084bf125516bc8d8730c4  release/kernels/stream.sv-hosted.log
30f4771c2b3bd92c70e46e653c4cbb3ab45f8253620713dc5cdaf6568322a9cf  release/kernels/swap.by_instr.json.gz
bdb4e7a6b0613c20ab92d745b037f161ae82fbd0a46b7b449e822bf5c013f764  release/kernels/swap.by_unit.json.gz
83658cb924fe4ad80ebd65c3ae2acfa7cc49ec92e74e52a80e1eb3ae4d824116  release/kernels/swap.ccvtrace.gz
3921474f3c8e4dc87ea4a0f4097ac75dfeb6fad2a028af257cc2cda38d547cde  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
768e7df4cefc3df333879ed489b77ecb824975f6e937fbb39c3d4320cc545713  release/kernels/swap.sv-hosted.log
a37fe41213de74bde97b5696bcf82f4a998d129da9f83d537c624ddc85ed2606  release/kernels/transp4.by_instr.json.gz
8bb04ee6643fb6e27407155c8f1d43fdfd5c056ca9bc281600dbdf876a5b5ce1  release/kernels/transp4.by_unit.json.gz
26b143b3603bd3f4a2d81ea67e60100229bcf15df4a7fe2abcaac022c36924a2  release/kernels/transp4.ccvtrace.gz
1828cff389160ef110ab2350a958d8ee8435cf7f540d70d72e5d86cdd6178b60  release/kernels/transp4.log
06396ace3ac19677fd39c700e408606e5bdbacb24997d663bbe8872e63dd74fc  release/kernels/transp4.oracle.jsonl
847525b74f4e5208f21ef6166da6a85f0c45834c2e27ca7df201a0ffff356f75  release/kernels/transp4.sv-hosted.log
041e7c459b7ae882d438cb4d3b2e8df2809d4feb44f4ffef183cf573d555fcb7  release/kernels/unal.by_instr.json.gz
bbfb25ac93ba39441b619b48e42d378b1590276773200281c7c898b554017339  release/kernels/unal.by_unit.json.gz
2e7d6c0e6c7ff9923a172e0146da17f35ff7fa54de36680b02f7080cdbec3d30  release/kernels/unal.ccvtrace
6a7f28fd90a364d378d6d30611b3497a54f591ff77d52b56aba8d8291dfbf752  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
977be91248dde5472f4dbab62fbfe7fdc9b4810e86242b554fe978e0d5a960d7  release/kernels/unal.sv-hosted.log
2a281a6242ba237a5a4d41bd25614d5c3edff8fa19cc7127c9786efcb8cdbfe3  release/kernels/vadd.by_instr.json.gz
677e3128ee81367edb8b0b5e89187094b0874534523cf78dbe7cd1239a59769d  release/kernels/vadd.by_unit.json.gz
4a2a5b917c688a389deeb196fa30c0eb73c91519ffad4623a8fa6fee981b3664  release/kernels/vadd.ccvtrace
11b04a4f87b1613c8b6175e9f7a7eee158c6995c85f0b08618b82e481afd2efb  release/kernels/vadd.log
0276b6d0611a4bbcdc004ab3987214aea138245bc7217504147331689a9c0880  release/kernels/vadd.oracle.jsonl
cf6f08eca2841813de5245c3daafbe768c95f687d8f6124c92889c7faa402385  release/kernels/vadd.sv-hosted.log
486ccfba5276a521c3f3a9f9444f3617cdf91e1f55d03d65872c065a9e3cd401  release/kernels/vadd4.by_instr.json.gz
b6490c516d0bba40cc64874b8fb7b2bf3f079868c99539a4068227db76d65984  release/kernels/vadd4.by_unit.json.gz
5d1617a6c2e4c0d6e5fc75892d1b68d0b1beb4761581105fa4b4306ebd30c99d  release/kernels/vadd4.ccvtrace.gz
a99b2db054c714dc04f2217fce79696896d57212ff0b13db16f9ce3319e4b6ae  release/kernels/vadd4.log
225aa18fc9f38aa9ad615aa11de254337d59fa705877553d873062c68366e0db  release/kernels/vadd4.oracle.jsonl
36c786937982b3be0b8c38b94caf2aa7d27a0df757df773690683c0a65bcca3f  release/kernels/vadd4.sv-hosted.log
1deb97c18476ceacd3e6d44796a05fd5410c8016f9083c32ebec5a726cbb6a04  release/kernels/vadd6.by_instr.json.gz
ed0534832d5c4cc10ae8efdc58c2326d2883a4b5ce4e5ca19ec8fe97eb612dbc  release/kernels/vadd6.by_unit.json.gz
4fa836c48e470f51d99fe6946db098739b5c4735c1c4a72c096eb3b88f538e3d  release/kernels/vadd6.ccvtrace.gz
b68b26f8920663d876808d048974255e1a2ce4ec6c8c496cfa30f34c7fb911ac  release/kernels/vadd6.log
10335385a8b6359c5e8310565561a4a5febfe318ef4ea0a6e537be2d372c54f4  release/kernels/vadd6.oracle.jsonl
a5a0a8a751ed11a72095f58a16b12e957c486edf9c0cb721f3897152059dd618  release/kernels/vadd6.sv-hosted.log
bc6764859a8d34133bac01c5e64baf5174afc92fcf6b3c30f0d013a6a6af02ac  release/kernels/vaddslow.by_instr.json.gz
f134ae45433828fcf3ddd8e8a68abb62dc831d7ac95a3044f79c5446af5149ab  release/kernels/vaddslow.by_unit.json.gz
35fe013e5be4ba046a56bca95dba14b306b25ee88ec62531c0665e3644e75ee8  release/kernels/vaddslow.ccvtrace
1e7880d8f9950e5e2b104029d562089f4ac9b229b2099d6e338ff1fae7157a96  release/kernels/vaddslow.log
e9e6218e8b8450e9f9ff6b39d659c994a1e51c527a0c5bd10d18b5658ae0e344  release/kernels/vaddslow.oracle.jsonl
bffe4a21da913d37b67cdf1deffcefcbf9d0619c2c30ac1c390d6c9554f12599  release/kernels/vaddslow.sv-hosted.log
b26e6b623eb916b71345d30dc82ef9bf4a33e476baa0ba0cb870a7016ee238a9  release/kernels/waypred.by_instr.json.gz
7babdfffe3bb3e4ad1566e0c54fbe2db1bd292c307d1815ae64f6ac6f92e04a0  release/kernels/waypred.by_unit.json.gz
8f76cb9e5b6490bbd81a4968132be14255de405feaa66bd817e59c3db2c065a0  release/kernels/waypred.ccvtrace
73729ba94d65ce5dbdd0c410f8ba19741a4b5150b2a876d1fd11b3b204944636  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
3dcaba970162a7c65f068475e3a69e94633857976b92d4546341c31c59e4fbf3  release/kernels/waypred.sv-hosted.log
f0d7d3c30249428d9e546ee22e8f387c9bca8b93f15511a65b2141462f04d564  release/verify.log
692e1dfa6d6d734c6a09e89cd0ddf512135aa1a8b07c26617faf360b865e49e3  release/wiring.txt
```
