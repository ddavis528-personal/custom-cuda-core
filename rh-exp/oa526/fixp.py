# Apply gen-params' derive fixes ("set it to N") until params settle; refuse on a broken require. Run from a worktree root.
import sys
import importlib.util,json,re,sys
import os; sys.path.insert(0, os.path.abspath('tools'))
spec=importlib.util.spec_from_file_location('gp','tools/gen-params.py'); gp=importlib.util.module_from_spec(spec); spec.loader.exec_module(gp)
p='params/ccv_params.json'
for it in range(50):
    d=json.load(open(p)); bad=gp.check_derived(d)
    fixes=[re.match(r'(\w+) = -?\d+, but .* set it to (-?\d+)$',b) for b in bad]
    fixes=[m for m in fixes if m]
    if not fixes: break
    t=open(p).read()
    for m in fixes:
        n,v=m.group(1),m.group(2); print('fix',n,v)
        t,c=re.subn(r'("name": "%s",\s*\n\s*"value": )[^,\n]+'%n, r'\g<1>'+v, t); assert c==1,(n,c)
    open(p,'w').write(t)
bad=gp.check_derived(json.load(open(p)))
if bad:
    for b in bad: print(b)
    sys.exit(1)
print('params ok')
