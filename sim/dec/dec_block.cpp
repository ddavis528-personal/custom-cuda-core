//===-- dec_block.cpp - DEC's model at the skeleton's ports ---------------===//
//
// Unpacks DEC's channels into dec::Core's structs and packs its outputs
// back, and nothing else: the core holds the pipeline, the buffers, the
// selection, the credits and the kill (dec_core.h). The block's other part
// is decode, which turns an instruction's bytes into the core's Shape and
// its uops' payloads; it lives in decode() below.
//
//   ccv_fet_dec_instr  every slot taken the cycle it lands; its credit
//                      returns when the core frees the instruction's entry
//                      (creditAtRelease; DEC D11 (7)) or drops it (a kill,
//                      the held mask);
//   ccv_dec_ooe_uop    the core's sends, each on the slot it chose; the core
//                      chose only slots that hold a credit (D11 (5)), so a
//                      refused send is a failure here, never a hold;
//   kill               the mask to the core on its cycle (onKill), kill_valid
//                      as the block sees it, and the ack from the core's level
//                      (killQuiet).
//
// DECODE. D11 (1): the model decodes instr itself (dec_decode.h), from TI's
// generated table (D12 (1): kOpEnc, encOfWord, encField); ccv-sim's record
// is used only to check (CLAUDE.md, the swap boundary), and a wrong-path
// word, which has no record, is decoded the same way and not checked.
//
// makeDecModel is the factory kernel.cpp's makeDec selects with
// CCV_DEC_IMPL=model (EI-7); the stub stays the default until M0.
//===----------------------------------------------------------------------===//
#include "stub.h"
#include "dec_core.h"
#include "dec_decode.h"

#include <array>
#include <cstdio>
#include <cstdlib>
#include <map>
#include <memory>
#include <string>
#include <utility>
#include <vector>

namespace ccv {
namespace skel {
namespace {

namespace D = ccv::dec;

class DecModel : public Stub {
public:
  DecModel(int inst, Kernel &k)
      : Stub(inst, k), core_(config(), [this](const D::Arrival &a) { return shape(a); }) {}
  const char *kind() const override { return "dec"; }
  /// CCV_DEC_STATS=1: the core's counters and, per ccv_dec_ooe_uop slot,
  /// the cycles it had no credit while DEC held work (a measure, not a bin).
  ~DecModel() override {
    const char *v = std::getenv("CCV_DEC_STATS");
    if (!v || std::string(v) != "1") return;
    const D::Stats &st = core_.stats();
    std::fprintf(stderr,
                 "DECSTATS cycles=%llu uops=%llu instrs=%llu no_credit_head=%llu wait_beside=%llu "
                 "pair_wait=%llu singles_held=%llu crack_split=%llu bypass=%llu max_occ=%u "
                 "max_warp_uops=%u warp_borrow=%llu kill_pair_half=%llu kill_mid_crack=%llu epoch_change=%llu held_drops=%llu "
                 "kill_drops=%llu zero_credit=",
                 (unsigned long long)st.cycles, (unsigned long long)st.uops,
                 (unsigned long long)st.instrs, (unsigned long long)st.no_credit_head,
                 (unsigned long long)st.wait_beside, (unsigned long long)st.pair_wait,
                 (unsigned long long)st.singles_held, (unsigned long long)st.crack_split,
                 (unsigned long long)st.bypass, unsigned(st.max_occ), unsigned(st.max_warp_uops),
                 (unsigned long long)st.warp_borrow, (unsigned long long)st.kill_pair_half,
                 (unsigned long long)st.kill_mid_crack, (unsigned long long)st.epoch_change,
                 (unsigned long long)st.held_drops, (unsigned long long)st.kill_drops);
    for (unsigned s = 0; s != D::kOut; ++s)
      std::fprintf(stderr, "%s%llu", s ? "," : "", (unsigned long long)zero_cred_[s]);
    std::fprintf(stderr, " c1_bypass_defer=%llu c1_rem_defer=%llu c1_rem2=%llu c1_cred_held=%llu p3_lane0=%llu p3_withheld=%llu beta_withheld=%llu\n",
                 (unsigned long long)st.c1_bypass_defer, (unsigned long long)st.c1_rem_defer,
                 (unsigned long long)st.c1_rem2, (unsigned long long)st.c1_cred_held,
                 (unsigned long long)st.p3_lane0, (unsigned long long)st.p3_withheld,
                 (unsigned long long)st.beta_withheld);
  }

  /// The remtwo microtest's check (FA rev 259 on EI-52; DEC D15 rev 75,
  /// EI-27 (2), EI-28), on when CCV_DEC_LANES=L withholds lanes L and up:
  /// with the head state a cycle late ((c1), c1_parts bit 8) a crack of n
  /// uops wider than L goes in k = ceil(n/L) placements exactly three cycles
  /// apart, each but the last filling L lanes, 3k - 2 cycles first send to
  /// last, and each remainder counts once in c1_rem2. dec_test.cpp's remTwo
  /// holds the core to it alone; this holds it in both hosts, on a kernel.
  void atEnd(bool finished) override {
    if (!lanes_) return;
    const D::Config &cf = core_.config();
    if (!(cf.c1 == 1 && (cf.c1_parts & 8))) {
      k_.fail("dec: CCV_DEC_LANES checks (c1) with the head state a cycle late: "
              "set CCV_DEC_C1=1 and CCV_DEC_C1_PARTS with bit 8");
      return;
    }
    uint64_t rems = 0;
    unsigned checked = 0;
    for (const auto &[tag, cr] : cracks_) {
      const unsigned k = (cr.n + lanes_ - 1) / lanes_;
      unsigned sent = 0;
      for (const auto &p : cr.at) sent += p.second;
      if (sent != cr.n) {
        if (finished) k_.fail("dec remtwo: pc %#llx, a crack of %u uops sent %u by the end", cr.n, sent);
        continue;
      }
      ++checked;
      rems += k - 1;
      const uint64_t span = cr.at.back().first - cr.at.front().first + 1;
      if (cr.at.size() != k || span != 3 * k - 2)
        k_.fail("dec remtwo: pc %#llx, a crack of %u uops on %u lanes went in %zu placements over %llu "
                "cycles, not %u over 3k - 2 = %u",
                (unsigned long long)cr.pc, cr.n, lanes_, cr.at.size(), (unsigned long long)span, k, 3 * k - 2);
      for (size_t i = 0; i < cr.at.size(); ++i) {
        if (i && cr.at[i].first - cr.at[i - 1].first != 3)
          k_.fail("dec remtwo: pc %#llx, a crack of %u uops: placement %zu %llu cycles after the last, not 3",
                  (unsigned long long)cr.pc, cr.n, i, (unsigned long long)(cr.at[i].first - cr.at[i - 1].first));
        if (i + 1 < cr.at.size() && cr.at[i].second != lanes_)
          k_.fail("dec remtwo: pc %#llx, a crack of %u uops: placement %zu filled %u lanes, not %u",
                  (unsigned long long)cr.pc, cr.n, i, cr.at[i].second, lanes_);
      }
    }
    if (finished && !checked)
      k_.fail("dec remtwo: no crack wider than CCV_DEC_LANES=%u ran", lanes_);
    if (core_.stats().c1_rem2 != rems)
      k_.fail("dec remtwo: c1_rem2 is %llu, not the %llu remainders",
              (unsigned long long)core_.stats().c1_rem2, (unsigned long long)rems);
  }

private:
  /// A crack wider than CCV_DEC_LANES: its uop count and, per cycle it
  /// sent in, how many (the remtwo check's record).
  struct Crack {
    unsigned n = 0;
    uint64_t pc = 0;
    std::vector<std::pair<uint64_t, unsigned>> at;
  };

  static unsigned lanesKnob() {
    const char *v = std::getenv("CCV_DEC_LANES");
    return v ? unsigned(std::strtoul(v, nullptr, 10)) : 0u;
  }

  /// An instruction from its landing to its entry's free: what it landed
  /// with, and its uops once decoded.
  struct Held {
    Receiver::Msg msg;
    std::vector<decw::Uop> uops;
  };

  static D::Config config() {
    D::Config c;
    if (const char *v = std::getenv("CCV_DEC_SEL"))
      c.sel = std::string(v) == "oldest" ? D::Sel::Oldest : D::Sel::RR;
    if (const char *v = std::getenv("CCV_DEC_HEADS"))
      c.heads = unsigned(std::strtoul(v, nullptr, 10));
    if (const char *v = std::getenv("CCV_DEC_C1"))
      c.c1 = std::string(v) == "relief" ? 2u : std::string(v) == "1" ? 1u : 0u;
    if (const char *v = std::getenv("CCV_DEC_C1_PARTS"))
      c.c1_parts = unsigned(std::strtoul(v, nullptr, 10));
    if (const char *v = std::getenv("CCV_DEC_WALK"))
      c.walk = std::string(v) == "b2" ? 2u : std::string(v) == "b1" ? 1u : std::string(v) == "beta" ? 3u : 0u;
    return c;
  }

  // ---- the kill ------------------------------------------------------------
  void onKill(uint32_t mask, unsigned epoch) override { kill_ = D::Kill{mask, epoch}; }
  bool killQuiet(uint32_t) const override { return ack_; }
  bool busy() const override { return !core_.idle(); }

  // ---- decode --------------------------------------------------------------
  /// X: the core asks for an instruction's shape the cycle it decodes it.
  D::Shape shape(const D::Arrival &a) {
    Held &h = held_.at(a.tag);
    D::Shape s;
    h.uops = decode(h.msg, s);
    if (h.uops.size() != s.n)
      k_.fail("dec: decode made %zu uops for a shape of %u", h.uops.size(), s.n);
    return s;
  }

  /// The fault uop (D11 (9)): warp_id, fetch_epoch, pc, group_mask, ilen and
  /// cause kept, every other field zero; on an F-FETCH imm[15:0] is
  /// instr[15:0], FET's VA[47:32], which OOE joins to pc for the fault's
  /// address (D12 (9), OA 682). As many identical uops as FET counted slots.
  std::vector<decw::Uop> faultUops(const Bits &f, unsigned cause, unsigned slots, D::Shape &s) {
    const Ch &c = ch();
    Bits u = msgOf(c.dec_ooe);
    put(u, c.dec_ooe, "warp_id", get(f, c.fet_dec, "warp_id"));
    put(u, c.dec_ooe, "fetch_epoch", get(f, c.fet_dec, "fetch_epoch"));
    put(u, c.dec_ooe, "pc", get(f, c.fet_dec, "pc"));
    put(u, c.dec_ooe, "group_mask", get(f, c.fet_dec, "group_mask"));
    put(u, c.dec_ooe, "ilen", get(f, c.fet_dec, "length"));
    put(u, c.dec_ooe, "cause", cause);
    if (cause == kFaultFetch) put(u, c.dec_ooe, "imm", get(f, c.fet_dec, "instr") & 0xffffu);
    s = D::Shape{slots ? slots : 1, false, true};
    return std::vector<decw::Uop>(s.n, decw::Uop{u, 0});
  }

  std::vector<decw::Uop> decode(const Receiver::Msg &m, D::Shape &s) {
    const Ch &c = ch();
    const Bits &f = m.payload;
    // Fetch beats illegal (D11 (9)). FET counts a word it could not fetch
    // as one slot.
    if (get(f, c.fet_dec, "fetch_fault")) return faultUops(f, kFaultFetch, 1, s);
    const unsigned len = 2 * (unsigned(get(f, c.fet_dec, "length")) + 1);
    const decw::Decoded d = decw::decodeWord(get(f, c.fet_dec, "instr"), len, k_.brk);
    // HOST WRAPPER, NOT DEC (D12 (18), TI-867): a wrong-path word whose row
    // wrongPathRow refuses (wrongPathRefused, stub.h, the test the stub
    // calls) goes on as F-ILLEGAL, until stage 4 lets the rows' stubs carry
    // it; then this goes. The class is the oracle's (the uid); dec_core
    // never sees it. D12 (20) (FI-18 (a), TI-893): as many fault uops as FET
    // counted slots for the word, D11 (9)'s form, so OOE returns every credit
    // FET charged; the count is slotsOfWord (stub.h, EI-15 (2), TI-894), the
    // one count fetchWrong charges and the DEC stub pads to. wp-unpadded
    // sends one (the leak FI-18 found: atomkill's demotion waits on the lost
    // credit forever).
    if (!rec(m.tid, "dec") && wrongPathRefused(m.tid, get(f, c.fet_dec, "instr"))) {
      k_.hit("wrong_path_refused");
      const unsigned n = k_.brk == "wp-unpadded" ? 1u : slotsOfWord(get(f, c.fet_dec, "instr"), len);
      if (n > 1) k_.hit("wrong_path_fault_padded");
      return faultUops(f, kFaultIllegal, n, s);
    }
    // Checks only: a wrong-path word has no record (D12 (10)).
    if (const Record *r = rec(m.tid, "dec"))
      for (const std::string &e : decw::checkAgainst(d, *r)) k_.fail("%s", e.c_str());
    else if (wrongPath(m.tid))
      // The host's coverage, the stub's bins (TI-860): what DEC made of a
      // wrong-path word. Counted only; the class decides nothing.
      k_.hit(d.op ? "wrong_path_decoded" : d.unclaimed ? "wrong_path_unclaimed" : "wrong_path_illegal");
    // F-ILLEGAL (D12 (2), D11 (9)): as many fault uops as FET's predecode
    // charged (FA on EI-15 (4)): a word that matches a row and breaks its
    // length or an operand range has the row's slots, since FET checks
    // neither; one for a word that matches no row (d.slots; the decoder's
    // ill-unpadded control sends one).
    if (!d.op) {
      k_.hit("dec_illegal");
      if (d.range) k_.hit("dec_illegal_range");
      if (d.unclaimed) k_.hit("dec_illegal_unclaimed");
      if (d.slots > 1) k_.hit("dec_illegal_padded");
      return faultUops(f, kFaultIllegal, d.slots, s);
    }
    decw::Built b = decw::buildUops(d, f, c);
    for (const std::string &e : b.errs) k_.fail("%s", e.c_str());
    s = D::Shape{unsigned(b.uops.size()), b.pair, false};
    return std::move(b.uops);
  }

  // ---- the cycle -----------------------------------------------------------
  void work() override {
    const Ch &c = ch();
    if (!armed_) {
      armed_ = true;
      creditAtRelease(c.fet_dec);   // D11 (7): the credit is the buffer entry
      // The remtwo microtest's control (FA rev 259 on EI-52):
      // CCV_DEC_BREAK=c1-rem1, the one-cycle wait, which its end-of-run
      // check must catch in both hosts. Only this break of the core's
      // reaches the skeleton, by DEC's own knob, not the skeleton's --break.
      if (const char *v = std::getenv("CCV_DEC_BREAK"); v && std::string(v) == "c1-rem1")
        core_.brk = "c1-rem1";
    }
    D::In in;
    in.kill_valid = member(fab("kill_valid")) && fabIn("kill_valid") != 0;
    in.kill = kill_;
    kill_.reset();
    // Every slot taken as it lands, in slot order: a stream's two slots are
    // program-ordered (slot_attrs ordering slot_group).
    for (unsigned s = 0; s != kChans[c.fet_dec].rate; ++s)
      while (has(c.fet_dec, s)) {
        Receiver::Msg m = take(c.fet_dec, s);
        D::Arrival a;
        a.slot = s;
        a.tier1 = unsigned(get(m.payload, c.fet_dec, "tier1_id"));
        a.warp = unsigned(get(m.payload, c.fet_dec, "warp_id"));
        a.epoch = unsigned(get(m.payload, c.fet_dec, "fetch_epoch"));
        a.tag = next_++;
        held_[a.tag] = Held{m, {}};
        in.arrivals.push_back(a);
      }
    for (unsigned s = 0; s != D::kOut; ++s) {
      in.cred[s] = credits(c.dec_ooe, s);
      if (lanes_ && s >= lanes_) in.cred[s] = 0;   // CCV_DEC_LANES: withheld (EI-28)
      if (!in.cred[s] && !core_.idle()) ++zero_cred_[s];
    }

    const D::Out out = core_.cycle(now_, in);
    for (; reported_ < core_.failures().size(); ++reported_)
      k_.fail("%s", core_.failures()[reported_].c_str());

    for (const D::Send &s : out.sends) {
      const Held &h = held_.at(s.tag);
      if (!can(c.dec_ooe, s.slot)) {
        k_.fail("dec: the core sent on ccv_dec_ooe_uop slot %u, which cannot take it "
                "(E never holds: D11 (5))", s.slot);
        continue;
      }
      const decw::Uop &u = h.uops.at(s.uop);
      send(c.dec_ooe, s.slot, u.bits, h.msg.tid | uint64_t(u.sub) << kUidSubLsb);
      if (lanes_ && h.uops.size() > lanes_) {
        Crack &k = cracks_[s.tag];
        k.n = unsigned(h.uops.size());
        k.pc = get(h.msg.payload, c.fet_dec, "pc");
        if (k.at.empty() || k.at.back().first != now_) k.at.push_back({now_, 0u});
        ++k.at.back().second;
      }
    }
    for (unsigned k = 0; k != D::kIn; ++k)
      for (unsigned r = 0; r != out.release[k]; ++r) release(c.fet_dec, k);
    for (uint64_t t : out.freed) held_.erase(t);
    for (uint64_t t : out.dropped) held_.erase(t);
    ack_ = out.ack;
    hits(core_.stats());
  }

  /// The core's bins, as the kernel's coverage counts them: each counter's
  /// growth this cycle is one hit.
  void hits(const D::Stats &st) {
    auto bin = [&](uint64_t now, uint64_t &was, const char *name) {
      for (; was < now; ++was) k_.hit(name);
    };
    bin(st.no_credit_head, seen_.no_credit_head, "dec_no_credit_head");
    bin(st.wait_beside, seen_.wait_beside, "dec_wait_beside");
    bin(st.pair_wait, seen_.pair_wait, "dec_pair_wait");
    bin(st.singles_held, seen_.singles_held, "dec_singles_held");
    bin(st.crack_split, seen_.crack_split, "dec_crack_split");
    bin(st.epoch_change, seen_.epoch_change, "dec_epoch_change");
    bin(st.held_drops, seen_.held_drops, "dec_held_drop");
    bin(st.kill_drops, seen_.kill_drops, "dec_kill_drop");
    bin(st.kill_pair_half, seen_.kill_pair_half, "dec_kill_pair_half");
    bin(st.kill_mid_crack, seen_.kill_mid_crack, "dec_kill_mid_crack");
    bin(st.warp_borrow, seen_.warp_borrow, "dec_warp_borrow");
  }

  D::Core core_;
  std::map<uint64_t, Held> held_;
  std::optional<D::Kill> kill_;
  uint64_t next_ = 1;
  bool armed_ = false, ack_ = false;
  size_t reported_ = 0;
  D::Stats seen_;
  std::array<uint64_t, D::kOut> zero_cred_{};
  const unsigned lanes_ = lanesKnob();   ///< CCV_DEC_LANES; 0: every lane as credited
  std::map<uint64_t, Crack> cracks_;
};

}  // namespace

std::unique_ptr<Block> makeDecModel(int inst, Kernel &k) { return std::make_unique<DecModel>(inst, k); }

}  // namespace skel
}  // namespace ccv
