import sys, os, json, collections
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import predsim7e as P, argparse
from s8lib import load
NS = argparse.Namespace
B = dict(base=12, hl=[4,8,16,32,64], ras=8, delay=0, loop=0, quiet=True, top=0, path=1)
a = NS(tbits=11, tag=10, local=16, lht=256, lpht=13, **dict(B, delay=16))
k, pc0 = sys.argv[1], int(sys.argv[2], 0)
ops = {}
for f in os.listdir(k):
    if f.startswith('oracle'):
        for l in open(os.path.join(k, f)):
            if '"kind":"branchpred' in l:
                r = json.loads(l); ops.setdefault(r['pc'], r['op'])
rec = load(k, pc0); m = P.run(rec, a)
x = {key[2]: v for key, v in m.items() if isinstance(key, tuple) and key[:2] == ('w', 'x')}
n = {key[2]: v for key, v in m.items() if isinstance(key, tuple) and key[:2] == ('w', 'n')}
t = {key[2]: v for key, v in m.items() if isinstance(key, tuple) and key[:2] == ('w', 't')}
tot = sum(x.values()); res = m['w_res']
print('%s warm resolutions %d, mispredicts+splits %d (%.2f%%)' % (os.path.basename(k), res, tot, 100.0 * tot / res))
cum = 0
for pc, v in sorted(x.items(), key=lambda z: -z[1])[:12]:
    cum += v
    print('  0x%x %-10s exec %6d taken %5.1f%%  wrong %5d (%4.1f%% of all, cum %4.1f%%)' % (pc, ops.get(pc, '?'), n[pc], 100.0 * t[pc] / n[pc], v, 100.0 * v / tot, 100.0 * cum / tot))
