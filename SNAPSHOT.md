# Snapshot snapshot-2026-12-11-13c2c8b

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-b38c7f66-le34d0` at `13c2c8b74d505bedf9e1d84a52e3b2d10c01243f`, and this branch is rebuilt from source by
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
| Source | `ccr-b38c7f66-le34d0` @ `13c2c8b74d505bedf9e1d84a52e3b2d10c01243f` |
| Built | 2026-12-11 (UTC) |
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
b498a6bfd3af80c43adcf4bf995bfbb9243d118c3dd23a1d4e052ff607a3d112  release/kernels/addrhigh.by_instr.json.gz
a4c331e82b8c68f0c7441859f22019c0e42db2f8c1216a88b7a2f806f422a6cb  release/kernels/addrhigh.by_unit.json.gz
06f66445abd21de1ec852266661f6e65e7d3a28663d2cd6f536a2a06c6337f63  release/kernels/addrhigh.ccvtrace
5d2883fd7816fb63fb93027579895576421864c272282600fa544befbcb9db0f  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
77dc03cdab14107618b2cffe5bc6741c30a9f17b615df1e4a5c038546e74d16b  release/kernels/addrhigh.sv-hosted.log
ffa83d09de6e8b729e1ab9e1b9322a738b5aa7eb9949e47361c86893f9ae19b4  release/kernels/addrlimit.by_instr.json
07a20576bf547d24c4e1a8245f0da3ce07ddd59bafefbe7741907e1451d36485  release/kernels/addrlimit.by_unit.json
c9ff3b94981c221a996a76783c54a715111950d3adb1d7f31e813338bbe0bd37  release/kernels/addrlimit.ccvtrace
786e4fbbc4156bbd8452388fe8cd4580b2dbe44c9319d2ecccd4448a4acad895  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
65ce382acd64b878230dbfba172a282588127817b5b98c2d115e40a9ff362fc8  release/kernels/addrlimit.sv-hosted.log
d6dc73e287ad7016aad5b9ebbd05f4f3ba4caf1c89531360e9d7e517a2a282dd  release/kernels/addrneg.by_instr.json
17ff575a0a7566d22855b8d35cd9f6ede86f4d404a804841583917e725e0348c  release/kernels/addrneg.by_unit.json
8157da7cb85a28030ae7364297ccac7d5d21ea3731d1cba6bdbcb9576c8520c6  release/kernels/addrneg.ccvtrace
e983800c48df20a5a7f7f0e63640f2a6862d5fd04fe9136f32109da17e69e890  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
f12f2ae82a79dee3de0bf6c40c61d170c463b5973c7dedf1ae0b5e6a4c3155d5  release/kernels/addrneg.sv-hosted.log
bb4f8ba3770427530a1b1e58ee0972b466e56a78a90721619539e711e28fc3a6  release/kernels/atom.by_instr.json.gz
5e10a186c17a3c784910a25681291239a2334f8a1bbd94113eb4907dc01d3e23  release/kernels/atom.by_unit.json.gz
35e872783dd4a2b66d53d448dcd416437375368bf7e6eab2796129b597e3106e  release/kernels/atom.ccvtrace.gz
ba1e8f6fc2a4a6bf440d7d6a23b6e108742388826dbf9ac16134567eebd688ac  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
d343736c6f1747b243b5cc586478cbb1a4e9e558999af98cd55d6f7a52d22796  release/kernels/atom.sv-hosted.log
2236a05268b0abc777aa5b9bc34d0af8f60e9a076bbcdb39ae5a18fc47e5d648  release/kernels/atomf.by_instr.json.gz
b6327142841527bf6c462205fe0209b40abb41606fd8a288a50d74ad1cf3ff53  release/kernels/atomf.by_unit.json.gz
3e121f42b0e59ee3929f4a342b21afababf0a2bea5fca902ebfa8f27c3e34c11  release/kernels/atomf.ccvtrace.gz
98e42096a8fe4b4bd46e0875fe607a7d596f825ceb2cec02e7cec7e54c948780  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
74794ed8f558662c0700320a74a92b66b2b6bd0d133d44641e42b0f9606f7d78  release/kernels/atomf.sv-hosted.log
f17093337569f8532c4774f0687e5ae1950f3a749656ce3a60e605c7e498086c  release/kernels/atomkill.by_instr.json.gz
46df273dc6bb9762ec6545a4fc2abd39cd504dca530c2d6d5b6d0ca7ae24036a  release/kernels/atomkill.by_unit.json.gz
7837030e6021f9f430e574a6084601753b52df0623ccad435ff44769ecd5810d  release/kernels/atomkill.ccvtrace.gz
09f96ff7b9f23d07e5a7cdbd563652b3a5a9c1daf2b6cc41f4516ef1267da263  release/kernels/atomkill.log
af49c708be9f10b75777674a665ac2bbc0e60939fc65ac2cb25ccddd030125e2  release/kernels/atomkill.oracle.jsonl
803d92f6d34aa0a3ba31389a413c2df60abc61700630ca93013ba7b611c05da0  release/kernels/atomkill.sv-hosted.log
ce57dadfcb2e165d4539ef56ad9ad2d6d8fabb11e8c27ba30151911648549988  release/kernels/borrow.by_instr.json.gz
a6c7bd365cc3f26acce9cb5e8b77393f36b8312a198685e7b3d8126e6b4b44c1  release/kernels/borrow.by_unit.json.gz
19a16adb37c95d774bf53c5d332b816e2ecb36af35312357bda973983151d5e1  release/kernels/borrow.ccvtrace
55e59b4152b5fb55fe56665399242ebda1a0cb9bb4dfe03e0c18d5bc0abeb57a  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
62c4145a6dd977cbb746548257808f2220a61d3310464bbb815b27375c162896  release/kernels/borrow.sv-hosted.log
0ef5ecb0e555155c31f06abebda2f3036ec6f98a900c0cb9ce76ddf124f72946  release/kernels/brs.by_instr.json.gz
11c1682f1e231e7fd7cc4c3d1a64066536767ba1a1190a1a9b8b7efd34937fa0  release/kernels/brs.by_unit.json.gz
ee637a67723e2a5c3012fe696f5544108f5c59ebcc42ebf744e2ea17e3458651  release/kernels/brs.ccvtrace
2fc0e5f258a3bcba3906d3f81e9563400d40dbf53ebcf6c0229ae41264a0ab6c  release/kernels/brs.log
e3c1cb3379580cf1aae44e8ddc8e846ef6fd661a573cfe0a8d4444b18a14dc56  release/kernels/brs.oracle.jsonl
d8805de64110279e1dd12d3de43ca4e71f21a0e481f256301cbf39f5c0961a57  release/kernels/brs.sv-hosted.log
4bc777952618e36fb08d2a9bb57140f2a90520178abf6ccfd3fb0a9664c31b14  release/kernels/byp.by_instr.json.gz
16da94d5f11522ce543de28e3e11324d960ece6aece770896c8a7ee1f9f6e61d  release/kernels/byp.by_unit.json.gz
b3759350101439e00e6a882570af33463ac6efabfe02e75c597c6830de78470c  release/kernels/byp.ccvtrace
bf7361e927612d927a20fb39cf46acfaf3c6e82badd380d3469946c340032bc4  release/kernels/byp.log
5a03dfa4f3603fef49f1e3639e74e34152ca3ca5ef8e41eb959f8323040fa2d5  release/kernels/byp.oracle.jsonl
9ebd15c473a945e93c35d1d5e64ba919c02d5255d220e7ee80f5822537e43403  release/kernels/byp.sv-hosted.log
5b7410fe88f3cef40cb561ab29f40a99af3fe98ddedd0259e9a41332cd3d8f30  release/kernels/callret.by_instr.json.gz
ffba4052dcf56bb39e080a9bd82c0bf5a314621e3ddd4f52b19b122f3593d209  release/kernels/callret.by_unit.json.gz
2bea1b7e8d9e37bb425be4a29e1abd6504abb58fc213a13338a3e1cd91fb0e12  release/kernels/callret.ccvtrace
536d55f4c5a8f023a16d61544f93d3d52456972c7b392dc61c3c0f33125e4d80  release/kernels/callret.log
9b1d1b50b527f732362f837250aa2f26dabf3e76e16a4794856ebd8f105635b8  release/kernels/callret.oracle.jsonl
eae45a55c51712d3f00e49b62f40cd71e885fe51f6f6a4315597461ddda48e91  release/kernels/callret.sv-hosted.log
00249567de3b6c2d55cc89e2ab7cf38c03ebe93c2ea29496a4fec5138f5c8d6a  release/kernels/cas.by_instr.json.gz
23dd918f71cf1a32a14edf6da082c875b68666279334a1f4a1888cc7c81ab2c4  release/kernels/cas.by_unit.json.gz
8a1c7c41e01897a0b2ce9c24ba36d629e8ed9d6fdd085a53639b21c5f99ab13a  release/kernels/cas.ccvtrace.gz
391e48ecc6c6ce4b052783c1de03ddee6d0501308c4b4e82d0f6b874baf9d0a1  release/kernels/cas.log
0ab31a9443336fe5d08e1a5fa5fcba3bc279b19022f7c5007908d39d8ef39536  release/kernels/cas.oracle.jsonl
514656ac6f4cba4cb345201956cd0f505267be041be7c79c84d71f94c0db15e9  release/kernels/cas.sv-hosted.log
0fb29ce78789f721da8195397db2408cd7b298e0c5736620e81f5d42a48c2282  release/kernels/chains.by_instr.json.gz
191e1ee149db38e3881c83731c83bb115046b9877941ae5d9624a68eef7ce29e  release/kernels/chains.by_unit.json.gz
63ae124445d211fafd092a64ab417f1906d32872b97eede91806c2080e3cb920  release/kernels/chains.ccvtrace
76aca3c1fe91d12da1d6070b369d62d6604e2a11b2f8b58ef123baa8f6ccd6d2  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
439dea7c1313af9e517148af7b6b5277cf88570b4f370223dda5678c761c0dda  release/kernels/chains.sv-hosted.log
2b1a505cf075146221d3b658a6a4b126c0af85a87ffdc6840f741667f4f68045  release/kernels/coll.by_instr.json.gz
99af79e6b2d0c836de8de6b332023b4f1ef1220529b3ffd8146586b3a37a2d0c  release/kernels/coll.by_unit.json.gz
2b42c7537c73670dac9e9ae5c40bf84e8e77e5a6cb9a5f3fb9f31f3bdbbbba54  release/kernels/coll.ccvtrace
860f7ecaa04899bebcca77635ccb04150524a88090947693596c0a5ed47f225a  release/kernels/coll.log
dd718d23c88df5dc7d92b055d8542865aa0e029118486af127312a8a578cfcbc  release/kernels/coll.oracle.jsonl
ae5d413ab6ac50a8cdaa84c15ce82a5fb939f7b23a2138b518989884995b0bb4  release/kernels/coll.sv-hosted.log
74e0725b63f01911a14100ed2721d06cb5f9765c212b028e0c717f304cc8dd4b  release/kernels/div.by_instr.json.gz
72331291b472f69d6c777497f61c8f07478c7be0305cab236ce26662e5940c37  release/kernels/div.by_unit.json.gz
cf617de838a056898a10ba52ec101761c21c274310ccf0d2640a0b4621987b8b  release/kernels/div.ccvtrace.gz
24552ff5d2be3cff11b06b2299d0e1cab9f1d6ffb5f84a858cb75d676f213ed6  release/kernels/div.log
71a567b85cf85622631490187563de9a5661099c78a590adff4ed0a0c3d24c16  release/kernels/div.oracle.jsonl
ea38102fefdec798f1bf31e5fbb03d9dc558972f9db25fd499e5e363f1e43282  release/kernels/div.sv-hosted.log
704f9851a4aaf0df00b0da6579f832681714d7c9e4142fa8661e7e087a757c51  release/kernels/divchw.by_instr.json.gz
9e52a4911052df65b0b398c2230e77c9f79da71ddc896011c64e0d4753b3df1b  release/kernels/divchw.by_unit.json.gz
bee6b3f7d1f6c2b2ab2877e67c951ad264aa653435fecea4f60ab214324bba30  release/kernels/divchw.ccvtrace
76246feae939075b5fad740a529140b5df6818a3bcdc06474da3eef1fe7adf5c  release/kernels/divchw.log
58a541797f7a2df0a1c7528ae6a3edec212db90c7d3eb20656806f38b5c10b3d  release/kernels/divchw.oracle.jsonl
666360943a4d1245129ae1ee720d927a8b84a08edf3aae59acc8734cac4c192a  release/kernels/divchw.sv-hosted.log
a4749e96692c2357887b7de5ee7ef65feefb59ca025c3bb39b37c3961fe3d4e3  release/kernels/divtail.by_instr.json.gz
920f289cbe5c44a81e0d93f4c53ebecb537cef8e19832a9132f6c5c221e3144d  release/kernels/divtail.by_unit.json.gz
a2475ae091586caafa4d1ad48b5505a63b078150d4d2d822a5942d1c45650f33  release/kernels/divtail.ccvtrace.gz
926c0f3319cdff1f9989ad482c133773e82168aa209ab6460578e54c47840de2  release/kernels/divtail.log
75f11a75c9b3b336e446140af4579f05b46c363a76b7aab3ec88154a07ba097d  release/kernels/divtail.oracle.jsonl
8a3d6df22c88ab294d185808ce20947fd17c01d58e3bb91ab41777743312eb70  release/kernels/divtail.sv-hosted.log
1abe4c9b16125ff4185d36054cc77241f9cf31d20b7988bbff99a62e48b057c3  release/kernels/divtail2.by_instr.json.gz
ebe498ae37f3eb9575dbbdf7047b5b3ae08f74b85299b2d3e2fd366306f9466a  release/kernels/divtail2.by_unit.json.gz
c711e4586ed01dfdc8c15cd3b8657e448e18680b2472cede2a29be64ca8bc40b  release/kernels/divtail2.ccvtrace.gz
84649a6dbc7b1ad2e0390c689172c2edec739d1e28188141bc3d195adb859900  release/kernels/divtail2.log
b2db6b05eb6cf4a0a7677e31d0c6c2952d5cab49d353f0bb1883fe0b2a20ed14  release/kernels/divtail2.oracle.jsonl
cddaf1060047b42929986fcc691b15ea655ac9e1c31602d450ead8b01b0ab02a  release/kernels/divtail2.sv-hosted.log
a4b3e793e7a46f8627cc16b8c74101f9f2793a4803ad7810f490b2d687963bf9  release/kernels/fence.by_instr.json
467e2948275827fb7df510ac349633f87188f2f7ef1f458c5ab7f87d6bbf3ba5  release/kernels/fence.by_unit.json.gz
d836c57cbf06a5ed5502d2e3c95a7cdbdb799949bebde00edec3b70def8f09f8  release/kernels/fence.ccvtrace
fe694c5024fc99f0bc93e707b279c0b36b8e493e234d7fdf0bbb446f57f0bc3f  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
0cef56ecf34678da285d0f55a029683a5b80e31419f16a9c43df762cefde07ab  release/kernels/fence.sv-hosted.log
dce78240e3a5fd7d7bd343aed3e257c8d18787defe35682ddbc7c1702b20a4da  release/kernels/gather.by_instr.json.gz
c100857ea593f2ba81071d8127a1485b2c09124f3fe170db26b0d3687884c37c  release/kernels/gather.by_unit.json.gz
fa5daec677c616b4e5643c5f2ae386718a356042df909aa778035729e36be145  release/kernels/gather.ccvtrace
1924c5a812ed55b8d8d2b66935fd3a9056bdd2cc66821adced234948fc2ae1e7  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
e944adacf8ad6c6b26bebdc14a46b278ce2aad6f50ed8b0f8157319c084ba438  release/kernels/gather.sv-hosted.log
563733bafcffff567d60e68b4e6b96005b3945b656adf7211284ddd1793db356  release/kernels/hit.by_instr.json.gz
1c60563522637f168650c354639aa060d04198c3b920557116d1e94e9d5202d8  release/kernels/hit.by_unit.json.gz
25829ff0edab2e490b8864261bc6c0c6914d6f6402c40c493a2fdd9e66a4b96a  release/kernels/hit.ccvtrace
fe55976fca6d2a290d5a073d9aad127c63d4a78e759df649fcff75a8a37e2f01  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
dbe7f1a5fd47149ed10bd348c717319741c897def2493a03f58a1cb887b69302  release/kernels/hit.sv-hosted.log
e056fb6e766361b096dec312541eec7fa61ee0aee821545f04291a14b8ab7767  release/kernels/lanectx.by_instr.json.gz
8745c5b81c671bbb9863b149717d6c4d23829c5ebcb6a208156e3ad2dcce03e3  release/kernels/lanectx.by_unit.json.gz
273dbdec5c988942e37a7f809de8af5d251c7cf4e6753f90da19ddb163c666ac  release/kernels/lanectx.ccvtrace
9b2854e3b42da2180c33d58c830bb3104299a30a1f1cdd0221588be4684b9301  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
8059147c2b1997196b2e7879bcbbde31d8b7d3bafc9db4e708e14c7a15f7110c  release/kernels/lanectx.sv-hosted.log
d76aefc56478bf343a5341ffc5c6efb5fced5eb5eb5c3562edc7bb4bba735d8b  release/kernels/lanectx2.by_instr.json.gz
ff67dfdbba57a4e400c61faffe22eecba83fe91f171eb799ba1fff80a8119c29  release/kernels/lanectx2.by_unit.json.gz
d059b7beefd04a7ef91d4908eb3d60c745ef91faf5110ce1c9b8924fa4a126f4  release/kernels/lanectx2.ccvtrace
325a637e5a9a8cb5219636d9b09f9faf771137e6befff41f3a15bc9c11c45aa1  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
82c3f9c65d4f7cdcd01d7ba14ef7a4dcaa9d2898c5298e3cf602c273e9f07c1f  release/kernels/lanectx2.sv-hosted.log
d7f7060e1ea04c63799b297b82e0376b07ebc4356b677d040c4e42c90c757c8a  release/kernels/late.by_instr.json.gz
334aabeaf68dd10d5c240743c89dcb954570c10f3b9fe966a6a65c2f1a16c407  release/kernels/late.by_unit.json.gz
81cba8be21206d8146f156a7e50f88d0313f2325da99a87bf61fd821f1707487  release/kernels/late.ccvtrace
746e1afb7af07a507771447140bcbcc4a8e975f7c3920ef2f3fafcd39cf6850f  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
1959c6ab186ac6ba325251561c6f1b21dda602521d5b8a2482d99271dde959c4  release/kernels/late.sv-hosted.log
fc2ce03475de7c0bb865c4447efb4a5f2645141d03bc2f4b4a366908c6645f6e  release/kernels/ldpar.by_instr.json.gz
48d8a0e22dc9d088770dba13db847e17507b4136e0d3d68adad5bf9d2e8d12eb  release/kernels/ldpar.by_unit.json.gz
58122338aca40e6643a8f9c7b23b0c1d51d4caccc8dd213e9bc2340e6589dd31  release/kernels/ldpar.ccvtrace
6f8b2b4a3cfb9c8b9dfb3f19e0422d164cfb41593319cbdb58a0008ebc587590  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
06705aa65b08a0041d0871ffa2d7f2bd7ad89aef24995b676586fa999a9d06ed  release/kernels/ldpar.sv-hosted.log
5b06fea102fdf6e2b3e2325a461d79dfe0c8f40442432a6cb47155ff922b3d20  release/kernels/lnorm1.by_instr.json.gz
6642e0c99f02beb1beed50611a44c175c3bbb9565c534558367876be7dfa60f1  release/kernels/lnorm1.by_unit.json.gz
dcecdb43067d1ff4dab5499697203cbbbe10d0a96d93f8cd83f6debbc6f7d095  release/kernels/lnorm1.ccvtrace.gz
e016e787b313814264c87007bec40bff7eeb7e53410d46a49861daa679c55725  release/kernels/lnorm1.log
a8d85811af988a1b9fc00db1517300af3d93ec8e589e403d3b9113fa9e0ffc86  release/kernels/lnorm1.oracle.jsonl
fe56cb20629431475042b25954e714b19224d37b36e5048e33bf135b77e237ad  release/kernels/lnorm1.sv-hosted.log
c9b63e116d8e3a6126559001c07f10fcf0560f179ad50780468f5762ebfba15c  release/kernels/localsp.by_instr.json.gz
466206d752441e3aa9ef5ef232920e4ad901b172c5e4927d6e7f4c1c6fd87f7e  release/kernels/localsp.by_unit.json.gz
c6506198f21963f6df9b402eb1c58ea408ce27d6f752233c65044aa814a61464  release/kernels/localsp.ccvtrace
05f0f442aaa84ea751b96e1989d45a220b676786dad425f6e1478621bf7f4dea  release/kernels/localsp.log
55e3c9f36e7f7d38c0ddd38903aff4bb4509ae862015c592e6b937ea258042ca  release/kernels/localsp.oracle.jsonl
2c6c5e9d6d04d3ed76c49d916d1d7e1ec5abd3c54629057c7106fa028535c4e5  release/kernels/localsp.sv-hosted.log
608ad02617959129efae88067116b9f453ecd1ca16d35c8a648fbb3d2619de93  release/kernels/loop.by_instr.json.gz
096b848bf104e2c919c540eeb0a064abae67de18dca4c36fd6b60d28ccb551b1  release/kernels/loop.by_unit.json.gz
38e725209ef63c3c6e0c0c76a8a39600c0c7515493ba226d806bb6a54e7a45eb  release/kernels/loop.ccvtrace.gz
540e4fe272b735f444b206b488e276eb838b969f937a824fa4930b6cf868d2d5  release/kernels/loop.log
03ce5920c06c93e93516d8e53c3f7169f14e3593de204eacceffc0b8a3e32016  release/kernels/loop.oracle.jsonl
4e6fb208d129a72df3aacb8a33796628395cfe105ebb6a2108ba3d48e496aa5a  release/kernels/loop.sv-hosted.log
b7407e25654fa5810d2646393af51f599682e754ad54ab172a30c320c33480a1  release/kernels/merge.by_instr.json.gz
d5f0f971772da8eaa78113711633abb8d289db122e6cc424849a7a258fe9cc34  release/kernels/merge.by_unit.json.gz
d2668403e02ad25793ed594a824b4e071f1b31b102b49b628a4600de482b3d6c  release/kernels/merge.ccvtrace
9ce85b26a3c5c8c95e60c33d330912377ff86f1733c1efd0e7705bba44aab4d7  release/kernels/merge.log
f96d28815f8756b1f5a45ded53e6170883d2dfa10f9eef0d14b8050b1318164a  release/kernels/merge.oracle.jsonl
a055a59d1b12f536f3bd0619deed71b6793cfe498a5401b8d1efc7e299d7460e  release/kernels/merge.sv-hosted.log
ed3c11c12e70e355e7d825d529f995b5cc526409bad8b9a7e1d8d4bc0dd70580  release/kernels/missrun.by_instr.json.gz
a05278af313d07c04e726c16e5caaabe2991efdb7e533ca7b616606c8c0b8a24  release/kernels/missrun.by_unit.json.gz
a522f5f82ec0ad9a96cabeea26993ef6854de7f888c706b2c32fee396ec194e9  release/kernels/missrun.ccvtrace
546caf1fc4e570c5fa21ad8ad7d76ecf74cf90ee65ab6107e9d25c7aa886acc5  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
17e43435aa03fb3b92d5e58d7c21120ace9947e38c1b4623139c6cae23fe08c9  release/kernels/missrun.sv-hosted.log
fba8748581977ddffaab396a7cac77b0d19117ba6cd5d7f0a959d0c39b2991db  release/kernels/mload.by_instr.json.gz
3123253f826efd20b03fcaad8d841e542027eca513daa3125d1df9e6be4d57a3  release/kernels/mload.by_unit.json.gz
cd1dfb2ff29796e21606f3474d9bb8487043ec0318dfb7d92db5fb49bffebee6  release/kernels/mload.ccvtrace
cb6fcc526a1da7d62f5bb1528a38d473a9dd3218fccd175f60a4ae1bbfe0a932  release/kernels/mload.log
8000e477b9a95dfb9f0af964e8346acb9d36f1358fd06ffc4ff7cf599d2b8868  release/kernels/mload.oracle.jsonl
ff54dbd8490714ebe543a235e54f184459933effc224f314cba751c7402b2480  release/kernels/mload.sv-hosted.log
438ea1469cdfae4fdc79620dc43cf19bcdf096b429a9f0bc10c421c0389990c5  release/kernels/mlp.by_instr.json.gz
e10aa6e46fb0fdfa2909ef672c23a35e46639cbd872e4c9bf61a49df4bd5531f  release/kernels/mlp.by_unit.json.gz
566b00037131ea26ae70a5d03f1614b450adc8fa0d940a93e96a0b11db0b5f48  release/kernels/mlp.ccvtrace
72b99dc3899d8dce3bab13dfd71ed4a8a0a5be4de39b71de209d387d6ebfccd7  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
1d599f5c6bd6c94ae3d175a24143456311beccc7e5971fbbe0b6ee858ff5dc5e  release/kernels/mlp.sv-hosted.log
aa2056e4543beb445d19c9d711a1e042d958a47a0446a350d79144255126e6db  release/kernels/mwmiss.by_instr.json.gz
b385228233055608fe48c52b5068d99b86945bcddd308fa103cc5d3b415b4cb7  release/kernels/mwmiss.by_unit.json.gz
163ed049154323f5ccf62f5a67c1830f4593eda7a5c5cba29c2ff2d4b10b487b  release/kernels/mwmiss.ccvtrace.gz
bf8b0d98b5d78c73ec0ed18dcf0f8852b61decb96b49ba2a1313d0beb81552b1  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
2ceab405c1e098be6601da1c5c3accedead2f6d4676c904ca6fb8887c6375ff8  release/kernels/mwmiss.sv-hosted.log
c98935e907b694ceda2b0b1084f02b9c507b0078668c201f607ea4d5f50edc8b  release/kernels/narrowadd.by_instr.json.gz
2acb847b74f2b116601f125465e0f8f8e603d45abf4c94d63fae13ba17d210e9  release/kernels/narrowadd.by_unit.json.gz
f20528258481b60245028623072cc47cad49297baec800bca00c8f537fcb97c2  release/kernels/narrowadd.ccvtrace
0d11c7800fac8640f01a0247011a46f9c30d078eb45b6c470bd5a8b796f061a3  release/kernels/narrowadd.log
40a2cf629853dd404bb06b4a07e35abde3d12efc13f26ffe28f923daf2994574  release/kernels/narrowadd.oracle.jsonl
8be1bc121415a6b00c748d518ae30e3f0da29f8a3a6fc17a29e26ece0ff43982  release/kernels/narrowadd.sv-hosted.log
95d09452db8b07acf1b6e9d96c1dadc88713b11720ec53a911ec9e917451f96e  release/kernels/pgcross.by_instr.json.gz
e70997078fe27cd693c4c6495dc1cdead57460785da74234ef644addd59180a4  release/kernels/pgcross.by_unit.json.gz
4fc6c822895f46f0bb6e6720501004abda4a7b689528e62458fb4177d131bed6  release/kernels/pgcross.ccvtrace
27ca0954238da5efba2d76e7f171e374e5248d40575df33089c2e400c7bedf73  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
b30adfda2ec2c27f57984b66fe7dc22d592855bb8dd6060c30c8e45327cddd37  release/kernels/pgcross.sv-hosted.log
102fbdabc62122182042ec1a1ecdf769dca85c4794c47722e96ea1a6b400401d  release/kernels/pguard.by_instr.json.gz
02da8c0b3f2ec63bc430186894b5103b01a026887f5754f81e13fe3d32d60f9f  release/kernels/pguard.by_unit.json.gz
1fa009873c82e63f95dcab89a6cd07c9fe9b575bf5dccdf0819d3128747400e9  release/kernels/pguard.ccvtrace
af7fd200ab903daf90ad8c57211e9382ed575e62fd3c6d7a2cf281ead25192a2  release/kernels/pguard.log
690e56f1cb8d97cbf67124b7dff3ad0a90cb8981814cd1709cf0cd0e035b3bd9  release/kernels/pguard.oracle.jsonl
68f638eda8efba7e74d57a9d414c1659deb666dc6b04e45c52f952c6605131dc  release/kernels/pguard.sv-hosted.log
da04875f45dc21179bf20d54808094926c93269aab2d7004388fd0e5addcfe73  release/kernels/plog.by_instr.json.gz
291633eddcd74468dd3a27584086f4be30c814b110e1c827ee2268b05168f1cb  release/kernels/plog.by_unit.json.gz
5ff13e4ca20f1b54c2a3d74158e7a4bbcf1d86fa56ee38384d9b74cebb5768cf  release/kernels/plog.ccvtrace
90025a6a84a324061dbd6d4611e41b50171925fb78edf6ca9d537ef7581cd213  release/kernels/plog.log
0c99915e2da60f4670da00504a6371d7d17701d4431e733a3ff8fa98a2030d6a  release/kernels/plog.oracle.jsonl
04f2afe5c87a3f64de3a7f1c460d45048d02635818606be04b756cf75698d77a  release/kernels/plog.sv-hosted.log
18d046aaf7df2146eb4edf6d141079b6c8e1e26e218b19febef0c0ae96b9c5e9  release/kernels/pmovdiv.by_instr.json.gz
98a09a8b45284424dd52b5e59d41ad83820673173dc4f68c1f6697e221e1a9a7  release/kernels/pmovdiv.by_unit.json.gz
e075bfcb3ee5222f8ba915b4b36bdf7b4cb3c14e2fd4a9dfbe1274382e559a68  release/kernels/pmovdiv.ccvtrace
1502f6e1630c035673e78ec6740e10cd89183985e0fccfd5ce03a6c50b29fd57  release/kernels/pmovdiv.log
7bc646cff6166a51bdce03d7c1b7209e871f0a91d743083a9b910a80bcd0b33f  release/kernels/pmovdiv.oracle.jsonl
794e8f5591e2dd15485551ddbec4c6bc9312c8facbc71267e54b01c567d69cb3  release/kernels/pmovdiv.sv-hosted.log
968aca0e528b4486b694484d13c41bbdaee3edaaf3f7f7abaee2cdbcd7d384d3  release/kernels/predkill.by_instr.json.gz
a448392cb1ea797b19ed31496d83d55d171c98912142f5c4b054935eb4912e44  release/kernels/predkill.by_unit.json.gz
92791a422e1af6b60bd379ae9062abf80882212278be1a1b245361798b22fecf  release/kernels/predkill.ccvtrace
af190a31134af2cec63c08de332339593df25fda3919be277137eabfd4b8f2b9  release/kernels/predkill.log
c7e0520a05c39e38fa15182cb9dce2cb4e69fa6f6ddc5114c55ecf481bfc8afb  release/kernels/predkill.oracle.jsonl
355c97c76c50983cc8e9a4a39633824c12da115a6fbccebe553a21559c98d17c  release/kernels/predkill.sv-hosted.log
9e52ee507501c50e674fc39563d68ad4b2ae890965923fbe130ee5aa712626e6  release/kernels/predlane.by_instr.json.gz
cd6d1e0b202c28c3305dc064c5e42486ce220e23ec8c86736b12c464bab510fb  release/kernels/predlane.by_unit.json.gz
81dca1c2370d9d1d21b39830815a494865f6a9aeefedf03b6dd0267428e815be  release/kernels/predlane.ccvtrace
80896ebed170dc9149a4a8dfa5118a45c0e8439192f52054041cc807d02ed18c  release/kernels/predlane.log
c45f4177b9e84fc8a6e36b13534a0c7636eb30a3f8531847100ce5e23bf404b1  release/kernels/predlane.oracle.jsonl
252621ee6607e487f0e84683a29999249b21d8e2578eeb9cf917424bb8bc52bf  release/kernels/predlane.sv-hosted.log
cab35ecf46d8f744e5c5e50e34a24b4741167cd62b0b92504257a7cb1cb7ea93  release/kernels/predmerge.by_instr.json.gz
bd4abde75123a9464e52b86112fc57b5c71ee68191e88d3f5694809242304cc1  release/kernels/predmerge.by_unit.json.gz
475b57f3d90e9f1d9173592fce9db71bb826ff7ca572a1a1ac57d0ae8e5f4500  release/kernels/predmerge.ccvtrace
3e1b4aa8e47acb7fc1a958f1ecbcf3fc220ea5dca9bc77f4716465bd7470c259  release/kernels/predmerge.log
6c737c49434bcd08e3e0814c8b1dbf15c586ae74f7929ba3148ddcee2c62c845  release/kernels/predmerge.oracle.jsonl
87a32dd2b1985f3fc8de47ca65ff08235241477a8fea3fecd3f7ccabdc939ffe  release/kernels/predmerge.sv-hosted.log
68b352a2bb011e56a601001aff899014b870089b19e669d048c8fad49f20eecc  release/kernels/predspill.by_instr.json.gz
22fa798d85765ca3e13577d7cc2c2533d6b19bf59c596f87c6a5208b97be8a89  release/kernels/predspill.by_unit.json.gz
daebc939545b34a9c504ad8083199dfb5811ede11164c627ce8f53262c5bdfff  release/kernels/predspill.ccvtrace
8582d98533a168ff04ee1eed7ab211124a3e4e5cd303307756cb76e7c3dfb0fe  release/kernels/predspill.log
b7c84c6478117ffa0f06da0e6ad1e4628e2683426a7911080810e78e06a5242e  release/kernels/predspill.oracle.jsonl
172e30475e9f04ebec8a22e6929c232e6956ed83451c5387d290c4c981c44d4b  release/kernels/predspill.sv-hosted.log
983f308132c18c891c9d3b6f793d33c9c8e6fb374ef461d1731d0bd0b48be9d2  release/kernels/predswap.by_instr.json.gz
c403b85372cd976c4c06ba4b2311e88925b6c128afe50d6fa764563f7688848e  release/kernels/predswap.by_unit.json.gz
bf44307770f7b8f40d770d2ad69d034c554f404c14cf39020bc386aee946bb7a  release/kernels/predswap.ccvtrace.gz
c8af64d8b1a20137bdbe70905d6854f6209fcdc39b49d29655f9e04b5ae982b2  release/kernels/predswap.log
a6d4f7ed517553816d889c7c9eeb6bcfd1f6c973fbf682ecb69f3c2de619f7bb  release/kernels/predswap.oracle.jsonl
10095ff2c538fb583c17ea26ed675121cfb7b83d5ef45d540c8a9097e97f88a0  release/kernels/predswap.sv-hosted.log
6a7b80ca16872fe3c1df51dda94e860cde8d5032ce577bf9a161b7973918a09c  release/kernels/privwin.by_instr.json.gz
5af4871aafef94f76e35830bccbf34c527b0572561b439fa781c26bdda60a663  release/kernels/privwin.by_unit.json.gz
9e6662eb52ea593f92bc1e4d3723dfa9ece6e17a1aa79e8b0e49b71e3c252c71  release/kernels/privwin.ccvtrace.gz
89a5674c68f8f3b7f783a1e7e70c1773a4272d4fb6543efe6bcac3efa4796cfb  release/kernels/privwin.log
861f686fc4480363472908d679d8815e8c957d768e7ab32c826930527b0fb7a8  release/kernels/privwin.oracle.jsonl
3316100ad7a346bb16d864ee90258d2247b83b73a98ac5516d88c229eef572e0  release/kernels/privwin.sv-hosted.log
24b4aa6191fd56dffa581df92dcdd614b3ac8bc5ca3cce590d33da6f407e1a35  release/kernels/provswap.by_instr.json.gz
929935e88cf09e4cecf8424eb5395804c64f1a701ec866f10b896a383ab560b6  release/kernels/provswap.by_unit.json.gz
9389c26c72a82760f8dd88e93b69e44f16361aaa535cd1f09dc95f6f6658ccf7  release/kernels/provswap.ccvtrace.gz
7597b9030834135a7f45149f2cbbcd4c532b76778f5d4db8368fb61e75960dbc  release/kernels/provswap.log
c9c32a793d54cc7401477f582487f7e8b345b2669a75337b8d6327120d98e5dc  release/kernels/provswap.oracle.jsonl
dfb20f2f3b011f1d19936ecb15f146fa6fbf528f69b4abbc2d3e017a0baea54b  release/kernels/provswap.sv-hosted.log
45d75ec2d54c09f17f0513afc03d26514a98a5d8162256cada79e54cd5cb593d  release/kernels/retmiss.by_instr.json.gz
3462bbdc1c42e8c90ca8c53f16e889638b9be8526824d48647498f9440ac83eb  release/kernels/retmiss.by_unit.json.gz
3ccac2cf78eb1a439faad1e1735b7499c74f8805144deb75761fb312e608c035  release/kernels/retmiss.ccvtrace
7c4d34a6294203279aa6ee83de5f34eb3f7c7ac15fe5e5cdc7a52b7754b93fd7  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
7b5a4c7f37062c50952d81418734c18afb86113d45ce70e76b2f3266b80ec569  release/kernels/retmiss.sv-hosted.log
ceebd926faa32488748d6cdcaddd8d88a137e7a9386ede3937fcd5c3ae305919  release/kernels/roconst.by_instr.json
53d823729bb7285348d22c23143390834770c9ac6ef38814cf9085e34941975a  release/kernels/roconst.by_unit.json
1cb10e10e73dcbc817ceede1ca864680d2f39bed46944e6209d4eca4247e25be  release/kernels/roconst.ccvtrace
af4615f91c1a5e38d0be52563c54f242487db9b45a77649116eed731d83366bb  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
e56970c1e2b1c8cc6e3e4285a6e9d8473dedf67bf9dbe38f87631c3a25e7d22e  release/kernels/roconst.sv-hosted.log
46b5b63a1c0960cf9f7ceadc5e150b96034a970636a00c0ba64ed41b664d3400  release/kernels/rogated.by_instr.json
c0501a8fddfd44536d155b504df515eec9c75b1fe32dac4f9231b673a41f1cda  release/kernels/rogated.by_unit.json.gz
0d024b18ae1f3228d4e8b80b6b2a4a1296e62735c5b97618e300211272c5dac2  release/kernels/rogated.ccvtrace
ca6732568b36da79f0d388d7c68fe31975e165909461472b866628bcff81d1b7  release/kernels/rogated.log
7cd02bd4cceec5a044d6b4d6a80df1e68ed0ae71b0b2a953143636d5b809ea6c  release/kernels/rogated.oracle.jsonl
ac0c115a90cb669d6a9ba54e72a08b3af5d59ce7cbdf6d667154f848b73eea82  release/kernels/rogated.sv-hosted.log
9c744e77bca28ba89104a506d512fb10876d65d770c424d28a5bd1c0817bcdb0  release/kernels/rokill.by_instr.json.gz
b3b127c7e4acfffff05e7c940e4bae1d81a9f1c496e1b7b184716a472913a897  release/kernels/rokill.by_unit.json.gz
e2a5bb9f913859c5f5dfc01cc6a014faf9cb9670609f3fbc97cdce848721836e  release/kernels/rokill.ccvtrace
7689d1a1a514b32f77fc5c4a697587082a7b102563319dc283a06ac200aff90c  release/kernels/rokill.log
94efcef96af469a512d346ce61623980fe86383188eaebd55120f716db596f14  release/kernels/rokill.oracle.jsonl
7b83d4d88b1886a33b8bdb2df3bd89d67371042dd1f12184f55fbd5089ea01b5  release/kernels/rokill.sv-hosted.log
b2ae4fa83b9e46ca6ad6e12bc6cfda78c3f545a6d6a52dcf8a4523ff51d6b8a3  release/kernels/rokilllane.by_instr.json.gz
4a6824a560381db8492132c41ca100f97c46a657a8b63adbfe1573c63df286b4  release/kernels/rokilllane.by_unit.json.gz
5878cd842f860902439efe7d18bc18ee990db44f71f0f187d43fc4a7ae37ab21  release/kernels/rokilllane.ccvtrace.gz
5b4ca4ce17e01ede67a6342d42a041ffaaa92b93bdadac99a1a1ec453f5a7b7a  release/kernels/rokilllane.log
f5ca6e666eff2f44894df74a291b43b3c0e7be0a63a47d795fdefd7b22016f45  release/kernels/rokilllane.oracle.jsonl
2dc784505d2674354d2dfc3cb99fb88632fb34caa730360f51f4dd1a41d006cc  release/kernels/rokilllane.sv-hosted.log
5c069bdb9e8e7526db0865c572c32a0c4a62a2b6fa52e560fec3d0fd926c5ba4  release/kernels/rolaunch.by_instr.json
75b4503d6c8b47b7f1f2b88803f34555be36484c9ef428f526cfbc9c1af20ae8  release/kernels/rolaunch.by_unit.json
df8b9cef139a713ee5c610ca9abda920aec782b097623cd5098d272f6ac1dba8  release/kernels/rolaunch.ccvtrace
e7ea5aaf8578c23dfdc2882b7062c33ef052f4cb247053976051398b1e4fcafd  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
a0a499a54e9bfebe7960059562a062b3e65a9213d0048eb1f63fc4ed4c477af3  release/kernels/rolaunch.sv-hosted.log
ceebd926faa32488748d6cdcaddd8d88a137e7a9386ede3937fcd5c3ae305919  release/kernels/rolimit.by_instr.json
89da615f7a74e78ae9fad7501b8826c5e2734dcfec4a998c9a65a6642e06f842  release/kernels/rolimit.by_unit.json
8f7d5a9dc883501360f0841dca09a183173135aba8974b64af582668757632b2  release/kernels/rolimit.ccvtrace
5e5b89c570f70c4195459439f77c08ecfe0d6fe4e83565efe1cc4011add84bbb  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
7abc15df46f301f86ceb0769c70c5263b022ba3d2c6c384186197273f750c8f5  release/kernels/rolimit.sv-hosted.log
60b699b7a097f159da1bc81a3d2c21d499b60371997d6b94fa22b5f8fc9796c6  release/kernels/roload.by_instr.json.gz
900e85af97f7d142cf234900ca58c27efe4c9a2f619031e6989c2a8fcf46a6a5  release/kernels/roload.by_unit.json.gz
ed4e9af945164fb3ad7d63473f2196bf303f454858aa58be5162d4121e8a3f07  release/kernels/roload.ccvtrace
852fc8fdff4e7be00ff0b76ed10d30e994b23f59cdca71aba870562d3ef344a6  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
e3b4c5c00facd85de94e7732ca2f39d7ce02263aca00477daaaf2953989f92f6  release/kernels/roload.sv-hosted.log
8e8c347cdf10fd40d8a5cc49c36744e962f371d215900eff00e3cc0ac3e97fe4  release/kernels/rope.by_instr.json.gz
9a3985a24a38189d3ed62e49b4d787e4f0e53edae9f1a748704b55a6e8315064  release/kernels/rope.by_unit.json.gz
f1a857b3aa3b300043b8e78884c3d2e22dd4bc140be3de61cf539b32f9bba340  release/kernels/rope.ccvtrace.gz
66535545c3312bcf6f7fb47b097cc322aa7f9f4a2594c33085a9c0009f6c6e28  release/kernels/rope.log
d55f9efae392dc8877c102c01c0810e7654b666b6ede386328108164c6cf88f3  release/kernels/rope.oracle.jsonl
87bc4d0f1405fe119a21359c577385f3219e6ce38148aa28f504492262dc50d8  release/kernels/rope.sv-hosted.log
b0eb5b107ffa3e16aed5b307d458691233cf3b3d1ae37e36deb920eae309cccc  release/kernels/ropediv.by_instr.json.gz
c09e6308ea94d72ce112ef291280c579ec6a9e774faf27b0c183c2c8604de21c  release/kernels/ropediv.by_unit.json.gz
222f233dcfed1318c086a8b9b4c116e908b4aebce10f1d487f2ce804d41301f6  release/kernels/ropediv.ccvtrace.gz
99747d0f51c91e3dcd92a2ffefd4d8a3e23feab8d3462bf260ecfe74a12f6540  release/kernels/ropediv.log
10c0ec6ec18b7b44638c790033109198c079d07c1537bf193353ccedd00a920f  release/kernels/ropediv.oracle.jsonl
320ed8c0053382b6eb6039b943fba46b5dcc5fb3c8bb61549a9c079e01f5407a  release/kernels/ropediv.sv-hosted.log
c9ff96e8a42c13de29c685ac934c4f375b28e07d8427d46c3d01f23e1d28b86a  release/kernels/sel.by_instr.json.gz
77729e05d2185036d6f421f30c32894a40f2447d7974a2deb693623ffebb4a57  release/kernels/sel.by_unit.json.gz
8ab90f7e3c9f82ab3609f9b8878197689967dd9e2932703997c5b93f44711074  release/kernels/sel.ccvtrace
b2728a09094dc6405051c5ef19d43cee4ebae2db1a7ebebf6b01610fc596a773  release/kernels/sel.log
87f6a81e8afa004c8039bf2f61c90176fcf29ab29bb17ac44aa016a5cc8438fe  release/kernels/sel.oracle.jsonl
8eea56e0e8730875d01f965506ac283c7248ab5c0c817b3b7a2953ac4fe00da8  release/kernels/sel.sv-hosted.log
e15820b44119a93c1314d8a3d5abb6b58007945af27065642364fd4f3017d27a  release/kernels/sized.by_instr.json.gz
35737806339f24a02aa146352702742b7982e81165470eb5fe78cd2a4dcfbb0f  release/kernels/sized.by_unit.json.gz
bfdc00e01e205cc1a692dce6263a56300a80d5584d42df02d1fd13e32379c201  release/kernels/sized.ccvtrace
aa97f1bc29e42054679556b4614309e1de4eeac54ceaac98807f3de800bbc795  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
06e966f92a96807e11d33d1c96fa30538d309721c7465e32cc4c70a36ce83665  release/kernels/sized.sv-hosted.log
63f9005ac2771ec29b5708da8c46a59dbde25fa82cf2f799d9b70d76977598d1  release/kernels/slotform.by_instr.json.gz
4e84f4141556feb18bfb24648cfed7360823cba12229fd8648ca5a10c8e46468  release/kernels/slotform.by_unit.json.gz
bee72bb49ddc65e025cc4a6c5d112734a607ebc295eb0467ce967eccfa638c92  release/kernels/slotform.ccvtrace
a5f473561f795a714fd00854059c545047e0017f04e4408bb97306d21c926200  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
3efacba33131319231d048c18ab911a521a5630595f8876e6eb96dbd79c4b14a  release/kernels/slotform.sv-hosted.log
b07268815df08561c94899cfe057097b3623c31f84a045e70de0b8c7ddff2773  release/kernels/spinwait.by_instr.json.gz
d6b58422e72e93d9b6e8e58ae619e6d0be7a5f9e820e2790555c2098a7f6215b  release/kernels/spinwait.by_unit.json.gz
876a351b82b0912f5bf0710529e65699722ffdb180d5c49d4b97ead1a2f63fa8  release/kernels/spinwait.ccvtrace.gz
dfa9d6c86bfddfb9244f6b6f8fe567e5c4503ba7910bddaf037223823228b6fd  release/kernels/spinwait.log
868920637236c878b33779bd450439466fc3626996a3164573dc11d437d5c709  release/kernels/spinwait.oracle.jsonl
b4eaa4168638227aec1b49c907b61a85732ac2ad3dd5006667cb91cefe9d2393  release/kernels/spinwait.sv-hosted.log
e197bb2389a02488b9b91b33b67b3c2a8343250621a45a7cc7486baddc85e8a9  release/kernels/spmbank.by_instr.json.gz
a4cd1dc52f441336e12705883bb67e546f5d41c1e48d5011577d2197587120d8  release/kernels/spmbank.by_unit.json.gz
03dfb5090f96ca7bf9fc9ab6732f3c62bc4d8515415724582afa7d4542e81b8c  release/kernels/spmbank.ccvtrace
b84eca1dd7d1164100af0a3c09b96dcfaab15914b89b8a8ba5160c5c5be037c0  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
6620b97b48cd87ba402ab0b019d5f8b91450b056ddbc3aaacf6ec4cac26be4e9  release/kernels/spmbank.sv-hosted.log
51a5ebc6fcd0543a17d45e6fbdc616e239251637768ec10915cd9d5be19c441f  release/kernels/spmlast.by_instr.json.gz
dc5bc6b882d4b38021c241de2eb8aee2aa64621e1d97f8c2d674a0411480ac14  release/kernels/spmlast.by_unit.json.gz
75fa96c85cda34dd391db1656289d5454393c264e5d589aa0815547428c63ef5  release/kernels/spmlast.ccvtrace
e52605d12d351018e6f888b53324bfa609bbe363c03de97d37768651e6f62d8c  release/kernels/spmlast.log
058bd26df96d7abac4295d031ab57caba454dd288a7dc17e70f3a95259914bff  release/kernels/spmlast.oracle.jsonl
54fbabe6b8fc095dd5479c00adf6e9a9f666a2f0cb5a6c1c0861ce64efc51753  release/kernels/spmlast.sv-hosted.log
941c2513f596cc8a4e854424339e5750aa2bc941cd665b173ad7bb04a9b06db4  release/kernels/spmrmw.by_instr.json.gz
82ab2248e92d83abae1146b6b018fec453b70e4bd942d04cf280978897bd2728  release/kernels/spmrmw.by_unit.json.gz
4bda65d7379c42cc0e9b0d496eec3b1aee466f72b471f6b12722486264080919  release/kernels/spmrmw.ccvtrace
1704c3a0998667fedc8d0ab99f29db4a77fb0bff5f88ec1db3b4842b1176775d  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
88b0bc794d05130ad3d82d5eabc8bf2fd3dcc0dac18afefe21a334da9ca0b52a  release/kernels/spmrmw.sv-hosted.log
7f1a5df10a9827c00381eba3b033b51a8f51f845addf7276a3a456ce2d1487a6  release/kernels/srd.by_instr.json.gz
d4a1ca37197345f87e1d34d88bfd26722b76e754f31dfb15722ba7ca21406fd0  release/kernels/srd.by_unit.json.gz
e3418b6c4f653064636907026352c35cada3d710aff9ab6ed097ad07d7094c09  release/kernels/srd.ccvtrace
39d8778e6e0949207b37d39811eef87a97d6561858b5daa641e83d14fc6e1031  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
3d6b29354f0190f61fda91b095db189fdbe8dc7b123d16730304f6f985c0506f  release/kernels/srd.sv-hosted.log
a57bda8b59e02c935bd371e46b02bc45b9dfd0b9b0aa4ed0ac8b4988ac09ec52  release/kernels/stall.by_instr.json.gz
7906457ee28c3970dad178487f2fc079edb7db67a3a1c78896b8e0df70aa6d20  release/kernels/stall.by_unit.json.gz
d3e71c5a60b52e4f56912be13350f25e43523cba6721cb9054042dbeb4f5bc7d  release/kernels/stall.ccvtrace.gz
0e88c479a139c4ca840a07abd1aef4f30a774b6ecbb66cd80a2e80f01d6149f3  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
7ebe3cf7405bc96a805b6c8b2aa1face192e3969dbf8126839c28cb1273c1f43  release/kernels/stall.sv-hosted.log
7de11e7895748ce09b06ba115773788936dc9b7201f3950cc2dff14a75ac4b01  release/kernels/stream.by_instr.json.gz
558fe223c2939c904b6ad83840ddd5eb6c4d2a7e7590605b3cb3bcd9baf7315a  release/kernels/stream.by_unit.json.gz
386478c7e7c3ed22f90d361d3894f97b4ba9e3954d5aca98cac96e21dc948d48  release/kernels/stream.ccvtrace.gz
b5030b86259ee30a722bd942b386c30e102d4434dc38bc15f026f7d19f494052  release/kernels/stream.log
889029a6efd1eb4fe5ba22a085974ff59107044c44255cc3de5c186597612098  release/kernels/stream.oracle.jsonl
d9b967b064a1e757b15a07f2949cf656d2abcd0c5b634bf88588f2bc6a3cba07  release/kernels/stream.sv-hosted.log
6caf04d6618f70db6b2852ab8f9d5f7432e7e77a63d582bd0dcf79297b7edab1  release/kernels/swap.by_instr.json.gz
3792023f92487ad085897f52393a12b00fc9cf5c383077f784b202236e534818  release/kernels/swap.by_unit.json.gz
dbf56ce4cc2e7884be8228aad8700037074c9937d739097f45962cb70ebea433  release/kernels/swap.ccvtrace.gz
054dfe53d8a783d166ad09aadc71f6991f92c3af5d4e2110c570b882607f9821  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
fa506aac333aa87b87e5238bfb11afe73c86d67abb446df3b5da2098d83688e1  release/kernels/swap.sv-hosted.log
9302b931fb9ebbf032e5a0c6ff88747b5e55ac80659e694d321efc6c91a7969a  release/kernels/transp4.by_instr.json.gz
fa77e3fc9814a8e66c9dacddcdd5f60a1b98c064af3fb8e1870f99a54967094f  release/kernels/transp4.by_unit.json.gz
55be3eb10394770522f3c99daf283da1b5fed090b888af86c98c05283a947ce8  release/kernels/transp4.ccvtrace.gz
c0d980f7c31afa2437f2c596f627dc183a4c1118ad589a60366f5515bcefc410  release/kernels/transp4.log
06396ace3ac19677fd39c700e408606e5bdbacb24997d663bbe8872e63dd74fc  release/kernels/transp4.oracle.jsonl
1beea66a0ef2f6e57c74d1267f254d8a02541511271bc4726c8ff06aa526a1cd  release/kernels/transp4.sv-hosted.log
91a9e78384e2aa8cb9b7e1613f824865519a2ebe93ee6aad280dba1cf11c07c0  release/kernels/unal.by_instr.json.gz
8d61446ef9aa8b0f5a321d82e57bda7dce3dc0f31195f987c48bffe29f53124e  release/kernels/unal.by_unit.json.gz
2a3558ce007e790d31cf1d50f51ce57d38d1ea72dde09ad5b7e7784c3ee5984b  release/kernels/unal.ccvtrace
c530106e351856f93c101d8631f38e5fbfed73644b5c3f219f9b1c7252d712e0  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
b89ba30e914c9aa9827a8dac8adf19651a900f10fe932e2e6fe02478e0b95627  release/kernels/unal.sv-hosted.log
940e321291be01135c3d276abeec6a1976fe5c8ba085252b67853362ed5c61bc  release/kernels/vadd.by_instr.json.gz
a032db676ecb1b0d849a3189df69ca9cb2b07f6fe223e5bb0ea97b985d720906  release/kernels/vadd.by_unit.json.gz
0b9454a242314a63db737567a9841ff6db61e4b5ed0e2b058321805c406734d0  release/kernels/vadd.ccvtrace
67d8a086dcd94c970ac0bf61d7e39c7a02f1397e4ec19871c6fa0d8793db6ec6  release/kernels/vadd.log
0276b6d0611a4bbcdc004ab3987214aea138245bc7217504147331689a9c0880  release/kernels/vadd.oracle.jsonl
d12a76c9cbfe211d2b9c0e840d186f599862f912fba88e49f5360cd8249c233c  release/kernels/vadd.sv-hosted.log
11f918bcf531386a211c4cf3ed2c4e922cd1302d4aeba39ef6930c0a8125c792  release/kernels/vadd4.by_instr.json.gz
8d14463634a134550efb3e9df11d91de48f27cb93c6a63f7234eb9dd54b933dc  release/kernels/vadd4.by_unit.json.gz
66824859a6cb72e9298318e0b08079384d3fdd30441a01c9db1a3faf8abfeed2  release/kernels/vadd4.ccvtrace.gz
079dc400557cf2b77935dd05a24ab31beafaa804b31be7d8357edb281911ee16  release/kernels/vadd4.log
225aa18fc9f38aa9ad615aa11de254337d59fa705877553d873062c68366e0db  release/kernels/vadd4.oracle.jsonl
31dd010bf1e657169cf950cd811ca40851f1d3723be51b10d366714094c92609  release/kernels/vadd4.sv-hosted.log
255be901979e632d44da0e5b9abda9d207060cce7a5748a312cfc4554d4210c6  release/kernels/vadd6.by_instr.json.gz
4ee27af62fa7ff832f968b92e57ac2a69c48b6e759f05e81ef0f3bbd35fbd8bd  release/kernels/vadd6.by_unit.json.gz
fcc30fee24a37d79503ae6ec67d323278bdd4c63ae4047a05ac64ca32f3e8606  release/kernels/vadd6.ccvtrace.gz
e9ee3a628c4e3dfa715fd96a10d6b769e1921db87cde96db8093c31ab359d559  release/kernels/vadd6.log
10335385a8b6359c5e8310565561a4a5febfe318ef4ea0a6e537be2d372c54f4  release/kernels/vadd6.oracle.jsonl
b8ecab86dcd94a79e566fed2114bfbd6da6596c61d647d6fe722f901fa64f6b0  release/kernels/vadd6.sv-hosted.log
4c451c68578d56cbada79c852f50a4e5141005fd7f86752b6269a080b05bda1a  release/kernels/vaddslow.by_instr.json.gz
01f88ea2d4337ef1a55e60cdcacf59283903ec8d8d479d3e4bddcd27838dafed  release/kernels/vaddslow.by_unit.json.gz
9c1905851eb04c6ffbf2e266635a061817a97fd033084b6440a224c4df2dee1f  release/kernels/vaddslow.ccvtrace
9de5fe6272a37ac2ec5f602517a88862e52b2595648ffe82fff371f4af4ba140  release/kernels/vaddslow.log
e9e6218e8b8450e9f9ff6b39d659c994a1e51c527a0c5bd10d18b5658ae0e344  release/kernels/vaddslow.oracle.jsonl
81fc30743190b116aa980c549a8ee5fa8a27e57e31e3f70694d870ba74cb8c21  release/kernels/vaddslow.sv-hosted.log
e3490ea6282259c22ff2d39641ae6b22e699d21e592789770acf46b80b2db230  release/kernels/waypred.by_instr.json.gz
512d425a9560faa438f58beb08e40517734ea88da1192dc542d4e5f876e53d3d  release/kernels/waypred.by_unit.json.gz
c3f54adc7ccd2b6ca9e24b0dcf2807c3dc77639cc5d693e83ea961cc50d2f134  release/kernels/waypred.ccvtrace
d94f2552d88fd4c716ef2ab3cde6c56c67d16c05f9fe9db1366f4af2f30a5b84  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
8a70e9ed3c31000fc82670a00ccbc3755f774ba389734e01b42beeeb31f22f0b  release/kernels/waypred.sv-hosted.log
ad838d027bcca7a1037ec7f28a29540831b789ca141d9f1889495da2229e72a7  release/verify.log
692e1dfa6d6d734c6a09e89cd0ddf512135aa1a8b07c26617faf360b865e49e3  release/wiring.txt
```
