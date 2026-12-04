// tools/check-skel.sh: the common credit ends (rtl/common/ccv_common_cr_*,
// Verilated through test/vl/vl_cr_top.sv) against sim/skel/channel.h's
// Sender and Receiver, cycle for cycle, on random traffic: random wants,
// stalls, pops and releases (up to two a cycle).
//
//   slot A: a Sender of depth D and a Receiver returning credits on
//           release (CreditAt::Release). cr_src's go in the REG form, at
//           FLOPPED 1 (s1) and 0 (s0, a no_flop end as rcu_pca_mig's), equals
//           the Sender's launch, its count the Sender's credits, s0's valid
//           flop the wire's valid; cr_dst PULSE 0's credit, from logic (d1)
//           the credit the Receiver drives for next cycle, and from its flop
//           (d0) the credit on the wire.
//   slot B: a Receiver crediting on landing (CreditAt::Landing): cr_dst
//           PULSE 1's flop of valid (p0) is the credit on the wire.
// Controls, each of which must be caught (VL_CONTROL=...):
//   comb     the COMB form compared in REG's place (it spends a credit the
//            cycle it arrives, a cycle before the Sender)
//   late     the REG_LATE form compared in REG's place
//   lost     one release withheld from the RTL: a credit lost
//   phantom  one credit pulse into the RTL that the Sender never saw
//   dbl      d0's credit read a cycle later: its flop doubled
//   rawlead  s1's lead expected as lead_d whatever go (not zero with valid
//            clear, AR 434 (2))
#include "Vvl_cr_top.h"
#include "channel.h"
#include "verilated.h"

#include <cstdio>
#include <cstdlib>
#include <memory>
#include <random>
#include <string>

using namespace ccv::skel;

int main(int argc, char **argv) {
  const unsigned long n = argc > 1 ? std::strtoul(argv[1], nullptr, 10) : 10000;
  std::string control;
  if (const char *c = std::getenv("VL_CONTROL")) control = c;
  const unsigned D = 4;
  auto ctx = std::make_unique<VerilatedContext>();
  ctx->commandArgs(argc, argv);
  const bool other_form = control == "comb" || control == "late";
  if (other_form) ctx->assertOn(false);
  auto m = std::make_unique<Vvl_cr_top>(ctx.get());
  std::mt19937_64 rng(0xc4ed17);
  auto pct = [&](unsigned p) { return rng() % 100 < p; };

  Slot a(8), b(8);
  Sender txa(a, D), txb(b, D);
  Receiver rxa(a, D), rxb(b, D);
  rxa.creditAt(CreditAt::Release);
  rxb.creditAt(CreditAt::Landing);

  auto tick = [&] {
    m->clk = 1; m->eval();
    m->clk = 0; m->eval();
  };
  // Reset: the parent's flopped reset, two edges.
  m->rst_n = 0; m->want = 0; m->stall = 0; m->credit = 0; m->rel_n = 0; m->pv = 0;
  m->ctl_cr = other_form;
  tick(); tick();
  m->rst_n = 1;

  unsigned long bad = 0, sent = 0, rels = 0, lands = 0;
  uint64_t unrel = 0;          // popped from A, not yet released
  bool prev_d0 = false, lost_done = false, phantom_done = false;
  // Traffic in phases, so the buffer fills (stalls and slow drains) and
  // drains (full rate) in turn.
  for (unsigned long t = 0; t != n; ++t) {
    const unsigned phase = (t / 500) % 3;   // 0 full rate, 1 slow drain, 2 mixed
    a.begin(); b.begin();
    rxa.cycle(t); rxb.cycle(t);
    // A's receiver: pop when it may, release some of what it holds.
    if (!rxa.empty() && pct(phase == 1 ? 25 : phase == 0 ? 100 : 60)) { rxa.pop(); ++unrel; }
    unsigned k = 0;
    if (unrel && pct(phase == 1 ? 30 : 70)) k = 1 + (unrel > 1 && pct(30));
    rxa.stall(phase == 2 && pct(10));
    // B's receiver credits on landing: it takes every message as it lands.
    while (!rxb.empty()) { rxb.pop(); ++lands; }

    const bool want = phase == 0 ? true : pct(60);
    const bool credit = a.src().cur.credit, stall = a.src().cur.stall;
    unsigned rel_rtl = k;
    if (control == "lost" && k && t > 1000 && !lost_done) { rel_rtl = k - 1; lost_done = true; }
    bool cr_rtl = credit;
    if (control == "phantom" && !credit && t > 1000 && !phantom_done) { cr_rtl = true; phantom_done = true; }
    m->want = want; m->stall = stall; m->credit = cr_rtl; m->rel_n = rel_rtl;
    m->pv = b.dst().cur.valid;
    const unsigned lead = unsigned(rng() & 0xf);
    m->lead = lead;
    m->eval();

    const unsigned credits = txa.credits();
    const bool go = txa.cycle(want, Bits(8));
    sent += go;
    for (unsigned i = 0; i != k; ++i) { rxa.release(); --unrel; ++rels; }
    txb.cycle(pct(70), Bits(8));

    const bool go1 = control == "comb" ? m->go_c1 : control == "late" ? m->go_l1 : m->go_s1;
    const bool d0 = control == "dbl" ? prev_d0 : m->cr_d0;
    struct { const char *what; bool rtl, model; } cmp[] = {
      {"go (FLOPPED 1)", go1, go},
      {"go (FLOPPED 0)", m->go_s0, go},
      {"count (FLOPPED 1)", m->cnt_s1 == credits, true},
      {"count (FLOPPED 0)", m->cnt_s0 == credits, true},
      {"valid flop (FLOPPED 0)", m->valid_s0, a.src().cur.valid},
      {"credit from logic (d1)", m->cr_d1, a.dst().nxt.credit},
      {"credit flop (d0)", d0, a.dst().cur.credit},
      {"pulse credit (p0)", m->cr_p0, b.dst().cur.credit},
      {"lead with valid (FLOPPED 1)", unsigned(m->lead_s1) == (control == "rawlead" || go ? lead : 0u),
       true},
    };
    for (auto &c : cmp)
      if (c.rtl != c.model && bad++ < 3)
        std::printf("cycle %lu: %s rtl %d, channel.h %d\n", t, c.what, c.rtl, c.model);
    prev_d0 = m->cr_d0;
    tick();
    a.commit(); b.commit();
  }
  if (rxa.overflows() || rxb.overflows() || rxa.overReleased() || rxb.corLate()) {
    std::printf("the model's own checks: overflows %lu/%lu, over-released %lu, late %lu\n",
                (unsigned long)rxa.overflows(), (unsigned long)rxb.overflows(),
                (unsigned long)rxa.overReleased(), (unsigned long)rxb.corLate());
    ++bad;
  }
  if (bad) {
    std::printf("disagree %lu\n", bad);
    return 1;
  }
  std::printf("agree %lu cycles, %lu sent, %lu released, %lu landed\n", n, sent, rels, lands);
  return 0;
}
