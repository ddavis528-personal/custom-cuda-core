#!/usr/bin/env bash
# A static snapshot of the repository, browsable on GitHub, WITH everything the
# build generates.
#
#   tools/make-release.sh [--branch=release] [--push] [--allow-unmerged=<b>,...]
#                         [--fetched=<file>]
#
# The development branch keeps generated files out of git on purpose: each has
# one source of truth in the repo, and a stale checked-in copy is a second
# truth that drifts. But some of them are the most readable form of a
# decision -- rtl/generated/ccv_interfaces.svh is where every channel's payload
# typedef lives -- and a reader on GitHub should not need a toolchain to see
# them. So a snapshot is a SEPARATE branch, never merged back:
#
#   - its tree is the source tree at one commit, exactly, plus every generated
#     file at its real path (rtl/generated/, sim/generated/), so the snapshot
#     reads and builds as the real tree does;
#   - plus curated build artifacts under release/: the gate log, each
#     kernel's run summary, its event trace and both Perfetto views, the C++
#     wiring dump. An allowlist with a size cap, not the build directory,
#     which is ~400 MB of Verilator objects;
#   - plus SNAPSHOT.md: the source commit, the date, the tool versions, the
#     gate result, and a sha256 manifest of everything under release/.
#
# Each snapshot is one commit on the release branch, whose parent is the
# previous snapshot, so the branch reads as a history of releases. It is
# tagged snapshot-<date>-<sha7> locally, and --push tries the tag too, but the
# commit is the identity: nothing depends on the tag reaching the remote. The gate must pass: a snapshot of a red tree
# would be the one copy people read without the gate beside it.
#
# Requires a clean working tree (the snapshot must BE a commit), and makes the
# commit locally; --push publishes the branch and the tag.
set -uo pipefail
cd "$(dirname "$0")/.."
R=$(pwd)
BRANCH=release
PUSH=0
ALLOW=""
FETCHED=""
for a in "$@"; do
  case "$a" in
    --branch=*) BRANCH=${a#--branch=} ;;
    --push)     PUSH=1 ;;
    --allow-unmerged=*) ALLOW=${a#--allow-unmerged=} ;;
    # The tips the integrator's sweep fetched (daily-sweep.sh --integrator):
    # a branch pushed since then is left to the next sweep (SW-6).
    --fetched=*) FETCHED=${a#--fetched=} ;;
    *) echo "usage: $0 [--branch=<name>] [--push] [--allow-unmerged=<b>,...] [--fetched=<file>]" >&2; exit 2 ;;
  esac
done
# Room for the run, before it detaches (tools/disk-preflight.py; Daniel,
# 2026-12-16): refused at once, not hours in. verify.sh checks again, after
# regen and the cache fetch.
python3 tools/disk-preflight.py check --mode "full" || exit 1
# A long run never runs under its caller (tools/detach.sh; DA, 2026-11-13):
# it detaches and returns; tools/gate-wait.sh waits for it.
. "$(dirname "$0")/detach.sh"; ccv_detach "$0" "$@"

MAXFILE=$((5 * 1024 * 1024))       # no single artifact above 5 MB
MAXTOTAL=$((25 * 1024 * 1024))     # nor all of release/ above 25 MB

ME=make-release
. "$(dirname "$0")/push-lib.sh"
die() { echo "make-release: $*" >&2; exit 1; }

[ -z "$(git status --porcelain --untracked-files=no)" ] ||
  die "the working tree has uncommitted changes; a snapshot must be a commit"
SHA=$(git rev-parse HEAD)
SHA7=$(git rev-parse --short=7 HEAD)
SRCBRANCH=$(git rev-parse --abbrev-ref HEAD)
DATE=$(date -u +%Y-%m-%d)
TAG="snapshot-$DATE-$SHA7"
git rev-parse -q --verify "refs/tags/$TAG" >/dev/null &&
  die "$TAG exists: this commit has been snapshotted today already"

# -- 0. every branch's work is in it --------------------------------------
# A snapshot is what readers take for the project's state, so it must carry
# every session's pushed work, not one branch's (DA, 2026-10-24: OI's renames
# were on its own branch, and the snapshot showed the nets it had fixed). Any
# remote branch with a commit this one lacks refuses it, by name and count;
# merge them first. --allow-unmerged=<branch>,... names one left out on purpose.
git fetch -q origin 2>/dev/null || die "cannot fetch origin to check its branches"
[ -z "$FETCHED" ] || [ -f "$FETCHED" ] || die "--fetched=$FETCHED: no such file"
release_branches "$BRANCH" "$ALLOW" "$FETCHED"
[ -z "$RB_MOVED" ] || echo "make-release: moved since the sweep's fetch, left to the next sweep:$RB_MOVED"
[ -z "$RB_UNMERGED" ] ||
  die "branches with commits this one lacks:$RB_UNMERGED -- merge them (or --allow-unmerged=<branch>,...)"

# -- 1. the gate, on exactly this commit -----------------------------------
echo "make-release: running the gate on $SRCBRANCH@$SHA7"
# The log lives outside build/: verify.sh clears build/ when another
# Verilator made it, which unlinked a log written there, and the snapshot
# then shipped no verify.log and an empty Gate line (7a22ed3).
LOGDIR=$(mktemp -d) && [ -d "$LOGDIR" ] || die "mktemp failed"
VLOG="$LOGDIR/release-verify.log"
T0=$SECONDS
VRC=0; ./tools/verify.sh >"$VLOG" 2>&1 || VRC=$?
# The sweep's gate is this one: its record too, green or red (Daniel,
# 2026-12-19, gate records). It waits in the git common dir, as a push's
# does, and the sweeper's next gate-push commits it. Never fails the release.
python3 tools/gate-times.py record "$VLOG" --wall $((SECONDS - T0)) \
  --branch "$SRCBRANCH" >/dev/null 2>&1 || true
if [ "$VRC" != 0 ]; then
  tail -5 "$VLOG" >&2
  cp "$VLOG" build/release-verify.log 2>/dev/null || true
  die "tools/verify.sh failed; no snapshot of a red tree (log: build/release-verify.log)"
fi
GATE=$(grep -A1 '== result ==' "$VLOG" | tail -1 | xargs)
# A resumed gate (verify.sh --resume after a restart, IS-27) is every section
# on this commit and tree, every netlist this gate's own: it reads RESUMED
# PASS and names how many sections it carried over.
case "$GATE" in PASS|"RESUMED PASS ("*) ;; *) false ;; esac || die "the gate's log has no PASS result (read: '$GATE'); no snapshot without its record"
echo "make-release: gate $GATE on $SHA7 (its log ships as release/verify.log)"

# -- 2. the artifacts that are not already built by the gate ---------------
# Every S1 kernel's trace and both Perfetto views, not only vadd's.
SKEL=build/skel/ccv-skel
[ -x "$SKEL" ] || die "no $SKEL after the gate"
KERNELS=$(ls -d test/kernels/*/ | xargs -n1 basename)
for k in $KERNELS; do
  "$SKEL" --kernel "build/oracle/$k/oracle.jsonl" --trace "build/rel_$k.ccvtrace" \
    >"build/rel_$k.log" 2>&1 || die "kernel $k did not run clean"
  python3 tools/trace2perfetto.py "build/rel_$k.ccvtrace" --by=instr \
    -o "build/rel_$k.by_instr.json" >/dev/null || die "Perfetto view of $k failed"
  python3 tools/trace2perfetto.py "build/rel_$k.ccvtrace" \
    -o "build/rel_$k.by_unit.json" >/dev/null || die "Perfetto view of $k failed"
done
"$SKEL" --dump-wiring build/rel_wiring.txt >/dev/null || die "wiring dump failed"

# -- 3. stage the tree -------------------------------------------------------
STAGE=$(mktemp -d) && [ -d "$STAGE" ] || die "mktemp failed"
WT=$(mktemp -d) && [ -d "$WT" ] || die "mktemp failed"
trap 'rm -rf "$STAGE" "$LOGDIR"; git worktree remove --force "$WT" >/dev/null 2>&1; rm -rf "$WT"' EXIT
git archive "$SHA" | tar -x -C "$STAGE"
for d in rtl/generated sim/generated; do
  mkdir -p "$STAGE/$d"
  cp -p "$d"/* "$STAGE/$d/"
done
A="$STAGE/release"
mkdir -p "$A/kernels"
cp "$VLOG" "$A/verify.log" || die "cannot copy the gate's log"
cp build/rel_wiring.txt "$A/wiring.txt"
# A Perfetto view over 64 KiB ships gzipped (ui.perfetto.dev opens .json.gz
# as it is): a long kernel's views run to megabytes of repetitive JSON and
# compress about fifty-fold, and the per-file cap stays as it is. At 1 MB
# the views just under it shipped raw and took release/ past its 25 MB cap
# (2026-10-25, 27.1 MB with callret, divchw, narrowadd and sized added).
view() {
  if [ "$(stat -c %s "$1")" -gt $((64 * 1024)) ]; then
    gzip -9c "$1" >"$2.gz"
  else
    cp "$1" "$2"
  fi
}
for k in $KERNELS; do
  cp "build/rel_$k.log" "$A/kernels/$k.log"
  cp "build/oracle/$k/oracle.jsonl" "$A/kernels/$k.oracle.jsonl"
  # The trace too, over 64 KiB, gzipped (about fourteen-fold): stream's
  # raw traces took release/ to 26.5 MB on 11-30; tools/compare-traces.py
  # reads a .ccvtrace.gz as it is.
  view "build/rel_$k.ccvtrace" "$A/kernels/$k.ccvtrace"
  for v in by_instr by_unit; do view "build/rel_$k.$v.json" "$A/kernels/$k.$v.json"; done
  # The same kernel with every block SV-hosted (tools/check-sv-hosted.sh).
  cp "build/svh_sv_$k.log" "$A/kernels/$k.sv-hosted.log" ||
    die "no SV-hosted run of $k after the gate"
done
big=$(find "$A" -type f -size +"$MAXFILE"c)
[ -z "$big" ] || die "artifact over the $((MAXFILE / 1024 / 1024)) MB cap: $big"
total=$(du -sb "$A" | cut -f1)
[ "$total" -le "$MAXTOTAL" ] || die "release/ is $total bytes, over the cap"

ver() { "$@" 2>&1 | head -1; }
{
  echo "# Snapshot $TAG"
  echo
  echo "**A generated, read-only snapshot. Do not edit or merge it.** The source"
  echo "is \`$SRCBRANCH\` at \`$SHA\`, and this branch is rebuilt from source by"
  echo "\`tools/make-release.sh\`; nothing here flows back."
  echo
  echo "**Start with [\`docs/walkthrough.md\`](docs/walkthrough.md):** one kernel"
  echo "through the whole machine, every listing generated from this tree."
  echo
  echo "What is here beyond the source tree at that commit:"
  echo
  echo "- **Generated files, at their real paths:** \`rtl/generated/\` (interface"
  echo "  typedefs in \`ccv_interfaces.svh\`, parameter packages, the checker"
  echo "  bank, event ids) and \`sim/generated/\`. On the development branch"
  echo "  these are build products and gitignored."
  echo "- **\`release/\`:** the gate log (\`verify.log\`), the C++ skeleton's"
  echo "  wiring dump, and for each S1 kernel its run summary, event trace"
  echo "  (\`.ccvtrace\`) and two Perfetto views -- open the \`.json\` files at"
  echo "  https://ui.perfetto.dev; a view over 1 MB ships as \`.json.gz\`, which"
  echo "  the UI opens as it is -- and the ccv-sim oracle record it ran"
  echo "  against, generated from the pinned compiler snapshot, and the"
  echo "  same kernel's run with every block hosted by the SV top"
  echo "  (\`.sv-hosted.log\`)."
  echo
  echo "| | |"
  echo "|---|---|"
  echo "| Source | \`$SRCBRANCH\` @ \`$SHA\` |"
  echo "| Built | $DATE (UTC) |"
  echo "| Gate | \`tools/verify.sh\`: $GATE |"
  echo "| Compiler snapshot | custom-cuda-complier \`release\` @ \`$(sed -n 's/^commit=//p' tools/compiler.lock)\` (source \`$(sed -n 's/^source=//p' tools/compiler.lock)\`) |"
  echo "| Verilator | $(ver verilator --version) |"
  echo "| Icarus | $(ver iverilog -V) |"
  echo "| Yosys | $(ver yosys -V) |"
  echo
  echo "## Kernels"
  echo
  echo "| Kernel | Result |"
  echo "|---|---|"
  for k in $KERNELS; do
    echo "| \`$k\` | \`$(grep '^KERNEL' "build/rel_$k.log" | sed 's/^KERNEL //')\` |"
  done
  echo
  echo "## Manifest of release/"
  echo
  echo '```'
  (cd "$STAGE" && find release -type f | sort | xargs sha256sum)
  echo '```'
} >"$STAGE/SNAPSHOT.md"

# -- 4. commit it on the release branch --------------------------------------
# The parent is the release branch as the remote holds it now, fetched
# here, not before the gate: another agent's snapshot may have landed while
# ours gated (OA-332, fe459dc then 70ccdf7). A local branch that only lags
# the remote's is stale and passed over; one with snapshots the remote lacks
# (a local-only run) stays the parent, so those are kept.
git fetch -q origin "$BRANCH" 2>/dev/null || true
LOCALREL=$(git rev-parse -q --verify "refs/heads/$BRANCH" || true)
REMOTEREL=$(git rev-parse -q --verify "refs/remotes/origin/$BRANCH" || true)
if [ -n "$REMOTEREL" ] && { [ -z "$LOCALREL" ] ||
     ! git merge-base --is-ancestor "$REMOTEREL" "$LOCALREL"; }; then
  [ -z "$LOCALREL" ] || git merge-base --is-ancestor "$LOCALREL" "$REMOTEREL" ||
    die "local $BRANCH and origin/$BRANCH have diverged; reconcile them first"
  PARENT=$REMOTEREL
else
  PARENT=$LOCALREL
fi
rm -rf "$WT"
git worktree add --detach "$WT" "$SHA" >/dev/null 2>&1 || die "worktree failed"
(
  cd "$WT" || exit 1
  # The snapshot's tree is exactly the stage: clear the checkout, copy in.
  git rm -rq --cached . >/dev/null
  find . -mindepth 1 -maxdepth 1 ! -name .git -exec rm -rf {} +
  cp -a "$STAGE"/. .
  git add -A -f .
  TREE=$(git write-tree)
  MSG=$(printf 'Snapshot of %s@%s\n\nGenerated by tools/make-release.sh: the source tree at %s,\nits generated files, and the build artifacts under release/.\nRead-only; never merged back.\n' "$SRCBRANCH" "$SHA7" "$SHA")
  if [ -n "$PARENT" ]; then
    NEW=$(git commit-tree "$TREE" -p "$PARENT" -m "$MSG")
  else
    NEW=$(git commit-tree "$TREE" -m "$MSG")
  fi
  git update-ref "refs/heads/$BRANCH" "$NEW"
  git tag "$TAG" "$NEW"
) || die "commit failed"

NFILES=$(git ls-tree -r --name-only "$BRANCH" | wc -l)
echo "make-release: $TAG on branch $BRANCH ($NFILES files, release/ $((total / 1024)) KB)"
if [ "$PUSH" = 1 ]; then
  git push -u origin "$BRANCH" || die "push of $BRANCH failed; the snapshot is local"
  echo "make-release: pushed $BRANCH ($(git rev-parse --short "$BRANCH"))"
  # The tag is a convenience. A snapshot is identified by its commit on the
  # branch -- its message and SNAPSHOT.md name the source -- so nothing may
  # depend on the tag. Some remotes refuse tag pushes by policy (this
  # project's sandbox does, with a 403); that is reported, once, not retried.
  if git push origin "refs/tags/$TAG" >/dev/null 2>&1; then
    echo "make-release: pushed $TAG"
  else
    echo "make-release: the remote refused $TAG; it is local only (push it from" \
         "a machine whose remote accepts tags)"
  fi
else
  echo "make-release: local only; publish with: git push -u origin $BRANCH && git push origin $TAG"
fi
