#!/usr/bin/env python3
"""The read class's report (AR 412 (3)): a tracked performance target, never
a gate failure.

Reads one skeleton log (a streaming kernel at CCV_TB_LATENCY=1000, default
jitter) and prints one READ-CLASS line: the sustained read bandwidth after
warm-up, B/cycle, against the bar of 4.00 (OA 583, DA rev 139, PF-55's
light point: the 4-warp stream at latency 1,000, replacing OA 569's 7.50;
the model's figure is 4.09, AR 466); each read-path queue's peak against its cap; and
the longest hold against CCV_P_TIMEOUT_MEM. Missing the target is reported,
never failed, until the MIU and DCU models are the default past M0 and DA
rev 139's rows have landed (OA 583); then it fails.

Sustained is measured over the testbench's answers: from the first line
answered (warm-up is the first latency, before any answer) to the last, the
lines answered after the first times the line size over the cycles between.
The line count includes the kernel's instruction fetches (a line or two).

Exit 1 only when the measurement itself is broken: no READ line, or fewer
than two lines answered, or no cycles between the first and the last; the
caller's control (a run whose reads never reach the testbench) must fail so.
"""
import re
import sys

LINE = 128
TARGET = 4.00


def main(argv):
    if len(argv) != 2:
        print("usage: read-class.py <skeleton log>", file=sys.stderr)
        return 2
    text = open(argv[1], errors="replace").read()
    m = re.search(r"^READ (.*)$", text, re.M)
    k = re.search(r"^KERNEL name=(\S+) finished=(\d) cycles=(\d+)", text, re.M)
    tb = re.search(r"^TESTBENCH latency=(\d+) jitter=(\d+)", text, re.M)
    if not m or not k:
        print("READ-CLASS broken: no READ or KERNEL line in %s" % argv[1])
        return 1
    v = {a: int(b) for a, b in (kv.split("=") for kv in m.group(1).split())}
    lines, first, last = v.get("lines", 0), v.get("first", 0), v.get("last", 0)
    if lines < 2 or last <= first:
        print("READ-CLASS broken: %s answered %d lines (first %d, last %d): nothing to measure"
              % (k.group(1), lines, first, last))
        return 1
    bpc = (lines - 1) * LINE / (last - first)
    queues = [("memop", "memop_peak", "memop_cap"), ("miu_ids", "miu_ids_peak", "miu_ids_cap"),
              ("dcu_ids", "dcu_ids_peak", "dcu_ids_cap"), ("mlc_ids", "mlc_ids_peak", "mlc_ids_cap")]
    q = " ".join("%s=%s/%s" % (n, v.get(p, "?"), v.get(c, "?")) for n, p, c in queues)
    q += " tb_inflight=%s" % v.get("tb_inflight_peak", "?")
    hold = max(v.get("dcu_hold_max", 0), v.get("tb_hold_max", 0))
    print("READ-CLASS %s latency=%s+-%s: %.2f B/cycle sustained (target %.2f, %s), %d lines in %d "
          "cycles after warm-up; queue peaks %s; longest hold %d of CCV_P_TIMEOUT_MEM %d (dcu %d, tb %d)"
          % (k.group(1), tb.group(1) if tb else "?", tb.group(2) if tb else "?", bpc, TARGET,
             "met" if bpc >= TARGET else "missed", lines, last - first, q, hold,
             v.get("timeout_mem", 0), v.get("dcu_hold_max", 0), v.get("tb_hold_max", 0)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
