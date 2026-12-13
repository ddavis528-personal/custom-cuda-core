# Snapshot snapshot-2026-12-13-8667134

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-b38c7f66-le34d0` at `86671343ed1fa068753500427d792100adf792ba`, and this branch is rebuilt from source by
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
| Source | `ccr-b38c7f66-le34d0` @ `86671343ed1fa068753500427d792100adf792ba` |
| Built | 2026-12-13 (UTC) |
| Gate | `tools/verify.sh`: PASS |
| Compiler snapshot | custom-cuda-complier `release` @ `5979d07e011117a0ece36b6b290f8bea8c72545e` (source `05a36c523d44ca743d8d6f8e002728d76aeb889a`) |
| Verilator | Verilator 5.052 2026-09-05 rev v5.052 |
| Icarus | Icarus Verilog version 12.0 (stable) () |
| Yosys | Yosys 0.71 (git sha1 b4c586fd3, Release, GNU /usr/bin/c++ 13.3.0) |

## Kernels

| Kernel | Result |
|---|---|
| `addrhigh` | `name=addrhigh finished=1 cycles=1258 from_fetch=186 retired=5 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/69 violations=0` |
| `addrlimit` | `name=addrlimit finished=1 cycles=1231 from_fetch=159 retired=5 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/69 violations=0` |
| `addrneg` | `name=addrneg finished=1 cycles=1256 from_fetch=184 retired=1 issue_groups=2 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/69 violations=0` |
| `atom` | `name=atom finished=1 cycles=9773 from_fetch=8701 retired=29 issue_groups=29 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/69 violations=0` |
| `atomf` | `name=atomf finished=1 cycles=5812 from_fetch=4740 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/69 violations=0` |
| `atomkill` | `name=atomkill finished=1 cycles=12615 from_fetch=11543 retired=1652 issue_groups=1652 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=52/69 violations=0` |
| `borrow` | `name=borrow finished=1 cycles=1272 from_fetch=200 retired=7 issue_groups=7 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/69 violations=0` |
| `brs` | `name=brs finished=1 cycles=1272 from_fetch=200 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/69 violations=0` |
| `byp` | `name=byp finished=1 cycles=1302 from_fetch=230 retired=14 issue_groups=14 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/69 violations=0` |
| `callret` | `name=callret finished=1 cycles=1428 from_fetch=356 retired=40 issue_groups=40 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=37/69 violations=0` |
| `cas` | `name=cas finished=1 cycles=8013 from_fetch=6941 retired=56 issue_groups=56 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/69 violations=0` |
| `chains` | `name=chains finished=1 cycles=1269 from_fetch=197 retired=29 issue_groups=29 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/69 violations=0` |
| `coll` | `name=coll finished=1 cycles=1251 from_fetch=179 retired=24 issue_groups=24 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/69 violations=0` |
| `contend` | `name=contend finished=1 cycles=6604 from_fetch=5532 retired=7104 issue_groups=7104 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/69 violations=0` |
| `div` | `name=div finished=1 cycles=2151 from_fetch=1079 retired=144 issue_groups=144 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/69 violations=0` |
| `divchw` | `name=divchw finished=1 cycles=1286 from_fetch=214 retired=5 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=28/69 violations=0` |
| `divtail` | `name=divtail finished=1 cycles=1815 from_fetch=743 retired=96 issue_groups=96 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/69 violations=0` |
| `divtail2` | `name=divtail2 finished=1 cycles=2691 from_fetch=1619 retired=366 issue_groups=366 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/69 violations=0` |
| `fence` | `name=fence finished=1 cycles=1256 from_fetch=184 retired=7 issue_groups=7 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=37/69 violations=0` |
| `gather` | `name=gather finished=1 cycles=1361 from_fetch=289 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/69 violations=0` |
| `hit` | `name=hit finished=1 cycles=1412 from_fetch=340 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/69 violations=0` |
| `lanectx` | `name=lanectx finished=1 cycles=1238 from_fetch=166 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/69 violations=0` |
| `lanectx2` | `name=lanectx2 finished=1 cycles=1365 from_fetch=293 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/69 violations=0` |
| `late` | `name=late finished=1 cycles=1362 from_fetch=290 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/69 violations=0` |
| `ldpar` | `name=ldpar finished=1 cycles=1347 from_fetch=275 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/69 violations=0` |
| `lnorm1` | `name=lnorm1 finished=1 cycles=3905 from_fetch=2833 retired=526 issue_groups=526 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=44/69 violations=0` |
| `localsp` | `name=localsp finished=1 cycles=1508 from_fetch=436 retired=40 issue_groups=40 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/69 violations=0` |
| `loop` | `name=loop finished=1 cycles=4015 from_fetch=2943 retired=407 issue_groups=407 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/69 violations=0` |
| `merge` | `name=merge finished=1 cycles=1244 from_fetch=172 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/69 violations=0` |
| `missrun` | `name=missrun finished=1 cycles=1305 from_fetch=233 retired=28 issue_groups=28 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/69 violations=0` |
| `mload` | `name=mload finished=1 cycles=1295 from_fetch=223 retired=11 issue_groups=11 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/69 violations=0` |
| `mlp` | `name=mlp finished=1 cycles=1310 from_fetch=238 retired=21 issue_groups=21 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/69 violations=0` |
| `mwmiss` | `name=mwmiss finished=1 cycles=1690 from_fetch=618 retired=88 issue_groups=88 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/69 violations=0` |
| `narrowadd` | `name=narrowadd finished=1 cycles=1419 from_fetch=347 retired=21 issue_groups=21 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/69 violations=0` |
| `pgcross` | `name=pgcross finished=1 cycles=1355 from_fetch=283 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/69 violations=0` |
| `pguard` | `name=pguard finished=1 cycles=1255 from_fetch=183 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/69 violations=0` |
| `plog` | `name=plog finished=1 cycles=1244 from_fetch=172 retired=11 issue_groups=11 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/69 violations=0` |
| `pmovdiv` | `name=pmovdiv finished=1 cycles=1277 from_fetch=205 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=28/69 violations=0` |
| `predkill` | `name=predkill finished=1 cycles=2389 from_fetch=1317 retired=23 issue_groups=24 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/69 violations=0` |
| `predlane` | `name=predlane finished=1 cycles=1969 from_fetch=897 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/69 violations=0` |
| `predmerge` | `name=predmerge finished=1 cycles=1981 from_fetch=909 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/69 violations=0` |
| `predspill` | `name=predspill finished=1 cycles=2135 from_fetch=1063 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/69 violations=0` |
| `predswap` | `name=predswap finished=1 cycles=2359 from_fetch=1287 retired=46 issue_groups=46 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/69 violations=0` |
| `privwin` | `name=privwin finished=1 cycles=1331 from_fetch=259 retired=52 issue_groups=52 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/69 violations=0` |
| `provswap` | `name=provswap finished=1 cycles=3283 from_fetch=2211 retired=978 issue_groups=978 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=53/69 violations=0` |
| `retmiss` | `name=retmiss finished=1 cycles=1358 from_fetch=286 retired=19 issue_groups=19 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/69 violations=0` |
| `roconst` | `name=roconst finished=1 cycles=1251 from_fetch=179 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/69 violations=0` |
| `rogated` | `name=rogated finished=1 cycles=1271 from_fetch=199 retired=7 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/69 violations=0` |
| `rokill` | `name=rokill finished=1 cycles=1664 from_fetch=592 retired=41 issue_groups=4536 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/69 violations=0` |
| `rokilllane` | `name=rokilllane finished=1 cycles=2776 from_fetch=1704 retired=924 issue_groups=10674 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/69 violations=0` |
| `rolaunch` | `name=rolaunch finished=1 cycles=1249 from_fetch=177 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/69 violations=0` |
| `rolimit` | `name=rolimit finished=1 cycles=1251 from_fetch=179 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/69 violations=0` |
| `roload` | `name=roload finished=1 cycles=1288 from_fetch=216 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/69 violations=0` |
| `rope` | `name=rope finished=1 cycles=2020 from_fetch=948 retired=354 issue_groups=354 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/69 violations=0` |
| `ropediv` | `name=ropediv finished=1 cycles=2221 from_fetch=1149 retired=203 issue_groups=203 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/69 violations=0` |
| `sel` | `name=sel finished=1 cycles=1245 from_fetch=173 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/69 violations=0` |
| `sized` | `name=sized finished=1 cycles=2159 from_fetch=1087 retired=25 issue_groups=25 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/69 violations=0` |
| `slotform` | `name=slotform finished=1 cycles=1585 from_fetch=513 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/69 violations=0` |
| `spinwait` | `name=spinwait finished=1 cycles=3221 from_fetch=2149 retired=211 issue_groups=211 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/69 violations=0` |
| `spmbank` | `name=spmbank finished=1 cycles=1359 from_fetch=287 retired=13 issue_groups=13 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/69 violations=0` |
| `spmlast` | `name=spmlast finished=1 cycles=1377 from_fetch=305 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/69 violations=0` |
| `spmrmw` | `name=spmrmw finished=1 cycles=1329 from_fetch=257 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/69 violations=0` |
| `srd` | `name=srd finished=1 cycles=1238 from_fetch=166 retired=6 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/69 violations=0` |
| `stall` | `name=stall finished=1 cycles=1743 from_fetch=671 retired=116 issue_groups=116 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/69 violations=0` |
| `stream` | `name=stream finished=1 cycles=4339 from_fetch=3267 retired=1776 issue_groups=1776 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=53/69 violations=0` |
| `swap` | `name=swap finished=1 cycles=1999 from_fetch=927 retired=174 issue_groups=174 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=52/69 violations=0` |
| `transp4` | `name=transp4 finished=1 cycles=2425 from_fetch=1353 retired=976 issue_groups=976 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=44/69 violations=0` |
| `unal` | `name=unal finished=1 cycles=1294 from_fetch=222 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/69 violations=0` |
| `vadd` | `name=vadd finished=1 cycles=1351 from_fetch=279 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/69 violations=0` |
| `vadd4` | `name=vadd4 finished=1 cycles=1735 from_fetch=663 retired=68 issue_groups=68 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/69 violations=0` |
| `vadd6` | `name=vadd6 finished=1 cycles=1991 from_fetch=919 retired=102 issue_groups=102 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/69 violations=0` |
| `vaddslow` | `name=vaddslow finished=1 cycles=1726 from_fetch=654 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/69 violations=0` |
| `waypred` | `name=waypred finished=1 cycles=1414 from_fetch=342 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/69 violations=0` |

## Manifest of release/

```
ff4b4cc2c41c40520357958c18c29bd6d925206bd4ecb3078648665f58210845  release/kernels/addrhigh.by_instr.json.gz
0563b4ace46d563502560ed084133d7a7b4dfc92f974af43e85aa637fab8006e  release/kernels/addrhigh.by_unit.json.gz
d94c9a009f02ca6f392c6d501c6be7b681b126c61cebc15e9a616fbe8b24eaa3  release/kernels/addrhigh.ccvtrace
2c57b9b4866d13a2016284b31d801573211dc23eaf02d0370d9473500e50994d  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
17c75e8eabbe40ddf36adf0f8670f57c004f5625a5722c6b6adb99d5e0a20ab4  release/kernels/addrhigh.sv-hosted.log
9e88f9e354863ff25d1c9fac573df380c5111361413d660b18edca7a9b8ed30f  release/kernels/addrlimit.by_instr.json
97a665b534334cc20b066e75662fdb4eb10974bf3d358de1e13967b6b8ebb297  release/kernels/addrlimit.by_unit.json
f7789d1e01b53c6c3bc915517b287ddd0821a35fa424de5b39f9dc323a5ff8e4  release/kernels/addrlimit.ccvtrace
d831cc7d7d34568237ca08c6472c86874870ead49ea33fb7efd0c826aa609625  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
ab7ceac37d77aea3fd1ceea1fe90e9aa825a56b22625fb5d0b7661cc7e4f1f21  release/kernels/addrlimit.sv-hosted.log
d8b5af86daea16584c1fe066c9894c164b06a545a1d81ff4a55cc16a6af67023  release/kernels/addrneg.by_instr.json
810a37e8c21e6d5dbbf69bb7bd64b2b1f6b83d4b2d80f397b3ace86e709c27e2  release/kernels/addrneg.by_unit.json
1fe5ede3835c020ff0558e4033ac38e96b6afeb6565f156b882c983bb83836cc  release/kernels/addrneg.ccvtrace
14d3e263fb00a525a67a26c0e8255f5e37c17f7ada2704dd32c975bea9c0878c  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
df621e5fa3c1f157a0f1e3676c0f9dadb3186b1d2369c2c025a6fd0f1d5ab42f  release/kernels/addrneg.sv-hosted.log
176b3ac1c3a9330b7305017532ee33ecce4fddcc51a365ec6c2432b6df8160ae  release/kernels/atom.by_instr.json.gz
60b08f5508b98c1aac258372d448120aa52964117fa038734b7db6f06951a573  release/kernels/atom.by_unit.json.gz
18aee70168f15d4808b391669dde1d2ead5f2633cbedc98e461fce0261d243b7  release/kernels/atom.ccvtrace.gz
2cd09f69f89533f7f859ed7f2fd9ce203bc9338a3838ea56ec8e354b59d5c3b9  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
d906cde4e9e9be0cc60889793f745670d1e40a3499c1cc4b8bb6440dd536bf28  release/kernels/atom.sv-hosted.log
872fed1f9a2231f94d1eebdb7a436753d8397ac3ea8609b5d70f4ad32cc6b40a  release/kernels/atomf.by_instr.json.gz
9ba07ff679b9b8dbec23412e294bfd3a331d60d65f78d686b6e4415eb61317d9  release/kernels/atomf.by_unit.json.gz
26852260d582e700ba28fe924182aa87fb7f092467a6bf9302122192c82f65d3  release/kernels/atomf.ccvtrace.gz
b8dcca2bf5764a3a09a1f05883851cf9c1ade26aeb49a82f40718e78a27a5bfe  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
b355c07eb5999e28c9b053d738efc98b16181df49b80499e7f2fdb41103a566b  release/kernels/atomf.sv-hosted.log
931058685b6e06cfdfdbb72cdececf169507acbd6fd19dd443dae7d8760ad828  release/kernels/atomkill.by_instr.json.gz
d5145af91ab44855c52da0c44310b9b30a3962ec615c9efd9d994ac5e06bf3db  release/kernels/atomkill.by_unit.json.gz
b7055887637593ec2e3fc5c9e67219e7182bb27aa08cf16d68202ac84a82d886  release/kernels/atomkill.ccvtrace.gz
3bc24036be8666415b144c6031a7e630b3f1d4137cede3264ee0ffa589e2bd2c  release/kernels/atomkill.log
af49c708be9f10b75777674a665ac2bbc0e60939fc65ac2cb25ccddd030125e2  release/kernels/atomkill.oracle.jsonl
0feb6d19d82323838eedf6974d53133049c05df465daee505812366e58894afb  release/kernels/atomkill.sv-hosted.log
229d3126a4a121a035ebde5ce19a3d862696ec8900914fe6d93805ad9858680f  release/kernels/borrow.by_instr.json.gz
2ff245c05e75dabb1c520cea76a659b532818b9e44d93262bd137a5f4d906cb8  release/kernels/borrow.by_unit.json.gz
ae297fcf8fe430a3cc4ebd0cbf6b0678ad2f91b02597384dd979fd9238ce06ae  release/kernels/borrow.ccvtrace
de518b7897795e3719f5ff3922f029fbec97650d1e98686764b69423e61f913a  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
1348643b232c694432e7da1e0afa1e34e7edcfdab479d5f43f74d183afb5edeb  release/kernels/borrow.sv-hosted.log
3ebfa9c562e8822ad4f1acd5af536442b2adfb360a0a6bf3ab39e288e5aef14f  release/kernels/brs.by_instr.json.gz
3bbc522ee2635fe2ecb0c7defe34d04fac06a4aaa25ca98ef8193fbfdd1d90de  release/kernels/brs.by_unit.json.gz
09aa5b653e77e9c5b9ef8be058f05d051ccd2c7ff7297c7bc6584aee5f9861d4  release/kernels/brs.ccvtrace
61ab6c822607b82f866e9f154c5f6bc4386cee4cb6fa39e6d201baaa6c8fcdd9  release/kernels/brs.log
e3c1cb3379580cf1aae44e8ddc8e846ef6fd661a573cfe0a8d4444b18a14dc56  release/kernels/brs.oracle.jsonl
1b228539058088b3900c14c4cc85e60cc7aed9a35dff699f6050d8905c9d785e  release/kernels/brs.sv-hosted.log
277b06da2e4ddfdeef2f88737c4677e312f64b776895a4d02f5831ea81d3ea54  release/kernels/byp.by_instr.json.gz
df65e96219abcc83930295e2a32cd23c42c79b12cf8e2ed49ff5ce46b388d046  release/kernels/byp.by_unit.json.gz
6cf21331b0050dee69c0c3c0fb653761e59e7a817332c9fe4b147b20649886cb  release/kernels/byp.ccvtrace
e093b8fe8d635a2143ad4229167d36836c022c2599e65f1e6cdd72ec9a0e58b1  release/kernels/byp.log
5a03dfa4f3603fef49f1e3639e74e34152ca3ca5ef8e41eb959f8323040fa2d5  release/kernels/byp.oracle.jsonl
e57f3b7391301fa940d7e61f63b47318a3c9ba17c5edaa1a3efa6640860cb8df  release/kernels/byp.sv-hosted.log
f0a1ac5df6f63e8df9d7380efbd98346895680c2d1b4286dbec96e0396854ea1  release/kernels/callret.by_instr.json.gz
eab0659d6565e563085e89042595e9a6ccbd8af6bc484f907285acceec729c67  release/kernels/callret.by_unit.json.gz
b210c023a284abecc957a69cb3ada9051046f133d6f81fd0abdfa475fc48a255  release/kernels/callret.ccvtrace
344ba86e9df07da815b330a1a9bef0f34a5a70f7ee62119f1cec0d8469737a00  release/kernels/callret.log
9b1d1b50b527f732362f837250aa2f26dabf3e76e16a4794856ebd8f105635b8  release/kernels/callret.oracle.jsonl
7018c25d8a8ef8a2ac735f96fe5e0ef97f07d139839ae8f2d3dad3b65c53af0e  release/kernels/callret.sv-hosted.log
820945e119fa2b1e3cd5c00d55b6b7e3c37dfa26127c9ccc6314f665ca149170  release/kernels/cas.by_instr.json.gz
ff60ccc2056852d10a977b0dec08a7835120225814d0c737ea9138dac8e9edc2  release/kernels/cas.by_unit.json.gz
2382ac947b0068e82b4384a8aa9c4e1708770a2c75edff6b3c9c8b111899761c  release/kernels/cas.ccvtrace.gz
684d508004de930f2ba83cd6559f83f7174e358f0fe1cbcb333c1788bfa5b434  release/kernels/cas.log
0ab31a9443336fe5d08e1a5fa5fcba3bc279b19022f7c5007908d39d8ef39536  release/kernels/cas.oracle.jsonl
723791f73d37c40188bbe3978cf03384afae39e8cbcc2a4625a77ddae9e4a18f  release/kernels/cas.sv-hosted.log
a0455722e068c970727907406666ac2a77c7fa8df5991be11c8d470de37f19c4  release/kernels/chains.by_instr.json.gz
b7afe744a02e8db58ffd304b04542a816dbc4e7467ea4dbc021d6965eace9804  release/kernels/chains.by_unit.json.gz
2cd9ba98191e1a2eca8c93758dbfd73fcd96da8e0853d4b6f111c01dcc4f64e5  release/kernels/chains.ccvtrace
a6affdfbd1ce5958dcefbfb8972d453a27c8cc768b6d079636591897e61353f4  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
49ab5d25c07c391ba9a1212d9ce97ebb821189baf2928cd4451a61d92aeadf40  release/kernels/chains.sv-hosted.log
6b15eda6414d35387da64c1df1bf2c9b8bd3830311347305877a8e302be89336  release/kernels/coll.by_instr.json.gz
db3fd478e1be91fd666b4bd5f9e477214f7db4e6e47a8ed84422929517139642  release/kernels/coll.by_unit.json.gz
03ada74de2783920c68bde3fc7ce1caf5bff60eff467951d2a3b92f6ad3aa170  release/kernels/coll.ccvtrace
c48d9158f02ea54c8deab3ad58a236ac4e5f7454a38aec57ed30575a530d8967  release/kernels/coll.log
dd718d23c88df5dc7d92b055d8542865aa0e029118486af127312a8a578cfcbc  release/kernels/coll.oracle.jsonl
f23b1b59a905522e399c83ac2e0ed7d7b5abb77924f5285a8a751ed22fb0e7df  release/kernels/coll.sv-hosted.log
48d903a6127124a76a51f9ae8188f68ea4915d2cea92d923b1b93c3d86a75acf  release/kernels/contend.by_instr.json.gz
3e1013a04cc6f6b86d7619f351f5f85fc90249c233b05fa91e0f76829c390736  release/kernels/contend.by_unit.json.gz
41c4208d53d7e1cf3e66e080e47a728aad810a3b3b213a262e409c4e8554c52f  release/kernels/contend.ccvtrace.gz
efeec22f04e05d9b79b2d28fc66222bbf8d95266c33e181b2b1714d29dc1bfda  release/kernels/contend.log
81410367e25dd93c401a68821d4702de577abc38fc854e1dd6aea6b93b789e92  release/kernels/contend.oracle.jsonl
adf7ad20da4f6fc713611bc61e7b12eca6a18e158605d0613616a817d53d4b74  release/kernels/contend.sv-hosted.log
6157bdb8e965af878d6b9c45eb9d2bd06d30b8383496ab2c7ab847b7790dd5d7  release/kernels/div.by_instr.json.gz
427e3e57b6387313e370ff7143957a2fa969459ca68a31877652cb87e8f0162f  release/kernels/div.by_unit.json.gz
1f34aa0e1d8d734991a11b4146eaf5752ad7567558aa9f1433a94d0d88915cde  release/kernels/div.ccvtrace.gz
e4f96293f3f1f6faf699102e07c47b4ef94d6c081189bf5ac7a890cef534d060  release/kernels/div.log
71a567b85cf85622631490187563de9a5661099c78a590adff4ed0a0c3d24c16  release/kernels/div.oracle.jsonl
bc9765c2e18807eefb1a32fd4176a4026741d1dd0e3b84f666f38f2654cbfba6  release/kernels/div.sv-hosted.log
e0f6ddab9476823bc2da1a18951561d8555bd6982a4e98e75be68657fb311354  release/kernels/divchw.by_instr.json.gz
0757e15c3188273c94eca405cafe5d4d0e7f6ca748b32b83c7a05e82a67053d0  release/kernels/divchw.by_unit.json.gz
176ed4412bd50f792b4e13a10a198742512a5a0ec977259af30b022014b9efdb  release/kernels/divchw.ccvtrace
8448b2d757911f4dbab9c28c798b8f397ec1a46f062b7186708986ca05122b66  release/kernels/divchw.log
58a541797f7a2df0a1c7528ae6a3edec212db90c7d3eb20656806f38b5c10b3d  release/kernels/divchw.oracle.jsonl
694708ebc6e13d0611387e3caf2fddb50ca66ff556f695fc534e6e548d2dc16d  release/kernels/divchw.sv-hosted.log
750746e6cdfe66485c8627d7ec04cf056677d0dbe585546374d705d5c9dc6ebb  release/kernels/divtail.by_instr.json.gz
e57a687c831cec399f94ae70ffe82c1051da71c323b669c2e0fdb755dd5ba921  release/kernels/divtail.by_unit.json.gz
f0f2075bd7aec031a0d5cfc7705aa2193a1adbac9ce3b548818a62f92e1afbb2  release/kernels/divtail.ccvtrace.gz
5680c827ad7d7f6273b2eb249792e6e2183f7a903c6a3acac9b52256fc1a7286  release/kernels/divtail.log
75f11a75c9b3b336e446140af4579f05b46c363a76b7aab3ec88154a07ba097d  release/kernels/divtail.oracle.jsonl
6c171c3fabb473e73d59c7f4942afb0b21ce19e6a84f88b0d7649854ddc6eb4b  release/kernels/divtail.sv-hosted.log
1a3dae3fe2b9c9ab09374c4dd09f1999a5af7f9e27b3bded78d7c83912219b2d  release/kernels/divtail2.by_instr.json.gz
73de7fc88848fb2f1a76968a7445d610dcfeffe23571c8f1fd6d0889fc16f6c1  release/kernels/divtail2.by_unit.json.gz
6f114ad7a7019eec45f9246a1fcd277534746982e0c76a960031ff88ab092d21  release/kernels/divtail2.ccvtrace.gz
044ff5a2922a9ff718e8d7438748dcf60328e0fdb45f7872ea6a623e0aac4a24  release/kernels/divtail2.log
b2db6b05eb6cf4a0a7677e31d0c6c2952d5cab49d353f0bb1883fe0b2a20ed14  release/kernels/divtail2.oracle.jsonl
a48b4c0206d853e7f2441c768b79b94712fd975db56b2d7b0c4f17feba27e212  release/kernels/divtail2.sv-hosted.log
84ee209fc23ea1b553be2b246e4dbe59a40d97ad0365f9ac11a5633761440347  release/kernels/fence.by_instr.json
8c7cb87d4aa7ffe5fe8f1375d07a1a4dfd550cc63c493ffdc1756e9876267fb6  release/kernels/fence.by_unit.json.gz
2cbd68b3773e8f2e015441b26c45577c4c904ec6fa3cf664c9384609324cf329  release/kernels/fence.ccvtrace
a663e158e43caeb65b76acc58255dfc1a7d04ef2d7b5471aefc6de03f45c8dec  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
3e6e8c6d6926594689e7e09bc4f922f05a9dd2ad1bc15226b3f524af0d07f8de  release/kernels/fence.sv-hosted.log
08ded5179fbd433c2e492ebbb9290cf4af25bf855313cc4d14fa257f31d62459  release/kernels/gather.by_instr.json.gz
39a0bdd63f8351d6d0630ca7a4acf526e5d8b2a50ffe61424069d26524337963  release/kernels/gather.by_unit.json.gz
1c6605ed6faee91526a30ef4a3115a188df364251fd7f2e029cd96eee81d557b  release/kernels/gather.ccvtrace
4c44cc8db50337d3003f4c32e1dd81a71774bd7b946cafac7320031492bb4760  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
d8188109e26ff3416987976bfc67bf463f41bcb2d2437f5462abc9967d08c4ef  release/kernels/gather.sv-hosted.log
a592f8ac727c6a3daa94a0d8e84390a5c06b5d5e40eabde53ba2a2c9871ba403  release/kernels/hit.by_instr.json.gz
d125ba29289aed3d4e44e8f64d46eceb0162a1e9f32c91a5caf911f8b931d793  release/kernels/hit.by_unit.json.gz
e27bb0a8bb82fcf50f3a6dd50a58816b0ee313c9688f25bb37c1ea130991c3cb  release/kernels/hit.ccvtrace
94dca8f0737b8d49d7e0c3cb5bd6a2a8d9ee04c8fd06fcd574e0853256c66eb0  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
926ec57d397bfe57c17b3a85fdaf115705eed9e955cb3376b31e5531d0159ba2  release/kernels/hit.sv-hosted.log
9acacbeabf76db77cb290e8bd9ddf409ad3a94c1a4b23e0da49ef8ca69832d10  release/kernels/lanectx.by_instr.json.gz
374de7655a9884b017483a42bec1fe70680dfd2c48b661697df4ec111761844e  release/kernels/lanectx.by_unit.json.gz
50a87356f95bc9199b53242b99f0ca13432ac5ab25219ed1e2cd0015f17ba871  release/kernels/lanectx.ccvtrace
164d9ea925f30583cad59379a23776649f6202404710d17a7fa6b55722971742  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
8d4841f51588686038a260b4619bdf1a61383916d6b4a0a715a762f5022644cb  release/kernels/lanectx.sv-hosted.log
c5f0a751f05a15707630e2bdc9eecc9c2430cdfe03b487db6c62210dee1048c2  release/kernels/lanectx2.by_instr.json.gz
ae2b4d6c39cbd5f72e91ba41c4cdf8cb0d2318a57e6cf55ecc771a6e474986ae  release/kernels/lanectx2.by_unit.json.gz
3387698e3f51ffb41d71cd7042eaa395b68680fc8caf40aafd015be153203bc8  release/kernels/lanectx2.ccvtrace
cb7070c1f93b113f53e6ca3846ce7a9d2368f711f4e7717f6c376a716c89ca8c  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
cc829c23c2b8661da44e9f8f4278ed409c97e0a0c397c88525f454b3576e92bf  release/kernels/lanectx2.sv-hosted.log
b8bb8bedc1fe3d4c79ca8c8d78e3a663ff486e7b44e04ecd9de4c88dd0bd80e9  release/kernels/late.by_instr.json.gz
5f47a76ba5709f25adca5292cb3ca53078eb90cef93949dd77b70aa991fd5b41  release/kernels/late.by_unit.json.gz
16133eafcf5aeef49ab375b4bed844eda341739daf21a622344f1e5c230b8912  release/kernels/late.ccvtrace
712160230805c6c6855d9933c8c25653318600d256411786057acf6ecc1ac329  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
166a3191941bdc012c057ad1a86927b532505be2e81210b1da570116619bb0f4  release/kernels/late.sv-hosted.log
9f05c350e2165b903d804ae2e3e16897ca4fa33308af60b9652b5e379d536266  release/kernels/ldpar.by_instr.json.gz
00ef2913e8267b551b47f33290bfc8a63ac38f88319597ebc84af18147104a7e  release/kernels/ldpar.by_unit.json.gz
315f3d4a89ae64349a40b78b56d98aedfbc6b6b622409da8a2a3f0ddbf6779cb  release/kernels/ldpar.ccvtrace
9436600e546e4ba8de2a59619cb7c6f854b4fd8a821af4544fd7b80152d37873  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
3f4b896b3398ea478ebaa1437f1a47f17867f4a07242d868e52d4225607bcdb5  release/kernels/ldpar.sv-hosted.log
9a853f89c580b64823c9b53eff5d6af38539f65fc8cfeaee431de6a9e5a39bf4  release/kernels/lnorm1.by_instr.json.gz
2042a5b34700792de08261ebdc9d0fcd1aeb8c481000da6da2fe9381440fd09d  release/kernels/lnorm1.by_unit.json.gz
ef849d774e3754c37b0bafeb5c27ea707f57f42589c77bcd01e36b211e86927c  release/kernels/lnorm1.ccvtrace.gz
9251b8950fb958c7281d0e4c189ff9af8eaf2bafb74033d1d826a58bbf5b45d7  release/kernels/lnorm1.log
a8d85811af988a1b9fc00db1517300af3d93ec8e589e403d3b9113fa9e0ffc86  release/kernels/lnorm1.oracle.jsonl
25128a73899cf47376f56198249739980b610a1e70a202e55cf94b50ba19fbe4  release/kernels/lnorm1.sv-hosted.log
8998a52c6613857d8ce0393a6884985967fa994d48e4d435b47103b1690db77a  release/kernels/localsp.by_instr.json.gz
6b752cccdbf3b36310d68c44b3afd84ae013eef6fe383993cfb0726f102a9821  release/kernels/localsp.by_unit.json.gz
6e22e07def15305b02c51e42476b54bd42ef0db7357f5949f4cecd5ce7f55812  release/kernels/localsp.ccvtrace
2d330aba8d2603edb4dc3b562a71bc55b4a4b9ccd2c6a37aa7cf1720b4b881b4  release/kernels/localsp.log
55e3c9f36e7f7d38c0ddd38903aff4bb4509ae862015c592e6b937ea258042ca  release/kernels/localsp.oracle.jsonl
86b0c261438650b494cc6317845758715ed80c9969af9da865bebe7a2e6bb015  release/kernels/localsp.sv-hosted.log
84cfcce399d189a401e77ddbf8334075e6ee86c743973ce3c5b8e95518e39e67  release/kernels/loop.by_instr.json.gz
f2bd86df43344480b0d6845d8078b6a5b0aa1252741ae78e0c17494ec776508e  release/kernels/loop.by_unit.json.gz
61f46b330e46ed87cdc1f5b1fe05ad3dc80fa67afb30e7fc9174d9e14715bd4c  release/kernels/loop.ccvtrace.gz
6d734c17a4cee21461799791c775ef604c79793b35fc3d571d576cf86d539fae  release/kernels/loop.log
03ce5920c06c93e93516d8e53c3f7169f14e3593de204eacceffc0b8a3e32016  release/kernels/loop.oracle.jsonl
177c3f3cbcccb601192db07f13ef4698f634ae9f011e1f3c54c7930b00dc59cf  release/kernels/loop.sv-hosted.log
3a0ec86b9ed382895454f05d6ff9f8dd0a1c8d07b0520f4bb16104b2f9e69df9  release/kernels/merge.by_instr.json.gz
efbe7f9d9a727bebae7edec0a5428f0176e70cbb654711802711ab028e89ec4c  release/kernels/merge.by_unit.json.gz
fd342266444a1bdb45a5ef6b4f3f060b795d6d1aa9d4c248ac57f81c5f14ef77  release/kernels/merge.ccvtrace
ec86c3584151db536703c102c78effb0404e0f3d03444115d764adec34e09cd2  release/kernels/merge.log
f96d28815f8756b1f5a45ded53e6170883d2dfa10f9eef0d14b8050b1318164a  release/kernels/merge.oracle.jsonl
a85d6669552aba79fb33e16cf95b070d280f9e9559e207179e5f0ad4e3ba3b90  release/kernels/merge.sv-hosted.log
11a5067b84d42d3f68ee04c7c14b6772d325e9882d1dc46a40087e544717376a  release/kernels/missrun.by_instr.json.gz
a48e0a1957951987abb34bfd633309a13a314990f6f3f31057df12bfc8d6c78a  release/kernels/missrun.by_unit.json.gz
3876bc1131cfa4b05210c278936f9c549e2dd0212be6773df3ac620cb3d95b51  release/kernels/missrun.ccvtrace
19cf4880a7dd7b372403f79d87f7a233997a12104b5bcf8a2c025e15b1de1398  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
33e07c6afec79639924e8ef36cda7b429c5a1b3165add94184b61664bd4b4a13  release/kernels/missrun.sv-hosted.log
94adfd9e8a5258db08bcda81de40e1f302e2a40b5a6c221bad210161fbc0aeb8  release/kernels/mload.by_instr.json.gz
0ba25c62e2df22693e6cba3949bed3fb59883a48123c09dd3fe924c5bec5570d  release/kernels/mload.by_unit.json.gz
5a64458ae2ddc218f4cbfd9fa9d48d019c52e5d30219f05498b74c58b1507cee  release/kernels/mload.ccvtrace
73b6b0eeab63e9b955d41f98e892d1143f732d9a7ee51b71f4537d0e6e65f1c6  release/kernels/mload.log
8000e477b9a95dfb9f0af964e8346acb9d36f1358fd06ffc4ff7cf599d2b8868  release/kernels/mload.oracle.jsonl
9c3c11e4f71aaee35a2a15ceec1fe3cdbe43847a4b8ed75cd17a08bbcb765112  release/kernels/mload.sv-hosted.log
53bfe4ac1941623e2850e0d72d90a140fa73ebe99c0a829699dc3b4ce859fd82  release/kernels/mlp.by_instr.json.gz
c0df79a970712affa047b1e81b36c9aa3ed27f3a45e7d2ab4b6add41f6e26617  release/kernels/mlp.by_unit.json.gz
96db3ac3c085ff499bee3668b77f6737a1fbb6f9dbdf35cbb7a81aa08d0c61de  release/kernels/mlp.ccvtrace
3e261edf52298321aeb03bf10bd576bd50a8791e98593a8a6ad70de7f13c0abe  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
935b07ba70349a67a103f3ed80c454cc006d0de27fed56803546b78577bd9575  release/kernels/mlp.sv-hosted.log
15a2f5aad59756cd2530a57df3188d40265dec6455eb3fc2880ec9896ec7c878  release/kernels/mwmiss.by_instr.json.gz
36d9a3d79bcd50775ec25a36f72ced2ed2a6373ade058aa01ec9b6d9caeddcaa  release/kernels/mwmiss.by_unit.json.gz
fa018626530369bad506be826a3bf77b2961fcf814d57a7a12b1c05c3a399f32  release/kernels/mwmiss.ccvtrace.gz
814fb9da149a921825e27b0e3a33d86b57b2c453329eeb6af683088054204ee4  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
7e8875e349bd9cf81b83e8a4415072da5b744ebdaa3b58d9368aa82727d773cb  release/kernels/mwmiss.sv-hosted.log
4c649e1660891cf3c13ae0179024952ced77619c5e78a5aa310561ead382975c  release/kernels/narrowadd.by_instr.json.gz
1b8d9ddc9aaf96f91ef225c1bde55a198b1e0981930fe90dc900c8ba9f7cec0f  release/kernels/narrowadd.by_unit.json.gz
46425ba8db6cb0d01e85d5e02e50c5b77968e77a2c5b03b20947b920d0f58db2  release/kernels/narrowadd.ccvtrace
005be5e2beef165ba9f7c41d094d92825310c97c6b19aec8ffb4e8c702915267  release/kernels/narrowadd.log
40a2cf629853dd404bb06b4a07e35abde3d12efc13f26ffe28f923daf2994574  release/kernels/narrowadd.oracle.jsonl
8e91d8e981fd1d5238fa33bcd13e227fd44aedc9014e19e4cebebb5cb9201f1f  release/kernels/narrowadd.sv-hosted.log
508d8ebb23922e2158f0ef921146f3d77230521d0cc543e8994249f2fdc00fad  release/kernels/pgcross.by_instr.json.gz
f2e5fa73e78b6fb3596bb933438718348ca04cc783dff809c58fcc7db51f6f82  release/kernels/pgcross.by_unit.json.gz
73839bfb68e40fbadc3230c4fd4873db0c0168cc7b6321b41806111f966cbf3f  release/kernels/pgcross.ccvtrace
e74eb96709216d495090184154f4c87c0ae01943a732ef05c8f0e7f9eb565bc7  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
53373529220a7e1bdaf9366192182501e965adadec1e78ac055538f85c0637ea  release/kernels/pgcross.sv-hosted.log
2f39ceab2ab75a8fe3d9f0f8731fbd5e3741a3a26bf7c87702d23decb5c32220  release/kernels/pguard.by_instr.json.gz
32f0b5437e58ebe4083e5bbdc78a534906d46322c2f847398d8a7c6e8d9373e8  release/kernels/pguard.by_unit.json.gz
8de83a136e8061c834e7e6c54b5357388009de4a719e8107c76de8bf75e4b0a7  release/kernels/pguard.ccvtrace
12c126ae06c3d8d3b8f7afc55edf14f74e4ddbe17ffc8658690baff314dc3555  release/kernels/pguard.log
690e56f1cb8d97cbf67124b7dff3ad0a90cb8981814cd1709cf0cd0e035b3bd9  release/kernels/pguard.oracle.jsonl
0c89baf93de714bd75e997643f7137188182f2db77a37522bb7fb9d141453398  release/kernels/pguard.sv-hosted.log
80a1c4f2cd24e4c91a3c7275ed13b6637b5e71fc9cae4ef61421a72e2f8699c4  release/kernels/plog.by_instr.json.gz
4796816695271919677e0e3bb9a8f6724cbf4f8eee4f6dc66e735b5d773fbad4  release/kernels/plog.by_unit.json.gz
551f1d11f678fdfe402a7ef1f357624fa6cefc8b33b9b1a996868de18830d370  release/kernels/plog.ccvtrace
ebe39aa29c7156087b2bfa2df33fe4192e740304b95b08451eac665df194b819  release/kernels/plog.log
0c99915e2da60f4670da00504a6371d7d17701d4431e733a3ff8fa98a2030d6a  release/kernels/plog.oracle.jsonl
eed3a3eaa6d397e463f4e0fed8cf7a9d03b7e0ac50f3951f613d39ed76967e7c  release/kernels/plog.sv-hosted.log
b36a31e98050e59286275729ad7905e67f411f37c4346fbacb8610594ac8a4d9  release/kernels/pmovdiv.by_instr.json.gz
2fdbbf127b810a69fe00ddabb25afb740c72dc887ec6fff82da9d414b3e26d49  release/kernels/pmovdiv.by_unit.json.gz
ba4dbacb31c6f18ea252c0329e4f28c44adec65f4d69385a64411230693f6897  release/kernels/pmovdiv.ccvtrace
bdb13e85282cc1b0aa8c40a3e23f22fee7042de9b6b1878de0ee79c30080b8c5  release/kernels/pmovdiv.log
7bc646cff6166a51bdce03d7c1b7209e871f0a91d743083a9b910a80bcd0b33f  release/kernels/pmovdiv.oracle.jsonl
2e88893276ac21d3abc91eeef79fbd79d8b6592702fdf5c739f8f211f8087dcb  release/kernels/pmovdiv.sv-hosted.log
47e135bab271830e9afc72bfbd7fcec47eecfcbf2228676d38a1650acecb696d  release/kernels/predkill.by_instr.json.gz
5f21d11b2d1aa5ff8034bb6581cf1c4e72a3ecc4c7e15419d95459263416a8be  release/kernels/predkill.by_unit.json.gz
585f0831087fe1bf1b1950c5229ae138e5d8075a13783f8250198e1866159677  release/kernels/predkill.ccvtrace
f3c17d71e95fb6a6eca5e4502a8f337cb0682e91936b1a838ba4ab7d005882ac  release/kernels/predkill.log
c7e0520a05c39e38fa15182cb9dce2cb4e69fa6f6ddc5114c55ecf481bfc8afb  release/kernels/predkill.oracle.jsonl
770c4d5186426a394ab1cfe7aeac7c6481d44e5d49b54effdd3e50c16cb1cd5a  release/kernels/predkill.sv-hosted.log
9cfaa3b63d4a7914cdf630366e1d82792011f635f252269895d95bdbdfecf6b3  release/kernels/predlane.by_instr.json.gz
e8dbe84920db2b016edec0f386485a2c433aac56aaf6d75998be33cf2cceec0c  release/kernels/predlane.by_unit.json.gz
bf82ab7c0a12865cbdaa6816bc4a1311ea7b6ce67744a7724f0a9d3f7f7059bc  release/kernels/predlane.ccvtrace
cd697f347411723e5aaad946a619119ee1f8383d1d0e1a082e90cfeef790eccb  release/kernels/predlane.log
c45f4177b9e84fc8a6e36b13534a0c7636eb30a3f8531847100ce5e23bf404b1  release/kernels/predlane.oracle.jsonl
754d05866d4a4e507e81b3b4b509a1e545da94fc4be9f758987c89e12f918dda  release/kernels/predlane.sv-hosted.log
e3ba103c27fb6377aa32d6eea9c42bfb57693fda189b4e59bc80ff46ba0913f6  release/kernels/predmerge.by_instr.json.gz
113ed3ba3dcacd9e1da28cdca339626b1c30da8aa3a5e2df9e55502ba4f69a3f  release/kernels/predmerge.by_unit.json.gz
0c2a7771d45b20898b4f7172d9b06546a07deba02e8029f90c53a20c8ac143a8  release/kernels/predmerge.ccvtrace
b8050d85ee93cf0f84e45672962c63e590223e45a043aa9512a6fb6a61995cae  release/kernels/predmerge.log
6c737c49434bcd08e3e0814c8b1dbf15c586ae74f7929ba3148ddcee2c62c845  release/kernels/predmerge.oracle.jsonl
2989b690839519df3be46dd537c41e7f69fb4a973031410675f94c7bcdc03a04  release/kernels/predmerge.sv-hosted.log
45e751e40adba3224ea37c16d2205ec3b11449774cd542e33e5d4d8e0206998d  release/kernels/predspill.by_instr.json.gz
0f8d087c15f9441bab90a761eea8ad55c06e57c716969560f37da27314bc7220  release/kernels/predspill.by_unit.json.gz
4de5e05b6e7aa8e9ceeb6f68adbb5ce4f38f2d0de2f09a81bba0e4a5aaf1217a  release/kernels/predspill.ccvtrace
2a3c31c624142fce5f758e089b1b7ea5428f251a67cf206f826885ccbf94cc92  release/kernels/predspill.log
b7c84c6478117ffa0f06da0e6ad1e4628e2683426a7911080810e78e06a5242e  release/kernels/predspill.oracle.jsonl
7d9a1070fdbe37c4a96b9a2761ee637253f18db08ee0b921be02ed95bad0c112  release/kernels/predspill.sv-hosted.log
e4ecde0a06aad2f8a125c1692ff09194d7164f8cf6bf4581de9a8a7ac6e38ae5  release/kernels/predswap.by_instr.json.gz
01fc143a39ef3f23543399f14fc8096eda64c58dbf0392366def33d4ed3b3645  release/kernels/predswap.by_unit.json.gz
75e965f712715860f1fac50219525b567d2bb97a5db9a3141eea8b9a29b9374f  release/kernels/predswap.ccvtrace.gz
9900537eb3cc85165428cd91f92b9f62c9d9309c1674466e0a339cd19e8e7e86  release/kernels/predswap.log
a6d4f7ed517553816d889c7c9eeb6bcfd1f6c973fbf682ecb69f3c2de619f7bb  release/kernels/predswap.oracle.jsonl
55eb5e4f78eb3f3f7b13d68ba93e446d8eb11dc6cb2448df3b3434a0707c46d7  release/kernels/predswap.sv-hosted.log
335ad3d5a7756f08603d8ed932652a4b4444b5c35362813b40ce5457856757c0  release/kernels/privwin.by_instr.json.gz
76e144361f403e173a9cb611941efd9a5335cb6bb8af4520047d23f7c3b80d34  release/kernels/privwin.by_unit.json.gz
65fbc65fc09110763903f7d31ad4a9332678c670f7a9091c053d6acc924f55e1  release/kernels/privwin.ccvtrace.gz
320690110705966d9fcc75059fa75078ff98b98bc7b0664269cb5c89e98e727d  release/kernels/privwin.log
861f686fc4480363472908d679d8815e8c957d768e7ab32c826930527b0fb7a8  release/kernels/privwin.oracle.jsonl
d1bd7a08c6e837afa885a45a5e82178d8b245647390e3d3b96baffc57add0d8d  release/kernels/privwin.sv-hosted.log
78738a25dc1324c699c88fa541be3ae5bbd7cd7e62b03ed61f2ba6f8f392c646  release/kernels/provswap.by_instr.json.gz
0b89d09ef04e0ece9fde9b17abc2ef991f3530504f7cf43f406d1c317c5b381c  release/kernels/provswap.by_unit.json.gz
41ffe7e7edbdf61142dddf932d5aed05f12d79b8aeb7efa0ec14bcf36ed04117  release/kernels/provswap.ccvtrace.gz
8c739875b17e85e80ea63c43b7e67b62aefdaac87dfc57cd04fbe4aa536e7ba7  release/kernels/provswap.log
c9c32a793d54cc7401477f582487f7e8b345b2669a75337b8d6327120d98e5dc  release/kernels/provswap.oracle.jsonl
b6d9a3d6971c1e2ef7de119f5bf8a10a53b54beaa0167d3ee98af31f59782326  release/kernels/provswap.sv-hosted.log
5449a01e3faf1ee8ca020504ec98461154608b507893b18228171281dc95092f  release/kernels/retmiss.by_instr.json.gz
856c76c2894d274c4c8538b9bf4580ef4e8ab25b970f623231b8468b0e5d989e  release/kernels/retmiss.by_unit.json.gz
ff791cb91b0471658fab652c743bf1f02a45d50b2fbb9f63e0a494e49325565c  release/kernels/retmiss.ccvtrace
f8e13a3c01ae74f6ccd222d31874f124b8b22b317d5863166f03f7bf1ef00651  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
e8001287cca1a9213f13b10b0a2d930707d50e1868127e155320b18873814243  release/kernels/retmiss.sv-hosted.log
6ccc39fb727c6665f42b1ec309a7644385382b4cfac222a28e33b21b53a67766  release/kernels/roconst.by_instr.json
2aafba96f5c86db94967c0d398d1c420456520a3e8b8f8ffa81ec0eb6f3c7ad5  release/kernels/roconst.by_unit.json
4b2ce3d030c5aa336c8d1d3b5d463751ce2372595607f0a42bb24aa147ee82c4  release/kernels/roconst.ccvtrace
7063da9d2fa33426a309670193c93b7b8d5b78012af578dbb78d04d7e0246e9f  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
baf0efc9c73d3933fa86947de5a71eb68a2988fb3489b930980c0665bec6f436  release/kernels/roconst.sv-hosted.log
f4531c6a72407ffff36d9892895199247e17c1ff6e3e687f8d93c6dd388d84f5  release/kernels/rogated.by_instr.json
05bad440bfbfaa28ac1e561def517d378d21e4d7a96c578d06267f39663f3034  release/kernels/rogated.by_unit.json.gz
b8f6f9ae37c465b030cbe0e1752ac87ad1e9afb42e9409890deeb055634874f2  release/kernels/rogated.ccvtrace
cf582e23b5b7230b2039c4e6b116fe4897e5fbfa881817ce755156bbe174ee08  release/kernels/rogated.log
7cd02bd4cceec5a044d6b4d6a80df1e68ed0ae71b0b2a953143636d5b809ea6c  release/kernels/rogated.oracle.jsonl
7be50b725088d3d6aa265bc10a2293acd5507487d8f121b9f10597ec0ab721cf  release/kernels/rogated.sv-hosted.log
e0dbe4a514ee8d8b37ece21863e1880733dbd31e7f2dd7b669d0f6c2e3ab5052  release/kernels/rokill.by_instr.json.gz
c611ce678f598586076005c566b740035e562c3bb52b82f9b9c276ae9542aa7b  release/kernels/rokill.by_unit.json.gz
c8b36d2613a8e0b7c7d877e0523ae5ecc51efee961f691eaeb898884cad5373c  release/kernels/rokill.ccvtrace
2b0228276b92c0f1219fbef302ec8a0a12e7fdcba847ee3ff7627080afff3bd9  release/kernels/rokill.log
94efcef96af469a512d346ce61623980fe86383188eaebd55120f716db596f14  release/kernels/rokill.oracle.jsonl
05e1ae7266189bad613285cafff01333520317b523382537e7bf048cd0d3de22  release/kernels/rokill.sv-hosted.log
f70fa861cadd0b55b35d4bddfb92d2734e45c3e3084e8951749bc1d71b9cd616  release/kernels/rokilllane.by_instr.json.gz
3fb0704a94a8c071bfbb497b889d47363c39d9eec74a88093c9bbc895649e9f4  release/kernels/rokilllane.by_unit.json.gz
43643a5065a8e1ff811221595bdd49970b30d11f130b6cd4cf2910d33c131c95  release/kernels/rokilllane.ccvtrace.gz
8780c4844775d42a7be95b36572eb5a926c70fcc0b81a66d5a9f14ad0930bad3  release/kernels/rokilllane.log
f5ca6e666eff2f44894df74a291b43b3c0e7be0a63a47d795fdefd7b22016f45  release/kernels/rokilllane.oracle.jsonl
0022508476c0a6024c75a6d8ecdf8ff141383b13df193399d8cfa688c143a150  release/kernels/rokilllane.sv-hosted.log
f50a48dcf930daef6915705eda0b3985d5ebb9cfdfe8624bac8106fc6cba6605  release/kernels/rolaunch.by_instr.json
94568d8da609bbfef8cf653550ec2669946531b243c396335ba5b62088030322  release/kernels/rolaunch.by_unit.json
ad5af903f71ff15310cf2648bfe94bcfcf84d6e54d742e3a5e0bfabe4b228be1  release/kernels/rolaunch.ccvtrace
c6c80f39d1485bdcba90007215d9273099661423cca337add6729d6aad71403d  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
d8246c064b8dc8319741da643824a5539c42e5d5f37e986aacbe1032238c489e  release/kernels/rolaunch.sv-hosted.log
6ccc39fb727c6665f42b1ec309a7644385382b4cfac222a28e33b21b53a67766  release/kernels/rolimit.by_instr.json
292ab4c29956bd6cc092e51ca9e88c7ceceddbe458aadf707c6a0b1c0ac35a5d  release/kernels/rolimit.by_unit.json
a55715ef9e8660b6ee2624c715f48f0d5ce26e3370137cca02c4b8f70e5f1b28  release/kernels/rolimit.ccvtrace
ac0039152a573c516126884c0d26d7a52260473df96f28ac9a3455412554399c  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
3bef0d155d9ca3ca382b2b11dcf7b938a5948abd899aec0107039114daaa9223  release/kernels/rolimit.sv-hosted.log
7f87aa19d9baf44954dfa6542a34d1578d07b822d47d5f5241cb6c1803e4ece2  release/kernels/roload.by_instr.json.gz
62ba6734ca35ddd6e251aed28b7e9a908554425b0f584e559fbe8e2cfeeff7f5  release/kernels/roload.by_unit.json.gz
c6639300ef79862e759701971c234e67cf53875add8f21e9dafdfd02c50b9c5d  release/kernels/roload.ccvtrace
44d196321bf658d0e2784d3baa91bf56040b5715dbef2af21f4edebca0bd3f8e  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
756cde2fcc8b6112cdccc9bd5a22cba3bf1c88509d01fc3759bf4f8352ea85f7  release/kernels/roload.sv-hosted.log
17887183300895d27d02d149c115d5cd1a71bce90b3d9eb71557d9a186e0b19b  release/kernels/rope.by_instr.json.gz
68a58af6f058f9b6c2b8dc705cf95aa7c0b042c6c45252422db39a0fafd7aee9  release/kernels/rope.by_unit.json.gz
6bef64da610347e189e4edf70ad515edbc6448c3f082025bd0414d7b6c1851c5  release/kernels/rope.ccvtrace.gz
9f5ad7d0fd5aad9f075f8f0eaeca5991ca502039db699be143dcb66b0be2bf4a  release/kernels/rope.log
d55f9efae392dc8877c102c01c0810e7654b666b6ede386328108164c6cf88f3  release/kernels/rope.oracle.jsonl
49f3f1cb611e9717a5f4aa557bb77764056092aede54b66643d9eda1239b661d  release/kernels/rope.sv-hosted.log
a2e4d5883cc6cdb3506d815463e56ba2e0b776007f34fa4927758ebe709f915c  release/kernels/ropediv.by_instr.json.gz
f4745afaa8dfea3c1851a9b04411700f197c76ebb34c85d4adad494150e42f4a  release/kernels/ropediv.by_unit.json.gz
dd7a2c55eaecea609d23dc037c4bfa2cb91bb09f0f1818f0884509bc8e571997  release/kernels/ropediv.ccvtrace.gz
22f1b2d306a8f1f1886be7820c585670756d137deb9b8d1f25ebe8b7025fc785  release/kernels/ropediv.log
10c0ec6ec18b7b44638c790033109198c079d07c1537bf193353ccedd00a920f  release/kernels/ropediv.oracle.jsonl
8db1dfeb195e4f418525eee32cddc69f691b02631dc89da5d234c0d5d6b54266  release/kernels/ropediv.sv-hosted.log
d0c73cfe68c52b08e7618158e2b70ef6c347127bc8b3d201f3b4481959a8c085  release/kernels/sel.by_instr.json.gz
c4be131ca82a4ddcdd278b85220f8ec53932c107f3d0df64219c43af1f8599cb  release/kernels/sel.by_unit.json.gz
28a2c68e19e7686e7f1d30477eef947367d6a0a84b5261b400f8590b382d3671  release/kernels/sel.ccvtrace
ff8c01ac439a2a2e5cd4306c1c1af694881f3e240db579ba12f0cb76f837acd8  release/kernels/sel.log
87f6a81e8afa004c8039bf2f61c90176fcf29ab29bb17ac44aa016a5cc8438fe  release/kernels/sel.oracle.jsonl
13c571c3826cefc5fa2550f72c95ccb71e1fdf3ae71a63527e3f64275cde34d2  release/kernels/sel.sv-hosted.log
3e2e22156f1566241accc73fb1a44930b1097546e145d1a4737d049818e8ea90  release/kernels/sized.by_instr.json.gz
9d211129b2a1de64d417ab1e56deaa73bd6ed3bb78fd0974f77b03fbf938a38a  release/kernels/sized.by_unit.json.gz
ef844861e8834e0a8e9dc0e31e2ed84e6e17d8f774b236ec89e5fa7a5765bbeb  release/kernels/sized.ccvtrace
4036e16e9810e4a3c8a8bcde1a04542590be53df454eba1d2ad660b4a8040d50  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
7c6e9ee9bd90d18fd3693c71f7272852c2de14920901b91e5b3daddf39b691ab  release/kernels/sized.sv-hosted.log
dbdb2d77df8d74e4dd91b6495d24233110770a94ac5704edec62749dd439097f  release/kernels/slotform.by_instr.json.gz
3fb69ad34e31e9b2afdb8c9e14d9f1c3a5b0be1132e710c1bcaefdca32bfddeb  release/kernels/slotform.by_unit.json.gz
502a255e8e339c56e882f9d48b4e6cef2d27b9c1768ab18fe835206132b954c9  release/kernels/slotform.ccvtrace
d33f18c09eef21f91dbc166b5ebe8e558dfa8d70d28a6a91e9dcd6d5b18e4e6e  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
4a986bf2a94b41f71b36a249d9610b711d4f75a87949e30cf07f5d7ca2c211cc  release/kernels/slotform.sv-hosted.log
5d1afb35c33d8b88f329b2983fc30809f009a1cdf5eaa7c029834aea7d1c08ab  release/kernels/spinwait.by_instr.json.gz
7c15f13201e6d3d43df6c981c6586e3db65a14ef1027a3fff40cae3de959c8db  release/kernels/spinwait.by_unit.json.gz
e2d3469cd1985fa18030e49bec9a97b00d7d62536b4ebbb72504cd884ee33a32  release/kernels/spinwait.ccvtrace.gz
c61e7c88167e42b3682b5cae5026db94dfc68dca4f3956d1e061e80de59db87e  release/kernels/spinwait.log
868920637236c878b33779bd450439466fc3626996a3164573dc11d437d5c709  release/kernels/spinwait.oracle.jsonl
78ff2ce89bb95dae291e7fad9508cfd57290fef9e55641e72f476cba89e49ce2  release/kernels/spinwait.sv-hosted.log
971d46558f3e9fe2dfa8b2722b4f07c60c073cba440ac819243098338422742a  release/kernels/spmbank.by_instr.json.gz
6de7d5d773eb9ecf71f1f18816b1167b9e6757ab9cc11df8fd6e0ef60898389d  release/kernels/spmbank.by_unit.json.gz
23e52d353bd28e613abe6923bda6ac0c91b2ef0b3c713170fbee92d08d5a373a  release/kernels/spmbank.ccvtrace
570d9c028f5c090519689730e1e0428d2c2207321be7ca28b62456e7241a479b  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
3561c42bfb7b6acd5ac6214a129b618343c7e5e5a1baf5fdb9f5fe46ef4ed8d4  release/kernels/spmbank.sv-hosted.log
a4fca76f64988ede458f9d9382a054b6e61a5dbb5d55967c7284279e76c71a00  release/kernels/spmlast.by_instr.json.gz
8cfabe85b3607b784414b63c907d05669a43cedc5fa1966037121a9e0c93ce88  release/kernels/spmlast.by_unit.json.gz
60e962bda2ccb9ceb87857a14ebe9933db61449cfb4f4f65e6bb5f6df2abc39c  release/kernels/spmlast.ccvtrace
3b74960b66c6ce074678c7357c30e363e210012edd4aba7cb3defa9a102caae1  release/kernels/spmlast.log
058bd26df96d7abac4295d031ab57caba454dd288a7dc17e70f3a95259914bff  release/kernels/spmlast.oracle.jsonl
8ac28ed21c9caf50c99040cac1374e2771a97a7cce940c3cd07ba0ce7188dc01  release/kernels/spmlast.sv-hosted.log
7ebedcab2e6b0a8abe3a28a7ce1a066792da6f1948fbb0c90af76f5c09ea2159  release/kernels/spmrmw.by_instr.json.gz
2bf5ff6bf2b3b10046130b12d1ab47c20e8462d2a115055cbfdffefe5da28c77  release/kernels/spmrmw.by_unit.json.gz
a6a3626528963d9d3d713c8a2125f16dc5a779aba6ba81ff112e4b29173bfef2  release/kernels/spmrmw.ccvtrace
cabf40dcae326a69ed524d735faf8f35cfb9f769564180c223cbdf504cf0e95d  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
41fdbdd89af95aff54689cad23579ef6fd367f739836dbd58d516a959cccb07f  release/kernels/spmrmw.sv-hosted.log
71e94333523169838e78c9b26aa32918da3460b0afc200a94d59cbaa743bd846  release/kernels/srd.by_instr.json.gz
cf58d1b748d1b44fce146ea9e0316750054f57601fa068d0e11f908d495d2d82  release/kernels/srd.by_unit.json.gz
620ee981ac0228e794fa5467dab4f6a174bc927b66a0182e026b52891efad258  release/kernels/srd.ccvtrace
867d32d6ddb40e8f428296bf9ea6bfb6ec8c486c859217ec0bfe6fd49149db17  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
867f7f4c9bbe8a7f00ee8c45e8c33feaecfefc0982eec4918509c90f7876e8de  release/kernels/srd.sv-hosted.log
5d885c8c69587cb5d12a28bac476805d9c709be27357dacaa65f84ff7badc42f  release/kernels/stall.by_instr.json.gz
82c1e33212cbbffb1c9d017a0841c970ba52385201848288a3aa2aa9a6de207a  release/kernels/stall.by_unit.json.gz
6ee3ae16cf168b8df0b0d09c7cdbf5a6cb9021a130e6953feb41e560d8a75a74  release/kernels/stall.ccvtrace.gz
5f178c23c80ca7abd1e817ca676a3ae674ba62761ccf734fd9028e47745b06d2  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
dfe0aeaeb6e53afe5c2d1c4223ce0fc460c1dc27c0ad82309eb715f76450c2fc  release/kernels/stall.sv-hosted.log
43fded268aa0dc12654a817ced959189c7cdcf173da8b6c1b8953bb6e237381b  release/kernels/stream.by_instr.json.gz
0824b38f902a0002c69db36e74cde1ef936f7ff5acf1de94a3d2e0794151ceeb  release/kernels/stream.by_unit.json.gz
415eef849cedf03a9e2eb4105551680efa1bbdcbe626f2f63eabc6fadd2806cf  release/kernels/stream.ccvtrace.gz
0089e3dc6f8a6fabf2710e8832dc4f53332464f279e481abe5cc077c100124ca  release/kernels/stream.log
889029a6efd1eb4fe5ba22a085974ff59107044c44255cc3de5c186597612098  release/kernels/stream.oracle.jsonl
ab0c6c932379b541337eb7dcbe82805fad7fd5d5f2dff8410ccca5f035908922  release/kernels/stream.sv-hosted.log
f3b64dc6ae57f583fcd1bda59f954793a914368c75e4c6ed084cbe11bbab4600  release/kernels/swap.by_instr.json.gz
d29e2216bcbb20d1e74e4342612cdc12e53b43a121d5a13c09e4e2d835f00d9b  release/kernels/swap.by_unit.json.gz
8acb18fe862da198d80d2c7d61d346e3b0db92903860899155d6180aa1f50e3f  release/kernels/swap.ccvtrace.gz
34883df0459d1916ac901a3d385bd2af639748e5a156d2b23b05255723110f68  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
242127c9b47aa790be471f19d8b0c01a1e8f1936c7e3b2f4af1f794b2d7770a5  release/kernels/swap.sv-hosted.log
9c81295a916a031be5b936267343754454faa0f6e5aa2559e8bb2428f866fbb1  release/kernels/transp4.by_instr.json.gz
3f5e1d60078a1b07b359acff4682230782691b32f099cdca5799605edc6c9f7c  release/kernels/transp4.by_unit.json.gz
a7af899b40319da1ac8dfa2d8c35bea6cd22a6a8c695aec341526d98b844a395  release/kernels/transp4.ccvtrace.gz
c5c03803e89b3f6fd8353e50254c3575a35dd7507629e551a7b5c4954ca5b9ff  release/kernels/transp4.log
06396ace3ac19677fd39c700e408606e5bdbacb24997d663bbe8872e63dd74fc  release/kernels/transp4.oracle.jsonl
d532d2d658b1010a91bde553c5beb69654bf1d6033541005f6534c971f5aa9c6  release/kernels/transp4.sv-hosted.log
07b39366aa560dd9d68e0059e2073126fc5e29e384fa8436495603cccc1971cf  release/kernels/unal.by_instr.json.gz
940016db2d6874e6d908b78021f03195ee52ab1c9fb9689a434d0e4e2bfd7442  release/kernels/unal.by_unit.json.gz
0dd9e90070b0120510272dbbeb8078ce967113a2958f4c6f528deba67c72ebcf  release/kernels/unal.ccvtrace
d4acdf2f3a6a4fcde9ab21e8756b7e8cf2e81115ed18d060347900f37e4d9137  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
add3fbd274871b3d512d04f0c3f5c66a4ae9cb59724ad365812bced852e5638a  release/kernels/unal.sv-hosted.log
be218bf18657df2fde8514b56864da75f4c9fcdc65a5169f259f0d4383e2ff47  release/kernels/vadd.by_instr.json.gz
9786d62946318b01eafda7d217d218cec50453da0f763d58378fa033f640ea4a  release/kernels/vadd.by_unit.json.gz
b8509e9d4db0a8099bab9dff1728267d01b043b32c31954d30ed436823413038  release/kernels/vadd.ccvtrace
7ed6fa97edffd02bff829d76244dc4c4d9e8f6c2163206dcf96c9712fd975843  release/kernels/vadd.log
0276b6d0611a4bbcdc004ab3987214aea138245bc7217504147331689a9c0880  release/kernels/vadd.oracle.jsonl
c82a7bcdc01222e8fc2d5f06d087d3f1d9d015f17d78f5c025d7ee3e3c637313  release/kernels/vadd.sv-hosted.log
a4c8264a648cc35cd6afc163bccefec28d72dd2c7b6fb025e23b2601b71f62f8  release/kernels/vadd4.by_instr.json.gz
d05f8a23764cb3a08dd28fe8cc48f99f6a4c9ff3c4f8f27acaad2e89ef1e854d  release/kernels/vadd4.by_unit.json.gz
0657784db6212964ed776525d93829bbf92a46fbfaa924e01d295a8d533b77f9  release/kernels/vadd4.ccvtrace.gz
4e6ab0d48231e5e835c59a9aeae2d439864796f2be6f0ea6b60cdcbfa307c2ec  release/kernels/vadd4.log
225aa18fc9f38aa9ad615aa11de254337d59fa705877553d873062c68366e0db  release/kernels/vadd4.oracle.jsonl
b5e02cd245296b807332b54c0c998fe3a859fbc92d58560cca0ae6cbd0b3b6dd  release/kernels/vadd4.sv-hosted.log
596bef5ad1915008ec2cc33c392727936e9d452f73dfc5c0bb516b89f6da4b86  release/kernels/vadd6.by_instr.json.gz
c167629bb38247145b8521b7333f98be3c40cad511d44bae1cd271cad6b6a59a  release/kernels/vadd6.by_unit.json.gz
6404b500adebaec5817b4da39238a4fbbfbeb82e33e03f2a62a9efcaa783d3d0  release/kernels/vadd6.ccvtrace.gz
05638d29d4673882a4bcf20022c684889f65f3e4cb3ede6ba68109f0b746a436  release/kernels/vadd6.log
10335385a8b6359c5e8310565561a4a5febfe318ef4ea0a6e537be2d372c54f4  release/kernels/vadd6.oracle.jsonl
21252de9a36f2985777f157f038bab3d6a1c0a037efc0c1f66ba6d8ba0611833  release/kernels/vadd6.sv-hosted.log
5f60211b6b672480ff73da7728601ca31982f458d0349dd112fe7d374ca29d7a  release/kernels/vaddslow.by_instr.json.gz
c7fbec7a19ce23e1ed01903722643287b2ff8313e92fbcbc3487bebbd712310a  release/kernels/vaddslow.by_unit.json.gz
fe950caec41c39a50bea999e66a21a109c16bb494d3d1d74b40e91ffd7ac00fd  release/kernels/vaddslow.ccvtrace
b2c815b22a195647abff34168d35e91460c41d8f300f0907ded79addaf165057  release/kernels/vaddslow.log
e9e6218e8b8450e9f9ff6b39d659c994a1e51c527a0c5bd10d18b5658ae0e344  release/kernels/vaddslow.oracle.jsonl
de158ffb6a8a3c06cb6c538f972e4bd0e12833e726cac838f85896c95dfe0996  release/kernels/vaddslow.sv-hosted.log
ef548c969a067f3befbf5989ea3f0a109c08c98f158bc365f24e8295b17547a3  release/kernels/waypred.by_instr.json.gz
0ba37cca12965072c146829addbfc6751dee7a960dd72a3fd701956c9195c331  release/kernels/waypred.by_unit.json.gz
1206263a366bd5ab193adaed1c088ddbd1859cc2285402d0818ecfb1e020540c  release/kernels/waypred.ccvtrace
3544c5430a8e5ad64a604554b4ce95d9c08c51ea79365587495773095f642984  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
948c82bbd88f7df1614d6c543f0ac6b12bc9240f34acbf4c39fc4286183800e1  release/kernels/waypred.sv-hosted.log
946d497fecfba02953c26709139616ca552f1d4f4893924603182b8652eeaa2d  release/verify.log
4050f057667a3e2c4572a6cc7f92881e0a95b7f2818478efece36a53f6d37beb  release/wiring.txt
```
