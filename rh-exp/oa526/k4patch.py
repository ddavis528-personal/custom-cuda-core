import sys
p=(sys.argv[1] if len(sys.argv)>1 else '/home/user/rh-oa558')+'/sim/skel/kernel.cpp'; s=open(p).read()
a='''  bool modeDecline(unsigned w) {
    if (occ_ && occCond()) classify(w);
'''
b='''  /// AR 465 (k4) RH scratch: occmo3 = occ unless the warp has 3+ memops at MIU; mo3 = only with 3+.
  const bool occmo3_ = std::string(env("CCV_RAU_MODE", "evict")) == "occmo3";
  const bool mo3_ = std::string(env("CCV_RAU_MODE", "evict")) == "mo3";
  unsigned memopsOut(unsigned w) const { return w < 64 ? g_rh_miu_out[w] : 0; }
  bool modeDecline(unsigned w) {
    if (occ_ && occCond()) classify(w);
    if (occmo3_ && occCond() && !wanted() && memopsOut(w) < 3) { k_.hit("demote.declined_occmo3"); return true; }
    if (mo3_ && memopsOut(w) < 3) { k_.hit("demote.declined_mo3"); return true; }
'''
assert s.count(a)==1; s=s.replace(a,b)
a2='    if (!occ_ && !occpool_) classify(w);   // OA 580 (k0)'
assert s.count(a2)==1; s=s.replace(a2,'    if (!occ_ && !occpool_ && !occmo3_ && !mo3_) classify(w);   // OA 580 (k0)')
a3="  std::printf(\"RHBINS"
i=s.index(a3); j=s.index('\n',i); line=s[i:j]
line=line.replace(' demote.occ_decl.pool=%llu',' demote.declined_occmo3=%llu demote.declined_mo3=%llu demote.occ_decl.pool=%llu',1)
line=line.replace(', (unsigned long long)(k.cover.count("demote.occ_decl.pool") ?', ', (unsigned long long)(k.cover.count("demote.declined_occmo3") ? k.cover.at("demote.declined_occmo3") : 0), (unsigned long long)(k.cover.count("demote.declined_mo3") ? k.cover.at("demote.declined_mo3") : 0), (unsigned long long)(k.cover.count("demote.occ_decl.pool") ?',1)
assert 'declined_mo3=%llu' in line and 'k.cover.at("demote.declined_mo3")' in line
s=s[:i]+line+s[j:]
a4='    if (occpool_ && occCond() && !wanted() && !pool_prev_) { k_.hit("demote.declined_occpool"); return true; }'
assert s.count(a4)==1; s=s.replace(a4,'    if (occpool_ && occCond()) classify(w);   // k4: pool reasons under occpool\n'+a4)
open(p,'w').write(s); print('k4 patch applied')
