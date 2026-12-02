import re,json,glob,sys,os
def kv(s): return dict(re.findall(r'(\w+)=(\S+)',s))
for a in sys.argv[1:]:
    s1=n=chk=mm=uf=0
    for f in glob.glob(f'{a}/*.full'):
        t=open(f).read(); K=re.search(r'^KERNEL (.*)$',t,re.M)
        if not K: uf+=1; continue
        k=kv(K.group(1)); chk+=int(k['check_failures']); mm+=int(k['gpr_mismatch'])+int(k['pred_mismatch'])+int(k['mem_mismatch']); uf+=k['finished']!='1'
        if '/s1.' in f: s1+=int(k['cycles']); n+=1
    bw=[];cy=[];pk=[];st=[];ok=True
    for x in ['stream','streamw16','streamw32']:
        f=f'{a}/st.{x}.full'; t=open(f).read()
        K=kv(re.search(r'^KERNEL (.*)$',t,re.M).group(1)); R=kv(re.search(r'^READ (.*)$',t,re.M).group(1))
        rf=re.search(r'miu_memop_rec_full=(\d+)',t); c=json.load(open(f[:-5]+'.stats.json'))['counters']
        b=(int(R['lines'])-1)*128/(int(R['last'])-int(R['first'])); ok&=b>=8.0
        bw.append(f"{b:.2f}"); cy.append(K['cycles']); pk.append(R['tb_inflight_peak'])
        st.append(f"rs={c.get('stall.share.rs',0)} names={c.get('stall.share.names',0)} rob={c.get('retire.head_wait.rob_full',0)} rec={rf.group(1) if rf else 0}")
    print(f"{a}: {'PASS' if ok else 'miss'} B/cyc {'/'.join(bw)} cyc {'/'.join(cy)} S1 {s1}({n}) peak {'/'.join(pk)} chk {chk} mm {mm} unfin {uf}")
    for x,s in zip(['s','w16','w32'],st): print(f"    {x}: {s}")
