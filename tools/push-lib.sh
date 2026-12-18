# Shared by tools/gate-push.sh and tools/daily-sweep.sh; sourced, never run.
# A session's routine moves as one command each, so a turn spends one tool
# call on them, not ten, and reads a summary, not the logs (DA, 2026-10-30).
#
# CCV_PUSH_BRANCHES  the branches this session pushes to, comma-separated
#                    (TI: ccr-183cc441-doowtf,claude/custom-cuda-core-infra-6msg93)
# CCV_LOGDIR         where logs go; outside build/, which the gate clears
#                    (default ~/ccv-logs)

LOGDIR=${CCV_LOGDIR:-$HOME/ccv-logs}
mkdir -p "$LOGDIR"
STAMP=$(date -u +%Y%m%d-%H%M)
TRAILER=${CCV_TRAILER:-}

say() { printf '%s: %s\n' "$ME" "$*"; }
die() { printf '%s: %s\n' "$ME" "$1" >&2; exit "${2:-1}"; }

# The commit trailers, from the last commit that carries them, so a script's
# commit is signed as the session's own are.
trailers() {
  [ -n "$TRAILER" ] && { printf '%s\n' "$TRAILER"; return; }
  git log -50 --format=%B | grep -m1 '^Co-Authored-By:' || true
  git log -50 --format=%B | grep -m1 '^Claude-Session:' || true
}

clean_tree() {
  [ -z "$(git status --porcelain --untracked-files=no)" ] ||
    die "the working tree has uncommitted changes; commit them first"
}

# with_retry <cmd...>: a network command, retried at 2, 4, 8, 16 s.
with_retry() {
  local d
  for d in 2 4 8 16 0; do
    "$@" && return 0
    [ "$d" = 0 ] && return 1
    say "retrying in ${d}s: $*"; sleep "$d"
  done
}

branches() {
  [ -n "${CCV_PUSH_BRANCHES:-}" ] || die "set CCV_PUSH_BRANCHES (or --branches=a,b)"
  printf '%s\n' "$CCV_PUSH_BRANCHES" | tr ',' '\n' | sed '/^$/d'
}

# The release check (DA, 2026-12-02: the sweep integrator, SW): a scoped
# gate trusts what it pulled only because that came through the
# integrator's full clean gate, so a push must carry one of the latest
# CCV_RELEASE_LAG (default 2) release snapshots' source trees. Read from
# origin/release's own commit messages ("the source tree at <sha>"). No
# release yet passes. CCV_RELEASE_CHECK=0 turns it off, for the integrator's
# own sweep, which makes the release.
release_check() {
  local at=${PUSH_SHA:-HEAD} srcs
  [ "${CCV_RELEASE_CHECK:-1}" = 0 ] && return 0
  srcs=$(release_sources) || return 0
  [ -n "$(release_source)" ] && return 0
  die "$at carries none of the last ${CCV_RELEASE_LAG:-2} releases' source trees ($(echo $srcs | cut -c1-7)...): git merge origin/release's source first (git merge $(echo $srcs | awk '{print $1}'))"
}

# The last CCV_RELEASE_LAG releases' source commits, newest first, fetched
# where missing. Fails (no output) with no release branch or none named.
release_sources() {
  local srcs s
  with_retry git fetch -q origin release:refs/remotes/origin/release 2>/dev/null || true
  git rev-parse -q --verify refs/remotes/origin/release >/dev/null || return 1
  srcs=$(git log -"${CCV_RELEASE_LAG:-2}" --format=%B refs/remotes/origin/release |
         sed -n 's/.*the source tree at \([0-9a-f]\{40\}\).*/\1/p')
  [ -n "$srcs" ] || return 1
  for s in $srcs; do
    git cat-file -e "$s^{commit}" 2>/dev/null || with_retry git fetch -q origin "$s" 2>/dev/null || true
  done
  echo $srcs
}

# The newest of those that ${PUSH_SHA:-HEAD} carries, or nothing. The
# scoped gate's second base (Daniel, 2026-12-12): the integrator's full
# clean gate passed it, so a section whose inputs match it need not run
# again (tools/gate-scope.py, meet).
release_source() {
  local at=${PUSH_SHA:-HEAD} s
  for s in $(release_sources); do
    git merge-base --is-ancestor "$s" "$at" 2>/dev/null && { echo "$s"; return 0; }
  done
  return 0
}

# The release's every-branch check (make-release.sh, step 0): sets
# RB_UNMERGED to each remote branch with commits HEAD lacks, as "b(n)", but
# release ($1, the snapshot branch), gate-scratch/* and those in $2 (a comma
# list, --allow-unmerged). With $3, a file of "<remote ref> <sha>" lines (the
# tips the integrator's sweep fetched), a branch whose fetched tip HEAD
# carries, or that was made after the fetch, was pushed during the sweep:
# it goes to RB_MOVED, left to the next sweep, not RB_UNMERGED (SW-6: OA's
# push between daily-sweep's moved check and this one stopped SWEEP-2's
# release).
release_branches() {
  local snap=$1 allow=$2 fetched=${3:-} rb b n f
  RB_UNMERGED="" RB_MOVED=""
  for rb in $(git for-each-ref --format='%(refname:short)' refs/remotes/origin); do
    b=${rb#origin/}
    # gate-scratch/*: unverified commits and exports in transit, which the
    # sweep never merges (OI-102; DA, 2026-11-01), so they never block one
    # (OA, 2026-11-03).
    case "$b" in HEAD|origin|"$snap"|gate-scratch/*) continue ;; esac
    case ",$allow," in *",$b,"*) continue ;; esac
    n=$(git rev-list --count "HEAD..$rb")
    [ "$n" -gt 0 ] || continue
    if [ -n "$fetched" ]; then
      f=$(awk -v r="$rb" '$1 == r { print $2 }' "$fetched")
      if [ -z "$f" ] || git merge-base --is-ancestor "$f" HEAD 2>/dev/null; then
        RB_MOVED="$RB_MOVED $b"; continue
      fi
    fi
    RB_UNMERGED="$RB_UNMERGED $b($n)"
  done
}

# Every push branch must be an ancestor of the commit pushed ($PUSH_SHA, set
# where the gate ran; HEAD before that): a push never drops work.
ancestry() {
  local b at=${PUSH_SHA:-HEAD}
  with_retry git fetch -q origin $(branches | sed 's|.*|&:refs/remotes/origin/&|') 2>/dev/null ||
    with_retry git fetch -q origin || die "cannot fetch origin"
  for b in $(branches); do
    git rev-parse -q --verify "refs/remotes/origin/$b" >/dev/null || continue  # a new branch
    git merge-base --is-ancestor "origin/$b" "$at" ||
      die "origin/$b has commits $at lacks ($(git rev-list --count $at..origin/$b)); merge it first"
  done
}

# Pushes $PUSH_SHA, the commit the gate ran on, whatever HEAD is by now.
push_all() {
  local b at=${PUSH_SHA:?the gated commit}
  for b in $(branches); do
    with_retry git push -q origin "$at:refs/heads/$b" || die "push to $b failed"
    say "pushed $(git rev-parse --short "$at") to $b"
  done
}

# regen, then commit what it changed (DA, 2026-10-23).
regen_commit() {
  # The toolchain first (2026-12-12): with an older Yosys first on PATH, regen
  # failed deep in check-skel's trace-id probe, naming neither. 0.3 s.
  ./tools/check-toolchain.sh >"$LOGDIR/toolchain-$STAMP.log" 2>&1 ||
    die "the toolchain is not the pinned one: run ./tools/setup-toolchain.sh (log: $LOGDIR/toolchain-$STAMP.log)"
  ./tools/regen.sh >"$LOGDIR/regen-$STAMP.log" 2>&1 ||
    die "tools/regen.sh failed (log: $LOGDIR/regen-$STAMP.log)"
  local gen="sim/generated rtl/generated rtl/top test/top docs/payload-spec.md docs/trust-report.md docs/walkthrough.md"
  local changed
  changed=$(git status --porcelain -- $gen | cut -c4-)
  if [ -n "$changed" ]; then
    printf '%s
' "$changed" | xargs -r git add -A --
    git commit -q -F - <<MSG || die "cannot commit regen's output"
regen: generated files for $(git rev-parse --short HEAD)

$(trailers)
MSG
    say "committed regen's changes: $(git diff --stat HEAD~1 | tail -1)"
  fi
  clean_tree
}

# ccache's size limit, raised so one full gate's compiles fit (Daniel,
# 2026-12-15). At ccache's default 5 GB a gate's Verilator builds evicted the
# last gate's before anything reused them: 4.87 of 4.95 GiB in the cache had
# been touched in the last two hours, and every netlist harness and bench was
# a cold compile again. CCV_CCACHE_MAX_GB (default 12) is the target; the
# limit only rises, and never past what the disk holds with
# CCV_CCACHE_HEADROOM_GB (default 10) left for build/. Never fails the push.
ccache_size() {
  command -v ccache >/dev/null 2>&1 || return 0
  # The disk it leaves free is the gate's own need (tools/disk-preflight.py
  # need; AR 575, IN-99): at 10 GB it could grow into a gate's room.
  local want=${CCV_CCACHE_MAX_GB:-12} room=${CCV_CCACHE_HEADROOM_GB:-} cur used dir free cap
  [ -n "$room" ] || room=$(python3 tools/disk-preflight.py need --mode "${DISKMODE:-synth}" 2>/dev/null)
  [ -n "$room" ] || room=18
  cur=$(ccache --print-stats 2>/dev/null | awk '$1=="max_cache_size_kibibyte"{print $2}')
  used=$(ccache --print-stats 2>/dev/null | awk '$1=="cache_size_kibibyte"{print $2}')
  dir=$(ccache --get-config cache_dir 2>/dev/null)
  mkdir -p "$dir" 2>/dev/null
  free=$(df -Pk "$dir" 2>/dev/null | awk 'NR==2{print $4}')
  [ -n "$cur" ] && [ -n "$used" ] && [ -n "$free" ] || return 0
  # In KiB: the target, or what the cache holds plus the disk's spare room.
  cap=$(( want * 1000000000 / 1024 ))
  [ $(( used + free - room * 1000000000 / 1024 )) -lt "$cap" ] && cap=$(( used + free - room * 1000000000 / 1024 ))
  # By a whole GiB or more, so the disk's small changes never move it.
  if [ "$cap" -gt $(( cur + 1048576 )) ]; then
    ccache --max-size "$(( cap / 1024 ))Mi" >/dev/null 2>&1 &&
      say "ccache limit raised: $(( cur / 1048576 )) to $(( cap / 1048576 )) GiB"
  fi
  return 0
}

# Build products, minus the compiler snapshot and its fetch cache.
clear_build() {
  # The synthesis cache stays: the next scoped gate reuses it (OI-95). A
  # full gate clears it itself. build/.verilator stays with it: without the
  # record, tools/build-stamp.py clears all build/ but its KEEP, which once
  # took the cache too (DI-152).
  find build -mindepth 1 -maxdepth 1 ! -name compiler ! -name compiler.git ! -name synth-cache \
    ! -name .verilator -exec rm -rf {} + 2>/dev/null
  say "cleared build/ (kept compiler, compiler.git, synth-cache, .verilator)"
}
