# RTL generators in progress (WI)

`rtl/rau/rau_ctx.sv` is generated here, by `dproto/build.sh` (edit the
generator, never the outputs), with its formal harness
(`test/rau/rau_ctx_fv.svh`) and input-contract checker
(`test/rau/rau_ctx_in_chk.sv`). It moved to `rtl/rau/`, with its unit in
`test/rau/cg-units.json` and its budgets in `rtl/rau/budget/rau_ctx.ngd.json`, once
it met the gate's RTL rules (lint, clock gating, logic depth). Run
`dproto/build.sh` after any change under `dproto/`, and commit its outputs
with the change.

**Retired.** The generator stopped at 258d870b8 (WA re:WI-108, the last
step, `wake.py`). From 197327bbf (WA rev 244, the quiesced flop) on,
`rtl/rau/rau_ctx.sv`, `test/rau/rau_ctx_fv.svh` and
`test/rau/rau_ctx_in_chk.sv` are edited by hand, like the other RAU
modules, and `dproto/build.sh` refuses to run (it would drop those edits).
`dproto/` stays as the record of how steps 1-173 were made.

`ccv_rau.sv`, the block's parent, with `waivers/ccv_rau.feedback.json`, waits here
until TI and IN take a hand-written RAU top: in `rtl/rau/` check-cg would
treat it as the block's partition beside `rtl/top/stubs/ccv_rau.sv`.
`test/rau/cg-build.sh rau` builds it for `test/rau/rau_tb.cpp`.
