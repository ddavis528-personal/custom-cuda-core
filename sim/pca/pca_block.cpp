//===-- pca_block.cpp - the PCA model at the swap boundary ----------------===//
//
// Unpacks PCA's channels into pca::Core's structs and packs its outputs
// back, and nothing else: the core holds every structure, timing and
// decision. Reads only PCA's own receivers and writes only its own senders
// (stub.h); the oracle is consulted for checks, never for decisions.
//
// What lives here rather than in the core:
//   - the frame: the core runs a cycle ahead on a copy, so each output it
//     decides in cycle t is sent in t-1 and on the wire in t, as the RTL's
//     (work(), the look-ahead; TI-827 (c), test/pca/run-svh.sh);
//   - the row and divergence receivers as the storage behind the core's
//     receive buffer and staging slot: a message stays in its receiver until
//     the core takes it, so its credit returns when the tab returns it
//     (holdsBack); a command is taken off the wire the cycle it lands and
//     credited there, as the RTL's ccr (creditAtLanding), and waits in cmds_;
//   - the trace identity of FET's message, carried to the restore's
//     ccv_pca_fet_mig (class instr, the warp's retirement boundary);
//   - the kill: the stub base's kill_valid and mask, passed to the core, and
//     the ack once the core is quiet (killQuiet);
//   - the testbench hooks: Kernel::parked as the record of what PCA holds,
//     coverage bins, check failures;
//   - CCV_PCA_ECC_INJECT, CCV_PCA_CE_THRESHOLD, CCV_PCA_EVLOG (the core's
//     events, one a line, with PCA_TAKE_CMD at the core's take and
//     PCA_SEND_ROW/DIV/DONE at each send, the skeleton's cycle) and CCV_PCA_STATS (its counters and the restore
//     times, as JSON);
//   - CCV_PCA_RESTORE_BOUND: each restore's first valid to last credit,
//     checked (default the param, 80; WA re:TI-703; 0 off).
//
// The credit loop follows PCA's sending end's declared form (params/links.json
// credit_form, pca_rcu_mig@pca; WA re:PI-15, TI-781): COMB, a credit spent
// the cycle it lands (Sender::creditLanding), the 8-cycle loop; with no entry,
// the skeleton's REG_LATE, 9. CCV_PCA_STATS names the mode.
//
// Wired by TI (PI-1, TI-754): CCV_PCA_IMPL=model selects this model through
// makePca; the stub stays the default until the model passes M0.
//===----------------------------------------------------------------------===//
#include "stub.h"
#include "pca_core.h"

#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <map>
#include <memory>
#include <string>

namespace ccv {
namespace skel {
namespace {

namespace P = ccv::pca;

class PcaModel : public Stub, P::Hooks {
public:
  PcaModel(int inst, Kernel &k) : Stub(inst, k), core_(config(k), *this) {
    const Ch &c = ch();
    // Rows, divergence state and commands wait in their receivers until the
    // core takes them: that is when their credits return (Flows, Demotion).
    holdsBack(c.rcu_pca);
    holdsBack(c.fet_pca);
    holdsBack(c.rau_pca_mig);
    if (const char *p = std::getenv("CCV_PCA_EVLOG")) evlog_ = std::fopen(p, "w");
  }
  ~PcaModel() override {
    if (evlog_) std::fclose(evlog_);
    const char *path = std::getenv("CCV_PCA_STATS");
    if (!path || !*path) return;
    FILE *f = std::fopen(path, "w");
    if (!f) return;
    const P::Core::Stats &s = core_.stats();
    std::fprintf(f, "{\n  \"kernel\": \"%s\",\n  \"cycles\": %llu,\n  \"credit_loop\": \"%s\",\n  \"counters\": {\n",
                 k_.name.c_str(), (unsigned long long)now_, cfg_.comb ? "COMB" : "REG_LATE");
    const std::pair<const char *, uint64_t> c[] = {
        {"saves", s.saves}, {"restores", s.restores}, {"ce", s.ce}, {"ue", s.ue},
        {"bank_stall", s.bank_stall}, {"restore_bank_turn", s.restore_bank_turn},
        {"rows_written", s.rows_written}, {"rows_sent", s.rows_sent}, {"dead_rows", s.dead_rows},
        {"idle_cycles", s.idle_cycles}, {"max_write_wait", s.max_write_wait}, {"max_kill_ack", s.max_kill_ack}, {"max_row_gap", s.max_row_gap}};
    for (const auto &e : c) std::fprintf(f, "    \"%s\": %llu,\n", e.first, (unsigned long long)e.second);
    auto list = [&](const char *n, const std::vector<unsigned> &v, bool last) {
      std::fprintf(f, "    \"%s\": [", n);
      for (size_t i = 0; i != v.size(); ++i) std::fprintf(f, "%s%u", i ? ", " : "", v[i]);
      std::fprintf(f, "]%s\n", last ? "" : ",");
    };
    list("cmd_to_done", s.cmd_to_done, false);
    list("valid_to_credit", s.valid_to_credit, true);
    std::fprintf(f, "  }\n}\n");
    std::fclose(f);
  }
  const char *kind() const override { return "pca"; }

private:
  P::Config cfg_;

  P::Config config(Kernel &k) {
    P::Config c;
    c.brk = k.brk;
    // <nth park>:<row>:<bit>[:<bit2>] (TI-704 (a)): the ranges are the
    // parser's; the slice rule is the core's.
    if (const char *s = std::getenv("CCV_PCA_ECC_INJECT")) {
      long n = -1;
      unsigned r = 0, b = 0, b2 = 0;
      const int got = std::sscanf(s, "%ld:%u:%u:%u", &n, &r, &b, &b2);
      if (got < 3 || n < 0 || r >= P::kRows || b >= 1024 || (got == 4 && b2 >= 1024)) {
        std::fprintf(stderr, "pca: CCV_PCA_ECC_INJECT=%s is not <nth park>:<row 0-16>:<bit 0-1023>[:<bit2>]\n", s);
        std::abort();
      }
      c.inject_park = n;
      c.inject_row = r;
      c.inject_bit = b;
      c.inject_bit2 = b2;
      c.inject_two = got == 4;
    }
    if (const char *s = std::getenv("CCV_PCA_CE_THRESHOLD")) c.ce_threshold = unsigned(std::atoi(s));
    // R5 (WA re:PI-16 (3)), on by default; CCV_PCA_R5=0 turns it off.
    if (const char *s = std::getenv("CCV_PCA_R5")) c.r5 = std::atoi(s) != 0;
    // R1's receive stage (WA re:PI-23 (1)), on by default; CCV_PCA_RX=0 turns it off.
    if (const char *s = std::getenv("CCV_PCA_RX")) c.rx = std::atoi(s) != 0;
    // R11 (PI-25): a row-16 close's done a cycle later. The RTL has it in
    // eng_tb's frame, which the look-ahead (work()) puts the skeleton in, so
    // it is on here; CCV_PCA_R11=0 turns it off.
    c.r11 = true;
    if (const char *s = std::getenv("CCV_PCA_R11")) c.r11 = std::atoi(s) != 0;
    // CCV_PCA_RESTORE_BOUND (WA re:TI-703; TI-777's param, 80 at K = 4); the
    // environment overrides it (0 off).
    c.restore_bound = P::kRestoreBound;
    if (const char *s = std::getenv("CCV_PCA_RESTORE_BOUND")) c.restore_bound = unsigned(std::atoi(s));
    // The restore credit loop: the form declared for PCA's sending end (the
    // block's Sender is wired after this; work() checks it agrees).
    c.comb = kChanCombSend[ch().pca_rcu];
    // The row stream's check counts RCU's credits on the skeleton's loop.
    c.row_loop = 9;
    cfg_ = c;
    return c;
  }

  // ---- hooks --------------------------------------------------------------------
  void fail(const std::string &m) override {
    if (!mute_) k_.fail("%s", m.c_str());
  }
  void event(const P::Event &e) override {
    if (evlog_ && !mute_) std::fprintf(evlog_, "%llu %s %u %u %u\n", (unsigned long long)e.t, P::evName(e.ev), e.a, e.b, e.c);
  }
  void hit(const char *bin) override {
    if (!mute_) k_.hit(bin);
  }

  // ---- the kill ----------------------------------------------------------------------
  void onKill(uint32_t mask, unsigned epoch) override {
    kill_ = P::Kill{mask, epoch};
    for (unsigned b = 0; b != 32; ++b)
      if (mask >> b & 1u) div_rec_.erase(b);   // its record's open beats drop with its rows (PI-31)
  }
  // The ack is a flop's, as the RTL's (ack_q): the core's quiet after its
  // real step t is that flop's next state, and the ack fabric driven in t is
  // on the wire in t + 1, where the RTL's flop shows it. Not the look-ahead's
  // (that is a cycle early).
  bool killQuiet(uint32_t) const override { return core_.killQuiet(); }
  bool busy() const override {
    return core_.busy() || !cmds_.empty();
  }
  /// FA-8 (TI-917): the core takes and sends the divergence state a beat at a
  /// time (its in.div and out.div carry the beat's index and its bits at
  /// their place in the whole state). The beats wait in ccv_fet_pca_mig's
  /// receiver until the core takes each, as the whole state did (R10).
  /// A beat's bits, at their place in the whole state.
  static P::Div divOfBeat(const Bits &m, unsigned chan, unsigned beat) {
    P::Div d{};
    const Bits b = migBeatData(m, chan);
    for (unsigned k = 0; k != b.size(); ++k) {
      const unsigned at = beat * ccv::kWMigBeat + k;
      if (at < P::kDivBits && b.bit(k)) d[at / 64] |= 1ull << (at % 64);
    }
    return d;
  }
  /// The record of the state PCA holds, for the end-of-run check (never a
  /// decision): each warp's beats gathered in order as the core takes them,
  /// unpacked at the last. A kill drops a warp's open record.
  struct DivRec { Bits packed{ccv::mig::kBeats * ccv::kWMigBeat}; unsigned next = 0; };
  std::map<unsigned, DivRec> div_rec_;

  // ---- ports ---------------------------------------------------------------------------
  Receiver &own(unsigned chan) {
    for (const In &i : ins)
      if (i.ci->chan == chan && i.slot == 0) return *i.rx;
    std::fprintf(stderr, "pca: no input %s\n", kChans[chan].name);
    std::abort();
  }
  Sender *sender(unsigned chan) {
    for (const Out &o : outs)
      if (o.ci->chan == chan && o.slot == 0) return o.tx;
    return nullptr;
  }
  static P::Div divOf(const Bits &m, unsigned chan) {
    P::Div d{};
    const unsigned n = kChans[chan].bits;
    for (unsigned k = 0; k != n; ++k)
      if (m.bit(k)) d[k / 64] |= 1ull << (k % 64);
    return d;
  }

  // ---- the look-ahead (the svh frame, TI-827 (c)) ------------------------------------
  // The core runs in the RTL's frame (eng_tb's, under which pca_eng is
  // proven against it): an output it decides in cycle t is on the wire in t,
  // and it counts a credit the cycle after the credit's wire. The skeleton's
  // Stub::send in t puts the valid on the wire in t+1. So each skeleton
  // cycle t runs two core cycles:
  //   - the real step, core cycle t: this cycle's landings (their wire is
  //     t), the kill on the wire in t, and the credit view saved in t-1; its
  //     takes return credits, and its outputs must be the ones sent in t-1;
  //   - the look-ahead, core cycle t+1 on a copy, with no new landings and
  //     this cycle's credit view: its outputs are sent now, on the wire in
  //     t+1, as the RTL's are. A look-ahead output that a landing in t+1
  //     would have changed fails the real step's check next cycle.
  struct View {
    unsigned rcu_cred = P::kDepth;
    bool rcu_landing = false, fet_can = true, done_can = true, err_can = true;
  };
  View viewNow() {
    const Ch &c = ch();
    static const unsigned cru_err = chanId("ccv_pca_cru_err");
    View v;
    v.rcu_cred = rcu_tx_ ? rcu_tx_->credits() : 0;
    v.rcu_landing = rcu_tx_ && rcu_tx_->creditLanding();
    v.fet_can = can(c.pca_fet, 0);
    v.done_can = can(c.pca_done, 0);
    v.err_can = err_tx_ ? can(cru_err, 0) : false;
    return v;
  }
  /// The core's inputs at core cycle `at` from the receivers as they stand:
  /// a message is new when it arrived in `at` (none does in the look-ahead).
  P::In inputs(uint64_t at, const View &v) {
    const Ch &c = ch();
    P::In in;
    if (!cmds_.empty()) {
      const Bits &m = cmds_.front().payload;
      in.cmd = P::Cmd{unsigned(get(m, c.rau_pca_mig, "warp_id")), unsigned(get(m, c.rau_pca_mig, "direction")),
                      unsigned(get(m, c.rau_pca_mig, "pca_place"))};
    }
    for (size_t i = 1; i < cmds_.size(); ++i) in.cmd_warps |= 1u << (get(cmds_[i].payload, c.rau_pca_mig, "warp_id") & 31);
    Receiver &rrow = own(c.rcu_pca);
    const unsigned dl = field(c.rcu_pca, "row_data").lsb;
    for (size_t i = 1; i < rrow.size(); ++i) in.row_warps |= 1u << (get(rrow.at(i).payload, c.rcu_pca, "warp_id") & 31);
    for (size_t i = 0; i < rrow.size(); ++i)
      if (rrow.at(i).arrived == at)
        in.row_land = P::RowLand{unsigned(get(rrow.at(i).payload, c.rcu_pca, "warp_id")),
                                 unsigned(get(rrow.at(i).payload, c.rcu_pca, "mig_row"))};
    if (!rrow.empty()) {
      const Bits &m = rrow.front().payload;
      P::RowMsg r;
      r.warp = unsigned(get(m, c.rcu_pca, "warp_id"));
      r.row = unsigned(get(m, c.rcu_pca, "mig_row"));
      for (unsigned l = 0; l != P::kLanes; ++l) r.data[l] = uint32_t(m.get(dl + 32 * l, 32));
      in.row = r;
      in.row_new = rrow.front().arrived == at;
    }
    Receiver &rdiv = own(c.fet_pca);
    for (size_t i = 1; i < rdiv.size(); ++i) in.div_warps |= 1u << (get(rdiv.at(i).payload, c.fet_pca, "warp_id") & 31);
    if (!rdiv.empty()) {
      const Bits &m = rdiv.front().payload;
      const unsigned b = unsigned(get(m, c.fet_pca, "mig_beat_idx"));
      in.div = P::DivMsg{unsigned(get(m, c.fet_pca, "warp_id")), divOfBeat(m, c.fet_pca, b), b};
    }
    in.rcu_cred = v.rcu_cred;
    in.rcu_cred_landing = v.rcu_landing;
    in.fet_can = v.fet_can;
    in.done_can = v.done_can;
    in.err_can = v.err_can;
    return in;
  }
  static bool same(const P::Out &a, const P::Out &b) {
    auto row = [](const std::optional<P::RowMsg> &x, const std::optional<P::RowMsg> &y) {
      return !x == !y && (!x || (x->warp == y->warp && x->row == y->row && x->data == y->data && x->ue == y->ue));
    };
    auto div = [](const std::optional<P::DivMsg> &x, const std::optional<P::DivMsg> &y) {
      return !x == !y && (!x || (x->warp == y->warp && x->beat == y->beat && x->bits == y->bits));
    };
    auto done = [](const std::optional<P::Done> &x, const std::optional<P::Done> &y) {
      return !x == !y && (!x || (x->warp == y->warp && x->dir == y->dir && x->ue == y->ue));
    };
    auto err = [](const std::optional<P::Err> &x, const std::optional<P::Err> &y) {
      return !x == !y && (!x || (x->warp == y->warp && x->ue == y->ue && x->ce_alert == y->ce_alert));
    };
    return row(a.row, b.row) && div(a.div, b.div) && done(a.done, b.done) && err(a.err, b.err);
  }

  void work() override {
    const Ch &c = ch();
    static const unsigned cru_err = chanId("ccv_pca_cru_err");
    if (!armed_) {
      armed_ = true;
      err_tx_ = sender(cru_err);
      rcu_tx_ = sender(c.pca_rcu);
      if (rcu_tx_ && rcu_tx_->comb() != cfg_.comb)
        k_.fail("pca: ccv_pca_rcu_mig's sender is %s, the model's loop %s", rcu_tx_->comb() ? "COMB" : "REG",
                cfg_.comb ? "COMB" : "REG_LATE");
      // The command's credit goes from the flop of its valid (the RTL's
      // ccr, pca_eng): each command is taken off the wire the cycle it lands
      // into cmds_, the RTL's receive slot and queue, where the core takes it.
      creditAtLanding(c.rau_pca_mig);
      view_ = viewNow();
    }
    for (Receiver &rcmd = own(c.rau_pca_mig); !rcmd.empty();) cmds_.push_back(take(c.rau_pca_mig, 0));
    // The real step: core cycle now_.
    P::In in = inputs(now_, view_);
    in.kill_valid = member(fab("kill_valid")) && fabIn("kill_valid") != 0;
    in.kill = kill_;
    kill_.reset();
    P::Out out;
    core_.cycle(now_, in, out);
    if (!same(out, ahead_))
      k_.fail("pca: core cycle %llu's outputs differ from its look-ahead's, sent in cycle %llu: an output "
              "that depends on a message landing in its own cycle",
              (unsigned long long)now_, (unsigned long long)(now_ - 1));
    if (evlog_ && out.take_cmd && in.cmd)
      std::fprintf(evlog_, "%llu PCA_TAKE_CMD %u %u 0\n", (unsigned long long)now_, in.cmd->warp, in.cmd->dir);
    const unsigned dl = field(c.rcu_pca, "row_data").lsb;
    if (out.take_cmd) cmds_.pop_front();
    if (out.take_row) {
      const Receiver::Msg m = take(c.rcu_pca, 0);
      const unsigned w = unsigned(get(m.payload, c.rcu_pca, "warp_id"));
      // The record of what PCA holds, for the end-of-run check (not read by a
      // block), keyed by the warp's oracle, as every lifetime record is
      // (WI-26 (1), TI-713): a reused context runs another warp.
      if (!out.drop_row) {
        std::array<uint32_t, kLanes> row{};
        for (unsigned l = 0; l != kLanes; ++l) row[l] = uint32_t(m.payload.get(dl + 32 * l, 32));
        k_.parked[k_.orcIdx(w)].rows[unsigned(get(m.payload, c.rcu_pca, "mig_row"))] = row;
      }
    }
    if (out.take_div) {   // a beat taken: its credit returns (R10)
      const Receiver::Msg mm = take(c.fet_pca, 0);
      const unsigned w = unsigned(get(mm.payload, c.fet_pca, "warp_id"));
      const unsigned b = unsigned(get(mm.payload, c.fet_pca, "mig_beat_idx"));
      div_tid_[w] = mm.tid;
      DivRec &r = div_rec_[w];
      if (b == 0) r = DivRec{};
      if (b == r.next) {   // out of order is the core's to refuse; the record skips it
        const Bits d = migBeatData(mm.payload, c.fet_pca);
        for (unsigned k = 0; k != d.size(); ++k) r.packed.setBit(b * ccv::kWMigBeat + k, d.bit(k));
        if (++r.next == ccv::mig::kBeats) {
          const ccv::mig::State st = ccv::mig::unpack(r.packed);
          for (unsigned l = 0; l != kLanes; ++l)
            k_.parked[k_.orcIdx(w)].lane_pc[l] = st.pc_upper << ccv::kWPcWindow | st.lane_pc[l] << 1;
          div_rec_.erase(w);
        }
      }
    }

    // The look-ahead: core cycle now_ + 1 on a copy, its hooks muted (the
    // real step reports the same cycle's events next cycle). An idle core
    // with nothing in its receivers and no kill sends nothing, so it is not
    // copied; the real step's check holds that too.
    view_ = viewNow();
    if (!core_.busy() && core_.killQuiet() && cmds_.empty() && own(c.rcu_pca).empty() && own(c.fet_pca).empty()) {
      ahead_ = P::Out{};
    } else {
      P::Core spec = core_;
      P::Out o;
      mute_ = true;
      spec.cycle(now_ + 1, inputs(now_ + 1, view_), o);
      mute_ = false;
      ahead_ = o;
    }
    sendAhead(ahead_);
  }

  /// Send the look-ahead's outputs (core cycle now_ + 1) in skeleton cycle now_.
  void sendAhead(const P::Out &out) {
    const Ch &c = ch();
    static const unsigned cru_err = chanId("ccv_pca_cru_err");
    const unsigned dl = field(c.rcu_pca, "row_data").lsb;
    if (evlog_) {
      if (out.row) std::fprintf(evlog_, "%llu PCA_SEND_ROW %u %u 0\n", (unsigned long long)now_, out.row->warp, out.row->row);
      if (out.div && out.div->beat == 0)   // a state's first beat, as pca_stats counts states
        std::fprintf(evlog_, "%llu PCA_SEND_DIV %u 0 0\n", (unsigned long long)now_, out.div->warp);
      if (out.done) std::fprintf(evlog_, "%llu PCA_SEND_DONE %u %u 0\n", (unsigned long long)now_, out.done->warp, out.done->dir);
    }
    if (out.row) {
      if (!can(c.pca_rcu, 0)) k_.fail("pca: the model sent a row with no credit on ccv_pca_rcu_mig");
      Bits m = msgOf(c.pca_rcu);
      put(m, c.pca_rcu, "warp_id", out.row->warp);
      // Control pca-row-order (the stub's, kept for the model): the GPR rows
      // renumbered last to first, so RCU writes each into another register's
      // row; the predicate row keeps its number.
      const unsigned gprs = P::kLastRow;
      const bool flip = k_.brk == "pca-row-order" && out.row->row < gprs;
      put(m, c.pca_rcu, "mig_row", flip ? gprs - 1 - out.row->row : out.row->row);
      for (unsigned l = 0; l != P::kLanes; ++l) m.set(dl + 32 * l, 32, out.row->data[l]);
      send(c.pca_rcu, 0, m, makeUid(IdClass::kNone, 0));
      // The restore's ue record (RI-87; kernel.h's ue_rows), by oracle: fresh
      // at its row 0, which comes first (a restore's rows go in order) and
      // after its direction-1 command, so no row of it is marked before; a
      // row sent as read with a ue (F3) sets its bit, and RCU's restore
      // check skips it.
      Kernel::Parked &pk = k_.parked[k_.orcIdx(out.row->warp)];
      if (out.row->row == 0) pk.ue_rows = 0;
      if (out.row->ue) pk.ue_rows |= 1u << out.row->row;
    }
    if (out.div) {   // one beat of the restore's state, a credit each (FA-8)
      if (!can(c.pca_fet, 0)) k_.fail("pca: the model sent a divergence beat with no credit on ccv_pca_fet_mig");
      Bits packed(ccv::mig::kBeats * ccv::kWMigBeat);
      for (unsigned k = 0; k != ccv::mig::kStateW; ++k) packed.setBit(k, (out.div->bits[k / 64] >> (k % 64)) & 1u);
      send(c.pca_fet, 0, migBeatMsg(c.pca_fet, out.div->warp, out.div->beat, packed), div_tid_[out.div->warp]);
    }
    if (out.done) {
      Bits d = msgOf(c.pca_done);
      put(d, c.pca_done, "warp_id", out.done->warp);
      put(d, c.pca_done, "direction", out.done->dir);
      if (out.done->ue) put(d, c.pca_done, "ue", 1);
      send(c.pca_done, 0, d, makeUid(IdClass::kNone, 0));
    }
    if (out.err && err_tx_) {
      Bits e = msgOf(cru_err);
      put(e, cru_err, "ue", out.err->ue);
      put(e, cru_err, "ce_alert", out.err->ce_alert);
      put(e, cru_err, "warp_id", out.err->warp);
      send(cru_err, 0, e, makeUid(IdClass::kNone, 0));
    }
  }
  P::Core core_;
  View view_;                       ///< the credit view the look-ahead ran on
  P::Out ahead_;                    ///< its outputs, sent: the next real step's
  bool mute_ = false;               ///< the look-ahead runs: hooks off
  std::deque<Receiver::Msg> cmds_;  ///< commands taken off the wire, credited at landing
  FILE *evlog_ = nullptr;
  bool armed_ = false;
  Sender *err_tx_ = nullptr, *rcu_tx_ = nullptr;
  std::optional<P::Kill> kill_;
  std::map<unsigned, uint64_t> div_tid_;
};

} // namespace

/// The PCA model (sim/pca/), behind TI's makePca hook (task 118, PI-1).
std::unique_ptr<Block> makePcaModel(int inst, Kernel &k) { return std::make_unique<PcaModel>(inst, k); }

} // namespace skel
} // namespace ccv
