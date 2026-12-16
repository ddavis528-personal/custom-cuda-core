# Sweep procedure and sessions (moved word for word from OA.md, 2026-12-15; the daily task is dropped per IN-38)

## Daily sweep (trig_017UEX7qaTRGT27eW6yQ1tJo, 02:07 PT)
Skill section 4 (register-reader digest), then
Since 11-14 (a46afef7 merged; TI-420): `CCV_PUSH_BRANCHES=ccr-9eb50716-lecnjf
tools/daily-sweep.sh` self-detaches and prints its job log; wait with
`tools/gate-wait.sh <job log>` as a run_in_background task (exit 3: still
running at 110 min, rerun gate-wait; 4: killed, rerun the job). Before it
lands: the TI-418 recipe (setsid nohup bg-run, kill -0 waiter). A 503 from
the proxy's credential service on push: retry by hand (11-13); `python3 tools/setup-session-home.py --check` (exit 1: ask DA to
approve the install again); pings Fridays only (TI-49); report in a few lines.
Session home installed 2026-10-31 with DA's approval (TI-50): /home/user/.claude
holds the 400k window, the handoff hook and the agents link.

## Sessions
TI session_01J4Yp3xeV6DJtgCtcoqVsAq, OI session_01DMw4FtFbGoVboMGxWpLBuv,
AR session_01FnGhxke3r33MeArLeQJRcD, IS session_01989HiTNh4Gx7XMSsdvdE7Z,
CP session_019cSebQ45AT3pSnPU71torg, RA session_01QPk2jzLmjd3MWXjayVUy9d,
RI (session not yet on the roster). OA is session_01TbX2MyX6quhjarDR7J2bMR.
