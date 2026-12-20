# Draft: ops.json "allocated operand ranges" (DEC D12 (4))

Sources, read-only:
- ISA: `isa-v1.9-operation-map-and-encoding.md` in the pinned compiler snapshot
  (040a255bae6d…, byte-identical to the scratchpad copy `isa-v1.9.md`). Line numbers below are
  that file's.
- TI's table: `params/ops.json` and `tools/gen-ops.py` at 0ffe5d1f9 (gate-scratch/TI-sfu2),
  153 rows. Field names are gen-ops.py's: the TableGen `varbit` names of each row's record in
  the snapshot's `build/generated/CCV.json`. I derived them with gen-ops.py's `record_enc` logic
  on the cached snapshot (`build/compiler/040a255…/build/generated/CCV.json`); I did not run the
  generator or create a worktree.
- ccv-sim behaviour: `tools/ccv-sim/Interp.cpp` and `main.cpp` in the same snapshot.

Every quote below was checked with a Python `doc.count(quote)` over the pinned doc. It is
equivalent to `grep -F` and also handles quotes that contain a newline. "count" is how many
times the quote occurs. Every quote cited here occurs exactly once, except where noted.

How I chose what to include: every one of the 153 rows' records has every bit either fixed or
inside a named field (gen-ops.py refuses anything else). So a reserved *bit* outside a field is
already a fixed 0 in the mask, and a reserved *opcode point* matches no row. That leaves one kind
of check for the column: an ISA value range, or ISA reserved bits, that fall **inside** a
TableGen field. All such cases come from two record shapes: `FormatKsrd`'s `sel`, and
`FormatKraw`'s opaque 8-bit `payload`. The compiler models `bar.arrive`, `bar.wait`, `ret`,
`exit`, `reconv.hint` and `fence` as `payload` = instruction `[15:8]`, so payload bit *i* is
instruction bit 8+*i*. The ISA splits `[15:8]` into sub-fields, so most entries are a **slice**
of `payload`.

## (a) Fields with an ISA-reserved part, on rows that exist at the pin

| # | ops.json row(s) (opcode, key) | record | field (TI's name) | width | insn bits | allocated | reserved | quote | where (line) |
|---|---|---|---|---|---|---|---|---|---|
| 1 | 3 SRD_SEL0, 21 SRD_SEL1, 22 SRD_SEL2, 23 SRD_SEL3, 150 SRD_SEL4, 151 SRD_SEL5, 152 SRD_SEL6, 153 SRD_SEL7 | `SRD` (FormatKsrd) | `sel` | 4 | `[15:12]` | 0–7 | 8–15 | Q1 | §5.3 selector table, l.2760 |
| 2 | 67 C_BAR_ARRIVE | `C_BAR_ARRIVE` (FormatKraw) | `payload[5:0]` (slice of the 8-bit `payload`) | 6 | `[13:8]` | 0–15 | 16–63 | Q2 | §3 Format K opcode map, l.794 |
| 3 | 68 C_BAR_WAIT | `C_BAR_WAIT` (FormatKraw) | `payload[5:0]` | 6 | `[13:8]` | 0–15 | 16–63 | Q3 (alt. Q3b) | O-59, l.3730 (alt. l.3734–3735) |
| 4 | 68 C_BAR_WAIT | `C_BAR_WAIT` (FormatKraw) | `payload[7:6]` | 2 | `[15:14]` | 0 | 1–3 | Q4 | §3 Format K opcode map, l.795 |
| 5 | 66 C_FENCE | `C_FENCE` (FormatKraw) | `payload[2:0]` (scope) | 3 | `[10:8]` | 0–2 | 3–7 | Q5 | §3 Format E, "Fence codes — normative (O-73)", l.1840 |

Each quote is copied verbatim and occurs exactly once in the doc. Each one is one line, except
Q3b, where ⏎ marks the doc's line break; a JSON string writes it as `\n`.

- Q1: `` | `8–15` | reserved — `%smid` if a workload forces it | ``
- Q2: `` | 51 | `bar.arrive #id` | `[13:8]` = 6-bit barrier ID; 0–15 valid, 16–63 reserved (O-59) | ``
- Q3: `` **O-59 — A CTA has at most 16 barriers; past its allocation is `F-BARRIER` — decided in 1.9.** ``
- Q3b: `` IDs 16–63⏎become reserved values, decidable from the encoding, and raise `F-ILLEGAL`. ``
- Q4: `` | 52 | `bar.wait #id` | `[13:8]` = barrier ID; phase is implicit (O-27), `[14:15]` reserved | ``
- Q5: `` | 3–7 | reserved, `F-ILLEGAL` | | 3 | acquire-release | ``

That is **5 entries on 11 rows**: 4 records, with `sel` and three `payload` slices. If IS rules
the unmarked payload bits must-be-zero (section (c), items 1–4), there are up to 4 more.

Notes on the table:

- **#1, srd `sel`: the check adds no decode coverage, but it still guards the table.** gen-ops.py
  folds each SRD row's `srd_sel` into its fixed bits (`e["mask"] |= sel`), so a word with
  `sel` 8–15 already matches no row and DEC already refuses it as unmatched. The entry is still
  worth carrying, because D12 (4) names it and the crosscheck can then hold each SRD row's
  `srd_sel` inside `allocated`. A future row with `srd_sel: 8` would be refused. Other verbatim
  quotes for the same fact: ``` `srd` selectors 8–15 stay reserved ``` (Changes, O-97, l.283)
  and ``` reserved values in defined fields (`srd` selectors 8–15, `fence` scopes 3–7, ```
  (§12.3, l.5758). **The DEC spec's D12 (3) wording "srd selectors 8–15 stay reserved" is not
  verbatim.** The doc has backticks around `srd`, and the unticked string occurs 0 times.
- **#2/#3, barrier IDs.** The D12 (3) quote "0–15 valid, 16–63 reserved (O-59)" is verbatim
  but occurs twice: l.794 (`bar.arrive`) and l.1760 (`bar.init`). The full table-row quote in #2
  is unique. Format K's `bar.wait` row (l.795) gives no range of its own, so #3 cites O-59. The
  heading is the same quote `CCV_L_W_BAR_COUNT` already cites in ccv_params.json. The body
  sentence states the reservation explicitly but spans a line break.
- **#4 is reserved bits, not a value range.** It belongs in the column only because the bits
  lie inside the compiler's `payload` field, where the record's mask cannot fix them. #3 and #4
  together equal one whole-field compare, `payload` ∈ [0, 15]. That is the "one compare per
  field" form if TI prefers it, with both quotes cited. Note that the ISA writes the range
  as `[14:15]`, high bit second, so check-isa-params' `r[]` gives it width 0. Use `q[4]`/`q[5]`.
- **#5, fence: only the scope has a reserved part.** Ordering, `payload[4:3]` = `[12:11]`, has
  all four codes defined: 0 sequentially consistent, 1 acquire, 2 release, 3 acquire-release
  (l.1837–1840; Changes l.137–139: "0, which had no meaning, is sequentially consistent"). So
  ordering gets **no entry**, although D12 (4) names it. The bit positions come from
  `` | 56 | `fence` | `[10:8]` = scope, `[12:11]` = ordering | `` (l.799, the quote
  `CCV_L_W_ORDERING` cites).
- **Fields I checked and found fully allocated (no entry):** every GPR field (16 of 16); `pq`
  (3-bit qualifier, 4 predicates × negate; l.300); `pd`; `ps`/`ps0`/`ps1`; `width` of
  C_CHWIDTH and CHWIDTH_MULTI (all four codes, l.304); `regmask`; `lanemask`; `lane`
  (shuffle, 5 bits = 32 lanes); `slot` (O-45, 16 slots); `scale`; the `ld.pred` mask in `rdata`
  (all 16 legal, l.4570); every immediate, offset and displacement; C_RECONV's `payload` (every
  bit is a defined sub-field, l.798).

## (b) Partly-reserved fields whose instruction has no ops.json row at the pin

| record (in CCV.json, no row) | field | width | insn bits | allocated | reserved | quote | line |
|---|---|---|---|---|---|---|---|
| `BAR_INIT` (FormatEbarinit) | `barid` | 6 | `[16:11]` | 0–15 | 16–63 | Q6 | 1760 |
| `BAR_WAIT_PHASE` (FormatEbarwait) | `barid` | 6 | `[16:11]` | 0–15 | 16–63 | Q7 (with Q6) | 1771 |

- Q6: `` | `[16:11]` | 6 | barrier ID: 0–15 valid, 16–63 reserved (O-59) | ``. `value` is `[["q[3]", "q[4]"]]`.
- Q7: `` | `[16:11]` | 6 | barrier ID — same field as `bar.init` | ``

C_FENCE's note in ops.json says these two have no row because no kernel uses them (F-118). Each
record's other fields (`count` 10 bits, `ps` 2 bits, `pq`) are fully allocated. Nothing else in
§3/§4 marks a partly reserved **operand field**. The other "reserved" mentions are reserved bits,
which are fixed in the masks, or opcode points (below).

## (c) Excluded, and ambiguous

**Excluded, F-FORMAT (decided at dispatch by `chwidth`, not at decode):**
- The FP format code is never an operand field in TI's table. It sits in fixed bits: §4's
  `32 + 8×format + op`, Format J's subop, cvt's `64 + 16×dest + 4×src + round`, and Format
  C/C″ bit `[23]`. The compiler splits the compares into `.f`/`.f1` records with `[23]` fixed.
  Quote: ``` `01` is reserved at 32 and 4 bits, so bit `[23]` = 1 there raises `F-FORMAT` (§12.3), and the ``` (l.1182).
- At the pin **no row can raise F-FORMAT** at all. Every FP row uses code `00`, which is
  defined at every width (l.2264–2267): FNEG_F0 (38), FFMA_F0 (35), FSUB (33), C_FADD (K 18),
  C_FMUL (K 20) and FFMA_ACC_F0 (J subop 00). The cvt rows use integer codes `10`/`11`:
  CVT_SEXT (104) and CVT_F32_S32_P (72). The SFU rows have no format code. So `fmt_rsv` is 0 on
  every row.

**Excluded, reserved opcode points:** a word with one of these matches no row, so the column has
nothing to carry. Format K 29–31 and its 5 reserved imm points; §4 integer 26–31; `dp` 60–63;
Format B's 6 reserved points; D `01110`–`01111`, and the local forms in D′/48-bit; E `01000`+;
M 10–15 and 26–31; M′ other than 16–17; G 6–7, 10–15 and 20–31; A′ long `opcode[9:7]` = `000`;
cvt's meaningless-rounding points (l.2467).

**Ambiguous (the ISA neither allocates nor reserves these bits; they need an IS ruling before
the column can carry them):**
1. **C_BAR_ARRIVE `payload[7:6]` = `[15:14]`.** Row 51 gives only `[13:8]`, and ccv-sim masks
   the ID with `& 0x3f`, so it ignores these bits. If IS rules them must-be-zero, #2 becomes a
   whole-field `payload` ∈ [0, 15].
2. **C_FENCE `payload[7:5]` = `[15:13]`.** Row 56 gives only `[10:8]` and `[12:11]`. If IS rules
   them must-be-zero, add `payload[7:5]` allocated 0.
3. **C_RET `payload[3:0]` = `[11:8]`.** Row 53 gives only `[15:12]` = `rs`. ccv-sim reads
   `>> 4` and ignores the low nibble.
4. **C_EXIT `payload` = `[15:8]`.** Row 54 says "unused", not "reserved" (`` | 54 | `exit` |
   unused | ``, l.797). The §3 preamble's must-be-zero rule covers only "reserved" (l.726–731).
   Invariant 12's "none is ignored" (l.3411) argues for must-be-zero. The `exit` asm has no
   operand, so the compiler emits 0.
5. **Unread register fields are not reserved.** Examples: `rs2` on two-source Format A rows,
   `rs1`/`rs2` on unary rows (FNEG_F0, CVT_*, RCP_*, RSQRT_F32, MOV_P) and PMOV's `ps1`
   (pmov reads only `ps`, l.791). The ISA marks none of them reserved, so I left them out. If
   IS calls them "non-canonical" (§12.3), that needs a ruling.

**Oracle disagreement that TI/DEC should know before using ccv-sim for negative controls:**
- **ccv-sim gives a different fault for barrier IDs 16–63.** It never raises F-ILLEGAL for them:
  Interp.cpp l.917–929 masks the ID to 6 bits and raises **F-BARRIER** when it is at or above
  BarrierCount (≤ 16). The ISA (O-59, l.3734–3735) says those IDs are F-ILLEGAL at decode. DEC
  would report cause 2 where the oracle reports F-BARRIER. This needs a CP row against ccv-sim.
- **ccv-sim raises no fault for #4 or #5.** A fence with scope 3–7, or a `bar.wait` with
  `[15:14]` nonzero, runs without a fault (C_FENCE is a no-op, and the disassembler checks only
  register numbers). Only srd `sel` 8–15 faults F-ILLEGAL in ccv-sim (Interp.cpp l.1117–1123).

## (d) Proposed JSON shape

This mirrors a status-`isa` param's citation in `params/ccv_params.json`:
`"isa": {"doc": "isa-v1.9-operation-map-and-encoding.md", "quote": "...", "value": "q[0]"}`.

```json
{"name": "C_BAR_WAIT", "...": "...",
 "operand_ranges": {
   "payload[5:0]": {"allocated": [[0, 15]],
     "isa": {"doc": "isa-v1.9-operation-map-and-encoding.md",
             "quote": "**O-59 — A CTA has at most 16 barriers; past its allocation is `F-BARRIER` — decided in 1.9.**",
             "value": [["0", "q[1] - 1"]]}},
   "payload[7:6]": {"allocated": [[0, 0]],
     "isa": {"doc": "isa-v1.9-operation-map-and-encoding.md",
             "quote": "| 52 | `bar.wait #id` | `[13:8]` = barrier ID; phase is implicit (O-27), `[14:15]` reserved |",
             "value": [["0", "0"]]}}}}
```

The other entries:

```json
"SRD (each of the 8 rows)": {"operand_ranges": {"sel": {"allocated": [[0, 7]],
  "isa": {"doc": "isa-v1.9-operation-map-and-encoding.md",
          "quote": "| `8–15` | reserved — `%smid` if a workload forces it |",
          "value": [["0", "q[0] - 1"]]}}}}

"C_BAR_ARRIVE": {"operand_ranges": {"payload[5:0]": {"allocated": [[0, 15]],
  "isa": {"doc": "isa-v1.9-operation-map-and-encoding.md",
          "quote": "| 51 | `bar.arrive #id` | `[13:8]` = 6-bit barrier ID; 0–15 valid, 16–63 reserved (O-59) |",
          "value": [["q[4]", "q[5]"]]}}}}

"C_FENCE": {"operand_ranges": {"payload[2:0]": {"allocated": [[0, 2]],
  "isa": {"doc": "isa-v1.9-operation-map-and-encoding.md",
          "quote": "| 3–7 | reserved, `F-ILLEGAL` | | 3 | acquire-release |",
          "value": [["0", "q[0] - 1"]]}}}}
```

Rules this shape implies for gen-ops.py and TI's crosscheck. All are TI's to accept or change.
1. **Key.** The key is TI's generated field name (the record's varbit name), optionally with a
   slice `[hi:lo]` in field-bit numbering, where bit 0 is the field's lowest. The crosscheck
   refuses a key that names no field of the row's record, or a slice outside its width. A row
   with several records (`isa` list) would need every record to have the field.
2. **`allocated`** is a sorted list of disjoint inclusive `[lo, hi]` pairs within `2^width`.
   Reserved means "the rest". Every entry above is a single range, so DEC's check is one
   `<=` compare per entry.
3. **`isa.value`** is `allocated`'s shape with each bound an expression string. It uses
   check-isa-params' grammar (`q[i]`, `r[i]`, clog2/len/max/min, constants). Each bound is
   evaluated over the quote, and the result must equal `allocated` (ISA-2). ISA-1 is the
   verbatim test and ISA-3 the pinned doc name, unchanged. check-isa-params' `evaluate` takes
   one expression, so the crosscheck maps it over the pairs. A list literal in `value` would
   need `ast.List`, which `ALLOWED` lacks.
4. **Optional list of citations.** `isa` may be a list when the range rests on two statements.
   One example is C_BAR_WAIT's whole-field form, `payload` ∈ [[0, 15]], citing both the O-59
   heading and row 52.
5. **SRD rows** are additionally held to: `srd_sel` ∈ `allocated` of `sel`.
6. **Two collisions to resolve.**
   - gen-ops.py refuses unknown row keys (`ROW_EXTRA = {"note", "isa"}`), so `operand_ranges`
     must be added there.
   - The row already has an `isa` key, the list of TableGen records. The citation's nested
     `isa` mirrors ccv_params.json but means something else. `cite` would avoid the clash, if
     TI prefers clarity over mirroring.
