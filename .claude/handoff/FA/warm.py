#!/usr/bin/env python3
"""AR 608: predict-correct on a workload's warm region. The region starts at
each warp's first execution of the boundary PC (--pc, the oracle's address)."""
import sys, os, json, glob, argparse, collections
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import predsim2 as P
ap = argparse.ArgumentParser(); ap.add_argument('k', nargs='+'); ap.add_argument('--pc', type=lambda x: int(x, 0), required=True)
a0 = ap.parse_args()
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
NS = argparse.Namespace
rungs = [('btfn', None), ('tage', NS(base=12,tbits=12,tag=11,hl=[4,8,16,32,64],ras=8,delay=0,loop=0,quiet=True,top=0,path=1,local=0,lht=128,lpht=12)),
         ('tage+local', NS(base=12,tbits=12,tag=11,hl=[4,8,16,32,64],ras=8,delay=0,loop=0,quiet=True,top=0,path=1,local=16,lht=128,lpht=12)),
         ('large', NS(base=12,tbits=14,tag=12,hl=[4,8,16,32,64],ras=8,delay=0,loop=0,quiet=True,top=0,path=1,local=16,lht=256,lpht=14))]
print('| workload | res all | res warm | btfn | tage | tage+local | large (warm) | large (whole run) | large (cold region) |')
print('|---|---|---|---|---|---|---|---|---|')
for k in a0.k:
    recs = load(k, a0.pc)
    out = []
    for name, a in rungs:
        m = P.run(recs, a or rungs[2][1])
        key = {'btfn': 'ok_btfn', 'tage': 'ok_tage'}.get(name, 'ok_hyb')
        wr = m['w_res']; out.append(100.0 * (m['w_' + key] + m['w_ras_ok']) / wr)
    allc = 100.0 * (m['ok_hyb'] + m['ras_ok']) / m['res']
    cr = m['res'] - wr; cold = 100.0 * (m['ok_hyb'] - m['w_ok_hyb'] + m['ras_ok'] - m['w_ras_ok']) / cr
    print('| %s | %d | %d | %.1f | %.1f | %.2f | %.2f | %.2f | %.2f |' % (os.path.basename(k), m['res'], wr, out[0], out[1], out[2], out[3], allc, cold))
