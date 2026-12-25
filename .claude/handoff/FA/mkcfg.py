#!/usr/bin/env python3
"""FA: a scratch kernel.cfg for tools/gen-oracle.sh from a compiler release's
kernels/<k>/launch.txt (CP-118/120/121's form). The pinned snapshot's ccv-sim
runs the release's kernel.s (SOURCE=core:<abs path>), so no other compiler is
built. Usage: mkcfg.py <release>/kernels/<k> [maxsteps] > <dir>/<k>/kernel.cfg;
then CCV_ORACLE_DIR=<dir>/oracle tools/gen-oracle.sh <dir>/<k>. The warm PC is
launch.txt's `warm` line (F17 (8))."""
import sys, os
d = os.path.abspath(sys.argv[1]); ms = sys.argv[2] if len(sys.argv) > 2 else '400000000'
kv = {}; pokes = []
for ln in open(os.path.join(d, 'launch.txt')):
    t = ln.split()
    if not t or t[0].startswith('#'): continue
    if t[0] == '-poke': pokes.append(t[1])
    else: kv[t[0]] = t[1] if len(t) > 1 else ''
out = ['SOURCE=core:' + os.path.join(d, 'kernel.s'), 'THREADS=' + kv['threads']]
if int(kv.get('warps', '1')) > 1: out.append('WARPS=' + kv['warps'])
out += ['ENTRY=' + kv['entry'], 'CONST=' + kv['const'], 'MAXSTEPS=' + ms, 'OOE_CONFIG=full_rows=1']
print('\n'.join(out + pokes))
