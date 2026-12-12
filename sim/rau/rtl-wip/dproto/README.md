# rau_ctx under option D: the timing prototype (WI, re:WI-65 (3) b2/b3)

Timing only; the function is not checked against the model. The source is
rau_ctx.sv at 63cfebde1 (`../rau_ctx.sv`); each step of `mkp.py` is a text
transformation of it.

    python3 mkp.py ../rau_ctx.sv p.sv         # the D restructure, steps 1-12
    python3 mkd.py p.sv d.sv                  # V-only terms the decisions read become flops
    python3 dbg.py d.sv dd.sv pick,mx,fbvc    # |net probe outputs (dbg_<net>)
    PATH=$PWD/tools/shim:$PATH python3 sim/rau/rtl-wip/dproto/time.py dd.sv build/dproto   # from the repo root
    python3 sim/rau/rtl-wip/dproto/trace.py build/dproto/probe/map.blif 12

`time.py` and `trace.py` load tools/check-ngd.py (its synth and map_and_time,
with the fanout term) and black-box ccv_common_cr_src. The results log is in
D-plan.md, "Prototype log".
