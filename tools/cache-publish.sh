#!/usr/bin/env bash
# Publish build/synth-cache after CI's clean gate on `release` (DI-152).
#
#   tools/cache-publish.sh        (CI only: needs GH_TOKEN with contents: write)
#
# .github/workflows/ci.yml runs this after tools/verify.sh passes on a push
# to release. The full gate cleared the cache first, so it holds exactly
# that gate's netlists and ABC maps. It goes up as synth-cache-<commit>.tgz
# with a .sha256 beside it, on the GitHub release `synth-cache` (made on
# first use), and only the newest KEEP archives stay. tools/cache-fetch.py
# seeds a session's cache from it. A session cannot write releases (the
# platform refuses it), which is why CI publishes: what a session fetches
# was made by the clean gate on a clean machine.
set -euo pipefail
cd "$(dirname "$0")/.."
KEEP=2
SHA=$(git rev-parse HEAD)
NAME="synth-cache-$SHA.tgz"
[ -d build/synth-cache ] || { echo "cache-publish: no build/synth-cache" >&2; exit 1; }
OUT=$(mktemp -d)
# Only the entries cache-fetch.py accepts: no locks, no .gate marker.
(cd build/synth-cache && find . -maxdepth 1 -type f \
   -regextype posix-extended -regex '\./(abc-)?[0-9a-f]{64}\.(json|blif|log)' -printf '%f\n') |
  sed 's#^#build/synth-cache/#' | sort >"$OUT/list"
N=$(wc -l <"$OUT/list")
[ "$N" -gt 0 ] || { echo "cache-publish: the cache is empty" >&2; exit 1; }
tar -czf "$OUT/$NAME" -T "$OUT/list"
(cd "$OUT" && sha256sum "$NAME" | cut -d' ' -f1 >"$NAME.sha256")
gh release view synth-cache >/dev/null 2>&1 ||
  gh release create synth-cache --prerelease --latest=false --target release \
    --title "Synthesis cache" \
    --notes "build/synth-cache of CI's clean gate on release, one archive per gated commit. Written by tools/cache-publish.sh; read by tools/cache-fetch.py. Not a release of the design."
gh release upload synth-cache "$OUT/$NAME" "$OUT/$NAME.sha256" --clobber
echo "cache-publish: $NAME, $N entries, $(du -m "$OUT/$NAME" | cut -f1) MB"
# Prune: the newest KEEP archives and their checksums stay.
REPO=${GITHUB_REPOSITORY:?}
gh api "repos/$REPO/releases/tags/synth-cache" --jq \
  '[.assets[] | select(.name|test("^synth-cache-[0-9a-f]{40}\\.tgz$"))] | sort_by(.created_at) | reverse | .['"$KEEP"':][] | .name' |
while read -r old; do
  gh release delete-asset synth-cache "$old" -y && gh release delete-asset synth-cache "$old.sha256" -y || true
  echo "cache-publish: pruned $old"
done
rm -rf "$OUT"
