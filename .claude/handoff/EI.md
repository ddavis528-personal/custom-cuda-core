# EI handoff (DEC implementation)

EI builds DEC's cycle-accurate model (sim/dec/, test/dec/), later rtl/dec/,
against FA's spec. Session session_01QPk2jxdcwgxmjTki7d4e5s; branch
`ccr-f0003c42-ae1cos` (custom-cuda-core). Start: `docs/dec-impl.md` (on FA's
branch until merged), then `docs/fet-impl.md`; the DEC tab's D10 wins, then D9.
Register tab EI, node 91c71b6a-6a49; EI writes only there.

## Working rules beyond CLAUDE.md (Daniel, 2026-12-17)
- Merge FA's branch `ccr-6ab7d45c-wdow9c` once it carries the commit
  `register: FI and EI entries` (`tools/sweep-merge.sh`, merge commits only).
  After that, merge only the newest SWEEP-n source, plus TI's branch once
  TI names the commit carrying ops.json slots/fet_kind (FA-24). Never rebase.
- No model code until FA answers EI-1 to EI-4. The first output was questions.
- Never `git fetch origin` (all branches) and then read FETCH_HEAD: fetch by
  name, or read `origin/<branch>`.

## State
- Session-home installed and checked (window 350000, default).
- Roster: EI entry committed alone (d2912ebce), not pushed (push = gate-push).
  SWEEP-11 source aa073be25 merged (67c9829cb). Push next with
  `CCV_PUSH_BRANCHES=ccr-f0003c42-ae1cos tools/gate-push.sh` once the
  toolchain is built.
  FA's roster entry is only on FA's branch, so `notice.py session FA` fails
  here: FA is session_01QPk2jxMKvAaEL9GZtTCYRW. Until EI's roster line
  reaches the others, their `notice.py parse` refuses notices from EI.
- Toolchain: `tools/setup-toolchain.sh` started 2026-12-17; log in the
  scratchpad (setup.log).

## Register
- Raised EI-1 to EI-6 (EI tab rev 2). Notices delivered to FA (all six) and
  TI (EI-1, EI-2).
  - EI-1: decode source; there is no ISA encoding-to-row map in ops.json; what F-ILLEGAL covers.
  - EI-2: the build has per-slot dec_ooe credits (6 x 4), but D10 says one counter of 15; when E can hold; the total assertion.
  - EI-3: buffer d or 2d; when the fet_dec credit returns; latency edges.
  - EI-4: fault uop fields; a fault against FET's slot count and checkpoint.
  - EI-5: M0 bins DEC cannot see at its ports; microtest form; guarded arrive.
  - EI-6: model defaults (kill bound param, imm_kind 7, CCV_DEC_SEL, uop_class).
- Bookmarks: EI 2, FA 50, TI 844, AR 569, OA 698 (read 2026-12-17 via the reader).

- TI-855 (TI rev 844) answers EI-1 (2): TI adds an ops.json `isa` column
  (the TableGen record(s) a row stands for); gen-ops.py derives each row's
  fixed mask/value, operand field positions and format from the snapshot's
  CCV.json into ccv_ops.h and ccv_ops_pkg, with a crosscheck at the pin.
  Reserved-zero bits are fixed-0 in TableGen, so the mask carries them
  (FA to confirm, EI-1 (3)). EI writes decode against that shape (mask,
  value, fields); TI names the generated fields when it lands. EI-2 (1):
  per slot confirmed. The stub fills slots from 0, takes the next free slot, stops
  at the first slot without a credit; a pair needs s and s+1; a held uop keeps the
  queue head, not a slot. Shared counter vs per slot is FA's ruling (TI adds
  a pooled-credit channel form if shared). No reply owed.

## Open work, most urgent first
1. Wait for FA on EI-1 to EI-6; TI on the isa column's landing (TI-855).
2. Merge FA's branch when the FI/EI register commit lands.
3. IN rows for dec_unit and gate-scope (FA raises them; check they exist).
