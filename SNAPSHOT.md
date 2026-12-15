# Snapshot snapshot-2026-12-15-bd11672

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-b38c7f66-le34d0` at `bd116721074b4f9867aea34942fe857bad69a7fa`, and this branch is rebuilt from source by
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
| Source | `ccr-b38c7f66-le34d0` @ `bd116721074b4f9867aea34942fe857bad69a7fa` |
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
5f62c096e3b2c67f5e7b3aa2e234e48fa2be2038d69c37bd3532d53e25075c63  release/kernels/addrhigh.by_instr.json.gz
114e35a47249e4e31ebd82a497ff6a84e4ac4b538352062591071b65d766168d  release/kernels/addrhigh.by_unit.json.gz
d94c9a009f02ca6f392c6d501c6be7b681b126c61cebc15e9a616fbe8b24eaa3  release/kernels/addrhigh.ccvtrace
2c57b9b4866d13a2016284b31d801573211dc23eaf02d0370d9473500e50994d  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
6db5b67e71f3225a239393c3b6f0ee37457c4cddb298569f568fdfc59f8fba3b  release/kernels/addrhigh.sv-hosted.log
9e88f9e354863ff25d1c9fac573df380c5111361413d660b18edca7a9b8ed30f  release/kernels/addrlimit.by_instr.json
97a665b534334cc20b066e75662fdb4eb10974bf3d358de1e13967b6b8ebb297  release/kernels/addrlimit.by_unit.json
f7789d1e01b53c6c3bc915517b287ddd0821a35fa424de5b39f9dc323a5ff8e4  release/kernels/addrlimit.ccvtrace
d831cc7d7d34568237ca08c6472c86874870ead49ea33fb7efd0c826aa609625  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
beda7eeeef2bd2ec1c3b2aefda1031a8e8435d61bb11e7a66950ca68b9e7e869  release/kernels/addrlimit.sv-hosted.log
d8b5af86daea16584c1fe066c9894c164b06a545a1d81ff4a55cc16a6af67023  release/kernels/addrneg.by_instr.json
810a37e8c21e6d5dbbf69bb7bd64b2b1f6b83d4b2d80f397b3ace86e709c27e2  release/kernels/addrneg.by_unit.json
1fe5ede3835c020ff0558e4033ac38e96b6afeb6565f156b882c983bb83836cc  release/kernels/addrneg.ccvtrace
14d3e263fb00a525a67a26c0e8255f5e37c17f7ada2704dd32c975bea9c0878c  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
f065b1f28ae4d3b1b312711fd27bec06fd998406693db0fba21be16d2d7f141e  release/kernels/addrneg.sv-hosted.log
559aa0c4877fcfec0a37e488f6f428140007a6011477af325003ff774fd5caff  release/kernels/atom.by_instr.json.gz
4dee56d974d84ba9102347dcc1115f3ee1332e09c483da460e168e3f20004660  release/kernels/atom.by_unit.json.gz
554aad9a92c1346ffd0de131621a864a66c5e5ee1b0e75b46bcb1c7e1cab59b2  release/kernels/atom.ccvtrace.gz
2cd09f69f89533f7f859ed7f2fd9ce203bc9338a3838ea56ec8e354b59d5c3b9  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
b6497fd38cd9d7fdc4932eedbfed7031b1e99bdf83367cdd7467a9c9c6c316ba  release/kernels/atom.sv-hosted.log
37b8e3e22885e88768ae218d4db1e3c1709055848e5b587dcab7674f7e7e8e01  release/kernels/atomf.by_instr.json.gz
eeb8ebcf71701821f8c4eb84b610c05ab1824cff37ca94912113c21d135561af  release/kernels/atomf.by_unit.json.gz
892cf4a08dbb24f26b2d042f08c369963666a7a71ccb40bdea04f05bcbc701c9  release/kernels/atomf.ccvtrace.gz
b8dcca2bf5764a3a09a1f05883851cf9c1ade26aeb49a82f40718e78a27a5bfe  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
ba7e6ebe2b4c5354bec954f38d8e5a071f2d25bdd9c454babfef5308eabea09f  release/kernels/atomf.sv-hosted.log
933322e4a4a70256d0a50fd8b14450d53dfdf9eecc87e08198c72302d71fd08b  release/kernels/atomkill.by_instr.json.gz
acb554d61511b327c0549da58488664c425d54baf1ec0b9959222c0208afb50b  release/kernels/atomkill.by_unit.json.gz
092291d2625f3c5f64b5191d040ceb4a0587b7743eeb6fa4022ef4e860da419d  release/kernels/atomkill.ccvtrace.gz
3bc24036be8666415b144c6031a7e630b3f1d4137cede3264ee0ffa589e2bd2c  release/kernels/atomkill.log
af49c708be9f10b75777674a665ac2bbc0e60939fc65ac2cb25ccddd030125e2  release/kernels/atomkill.oracle.jsonl
f2986df82e495758c81020247280478a9be803c7bbcd6ef6c8d4335ecbb48cff  release/kernels/atomkill.sv-hosted.log
4a83c79e0962ff91255b3620602e99f1eb1911d2816eab6a93e53ea259ec4f8e  release/kernels/borrow.by_instr.json.gz
37daf0ea251435058d96f8cc3c04395a01109db4d8ae49bd928227a9350f7d76  release/kernels/borrow.by_unit.json.gz
ae297fcf8fe430a3cc4ebd0cbf6b0678ad2f91b02597384dd979fd9238ce06ae  release/kernels/borrow.ccvtrace
de518b7897795e3719f5ff3922f029fbec97650d1e98686764b69423e61f913a  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
aca8ba665ba59cfd6bf5933d8028aa54ad0e639a7b15fe3408de694589a7f0c3  release/kernels/borrow.sv-hosted.log
fd9fda9f19fcb2025dd7a86aee2902c8eec0ca1ec0d57583c72dc6ccc29ebaef  release/kernels/brs.by_instr.json.gz
fe77c37d5c0c55d5e536363818111f582eca4c3010d397cda3c3f6c99478722f  release/kernels/brs.by_unit.json.gz
09aa5b653e77e9c5b9ef8be058f05d051ccd2c7ff7297c7bc6584aee5f9861d4  release/kernels/brs.ccvtrace
61ab6c822607b82f866e9f154c5f6bc4386cee4cb6fa39e6d201baaa6c8fcdd9  release/kernels/brs.log
e3c1cb3379580cf1aae44e8ddc8e846ef6fd661a573cfe0a8d4444b18a14dc56  release/kernels/brs.oracle.jsonl
3cee8bd08280a90af7fd3211d396ecd6bf731c3949f0382a9e27984dad45cf15  release/kernels/brs.sv-hosted.log
c3a26743fc7050671b668d6ad02f0a43a63c5cab196571fe9f0f0cee1f6456a3  release/kernels/byp.by_instr.json.gz
33b0201e9db5917744031d764113535dfc5068c377f90e4aac8742b196c6dabf  release/kernels/byp.by_unit.json.gz
6cf21331b0050dee69c0c3c0fb653761e59e7a817332c9fe4b147b20649886cb  release/kernels/byp.ccvtrace
e093b8fe8d635a2143ad4229167d36836c022c2599e65f1e6cdd72ec9a0e58b1  release/kernels/byp.log
5a03dfa4f3603fef49f1e3639e74e34152ca3ca5ef8e41eb959f8323040fa2d5  release/kernels/byp.oracle.jsonl
3434df56725861eb64e6b6f77204b34666bac10b61d85543e9ef370a68c1a5c0  release/kernels/byp.sv-hosted.log
8ff6b01fb32c6530bc9fb72ac302723f2f2c5ebef20ebcd43c3110fd88f21ccd  release/kernels/callret.by_instr.json.gz
16412486cdb505a9a3552e7915e3ecc4bc2fdef64ddd88b75cfb208caada7f0f  release/kernels/callret.by_unit.json.gz
b210c023a284abecc957a69cb3ada9051046f133d6f81fd0abdfa475fc48a255  release/kernels/callret.ccvtrace
344ba86e9df07da815b330a1a9bef0f34a5a70f7ee62119f1cec0d8469737a00  release/kernels/callret.log
9b1d1b50b527f732362f837250aa2f26dabf3e76e16a4794856ebd8f105635b8  release/kernels/callret.oracle.jsonl
6a2b61f93725711c02daf34ad13fc4e2002b69caa521ad58771603e7a8b12581  release/kernels/callret.sv-hosted.log
825377a3cb4e7bec15dfe203346a67b451cf35e7a0ecc0c44456526b564e0604  release/kernels/cas.by_instr.json.gz
cfafb3a586742e06bae6054f9996784c2beb7f647760d991d3b9242a764fb6bb  release/kernels/cas.by_unit.json.gz
555c850796e2ba669980a7e35a10b2fe2ee918f29becba06096e5e24c8b9bac3  release/kernels/cas.ccvtrace.gz
684d508004de930f2ba83cd6559f83f7174e358f0fe1cbcb333c1788bfa5b434  release/kernels/cas.log
0ab31a9443336fe5d08e1a5fa5fcba3bc279b19022f7c5007908d39d8ef39536  release/kernels/cas.oracle.jsonl
2e9dfa396f9630751ae455fefc11fbe69b655fac21b3dd2d76182b470b701ab0  release/kernels/cas.sv-hosted.log
2aacc994551df32bf9f443c9beed3fa8b727fbc2d72546d00ac03ba5d5f24e28  release/kernels/chains.by_instr.json.gz
5676c5b8ac4a72fc39b0c991b5653d3c8e9ca747ab35598ce6a2a6777f348919  release/kernels/chains.by_unit.json.gz
2cd9ba98191e1a2eca8c93758dbfd73fcd96da8e0853d4b6f111c01dcc4f64e5  release/kernels/chains.ccvtrace
a6affdfbd1ce5958dcefbfb8972d453a27c8cc768b6d079636591897e61353f4  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
c504be20faa78e2e3f6d822946f8fc781047070f52f16396de4ce444438897fe  release/kernels/chains.sv-hosted.log
fd901d8d41355253ee42b68c67a42582ae39e14385ad3f71f7ce0482b19e188b  release/kernels/coll.by_instr.json.gz
7a0234d78e775a197449f859267fbc629aaf9a2e20cb3b8c6f05c08abd207d1e  release/kernels/coll.by_unit.json.gz
03ada74de2783920c68bde3fc7ce1caf5bff60eff467951d2a3b92f6ad3aa170  release/kernels/coll.ccvtrace
c48d9158f02ea54c8deab3ad58a236ac4e5f7454a38aec57ed30575a530d8967  release/kernels/coll.log
dd718d23c88df5dc7d92b055d8542865aa0e029118486af127312a8a578cfcbc  release/kernels/coll.oracle.jsonl
a93b476b3d68d7286af2a2ecceb3300fa10b728db64b7c6d9cc077ab3291dbd5  release/kernels/coll.sv-hosted.log
9cae732e49e9d477bafd289bd18854146724938421aface1beebdae197127cf2  release/kernels/contend.by_instr.json.gz
fb26701894492b898c3fd13490f6b86954b8e960d91926328f3abe637e1bc22f  release/kernels/contend.by_unit.json.gz
32f990050b9c227382edcc7b79234748402cb4d3ab822efb9ea2c76ecff95043  release/kernels/contend.ccvtrace.gz
efeec22f04e05d9b79b2d28fc66222bbf8d95266c33e181b2b1714d29dc1bfda  release/kernels/contend.log
81410367e25dd93c401a68821d4702de577abc38fc854e1dd6aea6b93b789e92  release/kernels/contend.oracle.jsonl
0da1f2c1931d2c70c125928b616420ca953c983716285e0d9b49efd4b6909008  release/kernels/contend.sv-hosted.log
1c6c201bf1d0e0506a68f6369c58ab8a71e2ae6b6a597f21787d7fe0b96a3a1d  release/kernels/div.by_instr.json.gz
1e11a544af3d067eee01fd4b91dcca3281d54d77facb3dcf2a0ad664309a1e56  release/kernels/div.by_unit.json.gz
dc76e45da2a6fb16ab67544dec32a312dd33d37afa0ec66c9d5653fbbf57b6d9  release/kernels/div.ccvtrace.gz
e4f96293f3f1f6faf699102e07c47b4ef94d6c081189bf5ac7a890cef534d060  release/kernels/div.log
71a567b85cf85622631490187563de9a5661099c78a590adff4ed0a0c3d24c16  release/kernels/div.oracle.jsonl
95fbca04a175b68839405d67ca759a2f040b698c189cedd835c777c14811b6d7  release/kernels/div.sv-hosted.log
70744fdea24ac1f4e766b4b21ee9ca04b5eb24fa9bdf5f4c662b58c5feb9a0a4  release/kernels/divchw.by_instr.json.gz
d954279c9a1497a474c1119a67f896aca1af8cea5fee9ed6d7d535dbe29b4bd2  release/kernels/divchw.by_unit.json.gz
176ed4412bd50f792b4e13a10a198742512a5a0ec977259af30b022014b9efdb  release/kernels/divchw.ccvtrace
8448b2d757911f4dbab9c28c798b8f397ec1a46f062b7186708986ca05122b66  release/kernels/divchw.log
58a541797f7a2df0a1c7528ae6a3edec212db90c7d3eb20656806f38b5c10b3d  release/kernels/divchw.oracle.jsonl
961d449215f620c86ddd83a292d00766bb1f417c92e044763eb7a4fc8be28a4e  release/kernels/divchw.sv-hosted.log
902d373243c48f538d74e5b6dfd8b60457381da2c1a1909284349b82ba6b6b53  release/kernels/divtail.by_instr.json.gz
500c195a017fe387504589c5b414ed1dd730f89acec27426ff41c4da31ff68a5  release/kernels/divtail.by_unit.json.gz
bd40426ad479a7eb386806979ba8522372d8efb2fc1bd122fd9b70f0617c8a09  release/kernels/divtail.ccvtrace.gz
5680c827ad7d7f6273b2eb249792e6e2183f7a903c6a3acac9b52256fc1a7286  release/kernels/divtail.log
75f11a75c9b3b336e446140af4579f05b46c363a76b7aab3ec88154a07ba097d  release/kernels/divtail.oracle.jsonl
746a90d314704390aae22370c382a15b98f2d1189bc91c77ca34c48b1449038a  release/kernels/divtail.sv-hosted.log
9da3fac0dd8cc415eaf1ed1c2f814780a95e43b52f8ca64b72f4385c2b6e685f  release/kernels/divtail2.by_instr.json.gz
cbdfd3cff7f464eed88dc95738a77cdd6cf6b82663dfec90f77de43bca705a1e  release/kernels/divtail2.by_unit.json.gz
517e5870ea7ca899b1609e33da97bac03543c26b52afea51ff380fefdcd7aa86  release/kernels/divtail2.ccvtrace.gz
044ff5a2922a9ff718e8d7438748dcf60328e0fdb45f7872ea6a623e0aac4a24  release/kernels/divtail2.log
b2db6b05eb6cf4a0a7677e31d0c6c2952d5cab49d353f0bb1883fe0b2a20ed14  release/kernels/divtail2.oracle.jsonl
1bd4befcf51fe0b99956ad88203b030ca32bd560f2259ec453dcaabf0de57e67  release/kernels/divtail2.sv-hosted.log
84ee209fc23ea1b553be2b246e4dbe59a40d97ad0365f9ac11a5633761440347  release/kernels/fence.by_instr.json
ee0969d57474013a18c8bd5fcd63cdbd4068018218317c976b7df8bb097dd396  release/kernels/fence.by_unit.json.gz
2cbd68b3773e8f2e015441b26c45577c4c904ec6fa3cf664c9384609324cf329  release/kernels/fence.ccvtrace
a663e158e43caeb65b76acc58255dfc1a7d04ef2d7b5471aefc6de03f45c8dec  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
d850b7c1478e0014089c37ac5e6125b294858d8f8c02a411b7c2c40cbdf46eda  release/kernels/fence.sv-hosted.log
13a724da5b49335bd399bfe1d1bf854daebe7858b5561dbc6fe9258854321bb1  release/kernels/gather.by_instr.json.gz
b8e46b82e942519f390f03b944e7e2f60308f65ea644f2cd7132b645d128b773  release/kernels/gather.by_unit.json.gz
1c6605ed6faee91526a30ef4a3115a188df364251fd7f2e029cd96eee81d557b  release/kernels/gather.ccvtrace
4c44cc8db50337d3003f4c32e1dd81a71774bd7b946cafac7320031492bb4760  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
826f2988540201f4f5c8418eedcaae11a3e1cd8735016c235da42041f9f0b44f  release/kernels/gather.sv-hosted.log
7b931f106fc22e644823baadb23e38baf7b18a36bcaef5f20fa03b39ac8fb1f6  release/kernels/hit.by_instr.json.gz
c75be84262d46ed9f6cacfd8bd30d911ffc68ec498df03bf546abb3ec511618a  release/kernels/hit.by_unit.json.gz
e27bb0a8bb82fcf50f3a6dd50a58816b0ee313c9688f25bb37c1ea130991c3cb  release/kernels/hit.ccvtrace
94dca8f0737b8d49d7e0c3cb5bd6a2a8d9ee04c8fd06fcd574e0853256c66eb0  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
dcd614b199ba5bb70195b7300833a90fc7e0e2ca50b30d1df6e2296b418d7a33  release/kernels/hit.sv-hosted.log
3a90a2ad2a8a8b6c70ab053bdf56de8fd4bd903d8a057bf9d8aae868a9587a33  release/kernels/lanectx.by_instr.json.gz
b0278d989c924a105913a8cc45fac39f24fc207fcf2db7bf056bad6b2a8b9fa4  release/kernels/lanectx.by_unit.json.gz
50a87356f95bc9199b53242b99f0ca13432ac5ab25219ed1e2cd0015f17ba871  release/kernels/lanectx.ccvtrace
164d9ea925f30583cad59379a23776649f6202404710d17a7fa6b55722971742  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
5aff8dffab52f8ac72cdc914ec031c461c569f79894974bf890d5cb55c7a05dc  release/kernels/lanectx.sv-hosted.log
11fe2d3067b31d7f3939b42901e54bdc52312770532c59a05d84f0e700b901c1  release/kernels/lanectx2.by_instr.json.gz
56741794402882f825a7c70246f37741a20c113ed1fd6b3b735fa4b9eadb2c92  release/kernels/lanectx2.by_unit.json.gz
3387698e3f51ffb41d71cd7042eaa395b68680fc8caf40aafd015be153203bc8  release/kernels/lanectx2.ccvtrace
cb7070c1f93b113f53e6ca3846ce7a9d2368f711f4e7717f6c376a716c89ca8c  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
96dd582322830d97e2409923b29075425ef483b6acf349f066e42fbb7084c5b7  release/kernels/lanectx2.sv-hosted.log
3f2de9069968d873dbebbd057473da1fae012f4f72b89f46169db43a81a53c66  release/kernels/late.by_instr.json.gz
bb18fa83f0a7914d4a3c9782059017ee713045abbbb1218257ec2d33e5dc8fd3  release/kernels/late.by_unit.json.gz
16133eafcf5aeef49ab375b4bed844eda341739daf21a622344f1e5c230b8912  release/kernels/late.ccvtrace
712160230805c6c6855d9933c8c25653318600d256411786057acf6ecc1ac329  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
f28c7ac48fc24c8a565eb8c4b70446ac726d30aedfdc2fedd717c98bda665df1  release/kernels/late.sv-hosted.log
8b587b0de4115803e71332be7fab4d9a85526b49b722a3056d6734d7e572aa98  release/kernels/ldpar.by_instr.json.gz
e783aee1b5977cd0b35592184579453b3507477e0b1d5af4af10e10d263402a2  release/kernels/ldpar.by_unit.json.gz
315f3d4a89ae64349a40b78b56d98aedfbc6b6b622409da8a2a3f0ddbf6779cb  release/kernels/ldpar.ccvtrace
9436600e546e4ba8de2a59619cb7c6f854b4fd8a821af4544fd7b80152d37873  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
ea3d2da0a344a6c9dddff79ad24ebc6dae3412711bf8f5bea8a68b7a806145a5  release/kernels/ldpar.sv-hosted.log
d509ebef8b08b390eb1a36c66f53106c5b05e56ac52055f5902e58b06066b11d  release/kernels/lnorm1.by_instr.json.gz
c7a88696591941fb0bb118919f54ea261297db032ccca6ca42e03798f5965f02  release/kernels/lnorm1.by_unit.json.gz
19d166d6dc47c725dd3374c994459ab3c0b48dfe291c23529d1abc7c1ded063b  release/kernels/lnorm1.ccvtrace.gz
9251b8950fb958c7281d0e4c189ff9af8eaf2bafb74033d1d826a58bbf5b45d7  release/kernels/lnorm1.log
a8d85811af988a1b9fc00db1517300af3d93ec8e589e403d3b9113fa9e0ffc86  release/kernels/lnorm1.oracle.jsonl
0368b9368a944486fff6dc56504ef62de894a53896cd1402ecb58d228c4b8e87  release/kernels/lnorm1.sv-hosted.log
1d81db6eaf8724cab62ae6fd5305dade49962a177bf5e4466f8fa3c1f93d5995  release/kernels/localsp.by_instr.json.gz
ba5f519cec7e325d9f0bd76e14f3e5beacf065d11a103123e6c2bfde087b05cb  release/kernels/localsp.by_unit.json.gz
6e22e07def15305b02c51e42476b54bd42ef0db7357f5949f4cecd5ce7f55812  release/kernels/localsp.ccvtrace
2d330aba8d2603edb4dc3b562a71bc55b4a4b9ccd2c6a37aa7cf1720b4b881b4  release/kernels/localsp.log
55e3c9f36e7f7d38c0ddd38903aff4bb4509ae862015c592e6b937ea258042ca  release/kernels/localsp.oracle.jsonl
d283f8e9c996640d8c867606b7bf9c5134992d9397c7c727f71d2448a5b21796  release/kernels/localsp.sv-hosted.log
5fc15efb158b6e30aa1d43e3ebb1f130acda22353aa4bddbc0ee04ad991a8a9d  release/kernels/loop.by_instr.json.gz
8944ca1c0bb12f85eee4119e84c37c284a53311b531d39607b63349bc97f82f8  release/kernels/loop.by_unit.json.gz
f660fa82e7ee19c078a550bf012716dc7e3c8af6b687a7d37d31df7eacefa139  release/kernels/loop.ccvtrace.gz
6d734c17a4cee21461799791c775ef604c79793b35fc3d571d576cf86d539fae  release/kernels/loop.log
03ce5920c06c93e93516d8e53c3f7169f14e3593de204eacceffc0b8a3e32016  release/kernels/loop.oracle.jsonl
f47c3669bade3e573fbab53aff51b64bda8ac7eb9c3e104b1f69cb05864ee1c9  release/kernels/loop.sv-hosted.log
392833f140787a5e266c262ebf5e8bd44556458f9dea39bd511f89b9dd4d8180  release/kernels/merge.by_instr.json.gz
6fbba599266b4cbb46039d2edb84a40c4ffef8946c0fd7578c93f1ce67b167be  release/kernels/merge.by_unit.json.gz
fd342266444a1bdb45a5ef6b4f3f060b795d6d1aa9d4c248ac57f81c5f14ef77  release/kernels/merge.ccvtrace
ec86c3584151db536703c102c78effb0404e0f3d03444115d764adec34e09cd2  release/kernels/merge.log
f96d28815f8756b1f5a45ded53e6170883d2dfa10f9eef0d14b8050b1318164a  release/kernels/merge.oracle.jsonl
53e77710b4149eadf14a1dc554bcb71d66f945caaa8cc98d70c695c80aa0997e  release/kernels/merge.sv-hosted.log
3e902b85825cd0bde67ecc5b4bcd5b2cd19a34bca5ddf583980b963fc079fb3f  release/kernels/missrun.by_instr.json.gz
1c1c2ebb8e2cab3ba7926d39f46a3740bb387e5f66ec7c09529ceea5124c0110  release/kernels/missrun.by_unit.json.gz
3876bc1131cfa4b05210c278936f9c549e2dd0212be6773df3ac620cb3d95b51  release/kernels/missrun.ccvtrace
19cf4880a7dd7b372403f79d87f7a233997a12104b5bcf8a2c025e15b1de1398  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
1d26689f8dc885570e638cbe2dc7ef821e227e08164572ffdacccdf7a1d96cb7  release/kernels/missrun.sv-hosted.log
20042b764f65512f25e834973ba5fbfffd746e6ca0e92b5729f0e20b4ea2d733  release/kernels/mload.by_instr.json.gz
f999b44452c49cd8b036a8eac7f39127ca61ca71e77857c3c4abeaf6ed0d3cb5  release/kernels/mload.by_unit.json.gz
5a64458ae2ddc218f4cbfd9fa9d48d019c52e5d30219f05498b74c58b1507cee  release/kernels/mload.ccvtrace
73b6b0eeab63e9b955d41f98e892d1143f732d9a7ee51b71f4537d0e6e65f1c6  release/kernels/mload.log
8000e477b9a95dfb9f0af964e8346acb9d36f1358fd06ffc4ff7cf599d2b8868  release/kernels/mload.oracle.jsonl
1eea8832e02d8125369d020e04811ee8e41b4f823b53d4892413539c66b3b68b  release/kernels/mload.sv-hosted.log
1060d32b44ecdf2eaed3e2604c74d3b20a86a3d16eb7c21f35b542ba4ccd6f65  release/kernels/mlp.by_instr.json.gz
c175e2f4eae71b8853ed69091940bd6cf05febb091b3244da9b227eae50a2ba3  release/kernels/mlp.by_unit.json.gz
96db3ac3c085ff499bee3668b77f6737a1fbb6f9dbdf35cbb7a81aa08d0c61de  release/kernels/mlp.ccvtrace
3e261edf52298321aeb03bf10bd576bd50a8791e98593a8a6ad70de7f13c0abe  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
360afcd4366c4efeab48fdaa93818cd2ad7b3c477a7173064e474414daa5f502  release/kernels/mlp.sv-hosted.log
9fdafd73235b6efbee9cac45ac78fe7d3fc3041fdf8ce527cb1289c3e8cd1d8a  release/kernels/mwmiss.by_instr.json.gz
5b35b45330993cebd05af69922f31554ae61215a7aa84fe57ffade4fbff1dfc9  release/kernels/mwmiss.by_unit.json.gz
33f93456d2d0729289f959e86c0aea977bea7c2bb0e4bc2b508222fcbcab13a8  release/kernels/mwmiss.ccvtrace.gz
814fb9da149a921825e27b0e3a33d86b57b2c453329eeb6af683088054204ee4  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
60dc675ec329320405d4ac29c2a2b65e72d04b32bac605e7092bf088d9e0fbd7  release/kernels/mwmiss.sv-hosted.log
72485872e79824953fb9f5e68b2804cedcd3e9260584b768c72a1b154fce8fdf  release/kernels/narrowadd.by_instr.json.gz
1b2bd52f16bfe4017c9a5d7d78a7b833d47c4b91364ae1afc53b18aa69c045bd  release/kernels/narrowadd.by_unit.json.gz
46425ba8db6cb0d01e85d5e02e50c5b77968e77a2c5b03b20947b920d0f58db2  release/kernels/narrowadd.ccvtrace
005be5e2beef165ba9f7c41d094d92825310c97c6b19aec8ffb4e8c702915267  release/kernels/narrowadd.log
40a2cf629853dd404bb06b4a07e35abde3d12efc13f26ffe28f923daf2994574  release/kernels/narrowadd.oracle.jsonl
e3801ffd1822d0252d028b90f83d64031a689d0071768d341ee3a9ae2cbc4304  release/kernels/narrowadd.sv-hosted.log
463938507cc051ded54df31748d36c7ab6b9e565d9f6bdda262581cc5aa11172  release/kernels/pgcross.by_instr.json.gz
fad203013fea2ea29b4932d5d3374c0b0ec14be2d062b2ab0e855960d13100ac  release/kernels/pgcross.by_unit.json.gz
73839bfb68e40fbadc3230c4fd4873db0c0168cc7b6321b41806111f966cbf3f  release/kernels/pgcross.ccvtrace
e74eb96709216d495090184154f4c87c0ae01943a732ef05c8f0e7f9eb565bc7  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
3a1e153f179b395851d1cb71a9759afe092e7a0a2b75b3e064dfe6badf201fe0  release/kernels/pgcross.sv-hosted.log
936e10d7e20f59e34f9c71977083c7f690bf1f30d99e056fb97be6ee6eae7eaf  release/kernels/pguard.by_instr.json.gz
af00f4a5b99984687ffb8aa299c866718f47294d07c617e2bb995ecc5059ae4b  release/kernels/pguard.by_unit.json.gz
8de83a136e8061c834e7e6c54b5357388009de4a719e8107c76de8bf75e4b0a7  release/kernels/pguard.ccvtrace
12c126ae06c3d8d3b8f7afc55edf14f74e4ddbe17ffc8658690baff314dc3555  release/kernels/pguard.log
690e56f1cb8d97cbf67124b7dff3ad0a90cb8981814cd1709cf0cd0e035b3bd9  release/kernels/pguard.oracle.jsonl
5519e4e5e7a18988ddb8f17a77dd0055b574b670c679b451780070a9cb330d92  release/kernels/pguard.sv-hosted.log
a231a7d26e89cad0225758e140a2facd3f11e471ec31ccf0828d9e3300ed4c44  release/kernels/plog.by_instr.json.gz
ec2d3bf127aa2e67f82d3943d6229300e94fb4dadcf569a26b66824f81b90f96  release/kernels/plog.by_unit.json.gz
551f1d11f678fdfe402a7ef1f357624fa6cefc8b33b9b1a996868de18830d370  release/kernels/plog.ccvtrace
ebe39aa29c7156087b2bfa2df33fe4192e740304b95b08451eac665df194b819  release/kernels/plog.log
0c99915e2da60f4670da00504a6371d7d17701d4431e733a3ff8fa98a2030d6a  release/kernels/plog.oracle.jsonl
d321e65be309a7c026459c2e7e1541873248c0447ac263af2693cd24bfc6db35  release/kernels/plog.sv-hosted.log
72684c0dae79d2fbc779e51dc9d7ebf96ec05e8b5ed956fba36bd2687513c11b  release/kernels/pmovdiv.by_instr.json.gz
69160d6ef71a54917b5f692226850b9326d5e4066001eee79411279c3cc71fb2  release/kernels/pmovdiv.by_unit.json.gz
ba4dbacb31c6f18ea252c0329e4f28c44adec65f4d69385a64411230693f6897  release/kernels/pmovdiv.ccvtrace
bdb13e85282cc1b0aa8c40a3e23f22fee7042de9b6b1878de0ee79c30080b8c5  release/kernels/pmovdiv.log
7bc646cff6166a51bdce03d7c1b7209e871f0a91d743083a9b910a80bcd0b33f  release/kernels/pmovdiv.oracle.jsonl
3f71e4da6af498425c92ecdff41ca74e6b60d473fbbbc277acfc7964a0b6ac53  release/kernels/pmovdiv.sv-hosted.log
10cf45e3eccdfde98bf2f3a7437158976d59af37ad6b91cab252a923968fa2ab  release/kernels/predkill.by_instr.json.gz
91f829f4f7da55b68f96c7fc2e5136f06937fc486a70ab3c098a180386c1fa05  release/kernels/predkill.by_unit.json.gz
585f0831087fe1bf1b1950c5229ae138e5d8075a13783f8250198e1866159677  release/kernels/predkill.ccvtrace
f3c17d71e95fb6a6eca5e4502a8f337cb0682e91936b1a838ba4ab7d005882ac  release/kernels/predkill.log
c7e0520a05c39e38fa15182cb9dce2cb4e69fa6f6ddc5114c55ecf481bfc8afb  release/kernels/predkill.oracle.jsonl
a2fc9d35de47bdfe07e8353206d936a7274e039012ee808fb49b6ec08507bbc6  release/kernels/predkill.sv-hosted.log
9c164ed1ace8a0852384ac5e0d454a4a0ef3f1e5d4e5baa2e3a4cb1f2de355c8  release/kernels/predlane.by_instr.json.gz
259e62f9cd88b84332e964fa346a10587343aa047e6aed2101cdfda74209fc02  release/kernels/predlane.by_unit.json.gz
bf82ab7c0a12865cbdaa6816bc4a1311ea7b6ce67744a7724f0a9d3f7f7059bc  release/kernels/predlane.ccvtrace
cd697f347411723e5aaad946a619119ee1f8383d1d0e1a082e90cfeef790eccb  release/kernels/predlane.log
c45f4177b9e84fc8a6e36b13534a0c7636eb30a3f8531847100ce5e23bf404b1  release/kernels/predlane.oracle.jsonl
23e9e11e804aed213b3cf686e47c63b3dde38522cfde2415e974f1b512c90744  release/kernels/predlane.sv-hosted.log
a04cd574c1b237b14d2527f080f1ac9053ed9844035056495c356ee523b16e5c  release/kernels/predmerge.by_instr.json.gz
daa397f99e1bb0dd8d0aa22916a994b65d9458176b6283414904883d1c4d6ba2  release/kernels/predmerge.by_unit.json.gz
0c2a7771d45b20898b4f7172d9b06546a07deba02e8029f90c53a20c8ac143a8  release/kernels/predmerge.ccvtrace
b8050d85ee93cf0f84e45672962c63e590223e45a043aa9512a6fb6a61995cae  release/kernels/predmerge.log
6c737c49434bcd08e3e0814c8b1dbf15c586ae74f7929ba3148ddcee2c62c845  release/kernels/predmerge.oracle.jsonl
ba5bd9e9a108966ce97275abc0dde7dc2b0a626fb5a75fbb122ab1d8e93944e8  release/kernels/predmerge.sv-hosted.log
34ddab9e406ce82d94d79eab4723f80ebed1ae1547f1a46174c26fe984ca62a2  release/kernels/predspill.by_instr.json.gz
454e810b3734bb1a26b06d2cf58f48721b2db0f78f83b7eb053e2cb057c2bf3a  release/kernels/predspill.by_unit.json.gz
4de5e05b6e7aa8e9ceeb6f68adbb5ce4f38f2d0de2f09a81bba0e4a5aaf1217a  release/kernels/predspill.ccvtrace
2a3c31c624142fce5f758e089b1b7ea5428f251a67cf206f826885ccbf94cc92  release/kernels/predspill.log
b7c84c6478117ffa0f06da0e6ad1e4628e2683426a7911080810e78e06a5242e  release/kernels/predspill.oracle.jsonl
b5eacb93c9a6821cd300d78a222fec4163be00e06062e83a76bfe06ec9b2b968  release/kernels/predspill.sv-hosted.log
5fb4e81102d9385b9b523de9a2266187deea626c4f6e81afcbd223f81d12b7d9  release/kernels/predswap.by_instr.json.gz
f00dc8ff07bb0824f0fe1a26b76bb930cb7cf929e724e6ec5e055fc46da6238f  release/kernels/predswap.by_unit.json.gz
a57a648e3c98d45dac1303ed9ac22fa504c43478131bdbf8153573ef90a2e1b3  release/kernels/predswap.ccvtrace.gz
9900537eb3cc85165428cd91f92b9f62c9d9309c1674466e0a339cd19e8e7e86  release/kernels/predswap.log
a6d4f7ed517553816d889c7c9eeb6bcfd1f6c973fbf682ecb69f3c2de619f7bb  release/kernels/predswap.oracle.jsonl
2badc8203d7fb3241b86a3405d5af6b51d355d36c4e11c18cbb68851d1990b9d  release/kernels/predswap.sv-hosted.log
37bc1afd44ce7d2d18c80cd94b7dd02bc407b6f14b1460cc4b16c07248227736  release/kernels/privwin.by_instr.json.gz
495f345403235222c7529bd3befcfa9ca160bfde45d96e599acc1d12547f64e6  release/kernels/privwin.by_unit.json.gz
ce2fdfb26fc68a304d586e9cb4e51a346428a48ce9b83122c4548d23b5916043  release/kernels/privwin.ccvtrace.gz
320690110705966d9fcc75059fa75078ff98b98bc7b0664269cb5c89e98e727d  release/kernels/privwin.log
861f686fc4480363472908d679d8815e8c957d768e7ab32c826930527b0fb7a8  release/kernels/privwin.oracle.jsonl
49ba07025075ee7d9c8221d36ee9a50030de96ca374eae656e9f423410c479d8  release/kernels/privwin.sv-hosted.log
d365fea94a26e781b8cc2e494d61bd4dd7bd26c3927b76e037b2bea583d65939  release/kernels/provswap.by_instr.json.gz
fb9b16ef69cd4dcad324efc290464cc2234b0ec6a11408a552e86a3c5a37d6d8  release/kernels/provswap.by_unit.json.gz
6e1cc46632ec6b1fa82b8e03924a9f905ebb86b5becee533d9ddec8540edad3a  release/kernels/provswap.ccvtrace.gz
8c739875b17e85e80ea63c43b7e67b62aefdaac87dfc57cd04fbe4aa536e7ba7  release/kernels/provswap.log
c9c32a793d54cc7401477f582487f7e8b345b2669a75337b8d6327120d98e5dc  release/kernels/provswap.oracle.jsonl
4f0e3e041dd79bb2b0f08c74a180ec4bdf7d64d37644c9458d7c8821769d21cd  release/kernels/provswap.sv-hosted.log
2d2cdcf9deb57428256cc7ed6ff450385ba22fef0bb3fe0557ec787a0b63d4ef  release/kernels/retmiss.by_instr.json.gz
396f9f79a48cc0994a667283f257fad7c93ceba7c56fe3620f55b1221fdc109c  release/kernels/retmiss.by_unit.json.gz
ff791cb91b0471658fab652c743bf1f02a45d50b2fbb9f63e0a494e49325565c  release/kernels/retmiss.ccvtrace
f8e13a3c01ae74f6ccd222d31874f124b8b22b317d5863166f03f7bf1ef00651  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
70592e58d43e6ebebf722b89be15363a2d4f660face31dfad7b2558a6942816a  release/kernels/retmiss.sv-hosted.log
6ccc39fb727c6665f42b1ec309a7644385382b4cfac222a28e33b21b53a67766  release/kernels/roconst.by_instr.json
2aafba96f5c86db94967c0d398d1c420456520a3e8b8f8ffa81ec0eb6f3c7ad5  release/kernels/roconst.by_unit.json
4b2ce3d030c5aa336c8d1d3b5d463751ce2372595607f0a42bb24aa147ee82c4  release/kernels/roconst.ccvtrace
7063da9d2fa33426a309670193c93b7b8d5b78012af578dbb78d04d7e0246e9f  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
e7442d9d65582b69b3e2ccd8f1d9be38af7340477995459dfef682c4fbc3fe2f  release/kernels/roconst.sv-hosted.log
f4531c6a72407ffff36d9892895199247e17c1ff6e3e687f8d93c6dd388d84f5  release/kernels/rogated.by_instr.json
08b72c5c2553359a633db920a116b5ba555eaf24527f68cd1a5c61026a126d0c  release/kernels/rogated.by_unit.json.gz
b8f6f9ae37c465b030cbe0e1752ac87ad1e9afb42e9409890deeb055634874f2  release/kernels/rogated.ccvtrace
cf582e23b5b7230b2039c4e6b116fe4897e5fbfa881817ce755156bbe174ee08  release/kernels/rogated.log
7cd02bd4cceec5a044d6b4d6a80df1e68ed0ae71b0b2a953143636d5b809ea6c  release/kernels/rogated.oracle.jsonl
1794fade9e38ab25f9b83912b73d111050c5640560c791f9cf938585c471e2d9  release/kernels/rogated.sv-hosted.log
65a3c235705d4fb7cbf415e4b88e5007c73f7a978ef9fb099eddd426ce3c1b8d  release/kernels/rokill.by_instr.json.gz
77154d3b26d8b488b9717a3bbfeacda793e8fae0f4979d4fdaf451925b4db561  release/kernels/rokill.by_unit.json.gz
c8b36d2613a8e0b7c7d877e0523ae5ecc51efee961f691eaeb898884cad5373c  release/kernels/rokill.ccvtrace
2b0228276b92c0f1219fbef302ec8a0a12e7fdcba847ee3ff7627080afff3bd9  release/kernels/rokill.log
94efcef96af469a512d346ce61623980fe86383188eaebd55120f716db596f14  release/kernels/rokill.oracle.jsonl
cb27845ad7a1e4f0fb5173f44b5810adbaeda3b2ee2c43b16bb11bd1c15185a7  release/kernels/rokill.sv-hosted.log
e554b37ed3e3ee386a2097c2fe46670a0d59ead5cae53a36364a5fd8730cc6c7  release/kernels/rokilllane.by_instr.json.gz
578719edeef8c39ca59e4f1ccbf570b073f9011dc4313ec530d0e255bad501c6  release/kernels/rokilllane.by_unit.json.gz
15e23bc10795ceb6485f6327fef37d0b16e7cf592c8adbaf1b9c319f3d5c23d1  release/kernels/rokilllane.ccvtrace.gz
8780c4844775d42a7be95b36572eb5a926c70fcc0b81a66d5a9f14ad0930bad3  release/kernels/rokilllane.log
f5ca6e666eff2f44894df74a291b43b3c0e7be0a63a47d795fdefd7b22016f45  release/kernels/rokilllane.oracle.jsonl
5f7ab2271ae9167a19fe557ffc9a711a415b51364ad23572b2d8ac6f0ed14559  release/kernels/rokilllane.sv-hosted.log
f50a48dcf930daef6915705eda0b3985d5ebb9cfdfe8624bac8106fc6cba6605  release/kernels/rolaunch.by_instr.json
94568d8da609bbfef8cf653550ec2669946531b243c396335ba5b62088030322  release/kernels/rolaunch.by_unit.json
ad5af903f71ff15310cf2648bfe94bcfcf84d6e54d742e3a5e0bfabe4b228be1  release/kernels/rolaunch.ccvtrace
c6c80f39d1485bdcba90007215d9273099661423cca337add6729d6aad71403d  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
e02fe5902b3b077c744c2d0ef7abef7c51273dad8156f6b55d09293d6843e266  release/kernels/rolaunch.sv-hosted.log
6ccc39fb727c6665f42b1ec309a7644385382b4cfac222a28e33b21b53a67766  release/kernels/rolimit.by_instr.json
292ab4c29956bd6cc092e51ca9e88c7ceceddbe458aadf707c6a0b1c0ac35a5d  release/kernels/rolimit.by_unit.json
a55715ef9e8660b6ee2624c715f48f0d5ce26e3370137cca02c4b8f70e5f1b28  release/kernels/rolimit.ccvtrace
ac0039152a573c516126884c0d26d7a52260473df96f28ac9a3455412554399c  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
05291d29756eca3c29bad74a0b044c7ff33fca8c4ba8a1df2c036802b6bc01ec  release/kernels/rolimit.sv-hosted.log
a512f979488d1c12fce22f02a6765b7622d4c797f807574b6e576848db9eab2c  release/kernels/roload.by_instr.json.gz
3fe41d19088368ffb81fe8a1751c83266654fd006aedfdd1bcecb70159cf70c6  release/kernels/roload.by_unit.json.gz
c6639300ef79862e759701971c234e67cf53875add8f21e9dafdfd02c50b9c5d  release/kernels/roload.ccvtrace
44d196321bf658d0e2784d3baa91bf56040b5715dbef2af21f4edebca0bd3f8e  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
08c866a8cfdc941e080d2c09ba48d8066145dca471286c426919214d89e48c52  release/kernels/roload.sv-hosted.log
7b6b9ec11d50f85ad2f33e6d099aa22156775d99dc6e81accfdb160a3bff10f9  release/kernels/rope.by_instr.json.gz
252a4e4e0791c7f30873be1ed7f2274367f76789be952dd5681d6c2cd8cc14f9  release/kernels/rope.by_unit.json.gz
3a26aeffb6cac291eb98707f221dc5c9038e878649f7217c68e50be7e9a5fac9  release/kernels/rope.ccvtrace.gz
9f5ad7d0fd5aad9f075f8f0eaeca5991ca502039db699be143dcb66b0be2bf4a  release/kernels/rope.log
d55f9efae392dc8877c102c01c0810e7654b666b6ede386328108164c6cf88f3  release/kernels/rope.oracle.jsonl
c6eb01a72677ac60d10576c6d4d6fbd0e60e150d97559437ea387c9bcd5f53b1  release/kernels/rope.sv-hosted.log
16ed16479a20beaeebe167abbd7938df6725b05ea79dd64ebfef0f0dc6ff2e23  release/kernels/ropediv.by_instr.json.gz
0f10881202068a0f45b9b7fe201d7da64ac3d36b91b9af43ac7cc138207ec3d0  release/kernels/ropediv.by_unit.json.gz
8e284636438a8f5e7d884db9a3c1e1f601776ddbd794951eeccf144711c46bf4  release/kernels/ropediv.ccvtrace.gz
22f1b2d306a8f1f1886be7820c585670756d137deb9b8d1f25ebe8b7025fc785  release/kernels/ropediv.log
10c0ec6ec18b7b44638c790033109198c079d07c1537bf193353ccedd00a920f  release/kernels/ropediv.oracle.jsonl
4654a21a7554e01a3d52cd0f12d182083f84041a017c2a274e2e34476f102178  release/kernels/ropediv.sv-hosted.log
fd2c7286cbac879189da8824f98836a39a72ed2953459e1736361c8144bf0b08  release/kernels/sel.by_instr.json.gz
5a261fa9fcae93ca1823d449c78d73594af35a8f2aaefb5cddbe3855f66d5793  release/kernels/sel.by_unit.json.gz
28a2c68e19e7686e7f1d30477eef947367d6a0a84b5261b400f8590b382d3671  release/kernels/sel.ccvtrace
ff8c01ac439a2a2e5cd4306c1c1af694881f3e240db579ba12f0cb76f837acd8  release/kernels/sel.log
87f6a81e8afa004c8039bf2f61c90176fcf29ab29bb17ac44aa016a5cc8438fe  release/kernels/sel.oracle.jsonl
cf2a83a9ea6288c5086d4b9d82e713576dbe3da69c5153f77e58f62a550bc024  release/kernels/sel.sv-hosted.log
9dab42fceeac40d42eb0b86c694249ddadca9c321519d3ce679a22f93d34ad50  release/kernels/sized.by_instr.json.gz
b4a4632006d58077e377401d2938a8cdc54cd6036a721bac1f28f5b804ad75f8  release/kernels/sized.by_unit.json.gz
ef844861e8834e0a8e9dc0e31e2ed84e6e17d8f774b236ec89e5fa7a5765bbeb  release/kernels/sized.ccvtrace
4036e16e9810e4a3c8a8bcde1a04542590be53df454eba1d2ad660b4a8040d50  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
0697f70bc64d00a51231bac47bae3b38993ab13e33f68af85287b1abe422b08f  release/kernels/sized.sv-hosted.log
c10cb52d8845d5674b4840b44be53c9de9c45a28d1e08a822a655f099582ff3a  release/kernels/slotform.by_instr.json.gz
294f719e4482eca97caafab8fb621bd5e0915cf7ce136dded6c7f8a9a44ca20b  release/kernels/slotform.by_unit.json.gz
502a255e8e339c56e882f9d48b4e6cef2d27b9c1768ab18fe835206132b954c9  release/kernels/slotform.ccvtrace
d33f18c09eef21f91dbc166b5ebe8e558dfa8d70d28a6a91e9dcd6d5b18e4e6e  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
6870d2a93b9f4f026b2a02c9d44f75a16c9221301cc8d30b5f066af5fcc9f0d3  release/kernels/slotform.sv-hosted.log
5d24dd889989c13b6f61188a21006e8a28795c677be21178c2b95d6ddd80bc87  release/kernels/spinwait.by_instr.json.gz
5d9c107a9105a32bc52d9ee2e8978034cccedeadcd24e4cdac392be86faa0c47  release/kernels/spinwait.by_unit.json.gz
e7d08b5111871e14ecc17fb0c4d132671f02cef8277a16e979e9c3c6f23833e4  release/kernels/spinwait.ccvtrace.gz
c61e7c88167e42b3682b5cae5026db94dfc68dca4f3956d1e061e80de59db87e  release/kernels/spinwait.log
868920637236c878b33779bd450439466fc3626996a3164573dc11d437d5c709  release/kernels/spinwait.oracle.jsonl
1f683c07773d20c73990c8583118929949db4f0c0dfe51d872154ac8a7b771f4  release/kernels/spinwait.sv-hosted.log
3146d75e54c41f752a59c92e296b0e32cd04db8ea2c7a6cad798587e2cecedbe  release/kernels/spmbank.by_instr.json.gz
f58fa458d4d8612a0a54f470aa4f90c9ecc614dc5aecde9bc4d33e0a7f67308c  release/kernels/spmbank.by_unit.json.gz
23e52d353bd28e613abe6923bda6ac0c91b2ef0b3c713170fbee92d08d5a373a  release/kernels/spmbank.ccvtrace
570d9c028f5c090519689730e1e0428d2c2207321be7ca28b62456e7241a479b  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
0821b24a11e996bc1515a3cfaef62ea38540ffb55f88480399a8851a0c44f908  release/kernels/spmbank.sv-hosted.log
c08a632a658ace476040cbaac36c45c737182ab0aacfb41cd59667422d259d7f  release/kernels/spmlast.by_instr.json.gz
20980db57889b945e44f002c071bb83d6bacd044b99a008e80fcf62cf998ed52  release/kernels/spmlast.by_unit.json.gz
60e962bda2ccb9ceb87857a14ebe9933db61449cfb4f4f65e6bb5f6df2abc39c  release/kernels/spmlast.ccvtrace
3b74960b66c6ce074678c7357c30e363e210012edd4aba7cb3defa9a102caae1  release/kernels/spmlast.log
058bd26df96d7abac4295d031ab57caba454dd288a7dc17e70f3a95259914bff  release/kernels/spmlast.oracle.jsonl
093ca54bf095f856ad9711a2e8204c31bd83359564f0f21504bd7cd87d7b1519  release/kernels/spmlast.sv-hosted.log
df0f1e2a2d3e470f11fa67ff99eb0fc72334630b1c7e6e8d0c14b73aabf1a633  release/kernels/spmrmw.by_instr.json.gz
b38ad503dd759d8ccaf30195abfaaf13d952c52933017bf466a6ea4d1a29c54c  release/kernels/spmrmw.by_unit.json.gz
a6a3626528963d9d3d713c8a2125f16dc5a779aba6ba81ff112e4b29173bfef2  release/kernels/spmrmw.ccvtrace
cabf40dcae326a69ed524d735faf8f35cfb9f769564180c223cbdf504cf0e95d  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
7d33ce5df0191449a81c17c603b1167125d979c3d97a4d9a57f8471f193e4590  release/kernels/spmrmw.sv-hosted.log
ee14382c5131c40d73d30ba03ce5bfd9639ea39320637a156e212bb937f8ac5c  release/kernels/srd.by_instr.json.gz
30c8b4521e185ad1cc68a941b57c210cc84a0bf94c5025055353b0294f72c0d5  release/kernels/srd.by_unit.json.gz
620ee981ac0228e794fa5467dab4f6a174bc927b66a0182e026b52891efad258  release/kernels/srd.ccvtrace
867d32d6ddb40e8f428296bf9ea6bfb6ec8c486c859217ec0bfe6fd49149db17  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
88ff5882b7bd208589d030d409736c4e98284608f12587b0046af7435a6ad3b7  release/kernels/srd.sv-hosted.log
a7a94125685cddd46d79be406b86122bb14253c56e2fcb8abfa3418a49f2d736  release/kernels/stall.by_instr.json.gz
7c4f788e830b1f9d1c86215b291e7404d62c9d7b2f90258f4b8579b13d6c0023  release/kernels/stall.by_unit.json.gz
0c02b894e93a1f7456c6bcf5eb3347546604c5e5de3b0273bb29748137229711  release/kernels/stall.ccvtrace.gz
5f178c23c80ca7abd1e817ca676a3ae674ba62761ccf734fd9028e47745b06d2  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
ebf17f40c01db2464105d237d93207491f8d86feb57d768a2d58467b01177c7a  release/kernels/stall.sv-hosted.log
e0a1037f8ec39bea5487561adb7c315218877d204fdd98d6d43e59e139166345  release/kernels/stream.by_instr.json.gz
24b2254d92c3ce7b4934403d6575fa7476f8c1614dd1c6d273b68057e3a3f782  release/kernels/stream.by_unit.json.gz
d955c541ea62002319a2b9a8bbc120f17ae2904af1e652a5865bb7316ca8d148  release/kernels/stream.ccvtrace.gz
0089e3dc6f8a6fabf2710e8832dc4f53332464f279e481abe5cc077c100124ca  release/kernels/stream.log
889029a6efd1eb4fe5ba22a085974ff59107044c44255cc3de5c186597612098  release/kernels/stream.oracle.jsonl
e16d56af7d137bf60f3a67a04a37ff5aade649a91ad364e629471804d21012b8  release/kernels/stream.sv-hosted.log
e44ffb06795c5d4b5d805010a7af8f2659bbbb31ca9343423fda1a69fe0bb7f5  release/kernels/swap.by_instr.json.gz
fa02174ce0485575fcf9a90fdf30a79032fd057873e9b7298562f1b81153b655  release/kernels/swap.by_unit.json.gz
8935c3cd8c72a481df650e44d15f4002acb8be29561cd4bbcb809f3356972db0  release/kernels/swap.ccvtrace.gz
34883df0459d1916ac901a3d385bd2af639748e5a156d2b23b05255723110f68  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
0ad5cfd2c8e7863ba3601b8bc927e96662ee65551713098632d25b5ebbcefea1  release/kernels/swap.sv-hosted.log
8706b58de2fa91d7fc05a083485a705745ff154788e6d1c2f79bc7a83e64b6bc  release/kernels/transp4.by_instr.json.gz
e7b9e29482181e3c7be09dd673f03dd79103bf6a8cea011fbfb1fb5aec1757a5  release/kernels/transp4.by_unit.json.gz
353c0e2702782c5df1c7b5826e2ab09d3b94fb173e9a6a4fcd8a43558715647b  release/kernels/transp4.ccvtrace.gz
c5c03803e89b3f6fd8353e50254c3575a35dd7507629e551a7b5c4954ca5b9ff  release/kernels/transp4.log
06396ace3ac19677fd39c700e408606e5bdbacb24997d663bbe8872e63dd74fc  release/kernels/transp4.oracle.jsonl
17171e208ff61704c6c96f6da7252788a6a78ffb726022db39db84a5eaa1a136  release/kernels/transp4.sv-hosted.log
9068429ccedf5ea391e929b630daf0af57ee6143600be0554978b0fca52f3c2e  release/kernels/unal.by_instr.json.gz
5d556842a2809034e4e19eb3a3616125362cdf77ba65ff7100be2d626acf54bf  release/kernels/unal.by_unit.json.gz
0dd9e90070b0120510272dbbeb8078ce967113a2958f4c6f528deba67c72ebcf  release/kernels/unal.ccvtrace
d4acdf2f3a6a4fcde9ab21e8756b7e8cf2e81115ed18d060347900f37e4d9137  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
4f820d60405685fb488e1875ebf367420d7004c02c11420895474431ad8d0975  release/kernels/unal.sv-hosted.log
00437d0ba451eddcecfeddfdb2fbd3ec5a78d0f2fef8458d3b3942f3edd04eca  release/kernels/vadd.by_instr.json.gz
d77565a81c6b9761210d27d7781bee592f4a83190d1847632acdcb80a282ee21  release/kernels/vadd.by_unit.json.gz
b8509e9d4db0a8099bab9dff1728267d01b043b32c31954d30ed436823413038  release/kernels/vadd.ccvtrace
7ed6fa97edffd02bff829d76244dc4c4d9e8f6c2163206dcf96c9712fd975843  release/kernels/vadd.log
0276b6d0611a4bbcdc004ab3987214aea138245bc7217504147331689a9c0880  release/kernels/vadd.oracle.jsonl
22c7c635f3f9c89ae8330697a3de84823c21db94436caeeea98b17c47f6df1d4  release/kernels/vadd.sv-hosted.log
0918650dc9008789262fc1691d1c94f24cd1777461a6f9b802c7e8f240fadf37  release/kernels/vadd4.by_instr.json.gz
dd8ba5b91ebe6367d15b21cb10630c75a9df4d651a4191edc419f0957d61d746  release/kernels/vadd4.by_unit.json.gz
da630415f28b61cf32ebbb4567532ed7581e159bbd7890a39443bebf26a5925c  release/kernels/vadd4.ccvtrace.gz
4e6ab0d48231e5e835c59a9aeae2d439864796f2be6f0ea6b60cdcbfa307c2ec  release/kernels/vadd4.log
225aa18fc9f38aa9ad615aa11de254337d59fa705877553d873062c68366e0db  release/kernels/vadd4.oracle.jsonl
2cbbf200ec8b583cd5c569984be226a7896f1f070d83dce1e2d9f78afdcf4c28  release/kernels/vadd4.sv-hosted.log
fbf59fb0e19f767004a984a32a4da1c3c9734c9fdacc7f0c0f39536d5b210c11  release/kernels/vadd6.by_instr.json.gz
afb2f938c822f3f755cfe9b6b6bd3c6cf8d3de63cbbad7303a99d34f64c7ff7f  release/kernels/vadd6.by_unit.json.gz
8bcb574f5eca321dc2e122dae33748827be67c208207f0bfdcc794bfe9440d2a  release/kernels/vadd6.ccvtrace.gz
05638d29d4673882a4bcf20022c684889f65f3e4cb3ede6ba68109f0b746a436  release/kernels/vadd6.log
10335385a8b6359c5e8310565561a4a5febfe318ef4ea0a6e537be2d372c54f4  release/kernels/vadd6.oracle.jsonl
62b28ea2b84ffe9627ad1674626ac46f881ab27994aa13472d6ab424b7cc969c  release/kernels/vadd6.sv-hosted.log
124d4919d580c6385a839826d5acf9b865e7ed5680d0a48deb707d6779f375fa  release/kernels/vaddslow.by_instr.json.gz
9760b2bf68dfbbc01811bbc8b5d9fd004526f445c53bea618c1465b72ea6df41  release/kernels/vaddslow.by_unit.json.gz
fe950caec41c39a50bea999e66a21a109c16bb494d3d1d74b40e91ffd7ac00fd  release/kernels/vaddslow.ccvtrace
b2c815b22a195647abff34168d35e91460c41d8f300f0907ded79addaf165057  release/kernels/vaddslow.log
e9e6218e8b8450e9f9ff6b39d659c994a1e51c527a0c5bd10d18b5658ae0e344  release/kernels/vaddslow.oracle.jsonl
f7a3cc14e652679dbae84bbb2bb19704af97835e9413c0506271ad3ee6d6470f  release/kernels/vaddslow.sv-hosted.log
5357960c1179d5b84bf3f35384e5e93cc62d6da4c34d9a74e7cf5ec8a35f67c2  release/kernels/waypred.by_instr.json.gz
4572747f2eeb7579ecfc4e163998c8d5722721234303cbaacca45256710b20a0  release/kernels/waypred.by_unit.json.gz
1206263a366bd5ab193adaed1c088ddbd1859cc2285402d0818ecfb1e020540c  release/kernels/waypred.ccvtrace
3544c5430a8e5ad64a604554b4ce95d9c08c51ea79365587495773095f642984  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
1b1a88f6d3b1fccccf0833ecfbf7d460cdcf566c6184425b2ec581bedfba9a03  release/kernels/waypred.sv-hosted.log
a70011dd1b992ba7e1cac08e9c20024f73b6f4ce80105a2bfbe6b8c870ba81c4  release/verify.log
4050f057667a3e2c4572a6cc7f92881e0a95b7f2818478efece36a53f6d37beb  release/wiring.txt
```
