import importlib.util, sys
spec = importlib.util.spec_from_file_location("ngd", "tools/check-ngd.py")
ngd = importlib.util.module_from_spec(spec); spec.loader.exec_module(ngd)
ngd.BUILD = sys.argv[2]
work, jf = ngd.synth("probe", "rau_ctx", ["rtl/generated/ccv_params_pkg.sv", sys.argv[1]], blackbox=["rtl/common/ccv_common_cr_src.sv"])
t = ngd.map_and_time(work, jf, blackbox=["ccv_common_cr_src"])
print("flop-flop %.1f" % t.rr)
for p, v in sorted(t.ro.items(), key=lambda x: x[1]):
    if p.startswith("dbg_"): print("%6.1f  %s" % (v, p))
NEG = ngd.NEG
ins = sorted(((v, p) for p, v in t.ir.items() if v != NEG), reverse=True)
print("inputs over 12:", " ".join("%s=%.1f" % (p, v) for v, p in ins if v > 12))
outs = sorted(((v, p) for p, v in t.ro.items() if not p.startswith("dbg_") and v != NEG), reverse=True)
print("outputs over 12:", " ".join("%s=%.1f" % (p, v) for v, p in outs if v > 12))
