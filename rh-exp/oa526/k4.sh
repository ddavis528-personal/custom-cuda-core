#!/bin/bash
# AR 465 (k4): modes occmo3, mo3, occpool. rh-oa558 + k4patch.py. CONC, mlc 75, OPTB, rec 80.
G=/home/user/rh-jobs/oa526; L=~/ccv-logs/k4; S=$L/summary; mkdir -p $L; touch $S; export G L S CCV_MIU_IMPL=model; unset CCV_OOE_CONFIG CCV_MIU_MEMOPS_INFLIGHT CCV_RAU_DEMOTE CCV_RAU_MODE
grep -q 'k4 patch applied' $S || { python3 $G/k4patch.py >> $S 2>&1 || { echo "   PATCH FAILED" >> $S; exit 1; }; }
. $G/buildlib.sh
for b in n20_r32q30m15p192 n20_r36q30m32p192; do build /home/user/rh-oa558 $G/buildK4.txt $b; done
C="CCV_MIU_OPTB=1 CCV_MIU_MEMOPS_INFLIGHT=80 CCV_RAU_CONCURRENT=1 CCV_MIU_PBINS=1 CCV_RAU_DEMOTE=mlc"; T=demote_mlc_miss=75
{ for p in built:n20_r32q30m15p192 light:n20_r36q30m32p192; do n=${p%%:*}; b=${p#*:}
    for mode in occmo3 mo3 occpool; do
      for k in stream streamw8 streamw16 streamw32; do echo "$C CCV_RAU_MODE=$mode $G/one.sh $n-$mode $b $T st.$k"; done
      for d in $G/orc/*/; do d=${d%/}; echo "$C CCV_RAU_MODE=$mode $G/one.sh $n-$mode $b $T s1.${d##*/}"; done; done; done; } | xargs -P 4 -L 1 env
echo "== k4 done $(date -u +%H:%M)" >> $S
