# SI: RTL checklist for rtl/syu/ (from a survey of the repo, 2026-12-18)

Read before writing rtl/syu/. Rules in full: docs/rtl-coding-style.md.

## Idioms
- Clock `syu_core_clk` (no ICG cell in a sub-block: CCV-L27/L22; check-cg
  infers gates from `if (<name>_en)`). Stage tags are name suffixes: SYU's
  block letter is `b` (params/blocks.json), so `_cb01h`; reset taps `_r<NN>h`.
- Header with `// Spec:` (CCV-L11). Preamble: `` `include "ccv_assert.svh" ``,
  `` `define CCV_CLK syu_core_clk ``, `` `define CCV_RST rst_r01h ``; `` `undef ``
  both after endmodule (CCV-L02). Constants `ccv_params_pkg::X`.
- `logic x; assign x = e;` never `wire x = e` (CCV-L31; rcu_kill/isd are
  ratcheted). Copy rtl/rau/rau_kill.sv (reset 194-208, enables 490-509).
- Flopped reset: `rst_cb01h_n <= rst_n;` then `assign rst_r01h = !...`.
- Every register: `if (rst) ... else if (<name>_en_<tag>) ...`, enable a net,
  no else. Nested if inside forms a finer gate: use AND-OR on D.
- Output from flop: a `(* keep *)` copy written with the same enable/value.
- Assertions: `` `CCV_ASSERT(name, expr) ``, `` `CCV_ASSERT_KNOWN(NAME, SIG) `` for
  any input an if/case names (CCV-L08). No bare assert (L05).
- case needs default (L07/L17); no casex, no initial, no initialisers.
- CG: gate >= 8 flops, enable cone <= 8 NGD, DCGE >= 75% idle/medium/high;
  allowance max(2%, <8 flops) ungated. CG-5: enables from own flops only.
- NGD: 25 flop-to-flop, 12 a port side; fanout > 4 costs ceil(log4(N/4))
  x 0.68. Budgets (rtl/syu/<m>.ngd.json): SI writes the input side, up to 22
  NGD (SA, SYU tab rev 111); each entry "by": "SI (SA, ...)". Output
  budgets and anything past 22 are SA's.

## Registration (no IN change for discovery)
- test/syu/cg-units.json: {"units": [{name, module, files, params, clock,
  reset "!rst_n", bench {build "test/syu/cg-build.sh <unit> {dir}", run
  "{dir}/tb --cg {scenario} {vcd}", scope}}]}; copy test/rcu/cg-units.json
  rcu_kill. One unit per C value instantiated. Unit lands with the RTL
  (check-ngd fails a flopped module with no unit).
- check-cg replays the bench VCD into the netlist; >= 1000 cycles a
  scenario; input activity idle < medium < high; data quiet without a msg.
- Build: copy test/rau/cg-build.sh `vl()` (verilator --cc --exe --build
  --trace --assert ...). Bench shape: test/rau/ctx_tb.cpp (module vs the
  model's own functions), argv `--cg <scn> <vcd>`, `--control <name>`,
  prints "... N mismatches: PASS|FAIL".
- gate-scope: rtl/ -> RTL sections (cg, ngd, lint). test/syu/ falls to
  ALL (whole gate): ask IN (row) for a test/syu/ scope + an SYU RTL bench
  job like job_rau_rtl (verify.sh), as IN-81's follow-on.
- Local: `PATH="$PWD/tools/shim:$PATH"`; `python3 tools/lint-rtl.py
  rtl/syu/syu_ctx.sv`; `python3 tools/check-cg.py --unit <u>`;
  `python3 tools/check-ngd.py --unit <u>`; CCV_KEEP_UNIT_BUILD=1 keeps dirs.
- A (* keep *) copy of a flop with the same D and enable as its original
  may still be merged by synthesis (seen in cnt: only a copy whose original
  drove other logic differently survived). Check the netlist's latches
  (build/ngd/u_<unit>/map.blif, CCV_KEEP_UNIT_BUILD=1); a copy kept
  inverted is never merged.
