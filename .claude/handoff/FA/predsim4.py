#!/usr/bin/env python3
"""AR 606: for each kernel with divergent outcomes, the mispredict_div share
and predict-correct under the large predictor with each PF-72 rung, cold
(one pass) and warm (the second of two passes)."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import predsim2 as P
from predsim import load
import argparse
big = argparse.Namespace(base=12,tbits=14,tag=12,hl=[4,8,16,32,64],ras=8,delay=0,loop=0,quiet=True,top=0,path=1,local=16,lht=256,lpht=14)
K = ['ok_hyb', 'r1w', 'r1p', 'r2w', 'r2p', 'r3w', 'r3p', 'r4', 'r5']
print('| kernel | res | div | div share of misses | uniform | last mask (w/pc) | lane group (w/pc) | per lane (w/pc) | lowest-n exit | lane trip | warm: uniform / mask / group / lane / lowest-n / trip |')
print('|---|---|---|---|---|---|---|---|---|---|---|')
for k in sys.argv[1:]:
    recs = load(k); m = P.run(recs, big)
    if not m['div']: continue
    r = m['res']; ret = m['ras_ok']
    f = lambda mm, key, rr: 100.0 * (mm[key] + mm['ras_ok']) / rr
    miss = r - m['ok_hyb'] - ret
    m2 = P.run(recs + recs, big); d = {x: m2[x] - m[x] for x in K + ['ras_ok']}; rw = m2['res'] - r
    wf = lambda key: 100.0 * (d[key] + d['ras_ok']) / rw
    print('| %s | %d | %d | %d of %d | %.1f | %.1f / %.1f | %.1f / %.1f | %.1f / %.1f | %.1f | %.1f | %.1f / %.1f / %.1f / %.1f / %.1f / %.1f |' % (
        os.path.basename(k), r, m['div'], m['div'], miss, f(m, 'ok_hyb', r),
        f(m, 'r1w', r), f(m, 'r1p', r), f(m, 'r2w', r), f(m, 'r2p', r), f(m, 'r3w', r), f(m, 'r3p', r), f(m, 'r4', r), f(m, 'r5', r),
        wf('ok_hyb'), max(wf('r1w'), wf('r1p')), max(wf('r2w'), wf('r2p')), max(wf('r3w'), wf('r3p')), wf('r4'), wf('r5')))
