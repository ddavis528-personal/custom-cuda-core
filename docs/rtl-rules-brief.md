# RTL rules as CLAUDE.md stated them (moved from CLAUDE.md, 2026-12-12)

Daniel's and DA's rulings on clock gating, logic depth and stage tags, word for word
as CLAUDE.md carried them, with their dates. The rules themselves, in full, are in
`docs/rtl-coding-style.md`; CLAUDE.md keeps a short summary.

Local clock gating (Daniel, 2026-10-16; `docs/rtl-coding-style.md`): every
register behind an `if` on an enable named `<name>_en`; a clock gate is 8
flops or more, its enable cone within 8 NGD and its DCGE at least 75% in
idle, medium and high scenarios; anything else must toggle 75% of the time.
An enable comes only from the module's own flops, never an input (CG-5), and
the reset is flopped before any use (RST-1; 2026-10-18): that is why valid
leads a payload by a cycle, and why a lead field is rare. The reset arrives
in the same cycle at every endpoint of a module and of an assembled block,
children at their units' latencies; check-cg names the shallower ones and
the reset stages they lack (RST-2; Daniel, 2026-11-09).
`tools/check-cg.py` measures it from each module's unit
(`test/**/cg-units.json`, and every repeater the design instantiates,
`rtl/top/rpt-units.json`). Each module may leave the larger of 2% of its
flops and fewer than 8 flops outside the rules, and what its modules take
must stay within 2% of each block's flops, per instance, summed from the
units at each instance's parameters, never a whole-block synthesis
(Daniel, 2026-11-06); a repeater's
control pulses and flopped reset count only there, against its wrapper's 2%
(2026-10-19), and so does a boundary flop's lead slice (the block's own
capture before the end was flopped; 2026-11-05); a link stage's lead slice
counts against the repeater's own allowance. Past that,
refactor; a waiver (`rtl/cg-waivers.json`, written by the module's owner) is
the last resort. A waiver of flops that hold an interface lead signal is
marked `"lead": true`, one of flops capturing a credit-return pulse
`"credit": true`, and their flops still count against the block's 2% (DA's
rulings on RI-15 and RI-14, 2026-11-06). Every flop outside the rules counts
in the block's 2%, every waiver's and every ratchet entry's included, marked
or not, and the block's reset flop stages too; a block architect's module
waiver is provisional (Daniel, 2026-12-23). A block over its 2% first
reviews its ungated flops for any it can move under a clock gate (not its
reset stages); only when it cannot get under does it go to Daniel for a
provisional waiver (Daniel, 2026-12-24).
RTL older than the rule sits on `rtl/cg-ratchet.json`, which only shrinks:
its owner removes an entry once the module passes (CG-5 and RST-1 per
register or port).

Logic depth (Daniel, 2026-10-17; `docs/rtl-coding-style.md`): 25 NGD of
combinational logic between flops, the flop outside it. Each module port has
12 NGD a side by default; a port over it needs budgets, one file per module
in its block's budget directory (`rtl/<blk>/budget/<module>.ngd.json`;
Daniel, 2026-12-25), and every waiver, ratchet entry and feedback
declaration for the block's modules in its `rtl/<blk>/waivers/` (the user,
2026-12-25). Where convergence times the connection
(the module's parent has a unit), its owner sets them, check-ngd passing;
where it does not yet (no measured parent, a block boundary port, or a
child port wired straight to one), its
architect does (Daniel, 2026-11-15; `docs/rtl-coding-style.md`, "Who may
move a budget"): inside a block, the block's own architect, a boundary
input's in-side budget over 12 included (Daniel, 2026-12-21; DA tab rev
159, AR 596 (1), replacing AR 572's routing to Daniel), while an input
arriving before 13 and the pair's 25 stay AR's (Q-42). Nothing straight
through a module, input to output, not even a wire, nor logic in a parent
between its children (2026-10-18): connect a wire directly, group logic with
one sequential side, or declare a combinational module an inner helper in
its file, timed as its parent's logic (until a parent instantiates it, held
alone to 16 NGD, floor(2 × 25 / 3); 2026-10-19). A register that drives an
output is held on every path it starts, inside as out, to that output's
budget (2026-10-19): copy it, one for the output and one for the rest, each
`(* keep *)`, or synthesis merges them back. The one feedthrough allowed is a
channel a generated wrapper carries across itself. Block
limits are a sum of parts from module-level runs (Daniel, 2026-11-06): no
whole-block synthesis. An assembled block is read structurally; each level
is timed alone, children as black boxes, for convergence to 25; every
instance needs a unit at its parameters; its outputs come straight from
flops, by its parts.
`tools/check-ngd.py` measures every module at its units' parameters; what
broke the rules when they were made sits on `rtl/ngd-ratchet.json`, which
only shrinks. Every depth counts fanout past 4 as a tree of inverters
(RA-33; enforced, DA, 2026-11-04); the paths that put over 25 are capped
in that file's `fanout`, each cap only falling.

Unit size (Daniel, 2026-12-16; `docs/rtl-coding-style.md`, Unit size): a
unit's netlist, flattened in Yosys's generic cells, holds at most 300,000
cells, and check-cg and check-ngd warn past 240,000. A unit over the cap is
not measured and fails the gate: no waiver, split it. Daniel set
it after miu_rec at 80 records (1.23M cells) took 7.7 GB to verilate, so
that a module's size is its owners' to fix before it is the gate's. The
units over it when it was made (miu_rec_80) stand on `rtl/size-ratchet.json`
at their cells then, measured as before while they grow no larger; the list
only shrinks (Daniel, 2026-12-17, so the cap could land before MI's split).

Stage tags (DA, 2026-10-23; CCV-L29 in `docs/rtl-coding-style.md`): every
net of a block's sequential module carries one, since CCV-L21 and CCV-L23
skip a net without. The untagged nets that stood then sit on
`rtl/stage-ratchet.json`, which only shrinks.
