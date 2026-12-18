#!/usr/bin/env python3
"""Seed build/synth-cache from the newest release's clean gate (DI-152).

    tools/cache-fetch.py              fetch and merge, if there is a newer one
    tools/cache-fetch.py --prune      cap the cache at CCV_SYNTH_CACHE_MAX_GB
    tools/cache-fetch.py --plan       the GB a fetch and prune would add now
    tools/cache-fetch.py --selftest   the checks' negative controls, offline

GitHub's CI runs the full clean gate on every push to `release` and then
publishes that gate's build/synth-cache (tools/cache-publish.sh) as an asset
of the GitHub release `synth-cache`: synth-cache-<commit>.tgz and its .sha256.
A session's scoped gate re-synthesises only what its change touches if its
cache already holds the rest, and before this a fresh container held none
of it: every heavy unit was synthesised again (DI's DCU-only gate, check-cg
7,579 s). tools/gate-push.sh runs this before a scoped gate; a full gate
clears the cache and never runs it.

What it takes, and what it refuses:
  - the newest asset whose <commit> is on origin/release, the commit CI
    gated (a session cannot write releases, so only CI or Daniel can);
  - only if its sha256 matches the published one (the .sha256 asset, and
    GitHub's own digest when it gives one);
  - only an archive whose every member is a regular file named as the cache
    names its entries (build/synth-cache/[abc-]<sha256>.json|blif|log):
    nothing else is written, and nothing outside the cache;
  - never over a local entry: an entry is content-keyed (check-cg.py's
    synth_key, root-relative), so the same key is the same netlist, and the
    local one stays.
Nothing here can fail a gate: no network, no asset, no space, a bad
checksum or a bad member each print why and leave the cache as it was, and
the gate synthesises what it lacks, as before. CCV_CACHE_FETCH=0 skips it.

--prune: the cache only grows (each release's archive adds what changed,
each scoped gate its own netlists), so before a scoped gate gate-push
removes the least recently used entries until it is within
CCV_SYNTH_CACHE_MAX_GB (default 6; a clean gate's is about 3). A hit
refreshes its entry's mtime (check-cg.py, check-ngd.py), so the units a
session works on stay. It runs only between gates, never beside one.

--plan (AR 575, IN-99): prints, in GB, how much the cache would grow if
the fetch and the prune ran now: the newest asset's unpacked size
(UNPACK times the archive) on top of the cache, capped as the prune caps
it, less what the cache holds now; 0 when the asset is already merged,
there is none, or the network fails. gate-push's disk preflight adds it to
the run's need (tools/disk-preflight.py check --extra-gb), so a seed that
would leave too little room for the gate is refused before it is fetched.
"""
import hashlib
import io
import json
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CACHE = os.path.join(ROOT, "build", "synth-cache")
MARK = ".release"           # the asset this cache last merged
TAG = "synth-cache"
ASSET_RE = re.compile(r"^synth-cache-([0-9a-f]{40})\.tgz$")
MEMBER_RE = re.compile(r"^build/synth-cache/(abc-)?[0-9a-f]{64}\.(json|blif|log)$")
# An archive unpacks to about sixteen times its size; keep this much beside.
SPARE = 2 << 30
# --plan's estimate: SWEEP-12's 244 MB archive took 4.7 GB of disk (AR 575).
UNPACK = 20


def say(msg):
    print("  cache-fetch: " + msg)


def sh(cmd, **kw):
    return subprocess.run(cmd, capture_output=True, text=True, cwd=ROOT, **kw)


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for b in iter(lambda: fh.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def install(archive, want, dest, name):
    """Merge `archive` into `dest` if its sha256 is `want` and every member is
    a cache entry. Returns (entries added, None) or (0, why refused)."""
    got = sha256(archive)
    if got != want:
        return 0, "sha256 %s, published %s" % (got[:12], want[:12])
    try:
        tf = tarfile.open(archive, "r:gz")
        members = tf.getmembers()
    except (tarfile.TarError, OSError, EOFError) as e:
        return 0, "not a gzip tar: %s" % e
    files = []
    for m in members:
        if m.isdir() and m.name.rstrip("/") in ("build", "build/synth-cache"):
            continue
        if not m.isreg() or not MEMBER_RE.match(m.name):
            return 0, "member %r is not a cache entry" % m.name
        files.append(m)
    os.makedirs(dest, exist_ok=True)
    added = 0
    now = time.time()
    for m in files:
        out = os.path.join(dest, os.path.basename(m.name))
        if os.path.exists(out):
            continue
        src = tf.extractfile(m)
        with open(out + ".fetch", "wb") as fh:
            shutil.copyfileobj(src, fh)
        # The entry keeps CI's mtime (its last use there), never later than
        # now: --prune ranks by mtime, and a fetched entry stamped now
        # outranked the gate's own newer work, so an archive no unit could
        # hit (an older toolchain's) evicted it (MI-192).
        t = min(m.mtime, now)
        os.utime(out + ".fetch", (t, t))
        os.replace(out + ".fetch", out)
        added += 1
    tf.close()
    with open(os.path.join(dest, MARK), "w") as fh:
        fh.write(name + "\n")
    return added, None


ENTRY_RE = re.compile(r"^(abc-)?[0-9a-f]{64}\.(json|blif|log)$")
DEFAULT_MAX_GB = 6


def prune(dest, cap):
    """Remove the least recently used entries of `dest` (by mtime) until its
    entries total at most `cap` bytes; an ABC map's .blif and .log go
    together. Returns (entries removed, bytes left)."""
    groups = {}
    for f in os.listdir(dest) if os.path.isdir(dest) else []:
        if not ENTRY_RE.match(f):
            continue
        p = os.path.join(dest, f)
        st = os.stat(p)
        g = groups.setdefault(f.rsplit(".", 1)[0], [0, 0.0, []])
        g[0] += st.st_size
        g[1] = max(g[1], st.st_mtime)
        g[2].append(p)
    total = sum(g[0] for g in groups.values())
    gone = 0
    for key, (size, _, paths) in sorted(groups.items(), key=lambda kv: kv[1][1]):
        if total <= cap:
            break
        for p in paths:
            os.remove(p)
            gone += 1
            if os.path.exists(p + ".lock"):
                os.remove(p + ".lock")
        total -= size
    return gone, total


def prune_main():
    gb = float(os.environ.get("CCV_SYNTH_CACHE_MAX_GB", DEFAULT_MAX_GB))
    gone, left = prune(CACHE, int(gb * (1 << 30)))
    say("cache %.1f GB of %.1f GB%s" % (left / (1 << 30), gb,
        ", %d least recently used entries removed" % gone if gone else ""))
    return 0


def repo():
    if os.environ.get("CCV_GH_REPO"):
        return os.environ["CCV_GH_REPO"]
    url = sh(["git", "remote", "get-url", "origin"]).stdout.strip()
    m = re.search(r"([^/:]+)/([^/]+?)(\.git)?$", url)
    return "%s/%s" % (m.group(1), m.group(2)) if m else None


def newest():
    """(slug, asset, assets by name, None), or a reason as the last item
    when there is nothing to fetch."""
    slug = repo()
    if not slug or not shutil.which("gh"):
        return slug, None, {}, "no cache fetched: no gh or no GitHub remote"
    r = sh(["gh", "api", "repos/%s/releases/tags/%s" % (slug, TAG)])
    if r.returncode:
        return slug, None, {}, "no cache fetched: no release %s yet (%s)" % (TAG, r.stderr.strip()[:80])
    assets = json.loads(r.stdout).get("assets", [])
    byname = {a["name"]: a for a in assets}
    sh(["git", "-c", "fetch.showForcedUpdates=false", "fetch", "-q", "origin", "release"])
    cands = []
    for a in assets:
        m = ASSET_RE.match(a["name"])
        if not m or a["name"] + ".sha256" not in byname:
            continue
        if sh(["git", "merge-base", "--is-ancestor", m.group(1), "origin/release"]).returncode:
            continue
        cands.append(a)
    if not cands:
        return slug, None, byname, "no cache fetched: no asset of a commit on origin/release"
    a = max(cands, key=lambda x: x["created_at"])
    try:
        have = open(os.path.join(CACHE, MARK)).read().strip()
    except OSError:
        have = ""
    if have == a["name"]:
        return slug, a, byname, "already merged %s" % a["name"]
    return slug, a, byname, None


def cache_bytes(dest):
    return sum(os.path.getsize(os.path.join(dest, f)) for f in os.listdir(dest)
               if ENTRY_RE.match(f)) if os.path.isdir(dest) else 0


def growth(cur, archive, cap):
    """Bytes the cache grows by: the archive unpacked on top, the prune's cap
    applied after, never less than nothing (the prune runs either way)."""
    if not archive:
        return 0
    return max(0, min(cur + UNPACK * archive, max(cur, cap)) - cur)


def plan_main():
    if os.environ.get("CCV_CACHE_FETCH", "1") == "0":
        print(0)
        return 0
    try:
        _, a, _, why = newest()
    except Exception:          # the network or gh: no seed, no room needed
        a, why = None, "error"
    cap = int(float(os.environ.get("CCV_SYNTH_CACHE_MAX_GB", DEFAULT_MAX_GB)) * (1 << 30))
    g = growth(cache_bytes(CACHE), a["size"] if a and not why else 0, cap)
    print("%.1f" % (g / 1e9))
    return 0


def fetch():
    if os.environ.get("CCV_CACHE_FETCH", "1") == "0":
        say("skipped (CCV_CACHE_FETCH=0)")
        return 0
    slug, a, byname, why = newest()
    if why:
        say(why)
        return 0
    os.makedirs(CACHE, exist_ok=True)
    free = shutil.disk_usage(CACHE).free
    if free < 16 * a["size"] + SPARE:
        say("no cache fetched: %d MB free, %s needs about %d MB"
            % (free >> 20, a["name"], (16 * a["size"] + SPARE) >> 20))
        return 0
    side = sh(["gh", "api", "-H", "Accept: application/octet-stream",
               "repos/%s/releases/assets/%d" % (slug, byname[a["name"] + ".sha256"]["id"])])
    want = side.stdout.split()[0] if side.returncode == 0 and side.stdout.split() else ""
    if not re.fullmatch(r"[0-9a-f]{64}", want):
        say("no cache fetched: %s.sha256 unreadable" % a["name"])
        return 0
    dig = a.get("digest") or ""
    if dig.startswith("sha256:") and dig[7:] != want:
        say("no cache fetched: GitHub's digest of %s is not its .sha256" % a["name"])
        return 0
    tmp = tempfile.mkdtemp(dir=os.path.join(ROOT, "build"))
    try:
        arc = os.path.join(tmp, a["name"])
        with open(arc, "wb") as fh:
            d = subprocess.run(["gh", "api", "-H", "Accept: application/octet-stream",
                                "repos/%s/releases/assets/%d" % (slug, a["id"])],
                               stdout=fh, stderr=subprocess.PIPE, cwd=ROOT)
        if d.returncode:
            say("no cache fetched: download of %s failed (%s)"
                % (a["name"], d.stderr.decode(errors="replace").strip()[:80]))
            return 0
        n, why = install(arc, want, CACHE, a["name"])
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    if why:
        say("refused %s: %s; the cache is as it was" % (a["name"], why))
    else:
        say("merged %s: %d entries added (%d MB archive)" % (a["name"], n, a["size"] >> 20))
    return 0


def selftest():
    bad = []
    t = tempfile.mkdtemp()
    try:
        def arch(name, members):
            p = os.path.join(t, name)
            with tarfile.open(p, "w:gz") as tf:
                for mn, data in members:
                    f = os.path.join(t, "blob")
                    open(f, "wb").write(data)
                    tf.add(f, arcname=mn)
            return p
        k1, k2 = "a" * 64, "b" * 64
        good = arch("good.tgz", [("build/synth-cache/%s.json" % k1, b"new1"),
                                 ("build/synth-cache/abc-%s.blif" % k2, b"new2")])
        dest = os.path.join(t, "cache")
        os.makedirs(dest)
        open(os.path.join(dest, k1 + ".json"), "w").write("local")
        # 1. A good archive merges, and a local entry stays as it was.
        n, why = install(good, sha256(good), dest, "good")
        if why or n != 1:
            bad.append("a good archive did not merge (%s, %d added)" % (why, n))
        if open(os.path.join(dest, k1 + ".json")).read() != "local":
            bad.append("a fetched entry overwrote a local one")
        if open(os.path.join(dest, MARK)).read().strip() != "good":
            bad.append("the merged asset was not recorded")
        # 1b. A fetched entry keeps the archive's mtime, so a local entry
        #     used since outlives it under the cap (MI-192).
        k3, k4 = "f" * 64, "9" * 64
        p = os.path.join(t, "old.tgz")
        with tarfile.open(p, "w:gz") as tf:
            ti = tarfile.TarInfo("build/synth-cache/%s.json" % k3)
            ti.size, ti.mtime = 100, 5000
            tf.addfile(ti, io.BytesIO(b"o" * 100))
        d1 = os.path.join(t, "c1b")
        os.makedirs(d1)
        open(os.path.join(d1, k4 + ".json"), "wb").write(b"l" * 100)
        os.utime(os.path.join(d1, k4 + ".json"), (9000, 9000))
        install(p, sha256(p), d1, "old")
        prune(d1, 150)
        if sorted(f for f in os.listdir(d1) if f != MARK) != [k4 + ".json"]:
            bad.append("a fetched entry outranked a local one used since (%s)"
                       % sorted(os.listdir(d1)))
        # 2. A checksum other than the published one: nothing written.
        d2 = os.path.join(t, "c2")
        n, why = install(good, "0" * 64, d2, "x")
        if not why or os.path.exists(d2):
            bad.append("an archive with the wrong sha256 was merged")
        # 3. A member outside the cache, or not named as an entry: refused whole.
        for nm, mem in (("trav.tgz", "build/synth-cache/../../tools/x.py"),
                        ("name.tgz", "build/synth-cache/net.json"),
                        ("abs.tgz", "/tmp/%s.json" % k1)):
            p = arch(nm, [("build/synth-cache/%s.json" % k2, b"ok"), (mem, b"evil")])
            d3 = os.path.join(t, "c3_" + nm)
            n, why = install(p, sha256(p), d3, nm)
            if not why or (os.path.isdir(d3) and os.listdir(d3)):
                bad.append("an archive with member %r was merged" % mem)
        # 4. Not an archive at all.
        junk = os.path.join(t, "junk.tgz")
        open(junk, "wb").write(b"not gzip")
        n, why = install(junk, sha256(junk), os.path.join(t, "c4"), "junk")
        if not why:
            bad.append("a file that is no archive was merged")
        # 5. Prune: over the cap, the least recently used go first, an ABC
        #    map's .blif and .log together, and a recent entry stays.
        pd = os.path.join(t, "prune")
        os.makedirs(pd)
        ents = [("c" * 64 + ".json", 100), ("abc-" + "d" * 64 + ".blif", 60),
                ("abc-" + "d" * 64 + ".log", 40), ("e" * 64 + ".json", 100)]
        for i, (f, n) in enumerate(ents):
            open(os.path.join(pd, f), "wb").write(b"x" * n)
            os.utime(os.path.join(pd, f), (1000 + i, 1000 + i))
        open(os.path.join(pd, ".release"), "w").write("keep\n")
        gone, left = prune(pd, 200)
        have = sorted(os.listdir(pd))
        if have != sorted([".release", "abc-" + "d" * 64 + ".blif", "abc-" + "d" * 64 + ".log",
                           "e" * 64 + ".json"]) or left != 200:
            bad.append("prune kept %s (%d bytes), not the newest within the cap" % (have, left))
        gone, left = prune(pd, 10 << 30)
        if gone:
            bad.append("prune removed entries under the cap")
        # 6. --plan's growth (AR 575): a seed to come counts its unpacked size,
        #    within the prune's cap; none to come, or a full cache, counts 0.
        G = 1 << 30
        if growth(0, 244 << 20, 6 * G) != UNPACK * (244 << 20):
            bad.append("an empty cache's seed does not count its unpacked size")
        if growth(4 * G, 244 << 20, 6 * G) != 2 * G:
            bad.append("a seed past the prune's cap counts more than the cap allows")
        if growth(4 * G, 0, 6 * G) != 0:
            bad.append("no seed to come still counts room")
        if growth(7 * G, 244 << 20, 6 * G) != 0:
            bad.append("a cache over its cap counts room for a seed")
        cb = os.path.join(t, "cb")
        os.makedirs(cb)
        open(os.path.join(cb, "f" * 64 + ".json"), "wb").write(b"x" * 300)
        open(os.path.join(cb, ".release"), "w").write("x" * 50)
        if cache_bytes(cb) != 300:
            bad.append("cache_bytes counts what is not an entry")
    finally:
        shutil.rmtree(t)
    for x in bad:
        sys.stderr.write("cache-fetch selftest: %s\n" % x)
    if not bad:
        print("  a fetched synthesis cache merges only when whole and checked (14 controls)")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(selftest() if "--selftest" in sys.argv
             else prune_main() if "--prune" in sys.argv
             else plan_main() if "--plan" in sys.argv else fetch())
