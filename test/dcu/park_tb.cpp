//===-- park_tb.cpp - dcu_park bench: one bank's parked answers -----------===//
//
// Drives one bank's park as dcu_bctl, dcu_rarb and dcu_bdat do (DCU tab rev
// 219, "Where the park, pin and level sit"; DI-153's write stages): the
// bank's reads, at most one every other cycle and none while the cap
// stands, each answering at D3 (av), its descriptor at D4, its lost bit at
// D4 (a late answer that found no slot) and its CE at D6; the re-read's go
// on a standing want, its read the cycle after, an access with no av whose
// CE comes at D6 like any read's, its entry in flight to D7 (MA rev 461);
// and each cycle a victim-pick check and a write/invalidate check, biased
// to the sets the park holds or is about to. Checks every output, every
// cycle, against a value model of the same rules (the request's payload
// while want stands).
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py): idle is reset and no read; medium a read about one
// cycle in three; high one every other cycle; the checks' sets change only
// with a read or a re-read.
// --control pinbypass builds on CCV_CTL_PARK_PIN_BYPASS (the write-in rows
// not compared), capce on CCV_CTL_PARK_CAP_IGNORES_CE (CE entries left out
// of the cap), cekeeps on CCV_CTL_PARK_CE_KEEPS (a CE entry kept past its
// second re-read, its pin leaked), rrce on CCV_CTL_PARK_REREAD_CE_RETIRES (a re-read's CE
// ignored, its entry retired at D7; MA rev 461), nocarry on
// CCV_CTL_PARK_NO_CARRY (the answers at D3 and D4 not compared) and nolead on
// CCV_CTL_PARK_NO_LEAD (a fill lead's cycle checked against vck; MA rev
// 464): each must fail.
//===----------------------------------------------------------------------===//
#include "Vdcu_park.h"
#include "verilated.h"
#include "verilated_vcd_c.h"
#include "ccv_params.h"

#include <array>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <deque>
#include <memory>
#include <random>
#include <set>
#include <string>
#include <vector>

// k + i from the params; a build at other parameters (-GNI=...) names its
// own with -DPARK_NE.
#ifndef PARK_NE
#define PARK_NE (ccv::prov::kDcuParkBank + ccv::prov::kDcuParkInflight)
#endif

namespace {

constexpr unsigned kNe = PARK_NE, kK = ccv::prov::kDcuParkBank, kW = ccv::prov::kDcuParkW, kWays = 8;
constexpr unsigned kAgl = 6, kAgc = 8, kAgm = 7;

int g_argc;
char **g_argv;

// The descriptor, packed as the RTL packs it: set 6, way 3, rid 6, hit, og, miss.
struct Desc {
  unsigned set = 0, way = 0, rid = 0;
  bool hit = false, og = false, miss = false;
  bool operator==(const Desc &o) const {
    return set == o.set && way == o.way && rid == o.rid && hit == o.hit && og == o.og && miss == o.miss;
  }
};

struct Model {
  bool avq = false, s1v = false, s2v = false, lsq = false, ceq = false;
  Desc s1, s2;
  std::array<bool, kNe> v{}, lst{}, ce{};
  std::array<unsigned, kNe> age{};
  std::array<unsigned, kNe> lag{};   // the late age, the old bit's: restarts at a stay (MA, DI-165 (3))
  std::array<Desc, kNe> d{};
  int p = -1;
  bool gq = false, want = false;
  std::array<bool, kNe> fly{};       // a re-read in flight, D1 to D7 (MA rev 461)
  std::array<unsigned, kNe> fc{};
  bool rcq = false;                  // the re-read's CE, at its D7
  Desc rq;
  bool rqce = false, rqfst = false;
  bool cap = false, old = false;
  unsigned vpin = 0;
  bool wpin = false;
  unsigned spin = 0;                 // the store read's way mask (MA rev 578 (4))
  unsigned nvalid() const {
    unsigned n = 0;
    for (bool x : v) n += x;
    return n;
  }
};

struct In {
  bool av = false, lost = false, ce = false, go = false;
  Desc ds;
  unsigned vck = 0, wck = 0, wway = 0, sck = 0;
  bool fl = false;      // dcu_mshr's F+1 lead for the bank: its set is the check's
  unsigned fls = 0;
};

// Coverage of the model's own events.
struct Cov {
  unsigned merge = 0, second = 0, cap = 0, old = 0, go = 0, w1 = 0, w2 = 0, wc = 0, room = 0, noans = 0, rce = 0, spin = 0;
  unsigned d34 = 0, lead = 0;
  unsigned stay = 0;            // an entry staying, its late age restarted   // a pin from the D3/D4 carry; a lead's check pinned
};

// The reference: no control changes it (the RTL's control builds must diverge).
Model step(const Model &m, const In &in, Cov &cov, bool &overflow) {
  Model n = m;
  n.avq = in.av;
  n.s1v = m.avq;
  n.s2v = m.s1v;
  n.lsq = in.lost;
  n.ceq = in.ce && m.s2v;   // only a read that answered takes a CE entry
  if (m.avq) n.s1 = in.ds;
  if (m.s1v) n.s2 = m.s1;
  std::array<bool, kNe> inf{}, go0{}, fd{}, mrg{}, wl{}, wc{};
  bool any_mrg = false;
  for (unsigned e = 0; e < kNe; ++e) {
    go0[e] = m.gq && m.p == int(e);
    fd[e] = m.fly[e] && m.fc[e] == 0;
    inf[e] = go0[e] || m.fly[e];
    n.fly[e] = go0[e] || (m.fly[e] && !fd[e]);
    n.fc[e] = go0[e] ? 6 : m.fc[e] - (m.fly[e] ? 1 : 0);
    mrg[e] = m.ceq && m.v[e] && m.lst[e] && !m.ce[e] && m.age[e] == kAgm;
    any_mrg |= mrg[e];
  }
  int tl = -1, tc = -1;
  for (unsigned e = 0; e < kNe; ++e)
    if (!m.v[e] && tl < 0) tl = int(e);
  for (unsigned e = 0; e < kNe; ++e)
    if (!m.v[e] && !(m.lsq && tl == int(e)) && tc < 0) tc = int(e);
  if (m.lsq) {
    if (tl < 0) overflow = true;
    else wl[unsigned(tl)] = true;
  }
  if (m.ceq && !any_mrg) {
    if (tc < 0) overflow = true;
    else wc[unsigned(tc)] = true, ++cov.wc;
  }
  cov.merge += any_mrg;
  for (unsigned e = 0; e < kNe; ++e) {
    // A re-read's end at its D7 (MA rev 461): free; or keep for the
    // second answer (late and CE'd); or its own CE on an entry without one.
    const bool keep2 = m.lst[e] && m.ce[e];
    const bool cv = m.rcq && !m.ce[e];
    const bool rt = fd[e] && !keep2 && !cv;
    if (fd[e] && keep2) ++cov.second;
    if (fd[e] && cv) ++cov.rce;
    n.v[e] = wl[e] || wc[e] || (m.v[e] && !rt);
    n.lst[e] = wl[e] || (m.lst[e] && !fd[e] && !wc[e]);
    n.ce[e] = wc[e] || mrg[e] || (fd[e] && cv) || (m.ce[e] && !wl[e] && !rt);
    if (wl[e]) n.d[e] = m.s1;
    else if (wc[e]) n.d[e] = m.s2;
    n.age[e] = wl[e] ? kAgl : wc[e] ? kAgc : (m.v[e] && m.age[e] != 15) ? m.age[e] + 1 : m.age[e];
    const bool sty = fd[e] && (keep2 || cv);
    if (sty) ++cov.stay;
    n.lag[e] = wl[e] ? kAgl : wc[e] ? kAgc : sty ? 1 : (m.v[e] && m.lag[e] != 15) ? m.lag[e] + 1 : m.lag[e];
  }
  // The request.
  std::array<bool, kNe> el{};
  bool any_el = false;
  for (unsigned e = 0; e < kNe; ++e) {
    el[e] = m.v[e] && m.age[e] >= kAgm && !inf[e];
    any_el |= el[e];
  }
  int pk = -1;
  for (unsigned e = 0; e < kNe; ++e)
    if (el[e] && (pk < 0 || m.age[e] > m.age[unsigned(pk)])) pk = int(e);
  if (!m.want && any_el) {
    n.p = pk;
    n.rq = m.d[unsigned(pk)];
    n.rqce = n.ce[unsigned(pk)];
    n.rqfst = m.lst[unsigned(pk)];
  }
  n.want = m.want ? !in.go : any_el;
  n.gq = in.go;
  n.rcq = in.ce;
  cov.go += in.go;
  // The cap and the old bit.
  unsigned cnt = 0;
  bool old = false;
  for (unsigned e = 0; e < kNe; ++e) {
    cnt += n.v[e];
    old |= n.v[e] && n.lag[e] >= kW;
  }
  n.cap = cnt >= kK;
  n.old = old;
  cov.cap += n.cap;
  cov.old += n.old;
  // The pin: the entries, s1 at D5, s2 at D6 and D7 (the write-in rows),
  // and the answers at D3 and D4 from dcu_bctl's carry, against the check's
  // set: a fill's lead's when one comes, else vck (MA rev 464).
  unsigned vp = 0, sp = 0;
  bool wp = false;
  const unsigned chk = in.fl ? in.fls : in.vck;
  auto row = [&](bool v, const Desc &x, unsigned *hit) {
    if (!v) return;
    if (x.set == chk) vp |= 1u << x.way;
    if (x.set == in.sck) sp |= 1u << x.way;
    if (x.set == in.wck && x.way == in.wway) wp = true;
    if (hit && (x.set == chk || (x.set == in.wck && x.way == in.wway))) ++*hit;
  };
  if ((in.av || m.avq) && in.ds.set == chk) vp |= 1u << in.ds.way, ++cov.d34;
  if ((in.av || m.avq) && in.ds.set == in.sck) sp |= 1u << in.ds.way;
  for (unsigned e = 0; e < kNe; ++e) row(m.v[e], m.d[e], nullptr);
  row(m.s1v, m.s1, m.lsq ? &cov.w1 : nullptr);
  row(m.s2v || m.ceq, m.s2, m.ceq ? &cov.w2 : nullptr);
  if (in.fl && vp) ++cov.lead;
  n.vpin = vp;
  n.wpin = wp;
  n.spin = sp;
  cov.spin += sp != 0;
  return n;
}

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vdcu_park> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;

  explicit Bench(const char *vcd_path) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vdcu_park>(ctx.get());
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
    dut->dcu_core_clk = 0;
    eval();
    dut->dcu_core_clk = 1;
    eval();
    ++cyc;
  }
  void fail(const std::string &what) {
    if (++fails <= 20)
      std::fprintf(stderr, "park: cycle %llu: %s\n", (unsigned long long)cyc, what.c_str());
  }
  void expect(bool ok, const std::string &what) {
    ++checked;
    if (!ok) fail(what);
  }
};

void drive(Vdcu_park &d, const In &in) {
  d.av_cc05h = in.av;
  d.ds_set_cc06h = in.ds.set;
  d.ds_way_cc06h = in.ds.way;
  d.ds_rid_cc06h = in.ds.rid;
  d.ds_hit_cc06h = in.ds.hit;
  d.ds_og_cc06h = in.ds.og;
  d.ds_miss_cc06h = in.ds.miss;
  d.lost_cc06h = in.lost;
  d.ce_cc08h = in.ce;
  d.go_cc08h = in.go;
  d.vck_set_cc08h = in.vck;
  d.flv_cc07h = in.fl;
  d.fls_cc07h = in.fls;
  d.wck_set_cc08h = in.wck;
  d.wck_way_cc08h = in.wway;
  d.sck_set_cc08h = in.sck;
}

// A bank access in flight: its answer's events by cycle.
struct Acc {
  uint64_t at;      // D0
  Desc ds;
  bool lost, ce;
  bool ans = true;  // a read with an answer (a store's read has none)
  bool rr = false;  // a parked answer's re-read: no av, its CE by its entry
};

int run(const std::string &scenario, const char *vcd, const std::string &ctl, uint64_t seed, unsigned cap_lag) {
  Bench b(vcd);
  std::mt19937_64 r(seed);
  auto below = [&](unsigned n) { return unsigned(r() % n); };
  auto &d = *b.dut;
  In in;
  d.rst_n = 0;
  drive(d, in);
  for (unsigned i = 0; i < 4; ++i) b.edge();
  d.rst_n = 1;
  b.edge();   // the flopped reset releases a cycle on (RST-1)
  b.edge();
  Model m;
  Cov cov;
  const bool rnd = scenario.empty();
  const unsigned n = rnd ? 60000 : scenario == "idle" ? 3000 : 4000;
  std::deque<Acc> accs;
  std::set<uint64_t> busy;   // the bank's access cycles
  bool overflow = false;
  unsigned rid = 0;
  bool cap_prev = false;   // --cap-lag 1: the read's issue sees the cap a cycle late

  for (unsigned c = 0; c < n; ++c) {
    const uint64_t now = b.cyc;
    // ---- Check every output against the model ------------------------------
    b.expect(bool(d.want_cc09h) == m.want, "want " + std::to_string(d.want_cc09h));
    if (m.want) {
      Desc x;
      x.set = d.rq_set_cc09h;
      x.way = d.rq_way_cc09h;
      x.rid = d.rq_rid_cc09h;
      x.hit = d.rq_hit_cc09h;
      x.og = d.rq_og_cc09h;
      x.miss = d.rq_miss_cc09h;
      b.expect(x == m.rq, "request payload");
      b.expect(bool(d.rq_ce_cc09h) == m.rqce, "request ce");
      b.expect(bool(d.rq_first_cc09h) == m.rqfst, "request first");
    }
    b.expect(bool(d.cap_cc09h) == m.cap, "cap");
    b.expect(bool(d.old_cc09h) == m.old, "old");
    b.expect(unsigned(d.vpin_cc09h) == m.vpin,
             "vpin " + std::to_string(d.vpin_cc09h) + " want " + std::to_string(m.vpin));
    b.expect(bool(d.wpin_cc09h) == m.wpin, "wpin");
    b.expect(unsigned(d.spin_cc09h) == m.spin,
             "spin " + std::to_string(d.spin_cc09h) + " want " + std::to_string(m.spin));
    if (!ctl.empty() && b.fails) break;   // a control has diverged

    // ---- This cycle's inputs ------------------------------------------------
    In ni;
    // The rates: a read's chance, a late answer losing, a CE.
    unsigned rd_pct, lost_pct, ce_pct;
    if (scenario == "idle") rd_pct = 0, lost_pct = 0, ce_pct = 0;
    else if (scenario == "medium") rd_pct = 33, lost_pct = 25, ce_pct = 8;
    else if (scenario == "high") rd_pct = 100, lost_pct = 30, ce_pct = 10;
    else {
      // Phases: light, heavy, CE-heavy, burst, and every read parking (its
      // CE at D7, the latest write: the k + i bound's worst case, DI-153).
      const unsigned ph = (c / 500) % 5;
      rd_pct = ph == 0 ? 30 : 100;
      lost_pct = ph == 1 ? 50 : ph == 3 ? 80 : ph == 4 ? 0 : 20;
      ce_pct = ph == 2 ? 50 : ph == 4 ? 100 : 8;
    }
    auto freeAt = [&](uint64_t x) { return !busy.count(x - 1) && !busy.count(x) && !busy.count(x + 1); };
    // The go (dcu_rarb's flop, seen now): decided last cycle on the want it
    // saw then; its read is the next cycle, an access.
    static bool go_next = false;
    ni.go = go_next;
    // A new read now (D0), unless the cap stands or the bank is busy.
    bool issued = false;
    const bool capped = cap_lag ? cap_prev : m.cap;
    cap_prev = m.cap;
    if (below(100) < rd_pct && !capped && freeAt(now)) {
      Acc a;
      a.at = now;
      a.ds.set = rnd ? below(64) : below(8);
      a.ds.way = below(kWays);
      a.ds.rid = rid++ & 63;
      a.ds.hit = true;
      a.ds.og = below(8) == 0;
      a.ds.miss = false;
      a.lost = below(100) < lost_pct;
      a.ce = below(100) < ce_pct;
      // Now and then a read with no answer (a store's), whose CE must not
      // take an entry (random mode; the scenarios keep to answers).
      if (rnd && below(8) == 0) {
        a.ans = false;
        a.lost = false;
        cov.noans += a.ce;
      }
      accs.push_back(a);
      busy.insert(now);
      issued = true;
    }
    if (ni.go) {   // the re-read's read next cycle
      Acc a;
      a.at = now + 1;
      a.ds = m.rq;
      a.lost = false;
      a.ce = below(100) < ce_pct;   // its own CE: the entry stays (MA rev 461)
      a.rr = true;
      a.ans = false;                // no av on a park re-read (DI-155 (3))
      accs.push_back(a);
      busy.insert(now + 1);
    }
    (void)issued;
    // Decide next cycle's go: on the want the go flop sees now, never two in
    // a row, its read (two cycles on) free.
    go_next = m.want && !ni.go && below(100) < (scenario == "idle" ? 0 : 60) && freeAt(now + 2);
    if (go_next) busy.insert(now + 2);   // reserve the re-read's read
    // The accesses' events now.
    for (const Acc &a : accs) {
      // (dcu_bctl's carry holds the row from D3 through D4)
      if (a.at + 3 == now && a.ans) ni.av = true, ni.ds = a.ds;
      if (a.at + 4 == now && a.ans) {
        ni.ds = a.ds;
        ni.lost = a.lost;
      }
      if (a.at + 6 == now) ni.ce = a.ce;
    }
    while (!accs.empty() && accs.front().at + 8 < now) accs.pop_front();
    for (auto it = busy.begin(); it != busy.end() && *it + 4 < now;) it = busy.erase(it);
    // The checks: biased to the sets held, staged or arriving.
    static unsigned vck = 0, wck = 0, wway = 0, sck = 0;
    const bool move = rnd || (scenario != "idle" && (ni.av || ni.go));
    if (move) {
      std::vector<Desc> live;
      for (unsigned e = 0; e < kNe; ++e)
        if (m.v[e]) live.push_back(m.d[e]);
      if (m.s1v) live.push_back(m.s1);
      if (m.s2v || m.ceq) live.push_back(m.s2);
      if (ni.av || m.avq) live.push_back(ni.ds);   // the D3/D4 carry
      auto pickd = [&]() { return live.empty() || below(3) == 0 ? Desc{below(64), below(8)} : live[below(unsigned(live.size()))]; };
      const Desc a = pickd(), bb = pickd(), lf = pickd(), sc = pickd();
      vck = a.set;
      ni.fl = below(6) == 0;
      ni.fls = lf.set;
      wck = bb.set;
      wway = below(4) == 0 ? below(8) : bb.way;
      sck = sc.set;
    }
    ni.vck = vck;
    ni.wck = wck;
    ni.wway = wway;
    ni.sck = sck;
    drive(d, ni);
    m = step(m, ni, cov, overflow);
    if (overflow && ctl.empty()) {
      b.fail("park overflow in the model: a write found no free entry (k + i too small for R = 7?)");
      overflow = false;
    }
    b.edge();
  }
  if (rnd && ctl.empty() &&
      (!cov.merge || !cov.second || !cov.cap || !cov.old || !cov.go || !cov.w1 || !cov.w2 || !cov.wc || !cov.noans || !cov.rce || !cov.d34 || !cov.lead || !cov.stay || !cov.spin)) {
    std::fprintf(stderr, "park: coverage: merge %u, second %u, cap %u, old %u, go %u, write-in s1 %u, s2 %u, ce entry %u, CE with no answer %u, re-read CE %u, D3/D4 pin %u, lead pin %u, stay %u, store pin %u\n",
                 cov.merge, cov.second, cov.cap, cov.old, cov.go, cov.w1, cov.w2, cov.wc, cov.noans, cov.rce, cov.d34, cov.lead, cov.stay, cov.spin);
    ++b.fails;
  }
  std::printf("park%s %s: %llu cycles, %u values checked, %u mismatches: %s\n",
              ctl.empty() ? ":" : (" control " + ctl + ":").c_str(),
              rnd ? "random" : scenario.c_str(), (unsigned long long)b.cyc, b.checked, b.fails,
              b.fails ? "FAIL" : "PASS");
  if (rnd && ctl.empty())
    std::printf("park: coverage: merge %u, second %u, cap %u, old %u, go %u, write-in s1 %u, s2 %u, ce entry %u, CE with no answer %u, re-read CE %u, D3/D4 pin %u, lead pin %u, stay %u, store pin %u\n",
                cov.merge, cov.second, cov.cap, cov.old, cov.go, cov.w1, cov.w2, cov.wc, cov.noans, cov.rce, cov.d34, cov.lead, cov.stay, cov.spin);
  return b.fails ? 1 : 0;
}

}  // namespace

int main(int argc, char **argv) {
  g_argc = argc;
  g_argv = argv;
  std::string scenario, ctl;
  const char *vcd = nullptr;
  uint64_t seed = 1;
  unsigned cap_lag = 0;
  for (int i = 1; i + 1 < argc; ++i) {
    if (!std::strcmp(argv[i], "--cap-lag")) cap_lag = unsigned(std::strtoul(argv[i + 1], nullptr, 0));
    if (!std::strcmp(argv[i], "--control")) ctl = argv[i + 1];
    if (!std::strcmp(argv[i], "--seed")) seed = std::strtoull(argv[i + 1], nullptr, 0);
  }
  if (!ctl.empty() && ctl != "pinbypass" && ctl != "capce" && ctl != "rrce" && ctl != "cekeeps" &&
      ctl != "nocarry" && ctl != "nolead") {
    std::fprintf(stderr, "park: unknown control %s\n", ctl.c_str());
    return 2;
  }
  for (int i = 1; i + 2 < argc; ++i)
    if (!std::strcmp(argv[i], "--cg")) {
      scenario = argv[i + 1];
      vcd = argv[i + 2];
      if (scenario != "idle" && scenario != "medium" && scenario != "high") {
        std::fprintf(stderr, "park: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, ctl, seed, cap_lag);
}
