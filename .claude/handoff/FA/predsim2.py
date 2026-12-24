#!/usr/bin/env python3
"""AR 604, second pass: TAGE-lite, gshare, per-warp loop predictor and a RAS,
scored at resolution over guarded branches and rets (divergent = mispredict
unless a mask predictor names the exact mask). Tables shared by the warps of a
kernel (one core), history and loop counters per warp. --delay N applies each
table update N branches late (resolution latency), history stays speculative
and exact (checkpointed)."""
import sys, os, collections, argparse
sys.path.insert(0, os.path.dirname(__file__))
from predsim import load

def H(*a):
    h = 1469598103934665603
    for x in a:
        h ^= x & 0xFFFFFFFFFFFFFFFF
        h = (h * 1099511628211) & 0xFFFFFFFFFFFFFFFF
    return h

class Tage:
    def __init__(s, base_bits=12, tbits=10, tag_bits=9, hl=(5, 11, 22, 44), ctr_bits=3):
        s.bsz = 1 << base_bits
        s.base = [None] * s.bsz          # 2-bit, None = untouched (BTFN init)
        s.tsz = 1 << tbits
        s.tagm = (1 << tag_bits) - 1
        s.hl = hl
        s.T = [[None] * s.tsz for _ in hl]   # entries [tag, ctr(-4..3), u]
        s.cmax = (1 << (ctr_bits - 1)) - 1; s.cmin = -(1 << (ctr_bits - 1))
        s.tick = 0
    def look(s, pc, hist, back):
        bi = (pc >> 1) % s.bsz
        b = s.base[bi]
        if b is None: b = 2 if back else 1
        bp = b >= 2
        prov = alt = None
        for i in range(len(s.hl) - 1, -1, -1):
            hh = hist[0] & ((1 << s.hl[i]) - 1); pp = hist[1] & ((1 << min(s.hl[i], 16)) - 1)
            ix = H(pc, hh, pp, i) % s.tsz
            tg = (H(hh, pc, 77 + i) & s.tagm)
            e = s.T[i][ix]
            if e is not None and e[0] == tg:
                if prov is None: prov = (i, ix, tg)
                elif alt is None: alt = (i, ix, tg); break
        if prov is None: return bp, (bi, back, None, None, bp, bp)
        e = s.T[prov[0]][prov[1]]
        pp = e[1] >= 0
        if alt is not None: ap = s.T[alt[0]][alt[1]][1] >= 0
        else: ap = bp
        # newly allocated weak entry: trust alt
        pred = ap if (e[1] in (0, -1) and e[2] == 0) else pp
        return pred, (bi, back, prov, alt, pp, ap)
    def update(s, pc, hist, info, taken, pred):
        bi, back, prov, alt, pp, ap = info
        if prov is None or (alt is None and True):
            b = s.base[bi]
            if b is None: b = 2 if back else 1
            if prov is None:
                s.base[bi] = min(3, b + 1) if taken else max(0, b - 1)
        if prov is not None:
            e = s.T[prov[0]][prov[1]]
            if e[0] == prov[2]:
                e[1] = min(s.cmax, e[1] + 1) if taken else max(s.cmin, e[1] - 1)
                if pp != ap:
                    e[2] = min(3, e[2] + 1) if pp == taken else max(0, e[2] - 1)
        if pred != taken:
            start = (prov[0] + 1) if prov is not None else 0
            done = False
            for i in range(start, len(s.hl)):
                hh = hist[0] & ((1 << s.hl[i]) - 1); pp = hist[1] & ((1 << min(s.hl[i], 16)) - 1)
                ix = H(pc, hh, pp, i) % s.tsz
                tg = (H(hh, pc, 77 + i) & s.tagm)
                e = s.T[i][ix]
                if e is None or e[2] == 0:
                    s.T[i][ix] = [tg, 0 if taken else -1, 0]
                    done = True
                    break
            if not done:
                for i in range(start, len(s.hl)):
                    hh = hist[0] & ((1 << s.hl[i]) - 1); pp = hist[1] & ((1 << min(s.hl[i], 16)) - 1)
                    ix = H(pc, hh, pp, i) % s.tsz
                    if s.T[i][ix] is not None: s.T[i][ix][2] = max(0, s.T[i][ix][2] - 1)
        s.tick += 1
        if s.tick % (256 * 1024) == 0:
            for t in s.T:
                for e in t:
                    if e is not None: e[2] >>= 1

class Loop:
    """Per (warp, pc) iteration counter, trip learned per pc, shared."""
    def __init__(s, entries=None):
        s.trip = {}; s.cur = {}
    def pred(s, w, pc, back):
        t = s.trip.get(pc)
        if t is None or t[1] < 2 or t[0] == 0: return None
        c = s.cur.get((w, pc), 0)
        stay = c < t[0]
        return stay if back else (not stay)
    def update(s, w, pc, back, out):
        if out == 2: s.cur[(w, pc)] = 0; return
        T = out == 1
        stay = T if back else (not T)
        c = s.cur.get((w, pc), 0)
        if stay: s.cur[(w, pc)] = c + 1; return
        t = s.trip.get(pc, [0, 0])
        if c == t[0]: t[1] = min(3, t[1] + 1)
        else: t[0] = c; t[1] = 0
        s.trip[pc] = t
        s.cur[(w, pc)] = 0

def run(recs, a):
    m = collections.Counter()
    tg = Tage(a.base, a.tbits, a.tag, tuple(a.hl), 3)
    lp = Loop()
    hist = collections.defaultdict(int); phist = collections.defaultdict(int)
    lhist = collections.defaultdict(int); lpht = {}; cho = {}
    ras = collections.defaultdict(list)
    lastmask = {}; lastdiv = {}
    pend = collections.deque(); lpend = collections.deque(); seen = set()
    for (w, kind, op, pc, sz, mask, taken, target, imms) in recs:
        if kind == 'return':
            m['res'] += 1; m['ret'] += 1
            st = ras[w]
            if st and st[-1] == target: m['ras_ok'] += 1
            else: m['ret_x'] += 1
            if st: st.pop()
            continue
        if op == 'CALL':
            st = ras[w]; st.append(pc + sz)
            if len(st) > a.ras: st.pop(0)
            continue
        if kind != 'branchpred': continue
        m['res'] += 1; m['br'] += 1
        back = target < pc
        out = 0 if taken == 0 else (1 if taken == mask else 2)
        if out == 2: m['div'] += 1
        T = out == 1
        h = (hist[w], phist[w] if a.path else 0)
        pt, info = tg.look(pc, h, back)
        lkey = (w, (pc >> 1) % a.lht) if a.lht else (w, pc)
        lv = lhist[lkey] & ((1 << a.local) - 1)
        lk = ((H(pc, lv) % (1 << a.lpht)) if a.lpht else (pc, lv)) if a.local else None
        lc = lpht.get(lk, 2 if back else 1) if a.local else None
        if a.local:
            pl_ = lc >= 2; c = cho.get((pc >> 1) % 4096, 1)
            if c >= 2: pt_eff = pl_
            else: pt_eff = pt
        else: pt_eff = pt
        if out != 2 and pt_eff == T: m['ok_hyb'] += 1
        if pc not in seen:
            seen.add(pc)
            if out == 2 or pt_eff != T: m['cold_x'] += 1
        pl = lp.pred(w, pc, back) if a.loop else None
        p = pl if pl is not None else pt
        if out != 2 and pt == T: m['ok_tage'] += 1
        m[('n', pc)] += 1; m[('t', pc)] += T
        if out == 2 or pt != T: m[('x', pc)] += 1
        if out != 2 and p == T: m['ok_tl'] += 1
        if out != 2 and back == T: m['ok_btfn'] += 1
        # mask: if last outcome at (w,pc) diverged, predict last mask & group
        key = (w, pc)
        if lastdiv.get(key) and key in lastmask: pm = lastmask[key] & mask
        else: pm = mask if p else 0
        if pm == taken: m['ok_tlm'] += 1
        if out == 2:
            lastmask[key] = taken; lastdiv[key] = True
        else:
            lastdiv[key] = False
        # updates, delayed
        pend.append((pc, h, info, out, pt, w, back))
        while len(pend) > a.delay:
            q = pend.popleft()
            if q[3] != 2: tg.update(q[0], q[1], q[2], q[3] == 1, q[4])
        lp.update(w, pc, back, out)
        if a.local and out != 2:
            lpend.append((lk, T, pl_, pt, pc))
        while len(lpend) > a.delay:
            (qk, qT, qpl, qpt, qpc) = lpend.popleft()
            v = lpht.get(qk, 2)
            lpht[qk] = min(3, v + 1) if qT else max(0, v - 1)
            ck = (qpc >> 1) % 4096
            if qpl != qpt: cho[ck] = min(3, cho.get(ck, 1) + 1) if qpl == qT else max(0, cho.get(ck, 1) - 1)
        lhist[lkey] = ((lhist[lkey] << 1) | (1 if T else 0)) & 0xFFFFFFFF
        phist[w] = ((phist[w] << 2) | ((pc >> 1) & 3)) & 0xFFFF
        bit = 1 if (out == 1 or (out == 2 and (taken & 1))) else 0
        hist[w] = ((h[0] << 1) | bit) & ((1 << 64) - 1)
    return m

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('k', nargs='+')
    ap.add_argument('--base', type=int, default=12)
    ap.add_argument('--tbits', type=int, default=10)
    ap.add_argument('--tag', type=int, default=9)
    ap.add_argument('--hl', type=int, nargs='+', default=[5, 11, 22, 44])
    ap.add_argument('--ras', type=int, default=8)
    ap.add_argument('--delay', type=int, default=0)
    ap.add_argument('--loop', type=int, default=1)
    ap.add_argument('--quiet', action='store_true')
    ap.add_argument('--top', type=int, default=0)
    ap.add_argument('--path', type=int, default=0)
    ap.add_argument('--local', type=int, default=0)
    ap.add_argument('--lht', type=int, default=0)
    ap.add_argument('--lpht', type=int, default=0)
    a = ap.parse_args()
    agg = collections.Counter(); aggc = collections.Counter()
    print('%-18s %7s %6s %6s %7s %7s %7s %7s %7s' % ('kernel', 'res', 'div%', 'ceil', 'btfn', 'tage', 'tage+lp', '+mask', 'tg+loc'))
    for k in a.k:
        m = run(load(k), a)
        if not m['res']: continue
        agg.update(m)
        if 'coremark' not in k: aggc.update(m)
        if not a.quiet or 'coremark' in k: pr(os.path.basename(k), m)
    if aggc['res']: pr('kernels(no cm)', aggc)
    if a.top:
        xs = sorted(((v, k[1]) for k, v in agg.items() if isinstance(k, tuple) and k[0] == 'x'), reverse=True)[:a.top]
        tot = sum(v for k, v in agg.items() if isinstance(k, tuple) and k[0] == 'x')
        print('misses', tot)
        for v, pc in xs: print('  pc 0x%x miss %d of %d, taken %.1f%%' % (pc, v, agg[('n', pc)], 100.0 * agg[('t', pc)] / agg[('n', pc)]))
    pr('ALL', agg)

def pr(n, m):
    r = m['res']; f = lambda x: 100.0 * (m[x] + m['ras_ok']) / r
    print('%-18s %7d %6.2f %6.2f %7.2f %7.2f %7.2f %7.2f %7.2f' % (n, r, 100.0 * m['div'] / r, 100.0 * (r - m['div']) / r,
          f('ok_btfn'), f('ok_tage'), f('ok_tl'), f('ok_tlm'), f('ok_hyb')))

if __name__ == '__main__':
    main()
