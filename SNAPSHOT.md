# Snapshot snapshot-2026-12-19-64be2e6

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-b38c7f66-le34d0` at `64be2e6ad780b824c1b165dff0aebf96e8e209af`, and this branch is rebuilt from source by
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
| Source | `ccr-b38c7f66-le34d0` @ `64be2e6ad780b824c1b165dff0aebf96e8e209af` |
| Built | 2026-12-19 (UTC) |
| Gate | `tools/verify.sh`: RESUMED PASS (38 of 39 sections carried over from an earlier run of this commit and tree) |
| Compiler snapshot | custom-cuda-complier `release` @ `40b24d4fabae3d44b54aa3e8edab478bf2600783` (source `37d1249233c56931fe6264afefd82ceb315d5773`) |
| Verilator | Verilator 5.052 2026-09-05 rev v5.052 |
| Icarus | Icarus Verilog version 12.0 (stable) () |
| Yosys | Yosys 0.71 (git sha1 b4c586fd3, Release, GNU /usr/bin/c++ 13.3.0) |

## Kernels

| Kernel | Result |
|---|---|
| `addrhigh` | `name=addrhigh finished=1 cycles=1258 from_fetch=186 retired=5 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/70 violations=0` |
| `addrlimit` | `name=addrlimit finished=1 cycles=1269 from_fetch=197 retired=5 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/70 violations=0` |
| `addrneg` | `name=addrneg finished=1 cycles=1256 from_fetch=184 retired=1 issue_groups=2 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=30/70 violations=0` |
| `atom` | `name=atom finished=1 cycles=10039 from_fetch=8967 retired=29 issue_groups=29 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `atomf` | `name=atomf finished=1 cycles=5850 from_fetch=4778 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `atomkill` | `name=atomkill finished=1 cycles=12553 from_fetch=11481 retired=1652 issue_groups=1652 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=52/70 violations=0` |
| `borrow` | `name=borrow finished=1 cycles=1272 from_fetch=200 retired=7 issue_groups=7 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/70 violations=0` |
| `brs` | `name=brs finished=1 cycles=1272 from_fetch=200 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `byp` | `name=byp finished=1 cycles=1303 from_fetch=231 retired=14 issue_groups=14 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `callret` | `name=callret finished=1 cycles=1455 from_fetch=383 retired=40 issue_groups=40 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=37/70 violations=0` |
| `cas` | `name=cas finished=1 cycles=8217 from_fetch=7145 retired=56 issue_groups=56 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `chains` | `name=chains finished=1 cycles=1269 from_fetch=197 retired=29 issue_groups=29 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/70 violations=0` |
| `coll` | `name=coll finished=1 cycles=1251 from_fetch=179 retired=24 issue_groups=24 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/70 violations=0` |
| `contend` | `name=contend finished=1 cycles=6723 from_fetch=5651 retired=7104 issue_groups=7104 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `div` | `name=div finished=1 cycles=2151 from_fetch=1079 retired=144 issue_groups=144 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `divchw` | `name=divchw finished=1 cycles=1286 from_fetch=214 retired=5 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=28/70 violations=0` |
| `divtail` | `name=divtail finished=1 cycles=1815 from_fetch=743 retired=96 issue_groups=96 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `divtail2` | `name=divtail2 finished=1 cycles=2691 from_fetch=1619 retired=366 issue_groups=366 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `fence` | `name=fence finished=1 cycles=1259 from_fetch=187 retired=7 issue_groups=7 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `gather` | `name=gather finished=1 cycles=1462 from_fetch=390 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `hit` | `name=hit finished=1 cycles=1414 from_fetch=342 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `lanectx` | `name=lanectx finished=1 cycles=1246 from_fetch=174 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/70 violations=0` |
| `lanectx2` | `name=lanectx2 finished=1 cycles=1373 from_fetch=301 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/70 violations=0` |
| `late` | `name=late finished=1 cycles=1364 from_fetch=292 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `ldpar` | `name=ldpar finished=1 cycles=1349 from_fetch=277 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `lnorm1` | `name=lnorm1 finished=1 cycles=3902 from_fetch=2830 retired=526 issue_groups=526 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=44/70 violations=0` |
| `localsp` | `name=localsp finished=1 cycles=1523 from_fetch=451 retired=40 issue_groups=40 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `loop` | `name=loop finished=1 cycles=4015 from_fetch=2943 retired=407 issue_groups=407 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `merge` | `name=merge finished=1 cycles=1244 from_fetch=172 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/70 violations=0` |
| `missrun` | `name=missrun finished=1 cycles=1306 from_fetch=234 retired=28 issue_groups=28 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `mload` | `name=mload finished=1 cycles=1296 from_fetch=224 retired=11 issue_groups=11 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `mlp` | `name=mlp finished=1 cycles=1311 from_fetch=239 retired=21 issue_groups=21 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `mwmiss` | `name=mwmiss finished=1 cycles=1691 from_fetch=619 retired=88 issue_groups=88 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `narrowadd` | `name=narrowadd finished=1 cycles=1410 from_fetch=338 retired=21 issue_groups=21 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `pgcross` | `name=pgcross finished=1 cycles=1357 from_fetch=285 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `pguard` | `name=pguard finished=1 cycles=1263 from_fetch=191 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/70 violations=0` |
| `plog` | `name=plog finished=1 cycles=1244 from_fetch=172 retired=11 issue_groups=11 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/70 violations=0` |
| `pmovdiv` | `name=pmovdiv finished=1 cycles=1277 from_fetch=205 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=28/70 violations=0` |
| `predkill` | `name=predkill finished=1 cycles=2423 from_fetch=1351 retired=23 issue_groups=24 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `predlane` | `name=predlane finished=1 cycles=2105 from_fetch=1033 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `predmerge` | `name=predmerge finished=1 cycles=2118 from_fetch=1046 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `predspill` | `name=predspill finished=1 cycles=2150 from_fetch=1078 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `predswap` | `name=predswap finished=1 cycles=2383 from_fetch=1311 retired=46 issue_groups=46 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `privwin` | `name=privwin finished=1 cycles=1373 from_fetch=301 retired=52 issue_groups=52 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `provswap` | `name=provswap finished=1 cycles=3264 from_fetch=2192 retired=978 issue_groups=978 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=53/70 violations=0` |
| `retmiss` | `name=retmiss finished=1 cycles=1387 from_fetch=315 retired=19 issue_groups=19 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `roconst` | `name=roconst finished=1 cycles=1251 from_fetch=179 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/70 violations=0` |
| `rogated` | `name=rogated finished=1 cycles=1271 from_fetch=199 retired=7 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/70 violations=0` |
| `rokill` | `name=rokill finished=1 cycles=1665 from_fetch=593 retired=41 issue_groups=4536 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/70 violations=0` |
| `rokilllane` | `name=rokilllane finished=1 cycles=2774 from_fetch=1702 retired=924 issue_groups=10674 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/70 violations=0` |
| `rolaunch` | `name=rolaunch finished=1 cycles=1249 from_fetch=177 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `rolimit` | `name=rolimit finished=1 cycles=1251 from_fetch=179 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/70 violations=0` |
| `roload` | `name=roload finished=1 cycles=1289 from_fetch=217 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `rope` | `name=rope finished=1 cycles=2031 from_fetch=959 retired=354 issue_groups=354 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `ropediv` | `name=ropediv finished=1 cycles=2210 from_fetch=1138 retired=203 issue_groups=203 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `sel` | `name=sel finished=1 cycles=1253 from_fetch=181 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/70 violations=0` |
| `sized` | `name=sized finished=1 cycles=2121 from_fetch=1049 retired=25 issue_groups=25 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `slotform` | `name=slotform finished=1 cycles=1603 from_fetch=531 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `spinwait` | `name=spinwait finished=1 cycles=3229 from_fetch=2157 retired=211 issue_groups=211 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `spmbank` | `name=spmbank finished=1 cycles=1359 from_fetch=287 retired=13 issue_groups=13 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/70 violations=0` |
| `spmlast` | `name=spmlast finished=1 cycles=1383 from_fetch=311 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/70 violations=0` |
| `spmrmw` | `name=spmrmw finished=1 cycles=1330 from_fetch=258 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=41/70 violations=0` |
| `srd` | `name=srd finished=1 cycles=1246 from_fetch=174 retired=6 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=36/70 violations=0` |
| `stall` | `name=stall finished=1 cycles=1745 from_fetch=673 retired=116 issue_groups=116 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `stream` | `name=stream finished=1 cycles=4380 from_fetch=3308 retired=1776 issue_groups=1776 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=53/70 violations=0` |
| `swap` | `name=swap finished=1 cycles=2001 from_fetch=929 retired=174 issue_groups=174 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=52/70 violations=0` |
| `transp4` | `name=transp4 finished=1 cycles=2400 from_fetch=1328 retired=976 issue_groups=976 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=44/70 violations=0` |
| `unal` | `name=unal finished=1 cycles=1341 from_fetch=269 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=39/70 violations=0` |
| `vadd` | `name=vadd finished=1 cycles=1361 from_fetch=289 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `vadd4` | `name=vadd4 finished=1 cycles=1751 from_fetch=679 retired=68 issue_groups=68 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `vadd6` | `name=vadd6 finished=1 cycles=2007 from_fetch=935 retired=102 issue_groups=102 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `vaddslow` | `name=vaddslow finished=1 cycles=1736 from_fetch=664 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `wait` | `name=wait finished=1 cycles=1305 from_fetch=233 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=37/70 violations=0` |
| `waypred` | `name=waypred finished=1 cycles=1416 from_fetch=344 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |

## Manifest of release/

```
0a36ca516c316bff5802313297ea50334f26ea1d90051e6d3eead9339a5924c0  release/kernels/addrhigh.by_instr.json.gz
2de4e50bb19fba15abcbfc87d3af121e8f9c6677638ee7ccdba3ef832af25686  release/kernels/addrhigh.by_unit.json.gz
e4e44449747c0bca2ecaf6312c43a40d69e87071e727f680caf8005c4596540a  release/kernels/addrhigh.ccvtrace
b2d7b8ab73dd43be59409e2642b1c51b56c28d9f1c67aa12cdc47f7f1a1233c4  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
4eb25bbe30c670afe9cbb4e48de9b3900a47fe02bb46c1b2560bdf49c98f632d  release/kernels/addrhigh.sv-hosted.log
4ebc70a1325793196abb144eea01bafd5e7e0341857e0abd996674ce27d65246  release/kernels/addrlimit.by_instr.json
2a476869e9792e7914628a61c85ae664fc3b02daa380574feba289673227b273  release/kernels/addrlimit.by_unit.json
fb824a52fbd5aa4063b869614d8ff2233c66493dad503588b8fa2db485ac8bd1  release/kernels/addrlimit.ccvtrace
a1c085585a6fc23b621acfa215fb3f345317356b2216ec8da1d062c02b26dbb4  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
d5db38296947b5f3865e595d061ee16fadb2551ed05f8e281aa83e6c01797bdf  release/kernels/addrlimit.sv-hosted.log
accd2166fa17a782d26d713dfd5540597eab667e83b4ea8fc097dff3dd0fa662  release/kernels/addrneg.by_instr.json
bf52d66ed020f33bdd768085f7dace61dd692be39774208e65e7ae1e8b060a7e  release/kernels/addrneg.by_unit.json
5667b2aef3e294b8fc21ac746bca06e199ad0df0b64df01e638b8cc17467a836  release/kernels/addrneg.ccvtrace
1d459cf8a484124c18c4092eb2ff4d3215b7f4cd0451e146856329b5b6d9c951  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
14d743f48a24f491a161e292bb206794d68b4526cfbde143c0ec6b8e7d323027  release/kernels/addrneg.sv-hosted.log
1ac43cad919c0746234f8ee47bd8383a7757dcc14d573da827d9671c9b0645e1  release/kernels/atom.by_instr.json.gz
8397ac8f232d424cc15baeb6874e7dd1b19854f1e0ea424807eb91788fe62bce  release/kernels/atom.by_unit.json.gz
b15e96d0585df44f42b139763835adc524fce801cb519ed0f58ffacc8619ccb0  release/kernels/atom.ccvtrace.gz
b98c079d4029fbe964f008f5120e6601eff59b20665e8a819490c1d4e4fd366d  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
aa4b02b3dbf56d90358f2342fb561addb5395d00e01860d366ba660aa01bc2ad  release/kernels/atom.sv-hosted.log
65346132a066ab384abeb76858a40d59a7657fb39e425935d882a670db26db10  release/kernels/atomf.by_instr.json.gz
4f89f57b00e07501493bf6f6a62bc0036a959b605d967b03f37917e6c1ba4eaf  release/kernels/atomf.by_unit.json.gz
4c5ea5d39f842a43a4ff54361909969dd389a57547a0cb6d60e02b1e5c2aec86  release/kernels/atomf.ccvtrace.gz
cd9b60fa4079ded766be44729831cbd440d455ea85bc61a13f2a5cb61e90f4a0  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
982c3cc764895315d0e9abdcc71ce6f8809c5a281e77bcb31d478c6450ca9c56  release/kernels/atomf.sv-hosted.log
a83d5c915234ffeb97845612381107666add05a325c056fe69142f94c77fe940  release/kernels/atomkill.by_instr.json.gz
5c6e23aea965cf1095fd247b8f1eda9be99fa3b387588dc745a66dbc6cac26db  release/kernels/atomkill.by_unit.json.gz
3604f3d132b6e8ea2a15b5412712a749a970a61ab2f2785d6b8a2e6e2dfefcdb  release/kernels/atomkill.ccvtrace.gz
e8a77d4b695c658aef1d10138427772623560e3ce8ac8aeef99aa210e4711c61  release/kernels/atomkill.log
4e23d78a339c9cc325647c40cc6f76c349bab146e49a87a199de433129dcc2f5  release/kernels/atomkill.oracle.jsonl
a86662feb2d4137968338b302fb33eee8e0b0098c12efda14ed5c8a475aefa19  release/kernels/atomkill.sv-hosted.log
671d9012d3f5a15db400080ff560ea49933a205cacfdc755a48c957008645873  release/kernels/borrow.by_instr.json.gz
74874b0cb710577e27bed86062f1a1469a7dd978d1447793698ef2d36766d033  release/kernels/borrow.by_unit.json.gz
d1dd887c7f8903f4782d3a663265e8f37ecd4b156b6ad523a54be99769a0037f  release/kernels/borrow.ccvtrace
a8a96401d8a3b624bea33b2f6eeb23d51a88e20b2e73a5d791c88130b8bd5382  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
890cc1d9e8fde02eaa0234b9973a4fd180bdc8e536e1365e7a922307bb524284  release/kernels/borrow.sv-hosted.log
10882d3f3be868d762ebcd1057289bc4e6af42eec2578e8b78ce0cee61024402  release/kernels/brs.by_instr.json.gz
599b281820e80ddd58c8a3cf470c4fd95cda5cc099988eacd899bfeb9d7d8c52  release/kernels/brs.by_unit.json.gz
4e415852b988890ebd02f08f1917e6f5b5f5d3d1493c2f18831a4763f5c2afc1  release/kernels/brs.ccvtrace
251db1306cdefc4d0c4aeacc33ce28ce0171e270dc971aa0a2a6470e4168452c  release/kernels/brs.log
9d425d5a76ecfeb8b172df677e2611e8a1a02c02a8e658488f7c5ea0d29a7ada  release/kernels/brs.oracle.jsonl
0a2a105c4a39ee0d9dec427186f4f56dd862a46891e0f29d576093b6405a6003  release/kernels/brs.sv-hosted.log
73325df8ce4b5840915cc467265ae24450b36ebbf47f4de6738f779575960825  release/kernels/byp.by_instr.json.gz
9fc8fc65cfe578e8e257fc8e23508f43c3a9a66a96cc7d7c997c03f67fd5c2c1  release/kernels/byp.by_unit.json.gz
b2d456094024362c13b7180a3be3312d929bc73315905fec510f939ce1210210  release/kernels/byp.ccvtrace
982aed77352f6b4d501b3e3f6f49b51f79b6ccd06290feaaf1ed94ff851c89b1  release/kernels/byp.log
ab6cba767a11b6651c6e47041d142da3a4ad85d20f3e9377fc4cf03684cb4ddc  release/kernels/byp.oracle.jsonl
0fc8ed9a47d558f821a3df4f65afe4322ff731761f687e7c8c1aa3426e0ed3f9  release/kernels/byp.sv-hosted.log
082e61ca7d6943568adbc513cbf1413d43226d7aa6d5fa6644251bc8c5f1c151  release/kernels/callret.by_instr.json.gz
1a4029ac27e7f90e4426887a7cc539d6492b63ff3e19e188efc8ab928004dc96  release/kernels/callret.by_unit.json.gz
891122a739531372d32f3294334ee8c65d790f38667967366904eee7d2ba4dd1  release/kernels/callret.ccvtrace
d7d9541f9da62c28499e271e830ab881f9a98ecb860f56cfd1db09c4aff73162  release/kernels/callret.log
4b46bcf44a1a0817c2f8c719f8655950fbdc2230ac468f9e4798d213e0d12324  release/kernels/callret.oracle.jsonl
ade4e15b8bc050eddbb99297d648cf4683ac107ee6172d30ab1a833642bec28e  release/kernels/callret.sv-hosted.log
eb1d8da100955d1f40816691f8e054674e1067745956c50dfaa9242692b5a1ce  release/kernels/cas.by_instr.json.gz
97994178bbe75dbbe8d367cab090c4c777c7fdb0e5a5d1158849be9356f3063d  release/kernels/cas.by_unit.json.gz
c25dd5c170a9503f1311ff55c5a6089a321e83905063a0081464c23e63350a8c  release/kernels/cas.ccvtrace.gz
aa6bf7eaa7578625045632b34aff384f79e87dc649c1c0d871085b887a57215b  release/kernels/cas.log
4ef826ab82fdbcb257af58875b44cb922407d28220104c5c1dc60f3e0d6014a0  release/kernels/cas.oracle.jsonl
0891a823b586d427bd083de532d9802e12f1606d53a6ad784c68abdfb6090061  release/kernels/cas.sv-hosted.log
978e5fb762d6521a72858db5d136d73ca170e7c16f5a17ef920db92ee94e9c4a  release/kernels/chains.by_instr.json.gz
7a1ecc0dfe6af3347b4bec794e879827a3c3c66497f4f49fa8c215db2fd6199e  release/kernels/chains.by_unit.json.gz
fe8dfd00e35e26cd70989d83e6a0ec4b8851b8c48c9589e8c9665e129ef4a8ac  release/kernels/chains.ccvtrace
759299305c0bb4c33a8c42ea5caa84183a91035efef1463d5e909f262ae2cef6  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
9d12916e115caebc4c02b64551a6c8555355762706b285706c0b8913479c220f  release/kernels/chains.sv-hosted.log
278377e68293c052843b5406844b73d640601b00a03e75344e28715f422f6a3a  release/kernels/coll.by_instr.json.gz
da7c2ff4c9c6056d9f3aef394568ca656f0d3f674344af2b46d9e3a1bbc956d0  release/kernels/coll.by_unit.json.gz
62717d77d124a062352f3e2b0dd56fb763592c3851401937c63ac587a937fede  release/kernels/coll.ccvtrace
59a2b6f9ac26c7929236dacb20fcf2040e96ec7b3d4edb8db220cde9600bf9a2  release/kernels/coll.log
23e344f0dc1b5b2b9e85c1f1e3b34c626a621b1c9d5218ce7ab8f60b61b3dbca  release/kernels/coll.oracle.jsonl
52efbb88883e2233ee64004f8f2e2769a8f7b94f6217f141bd9d9c92ef938734  release/kernels/coll.sv-hosted.log
0e06abdfa63a377e3a85aef5e436d70efc47338e9e6e85c3526ffd79785fe99f  release/kernels/contend.by_instr.json.gz
f5ef73f73e75c428d64ed4428d4913fc71a0f574695c64419932317f9dca7b2a  release/kernels/contend.by_unit.json.gz
56d3f28d7deab89eaffb0073ad6895c5b5500d3570d4ffed127d5dd2a1cc54ae  release/kernels/contend.ccvtrace.gz
95f25d718b7e7eb1d048059754b4b08e506c16f51043b2e84ea2b57463188f39  release/kernels/contend.log
1c408e87e2385d070dea3f70482b6864ac1208d89b1d402556e8d2a6c1ca6319  release/kernels/contend.oracle.jsonl
a55e8a83113966bb6ac31ca1c261399eba35f3d31b71492005b3de21fd231942  release/kernels/contend.sv-hosted.log
26dda9de2860872210150df0ff54ed0e402c85fb3dd05baaa69eaeb1ab5d4522  release/kernels/div.by_instr.json.gz
95af0a059016f2bdc0014fc7025abab383b5e8dfffa4e4b6fa1609395abe9cba  release/kernels/div.by_unit.json.gz
7f2c2165a7badbeb876ceeebd84a14a79f34b9231867ec2b25ebc4fb79ae3d6c  release/kernels/div.ccvtrace.gz
73171d2210e9f805c6f9d74d5a41175e739de3a2b52e18d82d6a682bef4e01e8  release/kernels/div.log
cccf56cf4d6ce370ecdd4c3bde78b452e84061c767c64d45b7a63f495bc9be7b  release/kernels/div.oracle.jsonl
8646a98fbf1e16eb4ac6dd3ca07ad2a94d4b7335b912a472c2ae6ea16458e59b  release/kernels/div.sv-hosted.log
0cb7171cdcee67ba0899fc563343abc485b6f3ce3e63f80b9d1c0362bcb3a393  release/kernels/divchw.by_instr.json.gz
4ae37631e900a80a44fa55d89bb32ef06eaccf93c5c02841dfe454c8be2bfc87  release/kernels/divchw.by_unit.json.gz
0722e16f16d6088fe947caef91c0b06c63fc6fb94e6fca5e4d9b4618b30150f4  release/kernels/divchw.ccvtrace
f1e7e10e191a6587394e1dfac8f8270d4774b7bf783c3c5731ed0205ad67ff01  release/kernels/divchw.log
d83c050064d38536342d08ba639aa7126ca6c006ad04671a8a2f124f353f5fd2  release/kernels/divchw.oracle.jsonl
14b06e3fbc88f950e038c3f89c3a03a5a00b025e014e65169879bd8b8bea6cb4  release/kernels/divchw.sv-hosted.log
a425ba6c82df53931cb3a30f3e8cc1d96ae24f7fb26adba4b5232f9ee6984df3  release/kernels/divtail.by_instr.json.gz
e6e72cd8e6eea5ac37eb2361ab5c79c0494efbef1565d5073fcce3eb7c6c6d24  release/kernels/divtail.by_unit.json.gz
cd15ef057bbe1401ff2ca58c1b61513251febd93e98cf4776a3b615f2b861c79  release/kernels/divtail.ccvtrace.gz
a89335fc02050616262d55303f33ce15f4adefc8b71e9e0c2d2707785e886d59  release/kernels/divtail.log
961bef320919bf98bf91a758691479124d7fd4e31c39a0a210356dccc4d3f2df  release/kernels/divtail.oracle.jsonl
43c0ea154f07adce475573d505a89ed98652584b70cecb4ab269a6eac618f223  release/kernels/divtail.sv-hosted.log
cb86572e1271adc250234da04262c437b4127647b436c21cf0d3e79cd2dab7df  release/kernels/divtail2.by_instr.json.gz
c7ebeafce510691248dbd8e6375a9dff57bad084fdcf1053ffbe53f94783724a  release/kernels/divtail2.by_unit.json.gz
52d7e93c2832a1abd59e82681bfdfaa7351d5aa38792a34d83865ac1e523fcc4  release/kernels/divtail2.ccvtrace.gz
49a96eb045c7c89a4faf397098d121b32dfc97a8f866c1880a79224afc1f2cbd  release/kernels/divtail2.log
fb5d732fcb6cae18ac0d6db597a8a2ce050fb1278bf27e63c194d3dac957af28  release/kernels/divtail2.oracle.jsonl
a3cdcee102794906b82e330c3756340cf00ca6b9289a977019ac3ce58f7443ad  release/kernels/divtail2.sv-hosted.log
e663b0fad3ebbe6a160d7773296014916541e2643d570ebe1960d45607b3e877  release/kernels/fence.by_instr.json
e2abdedf1a24e48bdb264f4de7585bc2dc2cca47ebdaff90289b0b6127db167e  release/kernels/fence.by_unit.json.gz
01d8ffe90f3cba7d3b7053eac31276f8d01692968b6f88981b8e07ad2b0b9c88  release/kernels/fence.ccvtrace
87328776407628d5434114d3a15f1c9ac5dc14b7facc724e2594d56b5ed4339f  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
5fed316e74802d472cf0f52b37b89352500f97f2fc7a7ae0dfc50d4b1fa66f25  release/kernels/fence.sv-hosted.log
66a494becd956171c33c169eefed3caac6f939905ddfb3061681ee5e13befd28  release/kernels/gather.by_instr.json.gz
bbd08eb4becb56338bb40c582647c938965caa0b624ae7ad22fbc5981e813f7e  release/kernels/gather.by_unit.json.gz
8528760c6fbed65eaf48e2b081ce64531b28389d94ef075185e6201d81ecb732  release/kernels/gather.ccvtrace
fbaf2d781e91e0a481f2c27c65bb9967a1d0ed2f3259d9c1db3ab87f11f57e40  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
9ff199545571a9826a673e34b594e6d802b956a826e9acd293565027feddc60c  release/kernels/gather.sv-hosted.log
98888e4c0b502a7deff5df910c7487dfaa19e1d3a71e3957c2a49794f4c3c79e  release/kernels/hit.by_instr.json.gz
77206dedccb48627f037f3efe03dbdc887b1f889a5d90b5a9392e6deb6fde827  release/kernels/hit.by_unit.json.gz
6782a21ba8c6cde818d13dcb651465d5828033cd43162674f1bb0d4abcb61d79  release/kernels/hit.ccvtrace
c060022513db7b3c25640a985a95d438724222367027b6a31143a7404436daa6  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
61811f5e1f275563d97183ca5265c82c23849ed5c4a43d87de79cbe96a1ad922  release/kernels/hit.sv-hosted.log
a7f9a08957fa9944e1b3cf0b81e88db83991dc28cfe3ffe1c3b5823bc1836d7c  release/kernels/lanectx.by_instr.json.gz
5136d87eedadf4cf285bc864f19bf63dd663ff03c767214161ebf29647a4cc48  release/kernels/lanectx.by_unit.json.gz
9d3e215c86806a91adc32155d553026628003c0266136c2f7890ebef77258d81  release/kernels/lanectx.ccvtrace
375c597b4eca0bbc789783a9c2cffeaf1c7de0c5b27170b406b103305d6a54cc  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
78ef2770a88bb0aec6e89f33cbc71c428e5886c024aa5b51576084399b979ce7  release/kernels/lanectx.sv-hosted.log
49bd92eb2d3356e3459baba790cd0e06401931893c99261976792347bdd8e0e5  release/kernels/lanectx2.by_instr.json.gz
e6627da5f48612f0a8713ffd84a00fd657ef6bbaa76c0b37da7e71c27faf6f3e  release/kernels/lanectx2.by_unit.json.gz
34253bcfa55ece7ebb9b0c5d7613da346fe240431c5985d1de8d16fe8387c976  release/kernels/lanectx2.ccvtrace
c2f22a63dd6dd83e5b045136fd430ef1b181b535d7e54dcbcaff829d82f2de36  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
d5b159cc773cc4956264a24955042a801a1aa8cb887aa62803eba616205887eb  release/kernels/lanectx2.sv-hosted.log
754152115b25775c898e158029a36d3a301f32455a907a044da6df9e33dd7063  release/kernels/late.by_instr.json.gz
bb1e3572da2622fd1c0cac65daad8626883ac8214ba28490d53490518baa110d  release/kernels/late.by_unit.json.gz
37855ef085081665fbf53667e7394d1390e378f940000d4a853a87324436c886  release/kernels/late.ccvtrace
69a161dd34c750786c33c23aed990fa71627219190c863881c8da7c33b796771  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
e022b97af5d01ac421dd2fb6374c784cc1a59d95ef45e2ec1f524d819e2761ba  release/kernels/late.sv-hosted.log
d648e817902ebc5b518ed03f6d1fb04df5f6961726e999be9c7525a505cdfb03  release/kernels/ldpar.by_instr.json.gz
2a218722d055ce3215ebdade49b9d98637f319f763548eea6f851fa324e575cc  release/kernels/ldpar.by_unit.json.gz
e6172d96255f3426f94e80a1ebb0a6648bf3a1c547dd089e98b7eaa45c12aeba  release/kernels/ldpar.ccvtrace
6f611e6ba03cec4136291619ef954ce71f2e181a8bb244deaaa85126a117468e  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
eba9bb9e883b481ce26ebba0c3039d8938e6d15260b8e98245643d70f2b3e3ba  release/kernels/ldpar.sv-hosted.log
12ca54c6dbdadc8f2889f89206b06543bf218302c628ec89120d78ca66f7e001  release/kernels/lnorm1.by_instr.json.gz
497516adc09cd1a83f3a003136d12503b99c1ad95e98502fed5cdf7152571464  release/kernels/lnorm1.by_unit.json.gz
647f2518b38acdb2bd55f6ac60e08bf954698416cc0df1522213e4a86781fa60  release/kernels/lnorm1.ccvtrace.gz
fa13db71ef53a8eee3c467b091add9fe54b2ae4f69de09d98567d331889198db  release/kernels/lnorm1.log
0560d358567beba7a91dc402d63be993d8e47b1fa6edda42bf6f0000f784c568  release/kernels/lnorm1.oracle.jsonl
a9eedd5d1a6c8bad0529f3cff41888adeae16abb21d1946f1b876e25725d19eb  release/kernels/lnorm1.sv-hosted.log
6fa82bc3fd03d70588d1567d4b93be6bf50e9b14d2ef2dfd290361d9d04f262c  release/kernels/localsp.by_instr.json.gz
39bf2b94514190dd0bcd19e480d9601fef633eec76130055af7cab80036a7992  release/kernels/localsp.by_unit.json.gz
3b54b548c9416fe0a33fc9bbc1b9e4fd11189bdf18e2341147b1ee80dc2969df  release/kernels/localsp.ccvtrace
a6ee7173245653069a491eee8e3faafd282610fa0edb029769537efbb24b610b  release/kernels/localsp.log
838201be0a5ffc6f0c09659108ae76cfa47abacb8808dd0e79d194089eb7fcae  release/kernels/localsp.oracle.jsonl
63ed9212b0b225982e7b026e0515f4c8fcb30c4b05a23fefda17640e726bd533  release/kernels/localsp.sv-hosted.log
c63a738152fc2109de76943299dbf40a0fe7e041ebc16a1c3fb6d9b148cce0f0  release/kernels/loop.by_instr.json.gz
7a696379a33f2fe4088bcc0b6d59a67e2db5655f5939cb3267275a20d6b63d0c  release/kernels/loop.by_unit.json.gz
2ab605adb8f2492ecaa406e0b43f9724c0eade106df5f2e46ffc6a3e7d38418b  release/kernels/loop.ccvtrace.gz
62d5b549ba66285a79f86594fb7dd69fae3decca33f25d2419f62a704599360f  release/kernels/loop.log
f86c35c22ffc21c65b04e75943852ba71c33d450d97356282eb0ef950f91eafc  release/kernels/loop.oracle.jsonl
eb4951aa76b83be452754f0a3d7501789b9b3af0a8a46398c02dc0dd51051eed  release/kernels/loop.sv-hosted.log
174e48c5f6e3201bba532aecc84db3e3df50766a25116836fd4657223809ff02  release/kernels/merge.by_instr.json.gz
849ce32069143a0001855c447efaa0cd3a0482896c96be3dc5068c65b90655f3  release/kernels/merge.by_unit.json.gz
1fd3525e2faa4b02bd8a4880c18ff10425f41db22d11cf8a7664ea3c6d4f7943  release/kernels/merge.ccvtrace
7e3e5c5caa853fd7f25b3e6c0080913c254197a5dcf5c07e0293fee6b9aa3753  release/kernels/merge.log
66f129f485a925ea5e6a6623b04e6af664baaa3f1a55f1eaacd083f7f97fafda  release/kernels/merge.oracle.jsonl
0a623f5c10d2360ad9c5c7414aeddabde6ea94e7f21bf35a9633cf3cf63b8110  release/kernels/merge.sv-hosted.log
a797f921ddb32b373801be5922f1b284acbf0c3eebda7ec58969d973a7c90f78  release/kernels/missrun.by_instr.json.gz
cfa9fd5559615bf4deb0524446a64245190c84774ac7edd936b71895bfa7c501  release/kernels/missrun.by_unit.json.gz
3eac57e20530c6d42adc7ff0a209fe43d1afdb53174cac1c208ba12651f58922  release/kernels/missrun.ccvtrace
4cfff819b81bd98bbba8667b963f85c8b72fb1186070f65d4e442454c8a629af  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
7f22793a19de1fae7e9cb984d0a58c55d564a5614bebeedf541c2e6f2c24df20  release/kernels/missrun.sv-hosted.log
ea15d6fd796598208b1038299e6c3588185038c82ecd53684ef3e2974524fcaf  release/kernels/mload.by_instr.json.gz
594a10cdf1a8abe65f2feff28436a7b9363a7484ddc4f13ff5dfe8d3d72d6b19  release/kernels/mload.by_unit.json.gz
f9208d271d8bc6a2a949b496e6ab7b95b9a60c89c5de00f3133d76d03e370bf5  release/kernels/mload.ccvtrace
a7a378daff37a982dd368c9a7a702cd6a4ca0f003cb16d8407da73fd12e601d7  release/kernels/mload.log
753c81546125a3b84a418ce1ada245041566726ee3b41d35de4a0917df802071  release/kernels/mload.oracle.jsonl
37c321373828825225f03dbd2ad3db4f2b8002f997cde582f0937680dcc195f3  release/kernels/mload.sv-hosted.log
6f33fa2c45c0daeb74527a8c9ae05b90df4719cf7a35433df3b6fbdce7602168  release/kernels/mlp.by_instr.json.gz
63b03097b3c221441d0e666d2ba11c3624e5b8003d2493b2bf59bed8090467b8  release/kernels/mlp.by_unit.json.gz
7da9f193f6fe469c7c50ef84e04e29b0a41f9261de929a02dfab6aad6c7a95d5  release/kernels/mlp.ccvtrace
ea7cad2fe2328a0b9d56bfac2cc6b677d5c27e16896a7ffedc2c70ed9e2480dc  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
e02331da72eb2e74a1f1a51c59e781db59b1f8a0491c7fc1749e5f3212bb2fe9  release/kernels/mlp.sv-hosted.log
e14eb0b6f39e458577acd8d9d2a0c6efa662b57311400ca09a1063c38b283435  release/kernels/mwmiss.by_instr.json.gz
da238354be07007765ad0f8666a03e77ccbbe47135f23e65493ab8f954aa8650  release/kernels/mwmiss.by_unit.json.gz
0493a048c80ddac4afdc72bcef2b7aaff8fc939c9efd18faf9e595cd5cbd0421  release/kernels/mwmiss.ccvtrace.gz
67b63940e89f6f9453bce7ff0e04b8d9f3669c0591b88f3a8fd340935af51d34  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
4c453fd16aebb0f637a41e31660bb5b000d41fb2db9b2c4f81581b483c149da7  release/kernels/mwmiss.sv-hosted.log
d7b08482c3619f9b2899fd85e41ded7c0d7c499fe6c1d9b045d97553dca3579d  release/kernels/narrowadd.by_instr.json.gz
7eeb29da0b0c5fda83e995eace5abb2f357054df53836a2dbc0362c4e6cbc8bf  release/kernels/narrowadd.by_unit.json.gz
6d1ea14a3f9d2a8798f737c9995215b56bf24dc6ae8770a8fa4077c5a46335db  release/kernels/narrowadd.ccvtrace
dae3301ad0227267fa8cf3b7a66e0906e07c08d4033ff03ff13b21219fee2164  release/kernels/narrowadd.log
eab45f36b76a7cbfe2fa325023665b9e56d93b74cb1d04ac1bb1fc2b6a651ccd  release/kernels/narrowadd.oracle.jsonl
35b89fe2fc2150919448414c2ad9ed89bd9c7aff174739cc4befa5ec85f32886  release/kernels/narrowadd.sv-hosted.log
24d80ebf80bc6ecaac2447eb45430a21bda4a940e2e465926a1a3a6d48a9b189  release/kernels/pgcross.by_instr.json.gz
54c350566c0a2d2b08e1c9b4e8132a044c1a3259ebf1f0b9e31bfb74a7f883ac  release/kernels/pgcross.by_unit.json.gz
9bad8821d7186b276da47831ae951e03014e2cd727611b0120748b8ccf885519  release/kernels/pgcross.ccvtrace
66a1208426bba37a284bf055549d94765052fa9f090261cd0aa83763d969d88f  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
4d6720c80f028bfee546d388c56990e1e9270c9946b76fff65272cd5277a284d  release/kernels/pgcross.sv-hosted.log
6d3e8343d01ea311e4a32697e953139bcf60b281c05f52977d276ef28371f894  release/kernels/pguard.by_instr.json.gz
9804361b586d5b9e319ba5e93173331e5be0e94114b9edf07ce94087e2de633b  release/kernels/pguard.by_unit.json.gz
5584a15829f95d9de06eb01ebc10c976021d99e206b839470c916da6ea457d58  release/kernels/pguard.ccvtrace
b52bc48fcb73bb8bfb25682b48e18a6e682ed9877bb5f8a4e31027a26772da88  release/kernels/pguard.log
c65e71f082defade3ed0083a69280af1d14d0311a68bf55d8258dd31cad05810  release/kernels/pguard.oracle.jsonl
45955e123b0e4544941114a45bb25695b2c50701850857d5b137874fcc93b70e  release/kernels/pguard.sv-hosted.log
592df39521133d0ac94e4d06855f333f4d32a77f7d975c9c9a2cd90e39a647ee  release/kernels/plog.by_instr.json.gz
9d4eaaa1242e3b96d27b3d11dd41c9ff2acc7dd4f5f2a5206939791186c14c8d  release/kernels/plog.by_unit.json.gz
5fb2be3458ed5330c43f25967b508e94236ff55aa95c0ad0e13e7ba75400050e  release/kernels/plog.ccvtrace
a0336b4157716f6bc63dc6e23f34a04c48b61946b383e26a9aa246a49603ff74  release/kernels/plog.log
16b55e1a7ecb24de50dfc324efc9bab38e2a10c4455436cd12558180cb100207  release/kernels/plog.oracle.jsonl
25e858f852961981d59d465659e7d1ea2544f0ddaa23c4c45feb2750b85c55ff  release/kernels/plog.sv-hosted.log
51ecc8711a34b40ee1e2fc7f05170e1c791336e4f4e1c60b048d581d594b79e1  release/kernels/pmovdiv.by_instr.json.gz
d610411c8a10b05150324e4dc090e19a2c92568e36dbccecb03f57dc892711b5  release/kernels/pmovdiv.by_unit.json.gz
a42b4202496a33a68c0588c967032ef9a02f6dd70f8b807b280a0af811b17189  release/kernels/pmovdiv.ccvtrace
b3e32eb3941afecf64354cf26720769e29907c00bd19f92e91160fe237ba716e  release/kernels/pmovdiv.log
ce496b9822eb17e0e0df743ba3185a7793f177e9a6f82f69e9704d50baba450b  release/kernels/pmovdiv.oracle.jsonl
d6f2f4294849480015a3540b329eeac4885d7d7f278a7bb15c1f9a8c247608fb  release/kernels/pmovdiv.sv-hosted.log
99285db657109571184ace0d8829917ce4ccb3a4fcf7f595169bb7299a9b4198  release/kernels/predkill.by_instr.json.gz
5e44008c345586bf1ee7c73f9c675f5b3497a38e6968cb4d9ae238202de13b5f  release/kernels/predkill.by_unit.json.gz
fc38bf5041de3f1a4a793426be8794ed988adebc904a76deed870657915873cd  release/kernels/predkill.ccvtrace
c4e38b05c369b66faf372469a5b2371a055e24e90d933e2a4fe548f1f48c12b7  release/kernels/predkill.log
7ae2a885ffdb4067c67e535cb29586e3ab01b6695107775c12a76494e703751e  release/kernels/predkill.oracle.jsonl
d1e3bbaa9aada1affff10b87b085f6edca8473cd14c06990078997a8cd022f42  release/kernels/predkill.sv-hosted.log
defd1429706ffd9726a8cda534eabdee6eb23632ebd49dd8586a5870f455188a  release/kernels/predlane.by_instr.json.gz
eb4a248a3941afa4f4e185cb00e5e360dac9d78a3d46c69413d76db1a48ff024  release/kernels/predlane.by_unit.json.gz
1bfe8c3375cde5d50d3f11f81b380f6839aed8a51f692682fd64387398946e7e  release/kernels/predlane.ccvtrace
34164225b7ace59f2cfef713d73a93efa7c60a438337282d5bcb3fc53a1aacc3  release/kernels/predlane.log
8b1aa202a6adeb206ac8a8de238ebd8af029e720ebacd0daf08ac16eb1e52e82  release/kernels/predlane.oracle.jsonl
7f1af586a81fc243774a86803d27cc70027552eb7f622635f1d8074df31e9533  release/kernels/predlane.sv-hosted.log
653c6fc2ebe0d55e308e2112ee18c5de22c699927d69f33691ec4c0fe9999767  release/kernels/predmerge.by_instr.json.gz
281187dd8e65a11b47a0ba24a5a7f2d1e661d94863737a90b2779245de5b4150  release/kernels/predmerge.by_unit.json.gz
06fdd1f3cf3b78561d58733bc8e202aa2d90794d2338c5dab911173831563ce9  release/kernels/predmerge.ccvtrace
65fb51321823cd18d6ac63e7e67466e6c747a4737ddda31fe3f51025ed001300  release/kernels/predmerge.log
a550c77ac6a5e2548a4651924c69dd02621f30e90258501780c6e9e5a506b6c2  release/kernels/predmerge.oracle.jsonl
2e0e711974c4ff88d45e2b02f19d67b0874032fbb678c99715609c170b7f6414  release/kernels/predmerge.sv-hosted.log
c9f996ef85de127bcc7302859062ba9d78e9621293bd31e38b823e8062ec5610  release/kernels/predspill.by_instr.json.gz
8d4d76c4328a374f7016ca2ffc2eaa302f14c792cc7aafa17f250624a931f381  release/kernels/predspill.by_unit.json.gz
ed2dc5f2b15f00348474f564f819426dac3eb149823e1ecab59a853cefb6082a  release/kernels/predspill.ccvtrace
797edbc8bf7b53828ca7edfd2aa2477b52d30c230d3ef7d3a3fa6c8c058aa246  release/kernels/predspill.log
282ab9de66865a1b513e4e53f6c48f838b25191a8107ea454bc202c574e35bcc  release/kernels/predspill.oracle.jsonl
6cf1e37397435a1a47f675b3583e78dd9b003521820f7682be29cc40805bf9b6  release/kernels/predspill.sv-hosted.log
610eadbe75cfb756ef486659bf6b5eb72a4a7c08637c8166526ce7ad93c950c6  release/kernels/predswap.by_instr.json.gz
d2dfaf3d2d75aa62791bb5f0ff877c9f2aa4a3402d1a68511840d2f9d7d1241c  release/kernels/predswap.by_unit.json.gz
3539e6a3f122ac88bf45dc0a07005d6018a6317698eb52eeb10774149ee162e0  release/kernels/predswap.ccvtrace.gz
7a5c95bbaaa3ec013d32ac7ec68c12fd9b804429c1382f11d5cff033abcdfec0  release/kernels/predswap.log
268973fbcf8c00c3a13c271d5d08306d16899b2d4152a1cbce50f53fbb669e42  release/kernels/predswap.oracle.jsonl
0b2007707295a20d3b22718e42d0617eaade9b2703b1ac0ff061f51fd105693f  release/kernels/predswap.sv-hosted.log
6a0d9a52cae17750c7eebc1a0d4e8000bbab284783a3a7d391ac87e36ea3473b  release/kernels/privwin.by_instr.json.gz
bbf6ba405cabd69cb0e58c64daa9aac22ecd8c26a5ad1227e07dbb28555b2c1f  release/kernels/privwin.by_unit.json.gz
d6a32d25b4423c20c03d41797c903ea34200115edfdb6ea31d4d78f0c8a13c21  release/kernels/privwin.ccvtrace.gz
ede0c98a80863c487135ac42fc8c890c0643907d5ed20a10ab28828b049df798  release/kernels/privwin.log
59cf1cd0f426d6d51359fe30956f329d533d217b412bb4c51ea024b7411c85a5  release/kernels/privwin.oracle.jsonl
a0a20a72fceca929cd197332412d8fb674baf687e598fb68749c197d3fd26c96  release/kernels/privwin.sv-hosted.log
7e9542e1e5d2ce6a40eabaa994be92033c3e55c20848d510bb5e5d803fc971c3  release/kernels/provswap.by_instr.json.gz
5489212aae5c2622f888c32e3387006c4dc6cdaf1de7476c517e297571a4ae8e  release/kernels/provswap.by_unit.json.gz
a0f421692bf16d38bb18234bcbc9bdf100639d886a36879909ffb05b82adf643  release/kernels/provswap.ccvtrace.gz
b966e7e11126730e4e623bef8275eba2493508838c85ee8d6ce33ad5fc4897e4  release/kernels/provswap.log
2af252524de533d7e9cbdc2dc97d3dcd36007de62448703ce3e55fbbe9323da8  release/kernels/provswap.oracle.jsonl
3ba9d78d9c56fbbda34240b181f78da7f6921ee41000c4e86378d6a499d2467c  release/kernels/provswap.sv-hosted.log
2156e309dd551b3f1d43c6424dd62d02298e140b5f7378de8c5a7c50826fa931  release/kernels/retmiss.by_instr.json.gz
0be274bf0f2f96ba5f0ed8f6fab013f1c505368f80779d397e0bba107443e3fe  release/kernels/retmiss.by_unit.json.gz
99059e49901926049681cd19809dbcf82ae3ec0627b2bc1446e14451db309aa4  release/kernels/retmiss.ccvtrace
6e5e5e94fd56bdc6ebac8751ac8c851c209708585dac98ad197819e2536c5cba  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
3b54aeaa0169344def96885b21137472594ad6f89ef93c654ca8e5fdc7541a08  release/kernels/retmiss.sv-hosted.log
d58149ccea6d6261659bce72c6285af14e13037fecffa4c856dc982f625eab9b  release/kernels/roconst.by_instr.json
59cb58f793809e8f9d697d319d0c00380b7d1c8362822b701a6c529639e726d9  release/kernels/roconst.by_unit.json
6cb725b09b05317a6fcc761ca5fa9ce195b8ca18ffb23872573525316e0d5a5d  release/kernels/roconst.ccvtrace
d7fe6e1dd7b2d6e6959abdb7b6700e15835fc8a2956f4794b6702ec0a9026317  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
d7203b4471e3c0e75b44beec3e0584d3c2547e0c49ad6f8d432cb34c563e7f50  release/kernels/roconst.sv-hosted.log
08a468c4151640f1bbe4a8b18146905615f0e9bc158d99b5e2e9ff1e76574048  release/kernels/rogated.by_instr.json
b9a85834b000b91adb51e50e25dc9996e1c651956f1413b439dd742c232693c6  release/kernels/rogated.by_unit.json.gz
1e5d0caceabbed4b991ae87209f0ff427a92c6bed83cd3309b33a4643556bab9  release/kernels/rogated.ccvtrace
f9a58b8aae92b4e8ce6838803140f1fcde9f443f773971de2ad1a33abfb0cfe4  release/kernels/rogated.log
365aec1aa6a3381a37b326531b56ee246af619ff97fb9647aec696ae5952f520  release/kernels/rogated.oracle.jsonl
da9cd5b8d467d11ae1e1659d71dbf93f864acc04301b95797ec1aa286e638eb3  release/kernels/rogated.sv-hosted.log
0ac3066b41d891be4dae95cdaa0f02e900ce9375ca107b94b5b7780ee5d6c1b3  release/kernels/rokill.by_instr.json.gz
01a947924667f8f3f0d0160af870abb2a82c0a8f2aec4ed1ccc3849ca5a46377  release/kernels/rokill.by_unit.json.gz
ae3c2acc0c2e2000a1e44d0748b8342f4e6181941d8b0c20ec49644c2fcf453d  release/kernels/rokill.ccvtrace
fbfecd35f7a0a7fc9f9590934b317fc2ee3613498d83360a002fdf5c07697626  release/kernels/rokill.log
cd9755afb60af5956aef8b8bbbd89bcad40980c4c34dfc0e585a078b0e4c5a1e  release/kernels/rokill.oracle.jsonl
82c6318ca4071749b1456dbf3bc237fcb55ec09b5ecce3694cd1f75b0bfb996f  release/kernels/rokill.sv-hosted.log
1cff4dd8389ecd46361af06e8dea3a2fc5c9b8be4d44a00861dfcc6b5adb1df2  release/kernels/rokilllane.by_instr.json.gz
c974c2d80f1c77ded91a637d7293ff8d68d52b936ea3f384e99fa6c41395ebbc  release/kernels/rokilllane.by_unit.json.gz
b75444f87e5b47eefa48aa912844e13bbd92589b792725ab4a6c4120f3139ef4  release/kernels/rokilllane.ccvtrace.gz
5f963269a3e9df51ecbcf11b3b677f735d31abac71cc1b34e51ebb97e027fe90  release/kernels/rokilllane.log
0f5b123f2cb79edc6cb6d524df96b7e0255959042f6db9de061feb7255acbd9c  release/kernels/rokilllane.oracle.jsonl
9303fcfb402415f2d0119e7eb9b21c87a1ff379740d3d8840205001b7c7e11a0  release/kernels/rokilllane.sv-hosted.log
349fc7b37b52b80d74861ceec1943a46458777ed7c0f9163c21c48dd3d90c2ed  release/kernels/rolaunch.by_instr.json
a95ccbd0b484f09122c2f2e30909d5e08416a36f326dfe6196fcb7b1ecc0cfba  release/kernels/rolaunch.by_unit.json
dcc8eb3df2cac329beb6ba6593794ba38185f5b72089a8c7e3c734424267166c  release/kernels/rolaunch.ccvtrace
8bf8370c58fed56bd27c509e136d768ad3cd432e831e0e76e2097de9596a29aa  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
c4772256b7b1bc29408ffebcdc808809cff9d3dc24cd56626c4ece96831480a3  release/kernels/rolaunch.sv-hosted.log
d58149ccea6d6261659bce72c6285af14e13037fecffa4c856dc982f625eab9b  release/kernels/rolimit.by_instr.json
cf7ca91a312c6c194230e327c21c080be19ec2796661cfff259bd5fbaf8a6e2a  release/kernels/rolimit.by_unit.json
c580a0f3f41a6281faa14c85b552f19bbc559f9ce2dbfee3cfe276db20b93b12  release/kernels/rolimit.ccvtrace
1430e02a5cc4e0699299122a5b792b6d2f162824fc002749ed6cb225e4e6e0ed  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
669249ad6cd38ac40b9feab3aeaa84ee73f794b0383d389dcaa788068c47be78  release/kernels/rolimit.sv-hosted.log
eb3b8302f4fbf112d35f569d54b5c6a92ef25c429b30afa8552a66b195b1b39f  release/kernels/roload.by_instr.json.gz
603f55caf3fe4f8c54c49b643968b3c054a9a1afb6c280c0c4b20f012d8056e5  release/kernels/roload.by_unit.json.gz
9762d3437a97d4c4e3eb8c93d02609c53bf762b94fec5f0d64bb2e8e8d7ab017  release/kernels/roload.ccvtrace
c499f515845e3d9aa333d8b9bfd5a83eb41121263d19ab0384a0f7282312d8d2  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
373083ce57fdb8c776566c5a634fcaaafc548ed60cd339dfcb7cd5759abbbdc9  release/kernels/roload.sv-hosted.log
870c75a4b6ece49b0a6ed4fd6e1c5fc1d0823f41739e909c1d8cb1b9b56342ae  release/kernels/rope.by_instr.json.gz
b8f0803f7690441ce49c55632db1416e919ac5c77962d3d6cf1b710b07018f9a  release/kernels/rope.by_unit.json.gz
4e9ee5ab5db6ab686b3acf3326de381763e8f57db46d456bf58f732dcf286d45  release/kernels/rope.ccvtrace.gz
0bbcadecbf858aee9f4ccaa538271bdf9dba7d84459afa17526ef12396de950a  release/kernels/rope.log
fd37117c0d7db52680f58175fb2d4ed757fed09b6313dce0df75e481381a74e4  release/kernels/rope.oracle.jsonl
edd403d4346b0e96607bc4b715c146be5ab697335a65a27597dc51e2abbe2518  release/kernels/rope.sv-hosted.log
fb1c984f6a6df467ecf8bb30ffb87da140de3211db3d29894aea47fbf1537928  release/kernels/ropediv.by_instr.json.gz
16899cb282d7fea9d92fca5eaa82ab33dd6764ad2bb3cdc1dad6d94e93c5e959  release/kernels/ropediv.by_unit.json.gz
a1ef1254b896e1fc9d733f060360fe4bf1df42c369dcb23fcd32ab85ac40543e  release/kernels/ropediv.ccvtrace.gz
33f04c9d3b4809eb51a4da91209ada8d3c731f5fc1ee694634900212957d9fd4  release/kernels/ropediv.log
9e08555a01962947245e28a40ea066a625505370dad7945a4433a5ed893b9f03  release/kernels/ropediv.oracle.jsonl
27f4031b7c88893d6bad95e68a05d3802d1bf20830cd8910ab1c5fdcd4cb9fe4  release/kernels/ropediv.sv-hosted.log
fa7c9ee750df4f3c6931678a21ac548df2d7a743fdcd223c5de85adf35c8a46d  release/kernels/sel.by_instr.json.gz
4f979b2e7d85b794884ef04dd835ba3a3a7b0288fd091c95c34b8bf9e1d74238  release/kernels/sel.by_unit.json.gz
df2f37397be1b7de629501fed61d2740aaf2c0cfc40ab62eecc13870ea7fce72  release/kernels/sel.ccvtrace
90d6eb8fb153a232fff74622f5252c5a224550104907349eeb465c1bd5a66a90  release/kernels/sel.log
8d76bd14cc86b3e6fc5ff338e0a63e58014c961bd71bb08407792d5151d0e41a  release/kernels/sel.oracle.jsonl
c444a4b642c8f2e084bc2f1ee5ff80bcc4c703a510fd4d4eee7c24e2a106e705  release/kernels/sel.sv-hosted.log
3d932f39bd9f66e115a8ab454df3caad435ab20acfce9e30ea39a7b34f0a559e  release/kernels/sized.by_instr.json.gz
ed3275a2ed5519ded8deee51984ffb03fa53c1c22924f4ee598e944591e82d13  release/kernels/sized.by_unit.json.gz
bcd7b558347b1feed417f1f030eefddcc50d268fa01a6d6d012606a01a540c24  release/kernels/sized.ccvtrace
0d5b5db0909b2e2d118c14d8074b27313b74696a81b0f4ecc36937243f27b4e7  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
1490b393591702a5bdcfadb0cd39379b2f0ef46aa0e492c194186939d5ea3f55  release/kernels/sized.sv-hosted.log
6525044f8f41ab7af3f87669bc70b26f28025bacfee1b19ac301a3136aab5f97  release/kernels/slotform.by_instr.json.gz
fbe5a444bd16f2f9f2b4490cf65caade29b2bb8b18e31ff02409154a978a208b  release/kernels/slotform.by_unit.json.gz
36a3ada7c12b32f33658958c80f1a88caac274e542ce04b4c183db594090b638  release/kernels/slotform.ccvtrace
d79dc762db436ac0f3cd6cbb90d401b21ad84acb7bf54ad15eb30b237d7fe6b1  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
f97e1a0701f388b4f9154fb48db9c3e2576002f63647e108fa4fbc5f8e78a7e1  release/kernels/slotform.sv-hosted.log
ac3e376172488813dbd0df57424cc0ffa1a464a0db6b02deb74601a311113f07  release/kernels/spinwait.by_instr.json.gz
5dfba1f559aadb9517b73ff22dc2830334a6aad92486fc12c968177616e7f861  release/kernels/spinwait.by_unit.json.gz
09eb8951e746f020975bf1f6c62f456277ccae34c967766104af58a3572deda2  release/kernels/spinwait.ccvtrace.gz
bacd095173f2bc72a75aa3b49064228590bf85de75e5fa54be2b68f54016278c  release/kernels/spinwait.log
a4e8c1343631f7c450b509f3c79a6434e7d25fef5196b72f0d8289c9915b70cd  release/kernels/spinwait.oracle.jsonl
90fa1e0c3806c4654dd8c7c07f74b822f09c9611fd62fa3a6b173afaf6474ada  release/kernels/spinwait.sv-hosted.log
6e9cb5b18637935eb1e50fba1540af528848aa64af2992a9ada221ba4dcd9cc4  release/kernels/spmbank.by_instr.json.gz
bedc3764c6cf73152a1bf69d0679a577a24e3dae5302b0e7ae0aaa858f8e7d15  release/kernels/spmbank.by_unit.json.gz
eda26d2ed16219fcff8a7729f8f1172e482c6acb3b2a1a2a3803924ae3d4fa10  release/kernels/spmbank.ccvtrace
6561f5ae1a5cf3f0ac7ee5e42c9fa748ffed1f75caadfff1d4fe2e0e3468d778  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
a4138ddef0b7f41419d0672a90a3478605cec9114c2758dbcc993d7c7c3c9879  release/kernels/spmbank.sv-hosted.log
a16233511bdc3a6888552d66ebb2a7db1e6d9d354411165975e8d0b7c4e86387  release/kernels/spmlast.by_instr.json.gz
a11d49932d34c5cc90c21d8152acac4e9a8ec06244cc2a52432f3339c1bf600b  release/kernels/spmlast.by_unit.json.gz
97c40e4e940d8f8841b2e59acd38e6f04ee271912e517a4cec8a402aee430751  release/kernels/spmlast.ccvtrace
1a7e331d3263db884819edf93b79aae1d8e8a2635c5802ac78766b7c05469c58  release/kernels/spmlast.log
058bd26df96d7abac4295d031ab57caba454dd288a7dc17e70f3a95259914bff  release/kernels/spmlast.oracle.jsonl
dac60858d21a0e7720a4f94566b0d089dbe2e0652fa13919b5e1b6ae446c8c0f  release/kernels/spmlast.sv-hosted.log
13fc90a2357806eba65b54b634011c8aa4f9a3921cbd13cbdbbd7788ff608887  release/kernels/spmrmw.by_instr.json.gz
8ca13cd1470d7447d2a57e62e108fb3b8108661b1e9114a9693e53334145fa02  release/kernels/spmrmw.by_unit.json.gz
15b3a9769ccd7268fe4615cc6b036db010af97dd79f2e4567912e66879358c83  release/kernels/spmrmw.ccvtrace
5b51ab2bc47a066578fc803d850c3ac3318c2c3c7fa051c64773da1b85f78378  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
6b1222803fec0a6a1484a9ca6fb615c2502212847f6cdd8fba05f60d4a06868b  release/kernels/spmrmw.sv-hosted.log
2e2eb6672d06abc288085651a41f6e5615cb58ee6a405f2351dc67537ff9bd22  release/kernels/srd.by_instr.json.gz
cccff8abad46806cd389494ac9540f56eeb9f77733449d09ddfe05e553835a50  release/kernels/srd.by_unit.json.gz
6d30094404c8c8f54848ac45e42b7b7f33b8a613ba7a6e9fbc3fa8d6c9083dd4  release/kernels/srd.ccvtrace
2ce60bedecebb2acc1b378ac1ef31754ee88827787cfa72dd014ab4cdeb1fc18  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
696a5a885a0bef518f0aceb3b7ce5f3995985044e52636d57e4c3802c69b356d  release/kernels/srd.sv-hosted.log
2428460bd7515891eca13fc7bbe46117afc2a27414dad8d6b040ece86182be98  release/kernels/stall.by_instr.json.gz
a38cbf301fff33bf518bb3a4b51cb94d7767fc1961107f5b5668d6687867d45f  release/kernels/stall.by_unit.json.gz
4b0e1307806605ebd83d6985defff055a4f5253a0cd3dcf506ab51f8dd3a23c8  release/kernels/stall.ccvtrace.gz
873cd3d47e8c8fb50f661450116132f89650b2399c0eeff2a0237ab2528e571e  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
4196dd12c4fd26fa35a446df358ead9f10d2d4babc788d92e46db545af9ca58f  release/kernels/stall.sv-hosted.log
0802e4d8b78557da185c07051e49c33c782ac294364487f2288bb96e75f0b363  release/kernels/stream.by_instr.json.gz
c8dcbaf2cb4eb79d952a1d16c567692ea1cc13cceb4fb846b0ebf33516244e3e  release/kernels/stream.by_unit.json.gz
ea928f7581258de5b0390558748c96fc48ee0cc6a580b584b150707f786cc203  release/kernels/stream.ccvtrace.gz
88b891d5d315eff555a7b738171536299420e8c5d1d46db4b28d526e1b2d272e  release/kernels/stream.log
31af2c4e900cc0df12c369f823ae480de720af6db472cfb287b2a361813e73b0  release/kernels/stream.oracle.jsonl
f8abf239732cc51e6a17c8c6e10a836ee94df3195658f8c1e9498082cff03f96  release/kernels/stream.sv-hosted.log
5e2cfdb32f57ebe85931623c7918bfd6e5b99ae8c846151142f5143aad00d86e  release/kernels/swap.by_instr.json.gz
39f688613e4c1b5b336b010226117d35b4284e064099cf60637ead772bfcb854  release/kernels/swap.by_unit.json.gz
f5ae71fe7c3e2f3c28695a8b3b08d3fdb33d225b4390d79d16b74610032f5011  release/kernels/swap.ccvtrace.gz
9e02256e2b05224e6db9bbaa8c6098674d7bfb3d7047e0be866d72ca2926c458  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
8cb6eabbc4a9adffade1fa461d45aeb3fea3b6dea8c46f3ba08c81530bd7ab32  release/kernels/swap.sv-hosted.log
5c5dc22f3ec6cabebbf707ee9c0875cd572448a637d204bbaa3345addda01617  release/kernels/transp4.by_instr.json.gz
5bc9fe198ea468b2da7397ec121112f39d0ec177ae47c6412909cd7d59767e8f  release/kernels/transp4.by_unit.json.gz
fe95fe3ccb99cf473aa0d3e0b91eedf6eeb168fabfa2f26bae3916187b0f84c2  release/kernels/transp4.ccvtrace.gz
d343706d421ef96d898717a307642794a5fda2116e1feefaf301f07f0d40435a  release/kernels/transp4.log
58caf35f540e60980ffbaf3aff4d563a22d5ac1996bb9e1e1c3ed31b2182e4e2  release/kernels/transp4.oracle.jsonl
f16e69ba02ccb905e0ca3043302b016da546cc679ad702bc3ec316791f18d3c1  release/kernels/transp4.sv-hosted.log
a8c9c87ffaa6d53d33483d3992819fc79adac3f71738a415f2294ea6433ee305  release/kernels/unal.by_instr.json.gz
82b1a921fb59cd363ff50e472ddbe0e66ce368c02538a489f88ba3cccf29265e  release/kernels/unal.by_unit.json.gz
00889fcc168907437600f542b6a361c07512e9684c8b48cb1e9081a88ad8a791  release/kernels/unal.ccvtrace
107ca34a996a5a8ca1ec17ca73518026578218362c0e5d35ded9352d9aadd7e9  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
c728b5ebe74b404a3e8f256f02d566cbc534a93b97ef747fa28d1416f4c23163  release/kernels/unal.sv-hosted.log
dfdd1f70b523fda6173d1028f6ffd6081e5bf2e7e8dd0faf51ef1a091ec8523d  release/kernels/vadd.by_instr.json.gz
e71ec3ea4d7854220febd6d206afd834c4b0315ac2f313f388ed33e0e043e7ab  release/kernels/vadd.by_unit.json.gz
7441ab4335a62bece3b63e53d37924835e8f42e5d1ebb9c9cacc5b7d89b8f6f0  release/kernels/vadd.ccvtrace
ed8337ca31dde449a5bc0119e917f548deb8dc4c12c58bc8bfa518f9aabe121c  release/kernels/vadd.log
b67b9b431fe032c9ed092afec7d67e4d86efb96acde6774d34c417b6afbf5cb0  release/kernels/vadd.oracle.jsonl
006f65c6973a114d87987c838d4ee4b8c33b1cc2af26a7da1f396bc2b2ff5bbe  release/kernels/vadd.sv-hosted.log
12c12a7ffe915b55487c7f2b7b3bbf623bf29b4d2c7bd7004dc9884d8e27e60f  release/kernels/vadd4.by_instr.json.gz
e73f6c1b0e0d997caf45abf532d609a68d2cd9cf163060eef98afc2392938cb2  release/kernels/vadd4.by_unit.json.gz
8d34b03b739725c874c52b29b6b3fd474f338c55f299385b7da21480981c76bb  release/kernels/vadd4.ccvtrace.gz
ae76ee9eaf77cc16bdb68db79d39881d0897b04a1da9ec6ade0657efc55130b2  release/kernels/vadd4.log
73cdf830d3be4018e9d8c7312116a23ceca29bc2927a45d2ce7a7a84f924c021  release/kernels/vadd4.oracle.jsonl
9145032d6292bf2f322d5ec6d95b8c245e7cc940bad76b7ba3a54978efcc1cff  release/kernels/vadd4.sv-hosted.log
f55735fda5a4e3f07be1e9b0c882f15aca3be7caeead047f0e2e0296f6cc4429  release/kernels/vadd6.by_instr.json.gz
0cb2369bf783ec5d1ad1e1814b226ceb51a1ca1c7842cf0c72b0f0302318642a  release/kernels/vadd6.by_unit.json.gz
1e18db2068521fbe298b46b058f858c56ba8d6538a638c98acc6da5fe76458c3  release/kernels/vadd6.ccvtrace.gz
6f4fbd4a6304e184bf75da61f4723bbb49dc8f5e3de7633ccb6cecca6ce2dccb  release/kernels/vadd6.log
64e7c524d291900dc9d184ffbd28250dea9d7bea0b08879d2da5afd08d8a4a8c  release/kernels/vadd6.oracle.jsonl
6ffa223b6ee2af547ba73b001913da61d798c2d23b3b7f2f409f0df0beb536ee  release/kernels/vadd6.sv-hosted.log
8af7837390e94da8d77087598a01ab885a5e444bff2aa321a3fb217dac2e6112  release/kernels/vaddslow.by_instr.json.gz
8545e0c901d3c5230e746300c8612515f2bd8277795808b573a1e801065706f0  release/kernels/vaddslow.by_unit.json.gz
a7ab49e281cdb3ff07197a974be9f53eefe23dac9567f5f8f807700a9aa09fdf  release/kernels/vaddslow.ccvtrace
72f48c2fac364bbcecf359c352e59e9a29c4644785eeb9a48e2d5dec568e650a  release/kernels/vaddslow.log
b2f1c0dd58ee467148527b435eeb60f7f4608395d76a594b56c0c4170fb39b47  release/kernels/vaddslow.oracle.jsonl
e95b7e9351616a932e16e828e684307671583454ea26135c7eba8b4abfcb2084  release/kernels/vaddslow.sv-hosted.log
5c2a082f1445e1f4f3facc37404e3e4884e85343ad29194a6059da3c76891fd9  release/kernels/wait.by_instr.json.gz
4cff7cd66f6070c1a11e9f9b37e910a7958f9c2207f7eabd310ede9a675151cd  release/kernels/wait.by_unit.json.gz
2f577c384c6c998f4abcc08718c53aa2a04471e1bfec8753ca65397c276239a9  release/kernels/wait.ccvtrace
a4b541787f89984859702ef435c50b6e83c639eb12de84b361c157ad90a53f9e  release/kernels/wait.log
3fb4eb45b20459da49a7b61badd9736ad5c948a186faa6a4413e33b9b3c781d5  release/kernels/wait.oracle.jsonl
bc1d500c0961401c8bbd1f1cbe3417b11dfca35d07e41b0098ccaf039860f2ad  release/kernels/wait.sv-hosted.log
ba80809e5fa317c9d76007434b6152fa9d14ce820db2ae54a34ac748666bcbd1  release/kernels/waypred.by_instr.json.gz
8d7a316f65c6ebf64d3e3758fce88b425071f81f87da8b58b6b23c57a1410ad4  release/kernels/waypred.by_unit.json.gz
f5a6427c6394f37612d37a4f9bd4c690746f13fe899bfabc287823dfae4a0e5a  release/kernels/waypred.ccvtrace
777ec4abec2069c99094b44deb2b3845c4765540fdbc48c0bc279fbf0adcc883  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
ef215710866c3d71f35cd216b93f4b04d03be6ad7f2ab73f805fbd1775ef883a  release/kernels/waypred.sv-hosted.log
fa7be4f1a4e7a8427f0b7699393e48232b468958484ce2443b4805dac7b97471  release/verify.log
8e9fe337d148c87988221bc367f18c87982f18a3aec8018ce33a2694cbcea9e4  release/wiring.txt
```
