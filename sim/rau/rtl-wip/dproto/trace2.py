exec(open(__import__('sys').argv[3]).read().split("qof = {d: q")[0])
tgt = sys.argv[4]
d = [d for d, q in latches if q == tgt][0]
path = [d]
while path[-1] in frm: path.append(frm[path[-1]])
# for each node on path, show gate inputs; then backtrace the cone of named sources for side inputs
def names(n, depth=0, seen=None):
    seen = seen if seen is not None else set()
    if n in seen or depth > 40: return set()
    seen.add(n)
    if n not in driver: return {n}
    out = set()
    for _, x in driver[n][1]: out |= names(x, depth+1, seen)
    return out
for n in reversed(path[:8]):
    g, a = driver.get(n, ("LATCH", []))
    print("%6.1f %s %s" % (arr.get(n, 0), g, n))
    for pin, x in a:
        src = sorted(names(x))
        print("        %s=%s %.1f  <- %s" % (pin, x, arr.get(x, 0), " ".join(src[:8]) + (" ...%d" % len(src) if len(src) > 8 else "")))
