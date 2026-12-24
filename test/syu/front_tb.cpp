// syu_front's bench (SYU tab rev 120, S17): syu_front alone
// (test/syu/syu_front_tb.sv) replays the model's per-cycle front trace
// (sim/syu/syu_core.h FrontRec, from a run that takes each message at
// landing behind the flopped ends: `syu-test --trace-front <dir>`) in
// lock-step.
//
// The bench plays the wrapper's boundary flops (each channel's valid a
// cycle ahead of its payload), ccv_syu's kill capture flops (S19: kv, a
// kill landed, with the raw mask beside it, P4; kmask, the last kill's),
// syu_bar's flops (the check set and M's look-ahead as the cycle starts,
// P7; xhold, M busy as X would move), ans's cfree (the model's flop for D
// with D's reservation last cycle back, as syu_ans's cfree holds it) and
// the slices' killed flops.
//
// Checked each cycle against the model: fx (valid and every field, its
// entry base + id), the slices' X lead, D's reservation (frsv), the bar
// queue's size and head (bar's array address), O1's lead (and whether
// it is an op 0 or 1) and O2 (valid, op, slot, warp, mask, base, count,
// last lanes and its contexts), the
// fhold while a kill is pending, and each channel's credit
// against channel.h's release a cycle after the take or void (one a
// cycle, the rest owed). A trace stops at the cycle the model asserts (an
// injection no hardware makes) or at a cycle with two messages landing on
// a channel (the tests' shorthand).
//
// Usage: tb [--vcd <file>] <trace.syft>...
//        tb --cg <idle|medium|high> <vcd>   (tools/check-cg.py; the traces
//          from $CCV_SYU_TRACE_DIR, else trace/ beside the bench, which
//          test/syu/cg-build.sh writes). idle: reset, then 2000 cycles of
//          nothing. high: every trace back to back, twice. medium: the same,
//          each trace followed by twice its length idle.
// Exit 0 only with no mismatch and every coverage point hit.
#include "Vsyu_front_tb.h"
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

using ccv::syu::FrontRec;

namespace {

int g_argc;
char **g_argv;

// Coverage. fhold is reported, not required: under P1 and the kill (S14)
// no report of a masked context reaches fx while its kill is pending, so
// fhold never rises while one is (checked below; SA keeps fhold until
// formal settles it, re:SI-17). It does rise after a kill, for an fx of a
// masked warp, where ans does not read it.
struct Cov {
  const char *name;
  uint64_t n;
  bool need;
};
enum {
  kLandTake, kBarQueued, kOpQueued, kRptOp, kVoids, kDrop, kHeld, kRHeld, kRowWr, kFhold, kLookM, kChk, kOp0, kOp1, kOp23, kKill, kKillX,
  kNCov
};
Cov g_cov[kNCov] = {{"land_take", 0, true},   {"bar_queued", 0, true}, {"op_queued", 0, true},
                    {"op_behind_report", 0, true}, {"voids", 0, true},    {"drop", 0, true},
                    {"fx_held", 0, true},     {"fr_held", 0, true},     {"x_hold_row_write", 0, true},     {"fhold", 0, false},     {"m_lookahead", 0, true},
                    {"check_set", 0, true},   {"op0", 0, true},        {"op1", 0, true},
                    {"op2_3", 0, true},       {"kill", 0, true},
                    {"kill_x", 0, true}};

struct Bench {
  std::unique_ptr<VerilatedContext> ctx{new VerilatedContext};
  std::unique_ptr<Vsyu_front_tb> m;
  std::unique_ptr<VerilatedVcdC> tfp;
  uint64_t t = 0, cycles = 0, checked = 0, fails = 0;
  uint32_t kmf = 0;   // ccv_syu's kmask capture flop (S19)
  std::string where;
  explicit Bench(const char *vcd) {
    ctx->commandArgs(g_argc, g_argv);
    m.reset(new Vsyu_front_tb(ctx.get()));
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
    m->bar_valid_cb00h = 0;
    for (int i = 0; i != 4; ++i) m->bar_payload_cb00h[i] = 0;
    m->op_valid_cb00h = 0;
    m->op_payload_cb00h = 0;
    m->kv_cb00h = 0;
    m->kmask_cb00h = kmf;
    m->kill_warp_mask_cb00h = 0;
    m->chk_cb00h = 0;
    m->mla_cb00h = 0;
    m->mlsl_cb00h = 0;
    m->xhold_cb00h = 0;
    m->mcwa_cb00h = 0;
    m->mw_cb00h = 0;
    m->cfree_cb00h = 4;
    m->cfcr_cb00h = 0;
    m->killed_cb00h = 0;
  }
  void reset() {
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
    std::printf("syu_front_tb: %s cycle %llu: %s\n", where.c_str(), (unsigned long long)cyc, buf);
  }
  template <class T> void eq(uint64_t cyc, const char *what, T rtl, T model) {
    ++checked;
    if (rtl != model)
      fail(cyc, "%s %llx, the model's %llx", what, (unsigned long long)rtl, (unsigned long long)model);
  }
};

void setBits(uint32_t *w, unsigned lsb, unsigned width, uint32_t v) {
  for (unsigned b = 0; b != width; ++b) {
    const unsigned p = lsb + b;
    if (v >> b & 1u) w[p / 32] |= 1u << (p % 32);
  }
}

// ccv_ooe_syu_bar_t, LSB first: held, phase_mask, guard, issue, kind, id, slot, warp.
void packBar(Bench &b, const FrontRec &r) {
  uint32_t w[4] = {0, 0, 0, 0};
  setBits(w, 0, 1, r.bl_held);
  setBits(w, 1, 32, r.bl_aux);
  setBits(w, 33, 32, r.bl_guard);
  setBits(w, 65, 32, r.bl_issue);
  setBits(w, 97, 3, r.bl_kind);
  setBits(w, 100, 4, r.bl_id);
  setBits(w, 104, 3, r.bl_slot);
  setBits(w, 107, 5, r.bl_warp);
  for (int i = 0; i != 4; ++i) b.m->bar_payload_cb00h[i] = w[i];
}
// ccv_rau_syu_alloc_t, LSB first: last_lanes, warp, warp_mask, op, count, base, slot.
uint64_t packOp(const FrontRec &r) {
  return uint64_t(r.ol_last & 31u) | uint64_t(r.ol_warp & 31u) << 5 | uint64_t(r.ol_mask) << 10 |
         uint64_t(r.ol_op & 3u) << 42 | uint64_t(r.ol_count & 31u) << 44 | uint64_t(r.ol_base & 63u) << 49 |
         uint64_t(r.ol_slot & 7u) << 55;
}

std::vector<FrontRec> load(const std::string &p) {
  std::vector<FrontRec> v;
  std::FILE *f = std::fopen(p.c_str(), "rb");
  if (!f) return v;
  uint32_t hdr[3];
  if (std::fread(hdr, sizeof hdr, 1, f) != 1 || hdr[0] != ccv::syu::kFrontMagic ||
      hdr[1] != ccv::syu::kFrontVersion || hdr[2] != sizeof(FrontRec)) {
    std::fprintf(stderr, "syu_front_tb: %s: not a front trace of this version\n", p.c_str());
    std::fclose(f);
    std::exit(2);
  }
  FrontRec r;
  while (std::fread(&r, sizeof r, 1, f) == 1) v.push_back(r);
  std::fclose(f);
  return v;
}

bool changes(unsigned k) { return k == 1 || k == 2 || k == 4 || k == 5 || k == 6; }

unsigned g_stopped_fail = 0, g_stopped_multi = 0;

void replay(Bench &b, const std::vector<FrontRec> &recs, const std::string &name, unsigned idle_x) {
  b.where = name;
  const uint64_t f0 = b.fails;
  b.reset();
  if (recs.empty()) return;
  // The leads of the first record's cycle.
  if (recs[0].fails || recs[0].multi) return;
  b.m->bar_valid_cb00h = recs[0].bl_v;
  b.m->op_valid_cb00h = recs[0].ol_v;
  b.tick();
  unsigned owed_b = 0, owed_o = 0, prel_b = 0, prel_o = 0;
  bool frsv = false;
  bool prev_bar = false;   // a report taken (or voided) with an op left queued
  size_t n = 0;
  for (; n != recs.size(); ++n) {
    const FrontRec &R = recs[n];
    // The next record's leads, unless the trace stops there.
    const FrontRec *N = n + 1 < recs.size() && !recs[n + 1].fails && !recs[n + 1].multi ? &recs[n + 1] : nullptr;
    if (R.fails) { ++g_stopped_fail; break; }
    if (R.multi) { ++g_stopped_multi; break; }
    const uint64_t cyc = R.cycle;
    Bench &d = b;
    d.zero();
    d.m->bar_valid_cb00h = N && N->bl_v;
    d.m->op_valid_cb00h = N && N->ol_v;
    if (R.bl_v) packBar(d, R);
    if (R.ol_v) d.m->op_payload_cb00h = packOp(R);
    if (R.kill) {
      d.m->kv_cb00h = 1;
      d.m->kill_warp_mask_cb00h = R.kill_mask;
    }
    d.m->chk_cb00h = R.chk0;
    d.m->mla_cb00h = R.m0_v;
    d.m->mlsl_cb00h = R.m0_slot;
    d.m->xhold_cb00h = R.xhold;
    d.m->mcwa_cb00h = R.mcw_v;
    d.m->mw_cb00h = R.mcw_w;
    {   // ans's cfree a credit behind and that credit (P15): either split, by
        // turns, and always the landed credit where it decides the room (one
        // credit free), so FRONT_NOCFCR's dropped credit shows
      const bool cr = (n & 1u) || (R.cru_free0 + (frsv ? 1 : 0) == 1);
      d.m->cfree_cb00h = uint8_t(R.cru_free0 + (frsv ? 1 : 0) - (cr ? 1 : 0)) & 63u;
      d.m->cfcr_cb00h = cr;
    }
    d.m->killed_cb00h = R.killed0;
    // The credits leave as logic (FLOPPED 1) the cycle after the takes and
    // voids that release them (syu_block.cpp's release, SI-17).
    b.half(0);
    const unsigned tb = owed_b + prel_b, to = owed_o + prel_o;
    b.eq<unsigned>(cyc, "bar_credit", b.m->bar_credit_o_cb01h, tb != 0);
    b.eq<unsigned>(cyc, "op_credit", b.m->op_credit_o_cb01h, to != 0);
    owed_b = tb - (tb != 0);
    owed_o = to - (to != 0);
    prel_b = R.bar_rel;
    prel_o = R.op_rel;
    b.half(1);
    ++b.cycles;
    // fx, the D/X register, and the slices' lead.
    b.eq<unsigned>(cyc, "fx valid", b.m->fxv_o_cb01h, R.x_v);
    b.eq<unsigned>(cyc, "fx valid after the kill", b.m->fxa_o_cb01h, R.xa_v);
    if (R.x_v) {
      b.eq<unsigned>(cyc, "fx warp", b.m->fxw_o_cb01h, R.x_warp);
      b.eq<unsigned>(cyc, "fx warp (row's copy)", b.m->fxwr_o_cb01h, R.x_warp);
      b.eq<unsigned>(cyc, "fx slot", b.m->fxsl_o_cb01h, R.x_slot);
      b.eq<unsigned>(cyc, "fx slot (row's copy)", b.m->fxslr_o_cb01h, R.x_slot);
      b.eq<unsigned>(cyc, "fx id", b.m->fxid_o_cb01h, R.x_id);
      b.eq<unsigned>(cyc, "fx id (row's copy)", b.m->fxidr_o_cb01h, R.x_id);
      b.eq<unsigned>(cyc, "fx id (cnt's copy)", b.m->fxidc_o_cb01h, R.x_id);
      b.eq<unsigned>(cyc, "fx id one-hot (row's)", b.m->fxio_o_cb01h, 1u << R.x_id);
      b.eq<unsigned>(cyc, "fx kind", b.m->fxkd_o_cb01h, R.x_kind);
      b.eq<uint32_t>(cyc, "fx issue", b.m->fxis_o_cb01h, R.x_issue);
      b.eq<uint32_t>(cyc, "fx guard", b.m->fxgu_o_cb01h, R.x_guard);
      b.eq<uint32_t>(cyc, "fx aux", b.m->fxax_o_cb01h, R.x_aux);
      b.eq<unsigned>(cyc, "fx p", b.m->fxp_o_cb01h, unsigned(__builtin_popcount(R.x_issue & R.x_guard)));
      {
        const uint32_t l = R.x_issue & R.x_guard;
        unsigned c = 0;
        for (unsigned k = 0; k != 4; ++k) c |= unsigned(__builtin_popcount(l >> (8 * k) & 0xFFu)) << (4 * k);
        b.eq<unsigned>(cyc, "fx 8-lane counts", b.m->fxc_o_cb01h, c);
      }
      b.eq<unsigned>(cyc, "fx held", b.m->fxhd_o_cb01h, R.x_held);
      b.eq<unsigned>(cyc, "fx entry", b.m->fxent_o_cb01h, R.x_ent);
      b.eq<uint64_t>(cyc, "fx entry one-hot", b.m->fxoh_o_cb01h, uint64_t(1) << R.x_ent);
    }
    b.eq<uint32_t>(cyc, "xhit", b.m->xhit_o_cb01h, R.x_v && changes(R.x_kind) ? 1u << R.x_warp : 0u);
    // fr, R's register (P10).
    b.eq<unsigned>(cyc, "fr valid", b.m->frv_o_cb01h, R.r_v);
    if (R.r_v) {
      b.eq<unsigned>(cyc, "fr warp", b.m->frw_o_cb01h, R.r_warp);
      b.eq<unsigned>(cyc, "fr slot", b.m->frsl_o_cb01h, R.r_slot);
      b.eq<unsigned>(cyc, "fr counted", b.m->frc_o_cb01h,
                     R.r_kind == 0 || R.r_kind == 3 || R.r_kind == 7);
    }
    // xr: the model's x_rsv (X valid and cruNeeds), its context.
    b.eq<uint32_t>(cyc, "xr", b.m->xr_o_cb01h,
                   R.x_v && ((R.x_kind == 4 && R.x_aux) || R.x_kind == 5) ? 1u << R.x_warp : 0u);
    b.eq<unsigned>(cyc, "frsv", b.m->frsv_o_cb01h, R.rsv_inc);
    if (R.kill_pend) b.eq<unsigned>(cyc, "fhold", b.m->fhold_o_cb01h, R.fhold);
    if (R.kill_pend && R.fhold) b.fail(cyc, "fhold rose while a kill is pending (re:SI-17: never)");
    // The bar queue (bar's array read).
    b.eq<unsigned>(cyc, "queue non-empty", b.m->qne_o_cb01h, R.bq_n != 0);
    if (R.bq_n) b.eq<unsigned>(cyc, "queue head warp", b.m->qhw_o_cb01h, R.bq_head);
    b.eq<unsigned>(cyc, "vb", b.m->vb_o_cb01h, N && N->bl_v);
    // O1's lead and O2.
    uint32_t o1 = 0;
    if (R.o1_v)
      o1 = R.o1_op == 1 ? R.o1_mask :
           R.o1_op == 0 ? R.s_ctx[R.o1_slot & 7u] |
                              (R.o2_v && R.o2_op == 1 && R.o2_slot == R.o1_slot ? R.o2_mask : 0u) :
           1u << R.o1_warp;
    b.eq<uint32_t>(cyc, "o1hit", b.m->o1hit_o_cb01h, o1);
    b.eq<unsigned>(cyc, "o1k", b.m->o1k_o_cb01h, R.o1_v && R.o1_op <= 1 ? 1u << R.o1_op : 0u);
    if (R.o1_v) b.eq<unsigned>(cyc, "o1 slot", b.m->o1sl_o_cb01h, R.o1_slot);
    b.eq<unsigned>(cyc, "o2 valid", b.m->o2v_o_cb01h, R.o2_v);
    uint32_t o2 = 0;
    if (R.o2_v) {
      o2 = R.o2_op == 1 ? R.o2_mask : R.o2_op == 0 ? R.s_ctx[R.o2_slot & 7u] : 1u << R.o2_warp;
      b.eq<unsigned>(cyc, "o2 op", b.m->o2op_o_cb01h, 1u << R.o2_op);
      b.eq<unsigned>(cyc, "o2 slot", b.m->o2sl_o_cb01h, R.o2_slot);
      b.eq<unsigned>(cyc, "o2 warp", b.m->o2w_o_cb01h, R.o2_warp);
      b.eq<uint32_t>(cyc, "o2 mask", b.m->o2mk_o_cb01h, R.o2_mask);
      b.eq<unsigned>(cyc, "o2 base", b.m->o2bs_o_cb01h, R.o2_base & 63u);
      b.eq<unsigned>(cyc, "o2 count", b.m->o2ct_o_cb01h, R.o2_count & 31u);
      b.eq<unsigned>(cyc, "o2 last lanes", b.m->o2ll_o_cb01h, R.o2_last & 31u);
    }
    b.eq<uint32_t>(cyc, "o2hit", b.m->o2hit_o_cb01h, o2);
    // ccv_syu's kmask capture flop loads the landing mask (S19).
    if (R.kill) b.kmf = R.kill_mask;
    frsv = R.rsv_inc;
    // Coverage.
    if (R.bl_v && R.r_v && R.r_warp == R.bl_warp && !R.bq_n) ++g_cov[kLandTake].n;
    if (R.bq_n) ++g_cov[kBarQueued].n;
    if (R.oq_n) ++g_cov[kOpQueued].n;
    // P10: an op left queued behind a report D took goes in a later take.
    if (prev_bar && R.op_rel) ++g_cov[kRptOp].n;
    prev_bar = R.bar_rel && R.oq_n;
    if (R.bar_rel > 1) ++g_cov[kVoids].n;
    if (R.bl_v && (R.killed0 >> R.bl_warp & 1u) && !R.bq_n && !R.r_v) ++g_cov[kDrop].n;
    if (R.x_v && R.xhold) ++g_cov[kHeld].n;
    if (R.r_v && R.x_v && R.xhold) ++g_cov[kRHeld].n;
    if (R.x_v && R.mcw_v && R.mcw_w == R.x_warp && !R.xhold) ++g_cov[kRowWr].n;
    if (R.kill_pend && R.fhold) ++g_cov[kFhold].n;
    if (R.m0_v) ++g_cov[kLookM].n;
    if (R.chk0) ++g_cov[kChk].n;
    if (R.o2_v) ++g_cov[R.o2_op == 0 ? kOp0 : R.o2_op == 1 ? kOp1 : kOp23].n;
    if (R.kill) ++g_cov[kKill].n;
    if (R.x_v && !R.xa_v) ++g_cov[kKillX].n;
  }
  b.zero();
  for (uint64_t k = 0; k != idle_x * (n + 5); ++k) b.tick();
  std::printf("syu_front_tb: %s: %zu of %zu records, %s\n", name.c_str(), n, recs.size(),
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
      if (n.find("-sweep.syft") != std::string::npos || n.find("-bound.syft") != std::string::npos) continue;
      if (n.size() > 5 && n.compare(n.size() - 5, 5, ".syft") == 0) v.push_back(std::string(dir) + "/" + n);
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
      std::fprintf(stderr, "syu_front_tb: --cg %s: no traces in %s\n", scen, dir.c_str());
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
      if (g_cov[k].need && !g_cov[k].n) { ++miss; std::printf("syu_front_tb: coverage %s not hit\n", g_cov[k].name); }
    std::printf("syu_front_tb: coverage:");
    for (unsigned k = 0; k != kNCov; ++k) std::printf(" %s=%llu", g_cov[k].name, (unsigned long long)g_cov[k].n);
    std::printf("\nsyu_front_tb: traces stopped at a model assertion %u, at two landings in a cycle %u\n",
                g_stopped_fail, g_stopped_multi);
  }
  const bool ok = !b.fails && !miss;
  std::printf("syu_front_tb: %zu traces, %llu cycles, %llu checks, %llu mismatches, %u coverage points missed: %s\n",
              traces.size(), (unsigned long long)b.cycles, (unsigned long long)b.checked,
              (unsigned long long)b.fails, miss, ok ? "PASS" : "FAIL");
  return ok ? 0 : 1;
}
