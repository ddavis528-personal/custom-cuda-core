#!/usr/bin/env python3
"""ccv_ooe's cross-module loop declarations, their lag (OA 524).

OA signs each read's lag: the stages its writer's net lies past the
reader's input in the reader's own frame. The lint checks "ahead", the
stages in the parent's frame (the net's tag less the input's own). The two
differ by the reader's offset, the stages ccv_ooe adds to every tag of that
child (the file's header names the form: net tag = child tag + offset).
This holds, for each declaration:
  - "offset" is the reader's offset as ccv_ooe's own text shows it: every
    tagged output of that instance lies on a net exactly that many stages
    past its port's tag, and all agree, but for the outputs LATE_OUT names
    (combinational from an input ccv_ooe feeds a stage on, CCV-L23's own
    timing): each of those lies exactly one stage further;
  - "ahead" == "lag" + "offset";
  - with several writers (OA-630, OI-344: "from" a list, most significant
    first), the reader's input is connected to the concatenation of the
    writers' nets in that order, and each writer's net lies at its port's
    tag plus that writer's own offset, which puts it "lag" stages past the
    reader's input in the reader's frame: no writer dropped, none swapped,
    none a stage off.
Usage: check-xloop-lag.py <ccv_ooe.sv> <ccv_ooe.feedback.json> [--control]
--control adds one to the first declaration's offset, which must fail.
check-xloop-lag.py --selftest: a several-writer fixture passes, and its
three controls (a writer dropped, two swapped, one a stage off) each fail.
"""
import json, re, sys

TAG = re.compile(r"_cq(\d\d)h$")
INST = re.compile(r"^\s*\w+\s*(?:#\s*\((?:[^()]|\([^()]*\))*\))?\s*(u_\w+)\s*\((.*?)\n\s*\);",
                  re.M | re.S)


# Outputs combinational from an input the parent feeds one stage on (decq's
# enq_v/enq_slot): CCV-L23 tags their nets a stage past the instance's
# registered outputs, so they are held at offset + 1, not to the offset
# (OI-397, OA 674: the fill slice's copies of decq's next state).
LATE_OUT = {"u_decq": {"fo_nx_cq02h", "fpb_nx_cq02h"}}


def check(text, decl):
    """The findings for the declarations `decl` over ccv_ooe's text."""
    text = re.sub(r"//[^\n]*", "", text)
    offs, conns, lates = {}, {}, {}
    for m in INST.finditer(text):
        inst, body = m.group(1), m.group(2)
        conns[inst] = body
        seen, late = set(), {}
        for p, n in re.findall(r"\.(\w+)\(\s*(\w+)\s*\)", body):
            # An output's net is named for its instance (<inst>_<base>_cqNNh).
            if not n.startswith(inst[2:] + "_"):
                continue
            tp, tn = TAG.search(p), TAG.search(n)
            if tp and tn:
                d = int(tn.group(1)) - int(tp.group(1))
                if p in LATE_OUT.get(inst, ()):
                    late[p] = d
                else:
                    seen.add(d)
        if seen:
            offs[inst] = seen
            if len(seen) == 1:
                o = next(iter(seen))
                lates[inst] = ["%s.%s: a late output at %d stages, not offset %d + 1"
                               % (inst, p, d, o) for p, d in sorted(late.items()) if d != o + 1]
    bad = [b for i in sorted(lates) for b in lates[i]]
    for k, d in sorted(decl.items()):
        r = k.split(".", 1)[0]
        o = offs.get(r)
        if not o or len(o) != 1:
            bad.append("%s: %s's offset in ccv_ooe is %s, not one value" % (k, r, sorted(o or [])))
            continue
        o = next(iter(o))
        for key in ("ahead", "lag", "offset"):
            if not isinstance(d.get(key), int):
                bad.append("%s: no integer %r" % (k, key))
        if bad and bad[-1].startswith(k + ":"):
            continue
        if d["offset"] != o:
            bad.append("%s: offset %d, but ccv_ooe puts %s %d stages on" % (k, d["offset"], r, o))
        if d["ahead"] != d["lag"] + d["offset"]:
            bad.append("%s: ahead %d is not lag %d + offset %d" % (k, d["ahead"], d["lag"], d["offset"]))
        if isinstance(d.get("from"), list):
            bad += writers(k, d, o, offs, conns)
    return bad


def writers(k, d, o, offs, conns):
    """A several-writer declaration (OA-630): each writer's own offset holds
    its net at the entry's lag, and the writers are the input's
    concatenation, in order."""
    bad = []
    r, rp = k.split(".", 1)
    ti = TAG.search(rp)
    m = re.search(r"\.%s\(\s*\{([^{}]*)\}\s*\)" % re.escape(rp), conns.get(r, ""))
    if not ti or not m:
        return ["%s: %s.%s is not connected to a concatenation" % (k, r, rp)]
    parts = [x.strip() for x in m.group(1).split(",")]
    nets = []
    for w in d["from"]:
        wi, _, wp = str(w).partition(".")
        n = re.search(r"\.%s\(\s*(\w+)\s*\)" % re.escape(wp), conns.get(wi, "")) if wp else None
        tw = TAG.search(wp)
        ow = offs.get(wi)
        if not n or not tw:
            bad.append("%s: writer %s is no tagged output of an instance in ccv_ooe" % (k, w))
            continue
        nets.append(n.group(1))
        if not ow or len(ow) != 1:
            bad.append("%s: writer %s's offset in ccv_ooe is %s, not one value" % (k, wi, sorted(ow or [])))
            continue
        ow = next(iter(ow))
        tn = TAG.search(n.group(1))
        if not tn or int(tn.group(1)) != int(tw.group(1)) + ow:
            bad.append("%s: writer %s's net %s is not at its port's tag plus its offset %d"
                       % (k, w, n.group(1), ow))
            continue
        lag = int(tw.group(1)) + ow - int(ti.group(1)) - o
        if lag != d["lag"]:
            bad.append("%s: writer %s (offset %d) lies %d stage(s) past the input in %s's frame, "
                       "not lag %d" % (k, w, ow, lag, r, d["lag"]))
    if not bad and nets != parts:
        bad.append("%s: the writers' nets {%s} are not %s.%s's concatenation {%s}, most "
                   "significant first" % (k, ", ".join(nets), r, rp, ", ".join(parts)))
    return bad


# The selftest's ccv_ooe: u_rd (offset 2) reads three writers (offset 1) at
# its stage 02, each net at 07: lag 7 - 2 - 2 = 3, ahead 5.
FIXTURE = """
  ooe_rd u_rd (
    .x_cq02h({w2_x_cq07h, w1_x_cq07h, w0_x_cq07h}),
    .ms_cq03h(rd_ms_cq05h)
  );
  ooe_wr u_w2 (
    .x_cq06h(w2_x_cq07h)
  );
  ooe_wr u_w1 (
    .x_cq06h(w1_x_cq07h)
  );
  ooe_wr u_w0 (
    .x_cq06h(w0_x_cq07h)
  );
"""
FIXTURE_DECL = {"u_rd.x_cq02h": {"from": ["u_w2.x_cq06h", "u_w1.x_cq06h", "u_w0.x_cq06h"],
                                 "ahead": 5, "lag": 3, "offset": 2}}


def selftest():
    fails = []
    if check(FIXTURE, FIXTURE_DECL):
        fails.append("the several-writer fixture: %s" % check(FIXTURE, FIXTURE_DECL))
    def mut(frm=None, text=FIXTURE):
        d = json.loads(json.dumps(FIXTURE_DECL))
        if frm:
            d["u_rd.x_cq02h"]["from"] = frm
        return check(text, d)
    controls = {
        "a writer dropped": mut(["u_w2.x_cq06h", "u_w0.x_cq06h"]),
        "two writers swapped": mut(["u_w1.x_cq06h", "u_w2.x_cq06h", "u_w0.x_cq06h"]),
        # u_w0's own offset one more: its net a stage later, off the lag.
        "a writer's lag off by one": mut(text=FIXTURE.replace("w0_x_cq07h", "w0_x_cq08h")),
    }
    for name, found in controls.items():
        if not found:
            fails.append("control %s passed" % name)
    for f in fails:
        print("check-xloop-lag selftest:", f)
    print("check-xloop-lag selftest: a several-writer fixture, %d control(s), %d failure(s)"
          % (len(controls), len(fails)))
    return 1 if fails else 0


def main():
    if sys.argv[1:] == ["--selftest"]:
        return selftest()
    sv, fb = sys.argv[1], sys.argv[2]
    control = "--control" in sys.argv[3:]
    decl = json.load(open(fb))["reads"]
    if control:
        k = sorted(decl)[0]
        decl[k] = dict(decl[k], offset=decl[k]["offset"] + 1)
    bad = check(open(sv).read(), decl)
    for b in bad:
        print("check-xloop-lag:", b)
    print("check-xloop-lag: %d declaration(s), %d finding(s)" % (len(decl), len(bad)))
    return 1 if bad else 0

sys.exit(main())
