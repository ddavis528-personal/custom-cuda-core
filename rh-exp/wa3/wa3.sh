#!/bin/bash
# WA-3: free-slot order. rh-wa3 = release @ 44b3e3bb (no patches). Oracles regenerated at this pin into rh-jobs/wa3.
W=/home/user/rh-jobs/wa3; L=~/ccv-logs/wa3; S=$L/summary; mkdir -p $L; touch $S; export L S CCV_MIU_IMPL=model
unset CCV_OOE_CONFIG CCV_MIU_MEMOPS_INFLIGHT CCV_RAU_DEMOTE CCV_RAU_MODE CCV_RAU_SLOT_ORDER CCV_RAU_CONCURRENT
. /home/user/rh-jobs/oa526/buildlib.sh
for b in n22_r32q30m15p192 n22_r36q30m32p192; do build /home/user/rh-wa3 $W/build.txt $b; done
cd /home/user/rh-wa3
[ -d $W/orc ] || { CCV_ORACLE_DIR=$W/orc tools/gen-oracle.sh > $L/orc.log 2>&1; echo "   orc $(ls $W/orc | wc -l)" >> $S; }
if [ ! -d $W/orcs ]; then
  for n in "" w8 w16 w32; do d=test/kernels/zzstream$n; mkdir -p $d
    if [ -z "$n" ]; then git -C /home/user/custom-cuda-core show e0bf42dc:test/kernels/stream/kernel.s > $d/kernel.s; printf 'SOURCE=core:%s/kernel.s\nCTAS=4\n' $d > $d/kernel.cfg
    else cp /home/user/rh-jobs/oa526/kernels-untracked/stream$n/kernel.s $d/; sed "s#test/kernels/stream$n/#$d/#" /home/user/rh-jobs/oa526/kernels-untracked/stream$n/kernel.cfg > $d/kernel.cfg; fi; done
  CCV_ORACLE_DIR=$W/orcs-raw tools/gen-oracle.sh test/kernels/zzstream/ test/kernels/zzstreamw8/ test/kernels/zzstreamw16/ test/kernels/zzstreamw32/ > $L/orcs.log 2>&1
  mkdir -p $W/orcs; for n in "" w8 w16 w32; do mv $W/orcs-raw/zzstream$n $W/orcs/stream$n; done
  for n in "" w8 w16 w32; do mv test/kernels/zzstream$n /tmp/claude-0/-home-user/fa50cb9a-7172-5f7b-abde-ccb222d9514f/scratchpad/ 2>/dev/null || true; done
  echo "   orcs $(ls $W/orcs | tr '\n' ' ')" >> $S; fi
export G=$W
for p in built:n22_r32q30m15p192 light:n22_r36q30m32p192; do n=${p%%:*}; b=${p#*:}
  for o in launch restore age; do
    for k in stream streamw8 streamw16 streamw32; do echo "CCV_MIU_CREDIT_AT_RECORD=1 CCV_MIU_MEMOPS_INFLIGHT=80 CCV_RAU_SLOT_ORDER=$o /home/user/rh-jobs/oa526/one.sh $n-$o $b - st.$k"; done
    for d in $W/orc/*/; do d=${d%/}; case ${d##*/} in stream*) continue;; esac; echo "CCV_MIU_CREDIT_AT_RECORD=1 CCV_MIU_MEMOPS_INFLIGHT=80 CCV_RAU_SLOT_ORDER=$o /home/user/rh-jobs/oa526/one.sh $n-$o $b - s1.${d##*/}"; done; done; done | xargs -P 4 -L 1 env
echo "== wa3 done $(date -u +%H:%M)" >> $S
