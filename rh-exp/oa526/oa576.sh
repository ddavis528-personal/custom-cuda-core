#!/bin/bash
# OA 576 + AR 459. rh-oa558 (+ orphan_fill pbin). CONC=1, DEMOTE=mlc, mlc 75, fallback default, OPTB=1, records 80, PBINS, TB 1000.
G=/home/user/rh-jobs/oa526; L=~/ccv-logs/oa576; S=$L/summary; mkdir -p $L/trace; touch $S; export G L S CCV_MIU_IMPL=model; unset CCV_OOE_CONFIG CCV_MIU_MEMOPS_INFLIGHT CCV_RAU_DEMOTE
. $G/buildlib.sh
for b in $(awk '{print $1}' $G/buildOA576.txt); do build /home/user/rh-oa558 $G/buildOA576.txt $b; done
C="CCV_MIU_OPTB=1 CCV_MIU_MEMOPS_INFLIGHT=80 CCV_RAU_CONCURRENT=1 CCV_MIU_PBINS=1 CCV_RAU_DEMOTE=mlc"; T=demote_mlc_miss=75; T5="$T,ren_floor=23,ren_ceil=122"
{ for p in a:n14_r32q30m32p192 b:n14_r48q30m32p192 c:n14_r48q30m48p192; do n=${p%%:*}; b=${p#*:}
    for k in stream streamw8 streamw16 streamw32; do echo "$C $G/one.sh $n $b $T st.$k"; done
    for d in $G/orc/*/; do d=${d%/}; echo "$C $G/one.sh $n $b $T s1.${d##*/}"; done; done
  for k in streamw16 streamw32; do echo "$C $G/one.sh d138 n14_r64q80p255m80c10 $T5 st.$k"; done
  for p in "g-built:n15_pw31_r32q30m15p192:$T" "g-light:n15_pw31_r36q30m32p192:$T" "g-d138:n15_pw31_r64q80p255m80c10:$T5"; do IFS=: read n b cfg <<< "$p"; echo "$C $G/one.sh $n $b $cfg st.streamw32"; done; } | xargs -P 4 -L 1 env
for p in "built:n14_r32q30m15p192:$T" "light:n14_r36q30m32p192:$T" "d138:n14_r64q80p255m80c10:$T5"; do IFS=: read n b cfg <<< "$p"
  env $C CCV_TB_LATENCY=1000 CCV_OOE_CONFIG=$cfg timeout 3600 $G/bin/$b --kernel $G/orcs/streamw32/oracle.jsonl --cycles 3000000 --trace $L/trace/$n.trace > $L/trace/$n.full 2>&1 & done; wait
echo "== oa576 done $(date -u +%H:%M)" >> $S
