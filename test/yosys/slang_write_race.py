"""ccv_slang._write from many threads of one process (check-cg and
check-ngd measure units in threads): every thread writing the same shell at
once must succeed. The control forces the interleave: each writer's rename
waits until every writer has written its temp file.

  python3 test/yosys/slang_write_race.py <ccv_slang.py> <scratch dir>
exit 0 when every writer succeeded and the shell holds the text."""
import importlib.util
import os
import sys
import threading

N = 8
path, scratch = sys.argv[1], sys.argv[2]
spec = importlib.util.spec_from_file_location("ccv_slang_under_test", path)
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
m.ROOT = scratch

barrier = threading.Barrier(N, timeout=30)
real = os.replace


def held(src, dst):
    barrier.wait()
    return real(src, dst)


os.replace = held
errors, rels = [], []


def writer():
    try:
        rels.append(m._write("race", "module race; endmodule\n"))
    except Exception as e:  # noqa: BLE001 -- the control reports any
        errors.append(repr(e))
        try:
            barrier.abort()
        except threading.BrokenBarrierError:
            pass


ts = [threading.Thread(target=writer) for _ in range(N)]
for t in ts:
    t.start()
for t in ts:
    t.join()
os.replace = real
if errors:
    print("%d of %d writers failed: %s" % (len(errors), N, errors[0]))
    sys.exit(1)
rel = set(rels)
if len(rel) != 1 or open(os.path.join(scratch, rel.pop())).read() != "module race; endmodule\n":
    print("the shell does not hold the text")
    sys.exit(1)
left = [f for f in os.listdir(os.path.join(scratch, m.SHELLS)) if f.endswith(".tmp")]
if left:
    print("temp files left: %s" % left)
    sys.exit(1)
print("%d writers, one shell" % N)
