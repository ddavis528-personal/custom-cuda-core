# RTL generators in progress (WI)

`rtl/rau/rau_ctx.sv` is generated here, by `dproto/build.sh` (edit the
generator, never the outputs), with its formal harness
(`test/rau/rau_ctx_fv.svh`) and input-contract checker
(`test/rau/rau_ctx_in_chk.sv`). It moved to `rtl/rau/`, with its unit in
`test/rau/cg-units.json` and its budgets in `rtl/rau/rau_ctx.ngd.json`, once
it met the gate's RTL rules (lint, clock gating, logic depth). Run
`dproto/build.sh` after any change under `dproto/`, and commit its outputs
with the change.
