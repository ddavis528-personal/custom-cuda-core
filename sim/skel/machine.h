//===-- machine.h - the whole machine, wired from the schema ----*- C++ -*-===//
//
// 45 block instances and 110 channel instances, built from the generated
// wiring tables rather than listed by hand: a connection that exists here
// and not in the RTL would be a generation error, not a typo.
//
// A Block is the SWAP BOUNDARY (strategy §1, §8 Stage 4d). It sees only its
// own channel ends -- Senders for the slots it drives, Receivers for the ones
// it consumes -- and one cycle() call per clock. Whatever sits behind that,
// a fixed-latency stub, the Stage 4b timing-model internals, or a Verilated
// RTL block, the rest of the machine cannot tell.
//===----------------------------------------------------------------------===//
#ifndef CCV_SKEL_MACHINE_H
#define CCV_SKEL_MACHINE_H

#include "channel.h"
#include "ccv_skel_wiring.h"

#include <functional>
#include <string>
#include <memory>
#include <vector>

namespace ccv {
namespace skel {

class PortDump;

class Block {
public:
  struct Out { const ChanInst *ci; unsigned slot; Sender *tx; };
  struct In  { const ChanInst *ci; unsigned slot; Receiver *rx; };

  explicit Block(int inst) : inst_(inst) {}
  virtual ~Block() = default;

  /// One clock. Read only `cur` (via the ports), write only `nxt`.
  virtual void cycle(uint64_t now) = 0;

  /// Once per run, after its last cycle and before the KERNEL line, in
  /// both hosts (printKernelReport; FI-25): a check failure raised here
  /// counts in that kernel's check_failures. `finished`: the kernel ran
  /// to its end, not to the cycle cap.
  virtual void runEnded(bool /*finished*/) {}

  /// kBlkInsts index, or -1 for the testbench's external end.
  int inst() const { return inst_; }
  std::vector<Out> outs;
  std::vector<In> ins;
  /// The fabrics (kFabs): every block reads `fab_cur`, the value as the
  /// cycle starts, and drives its own slots of `fab_nxt`. The host owns both.
  const uint64_t *fab_cur = nullptr;
  uint64_t *fab_nxt = nullptr;

private:
  int inst_;
};

class Machine {
public:
  using Factory = std::function<std::unique_ptr<Block>(int inst)>;

  /// `depth` is the credit depth of every abutted slot: the credit loop,
  /// ccv::kCreditDepth (Q-43). A slot with N repeater stages each way gets
  /// depth + 2N, so every link runs at full bandwidth.
  Machine(unsigned depth, const Factory &make);

  /// Advance one cycle. Blocks run only out of reset. `inject`, if given,
  /// runs after the blocks and before the commit -- the only place a
  /// negative control can override what a block drove.
  void step(bool in_reset, const std::function<void()> &inject = {});

  uint64_t now() const { return now_; }
  std::vector<Slot> &slots() { return slots_; }
  Sender &tx(unsigned slot) { return *tx_[slot]; }
  Receiver &rx(unsigned slot) { return *rx_[slot]; }
  std::vector<std::unique_ptr<Block>> &blocks() { return blocks_; }

  /// kChanInsts entry that owns a slot, and the slot's index within it.
  const ChanInst &chanInstOf(unsigned slot) const { return *owner_[slot]; }

  /// The fabrics' state (kFabs, kNumFabSlots words): what blocks read this
  /// cycle and what they drive for the next. Undriven, a fabric reads 0.
  std::vector<uint64_t> &fabCur() { return fab_cur_; }
  std::vector<uint64_t> &fabNxt() { return fab_nxt_; }

  /// A block's ports, written every cycle as it starts (RA-34;
  /// ccv-skel --port-dump). Not owned.
  PortDump *dump = nullptr;

private:
  std::vector<Slot> slots_;
  std::vector<std::unique_ptr<Sender>> tx_;
  std::vector<std::unique_ptr<Receiver>> rx_;
  std::vector<const ChanInst *> owner_;
  std::vector<std::unique_ptr<Block>> blocks_;   ///< kNumBlkInsts, then TB end
  std::vector<uint64_t> fab_cur_, fab_nxt_;
  uint64_t now_ = 0;
};

/// Negative control --break uop-late-lead (OA 433, DA tab rev 127):
/// ccv_dec_ooe_uop's lead fields (warp_id, fetch_epoch; AR 380) driven
/// with the rest of the payload, a cycle late, while OOE still takes them
/// with valid. Every other channel's lead stays on time.
inline void uopLateLead(Machine &m) {
  for (const ChanInst &ci : kChanInsts)
    if (std::string(kChans[ci.chan].name) == "ccv_dec_ooe_uop")
      for (unsigned s = 0; s != kChans[ci.chan].rate; ++s)
        m.slots()[ci.slot_base + s].late_lead = true;
}

/// Checks the generated field table tiles every payload exactly -- no gap,
/// no overlap. A layout bug here would reach a swapped-in RTL block as
/// silently wrong fields. Returns the number of channels that fail.
unsigned checkFieldTiling();

} // namespace skel
} // namespace ccv
#endif // CCV_SKEL_MACHINE_H
