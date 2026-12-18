# Snapshot snapshot-2026-12-18-7821568

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-b38c7f66-le34d0` at `78215684012051e56f6f76c7e6c957ed9a119f50`, and this branch is rebuilt from source by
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
| Source | `ccr-b38c7f66-le34d0` @ `78215684012051e56f6f76c7e6c957ed9a119f50` |
| Built | 2026-12-18 (UTC) |
| Gate | `tools/verify.sh`: PASS |
| Compiler snapshot | custom-cuda-complier `release` @ `40b24d4fabae3d44b54aa3e8edab478bf2600783` (source `37d1249233c56931fe6264afefd82ceb315d5773`) |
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
| `atomkill` | `name=atomkill finished=1 cycles=12528 from_fetch=11456 retired=1652 issue_groups=1652 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=52/70 violations=0` |
| `borrow` | `name=borrow finished=1 cycles=1272 from_fetch=200 retired=7 issue_groups=7 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/70 violations=0` |
| `brs` | `name=brs finished=1 cycles=1272 from_fetch=200 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=29/70 violations=0` |
| `byp` | `name=byp finished=1 cycles=1302 from_fetch=230 retired=14 issue_groups=14 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |
| `callret` | `name=callret finished=1 cycles=1430 from_fetch=358 retired=40 issue_groups=40 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=37/70 violations=0` |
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
| `lnorm1` | `name=lnorm1 finished=1 cycles=3910 from_fetch=2838 retired=526 issue_groups=526 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=44/70 violations=0` |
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
| `retmiss` | `name=retmiss finished=1 cycles=1362 from_fetch=290 retired=19 issue_groups=19 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=40/70 violations=0` |
| `roconst` | `name=roconst finished=1 cycles=1251 from_fetch=179 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/70 violations=0` |
| `rogated` | `name=rogated finished=1 cycles=1271 from_fetch=199 retired=7 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/70 violations=0` |
| `rokill` | `name=rokill finished=1 cycles=1665 from_fetch=593 retired=41 issue_groups=4536 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/70 violations=0` |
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
| `wait` | `name=wait finished=1 cycles=1299 from_fetch=227 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=37/70 violations=0` |
| `waypred` | `name=waypred finished=1 cycles=1414 from_fetch=342 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/70 violations=0` |

## Manifest of release/

```
546ba04a4e95a67037293c079864eba01a600ac199944408ee3c1bbb59fa16d0  release/kernels/addrhigh.by_instr.json.gz
249adca31f18d4eff576111a8c2b4d0f2d4ba682a8cd718b116876c517df8c9e  release/kernels/addrhigh.by_unit.json.gz
9a7849e700b0e6f4bee9bdfc92f2c63a8617db627447964f0bc65471558b5679  release/kernels/addrhigh.ccvtrace
ba714f67e0326fadf8e5f2f5769367143488e26fe7b398d5467de9722c8a7957  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
6d37c872f11d20f22841742fa41c2c5582769d59fb333db14a777ea2130cfc87  release/kernels/addrhigh.sv-hosted.log
e87f207cfeb810cc0855d44cc9dbd08f3a77626811f30e9156fc8a976bcfd917  release/kernels/addrlimit.by_instr.json
4f9931dfdf918c3c205ad516911048d46d597a8394143df87d4f47a7800fc99b  release/kernels/addrlimit.by_unit.json
104d57d1ad109e568a4198cddef3962f54dfc7ae1af180e77b3be7af8f65bc50  release/kernels/addrlimit.ccvtrace
56855e2bc2d0c0ad6ead4cf7727eb0f903929a04811634eb84545b7bae4c64fa  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
9f3422f7479faa6149172d8437719aafc3208eb377d32f5a2245d97b88d14b0e  release/kernels/addrlimit.sv-hosted.log
e36f2a47127f2ad9cb65abff761336db859d71162cc8e3a8d1e52050cf49c5d0  release/kernels/addrneg.by_instr.json
282f6e5edee6d1a205a1362558ecc0516c49601d590e9a081afbf7a41c131d81  release/kernels/addrneg.by_unit.json
7edd9a97003bc4c38b70a57d99a485c0fc91895c08c2dcf4d0a6f6ab99e99770  release/kernels/addrneg.ccvtrace
3f8cf6bc9be748fc7c83d2c567aae57566ae3ffad5b84a82c0589e514501811a  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
858e8bde7a45c6f5c1b09aa21c32a3683d91445568737b31397017d4fb6ce32c  release/kernels/addrneg.sv-hosted.log
77375469f79959ee636d39d540571db96992c33749abe6d137d77977f0999722  release/kernels/atom.by_instr.json.gz
ee43b7490a1c8166fa83cc4c88e19fa23762abb59eea3b3e0c8e012b62f4713e  release/kernels/atom.by_unit.json.gz
229283b1c3c67cc5b5914b01ee1cdc1ffcd0c1ed48633297d075c5342a0deeeb  release/kernels/atom.ccvtrace.gz
47ea22c9b69de92e49310fec009483c1e10efe25f3f7e4e86ccbc97b53432860  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
9e6b6259546e31d5720d9fb6855d1660f0fcba665835d30e5978179fe89a9b7c  release/kernels/atom.sv-hosted.log
62441f1c304f73b87d60d09bf3922ef2918c3558193361dd03640b5c9913e393  release/kernels/atomf.by_instr.json.gz
214adb22b48f7dcd19c1090d921ca116f200d0b4f562f39aaabc57781887d1d8  release/kernels/atomf.by_unit.json.gz
d15c39ea124655d2be76570178ca6a3ac4718aece24fe226af978b77e4761900  release/kernels/atomf.ccvtrace.gz
a8f079c83daa981ee477946e0fc76dba1b52d5ca1c8bb27e7d60001a962143ab  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
0b7b2e2f35a040c255d52f389b9aff1c25ab245c35517d2bd3279bd9bc38e39a  release/kernels/atomf.sv-hosted.log
e37ddd3ad822f574f10955c8f9196dedd0a3b3a35503daf86b97223486e5c8d6  release/kernels/atomkill.by_instr.json.gz
897b9728771cca32cb5d5cfb91d900ab17aa2741d6fcdae2d251a2b3089a7d61  release/kernels/atomkill.by_unit.json.gz
24a837e820843ea481b19609567f68142176debf6adc76fd67765d82e16953ec  release/kernels/atomkill.ccvtrace.gz
c49250b31cc25a13469eefa3250964fc9453e19ce4cf6b7586dd176d97e8c947  release/kernels/atomkill.log
4e23d78a339c9cc325647c40cc6f76c349bab146e49a87a199de433129dcc2f5  release/kernels/atomkill.oracle.jsonl
d3c8852a9b24553c179cdfa41fc303fcb1cd6d873d3c10f8fb699f5c3f832ac0  release/kernels/atomkill.sv-hosted.log
351c24a2cbaaf2acb88a14dd2fbb31a0bd765d918e98ff17c5aa4c977f00a492  release/kernels/borrow.by_instr.json.gz
68dd5b2bf8efab1baf8fad55882a577100db9ba53eee473f5931dd7066859f14  release/kernels/borrow.by_unit.json.gz
a59cf56d866267aa2bd7d89a916b0df279bc00b3561041de245c904079a14209  release/kernels/borrow.ccvtrace
a8a96401d8a3b624bea33b2f6eeb23d51a88e20b2e73a5d791c88130b8bd5382  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
87117fbd03989dce4924dcac5cbb562fbca4bace26545346da0fb14155a1bc56  release/kernels/borrow.sv-hosted.log
a2b87b758cd4e4ec187ca570c72aaaa8d14881aa809f396f90410342ae118010  release/kernels/brs.by_instr.json.gz
249d28e2a1d71e158c6c924a892029f58a6fff4c2affd689ec6dcc2b8615ca6b  release/kernels/brs.by_unit.json.gz
09cb0cf8120313ec1e92ab7345e5bfa7781ad506f8f29b3f39e0f096531d79aa  release/kernels/brs.ccvtrace
251db1306cdefc4d0c4aeacc33ce28ce0171e270dc971aa0a2a6470e4168452c  release/kernels/brs.log
9d425d5a76ecfeb8b172df677e2611e8a1a02c02a8e658488f7c5ea0d29a7ada  release/kernels/brs.oracle.jsonl
6a056da9f9ba626f7f77f44a2928631f174e236e9a28fc77c627825faab9edda  release/kernels/brs.sv-hosted.log
d47589c266c8628d027427fa7a954322918e5ce58d67a70e6d5c093873533f8e  release/kernels/byp.by_instr.json.gz
3cce483e583214f7009179846919df0e5d79e49e995c5179f1128026b75a71cb  release/kernels/byp.by_unit.json.gz
102e892506fa9c5ad7f726deddd18b1c167ba42760210a8a8625b78709900fdc  release/kernels/byp.ccvtrace
536dd74c61754b9577958eb2dc2c84654b9030fcc5b8cff5b1449659da610d35  release/kernels/byp.log
ab6cba767a11b6651c6e47041d142da3a4ad85d20f3e9377fc4cf03684cb4ddc  release/kernels/byp.oracle.jsonl
390d8ad43bcb6e5e2ed1e2efb534da61b2d14c838b24cc2150abf75faf5db352  release/kernels/byp.sv-hosted.log
ec3f27d75356a651d9b1752ea7d3f944a0a570bfec1926941791719b2b0b808b  release/kernels/callret.by_instr.json.gz
e8244726229eafe584b189553c62051f399aca7256da435433a1cabf609d8b59  release/kernels/callret.by_unit.json.gz
13b12368a33ec5476adf98bd930cbab6dbb560eaea0bb8aeae767f8f2d7c3236  release/kernels/callret.ccvtrace
2cf6a6ace8fecec613e85acdea8b42e24981c2acec65705dceae81229a7d7f30  release/kernels/callret.log
4b46bcf44a1a0817c2f8c719f8655950fbdc2230ac468f9e4798d213e0d12324  release/kernels/callret.oracle.jsonl
f6eb2c44fc7d2d2b6e1f1440dc7c0d15931ca63a6ddad2aff41914662578b1de  release/kernels/callret.sv-hosted.log
8d7457871b2a8d6745e9f67a5241ef7ea9d140dfb787ebefb8a9163f95963160  release/kernels/cas.by_instr.json.gz
57fa7de240ec0b8f2f5913f0f0cc058cf4cd0d801caab58cdf737860f6da066c  release/kernels/cas.by_unit.json.gz
12064fd335f9d748b84afc06b0a866c2536bd674702322f788b858157e705b93  release/kernels/cas.ccvtrace.gz
b22e33ed29891f97d59388ed00a0ac847e68f039509f7eff7a75863f2eade85d  release/kernels/cas.log
4ef826ab82fdbcb257af58875b44cb922407d28220104c5c1dc60f3e0d6014a0  release/kernels/cas.oracle.jsonl
b90bb3df1989f9ec0d8860ae890f78db3e1c7fbb6b48301f8c65b6ab090aaf3c  release/kernels/cas.sv-hosted.log
653913e385459c9a8e4f275e97eebf4fc93acd871e9d4931339aa62a0d39499f  release/kernels/chains.by_instr.json.gz
6f5dadab9be27d8cc6825fe75f20443782c15cefa8b68dbbfb436b71aef82a10  release/kernels/chains.by_unit.json.gz
3409bb6ffccc301b653598887ddcc925ffa2c8941d6c9d4b85228700e3f073c4  release/kernels/chains.ccvtrace
759299305c0bb4c33a8c42ea5caa84183a91035efef1463d5e909f262ae2cef6  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
443bb1f9380ad3108bb619796cec9e4334c8c85bf173e43d97d0268b523471d3  release/kernels/chains.sv-hosted.log
fa4cdfa13e63837255ed57b39fb6a459e8cf911c07cfd844bae1ff84b80730ae  release/kernels/coll.by_instr.json.gz
adf66fd6a1ffc0b7e6835e13dffae69faa048913a4b2f60158a03bfff522799d  release/kernels/coll.by_unit.json.gz
6e656d29cc9582aa3eea8598c48fe2e3bdaa000a1301465c2656216975744814  release/kernels/coll.ccvtrace
59a2b6f9ac26c7929236dacb20fcf2040e96ec7b3d4edb8db220cde9600bf9a2  release/kernels/coll.log
23e344f0dc1b5b2b9e85c1f1e3b34c626a621b1c9d5218ce7ab8f60b61b3dbca  release/kernels/coll.oracle.jsonl
b650724809e9af254e9c7fcc4c0fc04db19be08b64100e3bc782e148c3c8d991  release/kernels/coll.sv-hosted.log
6578235c434bb67e323b50c8ef784f45677443bf5c0282d2aeba5e4ac3f95ca1  release/kernels/contend.by_instr.json.gz
577a2a6632eb4e66a0e288c4ccbb7c14d6cd7827fbffbec0d99f1b2e95438ed1  release/kernels/contend.by_unit.json.gz
d787e79ad1a698d61c7c1150f48b39b1a828403ec3535f62c2a0249467708a82  release/kernels/contend.ccvtrace.gz
3ea61dd1e9aea16f22f4d6f29d5c7f6afc8ff75c5c6d68a0700d68ee09ba05af  release/kernels/contend.log
1c408e87e2385d070dea3f70482b6864ac1208d89b1d402556e8d2a6c1ca6319  release/kernels/contend.oracle.jsonl
0f10dc5f9fa35414eabd425761e84857aa6a36681f7856650d306f626f078cd0  release/kernels/contend.sv-hosted.log
4caf89a7ec504ac820dd8d5a5a4cba7a080e0133c8b755008ae95f07e5161123  release/kernels/div.by_instr.json.gz
bec94f8d388703734f3946566db2f50b0dae35432e3683bea05f320ef261d9eb  release/kernels/div.by_unit.json.gz
98bf99700a46d3135bbc4c02220a702ce9d250e0c7e19ba75fb425b555e39a55  release/kernels/div.ccvtrace.gz
73171d2210e9f805c6f9d74d5a41175e739de3a2b52e18d82d6a682bef4e01e8  release/kernels/div.log
cccf56cf4d6ce370ecdd4c3bde78b452e84061c767c64d45b7a63f495bc9be7b  release/kernels/div.oracle.jsonl
fce4c29626ecc851aba12d9b85dbc552374a7e331e517ff0f85f68143db938b7  release/kernels/div.sv-hosted.log
f283825744b6ecf8dacd47df9e1b13bef5a5b3584e9097eec4c676785d317030  release/kernels/divchw.by_instr.json.gz
ae5815e83e386b566f34802ee5047cc54c6fc17e37ba77e00882c4628821564b  release/kernels/divchw.by_unit.json.gz
0722e16f16d6088fe947caef91c0b06c63fc6fb94e6fca5e4d9b4618b30150f4  release/kernels/divchw.ccvtrace
f1e7e10e191a6587394e1dfac8f8270d4774b7bf783c3c5731ed0205ad67ff01  release/kernels/divchw.log
d83c050064d38536342d08ba639aa7126ca6c006ad04671a8a2f124f353f5fd2  release/kernels/divchw.oracle.jsonl
82346861b04f0abab4be1286559e06d2b80b1b32efb438520572ed6f2868fd80  release/kernels/divchw.sv-hosted.log
55d23fc0688ee67f0b35da7b94bc66d840292cd0c6369b08ad13b9fadc2828f1  release/kernels/divtail.by_instr.json.gz
570c94e767473eb91a8896f809dc74ac4cc48decf890e572036d4e77dfb67518  release/kernels/divtail.by_unit.json.gz
fb623c68749a75032f503eb908a030ff65614e6a2393bdf609fd8260d72c4e0a  release/kernels/divtail.ccvtrace.gz
a89335fc02050616262d55303f33ce15f4adefc8b71e9e0c2d2707785e886d59  release/kernels/divtail.log
961bef320919bf98bf91a758691479124d7fd4e31c39a0a210356dccc4d3f2df  release/kernels/divtail.oracle.jsonl
5a531fc5e2be09cc84c444d15762918f206e9841506c70337dec74c59009f8f1  release/kernels/divtail.sv-hosted.log
b503c20959ac1377cac0120d80b0d60dba730d79683edc40fb325229b8516ab9  release/kernels/divtail2.by_instr.json.gz
3ffc3ccd9ead67ca8745eb69b785565bb0763b4ce37a0e6bcca10e4c90b78d40  release/kernels/divtail2.by_unit.json.gz
9a2c75f8da1991633581cd1ca8d9b1eb2b0627c26a7d27c7001beec9cf3e5260  release/kernels/divtail2.ccvtrace.gz
49a96eb045c7c89a4faf397098d121b32dfc97a8f866c1880a79224afc1f2cbd  release/kernels/divtail2.log
fb5d732fcb6cae18ac0d6db597a8a2ce050fb1278bf27e63c194d3dac957af28  release/kernels/divtail2.oracle.jsonl
64368198c9800053a0bedaa7b71d5ffba9391cdcd1fe012cd4ece357d6b9a85c  release/kernels/divtail2.sv-hosted.log
6e3a816ec64609ab598bc9ba0f67a2bcf19ba65a653dec67b1e5aa5b45d86fa8  release/kernels/fence.by_instr.json
58f70155d3a3d37546aca23ec8f1a0178728c30bbc160d2d2a4fde86e0b7ce98  release/kernels/fence.by_unit.json.gz
b35d7be8e07954076a2e808bc99b52a56edbb409d68eb143c3413ef70e25257d  release/kernels/fence.ccvtrace
79f03977dea991feaf878b13c3aac6a771b3f110b6cbde2e7e77e20f3c047733  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
ac761fbbc465bf08bf691e9a6135ec26a5571843c71e8a3157e1d0008fd04149  release/kernels/fence.sv-hosted.log
81d731a5afd593af5709068742f47b3afc1b22ad47eb631786cc1596fc6e976b  release/kernels/gather.by_instr.json.gz
00c59093842bf1d3a4e0ab7d955bbafcbf6cd8f4cad05be0acf2d087337f4238  release/kernels/gather.by_unit.json.gz
140488e076b0b65e69eca666cc4d6b01421ee73dcc61fd1a27e8ea6f395bb343  release/kernels/gather.ccvtrace
08a9b0a245b9d5021d7f2f788aa6549f8e9b0f3c5e41c402f7d0ab2d535d27cc  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
18f598206e52f3ee96c22213856372062ef8c47672b316d7f21b6958cd357c39  release/kernels/gather.sv-hosted.log
903cb7a9d4f1747967c7ff61e273c040e24a7d9476df7f1e36bbe26a50d02b9d  release/kernels/hit.by_instr.json.gz
a3b85dc9027da2f94d49d2b9dc062f7098eb175980f166f6d17658379e8cddee  release/kernels/hit.by_unit.json.gz
3f01160f3cc52fb58b9b30044b65bf367dfc272fb9700eb23d027bc3ed39ccb7  release/kernels/hit.ccvtrace
7b81ffb6c9d3b6621f0d621a90b18fb764dd92aadbb8b37176c8c7721e3dc106  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
2f5ef1ccfeeeb96b986caf5f29659e1a668bd9908ffd81a34c5b62aa2bc36ce1  release/kernels/hit.sv-hosted.log
d06f90b33e7f4749bacd49e7fa45ac3277270ffd406f00be3cab708d373f59ce  release/kernels/lanectx.by_instr.json.gz
1204ffe8ab222554e4df5b79d8c1fb7ccb86a06c6b16e9616734a2d9f51f9294  release/kernels/lanectx.by_unit.json.gz
82cb80ce34af6c0fa81ca04d132811861ab0b2ebee2201e6e3bfe7b700ef01fa  release/kernels/lanectx.ccvtrace
59d62fb1bc693de930aed937cb5dc52a2cd11c32d9b1354f6a8c51655c48ca2b  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
55261a8bd1b36a584a070a5cc696abd9e0c3e64a1747e86c1ed3481aa13a0317  release/kernels/lanectx.sv-hosted.log
816b31795b1d26256b75ac08c5c720d11ace7a2d03ecfaa98cb871de73187cb0  release/kernels/lanectx2.by_instr.json.gz
0a86a70704c0314e473be4393bb30912b40d42006d16f10363011e990498bf96  release/kernels/lanectx2.by_unit.json.gz
43d7146ec85dd938ce5f9da1af6abcd06964948b4e2a844412f46ee4a3952fcf  release/kernels/lanectx2.ccvtrace
b5a07bdfa0fb2d1b03e4abc63261077dd8786ed4702a1bf694739c37024d5291  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
83defdbc5973aa9ef6c8be8f04fc752bafc167365fde41a9eb70cfe1a51e39c2  release/kernels/lanectx2.sv-hosted.log
eb3d606a91cd81785c1362cbb4875c79cfdd52c620f601db7490c857859ed2ff  release/kernels/late.by_instr.json.gz
2ab9053ca0ad5c7d527611fe5d28c6dd51b8555e1f45e758a3f481069191b195  release/kernels/late.by_unit.json.gz
c194ba05b4d7c623911f7d65da2f71772ab985bb6c6fca4fd9554b1a82cf66bc  release/kernels/late.ccvtrace
73f592d86475ef3960ef37038a1724c8aa7d15d37220a19717ccaafb2dd6a4bd  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
e6f43276b547f043360972dc965fc0adb44978ee8168e303219a753527f4c1cf  release/kernels/late.sv-hosted.log
bde9ad95bbc6d2063fbd91fced0aa321574c65b7cb0237208d2c407a746cc865  release/kernels/ldpar.by_instr.json.gz
a2095038247d7a6c17ac70fd6faf6c25e8136ced2e748bc239b4de3d91d3c67b  release/kernels/ldpar.by_unit.json.gz
a2f5554a47958eea73856ffc88822ec7589f4ebca69c8662e4cb26eb4ef9b26b  release/kernels/ldpar.ccvtrace
681f053ed07b8c1015a0e78e0d86af63dfde4e1442becaff340dc69caf8799e2  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
a83cd23a06fc1de55b753d6d2cffdd92dd9591e2bdf4ec84c47332fed973aa4c  release/kernels/ldpar.sv-hosted.log
ec35366c762d4d78fe7ee2ed92cb389f05eaad3dc48ae1357096759cf3df5c6f  release/kernels/lnorm1.by_instr.json.gz
74881b93256a60eedba13605425fe4da9a64f5203a4abf198a3e42d1a0c5661f  release/kernels/lnorm1.by_unit.json.gz
0397f222912e7fe08a7122de2a0d4353e9aaa984ebec9f570aea2f133e4d1ca5  release/kernels/lnorm1.ccvtrace.gz
fad6f1dbac75e7bc714e73399a684aeb7963e8e33c9cc3d51168ccbed034f91f  release/kernels/lnorm1.log
0560d358567beba7a91dc402d63be993d8e47b1fa6edda42bf6f0000f784c568  release/kernels/lnorm1.oracle.jsonl
c5d1ac2e0a05099584b459bf719324c5a926dfdbf07941e5de184e4ad424341b  release/kernels/lnorm1.sv-hosted.log
dea74cd9333015cd05cb9c07bbf6a657905ee4747b18de81537ab6b6c1da67c1  release/kernels/localsp.by_instr.json.gz
5f3e50bfd32cd31e2cbed5e7ab6499204839124d6ae0d8373e2cf5b48c417ce6  release/kernels/localsp.by_unit.json.gz
f65a75cef2639c82c1cf3a9591ad31c95f5c8f1418aad97784dc2681319c1999  release/kernels/localsp.ccvtrace
f4e253752a48fabe7bddd5d92f0c93d856c94873dbf5af5627f0d08672bbc9d0  release/kernels/localsp.log
838201be0a5ffc6f0c09659108ae76cfa47abacb8808dd0e79d194089eb7fcae  release/kernels/localsp.oracle.jsonl
ac65bec58c1a135fbf8fb853d3cd9d455f6e967c48831b117a433172a288d0ee  release/kernels/localsp.sv-hosted.log
59016b9a2ceabd107fcc7fcacaf3126d30fe51cfe179fb79888e3f7a59a1d652  release/kernels/loop.by_instr.json.gz
cb1cc6fb1af0415d746bc08a898768163d5ed9ac258a007c75d9e91fe1a38846  release/kernels/loop.by_unit.json.gz
0108c15030daedfce68960e353a4904b7838c2b615f97caef0933c2da2eae1c5  release/kernels/loop.ccvtrace.gz
62d5b549ba66285a79f86594fb7dd69fae3decca33f25d2419f62a704599360f  release/kernels/loop.log
f86c35c22ffc21c65b04e75943852ba71c33d450d97356282eb0ef950f91eafc  release/kernels/loop.oracle.jsonl
7be0e8687f5aab1d3d1412d1a1e8ce4b232700f80b564551e6db6a8ef263fd38  release/kernels/loop.sv-hosted.log
6770ecfa42a06da407bf7c315ccaddd929a6a5cc3a19ad717eb76ff7f03db836  release/kernels/merge.by_instr.json.gz
bad736dd8bd80db5ba1af34b097b53909bf2e825be76e6a66edcbf23c8b562c7  release/kernels/merge.by_unit.json.gz
fb68553ed484021ef7134268a22e30e30d7bdf1596356eab04febc5d540f662e  release/kernels/merge.ccvtrace
7e3e5c5caa853fd7f25b3e6c0080913c254197a5dcf5c07e0293fee6b9aa3753  release/kernels/merge.log
66f129f485a925ea5e6a6623b04e6af664baaa3f1a55f1eaacd083f7f97fafda  release/kernels/merge.oracle.jsonl
e99399145baa82e4ae13de276bdb5ee27cee46be07495092b4338857e8aa35ea  release/kernels/merge.sv-hosted.log
f371a22181310dabd7d5cc1b1a827f4af533ceb1545e6ddf292a81faace50a8c  release/kernels/missrun.by_instr.json.gz
da5c243c7aaf69b0417129250a44eb16525e8f47b2c6440220ed0a57f7d2bf34  release/kernels/missrun.by_unit.json.gz
4f9910223a20b9b03fb962aaf0be746611eb3062668f8fe7b9f485d3e170b58c  release/kernels/missrun.ccvtrace
34de91ae452373a30ae817002a999745ad6b28f27d9ce632ac82035b1fe232dc  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
1dfeb7de4603d8afc8eca14295557922d8b3e5dbfd6536cafd8783721ca65c00  release/kernels/missrun.sv-hosted.log
34d2ce543cc9c0d859a17872618511fb6f25e5c7ea42641971a46085641f08ee  release/kernels/mload.by_instr.json.gz
6db6a66b98efcba10aa9499f6aa4e8c5a1c9a4acae07e7c939bc5ed2903db44e  release/kernels/mload.by_unit.json.gz
b936a60b45f326df385293b76f02111dbe0da6d71a437ae0391a92b51c11b369  release/kernels/mload.ccvtrace
a9b9a76933b8808f655988beb9bdd82c2fab4d65bc30deee9c4e401418667e34  release/kernels/mload.log
753c81546125a3b84a418ce1ada245041566726ee3b41d35de4a0917df802071  release/kernels/mload.oracle.jsonl
6139aabcc5656fec35517538e08142ca5bc36f65ce922a99031ecf102f78d207  release/kernels/mload.sv-hosted.log
b20649c3fea08deb1583bb125d5dd75558cc118a81a2f180ab921ad76a2f1f65  release/kernels/mlp.by_instr.json.gz
9c3a246c4915145b68863d26ee3f261f10a7ae5305c191a7160bb8ef2fd4912a  release/kernels/mlp.by_unit.json.gz
8b415de770268c40ee6c6aad128a373daed075bfdbf38882598292645039548b  release/kernels/mlp.ccvtrace
52e24286b67c10c2eb1e8bdb8b09571b0d000e61277a640f84e7ec9ae5fd0842  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
a9773de4e57e10c8805f0212e6dbbf243251ae0a58e7af9c4711f283bed5146d  release/kernels/mlp.sv-hosted.log
25d5a2ae7aeae54bc73c4dba08de63a5cbfbf5fafcafd3fe58d2b31bf79fba91  release/kernels/mwmiss.by_instr.json.gz
05cfe3e8ebd5cb3551828f76a5759d510772084c71fb6848636f8d01b0ff00a4  release/kernels/mwmiss.by_unit.json.gz
8d02dc65f9f818fa2c16a23758fe801ba2c1cec1502106194687dbcffd2b7137  release/kernels/mwmiss.ccvtrace.gz
c99607082c5413dd2677a7bf0b77bb9f4dd01a3fe1baff25facd93b77bb8702c  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
0ec955222d9d1b5560dfbcd62edca4c5ef74dc7c09d5704220af19af37bdc510  release/kernels/mwmiss.sv-hosted.log
d80b9160a0dac65f9f77169a6998a551bf2295a3f69bf48a60ccadb75296d8fb  release/kernels/narrowadd.by_instr.json.gz
0e609e70e795c1066e5b360cd18aa35cd309ae01df795b6d8d04625c312edc5c  release/kernels/narrowadd.by_unit.json.gz
666a610c3d3cbed5842506132f2cc30b30ab540cc1258e2b6f5e1c58ad8c2e11  release/kernels/narrowadd.ccvtrace
eb280ecb2e45889c148b1df5231422050f3091633585d45717711b8f918f690d  release/kernels/narrowadd.log
eab45f36b76a7cbfe2fa325023665b9e56d93b74cb1d04ac1bb1fc2b6a651ccd  release/kernels/narrowadd.oracle.jsonl
f10f9b093e76ad82a3448547f7ea06fe5bf53939e28d30daea1ab47e1881cc59  release/kernels/narrowadd.sv-hosted.log
a72c88de54be8adc34e476203340239236a83fff5129661356fb60afdcd3f1f3  release/kernels/pgcross.by_instr.json.gz
9ce778b4a5acf80a2bdb4eb8cb220d017897614687b30bdf593117aa8b7831aa  release/kernels/pgcross.by_unit.json.gz
e7ddd622316ce52d47be643fe498320ac183dd2ad063f42ea0b72e9605f789a5  release/kernels/pgcross.ccvtrace
e82d1f4c294659b80970c964c410b54f09004156b35dc62b0051a7c1ae7e04e1  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
0364246b1e0641d3c7203e13f7933e9aff8744951edf4b6e4bd79e91bdc6a469  release/kernels/pgcross.sv-hosted.log
7ee199f1732ec240f0f642f450dd9ac408933f223c8f5ad6a20c8f8ed9ea40b3  release/kernels/pguard.by_instr.json.gz
07834818849125cd6dc68bf73154e5c164bfac12965765cdd840bcf348b93f12  release/kernels/pguard.by_unit.json.gz
dcf7267c90492150ceddf2a18ab56b6d5faa3b3d73940db19421cf66788f925c  release/kernels/pguard.ccvtrace
e205d31c2943ac1a390f0437a983cb22a3a705d680a6d93bfc9117365460c501  release/kernels/pguard.log
c65e71f082defade3ed0083a69280af1d14d0311a68bf55d8258dd31cad05810  release/kernels/pguard.oracle.jsonl
884d728a60683f575d3d2b9c82afb4c8e64869b998446937de57c6223e0d406a  release/kernels/pguard.sv-hosted.log
e109be3611d30bcb3a82e5ee534e3c8febd1dc05209ed1a737f3a97ffa207147  release/kernels/plog.by_instr.json.gz
833b51ee4836c83158cd89337230344897b25eb895fc6f0d4df99f6021c6f372  release/kernels/plog.by_unit.json.gz
ef8ec753085fedc5cccd05e68642eec6a4891d85548ad87c04829c4ddd2c65c1  release/kernels/plog.ccvtrace
a0336b4157716f6bc63dc6e23f34a04c48b61946b383e26a9aa246a49603ff74  release/kernels/plog.log
16b55e1a7ecb24de50dfc324efc9bab38e2a10c4455436cd12558180cb100207  release/kernels/plog.oracle.jsonl
8e77f85174beb4c63f23ae2f424cedc109b680fd62b0c2ecf67170dbddbccb68  release/kernels/plog.sv-hosted.log
4daa98861b3dceaf223157dfd92555a45991b21bc87f1dbd1a18eaa8024dad61  release/kernels/pmovdiv.by_instr.json.gz
415e531d050afa76a75b06c6e6f3cb90a8df2230e0a3f8737cd27b03dfd91466  release/kernels/pmovdiv.by_unit.json.gz
36b4a5c649423e40defe64d2cc92da0116e4b08577f40a896bc3cf23c467da8b  release/kernels/pmovdiv.ccvtrace
b3e32eb3941afecf64354cf26720769e29907c00bd19f92e91160fe237ba716e  release/kernels/pmovdiv.log
ce496b9822eb17e0e0df743ba3185a7793f177e9a6f82f69e9704d50baba450b  release/kernels/pmovdiv.oracle.jsonl
b8320c2e5204bc28b477b522e8ebfd2cb3c8e2e0895773142316212c021a2df8  release/kernels/pmovdiv.sv-hosted.log
8fa17157e9ffe25375236018a5b11fb537c9c5dc08f7b45c277cdee84ea386ff  release/kernels/predkill.by_instr.json.gz
2f4b339ad875a87f41b35bb3e2e35f271b56f19ca9ca4af92299076833671254  release/kernels/predkill.by_unit.json.gz
b9b1bbbdd2932898fa90e306a3dcb449b5d9e260f33fe962600cd0f60f84386e  release/kernels/predkill.ccvtrace
febcaa1adebde7596bafc01fb02468abb2ff524ad77ab0a74d83d8709889a467  release/kernels/predkill.log
7ae2a885ffdb4067c67e535cb29586e3ab01b6695107775c12a76494e703751e  release/kernels/predkill.oracle.jsonl
1ec5e30810ecd9e7b39f1b6783cfafe0d10c8f1a529ee1322703bf45a3f55678  release/kernels/predkill.sv-hosted.log
5b9770dc85a0145313e408767ae59b488c9c679c7c8b0aa06366c1d062d7abd7  release/kernels/predlane.by_instr.json.gz
24c48a112f21efae1cd91720a0e4c684fe4a3c9349edbe17aab7bee3ae668c55  release/kernels/predlane.by_unit.json.gz
9dbe906a40c35d3494b58bdee0315a5c03bb1daa7073b3e775bc96329cf0b97c  release/kernels/predlane.ccvtrace
3dbfc779efa8fb5f5b6c64c8fa3324bab201f511e5bfb14457e100ad0eaafc4f  release/kernels/predlane.log
8b1aa202a6adeb206ac8a8de238ebd8af029e720ebacd0daf08ac16eb1e52e82  release/kernels/predlane.oracle.jsonl
66d4b01fa6642fc12cf606f40d498de4ef81bb51864e71c04b57363420119c89  release/kernels/predlane.sv-hosted.log
02ae8b568be082188217deae2e3d1350ed3221bd12e1d7a14de94453b72e57e6  release/kernels/predmerge.by_instr.json.gz
3da503ae99f9db4d19156b6c88ba398d4fca7253b851c24f88d4658dbc01b11e  release/kernels/predmerge.by_unit.json.gz
04c4ab1d5bf170d95d92fca5e80195c41f8a9ef199893734d4174346dc19b70e  release/kernels/predmerge.ccvtrace
8f73f7551df6a82b36e9f57f8ea527f0013f1b89cbebac1514f736fbd1f30f92  release/kernels/predmerge.log
a550c77ac6a5e2548a4651924c69dd02621f30e90258501780c6e9e5a506b6c2  release/kernels/predmerge.oracle.jsonl
6ad60555ec491de1e46b015c619a103533cfbec2ad0e6d30a1d9241cfe1efa84  release/kernels/predmerge.sv-hosted.log
6c9f3bc8a7aafafdae4d39e02a9fd0163ac62bd3e32790b1c34bc743d8c9d393  release/kernels/predspill.by_instr.json.gz
71c62413e86b408c6e0f473be9dd212fb55c34a8d82317191202e2d7d4ba3c06  release/kernels/predspill.by_unit.json.gz
6e79ea461722f8f240e40e2505f4288476ae338e7323283f0841ef511192cac4  release/kernels/predspill.ccvtrace
0141781d56e4a659b25323abb88a64c45bacfb4439b50356641a1bea319ebf0a  release/kernels/predspill.log
282ab9de66865a1b513e4e53f6c48f838b25191a8107ea454bc202c574e35bcc  release/kernels/predspill.oracle.jsonl
43d172a44e623267b3f78456fef6b0211013144a47b71b5fbed8b5d830326852  release/kernels/predspill.sv-hosted.log
4b3590c60d19d48907c623fb124e01b7e19cd1240ba2b411e1358610ce9b0239  release/kernels/predswap.by_instr.json.gz
d31be22738d44b2988a4884cc1263d92ba33164cf337884bda642f6f87bf084d  release/kernels/predswap.by_unit.json.gz
559160293eae4a3cbb923f1579df242ad43ccfb39bef6f5aec466fd4f8d3aac5  release/kernels/predswap.ccvtrace.gz
af25beff4fff19f59a239c59a94e90cba972ee1033aca9079b512af68243f51a  release/kernels/predswap.log
268973fbcf8c00c3a13c271d5d08306d16899b2d4152a1cbce50f53fbb669e42  release/kernels/predswap.oracle.jsonl
b308b7c892ab684d039c0bd8f9bbece8723694042cb955fac00a1ad983f9fad2  release/kernels/predswap.sv-hosted.log
6a78fd3afe373946a2a7ca1f058b701fc450ac73a9cde6862d640b2911cc8bb7  release/kernels/privwin.by_instr.json.gz
1de0d280b1d2d18ad76696cabc6f419b36ea7c4897f97e2f8ee345a7881db98f  release/kernels/privwin.by_unit.json.gz
58af502b1ac46b284bebe14940dceeae77a55b726796068e8aee6519cdc71e10  release/kernels/privwin.ccvtrace.gz
292566cbbb0075a6e5154b890aa8c8453629c2ec350effa0b2769b0594d3dca3  release/kernels/privwin.log
59cf1cd0f426d6d51359fe30956f329d533d217b412bb4c51ea024b7411c85a5  release/kernels/privwin.oracle.jsonl
c899dcc73927430e6169774882eb32d188adbbbb11eefcced0e7ce28bc91c927  release/kernels/privwin.sv-hosted.log
fa6049a2436f8ea6ce38fdee1ca8bec975e60a8f2a2eff2353b30a29800968b6  release/kernels/provswap.by_instr.json.gz
ddb912e24000278b8018d8a407c29b19522817a2ff70bfe387ffb71cb319d156  release/kernels/provswap.by_unit.json.gz
75d1db275e137a481ab477f7205e36bc26d75d029fcde00aa0f7fd75dc868b26  release/kernels/provswap.ccvtrace.gz
9877cfc6101f65a423ade3413d0d66963b90072ae4b40d3ebcc14f40dbcae886  release/kernels/provswap.log
2af252524de533d7e9cbdc2dc97d3dcd36007de62448703ce3e55fbbe9323da8  release/kernels/provswap.oracle.jsonl
2b05265c3ecde42b93f1b22f986e165a1c6af0b3ba33e0b4be2403b3547a4cb1  release/kernels/provswap.sv-hosted.log
7315f09a8c4d4d09b931fc53759deeac012373f7bb3d93116143106bd1c88ae1  release/kernels/retmiss.by_instr.json.gz
8dece36d524adebf66cfcd51ed54150ddf2ea216cb3c33b450046ba8aa9f407b  release/kernels/retmiss.by_unit.json.gz
bf8b2a1c911bf76ab40f7864f5da59265b866adde6fa22efeddb741fd418435b  release/kernels/retmiss.ccvtrace
f097540eac99d21b7cbb781c0da2d45e8c32da79bbdbe8e3fca9cf77b2a13656  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
e658fd2001e2410f07f565141e4ce813c29794cf3b0f214e358bd744bec73b6d  release/kernels/retmiss.sv-hosted.log
0d37abfb559055a8d8fc7523784f6a92a34ce5f8b8b6256c8b53a0b19a8d6bbc  release/kernels/roconst.by_instr.json
29f49596c712cd7eb7751e848acf290dcfbd88789dc994fa3c121cc287506c5b  release/kernels/roconst.by_unit.json
d1c2fe2db9b9596652e6443aa8c157a9e6b11f1dccaccc73c4503a33fc3429d4  release/kernels/roconst.ccvtrace
8d8ff3eb10eb5cd687d1bb2b61a962488212f117f675a3605ad478f560d36d23  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
59afe1b33fdd30a9808623a20f96d5df9928b8e22cc857f49a045f928e9d2ac9  release/kernels/roconst.sv-hosted.log
36c343638fadfce4058146a5aff5c1b1ae5925cb8fcb4c04f4f69a93a2784f83  release/kernels/rogated.by_instr.json
58011f8c74c67ef4328dfde89a1dbc759488f3688889eb1ac22e72f0f175ca90  release/kernels/rogated.by_unit.json.gz
7e00afdeab3069774b165ef2a7a0c8a5611ffa8e4dd79f748f3a71f40903d759  release/kernels/rogated.ccvtrace
d0d09ffdcc29d6fadb61eed15bffb4215c9f96b923767488a78f7b0fe1093e8b  release/kernels/rogated.log
365aec1aa6a3381a37b326531b56ee246af619ff97fb9647aec696ae5952f520  release/kernels/rogated.oracle.jsonl
d24401fb320c75b055817653dbcec95ffc968a5cc28c22b2a63d2fa0cf6f0f4f  release/kernels/rogated.sv-hosted.log
810ad10c5fada8fe6eda1d23c344861cab44b2e0fd4ad1a6d9bba480da598cb8  release/kernels/rokill.by_instr.json.gz
e241b888ba4b3aae7835a660d2f62f038aa19d5b044ef5f727041b9111cdf97b  release/kernels/rokill.by_unit.json.gz
ba0ee95962c53277801aa64e72507dfa66a4cca32b4dfc74b5fa11f6e03ea91f  release/kernels/rokill.ccvtrace
7d346c0a3580ad7bed25208d856d870f2c662adbd5bf7251ae594392bb9328b4  release/kernels/rokill.log
cd9755afb60af5956aef8b8bbbd89bcad40980c4c34dfc0e585a078b0e4c5a1e  release/kernels/rokill.oracle.jsonl
2e64cf84cd0fa8f1b87523f02604b521cff4c3b73dc578099d5985949bd55cee  release/kernels/rokill.sv-hosted.log
8ee474d9e6e300a3f02b0cb9561e4929d02640ff5642648e362c2394ece20234  release/kernels/rokilllane.by_instr.json.gz
4cb14f2b2113eb6ba7baf8ee56e40457dbed7a7ef2c5dc3a7eb138621bed6fd5  release/kernels/rokilllane.by_unit.json.gz
41dbb146953a1bb076122992e560f022e4e55866ec225b571e402345d8652492  release/kernels/rokilllane.ccvtrace.gz
560c12e59d110ed3c88e9d54c12056dadfe92bbcfd233fbc72b8945cd99daef2  release/kernels/rokilllane.log
0f5b123f2cb79edc6cb6d524df96b7e0255959042f6db9de061feb7255acbd9c  release/kernels/rokilllane.oracle.jsonl
d943287d829d6c6b4a9c23342e4df068c5a057f3761e9f7eb9e5275c2863f413  release/kernels/rokilllane.sv-hosted.log
2880c40602e30f89898b05c011fb1ebe0ad872fcb553db5746b8a6090b4c22a7  release/kernels/rolaunch.by_instr.json
0dc226be29bd68fea3aebb032b2cc02f576d057384e7d8f1bd87c96e6206600d  release/kernels/rolaunch.by_unit.json
c7478f661ed1e72dc6486a045f7c8e7af234dcae718eebae89783406ba4e2726  release/kernels/rolaunch.ccvtrace
48ede4487828cc4d3381f0b67255049b500b62b2f92ddd0124111b78f9d9c82b  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
1db9e6f7b14e93f717f7dd678b69df5d75217e5e6f83db9f8abc1e5e9c58d9ab  release/kernels/rolaunch.sv-hosted.log
0d37abfb559055a8d8fc7523784f6a92a34ce5f8b8b6256c8b53a0b19a8d6bbc  release/kernels/rolimit.by_instr.json
cb1d65c6485cf20b07da2f0b9bc599d1c6682d832efcb1017ea012c6e7a34bbf  release/kernels/rolimit.by_unit.json
ab79668866ec5f19354c93b900d1f50f221fe558838963d9efddae992e9dacf6  release/kernels/rolimit.ccvtrace
2f6f5b6d2e0c45cbcde613d6fbadf1a4476dd282f2b1a1f79276c7f0b5271360  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
ed62cd6df426552b43a63c10d153f4a165339dc1d456fad9c242400fe040e515  release/kernels/rolimit.sv-hosted.log
a767c55943c88b97e9f2288a106232dc1e87e7b4027d959c9e2c5aba996db34c  release/kernels/roload.by_instr.json.gz
27eb83d10c5012d90e5fa82a4c68cfb70ca8469f39195192640d5ae0c61b2e48  release/kernels/roload.by_unit.json.gz
9949c26730987d7289568d39a06a4989f70e1270f0b39253df07979968fcf873  release/kernels/roload.ccvtrace
d663a9fd758c9317926c73813895d66f3d76f684243b78096bfe4903fea24e0c  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
bfc6c1c0fe967fbf4b68e06f4e6c674cd64c82778677ff973e0802d65db0f546  release/kernels/roload.sv-hosted.log
a5cc2ad6ac4e00f7d7b59899a9a6fe6678aa812fbce5d1b92c921057af425e4b  release/kernels/rope.by_instr.json.gz
ab4934ce580424b684ccd813cd447e97859320509546f6e3bb8b4ac604921587  release/kernels/rope.by_unit.json.gz
aae20898d3d854c0e5f3e518745488e5f85ec7b68ab09a09f6e9a54797c12bc9  release/kernels/rope.ccvtrace.gz
427bc052147a738e4375b5ee021acc08bb45c0dec0736542f2476ea44fa8cd0e  release/kernels/rope.log
fd37117c0d7db52680f58175fb2d4ed757fed09b6313dce0df75e481381a74e4  release/kernels/rope.oracle.jsonl
3919338a8af99e2b85b74aaed53f6c1ff4907f6e180b897a91a3137abeb82aca  release/kernels/rope.sv-hosted.log
52fc6fe46c47c7d02cb2afb79d5e49c182c7cb4ea88795eacaca312e580b729c  release/kernels/ropediv.by_instr.json.gz
1abd76c77252efec9b187ac6ac336f4361366a888095b185efe8c802d1bdfe4a  release/kernels/ropediv.by_unit.json.gz
d760d1e8bbbb6fef7b6e8a8ae6fef62225432f6b262806b9a1d916e83703ba08  release/kernels/ropediv.ccvtrace.gz
783b3fcef46f12b251dac2ee74d6fd332b974460790658c6b9002b3e80e1ce06  release/kernels/ropediv.log
9e08555a01962947245e28a40ea066a625505370dad7945a4433a5ed893b9f03  release/kernels/ropediv.oracle.jsonl
cf8b1769616f0c407a258c8da612ffdfc03c6c285dd73b4bb2f3aeb6aec2a86e  release/kernels/ropediv.sv-hosted.log
0b643849109784d88f94cfa58e8e5763126ea0ef00a6ff0402b06a4cb0636c0f  release/kernels/sel.by_instr.json.gz
1e3d73161e2b5f8eedeefc12a195c4157bbe9ef2172372365bb2fb3f16d91cb9  release/kernels/sel.by_unit.json.gz
25461e02563222cf7e3038427513d156f1289c050ad9e393e58b686c6c6dccce  release/kernels/sel.ccvtrace
d6f6f6378c02ef50d2a937642ae7af1938b020753f79c8a788093dc8fff68642  release/kernels/sel.log
8d76bd14cc86b3e6fc5ff338e0a63e58014c961bd71bb08407792d5151d0e41a  release/kernels/sel.oracle.jsonl
8c67abb5e7d5d4399fef0d84e43fc84362105ff45070f7a389d738f416b9a13d  release/kernels/sel.sv-hosted.log
58aa9dff799323e23e92c1f093a2b256547d0234193c9e0a89145b5657600582  release/kernels/sized.by_instr.json.gz
5d6d2a8236f6ec0d8db375bcc025be762232566294f0dc6f80da345d81be0362  release/kernels/sized.by_unit.json.gz
e6f14b2d33557d609abd00fed3a3e424e7781f485cf2d0429048a0cc92bf42de  release/kernels/sized.ccvtrace
4203b2f34603d958cc82ecd4677d5ba079838545949facdc7459063bc3d53495  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
ca9b5dc82d203a6503619094cd80e012f0304421f230e4e4d4445ac7c274a28e  release/kernels/sized.sv-hosted.log
f2162015e9900f22bfd000ec9648d2f6c533c72eb28fe8cd633e55d83926bb4a  release/kernels/slotform.by_instr.json.gz
2719bbd4670eb6f12e00d4ab3d400daa681382102a9219ae2063b8841f40cb31  release/kernels/slotform.by_unit.json.gz
8c86ab380ed610f224958df6f704a08dce7be4602dfa5fdcdf3f7a5f18072266  release/kernels/slotform.ccvtrace
24ba8aca2f14e8400d3adb1eae026ba6c3e50d9da7e2f11ef0c0029d07c872e1  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
f74d74da3546d2fff0418aa9d7a41f8d72edee291a79b38f2e2582e1a0086cfc  release/kernels/slotform.sv-hosted.log
06f7d681f855237286508b4ba737fae0f034f2ff9db6af3cf371eac2ee727004  release/kernels/spinwait.by_instr.json.gz
18b3a911bf4de9a7dda18ded99d199db024f9663e5d9788533d3dca0c457eb93  release/kernels/spinwait.by_unit.json.gz
5e31319dbe1f7590127e46e93f8984269b332cc608f72e0fc4f304c42256cc01  release/kernels/spinwait.ccvtrace.gz
ceca79f725eb1cba476d79566e31be8c2e7da7273f674e46268d66649d841e01  release/kernels/spinwait.log
a4e8c1343631f7c450b509f3c79a6434e7d25fef5196b72f0d8289c9915b70cd  release/kernels/spinwait.oracle.jsonl
6372a3976859a785791bc1653226f31efae458b2862aad60cb5bbe643e73d175  release/kernels/spinwait.sv-hosted.log
c04a144b0ecb8daa4a67773062f16c06e414034697b045095afc7372aafb8e43  release/kernels/spmbank.by_instr.json.gz
1d7db3fc05b33bd8eb2c0a236673e81068aab4c583f475a0bfff7dad12bdc063  release/kernels/spmbank.by_unit.json.gz
a577e5b0d46ab9e985febbd87993ff5f1f58666c6072b5685992a5e3fe8653af  release/kernels/spmbank.ccvtrace
d49b3d2b7477ff82172f83fed49ed6bd7b25065b5700ab4713dd86e73f0aa467  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
366efb0826b2c416dd5153430693b08af49ad7bdf2c81462ac03ccd779e4c1d4  release/kernels/spmbank.sv-hosted.log
0f1152b1addbb3d400784f766994ded75e93fa396bc2345ae459747feac125d5  release/kernels/spmlast.by_instr.json.gz
76f6c3b2cfd9097d51e74e85d89940b477b94e876dc01a2272b8521f954682d2  release/kernels/spmlast.by_unit.json.gz
a8762727abe52f1a3d2795a311b3acb03dc40a28f602ab8cf3ed776d394f7b0d  release/kernels/spmlast.ccvtrace
7f7a01866cbb8f1f7c84954058a1b2b70989ebc31109b6a3c6d2d650bd6a05e2  release/kernels/spmlast.log
058bd26df96d7abac4295d031ab57caba454dd288a7dc17e70f3a95259914bff  release/kernels/spmlast.oracle.jsonl
e7d5dfc9d6276056ae05895a98f4d72290f440d70f346c5e2f9231954f3ffae6  release/kernels/spmlast.sv-hosted.log
0d4fe95dddd965286b9203832110dce91f8f6a18df03f4b754233031ef44ed8a  release/kernels/spmrmw.by_instr.json.gz
8a169008845de35b9eed47a5b81cf618039e87a17626a31034be8ddaaf0fb73d  release/kernels/spmrmw.by_unit.json.gz
5086d0efa1770945a5d664490ed42af1a0b68402df82e710b0dadc1f3b220881  release/kernels/spmrmw.ccvtrace
a8668141df75c098b1f48a8cef15a2b542b2ef8feaf809b7dc1557188eb50d1c  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
793ca315419ca252114e0c3d911cbab76ae521fc911e2c0cca46d52da25968d9  release/kernels/spmrmw.sv-hosted.log
ebf3eaf944d6ffbe4bd6def79fbbe36dbe093b20bc3a2978affcc4dcb3508624  release/kernels/srd.by_instr.json.gz
fc3ffab8d86c35afc93199198806a961ba3c409316a382d01707138f24f3a6de  release/kernels/srd.by_unit.json.gz
008289a7aae18d0a78562ac3c108943aca426fd3268e46cb51070aec1c3354d1  release/kernels/srd.ccvtrace
c72e273bf53c23b780fa4c77db5729b204bd3b0594deddbe77d1a018d922be61  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
241bf98e28acf385144c461e5b485e4d3225705288f64bcce73c5bff25d749f9  release/kernels/srd.sv-hosted.log
5c1eda0882a30424600d0f4de22cab6d2b876f1bb91bd6378f98719b7827d86f  release/kernels/stall.by_instr.json.gz
5e3a1e1d3f062b2278714ab2e74d414ed03a17bd13cef1ab1f61108dc0062961  release/kernels/stall.by_unit.json.gz
3c3a4a0d8f24db76437c2f0f18d470c03fabde2a7eadd0c8a2729d102a3d8301  release/kernels/stall.ccvtrace.gz
54d493e1c58f9f857d3599fa7e170be613f248e40c7fc87b3f2c23d40a96dc74  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
f98350981f074c7822e0ab55892cf83e794a4213bc2a2e7830415304fc752431  release/kernels/stall.sv-hosted.log
6448a46fc5a6c499f34273f5cd47d169f88f93d31fe2d6a99ee8041ad9727448  release/kernels/stream.by_instr.json.gz
27cca8669e7b718f32812602c6d0aa232abd8aef3db6251af48590bcb8c07257  release/kernels/stream.by_unit.json.gz
9e6d76186f5106329d7b56cbbc456a3640bf37bd66db316f9dfb7af4a7c227df  release/kernels/stream.ccvtrace.gz
d69a464cf93061de8669758192922e105c4a159b2430fd3b97b50aeb4b98afec  release/kernels/stream.log
31af2c4e900cc0df12c369f823ae480de720af6db472cfb287b2a361813e73b0  release/kernels/stream.oracle.jsonl
2a0a3926649f4721d85de940442293cb2c858cf0af3a2635a76657d2569c5cd8  release/kernels/stream.sv-hosted.log
69b43fed5794ca173692f0797a271b2f3f1734009b46da09fcc7da5b05e251c2  release/kernels/swap.by_instr.json.gz
e05f43651284c58ccc6ca1b6e7e2a0acba6761303709f9ec77001898b8504003  release/kernels/swap.by_unit.json.gz
17bee34402beac9301de62b97132b1f312e8b05d3423317308c9f2422f760554  release/kernels/swap.ccvtrace.gz
01b5638b1ca27d6a62343b6b42f9ec71d3905b891810b7c939c7604a39dba6a8  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
7fd29d0a19ba502b159085ce0d3df1d857f30837cfdb110a21606c60cc8df828  release/kernels/swap.sv-hosted.log
ffc6c0d38bb8e4c46fa4de1ac952e1daf0f0dd45ba8f6e03cf0ddde88451567e  release/kernels/transp4.by_instr.json.gz
aad2ce996bd8f5baae0496de2e15e0f235af77bcf1e72f25359939a5e68132e3  release/kernels/transp4.by_unit.json.gz
d0b565346064a772ee590da4bdf0ac67a8d34b6bc1bc0b6cb6fc7a9363d124dd  release/kernels/transp4.ccvtrace.gz
8033e03b5062e9294904dd5da9ee009291e20bb0b29ed5f8cb989b850ef8b387  release/kernels/transp4.log
58caf35f540e60980ffbaf3aff4d563a22d5ac1996bb9e1e1c3ed31b2182e4e2  release/kernels/transp4.oracle.jsonl
46fa4f782b5bd41f94a38e3f76f07abb370c3b213f89d6a9895111a8ebe94b93  release/kernels/transp4.sv-hosted.log
5c9af31202e9e38f0756b080a682366f77e87a056acd1c9dc54b6dbfd88348df  release/kernels/unal.by_instr.json.gz
aa08afb0ec59f2929ca74169a1ef9c0b7d0b54b8b26958e64b6e9f72ab8f1039  release/kernels/unal.by_unit.json.gz
cc44e6a0430a788e13d54f490e17c06b7e4cf1464fed4a0a44a2e677055cc534  release/kernels/unal.ccvtrace
f4871f40d04a6a3cc0863f71676c88fcfe7f42989be050511d9b88d3bb4d8c43  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
9b097b018477f5b958e7c21d2694e47e1094661c9761d49d56ffbfb9abb79280  release/kernels/unal.sv-hosted.log
e508ce449c8f6d416995f0e1fc2a2fad3838bebefcedd4633fb9d18f5a482083  release/kernels/vadd.by_instr.json.gz
3c2151442b303bd3ca16364044b72c7a310aa69de5a67b3d5de5647ed0e91532  release/kernels/vadd.by_unit.json.gz
c0da07b18ba4f2c370edfbd6a92f4d3af98b6f1e17c3201586ac3dd3850e917b  release/kernels/vadd.ccvtrace
04d4399663eac52f97b62bd0e4d07b7c8e873101f209c6d0cc6271345a6c2e28  release/kernels/vadd.log
b67b9b431fe032c9ed092afec7d67e4d86efb96acde6774d34c417b6afbf5cb0  release/kernels/vadd.oracle.jsonl
f1a2b52000e724bbc4540045c386dc98cdeedfe967e425ac92bfcc80e0973a9d  release/kernels/vadd.sv-hosted.log
bf58dc8c33d7098ae3c0f1436fff8dec9515ddb3a4fe42445107116c06a9ae56  release/kernels/vadd4.by_instr.json.gz
98e01cfe66914a67bb6e54cc52c614cc4a854da75c8793b0b70950b180b0b15a  release/kernels/vadd4.by_unit.json.gz
70bd51fedc7c77809a89ea033f5d39852dd625c14debb56cd42a7746c48d662c  release/kernels/vadd4.ccvtrace.gz
95392739437debeab837759dd9ae601e3d70766d3678518bef0a7bbeb2f8b08d  release/kernels/vadd4.log
73cdf830d3be4018e9d8c7312116a23ceca29bc2927a45d2ce7a7a84f924c021  release/kernels/vadd4.oracle.jsonl
1ea841cd9b2f0d1643c5e3e2f3f5ce5aaffd2f321a6a997bfc00764ac1ded36e  release/kernels/vadd4.sv-hosted.log
9fe1f82afcb431aa0523e90a77df205899e1b9a3054cc9123414e14785cf5334  release/kernels/vadd6.by_instr.json.gz
88a9c6e7cd4954ced1a63af7a531a962440a21832dbdf9e9f046fef8d3f16af2  release/kernels/vadd6.by_unit.json.gz
e4dc49c3a48ef52ba1281c98b2075bce8779eb88debb1639e83ef14fb04771fb  release/kernels/vadd6.ccvtrace.gz
6ac2e3e943d52c06e3b26d4ee2035de3d2fc9b6545658f3d21952cf0b312803f  release/kernels/vadd6.log
64e7c524d291900dc9d184ffbd28250dea9d7bea0b08879d2da5afd08d8a4a8c  release/kernels/vadd6.oracle.jsonl
ee8414f23bd0ab90e3db3c07f7c222c8ba3a2b819c906e7936b9c0ee56b2bce1  release/kernels/vadd6.sv-hosted.log
5d2a35eadb853236a654a746dd20c84d65c30b37d61af75aec93c48326ee00d6  release/kernels/vaddslow.by_instr.json.gz
95b6b4289cca118c351c7f00191f659a9423f2e5fb7cb9cd13446ba6774056a6  release/kernels/vaddslow.by_unit.json.gz
1d2a5f6494798b4f32220b3e5a2e2501138738fbf42a9d72c497bf239bd61d4f  release/kernels/vaddslow.ccvtrace
186ce7892d2b2bfa1e1ab0fd43ee5fa1881f3445e0d1f13311438e8d8fd2eae0  release/kernels/vaddslow.log
b2f1c0dd58ee467148527b435eeb60f7f4608395d76a594b56c0c4170fb39b47  release/kernels/vaddslow.oracle.jsonl
62da6b0d82ec92dd8f29e3dc594f2131ea609b64302e7508f674476853444f20  release/kernels/vaddslow.sv-hosted.log
5aae271210d107cd1c5ad6c3c4b6349f476994339f12480c1b030ede1e7958da  release/kernels/wait.by_instr.json.gz
0406581b61e3ff92a1092c172b0b5bce038b2d0ce15793f49c729eb42fde987e  release/kernels/wait.by_unit.json.gz
04a7829150db99bcfb9ef48c21ea2b6aeea3453376643946602219ced083a83a  release/kernels/wait.ccvtrace
0cb7f3619af52254cd0931cce4d827ccb70762431c427b5ca7043974372f02d6  release/kernels/wait.log
3fb4eb45b20459da49a7b61badd9736ad5c948a186faa6a4413e33b9b3c781d5  release/kernels/wait.oracle.jsonl
f67f540778897f2a774bda672505fdd4e4e4c5d33c05a62230261b2fae2ed312  release/kernels/wait.sv-hosted.log
32154513b04cbf56963a4b57ea6e7e5fd1df830569e8297d73ccceaea923bdd3  release/kernels/waypred.by_instr.json.gz
61b2aa28d27a93e58373f5e0d6f4c607684e896acd81fe5342e37e907e9a0683  release/kernels/waypred.by_unit.json.gz
a79073dee7700bf43d325f1f0727b93f8613debc5cdfb5b112c4b2d082810be7  release/kernels/waypred.ccvtrace
9f565d8fa5ab443faf44cf1855a14840c104d5a943fc661364276bc6eec28382  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
2b2b7b9b834f0dbe9a2f16b8e42a451899f00c34060e092245a64207fd3d40f9  release/kernels/waypred.sv-hosted.log
41f23d1451d9708ede68af0847c05005b60a4efd0f7cecc8ff10b84917c4c1d5  release/verify.log
8e9fe337d148c87988221bc367f18c87982f18a3aec8018ce33a2694cbcea9e4  release/wiring.txt
```
