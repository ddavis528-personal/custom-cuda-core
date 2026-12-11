# RTL in progress (WI)

A module here is RTL that does not yet meet the gate's RTL rules (lint,
clock gating, logic depth), kept out of `rtl/` so the gate's per-file walks
skip it. Its value-model bench still runs (`test/rau/run-rtl.sh`). It moves
to `rtl/rau/`, with its unit in `test/rau/cg-units.json`, once it passes.

- `rau_ctx.sv`: the functional first cut (WI-61, WI-62); restructure for
  depth and clock gating in progress (`sim/rau/notes/ctx-design.md`).
