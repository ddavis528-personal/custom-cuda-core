#!/usr/bin/env python3
"""THE TOP-LEVEL RULE, checked on the elaborated netlist, at both levels of
the physical hierarchy: ccv_top holds hardening wrappers and the nets
between them, and each wrapper holds its block, its repeaters and the nets
between them -- and nothing else.

  tools/check-top-pure.py [--mutate=<one of MUTATIONS>]

Exit 0 clean, 1 a rule broken (for a mutant, the rule it must break), 2 a
mutant that broke another rule only, 3 a read that failed or a mutation
that no longer applies (never 1: tools/check-top.sh counts 1 as refused).

Why a hard rule (rtl-coding-style.md, "The top level"): everything the core
does is then inside a block, where a block's own checks see it, and the rest
is pure connectivity, which the wiring check validates bit for bit. And the
floorplan can abut the wrappers: no cell outside a block or a repeater needs
a place to sit, and no glue hides between two of them. The first thing it
moved was the clock gates: each block gates core_clk inside itself, on its
own quiescence or stall, so the signals that decide sleep never leave it.

Yosys elaborates the top with read_slang, the one SystemVerilog read every
flow makes (tools/ccv_slang.py; Daniel, 2026-12-15, off read_verilog), the
hierarchy kept, a module per instance (with `proc`, so a stray always-block
becomes a cell; slang's buffer on each connection is read as the wire it
is). Two more reads leave the repeater and the hard-reuse templates
unelaborated, so their cells carry each instance's parameters. On ccv_top
and on every wrapper module:

  R1  every cell is what that level may hold: at the top, the 45 wrappers,
      one per block instance, named for it; in a wrapper, exactly one block
      (u_blk) of the wrapper's type, and sequential repeaters (u_rpt_*,
      in a generate block where the wrapper's stages are parameters, and
      u_ft_*). Under CCV_CHECK the top may also hold the one checker bank
  R2  no constant on any cell port, and none on the module's own ports: a
      tie-off is a cell in a netlist, and a decision nobody owns. One
      exception, owned by params/links.json credit_on_receipt (AR's rev
      322, RA-41): a repeater elaborated with CREDIT_ON_RECEIPT loads its
      boundary credit from its own valid flop and does not read dst_credit,
      which its wrapper ties to 0, since the block has no credit port there.
      A second, owned by schema/interfaces.json no_stall (AR 586, WA-40):
      at the top, the sender's _stall input of a no_stall channel is tied
      to 0, and only to 0; any other constant, port or channel stays
      refused
  R3  every bit a cell reads is driven, by exactly one cell output or module
      input port
  R4  every bit a cell drives is read, by a cell or a module output port:
      an unloaded output is logic with nowhere to go. The no_stall exception
      (AR 586): a no_stall receiver's _stall output at the top, which only
      the checker bank reads, so is unread in the synthesis view
  R5  every module output port bit is driven by a cell

The synthesis view (no defines) is held to all of it. The checking view
(CCV_CHECK, CCV_TRACE) may add the checker bank, which observes: its ports
may take constants and its inputs are loads, but it may drive nothing.

--mutate edits a temporary copy so that it breaks one rule, and the check
must then fail, naming that rule:
  gate      a top-level clock gate, as the top used to have   R1
  tie       a wrapper's reset tied high at the top            R2
  flop      a top-level flop between two wrappers             R1
  float     a wrapper's reset left unconnected                R3
  unloaded  a wrapper output disconnected                     R4
  wrapgate  a clock gate inside FET's wrapper                 R1
  wraptie   FET's block reset tied high inside its wrapper    R2
  dupreuse  a second lane template, the same circuit          R6
  paramreuse a lane given a parameter override                R6

  R6  hard reuse (params/links.json "hard_reuse"): every instance of such a
      type is a template used as it is, with no parameter override, and no
      two templates of the type are the same circuit
  R7  every block has its clock gate (docs/clock-gate.md): exactly one
      ccv_common_clk, clocked by the block's core_clk port, and under
      CCV_CHECK its clk_gated port is that gate's own `gated` -- the
      observation the wake checkers read is the real decision, not a tie.
      And the ctech ICG appears inside ccv_common_clk and nowhere else

  gatetie   FET's clk_gated tied instead of the gate's report R7
  gateclk   FET's gate clocked by something other than core_clk R7

  R8  every repeater the synthesis view instantiates with stages is a unit
      of rtl/top/rpt-units.json, which tools/check-cg.py and check-ngd.py
      measure like any module (Daniel, 2026-10-18), and every unit there is
      one of them: read from the elaborated netlist, not the generator

  rptunits  a unit the netlist has no repeater for              R8
  cortie    FET's ifill repeater, elaborated, its dst_credit tied
            to 0 as a credit-on-receipt end's is, without the
            parameter                                            R2
  corfree   RCU's issue repeater with CREDIT_ON_RECEIPT off, its
            dst_credit still tied                                R2
"""
import json
import os
import re
import subprocess
import sys
import tempfile

import ccv_ctech
import ccv_slang

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOP = os.path.join(ROOT, "rtl", "top", "ccv_top.sv")
BANK = "ccv_common_chk_bank"
SCHEMA = os.path.join(ROOT, "schema", "interfaces.json")
NS = set()      # no_stall channels, without ccv_ (AR 586); set in main()
LV = set()      # level channels, without ccv_ (schema level; TI-962 (b))
BIST = {}       # {block: {port}}, from params/bist.json; set in main()
NS_PORT = re.compile(r"^(?P<base>.+?)(?:_c\d\d)?(?:_s\d+)?_(?P<sig>stall|credit)$")


def ns_stall(pname):
    """Whether a port is a no_stall channel's _stall (schema no_stall; AR 586),
    or a level channel's _stall or _credit (schema level; TI-962 (b))."""
    m = NS_PORT.match(pname)
    return bool(m) and (m.group("base") in LV or
                        (m.group("sig") == "stall" and m.group("base") in NS))
BANK_FILE = "rtl/generated/ccv_common_chk_bank.sv"


def hard_reuse():
    """The hard_reuse types in force (CCV_LINKS, as the generators read it)."""
    p = os.environ.get("CCV_LINKS", os.path.join(ROOT, "params", "links.json"))
    return set(json.load(open(p)).get("hard_reuse", []))


def expected_instances():
    """Instance name -> (block type, instance name without u_)."""
    b = json.load(open(os.path.join(ROOT, "params", "blocks.json")))
    want = {}
    for x in b["blocks"]:
        n = x["instances"]
        for i in range(n):
            nm = x["name"] if n == 1 else "%s_%02d" % (x["name"], i)
            want["u_" + nm] = (x["name"], nm)
    return want


def base(t):
    """A cell type without its instance decoration: read_slang, keeping the
    hierarchy, makes a module per instance, ccv_lane_w$ccv_top.u_lane_05,
    and read_verilog named a parameterised one $paramod\\ccv_lane_w\\..."""
    m = re.match(r"^\$paramod[^\\]*\\([^\\]+)", t)
    if m:
        return m.group(1)
    return t.split("$", 1)[0] if not t.startswith("$") else t


def unbuf(mod):
    """`mod` with read_slang's $buf cells read as the wires they are: slang
    puts one on every port connection and continuous assignment, where
    read_verilog joined the nets. Each buffer's output bit is renamed to its
    input (a constant stays one, a tie as before), and the buffer goes."""
    alias = {}
    cells = {}
    for n, c in mod["cells"].items():
        if c["type"] == "$buf":
            for a, y in zip(c["connections"]["A"], c["connections"]["Y"]):
                alias[y] = a
        else:
            cells[n] = c

    def res(b, seen=0):
        while not isinstance(b, str) and b in alias and seen < 1 << 20:
            b, seen = alias[b], seen + 1
        return b
    ports = {k: dict(v, bits=[res(b) for b in v["bits"]]) for k, v in mod["ports"].items()}
    cells = {n: dict(c, connections={k: [res(b) for b in v] for k, v in c["connections"].items()})
             for n, c in cells.items()}
    return dict(mod, ports=ports, cells=cells)


def read(files, defines, tmp, name, blackbox=(), tops=("ccv_top",)):
    """One read_slang of the top, the hierarchy kept (a module per instance),
    with `blackbox` modules left unelaborated: their cells then carry every
    parameter of the instance, which a module per instance does not record."""
    out = os.path.join(tmp, name + ".json")
    extra = ["--best-effort-hierarchy"]
    for b in blackbox:
        extra += ["--blackboxed-module", b]
    shells = ccv_slang.shells(files, [BANK_FILE]) if defines else []
    cmd = ccv_slang.read_cmd(files, list(tops), None, defines, shells, extra=extra)
    # hierarchy with no -top keeps only the module marked top: a second top
    # (the reuse read's probe) is checked by slang's own elaboration.
    hier = "hierarchy -check -top ccv_top; " if list(tops) == ["ccv_top"] else ""
    r = subprocess.run(["yosys", "-q", "-p", "%s; %sproc; write_json %s" % (cmd, hier, out)],
                       cwd=ROOT, capture_output=True, text=True)
    if r.returncode:
        # Not 1: check-top.sh counts 1 as a mutant refused, and a mutant
        # the reader rejects proves nothing about the rule.
        print("yosys failed: %s" % (r.stderr or r.stdout)[-1200:])
        sys.exit(3)
    return {k: unbuf(v) for k, v in json.load(open(out))["modules"].items()}


def elaborate(files, defines, tmp):
    """The design as read_slang elaborates it (Daniel, 2026-12-15: off
    read_verilog), and the parameters of the instances the rules ask about.
    The checker bank, where there is one, is a shell: its PORTS are what the
    rule is about, and its checkers' bodies would take minutes to elaborate.

    Returns (modules, params): params[(module, cell)] is a repeater's or a
    hard-reuse instance's every parameter, from two more reads that leave
    those unelaborated, and params[("probe", type)] a hard-reuse template's
    defaults, from an instance of it with none given."""
    files = [os.path.relpath(f, ROOT) for f in [os.path.join(ROOT, "rtl", "ccv_assert_pkg.sv")] + files]
    mods = read(files, defines, tmp, "top")
    params = {}
    rpt = read(files, defines, tmp, "rpt", ["ccv_common_rpt"])
    for m, mod in rpt.items():
        for n, c in mod["cells"].items():
            if c["type"] == "ccv_common_rpt":
                params[(m, n)] = c.get("parameters", {})
    reuse = sorted({mn for f in files for mn in ccv_slang.modules_of(f)
                    if any(re.match(r"^ccv_%s_w(_v?\d+)?$" % b, mn) for b in hard_reuse())})
    if reuse:
        probe = ccv_slang._write("top_pure_probe", "module ccv_top_pure_probe;\n%s\nendmodule\n"
                                 % "\n".join("  %s u_%s ();" % (r, r) for r in reuse))
        got = read(files + [probe], defines, tmp, "reuse", reuse, ("ccv_top", "ccv_top_pure_probe"))
        for n, c in got["ccv_top"]["cells"].items():
            if c["type"] in reuse:
                params[("reuse", n)] = c.get("parameters", {})
        for n, c in got["ccv_top_pure_probe"]["cells"].items():
            params[("probe", c["type"])] = c.get("parameters", {})
    return mods, params


def cor_unread(mname, n, c, params):
    """A repeater elaborated with CREDIT_ON_RECEIPT (params/links.json
    credit_on_receipt): its boundary credit comes from its own valid flop,
    and dst_credit is not read."""
    if base(c["type"]) != "ccv_common_rpt":
        return False
    return pval(params.get((mname, n), {}).get("CREDIT_ON_RECEIPT", "0")) == 1


def check(where, mname, modules, allowed, params):
    """[(rule, message)] for everything in one module that is not an allowed
    cell or a net between cells. `allowed(name, base type)` returns None to
    accept a cell, "bank" for the observing checker bank, or why not."""
    bad = []
    mod = modules[mname]
    cells, bank = {}, None
    for name, c in mod["cells"].items():
        why = allowed(name, base(c["type"]))
        if why == "bank" and bank is None:
            bank = (name, c)
        elif why is None:
            cells[name] = c
        else:
            bad.append(("R1", "%s: cell %s of type %s %s"
                        % (where, name, base(c["type"]), why)))

    drivers, loads = {}, {}
    for pname, p in mod["ports"].items():
        for b in p["bits"]:
            if isinstance(b, str):
                bad.append(("R2", "%s: port %s has a constant bit" % (where, pname)))
                break
            (drivers if p["direction"] == "input" else loads) \
                .setdefault(b, []).append("port " + pname)
    for name, c in cells.items():
        # A port left out of the instance, or connected empty, is not in
        # `connections` at all: compare with the module's own port list.
        for pname, p in modules[c["type"]]["ports"].items():
            if len(c["connections"].get(pname, [])) != len(p["bits"]):
                bad.append(("R3" if p["direction"] == "input" else "R4",
                            "%s: %s.%s is not connected" % (where, name, pname)))
        for pname, bits in c["connections"].items():
            dr = c["port_directions"][pname]
            if pname == "dst_credit" and cor_unread(mname, name, c, params) and \
                    all(b == "0" for b in bits):
                continue        # R2's one exception: an input the cell never reads
            if mname == "ccv_top" and dr == "input" and ns_stall(pname) and \
                    all(b == "0" for b in bits):
                continue        # R2's no_stall exception (AR 586): the sender sees no stall
            wmod = base(mname)
            if wmod.endswith("_w") and dr == "input" and \
                    base(c["type"]) == wmod[:-2] and \
                    pname in BIST.get(wmod[len("ccv_"):-2], ()) and \
                    all(b == "0" for b in bits):
                continue        # R2's BIST exception: a block's BIST, repair and DFT
                                # ports, tied to 0 in its own wrapper until insertion
                                # (params/bist.json; TI-474 to TI-476)
            if any(isinstance(b, str) for b in bits):
                bad.append(("R2", "%s: %s.%s is tied to a constant" % (where, name, pname)))
            for b in bits:
                if not isinstance(b, str):
                    (drivers if dr == "output" else loads) \
                        .setdefault(b, []).append("%s.%s" % (name, pname))
    bank_loads = set()
    if bank:
        for pname, bits in bank[1]["connections"].items():
            if bank[1]["port_directions"][pname] == "output":
                bad.append(("R1", "%s: the checker bank drives %s" % (where, pname)))
            bank_loads.update(b for b in bits if not isinstance(b, str))

    for b, who in loads.items():
        d = drivers.get(b, [])
        if len(d) != 1:
            bad.append(("R3" if not who[0].startswith("port ") else "R5",
                        "%s: %s reads a bit with %s" % (where, who[0], "no driver" if not d
                                                        else "drivers " + ", ".join(d))))
    for b, who in drivers.items():
        if len(who) > 1:
            continue                 # already reported as a doubled driver
        if b not in loads and b not in bank_loads:
            if mname == "ccv_top" and not who[0].startswith("port ") and \
                    ns_stall(who[0].split(".", 1)[1]):
                continue    # R4's no_stall exception (AR 586): only the bank reads it
            bad.append(("R4", "%s: %s drives a bit nothing reads" % (where, who[0])))
    # One line per rule and port, not per bit.
    seen, out = set(), []
    for r, m in bad:
        k = (r, re.sub(r"\s.*", "", m.split(": ", 1)[1]))
        if (where, k) not in seen:
            seen.add((where, k))
            out.append((r, m))
    return out, len(cells), bank is not None


def own_wrapper(btype, nm):
    """An instance's own wrapper (one with feedthroughs): ccv_<type>_w_<NN>,
    or the type's ccv_<type>_w where the type has one instance (gen-top)."""
    return "ccv_%s_w" % btype if nm == btype else "ccv_%s_w_%s" % (btype, nm[len(btype) + 1:])


def is_wrapper_of(t, btype, nm):
    return t in ("ccv_%s_w" % btype, own_wrapper(btype, nm)) or \
        re.match(r"^ccv_%s_w_v\d+$" % btype, t) is not None


def check_all(modules, with_bank, params):
    want = expected_instances()
    top = modules["ccv_top"]

    def top_allowed(name, t):
        if with_bank and t == BANK:
            return "bank"
        if name not in want:
            return "is not a wrapper instance"
        btype, nm = want[name]
        if not is_wrapper_of(t, btype, nm):
            return "is not %s's wrapper (ccv_%s_w[_v<n>] or %s)" % (
                name, btype, own_wrapper(btype, nm))
        return None

    bad, nw, has_bank = check("ccv_top", "ccv_top", modules, top_allowed, params)
    present = set(n for n, c in top["cells"].items() if top_allowed(n, base(c["type"])) is None)
    for name in sorted(set(want) - present):
        bad.append(("R1", "ccv_top: wrapper %s is missing" % name))
    if with_bank and not has_bank:
        bad.append(("R1", "ccv_top: no checker bank under CCV_CHECK"))

    # Every wrapper the top instantiates: a module per instance under
    # read_slang, counted by the module each is an instance of.
    wraps = set()
    for mname in sorted({c["type"] for c in top["cells"].values()}):
        t = base(mname)
        if not re.match(r"^ccv_\w+?_w(_v?\d+)?$", t):
            continue
        wraps.add(t)
        btype = next((bt for bt, nm in want.values() if is_wrapper_of(t, bt, nm)), None)
        seen_blk = []

        def w_allowed(name, ct, btype=btype, seen_blk=seen_blk):
            if name == "u_blk" and ct == "ccv_%s" % btype:
                seen_blk.append(name)
                return None
            if ct == "ccv_common_rpt" and re.match(r"^(g_rpt_\w+\.)?u_(rpt|ft\d+)_", name):
                return None
            return "is not the wrapper's block (u_blk) or a repeater"

        b2, _, _ = check(t, mname, modules, w_allowed, params)
        bad += b2
        if len(seen_blk) != 1:
            bad.append(("R1", "%s: %d block instances, want exactly one u_blk"
                        % (t, len(seen_blk))))
    return bad, nw, len(wraps), has_bank


def check_gates(modules, with_bank):
    """R7 on every block module the wrappers instantiate."""
    bad = []
    blocks = set()
    for mname, mod in modules.items():
        if re.match(r"^ccv_\w+?_w(_v?\d+)?$", base(mname)):
            for n, c in mod["cells"].items():
                if n == "u_blk":
                    blocks.add(c["type"])
    for b in sorted(blocks):
        mod, b = modules[b], base(b)
        gates = [(n, c) for n, c in mod["cells"].items()
                 if base(c["type"]) == "ccv_common_clk"]
        if len(gates) != 1:
            bad.append(("R7", "%s: %d clock gates, want exactly one ccv_common_clk"
                        % (b, len(gates))))
            continue
        n, c = gates[0]
        if c["connections"]["clk"] != mod["ports"]["core_clk"]["bits"]:
            bad.append(("R7", "%s: %s is not clocked by the block's core_clk"
                        % (b, n)))
        if with_bank and "clk_gated" in mod["ports"] and \
                mod["ports"]["clk_gated"]["bits"] != c["connections"]["gated"]:
            bad.append(("R7", "%s: clk_gated is not %s's `gated` -- the wake "
                        "checkers would read a tie, not the gate" % (b, n)))
    for mname, mod in modules.items():
        if base(mname) == "ccv_common_clk":
            continue
        for n, c in mod["cells"].items():
            if base(c["type"]) == "ccv_common_ctech_icg":
                bad.append(("R7", "%s: a ctech ICG (%s) outside ccv_common_clk"
                            % (base(mname), n)))
    return sorted(set(bad)), len({base(b) for b in blocks})


def check_reuse(modules, reuse, params):
    """HARD REUSE (params/links.json "hard_reuse"), from the netlist, not the
    generator: every instance of such a type is a template used as it is --
    no parameter overrides, so one module is one hard macro -- and no two
    templates of a type are the same circuit, so the set is minimal.
    An instance's parameters, and its template's own, come from reads that
    leave the template unelaborated (elaborate()): an override to a
    parameter's own default is no override, the same circuit either way.
    Returns (findings, {type: (templates, instances)})."""
    want = expected_instances()
    top = modules["ccv_top"]
    bad, summary = [], {}
    for btype in sorted(reuse):
        insts = {n: c for n, c in top["cells"].items()
                 if n in want and want[n][0] == btype}
        mods = {}
        for n, c in sorted(insts.items()):
            t = base(c["type"])
            if params.get(("reuse", n), {}) != params.get(("probe", t), {}):
                bad.append(("R6", "ccv_top: %s is a parameterised %s -- "
                            "not a hard-reuse template" % (n, t)))
            mods.setdefault(t, c["type"])

        def shape(m):
            """A template as a circuit: its cells with their module types and
            a repeater's parameters -- its STAGES among them -- and ports."""
            mod = modules[m]
            cells = tuple(sorted((n, base(c["type"]), tuple(sorted(params.get((m, n), {}).items())))
                                 for n, c in mod["cells"].items()))
            ports = tuple(sorted((p, v["direction"], len(v["bits"]))
                                 for p, v in mod["ports"].items()))
            return cells, ports
        shapes = {}
        for t, m in sorted(mods.items()):
            shapes.setdefault(shape(m), []).append(t)
        for same in shapes.values():
            if len(same) > 1:
                bad.append(("R6", "%s: templates %s are the same circuit -- the "
                            "set is not minimal" % (btype, ", ".join(same))))
        summary[btype] = (len(mods), len(insts))
    return bad, summary


WRAP_FET = os.path.join(ROOT, "rtl", "top", "wrap", "ccv_fet_w.sv")
RPT_UNITS = os.path.join(ROOT, "rtl", "top", "rpt-units.json")
WRAP_LANE = os.path.join(ROOT, "rtl", "top", "wrap", "ccv_lane_w.sv")
WRAP_RCU = os.path.join(ROOT, "rtl", "top", "wrap", "ccv_rcu_w.sv")
WRAP_SYU = os.path.join(ROOT, "rtl", "top", "wrap", "ccv_syu_w.sv")
BIST_JSON = os.path.join(ROOT, "params", "bist.json")
STUB_FET = os.path.join(ROOT, "rtl", "top", "stubs", "ccv_fet.sv")
def decl(t, text):
    """`t` with `text` (a mutant's own declarations) first in the module's
    body, after its port list: slang refuses a name used before it is
    declared (CCV-L30), and a declaration is separate from its assignment
    (CCV-L31)."""
    i = t.index("\n);\n") + 4
    return t[:i] + text + t[i:]


def ns_drop(text, chan):
    """The schema with one channel's no_stall removed."""
    d = json.loads(text)
    for c in d["channels"]:
        if c["name"] == chan:
            c.pop("no_stall", None)
    return json.dumps(d, indent=2)


MUTATIONS = {
    # (rule it must break, file it edits, the edit)
    "gate": ("R1", TOP, lambda t: decl(t.replace(
        ".core_clk(core_clk),", ".core_clk(syu_gclk),", 1),
        "  logic syu_gclk;\n  assign syu_gclk = core_clk & rst_n;\n")),
    "tie": ("R2", TOP, lambda t: t.replace(".rst_n(rst_n),", ".rst_n(1'b1),", 1)),
    "flop": ("R1", TOP, lambda t: decl(t.replace(
        ".rst_n(rst_n),", ".rst_n(rst_q),", 1).replace(
        "endmodule", "  always_ff @(posedge core_clk) rst_q <= rst_n;\nendmodule", 1),
        "  logic rst_q;\n")),
    "float": ("R3", TOP, lambda t: t.replace(".rst_n(rst_n),", ".rst_n(),", 1)),
    "unloaded": ("R4", TOP, lambda t: t.replace(".kill_acks(kill_ack),",
                                                ".kill_acks(),", 1)),
    "wrapgate": ("R1", WRAP_FET, lambda t: decl(t.replace(
        ".core_clk(core_clk),", ".core_clk(fet_gclk),", 1),
        "  logic fet_gclk;\n  assign fet_gclk = core_clk & rst_n;\n")),
    "wraptie": ("R2", WRAP_FET, lambda t: t.replace(
        "    .rst_n(rst_n),", "    .rst_n(1'b1),", 1)),
    # R7: the observation must be the gate's, and the gate on core_clk.
    "gatetie": ("R7", STUB_FET, lambda t: t.replace(
        "assign clk_gated = cg_gated;", "assign clk_gated = 1'b0;", 1)),
    "gateclk": ("R7", STUB_FET, lambda t: t.replace(
        ".clk         (core_clk),", ".clk         (rst_n),", 1)),
    # R2's credit-on-receipt exception is the parameter's, not the port's.
    "cortie": ("R2", WRAP_FET, lambda t: t.replace(
        ".dst_credit({fet_mlc_ifill_credit})", ".dst_credit('0)", 1).replace(
        "if (RPT_FET_MLC_IFILL > 0) begin", "if (1) begin", 1)),
    "corfree": ("R2", WRAP_RCU, lambda t: t.replace(
        ".DST_END(1'b1), .CREDIT_ON_RECEIPT(1'b1)) u_rpt_miu_rcu_data",
        ".DST_END(1'b1), .CREDIT_ON_RECEIPT(1'b0)) u_rpt_miu_rcu_data", 1)),
    # The no_stall exception (AR 586) is the schema's, for a tie to 0, on the
    # sender's stall only.
    "nstieother": ("R2", TOP, lambda t: t.replace(
        ".ooe_rau_status_stall(ooe_rau_status_stall)", ".ooe_rau_status_stall(1'b0)", 1)),
    "nstieone": ("R2", TOP, lambda t: t.replace(
        ".rau_fet_launch_stall(1'b0)", ".rau_fet_launch_stall(1'b1)", 1)),
    # The BIST exception (params/bist.json) is a tie to 0 of a listed port,
    # in the block's own wrapper only.
    "bisttieone": ("R2", WRAP_SYU, lambda t: t.replace(
        ".bist_g1_en('0),", ".bist_g1_en(1'b1),", 1)),
    "bistunlisted": ("R2", BIST_JSON, lambda t: t.replace('"bist_g1_en"', '"bist_g1_xx"', 1)),
    "nsfree": ("R4", SCHEMA, lambda t: ns_drop(t, "ccv_rau_fet_launch")),
    "rptunits": ("R8", RPT_UNITS, lambda t: t.replace(
        '"units": [', '"units": [{"name": "fx", "params": {"STAGES": 3, "SLOTS": 1, '
        '"PAYLOAD_W": 8, "LEAD_MASK": "8\'h0"}}' + ("," if '"units": []' not in t else ""),
        1)),
    # Hard reuse: a lane template duplicated under another name (not minimal),
    # and a lane given a parameter (not one hard macro).
    "dupreuse": ("R6", TOP, lambda t: t.replace(
        "  ccv_lane_w u_lane_05 (", "  ccv_lane_w_v9 u_lane_05 (", 1),
        [(WRAP_LANE, "ccv_lane_w_v9.sv", lambda t: t.replace(
            "module ccv_lane_w (", "module ccv_lane_w_v9 (", 1))]),
    "paramreuse": ("R6", TOP, lambda t: t.replace(
        "  ccv_lane_w u_lane_05 (", "  ccv_lane_w #(.SPARE(1)) u_lane_05 (", 1),
        [(WRAP_LANE, "ccv_lane_w.sv", lambda t: t.replace(
            "module ccv_lane_w (", "module ccv_lane_w #(parameter int SPARE = 0) (", 1))]),
}


def sources(override=None, extra=()):
    """The files Yosys reads: stubs, the repeater, the wrappers, the top --
    with mutated copies replacing or joining them."""
    d = os.path.join(ROOT, "rtl", "top")
    files = sorted(os.path.join(d, "stubs", f) for f in os.listdir(os.path.join(d, "stubs")) if f.endswith(".sv"))
    files.append(os.path.join(ROOT, "rtl", "phys", "ccv_common_rpt.sv"))
    # Each block's clock gate and its ctech cell: inside the block, so no
    # rule here applies to them, but the block does not elaborate without.
    files.append(os.path.join(ROOT, "rtl", "clk", "ccv_common_clk.sv"))
    files += ccv_ctech.files()
    # The CSR header each stub but CRU's answers its slot with (TI-823).
    files.append(os.path.join(ROOT, "rtl", "common", "ccv_common_csr_hdr.sv"))
    files += sorted(os.path.join(d, "wrap", f) for f in os.listdir(os.path.join(d, "wrap")) if f.endswith(".sv"))
    files.append(TOP)
    for old, new in (override or {}).items():
        files = [new if f == old else f for f in files]
    return files + list(extra)


def pval(v):
    """A parameter value from Yosys's JSON: a bit string, or a number."""
    return int(v, 2) if isinstance(v, str) and set(v) <= {"0", "1"} else int(v)


def lit(v):
    """A unit's parameter: a number, or a sized literal (8'h3)."""
    if isinstance(v, int):
        return v
    w, _, x = str(v).partition("'h")
    return int(x, 16) if x else int(w)


RPT_KEY = ("STAGES", "BOUNDARY", "SLOTS", "PAYLOAD_W", "LEAD_MASK")


def check_rpt_units(params, path):
    """R8: the repeaters with stages or a boundary flop the netlist
    instantiates, as (stages, boundary, slots, payload width, lead mask),
    against rtl/top/rpt-units.json's. A stage-0 repeater whose end is flopped
    (BOUNDARY 1, AR's revs 300 and 301) holds a register and has a unit."""
    have = set()
    for key, pv in params.items():
        if key[0] not in ("reuse", "probe"):
            k = tuple(pval(pv.get(n, "0")) for n in RPT_KEY)
            if k[0] or k[1]:
                have.add(k)
    units = {tuple(lit(u["params"].get(n, 0)) for n in RPT_KEY)
             for u in json.load(open(path))["units"]}
    bad = [("R8", "a repeater of %d stage(s), boundary %d, %d slot(s), %d bits, lead %#x "
            "is no unit of %s" % (k + (os.path.relpath(RPT_UNITS, ROOT),)))
           for k in sorted(have - units)]
    bad += [("R8", "unit (%d stage(s), boundary %d, %d slot(s), %d bits, lead %#x) is no "
             "repeater the netlist has" % k) for k in sorted(units - have)]
    return bad, len(have)


def main():
    mutate = None
    for a in sys.argv[1:]:
        if a.startswith("--mutate="):
            mutate = a.split("=", 1)[1]
            if mutate not in MUTATIONS:
                print("unknown mutation %s" % mutate)
                sys.exit(3)
    with tempfile.TemporaryDirectory() as tmp:
        override, extra = {}, []
        if mutate:
            spec = MUTATIONS[mutate]
            edits = [(spec[1], os.path.basename(spec[1]), spec[2])] + list(
                spec[3] if len(spec) > 3 else [])
            for path, name, edit in edits:
                text = open(path).read()
                new = edit(text)
                if new == text:
                    print("mutation %s did not apply" % mutate)
                    sys.exit(3)
                copy = os.path.join(tmp, name)
                open(copy, "w").write(new)
                if name == os.path.basename(path):
                    override[path] = copy
                else:
                    extra.append(copy)
        NS.clear()
        LV.clear()
        chans = json.load(open(override.get(SCHEMA, SCHEMA)))["channels"]
        NS.update(c["name"][4:] for c in chans if c.get("no_stall"))
        LV.update(c["name"][4:] for c in chans if c.get("level"))
        BIST.clear()
        with open(override.get(BIST_JSON, BIST_JSON)) as f:
            for blk, ps in json.load(f)["blocks"].items():
                BIST[blk] = {p["name"] if isinstance(p, dict) else p[0] for p in ps}
        fails = []
        for label, defs in (("synthesis view", []),
                            ("checking view", ["CCV_CHECK", "CCV_TRACE"])):
            mods, params = elaborate(sources(override, extra), defs, tmp)
            bad, nw, nwrap, has_bank = check_all(mods, bool(defs), params)
            rb, reused = check_reuse(mods, hard_reuse(), params)
            bad += rb
            gb, ngated = check_gates(mods, bool(defs))
            bad += gb
            if not defs:
                ub, nrpt = check_rpt_units(params, override.get(RPT_UNITS, RPT_UNITS))
                bad += ub
            if bad:
                fails.append((label, bad))
            else:
                print("  %s: %d wrappers (%d modules), each a block and its "
                      "repeaters, nothing else%s"
                      % (label, nw, nwrap, ", plus the checker bank" if has_bank else ""))
                print("  %s: %d block types, each with its one clock gate%s"
                      % (label, ngated, ", reporting clk_gated" if defs else ""))
                for t, (nt, ni) in sorted(reused.items()):
                    print("  %s: hard reuse, %d template(s) for %d instances"
                          % (t, nt, ni))
                if not defs:
                    print("  %s: %d repeater parameterisation(s), each a unit of %s"
                          % (label, nrpt, os.path.relpath(RPT_UNITS, ROOT)))
        if not fails:
            print("TOP_PURE ok")
            return 0
        for label, bad in fails:
            print("TOP_PURE violated (%s): %d finding(s)" % (label, len(bad)))
            for r, m in bad[:8]:
                print("  %s %s" % (r, m))
        if mutate:
            want = MUTATIONS[mutate][0]
            got = {r for _, bad in fails for r, _ in bad}
            print("MUTANT %s: want %s, got %s" % (mutate, want, " ".join(sorted(got))))
            return 1 if want in got else 2
        return 1


if __name__ == "__main__":
    sys.exit(main())
