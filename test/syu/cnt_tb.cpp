// syu_bar_cnt's bench (SYU tab rev 126, S18): syu_bar_cnt alone
// (test/syu/syu_bar_cnt_tb.sv) replays the model's per-cycle bar trace
// (sim/syu/syu_core.h BarRec, from `syu-test --trace-bar <dir>`) in
// lock-step.
//
// The bench plays front's flops (the D lead, fx, O1's op kind, slot, base
// and count, O2), pipe's M register (after the kill: its kind, entry, new
// lanes, own and segment-not-0 bits, an exit's lanes) and row's (cov_pre
// and rv_other for M's arrive, every context's row-valid and live lanes,
// the drain's test completing) from the record.
//
// Checked against the model as each cycle starts: M's rule (default,
// count clear, final phase next), xhold, the slot copy, the drain's head
// (and its n = 0) and test (and its check bit), the per-slot check-any
// bits, C1 and C2 (the slices' hit vectors, id, parity, first, final).
// As each cycle ends: all 64 entries (n, counter, parity), the check set,
// and the n = 0 bits of each live slot's ids. A trace stops at the cycle
// the model asserts (an injection no hardware makes).
//
// Usage: tb [--vcd <file>] <trace.sybr>...
//        tb --cg <idle|medium|high> <vcd>   (tools/check-cg.py; the traces
//          from $CCV_SYU_TRACE_DIR, else trace/ beside the bench, which
//          test/syu/cg-build.sh writes). idle: reset, then 2000 cycles of
//          nothing. high: every trace back to back, twice. medium: the same,
//          each trace followed by twice its length idle.
// Exit 0 only with no mismatch and every coverage point hit.
#include "Vsyu_bar_cnt_tb.h"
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
enum {
  kDflt, kCounted, kPhaseMore, kPhaseFinal, kInitZero, kInitClr, kInitSet, kExitChk, kApply, kYield,
  kHead, kOp0, kOp1, kFwdM, kFwdDflt, kFwdCnt, kFwdFin, kFwdInit, kKillM, kInitPend, kPendAdd, kNCov
};
Cov g_cov[kNCov] = {{"default_complete", 0}, {"counted", 0},       {"p13_divide", 0}, {"phase_final", 0},
                    {"init_n0", 0},          {"init_complete", 0}, {"init_set", 0},    {"exit_check", 0},
                    {"drain_apply", 0},      {"drain_yield", 0},   {"drain_head", 0},  {"op0", 0},
                    {"op1", 0},              {"x_fwd_m", 0},       {"fwd_default", 0}, {"fwd_count", 0},
                    {"fwd_final", 0},        {"fwd_init", 0},      {"kill_m", 0, false},
                    {"init_m2_pend", 0},     {"pend_add", 0}};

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
  std::unique_ptr<Vsyu_bar_cnt_tb> m;
  std::unique_ptr<VerilatedVcdC> tfp;
  uint64_t t = 0, cycles = 0, checked = 0, fails = 0;
  std::string where;
  explicit Bench(const char *vcd) {
    ctx->commandArgs(g_argc, g_argv);
    m.reset(new Vsyu_bar_cnt_tb(ctx.get()));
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
  // Every input but row's state, which holds between records (its flops).
  void zero() {
    m->kin_cb00h = 0; m->kinm_cb00h = 0; m->frv_cb00h = 0; m->frc_cb00h = 0;
    m->fxv_cb00h = 0; m->fxw_cb00h = 0; m->fxsl_cb00h = 0; m->fxid_cb00h = 0; m->fxkd_cb00h = 0;
    m->fxis_cb00h = 0; m->fxgu_cb00h = 0; m->fxax_cb00h = 0; m->fxent_cb00h = 0; m->fxp_cb00h = 0;
    m->fxoh_cb00h = 1;
    m->o1k_cb00h = 0; m->o1sl_cb00h = 0; m->o1bs_cb00h = 0; m->o1ct_cb00h = 0;
    m->o2v_cb00h = 0; m->o2op_cb00h = 0; m->o2sl_cb00h = 0; m->o2mk_cb00h = 0; m->o2bs_cb00h = 0; m->o2ct_cb00h = 0;
    m->mv_cb00h = 0; m->mar_cb00h = 0; m->mex_cb00h = 0; m->min_cb00h = 0; m->mw_cb00h = 0; m->msl_cb00h = 0;
    m->mid_cb00h = 0; m->ment_cb00h = 0; m->pv_cb00h = 0; m->pe_cb00h = 0; m->pnl_cb00h = 0; m->pnh_cb00h = 0; m->mown_cb00h = 0; m->msnz_cb00h = 0; m->mln_cb00h = 0;
    m->cpo_cb00h = 0; m->rvo_cb00h = 0; m->dtc_cb00h = 0;
  }
  void zeroRow() {
    for (int i = 0; i != 16; ++i) m->rv_cb00h[i] = 0;
    for (int i = 0; i != 32; ++i) m->live_cb00h[i] = 0;
    m->lnz_cb00h = 0;
  }
  void reset() {
    zero();
    zeroRow();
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
    std::printf("syu_bar_cnt_tb: %s cycle %llu: %s\n", where.c_str(), (unsigned long long)cyc, buf);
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
    std::fprintf(stderr, "syu_bar_cnt_tb: %s: not a bar trace of this version\n", p.c_str());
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

// R's inputs; N the next record (front's vb is its landing), P the last
// (row's flops as this cycle starts).
void drive(Bench &b, const BarRec &R, const BarRec *N, const BarRec *P) {
  auto *m = b.m.get();
  m->kin_cb00h = R.kin_v; m->kinm_cb00h = R.kin_mask;
  m->frv_cb00h = R.r_v;
  m->frc_cb00h = R.r_kind == 0 || R.r_kind == 3 || R.r_kind == 7;
  m->fxv_cb00h = R.fx_v; m->fxw_cb00h = R.fx_warp; m->fxsl_cb00h = R.fx_slot; m->fxid_cb00h = R.fx_id;
  m->fxkd_cb00h = R.fx_kind; m->fxis_cb00h = R.fx_issue; m->fxgu_cb00h = R.fx_guard;
  m->fxax_cb00h = R.fx_aux & 0x3ffu; m->fxent_cb00h = entOf(R, R.fx_slot, R.fx_id);
  m->fxp_cb00h = __builtin_popcount(R.fx_issue & R.fx_guard);
  m->fxoh_cb00h = uint64_t(1) << m->fxent_cb00h;
  m->o1k_cb00h = R.o1_k; m->o1sl_cb00h = R.o1_slot; m->o1bs_cb00h = R.o1_base; m->o1ct_cb00h = R.o1_count & 31u;
  m->o2v_cb00h = R.o2_v; m->o2op_cb00h = R.o2_v ? 1u << (R.o2_op & 3u) : 0; m->o2sl_cb00h = R.o2_slot;
  m->o2mk_cb00h = R.o2_mask; m->o2bs_cb00h = R.o2_base; m->o2ct_cb00h = R.o2_count & 31u;
  m->mv_cb00h = R.m_v; m->mar_cb00h = R.m_arr; m->mex_cb00h = R.m_ext; m->min_cb00h = R.m_v && R.m_kind == 7;
  m->mw_cb00h = R.m_warp; m->msl_cb00h = R.m_slot; m->mid_cb00h = R.m_id; m->ment_cb00h = entOf(R, R.m_slot, R.m_id);
  m->pv_cb00h = R.p_v; m->pe_cb00h = R.p_e; m->pnl_cb00h = (R.p_n + 1u) / 2u; m->pnh_cb00h = R.p_n / 2u;   // pipe's halves: any split sums to p
  m->mown_cb00h = R.m_own; m->msnz_cb00h = R.m_snz; m->mln_cb00h = R.m_lanes;
  m->cpo_cb00h = R.m_cpo; m->rvo_cb00h = R.m_rvo;
  if (P) {
    for (int i = 0; i != 16; ++i) m->rv_cb00h[i] = uint32_t(P->rv[2 * i]) | uint32_t(P->rv[2 * i + 1]) << 16;
    uint32_t lnz = 0;
    for (int v = 0; v != 32; ++v) { m->live_cb00h[v] = P->live[v]; lnz |= uint32_t(P->live[v] != 0) << v; }
    m->lnz_cb00h = lnz;
    m->dtc_cb00h = P->e_dtc;
  }
}

// cnt's outputs as R's cycle starts; P the last record.
void checkStart(Bench &b, const BarRec &R, const BarRec *P) {
  auto *m = b.m.get();
  const uint64_t cyc = R.cycle;
  if (R.m_v && R.m_arr) b.eq<unsigned>(cyc, "M default rule", m->mdf_o_cb01h, R.m_dflt);
  if (R.m_v) b.eq<unsigned>(cyc, "M clears", m->mclr_o_cb01h, R.m_clr);
  if (R.m_v) b.eq<unsigned>(cyc, "M flips its parity", m->mfl_o_cb01h, R.m_clr && !R.m_nfl);
  if (R.m_v) b.eq<unsigned>(cyc, "M count-rule arrive phase (mcwa)", m->mcwa_o_cb01h, R.m_cw);
  if (R.m_v) b.eq<unsigned>(cyc, "M count-rule arrive phase (mcwa, pipe's copy)", m->mcwap_o_cb01h, R.m_cw);
  b.eq<unsigned>(cyc, "M final phase next", m->mnxf_o_cb01h, R.m_nxf);
  if (R.m_v) b.eq<unsigned>(cyc, "M init's first cycle (mi1)", m->mi1_o_cb01h, R.m_i1);
  // A count-rule phase's remainder (pipe's rank select); the parities as
  // the last cycle left them (X's wait.phase).
  if (R.m_v && R.m_arr && R.m_clr) b.eq<unsigned>(cyc, "M phase remainder", m->mrem_o_cb01h, R.m_rem);
  if (P)
    for (unsigned e = 0; e != 64; ++e) {
      char w[40];
      std::snprintf(w, sizeof w, "entry %u parity out", e);
      b.eq<uint32_t>(cyc, w, bits(uint64_t(m->par_o_cb01h), e, 1), P->parity[e]);
    }
  b.eq<unsigned>(cyc, "xhold", m->xhold_o_cb01h, R.e_xhold);
  b.eq<unsigned>(cyc, "xhold (row's and pipe's copy)", m->xhs_o_cb01h, R.e_xhold);
  unsigned sv = 0, chka = 0;
  for (unsigned s = 0; s != 8; ++s) {
    sv |= unsigned(R.s_valid[s] != 0) << s;
    chka |= unsigned(P && P->check[s] != 0) << s;
    char w[40];
    std::snprintf(w, sizeof w, "slot %u contexts", s);
    b.eq<uint32_t>(cyc, w, m->smk_o_cb01h[s], R.s_mask[s]);
  }
  b.eq<unsigned>(cyc, "slot valid", m->sv_o_cb01h, sv);
  b.eq<unsigned>(cyc, "check any", m->chk_o_cb01h, chka);
  b.eq<unsigned>(cyc, "drain head", m->dhv_o_cb01h, R.dh_v);
  if (R.dh_v) {
    b.eq<unsigned>(cyc, "drain head slot", m->dhsl_o_cb01h, R.dh_slot);
    b.eq<unsigned>(cyc, "drain head id", m->dhid_o_cb01h, R.dh_id);
    b.eq<unsigned>(cyc, "drain head n = 0", m->dhn0_o_cb01h, R.dh_n0);
  }
  b.eq<unsigned>(cyc, "drain test", m->dtv_tb, R.dt_v);
  if (R.dt_v) {
    b.eq<unsigned>(cyc, "drain test slot", m->dtsl_tb, R.dt_slot);
    b.eq<unsigned>(cyc, "drain test id", m->dtid_tb, R.dt_id);
    b.eq<unsigned>(cyc, "drain test bit", m->dtok_o_cb01h, R.dt_ok);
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

// cnt's state as R's cycle ends.
void checkEnd(Bench &b, const BarRec &R) {
  auto *m = b.m.get();
  const uint64_t cyc = R.cycle;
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
}

// The n = 0 bits as R's cycle starts (the entries as P's ended): each
// live slot's ids below its count.
void checkZ(Bench &b, const BarRec &R, const BarRec &P) {
  auto *m = b.m.get();
  for (unsigned s = 0; s != 8; ++s) {
    if (!R.s_valid[s]) continue;
    for (unsigned i = 0; i != 16 && i < R.s_count[s]; ++i) {
      char w[40];
      std::snprintf(w, sizeof w, "slot %u id %u n = 0", s, i);
      b.eq<uint32_t>(R.cycle, w, bits(m->z_tb, 16 * s + i, 1), P.n[entOf(R, s, i)] == 0 ? 1u : 0u);
    }
  }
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
    const BarRec *N = n + 1 < recs.size() ? &recs[n + 1] : nullptr;
    if (P) checkZ(b, R, *P);
    checkStart(b, R, P);
    b.zero();
    drive(b, R, N, P);
    b.half(0);
    const bool more = b.m->mmore_tb, initz = b.m->minz_tb;
    const unsigned fwdk = b.m->fwdk_tb;
    const bool ipend = b.m->pend_tb;
    b.half(1);
    ++b.cycles;
    checkEnd(b, R);
    // Coverage.
    if (R.e_dflt) ++g_cov[kDflt].n;
    if (R.m_v && R.m_arr && !R.m_dflt && !R.m_clr && !more) ++g_cov[kCounted].n;
    // P13: M1 and M2 (M held, no phase applied), then the final.
    if (R.m_v && R.m_arr && !R.m_clr && more) ++g_cov[kPhaseMore].n;
    if (R.m_v && R.m_arr && R.m_clr) ++g_cov[kPhaseFinal].n;
    if (R.m_v && R.m_kind == 7 && R.m_clr) ++g_cov[kInitClr].n;
    if (initz) ++g_cov[kInitZero].n;
    if (initz && P && !(P->check[R.m_slot & 7u] >> (R.m_id & 15u) & 1u) && (R.check[R.m_slot & 7u] >> (R.m_id & 15u) & 1u))
      ++g_cov[kInitSet].n;
    if (R.m_v && R.m_ext && P && (R.check[R.m_slot & 7u] & ~P->check[R.m_slot & 7u])) ++g_cov[kExitChk].n;
    if (R.dt_v && !R.e_mcomp && R.dt_ok) ++g_cov[kApply].n;
    if (R.dt_v && R.e_mcomp) ++g_cov[kYield].n;
    if (R.dh_v) ++g_cov[kHead].n;
    if (R.o2_v && R.o2_op == 0) ++g_cov[kOp0].n;
    if (R.o2_v && R.o2_op == 1) ++g_cov[kOp1].n;
    if (R.fx_v && R.m_v && R.fx_slot == R.m_slot && R.fx_id == R.m_id) ++g_cov[kFwdM].n;
    for (unsigned k = 0; k != 4; ++k)
      if (fwdk >> k & 1u) ++g_cov[kFwdDflt + k].n;
    if (R.kin_v && N && R.m_v && !N->m_v) ++g_cov[kKillM].n;
    if (ipend) ++g_cov[kInitPend].n;
    if (R.p_v && R.p_n) ++g_cov[kPendAdd].n;
  }
  b.zero();
  b.zeroRow();
  for (uint64_t k = 0; k != idle_x * (n + 5); ++k) b.tick();
  std::printf("syu_bar_cnt_tb: %s: %zu of %zu records, %s\n", name.c_str(), n, recs.size(),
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
      std::fprintf(stderr, "syu_bar_cnt_tb: --cg %s: no traces in %s\n", scen, dir.c_str());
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
      if (g_cov[k].need && !g_cov[k].n) { ++miss; std::printf("syu_bar_cnt_tb: coverage %s not hit\n", g_cov[k].name); }
    std::printf("syu_bar_cnt_tb: coverage:");
    for (unsigned k = 0; k != kNCov; ++k) std::printf(" %s=%llu", g_cov[k].name, (unsigned long long)g_cov[k].n);
    std::printf("\nsyu_bar_cnt_tb: traces stopped at a model assertion %u\n", g_stopped_fail);
  }
  const bool ok = !b.fails && !miss;
  std::printf("syu_bar_cnt_tb: %zu traces, %llu cycles, %llu checks, %llu mismatches, %u coverage points missed: %s\n",
              traces.size(), (unsigned long long)b.cycles, (unsigned long long)b.checked,
              (unsigned long long)b.fails, miss, ok ? "PASS" : "FAIL");
  return ok ? 0 : 1;
}
