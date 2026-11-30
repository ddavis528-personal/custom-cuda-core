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
    past its port's tag, and all agree;
  - "ahead" == "lag" + "offset".
Usage: check-xloop-lag.py <ccv_ooe.sv> <ccv_ooe.feedback.json> [--control]
--control adds one to the first declaration's offset, which must fail.
"""
import json, re, sys

def main():
    sv, fb = sys.argv[1], sys.argv[2]
    control = "--control" in sys.argv[3:]
    text = re.sub(r"//[^\n]*", "", open(sv).read())
    decl = json.load(open(fb))["reads"]
    if control:
        k = sorted(decl)[0]
        decl[k] = dict(decl[k], offset=decl[k]["offset"] + 1)
    tag = re.compile(r"_cq(\d\d)h$")
    offs = {}
    for m in re.finditer(r"^\s*\w+\s*(?:#\s*\((?:[^()]|\([^()]*\))*\))?\s*(u_\w+)\s*\((.*?)\n\s*\);",
                         text, re.M | re.S):
        inst, body = m.group(1), m.group(2)
        seen = set()
        for p, n in re.findall(r"\.(\w+)\(\s*(\w+)\s*\)", body):
            # An output's net is named for its instance (<inst>_<base>_cqNNh).
            if not n.startswith(inst[2:] + "_"):
                continue
            tp, tn = tag.search(p), tag.search(n)
            if tp and tn:
                seen.add(int(tn.group(1)) - int(tp.group(1)))
        if seen:
            offs[inst] = seen
    bad = []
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
    for b in bad:
        print("check-xloop-lag:", b)
    print("check-xloop-lag: %d declaration(s), %d finding(s)" % (len(decl), len(bad)))
    return 1 if bad else 0

sys.exit(main())
