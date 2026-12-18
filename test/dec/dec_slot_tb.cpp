//===-- dec_slot_tb.cpp - dec_slot against the DEC model's decode ----------===//
//
// Drives rtl/dec/dec_slot.sv (through test/dec/dec_slot_tbtop.sv) and holds
// it, every cycle, to a value model of D13 step 1 (DEC tab, D13 items 4, 6
// and 9; dec_core.cpp's timing):
//   - every held instruction's uops, the RTL's entry read through
//     dec_pkg::dec_uop_of, equal the model's decode (dec_block.cpp's
//     decode(): faultUops, decodeWord, buildUops), field for field, at
//     every head position, so X's entry and E's siblings are held together;
//   - the queue's count and order: an arrival lands at t (its valid at
//     t-1), is in X1 at t+1 and written at t+2's end (D13 (12)), and leaves when the bench's pop (the
//     selection's stand-in) frees it a cycle after it is given;
//   - the kill: the clear at kill_valid + 2 takes the queue and the
//     receiver's and X1's killed instructions; the held mask drops the warp's
//     arrivals from the clear through kill_valid + 3 + lat(fet_dec);
//   - each channel slot's credit, cycle by cycle: ccv_common_cr_dst's
//     owed form, one a cycle, a flop of what was released.
// The words: kOpEnc rows with random fields, rows at the wrong length,
// random words and fetch faults, each zero past FET's length (as FET sends
// them; dec_slot_instr_len).
//
// Usage: tb [--seed N] [--cycles N] [--control <name>]
//        tb --cg <idle|medium|high> <vcd>   one clock-gating scenario
// Controls, each of which must fail (test/dec/run-rtl.sh): held (the model
// keeps a held warp's arrival), killq (the clear spares the queue), crack
// (every instruction one uop), sext (the model reads signed immediates
// unsigned, decodeWord's dec-no-sext), credit (credits a cycle late),
// upper (FET's bytes past the length random: dec_slot_instr_len fires),
// lead (warp_id with the payload, not with the valid: FA-35 (1)).
//===----------------------------------------------------------------------===//
#include "Vdec_slot_tbtop.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include "dec_decode.h"

#include <cstdarg>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <memory>
#include <random>
#include <string>
#include <vector>

using namespace ccv;
using namespace ccv::skel;

namespace {

constexpr unsigned kD = ccv::kCreditDepth;
constexpr unsigned kLat = ccv::kLatHop;
constexpr unsigned kNH = 6;
constexpr unsigned kSlot = 1;              // the tier-1 slot this instance serves

std::string g_ctl;
bool g_cg = false;   // a clock-gating scenario
unsigned g_fail = 0;
void fail(const char *fmt, ...) __attribute__((format(printf, 1, 2)));
void fail(const char *fmt, ...) {
  if (++g_fail > 20) return;
  va_list ap;
  va_start(ap, fmt);
  std::fprintf(stdout, "dec_slot_tb: FAIL ");
  std::vfprintf(stdout, fmt, ap);
  std::fprintf(stdout, "\n");
  va_end(ap);
}

// Verilator's wide ports, bit by bit.
template <typename W> void toWide(const Bits &b, W &w) {
  for (unsigned i = 0; i < b.size(); ++i) {
    uint32_t &x = w[i / 32];
    x = (x & ~(1u << (i % 32))) | (uint32_t(b.get(i, 1)) << (i % 32));
  }
}
template <typename W> Bits fromWide(const W &w, unsigned lsb, unsigned n) {
  Bits b(n);
  for (unsigned i = 0; i < n; ++i) b.set(i, 1, (w[(lsb + i) / 32] >> ((lsb + i) % 32)) & 1u);
  return b;
}

/// An instruction the model expects in the queue.
struct Exp {
  std::vector<Bits> uops;
  unsigned ch = 0, warp = 0;
  uint64_t instr = 0;
  unsigned len = 0;
  bool ff = false;
};

/// The model's decode of FET's message (dec_block.cpp, decode()), without
/// the host's wrong-path wrapper (D12 (18): the host's, not DEC's).
std::vector<Bits> modelUops(const Bits &f) {
  const Ch &c = ch();
  auto fault = [&](unsigned cause, unsigned n) {
    Bits u = msgOf(c.dec_ooe);
    put(u, c.dec_ooe, "warp_id", get(f, c.fet_dec, "warp_id"));
    put(u, c.dec_ooe, "fetch_epoch", get(f, c.fet_dec, "fetch_epoch"));
    put(u, c.dec_ooe, "pc", get(f, c.fet_dec, "pc"));
    put(u, c.dec_ooe, "group_mask", get(f, c.fet_dec, "group_mask"));
    put(u, c.dec_ooe, "ilen", get(f, c.fet_dec, "length"));
    put(u, c.dec_ooe, "cause", cause);
    if (cause == kFaultFetch) put(u, c.dec_ooe, "imm", get(f, c.fet_dec, "instr") & 0xffffu);
    return std::vector<Bits>(n ? n : 1, u);
  };
  if (get(f, c.fet_dec, "fetch_fault")) return fault(kFaultFetch, 1);
  const unsigned len = 2 * (unsigned(get(f, c.fet_dec, "length")) + 1);
  const decw::Decoded d =
      decw::decodeWord(get(f, c.fet_dec, "instr"), len, g_ctl == "sext" ? "dec-no-sext" : "");
  if (!d.op) return fault(kFaultIllegal, d.slots);
  decw::Built b = decw::buildUops(d, f, c);
  std::vector<Bits> u;
  for (const decw::Uop &x : b.uops) u.push_back(x.bits);
  if (g_ctl == "crack" && u.size() > 1) u.resize(1);
  return u;
}

struct Bench {
  std::unique_ptr<VerilatedContext> ctx{new VerilatedContext};
  std::unique_ptr<Vdec_slot_tbtop> m{new Vdec_slot_tbtop(ctx.get())};
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0;
  std::mt19937_64 rng;
  const Ch &c = ch();

  // The model.
  std::deque<Exp> q;                       // the queue, as visible this cycle
  std::vector<Exp> rx;                     // the receiver flop, as visible this cycle
  std::vector<Exp> x1;                     // X1's register (D13 (12)), as visible this cycle
  std::vector<std::pair<unsigned, Exp>> land;  // landing this cycle (payload on the wire)
  Bits last[2];                            // the payloads last driven (clock gating's hold)
  unsigned pop_q = 0;                      // the pop flop, as visible this cycle
  unsigned pop_next = 0;                   // pop_i, given next cycle
  uint32_t hm = 0;                         // the held mask, as visible this cycle
  int64_t clear_at = -1, ack_at = -1, mask_at = -1;
  uint32_t km = 0;                         // the kill mask, from its cycle
  unsigned owed[2] = {0, 0}, cred_now[2] = {0, 0}, cred_late[2] = {0, 0};
  unsigned out[2] = {0, 0};                // credits FET holds out
  unsigned warp = 3;
  uint64_t landed = 0, dropped = 0, killed = 0, freed = 0, uops_checked = 0, credits = 0;
  uint64_t illegal = 0, cracks = 0;

  explicit Bench(uint64_t seed) : rng(seed) { last[0] = last[1] = msgOf(c.fet_dec); }

  uint64_t r(uint64_t n) { return rng() % n; }

  Bits word() {
    Bits f = msgOf(c.fet_dec);
    put(f, c.fet_dec, "warp_id", warp);
    put(f, c.fet_dec, "tier1_id", kSlot);
    put(f, c.fet_dec, "pc", rng() & 0xfffffffffffeull);
    put(f, c.fet_dec, "group_mask", uint32_t(rng()));
    put(f, c.fet_dec, "fetch_epoch", r(4));
    put(f, c.fet_dec, "checkpoint_id", rng());
    put(f, c.fet_dec, "pred_taken", r(2));
    put(f, c.fet_dec, "final_exit", r(8) == 0);
    put(f, c.fet_dec, "all_waiting", r(8) == 0);
    const unsigned pick = unsigned(r(100));
    uint64_t w = rng() & 0xffffffffffffull;
    unsigned len = 2 * (1 + unsigned(r(3)));
    if (pick < 88) {
      const OpEnc &e = kOpEnc[r(sizeof kOpEnc / sizeof kOpEnc[0])];
      const uint64_t own = e.bytes >= 8 ? ~0ull : (1ull << (8 * e.bytes)) - 1;
      w = (e.value & e.mask) | (w & ~(e.mask & own));
      len = pick < 80 ? e.bytes : 2 * (1 + unsigned(r(3)));
    }
    // FET sends the instruction's own bytes, zero past its length (the
    // host's fetch and fetchWrong; dec_slot asserts it).
    if (len < 8 && g_ctl != "upper") w &= (1ull << (8 * len)) - 1;
    put(f, c.fet_dec, "instr", w);
    put(f, c.fet_dec, "length", len / 2 - 1);
    put(f, c.fet_dec, "fetch_fault", pick >= 96);
    return f;
  }

  void tick() {
    m->dec_core_clk = 0;
    m->eval();
    if (vcd) vcd->dump(2 * t);
    m->dec_core_clk = 1;
    m->eval();
    if (vcd) vcd->dump(2 * t + 1);
    ++t;
  }

  void reset() {
    m->rst_n = 0;
    m->fv = 0;
    m->pop_i = 0;
    m->kill_valid = 0;
    for (int i = 0; i < 6; ++i) tick();
    m->rst_n = 1;
    for (int i = 0; i < 2; ++i) tick();
  }

  bool held(unsigned w) const {
    if (g_ctl == "held") return false;
    const uint32_t h = int64_t(t) == clear_at ? km : hm;
    return (h >> w) & 1u;
  }

  /// One cycle. rate: the chance (in 100) of an arrival on each channel
  /// slot and of a pop; kill: of a kill. quiet: no arrivals and no kills.
  void cycle(unsigned rate, unsigned kill, bool quiet) {
    // ---- this cycle's inputs ------------------------------------------
    // The payloads of last cycle's valids are on the wire now; a slot with
    // none carries noise (read only under its lead).
    // (A clock-gating scenario holds the last payload instead, so its
    // inputs move only with its work.)
    // warp_id leads (FA-35 (1)): it goes with the valid, a cycle ahead of
    // the rest, and is zero on a slot with no valid; set below, once next
    // cycle's arrivals are known.
    Bits fs[2];
    bool drive[2] = {false, false};
    for (unsigned j = 0; j < 2; ++j) {
      bool any = false;
      Bits f = word();
      if (g_ctl == "lead") put(f, c.fet_dec, "warp_id", r(32));
      for (auto &l : land)
        if (l.first == j) { f = l.second.uops[0]; any = true; }  // the message, until it lands
      fs[j] = g_cg && !any ? last[j] : f;
      drive[j] = any || !g_cg;
    }
    // kill_valid, and its mask the cycle after.
    m->kill_valid = 0;
    if (!g_cg) m->kill_warp_mask = uint32_t(rng());
    if (int64_t(t) == mask_at) m->kill_warp_mask = km;
    if (!quiet && r(100) < kill && clear_at < int64_t(t) && mask_at < int64_t(t)) {
      m->kill_valid = 1;
      km = r(2) ? (1u << warp) | uint32_t(rng() & rng()) : uint32_t(rng() & rng()) & ~(1u << warp);
      mask_at = int64_t(t) + 1;
      clear_at = int64_t(t) + 2;
    }
    // A new warp only into an empty slot (D10).
    if (q.empty() && x1.empty() && rx.empty() && land.empty() && out[0] == 0 && out[1] == 0 && r(4) == 0)
      warp = unsigned(r(32));
    // Next cycle's arrivals: their valids now, within each slot's credits.
    std::vector<std::pair<unsigned, Exp>> next;
    m->fv = 0;
    for (unsigned j = 0; j < 2 && !quiet; ++j)
      if (out[j] < kD && r(100) < rate) {
        Exp e;
        e.ch = j;
        e.warp = warp;
        e.uops.push_back(word());
        m->fv |= 1u << j;
        ++out[j];
        next.push_back({j, e});
      }
    for (unsigned j = 0; j < 2; ++j) {
      unsigned lw = 0;
      bool lead = false;
      for (auto &n : next)
        if (n.first == j) { lw = n.second.warp; lead = true; }
      // The control: the warp with the payload, as before FA-35.
      if (g_ctl == "lead") {
        if (!drive[j]) continue;
      } else {
        put(fs[j], c.fet_dec, "warp_id", lw);
        if (lead) drive[j] = true;
      }
      if (!drive[j]) continue;
      last[j] = fs[j];
      if (j == 0) toWide(fs[j], m->fp0); else toWide(fs[j], m->fp1);
    }
    m->pop_i = pop_next;

    // ---- what the RTL shows this cycle: the state before its edge -----
    m->dec_core_clk = 0;
    m->eval();
    check();
    for (unsigned j = 0; j < 2; ++j) {
      const bool got = (m->fcr >> j) & 1u;
      const bool want = g_ctl == "credit" ? cred_late[j] : cred_now[j];
      if (got != want)
        fail("t=%llu: channel slot %u's credit is %u, the model's %u", (unsigned long long)t, j,
             got, want);
      if (got) {
        if (out[j] == 0) fail("t=%llu: a credit on slot %u with none out", (unsigned long long)t, j);
        else --out[j];
        ++credits;
      }
    }

    // ---- the model's cycle (dec_core.cpp's order) ----------------------
    const bool clr = int64_t(t) == clear_at;
    const bool clrq = clr && !q.empty() && ((km >> q.front().warp) & 1u) && g_ctl != "killq";
    unsigned rel[2] = {0, 0};
    // E's frees (the pop flop), or the clear's all.
    const unsigned nfree = clrq ? unsigned(q.size()) : pop_q;
    for (unsigned i = 0; i < nfree; ++i) {
      ++rel[q.front().ch];
      (clrq ? killed : freed) += 1;
      q.pop_front();
    }
    // X2: X1's instructions into the queue, unless the clear takes them.
    for (Exp &e : x1) {
      if (clr && ((km >> e.warp) & 1u)) { ++rel[e.ch]; ++killed; continue; }
      e.instr = get(e.uops[0], c.fet_dec, "instr");
      e.len = unsigned(get(e.uops[0], c.fet_dec, "length"));
      e.ff = get(e.uops[0], c.fet_dec, "fetch_fault");
      e.uops = modelUops(e.uops[0]);
      if (e.uops[0].get(field(c.dec_ooe, "cause").lsb, 4) == kFaultIllegal) ++illegal;
      if (e.uops.size() > 1) ++cracks;
      q.push_back(e);
    }
    x1.clear();
    // X1: the receiver's instructions, unless the clear takes them; X1
    // holds each one's credit until the queue frees it.
    for (Exp &e : rx) {
      if (clr && ((km >> e.warp) & 1u)) { ++rel[e.ch]; ++killed; continue; }
      x1.push_back(e);
    }
    rx.clear();
    // R: the landing payloads, or dropped under the held mask.
    for (auto &l : land) {
      ++landed;
      if (held(l.second.warp)) { ++rel[l.first]; ++dropped; continue; }
      rx.push_back(l.second);
    }
    land = next;
    // The credits: each slot's owed form (ccv_common_cr_dst, FLOPPED 0).
    for (unsigned j = 0; j < 2; ++j) {
      const unsigned total = owed[j] + rel[j];
      cred_late[j] = cred_now[j];
      cred_now[j] = total != 0;
      owed[j] = total ? total - 1 : 0;
    }
    // The held mask: the clear's mask, gone after the ack, lat(fet_dec) + 1
    // cycles past the clear (the held mask's last cycle).
    if (clr) { hm = km; ack_at = int64_t(t) + 1 + kLat; }
    else if (int64_t(t) == ack_at) hm = 0;
    // The pop the bench gives next cycle, which frees the cycle after: at
    // most what the queue holds then, q less next cycle's frees at least.
    pop_q = pop_next;
    pop_next = 0;
    // A clear next cycle may empty it: no pop then.
    if (r(100) < rate && clear_at != int64_t(t) + 1)
      pop_next = unsigned(r(std::min<size_t>(q.size() - pop_q, 6) + 1));

    // ---- the edge --------------------------------------------------------
    tick();
  }

  void check() {
    if (m->hcnt != q.size())
      fail("t=%llu: the queue holds %u, the model %zu", (unsigned long long)t, unsigned(m->hcnt),
           q.size());
    if (bool(m->ne) != !q.empty())
      fail("t=%llu: nonempty is %u with %zu held", (unsigned long long)t, unsigned(m->ne), q.size());
    const unsigned uw = kChans[c.dec_ooe].bits;
    for (unsigned i = 0; i < kNH && i < q.size(); ++i) {
      m->hsel = i;
      m->eval();
      const Exp &e = q[i];
      if (m->hn != e.uops.size()) {
        fail("t=%llu: head %u (word %012llx, length %u%s) holds %u uops (kind %u), the "
             "model's decode %zu (cause %u)",
             (unsigned long long)t, i, (unsigned long long)e.instr, e.len,
             e.ff ? ", fetch fault" : "", unsigned(m->hn), unsigned(m->hkind), e.uops.size(),
             unsigned(get(e.uops[0], c.dec_ooe, "cause")));
        continue;
      }
      for (unsigned k = 0; k < e.uops.size(); ++k) {
        const Bits u = fromWide(m->huop, k * uw, uw);
        ++uops_checked;
        if (u.words() == e.uops[k].words()) continue;
        std::string diff;
        const ChanDesc &cd = kChans[c.dec_ooe];
        for (unsigned fi = 0; fi < cd.nfields; ++fi) {
          const FieldDesc &fd = cd.fields[fi];
          const unsigned w = fd.width < 64 ? fd.width : 64;
          const uint64_t a = u.get(fd.lsb, w), b = e.uops[k].get(fd.lsb, w);
          if (a != b) {
            char s[128];
            std::snprintf(s, sizeof s, " %s=%llx(model %llx)", fd.name, (unsigned long long)a,
                          (unsigned long long)b);
            diff += s;
          }
        }
        fail("t=%llu: head %u uop %u of %zu differs:%s", (unsigned long long)t, i, k,
             e.uops.size(), diff.c_str());
      }
    }
  }
};

}  // namespace

int main(int argc, char **argv) {
  uint64_t seed = 1, cycles = 200000;
  std::string cg, vcdf;
  for (int i = 1; i < argc; ++i) {
    std::string a = argv[i];
    if (a == "--seed" && i + 1 < argc) seed = std::strtoull(argv[++i], nullptr, 0);
    else if (a == "--cycles" && i + 1 < argc) cycles = std::strtoull(argv[++i], nullptr, 0);
    else if (a == "--control" && i + 1 < argc) g_ctl = argv[++i];
    else if (a == "--cg" && i + 2 < argc) { cg = argv[++i]; vcdf = argv[++i]; }
    else { std::fprintf(stderr, "dec_slot_tb: unknown argument %s\n", a.c_str()); return 2; }
  }
  Bench b(seed);
  b.ctx->commandArgs(argc, argv);
  if (!cg.empty()) {
    g_cg = true;
    b.ctx->traceEverOn(true);
    b.vcd.reset(new VerilatedVcdC);
    b.m->trace(b.vcd.get(), 99);
    b.vcd->open(vcdf.c_str());
  }
  b.reset();
  if (!cg.empty()) {
    // idle: no work; medium: about a third of the cycles; high: every cycle.
    const unsigned rate = cg == "idle" ? 0 : cg == "medium" ? 33 : 100;
    for (unsigned i = 0; i < 4000; ++i) b.cycle(rate, cg == "idle" ? 0 : 1, cg == "idle");
  } else {
    // Phases: light, full rate, and kills often.
    for (uint64_t i = 0; i < cycles; ++i) {
      const unsigned ph = unsigned((i / 2000) % 3);
      b.cycle(ph == 0 ? 30 : 95, ph == 2 ? 8 : 1, false);
    }
    // Drain: every credit comes home.
    for (unsigned i = 0; i < 200 && !(b.q.empty() && b.x1.empty() && b.rx.empty() && b.land.empty()); ++i)
      b.cycle(100, 0, true);
    for (unsigned i = 0; i < 20; ++i) b.cycle(0, 0, true);
    if (b.out[0] || b.out[1])
      fail("after the drain FET still holds %u and %u credits out", b.out[0], b.out[1]);
  }
  if (b.vcd) b.vcd->close();
  b.m->final();
  std::printf("dec_slot_tb: %llu cycles, %llu landed, %llu dropped held, %llu killed, %llu freed, "
              "%llu illegal, %llu cracks, %llu uops checked, %llu credits%s\n",
              (unsigned long long)b.t, (unsigned long long)b.landed,
              (unsigned long long)b.dropped, (unsigned long long)b.killed,
              (unsigned long long)b.freed, (unsigned long long)b.illegal,
              (unsigned long long)b.cracks, (unsigned long long)b.uops_checked,
              (unsigned long long)b.credits, g_ctl.empty() ? "" : (" (control " + g_ctl + ")").c_str());
  if (g_fail) {
    std::printf("dec_slot_tb: FAIL (%u)\n", g_fail);
    return 1;
  }
  if (cg.empty() && (b.dropped == 0 || b.killed == 0 || b.illegal == 0 || b.cracks == 0)) {
    std::printf("dec_slot_tb: FAIL coverage: a bin is empty\n");
    return 1;
  }
  std::printf("dec_slot_tb: PASS\n");
  return 0;
}
