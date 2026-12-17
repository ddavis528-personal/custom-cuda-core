# Snapshot snapshot-2026-12-17-a1c70b7

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-b38c7f66-le34d0` at `a1c70b7031a1f30e05e1b65063279d624033484d`, and this branch is rebuilt from source by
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
| Source | `ccr-b38c7f66-le34d0` @ `a1c70b7031a1f30e05e1b65063279d624033484d` |
| Built | 2026-12-17 (UTC) |
| Gate | `tools/verify.sh`: PASS |
| Compiler snapshot | custom-cuda-complier `release` @ `040a255bae6d0658ba8dff1d0533c0745fbce7c7` (source `d839fda6cd879a20ac5da5266f02253b49bf01ed`) |
| Verilator | Verilator 5.052 2026-09-05 rev v5.052 |
| Icarus | Icarus Verilog version 12.0 (stable) () |
| Yosys | Yosys 0.71 (git sha1 b4c586fd3, Release, GNU /usr/bin/c++ 13.3.0) |

## Kernels

| Kernel | Result |
|---|---|
| `addrhigh` | `name=addrhigh finished=1 cycles=1258 from_fetch=186 retired=5 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/70 violations=0` |
| `addrlimit` | `name=addrlimit finished=1 cycles=1231 from_fetch=159 retired=5 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/70 violations=0` |
| `addrneg` | `name=addrneg finished=1 cycles=1256 from_fetch=184 retired=1 issue_groups=2 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `atom` | `name=atom finished=1 cycles=9773 from_fetch=8701 retired=29 issue_groups=29 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `atomf` | `name=atomf finished=1 cycles=5812 from_fetch=4740 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `atomkill` | `name=atomkill finished=1 cycles=12615 from_fetch=11543 retired=1652 issue_groups=1652 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=52/70 violations=0` |
| `borrow` | `name=borrow finished=1 cycles=1272 from_fetch=200 retired=7 issue_groups=7 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/70 violations=0` |
| `brs` | `name=brs finished=1 cycles=1272 from_fetch=200 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `byp` | `name=byp finished=1 cycles=1302 from_fetch=230 retired=14 issue_groups=14 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `callret` | `name=callret finished=1 cycles=1428 from_fetch=356 retired=40 issue_groups=40 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=37/70 violations=0` |
| `cas` | `name=cas finished=1 cycles=8013 from_fetch=6941 retired=56 issue_groups=56 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `chains` | `name=chains finished=1 cycles=1269 from_fetch=197 retired=29 issue_groups=29 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/70 violations=0` |
| `coll` | `name=coll finished=1 cycles=1251 from_fetch=179 retired=24 issue_groups=24 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/70 violations=0` |
| `contend` | `name=contend finished=1 cycles=6604 from_fetch=5532 retired=7104 issue_groups=7104 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `div` | `name=div finished=1 cycles=2151 from_fetch=1079 retired=144 issue_groups=144 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `divchw` | `name=divchw finished=1 cycles=1286 from_fetch=214 retired=5 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=28/70 violations=0` |
| `divtail` | `name=divtail finished=1 cycles=1815 from_fetch=743 retired=96 issue_groups=96 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `divtail2` | `name=divtail2 finished=1 cycles=2691 from_fetch=1619 retired=366 issue_groups=366 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `fence` | `name=fence finished=1 cycles=1256 from_fetch=184 retired=7 issue_groups=7 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=37/70 violations=0` |
| `gather` | `name=gather finished=1 cycles=1361 from_fetch=289 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `hit` | `name=hit finished=1 cycles=1412 from_fetch=340 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `lanectx` | `name=lanectx finished=1 cycles=1238 from_fetch=166 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/70 violations=0` |
| `lanectx2` | `name=lanectx2 finished=1 cycles=1365 from_fetch=293 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/70 violations=0` |
| `late` | `name=late finished=1 cycles=1362 from_fetch=290 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `ldpar` | `name=ldpar finished=1 cycles=1347 from_fetch=275 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `lnorm1` | `name=lnorm1 finished=1 cycles=3905 from_fetch=2833 retired=526 issue_groups=526 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=44/70 violations=0` |
| `localsp` | `name=localsp finished=1 cycles=1508 from_fetch=436 retired=40 issue_groups=40 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `loop` | `name=loop finished=1 cycles=4015 from_fetch=2943 retired=407 issue_groups=407 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `merge` | `name=merge finished=1 cycles=1244 from_fetch=172 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/70 violations=0` |
| `missrun` | `name=missrun finished=1 cycles=1305 from_fetch=233 retired=28 issue_groups=28 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `mload` | `name=mload finished=1 cycles=1295 from_fetch=223 retired=11 issue_groups=11 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `mlp` | `name=mlp finished=1 cycles=1310 from_fetch=238 retired=21 issue_groups=21 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `mwmiss` | `name=mwmiss finished=1 cycles=1690 from_fetch=618 retired=88 issue_groups=88 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `narrowadd` | `name=narrowadd finished=1 cycles=1419 from_fetch=347 retired=21 issue_groups=21 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `pgcross` | `name=pgcross finished=1 cycles=1355 from_fetch=283 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `pguard` | `name=pguard finished=1 cycles=1255 from_fetch=183 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/70 violations=0` |
| `plog` | `name=plog finished=1 cycles=1244 from_fetch=172 retired=11 issue_groups=11 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/70 violations=0` |
| `pmovdiv` | `name=pmovdiv finished=1 cycles=1277 from_fetch=205 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=28/70 violations=0` |
| `predkill` | `name=predkill finished=1 cycles=2389 from_fetch=1317 retired=23 issue_groups=24 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `predlane` | `name=predlane finished=1 cycles=1969 from_fetch=897 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `predmerge` | `name=predmerge finished=1 cycles=1981 from_fetch=909 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `predspill` | `name=predspill finished=1 cycles=2135 from_fetch=1063 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `predswap` | `name=predswap finished=1 cycles=2359 from_fetch=1287 retired=46 issue_groups=46 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `privwin` | `name=privwin finished=1 cycles=1331 from_fetch=259 retired=52 issue_groups=52 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `provswap` | `name=provswap finished=1 cycles=3283 from_fetch=2211 retired=978 issue_groups=978 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=53/70 violations=0` |
| `retmiss` | `name=retmiss finished=1 cycles=1358 from_fetch=286 retired=19 issue_groups=19 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `roconst` | `name=roconst finished=1 cycles=1251 from_fetch=179 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/70 violations=0` |
| `rogated` | `name=rogated finished=1 cycles=1271 from_fetch=199 retired=7 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/70 violations=0` |
| `rokill` | `name=rokill finished=1 cycles=1664 from_fetch=592 retired=41 issue_groups=4536 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/70 violations=0` |
| `rokilllane` | `name=rokilllane finished=1 cycles=2776 from_fetch=1704 retired=924 issue_groups=10674 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/70 violations=0` |
| `rolaunch` | `name=rolaunch finished=1 cycles=1249 from_fetch=177 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `rolimit` | `name=rolimit finished=1 cycles=1251 from_fetch=179 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/70 violations=0` |
| `roload` | `name=roload finished=1 cycles=1288 from_fetch=216 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `rope` | `name=rope finished=1 cycles=2020 from_fetch=948 retired=354 issue_groups=354 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `ropediv` | `name=ropediv finished=1 cycles=2221 from_fetch=1149 retired=203 issue_groups=203 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `sel` | `name=sel finished=1 cycles=1245 from_fetch=173 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/70 violations=0` |
| `sized` | `name=sized finished=1 cycles=2159 from_fetch=1087 retired=25 issue_groups=25 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `slotform` | `name=slotform finished=1 cycles=1585 from_fetch=513 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `spinwait` | `name=spinwait finished=1 cycles=3221 from_fetch=2149 retired=211 issue_groups=211 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `spmbank` | `name=spmbank finished=1 cycles=1359 from_fetch=287 retired=13 issue_groups=13 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/70 violations=0` |
| `spmlast` | `name=spmlast finished=1 cycles=1377 from_fetch=305 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/70 violations=0` |
| `spmrmw` | `name=spmrmw finished=1 cycles=1329 from_fetch=257 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `srd` | `name=srd finished=1 cycles=1238 from_fetch=166 retired=6 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/70 violations=0` |
| `stall` | `name=stall finished=1 cycles=1743 from_fetch=671 retired=116 issue_groups=116 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `stream` | `name=stream finished=1 cycles=4339 from_fetch=3267 retired=1776 issue_groups=1776 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=53/70 violations=0` |
| `swap` | `name=swap finished=1 cycles=1999 from_fetch=927 retired=174 issue_groups=174 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=52/70 violations=0` |
| `transp4` | `name=transp4 finished=1 cycles=2425 from_fetch=1353 retired=976 issue_groups=976 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=44/70 violations=0` |
| `unal` | `name=unal finished=1 cycles=1294 from_fetch=222 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `vadd` | `name=vadd finished=1 cycles=1351 from_fetch=279 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `vadd4` | `name=vadd4 finished=1 cycles=1735 from_fetch=663 retired=68 issue_groups=68 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `vadd6` | `name=vadd6 finished=1 cycles=1991 from_fetch=919 retired=102 issue_groups=102 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `vaddslow` | `name=vaddslow finished=1 cycles=1726 from_fetch=654 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `wait` | `name=wait finished=1 cycles=1257 from_fetch=185 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/70 violations=0` |
| `waypred` | `name=waypred finished=1 cycles=1414 from_fetch=342 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |

## Manifest of release/

```
a6aaa00ea2730949cb096a1de556dba72bab6b54174d53573beb5996b8516e81  release/kernels/addrhigh.by_instr.json.gz
8a3837fe35fc32f05f072d46b7616563476bca62d269bf3c798a1cbd7c4d701d  release/kernels/addrhigh.by_unit.json.gz
4e33e0ddb35819d4ce8d47198a331f5a3cac924623252708edd4ee3f91f4df79  release/kernels/addrhigh.ccvtrace
8cc253b7cef20db8d1840a0462900e2e12e78987f1f78a4fb7e25d792f1d0a88  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
59baa8bd4182a8fb27254b8796e9c5c6183ee1448f6cc14e72792d6ecf65895f  release/kernels/addrhigh.sv-hosted.log
947f11e0e7acf1bf2c2cd01f383f8f318e499cde49a1021cd1c6bab987512d72  release/kernels/addrlimit.by_instr.json
8beb3bd2b999a3bd54cf5f3fe67d72e0a2c393e6db763649f32f36cae2679f1f  release/kernels/addrlimit.by_unit.json
73a9200e6a7c5bdd478d2e97399f306387b6fb3e96a828d733a0503b8a3f90dd  release/kernels/addrlimit.ccvtrace
796bd755f1e877bee2afa278c8a3edec884023ad33456ddc65e211146a7cb304  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
62323204baff2a7933c039a5179fa83515bd045adf2496b3682c0ba462887c27  release/kernels/addrlimit.sv-hosted.log
08e44f8596cd18bee77cc36513f44cc9fbe3483770f72addcfa2f70dea53ad72  release/kernels/addrneg.by_instr.json
55bf13c326ec167f75410478b83236d33a1d359173e68f8b71f6cbb4bec04b23  release/kernels/addrneg.by_unit.json
175db49c72637676afed077fdbacb2a110362eb1e6a9069bfeba7faf9de0b0ef  release/kernels/addrneg.ccvtrace
f81406752835166085301edc49a870dcaf41289c92999aa76e363c21d4464b8d  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
d1290a4c831111186673bc5c43b88ec1aa43126d33f9fafd82b4158af1411a24  release/kernels/addrneg.sv-hosted.log
845bd99cefce67fea8c2a940724be1c7ec75e1f7b9d5f3450ccfa56b02f10d2c  release/kernels/atom.by_instr.json.gz
3614138400a5707a15c67c732a84c2b5910a7dcbc8837776f24894bafec1e937  release/kernels/atom.by_unit.json.gz
ca7f2f0c17173e01fe76a1beeef85012184435bb901b38ed48eb27389e0b5389  release/kernels/atom.ccvtrace.gz
489360acad74656b628067ff71c0656e789b9e71035a19ed8acdaff151730269  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
36c74148bda6446d43556872ca03ac3baa44f54255bdc18d9640c9c819e87fa8  release/kernels/atom.sv-hosted.log
7c9c5e51d98a83c0b276296ed287d2e5c8658eab2a4deedc9c1077b50911ba7a  release/kernels/atomf.by_instr.json.gz
546f2b151eba216b43c673135aed79f27512b61edd56cab1e43e64f5d4bac806  release/kernels/atomf.by_unit.json.gz
b55882fd544c8d3c8c00ff5b17e1924184aa16751019d93389855fc7dd475559  release/kernels/atomf.ccvtrace.gz
5a86fb371ae6a084b548994a8f47ad0e038025dff5eef7eb3cece5951415b6ee  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
1f5e73dd7583a10d5f6a6abbb32e61d2ccc5c31ed5439bbb3473eee5b6546f5c  release/kernels/atomf.sv-hosted.log
57935986577be00ae85b92174279b3af506f8c121cd29626e33b71adf46223bf  release/kernels/atomkill.by_instr.json.gz
e5babe23faa41930ab0a4c87e5eab763169a5adfe349722f16eba87282c2c9ea  release/kernels/atomkill.by_unit.json.gz
6d8d579e595bc3f3fd73cff312cb8ce4ca251ebaec9fcc445d58fae9a32c0005  release/kernels/atomkill.ccvtrace.gz
e34e0e28760ba12fe4a0a2394515a8e63518e3ef0b07d7fb930ae56923012747  release/kernels/atomkill.log
af49c708be9f10b75777674a665ac2bbc0e60939fc65ac2cb25ccddd030125e2  release/kernels/atomkill.oracle.jsonl
bbb1571399616f7f47035a188d218e470c514a8966154c06693631f779d792ec  release/kernels/atomkill.sv-hosted.log
7b1d94807b1bcaa5fddcfaca78a613a934d1541247fd79fc0e39fdae5cba099a  release/kernels/borrow.by_instr.json.gz
d238ff667538f5b0b9e26f88f3b008e84af4396d8355c9557b924d393ff0ce10  release/kernels/borrow.by_unit.json.gz
a88c2fe745efd4b7e44c0c6a5e92cf159aa8a61da5c775b770a4aa22b156a3ab  release/kernels/borrow.ccvtrace
985a396f2f8bfaed141ede18ba2b68b92b1cd0ed6252d376a4316db7f7c2ce7f  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
14c03a14c33c3f27afd6b0c9e5b80c0fd1166a16e9602bddd60de9013974de02  release/kernels/borrow.sv-hosted.log
bd8fc8acbe7a4db667cd31939610fcff4641a08a93ec9cf18918d7db8781b37e  release/kernels/brs.by_instr.json.gz
0dff19af906a8e20651f2ace3dc484c6b3a7939b865d0fc2a8f33db9f61a44e6  release/kernels/brs.by_unit.json.gz
8813ede41568cbdb4eb5717b5fce69fea6e22699db9b200a83d584f08b9ce56d  release/kernels/brs.ccvtrace
68f66f4454b85003b2879964a01a1936a250ef51d27c58b01a5502a427834518  release/kernels/brs.log
e3c1cb3379580cf1aae44e8ddc8e846ef6fd661a573cfe0a8d4444b18a14dc56  release/kernels/brs.oracle.jsonl
870533c80dbfcdc27af0b7dad26d96060baad48703c286ff97e54676ebf353a5  release/kernels/brs.sv-hosted.log
43a5c3ddd5fb8b23d2cab164ab7a61ce448ab2f74c15a8ec13ca2364a73e3281  release/kernels/byp.by_instr.json.gz
c45b1462c0c39b58f35c44e7cc3ace7ed304bd4c5c5b2cd43be53a01195726cc  release/kernels/byp.by_unit.json.gz
1bb9622935c837f80e7e0d8c8a558f99ef88959724ef31fe3f04b5fc182dfa83  release/kernels/byp.ccvtrace
ac544f69708cadec632acfdbe53da128c359b31e347336106288ab52b773da1e  release/kernels/byp.log
5a03dfa4f3603fef49f1e3639e74e34152ca3ca5ef8e41eb959f8323040fa2d5  release/kernels/byp.oracle.jsonl
2fb5822e56534f4f9655af9df35818f518328d47570424ce0a0f318acbd62af9  release/kernels/byp.sv-hosted.log
c85d9c3a75845782c216651af6270e08f83d6e6fdc6c1b5f6463b7b5acc7f55e  release/kernels/callret.by_instr.json.gz
cf44be61e241cb8525de49fb40b3d6a2a19e61deb40e4bf46d308b1515593336  release/kernels/callret.by_unit.json.gz
9e1c7bb57260cc7d92a8d114027ca27647094af3312354600001be2e81d6bbbe  release/kernels/callret.ccvtrace
276e5cd8188d9df8c4f54a15b4307923a06c9afaedc9a075de4f77655ebb6d62  release/kernels/callret.log
9b1d1b50b527f732362f837250aa2f26dabf3e76e16a4794856ebd8f105635b8  release/kernels/callret.oracle.jsonl
8c9159a5ea8a4e5b907af6ee5412aa696d82736657dbd2069381a49e1bc18062  release/kernels/callret.sv-hosted.log
ef243126eeca27fe52d69f972d99a356eedb5db99f86f2aab9801d1a87e7f457  release/kernels/cas.by_instr.json.gz
7e5d10d00920e948f21cc9aa605548162ae94b2c3f17a6d352e0fd656cf9a47f  release/kernels/cas.by_unit.json.gz
44d6c455096a9aa64ff1ef8437b9e5e583138fd3bc699e1642695073d8cfac7b  release/kernels/cas.ccvtrace.gz
05c4382f5a16d4502c1846f36158715389eacfc74e3eb1eb27ebe782aa9c7820  release/kernels/cas.log
0ab31a9443336fe5d08e1a5fa5fcba3bc279b19022f7c5007908d39d8ef39536  release/kernels/cas.oracle.jsonl
e8b57d7b3500880ee63027af61a25bca7653e6182f0de5a45f1b2f27bda6dd12  release/kernels/cas.sv-hosted.log
467b49b9312d8e77490ec1082540d9f3f5a659ed0cb708c050f92082faad8b0a  release/kernels/chains.by_instr.json.gz
606d879f87d55957bdd6ec704dab19d2e9ff4dffd17989b7794d5da8d3503a32  release/kernels/chains.by_unit.json.gz
14fd4bf4c1e14385b89160428fc55dbdea70d882d3f5a76d21b0fc903b305890  release/kernels/chains.ccvtrace
294ff7c3500d54934f59f516edb1d55cfff7c0e62da6783951a3f273820112a5  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
4c73a027de598178945981fc199154c9f8763c0b7ba837c0650ad39309ea08a2  release/kernels/chains.sv-hosted.log
1f76cfd70dbf15cc00cb58fa05ebe132357333f3edc1e178cb5be2efbe085455  release/kernels/coll.by_instr.json.gz
10c93ed1e2639ec332522042b1ba5d76ad9a0de45556a9ac70e24ac4be08f83f  release/kernels/coll.by_unit.json.gz
dfadf8b6bd02f8ccc2dafd8ffb323a3d2734f8972252639c6483d62a97d13b2d  release/kernels/coll.ccvtrace
7b19a13ee208e93902ef4ec3c2b7a21fa00705909238adeae25f594307b2bd1c  release/kernels/coll.log
dd718d23c88df5dc7d92b055d8542865aa0e029118486af127312a8a578cfcbc  release/kernels/coll.oracle.jsonl
6a8233cdef9f70bda51a79f8b3fd3aa33760ecdecc3293669bcb8f30744ff4c9  release/kernels/coll.sv-hosted.log
dc23326ccbc6a7f056bf853a26ef2f5c4c8bcaa221d92c5b082fefc6c39bec80  release/kernels/contend.by_instr.json.gz
4cfa8e04772ba7c4f2e0ed5e26a453b891d204ecb416a40d90adcfdd46ae502c  release/kernels/contend.by_unit.json.gz
465dd7641a1a6fd6904df676dac84f76c7228984d37c05e6c2fd43202770f579  release/kernels/contend.ccvtrace.gz
212a63b5e73a92b5c51530b37d4089e96c3117a75ec99597ec1c40b4a9e4d65c  release/kernels/contend.log
81410367e25dd93c401a68821d4702de577abc38fc854e1dd6aea6b93b789e92  release/kernels/contend.oracle.jsonl
91b4ee9991db6e1571b8ad86c0bee59bd838d7dd04848170f887c381f4db6d98  release/kernels/contend.sv-hosted.log
273717f4bc828c4094eaf8a22efccde2ff3af0fb7cb6c3b681133ca734948881  release/kernels/div.by_instr.json.gz
fd021da10bf8b30031f96e6faf4ba518b223378d07c749f8ed8e8ec53ccb6076  release/kernels/div.by_unit.json.gz
ead5951f5352c6e73370ffb70b1c3e8f2e089a540bdd3692385ecb7fa4a4d689  release/kernels/div.ccvtrace.gz
caf54cd5d317e00e0623d8c03929c9545f39eb821c30fe2f5b9f3df1674595eb  release/kernels/div.log
71a567b85cf85622631490187563de9a5661099c78a590adff4ed0a0c3d24c16  release/kernels/div.oracle.jsonl
5297da23b76d6d27be9147cb6ead7e7b847c1f8357942c04e2a000385d1859da  release/kernels/div.sv-hosted.log
a8b45f845c10bff00c3dec9765f533b5ba9542af6995ea4d778bcb88c1aa20b8  release/kernels/divchw.by_instr.json.gz
f19d47a33abe2c91f834927e172fc78757ef322c99dba0aa789d151ed697407a  release/kernels/divchw.by_unit.json.gz
7d689be1b6a8d867e872fc57aa0e4cfd702337593f970b0551ea3600865c18e1  release/kernels/divchw.ccvtrace
8c4410c52b15ab783fa2d2115b6e44487b132cdbc9a7f5e83bfcc1b009e76eef  release/kernels/divchw.log
58a541797f7a2df0a1c7528ae6a3edec212db90c7d3eb20656806f38b5c10b3d  release/kernels/divchw.oracle.jsonl
3ce4c806b7732052868b11b8186a049b3a4fb105cce1484753e78fcc5d9b9914  release/kernels/divchw.sv-hosted.log
dae1153a18a41b9659e92db367dcfb8a61e691488ce02b367933c972dc1956b7  release/kernels/divtail.by_instr.json.gz
3cb9b2b3ae2c7a94a3e86992a3a6733e782bcb56d336bbb8e0ee37dbf4357186  release/kernels/divtail.by_unit.json.gz
5ff2d11bd5ef6994b0058fc7a71899310f3b1cb2d374297bab8a6f86fc62ccec  release/kernels/divtail.ccvtrace.gz
56d9542c3102dc40927dd7d36da74a9c1dc478761e7aa98ecf8a9cb785f7311c  release/kernels/divtail.log
75f11a75c9b3b336e446140af4579f05b46c363a76b7aab3ec88154a07ba097d  release/kernels/divtail.oracle.jsonl
821963fd58bde7c8fb5d13013decd83027f819bc75b6ef2d42565a9b8000627a  release/kernels/divtail.sv-hosted.log
05e25eedef1611c8273b5dd417a5c1f77e2a17d2d27d767244ea7c33b13a19f8  release/kernels/divtail2.by_instr.json.gz
dedf288fd2b280c5b7ca5921ecc4e73e93d1d7334936f5fe60a2cd8557e6344c  release/kernels/divtail2.by_unit.json.gz
966b38f8f33520456f4c6201783fa0e11cea7dcaf0b6089be22cfd5479b6bb65  release/kernels/divtail2.ccvtrace.gz
8a8fd46b80ec1a5ad0908e4b05144794833f7aea9bc6cc445a14dd5dfb0a9e79  release/kernels/divtail2.log
b2db6b05eb6cf4a0a7677e31d0c6c2952d5cab49d353f0bb1883fe0b2a20ed14  release/kernels/divtail2.oracle.jsonl
34daaef378e55fc91124a0e468a04ab72a1abf8daaf09054a5086a86398e7598  release/kernels/divtail2.sv-hosted.log
841c566ff7f56c93552236db5b6d736878d4cdf998cc10e41712c73aa13233fd  release/kernels/fence.by_instr.json
773b3d9a8a3156c6671d0d6e6ca47e228c49a53ba77f9362dc0298ca0382c73e  release/kernels/fence.by_unit.json.gz
a87b4cf99c747c59ad073682b8edee5f3608c80f4c340977bb05c42a9784fbb4  release/kernels/fence.ccvtrace
5c05442e37380ec425851a0c493f6ef4bd0a6197de8f727ed6c5d33c214073e9  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
3ce1fd1e3c9edf260a2766f4927b2d3520165c6bcb0f741f2cf23e5617eb93c2  release/kernels/fence.sv-hosted.log
45f0d0b538561b9f48cc016d47c08da5ed74efa021285ffd9d665b5520bf8526  release/kernels/gather.by_instr.json.gz
c868e9d3789fae70c2d905aa07338ec8964aaf957b69e584559b98d29d36853a  release/kernels/gather.by_unit.json.gz
da2446e52af66ae1250b296b3a57d1bac4cad1ce282a666e068f859315a4df94  release/kernels/gather.ccvtrace
9f5aa7c89dcde937c0b580679f49ef26d4b60735f0099c4435f125aca87d1c78  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
379d6ab7a5decfdbe2f6cc304f50a13f0b7fa12539a8f33e5ec6b2ba2a6276f0  release/kernels/gather.sv-hosted.log
d41505086f2631439a7ac443db84e80c06aa9f158c9170498f7991818f14078a  release/kernels/hit.by_instr.json.gz
76505a02bade5a124efbc7be500273c6335d4934772e2d7e9c6d52d3b6d4eef2  release/kernels/hit.by_unit.json.gz
5ac86a607b6030c210ba4f206dd01fdefab0238301662accc3318ce021531c01  release/kernels/hit.ccvtrace
c666954a2d8dfff3f9c015da2c284e16cb55c4ca6dd16f5fb466ab1b9e2de1a4  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
598d5a0154d4e2e12e181e949334bfbd29d1e26d67ecf5f7795dacbc1ed02679  release/kernels/hit.sv-hosted.log
7bd60591a489ebe9ed4ed95f4206fa5a0c2bdae8b0d3613f7a57a32f528ac1c3  release/kernels/lanectx.by_instr.json.gz
f126d0af2ac084b90b7fea82f349ab3748d8d03a0c3e14851cd6895141ecd100  release/kernels/lanectx.by_unit.json.gz
7dbcb672c0ea4ffcf92afc65f349a6aedf2fb78ff53728361dee569c92357644  release/kernels/lanectx.ccvtrace
3ca092c51f7b384f2357fe69ae8fd6808f9228a8f5189cb9c981b79db5ebe46e  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
33e7756c6c42594fa823df79b279b8af553397eb76a29c0ef27b808e99ea3c6b  release/kernels/lanectx.sv-hosted.log
d4374a2301baecf36cb0d976c30ffd40ce1432ce602a0b3e552ddf4b0ac30325  release/kernels/lanectx2.by_instr.json.gz
8f8de7093076e9f561ef9d01573858f6cda499f80f8a1f9b0d3c74659c89d8f9  release/kernels/lanectx2.by_unit.json.gz
ce75173bee72eeb3b8d07e5e06b9b7febb40d14e0cf8ba716e3f2ceb3a47710b  release/kernels/lanectx2.ccvtrace
4bec16174c8a7c4ec1089d9a6409b3bb2f6159e9d932a98c6cc2e0cfdf7a4c68  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
c35f0bc923df7bd0c0842351b92079e0665c6d95c0395611b7dba0ae5fc909c2  release/kernels/lanectx2.sv-hosted.log
cbc1a1d59ecef5ecd1a1e45ab1eab35781446239d3a8baf764f9ac42dc36308e  release/kernels/late.by_instr.json.gz
7aca9838098d8c6a6831104fcbc59cc8a05ce7e07ce48ca68e6594f853042256  release/kernels/late.by_unit.json.gz
96b8f359ca6cd28ac948a755a60e177da97f82620986e77c446a4b5d91211411  release/kernels/late.ccvtrace
902c3e3d43133fac25ca4927b3d74619af12e1321a5a451f011dca2e9d0d91c2  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
b8682a65a02d776d353800fd2bbd8d0682ba2c10300c03badda6d7f84513c631  release/kernels/late.sv-hosted.log
9aab441e1af602cc62c22f33decd69e5f74da7cabb96e1b32a97aeafdfd258eb  release/kernels/ldpar.by_instr.json.gz
ae9ee5488af0ced2afa9862f48a94e0397b1efc373cc80585afd3c62c85420a7  release/kernels/ldpar.by_unit.json.gz
42f9cda892ea9afdcbe9e4890e0bbe73fb6e35704cafc5edc06d6a4b89d729e2  release/kernels/ldpar.ccvtrace
b945e829534b704e678eff704446bc3a63b87bb211ee18d9d9acee3c33e63b50  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
c614ba5a97a1167cd58e78b294f5a2312969bb3961ac5296068b0859a62f89bf  release/kernels/ldpar.sv-hosted.log
c12b3c82729eac65206f22ce703d465a0ffd7ed13cf5c5595571cc590a91d524  release/kernels/lnorm1.by_instr.json.gz
3126845b25209a4c1680a20cdcc884cab65b06b783bd6ce1120a769543f5a313  release/kernels/lnorm1.by_unit.json.gz
efcf464e144090e64ae218653ea37ac2cab84634616101b6ebde1c3446c673ad  release/kernels/lnorm1.ccvtrace.gz
3380f8be27d9509c0bc98544f76d16831f5a8a89ff4bcc05ec4a33300b52e2f4  release/kernels/lnorm1.log
a8d85811af988a1b9fc00db1517300af3d93ec8e589e403d3b9113fa9e0ffc86  release/kernels/lnorm1.oracle.jsonl
0fc388aa01a8010070ddc7070f00735f99cd6598a2c1282771d67699563354ea  release/kernels/lnorm1.sv-hosted.log
90f1eb03d6de7b244693afce7cb53eb7346a1762f1dd96e71360abaabf5d129d  release/kernels/localsp.by_instr.json.gz
3c82b85a4035feaed566c28ddc972cb41066c936edd1e26ed0c4ebf935b88686  release/kernels/localsp.by_unit.json.gz
7670ac636c100ab55ffac6654ec2ce79ac3d60ea49b2844c1717f84d847517f2  release/kernels/localsp.ccvtrace
7080ec58df0277677ba914e35b56a46589d00081b58d7c81e9d0e4ad171eda02  release/kernels/localsp.log
55e3c9f36e7f7d38c0ddd38903aff4bb4509ae862015c592e6b937ea258042ca  release/kernels/localsp.oracle.jsonl
926528568e0291975500a545f06c346a3ef9b383bc3261b00f45331a78ad7a14  release/kernels/localsp.sv-hosted.log
0c374352144416ce7d81eb368274fa8ce098af21e3e62e2f247b97e393fbf7b7  release/kernels/loop.by_instr.json.gz
e45b597c1cee466c62dd21656fbc06d110c230be5549600c0dcd6a5ca8106859  release/kernels/loop.by_unit.json.gz
210a78057f677701576e4d5c160c9ea5d7ffff77d01233897a34fe2c5e0b67f2  release/kernels/loop.ccvtrace.gz
ab2afe011b356eaa56dbb4eb7eddb1048a485e2f1f2dd3f92afc470281ad4548  release/kernels/loop.log
03ce5920c06c93e93516d8e53c3f7169f14e3593de204eacceffc0b8a3e32016  release/kernels/loop.oracle.jsonl
94dc1d83aea1aed4d2c8bd00aab1e6697b13e215717d348eeb90b979ae2b3f08  release/kernels/loop.sv-hosted.log
37bd22b630e690ac3802f09914883ef65f5e2fbd67df6f2511a053892347a3cc  release/kernels/merge.by_instr.json.gz
c1cfed68ad63fa3e34354552e790e9dedcdb1610af9bf14ab4fe51b64bb2703f  release/kernels/merge.by_unit.json.gz
5469dae68416834962db68d90929bb6a4cb80b54820af20aea0b3e3c4c35f004  release/kernels/merge.ccvtrace
ac980c83910af5eebf08ef0b7f7fffe2afb79d0defd17ac3a06000e6f17c8b64  release/kernels/merge.log
f96d28815f8756b1f5a45ded53e6170883d2dfa10f9eef0d14b8050b1318164a  release/kernels/merge.oracle.jsonl
e02380f53656e871812d92d22805c88b5e06fa1126feb184739c9d6a04c38e53  release/kernels/merge.sv-hosted.log
fd71559a60f7a0145bd5cf3f2b98b611c233aa4d5b77452aa7025ea30fa7eecd  release/kernels/missrun.by_instr.json.gz
158a76b978c61ca6251de372b9c57d9a573dbe723f28bcbebf884737d73193f9  release/kernels/missrun.by_unit.json.gz
f3cdfee887741ca054b7b183a7271e66fe2be2e5c54084846ab6ff4019e13e69  release/kernels/missrun.ccvtrace
8f584f4909d913bfae66c32209b7414b120e1aef24848a070f6b5d3bcec54ab5  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
b6e11e2d42ec57aa90330b8eae8700b833275cc8ae23842a808f2dea22c7a9f9  release/kernels/missrun.sv-hosted.log
301ecd3e93857a6d7b7bbbe98028711131f99cd32b7136a91400bf34f2370c4d  release/kernels/mload.by_instr.json.gz
8a18bb1521e0c4361261a83e4233c4e5d1f010d47017f1d0ddb96b4e8014c000  release/kernels/mload.by_unit.json.gz
a10fa9f83d7d68bf298492eebf3d2a14c7b1867154c6ca0395ff55b4f181306a  release/kernels/mload.ccvtrace
e54f030d7921283b4e8170a429bd99b2b2af03bb33fde74818c320bf82602195  release/kernels/mload.log
8000e477b9a95dfb9f0af964e8346acb9d36f1358fd06ffc4ff7cf599d2b8868  release/kernels/mload.oracle.jsonl
852fccd33758d831113e76ab8e4deb293fa0d8d1e43d1329e70f9a786057dac1  release/kernels/mload.sv-hosted.log
1b2fffe90f781dd93b42e0cdd7705733d09c783eb072ea27e59894008781877f  release/kernels/mlp.by_instr.json.gz
ed2b7d2ebdbcd42a778db60c2f435c51b14db395ea71ec7bf646e172f2ea6f9b  release/kernels/mlp.by_unit.json.gz
7ed899cb29098ef3268c51c9bb6b6b82641c7b5571949947ed47359eed78aa7a  release/kernels/mlp.ccvtrace
cb6b64f0ad5abbdcc1dfa5187cbd4fd82d83124b0b47d1458d5d741038942794  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
44c5c0b93636d62babe73d0ce0dd3ad7f6e6088bd740b3bea9b3b18f576a483e  release/kernels/mlp.sv-hosted.log
6d6d705ad0fc154779c53cec63579ec3403c1a908c6568baef6c46bcbe84453b  release/kernels/mwmiss.by_instr.json.gz
1300dccd0e10e541af490843afec83369b6f1cb9f78219555da0849d68723f7c  release/kernels/mwmiss.by_unit.json.gz
83faa0593b3984172e9b657725d523087fbab9eca4fd49eff01cff027d014160  release/kernels/mwmiss.ccvtrace.gz
bced5b1aa104f7222b53d61f80fc4fbe2f37993e0e3d9eea3c0b429ed2ddc02d  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
fa2ad5ca014ff270ac5f11c900ec734310855977f280948fd9ff7b834e0933a9  release/kernels/mwmiss.sv-hosted.log
d03444534df6f314d6bf00b7fbbf39d6309477b4044ca7793a203b225c099fbb  release/kernels/narrowadd.by_instr.json.gz
47c2ce14da787a20d6d98702b8fc4f0dd7f27ed87f2cf90e5fd18c46fca7ad6e  release/kernels/narrowadd.by_unit.json.gz
2c1dc8cc81c7c71a99fce518a447a9c486492bc7ff39e950743f06d1d7b7eefa  release/kernels/narrowadd.ccvtrace
7f333594f61650923d29edb34c5f705787ac5078330b78eff1b8b5be15b1910e  release/kernels/narrowadd.log
40a2cf629853dd404bb06b4a07e35abde3d12efc13f26ffe28f923daf2994574  release/kernels/narrowadd.oracle.jsonl
a0ae43d3d0c25f2d37de902dfb1506422a218fad8e52665187e8725a031d0aa1  release/kernels/narrowadd.sv-hosted.log
0382500849b01a3f8cfa657d75741c828450211ef83859a7ab43a6a0c3da7476  release/kernels/pgcross.by_instr.json.gz
29d84f7499587a17c0a44f723023852ac4f878bb92f2feff6e6570292d45bcc8  release/kernels/pgcross.by_unit.json.gz
28284476d88e0aaeae346beebf9d0508a7334ff93b84885aca436dcc384d9a42  release/kernels/pgcross.ccvtrace
55df7beed3ab0782ad83fbeeb615024bdff47e1bbb85d3d58f8dc21cbe01487b  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
8f3e676ed48aba698f4885af6db553a472658c2e4f6c58958a18a37a87d2803e  release/kernels/pgcross.sv-hosted.log
2145c8972a9236a4bcc6c323f7d175faf891d68d86cd047d210f179236cf09ba  release/kernels/pguard.by_instr.json.gz
1a8bd79b6f83136d4f36ad21a5d20a60c32bbf570b98c33828ed580194bd7628  release/kernels/pguard.by_unit.json.gz
cc3a4f1b95df41071a1fa14aafee8d6d0e60c802723130a112f42e09f5c0bf54  release/kernels/pguard.ccvtrace
629b9d134e99084273776d61403e458f2bf42d5c7c0a18d66e746c633c555355  release/kernels/pguard.log
690e56f1cb8d97cbf67124b7dff3ad0a90cb8981814cd1709cf0cd0e035b3bd9  release/kernels/pguard.oracle.jsonl
4a99c70ebb6ad1a799bccc9a229aeadf1021248ddeb1b5b70df995a175382e9d  release/kernels/pguard.sv-hosted.log
9d9d50ddbc54d613873bf82dae5ed9540fcafd6346cdc9fb901fc1c90f0956ec  release/kernels/plog.by_instr.json.gz
d2c0e93d134052b12cd9eba55c943e55e13642c4ac463c2e9a5274795b84ae0e  release/kernels/plog.by_unit.json.gz
3892e25098233b3e3edf6ad89d2e59af70fe099e194a595195e823dcbe07878e  release/kernels/plog.ccvtrace
a7df6c2c11296d9773ad1a4a0651a5d70cfb915102832a7c33e2ce55cd238798  release/kernels/plog.log
0c99915e2da60f4670da00504a6371d7d17701d4431e733a3ff8fa98a2030d6a  release/kernels/plog.oracle.jsonl
e0be07add5550dc7ece466ff9128bef79f3a8862a441cd4cc0f3913d74596a39  release/kernels/plog.sv-hosted.log
89db9efc31e3af313a6431c82442aa25db5eb16adac5b8c9b56ee2c78a87a463  release/kernels/pmovdiv.by_instr.json.gz
bbb4e6112b8f705904a4a441a244123b7d98758c6503f0f42ea9e9cb5673a828  release/kernels/pmovdiv.by_unit.json.gz
4cc6d9aabec89f45c0c0f69953a10915008b1ad587b8a11c7a4754ddb5fd5e64  release/kernels/pmovdiv.ccvtrace
c0503997d5926d33525436add09927445cfd00dd28809bcc2f9242e334500c42  release/kernels/pmovdiv.log
7bc646cff6166a51bdce03d7c1b7209e871f0a91d743083a9b910a80bcd0b33f  release/kernels/pmovdiv.oracle.jsonl
255ccccaa5b20a4813a8196d39dd6db1b12ccd9572911a872df2ea81c9c9cccc  release/kernels/pmovdiv.sv-hosted.log
0f07b520c7f5abfe3389521105c2ca0b4f3657e03ed9b457b8ac78d18c64263e  release/kernels/predkill.by_instr.json.gz
c906b78a21b39c27a6aeac3d2361ae59405724adb58effb3065cce2443285fb7  release/kernels/predkill.by_unit.json.gz
30577b0ddfcbdcc735e64e6dc32dd567513f4e05edf17039746c469443695187  release/kernels/predkill.ccvtrace
072a58c6cd27d0fb484432d5a6f6bb6bd9f6a5931af664b4ac28adf804dde877  release/kernels/predkill.log
c7e0520a05c39e38fa15182cb9dce2cb4e69fa6f6ddc5114c55ecf481bfc8afb  release/kernels/predkill.oracle.jsonl
d37212c039300bc41b539347cbee91818527be1d8280fef170c523440fe8b9e6  release/kernels/predkill.sv-hosted.log
7ef9944942d8196b33875e1c6097726ba1c37f7771ad783076ca61b91d99dac4  release/kernels/predlane.by_instr.json.gz
1a5207c4456b15b66b7c9f84bad374eab897151fa24e24cb3e2aaa1d8dcc9430  release/kernels/predlane.by_unit.json.gz
2d166c02a3f595aa980a62bc83ee321724fe0364d749a778a331025fc7e1b42d  release/kernels/predlane.ccvtrace
a9b8164d3ead859378b5281ab7960e39ba68b5fc48343a2a33446d2585e5a2ad  release/kernels/predlane.log
c45f4177b9e84fc8a6e36b13534a0c7636eb30a3f8531847100ce5e23bf404b1  release/kernels/predlane.oracle.jsonl
d6c6fc0c489bcb55d717228e5c724c4de70dd31a4ef44179415d1aae1f13430c  release/kernels/predlane.sv-hosted.log
0534bc61aaefa855db4c8b2e9ce654d3dbddad5ec0bfca4c94400617d779e747  release/kernels/predmerge.by_instr.json.gz
1f7ff08c8e565c856fa7590bb6e5df91d644651ab23e59640649bd6e130816fa  release/kernels/predmerge.by_unit.json.gz
783ae91c0e1af096040eb6eb46785926335f2f67c81a96e702d9a2912c2d7448  release/kernels/predmerge.ccvtrace
32dc10aeb1b129054a6e27ecd63189f36ba2bec8d75a095ea7800bbcb39140f7  release/kernels/predmerge.log
6c737c49434bcd08e3e0814c8b1dbf15c586ae74f7929ba3148ddcee2c62c845  release/kernels/predmerge.oracle.jsonl
f195e2a8e78a44b6cd1aed32419ee4f1c53f72837c8605efae3c74c17832e452  release/kernels/predmerge.sv-hosted.log
2e8aacb495146d1d9d40a6641f8a570fe777a1f1697ca95b244bdf2af63be394  release/kernels/predspill.by_instr.json.gz
36e96528e37bcd603bfa78fb396c9dfd147ead935424d372b5cb94bd1f1f20f9  release/kernels/predspill.by_unit.json.gz
925808c2e892f4736cad3a76f1492aa33b77573fc4b1a42a51722d70d7b717ac  release/kernels/predspill.ccvtrace
614dacc7c3baf09e5e971680486175336666417e97c8ebd980a881eb25f91403  release/kernels/predspill.log
b7c84c6478117ffa0f06da0e6ad1e4628e2683426a7911080810e78e06a5242e  release/kernels/predspill.oracle.jsonl
254e20d722d61b7b5774d5a545dab707a51440a3a8f19f8a050898e48d75a441  release/kernels/predspill.sv-hosted.log
e400cf9a94b211eb78ca3c6f8d481f48a81e83e71e395a3febf024637c571c9f  release/kernels/predswap.by_instr.json.gz
44e7ef1599d52c6dfa6873a6a1526a0795ffe793a70bfe151a4b1676901345ef  release/kernels/predswap.by_unit.json.gz
5cb753a04f37ca2ae2d7d5b13beb8001a517d0ad7fe5af2873d7251bcb829dfc  release/kernels/predswap.ccvtrace.gz
ed6aabbf295afd66773bee9862761574dcd18dd64f2f02496f8c5898de07b508  release/kernels/predswap.log
a6d4f7ed517553816d889c7c9eeb6bcfd1f6c973fbf682ecb69f3c2de619f7bb  release/kernels/predswap.oracle.jsonl
85200f3585cbe32a74973ad5a202072e344d547bf7a157fd0a1915a682adc161  release/kernels/predswap.sv-hosted.log
1ffbb9b5c8c46db1f40c203409e3b3de670f13f813b24a550949f327c490c876  release/kernels/privwin.by_instr.json.gz
07a39b567a131de92a5eac0d3490cf0ba1164e4d06fffd9fb9eb7f2e81c6985c  release/kernels/privwin.by_unit.json.gz
0000bd8d99411736ed7042fbeed0be2e61f2565d1e64489dba5dddfdcaa9050c  release/kernels/privwin.ccvtrace.gz
aee3c3630b9d50941b6ca1bb0ce8fedaca5695389853be9cd0e4bc029c70e13e  release/kernels/privwin.log
861f686fc4480363472908d679d8815e8c957d768e7ab32c826930527b0fb7a8  release/kernels/privwin.oracle.jsonl
357fc5a592cecb0f60c0bbec69a0d7b4b31999d38f0cc88ef0c0c4ab041f8847  release/kernels/privwin.sv-hosted.log
02d99babac524546e0e609f883f92165881dadc3609602192205810c3a821c26  release/kernels/provswap.by_instr.json.gz
70cb3a87c376e5d220ef85f35d76a8dca48d6f59110a6ea1f9d3f1c370384abd  release/kernels/provswap.by_unit.json.gz
5f4522a51651dcede680bb53bd3d6ac40cb23a22b0476acab3b9c2652e2075df  release/kernels/provswap.ccvtrace.gz
dbc8e708671fc1c0496959494cd2ab2b40455548a505529054f6aa79f759a2a8  release/kernels/provswap.log
c9c32a793d54cc7401477f582487f7e8b345b2669a75337b8d6327120d98e5dc  release/kernels/provswap.oracle.jsonl
d8cc76720dafb92f8c00d683a943a629903dacbe6f77bbe86de21c9c25de574d  release/kernels/provswap.sv-hosted.log
f351222ddbf93e02bb3cecdb64142676440781409b9c28f8c1ae2815b1f0323b  release/kernels/retmiss.by_instr.json.gz
ace63add32585435b0c9004eb8fad0a5d7029ff3b1fbaca164e1693c53b7a71d  release/kernels/retmiss.by_unit.json.gz
50ba141362b109ea5884bd7518f584de79ecffa7f94102e5907b35d82198ff79  release/kernels/retmiss.ccvtrace
37285c4264727590f63373e9c6c5adea28ecc3a84d2d3e099d72ba8cd97a6b92  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
fa02d8331da215a856f8ed6af186c6f2d6dfbc7a0819354af5e8d57c2fe7d80b  release/kernels/retmiss.sv-hosted.log
6e5f8578b68629165dfe49fcb7d16aa4edb5eb6eed85342f318140770451a48d  release/kernels/roconst.by_instr.json
ba2fa3f8075f9925b8c3913dc345411ad329e6a060ada590f8f211c0c14ccb2f  release/kernels/roconst.by_unit.json
bdef55a949332eab243ee31240e0f2283482be450171455b624b4e7e1b359799  release/kernels/roconst.ccvtrace
91acb36e95401cd01cf2849a09143e4883f86f2313620dd7abef67a0e6b9f455  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
3b0edba9095192003db72e95461faf6ea2a28843a7cafb4f65d9ab798c44d476  release/kernels/roconst.sv-hosted.log
82f299987c9550219ec7eec6be8a3a6783ad8d3a3692b3d8157a77e2c584876b  release/kernels/rogated.by_instr.json
d885d4ecbf3264f79c7810b919fa97fe98be774abe94ffbac53027c9596f0d71  release/kernels/rogated.by_unit.json.gz
7c18da659c064579b82db4b500aae6fe33a58c7f81ef41dd635c0ca4f4d4e7d9  release/kernels/rogated.ccvtrace
39bd70729ecf79219455d0239d8adebfe59e1c8d28cb94fcdaab335b90042678  release/kernels/rogated.log
7cd02bd4cceec5a044d6b4d6a80df1e68ed0ae71b0b2a953143636d5b809ea6c  release/kernels/rogated.oracle.jsonl
2732f53dec1931abb85246b53f078a23b717ec472adeed7d2249e70254839ca5  release/kernels/rogated.sv-hosted.log
4a2f2975836016d7bdb35682784e80bb07d725e54636271736b05f0b2997a5c3  release/kernels/rokill.by_instr.json.gz
7d394a8a4608e293f4497afa684a135791e14525258515351185c447130c7c98  release/kernels/rokill.by_unit.json.gz
a89f6053d39ec715b167a2114d0dc2e18918ea6cdf5d22ac221c34b32d4e2d16  release/kernels/rokill.ccvtrace
8a78698169febf1ebb2847419f86e3159d9527df78f544614da692e0d8ebc541  release/kernels/rokill.log
94efcef96af469a512d346ce61623980fe86383188eaebd55120f716db596f14  release/kernels/rokill.oracle.jsonl
67f501e0b495a2200e1ac4c458eff4e7d6d998cf34990a4b006233cc953f56ab  release/kernels/rokill.sv-hosted.log
53c0dc303c4589a6352314e3e3d9bec5d0017178f7676fb4a35a5c1056f41cbc  release/kernels/rokilllane.by_instr.json.gz
071d0e31401a9736b4045907825056712830bd2ab60e95eaeb27d4bd107a372a  release/kernels/rokilllane.by_unit.json.gz
34623b40d2bb76043b76fe200a9cc08251ade5b239be32c5ab92896621f2f85d  release/kernels/rokilllane.ccvtrace.gz
522cec1c26921603479a253f494ee5ec41f40343e3158c306984956751d8c735  release/kernels/rokilllane.log
f5ca6e666eff2f44894df74a291b43b3c0e7be0a63a47d795fdefd7b22016f45  release/kernels/rokilllane.oracle.jsonl
4955433a0929ff2e3a845080e74cf588042373b19eddc83f1f3688c5b591d3c5  release/kernels/rokilllane.sv-hosted.log
ae9619167a2dd98b9286a250f87f35a64364c73bdab33889e87370785f3d3eff  release/kernels/rolaunch.by_instr.json
51fb3ebaa9456aec17484b8188b01e8583a56005b5815e53ddf29993fe2eea4e  release/kernels/rolaunch.by_unit.json
70086538859890b1162112569c0c2010c61780886c0a945d29af5270f1884a25  release/kernels/rolaunch.ccvtrace
6c0ae7734801184a0682f418354373d427963b3d5affb59ed143f671aa179b56  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
b9909b6baafdabe0df2d45e830c8b5c4f24b1654e1992cf2a469018a60e4a09a  release/kernels/rolaunch.sv-hosted.log
6e5f8578b68629165dfe49fcb7d16aa4edb5eb6eed85342f318140770451a48d  release/kernels/rolimit.by_instr.json
ab039edd63472053e2db785c3a12c25cebf6ee9b13ba6b90263437cf50ee0751  release/kernels/rolimit.by_unit.json
55c7fbd5b7e34cb6c174bbac1aeb74da30a909bd71cac602746d69465ad2b0b5  release/kernels/rolimit.ccvtrace
981d627a93fdae26e48734996198162095f232e36c13ae1ed1df79a336513f76  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
2dc18d40ff7c657527d14d6410de408039e09d54f3ab91476a72d3972200684b  release/kernels/rolimit.sv-hosted.log
75f10ce3ec91733d1db70312fce5e895fd9e5a164b037f43dd956dd44d2901c1  release/kernels/roload.by_instr.json.gz
42840c5751b027a64b4b0d9789cc1f5691a20c71193bc9b019550770cf0f8c73  release/kernels/roload.by_unit.json.gz
6c7b58dbe40afa08753275e70b066f99233788ff841d78994330ae55c50e17f3  release/kernels/roload.ccvtrace
82293274aa5cad85358b41a2a0b29296b2d787279687bef952573084b7b090d3  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
fd35b836e7865836cb560e43862d89d7a8adbdb6bc9712cf5575bea675d4ae1a  release/kernels/roload.sv-hosted.log
b5486f29e5949fa0081ee8ae4e10bd3793b4f90fa646cff756dfed65e4b04790  release/kernels/rope.by_instr.json.gz
28f3cdc0b6c543f98243cb6276f0d91809eddb08e88f74ac821fa6d8f4e4bc02  release/kernels/rope.by_unit.json.gz
9e2cb0236d18bb805c86bd33dabe7a9332707536800dcd38dfba2b487c533739  release/kernels/rope.ccvtrace.gz
e37431024c2e185e512ba9aae4e3ae518147cba2e85f3dc003146a18081543fa  release/kernels/rope.log
d55f9efae392dc8877c102c01c0810e7654b666b6ede386328108164c6cf88f3  release/kernels/rope.oracle.jsonl
67fde5fd4cd0c56ed09e7f5ee4b0d5cee3d99b33d34b68f39c28b2ff08de3fe1  release/kernels/rope.sv-hosted.log
bec5bde718a8ac27a928b3a5ae617427aae741f88941bf3d54897e92b7b9493b  release/kernels/ropediv.by_instr.json.gz
a5be4d45e7a06833dc41a173ddad3d8c68fcba71c95006ada281303a1e680122  release/kernels/ropediv.by_unit.json.gz
cce47aec684db268d7ff9a2e749b43def0993692fa4e3a9a3f09de36e6ed1129  release/kernels/ropediv.ccvtrace.gz
ece3c4fc8350aa444dcea738afc89083e65a6b20fd7309fc480e0ab688be218f  release/kernels/ropediv.log
10c0ec6ec18b7b44638c790033109198c079d07c1537bf193353ccedd00a920f  release/kernels/ropediv.oracle.jsonl
33cb04e6adc14eed02d920f1bff267b528a7cdfcc8bcab3ed7af4ee5cd46f172  release/kernels/ropediv.sv-hosted.log
892bb696e3a4d4537cf06bedf808a23fd25c05e528070878690c9d9565af3ce5  release/kernels/sel.by_instr.json.gz
cfc0e8d6959ab71118157979aea7e284d7387b39bc3bc118bdf6cda2c5ffff24  release/kernels/sel.by_unit.json.gz
d085c83410711d4cfff3f647fc8db7a2c03a3d49975c1a28b2f68b716b559922  release/kernels/sel.ccvtrace
969cdee838fa93387548f30ee17045d69cd7df7b1aead627372a72a2a73e4549  release/kernels/sel.log
87f6a81e8afa004c8039bf2f61c90176fcf29ab29bb17ac44aa016a5cc8438fe  release/kernels/sel.oracle.jsonl
d877c56d65b118f162c5c594e6c84352f9b54fe463732470c0145b2ffc5ca35f  release/kernels/sel.sv-hosted.log
ef1b1717254942f80234da11a22f7cb6b834165e329b5c432653b492883d696d  release/kernels/sized.by_instr.json.gz
3215c074259ebe5e1c3327708d757a93230971a3acab629f74d5e88a2b87b3ad  release/kernels/sized.by_unit.json.gz
4d23d07d4e38214641139e8fb6ad26014cb07209154aab12b0178dbe66711a32  release/kernels/sized.ccvtrace
e01919c1cef438ed6bc5c506c208555d732220e844566a45b7c86846322f2c8d  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
4758a513962ea0e3eec3ee07b526f64951432f38a280eada9a73f126ac8fb946  release/kernels/sized.sv-hosted.log
7fbe88852f76f25caf08ce2564b007c28e3c556435404494c11e26e795e91f84  release/kernels/slotform.by_instr.json.gz
c87a4576d53ff926f4787b8828c8479fd744a3600406a28156d24867560dc2a0  release/kernels/slotform.by_unit.json.gz
36a9f097f75fe7efef841284f16d284522ad19545f9d6ba02920d5c25aa620a4  release/kernels/slotform.ccvtrace
100f7faf9c1af7dcda0314584aa84e7e6216818d8c29fed93e719e6cd14e53cd  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
2e9a476a3f97fa5466f20692a8e983180fda7edce2afc834a2d670c061c663a4  release/kernels/slotform.sv-hosted.log
049d985024bbc00afa91fcab431386c34699f2cc35073d03b175d6e067658f3f  release/kernels/spinwait.by_instr.json.gz
b580a4043c90e81166b49c661617cfd0602fec74ab4d2ea732823e0a5401e39f  release/kernels/spinwait.by_unit.json.gz
5d979995c4193c2f613f05877d82ab7741e1a28944db5a5eef32ba0fc4ee0709  release/kernels/spinwait.ccvtrace.gz
a97a3b9269dfc80f5191c01f2b2391e37fd7e608f596eec457524e0ecd2f74f5  release/kernels/spinwait.log
868920637236c878b33779bd450439466fc3626996a3164573dc11d437d5c709  release/kernels/spinwait.oracle.jsonl
caec5e744905f7cf7a8623382ae0496c2b843e87547facf7cb3c122ad229bde0  release/kernels/spinwait.sv-hosted.log
6d3fa2635ffe3b40af968f1cfdd73cbc4967b7e03362373a2c0e83a14351cc6f  release/kernels/spmbank.by_instr.json.gz
377a5815456be6a6b0b7b1956ec02bd2bf2eee63ce684fc6f15fbb37143dfd7d  release/kernels/spmbank.by_unit.json.gz
ebd55413b8676f1e32f5f88f7cdd471b5da027c7c519353bf3dd67c345febc54  release/kernels/spmbank.ccvtrace
e1870bff4cda79bb42e2dae0363988dd73d8016eda4069ae513ef3366ed6d128  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
b03fd71bdbf731fb7f7063058405b68546cd0bd2b6458ee37b1591763d4462e1  release/kernels/spmbank.sv-hosted.log
01e1a4ab845c5ef6e42324363ce350b5826b494dc01abf6a5cb1a93a4e30bbcc  release/kernels/spmlast.by_instr.json.gz
300b02aab979c756fe2c89aa9e7715129be1e9490166588efa052ebb4ef8c315  release/kernels/spmlast.by_unit.json.gz
65c77eebcc7be7f4eb3329a72055b0f85d489eb219ffefbbaea54b18d62fe118  release/kernels/spmlast.ccvtrace
ed9fd59697397d8643efebf0781c5fb68c269234e388f6be95a822488b2d07fb  release/kernels/spmlast.log
058bd26df96d7abac4295d031ab57caba454dd288a7dc17e70f3a95259914bff  release/kernels/spmlast.oracle.jsonl
7a176b03cfd22c1941f246ab2445d32c2a1a46555835e2429544bb10f4fdced9  release/kernels/spmlast.sv-hosted.log
6f5246101a5bba1082021a93aa045688f24e9b95911a51bc977c044dda9ee590  release/kernels/spmrmw.by_instr.json.gz
d7b0f9c706bfdf6aa79ae9357da1df3404d017ab486cdb3ab21c8f289adae593  release/kernels/spmrmw.by_unit.json.gz
bf10be79973162f19e232f3c3f23a6f4df1e93636715322e7d6fb9bd84163512  release/kernels/spmrmw.ccvtrace
478d0b69e4079f30052382f0eeb7adfaff4e9da00da6b46701841d6195b340bc  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
5435f560432f6662c7ecb21cc833a8f0e26860c076e4f87ca5412d1dfad93b23  release/kernels/spmrmw.sv-hosted.log
870207ed0502ba53987282ddfe9f590f0af4fb69ceb9af26a0aad7a065f1658b  release/kernels/srd.by_instr.json.gz
8620eee915607d76892c0969d190d28fc9f618aaf0c4333e190d46df9eb30517  release/kernels/srd.by_unit.json.gz
fa2a6539d1545be5b8819e14d5349fc657c689c7952229525a79e6991f0cfa95  release/kernels/srd.ccvtrace
4ffd93957c253941a8daf3dbd0ef8967439bf8803591b087558eaf9530a33e24  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
8efc331ecd72b2d3269d0fa6e0c5dace2f94bfcc963e357874464478ab4f4f27  release/kernels/srd.sv-hosted.log
454d2694ee537b42fb1f014a87ae161cbc40ec97adf24b2e4409780ae0635361  release/kernels/stall.by_instr.json.gz
a91268494ea04351fd4aa43baa9e3b84c3d5e5be64ff7a10d5f938bd8b22a88c  release/kernels/stall.by_unit.json.gz
24ed72102e860f4e0ecc2fc8b253516fb788e325f7a52c153abbbaec7e5b90f9  release/kernels/stall.ccvtrace.gz
bbf319b41737deac97712c9c75852bd9f8268d3ae1c4367feac2cffbdfc0d7f3  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
0b94f2adda913fbc433c6d78fc38204291217ce334d2fbe9495c9679216e8037  release/kernels/stall.sv-hosted.log
b127be57322b2dca8c2a7242fb7fb9e26d1021185017d4ef78b6365c0775e9be  release/kernels/stream.by_instr.json.gz
ae60c99c051a596c13df79d79bdaedd4899522413e7eda14c7ca24193a9b538b  release/kernels/stream.by_unit.json.gz
647a7c10e7ed9e483ef08883dd89ffe539803362536a5f91881e743afb7204ea  release/kernels/stream.ccvtrace.gz
98321d3d9bff12b3a3cc863a1af15863e5fe67dfb370807c664c83622ae38db4  release/kernels/stream.log
889029a6efd1eb4fe5ba22a085974ff59107044c44255cc3de5c186597612098  release/kernels/stream.oracle.jsonl
99332fb0520a619d3b0d070e72b16f66f13528de160024b1207748f337e7ec84  release/kernels/stream.sv-hosted.log
52da04c937cb6af1286fa05b9567a159ed779fc53fad7ce631ff9c30188fcf0b  release/kernels/swap.by_instr.json.gz
3118515a65e753089fe6d556c570f840927f50f41f4c320b9e6fe58c5d10c7ff  release/kernels/swap.by_unit.json.gz
87b98f59b9e8b15e999ffbbc5b3775184ecaa0667ca16d7fb4731b888110d644  release/kernels/swap.ccvtrace.gz
100ee831d485e6e6e2efc53f09e2bcf3539e665a7ad02a7d2b5d1f171ab1db0f  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
6cadb4bab19186a46f9522f5e23a0e7c888f6cf56ab07cf06fa407f20f630d9a  release/kernels/swap.sv-hosted.log
043d3eaae220170be4ce4a200e60607a2e9d1382961b079ec11d468a92bc6271  release/kernels/transp4.by_instr.json.gz
b78eb3a459717881f42102f516d5fde320aa07c91f89cfdf56f48758afe2796b  release/kernels/transp4.by_unit.json.gz
0ffa55bd98288c263826110e9ddc71b9a1d8c64ffa15e289c46087e607445671  release/kernels/transp4.ccvtrace.gz
cec3d2fb411dfa956da1965534094e2f5bc2c67834daed0d913b7c38e8de9b75  release/kernels/transp4.log
06396ace3ac19677fd39c700e408606e5bdbacb24997d663bbe8872e63dd74fc  release/kernels/transp4.oracle.jsonl
b834b5653374ea928c06be1a5ea606315409c705e19fa0c81c7407e0033ee3c3  release/kernels/transp4.sv-hosted.log
21e16fb9871de8c1444dba623878e142c5cc486d973b8397581a288dbc5112e0  release/kernels/unal.by_instr.json.gz
f0d1734d0b8c2901c984d8c4f6c31ad43e9f9a44c9c864d876bcae401b92448c  release/kernels/unal.by_unit.json.gz
dca1fe3226b44576b35f35941742a45952221ba2fcf76b7559fe667c0419073d  release/kernels/unal.ccvtrace
0f1ba78ccd4e9151f7484f15c2495e27fb604f670d73921b6e5fce04cc4e2489  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
d45502ca18de1e81531e854eea09a936c48cde3dc257e45f644afda0e9df8646  release/kernels/unal.sv-hosted.log
33cc760f39ca3f40bf147bbe889741225b510c6bda20cf7a261b2da0d2eaa7ff  release/kernels/vadd.by_instr.json.gz
6c99055a5132c9a04ee7f1d5c4bb52803c17ae847beb36df133d66cea39e4816  release/kernels/vadd.by_unit.json.gz
de4607626a94592f71642b10dfc7b1154a0adf8c2e537b56f5a7792068a66f3d  release/kernels/vadd.ccvtrace
fa5ebdfe87e4a274a4ac03321026e4ce6832636f3202a8938f739b3369b3c7de  release/kernels/vadd.log
0276b6d0611a4bbcdc004ab3987214aea138245bc7217504147331689a9c0880  release/kernels/vadd.oracle.jsonl
3a17c2628cf897511750d557cf4bdec8ecf7500e194b7e7ffe90f4d8f96ebe7e  release/kernels/vadd.sv-hosted.log
c82d82e6a80f0119a5b92fb3362cf476d69def2c7a458be7217e417115529dee  release/kernels/vadd4.by_instr.json.gz
6e5f7052ff63afe60c38073a2f935aeebff602e8f19ac6a56b43d6eedefcc56e  release/kernels/vadd4.by_unit.json.gz
621d784c39c04dc15046cc37e7de6917ca39690e0e8c4d571abae68e4d31c18f  release/kernels/vadd4.ccvtrace.gz
b45e36af9791941f51f37b8841b3c49c6e42d6a60c3565eb12801fe714912917  release/kernels/vadd4.log
225aa18fc9f38aa9ad615aa11de254337d59fa705877553d873062c68366e0db  release/kernels/vadd4.oracle.jsonl
4c4071a525873176a05f6bf2476327a86bff922d2e9de099f8372a13c786339f  release/kernels/vadd4.sv-hosted.log
355d43b4b8441cf508c9d703f99020f63a5fa03b7af46a2f83931356f209daa9  release/kernels/vadd6.by_instr.json.gz
facfec257ff7292dd5a9a78adf4fc9c20b66e596f4d73e7b73e8758464670bda  release/kernels/vadd6.by_unit.json.gz
f4c0ff126b546b0d7fb9a819d6ad2ee4b02006fb117f396bdef2824577327c1b  release/kernels/vadd6.ccvtrace.gz
7d4b9dc38416320d549755e534e1db01fdd30796acfe1ffdaa9eb83ec5d21b0b  release/kernels/vadd6.log
10335385a8b6359c5e8310565561a4a5febfe318ef4ea0a6e537be2d372c54f4  release/kernels/vadd6.oracle.jsonl
f981cec53d4e436362ba87d60c713a3116f3335dd0ae3d812395f77e3a8969b3  release/kernels/vadd6.sv-hosted.log
5e84f205bba08a9bd0cd5d13e8a43390529453d10c4199beffe432b29e70a3d6  release/kernels/vaddslow.by_instr.json.gz
97b1d989916abaafc85627759453f5d7e05e3eb48a47336ea96cd660689a8da0  release/kernels/vaddslow.by_unit.json.gz
525f733ce9b588c63bbeed1eea7a05781418b611fc9538546076c6543925579b  release/kernels/vaddslow.ccvtrace
725c1cff74a95f9c1ead8e1cfbfe2281f9173ae61e313a418f70604c0e040cdb  release/kernels/vaddslow.log
e9e6218e8b8450e9f9ff6b39d659c994a1e51c527a0c5bd10d18b5658ae0e344  release/kernels/vaddslow.oracle.jsonl
37f06e7572e60a67d16f0b6fca35cf194ed92b6d1950939a42ecd6c19f7b7750  release/kernels/vaddslow.sv-hosted.log
0d8c037d2796f95f46c8a2c818a3c7ce4014560fe290222af96e554606b0c5ac  release/kernels/wait.by_instr.json.gz
38165439da5409fffca07cec4c940ea84854bd976a5ab634fc34ff5873dfffec  release/kernels/wait.by_unit.json.gz
5db1966a592b0258f5103b4fd752f4981e10a722bd8826412fdad626c55762d5  release/kernels/wait.ccvtrace
b1521307759b82a72d2020b0dcf359d8c33cdd3423f7dbe06b059feee3f6a9fe  release/kernels/wait.log
46bff9939226d7f376386643de9a666af9b273987501b55e98f3e3efc1bbd2bb  release/kernels/wait.oracle.jsonl
0c0e8e4294a052dce95ada86a11adb7b7944dac00f58e3959ba6f417ec584e5a  release/kernels/wait.sv-hosted.log
6b23e58b3589a69c171148981166bdbe0fe8cc4ae2c8e372a31a9ac556c48b9c  release/kernels/waypred.by_instr.json.gz
8573190f7246bcbb844e0f336a8aea636109a4e1effcef843852c12d09c50fcf  release/kernels/waypred.by_unit.json.gz
83e418066a14f9bc1501f17624f7f6dc655ceccab5bb82f30f768cf36eb4e6eb  release/kernels/waypred.ccvtrace
126bd6eede66e13e125087d49ad421fa0ec25b49bac3264396a0c03d5364ee06  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
b79a7f9e558960769f8ecd62942d2827066922199a6289a5d1f4860ab7132e32  release/kernels/waypred.sv-hosted.log
d68efb148af1c6c4dcfa79bcbf803040a4ce0f637de3abf2113989c013abf8ed  release/verify.log
8e9fe337d148c87988221bc367f18c87982f18a3aec8018ce33a2694cbcea9e4  release/wiring.txt
```
