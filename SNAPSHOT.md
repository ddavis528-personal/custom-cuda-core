# Snapshot snapshot-2026-12-01-45e622e

**A generated, read-only snapshot. Do not edit or merge it.** The source
is `ccr-9eb50716-lecnjf` at `45e622efc5f0cbaec0472b8688bee84adff03363`, and this branch is rebuilt from source by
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
| Source | `ccr-9eb50716-lecnjf` @ `45e622efc5f0cbaec0472b8688bee84adff03363` |
| Built | 2026-12-01 (UTC) |
| Gate | `tools/verify.sh`: PASS |
| Compiler snapshot | custom-cuda-complier `release` @ `a293afe7d7873fb5d3fac70d8deca980e119b19f` (source `b9ae2c9d5d3b838d5d982d842b558e2d290185ea`) |
| Verilator | Verilator 5.052 2026-09-05 rev v5.052 |
| Icarus | Icarus Verilog version 12.0 (stable) () |
| Yosys | Yosys 0.33 (git sha1 2584903a060) |

## Kernels

| Kernel | Result |
|---|---|
| `addrhigh` | `name=addrhigh finished=1 cycles=97 from_fetch=52 retired=5 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=26/57 violations=0` |
| `addrlimit` | `name=addrlimit finished=1 cycles=107 from_fetch=62 retired=5 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=28/57 violations=0` |
| `addrneg` | `name=addrneg finished=1 cycles=95 from_fetch=50 retired=1 issue_groups=2 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=23/57 violations=0` |
| `atom` | `name=atom finished=1 cycles=8746 from_fetch=8701 retired=29 issue_groups=29 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=33/57 violations=0` |
| `atomf` | `name=atomf finished=1 cycles=4654 from_fetch=4609 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=35/57 violations=0` |
| `borrow` | `name=borrow finished=1 cycles=113 from_fetch=68 retired=7 issue_groups=7 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=21/57 violations=0` |
| `brs` | `name=brs finished=1 cycles=113 from_fetch=68 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=23/57 violations=0` |
| `byp` | `name=byp finished=1 cycles=143 from_fetch=98 retired=14 issue_groups=14 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/57 violations=0` |
| `callret` | `name=callret finished=1 cycles=290 from_fetch=245 retired=40 issue_groups=40 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/57 violations=0` |
| `cas` | `name=cas finished=1 cycles=6986 from_fetch=6941 retired=56 issue_groups=56 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=33/57 violations=0` |
| `chains` | `name=chains finished=1 cycles=110 from_fetch=65 retired=29 issue_groups=29 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=21/57 violations=0` |
| `coll` | `name=coll finished=1 cycles=92 from_fetch=47 retired=24 issue_groups=24 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=21/57 violations=0` |
| `div` | `name=div finished=1 cycles=992 from_fetch=947 retired=144 issue_groups=144 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=23/57 violations=0` |
| `divchw` | `name=divchw finished=1 cycles=125 from_fetch=80 retired=5 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=22/57 violations=0` |
| `divtail` | `name=divtail finished=1 cycles=656 from_fetch=611 retired=96 issue_groups=96 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=23/57 violations=0` |
| `divtail2` | `name=divtail2 finished=1 cycles=1531 from_fetch=1486 retired=366 issue_groups=366 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=23/57 violations=0` |
| `fence` | `name=fence finished=1 cycles=97 from_fetch=52 retired=7 issue_groups=7 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=31/57 violations=0` |
| `gather` | `name=gather finished=1 cycles=296 from_fetch=251 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=33/57 violations=0` |
| `hit` | `name=hit finished=1 cycles=253 from_fetch=208 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/57 violations=0` |
| `lanectx` | `name=lanectx finished=1 cycles=84 from_fetch=39 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=30/57 violations=0` |
| `lanectx2` | `name=lanectx2 finished=1 cycles=84 from_fetch=39 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=30/57 violations=0` |
| `late` | `name=late finished=1 cycles=203 from_fetch=158 retired=16 issue_groups=16 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/57 violations=0` |
| `ldpar` | `name=ldpar finished=1 cycles=188 from_fetch=143 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/57 violations=0` |
| `lnorm1` | `name=lnorm1 finished=1 cycles=2583 from_fetch=2538 retired=526 issue_groups=526 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/57 violations=0` |
| `localsp` | `name=localsp finished=1 cycles=233 from_fetch=188 retired=40 issue_groups=40 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/57 violations=0` |
| `loop` | `name=loop finished=1 cycles=2856 from_fetch=2811 retired=407 issue_groups=407 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=23/57 violations=0` |
| `merge` | `name=merge finished=1 cycles=85 from_fetch=40 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=21/57 violations=0` |
| `missrun` | `name=missrun finished=1 cycles=146 from_fetch=101 retired=28 issue_groups=28 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/57 violations=0` |
| `mload` | `name=mload finished=1 cycles=136 from_fetch=91 retired=11 issue_groups=11 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/57 violations=0` |
| `mlp` | `name=mlp finished=1 cycles=151 from_fetch=106 retired=21 issue_groups=21 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/57 violations=0` |
| `mwmiss` | `name=mwmiss finished=1 cycles=155 from_fetch=110 retired=88 issue_groups=88 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/57 violations=0` |
| `narrowadd` | `name=narrowadd finished=1 cycles=261 from_fetch=216 retired=21 issue_groups=21 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=33/57 violations=0` |
| `pgcross` | `name=pgcross finished=1 cycles=196 from_fetch=151 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/57 violations=0` |
| `pguard` | `name=pguard finished=1 cycles=101 from_fetch=56 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=30/57 violations=0` |
| `plog` | `name=plog finished=1 cycles=85 from_fetch=40 retired=11 issue_groups=11 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=21/57 violations=0` |
| `pmovdiv` | `name=pmovdiv finished=1 cycles=118 from_fetch=73 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=22/57 violations=0` |
| `predlane` | `name=predlane finished=1 cycles=942 from_fetch=897 retired=10 issue_groups=10 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/57 violations=0` |
| `predmerge` | `name=predmerge finished=1 cycles=954 from_fetch=909 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/57 violations=0` |
| `predspill` | `name=predspill finished=1 cycles=982 from_fetch=937 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/57 violations=0` |
| `predswap` | `name=predswap finished=1 cycles=1200 from_fetch=1155 retired=46 issue_groups=46 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/57 violations=0` |
| `privwin` | `name=privwin finished=1 cycles=203 from_fetch=158 retired=52 issue_groups=52 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=35/57 violations=0` |
| `provswap` | `name=provswap finished=1 cycles=2285 from_fetch=2240 retired=978 issue_groups=978 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/57 violations=0` |
| `retmiss` | `name=retmiss finished=1 cycles=218 from_fetch=173 retired=19 issue_groups=19 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/57 violations=0` |
| `roconst` | `name=roconst finished=1 cycles=90 from_fetch=45 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=26/57 violations=0` |
| `rogated` | `name=rogated finished=1 cycles=110 from_fetch=65 retired=7 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=26/57 violations=0` |
| `rokill` | `name=rokill finished=1 cycles=120 from_fetch=75 retired=41 issue_groups=4536 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/57 violations=0` |
| `rokilllane` | `name=rokilllane finished=1 cycles=1228 from_fetch=1183 retired=924 issue_groups=10674 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=27/57 violations=0` |
| `rolaunch` | `name=rolaunch finished=1 cycles=88 from_fetch=43 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=24/57 violations=0` |
| `rolimit` | `name=rolimit finished=1 cycles=90 from_fetch=45 retired=4 issue_groups=5 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=26/57 violations=0` |
| `roload` | `name=roload finished=1 cycles=129 from_fetch=84 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/57 violations=0` |
| `rope` | `name=rope finished=1 cycles=747 from_fetch=702 retired=354 issue_groups=354 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=35/57 violations=0` |
| `ropediv` | `name=ropediv finished=1 cycles=1062 from_fetch=1017 retired=203 issue_groups=203 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=35/57 violations=0` |
| `sel` | `name=sel finished=1 cycles=91 from_fetch=46 retired=8 issue_groups=8 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=30/57 violations=0` |
| `sized` | `name=sized finished=1 cycles=1001 from_fetch=956 retired=25 issue_groups=25 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=33/57 violations=0` |
| `slotform` | `name=slotform finished=1 cycles=431 from_fetch=386 retired=12 issue_groups=12 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=33/57 violations=0` |
| `spinwait` | `name=spinwait finished=1 cycles=2062 from_fetch=2017 retired=211 issue_groups=211 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=35/57 violations=0` |
| `spmbank` | `name=spmbank finished=1 cycles=200 from_fetch=155 retired=13 issue_groups=13 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=28/57 violations=0` |
| `spmrmw` | `name=spmrmw finished=1 cycles=169 from_fetch=124 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=35/57 violations=0` |
| `srd` | `name=srd finished=1 cycles=84 from_fetch=39 retired=6 issue_groups=6 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=30/57 violations=0` |
| `stall` | `name=stall finished=1 cycles=581 from_fetch=536 retired=116 issue_groups=116 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/57 violations=0` |
| `stream` | `name=stream finished=1 cycles=2893 from_fetch=2848 retired=1776 issue_groups=1776 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/57 violations=0` |
| `swap` | `name=swap finished=1 cycles=581 from_fetch=536 retired=174 issue_groups=174 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/57 violations=0` |
| `transp4` | `name=transp4 finished=1 cycles=1248 from_fetch=1203 retired=976 issue_groups=976 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=38/57 violations=0` |
| `unal` | `name=unal finished=1 cycles=174 from_fetch=129 retired=9 issue_groups=9 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=33/57 violations=0` |
| `vadd` | `name=vadd finished=1 cycles=197 from_fetch=152 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/57 violations=0` |
| `vadd4` | `name=vadd4 finished=1 cycles=214 from_fetch=169 retired=68 issue_groups=68 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/57 violations=0` |
| `vadd6` | `name=vadd6 finished=1 cycles=319 from_fetch=274 retired=102 issue_groups=102 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/57 violations=0` |
| `vaddslow` | `name=vaddslow finished=1 cycles=572 from_fetch=527 retired=17 issue_groups=17 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=34/57 violations=0` |
| `waypred` | `name=waypred finished=1 cycles=255 from_fetch=210 retired=18 issue_groups=18 order=ok gpr_mismatch=0 pred_mismatch=0 mem_mismatch=0 check_failures=0 class_violations=0 overflows=0 credit_leaks=0 cor_late=0 channels_used=32/57 violations=0` |

## Manifest of release/

```
7d0e6c974bae8faa0a1a4117d592f06fd995f22ad9dd6efa3219ac4dd3c4cf7b  release/kernels/addrhigh.by_instr.json.gz
1e73f2ec02268fdfbfb48c296eca80263e29feff469c5702fb22c581e29cedae  release/kernels/addrhigh.by_unit.json.gz
ee53c389974fe52dbf4c385d91bc6befe53aba6c043a1a20e00f13ef2494a6fc  release/kernels/addrhigh.ccvtrace
09307cc5c7f71733e6b62a9ca86baddefd39c1a2f9c5ba673877863c95342ad0  release/kernels/addrhigh.log
569f2e22883fad5f0956c57ec734e6afbdd4b8a854e50277425172d6c0cbd766  release/kernels/addrhigh.oracle.jsonl
67c756e09366adc3597079389f331acb1d060c74ce82eebd200991330b0cabdf  release/kernels/addrhigh.sv-hosted.log
aec9dde66249a6390233d980b20b5ee8b7f557a3c88909eae401b080bfb89cb8  release/kernels/addrlimit.by_instr.json
58338c06d2439cc0b8b390ca60c838846c4e2b247cd65b6048a32f78a47548de  release/kernels/addrlimit.by_unit.json
fb98bf3878718a1d8774dbc611dbbdac80952e840f1891c77ec6f7d384d36651  release/kernels/addrlimit.ccvtrace
f7526df3fa565733ddb130ad0d38c734a36ae164a936ad63ca119b816534416c  release/kernels/addrlimit.log
bc660b0b40359a2c5a2478cb0eb4950b73fd22db50ea76b80052bc195a1920f4  release/kernels/addrlimit.oracle.jsonl
a0753dd14fa5c72ff4da0e41cc702061da85e84d1ade7dc135caa60657081078  release/kernels/addrlimit.sv-hosted.log
10f790f623c1988a4a701b2ed1f204612448086208931a7456e0648c455e87a6  release/kernels/addrneg.by_instr.json
6cc01cc7db43eefe2161b7fe13797f4b45c7b10c95bdc3155e57503425c4b5c0  release/kernels/addrneg.by_unit.json
66fe93895419e62fd3c292424e693819bae503553e64c4bc92c6ed729179d869  release/kernels/addrneg.ccvtrace
e55d5493380cc3f7d650f4ab080463e33e164a6d27c20b453cecdf9090c0895b  release/kernels/addrneg.log
16f5b0707ae44492a1efd67bb9dd38a7e79a7bbd354fa9207b9e7d150ff2f107  release/kernels/addrneg.oracle.jsonl
98e6336ccee2ab2e538918c503ea296962bf3b341608e40e9b278ee42eaebc7b  release/kernels/addrneg.sv-hosted.log
02374ea079418f3f1a655ea457ddeffa01ba8b0ee058e3db8dcc62c684a162a8  release/kernels/atom.by_instr.json.gz
9e923d1398f6e5829356e7bd83ff6e932b0aacda197644c58aafe010a2b89b41  release/kernels/atom.by_unit.json.gz
a3dfe161fa4e2168d912f945b2476bf0fcf714effd993ecfc9bacbee5755ad79  release/kernels/atom.ccvtrace.gz
7308a3f8e5d007d6e4101a398709406bd7cc28c89923cc232d5fb4e9b6393b49  release/kernels/atom.log
504f5b6e9d25114dc35f2c70b21bb7b3f3c508c691de12dc0e87d12a74285361  release/kernels/atom.oracle.jsonl
c6e1e44e56d336664f95ecb0e1b40362a1b5e6d0c73f70b3ac36ca789d32b268  release/kernels/atom.sv-hosted.log
a5e004fa0d0e966487ca0235ff97349f095e98a16f5cba0cd53aaf85f46592b4  release/kernels/atomf.by_instr.json.gz
fa5e037ff1f4e418a0619e56982c1dedfd0bbf52807d337b3fe46d46d8366536  release/kernels/atomf.by_unit.json.gz
23c655cc0a276adaf82a0422074f4e04db1302e83b345737a4dff637b80d961c  release/kernels/atomf.ccvtrace.gz
1f3bd60863456af414dcd2b1fade3d4363eeac920e83a642c36c8a423f4ef60a  release/kernels/atomf.log
cfd1179edf4061a33ab2f75d7a6dec61decfe629000198189a7bfc2647b34238  release/kernels/atomf.oracle.jsonl
324f899995feadf6c078c4e448c67c6ec1839d6917707fea76e0f199170b59c6  release/kernels/atomf.sv-hosted.log
333b568f03f463c017eeb61a9c51811537de86e501dbe8d0b62014025798e93e  release/kernels/borrow.by_instr.json.gz
8542d52222d0d904073d8d2761ac039593c00407c6830c917021c7ce61ab60b0  release/kernels/borrow.by_unit.json.gz
c162f4ee979318135abee3d266de57454e5bb84ab973a74730ab811eb7e245d6  release/kernels/borrow.ccvtrace
c7b7f2ad6f9c3277d703991523782f5d9ba1d54ee4ae4c899de0c2c452cefc73  release/kernels/borrow.log
4c565e1ce0b3baee36e158694b32c8defb5cd662b2f9af75cb5d8c26cb1168ed  release/kernels/borrow.oracle.jsonl
e7cf0f7e21b42d4b25a5402b7081d7f8e467bda013365ea5df7aed1a846d226b  release/kernels/borrow.sv-hosted.log
fb3696cbb33cc86eebb27985b937936ffc05a5c7544e950ab8d518bec2a84528  release/kernels/brs.by_instr.json.gz
d479b2f89784ca28212adbbafe3c8ba676f2b27e1c379d7b4360b294a848ec63  release/kernels/brs.by_unit.json.gz
dcae433e5ec770eafe8f8de176cb5e74dff81f2342d0c58f9f7050cd86f73e51  release/kernels/brs.ccvtrace
df36baaf32c6218010962fbb3ab45b424ddc9f53062cee2397e8b0373f239899  release/kernels/brs.log
e3c1cb3379580cf1aae44e8ddc8e846ef6fd661a573cfe0a8d4444b18a14dc56  release/kernels/brs.oracle.jsonl
b4dad1dd89ed4288651f92c37c3deb1a9d6ca84b017eea85b3d8d01685c2da84  release/kernels/brs.sv-hosted.log
71b393c96127bd76bd6e66b9aa43b03788caeb82724463305f39ae23b09f92d8  release/kernels/byp.by_instr.json.gz
7ce318da44de79380454663beb5a2885e31185c420b6812d4f543277c33d4f32  release/kernels/byp.by_unit.json.gz
bbda5c96f98cb9dd2d97111c908d6197f421786dc5b298a72201b284c4f745fd  release/kernels/byp.ccvtrace
48b79124bf73a972263dceacc6d1bf1cd408275c49455ea728769352d864c628  release/kernels/byp.log
5a03dfa4f3603fef49f1e3639e74e34152ca3ca5ef8e41eb959f8323040fa2d5  release/kernels/byp.oracle.jsonl
222ce7e996a5792db502072eeaebff1b0ad048577188e2f4fde07dc7d413382a  release/kernels/byp.sv-hosted.log
13e3cbf958146f7ff0c301fd54aafc43257c36a3f012f01dcffa20f6cf8da5ed  release/kernels/callret.by_instr.json.gz
a46ef3fc39b8d93e669d0bca30501b3d21a4913c237f02bb69b4f909c799a018  release/kernels/callret.by_unit.json.gz
cf163011c231cb4f2be8dee15235150fe6e6ea11d004d585f1786a3d6911170a  release/kernels/callret.ccvtrace
35e5a27259f6d9344dfbb7e5a355d0815df0b524934d2846e0f51e942f0580fd  release/kernels/callret.log
9b1d1b50b527f732362f837250aa2f26dabf3e76e16a4794856ebd8f105635b8  release/kernels/callret.oracle.jsonl
44b194a6a5d7629086e01036bbeef884a10623cb4712fd775b4cfdef85596126  release/kernels/callret.sv-hosted.log
d956a6f9299ff48ebefd5a608626ce2548fd0f3e53c207846072a847e7a222d9  release/kernels/cas.by_instr.json.gz
e4c2daeeec45b77fc6e204c6ad44b0c0f893a3c467d245bf819bd140898472a5  release/kernels/cas.by_unit.json.gz
bb9ff9f0ca94c3a4bd3a5a040622b85870f2406c5f6a2bf198538c523acce866  release/kernels/cas.ccvtrace.gz
d9a5457366f363155cddb2372c3d9a5aeb644c71f921cbf1ad08c66006f1b5d2  release/kernels/cas.log
0ab31a9443336fe5d08e1a5fa5fcba3bc279b19022f7c5007908d39d8ef39536  release/kernels/cas.oracle.jsonl
f9f70e29fa46608a247d4ffc52f9a649d7cd7938a3d288c6ef51f19a713ffa68  release/kernels/cas.sv-hosted.log
81ddd4a0df7f12e30e19ae3797e639a3a2132854986e7039e6570a36a3f45af7  release/kernels/chains.by_instr.json.gz
eef450fd46c4ec4baed4f0d9d6cc060cdee949f76be6d3dfd6d74f743d66e957  release/kernels/chains.by_unit.json.gz
f0ad6748d7e0809133787f5d672363e8bae7c700f2aa200f9cd057ad8060fef7  release/kernels/chains.ccvtrace
61f70e90953c996828ea1479334a5984d23ace060a20af8b35be0f15a7814837  release/kernels/chains.log
26a4cc5c5524c7219d8706c2582c80357dea60be9d6ffdec99dac7d0365e2264  release/kernels/chains.oracle.jsonl
9a57e9eb7e94bad073e0c0aaa47fa91672bca3367e23563067076c7b5a18df72  release/kernels/chains.sv-hosted.log
fe4bd910eb77be249ac90f3850bd8000ec5fcd5052fae321c3c3f63f470f1a82  release/kernels/coll.by_instr.json.gz
75884ddc12ea60a14764517d6c9c2463fe7a33073ffbca3cb3b76b3876bf3c79  release/kernels/coll.by_unit.json.gz
b75fa7bcc42e58f6bf4fb8cbbe71ed872b553a772affc2eb2ef51dc12c1a52c5  release/kernels/coll.ccvtrace
ac53660de18ff889f7790bca6279d9910f42a040330a5b58fd71eca1d5a039ef  release/kernels/coll.log
dd718d23c88df5dc7d92b055d8542865aa0e029118486af127312a8a578cfcbc  release/kernels/coll.oracle.jsonl
0251201a08f5ea43d0677f4ab044475eb30384e0889aecb15f5472429ab94e8e  release/kernels/coll.sv-hosted.log
7c92d440012f1f4c709e10acf458a32c78a1e7a959d8cafdbd800cdfbcc71cae  release/kernels/div.by_instr.json.gz
945fdc8e70c82aa1535d3520de0b7343bb65df88d8e96cb6a0053af11461e12d  release/kernels/div.by_unit.json.gz
b81c1ca02776fe300c220626c318e256cb5bf2bbc9d75de90e7c1c5760adab79  release/kernels/div.ccvtrace.gz
d5234d4ed316b8f7fcc8b72993be13589f78fce7286270d7246fc17d2b547485  release/kernels/div.log
71a567b85cf85622631490187563de9a5661099c78a590adff4ed0a0c3d24c16  release/kernels/div.oracle.jsonl
d17d7b7762657f00165b9e3334e425ccb1570e938a98dfdd4dc97e07e997eaff  release/kernels/div.sv-hosted.log
8a19f4ae98047afc816a0871f98cbc36c2957074fc455c78e164a4167a62e214  release/kernels/divchw.by_instr.json.gz
98fb24bd79571f5bb07f8cd6f5ee163754e3801e25132eb8e1c99360f6906317  release/kernels/divchw.by_unit.json.gz
b586c3d04326fe6df68acc9c5ca6cf0ef96d2f691b57c37141ca67ab39ee0ada  release/kernels/divchw.ccvtrace
7cdf509fde5569422a71f28550e0fdcff45398a536361d418fb5635644e4f408  release/kernels/divchw.log
58a541797f7a2df0a1c7528ae6a3edec212db90c7d3eb20656806f38b5c10b3d  release/kernels/divchw.oracle.jsonl
4e464930686a009928fad80d912be8fad2881daf526e497bc9a994bd70bad37f  release/kernels/divchw.sv-hosted.log
50e2a5b90ea47c9a5efceae50e6775792d9307ac0c10051484a85ec7e2582a7b  release/kernels/divtail.by_instr.json.gz
d57c5316ab0d58222d0706a590e2cc7f75eacee8ecc7e271bdb3ce87d8aa5f99  release/kernels/divtail.by_unit.json.gz
5db310f12b0ea5237076aa4affa858bf2bc3097f50a0839ea0a00caeb3119107  release/kernels/divtail.ccvtrace.gz
9c1f0d123890baed1339c6051fada2c995eb66403958f663d7aad6c947ce6c54  release/kernels/divtail.log
75f11a75c9b3b336e446140af4579f05b46c363a76b7aab3ec88154a07ba097d  release/kernels/divtail.oracle.jsonl
445e6ae61b6be6c92ab43e5053d2c09c6afae36797403b26bbbe499ea6106741  release/kernels/divtail.sv-hosted.log
8526efa2c1e36430d2e9fb414fce2c2c91fb62ef86523f8fcda1c81adaa02498  release/kernels/divtail2.by_instr.json.gz
8e2d18a80782de3d938f9baf3ca7a64e8dcbf0094d97b34d994eeed7b6b6d263  release/kernels/divtail2.by_unit.json.gz
9a1ef360b426a8c302e5fde8d127d250be1a538dee116d9807906aadebac4152  release/kernels/divtail2.ccvtrace.gz
f6161e59b297a1dfa60d0e70c275aa1044b368766b17adc721ae6095222b1ee1  release/kernels/divtail2.log
b2db6b05eb6cf4a0a7677e31d0c6c2952d5cab49d353f0bb1883fe0b2a20ed14  release/kernels/divtail2.oracle.jsonl
cd6c9b32f6bff193c9a44fcff9d02ed60e556708dec0b2b4062ac7c14bb4a1b4  release/kernels/divtail2.sv-hosted.log
f24d2a76d6344ef554aab06d6368764f48ecd37037009ee98a17931be06b7670  release/kernels/fence.by_instr.json
8789af699233700e37efa7bbf143fe1a837d290cae28d0dc1e1530c5486422c5  release/kernels/fence.by_unit.json.gz
5c02f264dd12234a6930f60c2b8e6694eb1e07804f1c25c22018e2008b8b2865  release/kernels/fence.ccvtrace
f4c848a7b02bfc12f048c75dbc874360bbc4f618f131269384bb315928297423  release/kernels/fence.log
d1d40317f6cf5bfb430cda1f9c0ef676609e59cabe2a11623c42ffbeca93142b  release/kernels/fence.oracle.jsonl
aefd88ee4055a3eaa5df3afd5832f8234d99d163a7b2d503b0d570422f13f691  release/kernels/fence.sv-hosted.log
26305ed61365c850f00d28bdd192d06bac154a39e3e9d500e2447145a070d6fe  release/kernels/gather.by_instr.json.gz
84655d74c2a6e54292a406a85c9b687115cc87e163fe160bfbcdfb05a9b3d4bc  release/kernels/gather.by_unit.json.gz
77ce318e04f4545b4c59c14b217e087f8289a0ea970838d44f79b465997bca5d  release/kernels/gather.ccvtrace
e9c9f9fb00ea30660a328a9524a242fe36caee1cd65bbcc53e50e46b6bf1ffae  release/kernels/gather.log
0413e781d8d6ff578c64eb1f800b7931e66f676d5cdabb97b94a4033e6037662  release/kernels/gather.oracle.jsonl
0b65f35c5e24d31be531623f4dc5caa5b6d019a08f4b4391e201fe11d851fad0  release/kernels/gather.sv-hosted.log
d2253e2af4b23958a0af76b08b7380520907045afa51934ec66f5d15f6678684  release/kernels/hit.by_instr.json.gz
daf9012cd4e2101898ac0bbb14d59aea8f5f174979d9154da77cdeb02b06cd48  release/kernels/hit.by_unit.json.gz
4df7ed428b3f014a046d76eceda0a36285f34c73fba9932243f08ce0fc568ab9  release/kernels/hit.ccvtrace
94f21c57956ed9a2ff3cda9e3e337962b3a74a28dc0fba2d14904a8bdb7aa108  release/kernels/hit.log
7ba9603e0088d9164de6528f16ef6a7fa9ce5821c8c12b52cbb3734e39b9fd52  release/kernels/hit.oracle.jsonl
54f12012db69d114f4cbeb867473883a431e339a8c3b26a22141eb05a480d70e  release/kernels/hit.sv-hosted.log
4a76c74926d4d0041486feb3a82301bb4690b9d1d5e034b4e71fbf174eb51144  release/kernels/lanectx.by_instr.json.gz
1f3210de1b6111876b54ac781882fc1fcc961a72ed5657357e9fd360635179cf  release/kernels/lanectx.by_unit.json.gz
ee00149cf93be1af259e5970a0e34a75efe1b81058cdd03109640282ada424f8  release/kernels/lanectx.ccvtrace
cca9703bbc53a1fec871653c114880bebd116210aa1a09807e533d6a5e013634  release/kernels/lanectx.log
888551babf540db8e3025b82e65ca655013f93eba3c8a65689d069d52a7e6039  release/kernels/lanectx.oracle.jsonl
c49243192f8f8e0063b9ec3bb697dd3eded3490ea4707fe15b3af85c50d2a0f2  release/kernels/lanectx.sv-hosted.log
3f0f585f5782dd37a66df334a4749c974c54ef993ff53b868c6bdeeb1f9872e7  release/kernels/lanectx2.by_instr.json.gz
c7232c478a360988e36840f3bc8ab262eca93e0a1229ccae3977fa44215a8781  release/kernels/lanectx2.by_unit.json.gz
f2c0bd0bc4560d278db6e51d56848ec4a171810a7672ca64417d8a6e1024a9a5  release/kernels/lanectx2.ccvtrace
1702332df9348ad33d6d06c42eaa5d6246eaeb1aa4bff81b08d012a193107ac8  release/kernels/lanectx2.log
45c13056dff5c73ed0c9ece56cc36f929bf335322193c7d5eb38710b1d1dfb02  release/kernels/lanectx2.oracle.jsonl
7f275449097e124417126e1d37839ee3bd0eb0fbf5d284255b033def0e2f7806  release/kernels/lanectx2.sv-hosted.log
5b1f8921e0721ea82927b6e7a8c45277677dfd9bcd04f6d49f6316e9bbff57c3  release/kernels/late.by_instr.json.gz
89c4113cf9865f229b0e525ddf4ffe3f9eefa405707c87d7c8c6ce15a1f2ca61  release/kernels/late.by_unit.json.gz
477cab3cc5fbdfe78bdc1061c03368e512ba351ba7d6519af2a79d8ba219c8a2  release/kernels/late.ccvtrace
a67695e45ddb120f009adde484a21171098eb13b803bb0e1231f6678a32fe3cd  release/kernels/late.log
86084f6bd747a2cf32acbc0ebd96ebd3e4ef2d8d9e21be49e3ae49290d7927f3  release/kernels/late.oracle.jsonl
600fdd705c0ecdddc91d424ee1b6b6a1bb453568bc16d0615796378b629ac5a1  release/kernels/late.sv-hosted.log
022d4637b1b8c70f2e24bdeacd484eb1c7d5a0f05695d64ff238e88d1dcf7605  release/kernels/ldpar.by_instr.json.gz
dc5a0f4eebd171dd3de8e40ec1fefe3a826b7f3294adf78f4e5b5fbddad28f97  release/kernels/ldpar.by_unit.json.gz
fde7ecf612e114dcebe9aea9bdc45f926d30a7de36ebcac0fca0e328fdb5fa2e  release/kernels/ldpar.ccvtrace
1be2c16f3643f9fe257eba50ba25939d3e67e5ca5fa4ff8d7b7d15c0a38e64c6  release/kernels/ldpar.log
8ac08538e9c807637babd61b31e340f7461878ada31f0c0b83cd66331cfaf486  release/kernels/ldpar.oracle.jsonl
543df2cbdee7ba3fc394c152644f698132870ae3baf994b3b9b4926835052a3a  release/kernels/ldpar.sv-hosted.log
02b1c04f972d4a2b89c9056987a9da428cc4959c871a9bbe7ab5af2b3c136004  release/kernels/lnorm1.by_instr.json.gz
1df9bc0b78648ebfb264d7504b7beecf8d563c5918a93d044450183779c1eb66  release/kernels/lnorm1.by_unit.json.gz
12f88cf426031a93afd9396e44b8513350488699d8069ba1c199baf390ecab60  release/kernels/lnorm1.ccvtrace.gz
9f94b4b4162a518ce3334ff14c206bd76a3e1b03e333c7fd673f64b618e4dbfa  release/kernels/lnorm1.log
a8d85811af988a1b9fc00db1517300af3d93ec8e589e403d3b9113fa9e0ffc86  release/kernels/lnorm1.oracle.jsonl
94e1518e21a9fa90598cd2d0d1dc2adf4eb8dec751c423b8232c9c96425d235a  release/kernels/lnorm1.sv-hosted.log
c663d7974ceb27d326924c1d6b779838c51606296b1d4030859c8baaaae5b002  release/kernels/localsp.by_instr.json.gz
d63fe24722eb616c3c3bda77d0881cb4df7b438a3aeb9763a035dc9c67669508  release/kernels/localsp.by_unit.json.gz
b035b384beea98560915202d75723857855cb38d2193f82ff663568e67cb1a74  release/kernels/localsp.ccvtrace
f3f48ee9441bdbd9a6ff0ac0313a59c1052a6b0d3aee9b462380d7548d3ff27a  release/kernels/localsp.log
55e3c9f36e7f7d38c0ddd38903aff4bb4509ae862015c592e6b937ea258042ca  release/kernels/localsp.oracle.jsonl
fd3b14de1be4ef735c3be92af8d3ed29385aef08e496aadcc5e138929baedcc4  release/kernels/localsp.sv-hosted.log
7182f5a9cc3a97562e90e96acea282436e58473dbd8c993f09e578dc917c72c5  release/kernels/loop.by_instr.json.gz
0619ca0a40fd8f4d87f62d0d6b3a60539abcec11e8202b28baef2e1359e66e6e  release/kernels/loop.by_unit.json.gz
f409c7cab49ce7bbae67ef14a1fa56e2e153961ffdb19840b4fe67112158faf3  release/kernels/loop.ccvtrace.gz
dcdb23c4937a60a0fd6ee1a533fe899c1f0c7c0e623aaade4dc876081a0e5846  release/kernels/loop.log
03ce5920c06c93e93516d8e53c3f7169f14e3593de204eacceffc0b8a3e32016  release/kernels/loop.oracle.jsonl
d38cc576e084189a9a46b784f2cd05deb920f94015286e68325f628c302fd2a0  release/kernels/loop.sv-hosted.log
9926b16ffe05cd4c23606064b187a31ea538045f8a8b7db6ca9fbf0ae8f86971  release/kernels/merge.by_instr.json.gz
88e6616625a1fc9d6a0d1a710c32df10fe6a8af89f78eb8d04b932c68f885198  release/kernels/merge.by_unit.json.gz
16a07404e2ac320f4a41c6090712201a670d5820c1fec3fa9b2e2b1f5ae87489  release/kernels/merge.ccvtrace
c4700baca1c29bb820fba18a1099c17040654be72e62234ed8453cbe2ae07b31  release/kernels/merge.log
f96d28815f8756b1f5a45ded53e6170883d2dfa10f9eef0d14b8050b1318164a  release/kernels/merge.oracle.jsonl
d261c731aa346b7ee15fadfed416acf572154f0221117e3469ff3ee1f5242168  release/kernels/merge.sv-hosted.log
8ba3a564d379be2010b9bec1d21e602fd4beaf9f0ffe613404154fcdeb50808b  release/kernels/missrun.by_instr.json.gz
f171b4fcfb21048ed76946215c33ec3e1dc8dd4dcf8d7bfc8b4692b6d7e099ba  release/kernels/missrun.by_unit.json.gz
9d0ceaeb4b9a78d5a27c82422ad3e30b80114e0071a78bc0fb8823a5774fee72  release/kernels/missrun.ccvtrace
98e59bfda46e014818d160f001c12f3b806b09306bd12a0fa03fa482bb0c2a42  release/kernels/missrun.log
531bdaf281e5590774bd2775427f25e4cc0419cf8e3d5b6999843ffe9ef87258  release/kernels/missrun.oracle.jsonl
d573f355c6cb396cbc2527afc41b4f73c9527641873d26b0bcc4f1d223cbf29a  release/kernels/missrun.sv-hosted.log
c03dae051301264b8d4bc2668cd72ddce33ca4765990dc902cfcc264bfabd4de  release/kernels/mload.by_instr.json.gz
45a45e6510d167a7ea7c97576ade8fd181a79ea1728b2f1b4721cbfe48e93a6a  release/kernels/mload.by_unit.json.gz
fce670abc969a8e1a89091ebc7b748e9c4e6b7627c308b4ec33577ff08999870  release/kernels/mload.ccvtrace
df599f770dd39564c0c7f3ec290f879883871e933b046146379bf4d56b754344  release/kernels/mload.log
8000e477b9a95dfb9f0af964e8346acb9d36f1358fd06ffc4ff7cf599d2b8868  release/kernels/mload.oracle.jsonl
33fb73b8867bd46c1e33d019d220cfc6c0531a79d6d102651b7009015759118b  release/kernels/mload.sv-hosted.log
0f8edc276193fbebf3929cf7452794234a14665c4ffb78ceb2f8e7a09094c2b9  release/kernels/mlp.by_instr.json.gz
ca9878f3ba2d0d21eb8b59dd9f5b4bb1a8ccf5471e64c07f665a602bbb23dab0  release/kernels/mlp.by_unit.json.gz
aabbe2d228540431fbfabfefb01edb6413d767c56c3b40a31175a3a727cb1dfa  release/kernels/mlp.ccvtrace
b701f50fd473e912acb67192677e2dcf083c7ec4fba97a819c9fc674e48235db  release/kernels/mlp.log
138d282f88d56c8ad648a91af0a983254b55d9fa22942c00d47b327f516a6e44  release/kernels/mlp.oracle.jsonl
b6e4c0e34fe01e4af5ed500163a7532e61bc0ef1933bbd2ffe6fd337d62dfa25  release/kernels/mlp.sv-hosted.log
2b87a9e84a99fbbb2e6cac1e89c186badc2cd8ddb9d3ad449943d480096d5ba6  release/kernels/mwmiss.by_instr.json.gz
e3d1cdea81c124ba3086973dee73fc548960468395246fe4cee4e838b18c6c4a  release/kernels/mwmiss.by_unit.json.gz
13a266361dd30c6974bcf1d0d4e2f4ae141386724fb3249b211b2a5ee9fdfd49  release/kernels/mwmiss.ccvtrace.gz
7ea4538767215cc3157b1692752739f851a0b4cc83003603c080b6def831cfdd  release/kernels/mwmiss.log
8abe8e8997456a2a6711ee72da54d854b24e20abbdab28e4b7271c0d28418de8  release/kernels/mwmiss.oracle.jsonl
bff4aee40d464ca46f27ad3d2f07294c77686aaabe230ab2d5596e3dc5296521  release/kernels/mwmiss.sv-hosted.log
bfab918fe777ba652fd7d71ca2d80a1ca480c543b033fdcd62c3a2c55cbcf1af  release/kernels/narrowadd.by_instr.json.gz
f463cb35c7ce7be35ce1d25f711b5ce395ae72ab9526ba3e1214f4ccdb0112e0  release/kernels/narrowadd.by_unit.json.gz
f28e3975ed6765fad75d165d78d2e08e1bdc16793f7bc75da840bb5785c24931  release/kernels/narrowadd.ccvtrace
8baf0013a596ed71dba50b4e90c0ac6c59556d8b697f982eb871484738fc6db5  release/kernels/narrowadd.log
40a2cf629853dd404bb06b4a07e35abde3d12efc13f26ffe28f923daf2994574  release/kernels/narrowadd.oracle.jsonl
a22c356e31ea3cd36c19dff21ac0e4d6de256f328746540c83f7813d88c723b6  release/kernels/narrowadd.sv-hosted.log
856481626cf95a8e00454eae74eb25fd0581bed0070e32e3531f371f38f5b8a8  release/kernels/pgcross.by_instr.json.gz
aaf753547f1b0797288bce23dfa1688d7f8db652d5e3255c34880aa3ba758727  release/kernels/pgcross.by_unit.json.gz
54901fbb1cc15bd57a2681cd600ddb77fdcf895c3b6d72d2e6d82c83eaa77af5  release/kernels/pgcross.ccvtrace
767586874f87e75d50749d579321f0e17d5c942ca80dcd8362a0d564a0da073f  release/kernels/pgcross.log
58aba9ba5ec6a72271191c0249014802cdc7e4470d27491f499a077f17ecc039  release/kernels/pgcross.oracle.jsonl
e072f5b04a5b4effd1fc14e43cc49fd339f941799e9ef0ba100fa6bef6cdb486  release/kernels/pgcross.sv-hosted.log
894ee2ec4c8463076003ba31857d5168555b708ab56c4685cc914bcb490eb871  release/kernels/pguard.by_instr.json.gz
ee25d4fad44a58aad09b3d227df553aede01a19c10521884afc2fe37491c4e9d  release/kernels/pguard.by_unit.json.gz
4ee9faedda0731709ad49a6d39c5ea1fbaff73d71393d529e39ccf5b07f3143e  release/kernels/pguard.ccvtrace
c2761ca3e95448f42682ad7315372a90100d8599b5d49b3441fdd590204ed656  release/kernels/pguard.log
690e56f1cb8d97cbf67124b7dff3ad0a90cb8981814cd1709cf0cd0e035b3bd9  release/kernels/pguard.oracle.jsonl
a357194acf636a18d943601d03176c1d07e55d6d5d529db23b830475a1861276  release/kernels/pguard.sv-hosted.log
3dc4056de3a678d25565d95ab07892fef38935f8f3c4da195e3895aa53293138  release/kernels/plog.by_instr.json.gz
fd12d963d8415ee5a8f835e39a804e4029b790b831669150058078a57668e9fe  release/kernels/plog.by_unit.json.gz
e8bbf197bd772c214ea56a64eaa168c48dd5567c595a3865d1b48c638c317196  release/kernels/plog.ccvtrace
7434c0a2071260c9e10ca207a1c6774b10a0dee5e6016dfa42d3ec84caf5d1be  release/kernels/plog.log
0c99915e2da60f4670da00504a6371d7d17701d4431e733a3ff8fa98a2030d6a  release/kernels/plog.oracle.jsonl
186df314c3861ec592d2d3de943da340a6058becf426198a3a572a67f46b4aee  release/kernels/plog.sv-hosted.log
2a94a19e56a898928375e1b70d3c5598ad65a35839043559d717c96d72124bb4  release/kernels/pmovdiv.by_instr.json.gz
5dce232bcc55019b2d7fab3e8ef3e931bf97bc54ce6d47811671317636b6ac50  release/kernels/pmovdiv.by_unit.json.gz
c738ef1a8aafb2e2961378ffb44b60776e1aec6b52067efef14fa332b46653ce  release/kernels/pmovdiv.ccvtrace
75f5b11a5486597a248940d2ddfc7905016aaa21aadc390b33724f52a2e58475  release/kernels/pmovdiv.log
7bc646cff6166a51bdce03d7c1b7209e871f0a91d743083a9b910a80bcd0b33f  release/kernels/pmovdiv.oracle.jsonl
b09077cbb0e274d9799c73e5f8a5b00b835f06fcb2b389a2ebfb721a4f782903  release/kernels/pmovdiv.sv-hosted.log
99b27b516cfaab243c0d4a4338a344f947889e398ad5adaa439c444a17e764c0  release/kernels/predlane.by_instr.json.gz
4eef2bbb43414c33a6611ae42319c15987fe4ff88414672a7cdbd8daeae9496e  release/kernels/predlane.by_unit.json.gz
f3aba85d8348fbb0683aa6025c4e8874d07d1f528d9cdef4b10e30d2bc08e5db  release/kernels/predlane.ccvtrace
d49d5af98afcdd406958720104dd1054016ae78a8822761aad2a88dafb1a37a9  release/kernels/predlane.log
c45f4177b9e84fc8a6e36b13534a0c7636eb30a3f8531847100ce5e23bf404b1  release/kernels/predlane.oracle.jsonl
1c66adbbc95bf55a05f2673c8ce9281a2547a6880297ad29f2834199649612cd  release/kernels/predlane.sv-hosted.log
7716e588666120bd65d4710cee65a001b3972489276d0304d7061cf5eb72da05  release/kernels/predmerge.by_instr.json.gz
9aa2be0c52762e6ca457c85728265039e88b3c414abd5aa22b6b28b9590a84db  release/kernels/predmerge.by_unit.json.gz
3ec7be0af1fdeb74e2ef0cdd9a4f568b08fd15ce35023e6b751f39b6483d7e2d  release/kernels/predmerge.ccvtrace
369f41462bdb368fad715e659471f383497aa62358bf88c80b6dbe760c3e22c5  release/kernels/predmerge.log
6c737c49434bcd08e3e0814c8b1dbf15c586ae74f7929ba3148ddcee2c62c845  release/kernels/predmerge.oracle.jsonl
2239d7431a1d63bbedb0e8711a1b66ab3ab0ef5045670248aed0dab35baac5a9  release/kernels/predmerge.sv-hosted.log
26670e153bd5d2c8a8f37480769be1d40657ffb753f36e23cbd15658c5bd2452  release/kernels/predspill.by_instr.json.gz
3e1853aa2d7d5c623858f43a75b79c1cf92997c0885a564461ba500271247d46  release/kernels/predspill.by_unit.json.gz
75d3c71a729e0ae35f42077622692ca6fdf495a915ba247a2dbeb1e48150733f  release/kernels/predspill.ccvtrace
c0bb8a632750bdfc78ae40b0bb7be3470bed583f359c98fd384bf91154a9ae67  release/kernels/predspill.log
b7c84c6478117ffa0f06da0e6ad1e4628e2683426a7911080810e78e06a5242e  release/kernels/predspill.oracle.jsonl
b3e9605711d373ed6508405779e46607aa2cd678a0d7f2f4ddae0c8e42850baa  release/kernels/predspill.sv-hosted.log
59bb85ba5a6ad61d23d919c9a05de37f6653cf93fdbdccd3ca132eff8d714a10  release/kernels/predswap.by_instr.json.gz
de258c8df099529a78c22942c106d57b67a9b4870754fb85d8fb1482c9a4ecaf  release/kernels/predswap.by_unit.json.gz
0c2dac23ac3fcb89e402030f12f68e996dcadddabb05d2d24c1de094794311a9  release/kernels/predswap.ccvtrace.gz
94527a86da1b64063055034be12c10c3fcc4cbcbadab57a4bdca02b0b56cc0b8  release/kernels/predswap.log
a6d4f7ed517553816d889c7c9eeb6bcfd1f6c973fbf682ecb69f3c2de619f7bb  release/kernels/predswap.oracle.jsonl
9df08a9a975520658258c78a5166840eb5d3657304060889517d83c882d3ff5d  release/kernels/predswap.sv-hosted.log
fe7d2134c06d736f0dea6bbd746a33f2905b2660ab490cf38e4155f8d9071ad5  release/kernels/privwin.by_instr.json.gz
a02acd83f8f5a2aa9d4463697831f52f39f9bbb12cc4a42669a78a23b55e8c49  release/kernels/privwin.by_unit.json.gz
90f9a7455c0baf291e6f440d19109296bea7b8a738f2e246d9762f7ed5ae9ef7  release/kernels/privwin.ccvtrace.gz
567fbebef5cb5a85edf1977ae8918f6a85d212381bf3d4235808ee7edc5fb495  release/kernels/privwin.log
861f686fc4480363472908d679d8815e8c957d768e7ab32c826930527b0fb7a8  release/kernels/privwin.oracle.jsonl
0bbafd018fe9a7bea47907c852e7f1b170f94043961a7efde69dc5a113454361  release/kernels/privwin.sv-hosted.log
35f6858951941343fc324b8914e95813f117c5174cb12930000504cd715b7162  release/kernels/provswap.by_instr.json.gz
2da90f1487fb0e1fad9c432e13f093792f0c93a766e22b919b0da1c87a6b76ee  release/kernels/provswap.by_unit.json.gz
9a804bd11461e2a812f7bececcd6eabfaedb10ed44f4a651a980519d4ebd3832  release/kernels/provswap.ccvtrace.gz
527a188be04e143f0a9435ad3328abbc40817336154225add199e1b633880492  release/kernels/provswap.log
c9c32a793d54cc7401477f582487f7e8b345b2669a75337b8d6327120d98e5dc  release/kernels/provswap.oracle.jsonl
2233e11a49bdab30e939a0cd6957f5cff14b3126c9131e0929ee267d6d06a3f5  release/kernels/provswap.sv-hosted.log
0f71a740cb030e45a3859cf61c7bc44dd1cb8c4fc6203fbc1d031123f9fcc27e  release/kernels/retmiss.by_instr.json.gz
337f65a8c1be14d20670bd83bcea3e0cae985d50b7850d72640c140ac71b7187  release/kernels/retmiss.by_unit.json.gz
5daf7008ccc7ede338012958f8b1c4356bb944940a08be1ea16ded9ab4d60ee3  release/kernels/retmiss.ccvtrace
48d7e7a85ad23038cb797ee988db445919e98af429c4743b2f89e7d92ba2bd92  release/kernels/retmiss.log
e5ef8538e838c6cff7febfc679dd091cf5e002f82d34f1009b1948ce22bc3649  release/kernels/retmiss.oracle.jsonl
70a0c878190febf0d263e6d7277c36f1b3dfaa020b99bdb363a165fbbbaa5149  release/kernels/retmiss.sv-hosted.log
a1771922115869c41d3d71a777258f8fc6e9fe095da6796b2ee68e8e909a5487  release/kernels/roconst.by_instr.json
1911e04e2ec95b4c8224e12b34bd664bf641a7e643750fbfc641b6586e861c67  release/kernels/roconst.by_unit.json
a8fe42d48db6f6910bcdacf48e42cf6c117e7ea9696ba8f30c9cc64f8063a9f3  release/kernels/roconst.ccvtrace
86a40bf2292b70f10dda06d49b244f5e2df7d55cae8fc4a767bc0c4678898700  release/kernels/roconst.log
8087c0671de620162881aecd38cd6114b78e7be6bd71201e3ec02c9a2e2e750e  release/kernels/roconst.oracle.jsonl
8dfb1e1f22734cd21650cffcf15336634b84bba21ba8b54e45c40bd269a6e453  release/kernels/roconst.sv-hosted.log
d7978a58a9ed70a2859d2e237a1c2df9e1074d1aa9de5fdac2bd9e9e4e2925d4  release/kernels/rogated.by_instr.json
19d9dca5f4eb4b7774aa721a405f33f299e53045266456ed9915f944d7858570  release/kernels/rogated.by_unit.json.gz
639e5aa87836c9ecbee582674b45dd4dbfd620120a21851850be5588a3cc210e  release/kernels/rogated.ccvtrace
c7c28ceb3d9f8ff10d0a9c37db3a3e7247daf78af28ba705045e412519a05ada  release/kernels/rogated.log
7cd02bd4cceec5a044d6b4d6a80df1e68ed0ae71b0b2a953143636d5b809ea6c  release/kernels/rogated.oracle.jsonl
a2fbcf109979b988decf560542f2093e5bf70528dfca83fa70be70ba18c6c3f8  release/kernels/rogated.sv-hosted.log
cfd987c2a2fc1da97e3fe7058b61c055847329394a1a64b3d31fa76d8ee12d33  release/kernels/rokill.by_instr.json.gz
9dee3fed48129960af740ddcf589cd9167b77adb047a4cbf9c30c14a7a711326  release/kernels/rokill.by_unit.json.gz
15c7a831472aa5827cc7b0773c52e48619e1f4f2807c682b2100cb4d8d34c5ac  release/kernels/rokill.ccvtrace
4b76fc3b17a30e254f4916f486f0972c2a617281d11644621234a7b48b84efcc  release/kernels/rokill.log
94efcef96af469a512d346ce61623980fe86383188eaebd55120f716db596f14  release/kernels/rokill.oracle.jsonl
5d23c002b6916f627cc819ae44c953d6a3dc92c08f15aa50c20c7d835407445d  release/kernels/rokill.sv-hosted.log
d1386b0ac03e9d1cb85fc06f36f05a1d86f068e2f3cfeeb3bc03d6db753c7608  release/kernels/rokilllane.by_instr.json.gz
73f2356ff1a3c301d00764aa3e988fd7648aaae8e5678381b65274e615668a49  release/kernels/rokilllane.by_unit.json.gz
f2aa9cbe783c2298f7fcd96d2a829ad6d708bb3f6a21d30d82a5f9352a00ba41  release/kernels/rokilllane.ccvtrace.gz
6492219305bdace1048bd802549b5845062aea161b0de2eb7747ba56a2ce4c8a  release/kernels/rokilllane.log
f5ca6e666eff2f44894df74a291b43b3c0e7be0a63a47d795fdefd7b22016f45  release/kernels/rokilllane.oracle.jsonl
e68b576e0d6cd90348866f4c64bc8258fa6becf9dfcb03950bd71277f0d70f15  release/kernels/rokilllane.sv-hosted.log
fe81a58560151c8ff253f74922ca0066dfcc0d03b906cc7699ef32f75adae23e  release/kernels/rolaunch.by_instr.json
e67038adcabf20bc2e751707128a879d3339930fc63ef2663c138c8c777cc1f7  release/kernels/rolaunch.by_unit.json
cdb1bfcd866ec71dc9af6efbf59373b10e5aa2fc42298fc5040b4fd17cc1af99  release/kernels/rolaunch.ccvtrace
68039177e8c659ed50b5df8a78b26db981ed81b653df41f8249de026265e0fff  release/kernels/rolaunch.log
e7dad585c3e70615de04330fd03f4f282c29a005dc1732a35655fb261d51139e  release/kernels/rolaunch.oracle.jsonl
3d7f62a237671d3808d1e659c43fdd162f8fec1baed0f848d5faa04dc39aaad6  release/kernels/rolaunch.sv-hosted.log
a1771922115869c41d3d71a777258f8fc6e9fe095da6796b2ee68e8e909a5487  release/kernels/rolimit.by_instr.json
834d166bdce92e84d3a89118d140234361c0f1c512317d391a7933a53c2f45a4  release/kernels/rolimit.by_unit.json
8487cd38afe795eabcdfd8fcc9cfafd2aa0ec4e072138f103bfe7d19e070c21b  release/kernels/rolimit.ccvtrace
2fdecad986788270ae786c97b6cad472c4bf8b702993377b8281c9056019ac3b  release/kernels/rolimit.log
1c5bc0cb8e8b2e69505fb5a551a16d5d10c56f232b88da7a27e336ad7d962de2  release/kernels/rolimit.oracle.jsonl
4cb6a51cab14dca20a774e030e14514fe9335c6b9132aab6a9e09eecc3a92f86  release/kernels/rolimit.sv-hosted.log
f39fcd7361014e4b9579443752892a1b511a068d3ebccbdcce556fb5890a4b1e  release/kernels/roload.by_instr.json.gz
0f9b6a535c07f49cb0bb758735f562187c51998f8a047055ff5d23f17b6401d5  release/kernels/roload.by_unit.json.gz
de3ff32f68ee1dd96af133b5b89789ed1f717d37f3a7177f995dbc3e89d22d14  release/kernels/roload.ccvtrace
14038dae031d7c8ac81c87ed57d8250aef796cb9812f79c5d6fa4470bb076c81  release/kernels/roload.log
f7c1309cc9764769fb5803f6fd0f2f5e1eb418f2d23fbe5e17cf5f9106869fdf  release/kernels/roload.oracle.jsonl
881c3805078dc1f2ba376a14c4816d852341e7216deb8a3eb0e9d62250e6dd87  release/kernels/roload.sv-hosted.log
06b475af6985c5e836ee3a1705232a3729d7786666ed2f906e2d69563ef01b1e  release/kernels/rope.by_instr.json.gz
f14dad9e90feb2302f458007c315bfa966588ff559e6f7e79174f17d22bb6f29  release/kernels/rope.by_unit.json.gz
3a4a5535b7b7d8cae40c2dab79d648082fccb903a94a29e8148894d23af8e724  release/kernels/rope.ccvtrace.gz
8c5aba880c75647ed98be40d4ebf3c5946e58e838ab09a44065d1766ecdaa614  release/kernels/rope.log
d55f9efae392dc8877c102c01c0810e7654b666b6ede386328108164c6cf88f3  release/kernels/rope.oracle.jsonl
f011152f6c539953a8831b9506053f65ec920634fe35188c5146c6b1b2002057  release/kernels/rope.sv-hosted.log
4cd4679c417cced1fec1cf59306473b5742fddb0a78c709d065c9b838fcc1882  release/kernels/ropediv.by_instr.json.gz
eb49b04aea5ae55047bd3141ba26d02ed1ec458fba6fe824ce897c00e7916c03  release/kernels/ropediv.by_unit.json.gz
0dcc94b7048a9594e027650cb85303a80754cc7b05e980e4173ecade7f359f71  release/kernels/ropediv.ccvtrace.gz
36dab725e2a242a5803c22bf5cdc0637880ec09a99740a7d6494615ab141f0b8  release/kernels/ropediv.log
10c0ec6ec18b7b44638c790033109198c079d07c1537bf193353ccedd00a920f  release/kernels/ropediv.oracle.jsonl
1a2de7fd5ea0a59578d93154c965d3f33318726a69118150d54a64b1b03a91e7  release/kernels/ropediv.sv-hosted.log
20c05108640c53db6cd8acad7f89dc2fc411daadc247d66cc1ce4262643f7ed8  release/kernels/sel.by_instr.json.gz
5c658aa6c21617ec8b0a10a00acd1e485e6c647ccf214c921902aacb7174177d  release/kernels/sel.by_unit.json.gz
7ed141fc64e4cb83bc2240ae4585f7f526d7aa73be9255e7a37c7ed1a15055e5  release/kernels/sel.ccvtrace
025df9a7230b68d2290d6d3dc1e112f548f98e0dbd66ea216084b558bbd31db1  release/kernels/sel.log
87f6a81e8afa004c8039bf2f61c90176fcf29ab29bb17ac44aa016a5cc8438fe  release/kernels/sel.oracle.jsonl
53c7e0455b54593582d6b03147a1df7e2a7f173a60044cda807f5cf5853c61d7  release/kernels/sel.sv-hosted.log
193b920416c5a93f52fa2a1e296b3d3d098d26cd32402a89658b5b8b8367aee6  release/kernels/sized.by_instr.json.gz
38612994b66185b1aecebf691a8c3b0b6a186814fb969f6e41e6dffae8eb113e  release/kernels/sized.by_unit.json.gz
e12d70a49eb3f6aa0e9fe13122f4d8caccb43165b62ad769122cd0b421b329ab  release/kernels/sized.ccvtrace
a169882544c9b1a9b1539c8d1ca39991a8be8e60aed624c7292dd360ab66297c  release/kernels/sized.log
36d903ba1618bd1faa437c9812a6ee6c0c966a63196c796267d74bf2695ebc3d  release/kernels/sized.oracle.jsonl
68db69b93914671ccb370da3f12d2e45c833af6d0806a3a4c526ed01892d88af  release/kernels/sized.sv-hosted.log
7e95fa2ee819873e8f18c5747e771190fa5e6552da9fee29784defc2b155a267  release/kernels/slotform.by_instr.json.gz
2e8e2be42b32f4a4ad0ad726d8a39727f4a4844840cf7f5d6e5c1afbc0a8e7ec  release/kernels/slotform.by_unit.json.gz
4cc69408884d854ec4bec977b86db202b6e827e61530ad1940c21f8f38b95b5e  release/kernels/slotform.ccvtrace
7da34171d286329468717ff4a3fb054a2e50a3cc64c1e30f5e1f603162231788  release/kernels/slotform.log
8b61db7419b18cea8a646fb628218447e72e84a18a9891ffb73b441736138ab9  release/kernels/slotform.oracle.jsonl
ff600dc60de8d17e9000d742dcfb12c1163b53ecb8142c637c171a77aec38cc1  release/kernels/slotform.sv-hosted.log
33e67b318acd42ea8bb2f6962d56b736147913a21344727b969b225bf0685b3a  release/kernels/spinwait.by_instr.json.gz
8ed168fa063bc7da9cf851ac8d139560a5e71c0b609ebd91fcf04f87be0332ad  release/kernels/spinwait.by_unit.json.gz
f419fee6890442ed49b589c3a4d7e783cf5a31ea5e2b9ca68609ad0c8674341e  release/kernels/spinwait.ccvtrace.gz
c644c1b2f1a9e78109beec2dc50816975a2b9fd084c4cd13e901082e8cce89ae  release/kernels/spinwait.log
868920637236c878b33779bd450439466fc3626996a3164573dc11d437d5c709  release/kernels/spinwait.oracle.jsonl
f3aa322f2d5008c0313134f657d392166ae69734b9ba0ab7819766b46ad78849  release/kernels/spinwait.sv-hosted.log
f72fc59cdf3154ececfc323f6a69746046f2de46ccd30f35af2dcca337253e31  release/kernels/spmbank.by_instr.json.gz
8204d979a05371cf16be0df02132193df1a2758cacd845f41efb490db1ffb468  release/kernels/spmbank.by_unit.json.gz
0c93e589afff5bada5ba95a94fdb891c24e3eaca2819a321c10c93dd0064a539  release/kernels/spmbank.ccvtrace
f7635e2a89e72fe56f22202f06056046275bf4d6e06a20d7899fc94a0f6a173e  release/kernels/spmbank.log
3af490cc37d7a92dbe719b57de216b648536eb301ff9d13de9a39f50d150d725  release/kernels/spmbank.oracle.jsonl
9d3d6f135ff7b91783b442a3cf461614b7eabb5c9fda36140556b08b202dddb1  release/kernels/spmbank.sv-hosted.log
ddf87c04ca08573ba6b127841fea84a164627d6a96634e238d476b6a39c383cb  release/kernels/spmrmw.by_instr.json.gz
46e13173efefcf92e5b4b93316867b2e014867864220405e866e36cf75b137e1  release/kernels/spmrmw.by_unit.json.gz
5f2ce5913fa56648f214433a4cfb3734444e21e06350e93e658acf824b2d9118  release/kernels/spmrmw.ccvtrace
84721a7bffcf09d8ec8df6d19192656aa26ea9df9a12b496e259929e495b27a7  release/kernels/spmrmw.log
aff85a42824591c59daf18f23e6e14c1e3108a483838ad2ae374123aa58ab05c  release/kernels/spmrmw.oracle.jsonl
4b73a89181a554c164769aea84e9d8ac3ace1d0e0932e154a95d8f2fa80da281  release/kernels/spmrmw.sv-hosted.log
2e0728e3e84be5f962f19926819c14eec6cf6a272b9d98cc1019353f53b2525f  release/kernels/srd.by_instr.json.gz
8dacce71b1a0480b6b5d091a8db19bca6dd14eff85a23e4110e56e3e3e740647  release/kernels/srd.by_unit.json.gz
f3e92fb892900cc7a94a507235280de05adcac3abee4c841c7bcb740cee1b9ac  release/kernels/srd.ccvtrace
75b002db27f42ee02eb284cd3aa2094f7ed6e7884e491dcb1650e4a13f8198da  release/kernels/srd.log
b08eb5e3673cac7eebb8b72af5ed3783c8e70a9e96592e76bf3722551bc79473  release/kernels/srd.oracle.jsonl
52d057a9a075beb0345ee4214cf43518a1bdda9e1df33d1c2f686f9f55223847  release/kernels/srd.sv-hosted.log
acd9deb0b3b980897db2838886f9be751da948189a6613040ce98726ebdfebeb  release/kernels/stall.by_instr.json.gz
34c88dfcd5387c31c062db94b052c69a1459ddadade4fa3fee95e0e044db7bee  release/kernels/stall.by_unit.json.gz
0d80faa19f0c5b52b31ba8ee59bf1d60954da53fe004a461be6e151198c5a04a  release/kernels/stall.ccvtrace.gz
34c9914e02ec3cb494b0663ee592e08a4656d78cd4502deb67dd6683ab91e808  release/kernels/stall.log
500db2c482b07a0706583422cd68878301d0146c1f872ccc1f11bfdcf5c993ef  release/kernels/stall.oracle.jsonl
9f137a7603ef413a27081b192156aed8cf7dc79a02a3374ba42b9f6220df3300  release/kernels/stall.sv-hosted.log
bbfc2e82174a4b94ec846d6f72db978a2c20b57c95a3d948af91d083746e6ac6  release/kernels/stream.by_instr.json.gz
d70eb99971dcb9d00664f74040a5cf7a9c90fdb57d478f3bf20599528fc73c68  release/kernels/stream.by_unit.json.gz
9a101b05ce2b5464c8f2264bf0b58c5b20dd4d95e94fecfe973b9d53507d25d9  release/kernels/stream.ccvtrace.gz
63647a1bc179c00e6b80b224bb633659796aa1baede5ac504d41f9abd9fcd75a  release/kernels/stream.log
889029a6efd1eb4fe5ba22a085974ff59107044c44255cc3de5c186597612098  release/kernels/stream.oracle.jsonl
eff5472c1716fbfea9d0a9b6f6209167ba73a9f780692945d6216a7a8b0b4dc3  release/kernels/stream.sv-hosted.log
1659742a0e427780241973069463c7a92440a4fdf286b0bc3c3e7ef73b6b0d7c  release/kernels/swap.by_instr.json.gz
3456879e612da0f8ebeba1355785e113f448f6ef18f7885c9f0c29acdf17d0e4  release/kernels/swap.by_unit.json.gz
289d94bd8d54d432b4da6c6761016ad8d03cf27e8d87c71d817b4bbb0e866e58  release/kernels/swap.ccvtrace.gz
541e73baa1b82ddd3897a398d0db3a1718f3a819446a228fab6e437baa14438e  release/kernels/swap.log
3658a26316c1ff7bc1744304a42f736e930fcde2865c8913e6cc67a22ce96667  release/kernels/swap.oracle.jsonl
21d7cf8ea4556a77b61fe4a585ee6a6f2b422be3d09be087603dc2c6a1a0880b  release/kernels/swap.sv-hosted.log
b99082f09361b85b215a41cadde52ec8969da983a999360391516596e6d1eb2d  release/kernels/transp4.by_instr.json.gz
957f34aa16c220e4ba92ce103bf5405f2a092349b7575296e0a63dfbb7ad5507  release/kernels/transp4.by_unit.json.gz
ea6857527bd8159aabbeb4a22d7b61011f86aab0390519302816cf9026965a6c  release/kernels/transp4.ccvtrace.gz
1490a040cc37c4c66978a92e49b498e02b5c8a8fd8e9ae5a6b9ef8dcec30718e  release/kernels/transp4.log
06396ace3ac19677fd39c700e408606e5bdbacb24997d663bbe8872e63dd74fc  release/kernels/transp4.oracle.jsonl
2428a5ef377b821d4749edf5567179b926a7aaeced59e130cd853e03105c09b5  release/kernels/transp4.sv-hosted.log
b7074c691f55321ebdb4992ff79edcd777e34b611c288799e3af984472352b05  release/kernels/unal.by_instr.json.gz
dc5c76741c864b57824df0a72bdf6079e67d0be0ee834e17c9b81efa3b4a9afa  release/kernels/unal.by_unit.json.gz
b2e0e0fd8b4b614f52e22d6dcf9935dd6908954cf569043d8e6871313b6a41b5  release/kernels/unal.ccvtrace
7b47e51c7158a0bd0a0f9c02b5cc7a0526ab06e2604bd41c627073c990d3b1ba  release/kernels/unal.log
c3d484bb160657a563df983d9a2532eac27f556636617960aa1e72183ac2b299  release/kernels/unal.oracle.jsonl
d84028ba544613aa09bd542e6b6f3033d3ee4a1feacf0b482a7c3c4e4c255c43  release/kernels/unal.sv-hosted.log
43865b96e900cfb86d17c5663a8e694569fc41a5c1da95a830d845cf679d3e29  release/kernels/vadd.by_instr.json.gz
d991176e365490399f6cc56218819e9e79bdf9916b6a5e49bba5918f20ffa247  release/kernels/vadd.by_unit.json.gz
6c4f8071506f846cd473b2f18563f7a4aab78a6440b698cebdde79e774b49e22  release/kernels/vadd.ccvtrace
d80cf1da7a12ede86af24cfd514ba6df0cdab64e73d5811b5b007bd06dbf2213  release/kernels/vadd.log
0276b6d0611a4bbcdc004ab3987214aea138245bc7217504147331689a9c0880  release/kernels/vadd.oracle.jsonl
5bffe14fd0c4259701564400e57894baf3ed1579bdd8d69fe1353d109a415c71  release/kernels/vadd.sv-hosted.log
1a636a9638c3d520279b80ca7761e6b384a730ca414fe86b59fe77b13d9a1a35  release/kernels/vadd4.by_instr.json.gz
ccb41f01112b2fcc5ee21738f252a8a506e675a599727a39d48209ba784d80e2  release/kernels/vadd4.by_unit.json.gz
e8e632da1b88bea0c1dd9f66c5db96d33579c16f5f4c44c101ebd3aa2e873ab9  release/kernels/vadd4.ccvtrace.gz
c139e7580da08e7cec2a7a891f95ca33f7c67f76c92fbf47c150c8013dd82e07  release/kernels/vadd4.log
225aa18fc9f38aa9ad615aa11de254337d59fa705877553d873062c68366e0db  release/kernels/vadd4.oracle.jsonl
ebec51a45826f8f8f6e96c4588bc7afcd8dd366024a8c40a7cfb8c591971571b  release/kernels/vadd4.sv-hosted.log
1d737a762a178f956427aa24d67b505c99cc7e9d5897eb8f61843391d305b91e  release/kernels/vadd6.by_instr.json.gz
e932596cdf6207f95555093dab47724a9b96c0b80bbc50f540313460e7d0d282  release/kernels/vadd6.by_unit.json.gz
ca14e20365e6438c8ad41e449c1cf3c27fff4553215fb56afe2c82fab0251bd6  release/kernels/vadd6.ccvtrace.gz
2e007cbb767a7acea11343878927886961f6565020c05cffc0c70fab6317e196  release/kernels/vadd6.log
10335385a8b6359c5e8310565561a4a5febfe318ef4ea0a6e537be2d372c54f4  release/kernels/vadd6.oracle.jsonl
4e9f00dffc921cb725fd762b689758703f36bfb1a1651df67bfa6d6db7b342f5  release/kernels/vadd6.sv-hosted.log
ee99add20f67ae72fe7eedc1ec79567318ac1b04f25420132f1256a20d1474d3  release/kernels/vaddslow.by_instr.json.gz
68def663e6466485bd3e8ffb513e62cd24ad2ba1a0e6a8f32406d881c809797c  release/kernels/vaddslow.by_unit.json.gz
870c764407d8b2800665e727affd1bb95db1a099668a60f94e452d113b14832b  release/kernels/vaddslow.ccvtrace
32dff595149c0f39e92aa8556d22b6aff4d5081134c436bec31b506e916b551d  release/kernels/vaddslow.log
e9e6218e8b8450e9f9ff6b39d659c994a1e51c527a0c5bd10d18b5658ae0e344  release/kernels/vaddslow.oracle.jsonl
7bdd5ff6dea64edf8f256beb25fa5d707989dd2a6a555a5c18a975862c3d241d  release/kernels/vaddslow.sv-hosted.log
a657a36efff8cc72a68466e735badce8b8048898a8501be7ce52bd507b7adad1  release/kernels/waypred.by_instr.json.gz
4b4fcf3ebd389bbb34357bfbd2bc81e35ab0992fdba592eb535a9db65c6d0649  release/kernels/waypred.by_unit.json.gz
e6b2af3cda0cd315dfec312568c23f3f10e25201eccfd1eb66e0a6ccb6eeb06d  release/kernels/waypred.ccvtrace
415171c6a593dcf8543599f41f7e0de2045177def6490912409cd9f68a454b25  release/kernels/waypred.log
2c2fb946884aedd274133514dcab26ce3ab063eedb002f328c68ff94e48d225f  release/kernels/waypred.oracle.jsonl
6aca8bb062b0e33c6c678625d3e147006ea2d9e7ee0d6c4cfb3cd687b3e2e3e5  release/kernels/waypred.sv-hosted.log
7b13aac6bed72a5ec33c9ab1755b4873f31cf903e6ba6d4eb57eee8bc18efe38  release/verify.log
f78197fa73514d4391564b6dbfda61c3c03a38e2134c9ddc2d24180f29c72e6c  release/wiring.txt
```
