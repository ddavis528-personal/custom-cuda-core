// The MIU model's "sent safe" beat, model-only (MA rev 265, OA 533; MI-62).
//
// A load MIU has sent safe can no longer fault, be replayed or be taken by a
// bulk discard: after the beat MIU completes it exactly once, with data and
// status ok. OOE's early retirement may retire it from the beat on, ahead of
// its completion. The beat is the one the safe kind on
// ccv_miu_ooe_cmpl_hint will carry (MIU sends it at the load's record
// creation, its A3 with no fault + 1 at the earliest), and `at` is the cycle
// it would reach OOE on that channel. Until the field lands, the OOE model's
// stand-in reads it here; when it lands, only where it is read changes.
//
// Published only under CCV_MIU_SAFE=1, which also has the MIU model spare
// sent-safe loads from a bulk discard (OA 528), so OOE must then take a
// spared load's completion after a discard (OI's free-owed bit). Owner: MI.
#pragma once

#include <cstdint>
#include <functional>
#include <map>
#include <string>
#include <utility>

namespace ccv::miu_safe {

struct Bus {
  /// (rob_tag, rs_idx) -> the cycle the beat reaches OOE. Erased once MIU
  /// completes the load, so a pair names one load while it is here.
  std::map<std::pair<unsigned, unsigned>, uint64_t> beat;
  uint64_t beats = 0;   ///< beats published, for a reader's report
  /// The MIU model's failure report (its kernel's fail), set by the model.
  std::function<void(const std::string &)> fail;
  /// Control retire-before-safe (CCV_MIU_BREAK): safe() says yes a cycle
  /// before the beat, so a reader that retires on it retires a cycle early
  /// and retired() must fail.
  bool early = false;

  /// Whether OOE may retire this load at cycle `now`: its beat has come.
  bool safe(unsigned rob_tag, unsigned rs_idx, uint64_t now) const {
    auto it = beat.find({rob_tag, rs_idx});
    return it != beat.end() && it->second <= now + (early ? 1 : 0);
  }
  /// OOE's CHECK (OA 533): a load retired ahead of its completion, at
  /// `now`, has had its beat. Call it for every such retirement.
  void retired(unsigned rob_tag, unsigned rs_idx, uint64_t now) const {
    auto it = beat.find({rob_tag, rs_idx});
    if (it != beat.end() && it->second <= now) return;
    if (fail)
      fail("ooe: rob tag " + std::to_string(rob_tag) + " (RS row " + std::to_string(rs_idx) +
           ") retired at cycle " + std::to_string(now) + " before MIU sent it safe" +
           (it == beat.end() ? " (no beat)" : " (beat at " + std::to_string(it->second) + ")"));
  }
};

inline Bus &bus() {
  static Bus b;
  return b;
}

}   // namespace ccv::miu_safe
