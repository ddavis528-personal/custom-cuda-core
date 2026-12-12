# Snapshot snapshot-2026-12-12-4d27ead

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-b38c7f66-le34d0` at `4d27eadc284fdd27e6a6b13b2ed7113880cb70d2`, and this branch is rebuilt from source by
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
| Source | `ccr-b38c7f66-le34d0` @ `4d27eadc284fdd27e6a6b13b2ed7113880cb70d2` |
| Built | 2026-12-12 (UTC) |
| Gate | `tools/verify.sh`: RESUMED PASS (32 of 33 sections carried over from an earlier run of this commit and tree) |
| Compiler snapshot | custom-cuda-complier `release` @ `6536de5f5d05ad97251228529564839c19c15a30` (source `73adccc2c849f1b84098815f3e260eb6df5dc247`) |
| Verilator | Verilator 5.052 2026-09-05 rev v5.052 |
| Icarus | Icarus Verilog version 12.0 (stable) () |
| Yosys | Yosys 0.71 (git sha1 b4c586fd3, Release, GNU /usr/bin/c++ 13.3.0) |

## Kernels

| Kernel | Result |
|---|---|
| `addrhigh` | `name=addrhigh finished=1 cycles=1258 from_fetch=186 retired=5 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/67 violations=0` |
| `addrlimit` | `name=addrlimit finished=1 cycles=1231 from_fetch=159 retired=5 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/67 violations=0` |
| `addrneg` | `name=addrneg finished=1 cycles=1256 from_fetch=184 retired=1 issue_groups=2 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/67 violations=0` |
| `atom` | `name=atom finished=1 cycles=9773 from_fetch=8701 retired=29 issue_groups=29 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/67 violations=0` |
| `atomf` | `name=atomf finished=1 cycles=5812 from_fetch=4740 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/67 violations=0` |
| `atomkill` | `name=atomkill finished=1 cycles=12616 from_fetch=11544 retired=1652 issue_groups=1652 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=52/67 violations=0` |
| `borrow` | `name=borrow finished=1 cycles=1272 from_fetch=200 retired=7 issue_groups=7 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/67 violations=0` |
| `brs` | `name=brs finished=1 cycles=1272 from_fetch=200 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/67 violations=0` |
| `byp` | `name=byp finished=1 cycles=1302 from_fetch=230 retired=14 issue_groups=14 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/67 violations=0` |
| `callret` | `name=callret finished=1 cycles=1428 from_fetch=356 retired=40 issue_groups=40 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=37/67 violations=0` |
| `cas` | `name=cas finished=1 cycles=8013 from_fetch=6941 retired=56 issue_groups=56 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/67 violations=0` |
| `chains` | `name=chains finished=1 cycles=1269 from_fetch=197 retired=29 issue_groups=29 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/67 violations=0` |
| `coll` | `name=coll finished=1 cycles=1251 from_fetch=179 retired=24 issue_groups=24 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/67 violations=0` |
| `contend` | `name=contend finished=1 cycles=6604 from_fetch=5532 retired=7104 issue_groups=7104 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/67 violations=0` |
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
| `provswap` | `name=provswap finished=1 cycles=3273 from_fetch=2201 retired=978 issue_groups=978 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=53/67 violations=0` |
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
f94f9b3bb2ea6a3bb123ee5135b55b14e9eb8d3ff74e6f84e31f56487fc47002  release/kernels/addrhigh.by_instr.json.gz
5dd44cc3f146c9c2a9e67cd68a45cd4431851d5ed8bb3d67809ea82026ebb4d8  release/kernels/addrhigh.by_unit.json.gz
06f66445abd21de1ec852266661f6e65e7d3a28663d2cd6f536a2a06c6337f63  release/kernels/addrhigh.ccvtrace
76295fb02a2bd4f3079fac9e3ffd25a94a24e0540de0c58fd9d7c85cda3840ac  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
feb4fa126872d37d9a6f316bc7ded1296cb916d466f2a70d166930bd412eea84  release/kernels/addrhigh.sv-hosted.log
ffa83d09de6e8b729e1ab9e1b9322a738b5aa7eb9949e47361c86893f9ae19b4  release/kernels/addrlimit.by_instr.json
07a20576bf547d24c4e1a8245f0da3ce07ddd59bafefbe7741907e1451d36485  release/kernels/addrlimit.by_unit.json
c9ff3b94981c221a996a76783c54a715111950d3adb1d7f31e813338bbe0bd37  release/kernels/addrlimit.ccvtrace
68166e09b70a88a219f849604fea499bf6a89f7ae62c77138f8c3b5fcf49c7b7  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
599e7e2c18b320c21b116d6232b3f12800952bb3127bc1ac7e8ce9bc04799501  release/kernels/addrlimit.sv-hosted.log
d6dc73e287ad7016aad5b9ebbd05f4f3ba4caf1c89531360e9d7e517a2a282dd  release/kernels/addrneg.by_instr.json
17ff575a0a7566d22855b8d35cd9f6ede86f4d404a804841583917e725e0348c  release/kernels/addrneg.by_unit.json
8157da7cb85a28030ae7364297ccac7d5d21ea3731d1cba6bdbcb9576c8520c6  release/kernels/addrneg.ccvtrace
92961e642390885d399d1a76ee94b9b1f7259183061f966a5d2f1d70022a7477  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
28fec942121beb36478b876184adc5e5794a2d8e7e61cbb31b83f72d981c31b0  release/kernels/addrneg.sv-hosted.log
2afd9eddfb400699e25066fcd19bf649cafdebb9743088408cc2dda961c8b3ad  release/kernels/atom.by_instr.json.gz
48f0ce6e5d117783ed1bc31b5ce620368ede658d737cb5d1e098017fee43c35b  release/kernels/atom.by_unit.json.gz
a530fea230829d6cc6d54e1b510310dab7fde1f44457db01feb370c824fab25c  release/kernels/atom.ccvtrace.gz
01ffad0581de9f712c4b935977af3b0850942a11c24d06da61169af6f9b28b7c  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
e12acd312475af88c7fc33e654cb6a8c4844f43a58ca5a1d3e7e28a75a08862e  release/kernels/atom.sv-hosted.log
044fae4b501aa58868a366fb040cd62ff78a2dca3d51a2367a656bfc6b9fb70f  release/kernels/atomf.by_instr.json.gz
f18285da1e19e8c7a74b42655901c9e71851fafd2114d58138c6735ed0ffa41f  release/kernels/atomf.by_unit.json.gz
8b3c6770eb520c2dadef4e31de06b18740f59098dc6c44dda5f8665d4df8d5a4  release/kernels/atomf.ccvtrace.gz
255cb387dd1bf624dbfe25d1aa0ce5931773a422fa7d011ce4c700956308bc1c  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
c2d69e2adc2ff7dbd3afed165218a479b8901ffd22489336fe7e83f0a995e385  release/kernels/atomf.sv-hosted.log
f8840184113e14db3124e2be42d66bf7250d3c1c9b37909dbb283bf7ea3512ce  release/kernels/atomkill.by_instr.json.gz
dd33124dd654058fc4c6657c232de249b1abe479dfe0d0e980a44b3b998276bc  release/kernels/atomkill.by_unit.json.gz
cb56022853d6b407a4f8d0e7dacfe12c2d024b64429bb480e0980db26d25416f  release/kernels/atomkill.ccvtrace.gz
ea71c8c2384fe5e80c146104d92c705e1d43576c0b806be56d2f40f361dfce6f  release/kernels/atomkill.log
af49c708be9f10b75777674a665ac2bbc0e60939fc65ac2cb25ccddd030125e2  release/kernels/atomkill.oracle.jsonl
22e80af1ab376cee2e24b75698c767119801da2e4b1564b2e15c0ce39d279da7  release/kernels/atomkill.sv-hosted.log
a6a7c13d3e12f3de989b725a6e776a330acf1aca4b3f158be73d9642f5b8d16c  release/kernels/borrow.by_instr.json.gz
54695f513883aac50c584d4650ad5dfb97fa95b9e38bb5e29cf56e78d42a0b61  release/kernels/borrow.by_unit.json.gz
19a16adb37c95d774bf53c5d332b816e2ecb36af35312357bda973983151d5e1  release/kernels/borrow.ccvtrace
b64cf1bc5b07b6edf614439ae0f44405298676a381ad1c41b6cbc75dc2e7cdf1  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
3ecf3f066b144f4f2b12953e82c8927c0fccd7922e5a1d3fbad402473f71461f  release/kernels/borrow.sv-hosted.log
791c11d5f0a3dfc30849a49b357c4358d497339059950fef84a8522c2f2363c4  release/kernels/brs.by_instr.json.gz
e301a295ad2a1ec6d087338aa2ef7536707f5865dd84006e1a9a5904982f7687  release/kernels/brs.by_unit.json.gz
ee637a67723e2a5c3012fe696f5544108f5c59ebcc42ebf744e2ea17e3458651  release/kernels/brs.ccvtrace
4a3c6dada4c06d8335e59e6910b339d75ad58de3e39a737f6bbeff7d5ef32ebb  release/kernels/brs.log
e3c1cb3379580cf1aae44e8ddc8e846ef6fd661a573cfe0a8d4444b18a14dc56  release/kernels/brs.oracle.jsonl
4e5d0e62ef0e3f188b4cae47d9df026df6c7779d2b1a505c43c218bee5c7a690  release/kernels/brs.sv-hosted.log
a7d6c765e75a551b0c0445cd2cafef15f3df6c18bf899b7cf4cd4ff8a485dfef  release/kernels/byp.by_instr.json.gz
24b430aa8e9e134b0a195401deb0e0da715960b2431df80322761b0f9f66994b  release/kernels/byp.by_unit.json.gz
b3759350101439e00e6a882570af33463ac6efabfe02e75c597c6830de78470c  release/kernels/byp.ccvtrace
6dab23c46ca78925cb4f7c25c7093e80711e33a83637c4f89f0002c932d11c0f  release/kernels/byp.log
5a03dfa4f3603fef49f1e3639e74e34152ca3ca5ef8e41eb959f8323040fa2d5  release/kernels/byp.oracle.jsonl
41c522eef2078329b763672078db73b4ed96fe45fc5e811f17ce71430e6ec6cc  release/kernels/byp.sv-hosted.log
584359d50d747fb3ecc9c725131518b60918d5557173fb23805f6715c75d3892  release/kernels/callret.by_instr.json.gz
fe72137741338861fe117dcb792bdffc3a0ff2c45d265eca4654917646a88faf  release/kernels/callret.by_unit.json.gz
2bea1b7e8d9e37bb425be4a29e1abd6504abb58fc213a13338a3e1cd91fb0e12  release/kernels/callret.ccvtrace
87a7fb779a1f32bc5539b62e96a4e4f9b37c3de1803461678c88268e4a2a6699  release/kernels/callret.log
9b1d1b50b527f732362f837250aa2f26dabf3e76e16a4794856ebd8f105635b8  release/kernels/callret.oracle.jsonl
49c9ce577dcbff440f05554c789b06d9dec0d7a910396060af380a1afa01bb39  release/kernels/callret.sv-hosted.log
d2774265e1fd3eb0651e8fa8d199d59659e6989ca6adc3001816874b64f19141  release/kernels/cas.by_instr.json.gz
5e3fa6bdd96ec5746c1dbbc5300e340051ea0a809165d6a1304ddc8cae87501b  release/kernels/cas.by_unit.json.gz
674ebfd6f7f09422cb35380c0eb85ddd235440aa4d7caa53d6c41b7df71d0f40  release/kernels/cas.ccvtrace.gz
c64cb63c0bd4386319605ce4acd69ead6e354a41a442c4e4918fedd5daefdf13  release/kernels/cas.log
0ab31a9443336fe5d08e1a5fa5fcba3bc279b19022f7c5007908d39d8ef39536  release/kernels/cas.oracle.jsonl
18907bd265ee81da69b0c11ade642d9c453fa16f5eade5372b84b20a2f61272a  release/kernels/cas.sv-hosted.log
60e1f4e9ac8e0b86183d165bbc25c2a52613e70ba14dd7cef170ff6235b1af39  release/kernels/chains.by_instr.json.gz
df1ab785549d1dda4536bb4f5d4a100fe3c376b924cbf09a56ca4f95fc71b060  release/kernels/chains.by_unit.json.gz
63ae124445d211fafd092a64ab417f1906d32872b97eede91806c2080e3cb920  release/kernels/chains.ccvtrace
1c82672fe564577c0bd562cb730f4afef33a8c321fdd9a7b8d587f85ce269290  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
9e0d1b84c025c960d19726f7225dd0c2ef44267b628214e6c1ecdd8c041601eb  release/kernels/chains.sv-hosted.log
224d95d3c4e887cfb5673197362b0efde0323a6da7ba6436681dc06dba3dd883  release/kernels/coll.by_instr.json.gz
03c5e4666361479716917fbe666aadf99a8444290d27b4daa27ed5adb092a201  release/kernels/coll.by_unit.json.gz
2b42c7537c73670dac9e9ae5c40bf84e8e77e5a6cb9a5f3fb9f31f3bdbbbba54  release/kernels/coll.ccvtrace
4af1a5504d8266e8e6b733b46874c97a95967f2ace3fc2efe59d668e92b55f8a  release/kernels/coll.log
dd718d23c88df5dc7d92b055d8542865aa0e029118486af127312a8a578cfcbc  release/kernels/coll.oracle.jsonl
7821e377bd00cb6a3db34103b481f352da3f702fd75da533b3fa88f456ecb27a  release/kernels/coll.sv-hosted.log
ba34e8e556c667bce0f4e769a15095eb779ce66571ff089b5fd5345ebe04ee75  release/kernels/contend.by_instr.json.gz
4424429814272960d70e801f54325fd9f748b6ce65bffb30d93c414ada2fe2ca  release/kernels/contend.by_unit.json.gz
33c870113c9ed4f68a5cf747574353cadf57baca605b48a82d0538c3d33f7157  release/kernels/contend.ccvtrace.gz
19e8637e3cbfd3f9fb113ce3b4f0176d769bf4a1fd5fe8b95ccd4ec067a4e868  release/kernels/contend.log
81410367e25dd93c401a68821d4702de577abc38fc854e1dd6aea6b93b789e92  release/kernels/contend.oracle.jsonl
5bd69dcd12b4fb62a0abffe3e1b39026863b3d6d4412f1e3d7d560adbebf4ff8  release/kernels/contend.sv-hosted.log
15e9b019e5c257fbb5ec483015d0cdc6071daf0e51c7a43fe613d0642a671b2f  release/kernels/div.by_instr.json.gz
ceb1e99702123305a8abce7997ed98b83cc40026e1ffc94671f1826b2b1c27e3  release/kernels/div.by_unit.json.gz
55c6f3100bd8b1135d05b2dad65e6aaa17059cb0d2953007d0a256b59418ab29  release/kernels/div.ccvtrace.gz
463fc0186414dd791230cdc4c52665bbb4abdfacbf82f44050f74f87e70035ae  release/kernels/div.log
71a567b85cf85622631490187563de9a5661099c78a590adff4ed0a0c3d24c16  release/kernels/div.oracle.jsonl
86e90a401b93e76c64adc9dbc1a0fa7bdcd511af2254962fbf04871ea571130d  release/kernels/div.sv-hosted.log
69e1fcd3136b2afb63089ad2e558bc01a6351adf6a3429d7697440ef8868a24a  release/kernels/divchw.by_instr.json.gz
947a25e6275d6205c7d696cee65e49683cf8f468595eaea9e8c15fa8b1fb2caa  release/kernels/divchw.by_unit.json.gz
bee6b3f7d1f6c2b2ab2877e67c951ad264aa653435fecea4f60ab214324bba30  release/kernels/divchw.ccvtrace
7d456a9c2754a3fd36fc4590993fa9e126bc8902534810cb337a43d8329a7f8a  release/kernels/divchw.log
58a541797f7a2df0a1c7528ae6a3edec212db90c7d3eb20656806f38b5c10b3d  release/kernels/divchw.oracle.jsonl
7b135338bb0bc1ec5d1cf62438f15f5e1d706a5a0eb7d7d117a9ff3340bbd353  release/kernels/divchw.sv-hosted.log
2727e7e5dd3cd97cadea3aebc9ce413a781e921069c825c2236604d3c068c256  release/kernels/divtail.by_instr.json.gz
830fa15e95fc0a80ca20e78478d246e12cb4b894c164c92c09f5c4b861202183  release/kernels/divtail.by_unit.json.gz
a0615fc559dddff2de5381db3913ec1ad0aed13cb3b74168b2004c65e35eb477  release/kernels/divtail.ccvtrace.gz
d2dad089c12fe1427ab57cfe04fb75ad4f559a04ca74172736c30ac5e5bdeffb  release/kernels/divtail.log
75f11a75c9b3b336e446140af4579f05b46c363a76b7aab3ec88154a07ba097d  release/kernels/divtail.oracle.jsonl
b2a38e8c28443b03339202b97a1e782a48b3c89f8c4f7b4a935b3ff3f66b977f  release/kernels/divtail.sv-hosted.log
5c32d5ce1eb422b04176d6df52197c214f56cb0f38b76833260f8015acc3ad1b  release/kernels/divtail2.by_instr.json.gz
2e4740ac9690e96a9d766f4c0f88377d0e80d4207a55b22699630b4b08688456  release/kernels/divtail2.by_unit.json.gz
e9e5867a1ca29cb946057c2f11ff9d22b6f67f3a82fb7b1e1aece5b2f2a78578  release/kernels/divtail2.ccvtrace.gz
3d5cd634394da62aee186b59fbb4e9ddc90ccc9a34fe1d0b7efa87a7fa949d0f  release/kernels/divtail2.log
b2db6b05eb6cf4a0a7677e31d0c6c2952d5cab49d353f0bb1883fe0b2a20ed14  release/kernels/divtail2.oracle.jsonl
a88b50a263f969401ba2d2582b2f878e20d53cd071e1487c497413dbf5d98f22  release/kernels/divtail2.sv-hosted.log
a4b3e793e7a46f8627cc16b8c74101f9f2793a4803ad7810f490b2d687963bf9  release/kernels/fence.by_instr.json
7f7f1af922ebd02099ca52bfcab88fe38046946cc1cede08a368baf71f2d7351  release/kernels/fence.by_unit.json.gz
d836c57cbf06a5ed5502d2e3c95a7cdbdb799949bebde00edec3b70def8f09f8  release/kernels/fence.ccvtrace
03dbc1a3b5f930c8fdb52390501a3a710551a45580046e75d661cdf50d663713  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
caabb20e7643e8bdd7719413e6e4c56a61cbfd29da82fae93650ac02833bc923  release/kernels/fence.sv-hosted.log
31c2bda88347be6129fca15759be721a1705054c9f2dc804d25ca7f921cee9b7  release/kernels/gather.by_instr.json.gz
9ffcd56362c96161c27676d033ba7a186739b6a3d3a5cc040403f45e05f11775  release/kernels/gather.by_unit.json.gz
fa5daec677c616b4e5643c5f2ae386718a356042df909aa778035729e36be145  release/kernels/gather.ccvtrace
4e657faa5217c38bc30db1ef8e1497abe2f2780500031ae263a19a860bd39ad3  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
de4fddd0aca326332667ab9a08ee391b85943e5b56b96a70648927ddc182bd63  release/kernels/gather.sv-hosted.log
8b5db56affad7519ebd2a27ca4cbedc6223e365a4de0503ff4f1622be85c283a  release/kernels/hit.by_instr.json.gz
268694972e7eee41ebd46159d33cc0b2bf6230c27b7f6270d32fe83501bd1798  release/kernels/hit.by_unit.json.gz
25829ff0edab2e490b8864261bc6c0c6914d6f6402c40c493a2fdd9e66a4b96a  release/kernels/hit.ccvtrace
3d811c12fc211bd674c506d1f1b68d0533734d10ea9c582d2188d6c8e08e9c05  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
415f14fc802c65e5586dac061f674d39b531f23470f16009dc4db95828127532  release/kernels/hit.sv-hosted.log
d7d6a06466dee26378fb15834228adc2b5fbc099961b10d6f804ebb5af99e348  release/kernels/lanectx.by_instr.json.gz
26eed9e7f0ab902b7ed507f52dfe91c811d526de56c1c7c9eac13866461d9e5e  release/kernels/lanectx.by_unit.json.gz
273dbdec5c988942e37a7f809de8af5d251c7cf4e6753f90da19ddb163c666ac  release/kernels/lanectx.ccvtrace
c8594246d97299dc48d75e8229b5b63afbbf140647e99ff612385ad27637c0da  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
ea4191365adb72afdc320b97f442881a9cd15fd3279cbb33e59ddce4e37c7c3a  release/kernels/lanectx.sv-hosted.log
1003096d679204d6e75fa5968b65f7b861d8a4f93086fa2c07d0fabefb33cc59  release/kernels/lanectx2.by_instr.json.gz
dcbd2d7e1871089f62a2bd0e6ec44c4def974e3528ad816bd6984823bb3b66b3  release/kernels/lanectx2.by_unit.json.gz
d059b7beefd04a7ef91d4908eb3d60c745ef91faf5110ce1c9b8924fa4a126f4  release/kernels/lanectx2.ccvtrace
78fe5da58875db5f1ace644702d02fd081b51788985b72b6db3e59cd1e042467  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
67d4bd52e8b5f1b8ef001d6137db0446f6e17c63612163b374b5479af1cd81b3  release/kernels/lanectx2.sv-hosted.log
8a205a96e8dc228d3e5dc8fda60ddd8a52c91cb4168f7666aa1073fa91df71cf  release/kernels/late.by_instr.json.gz
129433d27762227d3349278691e86f07cdc32a69e34ca980fbed11c9a821bf5d  release/kernels/late.by_unit.json.gz
81cba8be21206d8146f156a7e50f88d0313f2325da99a87bf61fd821f1707487  release/kernels/late.ccvtrace
6fcc6d73f092bab7db1426d5cd965faf8f9630ab13f2e5799bcf996fcceeb1c5  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
9f6e2d9fc28185a01439b2bb1965973aedd4ed7ea321ca613e7ae6dda2fae21c  release/kernels/late.sv-hosted.log
162160c9851f7073c813a2417f945870474e45903f3c71f11b8cc64cc411392a  release/kernels/ldpar.by_instr.json.gz
b0aa0703e0b685da9079109130912b9c33cde234c930a508cf294a3213386ffe  release/kernels/ldpar.by_unit.json.gz
58122338aca40e6643a8f9c7b23b0c1d51d4caccc8dd213e9bc2340e6589dd31  release/kernels/ldpar.ccvtrace
3b40445ba980b041b7c3fa34515f2b1278213d49cc7373352104064af2ec3b6a  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
69eca0d415d43519af5ed17a71fba357353a976f3f48593a42a0b3853c8b2a0d  release/kernels/ldpar.sv-hosted.log
b512ff87833afc86e66279b8afdbe3a7a6ba705ef9723c06ed71d79aca1db2b2  release/kernels/lnorm1.by_instr.json.gz
16ee6ddd76fa0d137415a47fb0007041b7cab4f27a1efeb0a38df3b879f83420  release/kernels/lnorm1.by_unit.json.gz
e760139050f823e0201f273bb50c84dac5a1dff0813ec57ac3f174277ab95206  release/kernels/lnorm1.ccvtrace.gz
af5a2531832811c9518ce0367985bc34331b734d5c2a603bf8b36e3dcfa53ee9  release/kernels/lnorm1.log
a8d85811af988a1b9fc00db1517300af3d93ec8e589e403d3b9113fa9e0ffc86  release/kernels/lnorm1.oracle.jsonl
b0e76f37902b2f23305dc28ffa4276d44d2dd1c1541ce6377ef5ebd98aa1f087  release/kernels/lnorm1.sv-hosted.log
5594ee26c00bbe874890191cd1a2f57b0c7f7759d6cf32e7de0e193276440fd2  release/kernels/localsp.by_instr.json.gz
54d11be183a4f0f5d31d16582d0f98bf9587177037bdd17f1dce985f1100a759  release/kernels/localsp.by_unit.json.gz
c6506198f21963f6df9b402eb1c58ea408ce27d6f752233c65044aa814a61464  release/kernels/localsp.ccvtrace
ca21a2e613db476683634329514989053d0a353b4528552ede4a883d61bf2418  release/kernels/localsp.log
55e3c9f36e7f7d38c0ddd38903aff4bb4509ae862015c592e6b937ea258042ca  release/kernels/localsp.oracle.jsonl
a2e02c9749613e245546f3d2634d514adf149267ebc2b0c5b3a9e8af21e11123  release/kernels/localsp.sv-hosted.log
2810a6a7d26acdcceee3f00392bf786c0fc398259b12c5d4eec6480b9f8e8e53  release/kernels/loop.by_instr.json.gz
dd1e9101845a47c3c58eb40ecf77a59f050ca726c5f1fbb14869390897cdc72e  release/kernels/loop.by_unit.json.gz
a4ffc911b8fe71c46eb447b87c867173b58612e79f5c8039967652e13a9020bc  release/kernels/loop.ccvtrace.gz
9771d4b68bd86ffb6afc0ca9c3035cccd5536de081bc6a3fc2f5b99986c83871  release/kernels/loop.log
03ce5920c06c93e93516d8e53c3f7169f14e3593de204eacceffc0b8a3e32016  release/kernels/loop.oracle.jsonl
d7f4876a389483eda0d72753d69f40015d57a74499c104efa39361beab4297bf  release/kernels/loop.sv-hosted.log
3d68945fc50c31df8fd0d2284de7d36762e035173b40a8e400938783ec45c424  release/kernels/merge.by_instr.json.gz
02120b43687cb88af590bf48210f2151ebe5674b6d709d45b22eb2790b6063b7  release/kernels/merge.by_unit.json.gz
d2668403e02ad25793ed594a824b4e071f1b31b102b49b628a4600de482b3d6c  release/kernels/merge.ccvtrace
2b98221a7cefac66eea50d5fc6343f49601139078e91811456f615b9302d5246  release/kernels/merge.log
f96d28815f8756b1f5a45ded53e6170883d2dfa10f9eef0d14b8050b1318164a  release/kernels/merge.oracle.jsonl
95333ff84f1fbc69fec675a3bbc55455efe015902189d1cdbcb945c7ee920a6d  release/kernels/merge.sv-hosted.log
dba35db0010863381bb805ecb2f8a5229184761a674e33844741794efb73fde3  release/kernels/missrun.by_instr.json.gz
53d4c17aa27b537d0a723b16f73307f0766659c93f026a3703d89d23f19d71ec  release/kernels/missrun.by_unit.json.gz
a522f5f82ec0ad9a96cabeea26993ef6854de7f888c706b2c32fee396ec194e9  release/kernels/missrun.ccvtrace
0d729f632c6d401aa988b1ed0e683378c4cba9e2441752396b398df271dc21c5  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
7426209bbc2a87050b3770fb037835044af3d62c297bcb7be92a782c7272eb6e  release/kernels/missrun.sv-hosted.log
e377e3c208f02f1422c8609c97802895deb81f9c68f15677d394fda1ead1da97  release/kernels/mload.by_instr.json.gz
ac5085f9b0249c8b7afdd006030679842a97639c71fdc04fd3cf9f3b1e29d645  release/kernels/mload.by_unit.json.gz
cd1dfb2ff29796e21606f3474d9bb8487043ec0318dfb7d92db5fb49bffebee6  release/kernels/mload.ccvtrace
2dc1e83175956e144ec6af96c85cee28b1919a1ba1b9518f3bd618ad1fe2a2c1  release/kernels/mload.log
8000e477b9a95dfb9f0af964e8346acb9d36f1358fd06ffc4ff7cf599d2b8868  release/kernels/mload.oracle.jsonl
d61c189746177f1d146d91f32e5258c88d7eea199f7d7b04c3010735ab603b3a  release/kernels/mload.sv-hosted.log
e535b38b029d1c087e85fdc20e722a7271cff0036dd2c31ee335387006b29801  release/kernels/mlp.by_instr.json.gz
09aa18663d04c54594acc833d2285823002d02108fe01c8f31d75f2e72051e49  release/kernels/mlp.by_unit.json.gz
566b00037131ea26ae70a5d03f1614b450adc8fa0d940a93e96a0b11db0b5f48  release/kernels/mlp.ccvtrace
1603c9e23e892b148919bff9e7ff6fa233299b88d8441130082e089e4bdd004e  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
1ddeb02849ae887fb3edd764bb27696b63a1e18e71c68e9ee17831a8b3aaf7d8  release/kernels/mlp.sv-hosted.log
1866e59524a20828f2c62205307ef3067d1fa3f9c1ea2d86696d85490137d84e  release/kernels/mwmiss.by_instr.json.gz
cfafc2c69d5c8c5e1d1ce6a44521746033e5158de3684ebe3fc2504b20b14b41  release/kernels/mwmiss.by_unit.json.gz
3814acfe5391bdd9a1cbd49498f5450430a9927ac91f0f69dfa70da1d9751f11  release/kernels/mwmiss.ccvtrace.gz
04549933812e3142d72fe181fcaced3f2e3da1e8a97d2d95c9eb84e394e27a92  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
265df83d863abbcdfbe905eb9b4d0f3bfe21194d8b8369bbf31c348de16dcd28  release/kernels/mwmiss.sv-hosted.log
4f17d75407a14fc98b2da6232acc9fa47786b343ca8d63306b018b30d49ecba8  release/kernels/narrowadd.by_instr.json.gz
4a06d3aa6d2f6c3c3028357d5a42cc91f2a5ea42303f052ca5f7706e5d4d45ce  release/kernels/narrowadd.by_unit.json.gz
f20528258481b60245028623072cc47cad49297baec800bca00c8f537fcb97c2  release/kernels/narrowadd.ccvtrace
e0529ea234d11105e5ba107e77234c196a14dfaceceb4d20cd66b9e269314765  release/kernels/narrowadd.log
40a2cf629853dd404bb06b4a07e35abde3d12efc13f26ffe28f923daf2994574  release/kernels/narrowadd.oracle.jsonl
f63e0835087e25e88e6d81a7603fe5bdb75d91e7d9ceca481b877422069851b1  release/kernels/narrowadd.sv-hosted.log
077c3eb384f25d1f9a8f4476f51c7dafee01722cd4cb2491e1d4c240b51331a6  release/kernels/pgcross.by_instr.json.gz
91d3e8321f274898ca1426b135642149035b096bf386805747f95abb55d139c1  release/kernels/pgcross.by_unit.json.gz
4fc6c822895f46f0bb6e6720501004abda4a7b689528e62458fb4177d131bed6  release/kernels/pgcross.ccvtrace
34a464dec6e8b480cfb502b430546b33ba21a5a241b404758bb32fe666e5873d  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
5a599eb09fb6dddd00766c531d303f9100e88ccebaecd9d808c40326680c42a4  release/kernels/pgcross.sv-hosted.log
d1ddb1f7ea8e18c76e53660341ac691ef956b88e1d914963c021b0b64ff08022  release/kernels/pguard.by_instr.json.gz
e1cce2c5173eaf5482be8bdcd29f0f42a1522aaf39ee68f52b044cf8c0df35ff  release/kernels/pguard.by_unit.json.gz
1fa009873c82e63f95dcab89a6cd07c9fe9b575bf5dccdf0819d3128747400e9  release/kernels/pguard.ccvtrace
b61c575ca52310f3dc3a2e83878d4888fc2c6733e49fe5e8cf050b07a61ae525  release/kernels/pguard.log
690e56f1cb8d97cbf67124b7dff3ad0a90cb8981814cd1709cf0cd0e035b3bd9  release/kernels/pguard.oracle.jsonl
46b53e25b387b5bea906c5e1bd6eb0b5f1a2c714b277465499c34bc4b362284f  release/kernels/pguard.sv-hosted.log
f465ce0b3840133a21e8fefe9581ce7b09edd73590745f68e1387cdb3e48e043  release/kernels/plog.by_instr.json.gz
7c3a98d526ee2968b783e3339a9631c8f546de1522bf3a59927a94a1ec5821cc  release/kernels/plog.by_unit.json.gz
5ff13e4ca20f1b54c2a3d74158e7a4bbcf1d86fa56ee38384d9b74cebb5768cf  release/kernels/plog.ccvtrace
0f8569e8c724f29efd5ea7ba2cc2202115934c735d61c68408827cc7472572a6  release/kernels/plog.log
0c99915e2da60f4670da00504a6371d7d17701d4431e733a3ff8fa98a2030d6a  release/kernels/plog.oracle.jsonl
8eccad84abbb8ba9c8a316a4267eba9a7b22aa0458b6707d7feeae540fd080c7  release/kernels/plog.sv-hosted.log
de931c2c6067770979cfba16f6ee2ee7bff9d1e0309c6d7d1f0ccbf7b83eeab6  release/kernels/pmovdiv.by_instr.json.gz
870a16f02f8ea41a4219752587041f9415f8aa168d1f06cdfd17d9e8f43830c5  release/kernels/pmovdiv.by_unit.json.gz
e075bfcb3ee5222f8ba915b4b36bdf7b4cb3c14e2fd4a9dfbe1274382e559a68  release/kernels/pmovdiv.ccvtrace
b7461941c0f088b6c3238344225644bc890f0944ae48dff9229d631647d6d995  release/kernels/pmovdiv.log
7bc646cff6166a51bdce03d7c1b7209e871f0a91d743083a9b910a80bcd0b33f  release/kernels/pmovdiv.oracle.jsonl
ab3f513a126997a369181989f317700f1a256efa103b1ef3c811d2f3f3b3e26a  release/kernels/pmovdiv.sv-hosted.log
3d34bd5abf1f0292c41098040c4564f8e00b7b51b5dddfc72f2d0b2c8f4e22ca  release/kernels/predkill.by_instr.json.gz
ac12710fed4d3fcbed90f49176a569dcedfddde80f0e515110f30255f80a4e65  release/kernels/predkill.by_unit.json.gz
92791a422e1af6b60bd379ae9062abf80882212278be1a1b245361798b22fecf  release/kernels/predkill.ccvtrace
3a7d146452372cd7790dfc2791ee18f8ba837034423217462caf4f766bae92a5  release/kernels/predkill.log
c7e0520a05c39e38fa15182cb9dce2cb4e69fa6f6ddc5114c55ecf481bfc8afb  release/kernels/predkill.oracle.jsonl
861ad00a4bf8757a14792a40e496fd1e7dd7cbc3ff9d3d24adbed8bce8eec653  release/kernels/predkill.sv-hosted.log
23454e1ed0cc7dc3b94b6c2423dffe186afd2e9ea8eb5f2d42627ef5f22df9c5  release/kernels/predlane.by_instr.json.gz
aeeb04670b9eab313985c9b302ca3c2f5d7f5368496ab23cfd179ac6293cd858  release/kernels/predlane.by_unit.json.gz
81dca1c2370d9d1d21b39830815a494865f6a9aeefedf03b6dd0267428e815be  release/kernels/predlane.ccvtrace
3ff475811e4a1e501c43ff0e696e5326c0b35a3bf867d5f93ec46063fe9229e8  release/kernels/predlane.log
c45f4177b9e84fc8a6e36b13534a0c7636eb30a3f8531847100ce5e23bf404b1  release/kernels/predlane.oracle.jsonl
0ed209805659df577fc5258596231bcc01953d6fe2a51e94ad102b9ff4814044  release/kernels/predlane.sv-hosted.log
e01aa47388412724048bc4513cd4b2de4e87968494b4a998ceb15c2dda83627d  release/kernels/predmerge.by_instr.json.gz
3595cd7280b622304d214f6b9ccad1b48b60a0f9cd08902d9789ab9a64c2bf10  release/kernels/predmerge.by_unit.json.gz
475b57f3d90e9f1d9173592fce9db71bb826ff7ca572a1a1ac57d0ae8e5f4500  release/kernels/predmerge.ccvtrace
6cb0312b5a2c8d3e26888febe1402ac04005acfb89c617763855b8efe49ebcd5  release/kernels/predmerge.log
6c737c49434bcd08e3e0814c8b1dbf15c586ae74f7929ba3148ddcee2c62c845  release/kernels/predmerge.oracle.jsonl
4db5fcf76a5dd49910e025a99cf560242f37c0ee55c1e69dd8a641585ab86d7d  release/kernels/predmerge.sv-hosted.log
0e7bbce509dd3d43e34ffb1cde5e6752acc60dfae20abfce043ba70c6adaf3ce  release/kernels/predspill.by_instr.json.gz
8239425bc51f899e7642543a87e15e46ae19510902fb295816a780de1e9ee9fb  release/kernels/predspill.by_unit.json.gz
daebc939545b34a9c504ad8083199dfb5811ede11164c627ce8f53262c5bdfff  release/kernels/predspill.ccvtrace
fc4b5fc974a5f7c81f9a6241183ab4a9fd3b121a1af3da0cf1e48f9830b465a3  release/kernels/predspill.log
b7c84c6478117ffa0f06da0e6ad1e4628e2683426a7911080810e78e06a5242e  release/kernels/predspill.oracle.jsonl
635bcb4d3f6c4d9f2dc88ba9615ad272e06c9c89ca734bcbb255618217e604c4  release/kernels/predspill.sv-hosted.log
dd5a019650976fc6bb4609bdc1a93717a53527f94aa02e73a213257885356e2c  release/kernels/predswap.by_instr.json.gz
bb2c2b159ddfcea43b682d2d1314c9c7547cccf75dd567389d5e327e8355e70c  release/kernels/predswap.by_unit.json.gz
d40f6232c247b5ea7ac73ae5b06d83c74db3d059b3ef515d307c65fd6492145e  release/kernels/predswap.ccvtrace.gz
45511216939b8cf1c95d7847435808bc03173e0d4a4c7763e17de14dd07f048e  release/kernels/predswap.log
a6d4f7ed517553816d889c7c9eeb6bcfd1f6c973fbf682ecb69f3c2de619f7bb  release/kernels/predswap.oracle.jsonl
e33351a4567b619e2afb55758f72895a6a4b26f66f875e3a8db318a15c908189  release/kernels/predswap.sv-hosted.log
70da7b701c6c4189f8964283fed5c8f7ea90f8bdea0f639a83985e149edb147a  release/kernels/privwin.by_instr.json.gz
a546bc8148e5575bf89d52c2ecc953412f9cbcc2217da67825c007f4c20c1685  release/kernels/privwin.by_unit.json.gz
e0dd2c3d52e69a7244a00b403e4569aeff43d3c59096ae181f80fd3ea565c35a  release/kernels/privwin.ccvtrace.gz
e5d8e213c663aaf9f07cc1b0fb536a41bbfca0af3d6e9f78839233fcffb1abe0  release/kernels/privwin.log
861f686fc4480363472908d679d8815e8c957d768e7ab32c826930527b0fb7a8  release/kernels/privwin.oracle.jsonl
effd65a873cd378bbb4c205a2e8cb1c91c4dd4829e6a61bb91950e30188da2b1  release/kernels/privwin.sv-hosted.log
56be5ac4d76cd2d1b8080f6a54b52bb01fe8001e2f477516ed5d2b4576d40064  release/kernels/provswap.by_instr.json.gz
2a1c0190f19b0c29776ad5ed0649bda66d9ef04d568db5a9fc2a2e887af8119b  release/kernels/provswap.by_unit.json.gz
8c0f671a7a6a8c7c5078f07c7757435092cc3aad532b6c3f80371870bc4673b3  release/kernels/provswap.ccvtrace.gz
74c0b1a331714cbc023d8e05ed657e7d476f883aed1dc1c3336ace16173ff67f  release/kernels/provswap.log
c9c32a793d54cc7401477f582487f7e8b345b2669a75337b8d6327120d98e5dc  release/kernels/provswap.oracle.jsonl
495415f9ef0b45c817f4e70278a23a8861442dd0c85ea89c7eeaa3a100d57781  release/kernels/provswap.sv-hosted.log
b88dd529c7ccf83b2a3f7e0d838240dec1a124f6594733e9815c7bfc46c43416  release/kernels/retmiss.by_instr.json.gz
2145f8514fe23e08971b292cbd8aadd9a4eafad634735e6af0b1098b414df89b  release/kernels/retmiss.by_unit.json.gz
3ccac2cf78eb1a439faad1e1735b7499c74f8805144deb75761fb312e608c035  release/kernels/retmiss.ccvtrace
6099963f393d8fb64a5406efb53c3f0cfcfe6d9d87602a67ab8279cf56e2bc06  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
fc4f8b7680fa8b7fa2473ad1d9700d718d1ef0685755cc5013f18a4eb37a74ec  release/kernels/retmiss.sv-hosted.log
ceebd926faa32488748d6cdcaddd8d88a137e7a9386ede3937fcd5c3ae305919  release/kernels/roconst.by_instr.json
53d823729bb7285348d22c23143390834770c9ac6ef38814cf9085e34941975a  release/kernels/roconst.by_unit.json
1cb10e10e73dcbc817ceede1ca864680d2f39bed46944e6209d4eca4247e25be  release/kernels/roconst.ccvtrace
ba919128140b9edb5aa26f702a889e53ab4327a687149e4328882908543e62c2  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
5d29f10cb9ee654a79132a9d6d1b4712c2baf6c395942e6004d4385a368cd9a4  release/kernels/roconst.sv-hosted.log
46b5b63a1c0960cf9f7ceadc5e150b96034a970636a00c0ba64ed41b664d3400  release/kernels/rogated.by_instr.json
11f987d2efff39624c11ca80810ca3ed965653d197b566c3290bfbd567b8baa2  release/kernels/rogated.by_unit.json.gz
0d024b18ae1f3228d4e8b80b6b2a4a1296e62735c5b97618e300211272c5dac2  release/kernels/rogated.ccvtrace
27fa960f4e7de9295ec72002bf956f537cd6dd0540e1e2f5b57d40c2c9a61529  release/kernels/rogated.log
7cd02bd4cceec5a044d6b4d6a80df1e68ed0ae71b0b2a953143636d5b809ea6c  release/kernels/rogated.oracle.jsonl
dacff49a62fda5e77a20169f1ea8145dc327d1827764c78fd953ee5f4933d923  release/kernels/rogated.sv-hosted.log
69e6d939b46a1a6515a37468134e86a7ff1ba27becab8756c99195b451f8f347  release/kernels/rokill.by_instr.json.gz
e8d25c474a055011baee80a1848ae29cca548c4581aa51ced57af75d00fea9dd  release/kernels/rokill.by_unit.json.gz
e2a5bb9f913859c5f5dfc01cc6a014faf9cb9670609f3fbc97cdce848721836e  release/kernels/rokill.ccvtrace
ab331ddffd4dc798fe43508baffd54e85940fd7dad8fd0bb7ba5d8b24888d19c  release/kernels/rokill.log
94efcef96af469a512d346ce61623980fe86383188eaebd55120f716db596f14  release/kernels/rokill.oracle.jsonl
6a1e486d9a03299ac54bd81f2a2716326e390441115f81e4b3b12e36fc63e65d  release/kernels/rokill.sv-hosted.log
fd25d90038aeb718574963203f3b08254a7dff578909b807b3e514affbbfd6a0  release/kernels/rokilllane.by_instr.json.gz
a877bf87d258dc50fc2827c67b33389f0ebc5ed9f1ae5bd48ebcdf29bfc1cc04  release/kernels/rokilllane.by_unit.json.gz
8343c02146bed551fe15916a08c5addf833c71dd71e5fb4fcb2ba0f7a6e7e6d7  release/kernels/rokilllane.ccvtrace.gz
ab35fce4f7558f5595fe0042cef3297e4576a069267630a5368ed6ed2a63bf6e  release/kernels/rokilllane.log
f5ca6e666eff2f44894df74a291b43b3c0e7be0a63a47d795fdefd7b22016f45  release/kernels/rokilllane.oracle.jsonl
6cae97dd58598ef976fa52934af05202b5d688b1770a6a73a16b14b5cf491acd  release/kernels/rokilllane.sv-hosted.log
5c069bdb9e8e7526db0865c572c32a0c4a62a2b6fa52e560fec3d0fd926c5ba4  release/kernels/rolaunch.by_instr.json
75b4503d6c8b47b7f1f2b88803f34555be36484c9ef428f526cfbc9c1af20ae8  release/kernels/rolaunch.by_unit.json
df8b9cef139a713ee5c610ca9abda920aec782b097623cd5098d272f6ac1dba8  release/kernels/rolaunch.ccvtrace
0c491b2db6ebe531dbec27eb58a6f0ba5db31f72cf1b54922a3f36ad13112310  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
ce6c2ebc54b43363a6cbb33b055a43475ba0be9018f0603fcc924e5a12389f63  release/kernels/rolaunch.sv-hosted.log
ceebd926faa32488748d6cdcaddd8d88a137e7a9386ede3937fcd5c3ae305919  release/kernels/rolimit.by_instr.json
89da615f7a74e78ae9fad7501b8826c5e2734dcfec4a998c9a65a6642e06f842  release/kernels/rolimit.by_unit.json
8f7d5a9dc883501360f0841dca09a183173135aba8974b64af582668757632b2  release/kernels/rolimit.ccvtrace
65b3a0909869d45a0ecf9c7072513eab037445ce11351c4667968f5eaebbb366  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
dcb2048be3e511dacd91d9568053c83b15d4c7f6c32153227c91fec27d721be8  release/kernels/rolimit.sv-hosted.log
a4de735ef3a8b1be599cca43fe55c427926eee6a07574230633d59b8a09e12ac  release/kernels/roload.by_instr.json.gz
102900dcf20097c0e9553aaa6eef47d7d3338dd092a184990190d1a3a2da7889  release/kernels/roload.by_unit.json.gz
ed4e9af945164fb3ad7d63473f2196bf303f454858aa58be5162d4121e8a3f07  release/kernels/roload.ccvtrace
efa56ccebc9ab297d47ae179e003599322f6a13b36f3f34cd8f8a821bf1d9d50  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
573e5681ba448cc8c4e2f8c7c1f1ae3243b5271dfdee3ff793e27d6d00fab365  release/kernels/roload.sv-hosted.log
32b29be0af001c868a0e0b29a4983e9d73c9cde06a76c75c6df99ceb3ac02c75  release/kernels/rope.by_instr.json.gz
72f543e6fc8ed048fb37750c5a010d7ef41bcebea64cad5ec429109c9d55b030  release/kernels/rope.by_unit.json.gz
b3fdfbfee5b85c15b91464751e877e9841de43f4562bbaa72199c44c7a5d8eea  release/kernels/rope.ccvtrace.gz
878005c1d20c26d804b6733f911c163f3d2091b667e6236c3805fd3f0e09a498  release/kernels/rope.log
d55f9efae392dc8877c102c01c0810e7654b666b6ede386328108164c6cf88f3  release/kernels/rope.oracle.jsonl
5e2bab34d6339d5a7af665531bbb6c6db12f4124d67fb2d8f64f629ce08f7b90  release/kernels/rope.sv-hosted.log
1afe67933bf01a730e41a034bb150832144f59651b3abda5a1e4a610a7294f85  release/kernels/ropediv.by_instr.json.gz
966d6124ceba87a3cc13775e6d9b59479d9e96fc8f762302573c184fe66e76c4  release/kernels/ropediv.by_unit.json.gz
76cb6e24729bb0414ee5cf954c4a07caa81f922108d4dd9de8e5d759cdf1c77a  release/kernels/ropediv.ccvtrace.gz
113b05281066661c39167cda2e8388ca77397e571cb5cac775f108acd39eb545  release/kernels/ropediv.log
10c0ec6ec18b7b44638c790033109198c079d07c1537bf193353ccedd00a920f  release/kernels/ropediv.oracle.jsonl
102ab382b585935b18a89a5a2f425fa2bea023d0d1ce60ca1a226e8cb05c8a7b  release/kernels/ropediv.sv-hosted.log
ff0f62e12ae34b0aae82cd30bd5f534c514b592823dce4e116635f016cdc3a46  release/kernels/sel.by_instr.json.gz
a0faf0d4ca88519f5c5ecd288dedb6c70833a5be95f231421dc72c580a2187bb  release/kernels/sel.by_unit.json.gz
8ab90f7e3c9f82ab3609f9b8878197689967dd9e2932703997c5b93f44711074  release/kernels/sel.ccvtrace
91325be792eb14420005503449133970e0483925952863d07e38c6eb6dfdb1f8  release/kernels/sel.log
87f6a81e8afa004c8039bf2f61c90176fcf29ab29bb17ac44aa016a5cc8438fe  release/kernels/sel.oracle.jsonl
b6e750632efae5e324d5461d75d2362fcef300e31a8c64ec51d70f5269a4df6b  release/kernels/sel.sv-hosted.log
9dbe0c8f2b5acdf1deb6f4a1db267e5d9745bc22abef9633db9dfc8ccf394e5c  release/kernels/sized.by_instr.json.gz
409ba140ee0b446971c824ba8cf97de9fb19a94c66a37b67227f0e13418fcd57  release/kernels/sized.by_unit.json.gz
bfdc00e01e205cc1a692dce6263a56300a80d5584d42df02d1fd13e32379c201  release/kernels/sized.ccvtrace
10ea7a8d6d2638a216095100b389a9260e762cb53d5ceb98162d3d482c0d46dd  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
557c4239f7bf5c245fef31d890d43506c6ebe26279c54dcc474f3876e68b5a83  release/kernels/sized.sv-hosted.log
271fe21c2b3c77bb60186623149c7e56f289ba97f4efa18206d7a930e03659cf  release/kernels/slotform.by_instr.json.gz
cf01ab9c80d30a07fc0aa7dbe550fdfc8608b0ddfaf660c3f82500ab9ef39abb  release/kernels/slotform.by_unit.json.gz
bee72bb49ddc65e025cc4a6c5d112734a607ebc295eb0467ce967eccfa638c92  release/kernels/slotform.ccvtrace
7402bd339b862fc73c1dffc61f08f5d941ac75474be01e78bb87d7c38f69faee  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
80c21eea64c83fbeb78209aaf6eb12f4239ec28d4083b81136f9aa26a0c0640f  release/kernels/slotform.sv-hosted.log
0805e0c6519d7309ed0685e95eb6551a44affb5feb11d7761b14534be3437268  release/kernels/spinwait.by_instr.json.gz
6851e527a15a0ff5aefc601dd39b798b653fa801ee933a29f9e76a033475f456  release/kernels/spinwait.by_unit.json.gz
36096dcc127e1ff260558d091701f7901eea329a9997fc01cf4e126bd66db86f  release/kernels/spinwait.ccvtrace.gz
261440c20013ebd2b65a3635531e27f05d708f5e12e364b4dcc75a27942ab3ea  release/kernels/spinwait.log
868920637236c878b33779bd450439466fc3626996a3164573dc11d437d5c709  release/kernels/spinwait.oracle.jsonl
79723c98e4e04440efdbbc155980e7eb9eab713d6f16eccda0a5ac9663c89120  release/kernels/spinwait.sv-hosted.log
6c32b6f3b6e0f0c47a8de59628aee4ab23a291b94380f980236799e3a2d67d79  release/kernels/spmbank.by_instr.json.gz
45bf27520a2fcacc4927c4e02026157d0b4965dc7df71075d54a85ab29e20a17  release/kernels/spmbank.by_unit.json.gz
03dfb5090f96ca7bf9fc9ab6732f3c62bc4d8515415724582afa7d4542e81b8c  release/kernels/spmbank.ccvtrace
f2bbbbb2ea29042d6e6aa1bf518e4a02da88e3066cd3dcc76f7c24c42902ef78  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
5d6623be195485edbab2f34a1bec8a462528056b7fe2f902441e4b92b640af72  release/kernels/spmbank.sv-hosted.log
6c15dd81e8d8ff06df90c9f6e69acc69d4601474e090adbc1b3bec5301741355  release/kernels/spmlast.by_instr.json.gz
b62cb3efdb9df81a1aa8bb999f562637b4d17a51f5c08d83d36cad8c3af90ed2  release/kernels/spmlast.by_unit.json.gz
75fa96c85cda34dd391db1656289d5454393c264e5d589aa0815547428c63ef5  release/kernels/spmlast.ccvtrace
e87e0d1b6144ad374cf9a7ab71848272822b54bb7f211b65dff1abefd5839d12  release/kernels/spmlast.log
058bd26df96d7abac4295d031ab57caba454dd288a7dc17e70f3a95259914bff  release/kernels/spmlast.oracle.jsonl
dbbda57c780b00f228325d59ca1990748657ddd7b4100a0f0e142ce4e65785b3  release/kernels/spmlast.sv-hosted.log
1d5ddb12cbaaf92da9c6164bf10daac588cae2c79060c29ae4e12d405febc07d  release/kernels/spmrmw.by_instr.json.gz
1b25a0afee9452b162269e5b9f490f6e97270e56eee3dbe7982e7226256a8f02  release/kernels/spmrmw.by_unit.json.gz
4bda65d7379c42cc0e9b0d496eec3b1aee466f72b471f6b12722486264080919  release/kernels/spmrmw.ccvtrace
86f0a12363860501eacd0112358debf4f0681f6c2d8075d2ef3f60daf0a1f88c  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
7ce12d122e4c84952c2a3401625d90ab4bb95b6c780d1b6e8a24efed9a8389ea  release/kernels/spmrmw.sv-hosted.log
a1b31b088a2a4c57c2a053ae19366fa3f8ed5ebd6b0077cc178c704e7e7cef3b  release/kernels/srd.by_instr.json.gz
ba93ed29755a6ad3a70cb92c50839c2e8580b3f3a6aa9ed1d26fb78714ac84c9  release/kernels/srd.by_unit.json.gz
e3418b6c4f653064636907026352c35cada3d710aff9ab6ed097ad07d7094c09  release/kernels/srd.ccvtrace
8e269b91f0a7b518d85d2c8061115e17f4223b7202ee9d7f3d7fe5ae96377393  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
6636dd1b0894fccae1bb4ce9c4d86f0ba3473ecb5df4481690b22f97cd560d28  release/kernels/srd.sv-hosted.log
e292838f89531426845abe2805f1869e529bce16866790f6382490888ad22c1a  release/kernels/stall.by_instr.json.gz
4931ae551b8adfffe2d5e558d5ad507ff439806f87b913ad884862709c452e03  release/kernels/stall.by_unit.json.gz
fc123261325deb9001dfea1673ff2bb48401159eb10533ba30d626f227c46227  release/kernels/stall.ccvtrace.gz
9c78af5fcb9cd32dd30bd580788956c29f31d7a0813584c3eeeb69cff86e9e63  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
579a0f9a27fbdf33a60bd9cfd17127273177f20c342a2061c25e157e6d26c5a3  release/kernels/stall.sv-hosted.log
04d4e7aedfdadd6e5158172e156e3a9addb1328adb376027909c69c80381fd7f  release/kernels/stream.by_instr.json.gz
14229c5933c6e110a260fba5ee53b834ff77a2b14acf432440b5f9580b6a4ea9  release/kernels/stream.by_unit.json.gz
19f127eaf0eb5e850a716d3b269dd1bc34fe17414d76db00110b7ea70ebf4988  release/kernels/stream.ccvtrace.gz
66c15827df346b429451c0daa2d0dd3f49cd99698f8abcbd8f8e164d64753b0e  release/kernels/stream.log
889029a6efd1eb4fe5ba22a085974ff59107044c44255cc3de5c186597612098  release/kernels/stream.oracle.jsonl
6dd3066d4efd263f4cd2a6a79aea52a79cb0e92d67c40dce32539d0bb2160bca  release/kernels/stream.sv-hosted.log
e9d4be7cd1d5b4a35474f425b08f871a93a2e8f8944f3f3bed7a338c7094d071  release/kernels/swap.by_instr.json.gz
f948e689c7792e484d7237ebdb1d7631916f5d043ff505600b3238620ac24266  release/kernels/swap.by_unit.json.gz
2c01695435d52b4e7de2c8123bc3857d2174da1cb4a84cd41eaf3bc25cfcebed  release/kernels/swap.ccvtrace.gz
04db449892f49fcf27dbf46054dc75c10e74f6c897bb980241c7f7b78cb014f0  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
c242cce203742f913f025d81957f32000a5a43913ccee0bb6624f3d9f36148cf  release/kernels/swap.sv-hosted.log
a9ef1a5758f6704d2717ff3688d65df8ae3c5260258410db44f4312380c28da2  release/kernels/transp4.by_instr.json.gz
24f88a0303c466f47f3776a39b6c5aa6738dac327d1c3104d8f782325df6aa46  release/kernels/transp4.by_unit.json.gz
d118f5f5c55b2cef69276c72dcd4943f5011e9166ee04c8122806b932989df2a  release/kernels/transp4.ccvtrace.gz
c2c8ddb0ccd2937eeabc994d7379479e53f03ede4351a64df5f442767d7be8b4  release/kernels/transp4.log
06396ace3ac19677fd39c700e408606e5bdbacb24997d663bbe8872e63dd74fc  release/kernels/transp4.oracle.jsonl
a9d91a4b4db70b8cdd1586a31cfa659c88411bc00e82ad9a120f3f8e72f714e1  release/kernels/transp4.sv-hosted.log
5bb7b0460c0c3ba8dfa393a915554fc720927e89ee4c40e5847a55c7e5ca4cd9  release/kernels/unal.by_instr.json.gz
1c348c40c9676f31866fc9b3a8dc167c751852c554f1f0e02ab1d267d0d43773  release/kernels/unal.by_unit.json.gz
2a3558ce007e790d31cf1d50f51ce57d38d1ea72dde09ad5b7e7784c3ee5984b  release/kernels/unal.ccvtrace
9bffb4d9d9aec02eea0200a9db1a404a79d285ced5727a9b37feedfb90e82c06  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
05550683afa31488fdaaaeaf94232d19e126c85dc0c162c1e285c77d22200184  release/kernels/unal.sv-hosted.log
c6c8180a34a5220e74eecdc5ca5ebb60f5f5fe979a8516f2fd658cac1724a28e  release/kernels/vadd.by_instr.json.gz
c722f6d2178fb23020b77b12de53f67c84da695b33d466dffce2b9d579289e18  release/kernels/vadd.by_unit.json.gz
0b9454a242314a63db737567a9841ff6db61e4b5ed0e2b058321805c406734d0  release/kernels/vadd.ccvtrace
08737a0e6fe62edea438c1ba3bfc1e6a6a04f1f9e955f5d39ced034a69c81463  release/kernels/vadd.log
0276b6d0611a4bbcdc004ab3987214aea138245bc7217504147331689a9c0880  release/kernels/vadd.oracle.jsonl
e2aa948546ce05bbb96ddb16509f84b4469e29e610b72686d023eec445a79ebe  release/kernels/vadd.sv-hosted.log
a0d1748c7a2a5d861457c4009cc82fd17953163508cca9ea191113607a9dd9cb  release/kernels/vadd4.by_instr.json.gz
0529cc65be685cc7ff70b98df9abe8ac2e8e23bdea9d86132f080c2ece390b7c  release/kernels/vadd4.by_unit.json.gz
ad745b745ec79c7bcb17be1b97f8bb5ba320622e95e2aa685a8dd672b2141a8f  release/kernels/vadd4.ccvtrace.gz
05ca43559ef6e9e064e2621d43b101540a219ff9d6c13b03b383dc6923acefdb  release/kernels/vadd4.log
225aa18fc9f38aa9ad615aa11de254337d59fa705877553d873062c68366e0db  release/kernels/vadd4.oracle.jsonl
396a967da54ea0019ee6d9ae2ba01504780cc30348dc9729821bd0f17a368744  release/kernels/vadd4.sv-hosted.log
918311f8442acf80769aee05d83384625ccbfc2b7fecd9aa9649d804e7fd1df1  release/kernels/vadd6.by_instr.json.gz
202285524a91bf91254966c1488592a5a3e36af66b824db8156905325903370a  release/kernels/vadd6.by_unit.json.gz
c5ce38e98b13260493dc28bd6d36bf9e71a1ed9a7d0457203ccd529ad9db4e5c  release/kernels/vadd6.ccvtrace.gz
df1b908904da37ea60c32b0f96d4e035501a812bd178f59e090cca25e8acd851  release/kernels/vadd6.log
10335385a8b6359c5e8310565561a4a5febfe318ef4ea0a6e537be2d372c54f4  release/kernels/vadd6.oracle.jsonl
015fa69a443dd534c11a99bcff5a9a3de5907e568f1af7c24778d185834ac7a3  release/kernels/vadd6.sv-hosted.log
631cc009121001e83367bbb6ea374724554833b9027deee33adad634329013d2  release/kernels/vaddslow.by_instr.json.gz
ebb41dba35fd3d1d964b0aab9a70c88b780eb9eef50a413c338280f8cd6a1748  release/kernels/vaddslow.by_unit.json.gz
9c1905851eb04c6ffbf2e266635a061817a97fd033084b6440a224c4df2dee1f  release/kernels/vaddslow.ccvtrace
bb494f8d3da63b6e0d8f924542b3523a3dbcd65e18bc4b2d3209c4d88a47fdec  release/kernels/vaddslow.log
e9e6218e8b8450e9f9ff6b39d659c994a1e51c527a0c5bd10d18b5658ae0e344  release/kernels/vaddslow.oracle.jsonl
6b8c8f790cbdd2c56005907fadd43913167f97303eb7b1d029ba8cc033228ab8  release/kernels/vaddslow.sv-hosted.log
1e66154e57b7ffad85bf45b225a0a535c2e65bd9fe304f64c40377082f239a43  release/kernels/waypred.by_instr.json.gz
c8cad569afdb8b717260256f63944263fd51295f0313eaad46b2d64617ac2cca  release/kernels/waypred.by_unit.json.gz
c3f54adc7ccd2b6ca9e24b0dcf2807c3dc77639cc5d693e83ea961cc50d2f134  release/kernels/waypred.ccvtrace
ab9e3c501bc5c1b6f4a5d631315ccf322b7679383d5bf6013b30e4b1239e849a  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
37c773155cc1ed1d0277567ab9b27c75d57316103a8b2aaffbf31b512bc256af  release/kernels/waypred.sv-hosted.log
5836d702c08508de53720c7168e9bc0cb04ece13f041010d9d7b465661472047  release/verify.log
692e1dfa6d6d734c6a09e89cd0ddf512135aa1a8b07c26617faf360b865e49e3  release/wiring.txt
```
