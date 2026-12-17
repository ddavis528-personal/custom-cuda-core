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
- DEC D11 (DEC tab rev 46) wins over D10 and D9. Decode code waits on the
  encoding table's form (EI rev 3, open with FA and TI); the rest may start.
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
- Bookmarks: EI 3, FA 51, TI 844, DEC tab 46, AR 569, OA 698 (read 2026-12-17 via the reader).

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

- FA answered EI-1 to EI-6 in DEC D11 (rev 46; FA tab rev 51). The model's rules:
  - decode instr itself; a legal instruction with no row = model failure; ISA-reserved = F-ILLEGAL.
  - per-slot dec_ooe credits stand: place selected uops on credited slots
    ascending, skip uncredited; pair = two consecutive credited slots; X selects
    only against credited slots, so E never holds; uops wait in the buffer
    (bins: ready head with no credited slot, wait beside another's send, wait
    across a demotion's drain is FI's). Pointer assertion: >= 2 credited slots
    -> the pointer slot with a head sends. AR asked to object (FA-26 (4)).
  - queue assertion per warp only (<= CCV_P_DECQ_WARP_MAX or borrowed count).
  - buffer 2d per tier-1 slot; credit returns when the entry frees (last uop
    into E); assert each channel slot's occupancy <= d. take->send = 2.
  - fault uop keeps warp_id, fetch_epoch, pc, group_mask, ilen, cause,
    imm[15:0] on F-FETCH; zero all else; send as many fault uops as FET's
    slots count (unknown opcode = 1); crack-count assertion exempts faults.
  - FI records conservation, the redirect and demotion bins; EI records the
    epoch-change proxy. Port tests on a dec_unit bench (IN: FA-25); full-share
    and both-host runs as kernels. Guarded arrive: bench case for now.
  - EI-6 defaults agreed.
- EI rev 3 (response): D11 taken; asked FA and TI to agree on one form for the
  encoding table (TI-855's generated form, not D11 (2)'s hand draft), on
  reserved masks (TableGen fixed-0 bits), and an F-ILLEGAL case for an
  operand outside its allocated range (srd 8-15). Notices delivered to both.

## Open work, most urgent first
1. FA and TI: settle the encoding table's form (EI rev 3); then the decoder.
2. Model skeleton that needs no decode: buffers, selection, credits, kill
   (D11 (4)-(8), D10 (5)), behind makeDec / CCV_DEC_IMPL (TI or EI adds the hook).
3. Merge FA's branch when the FI/EI register commit lands.
4. IN rows for dec_unit and gate-scope: FA-25 raised; name the commit that first needs dec_unit.
