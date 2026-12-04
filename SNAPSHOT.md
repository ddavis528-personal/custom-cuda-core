# Snapshot snapshot-2026-12-04-99914fa

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-b38c7f66-le34d0` at `99914fa7c847b15a590f975f1482d61582544053`, and this branch is rebuilt from source by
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
| Source | `ccr-b38c7f66-le34d0` @ `99914fa7c847b15a590f975f1482d61582544053` |
| Built | 2026-12-04 (UTC) |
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
7c3ec7661ba1ead2017c6985504dca9ea526b8b1a44972faec017031b79513aa  release/kernels/addrhigh.by_instr.json.gz
ea92b3217e969206a77eeb280e310f63d6748acc4d23a2c507a50b8fe1b30a41  release/kernels/addrhigh.by_unit.json.gz
9181ff8f1dd22046f25fd39a23b429e024b7a9e0a72b795cacc44031fc439370  release/kernels/addrhigh.ccvtrace
ad0c2f27fd59ad8313f54713d033dc767681b5958b2b331006887677e3851109  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
59a496fcc5fb775bcbb3c495e853f6c27cb45d417f43b677c4fea74e54244bef  release/kernels/addrhigh.sv-hosted.log
709046b9c053cc974ed05cd6bceceea48589366efe6e64d276104ceca035c444  release/kernels/addrlimit.by_instr.json
0150bd8da4e9a7f91657fe6d64ec47e424ee75804137b17b817fcc08d6ecfc9c  release/kernels/addrlimit.by_unit.json
23f44087209e9a164fc8fbe9c598be1c7a5eb1807cfed177067d9c7dfaa78d62  release/kernels/addrlimit.ccvtrace
b049bdbd2c40dfc85ef76e0f80042e55ec9d636e209a3e2bd6dd5c678d5d0c43  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
20d444e38da555ab998be082149a73c04076f4e6880a99e3b073282a0112ff7e  release/kernels/addrlimit.sv-hosted.log
649e676e040a8d1a45fd80869a16d96488d5cf2151316d95d26d7c1225b73f9f  release/kernels/addrneg.by_instr.json
d5e24b9479d7faedef34e72860cf76b022c9f3810b11427f950a25380be210bf  release/kernels/addrneg.by_unit.json
9147be3d417393e3f05e09f7a89311061a0647a731d06492d85b017549c63b2a  release/kernels/addrneg.ccvtrace
c5daff4b083d8d03a876798bedcd238fc75de70b526bef76c194f5b354a975ff  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
79335509d25a419df485240b15b7ab712c5789bbdd14fd1bdf48a86a2434db67  release/kernels/addrneg.sv-hosted.log
c35dc6e44bf5b6f6b31d77122a99a295fe950dba97b7a0c8d1854314ad13f8e5  release/kernels/atom.by_instr.json.gz
ca0c22a0c89ac49be0c965fd3ee0fd3f9b9c7410fa5f20a45066a26d7407b1d9  release/kernels/atom.by_unit.json.gz
5d8d7e16ed5e47ab40ce0839262d3c5bf86f250922b49660ef0dc43316a202b2  release/kernels/atom.ccvtrace.gz
a683abae762190a2ac97fe7e60e5eaa067cc3e305040d4d68e42b1b0131465f5  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
34c365992e74e154bd14e19c0dfb57ce8731cc412822f8f467f9e72d3dd0c71a  release/kernels/atom.sv-hosted.log
140a051341e42005632980c6349eede55b08611dd19ede8df8f7cbcb79965591  release/kernels/atomf.by_instr.json.gz
8add7ead7e3f7e03c9fbdf2f8ae4b3d622c8fa5430eda21012c1ac4c082a4639  release/kernels/atomf.by_unit.json.gz
1c309c698fb9b8cc4f57cc3322e9739680aa29284dea781b9120011c6826057c  release/kernels/atomf.ccvtrace.gz
c136783408d1b75c4e7b2f35896f335ea9618d9e5c08e9edae539cd7111091fb  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
4bbc93174422452b2fb12708524239f8ba43b4a945c06e82bee0eda6046a2036  release/kernels/atomf.sv-hosted.log
b1fe3dc872af3b5f910cb31743f5b4d9ac77031591f62c421db44953f28c2345  release/kernels/atomkill.by_instr.json.gz
af347d80acc4b70e3011c118ecf5059093800738e0ba39b517534bddabbfd790  release/kernels/atomkill.by_unit.json.gz
ad025905b32431f3117f17b57555b443798bda66827158a36576fdde106cd5e1  release/kernels/atomkill.ccvtrace.gz
64cbcb127c716ee5c26a58c4de8f980b92528625aee6e17c608a118f13c602db  release/kernels/atomkill.log
af49c708be9f10b75777674a665ac2bbc0e60939fc65ac2cb25ccddd030125e2  release/kernels/atomkill.oracle.jsonl
159a6dd0633a970696726decb0c4e873b16dfb83cb65638089f48c6005449843  release/kernels/atomkill.sv-hosted.log
9d74c3632fb4fd04bb41f91d7afb66a093732dfc9eff34be3dc5bc4a70c7c60b  release/kernels/borrow.by_instr.json.gz
f6614d7c8fa9abb82b07f1896eaf7c7d8bc23ed433d7c5f060768eeb1f83a761  release/kernels/borrow.by_unit.json.gz
248beb5c81ca1cb4f073c2e3c578107acb5dab47e746d48c48926fcf5f272c37  release/kernels/borrow.ccvtrace
afb5a8558c8cb07493d187caa975b446a89adb8006f463e91fc0d96124c827af  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
3187c529990f7e6aea3e137164157a9be2829defa694fd8f227158fb77a68039  release/kernels/borrow.sv-hosted.log
36473633c197d08b35415c8d7515408e4077c428ac69d9813ba8738355f3ef63  release/kernels/brs.by_instr.json.gz
a244bc2f1766d5d337b8bb1ba91d0f869a483784dd56648a831aff2e410a1d30  release/kernels/brs.by_unit.json.gz
13fd1a5a9d6fd750c8ae1c39a18603ae4cb1dc10bccafb1fe7b178d80d8380ea  release/kernels/brs.ccvtrace
d3d86d18d2e1bacefc52b998850bb0834de7c64d3dff629bdeed60ef272a7b1c  release/kernels/brs.log
e3c1cb3379580cf1aae44e8ddc8e846ef6fd661a573cfe0a8d4444b18a14dc56  release/kernels/brs.oracle.jsonl
050e527d72f32cc1336188b29e0f13dbb8fb4cd2d8bc6495dc88ccaffdf020ea  release/kernels/brs.sv-hosted.log
53b4af81e005235856317e7951d5a065d01596c0766e224eff2e2638ac9a0c44  release/kernels/byp.by_instr.json.gz
731641fcfd5c2571de4c2db5fa27d6c84c737cf8831f6b814fea79479464ddb0  release/kernels/byp.by_unit.json.gz
8fa3ddbf57f383dc71a9bef3a7d97d3acff11f309440c82781b210d62f5b8900  release/kernels/byp.ccvtrace
5a54961f9f110963f46e66708ea15d62a5f7c1f385071e8f79431c4cd6ec7374  release/kernels/byp.log
5a03dfa4f3603fef49f1e3639e74e34152ca3ca5ef8e41eb959f8323040fa2d5  release/kernels/byp.oracle.jsonl
5e3f96df5ad12a9c9afbefb49bbc363266036ecf69a1719f9e5015adbbaadc0a  release/kernels/byp.sv-hosted.log
151a6b70feca98079f745baaf926f8b62c2277a86821a89e8f39d7774dab3086  release/kernels/callret.by_instr.json.gz
f9900b135eb9707578de8a9a4bbdd5ff022caad66beb1e00287cd9b40f5dfc72  release/kernels/callret.by_unit.json.gz
e0ccb0f4ed109f94590d681f2550b1f206c795533b1d51f50d250efa6125b9c8  release/kernels/callret.ccvtrace
d4afb240b563cfa5bdfd34e7d4722844297bf85a82a0178e2e8efcd34d8068fd  release/kernels/callret.log
9b1d1b50b527f732362f837250aa2f26dabf3e76e16a4794856ebd8f105635b8  release/kernels/callret.oracle.jsonl
53de6c0f4f5da45b9475c54dba4c8b5d2b7b07c6644777eb3dd830ef8da4e534  release/kernels/callret.sv-hosted.log
6efaf8b035632d46a89d914228cae6d87bea384789994db42246bbb1563a269b  release/kernels/cas.by_instr.json.gz
1cc54719c4ca0412b0148a9d2239be0ef8cd03364e4e4124c1cf75a9e06c83b1  release/kernels/cas.by_unit.json.gz
18e14f9524492c02045e6107e98db2e41dd7712c491acab9afcb03bd622e0dc8  release/kernels/cas.ccvtrace.gz
3dcf72c2d441774b312a1f2ee7536b9a339245d6bb4caf678ff091bbdf9c2d7a  release/kernels/cas.log
0ab31a9443336fe5d08e1a5fa5fcba3bc279b19022f7c5007908d39d8ef39536  release/kernels/cas.oracle.jsonl
801b35c11d7c883240611888cff0d283b77683ff182c85f1628b3a99f5e193b5  release/kernels/cas.sv-hosted.log
a74b5fcbecea2cbd2f679047b7188f7b6f1e8d9593e443f47bc6bb8aadecf95a  release/kernels/chains.by_instr.json.gz
d83d535c67417bdb84597b7216481dbc7c1c44d7445517f3380610ae87502b69  release/kernels/chains.by_unit.json.gz
1932d91213fe4ce3f23748a8bf7dd13500b017ea2c8cc3044859d83f895e2ad3  release/kernels/chains.ccvtrace
8f1d9001559d0ebcdce95828c6004508326b5d42636cef26c5bbbc666b9df2d5  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
2c07c871569684c53df4799417a84e6186ab008356557558c2ec550b46c874dd  release/kernels/chains.sv-hosted.log
90aaf969a9b56bc85688d4b6cb819c5b26d99620864681ff8c28569293bf4618  release/kernels/coll.by_instr.json.gz
b18526e33a0f428ba833eb8290b8580711d9018370aab60074e035d3d6ede7bd  release/kernels/coll.by_unit.json.gz
90bdf086833e9e6ff7eb2b26656e630cd40e75eec5b47e040aafd1d2e914e46d  release/kernels/coll.ccvtrace
5a6e4a44fe5d0603a6d1da4fac7a30fc3a7d624c05054a8d6873a67beb195922  release/kernels/coll.log
dd718d23c88df5dc7d92b055d8542865aa0e029118486af127312a8a578cfcbc  release/kernels/coll.oracle.jsonl
5d4df2138d7cbb2c4d87e05145844d2e9d6431c0ad2f4051eaefd1fca334ef7b  release/kernels/coll.sv-hosted.log
3e7be4074362711bf7c26f2a09cd6f2b521d0132ccb29c7af91899eff5d877d1  release/kernels/div.by_instr.json.gz
3f808cbb22fc57cc2c8d092fd77440386d66a6180bad63d68f1c5e3e3983a698  release/kernels/div.by_unit.json.gz
fdeeb4a3671aed8cdcc7af0a6a8e22b54214930b753169fcc98dcba6ebb74df3  release/kernels/div.ccvtrace.gz
917cce9603c91da2129b0ae688d9d1f3eb0bc2343f2052b2aec891f76a3ffd1a  release/kernels/div.log
71a567b85cf85622631490187563de9a5661099c78a590adff4ed0a0c3d24c16  release/kernels/div.oracle.jsonl
f02fffc5ac5b6b397f476c518f5baf3804392b4cbf835abbc44a4ad685dbbbc3  release/kernels/div.sv-hosted.log
984321aeef4b597d6286b027f6359898dc4dfddc7dfda90f0dfa729ee5ef4b6a  release/kernels/divchw.by_instr.json.gz
8d37fa48198dc97fa732e254f059f3d5d4ac01df32eaad278c0119a2a0812f12  release/kernels/divchw.by_unit.json.gz
6c0f199896fdd4335396eb65f94123d51fa13698042853093fa6ba643f24b06e  release/kernels/divchw.ccvtrace
58aa5b03261a79b6ee35fbd491da510096730d485245846d4a3003814a36e8b3  release/kernels/divchw.log
58a541797f7a2df0a1c7528ae6a3edec212db90c7d3eb20656806f38b5c10b3d  release/kernels/divchw.oracle.jsonl
359c326a8f76d0089ce67cc2d1d708fc381e26906606fe21aab0cf8c1782d3d8  release/kernels/divchw.sv-hosted.log
be049a6e728aa94852500d9e615c5f0d8d9e67d9e9cab25218558ad8f0f3be10  release/kernels/divtail.by_instr.json.gz
3d6a994cad82718e3ddb108641cb82e55fdf169da777570f29ec1a16f9344714  release/kernels/divtail.by_unit.json.gz
fa919c398fe28d87c2efc318ea8475782a80c45536a20852906425a75d1568f3  release/kernels/divtail.ccvtrace.gz
524812f44f21e03c5fbb208de486ef36122956d7ccca8afa911d83d729b92fb2  release/kernels/divtail.log
75f11a75c9b3b336e446140af4579f05b46c363a76b7aab3ec88154a07ba097d  release/kernels/divtail.oracle.jsonl
33107ea78466077103297b39558d2b707ae595f56ca5264ba5b636d764ec190c  release/kernels/divtail.sv-hosted.log
487c4a22a2123b23d13f4fcaff6b6fa6f01d40f38ff38e883cb659408afce30c  release/kernels/divtail2.by_instr.json.gz
5798b7ae57c1511ddfb569e657c723d879bd21f77e2fbdc89e28de527327d69a  release/kernels/divtail2.by_unit.json.gz
1f47757a04d83d0a0a7b06ad74fb49677b9432eaa588637f196a31a0b69c7c63  release/kernels/divtail2.ccvtrace.gz
0be174d834007344ee9595f3f6499fadb0db50c8a4aef4beaaf3af4540e5afd3  release/kernels/divtail2.log
b2db6b05eb6cf4a0a7677e31d0c6c2952d5cab49d353f0bb1883fe0b2a20ed14  release/kernels/divtail2.oracle.jsonl
573aeb257d822aa80b7aa0468331e47829a599dc4f477dad6fa1758423b3d00c  release/kernels/divtail2.sv-hosted.log
de2ce29962c05632172ee0075af581c36dad033caa5c2ccaf7d2dce29a2bce7e  release/kernels/fence.by_instr.json
ed9cfa35b4cecf9d715f7726dac914773a49a9385947629a49bf1ef6825d6fad  release/kernels/fence.by_unit.json.gz
8d45c43d35fe35b60f82618609e5bbac44651e46c89eafa2a939628d987095a8  release/kernels/fence.ccvtrace
8c69d8f1a511e39bf0d70ee5b618f63a244bec06902e91ec3d9b0e90d4d8ef22  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
447ec41bf2a6631b10714f30c699653e93346633cdc6099295a0dd0202bf5430  release/kernels/fence.sv-hosted.log
bb2caa74440ca1553bfb6ad04e20c84569565bfd36618cceaf308ce248d052aa  release/kernels/gather.by_instr.json.gz
380069554832b21396f5b0b49b2ed61dbc03506b8fbbaa7dee1b58ee816f2e85  release/kernels/gather.by_unit.json.gz
0806df9ad2dd4ce798540413802e2c9dcdabe207181b5e548049b7fe7193cbc3  release/kernels/gather.ccvtrace
718c4629a91db4ef085a9ff95893136c49ce8a80e3c337d6cf8a7905ce3d0616  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
55a978e01df46114750b3f519f3f36ca37f8cc156a7e431652080c2d086e4e01  release/kernels/gather.sv-hosted.log
18f8e6bb5a6c7b38f5f6328bdc185619d6a976442b2687d16244146c09e08c57  release/kernels/hit.by_instr.json.gz
f8e2a11da4e5aacd42fabdc8fc28024e4ebb76a4f8e4a8d5a1ddb097baadfe1c  release/kernels/hit.by_unit.json.gz
7687fb85fdb0977c716fbefbff692bb62f78b98265b28fef346ba4a648fb0382  release/kernels/hit.ccvtrace
59fdff5e35415ef8818bfc424f5f2c2f950fa8997a6c905d3b86f2570e4fd061  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
a09f3f35991a7a952904cda4c7a97ca549a78e5db47bbf0364594a7a3e4a4f70  release/kernels/hit.sv-hosted.log
3ed6d809579aacb6ce29de4c583c455703f850a823948ea61133be1d5efdca70  release/kernels/lanectx.by_instr.json.gz
ea60b2e228400fa0fe1749481f6beb22c977041450ea1d7e00cc597923a69310  release/kernels/lanectx.by_unit.json.gz
b162ada7833818b7e08fe274277216732804d4b5d8563e6b252c3910bd0ad6e6  release/kernels/lanectx.ccvtrace
f348d4f004f51f7b61cbeb670888c93ccfc2832eee941ea6bbda466133a54185  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
b1f0dc4d03e2210f0e87529863887f0def2c422d201911f16a4d09ed4485ad6b  release/kernels/lanectx.sv-hosted.log
a3872c4dcdbbb27524821c4819c10e3248cf95681c556d07553fa017d4792346  release/kernels/lanectx2.by_instr.json.gz
fd9bd49640ea73546b04f1c682ed6019f37e532069bcc7e7ef279c0eaeb08a94  release/kernels/lanectx2.by_unit.json.gz
93f85b0e51aea7022e5263bed972fb4b57078e88abfd57af5bdf2528f6d0e0ce  release/kernels/lanectx2.ccvtrace
53275f26a3707777efc723452d97ffb301ce25d34c892d31c3fccf8cca0cb003  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
748a48d52b346ed44ecccf49f1454e0ae2faefb23ccee227bafa1a42f74d5a30  release/kernels/lanectx2.sv-hosted.log
345fe5e4eb742f480fb779a17002e0ad3c95188c445d7f7f611bb2c480a4651d  release/kernels/late.by_instr.json.gz
d7d2598aa195b571d6730002697cce102a2ead2acdb646a54da032e7e9b4b789  release/kernels/late.by_unit.json.gz
05b3728448dddb4f915a0591e60ee81e28e72f0fcb3f98d4d6d956f55a801141  release/kernels/late.ccvtrace
ee0bb341f6721c8a89803ab286360aa31d60d3dbcc404c54480be22d13540a8f  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
900b9f99dd3a53b5ee5def7bdc8a8a5fce7259c2d7c382b77bc031dd4527036c  release/kernels/late.sv-hosted.log
93aed28f1728d864ec42716f72f5d8c4e7717e9cbb79979be8a9aec265441b27  release/kernels/ldpar.by_instr.json.gz
ed59a5bcc5fde93a3d1a3e25133b0191ecba05cb2d7a3cfc92980c0d83aa41a7  release/kernels/ldpar.by_unit.json.gz
16cd72c4936d1ee0b6871f39c98c68faafb2a105f5431ecc6de4d2c23ca41810  release/kernels/ldpar.ccvtrace
0841087d076f2a723b72512674314ff0eb8b3d71fe642b0b4b23f073b79133d9  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
0e1dbed73e20663bc6e490b58520e6c21cf181ab7d932c9c1dfb075d8cb05534  release/kernels/ldpar.sv-hosted.log
1bad56d3e1aec228a1fbc711d1582c6b2069becf1c2d0ef085eac46f00107935  release/kernels/lnorm1.by_instr.json.gz
5d327e48a3d213537aaadce0e9e1c4db7040bb2f2452c5abfcb41da20ab7f558  release/kernels/lnorm1.by_unit.json.gz
f082061f76691ba2d0e5322379e6012bcc39e395612a7914df131b7b11e1ac04  release/kernels/lnorm1.ccvtrace.gz
6fde82e08cc6375b905d46cdff8db28cd5974bde02685f976d31a70a204af410  release/kernels/lnorm1.log
a8d85811af988a1b9fc00db1517300af3d93ec8e589e403d3b9113fa9e0ffc86  release/kernels/lnorm1.oracle.jsonl
4d6f6d1c3b04579217236b1ac32f2099c7b492701deda64c73277794d381e82a  release/kernels/lnorm1.sv-hosted.log
7486ac79d2ba0acbd5739c3ace548cb24468d2527e5afcaf489a78ba6ce3eaa7  release/kernels/localsp.by_instr.json.gz
62a41f3913c7bb2d0d7fb3b967d8fc3f7ca3da637dee64ff06f7dafaf673aab3  release/kernels/localsp.by_unit.json.gz
f7980e83cc0b710b2ab7b081357f320f1a7c7c6fade8dc4eaa026969a9a379b1  release/kernels/localsp.ccvtrace
2d10704f826cd7ea058853948d935f5b572bc157f038bcbbed56e8c6ca7ecb73  release/kernels/localsp.log
55e3c9f36e7f7d38c0ddd38903aff4bb4509ae862015c592e6b937ea258042ca  release/kernels/localsp.oracle.jsonl
0d477ae41ae94e2c9de3e434bfc37a2ebfa5834292acc03bc3ab921f55ba2373  release/kernels/localsp.sv-hosted.log
cd35b0d16740287e7ef742e1d075ec014421af20b9b6af51a11a287b34176b8f  release/kernels/loop.by_instr.json.gz
2c42bfa3f3134df9448efccf91ffbfee5954b0a4d7b9f29557422acee37ad181  release/kernels/loop.by_unit.json.gz
3649677e767e503d108403ef06cee9efdbb646030837edf71fd35a3072db04cd  release/kernels/loop.ccvtrace.gz
c6bcee286bf7c0d85e684cf150ed9ef480f098c6c3ac54c19094e14f76eb3978  release/kernels/loop.log
03ce5920c06c93e93516d8e53c3f7169f14e3593de204eacceffc0b8a3e32016  release/kernels/loop.oracle.jsonl
2f556093e4bd8af50f93acd22008eeaa73600579456f7cf3891c78a927f3de19  release/kernels/loop.sv-hosted.log
503099230d267859121a482771a522a37372cd63995c7fd3235575f72b638311  release/kernels/merge.by_instr.json.gz
ff899e36d299d60066f3420d6ce56322d871381edc38f61c7f3955f8bd9fd843  release/kernels/merge.by_unit.json.gz
e33e8bcbedbe72d282d357cd854cf5aeee9e95dd68cc8fc67002d54c08da021d  release/kernels/merge.ccvtrace
2d9eaac223df836d0eb35ac22da8fe5996780c5f99ebc16a7f836b9edc2262cb  release/kernels/merge.log
f96d28815f8756b1f5a45ded53e6170883d2dfa10f9eef0d14b8050b1318164a  release/kernels/merge.oracle.jsonl
e1b3af5b0843b18da1c79d69d0676a3e868b3f9cd112c64febf86cd021604e17  release/kernels/merge.sv-hosted.log
20c21f594da57c95f8ebd4c837cea223d610241676cd506bd9a9f0af4d16ee46  release/kernels/missrun.by_instr.json.gz
8255d3847afa0ee5584b371f3571fa1525740c33bbeb9e0d161e35761ed8f8d8  release/kernels/missrun.by_unit.json.gz
d409a52e390cb0dc7b68ea23ae11771d06fbdab666f7ee485e98f2be058ca9d2  release/kernels/missrun.ccvtrace
98054f4e21f54b808323abf793c1eecb3fe1125616dbfc0efc91b6a835257fa9  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
d19ee851b0440e21d06ddab56c71b29d6c961eecc236543d7b763c28d3f569ba  release/kernels/missrun.sv-hosted.log
bc0bb571be0efd2036153a256157866a63461ca00a7ff98be51d638406fd1efc  release/kernels/mload.by_instr.json.gz
e511a4c1bd52ca69d80aec5ebad03285e536b7d95d4d6b7fa93efa3aa616d756  release/kernels/mload.by_unit.json.gz
9af58902ed53ebcf6a70eb19ce109dd73072b971579898a196dfea9367ffd937  release/kernels/mload.ccvtrace
c9e3927f948bb93c36373efb50dd703c00476d95a626b370ff4a31ddabdd62b7  release/kernels/mload.log
8000e477b9a95dfb9f0af964e8346acb9d36f1358fd06ffc4ff7cf599d2b8868  release/kernels/mload.oracle.jsonl
6827da6e4e5abe7bd2bba6181f9d3e44bbf7061225c8f99b8cf18035cc96d0e3  release/kernels/mload.sv-hosted.log
455bf80cc70e962b0cd26a7600199d7c5c882be22574da45b565b58d6ba848e2  release/kernels/mlp.by_instr.json.gz
c97c52ed0bc9bb46694d099cc83d2d3f6fd0994da3eee4556e5a3bce30774147  release/kernels/mlp.by_unit.json.gz
2f44f8bfe7e351ef5433a48b89c24846ecc657f34b88fbaac0262c8dab8b4bab  release/kernels/mlp.ccvtrace
fb3069c0eec6e94b220be214aa0062329351455bef61ba05ba3467a3305c20b7  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
5b3778e7717d0014d9384163fd671a062636e39edc472e6a786d92e5a94fed9e  release/kernels/mlp.sv-hosted.log
8f75b50d230eb87327c40b3bad45be9dfddd3a4f6690989c2ec328ab6e33829a  release/kernels/mwmiss.by_instr.json.gz
1b5706840c23269092afa9cb5d45e1430e1788f2f10bac384e89908722d461ab  release/kernels/mwmiss.by_unit.json.gz
84c0079050c0db30e8dae58cee7f0217cb5c608acbe6bbfa6f5c01857e05ba41  release/kernels/mwmiss.ccvtrace.gz
7b35befe02d7a132c3d122634cba5568a4bb91efdbf594839e61ee98ef3ba2d4  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
b9b5f19a8c05af50c291090bb44aa73e0205f730f6183fdbef107cbc6d3315a5  release/kernels/mwmiss.sv-hosted.log
fccc2a052cba0093732adbf9c273ea2331f2a7a6f7a6df9e60f70b1ea5b40039  release/kernels/narrowadd.by_instr.json.gz
b8a8b44eb5c4520282402e60d8c72db4d97855793124194d6899c3883b12c34b  release/kernels/narrowadd.by_unit.json.gz
26fbdc56511c6c08d54325d42b147fd9138809fa46b420d9b48a78a4542b0e7e  release/kernels/narrowadd.ccvtrace
a6ecc2ac9479b2ca9d268b5dacaab0396b6ce7dedd4a6bc301ee9c0ed3aa61da  release/kernels/narrowadd.log
40a2cf629853dd404bb06b4a07e35abde3d12efc13f26ffe28f923daf2994574  release/kernels/narrowadd.oracle.jsonl
180a2b914928e1d5f2de1701b58c674fbe560f089cdf76ea47d546c830bf7c87  release/kernels/narrowadd.sv-hosted.log
c9be4177d5c56b2ea8784f085fb8c044a0e368d23aa9e8126feabc85e58b417e  release/kernels/pgcross.by_instr.json.gz
0414bfd76af9352220772827d578ed9b887751e4c239d54cfcd00784d7dc8e0d  release/kernels/pgcross.by_unit.json.gz
e99cfd40592010a7058b0a61d665a6a50cc11c2a16b773cc5c5b0fb37d5f9cf0  release/kernels/pgcross.ccvtrace
bea20a9648f763fb81bc1c88a81886e10ed8850f6722c732f934b4d56870018f  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
acd01a2638b27fca1c990b62793eca2d0e13943dac9c429eb6d567301dc384ea  release/kernels/pgcross.sv-hosted.log
47d2272f3f46b2252cc20618c7980d1d625a59654445763535b960b86f84fec3  release/kernels/pguard.by_instr.json.gz
d58a6c7649669db2f7b8124d860f079a203b702a80ab22066c79cd740dd286d8  release/kernels/pguard.by_unit.json.gz
64e172864525bdf40f36622316dab32470ed64de67ae1c6963743805341518e7  release/kernels/pguard.ccvtrace
67d7cc2f820fc2c1e4a88eb88bd8f8a2606b3336ca22be9b9c7c62110af02b51  release/kernels/pguard.log
690e56f1cb8d97cbf67124b7dff3ad0a90cb8981814cd1709cf0cd0e035b3bd9  release/kernels/pguard.oracle.jsonl
7f8086f1cff2f2d612e1fe68ddbca229bd5aa34779c96672af7a83786d8fee7a  release/kernels/pguard.sv-hosted.log
6a11d8c23cf68c8cebcbed4137f0f612cc88acc6dce367e8afa18a7ac33861e9  release/kernels/plog.by_instr.json.gz
ff7c5020f88d69127f510cee50bc078be1bab161bc9b47088af3af8310a57f5b  release/kernels/plog.by_unit.json.gz
c9386c501ef78c2bb932d1376a16bb3945eb69e4a4942591e585cfcefcb444c2  release/kernels/plog.ccvtrace
478ab1cac5bcffc56f9f309daf5e8e763a895916cca1f8f1ef59d627e6ac1973  release/kernels/plog.log
0c99915e2da60f4670da00504a6371d7d17701d4431e733a3ff8fa98a2030d6a  release/kernels/plog.oracle.jsonl
d890c68d6da4ceac7129da0aefeec384885bc5cab95de7683b80e104aae2194a  release/kernels/plog.sv-hosted.log
faff971a7c8a42abad3cfb49d6f003d80062582b8101a2e65873cba9c9cd005f  release/kernels/pmovdiv.by_instr.json.gz
d9034b7f7e656dc582533ce2a85c19e0d74a741ad4555c5af76307e453aec688  release/kernels/pmovdiv.by_unit.json.gz
27aa5e1bcbce2dc0dd21fee75c1319d1475e577176adb263fda3c674ced21935  release/kernels/pmovdiv.ccvtrace
5774a86f1175086413f91b5deab1422f6baad40f4a1eb427aed05b3c06f5d432  release/kernels/pmovdiv.log
7bc646cff6166a51bdce03d7c1b7209e871f0a91d743083a9b910a80bcd0b33f  release/kernels/pmovdiv.oracle.jsonl
b9f8c5a130906e85b7519678f6db1c84fd185c8be7aecca78119f59783c512b4  release/kernels/pmovdiv.sv-hosted.log
d9be4f7f2c7800aa7247d75a418281b33002569e00e769e89bec0deacf8472ab  release/kernels/predkill.by_instr.json.gz
7494953e7c1b0482b515232e9ba6b8f051ff11233539ce0d5f6d3cbc7f98451a  release/kernels/predkill.by_unit.json.gz
2a29987a6be0f535d07af3cf8b81b2b75ded0c6124ff33315b744554a4717977  release/kernels/predkill.ccvtrace
e78d0b19f6ab4ee7656a0036e0444e2d8d34ed5dd308b92b37a621cc5ca86d02  release/kernels/predkill.log
c7e0520a05c39e38fa15182cb9dce2cb4e69fa6f6ddc5114c55ecf481bfc8afb  release/kernels/predkill.oracle.jsonl
43c41c757211793bf75b6c31934064c56b8a447675fb3851d202923b778fe26a  release/kernels/predkill.sv-hosted.log
757b671f9f98a7d5cc8c93ea7fe3e84eb6a534fd18009cc044941f60789084ba  release/kernels/predlane.by_instr.json.gz
0a7897b865c4a68c6f4fd5818d1a2bec1fc5c5035986debfd006d9bf809eb0fa  release/kernels/predlane.by_unit.json.gz
6917cd1f199c35b02a5edec1e086465e4c845d9ebd73b329553beb80d6a00d66  release/kernels/predlane.ccvtrace
42a8f56dfb9fa1b91b66b8c3dc34c47108d3a52e5de50a034c613793193db9bf  release/kernels/predlane.log
c45f4177b9e84fc8a6e36b13534a0c7636eb30a3f8531847100ce5e23bf404b1  release/kernels/predlane.oracle.jsonl
fb2c6828ecc5071b01ae47a6c56544e9bfb0278f10c99a8329c5d2de107008c3  release/kernels/predlane.sv-hosted.log
9df1364d975b12d525388c5845d8313c4cce5515e954a4a72801ed2dbb075535  release/kernels/predmerge.by_instr.json.gz
65b4ec284e6bdc054ba9b097d41d9772f978ac26e4d95b40032fc407bdcdfefd  release/kernels/predmerge.by_unit.json.gz
2173b22dc0bffb9d1fbaece17cdcdf248be2863c9f186e1952ddf54501170c4b  release/kernels/predmerge.ccvtrace
24cb434b7efc303cedc7f9d5397576cfeefc1869535d7408f9ffd94d2d6bda86  release/kernels/predmerge.log
6c737c49434bcd08e3e0814c8b1dbf15c586ae74f7929ba3148ddcee2c62c845  release/kernels/predmerge.oracle.jsonl
18e7fbad6da0ffaf5e219fdbb139bb06cd5351aea10b349d45d35f0425e54973  release/kernels/predmerge.sv-hosted.log
69a58cc55689f389b52634289f3ac81650daee49aa430593dfb47fd305fffee2  release/kernels/predspill.by_instr.json.gz
ace011dd2d243fa685371f959dd72d2c815a807cfd0f6a2e6d9ef0038814ffc7  release/kernels/predspill.by_unit.json.gz
ebebe8541c7bea730fa3956cd8a98a252a8515a4776b3b5a0f0c692bad231a5c  release/kernels/predspill.ccvtrace
59da5f5b91227769a53b43380fd65f32f65bb38f051ed1918c995d1b56d8b775  release/kernels/predspill.log
b7c84c6478117ffa0f06da0e6ad1e4628e2683426a7911080810e78e06a5242e  release/kernels/predspill.oracle.jsonl
161258940daed50cb3b3623afd2c0006ae0649b473dd09ef23c966126735d3cf  release/kernels/predspill.sv-hosted.log
79cb12dead4a7459770c72d0936c0e4b2dfefd3f8df82c0fe409a86cb676964a  release/kernels/predswap.by_instr.json.gz
b9673b036a68e7cc54a2452814365bcf844cd6ae8c4390b8e59a4a4a514156e8  release/kernels/predswap.by_unit.json.gz
478b28b6e5991f3b671d1c3c890fe97af9bad205b39c71d63eb85378feb69222  release/kernels/predswap.ccvtrace.gz
d58069e080f153d9c7dd28215a5080fc35489b94afed613423fd8b92ad95bd9b  release/kernels/predswap.log
a6d4f7ed517553816d889c7c9eeb6bcfd1f6c973fbf682ecb69f3c2de619f7bb  release/kernels/predswap.oracle.jsonl
9b7773376b8618fce4630f52069e92ff03f923060dd4871ba9c988781f8b37dc  release/kernels/predswap.sv-hosted.log
397f090bbd8e6d585dd15a53a9ccff1b9faa05ad4da025b95b3b37639b325f6e  release/kernels/privwin.by_instr.json.gz
377930020ccaf4dcbdad44f46e473746c2e93f5f3e2b4e07a3778679ce573f39  release/kernels/privwin.by_unit.json.gz
aa0bd82157e9f4d631aadb2cb3734526071c74269d4e79eb0b195366723ea816  release/kernels/privwin.ccvtrace.gz
f8d6039ccb8183d9b894ede9f0c899d3c3b67da07f42463d6b6ae93536479c63  release/kernels/privwin.log
861f686fc4480363472908d679d8815e8c957d768e7ab32c826930527b0fb7a8  release/kernels/privwin.oracle.jsonl
f1df692df9dbdf4cb9a80d2e34a7f2c95945f835c1fa24b6c0d7b604f5ea4697  release/kernels/privwin.sv-hosted.log
be8870f5678fa5f189d2c7fbbb2056aebb7a2358e950d5858220c5ced079843c  release/kernels/provswap.by_instr.json.gz
f8e90a866a9a8f727308023018531f74f14155573e64c0b4ba41a09c2c2b625c  release/kernels/provswap.by_unit.json.gz
cf48ebd043bda73933db51d38f41e7c5484e1abb55c8b60e3395e78ef8b5666d  release/kernels/provswap.ccvtrace.gz
fafbcb30872556ed623a717b70655a38711759ceb7ab08c205d0edf1500ff2ca  release/kernels/provswap.log
c9c32a793d54cc7401477f582487f7e8b345b2669a75337b8d6327120d98e5dc  release/kernels/provswap.oracle.jsonl
07a62a4e10f60c3076f28c948b2a725c2a5639bdda95afa9c3cd72d0a5d1bd2b  release/kernels/provswap.sv-hosted.log
c12553b1caca04e673c8446e52a9c3f59b510858968a1243499277f5332cc3dc  release/kernels/retmiss.by_instr.json.gz
77d8c36af25dad2150a3f47fe9cc778ca2dcf8ceaf2b061be58d799a82902ea0  release/kernels/retmiss.by_unit.json.gz
9b37cbf44cc22fd3a61c83b6eee3d689db4dade8155e381edbf71d152e599669  release/kernels/retmiss.ccvtrace
4b988031ab91cf9c181fd0b9b2f555a9de7cab92e685f18fea0cb4678deab371  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
3d4ca363f1ba89e446961679d9a680c442bec7f61ebdf7c24dbf742d4f3dab0d  release/kernels/retmiss.sv-hosted.log
515d420780112f58cddecaa0eb888f69facd3ba9060fdb5a9274222cf5b7dae0  release/kernels/roconst.by_instr.json
510ee5ef05a56348ae95d305d28aa477a36856b6121cf39fe1056fc6bb496b7c  release/kernels/roconst.by_unit.json
e70af4843c46854aa941c2bb8758583ff1ea070b0bf3c7c571e328f7802d0d0d  release/kernels/roconst.ccvtrace
d710bd3409db1f2a51d2fdae5f6b483464c80644539ded4979a64f0582769ce0  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
cab88bf9fbffe574fd96596a3c31fa7d514c6fad8c44f86a073e1d845167a480  release/kernels/roconst.sv-hosted.log
9c0df559708413f4cc9404761551ea8976b31939e2a060a794d918f84211ea6f  release/kernels/rogated.by_instr.json
9c4a39f7e19ad56eb9e6f842c0e6b0d2764362d6d7fb2e16d0a835ee852341c4  release/kernels/rogated.by_unit.json.gz
ef35c939edb0612dcac81db8348efbd45ceb5e2f81b3d0fed52d90de6d1f7319  release/kernels/rogated.ccvtrace
a4a2f83ac9aa03448be79862ec96ae287788658486746e513dc4b3c436443650  release/kernels/rogated.log
7cd02bd4cceec5a044d6b4d6a80df1e68ed0ae71b0b2a953143636d5b809ea6c  release/kernels/rogated.oracle.jsonl
afcf7b4e7d30914b766758528fae46ca1d0578f5145c605c9967111ce8a71f2e  release/kernels/rogated.sv-hosted.log
0973b4479fe5a3378a3343825c5523fa72ed089496a75a385988412706ed757f  release/kernels/rokill.by_instr.json.gz
2ede687d8607c3280fced803fd4ca0ff81ac76b2b13539cef8e7a117fc02a2aa  release/kernels/rokill.by_unit.json.gz
5d2db181a04c8ac8a04a1471b73d6635fd717239089cb28068d4ca891d8fe821  release/kernels/rokill.ccvtrace
74ff647e9048575e8ee680875ebb1c9427cc56f56322f5a20c2f3b67554dd98b  release/kernels/rokill.log
94efcef96af469a512d346ce61623980fe86383188eaebd55120f716db596f14  release/kernels/rokill.oracle.jsonl
a832f75f36dc36d26c63668ee72dbc7651fd7594e71f0573f63355b978f7feb5  release/kernels/rokill.sv-hosted.log
c1895533fce24f2853fda66ffc9fef55b5f073191be4c725153e917d8a916af4  release/kernels/rokilllane.by_instr.json.gz
75a09a127ede4e9848c42577461990b9886bb406c4023b177ffe883adc5f6bd2  release/kernels/rokilllane.by_unit.json.gz
1eeffa04818030589c07ccc9d4c697f90130b7d268e7f49f4a3b7a42ac436c9e  release/kernels/rokilllane.ccvtrace.gz
c6db4390480e7aa8d7c2e59ddd2a03203cfd51089468b700eca41db6b08ef239  release/kernels/rokilllane.log
f5ca6e666eff2f44894df74a291b43b3c0e7be0a63a47d795fdefd7b22016f45  release/kernels/rokilllane.oracle.jsonl
58d9b7b542cb78e0666f0b0d5e834239f7a3b6325ec7e3b4c899180d32e17a95  release/kernels/rokilllane.sv-hosted.log
3164ddfe5e80c74eca2f60c94770958f95ad7b1aa623194dbfed06f9ad06fb25  release/kernels/rolaunch.by_instr.json
f48824a6044579e22fe5adf8cfee321ab6d0cef1f0af1d72af41ccefe630b2b4  release/kernels/rolaunch.by_unit.json
019f9e5e41cf3fc72a09d90f9f170714fc2c564ce42ab00c3dfeb80f4e71567d  release/kernels/rolaunch.ccvtrace
dba5150cdc8e10073870ee580c906f2aeafd061afc911f1079fb54dfbd3e88fd  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
b75a72ee266c6c3c57f7e87af64ca82c637af05283b174bd172fcecc7e05c07a  release/kernels/rolaunch.sv-hosted.log
515d420780112f58cddecaa0eb888f69facd3ba9060fdb5a9274222cf5b7dae0  release/kernels/rolimit.by_instr.json
ae906cf8c285ae275f1e596ce1f3006fa0f5b43f5cd2ede527554b882c05e915  release/kernels/rolimit.by_unit.json
374136578aa463cd1bd46ec8ab63286a68c2802968b94c859b51d6d1e4404b84  release/kernels/rolimit.ccvtrace
a2f117fbdd76d1837ac177dec99211d87daa783de8e0643df41adfebd66f2ee8  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
3568c7c9f26b08047014f9cb024c5e0e1dfb0456d9e25cb588add3ef8c6fbf4c  release/kernels/rolimit.sv-hosted.log
fa5f2bb61f0539a88fd84621726b8e2d3dd2da72f36c950873b9d455036681c9  release/kernels/roload.by_instr.json.gz
9955a3054e090821aa7b86594bd524891e27879baa752e904505be03ec86c8db  release/kernels/roload.by_unit.json.gz
e4c4a8739beb3992f58eef3867dcea9b2c6412e6b03de5415f540ef19aff9900  release/kernels/roload.ccvtrace
027eb07198b480e2960677304e96fecd2a087f83dab4380419d858b118136bd3  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
cd6742e4b9c4589acadcd3f667a7f8eefc7e2703f8ce5a0af8870167fc71412a  release/kernels/roload.sv-hosted.log
16df82d6bb1f9ad77f5df8c153b2c2e7edf10dfaa2c06cfcd0616274d99cd457  release/kernels/rope.by_instr.json.gz
8ad89d935777ce27dcf5922f9b30f526bf99c05500bc125637dc50cc6c335f3e  release/kernels/rope.by_unit.json.gz
952e8ca54054509a776485da72029ad37f4835c790932118a4ddae3452b5fcf0  release/kernels/rope.ccvtrace.gz
2d5808cb0f4bda4d812c5c445f5da192b88f20445e88c5f18bb50db6f9afbf00  release/kernels/rope.log
d55f9efae392dc8877c102c01c0810e7654b666b6ede386328108164c6cf88f3  release/kernels/rope.oracle.jsonl
c92a7861e58aa832a28de223ae56b1379d84ffc2edc99650bdb92d30cf0c026f  release/kernels/rope.sv-hosted.log
d6eb71605b9259aba0a836c0ef8d06fb6c5eab5688a39a751a0a4c68f8372e05  release/kernels/ropediv.by_instr.json.gz
0909a0e4f3cbce97402877eb26a468ff6a275a7861152970eaee9842117d91c6  release/kernels/ropediv.by_unit.json.gz
d9af5c4b50891ce2dc245e33c7dc52b32d3c44dee77196a57237b67d6b4e9265  release/kernels/ropediv.ccvtrace.gz
55ab5cd50577905db21a219625ed9b58bb2711d591610606854bac1b1d23a96b  release/kernels/ropediv.log
10c0ec6ec18b7b44638c790033109198c079d07c1537bf193353ccedd00a920f  release/kernels/ropediv.oracle.jsonl
61b1e47b7ca000dee66094881ee550154a0bc606d5e84f7e696d031bb55116a4  release/kernels/ropediv.sv-hosted.log
a7b1b0212f9bf204f20b939c5b0fd3427dcf9a0549e9058e433f8e55de90df6f  release/kernels/sel.by_instr.json.gz
022b3bae2d28cad7b7eeb74d546beb6945f733a8fc71cb2a29ad8d8d1e33ca0c  release/kernels/sel.by_unit.json.gz
c1e353e49f1dea2405810d03c2a210af817bdfad44948c2027291fb31b2b6977  release/kernels/sel.ccvtrace
0b3c48296ca9b182b8b39f762867e84c73eaf6474f56c1ba0d1f8ba95ecd7ec9  release/kernels/sel.log
87f6a81e8afa004c8039bf2f61c90176fcf29ab29bb17ac44aa016a5cc8438fe  release/kernels/sel.oracle.jsonl
205e5fa1cb305e530769628ef5c4638ba4b9670f06d7806fa637d3d7157f398b  release/kernels/sel.sv-hosted.log
39241b5db996e804a574fca19a73157fb80f3fdf1c5b548d86740498163ab00e  release/kernels/sized.by_instr.json.gz
13f9f1d2effea21ea63d50124807bb7db3b13797201a2922a66318dc03a91869  release/kernels/sized.by_unit.json.gz
c00f47500627fee633e51b453a6ac74008261553cc7a8c93ffdde2f0245f2518  release/kernels/sized.ccvtrace
972d6aac9fb4f2b85bed22e2a77a81c0f71e19995d3dcaea7bb3380f42362f2a  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
3c25bfad5e667a611f16be2c05eb0ea22b41d0e9f11b8441608b1cb331cadd82  release/kernels/sized.sv-hosted.log
50444cd1a343f816e3e291dda6598496b86b2db502b804fde42bbf2f2cd14e8b  release/kernels/slotform.by_instr.json.gz
7e6821b279fd27034e2628a52518fecb8cc3e1b9ea31038d24fbde4ae2df4a0f  release/kernels/slotform.by_unit.json.gz
1ce8c44e3bc5a07a467cea4f6408a24fef089bc873f86b3ed566ef84deb0c314  release/kernels/slotform.ccvtrace
246a42ebfce3778bd744c675c4000ef22382793efe89c4276eb0db48c906b0e3  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
25721febbd317b44ceba76eb68d75eb05d2742aadb01c7513032df79655a87fa  release/kernels/slotform.sv-hosted.log
6f8678d6b3f8793e6b6d1e85a44796bb00f7dd203c54106359343d63e5f8fb00  release/kernels/spinwait.by_instr.json.gz
b6761d4e67ac5a228f52a27cbdf2419ffaceff8770283368277826b5eac57c23  release/kernels/spinwait.by_unit.json.gz
c48b6725ddf68f2360c4ee0fcef35c10c3672a6671973c3d6d7fec645f511429  release/kernels/spinwait.ccvtrace.gz
94bb640edea6633cf041317b42edbca75cad4d4f06bf38b50e38912d41f53ab2  release/kernels/spinwait.log
868920637236c878b33779bd450439466fc3626996a3164573dc11d437d5c709  release/kernels/spinwait.oracle.jsonl
234be65db5d9f0b7cbd6b0cd4715f3abd18fbb14fdda9805cbdd6cf5dfa49817  release/kernels/spinwait.sv-hosted.log
85daea0d42291d71f6253e7ca3846e09c7def5d4ee6550003c20c628d9e29a77  release/kernels/spmbank.by_instr.json.gz
4225e32bb470610e9a6844d7985f2940ce94e413411b09ffe4a0e40aa0527fa4  release/kernels/spmbank.by_unit.json.gz
2c2e21df963be896f9b9d7aa0c63859370337e4aae51fd1b607d20e61eb8b0da  release/kernels/spmbank.ccvtrace
abd036d77577eac2e1bdddc3fbaf905d3bc3f280c9fe19c3ead83588652083b8  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
b5213c3cc9f8c6994e2733ad0675022090de3bd8acc7dd47997b663415d19c40  release/kernels/spmbank.sv-hosted.log
d89fc0541095ffcd64770c9f95834199f44f16582224ff4187f893b82876bfb0  release/kernels/spmrmw.by_instr.json.gz
4b60d7501d014071e2307acae8f99772a0b8e800aa07809db504d4302616ce22  release/kernels/spmrmw.by_unit.json.gz
5cf88365b97aa6e6a9dff5fd7daabdbcd03bb501d4400acf24f4a01b67e07c43  release/kernels/spmrmw.ccvtrace
efa707dae6778758eb78f7a92e6e0911ad948a72a69e62c3cabf6e4223cf6bc1  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
a24d11f477b1416a8a4b5c82fc3feb3feb10bcd9c40c468b15f29b4a39811d43  release/kernels/spmrmw.sv-hosted.log
105563ffa70e37740415eb6e64a775509a3e3165b4e47b85a23e556c6ace690a  release/kernels/srd.by_instr.json.gz
8392bbf8841ed2be5be1e9fbba7eee1e82c9cb23ad59e7594da1e03167d22f31  release/kernels/srd.by_unit.json.gz
677cbc684514266163cd809f64f96782e13053c4df01af2ea16830fd63f3ab4d  release/kernels/srd.ccvtrace
f4dd1d8f2ee88dfd33e6a33369d3909f5748f290c5b2487019d3d107cfad36e2  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
94843b6168aa91c186b059adad1550c753b26584314cf1532bc06f1716a524f7  release/kernels/srd.sv-hosted.log
4f5e7a7c05969599a9a98d37b0baa6e2712d0f38a4bd864f8ee43bbfe0b9208b  release/kernels/stall.by_instr.json.gz
97d1bf6f06db210128a7fa7404bb121e6c0d200c5f74a5c4bedddeee36485b22  release/kernels/stall.by_unit.json.gz
ba7040b9ad5ad26f77a99d62d31a2fd9764646c328771cae75ef2934b417ea04  release/kernels/stall.ccvtrace.gz
90207ab7d3365bd21f1419e75bf00aecf9258d2f49c4420490a0ec49f4fbef6e  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
dd08b3c1cd4df164d42027edf29d10dee4688b82adf8f3f608a5000c88b3ee2a  release/kernels/stall.sv-hosted.log
9caec036fd0b409cf4e292dd6ca6c07aa6a47953bf75af9053c2c8064ee15788  release/kernels/stream.by_instr.json.gz
97fb88831d2c772049d334c25c1ae14fcf726ef53aae03b885ff2fa8d81c4b48  release/kernels/stream.by_unit.json.gz
c4ff1c7febf8c4b3a6fd2e41f5177786bbed618eed8a6da6459db37f452e0516  release/kernels/stream.ccvtrace.gz
5b4f8be1b82e859a23f48a2b88cf4fec7efe41447ab5b37dbcb29f72c3d581bd  release/kernels/stream.log
889029a6efd1eb4fe5ba22a085974ff59107044c44255cc3de5c186597612098  release/kernels/stream.oracle.jsonl
39e206a10cd664940fba360457eee4ffd0b65e2a6a397c14ab01b8ec7afd05cf  release/kernels/stream.sv-hosted.log
f1e9f0c2b24fd2fd553068dfaa001501bc031861464db334cff9a6128e05de5b  release/kernels/swap.by_instr.json.gz
a04a97834cb8ce28923ad2dc0bcd58bda1eebbe3915ec92fa0d5b9dd68554446  release/kernels/swap.by_unit.json.gz
9fce55cd3069cc53958a37eb544a027b6bd0bd3dc166d7cf1909fffb6fa2b928  release/kernels/swap.ccvtrace.gz
d0d8408e2b8d782b709ae4c639c79c7e7741fac8dcbe13f7c9f7bb505138280b  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
718ff545d42f959d55b8bc6f2ff6bfb90f607fb69e86f2933372b8b176eb4835  release/kernels/swap.sv-hosted.log
b9fa2598bf3d7d302287a6bc1a11946a562c1d380dffbd96514f3b6fe5d234c1  release/kernels/transp4.by_instr.json.gz
c6bdd103f0dd78b8d53e3bb73677c4918a28e9b056e24e8eb6f935399da22661  release/kernels/transp4.by_unit.json.gz
591b9c402236d37fa0da107915a7d308c20df170642741b9385a50352097664e  release/kernels/transp4.ccvtrace.gz
efeee2fc2237d903c6d1cd5f7a72c234c4450e8173039fa99bf90ac587b6f1d8  release/kernels/transp4.log
06396ace3ac19677fd39c700e408606e5bdbacb24997d663bbe8872e63dd74fc  release/kernels/transp4.oracle.jsonl
17ef69e733bf0e41e38708bfeb02a9dcc3917d3af6105044c991ccb4f31b762e  release/kernels/transp4.sv-hosted.log
53e0e21c31dd2090184d90ea8da2e4526cb71bff79932236f082404c75e82a36  release/kernels/unal.by_instr.json.gz
3b21ca1c5d3f87137d66b071b1b69b5b28cc23d89431c1666d772177603a29fd  release/kernels/unal.by_unit.json.gz
308079afe4d36e5798b87e802cab53051e71007a4bf10d5c19a9d89b2c4206eb  release/kernels/unal.ccvtrace
6a7f28fd90a364d378d6d30611b3497a54f591ff77d52b56aba8d8291dfbf752  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
f84682cbf9de22ef42ce49a4ed69f8b2c15afc49e8ad5791deadea3ace8a09bd  release/kernels/unal.sv-hosted.log
70bf89b353f65b07dd47d18698c14896abae9352fc20ceebf08d0205e57fef27  release/kernels/vadd.by_instr.json.gz
0d1c7c9d2678c16d362b091309f51aa4f633d06bb2c1e8215c73cc1d286579c3  release/kernels/vadd.by_unit.json.gz
3cede521434ec6737539ee22eba98efc2913022412481ab17d7f40b33f74cf42  release/kernels/vadd.ccvtrace
11b04a4f87b1613c8b6175e9f7a7eee158c6995c85f0b08618b82e481afd2efb  release/kernels/vadd.log
0276b6d0611a4bbcdc004ab3987214aea138245bc7217504147331689a9c0880  release/kernels/vadd.oracle.jsonl
7e40b2d6b881aa2fa00ca0bdf547733ab9f8ed2201b757b06210f562ab45a01d  release/kernels/vadd.sv-hosted.log
8955d6fbed644c0e6b306495e837da0c07486121a28ece577b08f25bc98fb756  release/kernels/vadd4.by_instr.json.gz
1d75e66da09101c86bec74c8ca959adade0889a3383e7c81eac5e2fa4c74bf64  release/kernels/vadd4.by_unit.json.gz
633c24f9315eb441f1044f4f5dc9286cc38acb775102309ab09ee2b6bc9ddaca  release/kernels/vadd4.ccvtrace.gz
0f72670401c8317cdd282ad16cb4726a98c6bf98441246e7d83f409d17f2d266  release/kernels/vadd4.log
225aa18fc9f38aa9ad615aa11de254337d59fa705877553d873062c68366e0db  release/kernels/vadd4.oracle.jsonl
d7c9eb1ac96d38d45f304663ea0cf48dda39d95e506a6f2f7d766f2525930886  release/kernels/vadd4.sv-hosted.log
78a6658b01683a10168b1cbbe7e354229ab942c0b580a75831fd199cbcf5df48  release/kernels/vadd6.by_instr.json.gz
bf0a344e094021287a722da42e609a17a459b634a455a1af114e03c2273353cb  release/kernels/vadd6.by_unit.json.gz
01aa7ec5532b8791a7d5fcd632045d4be8d8905f58478b1ebf59f0f22cf1587b  release/kernels/vadd6.ccvtrace.gz
ccc48302c582ee8c04bd7181ee9d9d3edc4d361c53db86b73a18f4d110e1a80c  release/kernels/vadd6.log
10335385a8b6359c5e8310565561a4a5febfe318ef4ea0a6e537be2d372c54f4  release/kernels/vadd6.oracle.jsonl
0dde0916bc9ccfbebf00d30a4431eb816366bd9386614fe521c496072d8240a0  release/kernels/vadd6.sv-hosted.log
26c45c3748c3dfada0035ee60891dc4fabe0ee639f88d4e23a479f0e766f7ea0  release/kernels/vaddslow.by_instr.json.gz
a922ce46dcb8f753e2544beddf20f57f74c14e8a71d69d0a0e4180df3734bff8  release/kernels/vaddslow.by_unit.json.gz
80ffb5bfa092cc83d04c19d617cb9a62cb9a7c0fc2b1ada681a21908f4d567e5  release/kernels/vaddslow.ccvtrace
014b01113b1733cfbb212227f0206bebf5a9882f372d3e1291a136bb7e091a99  release/kernels/vaddslow.log
e9e6218e8b8450e9f9ff6b39d659c994a1e51c527a0c5bd10d18b5658ae0e344  release/kernels/vaddslow.oracle.jsonl
5fb7758abab2bfe73dbb2afed43e963af8695975af2a8bea73a3af4af9642854  release/kernels/vaddslow.sv-hosted.log
a4e4b2367b623b4e1ec05749aad9e0d6f159a78ba5e50461aa34d8037dcd5f34  release/kernels/waypred.by_instr.json.gz
3a93da8792395e8cde784d407791c883f4a51dafc61207d6248ce6ea9c7b9d17  release/kernels/waypred.by_unit.json.gz
5f77752096e2dcc903f2be1a841912ebc3fd3117ec67d3c38f8ea0e597bbc1c8  release/kernels/waypred.ccvtrace
73729ba94d65ce5dbdd0c410f8ba19741a4b5150b2a876d1fd11b3b204944636  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
63bf503075b61793d0428767ac48de94d9c9cd4218dbe10fa1254faf27618d11  release/kernels/waypred.sv-hosted.log
47de8df7bddb5a604503838d68c3965a5a32bb4368eacc50f8c1e68a7763aec4  release/verify.log
692e1dfa6d6d734c6a09e89cd0ddf512135aa1a8b07c26617faf360b865e49e3  release/wiring.txt
```
