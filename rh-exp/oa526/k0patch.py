import sys
root=sys.argv[1] if len(sys.argv)>1 else '/home/user/rh-oa558'
def patch(path, pairs):
    s=open(path).read()
    for a,b in pairs:
        assert s.count(a)==1, (path, a[:70]); s=s.replace(a,b)
    open(path,'w').write(s)
H=root+'/sim/ooe/ooe_core.h'; CPP=root+'/sim/ooe/ooe_core.cpp'; K=root+'/sim/skel/kernel.cpp'
patch(H, [('namespace ccv {\n', '/// OA 580 (k0) RH scratch: dispatch pool-stall reasons since the RAU last looked (count only;\n/// peeks across the swap boundary). 1 rs_miu, 2 rob, 4 freelist, 8 share.\nextern unsigned g_rh_pool;\nnamespace ccv {\n', ),
          ('  void count(const std::string &k, uint64_t n = 1) { counters[k] += n; }',
           '  void count(const std::string &k, uint64_t n = 1) {\n    counters[k] += n;\n    if (k == "stall.rs_full.miu") g_rh_pool |= 1u;\n    else if (k == "stall.rob_full") g_rh_pool |= 2u;\n    else if (k == "stall.gpr_empty" || k == "stall.pred_empty") g_rh_pool |= 4u;\n    else if (k == "stall.share.rs" || k == "stall.share.names") g_rh_pool |= 8u;\n  }')])
patch(CPP, [('namespace ccv {\nnamespace ooe {\n', 'unsigned g_rh_pool = 0;   // OA 580 (k0) RH scratch\nnamespace ccv {\nnamespace ooe {\n')])
patch(K, [
  ('  void work() override {\n    const Ch &c = ch();\n    const uint64_t none = makeUid(IdClass::kNone, 0);\n    status();',
   '  void work() override {\n    pool_prev_ = g_rh_pool;   // OA 580 (k0): OOE pool stalls since RAU\'s last step\n    g_rh_pool = 0;\n    const Ch &c = ch();\n    const uint64_t none = makeUid(IdClass::kNone, 0);\n    status();'),
  ('  bool modeDecline() {\n',
   '''  unsigned pool_prev_ = 0;
  /// OA 580 (k0): classify a no-waiter demotion occ would decline, by the OOE pool stall bit.
  bool occCond() const { return slot_of_.size() + parked_.size() + waiting_.size() <= ccv::kTier1Warps; }
  void classify() {
    if (!occCond() || wanted()) return;
    if (!pool_prev_) { k_.hit("demote.occ_decl.nopool"); return; }
    k_.hit("demote.occ_decl.pool");
    if (pool_prev_ & 1u) k_.hit("demote.occ_decl.pool.rs_miu");
    if (pool_prev_ & 2u) k_.hit("demote.occ_decl.pool.rob");
    if (pool_prev_ & 4u) k_.hit("demote.occ_decl.pool.freelist");
    if (pool_prev_ & 8u) k_.hit("demote.occ_decl.pool.share");
  }
  const bool occpool_ = std::string(env("CCV_RAU_MODE", "evict")) == "occpool";
  bool modeDecline() {
    if (occ_ && occCond()) classify();
    if (occpool_ && occCond() && !wanted() && !pool_prev_) { k_.hit("demote.declined_occpool"); return true; }
'''),
  ('    if (!wanted()) k_.hit(free_.empty() ? "demote.no_waiter.slots_full" : "demote.no_waiter.slot_free");   // AR 463\n',
   '    if (!wanted()) k_.hit(free_.empty() ? "demote.no_waiter.slots_full" : "demote.no_waiter.slot_free");   // AR 463\n    if (!occ_ && !occpool_) classify();   // OA 580 (k0): evict/oversub/swap classify the demotion made\n'),
  ("'demote.no_waiter.slots_full','demote.no_waiter.slot_free']", "X")  # placeholder never present
][:2])
s=open(K).read()
i=s.index('  std::printf("RHBINS'); j=s.index('\n',i)
names=['demote.waiter','demote.no_waiter','demote.no_waiter.oversub','demote.no_waiter.not_oversub','demote.no_waiter.slots_full','demote.no_waiter.slot_free','demote.declined_occ','demote.declined_oversub','demote.declined_occpool','demote.occ_decl.pool','demote.occ_decl.nopool','demote.occ_decl.pool.rs_miu','demote.occ_decl.pool.rob','demote.occ_decl.pool.freelist','demote.occ_decl.pool.share']
line='  std::printf("RHBINS'+''.join(f' {n}=%llu' for n in names)+'\\n"'+''.join(f', (unsigned long long)(k.cover.count("{n}") ? k.cover.at("{n}") : 0)' for n in names)+');'
s=s[:i]+line+s[j:]
a='    if (!wanted()) k_.hit(free_.empty() ? "demote.no_waiter.slots_full" : "demote.no_waiter.slot_free");   // AR 463\n'
assert s.count(a)==1
s=s.replace(a, a+'    if (!occ_ && !occpool_) classify();   // OA 580 (k0): evict/oversub/swap classify the demotion made\n')
if 'extern unsigned g_rh_pool;' not in s:
    i=s.index('\nnamespace ccv {'); s=s[:i]+'\nextern unsigned g_rh_pool;'+s[i:]
open(K,'w').write(s); print('k0 patch applied')
