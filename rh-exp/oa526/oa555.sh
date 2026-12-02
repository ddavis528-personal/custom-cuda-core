#!/bin/bash
# OA 555 grid (MA-49), arms from runs file $1 (default runsOA555.txt), builds from buildOA555.txt. rh-oa547 = 9e1e6d7e + rcu1024 + read hunks. Records 80 (env). Mode off unless cfg says. Streams + S1.
G=/home/user/rh-jobs/oa526; L=~/ccv-logs/ma49; S=$L/summary; mkdir -p $L; touch $S; export G L S CCV_MIU_IMPL=model
unset CCV_OOE_CONFIG CCV_RAU_DEMOTE CCV_DCU_IMPL CCV_TB_SEED CCV_MLC_WARM CCV_TB_JITTER CCV_TB_LATENCY CCV_MIU_MEMOPS_INFLIGHT
R=${1:-$G/runsOA555.txt}; tag=$(basename $R .txt)
. $G/buildlib.sh
for b in $(awk '{print $2}' $R | sort -u); do build /home/user/rh-oa547 $G/buildOA555.txt $b; done
until grep -q '== cm546r done\|MISMATCH' ~/ccv-logs/oa546/summary; do sleep 30; done
while read n b cfg; do [ -s $G/bin/$b ] || { echo "   skip $n (no bin)" >> $S; continue; }
  for k in stream streamw16 streamw32; do echo "CCV_MIU_MEMOPS_INFLIGHT=80 $G/one.sh $n $b $cfg st.$k"; done
  for d in $G/orc/*/; do d=${d%/}; echo "CCV_MIU_MEMOPS_INFLIGHT=80 $G/one.sh $n $b $cfg s1.${d##*/}"; done; done < $R | xargs -P 3 -L 1 env
echo "== $tag done $(date -u +%H:%M)" >> $S
