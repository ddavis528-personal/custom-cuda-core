# Snapshot snapshot-2026-12-16-aa073be

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-b38c7f66-le34d0` at `aa073be25965a160a9596fb027e9b3fd070ead08`, and this branch is rebuilt from source by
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
| Source | `ccr-b38c7f66-le34d0` @ `aa073be25965a160a9596fb027e9b3fd070ead08` |
| Built | 2026-12-16 (UTC) |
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
f97b7c324fa3f36e2d84d22abf6d8a56d70fae19e453af81de4ac5fbd03e2662  release/kernels/addrhigh.by_instr.json.gz
887a4d80e9b582ba0660f3c8bc1868f8590d2a37df554b2105fbcb0eba454750  release/kernels/addrhigh.by_unit.json.gz
4e33e0ddb35819d4ce8d47198a331f5a3cac924623252708edd4ee3f91f4df79  release/kernels/addrhigh.ccvtrace
ab0d88b2e7161bc00d77aab9c0b702fca4f851a8c6bc3b73afdc236ec2acedc5  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
5f4517206d13cc97d2ba46476504ccc61d186a68b3fc2fcb41cdedc683f3c6c6  release/kernels/addrhigh.sv-hosted.log
947f11e0e7acf1bf2c2cd01f383f8f318e499cde49a1021cd1c6bab987512d72  release/kernels/addrlimit.by_instr.json
8beb3bd2b999a3bd54cf5f3fe67d72e0a2c393e6db763649f32f36cae2679f1f  release/kernels/addrlimit.by_unit.json
73a9200e6a7c5bdd478d2e97399f306387b6fb3e96a828d733a0503b8a3f90dd  release/kernels/addrlimit.ccvtrace
d15003dc4bc894ef623aaf0ac672726c1e2e8c8a1fdd673af070510d3c66ea39  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
ce0263eff5941c4b99d158c7488a702dca0b1bfc963601ba7bbc5af0fe308b92  release/kernels/addrlimit.sv-hosted.log
08e44f8596cd18bee77cc36513f44cc9fbe3483770f72addcfa2f70dea53ad72  release/kernels/addrneg.by_instr.json
55bf13c326ec167f75410478b83236d33a1d359173e68f8b71f6cbb4bec04b23  release/kernels/addrneg.by_unit.json
175db49c72637676afed077fdbacb2a110362eb1e6a9069bfeba7faf9de0b0ef  release/kernels/addrneg.ccvtrace
8fc8862272be21ea0e15ec00b4615de4aec0b3e44c533a60019e502f2c47a47e  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
a368cd0ab088d68bec7a218dd51db03ee028eee22465780c3c26b91177190748  release/kernels/addrneg.sv-hosted.log
595ccc20f4ae623df81eaf5482fc1eb7856a71863023ccd5c007e3a27e043fcf  release/kernels/atom.by_instr.json.gz
0f0255335293e500c0b2e0dd78366804104358fc53eaa9fb99cff47f9092fb74  release/kernels/atom.by_unit.json.gz
6d752bde6675c0b75111503b876b3d0993cb546342e8e926f617c49d85427b92  release/kernels/atom.ccvtrace.gz
0d720359e29c13ec050f755d3b10adf89b49d44963e8901bf021bc6ffe03bc14  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
3d1b752f145b5869d12de1a73284bb0727fbb84c4ef0f83b22f760dd1fa86496  release/kernels/atom.sv-hosted.log
004b8762d50f3b095aee0c2c34028e143ea482b1971bb0649c04a9d527daa749  release/kernels/atomf.by_instr.json.gz
ee0586db762d77b60711847a3d77737276da0fe2c79ddf0bd7a56edb1699677f  release/kernels/atomf.by_unit.json.gz
6c361d3cf10972cd302659d0d406a96310f1b702d57154ee2bb9e9101aec39d6  release/kernels/atomf.ccvtrace.gz
3542a319e9bb26973204bd44dfa087da15121425f4e034d00365d6f53f28ab0d  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
8ce16fee53f9228c0109d51cc5ef725da7332853960d227bd15a04f0cdc9d1e3  release/kernels/atomf.sv-hosted.log
f3972bd72bd01d5f9e8a93c06810e4e3937524fd7e34f690c240dde72eaf94cd  release/kernels/atomkill.by_instr.json.gz
8cdefee95b1c0ca60f93d674ab5043f2b74b994c24296947414482fd422e415d  release/kernels/atomkill.by_unit.json.gz
130cf68f6aaae0f2f1840391a893a3b009cac52d83b14ecb65325d66b7aaea2c  release/kernels/atomkill.ccvtrace.gz
534f1d3a76c46d260f264ede911c25cf0de143d07c291329eae5be812a3c7bda  release/kernels/atomkill.log
af49c708be9f10b75777674a665ac2bbc0e60939fc65ac2cb25ccddd030125e2  release/kernels/atomkill.oracle.jsonl
701a10ad48f74e75117ee97176bcfc527c0956607e0e249c5d35c4f31cccd3ff  release/kernels/atomkill.sv-hosted.log
7605ce5dc61fb8946b349e40e495b9224ba0b2b81937481b37becd2f3f18af24  release/kernels/borrow.by_instr.json.gz
6696916372b53737a15b0eb5ad9ea8b580fdd6165adaaf12dbebfd249599332b  release/kernels/borrow.by_unit.json.gz
a88c2fe745efd4b7e44c0c6a5e92cf159aa8a61da5c775b770a4aa22b156a3ab  release/kernels/borrow.ccvtrace
288a1312e922fc6e7ad2a3a2dcdc31017b1b99c26e686fb841d75f3f9ed4d9f2  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
f46b6b9c8751d1a822e5a9780df339ebc4b9a0a7c5d3f0bf2e3d7ee62ae5116e  release/kernels/borrow.sv-hosted.log
03e0b9737ecabce3cb032c9ebaf869f9cc6f70691fdea9e2d7a346760bb29171  release/kernels/brs.by_instr.json.gz
47736ffb968fbb90ef4e019757b1c37c0307ffc98f4548510b7cce24de3c6293  release/kernels/brs.by_unit.json.gz
8813ede41568cbdb4eb5717b5fce69fea6e22699db9b200a83d584f08b9ce56d  release/kernels/brs.ccvtrace
21ec48254058800a003fd3fc43a8d4c9af8ab306a6fd11e7a6bc89d2da9b8799  release/kernels/brs.log
e3c1cb3379580cf1aae44e8ddc8e846ef6fd661a573cfe0a8d4444b18a14dc56  release/kernels/brs.oracle.jsonl
f4bb3d928b238834d46d1a5150bda699476acfecac08193bf5af54e184199497  release/kernels/brs.sv-hosted.log
a81de0d424c4ade55456aa075b72bd38cbd77a94cfa23410b651a3a9cb748562  release/kernels/byp.by_instr.json.gz
c1a58a134ed55c4192f0b017ccecf61a83f85a01dc8a03879b0c1415574dd215  release/kernels/byp.by_unit.json.gz
1bb9622935c837f80e7e0d8c8a558f99ef88959724ef31fe3f04b5fc182dfa83  release/kernels/byp.ccvtrace
08e7528bde93aafe41cf8f68491fe3285ff848f6c84102227990ff9953509a40  release/kernels/byp.log
5a03dfa4f3603fef49f1e3639e74e34152ca3ca5ef8e41eb959f8323040fa2d5  release/kernels/byp.oracle.jsonl
4722c50e68e1a7e9b4822024f20185edee67683ea2fbd5980d6652a13ef30f12  release/kernels/byp.sv-hosted.log
8f6ad3b7ed9c378553413b0cdd18dd9b2ee225dc631fc437e90832607e3327a2  release/kernels/callret.by_instr.json.gz
12e0b22832850212450be0b8b7bfbdad104b1530b901429b2b2d7f341a6f022a  release/kernels/callret.by_unit.json.gz
9e1c7bb57260cc7d92a8d114027ca27647094af3312354600001be2e81d6bbbe  release/kernels/callret.ccvtrace
7b84244a316cdf1fed866190923c6e9af8e9597268904445d6503c1ed118c739  release/kernels/callret.log
9b1d1b50b527f732362f837250aa2f26dabf3e76e16a4794856ebd8f105635b8  release/kernels/callret.oracle.jsonl
103ceefa12ca59938ce299ad69fe3d26b245e6696b3358a60d1a856617173805  release/kernels/callret.sv-hosted.log
9df186a378f6cb7ba133d60104d145aaeb0f96cac5c20fd326f1856e24e8a38c  release/kernels/cas.by_instr.json.gz
455d0876feb4a9c62fb761ac8ef8f4556f72c8ddfc7db0c95bc927e785901c74  release/kernels/cas.by_unit.json.gz
fb048d85eb34001b89a2a0af2640a42486c8311eb9a51b5521c934bb10203ffe  release/kernels/cas.ccvtrace.gz
3af9d8fa00be3b503811e80798b2aa8f2441d57b0534ac6fab196e3c8bc99bb7  release/kernels/cas.log
0ab31a9443336fe5d08e1a5fa5fcba3bc279b19022f7c5007908d39d8ef39536  release/kernels/cas.oracle.jsonl
d09f36859f3ac10e6e87618f34fd35a5d9a227a06ba6df0f6f41ce96b04d544c  release/kernels/cas.sv-hosted.log
cd3dfbd05e51f8d250fcd94f90068b2adcd5402a80981711830a4793d9c0574f  release/kernels/chains.by_instr.json.gz
800f17211fe73571860d147187836d90a47d744c23b59121880fa8ab09cf2a2e  release/kernels/chains.by_unit.json.gz
14fd4bf4c1e14385b89160428fc55dbdea70d882d3f5a76d21b0fc903b305890  release/kernels/chains.ccvtrace
dc24c299bc14c049765dfc440a3095bbd0fa9e699f97be238b5161e1471cbd43  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
2c1f758b7d79d935770bd4ace43c718b937754ddae706bb3e339647e9264d432  release/kernels/chains.sv-hosted.log
09b577795e4186ea368d107ca0285363fab894ec6f22e87481af51f4b4ea1b1f  release/kernels/coll.by_instr.json.gz
e1d6b045797e50d55850948d35d0f7caf1c2e858dad467ce6b3e4342528c11fb  release/kernels/coll.by_unit.json.gz
dfadf8b6bd02f8ccc2dafd8ffb323a3d2734f8972252639c6483d62a97d13b2d  release/kernels/coll.ccvtrace
ab54ad52db367013ae28cfb0db283572d047b1ad6b3333497fb95d9bcd67afa8  release/kernels/coll.log
dd718d23c88df5dc7d92b055d8542865aa0e029118486af127312a8a578cfcbc  release/kernels/coll.oracle.jsonl
06c0dc504ae07ed9ed6a3d60216d83fc5ecb6fbf48c8bde1f23572ccb3177d47  release/kernels/coll.sv-hosted.log
6d7161a005816e8674b5a80164ec8786c3b80b1928f06db69258e99aa9ac3149  release/kernels/contend.by_instr.json.gz
a9cfb59d64e06c5cf6e4929c0a3b9e76d1f74d7cdee8c4dad6b9a72aa1a91d29  release/kernels/contend.by_unit.json.gz
4d9d61767c1345b40085d97ebf1457e182e643b90b06bd917338d91435f8902e  release/kernels/contend.ccvtrace.gz
bd529c35137034e96164f4925cb54ca670bda9753ced00dcf18f646b30bfbda3  release/kernels/contend.log
81410367e25dd93c401a68821d4702de577abc38fc854e1dd6aea6b93b789e92  release/kernels/contend.oracle.jsonl
c0eeda118e4ddc8e6ffc2389dc80c173cd870f00578a93eeaa9ff8021755e91a  release/kernels/contend.sv-hosted.log
e248d85789a2528438e35f34256d59949fd99e343dec0bc3b778befd15f3023c  release/kernels/div.by_instr.json.gz
726422858b924832d8031abf74f68d0431002a178babaf885f8ee1603a680b23  release/kernels/div.by_unit.json.gz
73972bbb54df03a3198bd09befdee157016005e120c5ad8c238e4dfc73d52a6f  release/kernels/div.ccvtrace.gz
b700637a14ff4db78e769db0eaebe29d14d341b3aaf94642ea8654217b5e08c8  release/kernels/div.log
71a567b85cf85622631490187563de9a5661099c78a590adff4ed0a0c3d24c16  release/kernels/div.oracle.jsonl
492a7e37b90fb69a195ab35b58eae82c54d8aa37e1f9d47a2cb315e88207f58c  release/kernels/div.sv-hosted.log
eb500ee9960212648c1cfaa44ecdb90ab1e5c990160a8b2685de3423acf5721f  release/kernels/divchw.by_instr.json.gz
00ec729c956b6e218faf71e49d2ed050e07832fd9bd6429530fbb2a530ef4d65  release/kernels/divchw.by_unit.json.gz
7d689be1b6a8d867e872fc57aa0e4cfd702337593f970b0551ea3600865c18e1  release/kernels/divchw.ccvtrace
32cf57e09bf63e4fed4b8eadaf1825d6caa5374d4ac9f001bf453c79587b4de5  release/kernels/divchw.log
58a541797f7a2df0a1c7528ae6a3edec212db90c7d3eb20656806f38b5c10b3d  release/kernels/divchw.oracle.jsonl
3d21988fbb3b2848c0792bb312d399fd8098cb3677c62a26b017591640a5ecc9  release/kernels/divchw.sv-hosted.log
934f4f8fadcebf8ad74c979d70a006dd10de728b06772e0afd6cf04e42aa6f89  release/kernels/divtail.by_instr.json.gz
361db38ba6b9d86438325eb3ef70fbafc8f38cfe23898470150617d944f1e8bb  release/kernels/divtail.by_unit.json.gz
3fba5f0919a8330a521d08582a9bbc15f0f452ce90e99aeae3e3b126e9433f81  release/kernels/divtail.ccvtrace.gz
7ff6318002e37191d34ba03e9f61091d4e1c6836298c29f51ec838cdaa551ac7  release/kernels/divtail.log
75f11a75c9b3b336e446140af4579f05b46c363a76b7aab3ec88154a07ba097d  release/kernels/divtail.oracle.jsonl
957418af8a26752ee3d222a36f65be0494cec3f92d7bd30ffd3af4f243bd4cbd  release/kernels/divtail.sv-hosted.log
b6ce1d4fab10b2bbe55a4241fc938bd6a2f6eaf05d98ae64f9cd0713ac45422a  release/kernels/divtail2.by_instr.json.gz
921f0e98e6504167a6d0f7056fcd5b2ad1bda99a04d9589ec3c85d85904f3e62  release/kernels/divtail2.by_unit.json.gz
8691a0f4a6509e29aaf7ef070875e6076f12b1badb05f10c39248524a7fae400  release/kernels/divtail2.ccvtrace.gz
0a8b52f9a13f1bcbddb8ec3d17b1e4cbb218484265ab79631e06eddd4b1baddd  release/kernels/divtail2.log
b2db6b05eb6cf4a0a7677e31d0c6c2952d5cab49d353f0bb1883fe0b2a20ed14  release/kernels/divtail2.oracle.jsonl
51eb2c33f7a8284a74ac8d3dc8eb4d8e1e1880198b73d41fff3427779470e5fc  release/kernels/divtail2.sv-hosted.log
841c566ff7f56c93552236db5b6d736878d4cdf998cc10e41712c73aa13233fd  release/kernels/fence.by_instr.json
61c46f9e3f3a3553c79ebfbd2326a3abae3083f7539aab9d40dd925450147b62  release/kernels/fence.by_unit.json.gz
a87b4cf99c747c59ad073682b8edee5f3608c80f4c340977bb05c42a9784fbb4  release/kernels/fence.ccvtrace
6397e3a83f7a34ed4b658082cae29c541f89aaca72bea47b840e219b371a728c  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
6d96557c84ff56c2c990fb719016b94fe6ee1f0efe6e03111a514e092ddba03e  release/kernels/fence.sv-hosted.log
76a75601f272b3d13e98c27b386a2007c56314b71d3da16327fee4d2c1bd0e95  release/kernels/gather.by_instr.json.gz
4f5997c0d586ca3b6b49cbbd15dbdaf4f7d83430f591b8e24b0b914c24fa3804  release/kernels/gather.by_unit.json.gz
da2446e52af66ae1250b296b3a57d1bac4cad1ce282a666e068f859315a4df94  release/kernels/gather.ccvtrace
8c673b183978fbbd18eabec9e9fb5d32df5feec5519282702ad9b60cb3ebb9a6  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
65fa2db42ef1d1ecbbb620b80ac06ab0f8d7c9d77b048c3746c4a580e5bcdd7f  release/kernels/gather.sv-hosted.log
2c260fc541d5fff7e29830c84b07b5bd2e4a7dac0fc2eb3abaffeee2684835b2  release/kernels/hit.by_instr.json.gz
6e432140105a58060da80b25b28903a8aee3f9c94dd419125b3c2a64eda3d7aa  release/kernels/hit.by_unit.json.gz
5ac86a607b6030c210ba4f206dd01fdefab0238301662accc3318ce021531c01  release/kernels/hit.ccvtrace
40f7bc3a76e6e6a7f03b06b846125d54bcf84ac888eaa292affca489164c9aab  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
84ebfc19b69d7a56600040f9afc75691936f149fe49d3f766c3df2706820f4a1  release/kernels/hit.sv-hosted.log
0ddfb96883388f96cf59b4e51779850a68705d29ddd8afe4620d91eb99157b87  release/kernels/lanectx.by_instr.json.gz
6182fff25e8f2c3afd9d0e453611212d91793dbe8c316279fee7de7380aceea6  release/kernels/lanectx.by_unit.json.gz
7dbcb672c0ea4ffcf92afc65f349a6aedf2fb78ff53728361dee569c92357644  release/kernels/lanectx.ccvtrace
e594a74f015bb7c1a0a749e6638bbc25600e7611b64191f7c1cacd2eeb57bd0a  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
149661f5e05d20e9a58ea5b8119f0092e7408523235cac51674caef33b27019e  release/kernels/lanectx.sv-hosted.log
605a65620b3217d88a5710918daaa09ed2baeab0fbeae1a6f88e8f2b48087c34  release/kernels/lanectx2.by_instr.json.gz
ba96a14a819190e2aebd91f94edd7edae3c21ffa079acf8284a391e1e6941856  release/kernels/lanectx2.by_unit.json.gz
ce75173bee72eeb3b8d07e5e06b9b7febb40d14e0cf8ba716e3f2ceb3a47710b  release/kernels/lanectx2.ccvtrace
3c32cfecdadcdcf5b87e24a221c0774469652f196f5149df902db98b8bfe2430  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
4b51d95bfe05a83e6f611191f1aef02b8dde85727fa9cd1920a10bc3654d50ed  release/kernels/lanectx2.sv-hosted.log
0c3858570671c259ded8966d6bbe7ccc92b4a4aaec4b99a54093307c1434f20b  release/kernels/late.by_instr.json.gz
0de77320b1ea7034b0c1bb3af6104ca7b39573c9410414dcb030a9228db4ff59  release/kernels/late.by_unit.json.gz
96b8f359ca6cd28ac948a755a60e177da97f82620986e77c446a4b5d91211411  release/kernels/late.ccvtrace
8defd106bf5539432ec8bc5c25c738cd8d0f374f674b38cefb5ac19e419b1fe3  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
e9bea366a78bcd02d046c22aedd6dea730eb268152b1805082f93b48d82984a2  release/kernels/late.sv-hosted.log
5934efb03e601dd270e4d2f03cdf8dad115dd85a5c7e0c1bcdb382508fbee3aa  release/kernels/ldpar.by_instr.json.gz
590886d0b89c7f0bf49ba3bcc1c6940e8f874d12f895d771794d3b35562dd001  release/kernels/ldpar.by_unit.json.gz
42f9cda892ea9afdcbe9e4890e0bbe73fb6e35704cafc5edc06d6a4b89d729e2  release/kernels/ldpar.ccvtrace
7af190d9675027a1f8fb85c9f94bbecacf4cf8048ac4da68e02985c34b26f88b  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
cb33c825d7e2ba4f899165fd1cd462d11b9cffac4220a4d7bd60fd44002ae70c  release/kernels/ldpar.sv-hosted.log
d64b4d4f96aa18f75363ff1f8360ac94faeb636dde355d24149a70588b20e629  release/kernels/lnorm1.by_instr.json.gz
e9592ff9617ff4a0fa215010b12ba736fe8d240f2eb9057d9decb69a6b2bad8a  release/kernels/lnorm1.by_unit.json.gz
2dfe4d647879d1306ab4b343ce80efdd2a268689e4357978165450ee71de80ae  release/kernels/lnorm1.ccvtrace.gz
c82a48aafbdf95f7b3a0f8b91fcdd524a0a46631742d60047ccbff736ead06c2  release/kernels/lnorm1.log
a8d85811af988a1b9fc00db1517300af3d93ec8e589e403d3b9113fa9e0ffc86  release/kernels/lnorm1.oracle.jsonl
59d30d075ad68c91aad9e00acc650f71335b96772c6cc2ffdf64fbcac78be7ed  release/kernels/lnorm1.sv-hosted.log
84cef193df0fb7a4e063d035acda8e9ae4ecf94849048df59a38aba2e44cb591  release/kernels/localsp.by_instr.json.gz
477a1376c7cffdd1ecec6b34ae2bb21f4a6eeb28f6cd083964513c2a876bc86b  release/kernels/localsp.by_unit.json.gz
7670ac636c100ab55ffac6654ec2ce79ac3d60ea49b2844c1717f84d847517f2  release/kernels/localsp.ccvtrace
54f6803dcff8a6ae6fed6899290d3b3b2d4f0974025d83b614b93c0680979296  release/kernels/localsp.log
55e3c9f36e7f7d38c0ddd38903aff4bb4509ae862015c592e6b937ea258042ca  release/kernels/localsp.oracle.jsonl
13230b39cef3b14f2353a31b29c768dd9b7f2c085d0e5d9d13803f2249f8385e  release/kernels/localsp.sv-hosted.log
1714c81d9e11031ab4e5e2ac119405141743baa380f00af90fe013625ff2fbd4  release/kernels/loop.by_instr.json.gz
a4605d9e0229aeb807c07d0c76d25fd4b4af3a93038f5cfac6ff8a9280db2ea4  release/kernels/loop.by_unit.json.gz
1446bbe6afd505887498883ae2bea365968909c14a4ddcd6380cee7bc43e880a  release/kernels/loop.ccvtrace.gz
5f5ac53a9a87648544ad917fcc36431b69c2246369ef1662fbdfe46c79fe19f4  release/kernels/loop.log
03ce5920c06c93e93516d8e53c3f7169f14e3593de204eacceffc0b8a3e32016  release/kernels/loop.oracle.jsonl
b3183aee5b40f2ac3482a4f0f3808f362a8be5b68424fe4a7c3ed5d1ecd05f00  release/kernels/loop.sv-hosted.log
74e60139c995ec0d4d03b706ed6c6bd41e970bf9ab346bb73e1f266e952f2928  release/kernels/merge.by_instr.json.gz
87404ee069d5e2ee41b936c2e83e1b4459cbd63877f03bb42e5f2628da021470  release/kernels/merge.by_unit.json.gz
5469dae68416834962db68d90929bb6a4cb80b54820af20aea0b3e3c4c35f004  release/kernels/merge.ccvtrace
92717b2af9c8e3f15bb3810f5c3a93e8aadd85d495fd7ce1af6f24b924182755  release/kernels/merge.log
f96d28815f8756b1f5a45ded53e6170883d2dfa10f9eef0d14b8050b1318164a  release/kernels/merge.oracle.jsonl
219a069b92f798fabb3d7eff36191d8cea0a180698c7659b3fe001fd251e27ee  release/kernels/merge.sv-hosted.log
a30fd35ceea14c3768b98357dfd9646fbf3d050b1d7829f2deb0ef38fb0521cb  release/kernels/missrun.by_instr.json.gz
751909410e4f436af76510f2f0fff91d0ece49f48aefafc608ccac44b747acdd  release/kernels/missrun.by_unit.json.gz
f3cdfee887741ca054b7b183a7271e66fe2be2e5c54084846ab6ff4019e13e69  release/kernels/missrun.ccvtrace
e489a807c2162d13d04acc429fa68e7f3300db0e9bbcbe6bb3ac2b977ba93604  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
f1c7470915af12146b4e27e9fdaabac82dc48b398616472c5ab1f81d6c9f4f95  release/kernels/missrun.sv-hosted.log
ee667a607e993c19bc83a9ae6d5a3c1135970db329ea356e5b15b1a4b11877e1  release/kernels/mload.by_instr.json.gz
3fef17bdabeae1e4af0d4374efb931d4b5999149711cced9dd66bef31df311b0  release/kernels/mload.by_unit.json.gz
a10fa9f83d7d68bf298492eebf3d2a14c7b1867154c6ca0395ff55b4f181306a  release/kernels/mload.ccvtrace
f8d222807494537d70a47fb391eb4d4e5923c4da891edd878b592afed33afe79  release/kernels/mload.log
8000e477b9a95dfb9f0af964e8346acb9d36f1358fd06ffc4ff7cf599d2b8868  release/kernels/mload.oracle.jsonl
61b03a6ed86b3164434ea1436a8923608897deb547633a215a2110cf86b36dee  release/kernels/mload.sv-hosted.log
adecb8efb24fc9a6d84d19ea35557b8af652080685a4126fdcda9d70f02dc5ab  release/kernels/mlp.by_instr.json.gz
689693565c031789df30996e994f212e370bbb146ed542d8bfe4d2af843bd44b  release/kernels/mlp.by_unit.json.gz
7ed899cb29098ef3268c51c9bb6b6b82641c7b5571949947ed47359eed78aa7a  release/kernels/mlp.ccvtrace
c209cee3b6e3326e323c31763284cce05a34bf233487df49a3c7b9ae0c56d831  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
3fdd215b50e63db80ed8baef1a46fc87ba94f6e20f4f8b0406f46108aa455990  release/kernels/mlp.sv-hosted.log
83946cb2ea46969ec2050379807cd718251421b12aa92ce3ce7055b388e33386  release/kernels/mwmiss.by_instr.json.gz
eb0198f8842b5cbb74aa4db4b83210a80d4076ede7fa328171dd2b8e9a03e730  release/kernels/mwmiss.by_unit.json.gz
6773106bc8765ac853cecd5fa282563a13aeb43994a263cad74311d7b8db62ab  release/kernels/mwmiss.ccvtrace.gz
5b4f9318d4698c837101f33c1735752a4f9af11051903798ff6943a03d922472  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
9657d0358daf670201e0d4b73eb119cb36da21ffdfca80590fdbe830aa692e60  release/kernels/mwmiss.sv-hosted.log
70f6c2e1da928d7ef6f317e1cee953bdd73657df201e0d5df3e4667b42d53bf9  release/kernels/narrowadd.by_instr.json.gz
1cea84ce252c0f6a8319c0dbfbc577f29ac1484b02d33475a00bf483a2db680d  release/kernels/narrowadd.by_unit.json.gz
2c1dc8cc81c7c71a99fce518a447a9c486492bc7ff39e950743f06d1d7b7eefa  release/kernels/narrowadd.ccvtrace
d9b2732093d4a6fef08d96cec44b3ff405cc971a53fd1470362f6b6e636d624e  release/kernels/narrowadd.log
40a2cf629853dd404bb06b4a07e35abde3d12efc13f26ffe28f923daf2994574  release/kernels/narrowadd.oracle.jsonl
57abe6fcb9bb998b650e2fee998a0200c79c40bfe9a18682e25a8be4836d93d1  release/kernels/narrowadd.sv-hosted.log
bac0481dd3fc60183a0fd1963a95c5b2f0153df3e24821c36290d74f68aea871  release/kernels/pgcross.by_instr.json.gz
8219a96272438690373c99fb16d0f0cf137ec911d2baa1312f8abbb31905e741  release/kernels/pgcross.by_unit.json.gz
28284476d88e0aaeae346beebf9d0508a7334ff93b84885aca436dcc384d9a42  release/kernels/pgcross.ccvtrace
2e516ed5bb7dda171acca02fe587673dc94c1d3bd1e742e593beed9fd80f5568  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
ba32d756a1f9cfafd53be4bfd8ec4511167e70af0436755f1564929caba14761  release/kernels/pgcross.sv-hosted.log
35504887011d3e96aa52ab817bcbdae1656e3bb22c0106543c3152d431ebad85  release/kernels/pguard.by_instr.json.gz
ecb9df83074894b6abe22cae53ecd5f6863eba04f6bb182238867459799eb946  release/kernels/pguard.by_unit.json.gz
cc3a4f1b95df41071a1fa14aafee8d6d0e60c802723130a112f42e09f5c0bf54  release/kernels/pguard.ccvtrace
b74f15d3aabf4082556aaa95827c46e4ba249861693e6856ddc4f7c30d644ca0  release/kernels/pguard.log
690e56f1cb8d97cbf67124b7dff3ad0a90cb8981814cd1709cf0cd0e035b3bd9  release/kernels/pguard.oracle.jsonl
d06faef3d144bc164fdfa3032b47b8de1c1b8b7dee41d2a7ed2911780b4777ee  release/kernels/pguard.sv-hosted.log
af3198353aeccfd0b81cf0f318204cddceb1ca8e8d53f38d596bf4dc151b85c0  release/kernels/plog.by_instr.json.gz
6897553aa8c85877996c182c0e6857d8ec4d0b2e3660e6d29b5e4e5a34d66f89  release/kernels/plog.by_unit.json.gz
3892e25098233b3e3edf6ad89d2e59af70fe099e194a595195e823dcbe07878e  release/kernels/plog.ccvtrace
3ee9889b7761dc9c63e339e88cf6f7896231c77b8b808a7898e80fe00f8db096  release/kernels/plog.log
0c99915e2da60f4670da00504a6371d7d17701d4431e733a3ff8fa98a2030d6a  release/kernels/plog.oracle.jsonl
a9e1b40b64e788d5ddf564a2a6be2a4eb5bf1982b5b1762a241ca0c3edb16651  release/kernels/plog.sv-hosted.log
c00ed26880f4d610dd8d18135fb7f5d174489d44b4969a390e7f096eb077e96f  release/kernels/pmovdiv.by_instr.json.gz
ee739ec83937e8a6891bc9dffb9eed869556fcc59854d603c253f318a4f593f2  release/kernels/pmovdiv.by_unit.json.gz
4cc6d9aabec89f45c0c0f69953a10915008b1ad587b8a11c7a4754ddb5fd5e64  release/kernels/pmovdiv.ccvtrace
e23860deb13e813b240c4fc37359bf21529cdff6a1c360f270960767a4149e25  release/kernels/pmovdiv.log
7bc646cff6166a51bdce03d7c1b7209e871f0a91d743083a9b910a80bcd0b33f  release/kernels/pmovdiv.oracle.jsonl
0d42eaec0df73b4ef3143641aa7df5e50a2c724df488027a465f5415a1fa6be5  release/kernels/pmovdiv.sv-hosted.log
5aa160784fb1054a399d74d28da8a0e80c323bcd65bd044cb841595418bb35ae  release/kernels/predkill.by_instr.json.gz
b5190e8c3c8c0846dacc0414c1d1caf56902dacaf50c7e302152e0d8935735ec  release/kernels/predkill.by_unit.json.gz
30577b0ddfcbdcc735e64e6dc32dd567513f4e05edf17039746c469443695187  release/kernels/predkill.ccvtrace
8be0e3cd86183da8e7b31a0f79b8d77fdae8e96fe149e9a362336e55c9d5fb9e  release/kernels/predkill.log
c7e0520a05c39e38fa15182cb9dce2cb4e69fa6f6ddc5114c55ecf481bfc8afb  release/kernels/predkill.oracle.jsonl
0beba41a8d1a7c989a573d6d212206442ebfd1b191ff1717cbdb190eb81920e0  release/kernels/predkill.sv-hosted.log
7ce3a5a9ca8b9528ae87eed6fe43b733d7d8e0168f43e4285cff7e1d3830bfa6  release/kernels/predlane.by_instr.json.gz
f8934bb5f938be2a3544c39b032abada0720dfa3743bad818c329268510836eb  release/kernels/predlane.by_unit.json.gz
2d166c02a3f595aa980a62bc83ee321724fe0364d749a778a331025fc7e1b42d  release/kernels/predlane.ccvtrace
46accdab4bbecfbbff8fcabe66979977d2bc7c11b92cf9da36eb2c34e0f7feff  release/kernels/predlane.log
c45f4177b9e84fc8a6e36b13534a0c7636eb30a3f8531847100ce5e23bf404b1  release/kernels/predlane.oracle.jsonl
89fc3012e79a1ae715bcd3b9b9703b9772ccfa3a68ae55bd3bce17d5e320e302  release/kernels/predlane.sv-hosted.log
b9596b41bed5955d145da816d020552cbfd926a56cf1397771eaa59fb05c8a5d  release/kernels/predmerge.by_instr.json.gz
c1437a07759fe10f8e0f7bf1e3f31214565f8849af8e090b068eef302c68ed55  release/kernels/predmerge.by_unit.json.gz
783ae91c0e1af096040eb6eb46785926335f2f67c81a96e702d9a2912c2d7448  release/kernels/predmerge.ccvtrace
cac71f9f7cf93d52044265e732d01d676cb2db236c1473934246b131bfb69781  release/kernels/predmerge.log
6c737c49434bcd08e3e0814c8b1dbf15c586ae74f7929ba3148ddcee2c62c845  release/kernels/predmerge.oracle.jsonl
a06b9adfe05f6a87629217c67f7cd6f995443c79926bfbc7ad1dde2fdf89cd8c  release/kernels/predmerge.sv-hosted.log
953b309ce26c1242a4156b543337b2065aa15731d042d1c68a3b31f958cc65fa  release/kernels/predspill.by_instr.json.gz
9e80fa5f1c3e2715c13f9fb09e6c4ff647888ab9303f344b896004da4d7beb89  release/kernels/predspill.by_unit.json.gz
925808c2e892f4736cad3a76f1492aa33b77573fc4b1a42a51722d70d7b717ac  release/kernels/predspill.ccvtrace
f9b4061f60689857d4f4aa574db7e57c5778e8b40a34a98399ccd99bae75dc5f  release/kernels/predspill.log
b7c84c6478117ffa0f06da0e6ad1e4628e2683426a7911080810e78e06a5242e  release/kernels/predspill.oracle.jsonl
87d9d95a5b745678a7cdf6d09f768fdc7d2ffe2ca793ac66d54e4259c07e5504  release/kernels/predspill.sv-hosted.log
2562718a9ad69777dd6fc3dee2e2ed280d94089c97781d06048662f78bc3ee6f  release/kernels/predswap.by_instr.json.gz
819145dc572ce50c354f0c38a00a9eaef9a614edcc4104b2b1f9b526021e0242  release/kernels/predswap.by_unit.json.gz
f457a5a4d66e3e6985f47dabc8166146cb6295582775131737fff24f46761aa7  release/kernels/predswap.ccvtrace.gz
248047283eecea2eb9e334faa4856d87809bf2e8aeac2d305f6b7196630a2edd  release/kernels/predswap.log
a6d4f7ed517553816d889c7c9eeb6bcfd1f6c973fbf682ecb69f3c2de619f7bb  release/kernels/predswap.oracle.jsonl
bec1468c087202a3c6e6040ef196a814ed3ebe5f59687f1354a94355a1a4549a  release/kernels/predswap.sv-hosted.log
3b1d8b005c507951048795cc7384491ec71848aca784c796b1a34b8ba1a89924  release/kernels/privwin.by_instr.json.gz
1c44d79df025c980beb1955559a26bbb058d737d06840738ba8535955682507f  release/kernels/privwin.by_unit.json.gz
1f68e0d32a471738a951d8a33e5360b0c85416d0661a3a2fb8f63cebbfd74544  release/kernels/privwin.ccvtrace.gz
e1ee2a9645968e3ac4f3ad5dbbe996153d480a4b84e699fa5215bb698f85fc78  release/kernels/privwin.log
861f686fc4480363472908d679d8815e8c957d768e7ab32c826930527b0fb7a8  release/kernels/privwin.oracle.jsonl
b6d14959f17da99034625e529a128222b173ec77e003738e60791476f537fdbb  release/kernels/privwin.sv-hosted.log
bbda64f8c1164d5f664bb513277a6088a310126a02a608196083c34bfa84ab5a  release/kernels/provswap.by_instr.json.gz
4acbeaf87a73b00fc6d01c5e9f325f6d88a2cad779d35341cd40c17e8eb7b8b8  release/kernels/provswap.by_unit.json.gz
bed4d87f20466caedda15d74bee3cbdb6089ca2182578d15464884701c93efc9  release/kernels/provswap.ccvtrace.gz
05451caee08dcb37b9deda1ff5141e754bce4ce336f833739e0e84c143ddb01a  release/kernels/provswap.log
c9c32a793d54cc7401477f582487f7e8b345b2669a75337b8d6327120d98e5dc  release/kernels/provswap.oracle.jsonl
c22e7fc86445164b5cbdbdcd9f57921284a69794aad4ffe4d19440f1bb83ef37  release/kernels/provswap.sv-hosted.log
ea1056b958826e716d3ac44084cc87e88a8580625fc379531ea59abe6479dc1e  release/kernels/retmiss.by_instr.json.gz
899268b9eb12ba9841043e09a49ff14858d918639279d532bd28426a4dbfc971  release/kernels/retmiss.by_unit.json.gz
50ba141362b109ea5884bd7518f584de79ecffa7f94102e5907b35d82198ff79  release/kernels/retmiss.ccvtrace
9b645d3f1ed65073b7340cfb69bbe2c913649aa33f31ef866bf76f096b7f6927  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
243f899f4dc6ddbb18d2984f99fc361e1a3376339870f1933723cb8891b6470f  release/kernels/retmiss.sv-hosted.log
6e5f8578b68629165dfe49fcb7d16aa4edb5eb6eed85342f318140770451a48d  release/kernels/roconst.by_instr.json
ba2fa3f8075f9925b8c3913dc345411ad329e6a060ada590f8f211c0c14ccb2f  release/kernels/roconst.by_unit.json
bdef55a949332eab243ee31240e0f2283482be450171455b624b4e7e1b359799  release/kernels/roconst.ccvtrace
e7ff7af222caa7cbd847dc5620d6ac9a8fc5b5c9e36540488d7872f924b2ee3d  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
bbd3063b813ff7cc23db4cd756e092d35020599f17e477e10a9e398981e03009  release/kernels/roconst.sv-hosted.log
82f299987c9550219ec7eec6be8a3a6783ad8d3a3692b3d8157a77e2c584876b  release/kernels/rogated.by_instr.json
a055a09a36cd7e47f9c19744ea25fa8781ceceac7ac55d93070dff60ac37c2b6  release/kernels/rogated.by_unit.json.gz
7c18da659c064579b82db4b500aae6fe33a58c7f81ef41dd635c0ca4f4d4e7d9  release/kernels/rogated.ccvtrace
a8df5a6c640bc7f80ce58ba23175ea6c5f62e6cc130a36ed38be659b1b2b4371  release/kernels/rogated.log
7cd02bd4cceec5a044d6b4d6a80df1e68ed0ae71b0b2a953143636d5b809ea6c  release/kernels/rogated.oracle.jsonl
49088fbf752300e5827f50d35d82a96c8f14604f276c805e5056dd919d332049  release/kernels/rogated.sv-hosted.log
a69cffbf8cf718ec93a1aeddb3212b45c67d6d5bb32e7271e3329a1f89f8f831  release/kernels/rokill.by_instr.json.gz
8c02a3e4579151ed238fb1206484bb16b9d238d09138dd52d1d06b7d7f6b4f29  release/kernels/rokill.by_unit.json.gz
a89f6053d39ec715b167a2114d0dc2e18918ea6cdf5d22ac221c34b32d4e2d16  release/kernels/rokill.ccvtrace
1b84e569f7b12148d0d4ee4ea2bb73023d52dcf7bafd0ba28060ab4b2e0fb258  release/kernels/rokill.log
94efcef96af469a512d346ce61623980fe86383188eaebd55120f716db596f14  release/kernels/rokill.oracle.jsonl
aaa2ceb130b8b8c1ca207e1e61974babc832300fa322b856f947215671cb2cb0  release/kernels/rokill.sv-hosted.log
32a950b615841e18aae6587e6f2c561a257e8a9082c881b0dc436f88d08a641c  release/kernels/rokilllane.by_instr.json.gz
100cf7d89b09fb820f326b731eacb9a2a627881cc9984e698f3872ba7d5e9063  release/kernels/rokilllane.by_unit.json.gz
80309392af9535a896efd381860b0ae8368c5557ddf890400f81630e26d849c3  release/kernels/rokilllane.ccvtrace.gz
4c41f90700894487cd07e74dde74398deeac210a1dc6baf98077ab034b5b9004  release/kernels/rokilllane.log
f5ca6e666eff2f44894df74a291b43b3c0e7be0a63a47d795fdefd7b22016f45  release/kernels/rokilllane.oracle.jsonl
edeb2bb99afec0d0ef470160132dccc93b0a215fbe8cbbda641c4007024234f9  release/kernels/rokilllane.sv-hosted.log
ae9619167a2dd98b9286a250f87f35a64364c73bdab33889e87370785f3d3eff  release/kernels/rolaunch.by_instr.json
51fb3ebaa9456aec17484b8188b01e8583a56005b5815e53ddf29993fe2eea4e  release/kernels/rolaunch.by_unit.json
70086538859890b1162112569c0c2010c61780886c0a945d29af5270f1884a25  release/kernels/rolaunch.ccvtrace
12cc82921c835abe89ab9535c377a93a47e1a5498aa8cf7e6130920fd40847fa  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
ea90bcd6576735ba0c1b07b64c0ad57c4400680d5ccbc060c1d34f11bb8c13f4  release/kernels/rolaunch.sv-hosted.log
6e5f8578b68629165dfe49fcb7d16aa4edb5eb6eed85342f318140770451a48d  release/kernels/rolimit.by_instr.json
ab039edd63472053e2db785c3a12c25cebf6ee9b13ba6b90263437cf50ee0751  release/kernels/rolimit.by_unit.json
55c7fbd5b7e34cb6c174bbac1aeb74da30a909bd71cac602746d69465ad2b0b5  release/kernels/rolimit.ccvtrace
535f280ac65926d0f136ad7bedc8990e6b390e226094d8f326d280ed53b5d369  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
7a1875c4385c8862922b8c1c983b753087f168903a919aeb9a692adffb215256  release/kernels/rolimit.sv-hosted.log
4149f9eb3556e835e961fbdc4f59f2add553e4e12de267dae959608b45b40240  release/kernels/roload.by_instr.json.gz
34d4eacef7a7422a8b16812cca453d0adbf5e4b70037fdf951caadcc71e44105  release/kernels/roload.by_unit.json.gz
6c7b58dbe40afa08753275e70b066f99233788ff841d78994330ae55c50e17f3  release/kernels/roload.ccvtrace
32dfc3d3fc3c3b31287723371a34f08c8d6a0717d6d3dd51e3e31728e37f3d1b  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
f8ccb53f1db00f0dc53f21112e05e1868e15b0c324bdf5234575469d3a337515  release/kernels/roload.sv-hosted.log
000219451809700e7a8a87ef3a34461a875f1694138924b9c1aa09bd57c125c1  release/kernels/rope.by_instr.json.gz
348d8e2c513b7392ddd7f774624420596d1a2fad673368498b054ac00062e245  release/kernels/rope.by_unit.json.gz
02dd5165169ee4f0575a81e1d0d62027c0e159ae9dfe9d088e73adc4d16e437c  release/kernels/rope.ccvtrace.gz
eb2ffc14433fe38ca18215bc2dcf2cd5650598d8bde1d426b151ee4948cf3332  release/kernels/rope.log
d55f9efae392dc8877c102c01c0810e7654b666b6ede386328108164c6cf88f3  release/kernels/rope.oracle.jsonl
381d41ca5ebec828b097480773f7f1a032454859bfe3dfd6220ce1fa7aa67509  release/kernels/rope.sv-hosted.log
f2bdb4189ac8c773e653ce59c974faca802dc3fb6b43e387b803bcc8b81045b6  release/kernels/ropediv.by_instr.json.gz
c9e0c74b172cb3e9acddc787d256a1dfebe4cb09d2c9a92168554eb2172a2117  release/kernels/ropediv.by_unit.json.gz
e7c97e336653b9f76937d2babf669bf8559380b02c68e690753a101604c42c46  release/kernels/ropediv.ccvtrace.gz
1abaacd2b51a45d0753e9c4d34eb525f7ad4e082faad687a151d10a7f60f12e8  release/kernels/ropediv.log
10c0ec6ec18b7b44638c790033109198c079d07c1537bf193353ccedd00a920f  release/kernels/ropediv.oracle.jsonl
8702b54fb35294764be884e391f8e84670786212d0bbc8ad0fccb1953d47f12e  release/kernels/ropediv.sv-hosted.log
42195686d16fc06d24b5737a5ca9f60cee064051228b0617971fd7c6ca9bb402  release/kernels/sel.by_instr.json.gz
b757c1a50dec38dd82921e1127e5fa7d0f9e2ecaaf19dd49e9900fb7a4d13782  release/kernels/sel.by_unit.json.gz
d085c83410711d4cfff3f647fc8db7a2c03a3d49975c1a28b2f68b716b559922  release/kernels/sel.ccvtrace
eb9da01920b5d4c1d8be32fce7aaeacf749866738ca4e0c7edfd92d132bc3571  release/kernels/sel.log
87f6a81e8afa004c8039bf2f61c90176fcf29ab29bb17ac44aa016a5cc8438fe  release/kernels/sel.oracle.jsonl
adef2ea6a7cbbe1e4ee0db0cfdce718747264487f761abaa1f07069f97477f8b  release/kernels/sel.sv-hosted.log
0cce7d60f844089ac48e5f001aba04fc3405e5649bdc2ccd298de3736c4faf29  release/kernels/sized.by_instr.json.gz
363622086dc82fe3d41568dcaaf9b1330813d27dfcba2d0039d785132054eb01  release/kernels/sized.by_unit.json.gz
4d23d07d4e38214641139e8fb6ad26014cb07209154aab12b0178dbe66711a32  release/kernels/sized.ccvtrace
21656bb36814dceb5c395bcb94287befe86fc7a633cc84265a3ca7f15f196826  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
784dd6ce76e53c7b8398cac0bbac92aef1617a6147ec96a0caf71c53d33839be  release/kernels/sized.sv-hosted.log
5dba0b1280b18de686843d9f49126cfaeacc31cc40a1b6427ececf3d7bcfd39d  release/kernels/slotform.by_instr.json.gz
91af6e5a9d7aabef16820ab4a9daf8b2f6cf3b640fc19cb004e65a4141ad809a  release/kernels/slotform.by_unit.json.gz
36a9f097f75fe7efef841284f16d284522ad19545f9d6ba02920d5c25aa620a4  release/kernels/slotform.ccvtrace
5865cc7fa3be5c2dc987e4fb2c85ef39f71c809326aefbda375752e825313500  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
3b73d7d2bc17e9e2a5d7ad27628a2a7fb11fed6a2c16a9c29f8c13239b7a32f2  release/kernels/slotform.sv-hosted.log
97ba418c6823ad5684ca83f4fde3b5eff90e0e41c8f01b31fae7a6f7373a1cf1  release/kernels/spinwait.by_instr.json.gz
ad1b42a834475e34f1f7003c0561382741c2bb4f068bc2de3231f1d3bd08d45b  release/kernels/spinwait.by_unit.json.gz
c6210ba3eb1b530711769a71071fb8cbe33874da13da844599c9b634ed3dab01  release/kernels/spinwait.ccvtrace.gz
4043160ed69c4c9eae2f42065c9095572193bc598642597e8ee5763efc337735  release/kernels/spinwait.log
868920637236c878b33779bd450439466fc3626996a3164573dc11d437d5c709  release/kernels/spinwait.oracle.jsonl
3031572e764170f3a161765f0a75f4cbfd7c197c552a4f8e2ed080ec9a4849a8  release/kernels/spinwait.sv-hosted.log
6f5fc291bb4c03c2d302114e9eb674de2ac9c61b90b560b580c228a182b53d2d  release/kernels/spmbank.by_instr.json.gz
d2db6c03665e4e2647bc40bb5cb15c3e66304f246a6e9fab6c361f616dfe8491  release/kernels/spmbank.by_unit.json.gz
ebd55413b8676f1e32f5f88f7cdd471b5da027c7c519353bf3dd67c345febc54  release/kernels/spmbank.ccvtrace
e55cbc7c2bdc02adb48d9fb6bc544d46d6c88b89b38868e64cb51c4c964763e3  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
0ff7e36b0cee698f1edf75ad4f1e03cc4a7efddd8aadef410141892986bb1fa0  release/kernels/spmbank.sv-hosted.log
10b003aa47ed4a7cd8e67fff3091f95c120264c79976449400cb97bf9b5199df  release/kernels/spmlast.by_instr.json.gz
a27cc1ae97b88415fe2a2312db400f502f65cc6b96e675bc0106c9dd47194123  release/kernels/spmlast.by_unit.json.gz
65c77eebcc7be7f4eb3329a72055b0f85d489eb219ffefbbaea54b18d62fe118  release/kernels/spmlast.ccvtrace
a23fdd32c189bf6fd1fa67aa76472a658391185e9ca8901c4c150eb93208b6be  release/kernels/spmlast.log
058bd26df96d7abac4295d031ab57caba454dd288a7dc17e70f3a95259914bff  release/kernels/spmlast.oracle.jsonl
b3d6919f00a320cc50afb88b10d0995fe6e7ee8c1660e295471eb2125e7f6f08  release/kernels/spmlast.sv-hosted.log
23fe84a8d4aa40b45b72fbf94dcc571ff2c3640dbc232a286ef0aa36af6df7d0  release/kernels/spmrmw.by_instr.json.gz
9b262670b0e4fdf33cdc09cca6106c56a157a7a977db7e91d72e3e90a8a20b08  release/kernels/spmrmw.by_unit.json.gz
bf10be79973162f19e232f3c3f23a6f4df1e93636715322e7d6fb9bd84163512  release/kernels/spmrmw.ccvtrace
0e3c8590b518bc490b95c22d82a56465504ced5af69b58544c7eef655a4fc9cb  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
3876d83977be0a10294bd358c2758ea85a79348ffad878320b6671d44656e00d  release/kernels/spmrmw.sv-hosted.log
2f22a79d46bf27a60f4eea0f540a5e06f93da611a0fb07024812f61d5e463de9  release/kernels/srd.by_instr.json.gz
0cdaf7f7d3282f6a58d00da7573475fa5700c6b6a3bc7ef6d0d27c807811b25c  release/kernels/srd.by_unit.json.gz
fa2a6539d1545be5b8819e14d5349fc657c689c7952229525a79e6991f0cfa95  release/kernels/srd.ccvtrace
8f0954c41666e1c3e9d95f8eeb064bde1d42e2619ac9a04bed51c16c113cecd9  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
6fee4d8c0bcbbfc0d4ab11d06c77121c9a259375ad90633d4f94366d54ed7f8d  release/kernels/srd.sv-hosted.log
c275b4786edf978bc9053f6b2f5034917f1ccd828886a0226d3a09d530458390  release/kernels/stall.by_instr.json.gz
0164c7ede4239ff791ad57955d8d080c5d2cf19135e2dc9efcb3d9fdbc7ff2c1  release/kernels/stall.by_unit.json.gz
c86caabd9cb836581170f9d2d974c79d05e900d40a149763df445d71d9594d6b  release/kernels/stall.ccvtrace.gz
15c1a1529e9928503783304f60244bdc600da3ce8304445cc6545a7c73e335da  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
9b88e4a1ac57af168a54020c61beb1b1aa5bf201c96816712f67420789f0ddd9  release/kernels/stall.sv-hosted.log
64fc0fbb4b74bb8556f84e6ad805e2faf265b7843ed692eb40190a1e8c8b0461  release/kernels/stream.by_instr.json.gz
24206e5abeedfa3d3064934e793e47d721a19ea546402bd6421c5eaa39e314d5  release/kernels/stream.by_unit.json.gz
8267a07a5c01e2bd5cdf19ddf754f283997313100567a89c64f6a63c06a28b6d  release/kernels/stream.ccvtrace.gz
0f236dfe741848f583e632441ed02e9ce0e4416413a9cb1fd85c49d97b77f528  release/kernels/stream.log
889029a6efd1eb4fe5ba22a085974ff59107044c44255cc3de5c186597612098  release/kernels/stream.oracle.jsonl
55f38d851d7234cd020bd3c82e7237bbdb05aea75efa973bec451f7007ccc7b0  release/kernels/stream.sv-hosted.log
9ed43e2710f69931a764c8baa2d1be6b79f1abbcebff289875cc9093af29fef1  release/kernels/swap.by_instr.json.gz
5082345a6ebb5f9c1e79c8139f386739985fc6acd116649e751c8e690a5a9428  release/kernels/swap.by_unit.json.gz
76a6f083719d6be657e333a2a0242848efdc2d23f1c5ba4682d5bbd594cdfec2  release/kernels/swap.ccvtrace.gz
e885c2e84e3a4f55c32581ebb7670155ebeb7d7d60665446f9bb57d6f688547e  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
f53ee4866e84a90a4f470894ad7ad4a1098e4afbc52372cd337a4cef26b5386d  release/kernels/swap.sv-hosted.log
9af6aef60ef410ef3396bef1aa1bef9e7360b44fa798d67c16074825410ea9b9  release/kernels/transp4.by_instr.json.gz
e9d0bff7760b948bf3ac708730ae12bd5fc989f25412330325eee10a9b6a4bee  release/kernels/transp4.by_unit.json.gz
ec76da15ff1a6ff4eeac82c618c7e34ca2f332f4809a06db071ec76f1664b0d0  release/kernels/transp4.ccvtrace.gz
22ce6420ea7f3962966aa7e1658affed12a7152a1bda8849d9fd646e624e1992  release/kernels/transp4.log
06396ace3ac19677fd39c700e408606e5bdbacb24997d663bbe8872e63dd74fc  release/kernels/transp4.oracle.jsonl
89f59207c3f33cd4589a50a2ed1f2c1152dec4520483ecbe50cf414e769879a2  release/kernels/transp4.sv-hosted.log
ecaf2e4101c03399cfa203561ef265d73365aeff5898534d87da688a1e4ee3df  release/kernels/unal.by_instr.json.gz
c9000902ad2ec792ac85fd2f1d0f670fbfefc00b85da9ad33cb7211e8e976323  release/kernels/unal.by_unit.json.gz
dca1fe3226b44576b35f35941742a45952221ba2fcf76b7559fe667c0419073d  release/kernels/unal.ccvtrace
d55729ad02017171cae8c5efaf3bf2ea6a3d5a382d985fda8b705dfa8a8ff186  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
b2fce63619b9e587c932b2b37a86c1c941c1679689470c133d3f2cec1fd01a9d  release/kernels/unal.sv-hosted.log
31c80fcee198d7ebb4f95be30ab594783732a8fb17339426be44b1ef72ebe4c0  release/kernels/vadd.by_instr.json.gz
2fc7deb3a8ba6567489c69dc1e7b2f32638c1a2661721419231962492650c25b  release/kernels/vadd.by_unit.json.gz
de4607626a94592f71642b10dfc7b1154a0adf8c2e537b56f5a7792068a66f3d  release/kernels/vadd.ccvtrace
6e85d6a2e967b23e75a5d8c35d70fb4eaf1d4cf157829b7f057e3dee49fc373c  release/kernels/vadd.log
0276b6d0611a4bbcdc004ab3987214aea138245bc7217504147331689a9c0880  release/kernels/vadd.oracle.jsonl
9b099933af515d601e05effdafb9fe765103a7f62e930dd57a125228f57dd79e  release/kernels/vadd.sv-hosted.log
78c016cbee8593ca2ac0ceb67cf4878dd4f1ddc448ccdf2cee0df46297efa423  release/kernels/vadd4.by_instr.json.gz
d1097eb28335bc844ecccc7f3108157b235eda0c18389fade6c0237fd92b6175  release/kernels/vadd4.by_unit.json.gz
45a2251e49da6ed53557de0f805b08f5d588cb841bd3aa9a8d1368f4133d3b64  release/kernels/vadd4.ccvtrace.gz
5c0422a0dd90c1a1a08211da32bb5d26017287634cd6d224b01f57eb7f880fc9  release/kernels/vadd4.log
225aa18fc9f38aa9ad615aa11de254337d59fa705877553d873062c68366e0db  release/kernels/vadd4.oracle.jsonl
ef5d1cffd5d5525e607823210be78e3ee23d979e0f2716fcecb5bedbea31614a  release/kernels/vadd4.sv-hosted.log
49358ff3e96fbcfdebefb015bb7cea65ae342b6d56e9afe2f0cbc8794b8c01bd  release/kernels/vadd6.by_instr.json.gz
556aa80ea2ffc180e446007c03158bb84b30a05cee20def29cce0ed05b7d4dcc  release/kernels/vadd6.by_unit.json.gz
f0bdeb003a1b53ed9417d18e6a09bb073bdd94975f46b8de51262a7ece3dfd0a  release/kernels/vadd6.ccvtrace.gz
7734fe3795c2d7009486ee7c56ef93d0d9730b13fdbeb82a6c3bc9dc815d1b65  release/kernels/vadd6.log
10335385a8b6359c5e8310565561a4a5febfe318ef4ea0a6e537be2d372c54f4  release/kernels/vadd6.oracle.jsonl
907e61f357ca158c5eddc5cb2197e50480e6e0f0cea7c1c269fe3c1da9bb747f  release/kernels/vadd6.sv-hosted.log
697a221a49ce44fce14ffaf493e2ea86013df00c31cd61438de825667e186158  release/kernels/vaddslow.by_instr.json.gz
9cf4554d47688b9077b9ff414bc4c9a504dcd7ee75b582b6f7d30b7b5c151b68  release/kernels/vaddslow.by_unit.json.gz
525f733ce9b588c63bbeed1eea7a05781418b611fc9538546076c6543925579b  release/kernels/vaddslow.ccvtrace
cda1ab675ef6149a827fad1dd22036b93218124f9e917c15fbb2f3c912ac12ca  release/kernels/vaddslow.log
e9e6218e8b8450e9f9ff6b39d659c994a1e51c527a0c5bd10d18b5658ae0e344  release/kernels/vaddslow.oracle.jsonl
3552f642b1c278edfc435b806fe35849ad511e15ce5284324ee0b015734beec1  release/kernels/vaddslow.sv-hosted.log
3761e7b5901094b4a7992cd76f1d4369238833ea0bcaeb9a56bc06e136d1e7fc  release/kernels/wait.by_instr.json.gz
8d237183b8f73a9e962eea002272561be91e60fa387ff2327658e36ae040be9d  release/kernels/wait.by_unit.json.gz
e959367310d9a0dfc393e1fbc506db5912564a47101a02af9328222ece2b2de8  release/kernels/wait.ccvtrace
4286268fb7a0577ac651b1eac03a9f95d3567b2a58624b3fea7421adf7a4c25d  release/kernels/wait.log
46bff9939226d7f376386643de9a666af9b273987501b55e98f3e3efc1bbd2bb  release/kernels/wait.oracle.jsonl
cd0f0601bcf845bbad38b504d384933ac62ce1d8cd7312ed7a2c81d893584763  release/kernels/wait.sv-hosted.log
731db47b4f1641b04514ee83d2a910249c76177f5c9aadd1ac594c9ef22ba921  release/kernels/waypred.by_instr.json.gz
77f51ee22150a4f6b4eaa0ddbda7c264a3031ed9012840c59ebdd74ba597ad43  release/kernels/waypred.by_unit.json.gz
83e418066a14f9bc1501f17624f7f6dc655ceccab5bb82f30f768cf36eb4e6eb  release/kernels/waypred.ccvtrace
69416cdc202ef9034ff2230015dde09de9ab6c35d5a1519ab4c8eba21ad99027  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
e01d0194c7d6667b1f3c864ba9d9cc7ff0d90665d8b5f470cf1634bbd26cdc8a  release/kernels/waypred.sv-hosted.log
5d0271d562020893e06f67a1c860ea362c2cf71a686deb5aacdd4145aaf9a93e  release/verify.log
8e9fe337d148c87988221bc367f18c87982f18a3aec8018ce33a2694cbcea9e4  release/wiring.txt
```
