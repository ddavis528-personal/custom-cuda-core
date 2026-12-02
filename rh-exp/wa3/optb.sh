#!/bin/bash
# WA-3 (B) pin: OPTB port + MI gating knobs on rh-wa3 (44b3e3bb). RH scratch.
W=/home/user/rh-jobs/wa3; L=~/ccv-logs/wa3/optb; S=$L/summary; mkdir -p $L; touch $S; export L S CCV_MIU_IMPL=model
unset CCV_OOE_CONFIG CCV_MIU_MEMOPS_INFLIGHT CCV_RAU_DEMOTE CCV_RAU_MODE CCV_RAU_SLOT_ORDER CCV_RAU_CONCURRENT CCV_MIU_CREDIT_AT_RECORD
grep -q 'optb port applied' $S || { python3 $W/optbport.py >> $S 2>&1 || { echo "   PATCH FAILED" >> $S; exit 1; }; }
. /home/user/rh-jobs/oa526/buildlib.sh
for b in n23_r32q30m15p192 n23_r36q30m32p192; do build /home/user/rh-wa3 $W/buildB.txt $b; done
B="CCV_MIU_MEMOPS_INFLIGHT=80 CCV_MIU_PBINS=1"
for p in built:n23_r32q30m15p192 light:n23_r36q30m32p192; do for k in streamw16 streamw32; do
  for a in "1optb:RH_OPTB=1" "2car:CCV_MIU_CREDIT_AT_RECORD=1" "3norecdue:CCV_MIU_CREDIT_AT_RECORD=1 RH_NO_RECDUE=1" "4nocmpl:CCV_MIU_CREDIT_AT_RECORD=1 RH_NO_CMPLSENT=1" "5both:CCV_MIU_CREDIT_AT_RECORD=1 RH_NO_RECDUE=1 RH_NO_CMPLSENT=1"; do
    n=${a%%:*}; e=${a#*:}; echo "$B $e CCV_TB_LATENCY=1000 timeout 1800 $W/bin/${p#*:} --kernel $W/orcs/$k/oracle.jsonl --cycles 3000000 --out $L/${p%%:*}-$n.$k.full"; done; done; done | while read -r line; do echo "$line"; done > $L/jobs.txt
sed -i 's# --out \(.*\)$# > \1 2>\&1#' $L/jobs.txt
xargs -P 4 -I{} sh -c 'env {}' < $L/jobs.txt
echo "== optb done $(date -u +%H:%M)" >> $S
