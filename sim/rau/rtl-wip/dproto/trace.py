# worst flop-to-flop path of a check-ngd mapped netlist (fanout term on), backtraced
import importlib.util, sys, collections
spec = importlib.util.spec_from_file_location("ngd", "tools/check-ngd.py")
ngd = importlib.util.module_from_spec(spec); spec.loader.exec_module(ngd)
blif = sys.argv[1]; K = int(sys.argv[2]) if len(sys.argv) > 2 else 3
ins, outs, latches, gates = ngd.parse_blif(blif)
lib = ngd.LIB; driver = {o: (g, a) for g, a, o in gates}
loads = collections.Counter(x for _, a, _ in gates for _, x in a); loads.update(d for d, _ in latches); loads.update(outs)
inv = ngd.delay(lib, "INV", "A")
def fo(n):
    k, c = 0, 4
    while c < loads.get(n, 0): c, k = c * 4, k + 1
    return k * inv
order, seen = [], set()
for n0 in driver:
    st = [(n0, False)]
    while st:
        x, done = st.pop()
        if done: order.append(x); continue
        if x in seen or x not in driver: continue
        seen.add(x); st.append((x, True)); st.extend((a, False) for _, a in driver[x][1] if a not in seen)
arr = {q: fo(q) for _, q in latches}; frm = {}
for n in order:
    g, a = driver[n]
    if g in ("ZERO", "ONE"): continue
    best, bx = ngd.NEG, None
    for pin, x in a:
        if x in arr:
            t = arr[x] + ngd.delay(lib, g, pin)
            if t > best: best, bx = t, x
    if bx is not None: arr[n] = best + fo(n); frm[n] = bx
qof = {d: q for d, q in latches}
ends = sorted(((arr.get(d, ngd.NEG), d) for d, _ in latches), reverse=True)
shown = set()
for t, d in ends:
    if len(shown) >= K: break
    path = [d]
    while path[-1] in frm: path.append(frm[path[-1]])
    key = path[-1]
    if key in shown: continue
    shown.add(key)
    named = [p for p in path if not p.startswith("$") and not p.startswith("n")]
    print("%.1f  %s <- ... <- %s  (%d gates)" % (t, qof[d], path[-1], len(path)))
    print("   via: " + " <- ".join(named[:12]))
