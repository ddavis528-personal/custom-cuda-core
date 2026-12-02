#!/bin/bash
# AR 455 via OI: RAU demotion on (mlc, evict), threshold 75 (demote_mlc_miss and demote_fallback), OPTB=1, records 80, TB 1000. rh-oa558 bins.
G=/home/user/rh-jobs/oa526; L=~/ccv-logs/ar455; S=$L/summary; export G L CCV_MIU_IMPL=model; unset CCV_OOE_CONFIG CCV_MIU_MEMOPS_INFLIGHT
E="CCV_RAU_DEMOTE=mlc CCV_MIU_OPTB=1 CCV_MIU_MEMOPS_INFLIGHT=80"; T=demote_mlc_miss=75,demote_fallback=75
echo "== ar455 start $(date -u +%H:%M)" >> $S
{ for p in "s1a:n13_r32q30m15p192:$T:" "s1b:n12_oa566_r64q80p255m80c10:$T,ren_floor=23,ren_ceil=122:" "s1a2:n13_r32q30m15p192:$T:CCV_RAU_CONCURRENT=1"; do IFS=: read n b cfg x <<< "$p"
    for k in streamw8 streamw16 streamw32; do echo "$E $x $G/one.sh $n $b $cfg st.$k"; done; done
  for q in 30 32 36 40; do n=s2q$q; b=n13_r32q${q}m15p192; echo "$E $G/one.sh $n $b $T st.stream"
    for d in $G/orc/*/; do d=${d%/}; echo "$E $G/one.sh $n $b $T s1.${d##*/}"; done; done; } | xargs -P 4 -L 1 env
echo "== ar455 done $(date -u +%H:%M)" >> $S
