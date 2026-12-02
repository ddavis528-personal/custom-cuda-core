import sys
p=(sys.argv[1] if len(sys.argv)>1 else '/home/user/rh-wa3')+'/sim/miu/miu_block.cpp'; s=open(p).read()
def rep(a,b):
    global s; assert s.count(a)==1, a[:80]; s=s.replace(a,b)
# arms 3-5: relax MI's gating by env (RH scratch)
rep("        if (!j.store && !j.walk && !j.atom && !j.spm && !j.rmw && !j.cmpl_sent &&",
    "        if (!j.store && !j.walk && !j.atom && !j.spm && !j.rmw && (rh_no_cmplsent_ || !j.cmpl_sent) &&")
rep("            (j.rec || (j.global && j.due && now_ + early_ > j.due && j.back < j.lines.size())) &&",
    "            (rh_no_recdue_ || j.rec || (j.global && j.due && now_ + early_ > j.due && j.back < j.lines.size())) &&")
# arm 1: RH's OPTB (OI-288, TI-652's point) ported: a plain load frees at its last line's send while lines are owed
rep("      ++job_.next;\n      used |= 1u << s;\n",
    "      ++job_.next;\n      if (rh_optb_ && !job_.store && !job_.walk && !job_.atom && !job_.spm && !job_.rmw && !job_.cmpl_sent &&\n          job_.next == job_.lines.size() && job_.back < job_.lines.size() && early_free_.insert(job_.tid).second) {\n        freeEntry(job_.memop_slot);   // RH scratch: OPTB port\n        pbin(\"rh_optb_free\");\n      }\n      used |= 1u << s;\n")
rep("  std::set<uint64_t> early_free_;", "  const bool rh_optb_ = envOn(\"RH_OPTB\"), rh_no_recdue_ = envOn(\"RH_NO_RECDUE\"), rh_no_cmplsent_ = envOn(\"RH_NO_CMPLSENT\");   // RH scratch (WA-3 B)\n  std::set<uint64_t> early_free_;")
open(p,'w').write(s); print('optb port applied')
