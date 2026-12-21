//===-- dec_tb.cpp - DEC's datapath against the DEC model, cycle by cycle --===//
//
// Drives rtl/dec/ccv_dec.sv (four dec_slots, dec_emit, dec_ctl, its gate
// and kill; through test/dec/dec_tbtop.sv) and holds its ports, every
// cycle, to the DEC
// model's core (sim/dec/dec_core.cpp, RR selection) and its decode
// (dec_block.cpp's decode(): faultUops, decodeWord, buildUops):
//   - every uop on ccv_dec_ooe_uop: its slot and cycle (the model's E sends
//     at t, the valid at t+1), its lead fields beside the valid and the
//     rest a cycle later, field for field;
//   - each ccv_fet_dec_instr slot's credit, cycle by cycle
//     (ccv_common_cr_dst's owed form, a flop of the model's releases);
//   - the pointer, cycle by cycle; the model's own assertions.
// The credit view: the model's in.cred is the RTL's plain view (dec_emit's
// cv) and its in.cv1 the RTL's conservative one ((c1): cc, for the next
// cycle's selection), so the two select against the same credits
// (dec_emit.sv, THE CREDIT VIEW). The bins (D14 (4)): an instruction
// offered the cycle after its write (bypass) and one deferred
// (c1_bypass_defer), a crack's remainder deferred (c1_rem_defer), a lane
// the plain view credits and the conservative one withholds
// (c1_cred_held), and a remainder offered at the second cycle after its
// part placement, not the first (c1_rem2: EI-27 (2), FA's D15 rev 75);
// each rule's control above.
// OOE returns each uop's credit after a random delay, short or long by
// phase, so the pair-wait flag and partial cracks are exercised.
// The words: kOpEnc rows with random fields (atomic pairs favoured), rows
// at the wrong length, random words and fetch faults, each zero past FET's
// length.
//
// Usage: tb [--seed N] [--cycles N] [--control <name>]
//        tb --cg <idle|medium|high> <vcd>   one clock-gating scenario
// Controls, each of which must fail (test/dec/run-rtl.sh):
//   the model's own breaks (dec_core.cpp's brk): skip-pointer, no-pair-wait,
//     split-pair, no-cursor, kill-spares-buffer, no-held, late-release; and
//     (c1)'s three rules, each undone (D14 (4)): c1-bypass (an instruction
//     offered as it is written), c1-rem (a crack's remainder offered the
//     cycle after its part placement), c1-cred (the plain credit view); and
//     c1-rem1 (the remainder after one cycle's wait, not two: EI-27 (2));
//   the bench's: sext (signed immediates read unsigned), crack (one uop an
//     instruction), credit (the fet_dec credit a cycle late), lead (warp_id
//     with the payload, not the valid: FA-35 (1)), copy (slot 2's copy of
//     the credit view perturbed: the copies' checker fires), killx
//     (kill_valid hidden from dec_emit: it marks no head and sends a killed
//     slot's picks; dec_emit_kill_held fires and the kmark bin stays empty),
//     upper (FET's bytes past the length random: dec_slot_instr_len fires),
//     hdgate (a bit of each head dec_emit takes flipped: dec_emit_hd fires).
//     lstx (list entry 0 of each head dec_emit takes flipped: dec_emit_lst fires),
//     kax (ccv_dec's ack counter loaded one more: dec_ctl_ka_copy fires), quietx
//     (dec_emit's busy hidden from dec_ctl: the quiesced check fires), and
//     the model's late-ack (the ack a cycle late: the ack check fires).
//===----------------------------------------------------------------------===//
#include "Vdec_tbtop.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include "dec_core.h"
#include "dec_decode.h"

#include <array>
#include <cstdarg>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <map>
#include <memory>
#include <random>
#include <set>
#include <string>
#include <vector>

using namespace ccv;
using namespace ccv::skel;
namespace D = ccv::dec;

namespace {

constexpr unsigned kD = ccv::kCreditDepth;
constexpr unsigned kNT = D::kTier1;
constexpr unsigned kNI = D::kIn;
constexpr unsigned kNO = D::kOut;

const std::set<std::string> kModelBreaks = {"skip-pointer", "no-pair-wait", "split-pair",
                                            "no-cursor", "c1-bypass", "c1-rem", "c1-rem1", "c1-cred",
                                            "kill-spares-buffer", "no-held", "late-release", "late-ack"};

std::string g_ctl;
bool g_cg = false;
unsigned g_fail = 0;     // the ports against the model
unsigned g_mfail = 0;    // the model's own assertions
void fail(const char *fmt, ...) __attribute__((format(printf, 1, 2)));
void fail(const char *fmt, ...) {
  if (++g_fail > 20) return;
  va_list ap;
  va_start(ap, fmt);
  std::fprintf(stdout, "dec_tb: FAIL ");
  std::vfprintf(stdout, fmt, ap);
  std::fprintf(stdout, "\n");
  va_end(ap);
}

template <typename W> void toWide(const Bits &b, W &w, unsigned lsb) {
  for (unsigned i = 0; i < b.size(); ++i) {
    uint32_t &x = w[(lsb + i) / 32];
    const unsigned s = (lsb + i) % 32;
    x = (x & ~(1u << s)) | (uint32_t(b.get(i, 1)) << s);
  }
}
template <typename W> Bits fromWide(const W &w, unsigned lsb, unsigned n) {
  Bits b(n);
  for (unsigned i = 0; i < n; ++i) b.set(i, 1, (w[(lsb + i) / 32] >> ((lsb + i) % 32)) & 1u);
  return b;
}

/// An instruction's decode, as the model's block makes it.
struct Rec {
  std::vector<Bits> uops;
  D::Shape sh;
  uint64_t instr = 0;
};

Rec modelDecode(const Bits &f) {
  const Ch &c = ch();
  Rec r;
  r.instr = get(f, c.fet_dec, "instr");
  auto fault = [&](unsigned cause, unsigned n) {
    Bits u = msgOf(c.dec_ooe);
    put(u, c.dec_ooe, "warp_id", get(f, c.fet_dec, "warp_id"));
    put(u, c.dec_ooe, "fetch_epoch", get(f, c.fet_dec, "fetch_epoch"));
    put(u, c.dec_ooe, "pc", get(f, c.fet_dec, "pc"));
    put(u, c.dec_ooe, "group_mask", get(f, c.fet_dec, "group_mask"));
    put(u, c.dec_ooe, "ilen", get(f, c.fet_dec, "length"));
    put(u, c.dec_ooe, "cause", cause);
    if (cause == kFaultFetch) put(u, c.dec_ooe, "imm", get(f, c.fet_dec, "instr") & 0xffffu);
    r.uops.assign(n ? n : 1, u);
    r.sh = D::Shape{unsigned(r.uops.size()), false, true};
  };
  if (get(f, c.fet_dec, "fetch_fault")) { fault(kFaultFetch, 1); return r; }
  const unsigned len = 2 * (unsigned(get(f, c.fet_dec, "length")) + 1);
  const decw::Decoded d =
      decw::decodeWord(get(f, c.fet_dec, "instr"), len, g_ctl == "sext" ? "dec-no-sext" : "");
  if (!d.op) { fault(kFaultIllegal, d.slots); return r; }
  decw::Built b = decw::buildUops(d, f, c);
  for (const decw::Uop &x : b.uops) r.uops.push_back(x.bits);
  if (g_ctl == "crack" && r.uops.size() > 1) r.uops.resize(1);
  r.sh = D::Shape{unsigned(r.uops.size()), b.pair, false};
  return r;
}

struct Bench {
  std::unique_ptr<VerilatedContext> ctx{new VerilatedContext};
  std::unique_ptr<Vdec_tbtop> m{new Vdec_tbtop(ctx.get())};
  std::unique_ptr<VerilatedVcdC> vcd;
  uint64_t t = 0;      // the RTL's cycles
  uint64_t mt = 0;     // the model's
  std::mt19937_64 rng;
  const Ch &c = ch();
  const unsigned fbits = kChans[c.fet_dec].bits;
  const unsigned ubits = kChans[c.dec_ooe].bits;

  std::map<uint64_t, Rec> recs;
  std::unique_ptr<D::Core> core;
  uint64_t next_tag = 1;

  // FET's side.
  std::array<unsigned, kNT> warp{};
  std::array<unsigned, kNI> out{};          // credits FET holds out
  std::array<unsigned, kNT> live{};         // instructions of the slot not yet freed or dropped
  std::array<unsigned, kNT> livu{};         // and their uops (FET's share, D11 (6), D12 (15))
  std::map<uint64_t, unsigned> tier_of;     // tag -> tier-1 slot
  std::vector<D::Arrival> land;             // landing this cycle (payload on the wire)
  std::array<Bits, kNI> last;               // the payloads last driven
  std::array<unsigned, kNI> owed{};
  std::array<bool, kNI> cred_now{}, cred_late{};
  std::optional<D::Kill> kill_next;         // the mask next cycle
  uint64_t kill_block = 0;                  // no new kill before this
  uint64_t kv_t = 0;                        // the last kill_valid's cycle
  uint64_t acks = 0, quiesced_cycles = 0;
  // OOE's side.
  std::array<std::deque<uint64_t>, kNO> ret;   // each outstanding uop's credit return cycle
  // The uops expected on the ports: valid now (lead fields), the rest next.
  std::array<std::optional<D::Send>, kNO> exp_v, exp_p;
  std::vector<D::Send> sends_next;          // the model's sends last cycle: their valids now

  uint64_t landed = 0, sends = 0, credits = 0, illegal = 0, cracks = 0, pairs = 0, kills = 0;
  uint64_t rxc[4] = {0, 0, 0, 0};          // a receiver's selection of each candidate (DEC rev 77 (i))
  uint64_t kmarks = 0;                      // dec_emit's kill: picks of heads marked as they arrived (D15 (3))
  bool ack_last = false;
  // The directed run (--directed, EI-28): OOE's returns withheld on the
  // lanes in hold; every instruction FET sends is wov's ({word, bytes});
  // once >= 0 lands one instruction on that fet_dec slot only; the
  // model's send cycles of that instruction (dtag) are dts.
  uint32_t hold = 0;
  std::optional<std::pair<uint64_t, unsigned>> wov;
  int once = -1;
  uint64_t dtag = 0;
  std::vector<uint64_t> dts;

  explicit Bench(uint64_t seed) : rng(seed) {
    for (auto &l : last) l = msgOf(c.fet_dec);
    D::Config cfg;
    cfg.c1 = 1;                    // D14 (3) (c1): the RTL's form
    cfg.c1_parts = 15;             // EI-27 (2): the head state a cycle late (FA, D15 rev 75)
    core.reset(new D::Core(cfg, [this](const D::Arrival &a) { return recs[a.tag].sh; }));
    if (kModelBreaks.count(g_ctl)) core->brk = g_ctl;
    for (unsigned k = 0; k < kNT; ++k) warp[k] = 3 + 5 * k;
  }

  uint64_t r(uint64_t n) { return rng() % n; }

  Bits word(unsigned k) {
    Bits f = msgOf(c.fet_dec);
    put(f, c.fet_dec, "warp_id", warp[k]);
    put(f, c.fet_dec, "tier1_id", k);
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
    static std::vector<const OpEnc *> atom;
    if (atom.empty())
      for (const OpEnc &e : kOpEnc)
        if (std::strcmp(e.format, "FormatM") == 0) atom.push_back(&e);
    if (pick < 88) {
      const OpEnc &e = (pick < 20 && !atom.empty()) ? *atom[r(atom.size())]
                                                    : kOpEnc[r(sizeof kOpEnc / sizeof kOpEnc[0])];
      const uint64_t own = e.bytes >= 8 ? ~0ull : (1ull << (8 * e.bytes)) - 1;
      w = (e.value & e.mask) | (w & ~(e.mask & own));
      len = pick < 84 ? e.bytes : 2 * (1 + unsigned(r(3)));
    }
    if (len < 8 && g_ctl != "upper") w &= (1ull << (8 * len)) - 1;
    bool ff = pick >= 96;
    if (wov) {
      w = wov->first;
      len = wov->second;
      ff = false;
      put(f, c.fet_dec, "final_exit", 0);
      put(f, c.fet_dec, "all_waiting", 0);
    }
    put(f, c.fet_dec, "instr", w);
    put(f, c.fet_dec, "length", len / 2 - 1);
    put(f, c.fet_dec, "fetch_fault", ff);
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
    m->kill_valid = 0;
    m->fwake = 0;
    m->uop_credit = 0;
    m->ctl = 0;
    for (int i = 0; i < 6; ++i) tick();
    m->rst_n = 1;
    for (int i = 0; i < 3; ++i) tick();
    // The model's pointer starts at 0: so does its first cycle here.
    for (int i = 0; i < 4; ++i) {
      m->dec_core_clk = 0;
      m->eval();
      if (m->ptr == 0) break;
      tick();
    }
    m->ctl = (g_ctl == "copy" ? 1 : 0) | (g_ctl == "killx" ? 2 : 0) | (g_ctl == "hdgate" ? 4 : 0) |
             (g_ctl == "lstx" ? 8 : 0) | (g_ctl == "kax" ? 16 : 0) | (g_ctl == "quietx" ? 32 : 0);
  }

  /// One cycle. rate: the chance (in 100) of an arrival on each fet_dec
  /// slot; kill: of a kill; slow: OOE's credit delay; quiet: no arrivals
  /// and no kills (but qkill_'s, in 1000, the kills a shut gate must wake
  /// for). Out of a quiet stretch FET's wake leads the first valid by
  /// kWakeLead cycles (CCV_WAKE_LAT is the least): that many quiet cycles,
  /// wake high, come first, so arrivals never find ccv_dec's gate shut.
  void cycle(unsigned rate, unsigned kill, unsigned slow, bool quiet) {
    if (!quiet && was_quiet_)
      for (unsigned i = 0; i < kWakeLead; ++i) step(0, 0, slow, true, true);
    was_quiet_ = quiet;
    step(rate, kill, slow, quiet, !quiet);
  }
  static constexpr unsigned kWakeLead = ccv::kWakeLat + 2;
  bool was_quiet_ = false;
  unsigned qkill_ = 0;
  uint64_t gkills = 0, gated_cycles = 0;

  void step(unsigned rate, unsigned kill, unsigned slow, bool quiet, bool fwake) {
    // ---- this cycle's inputs ----------------------------------------------
    // Landing payloads (last cycle's valids), the next ones' valids, warps
    // leading (FA-35 (1)).
    std::array<Bits, kNI> fs;
    std::array<bool, kNI> drive{};
    for (unsigned j = 0; j < kNI; ++j) {
      fs[j] = g_cg ? last[j] : word(j / 2);
      drive[j] = !g_cg;
      if (g_ctl == "lead") put(fs[j], c.fet_dec, "warp_id", r(32));
    }
    for (const D::Arrival &a : land) {
      fs[a.slot] = msg_[a.tag];
      drive[a.slot] = true;
    }
    // kill_valid now, its mask next cycle.
    D::In in;
    m->kill_valid = 0;
    m->fwake = fwake;
    if (!g_cg) m->kill_warp_mask = uint32_t(rng());
    if (kill_next) {
      m->kill_warp_mask = kill_next->mask;
      m->kill_epoch = kill_next->epoch;
      in.kill = kill_next;
      kill_next.reset();
    }
    if (r(1000) < (quiet ? qkill_ : kill) && mt >= kill_block) {
      m->kill_valid = 1;
      in.kill_valid = true;
      const unsigned k = unsigned(r(kNT));
      uint32_t mask = uint32_t(rng() & rng());
      for (unsigned q = 0; q < kNT; ++q) mask &= ~(1u << warp[q]);
      mask |= 1u << warp[k];
      if (r(3) == 0) mask |= 1u << warp[(k + 1) % kNT];
      kill_next = D::Kill{mask, unsigned(r(4))};
      kill_block = mt + 8;
      kv_t = mt;
      ++kills;
    }
    // A tier-1 slot takes a new warp only when empty (D10).
    for (unsigned k = 0; k < kNT; ++k)
      if (live[k] == 0 && out[2 * k] == 0 && out[2 * k + 1] == 0 && r(8) == 0) {
        unsigned w;
        do {
          w = unsigned(r(32));
        } while ([&] {
          for (unsigned q = 0; q < kNT; ++q) if (warp[q] == w) return true;
          return false;
        }());
        warp[k] = w;
      }
    // The next arrivals: their valids now, within each slot's credits.
    std::vector<D::Arrival> next;
    m->fv = 0;
    for (unsigned j = 0; j < kNI && !quiet; ++j)
      if (out[j] < kD && r(100) < rate && (once < 0 || int(j) == once) && once != -2) {
        D::Arrival a;
        a.slot = j;
        a.tier1 = j / 2;
        a.warp = warp[j / 2];
        a.tag = next_tag++;
        Bits f = word(j / 2);
        Rec rc = modelDecode(f);
        // FET's share: a warp holds at most kDecqWarpMax uops, or one
        // larger instruction alone, from empty (the borrow).
        if (livu[a.tier1] != 0 && livu[a.tier1] + rc.sh.n > ccv::prov::kDecqWarpMax) {
          --next_tag;
          continue;
        }
        a.epoch = unsigned(get(f, c.fet_dec, "fetch_epoch"));
        msg_[a.tag] = f;
        recs[a.tag] = rc;
        tier_of[a.tag] = a.tier1;
        ++live[a.tier1];
        livu[a.tier1] += rc.sh.n;
        m->fv |= 1u << j;
        ++out[j];
        next.push_back(a);
        if (once >= 0) {
          dtag = a.tag;
          once = -2;
        }
      }
    for (unsigned j = 0; j < kNI; ++j) {
      bool lead = false;
      unsigned lw = 0;
      for (const D::Arrival &a : next)
        if (a.slot == j) { lead = true; lw = a.warp; }
      if (g_ctl != "lead") {
        put(fs[j], c.fet_dec, "warp_id", lw);
        if (lead) drive[j] = true;
      }
      if (!drive[j]) continue;
      last[j] = fs[j];
      toWide(fs[j], m->fp, j * fbits);
    }
    // OOE's credit returns: one a cycle each slot.
    m->uop_credit = 0;
    for (unsigned s = 0; s < kNO; ++s)
      if (!ret[s].empty() && ret[s].front() <= t) {
        ret[s].pop_front();
        m->uop_credit |= 1u << s;
      }

    // ---- what the RTL shows: the state before its edge ------------------
    m->dec_core_clk = 0;
    m->eval();
    if (m->kheld)
      fail("t=%llu: dec_emit_kill_held: E sends a warp in the held mask", (unsigned long long)mt);
    gkills += m->gkill;
    gated_cycles += m->gated;
    kmarks += m->kmark;
    for (unsigned c = 0; c < 4; ++c) rxc[c] += (m->rxc >> c) & 1;
    if (m->ptr != core->pointer())
      fail("t=%llu: the pointer is %u, the model's %u", (unsigned long long)mt, unsigned(m->ptr),
           core->pointer());
    for (unsigned j = 0; j < kNI; ++j) {
      const bool got = (m->fcr >> j) & 1u;
      const bool want = g_ctl == "credit" ? cred_late[j] : cred_now[j];
      if (got != want)
        fail("t=%llu: fet_dec slot %u's credit is %u, the model's %u", (unsigned long long)mt, j,
             got, want);
      if (got) {
        if (out[j] == 0) fail("t=%llu: a credit on fet_dec slot %u with none out", (unsigned long long)mt, j);
        else --out[j];
        ++credits;
      }
    }
    checkPorts();

    // ---- the model's cycle ---------------------------------------------
    in.arrivals = land;
    for (unsigned s = 0; s < kNO; ++s) in.cred[s] = ((m->cv >> s) & 1u) ? 2 : 0;
    std::array<bool, kNO> cv1{};
    for (unsigned s = 0; s < kNO; ++s) cv1[s] = (m->cc >> s) & 1u;
    in.cv1 = cv1;
    // FET's wake (dec_ctl's wkq): high while arrivals may come, so it
    // leads every valid; low through a quiet stretch.
    const bool idle_before = core->idle();
    const D::Out o = core->cycle(mt, in);
    // ccv_dec's ack against the model's, every cycle (DEC rev 96 (P): the
    // ack drops at kill_valid + 1, as the model's does).
    {
      const bool ra = m->kill_ack, ma = o.ack;
      if (ra != ma || (ma && unsigned(m->kill_ack_epoch) != o.ack_epoch))
        fail("t=%llu: kill_ack %u epoch %u, the model's %u epoch %u", (unsigned long long)mt,
             unsigned(ra), unsigned(m->kill_ack_epoch), unsigned(ma), unsigned(o.ack_epoch));
      acks += ra && !ack_last;
      ack_last = ra;
    }
    // Quiesced: nothing held (the model idle at the cycle's start), no
    // credit out either way, no kill in its count (kv + 2, its own flop of
    // kvq, to the ack; at kv and kv + 1 the gate is woken by kill_valid).
    if (m->quiesced) {
      ++quiesced_cycles;
      bool out_any = false;
      for (unsigned s = 0; s < kNO; ++s) out_any = out_any || !ret[s].empty();
      if (!idle_before || out_any || (kills != 0 && mt >= kv_t + 2 && mt <= kv_t + 3 + 2))
        fail("t=%llu: dec_ctl quiesced with work held (idle %u, credits out %u)",
             (unsigned long long)mt, unsigned(idle_before), unsigned(out_any));
    }
    for (size_t i = g_mfail; i < core->failures().size(); ++i)
      if (i < 10) std::printf("dec_tb: model: %s\n", core->failures()[i].c_str());
    g_mfail = unsigned(core->failures().size());
    landed += land.size();
    for (const auto *v : {&o.dropped, &o.freed})
      for (uint64_t tag : *v) {
        --live[tier_of[tag]];
        livu[tier_of[tag]] -= recs[tag].sh.n;
      }
    for (unsigned j = 0; j < kNI; ++j) {
      const unsigned total = owed[j] + o.release[j];
      cred_late[j] = cred_now[j];
      cred_now[j] = total != 0;
      owed[j] = total ? total - 1 : 0;
    }
    exp_p = exp_v;
    exp_v = {};
    for (const D::Send &s : o.sends) {
      if (exp_v[s.slot]) fail("t=%llu: the model sends twice on slot %u", (unsigned long long)mt, s.slot);
      exp_v[s.slot] = s;
      ++sends;
      if (dtag && s.tag == dtag) dts.push_back(mt);
      if (s.uop == 0) {
        if (s.pair) ++pairs;
        if (s.n > 1 && !s.pair && !s.fault) ++cracks;
        if (s.fault && get(recs[s.tag].uops[0], c.dec_ooe, "cause") == kFaultIllegal) ++illegal;
      }
    }
    land = next;
    ++mt;

    // ---- the edge ------------------------------------------------------
    tick();
  }

  // The ports against the model's sends: the valid and lead fields of last
  // cycle's sends now, the rest of the cycle before's.
  void checkPorts() {
    for (unsigned s = 0; s < kNO; ++s) {
      const bool v = (m->uop_valid >> s) & 1u;
      const Bits u = fromWide(m->uop_payload, s * ubits, ubits);
      if (v != bool(exp_v[s])) {
        fail("t=%llu: ccv_dec_ooe_uop slot %u's valid is %u, the model's %u%s", (unsigned long long)mt,
             s, v, bool(exp_v[s]),
             exp_v[s] ? (" (tag " + std::to_string(exp_v[s]->tag) + " uop " +
                         std::to_string(exp_v[s]->uop) + ")").c_str() : "");
      }
      if (v) {
        if (ret[s].size() >= kD) fail("t=%llu: slot %u sends past its credits", (unsigned long long)mt, s);
        ret[s].push_back(((hold >> s) & 1u) && g_ctl != "no-hold" ? UINT64_MAX : t + 1 + r(slow_ + 1));
      }
      if (v && exp_v[s]) cmp(s, u, *exp_v[s], true);
      if (exp_p[s]) cmp(s, u, *exp_p[s], false);
    }
  }

  void cmp(unsigned s, const Bits &u, const D::Send &e, bool lead) {
    const Rec &rc = recs[e.tag];
    if (e.uop >= rc.uops.size()) return;
    const Bits &x = rc.uops[e.uop];
    const ChanDesc &cd = kChans[c.dec_ooe];
    std::string diff;
    for (unsigned fi = 0; fi < cd.nfields; ++fi) {
      const FieldDesc &fd = cd.fields[fi];
      const bool is_lead = !std::strcmp(fd.name, "warp_id") || !std::strcmp(fd.name, "fetch_epoch");
      if (is_lead != lead) continue;
      const unsigned w = fd.width < 64 ? fd.width : 64;
      const uint64_t a = u.get(fd.lsb, w), b = x.get(fd.lsb, w);
      if (a != b) {
        char t2[128];
        std::snprintf(t2, sizeof t2, " %s=%llx(model %llx)", fd.name, (unsigned long long)a,
                      (unsigned long long)b);
        diff += t2;
      }
    }
    if (!diff.empty())
      fail("t=%llu: slot %u, tag %llu (word %012llx) uop %u of %u%s:%s", (unsigned long long)mt, s,
           (unsigned long long)e.tag, (unsigned long long)rc.instr, e.uop, e.n,
           lead ? " lead" : "", diff.c_str());
  }

  std::map<uint64_t, Bits> msg_;
  unsigned slow_ = 0;
};

}  // namespace

// EI-28 (FA rev 143): the remainder's two cycles' wait at the RTL's
// ports with L < 6 lanes credited. For each L, OOE withholds its returns on
// lanes L to 5 until DEC's view holds none there; then, with the queues
// empty, one crack lands alone: chwidth.multi of every register (16 uops)
// and ld.pred of four predicates (4). Its k = ceil(n/L) placements fill L
// lanes each, over exactly 3k - 2 cycles, first send to last; the ports
// match the model's every cycle as in the random run. Controls: no-hold
// (the returns not withheld: six lanes) and c1-rem1 (the model's one
// cycle's wait) must fail it.
int directed(uint64_t seed, int argc, char **argv) {
  auto enc = [](const char *rec, const char *field) -> std::pair<uint64_t, unsigned> {
    for (const OpEnc &e : kOpEnc)
      if (!std::strcmp(e.rec, rec))
        for (unsigned f = 0; f != e.nfields; ++f)
          if (!std::strcmp(e.fields[f].var, field)) return {e.value | e.fields[f].mask, e.bytes};
    std::fprintf(stderr, "dec_tb: no encoding %s.%s\n", rec, field);
    std::exit(2);
  };
  struct Case { const char *what; std::pair<uint64_t, unsigned> w; unsigned n; };
  const Case cases[] = {{"chwidth.multi 16", enc("CHWIDTH_MULTI", "regmask"), 16},
                        {"ld.pred over 4", enc("LD_PRED_G", "rdata"), 4}};
  unsigned bad = 0;
  for (const Case &cs : cases)
    for (unsigned L = 1; L < kNO; ++L) {
      Bench b(seed + L);
      b.ctx->commandArgs(argc, argv);
      b.reset();
      b.slow_ = 0;
      // A one-uop instruction to spend the held lanes' credits.
      for (const OpEnc &e : kOpEnc) {
        b.wov = std::make_pair(e.value, e.bytes);
        const Rec rc = modelDecode(b.word(0));
        if (rc.sh.n == 1 && !rc.sh.pair && !rc.sh.fault && kOps[e.opcode - 1].cls == kAlu) break;
        b.wov.reset();
      }
      if (!b.wov) { std::printf("dec_tb: directed: no one-uop instruction\n"); return 1; }
      b.hold = uint32_t(((1u << kNO) - 1) & ~((1u << L) - 1));
      unsigned dry = 0;
      for (unsigned i = 0; i < 4000 && dry < 20; ++i) {
        b.cycle(60, 0, 0, false);
        dry = (b.m->cv & b.hold) == 0 || g_ctl == "no-hold" ? dry + 1 : 0;
      }
      for (unsigned i = 0; i < 400 && !b.core->idle(); ++i) b.cycle(0, 0, 0, true);
      for (unsigned i = 0; i < 8; ++i) b.cycle(0, 0, 0, true);
      b.wov = cs.w;
      const Rec rc = modelDecode(b.word(0));
      b.once = 0;
      for (unsigned i = 0; i < 16 && b.once != -2; ++i) b.cycle(100, 0, 0, false);
      for (unsigned i = 0; i < 80; ++i) b.cycle(0, 0, 0, true);
      const unsigned k = (cs.n + L - 1) / L;
      const unsigned want = 3 * k - 2;
      const uint64_t span = b.dts.empty() ? 0 : b.dts.back() - b.dts.front() + 1;
      std::map<uint64_t, unsigned> at;
      for (uint64_t x : b.dts) ++at[x];
      bool fill = at.size() == k;
      unsigned i = 0;
      for (const auto &[x, c] : at) fill = fill && (++i == k || c == L);
      const bool ok = g_fail == 0 && rc.sh.n == cs.n && b.dts.size() == cs.n && span == want && fill;
      std::printf("dec_tb: directed %-16s L=%u: %zu uops in %llu cycles over %zu placements, 3k-2 = %u: %s\n",
                  cs.what, L, b.dts.size(), (unsigned long long)span, at.size(), want, ok ? "ok" : "WRONG");
      bad += !ok;
    }
  if (g_fail) std::printf("dec_tb: directed: the ports differ from the model (%u)\n", g_fail);
  std::printf("dec_tb: directed: %s\n", bad || g_fail ? "FAIL" : "PASS");
  return bad || g_fail ? 1 : 0;
}

int main(int argc, char **argv) {
  uint64_t seed = 1, cycles = 100000;
  bool dir = false;
  std::string cg, vcdf;
  for (int i = 1; i < argc; ++i) {
    std::string a = argv[i];
    if (a == "--seed" && i + 1 < argc) seed = std::strtoull(argv[++i], nullptr, 0);
    else if (a == "--cycles" && i + 1 < argc) cycles = std::strtoull(argv[++i], nullptr, 0);
    else if (a == "--control" && i + 1 < argc) g_ctl = argv[++i];
    else if (a == "--cg" && i + 2 < argc) { cg = argv[++i]; vcdf = argv[++i]; }
    else if (a == "--directed") dir = true;
    else { std::fprintf(stderr, "dec_tb: unknown argument %s\n", a.c_str()); return 2; }
  }
  if (dir) return directed(seed, argc, argv);
  Bench b(seed);
  b.ctx->commandArgs(argc, argv);
  if (!cg.empty()) {
    g_cg = true;
    b.m->cg_hold = 1;   // the gate held open: each child sees every edge
    b.ctx->traceEverOn(true);
    b.vcd.reset(new VerilatedVcdC);
    b.m->trace(b.vcd.get(), 99);
    b.vcd->open(vcdf.c_str());
  }
  b.reset();
  if (!cg.empty()) {
    const unsigned rate = cg == "idle" ? 0 : cg == "medium" ? 33 : 100;
    b.slow_ = cg == "high" ? 2 : 6;
    for (unsigned i = 0; i < 4000; ++i) b.cycle(rate, cg == "idle" ? 0 : 2, 0, cg == "idle");
  } else {
    // Phases: light, full rate with fast credits, full rate with slow
    // credits (pairs wait, cracks split), and kills often. The last 40
    // cycles of every 1000 are quiet (no arrivals, no kills, FET's wake
    // low), so dec_ctl's quiesced rises and is checked as the work drains,
    // ccv_dec's gate shuts, and a kill may come while it is shut (qkill_:
    // the gkill bin).
    b.qkill_ = 40;
    for (uint64_t i = 0; i < cycles; ++i) {
      const unsigned ph = unsigned((i / 2000) % 4);
      b.slow_ = ph == 2 ? 12 : 2;
      b.cycle(ph == 0 ? 30 : 95, ph == 3 ? 60 : 4, 0, i % 1000 >= 960);
    }
    b.slow_ = 1;
    for (unsigned i = 0; i < 400 && !b.core->idle(); ++i) b.cycle(0, 0, 0, true);
    for (unsigned i = 0; i < 40; ++i) b.cycle(0, 0, 0, true);
    for (unsigned j = 0; j < kNI; ++j)
      if (b.out[j]) fail("after the drain FET still holds %u credits out on slot %u", b.out[j], j);
  }
  if (b.vcd) b.vcd->close();
  b.m->final();
  const D::Stats &st = b.core->stats();
  std::printf("dec_tb: %llu cycles, %llu landed, %llu uops sent, %llu pairs, %llu cracks, "
              "%llu illegal, %llu kills, %llu credits; model: pair_wait %llu, crack_split %llu, "
              "bypass %llu, kill_drops %llu, held_drops %llu, kill_pair_half %llu, "
              "kill_mid_crack %llu, c1_bypass_defer %llu, c1_rem_defer %llu, c1_cred_held %llu, "
              "c1_rem2 %llu; "
              "dec_emit: kmark %llu, rx candidates %llu %llu %llu %llu; "
              "dec_ctl: acks %llu, quiesced %llu; ccv_dec: gated %llu, gkill %llu%s\n",
              (unsigned long long)b.mt, (unsigned long long)b.landed, (unsigned long long)b.sends,
              (unsigned long long)b.pairs, (unsigned long long)b.cracks,
              (unsigned long long)b.illegal, (unsigned long long)b.kills,
              (unsigned long long)b.credits, (unsigned long long)st.pair_wait,
              (unsigned long long)st.crack_split, (unsigned long long)st.bypass,
              (unsigned long long)st.kill_drops, (unsigned long long)st.held_drops,
              (unsigned long long)st.kill_pair_half, (unsigned long long)st.kill_mid_crack,
              (unsigned long long)st.c1_bypass_defer, (unsigned long long)st.c1_rem_defer,
              (unsigned long long)st.c1_cred_held, (unsigned long long)st.c1_rem2,
              (unsigned long long)b.kmarks, (unsigned long long)b.rxc[0], (unsigned long long)b.rxc[1],
              (unsigned long long)b.rxc[2], (unsigned long long)b.rxc[3], (unsigned long long)b.acks,
              (unsigned long long)b.quiesced_cycles, (unsigned long long)b.gated_cycles,
              (unsigned long long)b.gkills, g_ctl.empty() ? "" : (" (control " + g_ctl + ")").c_str());
  if (g_mfail) std::printf("dec_tb: the model's assertions failed %u times\n", g_mfail);
  if (g_fail) {
    std::printf("dec_tb: FAIL (%u)\n", g_fail);
    return 1;
  }
  if (g_mfail) {
    std::printf("dec_tb: FAIL (model)\n");
    return 3;
  }
  if (cg.empty() && (st.pair_wait == 0 || st.crack_split == 0 || st.bypass == 0 ||
                     st.kill_drops == 0 || st.held_drops == 0 || b.pairs == 0 || b.illegal == 0 ||
                     b.kmarks == 0 || st.c1_bypass_defer == 0 || st.c1_rem_defer == 0 ||
                     st.c1_cred_held == 0 || st.c1_rem2 == 0 ||
                     b.rxc[0] == 0 || b.rxc[1] == 0 || b.rxc[2] == 0 || b.rxc[3] == 0 ||
                     b.acks == 0 || b.quiesced_cycles == 0 || b.gkills == 0)) {
    std::printf("dec_tb: FAIL coverage: a bin is empty\n");
    return 1;
  }
  std::printf("dec_tb: PASS\n");
  return 0;
}
