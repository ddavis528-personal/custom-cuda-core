# Snapshot snapshot-2026-12-05-aee8982

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-b38c7f66-le34d0` at `aee89824212a0f29112af350d1a7662669a8f4e6`, and this branch is rebuilt from source by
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
| Source | `ccr-b38c7f66-le34d0` @ `aee89824212a0f29112af350d1a7662669a8f4e6` |
| Built | 2026-12-05 (UTC) |
| Gate | `tools/verify.sh`: RESUMED PASS (29 of 31 sections carried over from an earlier run of this commit and tree) |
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
1948c5ca2380154f282622ec9e846d4b47e711497193f56602e629f64393ca18  release/kernels/addrhigh.by_instr.json.gz
222d3bddf38a5f5ccd7da39c5d5ec2aafc1be201a609fc0358c7b2a391683e40  release/kernels/addrhigh.by_unit.json.gz
c5f62418275afaefc87452d96c7d9a2490f517e36845548cfbe8afb10853de99  release/kernels/addrhigh.ccvtrace
d117a7bf1b52d02df3019802dc15860aa0ae283ef009613ab4bd958d4233b73f  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
51e1f9a5e6643f1edc2c1d93f048db589f77194620c338d5aa3ebe4ab74a4964  release/kernels/addrhigh.sv-hosted.log
ffa83d09de6e8b729e1ab9e1b9322a738b5aa7eb9949e47361c86893f9ae19b4  release/kernels/addrlimit.by_instr.json
07a20576bf547d24c4e1a8245f0da3ce07ddd59bafefbe7741907e1451d36485  release/kernels/addrlimit.by_unit.json
c9ff3b94981c221a996a76783c54a715111950d3adb1d7f31e813338bbe0bd37  release/kernels/addrlimit.ccvtrace
786e4fbbc4156bbd8452388fe8cd4580b2dbe44c9319d2ecccd4448a4acad895  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
c1cbeb2d8caa8ceace7cf69f3ba063b79a03c401ad0d38cba0c7b21236d8791f  release/kernels/addrlimit.sv-hosted.log
d6dc73e287ad7016aad5b9ebbd05f4f3ba4caf1c89531360e9d7e517a2a282dd  release/kernels/addrneg.by_instr.json
17ff575a0a7566d22855b8d35cd9f6ede86f4d404a804841583917e725e0348c  release/kernels/addrneg.by_unit.json
8157da7cb85a28030ae7364297ccac7d5d21ea3731d1cba6bdbcb9576c8520c6  release/kernels/addrneg.ccvtrace
e983800c48df20a5a7f7f0e63640f2a6862d5fd04fe9136f32109da17e69e890  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
b9e63b46716e480154d6c7ee5b425d6fcdde2a4d2817689bec430a1f0edc3049  release/kernels/addrneg.sv-hosted.log
109d6fd0a106a7902bf0b712843b490b691a2661bedc6c381ebc56f10a541d5e  release/kernels/atom.by_instr.json.gz
7cbf7a374f0235b06a4319987161d0c85a00567a7be2164644035d02f0bfacfd  release/kernels/atom.by_unit.json.gz
05ec0e5d545885a27f3684de51b4351edddffa1719064257a95fd2c06bb3e00c  release/kernels/atom.ccvtrace.gz
ba1e8f6fc2a4a6bf440d7d6a23b6e108742388826dbf9ac16134567eebd688ac  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
17101be49086c4fcdd66728d87aaed42a14bc115d75728dfad25ddb2023ff7e2  release/kernels/atom.sv-hosted.log
1f0cddf66066534d3409412cde994b50d3550f8cd70090efcaa5b12cfd2bbef5  release/kernels/atomf.by_instr.json.gz
152607845b8b1a96d7453452522f9d83616f75d52d399ea586079090bd41d08e  release/kernels/atomf.by_unit.json.gz
63875f4dc48a644c094a1fe2c4754a2300ddf719e30a4bb21bd6d8307fdecece  release/kernels/atomf.ccvtrace.gz
98e42096a8fe4b4bd46e0875fe607a7d596f825ceb2cec02e7cec7e54c948780  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
1851d00c3f284ee8ec0a4db405eb9c2ca4274317e310ff0bf9a7fadeb519fd4c  release/kernels/atomf.sv-hosted.log
7d5f1f0ce40220434c996c7903526e69e3143d2eba314c0bd31582e92b742d07  release/kernels/atomkill.by_instr.json.gz
e14cc5496fc8ce00caafcb4469807564ca8e7ac45da664c22e58f1aaef5345e5  release/kernels/atomkill.by_unit.json.gz
cb8174c102874f66282543a09c1bf896961d5e491690c83dfb7791dc517eeaef  release/kernels/atomkill.ccvtrace.gz
09f96ff7b9f23d07e5a7cdbd563652b3a5a9c1daf2b6cc41f4516ef1267da263  release/kernels/atomkill.log
af49c708be9f10b75777674a665ac2bbc0e60939fc65ac2cb25ccddd030125e2  release/kernels/atomkill.oracle.jsonl
aaff3f02b11dca924cdfd177172f75d05eafdef8de7ab29d416de0c4eece316c  release/kernels/atomkill.sv-hosted.log
cebcd715742c10cecde5b568cc3b40b5dd14aaa424ea34c405699ba78069af62  release/kernels/borrow.by_instr.json.gz
6ff2734e3a8f2fbea31e625498b42c42be4f50448c49a9ab838cec5c1325a9fa  release/kernels/borrow.by_unit.json.gz
19a16adb37c95d774bf53c5d332b816e2ecb36af35312357bda973983151d5e1  release/kernels/borrow.ccvtrace
55e59b4152b5fb55fe56665399242ebda1a0cb9bb4dfe03e0c18d5bc0abeb57a  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
84f425ae4ea5bec9242c838eb1c2bc3964208d80d3af80eb077d0c9b373aa417  release/kernels/borrow.sv-hosted.log
4887360097425d37d4123b51a9c97e6fa1f10ad955f53e98a059fc2f81457d6e  release/kernels/brs.by_instr.json.gz
2b917f8f90055fbaa979e1e15702e15066235d60085f3740ad68532f5682e458  release/kernels/brs.by_unit.json.gz
ee637a67723e2a5c3012fe696f5544108f5c59ebcc42ebf744e2ea17e3458651  release/kernels/brs.ccvtrace
2fc0e5f258a3bcba3906d3f81e9563400d40dbf53ebcf6c0229ae41264a0ab6c  release/kernels/brs.log
e3c1cb3379580cf1aae44e8ddc8e846ef6fd661a573cfe0a8d4444b18a14dc56  release/kernels/brs.oracle.jsonl
169eac91996f9d5612245188776364f209e4c28a11a16179c8ca8945401b5d3e  release/kernels/brs.sv-hosted.log
7e6b40dc46dc734408f0fc4c32a85752d4e71f2ad703021bf8598f4dc6e2e749  release/kernels/byp.by_instr.json.gz
66dffa3b54bc9f6d1f1972a634ad9eb56a10b30b8e5a85586e8126b1eb709e57  release/kernels/byp.by_unit.json.gz
b3759350101439e00e6a882570af33463ac6efabfe02e75c597c6830de78470c  release/kernels/byp.ccvtrace
bf7361e927612d927a20fb39cf46acfaf3c6e82badd380d3469946c340032bc4  release/kernels/byp.log
5a03dfa4f3603fef49f1e3639e74e34152ca3ca5ef8e41eb959f8323040fa2d5  release/kernels/byp.oracle.jsonl
a7c4be263cf8091b14979d21e5cf82653c64c049db141ca3aaafc2c4ce14b4a2  release/kernels/byp.sv-hosted.log
5dbe0dafca353565a1750f5bc1635a03923aea416e7eda4bdcdb0b25dc937192  release/kernels/callret.by_instr.json.gz
9f5624270511499c581cd78c7ed2e4402db034b3197a7dc8e09da6e7b5fce7e9  release/kernels/callret.by_unit.json.gz
2bea1b7e8d9e37bb425be4a29e1abd6504abb58fc213a13338a3e1cd91fb0e12  release/kernels/callret.ccvtrace
536d55f4c5a8f023a16d61544f93d3d52456972c7b392dc61c3c0f33125e4d80  release/kernels/callret.log
9b1d1b50b527f732362f837250aa2f26dabf3e76e16a4794856ebd8f105635b8  release/kernels/callret.oracle.jsonl
ba62b51f52a11965568717d5b81bc5aa548395a491ed0f8f312a6a4f2dcedc29  release/kernels/callret.sv-hosted.log
02c19cb59ec11f9b9ef4502c1a3c12215cde6c717ee276abab90baf4a02248c8  release/kernels/cas.by_instr.json.gz
b112970d73d4c8a3a6d724a88f3033969c0986d5bd7a988bcb1b0656ef9d49c8  release/kernels/cas.by_unit.json.gz
6cddc2204d375847d07d9fdce28d9895c872c72a9787353a694b0e01e3c26a8b  release/kernels/cas.ccvtrace.gz
391e48ecc6c6ce4b052783c1de03ddee6d0501308c4b4e82d0f6b874baf9d0a1  release/kernels/cas.log
0ab31a9443336fe5d08e1a5fa5fcba3bc279b19022f7c5007908d39d8ef39536  release/kernels/cas.oracle.jsonl
2614c6edec9687be35aa9f212d80002b6f8d6baab08d6a73bf4e89d7e1f41149  release/kernels/cas.sv-hosted.log
9ed3bf31926b564b4c4ab3b5747a2f59013a54d17a128dc03943b8bbd6103853  release/kernels/chains.by_instr.json.gz
68024a0525fe3cbb39ff47c890361a312f27c987a640e053f1329f0488c0385f  release/kernels/chains.by_unit.json.gz
63ae124445d211fafd092a64ab417f1906d32872b97eede91806c2080e3cb920  release/kernels/chains.ccvtrace
76aca3c1fe91d12da1d6070b369d62d6604e2a11b2f8b58ef123baa8f6ccd6d2  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
9bca10c38f8f78df9e658d98313ba4da0cfc7f4788970e47dfa6038675106dca  release/kernels/chains.sv-hosted.log
15b5a4c54b8b8dc8868335ce120628840f72381f2f3193a50d206c83c0ee191d  release/kernels/coll.by_instr.json.gz
35a1aa0e057fc1f94595050a65f046a1893891a010a2c8bcec932d0e75f7ac26  release/kernels/coll.by_unit.json.gz
2b42c7537c73670dac9e9ae5c40bf84e8e77e5a6cb9a5f3fb9f31f3bdbbbba54  release/kernels/coll.ccvtrace
860f7ecaa04899bebcca77635ccb04150524a88090947693596c0a5ed47f225a  release/kernels/coll.log
dd718d23c88df5dc7d92b055d8542865aa0e029118486af127312a8a578cfcbc  release/kernels/coll.oracle.jsonl
96ebbd6003cdfe1a04dacd0373191b54534b62ab159c2fda9845cd319d9361b8  release/kernels/coll.sv-hosted.log
67d2f97b6e15b9e7dcea13563e033434c6dcf772f2a6c364b54f6f7fa8c35a26  release/kernels/div.by_instr.json.gz
49ccee280c47519625eaf319aa1d8ab9dbfa9db565392c31d6653abac8c34f8b  release/kernels/div.by_unit.json.gz
e6075d5e016e0663b93de20745ee668b80049a85ebe14ccaab9d8c06e14d251e  release/kernels/div.ccvtrace.gz
24552ff5d2be3cff11b06b2299d0e1cab9f1d6ffb5f84a858cb75d676f213ed6  release/kernels/div.log
71a567b85cf85622631490187563de9a5661099c78a590adff4ed0a0c3d24c16  release/kernels/div.oracle.jsonl
e19eaad69bac0845c14131fb69cf5a1f0e9ed9185f132feec5be779851162afa  release/kernels/div.sv-hosted.log
1363f92e1983fcac4982a35913f3fc362c06ad236dc6d068722f6bfd4db214e0  release/kernels/divchw.by_instr.json.gz
d4d2afd04b791d4617f83b1123b52995659839ec6297e804a624254e0d7c7959  release/kernels/divchw.by_unit.json.gz
bee6b3f7d1f6c2b2ab2877e67c951ad264aa653435fecea4f60ab214324bba30  release/kernels/divchw.ccvtrace
76246feae939075b5fad740a529140b5df6818a3bcdc06474da3eef1fe7adf5c  release/kernels/divchw.log
58a541797f7a2df0a1c7528ae6a3edec212db90c7d3eb20656806f38b5c10b3d  release/kernels/divchw.oracle.jsonl
3e8c3b7d8fa236b369a1019cefea770682cb6ea95af8c76dbf614365531dcdad  release/kernels/divchw.sv-hosted.log
d835686bd7fa7d3e442558db05df42e58bb4f0ece6ab0d9a35a6b304b5ea5dd9  release/kernels/divtail.by_instr.json.gz
6c8e4ca5311096d7e263637c0e5c13de728f624c5f23667e59b9ce16bf2dfcd5  release/kernels/divtail.by_unit.json.gz
67753af9a7a3980359b6f9519cbc528fe3c74a28d921cd5d07808c74979595ee  release/kernels/divtail.ccvtrace.gz
926c0f3319cdff1f9989ad482c133773e82168aa209ab6460578e54c47840de2  release/kernels/divtail.log
75f11a75c9b3b336e446140af4579f05b46c363a76b7aab3ec88154a07ba097d  release/kernels/divtail.oracle.jsonl
67856a0e1a0ba948e3eedcb104fe30a0f1a328d4795c97401de7d2cf4558bca4  release/kernels/divtail.sv-hosted.log
8c9de8c4a34959845ef78bfa3955776da96ac55ec3ee450d36a921c64fdce6d3  release/kernels/divtail2.by_instr.json.gz
5282ef7b43ecde96dcdaf2f08d08a695a890e04c32fe60c9122e47694d4c2d39  release/kernels/divtail2.by_unit.json.gz
8aa915d971af520500fb8a4bf33d9cfe1bc15d63e034a94dace3c331961ce18a  release/kernels/divtail2.ccvtrace.gz
84649a6dbc7b1ad2e0390c689172c2edec739d1e28188141bc3d195adb859900  release/kernels/divtail2.log
b2db6b05eb6cf4a0a7677e31d0c6c2952d5cab49d353f0bb1883fe0b2a20ed14  release/kernels/divtail2.oracle.jsonl
826ed30a8c4034ca8533ec40efb5afc6ebe94b97d404b660a4b8fc036c13d5ae  release/kernels/divtail2.sv-hosted.log
a4b3e793e7a46f8627cc16b8c74101f9f2793a4803ad7810f490b2d687963bf9  release/kernels/fence.by_instr.json
ff829d7b17d18b1e6ef1f9bc38448f9e0120cb7989e2487d12770e1b35a13d3c  release/kernels/fence.by_unit.json.gz
d836c57cbf06a5ed5502d2e3c95a7cdbdb799949bebde00edec3b70def8f09f8  release/kernels/fence.ccvtrace
fe694c5024fc99f0bc93e707b279c0b36b8e493e234d7fdf0bbb446f57f0bc3f  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
cffeee6d22c513cf7395415b570c5155506a222c8922490f3321e52618c773c1  release/kernels/fence.sv-hosted.log
3deab6e9edeef7dc86e1859c3a2a3ffd77ad376cf4810cf30c5873c31e5f282e  release/kernels/gather.by_instr.json.gz
b48395cc3d8406d7eb20d2a50cd4bbf44c2025493695b4885fe94bf8a5288cb3  release/kernels/gather.by_unit.json.gz
fa5daec677c616b4e5643c5f2ae386718a356042df909aa778035729e36be145  release/kernels/gather.ccvtrace
1924c5a812ed55b8d8d2b66935fd3a9056bdd2cc66821adced234948fc2ae1e7  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
966a903fd1c42db543b42c613aa2f2c811995183dd371b75278e08f88bc0197d  release/kernels/gather.sv-hosted.log
7490b87faf00396fe9308474688d5abbce82587976a6f39374bce700bc302bd1  release/kernels/hit.by_instr.json.gz
394aefdd65c6fe9c3e7ccebd276529e8c641654aa33063338f0e255d7a245839  release/kernels/hit.by_unit.json.gz
25829ff0edab2e490b8864261bc6c0c6914d6f6402c40c493a2fdd9e66a4b96a  release/kernels/hit.ccvtrace
fe55976fca6d2a290d5a073d9aad127c63d4a78e759df649fcff75a8a37e2f01  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
443df70a5549255ba7044a5e2fce9998d2e68f5ae928a4f32f8ac18e60f268ef  release/kernels/hit.sv-hosted.log
155c27c87597c9fcc1bf3b4e7b90e0d48dc13f1abb0671d52629ce1deb1544b6  release/kernels/lanectx.by_instr.json.gz
62ea58dadcb58e82223f6f976d0384cec8d5ca6a1ad0f2fffd593961e9a3a070  release/kernels/lanectx.by_unit.json.gz
273dbdec5c988942e37a7f809de8af5d251c7cf4e6753f90da19ddb163c666ac  release/kernels/lanectx.ccvtrace
9b2854e3b42da2180c33d58c830bb3104299a30a1f1cdd0221588be4684b9301  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
3d37f0ac7410a0fa6c20a97add60ffffcd5ed52635c883a3d695547643db6712  release/kernels/lanectx.sv-hosted.log
a51fe61bea6eecfd24cc8c34a7dc0b9d59548796d5ebf8016df424bab614b227  release/kernels/lanectx2.by_instr.json.gz
a3dcc1978eac7c64a6c648b48522cd86cdbd743e99644bfe9b9c479b7f1d98fe  release/kernels/lanectx2.by_unit.json.gz
d059b7beefd04a7ef91d4908eb3d60c745ef91faf5110ce1c9b8924fa4a126f4  release/kernels/lanectx2.ccvtrace
325a637e5a9a8cb5219636d9b09f9faf771137e6befff41f3a15bc9c11c45aa1  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
6d09239abf3035a512de3a4f435731ed42e6f732c9fd51539902eb4f5f59e901  release/kernels/lanectx2.sv-hosted.log
9bfc5f0f1edbe136745840bb2209e890020cc946c5b35e903988682b2ce584e9  release/kernels/late.by_instr.json.gz
f93e666188fae73d7c9d7af73edc6638428cc7b16ae17939ad10448f917b1fe4  release/kernels/late.by_unit.json.gz
81cba8be21206d8146f156a7e50f88d0313f2325da99a87bf61fd821f1707487  release/kernels/late.ccvtrace
746e1afb7af07a507771447140bcbcc4a8e975f7c3920ef2f3fafcd39cf6850f  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
da8f18013ff08310ffd49abe80071aef4637efc008a0092c03eaf33ad6a33e5c  release/kernels/late.sv-hosted.log
126f6e961ed2190fe649ea762c1e8301d77078733bd7116f556fdf17c0f6003f  release/kernels/ldpar.by_instr.json.gz
79e15730a3129690d8faab48d089829c4989b56e3cc9caccd17babb1b7d23317  release/kernels/ldpar.by_unit.json.gz
58122338aca40e6643a8f9c7b23b0c1d51d4caccc8dd213e9bc2340e6589dd31  release/kernels/ldpar.ccvtrace
6f8b2b4a3cfb9c8b9dfb3f19e0422d164cfb41593319cbdb58a0008ebc587590  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
8fed963f99f331a5bc17b8f911fe3756e47cc682cde3ae11fff65f425cd725da  release/kernels/ldpar.sv-hosted.log
18fa269ce6abe692cb4e152e56ccc1e0a5ff7f35b1239b938079b1325ffbcdf8  release/kernels/lnorm1.by_instr.json.gz
c5bbe6e4adbc297d0259895d8d2f798190ea9c2fae3172a2c0551026dfec1a3c  release/kernels/lnorm1.by_unit.json.gz
c55a3e368b0a0822e718e5900fa3d8fc1ac96d14d47e87ddd7ffa8c3b7985c43  release/kernels/lnorm1.ccvtrace.gz
7aae8f13c51d094a777364be9e35b4021327c0bb9854df99e49fb439f7dd48d4  release/kernels/lnorm1.log
a8d85811af988a1b9fc00db1517300af3d93ec8e589e403d3b9113fa9e0ffc86  release/kernels/lnorm1.oracle.jsonl
d03045cb3e95b7cdc313099375cd9d827495a350bb80851b5fa299e52d0f4267  release/kernels/lnorm1.sv-hosted.log
236fe49546a76ff78dfb80ef23bb0e5f2c782fc571793138f1955edb10821a30  release/kernels/localsp.by_instr.json.gz
c9499d9f32c1117e2675c0157f8463b7d8ce0bd6a13b2f72e58036a1e2c9c9b2  release/kernels/localsp.by_unit.json.gz
c6506198f21963f6df9b402eb1c58ea408ce27d6f752233c65044aa814a61464  release/kernels/localsp.ccvtrace
05f0f442aaa84ea751b96e1989d45a220b676786dad425f6e1478621bf7f4dea  release/kernels/localsp.log
55e3c9f36e7f7d38c0ddd38903aff4bb4509ae862015c592e6b937ea258042ca  release/kernels/localsp.oracle.jsonl
f41862368a8f656dc893660414924bcd3bcd9a915e0536794d5b0eff811ef62e  release/kernels/localsp.sv-hosted.log
766f7366dc0d9fa53b9e71b2afd93fe35481d25c7ff6acb56309f1e251eb5ae9  release/kernels/loop.by_instr.json.gz
8b370ffe6e5c45ac0ef321561a666aa11bd0d349ef574e15b9f3607fc25e285b  release/kernels/loop.by_unit.json.gz
e9d58c9da20eb7c9efca8ef462810f8806812585262be4c975d42bc6c647fb03  release/kernels/loop.ccvtrace.gz
540e4fe272b735f444b206b488e276eb838b969f937a824fa4930b6cf868d2d5  release/kernels/loop.log
03ce5920c06c93e93516d8e53c3f7169f14e3593de204eacceffc0b8a3e32016  release/kernels/loop.oracle.jsonl
d4a8f3596e7adc7056495479534fa9afe26803b5409644bd3cb755e227741f58  release/kernels/loop.sv-hosted.log
d5c2061c0edfceb6991ca9b9e452953226542ab73d02841d98185ce0b2eeacb7  release/kernels/merge.by_instr.json.gz
90159bc3dfc09d830a9eb3f099dc86f92c9812377339f8e11a62d8d57b035a2f  release/kernels/merge.by_unit.json.gz
d2668403e02ad25793ed594a824b4e071f1b31b102b49b628a4600de482b3d6c  release/kernels/merge.ccvtrace
9ce85b26a3c5c8c95e60c33d330912377ff86f1733c1efd0e7705bba44aab4d7  release/kernels/merge.log
f96d28815f8756b1f5a45ded53e6170883d2dfa10f9eef0d14b8050b1318164a  release/kernels/merge.oracle.jsonl
f7c0e69961d6344a59e3acc492666909d6cf97d9e3660ca890e7992ad0af5dae  release/kernels/merge.sv-hosted.log
2b3a34afaf63a020c84dac85a8368ae922f3461a82e7f5428f537c906ffda23a  release/kernels/missrun.by_instr.json.gz
6dfde4666f87d9965f61ad53a010e9c2af58c74efaca34a70d0b79ed4bcfe69c  release/kernels/missrun.by_unit.json.gz
a522f5f82ec0ad9a96cabeea26993ef6854de7f888c706b2c32fee396ec194e9  release/kernels/missrun.ccvtrace
546caf1fc4e570c5fa21ad8ad7d76ecf74cf90ee65ab6107e9d25c7aa886acc5  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
dbf8a3118016ef3d49ec2900daa0e1a60bf9d247cf849687bef7051c18fee546  release/kernels/missrun.sv-hosted.log
8283885b54a8644d10decf8559bea82964c0167babe326332ca110bdfb6b8353  release/kernels/mload.by_instr.json.gz
56354b65be588d3c6273f7f5917073be3c96470dcf4308add3bc1ac7b7c62cf4  release/kernels/mload.by_unit.json.gz
cd1dfb2ff29796e21606f3474d9bb8487043ec0318dfb7d92db5fb49bffebee6  release/kernels/mload.ccvtrace
cb6fcc526a1da7d62f5bb1528a38d473a9dd3218fccd175f60a4ae1bbfe0a932  release/kernels/mload.log
8000e477b9a95dfb9f0af964e8346acb9d36f1358fd06ffc4ff7cf599d2b8868  release/kernels/mload.oracle.jsonl
42ba033e765b7cccca2fb8c28beb2065245ed42dafce3b94c1709053548802b8  release/kernels/mload.sv-hosted.log
5c5d9d9c0eda9d01753cd2fe3717ff6ec69c9b1f6449034675b5dc27bb265df2  release/kernels/mlp.by_instr.json.gz
b440a70fa2e68ea86c8949711e3caf05a446f6aa14bae02e984c1550b72d16e5  release/kernels/mlp.by_unit.json.gz
566b00037131ea26ae70a5d03f1614b450adc8fa0d940a93e96a0b11db0b5f48  release/kernels/mlp.ccvtrace
72b99dc3899d8dce3bab13dfd71ed4a8a0a5be4de39b71de209d387d6ebfccd7  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
a45c7ae6bcc90b8951beedc318eb6b530a8282c9e52df0009c614d05a552bc80  release/kernels/mlp.sv-hosted.log
335b9695cd780aa8c4eba4ced154da84b1e27869a01afc0f09f450f042d1e669  release/kernels/mwmiss.by_instr.json.gz
b0dd64d073c85bf508fad2232c51ceeef9be20ec9d33731569ce64045e87933d  release/kernels/mwmiss.by_unit.json.gz
d52225c0b3bc3bb059e9f2864435e4911fb7d12e8e2685107f0e546dbbef7ec0  release/kernels/mwmiss.ccvtrace.gz
bf8b0d98b5d78c73ec0ed18dcf0f8852b61decb96b49ba2a1313d0beb81552b1  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
a3485fefb6866682a74dd6d55b96f7dae358a8bdd06f6237a0cbb8b8bdcedf20  release/kernels/mwmiss.sv-hosted.log
4bfa3b8166a54d6d242affef81046bae291ebf8adfe9b3bdea0942205f48819e  release/kernels/narrowadd.by_instr.json.gz
0a9c3a3413225ba3ce8a455ff72f4655401c99904f6197fce13ee9dbfe9eb915  release/kernels/narrowadd.by_unit.json.gz
f20528258481b60245028623072cc47cad49297baec800bca00c8f537fcb97c2  release/kernels/narrowadd.ccvtrace
0d11c7800fac8640f01a0247011a46f9c30d078eb45b6c470bd5a8b796f061a3  release/kernels/narrowadd.log
40a2cf629853dd404bb06b4a07e35abde3d12efc13f26ffe28f923daf2994574  release/kernels/narrowadd.oracle.jsonl
bd27791483f22659202a047847c732f0a8d1ef8984e19333f8bc7ddca1a4f393  release/kernels/narrowadd.sv-hosted.log
67af2f416bddee9de7d9134c6084e6b8001c4d6b38d3cd0154108a517d078245  release/kernels/pgcross.by_instr.json.gz
d5111e416853158d39d4ed1a7f776cb54916a2854221172217ad191c01e8d8de  release/kernels/pgcross.by_unit.json.gz
4fc6c822895f46f0bb6e6720501004abda4a7b689528e62458fb4177d131bed6  release/kernels/pgcross.ccvtrace
27ca0954238da5efba2d76e7f171e374e5248d40575df33089c2e400c7bedf73  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
36608c1fc7a799655bb8c8342376e1b0d7b4139a50f2450cb75f8a0bf214828a  release/kernels/pgcross.sv-hosted.log
b9ac9e56dd09ed508a89261611cbd17b516a532ed5e2b6076aaf8affb2560e80  release/kernels/pguard.by_instr.json.gz
839e5d6b8a1eb766a6b0df2b7008b5c779f96f1b8275537e3e264489609e3f3f  release/kernels/pguard.by_unit.json.gz
1fa009873c82e63f95dcab89a6cd07c9fe9b575bf5dccdf0819d3128747400e9  release/kernels/pguard.ccvtrace
af7fd200ab903daf90ad8c57211e9382ed575e62fd3c6d7a2cf281ead25192a2  release/kernels/pguard.log
690e56f1cb8d97cbf67124b7dff3ad0a90cb8981814cd1709cf0cd0e035b3bd9  release/kernels/pguard.oracle.jsonl
d4eaff73b46b78e877c501c520028c4fc98574175afa1576a70de877f3bb973c  release/kernels/pguard.sv-hosted.log
47dc00b9500028d4e38c568a3ce23df13c6b42a273448cd3af8e7f4f539a861d  release/kernels/plog.by_instr.json.gz
6572d60a6ba3998e80cc8fbe233c070b21380b428d17b35a62ef6fda4cf5d22a  release/kernels/plog.by_unit.json.gz
5ff13e4ca20f1b54c2a3d74158e7a4bbcf1d86fa56ee38384d9b74cebb5768cf  release/kernels/plog.ccvtrace
90025a6a84a324061dbd6d4611e41b50171925fb78edf6ca9d537ef7581cd213  release/kernels/plog.log
0c99915e2da60f4670da00504a6371d7d17701d4431e733a3ff8fa98a2030d6a  release/kernels/plog.oracle.jsonl
ca8dfe61ed19b684c5a89be8b6bfb5067b9b04f50eea61659d5c511c09861f4f  release/kernels/plog.sv-hosted.log
f7da49645aaeb0e66d2682806a713d31376f93d0097314f8d7014bd5a2d9f994  release/kernels/pmovdiv.by_instr.json.gz
babeca986cad5c35eeb592dc73462af07430cf819214a296fdeb835002435333  release/kernels/pmovdiv.by_unit.json.gz
e075bfcb3ee5222f8ba915b4b36bdf7b4cb3c14e2fd4a9dfbe1274382e559a68  release/kernels/pmovdiv.ccvtrace
1502f6e1630c035673e78ec6740e10cd89183985e0fccfd5ce03a6c50b29fd57  release/kernels/pmovdiv.log
7bc646cff6166a51bdce03d7c1b7209e871f0a91d743083a9b910a80bcd0b33f  release/kernels/pmovdiv.oracle.jsonl
433731f58f29386c5804a7b69242a085b3f328eeea206787ac0cc0e7c1309655  release/kernels/pmovdiv.sv-hosted.log
ddaec47c446a216973baf6352047dcf966b749ed3829c8e946da53a09fbc46b4  release/kernels/predkill.by_instr.json.gz
1f0189aa8f1620007e49ba5318d18365a05642d541762d64a9821b570a67b354  release/kernels/predkill.by_unit.json.gz
4a74fe5df6e27b0a08e8c8186241c4da9909d949b6366958149b6f6809378d61  release/kernels/predkill.ccvtrace
617289754af147f0c7e217ef8b91653a70d2bd0ed2dc9dd66fc370c26bd065b2  release/kernels/predkill.log
c7e0520a05c39e38fa15182cb9dce2cb4e69fa6f6ddc5114c55ecf481bfc8afb  release/kernels/predkill.oracle.jsonl
2146aef48b5c04692055b86d6ebd61db0d0fa036160edaf1317357ecf142e155  release/kernels/predkill.sv-hosted.log
f3d9033698589a0e7611cf7637101e2c109b49caa4d0abbff1121f8001ab5a00  release/kernels/predlane.by_instr.json.gz
0fe38be3684a72ae2e6c5949779a5a92c917d6d8283f6be358f4ccef89a6b2c3  release/kernels/predlane.by_unit.json.gz
81dca1c2370d9d1d21b39830815a494865f6a9aeefedf03b6dd0267428e815be  release/kernels/predlane.ccvtrace
80896ebed170dc9149a4a8dfa5118a45c0e8439192f52054041cc807d02ed18c  release/kernels/predlane.log
c45f4177b9e84fc8a6e36b13534a0c7636eb30a3f8531847100ce5e23bf404b1  release/kernels/predlane.oracle.jsonl
7fa67c84e253fc12d56ea3b817df6802d30886fb6c7c9f427ccb0d682ed5274c  release/kernels/predlane.sv-hosted.log
31a750eddc5436cf9e860867ca2a11ba3426a5e89d9e3d5eb993be9f4cf90de1  release/kernels/predmerge.by_instr.json.gz
b01e70ad39a93ab5062b601c7665c42c975f158ac36daa0179422d36f3a3965e  release/kernels/predmerge.by_unit.json.gz
475b57f3d90e9f1d9173592fce9db71bb826ff7ca572a1a1ac57d0ae8e5f4500  release/kernels/predmerge.ccvtrace
3e1b4aa8e47acb7fc1a958f1ecbcf3fc220ea5dca9bc77f4716465bd7470c259  release/kernels/predmerge.log
6c737c49434bcd08e3e0814c8b1dbf15c586ae74f7929ba3148ddcee2c62c845  release/kernels/predmerge.oracle.jsonl
baf42d709ef72128c9cb55e17a52d54967ed6389d7261944b07e0fee3f825cba  release/kernels/predmerge.sv-hosted.log
100f820cd1add891e3760a8cfb61d8878ef197e174ed329ecb076716a06d7ec1  release/kernels/predspill.by_instr.json.gz
2b8ca66e32666eb8350edc4890adb9a05996b212d99f481103a22c4dfd1bd2cc  release/kernels/predspill.by_unit.json.gz
daebc939545b34a9c504ad8083199dfb5811ede11164c627ce8f53262c5bdfff  release/kernels/predspill.ccvtrace
8582d98533a168ff04ee1eed7ab211124a3e4e5cd303307756cb76e7c3dfb0fe  release/kernels/predspill.log
b7c84c6478117ffa0f06da0e6ad1e4628e2683426a7911080810e78e06a5242e  release/kernels/predspill.oracle.jsonl
601b1cffe4c64af9955df80c5bb49a5df2a8b69e058259273083485ac42dbff9  release/kernels/predspill.sv-hosted.log
3e27e285a2b9e647881c1a65e49c0fbd2f53e9f31b38ab80b5cd51a91d68e8e5  release/kernels/predswap.by_instr.json.gz
24dd7b65bd44d6e993e99aa371748e7d0b25690c54f9d3874407edbb1063e659  release/kernels/predswap.by_unit.json.gz
ce9948736b43b77a83908f108a4dd283c627472450c9a54737f958ec55d1f851  release/kernels/predswap.ccvtrace.gz
c8af64d8b1a20137bdbe70905d6854f6209fcdc39b49d29655f9e04b5ae982b2  release/kernels/predswap.log
a6d4f7ed517553816d889c7c9eeb6bcfd1f6c973fbf682ecb69f3c2de619f7bb  release/kernels/predswap.oracle.jsonl
03b034ecaf3c372d11232ebdcf1dcd36c7f319a1f9dee4a9a2b2f5df70dc89ea  release/kernels/predswap.sv-hosted.log
26ad5b2761979ae634a6e54bcbf7f1cde9e0c4a2a9c9225c16eae7adac164565  release/kernels/privwin.by_instr.json.gz
edeb1d03ff25e99418c41ae581a8bb59f1a0a815b0b473bfde71978814004740  release/kernels/privwin.by_unit.json.gz
46cbc41ba235edacd4cb21ae77aced2059afc91571930460a4d98cd7c842dd5a  release/kernels/privwin.ccvtrace.gz
89a5674c68f8f3b7f783a1e7e70c1773a4272d4fb6543efe6bcac3efa4796cfb  release/kernels/privwin.log
861f686fc4480363472908d679d8815e8c957d768e7ab32c826930527b0fb7a8  release/kernels/privwin.oracle.jsonl
9ab41c49e44e16bf8108af44d9906800dba88d12f735932fd2eb7cd75999cd8f  release/kernels/privwin.sv-hosted.log
ea8f9273792f5821a7e42a0b6a075b387ac68fa1bda774ca8d636995efffac0a  release/kernels/provswap.by_instr.json.gz
8651aadf136847234ea98738519a52614abdda274826f13160eb29412876eb6f  release/kernels/provswap.by_unit.json.gz
b876c36ee44233238f46856ea0ebda7bb15000d026b05333a14ae6c6a99acd79  release/kernels/provswap.ccvtrace.gz
7597b9030834135a7f45149f2cbbcd4c532b76778f5d4db8368fb61e75960dbc  release/kernels/provswap.log
c9c32a793d54cc7401477f582487f7e8b345b2669a75337b8d6327120d98e5dc  release/kernels/provswap.oracle.jsonl
71518c61b3d7e00e0b9f3899e0cfed05a1c1b7b785c4047b69eb5d3543b22eb1  release/kernels/provswap.sv-hosted.log
f98f184e868836ee48fc72f2b7457372e5dd4f05c99395764052b9b858fc05f6  release/kernels/retmiss.by_instr.json.gz
9cbffde60794b1f3ac993c7717c03bd7cf70cdf442d3692eb1a64469f8cd0b96  release/kernels/retmiss.by_unit.json.gz
3ccac2cf78eb1a439faad1e1735b7499c74f8805144deb75761fb312e608c035  release/kernels/retmiss.ccvtrace
7c4d34a6294203279aa6ee83de5f34eb3f7c7ac15fe5e5cdc7a52b7754b93fd7  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
61a805d93800f47d184331509e2f61e256552dec2dd51b2b517ada01aaf1aa3a  release/kernels/retmiss.sv-hosted.log
5d1114362eaa181a1791f400bba01719985abdf27da35deceaa985654b0467a7  release/kernels/roconst.by_instr.json
efc2e8b5bd76842595c8071c8959a81f8b1a18b5901b2b3832434be9dcbf9be0  release/kernels/roconst.by_unit.json
db5c356ec707a18ef9aa0de019dadeb90d5d9fe658010452a54bdc942820c779  release/kernels/roconst.ccvtrace
c68549434a9fa8d85ef46c7753b6c8df4ac37b71340cb7873a0487fe34dcb482  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
99e29294212b7950330141300fd8ab58e3eb1831894e814202531bb68d989a5a  release/kernels/roconst.sv-hosted.log
cd702773c83d7acecea6d751ad266d29887ea49f69b57180de57f6b864a1230e  release/kernels/rogated.by_instr.json
d935e0d0928b442b6897c72ef948eaa6ff68247be4ae7f4b058fa0558b380be2  release/kernels/rogated.by_unit.json.gz
6ac605ae2eb93fe47ab7dae3e385f0cfab5e59a67b52504ac19670d62f268d9f  release/kernels/rogated.ccvtrace
ad81f0c9882e1671d4f5400dd637c407212323a4d15fb06a60d65d7b5913008c  release/kernels/rogated.log
7cd02bd4cceec5a044d6b4d6a80df1e68ed0ae71b0b2a953143636d5b809ea6c  release/kernels/rogated.oracle.jsonl
12c98396dfbe411263c3159b2af1e62223f770ef42acc2b8290ca2220d283aa7  release/kernels/rogated.sv-hosted.log
2bb9c35a63fc448153290987867ac1595aa7c63581273ef95f01231e4b5eb1e2  release/kernels/rokill.by_instr.json.gz
f88bd653246dbb0bb3a23f293a248ef73f8c095c48b5a56a84b60b136ede38ba  release/kernels/rokill.by_unit.json.gz
8a35347541694d7ee487f21b50a80ecb2ca18f9f74886e60f6416545a03abf63  release/kernels/rokill.ccvtrace
1f07ba370b7d28fc77652fe8ba6cf6fbe957d01795f5d8afb6cec3c86b7f6526  release/kernels/rokill.log
94efcef96af469a512d346ce61623980fe86383188eaebd55120f716db596f14  release/kernels/rokill.oracle.jsonl
1842bd5f20853e6b5538924c7c827aa50b687b381603f8df97f7b757bad2ba73  release/kernels/rokill.sv-hosted.log
a05fcba28f5ad7d1d149490f6583af970abef2a68b630ec839d1003dda0fdde9  release/kernels/rokilllane.by_instr.json.gz
26fdcdf0c7cd7d9cb599dbc4163bae8cf03c6056f33a852616bb772b45bee593  release/kernels/rokilllane.by_unit.json.gz
9dbc8a39639c00e914e17c49ad6def3b62cda8f765e49c1ab48d1c2650ec8b93  release/kernels/rokilllane.ccvtrace.gz
48f04e1619e7ffc682127cd47fe1d0a3a3626bd630d3705e2c5be527d2641d66  release/kernels/rokilllane.log
f5ca6e666eff2f44894df74a291b43b3c0e7be0a63a47d795fdefd7b22016f45  release/kernels/rokilllane.oracle.jsonl
66dabcf0e486a4372e928433381f1afe5bb903a2d5cd91e067b3d3fe730dfc5c  release/kernels/rokilllane.sv-hosted.log
60f55bce20ed9e6c1788af26d58ea8ecd815d3b12efa78bf55e9e664029904ba  release/kernels/rolaunch.by_instr.json
a9a8744eaf1baa600136e24d3ffe34e844159d91d441031a150531642c7d49cc  release/kernels/rolaunch.by_unit.json
e06e2c192d5755838ab507e6b114f83ebecfbe2d6958bf974af1aa97c77305c7  release/kernels/rolaunch.ccvtrace
1ae9ee348153544989479e7bb338c0575185fd96b57e46c04f5f6cea41543d09  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
a2fdd0ed848a3ea0233d26d053c5dfa4365609781eb01b752d832d9cb4c93e0c  release/kernels/rolaunch.sv-hosted.log
5d1114362eaa181a1791f400bba01719985abdf27da35deceaa985654b0467a7  release/kernels/rolimit.by_instr.json
8398885487bcb7361dc37ef6652026398f3e83eceec6e2e8a6611cde695eb2f6  release/kernels/rolimit.by_unit.json
bf90ad22f36daafae38bc0127ddc3d91f03aaa365c31f4fc8c30ca130a8eca03  release/kernels/rolimit.ccvtrace
61b127a6df6230e07f39274d2637c787c4241a341ecfe708b37ebb4687cc7de8  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
1caa0e956328b7e36455dd48bb8338160a10c74b3df9d165d62329523ea42ab5  release/kernels/rolimit.sv-hosted.log
f18326bea829a9eab77e2f115ac8af548b4402ddffc4410a85e04ff922dd7820  release/kernels/roload.by_instr.json.gz
3e5780e7915a973486e876fd48a093f24ec20da4a5fca822623fe4f130af1a5e  release/kernels/roload.by_unit.json.gz
ed4e9af945164fb3ad7d63473f2196bf303f454858aa58be5162d4121e8a3f07  release/kernels/roload.ccvtrace
852fc8fdff4e7be00ff0b76ed10d30e994b23f59cdca71aba870562d3ef344a6  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
8edc0051be615e5c4d27451a36c901aa1b4172102fe9d27192197b4f1f6de329  release/kernels/roload.sv-hosted.log
c7f331b97aad3621a4fbf58c182ec7f5ef278f43b91c5a8b7057435cf2ab2a73  release/kernels/rope.by_instr.json.gz
4772ac9fead3a328ed706bebeab858a1980ebe9eecfae6954a0055092a6b15cb  release/kernels/rope.by_unit.json.gz
39f976fb83d4ad1deea0452bcad5415bbfd57a9e6c75cb4eaa6c0a976fb50382  release/kernels/rope.ccvtrace.gz
66535545c3312bcf6f7fb47b097cc322aa7f9f4a2594c33085a9c0009f6c6e28  release/kernels/rope.log
d55f9efae392dc8877c102c01c0810e7654b666b6ede386328108164c6cf88f3  release/kernels/rope.oracle.jsonl
4d0a114774536e2354d21d6cf9025a54145878ac1e804fe8105b41e3e8c2d996  release/kernels/rope.sv-hosted.log
fa9223aadd2bc67b94d33d94388a9c009c11e754ebb3634d152cfe85c4f89725  release/kernels/ropediv.by_instr.json.gz
35a74bf8576538f74bc3ca2b0828d8f52c16244e9d8bbf62742a0955837ec29c  release/kernels/ropediv.by_unit.json.gz
2b8f4d8de1d62d4a1957f82f6ff6e23ded7853f4a4f0f0c5e630898357d7e8da  release/kernels/ropediv.ccvtrace.gz
99747d0f51c91e3dcd92a2ffefd4d8a3e23feab8d3462bf260ecfe74a12f6540  release/kernels/ropediv.log
10c0ec6ec18b7b44638c790033109198c079d07c1537bf193353ccedd00a920f  release/kernels/ropediv.oracle.jsonl
575c8b915e6be0716a917d6f4c88d993b5b385160cb0f5ff15ed15fa10f3d956  release/kernels/ropediv.sv-hosted.log
8df2c2cc9f88cc24f93e649431a8e2edf608653db5f795980f56a81188a03698  release/kernels/sel.by_instr.json.gz
e6d4a0c6e469d101418e77f1d2f8fcb0dd595966b442a4769d16a8fa85294c37  release/kernels/sel.by_unit.json.gz
8ab90f7e3c9f82ab3609f9b8878197689967dd9e2932703997c5b93f44711074  release/kernels/sel.ccvtrace
b2728a09094dc6405051c5ef19d43cee4ebae2db1a7ebebf6b01610fc596a773  release/kernels/sel.log
87f6a81e8afa004c8039bf2f61c90176fcf29ab29bb17ac44aa016a5cc8438fe  release/kernels/sel.oracle.jsonl
050d64926b29edbd6f2ff8e9ae6be7be3952bfbdd9ee8d136a5b31964028d99b  release/kernels/sel.sv-hosted.log
c5e09961efa7b69f21505dce3e9dbd7bddcde07d59ba7872fbbbf8d8cb4b0a0e  release/kernels/sized.by_instr.json.gz
864155414cf583ea4ab761ac08e126a1e153261b1657131cc1e15583efb42ec8  release/kernels/sized.by_unit.json.gz
bfdc00e01e205cc1a692dce6263a56300a80d5584d42df02d1fd13e32379c201  release/kernels/sized.ccvtrace
aa97f1bc29e42054679556b4614309e1de4eeac54ceaac98807f3de800bbc795  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
f15d3c1b6a8124fa2273703bb01b2d5898a611d6296318250da0a46d08afaf94  release/kernels/sized.sv-hosted.log
a1e870ac0bf1ac9840ab4740ef891c0b2f0310ea3ce6fe8774cbf3b6836b2e2b  release/kernels/slotform.by_instr.json.gz
a842b3149d8ff45368ac915ea32f3934e9fa355e557d3e4522327538907cec18  release/kernels/slotform.by_unit.json.gz
bee72bb49ddc65e025cc4a6c5d112734a607ebc295eb0467ce967eccfa638c92  release/kernels/slotform.ccvtrace
a5f473561f795a714fd00854059c545047e0017f04e4408bb97306d21c926200  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
b579b4d346eb845b94c4c20f87b3fbc2490787a7edd051fb08364c4481f61181  release/kernels/slotform.sv-hosted.log
fac8ca3ba96cc20f7b643a8093a51535f80b74cdc374bf09f8ac748e231d7f26  release/kernels/spinwait.by_instr.json.gz
443966c182019dcb44355c1dd994ce828af2fc54c8cdebfcc9550acf056c1b3d  release/kernels/spinwait.by_unit.json.gz
db931bc9586f010880b607608348eaa4b4726206a2a621e2251792bf5e73540d  release/kernels/spinwait.ccvtrace.gz
dfa9d6c86bfddfb9244f6b6f8fe567e5c4503ba7910bddaf037223823228b6fd  release/kernels/spinwait.log
868920637236c878b33779bd450439466fc3626996a3164573dc11d437d5c709  release/kernels/spinwait.oracle.jsonl
cf7b237638579c4e89856f090b6bb8e6412ad6e06cf136a5942c8563166f9784  release/kernels/spinwait.sv-hosted.log
823e9e6c14171acaf39036c1bb3b48c141915ec384baa64d0541397a36adf88d  release/kernels/spmbank.by_instr.json.gz
52169183a0ac63b1049d6a8e0dd00d37bf8e054f6d5d76c04a24cdca4e20166f  release/kernels/spmbank.by_unit.json.gz
03dfb5090f96ca7bf9fc9ab6732f3c62bc4d8515415724582afa7d4542e81b8c  release/kernels/spmbank.ccvtrace
b84eca1dd7d1164100af0a3c09b96dcfaab15914b89b8a8ba5160c5c5be037c0  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
8cf212bc51347bfe3791e0656aa0f7bf582c6cf04f11cebcafd913c53224b071  release/kernels/spmbank.sv-hosted.log
b5997d21c085ff14331b29029a8117c19f9e06c3c414a4ea1f0c5c8dbcf9796e  release/kernels/spmlast.by_instr.json.gz
37ad4abfbe6892fa19de5b3c042e1444ecafdbacdef343eb5192aa03e52ec378  release/kernels/spmlast.by_unit.json.gz
75fa96c85cda34dd391db1656289d5454393c264e5d589aa0815547428c63ef5  release/kernels/spmlast.ccvtrace
e52605d12d351018e6f888b53324bfa609bbe363c03de97d37768651e6f62d8c  release/kernels/spmlast.log
058bd26df96d7abac4295d031ab57caba454dd288a7dc17e70f3a95259914bff  release/kernels/spmlast.oracle.jsonl
c873fd9bb47952ccd7dbf0575af79b41195cf076061f82a544944967cb124d5a  release/kernels/spmlast.sv-hosted.log
3a0e3e3dc8d5a059e9a4102e34abaf29560b9eb11612fa543ed3339d6880071f  release/kernels/spmrmw.by_instr.json.gz
81064ec7385a90f29e4d09b4a64c8c654743d2911c1ee3f0737f4d10c3d23e59  release/kernels/spmrmw.by_unit.json.gz
4bda65d7379c42cc0e9b0d496eec3b1aee466f72b471f6b12722486264080919  release/kernels/spmrmw.ccvtrace
1704c3a0998667fedc8d0ab99f29db4a77fb0bff5f88ec1db3b4842b1176775d  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
54c40e04c32c3ac105b13d34398025dcd697cc4a9b69fef089994cc8ca87541e  release/kernels/spmrmw.sv-hosted.log
37f5674f4464a420c928be89a60b219f669bd58aeb510273b1d8fb8e79be357d  release/kernels/srd.by_instr.json.gz
a2322f2a9b51f70370666099e75470561bc5da1613186569b7e8caf60d63d5fc  release/kernels/srd.by_unit.json.gz
e3418b6c4f653064636907026352c35cada3d710aff9ab6ed097ad07d7094c09  release/kernels/srd.ccvtrace
39d8778e6e0949207b37d39811eef87a97d6561858b5daa641e83d14fc6e1031  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
642f1e69c6a5eb9009df1cbe3dca27d226d368aaa550f6bf9502c6b6cbf28afa  release/kernels/srd.sv-hosted.log
4c32426a27d4bcfd0eff1bc62ddede354fe33a72849ce6b15e1eb0282200a49f  release/kernels/stall.by_instr.json.gz
d789aff1d66627769d7564711f0bb1a561443e10c30894f7af2b034a6be229f4  release/kernels/stall.by_unit.json.gz
bb28a9e244cc2789ca2c7800f43f825cfed47886287124da8dc0ae0d573cc49f  release/kernels/stall.ccvtrace.gz
0e88c479a139c4ca840a07abd1aef4f30a774b6ecbb66cd80a2e80f01d6149f3  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
c31fa316286675d61e0fa42ffe5c469328dcc4d480fb598506d956332e44a1bc  release/kernels/stall.sv-hosted.log
3fe9a5c6ceb8912b0b431a34b53a88a365a5df5b2c4aaab88e0e70b47c534cd7  release/kernels/stream.by_instr.json.gz
c230f62fca07eb0663cf78cc940de08874add598d611188cc5ecda27aea8ddac  release/kernels/stream.by_unit.json.gz
afae418e06bff4468ed80d81734b21c4624c750239e7d0bedf10e0b44ae43ad3  release/kernels/stream.ccvtrace.gz
b5030b86259ee30a722bd942b386c30e102d4434dc38bc15f026f7d19f494052  release/kernels/stream.log
889029a6efd1eb4fe5ba22a085974ff59107044c44255cc3de5c186597612098  release/kernels/stream.oracle.jsonl
fc37bca3311fbee63e2bd7c63b15bb5654d216b8635041d9e11bd60934202ab3  release/kernels/stream.sv-hosted.log
a7eb06071ce155bce1cf3b21cd44f61a0a8dcf59d7c160401738b810b65bbd3e  release/kernels/swap.by_instr.json.gz
d5e764d2ca33866f41f6f5ad4b6697324480474be0a3e387f93db24fbf29fd39  release/kernels/swap.by_unit.json.gz
e9416c4703de2738c85eb7ee79f43c5e7a3dde88840e2572e248d2efdb908c1c  release/kernels/swap.ccvtrace.gz
054dfe53d8a783d166ad09aadc71f6991f92c3af5d4e2110c570b882607f9821  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
70fdc529f392bb69f1afdf87876d902642546a62c42f29e55bec42f5d595e988  release/kernels/swap.sv-hosted.log
39b0e7e60db81dd1720e88ee16de857975f66a7ceeb0f6e2fff6a702a36cc2c6  release/kernels/transp4.by_instr.json.gz
e579bb52bd1fbdedefcca4c1c80eeaf81178a7cbc64099e3ec37d9b314968afa  release/kernels/transp4.by_unit.json.gz
a38028db66e63b1a78aa65a9d8e28ce7332275a9ec0196eeb69208e15ad99e37  release/kernels/transp4.ccvtrace.gz
27cd028eea4a497cc3faba1c47611b1601f16e3a332eb70378a28428599d4026  release/kernels/transp4.log
06396ace3ac19677fd39c700e408606e5bdbacb24997d663bbe8872e63dd74fc  release/kernels/transp4.oracle.jsonl
717c1240ba6b0b0548e41657f2d2983586272559b50e89114f49ccfe600ffc59  release/kernels/transp4.sv-hosted.log
542a5ac6bd066340a4e6ce3ea6a37f6e235e179ae432da9526c63b22a651d279  release/kernels/unal.by_instr.json.gz
f80ad74ec641ad050ebc759844b7d82e933339714ddc5c44392a3fe9cec356ae  release/kernels/unal.by_unit.json.gz
2a3558ce007e790d31cf1d50f51ce57d38d1ea72dde09ad5b7e7784c3ee5984b  release/kernels/unal.ccvtrace
c530106e351856f93c101d8631f38e5fbfed73644b5c3f219f9b1c7252d712e0  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
57001b916916c5d29a38e200d5f1e6cbffd61bea79acdb993fdcad30c26f063f  release/kernels/unal.sv-hosted.log
3bd7eb146664ec8a684d4c7b8c46bd87a938d97a0d1d0503cd6f9a5cf83f0b77  release/kernels/vadd.by_instr.json.gz
0aad490b0766de369915dea6baa7ddfcea94f569dbd3f91755dfca66f05e9d23  release/kernels/vadd.by_unit.json.gz
0b9454a242314a63db737567a9841ff6db61e4b5ed0e2b058321805c406734d0  release/kernels/vadd.ccvtrace
67d8a086dcd94c970ac0bf61d7e39c7a02f1397e4ec19871c6fa0d8793db6ec6  release/kernels/vadd.log
0276b6d0611a4bbcdc004ab3987214aea138245bc7217504147331689a9c0880  release/kernels/vadd.oracle.jsonl
f308398ba50d486dffe30be0b34fd93d67e3e1dccebc6688ee24f8ad66cab844  release/kernels/vadd.sv-hosted.log
4eeb99c433e05c3c54dace0f9ec6c324fb0513803768eb753d74b941fd080f99  release/kernels/vadd4.by_instr.json.gz
851240fa30847f73441448850747b329df4133cf67e840b610c663115fa3b01a  release/kernels/vadd4.by_unit.json.gz
4560adac056771cd126b5d9e03c12699d41eb501a2436396d0551452e4c259ac  release/kernels/vadd4.ccvtrace.gz
079dc400557cf2b77935dd05a24ab31beafaa804b31be7d8357edb281911ee16  release/kernels/vadd4.log
225aa18fc9f38aa9ad615aa11de254337d59fa705877553d873062c68366e0db  release/kernels/vadd4.oracle.jsonl
c4d5ac651dfc6c4c009d9632a520a9fae0bc18af4eb547329201eff95a5d5d84  release/kernels/vadd4.sv-hosted.log
52d67303ea6dbdb20410c67be8fe04bed26c5e46d761c8bcaafe9c835f8b7f04  release/kernels/vadd6.by_instr.json.gz
5359a66cdf4b640d1609f1f7450f3d733bb2107a97e9df607608089448dc09fe  release/kernels/vadd6.by_unit.json.gz
39e1800466acdf940f71b5f69dbb13d37b66b082b4d4e30a2505617875f94860  release/kernels/vadd6.ccvtrace.gz
e9ee3a628c4e3dfa715fd96a10d6b769e1921db87cde96db8093c31ab359d559  release/kernels/vadd6.log
10335385a8b6359c5e8310565561a4a5febfe318ef4ea0a6e537be2d372c54f4  release/kernels/vadd6.oracle.jsonl
ce79aaea4577d4375567e29cf07deaf888109f7c3c2062d400f57cdddaadfdfe  release/kernels/vadd6.sv-hosted.log
53928bdaa95433b51e29280499a407cc74324fc15f82c972eb60c1ec6d8e2afc  release/kernels/vaddslow.by_instr.json.gz
aec4adf0999ec29a9dad22ed545cb9274569bf463f36ccbd049e4be0c07fa4a4  release/kernels/vaddslow.by_unit.json.gz
9c1905851eb04c6ffbf2e266635a061817a97fd033084b6440a224c4df2dee1f  release/kernels/vaddslow.ccvtrace
9de5fe6272a37ac2ec5f602517a88862e52b2595648ffe82fff371f4af4ba140  release/kernels/vaddslow.log
e9e6218e8b8450e9f9ff6b39d659c994a1e51c527a0c5bd10d18b5658ae0e344  release/kernels/vaddslow.oracle.jsonl
016e161424df3eea5c440b7e102e50b2730d5d198421dc930dd090e1437ebe8a  release/kernels/vaddslow.sv-hosted.log
8e590356da08d7ac695b91242b05bb4728245fd4de1a3ffa6408aaeeebd8e290  release/kernels/waypred.by_instr.json.gz
e13cf5503e0138ec7ea32d521ae032db9729f48183290a419f32edc758d1e3ab  release/kernels/waypred.by_unit.json.gz
c3f54adc7ccd2b6ca9e24b0dcf2807c3dc77639cc5d693e83ea961cc50d2f134  release/kernels/waypred.ccvtrace
d94f2552d88fd4c716ef2ab3cde6c56c67d16c05f9fe9db1366f4af2f30a5b84  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
7deb52a72d59d7758bada353897133951232bfd7fae1fd8e32452701bf9902d4  release/kernels/waypred.sv-hosted.log
942507229646a1b6191728faf0a9b9fb881107967543132e84caed5a2b3685ab  release/verify.log
692e1dfa6d6d734c6a09e89cd0ddf512135aa1a8b07c26617faf360b865e49e3  release/wiring.txt
```
