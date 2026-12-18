#!/usr/bin/env bash
# The sweep integrator's two rules, held on a throwaway repository (DA,
# 2026-12-02; docs/sweep-integrator.md):
#   1. tools/daily-sweep.sh --integrator leaves a branch that conflicts
#      outside generated files out, names it in its summary, and merges the
#      rest; without --integrator the same sweep stops, exit 3 (the control).
#   1b. make-release's every-branch check, given the tips the sweep fetched
#      (--fetched), leaves a branch pushed after the fetch to the next sweep
#      and still refuses one whose fetched tip the release lacks; without
#      them the same push refuses the release (the control; SW-6).
#   2. tools/gate-push.sh's release_check passes a commit that carries one of
#      the last CCV_RELEASE_LAG releases' source trees, and refuses one that
#      carries none (the control). release_source, the scoped gate's second
#      base (Daniel, 2026-12-12), names that source for the first and
#      nothing for the second (the control).
#   3. regen_commit stops before regen when check-toolchain fails (the
#      control), and goes on to regen when it passes.
# Prints one PASS or FAIL line per claim; exit 1 on any FAIL.
set -uo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
# The fixture commits, removes every file and pushes, so it must never run
# anywhere but its own throwaway clone: on 2026-12-04 a full disk failed its
# clone, the cd below failed, and the fixture ran in the gate's own worktree,
# emptying it and pushing that worktree's commit to the real origin as
# "main". Any step of the setup that fails stops the check here, FAIL.
die() { printf '  %-58s FAIL (%s)\n' "check-sweep fixture" "$1"; exit 1; }
T=$(mktemp -d) && [ -n "$T" ] && [ -d "$T" ] || die "mktemp failed"
trap 'rm -rf "$T"' EXIT
fail=0
ok()  { printf '  %-58s PASS (%s)\n' "$1" "$2"; }
bad() { printf '  %-58s FAIL (%s)\n' "$1" "$2"; fail=1; }

git init -q --bare "$T/origin.git" || die "bare origin not created"
git clone -q "$T/origin.git" "$T/w" 2>/dev/null || die "clone failed"
cd "$T/w" || die "cd into the clone failed"
[ "$(git rev-parse --show-toplevel 2>/dev/null)" = "$(cd "$T/w" && pwd -P)" ] &&
  [ "$(git remote get-url origin 2>/dev/null)" = "$T/origin.git" ] ||
  die "not in the throwaway clone: $(pwd)"
git config user.email sweep@test; git config user.name sweep-test
mkdir tools
cp "$ROOT"/tools/{daily-sweep.sh,push-lib.sh,detach.sh,sweep-merge.sh,disk-preflight.py} tools/
# The sweep's disk preflight is held by its own selftest; here it asks for
# nothing, so a full disk never reads as a merge failure.
export CCV_DISK_NEED_GB=0
printf '#!/bin/sh\nexit 0\n' > tools/regen.sh
printf '#!/bin/sh\nexit 0\n' > tools/check-toolchain.sh
printf '#!/bin/sh\necho "make-release: stub $*"\n' > tools/make-release.sh
chmod +x tools/*.sh
echo base > a.txt; echo base > b.txt; git add -A; git commit -qm base
git push -q origin HEAD:main 2>/dev/null
base=$(git rev-parse HEAD)
br() { git checkout -q -b "$1" "$base"; echo "$3" > "$2"; git commit -qam "$1"; git push -q origin "$1" 2>/dev/null; }
br good b.txt good
br bad a.txt bad
br other a.txt other
git checkout -q -B main "$base"

# A fixture sweep is never a resumed one: a resumed gate exports CCV_RESUME=1,
# under which daily-sweep.sh leaves every moved branch (WI-30, WA-32, RA 206).
# The check itself always runs as a resumed gate would run it (AR 504).
export CCV_RESUME=1
sweep() { CCV_RESUME=0 CCV_FOREGROUND=1 CCV_LOGDIR="$T/$1" bash tools/daily-sweep.sh --no-push "${@:2}" >"$T/$1.out" 2>&1; }

# 1. --integrator: other conflicts with bad on a.txt (merged first by name).
sweep l1 --integrator; st=$?
s=$(cat "$T"/l1/sweep-summary-*.txt 2>/dev/null)
if [ $st = 0 ] && grep -q '^merged: bad(1) good(1)$' <<<"$s" && grep -q '^other(1): a.txt$' <<<"$s" &&
   grep -q -- '--allow-unmerged=other' "$T/l1.out" && grep -q -- '--fetched=' "$T/l1.out"; then
  ok "--integrator leaves the conflicting branch out, merges the rest" "dropped other: a.txt"
else
  bad "--integrator leaves the conflicting branch out" "exit $st: $(tail -2 "$T/l1.out" | tr '\n' ' ')"
fi
git reset -q --hard "$base"
sweep l2; st=$?
if [ $st = 3 ] && grep -q 'conflicts outside generated files' "$T/l2.out"; then
  ok "control: without --integrator the sweep stops on it" "exit 3"
else
  bad "control: without --integrator the sweep stops on it" "exit $st"
fi

# Control: a fixture sweep that lets the resumed gate's CCV_RESUME=1 through
# leaves every moved branch and merges nothing, which is why sweep() pins it.
git reset -q --hard "$base"
CCV_FOREGROUND=1 CCV_LOGDIR="$T/l3" bash tools/daily-sweep.sh --no-push --integrator >"$T/l3.out" 2>&1; st=$?
if [ $st = 0 ] && grep -q 'resume: other moved' "$T/l3.out" && [ "$(git rev-parse HEAD)" = "$base" ]; then
  ok "control: CCV_RESUME=1 let through leaves every branch" "merged nothing"
else
  bad "control: CCV_RESUME=1 let through leaves every branch" "exit $st: $(tail -2 "$T/l3.out" | tr '\n' ' ')"
fi

# 1b. SW-6: the sweep fetched good, bad and other; HEAD merged good; then
# good's owner pushed again before make-release checked the branches.
git reset -q --hard "$base"
git fetch -q origin
for rb in $(git for-each-ref --format='%(refname:short)' refs/remotes/origin); do
  echo "$rb $(git rev-parse "$rb")"
done >"$T/fetched.txt"
git merge -q --no-edit origin/good
late=$(git commit-tree "origin/good^{tree}" -p origin/good -m "good, pushed during the sweep")
git push -q origin "$late:refs/heads/good" 2>/dev/null
git fetch -q origin
rb_check() { ( ME=check-sweep; . tools/push-lib.sh; release_branches release "$@"
               echo "unmerged:$RB_UNMERGED moved:$RB_MOVED" ) 2>&1; }
got=$(rb_check bad,other "$T/fetched.txt")
if [ "$got" = "unmerged: moved: good" ]; then
  ok "a branch pushed after the sweep's fetch goes to the next sweep" "good moved"
else
  bad "a branch pushed after the sweep's fetch goes to the next sweep" "$got"
fi
got=$(rb_check bad,other)
if [ "$got" = "unmerged: good(1) moved:" ]; then
  ok "control: without the fetched tips the same push stops it" "good(1) unmerged"
else
  bad "control: without the fetched tips the same push stops it" "$got"
fi
got=$(rb_check other "$T/fetched.txt")
if [ "$got" = "unmerged: bad(1) moved: good" ]; then
  ok "control: a fetched tip the release lacks still stops it" "bad(1) unmerged"
else
  bad "control: a fetched tip the release lacks still stops it" "$got"
fi

# 2. release_check: a release whose message names base's tree source.
git reset -q --hard "$base"
git checkout -q --orphan release; git rm -rqf . >/dev/null; echo snap > s.txt; git add s.txt
git commit -qm "release" -m "Generated by tools/make-release.sh: the source tree at $base, gate passed."
git push -q origin release 2>/dev/null
git checkout -q main
lone=$(git commit-tree "$(git rev-parse HEAD^{tree})" -m lone)   # carries no release
rc() { ( ME=check-sweep; . tools/push-lib.sh; PUSH_SHA=$1 release_check ) >/dev/null 2>&1; }
if rc "$(git rev-parse good@{u} 2>/dev/null || git rev-parse origin/good)"; then
  ok "release_check passes a commit carrying the release's source" "origin/good"
else
  bad "release_check passes a commit carrying the release's source" "refused"
fi
if rc "$lone"; then
  bad "control: release_check refuses one that carries none" "passed"
else
  ok "control: release_check refuses one that carries none" "refused"
fi
rs() { ( ME=check-sweep; . tools/push-lib.sh; PUSH_SHA=$1 release_source ) 2>/dev/null; }
got=$(rs "$(git rev-parse origin/good)")
if [ "$got" = "$base" ]; then
  ok "release_source names the release source a commit carries" "${base:0:7}"
else
  bad "release_source names the release source a commit carries" "got '${got:0:7}'"
fi
got=$(rs "$lone")
if [ -z "$got" ]; then
  ok "control: release_source names none for one that carries none" "none"
else
  bad "control: release_source names none for one that carries none" "got ${got:0:7}"
fi

# 3. regen_commit checks the toolchain before regen (2026-12-12).
git checkout -q main
printf '#!/bin/sh\nexit 1\n' > tools/check-toolchain.sh
printf '#!/bin/sh\ntouch regen-ran\n' > tools/regen.sh
out=$( ( ME=check-sweep; LOGDIR=$T STAMP=x; . tools/push-lib.sh; regen_commit ) 2>&1 )
if [ ! -e regen-ran ] && grep -q setup-toolchain <<<"$out"; then
  ok "control: a toolchain off its pins stops the push before regen" "setup-toolchain named"
else
  bad "control: a toolchain off its pins stops the push before regen" "$(echo "$out" | tail -1)"
fi
rm -f regen-ran
printf '#!/bin/sh\nexit 0\n' > tools/check-toolchain.sh
( ME=check-sweep; LOGDIR=$T STAMP=x; . tools/push-lib.sh; regen_commit ) >/dev/null 2>&1
if [ -e regen-ran ]; then
  ok "the pinned toolchain goes on to regen" "regen ran"
else
  bad "the pinned toolchain goes on to regen" "regen did not run"
fi

# 4. ccache_size raises ccache's limit so a full gate's compiles fit
# (Daniel, 2026-12-15), never lowers it, and never past the disk's room.
if command -v ccache >/dev/null 2>&1; then
  # CCACHE_MAXSIZE overrides every config file, and CI sets it (3G): the
  # three cases read its value, not their own, and SWEEP-11's release gate
  # failed on it (IN, 2026-12-17). Each case is its own ccache.
  csz() { ( unset CCACHE_MAXSIZE
            export CCACHE_CONFIGPATH=$T/cc-$1.conf CCACHE_DIR=$T/cc-$1; shift
            [ $# -gt 0 ] && ccache --max-size "$1" >/dev/null
            ME=check-sweep; . tools/push-lib.sh; ccache_size >/dev/null
            ccache --print-stats | awk '$1=="max_cache_size_kibibyte"{print $2}' ); }
  # 3 GB target, 0 headroom: the room is any disk's.
  got=$(CCV_CCACHE_MAX_GB=3 CCV_CCACHE_HEADROOM_GB=0 csz a 1G)
  if [ "$got" -ge 2800000 ] && [ "$got" -le 2929688 ]; then
    ok "ccache_size raises the limit to its target" "${got} KiB"
  else bad "ccache_size raises the limit to its target" "${got:-none} KiB"; fi
  got=$(CCV_CCACHE_MAX_GB=2 CCV_CCACHE_HEADROOM_GB=0 csz b 5G)
  if [ "$got" -ge 4800000 ]; then
    ok "control: ccache_size never lowers a larger limit" "${got} KiB"
  else bad "control: ccache_size never lowers a larger limit" "${got:-none} KiB"; fi
  got=$(CCV_CCACHE_MAX_GB=3 CCV_CCACHE_HEADROOM_GB=100000 csz c 1G)
  if [ "$got" -le 1000000 ]; then
    ok "control: ccache_size leaves the disk's headroom" "${got} KiB"
  else bad "control: ccache_size leaves the disk's headroom" "${got:-none} KiB"; fi
  # With no CCV_CCACHE_HEADROOM_GB the room is the gate's own disk need
  # (disk-preflight.py need; AR 575, IN-99), never a fixed 10 GB.
  got=$(unset CCV_CCACHE_HEADROOM_GB; CCV_DISK_NEED_GB=0 CCV_CCACHE_MAX_GB=3 csz d 1G)
  if [ "$got" -ge 2800000 ] && [ "$got" -le 2929688 ]; then
    ok "ccache_size's room by default is the gate's need: a need of 0 raises it" "${got} KiB"
  else bad "ccache_size's room by default is the gate's need: a need of 0 raises it" "${got:-none} KiB"; fi
  got=$(unset CCV_CCACHE_HEADROOM_GB; CCV_DISK_NEED_GB=100000 CCV_CCACHE_MAX_GB=3 csz e 1G)
  if [ "$got" -le 1000000 ]; then
    ok "control: a gate needing more than the disk leaves ccache where it was" "${got} KiB"
  else bad "control: a gate needing more than the disk leaves ccache where it was" "${got:-none} KiB"; fi
fi
exit $fail
