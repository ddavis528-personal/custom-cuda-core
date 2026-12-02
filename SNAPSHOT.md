# Snapshot snapshot-2026-12-02-e172a5b

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ti-rau1` at `e172a5bd7e557a655a3005695a2b0f6e9ae56f09`, and this branch is rebuilt from source by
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
| Source | `ti-rau1` @ `e172a5bd7e557a655a3005695a2b0f6e9ae56f09` |
| Built | 2026-12-02 (UTC) |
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
0fdadb74eeed9008a20b49f98c5376761a4c0f694ddfe43129545932edd082b5  release/kernels/addrhigh.by_instr.json.gz
fb1c19003773596ed4fd49bd6284a707f5336e82ec5293db7f1d6950512447ad  release/kernels/addrhigh.by_unit.json.gz
9181ff8f1dd22046f25fd39a23b429e024b7a9e0a72b795cacc44031fc439370  release/kernels/addrhigh.ccvtrace
95d2682ed2a92d2a287dbdfbff196df306c18ade8a082cd1f53244a118fb0f79  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
3f1d66f4cd9f0ae4f53e18f931f61ca066592b81ebf0a17b0438595e8ada1617  release/kernels/addrhigh.sv-hosted.log
709046b9c053cc974ed05cd6bceceea48589366efe6e64d276104ceca035c444  release/kernels/addrlimit.by_instr.json
0150bd8da4e9a7f91657fe6d64ec47e424ee75804137b17b817fcc08d6ecfc9c  release/kernels/addrlimit.by_unit.json
23f44087209e9a164fc8fbe9c598be1c7a5eb1807cfed177067d9c7dfaa78d62  release/kernels/addrlimit.ccvtrace
8d96df8113c95d9f03d637a5640e10b695074ce299d5a8e2d22dbb1bd22b3a08  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
9a067631dc3dd7913473653aaa2e5bb0ba32b97770f05b45d2c4c5e116e0e0a7  release/kernels/addrlimit.sv-hosted.log
649e676e040a8d1a45fd80869a16d96488d5cf2151316d95d26d7c1225b73f9f  release/kernels/addrneg.by_instr.json
d5e24b9479d7faedef34e72860cf76b022c9f3810b11427f950a25380be210bf  release/kernels/addrneg.by_unit.json
9147be3d417393e3f05e09f7a89311061a0647a731d06492d85b017549c63b2a  release/kernels/addrneg.ccvtrace
a64d463d3775c643f7c54e91d32117063a4733a6aead87dbed62c6d9fd0d9d28  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
19f4b8f0398e4e6ddc74b09d69ba2633aee2aacd7c45098468f3ca286d90a3a1  release/kernels/addrneg.sv-hosted.log
b8cba59c9c8d88024d2acab8e8fdffe1fdcda0adb32956763c9a5293035444bc  release/kernels/atom.by_instr.json.gz
0a8478314cdd77a41e438298cf8477f3e281a5a2d984872e81b1398fd4c71081  release/kernels/atom.by_unit.json.gz
84d90a4fd1b047c52f8ed64417f58651656e084bd099cec572679b78aa747792  release/kernels/atom.ccvtrace.gz
fa5e1df57582690de1c41693a81e33d24eee42c86ed5d4ce9bed77dc5b9e2a75  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
7dd7d5735a1183a57c7d57a4d9224588d50ff3b530c9452b10e4656afe5764e3  release/kernels/atom.sv-hosted.log
407b9acee8787eb0b421de1018347ad9c8cde3ec47f90b80b967ead2344751b4  release/kernels/atomf.by_instr.json.gz
434b13160f70a0fb93b49315152d4e1e3cfcc2871a3ccf6ce5cd00a70190721c  release/kernels/atomf.by_unit.json.gz
82ff90985e775964a9ba0ddb2e92f787d5d50a275e19d8977e3a0fd4fc80a9b0  release/kernels/atomf.ccvtrace.gz
0f8727dec68baa14aff0e3a3aa9b581a473d71d78882cb4c55711bfa9aa1f03b  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
aa7299c88b980000a938a2c7a46f6b073d92645fd0c54434888f69074ec8a11d  release/kernels/atomf.sv-hosted.log
3970d68dd13dd9ad9ff9d6f1df9797e37a7ce8d509e2054eb05224079c66252c  release/kernels/atomkill.by_instr.json.gz
36225a54e00de2fa477e2db2b115cdb3fda533cbd5b2df8aae5a8a76d7a40822  release/kernels/atomkill.by_unit.json.gz
7f9dd94f9000bad8818d18370757fe732494e89b15adfe60dd317ba273a69c3f  release/kernels/atomkill.ccvtrace.gz
d5c941725059e87f370f1fbf67d00c5b23c4cd5ad9dc77b2bef41adad1511650  release/kernels/atomkill.log
af49c708be9f10b75777674a665ac2bbc0e60939fc65ac2cb25ccddd030125e2  release/kernels/atomkill.oracle.jsonl
75b4c41b04a60ae6efc0c387df14510481c62a368e7ad5245bd3397a3f3df882  release/kernels/atomkill.sv-hosted.log
8cfb94e208955eeccc99c615289a4ec7970abf3065aa61dfd45dc25619bf7e63  release/kernels/borrow.by_instr.json.gz
7cf81d550d36a1b1cd2905e58937f6c791b9818dbe4967b1749f15ab47a5f02d  release/kernels/borrow.by_unit.json.gz
248beb5c81ca1cb4f073c2e3c578107acb5dab47e746d48c48926fcf5f272c37  release/kernels/borrow.ccvtrace
7bbae416d6ae81297240a3299a3541d8b28acbc69bdc1095e816f3f2868dc09a  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
02de3f1b77ae5b00c70060f30e05d6c7dd2cd73ede7682720dce0fb6af7b8dde  release/kernels/borrow.sv-hosted.log
1b7082d0ed992a9f97f7b69ef838e3514a880a2127c6e553879df699736dfbe0  release/kernels/brs.by_instr.json.gz
fd2ae34c541ab0c2a915ccf0070b513a2d29f712f5d07ff52349b2105d0c2aa6  release/kernels/brs.by_unit.json.gz
13fd1a5a9d6fd750c8ae1c39a18603ae4cb1dc10bccafb1fe7b178d80d8380ea  release/kernels/brs.ccvtrace
267bc98bd8a56937175086e4b64dd1b4af90746a0dabf47929c0a41b1a9dbd0c  release/kernels/brs.log
e3c1cb3379580cf1aae44e8ddc8e846ef6fd661a573cfe0a8d4444b18a14dc56  release/kernels/brs.oracle.jsonl
f1105dd17aa6b8b5b57c1206a76b7e3c75f7a967e47b02a550ac44db8f0eb1f0  release/kernels/brs.sv-hosted.log
2d99a074cba4c5b657c955494b81b47c0431c46025f81dfc21519c42a2704848  release/kernels/byp.by_instr.json.gz
cac1b7e760e19633767ed916dbf33fc8c87161c9ad63fb0a2a636a86ed30c511  release/kernels/byp.by_unit.json.gz
8fa3ddbf57f383dc71a9bef3a7d97d3acff11f309440c82781b210d62f5b8900  release/kernels/byp.ccvtrace
99255575f21c66da827ed800546fa1cb57f1d3e98377895845d98b23bf640148  release/kernels/byp.log
5a03dfa4f3603fef49f1e3639e74e34152ca3ca5ef8e41eb959f8323040fa2d5  release/kernels/byp.oracle.jsonl
eb95fa084ad1933391f36e8f5d1593bbc9b57b6783cefde771bc15ad71de2f8b  release/kernels/byp.sv-hosted.log
3043e57d252725b279b4ca3d612544103c4e169ba196dc6fee726a57c5365331  release/kernels/callret.by_instr.json.gz
da4190b97558913690f45f76618c0c6af8ef7613cce87719746e39dc6e2eee62  release/kernels/callret.by_unit.json.gz
e0ccb0f4ed109f94590d681f2550b1f206c795533b1d51f50d250efa6125b9c8  release/kernels/callret.ccvtrace
249457db28590306766236707dcd512eeb4097d6c142e33a6346bd799fb8c4fc  release/kernels/callret.log
9b1d1b50b527f732362f837250aa2f26dabf3e76e16a4794856ebd8f105635b8  release/kernels/callret.oracle.jsonl
666a861e904b31d903aebd2a5a2079af06ab458d00381fb572b6200b7269357a  release/kernels/callret.sv-hosted.log
8715c5ec0a34da1791bc42ab4e228a24dc623c0ac27e1fa4de324a70ecbb9d25  release/kernels/cas.by_instr.json.gz
8ab66fc9b69a3ab164504092617f77e0f8c71236791c9ed7e458899746a391a5  release/kernels/cas.by_unit.json.gz
0e5b64c334a9eddf8fea156fade420a5adfbdd255ef06533c8ea9e668b118bbf  release/kernels/cas.ccvtrace.gz
adcac1e1b40370815d0351a0c4d72afcd17a251212dcb634878d3e182a1d9480  release/kernels/cas.log
0ab31a9443336fe5d08e1a5fa5fcba3bc279b19022f7c5007908d39d8ef39536  release/kernels/cas.oracle.jsonl
248f72a85ffeefd8af6545f0c8e16dc1932bf0229e3fbf195fa4c7583920c576  release/kernels/cas.sv-hosted.log
53a2f0881b1e68920ff059a38b95c9bbf6f9c4ebff86648b685ea28768919026  release/kernels/chains.by_instr.json.gz
dab213818d63f1329e1def51b78483872fe17eec1db2802995e33fc7077b53e3  release/kernels/chains.by_unit.json.gz
1932d91213fe4ce3f23748a8bf7dd13500b017ea2c8cc3044859d83f895e2ad3  release/kernels/chains.ccvtrace
3546e64c378926e876446af0e4372fd679e00eb83ca3bacdd7282574c6564776  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
0cb5ef7e76416d093df2f63f2e63e20888f5b5bb824e89cfd72b11e1798b82af  release/kernels/chains.sv-hosted.log
c53e7f48ae31b28216f46eab3975f83abeadd989afa60210f70f358291b6b785  release/kernels/coll.by_instr.json.gz
1a1f288fd49c3dcaf11f9580dcbc1d4b4026a2fcbc2bdb77a98523579f5517a3  release/kernels/coll.by_unit.json.gz
90bdf086833e9e6ff7eb2b26656e630cd40e75eec5b47e040aafd1d2e914e46d  release/kernels/coll.ccvtrace
4beadac2b120b8c020fe9ea3e62f87507833c464104a80faf6e8f4d3b5583def  release/kernels/coll.log
dd718d23c88df5dc7d92b055d8542865aa0e029118486af127312a8a578cfcbc  release/kernels/coll.oracle.jsonl
b284837407964e6e4d3afcbdadf5fd46debd4e35c5b92da0cf0a92003c98a2ce  release/kernels/coll.sv-hosted.log
aa47270f742f1f0f99368042216ac32876f8bef08ae777d92aa98fa1e58676ea  release/kernels/div.by_instr.json.gz
e7f2782ac5927468671e76977838708f1d324db4b7dc8f1b8b696c9c260dd827  release/kernels/div.by_unit.json.gz
3c6b54d8b7a29d9ae49f5f7f3f8b33e1137c3c86e38e35d33cfb7db1b6539576  release/kernels/div.ccvtrace.gz
2c0f4d6f5522228c011e40bb339c73af7dc8c988ac56aed245b93cf9a2b255fd  release/kernels/div.log
71a567b85cf85622631490187563de9a5661099c78a590adff4ed0a0c3d24c16  release/kernels/div.oracle.jsonl
eb1bc395261a934da453569a8671d2fad070e5c309448167928ba8b10602511f  release/kernels/div.sv-hosted.log
2430b2743f6c592e9bee96250c878477d13fdcea90790d0c6587994026187819  release/kernels/divchw.by_instr.json.gz
c19699d82da0151a8211134f4e70f801a619f52286fcdcf029a0e633be3c2f26  release/kernels/divchw.by_unit.json.gz
6c0f199896fdd4335396eb65f94123d51fa13698042853093fa6ba643f24b06e  release/kernels/divchw.ccvtrace
af3bb58014f34875dd236ba4ebf716324647fda31c740599ae7073ee2825ba38  release/kernels/divchw.log
58a541797f7a2df0a1c7528ae6a3edec212db90c7d3eb20656806f38b5c10b3d  release/kernels/divchw.oracle.jsonl
45421dde80c2ca5675c8e947b05bc5b97d0ebd780f8f46fdecbe7bf78887cddb  release/kernels/divchw.sv-hosted.log
bcf0278654995616aabe11329f4e28949ebafe57ce7d28b5e68a03152f84dee9  release/kernels/divtail.by_instr.json.gz
742164c035f8e29dc196b5b4a8aa3d88572931904bcf1e9932ec85b280719d86  release/kernels/divtail.by_unit.json.gz
9a845feb5685993edf2edcf823c90f3d24c00dab4a299995ea49fcb609e17852  release/kernels/divtail.ccvtrace.gz
f1ce4bbc23379fae6bcbb681d9c53b4b8deba917a947979e8daaad1bfbe8d877  release/kernels/divtail.log
75f11a75c9b3b336e446140af4579f05b46c363a76b7aab3ec88154a07ba097d  release/kernels/divtail.oracle.jsonl
c54f1539ae23c8ad2de464d91b2c0b5c1fc0646765b29a3b7bb5007b62d61e05  release/kernels/divtail.sv-hosted.log
631eeff2c7a03dca151515673f106426e70ba9309d5833975510879527155507  release/kernels/divtail2.by_instr.json.gz
82544f03b7f637841e8126b6174f42a027bd584269420f0b1c8b65bdb18ca407  release/kernels/divtail2.by_unit.json.gz
502a59b27d44a9112cf204509da84288b3eefa43a9c6591d0833ec5f819aacff  release/kernels/divtail2.ccvtrace.gz
cc91d80c4929e44bc45ee467a5145c152bc1854ce2202cbe376ecfad93e4cc75  release/kernels/divtail2.log
b2db6b05eb6cf4a0a7677e31d0c6c2952d5cab49d353f0bb1883fe0b2a20ed14  release/kernels/divtail2.oracle.jsonl
cc11f4521471fbae1ffcad14213235619ab97a947fef2ec630e650cb442b5292  release/kernels/divtail2.sv-hosted.log
de2ce29962c05632172ee0075af581c36dad033caa5c2ccaf7d2dce29a2bce7e  release/kernels/fence.by_instr.json
6ddabd8cc89e26eb98428a9c7f3c7c427301daa31fa92220188f0b2ead469992  release/kernels/fence.by_unit.json.gz
8d45c43d35fe35b60f82618609e5bbac44651e46c89eafa2a939628d987095a8  release/kernels/fence.ccvtrace
14c167889327394ef24160deaf07eb6123dbe55b5e526263f6bb008bc6c7e746  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
0fdbaa7a5b13a828abfcb462ed9aacc5e43f6030d821314e1195bfdab4c79d0f  release/kernels/fence.sv-hosted.log
c21bb6de9d72699394464ceb959758a413266799c1d4c394a65656c900094125  release/kernels/gather.by_instr.json.gz
86d886fcc603212e82a7ad65d9fca41478143224d97f9a4262e3ab1b92024ab5  release/kernels/gather.by_unit.json.gz
0806df9ad2dd4ce798540413802e2c9dcdabe207181b5e548049b7fe7193cbc3  release/kernels/gather.ccvtrace
50799a4320f418e946521fca2be118dfd2491255010e240f35ee0bf9de0eab70  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
a1e1b2bb767d4d8fde82eb515fd076becf76855a1b367c0b7d4b55d7158c16ba  release/kernels/gather.sv-hosted.log
02367c2da52746ad3c3aacdd27af7c39c5722e7b6d49beaa61e898760465c9e3  release/kernels/hit.by_instr.json.gz
1afea5b21ef4a77d9e45aa603edcf8597bc6be2d6c09cff47019213f696df8f3  release/kernels/hit.by_unit.json.gz
7687fb85fdb0977c716fbefbff692bb62f78b98265b28fef346ba4a648fb0382  release/kernels/hit.ccvtrace
12e386b56e426f67f96eb396ef7472ae8eddeb3103e59e42ed59832493f2e169  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
647c630a01d99b3c5ceb15168d63a8e31aac91b04d4cff8fac869432cfccb1fb  release/kernels/hit.sv-hosted.log
b765046ea761f84a33d5e86465dcfff276f609df60dd880f433c0171f153a2e6  release/kernels/lanectx.by_instr.json.gz
a167b1bb3b08df4d47384a38fe536327063470c067d44b54848309b57f0bffb4  release/kernels/lanectx.by_unit.json.gz
b162ada7833818b7e08fe274277216732804d4b5d8563e6b252c3910bd0ad6e6  release/kernels/lanectx.ccvtrace
d0e79d11a82385da9a4f60eb9bf5ff9ad4dd7541f5b9a2ed48290363fb963ea3  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
5b8d7a6c99869117874e748e23aa9acf05c90795e1b125d824e3317986403618  release/kernels/lanectx.sv-hosted.log
a88415be4f3b9e6b06baee9916f2b663ce934d4f41da62c9da39036692b6d28a  release/kernels/lanectx2.by_instr.json.gz
4bf2e76a911f1d90fde046fe6dbee6144e97d57d866e80e01d5c363e0b22ab28  release/kernels/lanectx2.by_unit.json.gz
93f85b0e51aea7022e5263bed972fb4b57078e88abfd57af5bdf2528f6d0e0ce  release/kernels/lanectx2.ccvtrace
11a5c998dd97f22e16c738028c2b507ece94c767cab73160373e2e996172d6df  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
496248dcba82b21a618221a53f767a4edcbafc2e6d9355708ef3b8e11cb1d0c3  release/kernels/lanectx2.sv-hosted.log
8e3a5210f7cf6e894407f4b1ca0292240bebe85e34c074f1bfd3a0e1baeb3f97  release/kernels/late.by_instr.json.gz
467af7787e2fcd8639240109abf83601dc251f7eba522109a69c31b0e2621c66  release/kernels/late.by_unit.json.gz
05b3728448dddb4f915a0591e60ee81e28e72f0fcb3f98d4d6d956f55a801141  release/kernels/late.ccvtrace
85e82e38e403a5431933b8e208d603d5c0cb50c73bd157d3c78cc3242c2cea91  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
e2bdbc1288151c1d4ca23551e86dc7374767ca373024a53a10fa6a34d1a885cb  release/kernels/late.sv-hosted.log
a5a696535ca8544ac4bde664263959469e3728fc1402db3c954aa03fab556757  release/kernels/ldpar.by_instr.json.gz
67b30261d0e9cd720c8527cbc25ab74ee3b6ff2e7330b768a7b17b00278345c1  release/kernels/ldpar.by_unit.json.gz
16cd72c4936d1ee0b6871f39c98c68faafb2a105f5431ecc6de4d2c23ca41810  release/kernels/ldpar.ccvtrace
90382c482f4f2812a542cd102d32af6834da5f65c948b028d86b32498aee8608  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
8b2ad0013038fed205c55a9ea1797b95ee297f907a0d4096737f5f226eb038c4  release/kernels/ldpar.sv-hosted.log
f9c7d222df69155215de63fc2d1707a8b46b7d492b81c01ec853ef5f650bf88e  release/kernels/lnorm1.by_instr.json.gz
5909f4a8670f9c26bff35646a34a6f6ce31b431b79afc3b750067302794a0024  release/kernels/lnorm1.by_unit.json.gz
04c59546e16641b04ea74f5becb3922ab631e3c6d618bbf89d9b2ad4aaea6cbd  release/kernels/lnorm1.ccvtrace.gz
94c4cd3962d536dcbd53fc7f0faa968638939880185e85a1921ace0dea01891b  release/kernels/lnorm1.log
a8d85811af988a1b9fc00db1517300af3d93ec8e589e403d3b9113fa9e0ffc86  release/kernels/lnorm1.oracle.jsonl
6fedb55bbff3225b4855eec9719f446f866bfafcc08b39ae0480af2a7fa8fcf0  release/kernels/lnorm1.sv-hosted.log
351b4fabd35c07cfe761d45849040dd0d8704e8518d348aa07447ab054fb43ef  release/kernels/localsp.by_instr.json.gz
7d114e9c931221c0d4aaa443ac89bfc3bd598fe731ebc9ebe83d9404e71a04ee  release/kernels/localsp.by_unit.json.gz
f7980e83cc0b710b2ab7b081357f320f1a7c7c6fade8dc4eaa026969a9a379b1  release/kernels/localsp.ccvtrace
b98e7506d69e9ee37ac34d779f285646a5762d1b1c4e8d0062cd5240c9b721d9  release/kernels/localsp.log
55e3c9f36e7f7d38c0ddd38903aff4bb4509ae862015c592e6b937ea258042ca  release/kernels/localsp.oracle.jsonl
92afdae134e8e56123e777ca19137b56bfc16a28b60b0444d9c85b2916994dd9  release/kernels/localsp.sv-hosted.log
c2216de387c6d6a662df392e3a99f1dbd4ad73391810504cc2e54b2d392682bc  release/kernels/loop.by_instr.json.gz
ac6a66be6ea5b4171a6944839f8a69bf8c001eab5eca8489b851ab84093b2ef7  release/kernels/loop.by_unit.json.gz
2d9a07a9856b321f0465bd4ded562d0bcb88596bec9a01879012cf116ce4aecd  release/kernels/loop.ccvtrace.gz
0def49bcbc7d8ecf64ba9af612e929afe69ef8babe9d3ee051b5d1eeea088788  release/kernels/loop.log
03ce5920c06c93e93516d8e53c3f7169f14e3593de204eacceffc0b8a3e32016  release/kernels/loop.oracle.jsonl
a4372022b28596e87c2195575bd48453dbabbd47409f9366d73c084a01d0e432  release/kernels/loop.sv-hosted.log
3f7e4b1db43a3d54e997ef94b54e2d41bad56a75f9602789ce1725a0f8e1d489  release/kernels/merge.by_instr.json.gz
aa523b6440cf6e09bca74776535c93716478b3556515201cf20e2edcab1c6f42  release/kernels/merge.by_unit.json.gz
e33e8bcbedbe72d282d357cd854cf5aeee9e95dd68cc8fc67002d54c08da021d  release/kernels/merge.ccvtrace
af8001c08140da818843ea9c4cdffaec3f073a8b01af9df07b728d18a1f01dfc  release/kernels/merge.log
f96d28815f8756b1f5a45ded53e6170883d2dfa10f9eef0d14b8050b1318164a  release/kernels/merge.oracle.jsonl
1b8b8625f34ecc81585b4bd099c05a342d130568fc33d1f13f3e922a959defec  release/kernels/merge.sv-hosted.log
3829997c601776d75d635ac470b707e908e67ceb8597e7a87b945f1dd08c4da6  release/kernels/missrun.by_instr.json.gz
e837ebaa1fe74df5cf5f15f017cdb18459526adcf1ba828a2bc300a6a5174975  release/kernels/missrun.by_unit.json.gz
d409a52e390cb0dc7b68ea23ae11771d06fbdab666f7ee485e98f2be058ca9d2  release/kernels/missrun.ccvtrace
b9aac843619de2bbfce2e9f22d8444bb8151935e599e1b4f226b7a148b7a684b  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
bf7d327be5d3b495af81c475b19bd89a37835be1fa926eeb70fe96ec3d205e8e  release/kernels/missrun.sv-hosted.log
6ce87f06af95f0474a83b0973086d048e5285596b77194f37fb7d5ebe3851f7d  release/kernels/mload.by_instr.json.gz
1f6dd178b668ff3a9fde96f58eb89f9f8a6c3209a4ec30d8458246ec08aae2b5  release/kernels/mload.by_unit.json.gz
9af58902ed53ebcf6a70eb19ce109dd73072b971579898a196dfea9367ffd937  release/kernels/mload.ccvtrace
f0c75f6b20f21da2e737f176507f1eb1b9b66c2f1a9e426fb59a29733bfca511  release/kernels/mload.log
8000e477b9a95dfb9f0af964e8346acb9d36f1358fd06ffc4ff7cf599d2b8868  release/kernels/mload.oracle.jsonl
2ea8babc128360cee9eb50b3df6edc07ee8e21d19cf9c37d6f3487c0e259f222  release/kernels/mload.sv-hosted.log
1497175a7c6021465f64a76fe95936136d03ab73eac7e8ea2852ff135573f510  release/kernels/mlp.by_instr.json.gz
70c3daae726bc21466fb1dcbafe4eb8eb7a0198a5fcbd5827a0b047fe3400a42  release/kernels/mlp.by_unit.json.gz
2f44f8bfe7e351ef5433a48b89c24846ecc657f34b88fbaac0262c8dab8b4bab  release/kernels/mlp.ccvtrace
b511526b4b1205659d14fe576dd2a3076f28bd63af27482b6d3b9c2802819a02  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
18de5ba74e8a420898328620e5e7ffdef51a86227482d11a609ad57d4df49662  release/kernels/mlp.sv-hosted.log
b313df9d092d5da80dcc1d78da439d7acb9fe0b55d48719ab41cea30ea8c485e  release/kernels/mwmiss.by_instr.json.gz
9794087b562682e240960adc263ed568a1cfaf70c67e1179fa1f8e7a6b395424  release/kernels/mwmiss.by_unit.json.gz
ccb5240b4afac3d1d89764b2057519465b2bb7cf056c09362ed37042a15d1efb  release/kernels/mwmiss.ccvtrace.gz
dc1453833388e44ab6a1f52646d3ff45c6426b60fb9536fe9d8fa2fd6ea2c432  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
8b45e98934e194a645c8f25f670a2dbdcc72dc6974e3f475496840305badea16  release/kernels/mwmiss.sv-hosted.log
c44f90109e6dc309bebf8e5fbfa654261a716910ace45069e9447d501a32b756  release/kernels/narrowadd.by_instr.json.gz
b02a5e8f96d11a52fac6291aa6896d1757380facf80e9ff3c96bdc427552c7cb  release/kernels/narrowadd.by_unit.json.gz
26fbdc56511c6c08d54325d42b147fd9138809fa46b420d9b48a78a4542b0e7e  release/kernels/narrowadd.ccvtrace
b3ecbff96c6b5316409bbf59efad9fcac8c0a433ac6709c8e19766d397ea1088  release/kernels/narrowadd.log
40a2cf629853dd404bb06b4a07e35abde3d12efc13f26ffe28f923daf2994574  release/kernels/narrowadd.oracle.jsonl
7225cc60a7231e1ebc69f6eae1dd8b3d2bda7baebebcb534163082fd1b6f9f05  release/kernels/narrowadd.sv-hosted.log
909e968210c5c268e0773b5869d57c6c4dd7bf725cfc0e7cbea66c29d6700d8d  release/kernels/pgcross.by_instr.json.gz
3312865851efc5400e5993d9851728db71fca34c37625fa9958e64d256a7d097  release/kernels/pgcross.by_unit.json.gz
e99cfd40592010a7058b0a61d665a6a50cc11c2a16b773cc5c5b0fb37d5f9cf0  release/kernels/pgcross.ccvtrace
cea7f1e3e597fea6e6eaaa38aa0d76db9ce62d15aef65526f79d7e3655674cef  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
b15987f8f71b463c6f718bbcc8349edd59712491e6c842d92669fa4a34ddca3b  release/kernels/pgcross.sv-hosted.log
f0a57201ab3176753e125cf61985ca5b668bb655eea779af440d38fe9223f2b0  release/kernels/pguard.by_instr.json.gz
17174c92d52cdf28f212dc703358ec9e2b3038e2f08f3401bb59a028b02fa089  release/kernels/pguard.by_unit.json.gz
64e172864525bdf40f36622316dab32470ed64de67ae1c6963743805341518e7  release/kernels/pguard.ccvtrace
5820bb68f5bca42bad5fd95c633143b91640ac109d615a120f2be4e6c2c10125  release/kernels/pguard.log
690e56f1cb8d97cbf67124b7dff3ad0a90cb8981814cd1709cf0cd0e035b3bd9  release/kernels/pguard.oracle.jsonl
de9a9502d3ac86241d04e40d5204571eb107a73aa323a42d2f6c03123baf19b0  release/kernels/pguard.sv-hosted.log
f99a71bdbc50f8938be28194556e6f86b72430ed1c7e66b7bdd0ad0879d9223c  release/kernels/plog.by_instr.json.gz
a0fd8a9fa62130e6cbf7cd278d3b3bd897bb2ec79a08fe2ff09bafda1f62ddad  release/kernels/plog.by_unit.json.gz
c9386c501ef78c2bb932d1376a16bb3945eb69e4a4942591e585cfcefcb444c2  release/kernels/plog.ccvtrace
b112ae2e66fdfe34e9f1047ef70391e5704b46021f27f45e65434c074d0447ca  release/kernels/plog.log
0c99915e2da60f4670da00504a6371d7d17701d4431e733a3ff8fa98a2030d6a  release/kernels/plog.oracle.jsonl
2f4ad0752337b86077553940d9e2413f0dc0793db2ebdb8e257c199fa1dc90af  release/kernels/plog.sv-hosted.log
e92e28fb3b96a46ddc928207b9070e4ba862d18f5b5bf91f1cd7bd8cc04feb98  release/kernels/pmovdiv.by_instr.json.gz
f571539ba038d659ce95a9bf4f020dc99c9279cf063e1c3b47b0f1be854e73ee  release/kernels/pmovdiv.by_unit.json.gz
27aa5e1bcbce2dc0dd21fee75c1319d1475e577176adb263fda3c674ced21935  release/kernels/pmovdiv.ccvtrace
996fa244c18dc87ebce4a9a927fab9e85a768ddd457cdaadf1a16fb11ecda586  release/kernels/pmovdiv.log
7bc646cff6166a51bdce03d7c1b7209e871f0a91d743083a9b910a80bcd0b33f  release/kernels/pmovdiv.oracle.jsonl
f7446de49b280a289dd8eefa7a4fc9318f7ba3a31ebf9b21eadffc71158c3aa2  release/kernels/pmovdiv.sv-hosted.log
ca442060e0d5535cea2350c72a75567a3dd4600ebab772c83b46616c841e079a  release/kernels/predkill.by_instr.json.gz
477815c64fd279f0d127334090b75acd1204febdf1c789dd4cce34bcbc5dbb70  release/kernels/predkill.by_unit.json.gz
2a29987a6be0f535d07af3cf8b81b2b75ded0c6124ff33315b744554a4717977  release/kernels/predkill.ccvtrace
333db6afda8b160697caf477eeee7a9fae1dfa54de8f64bc56c7caa61df64ce3  release/kernels/predkill.log
c7e0520a05c39e38fa15182cb9dce2cb4e69fa6f6ddc5114c55ecf481bfc8afb  release/kernels/predkill.oracle.jsonl
1e0d987fb87c7a89227a4b24e65d3be92f4dc90fb4bbae674d4ad53dfba4aa73  release/kernels/predkill.sv-hosted.log
b7c75cadb7c13f0a877df9e9127d1a0c700e4385fe5b999fa8ce131afd23968a  release/kernels/predlane.by_instr.json.gz
6340d49b29e8ac8ba4ea3d06c59f444eabe958b3639c426706aab8479cced191  release/kernels/predlane.by_unit.json.gz
6917cd1f199c35b02a5edec1e086465e4c845d9ebd73b329553beb80d6a00d66  release/kernels/predlane.ccvtrace
b0010a8e3a7292f057c2d41e0cc22576d4ffbb9d6b48182f68dc92b0780d2aaa  release/kernels/predlane.log
c45f4177b9e84fc8a6e36b13534a0c7636eb30a3f8531847100ce5e23bf404b1  release/kernels/predlane.oracle.jsonl
b3c7f60f0dc4326ea55f486939b72131c5c86388cf794d8f6eb08113bd826722  release/kernels/predlane.sv-hosted.log
3d2fd7f181893d767086677fdeb780f75ba375b4d0f57e263bb939547606d64d  release/kernels/predmerge.by_instr.json.gz
b910a31bbdfa62e432d92dec8fabf3207b3bb5800a71337df0848fa8e535524d  release/kernels/predmerge.by_unit.json.gz
2173b22dc0bffb9d1fbaece17cdcdf248be2863c9f186e1952ddf54501170c4b  release/kernels/predmerge.ccvtrace
535f49e187471d4bfceef55efe43c802c79c46d3b979aad21ab1daf7fb65675d  release/kernels/predmerge.log
6c737c49434bcd08e3e0814c8b1dbf15c586ae74f7929ba3148ddcee2c62c845  release/kernels/predmerge.oracle.jsonl
fcfb5f86377de3ebea51ffe0b534d0f6282ac742969bb6468433dbafb0c502fb  release/kernels/predmerge.sv-hosted.log
760368eacdc4fc195b5bee8d54685879356ae86867c04f83b58300a71dda9bc6  release/kernels/predspill.by_instr.json.gz
dcec1ebef50caa1b4abb81602751ec69742e96af2e9c152768cd6ba3b9ea5744  release/kernels/predspill.by_unit.json.gz
ebebe8541c7bea730fa3956cd8a98a252a8515a4776b3b5a0f0c692bad231a5c  release/kernels/predspill.ccvtrace
14da977d60aab31dfa34cc75dae0fbd2031de4ee60487cc1be64c85f5a75f6d3  release/kernels/predspill.log
b7c84c6478117ffa0f06da0e6ad1e4628e2683426a7911080810e78e06a5242e  release/kernels/predspill.oracle.jsonl
ac85e84f13e648898b275c502973547f6eb282d9ef2eeccb91de46fb6ce9dba6  release/kernels/predspill.sv-hosted.log
a6847798050f189a89d7dab6422efb3bb17ff421159aae845699f90d145a3785  release/kernels/predswap.by_instr.json.gz
f14f19b408d65f2688a8eaac063a91047ea141793a9664be2ab79d52835d22de  release/kernels/predswap.by_unit.json.gz
c681d35a8fe2447aa7cf3d22dfdef338ddc2502d4eb96fd84dc1b2eb84b576e2  release/kernels/predswap.ccvtrace.gz
ac5c3269745477887935f3a65f8d22845b2e780c16b833728ba9111524fd04c3  release/kernels/predswap.log
a6d4f7ed517553816d889c7c9eeb6bcfd1f6c973fbf682ecb69f3c2de619f7bb  release/kernels/predswap.oracle.jsonl
2dba6217a229fcaffe7d6cb555bc1b11c34459cf69a4bb60fa13fc2da95701ff  release/kernels/predswap.sv-hosted.log
5cadd1c0397a66892d3b3f6bb75040de40a9bdd62cfdbc464108ea8e61dfbb2c  release/kernels/privwin.by_instr.json.gz
8e8a0f732fdc33dba55e6c7d40a3452f18e5e7d5ce2ae79420273b50ad4397c9  release/kernels/privwin.by_unit.json.gz
3b5c73d52d96f89cfe0511725aaeab62521ed14a8fd9f103d0e0030e43f15642  release/kernels/privwin.ccvtrace.gz
f2712fa83b87aed0d02a404e11c032e43e910579f3d583669b20dbdbbf3b3605  release/kernels/privwin.log
861f686fc4480363472908d679d8815e8c957d768e7ab32c826930527b0fb7a8  release/kernels/privwin.oracle.jsonl
2fe353d27ef99364d0a2e7f6585908818844c9b04c2da654504ae731f59704ba  release/kernels/privwin.sv-hosted.log
1cb6445d12a7d1a2ffc011613b2d245361efed61dedfe38fd4052d23fb28c641  release/kernels/provswap.by_instr.json.gz
f3fdeae85da6d0cf43b622ad7076e707011963f675de57759f0c5c4ee2111027  release/kernels/provswap.by_unit.json.gz
71cf519a137a809e17cdef133057a273a1242b37828720e580eb8ec19aaa60a0  release/kernels/provswap.ccvtrace.gz
74aa2661601c2dc3ae255c4c5594f550bb645f59eb0c1b2a38db7e1adc47e64a  release/kernels/provswap.log
c9c32a793d54cc7401477f582487f7e8b345b2669a75337b8d6327120d98e5dc  release/kernels/provswap.oracle.jsonl
d12ae7b5fec788661678baa31be90f2bbdb9109bc740521d12ab8714ab980e10  release/kernels/provswap.sv-hosted.log
60c0963f61608dc9e00f789643c31fcfe94c45f1e189dd72f421a1980b4037dd  release/kernels/retmiss.by_instr.json.gz
57ac5f625b2546013685bc591511fb64fe373aa1e003e32902551fb2947251f8  release/kernels/retmiss.by_unit.json.gz
9b37cbf44cc22fd3a61c83b6eee3d689db4dade8155e381edbf71d152e599669  release/kernels/retmiss.ccvtrace
3163bf04287c21fad5b056762607f61e740ceada0d0a63aa63b6ad544f6a8bff  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
6630cbc69983c61a29d14ad662037cd8094defde5845309ab2aa5329c618e746  release/kernels/retmiss.sv-hosted.log
515d420780112f58cddecaa0eb888f69facd3ba9060fdb5a9274222cf5b7dae0  release/kernels/roconst.by_instr.json
510ee5ef05a56348ae95d305d28aa477a36856b6121cf39fe1056fc6bb496b7c  release/kernels/roconst.by_unit.json
e70af4843c46854aa941c2bb8758583ff1ea070b0bf3c7c571e328f7802d0d0d  release/kernels/roconst.ccvtrace
8ba1de7656d4ad2ad6bf15d3427ec3993ac1a4812f6de53057105fb821af98cb  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
56c32d20482d8d2781506009e3dc85005d26ac8b917a3f8cd4980ef45c0aef7c  release/kernels/roconst.sv-hosted.log
9c0df559708413f4cc9404761551ea8976b31939e2a060a794d918f84211ea6f  release/kernels/rogated.by_instr.json
23bb217eaec2c84af1c79b51d4f8ada7b46623905d2c70c53b4a45137a69046f  release/kernels/rogated.by_unit.json.gz
ef35c939edb0612dcac81db8348efbd45ceb5e2f81b3d0fed52d90de6d1f7319  release/kernels/rogated.ccvtrace
716246250df4a11e787012228d9177a8bf0537557a72412558c46381449ff053  release/kernels/rogated.log
7cd02bd4cceec5a044d6b4d6a80df1e68ed0ae71b0b2a953143636d5b809ea6c  release/kernels/rogated.oracle.jsonl
5d73f9e571b9a4f0ba03de554c0152f6be9f593dcf87801b4428ab55e1399510  release/kernels/rogated.sv-hosted.log
f705a01653b502b848c27778f4f19f951e364bd84468cff071650b06b870ba52  release/kernels/rokill.by_instr.json.gz
ec23579a1533b9c7dd59a8f0c71da31be25ab27878b5966219f9be1c4b110dcc  release/kernels/rokill.by_unit.json.gz
5d2db181a04c8ac8a04a1471b73d6635fd717239089cb28068d4ca891d8fe821  release/kernels/rokill.ccvtrace
b5913ca627f87b16c75fe78d3ead383b00d0aa93fb0f1c98e818c5d94563ae72  release/kernels/rokill.log
94efcef96af469a512d346ce61623980fe86383188eaebd55120f716db596f14  release/kernels/rokill.oracle.jsonl
e284f1c36037c8549a48c12b431d0daabd94741461a06cd0ecb83f1539eb5c22  release/kernels/rokill.sv-hosted.log
4f857e918649a0539a5b02c65c4f1c6219279a19dcdcee657bfc8aee4edd87d6  release/kernels/rokilllane.by_instr.json.gz
4d8e2d7fafaa05406535ae5d9f13e218e8657f1f0130599130157973b05d5bde  release/kernels/rokilllane.by_unit.json.gz
09f9e8eda960ede236ab84c80c3c497ec525e9864fd5cb8ec071ccdd3ec6b4b8  release/kernels/rokilllane.ccvtrace.gz
7d21eb4563bf3ee9243118aec05b5c514e70f0e2f59bd68657d1280c437ff9d2  release/kernels/rokilllane.log
f5ca6e666eff2f44894df74a291b43b3c0e7be0a63a47d795fdefd7b22016f45  release/kernels/rokilllane.oracle.jsonl
e6b35d59f175f08ff65994344c7e819e61960175c1cd7071bbbb390fad12656e  release/kernels/rokilllane.sv-hosted.log
3164ddfe5e80c74eca2f60c94770958f95ad7b1aa623194dbfed06f9ad06fb25  release/kernels/rolaunch.by_instr.json
f48824a6044579e22fe5adf8cfee321ab6d0cef1f0af1d72af41ccefe630b2b4  release/kernels/rolaunch.by_unit.json
019f9e5e41cf3fc72a09d90f9f170714fc2c564ce42ab00c3dfeb80f4e71567d  release/kernels/rolaunch.ccvtrace
98ffbbc8b0c49e0b67a2f68c617c8420c55e8c767817d09e4528a811f8f6f192  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
59a36a464c2c21ab69e7d8ad0b6ae2a4a77b3a91452dfb4435158cb0363e7e14  release/kernels/rolaunch.sv-hosted.log
515d420780112f58cddecaa0eb888f69facd3ba9060fdb5a9274222cf5b7dae0  release/kernels/rolimit.by_instr.json
ae906cf8c285ae275f1e596ce1f3006fa0f5b43f5cd2ede527554b882c05e915  release/kernels/rolimit.by_unit.json
374136578aa463cd1bd46ec8ab63286a68c2802968b94c859b51d6d1e4404b84  release/kernels/rolimit.ccvtrace
3a2b97d6233a59ef99b13893c373d51a3ab2f88c7d0c7a1cdc807766e83e1536  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
d8288b6431e906f6c18f8a354518edc445c7ffecd0e43171d3c4760e09cba018  release/kernels/rolimit.sv-hosted.log
c57326e29f5f18e75629db1fdd03ec461c64fd3054d8c1880591032cc8afa26e  release/kernels/roload.by_instr.json.gz
c5a1768d24a1a7b2fae1aba181fa3da263bbccf3c7a7dcf26670c45f1bdd602f  release/kernels/roload.by_unit.json.gz
e4c4a8739beb3992f58eef3867dcea9b2c6412e6b03de5415f540ef19aff9900  release/kernels/roload.ccvtrace
9bec4aa6f7461c0f4e8647cfaabae78be723c0d4e492394379c809a47e7010ff  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
f47ea880770e490c43876a8d41dc56820bebc63c9068b0a99bc60fa31db29b2c  release/kernels/roload.sv-hosted.log
89aaabcf23bcd3cd257d146c3689b828cea7abc90e3a9ba4d4a9d60afee07dff  release/kernels/rope.by_instr.json.gz
49405c77cf5ab0f841f6b743c984e3dc6b785343e75578989def6b5381558301  release/kernels/rope.by_unit.json.gz
38b2aa63eac49c5937ae3e31af42736aeb0ca179bd152fd7ad3f9f5193c4021a  release/kernels/rope.ccvtrace.gz
d833fa326278b5493e93829c3adcbf70886fe41c155886cdd540b146d8699cef  release/kernels/rope.log
d55f9efae392dc8877c102c01c0810e7654b666b6ede386328108164c6cf88f3  release/kernels/rope.oracle.jsonl
dbcb1ddfa0bb9476c832b9bfa0ff4d03a495dfcc7fd00961c29b02d6e8a315c4  release/kernels/rope.sv-hosted.log
428ae4823de3071d906bb80b987c3298a36f4a3a2d44c92c98daa3582289c759  release/kernels/ropediv.by_instr.json.gz
6cbaf3135d70baa86ee0f776e1d826f0decdb4232233f0b9b2f9db0422392379  release/kernels/ropediv.by_unit.json.gz
8e308f8641e17ca2828200d184252011de7224ead8c3225c68a7f5267ff56490  release/kernels/ropediv.ccvtrace.gz
4518c594a911b25b513c5c68a1b242b6c24a522f0a6c6c7a2a69e95858aedc00  release/kernels/ropediv.log
10c0ec6ec18b7b44638c790033109198c079d07c1537bf193353ccedd00a920f  release/kernels/ropediv.oracle.jsonl
048f4f98b1459f7ac5182990f3e844fcbf3d1b5ed7119cbace3b9d32d9f581e9  release/kernels/ropediv.sv-hosted.log
f3640ebd3a36c4add5c8236003d8a4e27a2e2bdf3e32745eba58e262e266bd6a  release/kernels/sel.by_instr.json.gz
e8ccbc8989028fc392aba9b1c39563be927d593d1ba39e06c6e87c31c395f22a  release/kernels/sel.by_unit.json.gz
c1e353e49f1dea2405810d03c2a210af817bdfad44948c2027291fb31b2b6977  release/kernels/sel.ccvtrace
a4a709417930fea8151e66a09e60262acb080c34952480419eba27c7ceb59f9b  release/kernels/sel.log
87f6a81e8afa004c8039bf2f61c90176fcf29ab29bb17ac44aa016a5cc8438fe  release/kernels/sel.oracle.jsonl
d0045c76a52fb792ed50560af4366e2f3cb4239791899f1535d6ef517f94cac1  release/kernels/sel.sv-hosted.log
c3c7ef1242e160f776cc2f942d793c282fb475e24ff342bba19c09e4bf0ba282  release/kernels/sized.by_instr.json.gz
2b157bc4596e336e7188f46f180ec086e998f1991d54d03632616f53a8e63dc6  release/kernels/sized.by_unit.json.gz
c00f47500627fee633e51b453a6ac74008261553cc7a8c93ffdde2f0245f2518  release/kernels/sized.ccvtrace
345fe87311147d4b680655bb33c2625122341240ab800fc698f9602310f0b7b6  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
7bf2a5ca29bd7035ddbc5da1d7c4db0f72abdc8bb1ffb5b2cd6d15851cef6676  release/kernels/sized.sv-hosted.log
9bb2fd04f71b85b6e8275719aee2258ce4fbb74a2cbd0788335f7fa8bee7fd1a  release/kernels/slotform.by_instr.json.gz
f64184bf93e13aa634168d486250486f4ec4bd3a09d78b3f6579c7c08efbaea5  release/kernels/slotform.by_unit.json.gz
1ce8c44e3bc5a07a467cea4f6408a24fef089bc873f86b3ed566ef84deb0c314  release/kernels/slotform.ccvtrace
0002f6fcded4ea766c3516030e0fcb4bc6d7e31335e0285d4cccfc72edd23c22  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
d1a296fdadcf3344bf6cdc6016047a6bef3333b0cd2ae94f946ed27c048e5f06  release/kernels/slotform.sv-hosted.log
5b9313c9958117533847047933c13fc40f51a2a4518de0576b3e7ef2bbaa1214  release/kernels/spinwait.by_instr.json.gz
fe7fece606a4c90576caa9ca2ebfe71d1a5f7af732cfa9e41da27ad9e6eccca6  release/kernels/spinwait.by_unit.json.gz
5c71b5c1fd21b263f143e1f081123b850663f7645482f66369c6cd90a5051602  release/kernels/spinwait.ccvtrace.gz
6442eb8bff82d6cd50b2b5bc8d98fcbadbe7600039537ba9025f55bbe76e5e95  release/kernels/spinwait.log
868920637236c878b33779bd450439466fc3626996a3164573dc11d437d5c709  release/kernels/spinwait.oracle.jsonl
3bddb1515160ecf0f108af3ccaaf3becab3169f9e8c9ecc4eee8fab18bbf5c65  release/kernels/spinwait.sv-hosted.log
486e08746eeb2e824ec12bd80362b6b23cbc52d508e86d2d27d5bc8cee0977c4  release/kernels/spmbank.by_instr.json.gz
c74fa0ab6e65c9834335ccb66aa1ad310c34809250635bd69a04cda812457aa2  release/kernels/spmbank.by_unit.json.gz
2c2e21df963be896f9b9d7aa0c63859370337e4aae51fd1b607d20e61eb8b0da  release/kernels/spmbank.ccvtrace
b3e048a72b714a25a9b8b04f544273305bf72877c8b430038d455aa0fb5418ea  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
ffa0799bc353935b4b1338f9b2c06ef08a4eeb64d693c1ecdce8a0fd38a3c95f  release/kernels/spmbank.sv-hosted.log
2ed83bcdf7f57f981f0d25beb6611c21dc92ed1ccc3b1e8c8c3e87cbd80028a2  release/kernels/spmrmw.by_instr.json.gz
64cd7cc9c28a269bbcfee153cf38dc6bedb2139cf60ef033581ea0279861a2b9  release/kernels/spmrmw.by_unit.json.gz
5cf88365b97aa6e6a9dff5fd7daabdbcd03bb501d4400acf24f4a01b67e07c43  release/kernels/spmrmw.ccvtrace
0c9e54885ee4aa2e5d4bbb6eff3321c0c0e68e82c792499eec716e490f73fba7  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
e95ce125000769fcd233520cff4f7dc532bc4a525982f23fd7706b2968799d89  release/kernels/spmrmw.sv-hosted.log
97396c5108b2d297e39e9699b93de836311103c82f0dfe1d728f238df784a3b6  release/kernels/srd.by_instr.json.gz
ef6688196369b7725537f69c70b80b1c42f8df458d940a113912c44ccef9c674  release/kernels/srd.by_unit.json.gz
677cbc684514266163cd809f64f96782e13053c4df01af2ea16830fd63f3ab4d  release/kernels/srd.ccvtrace
d7d830c9d96722327a5fcee737ccda5a510bf953e3b566cdc325fddd2dfc7980  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
7dd1067cfedb25a30392385a55abb7b72be0b023164be0fd160b337767472194  release/kernels/srd.sv-hosted.log
a1b0a430254253398380bb083b0f82f1063eb65b31d6488a27213b2d09bb4b94  release/kernels/stall.by_instr.json.gz
108af86aaaf9304bf587962ad4952ede08e2344e3b8e2a491bbfc7a96694e994  release/kernels/stall.by_unit.json.gz
3c11dcb248f40009240ce15531debaa746fe3ab41af7e0b8c04c8c1d935ec26c  release/kernels/stall.ccvtrace.gz
c930c667bc74b1ae801aae54edc1728aa59c9aae0a9355b301806c72e51a264b  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
20431965d81801688db06a305465e0247e0a9f0e23d432014bd8b6011b448233  release/kernels/stall.sv-hosted.log
7a325d7327dd82c19d1733ec4a1cfb7caf6a59b91cf8e64826bbfd60884a2495  release/kernels/stream.by_instr.json.gz
158f9366adbba414e43dbeb4d0b41cecec5a3ef646de71b9e4b17fc2ae0d377b  release/kernels/stream.by_unit.json.gz
747f790e9e2e21c74edcee80528a3e8dceab67a7023d0ab94d6f1d2aa4b0ece5  release/kernels/stream.ccvtrace.gz
81379ffd2d835d4a993297c8bea47cbb9ac27553b9c33743b855a487401b647e  release/kernels/stream.log
889029a6efd1eb4fe5ba22a085974ff59107044c44255cc3de5c186597612098  release/kernels/stream.oracle.jsonl
508fe9fe9ba414233bc884b79d0c59af2dccc8528577f3f27f4a71a341d1f6a0  release/kernels/stream.sv-hosted.log
79f1e975436a3de7cb183d0e168f23824dd2fea756d25dd9c9f9f2d6fae2b13d  release/kernels/swap.by_instr.json.gz
a64197e2f00e4ebf0b7d46b85c286484c9c766fe2e149035b149118b11d4ec86  release/kernels/swap.by_unit.json.gz
fffc02654651998817ced3a28bc5dc12d26d279be00c2306153089ad0ddbd6b0  release/kernels/swap.ccvtrace.gz
350eccb2b58fa1ac23da28f0c27d4cea62a63f610462381b89af18c2441d75c4  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
84666db68e57112353e11cd6ee24eec489fe88b0531eac57311c939e2572e27f  release/kernels/swap.sv-hosted.log
23d97739d8b98d574ca44515d747ab13655d2d0c48d1a238840d265323f18577  release/kernels/transp4.by_instr.json.gz
c7ab31dfbedf6fcb1b09e5ae2b91f96c45e81536e9ce36a57b8c4e18c54cca86  release/kernels/transp4.by_unit.json.gz
cdecaf4e1892ff46c50c63d2aee545f94d5510a55e6f0eee25ca48a401b78a67  release/kernels/transp4.ccvtrace.gz
1df024957ab81edd3064599b46b5e3f947016a7972ec4fc9953e8e31f396d682  release/kernels/transp4.log
06396ace3ac19677fd39c700e408606e5bdbacb24997d663bbe8872e63dd74fc  release/kernels/transp4.oracle.jsonl
13b4c8fb6cbd5ba141820154ca2b45765c3d449601a679bcd0d516f95c4b4cf5  release/kernels/transp4.sv-hosted.log
dacdcbcde7fc102681be05c1305611a1747a116e226c15441b54826464fca34a  release/kernels/unal.by_instr.json.gz
9de89f9bed12878fff7c1d9a2bf8713b3a37a3a5261ca9a18dbb8bda76341a31  release/kernels/unal.by_unit.json.gz
308079afe4d36e5798b87e802cab53051e71007a4bf10d5c19a9d89b2c4206eb  release/kernels/unal.ccvtrace
615d8773a0b9590f5cf4f9cea195b6925219e5231e236809c007b0d5e29fcfb3  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
ec93ca83111981a2489651c6fb55079922b90dfb8ee15bde80a3e577a51ad990  release/kernels/unal.sv-hosted.log
4c658bd349b7dc7bb17ebdd57bb8f3758b4b4d71b18e59b90adec83348e0ad99  release/kernels/vadd.by_instr.json.gz
2d933d11fcd72da59e5814c57ffa5e4b3d8a3b7e5db05e554d5fb413914b8923  release/kernels/vadd.by_unit.json.gz
3cede521434ec6737539ee22eba98efc2913022412481ab17d7f40b33f74cf42  release/kernels/vadd.ccvtrace
b51a9c3dadc219ae0a1f0cbd24f4727e4e9b0a3733eb0b72761af3bfd2923afc  release/kernels/vadd.log
0276b6d0611a4bbcdc004ab3987214aea138245bc7217504147331689a9c0880  release/kernels/vadd.oracle.jsonl
5f81e89bd9ace903f348f9bc6997e7fcff4ef7a15ab2e47d3c5b4155a0db9dec  release/kernels/vadd.sv-hosted.log
d0c45cd546818f9df603da8d5ce66fe8f0bc8a336310bb390792cd93cbb2fbc5  release/kernels/vadd4.by_instr.json.gz
20f2e9bee511338be33d404200c3c6b8926cda1279a4cbec20d9f4bff6819800  release/kernels/vadd4.by_unit.json.gz
d2a9be9a8b5e14b31eef199cad01dbf64862300963c897c2b00b451994b43b80  release/kernels/vadd4.ccvtrace.gz
26e3fe323cd5431ca363ca087e2058e1a5d91e782f59c6672d381a2eea4304f4  release/kernels/vadd4.log
225aa18fc9f38aa9ad615aa11de254337d59fa705877553d873062c68366e0db  release/kernels/vadd4.oracle.jsonl
4d2133301398954a9a39a165fd7af7804ab7e5e93f839959a042ff6f19509b26  release/kernels/vadd4.sv-hosted.log
77eaf171e85bf4750ace75cd649f679977bb08d48cc755e94c1e7271104350d4  release/kernels/vadd6.by_instr.json.gz
f9948875cf5c2df08cb64bfdf7b9c5e783c59a9b9bba7c3675dbf7dd438944ff  release/kernels/vadd6.by_unit.json.gz
6b51cc57a0def0971f8942988841e55a6c8b1d1515099113a4f34aa763fcb0a9  release/kernels/vadd6.ccvtrace.gz
c316ff4b130d6c2e8147fe8ff64c9d81fd4336be361621d2f03a2f6da07326fc  release/kernels/vadd6.log
10335385a8b6359c5e8310565561a4a5febfe318ef4ea0a6e537be2d372c54f4  release/kernels/vadd6.oracle.jsonl
74052917e41a756f2b4f5cd0002a7e481373f8f23caae1b3e6295a80074139b8  release/kernels/vadd6.sv-hosted.log
56a76c39cad699cf98042d3b30cb168cc1797e44bb7df56c77ae650e6dc7f8a1  release/kernels/vaddslow.by_instr.json.gz
2ce59d670d63f75b171e88ab996c5cb1e9e8c56a83d214081015c81517db4fb7  release/kernels/vaddslow.by_unit.json.gz
80ffb5bfa092cc83d04c19d617cb9a62cb9a7c0fc2b1ada681a21908f4d567e5  release/kernels/vaddslow.ccvtrace
244326c28ecfb5e38dce8c824816e1613708ada44b30b61321da8f8b1b01efc3  release/kernels/vaddslow.log
e9e6218e8b8450e9f9ff6b39d659c994a1e51c527a0c5bd10d18b5658ae0e344  release/kernels/vaddslow.oracle.jsonl
1cbfad604f3d58b7eacc5e3c5d71236970deb9448e73e3267adcedf42871f342  release/kernels/vaddslow.sv-hosted.log
08e305761614291cb76828445c0ca2b243aa034f9dcbc70e37591840083d149c  release/kernels/waypred.by_instr.json.gz
49bb96aa15a818bc300bc11633a50c3913e30b9115aaf588e2aecc58d0181818  release/kernels/waypred.by_unit.json.gz
5f77752096e2dcc903f2be1a841912ebc3fd3117ec67d3c38f8ea0e597bbc1c8  release/kernels/waypred.ccvtrace
f00bb15f2c0de15d89544fe85e6d951fc7a634fa8e9a1f486c008591f76be095  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
27abb78f3537a71b0459212b405885f981bf6d7ad91539bb4484ba685b0cbba0  release/kernels/waypred.sv-hosted.log
47ab3c64d70f5f68e71e495098d003e5935b0043beb42918faa0aad571dfc4c8  release/verify.log
692e1dfa6d6d734c6a09e89cd0ddf512135aa1a8b07c26617faf360b865e49e3  release/wiring.txt
```
