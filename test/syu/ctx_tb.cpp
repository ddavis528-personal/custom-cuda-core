// syu_ctx's bench (SYU tab rev 111, S15): 32 slices (test/syu/syu_ctx_tb.sv)
// replay the model's per-cycle trace (sim/syu/syu_core.h TraceRec, from
// `syu-test --trace <dir>` or CCV_SYU_CTX_TRACE) in lock-step, and every
// slice's state is compared with the model's after every cycle.
//
// The bench plays syu_bar, syu_front and syu_ans, each event decoded at
// its source to a bit a context (R1): each lead is driven the
// cycle before its payload, as the trace has them (X before M, O1 before
// O2, C1 before C2), the kill's valid a cycle before its mask, and A's
// credits from the trace. A cycle the trace skips changed nothing in the
// model, so it drives no event and no credit. As ans, the bench takes each
// channel's winner by find-first from the slices' candidate flops, masked
// by the won-deferred flops and the kill, and checks it against the
// model's send.
//
// A slice that won while not enabled holds its old state a cycle and sets
// a won-deferred flop; the comparison applies that clear (the effective
// state), as the slice itself will as the next cycle starts.
//
// Usage: tb [--vcd <file>] <trace.syct>...   (CCV_TB_CONTROL=stale-slot: the bench's control)
//        tb --cg <idle|medium|high> <vcd>   (tools/check-cg.py; the traces
//          from $CCV_SYU_TRACE_DIR, else trace/ beside the bench, which
//          test/syu/cg-build.sh writes). idle: reset, then 2000 cycles of
//          nothing. high: every trace back to back, twice. medium: the same, each
//          trace followed by twice its length idle.
// Exit 0 only with no mismatch and every coverage point hit.
#include "Vsyu_ctx_tb.h"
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

using ccv::syu::TraceRec;

namespace {

int g_argc;
// The bench's own control (CCV_TB_CONTROL=stale-slot, test/syu/run-rtl.sh):
// front's slot table keeps a freed slot's contexts, which the check
// against the model's set must catch.
bool g_stale_slot;
char **g_argv;

struct Cov {
  const char *name;
  uint64_t n = 0;
};
Cov g_cov[] = {{"send_ooe"}, {"send_fet"}, {"send_rau"}, {"send_cancel"}, {"deferred_rel"},
               {"deferred_cancel"}, {"kill"}, {"twake"}, {"mwake"}, {"c2_move"}, {"op1"}, {"op0"},
               {"op2"}, {"op3"}, {"m_record"}, {"two_candidates"}, {"p5_masked"}};
enum { kSendOoe, kSendFet, kSendRau, kSendCx, kDefRel, kDefCx, kKill, kTw, kMw, kC2, kOp1, kOp0, kOp2, kOp3,
       kMrec, kTwoCand, kP5, kNCov };

struct Bench {
  std::unique_ptr<VerilatedContext> ctx{new VerilatedContext};
  std::unique_ptr<Vsyu_ctx_tb> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, checked = 0, fails = 0, cycles = 0;
  uint32_t p5run[32] = {};   // each slice's cycles in a row kept from winning by P5

  explicit Bench(const char *vcd_path) {
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vsyu_ctx_tb>(ctx.get());
    if (vcd_path) {
      vcd = std::make_unique<VerilatedVcdC>();
      dut->trace(vcd.get(), 99);
      vcd->open(vcd_path);
    }
  }
  ~Bench() {
    if (vcd) vcd->close();
    dut->final();
  }
  void half(int clk) {
    dut->syu_core_clk = clk;
    dut->eval();
    if (vcd) vcd->dump(t);
    ++t;
  }
  void zero() {
    auto &d = *dut;
    d.xhit = d.o1hit = d.c1hit = 0;
    d.kv = 0;
    d.mhit = 0, d.mk = d.mid = d.mheld = d.mpar = d.maux = 0;
    d.missue = d.mguard = d.mmet = d.mexp = 0;
    d.o2hit = 0, d.o2op = d.o2sl = 0;
    d.c2hit = 0, d.c2id = d.c2par = d.c2first = d.c2final = 0;
    d.kmask = 0;
    d.can = 0, d.cxok = 0;
    d.twhit = d.mwhit = 0;
    d.twl = d.mwl = 0;
  }
  void reset() {
    zero();
    for (auto &r : p5run) r = 0;
    dut->rst_n = 0;
    for (int i = 0; i != 4; ++i) half(0), half(1);
    dut->rst_n = 1;
    half(0), half(1);   // the reset flop
  }
  void fail(uint64_t cyc, const char *fmt, ...) __attribute__((format(printf, 3, 4)));
};

void Bench::fail(uint64_t cyc, const char *fmt, ...) {
  if (++fails <= 20) {
    std::printf("syu_ctx_tb: cycle %llu: ", (unsigned long long)cyc);
    va_list ap;
    va_start(ap, fmt);
    std::vprintf(fmt, ap);
    va_end(ap);
    std::printf("\n");
  }
}

std::vector<TraceRec> load(const std::string &path) {
  std::vector<TraceRec> v;
  std::FILE *f = std::fopen(path.c_str(), "rb");
  if (!f) { std::fprintf(stderr, "syu_ctx_tb: cannot open %s\n", path.c_str()); std::exit(2); }
  uint32_t hdr[3];
  if (std::fread(hdr, sizeof hdr, 1, f) != 1 || hdr[0] != ccv::syu::kTraceMagic ||
      hdr[1] != ccv::syu::kTraceVersion || hdr[2] != sizeof(TraceRec)) {
    std::fprintf(stderr, "syu_ctx_tb: %s is not a version %u trace of %zu-byte records\n", path.c_str(),
                 ccv::syu::kTraceVersion, sizeof(TraceRec));
    std::exit(2);
  }
  TraceRec r;
  while (std::fread(&r, sizeof r, 1, f) == 1) v.push_back(r);
  std::fclose(f);
  return v;
}

int lowest(uint32_t m) { return m ? __builtin_ctz(m) : -1; }

// One trace, from reset.
void replay(Bench &b, const std::vector<TraceRec> &recs, const std::string &name, unsigned idle_x = 0) {
  b.reset();
  if (recs.empty()) return;
  TraceRec state{};   // the model's state at the end of the last cycle run
  uint32_t slots[8] = {};   // front's slot table: each slot's warp_mask, set by op 1 at M, cleared by op 0
  const uint64_t first = recs.front().cycle, last = recs.back().cycle;
  size_t i = 0;
  const uint64_t f0 = b.fails;
  for (uint64_t cyc = first ? first - 1 : 0; cyc <= last + 4; ++cyc) {
    while (i < recs.size() && recs[i].cycle < cyc) ++i;
    const TraceRec *R = i < recs.size() && recs[i].cycle == cyc ? &recs[i] : nullptr;
    const TraceRec *N = nullptr;
    for (size_t j = R ? i + 1 : i; j < recs.size() && recs[j].cycle <= cyc + 1; ++j)
      if (recs[j].cycle == cyc + 1) N = &recs[j];
    auto &d = *b.dut;
    b.zero();
    if (R) {
      // The sources' decode (R1): bar's X and M a one-hot context and M's
      // kind classes; front's ops their contexts (op 1 the warp mask, op 0
      // its slot's warp_mask from front's slot table, ops 2 and 3 the
      // warp) and the op one-hot; bar's C1 and C2 the slot's valid
      // contexts, from bar's. An op 0's O1 adds the contexts an op 1 to the
      // same slot in O2 makes valid that cycle (SYU tab rev 112). The bench
      // checks front's table against the model's set: the slot's valid
      // contexts as the cycle starts.
      const auto inSlot = [&](unsigned s) {
        uint32_t m = 0;
        for (unsigned c = 0; c != 32; ++c)
          if ((state.flags[c] & 1u) && (state.flags[c] >> 9 & 7u) == s) m |= 1u << c;
        return m;
      };
      const auto frontSlot = [&](unsigned s, const char *what) {
        if (slots[s & 7u] != inSlot(s))
          b.fail(cyc, "%s: front's slot %u table %08x, the model's valid contexts %08x", what, s, slots[s & 7u],
                 inSlot(s));
        return slots[s & 7u];
      };
      const auto changes = [](unsigned k) { return k == 1 || k == 2 || k == 4 || k == 5 || k == 6; };
      d.xhit = R->x_v && changes(R->x_kind) ? 1u << R->x_ctx : 0u;
      if (R->o1_v)
        d.o1hit = R->o1_op == 1 ? R->o1_mask :
                  R->o1_op == 0 ? frontSlot(R->o1_slot, "op 0 at O1") |
                                  (R->o2_v && R->o2_op == 1 && R->o2_slot == R->o1_slot ? R->o2_mask : 0u) :
                  1u << R->o1_warp;
      d.c1hit = R->c1_v ? inSlot(R->c1_slot) : 0u;
      d.mhit = R->m_v ? 1u << R->m_ctx : 0u;
      d.mk = !R->m_v ? 0u : R->m_kind == 1 ? 1u : R->m_kind == 2 ? 2u : R->m_kind == 4 ? 4u :
             R->m_kind == 5 ? 8u : R->m_kind == 6 ? 16u : 0u;
      d.mid = R->m_id, d.mheld = R->m_held;
      d.mpar = R->m_parity, d.maux = R->m_aux_nz;
      d.missue = R->m_issue, d.mguard = R->m_guard, d.mmet = R->m_met, d.mexp = R->m_expect;
      if (R->o2_v) {
        d.o2hit = R->o2_op == 1 ? R->o2_mask : R->o2_op == 0 ? frontSlot(R->o2_slot, "op 0 at O2") : 1u << R->o2_warp;
        if (R->o2_op == 1) slots[R->o2_slot & 7u] |= R->o2_mask;   // the table's flops, written at M
        if (R->o2_op == 0 && !g_stale_slot) slots[R->o2_slot & 7u] = 0;
        d.o2op = 1u << R->o2_op;
        d.o2sl = R->o2_slot;
      }
      if (R->c2_v) d.c2hit = inSlot(R->c2_slot);
      d.c2id = R->c2_id, d.c2par = R->c2_parity;
      d.c2first = R->c2_first, d.c2final = R->c2_final;
      d.kmask = R->kill ? R->kill_mask : 0;
      d.can = (R->can[ccv::syu::kOoeRel] ? 1u : 0u) | (R->can[ccv::syu::kFetRel] ? 2u : 0u) |
              (R->can[ccv::syu::kRauReady] ? 4u : 0u);
      d.cxok = R->cancel_ok;
      d.twhit = R->tw_v ? 1u << R->tw_id : 0u;
      d.mwhit = R->mw_v ? 1u << R->mw_id : 0u;
      if (R->kill) ++g_cov[kKill].n;
      if (R->m_v) ++g_cov[kMrec].n;
      if (R->c2_v) ++g_cov[kC2].n;
      if (R->o2_v) ++g_cov[R->o2_op == 0 ? kOp0 : R->o2_op == 1 ? kOp1 : R->o2_op == 2 ? kOp2 : kOp3].n;
    }
    d.kv = N && N->kill;
    // The wake hits' leads (SI-37): ccv_syu's stage 1, the cycle before.
    d.twl = N && N->tw_v ? 1u << N->tw_id : 0u;
    d.mwl = N && N->mw_v ? 1u << N->mw_id : 0u;
    b.half(0);
    // ans: the winners, from the flops as the cycle starts.
    // P5: a slice clocked this cycle (ev, won-deferred, a wake bit) is no
    // candidate; a kill clocks every valid slice, so the kill's mask adds
    // nothing.
    const uint32_t bz = d.ev | d.wdr | d.wdx | d.tw | d.mw;
    const uint32_t cand[3] = {d.cooe & ~bz, d.cfet & ~bz, d.crdy & ~bz};
    const uint32_t ccx = d.ccx & ~bz;
    for (unsigned ch = 0; ch != 4; ++ch) {
      const uint32_t m = ch < 3 ? cand[ch] : ccx;
      const bool ok = ch < 3 ? (d.can >> ch & 1u) : d.cxok;
      const uint32_t raw = ch == 0 ? d.cooe : ch == 1 ? d.cfet : ch == 2 ? d.crdy : d.ccx;
      if (ok && (raw & bz & ~d.wdr & ~d.wdx)) ++g_cov[kP5].n;
      const int w = ok ? lowest(m) : -1;
      if (ok && __builtin_popcount(m) > 1) ++g_cov[kTwoCand].n;
      const bool want = R && R->snd_v[ch];
      if ((w >= 0) != want || (want && unsigned(w) != R->snd_warp[ch]))
        b.fail(cyc, "%s: the slices send %d, the model %d", ch == 0 ? "ooe_rel" : ch == 1 ? "fet_rel" :
               ch == 2 ? "rau_ready" : "cru cancel", w, want ? int(R->snd_warp[ch]) : -1);
      if (w >= 0) ++g_cov[kSendOoe + ch].n;
    }
    // Forward progress under P5 (SYU tab rev 116): no slice is kept from
    // winning by its own events more than 64 cycles in a row.
    {
      uint32_t kept = 0;
      for (unsigned ch = 0; ch != 4; ++ch) {
        const bool ok = ch < 3 ? (d.can >> ch & 1u) : d.cxok;
        const uint32_t raw = ch == 0 ? d.cooe : ch == 1 ? d.cfet : ch == 2 ? d.crdy : d.ccx;
        if (ok) kept |= raw & bz & ~d.wdr & ~d.wdx;
      }
      for (unsigned c = 0; c != 32; ++c) {
        b.p5run[c] = (kept >> c & 1u) ? b.p5run[c] + 1 : 0;
        if (b.p5run[c] > 64) b.fail(cyc, "context %u: P5 kept it from winning %u cycles in a row", c, b.p5run[c]);
      }
    }
    for (unsigned c = 0; c != 32; ++c) {
      if (d.tw >> c & 1u) { if (lowest(d.tw) == int(c)) ++g_cov[kTw].n; }
      if (d.mw >> c & 1u) { if (lowest(d.mw) == int(c)) ++g_cov[kMw].n; }
    }
    b.half(1);
    ++b.cycles;
    if (R) state = *R;
    // The effective state: a deferred clear lands as the next cycle starts.
    for (unsigned c = 0; c != 32; ++c) {
      uint32_t fl = (d.flags[c / 2] >> (c % 2 * 16)) & 0xfffu;
      uint32_t pend = d.pend[c];
      if (d.wdr >> c & 1u) {
        ++g_cov[kDefRel].n;
        pend = 0;
        if (d.cooe >> c & 1u) fl &= ~(1u << 2);
        if (d.crdy >> c & 1u) fl &= ~(1u << 6);
      }
      if (d.wdx >> c & 1u) {
        ++g_cov[kDefCx].n;
        fl &= ~((1u << 7) | (1u << 5));
      }
      ++b.checked;
      if (fl != state.flags[c])
        b.fail(cyc, "context %u flags %03x, the model %03x (valid res held armed wp tl rp cp killed; slot<<9)", c,
               fl, unsigned(state.flags[c]));
      if (pend != state.pending[c]) b.fail(cyc, "context %u pending %08x, the model %08x", c, pend, state.pending[c]);
      for (unsigned l = 0; l != 32; ++l) {
        const unsigned bit = (c * 32 + l) * 8, x = (d.lw[bit / 32] >> (bit % 32)) & 0xffu;
        if (x != state.lw[c][l]) {
          b.fail(cyc, "context %u lane %u wait %02x, the model %02x (kind | id << 2 | expect << 6)", c, l, x,
                 unsigned(state.lw[c][l]));
          break;
        }
      }
    }
  }
  b.zero();
  for (uint64_t k = 0; k != idle_x * (last + 5 - (first ? first - 1 : 0)); ++k) b.half(0), b.half(1);
  std::printf("syu_ctx_tb: %s: %zu records, cycles %llu to %llu, %s\n", name.c_str(), recs.size(),
              (unsigned long long)first, (unsigned long long)last, b.fails == f0 ? "match" : "MISMATCH");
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
      if (n.find("-sweep.syct") != std::string::npos || n.find("-bound.syct") != std::string::npos) continue;
      if (n.size() > 5 && n.compare(n.size() - 5, 5, ".syct") == 0) v.push_back(std::string(dir) + "/" + n);
    }
    closedir(d);
  }
  std::sort(v.begin(), v.end());
  return v;
}

}  // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  if (const char *c = std::getenv("CCV_TB_CONTROL")) g_stale_slot = !std::strcmp(c, "stale-slot");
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
      std::fprintf(stderr, "syu_ctx_tb: --cg %s: no traces in %s\n", scen, dir.c_str());
      return 2;
    }
  }
  Bench b(vcd);
  if (scen && !std::strcmp(scen, "idle")) {
    b.reset();
    for (int i = 0; i != 2000; ++i) b.half(0), b.half(1);
  }
  // high: every trace twice, for check-cg's 1000 counted cycles.
  if (scen && !std::strcmp(scen, "high")) { const auto once = traces; traces.insert(traces.end(), once.begin(), once.end()); }
  for (const auto &p : traces) {
    const auto recs = load(p);
    std::string name = p.substr(p.find_last_of('/') + 1);
    replay(b, recs, name, scen && !std::strcmp(scen, "medium") ? 2 : 0);
  }
  unsigned miss = 0;
  if (!scen) {
    for (unsigned k = 0; k != kNCov; ++k)
      if (!g_cov[k].n) { ++miss; std::printf("syu_ctx_tb: coverage %s not hit\n", g_cov[k].name); }
    std::printf("syu_ctx_tb: coverage:");
    for (unsigned k = 0; k != kNCov; ++k) std::printf(" %s=%llu", g_cov[k].name, (unsigned long long)g_cov[k].n);
    std::printf("\n");
  }
  const bool ok = !b.fails && !miss;
  std::printf("syu_ctx_tb: %zu traces, %llu cycles, %llu checks, %llu mismatches, %u coverage points missed: %s\n",
              traces.size(), (unsigned long long)b.cycles, (unsigned long long)b.checked,
              (unsigned long long)b.fails, miss, ok ? "PASS" : "FAIL");
  return ok ? 0 : 1;
}
