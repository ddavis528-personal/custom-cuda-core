exec(open(__import__('sys').argv[3]).read().split("qof = {d: q")[0])
qof = {d: q for d, q in latches}
tgt = sys.argv[4]
d = [d for d, q in latches if q == tgt][0]
path = [d]
while path[-1] in frm: path.append(frm[path[-1]])
for n in reversed(path):
    g = driver.get(n, ("LATCH", []))[0]
    print("%6.1f  %-8s fo=%-4d %s" % (arr.get(n, 0), g, loads.get(n, 0), n))
