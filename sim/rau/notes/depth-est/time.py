"""Times exploratory modules as check-ngd does (WI-37): python3 time.py <file.sv>:<module> ...
Run from this directory with tools/shim first on PATH."""
import importlib.util, os, subprocess, sys
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../.."))
sys.path.insert(0, os.path.join(ROOT, "tools"))
spec = importlib.util.spec_from_file_location("ngd", os.path.join(ROOT, "tools", "check-ngd.py"))
ngd = importlib.util.module_from_spec(spec); spec.loader.exec_module(ngd)
for f, m in [(a.split(":")[0], a.split(":")[1]) for a in sys.argv[1:]]:
    subprocess.run(["yosys", "-q", "-p", "read_verilog -sv %s; synth -flatten -top %s; write_blif %s.blif" % (f, m, m)],
                   check=True, capture_output=True)
    r = subprocess.run(["yosys-abc", "-c", "read_blif %s.blif; read_library %s; strash; dch; map; print_stats; write_blif %s.map.blif"
                        % (m, ngd.GENLIB, m)], capture_output=True, text=True)
    d = ngd.abc_delay_text(r.stdout)
    t = ngd.Timing(m + ".map.blif", d)
    io = max(t.io.values(), default=0); pio = max(t.p_io.values(), default=0)
    print("%-16s logic %5.2f  with fanout %5.2f  (max loads %d)" % (m, pio, io, t.fanout_max))
