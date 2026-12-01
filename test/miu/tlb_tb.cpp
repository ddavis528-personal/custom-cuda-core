//===-- tlb_tb.cpp - miu_tlb bench: the L0s at A2 and the 32-entry TLB at A3 -===//
//
// MA rev 199 (re:MI-31), rev 206: each lookup slot's 6-entry L0, refilled from one
// 32-entry TLB at A3 through one port, round robin over the slots. The
// bench drives what miu_lead and miu_a2 would: each slot's request valid
// (the lead, rv_cm06h), and a cycle on the slot's leader VPN and its L0
// miss (vpn_cm07h, ms_cm07h); and the walker's fill (fv_cm05h, its VPN,
// PPN and perms a cycle on). A value model mirrors the module's flops cycle
// by cycle: the TLB's entries in fill order, each slot's pending refill
// (replaced by the slot's next lead), the grant, the compare a cycle on
// (an OR of every matching entry), and each slot's L0 written in turn.
// Every cycle it checks all 24 L0 entries (valid, VPN, PPN, fold, perms)
// and A3's miss with its VPN.
// --cg <idle|medium|high> <vcd> runs one clock-gating scenario
// (tools/check-cg.py); the wires change only with their valids. Controls,
// each of which must fail: early (the L0 written a cycle early), norr
// (the grant always to the lowest pending slot) and tight (the refill bound
// one cycle short), and l0dup (the model asks again on a second miss and
// writes the page twice: the bench's no-duplicate check fires on it), and
// wvkeep (an invalidate leaves the last-write copy set, so a re-miss of
// that page after the clear is dropped: OA-484 (3), MA rev 208), and
// ivkeep (the invalidate leaves a request in flight: the pending, granted
// and compared refills survive it; OA-486 (b)). A miss whose request the
// invalidate drops ends in a re-miss: its load took the no-hit path at A2,
// and its next lookup misses the emptied L0 and asks again.
// The passes (MI-52): miu_pass's lead (pl_cm06h) and a cycle on its VPN,
// queued in order and granted as requester NS in the round robin; the
// bench holds miu_pass's PQ credits, one back on each grant (pg_cm09h),
// and checks each pass's result (ph, pp, pf) a cycle after its grant, its
// miss on tm, and that a pass writes no L0 (control pl0: the model's does). The invalidate clears no pass.
// The invalidate (iv_cm06h, Q-60's TLB clear) clears every entry, the
// last-write copy and the refill stages; the generator fires it often while
// a refill is about to be written, then re-misses the slot's last page.
// The refill bound (MI-35, MA rev 204): a slot's miss, taken with its lead
// at cm07h, is granted within NS + 1 cycles (1 uncontended, at most NS more
// behind the round robin over the slots and the pass, MI-52), so its L0
// entry is written NS + 3 cycles after the miss's step at most: from
// miu_a2's compare at cm06h, a usable entry within 5 cycles uncontended
// and NS + 5 = 9 at most (8 before the pass joined the round robin). Every grant is held to
// it (tight: to one cycle less), and the bench must reach it.
//===----------------------------------------------------------------------===//
#include "Vmiu_tlb.h"
#include "verilated.h"
#include "verilated_vcd_c.h"
#include "wayfold.h"
#include "../../sim/generated/ccv_params.h"   // CCV_W_PA_FOLD, the fold width

#include <cstdint>
#include <cstdio>
#include <cstring>
#include <memory>
#include <random>
#include <string>

namespace {

constexpr unsigned kNS = 4, kN0 = 6, kNT = 32, kFW = ccv::prov::kWPaFold, kPQ = 4;

struct Ent { bool v = false; uint32_t vpn = 0, ppn = 0, fold = 0, pm = 0; };

int g_argc;
char **g_argv;

// A packed field may straddle a 32-bit word (fold entry 10 at 3 bits: 30..32).
template <typename W> uint32_t getBits(const W &w, unsigned o, unsigned n) {
  uint32_t v = 0;
  for (unsigned b = 0; b < n; ++b) v |= uint32_t((w[(o + b) / 32] >> ((o + b) % 32)) & 1u) << b;
  return v;
}

struct In {
  unsigned rv = 0, ms = 0;     // per slot
  uint32_t vpn[kNS] = {};
  bool fv = false;             // the fill's valid; its payload a cycle on
  bool iv = false;             // the invalidate
  uint32_t fvpn = 0, fppn = 0, fpm = 0;
  bool pl = false;             // a pass's lead; its VPN a cycle on
  uint32_t pvpn = 0;
};

struct Model {
  bool fvq = false, ivq = false;
  unsigned tp = 0;
  Ent te[kNT];
  unsigned rq = 0, pm = 0, rr = 0;
  uint32_t vq[kNS] = {};
  bool sa = false;
  unsigned sg = 0;
  uint32_t sv = 0;
  bool ra = false, rh = false, tmo = false;
  unsigned rs = 0;
  uint32_t rp = 0, rf = 0, rg = 0, rvv = 0;
  unsigned wp[kNS] = {};
  Ent l0[kNS][kN0];
  unsigned wl = kNS;   // the slot last cycle's L0 write went to, or kNS
  uint32_t wv = 0;
  bool plq = false;    // the pass's lead, flopped
  uint32_t pq[kPQ] = {};
  unsigned pw = 0, pr = 0, pn = 0;
  bool sp = false, pgo = false, pho = false;   // the pass granted; its result
  uint32_t ppo = 0, pfo = 0;
  uint64_t psince = 0;  // when the queue's head became its head
};

struct Bench {
  std::unique_ptr<VerilatedContext> ctx;
  std::unique_ptr<Vmiu_tlb> dut;
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0, cyc = 0;
  unsigned fails = 0, checked = 0;
  unsigned cov_hit = 0, cov_miss = 0, cov_contend = 0, cov_wrap = 0, cov_cancel = 0;
  unsigned wait_max = 0, cov_bound = 0, cov_dup = 0, dups = 0, cov_iv = 0, cov_ivw = 0;
  unsigned cov_phit = 0, cov_pmiss = 0, cov_pwait = 0, cov_pfull = 0, cov_piv = 0;
  Ent l0seen[kNS][kN0];   // the L0 as miu_a2 compared it: the cycle before the miss
  uint64_t since[kNS] = {};   // the step each slot's pending miss was taken
  std::string ctl;
  Model m;

  Bench(const char *vcd_path, std::string c) : ctl(std::move(c)) {
    ctx = std::make_unique<VerilatedContext>();
    ctx->commandArgs(g_argc, g_argv);
    if (vcd_path) ctx->traceEverOn(true);
    dut = std::make_unique<Vmiu_tlb>(ctx.get());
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
  void drive(const In &in) {
    dut->rv_cm06h = in.rv;
    dut->ms_cm07h = in.ms;
    for (unsigned s = 0; s < kNS; ++s) dut->vpn_cm07h[s] = in.vpn[s];
    dut->fv_cm05h = in.fv;
    dut->iv_cm06h = in.iv;
    dut->fvpn_cm06h = in.fvpn;
    dut->fppn_cm06h = in.fppn;
    dut->fpm_cm06h = in.fpm;
    dut->ffold_cm06h = ccv::skel::wayFoldTag(in.fppn, kFW);
    dut->pl_cm06h = in.pl;
    dut->pvpn_cm07h = in.pvpn;
  }
  void reset() {
    dut->rst_n = 0;
    drive(In{});
    for (unsigned i = 0; i < 4; ++i) edge();
    dut->rst_n = 1;
    edge();   // the flopped reset releases a cycle on (RST-1)
    m = Model{};
  }
  // The grant over the slots' pm and the pass (requester kNS) from rr
  // (norr: from 0), or kNS + 1 for none.
  unsigned grant(const Model &o) const {
    const unsigned rq = o.pm | (unsigned(o.pn != 0) << kNS);
    for (unsigned k = 0; k <= kNS; ++k) {
      const unsigned s = ctl == "norr" ? k : (o.rr + k) % (kNS + 1);
      if (rq >> s & 1) return s;
    }
    return kNS + 1;
  }
  // The next state from the old state o and this cycle's inputs.
  Model next(const Model &o, const In &in) {
    Model n = o;
    // The invalidate, flopped: this cycle it clears what follows (wvkeep:
    // not the last-write copy).
    const bool keep = ctl == "wvkeep";
    const bool iv = o.ivq, ivs = iv && ctl != "ivkeep";   // ivs: the stages cleared
    n.ivq = in.iv;
    cov_iv += iv;
    cov_ivw += iv && o.ra && o.rh;
    // The TLB's fill.
    n.fvq = in.fv;
    if (o.fvq) {
      n.te[o.tp] = {true, in.fvpn, in.fppn, ccv::skel::wayFoldTag(in.fppn, kFW), in.fpm};
      n.tp = (o.tp + 1) % kNT;
    }
    // The capture and the pending refills.
    n.rq = in.rv;
    const unsigned g = grant(o);
    const bool pgr = g == kNS;
    if (g <= kNS) {   // the bound: granted within NS + 1 steps of the miss's step
      const unsigned d = unsigned(cyc - (pgr ? o.psince : since[g]));
      const unsigned lim = ctl == "tight" ? kNS : kNS + 1;
      cov_pwait += pgr && d > 1;
      wait_max = d > wait_max ? d : wait_max;
      cov_bound += d == kNS;
      if (d > lim && ++fails <= 20)
        std::fprintf(stderr, "tlb: cycle %llu: slot %u granted %u cycles after its miss, over %u\n",
                     (unsigned long long)cyc, g, d, lim);
    }
    // The pass queue: pushed under the lead's flop, popped at its grant.
    n.plq = in.pl;
    cov_pfull += o.pn == kPQ;
    if (o.plq) { n.pq[o.pw] = in.pvpn; n.pw = (o.pw + 1) % kPQ; }
    if (pgr) n.pr = (o.pr + 1) % kPQ;
    n.pn = o.pn + o.plq - pgr;
    if (n.pn && (!o.pn || pgr)) n.psince = cyc + 1;
    for (unsigned s = 0; s < kNS; ++s) {
      if (o.rq >> s & 1) {
        // The second miss (MI-35, OA-481): a VPN already on its way raises
        // no request (l0dup: the model asks again).
        const uint32_t v = in.vpn[s];
        const bool dup = ctl != "l0dup" && (in.ms >> s & 1) && (!iv || keep) &&
                         (((o.pm >> s & 1) && g == s && o.vq[s] == v) || (o.sa && o.sg == s && o.sv == v) ||
                          (o.ra && o.rh && o.rs == s && o.rvv == v) || (o.wl == s && o.wv == v));
        cov_dup += dup;
        n.vq[s] = in.vpn[s];
        cov_cancel += (o.pm >> s & 1) && g != s && !(in.ms >> s & 1);
        n.pm = (n.pm & ~(1u << s)) | (unsigned((in.ms >> s & 1) && !dup) << s);
        if (in.ms >> s & 1) since[s] = cyc;
      } else if (g == s) {
        n.pm &= ~(1u << s);
      }
    }
    if (g <= kNS) n.rr = (g + 1) % (kNS + 1);
    cov_contend += __builtin_popcount(o.pm) > 1;
    // The grant's flops: the invalidate clears a refill's, never the pass's.
    n.sa = g <= kNS && (pgr || !ivs);
    n.sp = pgr;
    n.pgo = pgr;
    if (g <= kNS) { n.sg = pgr ? kNS : g; n.sv = pgr ? o.pq[o.pr] : o.vq[g]; }
    // The compare, a cycle on: every matching entry ORed.
    bool hit = false;
    uint32_t p = 0, f = 0, pg = 0;
    for (const Ent &e : o.te)
      if (e.v && e.vpn == o.sv) { hit = true; p |= e.ppn; f |= e.fold; pg |= e.pm; }
    n.ra = o.sa && (!ivs || o.sp);
    n.tmo = o.sa && !hit && (!ivs || o.sp);
    if (o.sa) {
      n.rh = hit; n.rs = o.sg; n.rp = p; n.rf = f; n.rg = pg; n.rvv = o.sv;
      cov_hit += hit && !o.sp;
      cov_miss += !hit && !o.sp;
    }
    if (o.sp) {
      n.pho = hit; n.ppo = p; n.pfo = f;
      cov_phit += hit;
      cov_pmiss += !hit;
      cov_piv += iv;
    }
    // Each slot's L0, a cycle on (early: from the compare itself).
    const bool w = !iv && (ctl == "early" ? (o.sa && hit && !o.sp) : (o.ra && o.rh && (o.rs < kNS || ctl == "pl0")));
    const unsigned ws = (ctl == "early" ? o.sg : o.rs) % kNS;
    const Ent we = ctl == "early" ? Ent{true, o.sv, p, f, pg} : Ent{true, o.rvv, o.rp, o.rf, o.rg};
    const bool wr = o.ra && o.rh && o.rs < kNS && (!iv || keep);
    n.wl = wr ? o.rs : kNS;
    if (wr) n.wv = o.rvv;
    if (w) {
      n.l0[ws][o.wp[ws]] = we;
      n.wp[ws] = (o.wp[ws] + 1) % kN0;
      cov_wrap += o.wp[ws] == kN0 - 1;
    }
    if (iv) {
      if (ivs) n.pm = 0;
      for (Ent &e : n.te) e.v = false;
      for (auto &sl : n.l0)
        for (Ent &e : sl) e.v = false;
    }
    return n;
  }
  bool pres = false;   // a pass's result is due this cycle
  void step(const In &in) {
    drive(in);
    // The L0 as miu_a2 compares it this cycle: the module's own outputs.
    for (unsigned s = 0; s < kNS; ++s)
      for (unsigned e = 0; e < kN0; ++e) {
        const unsigned i = s * kN0 + e;
        l0seen[s][e] = Ent{bool(dut->l0v_cm11h >> i & 1), dut->l0vpn_cm11h[i], 0, 0, 0};
      }
    edge();
    m = next(m, in);
    // No slot's L0 holds a page twice: the DUT's, and the model's as the
    // check's own control (l0dup makes the model write duplicates).
    for (unsigned s = 0; s < kNS; ++s)
      for (unsigned a = 0; a < kN0; ++a)
        for (unsigned c = a + 1; c < kN0; ++c) {
          const unsigned ia = s * kN0 + a, ic = s * kN0 + c;
          const bool dd = (dut->l0v_cm11h >> ia & 1) && (dut->l0v_cm11h >> ic & 1) &&
                          dut->l0vpn_cm11h[ia] == dut->l0vpn_cm11h[ic];
          const bool dm = m.l0[s][a].v && m.l0[s][c].v && m.l0[s][a].vpn == m.l0[s][c].vpn;
          if ((dd || dm) && ++dups <= 5 && ++fails <= 20)
            std::fprintf(stderr, "tlb: cycle %llu: slot %u's L0 holds a page twice (%s)\n",
                         (unsigned long long)cyc, s, dd ? "RTL" : "model");
        }
    ++checked;
    bool ok = bool(dut->tm_cm10h) == m.tmo && (!m.tmo || dut->tmv_cm10h == m.rvv);
    // The pass's grant every cycle; its result the cycle after one.
    ok = ok && bool(dut->pg_cm09h) == m.pgo;
    if (pres) {
      ++checked;
      ok = ok && bool(dut->ph_cm10h) == m.pho &&
           (!m.pho || (dut->pp_cm10h == m.ppo && uint32_t(dut->pf_cm10h) == m.pfo));
    }
    pres = m.pgo;
    for (unsigned s = 0; s < kNS; ++s)
      for (unsigned e = 0; e < kN0; ++e) {
        const unsigned i = s * kN0 + e;
        const Ent &w = m.l0[s][e];
        ++checked;
        const bool v = dut->l0v_cm11h >> i & 1;
        ok = ok && v == w.v;
        if (!w.v) continue;
        ok = ok && dut->l0vpn_cm11h[i] == w.vpn && dut->l0ppn_cm11h[i] == w.ppn &&
             getBits(dut->l0fold_cm11h, i * kFW, kFW) == w.fold &&
             uint32_t(dut->l0pm_cm11h >> i & 1) == w.pm;
      }
    if (!ok && ++fails <= 20)
      std::fprintf(stderr, "tlb: cycle %llu: an L0 entry or A3's miss differs\n",
                   (unsigned long long)cyc);
  }
};

struct Gen {
  std::mt19937_64 r;
  explicit Gen(uint64_t seed) : r(seed) {}
  unsigned below(unsigned n) { return unsigned(r() % n); }
  uint32_t page() { return 0x1000u + below(48); }   // 48 pages: the TLB holds 32
};

int run(const std::string &scenario, const char *vcd, const std::string &ctl) {
  Bench b(vcd, ctl);
  Gen g(0x71b0);
  b.reset();
  const bool rnd = scenario.empty();
  const unsigned n = rnd ? 60000 : scenario == "idle" ? 3000 : 4000;
  In prev{}, cur{};
  uint32_t last[kNS] = {};
  unsigned cr = kPQ;   // miu_pass's credits
  for (unsigned i = 0; i < n; ++i) {
    // Rates: valid per slot, miss given a valid, fill.
    unsigned pv = 0, pmiss = 0, pf = 0;
    if (scenario == "medium") { pv = 8; pmiss = 25; pf = 4; }
    else if (scenario == "high") { pv = 30; pmiss = 50; pf = 15; }
    else if (rnd) { const bool busy = (i / 128) % 2; pv = busy ? 60 : 15; pmiss = busy ? 60 : 30; pf = busy ? 25 : 5; }
    In in{};
    // The lead now; the VPN and miss a cycle on, under last cycle's lead.
    for (unsigned s = 0; s < kNS; ++s) {
      if (g.below(100) < pv) in.rv |= 1u << s;
      if (prev.rv >> s & 1) {
        // Often the slot's last miss again (the second miss, MI-35); a miss
        // only on a page miu_a2's L0 compare did not find.
        in.vpn[s] = rnd && g.below(3) == 0 ? last[s] : g.page();
        bool held = false;
        for (unsigned e = 0; e < kN0; ++e)
          held = held || (b.l0seen[s][e].v && b.l0seen[s][e].vpn == in.vpn[s]);
        if (!held && g.below(100) < pmiss) {
          in.ms |= 1u << s;
          last[s] = in.vpn[s];
        }
      } else {
        in.vpn[s] = rnd && g.below(2) ? uint32_t(g.r()) : prev.vpn[s];
        if (rnd) in.ms = (in.ms & ~(1u << s)) | (g.below(2) << s);
      }
    }
    in.fv = g.below(100) < pf;
    // A pass: under a credit, its VPN a cycle on; a credit back on each grant.
    const unsigned pp = scenario == "medium" ? 10 : scenario == "high" ? 40 : rnd ? ((i / 128) % 2 ? 70 : 20) : 0;
    in.pl = cr && g.below(100) < pp;
    cr -= in.pl;
    in.pvpn = prev.pl ? (g.below(3) ? g.page() : last[g.below(kNS)]) : (rnd ? uint32_t(g.r()) : prev.pvpn);
    // The invalidate: rare, and often while a granted refill is a cycle
    // from its L0 write, so the clear meets the write and the copy.
    in.iv = rnd && (g.below(400) == 0 || (b.m.sa && g.below(16) == 0));
    if (prev.fv) {
      in.fvpn = g.page();
      in.fppn = uint32_t(g.r());
      in.fpm = g.below(2);
    } else {
      in.fvpn = rnd && g.below(2) ? uint32_t(g.r()) : prev.fvpn;
      in.fppn = rnd && g.below(2) ? uint32_t(g.r()) : prev.fppn;
      in.fpm = rnd ? g.below(2) : prev.fpm;
    }
    // Keep the TLB's fills distinct from what it holds at random: a fill of
    // a held page is the walker's to avoid, not the TLB's.
    if (prev.fv)
      for (const Ent &e : b.m.te)
        if (e.v && e.vpn == in.fvpn) { in.fvpn = 0x2000u + g.below(1u << 20); break; }
    b.step(in);
    // miu_pass sees the TLB's own grant: a control that diverges the model
    // must not overflow the pass queue (pq_room) before its mismatches count.
    cr += b.dut->pg_cm09h;
    prev = in;
    cur = in;
  }
  (void)cur;
  if (rnd && (!b.cov_phit || !b.cov_pmiss || !b.cov_pwait || !b.cov_pfull || !b.cov_piv))
    std::fprintf(stderr, "tlb: pass coverage: hit %u miss %u waited %u queue full %u at an invalidate %u\n",
                 b.cov_phit, b.cov_pmiss, b.cov_pwait, b.cov_pfull, b.cov_piv), ++b.fails;
  if (rnd && (!b.cov_hit || !b.cov_miss || !b.cov_contend || !b.cov_wrap || !b.cov_cancel || !b.cov_bound || !b.cov_ivw ||
              (!b.cov_dup && ctl != "l0dup"))) {
    std::fprintf(stderr, "tlb: coverage: hit %u miss %u contend %u wrap %u cancel %u bound %u (longest wait %u) second miss %u invalidate %u (at a write %u)\n",
                 b.cov_hit, b.cov_miss, b.cov_contend, b.cov_wrap, b.cov_cancel, b.cov_bound, b.wait_max, b.cov_dup, b.cov_iv, b.cov_ivw);
    ++b.fails;
  }
  std::printf("tlb%s%s %s: %llu cycles, %u values checked, %u mismatches: %s\n",
              ctl.empty() ? "" : " control ", ctl.empty() ? ":" : (ctl + ":").c_str(),
              rnd ? "random" : scenario.c_str(), (unsigned long long)b.cyc, b.checked, b.fails,
              b.fails ? "FAIL" : "PASS");
  if (rnd && !ctl.empty())
    std::printf("tlb: coverage: hit %u miss %u contend %u wrap %u cancel %u bound %u (longest wait %u) second miss %u invalidate %u (at a write %u)\n",
                b.cov_hit, b.cov_miss, b.cov_contend, b.cov_wrap, b.cov_cancel, b.cov_bound, b.wait_max, b.cov_dup, b.cov_iv, b.cov_ivw);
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
      if (ctl != "early" && ctl != "norr" && ctl != "tight" && ctl != "l0dup" && ctl != "wvkeep" && ctl != "ivkeep" && ctl != "pl0") {
        std::fprintf(stderr, "tlb: unknown control %s\n", ctl.c_str());
        return 2;
      }
    }
  for (int i = 1; i + 2 < argc; ++i)
    if (!std::strcmp(argv[i], "--cg")) {
      scenario = argv[i + 1];
      vcd = argv[i + 2];
      if (scenario != "idle" && scenario != "medium" && scenario != "high") {
        std::fprintf(stderr, "tlb: unknown scenario %s\n", scenario.c_str());
        return 2;
      }
    }
  return run(scenario, vcd, ctl);
}
