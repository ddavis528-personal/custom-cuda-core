//===-- late_tb.cpp - miu_late bench: a record's completion ---------------===//
//
// Drives miu_late as its neighbours do. Records (8) are allocated with a
// random MQ entry and a random count of passes owed (1 to 6). A pass's data
// goes on a back port (bv at c, its tag {record, L} and mlc_miss at c+1);
// once a record's last pass has gone at c, miu_rec's dn rises at c+3 and
// stays until two cycles after miu_late's free (fr at T: dn low from T+2),
// as miu_rec's flops do (its flop of fr opens the record's gate); the record is allocated again later. miu_hitq's R1
// line (hv, hp, hs per lookup slot) and the slots' credit flags (cr) are
// random every cycle. Each record's copy (miu_rec's cp, MI-187) is written
// at its allocation and held for its life; a free record's copy changes now
// and then, as a new memop's A2 write would.
// Checks, every cycle, against a value model: per slot, the lowest done
// record not yet sent goes when no first pass may complete on the slot and
// cr is up; the valid and the free a cycle after the pick, the payload
// (mlc_miss ORed over the record's passes, rob_tag, done_row, rs_idx and
// the issue mask from the record's copy of the echo; no MQ entry, which
// MA-54 frees at the last pass's launch + 2) a cycle after that, only under
// the valid. The pick waits for its lead: a done record not freed in the
// last two cycles, as of the cycle before. The floor: a completion's valid is at least 4 cycles
// after its record's last data (5 with no other record done), and past its
// memop's contract cycle (allocation + 5; its first data goes 10 cycles
// after the allocation at the earliest): MI-81 (1), the due stamp's place.
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py): idle no pass; medium a pass on about a third of the
// cycles; high a pass nearly every cycle.
// --control nobusy models no hold for a first pass's completion;
// --control nomlc drops mlc_miss; --control nocredit ignores cr;
// --control early raises miu_rec's dn a cycle early (a record completing
// before the data floor), which the floor check must catch; --control
// btlate drives a back's tag a cycle late (the stale read of bt that CCV-L23
// declares in ccv_miu.feedback.json: mlc_miss lands on another record).
// Each must fail.
//===----------------------------------------------------------------------===//
#include "Vmiu_late.h"
#include "ccv_params.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include <algorithm>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <map>
#include <memory>
#include <random>
#include <string>
#include <vector>

namespace {

constexpr unsigned kNS = 4, kNR = 8, kNE = 40, kNB = 4, kEW = 6, kSB = 2, kGT = 8, kLW = 5;
constexpr unsigned kNC = kNE / kNS;
// The echo's widths, from the generated parameters as miu_late takes them (OI-318).
constexpr unsigned kTW = ccv::prov::kWRobTag, kDW = 2, kIW = ccv::prov::kWRsIdx, kNL = ccv::kWLaneMask,
                   kHW = kTW + kDW + kIW + ccv::prov::kWPhysReg + ccv::kWPhysPos + ccv::prov::kWPhysPred + kNL;
static_assert(kHW <= 64, "HI wider than its uint64_t");
// A record's copy (miu_rec's): {echo, A1 bits, lane map}, the echo on top.
constexpr unsigned kCP = kHW + ccv::kWChwidth + kNS + 3 + kNL * 7;
constexpr uint64_t maskOf(unsigned n) { return n >= 64 ? ~0ull : (1ull << n) - 1; }

int g_argc;
char **g_argv;

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vmiu_late> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  std::string ctl;

  Bench(const char *vcd_path, std::string c) : ctl(std::move(c)) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    // An assertion is reported and counted (below), and the run goes on, so
    // a control the module's back_open trips (early) still meets the bench's
    // own check (the floor) too.
    ctx->fatalOnError(false);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vmiu_late>(ctx.get());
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
    if (vcd) vcd->dump(t);
    t += 5;
  }
  void edge() {
    dut->miu_core_clk = 0;
    eval();
    dut->miu_core_clk = 1;
    eval();
    ++cyc;
  }
};

uint64_t field(const uint32_t *w, unsigned lo, unsigned n) {
  uint64_t v = 0;
  for (unsigned i = 0; i < n; ++i) v |= uint64_t(w[(lo + i) / 32] >> ((lo + i) % 32) & 1u) << i;
  return v;
}
void put(uint32_t *w, unsigned lo, unsigned n, uint64_t v) {
  for (unsigned i = 0; i < n; ++i) {
    const unsigned b = lo + i;
    w[b / 32] = (w[b / 32] & ~(1u << (b % 32))) | (uint32_t(v >> i & 1u) << (b % 32));
  }
}

struct Rec {
  bool al = false;        // allocated
  unsigned e = 0;         // MQ entry
  unsigned owed = 0;      // passes still to go
  bool ml = false;        // mlc_miss over its passes
  uint64_t dn_at = 0;     // dn rises (its last data + 3)
  uint64_t dn_until = ~0ull;   // dn low from here (fr + 2)
  uint64_t last = 0;      // its last data
  bool sent = false;      // the model's: completed, dn not yet low
  uint64_t free_at = 0;   // may be allocated again from here
  uint64_t due = 0;       // its memop's contract cycle (the completion's)
  uint64_t first = 0;     // its first data may go from here
};
// A record is allocated at A2 (H+3, the drop at 08); its memop's contract
// completion is at 13, 5 cycles on; its first pass is picked the cycle after
// at the earliest and its data goes at R1 + 1 (H-1 pick, launch at H+1, R1 at
// H+7): 10 cycles after the allocation.
constexpr uint64_t kDue = 5, kFirst = 10;

struct Want {
  unsigned cv = 0, fr = 0;
};
struct Pay {
  unsigned cv = 0;
  unsigned ml[kNS] = {};
  uint64_t hi[kNS] = {};   // the echo's bits (63)
};

int run(const std::string &scenario, const char *vcd, const std::string &ctl) {
  Bench b(vcd, ctl);
  std::mt19937_64 rng(0x1a7e);
  auto below = [&](unsigned n) { return unsigned(rng() % n); };
  const bool rnd = scenario.empty();
  const unsigned n = rnd ? 50000 : scenario == "idle" ? 3000 : 4000;
  const unsigned rate = scenario == "idle" ? 0 : scenario == "medium" ? 3 : 1;

  Rec rec[kNR];
  uint64_t cp[kNR] = {};   // each record's copy of the echo
  for (unsigned r = 0; r < kNR; ++r) cp[r] = rng() & maskOf(kHW);
  // The copies' other bits (A1 bits and lane map), noise miu_late must not read.
  for (unsigned i = 0; i < kNR * kCP; i += 64) put(b.dut->cp_cm04h.data(), i, std::min(64u, kNR * kCP - i), rng());
  std::map<uint64_t, Want> want;   // valid and free, by cycle
  std::map<uint64_t, Pay> pay;     // payload, by cycle
  std::map<uint64_t, std::vector<std::pair<unsigned, unsigned>>> bnext;   // tags and mlc at c+1
  bool dl = false;
  unsigned lastfp = 0;   // the free the cycle before lastw's (miu_late's fp)
  Want lastw;        // the flops' values this cycle (the model's)   // the pick's lead: a done record not freed, last cycle
  unsigned cov_busy = 0, cov_nocr = 0, cov_wait = 0, cov_ml = 0, cov_two = 0;

  b.dut->rst_n = 0;
  b.dut->bv_cm00h = 0;
  b.dut->dn_cm04h = 0;
  b.dut->hv_cm04h = 0;
  b.dut->cr_cm04h = 0;
  for (unsigned i = 0; i < 4; ++i) b.edge();
  b.dut->rst_n = 1;
  b.edge();

  uint32_t bt_prev = 0;   // --control btlate
  for (uint64_t c = b.cyc; b.cyc < n + 5; ++c) {
    const bool work = b.cyc < n;
    // ---- allocate --------------------------------------------------------
    for (unsigned r = 0; r < kNR; ++r) {
      Rec &x = rec[r];
      if (!x.al && work && c >= x.free_at && rate && below(rate * 4) == 0) {
        x = Rec{};
        x.al = true;
        x.e = below(kNE);
        x.owed = 1 + below(6);
        cp[r] = rng() & maskOf(kHW);   // its A2 write
        x.due = c + kDue;
        x.first = c + kFirst;
      }
    }
    // ---- backs: bv at c, tag and mlc at c+1 ------------------------------
    unsigned bv = 0;
    for (unsigned j = 0; j < kNB && work && rate; ++j) {
      if (below(rate * 2)) continue;
      std::vector<unsigned> c_r;
      for (unsigned r = 0; r < kNR; ++r)
        if (rec[r].al && rec[r].owed && c >= rec[r].first) c_r.push_back(r);
      if (c_r.empty()) break;
      const unsigned r = c_r[below(unsigned(c_r.size()))];
      Rec &x = rec[r];
      const unsigned ml = below(4) == 0;
      x.ml |= ml;
      if (--x.owed == 0) {
        x.last = c;
        x.dn_at = c + (ctl == "early" ? 2 : 3);
      }
      bv |= 1u << j;
      bnext[c + 1].push_back({j, (r << kLW | below(1u << kLW)) | ml << 8});
    }
    b.dut->bv_cm00h = bv;
    {
      uint32_t bt = 0;
      unsigned bl = 0;
      auto it = bnext.find(c);
      if (it != bnext.end()) {
        for (auto [j, v] : it->second) {
          bt |= (v & 0xffu) << (j * kGT);
          bl |= (v >> 8 & 1u) << j;
        }
        bnext.erase(it);
      } else {
        bt = uint32_t(rng());   // a payload without its valid: anything
      }
      // --control btlate: the tag a cycle late (the module reads last
      // cycle's bt under this cycle's back), mlc_miss on time.
      b.dut->bt_cm01h = ctl == "btlate" ? bt_prev : bt;
      bt_prev = bt;
      b.dut->bl_cm01h = bl;
    }
    // ---- dn and re --------------------------------------------------------
    unsigned dn = 0;
    uint64_t re = 0;
    for (unsigned r = 0; r < kNR; ++r) {
      Rec &x = rec[r];
      if (x.al && !x.owed && c >= x.dn_at && c < x.dn_until) dn |= 1u << r;
      if (c >= x.dn_until && x.al) {
        x.al = false;
        x.sent = false;
        x.free_at = c + 1 + below(3);
      }
      re |= uint64_t(x.e) << (r * kEW);
    }
    b.dut->dn_cm04h = dn;
    b.dut->re_cm04h = re;
    // ---- the slots ----------------------------------------------------------
    unsigned hv = 0, hp = 0, hs = 0, cr = 0;
    if (rate) {
      for (unsigned k = 0; k < kNS; ++k) {
        if (below(rate * 3) == 0) {
          hv |= 1u << k;
          if (below(3) == 0) hp |= 1u << k;
          hs |= below(kNS) << (k * kSB);
        }
      }
      for (unsigned s = 0; s < kNS; ++s)
        if (below(8)) cr |= 1u << s;
    } else {
      cr = 0xf;
    }
    b.dut->hv_cm04h = hv;
    b.dut->hp_cm04h = hp;
    b.dut->hs_cm04h = hs;
    b.dut->cr_cm04h = cr;
    // ---- the copies: a free record's changes now and then ---------------------
    if (rate && below(4) == 0) {
      const unsigned r = below(kNR);
      if (!rec[r].al) cp[r] = rng() & maskOf(kHW);
    }
    for (unsigned r = 0; r < kNR; ++r) put(b.dut->cp_cm04h.data(), r * kCP + kCP - kHW, kHW, cp[r]);
    // ---- the model's pick ---------------------------------------------------
    {
      unsigned busy = 0;
      for (unsigned k = 0; k < kNS; ++k)
        if ((hv >> k & 1u) && !(hp >> k & 1u)) busy |= 1u << (hs >> (k * kSB) & 3u);
      Want w;
      Pay p;
      unsigned done = 0;
      for (unsigned r = 0; r < kNR; ++r)
        if ((dn >> r & 1u) && !rec[r].sent) done |= 1u << r;
      const unsigned cvnow = lastw.cv, frnow = lastw.fr, fpnow = lastfp;
      // The flops open on the lead, a standing valid or last cycle's free; a
      // record whose dn rose this cycle waits for the lead.
      const bool en = dl || cvnow || fpnow;
      dl = (dn & ~frnow & ~fpnow) != 0;
      if (!en) done = 0;
      for (unsigned s = 0; s < kNS; ++s) {
        const bool bz = ctl == "nobusy" ? false : busy >> s & 1u;
        const bool ok = ctl == "nocredit" ? true : cr >> s & 1u;
        unsigned in_s = 0;
        for (unsigned r = 0; r < kNR; ++r)
          if ((done >> r & 1u) && rec[r].e / kNC == s) ++in_s;
        if (in_s > 1) ++cov_two;
        for (unsigned r = 0; r < kNR; ++r)
          if ((done >> r & 1u) && rec[r].e / kNC == s) {
            if (bz) { ++cov_busy; break; }
            if (!ok) { ++cov_nocr; break; }
            w.cv |= 1u << s;
            w.fr |= 1u << r;
            p.cv |= 1u << s;
            p.hi[s] = cp[r];   // held while the record is: its free is a cycle on, its reuse later
            p.ml[s] = ctl == "nomlc" ? 0 : rec[r].ml;
            if (rec[r].ml) ++cov_ml;
            // The floors (MI-81 (1)): after the record's last data, and past
            // its memop's contract cycle.
            if (c + 1 < rec[r].last + 4 || c + 1 <= rec[r].due) {
              ++b.fails;
              std::fprintf(stderr, "late: record %u completes at %llu, its data at %llu, due %llu\n", r,
                           (unsigned long long)(c + 1), (unsigned long long)rec[r].last,
                           (unsigned long long)rec[r].due);
            }
            break;
          }
      }
      if (done & ~w.fr) ++cov_wait;
      for (unsigned r = 0; r < kNR; ++r)
        if (w.fr >> r & 1u) rec[r].sent = true;
      want[c + 1] = w;
      if (p.cv) pay[c + 2] = p;
    }
    b.edge();
    // ---- check (outputs now hold cycle c+1's flops) -------------------------
    const uint64_t oc = c + 1;
    for (unsigned r = 0; r < kNR; ++r)
      if (b.dut->fr_cm04h >> r & 1u) rec[r].dn_until = oc + 2;
    {
      Want w;
      auto it = want.find(oc);
      if (it != want.end()) { w = it->second; want.erase(it); }
      lastfp = lastw.fr;
      lastw = w;
      ++b.checked;
      if (b.dut->cv_cm04h != w.cv || b.dut->fr_cm04h != w.fr) {
        if (++b.fails <= 20)
          std::fprintf(stderr, "late: cycle %llu: cv %x fr %02x, want cv %x fr %02x\n",
                       (unsigned long long)oc, unsigned(b.dut->cv_cm04h), unsigned(b.dut->fr_cm04h),
                       w.cv, w.fr);
      }
    }
    {
      auto it = pay.find(oc);
      if (it != pay.end()) {
        const Pay &p = it->second;
        for (unsigned s = 0; s < kNS; ++s) {
          if (!(p.cv >> s & 1u)) continue;
          ++b.checked;
          const unsigned ml = b.dut->cm_cm05h >> s & 1u;
          const unsigned rt = unsigned(b.dut->rt_cm05h >> (s * kTW) & maskOf(kTW));
          const unsigned dr = b.dut->dr_cm05h >> (s * kDW) & 3u;
          const unsigned ri = unsigned(b.dut->ri_cm05h >> (s * kIW) & maskOf(kIW));
          const uint32_t lm = b.dut->lm_cm05h[s];
          const uint64_t h = p.hi[s];
          const unsigned wrt = unsigned(h >> (kHW - kTW) & maskOf(kTW));
          const unsigned wdr = unsigned(h >> (kHW - kTW - kDW) & 3u);
          const unsigned wri = unsigned(h >> (kHW - kTW - kDW - kIW) & maskOf(kIW));
          const uint32_t wlm = uint32_t(h);
          if (ml != p.ml[s] || rt != wrt || dr != wdr || ri != wri || lm != wlm) {
            if (++b.fails <= 20)
              std::fprintf(stderr,
                           "late: cycle %llu slot %u: ml %u rt %u dr %u ri %u lm %08x, "
                           "want %u %u %u %u %08x\n",
                           (unsigned long long)oc, s, ml, rt, dr, ri, lm, p.ml[s], wrt,
                           wdr, wri, wlm);
          }
        }
        pay.erase(it);
      }
    }
  }
  if (rnd && (!cov_busy || !cov_nocr || !cov_wait || !cov_ml || !cov_two)) {
    std::fprintf(stderr, "late: coverage: busy %u, no credit %u, waits %u, mlc %u, two a slot %u\n",
                 cov_busy, cov_nocr, cov_wait, cov_ml, cov_two);
    ++b.fails;
  }
  if (b.ctx->gotError()) {
    std::fprintf(stderr, "late: an assertion failed\n");
    ++b.fails;
  }
  std::printf("late%s%s %s: %llu cycles, %u values checked, %u mismatches: %s\n",
              ctl.empty() ? "" : " control ", ctl.empty() ? ":" : (ctl + ":").c_str(),
              rnd ? "random" : scenario.c_str(), (unsigned long long)b.cyc, b.checked, b.fails,
              b.fails ? "FAIL" : "PASS");
  return b.fails ? 1 : 0;
}

}  // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  g_argv = argv;
  std::string scenario, ctl;
  const char *vcd = nullptr;
  for (int i = 1; i + 1 < argc; ++i)
    if (!std::strcmp(argv[i], "--control")) {
      ctl = argv[i + 1];
      if (ctl != "nobusy" && ctl != "nomlc" && ctl != "nocredit" && ctl != "early" && ctl != "btlate") {
        std::fprintf(stderr, "late: unknown control %s\n", ctl.c_str());
        return 2;
      }
    }
  for (int i = 1; i + 2 < argc; ++i)
    if (!std::strcmp(argv[i], "--cg")) {
      scenario = argv[i + 1];
      vcd = argv[i + 2];
      if (scenario != "idle" && scenario != "medium" && scenario != "high") {
        std::fprintf(stderr, "late: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, ctl);
}
