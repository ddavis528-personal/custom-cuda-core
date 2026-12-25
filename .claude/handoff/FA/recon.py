#!/usr/bin/env python3
"""AR 623 (2): does lowest-PC-first reconverge at the immediate post-dominator?
From a ccv-sim oracle: build the intraprocedural CFG the run exercised (a call
falls through, a return or exit goes to EXIT), compute ipdoms, then over the
warm region track every divergent conditional branch (taken lanes a proper,
non-empty subset of the mask). Its split is 'on time' if the first issue at its
ipdom carries every lane of the split still alive, 'late' if it carries only
some. For each split it also checks AR's layout invariant: ipdom PC above every
PC of the region (the instructions reachable from the branch before the ipdom).
Usage: recon.py <oracle.jsonl> <warm pc>"""
import sys, re, collections
RX = re.compile(r'\{"seq":\d+,"pc":(\d+),"size":(\d+),"bytes":"[0-9a-f]*","mask":(\d+),"op":"([A-Z0-9_]+)","kind":"([a-z]+)","target":(\d+),"taken":(\d+)')
f, warm = sys.argv[1], int(sys.argv[2], 0)
EXIT = -1
succ = collections.defaultdict(set); size = {}
def recs():
    for l in open(f):
        m = RX.match(l)
        if m: yield tuple(int(x) if i not in (3, 4) else x for i, x in enumerate(m.groups()))
for pc, sz, mask, op, kind, tgt, tk in recs():
    size[pc] = sz
    if kind in ('return', 'exit'): succ[pc].add(EXIT)
    elif kind == 'branchpred':
        if tk: succ[pc].add(tgt)
        if tk != mask: succ[pc].add(pc + sz)
    elif kind == 'branch' and 'CALL' not in op: succ[pc].add(tgt)
    else: succ[pc].add(pc + sz)
# post-dominators: dominators of the reverse graph from EXIT (Cooper-Harvey-Kennedy)
pred = collections.defaultdict(set)   # reverse graph's successors = CFG predecessors
for a, ss in succ.items():
    for b in ss: pred[b].add(a)
order = []; seen = {EXIT}; st = [(EXIT, iter(pred[EXIT]))]
while st:
    n, it = st[-1]
    for c in it:
        if c not in seen: seen.add(c); st.append((c, iter(pred[c]))); break
    else: order.append(n); st.pop()
rpo = order[::-1]; num = {n: i for i, n in enumerate(rpo)}
idom = {EXIT: EXIT}
def inter(a, b):
    while a != b:
        while num[a] > num[b]: a = idom[a]
        while num[b] > num[a]: b = idom[b]
    return a
ch = True
while ch:
    ch = False
    for n in rpo[1:]:
        ps = [s for s in succ[n] if s in idom]
        if not ps: continue
        x = ps[0]
        for p in ps[1:]: x = inter(p, x)
        if idom.get(n) != x: idom[n] = x; ch = True
def region(b, P):
    out = set(); st = [b]
    while st:
        n = st.pop()
        for s in succ[n]:
            if s != P and s != EXIT and s not in out: out.add(s); st.append(s)
    return out
inv = {}
pend = collections.defaultdict(list)
st = collections.Counter(); per = collections.defaultdict(collections.Counter)
lanes = groups = 0; dead = 0; on = False
for pc, sz, mask, op, kind, tgt, tk in recs():
    if not on:
        if pc != warm: continue
        on = True
    groups += 1; lanes += bin(mask).count('1')
    if pc in pend:
        keep = []
        for M, b in pend[pc]:
            M &= ~dead
            if not M: continue
            if mask & M == M: st['on_time'] += 1; per[b]['on'] += 1; st['on_' + inv[b]] += 1
            elif mask & M: st['late'] += 1; per[b]['late'] += 1; st['late_' + inv[b]] += 1
            else: keep.append((M, b))
        if keep: pend[pc] = keep
        else: del pend[pc]
    if kind == 'exit': dead |= mask
    if kind == 'branchpred' and tk and tk != mask:
        P = idom.get(pc, EXIT)
        st['splits'] += 1
        if pc not in inv:
            if P == EXIT: inv[pc] = 'exit'
            else:
                R = region(pc, P); inv[pc] = 'ok' if all(x < P for x in R) else 'broken'
        st['inv_' + inv[pc]] += 1
        if P != EXIT: pend[P].append((mask, pc))
print('%s warm: %d issue groups, %.2f active lanes a group' % (f, groups, lanes / max(groups, 1)))
print('late at invariant-ok %d, at broken %d; on time at ok %d, at broken %d' % (st['late_ok'], st['late_broken'], st['on_ok'], st['on_broken']))
print('splits %d: on time %d, late %d, ipdom EXIT %d; invariant ok %d, broken %d' % (
    st['splits'], st['on_time'], st['late'], st['inv_exit'], st['inv_ok'], st['inv_broken']))
bad = sorted(((c['late'], b) for b, c in per.items() if c['late']), reverse=True)[:10]
for n, b in bad:
    print('  late at branch 0x%x -> ipdom 0x%x: %d late, %d on time; invariant %s' % (b, idom[b], n, per[b]['on'], inv.get(b)))
brk = [b for b, v in inv.items() if v == 'broken']
print('  broken-invariant branches:', ' '.join('0x%x' % b for b in sorted(brk)[:20]))
