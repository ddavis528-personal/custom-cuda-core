import json,sys,re
p='params/ccv_params.json'; t=open(p).read()
for kv in sys.argv[1:]:
    n,v=kv.split('=')
    t,c=re.subn(r'("name": "%s",\s*\n\s*"value": )[^,\n]+'%n, r'\g<1>'+v, t)
    assert c==1,(n,c)
open(p,'w').write(t)
