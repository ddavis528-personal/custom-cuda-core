# IN: what IN owns, file by file (moved from IN.md, 2026-12-12)

- **The gate:** `tools/verify.sh` with every section and job in it,
  `gate-scope.py`, `gate-push.sh`, `push-lib.sh`, `gate-wait.sh`,
  `gate-resume.py`, `gate-summary.py`, `gate-export.sh`, `gate-combine.py`,
  `gate-scratch.sh`, `gate-apart.py`, `detach.sh`, `bg-run.sh`, `regen.sh`,
  `build-stamp.py`, `rss-run.py`, `time-bench.sh`, `check-detach.sh`,
  `check-docs.sh`, `gen-walkthrough.py`.
- **Each block's gate section script** (`check-*-unit.sh`, `check-*-formal.sh`,
  `test/<block>/run-rtl.sh` hookup in verify.sh; the block owns the script's
  content, IN owns the section).
- **The synthesis cache:** `cache-fetch.py`, `cache-publish.sh`.
- **The measurements:** `check-cg.py`, `check-ngd.py`, `ngd.genlib`,
  `genlib-xor.py`, `heavy-units.json`, `check-clockgate.sh`,
  `check-rpt-enables.py`, `check-yosys-strict.sh`, `tools/shim/`, `test/cg`,
  `test/ngd`, `test/yosys`. The rules they enforce (CG, RST, NGD) are
  Daniel's; owners write their waivers and budgets.
- **Lint:** `lint-rtl.py`, `check-1a..1d.sh` and their fixtures,
  `conn-ratchet-baseline.json`, `stage-ratchet-baseline.json`. The rules
  come from Daniel's and OA's rulings in `docs/rtl-coding-style.md`.
- **Formal:** `check-formal.sh`, `check-pca-formal.sh`, `test/formal`.
- **Sweep and release:** `daily-sweep.sh`, `sweep-merge.sh`,
  `sweep-fair.sh`, `make-release.sh`, `check-sweep.sh`, and the fallback
  sweep (`docs/sweep-integrator.md`, "Cadence and fallbacks").
- **Toolchain and CI:** `setup-toolchain.sh`, `toolchain.lock.json`,
  `check-toolchain.sh`, `check-matrix-drift.py`, `setup-session-home.py`,
  `.github/`.
- **Agent plumbing:** `.claude/skills/register/notice.py`, `.claude/hooks`,
  `.claude/agents`, `.claude/settings.json`.

**TI keeps** schema/, params/, rtl/top, rtl/common, rtl/clk, rtl/macro, the
block stubs, `gen-params/-ops/-skel/-top/-interfaces/-payload-spec/
-trust-report/-event-schema.py`, `genout.py`, `ccv_schema.py`,
`ccv_links.py`, `ccv_ctech.py`, `check-if`, `check-top*`, `check-links`, `check-phys`,
`check-isa-params.py`, `check-skel`, `check-kernel`, `check-sv-hosted`,
`check-ctech`, `check-xprop`, `check-vl-reorder`, `test/vl`, the compiler
pin (`compiler.lock`, `fetch-compiler.sh`, `gen-oracle.sh`).
**The seam:** a change that needs both (a new channel kind with its own
gate check) is made by TI, which names IN in its row; IN reviews it but
does not hold it. A block's new gate section is IN's to add. A file not
listed: ask in the register before taking it.
