# Snapshot snapshot-2026-12-02-da069ee

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-9eb50716-lecnjf` at `da069eef23b518081eb68d121adf8c92a036297d`, and this branch is rebuilt from source by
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
| Source | `ccr-9eb50716-lecnjf` @ `da069eef23b518081eb68d121adf8c92a036297d` |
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
6aaf12e48e959d65f56aaed91c176421d3ff21654f3977f55e1f45b048106473  release/kernels/addrhigh.by_instr.json.gz
60a9acf19201c082379eef347d231591c2332f0218f4db10f4d4673dc5bdc464  release/kernels/addrhigh.by_unit.json.gz
9181ff8f1dd22046f25fd39a23b429e024b7a9e0a72b795cacc44031fc439370  release/kernels/addrhigh.ccvtrace
95d2682ed2a92d2a287dbdfbff196df306c18ade8a082cd1f53244a118fb0f79  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
ea0bd6dc32d1ec53b0c347340fb7101f07d12eb1ac5fb2484342ff003abd6aa2  release/kernels/addrhigh.sv-hosted.log
709046b9c053cc974ed05cd6bceceea48589366efe6e64d276104ceca035c444  release/kernels/addrlimit.by_instr.json
0150bd8da4e9a7f91657fe6d64ec47e424ee75804137b17b817fcc08d6ecfc9c  release/kernels/addrlimit.by_unit.json
23f44087209e9a164fc8fbe9c598be1c7a5eb1807cfed177067d9c7dfaa78d62  release/kernels/addrlimit.ccvtrace
8d96df8113c95d9f03d637a5640e10b695074ce299d5a8e2d22dbb1bd22b3a08  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
f42cb31af3a34ccb12cf83428d292a6b95244a535d204a1afa691a438fff388d  release/kernels/addrlimit.sv-hosted.log
649e676e040a8d1a45fd80869a16d96488d5cf2151316d95d26d7c1225b73f9f  release/kernels/addrneg.by_instr.json
d5e24b9479d7faedef34e72860cf76b022c9f3810b11427f950a25380be210bf  release/kernels/addrneg.by_unit.json
9147be3d417393e3f05e09f7a89311061a0647a731d06492d85b017549c63b2a  release/kernels/addrneg.ccvtrace
a64d463d3775c643f7c54e91d32117063a4733a6aead87dbed62c6d9fd0d9d28  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
fc7f2d44e1b04027e619b0bfd4e60571759f48df459820621f74b08d2c35cd7e  release/kernels/addrneg.sv-hosted.log
904574fd7c2fc2e0f258fe0c70b32e33a455dd61dac033c75a5bd59895186bf8  release/kernels/atom.by_instr.json.gz
3dd04bdae94c499a14a7be754db9f2ba295741d2e79d5dc268ff65591e9a95e4  release/kernels/atom.by_unit.json.gz
beeaa601190cb7aee4089cfeddf1c6bb3527af7bd26db9e97c5300aa4b1dce31  release/kernels/atom.ccvtrace.gz
fa5e1df57582690de1c41693a81e33d24eee42c86ed5d4ce9bed77dc5b9e2a75  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
cb7affa70c9eb6a0e38e2714ebb2e13b2c35bce07824bc6c8356e2d46443fc49  release/kernels/atom.sv-hosted.log
f6b8192fd4f297c2b20d9ce2832b514b1549dbfc695c6f8113ac6d378a439349  release/kernels/atomf.by_instr.json.gz
a4e7eba2b35848df42aa48df884cc8cd8a35fd48623bb1f4c5dffa419e1c00a7  release/kernels/atomf.by_unit.json.gz
0c581f1f4880da2bad6e67573ea9e634fede44283b8b60e6413b6d41433b60ae  release/kernels/atomf.ccvtrace.gz
0f8727dec68baa14aff0e3a3aa9b581a473d71d78882cb4c55711bfa9aa1f03b  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
9e6f757cb1f7a4d293c4ba74816294f247819a0dbf6666a98a1d44167341824c  release/kernels/atomf.sv-hosted.log
e0b0085b9de9692ad62d1c91ee4487e9b5266f88fccf3c2eafd294cac40bacc3  release/kernels/atomkill.by_instr.json.gz
8bc1a5676f3b2734250df045acd31888de1bdfd137b3a771917c52f0c773a513  release/kernels/atomkill.by_unit.json.gz
dc2266da3e873d01f5191ef1d96d1979800ecc97919747e300c819a905ddc840  release/kernels/atomkill.ccvtrace.gz
d5c941725059e87f370f1fbf67d00c5b23c4cd5ad9dc77b2bef41adad1511650  release/kernels/atomkill.log
af49c708be9f10b75777674a665ac2bbc0e60939fc65ac2cb25ccddd030125e2  release/kernels/atomkill.oracle.jsonl
f3596c2955fd17d0235abe972790a330cb36a03d08029218e4059f13297611e5  release/kernels/atomkill.sv-hosted.log
c4009b377c5f93924f7299155d2e79525e5aedb1dd4145eac1b293baf0a7ded2  release/kernels/borrow.by_instr.json.gz
14a363d536cb10082283e1292bf900e85e7c11ecb0f258768402037840a63c61  release/kernels/borrow.by_unit.json.gz
248beb5c81ca1cb4f073c2e3c578107acb5dab47e746d48c48926fcf5f272c37  release/kernels/borrow.ccvtrace
7bbae416d6ae81297240a3299a3541d8b28acbc69bdc1095e816f3f2868dc09a  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
0698e63aacedc96c492420de0e392ac04e22a071b3c4ff113466b3693370f6aa  release/kernels/borrow.sv-hosted.log
f3b208683464cebc7de827debcd8ffcd8867d7dc2c597d0587820d917623e4b1  release/kernels/brs.by_instr.json.gz
a6261e96d0a5946915990ff077d431d7c9e88e0be8abaa39cb418f0917ee764f  release/kernels/brs.by_unit.json.gz
13fd1a5a9d6fd750c8ae1c39a18603ae4cb1dc10bccafb1fe7b178d80d8380ea  release/kernels/brs.ccvtrace
267bc98bd8a56937175086e4b64dd1b4af90746a0dabf47929c0a41b1a9dbd0c  release/kernels/brs.log
e3c1cb3379580cf1aae44e8ddc8e846ef6fd661a573cfe0a8d4444b18a14dc56  release/kernels/brs.oracle.jsonl
028ded0b1cadb4e22feddf60f762d6559c9ea16f59b67e1c815e0c9ef00dfadc  release/kernels/brs.sv-hosted.log
93aedcae2904bf85c0b56054ad66f65cad7acf843afc3a37a3dd958c289c2750  release/kernels/byp.by_instr.json.gz
744ebb8ed9999fe2c30d52d605ec9bb6ace8af5c24683361409d3d4db7116a18  release/kernels/byp.by_unit.json.gz
8fa3ddbf57f383dc71a9bef3a7d97d3acff11f309440c82781b210d62f5b8900  release/kernels/byp.ccvtrace
99255575f21c66da827ed800546fa1cb57f1d3e98377895845d98b23bf640148  release/kernels/byp.log
5a03dfa4f3603fef49f1e3639e74e34152ca3ca5ef8e41eb959f8323040fa2d5  release/kernels/byp.oracle.jsonl
1d0cdc14ac67cd361c0af830da3365cc39ebf07f560f4eb2c856da8c3b166900  release/kernels/byp.sv-hosted.log
150b16cde3042c8e3e838aad1d52b12023a2a4a3ea449f7d24dc791e8d826314  release/kernels/callret.by_instr.json.gz
ac465299941ec8437031bb2761b3935f3b7543bf069caa926fcc11b7ae683e94  release/kernels/callret.by_unit.json.gz
e0ccb0f4ed109f94590d681f2550b1f206c795533b1d51f50d250efa6125b9c8  release/kernels/callret.ccvtrace
249457db28590306766236707dcd512eeb4097d6c142e33a6346bd799fb8c4fc  release/kernels/callret.log
9b1d1b50b527f732362f837250aa2f26dabf3e76e16a4794856ebd8f105635b8  release/kernels/callret.oracle.jsonl
6da98c855bc3c7bcbc0232b0778bde04e4c564a16741d781af2f60894cafb7d7  release/kernels/callret.sv-hosted.log
40f99bc05a98e4814f41aeacb90972555b706e10aaeb02c80aa459682def01e8  release/kernels/cas.by_instr.json.gz
57e0d23f97eb34ff532fbcc3a73e65d2342aa298db208afb4a4587df0aad3455  release/kernels/cas.by_unit.json.gz
280eb5098c37b72060a137e32ee2c37a98ff362bff79708d3269b82c4a7186e7  release/kernels/cas.ccvtrace.gz
adcac1e1b40370815d0351a0c4d72afcd17a251212dcb634878d3e182a1d9480  release/kernels/cas.log
0ab31a9443336fe5d08e1a5fa5fcba3bc279b19022f7c5007908d39d8ef39536  release/kernels/cas.oracle.jsonl
11f32c546a5727fdf39e13856e16b06545fd3abdad8702c05aae9818c4ab6589  release/kernels/cas.sv-hosted.log
3481a6db52f2eea8dbe8fc81b5c13a8c0384a910a9ec9d8a12f6d91a4d0dfc88  release/kernels/chains.by_instr.json.gz
49c0b52b27134c218491babc9c0a674a4d739778a29b5513c6a02a82c4106056  release/kernels/chains.by_unit.json.gz
1932d91213fe4ce3f23748a8bf7dd13500b017ea2c8cc3044859d83f895e2ad3  release/kernels/chains.ccvtrace
3546e64c378926e876446af0e4372fd679e00eb83ca3bacdd7282574c6564776  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
ae5dd765cacb9b0543e1201863b1fe95baf8bd5ac5cec5e9ff41598401165e96  release/kernels/chains.sv-hosted.log
5cc3b753c4214c00d8f3b733245b98af03255196f2d5429289a5037db6bf57e3  release/kernels/coll.by_instr.json.gz
9d43a8228d7175b641fceed67ac6fa6e14afeb02fd530273eff7cb734ae10fc8  release/kernels/coll.by_unit.json.gz
90bdf086833e9e6ff7eb2b26656e630cd40e75eec5b47e040aafd1d2e914e46d  release/kernels/coll.ccvtrace
4beadac2b120b8c020fe9ea3e62f87507833c464104a80faf6e8f4d3b5583def  release/kernels/coll.log
dd718d23c88df5dc7d92b055d8542865aa0e029118486af127312a8a578cfcbc  release/kernels/coll.oracle.jsonl
7e98c057cd62e9dcee8a9aa15ac1c056e0c7e1436c042779d1a19ad0fc072af9  release/kernels/coll.sv-hosted.log
86aef11e4fd7adc783391176ca88465147ad12a835e92510c7c9e2b8d3209cbf  release/kernels/div.by_instr.json.gz
e0edfbfd737837bcc017cf1b90f9408df7e1038c1b7ef7ff5e97f8e99db06a91  release/kernels/div.by_unit.json.gz
895ca19e1e5b6169cc4541471b5b5d879fbb9ed92e066d26eaf92ca97b85f95c  release/kernels/div.ccvtrace.gz
2c0f4d6f5522228c011e40bb339c73af7dc8c988ac56aed245b93cf9a2b255fd  release/kernels/div.log
71a567b85cf85622631490187563de9a5661099c78a590adff4ed0a0c3d24c16  release/kernels/div.oracle.jsonl
853d8611fdfce07e4fb5dec43a3c99f880e24bcc3397a864966ee4fb593655b3  release/kernels/div.sv-hosted.log
f475c520185aa88d120164ab07220f81f05ab3be85b3aeec48a4c1031012ea2e  release/kernels/divchw.by_instr.json.gz
f9f1608a128dee7c8ef07288bc58a51a7c8f31cc71b71492b3ac32b3a58a3625  release/kernels/divchw.by_unit.json.gz
6c0f199896fdd4335396eb65f94123d51fa13698042853093fa6ba643f24b06e  release/kernels/divchw.ccvtrace
af3bb58014f34875dd236ba4ebf716324647fda31c740599ae7073ee2825ba38  release/kernels/divchw.log
58a541797f7a2df0a1c7528ae6a3edec212db90c7d3eb20656806f38b5c10b3d  release/kernels/divchw.oracle.jsonl
d49ef0e276498a23553e7384aef56fc1ccd568d02794b99ceadce8b51d3e24cf  release/kernels/divchw.sv-hosted.log
cda449b925f5647dd234ab61d4db12a1cd7d17f3aabd176000d8e33b3f657209  release/kernels/divtail.by_instr.json.gz
dc02363b7c60d673cfd92464d00b5dcc3802c3e205561e47244abe90b317b580  release/kernels/divtail.by_unit.json.gz
7c05f5723ad6c9bc89c0dc9f958b2f68108d436a0ebce03143025bfd94994b0d  release/kernels/divtail.ccvtrace.gz
f1ce4bbc23379fae6bcbb681d9c53b4b8deba917a947979e8daaad1bfbe8d877  release/kernels/divtail.log
75f11a75c9b3b336e446140af4579f05b46c363a76b7aab3ec88154a07ba097d  release/kernels/divtail.oracle.jsonl
1f5d3bfa08fbfa5afa076b54de9574a5ff9c401de228720c84e8495a9724f395  release/kernels/divtail.sv-hosted.log
52b51777a9d0e4ae4cc51fc3d05c33eb88e784313957081eb3c72b198baa1e8c  release/kernels/divtail2.by_instr.json.gz
476359b0892e70ae43308eeff4a8e46dcc4697bee5511a606d9f389c96758a19  release/kernels/divtail2.by_unit.json.gz
a65f4c0bb9f484920c3c826cfeccbec7787ea601cbff3a3337b0777a7290cf9e  release/kernels/divtail2.ccvtrace.gz
cc91d80c4929e44bc45ee467a5145c152bc1854ce2202cbe376ecfad93e4cc75  release/kernels/divtail2.log
b2db6b05eb6cf4a0a7677e31d0c6c2952d5cab49d353f0bb1883fe0b2a20ed14  release/kernels/divtail2.oracle.jsonl
53def9d0a407720200b5c2d3bf269fc530f893ea3ba91cdce510577e4fa33976  release/kernels/divtail2.sv-hosted.log
de2ce29962c05632172ee0075af581c36dad033caa5c2ccaf7d2dce29a2bce7e  release/kernels/fence.by_instr.json
dc56d25210852b7cf6cec86c4545cb1806b103d19c0224b9c2d77e6abd040ce4  release/kernels/fence.by_unit.json.gz
8d45c43d35fe35b60f82618609e5bbac44651e46c89eafa2a939628d987095a8  release/kernels/fence.ccvtrace
14c167889327394ef24160deaf07eb6123dbe55b5e526263f6bb008bc6c7e746  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
17e646d7eee62e0477cf6887c419ddee32e08e00e996c88668cd496ff6c2545c  release/kernels/fence.sv-hosted.log
ebc6f8f14ec6cfd52c33b3d674c73169368b7367fed7c2ef71fd4d7a027030c0  release/kernels/gather.by_instr.json.gz
42524506284b6cdd1054975c8057a7e8a9e2dffb30b7ea184fc0d6c384aded43  release/kernels/gather.by_unit.json.gz
0806df9ad2dd4ce798540413802e2c9dcdabe207181b5e548049b7fe7193cbc3  release/kernels/gather.ccvtrace
50799a4320f418e946521fca2be118dfd2491255010e240f35ee0bf9de0eab70  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
4175c09057c35183f1156ff1b234310adb3a84981bf64f7daaea9991087997c1  release/kernels/gather.sv-hosted.log
84cbc07ee9bed335965c0c8a964dafba54b81d396382a51b591f70c32e595499  release/kernels/hit.by_instr.json.gz
8da14e607f723b76363a205a2e532d982ec37819d6eee5df2c44a68dcfffa46f  release/kernels/hit.by_unit.json.gz
7687fb85fdb0977c716fbefbff692bb62f78b98265b28fef346ba4a648fb0382  release/kernels/hit.ccvtrace
12e386b56e426f67f96eb396ef7472ae8eddeb3103e59e42ed59832493f2e169  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
89affefc3870f8fb5535d6b0b91f8333b825bef67f9e682b18aae2c4c7fe8653  release/kernels/hit.sv-hosted.log
c9ed56b012d04c7f54bb7e6821654805159c55bfce068b88f49184aa217aeeff  release/kernels/lanectx.by_instr.json.gz
1a78c4695455fca6b367e09396fd75756928b28cfd5303e32392e63b1a4549d1  release/kernels/lanectx.by_unit.json.gz
b162ada7833818b7e08fe274277216732804d4b5d8563e6b252c3910bd0ad6e6  release/kernels/lanectx.ccvtrace
d0e79d11a82385da9a4f60eb9bf5ff9ad4dd7541f5b9a2ed48290363fb963ea3  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
371f2682721d6d279a8151df901290722972475b239216d8bb0683cfb5382bc7  release/kernels/lanectx.sv-hosted.log
c0877a74c6889bb29633aa8ad1cf452814828222869e1c7a7573fe9191673aaf  release/kernels/lanectx2.by_instr.json.gz
2d5a79fff404c2dfdf982ee9b575afccec2e6abab45ff6e12642cdf7f14a7eeb  release/kernels/lanectx2.by_unit.json.gz
93f85b0e51aea7022e5263bed972fb4b57078e88abfd57af5bdf2528f6d0e0ce  release/kernels/lanectx2.ccvtrace
11a5c998dd97f22e16c738028c2b507ece94c767cab73160373e2e996172d6df  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
ec088ee52246cee4bc6eaca576c56d41be61a61c30573ca8e21ad5f92ee98745  release/kernels/lanectx2.sv-hosted.log
90625ba2c854934e784e84a59d2b2baa341f9b3f8404e52b1cbd1f854148255a  release/kernels/late.by_instr.json.gz
505f7a35ca6d0dfaef43da1f382e8592aab16c6c976332ae93a995d3720f7dd1  release/kernels/late.by_unit.json.gz
05b3728448dddb4f915a0591e60ee81e28e72f0fcb3f98d4d6d956f55a801141  release/kernels/late.ccvtrace
85e82e38e403a5431933b8e208d603d5c0cb50c73bd157d3c78cc3242c2cea91  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
b6b555ecaa56fb36c2c485062b096844b2fbc72c4baecd41da537f7519cf734e  release/kernels/late.sv-hosted.log
8289eec76573bba86764f0c64e1c230fea89da8fded7815b29868da769e1ddc8  release/kernels/ldpar.by_instr.json.gz
c2f7d5e47f7862c5f7ed445b1c2242ef5c79ac8f405e73724e5619e84f3f8518  release/kernels/ldpar.by_unit.json.gz
16cd72c4936d1ee0b6871f39c98c68faafb2a105f5431ecc6de4d2c23ca41810  release/kernels/ldpar.ccvtrace
90382c482f4f2812a542cd102d32af6834da5f65c948b028d86b32498aee8608  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
45f08ddfa585c6d24c4c58f1328fcc9eb2dbb235735913fc9ac9db8901f481dc  release/kernels/ldpar.sv-hosted.log
16fcff2b4fbf45a177f2f871be17ff85add2feb2da5b98fb60e19f4805075c61  release/kernels/lnorm1.by_instr.json.gz
ec495db578863007b6274236e5fa5101bc55115550f534426e82c4735f243810  release/kernels/lnorm1.by_unit.json.gz
ed61758ab7f923980613409065fc2ed89def194163d6ffa4e1f78900e39b282f  release/kernels/lnorm1.ccvtrace.gz
94c4cd3962d536dcbd53fc7f0faa968638939880185e85a1921ace0dea01891b  release/kernels/lnorm1.log
a8d85811af988a1b9fc00db1517300af3d93ec8e589e403d3b9113fa9e0ffc86  release/kernels/lnorm1.oracle.jsonl
8ba11c05f51451335cc426aa86641f6dc8523b918164b4f8bc6aa986c4389138  release/kernels/lnorm1.sv-hosted.log
4ffded297551fd864b9f8462b02495fe15991b81db3a767d768b01d7b1ae5f21  release/kernels/localsp.by_instr.json.gz
ce89577cd0a396f657c26f25cde27fdaa300d5124504fb48695befa59e0569ff  release/kernels/localsp.by_unit.json.gz
f7980e83cc0b710b2ab7b081357f320f1a7c7c6fade8dc4eaa026969a9a379b1  release/kernels/localsp.ccvtrace
b98e7506d69e9ee37ac34d779f285646a5762d1b1c4e8d0062cd5240c9b721d9  release/kernels/localsp.log
55e3c9f36e7f7d38c0ddd38903aff4bb4509ae862015c592e6b937ea258042ca  release/kernels/localsp.oracle.jsonl
cc17caa0c848d2747c33a6ae3e06571440cb70e6a3fe03b0e3148724c88c5d1c  release/kernels/localsp.sv-hosted.log
f3d188791bd85ac4e7dc746911ad5eefb8ddc1494ab234d376f7c63e14962d7b  release/kernels/loop.by_instr.json.gz
2642fd9cce9e8862672670d0a341767bc09cb5f0eb09685cac43990a32a02506  release/kernels/loop.by_unit.json.gz
ebd47650a7f2cbefe72788bdbc8c3fac655a3ae9373033a0e3276bd24dab1155  release/kernels/loop.ccvtrace.gz
0def49bcbc7d8ecf64ba9af612e929afe69ef8babe9d3ee051b5d1eeea088788  release/kernels/loop.log
03ce5920c06c93e93516d8e53c3f7169f14e3593de204eacceffc0b8a3e32016  release/kernels/loop.oracle.jsonl
eba329a1f0dd0ca1a27ccceab65ba13ea54d6737ab89bf4b5ebce97d1606bd72  release/kernels/loop.sv-hosted.log
4abffead4e10aca5e9fea59e39f13f6e98960a490d3e8b0550d33c708e45340d  release/kernels/merge.by_instr.json.gz
aa41e73609b21ad95e2c7acfd5edac40206357e397dc6b6e27042037187cc85b  release/kernels/merge.by_unit.json.gz
e33e8bcbedbe72d282d357cd854cf5aeee9e95dd68cc8fc67002d54c08da021d  release/kernels/merge.ccvtrace
af8001c08140da818843ea9c4cdffaec3f073a8b01af9df07b728d18a1f01dfc  release/kernels/merge.log
f96d28815f8756b1f5a45ded53e6170883d2dfa10f9eef0d14b8050b1318164a  release/kernels/merge.oracle.jsonl
a28f55c5de8354151c506f49be1870ab5bead340179a042ab151a6d99ea55958  release/kernels/merge.sv-hosted.log
f3f9b4cb67f0a8fa7ef60d7eb068da8230940e9e0651e4eb85660915d485827e  release/kernels/missrun.by_instr.json.gz
f43e14a4567fd59fcd2add54eb7f170b3adc959e5c6a84b6352d1db6a8d8922e  release/kernels/missrun.by_unit.json.gz
d409a52e390cb0dc7b68ea23ae11771d06fbdab666f7ee485e98f2be058ca9d2  release/kernels/missrun.ccvtrace
b9aac843619de2bbfce2e9f22d8444bb8151935e599e1b4f226b7a148b7a684b  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
efcfa4d26f6bb73dcd0c72a83c1491c1af2e13829187316ad8fee78e31b15ef0  release/kernels/missrun.sv-hosted.log
148560b6ab089d8ed4f0cbc64eb363862c2f0888ede99b6313f3723c62ed3fac  release/kernels/mload.by_instr.json.gz
fdf6169b3be2a1076f399951b272ad2902e62dcb012f90f908091093b3b329ef  release/kernels/mload.by_unit.json.gz
9af58902ed53ebcf6a70eb19ce109dd73072b971579898a196dfea9367ffd937  release/kernels/mload.ccvtrace
f0c75f6b20f21da2e737f176507f1eb1b9b66c2f1a9e426fb59a29733bfca511  release/kernels/mload.log
8000e477b9a95dfb9f0af964e8346acb9d36f1358fd06ffc4ff7cf599d2b8868  release/kernels/mload.oracle.jsonl
36d26843d62d1fa62dc643454d1fcba6a2c625e3fb1de3d5ff0e22087d4e2df6  release/kernels/mload.sv-hosted.log
53b9cb29150467cac19954bbd55cb4ce149cd7c02b766ad61727ecfb63e6b7be  release/kernels/mlp.by_instr.json.gz
f3ee70edf945ac3bb842585f467d9bdcdbbbef46c4b89506ee5f9692afbe8c83  release/kernels/mlp.by_unit.json.gz
2f44f8bfe7e351ef5433a48b89c24846ecc657f34b88fbaac0262c8dab8b4bab  release/kernels/mlp.ccvtrace
b511526b4b1205659d14fe576dd2a3076f28bd63af27482b6d3b9c2802819a02  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
7dd8dbee47dc07d0084c351ab6ce982ef2ad9f68c05f719cce255f56c12a625b  release/kernels/mlp.sv-hosted.log
e73bf7a6ba8a5310af009544e7e508cbb6e276d278d65f7073c531d31cee74ff  release/kernels/mwmiss.by_instr.json.gz
f72020995108a58105ad368fa7a9fae75e7dcf33d6351567d8d82dfeac24743a  release/kernels/mwmiss.by_unit.json.gz
6e6c423f30f23ce20b625f3aa51d1d39ec619d91108461b6d11ff280ec18671e  release/kernels/mwmiss.ccvtrace.gz
dc1453833388e44ab6a1f52646d3ff45c6426b60fb9536fe9d8fa2fd6ea2c432  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
e7356230256d3b818042c9dbe37a981ded28d6937ea5ffc363de5439c0f3033f  release/kernels/mwmiss.sv-hosted.log
fed575ac61949ab5a1f190d2c8eb72c86b750ac654893a9c21140719bab5e785  release/kernels/narrowadd.by_instr.json.gz
6655f6b10c62ce9f5cacd942f8ac7982ce546b2d21be100146a6a57ab3276944  release/kernels/narrowadd.by_unit.json.gz
26fbdc56511c6c08d54325d42b147fd9138809fa46b420d9b48a78a4542b0e7e  release/kernels/narrowadd.ccvtrace
b3ecbff96c6b5316409bbf59efad9fcac8c0a433ac6709c8e19766d397ea1088  release/kernels/narrowadd.log
40a2cf629853dd404bb06b4a07e35abde3d12efc13f26ffe28f923daf2994574  release/kernels/narrowadd.oracle.jsonl
664b5d1b21aee03c3eed2fcc2ca377c57db1009201b655346cf541df647aa0de  release/kernels/narrowadd.sv-hosted.log
cdb7377233db4c38e71012a922ba6c35ce177a3a3ffa179fb3fa9021fded8b1d  release/kernels/pgcross.by_instr.json.gz
4de76d214feaa842cf02610e7cac2eedf2dc28d8e631f3a0bad2a7ed57b0c88a  release/kernels/pgcross.by_unit.json.gz
e99cfd40592010a7058b0a61d665a6a50cc11c2a16b773cc5c5b0fb37d5f9cf0  release/kernels/pgcross.ccvtrace
cea7f1e3e597fea6e6eaaa38aa0d76db9ce62d15aef65526f79d7e3655674cef  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
f3ad7fde15dba24545bf00db7ff393666f3eaebb5852eb7eb99e68e69f3021e6  release/kernels/pgcross.sv-hosted.log
f3a62cb5b642f90b84b137f39df439d18849f377fcce0abeb63389a7d0ce2c5b  release/kernels/pguard.by_instr.json.gz
60a3abd7bc6a30c7478002efc374b4172644fc48b13e630ddde681fe75274b31  release/kernels/pguard.by_unit.json.gz
64e172864525bdf40f36622316dab32470ed64de67ae1c6963743805341518e7  release/kernels/pguard.ccvtrace
5820bb68f5bca42bad5fd95c633143b91640ac109d615a120f2be4e6c2c10125  release/kernels/pguard.log
690e56f1cb8d97cbf67124b7dff3ad0a90cb8981814cd1709cf0cd0e035b3bd9  release/kernels/pguard.oracle.jsonl
fc2398381cf68fc4ae97e80509638b28fbe30254f1cfa9c4d98cd6dd36be2230  release/kernels/pguard.sv-hosted.log
9e39c8d658fb80bc6b55e28e6a5b55d70590d1b70edf40bdfd25b644500b15c4  release/kernels/plog.by_instr.json.gz
3ab2d10968f342dc8be57c7446669eff0ca10b75bc254b4358f3a10c938f6139  release/kernels/plog.by_unit.json.gz
c9386c501ef78c2bb932d1376a16bb3945eb69e4a4942591e585cfcefcb444c2  release/kernels/plog.ccvtrace
b112ae2e66fdfe34e9f1047ef70391e5704b46021f27f45e65434c074d0447ca  release/kernels/plog.log
0c99915e2da60f4670da00504a6371d7d17701d4431e733a3ff8fa98a2030d6a  release/kernels/plog.oracle.jsonl
4031b372ae6b13edf5b21a9480db7c35f33d30141de0212a59f2519aec2548b5  release/kernels/plog.sv-hosted.log
8e99e4f3160b5582509123422e6fa0b322a41d8710ae4bd2dc23b2b55646ddca  release/kernels/pmovdiv.by_instr.json.gz
bcf47535ca80d83d4c0cb0a6967facf269ff9a852bc9bb4ce6c51ee13688ed2d  release/kernels/pmovdiv.by_unit.json.gz
27aa5e1bcbce2dc0dd21fee75c1319d1475e577176adb263fda3c674ced21935  release/kernels/pmovdiv.ccvtrace
996fa244c18dc87ebce4a9a927fab9e85a768ddd457cdaadf1a16fb11ecda586  release/kernels/pmovdiv.log
7bc646cff6166a51bdce03d7c1b7209e871f0a91d743083a9b910a80bcd0b33f  release/kernels/pmovdiv.oracle.jsonl
c0b1967113f7cd4968c79806c6a1206d6258abb8fd606d4cb8369b941dd8f13a  release/kernels/pmovdiv.sv-hosted.log
d09ef7854e4e95b0c1d41a12ddd581b2bf38d75ab2e6ab51e74bd9b5a06376fb  release/kernels/predkill.by_instr.json.gz
5ef2b66a4d0770ed0e9c68c90c387fe1441593d50a462dc8cce959fe77fa4fe1  release/kernels/predkill.by_unit.json.gz
2a29987a6be0f535d07af3cf8b81b2b75ded0c6124ff33315b744554a4717977  release/kernels/predkill.ccvtrace
333db6afda8b160697caf477eeee7a9fae1dfa54de8f64bc56c7caa61df64ce3  release/kernels/predkill.log
c7e0520a05c39e38fa15182cb9dce2cb4e69fa6f6ddc5114c55ecf481bfc8afb  release/kernels/predkill.oracle.jsonl
c936a335f08ddde04e4e63483b37e5a9d29d76c194785767b3aab1a4c0f542fa  release/kernels/predkill.sv-hosted.log
3be6f80d59095d76888f09b106651f883ae5bfd45e2c0351651c4f65248ed277  release/kernels/predlane.by_instr.json.gz
f456605fa2d08cf9ea0b435791ef67f5fbe0e7577c29a9cc2905ecb1d6325041  release/kernels/predlane.by_unit.json.gz
6917cd1f199c35b02a5edec1e086465e4c845d9ebd73b329553beb80d6a00d66  release/kernels/predlane.ccvtrace
b0010a8e3a7292f057c2d41e0cc22576d4ffbb9d6b48182f68dc92b0780d2aaa  release/kernels/predlane.log
c45f4177b9e84fc8a6e36b13534a0c7636eb30a3f8531847100ce5e23bf404b1  release/kernels/predlane.oracle.jsonl
b908b8e76666b616f5b7f12107fcce141d7b020834144d9dc9381b4e4922864a  release/kernels/predlane.sv-hosted.log
d12c740c6ee4de754f600b6e286f8d9dacf24340ab559353398aa31532c04ea9  release/kernels/predmerge.by_instr.json.gz
4c3acb5a995001eae9730b0f29168438ee8d62dba048a9656f9ef612e9ba9816  release/kernels/predmerge.by_unit.json.gz
2173b22dc0bffb9d1fbaece17cdcdf248be2863c9f186e1952ddf54501170c4b  release/kernels/predmerge.ccvtrace
535f49e187471d4bfceef55efe43c802c79c46d3b979aad21ab1daf7fb65675d  release/kernels/predmerge.log
6c737c49434bcd08e3e0814c8b1dbf15c586ae74f7929ba3148ddcee2c62c845  release/kernels/predmerge.oracle.jsonl
b78a262b2b91ee0e3d56abd6f12c432aa25b036df7a590a62ff18ff105f4e882  release/kernels/predmerge.sv-hosted.log
5ced10b1d396e26d462b663991f7806a323fae84f198ff072296ee8490bc3e30  release/kernels/predspill.by_instr.json.gz
ec4b87109ff3746a68826b3cc1823244d60a27bf03c80af9b2c583ad86ffa5dc  release/kernels/predspill.by_unit.json.gz
ebebe8541c7bea730fa3956cd8a98a252a8515a4776b3b5a0f0c692bad231a5c  release/kernels/predspill.ccvtrace
14da977d60aab31dfa34cc75dae0fbd2031de4ee60487cc1be64c85f5a75f6d3  release/kernels/predspill.log
b7c84c6478117ffa0f06da0e6ad1e4628e2683426a7911080810e78e06a5242e  release/kernels/predspill.oracle.jsonl
54da262323b65896198f87c62585456f9e3ad667b89d9d9dca07852b3fb7ddf7  release/kernels/predspill.sv-hosted.log
c1c60470938f95f97cee1f7177426017a2d25834a80581686efc94e34b5ee1a6  release/kernels/predswap.by_instr.json.gz
2ff35b982002077eba14982dd822599d5f6f0dcd2fa040410b622d08cb912537  release/kernels/predswap.by_unit.json.gz
7044329821f319493103fb3644e4c4c22102b877d572dc8ff430e8c663fffcaa  release/kernels/predswap.ccvtrace.gz
ac5c3269745477887935f3a65f8d22845b2e780c16b833728ba9111524fd04c3  release/kernels/predswap.log
a6d4f7ed517553816d889c7c9eeb6bcfd1f6c973fbf682ecb69f3c2de619f7bb  release/kernels/predswap.oracle.jsonl
f2f4b4ac17629096cf5b921497007255084f086a2ab2bb8cb92caa6e254733a3  release/kernels/predswap.sv-hosted.log
b79f6feb06cc87b3c97ad814368be79f8cb2d6cbedd140ebf509a533f88e7ac6  release/kernels/privwin.by_instr.json.gz
0ea4f146de072c95b6f0496d420017d2b00a73e59c589d15fde27f4a00e81224  release/kernels/privwin.by_unit.json.gz
7bfc1352cf27e79065f4f715ce135622931560a9c9b1ce9335db8e5aff8a5818  release/kernels/privwin.ccvtrace.gz
f2712fa83b87aed0d02a404e11c032e43e910579f3d583669b20dbdbbf3b3605  release/kernels/privwin.log
861f686fc4480363472908d679d8815e8c957d768e7ab32c826930527b0fb7a8  release/kernels/privwin.oracle.jsonl
2f3d0e37d14797e67737b4ea3edfca7cf39bd6afcb9ffad694e3a40441782453  release/kernels/privwin.sv-hosted.log
b8d54e9b64d408e993d065c59a14c00ae8d9068bf1e6d590c17211d05a5af47b  release/kernels/provswap.by_instr.json.gz
4b561a217ce677adc0a512aa1b4860ca1f7642c7c0c2eb1b3447d12dae1441b2  release/kernels/provswap.by_unit.json.gz
53009f6f021d0b1e31bc0c8c66575d4f91217a7ded441538d5c864067705f9e1  release/kernels/provswap.ccvtrace.gz
74aa2661601c2dc3ae255c4c5594f550bb645f59eb0c1b2a38db7e1adc47e64a  release/kernels/provswap.log
c9c32a793d54cc7401477f582487f7e8b345b2669a75337b8d6327120d98e5dc  release/kernels/provswap.oracle.jsonl
84aa873fb3169c8a770d25e2cce122242e28766a7b49e4ea3b44dc46a5c03996  release/kernels/provswap.sv-hosted.log
9ce162e913a7afade9a4e8cac5b33bb11e300dc71adb3ce4a79954f3c569def8  release/kernels/retmiss.by_instr.json.gz
811a49733f895ee5e7a6817bc4160e0e01a6b931cee7039bdc8baddbf00fa263  release/kernels/retmiss.by_unit.json.gz
9b37cbf44cc22fd3a61c83b6eee3d689db4dade8155e381edbf71d152e599669  release/kernels/retmiss.ccvtrace
3163bf04287c21fad5b056762607f61e740ceada0d0a63aa63b6ad544f6a8bff  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
9fee716f17da58174c10022eeb67f351bbecf18d077b076210c65c186f65031c  release/kernels/retmiss.sv-hosted.log
515d420780112f58cddecaa0eb888f69facd3ba9060fdb5a9274222cf5b7dae0  release/kernels/roconst.by_instr.json
510ee5ef05a56348ae95d305d28aa477a36856b6121cf39fe1056fc6bb496b7c  release/kernels/roconst.by_unit.json
e70af4843c46854aa941c2bb8758583ff1ea070b0bf3c7c571e328f7802d0d0d  release/kernels/roconst.ccvtrace
8ba1de7656d4ad2ad6bf15d3427ec3993ac1a4812f6de53057105fb821af98cb  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
cd862884e03ff4c46b3bd35b0ebb0f1750556769c734b0bf1a6f0bcf0ddbd205  release/kernels/roconst.sv-hosted.log
9c0df559708413f4cc9404761551ea8976b31939e2a060a794d918f84211ea6f  release/kernels/rogated.by_instr.json
0f5e3605261379be513c7f6b29d7e3cc29aecaa41df33c37384e556a29cb963f  release/kernels/rogated.by_unit.json.gz
ef35c939edb0612dcac81db8348efbd45ceb5e2f81b3d0fed52d90de6d1f7319  release/kernels/rogated.ccvtrace
716246250df4a11e787012228d9177a8bf0537557a72412558c46381449ff053  release/kernels/rogated.log
7cd02bd4cceec5a044d6b4d6a80df1e68ed0ae71b0b2a953143636d5b809ea6c  release/kernels/rogated.oracle.jsonl
9b61cff53c48cfe1046203f0b46b45067ef8387810f861420b0368dd821aece1  release/kernels/rogated.sv-hosted.log
ec687a0bafce9cfaa7078ea4d72686d87e62f17437c4d6a94a6adff74856b705  release/kernels/rokill.by_instr.json.gz
afc7bced7191f9590da0e725ec150d32194bbad14411a2f0a80a37e7ce0acd35  release/kernels/rokill.by_unit.json.gz
5d2db181a04c8ac8a04a1471b73d6635fd717239089cb28068d4ca891d8fe821  release/kernels/rokill.ccvtrace
b5913ca627f87b16c75fe78d3ead383b00d0aa93fb0f1c98e818c5d94563ae72  release/kernels/rokill.log
94efcef96af469a512d346ce61623980fe86383188eaebd55120f716db596f14  release/kernels/rokill.oracle.jsonl
ec106b80db0f111e4b1ad371d0176e4e5e54bf1abb5f6b3ba306e7cd7b323607  release/kernels/rokill.sv-hosted.log
3c674cfc81a815eda9503de5cd87ca8cceae514effffa8844f07364c4410aa90  release/kernels/rokilllane.by_instr.json.gz
4d42c61465a39f694ac46c1cb0bbbfd5765450c78fe116da82b21cb6008a0dc1  release/kernels/rokilllane.by_unit.json.gz
c9e22ea861c65366af2dead7c5f38888d9a01473f74a95a94df5a3453b136363  release/kernels/rokilllane.ccvtrace.gz
7d21eb4563bf3ee9243118aec05b5c514e70f0e2f59bd68657d1280c437ff9d2  release/kernels/rokilllane.log
f5ca6e666eff2f44894df74a291b43b3c0e7be0a63a47d795fdefd7b22016f45  release/kernels/rokilllane.oracle.jsonl
b9844476ec2c0515823fda62aa1227abb3263966eb95136139525d16f42f5eec  release/kernels/rokilllane.sv-hosted.log
3164ddfe5e80c74eca2f60c94770958f95ad7b1aa623194dbfed06f9ad06fb25  release/kernels/rolaunch.by_instr.json
f48824a6044579e22fe5adf8cfee321ab6d0cef1f0af1d72af41ccefe630b2b4  release/kernels/rolaunch.by_unit.json
019f9e5e41cf3fc72a09d90f9f170714fc2c564ce42ab00c3dfeb80f4e71567d  release/kernels/rolaunch.ccvtrace
98ffbbc8b0c49e0b67a2f68c617c8420c55e8c767817d09e4528a811f8f6f192  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
c2cf3e1cdf410823f5fdf7f4e6c4b90fb615e3df432a4d493b60985ffd0aa18a  release/kernels/rolaunch.sv-hosted.log
515d420780112f58cddecaa0eb888f69facd3ba9060fdb5a9274222cf5b7dae0  release/kernels/rolimit.by_instr.json
ae906cf8c285ae275f1e596ce1f3006fa0f5b43f5cd2ede527554b882c05e915  release/kernels/rolimit.by_unit.json
374136578aa463cd1bd46ec8ab63286a68c2802968b94c859b51d6d1e4404b84  release/kernels/rolimit.ccvtrace
3a2b97d6233a59ef99b13893c373d51a3ab2f88c7d0c7a1cdc807766e83e1536  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
2de1101180bf6f5dd0f1528cb8d7fe9bd7a895282e4931586d5ef85469361a85  release/kernels/rolimit.sv-hosted.log
235008446a29f237596d33583413b9db948bd26705629a57d80b8db599128e78  release/kernels/roload.by_instr.json.gz
15506c994decdca8783ecb68d982dfbb1e8cd2b9183d62d7a71a154bf87b572e  release/kernels/roload.by_unit.json.gz
e4c4a8739beb3992f58eef3867dcea9b2c6412e6b03de5415f540ef19aff9900  release/kernels/roload.ccvtrace
9bec4aa6f7461c0f4e8647cfaabae78be723c0d4e492394379c809a47e7010ff  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
d8bef50264fa0dca79f1479502ef8fab5b09848a06bbb1d00176420f1084ac8e  release/kernels/roload.sv-hosted.log
15778bcc940eff97d510d138a1cd72241da54aeb8b13269c2b746027edf5599b  release/kernels/rope.by_instr.json.gz
631d5724dab3fd1f6800b993392d7dc688e5a08c57e16862594293689c7c6c7a  release/kernels/rope.by_unit.json.gz
540f21174781037bc9929c87d2a2ad27987b69c7016b102e7a32f1ef30f3ca7a  release/kernels/rope.ccvtrace.gz
d833fa326278b5493e93829c3adcbf70886fe41c155886cdd540b146d8699cef  release/kernels/rope.log
d55f9efae392dc8877c102c01c0810e7654b666b6ede386328108164c6cf88f3  release/kernels/rope.oracle.jsonl
f67b467e1821ed23b20a056271d1ba588f9deebeb6265f6fae39218e56eebbe6  release/kernels/rope.sv-hosted.log
6cf96c9d4180bc9388714dbc5e2a3a17ad34b65b927124a12b2c5a50624df2ad  release/kernels/ropediv.by_instr.json.gz
be53e5087e307e5cd8027f6afcfd2a6440d6213a8a86481a8fb12dd100fa7ee9  release/kernels/ropediv.by_unit.json.gz
75f60702f860cab150704803e523c3b38d91b74d412ba4b2023d081494368713  release/kernels/ropediv.ccvtrace.gz
4518c594a911b25b513c5c68a1b242b6c24a522f0a6c6c7a2a69e95858aedc00  release/kernels/ropediv.log
10c0ec6ec18b7b44638c790033109198c079d07c1537bf193353ccedd00a920f  release/kernels/ropediv.oracle.jsonl
0474edffa74b568d9d27a0600fd847e71fcb690fc91d08ff60ee6cfe4901b818  release/kernels/ropediv.sv-hosted.log
83af124cf0fcd4ed8d312a4bd9a0c53e73d9ec73eaa9211f39831ad1cd12ad5d  release/kernels/sel.by_instr.json.gz
c278ae2fb0ec487168494410192c653d3c1c8a20fed57def1853d14c2551e508  release/kernels/sel.by_unit.json.gz
c1e353e49f1dea2405810d03c2a210af817bdfad44948c2027291fb31b2b6977  release/kernels/sel.ccvtrace
a4a709417930fea8151e66a09e60262acb080c34952480419eba27c7ceb59f9b  release/kernels/sel.log
87f6a81e8afa004c8039bf2f61c90176fcf29ab29bb17ac44aa016a5cc8438fe  release/kernels/sel.oracle.jsonl
3f2682159ea7f8fed3d5bb8e69c8a93ea4802ff3e096c14301abe07cebfab475  release/kernels/sel.sv-hosted.log
f48d69eb09a4bf20a9414680afc5cf1d36bbbed55da7b620b5eea1975bd8ca1e  release/kernels/sized.by_instr.json.gz
4b52a3fd504e02538bd2387d348d79ec04d1b420f3be5bc438b06376c78e363c  release/kernels/sized.by_unit.json.gz
c00f47500627fee633e51b453a6ac74008261553cc7a8c93ffdde2f0245f2518  release/kernels/sized.ccvtrace
345fe87311147d4b680655bb33c2625122341240ab800fc698f9602310f0b7b6  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
aae82f6697fea125ef88e1030fda18fcea9360b22de1f002ea193be306da397b  release/kernels/sized.sv-hosted.log
bf8dc40da8490240add98b607e5a23542cabdfb7cd73c0d6e80c1ff0a4513f64  release/kernels/slotform.by_instr.json.gz
89df3b254d97f5b7f63b895c2f194693aa0ff5dcabfd3eed00de0b8bdbcf0293  release/kernels/slotform.by_unit.json.gz
1ce8c44e3bc5a07a467cea4f6408a24fef089bc873f86b3ed566ef84deb0c314  release/kernels/slotform.ccvtrace
0002f6fcded4ea766c3516030e0fcb4bc6d7e31335e0285d4cccfc72edd23c22  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
130d55a8f3a58036a10977f67ddb53df12adfa7a1053b2b59ee5d758e32e29a1  release/kernels/slotform.sv-hosted.log
be160a5b4ef9517042c046f551e7dbf2be127330678f942e5ff7c6f36e9ed9b3  release/kernels/spinwait.by_instr.json.gz
796ee2ca030b86cbda0c7cf8c4a0f06893a880399987b4e2bd3a30fab2a233b1  release/kernels/spinwait.by_unit.json.gz
4c4585b3572820fbd2327c5c465c3b266c2d08aa82aadbc1084bf2b1bdccfe7e  release/kernels/spinwait.ccvtrace.gz
6442eb8bff82d6cd50b2b5bc8d98fcbadbe7600039537ba9025f55bbe76e5e95  release/kernels/spinwait.log
868920637236c878b33779bd450439466fc3626996a3164573dc11d437d5c709  release/kernels/spinwait.oracle.jsonl
2d73ceac9521d37d5fa618d77246bd4cf0b57e86c23a9be640505bebe9c44e2d  release/kernels/spinwait.sv-hosted.log
d026ee9e78c1c0169f8913a361b06d13e7081917415ceee96e1aea49d5e9b6c7  release/kernels/spmbank.by_instr.json.gz
6da5fbbffa197f31e32aeafd93a03708d4c794f19a0c43e0bf8e9d41b6bea6a4  release/kernels/spmbank.by_unit.json.gz
2c2e21df963be896f9b9d7aa0c63859370337e4aae51fd1b607d20e61eb8b0da  release/kernels/spmbank.ccvtrace
b3e048a72b714a25a9b8b04f544273305bf72877c8b430038d455aa0fb5418ea  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
f4e99108d25d304add44e8e26dea8a71ec5b6784a4f71faff8e3c4abfc4df397  release/kernels/spmbank.sv-hosted.log
dd9fd1bbd2e3c7181ddb13e45713d0b598999af010c0db6efa9a2dbbd25e9070  release/kernels/spmrmw.by_instr.json.gz
fea70653edd8e3c5624c55c7c2f1d9388e4385e515a3c0c30167f2a6f42d0b31  release/kernels/spmrmw.by_unit.json.gz
5cf88365b97aa6e6a9dff5fd7daabdbcd03bb501d4400acf24f4a01b67e07c43  release/kernels/spmrmw.ccvtrace
0c9e54885ee4aa2e5d4bbb6eff3321c0c0e68e82c792499eec716e490f73fba7  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
44cc34c900705af8d9957d295fa340b10eb7461d7dc4142c07b5c6b310072f31  release/kernels/spmrmw.sv-hosted.log
dea04092309c74f097ef778076925ddfbf4db03f1766d21d8e2946faf9599780  release/kernels/srd.by_instr.json.gz
cc649204b62dd95878e561ee41ad4c5fd7cbfb8491d441b3f9735efe03150adb  release/kernels/srd.by_unit.json.gz
677cbc684514266163cd809f64f96782e13053c4df01af2ea16830fd63f3ab4d  release/kernels/srd.ccvtrace
d7d830c9d96722327a5fcee737ccda5a510bf953e3b566cdc325fddd2dfc7980  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
56963c5c26253e3ed1e2d5e97e82ddbf9915e703742f7bbc07d368af00688491  release/kernels/srd.sv-hosted.log
96afc1e116a83353cd680c6be06cf582bce10b5a01e790b27ebdad3e5210d11f  release/kernels/stall.by_instr.json.gz
1cdbd05d2526879ba673eb1537cdcd7865fd290b31ac305c4b2dab022ad2c825  release/kernels/stall.by_unit.json.gz
62403591dbb5453ef4f3edceae34bf0ed0852213707515eee05ea636749ab5bb  release/kernels/stall.ccvtrace.gz
c930c667bc74b1ae801aae54edc1728aa59c9aae0a9355b301806c72e51a264b  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
0e79e08d65cfd69247af5177c053fdab48708d5630b45f371a3ea09e1e2c113a  release/kernels/stall.sv-hosted.log
dcd426bdf7a3d0a39da185a79b342a946f311c2db2872247543539e2d59d48d0  release/kernels/stream.by_instr.json.gz
e810846c333b241105f161071dccc4d7ae39e7de74daa2fedc38cd4ed132bada  release/kernels/stream.by_unit.json.gz
9bd9b4df05559f9982d74efaf07ab51b5cef233b04e36b506b56fe328f49f184  release/kernels/stream.ccvtrace.gz
81379ffd2d835d4a993297c8bea47cbb9ac27553b9c33743b855a487401b647e  release/kernels/stream.log
889029a6efd1eb4fe5ba22a085974ff59107044c44255cc3de5c186597612098  release/kernels/stream.oracle.jsonl
04f758291122fab0dc564c40b3f9797d4b1898ff8281b87fa176eb33ba9eba1d  release/kernels/stream.sv-hosted.log
b99a34bd5ee8bcf63f81fad89042ef02f213ef812820af1fe34297ef37ce2e09  release/kernels/swap.by_instr.json.gz
7b5f4806777b050b4daaaebcb205431d2c6fe87bcc7d6d0f45c9caeb365d826c  release/kernels/swap.by_unit.json.gz
9c78248ba5a4d8c6d117a7b60824c0e44482095ebb974fa0ffed0af3ed9fccb8  release/kernels/swap.ccvtrace.gz
350eccb2b58fa1ac23da28f0c27d4cea62a63f610462381b89af18c2441d75c4  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
7ef0b6869228bdf414d4fb4cc7a687ed1fb35769f10012eb3c0eca8d41968d7b  release/kernels/swap.sv-hosted.log
6a20e1eee945cabff33af71c541ce8c00c1eb76109f9478a89ec4341f273fa3b  release/kernels/transp4.by_instr.json.gz
b4bba4ab8a65d7c7951389859ee8eda02947e22f7570eb74b037c3d8bcc4af06  release/kernels/transp4.by_unit.json.gz
a476abc2691a9499a96bbafaf3a3e10e135c5f2ed42aa5be3f08eae44cae6367  release/kernels/transp4.ccvtrace.gz
1df024957ab81edd3064599b46b5e3f947016a7972ec4fc9953e8e31f396d682  release/kernels/transp4.log
06396ace3ac19677fd39c700e408606e5bdbacb24997d663bbe8872e63dd74fc  release/kernels/transp4.oracle.jsonl
6c4d37a5690374adc8ce85b6043ee24329115cc21e437b4c0705f127224331fc  release/kernels/transp4.sv-hosted.log
bdc9c7c3ba87262bcb9e033e506a56ce3aefb840b97b4c9c913b6185a541c8ec  release/kernels/unal.by_instr.json.gz
f09a163e8f1ed00a94f4f14dd9813f29e62f97e34055747a02dbe70f599d298e  release/kernels/unal.by_unit.json.gz
308079afe4d36e5798b87e802cab53051e71007a4bf10d5c19a9d89b2c4206eb  release/kernels/unal.ccvtrace
615d8773a0b9590f5cf4f9cea195b6925219e5231e236809c007b0d5e29fcfb3  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
1823e9b3cc8955f471ba9d343e54502cf04f5067406cde8945ad99c223ad8253  release/kernels/unal.sv-hosted.log
c6f4d2055d538878b5536b0fd272ba93f31f78b8a58423d56006875c301bb734  release/kernels/vadd.by_instr.json.gz
2b6fb524c523925915fe0943de9cfae19110e6f9b637739c7333ddc1c52ca36e  release/kernels/vadd.by_unit.json.gz
3cede521434ec6737539ee22eba98efc2913022412481ab17d7f40b33f74cf42  release/kernels/vadd.ccvtrace
b51a9c3dadc219ae0a1f0cbd24f4727e4e9b0a3733eb0b72761af3bfd2923afc  release/kernels/vadd.log
0276b6d0611a4bbcdc004ab3987214aea138245bc7217504147331689a9c0880  release/kernels/vadd.oracle.jsonl
922209b72d6ce28e2fc2f4c6c3ca8286a6e4c21bf433c50106df737dc03d85b6  release/kernels/vadd.sv-hosted.log
bc6c5e26735e3e97b68661dccdab5d25986e04cd99f8140652548dbea5ac60a2  release/kernels/vadd4.by_instr.json.gz
ffa62f1a724a4d1f96d1e5ac212141bf051b42df18f69c5274970b57ce74c70c  release/kernels/vadd4.by_unit.json.gz
6e437882da900274305e914eeed39e0abe825feeabfe08d7da71d1e42688f380  release/kernels/vadd4.ccvtrace.gz
26e3fe323cd5431ca363ca087e2058e1a5d91e782f59c6672d381a2eea4304f4  release/kernels/vadd4.log
225aa18fc9f38aa9ad615aa11de254337d59fa705877553d873062c68366e0db  release/kernels/vadd4.oracle.jsonl
5dc3cc4bc5ab6e0912e452bf44e3e29da0857976ff0dd162b506f59b495d33cf  release/kernels/vadd4.sv-hosted.log
1c29ae9655ffe3aac0255c2d33dce5dd746a6c4c91446306f75187f72331cffa  release/kernels/vadd6.by_instr.json.gz
b4406a713b462583a8e4504699df711d88bd057ccd653df809a76f4a5912494e  release/kernels/vadd6.by_unit.json.gz
ad9feadbfb5c958ad8b467674882420cf10e71e09bad5a61ab6bdb5b26ac9373  release/kernels/vadd6.ccvtrace.gz
c316ff4b130d6c2e8147fe8ff64c9d81fd4336be361621d2f03a2f6da07326fc  release/kernels/vadd6.log
10335385a8b6359c5e8310565561a4a5febfe318ef4ea0a6e537be2d372c54f4  release/kernels/vadd6.oracle.jsonl
5c21ee45e2c6b510c6e10afb657a00c64978bb08ba3bd80d16638e8307462ee9  release/kernels/vadd6.sv-hosted.log
ef11052a9d5889c26974dbcd5fc93468e18041704fb553dc758aeb959e34ea5c  release/kernels/vaddslow.by_instr.json.gz
9eebf71fdfb97f97f1bf865488f3fe81425de858c3ec7a00fa56c6463d356507  release/kernels/vaddslow.by_unit.json.gz
80ffb5bfa092cc83d04c19d617cb9a62cb9a7c0fc2b1ada681a21908f4d567e5  release/kernels/vaddslow.ccvtrace
244326c28ecfb5e38dce8c824816e1613708ada44b30b61321da8f8b1b01efc3  release/kernels/vaddslow.log
e9e6218e8b8450e9f9ff6b39d659c994a1e51c527a0c5bd10d18b5658ae0e344  release/kernels/vaddslow.oracle.jsonl
81fd38a75b1025cf2acf33c3e51b61ab835ffc5b8af0cd910a73aaf98c1564fa  release/kernels/vaddslow.sv-hosted.log
336729c452aea3ecd49f88711d60b0ceb4f8f1b25134b14ba60976c500ec40b4  release/kernels/waypred.by_instr.json.gz
e8af34dfc276519ab09b9300360daa56971e2ad3a8707e383f3b90eb005907e7  release/kernels/waypred.by_unit.json.gz
5f77752096e2dcc903f2be1a841912ebc3fd3117ec67d3c38f8ea0e597bbc1c8  release/kernels/waypred.ccvtrace
f00bb15f2c0de15d89544fe85e6d951fc7a634fa8e9a1f486c008591f76be095  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
576c870b456b86ef540a1ed66821663e603a595083c35972629443bc4d422597  release/kernels/waypred.sv-hosted.log
0e761c382c02377a4e5d2da07b9ec2c1fd82ba00dbdbf3132213055efe8f6992  release/verify.log
692e1dfa6d6d734c6a09e89cd0ddf512135aa1a8b07c26617faf360b865e49e3  release/wiring.txt
```
