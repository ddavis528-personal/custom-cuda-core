//===-- pca_test.cpp - the PCA model's unit tests -------------------------===//
//
// Drives pca::Core directly with a bench that plays RAU (commands), RCU (the
// demotion's rows on credit, and the restore's credit loop with its idle-R
// spacing) and FET (divergence state; it takes on landing). Each test checks
// the PCA tab's cycles, a coverage bin, or a refusal that must fire. The
// bench's own checks are what RCU's round-trip and RAU's done checks are in
// the skeleton: every restored row equals what was demoted, and no done
// before its credits are home.
//
// Usage: build/pca/pca-test [-v]. Prints "pca-test: all passed" and exits 0,
// or names each failure and exits 1.
//===----------------------------------------------------------------------===//
#include "pca_core.h"

#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <functional>
#include <map>
#include <memory>
#include <random>
#include <set>
#include <string>
#include <vector>

using namespace ccv::pca;

namespace {

bool verbose = false;
int failures = 0;

Row pattern(unsigned w, unsigned r, unsigned salt = 0) {
  Row d{};
  for (unsigned l = 0; l != kLanes; ++l) d[l] = 0x5a000000u ^ (w << 20) ^ (r << 12) ^ (l << 4) ^ salt;
  return d;
}
Div divPattern(unsigned w) {
  Div d{};
  for (unsigned i = 0; i != d.size(); ++i) d[i] = 0xd1d0000000000000ull | uint64_t(w) << 8 | i;
  return d;
}

/// The bench: RAU, RCU and FET around one Core.
struct Bench : Hooks {
  Config cfg;
  Core core;
  uint64_t t = 0;
  std::vector<std::string> fails, bench_fails;
  std::set<std::string> bins;
  unsigned rx_warp_ = 0, rx_next_ = 0;   ///< RCU's restore order check
  std::vector<Event> evs;

  // RAU's commands: (landing cycle, command), in order.
  std::deque<std::pair<uint64_t, Cmd>> cmds;
  // RCU's demotion engine: rows to send, from a start cycle, on its credits.
  struct Dm { unsigned w; uint64_t start; unsigned next = 0; bool stop_at = false; unsigned stop = kRows; unsigned life = 0; };
  std::deque<Dm> dms;
  unsigned dm_cred = kDepth;
  unsigned dm_gap = 1;     ///< RCU sends a demotion row at most one in this many cycles (K form: up to 4)
  int64_t dm_last = -1000;
  std::deque<uint64_t> dm_cred_back;              // cycles a credit is usable at RCU again
  std::deque<std::pair<uint64_t, RowMsg>> rx_row;  // PCA's receiver: (payload cycle, row)
  std::deque<std::pair<uint64_t, DivMsg>> rx_div;
  // FET's sender on ccv_fet_pca_mig (R10, WA re:PI-18): states wanted from a
  // cycle, sent one a cycle on its credits, each credit back 2 cycles after
  // PCA takes the state (on the wire at t+1, spendable from t+2).
  unsigned fet_cred = kDepth;
  struct FetItem { uint64_t first; DivMsg second; unsigned life = 0; };   ///< life as Land's
  std::deque<FetItem> fet_q;
  std::deque<uint64_t> fet_cred_back;
  // FA-8's beats (TI-917; Config::beats): FET sends a state as that many
  // beats, one a cycle on its credits from the state's cycle, each beat a
  // credit, back 2 cycles after PCA takes it. The core takes each beat
  // as it lands. From the design's mask (K+2) no further beat of a masked
  // warp's state in flight goes: FET drops the rest, and the state never
  // lands (pca_eng's beat counter restarts on the mask, so every beat from
  // it on is a fresh state's beat 0). PCA's send: beat 0 as the state was,
  // the rest one a cycle fet_can allows; each warp's beats in order.
  std::optional<std::pair<unsigned, unsigned>> gb_now;   ///< this cycle's beat landing: warp, beat
  unsigned fet_cut = 0;                                  ///< states FET cut at a mask
  std::array<unsigned, kWarps> fo_next{};                ///< each warp's beat to FET next
  std::array<Div, kWarps> d_acc{};                       ///< each warp's beats written so far (D's trace)
  uint64_t fet_wait_max = 0;                     ///< longest a state waited at FET for a credit
  // ccv_pca_rcu_mig: PCA's credits and when each lands back.
  unsigned pca_cred = kDepth;
  struct Fly { uint64_t t; unsigned w; size_t idx; };
  std::deque<Fly> pca_fly;          // PCA's rows not yet credited back, oldest first
  uint32_t masked = 0;              // killed warps, from the mask to their next command
  uint32_t rcu_dead = 0;            // RCU pops a killed warp's rows dead, one a cycle (RA 185 (8))
  unsigned loop_d = 8;     ///< send to credit landing: COMB's loop is this, REG_LATE's one more
  unsigned spacing = 1;    ///< RCU writes at most one row in this many cycles (idle-R worst: 4)
  uint64_t last_land = 0;
  std::array<uint64_t, kWarps> last_row_at{};   ///< each warp's demotion's last row's landing (payload) cycle
  // The kill: kill_valid's cycles, with each one's mask and epoch.
  std::map<uint64_t, Kill> kills;
  bool ack = false;
  uint64_t ack_t = 0;
  unsigned ack_epoch = 0;   // the epoch the ack carries: the latest kill's
  uint32_t killed = 0;
  // What came out.
  struct Sent { uint64_t t; RowMsg r; };
  std::vector<Sent> rows_out;
  std::vector<std::pair<uint64_t, unsigned>> lands;   // each row's credit landing, and its warp
  /// Every credit of the warps in `mask` landed by t (in PCA's count from t + 1).
  bool homeFor(uint32_t mask, uint64_t by) const {
    for (auto &[l, w] : lands)
      if ((mask >> w & 1u) && l > by) return false;
    return true;
  }
  std::vector<std::pair<uint64_t, DivMsg>> divs_out;
  std::vector<std::pair<uint64_t, Done>> dones_out;
  std::vector<std::pair<uint64_t, Err>> errs_out;
  std::map<unsigned, std::array<Row, kRows>> truth;
  bool done_can = true, err_can = true, fet_can = true;
  // The dead mask's end (WA re:PI-26 (2)): no state of a killed lifetime
  // lands at or after its warp's next direction-0 command. A lifetime is a
  // warp's direction-0 command, counted from 1 as demote() queues them (0:
  // not known, as a test's own pushes); each landing (a row's payload cycle,
  // a state's cycle into PCA's slot) carries its lifetime's count.
  struct Land { uint64_t t; unsigned w, life; bool row; };
  std::deque<Land> land_q;
  std::array<unsigned, kWarps> queued0{}, taken0{}, dead_life{};
  unsigned dead_lands_late = 0;   ///< landings the assertion caught (the control's count)
  /// Commands of these warps held behind the receive slot's head until then.
  uint32_t hold_cmd_warps = 0;
  uint64_t hold_cmd_until = 0;

  /// pca_div's lockstep trace (test/pca/div_tb.cpp): each landing on its
  /// three inputs, the model's writes and drops, and Q8's copy as it moves.
  FILE *trace = nullptr;
  uint32_t tr_open = 0, tr_dead = 0;
  size_t tr_ev = 0;
  /// pca_eng's lockstep trace (test/pca/eng_tb.cpp): each landing on its
  /// inputs, and the model's SRAM accesses.
  FILE *rtrace = nullptr;
  size_t rtr_ev = 0;
  bool rtr_alert = false;
  explicit Bench(Config c = {}) : cfg(c), core(cfg, *this) {}

  void fail(const std::string &m) override {
    if (verbose) std::printf("    [model] %s\n", m.c_str());
    fails.push_back(m);
  }
  void event(const Event &e) override {
    evs.push_back(e);
    if (e.ev == Ev::Read && e.b == 0 && e.a < kWarps) row0_read[e.a] = e.t;
  }
  std::array<int64_t, kWarps> row0_read{};   ///< each warp's last row-0 read (FET (a)'s s)
  void hit(const char *b) override { bins.insert(b); }
  void benchFail(const std::string &m) {
    if (verbose) std::printf("    [bench] t=%llu %s\n", (unsigned long long)t, m.c_str());
    bench_fails.push_back(m);
  }

  // ---- stimulus -----------------------------------------------------------------
  void cmd(uint64_t at, unsigned w, unsigned dir, unsigned place) {
    cmds.push_back({at, Cmd{w, dir, place}});
    if (dir == 0) ++queued0[w];
  }
  /// A demotion as RAU sends it: the command to PCA landing at `at`, RCU's
  /// rows from `rows_at` and FET's state landing at `div_at`.
  void demote(unsigned w, unsigned place, uint64_t at, uint64_t rows_at, uint64_t div_at, unsigned salt = 0) {
    if (at != ~0ull) cmd(at, w, 0, place);
    const unsigned life = at != ~0ull ? queued0[w] : 0;
    dms.push_back(Dm{w, rows_at});
    dms.back().life = life;
    for (unsigned r = 0; r != kRows; ++r) truth[w][r] = pattern(w, r, salt);
    if (div_at != ~0ull) fetState(div_at, w, life);
  }
  /// FET's state for warp w from cycle `at`: its beats, in order.
  void fetState(uint64_t at, unsigned w, unsigned life = 0) {
    for (unsigned b = 0; b != std::max(cfg.beats, 1u); ++b)
      fet_q.push_back({at, DivMsg{w, divSlice(divPattern(w), b, cfg.beats), b}, life});
  }
  void restore(unsigned w, unsigned place, uint64_t at) { cmd(at, w, 1, place); }
  void kill(uint64_t kv, uint32_t mask, unsigned epoch) { kills[kv] = Kill{mask, epoch}; }
  /// t is K+1 to K+3 of some kill_valid at K (PI-26), K the cycle PCA's
  /// entry flop of kill_valid is high: the port's kill_valid + 1 (WA
  /// re:PI-31).
  bool inKillBubble(uint64_t at) const {
    for (uint64_t d = 2; d <= 4; ++d)
      if (at >= d && kills.count(at - d)) return true;
    return false;
  }

  // ---- one cycle -------------------------------------------------------------------
  void step() {
    In in;
    in.kill_valid = kills.count(t) != 0;
    if (t && kills.count(t - 1)) in.kill = kills[t - 1];
    if (!cmds.empty() && cmds.front().first <= t) in.cmd = cmds.front().second;
    for (size_t i = 1; i < cmds.size(); ++i)
      if (cmds[i].first <= t) in.cmd_warps |= 1u << cmds[i].second.warp;
    if (t < hold_cmd_until) in.cmd_warps |= hold_cmd_warps;
    for (size_t i = 1; i < rx_row.size(); ++i)
      if (rx_row[i].first <= t) in.row_warps |= 1u << rx_row[i].second.warp;
    if (!rx_row.empty() && rx_row.front().first <= t) {
      in.row = rx_row.front().second;
      in.row_new = rx_row.front().first == t;
    }
    for (auto &[at, r] : rx_row)
      if (at == t) in.row_land = RowLand{r.warp, r.row};
    for (auto it = fet_cred_back.begin(); it != fet_cred_back.end();)
      if (*it <= t) {
        it = fet_cred_back.erase(it);
        ++fet_cred;
      } else {
        ++it;
      }
    gb_now.reset();
    // FET cuts a state in flight at the design's mask: its later beats never go.
    if (!fet_q.empty() && fet_q.front().second.beat && t >= 2 && kills.count(t - 2) &&
        (kills[t - 2].mask >> fet_q.front().second.warp & 1u)) {
      ++fet_cut;
      while (!fet_q.empty() && fet_q.front().second.beat) fet_q.pop_front();
    }
    if (!fet_q.empty() && fet_q.front().first <= t && fet_cred) {
      const FetItem &f = fet_q.front();
      if (!f.second.beat) fet_wait_max = std::max(fet_wait_max, t - f.first);
      gb_now = std::make_pair(f.second.warp, f.second.beat);
      rx_div.push_back({t, f.second});
      if (f.life && f.second.beat + 1 >= std::max(cfg.beats, 1u)) land_q.push_back({t, f.second.warp, f.life, false});
      fet_q.pop_front();
      --fet_cred;
    }
    for (size_t i = 1; i < rx_div.size(); ++i)
      if (rx_div[i].first <= t) in.div_warps |= 1u << rx_div[i].second.warp;
    if (!rx_div.empty() && rx_div.front().first <= t) in.div = rx_div.front().second;
    // RCU writes the head row at most one in `spacing` cycles; a dead one
    // pops in a cycle. Credits land in order (RA 193).
    bool landing = false;
    if (!pca_fly.empty()) {
      const Fly &f = pca_fly.front();
      const unsigned sp = (rcu_dead >> f.w & 1u) ? 1u : spacing;
      if (std::max<uint64_t>(f.t + loop_d, last_land + sp) <= t) {
        landing = true;
        last_land = t;
        lands[f.idx].first = t;
        pca_fly.pop_front();
      }
    }
    in.rcu_cred = pca_cred;
    in.rcu_cred_landing = landing;
    in.fet_can = fet_can;
    in.done_can = done_can;
    in.err_can = err_can;

    Out out;
    core.cycle(t, in, out);
    // The kill as PCA's design sees it, through its entry flops: the mask a
    // cycle after the port's (WA re:PI-31). RCU's own view stays the port's.
    std::optional<Kill> kin;
    if (t >= 2 && kills.count(t - 2)) kin = kills[t - 2];

    if (trace) traceCycle(in, out);
    if (rtrace) rowTraceCycle(in, out);
    if (out.take_cmd) cmds.pop_front();
    if (out.take_row) {
      rx_row.pop_front();
      dm_cred_back.push_back(t + 2);   // credit on the wire at t+1, RCU spends it from t+2
    }
    if (out.take_div) {
      rx_div.pop_front();
      fet_cred_back.push_back(t + 2);
    }
    // A kill's mask ends a killed restore's stream before this cycle's send
    // is checked: the model drops the killed rows in the mask's cycle, so a
    // row sent then is another restore's. From the mask on, no row of a
    // killed warp goes until a command for it is taken (R4b).
    if (kin) {
      if (kin->mask >> rx_warp_ & 1u) rx_next_ = 0;
      masked |= kin->mask;
    }
    if (out.take_cmd) masked &= ~(1u << in.cmd->warp);
    if (out.take_cmd && in.cmd->dir == 0) ++taken0[in.cmd->warp];
    if (kin)
      for (unsigned w = 0; w != kWarps; ++w)
        if (kin->mask >> w & 1u) dead_life[w] = std::max(dead_life[w], taken0[w]);
    deadLandCheck();
    if (out.row && (masked >> out.row->warp & 1u))
      benchFail("a row of warp " + std::to_string(out.row->warp) + " sent after its kill's mask");
    // PCA's credit count, as channel.h's Sender keeps it.
    if (out.row) {
      if (!pca_cred && !(cfg.comb && landing)) benchFail("a row sent with no credit");
      if (!landing) --pca_cred;
      // RCU takes a restore's rows in order, one restore's 17 before the next's
      // (contract 5; RA-28 (b)): the next row is row_next_ of rx_warp_.
      if (out.row->row != rx_next_ || (rx_next_ && out.row->warp != rx_warp_))
        benchFail("restore row " + std::to_string(out.row->row) + " of warp " + std::to_string(out.row->warp) +
                  " where row " + std::to_string(rx_next_) + " is next");
      rx_warp_ = out.row->warp;
      rx_next_ = out.row->row == kLastRow ? 0 : out.row->row + 1;
      rows_out.push_back({t, *out.row});
      pca_fly.push_back({t, out.row->warp, lands.size()});
      lands.push_back({~0ull, out.row->warp});
      auto it = truth.find(out.row->warp);
      if (it != truth.end() && it->second[out.row->row] != out.row->data)
        benchFail("restored row " + std::to_string(out.row->row) + " of warp " + std::to_string(out.row->warp) +
                  " differs from what was demoted");
    } else if (landing) {
      ++pca_cred;
    }
    if (out.div) {
      divs_out.push_back({t, *out.div});
      // FET's rule (WA re PI-2 E1; FET (a); PI-26): nothing goes to FET at
      // K+1 to K+3 (kill_valid at K), so nothing for a warp past its mask.
      // FA-8: beat 0 so; the rest follow it, a kill or not (FET drops them).
      if (!out.div->beat && inKillBubble(t)) benchFail("divergence state sent in the kill's bubble (K+1 to K+3)");
      // FET (a): decided at s+1 with the RF's read, so out at s+2 at the earliest.
      if (out.div->warp < kWarps && row0_read[out.div->warp] && int64_t(t) < row0_read[out.div->warp] + int64_t(kFetLat))
        benchFail("divergence state sent before its row 0's read + " + std::to_string(kFetLat));
      if (out.div->warp < kWarps && out.div->bits != divSlice(divPattern(out.div->warp), out.div->beat, cfg.beats))
        benchFail("divergence state differs");
      // FA-8: each warp's beats in order 0 to beats - 1.
      if (out.div->warp < kWarps) {
        unsigned &nx = fo_next[out.div->warp];
        if (out.div->beat != nx)
          benchFail("beat " + std::to_string(out.div->beat) + " of warp " + std::to_string(out.div->warp) +
                    " sent where beat " + std::to_string(nx) + " is next");
        nx = (out.div->beat + 1) % std::max(cfg.beats, 1u);
      }
    }
    if (out.done) {
      // E7 (PI-26): no done at K+1 to K+3.
      if (inKillBubble(t)) benchFail("a done sent in the kill's bubble (K+1 to K+3)");
      if (out.done->dir == 1 && out.done->warp == rx_warp_) rx_next_ = 0;   // a ue restore stops short
      dones_out.push_back({t, *out.done});
      // RAU's view: a restore's done means every row is written.
      if (out.done->dir == 1 && !homeFor(1u << out.done->warp, t - 1))
        benchFail("restore done with a credit still out");
    }
    if (out.err) errs_out.push_back({t, *out.err});

    // The ack, as the stub raises it: quiet after work(), high on the wire a cycle later.
    if (in.kill) rcu_dead |= in.kill->mask;
    if (kin) {
      ack = false;
      killed |= kin->mask;
      ack_epoch = kin->epoch;
    }
    if (!ack && core.killQuiet() && !kills.empty() && t >= kills.begin()->first + 2) {   // the first mask in the design
      ack = true;
      ack_t = t + 1;
      if (rtrace) std::fprintf(rtrace, "Y %llu %u\n", (unsigned long long)ack_t, ack_epoch);
      if (!homeFor(killed, t)) benchFail("kill acked with a killed warp's credit out");
      killed = 0;
    }

    // RCU's demotion engine: one row a cycle on its credits, landing at +2.
    while (!dm_cred_back.empty() && dm_cred_back.front() <= t + 1) {
      dm_cred_back.pop_front();
      ++dm_cred;
    }
    if (!dms.empty() && dms.front().start <= t && dm_cred && int64_t(t) >= dm_last + int64_t(dm_gap)) {
      Dm &d = dms.front();
      dm_last = int64_t(t);
      rx_row.push_back({t + 2, RowMsg{d.w, d.next, truth[d.w][d.next]}});
      if (d.life) land_q.push_back({t + 2, d.w, d.life, true});
      if (d.next == kLastRow) last_row_at[d.w] = t + 2;
      --dm_cred;
      if (++d.next == (d.stop_at ? d.stop : kRows)) dms.pop_front();
    }
    ++t;
  }
  void run(uint64_t n) { for (uint64_t i = 0; i != n; ++i) step(); }
  /// The landings of cycle t (and any earlier left): one of a killed lifetime
  /// once its warp's next direction-0 command is taken, in t or before, fails.
  void deadLandCheck() {
    for (auto it = land_q.begin(); it != land_q.end();) {
      if (it->t > t) { ++it; continue; }
      if (it->life <= dead_life[it->w] && taken0[it->w] > it->life) {
        ++dead_lands_late;
        benchFail(std::string(it->row ? "a row" : "divergence state") + " of warp " + std::to_string(it->w) +
                  "'s killed lifetime landed at or after its next direction-0 command");
      }
      it = land_q.erase(it);
    }
  }
  // R <land> <warp> <row> <32 words, lane 0 first>; C <land> <warp> <dir>
  // <place> at the command's take; K <kill_valid> <mask> <epoch>; W <t> <warp> <row>
  // <place> at a write's ce, then X <t> <bit>... for the flips injected into
  // it; B <t> <warp> <row> <place> at a read's ce; L <t> a ccv_pca_rcu_mig
  // credit landing (the model's t: COMB counts it in t); S <t> <warp> <row>
  // <32 words> a row sent; F <t> <warp> <beat> a divergence state's beat sent (FA-8:
  // beat 0 at the state's send, then one a cycle fet_can allows); E <t> <warp>
  // <row> <slice << 1 | ue> a slice's ECC event at s+4; D <t> <warp> <place>
  // <17 words> a divergence state written to the RF; O <t> <warp> <dir> <ue>
  // a done sent (under R11, Config::r11, which the row traces run with); A
  // <t> <level> ce_alert's change; Q <t> <ue> <alert> <warp> a
  // ccv_pca_cru_err send; P <t> <warp> <row> a dead row dropped from its
  // slot, its credit back; Y <t> <epoch> kill_ack high on the wire from t,
  // until the next kill's mask. G <t> <warp> <beat> a divergence state's
  // beat landing on ccv_fet_pca_mig (t its payload cycle, as
  // R's; the lead at t - 1; a state FET cut at a mask has no last beat, and
  // no D); I <t>
  // <idle> the clock enable's change at the end of t (1: off from t + 1, 0:
  // on again), for the bench's clock gate.
  void rowTraceCycle(const In &in, const Out &out) {
    const auto T = (unsigned long long)t;
    if (in.kill_valid) std::fprintf(rtrace, "K %llu %08x %u\n", T, kills[t].mask, kills[t].epoch);
    if (gb_now) std::fprintf(rtrace, "G %llu %u %u\n", T, gb_now->first, gb_now->second);
    for (auto &[at, r] : rx_row)
      if (at == t) {
        std::fprintf(rtrace, "R %llu %u %u", T, r.warp, r.row);
        for (uint32_t x : r.data) std::fprintf(rtrace, " %08x", x);
        std::fprintf(rtrace, "\n");
      }
    if (out.take_cmd && in.cmd)
      std::fprintf(rtrace, "C %llu %u %u %u\n", (unsigned long long)cmds.front().first, in.cmd->warp, in.cmd->dir,
                   in.cmd->place);
    if (in.rcu_cred_landing) std::fprintf(rtrace, "L %llu\n", T);
    if (out.take_row && out.drop_row && in.row) std::fprintf(rtrace, "P %llu %u %u\n", T, in.row->warp, in.row->row);
    for (; rtr_ev < evs.size(); ++rtr_ev) {
      const Event &e = evs[rtr_ev];
      const auto E = (unsigned long long)e.t;
      if (e.ev == Ev::Write) {
        std::fprintf(rtrace, "W %llu %u %u %u\n", E, e.a, e.b, e.c);
        const auto &fl = core.placeFlips(e.c, e.b);
        if (!fl.empty()) {
          std::fprintf(rtrace, "X %llu", E);
          for (unsigned x : fl) std::fprintf(rtrace, " %u", x);
          std::fprintf(rtrace, "\n");
        }
      }
      if (e.ev == Ev::Read) std::fprintf(rtrace, "B %llu %u %u %u\n", E, e.a, e.b, e.c);
      if (e.ev == Ev::Idle) std::fprintf(rtrace, "I %llu %u\n", E, e.a);
      if (e.ev == Ev::Ecc) std::fprintf(rtrace, "E %llu %u %u %u\n", E, e.a, e.b, e.c);
      // D at the state's last beat, the whole state.
      if (e.ev == Ev::Div && in.div && in.div->warp == e.a) {
        Div &acc = d_acc[e.a];
        if (!e.c) acc = Div{};
        for (size_t i = 0; i != acc.size(); ++i) acc[i] |= in.div->bits[i];
        if (e.c + 1 >= std::max(cfg.beats, 1u)) {
          std::fprintf(rtrace, "D %llu %u %u", E, e.a, core.mapPlace(e.a));
          for (uint64_t x : acc) std::fprintf(rtrace, " %016llx", (unsigned long long)x);
          std::fprintf(rtrace, "\n");
        }
      }
    }
    if (out.row) {
      std::fprintf(rtrace, "S %llu %u %u", T, out.row->warp, out.row->row);
      for (uint32_t x : out.row->data) std::fprintf(rtrace, " %08x", x);
      std::fprintf(rtrace, "\n");
    }
    if (out.div) std::fprintf(rtrace, "F %llu %u %u\n", T, out.div->warp, out.div->beat);
    if (out.done) std::fprintf(rtrace, "O %llu %u %u %u\n", T, out.done->warp, out.done->dir, unsigned(out.done->ue));
    // ce_alert's level, from the cycle it changes; ccv_pca_cru_err's sends.
    if (core.ceAlert() != rtr_alert) {
      rtr_alert = core.ceAlert();
      std::fprintf(rtrace, "A %llu %u\n", T, unsigned(rtr_alert));
    }
    if (out.err) std::fprintf(rtrace, "Q %llu %u %u %u\n", T, unsigned(out.err->ue), unsigned(out.err->ce_alert), out.err->warp);
  }

  void traceCycle(const In &in, const Out &out) {
    const auto T = (unsigned long long)t;
    if (in.kill_valid) std::fprintf(trace, "K %llu %08x\n", T, kills[t].mask);
    if (out.take_cmd && in.cmd)
      std::fprintf(trace, "C %llu %u %u %u %llu\n", (unsigned long long)cmds.front().first, in.cmd->warp, in.cmd->dir,
                   in.cmd->place, T);
    if (out.take_div && in.div) {
      std::fprintf(trace, "S %llu %u %llu", (unsigned long long)rx_div.front().first, in.div->warp, T);
      for (uint64_t x : in.div->bits) std::fprintf(trace, " %016llx", (unsigned long long)x);
      std::fprintf(trace, "\n");
    }
    for (; tr_ev < evs.size(); ++tr_ev) {
      const Event &e = evs[tr_ev];
      if (e.ev == Ev::Div) std::fprintf(trace, "W %llu %u %u\n", (unsigned long long)e.t, e.a, core.mapPlace(e.a));
      if (e.ev == Ev::KillDrop && e.b == kDropDiv) std::fprintf(trace, "D %llu %u\n", (unsigned long long)e.t, e.a);
    }
    const uint32_t open = core.divOpen(), dead = core.deadMask();
    if (open != tr_open || dead != tr_dead) {
      std::fprintf(trace, "V %llu %08x %08x", T, open, dead);
      for (unsigned w = 0; w != kWarps; ++w)
        if (open >> w & 1u) std::fprintf(trace, " %u:%u", w, core.mapPlace(w));
      std::fprintf(trace, "\n");
      tr_open = open;
      tr_dead = dead;
    }
  }

  // ---- reading the results --------------------------------------------------------------
  std::vector<uint64_t> sendTimes(unsigned w) const {
    std::vector<uint64_t> v;
    for (const Sent &s : rows_out)
      if (s.r.warp == w) v.push_back(s.t);
    return v;
  }
  long doneAt(unsigned w, unsigned dir) const {
    for (auto &[at, d] : dones_out)
      if (d.warp == w && d.dir == dir) return long(at);
    return -1;
  }
  std::vector<uint64_t> evTimes(Ev e, unsigned a) const {
    std::vector<uint64_t> v;
    for (const Event &x : evs)
      if (x.ev == e && x.a == a) v.push_back(x.t);
    return v;
  }
  bool clean() const { return fails.empty() && bench_fails.empty(); }
  bool failed(const char *needle) const {
    for (const std::string &f : fails)
      if (f.find(needle) != std::string::npos) return true;
    return false;
  }
};

struct Test { const char *name; std::function<std::string()> fn; };
std::vector<Test> &tests() { static std::vector<Test> v; return v; }
struct Reg { Reg(const char *n, std::function<std::string()> f) { tests().push_back({n, f}); } };
#define TEST(n) static std::string test_##n(); static Reg reg_##n(#n, test_##n); static std::string test_##n()
#define EXPECT(c, msg) do { if (!(c)) return std::string(msg); } while (0)

std::string firstFail(const Bench &b) {
  if (!b.fails.empty()) return "model: " + b.fails.front();
  if (!b.bench_fails.empty()) return "bench: " + b.bench_fails.front();
  return "";
}

// ---- demotion ------------------------------------------------------------------------------

TEST(demote_basic) {
  Bench b;
  b.demote(3, 5, 0, 0, 3);
  b.run(40);
  if (!b.clean()) return firstFail(b);
  const long d = b.doneAt(3, 0);
  EXPECT(d > 0, "no demotion done");
  EXPECT(b.core.placeOwner(5) == 3, "place 5 not held by warp 3");
  // RCU sends a row a cycle; PCA credits at payload + 1, so at depth 4 the
  // gap stays 1 (Flows, Demotion): row 16 lands at 2 + 16, is written then,
  // and the done is decided a cycle later.
  const auto w = b.evTimes(Ev::Write, 3);
  EXPECT(w.size() == kRows, "17 writes");
  for (size_t i = 1; i != w.size(); ++i) EXPECT(w[i] == w[i - 1] + 1, "demotion writes not back to back");
  EXPECT(uint64_t(d) == w.back() + 1, "done not the cycle after row 16's write");
  EXPECT(b.core.stats().saves == 1, "saves counter");
  return "";
}

// The row stream's K form (PCA tab rev 90, RA 202 (2)): RCU's next demotion
// row within 4 cycles of the last while it holds a credit; a gap of 3 is the
// idle-R worst and passes, 4 is refused, and a PCA that holds its credits
// (rows before their command) excuses any gap.
TEST(demote_row_gap_k) {
  Bench b;
  b.dm_gap = kRowGapK;
  b.demote(3, 5, 0, 0, 3);
  b.run(120);
  if (!b.clean()) return firstFail(b);
  EXPECT(b.doneAt(3, 0) > 0, "no demotion done");
  EXPECT(b.bins.count("row_gap_k"), "bin row_gap_k");
  EXPECT(b.core.stats().max_row_gap == kRowGapK - 1, "max_row_gap not 3");
  return "";
}

TEST(refuse_row_gap_past_k) {
  Bench b;
  b.dm_gap = kRowGapK + 1;
  b.demote(3, 5, 0, 0, 3);
  b.run(120);
  EXPECT(b.failed("not sent within K"), "a row 5 cycles after the last, with a credit, passed");
  return "";
}

TEST(row_gap_excused_without_credit) {
  // Rows from 0 at full rate, the command at 40: four rows fill the
  // receiver, RCU waits on its credits, and the gap is no break.
  Bench b;
  b.demote(3, 5, 40, 0, 45);
  b.run(140);
  if (!b.clean()) return firstFail(b);
  EXPECT(b.doneAt(3, 0) > 0, "no demotion done");
  // And at the K form's spacing against a restore's reads (bank stalls).
  Bench c;
  c.dm_gap = kRowGapK;
  c.demote(1, 2, 0, 0, 3);
  c.run(120);
  c.demote(4, 6, 130, 130, 133);
  c.restore(1, 2, 128);
  c.run(200);
  if (!c.clean()) return firstFail(c);
  EXPECT(c.doneAt(4, 0) > 0 && c.doneAt(1, 1) > 0, "no done for the overlap");
  return "";
}

TEST(row_before_cmd) {
  Bench b;
  b.demote(4, 1, 12, 0, 13);   // rows land from 2, the command at 12
  b.run(50);
  if (!b.clean()) return firstFail(b);
  EXPECT(b.bins.count("row_before_cmd"), "bin row_before_cmd");
  EXPECT(b.evTimes(Ev::Write, 4).front() == 12u + b.cfg.rx, "row 0 written the cycle its command lands (the next, Q2, under Config::rx)");
  EXPECT(b.doneAt(4, 0) > 0, "no done");
  return "";
}

TEST(div_before_rows) {
  Bench b;
  b.demote(6, 2, 10, 12, 1);   // FET's state first, waiting in its slot for the command (R10)
  b.run(50);
  if (!b.clean()) return firstFail(b);
  EXPECT(b.bins.count("div_before_rows"), "bin div_before_rows");
  const auto dv = b.evTimes(Ev::Div, 6);
  // FA-8: beat 0 written the cycle the command lands, the rest one a cycle after.
  EXPECT(dv.size() == 5 && dv[0] == 10 && dv[4] == 14, "the waiting state written the cycle the command lands");
  EXPECT(b.doneAt(6, 0) > 0, "no done");
  return "";
}

// R10 (WA re:PI-18): a state's credit returns when it is written or dropped,
// never while it waits. At one credit, warp 7's state waits at FET until warp
// 6's, which waits for its command at 10, is written: its credit is back at
// FET at 12 and the state lands then. (Ahead of their commands, as here, is
// outside RAU's order E14; a directed case only.)
TEST(r10_waiting_state_holds_credit) {
  Bench b;
  b.fet_cred = 1;
  b.demote(6, 2, 10, 12, 1);
  b.demote(7, 3, 11, 40, 2);
  b.run(120);
  if (!b.clean()) return firstFail(b);
  const auto d6 = b.evTimes(Ev::Div, 6), d7 = b.evTimes(Ev::Div, 7);
  // FA-8, one credit: warp 6's beat 0 waits from 1 to its command at 10,
  // each later beat on the credit the one before returned (2 cycles); warp
  // 7's beats after, from 20.
  EXPECT(d6.size() == 5 && d6[0] == 10 && d6[4] == 18, "warp 6's state written when its command lands");
  EXPECT(d7.size() == 5 && d7[0] == 20 && d7[4] == 28, "warp 7's state lands on the credits warp 6's writes returned");
  EXPECT(b.fet_wait_max == 18, "FET waited 18 cycles for the credit");
  EXPECT(b.doneAt(6, 0) > 0 && b.doneAt(7, 0) > 0, "no done");
  return "";
}

/// A killed warp's state lands after the kill: dropped, and its credit back.
Bench deadStateRun(const char *brk) {
  Config c;
  c.brk = brk;
  Bench b(c);
  b.demote(5, 1, 10, 12, 60);
  b.kill(20, 1u << 5, 1);
  b.run(150);
  return b;
}

/// The late state's checks, a failure's text or "": the control below must fail them.
std::string deadStateChecks(const Bench &b) {
  if (!b.clean()) return firstFail(b);
  bool dropped = false;
  for (const Event &e : b.evs) dropped = dropped || (e.ev == Ev::KillDrop && e.a == 5 && e.b == kDropDiv && e.t == 60);
  EXPECT(dropped, "the killed warp's state dropped as it landed");
  // WA re:PI-26 (4): a late state, landing after PCA's ack (no dlead/dcap),
  // is still dropped: the dead mask holds past the ack.
  EXPECT(b.ack && b.ack_t < 60, "the ack before the late state lands");
  EXPECT(b.evTimes(Ev::Div, 5).empty(), "nothing written to the RF");
  EXPECT(b.fet_cred == kDepth && b.rx_div.empty(), "FET's credit back");
  return "";
}

TEST(r10_dead_state_dropped) { return deadStateChecks(deadStateRun("")); }

TEST(control_pca_dead_clears_at_ack) {
  EXPECT(!deadStateChecks(deadStateRun("pca-dead-clears-at-ack")).empty(),
         "control pca-dead-clears-at-ack went unnoticed");
  return "";
}

/// WA re:PI-18 (2) (ii): a kill whose mask lands with the state (L) or a
/// cycle after (L+1). The model's L is pca_div's capture edge; its RF write
/// decision at L+1 reads the dead mask flopped at L, so a mask at L drops the
/// state and one at L+1 finds it written, as here.
Bench killAroundState(uint64_t mask_at) {
  Bench b;
  b.demote(5, 1, 10, 12, 12);    // the state lands at L = 12, its command at 10
  b.kill(mask_at - 2, 1u << 5, 1);   // the mask reaches the design at the port's kill_valid + 2
  b.run(200);
  return b;
}

TEST(r10_kill_with_state) {
  Bench b = killAroundState(12);
  if (!b.clean()) return firstFail(b);
  bool dropped = false;
  for (const Event &e : b.evs) dropped = dropped || (e.ev == Ev::KillDrop && e.a == 5 && e.b == kDropDiv && e.t == 12);
  EXPECT(dropped, "a mask landing with the state drops it");
  EXPECT(b.evTimes(Ev::Div, 5).empty(), "nothing written to the RF");
  EXPECT(b.fet_cred == kDepth, "FET's credit back");
  EXPECT(b.ack && b.ack_t > 12, "the ack after the drop");
  return "";
}

TEST(r10_kill_after_state) {
  Bench b = killAroundState(13);
  if (!b.clean()) return firstFail(b);
  const auto d = b.evTimes(Ev::Div, 5);
  EXPECT(d.size() == 1 && d[0] == 12, "a mask a cycle after the state finds it written");
  bool freed = false;
  for (const Event &e : b.evs) freed = freed || (e.ev == Ev::KillDrop && e.a == 5 && e.b == kDropPlace && e.t == 13);
  EXPECT(freed, "the kill frees the written place");
  EXPECT(b.doneAt(5, 0) < 0, "no done for the killed warp");
  EXPECT(b.fet_cred == kDepth, "FET's credit back");
  EXPECT(b.ack && b.ack_t > 13, "the ack after the kill");
  return "";
}

TEST(control_pca_div_drop_keeps_credit) {
  Bench b = deadStateRun("pca-div-drop-keeps-credit");
  EXPECT(b.fet_cred != kDepth || !b.rx_div.empty(), "control pca-div-drop-keeps-credit went unnoticed");
  return "";
}

// ---- FA-8: five beats a divergence state ---------------------------------------------------

/// A demotion and its restore at five beats: each beat written as it lands,
/// the state in at the last; its beats back in order 0-4 (the bench checks
/// bits and order), one a cycle.
TEST(fa8_beats_round_trip) {
  Config c;
  c.beats = 5;
  Bench b(c);
  b.demote(5, 2, 0, 0, 3);
  b.restore(5, 2, 120);
  b.run(400);
  if (!b.clean()) return firstFail(b);
  EXPECT(b.divs_out.size() == 5, "five beats back to FET");
  for (size_t i = 1; i < b.divs_out.size(); ++i)
    EXPECT(b.divs_out[i].first == b.divs_out[i - 1].first + 1, "the beats one a cycle");
  EXPECT(b.evTimes(Ev::Div, 5).size() == 5, "five beats written");
  EXPECT(b.doneAt(5, 1) > 0, "the restore's done");
  return "";
}

/// fet_can low holds the beats after beat 0, and row 0's next read with them.
TEST(fa8_beats_wait_fet_can) {
  Config c;
  c.beats = 5;
  Bench b(c);
  b.demote(5, 2, 0, 0, 3);
  b.restore(5, 2, 120);
  while (b.divs_out.empty() && b.t < 400) b.step();
  b.fet_can = false;
  b.run(10);
  EXPECT(b.divs_out.size() == 1, "beat 0 alone while fet_can is low");
  b.fet_can = true;
  b.run(300);
  if (!b.clean()) return firstFail(b);
  EXPECT(b.divs_out.size() == 5, "the other four after");
  return "";
}

/// The index is checked, never used to steer: a beat out of order is refused.
TEST(fa8_refuse_beat_out_of_order) {
  Config c;
  c.beats = 5;
  Bench b(c);
  b.demote(5, 2, 0, 0, 3);
  std::swap(b.fet_q[1], b.fet_q[2]);
  b.run(200);
  for (const std::string &f : b.fails)
    if (f.find("where beat 1 is next") != std::string::npos) return "";
  return "a beat out of order went unrefused";
}

// ---- restore ---------------------------------------------------------------------------------

/// Demote warp w to place p, then restore it at `at`; returns the bench run.
Bench demoteRestore(Config c, unsigned w, unsigned p, uint64_t at, unsigned loop_d = 8, unsigned spacing = 1) {
  Bench b(c);
  b.loop_d = loop_d;
  b.spacing = spacing;
  b.demote(w, p, 0, 0, 3);
  b.restore(w, p, at);
  b.run(at + 200);
  return b;
}

TEST(restore_timing_reg_late) {
  Bench b = demoteRestore({}, 7, 9, 40);
  if (!b.clean()) return firstFail(b);
  const auto s = b.sendTimes(7);
  EXPECT(s.size() == kRows, "17 rows sent");
  const auto rd = b.evTimes(Ev::Read, 7);
  // Command at 40: row 0 read at s = 41 (R5: not in the command's landing
  // cycle), the state out at 43, row 0 out at 45 (the SRAM's word at s + 2
  // into its flop, the syndrome at s + 3, the fix at s + 4: option A; the
  // state from the RF read at s + 1: FET (a)).
  EXPECT(rd.front() == 41, "row 0 read the cycle after the command lands (R5)");
  EXPECT(b.divs_out.size() == 5 && b.divs_out[0].first == 41 + kFetLat && b.divs_out[4].first == 45 + kFetLat,
         "divergence state at s + 2, its beats one a cycle");
  EXPECT(s[0] == 41 + kRowLat, "row 0 at s + 4");
  // Six reads back to back (B1): rows 0-3 on credits, 4 and 5 into the skid.
  for (unsigned i = 1; i != 6; ++i) EXPECT(rd[i] == rd[0] + i, "the first six reads back to back");
  EXPECT(rd[6] > rd[5] + 1, "a seventh read waits");
  // The skeleton's loop (REG_LATE): row k + 4 nine cycles after row k, but
  // the first burst's rows 6 and 7 two cycles later: the read-ahead of 2
  // with the row at s + 4 fills once (WA re:PI-16 (3), Q13).
  for (unsigned k = 0; k + 4 < kRows; ++k)
    if (s[k + 4] - s[k] != (k == 2 || k == 3 ? 11u : 9u))
      return "loop " + std::to_string(s[k + 4] - s[k]) + " at row " + std::to_string(k);
  const long d = b.doneAt(7, 1);
  EXPECT(d > 0, "no restore done");
  // Last credit lands at s16 + 8, in the count a cycle later, done the next.
  EXPECT(uint64_t(d) == s[16] + 8 + 2, "done not last credit home + 1");
  EXPECT(b.core.placeOwner(9) == -1, "place freed at the done");
  return "";
}

TEST(restore_timing_comb) {
  // The tab's 8-cycle loop needs a read-ahead of the row's read-to-valid, 4.
  Config c;
  c.comb = true;
  c.read_ahead = kRowLat;
  Bench b = demoteRestore(c, 7, 9, 40);
  if (!b.clean()) return firstFail(b);
  const auto s = b.sendTimes(7);
  EXPECT(s.size() == kRows, "17 rows sent");
  for (unsigned k = 0; k + 4 < kRows; ++k)
    if (s[k + 4] - s[k] != 8) return "COMB loop " + std::to_string(s[k + 4] - s[k]) + " at row " + std::to_string(k);
  const long d = b.doneAt(7, 1);
  EXPECT(uint64_t(d) == s[16] + 8 + 1, "COMB done not last credit + 1");
  return "";
}

TEST(restore_timing_comb_read_ahead_2) {
  // The read-ahead of 2 with the row at s + 4 (option A): the first burst's
  // rows 6 and 7 two cycles late, a one-time fill, then the steady loop of 8
  // that CCV_PCA_RESTORE_BOUND and the kill-ack bound build on (WA re:PI-16
  // (3), Q13). The done is no later than at a read-ahead of 4.
  Config c;
  c.comb = true;
  Bench b = demoteRestore(c, 7, 9, 40);
  if (!b.clean()) return firstFail(b);
  const auto s = b.sendTimes(7);
  EXPECT(s.size() == kRows, "17 rows sent");
  for (unsigned k = 0; k + 4 < kRows; ++k)
    if (s[k + 4] - s[k] != (k == 2 || k == 3 ? 10u : 8u))
      return "COMB loop " + std::to_string(s[k + 4] - s[k]) + " at row " + std::to_string(k) + " at read-ahead 2";
  c.read_ahead = kRowLat;
  Bench b3 = demoteRestore(c, 7, 9, 40);
  EXPECT(b3.clean() && b.doneAt(7, 1) == b3.doneAt(7, 1), "read-ahead 2's done later than 3's");
  return "";
}

TEST(restore_idle_r_worst) {
  // Idle-R worst (K = 4, WA re PI-2 A2): RCU's write port free one cycle in 4.
  Bench b = demoteRestore({}, 2, 0, 40, 8, 4);
  if (!b.clean()) return firstFail(b);
  EXPECT(b.sendTimes(2).size() == kRows && b.doneAt(2, 1) > 0, "restore under idle-R worst");
  return "";
}

TEST(restore_queue_back_to_back) {
  Bench b;
  // Three warps parked at places of both parities, then three restores at once.
  b.demote(1, 3, 0, 0, 3);
  b.demote(2, 4, 0, 30, 3);
  b.demote(5, 7, 0, 60, 3);
  b.restore(1, 3, 120);
  b.restore(2, 4, 121);
  b.restore(5, 7, 122);
  b.run(400);
  if (!b.clean()) return firstFail(b);
  EXPECT(b.bins.count("restore_queue_2"), "bin restore_queue_2");
  EXPECT(b.bins.count("restore_back_to_back"), "bin restore_back_to_back");
  // Rows in order, one restore's 17 before the next's.
  std::vector<unsigned> order;
  for (auto &s : b.rows_out)
    if (order.empty() || order.back() != s.r.warp) order.push_back(s.r.warp);
  EXPECT(order == (std::vector<unsigned>{1, 2, 5}), "restores interleaved or out of order");
  for (unsigned w : {1u, 2u, 5u}) EXPECT(b.doneAt(w, 1) > 0, "a restore never finished");
  EXPECT(b.core.stats().restores == 3, "restores counter");
  return "";
}

TEST(demote_against_restore) {
  Bench b;
  b.demote(1, 3, 0, 0, 3);
  b.run(30);
  // A restore of warp 1 and a demotion of warp 8 at once (Demotion against restore).
  b.restore(1, 3, 30);
  b.demote(8, 4, 30, 30, 31);
  b.run(200);
  if (!b.clean()) return firstFail(b);
  EXPECT(b.bins.count("demote_restore_overlap"), "bin demote_restore_overlap");
  EXPECT(b.bins.count("bank_stall"), "bin bank_stall");
  EXPECT(b.core.stats().max_write_wait <= kWriteWaitMax, "a write waited past 6");
  EXPECT(b.doneAt(1, 1) > 0 && b.doneAt(8, 0) > 0, "both finish");
  return "";
}

// ---- kill --------------------------------------------------------------------------------------

TEST(kill_mid_demote) {
  Bench b;
  b.demote(9, 6, 0, 0, 3);
  b.kill(6, 1u << 9, 1);   // kill_valid at 6, mask at 7: rows still landing
  b.run(60);
  if (!b.clean()) return firstFail(b);
  EXPECT(b.bins.count("kill_mid_demote"), "bin kill_mid_demote");
  EXPECT(b.bins.count("dead_row"), "bin dead_row");
  EXPECT(b.bins.count("pca_kill_drop"), "bin pca_kill_drop (the stub's name, check-kernel's mcekill)");
  EXPECT(b.doneAt(9, 0) < 0, "a killed demotion sent its done");
  EXPECT(b.ack, "no ack");
  EXPECT(b.core.placeOwner(6) == -1, "the shadow kept a killed warp's place");
  return "";
}

TEST(kill_mid_restore_counts_credits) {
  Bench b;
  b.demote(3, 2, 0, 0, 3);
  b.restore(3, 2, 40);
  b.kill(50, 1u << 3, 1);
  b.run(150);
  if (!b.clean()) return firstFail(b);
  EXPECT(b.bins.count("kill_mid_restore"), "bin kill_mid_restore");
  EXPECT(b.doneAt(3, 1) < 0, "a killed restore sent its done");
  // No row of the killed warp sent from the mask on.
  for (auto &s : b.rows_out) EXPECT(s.t <= 50, "a row of a killed warp after kill_valid's cycle");
  // The ack: once every credit is home, within CCV_PCA_KILL_ACK_BOUND of kill_valid.
  EXPECT(b.ack && b.ack_t - 50 <= kKillAckBound, "ack late: " + std::to_string(b.ack_t - 50));
  return "";
}

TEST(kill_ack_bound_comb) {
  // The slow case at COMB: four rows out when the kill lands.
  for (uint64_t kv = 41; kv != 60; ++kv) {
    Config c;
    c.comb = true;
    Bench b(c);
    b.demote(3, 2, 0, 0, 3);
    b.restore(3, 2, 40);
    b.kill(kv, 1u << 3, 1);
    b.run(150);
    if (!b.clean()) return "kill at " + std::to_string(kv) + ": " + firstFail(b);
    if (!b.ack || b.ack_t - kv > kKillAckBound) return "ack " + std::to_string(b.ack_t - kv) + " at kv " + std::to_string(kv);
  }
  return "";
}

TEST(kill_queued_restore) {
  Bench b;
  b.demote(1, 3, 0, 0, 3);
  b.demote(2, 4, 0, 30, 3);
  b.restore(1, 3, 80);
  b.restore(2, 4, 81);
  b.kill(84, 1u << 2, 1);
  b.run(250);
  if (!b.clean()) return firstFail(b);
  EXPECT(b.bins.count("kill_queued_restore"), "bin kill_queued_restore");
  EXPECT(b.doneAt(1, 1) > 0, "the surviving restore finishes");
  EXPECT(b.doneAt(2, 1) < 0 && b.sendTimes(2).empty(), "the killed one sends nothing");
  return "";
}

TEST(kill_valid_next_cycle_starts_nothing) {
  // R4b (WA re:PI-16 (3)): a read in kill_valid's own cycle goes, from the
  // pre-mask flops; the cycle after reads nothing, since the read decision
  // sees kill_valid only through its own flop and the mask lands then.
  // The command lands at 40 and row 0 reads at 41 (R5): kill_valid at the
  // row-0 read and at a later read of the first burst.
  for (uint64_t kv : {41ull, 43ull}) {
    Bench b;
    b.demote(1, 3, 0, 0, 3);
    b.restore(1, 3, 40);
    b.kill(kv - 1, 1u << 20, 1);   // another warp's kill: kill_valid's flop high at kv
    b.run(150);
    if (!b.clean()) return firstFail(b);
    const std::vector<uint64_t> rd = b.evTimes(Ev::Read, 1);
    EXPECT(rd.front() == 41, "no read in kill_valid's cycle");
    EXPECT(std::find(rd.begin(), rd.end(), kv) != rd.end(), "no read in kill_valid's cycle");
    EXPECT(std::find(rd.begin(), rd.end(), kv + 1) == rd.end(), "a read in the cycle after kill_valid");
    EXPECT(b.doneAt(1, 1) > 0, "the surviving restore finishes");
  }
  return "";
}

TEST(r5_no_read_in_landing_cycle) {
  // R5 (Config::r5, on by default, CCV_PCA_R5=0 off; WA re:PI-16 (3)): row 0
  // is not read in its command's landing cycle, so every row and the done
  // move a cycle later.
  long done[2] = {-1, -1};
  for (bool r5 : {false, true}) {
    Config c;
    c.r5 = r5;
    Bench b(c);
    b.demote(1, 3, 0, 0, 3);
    b.restore(1, 3, 40);
    b.run(150);
    if (!b.clean()) return firstFail(b);
    EXPECT(b.evTimes(Ev::Read, 1).front() == (r5 ? 41u : 40u), "R5: row 0's read cycle");
    done[r5] = b.doneAt(1, 1);
  }
  EXPECT(done[0] > 0 && done[1] == done[0] + 1, "R5: the done not a cycle later");
  return "";
}

TEST(kill_mid_restore_pipe_dropped) {
  // The killed restore's rows read before the mask, its kill_valid's cycle's
  // read among them, are dropped from the pipe; none is sent after the mask.
  Bench b;
  b.demote(3, 2, 0, 0, 3);
  b.restore(3, 2, 40);
  b.kill(42, 1u << 3, 1);   // kill_valid's flop high at 43
  b.run(150);
  if (!b.clean()) return firstFail(b);
  const std::vector<uint64_t> rd = b.evTimes(Ev::Read, 3);
  EXPECT(std::find(rd.begin(), rd.end(), 43ull) != rd.end(), "no read in kill_valid's cycle");
  EXPECT(rd.back() == 43, "a killed restore read after its kill_valid");
  for (const auto &s : b.rows_out) EXPECT(s.t <= 44, "a killed restore's row sent after its mask");
  EXPECT(b.ack, "the kill was not acked");
  return "";
}

// The dead mask and the forced command (WA rev 80; PI rev 10; WI rev 30).

TEST(dead_restore_cmd_dropped) {
  // A parked warp killed; its forced restore lands after PCA's ack, then
  // another: each dropped at landing (KILL_DROP 3, c = place), no read, no
  // done, and the dead bit stays.
  Bench b;
  b.demote(3, 5, 10, 10, 13);
  b.kill(100, 1u << 3, 1);
  b.restore(3, 5, 150);
  b.restore(3, 5, 160);
  b.run(220);
  if (!b.clean()) return firstFail(b);
  EXPECT(b.ack && b.ack_t < 150, "no ack before the forced command");
  EXPECT(b.bins.count("dead_cmd"), "bin dead_cmd");
  unsigned drops = 0;
  for (const Event &e : b.evs)
    if (e.ev == Ev::KillDrop && e.a == 3 && e.b == kDropRow) {
      EXPECT(e.c == 5 && (e.t == 150 || e.t == 160), "a dead command's drop: its place, at its landing");
      ++drops;
    }
  EXPECT(drops == 2, "both forced restores dropped");
  EXPECT(b.evTimes(Ev::Read, 3).empty() && b.doneAt(3, 1) < 0, "a dead warp's restore read or done");
  return "";
}

TEST(dead_restore_cmd_at_mask) {
  // The forced restore landing in the mask's cycle: the mask is taken
  // first, so the command is dropped there, before the ack.
  Bench b;
  b.demote(3, 5, 10, 10, 13);
  b.kill(100, 1u << 3, 1);
  b.restore(3, 5, 102);   // the mask reaches the design at 102
  b.run(160);
  if (!b.clean()) return firstFail(b);
  EXPECT(b.bins.count("dead_cmd"), "bin dead_cmd");
  EXPECT(b.evTimes(Ev::Read, 3).empty() && b.doneAt(3, 1) < 0, "a dead warp's restore read or done");
  return "";
}

TEST(held_cmd_counts_against_quiet) {
  // A killed warp's command still in the receive slot holds the ack (E5).
  Bench b;
  b.demote(3, 5, 10, 10, 13);
  b.kill(100, 1u << 3, 1);
  b.hold_cmd_warps = 1u << 3;
  b.hold_cmd_until = 115;
  b.run(160);
  if (!b.clean()) return firstFail(b);
  EXPECT(b.ack && b.ack_t > 115, "acked with a killed warp's command held: ack at " + std::to_string(b.ack_t));
  return "";
}

TEST(dead_cleared_by_demotion) {
  // The next lifetime's demotion, after the ack, clears the bit: its rows
  // are written and its done goes.
  Bench b;
  b.demote(3, 5, 10, 10, 13);
  b.kill(100, 1u << 3, 1);
  b.demote(3, 6, 150, 150, 153, 1);
  b.run(220);
  if (!b.clean()) return firstFail(b);
  bool again = false;
  for (auto &[at, d] : b.dones_out) again = again || (d.warp == 3 && d.dir == 0 && at > 150);
  EXPECT(again, "the new lifetime's demotion done");
  EXPECT(b.core.placeOwner(6) == 3, "its place");
  return "";
}

// RAU's order after a kill (WA re:PI-14 (2); PI-14 P3, P4): warp 3 killed
// mid-demotion, its next demotion's command landing `after` cycles after the
// ack is high, row 0 and the divergence state landing `lead` cycles before
// the command (0: in its cycle, the earliest RAU's order allows), then a
// restore of the new lifetime. The ack's cycle comes from a first pass, so
// RCU's row 0 can be on the wire before PCA's ack is seen.
struct Relaunch {
  explicit Relaunch(const Config &cfg) : b(cfg) {}
  Bench b;
  uint64_t c = 0, ack0 = 0;
};
// `late`, when not 0, holds the killed demotion's state at FET until `late`
// cycles after the command (the dead mask's control, WA re:PI-26 (2)).
Relaunch relaunchAfterKill(unsigned after, unsigned lead, const Config &cfg = {}, unsigned late = 0) {
  uint64_t div_at = late ? ~0ull : 13;
  auto start = [&div_at](Bench &b) {
    b.demote(3, 5, 10, 10, div_at);
    b.kill(16, 1u << 3, 1);
    b.run(17);
    b.dms.clear();   // RCU stops the killed demotion; rows on the wire still land
  };
  Bench first(cfg);
  start(first);
  first.run(100);
  Relaunch r(cfg);
  r.ack0 = first.ack_t;
  r.c = first.ack_t + after;
  if (late) div_at = r.c + late;
  Bench &b = r.b;
  start(b);
  b.demote(3, 6, r.c, r.c - 2 - lead, r.c - lead, 1);
  b.restore(3, 6, r.c + 80);
  b.run(250);
  return r;
}

TEST(relaunch_at_ack) {
  Relaunch r = relaunchAfterKill(1, 0);
  Bench &b = r.b;
  if (!b.clean()) return firstFail(b);
  EXPECT(b.ack && b.ack_t == r.ack0, "the relaunch moved the ack");
  EXPECT(b.bins.count("kill_mid_demote") && b.bins.count("dead_row"), "the kill missed the demotion's rows");
  bool row0 = false;
  for (const Event &e : b.evs) row0 = row0 || (e.ev == Ev::Write && e.a == 3 && e.b == 0 && e.c == 6 && e.t == r.c + b.cfg.rx);   // a cycle on under R1's receive stage
  EXPECT(row0, "row 0 not written in its command's cycle (the next, under Config::rx)");
  EXPECT(b.doneAt(3, 0) > long(r.c) && b.doneAt(3, 1) > long(r.c), "the new lifetime's migrations");
  EXPECT(b.sendTimes(3).size() == kRows, "its restore's rows");   // each checked against the new rows
  return "";
}

TEST(control_relaunch_rows_early) {
  // The order broken (R's control): row 0 a cycle before its command, after
  // PCA's ack, is the killed lifetime's to the dead bit: dropped, and the
  // demotion never ends.
  Relaunch r = relaunchAfterKill(2, 1);
  Bench &b = r.b;
  bool dropped = false;
  for (const Event &e : b.evs)
    dropped = dropped || (e.ev == Ev::KillDrop && e.a == 3 && e.b == kDropRow && e.c == 0 && e.t + 1 == r.c + b.cfg.rx);
  EXPECT(b.ack && b.ack_t < r.c - 1, "row 0 landed before the ack");
  EXPECT(dropped, "row 0 a cycle early was not dropped");
  EXPECT(!b.clean() || b.doneAt(3, 0) <= long(r.c), "the demotion finished without its row 0");
  return "";
}

TEST(control_pca_dead_state_past_cmd) {
  // The dead mask's end (WA re:PI-26 (2)): the killed lifetime's divergence
  // state, held at FET past the relaunch's command, lands after the dead bit
  // has cleared, where PCA would take it as the new lifetime's. The bench's
  // assertion must catch it.
  Relaunch r = relaunchAfterKill(1, 0, {}, 3);
  Bench &b = r.b;
  EXPECT(b.ack && b.ack_t < r.c, "the relaunch came before the ack");
  EXPECT(b.dead_lands_late, "control pca-dead-state-past-cmd went unnoticed");
  return "";
}

TEST(rx_receive_stage) {
  // R1's receive stage (Config::rx, PI's proposal to WA): a row is written
  // the cycle after it lands, so every write and the done move a cycle;
  // one before its command is written a cycle after the command (Q2).
  std::vector<uint64_t> w[2];
  long done[2] = {-1, -1};
  for (bool rx : {false, true}) {
    Config c;
    c.rx = rx;
    Bench b(c);
    b.demote(1, 3, 0, 0, 3);
    b.demote(4, 1, 60, 45, 61);   // rows land from 45, the command at 60
    b.run(150);
    if (!b.clean()) return firstFail(b);
    w[rx] = b.evTimes(Ev::Write, 1);
    done[rx] = b.doneAt(1, 0);
    EXPECT(b.evTimes(Ev::Write, 4).front() == 60u + rx, "Q2: a row before its command");
  }
  EXPECT(w[0].size() == kRows && w[1].size() == kRows, "17 writes");
  for (size_t i = 0; i != kRows; ++i) EXPECT(w[1][i] == w[0][i] + 1, "rx: a write not a cycle later");
  EXPECT(done[0] > 0 && done[1] == done[0] + 1, "rx: the done not a cycle later");
  // The slot keeps its warp's dead bit from the landing: the relaunch's row
  // a cycle before its command is still the killed lifetime's.
  Config c;
  c.rx = true;
  Relaunch r = relaunchAfterKill(2, 1, c);
  bool dropped = false;
  for (const Event &e : r.b.evs)
    dropped = dropped || (e.ev == Ev::KillDrop && e.a == 3 && e.b == kDropRow && e.c == 0 && e.t == r.c);
  EXPECT(dropped, "rx: row 0 a cycle before its command not dropped at the command's cycle");
  Relaunch ok = relaunchAfterKill(1, 0, c);
  if (!ok.b.clean()) return firstFail(ok.b);
  return "";
}

TEST(rx_with_cmd_and_kill_in_p) {
  // WA re:PI-23 (2): under the receive stage a row that lands in its
  // command's own cycle is written the cycle after, from the flopped place,
  // as one that landed before (bin row_with_cmd).
  Config c;
  c.rx = true;
  {
    Bench b(c);
    b.demote(4, 1, 60, 58, 61);   // row 0 lands at 60, with the command
    b.run(150);
    if (!b.clean()) return firstFail(b);
    EXPECT(b.bins.count("row_with_cmd"), "bin row_with_cmd");
    EXPECT(b.evTimes(Ev::Write, 4).front() == 61u, "a row with its command not written the cycle after");
  }
  // WA re:PI-23 (1): a kill whose mask lands in a row's landing cycle, its
  // receive stage. The slot keeps the dead bit, and the row is dropped at
  // its turn past the kill's write bubble (PI-26): row 4, in the head slot
  // from 7, drops at K+3 = 9, row 5 at 10, its credit returned (bin
  // kill_in_rx).
  Bench b(c);
  b.demote(9, 6, 0, 0, 3);
  b.kill(6, 1u << 9, 1);   // kill_valid at 6, the mask at 7, as row 5 lands
  b.run(60);
  if (!b.clean()) return firstFail(b);
  EXPECT(b.bins.count("kill_in_rx"), "bin kill_in_rx");
  bool dropped = false;
  for (const Event &e : b.evs) dropped = dropped || (e.ev == Ev::KillDrop && e.a == 9 && e.b == kDropRow && e.c == 5 && e.t == 10);
  EXPECT(dropped, "the row landing with the kill's mask not dropped behind row 4 past the bubble");
  EXPECT(b.doneAt(9, 0) < 0, "a killed demotion sent its done");
  return "";
}

TEST(refuse_demotion_before_ack) {
  // RAU sends no direction-0 command for a warp of a kill PCA has not acked
  // (WI rev 30 (e)).
  Bench b;
  b.demote(3, 5, 10, 10, 13);
  b.kill(100, 1u << 3, 1);
  b.cmd(101, 3, 0, 6);
  b.run(140);
  EXPECT(b.failed("has not acked"), "a demotion of a killed warp before the ack passed");
  return "";
}

TEST(event_fields) {
  // READ and WRITE carry the place (WA rev 81, L4); SKID pushes (0) at s + 4
  // and pops (1) at its send; no PCA_DONE.
  Bench b = demoteRestore({}, 7, 9, 40);
  if (!b.clean()) return firstFail(b);
  bool read = false, write = false;
  std::map<unsigned, uint64_t> push;
  unsigned pops = 0;
  for (const Event &e : b.evs) {
    if (e.ev == Ev::Read) { EXPECT(e.c == 9, "READ's place"); read = true; }
    if (e.ev == Ev::Write) { EXPECT(e.c == 9, "WRITE's place"); write = true; }
    if (e.ev == Ev::Skid && e.c == 0) push[e.b] = e.t;
    if (e.ev == Ev::Skid && e.c == 1) {
      EXPECT(push.count(e.b) && push[e.b] < e.t, "a skid pop before its push");
      ++pops;
    }
  }
  EXPECT(read && write && pops == push.size() && pops > 0, "the skid's pushes and pops");
  const auto rd = b.evTimes(Ev::Read, 7);
  for (const Event &e : b.evs)
    if (e.ev == Ev::Skid && e.c == 0) EXPECT(e.t == rd[e.b] + kRowLat, "a skid push not at s + 4");
  return "";
}

// ---- SECDED ---------------------------------------------------------------------------------------

TEST(ecc_one_bit_corrected) {
  Config c;
  c.inject_park = 0;
  c.inject_row = 5;
  c.inject_bit = 300;
  c.ce_threshold = 1;
  Bench b = demoteRestore(c, 4, 8, 40);
  if (!b.clean()) return firstFail(b);
  EXPECT(b.bins.count("ecc_corrected"), "bin ecc_corrected");
  EXPECT(b.core.stats().ce == 1 && b.core.stats().ue == 0, "one ce");
  // The knob at 1: a ccv_pca_cru_err send, ue 0 and warp 0, ce_alert up,
  // kCeCountLag + kAlertLag after the check at row 5's s + 4 (F5; option A),
  // and held kAlertHold - 1 more, so its wake leads it (the wake contract).
  EXPECT(b.errs_out.size() == 1, "one cru_err message");
  const auto &[et, e] = b.errs_out[0];
  EXPECT(!e.ue && e.ce_alert && e.warp == 0, "cru_err fields");
  const auto rd = b.evTimes(Ev::Read, 4);
  EXPECT(et == rd[5] + kRowLat + kCeCountLag + kAlertLag + kAlertHold - 1, "ce_alert's cycle");
  return "";
}

TEST(alert_change_idle_held) {
  // A CSR write raises the threshold past the count with PCA idle: ce_alert
  // falls a cycle later, and its message, ue 0, goes once the level has
  // differed from the last sent kAlertHold cycles, so its wake leads it.
  Config c;
  c.inject_park = 0;
  c.inject_row = 5;
  c.inject_bit = 300;
  c.ce_threshold = 1;
  c.thr_write_at = 200;
  c.thr_write = 2;
  Bench b = demoteRestore(c, 4, 8, 40);
  if (!b.clean()) return firstFail(b);
  EXPECT(b.errs_out.size() == 2, "two cru_err messages");
  const auto &[et, e] = b.errs_out[1];
  EXPECT(!e.ue && !e.ce_alert && e.warp == 0, "the fall's fields");
  EXPECT(et == c.thr_write_at + kAlertLag + kAlertHold - 1, "the fall's cycle");
  return "";
}

TEST(ecc_two_slices_two_ce) {
  Config c;
  c.inject_park = 0;
  c.inject_row = 16;
  c.inject_bit = 3;
  c.inject_bit2 = 900;
  c.inject_two = true;
  Bench b = demoteRestore(c, 4, 8, 40);
  if (!b.clean()) return firstFail(b);
  EXPECT(b.core.stats().ce == 2, "two corrected slices, two ce");
  for (auto &x : b.rows_out) EXPECT(!x.r.ue, "a corrected row marked ue");
  return "";
}

TEST(ecc_ue_stops_restore) {
  Config c;
  c.inject_park = 0;
  c.inject_row = 6;
  c.inject_bit = 130;
  c.inject_bit2 = 131;   // one slice: a ue
  c.inject_two = true;
  Bench b = demoteRestore(c, 4, 8, 40);
  // The bench's round-trip check fires on the bad row if it went out as read
  // (F3); nothing else may fail.
  if (!b.fails.empty()) return firstFail(b);
  EXPECT(b.bins.count("ecc_ue_restore"), "bin ecc_ue_restore");
  const auto s = b.sendTimes(4);
  EXPECT(s.size() <= 7, "rows after the bad one");
  for (auto &x : b.rows_out) EXPECT(x.r.row <= 6, "a row past the bad row");
  // The ue row, and only it, goes out marked (Kernel::Parked::ue_rows; RI-87).
  unsigned marked = 0;
  for (auto &x : b.rows_out) {
    EXPECT(x.r.ue == (x.r.warp == 4 && x.r.row == 6), "a row's ue mark");
    marked += x.r.ue;
  }
  EXPECT(marked == 1, "the ue row went out unmarked");
  const long d = b.doneAt(4, 1);
  EXPECT(d > 0, "no ue done");
  bool ue_done = false;
  for (auto &[at, dn] : b.dones_out)
    if (dn.warp == 4 && dn.dir == 1) ue_done = dn.ue;
  EXPECT(ue_done, "the done's ue is clear");
  EXPECT(b.errs_out.size() == 1 && b.errs_out[0].first == uint64_t(d) && b.errs_out[0].second.ue &&
             b.errs_out[0].second.warp == 4,
         "cru_err's ue not in the done's cycle");
  return "";
}

// ---- refusals (each must fail the run) -------------------------------------------------------------

TEST(refuse_repeat_row) {
  Bench b;
  b.demote(3, 5, 0, ~0ull, 3);
  b.dms.clear();
  for (unsigned r : {0u, 1u, 1u}) b.rx_row.push_back({2 + r, RowMsg{3, r, pattern(3, r)}});
  b.run(20);
  EXPECT(b.failed("repeats or skips"), "a repeated row passed");
  return "";
}

TEST(refuse_place_held) {
  Bench b;
  b.demote(3, 5, 0, 0, 3);
  b.demote(4, 5, 30, 30, 31);
  b.run(80);
  EXPECT(b.failed("place 5 is already held, by warp 3"), "a second warp took a held place");
  return "";
}

TEST(refuse_restore_no_rows) {
  Bench b;
  b.restore(3, 5, 0);
  b.run(10);
  EXPECT(b.failed("does not hold its rows"), "a restore of an empty place passed");
  return "";
}

TEST(refuse_second_command) {
  Bench b;
  b.demote(3, 5, 0, 0, 3);
  b.cmd(1, 3, 0, 6);
  b.run(40);
  EXPECT(b.failed("a second command"), "a second command passed");
  return "";
}

TEST(refuse_mig_max) {
  Bench b;
  for (unsigned w = 0; w != kMigMax + 1; ++w) b.cmd(w, w, 0, w);
  b.run(10);
  EXPECT(b.failed("CCV_RAU_MIG_MAX"), "a fifth migration passed");
  return "";
}

TEST(refuse_row_for_restoring_warp) {
  Bench b;
  b.demote(3, 5, 0, 0, 3);
  b.restore(3, 5, 40);
  b.run(41);
  b.rx_row.push_back({41, RowMsg{3, 0, pattern(3, 0)}});
  b.run(40);
  EXPECT(b.failed("whose migration is a restore"), "a demotion row for a restoring warp passed");
  return "";
}

TEST(refuse_short_demotion) {
  Bench b;
  b.demote(3, 5, 0, ~0ull, 3);
  b.dms.clear();
  for (unsigned r = 0; r != kRows; ++r)
    if (r != 9) b.rx_row.push_back({2 + r, RowMsg{3, r, pattern(3, r)}});
  b.run(40);
  EXPECT(b.failed("repeats or skips"), "a demotion with a skipped row passed");
  return "";
}

// ---- negative controls: the model obeys, the bench (RCU, RAU, oracle) catches ---------------------------

TEST(control_pca_ecc_off) {
  Config c;
  c.brk = "pca-ecc-off";
  c.inject_park = 0;
  c.inject_row = 2;
  c.inject_bit = 77;
  Bench b = demoteRestore(c, 4, 8, 40);
  EXPECT(!b.bench_fails.empty(), "pca-ecc-off: a flipped bit restored unseen");
  return "";
}

TEST(control_pca_early_done) {
  Config c;
  c.brk = "pca-early-done";
  Bench b = demoteRestore(c, 4, 8, 40);
  EXPECT(!b.bench_fails.empty(), "pca-early-done: the done waited for credits");
  return "";
}

TEST(control_pca_kill_early_ack) {
  Config c;
  c.brk = "pca-kill-early-ack";
  Bench b(c);
  b.demote(3, 2, 0, 0, 3);
  b.restore(3, 2, 40);
  b.kill(46, 1u << 3, 1);
  b.run(150);
  EXPECT(!b.bench_fails.empty(), "pca-kill-early-ack: the ack waited for credits");
  return "";
}

TEST(control_pca_interleave) {
  // restore_queue_back_to_back with the control (WA's, test-plan A2): a
  // restore's row 16 goes after the next restore's row 0, and RCU's order
  // check fails it.
  Config c;
  c.brk = "pca-interleave";
  Bench b(c);
  b.demote(1, 3, 0, 0, 3);
  b.demote(2, 4, 0, 30, 3);
  b.restore(1, 3, 120);
  b.restore(2, 4, 121);
  b.run(400);
  bool seen = false;
  for (const std::string &f : b.bench_fails) seen = seen || f.find("is next") != std::string::npos;
  EXPECT(seen, "pca-interleave: the interleaved rows went unnoticed");
  return "";
}

TEST(control_early_restore_done) {
  // The stub's control, kept for the model: the restore's done and PCs
  // before its first row, the rows 40 cycles on (check-kernel's swap run:
  // RCU refuses the restored warp's read).
  Config c;
  c.brk = "early-restore-done";
  Bench b = demoteRestore(c, 4, 8, 40);
  int64_t done = -1, div = -1, row0 = -1;
  for (const auto &[t, d] : b.dones_out) if (d.warp == 4 && d.dir == 1 && done < 0) done = int64_t(t);
  for (const auto &[t, d] : b.divs_out) if (d.warp == 4 && div < 0) div = int64_t(t);
  for (const auto &s : b.rows_out) if (s.r.warp == 4 && row0 < 0) row0 = int64_t(s.t);
  EXPECT(done >= 0 && div >= 0 && row0 >= 0, "early-restore-done: a done, the PCs and the rows");
  EXPECT(done + 30 < row0 && div + 30 < row0, "early-restore-done: the rows did not trail the done and PCs");
  EXPECT(b.rows_out.size() == kRows, "early-restore-done: the restore's rows still go");
  return "";
}

TEST(control_pca_read_after_kv) {
  // kill_mid_restore_pipe_dropped with a read in the mask's cycle: the row
  // escapes the mask's drop and is sent after it.
  Config c;
  c.brk = "pca-read-after-kv";
  Bench b(c);
  b.demote(3, 2, 0, 0, 3);
  b.restore(3, 2, 40);
  b.kill(43, 1u << 3, 1);
  b.run(150);
  bool seen = false;
  for (const std::string &f : b.bench_fails) seen = seen || f.find("after its kill's mask") != std::string::npos;
  EXPECT(seen, "pca-read-after-kv: the killed restore's late row went unnoticed");
  return "";
}

TEST(control_pca_kill_pipe_sends) {
  // The same with the mask dropping nothing read ahead.
  Config c;
  c.brk = "pca-kill-pipe-sends";
  Bench b(c);
  b.demote(3, 2, 0, 0, 3);
  b.restore(3, 2, 40);
  b.kill(43, 1u << 3, 1);
  b.run(150);
  bool seen = false;
  for (const std::string &f : b.bench_fails) seen = seen || f.find("after its kill's mask") != std::string::npos;
  EXPECT(seen, "pca-kill-pipe-sends: a killed pipe row went unnoticed");
  return "";
}

TEST(control_pca_fet_early) {
  // FET (a)'s mutant (WA re:PI-16 (3)): the divergence state sent from the
  // row-0 read's decision, at s + 1, blind to a kill_valid there.
  for (const char *brk : {"", "pca-fet-early"}) {
    Config c;
    c.brk = brk;
    Bench b(c);
    b.demote(1, 3, 0, 0, 3);
    b.restore(1, 3, 40);
    b.kill(40, 1u << 20, 1);   // another warp's kill, its flop high at s (row 0 reads at s = 41, R5): its bubble 42 to 44
    b.run(150);
    if (!*brk) {
      if (!b.clean()) return firstFail(b);
      EXPECT(b.divs_out.size() == 5 && b.divs_out[0].first == 45, "the state not at the bubble's end past a kill_valid at s");
    } else {
      bool seen = false;
      for (const std::string &f : b.bench_fails) seen = seen || f.find("the kill's bubble") != std::string::npos;
      EXPECT(seen, "pca-fet-early: the state sent in the kill's bubble went unnoticed");
    }
  }
  return "";
}

TEST(control_pca_kill_keeps_late) {
  // kill_mid_demote with the late rows kept: they wait for a command that
  // never comes, holding the kill's warp, so the kill is never acked.
  Config c;
  c.brk = "pca-kill-keeps-late";
  Bench b(c);
  b.demote(9, 6, 0, 0, 3);
  b.kill(6, 1u << 9, 1);
  b.run(60);
  EXPECT(!b.ack, "pca-kill-keeps-late: the kill was acked with late rows kept");
  EXPECT(!b.bins.count("dead_row"), "pca-kill-keeps-late: a late row was dropped");
  return "";
}

// ---- the restore bound (CCV_PCA_RESTORE_BOUND, WA re:TI-703) ----------------------------------------------

// Three back-to-back restores at RCU's K = 4, the bound's worst case (the
// third queued behind the second's last rows), at either loop.
static Bench restoreBoundRun(bool comb, unsigned bound) {
  Config c;
  c.comb = comb;
  c.restore_bound = bound;
  Bench b(c);
  b.loop_d = comb ? 8 : 9;
  b.spacing = 4;
  b.demote(1, 3, 0, 0, 3);
  b.demote(2, 4, 0, 30, 3);
  b.demote(5, 7, 0, 60, 3);
  b.restore(1, 3, 120);
  b.run(200);
  b.restore(2, 4, 320);
  b.restore(5, 7, 320 + 1);
  b.run(400);
  return b;
}

TEST(restore_bound_k4) {
  for (bool comb : {false, true}) {
    Bench b = restoreBoundRun(comb, kRestoreBound);
    EXPECT(b.clean(), "restore bound: back-to-back restores at K = 4 failed");
    const auto &v = b.core.stats().valid_to_credit;
    EXPECT(v.size() == 3 && *std::max_element(v.begin(), v.end()) == kRestoreBound,
           "restore bound: the worst restore at K = 4 is not the param's " + std::to_string(kRestoreBound));
  }
  return "";
}

TEST(control_restore_bound) {
  // One cycle under the param (80): the third restore's 80 must fail it.
  for (bool comb : {false, true}) {
    Bench b = restoreBoundRun(comb, kRestoreBound - 1);
    EXPECT(b.failed("CCV_PCA_RESTORE_BOUND"), "restore bound one under the param: the restore at the bound went unnoticed");
  }
  return "";
}

// ---- clock gating ----------------------------------------------------------------------------------------

TEST(clock_enable_idle) {
  Bench b;
  b.run(10);
  b.demote(3, 5, 10, 10, 13);
  b.run(80);
  if (!b.clean()) return firstFail(b);
  EXPECT(b.core.stats().idle_cycles > 50, "idle cycles not counted");
  EXPECT(!b.core.enabled(), "the enable stayed on with PCA empty");
  bool wake = false, idle = false;
  for (const Event &e : b.evs) {
    wake = wake || (e.ev == Ev::Idle && e.a == 0);
    idle = idle || (e.ev == Ev::Idle && e.a == 1 && wake);
  }
  EXPECT(wake && idle, "no wake and idle events");
  return "";
}

// ---- --table: the 3 x 2 restore table and the kill ack, for WA (A3, E8) ----------------------------

/// --loops: a lone restore's row sends, row k+4 after row k, by loop mode and read-ahead.
void loops() {
  for (bool comb : {false, true})
    for (unsigned ra : {2u, 3u}) {
      Config c;
      c.comb = comb;
      c.read_ahead = ra;
      Bench b = demoteRestore(c, 7, 9, 40);
      const auto s = b.sendTimes(7);
      std::printf("%-8s read-ahead %u: %s cmd->done %ld; s[k+4]-s[k]:", comb ? "COMB" : "REG_LATE", ra,
                  b.clean() ? "clean" : "FAIL", b.doneAt(7, 1) - 40);
      for (unsigned k = 0; k + 4 < s.size(); ++k) std::printf(" %u", unsigned(s[k + 4] - s[k]));
      std::printf("\n");
    }
}

void table() {
  std::printf("restore timing (cycles), one restore, command landing at PCA to its done's send, and\n"
              "first valid (row 0's send) to the last credit in PCA's count; median/worst over\n"
              "back-to-back restores of three warps\n");
  std::printf("%-10s %-14s %-16s %-16s\n", "loop", "RCU", "cmd->done", "valid->credit");
  for (bool comb : {false, true})
    for (unsigned sp : {1u, 4u}) {
      Config c;
      c.comb = comb;
      Bench b(c);
      b.spacing = sp;
      b.demote(1, 3, 0, 0, 3);
      b.demote(2, 4, 0, 30, 3);
      b.demote(5, 7, 0, 60, 3);
      b.restore(1, 3, 120);
      b.run(200);
      b.restore(2, 4, 320);
      b.restore(5, 7, 320 + 1);
      b.run(400);
      auto mw = [](std::vector<unsigned> v) {
        std::sort(v.begin(), v.end());
        return v.empty() ? std::string("-") : std::to_string(v[v.size() / 2]) + "/" + std::to_string(v.back());
      };
      std::printf("%-10s %-14s %-16s %-16s%s\n", comb ? "COMB 8" : "REG_LATE 9", sp == 1 ? "R idle" : "idle-R K=4",
                  mw(b.core.stats().cmd_to_done).c_str(), mw(b.core.stats().valid_to_credit).c_str(),
                  b.clean() ? "" : "  (run failed)");
    }
  std::printf("\nkill_ack (kill_valid to ack high), the second of two back-to-back restores killed at\n"
              "each cycle of its rows, behind the first's live rows:\n");
  for (bool comb : {false, true})
    for (unsigned sp : {1u, 4u}) {
      unsigned worst = 0;
      for (uint64_t kv = 120; kv != 220; ++kv) {
        Config c;
        c.comb = comb;
        c.brk = "no-ack-bound";
        Bench b(c);
        b.spacing = sp;
        b.demote(1, 3, 0, 0, 3);
        b.demote(2, 4, 0, 30, 3);
        b.restore(1, 3, 120);
        b.restore(2, 4, 121);
        b.kill(kv, 1u << 2, 1);
        b.run(400);
        if (!b.sendTimes(2).empty() && b.ack) worst = std::max(worst, unsigned(b.ack_t - kv));
      }
      std::printf("  %-10s %-11s worst %u, bound %u\n", comb ? "COMB" : "REG_LATE", sp == 1 ? "R idle" : "idle-R K=4",
                  worst, kKillAckBound);
    }
  std::printf("\nkill_ack, a lone restore killed at each cycle of its rows:\n");
  for (bool comb : {false, true}) {
    unsigned worst = 0;
    uint64_t at = 0;
    for (uint64_t kv = 40; kv != 110; ++kv) {
      Config c;
      c.comb = comb;
      c.brk = "no-ack-bound";
      Bench b(c);
      b.demote(3, 2, 0, 0, 3);
      b.restore(3, 2, 40);
      b.kill(kv, 1u << 3, 1);
      b.run(200);
      if (b.ack && b.ack_t - kv > worst) { worst = unsigned(b.ack_t - kv); at = kv; }
    }
    std::printf("  %-10s worst %u (kill_valid at command + %llu), bound %u\n", comb ? "COMB" : "REG_LATE", worst,
                (unsigned long long)(at - 40), kKillAckBound);
  }
}

} // namespace

// ---- the random bench (PCA tab, "Random bench"; re:PI-6 (K10)) -----------------------------
//
// RAU, RCU and FET as a random, in-contract environment: demotions to free
// places, restores of parked warps, at most CCV_RAU_MIG_MAX migrations
// outstanding, rows before or after their command, the divergence state
// early or late, RCU's write spacing 1 to 4, its demotion stream's gap 1 to
// K, both credit loops, and at most one kill a run, landing on any mix of
// moving and parked warps; a killed warp is demoted afresh after the ack.
// The bench's own checks (credits, restored data, divergence state, done
// after every credit, RCU's restore order, the ack's credits) and the
// model's refusals hold every run; every migration that was not killed
// finishes. A fixed seed set, so a failure names its seed.

bool trace_rand = false;   ///< --seed: the random bench's commands, dones and kill

struct RandResult {
  std::string fail;
  std::set<std::string> bins;
  unsigned migrations = 0, max_ack = 0;
  uint64_t fet_wait = 0, div_wait = 0, max_close = 0;   ///< R10's figures (WA re:PI-18 (a))
  uint64_t max_last_done = 0;                           ///< a demotion's last row landing to its done
  unsigned max_c2d = 0, max_v2c = 0;                    ///< a restore's command to done, first valid to last credit
  unsigned max_ww = 0;                                  ///< the longest demotion write wait
  unsigned max_r16 = 0;                                 ///< a demotion's row-16 write to its done
  std::vector<std::pair<uint64_t, unsigned>> dones;     ///< (cycle, warp << 1 | dir)
};

/// fet_credits: ccv_fet_pca_mig's credits (R10; WA re:PI-18 (B) at 1). close:
/// demotions back to back, each state landing with its command (RAU's order
/// at its tightest, E14), so the states come one a cycle.
FILE *g_trace = nullptr;   ///< --div-trace: pca_div's lockstep trace of each run

/// randomRun's opts: no restores, no kill, R1's receive stage on, off, COMB's
/// credit loop (the RTL's sender mode) after the pick.
enum : unsigned { kRandDemoteOnly = 1, kRandNoKill = 2, kRandRx = 4, kRandNoRx = 8, kRandComb = 16, kRandR11 = 32 };
FILE *g_rtrace = nullptr;   ///< --row-trace: pca_eng's lockstep trace of each run

RandResult randomRun(uint32_t seed, uint64_t cycles, const char *brk = "", unsigned fet_credits = kDepth,
                     bool close = false, unsigned opts = 0) {
  std::mt19937 rng(seed);
  auto pick = [&](unsigned n) { return unsigned(rng() % n); };
  Config c;
  c.comb = pick(2);
  if (opts & kRandComb) c.comb = true;   // after the pick: the rest of the seed's draws unchanged
  c.brk = brk;
  c.restore_bound = kRestoreBound;  // RCU's write rate is K <= 4 here (spacing 1-4)
  if (opts & kRandRx) c.rx = true;
  if (opts & kRandNoRx) c.rx = false;   // Config::rx is on by default (WA re:PI-23 (1))
  if (opts & kRandR11) c.r11 = true;
  Bench b(c);
  b.fet_cred = fet_credits;
  b.trace = g_trace;
  b.rtrace = g_rtrace;
  std::vector<uint64_t> dem_at(kWarps, 0);
  b.loop_d = c.comb ? 8 : 9;
  b.spacing = 1 + pick(4);
  b.dm_gap = 1 + pick(kRowGapK);
  enum St { Free, Demoting, Parked, Restoring, Dead };
  std::vector<St> st(kWarps, Free);
  std::vector<unsigned> place(kWarps, 0), salt(kWarps, 0);
  std::vector<bool> place_free(kPlaces, true);
  unsigned outstanding = 0;
  size_t dones_seen = 0;
  uint64_t last_cmd = 0, last_div = 0;
  const bool with_kill = pick(3) != 0 && !(opts & kRandNoKill);
  const uint64_t kill_at = 150 + pick(unsigned(cycles / 2));
  bool killed = false, acked = false;
  uint32_t kill_mask = 0;
  RandResult res;
  const uint64_t stim_end = cycles - 400;   // then drain
  for (uint64_t i = 0; i != cycles; ++i) {
    const uint64_t t = b.t;
    // Dones in: a demotion's parks its warp, a restore's frees its place.
    for (; dones_seen != b.dones_out.size(); ++dones_seen) {
      const Done &d = b.dones_out[dones_seen].second;
      if (trace_rand) std::printf("    t=%llu done warp %u dir %u\n", (unsigned long long)b.dones_out[dones_seen].first, d.warp, d.dir);
      if (st[d.warp] == Dead) continue;
      res.dones.push_back({b.dones_out[dones_seen].first, d.warp << 1 | d.dir});
      if (d.dir == 0 && st[d.warp] == Demoting) {
        st[d.warp] = Parked;
        res.max_close = std::max(res.max_close, b.dones_out[dones_seen].first - dem_at[d.warp]);
        res.max_last_done = std::max(res.max_last_done, b.dones_out[dones_seen].first - b.last_row_at[d.warp]);
      } else if (d.dir == 1 && st[d.warp] == Restoring) {
        st[d.warp] = Free;
        place_free[place[d.warp]] = true;
      } else {
        res.fail = "a done for warp " + std::to_string(d.warp) + " in no migration of that direction";
        return res;
      }
      --outstanding;
    }
    // The ack: the killed warps' places are free again (RAU frees them, E2),
    // and the warps may be demoted afresh.
    if (killed && !acked && b.ack) {
      acked = true;
      res.max_ack = unsigned(b.ack_t - kill_at);
      for (unsigned w = 0; w != kWarps; ++w)
        if (st[w] == Dead) {
          st[w] = Free;
          if (place[w] < kPlaces) place_free[place[w]] = true;
        }
    }
    // The kill: only with no command in flight, so none lands after it.
    if (with_kill && !killed && t >= kill_at && b.cmds.empty()) {
      for (unsigned w = 0; w != kWarps; ++w)
        if (st[w] != Free && pick(2)) kill_mask |= 1u << w;
      if (!kill_mask) kill_mask = 1u << pick(kWarps);
      b.kill(t, kill_mask, 1);
      // RCU stops a killed warp's demotion at a row boundary and FET sends no
      // more of its state; what is already on the wire still lands (Kill).
      // The driver queues nothing ahead, so all of it is the killed lifetime's.
      b.dms.erase(std::remove_if(b.dms.begin(), b.dms.end(), [&](const Bench::Dm &d) { return kill_mask >> d.w & 1u; }),
                  b.dms.end());
      // FET sends no state of a killed warp it has not sent (R10: what it
      // has sent is in PCA's slots, or still landing).
      b.fet_q.erase(std::remove_if(b.fet_q.begin(), b.fet_q.end(),
                                   [&](const Bench::FetItem &d) { return kill_mask >> d.second.warp & 1u; }),
                    b.fet_q.end());
      if (trace_rand) std::printf("    t=%llu kill mask %08x\n", (unsigned long long)t, kill_mask);
      killed = true;
      for (unsigned w = 0; w != kWarps; ++w) {
        if (!(kill_mask >> w & 1u)) continue;
        if (st[w] == Demoting || st[w] == Restoring) --outstanding;
        if (st[w] == Free) { st[w] = Dead; place[w] = kPlaces; continue; }
        st[w] = Dead;   // its place stays held until the ack
      }
    }
    if (t < stim_end && (close || pick(4) == 0) && outstanding < kMigMax && (!killed || acked || t > kill_at + 2)) {
      const uint64_t at = std::max(last_cmd, t + 1);
      std::vector<unsigned> cand;
      const bool restore = (close ? pick(4) == 0 : pick(2)) && !(opts & kRandDemoteOnly);
      for (unsigned w = 0; w != kWarps; ++w)
        if (st[w] == (restore ? Parked : Free)) cand.push_back(w);
      std::vector<unsigned> places;
      for (unsigned p = 0; p != kPlaces; ++p)
        if (place_free[p]) places.push_back(p);
      if (!cand.empty() && (restore || !places.empty())) {
        const unsigned w = cand[pick(unsigned(cand.size()))];
        if (trace_rand) std::printf("    t=%llu %s warp %u place %u at %llu\n", (unsigned long long)t, restore ? "restore" : "demote", w, restore ? place[w] : 99u, (unsigned long long)at);
        if (restore) {
          b.restore(w, place[w], at);
          st[w] = Restoring;
        } else {
          const unsigned p = places[pick(unsigned(places.size()))];
          place_free[p] = false;
          place[w] = p;
          // RAU's order (WA re:PI-14 (2), every demotion): PCA's command no
          // later than 2 cycles after RCU's and FET's, so RCU's first row and
          // FET's state land no earlier than the command's cycle. A relaunched
          // warp's dead bit, which only its command clears, then never drops
          // them. row_before_cmd stays a directed test's bin.
          const uint64_t rows_at = std::max<uint64_t>(at + pick(16), 2) - 2;   // row 0 lands at rows_at + 2
          const uint64_t div_at = close ? at : std::max(last_div + 1, at + pick(40));
          last_div = div_at;
          b.demote(w, p, at, rows_at, div_at, ++salt[w]);
          dem_at[w] = at;
          st[w] = Demoting;
        }
        last_cmd = at;
        ++outstanding;
        ++res.migrations;
      }
    }
    b.step();
  }
  res.bins = b.bins;
  res.fet_wait = b.fet_wait_max;
  res.div_wait = b.core.stats().max_div_wait;
  res.max_ww = b.core.stats().max_write_wait;
  res.max_r16 = b.core.stats().max_r16_done;
  for (unsigned v : b.core.stats().cmd_to_done) res.max_c2d = std::max(res.max_c2d, v);
  for (unsigned v : b.core.stats().valid_to_credit) res.max_v2c = std::max(res.max_v2c, v);
  if (!b.clean()) { res.fail = firstFail(b); return res; }
  for (unsigned w = 0; w != kWarps; ++w)
    if (st[w] == Demoting || st[w] == Restoring) {
      res.fail = "warp " + std::to_string(w) + "'s migration never finished";
      return res;
    }
  if (killed && !acked) res.fail = "the kill was never acked";
  return res;
}

TEST(random_bench) {
  std::set<std::string> bins;
  unsigned migrations = 0, max_ack = 0;
  for (uint32_t seed = 1; seed <= 200; ++seed) {
    const RandResult r = randomRun(seed, 3000);
    if (!r.fail.empty()) return "seed " + std::to_string(seed) + ": " + r.fail;
    bins.insert(r.bins.begin(), r.bins.end());
    migrations += r.migrations;
    max_ack = std::max(max_ack, r.max_ack);
  }
  // The same seeds with R1's receive stage off (CCV_PCA_RX=0), which stays
  // a supported mode.
  for (uint32_t seed = 1; seed <= 200; ++seed) {
    const RandResult r = randomRun(seed, 3000, "", kDepth, false, kRandNoRx);
    if (!r.fail.empty()) return "rx off seed " + std::to_string(seed) + ": " + r.fail;
    max_ack = std::max(max_ack, r.max_ack);
  }
  if (verbose) std::printf("    random bench: 200 seeds, %u migrations, kill ack worst %u\n", migrations, max_ack);
  // Ten: row_before_cmd is outside RAU's order (WA re:PI-14 (2)), a
  // directed test's bin only.
  for (const char *bin : {"restore_queue_2", "restore_back_to_back", "kill_mid_demote", "kill_mid_restore",
                          "kill_queued_restore", "demote_restore_overlap", "div_before_rows",
                          "bank_stall", "dead_row", "write_guard"})
    EXPECT(bins.count(bin), std::string("random bench: bin ") + bin + " never reached");
  EXPECT(max_ack <= kKillAckBound, "random bench: a kill ack past the bound");
  // R10 (WA re:PI-18): FET's credits return at the RF write or the drop.
  // At one credit, and with a migration every cycle (close mode: each
  // state with its command), the same seeds stay clean and every state
  // lands no later than its command, so it never waits in its slot.
  for (const bool close : {false, true})
    for (uint32_t seed = 1; seed <= 100; ++seed) {
      const RandResult r = randomRun(seed, 3000, "", 1, close);
      if (!r.fail.empty())
        return std::string(close ? "close" : "one-credit") + " seed " + std::to_string(seed) + ": " + r.fail;
      EXPECT(r.div_wait == 0, "random bench: a state waited in its slot for its command");
    }
  // Its controls: the same seeds catch a done before its credits, an ack
  // before the killed warps' credits, R9's guard two cycles late (the write
  // wait's assertion at 6, WA re:PI-16 (3)) and FET's state sent at s+1,
  // a cycle early and blind to the kill's bubble.
  for (const char *brk : {"pca-early-done", "pca-kill-early-ack", "pca-write-guard-7", "pca-fet-early"}) {
    bool caught = false;
    for (uint32_t seed = 1; seed <= 200 && !caught; ++seed) caught = !randomRun(seed, 3000, brk).fail.empty();
    EXPECT(caught, std::string("random bench: ") + brk + " went unnoticed");
  }
  return "";
}

// WA re:PI-13 (2) (i), (ii): each restore's 17 rows, send and credit landing
// cycles from its row 0's send, at idle-R K = 4 and R idle, under both
// loops: three back-to-back restores (the table's), and one restore with a
// demotion beside it (RCU runs one of each at a time, WA-12 (2)), the
// demotion's rows at the K form's gap (RA 202 (2)).
void rowsReport() {
  auto dump = [](const Bench &b, const char *what) {
    std::map<unsigned, std::vector<std::pair<uint64_t, uint64_t>>> per;   // warp -> (send, land)
    std::vector<unsigned> order;
    for (size_t i = 0; i != b.rows_out.size(); ++i) {
      const unsigned w = b.rows_out[i].r.warp;
      if (!per.count(w)) order.push_back(w);
      per[w].push_back({b.rows_out[i].t, b.lands[i].first});
    }
    const auto v2c = b.core.stats().valid_to_credit;
    for (size_t k = 0; k != order.size(); ++k) {
      const auto &rs = per[order[k]];
      const uint64_t t0 = rs.front().first;
      std::printf("  %s, restore %zu (warp %u)%s: valid->credit %s\n    send:", what, k + 1, order[k],
                  b.clean() ? "" : " (run failed)", k < v2c.size() ? std::to_string(v2c[k]).c_str() : "-");
      for (auto &[st, ld] : rs) std::printf(" %3llu", (unsigned long long)(st - t0));
      std::printf("\n    land:");
      for (auto &[st, ld] : rs) std::printf(" %3llu", (unsigned long long)(ld - t0));
      std::printf("\n");
    }
  };
  for (bool comb : {true, false})
    for (unsigned sp : {4u, 1u}) {
      char what[96];
      Config c;
      c.comb = comb;
      {
        Bench b(c);
        b.spacing = sp;
        b.demote(1, 3, 0, 0, 3);
        b.demote(2, 4, 0, 30, 3);
        b.demote(5, 7, 0, 60, 3);
        b.restore(1, 3, 120);
        b.run(200);
        b.restore(2, 4, 320);
        b.restore(5, 7, 320 + 1);
        b.run(400);
        std::snprintf(what, sizeof what, "%s %s, back to back", comb ? "COMB" : "REG_LATE", sp == 4 ? "K=4" : "R idle");
        dump(b, what);
      }
      {
        Bench b(c);
        b.spacing = sp;
        b.dm_gap = sp;
        b.demote(1, 3, 0, 0, 3);
        b.restore(1, 3, 120);
        b.demote(6, 8, 120, 120, 123);   // place 8: the other parity from 3, so banks meet
        b.run(300);
        std::snprintf(what, sizeof what, "%s %s, demotion beside", comb ? "COMB" : "REG_LATE", sp == 4 ? "K=4" : "R idle");
        dump(b, what);
        std::printf("    demotion: done at %+ld from the restore's command, bank_stall %u, max_write_wait %u\n",
                    b.doneAt(6, 0) - 120, unsigned(b.core.stats().bank_stall), unsigned(b.core.stats().max_write_wait));
      }
    }
}

int main(int argc, char **argv) {
  for (int i = 1; i != argc; ++i)
    if (!std::strcmp(argv[i], "-v")) verbose = true;
    else if (!std::strcmp(argv[i], "--table")) { table(); return 0; }
    else if (!std::strcmp(argv[i], "--rows")) { rowsReport(); return 0; }
    else if (!std::strcmp(argv[i], "--loops")) { loops(); return 0; }
    else if (!std::strcmp(argv[i], "--div-trace") && i + 2 < argc) {
      // pca_div's RTL bench input (test/pca/div_tb.cpp): DIR, then N seeds
      // each at 4 credits, at 1, and in close mode, and the directed kills
      // around a state (WA re:PI-18 (2) (ii)), one file each.
      const std::string dir = argv[++i];
      const unsigned n = unsigned(std::atoi(argv[++i]));
      unsigned files = 0;
      auto open = [&](const std::string &name) {
        g_trace = std::fopen((dir + "/" + name + ".trace").c_str(), "w");
        if (!g_trace) { std::perror(name.c_str()); std::exit(2); }
        ++files;
      };
      for (uint32_t seed = 1; seed <= n; ++seed)
        for (unsigned mode = 0; mode != 3; ++mode) {
          open("rand" + std::to_string(seed) + "_" + "n1c"[mode]);
          const RandResult r = randomRun(seed, 3000, "", mode == 1 ? 1 : kDepth, mode == 2);
          std::fclose(g_trace);
          if (!r.fail.empty()) { std::printf("seed %u mode %u: %s\n", seed, mode, r.fail.c_str()); return 1; }
        }
      for (uint64_t m : {12, 13}) {
        open("kill_at_" + std::to_string(m));
        Bench b = [&] { Bench x; x.trace = g_trace; x.demote(5, 1, 10, 12, 12); x.kill(m - 1, 1u << 5, 1); x.run(200); return x; }();
        std::fclose(g_trace);
        if (!b.clean()) { std::printf("kill_at_%llu: not clean\n", (unsigned long long)m); return 1; }
      }
      g_trace = nullptr;
      std::printf("div-trace: %u files in %s\n", files, dir.c_str());
      return 0;
    }
    else if (!std::strcmp(argv[i], "--row-trace") && i + 3 < argc) {
      // pca_eng's RTL bench input (test/pca/eng_tb.cpp): DIR, N seeds, and
      // the scope the RTL has reached ("demote": demotions alone, no kill),
      // each seed normal and close, under R1's receive stage; then the
      // directed rows before their command (Q2).
      const std::string dir = argv[++i];
      const unsigned n = unsigned(std::atoi(argv[++i]));
      const std::string scope = argv[++i];
      // "restore" adds the restores, at COMB's credit loop (the RTL's
      // sender), with ECC flips and restores back to back directed.
      // "kill" is restore's with the kill: the random runs take one (two in
      // three seeds), and the directed kills below sweep its cycle.
      if (scope != "demote" && scope != "restore" && scope != "kill") {
        std::printf("row-trace: unknown scope %s\n", scope.c_str());
        return 2;
      }
      const bool kill = scope == "kill", rst = scope == "restore" || kill;
      // Every row trace runs under R11 (PI-25): pca_eng's done decides from flops.
      const unsigned opts = kRandR11 | (kill  ? kRandRx | kRandComb
                                        : rst ? kRandNoKill | kRandRx | kRandComb
                                              : kRandDemoteOnly | kRandNoKill | kRandRx);
      unsigned files = 0;
      auto open = [&](const std::string &name) {
        g_rtrace = std::fopen((dir + "/" + name + ".trace").c_str(), "w");
        if (!g_rtrace) { std::perror(name.c_str()); std::exit(2); }
        ++files;
      };
      for (uint32_t seed = 1; seed <= n; ++seed)
        for (bool close : {false, true}) {
          open("rand" + std::to_string(seed) + (close ? "_c" : "_n"));
          const RandResult r = randomRun(seed, 3000, "", kDepth, close, opts);
          std::fclose(g_rtrace);
          if (!r.fail.empty()) { std::printf("seed %u close %d: %s\n", seed, close, r.fail.c_str()); return 1; }
        }
      for (unsigned lead : {0u, 1u, 5u, 14u}) {
        // A demotion whose rows land lead cycles ahead of its command, then
        // a second right behind it.
        // Lead 0 is the row landing with its command (WA re:PI-23 (2)).
        open(lead ? "before_cmd_" + std::to_string(lead) : std::string("with_cmd"));
        Config c;
        c.rx = true;
        c.r11 = true;
        Bench b(c);
        b.rtrace = g_rtrace;
        b.demote(4, 1, 20, 18 - lead, 21);   // row 0 lands at rows_at + 2
        b.demote(9, 7, 22, 40, 23);
        b.run(150);
        std::fclose(g_rtrace);
        if (!b.clean()) { std::printf("lead %u: %s\n", lead, firstFail(b).c_str()); return 1; }
      }
      // Restores: one with each kind of flip (one slice corrected, two
      // slices, a ue at rows 0, 6 and 16, a ce at rows 1 and 3), at K = 1
      // and at idle-R's K = 4; then four back to back (a queue of 3 behind
      // the reader) from places of both banks' parities.
      // rr_csr: rr_ce's, then a CSR write raises the threshold past the
      // count with PCA idle, so ce_alert falls and its message goes alone,
      // led by its wake (pca_cru_err's alert term).
      struct Inj { const char *name; unsigned row, bit, bit2; bool two; unsigned spacing; uint64_t thr_at = 0; };
      const Inj injs[] = {{"rr_plain", 0, 0, 0, false, 1},  {"rr_ce", 5, 300, 0, false, 1},
                          {"rr_csr", 5, 300, 0, false, 1, 200},
                          {"rr_ce_k4", 5, 300, 0, false, 4}, {"rr_ce2", 16, 3, 900, true, 1},
                          {"rr_ue0", 0, 130, 131, true, 1},  {"rr_ue6", 6, 130, 131, true, 1},
                          {"rr_ue16", 16, 1000, 1023, true, 1},
                          // A ce on rows 1 and 3, each read with the next
                          // row right behind it: the ECC event's row is its
                          // own (CCV_MUT_ENG_ECC_ROW).
                          {"rr_ce_r1", 1, 300, 0, false, 1}, {"rr_ce_r3", 3, 700, 0, false, 1},
                          // Flips pca_eng's own injection can make (ERR_CTRL's
                          // INJECT: data bit 0 of one slice, and bit 1 with
                          // two), for test/pca/run-rtl.sh's --rtl-inj runs: a
                          // ce in slice 3, a ue in slice 4.
                          {"rr_rinj_ce", 5, 384, 0, false, 1}, {"rr_rinj_ue", 6, 512, 513, true, 1}};
      for (const Inj &j : injs) {
        if (!rst) break;
        open(j.name);
        Config c;
        c.comb = true;
        c.r11 = true;
        if (std::strcmp(j.name, "rr_plain")) {
          c.inject_park = 0;
          c.inject_row = j.row;
          c.inject_bit = j.bit;
          c.inject_bit2 = j.bit2;
          c.inject_two = j.two;
          // A threshold of one: a corrected flip raises ce_alert, so the
          // trace carries pca_cru_err's change message, and the ue runs
          // their pulse (step 3b-2).
          c.ce_threshold = 1;
          c.thr_write_at = j.thr_at;
          c.thr_write = 2;
        }
        Bench b(c);
        b.rtrace = g_rtrace;
        b.spacing = j.spacing;
        b.demote(4, 8, 0, 0, 3);
        b.restore(4, 8, 40);
        b.run(260);
        std::fclose(g_rtrace);
        if (!b.fails.empty()) { std::printf("%s: %s\n", j.name, firstFail(b).c_str()); return 1; }
      }
      if (rst) {
        open("rr_queue");
        Config c;
        c.comb = true;
        c.r11 = true;
        Bench b(c);
        b.rtrace = g_rtrace;
        // One command a cycle at most, as on the wire.
        b.demote(1, 3, 0, 0, 3);
        b.demote(2, 4, 30, 30, 33);
        b.demote(5, 7, 60, 60, 63);
        b.demote(6, 10, 90, 90, 93);
        b.restore(1, 3, 150);
        b.restore(2, 4, 151);
        b.restore(5, 7, 152);
        b.restore(6, 10, 153);
        b.run(450);
        std::fclose(g_rtrace);
        if (!b.clean()) { std::printf("rr_queue: %s\n", firstFail(b).c_str()); return 1; }
        if (!b.bins.count("restore_back_to_back")) { std::printf("rr_queue: no back-to-back restore\n"); return 1; }
        // pca_eng's done pick under contention: a restore's done taken
        // over a lower warp's demotion ready with it (done_order), and two
        // demotions ready at once (done_two). The offset is searched for.
        const struct { const char *name, *bin; } picks[] = {{"done_order", "done_restore_first"},
                                                            {"done_two", "done_two_demotions"},
                                                            {"done_two_lo", "done_two_demotions"}};
        for (const auto &pk : picks) {
          // done_two_lo: the state's warp the lower, so pca_eng's pick
          // takes div_in's own warp in its cycle.
          const bool two = !std::strncmp(pk.name, "done_two", 8), lo = !std::strcmp(pk.name, "done_two_lo");
          const unsigned wa = lo ? 2 : 9, wb = lo ? 9 : 2;
          auto make = [&](unsigned at, FILE *rt) {
            Config c;
            c.comb = true;
            c.r11 = true;
            auto b = std::make_unique<Bench>(c);
            b->rtrace = rt;
            if (two) {
              // Warp wa's rows first, its state late (at); wb's state
              // early, so wb's row 16 closes it as wa's state comes.
              b->demote(wa, 3, 0, 0, ~0ull);
              b->demote(wb, 5, 1, 20, ~0ull);
              b->fetState(5, wb);
              b->fetState(at, wa);
            } else {
              b->demote(9, 3, 0, 0, 3);
              b->restore(9, 3, 40);
              b->demote(2, 5, 41, 41, at);
            }
            b->run(300);
            return b;
          };
          unsigned found = ~0u;
          for (unsigned at = 30; at < 200 && found == ~0u; ++at)
            if (auto b = make(at, nullptr); b->clean() && b->bins.count(pk.bin)) found = at;
          if (found == ~0u) { std::printf("%s: no offset gives %s\n", pk.name, pk.bin); return 1; }
          open(pk.name);
          auto b = make(found, g_rtrace);
          std::fclose(g_rtrace);
          if (!b->clean()) { std::printf("%s: %s\n", pk.name, firstFail(*b).c_str()); return 1; }
        }
      }
      if (kill) {
        // The directed kills, each at the RTL's configuration: a check the
        // model must pass before its trace is kept.
        auto keep = [&](const std::string &name, auto &&setup, uint64_t cycles) {
          Config c;
          c.rx = true;
          c.comb = true;
          c.r11 = true;
          open(name);
          Bench b(c);
          b.rtrace = g_rtrace;
          setup(b);
          b.run(cycles);
          std::fclose(g_rtrace);
          if (!b.clean()) { std::printf("%s: %s\n", name.c_str(), firstFail(b).c_str()); std::exit(1); }
          if (!b.ack) { std::printf("%s: no ack\n", name.c_str()); std::exit(1); }
        };
        // A demotion killed as its rows land, at each phase of the kill
        // against them (the bubble, the receive stage, the drop at the
        // head), another warp's demotion alongside.
        for (uint64_t kv : {3ull, 5ull, 6ull, 7ull, 9ull, 12ull, 16ull, 19ull, 21ull})
          keep("kd_" + std::to_string(kv), [&](Bench &b) {
            b.demote(9, 6, 0, 0, 3);
            b.demote(4, 2, 2, 4, 9);
            b.kill(kv, 1u << 9, 1 + unsigned(kv % 3));
          }, 120);
        // Two restores in flight, the first killed from its command's
        // landing through its reads, the pipe, the skid and its sends.
        for (uint64_t kv = 58; kv <= 82; kv += kv < 70 ? 1 : 4)
          keep("kr_" + std::to_string(kv), [&](Bench &b) {
            b.demote(3, 2, 0, 0, 3);
            b.demote(5, 9, 20, 20, 23);
            b.restore(3, 2, 60);
            b.restore(5, 9, 61);
            b.kill(kv, 1u << 3, 2);
          }, 200);
        // The queued restore killed (the queue's drop), and both.
        for (uint32_t m : {1u << 5, 1u << 3 | 1u << 5})
          keep(m == 1u << 5 ? "kq" : "kq_both", [&](Bench &b) {
            b.demote(3, 2, 0, 0, 3);
            b.demote(5, 9, 20, 20, 23);
            b.restore(3, 2, 60);
            b.restore(5, 9, 61);
            b.kill(63, m, 3);
          }, 200);
        // A parked warp killed: its forced restores land after the ack and
        // at the mask, dropped at landing (the dead mask).
        keep("kdead_cmd", [&](Bench &b) {
          b.demote(3, 5, 10, 10, 13);
          b.kill(100, 1u << 3, 1);
          b.restore(3, 5, 150);
          b.restore(3, 5, 160);
        }, 220);
        keep("kdead_cmd_mask", [&](Bench &b) {
          b.demote(3, 5, 10, 10, 13);
          b.kill(100, 1u << 3, 1);
          b.restore(3, 5, 101);
        }, 160);
        // The divergence state against the mask: dropped landing with it,
        // and written a cycle before it (its din late, the place freed).
        // The state lands at L = 12 (killAroundState), the mask at L - 1 to
        // L + 2.
        for (uint64_t at : {11ull, 12ull, 13ull, 14ull})
          keep("kdiv_" + std::to_string(at), [&](Bench &b) {
            b.demote(5, 1, 10, 12, 12);
            b.kill(at - 1, 1u << 5, 2);
          }, 120);
        // A demotion closing as the kill lands: its done dropped.
        for (uint64_t kv = 20; kv <= 26; ++kv)
          keep("kdone_" + std::to_string(kv), [&](Bench &b) {
            b.demote(5, 1, 0, 0, 3);
            b.kill(kv, 1u << 5, 1);
          }, 100);
        // Two kills: the second before the first's ack, and one after it,
        // whose relaunched warp is demoted and restored again.
        keep("k2_close", [&](Bench &b) {
          b.demote(3, 2, 0, 0, 3);
          b.demote(5, 9, 20, 20, 23);
          b.restore(3, 2, 60);
          b.restore(5, 9, 61);
          b.kill(64, 1u << 3, 1);
          b.kill(67, 1u << 5, 2);
        }, 200);
        // The machine check's preempt (WA's ruling on PI-31, (2)): a kill
        // pending, then the all-ones mask with a new epoch, its kill_valid
        // a cycle to six after the first's; one ack, the second epoch's.
        for (uint64_t d = 1; d <= 6; ++d)
          keep("kmc_" + std::to_string(d), [&](Bench &b) {
            b.demote(3, 2, 0, 0, 3);
            b.demote(5, 9, 20, 20, 23);
            b.restore(3, 2, 60);
            b.restore(5, 9, 61);
            b.kill(64, 1u << 5, 1);
            b.kill(64 + d, ~0u, 2);
          }, 200);
        keep("k2_relaunch", [&](Bench &b) {
          b.demote(3, 5, 10, 10, 13);
          b.kill(16, 1u << 3, 3);
          b.run(17);
          b.dms.clear();   // RCU stops the killed demotion; rows on the wire still land
          b.demote(3, 6, 60, 58, 60, 1);
          b.restore(3, 6, 140);
          b.kill(150, 1u << 3, 0);
        }, 250);
      }
      g_rtrace = nullptr;
      std::printf("row-trace: %u files in %s\n", files, dir.c_str());
      return 0;
    }
    else if (!std::strcmp(argv[i], "--r10") && i + 1 < argc) {
      // WA re:PI-18 (a): each seed at 4 credits and at 1, normal and close.
      const unsigned n = unsigned(std::atoi(argv[++i]));
      for (bool close : {false, true}) {
        unsigned moved_seeds = 0, fails = 0;
        uint64_t fw = 0, dw = 0, cl4 = 0, cl1 = 0, migs = 0;
        int64_t shift = 0;
        for (uint32_t seed = 1; seed <= n; ++seed) {
          const RandResult a = randomRun(seed, 3000, "", kDepth, close), b1 = randomRun(seed, 3000, "", 1, close);
          if (!a.fail.empty() || !b1.fail.empty()) {
            ++fails;
            std::printf("seed %u: %s | %s\n", seed, a.fail.c_str(), b1.fail.c_str());
          }
          migs += b1.migrations;
          fw = std::max(fw, b1.fet_wait);
          dw = std::max({dw, a.div_wait, b1.div_wait});
          cl4 = std::max(cl4, a.max_close);
          cl1 = std::max(cl1, b1.max_close);
          if (a.dones != b1.dones) {
            ++moved_seeds;
            for (size_t k = 0; k != std::min(a.dones.size(), b1.dones.size()); ++k)
              if (a.dones[k] != b1.dones[k]) {
                shift = std::max<int64_t>(shift, int64_t(b1.dones[k].first) - int64_t(a.dones[k].first));
                break;
              }
          }
        }
        std::printf("%s: %u seeds, %llu migrations at 1, fails %u; seeds whose dones moved %u (first shift %lld); "
                    "FET credit wait max %llu; state waits in slot max %llu; demotion close max %llu at 4, %llu at 1\n",
                    close ? "close" : "normal", n, (unsigned long long)migs, fails, moved_seeds, (long long)shift,
                    (unsigned long long)fw, (unsigned long long)dw, (unsigned long long)cl4, (unsigned long long)cl1);
      }
      return 0;
    }
    else if (!std::strcmp(argv[i], "--rx-worst") && i + 1 < argc) {
      // WA re:PI-23 (1): the random bench's worst cases with R1's receive
      // stage off and on, every seed both loops' pick as randomRun draws it.
      const unsigned n = unsigned(std::atoi(argv[++i]));
      // With R11 as well (WA re:PI-25 (c)): its row-16 write to done.
      for (const unsigned opts : {unsigned(kRandNoRx), unsigned(kRandRx), unsigned(kRandRx | kRandR11),
                                  unsigned(kRandRx | kRandR11 | kRandComb)}) {
        unsigned fails = 0, ack = 0, c2d = 0, v2c = 0, ww = 0, r16 = 0;
        uint64_t close = 0, last = 0, migs = 0;
        std::map<std::string, unsigned> seeds_with;
        for (uint32_t seed = 1; seed <= n; ++seed) {
          const RandResult r = randomRun(seed, 3000, "", kDepth, false, opts);
          if (!r.fail.empty()) {
            ++fails;
            std::printf("seed %u: %s\n", seed, r.fail.c_str());
          }
          migs += r.migrations;
          ack = std::max(ack, r.max_ack);
          c2d = std::max(c2d, r.max_c2d);
          v2c = std::max(v2c, r.max_v2c);
          ww = std::max(ww, r.max_ww);
          r16 = std::max(r16, r.max_r16);
          close = std::max(close, r.max_close);
          last = std::max(last, r.max_last_done);
          for (const char *bin : {"kill_in_rx", "row_with_cmd", "dead_row", "kill_mid_demote", "bank_stall", "write_guard",
                                "kill_r11_window", "kill_drops_done"})
            if (r.bins.count(bin)) ++seeds_with[bin];
        }
        std::printf("rx %u%s%s: %u seeds, %llu migrations, fails %u; restore cmd-to-done max %u, first valid to last credit max %u "
                    "(bound %u); demotion command to done max %llu, last row landing to done max %llu, row-16 write to done max %u; "
                    "write wait max %u; "
                    "kill ack max %u (bound %u); seeds reaching:",
                    (opts & kRandRx) ? 1u : 0u, (opts & kRandR11) ? " R11" : "", (opts & kRandComb) ? " COMB" : "", n, (unsigned long long)migs, fails, c2d, v2c, kRestoreBound, (unsigned long long)close,
                    (unsigned long long)last, r16, ww, ack, kKillAckBound);
        for (const auto &[bin, k] : seeds_with) std::printf(" %s %u", bin.c_str(), k);
        std::printf("\n");
      }
      return 0;
    }
    else if (!std::strcmp(argv[i], "--seed") && i + 1 < argc) {
      // One random-bench seed, traced, with the model's and bench's failures shown.
      verbose = trace_rand = true;
      const RandResult r = randomRun(uint32_t(std::atoi(argv[++i])), 3000);
      std::printf("seed %s: %s (%u migrations)\n", argv[i], r.fail.empty() ? "clean" : r.fail.c_str(), r.migrations);
      return r.fail.empty() ? 0 : 1;
    }
  for (const Test &t : tests()) {
    if (verbose) std::printf("  %s\n", t.name);
    const std::string r = t.fn();
    if (!r.empty()) {
      std::printf("FAIL %s: %s\n", t.name, r.c_str());
      ++failures;
    }
  }
  if (failures) {
    std::printf("pca-test: %d of %zu failed\n", failures, tests().size());
    return 1;
  }
  std::printf("pca-test: all passed (%zu tests)\n", tests().size());
  return 0;
}
