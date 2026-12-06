# Snapshot snapshot-2026-12-06-cb08321

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-b38c7f66-le34d0` at `cb08321ab245baf514d0ffd927cf55607bbd6234`, and this branch is rebuilt from source by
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
| Source | `ccr-b38c7f66-le34d0` @ `cb08321ab245baf514d0ffd927cf55607bbd6234` |
| Built | 2026-12-06 (UTC) |
| Gate | `tools/verify.sh`: PASS |
| Compiler snapshot | custom-cuda-complier `release` @ `6536de5f5d05ad97251228529564839c19c15a30` (source `73adccc2c849f1b84098815f3e260eb6df5dc247`) |
| Verilator | Verilator 5.052 2026-09-05 rev v5.052 |
| Icarus | Icarus Verilog version 12.0 (stable) () |
| Yosys | Yosys 0.33 (git sha1 2584903a060) |

## Kernels

| Kernel | Result |
|---|---|
| `addrhigh` | `name=addrhigh finished=1 cycles=1258 from_fetch=186 retired=5 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/67 violations=0` |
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
| `predkill` | `name=predkill finished=1 cycles=2389 from_fetch=1317 retired=23 issue_groups=24 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/67 violations=0` |
| `predlane` | `name=predlane finished=1 cycles=1969 from_fetch=897 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/67 violations=0` |
| `predmerge` | `name=predmerge finished=1 cycles=1981 from_fetch=909 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/67 violations=0` |
| `predspill` | `name=predspill finished=1 cycles=2135 from_fetch=1063 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/67 violations=0` |
| `predswap` | `name=predswap finished=1 cycles=2359 from_fetch=1287 retired=46 issue_groups=46 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/67 violations=0` |
| `privwin` | `name=privwin finished=1 cycles=1331 from_fetch=259 retired=52 issue_groups=52 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/67 violations=0` |
| `provswap` | `name=provswap finished=1 cycles=3276 from_fetch=2204 retired=978 issue_groups=978 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=53/67 violations=0` |
| `retmiss` | `name=retmiss finished=1 cycles=1358 from_fetch=286 retired=19 issue_groups=19 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/67 violations=0` |
| `roconst` | `name=roconst finished=1 cycles=1251 from_fetch=179 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/67 violations=0` |
| `rogated` | `name=rogated finished=1 cycles=1271 from_fetch=199 retired=7 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/67 violations=0` |
| `rokill` | `name=rokill finished=1 cycles=1664 from_fetch=592 retired=41 issue_groups=4536 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/67 violations=0` |
| `rokilllane` | `name=rokilllane finished=1 cycles=2776 from_fetch=1704 retired=924 issue_groups=10674 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/67 violations=0` |
| `rolaunch` | `name=rolaunch finished=1 cycles=1249 from_fetch=177 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/67 violations=0` |
| `rolimit` | `name=rolimit finished=1 cycles=1251 from_fetch=179 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/67 violations=0` |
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
22ac6189d08b26450b086e4503530b3f345fa81bd5afa51e48e7705758903857  release/kernels/addrhigh.by_instr.json.gz
aa59e33a4f1013150f01e684f3dd352df19e3c96429169c4ca62ceb97efb78ae  release/kernels/addrhigh.by_unit.json.gz
06f66445abd21de1ec852266661f6e65e7d3a28663d2cd6f536a2a06c6337f63  release/kernels/addrhigh.ccvtrace
5d2883fd7816fb63fb93027579895576421864c272282600fa544befbcb9db0f  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
441c0c54b22804923839c830cf88fd8987bcf9a35a98b49e9358f8687fb78030  release/kernels/addrhigh.sv-hosted.log
ffa83d09de6e8b729e1ab9e1b9322a738b5aa7eb9949e47361c86893f9ae19b4  release/kernels/addrlimit.by_instr.json
07a20576bf547d24c4e1a8245f0da3ce07ddd59bafefbe7741907e1451d36485  release/kernels/addrlimit.by_unit.json
c9ff3b94981c221a996a76783c54a715111950d3adb1d7f31e813338bbe0bd37  release/kernels/addrlimit.ccvtrace
786e4fbbc4156bbd8452388fe8cd4580b2dbe44c9319d2ecccd4448a4acad895  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
a30d39c247901a6e1bcc7383269d70c19331a93aacdec32f4a8a2e79dc96fb9c  release/kernels/addrlimit.sv-hosted.log
d6dc73e287ad7016aad5b9ebbd05f4f3ba4caf1c89531360e9d7e517a2a282dd  release/kernels/addrneg.by_instr.json
17ff575a0a7566d22855b8d35cd9f6ede86f4d404a804841583917e725e0348c  release/kernels/addrneg.by_unit.json
8157da7cb85a28030ae7364297ccac7d5d21ea3731d1cba6bdbcb9576c8520c6  release/kernels/addrneg.ccvtrace
e983800c48df20a5a7f7f0e63640f2a6862d5fd04fe9136f32109da17e69e890  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
92fe8a8382a18ecc75e850fc4fb125bcb212a5e2da8e49a53891c343c07abce8  release/kernels/addrneg.sv-hosted.log
407ceb5ffe072b3876f58d69cd4b5acd40f3cf34cdb1c5dab8e7adf6ee657055  release/kernels/atom.by_instr.json.gz
1018adb4b97f36d0dba68b88ee7ad857f0b056f8234ab5948dec04c1f8c1a381  release/kernels/atom.by_unit.json.gz
35de8ff72abe6b69918b98cdf0f5bb16ecf98ab7be10b0e03ce66b97d826e63e  release/kernels/atom.ccvtrace.gz
ba1e8f6fc2a4a6bf440d7d6a23b6e108742388826dbf9ac16134567eebd688ac  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
5fb44ca7f95b8e8f7700016247097d91ddd03ae0f6043d1bad234ac9d5fe05f2  release/kernels/atom.sv-hosted.log
4cc9973d659bae2db839d9bb9893223afe3f31298857d00a0a9200741ce0fe6e  release/kernels/atomf.by_instr.json.gz
2ad52bedab1a7a84db06d294a524a1dff7f0c0fa28c14f209e6d79108cc91f16  release/kernels/atomf.by_unit.json.gz
43da3fb4a57f83b0bb762c1170c6652fa0cdf6a92c40f488a4fa629ab62ea050  release/kernels/atomf.ccvtrace.gz
98e42096a8fe4b4bd46e0875fe607a7d596f825ceb2cec02e7cec7e54c948780  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
09161eb638aa527926d0e226e5f9057dc98d60ca8410cd261cfdc470cc0622a2  release/kernels/atomf.sv-hosted.log
da4b3c8e0927044c3cf222e9cc2bac3b5df8a43ded71379670f4d55d4d49544b  release/kernels/atomkill.by_instr.json.gz
0a3ce508cb78528aaaa04102bcfea5f81f502c5936c062b9076785c0f2c4d5b7  release/kernels/atomkill.by_unit.json.gz
2f4070acd31cfde4b70a179c7abad2a5832c7fdc19f91574887cf07226ed4f65  release/kernels/atomkill.ccvtrace.gz
09f96ff7b9f23d07e5a7cdbd563652b3a5a9c1daf2b6cc41f4516ef1267da263  release/kernels/atomkill.log
af49c708be9f10b75777674a665ac2bbc0e60939fc65ac2cb25ccddd030125e2  release/kernels/atomkill.oracle.jsonl
e5db7ab250b29f3e8ea3faf25a4aea6f81447e33380fac538991b2a67c2bb759  release/kernels/atomkill.sv-hosted.log
5ae39ad140b1bb71cf7cff06d42a0c989df64983cae6e7f61acc5f33830b351c  release/kernels/borrow.by_instr.json.gz
2319b2cb4bd92e8c5297610d68d50d0d292306c325078fc58627b0753f059dba  release/kernels/borrow.by_unit.json.gz
19a16adb37c95d774bf53c5d332b816e2ecb36af35312357bda973983151d5e1  release/kernels/borrow.ccvtrace
55e59b4152b5fb55fe56665399242ebda1a0cb9bb4dfe03e0c18d5bc0abeb57a  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
f7980334e493dce208cf12cf0267bbba5f6194b97bb38060fe207596891d3c56  release/kernels/borrow.sv-hosted.log
71d3a6552c1b768bff118b4728de669495056dbebe389a46ff59bd7935637788  release/kernels/brs.by_instr.json.gz
d28792fbe0d5bce0a77dd87d837eec9ebadad320efe9a761a3a112a24c334030  release/kernels/brs.by_unit.json.gz
ee637a67723e2a5c3012fe696f5544108f5c59ebcc42ebf744e2ea17e3458651  release/kernels/brs.ccvtrace
2fc0e5f258a3bcba3906d3f81e9563400d40dbf53ebcf6c0229ae41264a0ab6c  release/kernels/brs.log
e3c1cb3379580cf1aae44e8ddc8e846ef6fd661a573cfe0a8d4444b18a14dc56  release/kernels/brs.oracle.jsonl
d2c91051c7ef9fbb23d6c2f7f15b11b01287d57d28f51996d34ffdcf166f72c7  release/kernels/brs.sv-hosted.log
97c38ca0766c503cf02f224fd0f709db1b55808c2731d8f09250af9e58adaae3  release/kernels/byp.by_instr.json.gz
26d26cfd0cb47f5d833197f58b5c90291fc198a4d3142e80978edde488f0e375  release/kernels/byp.by_unit.json.gz
b3759350101439e00e6a882570af33463ac6efabfe02e75c597c6830de78470c  release/kernels/byp.ccvtrace
bf7361e927612d927a20fb39cf46acfaf3c6e82badd380d3469946c340032bc4  release/kernels/byp.log
5a03dfa4f3603fef49f1e3639e74e34152ca3ca5ef8e41eb959f8323040fa2d5  release/kernels/byp.oracle.jsonl
880a6c66be62b99a148008cf78a759b616b466c1180bad0839f4544ec5f991a3  release/kernels/byp.sv-hosted.log
6db663d3e68e7f9bc0aab3c3ccf0fb072178b6f2c54334518d017d032b99309d  release/kernels/callret.by_instr.json.gz
d808d9054591e4f383cfe06108c267bb3dd8b56343171c2b786be81201182dd9  release/kernels/callret.by_unit.json.gz
2bea1b7e8d9e37bb425be4a29e1abd6504abb58fc213a13338a3e1cd91fb0e12  release/kernels/callret.ccvtrace
536d55f4c5a8f023a16d61544f93d3d52456972c7b392dc61c3c0f33125e4d80  release/kernels/callret.log
9b1d1b50b527f732362f837250aa2f26dabf3e76e16a4794856ebd8f105635b8  release/kernels/callret.oracle.jsonl
32ec15e7450d1de24027bf7537b8d4d3b84e70a7083c1d9dee08775c73295d61  release/kernels/callret.sv-hosted.log
2e4dc67bead3ca25e89298a669ec0c51ca7c2c77aef00fb4fc21ceeeb51611ac  release/kernels/cas.by_instr.json.gz
502b14f7f786172c31c8ee994560ec2c871944cba9d291264eda8d2f42870a95  release/kernels/cas.by_unit.json.gz
11db8526386bbdf219b70c36860bcc08020312178618b3f0314ac64a0ee2a338  release/kernels/cas.ccvtrace.gz
391e48ecc6c6ce4b052783c1de03ddee6d0501308c4b4e82d0f6b874baf9d0a1  release/kernels/cas.log
0ab31a9443336fe5d08e1a5fa5fcba3bc279b19022f7c5007908d39d8ef39536  release/kernels/cas.oracle.jsonl
83eb2af2b5c18f33795e46d8a8b14a6bc70c125e7b61e03d7ce3b40185bcaf91  release/kernels/cas.sv-hosted.log
2174840f187caf44cc3599b35059758e3e0eafcd41914179c4f8312254e353a5  release/kernels/chains.by_instr.json.gz
4dcc5a6ec2e0a2725a9b461e7a3b58c27f80e095b4437be89d267c4452a09066  release/kernels/chains.by_unit.json.gz
63ae124445d211fafd092a64ab417f1906d32872b97eede91806c2080e3cb920  release/kernels/chains.ccvtrace
76aca3c1fe91d12da1d6070b369d62d6604e2a11b2f8b58ef123baa8f6ccd6d2  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
76b0c4db365711deffad5c372aa3cb1c3dfb9d62a91c6bf8dad9fc635eed4b27  release/kernels/chains.sv-hosted.log
9e40134710983e7ba1a0ee1ba10e7d3fdd961b04926a1d6082e11b9e00ecf558  release/kernels/coll.by_instr.json.gz
15c322396a661c698ec7d6a24c68f52e5235dcbac94a5cf4ac3758b8eadb9b18  release/kernels/coll.by_unit.json.gz
2b42c7537c73670dac9e9ae5c40bf84e8e77e5a6cb9a5f3fb9f31f3bdbbbba54  release/kernels/coll.ccvtrace
860f7ecaa04899bebcca77635ccb04150524a88090947693596c0a5ed47f225a  release/kernels/coll.log
dd718d23c88df5dc7d92b055d8542865aa0e029118486af127312a8a578cfcbc  release/kernels/coll.oracle.jsonl
e53dd7d79ccbba3469dbbe242101aad5db6bc361ef9089ee7ef814fd9da88ba3  release/kernels/coll.sv-hosted.log
937e64e06d45f036528f996e14f074da0dcbc18b65666ff1933fc7ed8f24a671  release/kernels/div.by_instr.json.gz
a565dd1804e626c9a62b5f0f4a95bc06d2b1d0f3ed7c592fb16225d3ad08c305  release/kernels/div.by_unit.json.gz
2580ee016bc1ca8c1f9d3dae54e738931b69e5461e9e04a62aa4135cc77c935d  release/kernels/div.ccvtrace.gz
24552ff5d2be3cff11b06b2299d0e1cab9f1d6ffb5f84a858cb75d676f213ed6  release/kernels/div.log
71a567b85cf85622631490187563de9a5661099c78a590adff4ed0a0c3d24c16  release/kernels/div.oracle.jsonl
c1eda4955482e53cf2eba52f0c2d618c3d2a10959d5fd3d468cc18da8ad9660a  release/kernels/div.sv-hosted.log
5c19c5d11898717f24b5fc91d494afb4e24306333fc57719e3799c894a8b3481  release/kernels/divchw.by_instr.json.gz
761e5b035f2d177649fe1d83c16e8e4ac0f94bb5ca1a2dbe4e02988a372f58c4  release/kernels/divchw.by_unit.json.gz
bee6b3f7d1f6c2b2ab2877e67c951ad264aa653435fecea4f60ab214324bba30  release/kernels/divchw.ccvtrace
76246feae939075b5fad740a529140b5df6818a3bcdc06474da3eef1fe7adf5c  release/kernels/divchw.log
58a541797f7a2df0a1c7528ae6a3edec212db90c7d3eb20656806f38b5c10b3d  release/kernels/divchw.oracle.jsonl
56cd7efd76e155ccb2bbdecaa772995874851274ae6d437a33c50259483139a9  release/kernels/divchw.sv-hosted.log
b076602219741adddc8289a0cd6b2dde698e5be9f6b6973976caeebe6e09fb7b  release/kernels/divtail.by_instr.json.gz
5aa4fe5b4cdd92ebc18f308e6e219d370d979572cfc2754e34f087daf04c88c1  release/kernels/divtail.by_unit.json.gz
ca2fa5775c49c8bf7002448a95657606b532f145daafcc7bf0cfb13192b4946e  release/kernels/divtail.ccvtrace.gz
926c0f3319cdff1f9989ad482c133773e82168aa209ab6460578e54c47840de2  release/kernels/divtail.log
75f11a75c9b3b336e446140af4579f05b46c363a76b7aab3ec88154a07ba097d  release/kernels/divtail.oracle.jsonl
b7475db07423f085d6fcb4dc408ccc4434d3d8b858c9776ba4984a240bf5fda3  release/kernels/divtail.sv-hosted.log
2bb4f157d81e656181e55bba6ca95817a6b5561a76e6a29af366b15a18bc1b59  release/kernels/divtail2.by_instr.json.gz
2ee2e6105e0f3bea67151ac72a2a86d5b50740eea63b66c8d6a7d05df0371c6f  release/kernels/divtail2.by_unit.json.gz
b6665cded21e2134c095cc6ecb952b98af7d356d87f517348b20c596e9be8ba2  release/kernels/divtail2.ccvtrace.gz
84649a6dbc7b1ad2e0390c689172c2edec739d1e28188141bc3d195adb859900  release/kernels/divtail2.log
b2db6b05eb6cf4a0a7677e31d0c6c2952d5cab49d353f0bb1883fe0b2a20ed14  release/kernels/divtail2.oracle.jsonl
8ab880c558fa47229a59c58fd3ff87107fc2ac227c6d5ab867b536f0f9c32739  release/kernels/divtail2.sv-hosted.log
a4b3e793e7a46f8627cc16b8c74101f9f2793a4803ad7810f490b2d687963bf9  release/kernels/fence.by_instr.json
7df5080d3ad772fbb0902ff72fffabc2cf397b71f5e27cafd93a4997dafe9315  release/kernels/fence.by_unit.json.gz
d836c57cbf06a5ed5502d2e3c95a7cdbdb799949bebde00edec3b70def8f09f8  release/kernels/fence.ccvtrace
fe694c5024fc99f0bc93e707b279c0b36b8e493e234d7fdf0bbb446f57f0bc3f  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
544788969fcbf907ec9aacf46859c6368271ddf5b3f98fdf6de63b0eca8edf8f  release/kernels/fence.sv-hosted.log
9c7c9e4a4308917506d9ac83e3793c41754d78ee62a3970f7788ca215bd095e5  release/kernels/gather.by_instr.json.gz
a3e39216b945a9e9f27acc7dc8aef403eb0541da19c364328609e1dacfeb927a  release/kernels/gather.by_unit.json.gz
fa5daec677c616b4e5643c5f2ae386718a356042df909aa778035729e36be145  release/kernels/gather.ccvtrace
1924c5a812ed55b8d8d2b66935fd3a9056bdd2cc66821adced234948fc2ae1e7  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
952901bcddc8d95a9497fa384750a9e16125b64bcc95e8959a1eb26d0fd1029e  release/kernels/gather.sv-hosted.log
02ccecdee40322c368f35ac7c4627535eaf4f537bfd442b7080e60bd7a1ea5bc  release/kernels/hit.by_instr.json.gz
641489adc3ca10ba8de22a3b901f1c386da925f98b02b42d3cc5c2009ea717eb  release/kernels/hit.by_unit.json.gz
25829ff0edab2e490b8864261bc6c0c6914d6f6402c40c493a2fdd9e66a4b96a  release/kernels/hit.ccvtrace
fe55976fca6d2a290d5a073d9aad127c63d4a78e759df649fcff75a8a37e2f01  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
1c4a963d61f9ccdb71f9ff38bfe0f3dbdb7d3132c0ee2236a72a8394fbde7b20  release/kernels/hit.sv-hosted.log
328a5e411418872dd7a2319bec80ca5cf05f10e39bfe615822983be951a4b90e  release/kernels/lanectx.by_instr.json.gz
c0a7eb9e17365d9b653cff87889952ee8ba0fa0100122db01c0baa4979159038  release/kernels/lanectx.by_unit.json.gz
273dbdec5c988942e37a7f809de8af5d251c7cf4e6753f90da19ddb163c666ac  release/kernels/lanectx.ccvtrace
9b2854e3b42da2180c33d58c830bb3104299a30a1f1cdd0221588be4684b9301  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
e2b13188fdad199a48f41f254c766487579a20d65504d638ad4c15854013abaf  release/kernels/lanectx.sv-hosted.log
86f233db113a0c96b11c6b1026538681feb8cebb8b8c4a42b9dad566cd086e7e  release/kernels/lanectx2.by_instr.json.gz
3ed159bf4608238f757eb9876c330383eb9d87735f57b6d6ab0015294cf79652  release/kernels/lanectx2.by_unit.json.gz
d059b7beefd04a7ef91d4908eb3d60c745ef91faf5110ce1c9b8924fa4a126f4  release/kernels/lanectx2.ccvtrace
325a637e5a9a8cb5219636d9b09f9faf771137e6befff41f3a15bc9c11c45aa1  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
ba051531df672cbbc213bf7a3234edefdd8444f68efa54945e6a03111e8de94e  release/kernels/lanectx2.sv-hosted.log
244af0bda8ea450d7e06df192b28f6b569857f5063d346829f6dedfde1adc889  release/kernels/late.by_instr.json.gz
428cd57237ace9d790dc9c30996f1b546ef33c0fabf6c9666ede0f42adcfac8e  release/kernels/late.by_unit.json.gz
81cba8be21206d8146f156a7e50f88d0313f2325da99a87bf61fd821f1707487  release/kernels/late.ccvtrace
746e1afb7af07a507771447140bcbcc4a8e975f7c3920ef2f3fafcd39cf6850f  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
ddd58e06f8ef80d55504f4c9428f0f08cd99d18d1f29d1c412ca58d9516456d9  release/kernels/late.sv-hosted.log
ca1acfe65ab58eb83fc03d4156a9d88b05d8e9e2cdc4e425ac573d2c45840021  release/kernels/ldpar.by_instr.json.gz
3d79e2ace22732a150d54cd5065fe8c83fc09f0e8602d14ce0a51071e57a101e  release/kernels/ldpar.by_unit.json.gz
58122338aca40e6643a8f9c7b23b0c1d51d4caccc8dd213e9bc2340e6589dd31  release/kernels/ldpar.ccvtrace
6f8b2b4a3cfb9c8b9dfb3f19e0422d164cfb41593319cbdb58a0008ebc587590  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
f1e00673f5fa9747a85fdda2dc20f983dff944af707f353f8583cad5b52ff346  release/kernels/ldpar.sv-hosted.log
d4e3d22e9f90f75998b814c259c7c2974457e6791a74d8ea9aa7deebe1e595b6  release/kernels/lnorm1.by_instr.json.gz
b08ce0652d49167fbe99f7b95ae3043b7f79e39375f2c923ee9525e779e66ffb  release/kernels/lnorm1.by_unit.json.gz
52baf9fe29d27b57a96cd6cb21b5efd59b07ab9356023c94fb22cadec9798bcb  release/kernels/lnorm1.ccvtrace.gz
7aae8f13c51d094a777364be9e35b4021327c0bb9854df99e49fb439f7dd48d4  release/kernels/lnorm1.log
a8d85811af988a1b9fc00db1517300af3d93ec8e589e403d3b9113fa9e0ffc86  release/kernels/lnorm1.oracle.jsonl
0849f5dc06316d1d3f39522c5868b8b2734a77e105be7d0cb4edc20c004219e0  release/kernels/lnorm1.sv-hosted.log
9bd876c797b7d13d4d1f69ff4f2f6c352f8bf12e5cbe0fcba6e0fd18763e5109  release/kernels/localsp.by_instr.json.gz
619df15f0372e9b63c7bbf16b1cdb90390d7b48741f5f53a26d3b9a34eac5444  release/kernels/localsp.by_unit.json.gz
c6506198f21963f6df9b402eb1c58ea408ce27d6f752233c65044aa814a61464  release/kernels/localsp.ccvtrace
05f0f442aaa84ea751b96e1989d45a220b676786dad425f6e1478621bf7f4dea  release/kernels/localsp.log
55e3c9f36e7f7d38c0ddd38903aff4bb4509ae862015c592e6b937ea258042ca  release/kernels/localsp.oracle.jsonl
0ec4af6923e3d3c85c9861375bcbc19f935c41869fd700fbf2c34ce6e76ef169  release/kernels/localsp.sv-hosted.log
976ffa2a887196678ed4ac30b180377c1007dd6eb2877fabe3cfa65cd63a5409  release/kernels/loop.by_instr.json.gz
c006895a184fbb65624d3a2245fe5f9a953e75f1d734df2a95945d43403dfc5a  release/kernels/loop.by_unit.json.gz
6f24e24313ab3c8a4658f313fa62cdd1741657284a0898d3433548c6049e0571  release/kernels/loop.ccvtrace.gz
540e4fe272b735f444b206b488e276eb838b969f937a824fa4930b6cf868d2d5  release/kernels/loop.log
03ce5920c06c93e93516d8e53c3f7169f14e3593de204eacceffc0b8a3e32016  release/kernels/loop.oracle.jsonl
393112cd17f32ede95c30db01f854e0e69e3e4e58e4309c49255021188217057  release/kernels/loop.sv-hosted.log
663561fdbd4d3e510f5c2388640e464b6cab4c1028d31a93176b50e9c2a203c4  release/kernels/merge.by_instr.json.gz
56f181fef17ba30d4032cf2c36ad6a5ed55c540f8b282f807669de6e25aeb379  release/kernels/merge.by_unit.json.gz
d2668403e02ad25793ed594a824b4e071f1b31b102b49b628a4600de482b3d6c  release/kernels/merge.ccvtrace
9ce85b26a3c5c8c95e60c33d330912377ff86f1733c1efd0e7705bba44aab4d7  release/kernels/merge.log
f96d28815f8756b1f5a45ded53e6170883d2dfa10f9eef0d14b8050b1318164a  release/kernels/merge.oracle.jsonl
5cdecba4a4cdd07157d7e7ed7d01a95df65ee3afb2b76a73a33fc50077653567  release/kernels/merge.sv-hosted.log
c12f379a0080547e9ef0ea8315435dcb6ee6a06b092c1d7c8a9081c87b0a5f48  release/kernels/missrun.by_instr.json.gz
c183d72a7cddce66d1a50608b2dba6b76eeffc4d690b2566ae545c1795c0f33c  release/kernels/missrun.by_unit.json.gz
a522f5f82ec0ad9a96cabeea26993ef6854de7f888c706b2c32fee396ec194e9  release/kernels/missrun.ccvtrace
546caf1fc4e570c5fa21ad8ad7d76ecf74cf90ee65ab6107e9d25c7aa886acc5  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
7613f29759ef5d39cfada1a6ecac3db7bc447e28c88242b354268acb28846e51  release/kernels/missrun.sv-hosted.log
7bf284f89d2093bf00a8c4bba71bb403ccb08eae7eeda8b1855114136dba5ee4  release/kernels/mload.by_instr.json.gz
e8d440bb0527a1a31706ba4a5e25e67bc2ecf5c92f4768fdb496ed409810ff83  release/kernels/mload.by_unit.json.gz
cd1dfb2ff29796e21606f3474d9bb8487043ec0318dfb7d92db5fb49bffebee6  release/kernels/mload.ccvtrace
cb6fcc526a1da7d62f5bb1528a38d473a9dd3218fccd175f60a4ae1bbfe0a932  release/kernels/mload.log
8000e477b9a95dfb9f0af964e8346acb9d36f1358fd06ffc4ff7cf599d2b8868  release/kernels/mload.oracle.jsonl
26ead188dc55a36924d42f0a0a88078fadfeb3152739840cb388edb085011cef  release/kernels/mload.sv-hosted.log
2495374bde209fa3d7c4b7b517aaa147b3d2cce497b9a39f683abff88cd24677  release/kernels/mlp.by_instr.json.gz
2956ada6eb6289a76740b91f2756a86d2bfddac35032c0a31d40df5909857845  release/kernels/mlp.by_unit.json.gz
566b00037131ea26ae70a5d03f1614b450adc8fa0d940a93e96a0b11db0b5f48  release/kernels/mlp.ccvtrace
72b99dc3899d8dce3bab13dfd71ed4a8a0a5be4de39b71de209d387d6ebfccd7  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
d0a125e88425fd3854e72b7ff614cbcf2ab31cf33dfc9734631c524a6cb50fe3  release/kernels/mlp.sv-hosted.log
802aadd509870d6a5eb73230ee6bb0f5cd7ee98f3ae477489ed25488b0bbf702  release/kernels/mwmiss.by_instr.json.gz
389b02be9b4f3d103c0a3436eb8cf324e1631f220564da48d5bada131b0c473e  release/kernels/mwmiss.by_unit.json.gz
3191acc092f14858d44420321cd48c1fe2da2e6f05ea0e54373d2412dd581fd9  release/kernels/mwmiss.ccvtrace.gz
bf8b0d98b5d78c73ec0ed18dcf0f8852b61decb96b49ba2a1313d0beb81552b1  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
62ee7d091209cc31464769c5afc2cd37fdb218f8d13d251b88e17db32f08a2b0  release/kernels/mwmiss.sv-hosted.log
4802f70333091ce65702cd5bb1017276c81b3f2d3191682c304e552e33befbf8  release/kernels/narrowadd.by_instr.json.gz
42f0f0dbdc5e5acdaf03bfda7f4efa19b4eb6a974e2385023c755420c7170bce  release/kernels/narrowadd.by_unit.json.gz
f20528258481b60245028623072cc47cad49297baec800bca00c8f537fcb97c2  release/kernels/narrowadd.ccvtrace
0d11c7800fac8640f01a0247011a46f9c30d078eb45b6c470bd5a8b796f061a3  release/kernels/narrowadd.log
40a2cf629853dd404bb06b4a07e35abde3d12efc13f26ffe28f923daf2994574  release/kernels/narrowadd.oracle.jsonl
c251c257e408d7d0b69264ff688c869fb5e5cf00335737c54397350e05e6ae0c  release/kernels/narrowadd.sv-hosted.log
9710c5c8fa161cbaade7f7ee514c87aa99cf76c19ec5ac11daecc33daf5d2ccf  release/kernels/pgcross.by_instr.json.gz
9de9c28123c55fd8e34e629c8179a6561e28c12083158b1397222322eeeb746c  release/kernels/pgcross.by_unit.json.gz
4fc6c822895f46f0bb6e6720501004abda4a7b689528e62458fb4177d131bed6  release/kernels/pgcross.ccvtrace
27ca0954238da5efba2d76e7f171e374e5248d40575df33089c2e400c7bedf73  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
49044b53f4aa7375b0b598cc6dc2beb578b4757730c512890179b312b873b93f  release/kernels/pgcross.sv-hosted.log
e293b51f4fd8e8db2466a5eb2f8dac18b7db8c7fd48e892d9eb1acff6c8c4c50  release/kernels/pguard.by_instr.json.gz
b0132cb2f03265c0ecd64f59faf4611df59867fb8fefe2ca659ff69c148260ae  release/kernels/pguard.by_unit.json.gz
1fa009873c82e63f95dcab89a6cd07c9fe9b575bf5dccdf0819d3128747400e9  release/kernels/pguard.ccvtrace
af7fd200ab903daf90ad8c57211e9382ed575e62fd3c6d7a2cf281ead25192a2  release/kernels/pguard.log
690e56f1cb8d97cbf67124b7dff3ad0a90cb8981814cd1709cf0cd0e035b3bd9  release/kernels/pguard.oracle.jsonl
87554a2e077c3dcef993f14369a890f031fa5653c9cdc12951584b0b0f525aa1  release/kernels/pguard.sv-hosted.log
5871e89dfd10244dd66a55e68cc19be348ac79b8f19d9e4bdebc284a2758589f  release/kernels/plog.by_instr.json.gz
1d92c56e782c06c119b65ea2a222f7e5552788fc9e3ed69c7bac3b8f76aa461d  release/kernels/plog.by_unit.json.gz
5ff13e4ca20f1b54c2a3d74158e7a4bbcf1d86fa56ee38384d9b74cebb5768cf  release/kernels/plog.ccvtrace
90025a6a84a324061dbd6d4611e41b50171925fb78edf6ca9d537ef7581cd213  release/kernels/plog.log
0c99915e2da60f4670da00504a6371d7d17701d4431e733a3ff8fa98a2030d6a  release/kernels/plog.oracle.jsonl
2a61c85cd2fe3b32aa8cc5d129f156fe1c88f31fffed01991f531b4643f7360d  release/kernels/plog.sv-hosted.log
39035545449116890e027bc52f3a81ff90e749112e1cc0ead181c20d7448b640  release/kernels/pmovdiv.by_instr.json.gz
01f1c3a5bcb6a117c049b18c764f36e21aa221ddd47824c246d6d719cb3552fe  release/kernels/pmovdiv.by_unit.json.gz
e075bfcb3ee5222f8ba915b4b36bdf7b4cb3c14e2fd4a9dfbe1274382e559a68  release/kernels/pmovdiv.ccvtrace
1502f6e1630c035673e78ec6740e10cd89183985e0fccfd5ce03a6c50b29fd57  release/kernels/pmovdiv.log
7bc646cff6166a51bdce03d7c1b7209e871f0a91d743083a9b910a80bcd0b33f  release/kernels/pmovdiv.oracle.jsonl
07937bbdce3ea7604028083c4305212381e33def1ae05a470d9abe5169c6f4e9  release/kernels/pmovdiv.sv-hosted.log
14d113ba6e86a9296f794edf18b82bec6521f4966d1d110fff4cf87a8050a476  release/kernels/predkill.by_instr.json.gz
340cfdda49b50d6b59c97fecc426828832b7faf6daf726b4da8d82b4cffe4700  release/kernels/predkill.by_unit.json.gz
92791a422e1af6b60bd379ae9062abf80882212278be1a1b245361798b22fecf  release/kernels/predkill.ccvtrace
af190a31134af2cec63c08de332339593df25fda3919be277137eabfd4b8f2b9  release/kernels/predkill.log
c7e0520a05c39e38fa15182cb9dce2cb4e69fa6f6ddc5114c55ecf481bfc8afb  release/kernels/predkill.oracle.jsonl
56273b109a729ed6fd296acd3fa39a0bb43f0d7d6f74c73b6bb1a93e0060a375  release/kernels/predkill.sv-hosted.log
e86e2d2c50ee81fcb3e1b66d71bd36c1bfe48b5c9c2cd576ba238342c7be9bfe  release/kernels/predlane.by_instr.json.gz
e9cf9103afefba3bce7faf6d5a9717c7651ff0e7253b4c2801d72dba74dec256  release/kernels/predlane.by_unit.json.gz
81dca1c2370d9d1d21b39830815a494865f6a9aeefedf03b6dd0267428e815be  release/kernels/predlane.ccvtrace
80896ebed170dc9149a4a8dfa5118a45c0e8439192f52054041cc807d02ed18c  release/kernels/predlane.log
c45f4177b9e84fc8a6e36b13534a0c7636eb30a3f8531847100ce5e23bf404b1  release/kernels/predlane.oracle.jsonl
461afe69883032155421eae097359ceb0a39738773c6d6c16f9723f91d01b122  release/kernels/predlane.sv-hosted.log
3d4d784112a473a9699447dbdff244e0843f1cf2b25db6bb904b4f12b13bc6a1  release/kernels/predmerge.by_instr.json.gz
44cc07001a6583e38233e54ff87afe708ed4c3031711bb41b3f42d203a403950  release/kernels/predmerge.by_unit.json.gz
475b57f3d90e9f1d9173592fce9db71bb826ff7ca572a1a1ac57d0ae8e5f4500  release/kernels/predmerge.ccvtrace
3e1b4aa8e47acb7fc1a958f1ecbcf3fc220ea5dca9bc77f4716465bd7470c259  release/kernels/predmerge.log
6c737c49434bcd08e3e0814c8b1dbf15c586ae74f7929ba3148ddcee2c62c845  release/kernels/predmerge.oracle.jsonl
b4c2a044750a75df713c9f1b2e578403f77fe3d51864a2888a75f67466150f3d  release/kernels/predmerge.sv-hosted.log
64e805c1a60b4c56007a1258d5948a88c08343a070f8e258868fc2c5877e6312  release/kernels/predspill.by_instr.json.gz
ca99d65196891e928c7280235c8d279aa481bc5f51416df22dbca251e09a1cd4  release/kernels/predspill.by_unit.json.gz
daebc939545b34a9c504ad8083199dfb5811ede11164c627ce8f53262c5bdfff  release/kernels/predspill.ccvtrace
8582d98533a168ff04ee1eed7ab211124a3e4e5cd303307756cb76e7c3dfb0fe  release/kernels/predspill.log
b7c84c6478117ffa0f06da0e6ad1e4628e2683426a7911080810e78e06a5242e  release/kernels/predspill.oracle.jsonl
81856046428492f909f47a8158d62f8758e6fe3f0339d6e1e945a43ff8243d0d  release/kernels/predspill.sv-hosted.log
efa9b6a782bd723aabf5777a1a8c45b618c0cf50b3d1a49a8ff491bf57fb0f3a  release/kernels/predswap.by_instr.json.gz
fb44c3f29ec65d6b7443c4089c5e0577fa2a4c63f4b57ce19d4e82466c895f9a  release/kernels/predswap.by_unit.json.gz
8afcfa5f35c753a8553188410ac7364098e48e77a81afbc782c023d9a1092415  release/kernels/predswap.ccvtrace.gz
c8af64d8b1a20137bdbe70905d6854f6209fcdc39b49d29655f9e04b5ae982b2  release/kernels/predswap.log
a6d4f7ed517553816d889c7c9eeb6bcfd1f6c973fbf682ecb69f3c2de619f7bb  release/kernels/predswap.oracle.jsonl
b022ea53e29d9328e1ae8c00adf601c68d40c07608c44b2e3ee2132b028c5566  release/kernels/predswap.sv-hosted.log
226ea54e910ab548b56a698cee711828546c3467ea33eb000dab9fca3c78dfad  release/kernels/privwin.by_instr.json.gz
64742b6939c9801fc1e74d82db8a2b8e441202852e2e1dec1ad0d85d94e383ac  release/kernels/privwin.by_unit.json.gz
a32e244d738e8387c97916d7392d461a53085e70f5ec003097bd89f9db3617b0  release/kernels/privwin.ccvtrace.gz
89a5674c68f8f3b7f783a1e7e70c1773a4272d4fb6543efe6bcac3efa4796cfb  release/kernels/privwin.log
861f686fc4480363472908d679d8815e8c957d768e7ab32c826930527b0fb7a8  release/kernels/privwin.oracle.jsonl
73e61ae66d4a45cf93efbfca968b26a8025f41d4670418567f1ad7558653ba43  release/kernels/privwin.sv-hosted.log
ff42d93eec8639f1394738f66a12ce0abbaa30bbc8e140c31c1d303079104243  release/kernels/provswap.by_instr.json.gz
4663e69c51731c86f93988bc6e8073f9331e3f007621a9914152228016754700  release/kernels/provswap.by_unit.json.gz
97af93e5b719b08fc3cfd1863cc5cc95106deebf6680be24e23c64186f34d177  release/kernels/provswap.ccvtrace.gz
7597b9030834135a7f45149f2cbbcd4c532b76778f5d4db8368fb61e75960dbc  release/kernels/provswap.log
c9c32a793d54cc7401477f582487f7e8b345b2669a75337b8d6327120d98e5dc  release/kernels/provswap.oracle.jsonl
5b830cac13cba79c3265e74615eada47d9d02ab9be91bf84c589a0a7976af76a  release/kernels/provswap.sv-hosted.log
d36eb0ec065b0c32a5d23e0f2bf3ae594d681a513c3c3baf191c721188dced34  release/kernels/retmiss.by_instr.json.gz
b1e4fadae17ecbbb1666dd09d9038d8206ee3a24079e72e52142a9553f9994cf  release/kernels/retmiss.by_unit.json.gz
3ccac2cf78eb1a439faad1e1735b7499c74f8805144deb75761fb312e608c035  release/kernels/retmiss.ccvtrace
7c4d34a6294203279aa6ee83de5f34eb3f7c7ac15fe5e5cdc7a52b7754b93fd7  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
7d5df69a771727066e51a0df7cc40ae2cab96eaf0cf4e0f6ca35efed44b712b7  release/kernels/retmiss.sv-hosted.log
ceebd926faa32488748d6cdcaddd8d88a137e7a9386ede3937fcd5c3ae305919  release/kernels/roconst.by_instr.json
53d823729bb7285348d22c23143390834770c9ac6ef38814cf9085e34941975a  release/kernels/roconst.by_unit.json
1cb10e10e73dcbc817ceede1ca864680d2f39bed46944e6209d4eca4247e25be  release/kernels/roconst.ccvtrace
af4615f91c1a5e38d0be52563c54f242487db9b45a77649116eed731d83366bb  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
964a3bf8ca5abc3c9ea6925d103fdc923d0866713ba4bbc4e073404976b20f04  release/kernels/roconst.sv-hosted.log
46b5b63a1c0960cf9f7ceadc5e150b96034a970636a00c0ba64ed41b664d3400  release/kernels/rogated.by_instr.json
a916bdebe0964d2475b40eecf378d96750a77d9abc4a7476a1c4007ef1248bc1  release/kernels/rogated.by_unit.json.gz
0d024b18ae1f3228d4e8b80b6b2a4a1296e62735c5b97618e300211272c5dac2  release/kernels/rogated.ccvtrace
ca6732568b36da79f0d388d7c68fe31975e165909461472b866628bcff81d1b7  release/kernels/rogated.log
7cd02bd4cceec5a044d6b4d6a80df1e68ed0ae71b0b2a953143636d5b809ea6c  release/kernels/rogated.oracle.jsonl
8a61bde07be847c9020933e7750e345df88ec7a8b91a2c838500d5dec374e143  release/kernels/rogated.sv-hosted.log
7df8bb15d1da3eb43820c8709da20956a4a3d2d279de487abcff05413d5a7717  release/kernels/rokill.by_instr.json.gz
bd07a15ce03f7578a6685521a107dfbccaf3c7c6dbff053af7f4296a4bd2761c  release/kernels/rokill.by_unit.json.gz
e2a5bb9f913859c5f5dfc01cc6a014faf9cb9670609f3fbc97cdce848721836e  release/kernels/rokill.ccvtrace
7689d1a1a514b32f77fc5c4a697587082a7b102563319dc283a06ac200aff90c  release/kernels/rokill.log
94efcef96af469a512d346ce61623980fe86383188eaebd55120f716db596f14  release/kernels/rokill.oracle.jsonl
54b4398f4039e826c8f502775965ec06d8668c42d0d5799575689f17800515dd  release/kernels/rokill.sv-hosted.log
97f7763e34182bebc667a17798405b4c2e2dff79b72e2ba66b0c7ca2612b8063  release/kernels/rokilllane.by_instr.json.gz
b67d6737500f6920ac62b0707d8c1ad41b5b68e2dfe71c289e956703d044451b  release/kernels/rokilllane.by_unit.json.gz
814c650e304c54cf5acc77725c989c9d629c01b838c46d7535cdd5a82838f563  release/kernels/rokilllane.ccvtrace.gz
5b4ca4ce17e01ede67a6342d42a041ffaaa92b93bdadac99a1a1ec453f5a7b7a  release/kernels/rokilllane.log
f5ca6e666eff2f44894df74a291b43b3c0e7be0a63a47d795fdefd7b22016f45  release/kernels/rokilllane.oracle.jsonl
41beaa9a114ab0f6fc9adfc923de5c8d977d1cc0dfd4ee77272130aa49bf1176  release/kernels/rokilllane.sv-hosted.log
5c069bdb9e8e7526db0865c572c32a0c4a62a2b6fa52e560fec3d0fd926c5ba4  release/kernels/rolaunch.by_instr.json
75b4503d6c8b47b7f1f2b88803f34555be36484c9ef428f526cfbc9c1af20ae8  release/kernels/rolaunch.by_unit.json
df8b9cef139a713ee5c610ca9abda920aec782b097623cd5098d272f6ac1dba8  release/kernels/rolaunch.ccvtrace
e7ea5aaf8578c23dfdc2882b7062c33ef052f4cb247053976051398b1e4fcafd  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
a78474b1ad79e20f37fdd3dfb56c0729b4ee2ec80b04a78107bec26d50c31521  release/kernels/rolaunch.sv-hosted.log
ceebd926faa32488748d6cdcaddd8d88a137e7a9386ede3937fcd5c3ae305919  release/kernels/rolimit.by_instr.json
89da615f7a74e78ae9fad7501b8826c5e2734dcfec4a998c9a65a6642e06f842  release/kernels/rolimit.by_unit.json
8f7d5a9dc883501360f0841dca09a183173135aba8974b64af582668757632b2  release/kernels/rolimit.ccvtrace
5e5b89c570f70c4195459439f77c08ecfe0d6fe4e83565efe1cc4011add84bbb  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
974f0c305fe9660de900b60cd1796b0ff8b92272224f8796038e766944818512  release/kernels/rolimit.sv-hosted.log
6214900eec183aa45791ca7ebb5d3042cd68fa9e9b0dd0f96b5792c1ce73691c  release/kernels/roload.by_instr.json.gz
d24d4cb8ccddcf3c18ca957fa42a7b8587f9a2c7bf71c375d43b35c965a7149c  release/kernels/roload.by_unit.json.gz
ed4e9af945164fb3ad7d63473f2196bf303f454858aa58be5162d4121e8a3f07  release/kernels/roload.ccvtrace
852fc8fdff4e7be00ff0b76ed10d30e994b23f59cdca71aba870562d3ef344a6  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
6d6214f421bb4bc6215565bb4e31e3e7447bb0d3579c27af8eb5e3af62e26926  release/kernels/roload.sv-hosted.log
2ac1ab84cdfb85c03137158e28abad762e5d5783652e27c89cfe1c7ff6e6c9b8  release/kernels/rope.by_instr.json.gz
fa65a1e04e53bb972c3113ff2fef67b1bfad14505389cbbd3088049e847982e9  release/kernels/rope.by_unit.json.gz
9397442d3510f6309e1a84b6e6805a28928e7ba03445d9a09cd6f63111ca771c  release/kernels/rope.ccvtrace.gz
66535545c3312bcf6f7fb47b097cc322aa7f9f4a2594c33085a9c0009f6c6e28  release/kernels/rope.log
d55f9efae392dc8877c102c01c0810e7654b666b6ede386328108164c6cf88f3  release/kernels/rope.oracle.jsonl
0f0a22b7333eacbc72fc6e779a3ee2506347cb9a968b438c2d5fc76c5d84a47b  release/kernels/rope.sv-hosted.log
f141e8b2285950f7713ae50d120610383f7b8e2391d5edb3ead151be1717f950  release/kernels/ropediv.by_instr.json.gz
c3608a64ce25a56867cc5564b28e050493d4b9b724c35f12a8ff6690e4df33f7  release/kernels/ropediv.by_unit.json.gz
0d7c2d47e454de43c28b54bea3bf1645a734565ae3435abcea6403a373f1ba62  release/kernels/ropediv.ccvtrace.gz
99747d0f51c91e3dcd92a2ffefd4d8a3e23feab8d3462bf260ecfe74a12f6540  release/kernels/ropediv.log
10c0ec6ec18b7b44638c790033109198c079d07c1537bf193353ccedd00a920f  release/kernels/ropediv.oracle.jsonl
916da6daa6a4798f35dd30044d5ee3e84246c2d318b73a40a495d349e053a572  release/kernels/ropediv.sv-hosted.log
607bdd192df15d2af289fe31362966b5eebbcbb21d3f08aefdbf357a308307ae  release/kernels/sel.by_instr.json.gz
be35526d3a732de5b07b99148464e1201f1517c8721b2e3741147adf39505d69  release/kernels/sel.by_unit.json.gz
8ab90f7e3c9f82ab3609f9b8878197689967dd9e2932703997c5b93f44711074  release/kernels/sel.ccvtrace
b2728a09094dc6405051c5ef19d43cee4ebae2db1a7ebebf6b01610fc596a773  release/kernels/sel.log
87f6a81e8afa004c8039bf2f61c90176fcf29ab29bb17ac44aa016a5cc8438fe  release/kernels/sel.oracle.jsonl
1ef4b742f277a3698beb8dd3e1c9443e6f15dd4889cae6220b0b714bbc411988  release/kernels/sel.sv-hosted.log
8788b3c97ca374d4f2b5d87f85280ab8e92eb7f758baa83ae64785bdf5ecf502  release/kernels/sized.by_instr.json.gz
07c4ba9a8e961d930cc56dd69f31685fe72207fbe3e9f89547f89d244de6ce3d  release/kernels/sized.by_unit.json.gz
bfdc00e01e205cc1a692dce6263a56300a80d5584d42df02d1fd13e32379c201  release/kernels/sized.ccvtrace
aa97f1bc29e42054679556b4614309e1de4eeac54ceaac98807f3de800bbc795  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
e362bd45dcaa5e0626ec16026623286507514a0792385f741cd4c699e144b502  release/kernels/sized.sv-hosted.log
83eb5fbb45ca3bb9402d2bb209dac346473a4aa7966f110a04410877c9cfb32e  release/kernels/slotform.by_instr.json.gz
2344b47f24d34a79e5ba87f0dcde49684038b4cc2cb346c3266a9c65d37ff1d4  release/kernels/slotform.by_unit.json.gz
bee72bb49ddc65e025cc4a6c5d112734a607ebc295eb0467ce967eccfa638c92  release/kernels/slotform.ccvtrace
a5f473561f795a714fd00854059c545047e0017f04e4408bb97306d21c926200  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
ef5e9b3bc192e042fa1f74c6f26c577441dc50101b098bf923b5ed2c523590be  release/kernels/slotform.sv-hosted.log
44ecc0d5f37beb3dd81647dded2ed8bf5b098729059308038d88fc39be6fcb2a  release/kernels/spinwait.by_instr.json.gz
3e5e4d45cacf5309f5aa805488981bf75409e6ea2e17b3c26b2f2b3962fbe12d  release/kernels/spinwait.by_unit.json.gz
8e914777ea856cc63d58588d5e5afab16d297209d8f2ccb6a7df0880873833e8  release/kernels/spinwait.ccvtrace.gz
dfa9d6c86bfddfb9244f6b6f8fe567e5c4503ba7910bddaf037223823228b6fd  release/kernels/spinwait.log
868920637236c878b33779bd450439466fc3626996a3164573dc11d437d5c709  release/kernels/spinwait.oracle.jsonl
1a7637aaa71472f1fb0734d35f2a0a5e068d67fe95f661ce570fb0c630f0c159  release/kernels/spinwait.sv-hosted.log
e5e949ea2b2f9831e80e152f2aa1e0df286887646ff8010b8b028d0bc69f2e7e  release/kernels/spmbank.by_instr.json.gz
66c59b3a6e8591f325d6adf15a086ef3d3137f472567240598ead97f5849bc64  release/kernels/spmbank.by_unit.json.gz
03dfb5090f96ca7bf9fc9ab6732f3c62bc4d8515415724582afa7d4542e81b8c  release/kernels/spmbank.ccvtrace
b84eca1dd7d1164100af0a3c09b96dcfaab15914b89b8a8ba5160c5c5be037c0  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
ecbc2e77078c1688d1ec075316b9e41a2e569ecfd23d4bd68b5b8c41a758f2be  release/kernels/spmbank.sv-hosted.log
71186b35c5fdde04ef06480f8c143352abd6e89ad59a309d4affb180bc3b7100  release/kernels/spmlast.by_instr.json.gz
82062e8f6b4738c74e58f6f1b36955935073c65d1ca84c2a1b6dc163f9f9d807  release/kernels/spmlast.by_unit.json.gz
75fa96c85cda34dd391db1656289d5454393c264e5d589aa0815547428c63ef5  release/kernels/spmlast.ccvtrace
e52605d12d351018e6f888b53324bfa609bbe363c03de97d37768651e6f62d8c  release/kernels/spmlast.log
058bd26df96d7abac4295d031ab57caba454dd288a7dc17e70f3a95259914bff  release/kernels/spmlast.oracle.jsonl
37685a09d83290c64638a002ddcd1b40fe77edb4c1ae5f84277cc5ed37b46926  release/kernels/spmlast.sv-hosted.log
a9939e4cc79eef0a7414095a7104f07ed5db126b2eb10d8bdd2777a98e3f2c12  release/kernels/spmrmw.by_instr.json.gz
585f2b3436d5688d97535e62df0515825a428758d8e7e65aadf48534b502026f  release/kernels/spmrmw.by_unit.json.gz
4bda65d7379c42cc0e9b0d496eec3b1aee466f72b471f6b12722486264080919  release/kernels/spmrmw.ccvtrace
1704c3a0998667fedc8d0ab99f29db4a77fb0bff5f88ec1db3b4842b1176775d  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
0786621f2d09dcb05d3a60d3f3c36fe58d07636fc044c8495a900ddb470b755b  release/kernels/spmrmw.sv-hosted.log
54ec4cd1eb61dd63425870bc735ea2273d91bd3e916786ebc267ab6db1ea0368  release/kernels/srd.by_instr.json.gz
2c700011de956c5d9b9fef075c1abcc8a35799aca62f0843f28083ef9bc32e6d  release/kernels/srd.by_unit.json.gz
e3418b6c4f653064636907026352c35cada3d710aff9ab6ed097ad07d7094c09  release/kernels/srd.ccvtrace
39d8778e6e0949207b37d39811eef87a97d6561858b5daa641e83d14fc6e1031  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
85923491bad119dac44042a6782d8cf2f0f693e07e1ed5e22ec282dbeea950c5  release/kernels/srd.sv-hosted.log
bc01ce99d391bbc2d2e8cad87e1a0a610d5e7a3c24ff755365edcf56935d7c3b  release/kernels/stall.by_instr.json.gz
bc6f000d05ad7c7671249d5bd2ee637d5166f9f3fe985f77414d39f36a628fc7  release/kernels/stall.by_unit.json.gz
86ae1651046ae81dbced270981f091f9292221c338b8f87f8488cddb3958f322  release/kernels/stall.ccvtrace.gz
0e88c479a139c4ca840a07abd1aef4f30a774b6ecbb66cd80a2e80f01d6149f3  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
b96fcedd2f8bf04fd56af61c785d640c949082a1f8cd113fc7a410487e4a1883  release/kernels/stall.sv-hosted.log
e529728c162f432d31488d3d7a237465b2663239590fa2e745a368ddbd726d31  release/kernels/stream.by_instr.json.gz
31859a216536a0c1556f97784be625ae882166d786f0a3c3053b0c337ae075c7  release/kernels/stream.by_unit.json.gz
6513bf047f24ca85fdc3e21ef5781021ec47b19a0b82a618ee81f3c06417c8f2  release/kernels/stream.ccvtrace.gz
b5030b86259ee30a722bd942b386c30e102d4434dc38bc15f026f7d19f494052  release/kernels/stream.log
889029a6efd1eb4fe5ba22a085974ff59107044c44255cc3de5c186597612098  release/kernels/stream.oracle.jsonl
653c397ebcd3d5771033474a1dadbe7cf282a5e5a595049453714a8d8488256d  release/kernels/stream.sv-hosted.log
ef2cf0aaf005e9562315fad6af9e6dac570e6a367ab54b9d6ce3b208a1bb6cd9  release/kernels/swap.by_instr.json.gz
3e0da1591478992fde0a7cee8b64408dd3f4f7db5e2b921cc3729125ec5c2e46  release/kernels/swap.by_unit.json.gz
81ed507f24f560924664d8b95a34e87db2984279aafc715dc536ef242950c0a9  release/kernels/swap.ccvtrace.gz
054dfe53d8a783d166ad09aadc71f6991f92c3af5d4e2110c570b882607f9821  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
54ed5026c93bc69d635c8e35986ada6605733692a201bd039306f6883c2db325  release/kernels/swap.sv-hosted.log
16c2dfcc4a7b630b9955b7d97bb54a080299c4ff47a57ebed12b2c37a3f20910  release/kernels/transp4.by_instr.json.gz
e4969af57663def146911b44f5f25976cf404025ddcc353510426e5e5151e31c  release/kernels/transp4.by_unit.json.gz
0e8459e9fdd57acece45c9d3c5aedf3bef368318705368e3376389fadd657525  release/kernels/transp4.ccvtrace.gz
27cd028eea4a497cc3faba1c47611b1601f16e3a332eb70378a28428599d4026  release/kernels/transp4.log
06396ace3ac19677fd39c700e408606e5bdbacb24997d663bbe8872e63dd74fc  release/kernels/transp4.oracle.jsonl
d746e22840cc0841bd5171fd36e36c0fc7c0d562496cac295152df34013624ec  release/kernels/transp4.sv-hosted.log
4f01236a6391487c7420748f5d1948824191e756249ca564a4b8dd622bcfb54b  release/kernels/unal.by_instr.json.gz
c0b203e22dd1b241e017578f6cc262b8196996ef4b63ea4560e037bd9d60e5d5  release/kernels/unal.by_unit.json.gz
2a3558ce007e790d31cf1d50f51ce57d38d1ea72dde09ad5b7e7784c3ee5984b  release/kernels/unal.ccvtrace
c530106e351856f93c101d8631f38e5fbfed73644b5c3f219f9b1c7252d712e0  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
e87afab4471887012fdbcf32110817ef1aaab7c115711b5a7a10228651916bc3  release/kernels/unal.sv-hosted.log
7ba8bae83cc2e088888a5c08bb306c766aa9235db63dd1818a36d66dce692cff  release/kernels/vadd.by_instr.json.gz
0df452c0b68f426a9c4d3a0a4605d65c07553f9f3d3b3cfe6dfcb9ea0df80218  release/kernels/vadd.by_unit.json.gz
0b9454a242314a63db737567a9841ff6db61e4b5ed0e2b058321805c406734d0  release/kernels/vadd.ccvtrace
67d8a086dcd94c970ac0bf61d7e39c7a02f1397e4ec19871c6fa0d8793db6ec6  release/kernels/vadd.log
0276b6d0611a4bbcdc004ab3987214aea138245bc7217504147331689a9c0880  release/kernels/vadd.oracle.jsonl
a60c78e3fb7b4bbbff3e5dd38ba77fb425439910dd1ade071f35647bd689b842  release/kernels/vadd.sv-hosted.log
4bb36b68d77b06d14d220aa565f70db8803b0fb6bd02cee343c52ba099cace04  release/kernels/vadd4.by_instr.json.gz
43c7c3150c7a5fd08a633642df25867fb712f1b173eae1e70c5e3cec79652ab2  release/kernels/vadd4.by_unit.json.gz
6b990dfb4e9a2d69c3e4c41934a887cd182989bd255d935b6f49dcbcb6140dcc  release/kernels/vadd4.ccvtrace.gz
079dc400557cf2b77935dd05a24ab31beafaa804b31be7d8357edb281911ee16  release/kernels/vadd4.log
225aa18fc9f38aa9ad615aa11de254337d59fa705877553d873062c68366e0db  release/kernels/vadd4.oracle.jsonl
5709c740bff57458bb63929589683d01a883cfaeccf9f16586692d85865f0097  release/kernels/vadd4.sv-hosted.log
49659a07315c646df7a58b4b8c0fff9783300586343861aa5b200373d7e29652  release/kernels/vadd6.by_instr.json.gz
b14d51230e3ba626dfc2b071a25070298209af0f8e2c7795b38cdaaada9f6a33  release/kernels/vadd6.by_unit.json.gz
a4a924a7f36d1380bfe849e07eed0be61c8c8937c60e236ab09d69180490fd43  release/kernels/vadd6.ccvtrace.gz
e9ee3a628c4e3dfa715fd96a10d6b769e1921db87cde96db8093c31ab359d559  release/kernels/vadd6.log
10335385a8b6359c5e8310565561a4a5febfe318ef4ea0a6e537be2d372c54f4  release/kernels/vadd6.oracle.jsonl
e39e22b3ca3a3ca167cd646e4170adc2cd900a6a9a37a10666b835744a696e19  release/kernels/vadd6.sv-hosted.log
cd7bfae68a0eb272af76104664cc203a1947f74596488a5b7b4bd5516615beb0  release/kernels/vaddslow.by_instr.json.gz
6ea7bd3f409876914fb129508edf8f7d656ac050db31fe9e805e740f9e27e331  release/kernels/vaddslow.by_unit.json.gz
9c1905851eb04c6ffbf2e266635a061817a97fd033084b6440a224c4df2dee1f  release/kernels/vaddslow.ccvtrace
9de5fe6272a37ac2ec5f602517a88862e52b2595648ffe82fff371f4af4ba140  release/kernels/vaddslow.log
e9e6218e8b8450e9f9ff6b39d659c994a1e51c527a0c5bd10d18b5658ae0e344  release/kernels/vaddslow.oracle.jsonl
44eefe12bcb2973327cd7169e783512ebf95c1016122c472b2a140c1fd875df0  release/kernels/vaddslow.sv-hosted.log
2209da54489c50a1a862040e416965fa21e92564b946a3e3f4cf25cfb6d2fd29  release/kernels/waypred.by_instr.json.gz
a5cebcd3e61afeb0966781d87276b9848e53e301d711c19ea1f4041be0347f66  release/kernels/waypred.by_unit.json.gz
c3f54adc7ccd2b6ca9e24b0dcf2807c3dc77639cc5d693e83ea961cc50d2f134  release/kernels/waypred.ccvtrace
d94f2552d88fd4c716ef2ab3cde6c56c67d16c05f9fe9db1366f4af2f30a5b84  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
230635608de0580400c08d9fa837c402d1b65e43f7d0405a584919b8ea3a1b25  release/kernels/waypred.sv-hosted.log
bb5cd567cee5e685d9da904802f288302474bdeda1c3966aab4a8a2cea8e663d  release/verify.log
692e1dfa6d6d734c6a09e89cd0ddf512135aa1a8b07c26617faf360b865e49e3  release/wiring.txt
```
