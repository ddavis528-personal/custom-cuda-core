# build <worktree> <listfile> <name> : params + regen + copy binary. BASE as oa541/oa546.
G=/home/user/rh-jobs/oa526
build() { local wt=$1 lst=$2 n=$3 extra; extra=$(grep "^$n " $lst | cut -d' ' -f2-)
  [ -s $G/bin/$n ] && return 0
  ( cd $wt; git checkout -q -- params/ccv_params.json docs rtl 2>/dev/null
    python3 $G/setp.py CCV_MIU_MEMOPS_INFLIGHT=160 CCV_P_TIMEOUT_MEMOP=262144 CCV_P_TIMEOUT_UOP=262144 CCV_P_RS_MIU=128 $extra
    python3 $G/fixp.py > $L/params-$n.log 2>&1 || { echo "   build $n PARAMS FAILED" >> $S; git checkout -q -- params/ccv_params.json; exit 1; }
    git diff params/ccv_params.json > $L/params-$n.diff
    rm -f build/skel/ccv-skel; t0=$(date +%s); tools/regen.sh > $L/regen-$n.log 2>&1
    git checkout -q -- params/ccv_params.json docs rtl 2>/dev/null
    [ -s build/skel/ccv-skel ] && cp build/skel/ccv-skel $G/bin/$n.tmp && mv $G/bin/$n.tmp $G/bin/$n && echo "   built $n $(( $(date +%s)-t0 ))s" >> $S || { echo "   build $n FAILED" >> $S; exit 1; } ); }
