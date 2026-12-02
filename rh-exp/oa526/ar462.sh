#!/bin/bash
# AR 462 (j) + OA 579: RAU modes occ/oversub and the no_waiter oversub split (RH local patch on rh-oa558). Waits for AR 461 builds.
G=/home/user/rh-jobs/oa526; L=~/ccv-logs/ar462; S=$L/summary; mkdir -p $L; touch $S; export G L S CCV_MIU_IMPL=model; unset CCV_OOE_CONFIG CCV_MIU_MEMOPS_INFLIGHT CCV_RAU_DEMOTE CCV_RAU_MODE
until [ "$(grep -c 'built\|FAILED' ~/ccv-logs/ar461/summary 2>/dev/null)" -ge 5 ]; do sleep 20; done; sleep 5
grep -q 'ar462 patch applied' $S || { python3 $G/ar462patch.py >> $S 2>&1 || { echo "   PATCH FAILED" >> $S; exit 1; }; }
. $G/buildlib.sh
for b in n18_r32q30m15p192 n18_r36q30m32p192; do build /home/user/rh-oa558 $G/buildAR462.txt $b; done
C="CCV_MIU_OPTB=1 CCV_MIU_MEMOPS_INFLIGHT=80 CCV_RAU_CONCURRENT=1 CCV_MIU_PBINS=1 CCV_RAU_DEMOTE=mlc"; T=demote_mlc_miss=75
{ for p in built:n18_r32q30m15p192 light:n18_r36q30m32p192; do n=${p%%:*}; b=${p#*:}
    for mode in evict occ oversub; do
      for k in stream streamw8 streamw16 streamw32; do echo "$C CCV_RAU_MODE=$mode $G/one.sh $n-$mode $b $T st.$k"; done
      for d in $G/orc/*/; do d=${d%/}; echo "$C CCV_RAU_MODE=$mode $G/one.sh $n-$mode $b $T s1.${d##*/}"; done; done
    echo "$C CCV_RAU_MODE=swap $G/one.sh $n-swap $b $T st.stream"; done; } | xargs -P 4 -L 1 env
echo "== ar462 done $(date -u +%H:%M)" >> $S
