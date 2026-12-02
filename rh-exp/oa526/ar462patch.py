import sys
p=sys.argv[1] if len(sys.argv)>1 else '/home/user/rh-oa558/sim/skel/kernel.cpp'; s=open(p).read()
def rep(a,b):
    global s; assert s.count(a)==1, a[:70]; s=s.replace(a,b)
SW='  const bool swap_ = std::string(env("CCV_RAU_MODE", "evict")) == "swap";\n'
rep(SW, SW + '''  /// AR 462 / OA 579 scratch (RH local): CCV_RAU_MODE=occ demotes only while unexited warps exceed the
  /// slots; CCV_RAU_MODE=oversub only while a launched warp lacks a slot or a launch waits.
  const bool occ_ = std::string(env("CCV_RAU_MODE", "evict")) == "occ";
  const bool oversub_ = std::string(env("CCV_RAU_MODE", "evict")) == "oversub";
  bool modeDecline() {
    if (occ_ && slot_of_.size() + parked_.size() + waiting_.size() <= ccv::kTier1Warps) { k_.hit("demote.declined_occ"); return true; }
    if (oversub_ && parked_.empty() && waiting_.empty()) { k_.hit("demote.declined_oversub"); return true; }
    return false;
  }
''')
rep('        (swap_ && !wanted()))\n      return;', '        (swap_ && !wanted()) || modeDecline())\n      return;')
W='    k_.hit(wanted() ? "demote.waiter" : "demote.no_waiter");   // RH local count (AR 460 / OA 577)\n'
rep(W, W + '    if (!wanted()) k_.hit(!parked_.empty() || !waiting_.empty() ? "demote.no_waiter.oversub" : "demote.no_waiter.not_oversub");   // OA 579\n    if (!wanted()) k_.hit(free_.empty() ? "demote.no_waiter.slots_full" : "demote.no_waiter.slot_free");   // AR 463\n')
i=s.index('  std::printf("RHBINS'); j=s.index('\n',i)
names=['demote.waiter','demote.no_waiter','demote.no_waiter.oversub','demote.no_waiter.not_oversub','demote.declined_occ','demote.declined_oversub','demote.no_waiter.slots_full','demote.no_waiter.slot_free']
line='  std::printf("RHBINS'+''.join(f' {n}=%llu' for n in names)+'\\n"'+''.join(f', (unsigned long long)(k.cover.count("{n}") ? k.cover.at("{n}") : 0)' for n in names)+');'
s=s[:i]+line+s[j:]
open(p,'w').write(s); print('ar462 patch applied')
