# Snapshot snapshot-2026-12-10-7c18669

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-b38c7f66-le34d0` at `7c186691a0c0a58026e75e993c7d1b40dd139865`, and this branch is rebuilt from source by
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
| Source | `ccr-b38c7f66-le34d0` @ `7c186691a0c0a58026e75e993c7d1b40dd139865` |
| Built | 2026-12-10 (UTC) |
| Gate | `tools/verify.sh`: RESUMED PASS (29 of 31 sections carried over from an earlier run of this commit and tree) |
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
| `lnorm1` | `name=lnorm1 finished=1 cycles=3905 from_fetch=2833 retired=526 issue_groups=526 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=44/67 violations=0` |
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
| `transp4` | `name=transp4 finished=1 cycles=2425 from_fetch=1353 retired=976 issue_groups=976 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=44/67 violations=0` |
| `unal` | `name=unal finished=1 cycles=1294 from_fetch=222 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/67 violations=0` |
| `vadd` | `name=vadd finished=1 cycles=1351 from_fetch=279 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/67 violations=0` |
| `vadd4` | `name=vadd4 finished=1 cycles=1735 from_fetch=663 retired=68 issue_groups=68 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/67 violations=0` |
| `vadd6` | `name=vadd6 finished=1 cycles=1991 from_fetch=919 retired=102 issue_groups=102 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/67 violations=0` |
| `vaddslow` | `name=vaddslow finished=1 cycles=1726 from_fetch=654 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/67 violations=0` |
| `waypred` | `name=waypred finished=1 cycles=1414 from_fetch=342 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/67 violations=0` |

## Manifest of release/

```
27dc0cf34023bf96fd60f5a7d391746741ac750328bbcee4a6f042db4d795373  release/kernels/addrhigh.by_instr.json.gz
b7f085a5d2fffa9b93fcf7c0f5a8bc1a4e32be48634598e0c4569afc2b122b53  release/kernels/addrhigh.by_unit.json.gz
06f66445abd21de1ec852266661f6e65e7d3a28663d2cd6f536a2a06c6337f63  release/kernels/addrhigh.ccvtrace
5d2883fd7816fb63fb93027579895576421864c272282600fa544befbcb9db0f  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
ad87c4ca60b6cd83c5219f573b5917f016a7ba50ebee1ca071717b1a2756aac5  release/kernels/addrhigh.sv-hosted.log
ffa83d09de6e8b729e1ab9e1b9322a738b5aa7eb9949e47361c86893f9ae19b4  release/kernels/addrlimit.by_instr.json
07a20576bf547d24c4e1a8245f0da3ce07ddd59bafefbe7741907e1451d36485  release/kernels/addrlimit.by_unit.json
c9ff3b94981c221a996a76783c54a715111950d3adb1d7f31e813338bbe0bd37  release/kernels/addrlimit.ccvtrace
786e4fbbc4156bbd8452388fe8cd4580b2dbe44c9319d2ecccd4448a4acad895  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
bacf3ea738a41fcc3fcccba5373e1dea6eed34fcb9a263b2803c6411e61f64d3  release/kernels/addrlimit.sv-hosted.log
d6dc73e287ad7016aad5b9ebbd05f4f3ba4caf1c89531360e9d7e517a2a282dd  release/kernels/addrneg.by_instr.json
17ff575a0a7566d22855b8d35cd9f6ede86f4d404a804841583917e725e0348c  release/kernels/addrneg.by_unit.json
8157da7cb85a28030ae7364297ccac7d5d21ea3731d1cba6bdbcb9576c8520c6  release/kernels/addrneg.ccvtrace
e983800c48df20a5a7f7f0e63640f2a6862d5fd04fe9136f32109da17e69e890  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
2708e28c3fb37aea00a98d5937a35472d883ae55bc81113eb017658b2e4b7230  release/kernels/addrneg.sv-hosted.log
0cf436c0a2f4af08ab10df82cd8ec80672b98b05637223cdee73b9ab8f90ae08  release/kernels/atom.by_instr.json.gz
7677c8c2edf515736d2f57f5a31a4a6cd8239c73b7ec1e1df87dda079b243269  release/kernels/atom.by_unit.json.gz
338c0e4aed8dc308319071c7a31b0ae26067555f3d1ad8f804187244c11a4986  release/kernels/atom.ccvtrace.gz
ba1e8f6fc2a4a6bf440d7d6a23b6e108742388826dbf9ac16134567eebd688ac  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
3e344b55005f3ba1ed51f2f830121bc9c24668fb291d1f51152cc1d8f0e78282  release/kernels/atom.sv-hosted.log
1f172eb7b337e76113e52c261ebad200e06b925c2000f3a26180001b98b0d52b  release/kernels/atomf.by_instr.json.gz
bc4dad42a7541077ebb3574fe00c23d2473fa0c379b1fcea2810bb704f3ea7f8  release/kernels/atomf.by_unit.json.gz
2cb4bcc51d41fca709bef6012938e8237ac85172e073cf3498e4fc60182b6d95  release/kernels/atomf.ccvtrace.gz
98e42096a8fe4b4bd46e0875fe607a7d596f825ceb2cec02e7cec7e54c948780  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
096ac3882c58f2c4173221f5a91ebbdf44d12501896560f71f65fd8527687e6c  release/kernels/atomf.sv-hosted.log
9f848a581990df245317f5f15dc8b29fcf1c0131065cb6c54313481b5760e9e0  release/kernels/atomkill.by_instr.json.gz
2bb3c2a8a7ba064a32ea76c7b05a605ad33b2255a767fdb4e128a96e9018d02d  release/kernels/atomkill.by_unit.json.gz
ccabc69485e93281f990ff8e4ce5e5a1acda3afdd97e6d259acde9eba60c9c22  release/kernels/atomkill.ccvtrace.gz
09f96ff7b9f23d07e5a7cdbd563652b3a5a9c1daf2b6cc41f4516ef1267da263  release/kernels/atomkill.log
af49c708be9f10b75777674a665ac2bbc0e60939fc65ac2cb25ccddd030125e2  release/kernels/atomkill.oracle.jsonl
e49482bd58d573cb540c1680f2dc91b6a427a0f07b4288f46193289cca83b407  release/kernels/atomkill.sv-hosted.log
14d92021078ad4049bb45bf62d139e1847e12849c9d609da8bdfbff6d5ab6ff1  release/kernels/borrow.by_instr.json.gz
47bd72de874ca197602ea77ae132baf5d876ebbdc8c587ebe5c9f40947ee3d97  release/kernels/borrow.by_unit.json.gz
19a16adb37c95d774bf53c5d332b816e2ecb36af35312357bda973983151d5e1  release/kernels/borrow.ccvtrace
55e59b4152b5fb55fe56665399242ebda1a0cb9bb4dfe03e0c18d5bc0abeb57a  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
dae3ec6b0ff6221a1815b4724aa6bfdb527b0a54c26e4c561bbb99b105cad7ff  release/kernels/borrow.sv-hosted.log
e89609aefc53818f3f7ddc85dae368b39cc613e3a68452b0192deec6b6383dc1  release/kernels/brs.by_instr.json.gz
5e60d520908532e089f73497796b8d95557a7a27a7e0a9481538cb16f0410da4  release/kernels/brs.by_unit.json.gz
ee637a67723e2a5c3012fe696f5544108f5c59ebcc42ebf744e2ea17e3458651  release/kernels/brs.ccvtrace
2fc0e5f258a3bcba3906d3f81e9563400d40dbf53ebcf6c0229ae41264a0ab6c  release/kernels/brs.log
e3c1cb3379580cf1aae44e8ddc8e846ef6fd661a573cfe0a8d4444b18a14dc56  release/kernels/brs.oracle.jsonl
a597510c2edc032c3700a8b288d0be02753392998b308587b738582b747f5d54  release/kernels/brs.sv-hosted.log
3891950d7b62ed63d23fc2137530cfc5696de8f740937f668e36ae228b86738e  release/kernels/byp.by_instr.json.gz
79a4b23d9a81d2bc5e23d223cf185b8915ab70ba768c284f1100d739826521e0  release/kernels/byp.by_unit.json.gz
b3759350101439e00e6a882570af33463ac6efabfe02e75c597c6830de78470c  release/kernels/byp.ccvtrace
bf7361e927612d927a20fb39cf46acfaf3c6e82badd380d3469946c340032bc4  release/kernels/byp.log
5a03dfa4f3603fef49f1e3639e74e34152ca3ca5ef8e41eb959f8323040fa2d5  release/kernels/byp.oracle.jsonl
468291691b1307700655ec2408c05bd80ae5af06c76725bf8cff1b26dd6a9d8b  release/kernels/byp.sv-hosted.log
825ba3716335e39d709911ba9714411518d3bf3834b769f4349d14ffeccd5c2d  release/kernels/callret.by_instr.json.gz
0ad21139bd87fa3746b8a99330a0e93d2240cafbb9f920d71cd41604e493bb1a  release/kernels/callret.by_unit.json.gz
2bea1b7e8d9e37bb425be4a29e1abd6504abb58fc213a13338a3e1cd91fb0e12  release/kernels/callret.ccvtrace
536d55f4c5a8f023a16d61544f93d3d52456972c7b392dc61c3c0f33125e4d80  release/kernels/callret.log
9b1d1b50b527f732362f837250aa2f26dabf3e76e16a4794856ebd8f105635b8  release/kernels/callret.oracle.jsonl
eae18ef35345f2fb52105edede52186a607bf20d3ee38711c6e00cc93a855b63  release/kernels/callret.sv-hosted.log
c56e419dedaf9f744264c103c941a93f55c6bf68fde82095c0ec6b0fa37eddf7  release/kernels/cas.by_instr.json.gz
9cd4520fb16a1899acf0ddd0fd18f0bfc240099b46343f2c69a8bfe741c9166c  release/kernels/cas.by_unit.json.gz
a4e4b2f8cdeb571a446a0ed85ec0450ede59adf7a1f17693314a6c670c253baa  release/kernels/cas.ccvtrace.gz
391e48ecc6c6ce4b052783c1de03ddee6d0501308c4b4e82d0f6b874baf9d0a1  release/kernels/cas.log
0ab31a9443336fe5d08e1a5fa5fcba3bc279b19022f7c5007908d39d8ef39536  release/kernels/cas.oracle.jsonl
6f23cab62f3ed3d0e0aaaa1bb004b663db8d6969a2b1ffb8b79a499da3c2079e  release/kernels/cas.sv-hosted.log
1e4943c033feab1eb8f7fa44fdd43f14636c29231ceb57f2a944fe6ca86972f5  release/kernels/chains.by_instr.json.gz
6f4276b0dfc096eaf111a0ff66db2d1438d9233b76b9510a0cd5b1dd0ff3f3df  release/kernels/chains.by_unit.json.gz
63ae124445d211fafd092a64ab417f1906d32872b97eede91806c2080e3cb920  release/kernels/chains.ccvtrace
76aca3c1fe91d12da1d6070b369d62d6604e2a11b2f8b58ef123baa8f6ccd6d2  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
39f1cace185bcb377d39846d881342bfae48cc97f4fd73dcb9a936d6e0c15ba1  release/kernels/chains.sv-hosted.log
9c0db188e559bb9438c495c8031caa3a1155c68410ef33b4e5132b6a0f09f8fe  release/kernels/coll.by_instr.json.gz
841feb744fd507fedb871735d435ec046f1a657c7fdd399cb66cf8332e327e97  release/kernels/coll.by_unit.json.gz
2b42c7537c73670dac9e9ae5c40bf84e8e77e5a6cb9a5f3fb9f31f3bdbbbba54  release/kernels/coll.ccvtrace
860f7ecaa04899bebcca77635ccb04150524a88090947693596c0a5ed47f225a  release/kernels/coll.log
dd718d23c88df5dc7d92b055d8542865aa0e029118486af127312a8a578cfcbc  release/kernels/coll.oracle.jsonl
7aa7fc313ff3d62f58efddb92b40f0b0a984da6d1d098ec441defa318cced005  release/kernels/coll.sv-hosted.log
e9f024085ab0a716702e5718f5bcc3dd14607e95bd62b2cbde58f144661f6d91  release/kernels/div.by_instr.json.gz
5924051a99845dfb922b56dac07981fb5c6dba2ff28df496656e8da2a46d60e1  release/kernels/div.by_unit.json.gz
53a7e7aabfedda27204abb57fd8308554854c28cbf15823c275ca5ded81e4cf3  release/kernels/div.ccvtrace.gz
24552ff5d2be3cff11b06b2299d0e1cab9f1d6ffb5f84a858cb75d676f213ed6  release/kernels/div.log
71a567b85cf85622631490187563de9a5661099c78a590adff4ed0a0c3d24c16  release/kernels/div.oracle.jsonl
983ae7d346f7e51994185b48f9640f4c106819bef56627ee5fb3592babaaa162  release/kernels/div.sv-hosted.log
72d4f72945d8f139fd8fe7b2fc0f4583b4f48750e13d384ce22f348c04bdd96f  release/kernels/divchw.by_instr.json.gz
b7025b70d35140e06c2fbb6015b836e592eb76109d1566be761fd8fab91925c4  release/kernels/divchw.by_unit.json.gz
bee6b3f7d1f6c2b2ab2877e67c951ad264aa653435fecea4f60ab214324bba30  release/kernels/divchw.ccvtrace
76246feae939075b5fad740a529140b5df6818a3bcdc06474da3eef1fe7adf5c  release/kernels/divchw.log
58a541797f7a2df0a1c7528ae6a3edec212db90c7d3eb20656806f38b5c10b3d  release/kernels/divchw.oracle.jsonl
6e7fa48551e2d7507b917a517b5e956ba533960035ceb4b9d47a1b0c6b7957b5  release/kernels/divchw.sv-hosted.log
962b6c972d5e93df45f9c4c64c673adfdbac64fd272daa7a22df67aeeb2df9f7  release/kernels/divtail.by_instr.json.gz
4b7a4db4e8f6ea6533a707a6f20c7d892360146b18ff33d47646cdc85ca7093b  release/kernels/divtail.by_unit.json.gz
b9f79ca3b2ec6462d3d72e4f68ff974b4a56df257a759f7a339b1bdf3c85a082  release/kernels/divtail.ccvtrace.gz
926c0f3319cdff1f9989ad482c133773e82168aa209ab6460578e54c47840de2  release/kernels/divtail.log
75f11a75c9b3b336e446140af4579f05b46c363a76b7aab3ec88154a07ba097d  release/kernels/divtail.oracle.jsonl
9a0637acb3db7cc161ffe32da1375a5bde4a45704fa64f0e876f4423ee11a2e7  release/kernels/divtail.sv-hosted.log
9d554ad0794ab02d0f5e1e8f2f1308ae70b91dedf6e27f95cb46922d77901473  release/kernels/divtail2.by_instr.json.gz
337b0908f3a7be20d43ac901cdc0567c3a0e2f6f97e5b968cbe13394b6a36576  release/kernels/divtail2.by_unit.json.gz
52e48a4dbeeff2a7497dc5dd58f6a414f7164daae3e44a7c22c7865ed7c755b2  release/kernels/divtail2.ccvtrace.gz
84649a6dbc7b1ad2e0390c689172c2edec739d1e28188141bc3d195adb859900  release/kernels/divtail2.log
b2db6b05eb6cf4a0a7677e31d0c6c2952d5cab49d353f0bb1883fe0b2a20ed14  release/kernels/divtail2.oracle.jsonl
f1af1ebcedc03d2cf49dd857d79e50a03621c511b0c4a3e15aaa15eb62eb4c82  release/kernels/divtail2.sv-hosted.log
a4b3e793e7a46f8627cc16b8c74101f9f2793a4803ad7810f490b2d687963bf9  release/kernels/fence.by_instr.json
37875d6374ce4f3242bb8f7fcbf53c996d141adce7c97607fd5f94031b5f83ce  release/kernels/fence.by_unit.json.gz
d836c57cbf06a5ed5502d2e3c95a7cdbdb799949bebde00edec3b70def8f09f8  release/kernels/fence.ccvtrace
fe694c5024fc99f0bc93e707b279c0b36b8e493e234d7fdf0bbb446f57f0bc3f  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
c83952a1707995b9208b3f99cb21f8f46be0a53dfd61287ec3f2a057724dd4d7  release/kernels/fence.sv-hosted.log
b1b8fc4706cb7d631cdd9f0eff78775e6344a444c2712bd605ce3d275a85fc9f  release/kernels/gather.by_instr.json.gz
b0db479784148d3c38c7a97ad78979a69ef51d03d0855988bcfdef7ef25e944b  release/kernels/gather.by_unit.json.gz
fa5daec677c616b4e5643c5f2ae386718a356042df909aa778035729e36be145  release/kernels/gather.ccvtrace
1924c5a812ed55b8d8d2b66935fd3a9056bdd2cc66821adced234948fc2ae1e7  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
7f8f6b35e38a043e59ec0c10d5f763c1eae7bc70584ecebbd42671a388edbf80  release/kernels/gather.sv-hosted.log
87f5f2157228192c0176a4bcf50219b365c0c59a669400c98622bd8d14be1a9b  release/kernels/hit.by_instr.json.gz
c2b837db1d3279b968bda35cd06b97dbfedb8ddf49fef5b4ee7ed623fa28782a  release/kernels/hit.by_unit.json.gz
25829ff0edab2e490b8864261bc6c0c6914d6f6402c40c493a2fdd9e66a4b96a  release/kernels/hit.ccvtrace
fe55976fca6d2a290d5a073d9aad127c63d4a78e759df649fcff75a8a37e2f01  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
a7083e241a4931a4b8acb394c89fc25c240a9a5cfa9dfb97c581c35aa66ef6d5  release/kernels/hit.sv-hosted.log
b85486d6ff61160ea1c511f2bf9e3b9bb5a38e79a971f291a2290ee931e5939b  release/kernels/lanectx.by_instr.json.gz
21ea56413ce1011eff6ea39658c3416e87ef1753bfa90145302a1218525c7d9e  release/kernels/lanectx.by_unit.json.gz
273dbdec5c988942e37a7f809de8af5d251c7cf4e6753f90da19ddb163c666ac  release/kernels/lanectx.ccvtrace
9b2854e3b42da2180c33d58c830bb3104299a30a1f1cdd0221588be4684b9301  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
076f17de741b824ad055b9367a43a93c217f3cc449befd5eebb4ffbde0204ddd  release/kernels/lanectx.sv-hosted.log
0ce91fd94171b4724d71cf32286dd991ceafaa0c3a9c72a0c57fa37973ea7219  release/kernels/lanectx2.by_instr.json.gz
fb9c0cd459d8eca70009acdadce7f25ea299c2a664b51ad35d5baae0bf84e44a  release/kernels/lanectx2.by_unit.json.gz
d059b7beefd04a7ef91d4908eb3d60c745ef91faf5110ce1c9b8924fa4a126f4  release/kernels/lanectx2.ccvtrace
325a637e5a9a8cb5219636d9b09f9faf771137e6befff41f3a15bc9c11c45aa1  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
3b6ce489c161d7258e16f2bbcee5b29cecdbd893aec8168341d165d7b3f4bcf6  release/kernels/lanectx2.sv-hosted.log
04742e7967d42ed8bdc86aeb781859fa84d1f944018fd4c48251909d0cabd691  release/kernels/late.by_instr.json.gz
a68b91ed80f4b46046d45f17760c182adf68eecbf71f9b210aad348248723853  release/kernels/late.by_unit.json.gz
81cba8be21206d8146f156a7e50f88d0313f2325da99a87bf61fd821f1707487  release/kernels/late.ccvtrace
746e1afb7af07a507771447140bcbcc4a8e975f7c3920ef2f3fafcd39cf6850f  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
d61c4e37c8d24ed149b9e86ad145d3c1d2593c3fba75a8b5db31f49322693af0  release/kernels/late.sv-hosted.log
f27bd69cf2ffdfe9f8d61b4e6aed11715e6c6d5619aa1d39ebb94992c0f4d8b0  release/kernels/ldpar.by_instr.json.gz
111163bffd9cae25e855496460ee22f739ddaca34821cff46f28e64729f36125  release/kernels/ldpar.by_unit.json.gz
58122338aca40e6643a8f9c7b23b0c1d51d4caccc8dd213e9bc2340e6589dd31  release/kernels/ldpar.ccvtrace
6f8b2b4a3cfb9c8b9dfb3f19e0422d164cfb41593319cbdb58a0008ebc587590  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
a0e051d77eda9c4d922a0c187672f98a7a25cb7f1deb360d9fd69461b87e98b2  release/kernels/ldpar.sv-hosted.log
6bcab572edcb97b7e7ba700ce37966944e91b37945b882edb6c2cce940e41635  release/kernels/lnorm1.by_instr.json.gz
aae1ecbd8351d673346ca0706c3ba7e0fe222a2d4874469ec7dcf4d32b765c63  release/kernels/lnorm1.by_unit.json.gz
8818e0cdbd4e8c506aeb22ad0baf478c9e9d0831612b856ba321a2202948a3c6  release/kernels/lnorm1.ccvtrace.gz
e016e787b313814264c87007bec40bff7eeb7e53410d46a49861daa679c55725  release/kernels/lnorm1.log
a8d85811af988a1b9fc00db1517300af3d93ec8e589e403d3b9113fa9e0ffc86  release/kernels/lnorm1.oracle.jsonl
a5d29c3f823e77df8ab437e3a9bd0beafb8bc329c008b29fa815433d2bd31faa  release/kernels/lnorm1.sv-hosted.log
77bd93e4da1fd5107ded7c22e5f923f39f9773a7b4d8b93b513de446823461f7  release/kernels/localsp.by_instr.json.gz
214092abb751153bfadac04235ab0b16ba59a0c7ea2e446001d376182416a07f  release/kernels/localsp.by_unit.json.gz
c6506198f21963f6df9b402eb1c58ea408ce27d6f752233c65044aa814a61464  release/kernels/localsp.ccvtrace
05f0f442aaa84ea751b96e1989d45a220b676786dad425f6e1478621bf7f4dea  release/kernels/localsp.log
55e3c9f36e7f7d38c0ddd38903aff4bb4509ae862015c592e6b937ea258042ca  release/kernels/localsp.oracle.jsonl
36aa91f84ad4c256853b77976cd8465964a8f2df3ae25d42aefce8b48fadbbbc  release/kernels/localsp.sv-hosted.log
b837948c0cd86c1e9ed1645bfc904fd40bf6007e562270c73aef8514307393a1  release/kernels/loop.by_instr.json.gz
8236f93b5ee485f25de4d2c5e3a543696b623dced1558fa50a59af07b5b277f7  release/kernels/loop.by_unit.json.gz
302da080c80ec4e62b20ddf54b6f1891d3ce8e04074662d9c7e21398ab47b74a  release/kernels/loop.ccvtrace.gz
540e4fe272b735f444b206b488e276eb838b969f937a824fa4930b6cf868d2d5  release/kernels/loop.log
03ce5920c06c93e93516d8e53c3f7169f14e3593de204eacceffc0b8a3e32016  release/kernels/loop.oracle.jsonl
234bcde4410ec416de7863111b67bc6a0b531c842eea80985d9380b7794250f1  release/kernels/loop.sv-hosted.log
0ca9da7310b5d3e0de20e322969c38fa59c8d79d5f5ad0c3b73f29c4adaf0b15  release/kernels/merge.by_instr.json.gz
b0b172e3cf10eb54348678faa4afd22a2f17577a0b2301c7272b7f859314b5f6  release/kernels/merge.by_unit.json.gz
d2668403e02ad25793ed594a824b4e071f1b31b102b49b628a4600de482b3d6c  release/kernels/merge.ccvtrace
9ce85b26a3c5c8c95e60c33d330912377ff86f1733c1efd0e7705bba44aab4d7  release/kernels/merge.log
f96d28815f8756b1f5a45ded53e6170883d2dfa10f9eef0d14b8050b1318164a  release/kernels/merge.oracle.jsonl
41d8f33e0e4ba2095994eec92d52846352710027d6391c1e84a0f3cea63d1007  release/kernels/merge.sv-hosted.log
afd7ec88db3c895614231f2a3e3a07da944d77ffcf5a758b79a40729d8c56f3c  release/kernels/missrun.by_instr.json.gz
c1c4d23da9dcd04d6a7991ce558186d80910f4971ae46a4cdf3ba3ce1c4ba547  release/kernels/missrun.by_unit.json.gz
a522f5f82ec0ad9a96cabeea26993ef6854de7f888c706b2c32fee396ec194e9  release/kernels/missrun.ccvtrace
546caf1fc4e570c5fa21ad8ad7d76ecf74cf90ee65ab6107e9d25c7aa886acc5  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
da600ec7c89a7d34f2bd04e36a47d1412d3c859e29108e4f026a2ac5c20903b7  release/kernels/missrun.sv-hosted.log
4d7cc5d4473042700df104d0a65a52ba3ce24efc7346ba6d73702c9154afd0b9  release/kernels/mload.by_instr.json.gz
c0f03f4c4e98f9424863cf8e199848ced19d03f630f0d3bd8ce7b47a224a2953  release/kernels/mload.by_unit.json.gz
cd1dfb2ff29796e21606f3474d9bb8487043ec0318dfb7d92db5fb49bffebee6  release/kernels/mload.ccvtrace
cb6fcc526a1da7d62f5bb1528a38d473a9dd3218fccd175f60a4ae1bbfe0a932  release/kernels/mload.log
8000e477b9a95dfb9f0af964e8346acb9d36f1358fd06ffc4ff7cf599d2b8868  release/kernels/mload.oracle.jsonl
26a1f1cf1260e2e352979e4512e5ab4665b97503a02267568ba297e39e41c7c3  release/kernels/mload.sv-hosted.log
2582269deb5fd84c4ea7abe2363219836bddd3dc9876360c94d0271cb1a831be  release/kernels/mlp.by_instr.json.gz
1b95b2b07b00d8e91b3dd24fc2114de32c79501ad54c13dfde0df8c1cf94367b  release/kernels/mlp.by_unit.json.gz
566b00037131ea26ae70a5d03f1614b450adc8fa0d940a93e96a0b11db0b5f48  release/kernels/mlp.ccvtrace
72b99dc3899d8dce3bab13dfd71ed4a8a0a5be4de39b71de209d387d6ebfccd7  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
45c9e0b9dfe0897227001589ef21ccd3c0ec7c11460d5f896b1529b26f4509f5  release/kernels/mlp.sv-hosted.log
6205a37b6e73fe23f24e0a891a459b051d877e92f6fa07b0b7fcd3c43540322e  release/kernels/mwmiss.by_instr.json.gz
10b389eff8ef2ea3ea7cd969d3b7d36aabfd341f4de275bf705c1e859205ed69  release/kernels/mwmiss.by_unit.json.gz
8b5721062f111eec7d02dff5e658126dd40c5136d3a1543d926ff16e1fdb1d80  release/kernels/mwmiss.ccvtrace.gz
bf8b0d98b5d78c73ec0ed18dcf0f8852b61decb96b49ba2a1313d0beb81552b1  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
80a43ac9e94277e35a05e2568b43762e71a52360a94829d492390a64c12db29c  release/kernels/mwmiss.sv-hosted.log
709b8e1d386d011961da25544d55836cfe103f5281163f3efffdf7cf469fc576  release/kernels/narrowadd.by_instr.json.gz
ab4783b8bbbf93ff4157a37e2f6f8b998526d0ae0be02d4c5503a874b8c7db9c  release/kernels/narrowadd.by_unit.json.gz
f20528258481b60245028623072cc47cad49297baec800bca00c8f537fcb97c2  release/kernels/narrowadd.ccvtrace
0d11c7800fac8640f01a0247011a46f9c30d078eb45b6c470bd5a8b796f061a3  release/kernels/narrowadd.log
40a2cf629853dd404bb06b4a07e35abde3d12efc13f26ffe28f923daf2994574  release/kernels/narrowadd.oracle.jsonl
87232ef74ee0d703f9a31aa7ccfa15f1dd2ac90527b717cebddd9ed6f01285f7  release/kernels/narrowadd.sv-hosted.log
8bb15ee1e5ab353a2a919cf769cde2ecf2278ff4f5f3cfe83d745870bf3867e6  release/kernels/pgcross.by_instr.json.gz
fe543b50d17d391c78e8bfe3392a751c534573353d4f1ef523620cb93f510c5f  release/kernels/pgcross.by_unit.json.gz
4fc6c822895f46f0bb6e6720501004abda4a7b689528e62458fb4177d131bed6  release/kernels/pgcross.ccvtrace
27ca0954238da5efba2d76e7f171e374e5248d40575df33089c2e400c7bedf73  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
19cb456ca55dfe65fad60a9eb31b921aca38b92413eb9210a004ff028af6cf7a  release/kernels/pgcross.sv-hosted.log
4bbc1fd3161df2e520a27ae2ef9f510833991f84d95468939d7b6bc69a47526b  release/kernels/pguard.by_instr.json.gz
87ccae1277f29932be10171e3002818e0b95cf16fc1d7982ade443065fcae735  release/kernels/pguard.by_unit.json.gz
1fa009873c82e63f95dcab89a6cd07c9fe9b575bf5dccdf0819d3128747400e9  release/kernels/pguard.ccvtrace
af7fd200ab903daf90ad8c57211e9382ed575e62fd3c6d7a2cf281ead25192a2  release/kernels/pguard.log
690e56f1cb8d97cbf67124b7dff3ad0a90cb8981814cd1709cf0cd0e035b3bd9  release/kernels/pguard.oracle.jsonl
3a8a13914feb7f3f155b80db33d0f9391882359a9e76732faea2ffaf649792fa  release/kernels/pguard.sv-hosted.log
3052c56379cdef3200ceb0428e5c02a4b3acd4ba8cd4f50db0361832b01dbd92  release/kernels/plog.by_instr.json.gz
0dc467734f9e8c02819af460c55acbad76927f86cf493ba287be53ebad77d11a  release/kernels/plog.by_unit.json.gz
5ff13e4ca20f1b54c2a3d74158e7a4bbcf1d86fa56ee38384d9b74cebb5768cf  release/kernels/plog.ccvtrace
90025a6a84a324061dbd6d4611e41b50171925fb78edf6ca9d537ef7581cd213  release/kernels/plog.log
0c99915e2da60f4670da00504a6371d7d17701d4431e733a3ff8fa98a2030d6a  release/kernels/plog.oracle.jsonl
1881cff25fbb3bdf18d8a18d02964eb057055fb9462966460b04856bbb045cd3  release/kernels/plog.sv-hosted.log
6a13b975a9988efb79dabf8a2f4f6c37380301053d8cf3ad998ed7faccae15c9  release/kernels/pmovdiv.by_instr.json.gz
0366d7a07dbc19edc7d2f71be084949fc426bba2ff3e64b4dd12c7379cb595ec  release/kernels/pmovdiv.by_unit.json.gz
e075bfcb3ee5222f8ba915b4b36bdf7b4cb3c14e2fd4a9dfbe1274382e559a68  release/kernels/pmovdiv.ccvtrace
1502f6e1630c035673e78ec6740e10cd89183985e0fccfd5ce03a6c50b29fd57  release/kernels/pmovdiv.log
7bc646cff6166a51bdce03d7c1b7209e871f0a91d743083a9b910a80bcd0b33f  release/kernels/pmovdiv.oracle.jsonl
bb96d4f49181c0d386a5b9d2ec8bf835f36a436eeed0d968cc75664e3bdf8151  release/kernels/pmovdiv.sv-hosted.log
3bf76a0859f855309b7eb6b91f3adb18d6ceea5b6f5b597437550794844db3a7  release/kernels/predkill.by_instr.json.gz
29ec7d042d27ebc0bf0c5ff943e8fac53e78c0662d0780609be69b0845e6f206  release/kernels/predkill.by_unit.json.gz
92791a422e1af6b60bd379ae9062abf80882212278be1a1b245361798b22fecf  release/kernels/predkill.ccvtrace
af190a31134af2cec63c08de332339593df25fda3919be277137eabfd4b8f2b9  release/kernels/predkill.log
c7e0520a05c39e38fa15182cb9dce2cb4e69fa6f6ddc5114c55ecf481bfc8afb  release/kernels/predkill.oracle.jsonl
7ee38de98635afd64bd4688f57a3aeff418fae5c9aa285d1de50d9d37e7ac7d8  release/kernels/predkill.sv-hosted.log
cacf245676ec5cf2324578c7ca9c13a94f194ba0c8f002becd2320ef6cc04016  release/kernels/predlane.by_instr.json.gz
d07ddc27d9d33e7157f29794ea8509d28c5ace15a686453536b154f49f48f86e  release/kernels/predlane.by_unit.json.gz
81dca1c2370d9d1d21b39830815a494865f6a9aeefedf03b6dd0267428e815be  release/kernels/predlane.ccvtrace
80896ebed170dc9149a4a8dfa5118a45c0e8439192f52054041cc807d02ed18c  release/kernels/predlane.log
c45f4177b9e84fc8a6e36b13534a0c7636eb30a3f8531847100ce5e23bf404b1  release/kernels/predlane.oracle.jsonl
b7b5b7216874034e1584045927484bfc5ec987e11f6e01dece162fd41f2fe159  release/kernels/predlane.sv-hosted.log
c48bc9273ab5bc507a9bfc6c4742e6e1f77396f03a4ae110f2775bd583062509  release/kernels/predmerge.by_instr.json.gz
1c7f8231f9a4b9364bd942dc282193b1e75da7a419d2eee45261df640ac3b0e0  release/kernels/predmerge.by_unit.json.gz
475b57f3d90e9f1d9173592fce9db71bb826ff7ca572a1a1ac57d0ae8e5f4500  release/kernels/predmerge.ccvtrace
3e1b4aa8e47acb7fc1a958f1ecbcf3fc220ea5dca9bc77f4716465bd7470c259  release/kernels/predmerge.log
6c737c49434bcd08e3e0814c8b1dbf15c586ae74f7929ba3148ddcee2c62c845  release/kernels/predmerge.oracle.jsonl
3c7826e58d54ebbe56467370a78252114980c2bf94a2b0186e9ae49ca0309fc1  release/kernels/predmerge.sv-hosted.log
392044866b79d74ae062c87cd16d86d414312ccc4bbe64220937dc7706aa7060  release/kernels/predspill.by_instr.json.gz
4997adeaf80126f61142203d63205b8175483349b2b6ce7a2befa24207ce065b  release/kernels/predspill.by_unit.json.gz
daebc939545b34a9c504ad8083199dfb5811ede11164c627ce8f53262c5bdfff  release/kernels/predspill.ccvtrace
8582d98533a168ff04ee1eed7ab211124a3e4e5cd303307756cb76e7c3dfb0fe  release/kernels/predspill.log
b7c84c6478117ffa0f06da0e6ad1e4628e2683426a7911080810e78e06a5242e  release/kernels/predspill.oracle.jsonl
a8af76e4540ce85f3d7453df931175c3adb35192f45e0f81ca09408f5c9f8112  release/kernels/predspill.sv-hosted.log
8c6a900863325b91e2d24322db7f80a8abcd1ef409bbb95d458106a3fba0c480  release/kernels/predswap.by_instr.json.gz
219f91cd446be6da26ce729406f4aa88fbbf01abeaaefc74721b5124c48aa47e  release/kernels/predswap.by_unit.json.gz
6fbf9e1185f382a0780641f9fa28db7467d54e11162710de470b81311c52dba7  release/kernels/predswap.ccvtrace.gz
c8af64d8b1a20137bdbe70905d6854f6209fcdc39b49d29655f9e04b5ae982b2  release/kernels/predswap.log
a6d4f7ed517553816d889c7c9eeb6bcfd1f6c973fbf682ecb69f3c2de619f7bb  release/kernels/predswap.oracle.jsonl
e6fc3a522efd58e4187b887a65fcddd1a7f13b5a8844e91dbb657b2718c13314  release/kernels/predswap.sv-hosted.log
8740347a4afc09080569acab46e012b254af7e8faf296f20fd98b4425fbdf284  release/kernels/privwin.by_instr.json.gz
305d861b245f063cc65e5d9e187d531e7db917b1f91002d8b4a755e3f26115a1  release/kernels/privwin.by_unit.json.gz
814df29f346759fbc1db9118ff396747a543e3cfb2e482046057ef5a41fa4127  release/kernels/privwin.ccvtrace.gz
89a5674c68f8f3b7f783a1e7e70c1773a4272d4fb6543efe6bcac3efa4796cfb  release/kernels/privwin.log
861f686fc4480363472908d679d8815e8c957d768e7ab32c826930527b0fb7a8  release/kernels/privwin.oracle.jsonl
d06df5ab71aec9b7f217bd58b42d934ad90bd5a510980fe593f843f460723c7a  release/kernels/privwin.sv-hosted.log
aac1157492ccaf0a6e2736ede463f57fc76cf71b45d77c6e8aa1350759566f6a  release/kernels/provswap.by_instr.json.gz
96af6e5dabb9071cd2678556992b376c40b02f0c603672776be23ef89b6c6b72  release/kernels/provswap.by_unit.json.gz
95618732466c4cfe6176c4939b634f601d4ed3e8a08e38d976845e849c1ffd46  release/kernels/provswap.ccvtrace.gz
7597b9030834135a7f45149f2cbbcd4c532b76778f5d4db8368fb61e75960dbc  release/kernels/provswap.log
c9c32a793d54cc7401477f582487f7e8b345b2669a75337b8d6327120d98e5dc  release/kernels/provswap.oracle.jsonl
684f5001bdaa4732dc56c4d85d07da0a176eb5a4da2f420e4d7ea079366d2a69  release/kernels/provswap.sv-hosted.log
249b4f625ba8ea0630bf769bef044d6259d0f78bbbecfe6620cf1ad03d014a2f  release/kernels/retmiss.by_instr.json.gz
b0fb972e9003c0162e232dc9b65775bd27fb19b01c290a009fdf4c6005b626a2  release/kernels/retmiss.by_unit.json.gz
3ccac2cf78eb1a439faad1e1735b7499c74f8805144deb75761fb312e608c035  release/kernels/retmiss.ccvtrace
7c4d34a6294203279aa6ee83de5f34eb3f7c7ac15fe5e5cdc7a52b7754b93fd7  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
e8c3f4f5e3ccf8c60a592331bd6a273b5482fb23126897923705e19651043464  release/kernels/retmiss.sv-hosted.log
ceebd926faa32488748d6cdcaddd8d88a137e7a9386ede3937fcd5c3ae305919  release/kernels/roconst.by_instr.json
53d823729bb7285348d22c23143390834770c9ac6ef38814cf9085e34941975a  release/kernels/roconst.by_unit.json
1cb10e10e73dcbc817ceede1ca864680d2f39bed46944e6209d4eca4247e25be  release/kernels/roconst.ccvtrace
af4615f91c1a5e38d0be52563c54f242487db9b45a77649116eed731d83366bb  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
d134801ec8d55ca2f0041049975677969d99d218758f8e1ef7b8a10a08a5e5e8  release/kernels/roconst.sv-hosted.log
46b5b63a1c0960cf9f7ceadc5e150b96034a970636a00c0ba64ed41b664d3400  release/kernels/rogated.by_instr.json
41c3babe5511421344ce929d1b501b315770edbb056d9b3ea883533d1f593e9f  release/kernels/rogated.by_unit.json.gz
0d024b18ae1f3228d4e8b80b6b2a4a1296e62735c5b97618e300211272c5dac2  release/kernels/rogated.ccvtrace
ca6732568b36da79f0d388d7c68fe31975e165909461472b866628bcff81d1b7  release/kernels/rogated.log
7cd02bd4cceec5a044d6b4d6a80df1e68ed0ae71b0b2a953143636d5b809ea6c  release/kernels/rogated.oracle.jsonl
2919e192879aaa378dc5282faa457be95dc785a56971eb4e57c90d19e1cf1288  release/kernels/rogated.sv-hosted.log
cc864212bc86ba73eba8802fa9109b5a6de87673b9493a04fe866ba1b8c9516d  release/kernels/rokill.by_instr.json.gz
226d152a70f9d109502c2261f3437851e4038077a3f24e3b6b5a1d4260ed8b9a  release/kernels/rokill.by_unit.json.gz
e2a5bb9f913859c5f5dfc01cc6a014faf9cb9670609f3fbc97cdce848721836e  release/kernels/rokill.ccvtrace
7689d1a1a514b32f77fc5c4a697587082a7b102563319dc283a06ac200aff90c  release/kernels/rokill.log
94efcef96af469a512d346ce61623980fe86383188eaebd55120f716db596f14  release/kernels/rokill.oracle.jsonl
64c3135a6879dbe03858b260727e452c05ac8d119f2a53a81490e0b59bd8e7f1  release/kernels/rokill.sv-hosted.log
877eb299eb1523dc6c61ad923cf781ca1b9816e38d5a9d73a4ddc1b4a038accb  release/kernels/rokilllane.by_instr.json.gz
6c06969aeffb0154ec78a6a2f5a7c70991101808c70f163f46a0af28ced0189d  release/kernels/rokilllane.by_unit.json.gz
6c5ad52068bd949df53e2cf7e685117b80e72dfb4ee96a0f6932b6e33086e15a  release/kernels/rokilllane.ccvtrace.gz
5b4ca4ce17e01ede67a6342d42a041ffaaa92b93bdadac99a1a1ec453f5a7b7a  release/kernels/rokilllane.log
f5ca6e666eff2f44894df74a291b43b3c0e7be0a63a47d795fdefd7b22016f45  release/kernels/rokilllane.oracle.jsonl
f3478fba51807b8a4d1b75fb2314cc5b9abfe1c9eed07fa07875704969be7855  release/kernels/rokilllane.sv-hosted.log
5c069bdb9e8e7526db0865c572c32a0c4a62a2b6fa52e560fec3d0fd926c5ba4  release/kernels/rolaunch.by_instr.json
75b4503d6c8b47b7f1f2b88803f34555be36484c9ef428f526cfbc9c1af20ae8  release/kernels/rolaunch.by_unit.json
df8b9cef139a713ee5c610ca9abda920aec782b097623cd5098d272f6ac1dba8  release/kernels/rolaunch.ccvtrace
e7ea5aaf8578c23dfdc2882b7062c33ef052f4cb247053976051398b1e4fcafd  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
49c7dece10634f5034d513ac3654397f6cbc25124df94e03afc23a7ff71d49a7  release/kernels/rolaunch.sv-hosted.log
ceebd926faa32488748d6cdcaddd8d88a137e7a9386ede3937fcd5c3ae305919  release/kernels/rolimit.by_instr.json
89da615f7a74e78ae9fad7501b8826c5e2734dcfec4a998c9a65a6642e06f842  release/kernels/rolimit.by_unit.json
8f7d5a9dc883501360f0841dca09a183173135aba8974b64af582668757632b2  release/kernels/rolimit.ccvtrace
5e5b89c570f70c4195459439f77c08ecfe0d6fe4e83565efe1cc4011add84bbb  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
ee4f64ae7ccd61e5f445afc54bf71e5dd9dfa96f3ce68eb16e839ec72938a1f2  release/kernels/rolimit.sv-hosted.log
a493fb406c95821ddebfb88cce35c9602956d4e76112cda4cbb28039c3d3000f  release/kernels/roload.by_instr.json.gz
70e0bd55ae66a1451411c52ecf4e1a7c6082730712f3cb5f0ca21f7edc29ccc9  release/kernels/roload.by_unit.json.gz
ed4e9af945164fb3ad7d63473f2196bf303f454858aa58be5162d4121e8a3f07  release/kernels/roload.ccvtrace
852fc8fdff4e7be00ff0b76ed10d30e994b23f59cdca71aba870562d3ef344a6  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
1b6ebb347fe55fa33f8e0580774388e1d7ad4fdaf2e527a3d7e748fecd4d8aa3  release/kernels/roload.sv-hosted.log
9f1dd6d18518fdb5fe635346f3c74a6a57a10a65cb5e0e811418d8e9b2263d1a  release/kernels/rope.by_instr.json.gz
24df4e5215e6e01bdfb69e97379a80b2ac7964702d9642d18a7d5d63ec19e61c  release/kernels/rope.by_unit.json.gz
fc553d09ad54e3c23297d3c1ede4871277c3898d326bef8f385441abfd437633  release/kernels/rope.ccvtrace.gz
66535545c3312bcf6f7fb47b097cc322aa7f9f4a2594c33085a9c0009f6c6e28  release/kernels/rope.log
d55f9efae392dc8877c102c01c0810e7654b666b6ede386328108164c6cf88f3  release/kernels/rope.oracle.jsonl
53f1e05feca4f8b786451e26a7b5a54836290428669db0965fcc14214b0280fe  release/kernels/rope.sv-hosted.log
52524e0bca472529b1aa0ddf7257d4a7037374fc84e8501f091b5872b43b05cd  release/kernels/ropediv.by_instr.json.gz
eb4148ad353510b55385b63aa62eaab0c5490953033a68170d072914d4982433  release/kernels/ropediv.by_unit.json.gz
f51a269f4890db77785cdbaa95846e0280f6b5f4a09a9791c7df93cdf37d25ea  release/kernels/ropediv.ccvtrace.gz
99747d0f51c91e3dcd92a2ffefd4d8a3e23feab8d3462bf260ecfe74a12f6540  release/kernels/ropediv.log
10c0ec6ec18b7b44638c790033109198c079d07c1537bf193353ccedd00a920f  release/kernels/ropediv.oracle.jsonl
b06a13cbb32e240e088bbfb2353a8f9bceadcfcefc9c3ae831b6b7483987f8d1  release/kernels/ropediv.sv-hosted.log
ac63edd75c4e261ef4037ec1663dcc3c377ba74e1318d39de0a036c1fe0b2070  release/kernels/sel.by_instr.json.gz
758f0a06a777122da6ebf40c181bbe5bff162c7e288b1553c742a3f2881dcd9e  release/kernels/sel.by_unit.json.gz
8ab90f7e3c9f82ab3609f9b8878197689967dd9e2932703997c5b93f44711074  release/kernels/sel.ccvtrace
b2728a09094dc6405051c5ef19d43cee4ebae2db1a7ebebf6b01610fc596a773  release/kernels/sel.log
87f6a81e8afa004c8039bf2f61c90176fcf29ab29bb17ac44aa016a5cc8438fe  release/kernels/sel.oracle.jsonl
536d1659c52b646013c86e7e3ee24715627ead626e5b48a482b896bd432234df  release/kernels/sel.sv-hosted.log
4aed7a9924e41e215af2867f5d7eaaa8af0a2d9c893f60144ab8517b73ad3f42  release/kernels/sized.by_instr.json.gz
2a66b1381ce852f6186480529d77b935f87bb9e154936a225ace2f10391676e5  release/kernels/sized.by_unit.json.gz
bfdc00e01e205cc1a692dce6263a56300a80d5584d42df02d1fd13e32379c201  release/kernels/sized.ccvtrace
aa97f1bc29e42054679556b4614309e1de4eeac54ceaac98807f3de800bbc795  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
7daa1147e9e69f41a310cc9d2f601b6b0c72da845adbed4e97165d28c30fe930  release/kernels/sized.sv-hosted.log
5839506b9602615d3924c20ee42a9046dfd0672736c6e1fb453137920d293f4e  release/kernels/slotform.by_instr.json.gz
211766bbeb2dbda5007032d993dd3ad428ba873155b2b57e654559c510d2728f  release/kernels/slotform.by_unit.json.gz
bee72bb49ddc65e025cc4a6c5d112734a607ebc295eb0467ce967eccfa638c92  release/kernels/slotform.ccvtrace
a5f473561f795a714fd00854059c545047e0017f04e4408bb97306d21c926200  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
486f94174ff118141c329730f896121b2e2c6b0acf7be3344486c3e1a94273de  release/kernels/slotform.sv-hosted.log
aa59d396c8b1c4a3a7643dd0b7b688f35128088dfb1c10e4f72eebe4af23886a  release/kernels/spinwait.by_instr.json.gz
be22a5960dcf1d055bfb2b02d7dc39a5fa8789666da2c863f4d9a5ccbed6a724  release/kernels/spinwait.by_unit.json.gz
350f6637af57d9aa54aec33dce421e3fdfe437e0031281173651008b8be21a8e  release/kernels/spinwait.ccvtrace.gz
dfa9d6c86bfddfb9244f6b6f8fe567e5c4503ba7910bddaf037223823228b6fd  release/kernels/spinwait.log
868920637236c878b33779bd450439466fc3626996a3164573dc11d437d5c709  release/kernels/spinwait.oracle.jsonl
c666168891e404c4f3090401ce5b30e3431efbb7baee28c25437d625e6e38f76  release/kernels/spinwait.sv-hosted.log
abbce78030499051cb9991c3ddb62d37ee48814834268e79583b87f8cd7650e9  release/kernels/spmbank.by_instr.json.gz
7b68309fdbaae8cc5c93bfc5ed9a666e2b33cffc5119a34bcf9d1288a5ffcea9  release/kernels/spmbank.by_unit.json.gz
03dfb5090f96ca7bf9fc9ab6732f3c62bc4d8515415724582afa7d4542e81b8c  release/kernels/spmbank.ccvtrace
b84eca1dd7d1164100af0a3c09b96dcfaab15914b89b8a8ba5160c5c5be037c0  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
ca7e3810eb0e22c81f92afd1b36a0240180d342cfba2797a5ba97c86d270636a  release/kernels/spmbank.sv-hosted.log
70518446dbe688b5e93e753e569061ea078e6347222ee23411c2cf720a19cd63  release/kernels/spmlast.by_instr.json.gz
e561aa9fe8ac75842c531506556d0c59e367809a4b0d5c4f8c936d83b158fec0  release/kernels/spmlast.by_unit.json.gz
75fa96c85cda34dd391db1656289d5454393c264e5d589aa0815547428c63ef5  release/kernels/spmlast.ccvtrace
e52605d12d351018e6f888b53324bfa609bbe363c03de97d37768651e6f62d8c  release/kernels/spmlast.log
058bd26df96d7abac4295d031ab57caba454dd288a7dc17e70f3a95259914bff  release/kernels/spmlast.oracle.jsonl
d74a730a7e2e3349ca6b4fa123fd2540ee3ff4f36734c4a2ed32d9d873d4784c  release/kernels/spmlast.sv-hosted.log
9318a7d7f5fb3a501cc18a082cad924b33eb292ee0a6b4406d26b8d9fc880ba9  release/kernels/spmrmw.by_instr.json.gz
0db3aad05de80ce980b82096e5f6464c0a229016d7ef4f8427e74438b9fb6ae9  release/kernels/spmrmw.by_unit.json.gz
4bda65d7379c42cc0e9b0d496eec3b1aee466f72b471f6b12722486264080919  release/kernels/spmrmw.ccvtrace
1704c3a0998667fedc8d0ab99f29db4a77fb0bff5f88ec1db3b4842b1176775d  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
79294cd5a54f52399b287f035629e9e5514c3cbc9c0d9b8852a734a3e1fdc2e4  release/kernels/spmrmw.sv-hosted.log
1e78a4dac66ff33de62589095d520c45b16167e432670cc3c565f9c2733dd54a  release/kernels/srd.by_instr.json.gz
644f579c0f122bbc359783f3b1e0b5718f8ad39ceccb9297016a9b5679a7f468  release/kernels/srd.by_unit.json.gz
e3418b6c4f653064636907026352c35cada3d710aff9ab6ed097ad07d7094c09  release/kernels/srd.ccvtrace
39d8778e6e0949207b37d39811eef87a97d6561858b5daa641e83d14fc6e1031  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
57e44234c014a864887bb8a3729a8cc92c26eaaa8ac4c34c0e40d18c036ed508  release/kernels/srd.sv-hosted.log
7d7cec09bf57dd4821494d4763ac89d3dc902def0b0ab79d78af756969359e46  release/kernels/stall.by_instr.json.gz
8d463be2f78823785b0a68667a4f9e4a8e08ad073cba5bfa1d26fdc8fd223775  release/kernels/stall.by_unit.json.gz
5b50243f0f6c70bcf61156312f2d5f7581d64f2e93a89f78c879f77494ae8279  release/kernels/stall.ccvtrace.gz
0e88c479a139c4ca840a07abd1aef4f30a774b6ecbb66cd80a2e80f01d6149f3  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
2c045ae4e7ba417e9f806c95408fe8ad310fac332478e4b0455e8742a82e92dd  release/kernels/stall.sv-hosted.log
5b06967e6df4d834dc78b020090307a5ebaf30c6ad790f7fa6a81401d5c324a0  release/kernels/stream.by_instr.json.gz
352772fad9c54c0c768b04be14baa5a856f03fd0a2bad51306f68b5c2f50390c  release/kernels/stream.by_unit.json.gz
b9a2195902e376a19f9f5c911182e306eba10ddb0bdad358553c6908133651aa  release/kernels/stream.ccvtrace.gz
b5030b86259ee30a722bd942b386c30e102d4434dc38bc15f026f7d19f494052  release/kernels/stream.log
889029a6efd1eb4fe5ba22a085974ff59107044c44255cc3de5c186597612098  release/kernels/stream.oracle.jsonl
4ae265dacc3e1f1fc1fc722982aa1af6c5b7f7ffbebe8575a6736e22e6416451  release/kernels/stream.sv-hosted.log
f85d85a6d1328a9c8efcdb508dc88b856e62d798876c4dfde05d39e66b6aa37f  release/kernels/swap.by_instr.json.gz
14b78aef063cd1f26cd6c90014f2adc5d690a9c606a09264fd627b6e5c61f219  release/kernels/swap.by_unit.json.gz
1958d9e0f6058130e0e6f971bb2589590411fb9566c0e3890b5aa20a904fdeec  release/kernels/swap.ccvtrace.gz
054dfe53d8a783d166ad09aadc71f6991f92c3af5d4e2110c570b882607f9821  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
fdc760f22fa5385bebdc65f899ad58845ec81acb86441810efc0237fb658a26e  release/kernels/swap.sv-hosted.log
83effe65cc6aac5d918a0c285172e4bb6b22643f2a8adb01606bdef433c10eed  release/kernels/transp4.by_instr.json.gz
136273d0bc64eba6fd43b8062136d452b66a4d3ebd9421bb8aab168d9b0892b8  release/kernels/transp4.by_unit.json.gz
b7a6f97775976a519295b18f6080d51a5934bb77d78f9313db33208a7695b83a  release/kernels/transp4.ccvtrace.gz
c0d980f7c31afa2437f2c596f627dc183a4c1118ad589a60366f5515bcefc410  release/kernels/transp4.log
06396ace3ac19677fd39c700e408606e5bdbacb24997d663bbe8872e63dd74fc  release/kernels/transp4.oracle.jsonl
423c9ae936d1ff1202dc05478310bc7da9ac82257bdeb171434c9cb6902b5467  release/kernels/transp4.sv-hosted.log
e2d9cb4bb426897d27f6aaa34e39ce67b4225b4a603f865cd5e71006cede666f  release/kernels/unal.by_instr.json.gz
5f595a7ba57689832ee6d34ead1f0b476b53a2998ed10616b49678d890b777e0  release/kernels/unal.by_unit.json.gz
2a3558ce007e790d31cf1d50f51ce57d38d1ea72dde09ad5b7e7784c3ee5984b  release/kernels/unal.ccvtrace
c530106e351856f93c101d8631f38e5fbfed73644b5c3f219f9b1c7252d712e0  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
c2cc52d4625b20d883a166ecc582d596eebc71b8dbcceaea532fcdf87f62e8d6  release/kernels/unal.sv-hosted.log
1933297c1fdc14e7e39ef8e34be5bea4df3b0551d4c68b07879ed0bc18f40cc5  release/kernels/vadd.by_instr.json.gz
7ff79eef50c28a8530a14956750849ef37384bea255e864b1270e0386b472170  release/kernels/vadd.by_unit.json.gz
0b9454a242314a63db737567a9841ff6db61e4b5ed0e2b058321805c406734d0  release/kernels/vadd.ccvtrace
67d8a086dcd94c970ac0bf61d7e39c7a02f1397e4ec19871c6fa0d8793db6ec6  release/kernels/vadd.log
0276b6d0611a4bbcdc004ab3987214aea138245bc7217504147331689a9c0880  release/kernels/vadd.oracle.jsonl
02fc9960cfbb50d4bd8d88debd41cafdbdb179b0231f56d4ac5dca044bdd5f00  release/kernels/vadd.sv-hosted.log
81b8ae30bafa0f54845058d6ebac6f1e81725e172a10dfbe59fefae4a0224b1a  release/kernels/vadd4.by_instr.json.gz
8ad40833e5eaae778ab70e4e2034980748e1b33a578d002fa991611a7a0fd685  release/kernels/vadd4.by_unit.json.gz
559c4a7cd298202df5e95aff15e4d3104dbd3bb621053e6d227b6c4fc7d8c003  release/kernels/vadd4.ccvtrace.gz
079dc400557cf2b77935dd05a24ab31beafaa804b31be7d8357edb281911ee16  release/kernels/vadd4.log
225aa18fc9f38aa9ad615aa11de254337d59fa705877553d873062c68366e0db  release/kernels/vadd4.oracle.jsonl
6b590964d8ce906c072dca0a6526ff45bfcbdf53c030334dfd46fe93a8003563  release/kernels/vadd4.sv-hosted.log
6f36e5c6ff0ce2de2823bea2fca1f36bc10f30556214b24000879fdd8b623a40  release/kernels/vadd6.by_instr.json.gz
4592732bd37082881ab5b14ffee43066160dc4a4ab2484c2cbd69d337b21f770  release/kernels/vadd6.by_unit.json.gz
00d23e263f8352a6ff483ffe3b84bb3fb86b65890d9b1965892cb5f87c4ef52b  release/kernels/vadd6.ccvtrace.gz
e9ee3a628c4e3dfa715fd96a10d6b769e1921db87cde96db8093c31ab359d559  release/kernels/vadd6.log
10335385a8b6359c5e8310565561a4a5febfe318ef4ea0a6e537be2d372c54f4  release/kernels/vadd6.oracle.jsonl
28fd81971c72e42ecd652a8e515f7bf1bbe1e8569d439e0b88abaf22f98f9278  release/kernels/vadd6.sv-hosted.log
0bd5ec175bcc6346e9ab1785a98915b5c4b56349ac703b93465100d9a01c8956  release/kernels/vaddslow.by_instr.json.gz
73d2236b786723f2d755ee2786b9d9a365f820faf92928aef9756bd9974d74b2  release/kernels/vaddslow.by_unit.json.gz
9c1905851eb04c6ffbf2e266635a061817a97fd033084b6440a224c4df2dee1f  release/kernels/vaddslow.ccvtrace
9de5fe6272a37ac2ec5f602517a88862e52b2595648ffe82fff371f4af4ba140  release/kernels/vaddslow.log
e9e6218e8b8450e9f9ff6b39d659c994a1e51c527a0c5bd10d18b5658ae0e344  release/kernels/vaddslow.oracle.jsonl
248f822d898c3ff1ee3dbc0c63342bca59ec02a254c9fec92b0d89dad6f9d46a  release/kernels/vaddslow.sv-hosted.log
805058730c35b31d430417296d09896f78a2a1ebeb4e6551190685f00e45f38e  release/kernels/waypred.by_instr.json.gz
c84f0e9a06a47ceeeee855283fb88aeedf8071936f2de4f821b5df97f5efc570  release/kernels/waypred.by_unit.json.gz
c3f54adc7ccd2b6ca9e24b0dcf2807c3dc77639cc5d693e83ea961cc50d2f134  release/kernels/waypred.ccvtrace
d94f2552d88fd4c716ef2ab3cde6c56c67d16c05f9fe9db1366f4af2f30a5b84  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
ece0fa6f97249bdfec2af3c510fb3cabd8c8e32ddd37e3c9ef400ce7dfc42ea0  release/kernels/waypred.sv-hosted.log
0cfab6c0f69caa95aeeff64a661ba02a60e6cb65fe6075f6e368f6f39544ffa2  release/verify.log
692e1dfa6d6d734c6a09e89cd0ddf512135aa1a8b07c26617faf360b865e49e3  release/wiring.txt
```
