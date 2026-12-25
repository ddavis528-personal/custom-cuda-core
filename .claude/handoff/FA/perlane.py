#!/usr/bin/env python3
"""Each lane as its own thread (a CPU's view of the same code): every active lane's
outcome predicted by the large predictor with that lane's own history; warm by difference.
Also the misses of the warp-level large predictor by PC."""
import sys, os, argparse, collections
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import predsim2 as P
from predsim import load
NS = argparse.Namespace
big = NS(base=12, hl=[4,8,16,32,64], ras=8, delay=0, loop=0, quiet=True, top=0, path=1, tbits=14, tag=12, local=16, lht=256, lpht=14)
def lanes(recs):
    out = []
    for (w, kind, op, pc, sz, mask, taken, target, imms) in recs:
        if kind != 'branchpred': continue
        for i in range(32):
            if (mask >> i) & 1:
                out.append((w * 32 + i, kind, op, pc, sz, 1, (taken >> i) & 1, target, imms))
    return out
res = []
for k in sys.argv[1:3]:
    m = P.run(lanes(load(k)), big); res.append(m)
r = res[0]['res'] - res[1]['res']; ok = res[0]['ok_hyb'] - res[1]['ok_hyb']
print('per-lane (CPU view), large: whole %.2f (%d lane-resolutions), warm %.2f (%d)' % (100.0 * res[0]['ok_hyb'] / res[0]['res'], res[0]['res'], 100.0 * ok / r, r))
m = P.run(load(sys.argv[1]), big)
pcs = sorted([k[1] for k in m if isinstance(k, tuple) and k[0] == 'x'], key=lambda p: -m[('x', p)])
tot = m['res'] - m['ok_hyb'] - m['ras_ok']
print('warp-level misses, whole run: %d of %d' % (tot, m['res']))
for p in pcs[:12]:
    print('  pc %#x: miss %d of %d, taken (uniform) %.1f%%' % (p - 0x1000 if p >= 0x1000 else p, m[('x', p)], m[('n', p)], 100.0 * m[('t', p)] / m[('n', p)]))
