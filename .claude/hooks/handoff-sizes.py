#!/usr/bin/env python3
"""Each agent's handoff, as a tree holds it: the front page's size and its
detail files (.claude/handoff/README.md; IN's daily report to Daniel on
IN-35, 2026-12-12). Reads only; prints one table.

    .claude/hooks/handoff-sizes.py [<rev>]     default HEAD; e.g. origin/release
"""
import json
import subprocess
import sys

rev = sys.argv[1] if len(sys.argv) > 1 else "HEAD"


def git(*a):
    return subprocess.run(["git", *a], capture_output=True, text=True)


agents = json.loads(git("show", f"{rev}:docs/register/roster.json").stdout)["agents"]
files = git("ls-tree", "-r", "-l", "--full-tree", rev, ".claude/handoff/").stdout.splitlines()
size = {}
for line in files:
    meta, path = line.split("\t", 1)
    size[path] = int(meta.split()[3])
rows = []
for p in sorted(k for k, v in agents.items() if v.get("session")):
    front = size.get(f".claude/handoff/{p}.md")
    detail = [k for k in size if k.startswith(f".claude/handoff/{p}/")]
    rows.append((p, front, len(detail), sum(size[k] for k in detail)))
print(f"handoffs at {git('rev-parse', '--short', rev).stdout.strip()}"
      " (front page reloaded after each compaction; README note at 8 KB)")
print(f"{'agent':6} {'front KB':>8} {'detail files':>12} {'detail KB':>9}  state")
for p, f, n, d in sorted(rows, key=lambda r: -(r[1] or 0)):
    state = "missing" if f is None else "tiered" if n else "not tiered"
    print(f"{p:6} {(f or 0) / 1024:8.1f} {n:12d} {d / 1024:9.1f}  {state}")
