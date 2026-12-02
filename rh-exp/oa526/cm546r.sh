#!/bin/bash
# OA 546 cm128 rerun after reset. M3-192 first: must reproduce 2305867 / CHECK 0 (validates the recreated rcu1024 patch); then the other 4.
G=/home/user/rh-jobs/oa526; L=~/ccv-logs/oa546; S=$L/summary; export G L CCV_MIU_IMPL=model
unset CCV_OOE_CONFIG CCV_RAU_DEMOTE CCV_DCU_IMPL CCV_TB_SEED CCV_MLC_WARM CCV_TB_JITTER CCV_TB_LATENCY CCV_MIU_MEMOPS_INFLIGHT
until grep -q '== rebuild done' $S; do sleep 30; done
exec 9>/home/user/rh-jobs/cm128.lock; flock 9
while read n b cfg; do [ -s $G/bin/$b ] || { echo "   skip $n (no bin)" >> $S; continue; }
  $G/one.sh $n $b $cfg cm.coremark128priv
  r="$(grep -m1 -oE 'finished=[0-9] cycles=[0-9]+' $L/$n/cm.coremark128priv.full) $(grep -m1 -o 'check_failures=[0-9]*' $L/$n/cm.coremark128priv.full)"
  echo "   ran $n cm128 $(date -u +%H:%M) $r" >> $S
  if [ $n = M3-192 ] && ! echo "$r" | grep -q 'cycles=2305867 check_failures=0'; then echo "== M3-192 MISMATCH vs 2305867: stop" >> $S; exit 1; fi
done < $G/runs546.txt
echo "== cm546r done $(date -u +%H:%M)" >> $S
