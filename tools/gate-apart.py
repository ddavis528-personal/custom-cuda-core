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

Its "off_heavy" sections (MI-199, IN-57) never run beside a heavy unit of
check-cg or check-ngd: each holds the heavy-unit lock shared for its whole
run (hold, below), and the check fails the gate if one's span met a heavy
unit's exclusive hold, which check-cg's as_unit writes to $CCV_HEAVY_SPANS.

  gate-apart.py sections         the listed sections, one line (empty when
                                 CCV_HEAVY_SERIAL=0)
  gate-apart.py off-heavy        the off_heavy sections, one line (the same)
  gate-apart.py hold <pid> <lock> <spans> <name>
                                 take <lock> shared through its turnstile,
                                 print "held", keep it while <pid> lives, then
                                 add "off:<name> start end" to <spans>
  gate-apart.py check <spans> [<heavy-spans>]
                                 exit 1 if two listed sections overlapped, or
                                 an off_heavy section met a heavy unit
  gate-apart.py --selftest       fixtures, the overlap controls among them,
                                 and the hold against a real lock
"""
import fcntl
import json
import os
import subprocess
import sys
import tempfile
import time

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


def off_heavy(path=HEAVY):
    if os.environ.get("CCV_HEAVY_SERIAL", "1") == "0":
        return []
    with open(path) as f:
        d = json.load(f)
    secs = d.get("off_heavy", [])
    if not isinstance(secs, list) or not all(isinstance(s, str) and s for s in secs):
        raise SystemExit("gate-apart: heavy-units.json's off_heavy must be a list of names")
    both = set(secs) & set(d.get("sections", []))
    if both:
        # cg and ngd take the lock per unit themselves: a section-long hold
        # around them would wait on its own heavy units.
        raise SystemExit("gate-apart: %s cannot be off_heavy: it runs the heavy units" % " ".join(sorted(both)))
    return secs


def hold(pid, lock, spans, name, out=sys.stdout, poll=0.5):
    """The lock shared, taken as check-cg's as_unit takes it (the turnstile
    first, so a waiting heavy unit is not starved), kept while pid lives."""
    if pid == os.getpid():
        # $BASHPID expanded in a backgrounded command's own arguments: a
        # hold that watched itself would never let go, and every heavy unit
        # would wait on it for ever.
        sys.stderr.write("gate-apart hold: told to watch its own pid %d\n" % pid)
        return 2
    os.makedirs(os.path.dirname(os.path.abspath(lock)), exist_ok=True)
    with open(lock + ".gate", "w") as gate:
        fcntl.flock(gate, fcntl.LOCK_EX)
        lk = open(lock, "w")
        fcntl.flock(lk, fcntl.LOCK_SH)
    t0 = time.time()
    out.write("held\n")
    out.flush()
    try:
        while True:
            try:
                os.kill(pid, 0)
            except ProcessLookupError:
                break
            except PermissionError:
                pass
            time.sleep(poll)
    finally:
        t1 = time.time()
        lk.close()
        if spans != "-":
            with open(spans, "a") as f:
                f.write("off:%s %.6f %.6f\n" % (name, t0, t1))
    return 0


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


def read_holds(text):
    """Lines 'unit:<name> start end' and 'off:<section> start end', each a
    hold of its own (a unit is held once per measurement)."""
    holds = []
    for n, line in enumerate(text.splitlines(), 1):
        f = line.split()
        if not f:
            continue
        if len(f) != 3 or not f[0].startswith(("unit:", "off:")):
            raise ValueError("heavy-spans line %d: want 'unit:<name>|off:<name> start end', got %r" % (n, line))
        s, e = float(f[1]), float(f[2])
        if e < s:
            raise ValueError("heavy-spans line %d: %s ends before it starts" % (n, f[0]))
        holds.append((f[0], s, e))
    return holds


def off_heavy_met(holds):
    """Every off_heavy section's hold that shared an instant with a heavy
    unit's exclusive hold."""
    units = [h for h in holds if h[0].startswith("unit:")]
    offs = [h for h in holds if h[0].startswith("off:")]
    return [(o[0][4:], u[0][5:], max(o[1], u[1]), min(o[2], u[2]))
            for o in offs for u in units if o[1] < u[2] and u[1] < o[2]]


def check(path, secs, heavy_path=None, offs=()):
    # No spans at all: every section was carried over or scoped out.
    spans = {}
    if os.path.exists(path):
        with open(path) as f:
            spans = read_spans(f.read())
    bad = overlaps(spans, secs)
    ran = [j for j in secs if j in spans]
    holds = []
    if heavy_path and os.path.exists(heavy_path):
        with open(heavy_path) as f:
            holds = read_holds(f.read())
    met = off_heavy_met(holds)
    for a, b, s, e in bad:
        print("  %s and %s ran side by side for %.0f s (tools/heavy-units.json's sections; SW-7)"
              % (a, b, e - s))
    for a, u, s, e in met:
        print("  %s ran beside heavy unit %s for %.1f s (tools/heavy-units.json's off_heavy; MI-199)"
              % (a, u, e - s))
    if bad or met:
        return 1
    print("  heavy sections apart (%s): PASS (%s ran, never side by side)"
          % (" ".join(secs) or "none", " ".join(ran) or "none of them"))
    if heavy_path:
        held = sorted({h[0][4:] for h in holds if h[0].startswith("off:")})
        print("  off heavy units (%s): PASS (%s held, %d heavy-unit holds, never beside one)"
              % (" ".join(offs) or "none", " ".join(held) or "none of them",
                 sum(h[0].startswith("unit:") for h in holds)))
    return 0


def hold_selftest(expect):
    """The hold against a real lock: it waits behind an exclusive holder
    (the control: a hold that ignored the lock would say held at once),
    goes beside a shared one, writes its span, and lets go when its pid ends."""
    d = tempfile.mkdtemp(prefix="gate-apart-")
    lock, spans = os.path.join(d, "heavy-unit.lock"), os.path.join(d, "heavy-spans")
    me = os.path.abspath(__file__)

    def start(pid):
        return subprocess.Popen([sys.executable, me, "hold", str(pid), lock, spans, "fx"],
                                stdout=subprocess.PIPE, text=True)

    def says_held(p, wait):
        import select
        r, _, _ = select.select([p.stdout], [], [], wait)
        return bool(r) and p.stdout.readline().strip() == "held"

    sleeper = subprocess.Popen(["sleep", "30"])
    try:
        with open(lock, "w") as ex:
            fcntl.flock(ex, fcntl.LOCK_EX)
            p = start(sleeper.pid)
            expect(not says_held(p, 1.0), "hold went beside an exclusive (heavy) holder")
        expect(says_held(p, 5.0), "hold never took the lock once the heavy holder let go")
        with open(lock, "w") as sh:
            fcntl.flock(sh, fcntl.LOCK_SH | fcntl.LOCK_NB)  # beside a shared (light) holder
        with open(lock, "w") as ex:
            try:
                fcntl.flock(ex, fcntl.LOCK_EX | fcntl.LOCK_NB)
                expect(False, "a heavy unit could take the lock while the section held it")
            except BlockingIOError:
                pass
        sleeper.kill()
        sleeper.wait()
        expect(p.wait(timeout=10) == 0, "hold did not end with its pid")
        with open(lock, "w") as ex:
            try:
                fcntl.flock(ex, fcntl.LOCK_EX | fcntl.LOCK_NB)
            except BlockingIOError:
                expect(False, "the lock still held after the section ended")
        with open(spans) as f:
            got = read_holds(f.read())
        expect(len(got) == 1 and got[0][0] == "off:fx", "hold wrote %r, want one off:fx span" % got)
    finally:
        if sleeper.poll() is None:
            sleeper.kill()
    # The control for verify.sh's slip: $BASHPID in the backgrounded hold's
    # own arguments names the hold itself. It must refuse, not hold for ever.
    try:
        r = subprocess.run(["bash", "-c", '"$0" "$1" hold "$BASHPID" "$2" - fx & wait $!',
                            sys.executable, me, os.path.join(d, "self.lock")],
                           capture_output=True, text=True, timeout=10)
        expect(r.returncode == 2 and "its own pid" in r.stderr,
               "a hold told to watch itself did not refuse (rc %d)" % r.returncode)
    except subprocess.TimeoutExpired:
        expect(False, "a hold told to watch itself held on")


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
    # A section beside a heavy unit: caught (the control); back to back, or
    # beside a light unit (never written), passes.
    met = read_holds("unit:miu_rec_80 10 20\noff:miu_rtl 15 30\n")
    expect(len(off_heavy_met(met)) == 1, "an off_heavy section beside a heavy unit not caught")
    expect(len(off_heavy_met(read_holds("off:miu_rtl 0 40\nunit:dcu_bctl 10 20\n"))) == 1,
           "a heavy unit inside an off_heavy section's hold not caught")
    expect(off_heavy_met(read_holds("unit:miu_rec_80 0 10\noff:miu_rtl 10 20\nunit:ooe_rs 20 30\n")) == [],
           "back to back read as beside")
    for bad_text in ("off:miu_rtl 0\n", "miu_rtl 0 1\n", "unit:x 5 1\n"):
        try:
            read_holds(bad_text)
            fails.append("malformed heavy-spans %r accepted" % bad_text)
        except ValueError:
            pass
    hold_selftest(expect)
    # The list itself: present, and empty with CCV_HEAVY_SERIAL=0.
    saved = os.environ.get("CCV_HEAVY_SERIAL")
    try:
        os.environ["CCV_HEAVY_SERIAL"] = "1"
        expect({"cg", "ngd"} <= set(listed()), "heavy-units.json does not list cg and ngd as sections")
        expect("miu_rtl" in off_heavy(), "heavy-units.json does not keep miu_rtl off heavy units (MI-199)")
        bad = os.path.join(tempfile.mkdtemp(prefix="gate-apart-"), "h.json")
        with open(bad, "w") as f:
            json.dump({"sections": ["cg", "ngd"], "off_heavy": ["miu_rtl", "cg"]}, f)
        try:
            off_heavy(bad)
            fails.append("cg listed off_heavy accepted (it would wait on its own heavy units)")
        except SystemExit:
            pass
        os.environ["CCV_HEAVY_SERIAL"] = "0"
        expect(listed() == [], "CCV_HEAVY_SERIAL=0 still keeps sections apart")
        expect(off_heavy() == [], "CCV_HEAVY_SERIAL=0 still keeps sections off heavy units")
    finally:
        if saved is None:
            os.environ.pop("CCV_HEAVY_SERIAL", None)
        else:
            os.environ["CCV_HEAVY_SERIAL"] = saved
    for f in fails:
        print("  FAIL " + f)
    print("  gate-apart selftest: %s" % ("FAIL" if fails else
          "PASS (side by side caught; beside a heavy unit caught; the hold waits for an exclusive holder)"))
    return 1 if fails else 0


def main(argv):
    if argv[1:] == ["--selftest"]:
        return selftest()
    if argv[1:] == ["sections"]:
        print(" ".join(listed()))
        return 0
    if argv[1:] == ["off-heavy"]:
        print(" ".join(off_heavy()))
        return 0
    if len(argv) == 6 and argv[1] == "hold":
        return hold(int(argv[2]), argv[3], argv[4], argv[5])
    if len(argv) in (3, 4) and argv[1] == "check":
        return check(argv[2], listed(), argv[3] if len(argv) == 4 else None, off_heavy())
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
