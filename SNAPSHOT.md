# Snapshot snapshot-2026-12-01-bf2a777

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ti-rau1` at `bf2a77765a9b171a322ad675800d93390eb4f7ff`, and this branch is rebuilt from source by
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
| Source | `ti-rau1` @ `bf2a77765a9b171a322ad675800d93390eb4f7ff` |
| Built | 2026-12-01 (UTC) |
| Gate | `tools/verify.sh`: PASS |
| Compiler snapshot | custom-cuda-complier `release` @ `6536de5f5d05ad97251228529564839c19c15a30` (source `73adccc2c849f1b84098815f3e260eb6df5dc247`) |
| Verilator | Verilator 5.052 2026-09-05 rev v5.052 |
| Icarus | Icarus Verilog version 12.0 (stable) () |
| Yosys | Yosys 0.33 (git sha1 2584903a060) |

## Kernels

| Kernel | Result |
|---|---|
| `addrhigh` | `name=addrhigh finished=1 cycles=97 from_fetch=52 retired=5 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=26/67 violations=0` |
| `addrlimit` | `name=addrlimit finished=1 cycles=107 from_fetch=62 retired=5 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=28/67 violations=0` |
| `addrneg` | `name=addrneg finished=1 cycles=95 from_fetch=50 retired=1 issue_groups=2 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=23/67 violations=0` |
| `atom` | `name=atom finished=1 cycles=8746 from_fetch=8701 retired=29 issue_groups=29 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=33/67 violations=0` |
| `atomf` | `name=atomf finished=1 cycles=4654 from_fetch=4609 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=35/67 violations=0` |
| `borrow` | `name=borrow finished=1 cycles=113 from_fetch=68 retired=7 issue_groups=7 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=21/67 violations=0` |
| `brs` | `name=brs finished=1 cycles=113 from_fetch=68 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=23/67 violations=0` |
| `byp` | `name=byp finished=1 cycles=143 from_fetch=98 retired=14 issue_groups=14 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/67 violations=0` |
| `callret` | `name=callret finished=1 cycles=290 from_fetch=245 retired=40 issue_groups=40 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/67 violations=0` |
| `cas` | `name=cas finished=1 cycles=6986 from_fetch=6941 retired=56 issue_groups=56 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=33/67 violations=0` |
| `chains` | `name=chains finished=1 cycles=110 from_fetch=65 retired=29 issue_groups=29 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=21/67 violations=0` |
| `coll` | `name=coll finished=1 cycles=92 from_fetch=47 retired=24 issue_groups=24 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=21/67 violations=0` |
| `div` | `name=div finished=1 cycles=992 from_fetch=947 retired=144 issue_groups=144 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=23/67 violations=0` |
| `divchw` | `name=divchw finished=1 cycles=125 from_fetch=80 retired=5 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=22/67 violations=0` |
| `divtail` | `name=divtail finished=1 cycles=656 from_fetch=611 retired=96 issue_groups=96 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=23/67 violations=0` |
| `divtail2` | `name=divtail2 finished=1 cycles=1531 from_fetch=1486 retired=366 issue_groups=366 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=23/67 violations=0` |
| `fence` | `name=fence finished=1 cycles=97 from_fetch=52 retired=7 issue_groups=7 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/67 violations=0` |
| `gather` | `name=gather finished=1 cycles=296 from_fetch=251 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=33/67 violations=0` |
| `hit` | `name=hit finished=1 cycles=253 from_fetch=208 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/67 violations=0` |
| `lanectx` | `name=lanectx finished=1 cycles=84 from_fetch=39 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=30/67 violations=0` |
| `lanectx2` | `name=lanectx2 finished=1 cycles=84 from_fetch=39 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=30/67 violations=0` |
| `late` | `name=late finished=1 cycles=203 from_fetch=158 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/67 violations=0` |
| `ldpar` | `name=ldpar finished=1 cycles=188 from_fetch=143 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/67 violations=0` |
| `lnorm1` | `name=lnorm1 finished=1 cycles=2583 from_fetch=2538 retired=526 issue_groups=526 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/67 violations=0` |
| `localsp` | `name=localsp finished=1 cycles=233 from_fetch=188 retired=40 issue_groups=40 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/67 violations=0` |
| `loop` | `name=loop finished=1 cycles=2856 from_fetch=2811 retired=407 issue_groups=407 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=23/67 violations=0` |
| `merge` | `name=merge finished=1 cycles=85 from_fetch=40 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=21/67 violations=0` |
| `missrun` | `name=missrun finished=1 cycles=146 from_fetch=101 retired=28 issue_groups=28 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/67 violations=0` |
| `mload` | `name=mload finished=1 cycles=136 from_fetch=91 retired=11 issue_groups=11 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/67 violations=0` |
| `mlp` | `name=mlp finished=1 cycles=151 from_fetch=106 retired=21 issue_groups=21 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/67 violations=0` |
| `mwmiss` | `name=mwmiss finished=1 cycles=155 from_fetch=110 retired=88 issue_groups=88 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/67 violations=0` |
| `narrowadd` | `name=narrowadd finished=1 cycles=261 from_fetch=216 retired=21 issue_groups=21 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=33/67 violations=0` |
| `pgcross` | `name=pgcross finished=1 cycles=196 from_fetch=151 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/67 violations=0` |
| `pguard` | `name=pguard finished=1 cycles=101 from_fetch=56 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=30/67 violations=0` |
| `plog` | `name=plog finished=1 cycles=85 from_fetch=40 retired=11 issue_groups=11 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=21/67 violations=0` |
| `pmovdiv` | `name=pmovdiv finished=1 cycles=118 from_fetch=73 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=22/67 violations=0` |
| `predlane` | `name=predlane finished=1 cycles=942 from_fetch=897 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/67 violations=0` |
| `predmerge` | `name=predmerge finished=1 cycles=954 from_fetch=909 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/67 violations=0` |
| `predspill` | `name=predspill finished=1 cycles=982 from_fetch=937 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/67 violations=0` |
| `predswap` | `name=predswap finished=1 cycles=1200 from_fetch=1155 retired=46 issue_groups=46 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/67 violations=0` |
| `privwin` | `name=privwin finished=1 cycles=203 from_fetch=158 retired=52 issue_groups=52 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=35/67 violations=0` |
| `provswap` | `name=provswap finished=1 cycles=2034 from_fetch=1989 retired=978 issue_groups=978 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=47/67 violations=0` |
| `retmiss` | `name=retmiss finished=1 cycles=218 from_fetch=173 retired=19 issue_groups=19 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/67 violations=0` |
| `roconst` | `name=roconst finished=1 cycles=90 from_fetch=45 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=26/67 violations=0` |
| `rogated` | `name=rogated finished=1 cycles=110 from_fetch=65 retired=7 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=26/67 violations=0` |
| `rokill` | `name=rokill finished=1 cycles=120 from_fetch=75 retired=41 issue_groups=4536 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/67 violations=0` |
| `rokilllane` | `name=rokilllane finished=1 cycles=1228 from_fetch=1183 retired=924 issue_groups=10674 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/67 violations=0` |
| `rolaunch` | `name=rolaunch finished=1 cycles=88 from_fetch=43 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=24/67 violations=0` |
| `rolimit` | `name=rolimit finished=1 cycles=90 from_fetch=45 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=26/67 violations=0` |
| `roload` | `name=roload finished=1 cycles=129 from_fetch=84 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/67 violations=0` |
| `rope` | `name=rope finished=1 cycles=747 from_fetch=702 retired=354 issue_groups=354 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=35/67 violations=0` |
| `ropediv` | `name=ropediv finished=1 cycles=1062 from_fetch=1017 retired=203 issue_groups=203 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=35/67 violations=0` |
| `sel` | `name=sel finished=1 cycles=91 from_fetch=46 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=30/67 violations=0` |
| `sized` | `name=sized finished=1 cycles=1001 from_fetch=956 retired=25 issue_groups=25 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=33/67 violations=0` |
| `slotform` | `name=slotform finished=1 cycles=431 from_fetch=386 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=33/67 violations=0` |
| `spinwait` | `name=spinwait finished=1 cycles=2062 from_fetch=2017 retired=211 issue_groups=211 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=35/67 violations=0` |
| `spmbank` | `name=spmbank finished=1 cycles=200 from_fetch=155 retired=13 issue_groups=13 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=28/67 violations=0` |
| `spmrmw` | `name=spmrmw finished=1 cycles=170 from_fetch=125 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=35/67 violations=0` |
| `srd` | `name=srd finished=1 cycles=84 from_fetch=39 retired=6 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=30/67 violations=0` |
| `stall` | `name=stall finished=1 cycles=581 from_fetch=536 retired=116 issue_groups=116 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/67 violations=0` |
| `stream` | `name=stream finished=1 cycles=2893 from_fetch=2848 retired=1776 issue_groups=1776 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/67 violations=0` |
| `swap` | `name=swap finished=1 cycles=648 from_fetch=603 retired=174 issue_groups=174 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=46/67 violations=0` |
| `transp4` | `name=transp4 finished=1 cycles=1248 from_fetch=1203 retired=976 issue_groups=976 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/67 violations=0` |
| `unal` | `name=unal finished=1 cycles=174 from_fetch=129 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=33/67 violations=0` |
| `vadd` | `name=vadd finished=1 cycles=197 from_fetch=152 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/67 violations=0` |
| `vadd4` | `name=vadd4 finished=1 cycles=214 from_fetch=169 retired=68 issue_groups=68 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/67 violations=0` |
| `vadd6` | `name=vadd6 finished=1 cycles=319 from_fetch=274 retired=102 issue_groups=102 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/67 violations=0` |
| `vaddslow` | `name=vaddslow finished=1 cycles=572 from_fetch=527 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/67 violations=0` |
| `waypred` | `name=waypred finished=1 cycles=255 from_fetch=210 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/67 violations=0` |

## Manifest of release/

```
449a1597e14c05867661e56b62b9fc73262619efa152ec55c98a485ea6c9fa95  release/kernels/addrhigh.by_instr.json.gz
3cd0c81615fc5cb4f631c1d09bff98d32b2da008f978ab1193bb103f50688454  release/kernels/addrhigh.by_unit.json.gz
5cafb46b5b3b3482d0f96125f2a48ae243cc0b6b699db502d4a606cbf5848e0e  release/kernels/addrhigh.ccvtrace
0f1d213b7876cf8c9e245dfe454a3137248615ace28065e5a7a97f1090a848cc  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
e459e8d5108224c86c7c21b454ff42d86a42c2348e6ad6c989cfa4d3564f4afc  release/kernels/addrhigh.sv-hosted.log
8fca7aac89b1308ba52ee4f15c2f7400bdb42edd7f1527dbfee4c304375865ca  release/kernels/addrlimit.by_instr.json
9f5ad34275817944a11f00cbe31b02834ffdf2cbf253cb4fa4f5eb20a7ed03e9  release/kernels/addrlimit.by_unit.json
6ef4a9f0b1261406ae0c7aab0edf34a49b26b713f5a6d0675de684d9bb203243  release/kernels/addrlimit.ccvtrace
514626dfadc48296fe23b7a05e5e4c1849f258b5de6d99aabc17e7acfdbec0b7  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
22d2be4fb1773092edbc6f4663aea751662aebbf8d829cfabdc11ce4676471d8  release/kernels/addrlimit.sv-hosted.log
62be9adab302491fbec56a1cff858962ed719b0c6e41b359ccb4811a7b60b0f5  release/kernels/addrneg.by_instr.json
94196a161d443e57207f775a13fb5beede5b8729559863034df440f69ad6ad0e  release/kernels/addrneg.by_unit.json
41327bd53c5eff5adaf57d1312bf7d721e066214b6e3f1b38fa4616b69565b4d  release/kernels/addrneg.ccvtrace
782dc37dc9d6e3324f4494f7b617a7d250111b8689cac6a834b5f3dca812055d  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
6138532fff2ab0cd8455b428309c77ab6000c38202e1219de180d37bf51ed62a  release/kernels/addrneg.sv-hosted.log
b88dd9dbdd75c1dbeaba3043971640b6adddf769e6d13e13fcdc63b363c07ef6  release/kernels/atom.by_instr.json.gz
8116e5717e51c16cef3aad4e06ffe132dab68e9bb8635d301e00c1c362a4e787  release/kernels/atom.by_unit.json.gz
32cc326ac84acf792f67e6f4819a0b388af4083021bda1a29cdd2013f94cc902  release/kernels/atom.ccvtrace.gz
dd46982bd49922c4ab1b5430203fb808a26f2b88f65d37a0c55e102a4af3bd7d  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
6703561b64c3c79755cd8d4b7c701208c78ec945050c563e723319f16c071faf  release/kernels/atom.sv-hosted.log
c908509978b6e44af2d554b686d09cdf06871b2a37d5a1044e2d9a20cbf0d1eb  release/kernels/atomf.by_instr.json.gz
d1126a9aa99614c2e4511955bd8a9bfba4dcebc33705be2c468e29533bf99f89  release/kernels/atomf.by_unit.json.gz
1a0c7d8f39a0f26171239bee32c70e48cc0ff80eeda6e090876c8a3b9d20a3fb  release/kernels/atomf.ccvtrace.gz
3c6e9dda5ece4b004081f25dfefa301b175fc1c0c2f64a8cbf0af62fd2646fd6  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
1464209d993037452b4708ebfe1b93f91331f9d55476f4c327b1401bee49582f  release/kernels/atomf.sv-hosted.log
e0f95586a17a4a0de61598be6b23c6b58e7cfe99a836a17b3376a3a2a689f985  release/kernels/borrow.by_instr.json.gz
4cae4be4a881cac6d6fedd99c6151c3275633f347c17acf9cb2a3145827f000f  release/kernels/borrow.by_unit.json.gz
47402ff8df9eb7c929a0816f9f3ed57b4915c903966ab0b362abe168ac8e2e51  release/kernels/borrow.ccvtrace
d0455b487c6229a2f01035c8739b660d55f231b2779b330616ffbd8e36827932  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
a9a0565ab1a7a2baecc5cab16687f337facb892def9a0a806d2f021bc739b34a  release/kernels/borrow.sv-hosted.log
dd81fa5363e7a70bae7c57d5a21dfba04808e4ef82421d95200f82d2a873553a  release/kernels/brs.by_instr.json.gz
5f8ffb3de0f24183b7c24fe80d264c8f0f6336a00a557b0e654b54277e49fabb  release/kernels/brs.by_unit.json.gz
22c774c5371c8c917b7776acfb6db8315862d294b9f1d9c4818315a72408c67e  release/kernels/brs.ccvtrace
92df1d1739d58524101f53723b740efbfce78cb2aa3eb79f15639bb3e88edce0  release/kernels/brs.log
e3c1cb3379580cf1aae44e8ddc8e846ef6fd661a573cfe0a8d4444b18a14dc56  release/kernels/brs.oracle.jsonl
6e9995f9573f4fc280c7740fbe64d6ede60808a2763fbe6b822b32c6cc0c53b7  release/kernels/brs.sv-hosted.log
d98423502bc01e83c4c402272defcadfe93b3744035c5daf1a72ff4e52f7e942  release/kernels/byp.by_instr.json.gz
e2fe911796a42379885566d791f4b9e5f3b68f325d9c256910dbbe3528da79ee  release/kernels/byp.by_unit.json.gz
cb310798e82645f461116e06b02db2760ea92713aefff18394e128647a34f3f9  release/kernels/byp.ccvtrace
062b2b49e0f2582fb37e25fc2a3e11cd3804478f7b9e7fc8e2ea1d752a560502  release/kernels/byp.log
5a03dfa4f3603fef49f1e3639e74e34152ca3ca5ef8e41eb959f8323040fa2d5  release/kernels/byp.oracle.jsonl
4ca29a369aa27a8c810c29003837ced150266b0964e7ac0213deb24d3b344b7d  release/kernels/byp.sv-hosted.log
a3f0e0805868749f1c0989c940a6f4ff0d7f22363aad93fb28fdc770def4c623  release/kernels/callret.by_instr.json.gz
3a576cbd383ba2f3574ad4424f933444b7bb0d872ee405cb4aec98a2220539c3  release/kernels/callret.by_unit.json.gz
2c097df095c9246c3f368654839bd60d8d6bb9a9492a401bfd9289f933ed649c  release/kernels/callret.ccvtrace
8f15c4c969824b48eb6066d73c623a313bc9d78b275911c36fc7a7b86e8818ab  release/kernels/callret.log
9b1d1b50b527f732362f837250aa2f26dabf3e76e16a4794856ebd8f105635b8  release/kernels/callret.oracle.jsonl
c61d9df716eb07917e202195abc523173f958c641635e96f8740a242e624de81  release/kernels/callret.sv-hosted.log
f8017a34e30aee5e2d87c5b43b1ca9b9d33d49d0e95f04105c939affb52cf8bc  release/kernels/cas.by_instr.json.gz
717a8263f4be4c224e0fd920dcd5baacf2732318cdf9ae29f41e2229d42daa1b  release/kernels/cas.by_unit.json.gz
045ab560c6c6ec50f6d8d8b5941ae10c53939b2bbd0e0662248ede9aa35a8c53  release/kernels/cas.ccvtrace.gz
8b9f557ded0a0940596aff4fb06a6a5d8436adbd0dce0cc2c493354f7f69d1a9  release/kernels/cas.log
0ab31a9443336fe5d08e1a5fa5fcba3bc279b19022f7c5007908d39d8ef39536  release/kernels/cas.oracle.jsonl
26a72798b032890545c70d1f6de0aba5c671e14e5b10bb88a4c4686fe1723957  release/kernels/cas.sv-hosted.log
1753c02e253e4d69a6a00d9e0c81afbd170fc14cb47bea1a1117da56dce70086  release/kernels/chains.by_instr.json.gz
6f8efe5b2d53c0b7c1ef79e2137e5b118e922981c8350ac1f4074c95c2efc98e  release/kernels/chains.by_unit.json.gz
d7001a54b999321b3679a9d56534c81072abb1536d86addf8a8864d1927afa79  release/kernels/chains.ccvtrace
1671d5c9611a0f333b8f63a55494a45250ab1d67f0ef0ddf41162c203351c308  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
9e13644b71990bbab6c1cb513112f6a66a8b14b3f2c61ec4cf6f790c9ad4e102  release/kernels/chains.sv-hosted.log
f10828294fe29cb82ef745411ba6ab963a2503e284e466ed7a3d98cfd58015bf  release/kernels/coll.by_instr.json.gz
0c98f25de00904eeb75704a7150646277d819b854a74afa329f525c8dd060924  release/kernels/coll.by_unit.json.gz
85528ffb2cd1b7b32d71ca715f7146cec1b6e32fc9a8d0682a8e58a6def9c631  release/kernels/coll.ccvtrace
2b50439b1a8b1bf8be8b7f7a7cdebe0418e7745330275d632f96b0fb956d004d  release/kernels/coll.log
dd718d23c88df5dc7d92b055d8542865aa0e029118486af127312a8a578cfcbc  release/kernels/coll.oracle.jsonl
f3c847f28e2afc1e5db9ec6cb5f2394453a42d3346367dfa77381662e3794f43  release/kernels/coll.sv-hosted.log
9025d8e6b5204f0fe21bd0b8b131bf7022be32cda6b37349f6840fdc79052835  release/kernels/div.by_instr.json.gz
f7f6e5f18edc7a23aee84a67fe0efb6531b6d5bf218b4f40682aee6563b12d20  release/kernels/div.by_unit.json.gz
a66b3d2fdefd740dd01b89acc3412a74f6a2673c7f35d3d2e27042c7d910fc5b  release/kernels/div.ccvtrace.gz
45afb5db6e51df440cf5075af5d50e5a62c631dfb0937d8d181e8b8f407ad611  release/kernels/div.log
71a567b85cf85622631490187563de9a5661099c78a590adff4ed0a0c3d24c16  release/kernels/div.oracle.jsonl
7c6d400ebaa87721496b7438ba683336de6dca4d4772d8dd0fa5e380392be680  release/kernels/div.sv-hosted.log
4ad03269c39ed0a4a40104e671ef6dafb06e69fed1053d731dc8c64b1d7e4f8d  release/kernels/divchw.by_instr.json.gz
e4cfe7ad54eb41f0a59968e2cd5cd14d50739822ebb40b360c6136e5ce2841df  release/kernels/divchw.by_unit.json.gz
45ce438b3f34939f64b1db78c49474944b3d27f1ed91051524ccfa9014d16db2  release/kernels/divchw.ccvtrace
c0ed7d5878e0caf0f7f5a30d4c024a0b6699b4b299eee39ea6ea22804dec8730  release/kernels/divchw.log
58a541797f7a2df0a1c7528ae6a3edec212db90c7d3eb20656806f38b5c10b3d  release/kernels/divchw.oracle.jsonl
378584acfb7c666fead7a592a99e01d35660eb1fb0937bffd08da34c79cad94a  release/kernels/divchw.sv-hosted.log
613108014adf7a465409aeb97efa31000fa2563b1be9fbbbb0553bff9cb650bf  release/kernels/divtail.by_instr.json.gz
fe696bf3db85836a1ce7a4c6c4ae6c462e0f602f5579e9edccb44e79130f93dd  release/kernels/divtail.by_unit.json.gz
39b1cdb107e4be04bdd7ffbbe243ddcc9f980134ab51c112421056b48d4ce786  release/kernels/divtail.ccvtrace.gz
d5d90640d945c5c650d25c62d86061b81709e844a137edb5c84bff31d306f444  release/kernels/divtail.log
75f11a75c9b3b336e446140af4579f05b46c363a76b7aab3ec88154a07ba097d  release/kernels/divtail.oracle.jsonl
5fbc3f872fefad2fccbcf421a6ea1eb63496da844a187014d225979b7798695f  release/kernels/divtail.sv-hosted.log
eea307f154e8379b902476eaeaa86d2f4cdf59b9c7cd5dc6fa67350407c3197c  release/kernels/divtail2.by_instr.json.gz
8dbd2a6eef66804494cacf6b10d8718d806b24323df40ee0f70778c6b24c8a09  release/kernels/divtail2.by_unit.json.gz
b26bdf637812693585325e61ff2350df7d384ca760ee5a6d648c92c5a57b46f9  release/kernels/divtail2.ccvtrace.gz
b0cefe379af1cecaa6219e0bbaac4e4dc01c7ce8567404288c5b32d6ba0ad2cb  release/kernels/divtail2.log
b2db6b05eb6cf4a0a7677e31d0c6c2952d5cab49d353f0bb1883fe0b2a20ed14  release/kernels/divtail2.oracle.jsonl
9a84932862addb8c9ed2065c67c8979de7d8339cb7991ab1a1607c28bbcf16fe  release/kernels/divtail2.sv-hosted.log
a13875d80cd8b03a12d4b05d0947055f5a773996ce4d30588734bdf3f3afb632  release/kernels/fence.by_instr.json
b32e837d3977798bb38900e47fe8fab6f7e895d08f24cec23d10764643da7301  release/kernels/fence.by_unit.json.gz
adaf8b2b4ff3233508516de929a573b2cf008be8207b09fc49f5f965d97caa06  release/kernels/fence.ccvtrace
9e86680579c10555ff63860a84380183fc5edba52f2d71b5ccc8dbc3d7fefef6  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
f510a7164252c001fe557604e4f4438e9dbcf0a9967a331d6531c09b0e2ada82  release/kernels/fence.sv-hosted.log
eaa549ef3533a18822aff0088d63e7baf26667ddbc7d51939d31e6fb54fdd932  release/kernels/gather.by_instr.json.gz
766f74ec7fb8f22e0672da8d4084f526ccc4b0dcab81a586e6418424c382fa4f  release/kernels/gather.by_unit.json.gz
f9dd49711121200ccaf97e98d430b35d1e12368b8eaff62777b34c6827047a40  release/kernels/gather.ccvtrace
efd1ce9d6ec559584aacd28e46bec65a7ff3bd182caef8dcec2023ad8096a457  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
536482341a13483c63e42a02327c7b8300bfe82991eaee01402be4910edf2262  release/kernels/gather.sv-hosted.log
28007b31a3917bf8764d8d8876ddfb6bcb867ae271824a0bbfa8e78658d6cef7  release/kernels/hit.by_instr.json.gz
e36449a81fb0c5de90c09567713d08a597356044c6ebddd0d9d0cc59314222d1  release/kernels/hit.by_unit.json.gz
76a2be660da92693ddce66e06f077289e44938ef8900cde143ec3ac040450e36  release/kernels/hit.ccvtrace
c98a4984d885ad792e4e3833de810c200320c68775191b128ea1b9af5af624a3  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
a8684d933c93a44a2fced0638bca32f54abd9177bf5f8263618c128ac57cc486  release/kernels/hit.sv-hosted.log
c05c874cdd87ae83a11bdb59b9c3c57b577cd97de3693514d11cedaf5ee2a071  release/kernels/lanectx.by_instr.json.gz
1119fb79b58a989a5e62805de92b26d03a73a45fb2674a6db874007406b9c800  release/kernels/lanectx.by_unit.json.gz
c823ae678fc44c6f3808ad0a236f22059b784df2ecfbd2e1fe5d808f66324500  release/kernels/lanectx.ccvtrace
407633b0737cd5d09daa6e3a4e41f02398c3cd698ebababa914c5ce78bfe48bd  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
9838a6c2b53a8075f1a9b65531fc139ca8ee78d2862e8011f0a1767c85736287  release/kernels/lanectx.sv-hosted.log
c68d10b8b6bd0009ae1020dfcbdd06669b0f8840e7b5bdfd506b25c85d67b893  release/kernels/lanectx2.by_instr.json.gz
f02dfa4bf18be3e5b59c8611ff8a728cf851eb23f27c6015e5a7fdfa20fa0047  release/kernels/lanectx2.by_unit.json.gz
855db60820755659b66a1e606be4aafe4a761585312d55c9aad03e3d8a61e3dc  release/kernels/lanectx2.ccvtrace
51a00226b79ad4d7c5ff5b5080cd7bb7e7f8ad6dd8160e695649b3a9958e91cf  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
dc924aa3dc086a1261e2f260862f618613a7cbb001bdce96b6f43f033244fc58  release/kernels/lanectx2.sv-hosted.log
ebe4125da2f39626c51ddc438d32399d64fe41ceb0e2bca4ce88027b00d89477  release/kernels/late.by_instr.json.gz
97429d17a3f78fd42166e1702baea5096ba6a4b118db57f1b99dcac96deac289  release/kernels/late.by_unit.json.gz
158c6cdd65fa41f28f21c776da20c2d75ac01c64f6148d7f042e28f363776f29  release/kernels/late.ccvtrace
5460bd1b00edf68dd799dc34e65b0363d288e59311e6766d2bb8fc15d63b3f69  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
9b250bfc8b60239f32557719902b4efc579b1021f32d4e5f76df8acc41898b3f  release/kernels/late.sv-hosted.log
370614df040c5427c752767480a7c3fdcd1416c92633eea129ee711e525af2ca  release/kernels/ldpar.by_instr.json.gz
eb589df977593ac24d147333837c847c96ca5b69e2184c581f24de4ae9a4452c  release/kernels/ldpar.by_unit.json.gz
c1452383a3814016c9d31da72bd681de2f4f4b8ebcbe20d44f7a3bc573086aed  release/kernels/ldpar.ccvtrace
474b90405b1f86b5577409563f7ff5408c128fa527d48ec412083dd1625a436d  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
582f3d5b8c9a42923a2d504e4834ba8a1216eabbb73dd6e43ee566f3f6ad4bc0  release/kernels/ldpar.sv-hosted.log
30da09512cdc2a8c9b2281d877be83dfa5552fe9039979a3d6c95c3f63915f4e  release/kernels/lnorm1.by_instr.json.gz
84110c25c446e164c52052a46d20f139a06b5d24ee22002c0ad2ac1be0f846b4  release/kernels/lnorm1.by_unit.json.gz
52bae51c2be375cbc71404f5ed38503593bf948cf46d9107af0a305edef6c413  release/kernels/lnorm1.ccvtrace.gz
6ec199430c275d5d5eabd7f6f1e4ddae00c49cab890f1e526a9c2e3c246e3bc0  release/kernels/lnorm1.log
a8d85811af988a1b9fc00db1517300af3d93ec8e589e403d3b9113fa9e0ffc86  release/kernels/lnorm1.oracle.jsonl
7a81fa75591175d75749f230b4b0d122d041c718f2559227f9ee18634d1c5762  release/kernels/lnorm1.sv-hosted.log
3fb70e22caaf48009398a95a93b52bc851849e8a4c96c047b017df3b255261e7  release/kernels/localsp.by_instr.json.gz
9da812a259cfc7a26cce0d7854ca32a58ffcbed1ff7ffe4cb9c4f6cdf99700b6  release/kernels/localsp.by_unit.json.gz
e4b4e10e7e0f21880546f79136b885ac1e15b95bbf42488b6ff50c6f6ef15fd3  release/kernels/localsp.ccvtrace
39d34246534337d9b54b1708256f29d322f68b8d5e0126cd20a47ec7aff1fc43  release/kernels/localsp.log
55e3c9f36e7f7d38c0ddd38903aff4bb4509ae862015c592e6b937ea258042ca  release/kernels/localsp.oracle.jsonl
63e9a8f9321a748827b4a55bfe9f2633bf8665cd680434d908c4ff8baa20643e  release/kernels/localsp.sv-hosted.log
96bf3b9a17f78e60c57f7f6ae58610e305a430605f0e426cd663ff056852b11c  release/kernels/loop.by_instr.json.gz
a6633f0167fcf3839ad3643180c1363c2e2e7d0376f382988a37d4d5c524c3a8  release/kernels/loop.by_unit.json.gz
94fe63f53553001640e5847bb07b70e1065746eafaa532ba6f916841e89dfcf7  release/kernels/loop.ccvtrace.gz
526eddf4bb7956d165cc7cd1d739706da2826ac326dc9811a58993c7c4ce5ffd  release/kernels/loop.log
03ce5920c06c93e93516d8e53c3f7169f14e3593de204eacceffc0b8a3e32016  release/kernels/loop.oracle.jsonl
b75bf69bc2808c186f536405e042c6284ce4859b22f32f898028e94bc932db82  release/kernels/loop.sv-hosted.log
fc6673d39bbbf2b8b0b05c2d62e98f470d84a81aeec399148de36c7131d361cf  release/kernels/merge.by_instr.json.gz
8c927ddcc7faf80bbc454e1cab2aad4bfa9b97fafdeccc9b1b977388faeffd3b  release/kernels/merge.by_unit.json.gz
32204e6d0dbab81d7b92766c4f301aafaa1edc0d23846bc055804448a76d469c  release/kernels/merge.ccvtrace
bf5b6c6568d473606e93fc028a8757dc3f3717815b21b018691a47008665ae95  release/kernels/merge.log
f96d28815f8756b1f5a45ded53e6170883d2dfa10f9eef0d14b8050b1318164a  release/kernels/merge.oracle.jsonl
ed571fc6889fcc6503efd63190befa3678d0a0f2b50889835f5c7d0c3ac72fa3  release/kernels/merge.sv-hosted.log
e750e422996fbe579bf9032b6af072bf67add9a28541e4bded03c59d92052567  release/kernels/missrun.by_instr.json.gz
8b41a0447bf50c0bb65453618b761f9dcf6fdf056c278a68c8eef30838f7320d  release/kernels/missrun.by_unit.json.gz
2a881447c1c933f2d14143349078eba698a446c766b7dac2a36ba609da32979e  release/kernels/missrun.ccvtrace
434a11059dbc862275123484f6f4fe50f8adfefcd469e6f58d37b877091c9ef3  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
b1655307de27fa97315f4e98c93653756eab586caa72a9af2c20a804900fd274  release/kernels/missrun.sv-hosted.log
525fd69c16158c78c2d0d3cdd2d92315d9c0e0e13b78a20f40efd5a133206937  release/kernels/mload.by_instr.json.gz
54c13acb4578036cbf60dd2b7edabd641da78bedb97ce5574fc06f7868b7c81f  release/kernels/mload.by_unit.json.gz
47ca7d87d263df604e3ac39d14cab6dee57f0aaacd89f8b5938b84b607076c03  release/kernels/mload.ccvtrace
df3aa4cfb813e6149b4def0dacf483a9e6e530833363752f3df70b3a35bc8937  release/kernels/mload.log
8000e477b9a95dfb9f0af964e8346acb9d36f1358fd06ffc4ff7cf599d2b8868  release/kernels/mload.oracle.jsonl
2c9a1abc31127f2a93624db25de55eeaa9d6c7ee1a97b6cbc78ba5c66e83faa5  release/kernels/mload.sv-hosted.log
f15201d782f22e058410d83bf4e1093bbcc27dbabb4e854f0b7cfede73c1919a  release/kernels/mlp.by_instr.json.gz
998aaaf95d368958f5b1e1b62092df71650071a64ebbc2eae41df5dfefd3a2db  release/kernels/mlp.by_unit.json.gz
91afe6521cc801951283a64ed8f04035b0573e97b5789c368be763068ad2c34d  release/kernels/mlp.ccvtrace
5cdaab68db0e067efada81620bcf8fc460743ee98c3bf03d51c999e77bee8a3e  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
df1949dec860a47e169ad366a569d536239d827c855e8a26b951509476daccec  release/kernels/mlp.sv-hosted.log
2878bc46f402a2a8fcda0455a98d8b7c1963456c68db4a77d61e2f14abce481b  release/kernels/mwmiss.by_instr.json.gz
237f724177418637d45d98c1928b0e7ace340ce29cc5a837dbaf19ea732fc243  release/kernels/mwmiss.by_unit.json.gz
dfa2ae97e60f786a8cfafdef3559053febda8f809e6dc0cd7044ba6b0449618c  release/kernels/mwmiss.ccvtrace.gz
2722369ea516b16a9de4bbc9394344eb454c541051a9fae08be8235856b0d8c2  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
07f1dbe0e9aa021d570675ad0478cc46f9b94820126513f47b7b202a11282b5a  release/kernels/mwmiss.sv-hosted.log
9c08e66d22aa139c30c2834f9346d37e769c90cdd6603e95cc6e41f485e9b94c  release/kernels/narrowadd.by_instr.json.gz
6e01d9cc2b7fbc65f981791706e089508f4b5fcb341e0bc2ebd90903560c379b  release/kernels/narrowadd.by_unit.json.gz
0b88e2f4de7519802952236506ad66fc8d31987c4a9a6081e8e309ae279bf0af  release/kernels/narrowadd.ccvtrace
145ea762244613092ffc905f9a92e3ccfa80bda94a1ae117d74f57cbf72a8126  release/kernels/narrowadd.log
40a2cf629853dd404bb06b4a07e35abde3d12efc13f26ffe28f923daf2994574  release/kernels/narrowadd.oracle.jsonl
a3189027a48ff9e20adab612c65b77b9b700876ac796868df193ac88d256763b  release/kernels/narrowadd.sv-hosted.log
0d76b2ed89201c6024e02cbacdbc36494caf4890007e29c4ed0f5598870e4b03  release/kernels/pgcross.by_instr.json.gz
9c1c96b37c6c8a97d3a7abab3f0c7f5b1b5251ff809e0fc65c2c92a6e8da6d1b  release/kernels/pgcross.by_unit.json.gz
408c2a11f4001b5f76a9ddf5023f2020166c48fc6794e48f375c1b04e79e793c  release/kernels/pgcross.ccvtrace
aae26e92dc128fe1730fd4ef203e28c856d17647b27bcb27db01637bfc34c48c  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
ac6751d485e6c6c9e348db0949803cd3fdd35d0541ff0bb012e38542973ae22d  release/kernels/pgcross.sv-hosted.log
7ea0b6452b20d6289eac25dff8aa0782970be85e60eaf45f5eb65824c27f57a4  release/kernels/pguard.by_instr.json.gz
ecaee8273237c6cabcbfd2265435142952680e0552d617b6df84b889d672d431  release/kernels/pguard.by_unit.json.gz
f97892e9af1174145bb5dbc23085e500913138e005d50e785c028eb952488558  release/kernels/pguard.ccvtrace
048e2c04c3a3cbedf32c039564852ed13add0470f727fa3fdf1edb861f8751e1  release/kernels/pguard.log
690e56f1cb8d97cbf67124b7dff3ad0a90cb8981814cd1709cf0cd0e035b3bd9  release/kernels/pguard.oracle.jsonl
694e9356c7631c485d6022bc3bebb6961b95b4cf9f6c3c0c3433cf367054300f  release/kernels/pguard.sv-hosted.log
ac96bc5faf2368c7348984c2ee6b94aab0d803ebf84bc71161bea46a9dc46677  release/kernels/plog.by_instr.json.gz
7c9be9200b3147a62d4c1eea9746e4f8518bb9df3832fa8db39396ecfa6c299b  release/kernels/plog.by_unit.json.gz
5e59ddf60d733bb4e3d4610af35c59d7552a656674839b03ea8046f43c61f8d0  release/kernels/plog.ccvtrace
638bbe61b60b30d5c4032de4eadec689900db7860470ea215095aeb523e7d7a9  release/kernels/plog.log
0c99915e2da60f4670da00504a6371d7d17701d4431e733a3ff8fa98a2030d6a  release/kernels/plog.oracle.jsonl
d5be89c46e3ec1cd5eb0c64175679fb846989f3fbeb25a7cee64693ce95059b4  release/kernels/plog.sv-hosted.log
e7c48b78eb726afe4e130db88e32a28139bf2d056c9aef713021c0686f568921  release/kernels/pmovdiv.by_instr.json.gz
8be8cadd61e9ba931fa6c6e73684863100a988d5d22acb2388a5ca3018520612  release/kernels/pmovdiv.by_unit.json.gz
a4a8524fc5e00af07921a3b884254da7f31565b49c2de2b36e05fceaae1d46c9  release/kernels/pmovdiv.ccvtrace
36418a64ce60054c6639d26335821f9c5bed3823a71b07cbe84222476f780426  release/kernels/pmovdiv.log
7bc646cff6166a51bdce03d7c1b7209e871f0a91d743083a9b910a80bcd0b33f  release/kernels/pmovdiv.oracle.jsonl
ec1b0b7d1e2dee866dd1ca608eb637aeee5b343f3d8e3fc544146d8f0ee2db86  release/kernels/pmovdiv.sv-hosted.log
519842433d228e2ae628744c3bc25b22cdefb6bff5b0225d968c13acae8ed425  release/kernels/predlane.by_instr.json.gz
bbe8d04373dada8e676247c89115c7eec92ed4c768fd3db610bd8f77957e3ec8  release/kernels/predlane.by_unit.json.gz
a29d65a7523d0c8cf931c88f81383fad32871071a4908c559744ebe3ab2eca10  release/kernels/predlane.ccvtrace
e195b67e927dc6768b65c7d7ca831053b5fd8369312a7cb0a7274c6268e1e1ec  release/kernels/predlane.log
c45f4177b9e84fc8a6e36b13534a0c7636eb30a3f8531847100ce5e23bf404b1  release/kernels/predlane.oracle.jsonl
17b4d0f50839df1067264deafcdb80f85dfddfeada2e6d45f171782a9c11fdd7  release/kernels/predlane.sv-hosted.log
05da800e4f1ecb448418f33d44235d642541517a0f1bf93c224badef7232d6e6  release/kernels/predmerge.by_instr.json.gz
65ce6901d56cdcd9874ce44fad5b3e5c2cdae3b26e5c156573d2bc3111e42ac8  release/kernels/predmerge.by_unit.json.gz
b5bd1de4abf106c485f8a8f665c9cbec941db6f6bc42d743f3781e4c2401e7c3  release/kernels/predmerge.ccvtrace
69e4ffc4615ddbadcc108fc0b2c68f606529c405ce01cb93df202ce47f315050  release/kernels/predmerge.log
6c737c49434bcd08e3e0814c8b1dbf15c586ae74f7929ba3148ddcee2c62c845  release/kernels/predmerge.oracle.jsonl
ad9d4dbbcf82a96002c673b5194940d55a96b48150d95c8f4d1ecb37eb4be35c  release/kernels/predmerge.sv-hosted.log
9ce35bb51463c1ba4028814313c0b3a1684fc6cde93d1f122d8e5b0ce8a2f3c8  release/kernels/predspill.by_instr.json.gz
8599f8c589d47d25b72a8409567869a2603774bf3b514e436492a9d9bbbbe541  release/kernels/predspill.by_unit.json.gz
8f801d5cd5cace7616e38a34572e85282c726c97e18b25fbd371c5c0c694ab0b  release/kernels/predspill.ccvtrace
95b16fe897671231fa342420d53067fb792e62f391af4cc3f17ba8724eead4fa  release/kernels/predspill.log
b7c84c6478117ffa0f06da0e6ad1e4628e2683426a7911080810e78e06a5242e  release/kernels/predspill.oracle.jsonl
3bb833ae46f2b50100eed836c5697828a905e10dd6be7ebc52578565d5d5622d  release/kernels/predspill.sv-hosted.log
0142e2c74b9f05470c9ce445bd9ad912d62eee45dfb1e753d8b77072d6550760  release/kernels/predswap.by_instr.json.gz
9d7fdd8bafe5c5b5088c2686949a15ed16a49ea9da21c09edcf4cf26ef092641  release/kernels/predswap.by_unit.json.gz
1cfd02b4298f9ac04c7f38b67b406b011c01894ccffcaa776ae3ecf7d7239ac7  release/kernels/predswap.ccvtrace.gz
a0410535f2c56e169f5bc9afd6ef52afb453e4b37c991a395c81b8e39dba8101  release/kernels/predswap.log
a6d4f7ed517553816d889c7c9eeb6bcfd1f6c973fbf682ecb69f3c2de619f7bb  release/kernels/predswap.oracle.jsonl
dcaba51d3f1b6a1814c8d05e44d18b594066cafa541bf121c7e7b4ffa0e5f0b6  release/kernels/predswap.sv-hosted.log
4d26dc313b578e92c694dfa3747af989f0d87bef349c10e3bb758f2c14c8a660  release/kernels/privwin.by_instr.json.gz
cc7a80ed982b0c90bd270053bcc3d41a2351e5a4293c85c2b5b5f1cf2a9d612a  release/kernels/privwin.by_unit.json.gz
95ef7ced90b817037b96867bd53790ea9686b27aaa617be355dad94e25f0ba50  release/kernels/privwin.ccvtrace.gz
b32bd8832b4049dd465b751f4ee4f8a0a3450e891771bcd3c3a86195c55eb37d  release/kernels/privwin.log
861f686fc4480363472908d679d8815e8c957d768e7ab32c826930527b0fb7a8  release/kernels/privwin.oracle.jsonl
5dd84e09bd0c12448360935201871a2d18d6c23ecd4dd5bb879ecab726c822ce  release/kernels/privwin.sv-hosted.log
ac3c3cba22575d179ee148eaf38f6634c41aad1bf3bf3b59fee6c29e0f6fb577  release/kernels/provswap.by_instr.json.gz
5a76baf07943569279b56dc9f3c1b745108827576eb74936d213c0bdbcf61596  release/kernels/provswap.by_unit.json.gz
9cba73c95777c6a9ca322d5132f434f1d2b955a8dd0c92ddd60bf7ff5bd55b28  release/kernels/provswap.ccvtrace.gz
3c966b54e3e247b3546a2712495a62b6d6d08a43ad2a1108fe987e117e6f011a  release/kernels/provswap.log
c9c32a793d54cc7401477f582487f7e8b345b2669a75337b8d6327120d98e5dc  release/kernels/provswap.oracle.jsonl
20053d8b633f8e11dcef291ecc8ede6d1c500680d7a61b173eb16f899f2cdb84  release/kernels/provswap.sv-hosted.log
6b811fc60ea1abb9a241d98e3be5c8906a539764bcbcf86e0efe81daf131e592  release/kernels/retmiss.by_instr.json.gz
c42e514eaa9b5d887c1245663d20ee87253963fc087826e48845d4b04abed410  release/kernels/retmiss.by_unit.json.gz
168c9e6078888698f6abac6dc14445e3f469e1e78a08e96b967be028d2a6b3f9  release/kernels/retmiss.ccvtrace
04954c754b6c8007602ebcef1cfd64ab3b93da9d992946bcc554a305e5fb85bc  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
eaa7aa5de8a19a4865784d14ba85f3386f905a2808bb71bed55038312a80b058  release/kernels/retmiss.sv-hosted.log
bb2c7c65beb701de9de34eaf1b84ec72f91636c33031b062f848eb8fda59cced  release/kernels/roconst.by_instr.json
3961ce3364381083afe018343fd7c22ce9d4be4a413e968a2f1cfcf877a61bee  release/kernels/roconst.by_unit.json
e496a2882ccf1bd5b36204b5febf383e7f8c600d7cb9463958e5ea8dd83e6a76  release/kernels/roconst.ccvtrace
9439d7d37b49b58434b17411f079ad805acd020473345b103b4b415ffae69b4c  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
1e813e8d43b1b5e27ddd78c01741344b7c6b07dd16317bb9927076e50be94f04  release/kernels/roconst.sv-hosted.log
f5dd80d975ccc3c78696653411a9e19eff11dd04cad29f5c774d9ce2a129ed80  release/kernels/rogated.by_instr.json
e5e474a03a82475e2e0e66e9ab57ae81a75d02d0957c21fc1bb0cf856c075d0d  release/kernels/rogated.by_unit.json.gz
add8f0418d5ce2f723f8fbd9a3f2bfaddbb1b39c24c3ed89f15076536f820838  release/kernels/rogated.ccvtrace
3d2047e2b08babb072aacf137f9b2707596439302ad40b725bd98729262b9677  release/kernels/rogated.log
7cd02bd4cceec5a044d6b4d6a80df1e68ed0ae71b0b2a953143636d5b809ea6c  release/kernels/rogated.oracle.jsonl
36c186c89d6a49e95813a454c3d9b8c5851d46fe2c2b18ac52888c69f507d04e  release/kernels/rogated.sv-hosted.log
206dcdc4d4d8b80ddb9055a60fdf6d62be71013422e0b58d852147de22bad3f6  release/kernels/rokill.by_instr.json.gz
966c92507e6e8c1882d71d02509e6018ab3b57f2eb5eb3588b1f021c4460b95b  release/kernels/rokill.by_unit.json.gz
ef4548057c3955f487f2ca6f2d25ff051bd8c83da24d9a9febd8fe70648615cd  release/kernels/rokill.ccvtrace
37f04d1cc23d4aeb158b5d3b463cb8ca28d35915a3f249ddd3249bc20da874e9  release/kernels/rokill.log
94efcef96af469a512d346ce61623980fe86383188eaebd55120f716db596f14  release/kernels/rokill.oracle.jsonl
353fdfd4e4f49a7422fbff6b8a2a758ca948c5dc2058c6de0779af16e93f9e88  release/kernels/rokill.sv-hosted.log
159fdfbb4dbdf036c22fc28182f3f221c37d5fc51bc9757565a05638b365c850  release/kernels/rokilllane.by_instr.json.gz
b7f29d03c1c0344372bd57ddd88cffacd94814c0299ae9c7df683139587cac05  release/kernels/rokilllane.by_unit.json.gz
757213e97fd59902b2857e13a6f499c023edabe627782b48023352605abe4932  release/kernels/rokilllane.ccvtrace.gz
08a363a733a8a77cf8d22815af1516674f84387bdb32e2b74f5674a8a37c70a2  release/kernels/rokilllane.log
f5ca6e666eff2f44894df74a291b43b3c0e7be0a63a47d795fdefd7b22016f45  release/kernels/rokilllane.oracle.jsonl
aaac99575e70a4831397b4cfbbb8b16b1966180edaf540df130478d01b35b3a1  release/kernels/rokilllane.sv-hosted.log
3713ec2408c4e302a2cab6055145c953205e2b10de36a131407c201dcbf18fbe  release/kernels/rolaunch.by_instr.json
df1e36ab628d6a35e2a66fc7812ab8982e1b0375472ce3ba0e0f90de68d6be3b  release/kernels/rolaunch.by_unit.json
f4bad470801be2180d2e2061b0e6384c16583d784ffb0dea55972be049f0b1b1  release/kernels/rolaunch.ccvtrace
5bc92bafadcb26daca4f12aa3f28a9dae0ab0dd77c209df87a29f0b9b8a2992a  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
387dc4ee60942a6db50e7e8ae05c0fb3089ba21ec419349cb170030fa1ffa9f5  release/kernels/rolaunch.sv-hosted.log
bb2c7c65beb701de9de34eaf1b84ec72f91636c33031b062f848eb8fda59cced  release/kernels/rolimit.by_instr.json
5510222d6525f63b3421a18925b3686185b1ad5aa8834c75fd7d2faccc1df5d9  release/kernels/rolimit.by_unit.json
f40c598896c43a74b5fe5920e3f0817d80b8d3b3ca1fbccfee275e29ee147e5d  release/kernels/rolimit.ccvtrace
cfde3f74a1c036845d6c94d00c54f73b107b8dba7aeb287f78966aeee82522c6  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
2cc159b7aa2ad584dc2581fdc4e0343b90af88d4f93336fb3b90e9a3e8a412d5  release/kernels/rolimit.sv-hosted.log
260353ca83a2f9eb7c95fe0d50429e5936ba53afdb3c889d97257107d25c96c5  release/kernels/roload.by_instr.json.gz
97f39adac95f871bac58d90419af122fa415890395a0ee968ac58239b7cdc560  release/kernels/roload.by_unit.json.gz
4478bc5f199d4893b45cd195672fa32b69730637b5e4c57c41de4e6621aeb182  release/kernels/roload.ccvtrace
61597889a434996097d719e25a915aea20b07fe00e5f18a87149263969f3c836  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
96f53ea60f6d84f75c931532128a932feea47b396f2260d91c860d2c6dc43d65  release/kernels/roload.sv-hosted.log
1e89051d52a2ffa602d32f2339716e091938eb99e5f021c1dc8305727282a655  release/kernels/rope.by_instr.json.gz
0c25541a055ad762746625ea906033f697f91dbfae4a3d075f3e2498db602c68  release/kernels/rope.by_unit.json.gz
2f558415b40e67d1504d579472cd7214f7c69dc422ef1be22f10e7bd80466364  release/kernels/rope.ccvtrace.gz
5026b6abc02e63725c86d5a3688255e1449301a3a8cc694d9d6b4dac8ad9e458  release/kernels/rope.log
d55f9efae392dc8877c102c01c0810e7654b666b6ede386328108164c6cf88f3  release/kernels/rope.oracle.jsonl
9fcbd126505d1b50c9ecc00351751808fb2f8576ca77be201f9e4309a80c57df  release/kernels/rope.sv-hosted.log
28838868a26ce9b2d025b4bdbd9b4fd9d97dab3c31c0b72e07aa9bc20e4dd318  release/kernels/ropediv.by_instr.json.gz
a38f69667226dbfc64771100a41a13cba6f8729f818784ae7448dc8f4b471c18  release/kernels/ropediv.by_unit.json.gz
fdf9f57b7877bba7702e15bd5011b3256629d47c6bd7ec76e26e6cd3ca980adf  release/kernels/ropediv.ccvtrace.gz
445566d2cd29621ddd7b39c59f30d5c0d5aa9b7414634255317557e2a7e16939  release/kernels/ropediv.log
10c0ec6ec18b7b44638c790033109198c079d07c1537bf193353ccedd00a920f  release/kernels/ropediv.oracle.jsonl
033cb52259290acd2c6a8ba934d38cdba69396e62675145fe7208a26ae57e9b8  release/kernels/ropediv.sv-hosted.log
d4b3ddc623c2c0e6cc191ebb2fdd2d08a1bf92f4ac83451e7ba39fcfd050bc98  release/kernels/sel.by_instr.json.gz
be9e2d2b9aa4b25501b2a70b8f1391dc21d839002856dee8f77f73104b654ed8  release/kernels/sel.by_unit.json.gz
b4d3a451238d62a9946e1864405846f646828f4373bbe6e94f9645cac13770a3  release/kernels/sel.ccvtrace
03b6e9a48105bf40dd07321fa18641b0de14aeb03bd2747f27f439102021fff3  release/kernels/sel.log
87f6a81e8afa004c8039bf2f61c90176fcf29ab29bb17ac44aa016a5cc8438fe  release/kernels/sel.oracle.jsonl
72bba0f008c37f38d7e5fda9b24b67dadfa0c3f98d5b3182ffcadbe7b14ec05d  release/kernels/sel.sv-hosted.log
948dcaa13093dabe90aec0b53b833f439d8e0687b433c38587f87bafe2f62a5c  release/kernels/sized.by_instr.json.gz
b6a2fb7a669360197a5c37c9214fcbe3d445efdcfdfcff1a18e36d335969b34f  release/kernels/sized.by_unit.json.gz
0adf7f05bc135a1ecbcd5913050be6551cd611f3564ae7ae2611e873a22b2ceb  release/kernels/sized.ccvtrace
74c3f41141c760a82cc6dcb45dbcded17b99cf7d6a88eea89adb818e86c4e3d2  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
9cd4e70af0687dac39059020f1ef3bb818b4d8f5d2e2e52597655512651cf5e2  release/kernels/sized.sv-hosted.log
5d78199e503cba6499132aa5d5851629305ab09dad91ebe1f3556a19385b4628  release/kernels/slotform.by_instr.json.gz
5e2be5ebf6a5502357a45778b73575c20fdca6a5d0f8e7658d382b4db9147e30  release/kernels/slotform.by_unit.json.gz
08b49eee4402c0ea392c84a9bce0d69ab4e4fb6cf6e3f2c4cbb2f12182c97b1c  release/kernels/slotform.ccvtrace
c68c482e03b8c0d88046998452436c640a1350f86a0afb0dbf465e02f0a001ca  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
50e4ce0153cad828bb7b50d1c6e2f9a1b39a7b634d5f83db837df648b760d9a9  release/kernels/slotform.sv-hosted.log
4c51e3ba8b2485d3db8c1cb41413840bd3dc9b1369903d4162675632cba8d0f4  release/kernels/spinwait.by_instr.json.gz
5c72a6c2dc9dacd9d0eeb61ef23b64ae5da8c98affb5351ad5b1ff6c0cbf0285  release/kernels/spinwait.by_unit.json.gz
0e3360e67bac4e0e699a4498f4774efa0e1bb57791e0243f25c06b32cfcb6451  release/kernels/spinwait.ccvtrace.gz
e84abc6a721aa2f746b081ff3e3eb142f7b089ce51d9b222799a67297a576789  release/kernels/spinwait.log
868920637236c878b33779bd450439466fc3626996a3164573dc11d437d5c709  release/kernels/spinwait.oracle.jsonl
41b1f7ccf0151973ef2b5d420a65fa16c4fc99d111b7cab4ac258835be28b3a4  release/kernels/spinwait.sv-hosted.log
e70825a99d46258941695d5450f6c17f919946ac78a9f77de1080314fedf7dc3  release/kernels/spmbank.by_instr.json.gz
96198b44b318e8321ae31ba83e464e69958fc66098b523c4cf95a2c358293c89  release/kernels/spmbank.by_unit.json.gz
92ef0b5b9e74c4f6bbaad77e853f1b65e75e5ccde9b6cfa44fe99c51cdb6757e  release/kernels/spmbank.ccvtrace
0bc6a1e2d93106b460b2c815a13f1fe31bf223f21cfc22eca5cb1aabbb9256d4  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
5ed003d19971960f97108b2147118f4285e940310786eb2fc897c2daf48a5d39  release/kernels/spmbank.sv-hosted.log
7e6bd2d75e34e6cabf109cde82c977dea0b6a59ad3b7d892cc4eef9934d9ff8b  release/kernels/spmrmw.by_instr.json.gz
24fd57298e33e4b592c5bafb9ea9070a96fbe22a8207bfae0c485706726def8b  release/kernels/spmrmw.by_unit.json.gz
edae721b8104bf12ffbd320293ae3ae43ccdbbe166dac7b2e6b66711645ddaa1  release/kernels/spmrmw.ccvtrace
b224f9b0085abc3e5771643a8671c07c1c61d68db261d245963a6cae84fe8ed9  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
4a6a588a06b31774e22adf30a9c2ddb58800be20a4359239f2cd4e3bfadd620a  release/kernels/spmrmw.sv-hosted.log
c790d50c3a290bb893bcf1a59c393e81f720805c2ff16f2bd972d2637af27776  release/kernels/srd.by_instr.json.gz
31f496024b49a9adbd6830fbf36d27d3f8e36624ee5d42553f2197ddb6f45a84  release/kernels/srd.by_unit.json.gz
fd8728430f7349a3f9ec87a298e3110e98b15e093c7fbe7ca9392c3a8b6a7a98  release/kernels/srd.ccvtrace
b92df1f188fc17526c99a2642acbaf9cd63b2f7b0fa09048a370160666a38e13  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
1e3a6790378673f6c3bcd8720cf590db614719189c53c0cd9292aa245a399712  release/kernels/srd.sv-hosted.log
86e1baa05d4b6e34ac890b97ebf757a01328ca58c3855079a7284b1acbabb2fb  release/kernels/stall.by_instr.json.gz
b16b7ed5084f43cfae40339039ce276c268c09c60c91d157406e66bae4ec23f2  release/kernels/stall.by_unit.json.gz
0079844c755cd638acfd06839e22792995f18887e9ee30a5462479866e49563d  release/kernels/stall.ccvtrace.gz
c2a46452c471f9bbe98ae816091b1b49cf90c49044566f641fd87481a14007fb  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
e6ccdae406f6193b1b8a7685307a18a54c8e45d6a33d97669731775ebb557753  release/kernels/stall.sv-hosted.log
9926f8b40361f05fc70475fce8eafa7632231fa325c53cc022f953d22e508ea6  release/kernels/stream.by_instr.json.gz
be62177580086d12cba0f713857d15ed0c915a9b3a14cffb74b2bc62faa43b7f  release/kernels/stream.by_unit.json.gz
d247403275e17efb9dc9be454107900986fc2a653496e17f96758a2736a1a5c0  release/kernels/stream.ccvtrace.gz
e4d38150472690266a62aa67fd1c9af85f3e19835604d9f7dd75393853419df3  release/kernels/stream.log
889029a6efd1eb4fe5ba22a085974ff59107044c44255cc3de5c186597612098  release/kernels/stream.oracle.jsonl
0ae7f98c971fe232d4fdf5fc60e85edf7bfdc3022562ba823d30f07f45f9bcdc  release/kernels/stream.sv-hosted.log
a67602485ca34846ba1dbcd39cef45424ceec694b96f065fc9aa047e6d7f7482  release/kernels/swap.by_instr.json.gz
a10cc40377d68f8e8e1a89b0f26282619ac815a13794ca617950bfce45ebb39f  release/kernels/swap.by_unit.json.gz
2bb2b779b2d3652d2e7ef5a46c1e62c2cb9281e3ddda0dd6e85140b57d11ab22  release/kernels/swap.ccvtrace.gz
2dbc01a31bea69c1e75c699ffba9ce1d1901949b29c3779673edf8e7f8264a8b  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
57b83ba9897ca2f3f0ccc38a9fa4e4f8f923fd820682a792d6fdc7e6201b5788  release/kernels/swap.sv-hosted.log
5006daa603ee54c1250cc59cd1464c40b622a1ed15130e8ff8b1c4866a200d1d  release/kernels/transp4.by_instr.json.gz
f67ea9aa8fcc7654be19111f9fc0f645480f9fdc889e6970b54cfbeb7e02ae66  release/kernels/transp4.by_unit.json.gz
9ee5b450c4f6ac5837bd20d13da1abc4c9e28777b60ed8edc791d1943b8a6d67  release/kernels/transp4.ccvtrace.gz
d199db07223dce3f780dd1b437806136e3c10ed0e528028e630487e26cd3b412  release/kernels/transp4.log
06396ace3ac19677fd39c700e408606e5bdbacb24997d663bbe8872e63dd74fc  release/kernels/transp4.oracle.jsonl
ea78fb5139fe686858ddd4dcdb03a1e6c36e8cdbdb12991983e291e18f863237  release/kernels/transp4.sv-hosted.log
2d550ff65e21511a0478a3cf2011b8bc6f3a74d8a6461655ff6af010f0af501b  release/kernels/unal.by_instr.json.gz
61810e75e9bda52e914caf9bb6aa20ce954056a648bcdecc329ad47ef198e4d1  release/kernels/unal.by_unit.json.gz
2373146e8388cb1682a223bbfdbd390dbeb03b225cd57896c796f209cf0de667  release/kernels/unal.ccvtrace
74e6c9c8d416601432ff7904f8eef4a39b6b419ed7e61549aaa8c458fba5380a  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
5e68bf09e9d5b4d02524af77cad9571de924d33278cb8b79820f75e07850c261  release/kernels/unal.sv-hosted.log
39eba518c9f63969a7f66e53391a69346e3ddd1f095ba13c8a955069a159b459  release/kernels/vadd.by_instr.json.gz
cc6601c799a26aaf3beb33d63cf5254b5e32ef34a388ece4eaef429f3ff3462c  release/kernels/vadd.by_unit.json.gz
ee5c3f9acae061e34d19dd0c3cdbdbfac9307bb539e00d5ef74bfaec392f7bad  release/kernels/vadd.ccvtrace
881418c8ff4db417d63375b6ecdbf7e68e82b989a778fd56855bb93fcdc86850  release/kernels/vadd.log
0276b6d0611a4bbcdc004ab3987214aea138245bc7217504147331689a9c0880  release/kernels/vadd.oracle.jsonl
33309e9e3707640facd1c020edeb2d1c785250fe4a45b1ab5bf5b7031b19244d  release/kernels/vadd.sv-hosted.log
6bc6b619d477a386b42f960734a8fa3f889d4b56a4b3575203bdf33482503fc2  release/kernels/vadd4.by_instr.json.gz
543d3d7816992e3f79cf48c58c1c1c9384c496cc30a9cea84161a50f1463cc87  release/kernels/vadd4.by_unit.json.gz
6dcf9ee78b206d331635265471e3add6b5c7f79dfdb8ddf3352486abc91bc4f7  release/kernels/vadd4.ccvtrace.gz
4cbbd986bdc4203037e0641b55121da4cd40a830b2a7e1c047f16b043dd5a0cb  release/kernels/vadd4.log
225aa18fc9f38aa9ad615aa11de254337d59fa705877553d873062c68366e0db  release/kernels/vadd4.oracle.jsonl
e44aac5cc38247436dc8d729f4c9d42207037295f162385c90182b8a5bee9ddf  release/kernels/vadd4.sv-hosted.log
28939ac380314d929f591ea56000b477139f0ec981b486533b37eea21d7419a8  release/kernels/vadd6.by_instr.json.gz
d179e55be22bf835d4ed755bab79de63c286582f5e8041844e6e037132fb8e75  release/kernels/vadd6.by_unit.json.gz
3754ca611bdf6b4041d64dda4d047a0245762d37f927f83be58c4ae1b5a3f927  release/kernels/vadd6.ccvtrace.gz
33e708290b1ed9ed8dc92c2e203c06905f2a0c8c8b3918bc456e2563a5cd0960  release/kernels/vadd6.log
10335385a8b6359c5e8310565561a4a5febfe318ef4ea0a6e537be2d372c54f4  release/kernels/vadd6.oracle.jsonl
d9dd3a77bf72ea8c833e3a071d0bf2f8d753cf857617d40d420208dfc178786a  release/kernels/vadd6.sv-hosted.log
6923afcab817e0e47b85a24cf8987535e26749d7893ae317ee3734dbb7c6479d  release/kernels/vaddslow.by_instr.json.gz
12d0ef23569777767763b1370e14b1a36d96c9ca5035848a808fbc5c7d912af9  release/kernels/vaddslow.by_unit.json.gz
064d5546ed33343972c665d62fd3a29d10f5415d65b3c7a792c91457f7c1cfb3  release/kernels/vaddslow.ccvtrace
1f891eed348befddbafcbc66d26d10c7395ce8b31895cad042c89a37bfdd888b  release/kernels/vaddslow.log
e9e6218e8b8450e9f9ff6b39d659c994a1e51c527a0c5bd10d18b5658ae0e344  release/kernels/vaddslow.oracle.jsonl
8c7854c6621fef7ce102be0e2766d4d5595248d54de5da9adf62798b9a4f6a6d  release/kernels/vaddslow.sv-hosted.log
5ba9c068be51971224f956fdff763deaeb4c07b84ebd7788b8511cbfbd96467a  release/kernels/waypred.by_instr.json.gz
0e6e2d4fc24c119b42dd58c06b27841604c1cb9067a3f217433a2f81bf220242  release/kernels/waypred.by_unit.json.gz
34b92ade7462a967535b0a0ce1a93d356eeb1c6ecd4789ebeda77ec4d9cb57d2  release/kernels/waypred.ccvtrace
62fef6ce13f9def441d3da98214c0a7ce6fdc6eecc204af8b368aa987ac4e343  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
b4e3f814b117ed3c95d68c9c3c76039758f2d85bdb176f91494c40cff0bfa9ad  release/kernels/waypred.sv-hosted.log
9851f45e1adf6d84df97372d59f7afbeccd6a1dac831c1cf0281c2fb07846985  release/verify.log
692e1dfa6d6d734c6a09e89cd0ddf512135aa1a8b07c26617faf360b865e49e3  release/wiring.txt
```
