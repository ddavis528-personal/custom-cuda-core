# RTL coding style

**§8 Stage 1d.** Written before the first line of design RTL exists, because
§9 is right that retrofitting style across built blocks is the expensive path
and rules added late mostly generate backlog rather than catching bugs.

Enforced by `tools/lint-rtl.py`, not by discipline. Every rule below carries
its lint id, and `tools/check-1d.sh` fails if a rule exists without a
counter-example in a `rtl/lint/bad_*` fixture or without a paragraph here — so
the guide, the linter and the fixture cannot drift apart.

Most of this is ordinary discipline. §9 flags two parts as **load-bearing**:
they hold up machinery this project depends on, and getting them wrong costs
more than style violations normally do. Those are marked.

---

## Enforcement, and what enforces what

Four layers, deliberately not one:

| Layer | Covers | Why not the others |
|---|---|---|
| `tools/lint-rtl.py` | CCV-L01 … CCV-L31 below | Project rules. The central one (CCV-L08) is a *relationship* between a case selector and an assertion elsewhere in the file, which no stock rule set expresses. |
| `verilator --lint-only` | width mismatches, inferred latches, unused and undriven signals, unsupported constructs | Already excellent at these. Reimplementing them would be strictly worse. |
| The three tools themselves | anything that fails to parse | The tool-support intersection is narrow (Stage 1a), so "it compiles everywhere" is a real check, not a formality. |
| `tools/check-cg.py` | CG-1 … CG-3, local clock gating (below), MACRO-4, the array clock gates, and the unit size cap (with check-ngd) | Two of the three are measurements, not syntax: an enable's depth in a synthesised netlist and its efficiency in simulation. Lint sees neither. |
| `tools/check-ngd.py` | NGD-1 … NGD-8, logic depth and hard macros (below) | A measurement of the mapped netlist: the stage, each module port against its budget, and the assembled block as a sum of parts. |

**On Verible.** §6 adds it as a fourth tool and says "lint enforces it" is
load-bearing for the whole X-safety approach. That second part is right and
this guide depends on it; the fourth tool is not. Stage 1a found Verible
unobtainable here and, more to the point, found the dependency poorly
motivated: CCV-L08 was never expressible in stock rules, so custom rules would
have had to be written against Verible's API regardless. The rules are the
artifact; the tool is an implementation detail. See finding F-5.

### Scopes

Not every rule applies to every file, and pretending otherwise is how a lint
layer gets switched off wholesale.

- **design** — `rtl/`, excluding `include/`, `generated/` and `lint/`.
  Everything applies.
- **tb** — `test/`, `spike/tb/`. `initial` blocks, delays and DPI imports are
  what testbenches are *for*.
- **probe** — `spike/cases/`. Tool probes whose job is to write deliberately
  non-portable assertions and find out what each tool does with them. Linting
  them for style would be linting the measurement instrument. Only CCV-L10
  applies, because a metacomment collision breaks the probe itself.

A single file may opt out:

    // ccv-lint: exempt CCV-L03 -- <why>

The reason is required. An exemption without one is a rule quietly disabled,
which is worse than no rule at all because it still looks enforced.

---

## Load-bearing: names and parameters are cross-language artifacts

§9: every signal and structure exists twice, once in the C++ timing model and
once in RTL, and §5 correlation diffs them against each other.

### Naming must be mechanically consistent across both

A signal that is `iq_issue_valid` in RTL and `issueValid` in the model imposes
a translation tax on every 4d debug session, permanently.

*Mechanically consistent* is not the same as *identical*. Each language keeps
its own idiom; what has to be total and reversible is the **mapping**:

| Artifact | RTL | C++ |
|---|---|---|
| parameter | `CCV_ROB_ENTRIES` | `ccv::kRobEntries` |
| event id | `CCV_EV_ISSUE` | `ccv::EV_ISSUE` |
| signal | `iq_issue_valid` | `iq_issue_valid` |

Signals keep `lower_snake_case` in both, so no mapping is needed at all for
the things §5 diffs most often. Parameters and event ids are generated
(below), so their mapping is applied by a script rather than by whoever writes
the next block.

Event schema **field names** are covered by this rule too, per §9. They live
in `schema/events.json` and reach both languages from there.

### Parameters need a single source of truth — a mechanism, not a convention

§9 is explicit that this is a mechanism decision. The reason is specific: ROB
depth exists as a swept knob in the timing model (Stage 4b) *and* as an RTL
parameter, nothing otherwise prevents them from drifting, and drift means a
correlation run silently comparing two differently-sized machines — a failure
that presents as a timing bug.

`params/ccv_params.json` is the source. `tools/gen-params.py` generates both
`sim/generated/ccv_params.h` and `rtl/generated/ccv_params_pkg.sv`.
`tools/verify.sh` fails if either is stale, and `tools/check-1d.sh` compares
the *values* in both languages against the source — which is the check that
would actually catch the failure §9 describes.

**Never write a structural constant in RTL or in the model.** Add it to the
source and regenerate.

Parameters carry a `status`, and the distinction matters as much as the value:

- `isa` — follows from the locked ISA. **Not ours to sweep**; the compiler
  already depends on it.
- `arch` — decided at a design session. Traceable, and not expected to move.
- `provisional` — a placeholder awaiting the stage named in `decided_at`
  (Stage 4a sizes it, 4b sweeps it). **The number moves.**
- `preliminary` — a width good enough to *wire*, for a field whose encoding is
  not decided at all. **The field's shape may move.**
- `tunable` — expected to move once the timing model runs.
- `target` — a physical target such as the 25 NGD envelope, not a structure
  size.

A sweep that varies an `isa` parameter is varying something the compiler is
built against. The status field is what makes that visible.

### Three packages, because the tier has to be visible at the use site

Status is not just metadata: it picks which package the parameter is
generated into, and the package name appears at every reference.

| Package | C++ | Meaning | What moves |
|---|---|---|---|
| `ccv_params_pkg` | `ccv::` | follows from a settled decision | nothing |
| `ccv_prov_pkg` | `ccv::prov::` | a sizing placeholder | the number |
| `ccv_prelim_pkg` | `ccv::prelim::` | no decided encoding at all | the field's **shape** |

So `ccv_prelim_pkg::CCV_L_W_OPCODE` announces itself as unfinished wherever it
is read, not merely where it is declared. That is the whole mechanism — a
comment next to the declaration is a comment nobody re-reads at the use site.

**The bottom two tiers are genuinely different obligations, which is why they
are not one package.** `provisional` says *we will pick a number*;
`preliminary` says *we do not yet know what this field is*. Collapsing them
would lose exactly the distinction a skeleton author needs.

### Churn: what you may safely do with a preliminary field

Every `preliminary` parameter carries a churn rating, and it rates the
**field**, not the number:

- **low** — only the number moves. Carrying it, storing it and comparing it
  for equality are all safe.
- **med** — the encoding is likely to gain or lose codes.
- **high** — the field's shape is likely to change. **Code that
  pattern-matches on its contents will be rewritten**; code that merely
  carries it end to end will not.

The practical rule for the Stage 3 skeleton: *carry* preliminary fields
freely, *decode* them only where the skeleton would be pointless without it,
and never build control flow on a high-churn field's contents. `opcode`,
`operand` (`CCV_L_OPERANDS_PER_LANE`),
`pred_state` and the external port's `tl_out`/`tl_in` are the high-churn ones
today; `docs/trust-report.md` is generated on every gate run and lists them
with everything that references them.

## Load-bearing: interface style constrains block-swap feasibility

**Settled, and not by preference.** §9 left this open, hedging toward plain
ports as the "safer default". Stage 1a closed it (finding F-4):

    %Error-UNSUPPORTED: Unsupported: Interfaced port on top level module

§2 makes block boundaries swap boundaries, and §1's swap mechanism requires a
hand-written C++ timing-model block and a Verilated RTL block to sit behind
the same interface in one executable — which means the boundary must Verilate
as a top-level module. SystemVerilog interfaces are refused at exactly that
boundary. Interfaces *inside* a block do work, but the one place they would
have paid is the one place they cannot be used.

**Rule (CCV-L09): plain ports, with consistent suffix conventions.** Packed
structs are fine and worth using where a boundary carries many related
signals — a struct port does Verilate. The `interface`/`modport` construct
does not.

Boundary ports follow the credited channel shape (the block-level grill-me),
named by CHANNEL, so instantiation and the swap harness stay mechanical and a
port reads the same in RTL, in the C++ skeleton and in the event schema. One
group of ports per SLOT, the payload typed:

    <chan>[_c<NN>][_s<K>]_valid     producer; one cycle ahead of the payload
    <chan>[_c<NN>][_s<K>]_payload   producer; typed ccv_<chan>_t
    <chan>[_c<NN>][_s<K>]_credit    consumer; credit return
    <chan>[_c<NN>][_s<K>]_stall     consumer; stall-invalidate
    <chan>[_c<NN>][_s<K>]_tid       producer; trace identity, ONLY under CCV_TRACE
    <chan>[_c<NN>]_wake             producer; one per channel instance

`<chan>` is `<src>_<dst>_<what>`, the channel's name without `ccv_`. Each
suffix appears only when its dimension exists: `_s<K>` on a channel of rate
above 1, `_c<NN>` (two digits) on a replicated channel where the name
refers to ONE of its copies. RCU, which owns all 32 lanes' copies, has
`rcu_lane_ops_c05_payload` (rate 1, so no `_s<K>`); the lane that IS copy 5
has `rcu_lane_ops_payload`, and the top's net is `rcu_lane_ops_c05_payload`.
A rated channel adds the slot: `ooe_rcu_issue_s2_payload`.
A slot's four signals share one prefix, so the group is found by name.

Per slot rather than an array of structs, deliberately: a packed array of
packed structs as a port is the one form Yosys 0.33 accepts and gets wrong
(CCV-L26, below).

(An earlier version of this section described a `_ready` handshake. The
grill-me replaced it with credits; the section had not caught up.)

**Boundary ports carry no stage tag.** Stage numbers are assigned per block at
4a, and a port name must not change when a block is retimed. The tag belongs
on the internal flop that drives the port: inside FET, `fet_dec_instr_valid`
is driven by something like `fet_dec_instr_valid_cf05h`. This matches the
rule that the stage tag is an implementation attribute rather than part of a
signal's identity (*Where the stage tag lives*, below).

**A block's port list is generated, never written.** `rtl/top/ports/
ccv_<blk>_ports.svh` is included between the parentheses of the module
header — in the stub and in the real RTL alike — so the two cannot disagree
on a port, and swapping one for the other is a file-list change.

---

## The rules

## Net naming

Every net's name states what it is, when it is valid, and which clock made it.
That last part is what turns naming from a readability convention into
something a checker can reason about — the stage tag is why CCV-L21 and
CCV-L23 exist at all.

### The shapes

```
signals   <name>[_<stage>][_n|_b]      iq_issue_valid_cs03h
                                        iq_flush_cs03h_n
                                        iq_en_cs03h_b

clocks    [<block>_]<domain>_clk[_b]   core_clk           top level
                                        sched_core_clk     gated, per block
                                        test_clk           async: no `core`
                                        sched_core_clk_b   inverted

reset     <block>_rst_r<NN><l|h>       sched_rst_r06h

enables   <name>_en[_<stage>][_n|_b]   ld_en_cs00h        a clock enable:
                                        pay_en_cs02h       what an always_ff's
                                                           `if` gates on

stage     <domain><block><NN><l|h>     c = core domain
                                        s = scheduler block
                                        03 = pipe stage
                                        h = posedge (l = negedge)
```

All lowercase, underscore-separated. Only parameters and localparams carry
upper case.

**The stage tag is required, not optional, on every net of a block's
sequential module (CCV-L29; DA, 2026-10-23).** The brackets above mark the
names that legitimately have none: a boundary port (*Boundary ports carry
no stage tag*, above), a common module's nets (*Not on a common module's
formals*, below), a purely combinational module's nets, which take their
instance's stage, and the clocks and reset taps, which have shapes of their
own. Everywhere else an untagged net is a hole in the stage rules, not a
style lapse: CCV-L21 and CCV-L23 key on the tag, so they never check it, nor
any flop or net that reads through it.

**`_n` and `_b` are always the outermost suffix**, after the stage tag. Mildly
ugly, and too entrenched to change.

- **`_n`** — the signal is *defined* active-low. A semantic property; carries
  no obligation a checker could test.
- **`_b`** — the *complement* of a value that also exists. CCV-L24 requires it
  to be driven through an inversion.

### The domain segment is the second-to-last segment of a clock name

`sched_core_clk` → `core`. `test_clk` → `test`. That placement is deliberate:
it makes "`_core_` means synchronous to the core domain" a **mechanical**
property rather than a reading convention, so lint can check it and an
asynchronous clock cannot accidentally be named as though it were synchronous.

Registered in `params/blocks.json`, along with the block letters.

### Reset has its own numbering space

A synchronous reset cannot be delivered globally in one cycle. It is pipelined,
balanced so de-assertion arrives everywhere on the same cycle, and how deep it
is when it reaches a block depends on physical distance.

So reset nets carry block letter **`r`**: `sched_rst_r06h` reads as "six stages
into the reset tree", and cannot be confused with a datapath signal at stage 6.
**Reset nets take no part in stage arithmetic** — their depth measures distance,
not datapath.

### Where the stage tag lives, and where it does not

- **On the net, never on a struct field.** An `issue_t` may be instantiated at
  stage 3 in one place and stage 7 in another, so the type cannot carry a
  stage. The field stays `valid`; the net is `iq_iss_cs03h`, referenced as
  `iq_iss_cs03h.valid`.
- **Not in the C++ timing model.** §9 keeps signal names identical across the
  two languages so §5 correlation needs no mapping, and the stage tag is an
  *implementation attribute*, not part of a signal's identity. Correlation
  matches the base name and carries the tag as metadata. A retimed RTL
  therefore still correlates against an unchanged model — which is the point,
  not a concession. **Event-schema field names carry no stage tags.**
- **Not on a common module's formals.** See *Module names* below.

### CCV-L28 — module names: a module's name says what it is

No comment says what a module is; its name does (DA's response OI-37). Every
module in `rtl/` takes exactly one of six shapes, each decidable from the name
and the block list in `params/blocks.json` alone:

| Shape | What it is | Its gate (CCV-L22) | Today |
|---|---|---|---|
| `ccv_<block>` | a block's top | gates `core_clk`, once | `ccv_ooe` |
| `ccv_<block>_w` | its hardening wrapper: the block and its repeaters, nothing else | none | `ccv_lane_w` |
| `<block>_<name>` | a sub-block, inside one block | none: runs on `<block>_core_clk` | `ooe_pick` |
| `ccv_common_<type>[_<name>]` | a common module, shared across blocks | none | `ccv_common_clk` |
| `<block>_common_<type>[_<name>]` | a common module within one block | none | — |
| `ccv_top` | the core top, the one named exception | none | `ccv_top` |

Anything else is a finding. A wrapper may carry a tag after `_w`: `_v<N>` for
a hard-reuse template, `_<NN>` for one instance's own wrapper (one with
feedthroughs), so every wrapper's name starts `ccv_<block>_w`. The generated
design (`rtl/top/`, `rtl/generated/`) takes the same shapes, checked by a pass
of its own since the per-file walk skips generated files. Testbenches and
harnesses are outside the namespace: they live in `test/`, `spike/` and
`sim/generated/`, and name themselves (`tb_*`).

**Why names, not markers.** `// Block:` and `// Reusable:` used to declare
this, and `// Ctech:` a ctech cell. A marker is a pragma a reader has to go
and find; a name is read at every instance, and a mistake in it shows at the
use site. So it stays **declared, never inferred**: inferring "common" from
"the clock is not named like a clock" would let every non-compliant file
exempt itself by being non-compliant.

**The block list is part of the rule.** A block name is one lowercase token,
since every shape splits at the first underscore: a block named `ooe_w` would
make OOE's wrapper read as a block top. `common` and `top` are not block
names, or `ccv_common_clk` and `ccv_top` would read as block tops. Where a
block states its `module`, it is `ccv_<name>`. The lint refuses each of these
in `params/blocks.json`.

**What the name gives the other rules:**

- A block top, wrapper or sub-block belongs to its block, whose letter is what
  CCV-L21 checks a stage tag against.
- A common module takes `clk`/`rst` as generic formals and is exempt from the
  clock-naming and stage rules: one instance of it lives inside many blocks and
  binds to each one's own uniquified clock, so a formal named for one block
  would read as a lie in every other.
- A common module's type is what some rules key on: `chk` is an interface
  checker (CCV-L14, CCV-L15), `ctech` a ctech cell (CCV-L27). Today's common
  modules are `ccv_common_clk` (the clock gate), `ccv_common_rpt` (the
  sequential repeater), `ccv_common_ctech_icg` (the ICG, one definition per
  view), `ccv_common_chk_<kind>` (the six channel checkers) and
  `ccv_common_chk_bank` (the generated checker bank).

The counter-examples are `rtl/lint/bad_module_names.sv` and
`rtl/lint/bad_blocks.json`, and `tools/check-1d.sh` looks for each one's
refusal by its own name. The compliant side is one fixture per shape, all of
the lint fixtures' own block `reference`: `ccv_reference.sv`,
`ccv_reference_w.sv`, `reference_gated_enable.sv` and
`reference_common_xprop.sv`.

### CCV-L02 — every macro user names its own clock and reset

There is no single clock name the assertion macros can hardcode. Each block
gates `core_clk` on entry and uses the uniquified result, so `sched_core_clk`
and `alu_core_clk` are different nets; reset is worse, since which stage of the
distribution tree reaches a block depends on physical distance.

So each file supplies its own:

```systemverilog
`define CCV_CLK sched_core_clk
`define CCV_RST sched_rst_r06h
  ... module body, `CCV_ASSERT(...) as usual ...
`undef CCV_CLK
`undef CCV_RST
```

The inner macros expand at *use* time, so each file genuinely gets its own
clock — verified in all three tools. **The `` `undef `` is required**: a macro
outlives the file in a shared compilation unit, and without it the next file
silently inherits this one's clock. Use the `_AT` forms directly for a module
needing two clocks, which under §6 should not exist outside DFT.

### CCV-L19 — lower_snake_case

Only parameters and localparams carry upper case.

### CCV-L20 — clocks are named as clocks, and used only as clocks

A net driving a clock edge must match the clock shape, and its domain segment
must be registered. Conversely a clock may appear only in an edge expression
or a port map — the block's gate is `ccv_common_clk`'s `gclk` port, which is the
whole reason `<block>_core_clk` exists. Anywhere else is a clock read as data.
A clock built from a clock with logic is CCV-L27's business: only a ctech cell
does that.

**How an assignment is read.** CCV-L20, L23 and L24 all read assignments,
and read as a pattern a comparison looks like one: `a == b`, or `a <= b` in
a condition or a macro call. The lint counts neither. An `=` that starts
`==` is a comparison, and nothing inside parentheses is an assignment's
left-hand side. Refusing one consumes nothing after it, so a macro call
with no semicolon, `CCV_ASSERT(n, a == b)`, no longer takes the `always_ff`
after it as its right-hand side (OI-40). `rtl/lint/reference_compare.sv`
must stay silent, and two findings behind a comparison in
`rtl/lint/bad_naming.sv` must name the net that is wrong.

Because `_core_` marks synchronous, an `always_ff` mixing a `*_core_clk`-
generated signal with a `test_clk`-generated one is a crossing detectable from
the names alone. Nothing uses `test_clk` yet; it is registered so the first
crossing is a finding rather than a surprise.

### CCV-L21 — stage tags are well-formed and consistent

For every flop, the tag on the assigned net is checked against the block that
generates it:

- **domain letter** matches the domain of the generating clock — a signal
  labelled for the wrong domain is how a crossing hides;
- **edge letter** matches `posedge`/`negedge`;
- **block letter** is registered, and is the block the module's name gives
  (CCV-L28), or `r`.

### CCV-L29 — every net of a block's sequential module carries a stage tag

DA, 2026-10-23. In a block top, wrapper or sub-block (CCV-L28) that holds an
`always_ff`, every net declared at module level or in a generate block is
named `<name>_<domain><block><NN><l|h>[_n|_b]`. A combinational net takes
the stage CCV-L23 gives it: the latest stage it reads, or, read only by the
stage-N register it feeds, N - 1 (its D side).

Not nets, and so not held to it: a port, a parameter, a struct's field, a
function's or task's local, and a local declared inside a procedural block.
Exempt by their own shapes: clocks (CCV-L20) and reset taps
(`<block>_rst_r<NN><l|h>`, *Reset has its own numbering space*). Exempt as
modules: a common module (CCV-L28), whose nets live in many blocks, and a
module with no `always_ff`, an inner helper timed as its parent's logic,
whose nets sit at whatever stage its instance does, as a struct type's do.

**Why it is a rule and not a convention.** CCV-L21 checks a flop's tag
against its clock and block, and CCV-L23 checks the stage arithmetic, and
both skip any name without a tag. One untagged net is enough to hide a
stage skip: `q_cy02h <= x_nx; assign x_nx = d_cy00h;` advances two stages
through one flop, and neither rule sees it (`rtl/lint/bad_naming.sv`).

**The ratchet.** The nets that stood when the rule was made are listed in
`rtl/stage-ratchet.json`, by module. Their owner tags each one at the stage
the arithmetic gives it, or removes it, and takes its entry off the list.
The list only shrinks: lint refuses an entry whose net is now tagged or
gone, and an entry not in `tools/stage-ratchet-baseline.json`, the list as
made, which only the rule's owner writes. `tools/check-1d.sh` holds the
rule to its fixtures: two untagged nets refused, one at module level and
one in a generate block; `ccv_reference.sv`'s field and locals silent; and
the ratchet excusing a listed net, and refusing an entry that now meets the
rule and one never in the baseline.

### CCV-L30 — a name is declared before any use of it

Daniel, 2026-12-07. A net, variable or localparam declared in a module is
declared above its first use, as IEEE 1800 requires. Verilator and Yosys's
`read_verilog` accept a later declaration; `read_slang`, the gate's
front end since Yosys 0.71, refuses it. The gate's reads passed
`--allow-use-before-declare` (`tools/ccv_slang.py`) only until the uses
that stood when the rule was made were fixed; the last went on
2026-12-13 (IN-44), and so did the flag. The fix is to move the
declaration up. A function's or task's local and a loop variable are
scoped where they are declared, and are not held to it.

**The ratchet.** Those uses are listed in `rtl/declare-ratchet.json`, one
entry per file, module and name. Each module's owner moves the declaration
up and takes its entries off the list. The list only shrinks: lint refuses
an entry that is now declared first or gone, and an entry not in
`tools/declare-ratchet-baseline.json`, the list as made. Once the list is
empty, lint refuses the flag in the read until it is removed.
`tools/check-1d.sh` holds the rule to `rtl/lint/bad_declare.sv`: a late
declaration refused, an early one silent, and the ratchet excusing a listed
use, refusing a stale entry and one never in the baseline, and refusing the
flag once the list is empty.

### CCV-L31 — no Verilog-95 type, and a declaration carries no value

Daniel, 2026-12-12: "no wire type and declaration and assignment are
separate", and "we should also avoid reg type. The reg and wire types are
archaic v95 forms." Every net and variable is `logic` (or `bit`, an
integer type, or a typedef); `wire`, `reg` and the other Verilog-95 net
types (`tri`, `wand`, `wor`, `supply0`, …) are refused, in ports as in
declarations, in design RTL and testbenches alike. In design RTL a
declaration carries no value: it is declared, then driven by `assign` or a
procedural block.

```systemverilog
logic [S-1:0] pay_en;               // not: wire [S-1:0] pay_en = valid_q;
assign pay_en = valid_q;
```

Why the value goes. `wire x = e;` is a continuous assignment the lint's own
reading did not see (CCV-L23 read only `assign` and always blocks), so the
stage tags of 737 such nets went unchecked, and eleven were a stage off.
And `logic x = e;`, the form a keyword swap leaves, is only an initial
value: simulation starts there and synthesis drops it, so the net is
silently undriven. A testbench may still give a variable its starting
value (a formal harness's `boot = '0`), and so may a package; a parameter,
a localparam and a loop variable are not declarations in this sense. Two
`test/yosys/` fixtures keep a `wire` (the fault they provoke is two
drivers on one net) and `test/formal/fv_gclk.v` keeps its `reg` (it is
read as Verilog-2005), each by a CCV-L31 exemption; a library's own cells
(`test/ctech/vendor/`) are kept verbatim.

**The rewrite.** `tools/split-decl-init.py FILE...` rewrites a file into
this form and leaves alone, with a note, a declaration in a macro body. A
`reg` with a value keeps it as `logic x = v;`, since on a variable it is an
initial value either way. The netlist does not change. A net the lint can
now read may show a stage tag that was wrong all along; retag it in the
same change.

**The ratchet.** The declarations that stood when the rule was made are
listed in `rtl/v95-ratchet.json`, one entry per file, module and name. Each
file's owner rewrites it and takes its entries off. The list only shrinks:
lint refuses an entry that is now a plain declaration or gone, and one not
in `tools/v95-ratchet-baseline.json`. The generated trees (`rtl/top`,
`rtl/generated`, `test/top`) hold none, and lint reads them too.
`tools/check-1d.sh` holds the rule to `rtl/lint/bad_v95.sv`: each refused
form refused, the plain forms silent, the ratchet excusing a listed one and
refusing a stale entry and one never in the baseline, a testbench's initial
value silent, a `wire` in a generated copy refused, and the rewrite's
output passing.

### CCV-L23's declared feedback — the back edge of a register loop

OA's ruling on TI-38 and DA's decision, 2026-10-23. A select loop reads
backwards across stages by design: in `ooe_sched` the request and ready
registers (stage 03) read the grant register (stage 04), which their own
values feed, because V-65's same-cycle confirmation needs it. Retagging
would describe a wait that does not exist. So the read is declared, with
the alignment the loop has, and CCV-L23 holds it to that alignment instead
of to `max(inputs) + 1`.

The declaration is a waiver on the alignment check, not on the naming. Even
a feedback read keeps its stage tag, and the tags must give exactly the
alignment declared: the naming shows how many cycles the loop takes, and a
feedback net tagged a stage off is refused like any other (DA: "Even for
feedback signals, the stage alignment is important. The naming convention
helps us to see how many cycles the loop takes. The right place for the
waiver is on the check that uses the naming to verify alignment - the
waiver can then be specific to the feedback alignment that we expect").

A declaration lives in the `waivers/` directory beside the module's RTL, in
`<module>.feedback.json` (`rtl/<blk>/waivers/`, with every other override;
the user, 2026-12-25):
`{"reads": {"<reader>": {"from": {"<read>": <stages ahead>, ...}, "loop":
["<R0>", ..., "<Rk>"], "by": "OA", "date": "…", "why": "…"}}}`, one entry
per reading net. The lint refuses it, and the stage skip stays reported,
unless:

- `by` is the architect who owns the module's block, and no one else
  (DA-135): MA for `rtl/miu/` and `rtl/dcu/`, OA for `rtl/ooe/`, RA for
  `rtl/rcu/`, AR for every other directory. A cross-module loop whose
  named instances lie in more than one block is signed by each of their
  architects, `"by": ["OA", "MA"]`, exactly those. A declaration is
  reviewed before it is listed, and the list shrinks only by review;
- the reader reads it: a stale declaration is refused;
- the reader and the read both carry stage tags, and the read's tag lies
  exactly `<stages ahead>` stages past the reader's, one or more (a read
  the plain arithmetic accepts needs no declaration). Only then does the
  read leave `max(inputs)`, for that reader alone;
- the loop exists. With no `loop`, some register the read comes from,
  through combinational logic, has a next value that depends, through
  combinational logic, on a register the reader is (or feeds): the read is
  the back edge of a two-register loop. A longer loop (OA's rev 191:
  `ooe_sched`'s ready, grant and gl) names its registers in order, and the
  lint traces that exact path: the reader is R0 or feeds its next value,
  each register's next value depends combinationally on the one before it,
  and the read comes from Rk. A hop it cannot trace refuses the declaration.
  Reachability alone would accept almost anything in a scheduler, which is
  why the path is named and not searched for. Conditions count as
  dependencies, an `if`'s or a `case`'s selector as much as a right-hand
  side.

Timing is not exempt: check-ngd measures the loop whatever the tags say.
`tools/check-1d.sh` holds it to `rtl/lint/reference_loop.sv` (a two-register
loop one stage ahead, and a listed three-register loop two ahead: silent)
and `rtl/lint/bad_feedback.sv` (a declaration with no loop, one not an
architect's, one for a read not made, the loop undeclared, a listed hop that
does not exist, a three-register loop not listed, a loop declared at an
alignment its tags do not give, and one with no alignment: each refused).

**A declared bypass** (DA, 2026-10-23, OI-72 (A): "We should scrutinize all
cases like this, so it's good that the lint mechanism is forcing a waiver.
But based on the code I do agree that this is a standard bypass mux around
the main array structure and that we can waive"). A reader at stage N that
reads a later pipeline copy of its own stage's register, because the table
it otherwise reads is written a cycle late (`ooe_rendep`'s G-2 hits: G-2's
registers hold G-1's names a cycle on, and `ooe_prodmap` records them a cycle
later), is declared in the same file: `{"bypass": {"<reader>": {"from":
{"<register>": <stages ahead>}, "by", "date", "why"}}}`. The lint refuses it,
and the stage skip stays reported, unless `by` is an architect, the reader
reads the register, both carry tags whose difference is exactly the offset
declared, and the register is that many stages on from a register at the
reader's stage in the reader's own pipeline (its block letter), each hop
traced through the data a register is loaded with, never its enable. A
register loaded from another pipeline is off the reader's path. Each
declaration is reviewed one by one, never accepted as a class. The read it
declares counts at the stage it stands for, its register's less the offset,
the reader's own (OI's rev 189, OA's rev 212): the reader's other inputs stay
held to the arithmetic, and a reader whose other inputs are all a stage
earlier is still its own stage (`reference_loop.sv`'s `hit2_cy02h`).
`rtl/lint/reference_loop.sv`'s `hit_cy02h` passes; `bad_feedback.sv`'s bypass
of another pipeline's register, and one declared two stages ahead where the
tags give one, are refused.

**A declared table** (DA rev 131, 2026-11-22: "Adopt the table form with all
seven conditions"; OA 452, OI-187). An array written at its writer's stage
and read long after, through an index at the reader's own stage, fits
neither form above: `ooe_ratmap`'s parked table (32 x 64, written cq04h,
read cq01h) is parked by a demotion and read by a restore, neither a loop's
back edge nor a later copy on the reader's pipeline. It is declared in the
same file: `{"table": {"<array>": {"readers": ["<reader>", ...], "by",
"date", "why"}}}`. Its reads count at the reader's stage, as a bypass read
does, and the lint refuses the declaration, leaving the stage skip reported,
unless all seven hold:

1. `by` is an architect, each declaration reviewed alone, and each listed
   reader reads the array (a stale one is refused).
2. The array is an array: an unpacked dimension of 2 or more words, read
   only through an index. A plain register can never be declared, so the
   form cannot hide a scalar stage skip.
3. The array keeps its writer's tag: tagged one past its write data's
   latest stage (its data, index and enable), by the plain arithmetic, and
   written only in an `always_ff` under an enable.
4. The index the reader uses is tagged, at the reader's own stage (or, for
   a register reading it, its D side). The read counts at the reader's
   stage; the reader's other inputs stay held to the arithmetic.
5. The module holds an assertion naming the write enable and the read (the
   array or the reader's index), that a word is never read in the cycle it
   is written, or a cycle after if the write is flopped: any same-cycle
   forward is a bypass and is declared as one. The block's bench runs it,
   and a control that breaks it fails (the module owner's).
6. Timing is not exempt: check-ngd measures the read path whatever the tags
   say.
7. `tools/check-1d.sh` holds it: `rtl/lint/reference_table.sv`, ooe_ratmap's
   shape, passes; `bad_table.sv`'s declared scalar, index a stage early,
   array tagged past its writer, reader that does not read, declaration by
   OI and module with no assertion are refused, and the shape undeclared is
   refused by the arithmetic.

**A table with two writers** (OA-479 (b); approved by Daniel, DI-42, and
to TI on 2026-11-24). A declared table may have one loop writer, whose back
edge is the table's own read (a reader's read-modify-write), and later
writers from other pipelines at the same port, as `dcu_bctl`'s fold table
(`ft_q_cc03h`, written by the store fold at cc02h and the fill's cc04h grant
flops). The declaration lists them: `"writers": [{"name", "stage", "loop":
true, "enable": [...]}, {"name", "stage", "enable": [...], "from": [...]},
...]`. The lint refuses it, the port's stage skips staying reported, unless,
beyond the seven conditions:

(i) Every writer is listed with its stage: exactly one loop writer, at the
    table's stage less one, whose write reads a listed reader; every other
    writer later than it. A tagged register past the loop writer's stage
    that reaches the write port and is not a listed writer's is an
    undeclared writer, refused.
(ii) Condition 3 holds for each non-loop writer: its data, index and enable
    (`enable` and `from`) are registers tagged at its stage, held to the
    arithmetic up to the write port, and each reaches the port (a stale one
    is refused). Only the port's own nets may read them at the loop
    writer's stage; the table's tag is the loop writer's, one past it.
(iii) Condition 5 names every non-loop writer's enable twice: in an
    assertion with the read (the array or a reader's index), that no lookup
    reads a word that writer wrote in that cycle or the next (a forward is a
    bypass, declared as one), and in one with the loop writer's enable, that
    the two never write the port in the same cycle.
(iv) `tools/check-1d.sh` holds it: `rtl/lint/reference_table2.sv`, the fold
    table's shape, passes; `bad_table2.sv`'s unasserted second enable,
    undeclared third writer and missing write-conflict assertion are refused.
    Timing stays check-ngd's (condition 6).

A table may be row registers (DI-51): a generate loop of rows, each written
under an enable comparing a tagged index with the row's number, and read by
a loop selecting a row by the same compare. The compare's tagged side is
then the read's index, held to condition 4 (at the reader's stage), and a
writer's enable may be a net reaching the rows through the generate block.
A row's own read-modify-write (its next value reading the row through the
loop variable, written back to that row) takes its compare from the write's
enable (DI-53). A read the plain arithmetic already passes, such as one at
the table's own stage, needs no listing.
`reference_table3.sv` (passes) and `bad_table3.sv` (a row compare a stage
early, refused) hold it.

**A table read through an input port** (OA-492 (3)). A sibling's hold
register, written at its stage and read here a stage early, never in a
cycle it is written, is declared in the reader's `<module>.feedback.json`:
`{"tables": {"<input port>": {"reader", "ahead", "writer":
"<instance>.<register>", "assert", "control", "by", "date", "why"}}}`
(`"table"` takes the same entry). The lint refuses it unless `by` is an
architect; the reader reads the port; `ahead` is the port's stage less the
reader's own; in every parent instantiating the module, the port is fed
directly by that instance's output driven by that register; the module
holds the named assertion that the read never meets a write; and the
bench names its control. Then the read counts at the reader's stage.
The writer's register may reach its output through the writer's
combinational logic, never another register (OA-496: a sibling child's
table, as u_map's read by u_dep; `reference_mtpp.sv` passes,
`bad_tport2.sv` is refused). A writer so declared may be fed from later
stages: its inputs whose every path to an output passes through the table
register are its table's write, excused at the connection (OI-217): only
where the input's cone inside the writer ends solely at the declared
registers' next value or enable, no other register or output the parent
reads (an output left unconnected, or whose net the parent names nowhere
else, reaches nothing, OI-219), and only while the table verifies in the
same run (OA-497; `reference_ttp.sv`). The cone may pass through
write-pipeline registers whose whole fanout ends at the declared
registers or at another such register; a register that feeds nothing, or
only an output the parent does not read, is a dead end and counts as one
(OA-500: u_map's write stage at 02; `reference_pttp.sv`). An input
reaching anything else, through one extra fanout of a pipeline register
too, or a writer whose table does not verify, keeps its back edge
(`bad_conn5.sv`, `reference_xttp` the extra fanout).
`reference_tpp.sv` (with `reference_tpr.sv`, `reference_tpw.sv`) passes;
`bad_tport.sv`'s wrong `ahead`, port fed through logic and missing
assertion are refused.
The writer may instead be the parent's own register, `"writer":
"<register>"` (OI-226: `ooe_rob_w`'s held redirect words read by the
`ooe_redir` it instantiates, OA-487): a register of every parent, at the
port's stage, feeding the port directly as its only net, the other terms
as above (`reference_otpp.sv` passes; `bad_tport3.sv`'s parent wire and
unsigned declaration are refused).
A register-free module (nothing beneath it holds a register or latch)
has no clock to hold an assertion: its table's assertion is then looked
up in every parent instantiating it, and must name the table, reading the
net the parent connects to the port or the register that writes it,
directly or through the parent's combinational nets (a check net, as
`ooe_decrx`'s `chk_rdwr_cq02h`) (OI-230 (g), OA 514); a module with a register holds its own. A table so
verified also excuses its port's back edge at the connection, within its
`ahead`. Any `` `CCV_ASSERT* `` macro the assertion header defines carries
the label, `_T` and `_AT` included, read at its NAME argument, here and
in every declared form (OI-230 (f)). `reference_gtp.sv` passes;
`bad_tport4.sv`'s three are refused.

**Across a connection** (OA 481-483; TI-554..556; MI-35). A child's port
tags are its own numbering, not its parent's: a parent may feed a child's
`cq01h` input from a `cq04h` net. So a connection is held to the
arithmetic relatively. For each instance and each child output O that
depends, through the child's own nets and registers, on a child input I,
the parent's nets must give P(O) - P(I) >= S(O) - S(I): no output is
tagged earlier than the child's own latency from that input allows. The
deficit, (S(O) - S(I)) - (P(O) - P(I)), of exactly 1 through a register
is OI-65's same-stage feedback, exempt as it is inside a module; any
other deficit is fixed or declared. A child with no register of its own
(an inner helper) is its parent's logic: its ports carry no stage and a
path through it counts zero. A connection whose port or net carries no
tag is a finding, except a block top's own boundary ports, which carry the
schema's channel names. A child's own reach from input to output traces
its register-free children, recursively, as its own logic, and stops at a
child with any register (OI-227 (e): `ooe_select`'s gnt and rhold reach
grant through `ooe_pick`; `reference_gp.sv` passes, `bad_conn9.sv`'s
registered grandchild is refused). Out of scope, by name: children with a register
under `rtl/common`, `rtl/ctech`, `rtl/macro` and `rtl/clk` (library
modules); a register-free one there is a helper like any other (OA 485).
And the generated design (`rtl/top`, `rtl/generated`), whose
channels cross repeaters by `params/links.json` and are held there.

Through a register-free helper, a deficit of 1 is exempt only when the
helper's input reads one parent register and its output feeds, through
the parent's combinational nets, that register's next value or enable and
nothing else (OA-488 (1)). The input may combine that register R with
other nets (OI-226: `ooe_rename`'s carry-save sums of a remainder with its
frees and take): its combinational cone's sources are R and nets tagged at
or before the helper output's own stage, nothing later and nothing
untagged; an output whose nets nothing reads reaches nothing (OI-219)
(`reference_csp.sv` passes; `bad_conn8.sv`'s `reference_lcsp`, with a net
past that stage, is refused).

A function call is logic, not a net (OI-226): every graph these checks
trace reads a call's arguments and, for a function of the module, the
module nets its body reads, never its name, and a function or task ends
the always block before it (`reference_fnp.sv` passes; `bad_conn8.sv`'s
cones leaving out a call's register argument, or the register its body
reads, are refused).

A register read back a cycle on, with no loop (OA 513, OI-229 option B:
`u_ren1`'s lanes reading `u_rd`'s head read of rename 1's `p_v`,
`p_gkm` and `p_pkm`), is declared `{"readback": true, "from": {"cone":
[<parent registers>], "ahead": {<register>: n}}, "via":
["<inst>.<input>><output>", ...], "assert", "control", "by", "date",
"why"}`, with no `"loop"`. The lint verifies that the sources of the
input's net lying past the stage the reader's outputs allow it (parent
registers and sibling outputs, through the parent's combinational nets,
its register-free children and the named crossings, each a combinational
path that reaches the input) are exactly the cone, each `ahead` its
stage less the input's tag; and that no closing path exists: no output
the input reaches feeds, through the parent's combinational nets and any
child's combinational path, a cone register's next value or enable. A
read-back that closes is a loop and refused (`reference_bkp.sv` passes;
`bad_conn10.sv` is refused). The cone may be the parent register that
feeds the input directly, with no crossing (OA 514: `u_ren1nr`'s
`pn_gname` and `pn_pname` reading group N's names in `m_gname_cq04h` and
`m_pname_cq04h`; `reference_bnp.sv`).

A loop closed by the parent's own registers (OI-207, OA-489) is declared
with `"from"` naming the parent register the child input reads, and
`"loop"` listing the reader's output(s), then the parent registers in
order, the last being `"from"`; each hop is traced (the first register's
next value or enable reads a listed output's net, each later one the
register before it, through combinational nets only), and `ahead` is
`"from"`'s stage less the input's tag. A hop may cross a register-free
helper unnamed, as the parent's logic (OI-213; `reference_hp.sv`), and any
child through a combinational path named in the loop as
`"<inst>.<input>><output>"` (OA-494; `reference_xp.sv`); a named crossing
of a registered path is refused (`bad_conn3.sv`). OA-495 adds two more:
`"from"` may be a cone, `{"cone": [<parent registers>], "ahead": {<register>:
n}}`, when the input reads combinational logic over several parent
registers. Every register that reaches the input through the parent's
combinational nets and crossings must be listed, and every listed one
must reach it, each `ahead` matching its tags; the loop's last hop is one
of them (`reference_cnp.sv`). A cone may also name a crossing of a sibling,
`"<inst>.<input>><output>"`, whose output it reads and whose input traces
back, through the parent's combinational nets, only to listed registers;
every sibling output the cone reads must be so named (OA-498;
`reference_kp.sv`, `bad_conn6.sv`). Or the cone may name the sibling's
output directly, `"<inst>.<output>"`, its `ahead` from its net's tag, only
where that sibling's tags are verified in the same run: it has a timing
unit and is not on `rtl/stage-ratchet.json` (OA-499). The two compose: a
crossing of a register-free helper may read such a listed sibling output,
its input tracing to listed registers and listed sibling outputs only (the
leads' `u_go.lane_v_cq02h` through `u_ren1.lane_v_cq02h>l_v`, OA-501;
`reference_lkp.sv` passes, `bad_conn7.sv`'s cone omitting the sibling
output is refused). check-1d names a fixture's sibling a verified unit
through `CCV_LINT_FIXTURE_UNITS`, which lint honours for `reference_*`
modules only. And a hop may cross a child through one of
its registers, `"<inst>.<input>><register>><output>"`, where the input
reaches that register's next value or enable and the register reaches the
output, each combinationally (`reference_rhp.sv`); `bad_conn4.sv` holds
both refusals. A `<module>.feedback.json` whose `waivers/` directory sits
beside no `.sv` defining its module is refused, since the lint would never
read it (MI-44), and so is one outside a `waivers/` directory. `reference_pp.sv` holds both;
`bad_conn2.sv`'s untraced hop and helper feeding a second register are
refused.

A back edge across the boundary, a loop through two children, is declared
in the parent's `<parent>.feedback.json`: `{"reads": {"<inst>.<input>":
{"from": "<inst>.<output>", "ahead": N, "loop": ["<inst>", ...],
"assert": "<label>", "control": "<name>", "by", "date", "why"}}}`. The
lint refuses it unless `by` is the block's architect; the input is fed by
that output's net; `ahead` is the stages that net lies past the input's
own tag; `loop` lists the instances from the reader to the writer and each
feeds the next through the parent; and the parent or the reader holds
`CCV_ASSERT(<label>, ...)` for the hazard the stale read opens, run on the
block's bench, with `control` the bench control that breaks it (OA 481
(3)); either may be a list (MI-40 (4)), and each control must be named
somewhere under `test/<block>/` or `sim/<block>/`, as the bench registers
it. A declaration the connections no longer show is refused. The back
edges that stood when the check was made are on `rtl/conn-ratchet.json`,
one per (parent, instance, input) with its tags, deficit and kind; it only
shrinks. `tools/check-1d.sh` holds it: `reference_top.sv` (with
`reference_rd.sv` and `reference_wr.sv`, the MIU L0 refill's shape) passes;
`bad_conn.sv`'s undeclared back edge, untagged port, wrong `ahead`, loop
that does not close, missing assertion and unnamed control are refused, and the ratchet
excuses, and refuses a stale or an unlisted entry.

A loop that closes through another block (MA 707 on MI-262: MIU's
`ids.qid` goes out on the request's `req_id`, DCU answers with it, and
`rcap` brings it back) adds the leg it runs outside the parent:
`"outside": {"through": "<block top>", "out": "<port>.<field>"` or a list
of them, `"back": "<port>.<field>"}`, with `loop` listing the block top,
once, between the instance whose output leaves on `out` and the one
`back` reaches (`{i}` in a field only in a loop written per writer). The
lint refuses it unless `by` also holds that block's architect; each port
is the parent's output and the block's input (or the reverse for `back`),
of one channel type, with the field in it; an output of the instance
before reaches `out`'s field; `back`'s field reaches an input of the
instance after; and, in the block, through its children, `back`'s field
depends on `out`'s. A channel port is read by field (`port.field`) and
assigned whole from one element per field, which is how the lint tells
the fields apart. The leg is checked by structure, not by cycles: the
other block's latency may vary, so `ahead` stays the stages the net
lies past the reader's input in the parent. `tools/check-1d.sh` holds
it: `reference_lgtop.sv` (with `reference_lgblk.sv`) passes;
`bad_conn15.sv`'s eight are refused, and a leg through a DCU-placed block
signed by OA alone is refused.

### CCV-L22 — a block runs on its own gated clock

No `always_ff @(posedge core_clk)` inside a block, except the wake detector
and the block's reset flop stages (Daniel, 2026-12-23; AR 598). A reset
stage must run whatever the gate does, so it may sit on the ungated clock.
The lint knows one by name: an always block each of whose statements copies
`rst_n`, or an earlier stage, into an `<x>_rst_r<NN>h_n` register, and
nothing else.
A block receives one clock, `core_clk`, ungated, and gates it as its first
act, inside itself (see *The top level* below). Clocking logic on the
ungated net **silently defeats that gate**: the design still works, produces
identical results, and never saves the power it was supposed to. Nothing in
simulation shows it, which is exactly why it needs a rule.

The gate is `ccv_common_clk` (`docs/clock-gate.md`): a block top with
sequential logic must instantiate it with `.clk(core_clk)`, and runs on its
`gclk`. The sleep policy, the registered wake and its hold, and the ctech ICG
are all inside it, so no block builds its own. The wake detector the exception allows
is the edge detector a block needs for a level-sensitive wake source, such as
a stall that releases.

```systemverilog
ccv_common_clk u_cg (
  .clk(core_clk), .rst_n(sched_rst_r06h_n),
  .quiesced(sched_idle_cs03h), .stalled(sched_blocked_cs03h),
  .hyst_quiesce(sched_csr_hyst_q), .hyst_stall(sched_csr_hyst_s),
  .wake({ooe_sched_wake, lane_sched_wake}),
  .cg_override(sched_csr_cg_ovr), .te(1'b0),
  .gclk(sched_core_clk), .gated(clk_gated));
```

`check-top-pure.py` R7 checks the same thing on the elaborated netlist: every
block has exactly one `ccv_common_clk`, on its `core_clk` port, and its
`clk_gated` port is that gate's `gated`.

**Only a block top gates, and a sub-block never sees `core_clk`** (OI-37).
The module names say which is which (CCV-L28), so the rule reads:

- a wrapper, a sub-block or a common module that instantiates
  `ccv_common_clk` is refused. A second gate inside a block would make a
  sleep decision where the block's quiescence and stall are not visible;
- a sub-block that names `core_clk` is refused. It takes `<block>_core_clk`,
  which its block top's gate makes, and on `core_clk` it would escape the gate
  as silently as a flop in the top would;
- a sub-block on another block's clock (`ooe_core_clk` inside a `lane_*`
  module) is refused: a crossing nobody declared.

### CCV-L27 — every clock gate is the ctech ICG

Outside `rtl/ctech/`, no clock is built from a clock with logic, and no
`always_latch` exists. A clock gate is `ccv_common_ctech_icg`, reached through
`ccv_common_clk` (a block's gate) or `ccv_common_array_cg` (an array's,
MACRO-4; Daniel, 2026-11-28): those two modules, and no other, may
instantiate the cell (`rtl/lint/bad_module_names.sv`'s `reference_own_icg`
is refused). It is simulated as a latch and an AND gate, and synthesised as
the library's ICG cell, whatever synthesis would have inferred (see
`docs/clock-gate.md`, *The ctech layer*).

A hand-built `assign x_clk = core_clk & en` works in every RTL simulation. In
silicon it glitches whenever `en` moves while the clock is high, and synthesis
may or may not recognise it as a gate. Renaming a clock (`assign a_clk =
b_clk;`) is wiring, and is allowed.

The rule also ties the name to the directory. A ctech cell is
`ccv_common_ctech_<cell>` (CCV-L28), defined once per view in
`rtl/ctech/<view>/`: a module so named anywhere else is refused, and so is any
other module in a view's directory, since the name is what exempts a file from
CCV-L08's clock check and from this rule. The name says which cell, the
directory which view. A library view's `lib_cells.v` holds the library's port
declarations, not our RTL, and is not linted.

A hard macro is tied the same way: `ccv_common_sram_<ports>`, one of the
cells `MACROS` lists, in `rtl/macro/`, and nothing else there (see *Hard
macros*).

### The top level: block instances and nets, nothing else

`ccv_top` holds hardening wrappers and the nets between them, and each
wrapper holds its one block, its sequential repeaters and the nets between
them. Neither level has a gate, flop, constant tie-off or clock gate, or glue
of any kind, outside a block or a repeater. This is a hard rule, for three
reasons:

- **Everything can be validated at the top.** Pure connectivity is what
  `check-top-wiring.py` checks bit for bit against the C++ skeleton. Logic
  there would be neither a block nor wiring, so no check would own it.
- **The floorplan can abut the blocks.** A top-level cell needs somewhere to
  sit, and glue between two blocks is what stops them touching.
- **Sleep is a block's own decision.** A block enters sleep on local
  quiescence or stall, signals that are internal and stay internal. So the
  clock gate belongs inside the block, next to what drives it. A top-level
  gate would need those signals brought out as ports.

What the rule moved:

- **The clock gates.** Each block now takes `core_clk` ungated and gates it
  itself, where the top used to build `<blk>_core_clk` from a `sleep_ok`
  port.
- **The CSR star's tie-offs.** CRU's own slot in its star vectors was tied to
  zero at the top. It now has no slot, and the vectors index the other 44
  instances.

**One exception, and it observes.** Under `CCV_CHECK` the top also holds the
checker bank. Its ports may take constants (its configuration). It may drive
nothing, and it is absent from every synthesis view. The bank learns a
receiver's gate state from `clk_gated`, an output port each block has only
under `CCV_CHECK`, as `_tid` exists only under `CCV_TRACE`. That is an
observation, not a control: the decision to gate stays inside the block.

**Enforced on the elaborated netlist** by `tools/check-top-pure.py`, in
`check-top.sh`, for both the synthesis and checking views, at the top and in
every wrapper:

- every cell is what that level may hold: at the top, exactly the 45
  wrappers; in a wrapper, one block and its repeaters;
- no constant on any block or top port;
- every bit a block reads has one driver;
- every bit a block drives is read.

Seven impure copies must each be refused for the rule they break: the old
clock gate, a tied reset, a top-level flop, a floating input, an unloaded
output, and a clock gate and a tie-off inside a wrapper.

What the rule doesn't yet give is *full* abutment. Every net would have to
join neighbours, and today `core_clk`, `rst_n`, the kill broadcast and the
CSR star fan out across the core. That is Q-42. A channel too long for one
cycle is covered by sequential repeaters (`rtl/phys/ccv_common_rpt.sv`,
[`physical.md`](physical.md)), not by glue at the top.

### CCV-L23 — stage arithmetic

The rule the whole convention exists to make checkable:

| | |
|---|---|
| flop output | `max(input stages) + 1` |
| combinational output | `max(input stages)` |

Catches mislabelled pipelines, accidental combinational paths across a stage
boundary, and retiming that updated the logic but not the names.

Continuous assignments are combinational and checked as `always_comb` is
(OI-65): a tagged net driven by an `assign` was once unchecked, which invited
leaving a stage mix untagged, and then the flop it fed went unchecked too.

An assignment's inputs include every `if` and `case` condition it is made
under (OI's rev 188, OA's rev 210), an `if`'s `else` arm included: a value
steered by a stage-03 condition is a stage-03 value. A net assigned under an
`if` that read G-2's stage-03 registers once passed as stage 02, its
right-hand sides being stage 02. `bad_feedback.sv`'s `cnd_cy02h` is refused
for it.

Three exemptions, each for a reason:

- **State reading its own stage** (OI-65). `q_cs04h <= en ? d_cs03h : q_cs04h`
  is a hold or a counter, a self-reference at the *same* stage. So is a
  register reading another register of its stage, a queue's entries reading
  its count: in a stage-N register's next value, any stage-N net is the
  block's own state, and everything else must be at N − 1. The same feedback
  built apart from the always_ff, on the **D side**: a combinational net at
  N − 1 that only flops read (a next value or an enable) may read the
  stage-N state it updates. Read anywhere else, it is held to the plain
  arithmetic. `rtl/lint/reference_feedback.sv` shows both forms.
- **Reset nets** (block letter `r`), whose numbering measures distribution
  depth rather than datapath depth.
- **Right-hand sides with no tagged signal at all** — constants, parameters.

### CCV-L25 — sequential enables are `if`, not a feedback mux

See *Sequential enables* above. Enforces intent rather than correctness: both
forms give the same enable flop, but only one of them says so.

`` `CCV_XHOLD `` is the sanctioned escape, for an enable that genuinely cannot
be proven X-free.

### Unit size: at most 300,000 cells a unit (Daniel, 2026-12-16)

A unit (`test/**/cg-units.json`, `test/**/ngd-units.json`) is a module at
its parameters, and every check of it starts from one netlist: the module
flattened in Yosys's generic cells (gates, flops and macro shells alike;
`tools/check-cg.py`'s `SYNTH`). That netlist holds **at most 300,000
cells**. A unit past **240,000** is named in both checks' reports as a
warning: split it before it reaches the cap.

A unit over the cap is not measured. check-cg reports it unmeasured, which
fails the gate, before its netlist is parsed or its harness built; check-ngd
stops at it before its mapping. There is no waiver: the fix is a smaller
unit, which means a module split. The units that stood over the cap when it
was made are on a ratchet, `rtl/size-ratchet.json` (Daniel, 2026-12-17),
each at its cells then: a listed unit is measured while it holds no more
cells than its entry and fails unmeasured past it, and the list only
shrinks (check-cg refuses a new entry, a raised one, and one for a unit now
within the cap or gone). Plan it with the block's
architect, so it lands in the module hierarchy rather than as a test-only
cut.

Why. Each check simulates or maps a unit's whole netlist, and the tools'
memory grows with its cells: Verilator took about 6.6 KB a gate to build a
unit's harness, so 300,000 cells is about 2 GiB, the most a light unit may
take beside other work (`tools/heavy-units.json`). miu_rec at 80 records
(1,232,225 cells) took 7.7 GB to verilate and 6 to 10 GB to map, over half
of a 15 GB container. No Verilator option and no coarser netlist cut that
(IN, 2026-12-16). The cap puts a module's size on its owners as a design
rule, before it becomes the gate's memory problem.

### Local clock gating: CG-1 … CG-5, and the reset (RST-1)

**Every register is behind an enable, and the enable is a good one** (Daniel,
2026-10-16; refined the same day with the gate size, the budget and the
names). Most power in a design like this is clock: a flop clocked on a
cycle it does not change burns it for nothing, and synthesis removes that
clock only where the RTL gives it an enable to build a gate from. So the
non-reset part of every `always_ff` is wrapped in an `if` on a named enable,
and the enable has to be worth gating on. Four rules, checked by
`tools/check-cg.py`:

```systemverilog
always_ff @(posedge `CCV_CLK) begin
  if (`CCV_RST)         q_cs01h <= '0;
  else if (ld_en_cs00h) q_cs01h <= d_cs00h;   // CG-1: a named enable
end
```

- **CG-1, form.** Each statement of an `always_ff`'s non-reset part is
  `if (<enable>)` with no `else`, the enable a net named
  `<name>_en[_<stage>][_n|_b]` (`ld_en_cs00h`, `pay_en[j]`; a `!` is
  allowed). Inside it, anything. Several enables in one block are fine, one
  `if` each. What fails: a register written with no enable, an enable `if`
  with an `else` (the register is written on both paths, so nothing holds),
  an enable that is an expression, and one not named `_en`. A valid that is
  also an enable gets an `_en` alias (`logic [S-1:0] pay_en;` and
  `assign pay_en = valid_q;`, CCV-L31), so
  every clock enable is one name a reader, a timing report, a power report
  and a waiver can find.
- **A clock gate is at least `CCV_CG_MIN_FLOPS` = 8 flops** behind one
  logically distinct enable. A smaller group gets no ICG, which would cost
  about the clock load it saves, so its flops are clocked every cycle and
  count as ungated (CG-4). CG-2 and CG-3 judge clock gates only.
- **CG-2, enable depth.** Every clock gate's enable cone is at most
  `CCV_NGD_CG_EN` = 8 NGD, from the flops and inputs that feed it. A clock
  gate's enable sets up to the rising edge at the root of its clock branch,
  earlier than the flops behind it see that edge, so it gets a fraction of
  the cycle, not the 25 NGD a flop's D gets. The explicit ICG inside every
  `ccv_common_clk` is held to the same number.
- **CG-3, efficiency.** Every clock gate's **DCGE**, the share of its
  enabled cycles in which its value changes, is at least
  `CCV_DCGE_MIN_PCT` = 75%, in each of three scenarios: **idle**, **medium**
  and **high** activity. An enable that is on while nothing changes clocks
  the flops for nothing, which is the power the gate was meant to save. A
  scenario in which the group is never enabled passes: the gate is closed.
- **An array clock gate** (`ccv_common_array_cg`, MACRO-4; Daniel,
  2026-11-28) is held as an ICG: CG-2 and CG-5 on its `en`. Its DCGE is the
  share of the edges it delivers on which a macro it clocks has work (an
  access sampled, or an SRAM read's data edge), at least its fanout floor
  in each scenario (MACRO-4: from 75% for a gate of one macro down to
  `CCV_DCGE_ARRAY_MIN_PCT` = 50% for eight or more); it has no 8-flop
  minimum, since it clocks macros. A gate closed on an edge one of its
  macros needs drops the access: MACRO-4 fails it.
- **CG-4, coverage.** Every flop is in a clock gate, or, clocked every
  cycle, changes in at least 75% of counted cycles in every scenario. This
  is where a group under 8 flops lands, and a flop whose enable synthesis
  dropped. A register CG-1 already reports as written every cycle is judged
  there, not twice.
- **CG-5, where an enable comes from** (Daniel, 2026-10-18). Every clock
  gate's enable cone, and every explicit ICG's, starts only at the module's
  own flops: no input, however its driver produces it. An input there is
  another module's logic on a path to a clock gate, whose enable must settle
  early, and that module has no reliable way to know its output is used
  that way. This is why a channel's **valid leads its payload by a cycle**:
  the receiver flops valid, written every cycle, and that flop is the
  enable for the payload a cycle later. So whatever arrives in a message's
  first cycle, valid itself and any lead field, is captured by flops written
  every cycle, which count against the module's allowance (below), and that
  is what limits leads: only valid leads, except on the few buses where a
  lead buys a real IPC gain or is itself an enable (today `rcu_lane_ops`'
  `section_en` and `sec_pred_bit`, the lane's valid per section).
- **The DFT pins are exempt from CG-5 by name, and only they** (Daniel,
  2026-11-28): `scan_en`, a macro wrapper's scan flops' enable, and
  `test_en`, an array gate's override, both tied off at the block's top
  wrapper (`params/bist.json`), as narrow as the BIST class (an input of any
  other name in an enable cone is CG-5's; `--selftest-macro` holds it). A
  strap its module declares, tied to a constant at every instance, is
  exempt the same way (Daniel, 2026-12-19; *Per-instance constants*, under
  Logic depth).
- **RST-1, the reset is flopped before use** (Daniel, 2026-10-18). A
  module's reset input reaches nothing but the D pins of plain flops that
  capture it, `rst_n_q <= rst_n;`, and every use of reset, a clock enable's
  among them, is from those. The reset contract: synchronous, arriving in
  the same cycle at every receiver, its latency in cycles flexible and
  balanced globally, so there is no reason to make timing hard on it. A
  register reset by the flopped reset still shares a gate with one that is
  not: check-cg follows the chain of plain flops from the port, and reset
  cycles, the flops' extra one included, are never counted.
- **RST-2, the reset arrives in one cycle everywhere** (Daniel, 2026-11-09).
  Every endpoint of a module, and of an assembled block, takes the reset in
  the same cycle. An endpoint is every use of a net of the reset chain (the
  port, the plain flops capturing it, inverters on it) but the next stage's
  D pin: a flop's reset, enable or data pin, logic (an enable's cone among
  it), an output, and a blackboxed child's reset port, which arrives at that
  stage plus the child's own latency, its unit's at the instance's
  parameters, recursively; a level with no state hands the reset on
  unflopped. Where the cycles differ, the shallower endpoints take extra
  reset flop stages: check-cg names them, instance by path, and the stages
  each lacks ("needs +1 reset stage"). Structural like RST-1: no budget
  takes it, a waiver may. The global balance across blocks and repeaters is
  reported, not failed, until the reset tree is modelled (Q-37).

**An enable group is what synthesis would gate**: the flops Yosys infers one
enable for, read from the synthesised netlist, not from the source. A
register written under nested `if`s splits into groups with different
enables, and a register written with no `if` at all may still get enables
Yosys finds in its logic. CG-2 and CG-3 measure those groups, so they hold
however the RTL is written. CG-1 is what makes the enable deliberate. The
unit's own reset does not split a group: it acts only in reset cycles, which
are never counted, so a register with it and one without share a gate when
their enable is the same. Any other synchronous reset with priority over the
enable is part of the group's enable: its clock runs when either is active,
and its depth is the deeper of the two.

**A field held inside a group keeps the group's enable only if it is
written to** (OI, measured converting the OOE RTL, 2026-10-17). Under a
group's `if (<name>_en)`, a field kept through a nested `if`
(`if (sel) f_q <= x;`) gives Yosys a finer enable: `<name>_en && sel` gates
that field alone, a group of its own with its own depth and DCGE. In the
RS that made each row's grant, 12 NGD and more, the enable of the row's
line selects, which fails CG-2. Two forms keep the coarse enable:

- **AND-OR on D.** Write the held value as next-state logic,
  `({W{sel}} & x) | ({W{!sel}} & f_q)`, so the hold costs the 25 NGD path to
  D and not the 8 NGD path to a gate (`ooe_freelist`'s buffer and bank
  pointers). This is not the feedback mux CCV-L25 refuses: the group's
  enable is still the `if`; the AND-OR chooses what the group writes when it
  is clocked.
- **A guarded payload is not held.** A field read only through its own guard
  bit (valid, busy) is written, or cleared, whenever its group is clocked,
  so it has no enable of its own (`ooe_decq`'s payloads, owners and
  positions, read only through busy).

**How it is measured.** A *unit* is one module at one parameterisation, with
a bench that runs the three scenarios and dumps a VCD (`test/**/cg-units.json`;
TI's are in `test/cg/`). `check-cg.py` synthesises the unit with Yosys,
groups its flops by enable, and maps each enable's cone with ABC onto
`tools/ngd.genlib`, the same recipe as `test/ooe/depth.sh`. Then it
replays each scenario's port trace into the netlist, brings every group's
enable and value out on a port, and counts. The replay must reproduce the
bench's outputs on every cycle, so what is measured is what the bench ran;
reset cycles, and cycles before the first reset, are not counted. The
replay is also what shows Yosys reading the RTL differently from Verilator
(OI-44). The block budget counts flops in a netlist synthesised with its
hierarchy kept, which nothing replays, so each unit's module is synthesised
that way too and must count what its replayed netlist counts: its flops, and
those of every finding its module budget took.

**The scenarios are part of the measurement**, and DCGE is only as good as
they are. Idle: the unit's inputs present no work and hold still. Medium:
work on a fraction of cycles, roughly a third, with data that changes when a
message does. High: work every cycle the unit can take it. Each counts at
least 1,000 cycles, and the inputs' toggle rate must rise from idle to
medium to high, or the scenarios are refused as mislabelled. Data that
changes when no message does is the commonest way to get this wrong: it
makes the scenario busier than its traffic, and every DCGE looks better
than it is.

Every scenario is checked traffic (Daniel, 2026-10-21). A bench drives and
checks each scenario as it does any run: no stimulus is made only for
clock gating, so the scenarios are valid input by construction, and
`check-cg` fails a unit whose bench fails one. The rules a bench keeps on
its module's inputs are the module's own assertions too, so an input that
breaks them fails in any bench, not only the one that knew the rule.

**Exceptions.** Three, in this order, and the order matters:

- **By measurement.** A register clocked every cycle (CG-1, CG-4) is
  accepted when it changes in at least 75% of counted cycles in every
  scenario: a gate would save it little. A free-running LFSR passes this way;
  a status register that holds while idle does not.
- **By budget, at the module and then at the block.** So that a handful of
  flops never forces unnatural RTL, and so that it is settled module by
  module rather than found when a block is assembled:
  - Each module, at each unit's parameters, may leave the larger of
    `CCV_CG_BUDGET_PCT` = 2% of its flops and fewer than
    `CCV_CG_MODULE_FLOPS` = 8 flops outside the rules with no waiver. The
    fixed count is for small modules, whose 2% is less than a flop. Its
    findings are taken smallest first while they fit. Only findings about
    flops count: written every cycle (CG-1), a deep or wasteful gate (CG-2,
    CG-3), a flop in no gate (CG-4). A form or a name (CG-1) is never
    auto-waived, and neither is a scenario problem.
  - What the modules take still counts against each block: per instance,
    over the block's whole hierarchy (its hardening wrapper, the block and
    its repeaters, every common module once for each place it is used), the
    flops its modules auto-waived must stay within 2% of the block's flops.
    **The block's 2% always includes every flop outside the rules**
    (Daniel, 2026-12-23): the flops the module budgets take, the repeaters'
    control pulses, the flops of every waiver, marked or not, and the flops
    of a ratchet entry. No waiver takes a flop out of it. The block's reset
    flop stages count too (Daniel, 2026-12-24), though CCV-L22 lets them
    run on the ungated clock. A block over its 2% first reviews its ungated
    flops for any it can move under a clock gate (its reset stages cannot
    be, but the rest are worth the review); only when no way remains to
    bring it under does it go to Daniel, for a provisional waiver, which
    he is very unlikely to approve (Daniel, 2026-12-23, 2026-12-24). So do the flops
    of a lead waiver (`"lead": true`, any rule): a module
    may waive the flops that hold an interface lead signal, on the condition
    that they fit its block's 2% at final construction (Daniel's ruling on
    RI-15, 2026-11-06, RA rev 87; RI-17), and this is that check. So do the
    flops of a credit waiver (`"credit": true`), flops that capture a
    credit-return pulse (Daniel on RI-14, 2026-11-06, RA rev 88). Only those
    flops take the marks. A finding a lead- or credit-marked waiver takes
    spends no module allowance: the module budget leaves it for that
    waiver, and its flops count against the block's 2% (RI-75, RA-167). A
    marked waiver that is refused exempts nothing, and an unmarked one's
    findings are taken by the budget as before. Since Daniel's ruling of
    2026-12-23 every waiver counts here, so the marks no longer change the
    block's count; they say why the flops are outside the rules. This
    applies once a block top is RTL, not a generated stub.
  - The block's numbers are a **sum of parts** (Daniel, 2026-11-06): a
    final synthesis of a whole block is infeasible within the gate's runtime
    and memory, so nothing above a module is synthesised. The hierarchy is
    read structurally (Yosys's front end, `hierarchy` and `proc`; no `synth`,
    `opt`, `techmap` or `abc`, and a file of leaves read `-lib`, its ports
    only), giving each instance's module and parameters. Each instance's
    flops, and each finding's, are those of the unit that measures its
    module at the instance's parameters, from the unit's own replayed
    netlist; the block's are their sum. An instance with flops and no unit
    at its parameters fails, naming the module and the parameters: the unit
    is written at those parameters, not the instance's flops counted as
    none. A unit counts the children it flattens; those it blackboxes are
    counted by their own units.
- **By waiver, last.** `rtl/cg-waivers.json` (its entries in each block's
  `rtl/<blk>/waivers/cg-waivers.json`) holds one entry per module,
  rule and register, with who wrote it, when, and why the rule cannot or
  should not be met, citing what was measured. A block architect may waive
  the module-level limits, but such a waiver is always provisional, and it
  never takes flops out of the block's 2% (Daniel, 2026-12-23). Daniel is
  likely to make a provisional module waiver permanent once the block
  meets its 2% after block construction. Waivers are the last resort:
  where a rule would be met by refactoring, refactor (the age matrix's 900
  one-flop enables are a refactor, not a waiver). A waiver that excuses
  nothing is refused, and that includes one for a finding a module's budget
  already takes. A waiver carries its threshold and fails again past it
  (Daniel, 2026-10-22; OA's response OI-66). A CG-3 waiver states
  `floor_pct` and `measured_pct` by scenario (idle, medium, high): it clears
  its gate only while the gate's DCGE in each scenario holds at the floor,
  and the floor may not exceed what was measured. A register gated per
  slot takes one waiver per gate: `enable` names the gate's enable as
  check-cg reports it (OA's response OI-66), and the waiver takes that
  gate's findings alone. Daniel's rule sets it 2
  points below the measurement. An allowance waiver, for CG-1's registers
  written every cycle or CG-4's flops outside any gate, states `max_flops`
  and `measured_flops`, and one flop more fails. A waiver without its
  threshold is refused. check-cg reports a waived gate that now measures a
  point or more above what its waiver records, so its floor can tighten.
  Today there are none. The repeater had two, for its valid
  and stall flops, until every instantiation was measured on its own (below):
  its allowance takes them. The clock gate's hysteresis counters had two
  until its threshold compare was registered, which Daniel's CSR contract
  allows (no write-to-use latency, Q-59); they are now one 14-flop gate.

**Every repeater instantiation is checked like any module** (Daniel,
2026-10-18). `tools/gen-top.py` writes `rtl/top/rpt-units.json`, one unit
per distinct repeater the design instantiates (stages, slots, payload width,
lead mask), and both `check-cg.py` and `check-ngd.py` measure each. Its
control pulses, valid, wake, credit and stall at every stage, and its
flopped reset are the channel's own, captured every cycle as any receiver's
are; they count against the hardening wrapper's 2%, the block's partition,
not the repeater's own allowance (Daniel, 2026-10-19), since a repeater is
little else and would fail on them alone: two stages of one narrow slot are
9 such flops, and a 4-slot channel 14 at one stage. Its first stage's lead
slice, written every cycle too, stays within its own allowance when that
stage is a link stage. When it is the boundary flop (`BOUNDARY` 1 at a
source end, or at a destination end with no link stage; `bnd_lead_q`), the
slice is the capture the block's own budget held before the end was
flopped, and it counts against the wrapper's 2% as the control pulses do
(Daniel, DA tab rev 108; AR rev 289). A destination end's boundary behind
link stages is the last stage, enabled like any later stage. That is what
limits leads on a repeated link: one 64-bit slot at one stage passes, and
with a 16-bit lead it does not (the selftest's controls, with a two-stage
16-bit slot whose control pulses pass its allowance and count against a
wrapper: within its 2% beside 514 flops, over it beside 257). None is
repeated today. A link with no stages has no repeater: the wrapper connects the end
straight through.

**The ratchet.** RTL written before the rule is listed in
`rtl/cg-ratchet.json` and excused while its owner converts it: whole modules
for CG-1 to CG-4 (`modules`, none today), and one entry per rule and
register or port for CG-5 and RST-1 (`findings`, 2026-10-18: every OOE
module), so a module on it is still held to the rest. The lists only
shrink: `check-cg.py` refuses an entry that was not on it when its rule was
made, and refuses one that now meets the rule until it is removed. A module with flops that is neither measured by a unit nor on the
list is refused. Checkers (`ccv_common_chk_*`, present only under
`CCV_CHECK`) and ctech cells are not silicon logic and are not checked.

**What this does not see.** A group is one enable net and its polarity, with the
unit's reset folded in, so two enables that are logically equal but built
separately count as two groups and may each fall under 8. And a finding's
size in a block's budget is counted by register name, every flop of that
register in each instance, which over-counts a finding that covers only
part of a register.

### Logic depth: NGD-1 … NGD-7

**25 NGD of combinational logic between two flops** (`CCV_NGD_BUDGET`;
Daniel, 2026-10-17). The flop's own clock-to-Q and setup are outside it:
every depth here is measured with the flops cut out, so the whole 25 is
logic. An NGD is a NAND2 at fanout 4; `tools/ngd.genlib` holds the gates
at their fanout-of-4 delays, and wire is not in it. Fanout past 4 is costed
apart (RA-33; Daniel, 2026-11-02): a net with N loads is timed as if a tree
of inverters at fanout 4 drove them, ceil(log4(N / 4)) stages at an INV's
0.68 NGD each, so a select driving 1,024 bit-cells adds 4 stages, 2.7 NGD,
to every path through it. Enforced since Daniel, 2026-11-04: every
depth NGD-1 to NGD-6 and a block's own checks count it, and the 25 includes
the tree. The paths it put over the stage then sit, each capped at its
depth, in `rtl/ngd-fanout-baseline.json`; `rtl/ngd-ratchet.json`'s
`fanout` holds the caps, which only fall, and an entry leaves once its path
meets the stage. One exception, until block-level assembly gives bottom-up
budgets (Daniel, 2026-11-24, DA tab rev 134): an OOE path already on the
ratchet may rise up to 30 NGD where needed to move forward, its cap raised
above its baseline but never past 30. New paths and non-OOE paths keep 25,
and the caps fall again once assembly rebalances the budgets. NGD-7, and a block's outputs straight from a flop, are
measured without it.

The scan wrappers' read paths (Daniel, DA 2026-11-29, TI-628): the scan
ruling's injection mux on every macro's rdata (TI-614, +2.2 NGD) put
`dcu_btag`'s tag compare at 26.4 NGD, and Daniel took it in now, to flush
such issues while the microarchitecture is still flexible. Its two paths
sit in `rtl/ngd-ratchet.json`'s `macro`, each capped at its depth against
a baseline held in `tools/check-ngd.py` (`MACRO_BASELINE`); the caps only
fall, and an entry leaves once its path meets the stage. The block's owner
retimes; a new entry needs a DA ruling. The
static gates are costed by logical effort. The XOR family (XOR2, XNOR2, XOR3,
XNOR3; Daniel, 2026-10-24) is taken from sky130hd's Liberty, pin by pin, over
its NAND2 (`tools/genlib-xor.py`), and a path is timed at the delay of the pin
it enters by, so a carry-save tree's late operand on XOR3's C costs 2.37
where its A costs 3.84. A library cell may hold pass gates only where none of
their diffusions reaches an input pin or the output.

**A module is measured alone, so a path that leaves it is budgeted at the
port.** Each side of a port has a budget, by default `CCV_NGD_PORT` =
floor(`CCV_NGD_BUDGET` / 2) = 12, derived, so it follows the stage:

- an **output** is required within 12 NGD of its module's flops;
- an **input** arrives at 25 − 12 = 13 and must reach its module's flops
  within the rest, 12.

Two defaults meet within the stage, so a port that fits them needs no one's
plan. A port over 12 needs explicit budgets, in the module's budget file
(below): set by the module's owner where the convergence check times the
connection, by the architect where it does not yet.

**Nothing straight through a module** (Daniel, 2026-10-18). A path from an
input port to an output port is refused, logic or a plain wire. Logic is
regrouped with one sequential side or the other, the receiver's flops or
the driver's; a wire is connected directly instead, since a feedthrough
module only obscures it. So every
flop-to-flop path between modules crosses exactly one port, in two segments,
and a pair of budgets says all there is to say about it; a third segment
through a module would break the halves, and stacked ones would compound. In
a parent, the same holds for the glue between its children: a path that
touches none of the parent's own flops (a child's output to another child's
input, a parent's input to a child's, a child's output to the parent's) is a
wire: that is the parent's connection. Five exceptions:

- an **inner helper**, a combinational module timed only inside its parent
  (a priority pick, a ready function), declared in its own budget file,
  `{"module": "ooe_pick", "inner": true, "by": …, "date": …, "why": …}`,
  with no ports and no flops. It is flattened into its parent wherever it is
  checked, so its logic is the parent's and must sit beside one of the
  parent's flops like any other: between two of the parent's children, it is
  glue. Until a module instantiates it, nothing times it inside a parent, so
  it is held alone to `CCV_NGD_INNER` = floor(2 × 25 / 3) = 16 NGD, input to
  output: the whole stage would be optimistic, since its parent's logic will
  share it (Daniel, 2026-10-19);
- an **observation** output, read only by checkers that sample it at the edge
  as a flop would (`{"observation": true, …}` on the port), held to no port
  rule;
- a channel a **generated hardening wrapper** carries across itself where
  the floorplan routes it but the distance needs no stage: a repeater of no
  stages, in `rtl/top/` only.
- the **credit-to-valid path of a flopped sending end** (Daniel, AR 415 (5)
  option A): its credit and stall, off the wrapper's boundary flops, may
  reach the same channel's valid, and its lead (`ccv_common_cr_src`'s
  `lead_o = lead_d & go` at FLOPPED 1; AR 434 (2)), through
  `ccv_common_cr_go` and the block's want. It is timed as the pair of port
  budgets, the input's arrival plus the path within the output's required
  time, with credit and stall arriving at 0, want and the lead at their
  ports' arrivals. `tools/check-ngd.py` recognises it structurally and
  nowhere else: an input wired, every bit and by wire alone, to a `cr_go`
  instance's `credit_in`, `stall` or `want` pin, or to a `cr_src`'s
  `credit_in`, `stall`, `want` or `lead_d` (through any depth of children
  holding it the same way), and an output wired from that instance's `go`
  (or the `cr_src`'s `valid_o` or `lead_o`). A path to another channel's
  valid or lead, or one around the instance, stays NGD-5 (the selftest's
  `ngd_fx_crgo_other`, `ngd_fx_crgo_bypass`, `ngd_fx_crlead_other` and
  `ngd_fx_crlead_bypass`);
- its receiving twin, the **valid-to-credit path of a flopped receiving
  end** (AR 434, AR's ruling extending Daniel's AR 415 (5) A; Daniel may
  overrule): the path from the wrapper's boundary valid flop, through the
  block's release decision (`land_rel`, `land_hold`, `rel_n`) and
  `ccv_common_cr_dst`'s OR of its three terms, to the wrapper's credit
  flop. An output wired, every bit and by wire alone, from a `cr_dst`
  instance's `credit_o` or `credit_n` is a credit return, which the same
  channel's boundary valid (`<ch>_valid` beside `<ch>_credit`) may reach,
  timed as the pair of port budgets with the valid arriving at 0 and the
  block's own logic within the output's required time; any other input
  reaching that credit stays NGD-5 (`ngd_fx_crdst_other`: another
  channel's valid in the decision; `ngd_fx_crdst_bypass`: a credit around
  `cr_dst`). Inside `cr_dst` itself the release pins reach the credit at
  their arrivals (`ccv_common_cr_dst.ngd.json`).

**A register that drives an output serves only the output's budget**
(Daniel, 2026-10-19). Every path it starts, to the module's own flops as to
any output, is within that output's required time: 12 by default, or the
module's budget for the port, the strictest where it drives several. A flop
on a critical path out of the module and on one inside it is pulled two
ways at placement, and the compromise is bad for both. The remedy is a copy
of the register, one for the output and one for the paths inside, each
declared `(* keep *)`:

```systemverilog
(* keep *) logic [5:0] a_q;      // drives the output only
(* keep *) logic [5:0] a_in_q;   // the same value, for the paths inside
always_ff @(posedge clk) begin
  a_q    <= d;
  a_in_q <= d;
end
```

Without the mark, synthesis merges the copies back into one register, ours
as a real flow's, and the rule still refuses it. A path to an output that is
over that output's own budget is NGD-2's, not counted again here.

**One budget file per module, in its block's `budget/` directory**, in one
format, listing only its non-default ports: `rtl/ooe/budget/ooe_rs.ngd.json`
for `rtl/ooe/ooe_rs.sv`, say, or `rtl/clk/budget/ccv_common_clk.ngd.json`
(Daniel, 2026-12-25: every budget lives in its own block's
`rtl/<blk>/budget/`, every waiver and ratchet entry in its
`rtl/<blk>/waivers/`, and a change there regates that block alone; see
"Where budgets live", below). An example:

```json
{
  "module": "ooe_rs",
  "ports": {
    "free_cq01h":    {"arrival": 3.0,   "by": "OA", "date": "…", "why": "…"},
    "gnt_idx_cq02h": {"required": 20.0, "by": "OA", "date": "…", "why": "…"}
  }
}
```

An input's `arrival` or an output's `required` time, in NGD from the flop
that launches it, or `observation`, with who set it, when and why. A port
whose budget differs by the module's parameters (RI-86, TI-702) takes a
list of entries instead, each with an optional `"when": {"PARAM": value,
...}`, matched against the parameters of the unit that measures the module
or of the instance a parent cuts out: the first that matches wins, and the
one without `when`, last, is the fallback. A list that nothing matches with
no fallback, or a `when` naming a parameter the module lacks, is refused
(NGD-4). `ccv_common_cr_dst.ngd.json` is the first: at `FLOPPED 0` its
credit is a flop, required at 0, and `rel_n` reaches only its own flops. The
module's owner keeps the file and declares an inner helper. The module is
checked against its file, and an assembled block is checked from all of
them: the budgets must **converge**, each driver's required time no later
than its receiver's arrival.

**Who may move a budget** (Daniel, 2026-11-15). A budget is a split of 25
NGD between the two ends of a connection, and convergence is the check that
the split holds. So where the check times the connection, a budget is the
implementation's to set: the module's owner may raise, lower or add one
without an architect's sign-off, provided check-ngd passes, both the module
against its file (NGD-1 to NGD-3, NGD-7) and the convergence of the level
that instantiates it. `by` names who set it and `why` says what it buys;
an architect still reads the change in the register, but nothing waits on
them. A connection is timed when the module is instantiated by a parent
that check-ngd measures, a unit in `test/**/cg-units.json` or
`ngd-units.json` (`rcu_r` in `ccv_rcu`, `ooe_ready` in `ooe_sched`, say), and
both ends of a change must sit in such levels. Where the check does not
time it yet, a budget still needs its architect (OA for OOE, RA for RCU),
because nothing would catch a split the other end cannot meet:

- a module no measured parent instantiates yet (today `ooe_rename`,
  `ooe_sched`, `ooe_rs`, `ooe_rat`, `ooe_decq`, `ooe_age`, `ooe_rencred`,
  `ooe_rob_w`: their ports face a `ccv_ooe` top not yet in RTL);
- a block's own boundary ports, their lead-field budgets included (in
  `ccv_rcu.ngd.json`, say): the other end is another block's, paired only
  once both tops are RTL, and the split is an interface contract between
  two owners, raised as a register row.
- a child's port wired straight to its block's boundary port, at any depth
  (RA, re:TI 445): convergence takes the block's input as arriving at 0
  and holds the pin by its leaf's measurement, so any budget there passes
  it, and the other end is again another block's.

A change that passes only because the check could not see the other end is
not covered; neither is a ratchet entry, which still only shrinks.

**Inside a block, its architect grants the budgets** (Daniel, 2026-12-21:
"Budgets within a block can be granted by the block architecture owner";
DA tab rev 159, AR 596 (1)). Where the list above sends a budget to an
architect, it is the block's own architect (SA for SYU, WA for RAU and PCA,
RA for RCU, LANE and SFU, OA for OOE, MA for MIU and DCU, FA for FET and
DEC), and that includes a boundary input's in-side budget over the 12
default: AR 572 sent those to Daniel, and no longer does. What crosses
between blocks stays a cross-block constraint: an input arriving earlier
than the 13 the default leaves, and the pair's sum of 25, are AR's to rule
against Q-42's floorplan, and a floorplan exception is Daniel's. The first
use is SYU's `kill_warp_mask`: SA grants an arrival of 9 and an in-side
cone up to 15.0 (SA-34), and AR 596 (2) confirms the outside 9.

Seven rules, checked by `tools/check-ngd.py` on every module at its units'
parameters (`test/**/cg-units.json`; `test/**/ngd-units.json` for a module
with no flops):

- **NGD-1, the stage.** Flop to flop within a module: at most 25.
- **NGD-2, outputs.** Each output ready by its required time from the
  module's flops.
- **NGD-3, inputs.** Each input, from its arrival, reaches the module's flops
  within the stage.
- **NGD-4, budget files.** Each named for its module, a design module, each
  entry exactly one of `arrival`, `required` and `observation`, well formed
  and on a port of that module, in the right direction; an inner helper's
  with no ports, of a module with no flops.
- **NGD-5, nothing straight through.** No path from an input to an output,
  wire or logic, but the named credit-to-valid (and lead) path through
  `ccv_common_cr_go` and its receiving twin through `ccv_common_cr_dst`
  (each timed as its pair of port budgets, above); and in a
  module that instantiates another (not an inner helper), no logic on a
  path that touches none of its own flops. The second is checked on the
  module's own level, its children cut out at their budgets, where each
  connection between them must also converge. An inner helper is held to
  NGD-1 alone, its logic counted in its parent's.
- **NGD-6, an inner helper alone.** An inner helper that no module
  instantiates yet: every path input to output within `CCV_NGD_INNER`, 16.
  Once a module instantiates it, its parent's rules time it instead.
- **NGD-7, a register shared by an output.** A register that reaches an
  output, on every path it starts, to a flop or to any output within its
  budget: within the strictest required time of the outputs it reaches.
  Keyed by register, by its RTL name.

**How it is measured.** Yosys synthesises the unit flattened; each clock-gated
flop becomes a plain flop on its next value (its enable is timed apart, to its
ICG, by CG-2); ABC maps it onto the genlib, as `test/ooe/depth.sh` does. A
timing pass over the mapped netlist then splits every path by where it starts
and ends: an input or a flop, an output or a flop. Its longest path must equal
ABC's own, or the run stops.

**The assembled block, as a sum of parts** (Daniel, 2026-11-06). A final
synthesis of a whole block is infeasible within the gate's runtime and
memory, so a block's depth is checked from its modules' runs and a
structural read of its hierarchy (Yosys's front end, `hierarchy` and `proc`:
each instance, its parameters, and the parent's own glue); nothing above a
module is synthesised, and no child is synthesised with its parent. Once a
block top is RTL:

- **Coverage.** Every instance in the block, its wrapper's repeaters
  included, is measured by a unit at the instance's parameters. So each
  module's own paths are held to the stage and its ports to its budgets
  (NGD-1 to NGD-3, NGD-5, NGD-7). An instance no unit times at its
  parameters fails, naming the module and the parameters.
- **Convergence.** Each level of the hierarchy that instantiates others,
  and the block's own top level, is mapped alone, its children black boxes,
  each child's output starting at its required time and each child's input
  to be reached by its arrival, the block's own inputs arriving at 0,
  straight from the interface module's flop in its wrapper, inner helpers
  flattened into their parents as their logic. So every connection must
  converge to 25 as the files say, and any glue between children is NGD-5.
  The parent's wires carry the fanout term (RA-33) too: a net in the level
  is timed with ceil(log4(N / 4)) INV stages for its N pins in the parent
  (each cut child input on it, each output port, each of the parent's own
  gate inputs and flop D pins). A child-to-child wire converges only when
  the driver's required time plus that term is within each receiver's
  arrival; a boundary input or the parent's own flop as the source is held
  the same way. Each side counts its own net and no other: a child's unit
  counts the loads inside the child on its port's net (its output port
  counted once, as one load), the level counts only the pins on the
  parent's net, so a load is never counted twice.
  With nothing straight through a module (NGD-5), a flop-to-flop path
  across modules is two port segments, so convergence and each unit's port
  checks bound it to 25.
- **The boundary** is **registered on both sides with nothing between**
  (`docs/skeleton.md`; AR's rev 285 (5): a crossing carries no logic): every
  output straight from a flop, every input straight into one. By parts: at
  each level a boundary port meets the level's own flop with no logic
  between, or reaches a child's pin by a wire only, and that pin is held
  the same way, down to a leaf, whose unit's measurement at the instance's
  parameters must show it straight from or into a flop. The measurement,
  not the budget, is what holds: a budget of 0 would force it, but a leaf's
  budget is a bound the architect may set higher. The fanout term applies
  at an input: one wired to more than 4 pins on the parent's net is a
  buffer tree before its flops, not straight into one. An output is held
  by its shape (straight from a flop), without the term; the load past the
  crossing is the receiving block's input net, which counts it there.
  A one-cell capture is straight in (AR's rev 326, re:RI-22 (3)): a port
  bit that reaches nothing but flops' D pins, each flop's synchronous reset
  the flopped reset (RST-1) and its enable, if any, from the module's own
  flops (CG-5), counts at 0 NGD plus its own net's fanout term, though its
  timed depth is the reset AND's 1.7. Any other gate on the bit is logic,
  held as such.
  A wake is not a data port (AR's rev 336, on RI-25 (4) (b)): a `*_wake`
  input, and a block input check-ngd lists in `WAKE_TAPS` on its path into
  the block clock's `wake` (RCU's `kill_valid` into `ccv_common_clk`), is
  held to 12 NGD into the wake flop, wiring, glue, fanout term and the
  clock gate's own OR included, not straight in; a tapped input's every
  other load still goes straight into a flop.

The flops are the interface module's boundary stage, built in the hardening
wrapper (`ccv_common_rpt` `BOUNDARY`, default 1; Daniel, 2026-11-05), so the
block's own paths run from them within the stage; at a no-flop end
(`params/links.json` `no_flop`) they are the block's own registers at 0 NGD.
A no-flop receiving end of the second kind (`no_flop_port_budget`; AR's rev
326), zero-cycle for performance with logic before the block's first
register (today `lane_rcu_res` at RCU, RA's rev 95 under DA 114), is held
instead to the receiving block's input budget for each slot's valid and
payload, from the wrapper's port at 0 through every level into a flop: 12
NGD by default, or what the block's `<block>.ngd.json` gives the port. Its
link takes no repeater stage. Its sender is no longer held at 0 NGD (AR 630,
re RA 286, amending AR's rev 326): the sending block's valid and payload on
a second-kind link may carry a budget from its flops to the port, an entry
at its sending end with `"port": "out"` and `"budget": <NGD>` (TI-1006),
with sender plus receiver budget at most 24, the two default sides of an
ordinary crossing (`tools/ccv_links.py` `port_budget_entries` refuses an
`"out"` entry on any other end, or a pair over 24). Today that is
`lane_rcu_res` at LANE, 4 NGD out (RA's walk 3.0: the merge, with
`merge_data` and destination routing, after the result flop, per Daniel's
ruling in RA 286) against RCU's 12 in, 16 in all; each port and bypass copy
of the result flop is `(* keep *)`, so the 4 holds per copy. check-ngd holds
that end from the block's flops through every level to the wrapper's port,
as it holds a receiving end, and refuses an input running straight through
to it. Every other no-flop sending end stays at 0 NGD but for its credit
input, whatever its budget file says.
A no-flop sending end may have its credit input alone budgeted the same way,
an entry with `"port": "credit"` (AR 442 (1); first `rcu_pca_mig` at RCU, at
10 NGD): its valid, payload and lead stay at 0 NGD, and an entry there naming
any of them, or no port, is refused (`tools/ccv_links.py`
`port_budget_entries`). check-ngd holds the credit input from the
wrapper's port at 0 to the block's input budget for it (AR 487, RI-86 (d):
`rcu_pca_mig_credit` at 15 in `ccv_rcu.ngd.json`, into `rcu_mig`'s COMB
`cr_src`), as it holds a receiving end's data.
A lead field of such a payload may take its own budget, split across the
crossing (DA tab rev 116, re:RI-26 and re:AR-334, 2026-11-09: on
`ooe_rcu_issue` at RCU, lead_opcode, lead_done_row, lead_pred_we and
lead_phys_dst arrive at 12, 13 NGD in, and OOE's out-side on them is
required 0, so 0 + 13 <= 25, no cycle and no flops added). The key is
`<channel>[_s<n>]_payload.<lead field>`, channel without `ccv_`, no `_s<n>`
for every slot (`"ooe_rcu_issue_payload.lead_opcode": {"arrival": 12.0, ...}`
in `ccv_rcu.ngd.json`, `"required": 0.0` in `ccv_ooe.ngd.json`); a module
port inside a block that carries the field keeps its own name and adds
`"carries": "ooe_rcu_issue_payload.lead_opcode"` beside its arrival or
required. check-ngd holds the field's bits at the receiving block to 25
less its arrival, the payload's other bits to the port's budget, and every
pair of sending required and receiving arrival on the field to required +
(25 - arrival) <= 25; a side with no declaration takes its default, and
fails as undeclared only once both blocks' tops are RTL.
The 12-a-side port budget stays only between modules inside a block.

**No hidden stage** (AR's rev 310, on TI rev 351): at a flopped end the
wrapper's repeater holds the boundary flop, so the block's own port there
must not be a register of its own too: two in series is a link stage no
derive counts. check-ngd refuses a port of the block's (a slot's valid and
payload together, its lead fields riding the payload) taken whole straight
from the block's flops at a flopped sending end, or straight into them at a
flopped receiving end. Per port, not per bit: a port with logic on any bit
is the block's own logic, timed to its port budget, and held tags straight
from flops beside it are fine. The fix is to drop the block's register, or
to name the end `no_flop`, where the block's flop is the boundary and the
straight-from-flop rule above holds instead. Wake and credit returns are not
held here, and latency stays a dynamic check (V-35).

**What a sum of parts does not see**, which the flattened pass it replaces
did: synthesis across a boundary (a constant, an unused output or a
duplicated register only the whole would simplify, or two halves of a
function that map shallower together: two 64-bit parities in series), which
makes the parts conservative; and one net's loads as a whole: a child's
output net is timed in two parts, the child's loads in its unit and the
parent's pins at its level, each with its own fanout term, where the whole
would take one tree over both, short of it by one INV stage at most. The
block budget of local clock gating (2% per instance) is
summed from the same read by `tools/check-cg.py`. Today RCU's top is RTL
(`ccv_rcu`), so both run on it; the fixtures exercise both.

**The ratchet.** What broke the rules when they were made sits on
`rtl/ngd-ratchet.json`: ports over a default (NGD-2, NGD-3, 2026-10-17),
each awaiting budgets (see *Who may move a budget*) or a redesign; paths straight through
or glue (NGD-5, 2026-10-18, keyed `from>to`), each awaiting a redesign that
groups the logic with one sequential side, or the module's declaration as an
inner helper; inner helpers over 16 alone (NGD-6, 2026-10-19, keyed
`from>to`), each awaiting the parent that instantiates it; registers shared
by an output and the module's own paths (NGD-7, 2026-10-19, keyed by
register), each awaiting a copy. The list only shrinks: an entry that now meets the rule, or one
that was not there when its rule was made, is refused. A design module no
unit measures is refused.

**Where budgets and waivers live** (Daniel, 2026-12-25; the user, the same
day: "I actually didn't want the waivers to be mixed in with the budgets").
A block's port budgets, its `<module>.ngd.json` files, live in
`rtl/<blk>/budget/` and nothing else does. Every override lives in
`rtl/<blk>/waivers/`: each of `rtl/cg-waivers.json`, `rtl/cg-ratchet.json`,
`rtl/array-cg-ratchet.json`, `rtl/size-ratchet.json`,
`rtl/ngd-ratchet.json`, `rtl/ngd-fanout-baseline.json`,
`rtl/macro-waivers.json` and the lint's `rtl/stage-ratchet.json`,
`rtl/declare-ratchet.json`, `rtl/conn-ratchet.json` and
`rtl/v95-ratchet.json` keeps only its rules (`_comment`), its entries in
`rtl/<blk>/waivers/` under the same file name, one file per block; the
block's CCV-L23 `<module>.feedback.json` declarations sit beside them. A
block's directories hold only its own modules' entries (units for
`size-ratchet.json`, parents for `conn-ratchet.json`), so a change there
reruns only the sections that read that file, on that block alone, with any
other block whose RTL instances its modules: a budget reruns check-cg and
check-ngd, `cg-waivers.json` check-cg, `ngd-ratchet.json` check-ngd, a lint
ratchet or a feedback declaration the lint (in every gate) and, for OOE's
declarations, its RTL bench. The shared directories (`rtl/common/`,
`rtl/clk/`, `rtl/macro/` and the rest) rerun every block. The lint's
fixtures keep their declarations in `rtl/lint/waivers/`, and
`sim/rau/rtl-wip/` in its own `waivers/`. `*.tp.txt`, the test-port reset
lists, stay beside the RTL: they are a block's ports, not a waiver.
`tools/ccv_budget.py --check`, in every gate, refuses anything else, and
`--split` moves stray entries home after a merge; `--resolve` settles a
merge that conflicts in an old `rtl/<name>.json`, applying the branch's
change since the merge base to the block files.

#### Per-instance constants: a strap or a parameter (Daniel, 2026-12-19)

A value that differs between instances of one module and never changes in a
run (an ID, a bank, a byte section) can reach the module as a parameter or
as a **strap**: an input port its parent ties to a constant. A parameter
needs a unit at every value an instance takes (*Coverage*, above), each
synthesised and simulated on its own; a strap needs one unit for every
instance. Daniel prefers straps when the design still meets every check
(2026-12-19), for the compute a single unit saves. Decide in this order:

1. **Does the value change the structure?** A width, a count, a `generate`
   that adds or drops logic or state: keep a **parameter**, with a unit at
   each value an instance takes. A strap cannot change what is built.
2. **Otherwise, make it a strap.** Declare the input in the module's
   `<module>.ngd.json`: `"<port>": {"strap": true, "by": ..., "date": ...,
   "why": ...}`. Every parent ties it, by a wire, to a constant or to a
   strap of the parent's own; logic, a flop or any other port on it is
   refused (`check-ngd`'s `strap_ties`, at every level of a unit and a
   block). A block's own port cannot be a strap: rtl/top ties none.
   **The declaration is a claim until the block is assembled** (Daniel,
   2026-12-19: from inside the module it isn't obvious that an input will
   be tied, so it is validated once top-level construction is done). The
   module's unit sees only its own side of the port. Every strap must
   then be proved at an instance, by the read of an assembled block: a
   strap that no assembled block ties fails (`check-ngd`'s
   `strap_cover`). Until the module's block is assembled (a common
   module's, until every block is), check-ngd lists it as pending.
   A tied constant launches nothing, so a strap is **no start point**: no
   NGD-3 from it, no NGD-5 or NGD-8 through it, no convergence into or
   out of it at a parent; and it is no other module's logic, so it may
   reach a clock gate's enable (CG-5), as `scan_en` and `test_en` do. The
   logic it feeds is still timed from the module's other start points,
   flops and live inputs, exactly as before. The unit's bench holds it at
   one value from the first reset on (`check-cg` refuses a trace that
   moves it). The unit is then measured at a free strap, which no
   synthesis can fold.
3. **Measure the strap form.** If every check passes (NGD-1 to NGD-8, the
   port budgets, CG-1 to CG-5, the block sums), the strap stands, and the
   per-value units go.
4. **If it fails because a constant no longer folds**, keep the
   **parameter**, with a unit at each value, and record the numbers in the
   owner's row: the strap form's worst depth against the cap. This is the
   OOE case: `ooe_rob_w`'s WID strap, already at arrival 0, lost the
   constant compare that a parameter folds to one gate; its one-hot pick
   cost about 5 NGD at fanout 42 (fl_slot 32.2 against a 28.6 cap; OI-151,
   OA 417-418), and Daniel kept WID a parameter, units at WID 1 to 3
   (2026-11-15).
5. **Any other failure** is the design's to fix, as for any input.

What the strap form measures is a hardened tile, one netlist for every
instance, with no constant folded. Whether the flow will instead
synthesise each instance flat, folding its tie (and so time each value as
a parameter does), is Daniel's open question (2026-12-19); until it is
settled, step 4 stays the way out.

### Credit ends: `ccv_common_cr_*` (TI-537)

**Every credited RTL end uses the common credit modules, and no block keeps
its own counter** (Daniel, 2026-11-23, TI-537; TI-595 v3 with TI-596 (A),
TI-597 and TI-598 (D); AR 415 and 426-429; RA-160/162). In `rtl/common/`,
each taking `clk` and the parent's already-flopped reset, adding no stage
and no reset latency past the parent's. Widths: CW = `$clog2(DEPTH + 1)`,
Wn(x) = `$clog2(x + 1)`, at least 1.

- **`ccv_common_cr_cnt`**: the count, next = count − spend + credit +
  refund, as one register `{ok_q, thr_q, count_q}` written every cycle
  (a credit's arrival is an input: CG-5 leaves no enable). `thr_q[i]` is
  next ≥ `THRESH[i]` (16 bits each), for a sender that spends several a
  cycle; `ok_q` is next ≥ 1, or under `LATE_COUNT` (its spend the parent's
  flop of last cycle's sends) next ≥ 2 or next = 1 with `ok_q` low.
  `cr_bound` holds the count within 0 .. DEPTH. Its next value is the inner
  helper `ccv_common_cr_nxt`, which `ccv_common_cr_src` shares, holding the
  register itself so `cr_go` reads its own flops.
- **`ccv_common_cr_go`**, an inner helper: go = want & avail & !stall, one
  spend a cycle. `AVAIL` "COMB": a count nonzero or a credit arriving; "REG"
  and "REG_LATE": `ok_q`. COMB with SPEND_W > 1 stops elaboration.
- **`ccv_common_cr_src`**: one slot's sending end. FLOPPED 1 (the wrapper
  holds the boundary flop, the RTL default): valid = go and lead =
  lead_d & go from logic (zero with valid clear; AR 434 (2)), the payload
  the parent's datapath's, the cycle after go.
  FLOPPED 0 (a `no_flop` end): valid, lead and a valid-enabled payload
  register are its own flops.
- **`ccv_common_cr_dst`**: the receiving end's credit. PULSE 1: a flop of
  each valid (credit on landing), nothing more; with FLOPPED 1, REL_MAX > 0
  or RET_MAX > 1 elaboration stops. PULSE 0: credits owed, `owed_q`, from
  `land_rel` (the landing message released now), `land_hold` (held) and
  `rel_n` (held ones released, up to REL_MAX a cycle); a credit goes out on
  any cycle with one owed or released, RET_MAX a cycle (a count, `credit_n`,
  past 1), the rest owed a cycle. FLOPPED only places it: from logic at a
  flopped end, a `credit_q` flop (WIDTH copies) at a no-flop one.
  `owed_bound` holds `owed_q` within DEPTH.

**Each end's form and depth come from `params/links.json`** (`credit_form`,
declared by the sender's architect; an end with none is REG_LATE).
`tools/gen-top.py` writes each block's ends as localparams,
`rtl/top/ports/ccv_<blk>_cr.svh`: `CR_<CH>_FLOPPED`, `CR_<CH>_DEPTH` and,
at a sending end, `CR_<CH>_AVAIL`; the checkers' DEPTH and the skeleton's
depth read the same entry. DEPTH is the schema's `credits_param` or
`CCV_CREDIT_DEPTH`, plus 2(N + bnd_rx), plus 1 for REG_LATE at an RTL
sender of a credited channel (AR 428). Measured in `tools/check-formal.sh`
on `test/formal/fv_link.sv`, full rate and not one less: COMB at a flopped
end and REG at a no-flop end at 4 + 2N; REG_LATE at a flopped end at
4 + 2N + 1. REG at a flopped end also needs 4 + 2N + 1, its counter
behind the boundary flop, so `tools/ccv_links.py` refuses that pairing; a
no-flop COMB end runs full at 3 + 2N and a no-flop REG_LATE end at 4 + 2N,
each a slack of one. A FLOPPED 0 module behind a flopped end, sender or
receiver, is a register in series no depth counts, and falls below full
rate.

**Where the flops count.** `ccv_common_cr_cnt`'s register is on one
module-level waiver, `"credit": true` (`rtl/cg-waivers.json`; AR 415 (3)),
max_flops 9: MIU's 16-deep counter with two thresholds, 8, and csr_cr's
one; each instance still counts against its block's 2%. `cr_src`'s and
`cr_dst`'s fit their modules' allowance at the units' parameters
(`test/common/cg-units.json`, at OOE's, MIU's, RCU's and DCU's).

**A flopped receiving end's credit is from logic** (AR 415): a release
this cycle reaches `credit_o` / `credit_n` in the cycle, the receiving
twin of the named exception above (AR 434 (1)), timed as its pair of port
budgets. Its units (OOE's, MIU's, DCU's) are among the gate's.

### Hard macros: SRAM and register-file arrays, NGD-8

AR's register rev 344, on TI's proposal (revs 408-410), accepted by MA
(MA-3, MA-15 item 5); the every-other-cycle SRAM and the register file are
DA's (Daniel, 2026-11-16, DA tab rev 123; MA-16); byte enables on a
register file alone, and the pin timing below, are Daniel's (2026-11-17).
A large data or tag array is a **hard macro**, never a
flop array, and never inside the NGD count. Yosys maps an inferred memory to
flops and a read mux; behind index nets of tens of thousands of loads the
fanout term alone puts that over the stage (the fixture's 512 x 128 array as
flops: 74,381 flops, 31.1 NGD flop to flop), and its storage would be the
module's flops in every clock-gating count. So an array is one of three
macros, parameterised by its width `W` (bits; a multiple of 8 with byte
enables) and depth `D` (words, 2 or more), whose behavioural views are in
`rtl/macro/`:

- `ccv_common_sram_1rw`: an SRAM (6T), one port, **accessed at most every
  other cycle**: `ce` is never set two cycles running, the bank busy the
  cycle after an access (its assertion `sram_ce_every_other`; the C++
  model counts each violation). Every-cycle bandwidth comes from banking.
  `ce`, `we`, `addr` (`$clog2(D)` bits), `wdata` (W); `rdata` (W). **No
  byte enables**: `ce && we` writes the whole word and reads nothing that
  cycle; `ce && !we` reads, the
  address registered at the edge that samples it and the word on `rdata`
  two cycles on, after the next edge; `!ce` does nothing.
- `ccv_common_rf_1r1w`: a **register file**, for an array that needs a read
  and a write together or unrestricted every-cycle access; never a 1R1W
  SRAM. A read port (`re`, `raddr`, `rdata`) and a write port (`we`,
  `waddr`, `wdata`) on one clock, each usable every cycle, whole words. A
  read of the word written at the same edge returns the OLD word (read
  before write); the data is on `rdata` the next cycle. Its area is 3
  times an SRAM's per bit (`CCV_MACRO_AREA_RF_PCT`), the weight any area
  count of the arrays gives it.
- `ccv_common_rf_1r1w_be`: the same register file with **byte enables**,
  `wmask` (W/8, a bit per byte, byte 0 in bit 0) on its write port: `we`
  writes the bytes `wmask` selects. It is the only macro with byte
  enables, and they cost 1.5 times the register file's area per bit
  (`CCV_MACRO_AREA_BYTE_EN_PCT`), 4.5 times an SRAM's. An array that writes
  part of a word is this, or an SRAM or plain register file that merges the
  bytes itself (a read, a merge, a whole-word write).

`check-ngd` holds the contract (NGD-8, every run): each macro's input
pins are the ones it times, and only a register file's `_be` macro has a
`wmask` (its controls: an SRAM view that gains one, a `_be` view that
loses it). An SRAM cannot take a mask at all: it has no such port.

In all three, every input is sampled at the clock edge, by the macro's own input
register; `rdata` holds the last word read until the next read's data (not
X); an unwritten word is unknown; there is no reset. The C++ host's model is
`sim/skel/sram.h`, held to the RTL cycle for cycle by `tools/check-skel.sh`
(`test/vl/vl_sram_tb.cpp`, all three macros, with its controls: among
them a 1rw read sampled a cycle early, `ce` two cycles running, which the
RTL's assertion must stop by name, the `_be` register file's mask ignored,
and a byte mask honoured by the plain one).

**Size and shape limits** (`tools/check-ngd.py`, MACRO-1; Daniel, 2026-11-17). One
instance holds DATA_W x D / 8 bytes of data, at the parameters its unit gives
it: the size and the efficiency below count data bits only, before ECC, the
spare row and the spare column (DA rulings TI-475 (2), TI-476 (2)); the shape
counts the whole word, W. A register file's DATA_W is its W:

| Macro | Least | Most | Widest word (W) | Most words (D) |
|---|---|---|---|---|
| register file (`ccv_common_rf_1r1w`, `_be`) | 512 B (`CCV_MACRO_RF_MIN_BYTES`) | 8 KiB (`CCV_MACRO_RF_MAX_BYTES`) | 256 bits (`CCV_MACRO_RF_MAX_W`) | 1024 (`CCV_MACRO_RF_MAX_WORDS`) |
| SRAM (`ccv_common_sram_1rw`) | 4 KiB (`CCV_MACRO_SRAM_MIN_BYTES`) | 32 KiB (`CCV_MACRO_SRAM_MAX_BYTES`) | 128 data bits and their SECDED check bits, 137 (`CCV_MACRO_SRAM_MAX_DATA_W`, `CCV_MACRO_SRAM_MAX_W`) | 4096 (`CCV_MACRO_SRAM_MAX_WORDS`) |

Each bound is allowed (Daniel, 2026-11-17). The shape limits, width and
words, are set by layout: no instance may outgrow the dimensions that can be
repeated over top (Daniel, 2026-11-17). An SRAM's W counts its SECDED check
bits (every SRAM carries them, TI-474 (6), outside the macro), so 128 data
bits make 137; a register file's 256 is its whole word. An array wider or
deeper is split, across instances, by columns or by rows. A smaller array is flops or a smaller macro kind; a
larger one is split into instances (banks, ways). Outside the limits an
instance needs a waiver in `rtl/macro-waivers.json`, written by the
block's architect and approved by Daniel before the block is complete
(Daniel, 2026-11-17; `approved` records it, and check-ngd lists each
waiver still awaiting it): the module, the
instance as check-ngd names it, the macro, its exact W and D (a change of
size fails again), `why` (the justification: what it holds, why it cannot
be resized, split or built otherwise, what was measured), `by` and `date`.
A waiver that excuses nothing, or lacks a field, is refused. Its controls
(check-ngd's selftest): the fixture shrunk to a 2 KiB SRAM and a 256-byte
register file fails both and passes with their waivers; each bound passes
and one byte past it fails; each shape bound passes and one bit or one word
past it fails, alone, and its waiver excuses it; a waiver of another size,
one without its `why`, and one that excuses nothing are refused.

**Size and efficiency** (Daniel, 2026-11-17). An array type is most
efficient, in power and area per bit, at its largest legal size. Per bit it
costs `CCV_MACRO_SIZE_PENALTY_PCT` (20%) more at its smallest legal size, and
the penalty is linear in bytes in between. A waived instance below the
smallest continues the line; one above the largest gets no credit for it. So
two 16 KiB SRAMs cost about 11.4% more per bit than one of 32 KiB, and a
512 B register file 20% more than one of 8 KiB. The penalty multiplies the
type's own weight (3 times an SRAM's per bit for a register file, 4.5 times
with byte enables). Those weights compare the types each at its largest,
most efficient size (Daniel, 2026-11-17): an 8 KiB register file against
a 32 KiB SRAM. check-ngd prints each instance's penalty and its area in
SRAM-bit equivalents, every run. Its controls check the line: no penalty at
the largest size, the full 20% at the smallest, 10% at the middle, more below
the smallest, none above the largest, and the weights.

**Array efficiency, a block statistic** (Daniel, 2026-11-17). Each block
publishes one number for all its arrays, register files and SRAMs together:
the bits its macros hold over what they cost in SRAM bits at the largest
legal SRAM. Cost is each instance's size penalty times its type's weight. A
block whose arrays are all 32 KiB SRAMs scores 1.0. Others score:

| Arrays | Efficiency |
|---|---|
| All 32 KiB SRAMs | 1.0 |
| All 4 KiB SRAMs (the smallest) | 0.83 |
| 8 KiB register files | 0.33 |
| 8 KiB register files with byte enables | 0.22 |

A mix weighs each instance by its bits. check-ngd's block line gives it with
the block's other figures, every gate: `arrays: N macro(s), K KiB,
efficiency E (a 32 KiB SRAM is 1.0)`. It counts every instance path once,
at its unit's parameters, the block's own module included. A block report
(such as `docs/rcu-block-report.md`) carries the figure from that line. Its
controls are in check-ngd's selftest:

- the metric for all large SRAMs, a large register file, the smallest SRAM,
  and a mix;
- a fixture block of two `sram_fx`, whose line must give its four macros'
  figure, 0.601.

### Array reliability: SECDED (DA rulings TI-474 to TI-476)

Every SRAM holds SECDED ECC (Daniel, 2026-11-17). The SRAM wrapper holds no
ECC logic: the encode and decode are the block's own, and where their
latency hides is the block architect's choice (TI-475 (3)). Register files
and flop arrays carry none. Error events and corrected-error counts go to the
architectural fault system (AR's, TI-475 (4)), not to BIST.

**The word.** `ccv_common_sram_1rw`'s `W` is the whole word, check bits
included; `DATA_W` its data bits; `ECC_K` the data bits of each SECDED code
word (default `DATA_W`, one code word). A code word of k data bits takes
R(k) = clog2(k + clog2(k) + 1) + 1 check bits: (72,64), (137,128). So
W = DATA_W + (DATA_W / ECC_K) x R(ECC_K), and check-ngd's MACRO-1 fails an
SRAM whose W is anything else, waiver or not, and one whose `ECC_K` does not
divide `DATA_W`. The widest word, 137, is one (137,128) code word; two
(72,64) code words, 144 bits, are over it.

**The code**, in `rtl/common/` (inner helpers, combinational, timed in their
parent), and `sim/skel/secded.h` for a model, bit for bit:

| Helper | Does | At K = 128 |
|---|---|---|
| `ccv_common_secded_enc` | data to check bits | 14.5 NGD |
| `ccv_common_secded_syn` | data and stored check bits to the syndrome (zero: no error) | 15.4 NGD |
| `ccv_common_secded_fix` | data and syndrome to the corrected data `q`, `sec` (one bit wrong, corrected) and `ded` (two or more; `q` not to be used) | 15.4 NGD (10.7 to `q`) |

A Hsiao code: data bit i's column is the i-th R-bit vector of odd weight 3
or more, by weight and then by value; a check bit's is its unit vector.

**What it costs a pipeline.** The encode, 14.5 NGD, with the SRAM's data
setup (8), leaves its input about 2.5 NGD after a flop: encode from flops,
or flop the check bits. The decode cannot follow the SRAM's late `rdata`
(18.1 at 128 x 512) in its stage, and the syndrome and the fix together
are over 25: flop `rdata` (with at most a slice of logic), then the
syndrome, then fix. Or use the data speculatively from the `rdata` flop
and replay when the flopped syndrome is nonzero, which is a single error
only one time in very many reads.

**Its checks.** check-skel holds the RTL to the C++ code at 37 and 128 data
bits, on random words with none, one, two or three bits flipped (every one
of data and check bits a candidate): check bits, `q`, `sec`, `ded` and the
syndrome agree, one error is corrected and two are detected. Its controls:
the model's columns swapped, a single error's `q` taken uncorrected, and two
errors taken as one, each caught. check-ngd's MACRO-1 controls: the
fixture's SRAM (128 bits, 120 of them data), a word without its check bits,
one a check bit short, a code word that does not divide the data (each
refused, a size waiver no excuse), one (137,128) code word, (72,64) at 4096
words, a 2048 x 137 SRAM that is 32 KiB of data (passes; counted on all its
bits, over), and two (72,64) code words held to the 137-bit shape.

**Injection, DCU's side** (RA 153 (5); MA-28 (c), AR 401, which retired
MIU's `CCV_MIU_ECC_INJECT`). With `CCV_DCU_ECC_INJECT=N` the DCU stub flips
one stored bit of every Nth hit's line under the check bits it carries on
`ccv_dcu_miu_rsp` (`check_bits`, 9 a 128-bit word, 72 a slot: `CCV_DCU_ECC_K`,
`CCV_DCU_ECC_CHECK_W`; MA-29, AR 404). A non-zero syndrome on any code
word of the slot is a CE, and a CE is answered twice (DI-134; MA revs 441
(2), 443, 445; TI-729): the MIU withholds the first answer's completion and
keeps its req_id, as for a UE's; DCU re-reads the line through its
corrector, its re-read queued in the bank like a mispredict's (hence
`CCV_DCU_LOAD_QUEUE_BOUND`'s three turns a waiter), and answers again with a
clean line, which is the id's one answer. The MIU never corrects a line. A
UE on the re-read takes the UE path. Coverage bins `ce_second_answer` and
`ue_on_ce_second` (the MIU model counts them in its MIUBINS). check-kernel
runs hit, transp4 and spinwait with every hit a CE, clean, and vadd6 and
transp4 at every third under each pairing of stub and model MIU and DCU;
its controls: `ce-close-first` (either MIU takes the first answer, its line
uncorrected) and `ce-second-drop` (either DCU never sends the second: the
id is never answered). check-sv-hosted requires the same results on both
hosts, `ce-close-first` included.

**Uncorrectable errors and the machine check** (AR 370; DA rev 124; ISA
v1.9 O-86). A UE in a clean L1 line is recovered: DCU invalidates the line
and refetches it as a miss, and records its location (bank, set and way: the
array row, never the address) in a table of `CCV_DCU_UE_TRACK` entries
(MA-19), cleared only by reset. Anything else is core-fatal: a UE in a dirty
line, in a writeback's victim read or a fill, a second UE at a recorded
location (a hard error), or one that finds the table full. DCU raises `ue` on
`ccv_dcu_cru_err`; CRU latches MACHINE_CHECK, asks RAU (on
`ccv_cru_rau_cfg`, `kill_grid` all ones) to kill every grid, and writes
F-MACHINE (cause 10) into every live context's record not yet written. The
skeleton's DCU stub takes every Nth read hit as a UE under
`CCV_DCU_UE_INJECT=N` (`CCV_DCU_UE_TRACK` overrides the table's size);
bins `ue_recover`, `ue_fatal`, `machine_check`. check-kernel runs vadd and
ldpar (recovered, exact), hit (a hard error) and the four predicate
kernels, predswap, predspill, predlane and predmerge (a dirty line, each
UE on a predicate store's merge read), and provswap with a one-entry
table (full), with controls `ue-no-track`, `ue-dirty-recover`,
`mce-ignore`, `mce-no-record`, `mce-no-kill`, `ue-answer` and
`ue-answer-merge` (the stub answers a withheld merge read; MIU refuses
it); check-sv-hosted requires the same on both hosts. AR's option (3)
(TI-487): DCU withholds the read a core-fatal UE hits, and a
machine-checked run ends once MACHINE_CHECK is latched and F-MACHINE
written, with no ack. A machine-checked run is held to its retire order;
its memory and its unretired instructions' checks are moot.

**Error injection in the SRAM model** (TI-475 (4)). `Sram1rw`
(`sim/skel/sram.h`) flips bits of every Nth read it delivers under
`CCV_SRAM_ECC_INJECT=N`: one bit (a single error, corrected), or two under
`CCV_SRAM_ECC_INJECT_BITS=2` (the double-error knob, detected), counted in
`injected()`. A block model that keeps an array behind `Sram1rw` decodes
with `secded.h`, as its RTL will, and counts a correction in its bin
`sram_ecc_fix`; no block model does yet, so check-skel's `sram_test`
is that model alone: (72,64) words read back under single errors, each
corrected and the data exact, and the double-error test, each read
detected (`ded`) and none taken as corrected; controls `noinject` (the bin
stays empty) and `rawread` (the uncorrected word differs).

**Error events: `ccv_common_err`** (AR 370 (6); DA rev 124;
`rtl/common/ccv_common_err.sv`). One unit serves a block's arrays (DCU's
16): each SECDED decode that finds an error reports it, a lead
(`ev_lead[k]`) and a cycle later its payload (`ev_v[k]`, `ev_ue[k]`,
`ev_hit[k]`, the recovery-table hit, `ev_row[k]`, never an address, and
`ev_syn[k]`), any number of arrays in one cycle. On the CSR star, host-only
(IS O-38; `csr_v` leads `csr_req` = {address, write data, write enable};
`csr_rsp` = {done, read data} and `csr_credit` two cycles after):
CE_COUNT and UE_COUNT (saturating, each adding its cycle's popcount; a
write clears one), ERR_LOG and ERR_ROW (the first error since the log was
cleared, the lowest reporting array first: array, row, syndrome, CE or UE,
the table hit, and overflow; a write clears it), and ERR_CTRL (the CE alert
threshold, which raises `ce_alert`, status only; INJECT, which pulses
`inj_go[k]` for array k to flip one bit, or two with `inj_two`, of its next
write). It selects the lowest array within each group of four from its
inputs and across the groups from its flops, for depth. Its unit is
`test/cg/cg-units.json`'s `err`, at DCU's size (293 flops, its 7 loose
flops within the module's allowance; 24.5 NGD flop to flop, 7.4 from an
input). check-skel holds it to a value model of its registers
(`test/vl/vl_err_tb.cpp`, 8-bit counters, so they saturate), with three
controls built into the RTL, each caught: `CCV_CTL_ERR_NOSAT` (the
counters wrap), `CCV_CTL_ERR_OVERWRITE` (a second error overwrites the
log) and `CCV_CTL_ERR_HIGH_FIRST` (the highest array logged). A block
adopts it in its own RTL (DCU's `dcu_err`, DI's): one instance, the arrays'
events on `ev_*`, its CSR star port on `csr_*`, `ce_alert` to its
`ccv_dcu_cru_err`, and each array's write path taking `inj_go[k]` and
`inj_two`.

### Array test and repair (DA rulings TI-474 to TI-476)

Every hard macro (`ccv_common_sram_1rw`, `ccv_common_rf_1r1w`, `_be`), and
nothing else (a flop array is scan-only and has none of this), has a BIST
override and a spare row, and an SRAM over `CCV_MACRO_COL_REPAIR_BYTES`
(8 KiB) of data a spare column, in its wrapper, `rtl/macro/`. The wrapper
holds only these, never ECC logic; an ECC event goes to the fault system
(`ccv_common_err`), not to BIST.

| Pins | Does |
|---|---|
| `bist_en` | overrides the whole functional interface: each input `p` is taken from `bist_p` (`bist_ce`, `bist_we`, `bist_addr`, `bist_wdata`; `bist_re`, `bist_raddr`, `bist_waddr`, and `bist_wmask` on `_be`), and `rdata` is BIST's read data too |
| `rep_row_en`, `rep_row` | the spare row, outside the array: every access to word `rep_row` goes to it, the array's row neither written nor read |
| `rep_col_en`, `rep_col` | an SRAM with `COL_REPAIR` (DATA_W x D / 8 over 8 KiB) only: bit `rep_col` of every word, the spare row's too, is the spare column's |

Every one is sampled at the edge, as the functional pins are, and is
static in mission mode. With them all zero, the tie-off, a macro is bit
for bit what it was without them.

**Scan around the array** (Daniel, 2026-11-28). A macro is no scan cell,
so without help every path ending at an array's inputs or starting from
its read data would lose its scan coverage. Each wrapper instantiates
`ccv_common_array_scan` (`rtl/common/`): a **shadow flop** sampling every
functional input (`ce`/`we` or `re`/`we`, the addresses, `wdata`, `wmask`
where there is one; never a `bist_` or `rep_` pin), and an **injection
flop** on every `rdata` bit, capturing the array's own read data, which
the wrapper muxes onto `rdata` while `scan_en` is set. All of them are one
inferred clock gate on `scan_en`, each register `(* keep *)`, so in mission
mode their clock never toggles: check-cg measures the module as a unit
(`array_scan`, `test/common/cg-units.json`) and finds that gate enabled in
no scenario, and its control, the shadow flops clocked in mission mode
(`test/macro/array_scan_bad.sv`), fails. `scan_en` is a wrapper input,
default 0, class `dft`: ported up and tied off at the block's top wrapper
with the BIST pins (`params/bist.json` takes `scan_en` and `test_en` by
exact name), untimed by check-ngd, exempt from CG-5 by name only. The
`rdata` mux is on every read path, so check-ngd's `rdata` launch adds a
measured 2:1 mux's data-to-output depth (`macro_ref("scanmux")`), and its
macro contract fails a view without `scan_en` or whose `rdata` skips the
mux. The scan flops sit inside the macro's black box, so a block's 2%
count does not see them; they are always gated, so they would take none
of it. Both hosts model it: `sim/skel/sram.h` captures the read data under
`scan_en` and returns it while set, and `test/vl/vl_sram_tb.cpp` drives
`scan_en` in phases on the three pin-driven instances, its control
`noscan` (the mux missing) caught; with `scan_en` 0 the lockstep is as
before.

**The port-up rule.** A module that instantiates a macro brings its BIST
and repair pins up as its own inputs, unchanged in value, and so does
every parent, up to the block's top module `ccv_<blk>`, whose generated
top wrapper ties them off (never the pin ring) until BIST insertion. The
macros of a broadcast group share one set of BIST inputs (`bist_g<n>_*`);
each instance has its own repair inputs (`rep_<inst>_*`). The block lists
its top module's ports in `params/bist.json`; `tools/gen-top.py` writes
them to `rtl/top/ports/ccv_<blk>_bist_ports.svh`, which `ccv_<blk>`
includes after its port list (the stub and the DPI shim do), and ties each
to zero in `ccv_<blk>_w`. It refuses a name that is not `bist_*` or
`rep_*`, a width under 1, and a block `params/blocks.json` does not have.
Every pin has a default, its tie-off, so an instantiation written before
the rule (DCU's `dcu_btag`) elaborates unchanged as a mission-mode
instance; such a block ports its pins up when it adopts the rule, before
it is complete. No block lists any yet.

**Timing and gating.** check-ngd times none of the BIST and repair pins
(NGD-8's class `bist`: tied off, their paths are BIST insertion's), and
check-cg holds none to CG-5 (only `ce`, `we`, `re` are a macro's enables).
check-ngd's macro contract holds every view to the whole set: a `bist_`
twin of every functional input, `bist_en`, the spare row's pins, an
SRAM's spare column's, and the view's copy of the column-repair bound
equal to the parameter; its controls drop each in turn.

**BIST broadcast groups** (MACRO-3, `tools/check-ngd.py`). A macro's
`BIST_GROUP` (0, the default: a group of its own) names its broadcast
group within its block; the instances of one group share a BIST
broadcast connection and hold at most `CCV_MACRO_BIST_GROUP_MAX_BYTES`
(32 KiB) of data together, counted as MACRO-1 counts, before ECC and the
spares (a 512 x 512 SRAM of (72,64) words is 32 KiB). Groups run in
parallel. check-ngd sums each unit's groups and each block's, over its
every instance path. Its controls: a 32 KiB group passes, one of 33 KiB
fails, groups of their own are not summed, and the fixture with both
macros in group 1 (`sram_fx`'s `GROUP`) is read from its netlist as one
group of 8.5 KiB, which a bound below it fails.

**Its checks** (check-skel). The model, `sim/skel/sram.h`, honours every
pin. `test/vl/vl_sram_tb.cpp` holds it to the RTL cycle for cycle on three
more instances with the pins driven (an SRAM of 2080 x 37 bits, 32 of
them data, so with a spare column; a `_be` register file and a plain one),
BIST's override and the repairs toggled in phases, every word, the spare
row and the spare column written first; the three that leave the pins off
are the tie-off. Its controls, each caught: `norow` (the spare row
selected, its mux not applied), `nocol` (the spare column's likewise) and
`bist-<port>` (BIST's override not applied to that port, for each of
`ce`, `we`, `addr`, `wdata`, `re`, `raddr`, `waddr`, `wmask`).
`sram_test` holds the same directed.

**The timing model** (`tools/check-ngd.py`, NGD-8; Daniel, 2026-11-17).
A macro's pins are timing endpoints and start points, never a path
through, and each is dearer than a flop's. Each input pin is an endpoint
with a setup; `rdata` is a start point with a launch (its clock-to-out):

| Pin | SRAM (`ccv_common_sram_1rw`) | Register file (`ccv_common_rf_1r1w`) |
|---|---|---|
| address (`addr`; `raddr`, `waddr`), and the enables with it (`ce`, `we`; `re`, `we`), which qualify the word lines (Daniel, 2026-11-17) | setup: one-hot decode of D words + `CCV_NGD_SRAM_ADDR_MARGIN` (6) | setup: one-hot decode of D words + `CCV_NGD_RF_ADDR_MARGIN` (4) |
| write data (`wdata`; and `wmask` on the `_be` register file) | setup: `CCV_NGD_SRAM_DATA_SETUP` (8) | setup: `CCV_NGD_RF_DATA_SETUP` (6) |
| read data (`rdata`) | launch: static W-bit D:1 read mux x 100 / `CCV_NGD_MACRO_READ_DYN_PCT` (150) + `CCV_NGD_SRAM_READ_GUARD` (6) + the scan injection mux | launch: the same mux / 1.5 + `CCV_NGD_RF_READ_GUARD` (4) + the scan injection mux |

The decode and the read mux are not assumed: check-ngd synthesises a
static one-hot decode and a static AND-OR read mux (its select decoded) at
the instance's W and D, and times them as it times any unit, the fanout
term included. The mux is synthesised 8 bits wide and timed W bits wide,
its select logic shared by the W bits: a slice of 4 bits or more reads
exactly what the whole mux does (64 x 32, 64 x 128 and 128 x 128 checked),
one of a single bit up to 2.9 NGD more, since ABC shares a decoded select
only across bits it sees. A control holds the slice to the mux synthesised
whole at 64 x 128. The divisor is the dynamic read mux's speed over a
static one's; the margins and guardbands are knobs in
`params/ccv_params.json`. So the instantiating module's logic into an
input pin is held to the stage less that pin's setup, from its flops, from
an input at its port arrival, or from another macro's `rdata` at that
macro's launch; and the logic after `rdata`, from its launch, to a flop
within the stage, to an output within its required time. The read address
is sampled a cycle before its data leaves (the SRAM's two cycles before),
so it is an endpoint with the write address's setup.

At the fixture's sizes these come to: a 128-word 512-bit SRAM, address
setup 11.5 (decode 5.5), data 8, read data launched at 18.5 (a static mux
of 15.4, and 2.2 for the scan injection mux, Daniel, 2026-11-28), 6.5 left
for logic after it; a 128-word 64-bit register file, address 9.5, data 6,
read data at 15.7. Read data wants a flop close
behind it: the fixture's SRAM read
data takes one XOR into its accumulator, and the XOR fold of the whole
word it used before (12 NGD) is now a control that must fail.

A unit names each macro it instantiates under `"blackbox"`, as it does the
ctech ICG, so the macro is read ports only and cut out of the netlist;
nothing inside it is measured, and it has no unit of its own (`rtl/macro/`
is no design module's directory). The instantiating module's own rules all
still hold: no path straight through it, its outputs and inputs to their
budgets.

**Array clock gates: MACRO-4** (`tools/check-cg.py`; Daniel, 2026-11-28).
Every macro instance's `clk` is the `gclk` of a `ccv_common_array_cg`
(`rtl/clk/`) in the same module; one gate may clock several macros. The
gate's enable is held as any ICG's (CG-2, CG-5), its `test_en` a DFT pin
tied off at the block top, and its DCGE, in each of the idle, medium and
high scenarios, to a floor set by its fanout k, the number of macro `clk`
pins its `gclk` drives (DA 2026-11-28 (TI-615)):

    floor(k) = 75 - 25 (k - 1) / 7 percent, for 1 <= k <= 8
    floor(k) = 50 percent (CCV_DCGE_ARRAY_MIN_PCT), for k >= 8

so k = 1: 75 (a gate of one macro saves no more than a flop gate, and is
held as one), k = 2: 71.43, k = 4: 64.29, k = 8 and more: 50. In
`tools/check-cg.py` that is `array_floor()`, under
`ENFORCE_ARRAY_FANOUT_FLOOR` (on); off, the floor is a flat 50. A unit names the gate under
`"blackbox"`, as it does the ICG. The instances that broke the rule when it
was made sit on `rtl/array-cg-ratchet.json` (DCU's `dcu_btag`: `g_rf[0].u_rf`,
`g_rf[1].u_rf`), which only shrinks: an entry outside its baseline, and one
that now passes, fail. Controls (`--selftest-macro`): `sram_fx` with both
macros on one gate passes, at 100%; on the raw clock (`ACG` 0) both fail;
the gate always open (`ACG` 2) fails CG-3 in idle; the fanout floor at its
edges, k = 1 at 74% failing and 75% passing, k = 4 at 64% failing and 64.3%
passing, k = 8 at 50% passing, k = 12 at 50% passing and 49% failing (and,
with it off, the flat 50%); the ratchet's listed, unlisted, out-of-baseline
and stale entries.

**Array clock metrics** (report only; Daniel is choosing what to enforce).
check-cg prints one line a block, summed over its parts as the 2% is (by
its units where the block has no top yet): its arrays, its array gates,
arrays per gate (fanout), the ungated array clock load ratio (gates +
ungated macros) / arrays, and an activity factor A = (c x gates + sum_i
k_i (1 - DCGE_i)) / arrays, k_i gate i's fanout, an ungated macro counted
as an always-open gate of one whose DCGE is its use, each DCGE its worst
scenario's. c, an ICG's clock pin load over a macro's, is 0.1, a
placeholder until the target library (Q-48) gives both. The load ratio and
A are report only (DA 2026-11-28 (TI-615)): their ceiling is written and
off, a one-line change in `tools/check-cg.py` with its fixture already in
the selftest (`ENFORCE_ARRAY_LOAD_RATIO`, `ARRAY_LOAD_RATIO_MAX`); the
fanout floor above is the one enforced.

**Clock gating** (`tools/check-cg.py`). The macro's storage is not flops: it
counts in neither the module's flop total, its 2% allowance, the block's,
nor any DCGE. Its enables -- `ce` and `we`, `re` and `we` -- come from the
instantiating module's own flops (CG-5), as every enable does; the macro
registers them, so their depth is NGD-8's, not CG-2's. A macro has no
reset, so it is no RST-2 endpoint, unless the module's reset reaches one of
its pins through logic, where it is used as at a flop's D pin.

**The name.** A macro is one of the cells `tools/lint-rtl.py` lists in
`MACROS`, with its enables, named `ccv_common_sram_<ports>` or
`ccv_common_rf_<ports>` and in
`rtl/macro/` (CCV-L27): the name is what takes its storage out of the
counts, so no other module may carry it. Its file is the only place a
memory array is written. The fixture, `test/macro/sram_fx.sv` (a 64 Kibit
one-port SRAM, accessed every other command, and a register file with byte
enables), passes
both checks, and its controls
fail them: an index through a multiply (NGD-8 at `addr`), read data through
one (NGD-8 at `rdata`), read data through a fold that would fit after a
flop but not after `rdata`'s launch (NGD-8), each pin-timing knob set past
its pin's slack (that pin fails, the other macro's do not), the one-bit
reference mux held to the mux synthesised whole, the arrays inferred as
flops (NGD-1), and each enable from an input (CG-5) (`--selftest`, or
`--selftest-macro` alone).

### CCV-L26 — nothing Yosys cannot parse

Both simulators accept these; Yosys 0.33 does not. So a file using them is
green in simulation and dies only when it reaches formal — the flow a designer
is least likely to be running while writing. The credit checker hit exactly
this: its first per-message age queue was a 2-D packed array with `int'()`
casts, and it took down the cover run.

Measured against Yosys, not assumed — and the boundary is not where you would
guess:

| Construct | Yosys 0.33 |
|---|---|
| `logic [A][B] x;` as a declaration or port | **rejected** |
| `logic [A][B] f;` as a member *inside* a packed struct | accepted |
| `int'(e)`, `integer'`, `shortint'`, `longint'`, `byte'` | **rejected** |
| `foo_t'(e)` — a cast to a typedef name | **rejected** |
| `signed'(e)`, `unsigned'(e)`, `W'(e)`, `6'(e)` | accepted |
| `logic [A] x [B];` — unpacked | accepted |
| `foo_t x` — one packed struct, as a declaration or port | accepted |
| `foo_t [A] x` — a packed array of packed structs, as a port | **accepted and mis-elaborated**: sized by `A` alone, fields made implicit 1-bit nets, warnings only |

The idiom to reach for instead is one flat vector indexed with part-selects,
`x[i*W +: W]`, which is what `rtl/if/ccv_common_chk_credit.sv` now does, or,
for an array of structs at a port, one struct-typed port per element, which
is what the generated top does. The array-of-structs case is the dangerous
one: Yosys doesn't reject it, it sizes the port by the array bound, turns the
fields into implicit 1-bit nets, and only warns.
`tools/check-top-wiring.py` refuses those warnings as well as the lint rule
refusing the construct.

**What Yosys reads, it must read as written** (OI-44, 2026-10-17). Every
Yosys the gate runs, SymbiYosys's included, is `tools/shim/yosys`, which
makes an error of each warning that means the netlist is not the RTL: a
select out of bounds (bits set to undef), an implicitly declared
identifier (the array-of-structs case above among them), conflicting
drivers, a net read with no driver, a combinational loop.
`tools/check-yosys-strict.sh` provokes each with a fixture in `test/yosys/`
that plain Yosys passes with a warning. Run a flow outside the gate the same
way, `PATH="$PWD/tools/shim:$PATH"`; `tools/check-cg.py` does so itself. A
misread with no warning is still possible: Yosys 0.33 once dropped a
saturating increment inside a function in `ooe_wake`, silently, and only
check-cg's replay showed it.

The rule flags only what Yosys rejects. A rule that also flags accepted forms
gets exempted, and an exemption habit is how rules die. To keep that honest in
the direction that matters, `rtl/lint/reference_common_yosys.sv` exercises every
permitted form and `check-1d` reads it **with Yosys** on every run: a form the
rule permits but Yosys rejects would be the worst outcome available — both
simulators green, lint silent, formal dead.

### CCV-L24 — `_b` is a complement

A net named `_b` must be driven through an inversion. It complements a *value*,
which is often an expression or a bit-select rather than a net of its own, so
no same-named sibling is required — an earlier version demanded one and was
wrong. Use `_n` for a signal that is simply defined active-low; that carries no
obligation.

### CCV-L01 — one module per file, filename matches module name

Required by build automation and assumed by most lint tooling. Also what makes
a block's file findable from a waveform hierarchy without a search.


### CCV-L03 — no `initial` blocks and no delays in design RTL

Reset behaviour comes from the synchronous reset. `initial` for state is not
synthesizable intent, and it hides the reset-vs-un-reset decision that §6
requires each block to make explicitly at Stage 4a.

Testbenches and instrumentation are exempt — that is what they are for.

### CCV-L04 — `<=` in sequential logic, `=` in combinational

Ordinary discipline, worth enforcing because the failure is a race that
reproduces intermittently and differently per simulator. Use `always_ff` and
`always_comb` rather than bare `always @`, so the tool checks the intent too.

No inferred latches — left to `verilator --lint-only`, which already detects
them precisely.

### CCV-L05 — no bare `assert` / `assume` / `cover`

Everything goes through the Stage 1b macros in `rtl/include/ccv_assert.svh`.

This is not a formatting preference. Stage 1a finding F-1: the three tools
accept three different dialects and no two overlap — Icarus rejects assertion
labels, Yosys rejects the `else` action block, Icarus rejects `$past`. A
hand-written property is broken in at least one tool, and in the worst case
silently.

### CCV-L06 — no DPI imports in design RTL

Event instrumentation is bound to a block from outside it, never written into
it. A DPI import in a design module is not synthesizable, and §9's argument for
preferring `bind` for assertions applies here with more force.

### CCV-L07 — an unreachable case branch assigns `'x`, never holds

§6's first listed X-safety rule: explicit X-injection for unreachable states,
rather than the implicit hold that squashes the bug.

Either spelling satisfies it — a `default:` branch, or an X prologue before the
case. The prologue is often the more natural style and reaches the same
guarantee, so the rule accepts both:

    always_comb begin
      y = 'x;                 // prologue
      case (sel) ... endcase
    end

    case (sel) ... default: y = 'x; endcase   // or a default branch

    // (neither)              // silently holds, and the bug survives

### X-propagation: matching VCS X-Prop with the tools we have

§6 requires X-correctness to be designed in by convention rather than
inherited, because neither simulator has dependable X-prop semantics. There is
no VCS-equivalent X-propagation mode anywhere in the flow.

**The rule: a selection on control must be X-deterministic.** Exactly three
constructions are legal; anything else is X-optimistic, which means the bug is
invisible rather than merely unhandled.

| Route | Construction | Behaviour on an unknown selector |
|---|---|---|
| **Prohibition** | `if`/`case` whose control **inputs** carry `` `CCV_ASSERT_KNOWN `` | The X is flagged at its source |
| **tmerge** | Ternary (`?:`), or the `` `CCV_XMUX* `` macros | Agreeing bits keep their value, differing bits go X |
| **xmerge** | `case`/`casez` with an X-default covering everything it assigns | The whole result goes X |

All measured, with `i0=1100 i1=1110 i2=1100 i3=1101` (bits 3,2 agree; 1,0
differ):

| Construct | `sel=xx` | `sel=1x` |
|---|---|---|
| `if`-chain | `1101` — the **last** branch | `1101` |
| ternary | `11xx` | `110x` — narrows on partial X |
| `case` + X-default | `xxxx` | `xxxx` |
| `casex` | `1100` — **silently matched branch 0** | `1100` |

Two things to take from that table:

- **The ternary operator is already X-pessimistic in the LRM.** It produces
  exactly what VCS calls tmerge, with no tool mode, no pragma and no primitive
  — and it narrows correctly when only *part* of the selector is unknown. The
  asymmetry against `if`/`case` is the whole lever this section rests on.
- **An `if`-chain does not pick the first branch, it falls through to the
  last.** Every comparison against an unknown selector is itself unknown, so
  the chain lands on the final `else`. Which branch that is depends on the
  ordering, not the design. The answer is definite, arbitrary, and
  indistinguishable from a correct one.

**Prefer prohibition where it applies.** It is the strongest of the three: it
reports X at the source rather than tracking its spread, it works in every
tool, and — unlike propagation — it is *provable under formal*. Choose tmerge
over xmerge where either is allowed, since a blanket X trains people to ignore
X. But `case` is too useful to abandon, and an X-defaulted `case` is a fully
legal, natural-style answer.

**The primitives are conveniences, not requirements.**
`` `CCV_XMUX2/4/8 `` and `` `CCV_XHOLD `` in `rtl/include/ccv_xprop.svh` just
save writing a ternary chain; they introduce no semantics. Code that spells the
chain directly is equally correct and equally lint-clean.

#### This has exactly one witness

Verilator is 2-state and cannot see X at all. Under formal an un-reset register
is a free **two-state** value (F-8), so `$isunknown` is identically false
there. **Icarus is the only tool in the flow that observes any of this.**

That is a structural weakness — the same shape as the event-emission path
(F-13) — and it is the real argument for prohibition being primary: an
assertion fires under Icarus *and* proves under formal, while propagation is
checkable in one place only. It also makes the periodic X-pass (§6, and per
block at Stage 4c) load-bearing rather than supplementary.

`tools/check-xprop.sh` is the differential regression: it asserts the three
constructions **disagree** on an unknown selector. If they ever agree, these
rules are ceremony and should be deleted.

#### Sequential enables: `if` is the right form inside `always_ff`

The one place `if` on control is *preferred* rather than merely tolerated.

    always_ff @(posedge `CCV_CLK) begin
      if (`CCV_RST)         q_cs01h <= '0;
      else if (ld_en_cs00h) q_cs01h <= d_cs00h;
    end

This is the shape that carries an enable to synthesis as a clock-gating
candidate, and since 2026-10-16 it is required, not only preferred: see
*Local clock gating* above for the form (CG-1) and what makes the enable a
good one (CG-2, CG-3). The X obligation is discharged by **prohibition** — a
`` `CCV_ASSERT_KNOWN `` on the enable — not by merging, and the rules as
written already permit exactly this.

**With a real gate, the assertion matters more, not less.** A feedback mux with
an unknown enable holds a stale value. An ICG with an unknown enable produces
an unknown *clock*, and every flop behind it is then undefined. The prohibition
is doing more work in the gated case, which is the opposite of the intuition.

**Measured (F-17):** both spellings synthesise to the *same* enable flop in
Yosys — `$_DFFE_PP_` without reset, `$_SDFFE_PP0P_` with it. Yosys's `opt_dff`
recognises the feedback mux and converts it, so nothing is lost semantically
either way. The reason to prefer `if` is that commercial gating insertion is
more reliably triggered by it, and **that is not something this toolchain can
verify** — Yosys 0.33 has no `clockgate` pass at all. It infers the enable and
stops; turning `$dffe` into an ICG plus a gated clock is a mapping decision it
never makes.

**This is linted (CCV-L25), and the basis matters.** The rule does not claim
the two forms differ — they provably do not, in the only synthesis tool
available here. What it enforces is *intent*: an `if` states "this is a
clock-gating candidate", a feedback mux states "this is a mux", and the
project has chosen to write RTL for where the flow is going rather than for
what Yosys does today.

That distinction is why the earlier decision not to lint it was wrong. It was
right about the evidence and wrong about the rule — what is being enforced is
a design decision, not a belief about a tool, and a design decision is exactly
what lint is for. `rtl/lint/reference_gated_enable.sv` is the standing proof that
the preferred form is clean under every other rule.

`` `CCV_XHOLD `` remains available for the case this does not cover: an enable
that genuinely cannot be proven X-free, where merging beats holding.

**In `always_comb`, the preference inverts** — there is no gate to infer, so
the ternary's tmerge is free and strictly better.

### CCV-L16 — `casex` is banned outright

Measured above: with an unknown selector `casex` treats X as a don't-care and
matches the **first** branch. That is neither pessimism nor optimism — it is an
arbitrary answer wearing the costume of a real one.

`casez` is permitted, because `z` don't-care does not make `x` a don't-care: a
`casez` with an unknown selector still matches nothing and falls to its
default. It is subject to the same X-default requirement as `case`.

### CCV-L17 — no partially X-defaulted case

A `default:` that assigns some of the signals the case writes and not others
leaves the rest holding their previous value on an unreachable branch — the
implicit hold CCV-L07 exists to remove, reintroduced halfway.

Usually a slip rather than intent, which is exactly why it needs a rule.

### CCV-L18 — array write with an unknown index

An unknown index does **not** propagate X. LRM semantics silently **drop the
write**, and no coding construction changes that — the value simply never
arrives, and the array keeps a stale entry that looks legitimate.

Prohibition is the only route here: assert the index known.

### CCV-L08 — control expressions must be X-deterministic

§6's central rule, and the one no stock rule set expresses: it is a
relationship between a control expression and an assertion elsewhere in the
file, not a property of either alone.

An `if` has only the prohibition route — there is no "X-default" for an `if`,
and the alternative is to write the selection as a ternary, which is not an
`if` and so never reaches this rule. A `case` has both routes.

**Why only input ports must carry the assertion.** X enters a module through
its ports or through un-reset state. A locally derived signal is X-free
whenever the inputs it derives from are, so asserting at the boundary
discharges the interior — the same compositional argument F-8 makes for
`` `CCV_ASSUME_KNOWN ``, one level down. Un-reset state is the other source,
and is covered separately by the reset line at Stage 4a and by
`` `CCV_ASSERT_READ_VALID ``. `rst` is exempt: §6 makes it globally
synchronous and always reset.

**Limits, stated because a rule trusted beyond its reach is worse than one not
trusted at all.** This reads ANSI port lists, matches identifiers textually,
and does not follow hierarchy, `` `include `` boundaries or non-ANSI
declarations. It is a net, not a proof. The proof is the formal run.



**§6's central rule, and the highest-payoff one in this guide.**

The move is to *prohibit* X on control rather than propagate it. `if (x)`
silently takes the false branch in every 4-state simulator — that is the LRM's
own X-optimism, not a tool defect — so X on a control signal is invisible
unless something asks. This asks.

It works in every tool regardless of X-propagation fidelity, it is formally
provable, and it reuses the §7 assertion machinery instead of being a parallel
mechanism. Coding style is then the complement: **propagate X on data, where
it is cheap and reliable; prohibit X on control, where propagation is not.**

    `CCV_ASSERT_KNOWN(mode_known, mode)
    always_comb begin
      unique case (mode)
        ...
        default: dout = 'x;
      endcase
    end

**Under formal the known-macros are constant true** (finding F-20, which
corrects F-8). Yosys reads `$isunknown(s)` as "`s` equals 0", so
`assume(!$isunknown(s))` pinned an input to all ones, and the assert failed on
every legal 0. The formal model has no X: registers and inputs are free
two-state values. So X-freedom is the simulators' question, and formal proves
the protocol over every value instead. Write `` `CCV_KNOWN(s) ``, never a bare
`$isunknown`, in any property Yosys may read.

**Do not use `$isunknown` for the un-reset-payload invariant.** Also F-8: an
un-reset register gets a free *two-state* value under formal, so
`$isunknown(payload)` is identically false and the property is vacuously true.
State it structurally instead, over the valid bit, which is what §6's
invariant literally says:

    `CCV_ASSERT_READ_VALID(rob_read_valid, rob_rd_en, rob_entry_v)

### CCV-L12 — every interface typedef has a checker, referencing every control field

Interface checker convention §3: *"Every interface typedef has exactly one
associated checker module. No typedef may exist without one; lint enforces
this."* And §4: *"a field added to the struct and not to the checker is a lint
failure."*

`schema/interfaces.json` declares the typedef; `rtl/if/ccv_common_chk_<name>.sv`
must exist, and must reference every field marked `control: true`.

Control fields specifically, not all fields — §6 prohibits X on control and
propagates it on data, so a control field carries an obligation and a data
field does not. `issue_t`'s `payload` is deliberately unreferenced for exactly
that reason.

This is a cross-file rule, so it has no counter-example in a `.sv` fixture;
`tools/check-1d.sh` points it at `rtl/lint/bad_interfaces.json` instead.

### CCV-L13 — no `bind` at a design boundary

**Stage 1a finding F-9, and the reason is the failure mode, not the missing
feature.**

| Tool | `bind` |
|---|---|
| Verilator | works |
| Icarus | syntax error on the `bind` statement — honest, and cheap |
| Yosys / `sby` | **parses it, ignores it, garbage-collects the checker** |

Yosys prints `Removing unused module '\chk'` and the proof then passes a
property written to be false. Every standalone block proof would have been
empty, and nothing in the output would have said so.

The convention's §4 originally specified `bind`, for good reasons — RTL stays
readable, checkers stay out of synthesis, and modes can be re-bound per flow
without touching design source. Those reasons are still right; the mechanism
is simply not available. Instantiate with `` `CCV_CHECKER `` instead.

**What it costs:** `bind` kept checkers naturally out of synthesis, and
instantiation does not. Synthesis is deferred (§6 resolved scope decisions), so
this is recorded debt rather than a present cost — but it is the one part of
`bind` with no substitute, and it should be settled before the first synthesis
attempt rather than discovered there.

`bind` is still fine for Verilator-only instrumentation, where nothing is lost.

#### `cover` does nothing in simulation on this stack

Worth knowing before relying on one. Measured (Stage 1a case 03): an immediate
`cover` is **`SILENT` in both Icarus and Verilator** and `COVER-HIT` only under
`sby -m cover`. Concurrent `cover property` is worse — it does not parse in
Icarus or Yosys at all.

So a `cover` is a **formal-only** construct here. That is not a reason to write
fewer of them; it is a reason to make sure they are *run*, which is why
`tools/check-if.sh` puts the satisfiability covers through `sby -m cover`
rather than trusting a simulation regression to exercise them. A guard that is
never run carries exactly as much information as no guard.

### CCV-L14 — every checker carries a satisfiability cover

Interface checker convention §3.3, which calls a contradictory `assume` set
*"the single most dangerous failure mode in the whole formal strategy, because
it produces false confidence rather than a visible error."*

Spike cases 34 and 35 make that concrete rather than rhetorical. Case 34
carries contradictory assumes and `assert (1'b0)` — a property that cannot hold
— and BMC returns **PASS**, with no counterexample and nothing to distinguish
it from a real proof. Case 35 is the same assume set with a `cover` asking
whether the assumed state is reachable: **COVER-MISS**, the guard firing.

    `CCV_IF_SAT(iss_accept_reachable, accepted)

The covers are **unconditional, never mode-resolved**. A guard that switched
off in the mode where assumptions are active would be absent exactly when it is
needed. They must also *run* alongside any proof relying on the assumption set
— a guard that is never run carries no information — which `tools/check-if.sh`
does.

### CCV-L15 — checker properties must be mode-resolved

Use `` `CCV_CONTRACT_M(MODE, ...) ``, not bare `` `CCV_ASSERT ``.

A bare assertion in a checker ignores the `MODE` parameter, so the checker
cannot act as a formal cut-point: instantiated on an input boundary in `ASSUME`
mode it would still assert, the environment would go unconstrained, and the
proof would fail spuriously — or, worse, the intended constraint would simply
be absent and a neighbouring proof would look fine.

Three macros are exempt and intentionally so:

- `` `CCV_ASSUME_KNOWN `` — an environment constraint in simulation, constant
  true under formal, where there is no X to constrain (F-20).
- `` `CCV_IF_SAT `` — a guard, never mode-resolved, per CCV-L14.
- `` `CCV_IF_CONFIG `` — a check on the checker's own parameters, below.

Each is a *named* macro rather than a bare `` `CCV_ASSERT `` precisely so this
rule keeps full force inside checkers. A file-scope lint exemption would have
switched CCV-L15 off across the one file it matters most in.

### `CCV_IF_CONFIG` — misconfiguration is not a protocol violation

A parameterised checker can be misconfigured, and the interesting
misconfigurations break no protocol rule at all:

| Misconfiguration | What it looks like instead |
| --- | --- |
| credit depth below the credit loop (round trip + turnaround, Q-43) | the channel runs below full bandwidth, `DEPTH / loop` of it — indistinguishable from healthy backpressure |
| timeout N below the round trip | `response_within_n` fires on a channel behaving perfectly, and the first instinct on seeing it is to raise N — i.e. the check teaches you to disbelieve it |

Nothing else in a checker catches either, because nothing else looks at the
parameters:

    `CCV_IF_CONFIG(depth_covers_credit_loop,  DEPTH     >= ROUND_TRIP + CCV_CREDIT_TURNAROUND)
    `CCV_IF_CONFIG(timeout_covers_round_trip, TIMEOUT_N >= ROUND_TRIP)

**Never mode-resolved.** Under `MODE=ASSUME` a mode-resolved version would turn
a misconfiguration into an *assumption* and constrain it away — the proof would
then hold only over the configurations that are already correct, and say so
nowhere. A configuration error is wrong in every mode.

`tools/check-if.sh` builds each misconfiguration and requires the matching
assertion name to fire. Every other check in that file is a *stays quiet*
check, and a check that has been deleted is very quiet.

### CCV-L09 — no `interface`/`modport` on a port list

See *Load-bearing: interface style* above. Settled by F-4.

### CCV-L10 — no comment line opening with a tool's name

A `// verilator ...` comment is parsed as a metacomment pragma and rejected as
an unknown one. This is a prose hazard, not a code one, and it cost three
builds while Stages 1a and 1b were being written — which is precisely the
argument for a lint rule rather than a note. Reword so the line does not start
with the tool name. Genuine pragmas (`lint_off`, `coverage_off`, …) are
recognised and allowed.

### CCV-L11 — every design module cites the spec it implements

§9: "Each module references the spec artifact it implements — its Stage 4a
internal-behavior spec — so RTL and spec stay traceable to each other as both
evolve."

A dedicated comment line, so the reference is findable mechanically:

    // Spec: docs/blocks/scheduler-4a.md

---

## Assertion placement

§9 prefers `bind`, so properties live in separate files, RTL stays readable,
and properties are naturally excluded from synthesis.

**Available, with one constraint.** Stage 1a case 17: `bind` works under
Verilator and is rejected by Icarus and by Yosys's native front end. Since
Verilator is the default simulator (§6) and carries the day-to-day assertion
regression, `bind` is usable for the properties that run there. Properties
that must also hold under the Icarus X-pass or under formal are written
**inline**, through the same macros.

The split follows the tier boundary the macro library already draws, so it
adds no new concept:

- **Inline** — tier-1 boolean properties, `CCV_ASSERT_KNOWN`, and anything a
  formal target depends on.
- **`bind`** — tier-2 temporal properties and testbench-side checkers, which
  Icarus does not carry anyway.

## Stating a property over time

There is no separate assertion clock. Every macro bottoms out in
`always @(posedge clk)`, and `clk`/`rst` are resolved **at the expansion site**
— they are whatever those names mean in the module the macro appears in, which
is why CCV-L02 requires them to be named that. The `_AT` variants take explicit
names for the rare module that cannot. Nothing is generated internally, and
with a single clock domain (§6) there is nothing to disambiguate.

Because these are immediate assertions inside a clocked block rather than
concurrent properties, they see **pre-NBA values** — a register written with
`<=` at the same edge reads as its old value. That matches what a concurrent
property's preponed sampling would give, so the distinction rarely bites; it
holds because CCV-L04 keeps `<=` in sequential logic, which is one more reason
that rule is not cosmetic.

### Tier 1b — bounded temporal properties

No sequence construct exists in any tool (F-2) and `$stable` is
Verilator-only, so anything spanning cycles is a counter or a shadow register
plus a boolean property. Three of those are common enough to be in the library:

| Macro | Contract |
|---|---|
| `` `CCV_ASSERT_STABLE_WHILE(name, cond, sig) `` | `sig` may not change for as long as `cond` holds continuously |
| `` `CCV_ASSERT_STABLE_FOR(name, start, sig, n) `` | `sig` is sampled when `start` pulses and held for `n` cycles |
| `` `CCV_ASSERT_RESPONSE_WITHIN(name, req, ack, n) `` | a request is answered within `n` cycles |

Mode-resolved forms for checkers — `` `CCV_STABLE_WHILE_M ``,
`` `CCV_STABLE_FOR_M ``, `` `CCV_RESPONSE_WITHIN_M `` — take `MODE` first and
are what CCV-L15 requires inside a checker.

These are tier **1b**, not tier 2: being boolean properties over ordinary
state, they are green in all three tools, including under Icarus and under
formal. Only `` `CCV_PAST `` and the `_T` macros are Verilator-and-formal-only.

Three things to know before using them:

- **The state is real.** It elaborates in every flow and the solver carries it,
  so a wide `sig` or a large `n` costs proof time. Keep `n` as small as the
  contract requires.
- **`name` must be unique in the module** — it is pasted into the declared
  signal names, and a collision reports a redeclaration of the generated
  signal rather than pointing at the macro.
- **`CCV_ASSERT_RESPONSE_WITHIN` assumes one outstanding request**; the age
  counter clears on any `ack`. A pipelined interface with several in flight
  needs one age per outstanding message, which is what
  `ccv_common_chk_credit.sv` carries. It was one counter until its negative
  controls showed a second message could wait ~2N (`fail-open-register.md`).

`CCV_ASSERT_RESPONSE_WITHIN` is what replaces liveness. `s_eventually` does not
exist anywhere (F-2), so "a request is eventually answered" cannot be stated at
all — every interface gets a bounded latency with a **justified N** instead.
That is strictly weaker: it bounds the wait, it does not prove the absence of
deadlock.

**Two tool behaviours that shape how these get tested** — both bit during this
work:

- `$bits()` directly in a declaration range elaborates cleanly everywhere and
  then crashes Icarus at *runtime*, but only when the declared signal is driven
  from a different `always` block. The macros route it through a `localparam`.
  (F-14)
- Verilator `$stop`s on the first assertion failure, so a negative test
  covering several properties in one build only ever observes one. Build one
  property per run. (F-15)

## What cannot be written, and what to write instead

Stage 1a finding F-2: **no multi-cycle sequence construct works in any of the
three tools** — not `##n`, not `sequence`, not `throughout`, not property local
variables, not `s_eventually`. Verilator reports them as `Unsupported:` rather
than miscompiling them, which is the good version of this news.

Consequences, which land on Stage 2 when interface contracts are written:

- A **request-to-response contract** is an explicit tracking register plus a
  boolean property over it. The checker carries its own state, so it is a thing
  to review rather than a thing to read.
- **Deadlock freedom** cannot be stated as liveness. It becomes a bounded
  property — *a request outstanding for more than N cycles is a failure* —
  which is strictly weaker, and N is a number somebody has to justify. The
  round trip turned out uniform, so it is one global N plus one for the
  memory path (`CCV_P_TIMEOUT_N`, `CCV_P_TIMEOUT_MEM`), both provisional.
- **One-cycle history** is available as `` `CCV_PAST `` in tier 2, which is
  the Verilator-and-formal tier.

## Synthesizable subset

- No `initial` for reset behaviour (CCV-L03), no delays.
- `always_ff` / `always_comb`, not bare `always @`.
- No inferred latches.
- No `casex`. `casez` only with a paired `CCV_ASSERT_KNOWN` on the selector,
  since don't-care matching is exactly where an X selector hides.
- `unique` / `priority case` where the intent is exclusivity — their implied
  assertions fire on no-match, which is what an X selector looks like once
  CCV-L08 has banned X on control. Note Stage 1a: those implied assertions are
  checked by Verilator and are **silent** in Icarus and Yosys, so they
  supplement CCV-L08 rather than replacing it.
