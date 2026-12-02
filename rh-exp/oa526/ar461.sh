#!/bin/bash
G=/home/user/rh-jobs/oa526; L=~/ccv-logs/ar461; S=$L/summary; mkdir -p $L; touch $S; export G L S CCV_MIU_IMPL=model; unset CCV_OOE_CONFIG CCV_MIU_MEMOPS_INFLIGHT CCV_RAU_DEMOTE
. $G/buildlib.sh
for b in $(awk '{print $1}' $G/buildAR461.txt); do build /home/user/rh-oa558 $G/buildAR461.txt $b; done
C="CCV_MIU_OPTB=1 CCV_MIU_MEMOPS_INFLIGHT=80 CCV_RAU_CONCURRENT=1 CCV_MIU_PBINS=1 CCV_RAU_DEMOTE=mlc"
for b in $(awk '{print $1}' $G/buildAR461.txt); do echo "$C $G/one.sh $b $b demote_mlc_miss=75 st.streamw32"; done | xargs -P 4 -L 1 env
echo "== ar461 done $(date -u +%H:%M)" >> $S
