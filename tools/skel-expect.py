#!/usr/bin/env python3
"""Expected skeleton counts, derived from the schema by code that shares
nothing with tools/gen-skel.py.

tools/check-skel.sh evals the output. Kept separate from the generator on
purpose: a count checked against the code that produced it checks nothing.
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
d = json.load(open(os.path.join(ROOT, "schema", "interfaces.json")))
b = json.load(open(os.path.join(ROOT, "params", "blocks.json")))
ni = {x["name"]: x["instances"] for x in b["blocks"]}
ni["EXTERNAL"] = 1


def copies(c):
    return max(ni[c["src"]], ni[c["dst"]])


def attr(c, a, default):
    return c.get("slot_attrs", {}).get(a, default)


# Ordered = any ordering KEY other than none, on a channel with slots to order:
# slot_group ordering over groups of one slot has nothing to reorder.
ordered = " ".join(sorted(c["name"] for c in d["channels"]
                          if c["rate"] > 1 and attr(c, "ordering", "none") != "none" and
                          not (attr(c, "ordering", "none") == "slot_group" and
                               attr(c, "binding_group", 1) == 1)))
print("X_FIXED=%d" % sum(c["rate"] * copies(c) for c in d["channels"]
                         if attr(c, "fixed_latency", False)))
# Slots whose receiver promises never to stall (schema no_stall; WA-40).
print("X_NOSTALL=%d" % sum(c["rate"] * copies(c) for c in d["channels"]
                           if c.get("no_stall")))
# Level slots (schema level; WI-128, TI-962 (b)): no credit, no stall.
print("X_LEVEL=%d" % sum(c["rate"] * copies(c) for c in d["channels"]
                         if c.get("level")))
print("X_BINDING=%d X_OUTSTANDING=%d" % (
    sum(copies(c) for c in d["channels"] if attr(c, "binding_key", None)),
    sum(1 for c in d["channels"] if "outstanding" in c)))
# One notice checker a slot of every notice channel's copies (OA-23).
print("X_NOTICE=%d" % sum(c["rate"] * copies(c) for c in d["channels"] if "notice_of" in c))
print("X_TYPES=%d X_INSTS=%d X_SLOTS=%d X_MULTI=%d X_LOCKSTEP=%d X_ORDERED='%s'" % (
    len(d["channels"]),
    sum(copies(c) for c in d["channels"]),
    sum(c["rate"] * copies(c) for c in d["channels"]),
    sum(copies(c) for c in d["channels"] if c["rate"] > 1),
    sum(1 for c in d["channels"] if attr(c, "lockstep", False)),
    ordered))
