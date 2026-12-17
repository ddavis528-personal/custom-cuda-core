#!/usr/bin/env python3
"""rss-run.py [--limit S] FD CMD...: run CMD, then write its peak resident
memory (KiB, with its children's) to file descriptor FD, and exit as CMD did.

--limit S: a wall-clock limit (IN, 2026-12-16). CMD runs in its own session;
still running after S seconds, its whole group gets SIGTERM, then SIGKILL 5 s
later, and this exits 124 naming the limit. After the disk filled in the
gate of 2026-12-16 a check-cg fixture bench blocked on a futex for 3 hours
and held the gate: a hung simulation must end as a failure.

tools/check-cg.py's run() measures every command through this. Measured
directly, a child of check-cg reports check-cg's own size: Linux carries the
resident set a process had before exec into its peak (ru_maxrss), and a
child forked from a 2 GB Python starts at 2 GB. Eleven light units each
read 2179 MiB, check-cg's own size, and failed the light limit in the
release gate of 2026-11-02. Spawned from this small process instead, the
command's peak is its own.
"""
import os
import signal
import subprocess
import sys


def main():
    args = sys.argv[1:]
    limit = None
    if args[:1] == ["--limit"]:
        limit = float(args[1])
        args = args[2:]
    fd = int(args[0])
    cmd = args[1:]
    p = subprocess.Popen(cmd, start_new_session=limit is not None)
    over = []
    if limit is not None:
        def kill_group(sig, frame):
            over.append(sig)
            try:
                os.killpg(p.pid, signal.SIGTERM if len(over) == 1 else signal.SIGKILL)
            except OSError:
                pass
            if len(over) == 1:
                signal.alarm(5)
        signal.signal(signal.SIGALRM, kill_group)
        signal.setitimer(signal.ITIMER_REAL, limit)
    _, status, ru = os.wait4(p.pid, 0)
    if limit is not None:
        signal.setitimer(signal.ITIMER_REAL, 0)
    if over:
        # The group's stragglers too, then the limit as the result.
        try:
            os.killpg(p.pid, signal.SIGKILL)
        except OSError:
            pass
        with os.fdopen(fd, "w") as f:
            f.write("%d\n" % ru.ru_maxrss)
        sys.stderr.write("rss-run: %s still running after %g s: killed (a hung run; the "
                         "limit is the caller's, e.g. check-cg's CCV_CG_SIM_LIMIT)\n"
                         % (os.path.basename(cmd[0]), limit))
        sys.exit(124)
    with os.fdopen(fd, "w") as f:
        f.write("%d\n" % ru.ru_maxrss)
    if os.WIFSIGNALED(status):
        sig = os.WTERMSIG(status)
        if sig not in (signal.SIGKILL, signal.SIGSTOP):
            signal.signal(sig, signal.SIG_DFL)
        os.kill(os.getpid(), sig)
    sys.exit(os.waitstatus_to_exitcode(status))


if __name__ == "__main__":
    main()
