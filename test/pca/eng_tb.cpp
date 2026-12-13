// pca_eng's bench (rtl/pca/pca_eng.sv) under Verilator, assertions on.
//
// pca_eng is built a step at a time (docs/pca-rtl-partition.md, section 6);
// this bench grows with it. Step 1 is the demotion's write side, held to
// the PCA model under Config::rx (R1's receive stage) cycle by cycle:
//   - each SRAM write the model makes in t (its WRITE event, at the write's
//     ce), the RTL makes in t: ce and we on its bank's 8 instances and on no
//     other, its address (bank L mod 2; {place, row[3:1]}, row 16 at
//     248 + place / 2), and each instance's word the slice's data with its
//     (137,128) check bits (sim/skel/secded.h, bit for bit the RTL's);
//   - no write in any other cycle;
//   - ccv_rcu_pca_mig's credit in t+1 for each write in t, and in no other.
//
// Runs:
//   --trace F   F from sim/pca's pca-test --row-trace: the model's own runs,
//               each landing at its cycle, its writes expected.
//   --cg S V    one scenario for check-cg (idle, medium, high), VCD to V.
// Prints "pca_eng: ..., N checks, M mismatches: PASS|FAIL".
#include <array>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <fstream>
#include <map>
#include <memory>
#include <random>
#include <set>
#include <sstream>
#include <string>
#include <vector>

#include "Vpca_eng.h"
#include "secded.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

namespace {

constexpr unsigned kNW = 32, kRows = 17, kPlaces = 31, kDepth = 4;
constexpr unsigned kLanes = 32, kK = 128, kR = 9, kSW = kK + kR, kNSL = 8, kAW = 9;
constexpr unsigned kWRP = 5 + 5 + 1024;   // ccv_rcu_pca_mig_t: warp, row, data

int g_argc;
char **g_argv;

using Row = std::array<uint32_t, kLanes>;
struct RowMsg { unsigned w = 0, row = 0; Row d{}; };
struct Cmd { unsigned w = 0, dir = 0, place = 0; };
struct Land {
  bool row = false, cmd = false;
  RowMsg r;
  Cmd c;
};
struct Write { unsigned w, row, place; };

unsigned rowIndex(unsigned place, unsigned row) { return place * kRows + row; }

// Verilator's wide port: 32-bit words, LSB first.
template <size_t N> void setBits(VlWide<N> &v, unsigned lsb, unsigned width, uint64_t x) {
  for (unsigned i = 0; i < width; ++i) {
    const unsigned b = lsb + i;
    if (x >> i & 1u) v[b / 32] |= 1u << (b % 32);
    else v[b / 32] &= ~(1u << (b % 32));
  }
}
template <size_t N> uint64_t getBits(const VlWide<N> &v, unsigned lsb, unsigned width) {
  uint64_t x = 0;
  for (unsigned i = 0; i < width; ++i) {
    const unsigned b = lsb + i;
    x |= uint64_t(v[b / 32] >> (b % 32) & 1u) << i;
  }
  return x;
}

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vpca_eng> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  ccv::skel::Secded ecc{kK};
  uint64_t ts = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  int64_t t0 = -1;                      // the model's cycle 0
  std::mt19937 noise{0x3e1u};
  bool quiet_inputs = false;            // cg: a payload holds still with no message
  std::map<uint64_t, Write> wr;         // expected writes by model cycle
  std::set<uint64_t> cr;                // expected credits by model cycle
  std::map<uint64_t, Row> data;         // a write's row by model cycle
  unsigned credits_seen = 0;

  explicit Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vpca_eng>(ctx.get());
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
  void eval() {
    dut->eval();
    if (vcd) vcd->dump(ts);
    ts += 5;
    ctx->timeInc(5);
  }
  void chk(const char *what, uint64_t got, uint64_t want) {
    ++checked;
    if (got != want && ++fails <= 20)
      std::fprintf(stderr, "pca_eng: cycle %llu (t %lld): %s %llx, want %llx\n", (unsigned long long)cyc,
                   (long long)(int64_t(cyc) - t0), what, (unsigned long long)got, (unsigned long long)want);
  }

  // One RTL cycle. lead: what lands in the next model cycle; land: now.
  void step(const Land &lead, const Land &land, bool rst) {
    dut->rst_n = !rst;
    dut->rv_cp00h = lead.row;
    dut->cv_cp00h = lead.cmd;
    if (land.row) {
      for (unsigned l = 0; l < kLanes; ++l) dut->rp_cp01h[l] = land.r.d[l];
      setBits(dut->rp_cp01h, 1024, 5, land.r.row);
      setBits(dut->rp_cp01h, 1029, 5, land.r.w);
    } else if (!quiet_inputs) {
      for (unsigned i = 0; i < (kWRP + 31) / 32; ++i) dut->rp_cp01h[i] = noise();
    }
    if (land.cmd) dut->cp_cp01h = (land.c.w << 6) | (land.c.dir << 5) | land.c.place;
    else if (!quiet_inputs) dut->cp_cp01h = noise() & 0x7ff;
    dut->pca_core_clk = 0;
    eval();
    if (t0 >= 0 && int64_t(cyc) >= t0) check(uint64_t(int64_t(cyc) - t0));
    dut->pca_core_clk = 1;
    eval();
    ++cyc;
  }

  void check(uint64_t t) {
    credits_seen += dut->rcr_cp03h;
    if (t0 < 0 || (wr.empty() && cr.empty() && data.empty() && !check_all)) return;
    auto wi = wr.find(t);
    const bool we = wi != wr.end();
    unsigned bank = 0, addr = 0;
    if (we) {
      // The tab's bank, L mod 2; the address in PI's layout (pca_eng.sv).
      const unsigned p = wi->second.place, r = wi->second.row;
      bank = rowIndex(p, r) & 1u;
      addr = r == 16 ? 248 + (p >> 1) : (p << 3) | (r >> 1);
    }
    const uint32_t want_ce = we ? (0xffu << (8 * bank)) : 0;
    chk("sram ce", dut->sce_cp02h, want_ce);
    chk("sram we", dut->swe_cp02h, want_ce);
    if (we) {
      const Row &d = data.at(t);
      for (unsigned i = 0; i < kNSL; ++i) {
        const unsigned inst = bank * kNSL + i;
        chk("sram addr", getBits(dut->sad_cp02h, inst * kAW, kAW), addr);
        ccv::skel::Bits slice(kK);
        for (unsigned l = 0; l < 4; ++l) slice.set(32 * l, 32, d[4 * i + l]);
        bool same = true;
        for (unsigned l = 0; l < 4; ++l) same = same && getBits(dut->swd_cp02h, inst * kSW + 32 * l, 32) == d[4 * i + l];
        chk("sram wdata", same, 1);
        chk("sram check bits", getBits(dut->swd_cp02h, inst * kSW + kK, kR), ecc.encode(slice));
      }
      wr.erase(wi);
      data.erase(t);
    }
    chk("rcu_pca_mig credit", dut->rcr_cp03h, cr.count(t));
    cr.erase(t);
  }
  bool check_all = true;
};

int finish(Bench &b, const char *what) {
  const bool ok = b.fails == 0 && b.checked > 0 && b.wr.empty() && b.cr.empty();
  if (!b.wr.empty()) std::fprintf(stderr, "pca_eng: %zu writes never checked\n", b.wr.size());
  std::printf("pca_eng: %s, %llu cycles, %u checks, %u mismatches: %s\n", what, (unsigned long long)b.cyc, b.checked,
              b.fails, ok ? "PASS" : "FAIL");
  return ok ? 0 : 1;
}

void reset(Bench &b) {
  for (unsigned i = 0; i < 4; ++i) b.step(Land{}, Land{}, true);
  for (unsigned i = 0; i < 3; ++i) b.step(Land{}, Land{}, false);   // rst_n's two stages
  b.t0 = int64_t(b.cyc) + 1;   // this RTL cycle carries model cycle 0's lead
}

int runTrace(const char *path) {
  std::ifstream f(path);
  if (!f) { std::fprintf(stderr, "pca_eng: no trace %s\n", path); return 2; }
  std::map<uint64_t, Land> at;
  Bench b(nullptr);
  std::string line;
  std::map<std::pair<unsigned, unsigned>, Row> rows;   // (warp, row) -> its data, the latest landed
  std::vector<std::tuple<uint64_t, unsigned, unsigned, unsigned>> writes;
  while (std::getline(f, line)) {
    std::istringstream s(line);
    char k;
    unsigned long long t;
    s >> k >> t;
    if (k == 'R') {
      RowMsg r;
      s >> r.w >> r.row;
      for (auto &x : r.d) { unsigned long v; s >> std::hex >> v; x = uint32_t(v); }
      at[t].row = true;
      at[t].r = r;
    } else if (k == 'C') {
      Cmd c;
      s >> c.w >> c.dir >> c.place;
      at[t].cmd = true;
      at[t].c = c;
    } else if (k == 'W') {
      unsigned w, row, p;
      s >> w >> row >> p;
      writes.emplace_back(t, w, row, p);
    } else if (k == 'K' || k == 'B') {
      std::fprintf(stderr, "pca_eng: step 1 takes no kill or read (%c at %llu)\n", k, t);
      return 2;
    }
  }
  // A write's data is its row's latest landing before it (a warp's rows
  // land once a demotion, in order).
  for (auto &[t, w, row, p] : writes) {
    const RowMsg *m = nullptr;
    for (auto it = at.begin(); it != at.end() && it->first < t; ++it)
      if (it->second.row && it->second.r.w == w && it->second.r.row == row) m = &it->second.r;
    if (!m) { std::fprintf(stderr, "pca_eng: write of warp %u row %u at %llu with no landing\n", w, row, (unsigned long long)t); return 2; }
    if (b.wr.count(t)) { std::fprintf(stderr, "pca_eng: two writes at %llu\n", (unsigned long long)t); return 2; }
    b.wr[t] = Write{w, row, p};
    b.data[t] = m->d;
    b.cr.insert(t + 1);
  }
  // Bin with_cmd (WA re:PI-23 (2)): a row landing in its warp's
  // direction-0 command's own cycle, written the cycle after.
  unsigned with_cmd = 0;
  for (const auto &[t, l] : at)
    if (l.row && l.cmd && l.c.dir == 0 && l.c.w == l.r.w) ++with_cmd;
  reset(b);
  const uint64_t end = (at.empty() ? 0 : at.rbegin()->first) + 40;
  auto get = [&](uint64_t t) { auto it = at.find(t); return it == at.end() ? Land{} : it->second; };
  b.step(get(0), Land{}, false);
  for (uint64_t t = 0; t <= end; ++t) b.step(get(t + 1), get(t), false);
  return finish(b, (std::string("trace ") + path + ", with_cmd " + std::to_string(with_cmd)).c_str());
}

// ---- check-cg's scenarios: RCU's demotions on the RTL's own credits ---------------
// idle: reset and nothing. medium: a demotion now and then, its rows at a
// gap of 1 to 4. high: demotions back to back, rows on every credit.
int runCg(const char *scen, const char *vcd) {
  const std::string s = scen;
  if (s != "idle" && s != "medium" && s != "high") { std::fprintf(stderr, "pca_eng: no scenario %s\n", scen); return 2; }
  Bench b(vcd);
  b.quiet_inputs = true;
  b.check_all = false;
  std::mt19937 rng(s == "high" ? 7 : 5);
  reset(b);
  const uint64_t cycles = 3000;
  unsigned cred = kDepth, next_w = 0, next_p = 0;
  struct Dm { unsigned w, p, row = 0; uint64_t cmd_at; };
  std::deque<Dm> dms;
  uint64_t last_row = 0, next_dm = 10;
  std::deque<Land> pipe(2);   // [0] lands next cycle (its lead now), [1] after
  Land cur;
  for (uint64_t t = 0; t != cycles; ++t) {
    // Credits back: the RTL's credit pulse, spendable the cycle after.
    if (b.dut->rcr_cp03h) ++cred;
    Land nxt;
    if (s != "idle" && t >= next_dm && dms.size() < 2) {
      Dm d{next_w, next_p, 0, t + 1};
      next_w = (next_w + 1) % kNW;
      next_p = (next_p + 1) % kPlaces;
      dms.push_back(d);
      nxt.cmd = true;
      nxt.c = Cmd{d.w, 0, d.p};
      next_dm = t + (s == "high" ? 18 : 60 + rng() % 120);
    }
    const unsigned gap = s == "high" ? 1 : 1 + rng() % 4;
    if (!dms.empty() && cred && t >= dms.front().cmd_at && t >= last_row + gap) {
      Dm &d = dms.front();
      nxt.row = true;
      nxt.r.w = d.w;
      nxt.r.row = d.row;
      for (auto &x : nxt.r.d) x = rng();
      --cred;
      last_row = t;
      if (++d.row == kRows) dms.pop_front();
    }
    b.step(nxt, cur, false);
    cur = nxt;
  }
  std::printf("pca_eng: cg %s, %llu cycles, %u credits: PASS\n", scen, (unsigned long long)b.cyc, b.credits_seen);
  return 0;
}

}  // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  g_argv = argv;
  if (argc == 3 && !std::strcmp(argv[1], "--trace")) return runTrace(argv[2]);
  if (argc == 4 && !std::strcmp(argv[1], "--cg")) return runCg(argv[2], argv[3]);
  std::fprintf(stderr, "usage: tb --trace F | --cg idle|medium|high VCD\n");
  return 2;
}
