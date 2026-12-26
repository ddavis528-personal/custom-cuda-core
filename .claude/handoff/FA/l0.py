#!/usr/bin/env python3
"""AR 616 (2): taken-control blocks by length, and an L0 next-block predictor's hit rate
on the short ones (per warp, LRU, keyed by block start PC). Warm region from --pc."""
import sys, json, glob, os, argparse, collections
ap = argparse.ArgumentParser(); ap.add_argument('k'); ap.add_argument('--pc', type=lambda x: int(x, 0))
a = ap.parse_args()
NS = (4, 8, 16, 32)
tot = collections.Counter()
for f in sorted(glob.glob(os.path.join(a.k, 'oracle*.jsonl'))):
    warm = {}; start = {}; n = {}; l0 = {N: {} for N in NS}; clock = 0
    for line in open(f):
        if '"pc"' not in line: continue
        r = json.loads(line); w = r.get('warp', 0); pc = r['pc']
        if a.pc is not None and pc == a.pc: warm[w] = True
        if w not in start: start[w] = pc; n[w] = 0
        n[w] += 1
        k = r['kind']
        taken = k in ('branch', 'return') or (k == 'branchpred' and r['taken'] and r['taken'] == r['mask'])
        if not taken: continue
        if a.pc is None or warm.get(w):
            ln = n[w]; tot['blocks'] += 1; tot['instrs'] += ln
            if ln <= 4:
                tot['short'] += 1; clock += 1
                for N in NS:
                    t = l0[N].setdefault(w, collections.OrderedDict()); key = start[w]
                    if key in t and t[key] == r.get('target'): tot[('hit', N)] += 1; t.move_to_end(key)
                    else:
                        t[key] = r.get('target'); t.move_to_end(key)
                        if len(t) > N: t.popitem(last=False)
        start[w] = r.get('target'); n[w] = 0
b = tot['blocks']
print('%s: warm taken blocks %d, mean %.1f instrs, short (<=4) %.1f%%; L0 hit on short: %s' % (
    os.path.basename(a.k), b, tot['instrs'] / max(b, 1), 100.0 * tot['short'] / max(b, 1),
    ' '.join('%d:%.1f%%' % (N, 100.0 * tot[('hit', N)] / max(tot['short'], 1)) for N in NS)))
