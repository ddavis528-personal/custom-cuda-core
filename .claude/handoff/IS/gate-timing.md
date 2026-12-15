# IS: gate timing (moved from IS.md, 2026-12-15)

## Gate timing
Disk (2026-11-09): the session allowance is ~39 GB and a full gate's build/
peaks near 22 GB (cg alone 13 GB); one gate died 'No space left on device'.
Before a full gate, if df shows under ~25 GB free: clear build/ but
synth-cache/compiler/compiler.git, and `ccache -C` (5 GB). Kill a stuck gate
by its process group (setsid gives it one): kill -TERM -- -<pgid>.
(Old, IS no longer runs a full gate: IN-18.) TI gates-detach (TI 418, 2026-11-13): never run a gate as a background task; setsid nohup ... &, watcher `while kill -0 <pid>`, TI-420 (a46afef7, 11-13): long tools now self-detach; wait with tools/gate-wait.sh <job log> as a background task (exit 3 = rerun the wait, 4 = gate killed). TI re:OA-414 (rev 429): a sweep begun before a46afef7 can push ungated; IS sweeps merge ccr-183cc441-doowtf (TI) first, gate-push.sh detaches (CCV-JOB-EXIT in its job log); its inner verify.sh runs in the foreground (CCV_DETACHED), so its push stays gated. Wait with tools/gate-wait.sh <job log>. 518cb3c3 (detach exits 5) merged 11-15 (TI 434); TI 429 warning moot. tools/heavy-units.json is TI's: on a conflict there,
take TI's branch's version.

