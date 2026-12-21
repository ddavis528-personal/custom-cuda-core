// syu_bar's bench (SYU tab rev 126, S18), built a unit at a time in S18's
// order; today syu_bar_row alone (test/syu/syu_bar_row_tb.sv) replays the
// model's per-cycle bar trace (sim/syu/syu_core.h BarRec, from
// `syu-test --trace-bar <dir>`) in lock-step.
//
// The bench plays front's flops (fx, O1's contexts, O2), pipe's M register
// (after the kill, with the model's own write decisions: the write, its
// segment not 0, its own covered bit, an exit's lanes and covered bits)
// and cnt's (the entry rule at M, a count or init completion, the slot
// copy, the drain's head and its n = 0, the test's check bit still set).
//
// Checked each cycle against the model: every context's row-valid,
// covered and live lanes as the cycle ends, M's default completion and
// any completion (the copy pipe and cnt will share: S18's three copies),
// and the drain's test (valid, completes). A trace stops at the cycle the
// model asserts (an injection no hardware makes).
//
// Usage: tb [--vcd <file>] <trace.sybr>...
//        tb --cg <idle|medium|high> <vcd>   (tools/check-cg.py; the traces
//          from $CCV_SYU_TRACE_DIR, else trace/ beside the bench, which
//          test/syu/cg-build.sh writes). idle: reset, then 2000 cycles of
//          nothing. high: every trace back to back, twice. medium: the same,
//          each trace followed by twice its length idle.
// Exit 0 only with no mismatch and every coverage point hit.
#include "Vsyu_bar_row_tb.h"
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

// Coverage. drain_dead is reported, not required: a check bit is set only
// while some lane of the CTA is live, and D's check hold (P7) keeps the
// slot's exits out until the drain applies, so the test never finds the CTA
// dead (the model's syu_check_cta_dead is not an S12 bin either).
struct Cov {
  const char *name;
  uint64_t n;
  bool need = true;
};
enum { kDflt, kCntClr, kCntFinal, kInitClr, kExit, kApply, kDead, kYield, kOp0, kOp1, kFwdM, kNCov };
Cov g_cov[kNCov] = {{"default_complete", 0}, {"count_hold", 0}, {"count_final", 0}, {"init_clear", 0},
                    {"exit", 0},             {"drain_apply", 0}, {"drain_dead", 0, false},  {"drain_yield", 0},
                    {"op0", 0},              {"op1", 0},         {"cov_pre_fwd_m", 0}};

struct Bench {
  std::unique_ptr<VerilatedContext> ctx{new VerilatedContext};
  std::unique_ptr<Vsyu_bar_row_tb> m;
  std::unique_ptr<VerilatedVcdC> tfp;
  uint64_t t = 0, cycles = 0, checked = 0, fails = 0;
  std::string where;
  explicit Bench(const char *vcd) {
    ctx->commandArgs(g_argc, g_argv);
    m.reset(new Vsyu_bar_row_tb(ctx.get()));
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
    m->fxv_cb00h = 0; m->fxw_cb00h = 0; m->fxsl_cb00h = 0; m->fxid_cb00h = 0; m->fxio_cb00h = 1; m->fxkd_cb00h = 0; m->fxax_cb00h = 0; m->fxis_cb00h = 0; m->fxgu_cb00h = 0; m->o1k_cb00h = 0;
    m->o1hit_cb00h = 0; m->o2v_cb00h = 0; m->o2op_cb00h = 0; m->o2hit_cb00h = 0; m->o2w_cb00h = 0;
    m->o2ll_cb00h = 0;
    m->mv_cb00h = 0; m->mar_cb00h = 0; m->mex_cb00h = 0; m->mw_cb00h = 0; m->msl_cb00h = 0; m->mid_cb00h = 0;
    m->xhold_cb00h = 0; m->mrem_cb00h = 0; m->mnxf_cb00h = 0; m->mi1_cb00h = 0; m->msnzi_cb00h = 0; m->mowni_cb00h = 0; m->mln_cb00h = 0; m->mcv_cb00h = 0;
    m->mdf_cb00h = 0; m->mclr_cb00h = 0; m->sv_cb00h = 0;
    for (int i = 0; i != 8; ++i) m->smk_cb00h[i] = 0;
    m->dhv_cb00h = 0; m->dhsl_cb00h = 0; m->dhid_cb00h = 0; m->dhn0_cb00h = 0; m->dtok_cb00h = 0;
  }
  void reset() {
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

void drive(Bench &b, const BarRec &R) {
  auto *m = b.m.get();
  m->fxv_cb00h = R.fx_v; m->fxw_cb00h = R.fx_warp; m->fxsl_cb00h = R.fx_slot; m->fxid_cb00h = R.fx_id; m->fxio_cb00h = 1u << R.fx_id;
  m->fxkd_cb00h = R.fx_kind;
  m->fxax_cb00h = R.fx_aux & 0x3ffu;
  m->fxis_cb00h = R.fx_issue;
  m->fxgu_cb00h = R.fx_guard;
  m->o1k_cb00h = R.o1_k;
  m->o1hit_cb00h = R.o1_hit;
  m->o2v_cb00h = R.o2_v; m->o2op_cb00h = R.o2_v ? 1u << (R.o2_op & 3u) : 0; m->o2hit_cb00h = R.o2_hit;
  m->o2w_cb00h = R.o2_warp; m->o2ll_cb00h = R.o2_last;
  m->mv_cb00h = R.m_v; m->mar_cb00h = R.m_arr; m->mex_cb00h = R.m_ext; m->mw_cb00h = R.m_warp;
  m->msl_cb00h = R.m_slot; m->mid_cb00h = R.m_id; m->xhold_cb00h = R.e_xhold; m->mrem_cb00h = R.m_rem; m->mnxf_cb00h = R.m_nxf; m->mi1_cb00h = R.m_i1; m->msnzi_cb00h = R.m_snz;
  m->mowni_cb00h = R.m_own; m->mln_cb00h = R.m_lanes; m->mcv_cb00h = R.m_cov16;
  m->mdf_cb00h = R.m_dflt; m->mclr_cb00h = R.m_clr;
  unsigned sv = 0;
  for (int s = 0; s != 8; ++s) { sv |= unsigned(R.s_valid[s] != 0) << s; m->smk_cb00h[s] = R.s_mask[s]; }
  m->sv_cb00h = sv;
  m->dhv_cb00h = R.dh_v; m->dhsl_cb00h = R.dh_slot; m->dhid_cb00h = R.dh_id; m->dhn0_cb00h = R.dh_n0;
  m->dtok_cb00h = R.dt_ok;
}

void replay(Bench &b, const std::vector<BarRec> &recs, const std::string &name, unsigned idle_x) {
  b.where = name;
  const uint64_t f0 = b.fails;
  b.reset();
  size_t n = 0;
  bool dtv = false;
  for (; n != recs.size(); ++n) {
    const BarRec &R = recs[n];
    if (R.fails) { ++g_stopped_fail; break; }
    const uint64_t cyc = R.cycle;
    b.zero();
    drive(b, R);
    b.half(0);
    b.eq<unsigned>(cyc, "default completion", b.m->dflt_tb, R.e_dflt);
    b.eq<unsigned>(cyc, "M completes", b.m->mcomp_tb, R.e_mcomp);
    b.half(1);
    ++b.cycles;
    auto *m = b.m.get();
    for (unsigned v = 0; v != 32; ++v) {
      char w[40];
      std::snprintf(w, sizeof w, "context %u row-valid", v);
      b.eq<unsigned>(cyc, w, (m->rv_o_cb01h[v / 2] >> (v % 2 * 16)) & 0xffffu, R.rv[v]);
      std::snprintf(w, sizeof w, "context %u covered", v);
      b.eq<unsigned>(cyc, w, (m->cov_tb[v / 2] >> (v % 2 * 16)) & 0xffffu, R.cov[v]);
      std::snprintf(w, sizeof w, "context %u live", v);
      b.eq<uint32_t>(cyc, w, m->live_o_cb01h[v], R.live[v]);
      std::snprintf(w, sizeof w, "context %u live-non-zero", v);
      b.eq<unsigned>(cyc, w, m->lnz_o_cb01h >> v & 1u, R.live[v] != 0);
    }
    b.eq<unsigned>(cyc, "drain test", m->dtv_o_cb01h, R.e_dtv);
    if (R.e_dtv) b.eq<unsigned>(cyc, "drain test completes", m->dtc_o_cb01h, R.e_dtc);
    // Coverage.
    if (R.e_dflt) ++g_cov[kDflt].n;
    if (R.m_clr && R.m_arr && R.m_wr) ++g_cov[kCntFinal].n;
    // P13: M1 and M2 of a k-phase arrive, held with nothing applied.
    if (R.m_v && R.m_arr && R.m_nxf && !R.m_clr) ++g_cov[kCntClr].n;
    if (R.m_clr && !R.m_arr) ++g_cov[kInitClr].n;
    if (R.m_v && R.m_ext) ++g_cov[kExit].n;
    if (dtv && !R.e_mcomp && R.dt_ok) ++g_cov[kApply].n;
    if (dtv && R.e_mcomp) ++g_cov[kYield].n;
    if (R.e_dtv && R.e_dtd) ++g_cov[kDead].n;
    if (R.o2_v && R.o2_op == 0) ++g_cov[kOp0].n;
    if (R.o2_v && R.o2_op == 1) ++g_cov[kOp1].n;
    if (R.fx_v && R.m_v && R.fx_slot == R.m_slot && R.fx_id == R.m_id && R.fx_warp != R.m_warp) ++g_cov[kFwdM].n;
    dtv = R.e_dtv;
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
