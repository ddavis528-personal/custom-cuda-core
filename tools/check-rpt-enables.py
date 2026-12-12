#!/usr/bin/env python3
"""The sequential repeater's enables, checked on the netlist Yosys infers.

  tools/check-rpt-enables.py [--file=rtl/phys/ccv_common_rpt.sv]

Simulation cannot see this: a payload register that loads every cycle carries
the same data as one enabled by valid, since the payload only matters when
due. What differs is power, which is the point of the enable. So for each
configuration below, Yosys elaborates the repeater (`proc; opt`) and, stage
by stage, every flop must be one of:

  - payload and trace id: an enable flop whose enable is THIS stage's valid
    flop -- the previous cycle's valid;
  - lead slice: taken in the same cycle as its valid, since a lead rides
    with valid. At the first stage that valid is the module's input, which
    may not reach a clock enable (CG-5): a plain flop, written every cycle.
    At a later stage, an enable flop on the previous stage's valid flop.
    A boundary stage that is the first (BOUNDARY 1 at a source end, or at
    a destination end with no link stage) names it bnd_lead_q, which
    check-cg charges to the block (DA tab rev 108); every other is lead_q;
  - valid, wake, credit, stall: one each per stage, reset by the module's
    flopped reset, no enable;
  - rst_n_q: the reset, flopped once (RST-1), a plain flop on rst_n.

Anything else fails, with the flop named. `--file` checks a (mutated) copy,
which is how tools/check-phys.sh proves the check can fail.
"""
import json
import os
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import ccv_slang as slang  # noqa: E402
CONFIGS = [  # (stages, boundary, dst_end, slots, width, lead mask, trace)
    (1, 0, 0, 1, 8, 0x0, False),
    (3, 0, 0, 1, 12, 0x0, True),
    (2, 0, 0, 1, 20, 0xf, True),
    (4, 0, 0, 1, 16, 0x0c1, False),
    (2, 0, 0, 4, 10, 0x3, True),
    (0, 1, 0, 2, 12, 0x3, False),     # a flopped end alone: bnd_lead_q
    (2, 1, 0, 1, 20, 0xf, True),      # source end: the boundary is first
    (2, 1, 1, 1, 20, 0xf, True),      # destination end: the boundary is last
    (0, 1, 1, 1, 16, 0x0c1, False),   # destination end, no link stage
]


def bnd_first(stages, boundary, dst_end):
    """The repeater's BND_FIRST: its first stage is the boundary flop."""
    return bool(boundary) and (not dst_end or stages == 0)


def netlist(path, stages, boundary, dst_end, slots, width, lead, trace, tmp):
    out = os.path.join(tmp, "rpt.json")
    # The read every flow makes (tools/ccv_slang.py): read_slang, the
    # parameters given at elaboration.
    read = slang.read_cmd(
        ["rtl/ccv_assert_pkg.sv", path], "ccv_common_rpt",
        {"STAGES": stages, "BOUNDARY": boundary, "DST_END": dst_end, "SLOTS": slots,
         "PAYLOAD_W": width, "LEAD_MASK": lead},
        ["CCV_TRACE"] if trace else [])
    script = ("%s; hierarchy -top ccv_common_rpt; proc; opt; write_json %s"
              % (read, out))
    r = subprocess.run(["yosys", "-q", "-p", script], cwd=ROOT,
                       capture_output=True, text=True)
    if r.returncode:
        sys.exit("yosys failed: %s" % (r.stderr or r.stdout)[:500])
    return json.load(open(out))["modules"]["ccv_common_rpt"]


def check(mod, stages, boundary, dst_end, slots, width, lead, trace):
    first = bnd_first(stages, boundary, dst_end)
    stages += boundary     # every stage, the boundary's with the link's
    # Every net name a bit carries, so a flop is named by what it drives.
    names = {}
    for n, v in mod["netnames"].items():
        for i, b in enumerate(v["bits"]):
            names.setdefault(b, set()).add((n, i))

    def bit(net, i=0):
        return mod["netnames"][net]["bits"][i]

    def valid_at(node, j):   # slot j's valid on node `node`
        return (bit("src_valid", j) if node == 0
                else bit("g_stage[%d].valid_q" % (node - 1), j))

    bad = []
    pulse_bits = {}
    rst_q = bit("rst_n_q") if stages else None
    for cname, c in mod["cells"].items():
        t = c["type"]
        if "dff" not in t:
            continue
        q = c["connections"]["Q"]
        en = c["connections"].get("EN")
        who = sorted(names.get(q[0], {("?", 0)}))
        if q[0] == rst_q:
            if t != "$dff" or c["connections"]["D"][0] != bit("rst_n"):
                bad.append("rst_n_q: the reset, flopped, must be a plain flop on rst_n (is %s)"
                           % t)
            continue
        # The register, not an alias of it: pay_en is valid_q under its
        # enable's name (docs/rtl-coding-style.md, "Local clock gating").
        stage = [n for n, _ in who if n.startswith("g_stage[")]
        net = next((n for n in stage if n.endswith("_q")), stage[0] if stage else None)
        if net is None:
            if all(n.startswith("$formal") for n, _ in who):
                continue          # the known-assertion's plumbing, under -formal
            bad.append("flop %s drives %s, which is no stage's" % (cname, who[0][0]))
            continue
        k = int(net[len("g_stage["):net.index("]")])
        reg = net.split(".")[-1]
        if reg in ("valid_q", "wake_q", "credit_q", "stall_q"):
            if en is not None or "sdff" not in t:
                bad.append("%s: a pulse, must be reset and never enabled (is %s)" % (net, t))
            elif c["connections"]["SRST"][0] != rst_q:
                bad.append("%s: reset by %s, not by the flopped reset rst_n_q"
                           % (net, sorted(names.get(c["connections"]["SRST"][0],
                                                    {("?", 0)}))[0][0]))
            pulse_bits[(k, reg)] = pulse_bits.get((k, reg), 0) + len(q)
            continue
        j = int(net.split("g_slot[")[1].split("]")[0]) if "g_slot[" in net else 0
        if reg in ("pay_q", "tid_q"):
            want = bit("g_stage[%d].valid_q" % k, j)
            why = "this stage's slot-%d valid (the previous cycle's)" % j
            mask = ~lead if reg == "pay_q" else -1
        elif reg in ("lead_q", "bnd_lead_q"):
            if (reg == "bnd_lead_q") != (k == 0 and first):
                bad.append("%s: a %s lead register at stage %d; bnd_lead_q is the first "
                           "stage's when it is the boundary flop, lead_q every other"
                           % (net, "boundary" if reg == "bnd_lead_q" else "link", k))
                continue
            want, why = valid_at(k, j), "the stage's slot-%d input valid (the same cycle's)" % j
            mask = lead
            if k == 0:
                live = [i for i in range(len(q)) if (mask >> _off(names, q[i], net)) & 1]
                if live and en is not None:
                    bad.append("%s: enabled by %s; at the first stage a lead is written every "
                               "cycle, since its valid is an input (CG-5)"
                               % (net, sorted(names.get(en[0], {("?", 0)}))[0][0]))
                continue
        else:
            bad.append("%s: an unexpected register" % net)
            continue
        # Only the bits this register exists for: a payload register's lead
        # positions are dead, and so are a lead register's others.
        live = [i for i in range(len(q)) if (mask >> _off(names, q[i], net)) & 1]
        if not live:
            continue
        if en is None:
            bad.append("%s: loads every cycle; must be enabled by %s" % (net, why))
        elif en[0] != want:
            bad.append("%s: enabled by %s, not by %s"
                       % (net, sorted(names.get(en[0], {("?", 0)}))[0][0], why))
    for k in range(stages):
        for reg, n in (("valid_q", slots), ("credit_q", slots),
                       ("stall_q", slots), ("wake_q", 1)):
            if pulse_bits.get((k, reg)) != n:
                bad.append("g_stage[%d].%s: %s flop bits, want %d"
                           % (k, reg, pulse_bits.get((k, reg), 0), n))
    return bad


def _off(names, b, net):
    """The bit's index within `net`."""
    for n, i in names.get(b, ()):
        if n == net:
            return i
    return 0


def main():
    path = "rtl/phys/ccv_common_rpt.sv"
    for a in sys.argv[1:]:
        if a.startswith("--file="):
            path = a.split("=", 1)[1]
    fails = 0
    with tempfile.TemporaryDirectory() as tmp:
        for cfg in CONFIGS:
            stages, boundary, dst_end, slots, width, lead, trace = cfg
            bad = check(netlist(path, *cfg, tmp), *cfg)
            tag = "STAGES=%d BOUNDARY=%d%s SLOTS=%d W=%d LEAD=%#x%s" % (
                stages, boundary, " DST_END" if dst_end else "", slots, width, lead,
                " +trace" if trace else "")
            if bad:
                fails += 1
                print("RPT_ENABLES %s: %d finding(s)" % (tag, len(bad)))
                for m in bad[:6]:
                    print("  " + m)
            else:
                print("RPT_ENABLES %s: ok" % tag)
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
