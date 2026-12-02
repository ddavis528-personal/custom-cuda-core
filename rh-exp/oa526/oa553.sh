#!/bin/bash
# OA 553: which structures carry P512-384's gain. All P512, budget 384, A2zc + rule 1, records 128 (env, as R128). Streams + S1.
G=/home/user/rh-jobs/oa526; L=~/ccv-logs/oa547; S=$L/summary; export G L S CCV_MIU_IMPL=model
unset CCV_OOE_CONFIG CCV_RAU_DEMOTE CCV_DCU_IMPL CCV_TB_SEED CCV_MLC_WARM CCV_TB_JITTER CCV_TB_LATENCY CCV_MIU_MEMOPS_INFLIGHT
. $G/buildlib.sh
for b in n7_r128p512 n7_r192p512 n7_r192p512mc; do build /home/user/rh-oa547 $G/buildP512.txt $b; done
C=$(cat $G/cfgP512.txt)
for p in a:n7_r128p512 b:n7_r192p512 c:n7_r192p512mc; do n=OA553-${p%%:*}; b=${p#*:}; [ -s $G/bin/$b ] || { echo "   skip $n (no bin)" >> $S; continue; }
  for k in stream streamw16 streamw32; do echo "CCV_MIU_MEMOPS_INFLIGHT=128 $G/one.sh $n $b $C st.$k"; done
  for d in $G/orc/*/; do d=${d%/}; echo "CCV_MIU_MEMOPS_INFLIGHT=128 $G/one.sh $n $b $C s1.${d##*/}"; done; done | xargs -P 2 -L 1 env
echo "== OA553 done $(date -u +%H:%M)" >> $S
