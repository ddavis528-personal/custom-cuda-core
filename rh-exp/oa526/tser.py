import json,collections,sys,importlib.util
spec=importlib.util.spec_from_file_location('t2p','/home/user/rh-oa558/tools/trace2perfetto.py'); m=importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
sch=json.load(open('/home/user/rh-oa558/schema/events.json')); ID={e['name']:e['id'] for e in sch['events']}
REQ,RSP,MEMOP,DEC=int(sys.argv[2]),int(sys.argv[3]),9,2
_,recs=m.read_trace(sys.argv[1]); W=int(sys.argv[4]) if len(sys.argv)>4 else 2000
last=recs[-1][0]; nb=last//W+1
S=collections.defaultdict(lambda:[0]*nb)
parked=set(); par=[0]*nb; parpk=[0]*nb
trig=collections.Counter()
inflight=0; infl_sum=[0]*nb; infl_pk=[0]*nb; prevc=0
recs.sort(key=lambda r:r[0])
for (cyc,uid,t,unit,a,b,c) in recs:
    w=cyc//W
    if t==ID['EV_CH_XFER']:
        if a==REQ: inflight+=1; S['req'][w]+=1
        elif a==RSP: inflight-=1
        elif a==MEMOP: S['memop'][w]+=1
        elif a==DEC: S['dec_uop'][w]+=1
        infl_pk[w]=max(infl_pk[w],inflight)
    elif t==ID['EV_OOE_DECQ_FULL']: S['decq_full'][w]+=1
    elif t==ID['EV_ISSUE']: S['issue'][w]+=1
    elif t==ID['EV_RETIRE']: S['retire'][w]+=1
    elif t==ID['EV_DISPATCH']: S['dispatch'][w]+=1
    elif t==ID['EV_OOE_DEMOTE_TRIGGER']: S['trig'][w]+=1; trig[b]+=1
    elif t==ID['EV_RCU_MIG_PAIR']:
        if b==0: parked.add(a)
        else: parked.discard(a)
        S['mig'][w]+=1
    elif t==ID['EV_RCU_RESTORE_DONE']: S['restore_done'][w]+=1
    elif t==ID['EV_RCU_IDLE']: S['rcu_idle_ev'][w]+=1
    par[w]=len(parked); parpk[w]=max(parpk[w],len(parked))
print('trigger types (0 mlc,1 barrier,2 fallback):',dict(trig))
keys=['dec_uop','dispatch','issue','retire','memop','req','decq_full','trig','mig','restore_done']
print('win(start)'.ljust(10),' '.join(k[:9].rjust(9) for k in keys),'linesPk parkedPk')
for i in range(nb):
    print(str(i*W).ljust(10),' '.join(str(S[k][i]).rjust(9) for k in keys),str(infl_pk[i]).rjust(7),str(parpk[i]).rjust(8))
