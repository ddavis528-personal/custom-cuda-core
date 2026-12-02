#!/bin/bash
# MA-49 stage 1: PHYS sweep at ROB/RS 128, records 128 (env), streams. rh-oa547 = 9e1e6d7e + rcu1024 + read hunks.
G=/home/user/rh-jobs/oa526; L=~/ccv-logs/ma49; S=$L/summary; mkdir -p $L; touch $S; export G L S CCV_MIU_IMPL=model
unset CCV_OOE_CONFIG CCV_RAU_DEMOTE CCV_DCU_IMPL CCV_TB_SEED CCV_MLC_WARM CCV_TB_JITTER CCV_TB_LATENCY CCV_MIU_MEMOPS_INFLIGHT
. $G/buildlib.sh
for P in 192 224 256 288 320; do build /home/user/rh-oa547 $G/buildMA49.txt n7_r128p$P; done
echo "== s1 builds done $(date -u +%H:%M)" >> $S
until grep -q '== cm546r done\|MISMATCH' ~/ccv-logs/oa546/summary; do sleep 30; done
while read n b cfg; do [ -s $G/bin/$b ] || { echo "   skip $n (no bin)" >> $S; continue; }
  for k in stream streamw16 streamw32; do echo "CCV_MIU_MEMOPS_INFLIGHT=128 $G/one.sh $n $b $cfg st.$k"; done; done < $G/runsMA49s1.txt | xargs -P 3 -L 1 env
echo "== stage1 done $(date -u +%H:%M)" >> $S
