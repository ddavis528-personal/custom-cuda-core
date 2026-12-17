# Flop-to-flop NGD of one netlist under several ABC mapping scripts: the
# gate's two (map, map -r) and alternatives. Usage (repo root):
#   PATH=$PWD/tools/shim:$PATH python3 time2.py <sv> <build dir> [script ...]
import importlib.util, os, sys
spec = importlib.util.spec_from_file_location("ngd", "tools/check-ngd.py")
ngd = importlib.util.module_from_spec(spec); spec.loader.exec_module(ngd)
ngd.BUILD = sys.argv[2]
work, jf = ngd.synth("probe", "rau_ctx", ["rtl/generated/ccv_params_pkg.sv", sys.argv[1]],
                     blackbox=["rtl/common/ccv_common_cr_src.sv"])
t = ngd.map_and_time(work, jf, blackbox=["ccv_common_cr_src"])
print("%-34s %5.1f" % ("gate NGD-1 (lower map, OI-385)", t.rr))
print("%-34s %5.1f" % ("map", getattr(t, "rr_area", t.rr)))
print("%-34s %5.1f" % ("map -r", t.rr_r))
blif = os.path.join(work, "net.blif")
extra = sys.argv[3:] or ["dch -f; map", "dc2; dch; map", "dch; map; dch; map",
                         "dch -f; map -r", "dc2; dch; map -r"]
for i, how in enumerate(extra):
    out = os.path.join(work, "alt%d.blif" % i)
    r = ngd.abc_cached("read_blif %s; read_library %s; strash; %s; print_stats; write_blif %s"
                       % (blif, ngd.GENLIB, how, out), blif, out)
    d = ngd.abc_delay_text(r.stdout)
    if r.returncode or d is None:
        print("%-34s failed" % how); continue
    ta = ngd.Timing(out, d, ngd.LIB, None)
    print("%-34s %5.1f   %s" % (how, ta.rr, out))
