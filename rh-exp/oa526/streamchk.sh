#!/bin/bash
# Validate recreated stream/w16/w32: A2zc on fcc36fa7 P448 (no late-pass rule) must give 6385/21177/40204 cycles.
G=/home/user/rh-jobs/oa526; L=~/ccv-logs/oa546; S=$L/summary; export G L CCV_MIU_IMPL=model; unset CCV_OOE_CONFIG CCV_MIU_MEMOPS_INFLIGHT
until grep -q '== rebuild done' $S; do sleep 30; done
cfg=$(awk '$1=="A2zc"{print $3}' $G/runs546.txt)
for k in stream streamw16 streamw32; do echo "A2zc-chk n5_r128p448 $cfg st.$k"; done | xargs -P 3 -L 1 $G/one.sh
r=$(for k in stream streamw16 streamw32; do grep -m1 -oE '^KERNEL.* cycles=[0-9]+' $L/A2zc-chk/st.$k.full | grep -oE 'cycles=[0-9]+' | cut -d= -f2; done | tr '\n' '/')
echo "== streamchk $r (want 6385/21177/40204/)" >> $S
