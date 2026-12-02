# AR 459 (f): per-1k-cycle RAU occupancy over the w32 plateau, from a --trace file.
import sys,importlib.util,collections
spec=importlib.util.spec_from_file_location('t2p','/home/user/rh-oa558/tools/trace2perfetto.py'); m=importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
_,recs=m.read_trace(sys.argv[1]); recs.sort(key=lambda r:r[0])
XFER=11; READY=43; MIG=42; SLOTS=4; WARPS=32
last=recs[-1][0]; lo=int(last*float(sys.argv[2])) if len(sys.argv)>2 else int(last*0.1); hi=int(last*float(sys.argv[3])) if len(sys.argv)>3 else int(last*0.9)
parked=set(); ready=set(); dirs=collections.Counter(); first_dir={}
acc=collections.Counter(); n=0; prev=lo
def sample(c0,c1):
    span=c1-c0
    if span<=0: return
    acc['parked']+=len(parked)*span; acc['ready_parked']+=len(ready&parked)*span
    acc['free']+=max(0,SLOTS-(WARPS-len(parked)))*span; acc['cyc']+=span
    acc['ready_pk']=max(acc['ready_pk'],len(ready&parked)); acc['parked_pk']=max(acc['parked_pk'],len(parked))
for (cyc,uid,t,unit,a,b,c) in recs:
    if t!=XFER or a not in (READY,MIG): continue
    if lo<=cyc<hi: sample(max(prev,lo),cyc); prev=cyc
    if a==READY:
        w=b&0x1f; ready.add(w)
        if lo<=cyc<hi: acc['ready_rep']+=1
    else:
        w=(b>>6)&0x1f; d=(b>>5)&1; first_dir.setdefault(w,d); dirs[d]+=1
        if d==first_dir[w]: parked.add(w); ready.discard(w)
        else: parked.discard(w); ready.discard(w)
        if lo<=cyc<hi: acc['mig_out' if d==first_dir[w] else 'mig_in']+=1
sample(max(prev,lo),hi)
k=1000.0/acc['cyc'] if acc['cyc'] else 0
print(f"{sys.argv[1].split('/')[-1]}: plateau {lo}-{hi} ({acc['cyc']} cyc) | mean parked {acc['parked']/acc['cyc']:.1f} (pk {acc['parked_pk']}) | mean ready-parked {acc['ready_parked']/acc['cyc']:.2f} (pk {acc['ready_pk']}) | mean free slots {acc['free']/acc['cyc']:.2f} | per 1k: ready reports {acc['ready_rep']*k:.2f}, demotions {acc['mig_out']*k:.2f}, restores {acc['mig_in']*k:.2f} | dir counts {dict(dirs)}")
