#!/bin/bash
# AR 456: demote_mlc_miss=75 only (fallback default 50). OPTB=1, records 80, TB 1000. rh-oa558 bins.
G=/home/user/rh-jobs/oa526; L=~/ccv-logs/ar456; S=$L/summary; mkdir -p $L; touch $S; export G L CCV_MIU_IMPL=model; unset CCV_OOE_CONFIG CCV_MIU_MEMOPS_INFLIGHT CCV_RAU_DEMOTE
B="CCV_MIU_OPTB=1 CCV_MIU_MEMOPS_INFLIGHT=80"; D="$B CCV_RAU_DEMOTE=mlc"; C="$D CCV_RAU_CONCURRENT=1"; T=demote_mlc_miss=75
built=n13_r32q30m15p192; light=n13_r36q30m32p192; fin=n12_oa566_r64q80p255m80c10
echo "== ar456 start $(date -u +%H:%M)" >> $S
{ for k in streamw8 streamw16 streamw32; do echo "$C $G/one.sh c $light $T st.$k"; echo "$C $G/one.sh d $fin $T,ren_floor=23,ren_ceil=122 st.$k"; done
  for k in streamw16 streamw32; do echo "$C $G/one.sh e $built $T st.$k"; done
  for d in $G/orc/*/; do d=${d%/}; k=s1.${d##*/}
    echo "$B $G/one.sh S1off $built - $k"; echo "$D $G/one.sh S1mlc75 $built $T $k"; echo "$D $G/one.sh S1fb75 $built demote_fallback=75 $k"; done; } | xargs -P 4 -L 1 env
echo "== ar456 done $(date -u +%H:%M)" >> $S
