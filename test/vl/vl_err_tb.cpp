// tools/check-skel.sh: rtl/common/ccv_common_err.sv (AR 370 (6); DA rev
// 124), Verilated at N = 16, ROW_W = 9, SYN_W = 9 and CNT_W = 8 (so the
// counters saturate within the run), against a value model of its
// registers, cycle by cycle: random error events on random arrays, often
// several in a cycle, and host CSR requests (reads of every word, clears of
// the counters and the log, ERR_CTRL writes with thresholds and INJECT).
// Every response, ce_alert, inj_go and inj_two is compared before every
// edge. The model is the spec, not the RTL's pipeline: the counters add each
// cycle's popcount and stop at 2^CNT_W - 1; the log holds the first event
// since it was cleared, the lowest reporting array of its cycle, with
// overflow set by any other; a read sees the registers as they stand two
// cycles after its request lands (the RTL's documented latency).
// The RTL's own controls (-DCCV_CTL_ERR_*: NOSAT, OVERWRITE, HIGH_FIRST)
// must each make it differ; check-skel.sh builds each and requires that.
// Prints one line; exits 0 when RTL and model agree and every behaviour
// above was reached.
#include "Vccv_common_err.h"
#include "verilated.h"

#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <memory>
#include <random>

namespace {
constexpr unsigned N = 16, ROW_W = 9, SYN_W = 9, CNT_W = 8;
constexpr uint32_t CMAX = (1u << CNT_W) - 1;

struct Ev { bool v = false, ue = false, hit = false; uint32_t row = 0, syn = 0; };

// The registers as the spec defines them.
struct Model {
  uint32_t ce = 0, ue = 0;
  bool log_v = false, ovf = false, log_ue = false, log_hit = false;
  uint32_t log_arr = 0, log_row = 0, log_syn = 0;
  uint32_t thr = 0, iarr = 0;
  bool two = false;

  // One cycle's events, as they take effect.
  void events(const Ev *e) {
    unsigned nce = 0, nue = 0, n = 0;
    int first = -1;
    for (unsigned k = 0; k != N; ++k)
      if (e[k].v) {
        ++n;
        (e[k].ue ? nue : nce) += 1;
        if (first < 0) first = int(k);
      }
    ce = ce + nce > CMAX ? CMAX : ce + nce;
    ue = ue + nue > CMAX ? CMAX : ue + nue;
    if (!n) return;
    if (log_v || n > 1) ovf = true;
    if (!log_v) {
      const Ev &f = e[first];
      log_v = true, log_ue = f.ue, log_hit = f.hit, log_arr = unsigned(first);
      log_row = f.row, log_syn = f.syn;
    }
  }
  uint32_t read(uint32_t w) const {
    switch (w) {
    case 0: return ce;
    case 1: return ue;
    case 2: return !log_v ? 0 : uint32_t(log_v) << 31 | uint32_t(ovf) << 30 | uint32_t(log_ue) << 29 |
                   uint32_t(log_hit) << 28 | log_arr << 24 | log_syn;
    case 3: return log_v ? log_row : 0;
    case 4: return thr | uint32_t(two) << 17 | iarr << 20;
    default: return 0;
    }
  }
};

void setWide(uint32_t *w, unsigned words, unsigned lsb, unsigned n, uint32_t v) {
  for (unsigned i = 0; i != n; ++i) {
    const unsigned b = lsb + i;
    if (b / 32 >= words) return;
    w[b / 32] = (w[b / 32] & ~(1u << b % 32)) | ((v >> i & 1u) << b % 32);
  }
}
} // namespace

int main(int argc, char **argv) {
  const unsigned long cycles = argc > 1 ? std::strtoul(argv[1], nullptr, 10) : 50000;
  auto ctx = std::make_unique<VerilatedContext>();
  ctx->commandArgs(argc, argv);
  auto m = std::make_unique<Vccv_common_err>(ctx.get());
  std::mt19937_64 rng(20261128);
  auto pick = [&](unsigned n) { return unsigned(rng() % n); };

  Model md;
  // What the model must show, by cycle: the events of the payload in cycle
  // p take effect at p + 2 (visible to a read landing at p - 1 or later, as
  // the registers stand at its cycle c + 2); a CSR write in request cycle
  // c applies at c + 3, its effect seen from c + 3 on.
  Ev pay[N], nextPay[N];
  bool lead_next = false;              // payload due this cycle
  // Pipelined model effects: events and writes applied in cycle order.
  struct Pend { unsigned long at; int kind; Ev e[N]; uint32_t w, d; };
  std::vector<Pend> pend;
  // CSR traffic.
  long busy = 0;                       // cycles until a new request may land
  bool req_next = false;
  uint32_t req_addr = 0, req_data = 0;
  bool req_we = false;
  // Expected outputs, by cycle.
  struct Exp { bool done = false, read = false, err = false; uint32_t data = 0; };
  std::vector<std::pair<unsigned long, Exp>> rsp;
  unsigned long diffs = 0, reads = 0, writes = 0, multi = 0, sat = 0, ovf = 0, alerts = 0,
                gos = 0, bad = 0;

  m->clk = 0;
  m->rst_n = 0;
  for (int i = 0; i != 4; ++i) { m->clk = 1; m->eval(); m->clk = 0; m->eval(); }
  m->rst_n = 1;
  m->clk = 1; m->eval(); m->clk = 0; m->eval();   // the flopped reset
  bool alert_exp = false;
  uint64_t go_exp = 0;
  for (unsigned long t = 0; t != cycles; ++t) {
    // -- inputs ------------------------------------------------------------
    for (unsigned k = 0; k != N; ++k) pay[k] = nextPay[k];
    const bool have_pay = lead_next;
    // A lead this cycle: its payload next.
    const bool lead = pick(5) == 0;
    uint32_t leads = 0;
    for (unsigned k = 0; k != N; ++k) nextPay[k] = Ev{};
    if (lead) {
      const unsigned dens = pick(3) == 0 ? 3 : 12;
      while (!leads)
        for (unsigned k = 0; k != N; ++k)
          if (pick(dens) == 0) leads |= 1u << k;
      for (unsigned k = 0; k != N; ++k)
        if (leads >> k & 1)
          nextPay[k] = Ev{true, pick(3) == 0, pick(4) == 0, pick(1u << ROW_W), pick(1u << SYN_W)};
    }
    lead_next = lead;
    m->ev_lead = leads;
    uint32_t v = 0, ue = 0, hit = 0;
    for (unsigned k = 0; k != N; ++k) {
      // Outside a payload's cycle every field but ev_v is noise.
      const Ev e = have_pay && pay[k].v ? pay[k] : Ev{false, bool(pick(2)), bool(pick(2)),
                                                    pick(1u << ROW_W), pick(1u << SYN_W)};
      v |= uint32_t(e.v) << k, ue |= uint32_t(e.ue) << k, hit |= uint32_t(e.hit) << k;
      setWide(m->ev_row.data(), 5, k * ROW_W, ROW_W, e.row);
      setWide(m->ev_syn.data(), 5, k * SYN_W, SYN_W, e.syn);
    }
    m->ev_v = v, m->ev_ue = ue, m->ev_hit = hit;
    if (have_pay) {
      Pend p{t + 2, 0, {}, 0, 0};
      for (unsigned k = 0; k != N; ++k) p.e[k] = pay[k];
      pend.push_back(p);
      multi += __builtin_popcount(v) > 1;
    }
    // CSR: a request lands (csr_v), its payload next cycle.
    const bool issue = busy <= 0 && pick(8) == 0;
    m->csr_v = issue;
    if (req_next) {
      m->csr_req = uint64_t(req_addr) << 33 | uint64_t(req_data) << 1 | uint64_t(req_we);
      // The request landed at t - 1: applied in cycle t + 1, answered t + 2.
      if (req_we) {
        pend.push_back(Pend{t + 2, 1, {}, req_addr, req_data});
        ++writes;
      } else {
        pend.push_back(Pend{t + 1, 2, {}, req_addr, 0});
        ++reads;
      }
      Exp x;
      x.done = true;
      x.err = req_addr > 4 || (req_we && req_addr == 3);   // TI-806
      bad += x.err;
      rsp.push_back({t + 2, x});   // data filled when the read applies
    } else {
      m->csr_req = rng() & ((uint64_t(1) << 49) - 1);
    }
    req_next = false;
    if (issue) {
      busy = 4;
      req_next = true;
      const unsigned op = pick(100);
      req_we = op >= 70;
      req_addr = op < 70 ? pick(6) : op < 72 ? 0 : op < 74 ? 1 : op < 86 ? 2 :
                 op < 89 ? (pick(2) ? 3 : 5) : 4;
      req_data = uint32_t(rng());
      if (req_we && req_addr == 4) {
        req_data = (pick(4) == 0 ? 0 : pick(300)) | uint32_t(pick(3) == 0) << 16 |
                   uint32_t(pick(2)) << 17 | pick(16) << 20;
      }
    }
    --busy;
    m->eval();
    // -- a read lands in cycle t: it sees the registers as they stand now --
    for (const Pend &p : pend)
      if (p.at == t && p.kind == 2)
        for (auto &r : rsp)
          if (r.first == t + 1) r.second.data = md.read(p.w), r.second.read = true;
    // -- compare -------------------------------------------------------------
    Exp want;
    for (auto &r : rsp)
      if (r.first == t) want = r.second;
    const bool done = m->csr_rsp & 1;   // {err, read data, done}: done in bit 0 (AR 437, TI-806)
    const uint32_t data = uint32_t(m->csr_rsp >> 1);
    const bool err = m->csr_rsp >> 33 & 1;
    if (done != want.done || (done && want.read && data != want.data) ||
        (done && err != want.err) || m->csr_credit != want.done ||
        m->ce_alert != alert_exp || m->inj_go != go_exp || bool(m->inj_two) != md.two) {
      if (++diffs <= 4)
        std::printf("cycle %lu: rtl done %d data %08x alert %d go %04x two %d; model done %d "
                    "data %08x alert %d go %04llx two %d\n", t, done, data, m->ce_alert,
                    unsigned(m->inj_go), m->inj_two, want.done, want.data, alert_exp,
                    (unsigned long long)go_exp, md.two);
    }
    // -- the edge --------------------------------------------------------------
    m->clk = 1;
    m->eval();
    m->clk = 0;
    m->eval();
    // The model's registers at the edge: events due at t + 1 and writes
    // due at t + 1 take effect now (a write to a register beats an event
    // in the same edge; an event at a cleared log is taken).
    go_exp = 0;
    const uint32_t ce0 = md.ce, ue0 = md.ue;
    for (Pend &p : pend)
      if (p.at == t + 1 && p.kind == 0) {
        const bool was = md.ovf;
        md.events(p.e);
        ovf += !was && md.ovf;
      }
    for (Pend &p : pend)
      if (p.at == t + 1 && p.kind == 1) {
        const uint32_t w = p.w, d = p.d;
        if (w == 0) md.ce = 0;
        if (w == 1) md.ue = 0;
        if (w == 2) {
          // Cleared; an event of this same edge is taken into the log.
          md.log_v = false, md.ovf = false;
          for (Pend &q : pend)
            if (q.at == t + 1 && q.kind == 0) {
              unsigned n = 0;
              for (unsigned k = 0; k != N; ++k) n += q.e[k].v;
              const bool o = md.ovf;
              md.ovf = false;
              Model tmp = md;
              tmp.log_v = false;
              tmp.events(q.e);
              md.log_v = tmp.log_v, md.log_ue = tmp.log_ue, md.log_hit = tmp.log_hit;
              md.log_arr = tmp.log_arr, md.log_row = tmp.log_row, md.log_syn = tmp.log_syn;
              md.ovf = n > 1;
              (void)o;
            }
        }
        if (w == 4) {
          md.thr = d & 0xffff, md.two = d >> 17 & 1, md.iarr = d >> 20 & 0xf;
          if (d >> 16 & 1) {
            go_exp = uint64_t(1) << md.iarr;
            ++gos;
          }
        }
      }
    sat += (ce0 != CMAX && md.ce == CMAX) + (ue0 != CMAX && md.ue == CMAX);
    // ce_alert follows a cycle after the registers it reads.
    const bool a = md.thr != 0 && md.ce >= md.thr;
    static bool alert_next = false;
    alert_exp = alert_next;
    alert_next = a;
    alerts += a;
    for (size_t i = 0; i != pend.size();)
      if (pend[i].at <= t + 1 && pend[i].kind != 2) pend.erase(pend.begin() + long(i));
      else if (pend[i].kind == 2 && pend[i].at <= t) pend.erase(pend.begin() + long(i));
      else ++i;
    for (size_t i = 0; i != rsp.size();)
      if (rsp[i].first <= t) rsp.erase(rsp.begin() + long(i));
      else ++i;
  }
  m->final();
  const bool reached = reads > 100 && writes > 50 && multi > 100 && sat >= 2 && ovf > 5 &&
                       alerts > 0 && gos > 5 && bad > 10;
  std::printf("%s cycles=%lu reads=%lu writes=%lu multi=%lu saturations=%lu overflows=%lu "
              "alert-cycles=%lu injects=%lu errs=%lu diffs=%lu\n",
              diffs ? "DIFFER" : reached ? "agree" : "UNREACHED", cycles, reads, writes, multi,
              sat, ovf, alerts, gos, bad, diffs);
  return diffs || !reached ? 1 : 0;
}
