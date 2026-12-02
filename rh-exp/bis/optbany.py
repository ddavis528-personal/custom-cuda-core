import sys
p=sys.argv[1]+'/sim/miu/miu_block.cpp'; s=open(p).read()
def rep(a,b):
    global s; assert s.count(a)==1, ('MISS', a[:60]); s=s.replace(a,b)
rep("      ++job_.next;\n",
    "      ++job_.next;\n      if (rh_optb_ && !job_.store && !job_.atom && !job_.walk && job_.next == job_.lines.size() &&\n          job_.back < job_.lines.size() && rh_early_.insert(job_.tid).second) freeEntry(job_.memop_slot);   // RH scratch OPTB\n")
rep("    if (!entries_[slot]) {\n      k_.fail(\"miu: a last completion on slot",
    "    if (rh_early_.erase(tid)) return;   // RH scratch OPTB\n    if (!entries_[slot]) {\n      k_.fail(\"miu: a last completion on slot")
rep("  const unsigned recs_ = [] {",
    "  const bool rh_optb_ = [] { const char *v = std::getenv(\"RH_OPTB\"); return v && *v == '1'; }();\n  std::set<uint64_t> rh_early_;\n  const unsigned recs_ = [] {")
open(p,'w').write(s); print('optbany applied')
