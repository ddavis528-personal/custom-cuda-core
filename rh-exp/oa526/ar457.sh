#!/bin/bash
# AR 457: S1 on/off pair with CCV_RAU_CONCURRENT=1 at the built OOE, after ar456.
G=/home/user/rh-jobs/oa526; L=~/ccv-logs/ar456; S=$L/summary; export G L CCV_MIU_IMPL=model; unset CCV_OOE_CONFIG CCV_MIU_MEMOPS_INFLIGHT CCV_RAU_DEMOTE
until grep -q '== ar456 done' $S; do sleep 20; done
B="CCV_MIU_OPTB=1 CCV_MIU_MEMOPS_INFLIGHT=80 CCV_RAU_CONCURRENT=1"; built=n13_r32q30m15p192
for d in $G/orc/*/; do d=${d%/}; k=s1.${d##*/}; echo "$B $G/one.sh S1offC $built - $k"; echo "$B CCV_RAU_DEMOTE=mlc $G/one.sh S1mlc75C $built demote_mlc_miss=75 $k"; done | xargs -P 4 -L 1 env
echo "== ar457 done $(date -u +%H:%M)" >> $S
