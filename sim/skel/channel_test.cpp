//===-- channel_test.cpp - Receiver credit timing, alone ---------*- C++ -*-===//
//
// When a Receiver's credit reaches the wire (channel.h, THE PROTOCOL), on one
// slot driven cycle by cycle as the machine does: begin, the ends, commit.
// One message launched in cycle 0 is valid in cycle 1 and lands in cycle 2,
// where the block pops it. The credit at the receiver's end must be up in
//   CreditAt::Pop      cycle 3 only (a cycle after the pop: unchanged)
//   CreditAt::Landing  cycle 2 only (the landing cycle, as <ch>_v_q)
//   CreditAt::Release  the cycle after release() (MA-5: a memop's entry
//                      frees later than its pop), and never without one
// and at the sender back home, on an abutted slot and on one with repeater
// stages. Its controls, each of which must fail the property it guards:
//   late     under Landing, the block takes the message a cycle after it
//            lands: corLate() counts it
//   swapped  the two modes' expectations exchanged: both runs mismatch
//   kept     under Release, the block never releases: no credit, and
//            unreleased() is 1
//   double   two releases for one pop: overReleased() counts the second
// And a declared credit exemption (schema credit_exempt; AR 436, TI-619): on
// a slot of one credit under Release, a message A spends it, and B, whose
// payload's bits [4 +: 4] are the exempt 3, goes with none left; the
// receiver releases A and takes B as exempt, and the credit is home, one.
// Its controls:
//   wrong    B's payload not exempt (2), sent credit-free: badExempt (i)
//   credited B released as if it held a credit: overCredit at the sender (ii)
//   twice    A released twice, B exempt: the second refused, overReleased (iii)
//   undeclared  a credit-free send on a slot that declares no exemption:
//            nothing launched, badExempt
//   popmode  exempt() under CreditAt::Pop, where the credit is already going
//            back: the receiver's badExempt
// Prints one line; exits 0 when every check and every control holds.
//===----------------------------------------------------------------------===//
#include "channel.h"

#include <cstdio>
#include <string>

using namespace ccv::skel;

namespace {

struct Run {
  std::string credit;   // the cycles the receiver's end shows a credit, "2,..."
  uint64_t late = 0, leaks = 0, received = 0, unrel = 0, over = 0;
  unsigned home = 0;    // the sender's credits at the end
};

Run run(CreditAt mode, unsigned stages, unsigned pop_at, int rel_at = -1,
        unsigned rels = 1) {
  Slot s(8, Bits(), stages);
  Sender tx(s, 1);
  Receiver rx(s, 1);
  rx.creditAt(mode);
  Bits msg(8);
  msg.set(0, 8, 0x5a);
  Run r;
  for (uint64_t t = 0; t != 12; ++t) {
    s.begin();
    rx.cycle(t);
    if (t == pop_at && !rx.empty()) rx.pop();
    if (int(t) == rel_at)
      for (unsigned i = 0; i != rels; ++i) rx.release();
    tx.cycle(t == 0, msg, 0);
    if (s.at(s.stages()).credit)
      r.credit += (r.credit.empty() ? "" : ",") + std::to_string(t);
    s.commit();
  }
  r.late = rx.corLate();
  r.leaks = rx.leaks();
  r.received = rx.received();
  r.home = tx.credits();
  r.unrel = rx.unreleased();
  r.over = rx.overReleased();
  return r;
}

struct ExRun {
  uint64_t sent = 0, exempt_sent = 0, bad_tx = 0, over = 0, bad_rx = 0, over_rel = 0, unrel = 0;
  unsigned home = 0;
};

/// The exemption: A at cycle 0 (spends the slot's one credit), B at cycle 1
/// credit-free with value `bval` in bits [4 +: 4]; both popped as they land;
/// A released at 6 (`rel_a` times), B taken as exempt, or released if
/// `credit_b`. `declare`: the slot declares the exemption. `mode`: the
/// receiver's.
ExRun exRun(unsigned bval, bool credit_b, unsigned rel_a, bool declare = true,
            CreditAt mode = CreditAt::Release) {
  Slot s(8);
  Sender tx(s, 1);
  Receiver rx(s, 1);
  if (declare) tx.exemptWhen(4, 4, 3);
  rx.creditAt(mode);
  Bits a(8), b(8);
  a.set(0, 8, 0x21);
  b.set(0, 8, (bval << 4) | 2);
  ExRun r;
  unsigned taken = 0;
  for (uint64_t t = 0; t != 16; ++t) {
    s.begin();
    rx.cycle(t);
    while (!rx.empty()) {
      rx.pop();
      if (taken++ == 1) {   // B
        if (credit_b) rx.release();
        else rx.exempt();
      }
    }
    if (t == 6)
      for (unsigned i = 0; i != rel_a; ++i) rx.release();
    if (t == 0) tx.cycle(true, a, 1);
    else if (t == 1) tx.cycle(true, b, 2, /*exempt=*/true);
    else tx.cycle(false, a, 0);
    s.commit();
  }
  r.sent = tx.sent();
  r.exempt_sent = tx.exemptSent();
  r.bad_tx = tx.badExempt();
  r.over = tx.overCredit();
  r.bad_rx = rx.badExempt();
  r.over_rel = rx.overReleased();
  r.unrel = rx.unreleased();
  r.home = tx.credits();
  return r;
}

} // namespace

int main() {
  int bad = 0;
  auto expect = [&](bool c, const char *what) {
    if (!c) {
      std::printf("channel_test: FAIL %s\n", what);
      ++bad;
    }
  };
  for (unsigned st : {0u, 2u}) {
    // The payload lands stages cycles later on a repeated slot.
    const unsigned land = 2 + st;
    const Run p = run(CreditAt::Pop, st, land);
    const Run l = run(CreditAt::Landing, st, land);
    expect(p.credit == std::to_string(land + 1), "Pop: credit a cycle after the pop");
    expect(l.credit == std::to_string(land), "Landing: credit in the landing cycle");
    expect(p.received == 1 && l.received == 1, "one message received");
    expect(p.home == 1 && l.home == 1, "the credit back home");
    expect(!p.leaks && !l.leaks && !p.late && !l.late, "no leak, nothing late");
    // Control late: a block that takes it a cycle after it lands.
    const Run k = run(CreditAt::Landing, st, land + 1);
    expect(k.late == 1, "control late: a late take under Landing counted");
    // Control swapped: each mode held to the other's cycle must mismatch.
    expect(p.credit != std::to_string(land) && l.credit != std::to_string(land + 1),
           "control swapped: the modes distinguishable");
    // Release: the entry frees three cycles after the pop.
    const int rel = int(land) + 3;
    const Run e = run(CreditAt::Release, st, land, rel);
    expect(e.credit == std::to_string(rel + 1), "Release: credit a cycle after release()");
    expect(e.home == 1 && !e.leaks && !e.unrel && !e.over, "Release: credit home, none owed");
    // Control kept: never released, never returned.
    const Run n = run(CreditAt::Release, st, land);
    expect(n.credit.empty() && n.home == 0 && n.unrel == 1, "control kept: no release, no credit");
    // Control double: a second release for the same pop is refused, counted.
    const Run d = run(CreditAt::Release, st, land, rel, 2);
    expect(d.over == 1 && d.credit == std::to_string(rel + 1), "control double: over-release counted");
  }
  {
    const ExRun e = exRun(3, false, 1);
    expect(e.sent == 2 && e.exempt_sent == 1, "exempt: B sent with no credit left");
    expect(e.home == 1 && !e.over && !e.bad_tx && !e.bad_rx && !e.over_rel && !e.unrel,
           "exempt: one credit home, none owed, nothing counted");
    const ExRun w = exRun(2, false, 1);
    expect(w.bad_tx == 1, "control wrong: a credit-free send of a payload not exempt counted");
    const ExRun c = exRun(3, true, 1);
    expect(c.over == 1 && c.home == 2, "control credited: a credit for an exempt message counted");
    const ExRun t = exRun(3, false, 2);
    expect(t.over_rel == 1 && !t.over, "control twice: A's second release refused, counted");
    const ExRun u = exRun(3, false, 1, /*declare=*/false);
    expect(u.sent == 1 && u.bad_tx == 1, "control undeclared: no credit-free launch, counted");
    const ExRun p = exRun(3, false, 0, true, CreditAt::Pop);
    expect(p.bad_rx == 1, "control popmode: exempt() under Pop counted");
  }
  if (!bad)
    std::printf("channel_test: Pop credits at landing+1, Landing at landing "
                "and Release a cycle after release() (0 and 2 stages); controls late, "
                "swapped, kept, double caught; a credit-exempt send home with none owed, "
                "controls wrong, credited, twice, undeclared, popmode caught\n");
  return bad ? 1 : 0;
}
