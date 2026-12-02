#!/bin/bash
# AR 466 (1): light point, 31 places (PARKED_WARPS 30), rh-oa558 with k0/k2/k4 patches. w32 + S1 under evict/occ/occmo3 and no demotion.
G=/home/user/rh-jobs/oa526; L=~/ccv-logs/ar466; S=$L/summary; mkdir -p $L; touch $S; export G L S CCV_MIU_IMPL=model; unset CCV_OOE_CONFIG CCV_MIU_MEMOPS_INFLIGHT CCV_RAU_DEMOTE CCV_RAU_MODE
. $G/buildlib.sh
b=n21_pw30_r36q30m32p192; build /home/user/rh-oa558 $G/buildAR466.txt $b
B="CCV_MIU_OPTB=1 CCV_MIU_MEMOPS_INFLIGHT=80 CCV_RAU_CONCURRENT=1 CCV_MIU_PBINS=1"; T=demote_mlc_miss=75
{ for mode in evict occ occmo3; do echo "$B CCV_RAU_DEMOTE=mlc CCV_RAU_MODE=$mode $G/one.sh $mode $b $T st.streamw32"
    for d in $G/orc/*/; do d=${d%/}; echo "$B CCV_RAU_DEMOTE=mlc CCV_RAU_MODE=$mode $G/one.sh $mode $b $T s1.${d##*/}"; done; done
  echo "$B $G/one.sh off $b - st.streamw32"
  for d in $G/orc/*/; do d=${d%/}; echo "$B $G/one.sh off $b - s1.${d##*/}"; done; } | xargs -P 4 -L 1 env
echo "== ar466 done $(date -u +%H:%M)" >> $S
