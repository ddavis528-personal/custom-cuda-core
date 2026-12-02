#!/bin/bash
# OA 574 with OI-295 orphan-fill counters (rh-oa558 + local pbin). CONCURRENT=1, DEMOTE=mlc, fallback default, PBINS on.
G=/home/user/rh-jobs/oa526; L=~/ccv-logs/oa574; S=$L/summary; export G L CCV_MIU_IMPL=model; unset CCV_OOE_CONFIG CCV_MIU_MEMOPS_INFLIGHT CCV_RAU_DEMOTE
B="CCV_MIU_OPTB=1 CCV_MIU_MEMOPS_INFLIGHT=80 CCV_RAU_CONCURRENT=1 CCV_MIU_PBINS=1"; C="$B CCV_RAU_DEMOTE=mlc"; built=n14_r32q30m15p192; light=n14_r36q30m32p192
{ for d in $G/orc/*/; do d=${d%/}; echo "$B $G/one.sh S1off $built - s1.${d##*/}"; done
  for t in 75 100 150 250; do T=demote_mlc_miss=$t
    for k in streamw16 streamw32; do echo "$C $G/one.sh t$t-built $built $T st.$k"; echo "$C $G/one.sh t$t-light $light $T st.$k"; done
    for d in $G/orc/*/; do d=${d%/}; echo "$C $G/one.sh S1t$t $built $T s1.${d##*/}"; done; done; } | xargs -P 4 -L 1 env
echo "== oa574 done $(date -u +%H:%M)" >> $S
