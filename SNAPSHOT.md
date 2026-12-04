# Snapshot snapshot-2026-12-04-63c50a4

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-9eb50716-lecnjf` at `63c50a47c77ac3ddaa7b59033ccce16568e24f24`, and this branch is rebuilt from source by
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
| Source | `ccr-9eb50716-lecnjf` @ `63c50a47c77ac3ddaa7b59033ccce16568e24f24` |
| Built | 2026-12-04 (UTC) |
| Gate | `tools/verify.sh`: PASS |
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
| `atomkill` | `name=atomkill finished=1 cycles=12401 from_fetch=11329 retired=1652 issue_groups=1652 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/67 violations=0` |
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
| `lnorm1` | `name=lnorm1 finished=1 cycles=3863 from_fetch=2791 retired=526 issue_groups=526 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=44/67 violations=0` |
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
| `rope` | `name=rope finished=1 cycles=2015 from_fetch=943 retired=354 issue_groups=354 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/67 violations=0` |
| `ropediv` | `name=ropediv finished=1 cycles=2221 from_fetch=1149 retired=203 issue_groups=203 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/67 violations=0` |
| `sel` | `name=sel finished=1 cycles=1245 from_fetch=173 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/67 violations=0` |
| `sized` | `name=sized finished=1 cycles=2159 from_fetch=1087 retired=25 issue_groups=25 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/67 violations=0` |
| `slotform` | `name=slotform finished=1 cycles=1585 from_fetch=513 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/67 violations=0` |
| `spinwait` | `name=spinwait finished=1 cycles=3221 from_fetch=2149 retired=211 issue_groups=211 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/67 violations=0` |
| `spmbank` | `name=spmbank finished=1 cycles=1359 from_fetch=287 retired=13 issue_groups=13 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/67 violations=0` |
| `spmrmw` | `name=spmrmw finished=1 cycles=1329 from_fetch=257 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/67 violations=0` |
| `srd` | `name=srd finished=1 cycles=1238 from_fetch=166 retired=6 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/67 violations=0` |
| `stall` | `name=stall finished=1 cycles=1743 from_fetch=671 retired=116 issue_groups=116 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/67 violations=0` |
| `stream` | `name=stream finished=1 cycles=4219 from_fetch=3147 retired=1776 issue_groups=1776 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/67 violations=0` |
| `swap` | `name=swap finished=1 cycles=1999 from_fetch=927 retired=174 issue_groups=174 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=52/67 violations=0` |
| `transp4` | `name=transp4 finished=1 cycles=2405 from_fetch=1333 retired=976 issue_groups=976 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=44/67 violations=0` |
| `unal` | `name=unal finished=1 cycles=1294 from_fetch=222 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/67 violations=0` |
| `vadd` | `name=vadd finished=1 cycles=1351 from_fetch=279 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/67 violations=0` |
| `vadd4` | `name=vadd4 finished=1 cycles=1742 from_fetch=670 retired=68 issue_groups=68 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/67 violations=0` |
| `vadd6` | `name=vadd6 finished=1 cycles=1998 from_fetch=926 retired=102 issue_groups=102 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/67 violations=0` |
| `vaddslow` | `name=vaddslow finished=1 cycles=1726 from_fetch=654 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/67 violations=0` |
| `waypred` | `name=waypred finished=1 cycles=1414 from_fetch=342 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/67 violations=0` |

## Manifest of release/

```
b0ac5577d465f077af8bc89af81e101e3df7bb1c38d3b74730ec4e013f8fe940  release/kernels/addrhigh.by_instr.json.gz
71e8b8f76ef101a4a1f5cdb65f3b623446d2763418ab715dce76b506eac43d37  release/kernels/addrhigh.by_unit.json.gz
9181ff8f1dd22046f25fd39a23b429e024b7a9e0a72b795cacc44031fc439370  release/kernels/addrhigh.ccvtrace
ad0c2f27fd59ad8313f54713d033dc767681b5958b2b331006887677e3851109  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
39cfb90fd0e8e3dfa9a12928867f63afd312fca70413bc9a0a86b9d76dba26ec  release/kernels/addrhigh.sv-hosted.log
709046b9c053cc974ed05cd6bceceea48589366efe6e64d276104ceca035c444  release/kernels/addrlimit.by_instr.json
0150bd8da4e9a7f91657fe6d64ec47e424ee75804137b17b817fcc08d6ecfc9c  release/kernels/addrlimit.by_unit.json
23f44087209e9a164fc8fbe9c598be1c7a5eb1807cfed177067d9c7dfaa78d62  release/kernels/addrlimit.ccvtrace
b049bdbd2c40dfc85ef76e0f80042e55ec9d636e209a3e2bd6dd5c678d5d0c43  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
3a8df63a0bfd8dd7a952a578cae2893429b7fc7cfbd5e94fdffe9f700e7ca450  release/kernels/addrlimit.sv-hosted.log
649e676e040a8d1a45fd80869a16d96488d5cf2151316d95d26d7c1225b73f9f  release/kernels/addrneg.by_instr.json
d5e24b9479d7faedef34e72860cf76b022c9f3810b11427f950a25380be210bf  release/kernels/addrneg.by_unit.json
9147be3d417393e3f05e09f7a89311061a0647a731d06492d85b017549c63b2a  release/kernels/addrneg.ccvtrace
c5daff4b083d8d03a876798bedcd238fc75de70b526bef76c194f5b354a975ff  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
9c99b2edd8cea235e7b353aab9ddf4ff595e202d1228a6c74ce1ee60ad5bc820  release/kernels/addrneg.sv-hosted.log
afbc7c2af9f4f2e3f087c102f639a6940a695975634946dd860943935b01056e  release/kernels/atom.by_instr.json.gz
da09fc91fd9391fbe0cca8c1dde4f8e058e10778cc8febaf4ed2d89505c367e2  release/kernels/atom.by_unit.json.gz
fc0ea180d4e7351c712007f630c70e7dfde19e6ba326dac5607cbd0bff00a6b8  release/kernels/atom.ccvtrace.gz
a683abae762190a2ac97fe7e60e5eaa067cc3e305040d4d68e42b1b0131465f5  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
29da2b4e2e9abf44fd75ee4faa2d2b5e7e25242e7ea5103fb436431881f8fd15  release/kernels/atom.sv-hosted.log
0d10980a8e0c729e3b694d6cb708eda155fb068dfdaf122fac43afc6b540eb46  release/kernels/atomf.by_instr.json.gz
c2add947162a4a9c2cb98deb27d9bc58c9cdcdd72811ed872f2ada401a6c7471  release/kernels/atomf.by_unit.json.gz
5e1e4ea906d03a5802e52197b21387ca5ffbb82194a876ffcf3f28b038b6206a  release/kernels/atomf.ccvtrace.gz
c136783408d1b75c4e7b2f35896f335ea9618d9e5c08e9edae539cd7111091fb  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
2a09f6d4e71afe0b7d498b5fe2af67d6ad38387bcbf230cc1048ce727a5ee9c8  release/kernels/atomf.sv-hosted.log
b4cb98d667e01b79971792b689c32f8dddd7d3a1ed457410ff4b3223ddaeea6d  release/kernels/atomkill.by_instr.json.gz
19783e84969496a516050572342466c4be72eaba2f414121951a9613c974ff6e  release/kernels/atomkill.by_unit.json.gz
b90701b8f411941c67a9e102c46d8d9c4050f03fb067409dc711d8b7fda16a30  release/kernels/atomkill.ccvtrace.gz
64cbcb127c716ee5c26a58c4de8f980b92528625aee6e17c608a118f13c602db  release/kernels/atomkill.log
af49c708be9f10b75777674a665ac2bbc0e60939fc65ac2cb25ccddd030125e2  release/kernels/atomkill.oracle.jsonl
cb3ac5d6d6065cacce6f472eeac995a4e0f0dc5ed1323ab934cc19ec62fa38b1  release/kernels/atomkill.sv-hosted.log
0fb6dc006ad9578239053991e86530c07f0207ea715289f6e3cf52722d3bb8a2  release/kernels/borrow.by_instr.json.gz
4e89e1e0e9896b0e5b178dedb212a0a2585145eba0d78401596086f0ed70dd4f  release/kernels/borrow.by_unit.json.gz
248beb5c81ca1cb4f073c2e3c578107acb5dab47e746d48c48926fcf5f272c37  release/kernels/borrow.ccvtrace
afb5a8558c8cb07493d187caa975b446a89adb8006f463e91fc0d96124c827af  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
23094ee18aa80ed7f09377649ffb92f548095e11a75b6170972f70d16f4ef46c  release/kernels/borrow.sv-hosted.log
6b70fe057715e7c99f06cb36da8c55a3fd0bf8c5dd42883348177cded9304b19  release/kernels/brs.by_instr.json.gz
05f636026fe5b64e9e8bf10628ec858e9a11a0e9bd0941db5a7249a580cc8ae4  release/kernels/brs.by_unit.json.gz
13fd1a5a9d6fd750c8ae1c39a18603ae4cb1dc10bccafb1fe7b178d80d8380ea  release/kernels/brs.ccvtrace
d3d86d18d2e1bacefc52b998850bb0834de7c64d3dff629bdeed60ef272a7b1c  release/kernels/brs.log
e3c1cb3379580cf1aae44e8ddc8e846ef6fd661a573cfe0a8d4444b18a14dc56  release/kernels/brs.oracle.jsonl
09b87913d51f7e3523cadb0c255a879307c2db5a14d321b476aeed0eca8fbfa0  release/kernels/brs.sv-hosted.log
0ec858a8b78e03cc176bfaefa2189d99d46c0c2a04f514cb688ea06b71866829  release/kernels/byp.by_instr.json.gz
6af5b613dd65847d28b8d1d20d32127b6f0496386a0121fb33fc5a373229ec47  release/kernels/byp.by_unit.json.gz
8fa3ddbf57f383dc71a9bef3a7d97d3acff11f309440c82781b210d62f5b8900  release/kernels/byp.ccvtrace
5a54961f9f110963f46e66708ea15d62a5f7c1f385071e8f79431c4cd6ec7374  release/kernels/byp.log
5a03dfa4f3603fef49f1e3639e74e34152ca3ca5ef8e41eb959f8323040fa2d5  release/kernels/byp.oracle.jsonl
f29896fa24b0ec21d497f32d62491a2c5ce4b43010d9d05cafde62c054d01a07  release/kernels/byp.sv-hosted.log
4effd46978e8db7a044db8000952335ad69be88b18575015834b084aec7f2250  release/kernels/callret.by_instr.json.gz
7b2319983a446fa2b062c64e7d789b8a4657e40d719e6d2d12973d7fd13c8324  release/kernels/callret.by_unit.json.gz
e0ccb0f4ed109f94590d681f2550b1f206c795533b1d51f50d250efa6125b9c8  release/kernels/callret.ccvtrace
d4afb240b563cfa5bdfd34e7d4722844297bf85a82a0178e2e8efcd34d8068fd  release/kernels/callret.log
9b1d1b50b527f732362f837250aa2f26dabf3e76e16a4794856ebd8f105635b8  release/kernels/callret.oracle.jsonl
51520b2a8c415206bfe96f6823ce1a0d2affc5f2c91e0c637214d46d4f22298a  release/kernels/callret.sv-hosted.log
3c0b9beceb4723fe8b70995d8b9bae723d85a8032ae6da7facfe0e8bfd3e782d  release/kernels/cas.by_instr.json.gz
74814915bf1e0c82802d05c562d708c26ce22617c9069b79f6e1dd35adbc9ee8  release/kernels/cas.by_unit.json.gz
5470b27eecba62b4badc6bef96598c1e6fcd5b1e52ce039e43a0909961187d39  release/kernels/cas.ccvtrace.gz
3dcf72c2d441774b312a1f2ee7536b9a339245d6bb4caf678ff091bbdf9c2d7a  release/kernels/cas.log
0ab31a9443336fe5d08e1a5fa5fcba3bc279b19022f7c5007908d39d8ef39536  release/kernels/cas.oracle.jsonl
a4e51d155dfe9cc20a7ab39764ae2265a4c284a86f0f457c7dee149ed9ebc70d  release/kernels/cas.sv-hosted.log
6b946ad3cf404653233237044377061ac27e3ca6503d86cda85979a6c5a12e12  release/kernels/chains.by_instr.json.gz
ef8f69a6bc7c5527393e6695702f281d15f5e23149fe0c5f5f578426d76d0325  release/kernels/chains.by_unit.json.gz
1932d91213fe4ce3f23748a8bf7dd13500b017ea2c8cc3044859d83f895e2ad3  release/kernels/chains.ccvtrace
8f1d9001559d0ebcdce95828c6004508326b5d42636cef26c5bbbc666b9df2d5  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
ff9d69efe64ae82fe0f3094a02382ce8eed2769e177b97e8ebc44afe72f8a5d4  release/kernels/chains.sv-hosted.log
23ef931de014ac545f410a19adfecebfab13df16b2ab5c69e7ec9211a0af3c56  release/kernels/coll.by_instr.json.gz
d491a9c3c67acffbc73623ff8638035f65672d744033994005355d914dd2d0fd  release/kernels/coll.by_unit.json.gz
90bdf086833e9e6ff7eb2b26656e630cd40e75eec5b47e040aafd1d2e914e46d  release/kernels/coll.ccvtrace
5a6e4a44fe5d0603a6d1da4fac7a30fc3a7d624c05054a8d6873a67beb195922  release/kernels/coll.log
dd718d23c88df5dc7d92b055d8542865aa0e029118486af127312a8a578cfcbc  release/kernels/coll.oracle.jsonl
28775ff078e66381c339fec636fcf59ae4edcc516470bf2e3994e74219cfb396  release/kernels/coll.sv-hosted.log
2578f65ef26d1ea236e362a4086ac95c958ffe7ad94afd33744b928f63645f05  release/kernels/div.by_instr.json.gz
aec1c1a986e85682cfeaf7b8666322deebecad46d255688282585f1a77223997  release/kernels/div.by_unit.json.gz
1262fa738572c2f50c9b41b9271651eb9522fca73f2a0217c52077fb8965aa1c  release/kernels/div.ccvtrace.gz
917cce9603c91da2129b0ae688d9d1f3eb0bc2343f2052b2aec891f76a3ffd1a  release/kernels/div.log
71a567b85cf85622631490187563de9a5661099c78a590adff4ed0a0c3d24c16  release/kernels/div.oracle.jsonl
55d5006614c8d22c87afc05c10458e781730b7d1e31ec516b02aa65152419dfd  release/kernels/div.sv-hosted.log
bf60be4f2dbe90221defd3df5110e2faa6fa6f0cec57ec1e7fa68d4d5c051387  release/kernels/divchw.by_instr.json.gz
8ca88232d99a7d51aa032414a55cd854d0614fd7441f12a8de9906aefc22cb6e  release/kernels/divchw.by_unit.json.gz
6c0f199896fdd4335396eb65f94123d51fa13698042853093fa6ba643f24b06e  release/kernels/divchw.ccvtrace
58aa5b03261a79b6ee35fbd491da510096730d485245846d4a3003814a36e8b3  release/kernels/divchw.log
58a541797f7a2df0a1c7528ae6a3edec212db90c7d3eb20656806f38b5c10b3d  release/kernels/divchw.oracle.jsonl
f4b7decb25863d196bd0a3eb5659452633b287a390b6f2c1ec2aa338dc95009f  release/kernels/divchw.sv-hosted.log
7e41ce3ae3aadfe990a2c6358224568f13cf06ef2c709cfb027c462ddc5fb64a  release/kernels/divtail.by_instr.json.gz
100e8a8ade7f6a097d7cff1c43be087a4909e1194a71f7a59503e69833fed86c  release/kernels/divtail.by_unit.json.gz
54f2d04c36a2d0d9bb2c550a1de42d88878b010dc48f70515229cb48097a4d17  release/kernels/divtail.ccvtrace.gz
524812f44f21e03c5fbb208de486ef36122956d7ccca8afa911d83d729b92fb2  release/kernels/divtail.log
75f11a75c9b3b336e446140af4579f05b46c363a76b7aab3ec88154a07ba097d  release/kernels/divtail.oracle.jsonl
54b679fd9f4d0e9c6cf98455f711a252d9c13539904438b7aaf83ddc01a07f54  release/kernels/divtail.sv-hosted.log
bd5db2eb77fc5fc702590236be02168255f71710625aa907dab683b581e5f430  release/kernels/divtail2.by_instr.json.gz
5f8d08d72111cc831e41b9c5741744bfd1115b27f10e5aec3d66d5179f53cec3  release/kernels/divtail2.by_unit.json.gz
d925549caa6e88eb167f78792ceaf7ae8afcc593e49e38dfb285b52c2afd3548  release/kernels/divtail2.ccvtrace.gz
0be174d834007344ee9595f3f6499fadb0db50c8a4aef4beaaf3af4540e5afd3  release/kernels/divtail2.log
b2db6b05eb6cf4a0a7677e31d0c6c2952d5cab49d353f0bb1883fe0b2a20ed14  release/kernels/divtail2.oracle.jsonl
5e1c0743f8d63dd8154952f9ee8bc3dd770090e8ab53fe4fd01b49fc808dbc9c  release/kernels/divtail2.sv-hosted.log
de2ce29962c05632172ee0075af581c36dad033caa5c2ccaf7d2dce29a2bce7e  release/kernels/fence.by_instr.json
2220a4fbca5657d90a900886226126de3861b4bb82fa41ce19059fb92df52eef  release/kernels/fence.by_unit.json.gz
8d45c43d35fe35b60f82618609e5bbac44651e46c89eafa2a939628d987095a8  release/kernels/fence.ccvtrace
8c69d8f1a511e39bf0d70ee5b618f63a244bec06902e91ec3d9b0e90d4d8ef22  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
d7a1908553d39782dbde669589718d766a3c7925bd6dccd7091bbf1ada454652  release/kernels/fence.sv-hosted.log
7a6579f0a03db74332c0e7b4ae27fcee98e4c7402aaac7cd43fe2ae02bf0f207  release/kernels/gather.by_instr.json.gz
8d01ccf9e7fdfbdd9a201522e04f030a1115d333ee7156f93e571feb8386cefe  release/kernels/gather.by_unit.json.gz
0806df9ad2dd4ce798540413802e2c9dcdabe207181b5e548049b7fe7193cbc3  release/kernels/gather.ccvtrace
718c4629a91db4ef085a9ff95893136c49ce8a80e3c337d6cf8a7905ce3d0616  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
d3161d85c13a681b4a7f47516cb093dc14eef2cbaec470e0bbf9a72620e59c5b  release/kernels/gather.sv-hosted.log
b890ccfa7ac6fc087c38ea08a27562cdc792c3007086bc59a826337adf266adf  release/kernels/hit.by_instr.json.gz
f60555fa80f74efe6d9a76b879c7d2245fa5b6ad4e11a0feb6e4bf88271a2814  release/kernels/hit.by_unit.json.gz
7687fb85fdb0977c716fbefbff692bb62f78b98265b28fef346ba4a648fb0382  release/kernels/hit.ccvtrace
59fdff5e35415ef8818bfc424f5f2c2f950fa8997a6c905d3b86f2570e4fd061  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
06580e86ee89bbb112222eb08dd1215b3b2db0ace8e0f72e0c616a83b64debd1  release/kernels/hit.sv-hosted.log
647254d3347c1389301418afb72499350ba08b779dde5741921d8ffba0a77476  release/kernels/lanectx.by_instr.json.gz
d75d85c143b87bc8a608c254d7bf384498b8b03c6d3df316d3587d5dad533004  release/kernels/lanectx.by_unit.json.gz
b162ada7833818b7e08fe274277216732804d4b5d8563e6b252c3910bd0ad6e6  release/kernels/lanectx.ccvtrace
f348d4f004f51f7b61cbeb670888c93ccfc2832eee941ea6bbda466133a54185  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
2e858c60e2bdc9ac01d7c0835d43fde9bf5f4f410c720230f1066f52a7dfda7e  release/kernels/lanectx.sv-hosted.log
96ebacc6fc3b2eb6a2e72d74c7f8f8b400dae4542b1bf595150e0cf41d091784  release/kernels/lanectx2.by_instr.json.gz
a805e3ac7cc96341c261cc2b3fc93609d9e4956596771607cf28b4c9586a1180  release/kernels/lanectx2.by_unit.json.gz
93f85b0e51aea7022e5263bed972fb4b57078e88abfd57af5bdf2528f6d0e0ce  release/kernels/lanectx2.ccvtrace
53275f26a3707777efc723452d97ffb301ce25d34c892d31c3fccf8cca0cb003  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
0a4906836cb4f0d69bad82031bfaf0b0f900a0db7559b236df8e54a7280e1579  release/kernels/lanectx2.sv-hosted.log
baff4f442bb1d3e1ebc760e1337d062f1714dbd354e8e64f7aace24afdbc035a  release/kernels/late.by_instr.json.gz
932a31a976a01ccbae1f57704a7cdd047931a7cf7f656f3835a03480b1e6b692  release/kernels/late.by_unit.json.gz
05b3728448dddb4f915a0591e60ee81e28e72f0fcb3f98d4d6d956f55a801141  release/kernels/late.ccvtrace
ee0bb341f6721c8a89803ab286360aa31d60d3dbcc404c54480be22d13540a8f  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
eb62a1886d8085a3a796abb77eb06412d23458fee641651cc9261670ab5b7b81  release/kernels/late.sv-hosted.log
4ffc22af24aec6a7bb5f53688b202b3288b4f96951294e67caef07bd7ea31348  release/kernels/ldpar.by_instr.json.gz
79a7bcea5ce04f3ac0d6f559816a6b7cb5fef2f3b4abb2c7ba982b8f63cf26c0  release/kernels/ldpar.by_unit.json.gz
16cd72c4936d1ee0b6871f39c98c68faafb2a105f5431ecc6de4d2c23ca41810  release/kernels/ldpar.ccvtrace
0841087d076f2a723b72512674314ff0eb8b3d71fe642b0b4b23f073b79133d9  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
4f4606f165b1e36c0121e7f50b21010516c5c10c93baf835eb69fcf7224a1e0f  release/kernels/ldpar.sv-hosted.log
5f0a191b6888cb8436846b8efc59bbb03540ed9ee491ff823c7cc6fbc300b271  release/kernels/lnorm1.by_instr.json.gz
0a98b8341c1df516ec1e7010499182fd7a4558442d74f3a1d2bcfdf2a06c2533  release/kernels/lnorm1.by_unit.json.gz
10b8fa1bedc18f2f12886e6b3ed487d1d432758a8b7b9da46a51f9b71546a10b  release/kernels/lnorm1.ccvtrace.gz
6fde82e08cc6375b905d46cdff8db28cd5974bde02685f976d31a70a204af410  release/kernels/lnorm1.log
a8d85811af988a1b9fc00db1517300af3d93ec8e589e403d3b9113fa9e0ffc86  release/kernels/lnorm1.oracle.jsonl
5cd0df1af4ec1015f4db163acdf26c0c647338faf7d03c16b627cfa7cb6b08cf  release/kernels/lnorm1.sv-hosted.log
268e7158c392130eb6ecad443812027df7a20f969ac637da037c422ec3f7698a  release/kernels/localsp.by_instr.json.gz
ce452d483fdefdc4db6dbfca364ae5740db89129591f87375f02278464d48b4e  release/kernels/localsp.by_unit.json.gz
f7980e83cc0b710b2ab7b081357f320f1a7c7c6fade8dc4eaa026969a9a379b1  release/kernels/localsp.ccvtrace
2d10704f826cd7ea058853948d935f5b572bc157f038bcbbed56e8c6ca7ecb73  release/kernels/localsp.log
55e3c9f36e7f7d38c0ddd38903aff4bb4509ae862015c592e6b937ea258042ca  release/kernels/localsp.oracle.jsonl
072fb56542b564fcf10e27f75416668a2f753620226117643a4458a9b5648fab  release/kernels/localsp.sv-hosted.log
5649be5c8a8c5ae5c75a4e9b924dc2b99ad219bc3257a050bb43332260fc7bd2  release/kernels/loop.by_instr.json.gz
d567b1309d13cf9ab337c0b7cbac6d338cbe0a92f6c875cd31c37d4a3172349b  release/kernels/loop.by_unit.json.gz
74b7b0eea0c74e7f1394415145b60ef3af709dc74432ea5db50fa3190c0b6ac4  release/kernels/loop.ccvtrace.gz
c6bcee286bf7c0d85e684cf150ed9ef480f098c6c3ac54c19094e14f76eb3978  release/kernels/loop.log
03ce5920c06c93e93516d8e53c3f7169f14e3593de204eacceffc0b8a3e32016  release/kernels/loop.oracle.jsonl
a3f8a7758e9c988ad113af746c3f5609a74ead06cd8b4f08310695583fac2056  release/kernels/loop.sv-hosted.log
e5fed471762a54f59e1e177d4cc2ad89e2ce693a484147bc9c088bbda36bfd18  release/kernels/merge.by_instr.json.gz
11a7c0c806361bdc51fef0262d308faba8e7e69cc4473b183ed79149c92f0b02  release/kernels/merge.by_unit.json.gz
e33e8bcbedbe72d282d357cd854cf5aeee9e95dd68cc8fc67002d54c08da021d  release/kernels/merge.ccvtrace
2d9eaac223df836d0eb35ac22da8fe5996780c5f99ebc16a7f836b9edc2262cb  release/kernels/merge.log
f96d28815f8756b1f5a45ded53e6170883d2dfa10f9eef0d14b8050b1318164a  release/kernels/merge.oracle.jsonl
729f0c59bc9e39f66dc6b78dd91283b086a94229dfccc05ae36b92eb4cb2e912  release/kernels/merge.sv-hosted.log
bc722086cc349b374313db168dc66553f349cf09dc9857c5c33838166620a803  release/kernels/missrun.by_instr.json.gz
49461d252bd4789b2619608f631a6a3f6b2b59c1d4f1e41cd5b5f600a889a1d7  release/kernels/missrun.by_unit.json.gz
d409a52e390cb0dc7b68ea23ae11771d06fbdab666f7ee485e98f2be058ca9d2  release/kernels/missrun.ccvtrace
98054f4e21f54b808323abf793c1eecb3fe1125616dbfc0efc91b6a835257fa9  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
dedae680c10c10a85e6c86f1a6230e242a3de62f0856e301d265671b09f74581  release/kernels/missrun.sv-hosted.log
25e710a890b9456833e29f56c1a941306c61c36a311d99a29a3bdb80c05eb6cf  release/kernels/mload.by_instr.json.gz
aad4928a66192d7595358b1113dc601037d0ea558b5a638495ae1daf6f947665  release/kernels/mload.by_unit.json.gz
9af58902ed53ebcf6a70eb19ce109dd73072b971579898a196dfea9367ffd937  release/kernels/mload.ccvtrace
c9e3927f948bb93c36373efb50dd703c00476d95a626b370ff4a31ddabdd62b7  release/kernels/mload.log
8000e477b9a95dfb9f0af964e8346acb9d36f1358fd06ffc4ff7cf599d2b8868  release/kernels/mload.oracle.jsonl
29fb81aa3d708f0410de02360ecd6d4e1423b87253fb81e1ff27d1a15b3a83e6  release/kernels/mload.sv-hosted.log
0c4035397b1239349a766fb60d637fa49a646ef23dfe0a6ae1238afbc57aa96c  release/kernels/mlp.by_instr.json.gz
bd66c401a1610f715a5ea0c4692b61be7a5ce59befa123c12d8c7151b4b1da33  release/kernels/mlp.by_unit.json.gz
2f44f8bfe7e351ef5433a48b89c24846ecc657f34b88fbaac0262c8dab8b4bab  release/kernels/mlp.ccvtrace
fb3069c0eec6e94b220be214aa0062329351455bef61ba05ba3467a3305c20b7  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
172e6eabc699430e72a149b44f5f74326c68d28da329ff6676b9083037ffcc6a  release/kernels/mlp.sv-hosted.log
ce9c8d2a621abc7849f69e06957dc23ccccf3d30add0d025061e13aba91f6afc  release/kernels/mwmiss.by_instr.json.gz
15fcf28b044e9380cf23bc05abd633d1ca4263cf95e61fb2670728c14de46937  release/kernels/mwmiss.by_unit.json.gz
52b671bc46a713fe5e06501f7c74f0ecd9f6798628ce45a1f75bb4bc952d7636  release/kernels/mwmiss.ccvtrace.gz
7b35befe02d7a132c3d122634cba5568a4bb91efdbf594839e61ee98ef3ba2d4  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
f67bea3beda023353c80745a662a31a8394c4037723637d0dda9804cca673f86  release/kernels/mwmiss.sv-hosted.log
95dd6d6031295bce7c0cd625988f8d8cde80b4467c54a2189cd8dc8c2b482a35  release/kernels/narrowadd.by_instr.json.gz
91ecba485432a553b0c7641d5203df4c83214e04754adda046b3486a1d433d1d  release/kernels/narrowadd.by_unit.json.gz
26fbdc56511c6c08d54325d42b147fd9138809fa46b420d9b48a78a4542b0e7e  release/kernels/narrowadd.ccvtrace
a6ecc2ac9479b2ca9d268b5dacaab0396b6ce7dedd4a6bc301ee9c0ed3aa61da  release/kernels/narrowadd.log
40a2cf629853dd404bb06b4a07e35abde3d12efc13f26ffe28f923daf2994574  release/kernels/narrowadd.oracle.jsonl
9fe786fa13cdba248116b7fe868f42737f409111449828a76dc6a1b2dc81dd06  release/kernels/narrowadd.sv-hosted.log
fbac5136ae3aee0be135023505c5aa735bdb660cc361d01fe2537508570e0dfe  release/kernels/pgcross.by_instr.json.gz
fe20d39f001c93f44150d8053d2716c069628681a827a5b3e8b2e9ab353f1df3  release/kernels/pgcross.by_unit.json.gz
e99cfd40592010a7058b0a61d665a6a50cc11c2a16b773cc5c5b0fb37d5f9cf0  release/kernels/pgcross.ccvtrace
bea20a9648f763fb81bc1c88a81886e10ed8850f6722c732f934b4d56870018f  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
fad6756d6f13fd6abbfdfe91bacae3633d00559c9d11f20f9d5fae601f887c65  release/kernels/pgcross.sv-hosted.log
c77588115dabb9eec53a4787e03d94cfa92a5bc56f9eabc70eb1271c3440527b  release/kernels/pguard.by_instr.json.gz
277080f6c1781a414c8e941598ea3cad97159de49f3bb35225a647e43855ab06  release/kernels/pguard.by_unit.json.gz
64e172864525bdf40f36622316dab32470ed64de67ae1c6963743805341518e7  release/kernels/pguard.ccvtrace
67d7cc2f820fc2c1e4a88eb88bd8f8a2606b3336ca22be9b9c7c62110af02b51  release/kernels/pguard.log
690e56f1cb8d97cbf67124b7dff3ad0a90cb8981814cd1709cf0cd0e035b3bd9  release/kernels/pguard.oracle.jsonl
7e6a450d91ea01d0763b9ab19089cd04c967407eebe62375b88531006305580d  release/kernels/pguard.sv-hosted.log
4e78017f88ae69d02b2c2ffe1e8e5c414ce9e1999350ce0627cdfb5e4d916d08  release/kernels/plog.by_instr.json.gz
6c0b4905b7a89b668cd3cb7ea2e041c8dc44aaa4e24432bb70681bf606c368a7  release/kernels/plog.by_unit.json.gz
c9386c501ef78c2bb932d1376a16bb3945eb69e4a4942591e585cfcefcb444c2  release/kernels/plog.ccvtrace
478ab1cac5bcffc56f9f309daf5e8e763a895916cca1f8f1ef59d627e6ac1973  release/kernels/plog.log
0c99915e2da60f4670da00504a6371d7d17701d4431e733a3ff8fa98a2030d6a  release/kernels/plog.oracle.jsonl
5d6fe29881d2cd1263c0cc648c262059d37e2f0b33ec62499cae2053821197a0  release/kernels/plog.sv-hosted.log
71658376314bee7f9c7d35c2954c2e42bde7c4da320512ad7300b78cf2578078  release/kernels/pmovdiv.by_instr.json.gz
aac66c29eb3648748c00a104d3fb0b1d9344eddc05c36dcd2fb140c9ba995f10  release/kernels/pmovdiv.by_unit.json.gz
27aa5e1bcbce2dc0dd21fee75c1319d1475e577176adb263fda3c674ced21935  release/kernels/pmovdiv.ccvtrace
5774a86f1175086413f91b5deab1422f6baad40f4a1eb427aed05b3c06f5d432  release/kernels/pmovdiv.log
7bc646cff6166a51bdce03d7c1b7209e871f0a91d743083a9b910a80bcd0b33f  release/kernels/pmovdiv.oracle.jsonl
0de848c225081f2ca9c670e68999ee85d353cb36209f59f92a4e8ede4cfd3e73  release/kernels/pmovdiv.sv-hosted.log
723742e5d8c9a22e509f509eec10bb47651b523d028c86b30b444d1b356cbb6b  release/kernels/predkill.by_instr.json.gz
83211583200241967473b9924b84810937c5788ed5d0856ca8c5eeef9d578715  release/kernels/predkill.by_unit.json.gz
2a29987a6be0f535d07af3cf8b81b2b75ded0c6124ff33315b744554a4717977  release/kernels/predkill.ccvtrace
e78d0b19f6ab4ee7656a0036e0444e2d8d34ed5dd308b92b37a621cc5ca86d02  release/kernels/predkill.log
c7e0520a05c39e38fa15182cb9dce2cb4e69fa6f6ddc5114c55ecf481bfc8afb  release/kernels/predkill.oracle.jsonl
735c93cffd11548221026cd7b87af1faecf3c1a7f59d211743f2d0336d8acad6  release/kernels/predkill.sv-hosted.log
2d6413fd2cf4df63101e50837bfc8d1d9c09a1c31c689f836abaf6bdfdaabdc9  release/kernels/predlane.by_instr.json.gz
74bc218cf255933675b1812d01329b4e9c8c7ffbb256b1167468df664f821e88  release/kernels/predlane.by_unit.json.gz
6917cd1f199c35b02a5edec1e086465e4c845d9ebd73b329553beb80d6a00d66  release/kernels/predlane.ccvtrace
42a8f56dfb9fa1b91b66b8c3dc34c47108d3a52e5de50a034c613793193db9bf  release/kernels/predlane.log
c45f4177b9e84fc8a6e36b13534a0c7636eb30a3f8531847100ce5e23bf404b1  release/kernels/predlane.oracle.jsonl
4ecc0ebfedb0807ab154d30b4c16f5d83c9bf4371ffe74af00845ab037ef489f  release/kernels/predlane.sv-hosted.log
c13e21a88005e2b653bf84dc4c051e32e9a2b6c07531e6dac25cee9d4f965502  release/kernels/predmerge.by_instr.json.gz
29a0b0a7e227e4580d8fd07e9af1a108719c7226f1b07316f4ff3b322004cb1d  release/kernels/predmerge.by_unit.json.gz
2173b22dc0bffb9d1fbaece17cdcdf248be2863c9f186e1952ddf54501170c4b  release/kernels/predmerge.ccvtrace
24cb434b7efc303cedc7f9d5397576cfeefc1869535d7408f9ffd94d2d6bda86  release/kernels/predmerge.log
6c737c49434bcd08e3e0814c8b1dbf15c586ae74f7929ba3148ddcee2c62c845  release/kernels/predmerge.oracle.jsonl
b77298875241571c274a7aa3fe061d444199475b3ba72f66dbcb84622e64dc53  release/kernels/predmerge.sv-hosted.log
b0a465f933fe2ddd553ff249b6cda1d20508f077b3bcbc82cfda812b75b23776  release/kernels/predspill.by_instr.json.gz
6448b11a344dc50491a2a95525fe755d68ed9574687aaf55a9433b069080682a  release/kernels/predspill.by_unit.json.gz
ebebe8541c7bea730fa3956cd8a98a252a8515a4776b3b5a0f0c692bad231a5c  release/kernels/predspill.ccvtrace
59da5f5b91227769a53b43380fd65f32f65bb38f051ed1918c995d1b56d8b775  release/kernels/predspill.log
b7c84c6478117ffa0f06da0e6ad1e4628e2683426a7911080810e78e06a5242e  release/kernels/predspill.oracle.jsonl
83b4a3f5f1bbb0269de9a37db922543f7da187f002911f025377831535f1e24f  release/kernels/predspill.sv-hosted.log
b7a36259c999b4d8ecaef6656b8019f14ed190915f5af2deffd96c3b840aa696  release/kernels/predswap.by_instr.json.gz
9515c669b2b5ea3283ffbf8fcfb6dc6bdb628edbb894d9b457598ee308e799dc  release/kernels/predswap.by_unit.json.gz
4a9d0a7fbdafb84c88571b13b264e599d3f78cfeebc977e2530833d4c524b589  release/kernels/predswap.ccvtrace.gz
d58069e080f153d9c7dd28215a5080fc35489b94afed613423fd8b92ad95bd9b  release/kernels/predswap.log
a6d4f7ed517553816d889c7c9eeb6bcfd1f6c973fbf682ecb69f3c2de619f7bb  release/kernels/predswap.oracle.jsonl
8c1ead5bccce6eaa4f516ec2956e14e94d22415df381ecc3de9d044398371dd0  release/kernels/predswap.sv-hosted.log
c4d8f04ddbfc80239e7c16688756aca10b41b5115f2ba9090f44829632550845  release/kernels/privwin.by_instr.json.gz
b0d5805d1fdc0c681cbb668ecaeb5a18b4be02bb4e5d12d481c7850c638aec36  release/kernels/privwin.by_unit.json.gz
f84a2319191a063a945dcfbab8221083c32b4abd260b2b3f5c52b5523c4534d6  release/kernels/privwin.ccvtrace.gz
f8d6039ccb8183d9b894ede9f0c899d3c3b67da07f42463d6b6ae93536479c63  release/kernels/privwin.log
861f686fc4480363472908d679d8815e8c957d768e7ab32c826930527b0fb7a8  release/kernels/privwin.oracle.jsonl
576c40a13afff0f5509940911059c477c51a8297e82509762088181dad32c56a  release/kernels/privwin.sv-hosted.log
8c539a85d9a24823c29bddd6ffc558c9327cb6bf67fd3a9b2da93d1a4badc162  release/kernels/provswap.by_instr.json.gz
5ccdd8b147534cca014a449a0a31b126735879fc4897064c9ac7764b7ee7ebae  release/kernels/provswap.by_unit.json.gz
b9410754fdc3ed8c8df3b6625e8fe38908dd2851966c611faf7598a19b00ddcb  release/kernels/provswap.ccvtrace.gz
fafbcb30872556ed623a717b70655a38711759ceb7ab08c205d0edf1500ff2ca  release/kernels/provswap.log
c9c32a793d54cc7401477f582487f7e8b345b2669a75337b8d6327120d98e5dc  release/kernels/provswap.oracle.jsonl
d4feb7319e784189be28b3627c14af20514bd66fc23515a599a4fa24b149058a  release/kernels/provswap.sv-hosted.log
0467712d1958075370cae8cb5dd0769676f55deff03fe15a54c39d9c40c01913  release/kernels/retmiss.by_instr.json.gz
6217f6f216af8fd728aab242bc063cea29c757fc5f77fd6ffa79904d8e7536a5  release/kernels/retmiss.by_unit.json.gz
9b37cbf44cc22fd3a61c83b6eee3d689db4dade8155e381edbf71d152e599669  release/kernels/retmiss.ccvtrace
4b988031ab91cf9c181fd0b9b2f555a9de7cab92e685f18fea0cb4678deab371  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
1a42cf9adc2636c09c46cfb7891e182a15db207474258dcad13c0209f0c2a7c2  release/kernels/retmiss.sv-hosted.log
515d420780112f58cddecaa0eb888f69facd3ba9060fdb5a9274222cf5b7dae0  release/kernels/roconst.by_instr.json
510ee5ef05a56348ae95d305d28aa477a36856b6121cf39fe1056fc6bb496b7c  release/kernels/roconst.by_unit.json
e70af4843c46854aa941c2bb8758583ff1ea070b0bf3c7c571e328f7802d0d0d  release/kernels/roconst.ccvtrace
d710bd3409db1f2a51d2fdae5f6b483464c80644539ded4979a64f0582769ce0  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
8baeddf284f389e2a12d120a0148d31d966c089c1261500600bfecd87d218dca  release/kernels/roconst.sv-hosted.log
9c0df559708413f4cc9404761551ea8976b31939e2a060a794d918f84211ea6f  release/kernels/rogated.by_instr.json
2e350c873a272246e590538046cc25fc05f202b88e1f98e9e8b9e88d8652e110  release/kernels/rogated.by_unit.json.gz
ef35c939edb0612dcac81db8348efbd45ceb5e2f81b3d0fed52d90de6d1f7319  release/kernels/rogated.ccvtrace
a4a2f83ac9aa03448be79862ec96ae287788658486746e513dc4b3c436443650  release/kernels/rogated.log
7cd02bd4cceec5a044d6b4d6a80df1e68ed0ae71b0b2a953143636d5b809ea6c  release/kernels/rogated.oracle.jsonl
b5fdab377328904bc7ddf309f8c463032911cd76b4cb2d055d96740fe663d611  release/kernels/rogated.sv-hosted.log
6481c68040cd7f6de0842943a2ee3091d9ca00a4cb8f3e92b948073fcb771451  release/kernels/rokill.by_instr.json.gz
995679ecf4b6bed90ebd5a5b4bb681ddc25725f02433ce1cadeb43eae4e65502  release/kernels/rokill.by_unit.json.gz
5d2db181a04c8ac8a04a1471b73d6635fd717239089cb28068d4ca891d8fe821  release/kernels/rokill.ccvtrace
74ff647e9048575e8ee680875ebb1c9427cc56f56322f5a20c2f3b67554dd98b  release/kernels/rokill.log
94efcef96af469a512d346ce61623980fe86383188eaebd55120f716db596f14  release/kernels/rokill.oracle.jsonl
f97f31847df88e7172dbcb5d58bc2492765c87e714fa37fe91ecbd7d443b4911  release/kernels/rokill.sv-hosted.log
07c71265bacdec8a9e2e8b7df847e57a158cc298baa824f97efaf325a0c59762  release/kernels/rokilllane.by_instr.json.gz
2740536de3a1758e2090fced2700259bbb6dab13837bcc183747330f9ec7a844  release/kernels/rokilllane.by_unit.json.gz
e66459fabf64f23c5d6b2820f064983ca429aa3a6249e6f2d3683070ab124c20  release/kernels/rokilllane.ccvtrace.gz
c6db4390480e7aa8d7c2e59ddd2a03203cfd51089468b700eca41db6b08ef239  release/kernels/rokilllane.log
f5ca6e666eff2f44894df74a291b43b3c0e7be0a63a47d795fdefd7b22016f45  release/kernels/rokilllane.oracle.jsonl
75c44019edc308553accd943ceec29c235cd19d63ddc4b91df103cb88e4f8093  release/kernels/rokilllane.sv-hosted.log
3164ddfe5e80c74eca2f60c94770958f95ad7b1aa623194dbfed06f9ad06fb25  release/kernels/rolaunch.by_instr.json
f48824a6044579e22fe5adf8cfee321ab6d0cef1f0af1d72af41ccefe630b2b4  release/kernels/rolaunch.by_unit.json
019f9e5e41cf3fc72a09d90f9f170714fc2c564ce42ab00c3dfeb80f4e71567d  release/kernels/rolaunch.ccvtrace
dba5150cdc8e10073870ee580c906f2aeafd061afc911f1079fb54dfbd3e88fd  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
c3d5256d3d5ec5ac87e2760c273c213e5c72b2a24247d811c4f92c25ae4d4ceb  release/kernels/rolaunch.sv-hosted.log
515d420780112f58cddecaa0eb888f69facd3ba9060fdb5a9274222cf5b7dae0  release/kernels/rolimit.by_instr.json
ae906cf8c285ae275f1e596ce1f3006fa0f5b43f5cd2ede527554b882c05e915  release/kernels/rolimit.by_unit.json
374136578aa463cd1bd46ec8ab63286a68c2802968b94c859b51d6d1e4404b84  release/kernels/rolimit.ccvtrace
a2f117fbdd76d1837ac177dec99211d87daa783de8e0643df41adfebd66f2ee8  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
abb25edbc2b81b8f0a76693d66f0ebc93d0a5e1fd9658e2d2fe0cb1d375e8691  release/kernels/rolimit.sv-hosted.log
5e110f0799767ec25d732c8af24afb91b5409bea1c35ad4e41ca05213b02b3d7  release/kernels/roload.by_instr.json.gz
d8901f63df5b9d92a9a5be0af123f4151ecf2192fd28a13a73d3b363715e6020  release/kernels/roload.by_unit.json.gz
e4c4a8739beb3992f58eef3867dcea9b2c6412e6b03de5415f540ef19aff9900  release/kernels/roload.ccvtrace
027eb07198b480e2960677304e96fecd2a087f83dab4380419d858b118136bd3  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
19108e92d098cc6036b8fdf6eecff5b2593eeb458e9336dd7b348825393fdad6  release/kernels/roload.sv-hosted.log
b5c1385fbffe5937da91e8c825d704f91393f3a85dd8c783635fe25a57dfadee  release/kernels/rope.by_instr.json.gz
b6313762886a392b0d41b07a87360bbaa23d1cffd2f4e78afb5ad5721834a0d2  release/kernels/rope.by_unit.json.gz
cb6ddb277badce19262d7bf00ae37334c73718611131b25deb147027fe1e7e60  release/kernels/rope.ccvtrace.gz
2d5808cb0f4bda4d812c5c445f5da192b88f20445e88c5f18bb50db6f9afbf00  release/kernels/rope.log
d55f9efae392dc8877c102c01c0810e7654b666b6ede386328108164c6cf88f3  release/kernels/rope.oracle.jsonl
f399b99ebcac5d4fb72232dcf6d38a78973b64e53124ba91e7d3b27116be3f47  release/kernels/rope.sv-hosted.log
9337b386921bafa658915348c06ddf182b19dc5f77cf177b742b25e92f5d4a84  release/kernels/ropediv.by_instr.json.gz
f4b447f1b2020828f5f97b3a12615a240cd03abc9a15da2f1a64f7ffb868851f  release/kernels/ropediv.by_unit.json.gz
a04733564605d443d32f411ced4a26317a437c21d8411e86cba7a0fa4bbd8d76  release/kernels/ropediv.ccvtrace.gz
55ab5cd50577905db21a219625ed9b58bb2711d591610606854bac1b1d23a96b  release/kernels/ropediv.log
10c0ec6ec18b7b44638c790033109198c079d07c1537bf193353ccedd00a920f  release/kernels/ropediv.oracle.jsonl
109f0c776fe6f98876aba0b053621eb43b2ec9c7fa639b119e19bab2fd086b23  release/kernels/ropediv.sv-hosted.log
c8c29c396165e0a1fe025402b3075e45408b9d034f73cad02ffd8f8cfbf90798  release/kernels/sel.by_instr.json.gz
ecad9406bc2eabadcb7ee78841224cc93294c98c4482094475d5bba4565c34e9  release/kernels/sel.by_unit.json.gz
c1e353e49f1dea2405810d03c2a210af817bdfad44948c2027291fb31b2b6977  release/kernels/sel.ccvtrace
0b3c48296ca9b182b8b39f762867e84c73eaf6474f56c1ba0d1f8ba95ecd7ec9  release/kernels/sel.log
87f6a81e8afa004c8039bf2f61c90176fcf29ab29bb17ac44aa016a5cc8438fe  release/kernels/sel.oracle.jsonl
fa8bdfc32547841fbb86c328c4486022128883701d7e0a8d12b827c053c8e406  release/kernels/sel.sv-hosted.log
1fec6b5e4fd2a0cecc58f211f3869640bbf73c5e868230b01d6e90c81f372f74  release/kernels/sized.by_instr.json.gz
31efb0bf40d46349ecea9e3999a22bd21a00124cc2d96d5931bbad4658e010f4  release/kernels/sized.by_unit.json.gz
c00f47500627fee633e51b453a6ac74008261553cc7a8c93ffdde2f0245f2518  release/kernels/sized.ccvtrace
972d6aac9fb4f2b85bed22e2a77a81c0f71e19995d3dcaea7bb3380f42362f2a  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
aea080db9abb2a0fec6890a619dcd0e4cc8cfcf6fe9ec11ad7c229c9fce6c1d0  release/kernels/sized.sv-hosted.log
5c7b2114339990ced5791c44a1870a03f267baae4cb611a105ca725217725ccd  release/kernels/slotform.by_instr.json.gz
b18df34e9f44464cd30b765f4c9b0e33ffea195013f0908ff19edb92888fb5ad  release/kernels/slotform.by_unit.json.gz
1ce8c44e3bc5a07a467cea4f6408a24fef089bc873f86b3ed566ef84deb0c314  release/kernels/slotform.ccvtrace
246a42ebfce3778bd744c675c4000ef22382793efe89c4276eb0db48c906b0e3  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
af9074cd5a0dab31eaad699936177e5197c5ee797f183a148d52f385334138f6  release/kernels/slotform.sv-hosted.log
6b27ecdda11005c255251c8e44ece0a2593a64fca1dd9a971e12308f794beb3f  release/kernels/spinwait.by_instr.json.gz
1acb4dd16ff4fdc66b00a29cd4c6dbcbbac6a24285c97f745e79ffed199ab06e  release/kernels/spinwait.by_unit.json.gz
159e3c1404a71b691068a8f29e81d6360c187850ba5088879fda55533f8af6fe  release/kernels/spinwait.ccvtrace.gz
94bb640edea6633cf041317b42edbca75cad4d4f06bf38b50e38912d41f53ab2  release/kernels/spinwait.log
868920637236c878b33779bd450439466fc3626996a3164573dc11d437d5c709  release/kernels/spinwait.oracle.jsonl
2a89e7d16aabfc26a56c3b9adc974e80db9f77b0ba5a78bad079b87642fcf5c6  release/kernels/spinwait.sv-hosted.log
74a0a351673de279c7f4a29fc33eddac2d8b34295a4fc04a363ac58b94a70096  release/kernels/spmbank.by_instr.json.gz
ed7f8cd1697e791ea395a1ad35e20514f0c1aabb998578289765ec6bbee83088  release/kernels/spmbank.by_unit.json.gz
2c2e21df963be896f9b9d7aa0c63859370337e4aae51fd1b607d20e61eb8b0da  release/kernels/spmbank.ccvtrace
abd036d77577eac2e1bdddc3fbaf905d3bc3f280c9fe19c3ead83588652083b8  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
c5eb528e1eac82f656cc84b1278d8f5e0687ba70d3e09b8bd7aea82171eb28bb  release/kernels/spmbank.sv-hosted.log
27d06b6d27fa396533c67966a7f87644642178e7fee939ba72a9050a1e519c45  release/kernels/spmrmw.by_instr.json.gz
788f14ca8dfe38f2a4417496136030c18714cc19bdd9f73702d112d474b567e0  release/kernels/spmrmw.by_unit.json.gz
5cf88365b97aa6e6a9dff5fd7daabdbcd03bb501d4400acf24f4a01b67e07c43  release/kernels/spmrmw.ccvtrace
efa707dae6778758eb78f7a92e6e0911ad948a72a69e62c3cabf6e4223cf6bc1  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
acc80a3c2b4c524349423607f3184b2129a7dc2a25494e7ab94d69bec3fbce3e  release/kernels/spmrmw.sv-hosted.log
cb4e87e95da39538b972fcc58c6f250472a0ac49eeda2b372efb91de950ec0bf  release/kernels/srd.by_instr.json.gz
be7d1c3fb318128f270de09417c2d65779b17e3451c8513c4a89402682de2a8c  release/kernels/srd.by_unit.json.gz
677cbc684514266163cd809f64f96782e13053c4df01af2ea16830fd63f3ab4d  release/kernels/srd.ccvtrace
f4dd1d8f2ee88dfd33e6a33369d3909f5748f290c5b2487019d3d107cfad36e2  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
a3da9158250be843030dde038fe1cad9dd639895e0a64d8bcfbb6d3a25855c85  release/kernels/srd.sv-hosted.log
aeb1d19e58bfbd7ca9584e6a7cb493881da9b9f8e129c067012983235bc198b2  release/kernels/stall.by_instr.json.gz
04e626d5e50ffeb04ea4c9f8ea8b0c1ed86aa8776abecf98813853b63be4f607  release/kernels/stall.by_unit.json.gz
a123728ce973e5511cf9249a3ff7b7c4ad0e5119e7b2cec7cda41e4523e7ce36  release/kernels/stall.ccvtrace.gz
90207ab7d3365bd21f1419e75bf00aecf9258d2f49c4420490a0ec49f4fbef6e  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
d0283dd03af2fedd50f496bf91be9796854a132ee129a68de55bf9f0ae8a0b23  release/kernels/stall.sv-hosted.log
003b00334d67d0db50a13c762de94162c555215314eefce13de0b97bb695c543  release/kernels/stream.by_instr.json.gz
e1a3d4c3329622917ae5f175feaf021741cf0c67161763863e64b0907d0a4aff  release/kernels/stream.by_unit.json.gz
444548e320d6d4e9a076ba14ab621177adba8c8a5f4ef5e68c564e1c2d757b0b  release/kernels/stream.ccvtrace.gz
5b4f8be1b82e859a23f48a2b88cf4fec7efe41447ab5b37dbcb29f72c3d581bd  release/kernels/stream.log
889029a6efd1eb4fe5ba22a085974ff59107044c44255cc3de5c186597612098  release/kernels/stream.oracle.jsonl
41b55798a324824920ff5c59c5f8ee1f40c517b7c7591415c023fa5d10163c8f  release/kernels/stream.sv-hosted.log
8f055200021775b2b33c269e7468248250f45f0b3304dc9e28e8beea1065fc53  release/kernels/swap.by_instr.json.gz
7fe8609cc5902e462c657afe3140617ec743aa9746dd2900616fe7701d3da676  release/kernels/swap.by_unit.json.gz
01588c0c4e6ebfb48e421ef3adec52f23549d4fbc2ee28001e46c3edca281066  release/kernels/swap.ccvtrace.gz
d0d8408e2b8d782b709ae4c639c79c7e7741fac8dcbe13f7c9f7bb505138280b  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
6c83b6129ca9523915ead076bcd2a0546d36b3b6c02668b9f6343f949f9f9449  release/kernels/swap.sv-hosted.log
0c71b139c84024dfff3190a9a40cdf49f5b2383787d030ab56b8d13ab0963e7d  release/kernels/transp4.by_instr.json.gz
ecb8981a8a1c3a6ed2ff885ebb862bea7de7c564b4b8047a73e0e8ef6ff10a0d  release/kernels/transp4.by_unit.json.gz
a72a54f46ab464ff9da8f00ba65bce7d36e48bf270f21e97bd0a86ca34ae5f26  release/kernels/transp4.ccvtrace.gz
efeee2fc2237d903c6d1cd5f7a72c234c4450e8173039fa99bf90ac587b6f1d8  release/kernels/transp4.log
06396ace3ac19677fd39c700e408606e5bdbacb24997d663bbe8872e63dd74fc  release/kernels/transp4.oracle.jsonl
a450ac07839ceb0ef2b8a8d634a3e357695aad76d051ff52781636ebf64834de  release/kernels/transp4.sv-hosted.log
9953f0e451bc1dc6beb90edf44f6d6c4e644d9262075a8a0eb2259418ca627ab  release/kernels/unal.by_instr.json.gz
d42902275afdddca3f5f21e7aed741d20b8e6c7004cf9481a72cbca99d777e1e  release/kernels/unal.by_unit.json.gz
308079afe4d36e5798b87e802cab53051e71007a4bf10d5c19a9d89b2c4206eb  release/kernels/unal.ccvtrace
6a7f28fd90a364d378d6d30611b3497a54f591ff77d52b56aba8d8291dfbf752  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
fef5aa3312c6e37a06e677d9f2d075def6f80bd7ae2e3b95576870e0e5b5f904  release/kernels/unal.sv-hosted.log
3ea7856511a3b0fd1ece915a825c8d9fd257ac06d8ec2cb68f080c7ef41116e9  release/kernels/vadd.by_instr.json.gz
36fc341ebd88e58dbbe66576aba95fb8a0d8cdfe5a9124e5b057e01f5d12ec36  release/kernels/vadd.by_unit.json.gz
3cede521434ec6737539ee22eba98efc2913022412481ab17d7f40b33f74cf42  release/kernels/vadd.ccvtrace
11b04a4f87b1613c8b6175e9f7a7eee158c6995c85f0b08618b82e481afd2efb  release/kernels/vadd.log
0276b6d0611a4bbcdc004ab3987214aea138245bc7217504147331689a9c0880  release/kernels/vadd.oracle.jsonl
bb69fa0fcffc5e5ef682965b0120bc29e50f38034339eea4f5f96bb3dfd6e97b  release/kernels/vadd.sv-hosted.log
119da8e1655ae9143524b3bbd15bcf2f3be1e3d57a733de571335967e8d9fbbf  release/kernels/vadd4.by_instr.json.gz
bce0b4535f2562455f670d95c309563def882d3eb42628cd5c9fe1f91c8383e2  release/kernels/vadd4.by_unit.json.gz
f2c2edeaf35be3c1a64451632fe4f200975d8f12842d4f0e4a8b8ceca58e7fbe  release/kernels/vadd4.ccvtrace.gz
0f72670401c8317cdd282ad16cb4726a98c6bf98441246e7d83f409d17f2d266  release/kernels/vadd4.log
225aa18fc9f38aa9ad615aa11de254337d59fa705877553d873062c68366e0db  release/kernels/vadd4.oracle.jsonl
025ae87e7622221b1d084f62c8e3a3195c482697f41a6963310bb043949703bd  release/kernels/vadd4.sv-hosted.log
0f959563ffcfb99a422c76e70e9207e895034db6f0e71031b5a178e293e0f4f1  release/kernels/vadd6.by_instr.json.gz
fa662bb1c74160bdb4f76e819cd0b2709131d7480c4fe960d746131152524bdc  release/kernels/vadd6.by_unit.json.gz
70c86f4333315eee8248421eb41f95df8e99468a0eb3a5ec05edaf94ad58ffc0  release/kernels/vadd6.ccvtrace.gz
ccc48302c582ee8c04bd7181ee9d9d3edc4d361c53db86b73a18f4d110e1a80c  release/kernels/vadd6.log
10335385a8b6359c5e8310565561a4a5febfe318ef4ea0a6e537be2d372c54f4  release/kernels/vadd6.oracle.jsonl
fd17169c72783a8ba85ec7e9a17f27c9d725c88d222d83762ed07bb6062a30a0  release/kernels/vadd6.sv-hosted.log
c8ceffef0fab9ea7159856cfaff9da604456827e95420285710e98a12b9fb690  release/kernels/vaddslow.by_instr.json.gz
1a56dc024c1ce8069893803761767aa2ce45fa4e6b8c94e8f41ce4811f44a0ba  release/kernels/vaddslow.by_unit.json.gz
80ffb5bfa092cc83d04c19d617cb9a62cb9a7c0fc2b1ada681a21908f4d567e5  release/kernels/vaddslow.ccvtrace
014b01113b1733cfbb212227f0206bebf5a9882f372d3e1291a136bb7e091a99  release/kernels/vaddslow.log
e9e6218e8b8450e9f9ff6b39d659c994a1e51c527a0c5bd10d18b5658ae0e344  release/kernels/vaddslow.oracle.jsonl
9d6a154cbf7ea749bafba1fc0ad2d3f816434e6f654b3accd9f224c72e6d0169  release/kernels/vaddslow.sv-hosted.log
d4831eba4df846938e3f66ab5e6dc656313a3289aa0d0d60f072da5a6f79bea5  release/kernels/waypred.by_instr.json.gz
7ab302113d2780c632f678d9458b9af1668ad2a97d358480338fb8b981e333f9  release/kernels/waypred.by_unit.json.gz
5f77752096e2dcc903f2be1a841912ebc3fd3117ec67d3c38f8ea0e597bbc1c8  release/kernels/waypred.ccvtrace
73729ba94d65ce5dbdd0c410f8ba19741a4b5150b2a876d1fd11b3b204944636  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
758ab2e612ca14393e5171978ecac92041f156710263217d2aaece847bbd0e60  release/kernels/waypred.sv-hosted.log
7398c82e9c534165e65687aceb2a54333dff9c3d753099e7f6279e62edda3aab  release/verify.log
692e1dfa6d6d734c6a09e89cd0ddf512135aa1a8b07c26617faf360b865e49e3  release/wiring.txt
```
