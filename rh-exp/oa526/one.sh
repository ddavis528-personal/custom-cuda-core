#!/bin/bash
n=$1 b=$2 cfg=$3 k=$4; f=$L/$n/$k; mkdir -p $L/$n; [ -s $f.full ] && grep -q '^KERNEL' $f.full && exit 0
unset CCV_OOE_CONFIG; [ "$cfg" != - ] && export CCV_OOE_CONFIG=$cfg
case ${k%%.*} in
st) CCV_TB_LATENCY=1000 CCV_OOE_STATS=$f.stats.json timeout 3600 $G/bin/$b --kernel $G/orcs/${k#st.}/oracle.jsonl --cycles 3000000 2>&1 | head -c 50000000 > $f.full ;;
s1) CCV_OOE_STATS=$f.stats.json timeout 1800 $G/bin/$b --kernel $G/orc/${k#s1.}/oracle.jsonl 2>&1 | head -c 50000000 > $f.full ;;
cm) CCV_OOE_STATS=$f.stats.json /usr/bin/time -v -o $f.time timeout 10800 $G/bin/$b --kernel $G/bench/${k#cm.}/oracle.jsonl --cycles 2000000000 2>&1 | head -c 50000000 > $f.full ;;
esac
