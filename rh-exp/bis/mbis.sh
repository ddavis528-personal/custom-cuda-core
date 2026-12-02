#!/bin/bash
# RH scratch: bisect sim/miu history on good base df435ebc9, OPTB applied; built w16.
export G=/home/user/rh-jobs/oa526 L=~/ccv-logs/wa3/bis S=~/ccv-logs/wa3/bis/summary
W=/home/user/rh-bis; H=/home/user/rh-jobs/bis; O=/home/user/rh-jobs/wa3/orcs/streamw16/oracle.jsonl; GOOD=df435ebc9
. $G/buildlib.sh
EXTRA="CCV_P_ROB_DEPTH=32 CCV_P_RS_MIU=15 CCV_P_PHYS_REGS=192 CCV_MEMOP_CREDITS=10 CCV_P_TIMEOUT_MEMOP=40960 CCV_P_RS_RCU=30"
mapfile -t C < <(git -C $W log --reverse --format=%h df435ebc9..b45430be9 -- sim/miu); C=(df435ebc9 "${C[@]}")
step() { local c=$1 n=mb_$1
  ( cd $W && git checkout -f -q $GOOD && git checkout -q $c -- sim/miu && python3 $H/optbany.py $W >> $S 2>&1 ) || { echo "  $n PATCH FAIL" >> $S; return; }
  echo "$n $EXTRA" > $L/list.txt; build $W $L/list.txt $n >/dev/null 2>&1; [ -s $G/bin/$n ] || { echo "  $n BUILD FAIL" >> $S; return; }
  for a in on off; do e=; [ $a = on ] && e="RH_OPTB=1"
    env CCV_MIU_IMPL=model $e CCV_MIU_MEMOPS_INFLIGHT=80 CCV_RAU_CONCURRENT=1 CCV_RAU_DEMOTE=mlc CCV_OOE_CONFIG=demote_mlc_miss=75 CCV_TB_LATENCY=1000 timeout 1800 $G/bin/$n --kernel $O --cycles 3000000 > $L/$n.$a.full 2>&1 & done; wait
  local on=$(grep -oP '^KERNEL .*?cycles=\K\d+' $L/$n.on.full); echo "  MIU $c on=$on off=$(grep -oP '^KERNEL .*?cycles=\K\d+' $L/$n.off.full) $(git -C $W log -1 --format=%s $c|cut -c1-80)" >> $S; echo $on; }
lo=0; hi=$((${#C[@]}-1))
while [ $((hi-lo)) -gt 1 ]; do m=$(((lo+hi)/2)); v=$(step ${C[$m]})
  if [ -z "$v" ]; then C=("${C[@]:0:$m}" "${C[@]:$((m+1))}"); hi=$((hi-1)); continue; fi
  if [ $v -le 25000 ]; then lo=$m; else hi=$m; fi; done
echo "== MIU FIRST BAD ${C[$hi]} (last good ${C[$lo]})" >> $S; ( cd $W && git checkout -f -q $GOOD )
