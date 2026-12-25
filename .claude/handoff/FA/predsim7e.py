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

FILT = os.environ.get('FILT') == '1'
LSPEC = os.environ.get('LSPEC') == '1'
BLK = os.environ.get('BLK') == '1'; HF = os.environ.get('HASH') == 'fold'
SLOT = {}; OVER = set()
def slot(pc):
    if os.environ.get('SLOTRANK'):
        ws = WSEEN.get(pc >> 5, {pc}); return 0 if all(x >= pc for x in ws) else 1
    w = pc >> 5; l = SLOT.setdefault(w, [])
    if pc not in l: l.append(pc)
    i = l.index(pc)
    if i > 1: OVER.add(w)
    return min(i, 1)
def fold(x, L, n):
    x &= (1 << L) - 1; r = 0
    while x: r ^= x & ((1 << n) - 1); x >>= n
    return r
def tix(pc, hh, pp, i, L, tsz, tagm):
    n = tsz.bit_length() - 1; tb = tagm.bit_length()
    if BLK:
        n -= 1; key = pc >> 5
    else: key = pc >> 1
    if HF:
        ix = (key ^ (key >> n) ^ fold(hh, L, n) ^ (fold(pp, min(L, 16), n) << 1) ^ (i * 0x9e5)) & ((1 << n) - 1)
        tg = ((pc >> 1) ^ fold(hh, L, tb) ^ (fold(hh, L, tb - 1) << 1)) & tagm
    else:
        ix = H(key, hh, pp, i) % (1 << n); tg = H(hh, pc, 77 + i) & tagm
    if BLK: ix = ix * 2 + slot(pc)
    return ix, tg
def bix(pc, size):
    if BLK: return ((pc >> 5) % (size // 2)) * 2 + slot(pc)
    return (pc >> 1) % size
EQ = os.environ.get('EQ', ''); NSLOT = int(os.environ.get('NSLOT', '0')); WSEEN = {}; DEDUP = int(os.environ.get('DEDUP', '0')); BYP = int(os.environ.get('BYP', '0'))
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
        bi = bix(pc, s.bsz)
        b = s.base[bi]
        if b is None: b = 2 if back else 1
        bp = b >= 2
        prov = alt = None
        for i in range(len(s.hl) - 1, -1, -1):
            hh = hist[0] & ((1 << s.hl[i]) - 1); pp = hist[1] & ((1 << min(s.hl[i], 16)) - 1)
            ix, tg = tix(pc, hh, pp, i, s.hl[i], s.tsz, s.tagm)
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
                ix, tg = tix(pc, hh, pp, i, s.hl[i], s.tsz, s.tagm)
                e = s.T[i][ix]
                if FILT and e is not None and e[0] == tg:
                    e[1] = min(s.cmax, e[1] + 1) if taken else max(s.cmin, e[1] - 1)
                    done = True
                    break
                if e is None or e[2] == 0:
                    s.T[i][ix] = [tg, 0 if taken else -1, 0]
                    done = True
                    break
            if not done:
                for i in range(start, len(s.hl)):
                    hh = hist[0] & ((1 << s.hl[i]) - 1); pp = hist[1] & ((1 << min(s.hl[i], 16)) - 1)
                    ix, _ = tix(pc, hh, pp, i, s.hl[i], s.tsz, s.tagm)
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
    mm = {False: collections.Counter(), True: collections.Counter()}; warm = {}
    m = mm[False]
    tg = Tage(a.base, a.tbits, a.tag, tuple(a.hl), 3)
    lp = Loop()
    hist = collections.defaultdict(int); phist = collections.defaultdict(int)
    lhist = collections.defaultdict(int); lpht = {}; cho = {}
    ras = collections.defaultdict(list)
    lastmask = {}; lastdiv = {}
    s4 = {}; r5c = {}; r5t = {}
    mf = {kn: {'div': {}, 'last': {}, 'g': {}, 'l': {}, 'seen': {}} for kn in 'wp'}
    pend = collections.deque(); lpend = collections.deque(); seen = set()
    recent = set(); rq = collections.deque(); byp = {}; bq = collections.deque(); eqr = set(); eqq = collections.deque()
    for (w, kind, op, pc, sz, mask, taken, target, imms) in recs:
        if kind == 'mark':
            warm[w] = True; continue
        m = mm[warm.get(w, False)]
        listed = True
        if NSLOT and kind != 'mark':
            ws = WSEEN.setdefault(pc >> 5, set()); ws.add(pc)
            listed = sum(1 for x in ws if x < pc) < NSLOT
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
        lkey = (w, bix(pc, a.lht)) if a.lht else (w, pc)
        lv = lhist[lkey] & ((1 << a.local) - 1)
        lk = (((slot(pc) << (a.lpht - 1)) | ((((pc >> 5) ^ fold(lv, 16, a.lpht - 1) ^ ((pc >> 5) >> (a.lpht - 1))) if HF else H(pc >> 5, lv)) % (1 << (a.lpht - 1)))) if BLK else (((((pc >> 1) ^ fold(lv, 16, a.lpht) ^ ((pc >> 1) >> a.lpht)) & ((1 << a.lpht) - 1)) if HF else H(pc, lv) % (1 << a.lpht))) if a.lpht else (pc, lv)) if a.local else None
        lc = lpht.get(lk, 2 if back else 1) if a.local else None
        if a.local:
            pl_ = lc >= 2; c = cho.get(bix(pc, 4096), 1)
            if c >= 2: pt_eff = pl_
            else: pt_eff = pt
        else: pt_eff = pt
        if BYP and (pc, h) in byp: pt_eff = byp[(pc, h)]
        if not listed:
            pt_eff = back; m['unlisted'] += 1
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
        # AR 606: PF-72 rungs on the large predictor's uniform guess pt_eff.
        # r1 last mask; r2 per lane group of 8 (2-bit ctr, majority-trained);
        # r3 per lane (2-bit ctr). Keyed per warp (kw) and per PC shared (kp);
        # a key predicts a split only once it has seen one (sticky flag).
        upm = mask if pt_eff else 0
        for kn, k in (('w', (w, pc)), ('p', pc)):
            pr = mf[kn]
            if pr['div'].get(k) and k in pr['last']: q1 = pr['last'][k] & mask
            else: q1 = upm
            m['r1' + kn] += (q1 == taken)
            gc = pr['g'].setdefault(k, [1] * 4); lc_ = pr['l'].setdefault(k, [1] * 32)
            if pr['seen'].get(k):
                q2 = 0; q3 = 0
                for g in range(4):
                    if gc[g] >= 2: q2 |= 0xFF << (8 * g)
                for i in range(32):
                    if lc_[i] >= 2: q3 |= 1 << i
                q2 &= mask; q3 &= mask
            else: q2 = q3 = upm
            m['r2' + kn] += (q2 == taken); m['r3' + kn] += (q3 == taken)
            for g in range(4):
                am = (mask >> (8 * g)) & 0xFF
                if am:
                    tk = bin((taken >> (8 * g)) & 0xFF).count('1'); n = bin(am).count('1')
                    gc[g] = min(3, gc[g] + 1) if 2 * tk >= n else max(0, gc[g] - 1)
            for i in range(32):
                if (mask >> i) & 1:
                    lc_[i] = min(3, lc_[i] + 1) if (taken >> i) & 1 else max(0, lc_[i] - 1)
            if out == 2:
                pr['last'][k] = taken; pr['div'][k] = True; pr['seen'][k] = True
            else: pr['div'][k] = False
        if out == 2:
            lastmask[key] = taken; lastdiv[key] = True
        else:
            lastdiv[key] = False
        # r4: the lowest n active lanes exit, n from the last split at (w,pc),
        # if that split was a lowest-n exit. r5: per-lane trip count per
        # (w,pc,lane): a lane predicts not-taken on its learned trip.
        k4 = (w, pc); st4 = s4.get(k4)
        q4 = upm
        if st4:
            nn = st4; q4 = mask; c = 0
            for i in range(32):
                if c >= nn: break
                if (q4 >> i) & 1: q4 &= ~(1 << i); c += 1
            if pt_eff is False and not lastdiv.get(key): q4 = q4
        m['r4'] += (q4 == taken)
        ex = mask & ~taken; nex = bin(ex).count('1')
        low = 0; c = 0
        for i in range(32):
            if c >= nex: break
            if (mask >> i) & 1: low |= 1 << i; c += 1
        s4[k4] = nex if (out == 2 and ex == low) else None
        q5 = 0
        for i in range(32):
            if (mask >> i) & 1:
                kk = (w, pc, i); cur = r5c.get(kk, 0); tr = r5t.get(kk)
                if tr is None: q5 |= (1 << i) if pt_eff else 0
                elif cur < tr: q5 |= 1 << i
        m['r5'] += (q5 == taken)
        for i in range(32):
            if (mask >> i) & 1:
                kk = (w, pc, i)
                if (taken >> i) & 1: r5c[kk] = r5c.get(kk, 0) + 1
                else: r5t[kk] = r5c.get(kk, 0); r5c[kk] = 0
        # updates, delayed
        eqdup = False
        if EQ and out != 2:
            ek = (pc, h, out)
            if ek in eqr: eqdup = True
            else:
                eqr.add(ek); eqq.append(ek)
                if len(eqq) > 16: eqr.discard(eqq.popleft())
        if not listed: eqdup = True
        if not eqdup: pend.append((pc, h, info, out, pt, w, back))
        while len(pend) > a.delay:
            q = pend.popleft()
            if q[3] != 2:
                kq = (q[0], q[1], q[3])
                if DEDUP and kq in recent: continue
                tg.update(q[0], q[1], q[2], q[3] == 1, q[4])
                if DEDUP:
                    recent.add(kq); rq.append(kq)
                    if len(rq) > DEDUP: recent.discard(rq.popleft())
                if BYP:
                    byp[(q[0], q[1])] = q[3] == 1; bq.append((q[0], q[1]))
                    if len(bq) > BYP: byp.pop(bq.popleft(), None)
        lp.update(w, pc, back, out)
        if a.local and out != 2 and listed and not (eqdup and EQ == 'whole'):
            lpend.append((lk, T, pl_, pt, pc))
        while len(lpend) > a.delay:
            (qk, qT, qpl, qpt, qpc) = lpend.popleft()
            v = lpht.get(qk, 2)
            lpht[qk] = min(3, v + 1) if qT else max(0, v - 1)
            ck = bix(qpc, 4096)
            if qpl != qpt: cho[ck] = min(3, cho.get(ck, 1) + 1) if qpl == qT else max(0, cho.get(ck, 1) - 1)
        lhist[lkey] = ((lhist[lkey] << 1) | (1 if (pt_eff if LSPEC else T) else 0)) & 0xFFFFFFFF
        phist[w] = ((phist[w] << 2) | ((pc >> 1) & 3)) & 0xFFFF
        bit = 1 if (out == 1 or (out == 2 and (taken & 1))) else 0
        hist[w] = ((h[0] << 1) | bit) & ((1 << 64) - 1)
    m = mm[False] + mm[True]
    for k_, v_ in mm[True].items():
        if isinstance(k_, str): m['w_' + k_] = v_
        else: m[('w',) + k_] = v_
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
