#!/usr/bin/env python3
"""CP-118: the tracer's predict-correct by rung, warm by difference (run(k) - run(1)),
with the divergent share and PF-72 rungs (as predsim4)."""
import sys, os, argparse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import predsim2 as P
from predsim import load
NS = argparse.Namespace
base = dict(base=12, hl=[4,8,16,32,64], ras=8, delay=0, loop=0, quiet=True, top=0, path=1, lht=128, lpht=12)
R = {'tage': NS(tbits=12, tag=11, local=0, **base), 'tage+local': NS(tbits=12, tag=11, local=16, **base),
     'large': NS(**dict(base, tbits=14, tag=12, local=16, lht=256, lpht=14))}
full, one = sys.argv[1], sys.argv[2]
K = ['res', 'ret', 'ras_ok', 'div', 'ok_btfn', 'ok_tage', 'ok_hyb', 'r1w', 'r1p', 'r2w', 'r2p', 'r3w', 'r3p', 'r4', 'r5']
out = {}
for name, a in R.items():
    mf = P.run(load(full), a); m1 = P.run(load(one), a)
    out[name] = {k: (mf[k], m1[k], mf[k] - m1[k]) for k in K}
    sys.stderr.write(name + ' done\n')
for reg, i in (('whole', 0), ('pass1', 1), ('warm', 2)):
    t = out['tage']; L = out['large']; TL = out['tage+local']
    r = t['res'][i]; f = lambda d, k: 100.0 * (d[k][i] + d['ras_ok'][i]) / r
    print('%s: res %d (rets %d) div %d (%.2f%% of res) | btfn %.2f tage %.2f tage+local %.2f large %.2f | large+PF72: last mask %.2f/%.2f group %.2f/%.2f lane %.2f/%.2f lowest-n %.2f trip %.2f' % (
        reg, r, t['ret'][i], t['div'][i], 100.0 * t['div'][i] / r, f(t, 'ok_btfn'), f(t, 'ok_tage'), f(TL, 'ok_hyb'), f(L, 'ok_hyb'),
        f(L, 'r1w'), f(L, 'r1p'), f(L, 'r2w'), f(L, 'r2p'), f(L, 'r3w'), f(L, 'r3p'), f(L, 'r4'), f(L, 'r5')))
