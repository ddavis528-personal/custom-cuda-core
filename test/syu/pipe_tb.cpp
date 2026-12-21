// syu_bar_pipe's bench (SYU tab rev 137, S18): syu_bar_pipe alone
// (test/syu/syu_bar_pipe_tb.sv) replays the model's per-cycle bar trace
// (sim/syu/syu_core.h BarRec v9, from `syu-test --trace-bar <dir>`) in
// lock-step.
//
// The bench plays front's flops (D's candidate: the queue's head, the
// landing lead, fr, fx and the kill), cnt's (xhold, mcwa, M's rule and
// clear, the phase's remainder, the parities, the slot copy) and row's
// (every context's row-valid and live lanes, cov_pre and rv_other for M)
// from the record.
//
// Checked against the model as each cycle starts: M after the kill (its
// kind, warp, slot, id, entry, lanes; an arrive's own and segment-not-0
// bits; an exit's covered bits), M's view for the slices and ans (the
// kind's one-hot, held, a wait's parity and met lanes, aux, issue,
// guard, hit), the look-ahead (P7) and the pending count (P9). As each
// cycle ends: M's array write (W: row, array, all 8 segments), which
// checks X's row as pipe reassembles it from the read, W2, W and M. A
// trace stops at the cycle the model asserts.
//
// Usage: tb [--vcd <file>] <trace.sybr>...
//        tb --cg <idle|medium|high> <vcd>   (tools/check-cg.py; the traces
//          from $CCV_SYU_TRACE_DIR, else trace/ beside the bench, which
//          test/syu/cg-build.sh writes). idle: reset, then 2000 cycles of
//          nothing. high: every trace back to back, twice. medium: the same,
//          each trace followed by twice its length idle.
// Exit 0 only with no mismatch and every coverage point hit.
#include "Vsyu_bar_pipe_tb.h"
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
enum { kW2, kWr, kFwdM, kFwdW, kRHold, kXmcw, kFinal, kPendDrop, kPend, kKillX, kWrite, kNCov };
Cov g_cov[kNCov] = {{"r_w2", 0},     {"r_w", 0},        {"x_fwd_m", 0},   {"x_fwd_w", 0},
                    {"r_hold", 0},   {"x_hold_mcw", 0}, {"final_rank", 0}, {"pend_drop", 0},
                    {"pend", 0},     {"kill_x", 0},        {"write", 0}};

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
  std::unique_ptr<Vsyu_bar_pipe_tb> m;
  std::unique_ptr<VerilatedVcdC> tfp;
  uint64_t t = 0, cycles = 0, checked = 0, fails = 0;
  std::string where;
  // The macros hold no reset: a segment no write of this trace set yet
  // still holds the last trace's data in RTL and 0 in the model (a fresh
  // run). Such a segment is don't-care (its row-valid is clear); seen[a][c]
  // marks the segments this trace has set, which the bench compares.
  uint8_t seen[2][64] = {};
  explicit Bench(const char *vcd) {
    ctx->commandArgs(g_argc, g_argv);
    m.reset(new Vsyu_bar_pipe_tb(ctx.get()));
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
    m->vb_cb00h = 0; m->qne_cb00h = 0; m->qhw_cb00h = 0; m->bvl_cb00h = 0; m->bpw_cb00h = 0; m->frv_cb00h = 0; m->frw_cb00h = 0; m->frsl_cb00h = 0;
    m->fxv_cb00h = 0; m->fxw_cb00h = 0; m->fxsl_cb00h = 0; m->fxid_cb00h = 0; m->fxkd_cb00h = 0;
    m->fxis_cb00h = 0; m->fxgu_cb00h = 0; m->fxax_cb00h = 0; m->fxc_cb00h = 0; m->fxhd_cb00h = 0; m->fxent_cb00h = 0;
    m->fxoh_cb00h = 1;
    m->kin_cb00h = 0; m->kinm_cb00h = 0;
    m->xhold_cb00h = 0; m->mcwa_cb00h = 0; m->mdf_cb00h = 0; m->mclr_cb00h = 0; m->mfl_cb00h = 0; m->xhra_cb00h = 0; m->mrem_cb00h = 0;
    m->cpo_cb00h = 0; m->rvo_cb00h = 0;
    for (int s = 0; s != 8; ++s) m->smk_cb00h[s] = 0;
  }
  uint32_t kmf = 0;   // front's kmask flop, loaded the cycle a kill lands (kin)
  void zeroRow() {
    for (int i = 0; i != 16; ++i) m->rv_cb00h[i] = 0;
    for (int i = 0; i != 32; ++i) m->live_cb00h[i] = 0;
    m->par_cb00h = 0;
    m->kmask_cb00h = 0;
  }
  void reset() {
    std::memset(seen, 0, sizeof seen);
    kmf = 0;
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
    std::printf("syu_bar_pipe_tb: %s cycle %llu: %s\n", where.c_str(), (unsigned long long)cyc, buf);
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
    std::fprintf(stderr, "syu_bar_pipe_tb: %s: not a bar trace of this version\n", p.c_str());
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

// R's inputs; P the last record (row's and cnt's state as this cycle starts).
void drive(Bench &b, const BarRec &R, const BarRec *P, const BarRec *N) {
  auto *m = b.m.get();
  m->vb_cb00h = R.b_land; m->qne_cb00h = R.q_ne; m->qhw_cb00h = R.q_hw;
  // SYU's bar port (S17 (1)): the valid a cycle ahead of landing, the
  // payload's warp as it lands.
  m->bvl_cb00h = N && N->b_land; m->bpw_cb00h = R.b_land ? R.b_warp : 0;
  m->frv_cb00h = R.r_v; m->frw_cb00h = R.r_warp; m->frsl_cb00h = R.r_slot;
  m->fxv_cb00h = R.fx_v; m->fxw_cb00h = R.fx_warp; m->fxsl_cb00h = R.fx_slot; m->fxid_cb00h = R.fx_id;
  m->fxkd_cb00h = R.fx_kind; m->fxis_cb00h = R.fx_issue; m->fxgu_cb00h = R.fx_guard;
  {   // front's fx copy of its four 8-lane counts (fxc)
    const uint32_t l = R.fx_issue & R.fx_guard;
    uint32_t c = 0;
    for (unsigned k = 0; k != 4; ++k) c |= uint32_t(__builtin_popcount(l >> (8 * k) & 0xFFu)) << (4 * k);
    m->fxc_cb00h = c;
  }
  m->fxax_cb00h = R.fx_aux32; m->fxhd_cb00h = R.fx_held; m->fxent_cb00h = entOf(R, R.fx_slot, R.fx_id);
  m->fxoh_cb00h = uint64_t(1) << m->fxent_cb00h;
  m->kin_cb00h = R.kin_v; m->kinm_cb00h = R.kin_mask;
  m->kmask_cb00h = b.kmf;   // front's kmask flop: the mask of the last kill before this cycle's
  m->xhold_cb00h = R.e_xhold; m->xhra_cb00h = R.e_xhold; m->mcwa_cb00h = R.m_cw;
  m->mdf_cb00h = R.m_dflt; m->mclr_cb00h = R.m_clr; m->mfl_cb00h = R.m_clr && !R.m_nfl; m->mrem_cb00h = R.m_rem;
  m->cpo_cb00h = R.m_cpo; m->rvo_cb00h = R.m_rvo;
  for (int s = 0; s != 8; ++s) m->smk_cb00h[s] = R.s_mask[s];
  if (P) {
    for (int i = 0; i != 16; ++i) m->rv_cb00h[i] = uint32_t(P->rv[2 * i]) | uint32_t(P->rv[2 * i + 1]) << 16;
    for (int v = 0; v != 32; ++v) m->live_cb00h[v] = P->live[v];
    uint64_t par = 0;
    for (unsigned e = 0; e != 64; ++e) par |= uint64_t(P->parity[e] & 1u) << e;
    m->par_cb00h = par;
  }
}

// pipe's outputs as R's cycle starts (M after the kill, the pending count).
void checkStart(Bench &b, const BarRec &R) {
  auto *m = b.m.get();
  const uint64_t cyc = R.cycle;
  b.eq<unsigned>(cyc, "M valid", m->mv_o_cb01h, R.m_v);
  // bhold: M holds a context of the kill's mask (ans's held, with fhold).
  b.eq<unsigned>(cyc, "M holds a context of the kill's mask", m->bhold_o_cb01h, R.m_v && (b.kmf >> R.m_warp & 1u));
  b.eq<unsigned>(cyc, "pending count valid", m->pv_o_cb01h, R.p_v);
  if (R.p_v) {
    b.eq<unsigned>(cyc, "pending count entry", m->pe_o_cb01h, R.p_e);
    b.eq<unsigned>(cyc, "pending count", unsigned(m->pnl_o_cb01h) + m->pnh_o_cb01h, R.p_n);
  }
  if (!R.m_v) return;
  const unsigned k = R.m_kind;
  b.eq<unsigned>(cyc, "M arrive", m->mar_o_cb01h, R.m_arr);
  b.eq<unsigned>(cyc, "M exit", m->mex_o_cb01h, R.m_ext);
  b.eq<unsigned>(cyc, "M init", m->min_o_cb01h, k == 7);
  b.eq<unsigned>(cyc, "M warp", m->mw_o_cb01h, R.m_warp);
  b.eq<unsigned>(cyc, "M warp (front's copy)", m->mwf_o_cb01h, R.m_warp);
  b.eq<unsigned>(cyc, "M slot", m->msl_o_cb01h, R.m_slot);
  b.eq<unsigned>(cyc, "M id", m->mid_o_cb01h, R.m_id);
  b.eq<unsigned>(cyc, "M id (the slices' copy)", m->mic_o_cb01h, R.m_id);
  b.eq<unsigned>(cyc, "M entry", m->ment_o_cb01h, entOf(R, R.m_slot, R.m_id));
  b.eq<uint32_t>(cyc, "M lanes", m->mln_o_cb01h, R.m_issue & R.m_guard);
  // Row reads these only on M's write, cnt only on a default arrive's (P13:
  // a counted report's hold cycles write nothing, and pipe holds X's flags).
  if (R.m_arr && !R.m_clr && R.m_wr) {
    b.eq<unsigned>(cyc, "M segment not 0", m->msnz_o_cb01h, R.m_snz);
    b.eq<unsigned>(cyc, "M covers its live lanes", m->mown_o_cb01h, R.m_own);
  }
  if (R.m_ext) b.eq<unsigned>(cyc, "M exit's covered bits", m->mcv_o_cb01h, R.m_cov16);
  // The slices' and ans's view.
  b.eq<unsigned>(cyc, "M kind wait", m->mkw_o_cb01h, k == 1);
  b.eq<unsigned>(cyc, "M kind wait.phase", m->mkp_o_cb01h, k == 2);
  b.eq<unsigned>(cyc, "M kind nanowait", m->mkn_o_cb01h, k == 4);
  b.eq<unsigned>(cyc, "M kind mwait", m->mkm_o_cb01h, k == 5);
  b.eq<unsigned>(cyc, "M kind arm", m->mka_o_cb01h, k == 6);
  const bool chg = k == 1 || k == 2 || k == 4 || k == 5 || k == 6;
  b.eq<uint32_t>(cyc, "M hit", m->mhit_o_cb01h, chg ? 1u << R.m_warp : 0u);
  b.eq<uint32_t>(cyc, "M timed", m->mt_o_cb01h, (k == 4 || k == 5) ? 1u << R.m_warp : 0u);
  b.eq<unsigned>(cyc, "M held", m->mheld_o_cb01h, R.m_held);
  b.eq<uint32_t>(cyc, "M issue", m->missue_o_cb01h, R.m_issue);
  b.eq<uint32_t>(cyc, "M guard", m->mguard_o_cb01h, R.m_guard);
  b.eq<uint32_t>(cyc, "M aux", m->maux_o_cb01h, R.m_aux);
  b.eq<unsigned>(cyc, "M aux not 0", m->maxz_o_cb01h, R.m_aux != 0);
  if (k == 1 || k == 2) b.eq<uint32_t>(cyc, "M met lanes", m->mmet_o_cb01h, R.m_met);
  if (k == 1) b.eq<unsigned>(cyc, "M wait's parity", m->mpar_o_cb01h, R.m_par);
  b.eq<unsigned>(cyc, "M look-ahead", m->mla_o_cb01h, k == 3 || (k == 7 && (R.m_aux & 0x3ffu) == 0));
  if (k == 3 || k == 7) b.eq<unsigned>(cyc, "M look-ahead slot", m->mlsl_o_cb01h, R.m_slot);
}

// M's write as R's cycle ends: W as the next cycle starts.
void checkEnd(Bench &b, const BarRec &R) {
  auto *m = b.m.get();
  const uint64_t cyc = R.cycle;
  b.eq<unsigned>(cyc, "M writes its row", m->wv_tb, R.w_v);
  if (!R.w_v) return;
  b.eq<unsigned>(cyc, "write row", m->wrow_tb, R.w_row);
  b.eq<unsigned>(cyc, "write array", m->warr_tb, R.w_arr);
  uint8_t &seen = b.seen[R.w_arr & 1][R.w_row & 63];
  if (R.m_v && R.m_id / 8 == R.w_arr) seen |= uint8_t(1u << (R.m_id % 8));   // M's own segment
  for (unsigned i = 0; i != 8; ++i) {
    if (R.w_data[i]) seen |= uint8_t(1u << i);
    if (!(seen >> i & 1u)) continue;
    char w[40];
    std::snprintf(w, sizeof w, "write segment %u", i);
    b.eq<uint32_t>(cyc, w, m->wdat_tb[i], R.w_data[i]);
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
    checkStart(b, R);
    b.zero();
    drive(b, R, P, n + 1 < recs.size() ? &recs[n + 1] : nullptr);
    b.half(0);
    const unsigned cov = b.m->cov_tb;
    b.half(1);
    ++b.cycles;
    checkEnd(b, R);
    if (R.kin_v) b.kmf = R.kin_mask;
    for (unsigned k = 0; k != 8; ++k)
      if (cov >> k & 1u) ++g_cov[kW2 + k].n;
    if (R.p_v) ++g_cov[kPend].n;
    if (R.kin_v && R.fx_v) ++g_cov[kKillX].n;
    if (R.w_v) ++g_cov[kWrite].n;
  }
  b.zero();
  b.zeroRow();
  for (uint64_t k = 0; k != idle_x * (n + 5); ++k) b.tick();
  std::printf("syu_bar_pipe_tb: %s: %zu of %zu records, %s\n", name.c_str(), n, recs.size(),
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
      std::fprintf(stderr, "syu_bar_pipe_tb: --cg %s: no traces in %s\n", scen, dir.c_str());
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
      if (g_cov[k].need && !g_cov[k].n) { ++miss; std::printf("syu_bar_pipe_tb: coverage %s not hit\n", g_cov[k].name); }
    std::printf("syu_bar_pipe_tb: coverage:");
    for (unsigned k = 0; k != kNCov; ++k) std::printf(" %s=%llu", g_cov[k].name, (unsigned long long)g_cov[k].n);
    std::printf("\nsyu_bar_pipe_tb: traces stopped at a model assertion %u\n", g_stopped_fail);
  }
  const bool ok = !b.fails && !miss;
  std::printf("syu_bar_pipe_tb: %zu traces, %llu cycles, %llu checks, %llu mismatches, %u coverage points missed: %s\n",
              traces.size(), (unsigned long long)b.cycles, (unsigned long long)b.checked,
              (unsigned long long)b.fails, miss, ok ? "PASS" : "FAIL");
  return ok ? 0 : 1;
}
