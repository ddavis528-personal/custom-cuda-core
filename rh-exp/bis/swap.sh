#!/bin/bash
# RH scratch: good base df435ebc9, swap in b45430be9's files per group, OPTB applied; built w16.
export G=/home/user/rh-jobs/oa526 L=~/ccv-logs/wa3/bis S=~/ccv-logs/wa3/bis/summary
W=/home/user/rh-bis; H=/home/user/rh-jobs/bis; O=/home/user/rh-jobs/wa3/orcs/streamw16/oracle.jsonl; GOOD=df435ebc9 BAD=b45430be9
. $G/buildlib.sh
EXTRA="CCV_P_ROB_DEPTH=32 CCV_P_RS_MIU=15 CCV_P_PHYS_REGS=192 CCV_MEMOP_CREDITS=10 CCV_P_TIMEOUT_MEMOP=40960 CCV_P_RS_RCU=30"
for grp in "miu:sim/miu" "ooe:sim/ooe" "rcu:sim/rcu" "dcu:sim/dcu"; do n=sw_${grp%%:*}
  ( cd $W && git checkout -f -q $GOOD && git checkout -q $BAD -- ${grp#*:} && python3 $H/optbany.py $W >> $S 2>&1 ) || { echo "  $n PATCH FAIL" >> $S; continue; }
  echo "$n $EXTRA" > $L/list.txt; build $W $L/list.txt $n >/dev/null 2>&1; [ -s $G/bin/$n ] || { echo "  $n BUILD FAIL" >> $S; continue; }
  for a in on off; do e=; [ $a = on ] && e="RH_OPTB=1"
    env CCV_MIU_IMPL=model $e CCV_MIU_MEMOPS_INFLIGHT=80 CCV_RAU_CONCURRENT=1 CCV_RAU_DEMOTE=mlc CCV_OOE_CONFIG=demote_mlc_miss=75 CCV_TB_LATENCY=1000 timeout 1800 $G/bin/$n --kernel $O --cycles 3000000 > $L/$n.$a.full 2>&1 & done; wait
  echo "  SWAP $n on=$(grep -oP '^KERNEL .*?cycles=\K\d+' $L/$n.on.full) off=$(grep -oP '^KERNEL .*?cycles=\K\d+' $L/$n.off.full)" >> $S; done
( cd $W && git checkout -f -q $GOOD ); echo "== swap done" >> $S
