# Snapshot snapshot-2026-12-03-58c6af1

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-9eb50716-lecnjf` at `58c6af19996d179c12b93bc58af2db7544261d70`, and this branch is rebuilt from source by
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
| Source | `ccr-9eb50716-lecnjf` @ `58c6af19996d179c12b93bc58af2db7544261d70` |
| Built | 2026-12-03 (UTC) |
| Gate | `tools/verify.sh`: RESUMED PASS (26 of 29 sections carried over from an earlier run of this commit and tree) |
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
8c8d57cb52b892a0a757192f2f733ae6fcea40eadc8afc0252ec8b30a27ffe3b  release/kernels/addrhigh.by_instr.json.gz
b7fd9a8fd37927fdf83f7bd14e4f786213df79409c35d0356d96975aa4dbe104  release/kernels/addrhigh.by_unit.json.gz
9181ff8f1dd22046f25fd39a23b429e024b7a9e0a72b795cacc44031fc439370  release/kernels/addrhigh.ccvtrace
95d2682ed2a92d2a287dbdfbff196df306c18ade8a082cd1f53244a118fb0f79  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
cb5ee7842aa65dd6f9eec6d08bca38dd7f535fad1fb09fabe2b997e1878729b8  release/kernels/addrhigh.sv-hosted.log
709046b9c053cc974ed05cd6bceceea48589366efe6e64d276104ceca035c444  release/kernels/addrlimit.by_instr.json
0150bd8da4e9a7f91657fe6d64ec47e424ee75804137b17b817fcc08d6ecfc9c  release/kernels/addrlimit.by_unit.json
23f44087209e9a164fc8fbe9c598be1c7a5eb1807cfed177067d9c7dfaa78d62  release/kernels/addrlimit.ccvtrace
8d96df8113c95d9f03d637a5640e10b695074ce299d5a8e2d22dbb1bd22b3a08  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
f3a13c6b2c637356365cc58385c3712b68d277f8aaf98a706247221cc4c2d878  release/kernels/addrlimit.sv-hosted.log
649e676e040a8d1a45fd80869a16d96488d5cf2151316d95d26d7c1225b73f9f  release/kernels/addrneg.by_instr.json
d5e24b9479d7faedef34e72860cf76b022c9f3810b11427f950a25380be210bf  release/kernels/addrneg.by_unit.json
9147be3d417393e3f05e09f7a89311061a0647a731d06492d85b017549c63b2a  release/kernels/addrneg.ccvtrace
a64d463d3775c643f7c54e91d32117063a4733a6aead87dbed62c6d9fd0d9d28  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
02dd4ddc62a5004a0abf3b05313dfadeea7689e3cb390cdd4e1edb94aef70ad2  release/kernels/addrneg.sv-hosted.log
1042e5aae1a0fb4490fd4b00e11dd960568c886e5b06984a964cce7802929611  release/kernels/atom.by_instr.json.gz
76911cdfa48e63b6960364239caaaee9268d280632f6b1e00a1c787f69fe6312  release/kernels/atom.by_unit.json.gz
2914845a88de086eea304fd57ed2e9cb8b9a78b186853ade336d6daf9d7663fb  release/kernels/atom.ccvtrace.gz
fa5e1df57582690de1c41693a81e33d24eee42c86ed5d4ce9bed77dc5b9e2a75  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
dafaa5bbe1af75e14c514a89679fea220e6ed8d7bab3a60f4194ef7fcc71cef9  release/kernels/atom.sv-hosted.log
ffeae9d1b32572ef40e4f29a07e38ae0ac571f9b0bfc7b5ed1e71b758b7f30c3  release/kernels/atomf.by_instr.json.gz
1678b733a0b3701485f02efa5121f59b71e384ffc3f96d6c5bf5384be0d55d91  release/kernels/atomf.by_unit.json.gz
bfb46eabdaca3adafba710663ca3a14a5c31ffb8204eb435d53adc868e71e60a  release/kernels/atomf.ccvtrace.gz
0f8727dec68baa14aff0e3a3aa9b581a473d71d78882cb4c55711bfa9aa1f03b  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
d3ca04734b6a67a399ef17cdec5b5c6d82b976e5f717f5886f7d165b81d666b7  release/kernels/atomf.sv-hosted.log
db660041f3ec90f961faee91f5768e4bf804d14705b3fd18f43d438673e65d1f  release/kernels/atomkill.by_instr.json.gz
d41dcf8a8ca3e9a8f80f614a8befdcf7ea5d2ef92a3587c13e1ad7345660a7ab  release/kernels/atomkill.by_unit.json.gz
fc20050eee5c18256a02c0af5b4d2bcf9b533449c2fef4322041c85d07f445a2  release/kernels/atomkill.ccvtrace.gz
d5c941725059e87f370f1fbf67d00c5b23c4cd5ad9dc77b2bef41adad1511650  release/kernels/atomkill.log
af49c708be9f10b75777674a665ac2bbc0e60939fc65ac2cb25ccddd030125e2  release/kernels/atomkill.oracle.jsonl
d4910cdb7cbfaf6619647629bd348b2368ba198b8eb52bc3be1a24e35b23602b  release/kernels/atomkill.sv-hosted.log
aa654978d68c8439aff2cca0a1a831e5e043e41b702ffe7ab5fc5939553b89a5  release/kernels/borrow.by_instr.json.gz
ec3b0a6c10b8d65637d1f79ac802f40ab21a3a28cb655a3e58c20a55ee427034  release/kernels/borrow.by_unit.json.gz
248beb5c81ca1cb4f073c2e3c578107acb5dab47e746d48c48926fcf5f272c37  release/kernels/borrow.ccvtrace
7bbae416d6ae81297240a3299a3541d8b28acbc69bdc1095e816f3f2868dc09a  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
c6993cdfb9bb3c9f5b3024ecf67c7675b2e1c7b7b93af60d8e5f6edb3d428fbe  release/kernels/borrow.sv-hosted.log
04ed1ed244c6459158fe4aeeb33356335f511a91f973f3ac0985312005733c1e  release/kernels/brs.by_instr.json.gz
c9f076f742e68d0f115b6b9335a8a54a10e814cc111f740a4fd06c3f81d77802  release/kernels/brs.by_unit.json.gz
13fd1a5a9d6fd750c8ae1c39a18603ae4cb1dc10bccafb1fe7b178d80d8380ea  release/kernels/brs.ccvtrace
267bc98bd8a56937175086e4b64dd1b4af90746a0dabf47929c0a41b1a9dbd0c  release/kernels/brs.log
e3c1cb3379580cf1aae44e8ddc8e846ef6fd661a573cfe0a8d4444b18a14dc56  release/kernels/brs.oracle.jsonl
97a9ad35062ed82be50b46362581e353efa7273786a7b912940723982256d5c8  release/kernels/brs.sv-hosted.log
7e677e9120796af626fc3917c53939a4f2d68a099e187ff1817dbd2d75baf106  release/kernels/byp.by_instr.json.gz
54ee204beb4890470a4183e983fd5c0239eae0c191de42ed7059110df2f6e182  release/kernels/byp.by_unit.json.gz
8fa3ddbf57f383dc71a9bef3a7d97d3acff11f309440c82781b210d62f5b8900  release/kernels/byp.ccvtrace
99255575f21c66da827ed800546fa1cb57f1d3e98377895845d98b23bf640148  release/kernels/byp.log
5a03dfa4f3603fef49f1e3639e74e34152ca3ca5ef8e41eb959f8323040fa2d5  release/kernels/byp.oracle.jsonl
4961582c11b364aec095f35b32b093bbc67ff09dfa1a107f97005d80dfde56b1  release/kernels/byp.sv-hosted.log
321c94cc73f99a488d980fa34a65ec2bc021f210b2f1b33421657760920f450a  release/kernels/callret.by_instr.json.gz
a9692aaa0d8863e215423bd4ea5358d2b2a74e443ccfa9842fba5a85d1e5bbe1  release/kernels/callret.by_unit.json.gz
e0ccb0f4ed109f94590d681f2550b1f206c795533b1d51f50d250efa6125b9c8  release/kernels/callret.ccvtrace
249457db28590306766236707dcd512eeb4097d6c142e33a6346bd799fb8c4fc  release/kernels/callret.log
9b1d1b50b527f732362f837250aa2f26dabf3e76e16a4794856ebd8f105635b8  release/kernels/callret.oracle.jsonl
e593a7e6417f9356bdba69ee555cd8dfed9da2acf737da79558cc52cfbdd343d  release/kernels/callret.sv-hosted.log
76feee0ccfacd7f3626744453ff3d0ea06491c69b0c88f0322dea3d405eb84f4  release/kernels/cas.by_instr.json.gz
166651edf7136e2438c5791dbca4758043ca54e42b6a77db4987d35913a64686  release/kernels/cas.by_unit.json.gz
a045ec337262dfbcdc03c545204a2abfbcc1da9c8366311a34f3dced73475c54  release/kernels/cas.ccvtrace.gz
adcac1e1b40370815d0351a0c4d72afcd17a251212dcb634878d3e182a1d9480  release/kernels/cas.log
0ab31a9443336fe5d08e1a5fa5fcba3bc279b19022f7c5007908d39d8ef39536  release/kernels/cas.oracle.jsonl
4abc94a2366f2036ded394dc0ab38a61860c5dafcd080a94998e8a2e25391b94  release/kernels/cas.sv-hosted.log
8d1c58b673b0e54de885de286f07d3ee36d3faae6382938188318897a3e6909b  release/kernels/chains.by_instr.json.gz
6e15c9943785f5e0faf894a3db47efa2feee73af08192b5499a4e40ea8407479  release/kernels/chains.by_unit.json.gz
1932d91213fe4ce3f23748a8bf7dd13500b017ea2c8cc3044859d83f895e2ad3  release/kernels/chains.ccvtrace
3546e64c378926e876446af0e4372fd679e00eb83ca3bacdd7282574c6564776  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
a05352993be694869db1be45785232b82107f6f42b35c7e973fd7d39be21cf36  release/kernels/chains.sv-hosted.log
a66f485bd34de94182587e4f4a4205392145ebd6ffaf7e45375d176add8a4035  release/kernels/coll.by_instr.json.gz
8e7af8963141d2b97edcbca49d6f9de0445d3e250d893dd9b0fca1cd06ec7406  release/kernels/coll.by_unit.json.gz
90bdf086833e9e6ff7eb2b26656e630cd40e75eec5b47e040aafd1d2e914e46d  release/kernels/coll.ccvtrace
4beadac2b120b8c020fe9ea3e62f87507833c464104a80faf6e8f4d3b5583def  release/kernels/coll.log
dd718d23c88df5dc7d92b055d8542865aa0e029118486af127312a8a578cfcbc  release/kernels/coll.oracle.jsonl
1f719c440ec8ff3942907c2000e7ff804b42bffe84256393ebb87343976ddde3  release/kernels/coll.sv-hosted.log
ead34db4dcd4a1973fee32a71826be401874b1d7848b8953ec9373bb820e6409  release/kernels/div.by_instr.json.gz
9ee112f7aeef8ae9ae10d13942af8f49b921b214bb5af8a991eff6074f638946  release/kernels/div.by_unit.json.gz
af9f05205697a35d46aac2a4feec4797c6ecd512df425fe487e27b53c97e6da7  release/kernels/div.ccvtrace.gz
2c0f4d6f5522228c011e40bb339c73af7dc8c988ac56aed245b93cf9a2b255fd  release/kernels/div.log
71a567b85cf85622631490187563de9a5661099c78a590adff4ed0a0c3d24c16  release/kernels/div.oracle.jsonl
56993dff1cf5489a8fd15107efe850665a696407f546025c380d2a799c702f30  release/kernels/div.sv-hosted.log
8eabe3e99548d988db5a704a07b7130dfd88f308ca75a7c9c50848baaf10b4d3  release/kernels/divchw.by_instr.json.gz
2e72e9b95a772ee4940a8814ac4b15e93caf2984800b99b5121188269f289285  release/kernels/divchw.by_unit.json.gz
6c0f199896fdd4335396eb65f94123d51fa13698042853093fa6ba643f24b06e  release/kernels/divchw.ccvtrace
af3bb58014f34875dd236ba4ebf716324647fda31c740599ae7073ee2825ba38  release/kernels/divchw.log
58a541797f7a2df0a1c7528ae6a3edec212db90c7d3eb20656806f38b5c10b3d  release/kernels/divchw.oracle.jsonl
c7c139b516c5f28940e660de2524a18d0e96fe55a2c451858ad77a61c21d58fd  release/kernels/divchw.sv-hosted.log
e5f57d47620ad4784e18bfd090868c3aa299e260e660f73c95c03fc4f2e24117  release/kernels/divtail.by_instr.json.gz
cdb5a376b5995a26cdcfc90441e867a13c90072b038e40d3f2d3bd7bedd523da  release/kernels/divtail.by_unit.json.gz
e43fab0775b7e3c086b7321534edb4ed684216876b29b66bf7014944f8fbcf25  release/kernels/divtail.ccvtrace.gz
f1ce4bbc23379fae6bcbb681d9c53b4b8deba917a947979e8daaad1bfbe8d877  release/kernels/divtail.log
75f11a75c9b3b336e446140af4579f05b46c363a76b7aab3ec88154a07ba097d  release/kernels/divtail.oracle.jsonl
7a64f2a40defabfd554a93eaf1cc7da9f678ad6511fd98c0c2e2710ebfb52c2b  release/kernels/divtail.sv-hosted.log
811969188883ba4588fa209d35e373ffa28020fa8c2fe4a75b7af36792dd3989  release/kernels/divtail2.by_instr.json.gz
de00973d22b1f19f9332f92be50b0ead474f43bd983c3a490f27abf1d201d6ee  release/kernels/divtail2.by_unit.json.gz
99ca78985db201166f5aa9466d755a029bff2d9ea51fc605386e686e55b8b6f8  release/kernels/divtail2.ccvtrace.gz
cc91d80c4929e44bc45ee467a5145c152bc1854ce2202cbe376ecfad93e4cc75  release/kernels/divtail2.log
b2db6b05eb6cf4a0a7677e31d0c6c2952d5cab49d353f0bb1883fe0b2a20ed14  release/kernels/divtail2.oracle.jsonl
cddfa952e685910aac428022d6d2f6e837fd889dfc83d14b0e7c748b95f6ede5  release/kernels/divtail2.sv-hosted.log
de2ce29962c05632172ee0075af581c36dad033caa5c2ccaf7d2dce29a2bce7e  release/kernels/fence.by_instr.json
4c55146994e6e9b36d01d4b6166eaa3e1a34d97d18318d6a06003404dc98c034  release/kernels/fence.by_unit.json.gz
8d45c43d35fe35b60f82618609e5bbac44651e46c89eafa2a939628d987095a8  release/kernels/fence.ccvtrace
14c167889327394ef24160deaf07eb6123dbe55b5e526263f6bb008bc6c7e746  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
25dd9f57d27ddd0218be80d900b217a48d089d2b71350ed41d9254f96dc6d14e  release/kernels/fence.sv-hosted.log
06dbb9630cbb38b066a9e8d89fbf5ea748cdaf97a9e8c1e8adcb2644dab16756  release/kernels/gather.by_instr.json.gz
11b23a826af6564bc0df99fa1ec283b575baf4229b6c46780b2a5616978e092d  release/kernels/gather.by_unit.json.gz
0806df9ad2dd4ce798540413802e2c9dcdabe207181b5e548049b7fe7193cbc3  release/kernels/gather.ccvtrace
50799a4320f418e946521fca2be118dfd2491255010e240f35ee0bf9de0eab70  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
8c27396492c6f5a3906f089a5de37fcd337bb723edd1d06fe11d76b35bfd2844  release/kernels/gather.sv-hosted.log
4a9cb5187019d4152755cadec3e09e2ad5a9193913708fedf03da61628a6d433  release/kernels/hit.by_instr.json.gz
18c9133dfdf0aa21f34ac2b667162f5f89569194806ae2288b28399faadd85e7  release/kernels/hit.by_unit.json.gz
7687fb85fdb0977c716fbefbff692bb62f78b98265b28fef346ba4a648fb0382  release/kernels/hit.ccvtrace
12e386b56e426f67f96eb396ef7472ae8eddeb3103e59e42ed59832493f2e169  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
daf060a9ac18aaebd42ad561787f96ee0e90c185c14022bc8e41778e123ed73d  release/kernels/hit.sv-hosted.log
dd2b5af4202b19049e1ea7f5537f25b4bcd9b2659768c344c57ca50ac668273e  release/kernels/lanectx.by_instr.json.gz
35e5dc5a5d33378aff229036d61b97fc5618fbb3aba9d094c674d096764db2c9  release/kernels/lanectx.by_unit.json.gz
b162ada7833818b7e08fe274277216732804d4b5d8563e6b252c3910bd0ad6e6  release/kernels/lanectx.ccvtrace
d0e79d11a82385da9a4f60eb9bf5ff9ad4dd7541f5b9a2ed48290363fb963ea3  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
1b9e5025bfed8c0e271639d14f8160bdb0af8b99b4eceae1d4e1b2ab8cb0753b  release/kernels/lanectx.sv-hosted.log
96b9bd80e2e1fa32a29d05179af6835f1ea3f68fafb936d3513f37d8fa1d52e5  release/kernels/lanectx2.by_instr.json.gz
fa46de07dc064e855160f6bab48b0dc0583028cf10bb214411b4888e40ac151c  release/kernels/lanectx2.by_unit.json.gz
93f85b0e51aea7022e5263bed972fb4b57078e88abfd57af5bdf2528f6d0e0ce  release/kernels/lanectx2.ccvtrace
11a5c998dd97f22e16c738028c2b507ece94c767cab73160373e2e996172d6df  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
4406c353cd9e4b8150bd24734955ad5419a556eef8abe5f16e489d81f44094ee  release/kernels/lanectx2.sv-hosted.log
edc9a27513d6652360f4f567120bbbec5fc663da5906eec8e87912aabec60113  release/kernels/late.by_instr.json.gz
88d1c2156df8c1e12bc1cbef5d149679cb43be90c27c9449d09b01b8a95681a1  release/kernels/late.by_unit.json.gz
05b3728448dddb4f915a0591e60ee81e28e72f0fcb3f98d4d6d956f55a801141  release/kernels/late.ccvtrace
85e82e38e403a5431933b8e208d603d5c0cb50c73bd157d3c78cc3242c2cea91  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
0d6b31c63041dab5abaf79cb22426c89782f8d4aeccd38605111647ffc8ab5f2  release/kernels/late.sv-hosted.log
23c7383e58411857b2175895ee9f7226fb0eb2172722fae4fca769285113da73  release/kernels/ldpar.by_instr.json.gz
844c5a374a1392aa6bb46185d9fb2f78a25ccf1c70d7e929f045205715bcb6a5  release/kernels/ldpar.by_unit.json.gz
16cd72c4936d1ee0b6871f39c98c68faafb2a105f5431ecc6de4d2c23ca41810  release/kernels/ldpar.ccvtrace
90382c482f4f2812a542cd102d32af6834da5f65c948b028d86b32498aee8608  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
34bac87876e31305b7f7ec5244dbabff4ede51972c3ad4ae7b7f0af0a77e3a17  release/kernels/ldpar.sv-hosted.log
9152ad42b5b183af4a9cac1093323f917e695c6172289adcc663d750483215b4  release/kernels/lnorm1.by_instr.json.gz
627ba06b7fb3cfb7f788283c59b1d0363075659ff1f0af6e91307a19865cab37  release/kernels/lnorm1.by_unit.json.gz
f845741fe2611c568777ee30f673096b7303360cbf45da293dc7ff30a3b4bcd0  release/kernels/lnorm1.ccvtrace.gz
94c4cd3962d536dcbd53fc7f0faa968638939880185e85a1921ace0dea01891b  release/kernels/lnorm1.log
a8d85811af988a1b9fc00db1517300af3d93ec8e589e403d3b9113fa9e0ffc86  release/kernels/lnorm1.oracle.jsonl
b1131a2074944e29a3537bc6e1e5f1e792dfd569ab5cf4392679a10510d1d505  release/kernels/lnorm1.sv-hosted.log
71019da37571ab4b6b610728a41a9c6d23cc4471780789ac45adc7ce944ba21b  release/kernels/localsp.by_instr.json.gz
b5b7d8c94500d3d5c28f8713b76ec40d8a7852e83424b1c66537b87b4941e7ff  release/kernels/localsp.by_unit.json.gz
f7980e83cc0b710b2ab7b081357f320f1a7c7c6fade8dc4eaa026969a9a379b1  release/kernels/localsp.ccvtrace
b98e7506d69e9ee37ac34d779f285646a5762d1b1c4e8d0062cd5240c9b721d9  release/kernels/localsp.log
55e3c9f36e7f7d38c0ddd38903aff4bb4509ae862015c592e6b937ea258042ca  release/kernels/localsp.oracle.jsonl
7454e866dc4a6064aeb58f838b8f61f1b3c3358a0025b67c012ba98b3163c62f  release/kernels/localsp.sv-hosted.log
9e95ae7bebd2e6fe06ec8471bb1cb4e8bf981f078081ef55cc11b6a348fc6559  release/kernels/loop.by_instr.json.gz
aa5e7fae324d2c83e4b2b69506b00c07063dab27c3e5c087f6f600f55b22c2f8  release/kernels/loop.by_unit.json.gz
3fb891c4eb231b1036304c0c3cdd21361cdd95ad3f2fa24ca9b0751f3bb7e02f  release/kernels/loop.ccvtrace.gz
0def49bcbc7d8ecf64ba9af612e929afe69ef8babe9d3ee051b5d1eeea088788  release/kernels/loop.log
03ce5920c06c93e93516d8e53c3f7169f14e3593de204eacceffc0b8a3e32016  release/kernels/loop.oracle.jsonl
c8fb2b8e4f59c79569e3cd119974e2e6c7a633482d146edf3acfc71d606a974c  release/kernels/loop.sv-hosted.log
8e9057296c0d7c926b7ccd31e85059b183344637a59021e1a91b2aaba31bb0e1  release/kernels/merge.by_instr.json.gz
17d9d8989533256ef98166bc4a389f9ea804a20c8cbd5ef1c820445ed7e6bd0e  release/kernels/merge.by_unit.json.gz
e33e8bcbedbe72d282d357cd854cf5aeee9e95dd68cc8fc67002d54c08da021d  release/kernels/merge.ccvtrace
af8001c08140da818843ea9c4cdffaec3f073a8b01af9df07b728d18a1f01dfc  release/kernels/merge.log
f96d28815f8756b1f5a45ded53e6170883d2dfa10f9eef0d14b8050b1318164a  release/kernels/merge.oracle.jsonl
691a029e510d37f9c98c6dbf12d6714b4e1338ec52452d9492a2366a8aa55064  release/kernels/merge.sv-hosted.log
1fb4ce45e1d012ebc096cbf83ad34f3ce614743acf18b60ee7593cd4d55c2fbb  release/kernels/missrun.by_instr.json.gz
d552e25081b0e6819237e3fb820ef6042a7fd5c83a84e2e3c5a866bee7865505  release/kernels/missrun.by_unit.json.gz
d409a52e390cb0dc7b68ea23ae11771d06fbdab666f7ee485e98f2be058ca9d2  release/kernels/missrun.ccvtrace
b9aac843619de2bbfce2e9f22d8444bb8151935e599e1b4f226b7a148b7a684b  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
f34a30dc4e3ebd73c699a35a6b7b48bd77eef8c052fcb51e38f7d3de05b1cd9d  release/kernels/missrun.sv-hosted.log
5ff9f43e93b33ab5a4fcfaabc4e27f8327f5a14ea6ec6d0e987a4dc5c1eb67dd  release/kernels/mload.by_instr.json.gz
21d045538c793634e71e6e49df31d033cdfc77f4f458f97084c763db3d5d1d18  release/kernels/mload.by_unit.json.gz
9af58902ed53ebcf6a70eb19ce109dd73072b971579898a196dfea9367ffd937  release/kernels/mload.ccvtrace
f0c75f6b20f21da2e737f176507f1eb1b9b66c2f1a9e426fb59a29733bfca511  release/kernels/mload.log
8000e477b9a95dfb9f0af964e8346acb9d36f1358fd06ffc4ff7cf599d2b8868  release/kernels/mload.oracle.jsonl
baabf0d7d2fd87cd7057e75f8b8c17792c604acd657451df5ee420dc2478c7d7  release/kernels/mload.sv-hosted.log
f525a7d1bb9ddc0cb892eb3daae7d6e654196da7cd82e426f9f00dfbcf43dc8e  release/kernels/mlp.by_instr.json.gz
c1a9a007e3acfc9cc6765802fecd9e4b0430b0998e0df4bcbb9fc9759252ac0a  release/kernels/mlp.by_unit.json.gz
2f44f8bfe7e351ef5433a48b89c24846ecc657f34b88fbaac0262c8dab8b4bab  release/kernels/mlp.ccvtrace
b511526b4b1205659d14fe576dd2a3076f28bd63af27482b6d3b9c2802819a02  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
771360e9b322f44069e6bae2e94c357587b17c89bcf625d40b44db1e0280f443  release/kernels/mlp.sv-hosted.log
a9c4fea70d9abb831a6df72b103c8ed10d62f82d348a4832a3ac48f0f45d919d  release/kernels/mwmiss.by_instr.json.gz
0f975219cc368d7dccf432fc997ee63ff4129e29d5b714824556f8cfeec4bba1  release/kernels/mwmiss.by_unit.json.gz
28877784c035d728148e0f75d702c21f0fe0e532b7ad20e5081f76ec4aa18e96  release/kernels/mwmiss.ccvtrace.gz
dc1453833388e44ab6a1f52646d3ff45c6426b60fb9536fe9d8fa2fd6ea2c432  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
1775d34f3914f7722bd794b2c92dde00d68f17a1cbd980ccecbc5e7d5b9f3aeb  release/kernels/mwmiss.sv-hosted.log
fb7c70fbd555c6ce51292ee842f7bc4734851c9835a9986ebeb01fc0575e6eef  release/kernels/narrowadd.by_instr.json.gz
ec7d3ed5ea6637d119f82038dd4136e22f260d2feea949ad9172b44c3a2a8bb6  release/kernels/narrowadd.by_unit.json.gz
26fbdc56511c6c08d54325d42b147fd9138809fa46b420d9b48a78a4542b0e7e  release/kernels/narrowadd.ccvtrace
b3ecbff96c6b5316409bbf59efad9fcac8c0a433ac6709c8e19766d397ea1088  release/kernels/narrowadd.log
40a2cf629853dd404bb06b4a07e35abde3d12efc13f26ffe28f923daf2994574  release/kernels/narrowadd.oracle.jsonl
e40d8c77acac6d5a3d930c65cf9e363f8d61d09bffae090009a89adee7d37000  release/kernels/narrowadd.sv-hosted.log
d7744166713532d82e461d4ac68ce72ac9fa0c0f857c2f0a790fc0cca3558472  release/kernels/pgcross.by_instr.json.gz
69fc916f477e744e22f85fb6e52429545c755ee718f9bac319cad6006a8e0c7a  release/kernels/pgcross.by_unit.json.gz
e99cfd40592010a7058b0a61d665a6a50cc11c2a16b773cc5c5b0fb37d5f9cf0  release/kernels/pgcross.ccvtrace
cea7f1e3e597fea6e6eaaa38aa0d76db9ce62d15aef65526f79d7e3655674cef  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
bb3dbc3adda5db97e7fcd0a57e7a64a55aaf727c6abb5edd69fb8c0fc651238b  release/kernels/pgcross.sv-hosted.log
fc8348aa8e53ec1a28d005b838275cbf6e59e871f5aa4fe892dd74fbc5047696  release/kernels/pguard.by_instr.json.gz
7b7f1a070f3aed8cfb99df8098ab88c6e8fb60433fe6c073636aeaf86c2c4be5  release/kernels/pguard.by_unit.json.gz
64e172864525bdf40f36622316dab32470ed64de67ae1c6963743805341518e7  release/kernels/pguard.ccvtrace
5820bb68f5bca42bad5fd95c633143b91640ac109d615a120f2be4e6c2c10125  release/kernels/pguard.log
690e56f1cb8d97cbf67124b7dff3ad0a90cb8981814cd1709cf0cd0e035b3bd9  release/kernels/pguard.oracle.jsonl
2481a8c37556f963c6c77cbb79cb7cd889731ab412ee8b8ffb00d9f9945d92fd  release/kernels/pguard.sv-hosted.log
0817954427344e72c02541b68aaa5897759cba69485987af6210a95b0e83164a  release/kernels/plog.by_instr.json.gz
b6d1640eced4d77904c0ebdf2462a45ecf773c8a54e44a036eb359c444be94a0  release/kernels/plog.by_unit.json.gz
c9386c501ef78c2bb932d1376a16bb3945eb69e4a4942591e585cfcefcb444c2  release/kernels/plog.ccvtrace
b112ae2e66fdfe34e9f1047ef70391e5704b46021f27f45e65434c074d0447ca  release/kernels/plog.log
0c99915e2da60f4670da00504a6371d7d17701d4431e733a3ff8fa98a2030d6a  release/kernels/plog.oracle.jsonl
1aaf1c59000d74593389065df21149575de5708d2aa90d31331bf7dcbea649e3  release/kernels/plog.sv-hosted.log
bca65109cab93ae67fffdd5e893cc45dc550d47f550fd2d3d3191a194b90742c  release/kernels/pmovdiv.by_instr.json.gz
82d53dfa873ac7d0fc7b94287e372c34c8a366125748eac27869db01788f2115  release/kernels/pmovdiv.by_unit.json.gz
27aa5e1bcbce2dc0dd21fee75c1319d1475e577176adb263fda3c674ced21935  release/kernels/pmovdiv.ccvtrace
996fa244c18dc87ebce4a9a927fab9e85a768ddd457cdaadf1a16fb11ecda586  release/kernels/pmovdiv.log
7bc646cff6166a51bdce03d7c1b7209e871f0a91d743083a9b910a80bcd0b33f  release/kernels/pmovdiv.oracle.jsonl
54e33a319a59443eb1857997cda6f2c41274d66064436c884637f32f46e83457  release/kernels/pmovdiv.sv-hosted.log
5d213f5f118d9a3f95e657a6bff7e1b593a265a76feb24859e55125718606b0c  release/kernels/predkill.by_instr.json.gz
d28624af58cb80b6317033f77fa70b849da76176feff2e8beed1c651004a3d1d  release/kernels/predkill.by_unit.json.gz
2a29987a6be0f535d07af3cf8b81b2b75ded0c6124ff33315b744554a4717977  release/kernels/predkill.ccvtrace
333db6afda8b160697caf477eeee7a9fae1dfa54de8f64bc56c7caa61df64ce3  release/kernels/predkill.log
c7e0520a05c39e38fa15182cb9dce2cb4e69fa6f6ddc5114c55ecf481bfc8afb  release/kernels/predkill.oracle.jsonl
2a15df061eb9c66afeccc0fa77d4e7259957d03a6d90c0034b267051a925d750  release/kernels/predkill.sv-hosted.log
53d7f060215c14079394ce142863d72677754775b3c140982d1936b03c1f2cea  release/kernels/predlane.by_instr.json.gz
f6cee3663954e119635291524b56eb45afa6871c156cf488e178dcf864d57c0e  release/kernels/predlane.by_unit.json.gz
6917cd1f199c35b02a5edec1e086465e4c845d9ebd73b329553beb80d6a00d66  release/kernels/predlane.ccvtrace
b0010a8e3a7292f057c2d41e0cc22576d4ffbb9d6b48182f68dc92b0780d2aaa  release/kernels/predlane.log
c45f4177b9e84fc8a6e36b13534a0c7636eb30a3f8531847100ce5e23bf404b1  release/kernels/predlane.oracle.jsonl
4ce3321c8c1cbb8cbfda24e29e664a4398fe720e0d60633e6240d2125c648023  release/kernels/predlane.sv-hosted.log
87c04a1642afb293c2d7bb773c21acbe7b638e707004ad3382b5f4c82fd657e4  release/kernels/predmerge.by_instr.json.gz
f27a54de210c2aba09e3cabe781a56d3bb7d36beffed734ac25fc43cede79146  release/kernels/predmerge.by_unit.json.gz
2173b22dc0bffb9d1fbaece17cdcdf248be2863c9f186e1952ddf54501170c4b  release/kernels/predmerge.ccvtrace
535f49e187471d4bfceef55efe43c802c79c46d3b979aad21ab1daf7fb65675d  release/kernels/predmerge.log
6c737c49434bcd08e3e0814c8b1dbf15c586ae74f7929ba3148ddcee2c62c845  release/kernels/predmerge.oracle.jsonl
14920e902a53c1de264950d39ad5f84b4336d0665bab5943b89e460500701061  release/kernels/predmerge.sv-hosted.log
370db8b85a90e401bd7db3851a46f5764aa2c44b02f69657a5280b542f2789bb  release/kernels/predspill.by_instr.json.gz
616619887320be77ee0b984c86bce11fea331db3305ee68c301e349816aee88d  release/kernels/predspill.by_unit.json.gz
ebebe8541c7bea730fa3956cd8a98a252a8515a4776b3b5a0f0c692bad231a5c  release/kernels/predspill.ccvtrace
14da977d60aab31dfa34cc75dae0fbd2031de4ee60487cc1be64c85f5a75f6d3  release/kernels/predspill.log
b7c84c6478117ffa0f06da0e6ad1e4628e2683426a7911080810e78e06a5242e  release/kernels/predspill.oracle.jsonl
30bef3aee615946071857a6a43ca954441f35fc23d3e926acdb63aabd80ec5fb  release/kernels/predspill.sv-hosted.log
9ca02e27a9cc801308ca0d44fd33ee7ebb76c1634903cfad52b61db19c8265b7  release/kernels/predswap.by_instr.json.gz
1beb06744dc87a8f44e512de64d96876ba2beca4ae32089552cbc2907fc220a3  release/kernels/predswap.by_unit.json.gz
3ff518a2bee5d8cd9d42535c503c36c8f65b39e5d011a0cab77d462fab4b4b7a  release/kernels/predswap.ccvtrace.gz
ac5c3269745477887935f3a65f8d22845b2e780c16b833728ba9111524fd04c3  release/kernels/predswap.log
a6d4f7ed517553816d889c7c9eeb6bcfd1f6c973fbf682ecb69f3c2de619f7bb  release/kernels/predswap.oracle.jsonl
e67e7244eeb61276c2c902d4c3b8a0f0424a5cf1225ecc4b4cc9eb49a3efa5ce  release/kernels/predswap.sv-hosted.log
3fc4d158f6a72c0e43a8346efcd39f941984e5b819c4eee36fe63cf05aed5e41  release/kernels/privwin.by_instr.json.gz
9e09e333637095360ede4a35e08924c53e9dbe484e0520e32658e18189807a5b  release/kernels/privwin.by_unit.json.gz
f1c2a0dae08d0a103ea3317463ce4677de055d54355929c296559413c740d845  release/kernels/privwin.ccvtrace.gz
f2712fa83b87aed0d02a404e11c032e43e910579f3d583669b20dbdbbf3b3605  release/kernels/privwin.log
861f686fc4480363472908d679d8815e8c957d768e7ab32c826930527b0fb7a8  release/kernels/privwin.oracle.jsonl
1c116a85b8e3972c44e584169f0987c7e7ec6bac93f6d3bba470daff67608ceb  release/kernels/privwin.sv-hosted.log
96bf8b75e7c0be8ec32806cb8461023561a35036586ac3486ab3df5dba86c31e  release/kernels/provswap.by_instr.json.gz
344d7c5d3ea7203be8b68f424e868b9248aac47c40cb2e33357863e81ad48da2  release/kernels/provswap.by_unit.json.gz
0ef18db92163db19503568473fa78abf2af23e148d5f2eea73c579e5baa4c135  release/kernels/provswap.ccvtrace.gz
74aa2661601c2dc3ae255c4c5594f550bb645f59eb0c1b2a38db7e1adc47e64a  release/kernels/provswap.log
c9c32a793d54cc7401477f582487f7e8b345b2669a75337b8d6327120d98e5dc  release/kernels/provswap.oracle.jsonl
b0429d7f5cb81923a34001d981ba2537bb5a2754190d8d3856d6894cd9905ec8  release/kernels/provswap.sv-hosted.log
79f7a42aef0eabc83ee2e7c8c0e1e82dcf65d43985967f96c01598a95e21e441  release/kernels/retmiss.by_instr.json.gz
42574ed96677861fac19b4eaebc2d20af54bb10bfeb8176d7c18a0fc412a807b  release/kernels/retmiss.by_unit.json.gz
9b37cbf44cc22fd3a61c83b6eee3d689db4dade8155e381edbf71d152e599669  release/kernels/retmiss.ccvtrace
3163bf04287c21fad5b056762607f61e740ceada0d0a63aa63b6ad544f6a8bff  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
e7ed8481fd64a4b7a2b1bccc370bf33ea0b46a4d74c7ea3fcddc1d47a64b2920  release/kernels/retmiss.sv-hosted.log
515d420780112f58cddecaa0eb888f69facd3ba9060fdb5a9274222cf5b7dae0  release/kernels/roconst.by_instr.json
510ee5ef05a56348ae95d305d28aa477a36856b6121cf39fe1056fc6bb496b7c  release/kernels/roconst.by_unit.json
e70af4843c46854aa941c2bb8758583ff1ea070b0bf3c7c571e328f7802d0d0d  release/kernels/roconst.ccvtrace
8ba1de7656d4ad2ad6bf15d3427ec3993ac1a4812f6de53057105fb821af98cb  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
dd4568ce8f15828e00fe9a413a8b070db812206cdccd9d8a4391d132997e4ccf  release/kernels/roconst.sv-hosted.log
9c0df559708413f4cc9404761551ea8976b31939e2a060a794d918f84211ea6f  release/kernels/rogated.by_instr.json
eb41ada1f55590ce9598dc59cabd590e404e113e224debe5dd0197573312aea5  release/kernels/rogated.by_unit.json.gz
ef35c939edb0612dcac81db8348efbd45ceb5e2f81b3d0fed52d90de6d1f7319  release/kernels/rogated.ccvtrace
716246250df4a11e787012228d9177a8bf0537557a72412558c46381449ff053  release/kernels/rogated.log
7cd02bd4cceec5a044d6b4d6a80df1e68ed0ae71b0b2a953143636d5b809ea6c  release/kernels/rogated.oracle.jsonl
f57a0b377c75219902c7563b49e494b9cf2ff4281a6000c865655e779369f3fe  release/kernels/rogated.sv-hosted.log
6d7c0cee346f15ac68b10627a64e0aeb52238365c6a84f815a35de5ee75ef4c8  release/kernels/rokill.by_instr.json.gz
e065faa2db5a419520fa738935d5da043e0148e8030bac27e3341f167460d23b  release/kernels/rokill.by_unit.json.gz
5d2db181a04c8ac8a04a1471b73d6635fd717239089cb28068d4ca891d8fe821  release/kernels/rokill.ccvtrace
b5913ca627f87b16c75fe78d3ead383b00d0aa93fb0f1c98e818c5d94563ae72  release/kernels/rokill.log
94efcef96af469a512d346ce61623980fe86383188eaebd55120f716db596f14  release/kernels/rokill.oracle.jsonl
7d166c71312e0f6258f836c8550619a0db5d2e02640821c76cc7ca5e7c1e691b  release/kernels/rokill.sv-hosted.log
30300ce67bcb77927c468ed24ac8f75193a3252e00417c1cf50caed873f5d9e4  release/kernels/rokilllane.by_instr.json.gz
4838fd8610121e8d051cf711e70fc5098b955e7fd739ccca65cf8dee6530ec62  release/kernels/rokilllane.by_unit.json.gz
87cbf6780272ca99492aacc999ba97625020a3395916becdb6e0bd1fcd4138b9  release/kernels/rokilllane.ccvtrace.gz
7d21eb4563bf3ee9243118aec05b5c514e70f0e2f59bd68657d1280c437ff9d2  release/kernels/rokilllane.log
f5ca6e666eff2f44894df74a291b43b3c0e7be0a63a47d795fdefd7b22016f45  release/kernels/rokilllane.oracle.jsonl
4f859b8289820ab2adee9ad9a98fa7b1057dd61a20beff09583b5be433360d35  release/kernels/rokilllane.sv-hosted.log
3164ddfe5e80c74eca2f60c94770958f95ad7b1aa623194dbfed06f9ad06fb25  release/kernels/rolaunch.by_instr.json
f48824a6044579e22fe5adf8cfee321ab6d0cef1f0af1d72af41ccefe630b2b4  release/kernels/rolaunch.by_unit.json
019f9e5e41cf3fc72a09d90f9f170714fc2c564ce42ab00c3dfeb80f4e71567d  release/kernels/rolaunch.ccvtrace
98ffbbc8b0c49e0b67a2f68c617c8420c55e8c767817d09e4528a811f8f6f192  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
bd6c91609559ff0d92da44277229709ace713d33732a97ab0b1613dfdd1a43b2  release/kernels/rolaunch.sv-hosted.log
515d420780112f58cddecaa0eb888f69facd3ba9060fdb5a9274222cf5b7dae0  release/kernels/rolimit.by_instr.json
ae906cf8c285ae275f1e596ce1f3006fa0f5b43f5cd2ede527554b882c05e915  release/kernels/rolimit.by_unit.json
374136578aa463cd1bd46ec8ab63286a68c2802968b94c859b51d6d1e4404b84  release/kernels/rolimit.ccvtrace
3a2b97d6233a59ef99b13893c373d51a3ab2f88c7d0c7a1cdc807766e83e1536  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
35f01e70d66c4761dd5387834a4fc5a64162b4410d6c48e09ea5ad2e4ca22c2a  release/kernels/rolimit.sv-hosted.log
baeac64cf795c94303b923fbfe5c5263145d3d1ccdb575a159f7ab930beadec8  release/kernels/roload.by_instr.json.gz
1949930bbf8461ec04448e170b205e5fd9423574444c5fac22222e30aac260e6  release/kernels/roload.by_unit.json.gz
e4c4a8739beb3992f58eef3867dcea9b2c6412e6b03de5415f540ef19aff9900  release/kernels/roload.ccvtrace
9bec4aa6f7461c0f4e8647cfaabae78be723c0d4e492394379c809a47e7010ff  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
be3844ce573d2a2b003428019dc0522f3de92ebcb5b846d4f11aff3c2a98f13a  release/kernels/roload.sv-hosted.log
32d8152c3c4f8a4629948a7a265a295b096a23cb687288136379c263621259cf  release/kernels/rope.by_instr.json.gz
4ae6c92d5f447b2823125aa7506edfa1af6a76c0e968e609263fae95efd5fa6b  release/kernels/rope.by_unit.json.gz
ac0785534a4c443b01680dd7ddc3db8a8441c97b643dd7b53ce6234cfd3d6b62  release/kernels/rope.ccvtrace.gz
d833fa326278b5493e93829c3adcbf70886fe41c155886cdd540b146d8699cef  release/kernels/rope.log
d55f9efae392dc8877c102c01c0810e7654b666b6ede386328108164c6cf88f3  release/kernels/rope.oracle.jsonl
aa3b821e8c2cc5edc34f129550238b3437fafaa1483fcd2848e0b24ca4bbcfbc  release/kernels/rope.sv-hosted.log
20cb88a6c04a2e13d53fd445e9c347ba7ae9166356b1acd17739c401640ca11e  release/kernels/ropediv.by_instr.json.gz
64d3e9df296f8f85e05a92d8c6b0724f5a1e15dfa18386c9325761049a159d15  release/kernels/ropediv.by_unit.json.gz
6c56eef92422f3e9bfe302cd876457915812c9698aee24962b978d8fd3f0f444  release/kernels/ropediv.ccvtrace.gz
4518c594a911b25b513c5c68a1b242b6c24a522f0a6c6c7a2a69e95858aedc00  release/kernels/ropediv.log
10c0ec6ec18b7b44638c790033109198c079d07c1537bf193353ccedd00a920f  release/kernels/ropediv.oracle.jsonl
baecc836e60bb5d594d578854c53bfe7b8e137b0e97a57793e0fb118e567a63f  release/kernels/ropediv.sv-hosted.log
92b7bc1962fba461c82667615aa5a1a4013043a8ad94b29f7057b117a06ff1af  release/kernels/sel.by_instr.json.gz
1e9b81f3dc6a99c8cc8fcb665136528808dd04f163c8b13515f4ac5df6519096  release/kernels/sel.by_unit.json.gz
c1e353e49f1dea2405810d03c2a210af817bdfad44948c2027291fb31b2b6977  release/kernels/sel.ccvtrace
a4a709417930fea8151e66a09e60262acb080c34952480419eba27c7ceb59f9b  release/kernels/sel.log
87f6a81e8afa004c8039bf2f61c90176fcf29ab29bb17ac44aa016a5cc8438fe  release/kernels/sel.oracle.jsonl
a9b999e57ed879b4bb2eacf7819d85378abe7ba43c88bf5c7df5c0e8a5b26dee  release/kernels/sel.sv-hosted.log
5b1c8745e42af056716d6f957fd19a5d563b0b3c2ec8108889274c79b268b4a7  release/kernels/sized.by_instr.json.gz
e89eca411894889a48d3b8666b624d04a902297ce3258f4132d467767fcf3b56  release/kernels/sized.by_unit.json.gz
c00f47500627fee633e51b453a6ac74008261553cc7a8c93ffdde2f0245f2518  release/kernels/sized.ccvtrace
345fe87311147d4b680655bb33c2625122341240ab800fc698f9602310f0b7b6  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
83df8c063f2428794eda921d7ed8fa1768d9a48b851efee88ae9a8806b6c6b03  release/kernels/sized.sv-hosted.log
bd262faa12b3ff1718fa52422ba640c5fad2d7c5779e208e59dc576643e88ea1  release/kernels/slotform.by_instr.json.gz
e4d575bc326dadfb7acfe1bf8c2450b5489ab4d161849dc1954a7748aa187dab  release/kernels/slotform.by_unit.json.gz
1ce8c44e3bc5a07a467cea4f6408a24fef089bc873f86b3ed566ef84deb0c314  release/kernels/slotform.ccvtrace
0002f6fcded4ea766c3516030e0fcb4bc6d7e31335e0285d4cccfc72edd23c22  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
52e00b33f1d6104be521992a0af3765f36d7c9b41ac515f829724fc2966d91dc  release/kernels/slotform.sv-hosted.log
afdd66752cf06e1ee3f5363acd0ae3a9f092b0b15c5769adb7ac9d8e688b0dfb  release/kernels/spinwait.by_instr.json.gz
dfbd0a75cecc7d7b700fcd1364a00808170e2b02544e77de04270c7e659fa30d  release/kernels/spinwait.by_unit.json.gz
47f14fe92287f1b629a4d91d31ac2775fb8be710e7a28ed86e3316be39414452  release/kernels/spinwait.ccvtrace.gz
6442eb8bff82d6cd50b2b5bc8d98fcbadbe7600039537ba9025f55bbe76e5e95  release/kernels/spinwait.log
868920637236c878b33779bd450439466fc3626996a3164573dc11d437d5c709  release/kernels/spinwait.oracle.jsonl
829a44da242be9e775153be3acc32792854cd931dd56d24a193b4d57d6dadde5  release/kernels/spinwait.sv-hosted.log
5aab6f35b60bcb57adb1791c514fad4af4f43e079139db7431ef6151aca40914  release/kernels/spmbank.by_instr.json.gz
599c4c4148f742f3e45296399af871830a7b28dc8d5c4e88bfd2a837555daa16  release/kernels/spmbank.by_unit.json.gz
2c2e21df963be896f9b9d7aa0c63859370337e4aae51fd1b607d20e61eb8b0da  release/kernels/spmbank.ccvtrace
b3e048a72b714a25a9b8b04f544273305bf72877c8b430038d455aa0fb5418ea  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
5b91cefb8b3ced66469bb1e85653cd51cc20b87b3390caaeb5020ea83d068c5a  release/kernels/spmbank.sv-hosted.log
2b6f96a06d68b27e83543a7fffbb3f76b7a9e4d311650d35af5bacb08dd0cbe7  release/kernels/spmrmw.by_instr.json.gz
5ad07358ee5c3981df8314e061622b2dccc2703f97bd8dac420aa0265096a40b  release/kernels/spmrmw.by_unit.json.gz
5cf88365b97aa6e6a9dff5fd7daabdbcd03bb501d4400acf24f4a01b67e07c43  release/kernels/spmrmw.ccvtrace
0c9e54885ee4aa2e5d4bbb6eff3321c0c0e68e82c792499eec716e490f73fba7  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
14b852f61d34c6488285597d5c5e6d165ba50a8cfde6ba6ba968eb8a3f40ac22  release/kernels/spmrmw.sv-hosted.log
c806150de05a7d09b83d6dcb111e3e6ee67e485e7d5a27be3f422cccc3a79e03  release/kernels/srd.by_instr.json.gz
63d9a7eb5b1c613e1422a2e53d3ee9e61d86fe77b9a933b4eafefe8e7c959cd6  release/kernels/srd.by_unit.json.gz
677cbc684514266163cd809f64f96782e13053c4df01af2ea16830fd63f3ab4d  release/kernels/srd.ccvtrace
d7d830c9d96722327a5fcee737ccda5a510bf953e3b566cdc325fddd2dfc7980  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
b3628486a8dd71aea77e5b35892e04c206ef27e66add04647f2eb2c11c74b9b5  release/kernels/srd.sv-hosted.log
60a66e9346766d1260671920374cf58ef91ed06a2b63ef34016a850f6a301c68  release/kernels/stall.by_instr.json.gz
5ded383ef3dcd7deee0cb08a03907075da5d3e06c9e187249d1f257bd9dd2473  release/kernels/stall.by_unit.json.gz
4c10359ef4c84a96db4055e26d6af4b90367b9257de6cf922f25defb07162d38  release/kernels/stall.ccvtrace.gz
c930c667bc74b1ae801aae54edc1728aa59c9aae0a9355b301806c72e51a264b  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
890b3f063c0411b01ce83e4d7b45d40e480043b1d4c27651082e89d888466141  release/kernels/stall.sv-hosted.log
607fcd5bf58318922f4693cb40aec2ec2120da27288b5d2b79d232131ccf6781  release/kernels/stream.by_instr.json.gz
a7a353f37e12cea5dfefe8b693783ecad4663a02d9bc6b42326dc4d73d34885f  release/kernels/stream.by_unit.json.gz
375a2ae337a6e9e5ec4e16bd3968e95cf92479777ce1ee1bd92af298be3a07f8  release/kernels/stream.ccvtrace.gz
81379ffd2d835d4a993297c8bea47cbb9ac27553b9c33743b855a487401b647e  release/kernels/stream.log
889029a6efd1eb4fe5ba22a085974ff59107044c44255cc3de5c186597612098  release/kernels/stream.oracle.jsonl
0f424d10c52de5568e09b617e894f3ff27dc5b336db17ed03bb3ff38208195b0  release/kernels/stream.sv-hosted.log
8c2a0798d53e8b94ff326f310aee6e5646d94c6b09fab058bfed0d67c63040e1  release/kernels/swap.by_instr.json.gz
b99747fe682fadf2276c1c7851d2ef345f571aedbda5a57a54daa31cf9f97a7f  release/kernels/swap.by_unit.json.gz
5c3f19cbcc859aff236dc4cdbba38dc357ae6c1ec451dd87cb2b46f2167c06fd  release/kernels/swap.ccvtrace.gz
350eccb2b58fa1ac23da28f0c27d4cea62a63f610462381b89af18c2441d75c4  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
b7e3c134f5079da419ab3bac0b9961a39c57d537182d70018cd5341367315bbc  release/kernels/swap.sv-hosted.log
80f928d9fe3abe3556463c4129996c2de8dc1fbe3d68c6e1e408d6b7ecc376c6  release/kernels/transp4.by_instr.json.gz
10c0346af20a3dac391da05f852619d37d71cfc620198525d72ef8a0ff043ca3  release/kernels/transp4.by_unit.json.gz
aca3d8056b481b2744066f5057f2a576ca476ce039c2ec69b8b118ca4a5d2084  release/kernels/transp4.ccvtrace.gz
1df024957ab81edd3064599b46b5e3f947016a7972ec4fc9953e8e31f396d682  release/kernels/transp4.log
06396ace3ac19677fd39c700e408606e5bdbacb24997d663bbe8872e63dd74fc  release/kernels/transp4.oracle.jsonl
808e029f6c9ffe5a8b5f22a2a8a387cdc2a6c16c88435b232cb559e1094d5169  release/kernels/transp4.sv-hosted.log
9be1f34c783a77f73c2f3dbc01a06e24b35c61253b2e9fae7bf71fcff4eb41f7  release/kernels/unal.by_instr.json.gz
2df561368d6d8028877ffa6f761d3d927bd32afa7ae520d71dfb363e83efae61  release/kernels/unal.by_unit.json.gz
308079afe4d36e5798b87e802cab53051e71007a4bf10d5c19a9d89b2c4206eb  release/kernels/unal.ccvtrace
615d8773a0b9590f5cf4f9cea195b6925219e5231e236809c007b0d5e29fcfb3  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
327bb1c8578f3de3a70eb3efcdbecd21b93ef00bd48e586c518eefbb790ffa9b  release/kernels/unal.sv-hosted.log
f660dc1a27d9d332218803f0319459646c7a5f9e8395c8fa0e64cbd14e36fe59  release/kernels/vadd.by_instr.json.gz
77cb20d4c46a0ef075a35092e2bedd8b936b1fd0ac0c48eadcaf16574c8f55d0  release/kernels/vadd.by_unit.json.gz
3cede521434ec6737539ee22eba98efc2913022412481ab17d7f40b33f74cf42  release/kernels/vadd.ccvtrace
b51a9c3dadc219ae0a1f0cbd24f4727e4e9b0a3733eb0b72761af3bfd2923afc  release/kernels/vadd.log
0276b6d0611a4bbcdc004ab3987214aea138245bc7217504147331689a9c0880  release/kernels/vadd.oracle.jsonl
0225b05a8c1bae8a3d40c35b569dda5fc2ce5601d4fbdc9be036c652b0b44f34  release/kernels/vadd.sv-hosted.log
03511cf53ed6b891308adc0af5f1fc0b21c189b8fb40ae449dabbcf9d5022301  release/kernels/vadd4.by_instr.json.gz
d34bfe43370479388e1da4cd296d183222dc9a3bee8476c1eb57569ab5f4ec13  release/kernels/vadd4.by_unit.json.gz
f9bb477b693e8027e127b68b245a29f2d19de7535a454b4f4e6997af8f809633  release/kernels/vadd4.ccvtrace.gz
26e3fe323cd5431ca363ca087e2058e1a5d91e782f59c6672d381a2eea4304f4  release/kernels/vadd4.log
225aa18fc9f38aa9ad615aa11de254337d59fa705877553d873062c68366e0db  release/kernels/vadd4.oracle.jsonl
bd39fb8357c87f7c7933ac6c0a808afb96f842bb87aec540fefd8b2b1937bdb0  release/kernels/vadd4.sv-hosted.log
6288ae34c918a0e27adf9017aede6e1f56bc5e62e55f56c7a8eb539c9d96fa6e  release/kernels/vadd6.by_instr.json.gz
e99decbc5fc4dd74a75fa44fb6ffb726ff8d95d58c77e14b16df040b5031ef4b  release/kernels/vadd6.by_unit.json.gz
8a532cd92b582dd5aa448ddcb0112b5a5884d7b9c4077e803bf91d85641720c7  release/kernels/vadd6.ccvtrace.gz
c316ff4b130d6c2e8147fe8ff64c9d81fd4336be361621d2f03a2f6da07326fc  release/kernels/vadd6.log
10335385a8b6359c5e8310565561a4a5febfe318ef4ea0a6e537be2d372c54f4  release/kernels/vadd6.oracle.jsonl
517b7bad1f36f30aa6b073e44a928d9479ede2e968c79c259de7b6f813001a6d  release/kernels/vadd6.sv-hosted.log
c9ed53551597470c7a168dc2b101792ae1c62da1b09589ad36318e7393550c81  release/kernels/vaddslow.by_instr.json.gz
f21c993670a6c4307c4bb14f6d62604badb00fc944a67e2232bd339a3522566a  release/kernels/vaddslow.by_unit.json.gz
80ffb5bfa092cc83d04c19d617cb9a62cb9a7c0fc2b1ada681a21908f4d567e5  release/kernels/vaddslow.ccvtrace
244326c28ecfb5e38dce8c824816e1613708ada44b30b61321da8f8b1b01efc3  release/kernels/vaddslow.log
e9e6218e8b8450e9f9ff6b39d659c994a1e51c527a0c5bd10d18b5658ae0e344  release/kernels/vaddslow.oracle.jsonl
2fc836f341b0964c9d8976099ff97e078bb3fc86ab0f8c9f57fad41340f3ca90  release/kernels/vaddslow.sv-hosted.log
3d2200a825032193e36a6d9a08cdbdac69694884a78e6fa92de9a1a1dea2bf41  release/kernels/waypred.by_instr.json.gz
c1a253add2504ffa2553f96e1f80f00c701f19d194bd852e8938b8fc10bd4f2b  release/kernels/waypred.by_unit.json.gz
5f77752096e2dcc903f2be1a841912ebc3fd3117ec67d3c38f8ea0e597bbc1c8  release/kernels/waypred.ccvtrace
f00bb15f2c0de15d89544fe85e6d951fc7a634fa8e9a1f486c008591f76be095  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
724a4f0f0eac0736e565221ae1305c5425c09f678fa72948047bf45ebc15e65f  release/kernels/waypred.sv-hosted.log
774b648abf38fd3c1fa709178aeeb6a0173fdf07e9a02a43705f414fa0e5a8a8  release/verify.log
692e1dfa6d6d734c6a09e89cd0ddf512135aa1a8b07c26617faf360b865e49e3  release/wiring.txt
```
