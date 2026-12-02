import sys
root=sys.argv[1] if len(sys.argv)>1 else '/home/user/rh-oa558'
def patch(path, pairs):
    s=open(path).read()
    for a,b in pairs:
        assert s.count(a)==1, (path, a[:70]); s=s.replace(a,b)
    open(path,'w').write(s)
M=root+'/sim/miu/miu_block.cpp'; K=root+'/sim/skel/kernel.cpp'
patch(M, [
 ('namespace ccv {\nnamespace skel {\nnamespace {\n', '/// AR 465 (k2) RH scratch: memops accepted and not yet completed, per warp (count only).\nunsigned g_rh_miu_out[64] = {};\nnamespace ccv {\nnamespace skel {\nnamespace {\n'),
 ('          const unsigned w = unsigned(get(m.payload, c.ooe_miu, "warp_id"));\n          const unsigned cs = unsigned(get(m.payload, c.ooe_miu, "cta_slot"));\n',
  '          const unsigned w = unsigned(get(m.payload, c.ooe_miu, "warp_id"));\n          if (w < 64 && !rh_w_.count(m.tid)) { rh_w_[m.tid] = w; ++g_rh_miu_out[w]; }   // AR 465 (k2)\n          const unsigned cs = unsigned(get(m.payload, c.ooe_miu, "cta_slot"));\n'),
 ('  void sendCmpl(unsigned slot, const Bits &m, uint64_t tid) {\n    const Ch &c = ch();\n',
  '  std::map<uint64_t, unsigned> rh_w_;   ///< AR 465 (k2): memop tid -> warp, until its completion\n  void sendCmpl(unsigned slot, const Bits &m, uint64_t tid) {\n    const Ch &c = ch();\n    { auto it = rh_w_.find(tid); if (it != rh_w_.end()) { if (g_rh_miu_out[it->second]) --g_rh_miu_out[it->second]; rh_w_.erase(it); } }   // AR 465 (k2)\n'),
])
s=open(K).read()
for a,b in [
 ('extern unsigned g_rh_pool;', 'extern unsigned g_rh_pool;\nextern unsigned g_rh_miu_out[64];'),
 ('  void classify() {\n    if (!occCond() || wanted()) return;\n',
  '  void classify(unsigned w) {\n    if (!occCond() || wanted()) return;\n    { const unsigned n = w < 64 ? g_rh_miu_out[w] : 0; const std::string b = "k2.out." + std::to_string(n < 16 ? n : 16); k_.hit(b.c_str()); }   // AR 465 (k2): its memops at MIU (16 = 16+)\n'),
 ('  bool modeDecline() {\n    if (occ_ && occCond()) classify();\n', '  bool modeDecline(unsigned w) {\n    if (occ_ && occCond()) classify(w);\n'),
 ('(swap_ && !wanted()) || modeDecline())', '(swap_ && !wanted()) || modeDecline(w))'),
 ('    if (!occ_ && !occpool_) classify();   // OA 580 (k0)', '    if (!occ_ && !occpool_) classify(w);   // OA 580 (k0)'),
]:
    assert s.count(a)==1, a[:70]; s=s.replace(a,b)
i=s.index('  std::printf("RHBINS'); j=s.index('\n',i)
s=s[:j+1]+'  std::printf("K2BINS");\n  for (const auto &kv : k.cover)\n    if (kv.first.compare(0, 7, "k2.out.") == 0) std::printf(" %s=%llu", kv.first.c_str(), (unsigned long long)kv.second);\n  std::printf("\\n");\n'+s[j+1:]
open(K,'w').write(s); print('k2 patch applied')
