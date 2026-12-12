#!/usr/bin/env bash
# tools/detach.sh and tools/gate-wait.sh, on a stand-in for a long tool (a
# few seconds, exit 7). The claims, each with a control that must fail:
#   detaches     the tool returns at once, and its job survives its caller's
#                process group being killed (as a background task's limit
#                kills it); control: CCV_FOREGROUND=1, the same kill ends it
#   result       gate-wait returns the job's own exit status, 7
#   nested       inside a job (CCV_DETACHED set) the tool runs in place, as
#                gate-push.sh's own verify.sh does
#   waiting      gate-wait at its limit says so, exit 3
#   killed       a job gone with no exit status: gate-wait exit 4
#   fail-closed  detaching returns 5, so a caller that reads the status as
#                the gate's stops (OA-414); control: a detach that returns 0
#                lets that caller push
#   bg-run       tools/bg-run.sh's job outlives its waiting bg-run killed
#                with its whole process tree, as TaskStop and a background
#                task's time limit kill it (WI-67); control: the job started
#                without the subshell, as before WI-67, dies with the tree
#   summary      gate-summary.py on a gate-push job's log reads the verify
#                log it names: SCOPED PASS under exit 0 is 0, and the same
#                pass under a push that exited 1 is not; control: a copy
#                that does not follow the job log reads no result (exit 2)
# Prints one line per claim; exits 0 when every claim and control holds.
set -uo pipefail
R=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
export CCV_LOGDIR="$T/logs" CCV_WAIT_POLL=1
unset CCV_DETACHED CCV_FOREGROUND CI GITHUB_ACTIONS
bad=0
say() { printf '  %-46s %s\n' "$1" "$2"; }
fail() { say "$1" "FAIL -- $2"; bad=1; }

# The stand-in: sources the real detach.sh, as the entry points do.
cat >"$T/longtool.sh" <<EOF
#!/usr/bin/env bash
. "$R/tools/detach.sh"; ccv_detach "\$0" "\$@"
sleep "\${1:-3}"; exit 7
EOF
chmod +x "$T/longtool.sh"
joblog() { ls -t "$CCV_LOGDIR"/job-longtool-2*.log 2>/dev/null | head -1; }
# Alive: running, not a zombie (a container's init may never reap one).
alive() { local st; st=$(ps -o stat= -p "$1" 2>/dev/null) && [ -n "$st" ] && [ "${st:0:1}" != Z ]; }
jobpid() { sed -n 's/^CCV-JOB-PID \([0-9]*\) .*/\1/p' "$1" | head -1; }

# detaches: the caller in its own process group, killed whole once the tool
# returned; the job must live on.
t0=$(date +%s)
setsid bash -c "echo \$\$ >'$T/caller'; '$T/longtool.sh' 4 >'$T/out' 2>&1; sleep 30" &
for _ in $(seq 20); do [ -s "$T/out" ] && grep -q detached "$T/out" && break; sleep 0.5; done
sleep 1; log=$(joblog); pid=$([ -n "$log" ] && jobpid "$log")
kill -- -"$(cat "$T/caller")" 2>/dev/null; sleep 1
if grep -q 'detached as pid' "$T/out" && [ $(( $(date +%s) - t0 )) -lt 4 ] &&
   [ -n "$pid" ] && alive "$pid"; then
  say "detaches: returns at once, survives its caller" "PASS"
else
  fail "detaches" "out: $(head -c 200 "$T/out"); pid ${pid:-none}"
fi
# result: the job's own status through gate-wait.
"$R/tools/gate-wait.sh" "$log" >"$T/wait" 2>&1; rc=$?
if [ "$rc" = 7 ] && grep -q '^gate-wait: done: exit 7' "$T/wait"; then
  say "result: gate-wait returns the job's exit 7" "PASS"
else
  fail "result" "exit $rc: $(tail -1 "$T/wait")"
fi
# control: in the foreground, the same kill ends the tool.
rm -f "$T/out"
setsid bash -c "echo \$\$ >'$T/caller'; CCV_FOREGROUND=1 '$T/longtool.sh' 4 >'$T/out' 2>&1 & echo \$! >'$T/fg'; wait" &
sleep 1; fg=$(cat "$T/fg"); kill -- -"$(cat "$T/caller")" 2>/dev/null; sleep 1
if ! alive "$fg" && ! grep -q detached "$T/out" 2>/dev/null; then
  say "control foreground: the caller's kill ends it" "PASS (refused)"
else
  fail "control foreground" "it survived, or detached anyway"
fi
# nested: inside a job, in place: exit 7, no detach line.
out=$(CCV_DETACHED=1 "$T/longtool.sh" 1 2>&1); rc=$?
if [ "$rc" = 7 ] && ! grep -q detached <<<"$out"; then
  say "nested: runs in place inside a job" "PASS"
else
  fail "nested" "exit $rc: $out"
fi
# fail-closed: a caller from before the detach, which reads the tool's
# status as the gate's (OA-414: an old daily-sweep.sh calling the new
# make-release.sh), must stop, not push. Control: the same caller over a
# detach.sh that still returns 0 pushes.
oldcaller() { bash -c "'$1' 1 >/dev/null 2>&1 && echo pushed || echo stopped:\$?"; }
r=$(oldcaller "$T/longtool.sh")
sed 's/^  exit 5$/  exit 0/' "$R/tools/detach.sh" >"$T/detach0.sh"
sed "s|$R/tools/detach.sh|$T/detach0.sh|" "$T/longtool.sh" >"$T/longtool0.sh"; chmod +x "$T/longtool0.sh"
r0=$(oldcaller "$T/longtool0.sh")
if [ "$r" = stopped:5 ] && [ "$r0" = pushed ]; then
  say "fail-closed: an old caller stops on exit 5" "PASS (control: exit 0 pushed)"
else
  fail "fail-closed" "caller: $r; control over exit 0: $r0"
fi
sleep 2
# waiting: a longer job, a 1-second limit.
"$T/longtool.sh" 6 >/dev/null; sleep 1; log=$(joblog)
CCV_WAIT_MAX=1 "$R/tools/gate-wait.sh" "$log" >"$T/wait" 2>&1; rc=$?
if [ "$rc" = 3 ] && grep -q '^gate-wait: waiting' "$T/wait"; then
  say "waiting: at its limit, exit 3" "PASS"
else
  fail "waiting" "exit $rc: $(tail -1 "$T/wait")"
fi
# killed: that job, killed before its end.
kill "$(jobpid "$log")" 2>/dev/null; pkill -P "$(jobpid "$log")" 2>/dev/null; sleep 1
"$R/tools/gate-wait.sh" "$log" >"$T/wait" 2>&1; rc=$?
if [ "$rc" = 4 ] && grep -q '^gate-wait: killed' "$T/wait"; then
  say "killed: no exit status, exit 4" "PASS"
else
  fail "killed" "exit $rc: $(tail -1 "$T/wait")"
fi

# bg-run: the waiting bg-run and every process under it killed at once
# (SIGKILL, as the harness does); the job must still end with its own status.
tree() { local c; for c in $(ps -o pid= --ppid "$1" 2>/dev/null); do tree "$c"; done; echo "$1"; }
bgrun() { # $1 a bg-run script, $2 the job's name: gate-wait's exit on its log
  # The job waits for a go file made only after the kill, so whether it was
  # killed never depends on load (SW-9: a 3 s job finished before the kill
  # under check-cg's load, and the control read 7). It gives up after 120 s.
  local go="$T/$2.go"
  "$1" "$2" bash -c 'for _ in $(seq 1200); do [ -e "$0" ] && exit 7; sleep 0.1; done; exit 9' "$go" \
    >/dev/null 2>&1 & local w=$!
  local up=0
  for _ in $(seq 600); do grep -q '^CCV-JOB-PID' "$CCV_LOGDIR/$2.log" 2>/dev/null && { up=1; break; }; sleep 0.1; done
  # Stop the whole tree, then kill it: killed one by one, the job's shell
  # could reap its killed command and log its exit 137 first (SW gate, aec209c90).
  local p; p=$(tree "$w"); kill -STOP $p 2>/dev/null; kill -9 $p 2>/dev/null; wait "$w" 2>/dev/null
  touch "$go"
  [ "$up" = 1 ] || { echo "no-start"; return; }
  CCV_WAIT_MAX=150 "$R/tools/gate-wait.sh" "$CCV_LOGDIR/$2.log" >"$T/$2.wait" 2>&1; echo $?
}
mkdir -p "$T/old"; cp "$R/tools/gate-wait.sh" "$T/old/"
sed -e 's/^( CCV_DETACHED=1 setsid/CCV_DETACHED=1 setsid/' -e 's|</dev/null & )$|</dev/null \&|' \
  "$R/tools/bg-run.sh" >"$T/old/bg-run.sh"; chmod +x "$T/old/bg-run.sh"
rc=$(bgrun "$R/tools/bg-run.sh" bgnew); rc0=$(bgrun "$T/old/bg-run.sh" bgold)
if [ "$rc" = 7 ] && [ "$rc0" = 4 ] && ! cmp -s "$R/tools/bg-run.sh" "$T/old/bg-run.sh"; then
  say "bg-run: job outlives its killed tree" "PASS"
else
  fail "bg-run" "job exit $rc ($(tail -1 "$T/bgnew.wait")); control exit $rc0, want 4"
fi

# summary: a detached gate-push's job log reads as its gate and its push.
printf 'gate: things\n== result ==\nSCOPED PASS -- 3 of 3 sections\n' >"$T/verify-x.log"
for e in 0 1; do
  printf 'CCV-JOB-PID 1 2 tools/gate-push.sh\ngate-push: gate on x (log: %s)\ngate-push: pushed x\nCCV-JOB-EXIT %s\n' \
    "$T/verify-x.log" "$e" >"$T/job-$e.log"
done
python3 "$R/tools/gate-summary.py" "$T/job-0.log" >"$T/sum0" 2>&1; s0=$?
python3 "$R/tools/gate-summary.py" "$T/job-1.log" >"$T/sum1" 2>&1; s1=$?
sed 's/^if job and not any/if False and not any/' "$R/tools/gate-summary.py" >"$T/gate-summary-old.py"
python3 "$T/gate-summary-old.py" "$T/job-0.log" >/dev/null 2>&1; sc=$?
if [ "$s0" = 0 ] && [ "$s1" = 1 ] && [ "$sc" = 2 ] && ! cmp -s "$R/tools/gate-summary.py" "$T/gate-summary-old.py"; then
  say "summary: a job log reads as its gate and push" "PASS (control: unfollowed, no result)"
else
  fail "summary" "pass+exit0 $s0, pass+exit1 $s1 (want 0, 1); control $sc, want 2"
fi
exit $bad
