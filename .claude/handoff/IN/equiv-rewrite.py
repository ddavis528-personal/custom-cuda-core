import sys,os,re,subprocess,glob
sys.path.insert(0,"/home/user/in-handoff/tools"); import ccv_slang
old,new,m,work=sys.argv[1:5]
def rd(tree):
    files=[tree+"/rtl/ccv_assert_pkg.sv"]+sorted(glob.glob(tree+"/rtl/generated/*.sv"))+sorted(f for f in glob.glob(tree+"/rtl/**/*.sv",recursive=True) if not re.search(r"/rtl/(lint|top|ctech|generated)/",f) and not f.endswith("ccv_assert_pkg.sv"))+sorted(glob.glob(tree+"/rtl/ctech/sim/*.sv"))
    return ccv_slang.read_cmd(files,m,formal=True).replace("read_slang ","read_slang --best-effort-hierarchy ",1).replace(" -I rtl/"," -I "+tree+"/rtl/")
def side(tree,name):
    return "%s; hierarchy -top %s; blackbox * %s %%d ccv_common_array_cg* %%d ccv_common_clk* %%d ccv_common_ctech* %%d; proc; chformal -remove; flatten; async2sync; memory; opt_clean; rename %s %s; design -stash %s"%(rd(tree),m,m,m,name,name)
script="; ".join([side(old,"gold"),side(new,"gate"),"design -copy-from gold -as gold gold","design -copy-from gate -as gate gate","design -copy-from gold =A:blackbox",
  "equiv_make gold gate eq","hierarchy -top eq","equiv_simple -undef","equiv_struct","equiv_simple -undef","delete t:* t:$* %d","setundef -anyseq -undriven","equiv_induct -undef","equiv_status -assert"])
r=subprocess.run(["yosys","-q","-l",work+"/"+m+".log","-p",script],capture_output=True,text=True,cwd=old)
st=re.findall(r"Found (\d+) \$equiv cells.*|Of those cells (\d+) are proven and (\d+) are unproven",open(work+"/"+m+".log").read())
print(m, "PASS" if r.returncode==0 else "FAIL", " ".join(open(work+"/"+m+".log").read().split("equiv_status")[-1].splitlines()[1:4])[:160] if r.returncode else "")
