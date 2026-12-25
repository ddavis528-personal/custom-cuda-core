#!/usr/bin/env python3
"""AR 613: per bench, warm predict-correct and KB for each rung.
Usage: sizes.py --pc <boundary> <oracle dir>   or   sizes.py --diff <full> <one>"""
import sys, os, argparse
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import predsim7e as P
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
