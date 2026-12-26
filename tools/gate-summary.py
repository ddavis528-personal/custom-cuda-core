#!/usr/bin/env python3
"""The gate's result in a few lines, from tools/verify.sh's log.

    tools/gate-summary.py [verify.log] [--tail N] [--scoped]

Prints the result, every section's time, and for each failing claim its line
plus the last N lines (default 8) of any log it names in parentheses. A
session reads this instead of the log itself, which runs to ~1,000 lines.
Exit status: 0 for PASS, 1 for FAIL, 2 when the log has no result (the gate
did not finish); a RESUMED one reads as its plain form. With --scoped, a SCOPED PASS (verify.sh --changed) is 0
too; without it, it is 1: only a push to a working branch takes one.
Given a detached job's log (gate-push's, the sweep's), it reads the verify
log the job names, takes a gate-push job's SCOPED PASS as a pass, and fails
when the job itself exited non-zero (check-detach.sh holds both).
A run the disk preflight refused, or one that ran out of disk, says so on
the line after the result (tools/disk-preflight.py).
"""
import re
import sys
from pathlib import Path

args = sys.argv[1:]
tail = 8
scoped = "--scoped" in args
if scoped:
    args.remove("--scoped")
if "--tail" in args:
    i = args.index("--tail")
    tail = int(args[i + 1])
    del args[i:i + 2]
log = Path(args[0] if args else "build/verify.log")
lines = log.read_text(errors="replace").splitlines()

# A detached job's log (CCV-JOB-PID: gate-push, the sweep, make-release)
# holds no "== result ==" of its own: it names the verify log it ran
# ("(log: <path>)"). Summarize that, and hold the job's own exit too: a gate
# that passed under a push that failed is not a pass (IN, 2026-12-12).
job = next((l for l in lines if l.startswith("CCV-JOB-PID ")), None)
job_lines, job_exit = [], None
if job and not any(l.strip() == "== result ==" for l in lines):
    named = [m for l in lines for m in re.findall(r"\(log: (\S+\.log)\)", l)]
    job_lines = [l for l in lines if re.match(r"^[\w-]+: ", l) and not l.startswith("CCV-JOB")]
    m = next((re.match(r"CCV-JOB-EXIT (\d+)", l) for l in lines if l.startswith("CCV-JOB-EXIT")), None)
    job_exit = int(m.group(1)) if m else None
    scoped = scoped or "gate-push.sh" in job
    if named and Path(named[-1]).is_file():
        print(f"job: {log}" + (f" (exit {job_exit})" if job_exit is not None else " (still running, or killed)"))
        log = Path(named[-1])
        lines = log.read_text(errors="replace").splitlines()

result = None
for i, l in enumerate(lines):
    if l.strip() == "== result ==" and i + 1 < len(lines):
        result = lines[i + 1].strip()
times = re.findall(r"^\s*\[([\w-]+): (\d+)s\]", "\n".join(lines), re.M)
fails = [l for l in lines
         if re.search(r"\sFAIL\b", l) and "== result ==" not in l and l.strip() != "FAIL"]
failed_jobs = [l.strip() for l in lines if re.match(r"\s*-> .* FAILED$", l)]

print(f"gate: {result or 'NO RESULT (did not finish)'}  ({log})")
# The disk first (tools/disk-preflight.py; Daniel, 2026-12-16): a refused
# run, or one that ran out, says so before any section's failure, which
# would otherwise read as the section's own.
disk = [l.strip() for l in lines
        if re.match(r"\s*disk: (REFUSED|OUT OF DISK|LOW|used )", l)]
# The watcher samples every 2 s and a section's own log may be the write
# that failed: a "No space left on device" anywhere in the gate's own log
# is the disk's too (FI-35).
# Only the error as the OS prints it (after a colon, or Python's
# "[Errno 28]"), never a line that quotes it: tools/disk-preflight.py's
# ENOSPC_RE, the same pattern.
ENOSPC_RE = re.compile(r"(?::|\[Errno 28\])\s*No space left on device")
nospc = sum(bool(ENOSPC_RE.search(l)) for l in lines)
if nospc and not any("OUT OF DISK" in l for l in disk):
    disk.insert(0, f"disk: OUT OF DISK: an ENOSPC error {nospc} "
                   f"time{'' if nospc == 1 else 's'} in this log")
for l in disk:
    print("  " + l)
if any("OUT OF DISK" in l for l in disk):
    print("  the disk ran out during this run: read the failures below as the disk's first")
elif any(l.startswith("disk: LOW") for l in disk):
    print("  the disk ran low during this run: a failure with no message of its own may be the disk's")
if times:
    tot = sorted(times, key=lambda t: -int(t[1]))
    print("  slowest: " + ", ".join(f"{n} {s}s" for n, s in tot[:6]))
for l in failed_jobs:
    print("  " + l)
for l in fails:
    print("  " + l.strip())
    for ref in re.findall(r"\(([^()\s]+\.log)\)", l):
        p = Path(ref)
        if p.is_file():
            body = p.read_text(errors="replace").splitlines()[-tail:]
            print(f"    -- last {len(body)} lines of {ref}:")
            for b in body:
                print("       " + b[:200])
if result is None:
    print("  last lines:")
    for l in lines[-tail:]:
        print("    " + l[:200])
# A resumed run (verify.sh --resume, IS-27) carried its earlier passed
# sections over: "RESUMED PASS (...)" counts as its plain form.
res = re.sub(r"^RESUMED ", "", result or "")
ok = re.match(r"PASS( \(|$)", res) is not None or (scoped and res.startswith("SCOPED PASS"))
if job_lines:
    tailj = [l for l in job_lines if not l.startswith("gate: ")][-3:]
    for l in tailj:
        print("  " + l[:200])
if ok and job_exit not in (None, 0):
    print(f"  the job itself exited {job_exit}: not a pass")
    ok = False
sys.exit(0 if ok else 1 if result else 2)
