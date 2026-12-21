//===-- pca_core.cpp - the PCA's cycle-accurate model ---------------------===//
//
// See pca_core.h for the cycle and the credit loop. Each rule below cites
// the PCA tab (Flows, Kill, ...) or WA's ruling on PI-2 by question (WA tab
// rev 73), which the tab folds in at its next revision.
//===----------------------------------------------------------------------===//
#include "pca_core.h"

#include <algorithm>
#include <cstdio>

namespace ccv {
namespace pca {

const char *evName(Ev e) {
  switch (e) {
  case Ev::Read: return "PCA_READ";
  case Ev::Write: return "PCA_WRITE";
  case Ev::Skid: return "PCA_SKID";
  case Ev::KillDrop: return "PCA_KILL_DROP";
  case Ev::Ecc: return "PCA_ECC";
  case Ev::Idle: return "PCA_IDLE";
  case Ev::Div: return "PCA_DIV";
  }
  return "?";
}

namespace {
inline bool bit(uint32_t m, unsigned w) { return (m >> (w & 31)) & 1u; }
inline void flip(Row &r, unsigned b) { r[b / 32] ^= 1u << (b % 32); }
inline void sat(uint64_t &c) { if (c != 0xffffffffull) ++c; }   // PCA's counters: 32-bit, saturating
} // namespace

void Core::fail(uint64_t t, const std::string &m) {
  h_.fail("pca: cycle " + std::to_string(t) + ": " + m);
}

unsigned Core::outstanding() const {
  unsigned n = 0;
  for (const Ctx &x : map_) n += x.valid;
  return n;
}

uint32_t Core::divOpen() const {
  uint32_t m = 0;
  for (unsigned w = 0; w != kWarps; ++w)
    if (map_[w].valid && map_[w].dir == 0 && !map_[w].div && !bit(div_in_, w)) m |= 1u << w;
  return m;
}

bool Core::busy() const {
  if (outstanding() || !queue_.empty() || reader_ || !after_.empty() || !pipe_.empty() || !skid_.empty() ||
      fet_out_ || fet_left_ || !out_.empty() || kill_pending_ || !ce_pipe_.empty() || alert_ != alert_sent_ ||
      alert_cand_ != alert_ || div_in_)
    return true;
  for (const Pend &p : pend_)
    if (p.v) return true;
  return false;
}

// ---- the cycle ------------------------------------------------------------------

void Core::cycle(uint64_t t, const In &in_port, Out &out) {
  // The kill's entry flops (WA re:PI-31, TI-829, IN-79): kill_valid, its
  // mask and its epoch reach the design a cycle after the port, as RCU's
  // do. From here on, K names the cycle the flopped kill_valid is high (the
  // port's kill_valid + 1); RCU's row stream (a check of RCU, below) and the
  // clock enable still see the port.
  In in = in_port;
  in.kill_valid = kvd_;
  in.kill = killd_;
  kvd_ = in_port.kill_valid;
  killd_ = in_port.kill;
  // What reset leaves (WA rev 81, K5): valid bits, kill state, counters and
  // the enable; data, addresses and the arrays are payload.
  if (!started_) {
    started_ = true;
    if (dead_ || acked_epoch_ || kill_pending_ || ue_stop_ || busy() || en_)
      fail(t, "state not at its reset value in the first cycle");
  }
  // A CSR write of ERR_CTRL's threshold lands like an input: ccv_common_err
  // is ungated, and its ce_alert reaches the enable's D (the error term).
  const bool csr = cfg_.thr_write_at && t == cfg_.thr_write_at;
  const bool inputs = in_port.kill_valid || in_port.kill || in.kill_valid || in.kill || in.cmd || in.row || in.div || csr;
  const bool idle_in = !busy() && !inputs;

  // kill_valid at K (PI-26): the RTL decides each output a cycle before it
  // goes, so it sees kill_valid only through its flop. From K+1: no row sent
  // at K+1; no read and no write at K+1 and K+2 (R4b, widened to the mask's
  // drop at the K+2 edge); no divergence state and no done at K+1 to K+3
  // (E1, E7 moved a cycle later and held to the drop). It ends a ue's stop
  // from K+1 (Flows, SECDED).
  // CCV_PCA_KILL_ACK_BOUND counts from the port's kill_valid, a cycle
  // before the flopped one's lead.
  const bool kv_lead = in.kill_valid && !kv_prev_;
  if (kv_lead) kill_valid_t_ = t - 1;
  kv_prev_ = in.kill_valid;
  // The ack decided last cycle (quiet_q_, below): the kill clears now,
  // unless a kill_valid lands now (the RTL's ack waits on !kill_valid).
  if (quiet_q_ && in.kill_valid) quiet_q_ = false;
  if (quiet_q_) {
    quiet_q_ = false;
    kill_pending_ = false;
    // Control pca-dead-clears-at-ack (WA re:PI-26): the dead mask cleared
    // with the ack, so a state FET sent before it saw kill_valid, still on
    // ccv_fet_pca_mig, lands live and is written. The mask holds instead
    // until the warp's next direction-0 command.
    if (brk("pca-dead-clears-at-ack")) dead_ &= ~kill_union_;
    kill_union_ = 0;
    acked_epoch_ = kill_epoch_;
    // CCV_PCA_KILL_ACK_BOUND counts from kill_valid landing to kill_ack
    // high with the new epoch (WA re PI-2 E8). It assumes COMB's 8-cycle
    // loop: a miss at the skeleton's 9 is the sender mode's (A1).
    const unsigned took = unsigned(t + cfg_.ack_lat - kill_valid_t_);
      st_.max_kill_ack = std::max(st_.max_kill_ack, took);
      if (took > kKillAckBound && !brk("pca-kill-early-ack") && !brk("no-ack-bound"))
        fail(t, "kill_ack " + std::to_string(took) + " cycles after kill_valid, past CCV_PCA_KILL_ACK_BOUND (" +
                    std::to_string(kKillAckBound) + ") at the " + (cfg_.comb ? "COMB" : "skeleton (REG_LATE)") +
                    " credit loop");
  }
  if (in.kill) takeKill(t, *in.kill);
  rowStream(t, in_port);

  // A ue known at s+4: from the cycle after, nothing is read or sent, and the
  // rows read ahead are dropped, the next restore's too (WA re PI-2 F4).
  if (ue_stop_ && t > ue_known_ && (!pipe_.empty() || !skid_.empty())) {
    for (const PipeRow &r : pipe_) ev(t, Ev::KillDrop, r.warp, kDropPipe, r.row);
    for (const PipeRow &r : skid_) ev(t, Ev::KillDrop, r.warp, kDropPipe, r.row);
    pipe_.clear();
    skid_.clear();
  }
  // The kill ends the stop only after the flush: a kill_valid in the ue's
  // own s+4 cycle still drops what was read ahead, as the RTL's flush at
  // that cycle's edge does.
  if (kv_q_) ue_stop_ = false;
  // The ue's own restore stops reading from the cycle after its s+4: the
  // read decision sees the ue only through its flop (ue_now at s+5), so a
  // read in the ue's cycle still goes and the flush above drops it.
  if (reader_ && reader_->ue) {
    after_.push_back(*reader_);
    reader_.reset();
  }

  credits(t, in);
  unsigned avail = in.rcu_cred + (cfg_.comb && in.rcu_cred_landing ? 1u : 0u);
  if (avail > kDepth) fail(t, "more than CCV_CREDIT_DEPTH credits on ccv_pca_rcu_mig");

  takeCmd(t, in, out);
  sendRows(t, avail, out);
  bool used[2] = {false, false};
  // R3: the read decision sees only the credits held at the cycle's start
  // (a credit landing this cycle counts from the next), less a send from them.
  readRow(t, in, std::min(avail, unsigned(in.rcu_cred)), used);
  writeRow(t, in, out, used);
  takeDiv(t, in, out);

  // The divergence state: decided at s+1 with the RF's read, out at s+2
  // (kFetLat), none at K+1 to K+3 (PI-26). Control pca-fet-early decides
  // it with the row-0 read, as the RTL would without FET (a): out at s+1,
  // blind to the kill.
  // FA-8 (TI-917): beat 0 goes so; once it has gone, the rest follow, one
  // a cycle a credit allows, a kill or not (pca_eng's fp and fbh: PI-31's
  // drop of a killed warp's beats is FET's, at its receiving end). A beat 0
  // waits for the last state's beats.
  const bool fet_go = brk("pca-fet-early") ? t >= fet_due_ : t >= fet_due_ && !killBubble(3);
  if (fet_left_) {
    if (in.fet_can) {
      out.div = DivMsg{fet_rest_.warp, divSlice(fet_rest_.bits, fet_next_, cfg_.beats), fet_next_};
      ++fet_next_;
      --fet_left_;
    }
  } else if (fet_out_ && fet_go && in.fet_can) {
    out.div = DivMsg{fet_out_->warp, divSlice(fet_out_->bits, 0, cfg_.beats), 0};
    if (cfg_.beats > 1) {
      fet_rest_ = *fet_out_;
      fet_next_ = 1;
      fet_left_ = cfg_.beats - 1;
    }
    fet_out_.reset();
  }
  alerts(t);
  dones(t, in, out);
  errs(t, in, out);
  if (out.take_row) row_takes_.push_back(t);
  if (out.take_row && !rx_dead_.empty()) rx_dead_.pop_front();

  // The ack (RA-14, RA-23): every row sent for a killed warp has its credit
  // home, counted in landing order (RA 193; WA re PI-2 E5), and no row or
  // state of theirs is left in a receiver. pca-kill-early-ack leaves the
  // credits out of it.
  if (kill_pending_ && !killBubble(2)) {   // the RTL's union forms at the K+2 edge
    // A row, state or command taken this cycle has its credit return sent:
    // it no longer holds the ack (E5). A command held in the receive slot
    // counts against quiet until it is dropped (WA rev 80 (3)).
    uint32_t held = in.row_warps | in.div_warps | in.cmd_warps | kept_late_;
    if (in.row && !out.take_row) held |= 1u << (in.row->warp & 31);
    if (in.div && !out.take_div) held |= 1u << (in.div->warp & 31);
    if (in.cmd && !out.take_cmd) held |= 1u << (in.cmd->warp & 31);
    bool quiet = (brk("pca-kill-early-ack") || home_ >= kill_target_) && !(held & kill_union_) && !in.kill_valid;
    for (const PipeRow &r : pipe_) quiet = quiet && !bit(kill_union_, r.warp);
    for (const PipeRow &r : skid_) quiet = quiet && !bit(kill_union_, r.warp);
    // The RTL sees a row landing now only with its payload, a cycle after
    // its lead: it decides the ack from this cycle's quiet and clears the
    // kill the cycle after (quiet_q_, above), and a kill_valid now holds it.
    quiet_q_ = quiet;
  }
  // The clock enable (Clock gating; WA re PI-2 H1): off with every structure
  // empty, no credit out, no kill pending and no ccv_pca_cru_err message
  // waiting. Off, nothing may change but by an input landing.
  const bool en = busy() || inputs;
  if (idle_in && (out.take_cmd || out.take_row || out.take_div || out.row || out.div || out.done || out.err ||
                  busy()))
    fail(t, "state changed in a cycle whose clock enable was off");
  kv_q3_ = kv_q2_;
  kv_q2_ = kv_q_;
  kv_q_ = in.kill_valid;
  if (en != en_) ev(t, Ev::Idle, en ? 0u : 1u);
  if (!en) ++st_.idle_cycles;
  en_ = en;
}

// ---- kill -----------------------------------------------------------------------

void Core::takeKill(uint64_t t, const Kill &k) {
  // A kill is taken whenever its epoch differs from the last acked; a new one
  // before the ack takes the union (WA re PI-2 E6). The stub's ack carries
  // the epoch; the model counts the union's rows.
  kill_pending_ = true;
  kill_union_ |= k.mask;
  kill_epoch_ = k.epoch;
  dead_ |= k.mask;   // migrating or not (E3)
  for (const Sent &s : out_)
    if (bit(k.mask, s.warp)) kill_target_ = std::max(kill_target_, s.seq);
  for (unsigned w = 0; w != kWarps; ++w) {
    if (!bit(k.mask, w)) continue;
    Ctx &x = map_[w];
    if (x.valid) {
      if (x.dir == 0) h_.hit("kill_mid_demote");
      ev(t, Ev::KillDrop, w, kDropMap, x.dir);
      x = Ctx{};
    }
    // RAU frees a killed warp's place with no message (E2): the shadow
    // drops it, the data stays in the arrays.
    for (unsigned p = 0; p != kPlaces; ++p)
      if (places_[p].owner == int(w)) {
        places_[p].owner = -1;
        places_[p].complete = false;
        ev(t, Ev::KillDrop, w, kDropPlace, p);
      }
    if (pend_[w].v) {
      // A done pending is dropped, never sent, and the ack never waits for
      // it; inside R11's cycle (W+1, not yet eligible) as well (WA re:PI-25).
      h_.hit(pend_[w].t >= t ? "kill_r11_window" : "kill_drops_done");
      ev(t, Ev::KillDrop, w, kDropDone, pend_[w].dir);
      pend_[w] = Pend{};
    }
    seen_row_ &= ~(1u << w);
    div_in_ &= ~(1u << w);
  }
  div_late_.erase(std::remove_if(div_late_.begin(), div_late_.end(),
                                 [&](const std::pair<unsigned, uint64_t> &d) { return bit(k.mask, d.first); }),
                  div_late_.end());
  for (auto it = queue_.begin(); it != queue_.end();)
    if (bit(k.mask, *it)) {
      h_.hit("kill_queued_restore");
      ev(t, Ev::KillDrop, *it, kDropQueued);
      it = queue_.erase(it);
    } else {
      ++it;
    }
  if (reader_ && bit(k.mask, reader_->warp)) {
    h_.hit("kill_mid_restore");
    // Control pca-read-after-kv: the read decided in the mask's cycle from
    // the pre-mask flops still goes, after the mask's drop (R4b's mutant).
    if (brk("pca-read-after-kv")) kv_late_ = *reader_;
    reader_.reset();
  }
  for (auto it = after_.begin(); it != after_.end();)
    if (bit(k.mask, it->warp)) {
      h_.hit("kill_mid_restore");
      it = after_.erase(it);
    } else {
      ++it;
    }
  // Rows read ahead are marked, and dropped at their send turn (PI-26: the
  // RTL marks them as the mask lands and pops them as it would send them).
  // Control pca-kill-pipe-sends: the mask marks nothing read ahead (R4b's
  // second mutant: a killed pipe row sends).
  if (!brk("pca-kill-pipe-sends")) {
    for (PipeRow &r : pipe_) r.dead = r.dead || bit(k.mask, r.warp);
    for (PipeRow &r : skid_) r.dead = r.dead || bit(k.mask, r.warp);
  }
  if (fet_out_ && bit(k.mask, fet_out_->warp)) {
    ev(t, Ev::KillDrop, fet_out_->warp, kDropDiv);
    fet_out_.reset();
  }
  // FA-8: a killed warp's open beats on ccv_fet_pca_mig: the count restarts
  // (FET sends no more of that state; its beats still in the receiver drop
  // as a dead warp's).
  for (unsigned w = 0; w != kWarps; ++w)
    if (bit(k.mask, w)) div_beat_[w] = 0;
  if (sending_warp_ >= 0 && bit(k.mask, unsigned(sending_warp_))) sending_open_ = false;
}

// ---- credits on ccv_pca_rcu_mig ------------------------------------------------------

void Core::credits(uint64_t t, const In &in) {
  // In landing order (RA 193): the oldest sends are the ones home.
  const unsigned home_now = in.rcu_cred + (cfg_.comb && in.rcu_cred_landing ? 1u : 0u);
  const unsigned still_out = home_now >= kDepth ? 0u : kDepth - home_now;
  if (out_.size() < still_out) fail(t, "more credits out on ccv_pca_rcu_mig than rows sent");
  while (out_.size() > still_out) {
    home_ = out_.front().seq;
    out_.pop_front();
  }
  // "Last credit home + 1": a restore whose rows are all sent, or stopped by
  // a ue, has its done decided the cycle after its last credit is in the
  // count (B5). The tail clears here, not at the done's send (B6).
  for (Restore &r : after_) {
    if (r.credited || home_ < r.last_seq || (r.sent != kRows && !r.ue)) continue;
    r.credited = true;
    if (r.sent) st_.valid_to_credit.push_back(unsigned(t - r.t_first));
    if (r.sent && cfg_.restore_bound && t - r.t_first > cfg_.restore_bound)
      fail(t, "restore of warp " + std::to_string(r.warp) + " took " + std::to_string(t - r.t_first) +
                  " cycles, first valid to last credit, over CCV_PCA_RESTORE_BOUND " +
                  std::to_string(cfg_.restore_bound));
    if (!brk("pca-early-done") && !brk("early-restore-done")) pend_[r.warp] = Pend{true, 1, r.ue, t};
  }
  // Under early-restore-done the done went first, so nothing clears the tail.
  if (brk("early-restore-done"))
    for (auto it = after_.begin(); it != after_.end();) it = it->credited ? after_.erase(it) : std::next(it);
}

// ---- the command --------------------------------------------------------------------

void Core::takeCmd(uint64_t t, const In &in, Out &out) {
  if (!in.cmd) return;
  const Cmd &c = *in.cmd;
  if (c.warp >= kWarps || c.place >= kPlaces || c.dir > 1) {
    fail(t, "command out of range: warp " + std::to_string(c.warp) + " place " + std::to_string(c.place));
    out.take_cmd = true;
    return;
  }
  // A restore past the queue waits in its receive slot (Structures).
  const unsigned w = c.warp;
  // The dead mask (WA rev 80, PI rev 10): a direction-1 command for a dead
  // warp can only be the killed lifetime's, so it is dropped whenever it
  // lands, before or after the ack: credit back, no read, no done, and the
  // bit stays. Only a direction-0 command, the next lifetime's, clears it,
  // and RAU sends none for a warp of a kill PCA has not acked (re:PI-7 (3) (e)).
  if (bit(dead_, w) && c.dir == 1) {
    out.take_cmd = true;
    h_.hit("dead_cmd");
    h_.hit("pca_kill_drop");
    ev(t, Ev::KillDrop, w, kDropRow, c.place);
    return;
  }
  if (c.dir == 1 && queue_.size() >= kQueue) return;
  out.take_cmd = true;
  // RAU's rule holds from the port's mask (killd_ holds it now, a cycle
  // before the design takes it): a check, not a decision.
  if (c.dir == 0 && ((kill_pending_ && bit(kill_union_, w)) || (killd_ && bit(killd_->mask, w))))
    fail(t, "a demotion command for warp " + std::to_string(w) + ", killed by a kill PCA has not acked");
  if (c.dir == 0) dead_ &= ~(1u << w);
  Ctx &x = map_[w];
  if (x.valid) {
    fail(t, "a second command for warp " + std::to_string(w) + ", which has a migration in progress");
    return;
  }
  Place &p = places_[c.place];
  if (c.dir == 0) {
    if (p.owner >= 0 && p.owner != int(w))
      // The stub's words, which check-kernel's pca-place control reads.
      fail(t, "place " + std::to_string(c.place) + " is already held, by warp " + std::to_string(p.owner) +
                  ": a demotion of warp " + std::to_string(w));
    p.owner = int(w);
    p.complete = false;
    x = Ctx{true, 0, c.place, 0, false, t, parks_ == cfg_.inject_park};
    ++parks_;
    if (in.div && in.div->warp == w) h_.hit("div_before_rows");
  } else {
    if (p.owner != int(w) || !p.complete) {
      fail(t, "a restore of warp " + std::to_string(w) + " from place " + std::to_string(c.place) +
                  ", which does not hold its rows");
      return;
    }
    x = Ctx{true, 1, c.place, 0, false, t, false};
    queue_.push_back(w);
    if (queue_.size() >= 2) h_.hit("restore_queue_2");
  }
  if (outstanding() > kMigMax)
    fail(t, "more than CCV_RAU_MIG_MAX (" + std::to_string(kMigMax) + ") migrations outstanding at PCA");
}

// ---- the restore: send, then read ------------------------------------------------------

void Core::sendRow(uint64_t t, const PipeRow &r, unsigned &avail, Out &out) {
  // Control pca-interleave: a row 16 with another restore behind it waits
  // for that restore's row 0 (sendRows sends it the cycle after).
  const bool ilv = brk("pca-interleave");
  if (ilv && r.row == kLastRow && !held_last_ && (!queue_.empty() || (reader_ && reader_->warp != r.warp))) {
    held_last_ = r;
    return;
  }
  if (ilv && held_last_ && r.row == 0 && r.warp != held_last_->warp) held_go_ = true;
  // A row goes out only in order, one restore's 17 before the next's
  // (contract 5); a row after a known ue is refused (SECDED).
  if (ue_stop_ && t > ue_known_) fail(t, "a row sent after its restore's double-bit error was known");
  if (ilv) {
    // the model's own order check is off: RCU must catch the interleave
  } else if (sending_warp_ == int(r.warp) && sending_open_) {
    if (r.row != sending_row_ + 1) fail(t, "restore row " + std::to_string(r.row) + " of warp " +
                                               std::to_string(r.warp) + " out of order");
  } else if (r.row != 0 || sending_open_) {
    fail(t, "restore rows interleaved: warp " + std::to_string(r.warp) + " row " + std::to_string(r.row));
  }
  sending_warp_ = int(r.warp);
  sending_row_ = r.row;
  sending_open_ = r.row != kLastRow;
  // At most CCV_CREDIT_DEPTH rows out: so a restore's row 0 goes only once
  // the row 4 sends before it, the previous restore's row 13, has its credit
  // home, which is what puts the kill ack's 28 out of a later restore's
  // reach (RA 196; WA rev 78).
  if (out_.size() >= kDepth)
    fail(t, "a restore row sent while the row " + std::to_string(kDepth) + " sends before it still holds its credit");
  out.row = RowMsg{r.warp, r.row, r.data, r.ue};
  out_.push_back(Sent{++seq_, r.warp});
  --avail;
  ++st_.rows_sent;
  Restore *rs = nullptr;
  if (reader_ && reader_->warp == r.warp) rs = &*reader_;
  for (Restore &a : after_)
    if (a.warp == r.warp) rs = &a;
  if (!rs) { fail(t, "a restore row of warp " + std::to_string(r.warp) + " with no restore"); return; }
  ++rs->sent;
  rs->last_seq = seq_;
  if (r.row == 0) {
    rs->t_first = t;
    for (const Restore &a : after_)
      if (a.warp != r.warp) h_.hit("restore_back_to_back");   // before the previous one's done
  }
  if (r.row == kLastRow) {
    // The tail holds one restore (B6): the one before must have every
    // credit home by the time this one's row 16 goes.
    for (const Restore &a : after_)
      if (a.warp != r.warp && a.sent == kRows && !a.credited)
        fail(t, "the restore tail needs a second entry: warp " + std::to_string(a.warp) + " still has credits out");
    if (brk("pca-early-done")) pend_[r.warp] = Pend{true, 1, false, t};
  }
}

void Core::sendRows(uint64_t t, unsigned &avail, Out &out) {
  dead_pop_ = false;
  if (ue_stop_ && t > ue_known_) return;
  if (held_go_ && held_last_ && avail) {   // control pca-interleave
    const PipeRow r = *held_last_;
    held_last_.reset();
    held_go_ = false;
    sendRow(t, r, avail, out);
    return;
  }
  // Credits go to rows oldest first (WA re PI-2 B2): the skid's head, then a
  // row at its s+4 (option A). One row a cycle on the channel. At K+1 none
  // goes (PI-26). A killed row pops at its turn, with a credit in hand as a
  // send would, but sends nothing and spends no credit; it takes the turn.
  const bool hold = kv_q_;
  bool turn = false;
  if (!hold && !skid_.empty() && avail) {
    const PipeRow r = skid_.front();
    skid_.pop_front();
    turn = true;
    if (r.dead) {
      dead_pop_ = true;
      ev(t, Ev::KillDrop, r.warp, kDropPipe, r.row);
    } else {
      ev(t, Ev::Skid, r.warp, r.row, 1);
      sendRow(t, r, avail, out);
    }
  }
  if (pipe_.empty() || pipe_.front().s + kRowLat != t) return;
  PipeRow r = pipe_.front();
  pipe_.pop_front();
  bool ue = false;
  r.data = check(t, r.warp, r.place, r.row, ue);
  r.ue = ue;
  ue = ue && !r.dead;   // a killed row's ue stops nothing
  if (!hold && !turn && skid_.empty() && avail) {
    if (r.dead)
      ev(t, Ev::KillDrop, r.warp, kDropPipe, r.row);
    else
      sendRow(t, r, avail, out);   // a ue row went out as read: binding (F3)
  } else {
    // A ue row not sent waits in the skid like any other (the read decision
    // counts it); the flush drops it the next cycle.
    skid_.push_back(r);
    ev(t, Ev::Skid, r.warp, r.row, 0);
    if (skid_.size() > cfg_.read_ahead) fail(t, "the restore skid overflows");
  }
  if (ue) {
    ue_stop_ = true;
    ue_known_ = t;
    Restore *rs = nullptr;
    if (reader_ && reader_->warp == r.warp) rs = &*reader_;   // stops reading next cycle
    for (Restore &a : after_)
      if (a.warp == r.warp) rs = &a;
    if (rs) rs->ue = true;
  }
}

Row Core::check(uint64_t t, unsigned warp, unsigned place, unsigned row, bool &ue) {
  // SECDED per 128-bit slice, as a flip set (WA re PI-2 F1): one flip in a
  // slice is corrected and counted, two are a ue and the row goes as read.
  // Every read is checked at its s+4, where the fix ends and flops, sent or
  // not (F2; option A: the syndrome flopped at s+3).
  Row d = places_[place].rows[row];
  ue = false;
  if (brk("pca-ecc-off")) return d;
  unsigned n[kSlices] = {};
  for (unsigned b : places_[place].flips[row]) ++n[b / kSliceBits];
  unsigned ce = 0;
  for (unsigned s = 0; s != kSlices; ++s) {
    if (n[s] == 1) {
      for (unsigned b : places_[place].flips[row])
        if (b / kSliceBits == s) flip(d, b);
      ++ce;
      sat(st_.ce);
      ev(t, Ev::Ecc, warp, row, s << 1);
      h_.hit("ecc_corrected");
    } else if (n[s] >= 2) {
      ue = true;
      sat(st_.ue);
      ev(t, Ev::Ecc, warp, row, s << 1 | 1u);
      h_.hit("ecc_ue_restore");
    }
  }
  if (ce) ce_pipe_.push_back({t + kCeCountLag, ce});
  return d;
}

void Core::readRow(uint64_t t, const In &in, unsigned avail, bool used[2]) {
  // A ue is known only at the end of its row's s+4: a read in that cycle
  // still goes, and is dropped from the pipe the next (F4).
  if (ue_stop_ && t > ue_known_) return;
  // R4b: the cycle after kill_valid reads nothing. A read in kill_valid's own
  // cycle went from the pre-mask flops; the mask drops it from the pipe.
  if (kv_late_) {
    const unsigned bank = bankOf(kv_late_->place, kv_late_->next);
    used[bank] = true;
    busy_[bank] = int64_t(t);
    pipe_.push_back(PipeRow{kv_late_->warp, kv_late_->next, kv_late_->place, t, {}, false});
    ev(t, Ev::Read, kv_late_->warp, kv_late_->next, kv_late_->place);
    kv_late_.reset();
    return;
  }
  if (killBubble(2) && !brk("pca-read-after-kv")) return;
  if (!reader_) {
    // The queue's head starts once the restore before it has read its row 16.
    if (queue_.empty()) return;
    // R5: not in the cycle its command lands.
    if (cfg_.r5 && map_[queue_.front()].t_cmd == t) return;
    const unsigned w = queue_.front();
    queue_.pop_front();
    reader_ = Restore{w, map_[w].place, 0, 0, 0, map_[w].t_cmd, 0, false, false};
    // Control early-restore-done (the stub's, kept for the model): the PCs
    // and the done first, the rows 40 cycles later, so the restored warp
    // reads registers RCU has not written, and RCU must refuse the read.
    if (brk("early-restore-done")) {
      fet_out_ = DivMsg{w, places_[map_[w].place].div};
      fet_due_ = t + 1;
      pend_[w] = Pend{true, 1, false, t};
      early_hold_ = t + 40;
    }
  }
  if (t < early_hold_) return;
  Restore &r = *reader_;
  const unsigned k = r.next, bank = bankOf(r.place, k);
  // Row 0 and the divergence RF read only with a ccv_pca_fet_mig credit in
  // hand, so the state goes at s+2 (B3; FET (a)).
  // FA-8: and the last state's beats all gone (rok).
  if (k == 0 && !brk("early-restore-done") && (!in.fet_can || fet_out_ || fet_left_)) return;
  // Read row k when c + 2 > p + q (B1; Config::read_ahead): c the credits not yet spent, p the
  // rows in the read pipe (its three stages, s to s+2), q those in the skid.
  // A killed row popped this cycle still counts in q: the RTL decides B1 a
  // cycle ahead, before it knows the pop (a live row's pop spends its
  // credit as it leaves, so it cancels).
  if (!(avail + cfg_.read_ahead > pipe_.size() + skid_.size() + (dead_pop_ ? 1u : 0u))) return;
  if (busy_[bank] + 1 == int64_t(t)) {
    ++st_.restore_bank_turn;   // a stat, not a bin (B8)
    return;
  }
  // R9: the receive buffer's head has waited kWriteGuard cycles for this
  // bank (head, bank and count are own flops, last cycle's). Control
  // pca-write-guard-7 yields two cycles later, which D2's assertion catches.
  const unsigned guard = brk("pca-write-guard-7") ? kWriteGuard + 2 : kWriteGuard;
  if (head_waiting_ && head_bank_ == bank && t - head_writable_since_ >= guard) {
    h_.hit("write_guard");
    return;
  }
  used[bank] = true;
  busy_[bank] = int64_t(t);
  pipe_.push_back(PipeRow{r.warp, k, r.place, t, {}, false});
  ev(t, Ev::Read, r.warp, k, r.place);
  if (k == 0 && !brk("early-restore-done")) {
    fet_out_ = DivMsg{r.warp, places_[r.place].div};
    fet_due_ = t + (brk("pca-fet-early") ? 1 : kFetLat);
  }
  if (++r.next == kRows) {
    after_.push_back(r);
    reader_.reset();
  }
}

// ---- the demotion ------------------------------------------------------------------------

// The row stream's contract (PCA tab rev 90; RA 202 (2), RI-88): with a
// credit in hand, RCU sends a demotion's next row within K = 4 cycles of the
// last (a gap of at most 3, from R2 contention under OOE's idle-R rule). PCA
// sees the stream a fixed delay after RCU sends it, so a landing's cycle
// stands for its send's, and RCU holds a credit in it when fewer rows have
// landed before it than CCV_CREDIT_DEPTH plus the rows PCA took row_loop or
// more cycles ago. A PCA stall shows to RCU only as credits it does not
// get back, so the credit is the whole condition. A break is OOE's contract
// (RA 202), checked here as RTL asserts it. kill_valid ends the stream: RCU
// stops a killed warp's demotion.
void Core::rowStream(uint64_t t, const In &in) {
  while (!row_takes_.empty() && row_takes_.front() + cfg_.row_loop <= t) {
    row_takes_.pop_front();
    ++row_aged_;
  }
  const bool cred = kDepth + row_aged_ > row_landed_;
  if (in.kill_valid) stream_open_ = false;
  if (in.row_land) {
    const RowLand &l = *in.row_land;
    ++row_landed_;
    const bool next = stream_open_ && l.warp == stream_next_.warp && l.row == stream_next_.row;
    if (next) {
      st_.max_row_gap = std::max(st_.max_row_gap, stream_gap_);
      if (stream_gap_ == kRowGapK - 1) h_.hit("row_gap_k");
    }
    // in is the port's: its mask reaches dead_ only next cycle (the entry flop).
    const uint32_t dead_now = dead_ | (in.kill ? in.kill->mask : 0u);
    stream_open_ = !in.kill_valid && (next || (l.row == 0 && !bit(dead_now, l.warp))) && l.row != kLastRow;
    stream_next_ = RowLand{l.warp, l.row + 1};
    stream_gap_ = 0;
    return;
  }
  if (stream_open_ && cred && ++stream_gap_ == kRowGapK)
    fail(t, "demotion row " + std::to_string(stream_next_.row) + " of warp " + std::to_string(stream_next_.warp) +
                " not sent within K = " + std::to_string(kRowGapK) +
                " cycles of the last, with a credit at RCU (RA 202)");
}

void Core::writeRow(uint64_t t, const In &in, Out &out, bool used[2]) {
  // R1's receive stage: a row's slot captures whether its warp is dead as it
  // lands (after this cycle's kill and command), so a row landing before its
  // command, after the ack, is still the killed lifetime's (control
  // relaunch_rows_early). The row is in its slot from the next cycle.
  if (cfg_.rx && in.row_land) {
    const unsigned lw = in.row_land->warp;
    rx_dead_.push_back(bit(dead_, lw));
    // A kill landing in the row's own landing cycle (its receive stage): the
    // slot keeps the dead bit, and the row is dropped at its turn (WA re:PI-23
    // (1)).
    if (in.kill && bit(in.kill->mask, lw)) h_.hit("kill_in_rx");
    // A row landing in its command's cycle: written the cycle after, from the
    // flopped place, as one that landed before (Q2, WA re:PI-23 (2)).
    if (lw < kWarps && map_[lw].valid && map_[lw].dir == 0 && map_[lw].t_cmd == t) h_.hit("row_with_cmd");
  }
  if (!in.row) { head_waiting_ = false; return; }
  // K+1 and K+2 write and drop nothing (PI-26: the bank's busy flops hold
  // both cycles, until the mask's drop at the K+2 edge), and restart the
  // head's wait.
  if (killBubble(2)) { head_waiting_ = false; return; }
  if (cfg_.rx && in.row_new) { head_waiting_ = false; return; }
  const RowMsg &m = *in.row;
  const unsigned w = m.warp;
  if (w >= kWarps || m.row >= kRows) { fail(t, "a demotion row out of range"); out.take_row = true; return; }
  if (!bit(seen_row_, w) && !map_[w].valid) h_.hit("row_before_cmd");
  seen_row_ |= 1u << w;
  // The dead mask is checked first: a killed warp's late row is dropped,
  // its credit returned (Kill; C4).
  // Control pca-kill-keeps-late (the stub's, kept for the model): the late
  // row is taken, its credit returned, and kept as the stub files it, so the
  // kill is never acked.
  const bool dead = bit(dead_, w) || (cfg_.rx && !rx_dead_.empty() && rx_dead_.front());
  if (dead && brk("pca-kill-keeps-late")) {
    out.take_row = true;
    head_waiting_ = false;
    kept_late_ |= 1u << w;
    return;
  }
  if (dead) {
    out.take_row = true;
    out.drop_row = true;
    head_waiting_ = false;
    ++st_.dead_rows;
    h_.hit("dead_row");
    h_.hit("pca_kill_drop");   // the stub's name for a killed warp's late arrival dropped
    ev(t, Ev::KillDrop, w, kDropRow, m.row);
    return;
  }
  Ctx &x = map_[w];
  if (!x.valid) { head_waiting_ = false; return; }   // waits for its command, holding its credit
  // Q2 (WA rev 149): a row that landed before its command, or with it, is
  // placed from the flopped place, so written a cycle after the command lands.
  if (cfg_.rx && x.t_cmd == t) { head_waiting_ = false; return; }
  if (x.dir == 1) {
    fail(t, "a demotion row for warp " + std::to_string(w) + ", whose migration is a restore");
    out.take_row = true;
    return;
  }
  if (m.row != x.rows)
    fail(t, "demotion row " + std::to_string(m.row) + " of warp " + std::to_string(w) + " repeats or skips (expected " +
                std::to_string(x.rows) + ")");
  if (!head_waiting_) {
    head_waiting_ = true;
    head_writable_since_ = t;
  }
  // A bank accessed in c is busy in c+1; a restore's read took this cycle's
  // first (Demotion against restore).
  const unsigned bank = bankOf(x.place, m.row);
  head_bank_ = bank;
  if (used[bank] || busy_[bank] + 1 == int64_t(t)) {
    ++st_.bank_stall;
    h_.hit("bank_stall");
    // A stall kWriteWaitMax cycles after it was writable: it cannot be
    // written by writable + kWriteWaitMax.
    if (t - head_writable_since_ == kWriteWaitMax)
      fail(t, "a demotion write waited past " + std::to_string(kWriteWaitMax) + " cycles for its bank");
    return;
  }
  used[bank] = true;
  busy_[bank] = int64_t(t);
  st_.max_write_wait = std::max(st_.max_write_wait, unsigned(t - head_writable_since_));
  head_waiting_ = false;
  out.take_row = true;
  Place &p = places_[x.place];
  p.rows[m.row] = m.data;
  p.flips[m.row].clear();
  if (x.inject && m.row == cfg_.inject_row) {
    p.flips[m.row].push_back(cfg_.inject_bit);
    if (cfg_.inject_two) p.flips[m.row].push_back(cfg_.inject_bit2);
    for (unsigned b : p.flips[m.row]) flip(p.rows[m.row], b);
  }
  ++x.rows;
  ++st_.rows_written;
  ev(t, Ev::Write, w, m.row, x.place);
  if (reader_ || !after_.empty() || !queue_.empty()) h_.hit("demote_restore_overlap");
  if (m.row == kLastRow) {
    if (x.rows != kRows) fail(t, "a demotion of warp " + std::to_string(w) + " closed with fewer than 17 rows");
    x.t_row16 = t;
    closeDemotion(t, w);
  }
}

void Core::takeDiv(uint64_t t, const In &in, Out &out) {
  // R7: pca_div writes the RF at P and sets its div_in flop for pca_eng,
  // which sees it at P+2; the demotion closes on it from then.
  while (!div_late_.empty() && div_late_.front().second <= t) {
    const unsigned w = div_late_.front().first;
    div_late_.pop_front();
    if (!bit(div_in_, w)) continue;   // a kill dropped it
    div_in_ &= ~(1u << w);
    if (map_[w].valid && map_[w].dir == 0) {
      map_[w].div = true;
      closeDemotion(t, w);
    }
  }
  auto written_in = [&](unsigned w) {
    div_in_ |= 1u << w;
    div_late_.push_back({w, t + 2});
  };
  // R10 (WA re:PI-18): ccv_fet_pca_mig's receive slots hold the states in
  // order, as many as the channel's credits; the head waits there
  // for its command, and its credit returns only when it is written to the RF
  // or dropped, never while it waits. Control pca-div-drop-keeps-credit keeps
  // a dropped state's credit: the slot never frees, and the channel hangs.
  if (!in.div) { div_head_wait_ = false; return; }
  const unsigned w = in.div->warp;
  if (w >= kWarps) { fail(t, "divergence state out of range"); out.take_div = true; return; }
  if (bit(dead_, w)) {   // a killed warp's state, early or late: dropped, credit back (E4)
    if (brk("pca-div-drop-keeps-credit")) return;
    out.take_div = true;
    div_head_wait_ = false;
    ev(t, Ev::KillDrop, w, kDropDiv);
    return;
  }
  if (!bit(seen_row_, w) && !bit(in.row_warps, w) && !(in.row && in.row->warp == w)) h_.hit("div_before_rows");
  Ctx &x = map_[w];
  if (x.valid && x.dir == 1) {
    fail(t, "divergence state for warp " + std::to_string(w) + ", whose migration is a restore");
    out.take_div = true;
    return;
  }
  if (!x.valid) {   // waits in its slot for its command
    if (!div_head_wait_) div_head_since_ = t;
    div_head_wait_ = true;
    st_.max_div_wait = std::max<uint64_t>(st_.max_div_wait, t - div_head_since_);
    return;
  }
  // FA-8 (TI-917): each beat written as it lands, in fixed order, its index
  // checked and never steering; the state is in at its last beat.
  const unsigned b = div_beat_[w], nb = std::max(cfg_.beats, 1u);
  if (in.div->beat != b)
    fail(t, "beat " + std::to_string(in.div->beat) + " of warp " + std::to_string(w) +
                "'s divergence state where beat " + std::to_string(b) + " is next");
  if (b == 0 && (x.div || bit(div_in_, w))) fail(t, "a second divergence state for warp " + std::to_string(w));
  if (b == 0) places_[x.place].div = Div{};
  const Div sl = divSlice(in.div->bits, b, nb);
  for (size_t i = 0; i != sl.size(); ++i) places_[x.place].div[i] |= sl[i];
  if (++div_beat_[w] == nb) {
    div_beat_[w] = 0;
    written_in(w);
  }
  out.take_div = true;
  ev(t, Ev::Div, w, div_head_wait_ ? 1u : 0u, b);
  div_head_wait_ = false;
}

void Core::closeDemotion(uint64_t t, unsigned w) {
  // Row 16 written, the divergence state in and the command in: the done's
  // valid a cycle later (WA re PI-2 C3).
  Ctx &x = map_[w];
  if (!x.valid || x.dir != 0 || x.rows != kRows || !x.div) return;
  places_[x.place].complete = true;
  // R11: closed in its row 16's write cycle, its done's valid a cycle later.
  pend_[w] = Pend{true, 0, false, cfg_.r11 && x.t_row16 == t ? t + 1 : t};
}

// ---- outputs to RAU and CRU ---------------------------------------------------------------

void Core::dones(uint64_t t, const In &in, Out &out) {
  if (killBubble(3) || !in.done_can) return;   // no done at K+1 to K+3 (E7; PI-26)
  // A restore's done before a demotion's; a ue done waiting only on
  // ccv_pca_cru_err's credit lets a demotion's go (G1).
  int pick = -1;
  for (unsigned pass = 0; pass != 2 && pick < 0; ++pass)
    for (unsigned w = 0; w != kWarps; ++w) {
      const Pend &p = pend_[w];
      if (!p.v || p.t >= t || p.dir != (pass == 0 ? 1u : 0u)) continue;
      if (p.ue && (!in.err_can || out.err)) continue;
      pick = int(w);
      break;
    }
  if (pick < 0) return;
  const unsigned w = unsigned(pick);
  const Pend p = pend_[w];
  // Bins for pca_eng's pick (eng_tb's order control): a restore's done
  // taken over a lower warp's demotion ready with it; two demotions ready.
  unsigned ndem = 0;
  for (unsigned v = 0; v != kWarps; ++v)
    if (pend_[v].v && pend_[v].t < t && pend_[v].dir == 0) {
      ++ndem;
      if (p.dir == 1 && v < w) h_.hit("done_restore_first");
    }
  if (ndem >= 2) h_.hit("done_two_demotions");
  pend_[w] = Pend{};
  out.done = Done{w, p.dir, p.ue};
  Ctx &x = map_[w];
  if (p.dir == 0) {
    sat(st_.saves);
    if (x.t_row16 <= t) st_.max_r16_done = std::max(st_.max_r16_done, unsigned(t - x.t_row16));
    seen_row_ &= ~(1u << w);
  } else {
    for (auto it = after_.begin(); it != after_.end(); ++it)
      if (it->warp == w) {
        // Done means written: every credit home first (TI-13).
        if (!brk("pca-early-done") && home_ < it->last_seq) fail(t, "a restore's done before every credit is home");
        st_.cmd_to_done.push_back(unsigned(t - it->t_cmd));
        after_.erase(it);
        break;
      }
    sat(st_.restores);   // ue dones included (G2)
    places_[x.place].owner = -1;   // RAU frees the place once the restore is done
    places_[x.place].complete = false;
    if (p.ue) {
      // The machine check's pulse, in the done's cycle, with ce_alert's level (G1).
      out.err = Err{true, alert_, w};
      alert_sent_ = alert_;
    }
  }
  x = Ctx{};
}

void Core::alerts(uint64_t t) {
  // ce_alert rises a cycle after CE_COUNT reaches the threshold (alert_q),
  // which counts a cycle's corrections kCeCountLag after them (F2, F5).
  // ccv_common_err's flop: the cycle's level, before dones() and errs()
  // read it, so a ue done's pulse carries the level a change would send.
  alert_ = alert_cand_;
  while (!ce_pipe_.empty() && ce_pipe_.front().first <= t) {
    ce_count_ += ce_pipe_.front().second;
    ce_pipe_.pop_front();
  }
  const unsigned thr = cfg_.thr_write_at && t >= cfg_.thr_write_at ? cfg_.thr_write : cfg_.ce_threshold;
  alert_cand_ = thr && ce_count_ >= thr;
}

void Core::errs(uint64_t, const In &in, Out &out) {
  // A change of the level is a message, ue 0 and warp_id 0 (F5), once
  // the change has stood kAlertHold cycles, so the receiver's wake leads it
  // (the wake contract). A ue done's message this cycle carried the level.
  alert_run_ = alert_ != alert_sent_ ? alert_run_ + 1 : 0;
  if (alert_run_ >= kAlertHold && !out.err && in.err_can) {
    out.err = Err{false, alert_, 0};
    alert_sent_ = alert_;
  }
}

} // namespace pca
} // namespace ccv
