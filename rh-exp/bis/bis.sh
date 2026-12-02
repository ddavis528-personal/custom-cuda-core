#!/bin/bash
# RH scratch: bisect the model MIU's stream w16 slowdown, first-parent e474d1999..bf2a777, OPTB applied each step.
export G=/home/user/rh-jobs/oa526 L=~/ccv-logs/wa3/bis S=~/ccv-logs/wa3/bis/summary; mkdir -p $L; touch $S
W=/home/user/rh-bis; H=/home/user/rh-jobs/bis; O=/home/user/rh-jobs/wa3/orcs/streamw16/oracle.jsonl
[ -d $W ] || git -C /home/user/rh-oa558 worktree add -q --detach $W e474d1999
. $G/buildlib.sh
EXTRA="CCV_P_ROB_DEPTH=32 CCV_P_RS_MIU=15 CCV_P_PHYS_REGS=192 CCV_MEMOP_CREDITS=10 CCV_P_TIMEOUT_MEMOP=40960 CCV_P_RS_RCU=30"
mapfile -t C < <(git -C $W rev-list --first-parent --reverse e474d1999..bf2a777); C=(e474d1999 "${C[@]}")
# returns cycles via echo; empty on failure
step() { local c=$1 n=bis_${1:0:9}; ( cd $W && git checkout -f -q $c && python3 $H/optbany.py $W >> $S 2>&1 ) || { echo "  $c PATCH FAIL" >> $S; return; }
  echo "$n $EXTRA" > $L/list.txt; build $W $L/list.txt $n >/dev/null 2>&1; [ -s $G/bin/$n ] || { echo "  $c BUILD FAIL" >> $S; return; }
  for a in on off; do e=; [ $a = on ] && e="RH_OPTB=1"
    env -u CCV_MIU_IMPL CCV_MIU_IMPL=model $e CCV_MIU_MEMOPS_INFLIGHT=80 CCV_RAU_CONCURRENT=1 CCV_RAU_DEMOTE=mlc CCV_OOE_CONFIG=demote_mlc_miss=75 CCV_TB_LATENCY=1000 timeout 1800 $G/bin/$n --kernel $O --cycles 3000000 > $L/$n.$a.full 2>&1 & done; wait
  local on=$(grep -oP '^KERNEL .*?cycles=\K\d+' $L/$n.on.full) off=$(grep -oP '^KERNEL .*?cycles=\K\d+' $L/$n.off.full)
  echo "  $c on=$on off=$off $(git -C $W log -1 --format=%s $c | cut -c1-90)" >> $S; echo $on; }
lo=0; hi=$((${#C[@]}-1)); echo "== bis start lo=${C[$lo]} hi=${C[$hi]} n=${#C[@]}" >> $S
v=$(step ${C[$lo]}); [ -n "$v" ] && [ $v -le 25000 ] || { echo "== base not good ($v)" >> $S; exit 1; }
v=$(step ${C[$hi]}); [ -n "$v" ] && [ $v -ge 40000 ] || { echo "== tip not bad ($v)" >> $S; exit 1; }
while [ $((hi-lo)) -gt 1 ]; do m=$(((lo+hi)/2)); v=$(step ${C[$m]})
  if [ -z "$v" ]; then echo "  skip ${C[$m]}" >> $S; C=("${C[@]:0:$m}" "${C[@]:$((m+1))}"); hi=$((hi-1)); continue; fi
  if [ $v -le 25000 ]; then lo=$m; elif [ $v -ge 40000 ]; then hi=$m; else echo "== middling $v at ${C[$m]}" >> $S; hi=$m; fi; done
echo "== FIRST BAD ${C[$hi]} (last good ${C[$lo]})" >> $S; git -C $W log -1 --stat ${C[$hi]} >> $S
