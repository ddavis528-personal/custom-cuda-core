#!/usr/bin/env python3
"""Offline branch-prediction bound for AR 604 (FA). Replays ccv-sim oracle
records (build/oracle/<k>/oracle*.jsonl), warps interleaved round-robin, and
scores predictors at resolution: guarded branches (BRA_PRED) and rets. A
divergent outcome (taken mask neither empty nor the group's mask) is a
mispredict for every uniform-direction predictor."""
import sys, json, glob, os, collections

def load(k):
    fs = sorted(glob.glob(os.path.join(k, 'oracle*.jsonl')))
    streams = []
    for f in fs:
        recs = []
        with open(f) as fh:
            for l in fh:
                if '"kind":"branch' not in l and '"kind":"return' not in l:
                    continue
                r = json.loads(l)
                recs.append((r['kind'], r['op'], r['pc'], r['size'], r['mask'], r['taken'], r['target'], r.get('imms') or [0]))
        streams.append(recs)
    # round-robin interleave of warps
    out = []
    it = [iter(s) for s in streams]
    w = 0
    alive = list(range(len(it)))
    while alive:
        nxt = []
        for wi in alive:
            try:
                out.append((wi,) + next(it[wi]))
                nxt.append(wi)
            except StopIteration:
                pass
        alive = nxt
    return out

class Ctr:
    def __init__(s, bits=2): s.t = {}; s.mx = (1 << bits) - 1
    def get(s, key, init): return s.t.get(key, init)
    def pred(s, key, init): return s.get(key, init) > s.mx // 2
    def upd(s, key, init, taken):
        v = s.get(key, init)
        s.t[key] = min(s.mx, v + 1) if taken else max(0, v - 1)

def run(recs, hbits=8, ras_depth=8, size=None):
    m = collections.Counter()
    bim = Ctr(); gsh = Ctr(); cho = Ctr()
    hist = collections.defaultdict(int)          # per warp
    lastmask = {}                                # (pc) -> last taken mask (as lanes)
    lanehist = {}                                # pc -> per-lane last dir bitmask
    loop = {}                                    # pc -> [trip, cur, conf]
    ras = collections.defaultdict(list)
    def idx(pc):
        k = pc >> 1
        return k % size if size else k
    for (w, kind, op, pc, sz, mask, taken, target, imms) in recs:
        if kind == 'return':
            m['res'] += 1; m['ret'] += 1
            st = ras[w]
            if st and st[-1] == target: m['ras_ok'] += 1
            if st: st.pop()
            continue
        if op == 'CALL':
            st = ras[w]; st.append(pc + sz)
            if len(st) > ras_depth: st.pop(0)
            continue
        if kind != 'branchpred':
            continue
        m['res'] += 1; m['br'] += 1
        back = target < pc
        if taken == 0: out = 0
        elif taken == mask: out = 1
        else: out = 2; m['div'] += 1
        T = out == 1
        init = 2 if back else 1
        # predictions (uniform)
        p_btfn = back
        p_bim = bim.pred(idx(pc), init)
        gk = (idx(pc) ^ (hist[w] & ((1 << hbits) - 1)))
        gk = gk % size if size else (pc, hist[w] & ((1 << hbits) - 1))
        p_gsh = gsh.pred(gk, init)
        p_tour = p_gsh if cho.pred(idx(pc), 2) else p_bim
        # loop predictor overrides when confident
        L = loop.get(pc)
        p_loop = None
        if L and L[2] >= 2 and L[0] > 0:
            p_loop = (L[1] + 1 < L[0] + 1) if False else None
        if L and L[2] >= 2:
            # predict taken (stay in loop) until cur reaches trip
            p_loop = (L[1] < L[0]) if back else (not (L[1] < L[0]))
        p_tl = p_loop if p_loop is not None else p_tour
        for name, p in (('nt', False), ('btfn', p_btfn), ('bim', p_bim), ('gsh', p_gsh), ('tour', p_tour), ('tour_loop', p_tl)):
            if out != 2 and p == T: m['ok_' + name] += 1
        # mask predictors (PF-72): last taken mask at this pc, restricted to the group
        lm = lastmask.get(pc)
        if lm is None: pm = (mask if p_tl else 0)
        else: pm = lm & mask
        if out == 2 or True:
            if pm == taken: m['ok_lastmask'] += 1
        # hybrid: uniform predictor unless last outcome at pc was divergent
        lastdiv = lanehist.get(('d', pc), False)
        if lastdiv and lm is not None: ph = lm & mask
        else: ph = mask if p_tl else 0
        if ph == taken: m['ok_hyb'] += 1
        lanehist[('d', pc)] = (out == 2)
        lastmask[pc] = (lastmask.get(pc, 0) & ~mask) | taken
        # updates
        if out != 2:
            bim.upd(idx(pc), init, T)
            gsh.upd(gk, init, T)
            if p_gsh != p_bim: cho.upd(idx(pc), 2, p_gsh == T)
        # loop trip learning: count consecutive 'stay' outcomes
        stay = T if back else (out == 0)
        if out != 2:
            if L is None: L = loop[pc] = [0, 0, 0]
            if stay: L[1] += 1
            else:
                if L[1] == L[0]: L[2] = min(3, L[2] + 1)
                else: L[0] = L[1]; L[2] = 0
                L[1] = 0
        hist[w] = ((hist[w] << 1) | (1 if (out == 1 or (out == 2 and taken)) else 0))
    return m

def main():
    ks = sys.argv[1:]
    agg = collections.Counter()
    names = ['nt', 'btfn', 'bim', 'gsh', 'tour', 'tour_loop', 'lastmask', 'hyb']
    print('%-22s %7s %5s %5s %6s ' % ('kernel', 'res', 'ret', 'div%', 'ceil') + ' '.join('%9s' % n for n in names) + '   ras')
    for k in ks:
        recs = load(k)
        m = run(recs)
        if m['res'] == 0: continue
        agg.update(m)
        pr(os.path.basename(k), m, names)
    pr('ALL', agg, names)

def pr(name, m, names):
    res = m['res']
    ret = m['ret']
    def rate(ok): return 100.0 * (ok + m['ras_ok']) / res
    ceil = 100.0 * (res - m['div']) / res
    print('%-22s %7d %5d %5.2f %6.2f ' % (name, res, ret, 100.0 * m['div'] / res, ceil) +
          ' '.join('%9.2f' % rate(m['ok_' + n]) for n in names) + '   %d/%d' % (m['ras_ok'], ret))

if __name__ == '__main__':
    main()
