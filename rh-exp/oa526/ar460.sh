#!/bin/bash
# AR 460 (h) / OA 577: RAU mode swap vs evict. CONC=1, DEMOTE=mlc, mlc 75, fallback default, OPTB, records 80, PBINS. Bins n16 (+ waiter count).
G=/home/user/rh-jobs/oa526; L=~/ccv-logs/ar460; S=$L/summary; mkdir -p $L; touch $S; export G L S CCV_MIU_IMPL=model; unset CCV_OOE_CONFIG CCV_MIU_MEMOPS_INFLIGHT CCV_RAU_DEMOTE CCV_RAU_MODE
. $G/buildlib.sh
for b in n16_r32q30m15p192 n16_r36q30m32p192; do build /home/user/rh-oa558 $G/buildAR460.txt $b; done
C="CCV_MIU_OPTB=1 CCV_MIU_MEMOPS_INFLIGHT=80 CCV_RAU_CONCURRENT=1 CCV_MIU_PBINS=1 CCV_RAU_DEMOTE=mlc"; T=demote_mlc_miss=75
until ! pgrep -f '[o]a576.sh' >/dev/null; do sleep 30; done
{ for mode in evict swap; do for p in built:n16_r32q30m15p192 light:n16_r36q30m32p192; do n=${p%%:*}-$mode; b=${p#*:}
    for k in streamw8 streamw16 streamw32; do echo "$C CCV_RAU_MODE=$mode $G/one.sh $n $b $T st.$k"; done
    for d in $G/orc/*/; do d=${d%/}; echo "$C CCV_RAU_MODE=$mode $G/one.sh $n $b $T s1.${d##*/}"; done; done; done; } | xargs -P 4 -L 1 env
echo "== ar460 done $(date -u +%H:%M)" >> $S
