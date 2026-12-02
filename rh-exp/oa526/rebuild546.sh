#!/bin/bash
# After the 11-29 reset: rebuild fcc36fa7 (+rcu1024) bins and all oracles.
G=/home/user/rh-jobs/oa526; L=~/ccv-logs/oa546; S=$L/summary; mkdir -p $L; touch $S; export L S
. $G/buildlib.sh
W=/home/user/rh-oa546
build $W $G/build546.txt n5_r128p448 || exit 1
cd $W
[ -d $G/orc ] || { CCV_ORACLE_DIR=$G/orc tools/gen-oracle.sh > $L/orc.log 2>&1; echo "   orc $(ls $G/orc | wc -l) rc=$?" >> $S; }
[ -d $G/bench ] || { CCV_ORACLE_DIR=$G/bench tools/gen-oracle.sh test/bench/coremark32priv/ test/bench/coremark128priv/ > $L/bench.log 2>&1; echo "   bench $(ls $G/bench | tr '\n' ' ')" >> $S; }
if [ ! -d $G/orcs ]; then
  for n in "" w16 w32; do d=test/kernels/stream$n; mkdir -p $d
    if [ -z "$n" ]; then git -C /home/user/custom-cuda-core show e0bf42dc:test/kernels/stream/kernel.s > $d/kernel.s; git -C /home/user/custom-cuda-core show e0bf42dc:test/kernels/stream/kernel.cfg > $d/kernel.cfg
    else cp $G/kernels-untracked/stream$n/* $d/; fi; done
  CCV_ORACLE_DIR=$G/orcs tools/gen-oracle.sh test/kernels/stream/ test/kernels/streamw16/ test/kernels/streamw32/ > $L/orcs.log 2>&1
  rm -rf test/kernels/stream test/kernels/streamw16 test/kernels/streamw32; echo "   orcs $(ls $G/orcs | tr '\n' ' ')" >> $S; fi
build $W $G/build546.txt n5_r128p192; build $W $G/build546.txt n5_r128p320
echo "== rebuild done $(date -u +%H:%M)" >> $S
