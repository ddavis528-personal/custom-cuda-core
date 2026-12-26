#!/usr/bin/env python3
"""AR 605: per-kernel predict-correct for each rung, with the cause of a miss
under the large predictor. Rungs: BTFN, TAGE (5x4K), TAGE+local (4K, 128x16),
large (5x16K TAGE + 256x16 local, 16K local table)."""
import sys, os, argparse, collections
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import predsim2 as P
from predsim import load
def A(**kw):
    a = argparse.Namespace(base=12,tbits=12,tag=11,hl=[4,8,16,32,64],ras=8,delay=0,loop=0,quiet=True,top=0,path=1,local=16,lht=128,lpht=12)
    for k,v in kw.items(): setattr(a,k,v)
    return a
med = A(); big = A(tbits=14, tag=12, lht=256, lpht=14)
print('| kernel | res | div | btfn | tage | tage+local | large | large, warm | cause under large |')
print('|---|---|---|---|---|---|---|---|---|')
for k in sys.argv[1:]:
    recs = load(k)
    m1 = P.run(recs, med); m2 = P.run(recs, big)
    r = m1['res']; n = os.path.basename(k)
    if r == 0:
        continue
    f = lambda m, key: 100.0 * (m[key] + m['ras_ok']) / m['res']
    L = f(m2, 'ok_hyb')
    m3 = P.run(recs + recs, big)
    W = 100.0 * ((m3['ok_hyb'] + m3['ras_ok']) - (m2['ok_hyb'] + m2['ras_ok'])) / (m3['res'] - m2['res'])
    wmiss = (m3['res'] - m2['res']) - ((m3['ok_hyb'] + m3['ras_ok']) - (m2['ok_hyb'] + m2['ras_ok']))
    cause = ''
    if L < 97.0:
        miss = r - (m2['ok_hyb'] + m2['ras_ok'])
        c = []
        if m2['div']: c.append('(i) divergent: %d of %d misses' % (m2['div'], miss))
        if m2['ret_x']: c.append('(ii) by design: %d ret misses' % m2['ret_x'])
        warm = miss - wmiss
        if warm > 0: c.append('(iii) warm-up: %d misses gone on a warm pass' % warm)
        rest = wmiss - (m3['div'] - m2['div']) - (m3['ret_x'] - m2['ret_x'])
        if rest > 0: c.append('(iv) data-dependent: %d misses persist warm' % rest)
        cause = '; '.join(c)
    print('| %s | %d | %d | %.1f | %.1f | %.1f | %.1f | %.1f | %s |' % (n, r, m1['div'], f(m1, 'ok_btfn'), f(m1, 'ok_tage'), f(m1, 'ok_hyb'), L, W, cause))
