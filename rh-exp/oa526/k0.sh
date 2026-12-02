#!/bin/bash
# OA 580 (k0) + AR 465 (k1, k2). rh-oa558 + k0patch.py + k2patch.py.
G=/home/user/rh-jobs/oa526; L=~/ccv-logs/k0; S=$L/summary; mkdir -p $L; touch $S; export G L S CCV_MIU_IMPL=model; unset CCV_OOE_CONFIG CCV_MIU_MEMOPS_INFLIGHT CCV_RAU_DEMOTE CCV_RAU_MODE
grep -q 'k0 patch applied' $S || { python3 $G/k0patch.py >> $S 2>&1 || { echo "   PATCH FAILED" >> $S; exit 1; }; }
grep -q 'k2 patch applied' $S || { python3 $G/k2patch.py >> $S 2>&1 || { echo "   PATCH FAILED" >> $S; exit 1; }; }
. $G/buildlib.sh
for b in $(awk '{print $1}' $G/buildK0.txt); do build /home/user/rh-oa558 $G/buildK0.txt $b; done
C="CCV_MIU_OPTB=1 CCV_MIU_MEMOPS_INFLIGHT=80 CCV_RAU_CONCURRENT=1 CCV_MIU_PBINS=1 CCV_RAU_DEMOTE=mlc"; T=demote_mlc_miss=75
{ for p in built:n19_r32q30m15p192 light:n19_r36q30m32p192; do n=${p%%:*}; b=${p#*:}
    for mode in evict occ; do echo "$C CCV_RAU_MODE=$mode $G/one.sh $n-$mode $b $T st.stream"
      for d in $G/orc/*/; do d=${d%/}; echo "$C CCV_RAU_MODE=$mode $G/one.sh $n-$mode $b $T s1.${d##*/}"; done; done; done
  for v in r32q30m32 r48q30m32 r48q30m48 r64q30m32; do b=n19_${v}p192; echo "$C CCV_RAU_MODE=occ $G/one.sh k1-$v-occ $b $T st.stream"
    for d in $G/orc/*/; do d=${d%/}; echo "$C CCV_RAU_MODE=occ $G/one.sh k1-$v-occ $b $T s1.${d##*/}"; done; done; } | xargs -P 4 -L 1 env
echo "== k0 done $(date -u +%H:%M)" >> $S
