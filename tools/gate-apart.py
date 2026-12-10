#!/usr/bin/env python3
"""Gate sections that never run side by side (SW-7; Daniel's direction for
sweeps: serialize the jobs with a history of memory or disk trouble).

tools/heavy-units.json's "sections" lists them (today check-cg and
check-ngd, which one memory-cgroup OOM took together in SWEEP-3's gate).
Under CCV_HEAVY_SERIAL, on by default as for heavy units, tools/verify.sh
starts a listed section only while no other listed one runs; every other
section keeps CCV_JOBS. Each job's start and end go to build/verify/spans,
and this check, run after the pool, fails the gate if two listed sections'
spans overlap: the claim is held by what ran, not by the scheduler's word.

  gate-apart.py sections         the listed sections, one line (empty when
                                 CCV_HEAVY_SERIAL=0)
  gate-apart.py check <spans>    exit 1 if two listed sections overlapped
  gate-apart.py --selftest       fixtures, the overlap control among them
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
HEAVY = os.path.join(HERE, "heavy-units.json")


def listed(path=HEAVY):
    if os.environ.get("CCV_HEAVY_SERIAL", "1") == "0":
        return []
    with open(path) as f:
        secs = json.load(f).get("sections", [])
    if not isinstance(secs, list) or not all(isinstance(s, str) and s for s in secs):
        raise SystemExit("gate-apart: heavy-units.json's sections must be a list of names")
    return secs


def read_spans(text):
    """Lines 'job start end' (seconds, any real); a later line for a job wins."""
    spans = {}
    for n, line in enumerate(text.splitlines(), 1):
        f = line.split()
        if not f:
            continue
        if len(f) != 3:
            raise ValueError("spans line %d: want 'job start end', got %r" % (n, line))
        s, e = float(f[1]), float(f[2])
        if e < s:
            raise ValueError("spans line %d: %s ends before it starts" % (n, f[0]))
        spans[f[0]] = (s, e)
    return spans


def overlaps(spans, secs):
    """Every pair of listed sections whose spans share an instant."""
    got = [j for j in secs if j in spans]
    bad = []
    for i, a in enumerate(got):
        for b in got[i + 1:]:
            (sa, ea), (sb, eb) = spans[a], spans[b]
            if sa < eb and sb < ea:
                bad.append((a, b, max(sa, sb), min(ea, eb)))
    return bad


def check(path, secs):
    # No spans at all: every section was carried over or scoped out.
    spans = {}
    if os.path.exists(path):
        with open(path) as f:
            spans = read_spans(f.read())
    bad = overlaps(spans, secs)
    ran = [j for j in secs if j in spans]
    if bad:
        for a, b, s, e in bad:
            print("  %s and %s ran side by side for %.0f s (tools/heavy-units.json's sections; SW-7)"
                  % (a, b, e - s))
        return 1
    print("  heavy sections apart (%s): PASS (%s ran, never side by side)"
          % (" ".join(secs) or "none", " ".join(ran) or "none of them"))
    return 0


def selftest():
    fails = []

    def expect(cond, what):
        if not cond:
            fails.append(what)

    secs = ["cg", "ngd"]
    apart = read_spans("cg 0 10\nngd 10 20\nkernel 0 20\n")
    expect(overlaps(apart, secs) == [], "back to back (one ends as the other starts) read as overlap")
    # The control: the two side by side must fail.
    side = read_spans("cg 0 10\nngd 5 20\n")
    expect(len(overlaps(side, secs)) == 1, "cg and ngd side by side not caught")
    inside = read_spans("ngd 0 30\ncg 10 20\n")
    expect(len(overlaps(inside, secs)) == 1, "one inside the other not caught")
    light = read_spans("cg 0 10\nkernel 5 20\nngd 20 30\n")
    expect(overlaps(light, secs) == [], "a light section beside a heavy one read as overlap")
    expect(overlaps(read_spans("cg 0 10\n"), secs) == [], "one listed section alone (the other carried or scoped out) failed")
    three = read_spans("a 0 10\nb 5 15\nc 12 20\n")
    expect(len(overlaps(three, ["a", "b", "c"])) == 2, "three listed sections: not each pair checked")
    for bad_text in ("cg 0\n", "cg 10 5\n"):
        try:
            read_spans(bad_text)
            fails.append("malformed spans %r accepted" % bad_text)
        except ValueError:
            pass
    # The list itself: present, and empty with CCV_HEAVY_SERIAL=0.
    saved = os.environ.get("CCV_HEAVY_SERIAL")
    try:
        os.environ["CCV_HEAVY_SERIAL"] = "1"
        expect({"cg", "ngd"} <= set(listed()), "heavy-units.json does not list cg and ngd as sections")
        os.environ["CCV_HEAVY_SERIAL"] = "0"
        expect(listed() == [], "CCV_HEAVY_SERIAL=0 still keeps sections apart")
    finally:
        if saved is None:
            os.environ.pop("CCV_HEAVY_SERIAL", None)
        else:
            os.environ["CCV_HEAVY_SERIAL"] = saved
    for f in fails:
        print("  FAIL " + f)
    print("  gate-apart selftest: %s" % ("FAIL" if fails else "PASS (side by side caught)"))
    return 1 if fails else 0


def main(argv):
    if argv[1:] == ["--selftest"]:
        return selftest()
    if argv[1:] == ["sections"]:
        print(" ".join(listed()))
        return 0
    if len(argv) == 3 and argv[1] == "check":
        return check(argv[2], listed())
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
