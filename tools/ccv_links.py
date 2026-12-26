"""params/links.json: which hardening wrapper holds how many repeater stages
of each channel instance. The one parser, shared by tools/gen-skel.py (the C++
skeleton's link latency, the checker bank's parameters) and tools/gen-top.py
(the wrappers and the top), so the two realisations cannot read it apart.

The format is documented in the file itself. Every problem is collected and
reported together, by entry, rather than stopping at the first.
"""
import json
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEFAULT = os.path.join(ROOT, "params", "links.json")
MAX_STAGES = 16
HOP = re.compile(r"^\s*([a-z][a-z0-9_]*)\s*:\s*(\d+)\s*$")


def path():
    """The links file in force: CCV_LINKS overrides the default, which is
    how a check builds the machine with a different split."""
    return os.environ.get("CCV_LINKS", DEFAULT)


def inst_name(btype, idx, ninst):
    """A block instance's (and its wrapper's) name, without the u_ prefix."""
    return btype if ninst == 1 else "%s_%02d" % (btype, idx)


def load(chans, cinst, binst, ninst, links_path=None):
    """Per channel instance (index into cinst): a list of hops
    [(wrapper index or None for EXTERNAL, stages)], src first, dst last.

    `binst` is [(type, n)]; a wrapper index is a block-instance index."""
    p = links_path or path()
    with open(p) as f:
        d = json.load(f)
    names = {inst_name(t, n, ninst[t]): k for k, (t, n) in enumerate(binst)}
    by_chan = {c["name"][4:]: c for c in chans}
    errs = []
    chosen = {}          # cinst index -> (specific?, entry no, hops)
    for no, e in enumerate(d.get("links", []), 1):
        where = "links[%d]" % no
        unknown = set(e) - {"channel", "copies", "route", "why"}
        if unknown:
            errs.append("%s: unknown key(s) %s" % (where, ", ".join(sorted(unknown))))
        c = by_chan.get(e.get("channel", ""))
        if c is None:
            errs.append("%s: no channel %r (names are without ccv_)"
                        % (where, e.get("channel")))
            continue
        where = "%s (%s)" % (where, e["channel"])
        cps = e.get("copies", "all")
        specific = cps != "all"
        if cps == "all":
            cps = list(range(c["ninst"]))
        elif not (isinstance(cps, list) and cps and
                  all(isinstance(x, int) and 0 <= x < c["ninst"] for x in cps)):
            errs.append("%s: copies must be \"all\" or a list of copies 0..%d"
                        % (where, c["ninst"] - 1))
            continue
        hops = []
        for h in str(e.get("route", "")).split(">"):
            m = HOP.match(h)
            if not m:
                errs.append("%s: hop %r is not 'wrapper:stages'" % (where, h.strip()))
                hops = None
                break
            hops.append((m.group(1), int(m.group(2))))
        if not hops:
            continue
        if len(hops) < 2 or hops[0][0] != "src" or hops[-1][0] != "dst":
            errs.append("%s: a route runs 'src:n > ... > dst:n'" % where)
            continue
        for w, s in hops:
            if s > MAX_STAGES:
                errs.append("%s: %s:%d is more than %d stages" % (where, w, s, MAX_STAGES))
        for copy in cps:
            ci = next(i for i, x in enumerate(cinst)
                      if x["chan"] is c and x["inst"] == copy)
            ends = (cinst[ci]["src"], cinst[ci]["dst"])
            resolved = []
            for j, (w, s) in enumerate(hops):
                if j == 0 or j == len(hops) - 1:
                    k = ends[0] if j == 0 else ends[1]
                    if k is None and s:
                        errs.append("%s: the %s end is EXTERNAL, which has no "
                                    "wrapper to hold stages" % (where, w))
                    resolved.append((k, s))
                    continue
                if w not in names:
                    errs.append("%s: no wrapper %r" % (where, w))
                    continue
                k = names[w]
                if k in ends or k in [r[0] for r in resolved]:
                    errs.append("%s copy %d: the route passes %s twice, or its own end"
                                % (where, copy, w))
                resolved.append((k, s))
            prev = chosen.get(ci)
            if prev and prev[0] == specific:
                errs.append("%s copy %d: also set by links[%d]"
                            % (where, copy, prev[1]))
            if prev is None or specific:
                chosen[ci] = (specific, no, resolved)
    out = {}
    for i, x in enumerate(cinst):
        out[i] = chosen[i][2] if i in chosen else [(x["src"], 0), (x["dst"], 0)]
    for c in chans:
        if not c["attrs"]["lockstep"]:
            continue
        totals = {sum(s for _, s in out[i]) for i, x in enumerate(cinst)
                  if x["chan"] is c}
        if len(totals) > 1:
            errs.append("%s is lockstep, but its copies' totals differ: %s"
                        % (c["name"][4:], sorted(totals)))
        # The checker bank watches each link where it leaves the source's
        # wrapper; lockstep copies must be level there too, or their checker
        # sees a skew that the receivers never do.
        heads = {out[i][0][1] for i, x in enumerate(cinst) if x["chan"] is c}
        if len(heads) > 1:
            errs.append("%s is lockstep, but its copies' src stages differ: %s"
                        % (c["name"][4:], sorted(heads)))
    # A latency-matched pair (A-58): arrival order must equal send order, so
    # the two links carry the same number of stages, whatever the floorplan.
    tot = {}
    for i, x in enumerate(cinst):
        tot.setdefault(x["chan"]["name"], set()).add(sum(s for _, s in out[i]))
    for c in chans:
        lm = c.get("latency_match")
        if lm and tot.get(c["name"]) != tot.get(lm):
            errs.append("%s is latency-matched with %s, but their totals differ: "
                        "%s against %s" % (c["name"][4:], lm[4:],
                                           sorted(tot.get(c["name"], ())),
                                           sorted(tot.get(lm, ()))))
    # A notice and its partner (OA-23): the lead is counted at the bank's
    # probe, where each leaves its source's wrapper, and promised at the
    # receiver, so the two links carry the same stages segment by segment.
    segs = {}
    for i, x in enumerate(cinst):
        segs.setdefault(x["chan"]["name"], set()).add(tuple(s for _, s in out[i]))
    for c in chans:
        no = c.get("notice_of")
        if no and segs.get(c["name"]) != segs.get(no["channel"]):
            errs.append("%s is a notice of %s, but their stages differ: %s against %s"
                        % (c["name"][4:], no["channel"][4:],
                           sorted(segs.get(c["name"], ())),
                           sorted(segs.get(no["channel"], ()))))
    if errs:
        raise SystemExit("%s: %d problem(s)\n  %s"
                         % (os.path.relpath(p, ROOT), len(errs), "\n  ".join(errs)))
    return out


def hard_reuse(block_types, links_path=None):
    """Block types whose wrappers are built as the minimal set of hard-reuse
    templates (params/links.json "hard_reuse")."""
    p = links_path or path()
    with open(p) as f:
        d = json.load(f)
    r = d.get("hard_reuse", [])
    bad = [t for t in r if t not in block_types] if isinstance(r, list) else [r]
    if bad:
        raise SystemExit("%s: hard_reuse names no block type: %s (types: %s)"
                         % (os.path.relpath(p, ROOT), ", ".join(map(str, bad)),
                            ", ".join(block_types)))
    return set(r)


def rtl_tops(root=ROOT):
    """Block types whose top, ccv_<type>, is RTL written by hand: a module of
    that name anywhere under rtl/ but the generated top (rtl/top/), whose
    stubs and DPI shims are not RTL. An interim top is not one either (OA
    522, OI-249): a ccv_<type> whose ccv_<type>.tp.txt beside it lists a test
    port is not the assembled block yet, so the hosts keep its stub or DPI
    shell, and it counts here only once that list is empty."""
    out = set()
    pat = re.compile(r"^\s*module\s+ccv_([a-z][a-z0-9]*)\b", re.M)
    for d, _, fs in os.walk(os.path.join(root, "rtl")):
        if os.path.relpath(d, root).split(os.sep)[:2] == ["rtl", "top"]:
            continue
        for f in fs:
            if f.endswith(".sv"):
                with open(os.path.join(d, f)) as fh:
                    for t in pat.findall(fh.read()):
                        if not interim_top(d, t):
                            out.add(t)
    return out


def interim_top(d, t):
    """True when rtl/.../ccv_<t>.tp.txt beside its top lists a test port: any
    line not blank and not a # comment."""
    tp = os.path.join(d, "ccv_%s.tp.txt" % t)
    if not os.path.isfile(tp):
        return False
    with open(tp) as fh:
        return any(l.strip() and not l.lstrip().startswith("#") for l in fh)


def no_flop(block_types, ends, links_path=None, root=ROOT):
    """The channel ends built without a boundary flop (params/links.json
    "no_flop"): a set of (block type, channel name without ccv_). Every other
    end's repeater holds one (BOUNDARY 1, rtl/phys/ccv_common_rpt.sv;
    Daniel, 2026-11-05). `ends` maps a block type to the channels it has an
    end of.

    An entry names a block type, or a list of them, and "channels": "all" or
    a list. "all" is refused for a type whose top is RTL: an RTL block that
    replaces a stub takes the wrapper's flops in that same change, never
    inheriting the stub's no-flop (AR's rev 287 (1)); an RTL block's no-flop
    end is named, and check-ngd holds it to 0 NGD at its wrapper."""
    p = links_path or path()
    with open(p) as f:
        d = json.load(f)
    errs, out, seen = [], set(), {}
    rtl = rtl_tops(root)
    for no, e in enumerate(d.get("no_flop", []), 1):
        where = "no_flop[%d]" % no
        unknown = set(e) - {"block", "channels", "except", "why"}
        if unknown:
            errs.append("%s: unknown key(s) %s" % (where, ", ".join(sorted(unknown))))
        if not e.get("why"):
            errs.append("%s: says no why" % where)
        bs = e.get("block")
        bs = [bs] if isinstance(bs, str) else bs
        if not (isinstance(bs, list) and bs):
            errs.append("%s: block must be a block type or a list of them" % where)
            continue
        for b in bs:
            if b not in block_types:
                errs.append("%s: no block type %r" % (where, b))
                continue
            chs = e.get("channels", "all")
            if chs == "all":
                if b in rtl:
                    errs.append("%s: %s's top is RTL, so its ends take the boundary flop; "
                                "name the no-flop channels, which check-ngd holds to 0 NGD "
                                "(AR's rev 287 (1))" % (where, b))
                chs = sorted(ends.get(b, ()))
            elif not (isinstance(chs, list) and chs):
                errs.append("%s: channels must be \"all\" or a list" % where)
                continue
            exc = e.get("except", [])
            if exc and e.get("channels", "all") != "all":
                errs.append("%s: \"except\" goes only with channels \"all\"" % where)
                exc = []
            for c in exc:
                if c not in ends.get(b, ()):
                    errs.append("%s: except: %s has no end of channel %r" % (where, b, c))
            chs = [c for c in chs if c not in exc]
            for c in chs:
                if c not in ends.get(b, ()):
                    errs.append("%s: %s has no end of channel %r" % (where, b, c))
                elif (b, c) in seen:
                    errs.append("%s: %s's end of %s is already no_flop[%d]"
                                % (where, b, c, seen[(b, c)]))
                else:
                    seen[(b, c)] = no
                    out.add((b, c))
    # A DPI block's sending end stays no-flop (AR's rev 309 (1)): its posedge
    # block already is its last register, so a boundary flop there is a
    # second register in series, a repeater stage, which neither rtStages()
    # nor params' derives would count. Such a stage belongs in "links", as
    # route 'src:1'. An RTL top's sending end may leave no_flop: there the
    # flop is the block's own last register, moved into its wrapper.
    _, sd = schema_ends(root)
    for b in block_types:
        if b in rtl:
            continue
        off = sorted(c for c in ends.get(b, ())
                     if sd.get(c, (None,))[0] == b and (b, c) not in out)
        if off:
            errs.append("%s is a DPI block, so its sending end of %s stays no_flop: its "
                        "posedge block is already its last register, and a flop there "
                        "would be a second in series, a link stage no derive counts; add "
                        "it to \"links\" as route 'src:1' (AR's rev 309 (1))"
                        % (b, ", ".join(off)))
    if errs:
        raise SystemExit("%s: %d problem(s)\n  %s"
                         % (os.path.relpath(p, ROOT), len(errs), "\n  ".join(errs)))
    return out


def no_flop_port_budget(block_types, ends, links_path=None, root=ROOT):
    """The zero-cycle receiving ends of the SECOND kind (params/links.json
    "no_flop_port_budget"; AR's rev 326, on RA's rev 95 and DA 114/115): a
    set of (block type, channel name without ccv_). A first-kind no-flop end
    is zero-cycle because the block's own register takes it at 0 NGD, which
    check-ngd holds straight into a flop; a second-kind end is zero-cycle for
    performance, its block putting logic before its first register, and
    check-ngd holds that logic to the block's input budget for the port (its
    ngd.json, 12 NGD by default) instead.

    An entry is {"end": "<channel>@<block type>", "why": ...} at a receiving
    end, or {"end": ..., "port": "credit", "why": ...} at a sending end (AR
    442 (1)): see port_budget_entries for what each holds and what is
    refused. This returns the receiving ends; no_flop_credit_budget the
    sending ends whose credit input is budgeted."""
    return port_budget_entries(block_types, ends, links_path, root)[0]


def no_flop_credit_budget(block_types, ends, links_path=None, root=ROOT):
    """The no-flop SENDING ends whose credit input alone is held to the
    block's input budget for it (params/links.json "no_flop_port_budget",
    an entry with "port": "credit"; AR 442 (1), first rcu_pca_mig@rcu at
    10 NGD): a set of (block type, channel name without ccv_)."""
    return port_budget_entries(block_types, ends, links_path, root)[1]


def port_budget_entries(block_types, ends, links_path=None, root=ROOT):
    """params/links.json "no_flop_port_budget", validated: (receiving ends,
    sending ends by their credit input), each a set of (block type, channel
    name without ccv_).

    At a receiving end an entry holds each slot's valid and payload to the
    block's input budget for the port, and names no port. At a sending end
    (AR 442 (1)) it holds the credit input alone, and says so with "port":
    "credit"; the end's valid, payload and lead stay at 0 NGD, so an entry
    there naming any of them, or none, is refused, and so is one on a
    channel with no credit (fixed_latency).

    One exception (AR 630, on RA 286): the sending end of a second-kind
    link, one whose receiving end is listed here, may carry its valid and
    payload from its flops to the port within a budget, an entry with
    "port": "out" and "budget": <NGD>. Its sender plus its receiver, the
    receiving block's input budget for the channel's ports (its ngd.json,
    12 NGD by default), is at most 24, the two default sides of an ordinary
    crossing. An "out" entry anywhere else is refused, and so is one with
    no budget or a pair over 24.

    Refused at either end: an end of no block the channel joins; an end that
    takes the boundary flop (not no_flop), whose logic is the block's own
    behind that flop, or whose credit comes off that flop at 0; and an end
    whose link takes a repeater stage, since the port budget assumes the
    other end's flop drives it across an abutted crossing (link_n 0)."""
    p = links_path or path()
    with open(p) as f:
        d = json.load(f)
    with open(os.path.join(root, "schema", "interfaces.json")) as f:
        sch = {c["name"][4:]: c for c in json.load(f)["channels"]}
    _, sd = schema_ends(root)
    nf = no_flop(block_types, ends, links_path, root)
    staged = {e.get("channel") for e in d.get("links", [])
              if any(int(m.group(2)) for m in (HOP.match(h) for h in
                                                str(e.get("route", "")).split(">")) if m)}
    errs, out, cred, send = [], set(), set(), {}
    pending = []
    for no, e in enumerate(d.get("no_flop_port_budget", []), 1):
        where = "no_flop_port_budget[%d]" % no
        if not isinstance(e, dict):
            errs.append("%s: an entry is {\"end\": \"<channel>@<block>\", \"why\": ...}" % where)
            continue
        unknown = set(e) - {"end", "port", "budget", "why"}
        if unknown:
            errs.append("%s: unknown key(s) %s" % (where, ", ".join(sorted(unknown))))
        if not e.get("why"):
            errs.append("%s: says no why" % where)
        ch, _, b = str(e.get("end", "")).partition("@")
        where = "%s (%s)" % (where, e.get("end"))
        if ch not in sd or not b:
            errs.append("%s: an end is '<channel>@<block type>', channel without ccv_" % where)
            continue
        port = e.get("port")
        sending = sd[ch][0] == b and sd[ch][1] != b
        if sending and port is None:
            errs.append("%s: %s is not %s's destination (%s is): a port budget holds a "
                        "receiving end; a sending end stays at 0 NGD but for its credit "
                        "input, an entry with \"port\": \"credit\" (AR 442 (1))"
                        % (where, b, ch, sd[ch][1]))
            continue
        if "budget" in e and port != "out":
            errs.append("%s: a budget is an \"out\" entry's, at the sending end of a "
                        "second-kind link (AR 630)" % where)
            continue
        if sending and port == "out":
            bud = e.get("budget")
            if isinstance(bud, bool) or not isinstance(bud, (int, float)) or bud < 0:
                errs.append("%s: an \"out\" entry holds the sending end's valid and payload "
                            "to \"budget\": <NGD>, a number at least 0 (AR 630)" % where)
                continue
            pending.append((where, b, ch, float(bud)))
        elif sending:
            c = sch[ch]
            leads = set(c.get("lead_fields") or [])
            if port != "credit":
                kind = ("its valid" if port == "valid" else
                        "its lead" if port == "lead" or port in leads else
                        "payload field %s" % port if port in c.get("payload_fields", [])
                        else "%r, no port of ccv_%s" % (port, ch))
                errs.append("%s: budgets %s at a sending end, whose valid, payload and lead "
                            "stay at 0 NGD: an entry there holds the credit input alone, "
                            "\"port\": \"credit\" (AR 442 (1))" % (where, kind))
                continue
            if c.get("slot_attrs", {}).get("fixed_latency"):
                errs.append("%s: ccv_%s is fixed_latency: its sending end has no credit "
                            "input to budget" % (where, ch))
                continue
        elif sd[ch][1] != b:
            errs.append("%s: %s is not %s's destination (%s is): a port budget holds a "
                        "receiving end; a sending end stays at 0 NGD" % (where, b, ch, sd[ch][1]))
            continue
        elif port is not None:
            errs.append("%s: names port %r at a receiving end, whose entry holds every "
                        "slot's valid and payload and names no port" % (where, port))
            continue
        if (b, ch) not in nf:
            errs.append("%s: a flopped end (not no_flop): the wrapper's boundary flop takes "
                        "it, and the block's logic behind it is its own (AR's rev 326)" % where)
            continue
        if ch in staged:
            errs.append("%s: its link takes a repeater stage; a zero-cycle end held to its "
                        "port budget takes none (link_n 0)" % where)
            continue
        if sending and port == "out":
            if (b, ch) in send:
                errs.append("%s: listed twice" % where)
            send[(b, ch)] = float(e["budget"])
            continue
        dest = cred if sending else out
        if (b, ch) in dest:
            errs.append("%s: listed twice" % where)
        dest.add((b, ch))
    for where, b, ch, bud in pending:
        rx = sd[ch][1]
        if (rx, ch) not in out:
            errs.append("%s: budgets its valid and payload at a sending end whose link is "
                        "no second-kind link (%s's receiving end of ccv_%s has no entry): "
                        "every other sending end stays at 0 NGD but for its credit input "
                        "(AR 630)" % (where, rx, ch))
            continue
        rxb = receive_budget(rx, ch, root)
        if bud + rxb > SECOND_KIND_SUM:
            errs.append("%s: sender %g plus receiver %g NGD is over %d, the two default "
                        "sides of an ordinary crossing (AR 630)"
                        % (where, bud, rxb, SECOND_KIND_SUM))
    if errs:
        raise SystemExit("%s: %d problem(s)\n  %s"
                         % (os.path.relpath(p, ROOT), len(errs), "\n  ".join(errs)))
    return out, cred, send


# AR 630: a second-kind link's sender plus receiver budget, and the input
# budget a port takes when its block's ngd.json names none. A port's
# "arrival" in an ngd.json is the depth its input already has when it lands,
# so its own input budget is FLOP_TO_FLOP less that (IN-189 (2)).
SECOND_KIND_SUM = 24
PORT_SIDE = 12.0
FLOP_TO_FLOP = 25.0


def receive_budget(block, ch, root=ROOT):
    """Block type `block`'s input budget for ccv_<ch>'s ports: the largest
    FLOP_TO_FLOP - "arrival" its ngd.json gives a port of the channel (named
    <ch>_...), else PORT_SIDE, the default side. The ngd.json is
    rtl/<block>/budget/ccv_<block>.ngd.json since the budget split
    (fea4ba0e7; IN-189 (1)), else rtl/<block>/ccv_<block>.ngd.json, where it
    was before."""
    name = "ccv_%s.ngd.json" % block
    best = None
    for f in (os.path.join(root, "rtl", block, "budget", name),
              os.path.join(root, "rtl", block, name)):
        if not os.path.exists(f):
            continue
        with open(f) as fh:
            ports = json.load(fh).get("ports", {})
        for port, v in ports.items():
            if port.startswith(ch + "_") and isinstance(v, dict) and "arrival" in v:
                b = FLOP_TO_FLOP - float(v["arrival"])
                best = b if best is None else max(best, b)
        break
    return PORT_SIDE if best is None else best


def no_flop_send_budget(block_types, ends, links_path=None, root=ROOT):
    """The no-flop SENDING ends of a second-kind link whose valid and
    payload are held to a budget from the block's flops to the port
    (params/links.json "no_flop_port_budget", "port": "out"; AR 630, first
    lane_rcu_res@lane at 4 NGD): {(block type, channel without ccv_):
    budget in NGD}."""
    return port_budget_entries(block_types, ends, links_path, root)[2]


def credit_on_receipt(block_types, ends, links_path=None, root=ROOT):
    """The destination ends whose credit is returned on receipt (params/
    links.json "credit_on_receipt"; AR's rev 322, RA-41): a set of (block
    type, channel name without ccv_). At such an end the wrapper's boundary
    stage loads its credit flop from its own valid flop (rtl/phys/
    ccv_common_rpt.sv CREDIT_ON_RECEIPT), and the block has no credit port
    on it (tools/gen-top.py).

    An entry is {"end": "<channel>@<block type>", "why": ...}. Refused: an
    end that is not the channel's destination; a zero-cycle end (no_flop),
    which has no boundary flop to load the credit from; and any end whose
    channel's schema entry does not carry the receiving block's promise,
    "credit_on_receipt" in schema/interfaces.json -- it takes every message
    the cycle it is presented from the boundary flop, kill, flush and reset
    included, with no skid of its own (AR's rev 322 (a), (c)). A new end is
    listed by its block's architect's row showing that promise holds, and
    the schema text that states it."""
    p = links_path or path()
    with open(p) as f:
        d = json.load(f)
    with open(os.path.join(root, "schema", "interfaces.json")) as f:
        promise = {c["name"][4:]: c.get("credit_on_receipt")
                   for c in json.load(f)["channels"]}
    _, sd = schema_ends(root)
    nf = no_flop(block_types, ends, links_path, root)
    errs, out = [], set()
    for no, e in enumerate(d.get("credit_on_receipt", []), 1):
        where = "credit_on_receipt[%d]" % no
        if not isinstance(e, dict):
            errs.append("%s: an entry is {\"end\": \"<channel>@<block>\", \"why\": ...}" % where)
            continue
        unknown = set(e) - {"end", "why"}
        if unknown:
            errs.append("%s: unknown key(s) %s" % (where, ", ".join(sorted(unknown))))
        if not e.get("why"):
            errs.append("%s: says no why" % where)
        ch, _, b = str(e.get("end", "")).partition("@")
        where = "%s (%s)" % (where, e.get("end"))
        if ch not in sd or not b:
            errs.append("%s: an end is '<channel>@<block type>', channel without ccv_" % where)
            continue
        if sd[ch][1] != b:
            errs.append("%s: %s is not %s's destination (%s is): credit on receipt is a "
                        "receiving end's" % (where, b, ch, sd[ch][1]))
            continue
        if (b, ch) in nf:
            errs.append("%s: a zero-cycle end (no_flop): it has no boundary flop to load "
                        "the credit from (AR's rev 322)" % where)
            continue
        if not (isinstance(promise.get(ch), str) and promise[ch].strip()):
            errs.append("%s: not listed: ccv_%s carries no credit_on_receipt contract in "
                        "schema/interfaces.json, the receiving block's promise to take every "
                        "message the cycle it is presented (AR's rev 322 (a), (c))" % (where, ch))
            continue
        if (b, ch) in out:
            errs.append("%s: listed twice" % where)
        out.add((b, ch))
    if errs:
        raise SystemExit("%s: %d problem(s)\n  %s"
                         % (os.path.relpath(p, ROOT), len(errs), "\n  ".join(errs)))
    return out


FORMS = ("COMB", "REG", "REG_LATE")


def credit_form(block_types, ends, links_path=None, root=ROOT):
    """Each credited channel's sending form (params/links.json
    "credit_form"; AR 428, RA-160/162, TI-597): channel (without ccv_) ->
    (form, late), where form is "COMB", "REG" or "REG_LATE", the end's
    entry's, else "REG_LATE" (AR's default), and late is 1 where the form
    adds its credit to the channel's depth: REG_LATE at the sending end of a
    credited channel (not fixed_latency) whose block's top is RTL. A DPI
    block's sending end is the skeleton's Sender (sim/skel/channel.h), the
    COMB form where declared (RI-104), else REG, at its own register, so
    its depth stays 4 + 2(N + bnd_rx)
    until its RTL top replaces it; a fixed-latency channel's sender never
    waits on a credit. The generator, the checkers' DEPTH and the
    skeleton's depth all read this one entry.

    An entry is {"end": "<channel>@<block type>", "form": ..., "why": ...}.
    Refused: an end that is not the channel's source, a form not in FORMS,
    a fixed-latency channel, an end listed twice, and REG at a flopped
    sending end (not no_flop): there the counter's register sits behind the
    wrapper's boundary flop, two in series, and full rate needs
    4 + 2N + 1, which REG does not add (tools/check-formal.sh, credit ends
    reg: proved at 4 + 2N + 1, refuted at 4 + 2N); declare REG_LATE or
    COMB there."""
    p = links_path or path()
    with open(p) as f:
        d = json.load(f)
    with open(os.path.join(root, "schema", "interfaces.json")) as f:
        sch = {c["name"][4:]: c for c in json.load(f)["channels"]}
    _, sd = schema_ends(root)
    nf = no_flop(block_types, ends, links_path, root)
    rtl = rtl_tops(root)
    errs, decl = [], {}
    for no, e in enumerate(d.get("credit_form", []), 1):
        where = "credit_form[%d]" % no
        if not isinstance(e, dict):
            errs.append("%s: an entry is {\"end\": \"<channel>@<block>\", \"form\": ..., "
                        "\"why\": ...}" % where)
            continue
        unknown = set(e) - {"end", "form", "why"}
        if unknown:
            errs.append("%s: unknown key(s) %s" % (where, ", ".join(sorted(unknown))))
        if not e.get("why"):
            errs.append("%s: says no why" % where)
        ch, _, b = str(e.get("end", "")).partition("@")
        where = "%s (%s)" % (where, e.get("end"))
        if ch not in sd or not b:
            errs.append("%s: an end is '<channel>@<block type>', channel without ccv_" % where)
            continue
        if sd[ch][0] != b:
            errs.append("%s: %s is not %s's source (%s is): a form is a sending end's"
                        % (where, b, ch, sd[ch][0]))
            continue
        form = e.get("form")
        if form not in FORMS:
            errs.append("%s: form %r is not one of %s" % (where, form, ", ".join(FORMS)))
            continue
        if sch[ch].get("slot_attrs", {}).get("fixed_latency"):
            errs.append("%s: ccv_%s is fixed_latency: its sender never waits on a credit"
                        % (where, ch))
            continue
        if form == "REG" and (b, ch) not in nf:
            errs.append("%s: REG at a flopped sending end needs 4 + 2N + 1 (the counter "
                        "behind the boundary flop; tools/check-formal.sh), which REG does "
                        "not add: declare REG_LATE or COMB" % where)
            continue
        if ch in decl:
            errs.append("%s: listed twice" % where)
        decl[ch] = form
    if errs:
        raise SystemExit("%s: %d problem(s)\n  %s"
                         % (os.path.relpath(p, ROOT), len(errs), "\n  ".join(errs)))
    out = {}
    for ch, (src, _) in sd.items():
        form = decl.get(ch, "REG_LATE")
        credited = not sch[ch].get("slot_attrs", {}).get("fixed_latency")
        late = int(form == "REG_LATE" and credited and src in rtl)
        out[ch] = (form, late)
    return out


def schema_ends(root=ROOT):
    """Block type -> the channels (without ccv_) it has an end of, and
    channel -> (src type, dst type), from schema/interfaces.json."""
    with open(os.path.join(root, "schema", "interfaces.json")) as f:
        chans = json.load(f)["channels"]
    ends, sd = {}, {}
    for c in chans:
        sd[c["name"][4:]] = (c["src"], c["dst"])
        for t in (c["src"], c["dst"]):
            if t != "EXTERNAL":
                ends.setdefault(t, set()).add(c["name"][4:])
    return ends, sd


def bnd_rx(links_path=None, root=ROOT):
    """Channel (without ccv_) -> 1 when its receiving end holds the boundary
    flop, else 0 (AR's revs 300 and 301): the term a crossing adds to
    CCV_LAT_HOP + link_n, in params' derives and both hosts alike. A
    flopped SENDING end adds nothing forward: it replaces the sender's own
    output register (AR's rev 285)."""
    ends, sd = schema_ends(root)
    nf = no_flop(sorted(ends), ends, links_path, root)
    return {ch: int(d != "EXTERNAL" and (d, ch) not in nf)
            for ch, (s, d) in sd.items()}


def total(hops):
    return sum(s for _, s in hops)
