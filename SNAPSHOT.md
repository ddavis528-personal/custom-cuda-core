# Snapshot snapshot-2026-12-15-fe58036

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-b38c7f66-le34d0` at `fe58036b0dcdeaa7ab6cecfaa4e46dbb5cd1ff69`, and this branch is rebuilt from source by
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
| Source | `ccr-b38c7f66-le34d0` @ `fe58036b0dcdeaa7ab6cecfaa4e46dbb5cd1ff69` |
| Built | 2026-12-15 (UTC) |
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
7dba2fc0b2478fc354449816dbcec682d620841ac393088cb95b7da7f7fa9c7c  release/kernels/addrhigh.by_instr.json.gz
368559375db02f46132d550b0104882644fea41bfbb5854e37df5a37bcfa9066  release/kernels/addrhigh.by_unit.json.gz
d94c9a009f02ca6f392c6d501c6be7b681b126c61cebc15e9a616fbe8b24eaa3  release/kernels/addrhigh.ccvtrace
2c57b9b4866d13a2016284b31d801573211dc23eaf02d0370d9473500e50994d  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
e9f63fe42d2b20fd934e266f3b6e22fb1963eca8a2b338e51762d8a109464e44  release/kernels/addrhigh.sv-hosted.log
9e88f9e354863ff25d1c9fac573df380c5111361413d660b18edca7a9b8ed30f  release/kernels/addrlimit.by_instr.json
97a665b534334cc20b066e75662fdb4eb10974bf3d358de1e13967b6b8ebb297  release/kernels/addrlimit.by_unit.json
f7789d1e01b53c6c3bc915517b287ddd0821a35fa424de5b39f9dc323a5ff8e4  release/kernels/addrlimit.ccvtrace
d831cc7d7d34568237ca08c6472c86874870ead49ea33fb7efd0c826aa609625  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
9186af87530b3d7a0975d12e8431647444f5313498965c0fa601b5fa0fb61507  release/kernels/addrlimit.sv-hosted.log
d8b5af86daea16584c1fe066c9894c164b06a545a1d81ff4a55cc16a6af67023  release/kernels/addrneg.by_instr.json
810a37e8c21e6d5dbbf69bb7bd64b2b1f6b83d4b2d80f397b3ace86e709c27e2  release/kernels/addrneg.by_unit.json
1fe5ede3835c020ff0558e4033ac38e96b6afeb6565f156b882c983bb83836cc  release/kernels/addrneg.ccvtrace
14d3e263fb00a525a67a26c0e8255f5e37c17f7ada2704dd32c975bea9c0878c  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
a2339585ed170746299e17e58d72aa02997c32f42e67d2159a4cd5efde9c5634  release/kernels/addrneg.sv-hosted.log
94688e7424302c9517897b01091bcf062c9d810be4f72ac326e82963b79a53e0  release/kernels/atom.by_instr.json.gz
3686928cd685ffdeea2fdb39fa9c535053c5247caca23a24fcde80b3238768ae  release/kernels/atom.by_unit.json.gz
5ccac9d0e83cfade415aab56246ec993defd086738e8c0216baa7f3cdcd8fdc4  release/kernels/atom.ccvtrace.gz
2cd09f69f89533f7f859ed7f2fd9ce203bc9338a3838ea56ec8e354b59d5c3b9  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
1fae0b9292155eb9f311366449fbf7857b5b7eb18a7eccca20e7df1d4e1aa85d  release/kernels/atom.sv-hosted.log
065573b1f06705b48d80dce0853e37efe894334fd032f32b800540eae6b936b9  release/kernels/atomf.by_instr.json.gz
dcb1091b1faadba1e3653419ca2f54dbee4584c01beddb44ee527d3f6721f503  release/kernels/atomf.by_unit.json.gz
547d03d03725249bbc5a02a22a6c3208695e96f7c166f65f774e9921aa010397  release/kernels/atomf.ccvtrace.gz
b8dcca2bf5764a3a09a1f05883851cf9c1ade26aeb49a82f40718e78a27a5bfe  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
4b3b608431d5d6e943c0831d812a5499627467eea44e6c69dc82ea0f15ed8bd8  release/kernels/atomf.sv-hosted.log
cb4d87b31fff9bee184320d950e50bc3974d217883f52280c8b25860012b64c5  release/kernels/atomkill.by_instr.json.gz
72eaf59ebbe499750157937ff20c4058f6b06a310e56bbaf1d18942b8574746f  release/kernels/atomkill.by_unit.json.gz
e8effae5df30111d811a7a7ac3f1cc41aca397adf0c52c560025057ae6cacc8e  release/kernels/atomkill.ccvtrace.gz
3bc24036be8666415b144c6031a7e630b3f1d4137cede3264ee0ffa589e2bd2c  release/kernels/atomkill.log
af49c708be9f10b75777674a665ac2bbc0e60939fc65ac2cb25ccddd030125e2  release/kernels/atomkill.oracle.jsonl
a2455dade722315546f639b30e2bc525dc12fd2418e3026ce949eb45f379d6e6  release/kernels/atomkill.sv-hosted.log
a275e8a65824f6afcbcbb866445116692943845aeb1646504dc7923d3cc14477  release/kernels/borrow.by_instr.json.gz
eb7c8d26b19349551abcfd5375f59f3cf75c2f2101ccec2e5a354e50b93669c4  release/kernels/borrow.by_unit.json.gz
ae297fcf8fe430a3cc4ebd0cbf6b0678ad2f91b02597384dd979fd9238ce06ae  release/kernels/borrow.ccvtrace
de518b7897795e3719f5ff3922f029fbec97650d1e98686764b69423e61f913a  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
04c84f241e3441be3fd68947dc3efce8e7c9ece8e33889f0b1f6a497f3ae6b08  release/kernels/borrow.sv-hosted.log
d46bdcca38f606de9b0bc41bc85711517f2c905d0016bbbf287e51655fb66919  release/kernels/brs.by_instr.json.gz
95700ae2e9a4a53c9e851c13007b371183bc23a53b4483c98c5b98ab3dd30d5c  release/kernels/brs.by_unit.json.gz
09aa5b653e77e9c5b9ef8be058f05d051ccd2c7ff7297c7bc6584aee5f9861d4  release/kernels/brs.ccvtrace
61ab6c822607b82f866e9f154c5f6bc4386cee4cb6fa39e6d201baaa6c8fcdd9  release/kernels/brs.log
e3c1cb3379580cf1aae44e8ddc8e846ef6fd661a573cfe0a8d4444b18a14dc56  release/kernels/brs.oracle.jsonl
a1457f7e7d98b140a64590ddbfe79dd40c5e759469117249a665c6848505a180  release/kernels/brs.sv-hosted.log
eafc58d1c13cfdb48f368f37292a1f69f987c16b71853954bf37a3312802cb72  release/kernels/byp.by_instr.json.gz
98ba70b3fc612c514e72e8333614b72f2247d11e47c19eac89dd2d96b1fc814a  release/kernels/byp.by_unit.json.gz
6cf21331b0050dee69c0c3c0fb653761e59e7a817332c9fe4b147b20649886cb  release/kernels/byp.ccvtrace
e093b8fe8d635a2143ad4229167d36836c022c2599e65f1e6cdd72ec9a0e58b1  release/kernels/byp.log
5a03dfa4f3603fef49f1e3639e74e34152ca3ca5ef8e41eb959f8323040fa2d5  release/kernels/byp.oracle.jsonl
ffdb93f157863a4efe892e89987cec2a1a4ea1c9973b3984d3375913534446f1  release/kernels/byp.sv-hosted.log
efca723994017255beeff8626812f8754a1af7f137ea1828293f2ae1333aa294  release/kernels/callret.by_instr.json.gz
287b22414a23bc81920d7f7b768797af8ab7a1806ea1682695ec36f262b2bf2e  release/kernels/callret.by_unit.json.gz
b210c023a284abecc957a69cb3ada9051046f133d6f81fd0abdfa475fc48a255  release/kernels/callret.ccvtrace
344ba86e9df07da815b330a1a9bef0f34a5a70f7ee62119f1cec0d8469737a00  release/kernels/callret.log
9b1d1b50b527f732362f837250aa2f26dabf3e76e16a4794856ebd8f105635b8  release/kernels/callret.oracle.jsonl
98001e9655da9172ad909a83a2d411b902cb167e9f90e2729bd7ec1c3d9cee4c  release/kernels/callret.sv-hosted.log
3414291229fb3d9a278e354447294b48a522a332495c05fd2fd93b95a91d2999  release/kernels/cas.by_instr.json.gz
8420f155dd7c4648bf813994f7929dee66fb431c0b55e1033e3aa404ec1a28a4  release/kernels/cas.by_unit.json.gz
50b6d86c002d98b11aeab11fde685468a85cb90752d2f701be31473930588f01  release/kernels/cas.ccvtrace.gz
684d508004de930f2ba83cd6559f83f7174e358f0fe1cbcb333c1788bfa5b434  release/kernels/cas.log
0ab31a9443336fe5d08e1a5fa5fcba3bc279b19022f7c5007908d39d8ef39536  release/kernels/cas.oracle.jsonl
8d2418523f7edc351c8242bbfdb0acd944ddef86494458fd875b3632f55feba4  release/kernels/cas.sv-hosted.log
6d534ae120a6764c01584beaa183179ad916ad30cbda41637bc61a660ca56556  release/kernels/chains.by_instr.json.gz
cdf9cb3288758d948a77d5d74167b7d34b3a24b00648d28929f7df104e450416  release/kernels/chains.by_unit.json.gz
2cd9ba98191e1a2eca8c93758dbfd73fcd96da8e0853d4b6f111c01dcc4f64e5  release/kernels/chains.ccvtrace
a6affdfbd1ce5958dcefbfb8972d453a27c8cc768b6d079636591897e61353f4  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
958d418386c0c38cf3f49d45cc54c095ad992975e5d30dc3a35c68ac18693ceb  release/kernels/chains.sv-hosted.log
d48a2a8f917d7ae3e172c63d3edd0f7755a6a784bd26e09e75a3f3800e18321b  release/kernels/coll.by_instr.json.gz
edf509cb203885b703a35b1de0952a2c02b28368e4de17b4f3ed72a5dd7cce7c  release/kernels/coll.by_unit.json.gz
03ada74de2783920c68bde3fc7ce1caf5bff60eff467951d2a3b92f6ad3aa170  release/kernels/coll.ccvtrace
c48d9158f02ea54c8deab3ad58a236ac4e5f7454a38aec57ed30575a530d8967  release/kernels/coll.log
dd718d23c88df5dc7d92b055d8542865aa0e029118486af127312a8a578cfcbc  release/kernels/coll.oracle.jsonl
39fa44e61963ce4ddf3018273b243588ed9ed991951aca2b2bccb4ccd4f41ba5  release/kernels/coll.sv-hosted.log
641f3302e4dae39c9868a11d4a059764df9f42cda1b80fc9cc82f55edfd33d84  release/kernels/contend.by_instr.json.gz
8508066436f0f8460f71c38edcb2db9b6c3452193809458a712801aa281df0d3  release/kernels/contend.by_unit.json.gz
40769ab293629474a94e059ac804cb0d448cd1bcfffae11404e8f9502411c9c4  release/kernels/contend.ccvtrace.gz
efeec22f04e05d9b79b2d28fc66222bbf8d95266c33e181b2b1714d29dc1bfda  release/kernels/contend.log
81410367e25dd93c401a68821d4702de577abc38fc854e1dd6aea6b93b789e92  release/kernels/contend.oracle.jsonl
74d9be9819ef62f83bf21d8b09768f84e923a2384866c9ed1e7257daabea07fe  release/kernels/contend.sv-hosted.log
dc3a29e6d5485be13d322169401a81f5c02ee78e3f2c6c23e99f87a56f1b08da  release/kernels/div.by_instr.json.gz
1cf9ea0993fa21df0a158b95f0cbe41dc2a47e8552741452ad14bd8b2ed48243  release/kernels/div.by_unit.json.gz
7046be26ae8f513ebb09c57ebadeea410834b13201c10933162bdbab02e05a67  release/kernels/div.ccvtrace.gz
e4f96293f3f1f6faf699102e07c47b4ef94d6c081189bf5ac7a890cef534d060  release/kernels/div.log
71a567b85cf85622631490187563de9a5661099c78a590adff4ed0a0c3d24c16  release/kernels/div.oracle.jsonl
11b7b8b3df683f461e0eaa57d2e4a82552219c05aacae0998edf5469f59f44ac  release/kernels/div.sv-hosted.log
3237cc14ab3845714406a9ad49f5d790707ecd8724cfa682ce179695dbc25b9b  release/kernels/divchw.by_instr.json.gz
920df71ef94c88a4a9ee4007973a037d267c048fa5b930492e8262fb0829456a  release/kernels/divchw.by_unit.json.gz
176ed4412bd50f792b4e13a10a198742512a5a0ec977259af30b022014b9efdb  release/kernels/divchw.ccvtrace
8448b2d757911f4dbab9c28c798b8f397ec1a46f062b7186708986ca05122b66  release/kernels/divchw.log
58a541797f7a2df0a1c7528ae6a3edec212db90c7d3eb20656806f38b5c10b3d  release/kernels/divchw.oracle.jsonl
0180fc0e41edc32029b5e3a41a8ef7f4587418934c950d1042b79fc668a7e6e0  release/kernels/divchw.sv-hosted.log
ff0d21ba5e2f7b1830a4efd4d71c6b4521ebfe017710dbc850ecba259c0d899f  release/kernels/divtail.by_instr.json.gz
ad2660b643cf5b2990f2f7b9a16983cd7bcc882a698899517ecc86e816f1777a  release/kernels/divtail.by_unit.json.gz
863336f1a54ab8b0c426b9f09de19128ce98576af60046ba321dd7e286b0eeec  release/kernels/divtail.ccvtrace.gz
5680c827ad7d7f6273b2eb249792e6e2183f7a903c6a3acac9b52256fc1a7286  release/kernels/divtail.log
75f11a75c9b3b336e446140af4579f05b46c363a76b7aab3ec88154a07ba097d  release/kernels/divtail.oracle.jsonl
0acbb59f4e9363c243d6bab571502fc814e8a1a4c5a53cac49c7786b05c3fdb3  release/kernels/divtail.sv-hosted.log
a103e12feb76ccfae42664488db8cc79d22e84ef5755b132339d100ed9658cc7  release/kernels/divtail2.by_instr.json.gz
946d045a9ec14180c5afcfea829cd279a6cd5d534ed72227fa20730bf020dfe1  release/kernels/divtail2.by_unit.json.gz
7237ab90229ba278cfa41a7f1880e13a6f49509964889517719e4e4bc1f7e93b  release/kernels/divtail2.ccvtrace.gz
044ff5a2922a9ff718e8d7438748dcf60328e0fdb45f7872ea6a623e0aac4a24  release/kernels/divtail2.log
b2db6b05eb6cf4a0a7677e31d0c6c2952d5cab49d353f0bb1883fe0b2a20ed14  release/kernels/divtail2.oracle.jsonl
9aa8a2fe0250356c5f2869938ba6deb07ea96aabb14757f40940a1561c26ec86  release/kernels/divtail2.sv-hosted.log
84ee209fc23ea1b553be2b246e4dbe59a40d97ad0365f9ac11a5633761440347  release/kernels/fence.by_instr.json
b96eab4f4db2a378df381a319fce40e1f27404bf8c41c2cd838039cdb607cf1c  release/kernels/fence.by_unit.json.gz
2cbd68b3773e8f2e015441b26c45577c4c904ec6fa3cf664c9384609324cf329  release/kernels/fence.ccvtrace
a663e158e43caeb65b76acc58255dfc1a7d04ef2d7b5471aefc6de03f45c8dec  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
bfdd1c339b5f658987ca151bcfe19a24fc923a37cd0320ed03a6993d00acad59  release/kernels/fence.sv-hosted.log
5240525107c39b1c9bbb295f6387079647ebe340f165b3fe989cf13f274145ab  release/kernels/gather.by_instr.json.gz
e7c131fc6cbb39f98cccff3fe109fa2dff783a407cdecc4186822852b0d74610  release/kernels/gather.by_unit.json.gz
1c6605ed6faee91526a30ef4a3115a188df364251fd7f2e029cd96eee81d557b  release/kernels/gather.ccvtrace
4c44cc8db50337d3003f4c32e1dd81a71774bd7b946cafac7320031492bb4760  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
07faceea4fb52f1b3078e3971838f3dd07cb56ac24aedd7ee36dc2fe0b8473e9  release/kernels/gather.sv-hosted.log
5d683092677788e4f372ea2d293225fc01035b4b10327ea6545cdb1d5197fedc  release/kernels/hit.by_instr.json.gz
6d7f86ee0f7725b1d82be967f261d632cced53ca0e821c0cf47b4e421d4edae0  release/kernels/hit.by_unit.json.gz
e27bb0a8bb82fcf50f3a6dd50a58816b0ee313c9688f25bb37c1ea130991c3cb  release/kernels/hit.ccvtrace
94dca8f0737b8d49d7e0c3cb5bd6a2a8d9ee04c8fd06fcd574e0853256c66eb0  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
5746bb273b5f7108ae473ecf988356ac5ad14ddd73cbd8c4af05f535396f6c29  release/kernels/hit.sv-hosted.log
d32c274fad53da6a9b906c5783c564a0ae1d4acbc47359f31924e61176629309  release/kernels/lanectx.by_instr.json.gz
19bcc950e13bec63111c080003834a6285b21118fc5de3d494c86dc865adc985  release/kernels/lanectx.by_unit.json.gz
50a87356f95bc9199b53242b99f0ca13432ac5ab25219ed1e2cd0015f17ba871  release/kernels/lanectx.ccvtrace
164d9ea925f30583cad59379a23776649f6202404710d17a7fa6b55722971742  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
20c5cb847bedc614e78b5ad0573a13c8b03ae360082ed5907b51bda4b9dc225f  release/kernels/lanectx.sv-hosted.log
761a79985261a5752b7db1f95490efde9462074f247bf208d1b2261e847527ac  release/kernels/lanectx2.by_instr.json.gz
55493eddb19c39e466e634a9b15c623099b1250ccd66cee81d0fb4954c9ef9c0  release/kernels/lanectx2.by_unit.json.gz
3387698e3f51ffb41d71cd7042eaa395b68680fc8caf40aafd015be153203bc8  release/kernels/lanectx2.ccvtrace
cb7070c1f93b113f53e6ca3846ce7a9d2368f711f4e7717f6c376a716c89ca8c  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
bae8e60d4cc7e49ee4bace4b74f85f9b6a77685acd581fb154f497c36d920f3d  release/kernels/lanectx2.sv-hosted.log
c7ed9beb6ce55e2a5e7cc97af9d3bddd0f3698d90ad5d67538fa5de544667c64  release/kernels/late.by_instr.json.gz
ce961fd3f8b433f7b47a4be1d33e747f8c72639240f9a996f0609ba37e245df1  release/kernels/late.by_unit.json.gz
16133eafcf5aeef49ab375b4bed844eda341739daf21a622344f1e5c230b8912  release/kernels/late.ccvtrace
712160230805c6c6855d9933c8c25653318600d256411786057acf6ecc1ac329  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
8998d486942671b85b279550f381715770c5801f330a003c3ee6087e825c48ea  release/kernels/late.sv-hosted.log
26ce0c0d96b2eacbc154db160521d1fc9f5f4301ce533fb9f341eac5be1e581a  release/kernels/ldpar.by_instr.json.gz
9b29e4c1eea6fe60e49ff43d2ff9b7f9d513247f3b3a3baba1ef92274efe9c84  release/kernels/ldpar.by_unit.json.gz
315f3d4a89ae64349a40b78b56d98aedfbc6b6b622409da8a2a3f0ddbf6779cb  release/kernels/ldpar.ccvtrace
9436600e546e4ba8de2a59619cb7c6f854b4fd8a821af4544fd7b80152d37873  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
18a62191be42b17cde7edc1e0b045321a8e39853c9381d9f4fa52976e1b0d62c  release/kernels/ldpar.sv-hosted.log
4ed0e7dc1ffb5861a963c719cc8724cee6dc4edcd4d33c2e426510b08678c61f  release/kernels/lnorm1.by_instr.json.gz
ed90a5f423dfffdc22b888cb7b6ecec18aaf31ea97ea490e751329119b0f4150  release/kernels/lnorm1.by_unit.json.gz
8cd92d8d1549ecbaaa621bfa4d9e2233cf1b431c51f2dd81f6dc8c6ceb2d217e  release/kernels/lnorm1.ccvtrace.gz
9251b8950fb958c7281d0e4c189ff9af8eaf2bafb74033d1d826a58bbf5b45d7  release/kernels/lnorm1.log
a8d85811af988a1b9fc00db1517300af3d93ec8e589e403d3b9113fa9e0ffc86  release/kernels/lnorm1.oracle.jsonl
29747ad056c6ad46cd40cf916d491f48a441ad86060de27a3827b2eb40fe54be  release/kernels/lnorm1.sv-hosted.log
80b548edba3fd9269b87c29a1919a70d135f0ce963b841de83edb3b6e1a18d42  release/kernels/localsp.by_instr.json.gz
874e6e23d6be1b2b1bbd1ec5122fb862c6fe48e17d8726695a6057e36dfe037f  release/kernels/localsp.by_unit.json.gz
6e22e07def15305b02c51e42476b54bd42ef0db7357f5949f4cecd5ce7f55812  release/kernels/localsp.ccvtrace
2d330aba8d2603edb4dc3b562a71bc55b4a4b9ccd2c6a37aa7cf1720b4b881b4  release/kernels/localsp.log
55e3c9f36e7f7d38c0ddd38903aff4bb4509ae862015c592e6b937ea258042ca  release/kernels/localsp.oracle.jsonl
660963ee9286e296da7c50e464f4cbf5fda36ebf15d616b6303f1aabd9503e98  release/kernels/localsp.sv-hosted.log
bd9e6bce5fef88b03b3bc962224719a986e94b2d86a482ddc3e11cf3a77aa968  release/kernels/loop.by_instr.json.gz
c5ca7df0d915f55a8b1e6192087b767d30adb5c5fcef47e461b857759d6d4d03  release/kernels/loop.by_unit.json.gz
02e527b3b74e128bf37400cd5c5d9e78fce6e974b4898c6014a1dc3c2622c55a  release/kernels/loop.ccvtrace.gz
6d734c17a4cee21461799791c775ef604c79793b35fc3d571d576cf86d539fae  release/kernels/loop.log
03ce5920c06c93e93516d8e53c3f7169f14e3593de204eacceffc0b8a3e32016  release/kernels/loop.oracle.jsonl
ba0697b9edbf33de59038792c787e0dcc5c72be380c38c1b2014243ab97b9e99  release/kernels/loop.sv-hosted.log
308d7e51577134445f5b81c6cea4620acb15a5c7ac498b83f4729fefaf35d541  release/kernels/merge.by_instr.json.gz
973539936d1f0973478aa46d80e41bd7b1941c4e1189fddd610afc5b40bca3e9  release/kernels/merge.by_unit.json.gz
fd342266444a1bdb45a5ef6b4f3f060b795d6d1aa9d4c248ac57f81c5f14ef77  release/kernels/merge.ccvtrace
ec86c3584151db536703c102c78effb0404e0f3d03444115d764adec34e09cd2  release/kernels/merge.log
f96d28815f8756b1f5a45ded53e6170883d2dfa10f9eef0d14b8050b1318164a  release/kernels/merge.oracle.jsonl
4d20c9e25d126f25ed8f8e0127dec39d7983b574bdfdf3dd9dc0b1a4207819e5  release/kernels/merge.sv-hosted.log
1def8be5dd83feac9435cebb7b868299e2088e5b6eb23106964dfe8f3f5d5f02  release/kernels/missrun.by_instr.json.gz
99035e7ab4d777eb573c2a200fc895cbb10aec7f94518fd16e12958fdf0db80e  release/kernels/missrun.by_unit.json.gz
3876bc1131cfa4b05210c278936f9c549e2dd0212be6773df3ac620cb3d95b51  release/kernels/missrun.ccvtrace
19cf4880a7dd7b372403f79d87f7a233997a12104b5bcf8a2c025e15b1de1398  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
ec5c6a558e0f3c427203299856e52281fe68b530b526e183df2b9ff5ef4c5a3d  release/kernels/missrun.sv-hosted.log
fc1ec75468fe67bc561f11f1e443e3be5b9d709c880ecba82d66a9a7443ee355  release/kernels/mload.by_instr.json.gz
44442193d5c5b311f1cbd106a525ce9cc2ca9e3ef3975af226c579e967b956a7  release/kernels/mload.by_unit.json.gz
5a64458ae2ddc218f4cbfd9fa9d48d019c52e5d30219f05498b74c58b1507cee  release/kernels/mload.ccvtrace
73b6b0eeab63e9b955d41f98e892d1143f732d9a7ee51b71f4537d0e6e65f1c6  release/kernels/mload.log
8000e477b9a95dfb9f0af964e8346acb9d36f1358fd06ffc4ff7cf599d2b8868  release/kernels/mload.oracle.jsonl
2d71ecc1247958c99e99764bdcaa0c68cb8f94fe3ce20c733ec17989eff03567  release/kernels/mload.sv-hosted.log
630dc55e36633e32edf2b908cf741408a21d931be9139e34b915f84ed3b4b38f  release/kernels/mlp.by_instr.json.gz
27308a46b7b2fd9b739082b2825be2f3d81e2124b353b63dd8b4f2c890ca0958  release/kernels/mlp.by_unit.json.gz
96db3ac3c085ff499bee3668b77f6737a1fbb6f9dbdf35cbb7a81aa08d0c61de  release/kernels/mlp.ccvtrace
3e261edf52298321aeb03bf10bd576bd50a8791e98593a8a6ad70de7f13c0abe  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
c977302adaf6cf9fb6efaa86f0e33a1c20a501a8c76fc9f1c69f4f639ef1a831  release/kernels/mlp.sv-hosted.log
189e334779fe87c9ebe0347f8894530821738e55f519e7b55ada302fc88ce9ae  release/kernels/mwmiss.by_instr.json.gz
4cfad4ed163866d5253bde1bf2035c5746e6d5363b420dd4abdb6e5b3a6ccf58  release/kernels/mwmiss.by_unit.json.gz
b319dc36c5398ce4348fcb9a09d284c7c0e73275cd043fa2ecc9b99b25b2a014  release/kernels/mwmiss.ccvtrace.gz
814fb9da149a921825e27b0e3a33d86b57b2c453329eeb6af683088054204ee4  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
346e802bf35f37a9872c92b7811dc50175f2c925a5a45fdeb0462b16f89dadc5  release/kernels/mwmiss.sv-hosted.log
cf466f9a7f45b1acd46619d4b9527c5cb276b9717f44458a45248ac22d40cb2b  release/kernels/narrowadd.by_instr.json.gz
a5bde633706b2231dadb07f7a7f555af92c2106a580b5802dbe68b858636c677  release/kernels/narrowadd.by_unit.json.gz
46425ba8db6cb0d01e85d5e02e50c5b77968e77a2c5b03b20947b920d0f58db2  release/kernels/narrowadd.ccvtrace
005be5e2beef165ba9f7c41d094d92825310c97c6b19aec8ffb4e8c702915267  release/kernels/narrowadd.log
40a2cf629853dd404bb06b4a07e35abde3d12efc13f26ffe28f923daf2994574  release/kernels/narrowadd.oracle.jsonl
ca835f13337711f2973aa937b28acaa5ba84e04ba392eba5291f949e57f269e3  release/kernels/narrowadd.sv-hosted.log
d5c2af10463ac0d5e58ab8836307f56bb4ccd589fe2ba2eaa40aa9f62e331848  release/kernels/pgcross.by_instr.json.gz
24ea5ea4415b80edb53fa434e3d89ffa54a06e242063970f690796276967a514  release/kernels/pgcross.by_unit.json.gz
73839bfb68e40fbadc3230c4fd4873db0c0168cc7b6321b41806111f966cbf3f  release/kernels/pgcross.ccvtrace
e74eb96709216d495090184154f4c87c0ae01943a732ef05c8f0e7f9eb565bc7  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
55e17fa01dce3a4571cee5245b0bc46b524421639013145b8d9ac96bf9c469fa  release/kernels/pgcross.sv-hosted.log
b4983d62b508a7fa1640e5512606cbcc79a143385fc954002c9f6fc34c1017ea  release/kernels/pguard.by_instr.json.gz
402b84a1f7b0287a0c99132c29733591933eaa67e857871769d29e4034de8633  release/kernels/pguard.by_unit.json.gz
8de83a136e8061c834e7e6c54b5357388009de4a719e8107c76de8bf75e4b0a7  release/kernels/pguard.ccvtrace
12c126ae06c3d8d3b8f7afc55edf14f74e4ddbe17ffc8658690baff314dc3555  release/kernels/pguard.log
690e56f1cb8d97cbf67124b7dff3ad0a90cb8981814cd1709cf0cd0e035b3bd9  release/kernels/pguard.oracle.jsonl
ffdf1856e887a3f9e6654dce54073c8963d08c72221ad6aace8840f29e66321e  release/kernels/pguard.sv-hosted.log
a3cc1bc451a0367d4f37f4faab27b4ed394184c2b408e978c10de8d4c74920a0  release/kernels/plog.by_instr.json.gz
2f81bfce8a14f1169c58e5f51f7d5b60a3091ca7f7083b8193fec03946e9f601  release/kernels/plog.by_unit.json.gz
551f1d11f678fdfe402a7ef1f357624fa6cefc8b33b9b1a996868de18830d370  release/kernels/plog.ccvtrace
ebe39aa29c7156087b2bfa2df33fe4192e740304b95b08451eac665df194b819  release/kernels/plog.log
0c99915e2da60f4670da00504a6371d7d17701d4431e733a3ff8fa98a2030d6a  release/kernels/plog.oracle.jsonl
77acdea75ac70585bba910e2c8fbe8b78b30b2fd9791e91c08192800c8ca48b9  release/kernels/plog.sv-hosted.log
a7a8ebd304af6919b30a21efcd8a842e7dc0a9d82f96c98020b865c7df8a0d7d  release/kernels/pmovdiv.by_instr.json.gz
40acbb5e428d5f3aed5152ef3f019ecd2dafc3dc5ef224b9fd144dd7f7760104  release/kernels/pmovdiv.by_unit.json.gz
ba4dbacb31c6f18ea252c0329e4f28c44adec65f4d69385a64411230693f6897  release/kernels/pmovdiv.ccvtrace
bdb13e85282cc1b0aa8c40a3e23f22fee7042de9b6b1878de0ee79c30080b8c5  release/kernels/pmovdiv.log
7bc646cff6166a51bdce03d7c1b7209e871f0a91d743083a9b910a80bcd0b33f  release/kernels/pmovdiv.oracle.jsonl
4c4dcd31afa28ce36b7fb1d928bf9c6d903251e6ba172a030d912b9d3edb803f  release/kernels/pmovdiv.sv-hosted.log
02f17a9fe16ae197f994e077d2fd1e7d75f3460a58c97cbbd9f9cac8dd94328d  release/kernels/predkill.by_instr.json.gz
3b98a0dd2bd4329b8a42465f8886b7c8de4c7df1cb491c88bd719f65964f63e2  release/kernels/predkill.by_unit.json.gz
585f0831087fe1bf1b1950c5229ae138e5d8075a13783f8250198e1866159677  release/kernels/predkill.ccvtrace
f3c17d71e95fb6a6eca5e4502a8f337cb0682e91936b1a838ba4ab7d005882ac  release/kernels/predkill.log
c7e0520a05c39e38fa15182cb9dce2cb4e69fa6f6ddc5114c55ecf481bfc8afb  release/kernels/predkill.oracle.jsonl
4ddba5de181d3596fa5d954a43afcc9ffda8fce23a6beacfaf340891c65352f4  release/kernels/predkill.sv-hosted.log
6d9f4a395ca30928ee4da267d26d0217f87f978beb290c6b9119ff764be6eb31  release/kernels/predlane.by_instr.json.gz
8a2c8e96e85f7c613bf06c0f37b5dcb08d356991bd25e12e2acaf18c6890f27d  release/kernels/predlane.by_unit.json.gz
bf82ab7c0a12865cbdaa6816bc4a1311ea7b6ce67744a7724f0a9d3f7f7059bc  release/kernels/predlane.ccvtrace
cd697f347411723e5aaad946a619119ee1f8383d1d0e1a082e90cfeef790eccb  release/kernels/predlane.log
c45f4177b9e84fc8a6e36b13534a0c7636eb30a3f8531847100ce5e23bf404b1  release/kernels/predlane.oracle.jsonl
9dd5ca8200358ad31444680023bb792539cf2212f3b1eea943031706b9eb3ba3  release/kernels/predlane.sv-hosted.log
cf52dd4ec184777e9bf65ca725931d6205f5ed6032c6e4ed949297a30c0cf373  release/kernels/predmerge.by_instr.json.gz
e2a3370d5fbaec7d0ec3523edbd26daf6b8f3726da7e69a7490f8814349cc72d  release/kernels/predmerge.by_unit.json.gz
0c2a7771d45b20898b4f7172d9b06546a07deba02e8029f90c53a20c8ac143a8  release/kernels/predmerge.ccvtrace
b8050d85ee93cf0f84e45672962c63e590223e45a043aa9512a6fb6a61995cae  release/kernels/predmerge.log
6c737c49434bcd08e3e0814c8b1dbf15c586ae74f7929ba3148ddcee2c62c845  release/kernels/predmerge.oracle.jsonl
46d6b5d2b70b79ab1e384f7654eb89ae09168ed5c111ff8b2bc732e6e29f2fbf  release/kernels/predmerge.sv-hosted.log
e4923d4e3dff6f9ece1d23aa1eb99488bdd7d8af78920f706463f5c18b82d882  release/kernels/predspill.by_instr.json.gz
05a7074c32218c80529a89946b77e6fa1548161a9799b78276311c6fcdeb7ef9  release/kernels/predspill.by_unit.json.gz
4de5e05b6e7aa8e9ceeb6f68adbb5ce4f38f2d0de2f09a81bba0e4a5aaf1217a  release/kernels/predspill.ccvtrace
2a3c31c624142fce5f758e089b1b7ea5428f251a67cf206f826885ccbf94cc92  release/kernels/predspill.log
b7c84c6478117ffa0f06da0e6ad1e4628e2683426a7911080810e78e06a5242e  release/kernels/predspill.oracle.jsonl
b4fd0dfc42f679b903f9904caf8550ef21cdb331adb79904c021a4f79d5ee408  release/kernels/predspill.sv-hosted.log
90fbf1400b24aab7f4f26d7a4fe6287e92c6e6029cba790bfc28c207f94bd9b3  release/kernels/predswap.by_instr.json.gz
873af3ffc4d9d89983654fb1abb367e809cf500a1b0fa707251d75c175a6bad6  release/kernels/predswap.by_unit.json.gz
51743c916ea32e30983b2e677c80122917e0d0c5244bd358af5074d1b74b73b1  release/kernels/predswap.ccvtrace.gz
9900537eb3cc85165428cd91f92b9f62c9d9309c1674466e0a339cd19e8e7e86  release/kernels/predswap.log
a6d4f7ed517553816d889c7c9eeb6bcfd1f6c973fbf682ecb69f3c2de619f7bb  release/kernels/predswap.oracle.jsonl
c1705433b2f2e1589a046f8259e1c61887109a2440332e89f6c83495927d4fd7  release/kernels/predswap.sv-hosted.log
254f1f81e11d74731e46b1c6e0a75a7762292228e34c49fa77637a7dc34f72d5  release/kernels/privwin.by_instr.json.gz
f8b55702e424a3aa98c33248a2f307c8b3172ac475759badc2476c31ee51488f  release/kernels/privwin.by_unit.json.gz
657934c801e1d1f0cc30cbe0ff50a4d8c3b869a08a18bdbc3427726a207c7ba7  release/kernels/privwin.ccvtrace.gz
320690110705966d9fcc75059fa75078ff98b98bc7b0664269cb5c89e98e727d  release/kernels/privwin.log
861f686fc4480363472908d679d8815e8c957d768e7ab32c826930527b0fb7a8  release/kernels/privwin.oracle.jsonl
647b9a5232b603c1c4eb1ffe8ed9c769b36068d90ddafed492d3ad9d571b1194  release/kernels/privwin.sv-hosted.log
0166a8dd3b5233dbb47246d253ae79f60f4fc27e797f3cba3eb9ede0f1ab202e  release/kernels/provswap.by_instr.json.gz
eb532d221129059e71a59a464b0ebf1e412b1554a4ae102aecd7e27498c1bf06  release/kernels/provswap.by_unit.json.gz
b356798d7314cbabc02a9183183aefc6aab142ad81d799ca96fca9884bf47982  release/kernels/provswap.ccvtrace.gz
8c739875b17e85e80ea63c43b7e67b62aefdaac87dfc57cd04fbe4aa536e7ba7  release/kernels/provswap.log
c9c32a793d54cc7401477f582487f7e8b345b2669a75337b8d6327120d98e5dc  release/kernels/provswap.oracle.jsonl
e0240a29f28c4e186839a9aa4ac29eec385483cff5d7d16c10b86409411cafa7  release/kernels/provswap.sv-hosted.log
61777c1b9960dc5214a5659b7946b697c40160fcd2bbe82550bbdbccf89e3d5d  release/kernels/retmiss.by_instr.json.gz
3a4b2a777716c324fa30c7fe4ec3de287fcadd0f5843d7e4af78a62757308f31  release/kernels/retmiss.by_unit.json.gz
ff791cb91b0471658fab652c743bf1f02a45d50b2fbb9f63e0a494e49325565c  release/kernels/retmiss.ccvtrace
f8e13a3c01ae74f6ccd222d31874f124b8b22b317d5863166f03f7bf1ef00651  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
5d7dae182a08321e6844b59e24497c1b4e4d0c6c90bed664fcf2ff86356f3836  release/kernels/retmiss.sv-hosted.log
6ccc39fb727c6665f42b1ec309a7644385382b4cfac222a28e33b21b53a67766  release/kernels/roconst.by_instr.json
2aafba96f5c86db94967c0d398d1c420456520a3e8b8f8ffa81ec0eb6f3c7ad5  release/kernels/roconst.by_unit.json
4b2ce3d030c5aa336c8d1d3b5d463751ce2372595607f0a42bb24aa147ee82c4  release/kernels/roconst.ccvtrace
7063da9d2fa33426a309670193c93b7b8d5b78012af578dbb78d04d7e0246e9f  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
234f503bcb1dbad73dd9d7fca73c65336eee739db55afeb7986f8302725318b3  release/kernels/roconst.sv-hosted.log
f4531c6a72407ffff36d9892895199247e17c1ff6e3e687f8d93c6dd388d84f5  release/kernels/rogated.by_instr.json
66cfbd302610ce36cddd32599ad6f6bf44503f8380e7ed361ae51a0c718a0ad6  release/kernels/rogated.by_unit.json.gz
b8f6f9ae37c465b030cbe0e1752ac87ad1e9afb42e9409890deeb055634874f2  release/kernels/rogated.ccvtrace
cf582e23b5b7230b2039c4e6b116fe4897e5fbfa881817ce755156bbe174ee08  release/kernels/rogated.log
7cd02bd4cceec5a044d6b4d6a80df1e68ed0ae71b0b2a953143636d5b809ea6c  release/kernels/rogated.oracle.jsonl
48e96176e807ed52f58222a950dc71e7c5932f0151b7e92d8d706dac0e396720  release/kernels/rogated.sv-hosted.log
b85af6f6fbf14aff705ad148996bb7ab7bb58f878b1a3ff2311d38a1824d5ca5  release/kernels/rokill.by_instr.json.gz
d39aaadca20a8bff20e27930e656eaae3e4f7d824de18c365a9c4c80fc2ead1b  release/kernels/rokill.by_unit.json.gz
c8b36d2613a8e0b7c7d877e0523ae5ecc51efee961f691eaeb898884cad5373c  release/kernels/rokill.ccvtrace
2b0228276b92c0f1219fbef302ec8a0a12e7fdcba847ee3ff7627080afff3bd9  release/kernels/rokill.log
94efcef96af469a512d346ce61623980fe86383188eaebd55120f716db596f14  release/kernels/rokill.oracle.jsonl
2ec09703426f05761be12f9ea9a9a48feece5bb13323fd764386c36d4e6dae80  release/kernels/rokill.sv-hosted.log
1667b3841e0c7eb086057fc8ae02e917ec631a13b0295b9e4dbf4d23e60a3572  release/kernels/rokilllane.by_instr.json.gz
ee86fee9ee8b35e9d1aef6082f1c02de10729e32939e1101a4271644c3201b73  release/kernels/rokilllane.by_unit.json.gz
b2f19739a3f3e55f7a717212ff08c0b3e70ba3d69e2cf97255e10482d107be47  release/kernels/rokilllane.ccvtrace.gz
8780c4844775d42a7be95b36572eb5a926c70fcc0b81a66d5a9f14ad0930bad3  release/kernels/rokilllane.log
f5ca6e666eff2f44894df74a291b43b3c0e7be0a63a47d795fdefd7b22016f45  release/kernels/rokilllane.oracle.jsonl
b141839eb8fcc65861128834ba33a0a6d8da1b0815f2ddabbcbb714cd54955e6  release/kernels/rokilllane.sv-hosted.log
f50a48dcf930daef6915705eda0b3985d5ebb9cfdfe8624bac8106fc6cba6605  release/kernels/rolaunch.by_instr.json
94568d8da609bbfef8cf653550ec2669946531b243c396335ba5b62088030322  release/kernels/rolaunch.by_unit.json
ad5af903f71ff15310cf2648bfe94bcfcf84d6e54d742e3a5e0bfabe4b228be1  release/kernels/rolaunch.ccvtrace
c6c80f39d1485bdcba90007215d9273099661423cca337add6729d6aad71403d  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
27f82afe77dc21c091f89766fae3f0cf97a9ab1c2e8390ebf11a1f8f1d9874e4  release/kernels/rolaunch.sv-hosted.log
6ccc39fb727c6665f42b1ec309a7644385382b4cfac222a28e33b21b53a67766  release/kernels/rolimit.by_instr.json
292ab4c29956bd6cc092e51ca9e88c7ceceddbe458aadf707c6a0b1c0ac35a5d  release/kernels/rolimit.by_unit.json
a55715ef9e8660b6ee2624c715f48f0d5ce26e3370137cca02c4b8f70e5f1b28  release/kernels/rolimit.ccvtrace
ac0039152a573c516126884c0d26d7a52260473df96f28ac9a3455412554399c  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
9dd89b6a5e2463ea13703e6a761a494b1bf30564fde98e6bf5b7d4548301d4b9  release/kernels/rolimit.sv-hosted.log
48f065584cb62b0f922e6e562a1e475d187208f5f1999e26b6718b8cad424f48  release/kernels/roload.by_instr.json.gz
f3f46b6bf09c9222cd4b476a6a3e5e65449307fc579de1888db23406bc1577b7  release/kernels/roload.by_unit.json.gz
c6639300ef79862e759701971c234e67cf53875add8f21e9dafdfd02c50b9c5d  release/kernels/roload.ccvtrace
44d196321bf658d0e2784d3baa91bf56040b5715dbef2af21f4edebca0bd3f8e  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
fcea6b748b770e6852ddd7957e9a6bd109a16c9a3f4d999d8615d9f06332b626  release/kernels/roload.sv-hosted.log
550df4e9c5cc9e1f78c74e6a97853866ab634cf8abda7f3ece0deaf2ac4f1d5f  release/kernels/rope.by_instr.json.gz
c747d2ed8a8227c0c0164b7698352eafeb792e0239ac29531149be7f656c2733  release/kernels/rope.by_unit.json.gz
b7c60e2486c97f33ce6cda3212aa536511051ea065dc247e7610832f57fb7b87  release/kernels/rope.ccvtrace.gz
9f5ad7d0fd5aad9f075f8f0eaeca5991ca502039db699be143dcb66b0be2bf4a  release/kernels/rope.log
d55f9efae392dc8877c102c01c0810e7654b666b6ede386328108164c6cf88f3  release/kernels/rope.oracle.jsonl
00f9a1b0235568b137fdf708d2174f008afdb22da144de73496432dc4121a461  release/kernels/rope.sv-hosted.log
3104e1657c710fb1dd8e03c297ce1b0053d0f5f244f3e6a92eb292f91a0297dd  release/kernels/ropediv.by_instr.json.gz
eb994a8c1ea3b8c977a2f67686d066da40aef1a5d5a0189566b9403765ccbc1f  release/kernels/ropediv.by_unit.json.gz
56e842a43bf4bb20f9e23732f6274bd30afc1b332b04659c2d291cb3fdd3d519  release/kernels/ropediv.ccvtrace.gz
22f1b2d306a8f1f1886be7820c585670756d137deb9b8d1f25ebe8b7025fc785  release/kernels/ropediv.log
10c0ec6ec18b7b44638c790033109198c079d07c1537bf193353ccedd00a920f  release/kernels/ropediv.oracle.jsonl
8a46decb0324a3c46ac7112de722160e34587ad8ba88ebd47d15d7b4ef7cab46  release/kernels/ropediv.sv-hosted.log
f6a17301fd986ed725210277672b6ff8275792dce82b573f0c6fca8b5effd5cf  release/kernels/sel.by_instr.json.gz
aeabd0d3417be9e4610d0a7c1f8de0ea8cc0de802901202e7d757ffac2b8139f  release/kernels/sel.by_unit.json.gz
28a2c68e19e7686e7f1d30477eef947367d6a0a84b5261b400f8590b382d3671  release/kernels/sel.ccvtrace
ff8c01ac439a2a2e5cd4306c1c1af694881f3e240db579ba12f0cb76f837acd8  release/kernels/sel.log
87f6a81e8afa004c8039bf2f61c90176fcf29ab29bb17ac44aa016a5cc8438fe  release/kernels/sel.oracle.jsonl
7f17942123e973c945cd4ebdfc58817628de018a446df9c1ab7703a8c5675a1a  release/kernels/sel.sv-hosted.log
0861cbd0b9a68e2550eb42399e32e26d70438b531eb2cc3416378f321e4cbff0  release/kernels/sized.by_instr.json.gz
091d11897de04d3696cc4b06516e153dfacbd93af6b9cb043798f177ae75f971  release/kernels/sized.by_unit.json.gz
ef844861e8834e0a8e9dc0e31e2ed84e6e17d8f774b236ec89e5fa7a5765bbeb  release/kernels/sized.ccvtrace
4036e16e9810e4a3c8a8bcde1a04542590be53df454eba1d2ad660b4a8040d50  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
d37dacd05be907a95b9af23104fc248bced05ea1a76d4a89748551fc5851c01d  release/kernels/sized.sv-hosted.log
89b111f0a29877f192b008d50366bcd2903c6acd6b2e2a68f753abc9c776a508  release/kernels/slotform.by_instr.json.gz
24b88865d80e7984c9ce4608dc5776a8b15e302b0b58a204565fbc65d50d79b8  release/kernels/slotform.by_unit.json.gz
502a255e8e339c56e882f9d48b4e6cef2d27b9c1768ab18fe835206132b954c9  release/kernels/slotform.ccvtrace
d33f18c09eef21f91dbc166b5ebe8e558dfa8d70d28a6a91e9dcd6d5b18e4e6e  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
5ed6538ad176df2788d572d49f80612fd0f6cfd5e69d1ca211dc799cd25e2b8a  release/kernels/slotform.sv-hosted.log
924cca25d9e93ed33e60840720e7e43fe941457b11db74ae0da51c109c33c29d  release/kernels/spinwait.by_instr.json.gz
869c34e0921d93d4273cfb3b40c80dbdbd998950716c352ca4e817c2c4aa2b01  release/kernels/spinwait.by_unit.json.gz
466c12c91fe55b917981b9ef00965b0c18ab59146a40716a563bc6d22e6d3fc6  release/kernels/spinwait.ccvtrace.gz
c61e7c88167e42b3682b5cae5026db94dfc68dca4f3956d1e061e80de59db87e  release/kernels/spinwait.log
868920637236c878b33779bd450439466fc3626996a3164573dc11d437d5c709  release/kernels/spinwait.oracle.jsonl
3d67e37f7ec683a8adfbfc2dcd50e7ba2a135bd6c85478f072fcf75834c83544  release/kernels/spinwait.sv-hosted.log
3f2a5bf497ab56e7e2cc2cc0ec2ff4f707b75ed74c077b3db15ddc10bf31f150  release/kernels/spmbank.by_instr.json.gz
211278b691a7400fc2b1af02104ab8b923721f705afd36577ec25d203ed09605  release/kernels/spmbank.by_unit.json.gz
23e52d353bd28e613abe6923bda6ac0c91b2ef0b3c713170fbee92d08d5a373a  release/kernels/spmbank.ccvtrace
570d9c028f5c090519689730e1e0428d2c2207321be7ca28b62456e7241a479b  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
29fc16ac111f59ea310d12ecb32be54a6262a5bac9ba51a4d3c41818e4e28053  release/kernels/spmbank.sv-hosted.log
8fcefc181bce94d8618b45e16f0d2459f483d5ca0757b77d52659e7b48f19423  release/kernels/spmlast.by_instr.json.gz
675cc0ea3b52e6abd361a8440d50911da6dc663c5881f7d204e35263d678aeac  release/kernels/spmlast.by_unit.json.gz
60e962bda2ccb9ceb87857a14ebe9933db61449cfb4f4f65e6bb5f6df2abc39c  release/kernels/spmlast.ccvtrace
3b74960b66c6ce074678c7357c30e363e210012edd4aba7cb3defa9a102caae1  release/kernels/spmlast.log
058bd26df96d7abac4295d031ab57caba454dd288a7dc17e70f3a95259914bff  release/kernels/spmlast.oracle.jsonl
f6d56dd08b33f8d72df1d34c8089e43e6775203d112533c6a7baf60fb17154c1  release/kernels/spmlast.sv-hosted.log
a2970295a4bd31eb850ee9c74f1e7fe3255a938eedcbde5bbd70a10e218c1881  release/kernels/spmrmw.by_instr.json.gz
69711ba474b9fb685e19e3a57ac4413f116f5dcc7c5c3acf6b6c12f32be0f264  release/kernels/spmrmw.by_unit.json.gz
a6a3626528963d9d3d713c8a2125f16dc5a779aba6ba81ff112e4b29173bfef2  release/kernels/spmrmw.ccvtrace
cabf40dcae326a69ed524d735faf8f35cfb9f769564180c223cbdf504cf0e95d  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
3af90a5c7ae512ea8d0b2f30c88af88f9c23734abdb9f20eec78408cd9bbe7cd  release/kernels/spmrmw.sv-hosted.log
2b8f86305b274f68deabcf726f3be0f73ffd326c2ae70a815aace51d459cb26f  release/kernels/srd.by_instr.json.gz
c13cd71376ae03301212000bc17fce6790b2ab2b92c75cc6664ca626e322a722  release/kernels/srd.by_unit.json.gz
620ee981ac0228e794fa5467dab4f6a174bc927b66a0182e026b52891efad258  release/kernels/srd.ccvtrace
867d32d6ddb40e8f428296bf9ea6bfb6ec8c486c859217ec0bfe6fd49149db17  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
112facbc324504ecc7d0aaae96f5e5ef32f29eacd0b30fd7034ee5f0d07255e5  release/kernels/srd.sv-hosted.log
55436bd5c42174ec6be14013a523efc308940a7b31c5678752992fa1e6539594  release/kernels/stall.by_instr.json.gz
800fca21ecbe0ff145559787d5f9755f7a7da6b0e9ac6a7145a1129b331eec52  release/kernels/stall.by_unit.json.gz
824002ab69669814c54dc5541be0d37bbad7e1aff3754a5bdf8c9541908b7ba5  release/kernels/stall.ccvtrace.gz
5f178c23c80ca7abd1e817ca676a3ae674ba62761ccf734fd9028e47745b06d2  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
32fbcd21c36932f1a8dbb7fc3c4ae436b46f93fe145d8eadd624b7d8734101f4  release/kernels/stall.sv-hosted.log
9db9768546b0ad6b7eb7d736af0ded0901cdeecaa078cf9ff02de8122a8e713c  release/kernels/stream.by_instr.json.gz
ff9b7ba1babfd8857334cb16c889b676056d6d76ea166c7888bbb85bee6d3a13  release/kernels/stream.by_unit.json.gz
12812b1a0ba860a7e0e0b0946ec6d5556bb1d25a976ce9457f559251ce0e416f  release/kernels/stream.ccvtrace.gz
0089e3dc6f8a6fabf2710e8832dc4f53332464f279e481abe5cc077c100124ca  release/kernels/stream.log
889029a6efd1eb4fe5ba22a085974ff59107044c44255cc3de5c186597612098  release/kernels/stream.oracle.jsonl
a48403283cdca4d430245df33de17d4aa451776fafa6954b9191c00ec35201d3  release/kernels/stream.sv-hosted.log
20a02ca6f702e03132eb01bbb6c24842ef8a7981a176be5070b7d85347e04404  release/kernels/swap.by_instr.json.gz
ca8507c9f4235209cde0cd2cd9a1b17a70ba9bbc19798af9c291614fa238bc97  release/kernels/swap.by_unit.json.gz
b43d9f867f504e381825f21fa074c7fc5c0e473a57ac94117ae83e42ab10341c  release/kernels/swap.ccvtrace.gz
34883df0459d1916ac901a3d385bd2af639748e5a156d2b23b05255723110f68  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
533ade7f2447eacee332046c25449b445cb33bc42baa00e7fda0cbfa9022c9ff  release/kernels/swap.sv-hosted.log
c8833f9df416b9a37edd7cdae026cf49500d2955e249233cf12a2793037b05f4  release/kernels/transp4.by_instr.json.gz
8cc424f7cee136cf24cafcabe53a5ae73e0868b7a320a905606369d07664d88b  release/kernels/transp4.by_unit.json.gz
6618a0bcee40515c69093191e9b584bd93ee2a201ca660202683e384f24a5c81  release/kernels/transp4.ccvtrace.gz
c5c03803e89b3f6fd8353e50254c3575a35dd7507629e551a7b5c4954ca5b9ff  release/kernels/transp4.log
06396ace3ac19677fd39c700e408606e5bdbacb24997d663bbe8872e63dd74fc  release/kernels/transp4.oracle.jsonl
1803ba91f08a905cf89e8e2735c4822e450c6beabe2a1b36fb03b2fb81982896  release/kernels/transp4.sv-hosted.log
c1cbbe3693018fc734addfdb80f3a07686d320ce576c558d08a058ed30a7555f  release/kernels/unal.by_instr.json.gz
be212812fb2a1c8acdb43e801ed47d7943059d598a624c356f9b8babd1c38629  release/kernels/unal.by_unit.json.gz
0dd9e90070b0120510272dbbeb8078ce967113a2958f4c6f528deba67c72ebcf  release/kernels/unal.ccvtrace
d4acdf2f3a6a4fcde9ab21e8756b7e8cf2e81115ed18d060347900f37e4d9137  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
a319c6959cea4d77b2ea8bcc682226bd7adac441e281978bc194d7c46bdf90d1  release/kernels/unal.sv-hosted.log
1fa6e20d4b8c27f8faa084332ff972916638ab0912d1b1fecaa498e4d326e3d3  release/kernels/vadd.by_instr.json.gz
2a807042b6434ea4e5f650de1683e71173dc77f6936a3f46a94b1223d51014f2  release/kernels/vadd.by_unit.json.gz
b8509e9d4db0a8099bab9dff1728267d01b043b32c31954d30ed436823413038  release/kernels/vadd.ccvtrace
7ed6fa97edffd02bff829d76244dc4c4d9e8f6c2163206dcf96c9712fd975843  release/kernels/vadd.log
0276b6d0611a4bbcdc004ab3987214aea138245bc7217504147331689a9c0880  release/kernels/vadd.oracle.jsonl
1552d3d30b6c25775a13b3a89d26fcc48d8fbb8be0fd5ae297e8d0124552e73b  release/kernels/vadd.sv-hosted.log
3a5085520a830b0fe791d18bdab00896f7c910aa34a52b2bd42a6091bcadd6ad  release/kernels/vadd4.by_instr.json.gz
a192a0861c434eec1add91e107aace23ffe0744671b6d3f04effe2ef7685d69e  release/kernels/vadd4.by_unit.json.gz
b342b5cbd7e017e4389a71e9979255c2c54b38bb41ef40d58d42bdf020a312ae  release/kernels/vadd4.ccvtrace.gz
4e6ab0d48231e5e835c59a9aeae2d439864796f2be6f0ea6b60cdcbfa307c2ec  release/kernels/vadd4.log
225aa18fc9f38aa9ad615aa11de254337d59fa705877553d873062c68366e0db  release/kernels/vadd4.oracle.jsonl
3e158892b6c6502271e14aebd0dee404571c15298bdc747add1003b80da392f9  release/kernels/vadd4.sv-hosted.log
707208470c519455193edf18e4d2b307e7caa2f82007bd206dcc5ad4fb3fc164  release/kernels/vadd6.by_instr.json.gz
033ededc5f4b90062dfafd6b733d4f94ecf5cbf6ee3b5f4aac0545b5af4dffdb  release/kernels/vadd6.by_unit.json.gz
4a0a8f42247d82db0db9f50299877ef1a1458b3e4170bde9bc53e662c7daaccd  release/kernels/vadd6.ccvtrace.gz
05638d29d4673882a4bcf20022c684889f65f3e4cb3ede6ba68109f0b746a436  release/kernels/vadd6.log
10335385a8b6359c5e8310565561a4a5febfe318ef4ea0a6e537be2d372c54f4  release/kernels/vadd6.oracle.jsonl
dd3afedcefe60840354d01d44568c2e21ec451ef383e71efe6cca3a560f74e97  release/kernels/vadd6.sv-hosted.log
fe39b6c80ee8e403374d62e467a7a8ac4318d37311e6b4b0dd34d527469d4f20  release/kernels/vaddslow.by_instr.json.gz
2ff0c76c64311559acb12adf5fb7f75aeb3c92db03fce0e426c63ec0e27e442c  release/kernels/vaddslow.by_unit.json.gz
fe950caec41c39a50bea999e66a21a109c16bb494d3d1d74b40e91ffd7ac00fd  release/kernels/vaddslow.ccvtrace
b2c815b22a195647abff34168d35e91460c41d8f300f0907ded79addaf165057  release/kernels/vaddslow.log
e9e6218e8b8450e9f9ff6b39d659c994a1e51c527a0c5bd10d18b5658ae0e344  release/kernels/vaddslow.oracle.jsonl
3964c6d1f811e671532d283016f143a93410e5f38e4a58410b3723c41b8acf39  release/kernels/vaddslow.sv-hosted.log
7f3bb4da42fb50bbb27661eea1954abd3d16ffd4e73b7cbf3a67e6f9710123d1  release/kernels/waypred.by_instr.json.gz
8ca004a0bc68864599ec31ef2bca2a5059fe2c4b27592e032834ea4e13d67963  release/kernels/waypred.by_unit.json.gz
1206263a366bd5ab193adaed1c088ddbd1859cc2285402d0818ecfb1e020540c  release/kernels/waypred.ccvtrace
3544c5430a8e5ad64a604554b4ce95d9c08c51ea79365587495773095f642984  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
f20504059891635aaeba5d7494aafc8f186e4b5c964e0326a3acb974b9d89926  release/kernels/waypred.sv-hosted.log
a78d9c654cfefd0f25940eed6fe1832de09f25f6a185bc365e3173ef00e633fe  release/verify.log
4050f057667a3e2c4572a6cc7f92881e0a95b7f2818478efece36a53f6d37beb  release/wiring.txt
```
