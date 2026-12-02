#!/bin/bash
# P512-384 r192all on 9e1e6d7e + rcu1024 + READ hunks. A2zc + late_pass_rule=1, budget 384. R160 as built vs env R128. Streams + S1.
G=/home/user/rh-jobs/oa526; L=~/ccv-logs/oa547; S=$L/summary; mkdir -p $L; touch $S; export G L S CCV_MIU_IMPL=model
unset CCV_OOE_CONFIG CCV_RAU_DEMOTE CCV_DCU_IMPL CCV_TB_SEED CCV_MLC_WARM CCV_TB_JITTER CCV_TB_LATENCY CCV_MIU_MEMOPS_INFLIGHT
. $G/buildlib.sh
build /home/user/rh-oa547 $G/buildP512.txt n7_r192p512all || exit 1
b=n7_r192p512all; C=$(cat $G/cfgP512.txt)
{ for k in stream streamw16 streamw32; do echo "$G/one.sh P512-R160 $b $C st.$k"; echo "CCV_MIU_MEMOPS_INFLIGHT=128 $G/one.sh P512-R128 $b $C st.$k"; done
  for d in $G/orc/*/; do d=${d%/}; echo "$G/one.sh P512-R160 $b $C s1.${d##*/}"; echo "CCV_MIU_MEMOPS_INFLIGHT=128 $G/one.sh P512-R128 $b $C s1.${d##*/}"; done; } | xargs -P 2 -L 1 env
echo "== P512 done $(date -u +%H:%M)" >> $S
