// syu_bar's bench (SYU tab rev 137, S18): the parent, row, cnt and pipe
// wired (rtl/syu/syu_bar.sv, test/syu/syu_bar_tb.sv), replays the model's
// per-cycle bar trace (sim/syu/syu_core.h BarRec, from `syu-test
// --trace-bar <dir>`) in lock-step.
//
// The bench plays only what comes from outside syu_bar: front's flops
// (D's candidate, the landing lead, fr, fx after the kill, O1, O2) and the
// kill (front's kv and kmask, SYU's mask input). Every net between the
// units is the units' own, so a unit that leans on a trace field its
// sibling computes differently diverges here, which the unit benches
// (each fed the others' values from the trace) cannot show.
//
// Checked against the model as each cycle starts: pipe's M after the kill
// and its view for the slices and ans, the pending count, bhold; cnt's
// rule, clear, phase, remainder, parities, xhold, the slot copy, the
// check-any bits, the drain's head and test, C1 and C2. As the cycle
// runs: complete's three copies (row's, cnt's and pipe's, S18) and
// default's agree with each other and with the model. As it ends: pipe's
// W, cnt's entries and check set, row's row-valid, covered and live lanes
// and its drain test. A trace stops at the cycle the model asserts.
//
// Usage: tb [--vcd <file>] <trace.sybr>...
// Exit 0 only with no mismatch and every coverage point hit.
#include "Vsyu_bar_tb.h"
#include "verilated.h"
#include "verilated_vcd_c.h"
#include "syu_core.h"

#include <algorithm>
#include <cstdarg>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <dirent.h>
#include <memory>
#include <string>
#include <vector>

using ccv::syu::BarRec;

namespace {

int g_argc;
char **g_argv;

struct Cov {
  const char *name;
  uint64_t n;
  bool need = true;
};
enum { kDflt, kCntFinal, kInitClr, kExit, kWrite, kPend, kKillX, kC2, kDrain, kNCov };
Cov g_cov[kNCov] = {{"default", 0}, {"count_final", 0}, {"init_clear", 0}, {"exit", 0}, {"write", 0},
                    {"pend", 0},    {"kill_x", 0},      {"c2", 0},         {"drain_test", 0}};
// A field of a wide (or narrow) Verilator signal.
template <class W> uint32_t bits(const W &w, unsigned lo, unsigned n) {
  uint32_t v = 0;
  for (unsigned i = 0; i != n; ++i) {
    const unsigned b = lo + i;
    v |= uint32_t((w[b / 32] >> (b % 32)) & 1u) << i;
  }
  return v;
}
uint32_t bits(uint64_t w, unsigned lo, unsigned n) { return uint32_t(w >> lo) & ((1u << n) - 1u); }

struct Bench {
  std::unique_ptr<VerilatedContext> ctx{new VerilatedContext};
  std::unique_ptr<Vsyu_bar_tb> m;
  std::unique_ptr<VerilatedVcdC> tfp;
  uint64_t t = 0, cycles = 0, checked = 0, fails = 0;
  std::string where;
  uint8_t seen[2][64] = {};   // pipe's array segments this trace has set (pipe_tb.cpp)
  uint32_t kmf = 0;           // front's kmask flop, loaded the cycle a kill lands
  explicit Bench(const char *vcd) {
    ctx->commandArgs(g_argc, g_argv);
    m.reset(new Vsyu_bar_tb(ctx.get()));
    if (vcd) {
      Verilated::traceEverOn(true);
      tfp.reset(new VerilatedVcdC);
      m->trace(tfp.get(), 99);
      tfp->open(vcd);
    }
    zero();
  }
  ~Bench() {
    if (tfp) tfp->close();
    m->final();
  }
  void half(int clk) {
    m->syu_core_clk = clk;
    m->eval();
    if (tfp) tfp->dump(t);
    ++t;
  }
  void tick() {
    half(0);
    half(1);
    ++cycles;
  }
  void zero() {
    m->kin_cb00h = 0; m->kinm_cb00h = 0; m->kmask_cb00h = 0;
    m->vb_cb00h = 0; m->qne_cb00h = 0; m->qhw_cb00h = 0; m->bvl_cb00h = 0; m->bpw_cb00h = 0; m->frv_cb00h = 0; m->frw_cb00h = 0; m->frsl_cb00h = 0;
    m->frc_cb00h = 0;
    m->fxa_cb00h = 0; m->fxw_cb00h = 0; m->fxwr_cb00h = 0; m->fxsl_cb00h = 0; m->fxslr_cb00h = 0; m->fxid_cb00h = 0; m->fxidr_cb00h = 0; m->fxidc_cb00h = 0; m->fxio_cb00h = 1; m->fxkd_cb00h = 0;
    m->fxis_cb00h = 0; m->fxgu_cb00h = 0; m->fxax_cb00h = 0; m->fxp_cb00h = 0; m->fxc_cb00h = 0; m->fxhd_cb00h = 0;
    m->fxent_cb00h = 0; m->fxoh_cb00h = 1;
    m->o1hit_cb00h = 0; m->o1k_cb00h = 0; m->o1sl_cb00h = 0; m->o1bs_cb00h = 0; m->o1ct_cb00h = 0;
    m->o2v_cb00h = 0; m->o2op_cb00h = 0; m->o2hit_cb00h = 0; m->o2sl_cb00h = 0; m->o2w_cb00h = 0; m->o2mk_cb00h = 0;
    m->o2bs_cb00h = 0; m->o2ct_cb00h = 0; m->o2ll_cb00h = 0;
  }
  void reset() {
    std::memset(seen, 0, sizeof seen);
    kmf = 0;
    zero();
    m->rst_n = 0;
    for (int i = 0; i != 3; ++i) tick();
    m->rst_n = 1;
    tick();   // the reset flop releases at this edge
  }
  void fail(uint64_t cyc, const char *fmt, ...) {
    ++fails;
    if (fails > 20) return;
    char buf[400];
    va_list ap;
    va_start(ap, fmt);
    std::vsnprintf(buf, sizeof buf, fmt, ap);
    va_end(ap);
    std::printf("syu_bar_tb: %s cycle %llu: %s\n", where.c_str(), (unsigned long long)cyc, buf);
  }
  template <class T> void eq(uint64_t cyc, const char *what, T rtl, T model) {
    ++checked;
    if (rtl != model)
      fail(cyc, "%s %llx, the model's %llx", what, (unsigned long long)rtl, (unsigned long long)model);
  }
};

std::vector<BarRec> load(const std::string &p) {
  std::vector<BarRec> v;
  std::FILE *f = std::fopen(p.c_str(), "rb");
  if (!f) return v;
  uint32_t hdr[3];
  if (std::fread(hdr, sizeof hdr, 1, f) != 1 || hdr[0] != ccv::syu::kBarMagic ||
      hdr[1] != ccv::syu::kBarVersion || hdr[2] != sizeof(BarRec)) {
    std::fprintf(stderr, "syu_bar_tb: %s: not a bar trace of this version\n", p.c_str());
    std::fclose(f);
    std::exit(2);
  }
  BarRec r;
  while (std::fread(&r, sizeof r, 1, f) == 1) v.push_back(r);
  std::fclose(f);
  return v;
}

unsigned g_stopped_fail = 0;

unsigned entOf(const BarRec &R, unsigned sl, unsigned id) { return (R.s_base[sl & 7u] + id) & 63u; }

// R's inputs from outside syu_bar: front's flops and the kill.
void drive(Bench &b, const BarRec &R, const BarRec *N) {
  auto *m = b.m.get();
  m->kin_cb00h = R.kin_v; m->kinm_cb00h = R.kin_mask;
  m->kmask_cb00h = b.kmf;
  m->vb_cb00h = R.b_land; m->qne_cb00h = R.q_ne; m->qhw_cb00h = R.q_hw;
  // SYU's bar port (S17 (1)): the valid a cycle ahead of landing, the
  // payload's warp as it lands.
  m->bvl_cb00h = N && N->b_land; m->bpw_cb00h = R.b_land ? R.b_warp : 0;
  m->frv_cb00h = R.r_v; m->frw_cb00h = R.r_warp; m->frsl_cb00h = R.r_slot;
  m->frc_cb00h = R.r_kind == 0 || R.r_kind == 3 || R.r_kind == 7;
  m->fxa_cb00h = R.fx_v; m->fxw_cb00h = R.fx_warp; m->fxwr_cb00h = R.fx_warp; m->fxsl_cb00h = R.fx_slot; m->fxslr_cb00h = R.fx_slot; m->fxid_cb00h = R.fx_id; m->fxidr_cb00h = R.fx_id; m->fxidc_cb00h = R.fx_id; m->fxio_cb00h = 1u << R.fx_id;
  m->fxkd_cb00h = R.fx_kind; m->fxis_cb00h = R.fx_issue; m->fxgu_cb00h = R.fx_guard;
  const uint32_t l = R.fx_issue & R.fx_guard;
  uint32_t c = 0;
  for (unsigned k = 0; k != 4; ++k) c |= uint32_t(__builtin_popcount(l >> (8 * k) & 0xFFu)) << (4 * k);
  m->fxc_cb00h = c;
  m->fxp_cb00h = __builtin_popcount(l);
  m->fxax_cb00h = R.fx_aux32; m->fxhd_cb00h = R.fx_held; m->fxent_cb00h = entOf(R, R.fx_slot, R.fx_id);
  m->fxoh_cb00h = uint64_t(1) << m->fxent_cb00h;
  m->o1hit_cb00h = R.o1_hit; m->o1k_cb00h = R.o1_k; m->o1sl_cb00h = R.o1_slot; m->o1bs_cb00h = R.o1_base;
  m->o1ct_cb00h = R.o1_count & 31u;
  m->o2v_cb00h = R.o2_v; m->o2op_cb00h = R.o2_v ? 1u << (R.o2_op & 3u) : 0; m->o2hit_cb00h = R.o2_hit;
  m->o2sl_cb00h = R.o2_slot; m->o2w_cb00h = R.o2_warp; m->o2mk_cb00h = R.o2_mask; m->o2bs_cb00h = R.o2_base;
  m->o2ct_cb00h = R.o2_count & 31u; m->o2ll_cb00h = R.o2_last;
}

// As R's cycle starts: pipe's M and cnt's state (the unit benches' checks).
void checkStart(Bench &b, const BarRec &R, const BarRec *P) {
  auto *m = b.m.get();
  const uint64_t cyc = R.cycle;
  // pipe.
  b.eq<unsigned>(cyc, "M valid", m->mv_tb, R.m_v);
  b.eq<unsigned>(cyc, "M holds a context of the kill's mask", m->bhold_o_cb01h, R.m_v && (b.kmf >> R.m_warp & 1u));
  b.eq<unsigned>(cyc, "pending count valid", m->pv_tb, R.p_v);
  if (R.p_v) {
    b.eq<unsigned>(cyc, "pending count entry", m->pe_tb, R.p_e);
    b.eq<unsigned>(cyc, "pending count", m->pn_tb, R.p_n);
  }
  if (R.m_v) {
    const unsigned k = R.m_kind;
    b.eq<unsigned>(cyc, "M arrive", m->mar_tb, R.m_arr);
    b.eq<unsigned>(cyc, "M exit", m->mex_tb, R.m_ext);
    b.eq<unsigned>(cyc, "M init", m->min_tb, k == 7);
    b.eq<unsigned>(cyc, "M warp", m->mw_o_cb01h, R.m_warp);
    b.eq<unsigned>(cyc, "M slot", m->msl_tb, R.m_slot);
    b.eq<unsigned>(cyc, "M id", m->mid_tb, R.m_id);
    b.eq<unsigned>(cyc, "M entry", m->ment_tb, entOf(R, R.m_slot, R.m_id));
    b.eq<uint32_t>(cyc, "M lanes", m->mln_tb, R.m_issue & R.m_guard);
    // Read only on M's write (P13's hold cycles write nothing; pipe_tb.cpp).
    if (R.m_arr && !R.m_clr && R.m_wr) {
      b.eq<unsigned>(cyc, "M segment not 0", m->msnz_tb, R.m_snz);
      b.eq<unsigned>(cyc, "M covers its live lanes", m->mown_tb, R.m_own);
    }
    if (R.m_ext) b.eq<unsigned>(cyc, "M exit's covered bits", m->mcv_tb, R.m_cov16);
    b.eq<unsigned>(cyc, "M kind wait", m->mkw_o_cb01h, k == 1);
    b.eq<unsigned>(cyc, "M kind wait.phase", m->mkp_o_cb01h, k == 2);
    b.eq<unsigned>(cyc, "M kind nanowait", m->mkn_o_cb01h, k == 4);
    b.eq<unsigned>(cyc, "M kind mwait", m->mkm_o_cb01h, k == 5);
    b.eq<unsigned>(cyc, "M kind arm", m->mka_o_cb01h, k == 6);
    const bool chg = k == 1 || k == 2 || k == 4 || k == 5 || k == 6;
    b.eq<uint32_t>(cyc, "M hit", m->mhit_o_cb01h, chg ? 1u << R.m_warp : 0u);
    b.eq<uint32_t>(cyc, "M timed", m->mt_o_cb01h, (k == 4 || k == 5) ? 1u << R.m_warp : 0u);
    b.eq<unsigned>(cyc, "M held", m->mheld_o_cb01h, R.m_held);
    b.eq<unsigned>(cyc, "M id", m->mid_o_cb01h, R.m_id);
    b.eq<uint32_t>(cyc, "M issue", m->missue_o_cb01h, R.m_issue);
    b.eq<uint32_t>(cyc, "M guard", m->mguard_o_cb01h, R.m_guard);
    b.eq<uint32_t>(cyc, "M aux", m->maux_o_cb01h, R.m_aux);
    b.eq<unsigned>(cyc, "M aux not 0", m->maxz_o_cb01h, R.m_aux != 0);
    if (k == 1 || k == 2) b.eq<uint32_t>(cyc, "M met lanes", m->mmet_o_cb01h, R.m_met);
    if (k == 1) b.eq<unsigned>(cyc, "M wait's parity", m->mpar_o_cb01h, R.m_par);
    b.eq<unsigned>(cyc, "M look-ahead", m->mla_o_cb01h, k == 3 || (k == 7 && (R.m_aux & 0x3ffu) == 0));
    if (k == 3 || k == 7) b.eq<unsigned>(cyc, "M look-ahead slot", m->mlsl_o_cb01h, R.m_slot);
    // cnt's view of M.
    if (R.m_arr) b.eq<unsigned>(cyc, "M default rule", m->mdf_tb, R.m_dflt);
    b.eq<unsigned>(cyc, "M clears", m->mclr_tb, R.m_clr);
    b.eq<unsigned>(cyc, "M count-rule arrive phase (mcwa)", m->mcwa_o_cb01h, R.m_cw);
    b.eq<unsigned>(cyc, "M init's first cycle (mi1)", m->mi1_tb, R.m_i1);
    if (R.m_arr && R.m_clr) b.eq<unsigned>(cyc, "M phase remainder", m->mrem_tb, R.m_rem);
  }
  // cnt.
  b.eq<unsigned>(cyc, "M final phase next", m->mnxf_tb, R.m_nxf);
  if (P)
    for (unsigned e = 0; e != 64; ++e) {
      char w[40];
      std::snprintf(w, sizeof w, "entry %u parity out", e);
      b.eq<uint32_t>(cyc, w, bits(uint64_t(m->parout_tb), e, 1), P->parity[e]);
    }
  b.eq<unsigned>(cyc, "xhold", m->xhold_o_cb01h, R.e_xhold);
  unsigned sv = 0, chka = 0;
  for (unsigned s = 0; s != 8; ++s) {
    sv |= unsigned(R.s_valid[s] != 0) << s;
    chka |= unsigned(P && P->check[s] != 0) << s;
    char w[40];
    std::snprintf(w, sizeof w, "slot %u contexts", s);
    b.eq<uint32_t>(cyc, w, m->smk_tb[s], R.s_mask[s]);
  }
  b.eq<unsigned>(cyc, "slot valid", m->sv_tb, sv);
  b.eq<unsigned>(cyc, "check any", m->chk_o_cb01h, chka);
  b.eq<unsigned>(cyc, "drain head", m->dhv_tb, R.dh_v);
  if (R.dh_v) {
    b.eq<unsigned>(cyc, "drain head slot", m->dhsl_tb, R.dh_slot);
    b.eq<unsigned>(cyc, "drain head id", m->dhid_tb, R.dh_id);
    b.eq<unsigned>(cyc, "drain head n = 0", m->dhn0_tb, R.dh_n0);
  }
  b.eq<unsigned>(cyc, "drain test", m->dtv_tb, R.dt_v);
  if (R.dt_v) {
    b.eq<unsigned>(cyc, "drain test slot", m->dtsl_tb, R.dt_slot);
    b.eq<unsigned>(cyc, "drain test id", m->dtid_tb, R.dt_id);
    b.eq<unsigned>(cyc, "drain test bit", m->dtok_tb, R.dt_ok);
  }
  b.eq<unsigned>(cyc, "C1", m->c1v_tb, R.c1_v);
  b.eq<uint32_t>(cyc, "C1 contexts", m->c1hit_o_cb01h, R.c1_v ? R.s_mask[R.c1_slot & 7u] : 0u);
  if (R.c1_v) {
    b.eq<unsigned>(cyc, "C1 slot", m->c1sl_tb, R.c1_slot);
    b.eq<unsigned>(cyc, "C1 id", m->c1id_tb, R.c1_id);
    b.eq<unsigned>(cyc, "C1 parity", m->c1par_tb, R.c1_par);
    b.eq<unsigned>(cyc, "C1 first", m->c1fst_tb, R.c1_first);
    b.eq<unsigned>(cyc, "C1 final", m->c1fin_tb, R.c1_final);
  }
  b.eq<unsigned>(cyc, "C2", m->c2v_tb, R.c2_v);
  b.eq<uint32_t>(cyc, "C2 contexts", m->c2hit_o_cb01h, R.c2_v ? R.s_mask[R.c2_slot & 7u] : 0u);
  if (R.c2_v) {
    b.eq<unsigned>(cyc, "C2 id", m->c2id_o_cb01h, R.c2_id);
    b.eq<unsigned>(cyc, "C2 parity", m->c2par_o_cb01h, R.c2_par);
    b.eq<unsigned>(cyc, "C2 first", m->c2first_o_cb01h, R.c2_first);
    b.eq<unsigned>(cyc, "C2 final", m->c2final_o_cb01h, R.c2_final);
  }
}

// As the cycle runs: complete's and default's three copies.
void checkCopies(Bench &b, const BarRec &R) {
  auto *m = b.m.get();
  const uint64_t cyc = R.cycle;
  const unsigned mc = m->mcomp_tb, df = m->dflt_tb;
  b.eq<unsigned>(cyc, "complete's copies (pipe, cnt, row) agree", mc == 0 || mc == 7, 1u);
  b.eq<unsigned>(cyc, "default's copies (pipe, cnt, row) agree", df == 0 || df == 7, 1u);
  b.eq<unsigned>(cyc, "M completes", mc & 1u, R.e_mcomp);
  b.eq<unsigned>(cyc, "default completion", df & 1u, R.e_dflt);
}

// As R's cycle ends: pipe's W, cnt's entries, row's state.
void checkEnd(Bench &b, const BarRec &R) {
  auto *m = b.m.get();
  const uint64_t cyc = R.cycle;
  b.eq<unsigned>(cyc, "M writes its row", m->wv_tb, R.w_v);
  if (R.w_v) {
    b.eq<unsigned>(cyc, "write row", m->wrow_tb, R.w_row);
    b.eq<unsigned>(cyc, "write array", m->warr_tb, R.w_arr);
    uint8_t &seen = b.seen[R.w_arr & 1][R.w_row & 63];
    if (R.m_v && R.m_id / 8 == R.w_arr) seen |= uint8_t(1u << (R.m_id % 8));
    for (unsigned i = 0; i != 8; ++i) {
      if (R.w_data[i]) seen |= uint8_t(1u << i);
      if (!(seen >> i & 1u)) continue;
      char w[40];
      std::snprintf(w, sizeof w, "write segment %u", i);
      b.eq<uint32_t>(cyc, w, m->wdat_tb[i], R.w_data[i]);
    }
  }
  for (unsigned e = 0; e != 64; ++e) {
    char w[40];
    std::snprintf(w, sizeof w, "entry %u n", e);
    b.eq<uint32_t>(cyc, w, bits(m->n_tb, 10 * e, 10), R.n[e]);
    std::snprintf(w, sizeof w, "entry %u counter", e);
    b.eq<uint32_t>(cyc, w, bits(m->cnt_tb, 10 * e, 10), R.counter[e]);
    std::snprintf(w, sizeof w, "entry %u parity", e);
    b.eq<uint32_t>(cyc, w, bits(uint64_t(m->par_tb), e, 1), R.parity[e]);
  }
  for (unsigned s = 0; s != 8; ++s) {
    char w[40];
    std::snprintf(w, sizeof w, "slot %u check set", s);
    b.eq<uint32_t>(cyc, w, bits(m->chk_tb, 16 * s, 16), R.check[s]);
  }
  for (unsigned v = 0; v != 32; ++v) {
    char w[40];
    std::snprintf(w, sizeof w, "context %u row-valid", v);
    b.eq<unsigned>(cyc, w, (m->rv_tb[v / 2] >> (v % 2 * 16)) & 0xffffu, R.rv[v]);
    std::snprintf(w, sizeof w, "context %u covered", v);
    b.eq<unsigned>(cyc, w, (m->cov_tb[v / 2] >> (v % 2 * 16)) & 0xffffu, R.cov[v]);
    std::snprintf(w, sizeof w, "context %u live", v);
    b.eq<uint32_t>(cyc, w, m->live_tb[v], R.live[v]);
    std::snprintf(w, sizeof w, "context %u live-non-zero", v);
    b.eq<unsigned>(cyc, w, m->lnz_tb >> v & 1u, R.live[v] != 0);
  }
  b.eq<unsigned>(cyc, "row's drain test", m->rdtv_tb, R.e_dtv);
  if (R.e_dtv) b.eq<unsigned>(cyc, "row's drain test completes", m->rdtc_tb, R.e_dtc);
}

void replay(Bench &b, const std::vector<BarRec> &recs, const std::string &name, unsigned idle_x) {
  b.where = name;
  const uint64_t f0 = b.fails;
  b.reset();
  size_t n = 0;
  for (; n != recs.size(); ++n) {
    const BarRec &R = recs[n];
    if (R.fails) { ++g_stopped_fail; break; }
    const BarRec *P = n ? &recs[n - 1] : nullptr;
    checkStart(b, R, P);
    b.zero();
    drive(b, R, n + 1 < recs.size() ? &recs[n + 1] : nullptr);
    b.half(0);
    checkCopies(b, R);
    b.half(1);
    ++b.cycles;
    checkEnd(b, R);
    if (R.kin_v) b.kmf = R.kin_mask;
    if (R.e_dflt) ++g_cov[kDflt].n;
    if (R.m_clr && R.m_arr && R.m_wr) ++g_cov[kCntFinal].n;
    if (R.m_clr && R.m_v && R.m_kind == 7) ++g_cov[kInitClr].n;
    if (R.m_v && R.m_ext) ++g_cov[kExit].n;
    if (R.w_v) ++g_cov[kWrite].n;
    if (R.p_v) ++g_cov[kPend].n;
    if (R.kin_v && R.fx_v) ++g_cov[kKillX].n;
    if (R.c2_v) ++g_cov[kC2].n;
    if (R.e_dtv) ++g_cov[kDrain].n;
  }
  b.zero();
  for (uint64_t k = 0; k != idle_x * (n + 5); ++k) b.tick();
  std::printf("syu_bar_tb: %s: %zu of %zu records, %s\n", name.c_str(), n, recs.size(),
              b.fails == f0 ? "match" : "MISMATCH");
}

std::vector<std::string> traceDir(const char *dir) {
  std::vector<std::string> v;
  if (DIR *d = opendir(dir)) {
    while (dirent *e = readdir(d)) {
      const std::string n = e->d_name;
      // Not activity: an exhaustive sweep (a test named *-sweep, e.g.
      // p13-sweep) and a worst-case bound test (*-bound, e.g. credit-check-bound,
      // which fills every entry to assert a CHECK's bound) check correctness in
      // lock-step, but no workload repeats them.
      if (n.find("-sweep.sybr") != std::string::npos || n.find("-bound.sybr") != std::string::npos) continue;
      if (n.size() > 5 && n.compare(n.size() - 5, 5, ".sybr") == 0) v.push_back(std::string(dir) + "/" + n);
    }
    closedir(d);
  }
  std::sort(v.begin(), v.end());
  return v;
}

}  // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  g_argv = argv;
  const char *vcd = nullptr, *scen = nullptr;
  std::vector<std::string> traces;
  for (int i = 1; i < argc; ++i) {
    if (!std::strcmp(argv[i], "--vcd") && i + 1 < argc) vcd = argv[++i];
    else if (!std::strcmp(argv[i], "--cg") && i + 1 < argc) {
      scen = argv[++i];
      if (i + 1 < argc) vcd = argv[++i];
    } else if (argv[i][0] != '+') traces.push_back(argv[i]);
  }
  if (scen) {
    const char *env = std::getenv("CCV_SYU_TRACE_DIR");
    std::string dir = env ? env : std::string(argv[0]).substr(0, std::string(argv[0]).find_last_of('/') + 1) + "trace";
    if (dir == "trace" && !env) dir = "./trace";
    traces = std::strcmp(scen, "idle") ? traceDir(dir.c_str()) : std::vector<std::string>();
    if (std::strcmp(scen, "idle") && traces.empty()) {
      std::fprintf(stderr, "syu_bar_tb: --cg %s: no traces in %s\n", scen, dir.c_str());
      return 2;
    }
  }
  Bench b(vcd);
  if (scen && !std::strcmp(scen, "idle")) {
    b.reset();
    for (int i = 0; i != 2000; ++i) b.tick();
  }
  if (scen && !std::strcmp(scen, "high")) { const auto once = traces; traces.insert(traces.end(), once.begin(), once.end()); }
  for (const auto &p : traces) {
    const auto recs = load(p);
    replay(b, recs, p.substr(p.find_last_of('/') + 1), scen && !std::strcmp(scen, "medium") ? 2 : 0);
  }
  unsigned miss = 0;
  if (!scen) {
    for (unsigned k = 0; k != kNCov; ++k)
      if (g_cov[k].need && !g_cov[k].n) { ++miss; std::printf("syu_bar_tb: coverage %s not hit\n", g_cov[k].name); }
    std::printf("syu_bar_tb: coverage:");
    for (unsigned k = 0; k != kNCov; ++k) std::printf(" %s=%llu", g_cov[k].name, (unsigned long long)g_cov[k].n);
    std::printf("\nsyu_bar_tb: traces stopped at a model assertion %u\n", g_stopped_fail);
  }
  const bool ok = !b.fails && !miss;
  std::printf("syu_bar_tb: %zu traces, %llu cycles, %llu checks, %llu mismatches, %u coverage points missed: %s\n",
              traces.size(), (unsigned long long)b.cycles, (unsigned long long)b.checked,
              (unsigned long long)b.fails, miss, ok ? "PASS" : "FAIL");
  return ok ? 0 : 1;
}
