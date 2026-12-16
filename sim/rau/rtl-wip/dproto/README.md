# rau_ctx under option D (WI, re:WI-65 (3) b2/b3; task 17, WA rev 147)

`../rau_ctx.sv` is now generated: option D with the two-cycle pick, held to
the bench (test/rau/ctx_tb.cpp, run by test/rau/run-rtl.sh: random and conc0
at 0 mismatches, every control and mutant caught). Its source is `base.sv`,
rau_ctx.sv as it stood at 63cfebde1 (n=0); each step of `mkp.py` (1-69) is a
text transformation of it, and `mkd.py` makes flops of the view's terms the
decisions read (a line marked `D:now` keeps the undelayed nets). Edit
`base.sv`, `mkp.py` or `mkd.py`, never `../rau_ctx.sv`, then:

    ./build.sh      # mkp.py, mkd.py, then CCV-L31 (split-decl-init) and CCV-L30 (hoist.py)

The last two give the form the strict reader (tools/ccv_slang.py) takes: bare
declarations, each before its first use. hoist.py only moves declarations.
By hand, the first two steps are:

    python3 mkp.py base.sv p.sv
    python3 mkd.py p.sv d.sv                  # V-only terms the decisions read become flops
    python3 dbg.py ../rau_ctx.sv dd.sv pick,mx,fbvc    # |net probe outputs (dbg_<net>)
    PATH=$PWD/tools/shim:$PATH python3 sim/rau/rtl-wip/dproto/time.py dd.sv build/dproto   # from the repo root
    python3 sim/rau/rtl-wip/dproto/trace.py build/dproto/probe/map.blif 12

`time.py` and `trace.py` load tools/check-ngd.py (its synth and map_and_time,
with the fanout term) and black-box ccv_common_cr_src. The results log is in
D-plan.md, "Prototype log".
