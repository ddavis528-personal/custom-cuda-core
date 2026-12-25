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
R = [('23KB', NS(tbits=11, tag=10, local=16, lht=256, lpht=13, **B)),
     ('176KB', NS(tbits=14, tag=12, local=16, lht=256, lpht=14, **B))]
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
K = ['ok_hyb', 'r1w', 'r1p', 'r2w', 'r2p', 'r3w', 'r3p', 'r4', 'r5']
for rn, a in R:
    m = P.run(rec, a); res = m['w_res']
    vals = ['%.2f' % (100.0 * (m['w_' + x] + m['w_ras_ok']) / res) for x in K]
    rows.append('| %s | %s | %d | %.2f | ' % (name, rn, res, 100.0 * m['w_div'] / res) + ' | '.join(vals) + ' |')
    sys.stderr.write(rows[-1] + '\n')
print('| bench | design | warm res | split % | base | last mask w/p | | group w/p | | lane w/p | | lowest-n | trip |')
print('\n'.join(rows))
