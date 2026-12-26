#!/usr/bin/env python3
"""AR 613: per bench, warm predict-correct and KB for each rung.
Usage: sizes.py --pc <boundary> <oracle dir>   or   sizes.py --diff <full> <one>"""
import sys, os, argparse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import predsim2 as P
import json, glob, collections
def load(k, bpc):
    streams = []
    for f in sorted(glob.glob(os.path.join(k, 'oracle*.jsonl'))):
        recs = []; marked = False
        for l in open(f):
            if not marked and ('"pc":%d,' % bpc) in l:
                recs.append(('mark', '', bpc, 0, 0, 0, 0, [0])); marked = True; continue
            if '"kind":"branch' not in l and '"kind":"return' not in l: continue
            r = json.loads(l)
            recs.append((r['kind'], r['op'], r['pc'], r['size'], r['mask'], r['taken'], r['target'], r.get('imms') or [0]))
        streams.append(recs)
    out = []; it = [iter(s) for s in streams]; alive = list(range(len(it)))
    while alive:
        nxt = []
        for wi in alive:
            try: out.append((wi,) + next(it[wi])); nxt.append(wi)
            except StopIteration: pass
        alive = nxt
    return out
from predsim import load as load1
NS = argparse.Namespace
B = dict(base=12, hl=[4,8,16,32,64], ras=8, delay=0, loop=0, quiet=True, top=0, path=1)
R = [('tage 1K', NS(tbits=10, tag=9, local=0, lht=128, lpht=12, **B)),
     ('tage 4K', NS(tbits=12, tag=11, local=0, lht=128, lpht=12, **B)),
     ('tage 4K+local', NS(tbits=12, tag=11, local=16, lht=128, lpht=12, **B)),
     ('tage 8K+local', NS(tbits=13, tag=12, local=16, lht=256, lpht=13, **B)),
     ('tage 16K+local', NS(tbits=14, tag=12, local=16, lht=256, lpht=14, **B))]
def kb(a):
    b = (1 << a.base) * 2 + len(a.hl) * (1 << a.tbits) * (a.tag + 3 + 2)
    if a.local: b += a.lht * a.local + (1 << a.lpht) * 2 + (1 << a.base) * 2   # local histories, local PHT, chooser
    return b / 8192.0
ap = argparse.ArgumentParser(); ap.add_argument('k', nargs='+'); ap.add_argument('--pc', type=lambda x: int(x, 0)); ap.add_argument('--diff', action='store_true')
a0 = ap.parse_args()
name = os.path.basename(a0.k[0])
if a0.diff: rf, r1 = load1(a0.k[0]), load1(a0.k[1])
else: rec = load(a0.k[0], a0.pc)
rows = []
for rn, a in R:
    key = 'ok_tage' if a.local == 0 else 'ok_hyb'
    if a0.diff:
        mf, m1 = P.run(rf, a), P.run(r1, a)
        res = mf['res'] - m1['res']; ok = (mf[key] + mf['ras_ok']) - (m1[key] + m1['ras_ok']); div = mf['div'] - m1['div']
    else:
        m = P.run(rec, a); res = m['w_res']; ok = m['w_' + key] + m['w_ras_ok']; div = m['w_div']
    rows.append('| %s | %s | %.1f | %d | %.2f | %.2f |' % (name, rn, kb(a), res, 100.0 * ok / res, 100.0 * div / res))
    sys.stderr.write(rows[-1] + '\n')
print('\n'.join(rows))
